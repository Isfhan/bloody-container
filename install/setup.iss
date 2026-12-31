; "Bloody Container Setup.exe": the installer for Windows, made with Inno Setup 6.7.
; Everything that can fail (WSL, Linux, the engine) happens in PrepareToInstall, before a file is installed, and
; looks first at what is there. So Setup can always be run again: to repair, to update, or after a restart.
; WSL is added the way Microsoft documents for offline use: its MSI, and the feature VirtualMachinePlatform.
; ISCC /DVersion=0.1.2 /DFiles=FOLDER install\setup.iss
#ifndef Version
  #error Say which version: /DVersion=0.1.2
#endif
#ifndef Files
  #error Say where the programs are: /DFiles=FOLDER
#endif
#define Name "Bloody Container"

[Setup]
AppId=BloodyContainer
AppName={#Name}
AppVersion={#Version}
AppVerName={#Name} {#Version}
AppPublisher=Bloody Container contributors
AppPublisherURL=https://isfhan.github.io/bloody-container/
AppSupportURL=https://github.com/Isfhan/bloody-container/issues
VersionInfoVersion={#Version}
DefaultDirName={localappdata}\Programs\{#Name}
DisableDirPage=yes
DisableProgramGroupPage=yes
DisableWelcomePage=no
; For this person only, so Windows asks for an administrator only if WSL has to be added.
PrivilegesRequired=lowest
; The engine inside is for Intel and AMD.
ArchitecturesAllowed=x64os
ArchitecturesInstallIn64BitMode=x64os
; WSL 2 needs Windows 10 version 2004.
MinVersion=10.0.19041
ChangesEnvironment=yes
CloseApplications=yes
RestartApplications=no
SetupLogging=yes
UninstallLogging=yes
WizardStyle=modern dynamic
WizardImageFile=setup-side.png
WizardImageFileDynamicDark=setup-side.png
WizardSmallImageFile=..\desktop\icon.png
WizardSmallImageFileDynamicDark=..\desktop\icon.png
SetupIconFile=..\desktop\bloody-container.ico
UninstallDisplayIcon={app}\{#Name}.exe
OutputBaseFilename=bloody-container-setup
Compression=lzma2/max
SolidCompression=yes

[Messages]
WelcomeLabel1=Welcome to {#Name}
WelcomeLabel2=Setup installs the app, the command bctl and the engine that runs your containers.%n%nThe engine needs a small Linux, which Setup gets from Ubuntu (30 MB). If your PC has no WSL yet, Setup adds that too, from Microsoft (370 MB), and Windows asks for your permission.%n%nDocker and your other Linux systems are left alone.
FinishedLabel={#Name} is ready. Open it from the Start menu, or type this in a new terminal:%n%nbctl run -d -p 8080:80 nginx

[Files]
Source: "{#Files}\{#Name}.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Files}\bctl.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Files}\LICENSE"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Files}\NOTICE"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Files}\bctl-linux"; Flags: dontcopy noencryption

[Icons]
Name: "{userprograms}\{#Name}"; Filename: "{app}\{#Name}.exe"

[Registry]
Root: HKCU; Subkey: "Environment"; ValueType: expandsz; ValueName: "Path"; ValueData: "{code:PathWithApp}"; Check: not OnPath

[Run]
Filename: "{app}\{#Name}.exe"; Description: "Open {#Name}"; Flags: nowait postinstall skipifsilent

[Code]
const
  LinuxUrl = 'https://cdimage.ubuntu.com/ubuntu-base/releases/24.04/release/ubuntu-base-24.04.5-base-amd64.tar.gz';
  LinuxSum = 'e77b6f10c2590cef872b33ee9f635a0e3fd1f57fb074c0e52b5c7f56147a0c86';
  WslUrl = 'https://github.com/microsoft/WSL/releases/download/3.0.5/wsl.3.0.5.0.x64.msi';
  WslSum = '2313efc5873e3f8552f42e77f950fabd913c0289078fa89d2100f3421a525eaa';
  Lxss = 'Software\Microsoft\Windows\CurrentVersion\Lxss';
  RunOnce = 'Software\Microsoft\Windows\CurrentVersion\RunOnce';
  RunOnceName = 'Bloody Container Setup';

var
  Downloads: TDownloadWizardPage;
  Working: TOutputMarqueeProgressWizardPage;

function SetEnv(Name, Value: String): Boolean; external 'SetEnvironmentVariableW@kernel32.dll stdcall';

procedure InitializeWizard;
begin
  Downloads := CreateDownloadPage('Getting what the engine needs', 'This is needed once.', nil);
  Working := CreateOutputMarqueeProgressPage('Setting up the engine', 'This can take a minute.');
end;

{ After a restart Setup goes on by itself. }
function Restarted: Boolean;
begin
  Result := ExpandConstant('{param:restarted|0}') = '1';
end;

function ShouldSkipPage(PageID: Integer): Boolean;
begin
  Result := Restarted and ((PageID = wpWelcome) or (PageID = wpReady));
end;

{ The name can be changed for tests, as for the app and the command. }
function Distro: String;
begin
  Result := GetEnv('BLOODY_DISTRO');
  if Result = '' then Result := 'bloody-ubuntu';
end;

function LinuxFolder: String;
begin
  Result := ExpandConstant('{localappdata}\Bloody Container\linux');
end;

{ Where WSL keeps the distribution of that name; '' if there is none. }
function FolderOf(Name: String): String;
var
  Keys: TArrayOfString;
  Found: String;
  I: Integer;
begin
  Result := '';
  if RegGetSubkeyNames(HKCU, Lxss, Keys) then
    for I := 0 to GetArrayLength(Keys) - 1 do
      if RegQueryStringValue(HKCU, Lxss + '\' + Keys[I], 'DistributionName', Found) and (CompareText(Found, Name) = 0) then
        if not RegQueryStringValue(HKCU, Lxss + '\' + Keys[I], 'BasePath', Result) then Result := '?';
  if Pos('\\?\', Result) = 1 then Delete(Result, 1, 4);
end;

{ Runs wsl.exe and gives back its exit code and what it said. It takes quotes round a path, but not round the name after -d or --unregister. }
function Wsl(Params: String; var Said: String): Integer;
var
  Output: TExecOutput;
  I: Integer;
begin
  Said := '';
  Log('wsl ' + Params);
  try
    if not ExecAndCaptureOutput(ExpandConstant('{sys}\wsl.exe'), Params, ExpandConstant('{tmp}'), SW_SHOWNORMAL, ewWaitUntilTerminated, Result, Output) then Result := -1;
  except
    Log(GetExceptionMessage);
    Result := -1;
  end;
  for I := 0 to GetArrayLength(Output.StdOut) - 1 do Said := Said + Output.StdOut[I] + #13#10;
  for I := 0 to GetArrayLength(Output.StdErr) - 1 do Said := Said + Output.StdErr[I] + #13#10;
  Said := Trim(Said);
  Log(Format('wsl ended with %d: %s', [Result, Said]));
end;

{ Fails on a PC without WSL, and on the first WSL of Windows 10, which is too old. }
function HasWsl: Boolean;
var
  Said: String;
begin
  Result := FileExists(ExpandConstant('{sys}\wsl.exe')) and (Wsl('--version', Said) = 0);
end;

{ Asks as WSL itself does. If Windows does not say, WSL finds out. }
function HasMachines: Boolean;
var
  Locator, Windows, Found: Variant;
begin
  Result := True;
  try
    Locator := CreateOleObject('WbemScripting.SWbemLocator');
    Windows := Locator.ConnectServer('.', 'root\cimv2');
    Found := Windows.ExecQuery('SELECT * FROM Win32_OptionalFeature WHERE Name = ''VirtualMachinePlatform'' AND InstallState = 1');
    Result := Found.Count > 0;
  except
    Log('Windows does not say which features are on: ' + GetExceptionMessage);
  end;
end;

{ Downloads into the temporary folder, only with the right SHA-256. Returns what went wrong, or ''. }
function Download(Url, Name, Sum: String): String;
begin
  Result := '';
  Downloads.Clear;
  Downloads.Add(Url, Name, Sum);
  Downloads.Show;
  try
    try
      Downloads.Download;
    except
      if Downloads.AbortedByUser then Result := 'The download was stopped.'
      else Result := 'A download did not work. Check your internet connection and try again.' + #13#10#13#10 + GetExceptionMessage;
    end;
  finally
    Downloads.Hide;
  end;
end;

{ Runs one of Windows' own programs as administrator, after Windows has asked the person. }
function AsAdmin(Filename, Params: String; var Reboot: Boolean): String;
var
  Code: Integer;
begin
  Result := '';
  if not ShellExec('runas', ExpandConstant('{sys}\') + Filename, Params, '', SW_HIDE, ewWaitUntilTerminated, Code) then begin
    Log(Format('%s was not allowed: %d', [Filename, Code]));
    Result := 'Setup needs your permission to turn on WSL. Try again, and answer Yes when Windows asks.';
    Exit;
  end;
  Log(Format('%s %s ended with %d', [Filename, Params, Code]));
  { 3010 and 1641 are Windows' own numbers for "done, after a restart". }
  if (Code = 3010) or (Code = 1641) then Reboot := True
  else if Code <> 0 then Result := Format('Windows could not turn on WSL (%s, %d). Install the latest Windows updates, restart your PC and try again.', [Filename, Code]);
end;

{ Turns on virtual machines and, if it is missing, installs Microsoft's WSL. }
function TurnOnWsl(WithMsi: Boolean; var Reboot: Boolean): String;
var
  Features, Msi: String;
  Hold: TFileStream;
begin
  Features := ' /featurename:VirtualMachinePlatform';
  { Before Windows 11, WSL needs its older feature as well. }
  if GetWindowsVersion < $0A0055F0 then Features := Features + ' /featurename:Microsoft-Windows-Subsystem-Linux';
  Result := AsAdmin('dism.exe', '/online /enable-feature' + Features + ' /all /norestart /quiet', Reboot);
  if (Result <> '') or not WithMsi then Exit;
  Msi := ExpandConstant('{tmp}\wsl.msi');
  { Held open, so that nothing can change the file between this check and its installation. }
  Hold := TFileStream.Create(Msi, fmOpenRead or fmShareDenyWrite);
  try
    if CompareText(GetSHA256OfFile(Msi), WslSum) <> 0 then Result := 'The download of WSL was changed, so it was not installed. Try again.'
    else Result := AsAdmin('msiexec.exe', '/i "' + Msi + '" /qn /norestart', Reboot);
  finally
    Hold.Free;
  end;
end;

function AskReboot(var NeedsRestart: Boolean): String;
begin
  RegWriteStringValue(HKCU, RunOnce, RunOnceName, '"' + ExpandConstant('{srcexe}') + '" /restarted=1');
  NeedsRestart := True;
  Result := 'WSL is almost ready. Windows has to restart once to finish it. Setup goes on by itself when you have signed in again.';
end;

function MakeLinux(var NeedsRestart: Boolean): String;
var
  Said, Params: String;
begin
  Result := Download(LinuxUrl, 'linux.tar.gz', LinuxSum);
  if Result <> '' then Exit;
  Working.SetText('Setting up Linux', '');
  Working.Show;
  try
    Working.Animate;
    ForceDirectories(LinuxFolder);
    { Without this, WSL opens a welcome window of its own on top of Setup. }
    RegWriteDWordValue(HKCU, Lxss, 'OOBEComplete', 1);
    Params := '--import "' + Distro + '" "' + LinuxFolder + '" "' + ExpandConstant('{tmp}\linux.tar.gz') + '" --version 2';
    if Wsl(Params, Said) <> 0 then begin
      { These names are the same in every language. }
      if (Pos('HCS', Said) > 0) or (Pos('VIRTUAL', Said) > 0) or (Pos('0x80370', Said) > 0) or (Pos('OPTIONAL_COMPONENT', Said) > 0) then
        Result := 'Windows cannot start a virtual machine. Turn on virtualization (Intel VT-x or AMD-V) in the BIOS or UEFI settings of your PC, then run Setup again.' + #13#10#13#10 + Said
      else
        Result := 'WSL could not set up Linux. It said:' + #13#10#13#10 + Said;
    end;
  finally
    Working.Hide;
  end;
end;

function PutEngine: String;
var
  Inside, Said: String;
  Tries: Integer;
begin
  Result := '';
  ExtractTemporaryFile('bctl-linux');
  Inside := '-d ' + Distro + ' --cd "' + ExpandConstant('{tmp}') + '" -u root --exec ';
  Working.SetText('Setting up the engine', 'Linux gets its network tools from Ubuntu');
  Working.Show;
  try
    Working.Animate;
    if Wsl(Inside + 'install -D -m 755 bctl-linux /usr/local/bin/bctl', Said) <> 0 then begin
      Result := 'The engine could not be copied into Linux. WSL said:' + #13#10#13#10 + Said;
      Exit;
    end;
    { iptables is for the network of containers, the certificates for downloads. }
    if (Wsl(Inside + 'which iptables', Said) <> 0) or (Wsl(Inside + 'test -s /etc/ssl/certs/ca-certificates.crt', Said) <> 0) then begin
      Tries := 0;
      while Wsl(Inside + 'sh -c "apt-get -q update && DEBIAN_FRONTEND=noninteractive apt-get install -q -y --no-install-recommends iptables ca-certificates"', Said) <> 0 do begin
        Tries := Tries + 1;
        if Tries = 3 then begin
          Result := 'Linux could not get its network tools. Check your internet connection and try again.';
          Exit;
        end;
        Sleep(3000);
      end;
    end;
    if Wsl(Inside + '/usr/local/bin/bctl version', Said) <> 0 then
      Result := 'The engine does not start. It said:' + #13#10#13#10 + Said;
  finally
    Working.Hide;
  end;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  NoWsl, Reboot: Boolean;
begin
  Result := '';
  Reboot := False;
  { wsl.exe writes UTF-16 unless told otherwise. }
  SetEnv('WSL_UTF8', '1');
  NoWsl := not HasWsl;
  if NoWsl or ((FolderOf(Distro) = '') and not HasMachines) then begin
    if NoWsl then Result := Download(WslUrl, 'wsl.msi', WslSum);
    if Result <> '' then Exit;
    Working.SetText('Turning on WSL', 'Windows asks for your permission');
    Working.Show;
    try
      Working.Animate;
      Result := TurnOnWsl(NoWsl, Reboot);
    finally
      Working.Hide;
    end;
    if Result <> '' then Exit;
    if not Reboot and not HasWsl then Reboot := not Restarted;
    if Reboot then begin
      Result := AskReboot(NeedsRestart);
      Exit;
    end;
  end;
  if FolderOf(Distro) = '' then Result := MakeLinux(NeedsRestart);
  if Result = '' then Result := PutEngine;
end;

function UserPath: String;
begin
  if not RegQueryStringValue(HKCU, 'Environment', 'Path', Result) then Result := '';
end;

function OnPath: Boolean;
begin
  Result := Pos(';' + Uppercase(ExpandConstant('{app}')) + ';', ';' + Uppercase(UserPath) + ';') > 0;
end;

function PathWithApp(Param: String): String;
begin
  Result := UserPath;
  if (Result <> '') and (Result[Length(Result)] <> ';') then Result := Result + ';';
  Result := Result + ExpandConstant('{app}');
end;

procedure LeavePath;
var
  Path, App: String;
  At: Integer;
begin
  App := ';' + ExpandConstant('{app}');
  Path := ';' + UserPath + ';';
  At := Pos(Uppercase(App) + ';', Uppercase(Path));
  if At = 0 then Exit;
  Delete(Path, At, Length(App));
  RegWriteExpandStringValue(HKCU, 'Environment', 'Path', Copy(Path, 2, Length(Path) - 2));
end;

{ The containers live in the Linux that Setup made. It goes only if the person says so, and never one that Setup did not make. }
procedure CurUninstallStepChanged(Step: TUninstallStep);
var
  Said: String;
  All: Boolean;
begin
  if Step <> usUninstall then Exit;
  SetEnv('WSL_UTF8', '1');
  LeavePath;
  RegDeleteValue(HKCU, RunOnce, RunOnceName);
  if CompareText(FolderOf(Distro), LinuxFolder) <> 0 then Exit;
  if UninstallSilent then All := ExpandConstant('{param:containers|keep}') = 'delete'
  else All := MsgBox('Do you also want to delete your containers, images and volumes?' + #13#10#13#10 + 'Yes: everything in them is gone for good.' + #13#10 + 'No: they stay, and are there again if you install Bloody Container later.', mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES;
  if All then
    if Wsl('--unregister ' + Distro, Said) = 0 then DelTree(LinuxFolder, True, True, True)
    else if not UninstallSilent then MsgBox('The containers could not be deleted. WSL said:' + #13#10#13#10 + Said, mbError, MB_OK);
end;
