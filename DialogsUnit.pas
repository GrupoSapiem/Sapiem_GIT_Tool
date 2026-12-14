unit DialogsUnit;

interface

uses
  System.Classes;

type
  TCommitAction = (caNone, caShow, caRevert, caReset);

  TCommandBuildEvent = reference to function(const AParam: string): string;

function ConfirmAction(AOwner: TComponent; const ATitle, AMessage: string): Boolean;
function AskParameter(AOwner: TComponent; const ATitle, APrompt,
  ADefault: string; out AValue: string): Boolean;
function AskExecuteCommand(AOwner: TComponent; const ATitle, ADescription,
  AInitialCommand, AParamPrompt, AParamValue: string;
  const ABuild: TCommandBuildEvent; out AFinalCommand: string): Boolean;
function ChooseCommitAction(AOwner: TComponent;
  const ACommitText: string): TCommitAction;

implementation

uses
  System.SysUtils, System.UITypes,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Layouts, FMX.StdCtrls, FMX.Edit,
  FMX.Objects, FMX.Graphics,
  ThemeUnit;

type
  TThemedDialog = class(TForm)
  protected
    procedure BuildChrome(const ATitle: string);
    procedure TitleMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Single);
    procedure CloseClick(Sender: TObject);
  end;

  TConfirmForm = class(TThemedDialog)
  private
    FMessage: string;
    procedure BuildUI(ATitle: string);
    procedure BtnOkClick(Sender: TObject);
    procedure BtnCancelClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent; const ATitle, AMessage: string); reintroduce;
  end;

  TParamForm = class(TThemedDialog)
  private
    FPrompt: string;
    FDefault: string;
    FValue: string;
    FEdit: TEdit;
    procedure BuildUI(ATitle: string);
    procedure BtnOkClick(Sender: TObject);
    procedure BtnCancelClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent; const ATitle, APrompt,
      ADefault: string); reintroduce;
    property Value: string read FValue;
  end;

  TCommitActionForm = class(TThemedDialog)
  private
    FMessage: string;
    FAction: TCommitAction;
    procedure BuildUI(ATitle: string);
    procedure ChooseAction(Sender: TObject);
    procedure CancelClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent; const ATitle,
      AMessage: string); reintroduce;
    property Action: TCommitAction read FAction;
  end;

  TExecuteCommandForm = class(TThemedDialog)
  private
    FDescription: string;
    FInitialCommand: string;
    FParamPrompt: string;
    FParamValue: string;
    FBuild: TCommandBuildEvent;
    FFinalCommand: string;
    FCommandEdit: TEdit;
    FParamEdit: TEdit;
    procedure BuildUI(ATitle: string);
    procedure ParamChanged(Sender: TObject);
    procedure BtnOkClick(Sender: TObject);
    procedure BtnCancelClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent; const ATitle, ADescription,
      AInitialCommand, AParamPrompt, AParamValue: string;
      const ABuild: TCommandBuildEvent); reintroduce;
    property FinalCommand: string read FFinalCommand;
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
  Result.Height := 36;
  if APrimary then
    Result.AccentColor := C_ACCENT;
end;

procedure AddDialogTitleBar(AForm: TForm; const ATitle: string;
  ATitleMouseDown: TMouseEvent; ACloseClick: TNotifyEvent);
var
  LTitleBar, LAccent: TRectangle;
  LDrag: TLayout;
  LTitle: TLabel;
  LClose: TFlatButton;
begin
  LTitleBar := TRectangle.Create(AForm);
  LTitleBar.Parent := AForm;
  LTitleBar.Align := TAlignLayout.Top;
  LTitleBar.Height := 44;
  LTitleBar.Fill.Color := C_TITLEBAR;
  LTitleBar.Stroke.Kind := TBrushKind.None;
  LTitleBar.OnMouseDown := ATitleMouseDown;

  LAccent := TRectangle.Create(AForm);
  LAccent.Parent := LTitleBar;
  LAccent.Align := TAlignLayout.Bottom;
  LAccent.Height := 2;
  LAccent.Fill.Color := C_ACCENT;
  LAccent.Stroke.Kind := TBrushKind.None;
  LAccent.HitTest := False;

  LClose := TFlatButton.Create(AForm);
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
  LClose.OnClick := ACloseClick;

  LDrag := TLayout.Create(AForm);
  LDrag.Parent := LTitleBar;
  LDrag.Align := TAlignLayout.Client;
  LDrag.HitTest := True;
  LDrag.OnMouseDown := ATitleMouseDown;

  LTitle := TLabel.Create(AForm);
  LTitle.Parent := LDrag;
  LTitle.Align := TAlignLayout.Client;
  LTitle.Margins.Left := 14;
  LTitle.Margins.Right := 8;
  LTitle.Text := ATitle;
  LTitle.TextSettings.FontColor := C_TEXT;
  LTitle.TextSettings.Font.Style := [TFontStyle.fsBold];
  LTitle.TextSettings.VertAlign := TTextAlign.Center;
  LTitle.TextSettings.WordWrap := False;
  LTitle.TextSettings.Trimming := TTextTrimming.Character;
  LTitle.StyledSettings := LTitle.StyledSettings -
    [TStyledSetting.FontColor, TStyledSetting.Family, TStyledSetting.Size];
  LTitle.HitTest := False;
