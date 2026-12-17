unit Hardware;

// Partie materielle, partagee par tous les clients.
// Ici la monture est SIMULEE : la liaison serie viendra dans Open, Close
// et les accesseurs.

interface

uses
  System.SysUtils, System.DateUtils, System.SyncObjs, Vcl.ExtCtrls, HiResTim,
  Driver, MCMTTelescope_TLB;

const
  SITE_LATITUDE = 48.40; // Fontainebleau environ, a ajuster
  SITE_LONGITUDE = 2.70; // degres, positif vers l'Est
  Stopping: integer = 0;

function ReturnVersionDLL_str(Index: integer): string;

type
  TDirection = (DNord, DSud, DEst, DOuest, DNone);
  TSpeed = (SMax, SMedium, SSideral, SNone);

  Tspeeds = record
    SpeedAlpha: TSpeed;
    // Pour connaître la vitesse imposée en Alpha suivant l'objet TSpeed
    SpeedDelta: TSpeed;
    // Pour connaître la vitesse imposée en Delta suivant l'objet TSpeed
  end;

  TMount = class
  private
    FLock: TCriticalSection;
    FClients: integer;
    FTracking: boolean;
    FRightAscension: Double; // heures, valide en suivi
    FHourAngle: Double; // heures, valide a l'arret
    FDeclination: Double; // degres
    FMoveActif: array[0..1] of Boolean;
    procedure ASK_FortelescopeOrientation(Latitude: Double);
    Procedure CalculePositionMonture;
    function Calibrate(Alpha, Delta: Double): boolean; stdcall;
    function InitTelescopeSeeker(var Alpha, Delta, Latitude, Longitude,
      Accuracy: Double): boolean;
    function IsAxisSlewing_Backlash(Axis: integer): boolean;
    procedure MoveAxe(MoveSteps, Axe: integer);
    Function Move(MoveStepsAlpha, MoveStepsDelta: integer): boolean;
    Function RetrieveDataAlphaDelta: boolean; // NOT IN VCL THREAD

    function TelescopeOuest: boolean;
    procedure DoConnect;
    procedure DoDisconnect;
    function Get_AtPark: boolean;
    function Get_Declination: Double;
    function Get_RightAscension: Double;
    function Get_TargetDeclination: Double;
    function Get_TargetRightAscension: Double;
    function Get_Tracking: boolean;
    procedure Set_Tracking(Value: boolean);
    function Get_Connected: boolean;
    procedure Set_Connected(Value: boolean);
    function Get_IsPulseGuiding: boolean;
    function Get_PECCodeur: integer;
    function Get_SiderealTime: Double;
    function Get_Slewing: boolean;
    function Get_UTCDate: TDateTime;
    function Get_DeclinationRate: Double;
    procedure Set_DeclinationRate(Value: Double);
    function Get_RightAscensionRate: Double;
    procedure Set_RightAscensionRate(Value: Double);
    function SetFreeSpeed(Speed_rad: Double; device: integer): boolean;
    procedure SetVitesseMinMax;
    constructor Create;
    destructor Destroy; override;
  public
    procedure AbortSlew;
    procedure SetupDialog;
    function Get_RawPositionAlpha_arcsecCodeurs: Double;
    function Get_RawPositionAlphaInit_arcsecCodeurs: Double;
    function Get_RawPositionDelta_arcsecCodeurs: Double;
    function Get_RawPositionDeltaInit_arcsecCodeurs: Double;
    function Get_DestinationSideOfPier(RightAscension, Declination: Double)
      : PierSide;
    Function IsMCMTSlewing(Axis: integer): boolean;
    procedure MoveAxis(Axe: TelescopeAxes; Rate: Double);
    function MoveTelescopeSub(Direction: TDirection; Speed: TSpeed;
      HandleGerMount: boolean): boolean;
    procedure Park;
    function ParkTel_at(AHPark, Dec2000: Double): boolean;
    function PulseGuide(RaInd, DecInd, MsRa, MsDec: Word): boolean; stdcall;
    function ReturnToSideralSpeed: boolean;
    procedure SetPark;
    procedure SlewToCoordinates(RightAscension, Declination: Double);
    procedure SlewToCoordinatesAsync(RightAscension, Declination: Double);
    procedure SlewToTarget;
    procedure SlewToTargetAsync;
    function STOP_ALL_Telescope: boolean;
    function STOPTelescope(Alpha, Delta: boolean): boolean;
    procedure SyncToCoordinates(RightAscension, Declination: Double);
    procedure SyncToTarget;
    procedure WriteToTrace(Data: string);
    procedure Unpark;
    property AtPark: boolean read Get_AtPark;
    property RightAscension: Double read Get_RightAscension;
    property Declination: Double read Get_Declination;
    property Tracking: boolean read Get_Tracking write Set_Tracking;
    property Connected: boolean read Get_Connected write Set_Connected;
    property IsPulseGuiding: boolean read Get_IsPulseGuiding;
    property SiderealTime: Double read Get_SiderealTime;
    property Slewing: boolean read Get_Slewing;
    property TargetDeclination: Double read Get_TargetDeclination;
    property TargetRightAscension: Double read Get_TargetRightAscension;
    property UTCDate: TDateTime read Get_UTCDate;
    property PECCodeur: integer read Get_PECCodeur;
    property DeclinationRate: Double read Get_DeclinationRate
      write Set_DeclinationRate;
    property RightAscensionRate: Double read Get_RightAscensionRate
      write Set_RightAscensionRate;
    property RawPositionAlpha_arcsecCodeurs: Double
      read Get_RawPositionAlpha_arcsecCodeurs;
    property RawPositionAlphaInit_arcsecCodeurs: Double
      read Get_RawPositionAlphaInit_arcsecCodeurs;
    property RawPositionDelta_arcsecCodeurs: Double
      read Get_RawPositionDelta_arcsecCodeurs;
    property RawPositionDeltaInit_arcsecCodeurs: Double
      read Get_RawPositionDeltaInit_arcsecCodeurs;
  end;

  TTimerBacklash = class(TTimer)
    procedure TimerEvent(Sender: TObject);
  private
    Flag: integer;
    Alpha, Delta: boolean;
    { Private declarations }
  public
    Finished: boolean;
    { Public declarations }
  end;

  TTimerPark = class(TTimer)
    procedure TimerEvent(Sender: TObject);
  private
    { Private declarations }
    Flag: integer;
    AngleHour, Delta: Double;
  public
    Finished: boolean;
    { Public declarations }
  end;

  TTimerRetardateur = class(TTimer)
    procedure TimerEvent(Sender: TObject);
  private
    { Private declarations }
    Declanchement: Double;
    DabordAlpha, DabordDelta: boolean;
    AlphaCroissant, DeltaCroissant: boolean;
    MoveSteps: integer;
  public
    Finished: boolean;
    { Public declarations }
  end;

  TTimerPulse = class(THiResTimer)
    procedure TimerEvent(Sender: TObject);
  private
    { Private declarations }
  public
    StopOrderAlpha, StopOrderDecli: boolean;
    IsPulse: boolean;
    { Public declarations }
  end;

var
  Mount: TMount;
  Speeds: Tspeeds;
  TimerAlphaPulse: TTimerPulse;
  TimerDecliPulse: TTimerPulse;
  TimerBacklash: TTimerBacklash;
  TimerPark: TTimerPark;
  TimerRetardateur: TTimerRetardateur;

implementation

uses Setup32,
  Etat_Telescope,
  scan_mcmt,
  System.IniFiles,
  System.Win.Registry,
  System.Classes,
  ProcessBox_mcmtII, WinApi.Windows,
  Utils,
  Main,
  COMM,
  Vcl.Dialogs,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Graphics,
  System.Math,
  WinApi.ShlObj,
  UnitCalcul,
  IdGlobal,
  FeuRouge,
  FeuVert,
  VarGlobal;

Procedure CreateAllTimers;
Begin
  TimerAlphaPulse := TTimerPulse.Create(nil);
  TimerAlphaPulse.Enabled := false;
  TimerAlphaPulse.Resolution := 50;
  TimerAlphaPulse.OnTimer := TimerAlphaPulse.TimerEvent;
  TimerAlphaPulse.StopOrderAlpha := True; // for the stoptelescope order
  TimerAlphaPulse.StopOrderDecli := True; // for the stoptelescope order
  TimerAlphaPulse.IsPulse := false;

  TimerDecliPulse := TTimerPulse.Create(nil);
  TimerDecliPulse.Enabled := false;
  TimerDecliPulse.Resolution := 50;
  TimerDecliPulse.OnTimer := TimerDecliPulse.TimerEvent;
  TimerDecliPulse.StopOrderAlpha := false; // for the stoptelescope order
  TimerDecliPulse.StopOrderDecli := True; // for the stoptelescope order
  TimerDecliPulse.IsPulse := false;

  TimerRetardateur := TTimerRetardateur.Create(nil);
  TimerRetardateur.Enabled := false;
  TimerRetardateur.OnTimer := TimerRetardateur.TimerEvent;

  TimerBacklash := TTimerBacklash.Create(nil);
  TimerBacklash.Enabled := false;
  TimerBacklash.OnTimer := TimerBacklash.TimerEvent;

  TimerPark := TTimerPark.Create(nil);
  TimerPark.Enabled := false;
  TimerPark.OnTimer := TimerPark.TimerEvent;
End;

/// ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
Procedure DisableTimers;
begin
  Try
    If (TimerAlphaPulse <> nil) then
      TimerAlphaPulse.Enabled := false;
    if (TimerDecliPulse <> nil) then
      TimerDecliPulse.Enabled := false;
    if (TimerBacklash <> nil) then
      TimerBacklash.Enabled := false;
    if (TimerPark <> nil) then
      TimerPark.Enabled := false;
    if (TimerRetardateur <> nil) then
      TimerRetardateur.Enabled := false;
  Except
  End;
end;

/// ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
Procedure FreeAllTimers;
Begin
  TimerBacklash.Free;
  TimerDecliPulse.Free;
  TimerAlphaPulse.Free;
  TimerPark.Free;
  TimerRetardateur.Free;
End;

/// ///////////////////////////////
function Range24(H: Double): Double;
begin
  Result := H - 24 * Int(H / 24);
  if Result < 0 then
    Result := Result + 24;
end;

/// ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function ReturnVersionDLL_str(Index: integer): string;
Const
  VersionInfo: array [1 .. 8] of string = ('FileDescription', 'CompanyName',
    'FileVersion', 'InternalName', 'LegalCopyRight', 'OriginalFileName',
    'ProductName', 'ProductVersion');

  Version_Inconnue = 'Version inconnue !';
var

  Handle: DWord;
  Info: Pointer;
  InfoData: Pointer;
  InfoSize: longInt;
  DataLen: UInt;
  LangPtr: Pointer;
  InfoType: string;

begin
  Result := Version_Inconnue;

  Try
    InfoSize := GetFileVersionInfoSize(Pchar(McmtXX + '_ASCOM.exe'), Handle);

    If (InfoSize > 0) then
    begin
      GetMem(Info, InfoSize);
      Try
        If GetFileVersionInfo(Pchar(McmtXX + '_ASCOM.exe'), Handle, InfoSize,
          Info) then
        begin
          InfoType := VersionInfo[index];

          if VerQueryValue(Info, '\VarFileInfo\Translation', LangPtr, DataLen)
          then
            InfoType := Format('\StringFileInfo\%0.4x%0.4x\%s'#0,
              [LoWord(longInt(LangPtr^)), HiWord(longInt(LangPtr^)), InfoType]);
          if VerQueryValue(Info, @InfoType[1], InfoData, DataLen) then
            Result := StrPas(Pchar(InfoData)); // Based on FileVersion
        end;

      Finally
        FreeMem(Info, InfoSize);
      End;

    end;

  except
    Result := Version_Inconnue;
  end;
end;

/// ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

/// ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
procedure TMount.WriteToTrace(Data: string);
var
  Heure: string;
begin
  if TraceEnabled then
  Begin
    Heure := TimeToStr(now);
    if Form2.CheckBoxScroll.Checked then
    begin
      Form2.MemoTrace.Lines.Add(Heure + ' ' + Data);
    end
    else
    begin
      Form2.MemoTrace.Lines.beginupdate;
      Form2.MemoTrace.Lines.Add(Heure + ' ' + Data);
      Form2.MemoTrace.Lines.endupdate;
    end;

  End;
end;

/// ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

/// ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

procedure TMount.AbortSlew;
var
  i: integer;
Const
  procName = 'AbortSlew_Core';
  NiveauLog = 0;

begin
  LogEnterProc(procName, NiveauLog);
  TimerBacklash.Enabled := false;
  TimerRetardateur.Enabled := false;
  Try
    for i := 0 to 3 do
    begin
      if StopSlewing(C_Alpha) then
        break;
    end;
    for i := 0 to 3 do
    begin
      if StopSlewing(C_Delta) then
        break;
    end;
  Finally
  End;
  WriteToTrace('AbortSlew');
  LogEndProc(procName, NiveauLog);
end;

procedure TMount.ASK_FortelescopeOrientation(Latitude: Double);
var
  Form_Etat_Telescope: TForm_Etat_Telescope;
  Reg: TRegistry;
  ShowInterFace: boolean;
  Debut_Attente, tempo: longInt;

Const
  procName = 'ASK_FortelescopeOrientation';
  NiveauLog = 1;

