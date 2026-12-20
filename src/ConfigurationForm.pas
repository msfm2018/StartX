unit ConfigurationForm;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants, System.Math,
  System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Winapi.ShellAPI, Vcl.ComCtrls, Vcl.Grids, Vcl.ValEdit, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.Buttons, utils, u_json, System.IniFiles, Winapi.Dwmapi,
  Vcl.Imaging.pngimage, System.JSON, System.Generics.Collections, Vcl.Menus,
  ImgButton, winapi.UxTheme, ImgPanel, Vcl.Mask, System.Hash, System.ImageList,
  Vcl.ImgList, Vcl.Imaging.jpeg;

type
  TCfgForm = class(TForm)
    imgEdit1: TLabeledEdit;
    text_edit: TLabeledEdit;
    tip: TLabeledEdit;
    filedit: TLabeledEdit;
    ComboBox1: TComboBox;
    pinfo: TPanel;
    ScrollBox1: TScrollBox;
    pbottom: TPanel;
    CheckBox1: TCheckBox;
    CheckBoxAutoRun: TCheckBox;
    ListView1: TListView;
    pnl_right: TPanel;
    p1: TPanel;
    p2: TPanel;
    Image2: TImage;
    Button1: TButton;
    Button2: TButton;
    Label2: TLabel;
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure FormShow(Sender: TObject);
    procedure imgEdit1DblClick(Sender: TObject);
    procedure rbtxtClick(Sender: TObject);
    procedure rbimgClick(Sender: TObject);
    procedure fileditSubLabelDblClick(Sender: TObject);
    procedure FormMouseWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint; var Handled: Boolean);
    procedure ScrollBox1MouseEnter(Sender: TObject);
    procedure ScrollBox1MouseLeave(Sender: TObject);
    procedure CheckBox1Click(Sender: TObject);
    procedure CheckBoxAutoRunClick(Sender: TObject);
    procedure FormMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure ListView1DblClick(Sender: TObject);
    procedure ListView1KeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ListView1Resize(Sender: TObject);
    procedure btnorg_panelClick(Sender: TObject);
    procedure Image2MouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure Label2Click(Sender: TObject);
    procedure Button1Click(Sender: TObject);
    procedure Button2Click(Sender: TObject);
    procedure FormCreate(Sender: TObject);
  private
    file_map: TDictionary<string, string>;
    procedure AddFileInfoToJson(const Key, ImageFileName, FilePath, ToolTip: string);
    procedure CommitNewLauncher(const Key, ImageFileName, ImagePath, TargetPath, ToolTip: string);
    procedure ClearInputs;
    procedure RemoveSelectedLauncher;
    procedure PanelMouseEnter(Sender: TObject);
    procedure PanelMouseLeave(Sender: TObject);

    procedure PanelDblClick(Sender: TObject);
    procedure Buttoaction_translatoradd(Sender: TObject);
    procedure AdjustLastColumnWidth;
    procedure translateDblClick(Sender: TObject);
    procedure org_board_state;
    procedure EditSelectedLauncher;
    procedure SaveEditedLauncher;
    procedure CancelLauncherEdit;
    var
    FEditing: Boolean;
    FEditingKey: string;

  public
    destructor Destroy; override;
    var
    FShadowAlpha: Byte; // 阴影透明度 (0-255)
    FShadowColor: TColor; // 阴影颜色


    close1: TImgButton;
  end;

  TStartMenuApp = record
    Name: string;
    Path: string;
  end;

var
  xchange: Boolean = false;
  FRoundWindow: Boolean = true;
  FShadowForm: tform;

var
  App: TStartMenuApp;

const
  PANEL_HEIGHT = 60;
  ICON_SIZE = 32;

implementation

{$R *.dfm}

uses
  core, System.UITypes, ApplicationMain, u_log;
     // 悬浮变色按钮



function SaveAppIconAsPng(const FilePath: string): string;
var
  Icon: TIcon;
  Bitmap: TBitmap;
  Png: TPngImage;
