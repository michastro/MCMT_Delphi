unit Driver;

{$WARN SYMBOL_PLATFORM OFF}

interface

uses
  Winapi.Windows, Winapi.ActiveX, System.SysUtils, System.Classes,
  System.DateUtils,
  System.Variants, System.Win.ComObj, System.Win.ComServ, Vcl.Dialogs,
  MCMTTelescope_TLB, StdVcl;
procedure AscomError(const Msg: string; Code: HRESULT);

const
  E_NOT_IMPL = HRESULT($80040400);
  E_INVALID_VALUE = HRESULT($80040401);
  E_NOT_CONNECTED = HRESULT($80040407);
  E_PARKED = HRESULT($80040408);
  E_INVALID_OP = HRESULT($8004040B);
  E_ACTION_NOT_IMPL = HRESULT($8004040C);
  E_DRIVER = HRESULT($80040500);

type
  TTelescope = class(TAutoObject, ITelescope)
  private
    FConnected: Boolean;
    procedure CheckConnected;
    function BuildDeviceState: IDispatch;
    procedure CheckNotParked;
  protected
    function Get_Connected: WordBool; safecall;
    procedure Set_Connected(Value: WordBool); safecall;
    function Get_Connecting: WordBool; safecall;
    function Get_DeviceState: IDispatch; safecall;
    function Get_Name: WideString; safecall;
    function Get_Description: WideString; safecall;
    function Get_DriverInfo: WideString; safecall;
    function Get_DriverVersion: WideString; safecall;
    function Get_InterfaceVersion: Smallint; safecall;
    function Get_SupportedActions: IDispatch; safecall;
    function Get_RightAscension: Double; safecall;
    function Get_Declination: Double; safecall;
    function Get_SiderealTime: Double; safecall;
    function Get_Tracking: WordBool; safecall;
    procedure Set_Tracking(Value: WordBool); safecall;
    function Get_UTCDate: TDateTime; safecall;
    procedure Set_UTCDate(Value: TDateTime); safecall;
    function Get_Slewing: WordBool; safecall;
    function Get_AtHome: WordBool; safecall;
    function Get_AtPark: WordBool; safecall;
    function Get_EquatorialSystem: Integer; safecall;
    function Get_AlignmentMode: Integer; safecall;
    function Get_SiteLatitude: Double; safecall;
    procedure Set_SiteLatitude(Value: Double); safecall;
    function Get_SiteLongitude: Double; safecall;
    procedure Set_SiteLongitude(Value: Double); safecall;
    function Get_TrackingRate: Integer; safecall;
    procedure Set_TrackingRate(Value: Integer); safecall;
    function Get_TrackingRates: IDispatch; safecall;
    function Get_RightAscensionRate: Double; safecall;
    procedure Set_RightAscensionRate(Value: Double); safecall;
    function Get_DeclinationRate: Double; safecall;
    procedure Set_DeclinationRate(Value: Double); safecall;
    function Get_CanSetTracking: WordBool; safecall;
    function Get_CanFindHome: WordBool; safecall;
    function Get_CanPark: WordBool; safecall;
    function Get_CanPulseGuide: WordBool; safecall;
    function Get_CanSetPark: WordBool; safecall;
    function Get_CanSlew: WordBool; safecall;
    function Get_CanSlewAsync: WordBool; safecall;
    function Get_CanSync: WordBool; safecall;
    function Get_CanUnpark: WordBool; safecall;
    function Get_CanSetDeclinationRate: WordBool; safecall;
    function Get_CanSetGuideRates: WordBool; safecall;
    function Get_CanSetPierSide: WordBool; safecall;
    function Get_CanSetRightAscensionRate: WordBool; safecall;
    function Get_CanSlewAltAz: WordBool; safecall;
    function Get_CanSlewAltAzAsync: WordBool; safecall;
    function Get_CanSyncAltAz: WordBool; safecall;
    function Get_Altitude: Double; safecall;
    function Get_Azimuth: Double; safecall;
    function Get_ApertureDiameter: Double; safecall;
    function Get_ApertureArea: Double; safecall;
    function Get_FocalLength: Double; safecall;
    function Get_SiteElevation: Double; safecall;
    procedure Set_SiteElevation(Value: Double); safecall;
    function Get_TargetDeclination: Double; safecall;
    procedure Set_TargetDeclination(Value: Double); safecall;
    function Get_TargetRightAscension: Double; safecall;
    procedure Set_TargetRightAscension(Value: Double); safecall;
    function Get_GuideRateDeclination: Double; safecall;
    procedure Set_GuideRateDeclination(Value: Double); safecall;
    function Get_GuideRateRightAscension: Double; safecall;
    procedure Set_GuideRateRightAscension(Value: Double); safecall;
    function Get_SlewSettleTime: Smallint; safecall;
    procedure Set_SlewSettleTime(Value: Smallint); safecall;
    function Get_DoesRefraction: WordBool; safecall;
    procedure Set_DoesRefraction(Value: WordBool); safecall;
    function Get_IsPulseGuiding: WordBool; safecall;
    function Get_SideOfPier: Integer; safecall;
    procedure Set_SideOfPier(Value: Integer); safecall;
    procedure Connect; safecall;
    procedure Disconnect; safecall;
    procedure SetupDialog; safecall;
    procedure Dispose; safecall;
    function Action(const ActionName: WideString;
      const ActionParameters: WideString): WideString; safecall;
    procedure CommandBlind(const Command: WideString; Raw: WordBool); safecall;
    function CommandBool(const Command: WideString; Raw: WordBool)
      : WordBool; safecall;
    function CommandString(const Command: WideString; Raw: WordBool)
      : WideString; safecall;
    function AxisRates(Axis: Integer): IDispatch; safecall;
    function CanMoveAxis(Axis: Integer): WordBool; safecall;
    function DestinationSideOfPier(RightAscension: Double; Declination: Double)
      : Integer; safecall;
    procedure MoveAxis(Axis: Integer; Rate: Double); safecall;
    procedure PulseGuide(Direction: Integer; Duration: Integer); safecall;
    procedure AbortSlew; safecall;
    procedure FindHome; safecall;
    procedure Park; safecall;
    procedure Unpark; safecall;
    procedure SetPark; safecall;
    procedure SlewToAltAz(Azimuth: Double; Altitude: Double); safecall;
    procedure SlewToAltAzAsync(Azimuth: Double; Altitude: Double); safecall;
    procedure SlewToCoordinates(RightAscension: Double;
      Declination: Double); safecall;
    procedure SlewToCoordinatesAsync(RightAscension: Double;
      Declination: Double); safecall;
    procedure SlewToTarget; safecall;
    procedure SlewToTargetAsync; safecall;
    procedure SyncToAltAz(Azimuth: Double; Altitude: Double); safecall;
    procedure SyncToCoordinates(RightAscension: Double;
      Declination: Double); safecall;
    procedure SyncToTarget; safecall;
  public
    destructor Destroy; override;
  end;

  // inscrit le pilote dans le Chooser ASCOM lors du /regserver
  TTelescopeFactory = class(TAutoObjectFactory)
  public
    procedure UpdateRegistry(Register: Boolean); override;
  end;

