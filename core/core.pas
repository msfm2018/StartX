unit core;

interface

uses
  shellapi, classes, winapi.windows, Graphics, SysUtils, messages, TLHelp32,
  Vcl.Imaging.pngimage, System.IniFiles, Registry, forms, Dwmapi, u_json,
  vcl.controls, ComObj, System.Generics.Collections, utils, ConfigurationForm,

  Winapi.PsAPI, System.SyncObjs, vcl.ExtCtrls, math, u_log;
const
  WM_disActive = WM_USER + 1;
  WM_SYSDATE_MESSAGE = WM_USER + 1030;
  WM_defaultStart_MESSAGE = WM_USER + 1031;
  WM_clipboard = WM_USER + 1041;

type
  _node = class(TImage)
  public
    key: string;
    id: Integer;
    _tip: string;
    file_path: string;

    original_size: TSize;
    center_point: TPoint;
  end;

  t_node_container = record
    count: Integer;
    Nodes: array of _node;
    is_configuring: Boolean;
    node_size: Integer;
    node_gap: Integer;
  end;

  t_utils = record
  public

    procedure SetTaskbarAutoHide(autoHide: Boolean);

    procedure CopyFileToFolder(const SourceFile, DestinationFolder: string);

  public
    procedure launch_app(const Path: string; param: string = '');

    procedure auto_run;
    procedure set_auto_run(Enabled: Boolean);
    function is_auto_run_enabled: Boolean;
    procedure init_background(img: TImage; obj: tform; src: string);
    function rate(a, b: double): Double;
    procedure SetClickThrough(form1:TForm;Enable: Boolean);

  end;

  t_core_class = class
  public
    json: TMySettings;
    utils: t_utils;
    nodes: t_node_container;
    ImageCache: TDictionary<string, timage>;  // New cache dictionary
  private
    object_map: TObjectDictionary<string, TObject>;
  public
    function find_object_by_name(const Name_: string): TObject;
  end;

type
  TFormPosition = (fpTop, fpBottom); // 定义枚举类型，包含顶部和底部

  TFormPositions = set of TFormPosition; // 定义一个集合类型，表示可以包含顶部、底部或二者

type
  MSLLHOOKSTRUCT = record
    pt: TPoint;  // 鼠标位置
    mouseData: DWORD;  // 鼠标按钮状态等
    flags: DWORD;  // 标志
    time: DWORD;  // 事件时间
    dwExtraInfo: ULONG_PTR;  // 附加信息
  end;

  PMSLLHOOKSTRUCT = ^MSLLHOOKSTRUCT;  // 指向 MSLLHOOKSTRUCT 的指针

const
  visible_height = 19;       // 代表可见高度
  top_snap_distance = 40;   // 吸附距离
  exptend = 60;

function BringWindowToFront(const WindowTitle: string): boolean;

procedure remove_json(Key: string);

procedure add_json(Key, image_file_name, FilePath, tool_tip: string; Is_path_valid: boolean; memory: TMemoryStream);



procedure EmptyRecycleBin;





procedure SetWindowCornerPreference(hWnd: hWnd);


var
  g_core: t_core_class;
  original_task_list: TStringList;
  task_list: TStringList;
  app_path: string;

implementation
 const
  DWMWA_WINDOW_CORNER_PREFERENCE = 33;
  DWMWCP_ROUND = 2;
const
  SPI_SETDESKWALLPAPER = $0014;
  SPI_GETDESKWALLPAPER = $0073;
  SPI_GETDESKPATTERN = $0020;
  SPI_SETDESKPATTERN = $0015;
  SPI_SETWORKAREA = $002F;
  SPI_GETWORKAREA = $0030;




procedure SetWindowCornerPreference(hWnd: hWnd);
var
  cornerPreference: Integer;
begin
  cornerPreference := DWMWCP_ROUND;  // 设置为圆角

  // 调用 DwmSetWindowAttribute API 设置窗口的角落偏好
  if DwmSetWindowAttribute(hWnd, DWMWA_WINDOW_CORNER_PREFERENCE, @cornerPreference, SizeOf(cornerPreference)) <> S_OK then
  begin

  end;
end;

//清空回收站
procedure EmptyRecycleBin;
begin

  SHEmptyRecycleBin(0, nil, SHERB_NOCONFIRMATION or SHERB_NOPROGRESSUI or SHERB_NOSOUND);
end;



procedure t_utils.CopyFileToFolder(const SourceFile, DestinationFolder: string);
var
  DestinationFile: string;
begin
  DestinationFile := IncludeTrailingPathDelimiter(DestinationFolder) + ExtractFileName(SourceFile);

  if SourceFile <> DestinationFile then
  begin
    if not CopyFile(PChar(SourceFile), PChar(DestinationFile), False) then
    begin
      RaiseLastOSError;  // 抛出最后一个操作系统错误
    end;
  end;
end;

function BringWindowToFront(const WindowTitle: string): boolean;
var
  hWnd: thandle;
