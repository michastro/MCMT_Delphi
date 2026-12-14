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

function Range24(H: Double): Double;
begin
  Result := H - 24 * Int(H / 24);
  if Result < 0 then Result := Result + 24;
end;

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
begin
  exit    ;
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