implementation

uses
  Hardware,
  uCollections,
  Utils,
  VarGlobal,
  UnitCalcul;

procedure AscomError(const Msg: string; Code: HRESULT);
begin
  raise EOleSysError.Create(Msg, Code, 0);
end;

procedure NotImpl(const Member: string);
begin
  AscomError(Member + ' : non disponible', E_NOT_IMPL);
end;

destructor TTelescope.Destroy;
begin
  // client parti sans se deconnecter
  if FConnected then
    Mount.Connected := False;
  inherited;
end;

procedure TTelescope.CheckConnected;
begin
  if not FConnected then
    AscomError('Pilote non connecte', E_NOT_CONNECTED);
end;

function TTelescope.BuildDeviceState: IDispatch;
var
  L: TStateList;
begin
  L := TStateList.Create;
  Result := L as IDispatch;
  if not FConnected then
    Exit; // rien de connu : liste vide

  L.Add('RightAscension', Mount.RightAscension);
  L.Add('Declination', Mount.Declination);
  L.Add('SiderealTime', Mount.SiderealTime);
  L.Add('Tracking', Mount.Tracking);
  L.Add('Slewing', Mount.Slewing);
  L.Add('AtHome', False);
  L.Add('AtPark', Mount.AtPark);
  L.Add('UTCDate', Get_UTCDate);
  L.Add('TimeStamp', Now);
end;

function TTelescope.Action(const ActionName: WideString;
  const ActionParameters: WideString): WideString;
