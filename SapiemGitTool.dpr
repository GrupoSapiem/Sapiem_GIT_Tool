program SapiemGitTool;

{$R 'SapiemGitTool.res'}
{$R 'SapiemGitApp.res'}

uses
  System.SysUtils,
  System.IOUtils,
  FMX.Forms,
  FMX.Types,
  FMX.Styles,
  ThemeUnit in 'ThemeUnit.pas',
  MainUnit in 'MainUnit.pas',
  SettingsUnit in 'SettingsUnit.pas',
  GitRunner in 'GitRunner.pas',
  DialogsUnit in 'DialogsUnit.pas',
  ContextMenuUnit in 'ContextMenuUnit.pas';

var
  LMainForm: TMainForm;

function LoadAppStyle: Boolean;
var
  LStyle: string;
begin
  Result := False;
  LStyle := TPath.Combine(ExtractFilePath(ParamStr(0)), 'Sapiem.style');
  if TFile.Exists(LStyle) then
    Result := TStyleManager.SetStyleFromFile(LStyle);
end;

begin
  Application.Initialize;
  Application.Title := 'Sapiem GIT Tool';
  LoadAppStyle;
  Application.CreateForm(TMainForm, LMainForm);
  Application.Run;
end.
