unit ThemeUnit;

interface

uses
  System.SysUtils, System.Classes, System.UITypes,
  FMX.Types, FMX.Controls, FMX.Layouts, FMX.Objects, FMX.StdCtrls,
  FMX.Forms, FMX.Graphics;

const
  C_BG = $FF12151A;
  C_TITLEBAR = $FF0D1117;
  C_PANEL = $FF171C24;
  C_PANEL_BORDER = $FF26303F;
  C_BUTTON = $FF1B2230;
  C_BUTTON_HOVER = $FF232E42;
  C_BUTTON_PRESSED = $FF0F1622;
  C_ACCENT = $FF2D8CFF;
  C_ACCENT_LIGHT = $FF6DB3FF;
  C_ACCENT_DARK = $FF1C4F91;
  C_SELECTION_BG = $FF12152A; //$262D8CFF;  // Sapiem Change
  C_TEXT = $FFE6EDF5;
  C_TEXT_DIM = $FFA7B4C4;
  C_TERM_CMD = $FF7CC4FF;
  C_TERM_OK = $FF5FD37A;
  C_TERM_WARN = $FFFFC857;
  C_TERM_ERR = $FFFF6B6B;
  C_TERM_DEFAULT = $FFD7DEE6;
  C_TERM_INFO = $FF9BE7FF;
  C_COMMAND_USED = $FFD6A23A;

