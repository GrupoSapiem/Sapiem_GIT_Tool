unit SettingsUnit;

interface

uses
  System.SysUtils, System.Classes, System.IniFiles, System.IOUtils;

type
  TAppSettings = class
  private
    FContextMenu: Boolean;
    FOpacity: Integer;
    FAppendTimestamp: Boolean;
    FTimestampFormat: string;
    FLastFolder: string;
    FFontName: string;
    FFontSize: Integer;
    FListFontName: string;
    FListFontSize: Integer;
    FSaveLog: Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Assign(ASource: TAppSettings);
    procedure Load;
    procedure Save;
    procedure GetProfileNames(AInto: TStrings);
    function LoadProfile(const AName: string; AFileTypes,
      AFolderTypes: TStrings): Boolean;
    procedure SaveProfile(const AName: string; AFileTypes,
      AFolderTypes: TStrings);
    property ContextMenu: Boolean read FContextMenu write FContextMenu;
    property Opacity: Integer read FOpacity write FOpacity;
    property AppendTimestamp: Boolean read FAppendTimestamp write FAppendTimestamp;
    property TimestampFormat: string read FTimestampFormat write FTimestampFormat;
    property LastFolder: string read FLastFolder write FLastFolder;
    property FontName: string read FFontName write FFontName;
    property FontSize: Integer read FFontSize write FFontSize;
    property ListFontName: string read FListFontName write FListFontName;
    property ListFontSize: Integer read FListFontSize write FListFontSize;
    property SaveLog: Boolean read FSaveLog write FSaveLog;
  end;

  TProjectSettings = class
  private
    FRemoteUrl: string;
    FRemoteBranch: string;
    FFileTypes: TStringList;
    FFolderTypes: TStringList;
    FUsedCommands: TStringList;
    FIgnoredPaths: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Assign(ASource: TProjectSettings);
    procedure Load(const ARoot: string);
    procedure Save(const ARoot: string);
    property RemoteUrl: string read FRemoteUrl write FRemoteUrl;
    property RemoteBranch: string read FRemoteBranch write FRemoteBranch;
    property FileTypes: TStringList read FFileTypes;
    property FolderTypes: TStringList read FFolderTypes;
    property UsedCommands: TStringList read FUsedCommands;
    property IgnoredPaths: TStringList read FIgnoredPaths;
  end;

  TCustomCommand = record
    Name: string;
    Description: string;
    ArgsTemplate: string;
    Token: string;
    Prompt: string;
    Dangerous: Boolean;
    RefreshAfter: Boolean;
    UseScanFilter: Boolean;
    Group: Integer;
  end;
  TCustomCommandArray = array of TCustomCommand;

function ConfigFolder: string;
function SettingsFileName: string;
function ProfilesFileName: string;
function CommandsFileName: string;
function ProjectConfigFileName(const ARoot: string): string;
function ProjectLogFileName(const ARoot: string): string;
function FormatCommitStamp(const AFormat: string; ADateTime: TDateTime): string;
procedure ScanProjectTypes(const ARoot: string; AExtensions, AFolders: TStrings);
function SyncGitIgnore(const ARoot: string; AIgnoredPaths: TStrings;
  out AFileName: string): Boolean;
function LoadCustomCommands: TCustomCommandArray;
procedure SaveCustomCommands(const ACommands: TCustomCommandArray);
function ShowCommandEditorDialog(AOwner: TComponent;
  var ACommands: TCustomCommandArray): Boolean;
function ShowSettingsDialog(AOwner: TComponent; AGlobal: TAppSettings;
  AProject: TProjectSettings; const ARoot: string): Boolean;

implementation

uses
  System.Types, System.UITypes,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Layouts, FMX.StdCtrls,
  FMX.Edit, FMX.ComboEdit, FMX.ListBox, FMX.Objects, FMX.Graphics, FMX.Dialogs,
  FMX.TreeView, ThemeUnit, DialogsUnit;

function ConfigFolder: string;
begin
{$IFDEF MSWINDOWS}
  Result := System.IOUtils.TPath.Combine(GetEnvironmentVariable('APPDATA'), 'SapiemGUITool');
{$ELSE}
  Result := System.IOUtils.TPath.Combine(System.IOUtils.TPath.GetHomePath, '.config/SapiemGUITool');
{$ENDIF}
end;

function SettingsFileName: string;
begin
  Result := System.IOUtils.TPath.Combine(ConfigFolder, 'settings.ini');
end;

function ProfilesFileName: string;
begin
  Result := System.IOUtils.TPath.Combine(ConfigFolder, 'profiles.ini');
end;

function CommandsFileName: string;
begin
  Result := System.IOUtils.TPath.Combine(ConfigFolder, 'commands.ini');
end;

function LoadCustomCommands: TCustomCommandArray;
var
  Ini: TIniFile;
  LSections: TStringList;
  I, LCount: Integer;
  LName: string;
  LRec: TCustomCommand;
begin
  SetLength(Result, 0);
  try
    TDirectory.CreateDirectory(ConfigFolder);
    if not TFile.Exists(CommandsFileName) then
      Exit;
    LSections := TStringList.Create;
    try
      Ini := TIniFile.Create(CommandsFileName);
      try
        Ini.ReadSections(LSections);
        LCount := 0;
        for I := 0 to LSections.Count - 1 do
        begin
          LName := LSections[I];
          LRec.Name := Ini.ReadString(LName, 'Name', '');
          LRec.ArgsTemplate := Ini.ReadString(LName, 'Args', '');
          if (Trim(LRec.Name) = '') or (Trim(LRec.ArgsTemplate) = '') then
            Continue;
          LRec.Description := Ini.ReadString(LName, 'Description', '');
          LRec.Token := Ini.ReadString(LName, 'Token', '');
          LRec.Prompt := Ini.ReadString(LName, 'Prompt', '');
          LRec.Dangerous := Ini.ReadBool(LName, 'Dangerous', False);
          LRec.RefreshAfter := Ini.ReadBool(LName, 'RefreshAfter', False);
          LRec.UseScanFilter := Ini.ReadBool(LName, 'ScanFilter', False);
          LRec.Group := Ini.ReadInteger(LName, 'Group', 0);
          SetLength(Result, LCount + 1);
          Result[LCount] := LRec;
          Inc(LCount);
        end;
      finally
        Ini.Free;
      end;
    finally
      LSections.Free;
    end;
  except
    SetLength(Result, 0);
  end;
end;

procedure SaveCustomCommands(const ACommands: TCustomCommandArray);
var
  Ini: TIniFile;
  I: Integer;
  LName: string;
begin
  try
    TDirectory.CreateDirectory(ConfigFolder);
    if TFile.Exists(CommandsFileName) then
      TFile.Delete(CommandsFileName);
    Ini := TIniFile.Create(CommandsFileName);
    try
      for I := 0 to High(ACommands) do
      begin
        if (Trim(ACommands[I].Name) = '') or
          (Trim(ACommands[I].ArgsTemplate) = '') then
          Continue;
        LName := 'Command' + IntToStr(I + 1);
        Ini.WriteString(LName, 'Name', ACommands[I].Name);
        Ini.WriteString(LName, 'Description', ACommands[I].Description);
        Ini.WriteString(LName, 'Args', ACommands[I].ArgsTemplate);
        Ini.WriteString(LName, 'Token', ACommands[I].Token);
        Ini.WriteString(LName, 'Prompt', ACommands[I].Prompt);
        Ini.WriteBool(LName, 'Dangerous', ACommands[I].Dangerous);
        Ini.WriteBool(LName, 'RefreshAfter', ACommands[I].RefreshAfter);
        Ini.WriteBool(LName, 'ScanFilter', ACommands[I].UseScanFilter);
        Ini.WriteInteger(LName, 'Group', ACommands[I].Group);
      end;
    finally
      Ini.Free;
    end;
  except
  end;
end;

function RootProjectConfigFileName(const ARoot: string): string;
begin
  Result := System.IOUtils.TPath.Combine(ARoot, '.sapiemgit.ini');
end;

function ProjectConfigFileName(const ARoot: string): string;
var
  LGit: string;
begin
  LGit := System.IOUtils.TPath.Combine(ARoot, '.git');
  if System.IOUtils.TDirectory.Exists(LGit) then
    Result := System.IOUtils.TPath.Combine(LGit, 'sapiemgit.ini')
  else
    Result := RootProjectConfigFileName(ARoot);
end;

function ExistingProjectConfigFileName(const ARoot: string): string;
begin
  Result := ProjectConfigFileName(ARoot);
  if not System.IOUtils.TFile.Exists(Result) and
    System.IOUtils.TFile.Exists(RootProjectConfigFileName(ARoot)) then
    Result := RootProjectConfigFileName(ARoot);
end;

function ProjectLogFileName(const ARoot: string): string;
var
  LGit: string;
begin
  LGit := System.IOUtils.TPath.Combine(ARoot, '.git');
  if System.IOUtils.TDirectory.Exists(LGit) then
    Result := System.IOUtils.TPath.Combine(LGit, 'sapiemgit.log')
  else
    Result := System.IOUtils.TPath.Combine(ARoot, '.sapiemgit.log');
end;

function SyncGitIgnore(const ARoot: string; AIgnoredPaths: TStrings;
  out AFileName: string): Boolean;
const
  CBegin = '# >>> Sapiem GIT Tool';
  CEnd = '# <<< Sapiem GIT Tool';
var
  LExisting, LBlock: TStringList;
  I, LStart, LEnd: Integer;
  LValue: string;