begin
  CheckConnected;
  if SameText(ActionName, 'PECCodeur') then
    Result := IntToStr(Mount.PECCodeur)
  else if SameText(ActionName, 'RawPositionAlphaInit_arcsecCodeurs') then
    Result := FloatToStr(Mount.RawPositionAlphaInit_arcsecCodeurs,
      TFormatSettings.Invariant)
  else if SameText(ActionName, 'RawPositionDeltaInit_arcsecCodeurs') then
    Result := FloatToStr(Mount.RawPositionDeltaInit_arcsecCodeurs,
      TFormatSettings.Invariant)
  else if SameText(ActionName, 'RawPositionAlpha_arcsecCodeurs') then
    Result := FloatToStr(Mount.RawPositionAlpha_arcsecCodeurs,
      TFormatSettings.Invariant)
  else if SameText(ActionName, 'RawPositionDelta_arcsecCodeurs') then
    Result := FloatToStr(Mount.RawPositionDelta_arcsecCodeurs,
      TFormatSettings.Invariant)
  else
    AscomError('Action non disponible : ' + ActionName, E_ACTION_NOT_IMPL);
end;

function TTelescope.AxisRates(Axis: Integer): IDispatch;
Const
  procName = 'AxisRates';
  NiveauLog = 0;
var
  R: TArray<TRateRange>;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  SetLength(R, 0);
  case Axis of
    0:
      begin
        if FreeSpeed then
        begin
          SetLength(R, 1);
          R[0].Minimum := 0; // une seule plage continue
          R[0].Maximum := Pas2Deg(VitesseMaxFreeSpeed, SpeedIntMCMT.Resol_AD);
        end
        else
        begin
          SetLength(R, 3); // trois vitesses fixes : plage reduite a un point
          R[0].Minimum := Pas2Deg(SpeedIntMCMT.V_Corr_P_AD,
            SpeedIntMCMT.Resol_AD);
          R[1].Minimum := Pas2Deg(SpeedIntMCMT.V_Point_L_AD,
            SpeedIntMCMT.Resol_AD);
          R[2].Minimum := Pas2Deg(SpeedIntMCMT.V_Point_R_AD,
            SpeedIntMCMT.Resol_AD);
          R[0].Maximum := R[0].Minimum;
          R[1].Maximum := R[1].Minimum;
          R[2].Maximum := R[2].Minimum;
        end;
      end;
    1:
      begin
        if FreeSpeed then
        begin
          SetLength(R, 1);
          R[0].Minimum := 0; // une seule plage continue
          R[0].Maximum := Pas2Deg(VitesseMaxFreeSpeed, SpeedIntMCMT.Resol_DEC);
        end
        else
        begin
          SetLength(R, 3); // trois vitesses fixes : plage reduite a un point
          R[0].Minimum := Pas2Deg(SpeedIntMCMT.V_Corr_P_DEC,
            SpeedIntMCMT.Resol_DEC);
          R[1].Minimum := Pas2Deg(SpeedIntMCMT.V_Point_L_DEC,
            SpeedIntMCMT.Resol_DEC);
          R[2].Minimum := Pas2Deg(SpeedIntMCMT.V_Point_R_DEC,
            SpeedIntMCMT.Resol_DEC);
          R[0].Maximum := R[0].Minimum;
          R[1].Maximum := R[1].Minimum;
          R[2].Maximum := R[2].Minimum;
        end;
      end;
  end;
  Result := TAxisRates.Create(R) as IDispatch;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.CanMoveAxis(Axis: Integer): WordBool;
Const
  procName = 'CanMoveAxis';
  NiveauLog = 0;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := (Axis = axisPrimary) or (Axis = axisSecondary);
  LogEndProc(procName + '-->' + BoolToStr(Result), 0);
end;

procedure TTelescope.CheckNotParked;
begin
  if fParked then
    AscomError('Telescope is parked', E_PARKED);
end;

procedure TTelescope.Connect;
begin
  Set_Connected(True);
end;

procedure TTelescope.Disconnect;
begin
  Set_Connected(False);
end;

function TTelescope.Get_AlignmentMode: Integer;
Const
  procName = 'Get_AlignmentMode';
  NiveauLog = 0;
begin
  LogEnterProc(procName, NiveauLog);
  if GerMountSetup.Monture_Allemande then
    Result := algGermanPolar
  else
    Result := algPolar;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_Altitude: Double;
Const
  procName = 'Get_Altitude';
  NiveauLog = 0;
Var
  Hauteur, Azimuth, AirMass: extended;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  CalculeAZAFromAlphaDelta(HourToRad(Mount.RightAscension),
    DegToRad(Mount.Declination), Lieu.Lat, Lieu.Long, Now + SpeedIntMCMT.GMT /
    24, Hauteur, Azimuth, AirMass);
  Result := RadToDeg(Hauteur);
  LogEndProc(procName + '-->' + FloatToStr(Result), NiveauLog);
