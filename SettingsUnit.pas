unit SettingsUnit;

interface

uses
  System.SysUtils, System.Classes, System.IniFiles, System.IOUtils;

type
  // Configuración global: se guarda una sola vez para toda la aplicación.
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
  end;

  // Configuración por proyecto: cada carpeta de repositorio tiene la suya.
  TProjectSettings = class
  private
    FRemoteUrl: string;
    FRemoteBranch: string;
    FFileTypes: TStringList;
    FFolderTypes: TStringList;
    FUsedCommands: TStringList;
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
  end;

function ConfigFolder: string;
function SettingsFileName: string;
function ProfilesFileName: string;
function ProjectConfigFileName(const ARoot: string): string;
function FormatCommitStamp(const AFormat: string; ADateTime: TDateTime): string;
procedure ScanProjectTypes(const ARoot: string; AExtensions, AFolders: TStrings);
function ShowSettingsDialog(AOwner: TComponent; AGlobal: TAppSettings;
  AProject: TProjectSettings; const ARoot: string): Boolean;

implementation

uses
  System.Types, System.UITypes,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Layouts, FMX.StdCtrls,
  FMX.Edit, FMX.ComboEdit, FMX.ListBox, FMX.Objects, FMX.Graphics,
  ThemeUnit, DialogsUnit;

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
      FindClose(SR);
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
end;

destructor TProjectSettings.Destroy;
begin
  FFileTypes.Free;
  FFolderTypes.Free;
  FUsedCommands.Free;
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
end;

procedure TProjectSettings.Load(const ARoot: string);
var
  Ini: TIniFile;
  LFile: string;
begin
  FRemoteUrl := '';
  FRemoteBranch := 'main';
  FFileTypes.Clear;
  FFolderTypes.Clear;
  FUsedCommands.Clear;
  if ARoot = '' then
    Exit;
  LFile := ExistingProjectConfigFileName(ARoot);
  if not TFile.Exists(LFile) then
  begin
    // Migración única desde la configuración global de versiones anteriores.
    if TFile.Exists(SettingsFileName) then
    try
      Ini := TIniFile.Create(SettingsFileName);
      try
        FRemoteUrl := Ini.ReadString('Remote', 'Url', '');
        FRemoteBranch := Ini.ReadString('Remote', 'Branch', 'main');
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
    FSuppressProfile: Boolean;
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
    FProfileCombo: TComboBox;
    FProfileInfo: TLabel;
    FExtAll: TStringList;
    FFolderAll: TStringList;
    FExtChecks: TStringList;
    FFolderChecks: TStringList;
    FExtHost: TLayout;
    FFolderHost: TLayout;
    procedure BtnSaveClick(Sender: TObject);
    procedure BtnCancelClick(Sender: TObject);
    procedure OpacityChange(Sender: TObject);
    procedure ReloadTypes(Sender: TObject);
    procedure BuildTitleBar;
    procedure TitleMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Single);
    procedure BuildUI;
    procedure PopulateChecks(AHost: TLayout; AAll: TStringList;
      ASelected: TStrings);
    procedure CollectChecks(AHost: TLayout; ADest: TStrings);
    procedure UpdateOpacityLabel;
    procedure FontChanged(Sender: TObject);
    procedure ListFontChanged(Sender: TObject);
    procedure UpdateFontSizeLabel;
    procedure UpdateListFontSizeLabel;
    procedure ReloadProfiles(const ASelect: string);
    procedure ProfileSelected(Sender: TObject);
    procedure BtnSaveProfileClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent; AGlobal: TAppSettings;
      AProject: TProjectSettings; const ARoot: string); reintroduce;
    destructor Destroy; override;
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
  LDrag.Parent := LTitleBar;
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
  LMain, LButtons, LLeft, LRight, LExtPanel,
  LFoldPanel, LExtHeader, LFoldHeader, LProfileBar: TLayout;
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

  LBottom := TRectangle.Create(Self);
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

  with NewButton(LLeft, 'Volver a escanear la carpeta', 18, 502, 240) do
    OnClick := ReloadTypes;

  // Barra de perfiles (global): elegir un perfil predefinido o salvar el actual.
  LProfileBar := TLayout.Create(LRight);
  LProfileBar.Parent := LRight;
  LProfileBar.Align := TAlignLayout.Top;
  LProfileBar.Height := 56;

  NewLabel(LProfileBar, 'Perfil de archivos:', 0, 12, C_TEXT_DIM);
  FProfileCombo := TComboBox.Create(LProfileBar);
  FProfileCombo.Parent := LProfileBar;
  FProfileCombo.Position.X := 170;
  FProfileCombo.Position.Y := 4;
  FProfileCombo.Width := 215;
  FProfileCombo.Height := 32;
  FProfileCombo.OnChange := ProfileSelected;

  with NewButton(LProfileBar, 'Salvar', 396, 3, 100, True) do
    OnClick := BtnSaveProfileClick;

  FProfileInfo := NewLabel(LProfileBar, '', 130, 38, C_TEXT_DIM);
  FProfileInfo.TextSettings.Font.Size := 9;

  LExtPanel := TLayout.Create(LRight);
  LExtPanel.Parent := LRight;
  LExtPanel.Align := TAlignLayout.Left;
  LExtPanel.Width := 270;

  LFoldPanel := TLayout.Create(LRight);
  LFoldPanel.Parent := LRight;
  LFoldPanel.Align := TAlignLayout.Client;
  LFoldPanel.Margins.Left := 18;

  LExtHeader := TLayout.Create(LExtPanel);
  LExtHeader.Parent := LExtPanel;
  LExtHeader.Align := TAlignLayout.Top;
  LExtHeader.Height := 34;
  with NewLabel(LExtHeader, 'Tipos de archivo', 10, 8, C_TEXT) do
    TextSettings.Font.Style := [TFontStyle.fsBold];

  LFoldHeader := TLayout.Create(LFoldPanel);
  LFoldHeader.Parent := LFoldPanel;
  LFoldHeader.Align := TAlignLayout.Top;
  LFoldHeader.Height := 34;
  with NewLabel(LFoldHeader, 'Carpetas', 10, 8, C_TEXT) do
    TextSettings.Font.Style := [TFontStyle.fsBold];

  FExtHost := TLayout.Create(Self);
  FExtHost.Parent := LExtPanel;
  FExtHost.Align := TAlignLayout.Client;
  FExtHost.Margins.Left := 10;
  FExtHost.Margins.Top := 4;
  FExtHost.Margins.Right := 10;
  FExtHost.Margins.Bottom := 10;

  FFolderHost := TLayout.Create(Self);
  FFolderHost.Parent := LFoldPanel;
  FFolderHost.Align := TAlignLayout.Client;
  FFolderHost.Margins.Left := 10;
  FFolderHost.Margins.Top := 4;
  FFolderHost.Margins.Right := 10;
  FFolderHost.Margins.Bottom := 10;

  FExtAll := TStringList.Create;
  FFolderAll := TStringList.Create;
  ScanProjectTypes(FRoot, FExtAll, FFolderAll);
  PopulateChecks(FExtHost, FExtAll, FProj.FileTypes);
  PopulateChecks(FFolderHost, FFolderAll, FProj.FolderTypes);
  ReloadProfiles('');
  UpdateOpacityLabel;
  UpdateFontSizeLabel;
  UpdateListFontSizeLabel;
  FontChanged(nil);
