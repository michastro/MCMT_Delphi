program MCMTTelescope;

uses
  Vcl.Forms,
  Main in 'Main.pas' {FormMain},
  Hardware in 'Hardware.pas',
  uCollections in 'uCollections.pas',
  Driver in 'Driver.pas',
  MCMTTelescope_TLB in 'MCMTTelescope_TLB.pas',
  VarGlobal in 'VarGlobal.pas',
  COMM in 'COMM.pas',
  Utils in 'Utils.pas',
  LEDUnit in 'LEDUnit.pas',
  UnitCalcul in 'UnitCalcul.pas',
  RADECtranfos in 'RADECtranfos.pas';

{$R *.TLB}
{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TFormMain, FormMain);
  Application.Run;
end.