begin
  Result := False;
  AFileName := System.IOUtils.TPath.Combine(ARoot, '.gitignore');
  if Trim(ARoot) = '' then
    Exit;
  try
    LBlock := TStringList.Create;
    try
      LBlock.Add(CBegin + ' - archivos excluidos (no editar esta seccion) >>>');
      if AIgnoredPaths <> nil then
        for I := 0 to AIgnoredPaths.Count - 1 do
        begin
          LValue := Trim(AIgnoredPaths[I]).Replace('\', '/');
          while (LValue <> '') and (LValue[1] = '/') do
            Delete(LValue, 1, 1);
          if LValue = '' then
            Continue;
          LBlock.Add('/' + LValue);
        end;
      LBlock.Add('__history/');
      LBlock.Add('__recovery/');
      LBlock.Add('.sapiemgit.ini');
      LBlock.Add('.sapiemgit.log');
      LBlock.Add(CEnd);

      LExisting := TStringList.Create;
      try
        if System.IOUtils.TFile.Exists(AFileName) then
          LExisting.LoadFromFile(AFileName, TEncoding.UTF8);

        LStart := -1;
        LEnd := -1;
        for I := 0 to LExisting.Count - 1 do
        begin
          if Copy(LExisting[I], 1, Length(CBegin)) = CBegin then
            LStart := I
          else if (LStart >= 0) and
            (Copy(LExisting[I], 1, Length(CEnd)) = CEnd) then
          begin
            LEnd := I;
            Break;
          end;
        end;
        if LStart >= 0 then
        begin
          if LEnd < 0 then
            LEnd := LExisting.Count - 1;
          for I := LEnd downto LStart do
            LExisting.Delete(I);
        end;

        while (LExisting.Count > 0) and
          (Trim(LExisting[LExisting.Count - 1]) = '') do
          LExisting.Delete(LExisting.Count - 1);
        if LExisting.Count > 0 then
          LExisting.Add('');
        LExisting.AddStrings(LBlock);

        System.IOUtils.TDirectory.CreateDirectory(ARoot);
        LExisting.SaveToFile(AFileName, TEncoding.UTF8);
        Result := True;
      finally
        LExisting.Free;
      end;
    finally
      LBlock.Free;
    end;
  except
    Result := False;
  end;
end;

function FormatCommitStamp(const AFormat: string; ADateTime: TDateTime): string;
var
  I: Integer;
  Tok: string;
  PrevWasHour: Boolean;
begin
  Result := '';
  PrevWasHour := False;
  I := 1;
  while I <= Length(AFormat) do
  begin
    Tok := Copy(AFormat, I, 2).ToLower;
    if Copy(AFormat, I, 4).ToLower = 'yyyy' then
    begin
      Result := Result + FormatDateTime('yyyy', ADateTime);
      Inc(I, 4);
      PrevWasHour := False;
    end
    else if Tok = 'yy' then
    begin
      Result := Result + FormatDateTime('yy', ADateTime);
      Inc(I, 2);
      PrevWasHour := False;
    end
    else if Tok = 'dd' then
    begin
      Result := Result + FormatDateTime('dd', ADateTime);
      Inc(I, 2);
      PrevWasHour := False;
    end
    else if Tok = 'hh' then
    begin
      Result := Result + FormatDateTime('hh', ADateTime);
      Inc(I, 2);
      PrevWasHour := True;
    end
    else if Tok = 'nn' then
    begin
      Result := Result + FormatDateTime('nn', ADateTime);
      Inc(I, 2);
      PrevWasHour := False;
    end
    else if Tok = 'ss' then
    begin
      Result := Result + FormatDateTime('ss', ADateTime);
      Inc(I, 2);
      PrevWasHour := False;
    end
    else if Tok = 'mm' then
    begin
      if PrevWasHour then
        Result := Result + FormatDateTime('nn', ADateTime)
      else
        Result := Result + FormatDateTime('mm', ADateTime);
      Inc(I, 2);
      PrevWasHour := False;
    end
    else
    begin
      Result := Result + AFormat[I];
      Inc(I);
      PrevWasHour := False;
    end;
  end;
end;

procedure ScanProjectTypes(const ARoot: string; AExtensions, AFolders: TStrings);
var
  LExt, LFold: TStringList;

  procedure Walk(const ADir: string; ADepth: Integer);
  var
    SR: TSearchRec;
  begin
    if ADepth > 10 then
      Exit;
    if FindFirst(System.IOUtils.TPath.Combine(ADir, '*'), faAnyFile, SR) = 0 then
    try
      repeat
        if (SR.Name = '.') or (SR.Name = '..') then
          Continue;
        if (SR.Attr and faDirectory) <> 0 then
        begin
          if (SR.Name = '.git') or (SR.Name = '__history') or
            (SR.Name = '__recovery') then
            Continue;
          LFold.Add(SR.Name + '/');
          Walk(System.IOUtils.TPath.Combine(ADir, SR.Name), ADepth + 1);
        end
        else
        begin
          var LExtName := ExtractFileExt(SR.Name).ToLower;
          if LExtName <> '' then
            LExt.Add(LExtName);
        end;
      until FindNext(SR) <> 0;
    finally
      System.SysUtils.FindClose(SR);
    end;
  end;

begin
  AExtensions.BeginUpdate;
  AFolders.BeginUpdate;
  LExt := TStringList.Create;
  LFold := TStringList.Create;
  try
    LExt.Sorted := True;
    LExt.Duplicates := dupIgnore;
    LFold.Sorted := True;
    LFold.Duplicates := dupIgnore;
    if TDirectory.Exists(ARoot) then
      Walk(ARoot, 0);
    AExtensions.Assign(LExt);
    AFolders.Assign(LFold);
  finally
    LExt.Free;
    LFold.Free;
    AExtensions.EndUpdate;
    AFolders.EndUpdate;
  end;
end;

{ TAppSettings }

constructor TAppSettings.Create;
begin
  inherited Create;
  FContextMenu := False;
  FOpacity := 90;
  FAppendTimestamp := True;
  FTimestampFormat := 'yyyy-mm-dd hhmmss';
  FLastFolder := '';
{$IFDEF MSWINDOWS}
  FFontName := 'Segoe UI';
  FListFontName := 'Consolas';
{$ELSE}
  FFontName := 'DejaVu Sans';
  FListFontName := 'DejaVu Sans Mono';
{$ENDIF}
  FFontSize := 12;
  FListFontSize := 12;
  FSaveLog := True;
end;

destructor TAppSettings.Destroy;
begin
  inherited;
end;

procedure TAppSettings.Assign(ASource: TAppSettings);
begin
  if ASource = nil then
    Exit;
  FContextMenu := ASource.FContextMenu;
  FOpacity := ASource.FOpacity;
  FAppendTimestamp := ASource.FAppendTimestamp;
  FTimestampFormat := ASource.FTimestampFormat;
  FLastFolder := ASource.FLastFolder;
  FFontName := ASource.FFontName;
  FFontSize := ASource.FFontSize;
  FListFontName := ASource.FListFontName;
  FListFontSize := ASource.FListFontSize;
  FSaveLog := ASource.FSaveLog;
end;

procedure TAppSettings.Load;
var
  Ini: TIniFile;
begin
  try
    TDirectory.CreateDirectory(ConfigFolder);
    Ini := TIniFile.Create(SettingsFileName);
    try
      FContextMenu := Ini.ReadBool('General', 'ContextMenu', FContextMenu);
      FOpacity := Ini.ReadInteger('General', 'Opacity', FOpacity);
      FAppendTimestamp := Ini.ReadBool('Commit', 'AppendTimestamp',
        FAppendTimestamp);
      FTimestampFormat := Ini.ReadString('Commit', 'TimestampFormat',
        FTimestampFormat);
      FLastFolder := Ini.ReadString('General', 'LastFolder', FLastFolder);
      FFontName := Ini.ReadString('UI', 'FontName', FFontName);
      FFontSize := Ini.ReadInteger('UI', 'FontSize', FFontSize);
      if FFontSize < 9 then
        FFontSize := 9;
      if FFontSize > 20 then
        FFontSize := 20;
      FListFontName := Ini.ReadString('UI', 'ListFontName', FListFontName);
      FListFontSize := Ini.ReadInteger('UI', 'ListFontSize', FListFontSize);
      if FListFontSize < 9 then
        FListFontSize := 9;
      if FListFontSize > 20 then
        FListFontSize := 20;
      FSaveLog := Ini.ReadBool('General', 'SaveLog', FSaveLog);
    finally
      Ini.Free;
    end;
  except
  end;
end;

procedure TAppSettings.Save;
var
  Ini: TIniFile;
begin
  try
    TDirectory.CreateDirectory(ConfigFolder);
    Ini := TIniFile.Create(SettingsFileName);
    try
      Ini.WriteBool('General', 'ContextMenu', FContextMenu);
      Ini.WriteInteger('General', 'Opacity', FOpacity);
      Ini.WriteBool('Commit', 'AppendTimestamp', FAppendTimestamp);
      Ini.WriteString('Commit', 'TimestampFormat', FTimestampFormat);
      Ini.WriteString('General', 'LastFolder', FLastFolder);
      Ini.WriteString('UI', 'FontName', FFontName);
      Ini.WriteInteger('UI', 'FontSize', FFontSize);
      Ini.WriteString('UI', 'ListFontName', FListFontName);
      Ini.WriteInteger('UI', 'ListFontSize', FListFontSize);
      Ini.WriteBool('General', 'SaveLog', FSaveLog);
    finally
      Ini.Free;
    end;
  except
  end;
end;

procedure TAppSettings.GetProfileNames(AInto: TStrings);
var
  Ini: TIniFile;
begin
  AInto.Clear;
  try
    TDirectory.CreateDirectory(ConfigFolder);
    Ini := TIniFile.Create(ProfilesFileName);
    try
      Ini.ReadSections(AInto);
    finally
      Ini.Free;
    end;
  except
  end;
end;

function TAppSettings.LoadProfile(const AName: string; AFileTypes,
  AFolderTypes: TStrings): Boolean;
var
  Ini: TIniFile;
  LSections: TStringList;
begin
  Result := False;
  try
    TDirectory.CreateDirectory(ConfigFolder);
    Ini := TIniFile.Create(ProfilesFileName);
    try
      LSections := TStringList.Create;
      try
        Ini.ReadSections(LSections);
        if LSections.IndexOf(AName) < 0 then
          Exit;
      finally
        LSections.Free;
      end;
      AFileTypes.CommaText := Ini.ReadString(AName, 'FileTypes', '');
      AFolderTypes.CommaText := Ini.ReadString(AName, 'FolderTypes', '');
      Result := True;
    finally
      Ini.Free;
    end;
  except
    Result := False;
  end;
end;

procedure TAppSettings.SaveProfile(const AName: string; AFileTypes,
  AFolderTypes: TStrings);
var
  Ini: TIniFile;
begin
  if Trim(AName) = '' then
    Exit;
  try
    TDirectory.CreateDirectory(ConfigFolder);
    Ini := TIniFile.Create(ProfilesFileName);
    try
      Ini.WriteString(AName, 'FileTypes', AFileTypes.CommaText);
      Ini.WriteString(AName, 'FolderTypes', AFolderTypes.CommaText);
    finally
      Ini.Free;
    end;
  except
  end;
end;

{ TProjectSettings }

constructor TProjectSettings.Create;
begin
  inherited Create;
  FRemoteUrl := '';
  FRemoteBranch := 'main';
  FFileTypes := TStringList.Create;
  FFolderTypes := TStringList.Create;
  FUsedCommands := TStringList.Create;
  FUsedCommands.Sorted := True;
  FUsedCommands.Duplicates := dupIgnore;
  FIgnoredPaths := TStringList.Create;
end;

destructor TProjectSettings.Destroy;
begin
  FFileTypes.Free;
  FFolderTypes.Free;
  FUsedCommands.Free;
  FIgnoredPaths.Free;
  inherited;
end;

procedure TProjectSettings.Assign(ASource: TProjectSettings);
begin
  if ASource = nil then
    Exit;
  FRemoteUrl := ASource.FRemoteUrl;
  FRemoteBranch := ASource.FRemoteBranch;
  FFileTypes.Assign(ASource.FFileTypes);
  FFolderTypes.Assign(ASource.FFolderTypes);
  FUsedCommands.Assign(ASource.FUsedCommands);
  FIgnoredPaths.Assign(ASource.FIgnoredPaths);
end;

procedure TProjectSettings.Load(const ARoot: string);
var
  Ini: TIniFile;
  LFile, LItem: string;
  I, LCount: Integer;
begin
  FRemoteUrl := '';
  FRemoteBranch := 'main';
  FFileTypes.Clear;
  FFolderTypes.Clear;
  FUsedCommands.Clear;
  FIgnoredPaths.Clear;
  if ARoot = '' then
    Exit;
  LFile := ExistingProjectConfigFileName(ARoot);
  if not TFile.Exists(LFile) then
  begin
    if TFile.Exists(SettingsFileName) then
    try
      Ini := TIniFile.Create(SettingsFileName);
      try
        FFileTypes.CommaText := Ini.ReadString('Scan', 'FileTypes', '');
        FFolderTypes.CommaText := Ini.ReadString('Scan', 'FolderTypes', '');
        FUsedCommands.CommaText := Ini.ReadString('Commands', 'Used', '');
      finally
        Ini.Free;
      end;
    except
    end;
    Exit;
  end;
  try
    Ini := TIniFile.Create(LFile);
    try
      FRemoteUrl := Ini.ReadString('Remote', 'Url', '');
      FRemoteBranch := Ini.ReadString('Remote', 'Branch', 'main');
      FFileTypes.CommaText := Ini.ReadString('Scan', 'FileTypes', '');
      FFolderTypes.CommaText := Ini.ReadString('Scan', 'FolderTypes', '');
      FUsedCommands.CommaText := Ini.ReadString('Commands', 'Used', '');
      LCount := Ini.ReadInteger('Ignore', 'Count', 0);
      for I := 1 to LCount do
      begin
        LItem := Ini.ReadString('Ignore', 'Item' + IntToStr(I), '');
        if LItem <> '' then
          FIgnoredPaths.Add(LItem);
      end;
    finally
      Ini.Free;
    end;
  except
  end;
end;

procedure TProjectSettings.Save(const ARoot: string);
var
  Ini: TIniFile;
  LFile, LRoot: string;
  I: Integer;
begin
  if ARoot = '' then
    Exit;
  try
    LFile := ProjectConfigFileName(ARoot);
    Ini := TIniFile.Create(LFile);
    try
      Ini.WriteString('Remote', 'Url', FRemoteUrl);
      Ini.WriteString('Remote', 'Branch', FRemoteBranch);
      Ini.WriteString('Scan', 'FileTypes', FFileTypes.CommaText);
      Ini.WriteString('Scan', 'FolderTypes', FFolderTypes.CommaText);
      Ini.WriteString('Commands', 'Used', FUsedCommands.CommaText);
      Ini.WriteInteger('Ignore', 'Count', FIgnoredPaths.Count);
      for I := 0 to FIgnoredPaths.Count - 1 do
        Ini.WriteString('Ignore', 'Item' + IntToStr(I + 1), FIgnoredPaths[I]);
    finally
      Ini.Free;
    end;
    LRoot := RootProjectConfigFileName(ARoot);
    if (LFile <> LRoot) and TFile.Exists(LRoot) then
      TFile.Delete(LRoot);
  except
  end;
end;

{ TSettingsForm }

type
  TSettingsForm = class(TForm)
  private
    FSource: TAppSettings;
    FProjSource: TProjectSettings;
    FWork: TAppSettings;
    FProj: TProjectSettings;
    FRoot: string;
    FOpacityBar: TTrackBar;
    FOpacityLabel: TLabel;
    FFontCombo: TComboEdit;
    FFontSizeBar: TTrackBar;
    FFontSizeLabel: TLabel;
    FListFontCombo: TComboEdit;
    FListFontSizeBar: TTrackBar;
    FListFontSizeLabel: TLabel;
    FTimestampCheck: TCheckBox;
    FFormatCombo: TComboEdit;
    FRemoteEdit: TEdit;
    FBranchEdit: TEdit;
    FContextCheck: TCheckBox;
    FSaveLogCheck: TCheckBox;
    FTypeTree: TTreeView;
    FTreeSync: Boolean;
    FProfileCombo: TComboBox;
    FProfileLoading: Boolean;
    procedure BtnSaveClick(Sender: TObject);
    procedure BtnCancelClick(Sender: TObject);
    procedure OpacityChange(Sender: TObject);
    procedure ReloadTypes(Sender: TObject);
    procedure MarkAllClick(Sender: TObject);
    procedure UnmarkAllClick(Sender: TObject);
    procedure BuildTypeTree;
    procedure AddTreeDir(AParent: TTreeViewItem; const ADir, ARelPrefix: string;
      AIgnores: TStringList; AParentIgnored: Boolean);
    function NewTreeItem(AParent: TTreeViewItem; const AText, ARel: string;
      AChecked: Boolean): TTreeViewItem;
    procedure TreeChangeCheck(Sender: TObject);
    procedure SetSubtreeChecked(AItem: TTreeViewItem; AChecked: Boolean);
    procedure SetAllTreeChecked(AChecked: Boolean);
    procedure CollectTreeIgnores(ADest: TStrings);
    procedure CollectItemIgnores(AItem: TTreeViewItem; ADest: TStrings);
    function HasCheckedDescendant(AItem: TTreeViewItem): Boolean;
    procedure BuildTitleBar;
    procedure TitleMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Single);
    procedure BuildUI;
    procedure UpdateOpacityLabel;
    procedure FontChanged(Sender: TObject);
    procedure ListFontChanged(Sender: TObject);
    procedure UpdateFontSizeLabel;
    procedure UpdateListFontSizeLabel;
    procedure BtnEditCommandsClick(Sender: TObject);
    procedure CheckBoxKeyDown(Sender: TObject; var Key: Word;
      var KeyChar: Char; Shift: TShiftState);
    procedure TreeKeyDown(Sender: TObject; var Key: Word;
      var KeyChar: Char; Shift: TShiftState);
    procedure TreeItemKeyDown(Sender: TObject; var Key: Word;
      var KeyChar: Char; Shift: TShiftState);
    procedure ProfileComboChange(Sender: TObject);
    procedure ProfileSaveClick(Sender: TObject);
    procedure RefreshProfileCombo;
    procedure ApplyProfileExtensions(const AName: string);
    function ApplyExtensionsToItem(AItem: TTreeViewItem;
      AExt: TStringList): Boolean;
    procedure ExpandAllItems(AItem: TTreeViewItem);
    procedure CollectCheckedExtensions(ADest: TStrings);
    procedure CollectCheckedExtsFromItem(AItem: TTreeViewItem; ADest: TStrings);
  public
    constructor Create(AOwner: TComponent; AGlobal: TAppSettings;
      AProject: TProjectSettings; const ARoot: string); reintroduce;
    destructor Destroy; override;
  end;

  TCommandsForm = class(TForm)
  private
    FItems: TCustomCommandArray;
    FResult: TCustomCommandArray;
    FSelected: Integer;
    FLoading: Boolean;
    FList: TListBox;
    FNameEdit, FDescEdit, FArgsEdit, FPromptEdit: TEdit;
    FGroupCombo, FTokenCombo: TComboBox;
    FDangerCheck, FRefreshCheck, FScanCheck: TCheckBox;
    FBtnDelete: TFlatButton;
    procedure CheckBoxKeyDown(Sender: TObject; var Key: Word;
      var KeyChar: Char; Shift: TShiftState);
    procedure BuildTitleBar;
    procedure TitleMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Single);
    procedure BuildUI;
    procedure RefreshList;
    procedure LoadSelected;
    procedure CommitSelected;
    procedure SetFieldsEnabled(AEnabled: Boolean);
    procedure ListChange(Sender: TObject);
    procedure BtnAddClick(Sender: TObject);
    procedure BtnDeleteClick(Sender: TObject);
    procedure BtnSaveClick(Sender: TObject);
    procedure BtnCancelClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent;
      const ACommands: TCustomCommandArray); reintroduce;
    property Commands: TCustomCommandArray read FResult;
  end;

  TProfileSaveAction = (psaNone, psaNew, psaUpdate);

  TProfileNameDialog = class(TForm)
  private
    FCurrentProfile: string;
    FEdit: TEdit;
    FAction: TProfileSaveAction;
    FName: string;
    procedure BuildTitleBar;
    procedure TitleMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Single);
    procedure BuildUI;
    procedure BtnNewClick(Sender: TObject);
    procedure BtnUpdateClick(Sender: TObject);
    procedure BtnCancelClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent; const ACurrentProfile: string);
      reintroduce;
    property Action: TProfileSaveAction read FAction;
    property ProfileName: string read FName;
  end;

