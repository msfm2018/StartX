unit InfoBarForm;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants,
  System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.ExtCtrls, Winapi.ShellAPI, Vcl.ComCtrls, ActiveX, shlobj, u_json, ImgPanel,
  System.Generics.Collections, ImgButton, System.JSON, comobj, Vcl.ImgList,     core,
  ConfigurationForm,
  u_log,
  Vcl.Menus, System.ImageList, utils, Vcl.StdCtrls;

type
  TActionMap = TDictionary<string, TProc>;

type
  TbottomForm = class(TForm)
    procedure FormShow(Sender: TObject);

    procedure LVexeinfoMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure wndproc(var Msg: tmessage); override;
  private
    FDestroying: Boolean;
    into_snap_windows: Boolean;
    ScaleFactor: double;
    FLastOwnerMonitor: HMONITOR;
    function OwnerWindowHandle: HWND;
    function OwnerWorkArea: TRect;
    function OwnerDpi: UINT;
    procedure snap_top_windows;

    procedure show_aapp(Path, FileName, f1, f2: string);
    procedure PanelDblClick(Sender: TObject);

  public
    destructor Destroy; override;
  end;

var
  bottomForm: TbottomForm;
  closebtn: TImgButton;
  resetbtn: TImgButton;
  oldcolor: tcolor;

var
  ActionMap: TActionMap;

var
  pnls: TList<TImgPanel>;

implementation

{$R *.dfm}



type
  TGetDpiForWindowFunc = function(hWnd: HWND): UINT; stdcall;

function GetWindowDpiCompat(const WindowHandle: HWND): UINT;
var
  User32Module: HMODULE;
  GetDpiForWindowFunc: TGetDpiForWindowFunc;
begin
  Result := 96;

  User32Module := Winapi.Windows.GetModuleHandle('user32.dll');
  if User32Module = 0 then
    Exit;
                GetDpiForWindowFunc :=
  TGetDpiForWindowFunc(
    Winapi.Windows.GetProcAddress(
      User32Module,
      'GetDpiForWindow'
    )
  );


  if Assigned(GetDpiForWindowFunc) then
  begin
    Result := GetDpiForWindowFunc(WindowHandle);
    if Result = 0 then
      Result := 96;
  end;
end;
         function GetMonitorHandleCompat(
  const WindowHandle: HWND
): HMONITOR;
var
  Monitor: Vcl.Forms.TMonitor;
begin
  Result := 0;

  Monitor := Screen.MonitorFromWindow(WindowHandle);

  if Assigned(Monitor) then
    Result := Monitor.Handle;
end;
function GetMonitorWorkArea(const WindowHandle: HWND): TRect;
var
  Monitor: Vcl.Forms.TMonitor;
begin
  Result := Rect(0, 0, Screen.Width, Screen.Height);

  Monitor := Screen.MonitorFromWindow(WindowHandle);

  if Assigned(Monitor) then
    Result := Monitor.WorkareaRect;
end;

function TbottomForm.OwnerWindowHandle: HWND;
begin
  Result := Handle;
  if Owner is TCustomForm then
    Result := TCustomForm(Owner).Handle;
end;

function TbottomForm.OwnerWorkArea: TRect;
begin
  Result := GetMonitorWorkArea(OwnerWindowHandle);
end;

function TbottomForm.OwnerDpi: UINT;
begin
  Result := GetWindowDpiCompat(OwnerWindowHandle);
end;

procedure sort_layout(hwnd: hwnd; uMsg, idEvent: UINT; dwTime: DWORD); stdcall;
var
  Form: TbottomForm;
begin
  // Timer callbacks are dispatched on the owning UI thread. Still guard the
  // global reference because the main form can explicitly destroy this child.
  Form := bottomForm;
  if Assigned(Form) and not Form.FDestroying and Form.HandleAllocated then
    Form.snap_top_windows();
end;

procedure TbottomForm.snap_top_windows();
var
  lp: TPoint;
  WorkArea: TRect;
  CurrentMonitor: HMONITOR;
