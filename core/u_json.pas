unit u_json;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants, System.Classes,
  Vcl.Graphics, Generics.Collections, System.JSON, Vcl.Controls, System.IOUtils,
  Vcl.Forms, Vcl.Dialogs;

type
  TSettingItem = record
    image_file_name: string;
    FilePath: string;
    memory_image: TMemoryStream;
    Is_path_valid: Boolean;
    _tip: string;
  end;

  TConfig = record
    Left: Integer;
    Top: Integer;
    nodesize: Integer;
    Shortcut: string;
    translator: string;
    debug: string;
    web3d: string;
    layout: string;
    style: string;
    definestart: string;
    autorun: string;
  end;

  TExclusion = record
    Value: string;
  end;

  TMySettings = record
    Settings: TDictionary<string, TSettingItem>;
    Order: TList<string>;
    Config: TConfig;
    Exclusion: TExclusion;
  end;

var
  g_jsonobj: TJSONObject;

function load_json_from_file(const FileName: string): TJSONObject;
procedure parse_json(JSONObj: TJSONObject; var MySettings: TMySettings);
procedure set_nodesize_value(var MySettings: TMySettings; NewIHValue: Integer);
function get_json_value(const Section, Key: string): string;
procedure set_json_value(const Section, Key, Value: string);
procedure del_json_value(const Section, Key: string);
procedure add_or_update(const SettingsJSON: TJSONObject; const Key, imagefilename, Path, tooltip: string);
procedure SaveJSONToFile(const FileName: string; const JSONObject: TJSONObject);
procedure ReorderSettingsJSON(const Keys: TList<string>);

implementation

uses
  u_log;

const
  CURRENT_CONFIG_SCHEMA_VERSION = 1;

function JsonTextOrDefault(const Obj: TJSONObject; const Key, DefaultValue: string): string;
var
  Value: TJSONValue;
begin
  Result := DefaultValue;
  if not Assigned(Obj) then
    Exit;

  Value := Obj.GetValue(Key);
  if Assigned(Value) and not (Value is TJSONNull) then
    Result := Value.Value;
end;

function JsonIntegerOrDefault(const Obj: TJSONObject; const Key: string;
  const DefaultValue: Integer): Integer;
var
  TextValue: string;
begin
  TextValue := JsonTextOrDefault(Obj, Key, '');
  if not TryStrToInt(TextValue, Result) then
    Result := DefaultValue;
end;

function EnsureObjectSection(const Root: TJSONObject; const Section: string): TJSONObject;
var
  ExistingValue: TJSONValue;
  ExistingPair: TJSONPair;
begin
  ExistingValue := Root.GetValue(Section);
  if ExistingValue is TJSONObject then
    Exit(TJSONObject(ExistingValue));

  ExistingPair := Root.RemovePair(Section);
  ExistingPair.Free;
  Result := TJSONObject.Create;
  Root.AddPair(Section, Result);
end;

procedure AddDefaultString(const Obj: TJSONObject; const Key, Value: string);
begin
  if not Assigned(Obj.GetValue(Key)) then
    Obj.AddPair(Key, TJSONString.Create(Value));
end;

procedure AddDefaultInteger(const Obj: TJSONObject; const Key: string; Value: Integer);
begin
  if not Assigned(Obj.GetValue(Key)) then
    Obj.AddPair(Key, TJSONNumber.Create(Value));
end;

procedure EnsureConfigDefaults(const JSONObj: TJSONObject);
var
  ConfigObj: TJSONObject;
