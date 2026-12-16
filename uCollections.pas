unit uCollections;

// Objets COM renvoyes par DeviceState, TrackingRates et AxisRates

interface

uses
  Winapi.Windows, Winapi.ActiveX, System.Classes, System.Variants,
  System.Win.ComObj, System.Win.ComServ, MCMTTelescope_TLB,sysutils;

type
  TStateValue = class(TAutoIntfObject, IStateValue)
  private
    FName: WideString;
    FValue: OleVariant;
  protected
    function Get_Name: WideString; safecall;
    function Get_Value: OleVariant; safecall;
  public
    constructor Create(const AName: WideString; const AValue: OleVariant);
  end;

  TStateList = class(TAutoIntfObject, IStateValueCollection)
  private
    FItems: IInterfaceList;
  protected
    function Get_Item(Index: Integer): IDispatch; safecall;
    function Get_Count: Integer; safecall;
    function Get__NewEnum: IUnknown; safecall;
  public
    constructor Create;
    procedure Add(const AName: WideString; const AValue: OleVariant);
  end;

  // suivi sideral seulement ; index a partir de 1
  TTrackingRates = class(TAutoIntfObject, ITrackingRates)
  protected
    function Get_Item(Index: Integer): Integer; safecall;
    function Get_Count: Integer; safecall;
    function Get__NewEnum: IUnknown; safecall;
    procedure Dispose; safecall;
  public
    constructor Create;
  end;

  TRateRange = record
    Minimum, Maximum: Double; // degres/seconde, valeurs positives
  end;

  TAxisRates = class(TAutoIntfObject, IAxisRates)
  private
    FRanges: TArray<TRateRange>;
  protected
    function Get_Item(Index: Integer): IDispatch; safecall;
    function Get_Count: Integer; safecall;
    function Get__NewEnum: IUnknown; safecall;
    procedure Dispose; safecall;
  public
    constructor Create(const ARanges: TArray<TRateRange>);
  end;

implementation

type
  TVariantEnum = class(TInterfacedObject, IEnumVARIANT)
  private
    FValues: TArray<OleVariant>;
    FPos: Integer;
  public
    constructor Create(const AValues: TArray<OleVariant>; APos: Integer);
    function Next(celt: LongWord; var rgvar: OleVariant;
      out pceltFetched: LongWord): HResult; stdcall;
    function Skip(celt: LongWord): HResult; stdcall;
    function Reset: HResult; stdcall;
    function Clone(out Enum: IEnumVARIANT): HResult; stdcall;
  end;

constructor TVariantEnum.Create(const AValues: TArray<OleVariant>; APos: Integer);
begin
  inherited Create;
  FValues := AValues;
  FPos := APos;
end;

function TVariantEnum.Next(celt: LongWord; var rgvar: OleVariant;
  out pceltFetched: LongWord): HResult;
type
  TVars = array[0..1023] of OleVariant;
var
  N: LongWord;
begin
  N := 0;
  while (N < celt) and (FPos < Length(FValues)) do
  begin
    TVars(Pointer(@rgvar)^)[N] := FValues[FPos];
    Inc(N);
    Inc(FPos);
  end;
  if @pceltFetched <> nil then
    pceltFetched := N;
  if N = celt then Result := S_OK else Result := S_FALSE;
end;

function TVariantEnum.Skip(celt: LongWord): HResult;
begin
  Inc(FPos, celt);
  if FPos <= Length(FValues) then Result := S_OK else Result := S_FALSE;
end;

function TVariantEnum.Reset: HResult;
begin
  FPos := 0;
  Result := S_OK;
end;

function TVariantEnum.Clone(out Enum: IEnumVARIANT): HResult;
begin
  Enum := TVariantEnum.Create(FValues, FPos);
  Result := S_OK;
end;

{TRate}
type
  // objet "Rate" ASCOM : proprietes Minimum et Maximum (liaison tardive)
  TRate = class(TInterfacedObject, IDispatch)
  private
    FMin, FMax: Double;
  public
    constructor Create(AMin, AMax: Double);
    function GetTypeInfoCount(out Count: Integer): HResult; stdcall;
    function GetTypeInfo(Index, LocaleID: Integer; out TypeInfo): HResult; stdcall;
    function GetIDsOfNames(const IID: TGUID; Names: Pointer;
      NameCount, LocaleID: Integer; DispIDs: Pointer): HResult; stdcall;
    function Invoke(DispID: Integer; const IID: TGUID; LocaleID: Integer;
      Flags: Word; var Params; VarResult, ExcepInfo, ArgErr: Pointer)
      : HResult; stdcall;
  end;

constructor TRate.Create(AMin, AMax: Double);
begin
  inherited Create;
  FMin := AMin;
  FMax := AMax;
end;

function TRate.GetTypeInfoCount(out Count: Integer): HResult;
begin
  Count := 0;
  Result := S_OK;