function NewLabel(AParent: TControl; const AText: string; AX, AY: Single;
  AColor: TAlphaColor = C_TEXT): TLabel;
begin
  Result := TLabel.Create(AParent);
  Result.Parent := AParent;
  Result.Text := AText;
  Result.AutoSize := True;
  Result.Position.X := AX;
  Result.Position.Y := AY;
  Result.TextSettings.FontColor := AColor;
  Result.TextSettings.WordWrap := False;
  Result.StyledSettings := Result.StyledSettings -
    [TStyledSetting.FontColor, TStyledSetting.Family, TStyledSetting.Size];
end;

function NewEdit(AParent: TControl; AX, AY, AWidth: Single): TEdit;
begin
  Result := TEdit.Create(AParent);
  Result.Parent := AParent;
  Result.Position.X := AX;
  Result.Position.Y := AY;
  Result.Width := AWidth;
  Result.Height := 32;
end;

function NewButton(AParent: TControl; const AText: string;
  AX, AY, AWidth: Single; APrimary: Boolean = False): TFlatButton;
begin
  Result := TFlatButton.Create(AParent);
  Result.Parent := AParent;
  Result.Text := AText;
  Result.Position.X := AX;
  Result.Position.Y := AY;
  Result.Width := AWidth;
  Result.Height := 34;
  if APrimary then
    Result.AccentColor := C_ACCENT;
end;

procedure FillFontCombo(ACombo: TComboEdit);
begin
  ACombo.Items.Add('Segoe UI');
  ACombo.Items.Add('Calibri');
  ACombo.Items.Add('Arial');
  ACombo.Items.Add('Tahoma');
  ACombo.Items.Add('Verdana');
  ACombo.Items.Add('Trebuchet MS');
  ACombo.Items.Add('Georgia');
  ACombo.Items.Add('Cascadia Mono');
  ACombo.Items.Add('Consolas');
  ACombo.Items.Add('Courier New');
  ACombo.Items.Add('DejaVu Sans');
  ACombo.Items.Add('DejaVu Sans Mono');
  ACombo.Items.Add('Liberation Sans');
  ACombo.Items.Add('Noto Sans');
  ACombo.Items.Add('Ubuntu');