begin
  if g_core.nodes.is_configuring then
    Exit;

  WorkArea := OwnerWorkArea;

  CurrentMonitor := GetMonitorHandleCompat(OwnerWindowHandle);
  if CurrentMonitor <> FLastOwnerMonitor then
  begin
    FLastOwnerMonitor := CurrentMonitor;
    Top := WorkArea.Top + ((WorkArea.Bottom - WorkArea.Top) - Height) div 2;
    if g_core.json.Config.layout = 'left' then
      Left := WorkArea.Left
    else
      Left := WorkArea.Right - Width;
  end;
  SetWindowPos(Handle, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE or SWP_NOSIZE);

  GetCursorPos(lp);
  if not PtInRect(BoundsRect, lp) and not into_snap_windows then
  begin
    into_snap_windows := True;
    if g_core.json.Config.layout = 'left' then
      Left := WorkArea.Left - Width + 4
    else if Left < WorkArea.Right - Width then
    begin
      Top := WorkArea.Top;
      Left := WorkArea.Right - Width + 40;
    end;
    into_snap_windows := False;
  end
  else if g_core.json.Config.layout = 'left' then
    Left := WorkArea.Left
  else
    Left := WorkArea.Right - Width;
end;
   procedure TbottomForm.wndproc(var Msg: TMessage);
var
  WorkArea: TRect;
  Panel: TImgPanel;
  ChildIndex: Integer;
  DpiX: UINT;
  Image: TImgButton;
begin
  case Msg.Msg of
    WM_DPICHANGED:
      begin
        DpiX := LOWORD(Msg.WParam);
        if DpiX = 0 then
          DpiX := OwnerDpi;
        ScaleFactor := DpiX / 96.0;

        FLastOwnerMonitor := GetMonitorHandleCompat(OwnerWindowHandle);
        Width := Round(70 * ScaleFactor);

        Height := Round(6 * ScaleFactor);
        for Panel in pnls do
        begin
          Panel.Height := Round(60 * ScaleFactor);
          for ChildIndex := 0 to Panel.ControlCount - 1 do
            if Panel.Controls[ChildIndex] is TImgButton then
            begin
              Image := TImgButton(Panel.Controls[ChildIndex]);
              Image.Width := Round(46 * ScaleFactor);
              Image.Height := Round(46 * ScaleFactor);
              Image.Left := (Panel.Width - Image.Width) div 2;
              Image.Top := (Panel.Height - Image.Height) div 2;
            end;
          Height := Height + Panel.Height;
        end;

        WorkArea := OwnerWorkArea;
        Top := WorkArea.Top + ((WorkArea.Bottom - WorkArea.Top) - Height) div 2;
        if g_core.json.Config.layout = 'left' then
          Left := WorkArea.Left
        else
          Left := WorkArea.Right - Width;
      end;
  else
    inherited;
  end;
end;

procedure TbottomForm.show_aapp(Path, FileName, f1, f2: string);
var
  Panel: TImgPanel;
  Image: TImgButton;
begin
  Panel := nil;
  try
    Panel := TImgPanel.Create(self);
    Panel.Parent := self;
    Panel.Align := alTop;
    Panel.Height := Round(60 * ScaleFactor);
    Panel.BevelOuter := bvNone;
    Panel.ParentColor := False;
    Panel.Color := $00E5E5E5;
    Panel.StyleElements := [seClient];
    Panel.extendA := FileName;
    Panel.extendB := Path;
    oldcolor := Panel.Color;

    Image := TImgButton.Create(Panel);
    Image.Parent := Panel;
    Image.Image.LoadFromFile(f1);
    Image.Image1.LoadFromFile(f2);
    Image.Width := Round(46 * ScaleFactor);
    Image.Height := Round(46 * ScaleFactor);

    Image.Name := FileName;
    Image.Cursor := crHandPoint;
    Image.Left := (Panel.Width - Image.Width) div 2;
    Image.Top := (Panel.Height - Image.Height) div 2;

    Image.OnClick := PanelDblClick;
    Panel.OnClick := PanelDblClick;

    pnls.Add(Panel);
  except
    on E: Exception do
    begin
      LogMessage('ERROR', 'infobar.panel', FileName + ': ' + E.Message);
      if Assigned(Panel) then
        Panel.Free;
    end;
  end;
end;

procedure TbottomForm.PanelDblClick(Sender: TObject);
var
  Identifier: string;
begin
  if Sender is TImgButton then
    Identifier := TImgButton(Sender).Name;

  if ActionMap.ContainsKey(Identifier) then
    ActionMap[Identifier]();
end;



destructor TbottomForm.Destroy;
begin
  FDestroying := True;
  if HandleAllocated then
    KillTimer(Handle, 10);
  if bottomForm = Self then
    bottomForm := nil;
  if Assigned(pnls) then
    pnls.Clear;
  inherited;
end;

procedure TbottomForm.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  if HandleAllocated then
    KillTimer(Handle, 10);
end;

