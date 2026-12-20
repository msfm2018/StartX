program StartX;

uses
  Forms,
  ShellAPI,
  SysUtils,
  windows,
  core in 'core\core.pas',
  event in 'core\event.pas',
  u_json in 'core\u_json.pas',
  u_log in 'core\u_log.pas',
  ApplicationMain in 'src\ApplicationMain.pas' {Form1},
  ConfigurationForm in 'src\ConfigurationForm.pas' {CfgForm},
  InfoBarForm in 'src\InfoBarForm.pas' {bottomForm},
  utils in 'core\utils.pas';

//  u_debug in 'core\u_debug.pas';

{$R *.res}



begin


  Application.Initialize;
  Application.MainFormOnTaskbar := true;

  Application.CreateForm(TForm1, Form1);
  Application.Run;




end.