begin
  Icon := TIcon.Create;
  Bitmap := TBitmap.Create;
  Png := TPngImage.Create;
  try
    // 获取应
    Icon.Handle := ExtractIcon(HInstance, PChar(FilePath), 0);
    // 将图标转换为位图
    Bitmap.Width := Icon.Width;
    Bitmap.Height := Icon.Height;
    Bitmap.Canvas.Draw(0, 0, Icon);

    // 将位图转换为 PNG
    Png.Assign(Bitmap);

    // 保存为 PNG 文件
    result := ExtractFilePath(ParamStr(0)) + 'img\' + ChangeFileExt(ExtractFileName(FilePath), '.png');
    Png.SaveToFile(result);

  finally
    Icon.Free;
    Bitmap.Free;
    Png.Free;
  end;
end;

procedure TCfgForm.PanelDblClick(Sender: TObject);
var
  Key1, TargetPath, Hash, ImagePath: string;
begin
  Key1 := SaveAppIconAsPng(TImgPanel(Sender).extendB);
  TargetPath := TImgPanel(Sender).extendB;
  if (Key1 = '') or (TargetPath = '') then
    Exit;

  ImagePath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) +
    'img\' + ExtractFileName(Key1);
  g_core.utils.CopyFileToFolder(Key1, ExtractFilePath(ParamStr(0)) + 'img');
  Hash := THashMD5.GetHashString(ExtractFileName(Key1));
  try
    CommitNewLauncher(Hash, ExtractFileName(Key1), ImagePath, TargetPath,
      TImgPanel(Sender).extendA);
    ClearInputs;
  except
    on E: Exception do
    begin
      LogMessage('ERROR', 'settings.launcher.add', E.Message);
      MessageDlg('添加启动项失败：' + E.Message, mtError, [mbOK], 0);
    end;
  end;
end;

procedure TCfgForm.translateDblClick(Sender: TObject);
begin
  if Sender is tlabel then
    TImgPanel(TLabel(Sender).Parent).OnDblClick(TLabel(Sender).Parent)
  else if Sender is TImage then
    TImgPanel(TImage(Sender).Parent).OnDblClick(TLabel(Sender).Parent);
end;

procedure TCfgForm.PanelMouseEnter(Sender: TObject);
begin
  (Sender as TImgPanel).color := $f5f5f5;

end;

procedure TCfgForm.PanelMouseLeave(Sender: TObject);
begin

  (Sender as TImgPanel).color := clBtnFace;

end;

procedure TCfgForm.Buttoaction_translatoradd(Sender: TObject);
var
  Key1, TargetPath, Hash, ImagePath: string;
  Utf8Text, AnsiPath: UTF8String;
begin
  try
    TargetPath := Trim(filedit.Text);
    if TargetPath = '' then
      raise Exception.Create('文件路径不能为空。');

    if CheckBox1.Checked then
    begin
      Key1 := Trim(imgEdit1.Text);
      if Key1 = '' then
        raise Exception.Create('请选择图标文件。');

      Key1 := ExtractFileName(Key1);
      Hash := THashMD5.GetHashString(Key1);
      if file_map.ContainsKey(Hash) or g_core.json.Settings.ContainsKey(Hash) then
        raise Exception.Create('该图标对应的启动项已经存在。');

      g_core.utils.CopyFileToFolder(Trim(imgEdit1.Text),
        ExtractFilePath(ParamStr(0)) + 'img');
      ImagePath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) +
        'img\' + Key1;
    end
    else
    begin
      if Trim(text_edit.Text) = '' then
        raise Exception.Create('文字图标内容不能为空。');

      ImagePath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) +
        'img\' + FormatDateTime('yyyymmddhhnnsszzz', Now) + '.png';
      Utf8Text := UTF8Encode(Trim(text_edit.Text));
      AnsiPath := UTF8Encode(ImagePath);
      if ComboBox1.Text = '图标样式1' then
        write_png_with_text(PAnsiChar(AnsiPath), PAnsiChar(Utf8Text), 2)
      else
        write_png_with_text(PAnsiChar(AnsiPath), PAnsiChar(Utf8Text), 1);
      Key1 := ExtractFileName(ImagePath);
    end;

    Hash := THashMD5.GetHashString(Key1);
    CommitNewLauncher(Hash, Key1, ImagePath, TargetPath, Trim(tip.Text));
    ClearInputs;
  except
    on E: Exception do
      MessageDlg('添加启动项失败：' + E.Message, mtError, [mbOK], 0);
  end;
end;

procedure TCfgForm.Button1Click(Sender: TObject);
begin
  if FEditing then
    SaveEditedLauncher
  else
    Buttoaction_translatoradd(self);