begin
  ConfigObj := EnsureObjectSection(JSONObj, 'config');

  // Keep the legacy cfg.json field names and value formats for compatibility.
  AddDefaultString(ConfigObj, 'left', '0');
  AddDefaultString(ConfigObj, 'top', '0');
  AddDefaultInteger(ConfigObj, 'nodesize', 68);
  AddDefaultString(ConfigObj, 'shortcut', '');
  AddDefaultString(ConfigObj, 'translator', 'https://fanyi.sogou.com');
  AddDefaultString(ConfigObj, 'debug', 'false');
  AddDefaultString(ConfigObj, 'web3d', 'false');
  AddDefaultString(ConfigObj, 'layout', 'left');
  AddDefaultString(ConfigObj, 'style', 'style-1');
  AddDefaultString(ConfigObj, 'definestart', 'true');
  AddDefaultString(ConfigObj, 'autorun', 'false');
end;

procedure MigrateConfig(const JSONObj: TJSONObject);
var
  SchemaVersion: Integer;
  ExistingPair: TJSONPair;
begin
  SchemaVersion := JsonIntegerOrDefault(JSONObj, 'schema_version', 0);
  if SchemaVersion > CURRENT_CONFIG_SCHEMA_VERSION then
  begin
    LogMessage('ERROR', 'config.schema',
      Format('Unsupported schema version %d', [SchemaVersion]));
    raise Exception.CreateFmt(
      'This configuration was created by a newer StartX version (schema %d).',
      [SchemaVersion]);
  end;

  if SchemaVersion < 1 then
  begin
    LogMessage('INFO', 'config.migration',
      'Migrating legacy configuration to schema version 1');
    EnsureObjectSection(JSONObj, 'settings');
    EnsureConfigDefaults(JSONObj);
    EnsureObjectSection(JSONObj, 'exclusion');
  end;

  ExistingPair := JSONObj.RemovePair('schema_version');
  ExistingPair.Free;
  JSONObj.AddPair('schema_version',
    TJSONNumber.Create(CURRENT_CONFIG_SCHEMA_VERSION));
end;

function get_json_value(const Section, Key: string): string;
var
  SectionObj: TJSONObject;
begin
  Result := '';
  if not Assigned(g_jsonobj) then
    Exit;

  if g_jsonobj.GetValue(Section) is TJSONObject then
  begin
    SectionObj := TJSONObject(g_jsonobj.GetValue(Section));
    Result := JsonTextOrDefault(SectionObj, Key, '');
  end;
end;

procedure set_json_value(const Section, Key, Value: string);
var
  SectionObj: TJSONObject;
  ExistingPair: TJSONPair;
begin
  if not Assigned(g_jsonobj) then
    Exit;

  SectionObj := EnsureObjectSection(g_jsonobj, Section);
  ExistingPair := SectionObj.RemovePair(Key);
  ExistingPair.Free;
  SectionObj.AddPair(Key, TJSONString.Create(Value));
end;

procedure del_json_value(const Section, Key: string);
var
  SectionObj: TJSONObject;
  ExistingPair: TJSONPair;
begin
  if not Assigned(g_jsonobj) then
    Exit;

  if not (g_jsonobj.GetValue(Section) is TJSONObject) then
    Exit;

  SectionObj := TJSONObject(g_jsonobj.GetValue(Section));
  ExistingPair := SectionObj.RemovePair(Key);
  ExistingPair.Free;
end;

procedure add_or_update(const SettingsJSON: TJSONObject; const Key, imagefilename, Path, tooltip: string);
var
  SettingObj: TJSONObject;
  ExistingPair: TJSONPair;
begin
  if not Assigned(SettingsJSON) then
    Exit;

  SettingObj := TJSONObject.Create;
  SettingObj.AddPair('imagefilename', imagefilename);
  SettingObj.AddPair('path', Path);
  SettingObj.AddPair('tooltip', tooltip);

  ExistingPair := SettingsJSON.RemovePair(Key);
  ExistingPair.Free;
  SettingsJSON.AddPair(Key, SettingObj);
end;

procedure Update_config_Value(var MySettings: TMySettings; NewIHValue: Integer;
  const Field: string);
var
  ConfigObj: TJSONObject;
  ExistingPair: TJSONPair;