end;

function TTelescope.Get_ApertureArea: Double;
Const
  procName = 'Get_ApertureArea';
  NiveauLog = 2;
begin
  LogEnterProc(procName, NiveauLog);
  NotImpl('ApertureArea');
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_ApertureDiameter: Double;
Const
  procName = 'Get_ApertureDiameter';
  NiveauLog = 0;
begin
  LogEnterProc(procName, NiveauLog);
  NotImpl('ApertureDiameter');
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_AtHome: WordBool;
Const
  procName = 'Get_AtHome';
  NiveauLog = 2;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := False;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_AtPark: WordBool;
Const
  procName = 'Get_AtPark';
  NiveauLog = 0;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := Mount.AtPark;
  LogEndProc(procName + '-->' + BoolToStr(Result), NiveauLog);
end;

function TTelescope.Get_Azimuth: Double;
Const
  procName = 'Get_Azimuth';
  NiveauLog = 0;
Var
  Hauteur, Azimuth, AirMass: extended;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  CalculeAZAFromAlphaDelta(HourToRad(Mount.RightAscension),
    DegToRad(Mount.Declination), Lieu.Lat, Lieu.Long, Now + SpeedIntMCMT.GMT /
    24, Hauteur, Azimuth, AirMass);
  Result := RadToDeg(Azimuth);
  LogEndProc(procName + '-->' + FloatToStr(Result), NiveauLog);
end;

function TTelescope.Get_CanFindHome: WordBool;
Const
  procName = 'Get_CanFindHome';
  NiveauLog = 1;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := False;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_CanPark: WordBool;
Const
  procName = 'Get_CanPark';
  NiveauLog = 1;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := True;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_CanPulseGuide: WordBool;
Const
  procName = 'Get_CanPulseGuide';
  NiveauLog = 1;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := True;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_CanSetDeclinationRate: WordBool;
Const
  procName = 'Get_CanSetDeclinationRate';
  NiveauLog = 1;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := True;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_CanSetGuideRates: WordBool;
Const
  procName = 'Get_CanSetGuideRates';
  NiveauLog = 1;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := False;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_CanSetPark: WordBool;
Const
  procName = 'Get_CanSetPark';
  NiveauLog = 1;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := True;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_CanSetPierSide: WordBool;
Const
  procName = 'Get_CanSetPierSide';
  NiveauLog = 1;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  if GerMountSetup.Monture_Allemande then
    Result := True
  else
    Result := False;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_CanSetRightAscensionRate: WordBool;
Const
  procName = 'Get_CanSetRightAscensionRate';
  NiveauLog = 1;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := True;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_CanSetTracking: WordBool;
Const
  procName = 'Get_CanSetTracking';
  NiveauLog = 1;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := True;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_CanSlew: WordBool;
Const
  procName = 'Get_CanSlew';
  NiveauLog = 1;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := True;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_CanSlewAltAz: WordBool;
Const
  procName = 'Get_CanSlewAltAz';
  NiveauLog = 1;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := False;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_CanSlewAltAzAsync: WordBool;
Const
  procName = 'Get_CanSlewAltAzAsync';
  NiveauLog = 1;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := False;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_CanSlewAsync: WordBool;
Const
  procName = 'Get_CanSlewAsync';
  NiveauLog = 1;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := True;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_CanSync: WordBool;
Const
  procName = 'Get_CanSync';
  NiveauLog = 1;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := True;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_CanSyncAltAz: WordBool;
Const
  procName = 'Get_CanSyncAltAz';
  NiveauLog = 1;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := False;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_CanUnpark: WordBool;
Const
  procName = 'Get_CanUnpark';
  NiveauLog = 1;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := True;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_Connected: WordBool;
begin
  Result := FConnected;
end;

function TTelescope.Get_Connecting: WordBool;
begin
  Result := False;
end;

function TTelescope.Get_Declination: Double;
Const
  procName = 'Get_Declination';
  NiveauLog = 0;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := Mount.Declination;
  LogEndProc(procName + '-->' + FloatToStr(Result), NiveauLog);
end;

function TTelescope.Get_DeclinationRate: Double;
Const
  procName = 'Get_DeclinationRate';
  NiveauLog = 0;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  if fTrackingDemande <> 0 then
    Result := 0
  else
    Result := Mount.DeclinationRate;
  LogEndProc(procName + ' ' + FloatToStr(Result), NiveauLog);