end;

procedure TCfgForm.Button2Click(Sender: TObject);
begin
  if FEditing then
    CancelLauncherEdit
  else
    EditSelectedLauncher;
end;

procedure TCfgForm.AddFileInfoToJson(const Key, ImageFileName, FilePath, ToolTip: string);
begin
  add_json(Key, ImageFileName, FilePath, ToolTip, True, nil);
end;

procedure TCfgForm.CommitNewLauncher(const Key, ImageFileName, ImagePath,
  TargetPath, ToolTip: string);
var
  NewImage: TImage;
  CachedImage: TImage;
  SettingsObj: TJSONObject;
  ListItem: TListItem;
  ModelTouched, JsonTouched, FileMapTouched, ListTouched: Boolean;
begin
  NewImage := nil;
  CachedImage := nil;
  ListItem := nil;
  ModelTouched := False;
  JsonTouched := False;
  FileMapTouched := False;
  ListTouched := False;

  if file_map.ContainsKey(Key) or g_core.json.Settings.ContainsKey(Key) then
    raise Exception.Create('该启动项已经存在。');

  try
    if not Assigned(g_jsonobj) or
      not (g_jsonobj.GetValue('settings') is TJSONObject) then
      raise Exception.Create('The launcher settings JSON section is missing');
    SettingsObj := TJSONObject(g_jsonobj.GetValue('settings'));

    // Always load the just-copied file. A cache entry may belong to a
    // previously deleted launcher that used the same filename.
    NewImage := TImage.Create(nil);
    NewImage.Picture.LoadFromFile(ImagePath);

    ModelTouched := True;
    AddFileInfoToJson(Key, ImageFileName, TargetPath, ToolTip);

    JsonTouched := True;
    add_or_update(SettingsObj, Key, ImageFileName, TargetPath, ToolTip);

    FileMapTouched := True;
    file_map.Add(Key, Format('%s,%s,%s',
      [ImageFileName, TargetPath, ToolTip]));

    ListItem := ListView1.Items.Add;
    ListTouched := True;
    ListItem.Caption := ImageFileName;
    ListItem.SubItems.Add(Trim(ToolTip));

    SaveJSONToFile(ExtractFilePath(ParamStr(0)) + 'cfg.json', g_jsonobj);

    // Node.Picture.Assign makes independent copies, so replacing the cache
    // object cannot invalidate already-created Dock nodes.
    if g_core.ImageCache.TryGetValue(ImageFileName, CachedImage) then
    begin
      g_core.ImageCache.Remove(ImageFileName);
      CachedImage.Free;
      CachedImage := nil;
    end;
    try
      g_core.ImageCache.Add(ImageFileName, NewImage);
      NewImage := nil;
    except
      on CacheError: Exception do
      begin
        FreeAndNil(NewImage);
        LogMessage('WARN', 'dock.image.cache',
          ImageFileName + ': ' + CacheError.Message);
      end;
    end;
  except
    on E: Exception do
    begin
      if ListTouched and Assigned(ListItem) then
        ListItem.Delete;
      FreeAndNil(NewImage);
      if FileMapTouched then
        file_map.Remove(Key);
      if JsonTouched then
        del_json_value('settings', Key);
      if ModelTouched then
        remove_json(Key);
      LogMessage('ERROR', 'settings.launcher.add', E.Message);
      raise;
    end;
  end;
end;

procedure TCfgForm.CheckBox1Click(Sender: TObject);
begin
  if CheckBox1.Checked then
  begin
    text_edit.Enabled := false;
    imgEdit1.Enabled := True;
  end
  else
  begin
    text_edit.Enabled := True;
    imgEdit1.Enabled := false;
  end;
end;

procedure TCfgForm.CheckBoxAutoRunClick(Sender: TObject);
var
  PreviousEnabled: Boolean;
  RollbackError: string;
