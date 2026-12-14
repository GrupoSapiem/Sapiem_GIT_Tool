unit MainUnit;

interface

uses
  System.SysUtils, System.Classes, System.Types, System.UITypes,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Layouts, FMX.StdCtrls,
  FMX.ListBox, FMX.Objects, FMX.Graphics, FMX.Menus, FMX.Edit,
  SettingsUnit, GitRunner, ThemeUnit;

type
  TCommandGroup = (cgBeginner, cgGeneral, cgLocal, cgRemote);

  TCommandInfo = record
    Name: string;
    Description: string;
    ArgsTemplate: string;
    Token: string;
    Prompt: string;
    Dangerous: Boolean;
    RefreshAfter: Boolean;
    UseScanFilter: Boolean;
    WriteGitIgnore: Boolean;
    Group: TCommandGroup;
  end;

  TMainForm = class(TForm)
  private
    FSettings: TAppSettings;
    FProject: TProjectSettings;
    FStyleBook: TStyleBook;
    FRoot: string;
    FHasGit: Boolean;
    FCommands: TArray<TCommandInfo>;
    FRootLayout: TLayout;
    FTitleBar: TRectangle;
    FToolbar: TRectangle;
    FBody: TLayout;
    FStatusBar: TRectangle;
    FTitleIcon: TImage;
    FTitleLabel: TLabel;
    FFolderPathLabel: TLabel;
    FCommandsHeader: TLabel;
    FHelpHeader: TLabel;
    FCommitsHeader: TLabel;
    FTerminalHeader: TLabel;
    FCommitDetail: TLabel;
    FStatusLabel: TLabel;
    FCommandList: TListBox;
    FCommitList: TListBox;
    FHelpList: TListBox;
    FTerminal: TListBox;
    FBtnMin: TFlatButton;
    FBtnMax: TFlatButton;
    FBtnClose: TFlatButton;
    FBtnFolder: TFlatButton;
    FBtnSettings: TFlatButton;
    FBtnRefresh: TFlatButton;
    FBtnShowCommit: TFlatButton;
    FBtnRevertCommit: TFlatButton;
    FBtnResetCommit: TFlatButton;
    FBtnClearTerminal: TFlatButton;
    FTerminalMenu: TPopupMenu;
    FRunBusy: Boolean;
    FTermBuffer: string;
    FNativeResizeEnabled: Boolean;
    FCommitHashes: TStringList;
    FCommitAuthors: TStringList;
    FCommitDates: TStringList;
    FCommitSubjects: TStringList;
    procedure BuildStyleBook;
    procedure BuildUI;
    procedure BuildTitleBar;
    procedure BuildToolbar;
    procedure BuildBody;
    procedure LoadTitleIcon;
    procedure ApplyFonts;
    procedure ApplyListFonts;
    procedure ApplyListItemFont(AItem: TListBoxItem);
    procedure ApplyCommandColors;
    procedure MarkCommandUsed(const AName: string);
    procedure BuildTerminalMenu;
    procedure TerminalKeyDown(Sender: TObject; var Key: Word;
      var KeyChar: Char; Shift: TShiftState);
    procedure CopyTerminalSelectionClick(Sender: TObject);
    procedure CopyTerminalAllClick(Sender: TObject);
    procedure AddCommand(const AName, ADescription, AArgsTemplate, AToken,
      APrompt: string; ADangerous, ARefreshAfter: Boolean;
      AUseScanFilter: Boolean = False; AGroup: TCommandGroup = cgGeneral;
      AWriteGitIgnore: Boolean = False);
    procedure PopulateCommands;
    function SelectedCommandIndex: Integer;
    procedure LoadRoot(const ADirectory: string);
    procedure RefreshCommits;
    procedure ParseCommits(const AText: string);
    procedure ExecuteSelectedCommand;
    procedure ExecuteCommitAction;
    function BuildArgs(const ACmd: TCommandInfo;
      const AParamValue: string): TArray<string>;
    function BuildDisplay(const AArgs: TArray<string>): string;
    function ParseCommandArgs(const AText: string): TArray<string>;
    function ParamDefault(const ACmd: TCommandInfo): string;
    function DefaultParamValue(const ACmd: TCommandInfo): string;
    procedure ExecuteGit(const AArgs: TArray<string>; AVisible: Boolean;
      const AOnText: TTextEvent; const AOnDone: TExitEvent);
    procedure AppendTerminal(const AText: string);
    procedure AppendTerminalUI(const AText: string);
    procedure AppendLogFile(const AText: string);
    procedure LoadTerminalLog;
    procedure SyncProjectGitIgnore;
    procedure AddHelpLine(const AText: string; AColor: TAlphaColor;
      ABold, AMono: Boolean);
    procedure AddHelpWrapped(const AText: string; AColor: TAlphaColor;
      ABold, AMono: Boolean);
    procedure UpdateCommandHelp;
    procedure UpdateCommitDetail;
    procedure UpdateBusy(ABusy: Boolean);
    procedure ApplyOpacity;
    procedure UpdateCommitButtons;
    procedure CommandListChange(Sender: TObject);
    procedure CommandListClick(Sender: TObject);
    procedure CommandListKeyDown(Sender: TObject; var Key: Word;
      var KeyChar: Char; Shift: TShiftState);
    procedure CommandListMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Single);
    procedure CommitListChange(Sender: TObject);
    procedure CommitListClick(Sender: TObject);
    procedure CommitListKeyDown(Sender: TObject; var Key: Word;
      var KeyChar: Char; Shift: TShiftState);
    procedure BtnSelectFolderClick(Sender: TObject);
    procedure BtnSettingsClick(Sender: TObject);
    procedure BtnRefreshCommitsClick(Sender: TObject);
    procedure BtnShowCommitClick(Sender: TObject);
    procedure BtnRevertCommitClick(Sender: TObject);
    procedure BtnResetCommitClick(Sender: TObject);
    procedure BtnClearTerminalClick(Sender: TObject);
    procedure BtnMinimizeClick(Sender: TObject);
    procedure BtnMaximizeClick(Sender: TObject);
    procedure BtnCloseClick(Sender: TObject);
    procedure TitleBarMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Single);
    procedure TitleBarDblClick(Sender: TObject);
    procedure ToggleMaximize;
    procedure FormCloseHandler(Sender: TObject; var Action: TCloseAction);
    procedure FormShowHandler(Sender: TObject);
    procedure EnableNativeResize;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

implementation

uses
  System.IOUtils,
  FMX.Dialogs, FMX.Platform,
  DialogsUnit, ContextMenuUnit
{$IFDEF MSWINDOWS}
  , FMX.Platform.Win, Winapi.Windows, Winapi.Messages, Winapi.CommCtrl,
    Winapi.Dwmapi
{$ENDIF};

function CommandGroupTitle(AGroup: TCommandGroup): string;
begin
  case AGroup of
    cgBeginner:
      Result := 'PRINCIPIANTES';
    cgGeneral:
      Result := 'GENERALES';
    cgLocal:
      Result := 'GIT LOCAL';
    cgRemote:
      Result := 'GIT REMOTO';
  else
    Result := '';
  end;
end;

procedure SetAppClipboard(const AText: string);
var
  LClipboard: IFMXClipboardService;
begin
  if TPlatformServices.Current.SupportsPlatformService(IFMXClipboardService,
    LClipboard) then
    LClipboard.SetClipboard(AText);
end;

function ListBoxItemStyleText: string;
begin
  Result :=
    'object TLayout' + sLineBreak +
    '  HitTest = False' + sLineBreak +
    '  object TLayout' + sLineBreak +
    '    StyleName = ''listboxitemstyle''' + sLineBreak +
    '    HitTest = False' + sLineBreak +
    '    object TRectangle' + sLineBreak +
    '      Align = Client' + sLineBreak +
    '      HitTest = False' + sLineBreak +
    '      Stroke.Kind = None' + sLineBreak +
    '      Fill.Color = x' + IntToHex(C_SELECTION_BG, 8) + sLineBreak +
    '      Opacity = 0' + sLineBreak +
    '      object TFloatAnimation' + sLineBreak +
    '        Duration = 0.05' + sLineBreak +
    '        PropertyName = ''Opacity''' + sLineBreak +
    '        StartValue = 0' + sLineBreak +
    '        StopValue = 1' + sLineBreak +
    '        Trigger = ''IsSelected=true''' + sLineBreak +
    '        TriggerInverse = ''IsSelected=false''' + sLineBreak +
    '      end' + sLineBreak +
    '    end' + sLineBreak +
    '    object TText' + sLineBreak +
    '      StyleName = ''text''' + sLineBreak +
    '      Align = Client' + sLineBreak +
    '      Locked = True' + sLineBreak +
    '      HitTest = False' + sLineBreak +
    '      Margins.Left = 8' + sLineBreak +
    '      Margins.Top = 2' + sLineBreak +
    '      Margins.Right = 8' + sLineBreak +
    '      Margins.Bottom = 2' + sLineBreak +
    '      TextSettings.HorzAlign = Leading' + sLineBreak +
    '      TextSettings.VertAlign = Center' + sLineBreak +
    '      TextSettings.WordWrap = False' + sLineBreak +
    '      TextSettings.Trimming = Character' + sLineBreak +
    '    end' + sLineBreak +
    '  end' + sLineBreak +
    'end';
end;

function NewLabel(AOwner: TComponent; AParent: TControl; const AText: string;
  AX, AY, AWidth: Single; AColor: TAlphaColor = C_TEXT): TLabel;
begin
  Result := TLabel.Create(AOwner);
  Result.Parent := AParent;
  Result.Text := AText;
  Result.Position.X := AX;
  Result.Position.Y := AY;
  Result.TextSettings.FontColor := AColor;
  Result.TextSettings.WordWrap := False;
  Result.StyledSettings := Result.StyledSettings -
    [TStyledSetting.FontColor, TStyledSetting.Family, TStyledSetting.Size];
  if AWidth > 0 then
  begin
    Result.AutoSize := False;
    Result.Width := AWidth;
    Result.Height := 24;
  end
  else
    Result.AutoSize := True;
end;