begin
  MySettings.Config.nodesize := NewIHValue;

  if not Assigned(g_jsonobj) then
    Exit;

  ConfigObj := EnsureObjectSection(g_jsonobj, 'config');
  ExistingPair := ConfigObj.RemovePair(Field);
  ExistingPair.Free;
  ConfigObj.AddPair(Field, TJSONNumber.Create(NewIHValue));
end;

procedure set_nodesize_value(var MySettings: TMySettings; NewIHValue: Integer);
begin
  Update_config_Value(MySettings, NewIHValue, 'nodesize');
end;

procedure ReorderSettingsJSON(const Keys: TList<string>);
var
  RootPair: TJSONPair;
  SettingsObj: TJSONObject;
  OrderedObj: TJSONObject;
  Pair: TJSONPair;
  Key: string;
begin
  if not Assigned(g_jsonobj) or not Assigned(Keys) then
    Exit;

  SettingsObj := EnsureObjectSection(g_jsonobj, 'settings');
  OrderedObj := TJSONObject.Create;
  try
    // Move known launcher entries into the requested order.
    for Key in Keys do
    begin
      Pair := SettingsObj.RemovePair(Key);
      if Assigned(Pair) then
        OrderedObj.AddPair(Pair);
    end;

    // Keep unrecognized or malformed legacy entries instead of discarding them.
    while SettingsObj.Count > 0 do
    begin
      Pair := SettingsObj.RemovePair(SettingsObj.Pairs[0].JsonString.Value);
      if Assigned(Pair) then
        OrderedObj.AddPair(Pair);
    end;

    RootPair := g_jsonobj.RemovePair('settings');
    RootPair.Free;
    g_jsonobj.AddPair('settings', OrderedObj);
    OrderedObj := nil;
  finally
    OrderedObj.Free;
  end;
end;

procedure SaveJSONToFile(const FileName: string; const JSONObject: TJSONObject);
var
  JSONString: string;
  TempFileName: string;
  BackupFileName: string;
