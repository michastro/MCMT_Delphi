program MCMTTelescope;

uses
  Vcl.Forms,
  Main in 'Main.pas' {Form2},
  Hardware in 'Hardware.pas',
  uCollections in 'uCollections.pas',
  Driver in 'Driver.pas',
  MCMTTelescope_TLB in 'MCMTTelescope_TLB.pas',
  VarGlobal in 'VarGlobal.pas',
  COMM in 'COMM.pas',
  Utils in 'Utils.pas',
  LEDUnit in 'LEDUnit.pas',
  UnitCalcul in 'UnitCalcul.pas',
  RADECtranfos in 'RADECtranfos.pas',
  Setup32 in 'Setup32.pas' {SetupTelescope},
  scan_mcmt in 'scan_mcmt.pas' {Form_scan_mcmt},
  FeuRouge in 'FeuRouge.pas' {Form_FeuRouge},
  FeuVert in 'FeuVert.pas' {Form_FeuVert};

{$R *.TLB}
{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TForm2, Form2);
  Application.CreateForm(TForm_FeuRouge, Form_FeuRouge);
  Application.CreateForm(TForm_FeuVert, Form_FeuVert);
  Application.Run;
end.