function NewFlatButton(AOwner: TComponent; AParent: TControl;
  const AText: string; AX, AY, AWidth, AHeight: Single;
  APrimary: Boolean = False): TFlatButton;
begin
  Result := TFlatButton.Create(AOwner);
  Result.Parent := AParent;
  Result.Text := AText;
  Result.Position.X := AX;
  Result.Position.Y := AY;
  Result.Width := AWidth;
  Result.Height := AHeight;
  if APrimary then
    Result.AccentColor := C_ACCENT;
end;

function NewPanel(AOwner: TComponent; AParent: TControl;
  ARadius: Single): TRectangle;
begin
  Result := TRectangle.Create(AOwner);
  Result.Parent := AParent;
  Result.Fill.Color := C_PANEL;
  Result.Stroke.Color := C_PANEL_BORDER;
  Result.Stroke.Thickness := 1;
  Result.XRadius := ARadius;
  Result.YRadius := ARadius;
end;

function WrapTextLines(const AText: string; AMaxChars: Integer): TStringList;
var
  LParagraphs: TStringList;
  I, LSpacePos: Integer;
  LPara, LLine, LWord: string;
begin
  Result := TStringList.Create;
  LParagraphs := TStringList.Create;
  try
    LParagraphs.Text := AText.Replace(#13#10, #10).Replace(#13, #10);
    for I := 0 to LParagraphs.Count - 1 do
    begin
      LPara := Trim(LParagraphs[I]);
      if LPara = '' then
      begin
        Result.Add('');
        Continue;
      end;
      LLine := '';
      while LPara <> '' do
      begin
        LSpacePos := Pos(' ', LPara);
        if LSpacePos = 0 then
        begin
          LWord := LPara;
          LPara := '';
        end
        else
        begin
          LWord := Copy(LPara, 1, LSpacePos - 1);
          LPara := Trim(Copy(LPara, LSpacePos + 1, MaxInt));
        end;
        if LLine = '' then
          LLine := LWord
        else if Length(LLine) + 1 + Length(LWord) <= AMaxChars then
          LLine := LLine + ' ' + LWord
        else
        begin
          Result.Add(LLine);
          LLine := LWord;
        end;
        while Length(LLine) > AMaxChars do
        begin
          Result.Add(Copy(LLine, 1, AMaxChars));
          LLine := Copy(LLine, AMaxChars + 1, MaxInt);
        end;
      end;
      if LLine <> '' then
        Result.Add(LLine);
    end;
  finally
    LParagraphs.Free;
  end;
end;

function TerminalLineColor(const ALine: string): TAlphaColor;
var
  S: string;
begin
  S := Trim(ALine).ToLower;
  if S = '' then
    Exit(C_TERM_DEFAULT);
  if S.StartsWith('> ') then
    Exit(C_TERM_CMD);
  if S.StartsWith('== repositorio') then
    Exit(C_TERM_INFO);
  if S.StartsWith('[código de salida:') then
  begin
    if S.Contains(': 0]') then
      Exit(C_TERM_OK)
    else
      Exit(C_TERM_ERR);
  end;
  if S.Contains('error') or S.Contains('fatal') or S.Contains('failed') or
    S.Contains('rejected') or S.Contains('conflict') or S.Contains('denied') or
    S.Contains('no se pudo') then
    Exit(C_TERM_ERR);
  if S.Contains('warning') or S.Contains('aviso') or S.Contains('atenci') then
    Exit(C_TERM_WARN);
  if S.Contains('nothing to commit') or S.Contains('already up to date') or
    S.Contains('up-to-date') or S.Contains('success') or
    S.Contains('guardada') or S.Contains('completed') then
    Exit(C_TERM_OK);
  if S.StartsWith('commit ') or S.StartsWith('author:') or
    S.StartsWith('date:') then
    Exit(C_TERM_INFO);
  Result := C_TERM_DEFAULT;
end;

{$IFDEF MSWINDOWS}
procedure ApplyWindowOpacity(AForm: TForm; AOpacity: Integer);
var
  LW: TWinWindowHandle;
  LH: HWND;
  LStyle: Integer;
begin
  if (AForm = nil) or (AForm.Handle = nil) then
    Exit;
  LW := WindowHandleToPlatform(AForm.Handle);
  if LW = nil then
    Exit;
  LH := LW.Wnd;
  LStyle := GetWindowLong(LH, GWL_EXSTYLE);
  SetWindowLong(LH, GWL_EXSTYLE, LStyle or WS_EX_LAYERED);
  SetLayeredWindowAttributes(LH, 0, Byte(Round(AOpacity * 255 / 100)),
    LWA_ALPHA);
end;
{$ENDIF}

{$IFDEF MSWINDOWS}
function ResizeHitTest(AWnd: HWND; ALParam: LPARAM): LRESULT;
const
  RESIZE_BORDER = 6;
var
  LRect: TRect;
  LX, LY: Integer;
  LOnLeft, LOnRight, LOnTop, LOnBottom: Boolean;
begin
  if not GetWindowRect(AWnd, LRect) then
    Exit(HTCLIENT);
  LX := SmallInt(ALParam and $FFFF);
  LY := SmallInt((ALParam shr 16) and $FFFF);
  LOnLeft := (LX >= LRect.Left) and (LX < LRect.Left + RESIZE_BORDER);
  LOnRight := (LX < LRect.Right) and (LX >= LRect.Right - RESIZE_BORDER);
  LOnTop := (LY >= LRect.Top) and (LY < LRect.Top + RESIZE_BORDER);
  LOnBottom := (LY < LRect.Bottom) and (LY >= LRect.Bottom - RESIZE_BORDER);
  if LOnTop and LOnLeft then
    Exit(HTTOPLEFT);
  if LOnTop and LOnRight then
    Exit(HTTOPRIGHT);
  if LOnBottom and LOnLeft then
    Exit(HTBOTTOMLEFT);
  if LOnBottom and LOnRight then
    Exit(HTBOTTOMRIGHT);
  if LOnLeft then
    Exit(HTLEFT);
  if LOnRight then
    Exit(HTRIGHT);
  if LOnTop then
    Exit(HTTOP);
  if LOnBottom then
    Exit(HTBOTTOM);
  Result := HTCLIENT;
end;

function MainFormSubclassProc(hWnd: HWND; uMsg: UINT; wParam: WPARAM;
  lParam: LPARAM; uIdSubclass: UINT_PTR; dwRefData: DWORD_PTR): LRESULT; stdcall;
begin
  if uMsg = WM_NCACTIVATE then
    Exit(1);
  if uMsg = WM_NCPAINT then
    Exit(0);
  if uMsg = WM_NCCALCSIZE then
  begin
    if (wParam <> 0) and not IsZoomed(hWnd) then
      Exit(0);
  end
  else if uMsg = WM_NCHITTEST then
  begin
    Result := DefSubclassProc(hWnd, uMsg, wParam, lParam);
    if (Result = HTCLIENT) and not IsZoomed(hWnd) then
      Result := ResizeHitTest(hWnd, lParam);
    Exit;
  end;
  Result := DefSubclassProc(hWnd, uMsg, wParam, lParam);
end;
{$ENDIF}

{ TMainForm }

constructor TMainForm.Create(AOwner: TComponent);
var
  LParam, LStart: string;
begin
  inherited CreateNew(AOwner);
  FSettings := TAppSettings.Create;
  FSettings.Load;
  FProject := TProjectSettings.Create;
  FCommitHashes := TStringList.Create;
  FCommitAuthors := TStringList.Create;
  FCommitDates := TStringList.Create;
  FCommitSubjects := TStringList.Create;
  FTermBuffer := '';

  BuildStyleBook;
  BuildUI;
  PopulateCommands;
  ApplyFonts;
  ApplyOpacity;

  if FSettings.ContextMenu then
    try
      ApplyContextMenu(True);
    except
    end;

  LParam := ParamStr(1);
  LStart := '';
  if (LParam <> '') and TDirectory.Exists(LParam) then
    LStart := LParam
  else if (FSettings.LastFolder <> '') and
    TDirectory.Exists(FSettings.LastFolder) then
    LStart := FSettings.LastFolder;
  if LStart = '' then
    LStart := GetCurrentDir;
  LoadRoot(LStart);
end;

destructor TMainForm.Destroy;
begin
  FSettings.Free;
  FProject.Free;
  FCommitHashes.Free;
  FCommitAuthors.Free;
  FCommitDates.Free;
  FCommitSubjects.Free;
  inherited;
end;

procedure TMainForm.BuildStyleBook;
begin
  FStyleBook := TStyleBook.Create(Self);
  FStyleBook.Resource.Text := ListBoxItemStyleText;
  StyleBook := FStyleBook;
end;

procedure TMainForm.BuildUI;
begin
  Caption := 'Sapiem GIT Tool';
  Width := 1280;
  Height := 840;
  Position := TFormPosition.ScreenCenter;
  BorderStyle := TFmxFormBorderStyle.None;
  WindowState := TWindowState.wsNormal;
  Fill.Color := C_BG;
  OnClose := FormCloseHandler;
  OnShow := FormShowHandler;

  FRootLayout := TLayout.Create(Self);
  FRootLayout.Parent := Self;
  FRootLayout.Align := TAlignLayout.Client;

  BuildTitleBar;
  BuildToolbar;

  FBody := TLayout.Create(Self);
  FBody.Parent := FRootLayout;
  FBody.Align := TAlignLayout.Client;
  FBody.Margins.Left := 10;
  FBody.Margins.Top := 7;
  FBody.Margins.Right := 10;
  FBody.Margins.Bottom := 7;

  BuildBody;

  FStatusBar := TRectangle.Create(Self);
  FStatusBar.Parent := FRootLayout;
  FStatusBar.Align := TAlignLayout.Bottom;
  FStatusBar.Height := 28;
  FStatusBar.Fill.Color := C_TITLEBAR;
  FStatusBar.Stroke.Kind := TBrushKind.None;
  FStatusBar.HitTest := False;
  FStatusLabel := NewLabel(Self, FStatusBar, 'Listo', 14, 5, 0, C_TEXT_DIM);

  FCommandList.ItemIndex := -1;
  FCommitList.ItemIndex := -1;
  UpdateCommitButtons;
  LoadTitleIcon;
end;

procedure TMainForm.BuildTitleBar;
var
  LDragArea, LWinButtons: TLayout;
  LTitleAccent: TRectangle;
begin
  FTitleBar := TRectangle.Create(Self);
  FTitleBar.Parent := FRootLayout;
  FTitleBar.Align := TAlignLayout.Top;
  FTitleBar.Height := 44;
  FTitleBar.Fill.Color := C_TITLEBAR;
  FTitleBar.Stroke.Kind := TBrushKind.None;
  FTitleBar.OnMouseDown := TitleBarMouseDown;
  FTitleBar.OnDblClick := TitleBarDblClick;

  LTitleAccent := TRectangle.Create(Self);
  LTitleAccent.Parent := FTitleBar;
  LTitleAccent.Align := TAlignLayout.Bottom;
  LTitleAccent.Height := 2;
  LTitleAccent.Fill.Color := C_ACCENT;
  LTitleAccent.Stroke.Kind := TBrushKind.None;
  LTitleAccent.HitTest := False;

  LWinButtons := TLayout.Create(Self);
  LWinButtons.Parent := FTitleBar;
  LWinButtons.Align := TAlignLayout.Right;
  LWinButtons.Width := 138;

  FBtnMin := NewFlatButton(Self, LWinButtons, #$2212, 0, 5, 46, 34);
  FBtnMin.Chromeless := True;
  FBtnMin.TabStop := False;
  FBtnMin.CanFocus := False;
  FBtnMin.OnClick := BtnMinimizeClick;

  FBtnMax := NewFlatButton(Self, LWinButtons, #$25A1, 46, 5, 46, 34);
  FBtnMax.Chromeless := True;
  FBtnMax.TabStop := False;
  FBtnMax.CanFocus := False;
  FBtnMax.OnClick := BtnMaximizeClick;

  FBtnClose := NewFlatButton(Self, LWinButtons, #$2715, 92, 5, 46, 34);
  FBtnClose.Chromeless := True;
  FBtnClose.Danger := True;
  FBtnClose.TabStop := False;
  FBtnClose.CanFocus := False;
  FBtnClose.OnClick := BtnCloseClick;

  LDragArea := TLayout.Create(Self);
  LDragArea.Parent := FTitleBar;
  LDragArea.Align := TAlignLayout.Client;
  LDragArea.HitTest := True;
  LDragArea.OnMouseDown := TitleBarMouseDown;
  LDragArea.OnDblClick := TitleBarDblClick;

  FTitleIcon := TImage.Create(Self);
  FTitleIcon.Parent := LDragArea;
  FTitleIcon.Position.X := 12;
  FTitleIcon.Position.Y := 8;
  FTitleIcon.Width := 26;
  FTitleIcon.Height := 26;
  FTitleIcon.WrapMode := TImageWrapMode.Fit;
  FTitleIcon.HitTest := False;

  FTitleLabel := NewLabel(Self, LDragArea, 'Sapiem GIT Tool', 48, 9, 0, C_TEXT);
  FTitleLabel.HitTest := False;
end;

procedure TMainForm.BuildToolbar;
var
  LActions, LFolderGroup: TLayout;
  LFolderCaption: TLabel;
begin
  FToolbar := TRectangle.Create(Self);
  FToolbar.Parent := FRootLayout;
  FToolbar.Align := TAlignLayout.Top;
  FToolbar.Height := 60;
  FToolbar.Fill.Color := C_PANEL;
  FToolbar.Stroke.Kind := TBrushKind.None;
  FToolbar.HitTest := False;

  LActions := TLayout.Create(Self);
  LActions.Parent := FToolbar;
  LActions.Align := TAlignLayout.Right;
  LActions.Width := 338;
  LActions.Margins.Top := 11;
  LActions.Margins.Bottom := 11;
  LActions.Margins.Right := 14;

  FBtnSettings := NewFlatButton(Self, LActions, 'Configuraci'#$F3'n', 0, 0, 158, 38);
  FBtnSettings.OnClick := BtnSettingsClick;

  FBtnRefresh := NewFlatButton(Self, LActions, 'Actualizar commits', 170, 0, 168, 38);
  FBtnRefresh.OnClick := BtnRefreshCommitsClick;

  LFolderGroup := TLayout.Create(Self);
  LFolderGroup.Parent := FToolbar;
  LFolderGroup.Align := TAlignLayout.Client;
  LFolderGroup.Margins.Left := 14;
  LFolderGroup.Margins.Top := 11;
  LFolderGroup.Margins.Bottom := 11;
  LFolderGroup.Margins.Right := 8;

  LFolderCaption := NewLabel(Self, LFolderGroup, 'Carpeta:', 0, 0, 62, C_TEXT_DIM);
  LFolderCaption.Align := TAlignLayout.Left;
  LFolderCaption.TextSettings.VertAlign := TTextAlign.Center;

  FBtnFolder := NewFlatButton(Self, LFolderGroup, 'Cambiar carpeta', 0, 0, 152, 38);
  FBtnFolder.Align := TAlignLayout.Right;
  FBtnFolder.OnClick := BtnSelectFolderClick;

  FFolderPathLabel := NewLabel(Self, LFolderGroup, '(sin seleccionar)', 0, 0, 0,
    C_TEXT);
  FFolderPathLabel.Align := TAlignLayout.Client;
  FFolderPathLabel.Margins.Left := 8;
  FFolderPathLabel.Margins.Right := 10;
  FFolderPathLabel.AutoSize := False;
  FFolderPathLabel.TextSettings.VertAlign := TTextAlign.Center;
  FFolderPathLabel.TextSettings.Trimming := TTextTrimming.Character;
end;

procedure TMainForm.BuildBody;
var
  LLeft: TRectangle;
  LRight, LCenter, LCommitButtons, LCommitTools,
  LTerminalHeader, LTerminalTools: TLayout;
  LHelpPanel, LCommitPanel, LTerminalPanel: TRectangle;
  LSplit1, LSplit2: TSplitter;
begin
  LLeft := NewPanel(Self, FBody, 8);
  LLeft.Align := TAlignLayout.Left;
  LLeft.Width := 322;

  FCommandsHeader := NewLabel(Self, LLeft, 'Comandos de Git', 14, 9, 0, C_TEXT);
  FCommandsHeader.TextSettings.Font.Style := [TFontStyle.fsBold];

  FCommandList := TListBox.Create(Self);
  FCommandList.Parent := LLeft;
  FCommandList.Align := TAlignLayout.Client;
  FCommandList.Margins.Left := 8;
  FCommandList.Margins.Top := 36;
  FCommandList.Margins.Right := 8;
  FCommandList.Margins.Bottom := 8;
  FCommandList.ItemHeight := 30;
  FCommandList.OnChange := CommandListChange;
  FCommandList.OnDblClick := CommandListClick;           // Sapiem Change SimpleClick to DblClik
  FCommandList.OnKeyDown := CommandListKeyDown;
  FCommandList.OnMouseDown := CommandListMouseDown;

  LSplit1 := TSplitter.Create(Self);
  LSplit1.Parent := FBody;
  LSplit1.Align := TAlignLayout.Left;
  LSplit1.Width := 8;

  LRight := TLayout.Create(Self);
  LRight.Parent := FBody;
  LRight.Align := TAlignLayout.Client;

  LHelpPanel := NewPanel(Self, LRight, 8);
  LHelpPanel.Align := TAlignLayout.Right;
  LHelpPanel.Width := 328;
  LHelpPanel.Margins.Left := 8;

  FHelpHeader := NewLabel(Self, LHelpPanel, 'Ayuda del comando', 14, 9, 0, C_TEXT);
  FHelpHeader.TextSettings.Font.Style := [TFontStyle.fsBold];

  FHelpList := TListBox.Create(Self);
  FHelpList.Parent := LHelpPanel;
  FHelpList.Align := TAlignLayout.Client;
  FHelpList.Margins.Left := 8;
  FHelpList.Margins.Top := 36;
  FHelpList.Margins.Right := 8;
  FHelpList.Margins.Bottom := 8;
  FHelpList.ItemHeight := 20;

  LCenter := TLayout.Create(Self);
  LCenter.Parent := LRight;
  LCenter.Align := TAlignLayout.Client;

  LCommitPanel := NewPanel(Self, LCenter, 8);
  LCommitPanel.Align := TAlignLayout.Top;
  LCommitPanel.Height := 330;

  FCommitsHeader := NewLabel(Self, LCommitPanel, 'Commits del repositorio',
    14, 9, 0, C_TEXT);
  FCommitsHeader.TextSettings.Font.Style := [TFontStyle.fsBold];

  FCommitDetail := NewLabel(Self, LCommitPanel, '', 14, 34, 0, C_TEXT_DIM);
  FCommitDetail.Align := TAlignLayout.Top;
  FCommitDetail.Margins.Left := 14;
  FCommitDetail.Margins.Top := 34;
  FCommitDetail.Margins.Right := 14;
  FCommitDetail.AutoSize := False;
  FCommitDetail.Height := 24;
  FCommitDetail.TextSettings.Trimming := TTextTrimming.Character;

  LCommitButtons := TLayout.Create(Self);
  LCommitButtons.Parent := LCommitPanel;
  LCommitButtons.Align := TAlignLayout.Bottom;
  LCommitButtons.Height := 52;

  LCommitTools := TLayout.Create(Self);
  LCommitTools.Parent := LCommitButtons;
  LCommitTools.Align := TAlignLayout.Right;
  LCommitTools.Width := 416;
  LCommitTools.Margins.Right := 14;

  FBtnShowCommit := NewFlatButton(Self, LCommitTools, 'Ver cambios', 0, 9,
    130, 34);
  FBtnShowCommit.OnClick := BtnShowCommitClick;

  FBtnRevertCommit := NewFlatButton(Self, LCommitTools, 'Revertir commit',
    142, 9, 142, 34);
  FBtnRevertCommit.OnClick := BtnRevertCommitClick;

  FBtnResetCommit := NewFlatButton(Self, LCommitTools, 'Reset duro', 296, 9,
    120, 34);
  FBtnResetCommit.AccentColor := C_TERM_ERR;
  FBtnResetCommit.OnClick := BtnResetCommitClick;

  FCommitList := TListBox.Create(Self);
  FCommitList.Parent := LCommitPanel;
  FCommitList.Align := TAlignLayout.Client;
  FCommitList.Margins.Left := 8;
  FCommitList.Margins.Top := 4;
  FCommitList.Margins.Right := 8;
  FCommitList.Margins.Bottom := 4;
  FCommitList.ItemHeight := 28;
  FCommitList.OnChange := CommitListChange;
  FCommitList.OnClick := CommitListClick;
  FCommitList.OnKeyDown := CommitListKeyDown;

  LSplit2 := TSplitter.Create(Self);
  LSplit2.Parent := LCenter;
  LSplit2.Align := TAlignLayout.Top;
  LSplit2.Height := 8;

  LTerminalPanel := NewPanel(Self, LCenter, 8);
  LTerminalPanel.Align := TAlignLayout.Client;

  LTerminalHeader := TLayout.Create(Self);
  LTerminalHeader.Parent := LTerminalPanel;
  LTerminalHeader.Align := TAlignLayout.Top;
  LTerminalHeader.Height := 44;

  FTerminalHeader := NewLabel(Self, LTerminalHeader, 'Terminal de salida',
    14, 13, 0, C_TEXT);
  FTerminalHeader.TextSettings.Font.Style := [TFontStyle.fsBold];

  LTerminalTools := TLayout.Create(Self);
  LTerminalTools.Parent := LTerminalHeader;
  LTerminalTools.Align := TAlignLayout.Right;
  LTerminalTools.Width := 128;
  LTerminalTools.Margins.Right := 8;

  FBtnClearTerminal := NewFlatButton(Self, LTerminalTools, 'Limpiar', 0, 7,
    110, 30);
  FBtnClearTerminal.OnClick := BtnClearTerminalClick;

  FTerminal := TListBox.Create(Self);
  FTerminal.Parent := LTerminalPanel;
  FTerminal.Align := TAlignLayout.Client;
  FTerminal.Margins.Left := 8;
  FTerminal.Margins.Top := 4;
  FTerminal.Margins.Right := 8;
  FTerminal.Margins.Bottom := 8;
  FTerminal.ItemHeight := 22;
  FTerminal.OnKeyDown := TerminalKeyDown;
  BuildTerminalMenu;
end;

procedure TMainForm.BuildTerminalMenu;
var
  LItem: TMenuItem;
begin
  FTerminalMenu := TPopupMenu.Create(Self);
  LItem := TMenuItem.Create(FTerminalMenu);
  LItem.Text := 'Copiar línea seleccionada';
  LItem.OnClick := CopyTerminalSelectionClick;
  FTerminalMenu.AddObject(LItem);
  LItem := TMenuItem.Create(FTerminalMenu);
  LItem.Text := 'Copiar todo el texto';
  LItem.OnClick := CopyTerminalAllClick;
  FTerminalMenu.AddObject(LItem);
  FTerminal.PopupMenu := FTerminalMenu;
end;

procedure TMainForm.TerminalKeyDown(Sender: TObject; var Key: Word;
  var KeyChar: Char; Shift: TShiftState);
begin
  if (Key = Ord('C')) and (ssCtrl in Shift) then
  begin
    Key := 0;
    KeyChar := #0;
    if ssShift in Shift then
      CopyTerminalAllClick(nil)
    else
      CopyTerminalSelectionClick(nil);
  end;
end;

procedure TMainForm.CopyTerminalSelectionClick(Sender: TObject);
var
  LIdx: Integer;
begin
  LIdx := FTerminal.ItemIndex;
  if (LIdx >= 0) and (LIdx < FTerminal.Items.Count) then
    SetAppClipboard(FTerminal.ListItems[LIdx].TagString);
end;

procedure TMainForm.CopyTerminalAllClick(Sender: TObject);
var
  I: Integer;
  LText: TStringList;
begin
  LText := TStringList.Create;
  try
    for I := 0 to FTerminal.Items.Count - 1 do
      LText.Add(FTerminal.ListItems[I].TagString);
    SetAppClipboard(LText.Text);
  finally
    LText.Free;
  end;
end;

procedure TMainForm.LoadTitleIcon;
var
  LStream: System.Classes.TResourceStream;
  LBitmap: FMX.Graphics.TBitmap;
begin
  if FTitleIcon = nil then
    Exit;
  try
    LStream := System.Classes.TResourceStream.Create(HInstance, 'GITICON',
      RT_RCDATA);
    try
      LBitmap := FMX.Graphics.TBitmap.Create;
      try
        LBitmap.LoadFromStream(LStream);
        FTitleIcon.Bitmap.Assign(LBitmap);
      finally
        LBitmap.Free;
      end;
    finally
      LStream.Free;
    end;
  except
  end;
end;

procedure TMainForm.ApplyFonts;
var
  LBase: Single;
begin
  SetAppFont(FSettings.FontName, FSettings.FontSize);
  LBase := FSettings.FontSize;
  ApplyAppFont(FRootLayout, FSettings.FontName, LBase);

  FTitleLabel.TextSettings.Font.Size := LBase + 4;
  FTitleLabel.TextSettings.Font.Style := [TFontStyle.fsBold];
  FBtnMin.FontSize := LBase + 4;
  FBtnMax.FontSize := LBase + 3;
  FBtnClose.FontSize := LBase + 3;
  FCommandsHeader.TextSettings.Font.Size := LBase + 1;
  FHelpHeader.TextSettings.Font.Size := LBase + 1;
  FCommitsHeader.TextSettings.Font.Size := LBase + 1;
  FTerminalHeader.TextSettings.Font.Size := LBase + 1;
  FStatusLabel.TextSettings.Font.Size := LBase - 1;
  FCommitDetail.TextSettings.Font.Size := LBase - 1;

  ApplyListFonts;
  UpdateCommandHelp;
end;

procedure TMainForm.ApplyListItemFont(AItem: TListBoxItem);
begin
  if AItem = nil then
    Exit;
  AItem.StyledSettings := AItem.StyledSettings -
    [TStyledSetting.Family, TStyledSetting.Size, TStyledSetting.FontColor];
  AItem.TextSettings.Font.Family := FSettings.ListFontName;
  AItem.TextSettings.Font.Size := FSettings.ListFontSize;
end;

procedure TMainForm.ApplyListFonts;
var
  I: Integer;
  LItem: TListBoxItem;
begin
  for I := 0 to FCommandList.Items.Count - 1 do
    ApplyListItemFont(FCommandList.ListItems[I]);
  for I := 0 to FCommitList.Items.Count - 1 do
    ApplyListItemFont(FCommitList.ListItems[I]);
  for I := 0 to FHelpList.Items.Count - 1 do
    ApplyListItemFont(FHelpList.ListItems[I]);
  for I := 0 to FTerminal.Items.Count - 1 do
  begin
    LItem := FTerminal.ListItems[I];
    ApplyListItemFont(LItem);
    LItem.TextSettings.FontColor := TerminalLineColor(LItem.TagString);
  end;

  FCommandList.ItemHeight := Round(FSettings.ListFontSize) + 16;
  FCommitList.ItemHeight := Round(FSettings.ListFontSize) + 15;
  FHelpList.ItemHeight := Round(FSettings.ListFontSize) + 8;
  FTerminal.ItemHeight := Round(FSettings.ListFontSize) + 9;
end;

procedure TMainForm.ApplyCommandColors;
var
  I: Integer;
  LItem: TListBoxItem;
  LCmd: TCommandInfo;
  LStyle: TFontStyles;
begin
  for I := 0 to FCommandList.Items.Count - 1 do
  begin
    LItem := FCommandList.ListItems[I];
    if (LItem.Tag >= 0) and (LItem.Tag <= High(FCommands)) then
    begin
      LCmd := FCommands[LItem.Tag];
      LStyle := LItem.TextSettings.Font.Style;
      if FProject.UsedCommands.IndexOf(LCmd.Name) >= 0 then
      begin
        LItem.TextSettings.FontColor := C_COMMAND_USED;
        Include(LStyle, TFontStyle.fsBold);
      end
      else
      begin
        LItem.TextSettings.FontColor := C_TEXT;
        Exclude(LStyle, TFontStyle.fsBold);
      end;
      LItem.TextSettings.Font.Style := LStyle;
    end;
  end;
end;

procedure TMainForm.MarkCommandUsed(const AName: string);
begin
  if FProject.UsedCommands.IndexOf(AName) < 0 then
  begin
    FProject.UsedCommands.Add(AName);
    if FRoot <> '' then
      FProject.Save(FRoot);
  end;
  ApplyCommandColors;
end;

procedure TMainForm.AddCommand(const AName, ADescription, AArgsTemplate,
  AToken, APrompt: string; ADangerous, ARefreshAfter: Boolean;
  AUseScanFilter: Boolean; AGroup: TCommandGroup; AWriteGitIgnore: Boolean);
var
  L: Integer;
begin
  L := Length(FCommands);
  SetLength(FCommands, L + 1);
  FCommands[L].Name := AName;
  FCommands[L].Description := ADescription;
  FCommands[L].ArgsTemplate := AArgsTemplate;
  FCommands[L].Token := AToken;
  FCommands[L].Prompt := APrompt;
  FCommands[L].Dangerous := ADangerous;
  FCommands[L].RefreshAfter := ARefreshAfter;
  FCommands[L].UseScanFilter := AUseScanFilter;
  FCommands[L].WriteGitIgnore := AWriteGitIgnore;
  FCommands[L].Group := AGroup;
end;

procedure TMainForm.PopulateCommands;
var
  I: Integer;
  LItem, LHeader: TListBoxItem;
  LCurrentGroup: TCommandGroup;
  LHasGroup: Boolean;
  LCmds: TCustomCommandArray;
  LG: TCommandGroup;
  LOrdered: TArray<TCommandInfo>;
begin
  SetLength(FCommands, 0);

  // --- Principiantes (solo si la carpeta no es un repositorio Git) ---
  if not FHasGit then
  begin
    AddCommand('1. Crear repositorio local',
      'Inicializa Git en esta carpeta (git init). Es el primer paso para empezar a versionar.',
      'init', '', '', False, True, False, cgBeginner);
    AddCommand('2. Añadir todos los archivos',
      'Prepara todos los archivos del proyecto para el commit (git add -A).',
      'add -A', '', '', False, False, False, cgBeginner);
    AddCommand('2b. Añadir solo los tipos marcados',
      'Genera/actualiza .gitignore con los tipos y carpetas marcados en Configuración y añade solo lo permitido (git add -A).',
      'add -A', '', '', False, False, True, cgBeginner);
    AddCommand('3. Commit con mensaje',
      'Crea el primer commit con un mensaje propio (git commit -m).',
      'commit -m {msg}', 'msg', 'Mensaje del commit:', False, True, False, cgBeginner);
    AddCommand('3b. Commit sin mensaje (automático)',
      'Crea el commit con un mensaje automático del programa.',
      'commit -m "Sapiem GIT Tool commit"', '', '', False, True, False, cgBeginner);
    AddCommand('4. Configurar la URL del remoto',
      'Añade el remoto origin con la URL del servidor (git remote add origin). Si ya existe, use "Cambiar URL del remoto".',
      'remote add origin {url}', 'url', 'URL del repositorio remoto:', False, False,
      False, cgBeginner);
    AddCommand('5. Renombrar la rama a main',
      'Renombra la rama actual a main (git branch -M main).',
      'branch -M main', '', '', False, True, False, cgBeginner);
    AddCommand('6. Subir a origin (push)',
      'Sube la rama main al remoto y la vincula como upstream (git push -u origin main).',
      'push -u origin main', '', '', False, False, False, cgBeginner);
  end;

  // --- Generales ---
  AddCommand('Estado del repositorio',
    'Muestra el estado actual del repositorio: archivos modificados, preparados y sin seguimiento.',
    'status', '', '', False, False, False, cgGeneral);
  AddCommand('Ver diferencias',
    'Muestra los cambios que aún no han sido preparados (working tree frente al índice).',
    'diff', '', '', False, False, False, cgGeneral);
  AddCommand('Ver diferencias preparadas',
    'Muestra los cambios que ya han sido añadidos al índice (staging area).',
    'diff --cached', '', '', False, False, False, cgGeneral);
  AddCommand('Historial reciente',
    'Muestra los últimos 25 commits en formato compacto con grafo y referencias.',
    'log --oneline --graph --decorate -25', '', '', False, False, False, cgGeneral);
  AddCommand('Listar ramas',
    'Muestra todas las ramas locales y remotas.',
    'branch -a', '', '', False, False, False, cgGeneral);
  AddCommand('Inicializar repositorio',
    'Crea un repositorio Git en la carpeta actual (git init).',
    'init', '', '', False, True, False, cgGeneral);
  AddCommand('Marcar carpeta como segura',
    'Registra la carpeta actual como segura para Git. Útil cuando Git informa "detected dubious ownership" o "safe.directory".',
    'config --global --add safe.directory {path}', 'path',
    'Ruta de la carpeta a marcar como segura:', False, False, False, cgGeneral);

  // --- Git local ---
  AddCommand('Añadir todos los cambios',
    'Prepara todos los cambios del árbol de trabajo para el próximo commit (git add -A).',
    'add -A', '', '', False, False, False, cgLocal);
  AddCommand('Añadir solo tipos marcados',
    'Genera/actualiza .gitignore con los tipos de archivo y carpetas marcados en Configuración y añade solo eso (git add -A).',
    'add -A', '', '', False, False, True, cgLocal);
  AddCommand('Generar .gitignore (tipos marcados)',
    'Crea o actualiza el archivo .gitignore en la raíz usando los tipos y carpetas marcados. Al incluirse en el repositorio, también se respeta en el remoto.',
    '', '', '', False, False, False, cgLocal, True);
  AddCommand('Commit con mensaje',
    'Crea un commit con los cambios preparados. Puede editar el mensaje y, si está configurado, se añadirá fecha y hora.',
    'commit -m {msg}', 'msg', 'Mensaje del commit:', False, True, False, cgLocal);
  AddCommand('Commit sin mensaje (automático)',
    'Crea un commit con un mensaje automático del programa.',
    'commit -m "Sapiem GIT Tool commit"', '', '', False, True, False, cgLocal);
  AddCommand('Commit vacío',
    'Crea un commit sin cambios. Útil para marcar un hito o registrar una nota.',
    'commit --allow-empty -m {msg}', 'msg', 'Mensaje del commit:', False, True,
    False, cgLocal);
  AddCommand('Deshacer último commit (suave)',
    'Deshace el último commit conservando los cambios en el árbol de trabajo (git reset --soft HEAD~1).',
    'reset --soft HEAD~1', '', '', False, True, False, cgLocal);
  AddCommand('Descartar último commit (duro)',
    'Elimina el último commit y descarta de forma permanente sus cambios (git reset --hard HEAD~1).',
    'reset --hard HEAD~1', '', '', True, True, False, cgLocal);
  AddCommand('Crear y cambiar de rama',
    'Crea una nueva rama y cambia a ella (git checkout -b).',
    'checkout -b {branch}', 'branch', 'Nombre de la nueva rama:', False, True,
    False, cgLocal);
  AddCommand('Cambiar de rama',
    'Cambia a una rama existente (git checkout).',
    'checkout {branch}', 'branch', 'Nombre de la rama:', False, True, False,
    cgLocal);
  AddCommand('Fusionar rama',
    'Fusiona la rama indicada en la rama actual (git merge).',
    'merge {branch}', 'branch', 'Rama a fusionar:', True, True, False, cgLocal);
  AddCommand('Renombrar rama actual a main',
    'Renombra la rama actual a main (git branch -M main). Útil para dejar la rama principal como main antes de subir.',
    'branch -M main', '', '', False, True, False, cgLocal);

  // --- Git remoto ---
  AddCommand('Ver remotos',
    'Muestra los repositorios remotos configurados y sus URL.',
    'remote -v', '', '', False, False, False, cgRemote);
  AddCommand('Configurar remoto origin',
    'Añade el remoto "origin" con la URL indicada (git remote add origin).',
    'remote add origin {url}', 'url', 'URL del repositorio remoto:', False,
    False, False, cgRemote);
  AddCommand('Cambiar URL del remoto',
    'Cambia la URL del remoto "origin" (git remote set-url origin).',
    'remote set-url origin {url}', 'url', 'Nueva URL del repositorio remoto:',
    False, False, False, cgRemote);
  AddCommand('Descargar cambios (fetch)',
    'Descarga las referencias de todos los remotos sin fusionar cambios (git fetch --all --prune).',
    'fetch --all --prune', '', '', False, False, False, cgRemote);
  AddCommand('Traer cambios (pull)',
    'Descarga y fusiona los cambios de la rama remota indicada (git pull origin).',
    'pull origin {branch}', 'branch', 'Rama remota:', False, True, False,
    cgRemote);
  AddCommand('Subir cambios (push)',
    'Envía los commits locales a la rama remota indicada (git push origin).',
    'push origin {branch}', 'branch', 'Rama remota:', False, False, False,
    cgRemote);
  AddCommand('Subir y vincular rama',
    'Envía la rama actual al remoto y la vincula como upstream (git push -u origin).',
    'push -u origin {branch}', 'branch', 'Rama a vincular:', False, False,
    False, cgRemote);
  AddCommand('Push forzado a main (--force)',
    'Sobrescribe la rama main del remoto con la local (git push -u origin main --force). ATENCIÓN: puede descartar commits del remoto.',
    'push -u origin main --force', '', '', True, False, False, cgRemote);
  AddCommand('Push forzado seguro a main (--force-with-lease)',
    'Sobrescribe main solo si el remoto no ha cambiado desde la última descarga (git push -u origin main --force-with-lease). Más seguro que --force.',
    'push -u origin main --force-with-lease', '', '', True, False, False,
    cgRemote);

  // --- Comandos personalizados (definidos por el usuario) ---
  LCmds := LoadCustomCommands;
  for I := 0 to High(LCmds) do
  begin
    case LCmds[I].Group of
      1:
        LG := cgLocal;
      2:
        LG := cgRemote;
    else
      LG := cgGeneral;
    end;
    AddCommand(LCmds[I].Name, LCmds[I].Description, LCmds[I].ArgsTemplate,
      LCmds[I].Token, LCmds[I].Prompt, LCmds[I].Dangerous,
      LCmds[I].RefreshAfter, LCmds[I].UseScanFilter, LG);
  end;

  // Reordenar por grupo (Principiantes, General, Local, Remoto) conservando el orden interno.
  SetLength(LOrdered, 0);
  for LG := Low(TCommandGroup) to High(TCommandGroup) do
    for I := 0 to High(FCommands) do
      if FCommands[I].Group = LG then
      begin
        SetLength(LOrdered, Length(LOrdered) + 1);
        LOrdered[High(LOrdered)] := FCommands[I];
      end;
  FCommands := LOrdered;

  FCommandList.BeginUpdate;
  try
    FCommandList.Clear;
    LHasGroup := False;
    LCurrentGroup := cgGeneral;
    for I := 0 to High(FCommands) do
    begin
      if (not LHasGroup) or (FCommands[I].Group <> LCurrentGroup) then
      begin
        LCurrentGroup := FCommands[I].Group;
        LHasGroup := True;
        LHeader := TListBoxItem.Create(FCommandList);
        LHeader.Parent := FCommandList;
        LHeader.Text := CommandGroupTitle(LCurrentGroup);
        LHeader.Selectable := False;
        LHeader.HitTest := False;
        LHeader.Tag := -1;
        ApplyListItemFont(LHeader);
        LHeader.TextSettings.Font.Style := [TFontStyle.fsBold];
        LHeader.TextSettings.FontColor := C_ACCENT_LIGHT;
      end;
      LItem := TListBoxItem.Create(FCommandList);
      LItem.Parent := FCommandList;
      LItem.Text := FCommands[I].Name;
      LItem.Tag := I;
      ApplyListItemFont(LItem);
      LItem.TextSettings.FontColor := C_TEXT;
    end;
  finally
    FCommandList.EndUpdate;
  end;
  ApplyCommandColors;
  FCommandList.ItemIndex := -1;
end;

function TMainForm.SelectedCommandIndex: Integer;
var
  LIdx: Integer;
  LItem: TListBoxItem;
begin
  Result := -1;
  LIdx := FCommandList.ItemIndex;
  if (LIdx < 0) or (LIdx >= FCommandList.Items.Count) then
    Exit;
  LItem := FCommandList.ListItems[LIdx];
  if LItem = nil then
    Exit;
  if (LItem.Tag >= 0) and (LItem.Tag <= High(FCommands)) then
    Result := LItem.Tag;
end;

procedure TMainForm.LoadRoot(const ADirectory: string);
begin
  if not TDirectory.Exists(ADirectory) then
  begin
    AppendTerminal('La carpeta no existe: ' + ADirectory + sLineBreak);
    Exit;
  end;
  FRoot := TPath.GetFullPath(ADirectory);
  FSettings.LastFolder := FRoot;
  FProject.Load(FRoot);
  FHasGit := TDirectory.Exists(TPath.Combine(FRoot, '.git'));
  PopulateCommands;
  FFolderPathLabel.Text := FRoot;
  FTerminal.Clear;
  FTermBuffer := '';
  LoadTerminalLog;
  AppendTerminal(sLineBreak + '== Repositorio: ' + FRoot + ' ==' + sLineBreak);
  RefreshCommits;
  UpdateCommandHelp;
end;

procedure TMainForm.RefreshCommits;
var
  LText: string;
begin
  if FRoot = '' then
    Exit;
  if FRunBusy then
    Exit;
  FCommitList.Clear;
  FCommitHashes.Clear;
  FCommitAuthors.Clear;
  FCommitDates.Clear;
  FCommitSubjects.Clear;
  FCommitDetail.Text := '';
  UpdateCommitButtons;
  LText := '';
  ExecuteGit(
    TArray<string>.Create('log', '--pretty=format:%h%x1f%an%x1f%ad%x1f%s',
      '--date=short', '-n', '200'), False,
    procedure(const AText: string)
    begin
      LText := LText + AText;
    end,
    procedure(AExitCode: Integer)
    begin
      if AExitCode = 0 then
        ParseCommits(LText)
      else
        FCommitDetail.Text := 'No se pudo leer el historial de commits.';
    end);
end;

procedure TMainForm.ParseCommits(const AText: string);
var
  LLines, LParts: TStringList;
  I, LIdx: Integer;
  LItem: TListBoxItem;
begin
  FCommitList.BeginUpdate;
  try
    FCommitList.Clear;
    FCommitHashes.Clear;
    FCommitAuthors.Clear;
    FCommitDates.Clear;
    FCommitSubjects.Clear;
    LLines := TStringList.Create;
    try
      LLines.Text := AText;
      for I := 0 to LLines.Count - 1 do
      begin
        if Trim(LLines[I]) = '' then
          Continue;
        LParts := TStringList.Create;
        try
          LParts.StrictDelimiter := True;
          LParts.Delimiter := #31;
          LParts.DelimitedText := LLines[I];
          if LParts.Count < 4 then
            Continue;
          LIdx := FCommitHashes.Count;
          FCommitHashes.Add(LParts[0]);
          FCommitAuthors.Add(LParts[1]);
          FCommitDates.Add(LParts[2]);
          FCommitSubjects.Add(LParts[3]);
          LItem := TListBoxItem.Create(FCommitList);
          LItem.Parent := FCommitList;
          LItem.Text := LParts[0] + '   ' + LParts[3];
          LItem.Tag := LIdx;
          ApplyListItemFont(LItem);
          LItem.TextSettings.FontColor := C_TEXT;
        finally
          LParts.Free;
        end;
      end;
    finally
      LLines.Free;
    end;
  finally
    FCommitList.EndUpdate;
  end;
  FCommitList.ItemIndex := -1;
  FCommitDetail.Text := IntToStr(FCommitHashes.Count) + ' commits cargados.';
  UpdateCommitButtons;
end;

function TMainForm.BuildDisplay(const AArgs: TArray<string>): string;
var
  I: Integer;
begin
  Result := 'git';
  for I := 0 to High(AArgs) do
  begin
    if (AArgs[I] = '') or AArgs[I].Contains(' ') then
      Result := Result + ' "' + AArgs[I] + '"'
    else
      Result := Result + ' ' + AArgs[I];
  end;
end;

function TMainForm.ParamDefault(const ACmd: TCommandInfo): string;
begin
  if ACmd.Token = 'branch' then
    Result := FProject.RemoteBranch
  else if ACmd.Token = 'url' then
    Result := FProject.RemoteUrl
  else if ACmd.Token = 'path' then
    Result := FRoot
  else
    Result := '';
end;

function TMainForm.BuildArgs(const ACmd: TCommandInfo;
  const AParamValue: string): TArray<string>;
var
  LParts: TArray<string>;
  I: Integer;
  LMsg, LBranch, LUrl, LPath, LValue: string;
begin
  if ACmd.UseScanFilter then
  begin
    SetLength(Result, 2);
    Result[0] := 'add';
    Result[1] := '-A';
    Exit;
  end;

  LMsg := '';
  LBranch := FProject.RemoteBranch;
  LUrl := FProject.RemoteUrl;
  LPath := FRoot;
  if ACmd.Token = 'msg' then
    LMsg := AParamValue
  else if ACmd.Token = 'branch' then
    LBranch := AParamValue
  else if ACmd.Token = 'url' then
    LUrl := AParamValue
  else if ACmd.Token = 'path' then
    LPath := AParamValue;

  LParts := ACmd.ArgsTemplate.Split([' '], TStringSplitOptions.ExcludeEmpty);
  SetLength(Result, Length(LParts));
  for I := 0 to High(LParts) do
  begin
    LValue := LParts[I];
    LValue := LValue.Replace('{msg}', LMsg);
    LValue := LValue.Replace('{branch}', LBranch);
    LValue := LValue.Replace('{url}', LUrl);
    LValue := LValue.Replace('{path}', LPath);
    Result[I] := LValue;
  end;
end;

function TMainForm.DefaultParamValue(const ACmd: TCommandInfo): string;
begin
  Result := ParamDefault(ACmd);
  if (ACmd.Token = 'msg') and FSettings.AppendTimestamp and
    (Trim(FSettings.TimestampFormat) <> '') then
    Result := FormatCommitStamp(FSettings.TimestampFormat, Now);
end;

function TMainForm.ParseCommandArgs(const AText: string): TArray<string>;
var
  I, LCount: Integer;
  LToken, LText: string;
  LInQuote, LHasChar: Boolean;
  LParts: TArray<string>;
  LTemp: string;
begin
  SetLength(LParts, 0);
  LCount := 0;
  LToken := '';
  LInQuote := False;
  LHasChar := False;
  LText := Trim(AText);
  for I := 1 to Length(LText) do
  begin
    if LText[I] = '"' then
    begin
      LInQuote := not LInQuote;
      LHasChar := True;
      Continue;
    end;
    if (LText[I] = ' ') and (not LInQuote) then
    begin
      if LHasChar then
      begin
        SetLength(LParts, LCount + 1);
        LParts[LCount] := LToken;
        Inc(LCount);
        LToken := '';
        LHasChar := False;
      end;
      Continue;
    end;
    LToken := LToken + LText[I];
    LHasChar := True;
  end;
  if LHasChar then
  begin
    SetLength(LParts, LCount + 1);
    LParts[LCount] := LToken;
    Inc(LCount);
  end;
  if (LCount > 0) and (LParts[0].ToLower = 'git') then
  begin
    for I := 1 to LCount - 1 do
    begin
      LTemp := LParts[I];
      LParts[I - 1] := LTemp;
    end;
    SetLength(LParts, LCount - 1);
  end;
  Result := LParts;
end;

procedure TMainForm.ExecuteSelectedCommand;
var
  LIdx: Integer;
  LCmd: TCommandInfo;
  LParam, LPrompt, LInitial, LFinal, LMsg: string;
  LArgs: TArray<string>;
  LBuild: TCommandBuildEvent;
begin
  if FRunBusy then
  begin
    AppendTerminal('Hay un comando en ejecución. Espere a que termine.' + sLineBreak);
    Exit;
  end;
  LIdx := SelectedCommandIndex;
  if LIdx < 0 then
    Exit;
  LCmd := FCommands[LIdx];

  if LCmd.WriteGitIgnore then
  begin
    MarkCommandUsed(LCmd.Name);
    SyncProjectGitIgnore;
    Exit;
  end;

  if LCmd.UseScanFilter and (FProject.FileTypes.Count = 0) and
    (FProject.FolderTypes.Count = 0) then
  begin
    ConfirmAction(Self, 'Sin tipos marcados',
      'No hay tipos de archivo ni carpetas marcados. Abra Configuraci'#$F3'n y marque al menos uno.');
    Exit;
  end;

  if LCmd.UseScanFilter then
    SyncProjectGitIgnore;

  LParam := DefaultParamValue(LCmd);
  if LCmd.Token <> '' then
    LPrompt := LCmd.Prompt
  else
    LPrompt := '';
  LInitial := BuildDisplay(BuildArgs(LCmd, LParam));

  LBuild :=
    function(const AParam: string): string
    begin
      Result := BuildDisplay(BuildArgs(LCmd, AParam));
    end;

  LMsg := LCmd.Description;
  if LCmd.Dangerous then
    LMsg := LMsg + sLineBreak + sLineBreak +
      'ATENCIÓN: esta acción puede descartar cambios de forma permanente.';

  if not AskExecuteCommand(Self, 'Ejecutar: ' + LCmd.Name, LMsg, LInitial,
    LPrompt, LParam, LBuild, LFinal) then
    Exit;

  LFinal := Trim(LFinal);
  if LFinal = '' then
    Exit;

  LArgs := ParseCommandArgs(LFinal);
  if Length(LArgs) = 0 then
    Exit;

  MarkCommandUsed(LCmd.Name);
  ExecuteGit(LArgs, True, nil,
    procedure(AExitCode: Integer)
    begin
      if LCmd.RefreshAfter then
        RefreshCommits;
    end);
end;

procedure TMainForm.ExecuteCommitAction;
var
  LIdx: Integer;
  LText: string;
begin
  if FRunBusy then
    Exit;
  LIdx := FCommitList.ItemIndex;
  if (LIdx < 0) or (LIdx >= FCommitHashes.Count) then
    Exit;
  LText := 'Commit ' + FCommitHashes[LIdx] + sLineBreak +
    FCommitAuthors[LIdx] + '  |  ' + FCommitDates[LIdx] + sLineBreak +
    FCommitSubjects[LIdx];
  case ChooseCommitAction(Self, LText) of
    caShow:
      BtnShowCommitClick(nil);
    caRevert:
      BtnRevertCommitClick(nil);
    caReset:
      BtnResetCommitClick(nil);
  end;
end;

procedure TMainForm.ExecuteGit(const AArgs: TArray<string>; AVisible: Boolean;
  const AOnText: TTextEvent; const AOnDone: TExitEvent);
begin
  if FRunBusy then
    Exit;
  FRunBusy := True;
  UpdateBusy(True);
  if AVisible then
    AppendTerminal(sLineBreak + '> ' + BuildDisplay(AArgs) + sLineBreak);
  TGitRunner.RunAsync(FRoot, AArgs,
    procedure(const AText: string)
    begin
      if AVisible then
        AppendTerminal(AText);
      if Assigned(AOnText) then
        AOnText(AText);
    end,
    procedure(AExitCode: Integer)
    begin
      FRunBusy := False;
      UpdateBusy(False);
      if AVisible then
        AppendTerminal(sLineBreak + '[código de salida: ' +
          IntToStr(AExitCode) + ']' + sLineBreak);
      FStatusLabel.Text := 'Listo (último código: ' + IntToStr(AExitCode) + ')';
      if Assigned(AOnDone) then
        AOnDone(AExitCode);
    end);
end;

procedure TMainForm.AppendTerminal(const AText: string);
begin
  AppendTerminalUI(AText);
  AppendLogFile(AText);
end;

procedure TMainForm.AppendTerminalUI(const AText: string);
var
  LBuffer, LLine: string;
  P: Integer;
  LItem, LLast: TListBoxItem;
begin
  LBuffer := AText.Replace(#13#10, #10).Replace(#13, #10);
  FTermBuffer := FTermBuffer + LBuffer;
  LLast := nil;
  FTerminal.BeginUpdate;
  try
    repeat
      P := Pos(#10, FTermBuffer);
      if P = 0 then
        Break;
      LLine := Copy(FTermBuffer, 1, P - 1);
      Delete(FTermBuffer, 1, P);
      LItem := TListBoxItem.Create(FTerminal);
      LItem.Parent := FTerminal;
      LItem.Text := LLine;
      LItem.TagString := LLine;
      LItem.Selectable := True;
      ApplyListItemFont(LItem);
      LItem.TextSettings.FontColor := TerminalLineColor(LLine);
      LLast := LItem;
    until False;
    while FTerminal.Items.Count > 4000 do
      FTerminal.ListItems[0].Free;
  finally
    FTerminal.EndUpdate;
  end;
  if LLast <> nil then
    FTerminal.ScrollToItem(LLast);
end;

procedure TMainForm.AppendLogFile(const AText: string);
var
  LFile: string;
begin
  if not FSettings.SaveLog then
    Exit;
  if (FRoot = '') or (AText = '') then
    Exit;
  LFile := ProjectLogFileName(FRoot);
  try
    TFile.AppendAllText(LFile, AText, TEncoding.UTF8);
  except
  end;
end;

procedure TMainForm.LoadTerminalLog;
var
  LFile, LText: string;
  LLines: TStringList;
  I, LFrom: Integer;
begin
  if not FSettings.SaveLog then
    Exit;
  if FRoot = '' then
    Exit;
  LFile := ProjectLogFileName(FRoot);
  if not TFile.Exists(LFile) then
    Exit;
  try
    LText := TFile.ReadAllText(LFile, TEncoding.UTF8);
  except
    Exit;
  end;
  if LText = '' then
    Exit;
  LLines := TStringList.Create;
  try
    LLines.Text := LText;
    LFrom := 0;
    if LLines.Count > 2000 then
      LFrom := LLines.Count - 2000;
    for I := LFrom to LLines.Count - 1 do
      AppendTerminalUI(LLines[I] + sLineBreak);
  finally
    LLines.Free;
  end;
end;

procedure TMainForm.SyncProjectGitIgnore;
var
  LFile: string;
begin
  if FRoot = '' then
    Exit;
  if SyncGitIgnore(FRoot, FProject.FileTypes, FProject.FolderTypes, LFile) then
    AppendTerminal('== .gitignore actualizado: ' + LFile + ' ==' + sLineBreak)
  else
    AppendTerminal('No se pudo actualizar .gitignore en: ' + FRoot + sLineBreak);
end;

procedure TMainForm.AddHelpLine(const AText: string; AColor: TAlphaColor;
  ABold, AMono: Boolean);
var
  LItem: TListBoxItem;
begin
  LItem := TListBoxItem.Create(FHelpList);
  LItem.Parent := FHelpList;
  LItem.Text := AText;
  LItem.Selectable := False;
  ApplyListItemFont(LItem);
  if ABold then
    LItem.TextSettings.Font.Style := [TFontStyle.fsBold];
  LItem.TextSettings.FontColor := AColor;
end;

procedure TMainForm.AddHelpWrapped(const AText: string; AColor: TAlphaColor;
  ABold, AMono: Boolean);
var
  LLines: TStringList;
  I, LMax: Integer;
begin
  LMax := Trunc(300 / (FSettings.ListFontSize * 0.62));
  if LMax < 18 then
    LMax := 18;
  LLines := WrapTextLines(AText, LMax);
  try
    for I := 0 to LLines.Count - 1 do
      AddHelpLine(LLines[I], AColor, ABold, AMono);
  finally
    LLines.Free;
  end;
end;

procedure TMainForm.UpdateCommandHelp;
var
  LIdx: Integer;
  LCmd: TCommandInfo;
begin
  LIdx := SelectedCommandIndex;
  FHelpList.BeginUpdate;
  try
    FHelpList.Clear;
    if LIdx < 0 then
    begin
      if not FHasGit then
      begin
        AddHelpWrapped('Esta carpeta todavía no es un repositorio Git.',
          C_TERM_WARN, True, False);
        AddHelpLine('', C_TEXT_DIM, False, False);
        AddHelpWrapped('Siga los pasos de la sección PRINCIPIANTES de la lista:',
          C_TEXT, False, False);
        AddHelpLine('', C_TEXT_DIM, False, False);
        AddHelpLine('1. Crear repositorio local (git init)', C_TEXT, False, False);
        AddHelpLine('2. Añadir todos los archivos (o solo los tipos marcados)',
          C_TEXT, False, False);
        AddHelpLine('3. Hacer el primer commit (con o sin mensaje)', C_TEXT, False, False);
        AddHelpLine('4. Configurar la URL del remoto (git remote add origin)',
          C_TEXT, False, False);
        AddHelpLine('5. Renombrar la rama a main (git branch -M main)',
          C_TEXT, False, False);
        AddHelpLine('6. Subir a origin (git push -u origin main)', C_TEXT, False, False);
      end
      else
        AddHelpWrapped('Seleccione un comando de la lista para ver su ayuda.',
          C_TEXT_DIM, False, False);
    end
    else
    begin
      LCmd := FCommands[LIdx];
      AddHelpWrapped(LCmd.Name, C_ACCENT_LIGHT, True, False);
      AddHelpLine('', C_TEXT_DIM, False, False);
      AddHelpWrapped(LCmd.Description, C_TEXT, False, False);
      AddHelpLine('', C_TEXT_DIM, False, False);
      AddHelpLine('Comando:', C_TEXT_DIM, True, False);
      if LCmd.WriteGitIgnore then
        AddHelpWrapped('Genera o actualiza el archivo .gitignore en la raíz del ' +
          'proyecto según los tipos marcados (no ejecuta git).', C_ACCENT, False,
          False)
      else
        AddHelpWrapped('git ' + LCmd.ArgsTemplate, C_ACCENT, False, True);
      if LCmd.UseScanFilter then
      begin
        AddHelpLine('', C_TEXT_DIM, False, False);
        AddHelpWrapped('Antes de ejecutar se genera/actualiza .gitignore con los ' +
          'tipos marcados.', C_TERM_INFO, False, False);
      end;
      if LCmd.Token <> '' then
      begin
        AddHelpLine('', C_TEXT_DIM, False, False);
        AddHelpWrapped('Parámetro: ' + LCmd.Prompt, C_TERM_WARN, False, False);
      end;
      if LCmd.Dangerous then
      begin
        AddHelpLine('', C_TEXT_DIM, False, False);
        AddHelpWrapped('Acción destructiva: se pedirá confirmación antes de ejecutar.',
          C_TERM_ERR, False, False);
      end;
    end;
  finally
    FHelpList.EndUpdate;
  end;
  FHelpList.ViewportPosition := PointF(0, 0);
end;

procedure TMainForm.UpdateCommitDetail;
var
  LIdx: Integer;
begin
  LIdx := FCommitList.ItemIndex;
  if (LIdx < 0) or (LIdx >= FCommitHashes.Count) then
  begin
    if FCommitHashes.Count > 0 then
      FCommitDetail.Text := IntToStr(FCommitHashes.Count) + ' commits cargados.'
    else
      FCommitDetail.Text := '';
    Exit;
  end;
  FCommitDetail.Text := FCommitHashes[LIdx] + '   |   ' +
    FCommitAuthors[LIdx] + '   |   ' + FCommitDates[LIdx] + '   |   ' +
    FCommitSubjects[LIdx];
end;

procedure TMainForm.UpdateBusy(ABusy: Boolean);
begin
  if ABusy then
  begin
    FStatusLabel.Text := 'Ejecutando...';
    FCommandList.Enabled := False;
    FCommitList.Enabled := False;
    FBtnFolder.Enabled := False;
    FBtnSettings.Enabled := False;
    FBtnRefresh.Enabled := False;
    FBtnShowCommit.Enabled := False;
    FBtnRevertCommit.Enabled := False;
    FBtnResetCommit.Enabled := False;
  end
  else
  begin
    FCommandList.Enabled := True;
    FCommitList.Enabled := True;
    FBtnFolder.Enabled := True;
    FBtnSettings.Enabled := True;
    FBtnRefresh.Enabled := True;
    UpdateCommitButtons;
  end;
end;

procedure TMainForm.UpdateCommitButtons;
var
  LHas: Boolean;
begin
  LHas := FCommitList.ItemIndex >= 0;
  FBtnShowCommit.Enabled := LHas and not FRunBusy;
  FBtnRevertCommit.Enabled := LHas and not FRunBusy;
  FBtnResetCommit.Enabled := LHas and not FRunBusy;
end;

procedure TMainForm.ApplyOpacity;
var
  LValue: Integer;
begin
  LValue := FSettings.Opacity;
  if LValue < 30 then
    LValue := 30;
  if LValue > 100 then
    LValue := 100;
{$IFDEF MSWINDOWS}
  if FRootLayout <> nil then
    FRootLayout.Opacity := 1;
  ApplyWindowOpacity(Self, LValue);
{$ELSE}
  if FRootLayout <> nil then
    FRootLayout.Opacity := LValue / 100;
{$ENDIF}
end;

procedure TMainForm.CommandListChange(Sender: TObject);
begin
  UpdateCommandHelp;
end;

procedure TMainForm.CommandListClick(Sender: TObject);
begin
  ExecuteSelectedCommand;
end;

procedure TMainForm.CommandListKeyDown(Sender: TObject; var Key: Word;
  var KeyChar: Char; Shift: TShiftState);
begin
  if Key = vkReturn then
  begin
    Key := 0;
    KeyChar := #0;
    ExecuteSelectedCommand;
  end;
end;

procedure TMainForm.CommandListMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Single);
var
  LItem: TListBoxItem;
  LIdx: Integer;
  LName: string;
begin
  if Button <> TMouseButton.mbRight then
    Exit;
  LItem := FCommandList.ItemByPoint(X, Y);
  if LItem <> nil then
    LIdx := LItem.Tag
  else
    LIdx := FCommandList.ItemIndex;
  if (LIdx < 0) or (LIdx > High(FCommands)) then
    Exit;
  LName := FCommands[LIdx].Name;
  if FProject.UsedCommands.IndexOf(LName) >= 0 then
  begin
    FProject.UsedCommands.Delete(FProject.UsedCommands.IndexOf(LName));
    if FRoot <> '' then
      FProject.Save(FRoot);
    ApplyCommandColors;
    AppendTerminal('"' + LName + '" quitado de los más usados del proyecto.' +
      sLineBreak);
  end;
end;

procedure TMainForm.CommitListChange(Sender: TObject);
begin
  UpdateCommitDetail;
  UpdateCommitButtons;
end;

procedure TMainForm.CommitListClick(Sender: TObject);
begin
  ExecuteCommitAction;
end;

procedure TMainForm.CommitListKeyDown(Sender: TObject; var Key: Word;
  var KeyChar: Char; Shift: TShiftState);
begin
  if Key = vkReturn then
  begin
    Key := 0;
    KeyChar := #0;
    ExecuteCommitAction;
  end;
end;

procedure TMainForm.BtnSelectFolderClick(Sender: TObject);
var
  LPath: string;
begin
  LPath := FRoot;
  if AskParameter(Self, 'Seleccionar carpeta',
    'Escriba la ruta de la carpeta del repositorio Git:', FRoot, LPath) then
  begin
    if TDirectory.Exists(LPath) then
      LoadRoot(LPath)
    else
    begin
      AppendTerminal('La carpeta indicada no existe: ' + LPath + sLineBreak);
      FStatusLabel.Text := 'La carpeta indicada no existe';
    end;
  end;
end;

procedure TMainForm.BtnSettingsClick(Sender: TObject);
begin
  if ShowSettingsDialog(Self, FSettings, FProject, FRoot) then
  begin
    ApplyOpacity;
    FSettings.Save;
    FProject.Save(FRoot);
    try
      ApplyContextMenu(FSettings.ContextMenu);
    except
    end;
    AppendTerminal('Configuraci'#$F3'n guardada.' + sLineBreak);
  end;
  // Reflejar los cambios del editor de comandos (se guarda por separado).
  PopulateCommands;
  ApplyFonts;
  UpdateCommandHelp;
end;

procedure TMainForm.BtnRefreshCommitsClick(Sender: TObject);
begin
  RefreshCommits;
end;

procedure TMainForm.BtnShowCommitClick(Sender: TObject);
var
  LIdx: Integer;
begin
  LIdx := FCommitList.ItemIndex;
  if (LIdx < 0) or (LIdx >= FCommitHashes.Count) then
    Exit;
  if not ConfirmAction(Self, 'Ver cambios del commit',
    'Se mostrará el resumen de cambios del commit ' + FCommitHashes[LIdx] + '.') then
    Exit;
  ExecuteGit(TArray<string>.Create('show', '--stat', '--oneline',
    FCommitHashes[LIdx]), True, nil, nil);
end;

procedure TMainForm.BtnRevertCommitClick(Sender: TObject);
var
  LIdx: Integer;
  LHash: string;
begin
  LIdx := FCommitList.ItemIndex;
  if (LIdx < 0) or (LIdx >= FCommitHashes.Count) then
    Exit;
  LHash := FCommitHashes[LIdx];
  if not ConfirmAction(Self, 'Revertir commit',
    'Se creará un nuevo commit que revierte los cambios de ' + LHash +
    '. El historial se conserva.' + sLineBreak + sLineBreak +
    'Comando: git revert --no-edit ' + LHash) then
    Exit;
  ExecuteGit(TArray<string>.Create('revert', '--no-edit', LHash), True, nil,
    procedure(AExitCode: Integer)
    begin
      RefreshCommits;
    end);
end;

procedure TMainForm.BtnResetCommitClick(Sender: TObject);
var
  LIdx: Integer;
  LHash: string;
begin
  LIdx := FCommitList.ItemIndex;
  if (LIdx < 0) or (LIdx >= FCommitHashes.Count) then
    Exit;
  LHash := FCommitHashes[LIdx];
  if not ConfirmAction(Self, 'Reset duro al commit',
    'Se moverá la rama actual a ' + LHash +
    ' y se descartarán de forma permanente todos los cambios posteriores.' +
    sLineBreak + sLineBreak + 'Comando: git reset --hard ' + LHash +
    sLineBreak + sLineBreak + 'ATENCIÓN: esta acción no se puede deshacer fácilmente.') then
    Exit;
  ExecuteGit(TArray<string>.Create('reset', '--hard', LHash), True, nil,
    procedure(AExitCode: Integer)
    begin
      RefreshCommits;
    end);
end;

procedure TMainForm.BtnClearTerminalClick(Sender: TObject);
begin
  FTerminal.Clear;
  FTermBuffer := '';
end;

procedure TMainForm.BtnMinimizeClick(Sender: TObject);
{$IFDEF MSWINDOWS}
var
  LW: TWinWindowHandle;
{$ENDIF}
begin
{$IFDEF MSWINDOWS}
  if Handle <> nil then
  begin
    LW := WindowHandleToPlatform(Handle);
    if (LW <> nil) and (LW.Wnd <> 0) then
      ShowWindow(LW.Wnd, SW_MINIMIZE);
  end;
{$ELSE}
  WindowState := TWindowState.wsMinimized;
{$ENDIF}
end;

procedure TMainForm.BtnMaximizeClick(Sender: TObject);
begin
  ToggleMaximize;
end;

procedure TMainForm.BtnCloseClick(Sender: TObject);
begin
  Close;
end;

procedure TMainForm.ToggleMaximize;
begin
  if WindowState = TWindowState.wsMaximized then
    WindowState := TWindowState.wsNormal
  else
    WindowState := TWindowState.wsMaximized;
end;

procedure TMainForm.TitleBarMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Single);
begin
  if Button = TMouseButton.mbLeft then
    StartFormDrag(Self);
end;

procedure TMainForm.TitleBarDblClick(Sender: TObject);
begin
  ToggleMaximize;
end;

procedure TMainForm.FormCloseHandler(Sender: TObject; var Action: TCloseAction);
begin
  FSettings.Save;
  if FRoot <> '' then
    FProject.Save(FRoot);
end;

procedure TMainForm.EnableNativeResize;
{$IFDEF MSWINDOWS}
var
  LW: TWinWindowHandle;
  LH: HWND;
  LStyle: LONG_PTR;
  LICC: TInitCommonControlsEx;
  LPolicy: Integer;
begin
  if FNativeResizeEnabled or (Handle = nil) then
    Exit;
  LW := WindowHandleToPlatform(Handle);
  if (LW = nil) or (LW.Wnd = 0) then
    Exit;
  LH := LW.Wnd;
  LICC.dwSize := SizeOf(TInitCommonControlsEx);
  LICC.dwICC := ICC_STANDARD_CLASSES;
  InitCommonControlsEx(LICC);
  if not SetWindowSubclass(LH, @MainFormSubclassProc, 1, 0) then
    Exit;
  FNativeResizeEnabled := True;
  LStyle := GetWindowLongPtr(LH, GWL_STYLE);
  SetWindowLongPtr(LH, GWL_STYLE, LStyle or WS_THICKFRAME);
  SetWindowPos(LH, 0, 0, 0, 0, 0,
    SWP_NOMOVE or SWP_NOSIZE or SWP_NOZORDER or SWP_FRAMECHANGED);
  LPolicy := DWMNCRP_DISABLED;
  DwmSetWindowAttribute(LH, DWMWA_NCRENDERING_POLICY, @LPolicy,
    SizeOf(LPolicy));
end;
{$ELSE}
begin
end;
{$ENDIF}

procedure TMainForm.FormShowHandler(Sender: TObject);
begin
  EnableNativeResize;
  TThread.Queue(nil,
    procedure
    begin
      if not (csDestroying in ComponentState) then
      begin
        ApplyOpacity;
        FCommandList.SetFocus;
      end;
    end);
end;

end.