end;

procedure TSettingsForm.PopulateChecks(AHost: TLayout; AAll: TStringList;
  ASelected: TStrings);
var
  LScroll: TVertScrollBox;
  LContent: TLayout;
  I: Integer;
  LChk: TCheckBox;
  LUnion: TStringList;
  LChecks: TStringList;
begin
  while AHost.ControlsCount > 0 do
    AHost.Controls[0].Free;
  if AHost = FExtHost then
    LChecks := FExtChecks
  else
    LChecks := FFolderChecks;
  LChecks.Clear;
  LUnion := TStringList.Create;
  try
    LUnion.Sorted := True;
    LUnion.Duplicates := dupIgnore;
    LUnion.AddStrings(AAll);
    LUnion.AddStrings(ASelected);
    AAll.Assign(LUnion);
  finally
    LUnion.Free;
  end;

  LScroll := TVertScrollBox.Create(AHost);
  LScroll.Parent := AHost;
  LScroll.Align := TAlignLayout.Client;

  LContent := TLayout.Create(LScroll);
  LContent.Parent := LScroll;
  LContent.Align := TAlignLayout.Top;
  if AAll.Count < 1 then
    LContent.Height := 36
  else
    LContent.Height := AAll.Count * 30 + 6;

  for I := 0 to AAll.Count - 1 do
  begin
    LChk := TCheckBox.Create(LContent);
    LChk.Parent := LContent;
    LChk.Position.X := 4;
    LChk.Position.Y := 2 + I * 30;
    LChk.Width := 220;
    LChk.Height := 28;
    LChk.Text := AAll[I];
    LChk.Tag := I;
    LChk.IsChecked := ASelected.IndexOf(AAll[I]) >= 0;
    LChecks.AddObject(AAll[I], LChk);
    LChk.StyledSettings := LChk.StyledSettings -
      [TStyledSetting.FontColor, TStyledSetting.Family, TStyledSetting.Size];
    LChk.TextSettings.FontColor := C_TEXT;
  end;
  if (FFontCombo <> nil) and (FFontSizeBar <> nil) then
    ApplyAppFont(LContent, Trim(FFontCombo.Text), Round(FFontSizeBar.Value));