begin
  Try
    ShowInterFace := True;

    Reg := TRegistry.Create;
    Reg.RootKey := HKEY_CURRENT_USER;

    If not(Reg.OpenKey('SOFTWARE\MCMT32\', false)) then
      Reg.OpenKey('SOFTWARE' + McmtXX, True);
    Try
      If ShowInterFace then
      begin
        Form_Etat_Telescope := TForm_Etat_Telescope.Create(Nil, Latitude);
        // XE3
        Try
          If TelescopeOuest then
          begin
            Logproc(procName, 'Telescope_Ouest', NiveauLog);
            Form_Etat_Telescope.RadiogroupEtatTelescope.ItemIndex := 1;
            if GerMountSetup.Monture_Allemande then
            begin
              Form_Etat_Telescope.Image_Retourne_Allemande.Visible := false;
              Form_Etat_Telescope.Label_Tube_Est_Allemande.Visible := false;
              Form_Etat_Telescope.Image_NonRetourne_Allemande.Visible := True;
              Form_Etat_Telescope.Label_Tube_Ouest_Allemande.Visible := True;
            end
            else
            Begin
              Form_Etat_Telescope.Image_Retourne_FerACheval.Visible := false;
              Form_Etat_Telescope.Label_Tube_Sous_Le_Pole_FerACheval.
                Visible := false;
              Form_Etat_Telescope.Image_NonRetourne_FerACheval.Visible := True;
              Form_Etat_Telescope.Label_Pointage_Normal_FerACheval.
                Visible := True;
            End
          end
          else
          begin
            Logproc(procName, 'Telescope_Est', NiveauLog);
            Form_Etat_Telescope.RadiogroupEtatTelescope.ItemIndex := 0;
            if GerMountSetup.Monture_Allemande then
            begin
              Form_Etat_Telescope.Image_Retourne_Allemande.Visible := True;
              Form_Etat_Telescope.Label_Tube_Est_Allemande.Visible := True;
              Form_Etat_Telescope.Image_NonRetourne_Allemande.Visible := false;
              Form_Etat_Telescope.Label_Tube_Ouest_Allemande.Visible := false;
            end
            else
            Begin
              Form_Etat_Telescope.Image_Retourne_FerACheval.Visible := True;
              Form_Etat_Telescope.Label_Tube_Sous_Le_Pole_FerACheval.
                Visible := True;
              Form_Etat_Telescope.Image_NonRetourne_FerACheval.Visible := false;
              Form_Etat_Telescope.Label_Pointage_Normal_FerACheval.
                Visible := false;
            End
          end;

          Form_Etat_Telescope.Top := Form_Etat_Telescope.Top -
            Form_Etat_Telescope.height;
          Form_Etat_Telescope.BringTofront;
          Form_Etat_Telescope.Show;

          Validation_OK := false;
          Debut_Attente := GetTickCount;
          while (not(Validation_OK) and (GetTickCount - Debut_Attente < 1000 *
            GerMountSetup.Delai_Decision)) do
          Begin
            tempo := GetTickCount;
            while GetTickCount - tempo < 100 do
              Application.ProcessMessages;
            Form_Etat_Telescope.label_CompteARebours.Caption :=
              IntToStr(GerMountSetup.Delai_Decision -
              trunc((GetTickCount - Debut_Attente) / 1000));
            Application.ProcessMessages;
          End;

          GerMountSetupSem.Enter;
          If (Form_Etat_Telescope.RadiogroupEtatTelescope.ItemIndex = 1) then
            GerMountSetup.TelescopeZenithOuest := True
          else
            GerMountSetup.TelescopeZenithOuest := false;
          GerMountSetupSem.Leave;

          // Save
          Reg.WriteBool('TelescopeZenithOuest', TelescopeOuest);
        Finally
          Form_Etat_Telescope.Free;
        End;
      end;

      // Reg.WriteInteger('Handle_Caller', Integer(Aowner));
      Reg.CloseKey;
    Finally
      Reg.Free;
    end;

  Except
    GerMountSetup.TelescopeZenithOuest := True;
    Logproc(procName, 'Telescope_Est', NiveauLog);
  End;
end;

/// ///////////////////////////////////////////////////////
Procedure TMount.CalculePositionMonture;
Const
  procName = 'CalculePositionMonture';
  NiveauLog = 1;
  (* Main thread only *)

Var
  L_DeltaPointage: Double;
  L_AlphaPointage: Double;

begin

  RetrieveDataAlphaDelta; // get position from hardware

  SectionSTSTel.Enter;
  L_AlphaPointage := STSTel.AlphaPointage;
  L_DeltaPointage := STSTel.DeltaPointage;
  SectionSTSTel.Leave;

  GerMountSetup.AngleHorairePointage := AH(Lieu.Long, L_AlphaPointage,
    SpeedIntMCMT.GMT);
  Logproc(procName, 'AngleHorairePointage = ' +
    FloatToStr(GerMountSetup.AngleHorairePointage), NiveauLog);

  { -Pi < AngleHorairePointage < +Pi }
  if TelescopeOuest then // Télescope non retourné
  begin
    GerMountSetup.LongitudeHorairePointage :=
      GerMountSetup.AngleHorairePointage + Pi_d_2;
    // -Pi/2 < LongitudeHorairePointage < +3*Pi/2 pour les montures Fer à cheval
    if (GerMountSetup.LongitudeHorairePointage > Pi) and GerMountSetup.Monture_Allemande
    then
      GerMountSetup.LongitudeHorairePointage :=
        GerMountSetup.LongitudeHorairePointage - T_2pi;
    // -Pi < LongitudeHorairePointage < +Pi  pour les montures allemandes
    GerMountSetup.AnglePolairePointage := Sign(Lieu.Lat) * Pi_d_2 -
      L_DeltaPointage;
  end
  else // Télescope retourné
  begin
    GerMountSetup.LongitudeHorairePointage :=
      GerMountSetup.AngleHorairePointage - Pi_d_2;
    // -3*Pi/2 < LongitudeHorairePointage < +Pi/2  à ce stade
    if GerMountSetup.LongitudeHorairePointage < -Pi then
      GerMountSetup.LongitudeHorairePointage :=
        GerMountSetup.LongitudeHorairePointage + T_2pi;
    // -Pi < LongitudeHorairePointage < +Pi  pour les montures allemandes
    if ((GerMountSetup.LongitudeHorairePointage < -Pi_d_2) and
      GerMountSetup.Monture_FerACheval) then
      GerMountSetup.LongitudeHorairePointage :=
        GerMountSetup.LongitudeHorairePointage + T_2pi;
    // -Pi/2 < LongitudeHorairePointage < +3*Pi/2 pour les montures Fer à cheval
    GerMountSetup.AnglePolairePointage := L_DeltaPointage -
      Sign(Lieu.Lat) * Pi_d_2;
  end;
  Logproc(procName, 'CalculePositionMonture->LongitudeHorairePointage=' +
    FloatToStr(GerMountSetup.LongitudeHorairePointage), NiveauLog);
  Logproc(procName, 'CalculePositionMonture->AnglePolairePointage    =' +
    FloatToStr(GerMountSetup.AnglePolairePointage), NiveauLog);
end;

/// ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function TMount.Calibrate(Alpha, Delta: Double): boolean; stdcall;
var
  AlphaRaw, DeltaRaw: longInt;
begin
  Result := ERROR;
  If (IsAxisSlewing_Backlash(C_Alpha) = false) then
  begin
    If GerMountSetup.Monture_Allemande or GerMountSetup.Monture_FerACheval then
    begin

      // Cannot be put like that here because this can be asked during image
      // recentering for instance
      // Put something more intelligent...
      // ASK_FortelescopeOrientation(Nil);

      If TelescopeOuest then
      begin
        Delta := Pi - Delta;
        Alpha := Alpha + Pi;
      end;
    end;

    Remet2Pi(Alpha);
    ReadAlphaDeltaEncoder(AlphaRaw, DeltaRaw);

    SectionSTSTel.Enter;
    Try
      STSTel.AlphaRawPrevious := AlphaRaw;
      STSTel.DeltaRawPrevious := DeltaRaw;

      STSTel.AlphaCodeurInit := T_2pi * frac(AlphaRaw / SpeedIntMCMT.Resol_AD);
      STSTel.DeltaCodeurInit := T_2pi * frac(DeltaRaw / SpeedIntMCMT.Resol_DEC);
      STSTel.AlphaInit := Alpha;
      STSTel.DeltaInit := Delta;
      if (STSTel.DeltaInit < 0) then
        STSTel.DeltaInit := T_2pi + STSTel.DeltaInit;

      STSTel.Alpha := Alpha;
      STSTel.Delta := Delta;

      STSTel.FirstTime := now;
      STSTel.atime := now;

    Finally
      SectionSTSTel.Leave;
    end;
    Result := NOERROR;
  end;
end;

/// ///////////////////////////////////////////////////////////////////////////
constructor TMount.Create;
begin
  inherited;
  FLock := TCriticalSection.Create;
  FDeclination := 45;
  FHourAngle := 0;
end;

destructor TMount.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure TMount.DoConnect;
Const
  procName = 'Set_Connected';
  NiveauLog = 0;

var
  astring, receivestring: ShortString;
  FileIni: TIniFile;
  Park_AH, Park_Dec, valueDouble: Double;
  AutoComPort, found, Ok, ValueBool: boolean;
  retour, i, ValueInt: integer;
  Mj_ra, Mn_ra, Mi_ra, Mj_dc, Mn_dc, Mi_dc: byte;
  ValueLong: longInt;
  TimeZone: TTimeZoneInformation;
  Reg: TRegistry;
  NumCOMp: byte;
  KeyHandle: HKEY;
  TmpPorts: TStringList;
  Form_scan_mcmt: TForm_scan_mcmt;
  ProcessingBox: TProcessingBox;
  STrace: String;
  SFolder: pItemIDList;
  SpecialPath: Array [0 .. MAX_PATH] Of Char;
  f: TextFile;
begin
  Park_AH := 0;
  Park_Dec := 0;
  FormatSettings.Decimalseparator := '.';
  AutoComPort := True;
  retour := GetTimeZoneInformation(TimeZone);
  case retour of
    TIME_ZONE_ID_UNKNOWN:
      SpeedIntMCMT.GMT := TimeZone.Bias div 60;
    TIME_ZONE_ID_STANDARD:
      SpeedIntMCMT.GMT := (TimeZone.Bias + TimeZone.StandardBias) div 60;
    TIME_ZONE_ID_DAYLIGHT:
      SpeedIntMCMT.GMT := (TimeZone.Bias + TimeZone.DaylightBias) div 60;
  else
    AscomError('Erreur Fatale : Librairie ' + Version +
      ' "GetTimeZoneInformation" a échoué !', E_DRIVER);
  end;
  SHGetFolderLocation(Form2.Handle, CSIDL_PERSONAL, 0,
    SHGFP_TYPE_CURRENT, SFolder);
  SHGetPathFromIDList(SFolder, SpecialPath);
  // on vérifie l'existence du fichier et en cas de besoin on le crée
  FileIni := TIniFile.Create(return_MCMT_StoreIniFilePath);
  Reg := TRegistry.Create;
  Try
    Reg.RootKey := HKEY_CURRENT_USER;
    if not(Reg.OpenKey('SOFTWARE\MCMT32\', false)) then
      Reg.OpenKey('SOFTWARE\MCMT32\', True);
    // Principe :
    // Si le fichier INI n'existe pas, charge les parametres depuis la base de registres
    LogEnabled := false;
    if Reg.ValueExists('LogEnabled') then
      LogEnabled := Reg.ReadBool('LogEnabled');
    NiveauGlobalLog := 0;
    if Reg.ValueExists('NiveauLog') then
      NiveauGlobalLog := Reg.ReadInteger('NiveauLog')
    else
    begin
      NiveauGlobalLog := 0;
      Reg.WriteInteger('NiveauLog', NiveauGlobalLog);
    end;
    SimulatorEnabled := false;
    if Reg.ValueExists('SimulatorEnabled') then
      SimulatorEnabled := Reg.ReadBool('SimulatorEnabled');
    TraceEnabled := false;
    if Reg.ValueExists('TraceEnabled') then
      TraceEnabled := Reg.ReadBool('TraceEnabled');
    if Reg.ValueExists('MCMT2021') then
      MCMT2021 := Reg.ReadBool('MCMT2021')
    else
    begin
      MCMT2021 := FileIni.ReadBool('Parameters', 'MCMT2021', false);
      Reg.WriteBool('MCMT2021', MCMT2021);
    end;
    if not(MCMT2021) then
      Version := 'MCMT32'
    else
      Version := 'MCMT2021';

    If Reg.ValueExists('Port') then
    begin
      NumCOMp := Reg.ReadInteger('Port');
      Try
        AutoComPort := Reg.ReadBool('FindAutoPort');
      Except
        AutoComPort := True;
      End;
    end
    else
    begin
      NumCOMp := FileIni.ReadInteger('Configuration', 'Port', 1);
      Reg.WriteInteger('Port', NumCOMp);
    end;
    If Reg.ValueExists('TimeOutMs_ConnectionsWrite') then
    begin
      TimeOutMs_ConnectionsWrite :=
        Reg.ReadInteger('TimeOutMs_ConnectionsWrite');
      If TimeOutMs_ConnectionsWrite < 100 then
        TimeOutMs_ConnectionsWrite := 100;
      If TimeOutMs_ConnectionsWrite > 5000 then
        TimeOutMs_ConnectionsWrite := 5000;
    end;
    If Reg.ValueExists('TimeOutMs_ConnectionsRead') then
    begin
      TimeOutMs_ConnectionsRead := Reg.ReadInteger('TimeOutMs_ConnectionsRead');
      If TimeOutMs_ConnectionsRead < 100 then
        TimeOutMs_ConnectionsRead := 100;
      If TimeOutMs_ConnectionsRead > 5000 then
        TimeOutMs_ConnectionsRead := 5000;
    end;
    If Reg.ValueExists('PurgeCommMethod') then
      PurgeCommMethod := Reg.ReadBool('PurgeCommMethod');
    If PurgeCommMethod then
      Logproc(procName, 'PurgeComm enabled, fileflushbuffer disabled !',
        NiveauLog)
    else
      Logproc(procName, 'PurgeComm disabled, fileflushbuffer enabled !',
        NiveauLog);
    if Reg.ValueExists('LastDelta') then
      STSTel.Delta := Reg.ReadFloat('LastDelta')
    else
    begin
      STSTel.Delta := strtofloat(FileIni.ReadString('Configuration',
        'LastDelta', '0'));
      Reg.WriteFloat('LastDelta', STSTel.Delta);
    end;
    if Reg.ValueExists('LastAlpha') then
      STSTel.Alpha := Reg.ReadFloat('LastAlpha')
    else
    begin
      STSTel.Alpha := strtofloat(FileIni.ReadString('Configuration',
        'LastAlpha', '0'));
      Reg.WriteFloat('LastAlpha', STSTel.Alpha);
    end;
    if Reg.ValueExists('DIR_AD') then
      SpeedIntMCMT.Inv_Codeur_AD := Reg.ReadBool('DIR_AD')
    else
    begin
      SpeedIntMCMT.Inv_Codeur_AD := FileIni.ReadBool('Parameters',
        'DIR_AD', false);
      Reg.WriteBool('DIR_AD', SpeedIntMCMT.Inv_Codeur_AD);
    end;
    if Reg.ValueExists('DIR_DEC') then
      SpeedIntMCMT.Inv_Codeur_DEC := Reg.ReadBool('DIR_DEC')
    else
    begin
      SpeedIntMCMT.Inv_Codeur_DEC := FileIni.ReadBool('Parameters',
        'DIR_DEC', false);
      Reg.WriteBool('DIR_DEC', SpeedIntMCMT.Inv_Codeur_DEC);
    end;
    if Reg.ValueExists('Resol_AD') then
      SpeedIntMCMT.Resol_AD := Reg.ReadInteger('Resol_AD')
    else
    begin
      SpeedIntMCMT.Resol_AD := FileIni.ReadInteger('Parameters',
        'Resol_AD', 4608000);
      Reg.WriteInteger('Resol_AD', SpeedIntMCMT.Resol_AD);
    end;
    if (SpeedIntMCMT.Resol_AD = 0) then
      raise Exception.Create
        ('Fatal : La résolution en Alpha est nulle ! Verifier dans le panneau de configuration...');

    if Reg.ValueExists('Microstep_AD') then
      SpeedIntMCMT.Microstep_AD := Reg.ReadInteger('Microstep_AD')
    else
    begin
      SpeedIntMCMT.Microstep_AD := FileIni.ReadInteger('Parameters',
        'Microstep_AD', 128);
      Reg.WriteInteger('Microstep_AD', SpeedIntMCMT.Microstep_AD);
    end;

    if Reg.ValueExists('Step_AD') then
      SpeedIntMCMT.Step_AD := Reg.ReadInteger('Step_AD')
    else
    begin
      SpeedIntMCMT.Step_AD := FileIni.ReadInteger('Parameters', 'Step_AD', 200);
      Reg.WriteInteger('Step_AD', SpeedIntMCMT.Step_AD);
    end;

    if Reg.ValueExists('ReducAlpha') then
      SpeedIntMCMT.Reduc_AD := Reg.ReadFloat('ReducAlpha')
    else
    begin
      SpeedIntMCMT.Reduc_AD := FileIni.ReadFloat('Parameters',
        'ReducAlpha', 360);
      Reg.WriteFloat('ReducAlpha', SpeedIntMCMT.Reduc_AD);
    end;

    SpeedIntMCMT.MPasParTour_AD := SpeedIntMCMT.Microstep_AD *
      SpeedIntMCMT.Step_AD;

    if Reg.ValueExists('Resol_DEC') then
      SpeedIntMCMT.Resol_DEC := Reg.ReadInteger('Resol_DEC')
    else
    begin
      SpeedIntMCMT.Resol_DEC := FileIni.ReadInteger('Parameters',
        'Resol_DEC', 4608000);
      Reg.WriteInteger('Resol_DEC', SpeedIntMCMT.Resol_DEC);
    end;
    if (SpeedIntMCMT.Resol_DEC = 0) then
      raise Exception.Create
        ('Fatal : La résolution en Delta est nulle ! Verifier dans le panneau de configuration...');

    if Reg.ValueExists('Microstep_DEC') then
      SpeedIntMCMT.Microstep_DEC := Reg.ReadInteger('Microstep_DEC')
    else
    begin
      SpeedIntMCMT.Microstep_DEC := FileIni.ReadInteger('Parameters',
        'Microstep_DEC', 128);
      Reg.WriteInteger('Microstep_DEC', SpeedIntMCMT.Microstep_DEC);
    end;

    if Reg.ValueExists('Step_DEC') then
      SpeedIntMCMT.Step_DEC := Reg.ReadInteger('Step_DEC')
    else
    begin
      SpeedIntMCMT.Step_DEC := FileIni.ReadInteger('Parameters',
        'Step_DEC', 200);
      Reg.WriteInteger('Step_DEC', SpeedIntMCMT.Step_DEC);
    end;

    SpeedIntMCMT.MPasParTour_DEC := SpeedIntMCMT.Microstep_DEC *
      SpeedIntMCMT.Step_DEC;

    if Reg.ValueExists('V_Guidage_AD') then
      SpeedIntMCMT.V_Guidage_AD := Reg.ReadFloat('V_Guidage_AD')
    else
    begin
      SpeedIntMCMT.V_Guidage_AD :=
        strtofloat(FileIni.ReadString('Parameters', 'V_Guidage_AD', '1'));
      Reg.WriteFloat('V_Guidage_AD', SpeedIntMCMT.V_Guidage_AD);
    end;
    fPeriodeFondamentale := Reg.ReadFloat('V_Guidage_AD');
    if fPeriodeFondamentale <> 0 then
      fPeriodeFondamentale := SpeedIntMCMT.MPasParTour_DEC /
        fPeriodeFondamentale * 15.04
    else
      fPeriodeFondamentale := 1;
    SpeedIntMCMT.V_Guidage_AD_SID := SpeedIntMCMT.V_Guidage_AD;
    if Reg.ValueExists('V_Guidage_DEC') then
      SpeedIntMCMT.V_Guidage_DEC := Reg.ReadFloat('V_Guidage_DEC')
    else
    begin
      SpeedIntMCMT.V_Guidage_DEC :=
        strtofloat(FileIni.ReadString('Parameters', 'V_Guidage_DEC', '1'));
      Reg.WriteFloat('V_Guidage_DEC', SpeedIntMCMT.V_Guidage_DEC);
    end;
    if Reg.ValueExists('V_Corr_P_AD') then
      SpeedIntMCMT.V_Corr_P_AD := Reg.ReadFloat('V_Corr_P_AD')
    else
    begin
      SpeedIntMCMT.V_Corr_P_AD :=
        strtofloat(FileIni.ReadString('Parameters', 'V_Corr_P_AD', '1'));
      Reg.WriteFloat('V_Corr_P_AD', SpeedIntMCMT.V_Corr_P_AD);
    end;
    if Reg.ValueExists('V_Corr_P_DEC') then
      SpeedIntMCMT.V_Corr_P_DEC := Reg.ReadFloat('V_Corr_P_DEC')
    else
    begin
      SpeedIntMCMT.V_Corr_P_DEC :=
        strtofloat(FileIni.ReadString('Parameters', 'V_Corr_P_DEC', '1'));
      Reg.WriteFloat('V_Corr_P_DEC', SpeedIntMCMT.V_Corr_P_DEC);
    end;
    if Reg.ValueExists('V_Corr_M_AD') then
      SpeedIntMCMT.V_Corr_M_AD := Reg.ReadFloat('V_Corr_M_AD')
    else
    begin
      SpeedIntMCMT.V_Corr_M_AD :=
        strtofloat(FileIni.ReadString('Parameters', 'V_Corr_M_AD', '1'));
      Reg.WriteFloat('V_Corr_M_AD', SpeedIntMCMT.V_Corr_M_AD);
    end;
    if Reg.ValueExists('V_Corr_M_DEC') then
      SpeedIntMCMT.V_Corr_M_DEC := Reg.ReadFloat('V_Corr_M_DEC')
    else
    begin
      SpeedIntMCMT.V_Corr_M_DEC :=
        strtofloat(FileIni.ReadString('Parameters', 'V_Corr_M_DEC', '1'));
      Reg.WriteFloat('V_Corr_M_DEC', SpeedIntMCMT.V_Corr_M_DEC);
    end;
    if Reg.ValueExists('V_Point_L_AD') then
      SpeedIntMCMT.V_Point_L_AD := Reg.ReadFloat('V_Point_L_AD')
    else
    begin
      SpeedIntMCMT.V_Point_L_AD :=
        strtofloat(FileIni.ReadString('Parameters', 'V_Point_L_AD', '1'));
      Reg.WriteFloat('V_Point_L_AD', SpeedIntMCMT.V_Point_L_AD);
    end;
    if Reg.ValueExists('V_Point_L_DEC') then
      SpeedIntMCMT.V_Point_L_DEC := Reg.ReadFloat('V_Point_L_DEC')
    else
    begin
      SpeedIntMCMT.V_Point_L_DEC :=
        strtofloat(FileIni.ReadString('Parameters', 'V_Point_L_DEC', '1'));
      Reg.WriteFloat('V_Point_L_DEC', SpeedIntMCMT.V_Point_L_DEC);
    end;
    if Reg.ValueExists('V_Point_R_AD') then
      SpeedIntMCMT.V_Point_R_AD := Reg.ReadFloat('V_Point_R_AD')
    else
    begin
      SpeedIntMCMT.V_Point_R_AD :=
        strtofloat(FileIni.ReadString('Parameters', 'V_Point_R_AD', '1'));
      Reg.WriteFloat('V_Point_R_AD', SpeedIntMCMT.V_Point_R_AD);
    end;
    if Reg.ValueExists('V_Point_R_DEC') then
      SpeedIntMCMT.V_Point_R_DEC := Reg.ReadFloat('V_Point_R_DEC')
    else
    begin
      SpeedIntMCMT.V_Point_R_DEC :=
        strtofloat(FileIni.ReadString('Parameters', 'V_Point_R_DEC', '1'));
      Reg.WriteFloat('V_Point_R_DEC', SpeedIntMCMT.V_Point_R_DEC);
    end;
    if Reg.ValueExists('Accel_AD') then
      SpeedIntMCMT.Accel_AD := Reg.ReadInteger('Accel_AD')
    else
    begin
      SpeedIntMCMT.Accel_AD :=
        strtoint(FileIni.ReadString('Parameters', 'Accel_AD', '0'));
      Reg.WriteInteger('Accel_AD', SpeedIntMCMT.Accel_AD);
    end;
    if Reg.ValueExists('Accel_DEC') then
      SpeedIntMCMT.Accel_DEC := Reg.ReadInteger('Accel_DEC')
    else
    begin
      SpeedIntMCMT.Accel_DEC :=
        strtoint(FileIni.ReadString('Parameters', 'Accel_DEC', '0'));
      Reg.WriteInteger('Accel_DEC', SpeedIntMCMT.Accel_DEC);
    end;
    if Reg.ValueExists('Backlash_Activated') then
      BackLash.Activated := Reg.ReadBool('Backlash_Activated')
    else
    begin
      BackLash.Activated := FileIni.ReadBool('Parameters',
        'Backlash_Activated', false);
      Reg.WriteBool('Backlash_Activated', BackLash.Activated);
    end;
    if Reg.ValueExists('Backlash') then
      BackLash.Value := Reg.ReadFloat('Backlash')
    else
    begin
      BackLash.Value := strtofloat(FileIni.ReadString('Parameters',
        'Backlash', '20'));
      Reg.WriteFloat('Backlash', BackLash.Value);
    end;
    if Reg.ValueExists('Backlash_Delta_Mode') then
      BackLash.Delta_Mode := Reg.ReadInteger('Backlash_Delta_Mode')
    else
    begin
      BackLash.Delta_Mode := FileIni.ReadInteger('Parameters',
        'Backlash_Delta_Mode', 0);
      Reg.WriteInteger('Backlash_Delta_Mode', BackLash.Delta_Mode);
    end;
    if Reg.ValueExists('Backlash_Pause') then
      BackLash.Pause := Reg.ReadInteger('Backlash_Pause')
    else
    begin
      BackLash.Pause := FileIni.ReadInteger('Parameters', 'Backlash_Pause',
        0) * 1000;
      Reg.WriteInteger('Backlash_Pause', BackLash.Pause);
    end;
    if Reg.ValueExists('Park_AH') then
      Park_AH := Reg.ReadFloat('Park_AH')
    else
    begin
      Park_AH := FileIni.ReadFloat('ParkMode', 'AH', 0);
      Reg.WriteFloat('Park_AH', Park_AH);
    end;
    Form2.SpinEditParkAHh.Value := trunc(RadToDeg(Park_AH) / 15);
    Form2.SpinEditParkAHm.Value :=
      round(abs(frac(RadToDeg(Park_AH) / 15) * 60));
    if Reg.ValueExists('Park_Dec') then
      Park_Dec := Reg.ReadFloat('Park_Dec')
    else
    begin
      Park_Dec := FileIni.ReadFloat('ParkMode', 'DEC', 0);
      Reg.WriteFloat('Park_Dec', Park_Dec);
    end;
    Form2.SpinEditParkDECd.Value := trunc(RadToDeg(Park_Dec));
    Form2.SpinEditParkDECm.Value := round(abs(frac(RadToDeg(Park_Dec)) * 60));
    // PARAMETRES DE POINTAGE  **********************************************

    try
      GerMountSetup.Delai_Decision := Reg.ReadInteger('Delai_Decision');
    except
      GerMountSetup.Delai_Decision := FileIni.ReadInteger('Pointage',
        'Delai_Decision', 0);
      Reg.WriteInteger('Delai_Decision', GerMountSetup.Delai_Decision);
    end;

    if Reg.ValueExists('Declinaison_Polaire_Limite') then
      GerMountSetup.Declinaison_Polaire_Limite :=
        Reg.ReadFloat('Declinaison_Polaire_Limite')
    else
    begin
      GerMountSetup.Declinaison_Polaire_Limite := FileIni.ReadFloat('Pointage',
        'Declinaison_Polaire_Limite', 90);
      Reg.WriteFloat('Declinaison_Polaire_Limite',
        GerMountSetup.Declinaison_Polaire_Limite);
    end;

    if Reg.ValueExists('Passage_Interdit') then
      GerMountSetup.Passage_Interdit := Reg.ReadBool('Passage_Interdit')
    else
    begin
      GerMountSetup.Passage_Interdit := FileIni.ReadBool('Pointage',
        'Passage_Interdit', false);
      Reg.WriteBool('Passage_Interdit', GerMountSetup.Passage_Interdit);
    end;
    if Reg.ValueExists('Monture_Allemande') then
      GerMountSetup.Monture_Allemande := Reg.ReadBool('Monture_Allemande')
    else
    begin
      GerMountSetup.Monture_Allemande := FileIni.ReadBool('Pointage',
        'Monture_Allemande', false);
      Reg.WriteBool('Monture_Allemande', GerMountSetup.Monture_Allemande);
    end;
    if Reg.ValueExists('Angle_horaire_critique_Est') then
      GerMountSetup.Angle_horaire_critique_Est :=
        Reg.ReadFloat('Angle_horaire_critique_Est')
    else
    begin
      GerMountSetup.Angle_horaire_critique_Est := FileIni.ReadFloat('Pointage',
        'Angle_horaire_critique_Est', 0);
      Reg.WriteFloat('Angle_horaire_critique_Est',
        GerMountSetup.Angle_horaire_critique_Est);
    end;

    if Reg.ValueExists('Angle_horaire_critique_Ouest') then
      GerMountSetup.Angle_horaire_critique_Ouest :=
        Reg.ReadFloat('Angle_horaire_critique_Ouest')
    else
    begin
      GerMountSetup.Angle_horaire_critique_Ouest :=
        FileIni.ReadFloat('Pointage', 'Angle_horaire_critique_Ouest', 0);
      Reg.WriteFloat('Angle_horaire_critique_Ouest',
        GerMountSetup.Angle_horaire_critique_Ouest);
    end;

    if Reg.ValueExists('Angle_horaire_Retournement') then
      GerMountSetup.Angle_Horaire_Retournement :=
        Reg.ReadFloat('Angle_horaire_Retournement')
    else
    begin
      GerMountSetup.Angle_Horaire_Retournement := FileIni.ReadFloat('Pointage',
        'Angle_horaire_Retournement', 0);
      Reg.WriteFloat('Angle_horaire_Retournement',
        GerMountSetup.Angle_Horaire_Retournement);
    end;

    if Reg.ValueExists('Rayon_minimal') then
      GerMountSetup.Rayon_minimal := Reg.ReadFloat('Rayon_minimal')
    else
    begin
      GerMountSetup.Rayon_minimal := FileIni.ReadFloat('Pointage',
        'Rayon_minimal', 0);
      Reg.WriteFloat('Rayon_minimal', GerMountSetup.Rayon_minimal);
    end;

    if Reg.ValueExists('Retournement_Autorise') then
      GerMountSetup.Retournement_Autorise :=
        Reg.ReadBool('Retournement_Autorise')
    else
    begin
      GerMountSetup.Retournement_Autorise := FileIni.ReadBool('Pointage',
        'Retournement_Autorise', false);
      Reg.WriteBool('Retournement_Autorise',
        GerMountSetup.Retournement_Autorise);
    end;

    if Reg.ValueExists('Declinaison_Critique_Est') then
      GerMountSetup.Declinaison_critique_Est :=
        Reg.ReadFloat('Declinaison_Critique_Est')
    else
    begin
      GerMountSetup.Declinaison_critique_Est := FileIni.ReadFloat('Pointage',
        'Declinaison_Critique_Est', 0);
      Reg.WriteFloat('Declinaison_Critique_Est',
        GerMountSetup.Declinaison_critique_Est);
    end;

    if Reg.ValueExists('Declinaison_Critique_Ouest') then
      GerMountSetup.Declinaison_critique_Ouest :=
        Reg.ReadFloat('Declinaison_Critique_Ouest')
    else
    begin
      GerMountSetup.Declinaison_critique_Ouest := FileIni.ReadFloat('Pointage',
        'Declinaison_Critique_Ouest', 0);
      Reg.WriteFloat('Declinaison_Critique_Ouest',
        GerMountSetup.Declinaison_critique_Ouest);
    end;

    if Reg.ValueExists('TelescopeZenithOuest') // Télescope non retourné
    then
      GerMountSetup.TelescopeZenithOuest := Reg.ReadBool('TelescopeZenithOuest')
    else
      GerMountSetup.TelescopeZenithOuest := false;
    if Reg.ValueExists('Monture_FerACheval') then
      GerMountSetup.Monture_FerACheval := Reg.ReadBool('Monture_FerACheval')
    else
    begin
      GerMountSetup.Monture_FerACheval := FileIni.ReadBool('Pointage',
        'Monture_FerACheval', false);
      Reg.WriteBool('Monture_FerACheval', GerMountSetup.Monture_FerACheval);
    end;

    if Reg.ValueExists('Angle_horaire_limite_Est_FerACheval') then
      GerMountSetup.AngleHoraireLimiteEst_FerACheval :=
        Reg.ReadFloat('Angle_horaire_limite_Est_FerACheval')
    else
    begin
      GerMountSetup.AngleHoraireLimiteEst_FerACheval :=
        FileIni.ReadFloat('Pointage', 'Angle_horaire_limite_Est_FerACheval', 0);
      Reg.WriteFloat('Angle_horaire_limite_Est_FerACheval',
        GerMountSetup.AngleHoraireLimiteEst_FerACheval);
    end;

    if Reg.ValueExists('Angle_horaire_limite_Ouest_FerACheval') then
      GerMountSetup.AngleHoraireLimiteOuest_FerACheval :=
        Reg.ReadFloat('Angle_horaire_limite_Ouest_FerACheval')
    else
    begin
      GerMountSetup.AngleHoraireLimiteOuest_FerACheval :=
        FileIni.ReadFloat('Pointage',
        'Angle_horaire_limite_Ouest_FerACheval', 0);
      Reg.WriteFloat('Angle_horaire_limite_Ouest_FerACheval',
        GerMountSetup.AngleHoraireLimiteOuest_FerACheval);
    end;

    if Reg.ValueExists('Declinaison_Limite_FerACheval') then
      GerMountSetup.DeclinaisonLimite_FerACheval :=
        Reg.ReadFloat('Declinaison_Limite_FerACheval')
    else
    begin
      GerMountSetup.DeclinaisonLimite_FerACheval :=
        FileIni.ReadFloat('Pointage', 'Declinaison_Limite_FerACheval', 0);
      Reg.WriteFloat('Declinaison_Limite_FerACheval',
        GerMountSetup.DeclinaisonLimite_FerACheval);
    end;

    if Reg.ValueExists('Longitude') then
      Lieu.Long := Reg.ReadFloat('Longitude')
    else
      Lieu.Long := 0;
    if Reg.ValueExists('Latitude') then
      Lieu.Lat := Reg.ReadFloat('Latitude')
    else
      Lieu.Lat := 0;
    if Reg.ValueExists('Altitude') then
      Lieu.Alt := Reg.ReadFloat('Altitude')
    else
      Lieu.Alt := 0;
    BackLash.Saved_Park := BackLash.Activated;
    BackLash.StepAD := round(SpeedIntMCMT.Resol_AD * BackLash.Value / 60 / 360);
    BackLash.StepDEC := round(SpeedIntMCMT.Resol_DEC * BackLash.Value /
      60 / 360);

    if Reg.ValueExists('King_Activated') then
    begin
      KING_Activated := Reg.ReadBool('King_Activated');
    end
    else
    begin
      KING_Activated := FileIni.ReadBool('Parameters', 'King', false);
      Reg.WriteBool('King_Activated', KING_Activated);
    end;

    if Reg.ValueExists('External_PEC') then
    begin
      ExternalMCMT_PEC.Activated := Reg.ReadBool('External_PEC');
    end
    else
    begin
      ExternalMCMT_PEC.Activated := FileIni.ReadBool('Parameters',
        'External_PEC', false);
      Reg.WriteBool('External_PEC', ExternalMCMT_PEC.Activated);
    end;
    // if Reg.ValueExists('Periode0') then
    // ExternalMCMT_PEC.Periode[0]:=Reg.ReadFloat('Periode0')
    // else
    // begin
    // ExternalMCMT_PEC.Periode[0]:=FileIni.ReadFloat('Parameters','Periode0',0);
    // Reg.WriteFloat('Periode0',ExternalMCMT_PEC.Periode[0]);
    // end;
    if Reg.ValueExists('Ordre0') then
      ExternalMCMT_PEC.Ordre[0] := Reg.ReadInteger('Ordre0')
    else
    begin
      ExternalMCMT_PEC.Ordre[0] := FileIni.ReadInteger('Parameters',
        'Ordre0', 1);
      Reg.WriteInteger('Ordre0', ExternalMCMT_PEC.Ordre[0]);
    end;
    if Reg.ValueExists('Ordre1') then
      ExternalMCMT_PEC.Ordre[1] := Reg.ReadInteger('Ordre1')
    else
    begin
      ExternalMCMT_PEC.Ordre[1] := FileIni.ReadInteger('Parameters',
        'Ordre1', 2);
      Reg.WriteInteger('Ordre1', ExternalMCMT_PEC.Ordre[1]);
    end;
    if Reg.ValueExists('Ordre2') then
      ExternalMCMT_PEC.Ordre[2] := Reg.ReadInteger('Ordre2')
    else
    begin
      ExternalMCMT_PEC.Ordre[2] := FileIni.ReadInteger('Parameters',
        'Ordre2', 3);
      Reg.WriteInteger('Ordre2', ExternalMCMT_PEC.Ordre[2]);
    end;
    if Reg.ValueExists('Ordre3') then
      ExternalMCMT_PEC.Ordre[3] := Reg.ReadInteger('Ordre3')
    else
    begin
      ExternalMCMT_PEC.Ordre[3] := FileIni.ReadInteger('Parameters',
        'Ordre3', 4);
      Reg.WriteInteger('Ordre3', ExternalMCMT_PEC.Ordre[3]);
    end;
    if Reg.ValueExists('Periode1') then
      ExternalMCMT_PEC.Periode[1] := Reg.ReadFloat('Periode1')
    else
    begin
      ExternalMCMT_PEC.Periode[1] := FileIni.ReadFloat('Parameters',
        'Periode1', 0);
      Reg.WriteFloat('Periode1', ExternalMCMT_PEC.Periode[1]);
    end;
    if Reg.ValueExists('Periode2') then
      ExternalMCMT_PEC.Periode[2] := Reg.ReadFloat('Periode2')
    else
    begin
      ExternalMCMT_PEC.Periode[2] := FileIni.ReadFloat('Parameters',
        'Periode2', 0);
      Reg.WriteFloat('Periode2', ExternalMCMT_PEC.Periode[2]);
    end;
    if Reg.ValueExists('Periode3') then
      ExternalMCMT_PEC.Periode[3] := Reg.ReadFloat('Periode3')
    else
    begin
      ExternalMCMT_PEC.Periode[3] := FileIni.ReadFloat('Parameters',
        'Periode3', 0);
      Reg.WriteFloat('Periode3', ExternalMCMT_PEC.Periode[3]);
    end;
    if Reg.ValueExists('Phase0') then
      ExternalMCMT_PEC.Phase[0] := Reg.ReadFloat('Phase0')
    else
    begin
      ExternalMCMT_PEC.Phase[0] := FileIni.ReadFloat('Parameters', 'Phase0', 0);
      Reg.WriteFloat('Phase0', ExternalMCMT_PEC.Phase[0]);
    end;
    if Reg.ValueExists('Phase1') then
      ExternalMCMT_PEC.Phase[1] := Reg.ReadFloat('Phase1')
    else
    begin
      ExternalMCMT_PEC.Phase[1] := FileIni.ReadFloat('Parameters', 'Phase1', 0);
      Reg.WriteFloat('Phase1', ExternalMCMT_PEC.Phase[1]);
    end;
    if Reg.ValueExists('Phase2') then
      ExternalMCMT_PEC.Phase[2] := Reg.ReadFloat('Phase2')
    else
    begin
      ExternalMCMT_PEC.Phase[2] := FileIni.ReadFloat('Parameters', 'Phase2', 0);
      Reg.WriteFloat('Phase2', ExternalMCMT_PEC.Phase[2]);
    end;
    if Reg.ValueExists('Phase3') then
      ExternalMCMT_PEC.Phase[3] := Reg.ReadFloat('Phase3')
    else
    begin
      ExternalMCMT_PEC.Phase[3] := FileIni.ReadFloat('Parameters', 'Phase3', 0);
      Reg.WriteFloat('Phase3', ExternalMCMT_PEC.Phase[3]);
    end;
    if Reg.ValueExists('Amplitude0') then
      ExternalMCMT_PEC.Amplitude[0] := Reg.ReadFloat('Amplitude0')
    else
    begin
      ExternalMCMT_PEC.Amplitude[0] := FileIni.ReadFloat('Parameters',
        'Amplitude0', 0);
      Reg.WriteFloat('Amplitude0', ExternalMCMT_PEC.Amplitude[0]);
    end;
    if Reg.ValueExists('Amplitude1') then
      ExternalMCMT_PEC.Amplitude[1] := Reg.ReadFloat('Amplitude1')
    else
    begin
      ExternalMCMT_PEC.Amplitude[1] := FileIni.ReadFloat('Parameters',
        'Amplitude1', 0);
      Reg.WriteFloat('Amplitude1', ExternalMCMT_PEC.Amplitude[1]);
    end;
    if Reg.ValueExists('Amplitude2') then
      ExternalMCMT_PEC.Amplitude[2] := Reg.ReadFloat('Amplitude2')
    else
    begin
      ExternalMCMT_PEC.Amplitude[2] := FileIni.ReadFloat('Parameters',
        'Amplitude2', 0);
      Reg.WriteFloat('Amplitude2', ExternalMCMT_PEC.Amplitude[2]);
    end;
    if Reg.ValueExists('Amplitude3') then
      ExternalMCMT_PEC.Amplitude[3] := Reg.ReadFloat('Amplitude3')
    else
    begin
      ExternalMCMT_PEC.Amplitude[3] := FileIni.ReadFloat('Parameters',
        'Amplitude3', 0);
      Reg.WriteFloat('Amplitude3', ExternalMCMT_PEC.Amplitude[3]);
    end;
    Reg.CloseKey;
  Finally
    Reg.Free;
    FileIni.Free;
  end;

  If AutoComPort then
  Begin
    TmpPorts := TStringList.Create;
    Try
      EnumComPorts(TmpPorts);
      if (TmpPorts.Count > 0) then
      begin

        Try
          Form_scan_mcmt := TForm_scan_mcmt.Create(Nil, TmpPorts);
          // XE3
        Except
          // AOwner error
          AscomError('Erreur interne DLL d''interface sur AOwner !', E_DRIVER);
        End;
        Form_scan_mcmt._Show_;
        found := Form_scan_mcmt.Found_MCMT;
        NumCOMp := Form_scan_mcmt.NumCom;
        Form_scan_mcmt.Free;
      end
      else
      begin
        found := false;
        showmessage
          ('Aucun port série n''a été detecté automatiquement sur cette machine !');
      end;
    Finally
      TmpPorts.Free;
    End;
  end // AutoSearch
  else
  Begin
    // Essaie qd meme le port COM
    found := GetVersionAxes(NumCOMp, 0, Mj_ra, Mn_ra, Mi_ra);
  End;

  If not found then
  begin
    MCMT2021 := not(MCMT2021);
    If AutoComPort and not(SimulatorEnabled) then
    Begin
      TmpPorts := TStringList.Create;
      Try
        EnumComPorts(TmpPorts);
        if (TmpPorts.Count > 0) then
        begin
          Try
            Form_scan_mcmt := TForm_scan_mcmt.Create(Nil, TmpPorts);
            // XE3
          Except
            // AOwner error
            AscomError('Erreur interne DLL d''interface sur AOwner !',
              E_DRIVER);
          End;
          Form_scan_mcmt._Show_;
          found := Form_scan_mcmt.Found_MCMT;
          NumCOMp := Form_scan_mcmt.NumCom;
          Form_scan_mcmt.Free;
        end
        else
        begin
          found := false;
          showmessage
            ('Aucun port série n''a été detecté automatiquement sur cette machine !');
        end;
      Finally
        TmpPorts.Free;
      End;
    end // AutoSearch
    else
    Begin
      // Essaie qd meme le port COM
      found := GetVersionAxes(NumCOMp, 0, Mj_ra, Mn_ra, Mi_ra);
    End;
  end;

  If not found then
  begin
    If AutoComPort then
    Begin
      If Not User_Has_Stopped_COM_Scans then
        showmessage('Le programme n''a pas pu détecter ' + Version +
          ' sur les ports COMs détectés sur cette machine !')
      else
        showmessage('La détection ' + Version +
          ' a été stoppée par l''utilisateur !');
    End
    else
      showmessage(Format('Le programme n''a pas pu détecter ' + Version +
        ' sur le port COM %d fixé par l''utilisateur!', [NumCOMp]));
    AscomError('Monture introuvable', E_NOT_CONNECTED);
  end
  else
  begin
    // COM found  YES !
    // version du Soft
    ProcessingBox := TProcessingBox.Create(Nil,
      'Lecture version firmware et init ' + Version + ' ....'); // XE3
    ProcessingBox.Show;
    ProcessingBox.Refresh;
    GetVersionAxes(NumCOMp, 0, Mj_ra, Mn_ra, Mi_ra);
    GetVersionAxes(NumCOMp, 1, Mj_dc, Mn_dc, Mi_dc);
    if MCMT2021 then
    // sur MCMT2021 si V>14 FreeSpeed et si V>9 PulseGuideFirmware
    begin
      if ((Mi_ra > 14) and (Mi_dc > 14)) then
      begin
        FreeSpeed := True;
        PulseGuideFirmware := True
      end
      else
      begin
        FreeSpeed := false;
        if ((Mi_ra > 9) and (Mi_dc > 9)) then
          PulseGuideFirmware := True
        else
          PulseGuideFirmware := false;
      end;
    end
    else // a partir de la version 20 sur MCMT32, pulseguide par firmware
    begin
      if ((Mi_ra > 19) and (Mi_dc > 19)) then
        PulseGuideFirmware := True
      else
        PulseGuideFirmware := false;
    end;

    ProcessingBox.Free;
    if not VersionOk(Mj_ra, Mn_ra, Mi_ra, Mj_dc, Mn_dc, Mi_dc) then
    begin
      showmessage('Erreur Fatale, La version firmware de ' + Version +
        ' n''est pas la bonne pour cette DLL, mettre à jour le firmware de MCMT !');
      AscomError('Version firmware incorrecte', E_DRIVER);
    end;
    is_Parking := false;
    // Console creation
    Open_Cod_Eng(NumCOMp, Ok);
    // ouvre le port COM ->> Reste OUVERT par la suite
    if Ok then
    begin
      Reg := TRegistry.Create;
      Try
        Reg.RootKey := HKEY_CURRENT_USER;
        if not(Reg.OpenKey('SOFTWARE\MCMT32\', false)) then
          Reg.OpenKey('SOFTWARE\MCMT32\', True);
        // Regarde si ce qui a été lu dans la base de registres ou le fichier INI est pareil que
        // l'EEPROM de MCMT -> ALPHA
        astring := 'K' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) + AnsiChar(0);
        receivestring := sendcommand(astring, 48, 0);
        If (receivestring <> '') then // Ce sont la les données VITALES
        begin
          If (ord(receivestring[4]) <> 0) or (ord(receivestring[3]) <> 0) or
            (ord(receivestring[2]) <> 0) or (ord(receivestring[1]) <> 0) then
          begin
            // Lecture de V_Guidage_AD dans l'EEPROM
            ValueLong :=
              ((ord(receivestring[V_Guidage_EEPROM + 4]) * 256 +
              ord(receivestring[V_Guidage_EEPROM + 3])) * 256 +
              ord(receivestring[V_Guidage_EEPROM + 2])) * 256 +
              ord(receivestring[V_Guidage_EEPROM + 1]);
            If ValueLong <> 0 then
            begin
              if not(MCMT2021) then
                valueDouble := 80000000 / ValueLong
              else
                valueDouble := 150000000 / (ValueLong + 1);
              if (valueDouble <> SpeedIntMCMT.V_Guidage_AD) then
              begin
                SpeedIntMCMT.V_Guidage_AD := valueDouble;
                Reg.WriteFloat('V_Guidage_AD', SpeedIntMCMT.V_Guidage_AD);
              end;
              Logproc(procName, Format('V_Guidage_AD=%1.3f / %1.3f',
                [SpeedIntMCMT.V_Guidage_AD, valueDouble]), NiveauLog);
            end;
            // Lecture de V_Corr_P_AD dans l'EEPROM
            ValueLong :=
              ((ord(receivestring[V_Corr_P_EEPROM + 4]) * 256 +
              ord(receivestring[V_Corr_P_EEPROM + 3])) * 256 +
              ord(receivestring[V_Corr_P_EEPROM + 2])) * 256 +
              ord(receivestring[V_Corr_P_EEPROM + 1]);
            If ValueLong <> 0 then
            begin
              if not(MCMT2021) then
                valueDouble := 80000000 / ValueLong
              else
                valueDouble := 150000000 / (ValueLong + 1);
              if (valueDouble <> SpeedIntMCMT.V_Corr_P_AD) then
              begin
                SpeedIntMCMT.V_Corr_P_AD := valueDouble;
                Reg.WriteFloat('V_Corr_P_AD', SpeedIntMCMT.V_Corr_P_AD);
              end;
              Logproc(procName, Format('V_Corr_P_AD=%1.3f / %1.3f',
                [SpeedIntMCMT.V_Corr_P_AD, valueDouble]), NiveauLog);
            end;

            // Lecture de V_Corr_M_AD dans l'EEPROM
            ValueLong :=
              ((ord(receivestring[V_Corr_M_EEPROM + 4]) * 256 +
              ord(receivestring[V_Corr_M_EEPROM + 3])) * 256 +
              ord(receivestring[V_Corr_M_EEPROM + 2])) * 256 +
              ord(receivestring[V_Corr_M_EEPROM + 1]);
            If ValueLong <> 0 then
            begin
              if not(MCMT2021) then
                valueDouble := 80000000 / ValueLong
              else
                valueDouble := 150000000 / (ValueLong + 1);
              if (valueDouble <> SpeedIntMCMT.V_Corr_M_AD) then
              begin
                SpeedIntMCMT.V_Corr_M_AD := valueDouble;
                Reg.WriteFloat('V_Corr_M_AD', SpeedIntMCMT.V_Corr_M_AD);
              end;
              Logproc(procName, Format('V_Corr_M_AD=%1.3f / %1.3f',
                [SpeedIntMCMT.V_Corr_M_AD, valueDouble]), NiveauLog);
            end;
            // Lecture de V_Point_L_AD dans l'EEPROM

            ValueLong :=
              ((ord(receivestring[V_Point_L_EEPROM + 4]) * 256 +
              ord(receivestring[V_Point_L_EEPROM + 3])) * 256 +
              ord(receivestring[V_Point_L_EEPROM + 2])) * 256 +
              ord(receivestring[V_Point_L_EEPROM + 1]);
            If ValueLong <> 0 then
            begin
              if not(MCMT2021) then
                valueDouble := 80000000 / ValueLong
              else
                valueDouble := 150000000 / (ValueLong + 1);
              if (valueDouble <> SpeedIntMCMT.V_Point_L_AD) then
              begin
                SpeedIntMCMT.V_Point_L_AD := valueDouble;
                Reg.WriteFloat('V_Point_L_AD', SpeedIntMCMT.V_Point_L_AD);
              end;
              Logproc(procName, Format('V_Point_L_AD=%1.3f / %1.3f',
                [SpeedIntMCMT.V_Point_L_AD, valueDouble]), NiveauLog);
            end;

            // Lecture de V_Point_R_AD dans l'EEPROM
            ValueLong :=
              ((ord(receivestring[V_Point_R_EEPROM + 4]) * 256 +
              ord(receivestring[V_Point_R_EEPROM + 3])) * 256 +
              ord(receivestring[V_Point_R_EEPROM + 2])) * 256 +
              ord(receivestring[V_Point_R_EEPROM + 1]);
            If ValueLong <> 0 then
            begin
              if not(MCMT2021) then
                valueDouble := 80000000 / ValueLong
              else
                valueDouble := 150000000 / (ValueLong + 1);
              if (SpeedIntMCMT.V_Point_R_AD <> valueDouble) then
              begin
                SpeedIntMCMT.V_Point_R_AD := valueDouble;
                Reg.WriteFloat('V_Point_R_AD', SpeedIntMCMT.V_Point_R_AD);
              end;
              Logproc(procName, Format('V_Point_R_AD=%1.3f / %1.3f',
                [SpeedIntMCMT.V_Point_R_AD, valueDouble]), NiveauLog);
            end;

            // Lecture de Accel_AD dans l'EEPROM

            ValueInt := ord(receivestring[Accel_EEPROM + 1]);
            If (ValueInt <> SpeedIntMCMT.Accel_AD) then
            begin
              SpeedIntMCMT.Accel_AD := ValueInt;
              Reg.WriteInteger('Accel_AD', SpeedIntMCMT.Accel_AD);
            end;
            Logproc(procName, Format('Accel_AD= %d / %d',
              [SpeedIntMCMT.Accel_AD, ValueInt]), NiveauLog);

            // Lecture de DIR_AD dans l'EEPROM
            ValueBool := (ord(receivestring[Dir_EEPROM + 1]) = 1);
            if (ValueBool <> SpeedIntMCMT.Inv_Codeur_AD) then
            begin
              SpeedIntMCMT.Inv_Codeur_AD := ValueBool;
              Reg.WriteBool('DIR_AD', SpeedIntMCMT.Inv_Codeur_AD);
            end;
            Logproc(procName, 'DIR_AD = ' +
              booltostr(SpeedIntMCMT.Inv_Codeur_AD) + ' / ' +
              booltostr(ValueBool), NiveauLog);

            // Lecture de Resol_AD dans l'EEPROM
            ValueLong := SpeedIntMCMT.MPasParTour_AD *
              (ord(receivestring[Reduc_Trunc_EEPROM + 1]) * 256 +
              ord(receivestring[Reduc_Trunc_EEPROM + 2]));
            ValueInt := ord(receivestring[Reduc_Frac_EEPROM + 1]) * 256 +
              ord(receivestring[Reduc_Frac_EEPROM + 2]);
            Resol_AD := ValueLong + ValueInt;
            Reduc_AD := Resol_AD / SpeedIntMCMT.MPasParTour_AD;
            SpeedIntMCMT.Resol_AD := ValueLong + ValueInt;
            Logproc(procName, Format('Resol_AD = %d / Reduc_AD = %g',
              [SpeedIntMCMT.Resol_AD, Reduc_AD]), NiveauLog);
          end; // If (receivestring<>'')

          if not(Reg.ValueExists('Tracking')) then
          begin
            Reg.WriteBool('Tracking', True);
            FTracking := True;
          end
          else
          begin
            if Reg.ReadBool('Tracking') then
            begin
              FTracking := True;
            end
            else
            begin
              FTracking := false;
            end;
          end;

          // l'EEPROM de MCMT -> DELTA
          receivestring := sendcommand(astring, 48, 1);
          if (receivestring <> '') then // Ce sont la les données VITALES
          begin
            // Lecture de V_Guidage_DEC dans l'EEPROM
            ValueLong :=
              ((ord(receivestring[V_Guidage_EEPROM + 4]) * 256 +
              ord(receivestring[V_Guidage_EEPROM + 3])) * 256 +
              ord(receivestring[V_Guidage_EEPROM + 2])) * 256 +
              ord(receivestring[V_Guidage_EEPROM + 1]);
            If ValueLong <> 0 then
            begin
              if not(MCMT2021) then
                valueDouble := 80000000 / ValueLong
              else
                valueDouble := 150000000 / (ValueLong + 1);
              if (valueDouble <> SpeedIntMCMT.V_Guidage_DEC) then
              begin
                SpeedIntMCMT.V_Guidage_DEC := valueDouble;
                Reg.WriteFloat('V_Guidage_DEC', SpeedIntMCMT.V_Guidage_DEC);
              end;
              Logproc(procName, Format('V_Guidage_DEC=%1.3f / %1.3f',
                [SpeedIntMCMT.V_Guidage_DEC, valueDouble]), NiveauLog);
            end;

            // Lecture de V_Corr_P_DEC dans l'EEPROM
            ValueLong :=
              ((ord(receivestring[V_Corr_P_EEPROM + 4]) * 256 +
              ord(receivestring[V_Corr_P_EEPROM + 3])) * 256 +
              ord(receivestring[V_Corr_P_EEPROM + 2])) * 256 +
              ord(receivestring[V_Corr_P_EEPROM + 1]);
            If ValueLong <> 0 then
            begin
              if not(MCMT2021) then
                valueDouble := 80000000 / ValueLong
              else
                valueDouble := 150000000 / (ValueLong + 1);
              if (valueDouble <> SpeedIntMCMT.V_Corr_P_DEC) then
              begin
                SpeedIntMCMT.V_Corr_P_DEC := valueDouble;
                Reg.WriteFloat('V_Corr_P_DEC', SpeedIntMCMT.V_Corr_P_DEC);
              end;
              Logproc(procName, Format('V_Corr_P_DEC=%1.3f / %1.3f',
                [SpeedIntMCMT.V_Corr_P_DEC, valueDouble]), NiveauLog);
            end;

            // Lecture de V_Corr_M_DEC dans l'EEPROM
            ValueLong :=
              ((ord(receivestring[V_Corr_M_EEPROM + 4]) * 256 +
              ord(receivestring[V_Corr_M_EEPROM + 3])) * 256 +
              ord(receivestring[V_Corr_M_EEPROM + 2])) * 256 +
              ord(receivestring[V_Corr_M_EEPROM + 1]);
            If ValueLong <> 0 then
            begin
              if not(MCMT2021) then
                valueDouble := 80000000 / ValueLong
              else
                valueDouble := 150000000 / (ValueLong + 1);
              if (valueDouble <> SpeedIntMCMT.V_Corr_M_DEC) then
              begin
                SpeedIntMCMT.V_Corr_M_DEC := valueDouble;
                Reg.WriteFloat('V_Corr_M_DEC', SpeedIntMCMT.V_Corr_M_DEC);
              end;
              Logproc(procName, Format('V_Corr_M_DEC=%1.3f / %1.3f',
                [SpeedIntMCMT.V_Corr_M_DEC, valueDouble]), NiveauLog);
            end;

            // Lecture de V_Point_L_DEC dans l'EEPROM
            ValueLong :=
              ((ord(receivestring[V_Point_L_EEPROM + 4]) * 256 +
              ord(receivestring[V_Point_L_EEPROM + 3])) * 256 +
              ord(receivestring[V_Point_L_EEPROM + 2])) * 256 +
              ord(receivestring[V_Point_L_EEPROM + 1]);
            If ValueLong <> 0 then
            begin
              if not(MCMT2021) then
                valueDouble := 80000000 / ValueLong
              else
                valueDouble := 150000000 / (ValueLong + 1);
              if (valueDouble <> SpeedIntMCMT.V_Point_L_DEC) then
              begin
                SpeedIntMCMT.V_Point_L_DEC := valueDouble;
                Reg.WriteFloat('V_Point_L_DEC', SpeedIntMCMT.V_Point_L_DEC);
              end;
              Logproc(procName, Format('V_Point_L_DEC=%1.3f / %1.3f',
                [SpeedIntMCMT.V_Point_L_DEC, valueDouble]), NiveauLog);
            end;

            // Lecture de V_Point_R_DEC dans l'EEPROM
            ValueLong :=
              ((ord(receivestring[V_Point_R_EEPROM + 4]) * 256 +
              ord(receivestring[V_Point_R_EEPROM + 3])) * 256 +
              ord(receivestring[V_Point_R_EEPROM + 2])) * 256 +
              ord(receivestring[V_Point_R_EEPROM + 1]);
            If ValueLong <> 0 then
            begin
              if not(MCMT2021) then
                valueDouble := 80000000 / ValueLong
              else
                valueDouble := 150000000 / (ValueLong + 1);
              if (SpeedIntMCMT.V_Point_R_DEC <> valueDouble) then
              begin
                SpeedIntMCMT.V_Point_R_DEC := valueDouble;
                Reg.WriteFloat('V_Point_R_DEC', SpeedIntMCMT.V_Point_R_DEC);
              end;
              Logproc(procName, Format('V_Point_R_DEC=%1.3f / %1.3f',
                [SpeedIntMCMT.V_Point_R_DEC, valueDouble]), NiveauLog);
            end;

            // Lecture de Accel_DEC dans l'EEPROM
            ValueInt := ord(receivestring[Accel_EEPROM + 1]);
            If (ValueInt <> SpeedIntMCMT.Accel_DEC) then
            begin
              SpeedIntMCMT.Accel_DEC := ValueInt;
              Reg.WriteInteger('Accel_DEC', SpeedIntMCMT.Accel_DEC);
            end;
            Logproc(procName, Format('Accel_DEC= %d / %d',
              [SpeedIntMCMT.Accel_DEC, ValueInt]), NiveauLog);

            // Lecture de Resol_DEC dans l'EEPROM
            ValueLong := SpeedIntMCMT.MPasParTour_DEC *
              (ord(receivestring[Reduc_Trunc_EEPROM + 1]) * 256 +
              ord(receivestring[Reduc_Trunc_EEPROM + 2]));
            ValueInt := ord(receivestring[Reduc_Frac_EEPROM + 1]) * 256 +
              ord(receivestring[Reduc_Frac_EEPROM + 2]);
            Resol_DEC := ValueLong + ValueInt;
            Reduc_DEC := Resol_DEC / SpeedIntMCMT.Microstep_DEC;
            (* if ValueInt = 0 //
              then
              SpeedIntMCMT.Cable_DEC := False
              else
              SpeedIntMCMT.Cable_DEC := True; *)
            SpeedIntMCMT.Resol_DEC := ValueLong + ValueInt;
            Logproc(procName, Format('Resol_DEC = %d / Reduc_DEC = %g',
              [SpeedIntMCMT.Resol_DEC, Reduc_DEC]), NiveauLog);
          end; // if (receivestring<>'')
          Reg.CloseKey;
        end;
      Finally
        Reg.Free;
      end;

      // Est ce que le telescope est parké ?
      // OU le fait que le telescope est en mode STOP
      astring := 'r' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) + AnsiChar(0);
      receivestring := sendcommand(astring, 11, 0);
      if (Length(receivestring) >= 11) and (ord(receivestring[11]) = 1) then
        fParked := True
      else
        fParked := false;
      Form2.ButtonParkUnpark.Enabled := True;
      if fParked then
      begin
        Form2.BitBtnSideral.Glyph := Form2.BitBtnArret.Glyph;
        Form2.LabelSideral.Color := clRed;
        Form2.BitBtnSideral.Enabled := false;
        STSTel.Alpha := CalculeTSL(now + SpeedIntMCMT.GMT / 24, Lieu.Long)
          - Park_AH;
        STSTel.Delta := Park_Dec;
        Form2.ButtonParkUnpark.Caption := 'Unpark';
        If GerMountSetup.Monture_Allemande or GerMountSetup.Monture_FerACheval
        then
        begin
          If GerMountSetup.Monture_Allemande then
            ProcessingBox := TProcessingBox.Create(Nil,
              'Telescope parké : orientation tube ' +
              'monture Allemande connue...');
          If GerMountSetup.Monture_FerACheval then
            ProcessingBox := TProcessingBox.Create(Nil,
              'Telescope parké : orientation tube ' +
              'monture Fer à Cheval connue...');
          ProcessingBox.Width := 520;
        end
        else
          ProcessingBox := TProcessingBox.Create(Nil, 'Telescope parké...');
        // XE3
        ProcessingBox.Show;
        ProcessingBox.Refresh;
        Sleep(2000);
        ProcessingBox.Free;
      end
      else
      begin
        Form2.BitBtnSideral.Enabled := True;
        Form2.BitBtnSideral.Glyph := Form2.BitBtnMarche.Glyph;
        Form2.LabelSideral.Color := cGreen;
        // Dans le cas d'une monture allemande
        // ou d'une monture fer à cheval, il faut savoir, lors de
        // l'initialisation des codeurs, si le télescope est retourné ou non.
        // Lorsque l'on sort d'un "park", l'état (retourné ou non)
        // du télescope est inscrit dans la base de registre, il n'est donc
        // pas nécessaire de poser la question.

        If (GerMountSetup.Monture_Allemande or GerMountSetup.Monture_FerACheval)
        then
        begin
          // De quel coté sommes nous ????
          ASK_FortelescopeOrientation(Lieu.Lat);
          // <- Toujours demander a l'INIT
        end; // German Mount
      end; // Park Active
      /// //////////////////////////////
      TimeCheck := 1000; // 1s
      ExternalMCMT_PEC.FCorrectionPeriodeMs := TimeCheck;
      // Cree les 5 TIMERS
      CreateAllTimers;
      SetVitesseMinMax;
      // Initialisation de Delta et Alpha avec dernières valeurs enregistrées
      // Lit La valeur des encodeurs, fatal si ca ne repond pas...
      If not Calibrate(STSTel.Alpha, STSTel.Delta) then
      begin
        FreeAllTimers;
        AscomError(Version +
          ' initialisation -> Erreur fatale, Calibrate a échoué !', E_DRIVER);
      end;
      fConnected := True;
    end
    else
      AscomError('Impossible d''ouvrir le port série', E_NOT_CONNECTED);
  end; // Com found
  Form2.TimerCoord.Enabled := True;
end;

procedure TMount.DoDisconnect;
var
  Reg: TRegistry;
  FileIni: TIniFile;
begin
  Form2.TimerCoord.Enabled := false;
  DisableTimers;
  CloseCom;
  FreeAllTimers;
  fConnected := false;
  Form2.ButtonParkUnpark.Enabled := True;
  Reg := TRegistry.Create;
  try
    Reg.RootKey := HKEY_CURRENT_USER;
    // Principe :

    if not(Reg.OpenKey('SOFTWARE\MCMT32\', false)) then
      Reg.OpenKey('SOFTWARE\MCMT32\', True);
    SectionSTSTel.Enter;
    Try
      Reg.WriteFloat('LastAlpha', STSTel.Alpha);
      Reg.WriteFloat('LastDelta', STSTel.Delta);
    Finally
      SectionSTSTel.Leave;
    End;
    Reg.WriteBool('TelescopeZenithOuest', TelescopeOuest);
    Reg.CloseKey;
  Finally
    Reg.Free;
  End;
  FileIni := TIniFile.Create(return_MCMT_StoreIniFilePath);
  SectionSTSTel.Enter;
  Try
    with FileIni do
    begin
      WriteString('Configuration', 'LastDelta', FloatToStr(STSTel.Delta));
      WriteString('Configuration', 'LastAlpha', FloatToStr(STSTel.Alpha));
    end;
  Finally
    SectionSTSTel.Leave;
    FileIni.Free;
  End;
end;

function TMount.Get_AtPark: boolean;
const
  procName = 'Get_AtPark_Core';
  NiveauLog = 1;
Var
  STrace: string;
begin
  LogEnterProc(procName, NiveauLog);
  Result := fParked;
  LogEndProc(procName, NiveauLog);
  if fParked then
    STrace := 'AtPark=true'
  else
    STrace := 'AtPark=false';
  WriteToTrace(STrace);
end;

function TMount.Get_Connected: boolean;
Const
  procName = 'Get_Connected';
  NiveauLog = 0;
Var
  STrace: string;
begin
  LogEnterProc(procName, NiveauLog);
  Result := fConnected;
  LogEndProc(procName, NiveauLog);
  if fConnected then
    STrace := 'Connected=true'
  else
    STrace := 'Connected=false';
  WriteToTrace(STrace);
end;

function TMount.Get_Declination: Double;
Const
  procName = 'Get_Declination';
  NiveauLog = 1;
begin
  LogEnterProc(procName, NiveauLog);
  FLock.Enter;
  try
    if ((now - DernierRetrieve) * SecondeParJour) > 0.1 then
    begin
      if not(RetrieveDataAlphaDelta) then
      begin
        WriteToTrace('Declination-->Error');
        AscomError('Can''t get Declination', E_INVALID_VALUE);
      end;
    end;
    FDeclination := STSTel.Delta / Pi * 180;
    Result := FDeclination;
    WriteToTrace('Declination-->' + FloatToStr(Result));
    LogEndProc(procName + ' ' + FloatToStr(Result), NiveauLog);
  finally
    FLock.Leave;
  end;
end;

function TMount.Get_DeclinationRate: Double;
Const
  procName = 'Get_DeclinationRate';
  NiveauLog = 0;
begin
  LogEnterProc(procName, NiveauLog);
  Result := fDeclinationRate;
  LogEndProc(procName + ' ' + FloatToStr(Result), NiveauLog);
end;

function TMount.Get_DestinationSideOfPier(RightAscension, Declination: Double)
  : PierSide;
Var
  AngleHoraire, Ra_Dest: Double;
begin
  Ra_Dest := RightAscension / 12 * Pi;
  Result := pierUnknown;
  AngleHoraire := AH(Lieu.Long, Ra_Dest, SpeedIntMCMT.GMT);

  If GerMountSetup.Monture_Allemande then
  begin
    If (AngleHoraire < +GerMountSetup.Angle_Horaire_Retournement) or
      (AngleHoraire >= Pi + GerMountSetup.Angle_Horaire_Retournement) then
      Result := PierWest // Mount_TUBE_WEST_Orientation
    else
      Result := PierEast; // Mount_TUBE_EST_Orientation
  end;

  If GerMountSetup.Monture_FerACheval then
  begin
    If (AngleHoraire < +GerMountSetup.Angle_Horaire_Retournement) or
      (AngleHoraire >= -Pi + GerMountSetup.Angle_Horaire_Retournement)

    then
      Result := PierWest // Mount_TUBE_WEST_Orientation
    else
      Result := PierEast; // Mount_TUBE_EST_Orientation
  end;
end;

function TMount.Get_IsPulseGuiding: boolean;
Const
  procName = 'Get_IsPulseGuiding_Core';
  NiveauLog = 1;
Var
  STrace: string;
begin
  LogEnterProc(procName, NiveauLog);
  Result := (TimerAlphaPulse.IsPulse or TimerDecliPulse.IsPulse);
  LogEndProc(procName, NiveauLog);
  if Result then
    STrace := 'IsPulseGuiding=true'
  else
    STrace := 'IsPulseGuiding=false';
  WriteToTrace(STrace);
end;

function TMount.Get_PECCodeur: integer;
begin
  Result := fCodeurPEC;
end;

function TMount.Get_RawPositionAlpha_arcsecCodeurs: Double;
var
  temp: Double;
Const
  procName = 'Get_RawPositionAlpha_arcsecCodeurs';
  NiveauLog = 0;
begin
  LogEnterProc(procName, NiveauLog);
  PECSection.Enter;
  Try
    if (fCodeurPEC < fCodeurPEC_Old) then
      temp := fCodeurPEC + SpeedIntMCMT.MPasParTour_AD - fCodeurPEC_Old
    else
      temp := fCodeurPEC - fCodeurPEC_Old;
    Logproc('RawPositionAlpha_arcsecCodeurs fcodeur', IntToStr(fCodeurPEC),
      NiveauLog);
    temp := 3600 * (360 / SpeedIntMCMT.Reduc_AD) *
      frac(temp / SpeedIntMCMT.MPasParTour_AD);
    Logproc('RawPositionAlpha_arcsecCodeurs temp', FloatToStr(temp), NiveauLog);
    fCodeur_Arcsec := fCodeur_Arcsec + temp;
    Result := fCodeur_Arcsec;
    Logproc('RawPositionAlpha_arcsecCodeurs result', FloatToStr(Result),
      NiveauLog);
    fCodeurPEC_Old := fCodeurPEC;
  Finally
    PECSection.Leave;
  End;
  LogEndProc(procName, NiveauLog);
end;

function TMount.Get_RawPositionDelta_arcsecCodeurs: Double;
begin
  Result := 0;
end;

function TMount.Get_RawPositionAlphaInit_arcsecCodeurs: Double;
begin
  PECSection.Enter;
  Try
    fCodeurPEC_Old := fCodeurPEC;
    fCodeur_Arcsec := 3600 * (360 / SpeedIntMCMT.Reduc_AD) *
      frac(fCodeurPEC / SpeedIntMCMT.MPasParTour_AD);
    Result := 0;
  Finally
    PECSection.Leave;
  End;
end;

function TMount.Get_RawPositionDeltaInit_arcsecCodeurs: Double;
begin
  Result := 0;
end;

function TMount.Get_RightAscension: Double;
Const
  procName = 'Get_RightAscension';
  NiveauLog = 1;
begin
  FLock.Enter;
  try
    LogEnterProc(procName, NiveauLog);
    if ((now - DernierRetrieve) * SecondeParJour) > 0.1 then
    begin
      if not(RetrieveDataAlphaDelta) then
      begin
        WriteToTrace('RightAscension-->Error');
        AscomError('Can''t get RightAscension', E_INVALID_VALUE);
      end;
    end;
    FRightAscension := STSTel.Alpha / Pi * 12;
    Result := FRightAscension;
    WriteToTrace('RightAscension-->' + FloatToStr(Result));
    LogEndProc(procName, NiveauLog);
  finally
    FLock.Leave;
  end;
end;

function TMount.Get_RightAscensionRate: Double;
Const
  procName = 'Get_RightAscensionRate';
  NiveauLog = 0;
begin
  LogEnterProc(procName, NiveauLog);
  Result := fRightAscensionRate;
  LogEndProc(procName + ' ' + FloatToStr(Result), NiveauLog);
end;

function TMount.Get_SiderealTime: Double;
Const
  procName = 'Get_SiderealTime';
  NiveauLog = 0;
begin
  LogEnterProc(procName, NiveauLog);
  Result := CalculeTSL(now + SpeedIntMCMT.GMT / 24, Lieu.Long) * 12 / Pi;
  WriteToTrace('SiderealTime-->' + FloatToStr(Result));
  LogEndProc(procName, NiveauLog);
end;

function TMount.Get_Slewing: boolean;
Const
  procName = 'Get_Slewing';
  NiveauLog = 1;
Var
  STrace: string;
begin
  LogEnterProc(procName, NiveauLog);
  if (IsAxisSlewing_Backlash(C_Alpha) = True) or
    (IsAxisSlewing_Backlash(C_Delta) = True) then
    Result := True
  else
    Result := false;
  if Result then
  begin
    STrace := 'Slewing=true';
  end
  else
  begin
    STrace := 'Slewing=false';
  end;
  Result := Result or FMoveActif[0] or FMoveActif[1];
  WriteToTrace(STrace);
  LogEndProc(procName, NiveauLog);
end;

function TMount.Get_TargetDeclination: Double;
Const
  procName = 'Get_TargetDeclination';
  NiveauLog = 0;
begin
  LogEnterProc(procName, NiveauLog);
  if fTargetDecOK then
  begin
    Result := fTargetDeclination;
    WriteToTrace('TargetDeclination-->' + FloatToStr(Result));
  end
  else
  begin
    WriteToTrace('TargetDeclination-->Error');
    AscomError('TargetDeclination not available', E_INVALID_OP);
  end;
  LogEndProc(procName, NiveauLog);
end;

function TMount.Get_TargetRightAscension: Double;
Const
  procName = 'Get_TargetRightAscension';
  NiveauLog = 0;
begin
  LogEnterProc(procName, NiveauLog);
  if fTargetRaOK then
  begin
    Result := fTargetRightAscension;
    WriteToTrace('TargetRightAscension-->' + FloatToStr(Result));
  end
  else
  begin
    WriteToTrace('TargetRightAscension-->Error');
    AscomError('TargetRightAscension not available', E_INVALID_OP);
  end;
  LogEndProc(procName, NiveauLog);
end;

function TMount.Get_Tracking: boolean;
Const
  procName = 'Get_Tracking';
  NiveauLog = 1;
Var
  STrace: string;
begin
  LogEnterProc(procName, NiveauLog);
  Result := FTracking;
  if Result then
    STrace := 'Tracking=true'
  else
    STrace := 'Tracking=false';
  WriteToTrace(STrace);
  LogEndProc(procName, NiveauLog);
end;

function TMount.Get_UTCDate: TDateTime;
Const
  procName = 'Get_UTCDate';
  NiveauLog = 0;
begin
  LogEnterProc(procName, NiveauLog);
  Result := now - OffsetFromUTC;
  LogEndProc(procName, NiveauLog);
end;

function TMount.InitTelescopeSeeker(var Alpha, Delta, Latitude, Longitude,
  Accuracy: Double): boolean;
var
  MoveStepsAlpha, MoveStepsDelta: integer;

  AlphaDiff, DeltaDiff, DeltaDiffLat: Double;
  L_AlphaPointage, L_DeltaPointage: Double;
  Rayon_Pointage: Double;

  // Test de retardement du mouvement delta
  // Montures allemandes et Fer à cheval

  Test: boolean;
  Ecart: Double;
  Omega_DEC_sur_Omega_AD: Double;
  LongitudeHoraire, AnglePolaire: Double;
  LongitudeHoraireCritiqueEst, AnglePolaireCritiqueEst: Double;
  LongitudeHoraireCritiqueOuest, AnglePolaireCritiqueOuest: Double;
  LongitudeHoraireLimiteEst_FerACheval: Double;
  LongitudeHoraireLimiteOuest_FerACheval: Double;
  AnglePolaireLimite_FerACheval: Double;
  Debut_Attente: longInt;
  tempo: longInt;
  Delai_Decision: integer;
  Demande_de_Retournement: boolean;

const
  Code_ASCII_Touche_CTRL = 17;
  procName = 'InitTelescopeSeeker_DLL';
  Clignotement = 500;
  NiveauLog = 0;
Begin

  (* ALWAYS IN MAIN THREAD *)


  // Alpha     : RA Distination coordinates
  // Delta     : DEC Distination coordinates
  // Longitude : observation Longitude place coordinates
  // Latitude  : observation Latitude place coordinates
  // Accuracy  : Desired pointing accuracy

  if (GetAsyncKeyState(Code_ASCII_Touche_CTRL) < 0) and
    GerMountSetup.Retournement_Autorise
  // Test de la touche CTRL pour savoir si un retournement est demandé
  // et si les retournements sur ordre sont autorisés
  then
  begin
    Demande_de_Retournement := True;
    Logproc(procName, 'Demande_de_Retournement = True', NiveauLog);
  end
  else
  begin
    Demande_de_Retournement := false;
    Logproc(procName, 'Demande_de_Retournement = False', NiveauLog);
  end;

  LogEnterProc(procName, NiveauLog);
  Logproc(procName, 'Alpha = ' + FloatToStr(Alpha) + ' ; Delta = ' +
    FloatToStr(Delta) + ' ; Latitude = ' + FloatToStr(Latitude) +
    ' ; Longitude = ' + FloatToStr(Longitude), NiveauLog);

  SectionSTSTel.Enter;
  L_AlphaPointage := STSTel.AlphaPointage;
  L_DeltaPointage := STSTel.DeltaPointage;
  SectionSTSTel.Leave;

  // Par ce test, AlphaPointage et DeltaPointage sont déterminés
  if not RetrieveDataAlphaDelta then
  begin
    Result := false;
    Logproc(procName, 'End Slew with error!', NiveauLog);
    Exit;
  end;

  Delai_Decision := GerMountSetup.Delai_Decision;
  GerMountSetup.AngleHoraire := AH(Longitude, Alpha, SpeedIntMCMT.GMT);
  // Angle horaire de la cible

  Logproc(procName, 'AH=' + FloatToStr(Longitude) + ' ' + FloatToStr(Alpha) +
    ' ' + FloatToStr(SpeedIntMCMT.GMT), NiveauLog);
  Logproc(procName, 'Angle Horaire =' + FloatToStr(GerMountSetup.AngleHoraire),
    NiveauLog);

  TimerRetardateur.DabordAlpha := false;
  TimerRetardateur.DabordDelta := false;
  TimerRetardateur.Declanchement := 0;
  // Rapport des vitesses
  Omega_DEC_sur_Omega_AD :=
    (SpeedIntMCMT.V_Point_R_DEC / SpeedIntMCMT.Resol_DEC) /
    (SpeedIntMCMT.V_Point_R_AD / SpeedIntMCMT.Resol_AD);

  // pour éviter les obstacles il faut tenir compte des vitesses angulaire
  // alpha et delta éventuellement différentes

  // *********************** Monture allemande ou Monture Fer-à-cheval  ********
  // ***************************************************************************

  if GerMountSetup.Monture_Allemande or GerMountSetup.Monture_FerACheval
  // Monture allemande ou Monture Fer-à-cheval
  then
  begin
    Lieu.Long := Longitude;
    CalculePositionMonture;

    if L_AlphaPointage - Alpha > Pi then
      L_AlphaPointage := L_AlphaPointage - T_2pi;
    if L_AlphaPointage - Alpha < -Pi then
      L_AlphaPointage := L_AlphaPointage + T_2pi;

    Rayon_Pointage := arccos(sin(Delta) * sin(L_DeltaPointage) + cos(Delta) *
      cos(L_DeltaPointage) * cos(L_AlphaPointage - Alpha));
    if L_AlphaPointage - Alpha > Pi then
      Rayon_Pointage := T_2pi - Rayon_Pointage;
    Logproc(procName, 'Rayon de pointage = ' + FloatToStr(Rayon_Pointage),
      NiveauLog);

    if GerMountSetup.Monture_Allemande then

    // *********************** Monture allemande ***************************
    // *********************************************************************

    begin // Monture_Allemande

      LongitudeHoraireCritiqueEst := -Pi_d_2 +
        GerMountSetup.Angle_horaire_critique_Est;
      LongitudeHoraireCritiqueOuest := +Pi_d_2 +
        GerMountSetup.Angle_horaire_critique_Ouest;
      AnglePolaireCritiqueEst := -Pi_d_2 * Sign(Lieu.Lat) +
        GerMountSetup.Declinaison_critique_Est;
      AnglePolaireCritiqueOuest := +Pi_d_2 * Sign(Lieu.Lat) -
        GerMountSetup.Declinaison_critique_Ouest;

      // test de pointage (avec ou sans retournement ?) ***********************
      // Ici on peut savoir si la monture va retourner

      if Demande_de_Retournement = false

      then // s'il ne s'agit pas d'un retournement sur ordre
      begin
        if (Rayon_Pointage > GerMountSetup.Rayon_minimal)

        then // si le retournement est permis
        begin
          // alors le test de retournement se fait par référence à
          // l'angle horaire de retournement au pointage déclaré dans le setup.
          if (GerMountSetup.AngleHoraire <
            GerMountSetup.Angle_Horaire_Retournement)

          then // le tube sera à l'Ouest du pied : non retourné
          begin
            Logproc(procName, 'Pointage dans l''état non retourné', NiveauLog);
            LongitudeHoraire := GerMountSetup.AngleHoraire + Pi_d_2;
            if LongitudeHoraire > Pi then
              LongitudeHoraire := LongitudeHoraire - T_2pi;
            AnglePolaire := Sign(Lieu.Lat) * Pi_d_2 - Delta;
          end

          else // le tube sera à l'Est du pied : retourné
          begin
            Logproc(procName, 'Pointage dans l''état retourné', NiveauLog);
            LongitudeHoraire := GerMountSetup.AngleHoraire - Pi_d_2;
            if LongitudeHoraire < -Pi then
              LongitudeHoraire := LongitudeHoraire + T_2pi;
            AnglePolaire := Delta - Sign(Lieu.Lat) * Pi_d_2;
          end
        end

        else // si le retournement n'est pas permis
        begin
          if TelescopeOuest

          then
          // Si le tube est à l'Ouest, non retourné, il doit rester à l'Ouest
          begin
            LongitudeHoraire := GerMountSetup.AngleHoraire + Pi_d_2;
            if LongitudeHoraire > Pi then
              LongitudeHoraire := LongitudeHoraire - T_2pi;
            AnglePolaire := Sign(Lieu.Lat) * Pi_d_2 - Delta;
          end

          else
          // Si le tube est à l'Est (retourné), il doit rester à l'Est
          begin
            LongitudeHoraire := GerMountSetup.AngleHoraire - Pi_d_2;
            if LongitudeHoraire < -Pi then
              LongitudeHoraire := LongitudeHoraire + T_2pi;
            AnglePolaire := Delta - Sign(Lieu.Lat) * Pi_d_2;
          end
        end;

        // si la cible est en zone critique, alors l'état du télescope
        // (retourné ou non retourné) doit être permuté.
        if ((LongitudeHoraire > LongitudeHoraireCritiqueOuest) and
          (Sign(Lieu.Lat) * AnglePolaire < Sign(Lieu.Lat) *
          AnglePolaireCritiqueOuest))
        // si la cible est en zone critique Ouest
          or ((LongitudeHoraire < LongitudeHoraireCritiqueEst) and
          (Sign(Lieu.Lat) * AnglePolaire > Sign(Lieu.Lat) *
          AnglePolaireCritiqueEst))
        // ou si la cible est en zone critique Est

        then // retournement
        begin
          Logproc(procName, 'Echec du pointage de proximité -> retournement',
            NiveauLog);
          LongitudeHoraire := LongitudeHoraire - Pi;
          if LongitudeHoraire < -Pi then
            LongitudeHoraire := LongitudeHoraire + T_2pi;
          AnglePolaire := -AnglePolaire;
          Demande_de_Retournement := True
        end

        else
        begin
          Logproc(procName, 'Pointage de proximité réussi sans retournement',
            NiveauLog);
        end;
      end
      // fin de test de pointage sans retournement sur ordre *************
      // Préparation du retournement sur ordre *******************************

      else // Si l'on a appuyé simultanément sur la touche CTRL
      // et que le Retournement sur ordre est autorisé
      // c'est-à-dire : s'il s'agit d'un ordre de retournement

      begin
        if not(is_Parking)
        // et que l'on ne se trouve pas en procédure de Park
        then
        begin
          Logproc(procName, 'tentative de retournement sur ordre', NiveauLog);
          AnglePolaire := -GerMountSetup.AnglePolairePointage;
          if TelescopeOuest

          then
            LongitudeHoraire := GerMountSetup.LongitudeHorairePointage - Pi

          else
            LongitudeHoraire := GerMountSetup.LongitudeHorairePointage + Pi;

          // il est impératif de quitter la section critique,
          // sinon cela produit tôt ou tard un plantage général de prism

          if ((Sign(Lieu.Lat) * AnglePolaire > -Pi_d_2 + Sign(Lieu.Lat) *
            GerMountSetup.Declinaison_critique_Est) and
            (LongitudeHoraire < -Pi_d_2 +
            GerMountSetup.Angle_horaire_critique_Est)) or
            ((Sign(Lieu.Lat) * AnglePolaire < +Pi_d_2 - Sign(Lieu.Lat) *
            GerMountSetup.Declinaison_critique_Ouest) and
            (LongitudeHoraire > +Pi_d_2 +
            GerMountSetup.Angle_horaire_critique_Ouest))

          then // pointage impossible
          begin
            Logproc(procName, 'Feu rouge pour le retournement sur ordre',
              NiveauLog);
            Form_FeuRouge := TForm_FeuRouge.Create(nil);
            Form_FeuRouge.Show;
            Daccord_Renoncer := false;
            Daccord_Perseverer := false;
            Debut_Attente := GetTickCount;
            while (not(Daccord_Renoncer) and not(Daccord_Perseverer) and
              (GetTickCount - Debut_Attente < 1000 * Delai_Decision)) do
            Begin
              tempo := GetTickCount;
              while GetTickCount - tempo < Clignotement do
                Application.ProcessMessages;
              Form_FeuRouge.label_CompteARebours.Caption :=
                IntToStr(Delai_Decision -
                trunc((GetTickCount - Debut_Attente) / 1000));
              Form_FeuRouge.Image_FeuRouge.Visible :=
                not(Form_FeuRouge.Image_FeuRouge.Visible);
              Application.ProcessMessages;
            End;
            if (GetTickCount - Debut_Attente >= 1000 * Delai_Decision) then
              Daccord_Renoncer := True;
            if Daccord_Renoncer then
            begin
              Logproc(procName, 'Retournement sur ordre : sage renoncement',
                NiveauLog);
              Result := True;
              Form_FeuRouge.Free;
              Form_FeuRouge := Nil;
              Exit; { c'est plus sage en effet }
            end;
            Form_FeuRouge.Free;
            Form_FeuRouge := Nil;
            Logproc(procName,
              'Retournement sur ordre : "perseverare diabolicum"', NiveauLog);
          end

          else

          begin // retournement sans problème
            Logproc(procName, 'Feu vert pour le retournement sur ordre',
              NiveauLog);
            Form_FeuVert := TForm_FeuVert.Create(nil);
            Form_FeuVert.Show;
            Daccord_Confirmer := false;
            Daccord_Annuler := false;
            Debut_Attente := GetTickCount;
            while (not(Daccord_Confirmer) and not(Daccord_Annuler) and
              (GetTickCount - Debut_Attente < 1000 * Delai_Decision)) do
            Begin
              tempo := GetTickCount;
              while GetTickCount - tempo < Clignotement do
                Application.ProcessMessages;
              Form_FeuVert.label_CompteARebours.Caption :=
                IntToStr(Delai_Decision -
                trunc((GetTickCount - Debut_Attente) / 1000));
              Form_FeuVert.Image_FeuVert.Visible :=
                not(Form_FeuVert.Image_FeuVert.Visible);
              Application.ProcessMessages;
            End;
            if (GetTickCount - Debut_Attente >= 1000 * Delai_Decision) then
              Daccord_Confirmer := True;
            if not(Daccord_Confirmer) then
            begin
              Logproc(procName, 'Feu vert pour le retournement sur ordre',
                NiveauLog);
              Result := True;
              Form_FeuVert.Free;
              Form_FeuVert := Nil;
              Exit;
            end;
            Form_FeuVert.Free;
            Form_FeuVert := Nil;
            Logproc(procName, 'Confirmation du retournement sur ordre',
              NiveauLog);
          end;

        end;

      end;
      // fin de préparation du retournement sur ordre  *******

      AlphaDiff := LongitudeHoraire - GerMountSetup.LongitudeHorairePointage;
      DeltaDiff := AnglePolaire - GerMountSetup.AnglePolairePointage;
      DeltaDiffLat := DeltaDiff * Sign(Lieu.Lat);


      // réglage des timers **************************************************

      // dans certains cas il est impératif de commencer par dégager le
      // télescope pour un mouvement sur un seul axe : soit alpha, soit delta

      // premier test : Dégagement de la zone des positions basses Est #########
      // -----------------------------------------------------------------------
      if abs(AnglePolaireCritiqueEst) < abs(GerMountSetup.AnglePolairePointage)
      then
        Ecart := abs(AnglePolaireCritiqueEst -
          GerMountSetup.AnglePolairePointage) / Omega_DEC_sur_Omega_AD
      else
        Ecart := 0;

      // Si le télescope se trouve dans la zone des positions basses Est,
      // (cela ne peut se produire qu'àprès un retournement sur ordre)
      if (GerMountSetup.LongitudeHorairePointage < LongitudeHoraireCritiqueEst -
        Ecart) and (LongitudeHoraire > LongitudeHoraireCritiqueEst)

      then
      // alors il faut impérativement le dégager de cette position scabreuse
      // en tournant en alpha dans le sens horaire
      // avant de déclancher le mouvement delta,
      // ceci afin d'éviter de traverser la zone critique Est
      begin
        Logproc(procName,
          'Pointage précédé d''une sortie des positions basses Est', NiveauLog);
        TimerRetardateur.DabordAlpha := True;
        TimerRetardateur.Declanchement := LongitudeHoraireCritiqueEst - Ecart
      end;

      // Deuxième test : Pénétration dans la zone des positions basses Est #####
      // -----------------------------------------------------------------------
      if abs(AnglePolaireCritiqueEst) < abs(AnglePolaire) //
      then
        Ecart := abs(AnglePolaireCritiqueEst - AnglePolaire) /
          Omega_DEC_sur_Omega_AD
      else
        Ecart := 0;

      // Si la cible se trouve dans la zone des positions basses Est,
      if (GerMountSetup.LongitudeHorairePointage > LongitudeHoraireCritiqueEst)
        and (LongitudeHoraire < LongitudeHoraireCritiqueEst - Ecart)
      // et que le mouvement delta est décroissant (hémisphère sud : croissant)
        and (DeltaDiffLat < 0)

      then
      // alors, il faut limiter le temps de fonctionnement simultané
      // des deux moteurs.
      begin
        Logproc(procName,
          'Pointage pénétrant dans la zone des positions basses Est',
          NiveauLog);

        // Si le télescope se trouve trop près de la zone critique Est
        if GerMountSetup.LongitudeHorairePointage - LongitudeHoraireCritiqueEst
          + Ecart < -DeltaDiffLat / Omega_DEC_sur_Omega_AD

        then
        // alors il faut d'abord se rapprocher de l'équateur par un mouvement
        // préalable en delta, en retardant le déclanchement du moteur alpha
        begin
          TimerRetardateur.DabordDelta := True;
          TimerRetardateur.Declanchement := AnglePolaire + Sign(Lieu.Lat) *
            Omega_DEC_sur_Omega_AD * (GerMountSetup.LongitudeHorairePointage -
            LongitudeHoraireCritiqueEst + Ecart)
        end
        else
        // Sinon, au contraire, le retardement du déclanchement delta
        // permet d'éviter de pointer sous l'horizon
        begin
          TimerRetardateur.DabordAlpha := True;
          TimerRetardateur.Declanchement := LongitudeHoraireCritiqueEst -
            (DeltaDiffLat + Ecart) / Omega_DEC_sur_Omega_AD
        end;
      end;

      // Troisième test : Dégagement de la zone des positions basses Ouest #####
      // -----------------------------------------------------------------------
      if abs(AnglePolaireCritiqueOuest) <
        abs(GerMountSetup.AnglePolairePointage) //
      then
        Ecart := abs(AnglePolaireCritiqueOuest -
          GerMountSetup.AnglePolairePointage) / Omega_DEC_sur_Omega_AD
      else
        Ecart := 0;

      // Si le télescope se trouve dans la zone des positions basses Ouest
      // (cela peut se produire soit àprès un retournement sur ordre,
      // soit tout simplement du fait de la poursuite horaire)
      if (GerMountSetup.LongitudeHorairePointage > LongitudeHoraireCritiqueOuest
        + Ecart) and (LongitudeHoraire < LongitudeHoraireCritiqueOuest)

      then
      // alors il faut impérativement le dégager de cette position scabreuse
      // en tournant en alpha dans le sens direct (anti horaire)
      // avant de déclancher le mouvement delta,
      // ceci afin d'éviter de traverser la zone critique Ouest
      begin
        Logproc(procName,
          'Pointage précédé d''une sortie des positions basses Ouest',
          NiveauLog);
        TimerRetardateur.DabordAlpha := True;
        TimerRetardateur.Declanchement := LongitudeHoraireCritiqueOuest + Ecart
      end;

      // Quatrième test : Pénétration dans la zone des positions basses Ouest ##
      // -----------------------------------------------------------------------
      if abs(AnglePolaireCritiqueOuest) < abs(AnglePolaire) //
      then
        Ecart := abs(AnglePolaireCritiqueOuest - AnglePolaire) /
          Omega_DEC_sur_Omega_AD
      else
        Ecart := 0;

      // Si la cible se trouve dans la zone des positions basses Ouest,
      if (GerMountSetup.LongitudeHorairePointage <
        LongitudeHoraireCritiqueOuest) and
        (LongitudeHoraire > LongitudeHoraireCritiqueOuest + Ecart)
      // et que le mouvement delta est croissant (hémisphère sud : décroissant)
        and (DeltaDiffLat > 0)

      then
      // alors, il faut limiter le temps de fonctionnement simultané
      // des deux moteurs.
      begin
        Logproc(procName,
          'Pointage pénétrant dans la zone des positions basses Ouest',
          NiveauLog);

        // Si le télescope se trouve trop près de la zone critique Ouest
        if (LongitudeHoraireCritiqueOuest -
          GerMountSetup.LongitudeHorairePointage + Ecart < DeltaDiffLat /
          Omega_DEC_sur_Omega_AD)

        then
        // alors il faut d'abord se rapprocher de l'équateur par un mouvement
        // préalable en delta, en retardant le déclanchement du moteur alpha
        begin
          TimerRetardateur.DabordDelta := True;
          TimerRetardateur.Declanchement := AnglePolaire - Sign(Lieu.Lat) *
            Omega_DEC_sur_Omega_AD *
            (LongitudeHoraireCritiqueOuest -
            GerMountSetup.LongitudeHorairePointage + Ecart)
        end

        else
        // Sinon, au contraire, le retardement du déclanchement delta
        // permet d'éviter de pointer sous l'horizon
        begin
          TimerRetardateur.DabordAlpha := True;
          TimerRetardateur.Declanchement := LongitudeHoraireCritiqueOuest -
            (DeltaDiffLat - Ecart) / Omega_DEC_sur_Omega_AD
        end;
      end;

      // Cinquième test : évitement de l'horizon ###############################
      // -----------------------------------------------------------------------
      // Si le télescope se rapproche de l'horizon
      if (TelescopeOuest xor (DeltaDiffLat < 0))
      // et qu'il est possible de retarder le déclanchement delta
        and (abs(AlphaDiff) > abs(DeltaDiff) / Omega_DEC_sur_Omega_AD)

      then
      // alors on commence par le mouvement alpha seul
      // ce qui permet d'éviter le passage éventuel sous l'horizon
      begin
        Logproc(procName,
          'Pointage avec retardement maximal du mouvement en déclinaison',
          NiveauLog);
        TimerRetardateur.DabordAlpha := True;
        TimerRetardateur.Declanchement := LongitudeHoraire - Sign(AlphaDiff) *
          abs(DeltaDiff) / Omega_DEC_sur_Omega_AD;
      end;

      // fin de réglage des timers ********************************************

    end // Monture_Allemande

    else

    // *********************** Monture Fer à cheval **************************
    // ***********************************************************************

    begin // Monture Fer à cheval

      LongitudeHoraireLimiteEst_FerACheval := +Pi_d_2 +
        GerMountSetup.AngleHoraireLimiteEst_FerACheval;
      LongitudeHoraireLimiteOuest_FerACheval := +Pi_d_2 +
        GerMountSetup.AngleHoraireLimiteOuest_FerACheval;
      AnglePolaireLimite_FerACheval := -Pi_d_2 * Sign(Lieu.Lat) +
        GerMountSetup.DeclinaisonLimite_FerACheval;

      // test de pointage (avec ou sans retournement ?) ***********************
      // Ici on peut savoir si la monture va retourner

      if Demande_de_Retournement = false
      // test de la touche CONTRÔLE

      then // s'il ne s'agit pas d'un retournement sur ordre
      begin
        if (Rayon_Pointage > GerMountSetup.Rayon_minimal)

        then // il ne s'agit pas d'un pointage de proximité et donc
        // /    le retournement est permis
        begin
          // alors le test de retournement se fait ou non par référence à
          // l'anticipation de retournement au pointage déclarée dans le setup.
          if (GerMountSetup.AngleHoraire <
            GerMountSetup.Angle_Horaire_Retournement) and
            (GerMountSetup.AngleHoraire > -Pi +
            GerMountSetup.Angle_Horaire_Retournement)

          then // le tube sera pointé dans l'état non retourné
          begin
            Logproc(procName, 'Pointage dans l''état non retourné', NiveauLog);
            LongitudeHoraire := GerMountSetup.AngleHoraire + Pi_d_2;
            // -Pi/2 < LongitudeHoraire < +3*Pi/2
            AnglePolaire := Sign(Lieu.Lat) * Pi_d_2 - Delta;
          end

          else // le tube sera pointé dans l'état retourné
          begin
            Logproc(procName, 'Pointage dans l''état retourné', NiveauLog);
            LongitudeHoraire := GerMountSetup.AngleHoraire - Pi_d_2;
            // -3*Pi/2 < LongitudeHoraire < +Pi/2
            if LongitudeHoraire < -Pi_d_2 then
              LongitudeHoraire := LongitudeHoraire + T_2pi;
            // -Pi/2 < LongitudeHoraire < +3*Pi/2
            AnglePolaire := Delta - Sign(Lieu.Lat) * Pi_d_2;
          end
        end

        else // il s'agit d'un pointage de proximité et donc
        // /    on essaie de pointer sans retournement
        begin
          if TelescopeOuest

          then // Si le tube est non retourné, il doit le rester
          begin
            LongitudeHoraire := GerMountSetup.AngleHoraire + Pi_d_2;
            // -Pi/2 < LongitudeHoraire < +3*Pi/2
            AnglePolaire := Sign(Lieu.Lat) * Pi_d_2 - Delta;
          end

          else // Si le tube est retourné, il doit le rester
          begin
            LongitudeHoraire := GerMountSetup.AngleHoraire - Pi_d_2;
            // -3*Pi/2 < LongitudeHoraire < +Pi/2
            if LongitudeHoraire < -Pi_d_2 then
              LongitudeHoraire := LongitudeHoraire + T_2pi;
            // -Pi/2 < LongitudeHoraire < +3*Pi/2
            AnglePolaire := Delta - Sign(Lieu.Lat) * Pi_d_2;
          end;

          // si la cible est en zone interdite, alors l'état du télescope
          // (retourné ou non retourné) doit être permuté.
          if (LongitudeHoraire > LongitudeHoraireLimiteOuest_FerACheval)
          // si la cible est en zone interdite Ouest
            or (LongitudeHoraire < LongitudeHoraireLimiteEst_FerACheval)
          // ou si la cible est en zone interdite Est
            or (Sign(Lieu.Lat) * AnglePolaire < Sign(Lieu.Lat) *
            AnglePolaireLimite_FerACheval)
          // ou trop près du pôle

          then // Alors retournement
          begin
            Logproc(procName, 'Echec du pointage de proximité -> retournement',
              NiveauLog);
            LongitudeHoraire := LongitudeHoraire - Pi;
            if LongitudeHoraire < -Pi_d_2 then
              LongitudeHoraire := LongitudeHoraire + T_2pi;
            AnglePolaire := -AnglePolaire;
            Demande_de_Retournement := True
          end

          else
          begin
            Logproc(procName, 'Pointage de proximité réussi sans retournement',
              NiveauLog);
          end;
        end;
      end
      // fin de test de pointage sans retournement sur ordre *************

      else // Si l'on a appuyé simultanément sur la touche CTRL
      // et que le Retournement sur ordre est autorisé
      // c'est-à-dire : s'il s'agit d'un ordre de retournement
      begin
        if not(is_Parking)

        then // et que l'on ne se trouve pas en procédure de Park
        begin
          Logproc(procName, 'tentative de retournement sur ordre', NiveauLog);
          AnglePolaire := -GerMountSetup.AnglePolairePointage;
          if GerMountSetup.LongitudeHorairePointage < Pi_d_2 //
          then
            LongitudeHoraire := GerMountSetup.LongitudeHorairePointage + Pi
          else
            LongitudeHoraire := GerMountSetup.LongitudeHorairePointage - Pi;

          (* il est impératif de quitter la section critique,
            sinon cela produit tôt ou tard un plantage général de prism *)

          if (LongitudeHoraire > LongitudeHoraireLimiteOuest_FerACheval)
          // si la cible est en zone interdite Ouest
            or (LongitudeHoraire < LongitudeHoraireLimiteEst_FerACheval)
          // ou si la cible est en zone interdite Est
            or (Sign(Lieu.Lat) * AnglePolaire < Sign(Lieu.Lat) *
            AnglePolaireLimite_FerACheval)
          // ou trop près du pôle

          then
          begin // pointage impossible
            Logproc(procName, 'Feu rouge pour le retournement sur ordre',
              NiveauLog);
            Form_FeuRouge := TForm_FeuRouge.Create(nil);
            Form_FeuRouge.Show;
            Daccord_Renoncer := false;
            Daccord_Perseverer := false;
            Debut_Attente := GetTickCount;
            while (not(Daccord_Renoncer) and not(Daccord_Perseverer) and
              (GetTickCount - Debut_Attente < 1000 * Delai_Decision)) do
            Begin
              tempo := GetTickCount;
              while GetTickCount - tempo < Clignotement do
                Application.ProcessMessages;
              Form_FeuRouge.label_CompteARebours.Caption :=
                IntToStr(Delai_Decision -
                trunc((GetTickCount - Debut_Attente) / 1000));
              Form_FeuRouge.Image_FeuRouge.Visible :=
                not(Form_FeuRouge.Image_FeuRouge.Visible);
              Application.ProcessMessages;
            End;
            if (GetTickCount - Debut_Attente >= 1000 * Delai_Decision) then
              Daccord_Renoncer := True;
            if Daccord_Renoncer then
            begin
              Logproc(procName, 'Retournement sur ordre : sage renoncement',
                NiveauLog);
              Result := True;
              Form_FeuRouge.Free;
              Form_FeuRouge := Nil;
              Exit;
              { c'est plus sage en effet }
            end;
            Form_FeuRouge.Free;
            Form_FeuRouge := Nil;
            Logproc(procName,
              'Retournement sur ordre : "perseverare diabolicum"', NiveauLog);

          end

          else

          begin // retournement sans problème
            Logproc(procName, 'Feu vert pour le retournement sur ordre',
              NiveauLog);
            Form_FeuVert := TForm_FeuVert.Create(nil);
            Form_FeuVert.Show;
            Daccord_Confirmer := false;
            Daccord_Annuler := false;
            Debut_Attente := GetTickCount;
            while (not(Daccord_Confirmer) and not(Daccord_Annuler) and
              (GetTickCount - Debut_Attente < 1000 * Delai_Decision)) do
            Begin
              tempo := GetTickCount;
              while GetTickCount - tempo < Clignotement do
                Application.ProcessMessages;
              Form_FeuVert.label_CompteARebours.Caption :=
                IntToStr(Delai_Decision -
                trunc((GetTickCount - Debut_Attente) / 1000));
              Form_FeuVert.Image_FeuVert.Visible :=
                not(Form_FeuVert.Image_FeuVert.Visible);
              Application.ProcessMessages;
            End;
            if (GetTickCount - Debut_Attente >= 1000 * Delai_Decision) then
              Daccord_Confirmer := True;
            if not(Daccord_Confirmer) then
            begin
              Logproc(procName, 'Annulation du retournement sur ordre',
                NiveauLog);
              Result := True;
              Form_FeuVert.Free;
              Form_FeuVert := Nil;
              Exit;
            end;
            Form_FeuVert.Free;
            Form_FeuVert := Nil;
            Logproc(procName, 'Confirmation du retournement sur ordre',
              NiveauLog);
          end;

        end

      end;
      // fin de préparation du retournement sur ordre  *******

      if Sign(Lieu.Lat) * AnglePolaire < Sign(Lieu.Lat) *
        AnglePolaireLimite_FerACheval

      then // Si, après retournement, on est trop loin du pôle
      begin // pointage impossible
        Logproc(procName, 'Feu rouge : trop bas sous le pôle', NiveauLog);
        Form_FeuRouge := TForm_FeuRouge.Create(nil);
        Form_FeuRouge.Show;
        Daccord_Renoncer := false;
        Daccord_Perseverer := false;
        Debut_Attente := GetTickCount;
        while (not(Daccord_Renoncer) and not(Daccord_Perseverer) and
          (GetTickCount - Debut_Attente < 1000 * Delai_Decision)) do
        Begin
          tempo := GetTickCount;
          while GetTickCount - tempo < Clignotement do
            Application.ProcessMessages;
          Form_FeuRouge.label_CompteARebours.Caption :=
            IntToStr(Delai_Decision -
            trunc((GetTickCount - Debut_Attente) / 1000));
          Form_FeuRouge.Image_FeuRouge.Visible :=
            not(Form_FeuRouge.Image_FeuRouge.Visible);
          Application.ProcessMessages;
        End;
        if (GetTickCount - Debut_Attente >= 1000 * Delai_Decision) then
          Daccord_Renoncer := True;
        if Daccord_Renoncer then
        begin
          Logproc(procName, 'Pointage trop bas sous le pôle : sage renoncement',
            NiveauLog);
          Result := True;
          Form_FeuRouge.Free;
          Form_FeuRouge := Nil;
          Exit;
          { c'est plus sage en effet }
        end;
        Logproc(procName,
          'Pointage trop bas sous le pôle : "perseverarer diabolicum"',
          NiveauLog);
        Form_FeuRouge.Free;
        Form_FeuRouge := Nil;
      end;

      // Test préalable : passage retourné de l'extrême Est à l'extrême Ouest ##
      // -----------------------------------------------------------------------
      CalculePositionMonture;
      // Si la position courante et la position cible sont de part et d'autre
      // du méridien,
      if ((GerMountSetup.LongitudeHorairePointage > Pi_d_2)
        xor (LongitudeHoraire > Pi_d_2))
      // et que la position courante est plus basse
      // que la distance entre l'horizon et le Pôle,
        and (GerMountSetup.AnglePolairePointage * Sign(Lieu.Lat) < -Lieu.Lat *
        Sign(Lieu.Lat))
      // et qu'il en est de même pour la position cible,
        and (AnglePolaire * Sign(Lieu.Lat) < -Lieu.Lat * Sign(Lieu.Lat))

      then
      (* alors on commence par remonter le tube jusqu'à la distance
        entre l'horizon et le Pôle.
        Sinon le tube riquerait de flirter avec l'horizon, voire de pointer
        sous l'horizon. *)

      begin
        Logproc(procName, 'Pointage de l''extrême Ouest à l''extrême Est',
          NiveauLog);
        MoveStepsDelta :=
          -round(SpeedIntMCMT.Resol_DEC * (GerMountSetup.AnglePolairePointage +
          Lieu.Lat) / T_2pi);
        Mount.MoveAxe(MoveStepsDelta, C_Delta);
        while IsMCMTSlewing(C_Delta) do
          WaitMainthread(procName);;
        CalculePositionMonture;
      end;

      AlphaDiff := LongitudeHoraire - GerMountSetup.LongitudeHorairePointage;

      if AlphaDiff > Pi then
        AlphaDiff := AlphaDiff - T_2pi;

      if AlphaDiff < -Pi then
        AlphaDiff := AlphaDiff + T_2pi;

      if Demande_de_Retournement //
      // test indispensable,
      // sinon le retournement dans le sens anti horaire tourne à l'envers
      then
      begin
        if LongitudeHoraire < Pi_d_2 //
        then
          AlphaDiff := -Pi
        else
          AlphaDiff := +Pi
      end;

      DeltaDiff := AnglePolaire - GerMountSetup.AnglePolairePointage;
      DeltaDiffLat := DeltaDiff * Sign(Lieu.Lat);

      // réglage des timers **************************************************

      // dans certains cas il est impératif de commencer par dégager le
      // télescope pour un mouvement sur l'axe alpha.

      Ecart := abs(DeltaDiff) / Omega_DEC_sur_Omega_AD;
      // Si l'écart, toujours positif, est suffisant pour le faire
      if Ecart < abs(AlphaDiff)

      then
      begin

        // Deuxième test : évitement de l'horizon télescope retourné ###########
        // ---------------------------------------------------------------------
        // Si l'angle polaire de la cible est négatif (hémisphère sud : positif)
        if (Sign(Lieu.Lat) * AnglePolaire < 0)
        // et dans un mouvement décroissant (hémisphère sud : croissant),
          and (DeltaDiffLat < 0)
        (* il faut déclancher le mouvement alpha d'abord
          afin d'éviter de pointer sous l'horizon *)

        then
        begin
          Logproc(procName, 'Pointage retourné se rapprochant de l''horizon',
            NiveauLog);
          TimerRetardateur.DabordAlpha := True;
          if AlphaDiff > 0 //
          then
            TimerRetardateur.Declanchement := LongitudeHoraire - Ecart
          else
            TimerRetardateur.Declanchement := LongitudeHoraire + Ecart
        end;

        // troisième test : évitement de l'horizon télescope non retourné ######
        // ---------------------------------------------------------------------
        // L'angle polaire en cours étant positif (hémisphère sud <0),
        if (Sign(Lieu.Lat) * GerMountSetup.AnglePolairePointage > 0)
        // va-t-il croître ? (hémisphère sud : décroître)
          and (DeltaDiffLat > 0)

        then
        (* alors il faut déclancher le mouvement alpha d'abord
          afin d'éviter de pointer sous l'horizon *)

        begin
          Logproc(procName,
            'Pointage non retourné se rapprochant de l''horizon', NiveauLog);
          TimerRetardateur.DabordAlpha := True;
          if LongitudeHoraire > GerMountSetup.LongitudeHorairePointage //
          then
            TimerRetardateur.Declanchement := LongitudeHoraire - Ecart
          else
            TimerRetardateur.Declanchement := LongitudeHoraire + Ecart
        end;
      end; // fin de réglage des timers ***************************************

    end // Monture Fer à cheval

  end // Monture Allemande ou Monture Fer-à-cheval
  // *********************** Monture à fourche *********************************
  // ***************************************************************************
  else

  begin // Monture à fourche

    if ((GerMountSetup.Declinaison_Polaire_Limite < 0) and
      (Delta < GerMountSetup.Declinaison_Polaire_Limite)) or
      ((GerMountSetup.Declinaison_Polaire_Limite > 0) and
      (Delta > GerMountSetup.Declinaison_Polaire_Limite)) then
    begin // pointage impossible
      showmessage('Le régla de la déclinaison a-t-il été fait???');
      Form_FeuRouge := TForm_FeuRouge.Create(nil);
      Form_FeuRouge.Show;
      Daccord_Renoncer := false;
      Daccord_Perseverer := false;
      Debut_Attente := GetTickCount;
      while (not(Daccord_Renoncer) and not(Daccord_Perseverer) and
        (GetTickCount - Debut_Attente < 1000 * Delai_Decision)) do
      Begin
        tempo := GetTickCount;
        while GetTickCount - tempo < Clignotement do
          Application.ProcessMessages;
        Form_FeuRouge.label_CompteARebours.Caption :=
          IntToStr(Delai_Decision -
          trunc((GetTickCount - Debut_Attente) / 1000));
        Form_FeuRouge.Image_FeuRouge.Visible :=
          not(Form_FeuRouge.Image_FeuRouge.Visible);
        Application.ProcessMessages;
      End;
      if (GetTickCount - Debut_Attente >= 1000 * Delai_Decision) then
        Daccord_Renoncer := True;
      if Daccord_Renoncer then
      begin
        Result := True;
        Form_FeuRouge.Free;
        Form_FeuRouge := Nil;
        Exit;
        { c'est plus sage en effet }
      end;
      Form_FeuRouge.Free;
      Form_FeuRouge := Nil;
    end;

    AnglePolaire := Delta - Pi_d_2;
    DeltaDiff := Delta - L_DeltaPointage;

    if GerMountSetup.Passage_Interdit

    then (* l'algorithme est tel que le télescope ne peut pas faire des tours
      complets autour de l'axe horaire. *)
    begin
      if (GerMountSetup.AngleHorairePointagePrecedent > 0) and
        (AH(Longitude, L_AlphaPointage, SpeedIntMCMT.GMT) < 0)

      then
        GerMountSetup.AngleHorairePointage := AH(Longitude, L_AlphaPointage,
          SpeedIntMCMT.GMT) + T_2pi

      else
        GerMountSetup.AngleHorairePointage := AH(Longitude, L_AlphaPointage,
          SpeedIntMCMT.GMT);

      AlphaDiff := GerMountSetup.AngleHoraire -
        GerMountSetup.AngleHorairePointage;
    end

    else (* Algorithme plus rapide autorisant le télescope à tourner librement
      autour de l'axe alpha, ce qui peut être un inconvénient. *)
    begin
      AlphaDiff := L_AlphaPointage;
      if Alpha - Pi > L_AlphaPointage then
        AlphaDiff := AlphaDiff + T_2pi
      else if L_AlphaPointage - Pi > Alpha then
        Alpha := Alpha + T_2pi;
      AlphaDiff := AlphaDiff - Alpha;
    end;

    (* test: se rapproche-t-on de l'horizon ?
      et peut-on retarder le déclanchement du mouvement delta ?
      si oui, il faudra le faire *)

    if (DeltaDiff < 0) and (abs(AlphaDiff) > abs(DeltaDiff) /
      Omega_DEC_sur_Omega_AD)

    then
    begin
      TimerRetardateur.DabordAlpha := True;
      if (AlphaDiff > 0)

      then
        TimerRetardateur.Declanchement := GerMountSetup.AngleHoraire + DeltaDiff
          / Omega_DEC_sur_Omega_AD
      else
        TimerRetardateur.Declanchement := GerMountSetup.AngleHoraire - DeltaDiff
          / Omega_DEC_sur_Omega_AD;
    end;
  end; // Monture à fourche


  // Steps to MOVE for slew

  MoveStepsDelta := round(SpeedIntMCMT.Resol_DEC * DeltaDiff / (T_2pi));
  MoveStepsAlpha := round(SpeedIntMCMT.Resol_AD * AlphaDiff / (T_2pi));
  Logproc(procName, 'Movesteps ' + IntToStr(MoveStepsAlpha) + ' ' +
    FloatToStr(MoveStepsDelta), NiveauLog);

  // rattrapage de jeu ********************************************************
  // **************************************************************************

  TimerBacklash.Alpha := false;
  TimerBacklash.Delta := false;

  Try
    if BackLash.Activated then
    begin
      If (MoveStepsAlpha < 0) then
      begin
        TimerBacklash.Alpha := True;
        dec(MoveStepsAlpha, BackLash.StepAD);
      end;

      Case BackLash.Delta_Mode of
        0:
          ; // Backlash Delta déactivé

        1:
          begin // Correction lors d'un déplacement vers le Nord
            if ((MoveStepsDelta > 0) and
              (L_DeltaPointage < (90 - BackLash.Value / 60) * Pi / 180)) then
            begin
              TimerBacklash.Delta := True;
              Inc(MoveStepsDelta, BackLash.StepDEC);
              BackLash.North := True;
            end;
          end;

        2:
          begin // Correction lors d'un déplacement vers le Sud
            if ((MoveStepsDelta < 0) and
              (L_DeltaPointage > (-90 + BackLash.Value / 60) * Pi / 180)) then
            begin
              TimerBacklash.Delta := True;
              dec(MoveStepsDelta, BackLash.StepDEC);
              BackLash.North := false;
            end;
          end;

        3:
          begin // Correction lors d'un déplacement vers le Zénith
            Test := (tan(Latitude) < tan(Delta) *
              cos(GerMountSetup.AngleHoraire)) xor (AnglePolaire < 0);
            if (MoveStepsDelta > 0) and Test then
            begin
              TimerBacklash.Delta := True;
              Inc(MoveStepsDelta, BackLash.StepDEC);
              BackLash.North := True;
            end;
            if (MoveStepsDelta < 0) and not(Test) then
            begin
              TimerBacklash.Delta := True;
              dec(MoveStepsDelta, BackLash.StepDEC);
              BackLash.North := false;
            end;
          end;

        4:
          begin // Correction lors d'un déplacement vers l'Horizon
            Test := (tan(Latitude) < tan(Delta) *
              cos(GerMountSetup.AngleHoraire)) xor (AnglePolaire < 0);
            if (MoveStepsDelta > 0) and not(Test) then
            begin
              TimerBacklash.Delta := True;
              Inc(MoveStepsDelta, BackLash.StepDEC);
              BackLash.North := True;
            end;
            if (MoveStepsDelta < 0) and Test then
            begin
              TimerBacklash.Delta := True;
              dec(MoveStepsDelta, BackLash.StepDEC);
              BackLash.North := false;
            end;
          end;
      end; { case }
    end; // Backslash activated

    // programmation des timers ***********************************************
    // ************************************************************************

    if TimerRetardateur.DabordDelta or TimerRetardateur.DabordAlpha then
    begin
      TimerRetardateur.Interval := 1000;
      TimerRetardateur.AlphaCroissant := (AlphaDiff > 0);
      TimerRetardateur.DeltaCroissant := (Sign(Lieu.Lat) * DeltaDiff > 0);
      if TimerRetardateur.DabordDelta
      then { Déclanchement mouvement Delta, Alpha en attente }
      begin
        Mount.MoveAxe(MoveStepsDelta, C_Delta);
        TimerRetardateur.MoveSteps := MoveStepsAlpha;
        TimerRetardateur.Enabled := True;
      end
      else { Déclanchement mouvement Alpha, Delta en attente }
      begin
        Mount.MoveAxe(MoveStepsAlpha, C_Alpha);
        TimerRetardateur.MoveSteps := MoveStepsDelta;
        TimerRetardateur.Enabled := True;
      end;
    end
    else { Déclanchement simultané Alpha et Delta }
      Mount.Move(MoveStepsAlpha, MoveStepsDelta);
  Finally
  End;

  if TimerBacklash.Alpha or TimerBacklash.Delta then
  begin
    TimerBacklash.Interval := 1000;
    TimerBacklash.Flag := 0;
    TimerBacklash.Enabled := True;
    Logproc(procName, 'Backslash enabled', NiveauLog);
  end;

  STSTel.AlphaOldPoint := Alpha; // always in this proc.
  STSTel.DeltaOldPoint := Delta;

  GerMountSetup.AngleHorairePointagePrecedent := GerMountSetup.AngleHoraire;
  GerMountSetup.DatePointagePrecedent := now;

  if GerMountSetup.Monture_Allemande or GerMountSetup.Monture_FerACheval then
  begin
    GerMountSetupSem.Enter;
    GerMountSetup.TelescopeZenithOuest := (AnglePolaire * Sign(Lieu.Lat) > 0);
    // Hémisphère sud
    GerMountSetupSem.Leave;
    WriteBoolToReg('TelescopeZenithOuest', TelescopeOuest);
  end;

  // Must be send back
  Accuracy := DegToRad(1 / 30);
  Result := True;

  Logproc(procName, 'End Slewing', NiveauLog);
  LogEndProc(procName, NiveauLog);

end;

/// ///////////////////////////////////////////////////////////////////////////
function TMount.IsAxisSlewing_Backlash(Axis: integer): boolean;
begin
  Result := IsMCMTSlewing(Axis) or TimerBacklash.Enabled;
end;

/// ///////////////////////////////////////////////////////////////
Function TMount.IsMCMTSlewing(Axis: integer): boolean;
Const
  procName = 'IsMCMTSlewing';

var
  RecBuff: array [0 .. 7] of byte;
  SendBuff: array [0 .. 3] of byte;
  abyte, numbyte, retry: byte;
  NbOfBytesWrite, NbOfBytesRead: LongWord;
  deviceready: integer;
  HPort: THandle;
begin
  Result := false;
  numbyte := 2;
  SendBuff[0] := AxeZero + Axis;
  SendBuff[1] := 255;
  retry := 3;
  Result := false;
  // Read a single byte from Interface
  Repeat
    FlushWriteRead(SendBuff, numbyte, NbOfBytesWrite, RecBuff, 1,
      NbOfBytesRead);
    abyte := RecBuff[0];
    retry := retry - 1;
  until (retry = 0) or (NbOfBytesRead <> 0);
  if (abyte = 1) then
    deviceready := 1
  else
    deviceready := 0;
  If (NbOfBytesRead = 0) then
    raise Exception.Create('Erreur lecture état mouvement ' + Version +
      ', pas de réponse !');
  Result := (deviceready = 0); // 0 = pas de mouvements
end;

/// ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
Function TMount.Move(MoveStepsAlpha, MoveStepsDelta: integer): boolean;
begin
  Mount.MoveAxe(MoveStepsDelta, C_Delta);
  Mount.MoveAxe(MoveStepsAlpha, C_Alpha);
  Result := True;
end;

/// ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
procedure TMount.MoveAxe(MoveSteps, Axe: integer);
var
  MMSB, MSB, LSB, LLSB: byte;
  astring: ShortString;
Const
  procName = 'TelescopeMoveAxe';
  NiveauLog = 0;
begin
  LogEnterProc(procName, NiveauLog);
  Logproc(procName, Format('Axe=%d Step=%d', [Axe, MoveSteps]), NiveauLog);
  if MoveSteps = 0 then
    Exit;
  If (abs(MoveSteps) > 0) then
  begin
    MMSB := (abs(MoveSteps) shr 24) and $7F;
    MSB := (abs(MoveSteps) shr 16) and $FF;
    LSB := (abs(MoveSteps) shr 8) and $FF;
    LLSB := abs(MoveSteps) and $FF;
    If MoveSteps < 0 then
      MMSB := MMSB or $80;
    // While IsMCMTSlewing(Axe) do
    // WaitMainthread(procName);
    astring := 'p' + AnsiChar(MMSB) + AnsiChar(MSB) + AnsiChar(LSB) +
      AnsiChar(LLSB);
    sendcommand(astring, 0, Axe);
  end;
  LogEndProc(procName, NiveauLog);
end;
/// ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

procedure TMount.MoveAxis(Axe: TelescopeAxes; Rate: Double);
Const
  procName = 'MoveAxis';
  NiveauLog = 1;
var
  StopAlpha, StopDelta: boolean;
  astring: ShortString;
  LSpeeds: Tspeeds;
  OutC, Axis: integer;
  Ordre: AnsiChar;
  STrace: string;
  SIGNE, MMSB, MSB, LSB, LLSB: byte;
  VPasPars: Double;
  Compteur: LongWord;

  function Pas2DegAD(Pas: Double): Double;
  begin
    Result := Pas / SpeedIntMCMT.Resol_AD * 360;
  end;

  function Pas2DegDEC(Pas: Double): Double;
  begin
    Result := Pas / SpeedIntMCMT.Resol_DEC * 360;
  end;

  function AxeVitesse(Axe: integer; Vitesse: AnsiChar): boolean;
  begin
    try
      while IsAxisSlewing_Backlash(Axe) do
        WaitMainthread(procName);
      astring := Vitesse + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) +
        AnsiChar(0);
      sendcommand(astring, 0, Axe);
      Result := True;
    except
      Result := false;
    end;
  end;

begin
  LogEnterProc(procName, NiveauLog);
  if fParked then
  begin
    WriteToTrace('MoveAxis error telescope parked');
    AscomError('Telescope is parked', $80040401);
  end
  else If (InterlockedCompareExchange(Stopping, 1, 1) = 1) then
  // Do not enter because stopping is pending
  begin
    Exit;
  end;
  SpeedsSection.Enter;
  LSpeeds := Speeds;
  SpeedsSection.Leave;
  // Monture allemande ***********************************************
  // Do not handle for mount correction
  If GerMountSetup.Monture_Allemande and TelescopeOuest and (Axe = axisPrimary)
  then
    Rate := -Rate;
  // ***************************
  StopAlpha := false;
  StopDelta := false;
  if Axe = C_Alpha then
    StopAlpha := True;
  if Axe = C_Delta then
    StopDelta := True;
  if (Rate = 0) and not(MCMT2021) then // case of stop!!
  begin
    if not(STOPTelescope(StopAlpha, StopDelta)) then
    begin
      WriteToTrace('MoveAxis error Stop impossible');
      AscomError('Stop Axis impossible', E_INVALID_VALUE);
    end;
  end
  else
  begin
    if Axe = axisPrimary then
    begin
      STrace := 'MoveAxis RightAscension';
      Axis := C_Alpha;
      StopAlpha := True; // in case of stop!
      if Rate = 0 then
      begin
        astring := 'S' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) + AnsiChar(0);
        LSpeeds.SpeedAlpha := SSideral;
      end
      else if FreeSpeed then
      begin
        VPasPars := Rate / 360 * SpeedIntMCMT.Resol_AD; // Deg/s ->Pas/s
        Compteur := round(150000000 / abs(VPasPars) - 1);
        SIGNE := 0;
        if (VPasPars > 0) then
          SIGNE := 1;
        MMSB := HH(Compteur);
        MSB := LH(Compteur);
        LSB := HL(Compteur);
        LLSB := LL(Compteur);
        astring := 'd' + AnsiChar(MMSB) + AnsiChar(MSB) + AnsiChar(LSB) +
          AnsiChar(LLSB) + AnsiChar(SIGNE);
      end
      else
      begin
        if Rate < 0 then // OUEST
        begin
          if Rate <> 0 then
            LEDO.Green;
          if abs(abs(Rate) - VitesseMin[Axe, 2]) < 0.1 then
          begin
            Ordre := 'X';
            LSpeeds.SpeedAlpha := SMax;
          end
          else if abs(abs(Rate) - VitesseMin[Axe, 1]) < 0.01 then
          begin
            Ordre := 'G';
            LSpeeds.SpeedAlpha := SMedium;
          end
          else
          begin
            Ordre := 'D';
            LSpeeds.SpeedAlpha := SSideral;
          end;
        end
        else // EST
        begin
          if Rate <> 0 then
            LEDE.Green;
          if abs(abs(Rate) - VitesseMin[Axe, 2]) < 0.1 then
          begin
            Ordre := 'W';
            LSpeeds.SpeedAlpha := SMax;
          end
          else if abs(abs(Rate) - VitesseMin[Axe, 1]) < 0.01 then
          begin
            Ordre := 'F';
            LSpeeds.SpeedAlpha := SMedium;
          end
          else
          begin
            Ordre := 'Q';
            LSpeeds.SpeedAlpha := SSideral;
          end;
        end;
      end;
    end
    else
    begin
      STrace := 'MoveAxis Declination';
      Axis := C_Delta;
      StopDelta := True; // in case of stop!
      if Rate = 0 then
      begin
        astring := 'S' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) + AnsiChar(0);
        LSpeeds.SpeedAlpha := SSideral;
      end
      else if FreeSpeed then
      begin
        VPasPars := Rate / 360 * SpeedIntMCMT.Resol_AD; // Deg/s ->Pas/s
        Compteur := round(150000000 / abs(VPasPars) - 1);
        SIGNE := 0;
        if (VPasPars > 0) then
          SIGNE := 1;
        MMSB := HH(Compteur);
        MSB := LH(Compteur);
        LSB := HL(Compteur);
        LLSB := LL(Compteur);
        astring := 'd' + AnsiChar(MMSB) + AnsiChar(MSB) + AnsiChar(LSB) +
          AnsiChar(LLSB) + AnsiChar(SIGNE);
      end
      else
      begin
        if Rate < 0 then // SUD
        begin
          if Rate <> 0 then
            LEDS.Green;
          if abs(abs(Rate) - VitesseMin[Axe, 2]) < 0.1 then
          begin
            Ordre := 'W';
            LSpeeds.SpeedDelta := SMax;
          end
          else if abs(abs(Rate) - VitesseMin[Axe, 1]) < 0.01 then
          begin
            Ordre := 'F';
            LSpeeds.SpeedDelta := SMedium;
          end
          else
          begin
            Ordre := 'Q';
            LSpeeds.SpeedDelta := SSideral;
          end;
        end
        else // NORD
        begin
          if Rate <> 0 then
            LEDN.Green;
          if abs(abs(Rate) - VitesseMin[Axe, 2]) < 0.1 then
          begin
            Ordre := 'X';
            LSpeeds.SpeedDelta := SMax;
          end
          else if abs(abs(Rate) - VitesseMin[Axe, 1]) < 0.01 then
          begin
            Ordre := 'G';
            LSpeeds.SpeedDelta := SMedium;
          end
          else
          begin
            Ordre := 'D';
            LSpeeds.SpeedDelta := SSideral;
          end;
        end;
      end;
    end;
    if MCMT2021 then
    begin
      try
        while IsAxisSlewing_Backlash(Axe) and not(MoveAxisEnCours) do
          WaitMainthread(procName);
        sendcommand(astring, 0, Axe);
        FMoveActif[Axe] := Rate <> 0;
        if Rate = 0 then
          MoveAxisEnCours := false
        else
          MoveAxisEnCours := True;
      except
        WriteToTrace('MoveAxis error move impossible');
        AscomError('Move Axis impossible', E_INVALID_VALUE);
      end;
    end
    else
    begin
      if not(AxeVitesse(Axis, Ordre)) then
      begin
        WriteToTrace('MoveAxis error move impossible');
        AscomError('Move Axis impossible', E_INVALID_VALUE);
      end;
    end;
  end;
  WriteToTrace(STrace + ' ' + FloatToStr(Rate) + '°/s');
  SpeedsSection.Enter;
  Speeds := LSpeeds;
  SpeedsSection.Leave;
  LogEndProc(procName, NiveauLog);
end;

function TMount.MoveTelescopeSub(Direction: TDirection; Speed: TSpeed;
  HandleGerMount: boolean): boolean;
var
  astring: ShortString;
  LSpeeds: Tspeeds;
  OutC: integer;
Const
  procName = 'MoveTelescope';
  NiveauLog = 0;
begin
  LogEnterProc(procName, NiveauLog);
  Result := ERROR;

  If (InterlockedCompareExchange(Stopping, 1, 1) = 1) then
  // Do not enter because stopping is pending
  begin
    Result := NOERROR;
    Logproc(procName, 'Exits because a stopping is still pending', NiveauLog);
    LogEndProc(procName, NiveauLog);
    Exit;
  end;

  SpeedsSection.Enter;
  LSpeeds := Speeds;
  SpeedsSection.Leave;

  Logproc(procName, 'Move_Telescope start', NiveauLog);

  // Monture allemande ***********************************************
  // Do not handle for mount correction
  If GerMountSetup.Monture_Allemande and TelescopeOuest and HandleGerMount then
  begin
    case Direction of
      DNord:
        Direction := DSud;
      DSud:
        Direction := DNord;
    end;
  end;
  // ***************************

  Try

    case Direction of
      DNord:
        begin
          // On a demandé d'aller vers le Nord : Delta augmente
          case Speed of
            SMax:
              begin // Fournir la vitesse VMax :
                while IsAxisSlewing_Backlash(C_Delta) do
                  WaitMainthread(procName);

                astring := 'X' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) +
                  AnsiChar(0);
                sendcommand(astring, 0, 1);
                LSpeeds.SpeedDelta := SMax;
              end;
            SMedium:
              begin // Fournir la vitesse VMed :
                while IsAxisSlewing_Backlash(C_Delta) do
                  WaitMainthread(procName);

                astring := 'G' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) +
                  AnsiChar(0);
                sendcommand(astring, 0, 1);
                LSpeeds.SpeedDelta := SMedium;
              end;
            SSideral:
              begin // Fournir la vitesse VMin :
                while IsAxisSlewing_Backlash(C_Delta) do
                  WaitMainthread(procName);

                astring := 'D' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) +
                  AnsiChar(0);
                sendcommand(astring, 0, 1);
                LSpeeds.SpeedDelta := SSideral;
              end;
          end;
        end;

      DSud:
        begin
          // On a demandé d'aller vers le Sud : Delta diminue
          case Speed of
            SMax:
              begin // Fournir la vitesse VMax :
                while IsAxisSlewing_Backlash(C_Delta) do
                  WaitMainthread(procName);

                astring := 'W' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) +
                  AnsiChar(0);
                sendcommand(astring, 0, 1);
                LSpeeds.SpeedDelta := SMax;
              end;
            SMedium:
              begin // Fournir la vitesse VMed :
                while IsAxisSlewing_Backlash(C_Delta) do
                  WaitMainthread(procName);

                astring := 'F' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) +
                  AnsiChar(0);
                sendcommand(astring, 0, 1);
                LSpeeds.SpeedDelta := SMedium;
              end;
            SSideral:
              begin // Fournir la vitesse VMin :
                while IsAxisSlewing_Backlash(C_Delta) do
                  WaitMainthread(procName);

                astring := 'Q' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) +
                  AnsiChar(0);
                sendcommand(astring, 0, 1);
                LSpeeds.SpeedDelta := SSideral;
              end;
          end;
        end;

      DEst:
        begin
          // On a demandé d'aller vers l'Est : Alpha augmente
          case Speed of
            SMax:
              begin // Fournir la vitesse VMax :
                while IsAxisSlewing_Backlash(C_Alpha) do
                  WaitMainthread(procName); // Attend la fin de rampe

                astring := 'W' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) +
                  AnsiChar(0);
                sendcommand(astring, 0, 0);
                LSpeeds.SpeedAlpha := SMax;
              end;
            SMedium:
              begin // Fournir la vitesse VMed :
                while IsAxisSlewing_Backlash(C_Alpha) do
                  WaitMainthread(procName);

                astring := 'F' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) +
                  AnsiChar(0);
                sendcommand(astring, 0, 0);
                LSpeeds.SpeedAlpha := SMedium;
              end;
            SSideral:
              begin // Fournir la vitesse VMin :
                while IsAxisSlewing_Backlash(C_Alpha) do
                  WaitMainthread(procName);

                astring := 'Q' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) +
                  AnsiChar(0);
                sendcommand(astring, 0, 0);
                LSpeeds.SpeedAlpha := SSideral;
              end;
          end;
        end;

      DOuest:
        begin
          // On a demandé d'aller vers l'Ouest : Alpha diminue
          case Speed of
            SMax:
              begin // Fournir la vitesse VMax :
                while IsAxisSlewing_Backlash(C_Alpha) do
                  WaitMainthread(procName);

                astring := 'X' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) +
                  AnsiChar(0);
                sendcommand(astring, 0, 0);
                LSpeeds.SpeedAlpha := SMax;
              end;
            SMedium:
              begin // Fournir la vitesse VMed :
                while IsAxisSlewing_Backlash(C_Alpha) do
                  WaitMainthread(procName);

                astring := 'G' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) +
                  AnsiChar(0);
                sendcommand(astring, 0, 0);
                LSpeeds.SpeedAlpha := SMedium;
              end;
            SSideral:
              begin // Fournir la vitesse VMin :
                while IsAxisSlewing_Backlash(C_Alpha) do
                  WaitMainthread(procName);

                astring := 'D' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) +
                  AnsiChar(0);
                sendcommand(astring, 0, 0);
                LSpeeds.SpeedAlpha := SSideral;
              end;
          end;
        end;
    end;

  Finally
  End;

  Result := NOERROR;

  Logproc(procName, 'Move_Telescope end', NiveauLog);

  SpeedsSection.Enter;
  Speeds := LSpeeds;
  SpeedsSection.Leave;

  LogEndProc(procName, NiveauLog);
end;

procedure TMount.Park;
Const
  procName = 'Park';
  NiveauLog = 0;
var
  AH_Temp, Delta_Temp: Double;
begin
  LogEnterProc(procName, NiveauLog);
  WriteToTrace('Park');
  if (not(fParked)) then
  begin
    if not(FTracking) then
    begin
      ReturnToSideralSpeed;
      FTracking := True;
    end;
    AH_Temp := fParkAH * Pi / 12;
    Delta_Temp := fParkDelta * Pi / 180;
    if not(ParkTel_at(AH_Temp, Delta_Temp)) then
    begin
      WriteToTrace('Park error');
      AscomError('Park failed', $80040400);
    end;
    fParked := True;
    Form2.BitBtnSideral.Enabled := false;
    Form2.LabelSideral.Color := clRed;
  end;
  WriteToTrace('Park');
  LogEndProc(procName, NiveauLog);
end;

function TMount.ParkTel_at(AHPark, Dec2000: Double): boolean;
var
  Accuracy: Double;
  Reg: TRegistry;
  AlphaPark: Double;

Const
  procName = 'ParkTel_at';

begin
  is_Parking := True;
  TimerPark.AngleHour := AHPark;
  TimerPark.Delta := Dec2000;
  BackLash.Saved_Park := BackLash.Activated;
  // We desactivate backlash, but keep the state in mind
  BackLash.Activated := false;

  AlphaPark := CalculeTSL(now + SpeedIntMCMT.GMT / 24, Lieu.Long) - AHPark;
  Result := InitTelescopeSeeker(AlphaPark, Dec2000, Lieu.Lat, Lieu.Long,
    Accuracy);

  TimerPark.Interval := 1000;
  TimerPark.Flag := 1;
  TimerPark.Enabled := True;

  Reg := TRegistry.Create;
  Reg.RootKey := HKEY_CURRENT_USER;

  if not(Reg.OpenKey('SOFTWARE\MCMT32\', false)) then
    Reg.OpenKey('SOFTWARE\MCMT32\', True);

  Reg.WriteFloat('Park_AH', AHPark);
  Reg.WriteFloat('Park_Dec', Dec2000);

  Reg.CloseKey;
  Reg.Free;
end;

function TMount.PulseGuide(RaInd, DecInd, MsRa, MsDec: Word): boolean; stdcall;
// RaInd=0 = ALpha+
// RaInd=1 = ALpha-
Const
  NoFliphandlingDueToGermanMount = false;
var
  astring: ShortString;
  b: byte;
  l: longInt;
begin
  Try
    Result := false;
    if PulseGuideFirmware then
    begin
      If (MsRa > 0) then
      begin
        l := MsRa;
        astring := 'Y';
        b := (l shr 24) and $FF;
        If (RaInd = 0) then
        begin
          b := (b or $80);
          LEDE.Green;
        end
        else
          LEDO.Green;
        astring := astring + AnsiChar(b);
        b := (l shr 16) and $FF;
        astring := astring + AnsiChar(b);
        b := (l shr 8) and $FF;
        astring := astring + AnsiChar(b);
        b := l and $FF;
        astring := astring + AnsiChar(b);
        sendcommand(astring, 0, C_Alpha);
        TimerAlphaPulse.StopOrderAlpha := True;
        TimerAlphaPulse.StopOrderDecli := false;
        TimerAlphaPulse.Interval := MsRa;
        TimerAlphaPulse.Enabled := True;
        TimerAlphaPulse.IsPulse := True;
      end;
      If (MsDec > 0) then
      begin
        l := MsDec;
        astring := 'Y';
        b := (l shr 24) and $FF;
        If not(DecInd = 0) then
        begin
          b := (b or $80);
          LEDS.Green;
        end
        else
          LEDN.Green;
        astring := astring + AnsiChar(b);
        b := (l shr 16) and $FF;
        astring := astring + AnsiChar(b);
        b := (l shr 8) and $FF;
        astring := astring + AnsiChar(b);
        b := l and $FF;
        astring := astring + AnsiChar(b);
        sendcommand(astring, 0, C_Delta);
        TimerDecliPulse.Interval := MsDec;
        TimerDecliPulse.StopOrderAlpha := false;
        TimerDecliPulse.Interval := MsDec;
        TimerDecliPulse.Enabled := True;
        TimerDecliPulse.IsPulse := True;
      end;
    end
    else
    begin
      If (MsRa > 0) then
      begin
        If (RaInd = 0) then
          LEDE.Green
        else
          LEDO.Green;
        If (RaInd = 0) then
          MoveTelescopeSub(DEst, SSideral, NoFliphandlingDueToGermanMount)
        else
          MoveTelescopeSub(DOuest, SSideral, NoFliphandlingDueToGermanMount);

        TimerAlphaPulse.Interval := MsRa;
        TimerAlphaPulse.StopOrderAlpha := True;
        TimerAlphaPulse.StopOrderDecli := false;
        TimerAlphaPulse.Enabled := True;
        TimerAlphaPulse.IsPulse := True;
      end;

      if (MsDec > 0) then
      begin
        If (DecInd = 0) then
          LEDN.Green
        else
          LEDS.Green;
        If (DecInd = 0) then
          MoveTelescopeSub(DNord, SSideral, NoFliphandlingDueToGermanMount)
        else
          MoveTelescopeSub(DSud, SSideral, NoFliphandlingDueToGermanMount);

        TimerDecliPulse.Interval := MsDec;
        TimerDecliPulse.StopOrderAlpha := false;
        TimerDecliPulse.StopOrderDecli := True;
        TimerDecliPulse.Enabled := True;
        TimerDecliPulse.IsPulse := True;
      end;
    end;
    Result := True;
  Except
  End;
end;

Function TMount.RetrieveDataAlphaDelta: boolean; // NOT IN VCL THREAD
var
  AlphaTemp, DeltaTemp: Double;
  i: integer;
  astring, receivestring: ShortString;
  SIGNE, MMSB, MSB, LSB, LLSB: byte;
  tempPEC, temp, U: Double;
  DP: Double;
  DeltaA: Double;
  DeltaD: Double;
  Readtemp: integer;
  H__, M__, S__: Double;
  Index_PecC: integer;
  CasePanel_info_pec: integer;
  CasePecState2: integer;
  CasePecState1: integer;
  position_PECD: Double;
  delta_time: Double;
  AH_Park: Double;
  LTelescopeZenithOuest: boolean;
  L_DeltaRaw: longInt;
  L_AlphaRaw: longInt;
  L_AlphaRawPrevious: longInt;
  L_DeltaRawPrevious: longInt;
  L_ATime: Double;
  L_Alpha: Double;
  L_Delta: Double;
  L_AlphaInit: Double;
  L_AlphaCodeurInit: Double;
  L_DeltaInit: Double;
  L_DeltaCodeurInit: Double;
  S_err: String;
  Vit: array [0 .. 3] of Double;
  V: Double;
Const
  procName = 'RetrieveDataAlphaDelta_Internal';
  NiveauLog = 1;

begin
  LTelescopeZenithOuest := TelescopeOuest;
  Try
    Try
      Result := false;
      DernierRetrieve := now;
      // delta_time = variation du temps sidéral depuis l'initialisation des codeurs.
      // En JOURS
      SectionSTSTel.Enter;
      Try
        STSTel.atime := now;
        L_AlphaRawPrevious := STSTel.AlphaRawPrevious;
        L_DeltaRawPrevious := STSTel.DeltaRawPrevious;
        L_ATime := STSTel.atime;
        L_AlphaInit := STSTel.AlphaInit;
        L_AlphaCodeurInit := STSTel.AlphaCodeurInit;
        L_DeltaInit := STSTel.DeltaInit;
        L_DeltaCodeurInit := STSTel.DeltaCodeurInit;
        delta_time := (STSTel.atime - STSTel.FirstTime) * OmegaSid;
        // Bug corrigé 06 MARS 08, bug de minuit!
      Finally
        SectionSTSTel.Leave;
      End;
      // Delta Time en RADIANS  2Pi = 23h56m04s Temps Local
      // Lecture encodeurs
      // AlphaRaw et DeltaRow : position des codeurs sur quatre octets, en micropas

      If (ReadAlphaDeltaEncoder(L_AlphaRaw, L_DeltaRaw) = _ERROR_) then
      // MCMT toujours branché?
      begin
        Try
          Result := True; // Important sinon mets un message generique
          DisableTimers;
        Finally
          Raise Exception.Create
            ('Le port COM ne répond plus, pas de communication avec MCMT....');
        End;
      end;
      DeltaA := L_AlphaRaw - L_AlphaRawPrevious;
      DeltaD := L_DeltaRaw - L_DeltaRawPrevious;
      // Si c'est une différence trop forte
      // avec la dernière fois ==> erreur  (plus d'un dizième de tour, soit 36°)
      { If (abs(DeltaA) > (SpeedIntMCMT.Resol_AD  / 10)) or
        (abs(DeltaD) > (SpeedIntMCMT.Resol_DEC / 10)) then
        begin
        If (ErrorCountRAce>5) then
        Begin
        DisableTimers ;
        S_err:=Format('Erreur critique de lecture des codeurs '+Version+', la différence entre 5 lectures consécutives est trop importante '+
        ':  RAi=%d,RAf=%d <-> DECi=%d,DECf=%d',
        [L_AlphaRawPrevious,L_AlphaRaw,L_DeltaRawPrevious,L_DeltaRaw]);
        Raise Exception.create(S_err)
        end
        else
        Begin
        Inc(ErrorCountRAce);
        Result        := True; // Ok fine BUT
        Exit;                  // Warning so Exit this proc for another trial
        End;
        End; }
      ErrorCountRAce := 0; // Ok reset le compteur
      Try (* Trace d'une erreur vue par René Roy, assez dur a voir... *)
        // RA
        AlphaTemp := 0;
        AlphaTemp := T_2pi * frac(L_AlphaRaw / SpeedIntMCMT.Resol_AD);
        If not SpeedIntMCMT.Inv_Codeur_AD then
          L_Alpha := T_2pi *
            frac((L_AlphaInit + AlphaTemp - L_AlphaCodeurInit +
            delta_time) / T_2pi)
        else
          L_Alpha := T_2pi *
            frac((L_AlphaInit - AlphaTemp + L_AlphaCodeurInit +
            delta_time) / T_2pi);
        While (L_Alpha >= T_2pi) do
          L_Alpha := L_Alpha - T_2pi; // G_Alpha est alors compris dans [0,T_pi]
        // DEC
        DeltaTemp := 0;
        DeltaTemp := T_2pi * frac(L_DeltaRaw / SpeedIntMCMT.Resol_DEC);
      Except
        On E: Exception do
        begin
          S_err := Format('Erreur de calcul : L_AlphaRaw=%d, ' +
            'SpeedIntMCMT.Resol_AD=%d, ' + 'AlphaTemp=%1.5f, ' +
            'L_AlphaInit=%1.5f, ' + 'L_AlphaCodeurInit=%1.5f, ' +
            'delta_time=%1.5f, ' + 'L_Alpha=%1.5f, ' +

            'L_DeltaRaw=%d, ' + 'SpeedIntMCMT.Resol_DEC=%d, ' +
            'DeltaTemp=%1.5f, ' + 'Exception=%s',

            [L_AlphaRaw, SpeedIntMCMT.Resol_AD, AlphaTemp, L_AlphaInit,
            L_AlphaCodeurInit, delta_time, L_Alpha,

            L_DeltaRaw, SpeedIntMCMT.Resol_DEC, DeltaTemp, E.Message]);

          raise Exception.Create(S_err);
        end;
      End;
      If SpeedIntMCMT.Inv_Codeur_DEC then
      begin
        L_Delta := L_DeltaInit + DeltaTemp - L_DeltaCodeurInit;
        Logproc(procName, 'GDelta1 ' + FloatToStr(L_DeltaInit) + ' ' +
          FloatToStr(DeltaTemp) + ' ' + FloatToStr(L_DeltaCodeurInit),
          NiveauLog);
      end
      else
      begin
        L_Delta := -DeltaTemp + L_DeltaInit + L_DeltaCodeurInit;
        Logproc(procName, 'GDelta2 ' + FloatToStr(L_DeltaInit) + ' ' +
          FloatToStr(DeltaTemp) + ' ' + FloatToStr(L_DeltaCodeurInit),
          NiveauLog);
      end;
      L_Delta := (T_2pi) * frac(L_Delta / (T_2pi));
      Remet2Pi(L_Delta);
      if (L_Delta > Pi_d_2) and (L_Delta <= 3 * Pi_d_2) then
      begin
        if GerMountSetup.Monture_Allemande or GerMountSetup.Monture_FerACheval
        then
          LTelescopeZenithOuest := True;
        L_Delta := Pi - L_Delta;
        L_Alpha := L_Alpha + Pi;
      end
      else
      begin
        if L_Delta >= (3 * Pi / 2) then
          L_Delta := L_Delta - T_2pi;
        if GerMountSetup.Monture_Allemande or GerMountSetup.Monture_FerACheval
        then
        begin
          LTelescopeZenithOuest := false;
          Logproc(procName, 'Met à est', NiveauLog);
        end;
      end;
      // Sauve l'etat du telescope
      if GerMountSetup.Monture_Allemande or GerMountSetup.Monture_FerACheval
      then
        WriteBoolToReg('TelescopeZenithOuest', LTelescopeZenithOuest);
      GerMountSetupSem.Enter;
      GerMountSetup.TelescopeZenithOuest := LTelescopeZenithOuest;
      GerMountSetupSem.Leave;
      Remet2Pi(L_Alpha); // G_Alpha est alors compris dans [0;T_pi]
      FactVitesse := SpeedIntMCMT.V_Guidage_AD;
      // EcritLog(Format('FactVitesse1:%5.4f', [FactVitesse]));
      // EcritLog(Format('fFactVitesse1:%5.4f', [fFactVitesse]));
      AH_Park := AH(Lieu.Long, L_Alpha, SpeedIntMCMT.GMT);
      If Not IsAxisSlewing_Backlash(C_Alpha) then
      begin
        Logproc(procName, 'No Slewing...', NiveauLog);
        astring := 'r' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) + AnsiChar(0);
        receivestring := sendcommand(astring, 11, 0);
        If (receivestring <> '') then
          if (ord(receivestring[4]) <> 0) or (ord(receivestring[3]) <> 0) or
            (ord(receivestring[2]) <> 0) or (ord(receivestring[1]) <> 0) then
          begin
            PECSection.Enter;
            Try
              Index_PecC := ord(receivestring[5]);
              ExternalMCMT_PEC.PEC_Step := ord(receivestring[7]) + 256 *
                ord(receivestring[6]);
              // EcritLog(Format('PEC_Step:%d', [ExternalMCMT_PEC.PEC_Step]));
              if not SpeedIntMCMT.Inv_Codeur_AD then
                ExternalMCMT_PEC.PEC_Step := SpeedIntMCMT.MPasParTour_DEC -
                  ExternalMCMT_PEC.PEC_Step;
              fCodeurPEC := ExternalMCMT_PEC.PEC_Step;
              // EcritLog(Format('fCodeurPEC:%d', [fCodeurPEC]));
              // EcritLog(Format('fCodeurPEC_Old:%d', [fCodeurPEC_Old]));

              PECSection.Enter;
              Try
                if (fCodeurPEC < fCodeurPEC_Old) then
                  temp := fCodeurPEC + SpeedIntMCMT.MPasParTour_AD -
                    fCodeurPEC_Old
                else
                  temp := fCodeurPEC - fCodeurPEC_Old;
                temp := 3600 * (360 / Reduc_AD) *
                  frac(temp / SpeedIntMCMT.MPasParTour_AD);
                fCodeur_Arcsec := fCodeur_Arcsec + temp;
                fCodeurPEC_Old := fCodeurPEC;
              Finally
                PECSection.Leave;
              End;
              // EcritLog(Format('SpeedIntMCMT.MPasParTour_AD:%d',
              // [SpeedIntMCMT.MPasParTour_AD]));

            Finally
              PECSection.Leave;
            End;
            Readtemp := 2 * (ord(receivestring[9]) + 256 *
              ord(receivestring[8]));
            if not SpeedIntMCMT.Inv_Codeur_AD then
              Readtemp := SpeedIntMCMT.MPasParTour_DEC - Readtemp;
          end;
        if Length(receivestring) >= 11 then
        begin
          CasePanel_info_pec := (ord(receivestring[10]) and 15);
          CasePecState1 := ord(receivestring[10]);
          CasePecState2 := ord(receivestring[11]);
        end;
        temp := AH(Lieu.Long, L_Alpha, SpeedIntMCMT.GMT) * 12 / Pi;
        H__ := Int(temp);
        M__ := Int((abs(temp) - abs(H__)) * 60);
        S__ := 60 * frac((abs(temp) - abs(H__)) * 60);
        if fTrackingDemande <> fTrackingCourant then
        begin
          fTrackingCourant := fTrackingDemande;
          if fTrackingDemande = 0 then
          begin
            if not(MCMT2021) then
              V := 80000000 / FactVitesse
            else
              V := 150000000 / FactVitesse - 1;
            MMSB := HH(round(abs(V)));
            MSB := LH(round(abs(V)));
            LSB := HL(round(abs(V)));
            LLSB := LL(round(abs(V)));
            SIGNE := 0;
            if (V > 0) then
              SIGNE := 1;
            astring := 'R' + AnsiChar(MMSB) + AnsiChar(MSB) + AnsiChar(LSB) +
              AnsiChar(LLSB) + AnsiChar(SIGNE);
            sendcommand(astring, 0, 0);
          end;
        end;

        if ((ExternalMCMT_PEC.Activated) or (fTrackingCourant <> 0)) and
          (IsAxisSlewing_Backlash(C_Alpha) = false) then
        begin
          if now - StampCorrection > 0.000009259 then
          // pas de correction si la derniere moins de 0.8s
          begin
            case fTrackingCourant of
              1:
                FactVitesse := FactVitesse * 0.976331; // Lunaire
              2:
                FactVitesse := FactVitesse * 0.997274; // Solaire
              3:
                FactVitesse := FactVitesse / getKingSpeedCorrection(AH_Park,
                  L_Delta, Lieu.Lat);
            end;
            StampCorrection := now;
            if ExternalMCMT_PEC.Activated then
            begin
              PECSection.Enter;
              Try
                position_PECD := fPeriodeFondamentale *
                  frac(ExternalMCMT_PEC.PEC_Step /
                  SpeedIntMCMT.MPasParTour_DEC);
                // EcritLog(format('%d',[ExternalMCMT_PEC.PEC_Step]));
                // derivation de 15.041*t + A0*cos(2Pi*n0/Fondamentale*(X + Phi0))+
                // A1*cos(2Pi*n1/Fondamentale*(X + Phi1))+
                // A2*cos(2Pi*n2/Fondamentale*(X + Phi2))+
                // A3*cos(2Pi*n3/Fondamentale*(X + Phi3))
                // soit donc:
                // 15.041
                // -A0*2Pi*n0/Fondamentale*sin(2Pi*n0/Fondamentale*(X + Phi0))*15.041
                // -A1*2Pi*n1/Fondamentale*sin(2Pi*n1/Fondamentale*(X + Phi1))*15.041
                // -A2*2Pi*n2/Fondamentale*sin(2Pi*n2/Fondamentale*(X + Phi2))*15.041
                // -A3*2Pi*n3/Fondamentale*sin(2Pi*n3/Fondamentale*(X + Phi3))*15.041
                // si DP=2Pi/Fondamentale
                // soit donc:
                // *15.041
                // -15.041*DP*(A0*n0*sin(DP*n0(X + Phi0)+
                // 15.041*A1*n1*sin(DP*n1(X + Phi1)+
                // 15.041*A2*n2*sin(DP*n2(X + Phi2)+
                // 15.041*A3*n3*sin(DP*n3(X + Phi2))
                tempPEC := 0;
                DP := T_2pi / fPeriodeFondamentale;
                For i := 0 to MaxPECHarmos do
                begin
                  if ExternalMCMT_PEC.Amplitude[i] = 0 then
                    continue;
                  // U:=DP*(A0*n0*sin(DP*(X + Phi0)+
                  // A1*n1*sin(DP*n1*(X + Phi1)+
                  // A2*n2*sin(DP*n2*(X + Phi2)+
                  // A3*n3*sin(DP*n3*(X + Phi3))   c'est une portion de la vitesse de base 15.041

                  U := DP * ExternalMCMT_PEC.Amplitude[i] *
                    ExternalMCMT_PEC.Ordre[i] *
                    sin(DP * ExternalMCMT_PEC.Ordre[i] *
                    (position_PECD + ExternalMCMT_PEC.Phase[i]));
                  Vit[i] := U;
                  tempPEC := tempPEC + U;
                end;
              Finally
                PECSection.Leave;
              End;
              // EcritLog(format('%2.6f , %2.6f , %2.6f , %2.6f',[Vit[0],Vit[1],Vit[2],Vit[3]]));
              // Sinus derivative is negative !
              // 1 is derivatif of X
              tempPEC := 1 - tempPEC;
              FactVitesse := FactVitesse * tempPEC;
              // EcritLog(Format('FactVitesse3:%5.4f', [FactVitesse]));
              // EcritLog(Format('fFactVitesse3:%5.4f', [fFactVitesse]));
              // EcritLog(format('Vitesse resultante:%2.6f',[SpeedIntMCMT.V_Guidage_AD/FactVitesse*15.04]));

            end;

            fFactVitesse := SpeedIntMCMT.V_Guidage_AD / FactVitesse;
            // EcritLog(Format('FactVitesse4:%5.4f', [FactVitesse]));
            // EcritLog(Format('fFactVitesse4:%5.4f', [fFactVitesse]));
            // EcritLog(Format('SpeedIntMCMT.V_Guidage_AD:%',
            // [SpeedIntMCMT.V_Guidage_AD]));
            if not(MCMT2021) then
              FactVitesse := 80000000 / FactVitesse
            else
              FactVitesse := 150000000 / FactVitesse - 1;
            MMSB := HH(round(abs(FactVitesse)));
            MSB := LH(round(abs(FactVitesse)));
            LSB := HL(round(abs(FactVitesse)));
            LLSB := LL(round(abs(FactVitesse)));
            SIGNE := 0;
            if (FactVitesse > 0) then
              SIGNE := 1;
            astring := 'R' + AnsiChar(MMSB) + AnsiChar(MSB) + AnsiChar(LSB) +
              AnsiChar(LLSB) + AnsiChar(SIGNE);
            sendcommand(astring, 0, 0);
          end; // KING_Activated ExternalMCMT_PEC.Activated
        end
        else
          fFactVitesse := 1;
      end; // RA moves
      SectionSTSTel.Enter;
      STSTel.Delta := L_Delta;
      STSTel.Alpha := L_Alpha;
      STSTel.AlphaRaw := L_AlphaRaw;
      STSTel.DeltaRaw := L_DeltaRaw;
      STSTel.AlphaPointage := L_Alpha;
      STSTel.DeltaPointage := L_Delta;
      STSTel.AlphaRawPrevious := L_AlphaRaw; // Previous data
      STSTel.DeltaRawPrevious := L_DeltaRaw;
      SectionSTSTel.Leave;
      Result := True; // Ok fine
    Finally
    End;
  Except
    On E: Exception do
    begin
      Raise Exception.Create('Erreur ' + Version +
        ', lecture périodique des codeurs -> ' + E.Message);
    end;
  End;
end;

/// //////////////////////////////////////////////////////////////////////
/// ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// If AbleTo_WidthStand_SpeedChanges is false, leave it as it is.
// Otherwise allows the telescope to come back to sideral speed
// If PEC correction is activated, here you should use this function to desactivate it
// as so as the moon and solar speeds.

/// ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// If AbleTo_WidthStand_SpeedChanges is false, leave it as it is.
// Otherwise allows the telescope to come back to sideral speed
// If PEC correction is activated, here you should use this function to desactivate it
// as so as the moon and solar speeds.

function TMount.ReturnToSideralSpeed: boolean;
var
  astring: ShortString;
Const
  procName = 'ReturnToSideralSpeed';
begin
  Try
    while (IsAxisSlewing_Backlash(C_Alpha)) do
      WaitMainthread(procName);
    astring := 'N' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) + AnsiChar(0);
    // Commande No Park
    sendcommand(astring, 0, 0);
    while (IsAxisSlewing_Backlash(C_Alpha)) do
      WaitMainthread(procName);
    astring := 'S' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) + AnsiChar(0);
    // Vitesse Siderale en AD
    sendcommand(astring, 0, 0);
    while (IsAxisSlewing_Backlash(C_Delta)) do
      WaitMainthread(procName);
    astring := 'S' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) + AnsiChar(0);
    sendcommand(astring, 0, 1);
    SpeedIntMCMT.V_Guidage_AD := SpeedIntMCMT.V_Guidage_AD_SID;
  Finally
  End;
  Result := True;
end;

procedure TMount.Set_Connected(Value: boolean);
begin
  FLock.Enter;
  try
    if Value then
    begin
      if FClients = 0 then
      begin
        try
          DoConnect;
          fConnected := True;
        except
          CloseCom; // ne laisse rien d'ouvert
          fConnected := false;
          raise;
        end;
      end;
      Inc(FClients);
    end
    else
    begin
      if FClients = 0 then
        Exit;
      dec(FClients);
      if FClients = 0 then
        DoDisconnect;
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TMount.Set_DeclinationRate(Value: Double);
Var
  V_rad_par_s: Double;
  astring: ShortString;
Const
  procName = 'Set_DeclinationRate';
  NiveauLog = 0;
begin
  fDeclinationRate := Value;
  LogEnterProc(procName + FloatToStr(Value), NiveauLog);
  if fDeclinationRate = 0 then
  begin
    astring := 'R' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) + AnsiChar(0);
    // Commande vitesse = 0 en DEC;
    sendcommand(astring, 0, 1);
  end
  else
  begin
    V_rad_par_s := DegToRad(Value / 3600);
    SetFreeSpeed(V_rad_par_s, C_Delta);
  end;
  LogEndProc(procName, NiveauLog);