end;

function TTelescope.Get_Description: WideString;
Const
  procName = 'Get_Description';
  NiveauLog = 1;
begin
  LogEnterProc(procName, NiveauLog);
  Result := 'MCMT32_2021: system based on UNO32 cards or Teensy4 to managed microsteps motors of a telescope';
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_DeviceState: IDispatch;
Const
  procName = 'Get_DeviceState';
  NiveauLog = 0;
begin
  LogEnterProc(procName, NiveauLog);
  CheckConnected;
  Result := BuildDeviceState;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_DoesRefraction: WordBool;
begin
  NotImpl('DoesRefraction');
end;

function TTelescope.Get_DriverInfo: WideString;
Const
  procName = 'Get_DriverInfo';
  NiveauLog = 1;
begin
  LogEnterProc(procName, NiveauLog);
  Result := 'Driver ASCOM for ' + Version + ' copyright M.Meunier';
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_DriverVersion: WideString;
Const
  procName = 'Get_DriverVersion';
  NiveauLog = 1;
begin
  LogEnterProc(procName, NiveauLog);
  Result := '1.0';
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_EquatorialSystem: Integer;
Const
  procName = 'Get_EquatorialSystem';
  NiveauLog = 1;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := equLocalTopocentric;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_FocalLength: Double;
Const
  procName = 'Get_FocalLength';
  NiveauLog = 1;
begin
  LogEnterProc(procName, NiveauLog);
  NotImpl('FocalLength');
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_GuideRateDeclination: Double;
Const
  procName = 'Get_GuideRateDeclination';
  NiveauLog = 0;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := SpeedIntMCMT.V_Corr_P_DEC / SpeedIntMCMT.Resol_DEC * 360;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_GuideRateRightAscension: Double;
Const
  procName = 'Get_GuideRateRightAscension';
  NiveauLog = 0;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := (SpeedIntMCMT.V_Corr_P_AD - SpeedIntMCMT.V_Guidage_AD) /
    SpeedIntMCMT.Resol_AD * 360;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_InterfaceVersion: Smallint;
begin
  Result := 4;
end;

function TTelescope.Get_IsPulseGuiding: WordBool;
Const
  procName = 'Get_IsPulseGuiding';
  NiveauLog = 0;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := Mount.IsPulseGuiding;
  LogEndProc(procName + '-->' + BoolToStr(Result), NiveauLog);
end;

function TTelescope.Get_Name: WideString;
Const
  procName = 'Get_Name';
  NiveauLog = 1;
begin
  LogEnterProc(procName, NiveauLog);
  Result := Version;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_RightAscension: Double;
begin
  CheckConnected;
  Result := Mount.RightAscension;
end;

function TTelescope.Get_RightAscensionRate: Double;
Const
  procName = 'Get_RightAscensionRate';
  NiveauLog = 0;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  if fTrackingDemande <> 0 then
    Result := 0
  else
    Result := Mount.RightAscensionRate;
  LogEndProc(procName + ' ' + FloatToStr(Result), NiveauLog);
end;

function TTelescope.Get_SideOfPier: Integer;
Const
  procName = 'Get_SideOfPier';
  NiveauLog = 0;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  GerMountSetupSem.Enter;
  if GerMountSetup.TelescopeZenithOuest then
    Result := pierWest
  else
    Result := pierEast;
  GerMountSetupSem.leave;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_SiderealTime: Double;
begin
  CheckConnected;
  Result := Mount.SiderealTime;
end;

function TTelescope.Get_SiteElevation: Double;
Const
  procName = 'Get_SiteElevation';
  NiveauLog = 1;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := Lieu.Alt;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_SiteLatitude: Double;
Const
  procName = 'Get_SiteLatitude';
  NiveauLog = 1;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := RadDeg(Lieu.Lat);
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_SiteLongitude: Double;
Const
  procName = 'Get_SiteLongitude';
  NiveauLog = 1;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := -RadDeg(Lieu.Long);
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_Slewing: WordBool;
Const
  procName = 'Get_Slewing';
  NiveauLog = 0;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := Mount.Slewing;
  if Result then
    LogProc(procName, 'Slewing', NiveauLog)
  else
    LogProc(procName, 'Not Slewing', NiveauLog);
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_SlewSettleTime: Smallint;
Const
  procName = 'Get_SlewSettleTime';
  NiveauLog = 0;