begin
  if not Assigned(JSONObject) then
    raise Exception.Create('Cannot save an empty configuration object');

  JSONString := JSONObject.ToJSON;
  TempFileName := FileName + '.tmp';
  BackupFileName := FileName + '.bak';

  try
    try
      TFile.WriteAllText(TempFileName, JSONString, TEncoding.UTF8);

      // Keep the previous valid configuration before replacing it.
      if TFile.Exists(FileName) then
        TFile.Copy(FileName, BackupFileName, True);

      if not MoveFileEx(PChar(TempFileName), PChar(FileName),
        MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
        RaiseLastOSError;
    finally
      if TFile.Exists(TempFileName) then
        TFile.Delete(TempFileName);
    end;
  except
    on E: Exception do
    begin
      LogMessage('ERROR', 'config.save', E.Message);
      raise;
    end;
  end;

  LogMessage('INFO', 'config.save', 'Configuration saved successfully');
end;

function load_json_from_file(const FileName: string): TJSONObject;
var
  JSONString: string;
  JSONValue: TJSONValue;
  BackupFileName: string;
begin
  if not TFile.Exists(FileName) then
  begin
    Result := TJSONObject.Create;
    Exit;
  end;

  JSONString := TFile.ReadAllText(FileName, TEncoding.UTF8);
  JSONValue := nil;
  try
    try
      JSONValue := TJSONObject.ParseJSONValue(JSONString);
      if not (JSONValue is TJSONObject) then
        raise Exception.Create('The configuration root must be a JSON object');

      Result := TJSONObject(JSONValue);
      JSONValue := nil;
    except
      on E: Exception do
      begin
        BackupFileName := FileName + '.corrupt-' +
          FormatDateTime('yyyymmdd-hhnnss', Now) + '.bak';
        try
          TFile.Copy(FileName, BackupFileName, False);
          LogMessage('WARN', 'config.recovery',
            'Invalid configuration backed up to ' + BackupFileName);
        except
          on BackupError: Exception do
          begin
            LogMessage('ERROR', 'config.recovery', BackupError.Message);
            raise Exception.CreateFmt(
              'Configuration is invalid (%s), and its backup failed (%s). Original file was not replaced.',
              [E.Message, BackupError.Message]);
          end;
        end;

        Result := TJSONObject.Create;
      end;
    end;
  finally
    JSONValue.Free;
  end;
end;

procedure parse_json(JSONObj: TJSONObject; var MySettings: TMySettings);
var
  SettingsObj, ConfigObj, ExclusionObj, ItemObj: TJSONObject;
  Pair: TJSONPair;
  Key: string;
  SettingItem: TSettingItem;
begin
  if not Assigned(JSONObj) then
    raise Exception.Create('Cannot parse an empty configuration object');

  MigrateConfig(JSONObj);
  MySettings.Settings := TDictionary<string, TSettingItem>.Create;
  MySettings.Order := TList<string>.Create;
  SettingsObj := EnsureObjectSection(JSONObj, 'settings');

  // Parse each entry independently. A malformed item must not discard the rest.
  for Pair in SettingsObj do
  begin
    Key := Pair.JsonString.Value;
    if not (Pair.JsonValue is TJSONObject) then
    begin
      LogMessage('WARN', 'config.entry',
        'Skipped malformed launcher entry: ' + Key);
      Continue;
    end;

    ItemObj := TJSONObject(Pair.JsonValue);
    SettingItem.image_file_name := JsonTextOrDefault(ItemObj, 'imagefilename', '');
    SettingItem.FilePath := JsonTextOrDefault(ItemObj, 'path', '');
    SettingItem._tip := JsonTextOrDefault(ItemObj, 'tooltip', '');
    SettingItem.Is_path_valid := True;
    SettingItem.memory_image := nil;

    if (SettingItem.image_file_name <> '') and (SettingItem.FilePath <> '') then
    begin
      if not MySettings.Settings.ContainsKey(Key) then
        MySettings.Order.Add(Key);
      MySettings.Settings.AddOrSetValue(Key, SettingItem);
    end;
  end;

  EnsureConfigDefaults(JSONObj);
  ConfigObj := TJSONObject(JSONObj.GetValue('config'));

  MySettings.Config.Left := JsonIntegerOrDefault(ConfigObj, 'left', 0);
  MySettings.Config.Top := JsonIntegerOrDefault(ConfigObj, 'top', 0);
  MySettings.Config.nodesize := JsonIntegerOrDefault(ConfigObj, 'nodesize', 68);
  if (MySettings.Config.nodesize < 24) or (MySettings.Config.nodesize > 256) then
    MySettings.Config.nodesize := 68;

  MySettings.Config.Shortcut := JsonTextOrDefault(ConfigObj, 'shortcut', '');
  MySettings.Config.translator := JsonTextOrDefault(ConfigObj, 'translator', 'https://fanyi.sogou.com');
  MySettings.Config.definestart := JsonTextOrDefault(ConfigObj, 'definestart', 'true');
  MySettings.Config.debug := JsonTextOrDefault(ConfigObj, 'debug', 'false');
  MySettings.Config.web3d := JsonTextOrDefault(ConfigObj, 'web3d', 'false');
  MySettings.Config.layout := JsonTextOrDefault(ConfigObj, 'layout', 'left');
  MySettings.Config.style := JsonTextOrDefault(ConfigObj, 'style', 'style-1');
  MySettings.Config.autorun := JsonTextOrDefault(ConfigObj, 'autorun', 'false');

  ExclusionObj := EnsureObjectSection(JSONObj, 'exclusion');
  AddDefaultString(ExclusionObj, 'value',
    'TextInputHost.exe,ApplicationFrameHost.exe,WinBarOS.exe,SystemSettings.exe');
  MySettings.Exclusion.Value := JsonTextOrDefault(ExclusionObj, 'value', '');
end;

end.