type
  TFlatButton = class(TLayout)
  private
    FBg: TRectangle;
    FLabel: TLabel;
    FText: string;
    FAccent: TAlphaColor;
    FHover: Boolean;
    FPressed: Boolean;
    FFocused: Boolean;
    FChromeless: Boolean;
    FDanger: Boolean;
    FFontSize: Single;
    procedure SetText(const Value: string);
    procedure SetAccentColor(const Value: TAlphaColor);
    procedure SetChromeless(const Value: Boolean);
    procedure SetDanger(const Value: Boolean);
    procedure SetFontSize(const Value: Single);
    procedure UpdateVisual;
    procedure BtnMouseEnter(Sender: TObject);
    procedure BtnMouseLeave(Sender: TObject);
    procedure BtnMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Single);
    procedure BtnMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Single);
    procedure BtnEnter(Sender: TObject);
    procedure BtnExit(Sender: TObject);
    procedure BtnKeyDown(Sender: TObject; var Key: Word; var KeyChar: Char;
      Shift: TShiftState);
  protected
    procedure SetEnabled(const Value: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    property Text: string read FText write SetText;
    property AccentColor: TAlphaColor read FAccent write SetAccentColor;
    property Chromeless: Boolean read FChromeless write SetChromeless;
    property Danger: Boolean read FDanger write SetDanger;
    property FontSize: Single read FFontSize write SetFontSize;
  end;

var
  AppFontFamily: string = '';
  AppFontSize: Single = 12;

function MonoFontFamily: string;
procedure SetAppFont(const AFamily: string; ASize: Single);
procedure StartFormDrag(AForm: TForm);
procedure ApplyAppFont(AControl: TControl; const AFamily: string;
  AFontSize: Single); overload;
procedure ApplyAppFont(AForm: TForm; const AFamily: string;
  AFontSize: Single); overload;

implementation

{$IFDEF MSWINDOWS}
uses
  FMX.Platform.Win, Winapi.Windows, Winapi.Messages;
{$ENDIF}

function MonoFontFamily: string;
begin
{$IFDEF MSWINDOWS}
  Result := 'Consolas';
{$ELSE}
  Result := 'DejaVu Sans Mono';
{$ENDIF}
end;

procedure SetAppFont(const AFamily: string; ASize: Single);
begin
  AppFontFamily := AFamily;
  if ASize < 6 then
    ASize := 6;
  AppFontSize := ASize;
end;

procedure StartFormDrag(AForm: TForm);
begin
  if AForm = nil then
    Exit;
{$IFDEF MSWINDOWS}
  if AForm.Handle <> nil then
  begin
    ReleaseCapture;
    SendMessage(WindowHandleToPlatform(AForm.Handle).Wnd, WM_NCLBUTTONDOWN,
      WPARAM(HTCAPTION), 0);
  end;
{$ELSE}
  AForm.StartWindowDrag;
{$ENDIF}
end;

procedure ApplyAppFont(AControl: TControl; const AFamily: string;
  AFontSize: Single);
var
  I: Integer;
  LTextSettingsIntf: ITextSettings;
  LTextSettings: TTextSettings;
begin
  if AControl = nil then
    Exit;
  if Supports(AControl, ITextSettings, LTextSettingsIntf) then
  begin
    LTextSettings := LTextSettingsIntf.TextSettings;
    if LTextSettings <> nil then
    begin
      LTextSettingsIntf.StyledSettings := LTextSettingsIntf.StyledSettings -
        [TStyledSetting.Family, TStyledSetting.Size];
      if Trim(AFamily) <> '' then
        LTextSettings.Font.Family := AFamily;
      LTextSettings.Font.Size := AFontSize;
    end;
  end;
  for I := 0 to AControl.ControlsCount - 1 do
    if AControl.Controls[I] is TControl then
      ApplyAppFont(TControl(AControl.Controls[I]), AFamily, AFontSize);
end;

procedure ApplyAppFont(AForm: TForm; const AFamily: string;
  AFontSize: Single);
var
  I: Integer;
begin
  if AForm = nil then
    Exit;
  for I := 0 to AForm.ChildrenCount - 1 do
    if AForm.Children[I] is TControl then
      ApplyAppFont(TControl(AForm.Children[I]), AFamily, AFontSize);
end;

{ TFlatButton }

constructor TFlatButton.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  HitTest := True;
  CanFocus := True;
  TabStop := True;
  Cursor := crHandPoint;
  Height := 34;
  FAccent := C_ACCENT_DARK;
  FText := '';
  FFontSize := 0;

  FBg := TRectangle.Create(Self);
  FBg.Parent := Self;
  FBg.Align := TAlignLayout.Client;
  FBg.HitTest := False;
  FBg.XRadius := 6;
  FBg.YRadius := 6;
  FBg.Stroke.Kind := TBrushKind.Solid;

  FLabel := TLabel.Create(Self);
  FLabel.Parent := Self;
  FLabel.Align := TAlignLayout.Client;
  FLabel.HitTest := False;
  FLabel.TextSettings.WordWrap := False;
  FLabel.TextSettings.Trimming := TTextTrimming.Character;
  FLabel.TextSettings.HorzAlign := TTextAlign.Center;
  FLabel.TextSettings.VertAlign := TTextAlign.Center;
  FLabel.StyledSettings := FLabel.StyledSettings -
    [TStyledSetting.Family, TStyledSetting.Size, TStyledSetting.FontColor];

  OnMouseEnter := BtnMouseEnter;
  OnMouseLeave := BtnMouseLeave;
  OnMouseDown := BtnMouseDown;
  OnMouseUp := BtnMouseUp;
  OnEnter := BtnEnter;
  OnExit := BtnExit;
  OnKeyDown := BtnKeyDown;

  UpdateVisual;
end;

procedure TFlatButton.SetText(const Value: string);
begin
  FText := Value;
  FLabel.Text := Value;
end;

procedure TFlatButton.SetAccentColor(const Value: TAlphaColor);
begin
  FAccent := Value;
  UpdateVisual;
end;

procedure TFlatButton.SetChromeless(const Value: Boolean);
begin
  FChromeless := Value;
  UpdateVisual;
end;

procedure TFlatButton.SetDanger(const Value: Boolean);
begin
  FDanger := Value;
  UpdateVisual;
end;

procedure TFlatButton.SetFontSize(const Value: Single);
begin
  FFontSize := Value;
  if FLabel <> nil then
    FLabel.TextSettings.Font.Size := Value;
end;

procedure TFlatButton.SetEnabled(const Value: Boolean);
begin
  inherited SetEnabled(Value);
  UpdateVisual;
end;

procedure TFlatButton.UpdateVisual;
begin
  if not Enabled then
  begin
    FBg.Stroke.Kind := TBrushKind.Solid;
    FBg.Fill.Color := $FF141922;
    FBg.Stroke.Color := $FF2A3240;
    FBg.Stroke.Thickness := 1;
    FLabel.TextSettings.FontColor := $FF5F6D7E;
    Exit;
  end;

  if FChromeless then
  begin
    FBg.Stroke.Kind := TBrushKind.None;
    FLabel.TextSettings.FontColor := C_TEXT_DIM;
    if FPressed then
      FBg.Fill.Color := $33FFFFFF
    else if FHover then
    begin
      if FDanger then
        FBg.Fill.Color := $33E5484D
      else
        FBg.Fill.Color := $22FFFFFF;
      FLabel.TextSettings.FontColor := C_TEXT;
    end
    else
      FBg.Fill.Color := $00000000;
    Exit;
  end;

  FBg.Stroke.Kind := TBrushKind.Solid;
  if FPressed then
  begin
    FBg.Fill.Color := C_BUTTON_PRESSED;
    FBg.Stroke.Color := C_ACCENT_LIGHT;
    FBg.Stroke.Thickness := 2;
    FLabel.TextSettings.FontColor := C_ACCENT_LIGHT;
  end
  else if FFocused then
  begin
    FBg.Fill.Color := C_BUTTON_HOVER;
    FBg.Stroke.Color := C_ACCENT_LIGHT;
    FBg.Stroke.Thickness := 2;
    FLabel.TextSettings.FontColor := C_TEXT;
  end
  else if FHover then
  begin
    FBg.Fill.Color := C_BUTTON_HOVER;
    FBg.Stroke.Color := FAccent;
    FBg.Stroke.Thickness := 1.5;
    FLabel.TextSettings.FontColor := C_TEXT;
  end
  else
  begin
    FBg.Fill.Color := C_BUTTON;
    FBg.Stroke.Color := FAccent;
    FBg.Stroke.Thickness := 1;
    FLabel.TextSettings.FontColor := C_TEXT;
  end;
end;

procedure TFlatButton.BtnMouseEnter(Sender: TObject);
begin
  FHover := True;
  UpdateVisual;
end;

procedure TFlatButton.BtnMouseLeave(Sender: TObject);
begin
  FHover := False;
  FPressed := False;
  UpdateVisual;
end;

procedure TFlatButton.BtnMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Single);
begin
  if Button <> TMouseButton.mbLeft then
    Exit;
  FPressed := True;
  if CanFocus then
    SetFocus;
  UpdateVisual;
end;

procedure TFlatButton.BtnMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Single);
begin
  if Button <> TMouseButton.mbLeft then
    Exit;
  FPressed := False;
  UpdateVisual;
end;

procedure TFlatButton.BtnEnter(Sender: TObject);
begin
  FFocused := True;
  UpdateVisual;
end;

procedure TFlatButton.BtnExit(Sender: TObject);
begin
  FFocused := False;
  UpdateVisual;
end;

procedure TFlatButton.BtnKeyDown(Sender: TObject; var Key: Word;
  var KeyChar: Char; Shift: TShiftState);
begin
  if (Key = vkReturn) or (Key = vkSpace) then
  begin
    Key := 0;
    KeyChar := #0;
    if Assigned(OnClick) then
      OnClick(Self);
  end;
end;

end.