begin
  LogEnterProc(procName, NiveauLog);
  Result := 0;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_SupportedActions: IDispatch;
var
  L: OleVariant;
begin
  L := CreateOleObject('System.Collections.ArrayList');
  L.Add('PECCodeur');
  L.Add('RawPositionAlphaInit_arcsecCodeurs');
  L.Add('RawPositionDeltaInit_arcsecCodeurs');
  L.Add('RawPositionAlpha_arcsecCodeurs');
  L.Add('RawPositionDelta_arcsecCodeurs');
  Result := IDispatch(L);
end;

function TTelescope.Get_TargetDeclination: Double;
Const
  procName = 'Get_TargetDeclination';
  NiveauLog = 0;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  if fTargetDecOK then
    Result := Mount.TargetDeclination
  else
    AscomError('InvalidOperationException', E_INVALID_OP);
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_TargetRightAscension: Double;
Const
  procName = 'Get_TargetRightAscension';
  NiveauLog = 0;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  if fTargetRaOK then
    Result := Mount.TargetRightAscension
  else
    AscomError('InvalidOperationException', E_INVALID_OP);
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_Tracking: WordBool;
begin
  CheckConnected;
  Result := Mount.Tracking;
end;

function TTelescope.Get_TrackingRate: Integer;
Const
  procName = 'Get_TrackingRate';
  NiveauLog = 0;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Result := fTrackingDemande;
  LogEndProc(procName, NiveauLog);
end;

function TTelescope.Get_TrackingRates: IDispatch;
begin
  Result := TTrackingRates.Create as IDispatch;
end;

function TTelescope.Get_UTCDate: TDateTime;
begin
  CheckConnected;
  Result := Mount.UTCDate;
end;

procedure TTelescope.AbortSlew;
Const
  procName = 'AbortSlew';
  NiveauLog = 0;
begin
  CheckConnected;
  CheckNotParked;
  LogEnterProc(procName, NiveauLog);
  if fParked then
    AscomError('Telescope is parked', E_DRIVER);
  Mount.AbortSlew;
  LogEndProc(procName, NiveauLog);
end;

procedure TTelescope.CommandBlind(const Command: WideString; Raw: WordBool);
begin
  NotImpl('CommandBlind');
end;

function TTelescope.CommandBool(const Command: WideString; Raw: WordBool)
  : WordBool;
begin
  NotImpl('CommandBool');
end;

function TTelescope.CommandString(const Command: WideString; Raw: WordBool)
  : WideString;
begin
  NotImpl('CommandString');
end;

procedure TTelescope.FindHome;
begin
  NotImpl('FindHome');
end;

procedure TTelescope.MoveAxis(Axis: Integer; Rate: Double);
Const
  procName = 'MoveAxis';
  NiveauLog = 0;
var
  VMini, Vmaxi, VAbs: Double;
  OK1, OK2, OK3: Boolean;
begin
  CheckConnected;
  CheckNotParked;
  LogEnterProc(procName, NiveauLog);
  LogProc(procName, format('Axe=%d Rate=%6.4f', [Axis, Rate]), NiveauLog);
  Mount.WriteToTrace(format('MoveAxis Axe=%d Rate=%6.4f', [Axis, Rate]));
  if (Axis = axisTertiary) then
    AscomError('not implemented', E_INVALID_VALUE);
  VAbs := Abs(Rate);
  if (FreeSpeed) then
  begin
    VMini := 0;
    Vmaxi := VitesseMax[Axis, 3];
    if VAbs > Vmaxi then
      AscomError('InvalidValueException', E_INVALID_VALUE);
  end
  else
  begin
    if VAbs <> 0 then
    begin
      OK1 := False;
      OK2 := False;
      OK3 := False;
      VMini := VitesseMin[Axis, 0];
      Vmaxi := VitesseMax[Axis, 0];
      if (VAbs > VMini * 0.995) and (VAbs < Vmaxi * 1.005) then
        OK1 := True;
      VMini := VitesseMin[Axis, 1];
      Vmaxi := VitesseMax[Axis, 1];
      if (VAbs > VMini * 0.995) and (VAbs < Vmaxi * 1.005) then
        OK2 := True;
      VMini := VitesseMin[Axis, 2];
      Vmaxi := VitesseMax[Axis, 2];
      if (VAbs > VMini * 0.995) and (VAbs < Vmaxi * 1.005) then
        OK3 := True;
      if not(OK1 or OK2 or OK3) then
        AscomError('InvalidValueException', E_INVALID_VALUE);
    end;
  end;
  Mount.MoveAxis(Axis, Rate);
  LogEndProc(procName, NiveauLog);