end;

function TMount.SetFreeSpeed(Speed_rad: Double; device: integer): boolean;
var
  astring: ShortString;
  SIGNE, MMSB, MSB, LSB, LLSB: byte;
  Resolution: integer;
  Speed_trs, aval: Double;
Const
  procName = 'SetFreeSpeed';

begin
  if device = C_Alpha then
  begin
    Resolution := SpeedIntMCMT.Resol_AD;
  end
  else
  begin
    Resolution := SpeedIntMCMT.Resol_DEC;
  end;
  Try
    if Speed_rad <> 0 then
    begin
      Speed_trs := Speed_rad / T_2pi * Resolution;
      if not(MCMT2021) then
        aval := 80000000 / Speed_trs
      else
        aval := 150000000 / Speed_trs - 1;
      MMSB := HH(round(abs(aval)));
      MSB := LH(round(abs(aval)));
      LSB := HL(round(abs(aval)));
      LLSB := LL(round(abs(aval)));
      SIGNE := 0;
      if (aval > 0) then
        SIGNE := 1;
      astring := 'R' + AnsiChar(MMSB) + AnsiChar(MSB) + AnsiChar(LSB) +
        AnsiChar(LLSB) + AnsiChar(SIGNE);
      while (IsAxisSlewing_Backlash(device)) do
        WaitMainthread(procName);
      sendcommand(astring, 0, device);
    end;
  Finally
  End;
  Result := True;