end;

procedure TProfileNameDialog.BuildTitleBar;
var
  LTitleBar, LAccent: TRectangle;
  LDrag: TLayout;
  LTitle: TLabel;
  LClose: TFlatButton;
begin
  LTitleBar := TRectangle.Create(Self);
  LTitleBar.Parent := Self;
  LTitleBar.Align := TAlignLayout.Top;
  LTitleBar.Height := 44;
  LTitleBar.Fill.Color := C_TITLEBAR;
  LTitleBar.Stroke.Kind := TBrushKind.None;

  LAccent := TRectangle.Create(Self);
  LAccent.Parent := LTitleBar;
  LAccent.Align := TAlignLayout.Bottom;
  LAccent.Height := 2;
  LAccent.Fill.Color := C_ACCENT;
  LAccent.Stroke.Kind := TBrushKind.None;
  LAccent.HitTest := False;

  LClose := TFlatButton.Create(Self);
  LClose.Parent := LTitleBar;
  LClose.Align := TAlignLayout.Right;
  LClose.Width := 46;
  LClose.Margins.Top := 5;
  LClose.Margins.Bottom := 5;
  LClose.Margins.Right := 4;
  LClose.Text := #$2715;
  LClose.Chromeless := True;
  LClose.Danger := True;
  LClose.TabStop := False;
  LClose.CanFocus := False;
  LClose.OnClick := BtnCancelClick;

  LDrag := TLayout.Create(Self);
  LDrag.Parent := Self;
  LDrag.Align := TAlignLayout.Client;
  LDrag.HitTest := True;
  LDrag.OnMouseDown := TitleMouseDown;

  LTitle := TLabel.Create(Self);
  LTitle.Parent := LDrag;
  LTitle.Align := TAlignLayout.Client;
  LTitle.Margins.Left := 14;
  LTitle.Margins.Right := 8;
  LTitle.Text := 'Salvar perfil de estructura - Sapiem GIT Tool';
  LTitle.TextSettings.FontColor := C_TEXT;
  LTitle.TextSettings.Font.Style := [TFontStyle.fsBold];
  LTitle.TextSettings.VertAlign := TTextAlign.Center;
  LTitle.TextSettings.WordWrap := False;
  LTitle.TextSettings.Trimming := TTextTrimming.Character;
  LTitle.StyledSettings := LTitle.StyledSettings -
    [TStyledSetting.FontColor, TStyledSetting.Family, TStyledSetting.Size];
  LTitle.HitTest := False;
end;

procedure TProfileNameDialog.TitleMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Single);
begin
  if Button = TMouseButton.mbLeft then
    StartFormDrag(Self);
end;

procedure TProfileNameDialog.BuildUI;
var
  LMain, LButtons, LContent: TLayout;
  LBottom: TRectangle;
begin
  Caption := 'Salvar perfil de estructura - Sapiem GIT Tool';
  Width := 600;
  Height := 260;
  BorderStyle := TFmxFormBorderStyle.None;
  Position := TFormPosition.ScreenCenter;
  Fill.Color := C_BG;

  BuildTitleBar;

  LMain := TLayout.Create(Self);
  LMain.Parent := Self;
  LMain.Align := TAlignLayout.Client;

  LBottom := TRectangle.Create(LMain);
  LBottom.Parent := LMain;
  LBottom.Align := TAlignLayout.Bottom;
  LBottom.Height := 64;
  LBottom.Fill.Color := C_TITLEBAR;
  LBottom.Stroke.Kind := TBrushKind.None;

  LButtons := TLayout.Create(LBottom);
  LButtons.Parent := LBottom;
  LButtons.Align := TAlignLayout.Right;
  LButtons.Width := 452;
  LButtons.Margins.Right := 16;
  LButtons.Margins.Top := 14;
  LButtons.Margins.Bottom := 14;

  with NewButton(LButtons, 'Salvar nuevo', 0, 0, 140, True) do
    OnClick := BtnNewClick;

  with NewButton(LButtons, 'Actualizar actual', 150, 0, 156) do
    OnClick := BtnUpdateClick;

  with NewButton(LButtons, 'Cancelar', 316, 0, 120) do
    OnClick := BtnCancelClick;

  LContent := TLayout.Create(LMain);
  LContent.Parent := LMain;
  LContent.Align := TAlignLayout.Client;
  LContent.Margins.Left := 20;
  LContent.Margins.Top := 18;
  LContent.Margins.Right := 20;
  LContent.Margins.Bottom := 12;

  NewLabel(LContent,
    'Nombre del perfil (se guarda seg'#$FA'n los tipos de archivo marcados):',
    0, 0, C_TEXT_DIM);
  FEdit := NewEdit(LContent, 0, 30, 540);
  FEdit.Text := FCurrentProfile;

  ApplyAppFont(Self, AppFontFamily, AppFontSize);
end;

procedure TProfileNameDialog.BtnNewClick(Sender: TObject);
begin
  FName := Trim(FEdit.Text);
  if FName = '' then
  begin
    ShowMessage('Ingrese un nombre para el perfil.');
    FEdit.SetFocus;
    Exit;
  end;
  FAction := psaNew;
  ModalResult := mrOk;
end;

procedure TProfileNameDialog.BtnUpdateClick(Sender: TObject);
begin
  if Trim(FCurrentProfile) = '' then
  begin
    ShowMessage('No hay un perfil seleccionado en la lista para actualizar.');
    Exit;
  end;
  FName := FCurrentProfile;
  FAction := psaUpdate;
  ModalResult := mrOk;
end;

procedure TProfileNameDialog.BtnCancelClick(Sender: TObject);
begin
  FAction := psaNone;
  ModalResult := mrCancel;
end;

constructor TProfileNameDialog.Create(AOwner: TComponent;
  const ACurrentProfile: string);
begin
  inherited CreateNew(AOwner);
  FCurrentProfile := ACurrentProfile;
  FAction := psaNone;
  FName := '';
  BuildUI;
end;

function ShowProfileNameDialog(AOwner: TComponent;
  const ACurrentProfile: string; out AName: string): TProfileSaveAction;
var
  LForm: TProfileNameDialog;
begin
  AName := '';
  LForm := TProfileNameDialog.Create(AOwner, ACurrentProfile);
  try
    if LForm.ShowModal = mrOk then
    begin
      Result := LForm.Action;
      AName := LForm.ProfileName;
    end
    else
      Result := psaNone;
  finally
    LForm.Free;
  end;
end;

procedure TSettingsForm.TitleMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Single);
begin
  if Button = TMouseButton.mbLeft then
    StartFormDrag(Self);
end;

procedure TSettingsForm.BuildTitleBar;
var
  LTitleBar, LAccent: TRectangle;
  LDrag: TLayout;
  LTitle: TLabel;
  LClose: TFlatButton;
begin
  LTitleBar := TRectangle.Create(Self);
  LTitleBar.Parent := Self;
  LTitleBar.Align := TAlignLayout.Top;
  LTitleBar.Height := 44;
  LTitleBar.Fill.Color := C_TITLEBAR;
  LTitleBar.Stroke.Kind := TBrushKind.None;

  LAccent := TRectangle.Create(Self);
  LAccent.Parent := LTitleBar;
  LAccent.Align := TAlignLayout.Bottom;
  LAccent.Height := 2;
  LAccent.Fill.Color := C_ACCENT;
  LAccent.Stroke.Kind := TBrushKind.None;
  LAccent.HitTest := False;

  LClose := TFlatButton.Create(Self);
  LClose.Parent := LTitleBar;
  LClose.Align := TAlignLayout.Right;
  LClose.Width := 46;
  LClose.Margins.Top := 5;
  LClose.Margins.Bottom := 5;
  LClose.Margins.Right := 4;
  LClose.Text := #$2715;
  LClose.Chromeless := True;
  LClose.Danger := True;
  LClose.TabStop := False;
  LClose.CanFocus := False;
  LClose.OnClick := BtnCancelClick;

  LDrag := TLayout.Create(Self);
  LDrag.Parent := Self;
  LDrag.Align := TAlignLayout.Client;
  LDrag.HitTest := True;
  LDrag.OnMouseDown := TitleMouseDown;

  LTitle := TLabel.Create(Self);
  LTitle.Parent := LDrag;
  LTitle.Align := TAlignLayout.Client;
  LTitle.Margins.Left := 14;
  LTitle.Margins.Right := 8;
  LTitle.Text := 'Configuraci'#$F3'n - Sapiem GIT Tool';
  LTitle.TextSettings.FontColor := C_TEXT;
  LTitle.TextSettings.Font.Style := [TFontStyle.fsBold];
  LTitle.TextSettings.VertAlign := TTextAlign.Center;
  LTitle.TextSettings.WordWrap := False;
  LTitle.TextSettings.Trimming := TTextTrimming.Character;
  LTitle.StyledSettings := LTitle.StyledSettings -
    [TStyledSetting.FontColor, TStyledSetting.Family, TStyledSetting.Size];
  LTitle.HitTest := False;
end;

procedure TSettingsForm.BuildUI;
var
  LMain, LButtons, LLeft, LRight, LTreeHeader: TLayout;
  LBottom: TRectangle;