begin
  result := false;
  hWnd := FindWindow(nil, PChar(WindowTitle));

  if hWnd <> 0 then
  begin
    if IsIconic(hWnd) then
    begin
      ShowWindow(hWnd, SW_RESTORE);
    end;
    SetForegroundWindow(hWnd);
    Result := True;
  end;
end;

procedure t_utils.auto_run;
begin
  set_auto_run(True);
end;
procedure t_utils.set_auto_run(Enabled: Boolean);
var
  Reg: TRegistry;
  RegisteredPath: string;
  CurrentPath: string;
begin
  CurrentPath := ExpandFileName(ParamStr(0));
  Reg := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    Reg.RootKey := HKEY_CURRENT_USER;
    if Enabled then
    begin
      if not Reg.OpenKey('SOFTWARE\Microsoft\Windows\CurrentVersion\Run', True) then
        raise Exception.Create('Unable to open the current-user startup registry key');
      Reg.WriteString('winbaros', CurrentPath);
    end
    else
    begin
      if not Reg.OpenKey('SOFTWARE\Microsoft\Windows\CurrentVersion\Run', False) then
        Exit;
      if Reg.ValueExists('winbaros') then
      begin
        RegisteredPath := Reg.ReadString('winbaros');
        if SameText(ExpandFileName(RegisteredPath), CurrentPath) then
          Reg.DeleteValue('winbaros');
      end;
    end;
  finally
    Reg.Free;
  end;
end;
function t_utils.is_auto_run_enabled: Boolean;
var
  Reg: TRegistry;
  RegisteredPath: string;
begin
  Result := False;
  Reg := TRegistry.Create(KEY_READ);
  try
    Reg.RootKey := HKEY_CURRENT_USER;
    if not Reg.OpenKeyReadOnly('SOFTWARE\Microsoft\Windows\CurrentVersion\Run') then
      Exit;
    if Reg.ValueExists('winbaros') then
    begin
      RegisteredPath := Reg.ReadString('winbaros');
      Result := SameText(ExpandFileName(RegisteredPath), ExpandFileName(ParamStr(0)));
    end;
  finally
    Reg.Free;
  end;
end;
procedure t_utils.SetTaskbarAutoHide(autoHide: Boolean);
var
  taskbar: hWnd;
  abd: APPBARDATA;
begin
  taskbar := FindWindow('Shell_TrayWnd', nil);
  if taskbar <> 0 then
  begin
    abd.cbSize := SizeOf(APPBARDATA);
//    abd.hWnd := taskbar;
    if autoHide then
      abd.lParam := ABS_AUTOHIDE
    else
      abd.lParam := ABS_ALWAYSONTOP;

    SHAppBarMessage(ABM_SETSTATE, abd);
  end;
end;

procedure t_utils.init_background(img: TImage; obj: tform; src: string);
begin
  img.Parent := obj;
  img.Align := alClient;
  img.Transparent := true;
  img.Stretch := true;
