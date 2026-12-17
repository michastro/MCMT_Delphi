unit MCMTTelescope_TLB;

// ************************************************************************ //
// AVERTISSEMENT
// -------
// Les types déclarés dans ce fichier ont été générés à partir de données lues
// depuis la bibliothèque de types. Si cette dernière (via une autre bibliothèque de types
// s'y référant) est explicitement ou indirectement ré-importée, ou la commande "Actualiser"
// de l'éditeur de bibliothèque de types est activée lors de la modification de la bibliothèque
// de types, le contenu de ce fichier sera régénéré et toutes les modifications
// manuellement apportées seront perdues.
// ************************************************************************ //

// $Rev: 98336 $
// Fichier généré le 16/12/2026 22:45:14 depuis la bibliothèque de types ci-dessous.

// ************************************************************************  //
// Biblio. types : D:\Astro\ASCOM\MCMT2021_Delphi\MCMTTelescope (1)
// LIBID : {49ADD8E9-8A46-53BE-BC8A-336235D9B8C9}
// LCID : 0
// Fichier d'aide :
// Chaîne d'aide :
// DepndLst :
//   (1) v2.0 stdole, (C:\Windows\SysWOW64\stdole2.tlb)
// SYS_KIND: SYS_WIN32
// ************************************************************************ //
{$TYPEDADDRESS OFF} // L'unité doit être compilée sans pointeur à type contrôlé.
{$WARN SYMBOL_PLATFORM OFF}
{$WRITEABLECONST ON}
{$VARPROPSETTER ON}
{$ALIGN 4}

interface

uses Winapi.Windows, System.Classes, System.Variants, System.Win.StdVCL, Vcl.Graphics, Vcl.OleServer, Winapi.ActiveX;

// *********************************************************************//
// GUIDS déclarés dans la bibliothèque de types. Préfixes utilisés:
//   Bibliothèques de types : LIBID_xxxx
//   CoClasses              : CLASS_xxxx
//   Interfaces DISP        : DIID_xxxx
//   Interfaces Non-DISP    : IID_xxxx
// *********************************************************************//
const
  // Versions mineure et majeure de la bibliothèque de types
  MCMTTelescopeMajorVersion = 1;
  MCMTTelescopeMinorVersion = 0;

  LIBID_MCMTTelescope: TGUID = '{49ADD8E9-8A46-53BE-BC8A-336235D9B8C9}';

  IID_ITelescope: TGUID = '{CDA86FA4-55DA-5506-923A-3382F72BFBEA}';
  IID_IStateValue: TGUID = '{89D93494-0CCF-5EC8-8BEA-ABD8AD5D7F45}';
  IID_IStateValueCollection: TGUID = '{AF5A8E4D-BC9B-51C3-8DA0-9797ED776979}';
  IID_IAxisRates: TGUID = '{CF947ACA-1D4E-5A84-806C-BBE4CC90DD45}';
  IID_IRate: TGUID = '{7B2E5C1A-3F4D-4A68-9E0B-5D1C8A6F2E93}';
  IID_ITrackingRates: TGUID = '{40FACD23-A495-5552-B272-9B82DD86D29C}';
  CLASS_Telescope: TGUID = '{387DF9EE-4A5F-5BE1-845A-0890BDCAE3E1}';

// *********************************************************************//
// Déclaration d'énumérations définies dans la bibliothèque de types
// *********************************************************************//
// Constantes pour enum DriveRates
type
  DriveRates = TOleEnum;
const
  driveSidereal = $00000000;
  driveLunar = $00000001;
  driveSolar = $00000002;
  driveKing = $00000003;

// Constantes pour enum TelescopeAxes
type
  TelescopeAxes = TOleEnum;
const
  axisPrimary = $00000000;
  axisSecondary = $00000001;
  axisTertiary = $00000002;

// Constantes pour enum GuideDirections
type
  GuideDirections = TOleEnum;
const
  guideNorth = $00000000;
  guideSouth = $00000001;
  guideEast = $00000002;
  GuideWest = $00000003;

