unit ApplicationMain;

interface

uses

  Windows, Messages, SysUtils, Variants, Classes, Graphics, Controls, Forms,
  Registry, Winapi.Dwmapi, core, Dialogs, ExtCtrls, Generics.Collections,
  Vcl.Imaging.pngimage, Winapi.ShellAPI, inifiles, Vcl.Imaging.jpeg, ComObj,
  PsAPI, utils, System.SyncObjs, System.Math, System.JSON, u_json, Vcl.Menus,
  InfoBarForm, System.Generics.Collections, event, Vcl.StdCtrls, u_log, System.Hash;

type
  TForm1 = class(TForm)
    Label1: TLabel;

    procedure FormShow(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormMouseLeave(Sender: TObject);
    procedure FormMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);

  private
    node_at_cursor: _node;
    FPressedNodeKey: string;
    FDragStartPoint: TPoint;
    FDragMoved: Boolean;
    FKeyboardMode: Boolean;
    FKeyboardIndex: Integer;
    FKeyboardFocus: TShape;

    gdraw_text: string;
    procedure node_click(Sender: TObject);
    function AddDroppedLauncher(const FilePath: string): Boolean;
    procedure WndProc(var Msg: tmessage); override;
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ToggleKeyboardMode;
    procedure UpdateKeyboardFocus;
    function ScaleMetric(const Value: Integer): Integer;

  private
    main_background: timage;

    procedure node_mouse_enter(Sender: TObject);
    procedure Node_Mouse_Down(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure Node_Mouse_Up(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure node_mouse_move(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure node_mouse_leave(Sender: TObject);
    procedure CalculateAndPositionNodes();
    procedure img_bgMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure move_windows(h: thandle);

    procedure Initialize_form;

  public
    procedure ConfigureLayout;
  private
    ScaleFactor: double;

    procedure smooth_layout_adjustment(Sender: TObject); inline;
    procedure form_mouse_wheel(WheelMsg: TWMMouseWheel);

    procedure AdjustNodeSize(Node: _node; Rate: Double);

  public
    procedure node_rebuilder;
    procedure adjust_node_layout;

    procedure nodeimgload;
    procedure show_side_form;

    procedure PureCalculateAndPositionNodes;

  end;

var
  Form1: TForm1;
  label_top, label_left: integer;
  g_mousePos: TPoint;

var
  FormPosition: TFormPositions;
  hoverLabel: Boolean = false;

var
  hMouseHook: HHOOK;
  hwndMonitor: HWND;
  heventHook: THandle;
  RunOnce: Boolean = true;
  finish_layout: Boolean = false;
  cbtHookInstalled: Boolean = False;

var
  LastReposTime: TDateTime;

implementation

  {$R *.dfm}

const
  kGetPreferredBrightnessRegKey = 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize';
  kGetPreferredBrightnessRegValue = 'AppsUseLightTheme';


  STARTX_DWMWA_USE_IMMERSIVE_DARK_MODE = 20;
function GetWindowWorkArea(const WindowHandle: HWND): TRect;
var
  Monitor: Vcl.Forms.TMonitor;
begin
  Result := Rect(0, 0, Screen.Width, Screen.Height);

  Monitor := Screen.MonitorFromWindow(WindowHandle);
  if Assigned(Monitor) then
    Result := Monitor.WorkareaRect;
end;

type
  TGetDpiForWindowFunc = function(hWnd: HWND): UINT; stdcall;

//function GetWindowDpiCompat(const WindowHandle: HWND): UINT;
//var
//  User32Module: HMODULE;
//  GetDpiForWindowFunc: TGetDpiForWindowFunc;
//begin
//  Result := 96;
//  User32Module := GetModuleHandle('user32.dll');
//  if User32Module = 0 then
//    Exit;
//
//
//  GetDpiForWindowFunc :=
//  TGetDpiForWindowFunc(
//    GetProcAddress(User32Module, 'GetDpiForWindow')
//  );
//  if Assigned(GetDpiForWindowFunc) then
//  begin
//    Result := GetDpiForWindowFunc(WindowHandle);
//    if Result = 0 then
//      Result := 96;
//  end;
//end;

function TForm1.ScaleMetric(const Value: Integer): Integer;
begin
  Result := Round(Value * ScaleFactor);
end;
    function GetWindowDpiCompat(const WindowHandle: HWND): UINT;
var
  User32Module: HMODULE;
  GetDpiForWindowFunc: TGetDpiForWindowFunc;
begin
  Result := 96;

  User32Module := GetModuleHandle('user32.dll');
  if User32Module = 0 then
    Exit;

  GetDpiForWindowFunc :=
    TGetDpiForWindowFunc(
      GetProcAddress(User32Module, 'GetDpiForWindow')
    );

  if Assigned(GetDpiForWindowFunc) then
  begin
    Result := GetDpiForWindowFunc(WindowHandle);
    if Result = 0 then
      Result := 96;
  end;
end;
procedure UpdateTheme(hWnd: hWnd);
var
  Reg: TRegistry;
  LightMode: DWORD;
  EnableDarkMode: BOOL;
begin
  Reg := TRegistry.Create(KEY_READ);
  try
    Reg.RootKey := HKEY_CURRENT_USER;
    if Reg.OpenKeyReadOnly(kGetPreferredBrightnessRegKey) then
    begin
      if Reg.ValueExists(kGetPreferredBrightnessRegValue) then
      begin
        LightMode := Reg.ReadInteger(kGetPreferredBrightnessRegValue);
        EnableDarkMode := LightMode = 0;
       // DwmSetWindowAttribute(hWnd, DWMWA_USE_IMMERSIVE_DARK_MODE, @EnableDarkMode, SizeOf(EnableDarkMode));
        DwmSetWindowAttribute(
  hWnd,
  STARTX_DWMWA_USE_IMMERSIVE_DARK_MODE,
  @EnableDarkMode,
  SizeOf(EnableDarkMode)
);
      end;
    end;
  finally
    Reg.Free;
  end;
end;

function LowLevelMouseProc(nCode: Integer; wParam: wParam; lParam: lParam): LRESULT; stdcall;
var
  mouseStruct: PMSLLHOOKSTRUCT;
begin
  if (nCode = HC_ACTION) then
  begin
    if (wParam = WM_MOUSEMOVE) then
    begin
      mouseStruct := PMSLLHOOKSTRUCT(lParam);
      if mouseStruct <> nil then
      begin
          // 只记录位置，不访问窗体控件
        g_mousePos := mouseStruct^.pt;
        PostMessage(form1.Handle, WM_USER + 2025, 0, 0); // 通知主线程更新界面
      end;
    end;
  end;

  Result := CallNextHookEx(hMouseHook, nCode, wParam, lParam);
end;

procedure TForm1.UpdateKeyboardFocus;
var
  Node: _node;
begin
  if not FKeyboardMode or (Length(g_core.nodes.Nodes) = 0) then
  begin
    if Assigned(FKeyboardFocus) then
      FKeyboardFocus.Visible := False;
    Exit;
  end;

  if FKeyboardIndex < 0 then
    FKeyboardIndex := 0;
  if FKeyboardIndex >= Length(g_core.nodes.Nodes) then
    FKeyboardIndex := Length(g_core.nodes.Nodes) - 1;

  Node := g_core.nodes.Nodes[FKeyboardIndex];
  if not Assigned(Node) then
  begin
    if Assigned(FKeyboardFocus) then
      FKeyboardFocus.Visible := False;
    Exit;
  end;

  if not Assigned(FKeyboardFocus) then
  begin
    FKeyboardFocus := TShape.Create(Self);
    FKeyboardFocus.Parent := Self;
    FKeyboardFocus.Shape := stRectangle;
    FKeyboardFocus.Brush.Style := bsClear;
    FKeyboardFocus.Pen.Style := psSolid;
    FKeyboardFocus.Pen.Color := clHighlight;
    FKeyboardFocus.Pen.Width := 3;
    FKeyboardFocus.Enabled := False;
  end;

  FKeyboardFocus.SetBounds(Node.Left - 3, Node.Top - 3,
    Node.Width + 6, Node.Height + 6);
  FKeyboardFocus.Visible := True;
  FKeyboardFocus.BringToFront;
end;

procedure TForm1.ToggleKeyboardMode;
begin
  FKeyboardMode := not FKeyboardMode;
  if FKeyboardMode then
  begin
    FKeyboardIndex := 0;
    g_core.utils.SetClickThrough(Self, False);
    ShowWindow(Handle, SW_SHOW);
    SetForegroundWindow(Handle);
    try
      SetFocus;
    except
      on E: Exception do
      begin
        FKeyboardMode := False;
        LogMessage('WARN', 'dock.keyboard.focus', E.Message);
        Exit;
      end;
    end;
    UpdateKeyboardFocus;
  end
  else
  begin
    if Assigned(FKeyboardFocus) then
      FKeyboardFocus.Visible := False;
    if fpTop in FormPosition then
      g_core.utils.SetClickThrough(Self, True)
    else
      g_core.utils.SetClickThrough(Self, False);
  end;
end;

procedure TForm1.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if not FKeyboardMode then
    Exit;

  case Key of
    VK_LEFT:
      if FKeyboardIndex > 0 then
        Dec(FKeyboardIndex);
    VK_RIGHT:
      if FKeyboardIndex < Length(g_core.nodes.Nodes) - 1 then
        Inc(FKeyboardIndex);
    VK_HOME:
      FKeyboardIndex := 0;
    VK_END:
      FKeyboardIndex := Length(g_core.nodes.Nodes) - 1;
    VK_RETURN, VK_SPACE:
      if (FKeyboardIndex >= 0) and (FKeyboardIndex < Length(g_core.nodes.Nodes)) and
        Assigned(g_core.nodes.Nodes[FKeyboardIndex]) then
        node_click(g_core.nodes.Nodes[FKeyboardIndex]);
    VK_ESCAPE:
      ToggleKeyboardMode;
  else
    Exit;
  end;

  UpdateKeyboardFocus;
  Key := 0;
end;

procedure TForm1.nodeimgload();
var
  kys: TDictionary<string, TSettingItem>;
  ProcessedImages: TDictionary<string, Boolean>;
  MValue: TSettingItem;
  Key, ImageFileName, ImagePath: string;
  NewImage, PreviousImage: TImage;
begin
  kys := g_core.json.Settings;
  ProcessedImages := TDictionary<string, Boolean>.Create;
  try
    for Key in g_core.json.Order do
    begin
      if not kys.TryGetValue(Key, MValue) then
        Continue;

      ImageFileName := MValue.image_file_name;
      if (ImageFileName = '') or ProcessedImages.ContainsKey(ImageFileName) then
        Continue;
      ProcessedImages.Add(ImageFileName, True);

      ImagePath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) +
        'img' + PathDelim + ImageFileName;
      NewImage := TImage.Create(nil);
      try
        try
          NewImage.Picture.LoadFromFile(ImagePath);
        except
          on E: Exception do
          begin
            // Keep the last known-good cached image if the source is temporarily
            // unavailable or invalid. If no cache exists, retain an empty image
            // so node construction does not retry the same failing file load.
            LogMessage('WARN', 'dock.image', ImageFileName + ': ' + E.Message);
            if g_core.ImageCache.ContainsKey(ImageFileName) then
              FreeAndNil(NewImage)
            else
            begin
              //NewImage.;
              g_core.ImageCache.Add(ImageFileName, NewImage);
              NewImage := nil;
            end;
            Continue;
          end;
        end;

        if g_core.ImageCache.TryGetValue(ImageFileName, PreviousImage) then
        begin
          g_core.ImageCache.AddOrSetValue(ImageFileName, NewImage);
          NewImage := nil;
          PreviousImage.Free;
        end
        else
        begin
          g_core.ImageCache.Add(ImageFileName, NewImage);
          NewImage := nil;
        end;
      finally
        NewImage.Free;
      end;
    end;
  finally
    ProcessedImages.Free;
  end;
end;


procedure TForm1.CalculateAndPositionNodes();
var
  Node: _node;
  I, NodeCount, NodeSize, NodeGap: Integer;
  ClientCenterY: Integer;
  kys: TDictionary<string, TSettingItem>;
  keys: TArray<string>;
begin

  NodeSize := g_core.nodes.node_size;
  NodeGap := ScaleMetric(g_core.nodes.node_gap);
  kys := g_core.json.Settings;
  keys := g_core.json.Order.ToArray;
  NodeCount := Length(keys);

//  ClientCenterY := Round((Self.ClientHeight - NodeSize * ScaleFactor)) div 2;
  ClientCenterY := Round((Self.ClientHeight - NodeSize * ScaleFactor) / 2);
  try
    try

      g_core.nodes.count := NodeCount;

      // Clear transient references before destroying controls; timer and drag
      // callbacks must never retain a pointer to a freed launcher node.
      node_at_cursor := nil;
      FPressedNodeKey := '';
      FDragStartPoint := Point(0, 0);
      FDragMoved := False;
      EventDef.isLeftClick := False;

      // Hover text belongs to the old node controls. Clear it for every
      // rebuild path, not only node_rebuilder, before those controls are freed.
      hoverLabel := False;
      gdraw_text := '';
      if Assigned(Label1) then
        Label1.Visible := False;

      if Assigned(FKeyboardFocus) then
        FKeyboardFocus.Visible := False;

      if g_core.nodes.Nodes <> nil then
        for Node in g_core.nodes.Nodes do
          FreeAndNil(Node);
      g_core.nodes.Nodes := nil;

      const MAX_RATE = 0.5; // 根据您的 Rate11/Rate 逻辑确定最大值
      var ActualNodeHeight: Integer;
      var MaxHeightIncrease: Integer;

      ActualNodeHeight := Round(g_core.nodes.node_size * ScaleFactor);

    // 预留的最大放大高度增量（向上和向下各一半）
      MaxHeightIncrease := Round(ActualNodeHeight * MAX_RATE);

    // 窗体高度 = 节点基准高度 + 上下基准边距 + MaxHeightIncrease
      Form1.Height := ActualNodeHeight + Round(ActualNodeHeight / 2) + // 上下基准边距
        MaxHeightIncrease + Label1.Height + 5; // 底部标签空间


      setlength(g_core.nodes.Nodes, NodeCount);
      I := 0;
      for var Key in keys do
      begin
        var MValue := kys.Items[Key];
        Node := _node.Create(self);
        g_core.nodes.Nodes[I] := Node;
        Node.Width := Round(NodeSize * ScaleFactor);
        Node.Height := Round(NodeSize * ScaleFactor);

        if I = 0 then
          Node.Left := NodeGap + ScaleMetric(exptend)
        else
          Node.Left := g_core.nodes.Nodes[I - 1].Left + NodeGap + Node.Width;

        with Node do
        begin

          key := Key;
          id := I;
          name := 'node' + I.ToString;
          Top := ClientCenterY;
          Center := true;

          Transparent := true;
          Parent := self;
          file_path := MValue.FilePath;
          _tip := MValue._tip;

          if MValue.Is_path_valid then
          begin
            var p: timage;
            if not g_core.ImageCache.TryGetValue(MValue.image_file_name, p) then
            begin

              Node.Picture.LoadFromFile(ExtractFilePath(ParamStr(0)) + 'img\' + MValue.image_file_name);

            end
            else
            begin

              Node.Picture.Assign(p.Picture);

            end;
          end
          else
          begin
            // A memory-backed launcher must always carry its image stream.
            // Treat a missing stream as a broken item rather than dereferencing nil
            // and aborting construction of every Dock node.
            if Assigned(MValue.memory_image) then
            begin
              MValue.memory_image.Position := 0;
              Picture.LoadFromStream(MValue.memory_image);
            end
            else
            begin
              LogMessage('WARN', 'dock.image',
                'Missing in-memory image stream for launcher: ' + Key);
            //  Picture.Clear;
            end;
          end;

          Stretch := true;
          OnMouseLeave := node_mouse_leave;
          OnMouseMove := node_mouse_move;
          OnMouseDown := Node_Mouse_Down;
          OnMouseUp := Node_Mouse_Up;
          OnClick := node_click;

          OnMouseEnter := node_mouse_enter;

          original_size.cx := Node.Width;
          original_size.cy := Node.height;
          center_point.x := Node.Left + Node.Width div 2;
          center_point.y := Node.top + Node.height div 2;

        end;
        Inc(I)
      end;

      if NodeCount > 0 then
        Self.Width := g_core.nodes.Nodes[NodeCount - 1].Left + g_core.nodes.Nodes[NodeCount - 1].Width + NodeGap + ScaleMetric(exptend)
      else
        Self.Width := NodeGap + (2 * ScaleMetric(exptend));

      UpdateKeyboardFocus;
    except
      on E: Exception do
      begin
        LogMessage('ERROR', 'dock.nodes', E.Message);
        if g_core.nodes.Nodes <> nil then
          for Node in g_core.nodes.Nodes do
            FreeAndNil(Node);
        g_core.nodes.Nodes := nil;
        g_core.nodes.count := 0;
        raise;
      end;
    end;
  finally

  end;

end;

procedure TForm1.node_mouse_enter(Sender: TObject);
var
  Node: _node;
begin
  Node := Sender as _node;

  gdraw_text := Node._tip;

  label_top := Self.ClientHeight - 30;


  label_left := Self.ClientWidth div 2;

  hoverLabel := true;
  RunOnce := False;
end;

procedure TForm1.node_mouse_leave(Sender: TObject);
begin
  if Sender = node_at_cursor then
    node_at_cursor := nil;
  restore_state;
  RunOnce := true;
end;

procedure TForm1.node_mouse_move(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  rate: double;
  a, b: integer;
  I: Integer;
  NewWidth, NewHeight: Integer;
  Rate11: double;
  Current_node: _node;
  lp: tpoint;
begin
  if g_core.nodes.is_configuring then
    exit;

  if EventDef.isLeftClick then
  begin
    if not FDragMoved then
    begin
      GetCursorPos(lp);
      if (Abs(lp.X - FDragStartPoint.X) >= GetSystemMetrics(SM_CXDRAG)) or
        (Abs(lp.Y - FDragStartPoint.Y) >= GetSystemMetrics(SM_CYDRAG)) then
        FDragMoved := True;
    end;

    // Dragging a launcher reorders items; move the Dock itself from its empty background.
    if FDragMoved then
      Exit;
  end
  else
  begin

    if not (Sender is _node) then
      Exit;
    var Node := _node(Sender);
    // Ignore events from controls that are no longer part of the active Dock.
    var IsCurrentNode := False;
    for var NodeIndex := 0 to Min(Length(g_core.nodes.Nodes), g_core.nodes.count) - 1 do
      if g_core.nodes.Nodes[NodeIndex] = Node then
      begin
        IsCurrentNode := True;
        Break;
      end;
    if not IsCurrentNode then
      Exit;

    if hoverLabel then
    begin

      label_top := Self.ClientHeight - 30;


      label_left := Self.ClientWidth div 2;

    end;

    GetCursorPos(lp);

    node_at_cursor := _node(Sender);

    if g_core.json.Config.style = 'style-2' then
    begin

          // 调整当前节点
      Current_node := node_at_cursor;


      if X > Current_node.original_size.cx div 2 then
      begin

        var NodeCenterX := Current_node.original_size.cx;
        var SymmetricX := Abs(X - NodeCenterX);
        var GC := (SymmetricX mod (Current_node.original_size.cx * 2)) / (Current_node.original_size.cx * 2);
        Rate11 := Sin(GC * Pi);
      end
      else
      begin
        var GC := (X mod (Current_node.original_size.cx * 2)) / (Current_node.original_size.cx * 2);

        Rate11 := Sin(GC * Pi);
      end;
      AdjustNodeSize(Current_node, Rate11);
    end
    else if g_core.json.Config.style = 'style-1' then
    begin

      for I := 0 to Min(g_core.nodes.count, Length(g_core.nodes.Nodes)) - 1 do
      begin
        Current_node := g_core.nodes.Nodes[I];
        if not Assigned(Current_node) then
          Continue;

        a := Current_node.Left - ScreenToClient(lp).X + Current_node.Width div 2;
        b := Current_node.Top - ScreenToClient(lp).Y + Current_node.Height div 4;

        rate := g_core.utils.rate(a, b);
        rate := Min(Max(rate, 0.5), 1);
        if Node = Current_node then
          rate := rate - 0.1;

        NewWidth := Round(Current_node.original_size.cx * 2 * rate);
        NewHeight := Round(Current_node.original_size.cy * 2 * rate);

        var maxValue: Integer := ScaleMetric(128);

        NewWidth := Min(NewWidth, maxValue);
        NewHeight := Min(NewHeight, maxValue);

        Current_node.center_point.x := Current_node.Left + Current_node.Width div 2;
        Current_node.center_point.y := Current_node.Top + Current_node.Height div 2;

        if top < ScaleMetric(top_snap_distance + 100) then
        begin

          Current_node.Width := Floor(Current_node.original_size.cx * 2 * rate);
          Current_node.height := Floor(Current_node.original_size.cx * 2 * rate);
          Current_node.Left := Current_node.Left - Floor((Current_node.Width - Current_node.original_size.cx) * rate) - ScaleMetric(6);
        end
        else
        begin

          var newTop := Current_node.Top - (NewHeight - Current_node.Height);

          Current_node.SetBounds(Current_node.center_point.x - NewWidth div 2, newTop, NewWidth, NewHeight);
        end;


  //    中间往外凸显
  //       Current_node.SetBounds(Current_node.center_x - NewWidth div 2, Current_node.center_y - NewHeight div 2, NewWidth, NewHeight);

      end;
    end;
    smooth_layout_adjustment(Self);

  end;
end;

procedure TForm1.FormMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if (Button = mbLeft) then
    move_windows(Handle);
end;

procedure TForm1.Node_Mouse_Down(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if g_core.nodes.is_configuring then
    Exit;
  if Button = mbLeft then
  begin
    FPressedNodeKey := _node(Sender).key;
    FDragMoved := False;
    GetCursorPos(FDragStartPoint);
    EventDef.isLeftClick := True;
    EventDef.Y := Y;
    EventDef.X := X;
  end;
end;

procedure TForm1.Node_Mouse_Up(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  CursorPosition: TPoint;
  TargetCenter: TPoint;
  SourceIndex, TargetIndex, I, CurrentIndex: Integer;
  MovedNode: _node;
  NodesMoved: Boolean;
begin
  NodesMoved := False;
  if Button <> mbLeft then
    Exit;

  EventDef.isLeftClick := False;
  if not FDragMoved then
  begin
    FPressedNodeKey := '';
    Exit;
  end;

  // Keep FDragMoved set until OnClick can suppress the launch.
  GetCursorPos(CursorPosition);
  SourceIndex := g_core.json.Order.IndexOf(FPressedNodeKey);
  if (Length(g_core.nodes.Nodes) = 0) or
    (Length(g_core.nodes.Nodes) <> g_core.json.Order.Count) or
    (SourceIndex < 0) or (SourceIndex >= Length(g_core.nodes.Nodes)) then
  begin
    LogMessage('WARN', 'dock.reorder', 'Skipped reorder because the visual nodes and launcher order are inconsistent');
    Exit;
  end;

  // The visual array must correspond one-to-one with the persisted order before
  // index-based reordering is safe.
  for I := 0 to Length(g_core.nodes.Nodes) - 1 do
    if not Assigned(g_core.nodes.Nodes[I]) or
      (g_core.nodes.Nodes[I].key <> g_core.json.Order[I]) then
    begin
      LogMessage('WARN', 'dock.reorder', 'Skipped reorder because a launcher node is missing or out of sync');
      Exit;
    end;

  TargetIndex := 0;

  for I := 0 to Length(g_core.nodes.Nodes) - 1 do
  begin
    if not Assigned(g_core.nodes.Nodes[I]) then
      Continue;
    TargetCenter := g_core.nodes.Nodes[I].ClientToScreen(
      Point(g_core.nodes.Nodes[I].Width div 2, g_core.nodes.Nodes[I].Height div 2));
    if CursorPosition.X >= TargetCenter.X then
      TargetIndex := I;
  end;

  if (SourceIndex >= 0) and (TargetIndex >= 0) and
    (TargetIndex < g_core.json.Order.Count) and (SourceIndex <> TargetIndex) then
  begin
    try
      g_core.json.Order.Move(SourceIndex, TargetIndex);
      ReorderSettingsJSON(g_core.json.Order);
      SaveJSONToFile(ExtractFilePath(ParamStr(0)) + 'cfg.json', g_jsonobj);

      // Keep existing image controls alive while matching their array order to the model.
      MovedNode := g_core.nodes.Nodes[SourceIndex];
      if SourceIndex < TargetIndex then
        for I := SourceIndex to TargetIndex - 1 do
          g_core.nodes.Nodes[I] := g_core.nodes.Nodes[I + 1]
      else
        for I := SourceIndex downto TargetIndex + 1 do
          g_core.nodes.Nodes[I] := g_core.nodes.Nodes[I - 1];
      g_core.nodes.Nodes[TargetIndex] := MovedNode;
      NodesMoved := True;

      for I := 0 to Length(g_core.nodes.Nodes) - 1 do
      begin
        if not Assigned(g_core.nodes.Nodes[I]) then
          raise Exception.CreateFmt('Launcher node %d disappeared during reorder', [I]);
        g_core.nodes.Nodes[I].key := g_core.json.Order[I];
        g_core.nodes.Nodes[I].id := I;
      end;
      PureCalculateAndPositionNodes();
    except
      on E: Exception do
      begin
        CurrentIndex := g_core.json.Order.IndexOf(FPressedNodeKey);
        if (CurrentIndex >= 0) and (CurrentIndex <> SourceIndex) then
          g_core.json.Order.Move(CurrentIndex, SourceIndex);
        try
          ReorderSettingsJSON(g_core.json.Order);
          SaveJSONToFile(ExtractFilePath(ParamStr(0)) + 'cfg.json', g_jsonobj);
        except
          on RestoreException: Exception do
            LogMessage('ERROR', 'dock.reorder.rollback', RestoreException.Message);
        end;

        if NodesMoved then
        begin
          MovedNode := g_core.nodes.Nodes[TargetIndex];
          if SourceIndex < TargetIndex then
            for I := TargetIndex downto SourceIndex + 1 do
              g_core.nodes.Nodes[I] := g_core.nodes.Nodes[I - 1]
          else
            for I := TargetIndex to SourceIndex - 1 do
              g_core.nodes.Nodes[I] := g_core.nodes.Nodes[I + 1];
          g_core.nodes.Nodes[SourceIndex] := MovedNode;
          for I := 0 to Length(g_core.nodes.Nodes) - 1 do
          begin
            if not Assigned(g_core.nodes.Nodes[I]) then
              Continue;
            g_core.nodes.Nodes[I].key := g_core.json.Order[I];
            g_core.nodes.Nodes[I].id := I;
          end;
          try
            PureCalculateAndPositionNodes();
          except
            on LayoutException: Exception do
              LogMessage('ERROR', 'dock.reorder.layout-rollback', LayoutException.Message);
          end;
        end;

        LogMessage('ERROR', 'dock.reorder', E.Message);
        MessageDlg('无法保存启动项顺序。' + sLineBreak + E.Message,
          mtError, [mbOK], 0);
      end;
    end;
  end;
end;

procedure TForm1.FormMouseLeave(Sender: TObject);
begin
  if FKeyboardMode then
  begin
    g_core.utils.SetClickThrough(Form1, False);
    Exit;
  end;
  if fpTop in FormPosition then
    g_core.utils.SetClickThrough(Form1,true)
  else
    g_core.utils.SetClickThrough(Form1,false)
end;

procedure TForm1.node_click(Sender: TObject);
var
  Node: _node;
begin
  if FDragMoved then
  begin
    FDragMoved := False;
    FPressedNodeKey := '';
    Exit;
  end;
  Node := _node(Sender);
  if Node.file_path = '' then
  begin
    EventDef.isLeftClick := False;
    Exit;
  end;

  if Node._tip = '开始菜单' then
    OpenStartOnMonitor()
  else if (Node._tip = '') or not BringWindowToFront(Node._tip) then
    g_core.utils.launch_app(Node.file_path);

  EventDef.isLeftClick := False;
end;

procedure tform1.Initialize_form();
begin
  Font.Name := Screen.Fonts.Text;
  Font.Size := 9;

  DoubleBuffered := True;
  BorderStyle := bsNone;

  if main_background = nil then
    main_background := timage.Create(self);
  main_background.OnMouseDown := img_bgMouseDown;
  main_background.Width := Width;
//  g_core.utils.init_background(main_background, self, 'bg.png');

  left := g_core.json.Config.Left;
  top := g_core.json.Config.Top;

  RegisterHotKey(Handle, 119, MOD_CONTROL, Ord('B'));
  if not RegisterHotKey(Handle, 120, MOD_CONTROL or MOD_SHIFT, Ord('B')) then
    LogMessage('WARN', 'dock.keyboard.hotkey', 'Unable to register Ctrl+Shift+B');

end;


procedure TForm1.wndproc(var Msg: tmessage);
var
  lp: TPoint;
  reducedRect: TRect;
  WorkArea: TRect;
  DpiX: UINT;
  screenHeight: Integer;
  DropHandle: HDROP;
  DroppedPath: string;
  PathLength: UINT;
  FileCount, I, AddedCount: Integer;
begin
  inherited;
  case Msg.Msg of
    wm_user + 2025:
      begin

        lp := g_mousepos;

        WorkArea := GetWindowWorkArea(Handle);
        screenHeight := WorkArea.Bottom;

        reducedRect := Rect(form1.BoundsRect.Left, form1.BoundsRect.Top, form1.BoundsRect.Right, form1.BoundsRect.Bottom - 64);

        if PtInRect(reducedRect, lp) then
        begin

          form1.FormStyle := fsStayOnTop;
        end
        else
        begin

          form1.FormStyle := fsNormal;
        end;

        if not PtInRect(reducedRect, lp) then
        begin

          if RunOnce then
          begin
            RunOnce := false;
            form1.adjust_node_layout;
          end;
        end
        else
        begin
            g_core.utils.SetClickThrough(Form1,false) ;
          if FormPosition = [] then
          begin

          end
          else if fpTop in FormPosition then
          begin
              g_core.utils.SetClickThrough(Form1,true) ;
            if form1.Top < WorkArea.Top + ScaleMetric(top_snap_distance) then
              form1.Top := WorkArea.Top - ScaleMetric(56);
          end
          else if fpBottom in FormPosition then
          begin

            form1.Top := WorkArea.Bottom - form1.Height + ScaleMetric(80);
          end;
        end;

      end;
    wm_paint:
      begin
        if (hoverLabel) then
        begin

          label1.Visible := true;

          label1.Caption := gdraw_text;
          label1.ParentColor := false;
          label1.Color := $000EADEE;

          label1.Left := label_left - (label1.Width div 2);

          label1.Top := label_top - 1;

        end;
      end;
    WM_DROPFILES:
      begin
        DropHandle := HDROP(Msg.WParam);
        AddedCount := 0;
        try
          FileCount := DragQueryFile(DropHandle, $FFFFFFFF, nil, 0);
          for I := 0 to FileCount - 1 do
          begin
            PathLength := DragQueryFile(DropHandle, I, nil, 0);
            SetLength(DroppedPath, PathLength + 1);
            DragQueryFile(DropHandle, I, PChar(DroppedPath), PathLength + 1);
            SetLength(DroppedPath, PathLength);

            try
              if AddDroppedLauncher(DroppedPath) then
                Inc(AddedCount);
            except
              on E: Exception do
                LogMessage('ERROR', 'dock.drop', DroppedPath + ': ' + E.Message);
            end;
          end;

          if AddedCount > 0 then
          begin
            try
              CalculateAndPositionNodes();
              adjust_node_layout;
              LogMessage('INFO', 'dock.drop', Format('Added %d launcher item(s)', [AddedCount]));
            except
              on E: Exception do
              begin
                LogMessage('ERROR', 'dock.drop.layout', E.Message);
                MessageDlg('启动项已保存，但 Dock 刷新失败。请重新启动 StartX。' +
                  sLineBreak + E.Message, mtWarning, [mbOK], 0);
              end;
            end;
          end;
        finally
          DragFinish(DropHandle);
        end;
      end;
    WM_HOTKEY:
      begin
        if Msg.WParam = 120 then
          ToggleKeyboardMode
        else if Msg.WParam = 119 then
        begin
          var v := get_json_value('config', 'shortcut');

          ShellExecute(0, 'open', PChar(v), nil, nil, SW_SHOW);
        end;
      end;
    WM_SYSDATE_MESSAGE:
      begin

      end;

    WM_defaultStart_MESSAGE:
      begin

      end;

    WM_clipboard:
      begin

      end;

    WM_disActive:   //去掉 利大于弊 如果当前激活的窗口不是目标窗口，则向目标窗口发送消息（PostMessage） 不在最前端的时候
      begin

      end;
        //深色 浅色  选择主题颜色 会拦截
    WM_DWMCOLORIZATIONCOLORCHANGED:
      begin
        UpdateTheme(Handle);
      end;
    WM_DPICHANGED:
      begin
        DpiX := LOWORD(Msg.wParam);
        if DpiX = 0 then
          DpiX := GetWindowDpiCompat(Handle);

        // Update the logical-to-device scale before rebuilding any controls.
        ScaleFactor := DpiX / 96.0;

        node_rebuilder;
        show_side_form();
      end;
    WM_MOUSEWHEEL:
      form_mouse_wheel(TWMMouseWheel(Msg));
    WM_MOVE:
      begin

        FormPosition := [];

      end;

  end;
end;

procedure TForm1.node_rebuilder;
var
  WorkArea: TRect;
begin
  if not finish_layout then
    Exit;

  WorkArea := GetWindowWorkArea(Handle);
  try
    finish_layout := False;
    if hoverLabel then
    begin
      hoverLabel := False;
      label1.Visible := False;
    end;

    CalculateAndPositionNodes();
    Left := WorkArea.Left + ((WorkArea.Right - WorkArea.Left) - Width) div 2;

    if Top < WorkArea.Top + ScaleMetric(top_snap_distance) then
    begin
      g_core.utils.SetClickThrough(Form1, True);
      Top := WorkArea.Top - (Height - ScaleMetric(visible_height)) + ScaleMetric(50);
      Left := WorkArea.Left + ((WorkArea.Right - WorkArea.Left) - Width) div 2;
      restore_state();
      FormPosition := [fpTop];
      g_core.utils.SetTaskbarAutoHide(False);
    end
    else if Top + Height > WorkArea.Bottom then
    begin
      g_core.utils.SetTaskbarAutoHide(True);
      Top := WorkArea.Bottom - Height + ScaleMetric(130);
      Left := WorkArea.Left + ((WorkArea.Right - WorkArea.Left) - Width) div 2;
      FormPosition := [fpBottom];
    end
    else
    begin
      FormPosition := [];
      g_core.utils.SetTaskbarAutoHide(False);
    end;

    if FKeyboardMode then
    begin
      g_core.utils.SetClickThrough(Self, False);
      UpdateKeyboardFocus;
    end;
  finally
    finish_layout := True;
  end;
end;


procedure WinEventProc(hook: THandle; event: DWORD; hwnd: hwnd; idObject, idChild: LONG; idEventThread, time: DWORD); stdcall;
var
  rc: TRect;
begin
    // 检查是否是我们想要的窗口和事件
  if (hwnd = hwndMonitor) and (idObject = OBJID_WINDOW) and (idChild = CHILDID_SELF) and (event = EVENT_OBJECT_LOCATIONCHANGE) then
  begin
      // 获取窗口的位置
    if GetWindowRect(hwndMonitor, rc) then
    begin
        // 输出窗口的位置
  //      Debug.Show(Format('Window rect is (%d,%d)-(%d,%d)', [rc.Left, rc.Top, rc.Right, rc.Bottom]));

    end;
  end;
end;

procedure TForm1.show_side_form();
begin
  if bottomForm <> nil then
    FreeAndNil(bottomForm);

  bottomForm := TbottomForm.Create(self);

  bottomForm.show;
end;

procedure TForm1.PureCalculateAndPositionNodes();
var
  Node: _node;
  I, NodeCount, NodeSize, NodeGap: Integer;
  ClientCenterY: Integer;
  NextLeft: Integer;
  HasPositionedNode: Boolean;
  kys: TDictionary<string, TSettingItem>;
  keys: TArray<string>;
begin

  NodeSize := g_core.nodes.node_size;
  NodeGap := ScaleMetric(g_core.nodes.node_gap);
  kys := g_core.json.Settings;
  keys := g_core.json.Order.ToArray;
  NodeCount := Min(Length(keys), Length(g_core.nodes.Nodes));

  var ActualNodeHeight := Round(NodeSize * ScaleFactor);
  var MaxHeightIncrease := Round(ActualNodeHeight * 0.5);
  var LabelHeight := 0;
  if Assigned(Label1) then
    LabelHeight := Label1.Height;

  // Keep the pure-layout height consistent with full node reconstruction.
  Self.Height := ActualNodeHeight + Round(ActualNodeHeight / 2) +
    MaxHeightIncrease + LabelHeight + 5;
 // ClientCenterY := Round((Self.ClientHeight - ActualNodeHeight)) div 2;
  ClientCenterY := (Self.ClientHeight - ActualNodeHeight) div 2;
  NextLeft := NodeGap + ScaleMetric(exptend);
  HasPositionedNode := False;
  for I := 0 to NodeCount - 1 do
  begin
    Node := g_core.nodes.Nodes[I];
    if not Assigned(Node) then
      Continue;

    var Key := keys[I];
    var MValue: TSettingItem;
    if not kys.TryGetValue(Key, MValue) then
      Continue;

    Node.Width := Round(NodeSize * ScaleFactor);
    Node.Height := Round(NodeSize * ScaleFactor);
    Node.Left := NextLeft;

    with Node do
    begin
      Top := ClientCenterY;
      Center := true;
      Transparent := true;
      Stretch := true;

      original_size.cx := Node.Width;
      original_size.cy := Node.height;
      center_point.x := Node.Left + Node.Width div 2;
      center_point.y := Node.top + Node.height div 2;
    end;

    // Advance from the last valid node rather than dereferencing a possibly
    // missing predecessor in a partially rebuilt visual array.
    NextLeft := Node.Left + Node.Width + NodeGap;
    HasPositionedNode := True;
  end;

  if HasPositionedNode then
    Self.Width := NextLeft + ScaleMetric(exptend)
  else
    Self.Width := NodeGap + (2 * ScaleMetric(exptend));

  UpdateKeyboardFocus;
end;

procedure TForm1.adjust_node_layout;
var
  WorkArea: TRect;
begin
  if not finish_layout then
    Exit;

  WorkArea := GetWindowWorkArea(Handle);
  try
    finish_layout := False;
    if hoverLabel then
    begin
      hoverLabel := False;
      label1.Visible := False;
    end;

    PureCalculateAndPositionNodes();
    Left := WorkArea.Left + ((WorkArea.Right - WorkArea.Left) - Width) div 2;

    if Top < WorkArea.Top + ScaleMetric(top_snap_distance) then
    begin
      Top := WorkArea.Top - (Height - ScaleMetric(visible_height)) + ScaleMetric(50);
      Left := WorkArea.Left + ((WorkArea.Right - WorkArea.Left) - Width) div 2;
      restore_state();
      FormPosition := [fpTop];
      g_core.utils.SetTaskbarAutoHide(False);
    end
    else if Top + Height > WorkArea.Bottom then
    begin
      g_core.utils.SetTaskbarAutoHide(True);
      Top := WorkArea.Bottom - Height + 130;
      Left := WorkArea.Left + ((WorkArea.Right - WorkArea.Left) - Width) div 2;
      FormPosition := [fpBottom];
    end
    else
    begin
      FormPosition := [];
      g_core.utils.SetTaskbarAutoHide(False);
    end;
  finally
    finish_layout := True;
  end;
end;


procedure TForm1.FormShow(Sender: TObject);
begin

  // Reopening the form must preserve the monitor's effective DPI instead
  // of resetting high-DPI layouts to 100 percent.
  ScaleFactor := GetWindowDpiCompat(Handle) / 96.0;
  UpdateTheme(Handle);

  Initialize_form();
  DragAcceptFiles(Handle, True);

  HideFromTaskbarAndAltTab(Handle);

  // Register the built-in Start item before constructing the node controls so
  // the ordered model and the visual node array have the same item count.
  add_json('startx', 'Start Button.png', 'startx', '开始菜单', True, nil);
  nodeimgload();
  ConfigureLayout();

  show_side_form();

  hwndMonitor := Handle;
  // FormShow may run more than once; never register a second copy of a process-wide hook.
  if hMouseHook = 0 then
  begin
    hMouseHook := SetWindowsHookEx(WH_MOUSE_LL, @LowLevelMouseProc, 0, 0);
    if hMouseHook = 0 then
      LogMessage('WARN', 'hook.mouse', 'SetWindowsHookEx failed: ' + SysErrorMessage(GetLastError));
  end;

  finish_layout := true;
  // The native helper currently exposes no confirmed unhook export. Install its CBT hook once.
  if not cbtHookInstalled then
  begin
    if SetCBTHook(Handle) then
      cbtHookInstalled := True
    else
      LogMessage('WARN', 'hook.cbt', 'SetCBTHook reported failure');
  end;

  if heventHook = 0 then
  begin
    var processId: DWORD;
    GetWindowThreadProcessId(hwndMonitor, processId);
    heventHook := SetWinEventHook(EVENT_OBJECT_LOCATIONCHANGE, EVENT_OBJECT_LOCATIONCHANGE, 0, @WinEventProc, processId, 0, WINEVENT_OUTOFCONTEXT);
    if heventHook = 0 then
      LogMessage('WARN', 'hook.winevent', 'SetWinEventHook failed: ' + SysErrorMessage(GetLastError));
  end;

  SetWindowCornerPreference(Handle);

  // Per-monitor-v2 awareness is declared in StartX.dproj before HWND creation.
  // Changing the process awareness here is too late and can fail with
  // ERROR_ACCESS_DENIED after the form handle already exists.
  adjust_node_layout;

end;

procedure TForm1.smooth_layout_adjustment(Sender: TObject);
var
  NewFormWidth: Integer;
  j: Integer;
  Delta: Integer;
  ExpDelta: Double;
  rate: Double;
  LastNode: _node;
  PreviousNode: _node;
  HasCursorNode: Boolean;
begin
  var tnodes := g_core.nodes.Nodes;
  var count := Min(g_core.nodes.count, Length(tnodes));
  var node_gap := ScaleMetric(g_core.nodes.node_gap);

  // A partial rebuild may leave nil slots; find the last live node instead
  // of assuming that the final model index always owns a visual control.
  LastNode := nil;
  HasCursorNode := False;
  for j := 0 to count - 1 do
  begin
    if not Assigned(tnodes[j]) then
      Continue;
    LastNode := tnodes[j];
    if tnodes[j] = node_at_cursor then
      HasCursorNode := True;
  end;

  if not Assigned(LastNode) then
    Exit;

  NewFormWidth := LastNode.Left + LastNode.Width + node_gap + ScaleMetric(exptend);
  Delta := NewFormWidth - Width;

  if not HasCursorNode then
    Exit;

  // Exponential easing controls the strength of the dock width adjustment.
  rate := 0.1;
  ExpDelta := Delta * (1 - Exp(-rate));
  SetBounds(Left - Round(ExpDelta) div 2, Top, Width + Round(ExpDelta), Height);

  PreviousNode := nil;
  for j := 0 to count - 1 do
  begin
    if not Assigned(tnodes[j]) then
      Continue;
    if not Assigned(PreviousNode) then
      tnodes[j].Left := ScaleMetric(exptend)
    else
      tnodes[j].Left := PreviousNode.Left + PreviousNode.Width + node_gap;
    PreviousNode := tnodes[j];
  end;
end;

procedure TForm1.AdjustNodeSize(Node: _node; Rate: Double);
var
  NewWidth, NewHeight: Integer;
begin
  if Node = nil then
    exit;
  //        Rate := 0.5 * (1 - Cos(Pi * Rate));
  NewWidth := Round(Node.Original_Size.cx * (1 + Rate));
  NewHeight := Round(Node.Original_Size.cy * (1 + Rate));

  Node.center_point.x := Node.Left + Node.Width div 2;
  Node.center_point.y := Node.Top + Node.Height div 2;
  //
  //// 设置当前节点的新尺寸和位置，保持中心点不变
  //  Node.SetBounds(Node.center_point.x - NewWidth div 2, Node.center_point.y - NewHeight div 2, NewWidth, NewHeight);


  if top < ScaleMetric(top_snap_distance + 100) then
  begin

    Node.Width := NewWidth; // Floor(Node.original_size.cx * 1 );
    Node.height := NewHeight; // Floor(Node.original_size.cx * 1 );
    Node.Left := Node.Left - Floor((Node.Width - Node.original_size.cx) * Rate) - ScaleMetric(6); //:= Node.Left ;

  end
  else
  begin

        // 调整顶部位置而不改变底部位置
    var newTop := Node.Top - (NewHeight - Node.Height);

    Node.SetBounds(Node.center_point.x - NewWidth div 2, newTop, NewWidth, NewHeight);
  end;

end;

procedure TForm1.FormCreate(Sender: TObject);
begin
  KeyPreview := True;
  OnKeyDown := FormKeyDown;
  FKeyboardMode := False;
  FKeyboardIndex := 0;

  SetWindowLong(Handle, GWL_EXSTYLE, GetWindowLong(Handle, GWL_EXSTYLE) or WS_EX_LAYERED);

  SetLayeredWindowAttributes(Handle, $000EADEE, 0, LWA_COLORKEY);


end;

procedure RemoveMouseHook;
begin
  if hMouseHook <> 0 then
  begin
    if not UnhookWindowsHookEx(hMouseHook) then
      LogMessage('WARN', 'hook.mouse', 'UnhookWindowsHookEx failed: ' + SysErrorMessage(GetLastError));
    hMouseHook := 0;
  end;
  if heventHook <> 0 then
  begin
    if not UnhookWinEvent(heventHook) then
      LogMessage('WARN', 'hook.winevent', 'UnhookWinEvent failed: ' + SysErrorMessage(GetLastError));
    heventHook := 0;
  end;

end;

procedure TForm1.FormDestroy(Sender: TObject);
var
  SettingsObj: TJSONObject;
  SettingItem: TSettingItem;
  Node: _node;
begin
  // Destroy the owned side bar explicitly while its global reference and timer
  // lifecycle are still under the main form's control.
  if Assigned(bottomForm) then
    FreeAndNil(bottomForm);

  // Stop external callbacks before releasing any controls they could reference.
  DragAcceptFiles(Handle, False);
  RemoveMouseHook();

  // Configuration serialization is best-effort, but a malformed/missing settings
  // object must never bypass control, hotkey, or background-image cleanup.
  try
    SettingsObj := nil;
    if Assigned(g_jsonobj) then
      if g_jsonobj.GetValue('settings') is TJSONObject then
        SettingsObj := TJSONObject(g_jsonobj.GetValue('settings'));

    if Assigned(SettingsObj) then
      for var Key in g_core.json.Order do
        if SettingsObj.GetValue(Key) = nil then
          if g_core.json.Settings.TryGetValue(Key, SettingItem) and SettingItem.Is_path_valid then
            add_or_update(SettingsObj, Key, SettingItem.image_file_name,
              SettingItem.FilePath, SettingItem._tip);

    if Assigned(g_jsonobj) then
      if g_jsonobj.GetValue('config') is TJSONObject then
      begin
        set_json_value('config', 'left', Left.ToString);
        set_json_value('config', 'top', Top.ToString);
      end;
  except
    on E: Exception do
      LogMessage('ERROR', 'config.serialize', E.Message);
  end;

  if Assigned(FKeyboardFocus) then
  begin
    FKeyboardFocus.Visible := False;
    FreeAndNil(FKeyboardFocus);
  end;
  FKeyboardMode := False;
  FKeyboardIndex := -1;
  node_at_cursor := nil;
  FPressedNodeKey := '';
  FDragStartPoint := Point(0, 0);
  FDragMoved := False;
  EventDef.isLeftClick := False;
  hoverLabel := False;
  gdraw_text := '';
  if Assigned(Label1) then
    Label1.Visible := False;

  if g_core.nodes.Nodes <> nil then
  begin
    for Node in g_core.nodes.Nodes do
      if Assigned(Node) then
        FreeAndNil(Node);
    g_core.nodes.Nodes := nil;
    g_core.nodes.count := 0;
  end;

  FreeAndNil(main_background);
  if HandleAllocated then
  begin
    if not UnregisterHotKey(Handle, 119) and (GetLastError <> ERROR_HOTKEY_NOT_REGISTERED) then
      LogMessage('WARN', 'dock.hotkey', 'Unable to unregister hotkey 119: ' + SysErrorMessage(GetLastError));
    if not UnregisterHotKey(Handle, 120) and (GetLastError <> ERROR_HOTKEY_NOT_REGISTERED) then
      LogMessage('WARN', 'dock.hotkey', 'Unable to unregister hotkey 120: ' + SysErrorMessage(GetLastError));
  end;

  if Assigned(g_jsonobj) then
  begin
    try
      SaveJSONToFile(ExtractFilePath(ParamStr(0)) + 'cfg.json', g_jsonobj);
    except
      on E: Exception do
      begin
        LogMessage('ERROR', 'config.save', E.Message);
        MessageDlg('StartX 无法保存配置文件。请检查文件权限和磁盘空间。' +
          sLineBreak + E.Message, mtError, [mbOK], 0);
      end;
    end;
  end;
end;

function TForm1.AddDroppedLauncher(const FilePath: string): Boolean;
var
  Key: string;
  ExistingKey: string;
  ExistingItem: TSettingItem;
  ImageFileName: string;
  ImagePath: string;
  DisplayName: string;
  NormalizedTarget: string;
  CachedImage: TImage;
begin
  Result := False;
  if (FilePath = '') or
    not (FileExists(FilePath) or DirectoryExists(FilePath) or
      (LowerCase(Copy(FilePath, 1, 7)) = 'http://') or
      (LowerCase(Copy(FilePath, 1, 8)) = 'https://')) then
  begin
    LogMessage('WARN', 'dock.drop', 'Ignored unsupported or missing target: ' + FilePath);
    Exit;
  end;

  for ExistingKey in g_core.json.Order do
    if g_core.json.Settings.TryGetValue(ExistingKey, ExistingItem) and
      SameText(ExistingItem.FilePath, FilePath) then
      Exit;

  if (LowerCase(Copy(FilePath, 1, 7)) = 'http://') or
    (LowerCase(Copy(FilePath, 1, 8)) = 'https://') then
    NormalizedTarget := LowerCase(FilePath)
  else
    NormalizedTarget := LowerCase(ExpandFileName(FilePath));
  Key := THashMD5.GetHashString(NormalizedTarget);
  if g_core.json.Settings.ContainsKey(Key) then
    Exit;

  // Use the bundled generic launcher icon; users can replace it in Settings.
  ImageFileName := 'a.png';
  ImagePath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) +
    'img' + PathDelim + ImageFileName;
  if not FileExists(ImagePath) then
    raise Exception.Create('Bundled fallback icon is missing: ' + ImagePath);

  if not g_core.ImageCache.TryGetValue(ImageFileName, CachedImage) then
  begin
    CachedImage := TImage.Create(nil);
    try
      CachedImage.Picture.LoadFromFile(ImagePath);
      g_core.ImageCache.Add(ImageFileName, CachedImage);
    except
      CachedImage.Free;
      raise;
    end;
  end;

  DisplayName := ExtractFileName(ExcludeTrailingPathDelimiter(FilePath));
  if DisplayName = '' then
    DisplayName := FilePath;

  add_json(Key, ImageFileName, FilePath, DisplayName, True, nil);
  try
    add_or_update(TJSONObject(g_jsonobj.GetValue('settings')),
      Key, ImageFileName, FilePath, DisplayName);
    SaveJSONToFile(ExtractFilePath(ParamStr(0)) + 'cfg.json', g_jsonobj);
  except
    on E: Exception do
    begin
      LogMessage('ERROR', 'dock.drop.persist', FilePath + ': ' + E.Message);
      try
        remove_json(Key);
        del_json_value('settings', Key);
      except
        on RollbackException: Exception do
        begin
          LogMessage('ERROR', 'dock.drop.rollback',
            FilePath + ': ' + RollbackException.Message);
          raise Exception.CreateFmt(
            'Unable to save dropped launcher (%s); rollback also failed (%s)',
            [E.Message, RollbackException.Message]);
        end;
      end;
      raise;
    end;
  end;

  Result := True;
end;


procedure TForm1.form_mouse_wheel(WheelMsg: TWMMouseWheel);
begin
  if g_core.nodes.is_configuring then
    Exit;
  var i1 := g_core.json.Config.nodesize;

  if WheelMsg.WheelDelta > 0 then
    i1 := round(1.1 * i1)
  else
    i1 := round(i1 * 0.9);
  g_core.nodes.node_size := i1;
  set_nodesize_value(g_core.json, i1);
  ConfigureLayout();

end;

procedure TForm1.img_bgMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if (Button = mbLeft) then
    move_windows(Handle);

end;

procedure TForm1.move_windows(h: thandle);
begin

  ReleaseCapture;
  SendMessage(h, WM_SYSCOMMAND, SC_MOVE + HTCaption, 0);

end;

procedure TForm1.ConfigureLayout();
begin
  g_core.nodes.is_configuring := False;

  CalculateAndPositionNodes();
  var WorkArea := GetWindowWorkArea(Handle);
  if Form1.Top > WorkArea.Bottom then
    Form1.Top := WorkArea.Top;

  restore_state();

end;

end.