end;

procedure TMount.SetPark;
Const
  procName = 'SetPark_Core';
  NiveauLog = 0;
var
  Alpha: Double;
begin
  LogEnterProc(procName, NiveauLog);
  if fConnected then
  begin
    Alpha := RightAscension;
    fParkAH := SiderealTime - Alpha;
    fParkDelta := Declination;
  end;
  LogEndProc(procName, NiveauLog);
  WriteToTrace('SetPark');
end;

procedure TMount.Set_RightAscensionRate(Value: Double);
Var
  V_s_par_sids, V_s_par_s, V_rad_par_s: Double;
Const
  procName = 'Set_RightAscensionRate';
  NiveauLog = 0;
begin
  LogEnterProc(procName + FloatToStr(Value), NiveauLog);
  fRightAscensionRate := Value;
  V_s_par_sids := 15 - Value * 15;
  V_s_par_s := V_s_par_sids / 0.9972695677;
  V_rad_par_s := DegToRad(V_s_par_s / 3600);
  SetFreeSpeed(V_rad_par_s, C_Alpha);
  LogEndProc(procName, NiveauLog);
end;

procedure TMount.Set_Tracking(Value: boolean);
Const
  procName = 'Set_Tracking';
  NiveauLog = 0;
var
  astring: ShortString;
