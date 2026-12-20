unit u_log;

interface

procedure LogMessage(const Level, Category, MessageText: string);

implementation

uses
  System.SysUtils, System.IOUtils, System.JSON, System.Classes;

procedure LogMessage(const Level, Category, MessageText: string);
var
  LogDirectory: string;
  LogFileName: string;
  Entry: TJSONObject;
begin
  Entry := nil;
  try
    LogDirectory := TPath.Combine(ExtractFilePath(ParamStr(0)), 'log');
    ForceDirectories(LogDirectory);
    LogFileName := TPath.Combine(LogDirectory, 'startx.log');

    Entry := TJSONObject.Create;
    Entry.AddPair('timestamp', FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz', Now));
    Entry.AddPair('level', Level);
    Entry.AddPair('category', Category);
    Entry.AddPair('message', MessageText);

    TFile.AppendAllText(LogFileName, Entry.ToJSON + sLineBreak, TEncoding.UTF8);
  except
    // Logging must never prevent StartX from starting or saving user settings.
  end;
  Entry.Free;
end;

end.