begin
  PreviousEnabled := g_core.utils.is_auto_run_enabled;
  try
    g_core.utils.set_auto_run(CheckBoxAutoRun.Checked);
    g_core.json.Config.autorun := LowerCase(BoolToStr(CheckBoxAutoRun.Checked, True));
    set_json_value('config', 'autorun', g_core.json.Config.autorun);
    SaveJSONToFile(ExtractFilePath(ParamStr(0)) + 'cfg.json', g_jsonobj);
  except
    on E: Exception do
    begin
      LogMessage('ERROR', 'settings.autorun', E.Message);
      RollbackError := '';
      try
        g_core.utils.set_auto_run(PreviousEnabled);
      except
        on RollbackException: Exception do
          RollbackError := sLineBreak + '恢复原开机启动状态也失败：' + RollbackException.Message;
      end;

      g_core.json.Config.autorun := LowerCase(BoolToStr(PreviousEnabled, True));
      set_json_value('config', 'autorun', g_core.json.Config.autorun);
      CheckBoxAutoRun.Checked := PreviousEnabled;
      MessageDlg('无法保存开机启动设置。' + sLineBreak + E.Message +
        RollbackError, mtError, [mbOK], 0);
    end;
  end;
end;

procedure TCfgForm.ClearInputs;
begin
  imgEdit1.Text := '';
  text_edit.Text := '';
  tip.Text := '';
  filedit.Text := '';
  xchange := True;
end;

procedure TCfgForm.fileditSubLabelDblClick(Sender: TObject);
var
  OpenDlg: TFileOpenDialog;
begin
  OpenDlg := TFileOpenDialog.Create(nil);
  try
    if OpenDlg.Execute then
    begin
      filedit.Text := OpenDlg.FileName;
    end;
  finally
    OpenDlg.Free;
  end;
end;

destructor TCfgForm.Destroy;
begin
  FreeAndNil(file_map);
  FreeAndNil(close1);
  inherited;
end;

procedure TCfgForm.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  if FEditing then
    CancelLauncherEdit;
  // Refresh disk-backed icons when the settings window closes so replaced
  // image files are reflected in the next Dock layout.
  form1.nodeimgload;
  form1.node_rebuilder;
  FreeAndNil(close1);
  g_core.nodes.is_configuring := false;
  FreeAndNil(file_map);
end;

procedure EnableAcrylicOrMica(AHandle: HWND);
var
  accent: DWORD;
//  gradientColor: DWORD;
begin
  // Windows 11 Mica（优先）
  if (Win32MajorVersion >= 10) and (Win32BuildNumber >= 22000) then
  begin
    // Mica 效果（Win11 最佳）
    DwmSetWindowAttribute(AHandle, 38, PWideChar(2), SizeOf(Integer)); // DWMWA_SYSTEMBACKDROP_TYPE = 38
    Exit;
  end;

  // Windows 10 Acrylic（回退）
  accent := 2; // 2 = DWMA_USE_IMMERSIVE_DARK, 3 = Acrylic
  var gradientColor := $1E1E1E or ($99 shl 24); // ABGR 格式：99=60%透明，1E1E1E=深灰
  DwmSetWindowAttribute(AHandle, 19, @accent, SizeOf(accent));        // DWMWA_USE_IMMERSIVE_DARK
  DwmSetWindowAttribute(AHandle, 20, @gradientColor, SizeOf(gradientColor)); // DWMWA_BORDER_COLOR 等其实是 Acrylic
end;

procedure TCfgForm.FormCreate(Sender: TObject);
begin
  KeyPreview := True;
  BorderStyle := bsNone;           // 必须先去掉边框
  EnableAcrylicOrMica(Handle);     // 一行搞定毛玻璃






end;

procedure TCfgForm.FormMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  ReleaseCapture;
  SendMessage(handle, WM_SYSCOMMAND, SC_MOVE + HTCaption, 0);
end;

procedure TCfgForm.FormMouseWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint; var Handled: Boolean);
begin
  if WheelDelta < 0 then
    ScrollBox1.Perform(WM_VSCROLL, SB_LINEDOWN, 0)
  else
    ScrollBox1.Perform(WM_VSCROLL, SB_LINEUP, 0);
  if ActiveControl is TComboBox then
    if not TComboBox(ActiveControl).DroppedDown then
      Handled := True;
end;

procedure TCfgForm.AdjustLastColumnWidth;
var
  TotalWidth: Integer;
  ColCount: Integer;
  UsedWidth: Integer;
