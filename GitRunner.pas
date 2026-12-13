unit GitRunner;

interface

uses
  System.SysUtils, System.Classes;

type
  TTextEvent = reference to procedure(const AText: string);
  TExitEvent = reference to procedure(AExitCode: Integer);

  TGitRunner = class
  public
    class procedure RunAsync(const AWorkDir: string; const AArgs: TArray<string>;
      const AOnText: TTextEvent; const AOnExit: TExitEvent);
  end;

implementation

uses
  System.IOUtils
{$IFDEF MSWINDOWS}
  , Winapi.Windows
{$ELSE}
  , Posix.Unistd, Posix.SysWait, Posix.SysTypes, Posix.Fcntl
{$ENDIF};

function MakeTempLog: string;
begin
  Result := TPath.Combine(TPath.GetTempPath,
    'sapiem_git_' + FormatDateTime('yyyymmdd_hhnnsszzz', Now) + '_' +
    IntToStr(GetCurrentThreadId) + '.log');
end;

function QuoteWinArg(const S: string): string;
var
  I, Bs: Integer;
begin
  if (S <> '') and (Pos(' ', S) = 0) and (Pos('"', S) = 0) and
    (Pos(#9, S) = 0) then
    Exit(S);
  Result := '"';
  Bs := 0;
  for I := 1 to Length(S) do
  begin
    if S[I] = '\' then
      Inc(Bs)
    else if S[I] = '"' then
    begin
      Result := Result + StringOfChar('\', Bs * 2 + 1) + '"';
      Bs := 0;
    end
    else
    begin
      Result := Result + StringOfChar('\', Bs) + S[I];
      Bs := 0;
    end;
  end;
  Result := Result + StringOfChar('\', Bs * 2) + '"';
end;

procedure RunProcess(const AWorkDir: string; const AArgs: TArray<string>;
  const AOnText: TTextEvent; const AOnExit: TExitEvent);
var
  LLog: string;
  LStream: TFileStream;
  LBuf, LPending: TBytes;
  LOffset, LExit, I: Integer;
  LProcOk: Boolean;
{$IFDEF MSWINDOWS}
  SA: TSecurityAttributes;
  hOut, hNull: THandle;
  SI: TStartupInfo;
  PI: TProcessInformation;
  CmdLine: string;
  ExitD: DWORD;
{$ELSE}
  LArr: array of AnsiString;
  LArgv: array of MarshaledAString;
  LOut: AnsiString;
  LFd, LStatus: Integer;
  LPid, LRes: pid_t;
{$ENDIF}

  procedure PostText(const AText: string);
  var
    LText: string;
  begin
    if (AText = '') or (not Assigned(AOnText)) then
      Exit;
    LText := AText;
    TThread.Queue(nil,
      procedure
      begin
        AOnText(LText);
      end);
  end;

  function ReadNew: Boolean;
  var
    N, OldLen, P, J: Integer;
    Chunk: TBytes;
    LText: string;
  begin
    Result := False;
    if LStream = nil then
      Exit;
    SetLength(LBuf, 65536);
    LStream.Position := LOffset;
    N := LStream.Read(LBuf, Length(LBuf));
    if N <= 0 then
      Exit;
    Inc(LOffset, N);
    OldLen := Length(LPending);
    SetLength(LPending, OldLen + N);
    Move(LBuf[0], LPending[OldLen], N);

    P := -1;
    for J := Length(LPending) - 1 downto 0 do
      if LPending[J] = 10 then
      begin
        P := J;
        Break;
      end;
    if P >= 0 then
    begin
      LText := TEncoding.UTF8.GetString(LPending, 0, P + 1);
      SetLength(Chunk, Length(LPending) - (P + 1));
      if Length(Chunk) > 0 then
        Move(LPending[P + 1], Chunk[0], Length(Chunk));
      LPending := Chunk;
      PostText(LText);
    end;
    Result := True;
  end;

  procedure TryOpenStream;
  begin
    if LStream <> nil then
      Exit;
    try
      LStream := TFileStream.Create(LLog, fmOpenRead or fmShareDenyNone);
    except
      LStream := nil;
    end;
  end;

  procedure DrainAndFinish;
  var
    K, N: Integer;
    LText: string;
  begin
    for K := 1 to 8 do
    begin
      Sleep(25);
      TryOpenStream;
      ReadNew;
    end;
    TryOpenStream;
    if LStream <> nil then
    begin
      LStream.Position := LOffset;
      SetLength(LBuf, 65536);
      N := LStream.Read(LBuf, Length(LBuf));
      if N > 0 then
      begin
        LOffset := LOffset + N;
        LText := TEncoding.UTF8.GetString(LBuf, 0, N);
        PostText(LText);
      end;
    end;
    if Length(LPending) > 0 then
    begin
      LText := TEncoding.UTF8.GetString(LPending, 0, Length(LPending));
      LPending := nil;
      PostText(LText);
    end;
  end;

begin
  LLog := MakeTempLog;
  LOffset := 0;
  LExit := -1;
  LStream := nil;

{$IFDEF MSWINDOWS}
  FillChar(SA, SizeOf(SA), 0);
  SA.nLength := SizeOf(SA);
  SA.bInheritHandle := True;
  hOut := CreateFile(PChar(LLog), GENERIC_WRITE,
    FILE_SHARE_READ or FILE_SHARE_WRITE, @SA, CREATE_ALWAYS,
    FILE_ATTRIBUTE_NORMAL, 0);
  if hOut = INVALID_HANDLE_VALUE then
  begin
    PostText('No se pudo crear el archivo temporal de salida.' + sLineBreak);
    if Assigned(AOnExit) then
      TThread.Queue(nil, procedure begin AOnExit(-1) end);
    Exit;
  end;
  hNull := CreateFile('NUL', GENERIC_READ,
    FILE_SHARE_READ or FILE_SHARE_WRITE, @SA, OPEN_EXISTING, 0, 0);
  FillChar(SI, SizeOf(SI), 0);
  SI.cb := SizeOf(SI);
  SI.dwFlags := STARTF_USESTDHANDLES or STARTF_USESHOWWINDOW;
  SI.wShowWindow := SW_HIDE;
  SI.hStdOutput := hOut;
  SI.hStdError := hOut;
  if hNull = INVALID_HANDLE_VALUE then
    SI.hStdInput := GetStdHandle(STD_INPUT_HANDLE)
  else
    SI.hStdInput := hNull;
  CmdLine := 'git';
  for I := 0 to High(AArgs) do
    CmdLine := CmdLine + ' ' + QuoteWinArg(AArgs[I]);
  FillChar(PI, SizeOf(PI), 0);
  LProcOk := CreateProcess(nil, PChar(CmdLine), nil, nil, True,
    CREATE_NO_WINDOW, nil, PChar(AWorkDir), SI, PI);
  CloseHandle(hOut);
  if hNull <> INVALID_HANDLE_VALUE then
    CloseHandle(hNull);
  if not LProcOk then
  begin
    PostText('No se pudo iniciar "git". Verifique que esté instalado y en el PATH.' +
      sLineBreak);
    if Assigned(AOnExit) then
      TThread.Queue(nil, procedure begin AOnExit(-1) end);
    Exit;
  end;
  TryOpenStream;
  while True do
  begin
    TryOpenStream;
    ReadNew;
    if WaitForSingleObject(PI.hProcess, 0) = WAIT_OBJECT_0 then
      Break;
    Sleep(30);
  end;
  DrainAndFinish;
  if GetExitCodeProcess(PI.hProcess, ExitD) then
    LExit := Integer(ExitD);
  CloseHandle(PI.hProcess);
  CloseHandle(PI.hThread);
{$ELSE}
  LOut := AnsiString(UTF8Encode(LLog));
  SetLength(LArr, Length(AArgs) + 1);
  LArr[0] := 'git';
  for I := 0 to High(AArgs) do
    LArr[I + 1] := AnsiString(UTF8Encode(AArgs[I]));
  SetLength(LArgv, Length(LArr) + 1);
  for I := 0 to High(LArr) do
    LArgv[I] := PAnsiChar(LArr[I]);
  LArgv[Length(LArgv) - 1] := nil;

  LPid := fork;
  if LPid = 0 then
  begin
    LFd := open(PAnsiChar(LOut), O_WRONLY or O_CREAT or O_TRUNC, 438);
    if LFd >= 0 then
    begin
      dup2(LFd, STDOUT_FILENO);
      dup2(LFd, STDERR_FILENO);
    end;
    execvp(PAnsiChar(LArr[0]), PMarshaledAString(@LArgv[0]));
    _exit(127);
  end;
  if LPid < 0 then
  begin
    PostText('No se pudo iniciar el proceso "git".' + sLineBreak);
    if Assigned(AOnExit) then
      TThread.Queue(nil, procedure begin AOnExit(-1) end);
    Exit;
  end;
  TryOpenStream;
  LStatus := 0;
  while True do
  begin
    TryOpenStream;
    ReadNew;
    LRes := waitpid(LPid, @LStatus, WNOHANG);
    if LRes = LPid then
      Break;
    Sleep(30);
  end;
  DrainAndFinish;
  if WIFEXITED(LStatus) then
    LExit := WEXITSTATUS(LStatus)
  else
    LExit := -1;
{$ENDIF}

  FreeAndNil(LStream);
  try
    TFile.Delete(LLog);
  except
  end;
  if Assigned(AOnExit) then
  begin
    I := LExit;
    TThread.Queue(nil,
      procedure
      begin
        AOnExit(I);
      end);
  end;
end;

class procedure TGitRunner.RunAsync(const AWorkDir: string;
  const AArgs: TArray<string>; const AOnText: TTextEvent;
  const AOnExit: TExitEvent);
var
  LArgs: TArray<string>;
  LWorkDir: string;
  LText: TTextEvent;
  LExit: TExitEvent;
begin
  LArgs := AArgs;
  LWorkDir := AWorkDir;
  LText := AOnText;
  LExit := AOnExit;
  TThread.CreateAnonymousThread(
    procedure
    begin
      RunProcess(LWorkDir, LArgs, LText, LExit);
    end).Start;
end;

end.