end;

procedure TTelescope.Park;
Const
  procName = 'Park';
  NiveauLog = 0;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Mount.Park;
  LogEndProc(procName, NiveauLog);
end;

procedure TTelescope.PulseGuide(Direction: Integer; Duration: Integer);
Const
  procName = 'PulseGuide';
  NiveauLog = 0;
begin
  CheckConnected;
  CheckNotParked;
  LogEnterProc(procName, NiveauLog);
  case Direction of
    guideNorth:
      Mount.PulseGuide(0, 0, 0, Duration);
    guideSouth:
      Mount.PulseGuide(0, 1, 0, Duration);
    guideEast:
      Mount.PulseGuide(0, 0, Duration, 0);
    guideWest:
      Mount.PulseGuide(1, 0, Duration, 0);
  end;
  LogEndProc(procName, NiveauLog);
end;

procedure TTelescope.Set_Connected(Value: WordBool);
begin
  if Value = FConnected then
    Exit;
  Mount.Connected := Value;
  FConnected := Value;
end;

procedure TTelescope.Set_DeclinationRate(Value: Double);
Const
  procName = 'Set_DeclinationRate';
  NiveauLog = 0;
begin
  CheckConnected;
  LogEnterProc(procName + ' ' + FloatToStr(Value), NiveauLog);
  if fTrackingDemande <> 0 then
    AscomError('InvalidOperationException', E_INVALID_OP);
  Mount.DeclinationRate := Value;
  LogEndProc(procName, NiveauLog);
end;

procedure TTelescope.Set_DoesRefraction(Value: WordBool);
begin
  NotImpl('DoesRefraction');
end;

procedure TTelescope.Set_GuideRateDeclination(Value: Double);
begin
  NotImpl('GuideRateDeclination');
end;

procedure TTelescope.Set_GuideRateRightAscension(Value: Double);
begin
  NotImpl('GuideRateRightAscension');
end;

procedure TTelescope.Set_RightAscensionRate(Value: Double);
Const
  procName = 'Set_RightAscensionRate';
  NiveauLog = 0;
begin
  CheckConnected;
  LogEnterProc(procName + FloatToStr(Value), NiveauLog);
  if FTrackingDemande <> 0 then
    AscomError('InvalidOperationException', E_INVALID_OP);
  Mount.RightAscensionRate := Value;
  LogEndProc(procName, NiveauLog);
end;

procedure TTelescope.Set_SideOfPier(Value: Integer);
begin
  NotImpl('SideOfPier');
end;

procedure TTelescope.Set_SiteElevation(Value: Double);
begin
  if (Value < -300) or (Value > 10000) then
    AscomError('SiteElevation out of range', E_INVALID_VALUE);
  Lieu.Alt := Value;
end;

procedure TTelescope.Set_SiteLatitude(Value: Double);
begin
  if (Value < -90) or (Value > 90) then
    AscomError('SiteLatitude out of range', E_INVALID_VALUE);
  Lieu.Lat := DegRad(Value);
end;

procedure TTelescope.Set_SiteLongitude(Value: Double);
begin
  if (Value < -180) or (Value > 180) then
    AscomError('SiteLongitude out of range', E_INVALID_VALUE);
  Lieu.Long := DegRad(-Value);
end;

procedure TTelescope.Set_SlewSettleTime(Value: Smallint);
begin
  NotImpl('SlewSettleTime');
end;

procedure TTelescope.Set_TargetDeclination(Value: Double);
begin
  CheckConnected;
  if (Value < -90) or (Value > 90) then
    AscomError('Declination out of [-90,90]', E_INVALID_VALUE);
  fTargetDeclination := Value;
  fTargetDecOK := True;
end;

procedure TTelescope.Set_TargetRightAscension(Value: Double);
begin
  CheckConnected;
  if (Value < 0) or (Value >= 24) then
    AscomError('Right ascension out of [0,24[', E_INVALID_VALUE);
  fTargetRightAscension := Value;
  fTargetRaOK := True;
end;

procedure TTelescope.Set_Tracking(Value: WordBool);
begin
  CheckConnected;
  if Value then
    CheckNotParked;
  Mount.Tracking := Value;
end;

procedure TTelescope.Set_TrackingRate(Value: Integer);
begin
  CheckConnected;
  if (Value < 0) or (Value > 3) then
    AscomError('Invalid tracking rate', E_INVALID_VALUE);
  if Value <> 0 then
  begin
    Mount.DeclinationRate := 0;
    Mount.RightAscensionRate := 0;
  end;
  fTrackingDemande := Value;