// Constantes pour enum AlignmentModes
type
  AlignmentModes = TOleEnum;
const
  algAltaz = $00000000;
  algPolar = $00000001;
  algGermanPolar = $00000002;

// Constantes pour enum EquatorialCoordinateType
type
  EquatorialCoordinateType = TOleEnum;
const
  equOther = $00000000;
  equLocalTopocentric = $00000001;
  equJ2000 = $00000002;
  equJ2050 = $00000003;
  equB1950 = $00000004;

// Constantes pour enum PierSide
type
  PierSide = TOleEnum;
const
  pierEast = $00000000;
  pierWest = $00000001;
  pierUnknown = $FFFFFFFF;

type

// *********************************************************************//
// Déclaration Forward des types définis dans la bibliothèque de types
// *********************************************************************//
  ITelescope = interface;
  ITelescopeDisp = dispinterface;
  IStateValue = interface;
  IStateValueDisp = dispinterface;
  IStateValueCollection = interface;
  IStateValueCollectionDisp = dispinterface;
  IAxisRates = interface;
  IAxisRatesDisp = dispinterface;
  IRate = interface;
  IRateDisp = dispinterface;
  ITrackingRates = interface;
  ITrackingRatesDisp = dispinterface;

// *********************************************************************//
// Déclaration de CoClasses définies dans la bibliothèque de types
// (REMARQUE: On affecte chaque CoClasse à son Interface par défaut)
// *********************************************************************//
  Telescope = ITelescope;