end;

function TRate.GetTypeInfo(Index, LocaleID: Integer; out TypeInfo): HResult;
begin
  Result := E_NOTIMPL;
end;

function TRate.GetIDsOfNames(const IID: TGUID; Names: Pointer;
  NameCount, LocaleID: Integer; DispIDs: Pointer): HResult;
var
  Nom: string;
  Ids: PIntegerArray;
begin
  Ids := DispIDs;
  Ids^[0] := DISPID_UNKNOWN;
  Nom := PWideChar(PPointerList(Names)^[0]);
  Result := S_OK;
  if SameText(Nom, 'Minimum') then
    Ids^[0] := 1
  else if SameText(Nom, 'Maximum') then
    Ids^[0] := 2
  else if SameText(Nom, 'Dispose') then
    Ids^[0] := 3
  else
    Result := DISP_E_UNKNOWNNAME;
end;

function TRate.Invoke(DispID: Integer; const IID: TGUID; LocaleID: Integer;
  Flags: Word; var Params; VarResult, ExcepInfo, ArgErr: Pointer): HResult;
begin
  Result := S_OK;
  case DispID of
    1: if VarResult <> nil then PVariant(VarResult)^ := FMin;
    2: if VarResult <> nil then PVariant(VarResult)^ := FMax;
    3: ; // Dispose : rien a faire
  else
    Result := DISP_E_MEMBERNOTFOUND;
  end;
end;

{ TStateValue }

constructor TStateValue.Create(const AName: WideString; const AValue: OleVariant);
begin
  inherited Create(ComServer.TypeLib, IStateValue);
  FName := AName;
  FValue := AValue;
end;

function TStateValue.Get_Name: WideString;
begin
  Result := FName;
end;

function TStateValue.Get_Value: OleVariant;
begin
  Result := FValue;
end;

{ TStateList }

constructor TStateList.Create;
begin
  inherited Create(ComServer.TypeLib, IStateValueCollection);
  FItems := TInterfaceList.Create;
end;

procedure TStateList.Add(const AName: WideString; const AValue: OleVariant);
var
  V: IStateValue;
begin
  V := TStateValue.Create(AName, AValue);
  FItems.Add(V);
end;

function TStateList.Get_Item(Index: Integer): IDispatch;
begin
  Result := FItems[Index] as IDispatch;
end;

function TStateList.Get_Count: Integer;
begin
  Result := FItems.Count;
end;

function TStateList.Get__NewEnum: IUnknown;
var
  Values: TArray<OleVariant>;
  I: Integer;
begin
  SetLength(Values, FItems.Count);
  for I := 0 to FItems.Count - 1 do
    Values[I] := FItems[I] as IDispatch;
  Result := TVariantEnum.Create(Values, 0) as IEnumVARIANT;
end;

{ TTrackingRates }

constructor TTrackingRates.Create;
begin
  inherited Create(ComServer.TypeLib, ITrackingRates);
end;

function TTrackingRates.Get_Item(Index: Integer): Integer;
begin
  if (Index > 4) or (Index<1) then
    raise EOleSysError.Create('Index hors limites', HRESULT($80040401), 0);
  Result := Index-1;   // driveSidereal,driveLunar,driveSolar,driveKinb
end;

function TTrackingRates.Get_Count: Integer;
begin
  Result := 4;
end;

function TTrackingRates.Get__NewEnum: IUnknown;
var
  Values: TArray<OleVariant>;
begin
  SetLength(Values, 1);
  Values[0] := Integer(0);
  Result := TVariantEnum.Create(Values, 0) as IEnumVARIANT;
end;

procedure TTrackingRates.Dispose;
begin
end;

{ TAxisRates }

constructor TAxisRates.Create(const ARanges: TArray<TRateRange>);
begin
  inherited Create(ComServer.TypeLib, IAxisRates);
  FRanges := ARanges;
end;

function TAxisRates.Get_Item(Index: Integer): IDispatch; // index a partir de 1
begin
  if (Index < 1) or (Index > Length(FRanges)) then
    raise EOleSysError.Create('Index hors limites', HRESULT($80040401), 0);
  Result := TRate.Create(FRanges[Index - 1].Minimum,
    FRanges[Index - 1].Maximum) as IDispatch;
end;

function TAxisRates.Get_Count: Integer;
begin
  Result := Length(FRanges);
end;

function TAxisRates.Get__NewEnum: IUnknown;
var
  V: TArray<OleVariant>;
  I: Integer;
begin
  SetLength(V, Length(FRanges));
  for I := 0 to High(FRanges) do
    V[I] := TRate.Create(FRanges[I].Minimum, FRanges[I].Maximum) as IDispatch;
  Result := TVariantEnum.Create(V, 0) as IEnumVARIANT;
end;

procedure TAxisRates.Dispose;
begin
end;
end.