end;

procedure TThemedDialog.TitleMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Single);
begin
  if Button = TMouseButton.mbLeft then
    StartFormDrag(Self);
end;

procedure TThemedDialog.CloseClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

procedure TThemedDialog.BuildChrome(const ATitle: string);
begin
  AddDialogTitleBar(Self, ATitle, TitleMouseDown, CloseClick);
end;

procedure TConfirmForm.BuildUI(ATitle: string);
var
  LMain, LButtons, LText: TLayout;
  LBottom: TRectangle;
  LLabel: TLabel;
begin
  Caption := ATitle;
  Width := 700;
  Height := 340;
  BorderStyle := TFmxFormBorderStyle.None;
  Position := TFormPosition.ScreenCenter;
  Fill.Color := C_BG;

  BuildChrome(ATitle);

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

  with NewButton(LButtons, 'Ejecutar', 0, 0, 120, True) do
    OnClick := BtnOkClick;
  with NewButton(LButtons, 'Cancelar', 138, 0, 120) do
    OnClick := BtnCancelClick;

  LText := TLayout.Create(LMain);
  LText.Parent := LMain;
  LText.Align := TAlignLayout.Client;
  LText.Margins.Left := 20;
  LText.Margins.Top := 20;
  LText.Margins.Right := 20;
  LText.Margins.Bottom := 12;

  LLabel := TLabel.Create(LText);
  LLabel.Parent := LText;
  LLabel.Align := TAlignLayout.Client;
  LLabel.AutoSize := False;
  LLabel.Text := FMessage;
  LLabel.TextSettings.WordWrap := True;
  LLabel.TextSettings.VertAlign := TTextAlign.Leading;
  LLabel.TextSettings.FontColor := C_TEXT;
  LLabel.StyledSettings := LLabel.StyledSettings -
    [TStyledSetting.FontColor, TStyledSetting.Family, TStyledSetting.Size];

  ApplyAppFont(Self, AppFontFamily, AppFontSize);
end;

procedure TConfirmForm.BtnOkClick(Sender: TObject);
begin
  ModalResult := mrOk;
end;

procedure TConfirmForm.BtnCancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

constructor TConfirmForm.Create(AOwner: TComponent; const ATitle,
  AMessage: string);
begin
  inherited CreateNew(AOwner);
  FMessage := AMessage;
  BuildUI(ATitle);
end;

procedure TParamForm.BuildUI(ATitle: string);
var
  LMain, LButtons, LProm: TLayout;
  LBottom: TRectangle;
  LLabel: TLabel;
begin
  Caption := ATitle;
  Width := 700;
  Height := 250;
  BorderStyle := TFmxFormBorderStyle.None;
  Position := TFormPosition.ScreenCenter;
  Fill.Color := C_BG;

  BuildChrome(ATitle);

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

  with NewButton(LButtons, 'Aceptar', 0, 0, 120, True) do
    OnClick := BtnOkClick;
  with NewButton(LButtons, 'Cancelar', 138, 0, 120) do
    OnClick := BtnCancelClick;

  LProm := TLayout.Create(LMain);
  LProm.Parent := LMain;
  LProm.Align := TAlignLayout.Client;
  LProm.Margins.Left := 20;
  LProm.Margins.Top := 20;
  LProm.Margins.Right := 20;
  LProm.Margins.Bottom := 12;

  LLabel := TLabel.Create(LProm);
  LLabel.Parent := LProm;
  LLabel.Position.X := 0;
  LLabel.Position.Y := 0;
  LLabel.Width := 640;
  LLabel.Height := 28;
  LLabel.Text := FPrompt;
  LLabel.TextSettings.FontColor := C_TEXT;
  LLabel.StyledSettings := LLabel.StyledSettings -
    [TStyledSetting.FontColor, TStyledSetting.Family, TStyledSetting.Size];

  FEdit := TEdit.Create(LProm);
  FEdit.Parent := LProm;
  FEdit.Position.X := 0;
  FEdit.Position.Y := 40;
  FEdit.Width := 640;
  FEdit.Height := 36;
  FEdit.Text := FDefault;

  ApplyAppFont(Self, AppFontFamily, AppFontSize);
end;

procedure TParamForm.BtnOkClick(Sender: TObject);
begin
  FValue := Trim(FEdit.Text);
  ModalResult := mrOk;