begin
  Caption := 'Configuraci'#$F3'n - Sapiem GIT Tool';
  Width := 980;
  Height := 720;
  BorderStyle := TFmxFormBorderStyle.None;
  Position := TFormPosition.ScreenCenter;
  Fill.Color := C_BG;

  BuildTitleBar;

  LMain := TLayout.Create(Self);
  LMain.Parent := Self;
  LMain.Align := TAlignLayout.Client;

  LBottom := TRectangle.Create(LMain);
  LBottom.Parent := LMain;
  LBottom.Align := TAlignLayout.Bottom;
  LBottom.Height := 64;
  LBottom.Fill.Color := C_TITLEBAR;
  LBottom.Stroke.Kind := TBrushKind.None;

  LButtons := TLayout.Create(LBottom);
  LButtons.Parent := LBottom;
  LButtons.Align := TAlignLayout.Right;
  LButtons.Width := 258;
  LButtons.Margins.Right := 16;
  LButtons.Margins.Top := 14;
  LButtons.Margins.Bottom := 14;

  with NewButton(LButtons, 'Guardar', 0, 0, 120, True) do
    OnClick := BtnSaveClick;
  with NewButton(LButtons, 'Cancelar', 138, 0, 120) do
    OnClick := BtnCancelClick;

  LLeft := TLayout.Create(LMain);
  LLeft.Parent := LMain;
  LLeft.Align := TAlignLayout.Left;
  LLeft.Width := 430;

  LRight := TLayout.Create(LMain);
  LRight.Parent := LMain;
  LRight.Align := TAlignLayout.Client;
  LRight.Margins.Left := 18;
  LRight.Margins.Top := 14;
  LRight.Margins.Right := 16;
  LRight.Margins.Bottom := 14;

  NewLabel(LLeft, 'Fuente de la interfaz:', 18, 14, C_TEXT_DIM);
  FFontCombo := TComboEdit.Create(LLeft);
  FFontCombo.Parent := LLeft;
  FFontCombo.Position.X := 18;
  FFontCombo.Position.Y := 38;
  FFontCombo.Width := 235;
  FFontCombo.Height := 32;
  FillFontCombo(FFontCombo);
  FFontCombo.Text := FWork.FontName;

  FFontSizeLabel := NewLabel(LLeft, '', 266, 14, C_TEXT_DIM);
  FFontSizeBar := TTrackBar.Create(LLeft);
  FFontSizeBar.Parent := LLeft;
  FFontSizeBar.Position.X := 266;
  FFontSizeBar.Position.Y := 38;
  FFontSizeBar.Width := 140;
  FFontSizeBar.Height := 34;
  FFontSizeBar.Min := 9;
  FFontSizeBar.Max := 20;
  FFontSizeBar.Value := FWork.FontSize;
  FFontSizeBar.OnChange := FontChanged;
  FFontCombo.OnChange := FontChanged;

  NewLabel(LLeft, 'Fuente de los listados:', 18, 84, C_TEXT_DIM);
  FListFontCombo := TComboEdit.Create(LLeft);
  FListFontCombo.Parent := LLeft;
  FListFontCombo.Position.X := 18;
  FListFontCombo.Position.Y := 108;
  FListFontCombo.Width := 235;
  FListFontCombo.Height := 32;
  FillFontCombo(FListFontCombo);
  FListFontCombo.Text := FWork.ListFontName;

  FListFontSizeLabel := NewLabel(LLeft, '', 266, 84, C_TEXT_DIM);
  FListFontSizeBar := TTrackBar.Create(LLeft);
  FListFontSizeBar.Parent := LLeft;
  FListFontSizeBar.Position.X := 266;
  FListFontSizeBar.Position.Y := 108;
  FListFontSizeBar.Width := 140;
  FListFontSizeBar.Height := 34;
  FListFontSizeBar.Min := 9;
  FListFontSizeBar.Max := 20;
  FListFontSizeBar.Value := FWork.ListFontSize;
  FListFontSizeBar.OnChange := ListFontChanged;
  FListFontCombo.OnChange := ListFontChanged;

  FOpacityLabel := NewLabel(LLeft, '', 18, 154, C_TEXT_DIM);
  FOpacityBar := TTrackBar.Create(LLeft);
  FOpacityBar.Parent := LLeft;
  FOpacityBar.Position.X := 18;
  FOpacityBar.Position.Y := 178;
  FOpacityBar.Width := 388;
  FOpacityBar.Height := 34;
  FOpacityBar.Min := 30;
  FOpacityBar.Max := 100;
  FOpacityBar.Value := FWork.Opacity;
  FOpacityBar.OnChange := OpacityChange;

  FTimestampCheck := TCheckBox.Create(LLeft);
  FTimestampCheck.Parent := LLeft;
  FTimestampCheck.Position.X := 18;
  FTimestampCheck.Position.Y := 222;
  FTimestampCheck.Width := 388;
  FTimestampCheck.Height := 28;
  FTimestampCheck.Text := 'Añadir fecha y hora al mensaje de commit';
  FTimestampCheck.IsChecked := FWork.AppendTimestamp;
  FTimestampCheck.StyledSettings := FTimestampCheck.StyledSettings -
    [TStyledSetting.FontColor, TStyledSetting.Family, TStyledSetting.Size];
  FTimestampCheck.TextSettings.FontColor := C_TEXT;
  FTimestampCheck.OnKeyDown := CheckBoxKeyDown;

  NewLabel(LLeft, 'Formato de fecha y hora:', 18, 258, C_TEXT_DIM);
  FFormatCombo := TComboEdit.Create(LLeft);
  FFormatCombo.Parent := LLeft;
  FFormatCombo.Position.X := 18;
  FFormatCombo.Position.Y := 282;
  FFormatCombo.Width := 388;
  FFormatCombo.Height := 32;
  FFormatCombo.Items.Add('yyyy-mm-dd hhmmss');
  FFormatCombo.Items.Add('yyyy-mm-dd');
  FFormatCombo.Items.Add('dd/mm/yyyy hh:nn');
  FFormatCombo.Items.Add('yyyy-mm-dd hh:nn:ss');
  FFormatCombo.Text := FWork.TimestampFormat;

  NewLabel(LLeft, 'URL del servidor remoto (origin) [proyecto]:', 18, 328, C_TEXT_DIM);
  FRemoteEdit := NewEdit(LLeft, 18, 352, 388);
  FRemoteEdit.Text := FProj.RemoteUrl;
  FRemoteEdit.TextPrompt := 'https://servidor/repositorio.git';

  NewLabel(LLeft, 'Rama remota por defecto [proyecto]:', 18, 396, C_TEXT_DIM);
  FBranchEdit := NewEdit(LLeft, 18, 420, 388);
  FBranchEdit.Text := FProj.RemoteBranch;
  FBranchEdit.TextPrompt := 'main';

  FContextCheck := TCheckBox.Create(LLeft);
  FContextCheck.Parent := LLeft;
  FContextCheck.Position.X := 18;
  FContextCheck.Position.Y := 464;
  FContextCheck.Width := 388;
  FContextCheck.Height := 28;
  FContextCheck.Text := 'Añadir al menú contextual de carpetas';
  FContextCheck.IsChecked := FWork.ContextMenu;
  FContextCheck.StyledSettings := FContextCheck.StyledSettings -
    [TStyledSetting.FontColor, TStyledSetting.Family, TStyledSetting.Size];
  FContextCheck.TextSettings.FontColor := C_TEXT;
  FContextCheck.OnKeyDown := CheckBoxKeyDown;

  FSaveLogCheck := TCheckBox.Create(LLeft);
  FSaveLogCheck.Parent := LLeft;
  FSaveLogCheck.Position.X := 18;
  FSaveLogCheck.Position.Y := 494;
  FSaveLogCheck.Width := 388;
  FSaveLogCheck.Height := 28;
  FSaveLogCheck.Text := 'Guardar historial del log por proyecto';
  FSaveLogCheck.IsChecked := FWork.SaveLog;
  FSaveLogCheck.StyledSettings := FSaveLogCheck.StyledSettings -
    [TStyledSetting.FontColor, TStyledSetting.Family, TStyledSetting.Size];
  FSaveLogCheck.TextSettings.FontColor := C_TEXT;
  FSaveLogCheck.OnKeyDown := CheckBoxKeyDown;

  with NewButton(LLeft, 'Volver a escanear la carpeta', 18, 528, 240) do
    OnClick := ReloadTypes;

  with NewButton(LLeft, 'Editar comandos...', 18, 570, 240) do
    OnClick := BtnEditCommandsClick;

  LTreeHeader := TLayout.Create(LRight);
  LTreeHeader.Parent := LRight;
  LTreeHeader.Align := TAlignLayout.Top;
  LTreeHeader.Height := 124;

  with NewLabel(LTreeHeader,
    'Desmarque lo que NO se sube a Git:',
    0, 2, C_TEXT_DIM) do
    TextSettings.WordWrap := False;

  with NewButton(LTreeHeader, 'Marcar todo', 0, 26, 130) do
    OnClick := MarkAllClick;

  with NewButton(LTreeHeader, 'Desmarcar todo', 140, 26, 146) do
    OnClick := UnmarkAllClick;

  NewLabel(LTreeHeader, 'Perfil de estructura:', 0, 64, C_TEXT_DIM);

  FProfileCombo := TComboBox.Create(LTreeHeader);
  FProfileCombo.Parent := LTreeHeader;
  FProfileCombo.Position.X := 0;
  FProfileCombo.Position.Y := 86;
  FProfileCombo.Width := 256;
  FProfileCombo.Height := 30;
  FProfileCombo.OnChange := ProfileComboChange;

  with NewButton(LTreeHeader, 'Salvar perfil', 266, 84, 150) do
    OnClick := ProfileSaveClick;

  FTypeTree := TTreeView.Create(LRight);
  FTypeTree.Parent := LRight;
  FTypeTree.Align := TAlignLayout.Client;
  FTypeTree.ShowCheckboxes := True;
  FTypeTree.OnChangeCheck := TreeChangeCheck;
  FTypeTree.Margins.Top := 4;
  FTypeTree.Margins.Bottom := 4;
  FTypeTree.OnKeyDown := TreeKeyDown;

  BuildTypeTree;
  RefreshProfileCombo;
  UpdateOpacityLabel;
  UpdateFontSizeLabel;
  UpdateListFontSizeLabel;
  FontChanged(nil);
end;

function TSettingsForm.NewTreeItem(AParent: TTreeViewItem;
  const AText, ARel: string; AChecked: Boolean): TTreeViewItem;
begin
  Result := TTreeViewItem.Create(FTypeTree);
  if AParent <> nil then
    Result.Parent := AParent
  else
    Result.Parent := FTypeTree;
  Result.Text := AText;
  Result.TagString := ARel;
  Result.IsChecked := AChecked;
  Result.TabStop := True;
  Result.OnKeyDown := TreeItemKeyDown;
end;

procedure TSettingsForm.AddTreeDir(AParent: TTreeViewItem;
  const ADir, ARelPrefix: string; AIgnores: TStringList;
  AParentIgnored: Boolean);
const
  CMaxDepth = 16;
var
  LDirs, LFiles: TStringList;
  I: Integer;
  LName, LRel: string;
  LItem: TTreeViewItem;
  LIgnored: Boolean;
  LDirArray, LFileArray: TArray<string>;