// *********************************************************************//
// Interface :   ITelescope
// Indicateurs : (4416) Dual OleAutomation Dispatchable
// GUID :        {CDA86FA4-55DA-5506-923A-3382F72BFBEA}
// *********************************************************************//
  ITelescope = interface(IDispatch)
    ['{CDA86FA4-55DA-5506-923A-3382F72BFBEA}']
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
    function Action(const ActionName: WideString; const ActionParameters: WideString): WideString; safecall;
    procedure CommandBlind(const Command: WideString; Raw: WordBool); safecall;
    function CommandBool(const Command: WideString; Raw: WordBool): WordBool; safecall;
    function CommandString(const Command: WideString; Raw: WordBool): WideString; safecall;
    function AxisRates(Axis: Integer): IDispatch; safecall;
    function CanMoveAxis(Axis: Integer): WordBool; safecall;
    function DestinationSideOfPier(RightAscension: Double; Declination: Double): Integer; safecall;
    procedure MoveAxis(Axis: Integer; Rate: Double); safecall;
    procedure PulseGuide(Direction: Integer; Duration: Integer); safecall;
    procedure AbortSlew; safecall;
    procedure FindHome; safecall;
    procedure Park; safecall;
    procedure Unpark; safecall;
    procedure SetPark; safecall;
    procedure SlewToTarget; safecall;
    procedure SlewToTargetAsync; safecall;
    procedure SyncToTarget; safecall;
    procedure SlewToCoordinates(RightAscension: Double; Declination: Double); safecall;
    procedure SlewToCoordinatesAsync(RightAscension: Double; Declination: Double); safecall;
    procedure SyncToCoordinates(RightAscension: Double; Declination: Double); safecall;
    procedure SlewToAltAz(Azimuth: Double; Altitude: Double); safecall;
    procedure SlewToAltAzAsync(Azimuth: Double; Altitude: Double); safecall;
    procedure SyncToAltAz(Azimuth: Double; Altitude: Double); safecall;
    property Connected: WordBool read Get_Connected write Set_Connected;
    property Connecting: WordBool read Get_Connecting;
    property DeviceState: IDispatch read Get_DeviceState;
    property Name: WideString read Get_Name;
    property Description: WideString read Get_Description;
    property DriverInfo: WideString read Get_DriverInfo;
    property DriverVersion: WideString read Get_DriverVersion;
    property InterfaceVersion: Smallint read Get_InterfaceVersion;
    property SupportedActions: IDispatch read Get_SupportedActions;
    property RightAscension: Double read Get_RightAscension;
    property Declination: Double read Get_Declination;
    property SiderealTime: Double read Get_SiderealTime;
    property Tracking: WordBool read Get_Tracking write Set_Tracking;
    property UTCDate: TDateTime read Get_UTCDate write Set_UTCDate;
    property Slewing: WordBool read Get_Slewing;
    property AtHome: WordBool read Get_AtHome;
    property AtPark: WordBool read Get_AtPark;
    property EquatorialSystem: Integer read Get_EquatorialSystem;
    property AlignmentMode: Integer read Get_AlignmentMode;
    property SiteLatitude: Double read Get_SiteLatitude write Set_SiteLatitude;
    property SiteLongitude: Double read Get_SiteLongitude write Set_SiteLongitude;
    property TrackingRate: Integer read Get_TrackingRate write Set_TrackingRate;
    property TrackingRates: IDispatch read Get_TrackingRates;
    property RightAscensionRate: Double read Get_RightAscensionRate write Set_RightAscensionRate;
    property DeclinationRate: Double read Get_DeclinationRate write Set_DeclinationRate;
    property CanSetTracking: WordBool read Get_CanSetTracking;
    property CanFindHome: WordBool read Get_CanFindHome;
    property CanPark: WordBool read Get_CanPark;
    property CanPulseGuide: WordBool read Get_CanPulseGuide;
    property CanSetPark: WordBool read Get_CanSetPark;
    property CanSlew: WordBool read Get_CanSlew;
    property CanSlewAsync: WordBool read Get_CanSlewAsync;
    property CanSync: WordBool read Get_CanSync;
    property CanUnpark: WordBool read Get_CanUnpark;
    property CanSetDeclinationRate: WordBool read Get_CanSetDeclinationRate;
    property CanSetGuideRates: WordBool read Get_CanSetGuideRates;
    property CanSetPierSide: WordBool read Get_CanSetPierSide;
    property CanSetRightAscensionRate: WordBool read Get_CanSetRightAscensionRate;
    property CanSlewAltAz: WordBool read Get_CanSlewAltAz;
    property CanSlewAltAzAsync: WordBool read Get_CanSlewAltAzAsync;
    property CanSyncAltAz: WordBool read Get_CanSyncAltAz;
    property Altitude: Double read Get_Altitude;
    property Azimuth: Double read Get_Azimuth;
    property ApertureDiameter: Double read Get_ApertureDiameter;
    property ApertureArea: Double read Get_ApertureArea;
    property FocalLength: Double read Get_FocalLength;
    property SiteElevation: Double read Get_SiteElevation write Set_SiteElevation;
    property TargetDeclination: Double read Get_TargetDeclination write Set_TargetDeclination;
    property TargetRightAscension: Double read Get_TargetRightAscension write Set_TargetRightAscension;
    property GuideRateDeclination: Double read Get_GuideRateDeclination write Set_GuideRateDeclination;
    property GuideRateRightAscension: Double read Get_GuideRateRightAscension write Set_GuideRateRightAscension;
    property SlewSettleTime: Smallint read Get_SlewSettleTime write Set_SlewSettleTime;
    property DoesRefraction: WordBool read Get_DoesRefraction write Set_DoesRefraction;
    property IsPulseGuiding: WordBool read Get_IsPulseGuiding;
    property SideOfPier: Integer read Get_SideOfPier write Set_SideOfPier;
  end;