begin
  // 获取 ListView 的总宽度
  TotalWidth := ListView1.ClientWidth;

  // 获取列数（假设 ListView 至少有两列）
  ColCount := ListView1.Columns.Count;

  if ColCount > 1 then
  begin
    // 计算除最后一列外所有列的宽度
    UsedWidth := 360;

    ListView1.Columns[0].Width := UsedWidth;
    // 设置最后一列的宽度为剩余的空间
    ListView1.Columns[ColCount - 1].Width := TotalWidth - UsedWidth;
  end;
end;

procedure TCfgForm.btnorg_panelClick(Sender: TObject);
begin
  org_board_state();
end;

procedure TCfgForm.org_board_state;
begin
  p1.Visible := false;

  pbottom.Visible := true;
end;

procedure TCfgForm.Label2Click(Sender: TObject);
begin
  close();
end;

procedure TCfgForm.FormShow(Sender: TObject);
var
  v: TSettingItem;
  tmp_key: string;
begin
  // Reopening the settings window must restore the normal interactive state,
  // even if it was closed while an edit session was active.
  FEditing := False;
  FEditingKey := '';
  Button1.Caption := '添加';
  Button2.Caption := '编辑所选';
  CheckBox1.Enabled := True;
  ListView1.Enabled := True;
  ComboBox1.Enabled := True;
  imgEdit1.Enabled := CheckBox1.Checked;
  text_edit.Enabled := not CheckBox1.Checked;

  ListView1.Items.Clear;

  // 设置 ListView 的列
  ListView1.Columns.Clear;
  ListView1.Columns.Add;  // 第一列：文件名
  ListView1.Columns.Add;  // 第二列：工具提示







  AdjustLastColumnWidth();

  EnableNonClientDpiScaling(Handle);

  filedit.Text := '';
  CheckBoxAutoRun.Checked := g_core.utils.is_auto_run_enabled;
  g_core.json.Config.autorun := LowerCase(BoolToStr(CheckBoxAutoRun.Checked, True));
  set_json_value('config', 'autorun', g_core.json.Config.autorun);
  // FormShow can run more than once when the settings window is reused.
  FreeAndNil(file_map);
  file_map := TDictionary<string, string>.Create;

  for tmp_key in g_core.json.Order do
  begin

    if g_core.json.Settings.TryGetValue(tmp_key, v) then
      if (v.Is_path_valid) then
      begin
        file_map.TryAdd(tmp_key, v.image_file_name + ',' + v.FilePath + ',' + v._tip);

        with ListView1.Items.Add do
        begin
          Caption := v.image_file_name; // 文件名
          SubItems.Add(v._tip);      // 工具提示
        end;
      end;
  end;

  xchange := false;

  text_edit.Text := '';
  tip.Text := '无';
  imgEdit1.Text := '';

  SetWindowCornerPreference(Handle);

  org_board_state();
end;

procedure TCfgForm.Image2MouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  ReleaseCapture;
  Perform(WM_SysCommand, $F008, 0);
end;

procedure TCfgForm.imgEdit1DblClick(Sender: TObject);
var
  OpenDlg: TFileOpenDialog;
  FileType: TFileTypeItem;
begin
  SendToBack();
  OpenDlg := TFileOpenDialog.Create(nil);
  FileType := OpenDlg.FileTypes.Add();
  OpenDlg.Title := '选择 PNG 文件';
  FileType.DisplayName := 'PNG';
  FileType.FileMask := '*.png*';
  OpenDlg.DefaultFolder := GetCurrentDir; // 设置默认文件夹


  OpenDlg.DefaultExtension := 'png'; // 设置默认扩展名

  try
    if OpenDlg.Execute then
    begin
      ImgEdit1.Text := OpenDlg.FileName;
    end;

  finally
    OpenDlg.Free;
    BringToFront;
  end;
end;

procedure TCfgForm.ListView1DblClick(Sender: TObject);
begin
  RemoveSelectedLauncher;
end;

procedure TCfgForm.ListView1KeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_DELETE then
  begin
    RemoveSelectedLauncher;
    Key := 0;
  end;
end;

procedure TCfgForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Close;
    Key := 0;
  end;
end;

procedure TCfgForm.EditSelectedLauncher;
var
  SelectedItem: TListItem;
  Hash: string;
  SettingItem: TSettingItem;