begin
  LogEnterProc(procName, NiveauLog);
  FLock.Enter;
  try
    if Value = FTracking then
      Exit;
    if Value then
    begin
      astring := 'N' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) + AnsiChar(0);
      // Commande No Park
      sendcommand(astring, 0, 0);
    end
    else
    begin
      astring := 'P' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) + AnsiChar(0);
      // Commande Park pour AD
      sendcommand(astring, 0, 0);
      astring := 'R' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) + AnsiChar(0);
      // Commande vitesse = 0 en DEC;
      sendcommand(astring, 0, 1);
    end;
    FTracking := Value;
  finally
    FLock.Leave;
  end;
  LogEndProc(procName, NiveauLog);
end;

procedure TMount.SetupDialog;
Const
  procName = 'SetupDialog';
  NiveauLog = 0;
var

  SetupTelescope: TSetupTelescope;
  Form_Etat_Telescope: TForm_Etat_Telescope;
  Form_scan_mcmt: TForm_scan_mcmt;
  DeviceIni: TIniFile;
  Reg: TRegistry;

  s: string;
  found: boolean;
  c, i: integer;
  TmpPorts: TStringList;

  T: string;

  Mj_ra, Mn_ra, Mi_ra: byte;
  Mj_dc, Mn_dc, Mi_dc: byte;

  COM_OK: boolean;
  LongSetup, LatSetup, AltSetup: Double;
  AutoFindCOM: boolean;
  ProcessingBox: TProcessingBox;
  Latitude: Double;
  NumCom: byte;