// *********************************************************************//
// DispIntf :    ITelescopeDisp
// Indicateurs : (4416) Dual OleAutomation Dispatchable
// GUID :        {CDA86FA4-55DA-5506-923A-3382F72BFBEA}
// *********************************************************************//
  ITelescopeDisp = dispinterface
    ['{CDA86FA4-55DA-5506-923A-3382F72BFBEA}']
    property Connected: WordBool dispid 101;
    property Connecting: WordBool readonly dispid 102;
    property DeviceState: IDispatch readonly dispid 103;
    property Name: WideString readonly dispid 104;
    property Description: WideString readonly dispid 105;
    property DriverInfo: WideString readonly dispid 106;
    property DriverVersion: WideString readonly dispid 107;
    property InterfaceVersion: Smallint readonly dispid 108;
    property SupportedActions: IDispatch readonly dispid 109;
    property RightAscension: Double readonly dispid 110;
    property Declination: Double readonly dispid 111;
    property SiderealTime: Double readonly dispid 112;
    property Tracking: WordBool dispid 113;
    property UTCDate: TDateTime dispid 114;
    property Slewing: WordBool readonly dispid 115;
    property AtHome: WordBool readonly dispid 116;
    property AtPark: WordBool readonly dispid 117;
    property EquatorialSystem: Integer readonly dispid 118;
    property AlignmentMode: Integer readonly dispid 119;
    property SiteLatitude: Double dispid 120;
    property SiteLongitude: Double dispid 121;
    property TrackingRate: Integer dispid 122;
    property TrackingRates: IDispatch readonly dispid 123;
    property RightAscensionRate: Double dispid 124;
    property DeclinationRate: Double dispid 125;
    property CanSetTracking: WordBool readonly dispid 126;
    property CanFindHome: WordBool readonly dispid 127;
    property CanPark: WordBool readonly dispid 128;
    property CanPulseGuide: WordBool readonly dispid 129;
    property CanSetPark: WordBool readonly dispid 130;
    property CanSlew: WordBool readonly dispid 131;
    property CanSlewAsync: WordBool readonly dispid 132;
    property CanSync: WordBool readonly dispid 133;
    property CanUnpark: WordBool readonly dispid 134;
    property CanSetDeclinationRate: WordBool readonly dispid 135;
    property CanSetGuideRates: WordBool readonly dispid 136;
    property CanSetPierSide: WordBool readonly dispid 137;
    property CanSetRightAscensionRate: WordBool readonly dispid 138;
    property CanSlewAltAz: WordBool readonly dispid 139;
    property CanSlewAltAzAsync: WordBool readonly dispid 140;
    property CanSyncAltAz: WordBool readonly dispid 141;
    property Altitude: Double readonly dispid 142;
    property Azimuth: Double readonly dispid 143;
    property ApertureDiameter: Double readonly dispid 144;
    property ApertureArea: Double readonly dispid 145;
    property FocalLength: Double readonly dispid 146;
    property SiteElevation: Double dispid 147;
    property TargetDeclination: Double dispid 148;
    property TargetRightAscension: Double dispid 149;
    property GuideRateDeclination: Double dispid 150;
    property GuideRateRightAscension: Double dispid 151;
    property SlewSettleTime: Smallint dispid 152;
    property DoesRefraction: WordBool dispid 153;
    property IsPulseGuiding: WordBool readonly dispid 154;
    property SideOfPier: Integer dispid 155;
    procedure Connect; dispid 156;
    procedure Disconnect; dispid 157;
    procedure SetupDialog; dispid 158;
    procedure Dispose; dispid 159;
    function Action(const ActionName: WideString; const ActionParameters: WideString): WideString; dispid 160;
    procedure CommandBlind(const Command: WideString; Raw: WordBool); dispid 161;
    function CommandBool(const Command: WideString; Raw: WordBool): WordBool; dispid 162;
    function CommandString(const Command: WideString; Raw: WordBool): WideString; dispid 163;
    function AxisRates(Axis: Integer): IDispatch; dispid 164;
    function CanMoveAxis(Axis: Integer): WordBool; dispid 165;
    function DestinationSideOfPier(RightAscension: Double; Declination: Double): Integer; dispid 166;
    procedure MoveAxis(Axis: Integer; Rate: Double); dispid 167;
    procedure PulseGuide(Direction: Integer; Duration: Integer); dispid 168;
    procedure AbortSlew; dispid 169;
    procedure FindHome; dispid 170;
    procedure Park; dispid 171;
    procedure Unpark; dispid 172;
    procedure SetPark; dispid 173;
    procedure SlewToTarget; dispid 174;
    procedure SlewToTargetAsync; dispid 175;
    procedure SyncToTarget; dispid 176;
    procedure SlewToCoordinates(RightAscension: Double; Declination: Double); dispid 177;
    procedure SlewToCoordinatesAsync(RightAscension: Double; Declination: Double); dispid 178;
    procedure SyncToCoordinates(RightAscension: Double; Declination: Double); dispid 179;
    procedure SlewToAltAz(Azimuth: Double; Altitude: Double); dispid 180;
    procedure SlewToAltAzAsync(Azimuth: Double; Altitude: Double); dispid 181;
    procedure SyncToAltAz(Azimuth: Double; Altitude: Double); dispid 182;
  end;