begin
  SelectedItem := ListView1.Selected;
  if SelectedItem = nil then
  begin
    MessageDlg('请先选择要编辑的启动项。', mtInformation, [mbOK], 0);
    Exit;
  end;

  Hash := THashMD5.GetHashString(SelectedItem.Caption);
  if not g_core.json.Settings.TryGetValue(Hash, SettingItem) then
  begin
    MessageDlg('无法读取所选启动项，配置未更改。', mtWarning, [mbOK], 0);
    Exit;
  end;

  FEditingKey := Hash;
  FEditing := True;
  filedit.Text := SettingItem.FilePath;
  tip.Text := SettingItem._tip;

  // Editing changes only the target and tooltip. Keep the existing icon and key stable.
  CheckBox1.Enabled := False;
  imgEdit1.Enabled := False;
  text_edit.Enabled := False;
  ComboBox1.Enabled := False;
  Button1.Caption := '保存修改';
  Button2.Caption := '取消编辑';
  ListView1.Enabled := False;
  filedit.SetFocus;
end;

procedure TCfgForm.SaveEditedLauncher;
var
  OldItem, NewItem: TSettingItem;
  SettingsObj: TJSONObject;
  ListItem: TListItem;
  OldFileMapValue: string;
  NewPath, NewTip: string;
begin
  if not FEditing or (FEditingKey = '') then
    Exit;

  if not g_core.json.Settings.TryGetValue(FEditingKey, OldItem) then
  begin
    MessageDlg('原启动项已不存在，无法保存修改。', mtWarning, [mbOK], 0);
    CancelLauncherEdit;
    Exit;
  end;

  NewPath := Trim(filedit.Text);
  NewTip := Trim(tip.Text);
  if NewPath = '' then
  begin
    MessageDlg('文件路径不能为空。', mtWarning, [mbOK], 0);
    filedit.SetFocus;
    Exit;
  end;

  if not file_map.TryGetValue(FEditingKey, OldFileMapValue) then
  begin
    MessageDlg('无法定位启动项缓存，配置未更改。', mtWarning, [mbOK], 0);
    Exit;
  end;

  NewItem := OldItem;
  NewItem.FilePath := NewPath;
  NewItem._tip := NewTip;
  SettingsObj := nil;
  try
    if not Assigned(g_jsonobj) or
      not (g_jsonobj.GetValue('settings') is TJSONObject) then
      raise Exception.Create('The launcher settings JSON section is missing');
    SettingsObj := TJSONObject(g_jsonobj.GetValue('settings'));
    g_core.json.Settings.AddOrSetValue(FEditingKey, NewItem);
    if Assigned(SettingsObj) then
      add_or_update(SettingsObj, FEditingKey, NewItem.image_file_name,
        NewItem.FilePath, NewItem._tip);
    file_map.AddOrSetValue(FEditingKey,
      Format('%s,%s,%s', [NewItem.image_file_name, NewItem.FilePath, NewItem._tip]));
    SaveJSONToFile(ExtractFilePath(ParamStr(0)) + 'cfg.json', g_jsonobj);
  except
    on E: Exception do
    begin
      g_core.json.Settings.AddOrSetValue(FEditingKey, OldItem);
      if Assigned(SettingsObj) then
        add_or_update(SettingsObj, FEditingKey, OldItem.image_file_name,
          OldItem.FilePath, OldItem._tip);
      file_map.AddOrSetValue(FEditingKey, OldFileMapValue);
      LogMessage('ERROR', 'settings.launcher.edit', E.Message);
      MessageDlg('保存启动项失败，已尝试恢复原配置。' + sLineBreak + E.Message,
        mtError, [mbOK], 0);
      Exit;
    end;
  end;

  ListItem := ListView1.Selected;
  if Assigned(ListItem) then
    if ListItem.SubItems.Count > 0 then
      ListItem.SubItems[0] := NewItem._tip;
  CancelLauncherEdit;
end;

procedure TCfgForm.CancelLauncherEdit;
begin
  FEditing := False;
  FEditingKey := '';
  CheckBox1.Enabled := True;
  ListView1.Enabled := True;
  imgEdit1.Enabled := CheckBox1.Checked;
  text_edit.Enabled := not CheckBox1.Checked;
  ComboBox1.Enabled := True;
  Button1.Caption := '添加';
  Button2.Caption := '编辑所选';
  filedit.Text := '';
  tip.Text := '无';
  imgEdit1.Text := '';
  text_edit.Text := '';
end;