end;

procedure TParamForm.BtnCancelClick(Sender: TObject);
begin
  FValue := '';
  ModalResult := mrCancel;
end;

constructor TParamForm.Create(AOwner: TComponent; const ATitle, APrompt,
  ADefault: string);
begin
  inherited CreateNew(AOwner);
  FPrompt := APrompt;
  FDefault := ADefault;
  BuildUI(ATitle);
end;

procedure TCommitActionForm.BuildUI(ATitle: string);
var
  LMain, LButtons, LText: TLayout;
  LBottom: TRectangle;
  LLabel: TLabel;
  LReset: TFlatButton;
begin
  Caption := ATitle;
  Width := 760;
  Height := 270;
  BorderStyle := TFmxFormBorderStyle.None;
  Position := TFormPosition.ScreenCenter;
  Fill.Color := C_BG;

  BuildChrome(ATitle);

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
  LButtons.Width := 526;
  LButtons.Margins.Right := 16;
  LButtons.Margins.Top := 14;
  LButtons.Margins.Bottom := 14;

  with NewButton(LButtons, 'Ver cambios', 0, 0, 130, True) do
  begin
    Tag := Ord(caShow);
    OnClick := ChooseAction;
  end;
  with NewButton(LButtons, 'Revertir', 142, 0, 120) do
  begin
    Tag := Ord(caRevert);
    OnClick := ChooseAction;
  end;
  LReset := NewButton(LButtons, 'Reset duro', 274, 0, 120);
  LReset.AccentColor := C_TERM_ERR;
  LReset.Tag := Ord(caReset);
  LReset.OnClick := ChooseAction;
  with NewButton(LButtons, 'Cancelar', 406, 0, 120) do
    OnClick := CancelClick;

  LText := TLayout.Create(LMain);
  LText.Parent := LMain;
  LText.Align := TAlignLayout.Client;
  LText.Margins.Left := 20;
  LText.Margins.Top := 20;
  LText.Margins.Right := 20;
  LText.Margins.Bottom := 12;

  LLabel := TLabel.Create(LText);
  LLabel.Parent := LText;
  LLabel.Align := TAlignLayout.Client;
  LLabel.AutoSize := False;
  LLabel.Text := FMessage;
  LLabel.TextSettings.WordWrap := True;
  LLabel.TextSettings.VertAlign := TTextAlign.Leading;
  LLabel.TextSettings.FontColor := C_TEXT;
  LLabel.StyledSettings := LLabel.StyledSettings -
    [TStyledSetting.FontColor, TStyledSetting.Family, TStyledSetting.Size];

  ApplyAppFont(Self, AppFontFamily, AppFontSize);
end;

procedure TCommitActionForm.ChooseAction(Sender: TObject);
begin
  FAction := TCommitAction(TFlatButton(Sender).Tag);
  ModalResult := mrOk;
end;

procedure TCommitActionForm.CancelClick(Sender: TObject);
begin
  FAction := caNone;
  ModalResult := mrCancel;
end;

constructor TCommitActionForm.Create(AOwner: TComponent; const ATitle,
  AMessage: string);
begin
  inherited CreateNew(AOwner);
  FMessage := AMessage;
  FAction := caNone;
  BuildUI(ATitle);
end;

procedure TExecuteCommandForm.BuildUI(ATitle: string);
var
  LMain, LButtons, LContent: TLayout;
  LBottom: TRectangle;
  LDesc, LCmdLbl, LParamLbl: TLabel;
  LHasParam: Boolean;
