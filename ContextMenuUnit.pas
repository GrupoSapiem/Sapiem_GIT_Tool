unit ContextMenuUnit;

interface

function ApplyContextMenu(const AEnable: Boolean): Boolean;

implementation

{$IFDEF MSWINDOWS}
uses
  System.SysUtils, System.Win.Registry, Winapi.Windows;

function RegDeleteTreeW(hKey: HKEY; lpSubKey: LPCWSTR): Longint; stdcall;
  external 'advapi32.dll' name 'RegDeleteTreeW';

const
  CVerbDir = 'Software\Classes\Directory\shell\SapiemGUITool';
  CVerbBg = 'Software\Classes\Directory\Background\shell\SapiemGUITool';

procedure WriteVerb(const AKey, AParam, AExe: string);
var
  Reg: TRegistry;
begin
  Reg := TRegistry.Create;
  try
    Reg.RootKey := HKEY_CURRENT_USER;
    if Reg.OpenKey(AKey, True) then
    begin
      Reg.WriteString('MUIVerb', 'Abrir con Sapiem GIT Tool');
      Reg.WriteString('Icon', '"' + AExe + '",0');
      if Reg.ValueExists('Position') then
        Reg.DeleteValue('Position');
      Reg.CloseKey;
    end;
    if Reg.OpenKey(AKey + '\command', True) then
    begin
      Reg.WriteString('', '"' + AExe + '" "' + AParam + '"');
      Reg.CloseKey;
    end;
  finally
    Reg.Free;
  end;
end;

function ApplyContextMenu(const AEnable: Boolean): Boolean;
var
  LExe: string;
begin
  LExe := ParamStr(0);
  try
    if AEnable then
    begin
      WriteVerb(CVerbDir, '%1', LExe);
      WriteVerb(CVerbBg, '%V', LExe);
    end
    else
    begin
      RegDeleteTreeW(HKEY_CURRENT_USER, PChar(CVerbDir));
      RegDeleteTreeW(HKEY_CURRENT_USER, PChar(CVerbBg));
    end;
    Result := True;
  except
    Result := False;
  end;
end;

{$ELSE}

uses
  System.SysUtils, System.IOUtils
{$IFDEF LINUX}
  , Posix.SysStat
{$ENDIF};

function ApplyContextMenu(const AEnable: Boolean): Boolean;
{$IFDEF LINUX}
var
  LHome, LExe, LKde, LNautilus, LScript: string;
begin
  LHome := TPath.GetHomePath;
  LExe := ParamStr(0);
  LKde := TPath.Combine(LHome, '.local/share/kservices5/ServiceMenus');
  LNautilus := TPath.Combine(LHome, '.local/share/nautilus/scripts');
  try
    if AEnable then
    begin
      TDirectory.CreateDirectory(LKde);
      TDirectory.CreateDirectory(LNautilus);
      TFile.WriteAllText(TPath.Combine(LKde, 'sapiem_guitool.desktop'),
        '[Desktop Entry]' + sLineBreak +
        'Type=Service' + sLineBreak +
        'ServiceTypes=KonqPopupMenu/Plugin' + sLineBreak +
        'MimeType=inode/directory;' + sLineBreak +
        'Actions=SapiemGUITool;' + sLineBreak +
        '[Desktop Action SapiemGUITool]' + sLineBreak +
        'Name=Abrir con Sapiem GIT Tool' + sLineBreak +
        'Exec="' + LExe + '" %f' + sLineBreak);
      LScript := TPath.Combine(LNautilus, 'Sapiem GIT Tool');
      TFile.WriteAllText(LScript,
        '#!/bin/sh' + sLineBreak +
        'exec "' + LExe + '" "$1"' + sLineBreak);
      chmod(PAnsiChar(UTF8Encode(LScript)), 493);
    end
    else
    begin
      TFile.Delete(TPath.Combine(LKde, 'sapiem_guitool.desktop'));
      TFile.Delete(TPath.Combine(LNautilus, 'Sapiem GIT Tool'));
    end;
    Result := True;
  except
    Result := False;
  end;
end;
{$ELSE}
begin
  Result := False;
end;
{$ENDIF}

{$ENDIF}

end.