procedure TCfgForm.RemoveSelectedLauncher;
var
  SelectedItem: TListItem;
  Hash: string;
  SettingItem: TSettingItem;
  OtherItem: TSettingItem;
  OtherKey: string;
  ImageStillUsed: Boolean;
  CachedImage: TImage;
  ItemIndex: Integer;
  SettingsObj: TJSONObject;
begin
  SelectedItem := ListView1.Selected;
  if SelectedItem = nil then
    Exit;

  if MessageDlg('确定删除选中的启动项吗？', mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;

  Hash := THashMD5.GetHashString(SelectedItem.Caption);
  if not file_map.ContainsKey(Hash) or
    not g_core.json.Settings.TryGetValue(Hash, SettingItem) then
  begin
    MessageDlg('无法定位该启动项，配置未更改。', mtWarning, [mbOK], 0);
    Exit;
  end;

  ItemIndex := g_core.json.Order.IndexOf(Hash);
  SettingsObj := nil;
  try
    if not Assigned(g_jsonobj) or
      not (g_jsonobj.GetValue('settings') is TJSONObject) then
      raise Exception.Create('The launcher settings JSON section is missing');
    SettingsObj := TJSONObject(g_jsonobj.GetValue('settings'));

    // Remove the record without freeing memory_image until disk persistence succeeds.
  //  if not g_core.json.Settings.Remove(Hash) then
    //  raise Exception.Create('Unable to remove the launcher from the settings model');

      if not g_core.json.Settings.ContainsKey(Hash) then
  raise Exception.Create('Unable to locate the launcher in the settings model');

g_core.json.Settings.Remove(Hash);

    if ItemIndex >= 0 then
      g_core.json.Order.Delete(ItemIndex);
    del_json_value('settings', Hash);
    SaveJSONToFile(ExtractFilePath(ParamStr(0)) + 'cfg.json', g_jsonobj);
  except
    on E: Exception do
    begin
      g_core.json.Settings.AddOrSetValue(Hash, SettingItem);
      if (ItemIndex >= 0) and not g_core.json.Order.Contains(Hash) then
        g_core.json.Order.Insert(Min(ItemIndex, g_core.json.Order.Count), Hash);
      if Assigned(SettingsObj) then
        add_or_update(SettingsObj, Hash, SettingItem.image_file_name,
          SettingItem.FilePath, SettingItem._tip);
      LogMessage('ERROR', 'settings.launcher.delete', E.Message);
      MessageDlg('删除启动项失败，已尝试恢复原配置。' + sLineBreak + E.Message,
        mtError, [mbOK], 0);
      Exit;
    end;
  end;

  // The persisted delete is now committed; release any memory-backed image.
  if not SettingItem.Is_path_valid and Assigned(SettingItem.memory_image) then
  begin
    SettingItem.memory_image.Free;
    SettingItem.memory_image := nil;
  end;

  // Remove an unused cached icon. Existing Dock nodes own Picture.Assign
  // copies, so releasing the cache object cannot invalidate their pictures.
  ImageStillUsed := False;
  for OtherKey in g_core.json.Settings.Keys do
  begin
    OtherItem := g_core.json.Settings[OtherKey];
    if SameText(OtherItem.image_file_name, SettingItem.image_file_name) then
    begin
      ImageStillUsed := True;
      Break;
    end;
  end;
  if not ImageStillUsed and
    g_core.ImageCache.TryGetValue(SettingItem.image_file_name, CachedImage) then
  begin
    g_core.ImageCache.Remove(SettingItem.image_file_name);
    CachedImage.Free;
  end;

  file_map.Remove(Hash);
  ListView1.Items.Delete(SelectedItem.Index);
end;

procedure TCfgForm.ListView1Resize(Sender: TObject);
begin
  AdjustLastColumnWidth();
end;

procedure TCfgForm.rbimgClick(Sender: TObject);
begin
  text_edit.Enabled := false;
  imgEdit1.Enabled := True;

end;

procedure TCfgForm.rbtxtClick(Sender: TObject);
begin
  text_edit.Enabled := True;
  imgEdit1.Enabled := false;

end;

procedure TCfgForm.ScrollBox1MouseEnter(Sender: TObject);
begin
  Screen.Cursor := crHandPoint;
end;

procedure TCfgForm.ScrollBox1MouseLeave(Sender: TObject);
begin
  Screen.Cursor := crDefault;
end;

end.