// *********************************************************************//
// Interface :   IStateValue
// Indicateurs : (4416) Dual OleAutomation Dispatchable
// GUID :        {89D93494-0CCF-5EC8-8BEA-ABD8AD5D7F45}
// *********************************************************************//
  IStateValue = interface(IDispatch)
    ['{89D93494-0CCF-5EC8-8BEA-ABD8AD5D7F45}']
    function Get_Name: WideString; safecall;
    function Get_Value: OleVariant; safecall;
    property Name: WideString read Get_Name;
    property Value: OleVariant read Get_Value;
  end;

// *********************************************************************//
// DispIntf :    IStateValueDisp
// Indicateurs : (4416) Dual OleAutomation Dispatchable
// GUID :        {89D93494-0CCF-5EC8-8BEA-ABD8AD5D7F45}
// *********************************************************************//
  IStateValueDisp = dispinterface
    ['{89D93494-0CCF-5EC8-8BEA-ABD8AD5D7F45}']
    property Name: WideString readonly dispid 1;
    property Value: OleVariant readonly dispid 0;
  end;

// *********************************************************************//
// Interface :   IStateValueCollection
// Indicateurs : (4416) Dual OleAutomation Dispatchable
// GUID :        {AF5A8E4D-BC9B-51C3-8DA0-9797ED776979}
// *********************************************************************//
  IStateValueCollection = interface(IDispatch)
    ['{AF5A8E4D-BC9B-51C3-8DA0-9797ED776979}']
    function Get_Item(Index: Integer): IDispatch; safecall;
    function Get_Count: Integer; safecall;
    function Get__NewEnum: IUnknown; safecall;
    property Item[Index: Integer]: IDispatch read Get_Item; default;
    property Count: Integer read Get_Count;
    property _NewEnum: IUnknown read Get__NewEnum;
  end;

// *********************************************************************//
// DispIntf :    IStateValueCollectionDisp
// Indicateurs : (4416) Dual OleAutomation Dispatchable
// GUID :        {AF5A8E4D-BC9B-51C3-8DA0-9797ED776979}
// *********************************************************************//
  IStateValueCollectionDisp = dispinterface
    ['{AF5A8E4D-BC9B-51C3-8DA0-9797ED776979}']
    property Item[Index: Integer]: IDispatch readonly dispid 0; default;
    property Count: Integer readonly dispid 1;
    property _NewEnum: IUnknown readonly dispid -4;
  end;

// *********************************************************************//
// Interface :   IAxisRates
// Indicateurs : (4416) Dual OleAutomation Dispatchable
// GUID :        {CF947ACA-1D4E-5A84-806C-BBE4CC90DD45}
// *********************************************************************//
  IAxisRates = interface(IDispatch)
    ['{CF947ACA-1D4E-5A84-806C-BBE4CC90DD45}']
    function Get_Item(Index: Integer): IDispatch; safecall;
    function Get_Count: Integer; safecall;
    function Get__NewEnum: IUnknown; safecall;
    procedure Dispose; safecall;
    property Item[Index: Integer]: IDispatch read Get_Item; default;
    property Count: Integer read Get_Count;
    property _NewEnum: IUnknown read Get__NewEnum;
  end;

