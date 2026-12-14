unit Hardware;

// Partie materielle, partagee par tous les clients.
// Ici la monture est SIMULEE : la liaison serie viendra dans Open, Close
// et les accesseurs.

interface

uses
  System.SysUtils, System.DateUtils, System.SyncObjs;

const
  SITE_LATITUDE  = 48.40;   // Fontainebleau environ, a ajuster
  SITE_LONGITUDE = 2.70;    // degres, positif vers l'Est

type
  TMount = class
  private
    FLock: TCriticalSection;
    FClients: Integer;
    FTracking: Boolean;
    FRightAscension: Double;   // heures, valide en suivi
    FHourAngle: Double;        // heures, valide a l'arret
    FDeclination: Double;      // degres
    function GetRightAscension: Double;
    function GetTracking: Boolean;
    procedure SetTracking(Value: Boolean);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Open;
    procedure Close;
    procedure SetupDialog;
    function SiderealTime: Double;
    property RightAscension: Double read GetRightAscension;
    property Declination: Double read FDeclination;
    property Tracking: Boolean read GetTracking write SetTracking;
  end;

var
  Mount: TMount;

implementation
uses  Setup32,
      Etat_Telescope,
      scan_mcmt,
      System.IniFiles,
      System.Win.Registry,
      System.Classes,
      ProcessBox_mcmtII,WinApi.Windows,
      Utils,
      VarGlobal,
      Main,
      COMM,
      Vcl.Dialogs,
      Vcl.Controls,
      Vcl.Graphics;

function Range24(H: Double): Double;
begin
  Result := H - 24 * Int(H / 24);
  if Result < 0 then Result := Result + 24;
end;

 /// ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
procedure WriteToTrace(Data: string);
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
//////////////////////////////////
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

procedure TMount.Open;
begin
  FLock.Enter;
  try
    if FClients = 0 then
    begin
      // TODO : ouvrir le port serie et verifier que la monture repond
    end;
    Inc(FClients);
  finally
    FLock.Leave;
  end;
end;

procedure TMount.Close;
begin
  FLock.Enter;
  try
    if FClients = 0 then Exit;
    Dec(FClients);
    if FClients = 0 then
    begin
      // TODO : fermer le port serie
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TMount.Setupdialog;
Const
  procName = 'SetupDialog_Core';
  NiveauLog=0;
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
  LogEnterProc(procName,NiveauLog);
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
          COM_OK := false; // Sinon il va tenter de lire les valeurs de MCMT !!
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
        SetupTelescope.GroupBox_DEC.Caption := SetupTelescope.GroupBox_DEC.Caption
          + ' Vitesse Libre';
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
        Reg.WriteInteger('NiveauLog',0);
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
      SetupTelescope.SpinEditNiveauLog.Value:=NiveauGlobalLog;
      SetupTelescope.SpinEditNiveauLog.Enabled:= LogEnabled;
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
      LongSetup := (LongSetup - int(LongSetup)) * 60;
      SetupTelescope.NbreEditLongMin.Text := IntToStr(trunc(LongSetup));
      LongSetup := (LongSetup - int(LongSetup)) * 60;
      SetupTelescope.NbreEditLongSec.Text := IntToStr(trunc(LongSetup));
      LongSetup := (LongSetup - int(LongSetup)) * 100;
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
      LatSetup := (LatSetup - int(LatSetup)) * 60;
      SetupTelescope.NbreEditLatMin.Text := IntToStr(trunc(LatSetup));
      LatSetup := (LatSetup - int(LatSetup)) * 60;
      SetupTelescope.NbreEditLatSec.Text := IntToStr(trunc(LatSetup));
      LatSetup := (LatSetup - int(LatSetup)) * 100;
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

        If LogEnabled then Reg.WriteInteger('NiveauLog', SetupTelescope.SpinEditNiveauLog.Value);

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
  LogEndProc(procName,NiveauLog);
end;

// temps sideral local en heures (formule approchee)
function TMount.SiderealTime: Double;
var
  D: Double;
begin
  D := DateTimeToJulianDate(TTimeZone.Local.ToUniversalTime(Now)) - 2451545.0;
  Result := Range24(18.697374558 + 24.06570982441908 * D + SITE_LONGITUDE / 15);
end;

function TMount.GetRightAscension: Double;
begin
  FLock.Enter;
  try
    if FTracking then
      Result := FRightAscension
    else
      Result := Range24(SiderealTime - FHourAngle);
  finally
    FLock.Leave;
  end;
end;

function TMount.GetTracking: Boolean;
begin
  Result := FTracking;
end;

procedure TMount.SetTracking(Value: Boolean);
begin
  FLock.Enter;
  try
    if Value = FTracking then Exit;
    if Value then
      FRightAscension := Range24(SiderealTime - FHourAngle)
    else
      FHourAngle := Range24(SiderealTime - FRightAscension);
    FTracking := Value;
  finally
    FLock.Leave;
  end;
end;

initialization
  Mount := TMount.Create;
finalization
  Mount.Free;
end.