end;

procedure TTelescope.Set_UTCDate(Value: TDateTime);
begin
  NotImpl('UTCDate');
end;

procedure TTelescope.SetPark;
Const
  procName = 'SetPark';
  NiveauLog = 0;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Mount.SetPark;
  LogEndProc(procName, NiveauLog);
end;

procedure TTelescope.SetupDialog;
begin
  Mount.SetupDialog;
end;

procedure TTelescope.SlewToAltAz(Azimuth: Double; Altitude: Double); safecall;
begin
  NotImpl('SlewToAltAz');
end;

procedure TTelescope.SlewToAltAzAsync(Azimuth: Double;
  Altitude: Double); safecall;
begin
  NotImpl('SlewToAltAzAsync');
end;

procedure TTelescope.SlewToCoordinates(RightAscension, Declination: Double);
Const
  procName = 'SlewToCoordinates';
  NiveauLog = 0;
begin
  CheckConnected;
  CheckNotParked;
  LogEnterProc(procName, NiveauLog);
  Mount.SlewToCoordinates(RightAscension, Declination);
  LogEndProc(procName, NiveauLog);
end;

procedure TTelescope.SlewToCoordinatesAsync(RightAscension,
  Declination: Double);
Const
  procName = 'SlewToCoordinatesAsync';
  NiveauLog = 0;
begin
  CheckConnected;
  CheckNotParked;
  LogEnterProc(procName, NiveauLog);
  Mount.SlewToCoordinatesAsync(RightAscension, Declination);
  LogEndProc(procName, NiveauLog);
end;

procedure TTelescope.SlewToTarget;
Const
  procName = 'SlewToTarget';
  NiveauLog = 0;
begin
  CheckConnected;
  CheckNotParked;
  LogEnterProc(procName, NiveauLog);
  Mount.SlewToTarget;
  LogEndProc(procName, NiveauLog);
end;

procedure TTelescope.SlewToTargetAsync;
Const
  procName = 'SlewToTargetAsync';
  NiveauLog = 0;
begin
  CheckConnected;
  CheckNotParked;
  LogEnterProc(procName, NiveauLog);
  Mount.SlewToTargetAsync;
  LogEndProc(procName, NiveauLog);
end;

procedure TTelescope.SyncToAltAz(Azimuth: Double; Altitude: Double);
begin
  NotImpl('SyncToAltAz');
end;

procedure TTelescope.SyncToCoordinates(RightAscension: Double;
  Declination: Double);
Const
  procName = 'SyncToCoordinates';
  NiveauLog = 0;
begin
  CheckConnected;
  CheckNotParked;
  LogEnterProc(procName, NiveauLog);
  Mount.SyncToCoordinates(RightAscension, Declination);
  LogEndProc(procName, NiveauLog);
end;

procedure TTelescope.SyncToTarget;
Const
  procName = 'SyncToTarget';
  NiveauLog = 0;
begin
  CheckConnected;
  CheckNotParked;
  LogEnterProc(procName, NiveauLog);
  Mount.SyncToTarget;
  LogEndProc(procName, NiveauLog);
end;

procedure TTelescope.Unpark;
Const
  procName = 'Unpark';
  NiveauLog = 0;
begin
  CheckConnected;
  LogEnterProc(procName, NiveauLog);
  Mount.Unpark;
  LogEndProc(procName, NiveauLog);
end;

procedure TTelescope.Dispose;
begin
  // rien : la duree de vie est geree par COM
end;

function TTelescope.DestinationSideOfPier(RightAscension: Double;
  Declination: Double): Integer;
begin
  CheckConnected;
  Result := Integer(Mount.Get_DestinationSideOfPier(RightAscension,
    Declination));
end;

procedure TTelescopeFactory.UpdateRegistry(Register: Boolean);
var
  Profile: OleVariant;
begin
  if Register then
    inherited UpdateRegistry(Register);

  Profile := CreateOleObject('ASCOM.Utilities.Profile');
  Profile.DeviceType := 'Telescope';
  if Register then
    Profile.Register(ProgID, 'MCMT Telescope')
  else
    Profile.Unregister(ProgID);

  if not Register then
    inherited UpdateRegistry(Register);
end;

initialization

TTelescopeFactory.Create(ComServer, TTelescope, Class_Telescope,
  ciMultiInstance, tmApartment);
Version := 'MCMT32-2021';

end.