Const
  FileVersionProduct = 3;

  Function ReadlatfromRegistry: Double;
  Var
    Reg: TRegistry;
  Begin
    Result := Pi / 4; // + 45N
    Reg := TRegistry.Create;
    Try
      Reg.RootKey := HKEY_CURRENT_USER;
      If Reg.OpenKey('SOFTWARE\MCMT32\', false) then
      Begin
        If Reg.ValueExists('Latitude') then
          Result := Reg.ReadFloat('Latitude');
        Reg.CloseKey;
      End;
    Finally
      Reg.Free;
    End;
  End;

/// ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

begin
  if FClients > 0 then
  begin
    showmessage
      ('Déconnectez tous les programmes avant de modifier la configuration.');
    Exit;
  end;
  LogEnterProc(procName, NiveauLog);
  WriteToTrace('SetupDialog');
  COM_OK := false;
  AutoFindCOM := True;

  FormatSettings.Decimalseparator := '.';

  Latitude := ReadlatfromRegistry;

  SetupTelescope := TSetupTelescope.Create(Nil, Latitude); // XE3
  Form_Etat_Telescope := TForm_Etat_Telescope.Create(Nil, Latitude);
  // par analogie ???


  // SetupTelescope.TabSheetASCOM_PEC_KING.TabVisible:=true; // Do not show (only for ASCOM)

  SetupTelescope.Caption := SetupTelescope.Caption + ReturnVersionDLL_str
    (FileVersionProduct);

  DeviceIni := TIniFile.Create(return_MCMT_StoreIniFilePath);
  Reg := TRegistry.Create;
  Try
    Reg.RootKey := HKEY_CURRENT_USER;
    if not(Reg.OpenKey('SOFTWARE\MCMT32\', false)) then
      Reg.OpenKey('SOFTWARE\MCMT32\', True);
    NumCom := 1;

    if Reg.ValueExists('MCMT2021') then
      MCMT2021 := Reg.ReadBool('MCMT2021')
    else
    begin
      MCMT2021 := DeviceIni.ReadBool('Parameters', 'MCMT2021', false);
      Reg.WriteBool('MCMT2021', MCMT2021);
    end;

    if Reg.ValueExists('Port') then
    begin
      NumCom := Reg.ReadInteger('Port');
      Try
        AutoFindCOM := Reg.ReadBool('FindAutoPort');
      Except
        AutoFindCOM := True;
      End;
    end
    else
    begin
      NumCom := DeviceIni.ReadInteger('Configuration', 'Port', 1);
      Reg.WriteInteger('Port', NumCom);
    end;

    if Reg.ValueExists('SimulatorEnabled') then
      SimulatorEnabled := Reg.ReadBool('SimulatorEnabled')
    else
      SimulatorEnabled := false;
    Reg.CloseKey;
  Finally
    Reg.Free;
    DeviceIni.Free;
  End;

  TmpPorts := TStringList.Create;
  EnumComPorts(TmpPorts);
  if not(MCMT2021) then
    SetupTelescope.Caption := 'MCMT32 configuration, version : ' +
      ReturnVersionDLL_str(FileVersionProduct)
  else
    SetupTelescope.Caption := 'MCMT2021 configuration, version : ' +
      ReturnVersionDLL_str(FileVersionProduct);

  Try

    if (TmpPorts.Count > 0) then
      for i := 0 to TmpPorts.Count - 1 do
        SetupTelescope.ComboBoxNumCOM.Items.Add(TmpPorts[i]);

    SetupTelescope.ComboBoxNumCOM.Visible := AutoFindCOM;
    SetupTelescope.NbreEditPortSerieForced.Visible := Not AutoFindCOM;
    SetupTelescope.NbreEditPortSerieForced.Text := IntToStr(NumCom);
    // AutoFindCom:=true;
    if AutoFindCOM and (TmpPorts.Count > 0) then
    Begin
      Form_scan_mcmt := TForm_scan_mcmt.Create(Nil, TmpPorts); // XE3
      Form_scan_mcmt._Show_;
      found := Form_scan_mcmt.Found_MCMT;
      NumCom := Form_scan_mcmt.NumCom;
      Form_scan_mcmt.Free;
      if not(found) then
      begin
        MCMT2021 := not(MCMT2021);
        if AutoFindCOM and (TmpPorts.Count > 0) then
        Begin
          Form_scan_mcmt := TForm_scan_mcmt.Create(Nil, TmpPorts); // XE3
          Form_scan_mcmt._Show_;
          found := Form_scan_mcmt.Found_MCMT;
          NumCom := Form_scan_mcmt.NumCom;
          Form_scan_mcmt.Free;
        End
        Else
          found := True;
      end;
    end;

    /// ////////////////

    { if found then
      begin
      if MCMT2021 then showmessage('MCMT2021') else showmessage('MCMT32');

      end
      else showmessage('rien'); }

    If not found then // toujours pas trouvé?
    begin
      If AutoFindCOM then
      Begin

        If (TmpPorts.Count > 0) then
        begin
          s := '';
          // create message String, COM related !
          c := 0;
          while (c < TmpPorts.Count) do
          begin
            T := TmpPorts[c];
            if (s <> '') then
              s := s + ', COM ' + T
            else
              s := 'COM ' + T;
            Inc(c);
          end;

          if User_Has_Stopped_COM_Scans then
            s := 'L''utilisateur a abandonné la rechercher des ports COM sur ' +
              s + ' ! Voulez-vous poursuivre quand même ?'
          else
            s := 'Le programme n''a pas pu détecter ' + Version + ' sur ' + s +
              ' ! Voulez-vous poursuivre quand même ?'

        end
        else
          s := 'Aucun port COM n''a été détecté automatiquement sur ce PC, Voulez-vous poursuivre quand même et le rentrer manuellement ?';

        If MessageDlg(s, mtConfirmation, [mbYes, mbNo], 0) = mrYes then
        begin
          SetupTelescope.ComboBoxNumCOM.ItemIndex := 0;
        end
        else
        begin
          SetupTelescope.Free; // Destroy...
          Exit; // calls finally
        end;

      End;
    end;

    /// /////////////
    SetupTelescope.GroupBox_AD.Caption := 'Axe ALPHA, Firmware inconnu';
    SetupTelescope.GroupBox_DEC.Caption := 'Axe DELTA, Firmware inconnu';
    if GetVersionAxes(NumCom, C_Alpha, Mj_ra, Mn_ra, Mi_ra) //
    then
      SetupTelescope.GroupBox_AD.Caption := 'Axe ALPHA, Firmware V' +
        IntToStr(Mi_ra);
    if GetVersionAxes(NumCom, C_Delta, Mj_dc, Mn_dc, Mi_dc) //
    then
      SetupTelescope.GroupBox_DEC.Caption := 'Axe DELTA, Firmware V' +
        IntToStr(Mi_dc);

    If Not AutoFindCOM then
    begin
      ProcessingBox := TProcessingBox.Create(Nil,
        'Lecture version firmware....'); // XE3
      ProcessingBox.Show;
      ProcessingBox.Refresh;
      if GetVersionAxes(NumCom, 0, Mj_ra, Mn_ra, Mi_ra) then
      begin
        COM_OK := True;
        found := false;
        ProcessingBox.Free;
      end
      else
      begin
        showmessage(Format('Connexion à ' + Version +
          ' impossible sur ce port COM %d !', [NumCom]));
        COM_OK := false;
        found := false;
        ProcessingBox.Free;
      end;
    end;

    if found then
    Begin
      ProcessingBox := TProcessingBox.Create(Nil,
        'Lecture version firmware et init ' + Version + '....'); // XE3
      ProcessingBox.Show;
      ProcessingBox.Refresh;
      If not GetVersionAxes(NumCom, 0, Mj_ra, Mn_ra, Mi_ra) or
        not GetVersionAxes(NumCom, 1, Mj_dc, Mn_dc, Mi_dc) or
        not VersionOk(Mj_ra, Mn_ra, Mi_ra, Mj_dc, Mn_dc, Mi_dc) then
      begin
        ProcessingBox.Free;
        showmessage('AVERTISSEMENT : La version firmware de ' + Version +
          ' n''est pas la bonne pour ce plugin, mettre à jour le firmware de ' +
          Version + ' sous peine d''obtenir un fonctionnement ératique !');
      end
      else
        ProcessingBox.Free;
    end;

  Finally
    TmpPorts.Free;
  end;

  Reg := TRegistry.Create;
  DeviceIni := TIniFile.Create(return_MCMT_StoreIniFilePath);

  Try
    Reg.RootKey := HKEY_CURRENT_USER;
    if not(Reg.OpenKey('SOFTWARE\MCMT32\', false)) then
      Reg.OpenKey('SOFTWARE\MCMT32\', True);

    with DeviceIni do // Regarde dans le .INI
    begin

      If AutoFindCOM then
      Begin
        if not found then
        begin
          SetupTelescope.ComboBoxNumCOM.Enabled := True;
          // On peut le rentrer a la main
          COM_OK := false;
          // Sinon il va tenter de lire les valeurs de MCMT !!
        end
        else
        begin
          SetupTelescope.ComboBoxNumCOM.Text := IntToStr(NumCom);
          SetupTelescope.ComboBoxNumCOM.Enabled := false;
        end;
      End;
      if ((Mi_ra > 14) and (Mi_dc > 14) and MCMT2021) then
      begin
        FreeSpeed := True;
        SetupTelescope.GroupBox_AD.Caption := SetupTelescope.GroupBox_AD.Caption
          + ' Vitesse Libre';
        SetupTelescope.GroupBox_DEC.Caption :=
          SetupTelescope.GroupBox_DEC.Caption + ' Vitesse Libre';
      end
      else
        FreeSpeed := false;
      Reg.WriteBool('FreeSpeed', FreeSpeed);

      If Reg.ValueExists('LastDelta') then
        STSTel.Delta := Reg.ReadFloat('LastDelta')
      else
      begin
        STSTel.Delta := strtofloat(ReadString('Configuration',
          'LastDelta', '0'));
        Reg.WriteFloat('LastDelta', STSTel.Delta);
      end;

      if Reg.ValueExists('LastAlpha') then
        STSTel.Alpha := Reg.ReadFloat('LastAlpha')
      else
      begin
        STSTel.Alpha := strtofloat(ReadString('Configuration',
          'LastAlpha', '0'));
        Reg.WriteFloat('LastAlpha', STSTel.Alpha);
      end;

      if Reg.ValueExists('DIR_AD') then
        SetupTelescope.CheckBox_DIR_AD.Checked := Reg.ReadBool('DIR_AD')
      else
      begin
        SetupTelescope.CheckBox_DIR_AD.Checked :=
          ReadBool('Parameters', 'DIR_AD', false);
        Reg.WriteBool('DIR_AD', SetupTelescope.CheckBox_DIR_AD.Checked);
      end;

      if Reg.ValueExists('DIR_DEC') then
        SetupTelescope.CheckBox_DIR_DEC.Checked := Reg.ReadBool('DIR_DEC')
      else
      begin
        SetupTelescope.CheckBox_DIR_DEC.Checked :=
          ReadBool('Parameters', 'DIR_DEC', false);
        Reg.WriteBool('DIR_DEC', SetupTelescope.CheckBox_DIR_DEC.Checked);
      end;

      { if Reg.ValueExists('PEC_AD') then
        SetupTelescope.CheckBox_PEC.Checked := Reg.ReadBool('PEC_AD')
        else
        begin
        SetupTelescope.CheckBox_PEC.checked := ReadBool('Parameters', 'PEC_AD', False);
        Reg.WriteBool('PEC_AD', SetupTelescope.CheckBox_PEC.Checked);
        end; }
      SetupTelescope.CheckBoxMCMT2021.Checked := MCMT2021;

      If Reg.ValueExists('TimeOutMs_ConnectionsWrite') then
      begin
        SetupTelescope.NumberEditWriteTimeOutms.Text :=
          IntToStr(Reg.ReadInteger('TimeOutMs_ConnectionsWrite'));
      end
      else
        SetupTelescope.NumberEditWriteTimeOutms.Text :=
          IntToStr(TimeOutMs_ConnectionsWrite);

      If Reg.ValueExists('TimeOutMs_ConnectionsRead') then
      begin
        SetupTelescope.NumberEditReadTimeoutMs.Text :=
          IntToStr(Reg.ReadInteger('TimeOutMs_ConnectionsRead'));
      end
      else
        SetupTelescope.NumberEditReadTimeoutMs.Text :=
          IntToStr(TimeOutMs_ConnectionsRead);

      If Reg.ValueExists('PurgeCommMethod') then
        SetupTelescope.CheckBoxPurgCOMM.Checked :=
          Reg.ReadBool('PurgeCommMethod')
      else
        SetupTelescope.CheckBoxPurgCOMM.Checked := false;

      if Reg.ValueExists('LogEnabled') then
      begin
        LogEnabled := Reg.ReadBool('LogEnabled');
      end
      else
        LogEnabled := false;

      if Reg.ValueExists('NiveauLog') then
      begin
        NiveauGlobalLog := Reg.ReadInteger('NiveauLog');
      end
      else
      begin
        NiveauGlobalLog := 0;
        Reg.WriteInteger('NiveauLog', 0);
      end;

      if Reg.ValueExists('SimulatorEnabled') then
      begin
        SimulatorEnabled := Reg.ReadBool('SimulatorEnabled');
      end
      else
        SimulatorEnabled := false;

      if Reg.ValueExists('TraceEnabled') then
      begin
        TraceEnabled := Reg.ReadBool('TraceEnabled');
      end
      else
        TraceEnabled := false;

      SetupTelescope.CheckBoxLogFile.Checked := LogEnabled;
      SetupTelescope.SpinEditNiveauLog.Value := NiveauGlobalLog;
      SetupTelescope.SpinEditNiveauLog.Enabled := LogEnabled;
      SetupTelescope.CheckBoxTrace.Checked := TraceEnabled;
      if Reg.ValueExists('FreeSpeed') then
        FreeSpeed := Reg.ReadBool('FreeSpeed')
      else
        FreeSpeed := false;
      SetupTelescope.CheckBoxSimulator.Checked := SimulatorEnabled;
      SetupTelescope.Edit_V_Guidage_AD.Enabled := True;
      SetupTelescope.Edit_V_Corr_P_AD.Enabled := True;
      SetupTelescope.Edit_V_Corr_M_AD.Enabled := True;
      SetupTelescope.Edit_V_Point_L_AD.Enabled := True;
      SetupTelescope.Edit_V_Guidage_DEC.Enabled := True;
      SetupTelescope.Edit_V_Corr_P_DEC.Enabled := True;
      SetupTelescope.Edit_V_Corr_M_DEC.Enabled := True;
      SetupTelescope.Edit_V_Point_L_DEC.Enabled := True;
      SetupTelescope.Panel_V_Guidage_AD.Font.Color := clBlack;
      SetupTelescope.Pane_V_Corr_P_AD.Font.Color := clBlack;
      SetupTelescope.Panel_V_Corr_M_AD.Font.Color := clBlack;
      SetupTelescope.Pane_V_Point_L_AD.Font.Color := clBlack;
      SetupTelescope.Panel_V_Point_R_AD.Caption := 'Vit. Rapide';
      SetupTelescope.Panel_V_Guidage_DEC.Font.Color := clBlack;
      SetupTelescope.Panel_V_Corr_P_DEC.Font.Color := clBlack;
      SetupTelescope.Panel_V_Corr_M_DEC.Font.Color := clBlack;
      SetupTelescope.Panel_V_Point_L_DEC.Font.Color := clBlack;
      SetupTelescope.Panel_V_Point_R_DEC.Caption := 'Vit. Rapide';

      if Reg.ValueExists('Raq_Can') then
        if Reg.ReadBool('Raq_Can') then
          SetupTelescope.RadioGroup_Raq_Can.ItemIndex := 1
        else
          SetupTelescope.RadioGroup_Raq_Can.ItemIndex := 0
      else
      begin
        if ReadBool('Parameters', 'Raq_Can', false) then
          SetupTelescope.RadioGroup_Raq_Can.ItemIndex := 1
        else
          SetupTelescope.RadioGroup_Raq_Can.ItemIndex := 0;
        Reg.WriteBool('Raq_Can',
          (SetupTelescope.RadioGroup_Raq_Can.ItemIndex = 1));
      end;

      SpeedIntMCMT.Inv_Codeur_AD := SetupTelescope.CheckBox_DIR_AD.Checked;
      SpeedIntMCMT.Inv_Codeur_DEC := SetupTelescope.CheckBox_DIR_DEC.Checked;

      // Paramètres Axe alpha ************************************************
      // *********************************************************************
      InitPossible := false;
      if Reg.ValueExists('Microstep_AD') then
      begin
        SpeedIntMCMT.Microstep_AD := Reg.ReadInteger('Microstep_AD');
        if SpeedIntMCMT.Microstep_AD = 0 then
        begin
          SpeedIntMCMT.Microstep_AD := 128;
          Reg.WriteInteger('Microstep_AD', SpeedIntMCMT.Microstep_AD);
        end;
      end
      else
      begin
        SpeedIntMCMT.Microstep_AD := ReadInteger('Parameters',
          'Microstep_AD', 128);
        Reg.WriteInteger('Microstep_AD', SpeedIntMCMT.Microstep_AD);
      end;
      SetupTelescope.Edit_MPasParPas_AD.Text :=
        IntToStr(SpeedIntMCMT.Microstep_AD);

      if Reg.ValueExists('Step_AD') then
      begin
        SpeedIntMCMT.Step_AD := Reg.ReadInteger('Step_AD');
        if SpeedIntMCMT.Step_AD = 0 then
        begin
          SpeedIntMCMT.Step_AD := 200;
          Reg.WriteInteger('Step_AD', SpeedIntMCMT.Step_AD);
        end;
      end
      else
      begin
        SpeedIntMCMT.Step_AD := ReadInteger('Parameters', 'Step_AD', 200);
        Reg.WriteInteger('Step_AD', SpeedIntMCMT.Step_AD);
      end;
      SetupTelescope.Edit_PasParTour_AD.Text := IntToStr(SpeedIntMCMT.Step_AD);

      SpeedIntMCMT.MPasParTour_AD := SpeedIntMCMT.Microstep_AD *
        SpeedIntMCMT.Step_AD;

      if Reg.ValueExists('ReducAlpha') then
      begin
        SpeedIntMCMT.Reduc_AD := Reg.ReadFloat('ReducAlpha');
        if SpeedIntMCMT.Reduc_AD = 0 then
        begin
          SpeedIntMCMT.Reduc_AD := 360;
          Reg.WriteInteger('Step_AD', SpeedIntMCMT.Step_AD);
        end;
      end
      else
      begin
        SpeedIntMCMT.Reduc_AD := ReadFloat('Parameters', 'ReducAlpha', 360);
        Reg.WriteFloat('ReducAlpha', SpeedIntMCMT.Reduc_AD);
      end;

      SpeedIntMCMT.Resol_AD :=
        trunc(SpeedIntMCMT.Microstep_AD * SpeedIntMCMT.Reduc_AD *
        SpeedIntMCMT.Step_AD);
      SetupTelescope.Edit_Resol_AD.Text := IntToStr(SpeedIntMCMT.Resol_AD);
      InitPossible := True;

      if frac(SpeedIntMCMT.Resol_AD / SpeedIntMCMT.Step_AD /
        SpeedIntMCMT.Microstep_AD) = 0 //
      then
        SetupTelescope.Edit_Reduc_AD.Text :=
          IntToStr(trunc(SpeedIntMCMT.Resol_AD / SpeedIntMCMT.Step_AD /
          SpeedIntMCMT.Microstep_AD))
      else
        SetupTelescope.Edit_Reduc_AD.Text :=
          floattostrf(SpeedIntMCMT.Resol_AD / SpeedIntMCMT.Step_AD /
          SpeedIntMCMT.Microstep_AD, ffFixed, 8, 4);

      if Reg.ValueExists('V_Guidage_AD') then
        SetupTelescope.Edit_V_Guidage_AD.Text :=
          Format('%1.3f', [Reg.ReadFloat('V_Guidage_AD')])
      else
      begin
        SetupTelescope.Edit_V_Guidage_AD.Text :=
          ReadString('Parameters', 'V_Guidage_AD', '1');
        Reg.WriteFloat('V_Guidage_AD',
          strtofloat(SetupTelescope.Edit_V_Guidage_AD.Text));
      end;
      fPeriodeFondamentale := Reg.ReadFloat('V_Guidage_AD');
      if fPeriodeFondamentale <> 0 then
        fPeriodeFondamentale := SpeedIntMCMT.MPasParTour_AD /
          fPeriodeFondamentale * 15.04
      else
        fPeriodeFondamentale := 1;
      SetupTelescope.LabelPeriodeFondamentale.Caption :=
        Format('Période fondamentale: %6.1f "d''arc', [fPeriodeFondamentale]);
      if Reg.ValueExists('V_Corr_P_AD') then
        SetupTelescope.Edit_V_Corr_P_AD.Text :=
          Format('%1.2f', [Reg.ReadFloat('V_Corr_P_AD')])
      else
      begin
        SetupTelescope.Edit_V_Corr_P_AD.Text :=
          ReadString('Parameters', 'V_Corr_P_AD', '1');
        Reg.WriteFloat('V_Corr_P_AD',
          strtofloat(SetupTelescope.Edit_V_Corr_P_AD.Text));
      end;

      if Reg.ValueExists('V_Corr_M_AD') then
        SetupTelescope.Edit_V_Corr_M_AD.Text :=
          Format('%1.2f', [Reg.ReadFloat('V_Corr_M_AD')])
      else
      begin
        SetupTelescope.Edit_V_Corr_M_AD.Text :=
          ReadString('Parameters', 'V_Corr_M_AD', '1');
        Reg.WriteFloat('V_Corr_M_AD',
          strtofloat(SetupTelescope.Edit_V_Corr_M_AD.Text));
      end;

      if Reg.ValueExists('V_Point_L_AD') then
        SetupTelescope.Edit_V_Point_L_AD.Text :=
          Format('%1.2f', [Reg.ReadFloat('V_Point_L_AD')])
      else
      begin
        SetupTelescope.Edit_V_Point_L_AD.Text :=
          ReadString('Parameters', 'V_Point_L_AD', '1');
        Reg.WriteFloat('V_Point_L_AD',
          strtofloat(SetupTelescope.Edit_V_Point_L_AD.Text));
      end;

      if Reg.ValueExists('V_Point_R_AD') then
        SetupTelescope.Edit_V_Point_R_AD.Text :=
          Format('%1.2f', [Reg.ReadFloat('V_Point_R_AD')])
      else
      begin
        SetupTelescope.Edit_V_Point_R_AD.Text :=
          ReadString('Parameters', 'V_Point_R_AD', '1');
        Reg.WriteFloat('V_Point_R_AD',
          strtofloat(SetupTelescope.Edit_V_Point_R_AD.Text));
      end;

      if Reg.ValueExists('Accel_AD') then
      begin
        SetupTelescope.ComboBox_Accel_AD.ItemIndex :=
          Reg.ReadInteger('Accel_AD');
      end
      else
      begin
        SetupTelescope.ComboBox_Accel_AD.ItemIndex :=
          strtoint(ReadString('Parameters', 'Accel_AD', '0'));
        Reg.WriteInteger('Accel_AD',
          SetupTelescope.ComboBox_Accel_AD.ItemIndex);
      end;

      // Paramètres Axe delta ************************************************
      // *********************************************************************
      InitPossible := false;
      if Reg.ValueExists('Microstep_DEC') then
      begin
        SpeedIntMCMT.Microstep_DEC := Reg.ReadInteger('Microstep_DEC');
        if SpeedIntMCMT.Microstep_DEC = 0 then
        begin
          SpeedIntMCMT.Microstep_DEC := 128;
          Reg.WriteInteger('Microstep_DEC', SpeedIntMCMT.Microstep_DEC);
        end;
      end
      else
      begin
        SpeedIntMCMT.Microstep_DEC := ReadInteger('Parameters',
          'Microstep_DEC', 128);
        Reg.WriteInteger('Microstep_DEC', SpeedIntMCMT.Microstep_DEC);
      end;
      SetupTelescope.Edit_MPasParPas_DEC.Text :=
        IntToStr(SpeedIntMCMT.Microstep_DEC);

      if Reg.ValueExists('Step_DEC') then
      begin
        SpeedIntMCMT.Step_DEC := Reg.ReadInteger('Step_DEC');
        if SpeedIntMCMT.Step_DEC = 0 then
        begin
          SpeedIntMCMT.Step_DEC := 200;
          Reg.WriteInteger('Step_DEC', SpeedIntMCMT.Step_DEC);
        end;
      end
      else
      begin
        SpeedIntMCMT.Step_DEC := ReadInteger('Parameters', 'Step_DEC', 200);
        Reg.WriteInteger('Step_DEC', SpeedIntMCMT.Step_DEC);
      end;
      SetupTelescope.Edit_PasParTour_DEC.Text :=
        IntToStr(SpeedIntMCMT.Step_DEC);

      SpeedIntMCMT.MPasParTour_DEC := SpeedIntMCMT.Microstep_DEC *
        SpeedIntMCMT.Step_DEC;

      if Reg.ValueExists('ReducDelta') then
      begin
        SpeedIntMCMT.Reduc_DEC := Reg.ReadFloat('ReducDelta');
        if SpeedIntMCMT.Reduc_DEC = 0 then
        begin
          SpeedIntMCMT.Reduc_DEC := 360;
          Reg.WriteInteger('Step_DEC', SpeedIntMCMT.Step_DEC);
        end;
      end
      else
      begin
        SpeedIntMCMT.Reduc_DEC := ReadFloat('Parameters', 'ReducDelta', 360);
        Reg.WriteFloat('ReducDelta', SpeedIntMCMT.Reduc_DEC);
      end;

      InitPossible := True;

      SpeedIntMCMT.Resol_DEC :=
        trunc(SpeedIntMCMT.Microstep_DEC * SpeedIntMCMT.Reduc_DEC *
        SpeedIntMCMT.Step_DEC);
      SetupTelescope.Edit_Resol_DEC.Text := IntToStr(SpeedIntMCMT.Resol_DEC);

      if frac(SpeedIntMCMT.Resol_DEC / SpeedIntMCMT.Step_DEC /
        SpeedIntMCMT.Microstep_DEC) = 0 //
      then
        SetupTelescope.Edit_Reduc_DEC.Text :=
          IntToStr(trunc(SpeedIntMCMT.Resol_DEC / SpeedIntMCMT.Step_DEC /
          SpeedIntMCMT.Microstep_DEC))
      else
        SetupTelescope.Edit_Reduc_DEC.Text :=
          floattostrf(SpeedIntMCMT.Resol_DEC / SpeedIntMCMT.Step_DEC /
          SpeedIntMCMT.Microstep_DEC, ffFixed, 8, 4);

      if Reg.ValueExists('V_Guidage_DEC') then
        SetupTelescope.Edit_V_Guidage_DEC.Text :=
          Format('%1.2f', [Reg.ReadFloat('V_Guidage_DEC')])
      else
      begin
        SetupTelescope.Edit_V_Guidage_DEC.Text :=
          ReadString('Parameters', 'V_Guidage_DEC', '1');
        Reg.WriteFloat('V_Guidage_DEC',
          strtofloat(SetupTelescope.Edit_V_Guidage_DEC.Text));
      end;

      if Reg.ValueExists('V_Corr_P_DEC') then
        SetupTelescope.Edit_V_Corr_P_DEC.Text :=
          Format('%1.2f', [Reg.ReadFloat('V_Corr_P_DEC')])
      else
      begin
        SetupTelescope.Edit_V_Corr_P_DEC.Text :=
          ReadString('Parameters', 'V_Corr_P_DEC', '1');
        Reg.WriteFloat('V_Corr_P_DEC',
          strtofloat(SetupTelescope.Edit_V_Corr_P_DEC.Text));
      end;

      if Reg.ValueExists('V_Corr_M_DEC') then
        SetupTelescope.Edit_V_Corr_M_DEC.Text :=
          Format('%1.2f', [Reg.ReadFloat('V_Corr_M_DEC')])
      else
      begin
        SetupTelescope.Edit_V_Corr_M_DEC.Text :=
          ReadString('Parameters', 'V_Corr_M_DEC', '1');
        Reg.WriteFloat('V_Corr_M_DEC',
          strtofloat(SetupTelescope.Edit_V_Corr_M_DEC.Text));
      end;

      if Reg.ValueExists('V_Point_L_DEC') then
        SetupTelescope.Edit_V_Point_L_DEC.Text :=
          Format('%1.2f', [Reg.ReadFloat('V_Point_L_DEC')])
      else
      begin
        SetupTelescope.Edit_V_Point_L_DEC.Text :=
          ReadString('Parameters', 'V_Point_L_DEC', '1');
        Reg.WriteFloat('V_Point_L_DEC',
          strtofloat(SetupTelescope.Edit_V_Point_L_DEC.Text));
      end;

      if Reg.ValueExists('V_Point_R_DEC') then
        SetupTelescope.Edit_V_Point_R_DEC.Text :=
          Format('%1.2f', [Reg.ReadFloat('V_Point_R_DEC')])
      else
      begin
        SetupTelescope.Edit_V_Point_R_DEC.Text :=
          ReadString('Parameters', 'V_Point_R_DEC', '1');
        Reg.WriteFloat('V_Point_R_DEC',
          strtofloat(SetupTelescope.Edit_V_Point_R_DEC.Text));
      end;

      if Reg.ValueExists('Accel_DEC') then
        SetupTelescope.ComboBox_Accel_DEC.ItemIndex :=
          Reg.ReadInteger('Accel_DEC')
      else
      begin
        SetupTelescope.ComboBox_Accel_DEC.ItemIndex :=
          strtoint(ReadString('Parameters', 'Accel_DEC', '0'));
        Reg.WriteInteger('Accel_DEC',
          SetupTelescope.ComboBox_Accel_DEC.ItemIndex);
      end;

      if Reg.ValueExists('Backlash_Activated') then
        BackLash.Activated := Reg.ReadBool('Backlash_Activated')
      else
      begin
        BackLash.Activated := ReadBool('Parameters',
          'Backlash_Activated', false);
        Reg.WriteBool('Backlash_Activated', BackLash.Activated);
      end;
      SetupTelescope.CheckBoxActivateBacklash.Checked := BackLash.Activated;
      SetupTelescope.GroupBox_Parametres_Correction_Jeux.Visible :=
        BackLash.Activated;

      if Reg.ValueExists('Backlash') then
        SetupTelescope.NbreEditBacklash.Text :=
          FloatToStr(Reg.ReadFloat('Backlash'))
      else
      begin
        SetupTelescope.NbreEditBacklash.Text :=
          ReadString('Parameters', 'Backlash', '20');
        Reg.WriteFloat('Backlash',
          strtofloat(SetupTelescope.NbreEditBacklash.Text));
      end;

      if Reg.ValueExists('Backlash_Delta_Mode') then
        SetupTelescope.RadioGroup_Mode_Correction_Delta.ItemIndex :=
          Reg.ReadInteger('Backlash_Delta_Mode')
      else
      begin
        SetupTelescope.RadioGroup_Mode_Correction_Delta.ItemIndex :=
          ReadInteger('Parameters', 'Backlash_Delta_Mode', 0);
        Reg.WriteInteger('Backlash_Delta_Mode',
          SetupTelescope.RadioGroup_Mode_Correction_Delta.ItemIndex);
      end;

      if Reg.ValueExists('Backlash_Pause') then
        SetupTelescope.ComboBoxPauseBacklash.ItemIndex :=
          Reg.ReadInteger('Backlash_Pause') div 1000
      else
      begin
        SetupTelescope.ComboBoxPauseBacklash.ItemIndex :=
          ReadInteger('Parameters', 'Backlash_Pause', 0);
        Reg.WriteInteger('Backlash_Pause',
          SetupTelescope.ComboBoxPauseBacklash.ItemIndex * 1000);
      end;

      // Détermination du type de monture ************************************
      // *********************************************************************

      if Reg.ValueExists('Monture_Allemande') //
      then
        GerMountSetup.Monture_Allemande := Reg.ReadBool('Monture_Allemande')
      else
      begin
        GerMountSetup.Monture_Allemande :=
          ReadBool('Pointage', 'Monture_Allemande', false);
        Reg.WriteBool('Monture_Allemande', GerMountSetup.Monture_Allemande);
      end;

      if Reg.ValueExists('Monture_FerACheval') //
      then
        GerMountSetup.Monture_FerACheval := Reg.ReadBool('Monture_FerACheval')
      else
      begin
        GerMountSetup.Monture_FerACheval :=
          ReadBool('Pointage', 'Monture_FerACheval', false);
        Reg.WriteBool('Monture_FerACheval', GerMountSetup.Monture_FerACheval);
      end;

      (* Maintenant on sait s'il s'agit d'une monture allemande, d'une monture
        fer à cheval ou d'une monture à fourche *)

      if GerMountSetup.Monture_Allemande or GerMountSetup.Monture_FerACheval

      then // Montures allemandes et montures fer à cheval ********************
      begin
        if Reg.ValueExists('TelescopeZenithOuest') //
        then
          GerMountSetup.TelescopeZenithOuest :=
            Reg.ReadBool('TelescopeZenithOuest')
        else
          GerMountSetup.TelescopeZenithOuest := false;

        // Ce Panel est commun aux types de montures Allemande et Fer à cheval
        if GerMountSetup.TelescopeZenithOuest //
        then
          Form_Etat_Telescope.RadiogroupEtatTelescope.ItemIndex := 1
        else
          Form_Etat_Telescope.RadiogroupEtatTelescope.ItemIndex := 0;

        if Reg.ValueExists('Retournement_Autorise') //
        then
          GerMountSetup.Retournement_Autorise :=
            Reg.ReadBool('Retournement_Autorise')
        else
        begin
          GerMountSetup.Retournement_Autorise :=
            ReadBool('Pointage', 'Retournement_Autorise', false);
          Reg.WriteBool('Retournement_Autorise',
            GerMountSetup.Retournement_Autorise)
        end;

        if GerMountSetup.Monture_Allemande //

        then // Montures allemandes seulement**********************************
        begin
          Form_Etat_Telescope.Image_Retourne_FerACheval.Visible := false;
          Form_Etat_Telescope.Image_NonRetourne_FerACheval.Visible := false;
          Form_Etat_Telescope.Image_Pied_FerACheval.Visible := false;
          Form_Etat_Telescope.Image_Pied_HemisphereSud_FerACheval.
            Visible := false;
          Form_Etat_Telescope.Label_Tube_Sous_Le_Pole_FerACheval.
            Visible := false;
          Form_Etat_Telescope.Label_Pointage_Normal_FerACheval.Visible := false;

          if GerMountSetup.TelescopeZenithOuest //
          then
          begin
            SetupTelescope.RadioGroup_Etat_Telescope_Allemande.ItemIndex := 1;
            SetupTelescope.Image_Telescope_Retourne_Allemande.Visible := false;
            SetupTelescope.Image_Telescope_NonRetourne_Allemande.
              Visible := True;
            Form_Etat_Telescope.Image_Retourne_Allemande.Visible := false;
            Form_Etat_Telescope.Image_NonRetourne_Allemande.Visible := True;
            Form_Etat_Telescope.Label_Tube_Est_Allemande.Visible := false;
            Form_Etat_Telescope.Label_Tube_Ouest_Allemande.Visible := True;

          end
          else
          begin
            SetupTelescope.RadioGroup_Etat_Telescope_Allemande.ItemIndex := 0;
            SetupTelescope.Image_Telescope_Retourne_Allemande.Visible := True;
            SetupTelescope.Image_Telescope_NonRetourne_Allemande.
              Visible := false;
            Form_Etat_Telescope.Image_Retourne_Allemande.Visible := True;
            Form_Etat_Telescope.Image_NonRetourne_Allemande.Visible := false;
            Form_Etat_Telescope.Label_Tube_Est_Allemande.Visible := True;
            Form_Etat_Telescope.Label_Tube_Ouest_Allemande.Visible := false;
          end;

          try
            SetupTelescope.SpinEdit_Delai_Decision_Allemande.Value :=
              Reg.ReadInteger('Delai_Decision');
          except
            SetupTelescope.SpinEdit_Delai_Decision_Allemande.Value :=
              ReadInteger('Parameters', 'Delai_Decision', 25);
            Reg.WriteInteger('Delai_Decision',
              SetupTelescope.SpinEdit_Delai_Decision_Allemande.Value);
          end;

          SetupTelescope.RadioGroup_Monture.ItemIndex := 1;
          SetupTelescope.GroupBox_Pointage_Allemande.Visible := True;
          SetupTelescope.GroupBox_Pointage_FerACheval.Visible := false;
          SetupTelescope.GroupBox_Pointage_Fourche.Visible := false;
          SetupTelescope.GroupBox_aide_Allemande_Pointage.Visible := True;
          SetupTelescope.GroupBox_aide_Allemande_Parametres.Visible := True;
          SetupTelescope.GroupBox_aide_FerACheval_Pointage.Visible := false;
          SetupTelescope.GroupBox_aide_FerACheval_Parametres.Visible := false;
          SetupTelescope.GroupBox_aide_Fourche_Parametres.Visible := false;
          SetupTelescope.GroupBox_aide_Fourche_Pointage.Visible := false;
          Form_Etat_Telescope.Image_Pied_FerACheval.Visible := false;
          Form_Etat_Telescope.Image_Pied_HemisphereSud_FerACheval.
            Visible := false;

          If (Latitude > 0) //
          then
          begin
            SetupTelescope.Image_Pied_Allemande.Visible := True;
            SetupTelescope.Image_Pied_HemisphereSud_Allemande.Visible := false;
            Form_Etat_Telescope.Image_Pied_Allemande.Visible := True;
            Form_Etat_Telescope.Image_Pied_HemisphereSud_Allemande.
              Visible := false;
          end
          else
          begin
            SetupTelescope.Image_Pied_HemisphereSud_Allemande.Visible := True;
            SetupTelescope.Image_Pied_Allemande.Visible := false;
            Form_Etat_Telescope.Image_Pied_HemisphereSud_Allemande.
              Visible := True;
            Form_Etat_Telescope.Image_Pied_Allemande.Visible := false;
          end;

          // Si les retournements sur ordre sont autorisés
          // alors il faut afficher les messages
          SetupTelescope.CheckBox_Retournement_Allemande.Checked :=
            GerMountSetup.Retournement_Autorise;
          SetupTelescope.Label_Consigne_Retournement_Allemande.Visible :=
            GerMountSetup.Retournement_Autorise;
          if Reg.ValueExists('Angle_horaire_critique_Ouest') //
          then
            SetupTelescope.SpinEdit_Angle_horaire_critique_Ouest_Allemande.Value
              := round(Reg.ReadFloat('Angle_horaire_critique_Ouest') / Pi
              * 12 * 60)
          else
          begin
            SetupTelescope.SpinEdit_Angle_horaire_critique_Ouest_Allemande.Value
              := round(ReadFloat('Pointage', 'Angle_horaire_critique_Ouest',
              Pi / 12));
            Reg.WriteFloat('Angle_horaire_critique_Ouest',
              SetupTelescope.SpinEdit_Angle_horaire_critique_Ouest_Allemande.
              Value * Pi / 12 / 60);
          end;

          if Reg.ValueExists('Angle_horaire_critique_Est') //
          then
            SetupTelescope.SpinEdit_Angle_horaire_critique_Est_Allemande.Value
              := round(Reg.ReadFloat('Angle_horaire_critique_Est') / Pi
              * 12 * 60)
          else
          begin
            SetupTelescope.SpinEdit_Angle_horaire_critique_Est_Allemande.Value
              := round(ReadFloat('Pointage', 'Angle_horaire_critique_Est',
              Pi / 12));
            Reg.WriteFloat('Angle_horaire_critique_Est',
              SetupTelescope.SpinEdit_Angle_horaire_critique_Est_Allemande.Value
              * Pi / 12 / 60);
          end;

          if Reg.ValueExists('Declinaison_critique_Est') //
          then
            SetupTelescope.SpinEdit_Declinaison_critique_Est_Allemande.Value :=
              round(Reg.ReadFloat('Declinaison_critique_Est') / Pi * 180)
          else
          begin
            SetupTelescope.SpinEdit_Declinaison_critique_Est_Allemande.Value :=
              round(ReadFloat('Pointage', 'Declinaison_critique_Est', 0));
            Reg.WriteFloat('Declinaison_critique_Est',
              SetupTelescope.SpinEdit_Declinaison_critique_Est_Allemande.Value *
              Pi / 180);
          end;

          if Reg.ValueExists('Declinaison_critique_Ouest') //
          then
            SetupTelescope.SpinEdit_Declinaison_critique_Ouest_Allemande.Value
              := round(Reg.ReadFloat('Declinaison_critique_Ouest') / Pi * 180)
          else
          begin
            SetupTelescope.SpinEdit_Declinaison_critique_Ouest_Allemande.Value
              := round(ReadFloat('Pointage', 'Declinaison_critique_Ouest', 0));
            Reg.WriteFloat('Declinaison_critique_Ouest',
              SetupTelescope.SpinEdit_Declinaison_critique_Ouest_Allemande.Value
              * Pi / 180);
          end;

          if Reg.ValueExists('Angle_Horaire_Retournement') //
          then
            SetupTelescope.SpinEdit_Angle_Horaire_Retournement_Allemande.Value
              := round(Reg.ReadFloat('Angle_Horaire_Retournement') / Pi
              * 12 * 60)
          else
          begin
            SetupTelescope.SpinEdit_Angle_Horaire_Retournement_Allemande.Value
              := round(ReadFloat('Pointage', 'Angle_Horaire_Retournement',
              Pi / 12));
            Reg.WriteFloat('Angle_Horaire_Retournement',
              SetupTelescope.SpinEdit_Angle_Horaire_Retournement_Allemande.Value
              * Pi / 12 / 60);
          end;

          if Reg.ValueExists('Optimiser_Allemande') //
          then
            SetupTelescope.CheckBox_Optimiser_Poursuite_Allemande.Checked :=
              Reg.ReadBool('Optimiser_Allemande')
          else
          Begin
            SetupTelescope.CheckBox_Optimiser_Poursuite_Allemande.Checked :=
              ReadBool('Pointage', 'Optimiser_Allemande', True);
            Reg.WriteBool('Optimiser_Allemande',
              SetupTelescope.CheckBox_Optimiser_Poursuite_Allemande.Checked);
          end;

          SetupTelescope.Modification_angle_horaire_critique_Est_Allemande(nil);
          // pour faire la mise à jour du calcul de temps de poursuite horaire

          if Reg.ValueExists('Rayon_minimal') //
          then
            SetupTelescope.SpinEdit_Rayon_minimal_Allemande.Value :=
              round(Reg.ReadFloat('Rayon_minimal') / Pi * 180)
          else
          begin
            SetupTelescope.SpinEdit_Rayon_minimal_Allemande.Value :=
              round(ReadFloat('Pointage', 'Rayon_minimal', 0));
            Reg.WriteFloat('Rayon_minimal',
              SetupTelescope.SpinEdit_Rayon_minimal_Allemande.Value * Pi / 180);
          end;
        end // end allemande seulement

        else // Montures Fer à cheval seulement *******************************
        begin
          Form_Etat_Telescope.Image_Retourne_Allemande.Visible := false;
          Form_Etat_Telescope.Image_NonRetourne_Allemande.Visible := false;
          Form_Etat_Telescope.Image_Pied_Allemande.Visible := false;
          Form_Etat_Telescope.Image_Pied_HemisphereSud_Allemande.
            Visible := false;
          Form_Etat_Telescope.Label_Tube_Est_Allemande.Visible := false;
          Form_Etat_Telescope.Label_Tube_Ouest_Allemande.Visible := false;

          if GerMountSetup.TelescopeZenithOuest //
          then
          begin
            SetupTelescope.RadioGroup_Etat_Telescope_FerACheval.ItemIndex := 1;
            SetupTelescope.Image_Telescope_Retourne_FerACheval.Visible := false;
            SetupTelescope.Image_Telescope_NonRetourne_FerACheval.
              Visible := True;
            Form_Etat_Telescope.Image_Retourne_FerACheval.Visible := false;
            Form_Etat_Telescope.Image_NonRetourne_FerACheval.Visible := True;
            Form_Etat_Telescope.Label_Tube_Sous_Le_Pole_FerACheval.
              Visible := false;
            Form_Etat_Telescope.Label_Pointage_Normal_FerACheval.
              Visible := True;
          end
          else
          begin
            SetupTelescope.RadioGroup_Etat_Telescope_FerACheval.ItemIndex := 0;
            SetupTelescope.Image_Telescope_Retourne_FerACheval.Visible := True;
            SetupTelescope.Image_Telescope_NonRetourne_FerACheval.
              Visible := false;
            Form_Etat_Telescope.Image_Retourne_FerACheval.Visible := True;
            Form_Etat_Telescope.Image_NonRetourne_FerACheval.Visible := false;
            Form_Etat_Telescope.Label_Tube_Sous_Le_Pole_FerACheval.
              Visible := True;
            Form_Etat_Telescope.Label_Pointage_Normal_FerACheval.
              Visible := false;
          end;

          try
            SetupTelescope.SpinEdit_Delai_Decision_FerACheval.Value :=
              Reg.ReadInteger('Delai_Decision')
          except
            SetupTelescope.SpinEdit_Delai_Decision_FerACheval.Value :=
              ReadInteger('Parameters', 'Delai_Decision', 25);
            Reg.WriteInteger('Delai_Decision',
              SetupTelescope.SpinEdit_Delai_Decision_FerACheval.Value);
          end;

          // Si les retournements sur ordre sont autorisés
          // alors il faut afficher les messages
          SetupTelescope.CheckBox_Retournement_FerACheval.Checked :=
            GerMountSetup.Retournement_Autorise;
          SetupTelescope.Label_Consigne_Retournement_FerACheval.Visible :=
            GerMountSetup.Retournement_Autorise;

          SetupTelescope.RadioGroup_Monture.ItemIndex := 2;
          SetupTelescope.GroupBox_Pointage_Allemande.Visible := false;
          SetupTelescope.GroupBox_Pointage_FerACheval.Visible := True;
          SetupTelescope.GroupBox_Pointage_Fourche.Visible := false;
          SetupTelescope.GroupBox_aide_Allemande_Pointage.Visible := false;
          SetupTelescope.GroupBox_aide_Allemande_Parametres.Visible := false;
          SetupTelescope.GroupBox_aide_FerACheval_Pointage.Visible := True;
          SetupTelescope.GroupBox_aide_FerACheval_Parametres.Visible := True;
          SetupTelescope.GroupBox_aide_Fourche_Pointage.Visible := false;
          SetupTelescope.GroupBox_aide_Fourche_Parametres.Visible := false;
          Form_Etat_Telescope.Image_Pied_Allemande.Visible := false;
          Form_Etat_Telescope.Image_Pied_HemisphereSud_Allemande.
            Visible := false;

          If (Latitude > 0) //
          then
          begin
            SetupTelescope.Image_Pied_FerACheval.Visible := True;
            SetupTelescope.Image_Pied_HemisphereSud_FerACheval.Visible := false;
            Form_Etat_Telescope.Image_Pied_FerACheval.Visible := True;
            Form_Etat_Telescope.Image_Pied_HemisphereSud_FerACheval.
              Visible := false;
          end
          else
          begin
            SetupTelescope.Image_Pied_HemisphereSud_FerACheval.Visible := True;
            SetupTelescope.Image_Pied_FerACheval.Visible := false;
            Form_Etat_Telescope.Image_Pied_HemisphereSud_FerACheval.
              Visible := True;
            Form_Etat_Telescope.Image_Pied_FerACheval.Visible := false;
          end;

          if Reg.ValueExists('Angle_horaire_limite_Ouest_FerACheval') //
          then
            SetupTelescope.SpinEdit_AngleHoraireLimiteOuest_FerACheval.Value :=
              round(Reg.ReadFloat('Angle_horaire_limite_Ouest_FerACheval')
              / Pi * 720)
          else
          begin
            SetupTelescope.SpinEdit_AngleHoraireLimiteOuest_FerACheval.Value :=
              round(ReadFloat('Pointage',
              'Angle_horaire_limite_Ouest_FerACheval', Pi / 2));
            Reg.WriteFloat('Angle_horaire_limite_Ouest_FerACheval',
              SetupTelescope.SpinEdit_AngleHoraireLimiteOuest_FerACheval.Value *
              Pi / 720);
          end;

          if Reg.ValueExists('Angle_horaire_limite_Est_FerACheval') //
          then
            SetupTelescope.SpinEdit_AngleHoraireLimiteEst_FerACheval.Value :=
              round(Reg.ReadFloat('Angle_horaire_limite_Est_FerACheval')
              / Pi * 720)
          else
          begin
            SetupTelescope.SpinEdit_AngleHoraireLimiteEst_FerACheval.Value :=
              round(ReadFloat('Pointage', 'Angle_horaire_limite_Est_FerACheval',
              -Pi / 2));
            Reg.WriteFloat('Angle_horaire_limite_Est_FerACheval',
              SetupTelescope.SpinEdit_AngleHoraireLimiteEst_FerACheval.Value *
              Pi / 720);
          end;

          if Reg.ValueExists('Declinaison_Limite_FerACheval') //
          then
            SetupTelescope.SpinEdit_DeclinaisonLimite_FerACheval.Value :=
              round(Reg.ReadFloat('Declinaison_Limite_FerACheval') / Pi * 180)
          else
          begin
            SetupTelescope.SpinEdit_DeclinaisonLimite_FerACheval.Value :=
              round(ReadFloat('Pointage', 'Declinaison_limite_FerACheval', 0));
            Reg.WriteFloat('Declinaison_limite_FerACheval',
              SetupTelescope.SpinEdit_DeclinaisonLimite_FerACheval.Value *
              Pi / 180);
          end;

          if Reg.ValueExists('Angle_Horaire_Retournement') //
          then
            SetupTelescope.SpinEdit_Anticipation_Retournement_FerACheval.Value
              := round(Reg.ReadFloat('Angle_Horaire_Retournement') / Pi *
              720) - 360
          else
          begin
            SetupTelescope.SpinEdit_Anticipation_Retournement_FerACheval.Value
              := -360 + round(ReadFloat('Pointage',
              'Angle_Horaire_Retournement', 360));
            Reg.WriteFloat('Angle_Horaire_Retournement',
              SetupTelescope.SpinEdit_Anticipation_Retournement_FerACheval.Value
              * Pi / 720 + 360);
          end;

          if Reg.ValueExists('Optimiser_FerACheval') //
          then
            SetupTelescope.CheckBox_Optimiser_Poursuite_FerACheval.Checked :=
              Reg.ReadBool('Optimiser_FerACheval')
          else
          Begin
            SetupTelescope.CheckBox_Optimiser_Poursuite_FerACheval.Checked :=
              ReadBool('Pointage', 'Optimiser_FerACheval', True);
            Reg.WriteBool('Optimiser_FerACheval',
              SetupTelescope.CheckBox_Optimiser_Poursuite_FerACheval.Checked);
          end;

          SetupTelescope.Modification_angle_horaire_limite_Est_FerACheval(nil);
          // pour faire la mise à jour du calcul de temps de poursuite horaire

          if Reg.ValueExists('Rayon_minimal') //
          then
            SetupTelescope.SpinEdit_Rayon_minimal_FerACheval.Value :=
              round(Reg.ReadFloat('Rayon_minimal') / Pi * 180)
          else
          begin
            SetupTelescope.SpinEdit_Rayon_minimal_FerACheval.Value :=
              round(ReadFloat('Pointage', 'Rayon_minimal', 0));
            Reg.WriteFloat('Rayon_minimal',
              SetupTelescope.SpinEdit_Rayon_minimal_FerACheval.Value *
              Pi / 180);
          end;
        end // end fer à cheval seulement
      end // end allemande ou fer à cheval
      else // Monture à fourche seulement *************************************
      begin
        try
          SetupTelescope.SpinEdit_Delai_Decision_Fourche.Value :=
            Reg.ReadInteger('Delai_Decision');
          if abs(SetupTelescope.SpinEdit_Delai_Decision_Fourche.Value) = 90 //
          then
            SetupTelescope.GroupBox_Delai_Decision_Fourche.Visible := false
          else
            SetupTelescope.GroupBox_Delai_Decision_Fourche.Visible := True
        except
          SetupTelescope.SpinEdit_Delai_Decision_Fourche.Value :=
            ReadInteger('Parameters', 'Delai_Decision', 25);
          Reg.WriteInteger('Delai_Decision',
            SetupTelescope.SpinEdit_Delai_Decision_Fourche.Value);
        end;

        SetupTelescope.RadioGroup_Monture.ItemIndex := 0;
        SetupTelescope.GroupBox_Pointage_Allemande.Visible := false;
        SetupTelescope.GroupBox_Pointage_FerACheval.Visible := false;
        SetupTelescope.GroupBox_Pointage_Fourche.Visible := True;
        SetupTelescope.GroupBox_aide_Allemande_Pointage.Visible := false;
        SetupTelescope.GroupBox_aide_Allemande_Parametres.Visible := false;
        SetupTelescope.GroupBox_aide_FerACheval_Pointage.Visible := false;
        SetupTelescope.GroupBox_aide_FerACheval_Parametres.Visible := false;
        SetupTelescope.GroupBox_aide_Fourche_Parametres.Visible := True;
        SetupTelescope.GroupBox_aide_Fourche_Pointage.Visible := True;

        If (Latitude > 0) //
        then
        begin
          SetupTelescope.SpinEdit_Declinaison_Polaire_Limite_Fourche.
            MaxValue := 90;
          SetupTelescope.SpinEdit_Declinaison_Polaire_Limite_Fourche.
            MinValue := 0
        end
        else
        begin
          SetupTelescope.SpinEdit_Declinaison_Polaire_Limite_Fourche.
            MaxValue := 0;
          SetupTelescope.SpinEdit_Declinaison_Polaire_Limite_Fourche.
            MinValue := -90
        end;

        if Reg.ValueExists('Declinaison_Polaire_Limite') //
        then
          SetupTelescope.SpinEdit_Declinaison_Polaire_Limite_Fourche.Value :=
            round(Reg.ReadFloat('Declinaison_Polaire_Limite') / Pi * 180)
        else
        begin
          SetupTelescope.SpinEdit_Declinaison_Polaire_Limite_Fourche.Value :=
            round(ReadFloat('Pointage', 'Declinaison_Polaire_Limite', 90));
          Reg.WriteFloat('Declinaison_Polaire_Limite',
            SetupTelescope.SpinEdit_Declinaison_Polaire_Limite_Fourche.Value *
            Pi / 180);
        end;

        if abs(SetupTelescope.SpinEdit_Declinaison_Polaire_Limite_Fourche.
          Value) = 90 //
        then
          SetupTelescope.GroupBox_Delai_Decision_Fourche.Visible := false
        else
          SetupTelescope.GroupBox_Delai_Decision_Fourche.Visible := True;

        if Reg.ValueExists('Passage_Interdit') //
        then
          GerMountSetup.Passage_Interdit := Reg.ReadBool('Passage_Interdit')
        else
        begin
          GerMountSetup.Passage_Interdit :=
            ReadBool('Pointage', 'Passage_Interdit', false);
          Reg.WriteBool('Passage_Interdit', GerMountSetup.Passage_Interdit);
        end;

        if GerMountSetup.Passage_Interdit //
        then
        begin
          SetupTelescope.RadioGroup_Algorithme_Pointage_Fourche.ItemIndex := 1;
          SetupTelescope.GroupBox_Pointage_Rapide_Fourche.Visible := false;
          SetupTelescope.GroupBox_Pointage_Prudent_Fourche.Visible := True;
        end
        else
        begin
          SetupTelescope.RadioGroup_Algorithme_Pointage_Fourche.ItemIndex := 0;
          SetupTelescope.GroupBox_Pointage_Rapide_Fourche.Visible := True;
          SetupTelescope.GroupBox_Pointage_Prudent_Fourche.Visible := false;
        end;

      end; // end fourche seulement    // Longitude
      if Reg.ValueExists('Longitude') then
        LongSetup := Reg.ReadFloat('Longitude')
      else
      begin
        LongSetup := 0;
        Reg.WriteFloat('Longitude', LongSetup);
      end;
      if LongSetup < 0 then
      begin
        SetupTelescope.CheckBoxEast.Checked := True;
        LongSetup := -LongSetup;
      end
      else
        SetupTelescope.CheckBoxEast.Checked := false;

      LongSetup := LongSetup * 180 / Pi;
      SetupTelescope.NbreEditLongDeg.Text := IntToStr(trunc(LongSetup));
      LongSetup := (LongSetup - Int(LongSetup)) * 60;
      SetupTelescope.NbreEditLongMin.Text := IntToStr(trunc(LongSetup));
      LongSetup := (LongSetup - Int(LongSetup)) * 60;
      SetupTelescope.NbreEditLongSec.Text := IntToStr(trunc(LongSetup));
      LongSetup := (LongSetup - Int(LongSetup)) * 100;
      SetupTelescope.NbreEditLongSec100.Text := IntToStr(trunc(LongSetup));

      // Latitude
      If Reg.ValueExists('Latitude') then
        LatSetup := Reg.ReadFloat('Latitude')
      else
      begin
        LatSetup := 0;
        Reg.WriteFloat('Latitude', LatSetup);
      end;

      If (LatSetup < 0) then
      begin
        SetupTelescope.CheckBoxSouth.Checked := True;
        LatSetup := -LatSetup;
      end
      else
        SetupTelescope.CheckBoxSouth.Checked := false;

      LatSetup := LatSetup * 180 / Pi;
      SetupTelescope.NbreEditLatDeg.Text := IntToStr(trunc(LatSetup));
      LatSetup := (LatSetup - Int(LatSetup)) * 60;
      SetupTelescope.NbreEditLatMin.Text := IntToStr(trunc(LatSetup));
      LatSetup := (LatSetup - Int(LatSetup)) * 60;
      SetupTelescope.NbreEditLatSec.Text := IntToStr(trunc(LatSetup));
      LatSetup := (LatSetup - Int(LatSetup)) * 100;
      SetupTelescope.NbreEditLatSec100.Text := IntToStr(trunc(LatSetup));

      // Altitude

      if Reg.ValueExists('Altitude') then
        AltSetup := Reg.ReadFloat('Altitude')
      else
      begin
        AltSetup := 0;
        Reg.WriteFloat('Altitude', AltSetup);
      end;
      SetupTelescope.NbreEditAltitude.Text := FloatToStr(AltSetup);

      if Reg.ValueExists('Passage_Interdit') then
        GerMountSetup.Passage_Interdit := Reg.ReadBool('Passage_Interdit')
      else
      begin
        GerMountSetup.Passage_Interdit :=
          ReadBool('Pointage', 'Passage_Interdit', false);
        Reg.WriteBool('Passage_Interdit', GerMountSetup.Passage_Interdit);
      end;
      if Reg.ValueExists('External_PEC') then
        ExternalMCMT_PEC.Activated := Reg.ReadBool('External_PEC')
      else
      begin
        ExternalMCMT_PEC.Activated := ReadBool('Parameters',
          'External_PEC', false);
        Reg.WriteBool('External_PEC', ExternalMCMT_PEC.Activated)
      end;
      SetupTelescope.CheckBoxActivatePEC.Checked := ExternalMCMT_PEC.Activated;
      if Reg.ValueExists('Ordre0') then
        SetupTelescope.SpinEditOrdre_PEC_0.Value := Reg.ReadInteger('Ordre0')
      else
      begin
        SetupTelescope.SpinEditOrdre_PEC_0.Value :=
          ReadInteger('Parameters', 'Ordre0', 0);
        Reg.WriteInteger('Ordre0', SetupTelescope.SpinEditOrdre_PEC_0.Value);
      end;
      SetupTelescope.LabelPeriode_PEC_0.Caption :=
        Format('%5.0f',
        [fPeriodeFondamentale / SetupTelescope.SpinEditOrdre_PEC_0.Value]);
      if Reg.ValueExists('Ordre1') then
        SetupTelescope.SpinEditOrdre_PEC_1.Value := Reg.ReadInteger('Ordre1')
      else
      begin
        SetupTelescope.SpinEditOrdre_PEC_1.Value :=
          ReadInteger('Parameters', 'Ordre1', 0);
        Reg.WriteInteger('Ordre1', SetupTelescope.SpinEditOrdre_PEC_1.Value);
      end;
      SetupTelescope.LabelPeriode_PEC_1.Caption :=
        Format('%5.0f',
        [fPeriodeFondamentale / SetupTelescope.SpinEditOrdre_PEC_1.Value]);
      if Reg.ValueExists('Ordre2') then
        SetupTelescope.SpinEditOrdre_PEC_2.Value := Reg.ReadInteger('Ordre2')
      else
      begin
        SetupTelescope.SpinEditOrdre_PEC_2.Value :=
          ReadInteger('Parameters', 'Ordre2', 0);
        Reg.WriteInteger('Ordre2', SetupTelescope.SpinEditOrdre_PEC_2.Value);
      end;
      SetupTelescope.LabelPeriode_PEC_2.Caption :=
        Format('%5.0f',
        [fPeriodeFondamentale / SetupTelescope.SpinEditOrdre_PEC_2.Value]);
      if Reg.ValueExists('Ordre3') then
        SetupTelescope.SpinEditOrdre_PEC_3.Value := Reg.ReadInteger('Ordre3')
      else
      begin
        SetupTelescope.SpinEditOrdre_PEC_3.Value :=
          ReadInteger('Parameters', 'Ordre3', 0);
        Reg.WriteInteger('Ordre3', SetupTelescope.SpinEditOrdre_PEC_3.Value);
      end;
      SetupTelescope.LabelPeriode_PEC_3.Caption :=
        Format('%5.0f',
        [fPeriodeFondamentale / SetupTelescope.SpinEditOrdre_PEC_3.Value]);
      if Reg.ValueExists('Phase0') then
        SetupTelescope.NbreEditPhase_PEC_0.Text :=
          Format('%1.2f', [Reg.ReadFloat('Phase0')])
      else
      begin
        SetupTelescope.NbreEditPhase_PEC_0.Text :=
          ReadString('Parameters', 'Phase0', '0');
        Reg.WriteFloat('Phase0',
          strtofloat(SetupTelescope.NbreEditPhase_PEC_0.Text));
      end;
      if Reg.ValueExists('Phase1') then
        SetupTelescope.NbreEditPhase_PEC_1.Text :=
          Format('%1.2f', [Reg.ReadFloat('Phase1')])
      else
      begin
        SetupTelescope.NbreEditPhase_PEC_1.Text :=
          ReadString('Parameters', 'Phase1', '0');
        Reg.WriteFloat('Phase1',
          strtofloat(SetupTelescope.NbreEditPhase_PEC_1.Text));
      end;
      if Reg.ValueExists('Phase2') then
        SetupTelescope.NbreEditPhase_PEC_2.Text :=
          Format('%1.2f', [Reg.ReadFloat('Phase2')])
      else
      begin
        SetupTelescope.NbreEditPhase_PEC_2.Text :=
          ReadString('Parameters', 'Phase2', '0');
        Reg.WriteFloat('Phase2',
          strtofloat(SetupTelescope.NbreEditPhase_PEC_2.Text));
      end;
      if Reg.ValueExists('Phase3') then
        SetupTelescope.NbreEditPhase_PEC_3.Text :=
          Format('%1.2f', [Reg.ReadFloat('Phase3')])
      else
      begin
        SetupTelescope.NbreEditPhase_PEC_3.Text :=
          ReadString('Parameters', 'Phase3', '0');
        Reg.WriteFloat('Phase3',
          strtofloat(SetupTelescope.NbreEditPhase_PEC_3.Text));
      end;
      if Reg.ValueExists('Amplitude0') then
        SetupTelescope.NbreEditAmplitude_PEC_0.Text :=
          Format('%1.2f', [Reg.ReadFloat('Amplitude0')])
      else
      begin
        SetupTelescope.NbreEditAmplitude_PEC_0.Text :=
          ReadString('Parameters', 'Amplitude0', '0');
        Reg.WriteFloat('Amplitude0',
          strtofloat(SetupTelescope.NbreEditAmplitude_PEC_0.Text));
      end;
      if Reg.ValueExists('Amplitude1') then
        SetupTelescope.NbreEditAmplitude_PEC_1.Text :=
          Format('%1.2f', [Reg.ReadFloat('Amplitude1')])
      else
      begin
        SetupTelescope.NbreEditAmplitude_PEC_1.Text :=
          ReadString('Parameters', 'Amplitude1', '0');
        Reg.WriteFloat('Amplitude1',
          strtofloat(SetupTelescope.NbreEditAmplitude_PEC_1.Text));
      end;
      if Reg.ValueExists('Amplitude2') then
        SetupTelescope.NbreEditAmplitude_PEC_2.Text :=
          Format('%1.2f', [Reg.ReadFloat('Amplitude2')])
      else
      begin
        SetupTelescope.NbreEditAmplitude_PEC_2.Text :=
          ReadString('Parameters', 'Amplitude2', '0');
        Reg.WriteFloat('Amplitude2',
          strtofloat(SetupTelescope.NbreEditAmplitude_PEC_2.Text));
      end;
      if Reg.ValueExists('Amplitude3') then
        SetupTelescope.NbreEditAmplitude_PEC_3.Text :=
          Format('%1.2f', [Reg.ReadFloat('Amplitude3')])
      else
      begin
        SetupTelescope.NbreEditAmplitude_PEC_3.Text :=
          ReadString('Parameters', 'Amplitude3', '0');
        Reg.WriteFloat('Amplitude3',
          strtofloat(SetupTelescope.NbreEditAmplitude_PEC_3.Text));
      end;

      if SetupTelescope.CheckBoxActivatePEC.Checked then
      begin
        SetupTelescope.label62.Enabled := True;
        SetupTelescope.label63.Enabled := True;
        SetupTelescope.label64.Enabled := True;
        SetupTelescope.label65.Enabled := True;
        SetupTelescope.label66.Enabled := True;
        SetupTelescope.label67.Enabled := True;
        SetupTelescope.label68.Enabled := True;
        SetupTelescope.NbreEditAmplitude_PEC_0.Enabled := True;
        SetupTelescope.NbreEditAmplitude_PEC_1.Enabled := True;
        SetupTelescope.NbreEditAmplitude_PEC_2.Enabled := True;
        SetupTelescope.NbreEditAmplitude_PEC_3.Enabled := True;
        SetupTelescope.SpinEditOrdre_PEC_0.Enabled := True;
        SetupTelescope.SpinEditOrdre_PEC_1.Enabled := True;
        SetupTelescope.SpinEditOrdre_PEC_2.Enabled := True;
        SetupTelescope.SpinEditOrdre_PEC_3.Enabled := True;
        SetupTelescope.LabelPeriode_PEC_0.Enabled := True;
        SetupTelescope.LabelPeriode_PEC_1.Enabled := True;
        SetupTelescope.LabelPeriode_PEC_2.Enabled := True;
        SetupTelescope.LabelPeriode_PEC_3.Enabled := True;
        SetupTelescope.NbreEditPhase_PEC_0.Enabled := True;
        SetupTelescope.NbreEditPhase_PEC_1.Enabled := True;
        SetupTelescope.NbreEditPhase_PEC_2.Enabled := True;
        SetupTelescope.NbreEditPhase_PEC_3.Enabled := True;
      end
      else
      begin
        SetupTelescope.label62.Enabled := false;
        SetupTelescope.label63.Enabled := false;
        SetupTelescope.label64.Enabled := false;
        SetupTelescope.label65.Enabled := false;
        SetupTelescope.label66.Enabled := false;
        SetupTelescope.label67.Enabled := false;
        SetupTelescope.label68.Enabled := false;
        SetupTelescope.NbreEditAmplitude_PEC_0.Enabled := false;
        SetupTelescope.NbreEditAmplitude_PEC_1.Enabled := false;
        SetupTelescope.NbreEditAmplitude_PEC_2.Enabled := false;
        SetupTelescope.NbreEditAmplitude_PEC_3.Enabled := false;
        SetupTelescope.SpinEditOrdre_PEC_0.Enabled := false;
        SetupTelescope.SpinEditOrdre_PEC_1.Enabled := false;
        SetupTelescope.SpinEditOrdre_PEC_2.Enabled := false;
        SetupTelescope.SpinEditOrdre_PEC_3.Enabled := false;
        SetupTelescope.LabelPeriode_PEC_0.Enabled := false;
        SetupTelescope.LabelPeriode_PEC_1.Enabled := false;
        SetupTelescope.LabelPeriode_PEC_2.Enabled := false;
        SetupTelescope.LabelPeriode_PEC_3.Enabled := false;
        SetupTelescope.NbreEditPhase_PEC_0.Enabled := false;
        SetupTelescope.NbreEditPhase_PEC_1.Enabled := false;
        SetupTelescope.NbreEditPhase_PEC_2.Enabled := false;
        SetupTelescope.NbreEditPhase_PEC_3.Enabled := false;
      end;
    end;
    Reg.CloseKey;
  Finally
    DeviceIni.Free;
    Reg.Free;
  End;

  SetupTelescope.CheckBoxAutoCOM.Checked := AutoFindCOM;

  // Mettre a jour avec la vraie config contenue dans MCMT II
  If COM_OK then
    SetupTelescope.Button_LireClick(nil);

  SetupTelescope.creating := false;
  Form2.TimerCoord.Enabled := false;
  /// ////////////  ///////////////  ///////////////  ///////////////  ///////////////  ///////////////
  if (SetupTelescope.ShowModal = MrOK) then // Uniquement si *Validation* !
  /// ////////////  ///////////////  ///////////////  ///////////////  ///////////////  ///////////////
  begin
    DeviceIni := TIniFile.Create(return_MCMT_StoreIniFilePath);
    Reg := TRegistry.Create;
    Try
      Reg.RootKey := HKEY_CURRENT_USER;
      if not(Reg.OpenKey('SOFTWARE\MCMT32\', false)) then
        Reg.OpenKey('SOFTWARE\MCMT32\', True);
      with DeviceIni do
      begin
        AutoFindCOM := SetupTelescope.CheckBoxAutoCOM.Checked;
        try
          if AutoFindCOM then
            NumCom := strtoint(SetupTelescope.ComboBoxNumCOM.Text)
          else
            NumCom := strtoint(SetupTelescope.NbreEditPortSerieForced.Text);
        except
          NumCom := 1;
        end;
        // Configuration ******************************************************
        Reg.WriteBool('MCMT2021', SetupTelescope.CheckBoxMCMT2021.Checked);
        WriteInteger('Configuration', 'Port', NumCom);
        Reg.WriteInteger('Port', NumCom);
        Reg.WriteBool('FindAutoPort', AutoFindCOM);

        WriteString('Configuration', 'FirmwareFile',
          SetupTelescope.OpenDialog1.filename);
        Reg.WriteString('FirmwareFile', SetupTelescope.OpenDialog1.filename);

        // Paramètres généraux ***********************************************
        WriteBool('Parameters', 'Raq_Can',
          (SetupTelescope.RadioGroup_Raq_Can.ItemIndex = 1));
        Reg.WriteBool('Raq_Can',
          (SetupTelescope.RadioGroup_Raq_Can.ItemIndex = 1));

        WriteInteger('Parameters', 'Type_Monture',
          SetupTelescope.RadioGroup_Monture.ItemIndex);
        Reg.WriteInteger('Type_Monture',
          SetupTelescope.RadioGroup_Monture.ItemIndex);

        // Paramètres Axe alpha *********************************************

        SpeedIntMCMT.Inv_Codeur_AD := SetupTelescope.CheckBox_DIR_AD.Checked;
        WriteBool('Parameters', 'DIR_AD',
          SetupTelescope.CheckBox_DIR_AD.Checked);
        Reg.WriteBool('DIR_AD', SetupTelescope.CheckBox_DIR_AD.Checked);

        SpeedIntMCMT.Microstep_AD :=
          strtoint(SetupTelescope.Edit_MPasParPas_AD.Text);
        WriteInteger('Parameters', 'Microstep_AD', SpeedIntMCMT.Microstep_AD);
        Reg.WriteInteger('Microstep_AD', SpeedIntMCMT.Microstep_AD);

        SpeedIntMCMT.Step_AD :=
          strtoint(SetupTelescope.Edit_PasParTour_AD.Text);
        WriteInteger('Parameters', 'Step_AD', SpeedIntMCMT.Step_AD);
        Reg.WriteInteger('Step_AD', SpeedIntMCMT.Step_AD);

        SpeedIntMCMT.Reduc_AD := strtofloat(SetupTelescope.Edit_Reduc_AD.Text);
        WriteFloat('Parameters', 'ReducAlpha', SpeedIntMCMT.Reduc_AD);
        Reg.WriteFloat('ReducAlpha', SpeedIntMCMT.Reduc_AD);

        SpeedIntMCMT.Resol_AD :=
          trunc(SpeedIntMCMT.Microstep_AD * SpeedIntMCMT.Reduc_AD *
          SpeedIntMCMT.Step_AD);
        SpeedIntMCMT.MPasParTour_AD := SpeedIntMCMT.Microstep_AD *
          SpeedIntMCMT.Step_AD;
        // SpeedIntMCMT.Resol_AD := strtoint(SetupTelescope.Edit_Resol_AD.text);
        WriteInteger('Parameters', 'Resol_AD', SpeedIntMCMT.Resol_AD);
        Reg.WriteInteger('Resol_AD', SpeedIntMCMT.Resol_AD);

        WriteString('Parameters', 'V_Guidage_AD',
          SetupTelescope.Edit_V_Guidage_AD.Text);
        SpeedIntMCMT.V_Guidage_AD :=
          strtofloat(SetupTelescope.Edit_V_Guidage_AD.Text);
        Reg.WriteFloat('V_Guidage_AD', SpeedIntMCMT.V_Guidage_AD);
        SpeedIntMCMT.V_Guidage_AD_SID := SpeedIntMCMT.V_Guidage_AD;

        WriteString('Parameters', 'V_Corr_P_AD',
          SetupTelescope.Edit_V_Corr_P_AD.Text);
        SpeedIntMCMT.V_Corr_P_AD :=
          strtofloat(SetupTelescope.Edit_V_Corr_P_AD.Text);
        Reg.WriteFloat('V_Corr_P_AD', SpeedIntMCMT.V_Corr_P_AD);

        WriteString('Parameters', 'V_Corr_M_AD',
          SetupTelescope.Edit_V_Corr_M_AD.Text);
        SpeedIntMCMT.V_Corr_M_AD :=
          strtofloat(SetupTelescope.Edit_V_Corr_M_AD.Text);
        Reg.WriteFloat('V_Corr_M_AD', SpeedIntMCMT.V_Corr_M_AD);

        WriteString('Parameters', 'V_Point_L_AD',
          SetupTelescope.Edit_V_Point_L_AD.Text);
        SpeedIntMCMT.V_Point_L_AD :=
          strtofloat(SetupTelescope.Edit_V_Point_L_AD.Text);
        Reg.WriteFloat('V_Point_L_AD', SpeedIntMCMT.V_Point_L_AD);

        WriteString('Parameters', 'V_Point_R_AD',
          SetupTelescope.Edit_V_Point_R_AD.Text);
        SpeedIntMCMT.V_Point_R_AD :=
          strtofloat(SetupTelescope.Edit_V_Point_R_AD.Text);
        Reg.WriteFloat('V_Point_R_AD', SpeedIntMCMT.V_Point_R_AD);

        WriteString('Parameters', 'Accel_AD',
          IntToStr(SetupTelescope.ComboBox_Accel_AD.ItemIndex));
        SpeedIntMCMT.Accel_AD := SetupTelescope.ComboBox_Accel_AD.ItemIndex;
        Reg.WriteInteger('Accel_AD', SpeedIntMCMT.Accel_AD);

        // Paramètres Axe delta *********************************************
        SpeedIntMCMT.Microstep_DEC :=
          strtoint(SetupTelescope.Edit_MPasParPas_DEC.Text);
        WriteInteger('Parameters', 'Microstep_DEC', SpeedIntMCMT.Microstep_DEC);
        Reg.WriteInteger('Microstep_DEC', SpeedIntMCMT.Microstep_DEC);

        SpeedIntMCMT.Step_DEC :=
          strtoint(SetupTelescope.Edit_PasParTour_DEC.Text);
        WriteInteger('Parameters', 'Step_DEC', SpeedIntMCMT.Step_DEC);
        Reg.WriteInteger('Step_DEC', SpeedIntMCMT.Step_DEC);

        SpeedIntMCMT.Reduc_DEC :=
          strtofloat(SetupTelescope.Edit_Reduc_DEC.Text);
        WriteFloat('Parameters', 'ReducDelta', SpeedIntMCMT.Reduc_DEC);
        Reg.WriteFloat('ReducDelta', SpeedIntMCMT.Reduc_DEC);

        SpeedIntMCMT.Resol_DEC :=
          trunc(SpeedIntMCMT.Microstep_DEC * SpeedIntMCMT.Reduc_DEC *
          SpeedIntMCMT.Step_DEC);
        SpeedIntMCMT.MPasParTour_DEC := SpeedIntMCMT.Microstep_DEC *
          SpeedIntMCMT.Step_DEC;
        // SpeedIntMCMT.Resol_DEC := strtoint(SetupTelescope.Edit_Resol_DEC.text);
        WriteInteger('Parameters', 'Resol_DEC', SpeedIntMCMT.Resol_DEC);
        Reg.WriteInteger('Resol_DEC', SpeedIntMCMT.Resol_DEC);

        SpeedIntMCMT.Inv_Codeur_DEC := SetupTelescope.CheckBox_DIR_DEC.Checked;
        WriteBool('Parameters', 'DIR_DEC',
          SetupTelescope.CheckBox_DIR_DEC.Checked);
        Reg.WriteBool('DIR_DEC', SetupTelescope.CheckBox_DIR_DEC.Checked);

        SpeedIntMCMT.Resol_DEC := strtoint(SetupTelescope.Edit_Resol_DEC.Text);
        WriteInteger('Parameters', 'Resol_DEC', SpeedIntMCMT.Resol_DEC);
        Reg.WriteInteger('Resol_DEC', SpeedIntMCMT.Resol_DEC);

        WriteString('Parameters', 'V_Guidage_DEC',
          SetupTelescope.Edit_V_Guidage_DEC.Text);
        SpeedIntMCMT.V_Guidage_DEC :=
          strtofloat(SetupTelescope.Edit_V_Guidage_DEC.Text);
        Reg.WriteFloat('V_Guidage_DEC', SpeedIntMCMT.V_Guidage_DEC);

        WriteString('Parameters', 'V_Corr_P_DEC',
          SetupTelescope.Edit_V_Corr_P_DEC.Text);
        SpeedIntMCMT.V_Corr_P_DEC :=
          strtofloat(SetupTelescope.Edit_V_Corr_P_DEC.Text);
        Reg.WriteFloat('V_Corr_P_DEC', SpeedIntMCMT.V_Corr_P_DEC);

        WriteString('Parameters', 'V_Corr_M_DEC',
          SetupTelescope.Edit_V_Corr_M_DEC.Text);
        SpeedIntMCMT.V_Corr_M_DEC :=
          strtofloat(SetupTelescope.Edit_V_Corr_M_DEC.Text);
        Reg.WriteFloat('V_Corr_M_DEC', SpeedIntMCMT.V_Corr_M_DEC);

        WriteString('Parameters', 'V_Point_L_DEC',
          SetupTelescope.Edit_V_Point_L_DEC.Text);
        SpeedIntMCMT.V_Point_L_DEC :=
          strtofloat(SetupTelescope.Edit_V_Point_L_DEC.Text);
        Reg.WriteFloat('V_Point_L_DEC', SpeedIntMCMT.V_Point_L_DEC);

        WriteString('Parameters', 'V_Point_R_DEC',
          SetupTelescope.Edit_V_Point_R_DEC.Text);
        SpeedIntMCMT.V_Point_R_DEC :=
          strtofloat(SetupTelescope.Edit_V_Point_R_DEC.Text);
        Reg.WriteFloat('V_Point_R_DEC', SpeedIntMCMT.V_Point_R_DEC);

        WriteString('Parameters', 'Accel_DEC',
          IntToStr(SetupTelescope.ComboBox_Accel_DEC.ItemIndex));
        SpeedIntMCMT.Accel_DEC := SetupTelescope.ComboBox_Accel_DEC.ItemIndex;
        Reg.WriteInteger('Accel_DEC', SpeedIntMCMT.Accel_DEC);

        // Jeux mécaniques ***************************************************
        WriteString('Parameters', 'Backlash',
          SetupTelescope.NbreEditBacklash.Text);
        BackLash.Value := strtofloat(SetupTelescope.NbreEditBacklash.Text);
        Reg.WriteFloat('Backlash', BackLash.Value);

        WriteBool('Parameters', 'Backlash_Activated',
          SetupTelescope.CheckBoxActivateBacklash.Checked);
        BackLash.Activated := SetupTelescope.CheckBoxActivateBacklash.Checked;
        Reg.WriteBool('Backlash_Activated', BackLash.Activated);

        WriteInteger('Parameters', 'Backlash_Delta_Type',
          SetupTelescope.RadioGroup_Mode_Correction_Delta.ItemIndex); // JLH
        BackLash.Delta_Mode :=
          SetupTelescope.RadioGroup_Mode_Correction_Delta.ItemIndex;
        Reg.WriteInteger('Backlash_Delta_Mode', BackLash.Delta_Mode);

        LogEnabled := SetupTelescope.CheckBoxLogFile.Checked;
        Reg.WriteBool('LogEnabled', LogEnabled);

        If LogEnabled then
          Reg.WriteInteger('NiveauLog', SetupTelescope.SpinEditNiveauLog.Value);

        WriteInteger('Parameters', 'Backlash_Pause',
          SetupTelescope.ComboBoxPauseBacklash.ItemIndex);
        BackLash.Pause := SetupTelescope.ComboBoxPauseBacklash.ItemIndex * 1000;
        Reg.WriteInteger('Backlash_Pause', BackLash.Pause);

        // Pointage ***********************************************************
        case SetupTelescope.RadioGroup_Monture.ItemIndex of
          0:
            begin // => Monture à fourche
              GerMountSetup.Monture_Allemande := false;
              GerMountSetup.Monture_FerACheval := false;

              if SetupTelescope.RadioGroup_Algorithme_Pointage_Fourche.
                ItemIndex = 0 then
                GerMountSetup.Passage_Interdit := false
              else
                GerMountSetup.Passage_Interdit := True;
              WriteBool('Pointage', 'Passage_Interdit',
                GerMountSetup.Passage_Interdit);
              Reg.WriteBool('Passage_Interdit', GerMountSetup.Passage_Interdit);

              GerMountSetup.Declinaison_Polaire_Limite :=
                SetupTelescope.SpinEdit_Declinaison_Polaire_Limite_Fourche.Value
                * Pi / 180;
              WriteFloat('Pointage', 'Declinaison_Polaire_Limite',
                GerMountSetup.Declinaison_Polaire_Limite);
              Reg.WriteFloat('Declinaison_Polaire_Limite',
                GerMountSetup.Declinaison_Polaire_Limite);

              GerMountSetup.Delai_Decision :=
                SetupTelescope.SpinEdit_Delai_Decision_Fourche.Value;
            end;

          1:
            begin // => Monture allemande
              GerMountSetup.Monture_Allemande := True;
              GerMountSetup.Monture_FerACheval := false;

              GerMountSetup.Angle_horaire_critique_Est :=
                SetupTelescope.SpinEdit_Angle_horaire_critique_Est_Allemande.
                Value * Pi / 12 / 60;
              WriteFloat('Pointage', 'Angle_Horaire_Critique_Est',
                GerMountSetup.Angle_horaire_critique_Est);
              Reg.WriteFloat('Angle_Horaire_Critique_Est',
                GerMountSetup.Angle_horaire_critique_Est);

              GerMountSetup.Angle_horaire_critique_Ouest :=
                SetupTelescope.SpinEdit_Angle_horaire_critique_Ouest_Allemande.
                Value * Pi / 720;
              WriteFloat('Pointage', 'Angle_Horaire_Critique_Ouest',
                GerMountSetup.Angle_horaire_critique_Ouest);
              Reg.WriteFloat('Angle_Horaire_Critique_Ouest',
                GerMountSetup.Angle_horaire_critique_Ouest);

              GerMountSetup.Angle_Horaire_Retournement :=
                SetupTelescope.SpinEdit_Angle_Horaire_Retournement_Allemande.
                Value * Pi / 720;
              WriteFloat('Pointage', 'Angle_Horaire_Retournement',
                GerMountSetup.Angle_Horaire_Retournement);
              Reg.WriteFloat('Angle_Horaire_Retournement',
                GerMountSetup.Angle_Horaire_Retournement);

              GerMountSetup.Rayon_minimal :=
                SetupTelescope.SpinEdit_Rayon_minimal_Allemande.Value *
                Pi / 180;
              WriteFloat('Pointage', 'Rayon_minimal',
                GerMountSetup.Rayon_minimal);
              Reg.WriteFloat('Rayon_minimal', GerMountSetup.Rayon_minimal);

              GerMountSetup.Declinaison_critique_Est :=
                SetupTelescope.SpinEdit_Declinaison_critique_Est_Allemande.Value
                * Pi / 180;
              WriteFloat('Pointage', 'Declinaison_Critique_Est',
                GerMountSetup.Declinaison_critique_Est);
              Reg.WriteFloat('Declinaison_Critique_Est',
                GerMountSetup.Declinaison_critique_Est);

              GerMountSetup.Declinaison_critique_Ouest :=
                SetupTelescope.SpinEdit_Declinaison_critique_Ouest_Allemande.
                Value * Pi / 180;
              WriteFloat('Pointage', 'Declinaison_Critique_Ouest',
                GerMountSetup.Declinaison_critique_Ouest);
              Reg.WriteFloat('Declinaison_Critique_Ouest',
                GerMountSetup.Declinaison_critique_Ouest);

              GerMountSetup.Retournement_Autorise :=
                SetupTelescope.CheckBox_Retournement_Allemande.Checked;
              WriteBool('Pointage', 'Retournement_autorise',
                GerMountSetup.Retournement_Autorise);
              Reg.WriteBool('Retournement_autorise',
                GerMountSetup.Retournement_Autorise);

              Reg.WriteBool('Optimiser_Allemande',
                SetupTelescope.CheckBox_Optimiser_Poursuite_Allemande.Checked);

              GerMountSetup.TelescopeZenithOuest :=
                (SetupTelescope.RadioGroup_Etat_Telescope_Allemande.
                ItemIndex = 1);

              GerMountSetup.Delai_Decision :=
                SetupTelescope.SpinEdit_Delai_Decision_Allemande.Value;
            end;

          2:
            begin // => Monture fer-à-cheval
              GerMountSetup.Monture_Allemande := false;
              GerMountSetup.Monture_FerACheval := True;
              GerMountSetup.Angle_Horaire_Retournement := Pi_d_2 +
                (SetupTelescope.SpinEdit_Anticipation_Retournement_FerACheval.
                Value) * Pi / 720;

              GerMountSetup.Rayon_minimal :=
                SetupTelescope.SpinEdit_Rayon_minimal_FerACheval.Value
                * Pi / 180;

              GerMountSetup.AngleHoraireLimiteEst_FerACheval :=
                SetupTelescope.SpinEdit_AngleHoraireLimiteEst_FerACheval.Value
                / 720 * Pi;
              WriteFloat('Pointage', 'Angle_Horaire_Limite_Est_FerACheval',
                GerMountSetup.AngleHoraireLimiteEst_FerACheval);
              Reg.WriteFloat('Angle_Horaire_Limite_Est_FerACheval',
                GerMountSetup.AngleHoraireLimiteEst_FerACheval);

              GerMountSetup.AngleHoraireLimiteOuest_FerACheval :=
                SetupTelescope.SpinEdit_AngleHoraireLimiteOuest_FerACheval.Value
                / 720 * Pi;
              WriteFloat('Pointage', 'Angle_Horaire_Limite_Ouest_FerACheval',
                GerMountSetup.AngleHoraireLimiteOuest_FerACheval);
              Reg.WriteFloat('Angle_Horaire_Limite_Ouest_FerACheval',
                GerMountSetup.AngleHoraireLimiteOuest_FerACheval);

              GerMountSetup.DeclinaisonLimite_FerACheval :=
                SetupTelescope.SpinEdit_DeclinaisonLimite_FerACheval.Value
                * Pi / 180;
              WriteFloat('Pointage', 'Declinaison_Limite_FerACheval',
                GerMountSetup.DeclinaisonLimite_FerACheval);
              Reg.WriteFloat('Declinaison_Limite_FerACheval',
                GerMountSetup.DeclinaisonLimite_FerACheval);

              GerMountSetup.Retournement_Autorise :=
                SetupTelescope.CheckBox_Retournement_FerACheval.Checked;
              WriteBool('Pointage', 'Retournement_autorise',
                GerMountSetup.Retournement_Autorise);
              Reg.WriteBool('Retournement_autorise',
                GerMountSetup.Retournement_Autorise);

              Reg.WriteBool('Optimiser_FerACheval',
                SetupTelescope.CheckBox_Optimiser_Poursuite_FerACheval.Checked);

              GerMountSetup.TelescopeZenithOuest :=
                (SetupTelescope.RadioGroup_Etat_Telescope_FerACheval.
                ItemIndex = 1);

              GerMountSetup.Delai_Decision :=
                SetupTelescope.SpinEdit_Delai_Decision_FerACheval.Value;
            end;
        end;
        WriteBool('Pointage', 'Monture_Allemande',
          GerMountSetup.Monture_Allemande);
        Reg.WriteBool('Monture_Allemande', GerMountSetup.Monture_Allemande);
        WriteBool('Pointage', 'Monture_FerACheval',
          GerMountSetup.Monture_FerACheval);
        Reg.WriteBool('Monture_FerACheval', GerMountSetup.Monture_FerACheval);
        WriteInteger('Pointage', 'Delai_Decision',
          GerMountSetup.Delai_Decision);
        Reg.WriteInteger('Delai_Decision', GerMountSetup.Delai_Decision);
        WriteFloat('Pointage', 'Angle_Horaire_Retournement',
          GerMountSetup.Angle_Horaire_Retournement);
        Reg.WriteFloat('Angle_Horaire_Retournement',
          GerMountSetup.Angle_Horaire_Retournement);
        WriteFloat('Pointage', 'Rayon_minimal', GerMountSetup.Rayon_minimal);
        Reg.WriteFloat('Rayon_minimal', GerMountSetup.Rayon_minimal);
        WriteFloat('Pointage', 'Rayon_minimal', GerMountSetup.Rayon_minimal);
        Reg.WriteBool('TelescopeZenithOuest',
          GerMountSetup.TelescopeZenithOuest);
        WriteBool('Pointage', 'TelescopeZenithOuest',
          GerMountSetup.TelescopeZenithOuest);
        (* Cette même variable est utilisée pour les montures allemandes et
          pour les montures Fer-à-cheval
          true = télescope non retourné ; false = télescope retourné *)

        // Coordonnées géographiques de l'observatoire ************************
        LongSetup := strtofloat(SetupTelescope.NbreEditLongSec100.Text) / 100;
        LongSetup :=
          (LongSetup + strtofloat(SetupTelescope.NbreEditLongSec.Text)) / 60;
        LongSetup :=
          (LongSetup + strtofloat(SetupTelescope.NbreEditLongMin.Text)) / 60;
        LongSetup :=
          (LongSetup + strtofloat(SetupTelescope.NbreEditLongDeg.Text))
          / 180 * Pi;
        if SetupTelescope.CheckBoxEast.Checked = True then
          LongSetup := -LongSetup;
        Reg.WriteFloat('Longitude', LongSetup);

        LatSetup := strtofloat(SetupTelescope.NbreEditLatSec100.Text) / 100;
        LatSetup :=
          (LatSetup + strtofloat(SetupTelescope.NbreEditLatSec.Text)) / 60;
        LatSetup :=
          (LatSetup + strtofloat(SetupTelescope.NbreEditLatMin.Text)) / 60;
        LatSetup := (LatSetup + strtofloat(SetupTelescope.NbreEditLatDeg.Text))
          / 180 * Pi;
        if SetupTelescope.CheckBoxSouth.Checked = True then
          LatSetup := -LatSetup;
        Reg.WriteFloat('Latitude', LatSetup);

        Reg.WriteFloat('Altitude',
          strtofloat(SetupTelescope.NbreEditAltitude.Text));
        // COM ****************************************************************

        TimeOutMs_ConnectionsWrite :=
          strtoint(SetupTelescope.NumberEditWriteTimeOutms.Text);
        Reg.WriteInteger('TimeOutMs_ConnectionsWrite',
          TimeOutMs_ConnectionsWrite);

        TimeOutMs_ConnectionsRead :=
          strtoint(SetupTelescope.NumberEditReadTimeoutMs.Text);
        Reg.WriteInteger('TimeOutMs_ConnectionsRead',
          TimeOutMs_ConnectionsRead);

        PurgeCommMethod := SetupTelescope.CheckBoxPurgCOMM.Checked;
        Reg.WriteBool('PurgeCommMethod', PurgeCommMethod);

        // Correction d'erreur périodique *************************************
        // PEC_Activated := SetupTelescope.CheckBoxActivatePEC.Checked;
        // WriteBool('PEC', 'Activated',
        // SetupTelescope.CheckBoxActivatePEC.Checked);
        // Reg.WriteBool('PEC_Activated',
        // SetupTelescope.CheckBoxActivatePEC.Checked);

        WriteBool('Parameters', 'External_PEC',
          SetupTelescope.CheckBoxActivatePEC.Checked);
        ExternalMCMT_PEC.Activated :=
          SetupTelescope.CheckBoxActivatePEC.Checked;
        Reg.WriteBool('External_PEC', ExternalMCMT_PEC.Activated);

        WriteInteger('Parameters', 'Ordre0',
          SetupTelescope.SpinEditOrdre_PEC_0.Value);
        ExternalMCMT_PEC.Ordre[0] := SetupTelescope.SpinEditOrdre_PEC_0.Value;
        Reg.WriteInteger('Ordre0', ExternalMCMT_PEC.Ordre[0]);
        WriteInteger('Parameters', 'Ordre1',
          SetupTelescope.SpinEditOrdre_PEC_1.Value);
        ExternalMCMT_PEC.Ordre[1] := SetupTelescope.SpinEditOrdre_PEC_1.Value;
        Reg.WriteInteger('Ordre1', ExternalMCMT_PEC.Ordre[1]);
        WriteInteger('Parameters', 'Ordre2',
          SetupTelescope.SpinEditOrdre_PEC_2.Value);
        ExternalMCMT_PEC.Ordre[2] := SetupTelescope.SpinEditOrdre_PEC_2.Value;
        Reg.WriteInteger('Ordre2', ExternalMCMT_PEC.Ordre[2]);
        WriteInteger('Parameters', 'Ordre3',
          SetupTelescope.SpinEditOrdre_PEC_3.Value);
        ExternalMCMT_PEC.Ordre[3] := SetupTelescope.SpinEditOrdre_PEC_3.Value;
        Reg.WriteInteger('Ordre3', ExternalMCMT_PEC.Ordre[3]);
        WriteString('Parameters', 'Phase0',
          SetupTelescope.NbreEditPhase_PEC_0.Text);
        ExternalMCMT_PEC.Phase[0] :=
          strtofloat(SetupTelescope.NbreEditPhase_PEC_0.Text);
        Reg.WriteFloat('Phase0', ExternalMCMT_PEC.Phase[0]);
        WriteString('Parameters', 'Phase1',
          SetupTelescope.NbreEditPhase_PEC_1.Text);
        ExternalMCMT_PEC.Phase[1] :=
          strtofloat(SetupTelescope.NbreEditPhase_PEC_1.Text);
        Reg.WriteFloat('Phase1', ExternalMCMT_PEC.Phase[1]);
        WriteString('Parameters', 'Phase2',
          SetupTelescope.NbreEditPhase_PEC_2.Text);
        ExternalMCMT_PEC.Phase[2] :=
          strtofloat(SetupTelescope.NbreEditPhase_PEC_2.Text);
        Reg.WriteFloat('Phase2', ExternalMCMT_PEC.Phase[2]);
        WriteString('Parameters', 'Phase3',
          SetupTelescope.NbreEditPhase_PEC_3.Text);
        ExternalMCMT_PEC.Phase[3] :=
          strtofloat(SetupTelescope.NbreEditPhase_PEC_3.Text);
        Reg.WriteFloat('Phase3', ExternalMCMT_PEC.Phase[3]);
        WriteString('Parameters', 'Amplitude0',
          SetupTelescope.NbreEditAmplitude_PEC_0.Text);
        ExternalMCMT_PEC.Amplitude[0] :=
          strtofloat(SetupTelescope.NbreEditAmplitude_PEC_0.Text);
        Reg.WriteFloat('Amplitude0', ExternalMCMT_PEC.Amplitude[0]);
        WriteString('Parameters', 'Amplitude1',
          SetupTelescope.NbreEditAmplitude_PEC_1.Text);
        ExternalMCMT_PEC.Amplitude[1] :=
          strtofloat(SetupTelescope.NbreEditAmplitude_PEC_1.Text);
        Reg.WriteFloat('Amplitude1', ExternalMCMT_PEC.Amplitude[1]);
        WriteString('Parameters', 'Amplitude2',
          SetupTelescope.NbreEditAmplitude_PEC_2.Text);
        ExternalMCMT_PEC.Amplitude[2] :=
          strtofloat(SetupTelescope.NbreEditAmplitude_PEC_2.Text);
        Reg.WriteFloat('Amplitude2', ExternalMCMT_PEC.Amplitude[2]);
        WriteString('Parameters', 'Amplitude3',
          SetupTelescope.NbreEditAmplitude_PEC_3.Text);
        ExternalMCMT_PEC.Amplitude[3] :=
          strtofloat(SetupTelescope.NbreEditAmplitude_PEC_3.Text);
        Reg.WriteFloat('Amplitude3', ExternalMCMT_PEC.Amplitude[3]);
        TraceEnabled := SetupTelescope.CheckBoxTrace.Checked;
        Reg.WriteBool('TraceEnabled', TraceEnabled);
        SimulatorEnabled := SetupTelescope.CheckBoxSimulator.Checked;
        Reg.WriteBool('SimulatorEnabled', SimulatorEnabled);
        ExternalMCMT_PEC.Activated :=
          SetupTelescope.CheckBoxActivatePEC.Checked;

      end;
      Reg.CloseKey;
    Finally
      DeviceIni.Free;
      Reg.Free;
    End;
  end;
  // Form2.TimerCoord.Enabled:=true;
  SetupTelescope.Free; // Destroy...
  Form_Etat_Telescope.Free; // Destroy...
  LogEndProc(procName, NiveauLog);
end;

procedure TMount.SetVitesseMinMax;
begin
  VitesseMin[0, 0] := Pas2Deg(SpeedIntMCMT.V_Corr_P_AD, SpeedIntMCMT.Resol_AD);
  VitesseMax[0, 0] := Pas2Deg(SpeedIntMCMT.V_Corr_P_AD, SpeedIntMCMT.Resol_AD);
  VitesseMin[0, 1] := Pas2Deg(SpeedIntMCMT.V_Point_L_AD, SpeedIntMCMT.Resol_AD);
  VitesseMax[0, 1] := Pas2Deg(SpeedIntMCMT.V_Point_L_AD, SpeedIntMCMT.Resol_AD);
  VitesseMin[0, 2] := Pas2Deg(SpeedIntMCMT.V_Point_R_AD, SpeedIntMCMT.Resol_AD);
  VitesseMax[0, 2] := Pas2Deg(SpeedIntMCMT.V_Point_R_AD, SpeedIntMCMT.Resol_AD);
  VitesseMin[1, 0] := Pas2Deg(SpeedIntMCMT.V_Corr_P_DEC,
    SpeedIntMCMT.Resol_DEC);
  VitesseMax[1, 0] := Pas2Deg(SpeedIntMCMT.V_Corr_P_DEC,
    SpeedIntMCMT.Resol_DEC);
  VitesseMin[1, 1] := Pas2Deg(SpeedIntMCMT.V_Point_L_DEC,
    SpeedIntMCMT.Resol_DEC);
  VitesseMax[1, 1] := Pas2Deg(SpeedIntMCMT.V_Point_L_DEC,
    SpeedIntMCMT.Resol_DEC);
  VitesseMin[1, 2] := Pas2Deg(SpeedIntMCMT.V_Point_R_DEC,
    SpeedIntMCMT.Resol_DEC);
  VitesseMax[1, 2] := Pas2Deg(SpeedIntMCMT.V_Point_R_DEC,
    SpeedIntMCMT.Resol_DEC);
  if FreeSpeed then
  begin
    VitesseMin[0, 0] := 0;
    VitesseMax[0, 3] := Pas2Deg(VitesseMaxFreeSpeed, SpeedIntMCMT.Resol_AD);
    VitesseMin[1, 0] := 0;
    VitesseMax[1, 3] := Pas2Deg(VitesseMaxFreeSpeed, SpeedIntMCMT.Resol_DEC);
  end;
end;

// Stops the telescope (Alpha;delta : axis) and put it back in tracking mode

procedure TMount.SlewToCoordinates(RightAscension, Declination: Double);
Const
  procName = 'SlewToCoordinates_Core';
  NiveauLog = 0;
begin
  LogEnterProc(procName, NiveauLog);
  if fParked then
  begin
    WriteToTrace('SlewToCoordinates error telescope is parked');
    AscomError('Telescope is parked', E_INVALID_VALUE)
  end
  else if not(FTracking) then
  begin
    WriteToTrace('SlewToCoordinates error telescope is not tracking');
    AscomError('Telescope is not tracking', E_INVALID_VALUE)
  end
  else
  begin
    WriteToTrace('SlewToCoordinates ' + FloatToStr(RightAscension) + ' ' +
      FloatToStr(Declination));
    SlewToCoordinatesAsync(RightAscension, Declination);
    while (IsAxisSlewing_Backlash(C_Alpha)) do
      WaitMainthread(procName);
    while (IsAxisSlewing_Backlash(C_Delta)) do
      WaitMainthread(procName);
  end;
  LogEndProc(procName, NiveauLog);
end;

procedure TMount.SlewToCoordinatesAsync(RightAscension, Declination: Double);
Const
  procName = 'SlewToCoordinatesAsync_Core';
  NiveauLog = 0;
var
  Alpha, Delta: Double;
  Accuracy: Double;
begin
  LogEnterProc(procName, NiveauLog);
  if fParked then
  begin
    WriteToTrace('SlewToCoordinatesAsync error telescope is parked');
    AscomError('Telescope is parked', E_INVALID_VALUE)
  end
  else if not(FTracking) then
  begin
    WriteToTrace('SlewToCoordinatesAsync error telescope is not tracking');
    AscomError('Telescope is not tracking', E_INVALID_VALUE)
  end
  else
  begin
    if (RightAscension > 24) or (RightAscension < 0) then
    begin
      WriteToTrace
        ('SlewToCoordinatesAsync error right ascension out of [0,24]');
      AscomError('Right ascension out of [0,24]', E_INVALID_VALUE);
    end
    else
    begin
      fTargetRightAscension := RightAscension;
      fTargetRaOK := True;
      Alpha := RightAscension / 12 * Pi;
    end;
    if (Declination > 90) or (Declination < -90) then
    begin
      WriteToTrace('SlewToCoordinatesAsync error declination out of [-90,90]');
      AscomError('Declination out of [-90,90]', E_INVALID_VALUE);
    end
    else
    begin
      fTargetDeclination := Declination;
      fTargetDecOK := True;
      Delta := Declination / 180 * Pi
    end;
    WriteToTrace('SlewToCoordinatesAsync ' + FloatToStr(RightAscension) + ' ' +
      FloatToStr(Declination));
    InitTelescopeSeeker(Alpha, Delta, Lieu.Lat, Lieu.Long, Accuracy);
  end;
  LogEndProc(procName, NiveauLog);
end;

procedure TMount.SlewToTarget;
Const
  procName = 'SlewToTarget_Core';
  NiveauLog = 0;
begin
  LogEnterProc(procName, NiveauLog);
  if fParked then
  begin
    WriteToTrace('SlewToTarget error telescope is parked');
    AscomError('Telescope is parked', E_INVALID_VALUE)
  end
  else if not(FTracking) then
  begin
    WriteToTrace('SlewToTarget error telescope is not tracking');
    AscomError('Telescope is not tracking', E_INVALID_VALUE)
  end
  else
  begin
    WriteToTrace('SlewToTarget');
    SlewToTargetAsync;
    while (IsAxisSlewing_Backlash(C_Alpha)) do
      WaitMainthread(procName);
    while (IsAxisSlewing_Backlash(C_Delta)) do
      WaitMainthread(procName);
  end;
  LogEndProc(procName, NiveauLog);
end;

procedure TMount.SlewToTargetAsync;
Const
  procName = 'SlewToTargetAsync_Core';
  NiveauLog = 0;
var
  Alpha, Delta: Double;
  Accuracy: Double;
begin
  LogEnterProc(procName, NiveauLog);
  if fParked then
  begin
    WriteToTrace('SlewToTargetAsync error telescope is parked');
    AscomError('Telescope is parked', E_INVALID_VALUE)
  end
  else if not(FTracking) then
  begin
    WriteToTrace('SlewToTargetAsync error telescope is not tracking');
    AscomError('Telescope is not tracking', E_INVALID_VALUE)
  end
  else
  begin
    Alpha := fTargetRightAscension / 12 * Pi;
    Delta := fTargetDeclination / 180 * Pi;
    WriteToTrace('SlewToTargetAsync');
    InitTelescopeSeeker(Alpha, Delta, Lieu.Lat, Lieu.Long, Accuracy);
  end;
  LogEndProc(procName, NiveauLog);
end;

function TMount.STOP_ALL_Telescope: boolean;
Const
  procName = 'STOP_ALL_Telescope';
var
  astring: ShortString;
begin
  WriteToTrace('Stop All');
  Result := false;
  while IsAxisSlewing_Backlash(C_Alpha) do
    WaitMainthread(procName);
  astring := 'P' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) + AnsiChar(0);
  // Commande Park pour AD
  sendcommand(astring, 0, 0);
  while IsAxisSlewing_Backlash(C_Delta) do
    WaitMainthread(procName);
  astring := 'R' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) + AnsiChar(0);
  // Commande vitesse = 0 en DEC;
  sendcommand(astring, 0, 1);
  Result := True;
end;

/// ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function TMount.STOPTelescope(Alpha, Delta: boolean): boolean;
// Stoppe le télescope depuis les instructions envoyées par la raquette du télescope
// une fois la commande stop faite, il faut un certain temps que la rampe descende pour que ca rende la main
// Ca rends la raquette pas bien reactive...
var
  astring: ShortString;
  LSpeeds: Tspeeds;
Const
  procName = 'STOPTelescope';
  NiveauLog = 0;
begin
  InterlockedIncrement(Stopping);
  SpeedsSection.Enter;
  LSpeeds := Speeds;
  SpeedsSection.Leave;
  TimerBacklash.Enabled := false;
  TimerRetardateur.Enabled := false;
  if Alpha then
    if Delta then
      LogEnterProc(procName + ' Alpha et Delta', NiveauLog)
    else
      LogEnterProc(procName + ' Alpha', NiveauLog)
  else
    LogEnterProc(procName + ' Delta', NiveauLog);
  Try
    If Alpha then // Si l'arrêt en Alpha a été demandé ...
    begin
      case LSpeeds.SpeedAlpha of // With respect to the sideral speed (ie = 1x);
        SMax:
          begin
            if IsAxisSlewing_Backlash(C_Alpha) then
            begin
              StopSlewing(C_Alpha);
              while IsAxisSlewing_Backlash(C_Alpha) do
                // Attends la fin de la rampe
                WaitMainthread(procName);
              LEDE.Grey;
              LEDO.Grey;
            end;
          end;

        SMedium:
          begin
            if IsAxisSlewing_Backlash(C_Alpha) then
            begin
              StopSlewing(C_Alpha);
              while IsAxisSlewing_Backlash(C_Alpha) do
                // Attends la fin de la rampe
                WaitMainthread(procName);
              LEDE.Grey;
              LEDO.Grey;
            end;
          end;

        SSideral:
          begin
            // while IsAxisSlewing_OC(hcom,C_Alpha) do WaitMainthread(procName);
            astring := 'S' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) +
              AnsiChar(0);
            sendcommand(astring, 0, 0);
            LEDE.Grey;
            LEDO.Grey;
          end;

        SNone:
          ;
      end;
    end;
    If Delta then // Si l'arrêt en Delta a été demandé
    begin
      case LSpeeds.SpeedDelta of // With respect to the sideral speed (ie = 1x);
        SMax:
          begin
            If IsAxisSlewing_Backlash(C_Delta) then
            begin
              StopSlewing(C_Delta);
              while IsAxisSlewing_Backlash(C_Delta) do
                // Attends la fin de la rampe
                WaitMainthread(procName);
              LEDN.Grey;
              LEDS.Grey;
            end;
          end;

        SMedium:
          begin
            If IsAxisSlewing_Backlash(C_Delta) then
            begin
              StopSlewing(C_Delta);
              while IsAxisSlewing_Backlash(C_Delta) do
                // Attends la fin de la rampe
                WaitMainthread(procName);
              LEDN.Grey;
              LEDS.Grey;
            end;
          end;

        SSideral:
          begin
            // while IsAxisSlewing_BackLash(Hcom,C_Delta) do WaitMainthread(procName);
            astring := 'S' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) +
              AnsiChar(0);
            sendcommand(astring, 0, 1);
            LEDN.Grey;
            LEDS.Grey;
          end;

        SNone:
          ;
      end;
    end;
  Finally
    InterlockedDecrement(Stopping);
    LogEndProc(procName, NiveauLog);
  End;
  Result := True;
end;

procedure TMount.SyncToCoordinates(RightAscension, Declination: Double);
Const
  procName = 'SyncToCoordinates_Core';
  NiveauLog = 0;
begin
  LogEnterProc(procName, NiveauLog);
  if fParked then
  begin
    WriteToTrace('SyncToCoordinates error telescope is parked');
    AscomError('Telescope is parked', E_INVALID_VALUE)
  end
  else if not(FTracking) then
  begin
    WriteToTrace('SyncToCoordinates error telescope is not tracking');
    AscomError('Telescope is not tracking', E_INVALID_VALUE)
  end
  else
  begin
    if (Declination > 90) or (Declination < -90) or (RightAscension > 24) or
      (RightAscension < 0) then
    begin
      WriteToTrace('SyncToCoordinates error coordinates not available');
      AscomError('Coordinates not available', E_INVALID_VALUE);
    end;
    FDeclination := Declination;
    FRightAscension := RightAscension;
    fTargetDeclination := Declination;
    fTargetRightAscension := RightAscension;
    if not(Calibrate(RightAscension / 12 * Pi, Declination / 180 * Pi)) then
    begin
      WriteToTrace('SyncToCoordinates error sync impossible');
      AscomError('Sync impossible', E_INVALID_VALUE);
    end;
    WriteToTrace('SyncToCoordinates ' + FloatToStr(RightAscension) + ' ' +
      FloatToStr(Declination));
  end;
  LogEndProc(procName, NiveauLog);
end;

procedure TMount.SyncToTarget;
Const
  procName = 'SyncToTarget_Core';
  NiveauLog = 0;
begin
  LogEnterProc(procName, NiveauLog);
  WriteToTrace('Sync To Target');
  if fParked then
  begin
    WriteToTrace('SyncToTarget error telescope is parked');
    AscomError('Telescope is parked', E_INVALID_VALUE)
  end
  else if not(FTracking) then
  begin
    WriteToTrace('SyncToTarget error telescope is not tracking');
    AscomError('Telescope is not tracking', E_INVALID_VALUE)
  end
  else
  begin
    FDeclination := fTargetDeclination;
    FRightAscension := fTargetRightAscension;
    if not(Calibrate(fTargetRightAscension / 12 * Pi, fTargetDeclination / 180
      * Pi)) then
    begin
      WriteToTrace('SyncToTarget error sync impossible');
      AscomError('Sync impossible', E_INVALID_VALUE);
    end;
    WriteToTrace('SyncToTarget');
  end;
  LogEndProc(procName, NiveauLog);
end;

function TMount.TelescopeOuest: boolean;
begin
  GerMountSetupSem.Enter;
  Result := GerMountSetup.TelescopeZenithOuest;
  GerMountSetupSem.Leave;
end;

/// ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
procedure TMount.Unpark;
Const
  procName = 'Unpark_Core';
  NiveauLog = 0;
var
  astring: ShortString;
  Reg: TRegistry;
  Alpha_Temp, Decli_Temp: Double;

begin
  LogEnterProc(procName, NiveauLog);
  WriteToTrace('Unpark');
  if fParked then
  begin
    Reg := TRegistry.Create;
    Reg.RootKey := HKEY_CURRENT_USER;
    if not(Reg.OpenKey('SOFTWARE\MCMT32\', false)) then
      Reg.OpenKey('SOFTWARE\MCMT32\', True);
    if Reg.ValueExists('Park_AH') then
      Alpha_Temp := Reg.ReadFloat('Park_AH')
    else
      Alpha_Temp := 0;

    if Reg.ValueExists('Park_Dec') then
      Decli_Temp := Reg.ReadFloat('Park_Dec')
    else
      Decli_Temp := 0;
    Reg.CloseKey;
    Reg.Free;
    Try
      astring := 'N' + AnsiChar(0) + AnsiChar(0) + AnsiChar(0) + AnsiChar(0);
      // Commande No Park
      sendcommand(astring, 0, 0);
    finally
    end;
    BackLash.Activated := BackLash.Saved_Park; // restore backlash state
    Alpha_Temp := CalculeTSL(now + SpeedIntMCMT.GMT / 24, Lieu.Long) -
      Alpha_Temp;
    Remet2Pi(Alpha_Temp);
    Calibrate(Alpha_Temp, Decli_Temp);
    fParked := false;
    Form2.BitBtnSideral.Enabled := True;
    Form2.LabelSideral.Color := clGreen;
    FTracking := True;
  end;
  LogEndProc(procName, NiveauLog);
end;

Procedure TTimerPulse.TimerEvent(Sender: TObject); // Arrive apres X ms
begin
  Self.Enabled := false;
  if not(PulseGuideFirmware) then
    Mount.STOPTelescope(StopOrderAlpha, StopOrderDecli);
  if StopOrderAlpha then
  begin
    LEDE.Grey;
    LEDO.Grey;
  end;
  if StopOrderDecli then
  begin
    LEDN.Grey;
    LEDS.Grey;
  end;
  IsPulse := false;
end;

/// ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
Procedure TTimerBacklash.TimerEvent(Sender: TObject);
var
  MoveStepsAlpha, MoveStepsDelta: integer;
begin
  Try

    if Flag <> 0 then
    begin
      dec(Flag);
      if Flag = 0 then
      begin
        MoveStepsAlpha := 0;
        MoveStepsDelta := 0;

        if Alpha then
          MoveStepsAlpha := BackLash.StepAD;
        if Delta then
          if BackLash.North then
            MoveStepsDelta := -BackLash.StepDEC
          else
            MoveStepsDelta := BackLash.StepDEC;

        Mount.Move(MoveStepsAlpha, MoveStepsDelta);

        Enabled := false;
      end;
    end
    else
    begin

      if ((Mount.IsMCMTSlewing(C_Alpha) = false) and
        (Mount.IsMCMTSlewing(C_Delta) = false)) then
      begin
        Flag := BackLash.Pause div 1000;

        if Flag = 0 then
        begin
          MoveStepsAlpha := 0;
          MoveStepsDelta := 0;
          if Alpha then
            MoveStepsAlpha := BackLash.StepAD;
          if Delta then
            if BackLash.North then
              MoveStepsDelta := -BackLash.StepDEC
            else
              MoveStepsDelta := BackLash.StepDEC;

          Mount.Move(MoveStepsAlpha, MoveStepsDelta);
          Enabled := false;
        end;
      end;
    end;
  Finally
  End;
end;

/// ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
Procedure TTimerPark.TimerEvent(Sender: TObject);
var
  Alpha_Temp, Delta_Temp, Accuracy: Double;

const
  procName = 'TTimerPark.TimerEvent';

  (* Main thread *)

begin
  // Une fois ce timer demarré pour le park, il n'est jamais stoppé ! (!)
  if ((Mount.IsAxisSlewing_Backlash(C_Alpha) = false) and
    (Mount.IsAxisSlewing_Backlash(C_Delta) = false)) then
  begin
    case Flag of
      1:
        begin
          Alpha_Temp := CalculeTSL(now + SpeedIntMCMT.GMT / 24, Lieu.Long) -
            AngleHour;
          Delta_Temp := Delta;
          if BackLash.Saved_Park then
          begin
            Alpha_Temp := Alpha_Temp + 0.002;
            // To avoid backlash correction in the last seeker
            if BackLash.North then
            begin
              Delta_Temp := Delta_Temp + 0.002;
              // To avoid backlash correction in the last seeker
              if Delta_Temp > Pi_d_2 then
                Delta_Temp := Pi_d_2;
            end
            else
            begin
              Delta_Temp := Delta_Temp - 0.002;
              // To avoid backlash correction in the last seeker
              if Delta_Temp < -Pi_d_2 then
                Delta_Temp := -Pi_d_2;
            end;
          end;
          Remet2Pi(Alpha_Temp);
          Mount.InitTelescopeSeeker(Alpha_Temp, Delta_Temp, Lieu.Lat, Lieu.Long,
            Accuracy);
          Flag := 0;
        end;
      0:
        begin
          Alpha_Temp := CalculeTSL(now + SpeedIntMCMT.GMT / 24, Lieu.Long) -
            AngleHour;
          Remet2Pi(Alpha_Temp);
          Delta_Temp := Delta;
          Enabled := false;
          Mount.InitTelescopeSeeker(Alpha_Temp, Delta_Temp, Lieu.Lat, Lieu.Long,
            Accuracy);
          while ((Mount.IsAxisSlewing_Backlash(C_Alpha) = True) or
            (Mount.IsAxisSlewing_Backlash(C_Delta) = True)) do
            WaitMainthread(procName);
          Mount.STOP_ALL_Telescope;
          is_Parking := false;
          Park := True;
          BackLash.Activated := BackLash.Saved_Park;
        end;
    end;
  end;
end;

/// ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

Procedure TTimerRetardateur.TimerEvent(Sender: TObject);
begin
  Try
    Mount.CalculePositionMonture;
    (* Renvoie les valeurs actualisées de
      /  — GerMountSetup.LongitudeHorairePointage
      /  — GerMountSetup.AnglePolairePointage (pour les montures allemandes
      /                                        et fer-à-cheval)
      /  — GerMountSetup.AngleHorairePointage (pour les montures à fourche)
    *)

    if DabordAlpha
    { Le mouvement Alpha est déjà déclanché, le mouvement Delta est retardé }
      and ((GerMountSetup.Monture_Allemande
      { test d'attente du déclanchement Delta pour une monture allemande }
      and (DeltaCroissant xor (GerMountSetup.LongitudeHorairePointage <
      Declanchement)) and (GerMountSetup.LongitudeHorairePointage < Pi_d_2 +
      GerMountSetup.Angle_horaire_critique_Ouest) and
      (GerMountSetup.LongitudeHorairePointage > -Pi_d_2 +
      GerMountSetup.Angle_horaire_critique_Est))

      or { test d'attente du déclanchement Delta pour une monture à fourche }
      (not(GerMountSetup.Monture_Allemande) and
      not(GerMountSetup.Monture_FerACheval) and
      (AlphaCroissant xor (GerMountSetup.AngleHorairePointage < Declanchement)))

      or { test d'attente du déclanchement Delta pour une monture fer-à-cheval }
      (GerMountSetup.Monture_FerACheval and
      (AlphaCroissant xor (GerMountSetup.LongitudeHorairePointage <
      Declanchement))))

    then { Déclanchement du mouvement Delta et arrêt du timer }
    begin
      Mount.MoveAxe(MoveSteps, C_Delta);
      Enabled := false
    end;

    if DabordDelta
    { Le mouvement Delta est déjà déclanché, le mouvement Alpha est retardé
      Cela ne peut se produire que dans une procédure de retournement
      sur ordre d'une monture allemande }
      and (DeltaCroissant xor (GerMountSetup.AnglePolairePointage <
      Declanchement))

    then { Déclanchement du mouvement Alpha et arrêt du timer }
    begin
      Mount.MoveAxe(MoveSteps, C_Alpha);
      Enabled := false
    end;

  Finally
  End;
end;

// temps sideral local en heures (formule approchee)
initialization

Mount := TMount.Create;

finalization

Mount.Free;

end.