begin
  LHasParam := Trim(FParamPrompt) <> '';
  Caption := ATitle;
  Width := 760;
  if LHasParam then
    Height := 390
  else
    Height := 330;
  BorderStyle := TFmxFormBorderStyle.None;
  Position := TFormPosition.ScreenCenter;
  Fill.Color := C_BG;

  BuildChrome(ATitle);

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

  with NewButton(LButtons, 'Ejecutar', 0, 0, 120, True) do
    OnClick := BtnOkClick;
  with NewButton(LButtons, 'Cancelar', 138, 0, 120) do
    OnClick := BtnCancelClick;

  LContent := TLayout.Create(LMain);
  LContent.Parent := LMain;
  LContent.Align := TAlignLayout.Client;
  LContent.Margins.Left := 24;
  LContent.Margins.Top := 16;
  LContent.Margins.Right := 24;
  LContent.Margins.Bottom := 10;

  LDesc := TLabel.Create(LContent);
  LDesc.Parent := LContent;
  LDesc.SetBounds(0, 0, 712, 84);
  LDesc.AutoSize := False;
  LDesc.Text := FDescription;
  LDesc.TextSettings.WordWrap := True;
  LDesc.TextSettings.VertAlign := TTextAlign.Leading;
  LDesc.TextSettings.FontColor := C_TEXT;
  LDesc.StyledSettings := LDesc.StyledSettings -
    [TStyledSetting.FontColor, TStyledSetting.Family, TStyledSetting.Size];

  LCmdLbl := TLabel.Create(LContent);
  LCmdLbl.Parent := LContent;
  LCmdLbl.SetBounds(0, 90, 712, 20);
  LCmdLbl.Text := 'Comando (editable):';
  LCmdLbl.TextSettings.FontColor := C_TEXT_DIM;
  LCmdLbl.StyledSettings := LCmdLbl.StyledSettings -
    [TStyledSetting.FontColor, TStyledSetting.Family, TStyledSetting.Size];

  FCommandEdit := TEdit.Create(LContent);
  FCommandEdit.Parent := LContent;
  FCommandEdit.SetBounds(0, 112, 712, 36);
  FCommandEdit.Text := FInitialCommand;

  if LHasParam then
  begin
    LParamLbl := TLabel.Create(LContent);
    LParamLbl.Parent := LContent;
    LParamLbl.SetBounds(0, 158, 712, 20);
    LParamLbl.Text := FParamPrompt;
    LParamLbl.TextSettings.FontColor := C_TEXT_DIM;
    LParamLbl.StyledSettings := LParamLbl.StyledSettings -
      [TStyledSetting.FontColor, TStyledSetting.Family, TStyledSetting.Size];

    FParamEdit := TEdit.Create(LContent);
    FParamEdit.Parent := LContent;
    FParamEdit.SetBounds(0, 180, 712, 36);
    FParamEdit.Text := FParamValue;
    FParamEdit.OnChange := ParamChanged;
  end;

  ApplyAppFont(Self, AppFontFamily, AppFontSize);
end;

procedure TExecuteCommandForm.ParamChanged(Sender: TObject);
begin
  if Assigned(FBuild) and (FCommandEdit <> nil) and (FParamEdit <> nil) then
    FCommandEdit.Text := FBuild(Trim(FParamEdit.Text));
end;

procedure TExecuteCommandForm.BtnOkClick(Sender: TObject);
begin
  FFinalCommand := Trim(FCommandEdit.Text);
  if FFinalCommand = '' then
    Exit;
  ModalResult := mrOk;
end;

procedure TExecuteCommandForm.BtnCancelClick(Sender: TObject);
begin
  FFinalCommand := '';
  ModalResult := mrCancel;
end;

constructor TExecuteCommandForm.Create(AOwner: TComponent; const ATitle,
  ADescription, AInitialCommand, AParamPrompt, AParamValue: string;
  const ABuild: TCommandBuildEvent);
begin
  inherited CreateNew(AOwner);
  FDescription := ADescription;
  FInitialCommand := AInitialCommand;
  FParamPrompt := AParamPrompt;
  FParamValue := AParamValue;
  FBuild := ABuild;
  FFinalCommand := '';
  BuildUI(ATitle);
end;

function AskExecuteCommand(AOwner: TComponent; const ATitle, ADescription,
  AInitialCommand, AParamPrompt, AParamValue: string;
  const ABuild: TCommandBuildEvent; out AFinalCommand: string): Boolean;
var
  LForm: TExecuteCommandForm;
begin
  LForm := TExecuteCommandForm.Create(AOwner, ATitle, ADescription,
    AInitialCommand, AParamPrompt, AParamValue, ABuild);
  try
    Result := LForm.ShowModal = mrOk;
    if Result then
      AFinalCommand := LForm.FinalCommand
    else
      AFinalCommand := '';
  finally
    LForm.Free;
  end;
end;

function ChooseCommitAction(AOwner: TComponent;
  const ACommitText: string): TCommitAction;
var
  LForm: TCommitActionForm;
begin
  LForm := TCommitActionForm.Create(AOwner, 'Acción sobre el commit',
    ACommitText + sLineBreak + sLineBreak +
    '¿Qué desea hacer con este commit?');
  try
    if LForm.ShowModal = mrOk then
      Result := LForm.Action
    else
      Result := caNone;
  finally
    LForm.Free;
  end;
end;

function ConfirmAction(AOwner: TComponent; const ATitle,
  AMessage: string): Boolean;
var
  LForm: TConfirmForm;
begin
  LForm := TConfirmForm.Create(AOwner, ATitle, AMessage);
  try
    Result := LForm.ShowModal = mrOk;
  finally
    LForm.Free;
  end;
end;

function AskParameter(AOwner: TComponent; const ATitle, APrompt,
  ADefault: string; out AValue: string): Boolean;
var
  LForm: TParamForm;
begin
  LForm := TParamForm.Create(AOwner, ATitle, APrompt, ADefault);
  try
    Result := LForm.ShowModal = mrOk;
    AValue := LForm.Value;
  finally
    LForm.Free;
  end;
end;

end.