//  img.Anchors:=[akleft,akright];

  img.Picture.LoadFromFile(ExtractFilePath(ParamStr(0)) + 'img\' + src);
end;

procedure t_utils.launch_app(const Path: string; param: string = '');
var
  ShellResult: HINST;
begin
  if Path.Trim = '' then
    Exit;
  if param = '' then
  begin
    if Path.Contains('https') or Path.Contains('http') or
      Path.Contains('.html') or Path.Contains('.htm') then
      ShellResult := ShellExecute(Application.Handle, nil, PChar(Path), nil, nil, SW_SHOWNORMAL)
    else
      ShellResult := ShellExecute(0, 'open', PChar(Path), nil, nil, SW_SHOW);
  end
  else
    ShellResult := ShellExecute(0, 'open', PChar(Path), PChar(param), nil, SW_SHOWNORMAL);
  if NativeInt(ShellResult) <= 32 then
    LogMessage('ERROR', 'launch.shell',
      Format('ShellExecute failed for "%s" (code %d)', [Path, NativeInt(ShellResult)]));
end;
procedure t_utils.SetClickThrough(form1:TForm;Enable: Boolean);
const
  WS_EX_LAYERED = $00080000;
  LWA_COLORKEY = $00000001;
  LWA_ALPHA = $00000002;
var
  ExStyle: LongInt;
begin

  ExStyle := GetWindowLong(form1.Handle, GWL_EXSTYLE);

  if Enable then
  begin
    // 开启点击穿透（最关键的一行！）
    ExStyle := ExStyle or WS_EX_LAYERED or WS_EX_TRANSPARENT;
    SetWindowLong(form1.Handle, GWL_EXSTYLE, ExStyle);
    // 可选：配合半透明防止误触（推荐 1~5）
    SetLayeredWindowAttributes(form1.Handle, 0, 5, LWA_ALPHA);

    Form1.Color := $00202020; // Subtle Dark Gray
    Form1.Color := $00202020; // Subtle Dark Gray
    Form1.AlphaBlend := False; // 不要使用 AlphaBlend


  end
  else
  begin

    Form1.Color := $00202020; // Subtle Dark Gray
    Form1.Color := $00202020; // Subtle Dark Gray
    Form1.AlphaBlend := false; // 不要使用 AlphaBlend



    // 关闭穿透（恢复正常响应鼠标）
    ExStyle := ExStyle and not WS_EX_TRANSPARENT;
    SetWindowLong(form1.Handle, GWL_EXSTYLE, ExStyle);
    SetLayeredWindowAttributes(form1.Handle, 0, 255, LWA_ALPHA); // 完全不透明
  end;

end;


function t_utils.rate(a, b: double): Double;
begin
  result := Exp(-sqrt(a * a + b * b) / (63.82 * 5));
end;

function t_core_class.find_object_by_name(const Name_: string): TObject;
begin
  if object_map.TryGetValue(Name_, Result) then
    Exit(Result)
  else
    Result := nil;
end;
       // 添加数据的过程

procedure add_json(Key, image_file_name, FilePath, tool_tip: string; Is_path_valid: boolean; memory: TMemoryStream);
var
  SettingItem: TSettingItem;
  PreviousItem: TSettingItem;
  HadPreviousItem: Boolean;
begin
  HadPreviousItem := g_core.json.Settings.TryGetValue(Key, PreviousItem);
  SettingItem.image_file_name := image_file_name;
  SettingItem.FilePath := FilePath;
  SettingItem._tip := tool_tip;
  SettingItem.Is_path_valid := Is_path_valid;
  SettingItem.memory_image := memory;
  g_core.json.Settings.AddOrSetValue(Key, SettingItem);
  if not g_core.json.Order.Contains(Key) then
    g_core.json.Order.Add(Key);
  // Settings owns memory-backed launcher streams. Replacing a record releases
  // its previous stream, but never frees a stream reused by the caller.
  if HadPreviousItem and not PreviousItem.Is_path_valid and
    Assigned(PreviousItem.memory_image) and
    (PreviousItem.memory_image <> memory) then
  begin
    PreviousItem.memory_image.Free;
    PreviousItem.memory_image := nil;
  end;
end;

procedure remove_json(Key: string);
var
  SettingItem: TSettingItem;
  OrderIndex: Integer;
begin
  if g_core.json.Settings.ContainsKey(Key) then
  begin
    SettingItem := g_core.json.Settings[Key];
    if not SettingItem.Is_path_valid then
    begin
      if Assigned(SettingItem.memory_image) then
      begin
        SettingItem.memory_image.Free;
        SettingItem.memory_image := nil;
      end;
    end;
    g_core.json.Settings.Remove(Key);
    OrderIndex := g_core.json.Order.IndexOf(Key);
    if OrderIndex >= 0 then
      g_core.json.Order.Delete(OrderIndex);
  end;

end;

initialization
  g_core := t_core_class.Create;
  g_core.ImageCache := TDictionary<string, timage>.Create;
  app_path := ExtractFilePath(ParamStr(0));
  g_jsonobj := load_json_from_file(app_path + 'cfg.json');

  parse_json(g_jsonobj, g_core.json);

  // Apply only the preference explicitly stored in the user's configuration.
  // Legacy installations default to disabled instead of silently re-registering.
  try
    g_core.utils.set_auto_run(SameText(g_core.json.Config.autorun, 'true'));
  except
    on E: Exception do
    begin
      LogMessage('ERROR', 'startup.autorun', E.Message);
      MessageBox(0, PChar('Unable to update the startup preference: ' + E.Message),
        'StartX', MB_OK or MB_ICONWARNING);
    end;
  end;

  g_core.object_map := TObjectDictionary<string, TObject>.Create([doOwnsValues]);
  g_core.object_map.AddOrSetValue('cfgForm', TCfgForm.Create(nil));

  // Startup registration is controlled by the user's explicit preference.
  original_task_list := TStringList.Create;
  task_list := TStringList.Create;

  g_core.nodes.node_size := g_core.json.Config.nodesize;
  g_core.nodes.node_gap := Round(g_core.nodes.node_size / 40);


finalization
  var Key: string;
  var SettingItem: TSettingItem;

  // Release images owned by the cache.
  for Key in g_core.ImageCache.Keys do
    g_core.ImageCache[Key].Free;
  g_core.ImageCache.Free;

  // Release any in-memory images still owned by launcher settings.
  for Key in g_core.json.Settings.Keys do
  begin
    SettingItem := g_core.json.Settings[Key];
    if Assigned(SettingItem.memory_image) then
      SettingItem.memory_image.Free;
  end;
  g_core.json.Order.Free;
  g_core.json.Settings.Free;

  // TObjectDictionary owns the configuration form stored in object_map.
  g_core.object_map.Free;
  g_core.Free;

  original_task_list.Free;
  task_list.Free;
  g_jsonobj.Free;

end.