begin
  LDirs := TStringList.Create;
  LFiles := TStringList.Create;
  try
    try
      LDirArray := TDirectory.GetDirectories(ADir);
    except
      SetLength(LDirArray, 0);
    end;
    try
      LFileArray := TDirectory.GetFiles(ADir);
    except
      SetLength(LFileArray, 0);
    end;

    for I := 0 to High(LDirArray) do
    begin
      LName := System.SysUtils.ExtractFileName(
        System.SysUtils.ExcludeTrailingPathDelimiter(LDirArray[I]));
      if LName = '' then
        Continue;
      if SameText(LName, '.git') or SameText(LName, '__history') or
        SameText(LName, '__recovery') then
        Continue;
      LDirs.Add(LName);
    end;
    for I := 0 to High(LFileArray) do
    begin
      LName := System.SysUtils.ExtractFileName(LFileArray[I]);
      if LName = '' then
        Continue;
      if SameText(LName, '.gitignore') or SameText(LName, '.sapiemgit.ini') or
        SameText(LName, '.sapiemgit.log') then
        Continue;
      LFiles.Add(LName);
    end;
    LDirs.Sort;
    LFiles.Sort;

    for I := 0 to LDirs.Count - 1 do
    begin
      LName := LDirs[I];
      LRel := ARelPrefix + LName + '/';
      LIgnored := AParentIgnored or (AIgnores.IndexOf(LRel) >= 0);
      LItem := NewTreeItem(AParent, LName + '/', LRel, not LIgnored);
      if ARelPrefix.CountChar('/') < CMaxDepth then
        AddTreeDir(LItem, System.IOUtils.TPath.Combine(ADir, LName), LRel, AIgnores, LIgnored);
    end;

    for I := 0 to LFiles.Count - 1 do
    begin
      LName := LFiles[I];
      LRel := ARelPrefix + LName;
      LIgnored := AParentIgnored or (AIgnores.IndexOf(LRel) >= 0);
      NewTreeItem(AParent, LName, LRel, not LIgnored);
    end;
  finally
    LDirs.Free;
    LFiles.Free;
  end;
end;

procedure TSettingsForm.BuildTypeTree;
var
  LIgnores: TStringList;
  I: Integer;
  LValue: string;
begin
  if FTypeTree = nil then
    Exit;
  FTreeSync := True;
  try
    FTypeTree.Clear;
    LIgnores := TStringList.Create;
    try
      LIgnores.Sorted := True;
      LIgnores.Duplicates := dupIgnore;
      for I := 0 to FProj.IgnoredPaths.Count - 1 do
      begin
        LValue := Trim(FProj.IgnoredPaths[I]).Replace('\', '/');
        while (LValue <> '') and (LValue[1] = '/') do
          Delete(LValue, 1, 1);
        if LValue <> '' then
          LIgnores.Add(LValue);
      end;
      AddTreeDir(nil, FRoot, '', LIgnores, False);
    finally
      LIgnores.Free;
    end;
  finally
    FTreeSync := False;
  end;
end;

procedure TSettingsForm.SetSubtreeChecked(AItem: TTreeViewItem;
  AChecked: Boolean);
var
  I: Integer;
begin
  AItem.IsChecked := AChecked;
  for I := 0 to AItem.Count - 1 do
    SetSubtreeChecked(AItem[I], AChecked);
end;

procedure TSettingsForm.TreeChangeCheck(Sender: TObject);
var
  LItem: TTreeViewItem;
  I: Integer;
begin
  if FTreeSync then
    Exit;
  if not (Sender is TTreeViewItem) then
    Exit;
  LItem := TTreeViewItem(Sender);
  if (LItem.TagString = '') or
    (LItem.TagString[Length(LItem.TagString)] <> '/') then
    Exit;
  FTreeSync := True;
  try
    for I := 0 to LItem.Count - 1 do
      SetSubtreeChecked(LItem[I], LItem.IsChecked);
  finally
    FTreeSync := False;
  end;
end;

procedure TSettingsForm.SetAllTreeChecked(AChecked: Boolean);
var
  I: Integer;
begin
  if FTypeTree = nil then
    Exit;
  FTreeSync := True;
  try
    for I := 0 to FTypeTree.Count - 1 do
      SetSubtreeChecked(FTypeTree.Items[I], AChecked);
  finally
    FTreeSync := False;
  end;
end;

procedure TSettingsForm.MarkAllClick(Sender: TObject);
begin
  SetAllTreeChecked(True);
end;

procedure TSettingsForm.UnmarkAllClick(Sender: TObject);
begin
  SetAllTreeChecked(False);
end;

function TSettingsForm.HasCheckedDescendant(AItem: TTreeViewItem): Boolean;
var
  I: Integer;
begin
  for I := 0 to AItem.Count - 1 do
    if AItem[I].IsChecked or HasCheckedDescendant(AItem[I]) then
      Exit(True);
  Result := False;
end;

procedure TSettingsForm.CollectItemIgnores(AItem: TTreeViewItem;
  ADest: TStrings);
var
  I: Integer;
begin
  if not AItem.IsChecked then
  begin
    if (AItem.Count = 0) or (not HasCheckedDescendant(AItem)) then
    begin
      if AItem.TagString <> '' then
        ADest.Add(AItem.TagString);
      Exit;
    end;
  end;
  for I := 0 to AItem.Count - 1 do
    CollectItemIgnores(AItem[I], ADest);
end;

procedure TSettingsForm.CollectTreeIgnores(ADest: TStrings);
var
  I: Integer;
begin
  ADest.Clear;
  if FTypeTree = nil then
    Exit;
  for I := 0 to FTypeTree.Count - 1 do
    CollectItemIgnores(FTypeTree.Items[I], ADest);
end;

procedure TSettingsForm.UpdateOpacityLabel;
begin
  FOpacityLabel.Text := 'Opacidad de la ventana: ' +
    IntToStr(Round(FOpacityBar.Value)) + '%';
end;

procedure TSettingsForm.UpdateFontSizeLabel;
begin
  FFontSizeLabel.Text := 'Tamaño: ' + IntToStr(Round(FFontSizeBar.Value));
end;

procedure TSettingsForm.UpdateListFontSizeLabel;
begin
  FListFontSizeLabel.Text := 'Tamaño: ' + IntToStr(Round(FListFontSizeBar.Value));
end;

procedure TSettingsForm.FontChanged(Sender: TObject);
var
  LFamily: string;
begin
  UpdateFontSizeLabel;
  LFamily := Trim(FFontCombo.Text);
  if LFamily = '' then
    LFamily := FWork.FontName;
  ApplyAppFont(Self, LFamily, Round(FFontSizeBar.Value));
end;

procedure TSettingsForm.ListFontChanged(Sender: TObject);
begin
  UpdateListFontSizeLabel;
end;

procedure TSettingsForm.OpacityChange(Sender: TObject);
begin
  UpdateOpacityLabel;
end;

procedure TSettingsForm.ReloadTypes(Sender: TObject);
begin
  CollectTreeIgnores(FProj.IgnoredPaths);
  FWork.Opacity := Round(FOpacityBar.Value);
  BuildTypeTree;
end;

procedure TSettingsForm.BtnCancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

procedure TSettingsForm.BtnSaveClick(Sender: TObject);
begin
  CollectTreeIgnores(FProj.IgnoredPaths);
  FWork.Opacity := Round(FOpacityBar.Value);
  FWork.AppendTimestamp := FTimestampCheck.IsChecked;
  if Trim(FFormatCombo.Text) <> '' then
    FWork.TimestampFormat := Trim(FFormatCombo.Text);
  FProj.RemoteUrl := Trim(FRemoteEdit.Text);
  FProj.RemoteBranch := Trim(FBranchEdit.Text);
  FWork.ContextMenu := FContextCheck.IsChecked;
  FWork.SaveLog := FSaveLogCheck.IsChecked;
  if Trim(FFontCombo.Text) <> '' then
    FWork.FontName := Trim(FFontCombo.Text);
  FWork.FontSize := Round(FFontSizeBar.Value);
  if Trim(FListFontCombo.Text) <> '' then
    FWork.ListFontName := Trim(FListFontCombo.Text);
  FWork.ListFontSize := Round(FListFontSizeBar.Value);
  FSource.Assign(FWork);
  FProjSource.Assign(FProj);
  ModalResult := mrOk;
end;

constructor TSettingsForm.Create(AOwner: TComponent; AGlobal: TAppSettings;
  AProject: TProjectSettings; const ARoot: string);
begin
  inherited CreateNew(AOwner);
  FSource := AGlobal;
  FProjSource := AProject;
  FRoot := ARoot;
  FWork := TAppSettings.Create;
  FWork.Assign(AGlobal);
  FProj := TProjectSettings.Create;
  FProj.Assign(AProject);
  BuildUI;
end;

destructor TSettingsForm.Destroy;
begin
  FWork.Free;
  FProj.Free;
  inherited;
end;

procedure TSettingsForm.BtnEditCommandsClick(Sender: TObject);
var
  LCommands: TCustomCommandArray;
begin
  LCommands := LoadCustomCommands;
  if ShowCommandEditorDialog(Self, LCommands) then
    SaveCustomCommands(LCommands);
end;

procedure TSettingsForm.CheckBoxKeyDown(Sender: TObject; var Key: Word;
  var KeyChar: Char; Shift: TShiftState);
begin
  if Key = 32 then
  begin
    Key := 0;
    KeyChar := #0;
    if Sender is TCheckBox then
      TCheckBox(Sender).IsChecked := not TCheckBox(Sender).IsChecked;
  end;
end;

procedure TSettingsForm.TreeItemKeyDown(Sender: TObject; var Key: Word;
  var KeyChar: Char; Shift: TShiftState);
var
  LItem: TTreeViewItem;
begin
  if Key = 32 then
  begin
    Key := 0;
    KeyChar := #0;
    if Sender is TTreeViewItem then
    begin
      LItem := TTreeViewItem(Sender);
      LItem.IsChecked := not LItem.IsChecked;
    end;
  end;
end;

procedure TSettingsForm.TreeKeyDown(Sender: TObject; var Key: Word;
  var KeyChar: Char; Shift: TShiftState);
var
  LItem: TTreeViewItem;
begin
  if Key = 32 then
  begin
    Key := 0;
    KeyChar := #0;
    if Sender is TTreeView then
    begin
      LItem := TTreeView(Sender).Selected;
      if LItem <> nil then
        LItem.IsChecked := not LItem.IsChecked;
    end;
  end;
end;

procedure TSettingsForm.RefreshProfileCombo;
var
  LNames: TStringList;
  LKeep: string;
  I: Integer;
begin
  if FProfileCombo = nil then
    Exit;
  LKeep := '';
  if FProfileCombo.ItemIndex >= 0 then
    LKeep := FProfileCombo.Items[FProfileCombo.ItemIndex];
  FProfileLoading := True;
  try
    LNames := TStringList.Create;
    try
      FWork.GetProfileNames(LNames);
      FProfileCombo.Items.BeginUpdate;
      try
        FProfileCombo.Items.Clear;
        for I := 0 to LNames.Count - 1 do
          FProfileCombo.Items.Add(LNames[I]);
      finally
        FProfileCombo.Items.EndUpdate;
      end;
      if LKeep <> '' then
        FProfileCombo.ItemIndex := FProfileCombo.Items.IndexOf(LKeep)
      else
        FProfileCombo.ItemIndex := -1;
    finally
      LNames.Free;
    end;
  finally
    FProfileLoading := False;
  end;
end;

procedure TSettingsForm.ProfileComboChange(Sender: TObject);
begin
  if FProfileLoading then
    Exit;
  if FProfileCombo.ItemIndex < 0 then
    Exit;
  ApplyProfileExtensions(FProfileCombo.Items[FProfileCombo.ItemIndex]);
end;

function TSettingsForm.ApplyExtensionsToItem(AItem: TTreeViewItem;
  AExt: TStringList): Boolean;
var
  I: Integer;
  LIsFolder: Boolean;
  LAllChecked: Boolean;
  LExt: string;
begin
  LIsFolder := (AItem.TagString <> '') and
    (AItem.TagString[Length(AItem.TagString)] = '/');
  if not LIsFolder then
  begin
    LExt := ExtractFileExt(AItem.TagString).ToLower;
    Result := (LExt <> '') and (AExt.IndexOf(LExt) >= 0);
    AItem.IsChecked := Result;
    Exit;
  end;
  LAllChecked := AItem.Count > 0;
  for I := 0 to AItem.Count - 1 do
    if not ApplyExtensionsToItem(AItem[I], AExt) then
      LAllChecked := False;
  AItem.IsChecked := LAllChecked;
  Result := LAllChecked;
end;

procedure TSettingsForm.ExpandAllItems(AItem: TTreeViewItem);
var
  I: Integer;
begin
  AItem.Expand;
  for I := 0 to AItem.Count - 1 do
    ExpandAllItems(AItem[I]);
end;

procedure TSettingsForm.ApplyProfileExtensions(const AName: string);
var
  LExt, LFolderDummy: TStringList;
  I: Integer;
  LValue: string;
begin
  if (FTypeTree = nil) or (Trim(AName) = '') then
    Exit;
  LExt := TStringList.Create;
  LFolderDummy := TStringList.Create;
  try
    if not FWork.LoadProfile(AName, LExt, LFolderDummy) then
      Exit;
    for I := 0 to LExt.Count - 1 do
    begin
      LValue := Trim(LExt[I]).ToLower;
      if (LValue <> '') and (LValue[1] <> '.') then
        LValue := '.' + LValue;
      LExt[I] := LValue;
    end;
    FTreeSync := True;
    try
      for I := 0 to FTypeTree.Count - 1 do
        ApplyExtensionsToItem(FTypeTree.Items[I], LExt);
    finally
      FTreeSync := False;
    end;
    for I := 0 to FTypeTree.Count - 1 do
      ExpandAllItems(FTypeTree.Items[I]);
  finally
    LExt.Free;
    LFolderDummy.Free;
  end;
end;

procedure TSettingsForm.CollectCheckedExtsFromItem(AItem: TTreeViewItem;
  ADest: TStrings);
var
  I: Integer;
  LIsFolder: Boolean;
  LExt: string;
begin
  LIsFolder := (AItem.TagString <> '') and
    (AItem.TagString[Length(AItem.TagString)] = '/');
  if (not LIsFolder) and AItem.IsChecked then
  begin
    LExt := ExtractFileExt(AItem.TagString).ToLower;
    if (LExt <> '') and (ADest.IndexOf(LExt) < 0) then
      ADest.Add(LExt);
  end;
  for I := 0 to AItem.Count - 1 do
    CollectCheckedExtsFromItem(AItem[I], ADest);
end;

procedure TSettingsForm.CollectCheckedExtensions(ADest: TStrings);
var
  I: Integer;
begin
  ADest.Clear;
  if FTypeTree = nil then
    Exit;
  for I := 0 to FTypeTree.Count - 1 do
    CollectCheckedExtsFromItem(FTypeTree.Items[I], ADest);
end;

procedure TSettingsForm.ProfileSaveClick(Sender: TObject);
var
  LSelected, LName: string;
  LAction: TProfileSaveAction;
  LExt, LEmpty: TStringList;
begin
  LSelected := '';
  if FProfileCombo.ItemIndex >= 0 then
    LSelected := FProfileCombo.Items[FProfileCombo.ItemIndex];
  LAction := ShowProfileNameDialog(Self, LSelected, LName);
  if LAction = psaNone then
    Exit;
  LExt := TStringList.Create;
  LEmpty := TStringList.Create;
  try
    CollectCheckedExtensions(LExt);
    if LExt.Count = 0 then
    begin
      ShowMessage('Marque al menos un archivo con extensi'#$F3'n antes de ' +
        'guardar el perfil.');
      Exit;
    end;
    if Trim(LName) = '' then
      Exit;
    FWork.SaveProfile(LName, LExt, LEmpty);
    RefreshProfileCombo;
    FProfileLoading := True;
    try
      FProfileCombo.ItemIndex := FProfileCombo.Items.IndexOf(LName);
    finally
      FProfileLoading := False;
    end;
  finally
    LExt.Free;
    LEmpty.Free;
  end;
end;

{ TCommandsForm }

function CustomGroupTitle(AGroup: Integer): string;
begin
  case AGroup of
    1:
      Result := 'LOCAL';
    2:
      Result := 'REMOTO';
  else
    Result := 'GENERAL';
  end;
end;

procedure TCommandsForm.TitleMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Single);
begin
  if Button = TMouseButton.mbLeft then
    StartFormDrag(Self);