end;

procedure TSettingsForm.CollectChecks(AHost: TLayout; ADest: TStrings);
var
  I: Integer;
  LChecks: TStringList;
begin
  ADest.Clear;
  if AHost = FExtHost then
    LChecks := FExtChecks
  else
    LChecks := FFolderChecks;
  for I := 0 to LChecks.Count - 1 do
    if TCheckBox(LChecks.Objects[I]).IsChecked then
      ADest.Add(LChecks[I]);
end;

procedure TSettingsForm.ReloadProfiles(const ASelect: string);
var
  I: Integer;
begin
  FSuppressProfile := True;
  try
    FProfileCombo.Items.Clear;
    FSource.GetProfileNames(FProfileCombo.Items);
    I := FProfileCombo.Items.IndexOf(ASelect);
    if I >= 0 then
      FProfileCombo.ItemIndex := I
    else
      FProfileCombo.ItemIndex := -1;
  finally
    FSuppressProfile := False;
  end;
end;

procedure TSettingsForm.ProfileSelected(Sender: TObject);
var
  I: Integer;
  LName: string;
  LExt, LFold: TStringList;
begin
  if FSuppressProfile then
    Exit;
  I := FProfileCombo.ItemIndex;
  if I < 0 then
    Exit;
  LName := FProfileCombo.Items[I];
  LExt := TStringList.Create;
  LFold := TStringList.Create;
  try
    if not FSource.LoadProfile(LName, LExt, LFold) then
      Exit;
    PopulateChecks(FExtHost, FExtAll, LExt);
    PopulateChecks(FFolderHost, FFolderAll, LFold);
    FProfileInfo.Text := 'Perfil aplicado: ' + LName;
  finally
    LExt.Free;
    LFold.Free;
  end;
end;

procedure TSettingsForm.BtnSaveProfileClick(Sender: TObject);
var
  LName: string;
  LExt, LFold: TStringList;
begin
  if not AskParameter(Self, 'Guardar perfil de archivos',
    'Nombre del perfil (Ej. Delphi proyecto, Python proyecto):', '', LName) then
    Exit;
  LName := Trim(LName);
  if LName = '' then
    Exit;
  LExt := TStringList.Create;
  LFold := TStringList.Create;
  try
    CollectChecks(FExtHost, LExt);
    CollectChecks(FFolderHost, LFold);
    FSource.SaveProfile(LName, LExt, LFold);
    ReloadProfiles(LName);
    FProfileInfo.Text := 'Perfil guardado: ' + LName;
  finally
    LExt.Free;
    LFold.Free;
  end;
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
  CollectChecks(FExtHost, FProj.FileTypes);
  CollectChecks(FFolderHost, FProj.FolderTypes);
  FWork.Opacity := Round(FOpacityBar.Value);
  ScanProjectTypes(FRoot, FExtAll, FFolderAll);
  PopulateChecks(FExtHost, FExtAll, FProj.FileTypes);
  PopulateChecks(FFolderHost, FFolderAll, FProj.FolderTypes);
end;

procedure TSettingsForm.BtnCancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

procedure TSettingsForm.BtnSaveClick(Sender: TObject);
begin
  CollectChecks(FExtHost, FProj.FileTypes);
  CollectChecks(FFolderHost, FProj.FolderTypes);
  FWork.Opacity := Round(FOpacityBar.Value);
  FWork.AppendTimestamp := FTimestampCheck.IsChecked;
  if Trim(FFormatCombo.Text) <> '' then
    FWork.TimestampFormat := Trim(FFormatCombo.Text);
  FProj.RemoteUrl := Trim(FRemoteEdit.Text);
  FProj.RemoteBranch := Trim(FBranchEdit.Text);
  FWork.ContextMenu := FContextCheck.IsChecked;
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
  FExtChecks := TStringList.Create;
  FFolderChecks := TStringList.Create;
  FWork := TAppSettings.Create;
  FWork.Assign(AGlobal);
  FProj := TProjectSettings.Create;
  FProj.Assign(AProject);
  BuildUI;
end;

destructor TSettingsForm.Destroy;
begin
  FExtChecks.Free;
  FFolderChecks.Free;
  FWork.Free;
  FProj.Free;
  inherited;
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