// *********************************************************************//
// DispIntf :    IAxisRatesDisp
// Indicateurs : (4416) Dual OleAutomation Dispatchable
// GUID :        {CF947ACA-1D4E-5A84-806C-BBE4CC90DD45}
// *********************************************************************//
  IAxisRatesDisp = dispinterface
    ['{CF947ACA-1D4E-5A84-806C-BBE4CC90DD45}']
    property Item[Index: Integer]: IDispatch readonly dispid 0; default;
    property Count: Integer readonly dispid 1;
    property _NewEnum: IUnknown readonly dispid -4;
    procedure Dispose; dispid 2;
  end;

// *********************************************************************//
// Interface :   IRate
// Indicateurs : (4416) Dual OleAutomation Dispatchable
// GUID :        {7B2E5C1A-3F4D-4A68-9E0B-5D1C8A6F2E93}
// *********************************************************************//
  IRate = interface(IDispatch)
    ['{7B2E5C1A-3F4D-4A68-9E0B-5D1C8A6F2E93}']
    function Get_Minimum: Double; safecall;
    function Get_Maximum: Double; safecall;
    procedure Dispose; safecall;
    property Minimum: Double read Get_Minimum;
    property Maximum: Double read Get_Maximum;
  end;

// *********************************************************************//
// DispIntf :    IRateDisp
// Indicateurs : (4416) Dual OleAutomation Dispatchable
// GUID :        {7B2E5C1A-3F4D-4A68-9E0B-5D1C8A6F2E93}
// *********************************************************************//
  IRateDisp = dispinterface
    ['{7B2E5C1A-3F4D-4A68-9E0B-5D1C8A6F2E93}']
    property Minimum: Double readonly dispid 1;
    property Maximum: Double readonly dispid 2;
    procedure Dispose; dispid 3;
  end;

// *********************************************************************//
// Interface :   ITrackingRates
// Indicateurs : (4416) Dual OleAutomation Dispatchable
// GUID :        {40FACD23-A495-5552-B272-9B82DD86D29C}
// *********************************************************************//
  ITrackingRates = interface(IDispatch)
    ['{40FACD23-A495-5552-B272-9B82DD86D29C}']
    function Get_Item(Index: Integer): Integer; safecall;
    function Get_Count: Integer; safecall;
    function Get__NewEnum: IUnknown; safecall;
    procedure Dispose; safecall;
    property Item[Index: Integer]: Integer read Get_Item; default;
    property Count: Integer read Get_Count;
    property _NewEnum: IUnknown read Get__NewEnum;
  end;

// *********************************************************************//
// DispIntf :    ITrackingRatesDisp
// Indicateurs : (4416) Dual OleAutomation Dispatchable
// GUID :        {40FACD23-A495-5552-B272-9B82DD86D29C}
// *********************************************************************//
  ITrackingRatesDisp = dispinterface
    ['{40FACD23-A495-5552-B272-9B82DD86D29C}']
    property Item[Index: Integer]: Integer readonly dispid 0; default;
    property Count: Integer readonly dispid 1;
    property _NewEnum: IUnknown readonly dispid -4;
    procedure Dispose; dispid 2;
  end;

// *********************************************************************//
// La classe CoTelescope fournit une méthode Create et CreateRemote pour
// créer des instances de l'interface par défaut ITelescope exposée
// par la CoClasse Telescope. Les fonctions sont destinées à être utilisées par
// les clients désirant automatiser les objets CoClasse exposés par
// le serveur de cette bibliothèque de types.
// *********************************************************************//
  CoTelescope = class
    class function Create: ITelescope;
    class function CreateRemote(const MachineName: string): ITelescope;
  end;

implementation

uses System.Win.ComObj;

class function CoTelescope.Create: ITelescope;
begin
  Result := CreateComObject(CLASS_Telescope) as ITelescope;
end;

class function CoTelescope.CreateRemote(const MachineName: string): ITelescope;
begin
  Result := CreateRemoteComObject(MachineName, CLASS_Telescope) as ITelescope;
end;

end.