end;

procedure TCommandsForm.BuildTitleBar;
var
  LTitleBar, LAccent: TRectangle;
  LDrag: TLayout;
  LTitle: TLabel;
  LClose: TFlatButton;
begin
  LTitleBar := TRectangle.Create(Self);
  LTitleBar.Parent := Self;
  LTitleBar.Align := TAlignLayout.Top;
  LTitleBar.Height := 44;
  LTitleBar.Fill.Color := C_TITLEBAR;
  LTitleBar.Stroke.Kind := TBrushKind.None;

  LAccent := TRectangle.Create(Self);
  LAccent.Parent := LTitleBar;
  LAccent.Align := TAlignLayout.Bottom;
  LAccent.Height := 2;
  LAccent.Fill.Color := C_ACCENT;
  LAccent.Stroke.Kind := TBrushKind.None;
  LAccent.HitTest := False;

  LClose := TFlatButton.Create(Self);
  LClose.Parent := LTitleBar;
  LClose.Align := TAlignLayout.Right;
  LClose.Width := 46;
  LClose.Margins.Top := 5;
  LClose.Margins.Bottom := 5;
  LClose.Margins.Right := 4;
  LClose.Text := #$2715;
  LClose.Chromeless := True;
  LClose.Danger := True;
  LClose.TabStop := False;
  LClose.CanFocus := False;
  LClose.OnClick := BtnCancelClick;

  LDrag := TLayout.Create(Self);
  LDrag.Parent := Self;
  LDrag.Align := TAlignLayout.Client;
  LDrag.HitTest := True;
  LDrag.OnMouseDown := TitleMouseDown;

  LTitle := TLabel.Create(Self);
  LTitle.Parent := LDrag;
  LTitle.Align := TAlignLayout.Client;
  LTitle.Margins.Left := 14;
  LTitle.Margins.Right := 8;
  LTitle.Text := 'Editor de comandos - Sapiem GIT Tool';
  LTitle.TextSettings.FontColor := C_TEXT;
  LTitle.TextSettings.Font.Style := [TFontStyle.fsBold];
  LTitle.TextSettings.VertAlign := TTextAlign.Center;
  LTitle.TextSettings.WordWrap := False;
  LTitle.TextSettings.Trimming := TTextTrimming.Character;
  LTitle.StyledSettings := LTitle.StyledSettings -
    [TStyledSetting.FontColor, TStyledSetting.Family, TStyledSetting.Size];
  LTitle.HitTest := False;
end;

procedure TCommandsForm.BuildUI;
var
  LMain, LButtons, LLeft, LLeftHeader, LLeftButtons, LRight: TLayout;
  LBottom: TRectangle;
  LHint: TLabel;