procedure TbottomForm.FormShow(Sender: TObject);
var
  WorkArea: TRect;
begin
  ScaleFactor := OwnerDpi / 96.0;
  FLastOwnerMonitor := GetMonitorHandleCompat(OwnerWindowHandle);
  WorkArea := OwnerWorkArea;
  SetWindowCornerPreference(Handle);
  Width := Round(70 * ScaleFactor);
  caption := 'selfdefinestartmenu';

  DoubleBuffered := true;
  FDestroying := False;
  into_snap_windows := false;
  KillTimer(Handle, 10);
  SetTimer(Handle, 10, 100, @sort_layout);

  // Create action panels once per form instance; repeated Show calls reuse them.
  if pnls.Count = 0 then
  begin
    show_aapp(ExtractFilePath(ParamStr(0)) + '/imgapp/close_hover.png', '关机', ExtractFilePath(ParamStr(0)) + '/imgapp/close.png', ExtractFilePath(ParamStr(0)) + '/imgapp/close_hover.png');
    show_aapp(ExtractFilePath(ParamStr(0)) + '/imgapp/reset_hover.png', '重启', ExtractFilePath(ParamStr(0)) + '/imgapp/reset_hover.png', ExtractFilePath(ParamStr(0)) + '/imgapp/reset.png');
    show_aapp(ExtractFilePath(ParamStr(0)) + '/imgapp/icons8-esc-40.png', '退出', ExtractFilePath(ParamStr(0)) + '/imgapp/icons8-esc-100.png', ExtractFilePath(ParamStr(0)) + '/imgapp/icons8-esc-40.png');
    show_aapp(ExtractFilePath(ParamStr(0)) + '/imgapp/icons8-ergonomic-keyboard-100.png', '快捷', ExtractFilePath(ParamStr(0)) + '/imgapp/icons8-ergonomic-keyboard-100-hover.png', ExtractFilePath(ParamStr(0)) + '/imgapp/icons8-ergonomic-keyboard-100.png');
    show_aapp(ExtractFilePath(ParamStr(0)) + '/imgapp/cfg.png', '配置', ExtractFilePath(ParamStr(0)) + '/imgapp/icons8-settings-100.png', ExtractFilePath(ParamStr(0)) + '/imgapp/cfg.png');
    show_aapp(ExtractFilePath(ParamStr(0)) + '/imgapp/icons8-translation-64.png', '翻译', ExtractFilePath(ParamStr(0)) + '/imgapp/icons8-translation-64.png', ExtractFilePath(ParamStr(0)) + '/imgapp/icons8-google-translate-100.png');
  end;



 var TotalHeight := 6;
  for var p in pnls do
    TotalHeight := TotalHeight + p.Height;

  Height := TotalHeight;
  Top := WorkArea.Top + ((WorkArea.Bottom - WorkArea.Top) - Height) div 2;
  if g_core.json.Config.layout = 'left' then
    Left := WorkArea.Left
  else
    Left := WorkArea.Right - Width;
end;

procedure TbottomForm.LVexeinfoMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  ReleaseCapture;
  SendMessage(handle, WM_SYSCOMMAND, SC_MOVE + HTCaption, 0);
end;

initialization
  pnls := TList<TImgPanel>.Create;

  ActionMap := TActionMap.Create;
  ActionMap.Add('关机',
    procedure
    begin
      SystemShutdown(False);
    end);
  ActionMap.Add('重启',
    procedure
    begin
      SystemShutdown(True);
    end);
  ActionMap.Add('翻译',
    procedure
    begin
      g_core.utils.launch_app(g_core.json.Config.translator);
    end);
  ActionMap.Add('快捷',
    procedure
    var
      OpenDlg: TFileOpenDialog;
    begin
      OpenDlg := TFileOpenDialog.Create(nil);
      try
        if OpenDlg.Execute then
          set_json_value('config', 'shortcut', OpenDlg.FileName);
      finally
        OpenDlg.Free;
      end;
    end);
  ActionMap.Add('配置',
    procedure
    var
      vobj: TObject;
    begin
      vobj := g_core.find_object_by_name('cfgForm');
      g_core.nodes.is_configuring := true;
      SetWindowPos(TCfgForm(vobj).Handle, HWND_TOP, 0, 0, 0, 0, SWP_NOMOVE or SWP_NOSIZE);
      TCfgForm(vobj).Show;
    end);
  ActionMap.Add('退出',
    procedure
    begin
      Application.Terminate;
    end);


finalization
  FreeAndNil(ActionMap);
  FreeAndNil(pnls);

end.