begin
  Caption := 'Editor de comandos - Sapiem GIT Tool';
  Width := 940;
  Height := 660;
  BorderStyle := TFmxFormBorderStyle.None;
  Position := TFormPosition.ScreenCenter;
  Fill.Color := C_BG;

  BuildTitleBar;

  LMain := TLayout.Create(Self);
  LMain.Parent := Self;
  LMain.Align := TAlignLayout.Client;

  LBottom := TRectangle.Create(LMain);
  LBottom.Parent := LMain;
  LBottom.Align := TAlignLayout.Bottom;
  LBottom.Height := 64;
  LBottom.Fill.Color := C_TITLEBAR;
  LBottom.Stroke.Kind := TBrushKind.None;

  LButtons := TLayout.Create(LBottom);
  LButtons.Parent := LBottom;
  LButtons.Align := TAlignLayout.Right;
  LButtons.Width := 258;
  LButtons.Margins.Right := 16;
  LButtons.Margins.Top := 14;
  LButtons.Margins.Bottom := 14;

  with NewButton(LButtons, 'Guardar', 0, 0, 120, True) do
    OnClick := BtnSaveClick;
  with NewButton(LButtons, 'Cancelar', 138, 0, 120) do
    OnClick := BtnCancelClick;

  LLeft := TLayout.Create(LMain);
  LLeft.Parent := LMain;
  LLeft.Align := TAlignLayout.Left;
  LLeft.Width := 300;

  LLeftHeader := TLayout.Create(LLeft);
  LLeftHeader.Parent := LLeft;
  LLeftHeader.Align := TAlignLayout.Top;
  LLeftHeader.Height := 34;
  with NewLabel(LLeftHeader, 'Comandos personalizados', 14, 8, C_TEXT) do
    TextSettings.Font.Style := [TFontStyle.fsBold];

  LLeftButtons := TLayout.Create(LLeft);
  LLeftButtons.Parent := LLeft;
  LLeftButtons.Align := TAlignLayout.Bottom;
  LLeftButtons.Height := 48;
  with NewButton(LLeftButtons, 'Nuevo', 14, 7, 120) do
    OnClick := BtnAddClick;
  FBtnDelete := NewButton(LLeftButtons, 'Eliminar', 146, 7, 120);
  FBtnDelete.OnClick := BtnDeleteClick;

  FList := TListBox.Create(LLeft);
  FList.Parent := LLeft;
  FList.Align := TAlignLayout.Client;
  FList.Margins.Left := 14;
  FList.Margins.Top := 4;
  FList.Margins.Right := 14;
  FList.Margins.Bottom := 4;
  FList.ItemHeight := 30;
  FList.OnChange := ListChange;

  LRight := TLayout.Create(LMain);
  LRight.Parent := LMain;
  LRight.Align := TAlignLayout.Client;
  LRight.Margins.Left := 18;
  LRight.Margins.Top := 16;
  LRight.Margins.Right := 20;
  LRight.Margins.Bottom := 14;

  NewLabel(LRight, 'Nombre del comando:', 0, 0, C_TEXT_DIM);
  FNameEdit := NewEdit(LRight, 0, 22, 560);

  NewLabel(LRight, 'Grupo:', 0, 66, C_TEXT_DIM);
  FGroupCombo := TComboBox.Create(LRight);
  FGroupCombo.Parent := LRight;
  FGroupCombo.Position.X := 0;
  FGroupCombo.Position.Y := 88;
  FGroupCombo.Width := 220;
  FGroupCombo.Height := 32;
  FGroupCombo.Items.Add('General');
  FGroupCombo.Items.Add('Local');
  FGroupCombo.Items.Add('Remoto');

  NewLabel(LRight, 'Descripcion / ayuda:', 0, 132, C_TEXT_DIM);
  FDescEdit := NewEdit(LRight, 0, 154, 560);

  NewLabel(LRight, 'Comando (sin el "git" inicial):', 0, 198, C_TEXT_DIM);
  FArgsEdit := NewEdit(LRight, 0, 220, 560);

  NewLabel(LRight, 'Parametro solicitado (opcional):', 0, 264, C_TEXT_DIM);
  FTokenCombo := TComboBox.Create(LRight);
  FTokenCombo.Parent := LRight;
  FTokenCombo.Position.X := 0;
  FTokenCombo.Position.Y := 286;
  FTokenCombo.Width := 220;
  FTokenCombo.Height := 32;
  FTokenCombo.Items.Add('msg');
  FTokenCombo.Items.Add('branch');
  FTokenCombo.Items.Add('url');
  FTokenCombo.Items.Add('path');

  NewLabel(LRight, 'Texto de la solicitud:', 0, 330, C_TEXT_DIM);
  FPromptEdit := NewEdit(LRight, 0, 352, 560);

  FDangerCheck := TCheckBox.Create(LRight);
  FDangerCheck.Parent := LRight;
  FDangerCheck.Position.X := 0;
  FDangerCheck.Position.Y := 400;
  FDangerCheck.Width := 180;
  FDangerCheck.Height := 28;
  FDangerCheck.Text := 'Accion peligrosa';
  FDangerCheck.StyledSettings := FDangerCheck.StyledSettings -
    [TStyledSetting.FontColor, TStyledSetting.Family, TStyledSetting.Size];
  FDangerCheck.TextSettings.FontColor := C_TEXT;
  FDangerCheck.OnKeyDown := CheckBoxKeyDown;

  FRefreshCheck := TCheckBox.Create(LRight);
  FRefreshCheck.Parent := LRight;
  FRefreshCheck.Position.X := 190;
  FRefreshCheck.Position.Y := 400;
  FRefreshCheck.Width := 200;
  FRefreshCheck.Height := 28;
  FRefreshCheck.Text := 'Refrescar commits';
  FRefreshCheck.StyledSettings := FRefreshCheck.StyledSettings -
    [TStyledSetting.FontColor, TStyledSetting.Family, TStyledSetting.Size];
  FRefreshCheck.TextSettings.FontColor := C_TEXT;
  FRefreshCheck.OnKeyDown := CheckBoxKeyDown;

  FScanCheck := TCheckBox.Create(LRight);
  FScanCheck.Parent := LRight;
  FScanCheck.Position.X := 400;
  FScanCheck.Position.Y := 400;
  FScanCheck.Width := 180;
  FScanCheck.Height := 28;
  FScanCheck.Text := 'Filtrar por tipos';
  FScanCheck.StyledSettings := FScanCheck.StyledSettings -
    [TStyledSetting.FontColor, TStyledSetting.Family, TStyledSetting.Size];
  FScanCheck.TextSettings.FontColor := C_TEXT;
  FScanCheck.OnKeyDown := CheckBoxKeyDown;

  LHint := NewLabel(LRight,
    'Marcadores disponibles: {msg} mensaje, {branch} rama, {url} remoto, ' +
    '{path} ruta del proyecto. Ejemplo: push -u origin {branch} --force',
    0, 444, C_TEXT_DIM);
  LHint.AutoSize := False;
  LHint.Width := 560;
  LHint.Height := 60;
  LHint.TextSettings.WordWrap := True;
  LHint.TextSettings.VertAlign := TTextAlign.Leading;

  ApplyAppFont(Self, AppFontFamily, AppFontSize);

  FSelected := -1;
  if Length(FItems) > 0 then
    FSelected := 0;
  RefreshList;
  LoadSelected;
end;

procedure TCommandsForm.RefreshList;
var
  I: Integer;
  LText: string;
begin
  FLoading := True;
  try
    FList.Clear;
    for I := 0 to High(FItems) do
    begin
      LText := CustomGroupTitle(FItems[I].Group);
      if Trim(FItems[I].Name) <> '' then
        LText := LText + '  ·  ' + FItems[I].Name;
      FList.Items.Add(LText);
    end;
    if (FSelected >= 0) and (FSelected < FList.Count) then
      FList.ItemIndex := FSelected
    else
      FList.ItemIndex := -1;
  finally
    FLoading := False;
  end;
end;

procedure TCommandsForm.SetFieldsEnabled(AEnabled: Boolean);
begin
  FNameEdit.Enabled := AEnabled;
  FDescEdit.Enabled := AEnabled;
  FArgsEdit.Enabled := AEnabled;
  FPromptEdit.Enabled := AEnabled;
  FGroupCombo.Enabled := AEnabled;
  FTokenCombo.Enabled := AEnabled;
  FDangerCheck.Enabled := AEnabled;
  FRefreshCheck.Enabled := AEnabled;
  FScanCheck.Enabled := AEnabled;
  FBtnDelete.Enabled := AEnabled;
end;

procedure TCommandsForm.LoadSelected;
var
  R: TCustomCommand;
  LEnabled: Boolean;
begin
  LEnabled := (FSelected >= 0) and (FSelected <= High(FItems));
  FLoading := True;
  try
    if LEnabled then
    begin
      R := FItems[FSelected];
      FNameEdit.Text := R.Name;
      FDescEdit.Text := R.Description;
      FArgsEdit.Text := R.ArgsTemplate;
      if (R.Group < 0) or (R.Group > 2) then
        R.Group := 0;
      FGroupCombo.ItemIndex := R.Group;
      if Trim(R.Token) = '' then
        FTokenCombo.ItemIndex := -1
      else
        FTokenCombo.ItemIndex := FTokenCombo.Items.IndexOf(R.Token);
      FPromptEdit.Text := R.Prompt;
      FDangerCheck.IsChecked := R.Dangerous;
      FRefreshCheck.IsChecked := R.RefreshAfter;
      FScanCheck.IsChecked := R.UseScanFilter;
    end
    else
    begin
      FNameEdit.Text := '';
      FDescEdit.Text := '';
      FArgsEdit.Text := '';
      FGroupCombo.ItemIndex := -1;
      FTokenCombo.ItemIndex := -1;
      FPromptEdit.Text := '';
      FDangerCheck.IsChecked := False;
      FRefreshCheck.IsChecked := False;
      FScanCheck.IsChecked := False;
    end;
  finally
    FLoading := False;
  end;
  SetFieldsEnabled(LEnabled);
end;

procedure TCommandsForm.CommitSelected;
var
  R: TCustomCommand;
begin
  if (FSelected < 0) or (FSelected > High(FItems)) then
    Exit;
  R := FItems[FSelected];
  R.Name := Trim(FNameEdit.Text);
  R.Description := Trim(FDescEdit.Text);
  R.ArgsTemplate := Trim(FArgsEdit.Text);
  if FGroupCombo.ItemIndex >= 0 then
    R.Group := FGroupCombo.ItemIndex;
  if FTokenCombo.ItemIndex >= 0 then
    R.Token := FTokenCombo.Items[FTokenCombo.ItemIndex]
  else
    R.Token := '';
  R.Prompt := Trim(FPromptEdit.Text);
  R.Dangerous := FDangerCheck.IsChecked;
  R.RefreshAfter := FRefreshCheck.IsChecked;
  R.UseScanFilter := FScanCheck.IsChecked;
  FItems[FSelected] := R;
end;

procedure TCommandsForm.ListChange(Sender: TObject);
var
  LNew: Integer;
begin
  if FLoading then
    Exit;
  LNew := FList.ItemIndex;
  if LNew = FSelected then
    Exit;
  CommitSelected;
  FSelected := LNew;
  RefreshList;
  LoadSelected;
end;

procedure TCommandsForm.BtnAddClick(Sender: TObject);
begin
  CommitSelected;
  SetLength(FItems, Length(FItems) + 1);
  FItems[High(FItems)].Group := 0;
  FItems[High(FItems)].Name := 'Nuevo comando';
  FSelected := High(FItems);
  RefreshList;
  LoadSelected;
  FNameEdit.SetFocus;
end;

procedure TCommandsForm.BtnDeleteClick(Sender: TObject);
var
  I: Integer;
begin
  if (FSelected < 0) or (FSelected > High(FItems)) then
    Exit;
  for I := FSelected to High(FItems) - 1 do
    FItems[I] := FItems[I + 1];
  SetLength(FItems, Length(FItems) - 1);
  if FSelected > High(FItems) then
    FSelected := High(FItems);
  RefreshList;
  LoadSelected;
end;

procedure TCommandsForm.BtnSaveClick(Sender: TObject);
var
  I: Integer;
begin
  CommitSelected;
  for I := 0 to High(FItems) do
    if (Trim(FItems[I].Name) = '') or (Trim(FItems[I].ArgsTemplate) = '') then
    begin
      FSelected := I;
      RefreshList;
      LoadSelected;
      ShowMessage('Cada comando necesita un nombre y un comando (argumentos).');
      Exit;
    end;
  FResult := Copy(FItems);
  ModalResult := mrOk;
end;

procedure TCommandsForm.BtnCancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

procedure TCommandsForm.CheckBoxKeyDown(Sender: TObject; var Key: Word;
  var KeyChar: Char; Shift: TShiftState);
begin
  if Key = 32 then
  begin
    Key := 0;
    KeyChar := #0;
    if Sender is TCheckBox then
      TCheckBox(Sender).IsChecked := not TCheckBox(Sender).IsChecked;
  end;
end;

constructor TCommandsForm.Create(AOwner: TComponent;
  const ACommands: TCustomCommandArray);
begin
  inherited CreateNew(AOwner);
  FItems := Copy(ACommands);
  FSelected := -1;
  BuildUI;
end;

function ShowCommandEditorDialog(AOwner: TComponent;
  var ACommands: TCustomCommandArray): Boolean;
var
  LForm: TCommandsForm;
begin
  LForm := TCommandsForm.Create(AOwner, ACommands);
  try
    Result := LForm.ShowModal = mrOk;
    if Result then
      ACommands := LForm.Commands;
  finally
    LForm.Free;
  end;
end;

function ShowSettingsDialog(AOwner: TComponent; AGlobal: TAppSettings;
  AProject: TProjectSettings; const ARoot: string): Boolean;
var
  LForm: TSettingsForm;
begin
  LForm := TSettingsForm.Create(AOwner, AGlobal, AProject, ARoot);
  try
    Result := LForm.ShowModal = mrOk;
  finally
    LForm.Free;
  end;
end;

end.