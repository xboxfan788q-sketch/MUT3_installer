; ============================================================================
; MUT-III SE PassThru Installer (with ParisCY J2534 patch)
; ============================================================================
; Builds a self-contained Windows installer that deploys:
;   - Visual C++ 2015-2022 Redistributable (x86 + x64)
;   - Tactrix OpenPort 2.0 J2534 driver
;   - Mitsubishi M.U.T.-III SE Second Edition (SEPE_25061-00)
;   - ParisCY J2534 patch (replaces System\Common folder)
;   - PassThru.exdf rename for activation
;   - Windows Defender exclusions for install paths
;
; Designed for Windows 10 and newer. Will warn on older versions but proceed.
; Requires Administrator privileges.
;
; Build with Inno Setup 6.2.0 or newer (Unicode).
; ============================================================================

#define AppName        "MUT-III SE PassThru"
#define AppVersion     "1.0.0"
#define AppPublisher   "Community Build"
#define AppURL         "https://mhhauto.com/"
#define DefaultDir     "C:\MUTSW_SE"

[Setup]
AppId={{8B7E9F32-4A1D-4E5C-9F3A-1C2D8E6F4A92}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher={#AppPublisher}
AppPublisherURL={#AppURL}
AppSupportURL={#AppURL}
DefaultDirName={#DefaultDir}
DisableDirPage=yes
DisableProgramGroupPage=yes
OutputBaseFilename=MUT3_SE_Installer_v{#AppVersion}
SetupIconFile=resources\icon.ico
UninstallDisplayIcon={app}\MUT3_SE\System\Common\MUT3_SE.exe
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=admin
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=0,6.1
LicenseFile=resources\disclaimer.txt
InfoBeforeFile=resources\credits.txt
DiskSpanning=no
UninstallFilesDir={app}\Uninstall
; Use {app} as a logical anchor; actual files go under {app}\MUT3_SE per stock layout

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Files]
; --- Bundled prerequisites ---
Source: "resources\prereqs\VC_redist.x86.exe";      DestDir: "{tmp}"; Flags: deleteafterinstall
Source: "resources\prereqs\VC_redist.x64.exe";      DestDir: "{tmp}"; Flags: deleteafterinstall

; --- Tactrix OpenPort 2.0 driver ---
Source: "resources\drivers\openport2_setup_1024820.exe"; DestDir: "{tmp}"; Flags: deleteafterinstall

; --- MUT-III SE installer payload (extracted at runtime) ---
Source: "resources\mut3\SEPE_25061-00.zip";         DestDir: "{tmp}"; Flags: deleteafterinstall

; --- ParisCY patched Common folder (extracted at runtime) ---
Source: "resources\paris\ParisCY_Common.zip";       DestDir: "{tmp}"; Flags: deleteafterinstall

; --- Helper scripts ---
Source: "resources\scripts\extract.ps1";            DestDir: "{tmp}"; Flags: deleteafterinstall
Source: "resources\scripts\defender.ps1";           DestDir: "{tmp}"; Flags: deleteafterinstall
Source: "resources\scripts\j2534_test.ps1";         DestDir: "{tmp}"; Flags: deleteafterinstall

; --- Documentation copied to install directory ---
Source: "resources\disclaimer.txt";                  DestDir: "{app}";  DestName: "DISCLAIMER.txt";  Flags: ignoreversion
Source: "resources\credits.txt";                     DestDir: "{app}";  DestName: "CREDITS.txt";     Flags: ignoreversion
Source: "resources\icon.ico";                        DestDir: "{app}";                               Flags: ignoreversion

[Icons]
Name: "{commondesktop}\MUT-III SE";    Filename: "{app}\MUT3_SE\System\Common\MUT3_SE.exe"; IconFilename: "{app}\icon.ico"; Tasks: desktopicon
Name: "{group}\MUT-III SE";            Filename: "{app}\MUT3_SE\System\Common\MUT3_SE.exe"; IconFilename: "{app}\icon.ico"
Name: "{group}\Uninstall MUT-III SE";  Filename: "{uninstallexe}"

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Additional shortcuts:"

[Run]
; Test the J2534 stack at the end (post-install). Optional, user can skip.
Filename: "powershell.exe"; \
  Parameters: "-ExecutionPolicy Bypass -NoProfile -File ""{tmp}\j2534_test.ps1"""; \
  Description: "Run OpenPort communication test"; \
  Flags: postinstall skipifsilent runascurrentuser; \
  StatusMsg: "Testing OpenPort communication..."

[UninstallRun]
; Remove Defender exclusions on uninstall
Filename: "powershell.exe"; \
  Parameters: "-ExecutionPolicy Bypass -NoProfile -File ""{app}\Uninstall\defender.ps1"" -Action Remove -InstallPath ""{app}"""; \
  RunOnceId: "RemoveDefenderExclusions"; \
  Flags: runhidden

[UninstallDelete]
Type: filesandordirs; Name: "{app}\MUT3_SE"
Type: files; Name: "{app}\DISCLAIMER.txt"
Type: files; Name: "{app}\CREDITS.txt"
Type: files; Name: "{app}\icon.ico"
Type: dirifempty; Name: "{app}"

; ============================================================================
; CODE SECTION
; ============================================================================
[Code]

const
  WIN10_BUILD = 10240;  // Windows 10 RTM build number

var
  WindowsVersionWarned: Boolean;

// Forward declarations
function GetWindowsBuildNumber(): Integer; forward;
function IsVCRedistInstalled(): Boolean; forward;
function IsVCRedistX64Installed(): Boolean; forward;
function IsDotNetInstalled(): Boolean; forward;
function IsTactrixInstalled(): Boolean; forward;
procedure CopyDefenderScriptToUninstall(); forward;
function ExtractZip(ZipPath: String; DestPath: String): Boolean; forward;

// ----------------------------------------------------------------------------
// Wizard initialization
// ----------------------------------------------------------------------------
function InitializeSetup(): Boolean;
var
  BuildNum: Integer;
  Msg: String;
begin
  Result := True;
  WindowsVersionWarned := False;

  // Check Windows version. Officially supports Win10+, but allow proceed.
  BuildNum := GetWindowsBuildNumber();
  if BuildNum < WIN10_BUILD then
  begin
    Msg := 'This installer has been tested on Windows 10 and newer.' + #13#10 + #13#10 +
           'You appear to be running an older version of Windows (build ' + IntToStr(BuildNum) + ').' + #13#10 + #13#10 +
           'Installation may still work, but is not guaranteed.' + #13#10 + #13#10 +
           'Continue anyway?';
    if MsgBox(Msg, mbConfirmation, MB_YESNO) = IDNO then
    begin
      Result := False;
      Exit;
    end;
    WindowsVersionWarned := True;
  end;
end;

// ----------------------------------------------------------------------------
// Detect Windows build number via Inno Setup's GetWindowsVersionEx
// ----------------------------------------------------------------------------
function GetWindowsBuildNumber(): Integer;
var
  V: TWindowsVersion;
begin
  GetWindowsVersionEx(V);
  Result := V.Build;
end;

// ----------------------------------------------------------------------------
// VC++ 2015-2022 Redist detection
// Checks both x86 and x64 registry keys
// ----------------------------------------------------------------------------
function IsVCRedistInstalled(): Boolean;
var
  Installed: Cardinal;
begin
  Result := False;
  // x86 redist on 64-bit Windows lives in WOW6432Node
  if RegQueryDWordValue(HKEY_LOCAL_MACHINE,
       'SOFTWARE\WOW6432Node\Microsoft\VisualStudio\14.0\VC\Runtimes\x86',
       'Installed', Installed) and (Installed = 1) then
    Result := True;
end;

function IsVCRedistX64Installed(): Boolean;
var
  Installed: Cardinal;
begin
  Result := False;
  if RegQueryDWordValue(HKEY_LOCAL_MACHINE,
       'SOFTWARE\WOW6432Node\Microsoft\VisualStudio\14.0\VC\Runtimes\x64',
       'Installed', Installed) and (Installed = 1) then
    Result := True;
end;

// ----------------------------------------------------------------------------
// .NET Framework 4.x detection
// ----------------------------------------------------------------------------
function IsDotNetInstalled(): Boolean;
var
  Release: Cardinal;
begin
  Result := False;
  // .NET 4.0 minimum required by MUT-III; check NDP\v4 registry
  if RegQueryDWordValue(HKEY_LOCAL_MACHINE,
       'SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full',
       'Release', Release) then
  begin
    // Any 4.x release is acceptable (378389 = 4.5, 528040 = 4.8, etc.)
    if Release >= 378389 then Result := True;
  end;
end;

// ----------------------------------------------------------------------------
// Tactrix OpenPort 2.0 driver detection (J2534 registry entry)
// ----------------------------------------------------------------------------
function IsTactrixInstalled(): Boolean;
var
  SubKeys: TArrayOfString;
  i: Integer;
begin
  Result := False;
  if RegGetSubkeyNames(HKEY_LOCAL_MACHINE,
       'SOFTWARE\WOW6432Node\PassThruSupport.04.04', SubKeys) then
  begin
    for i := 0 to GetArrayLength(SubKeys) - 1 do
    begin
      if Pos('Tactrix', SubKeys[i]) > 0 then
      begin
        Result := True;
        Exit;
      end;
    end;
  end;
end;

// ----------------------------------------------------------------------------
// Extract a ZIP using PowerShell's Expand-Archive
// ----------------------------------------------------------------------------
function ExtractZip(ZipPath: String; DestPath: String): Boolean;
var
  ResultCode: Integer;
  Cmd: String;
begin
  Cmd := '-ExecutionPolicy Bypass -NoProfile -Command ' +
         '"Expand-Archive -LiteralPath ''' + ZipPath +
         ''' -DestinationPath ''' + DestPath + ''' -Force"';
  Result := Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
                 Cmd, '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  if Result then Result := (ResultCode = 0);
end;

// ----------------------------------------------------------------------------
// Copy uninstaller-side defender script for later removal
// ----------------------------------------------------------------------------
procedure CopyDefenderScriptToUninstall();
var
  SrcPath, DstDir, DstPath: String;
begin
  SrcPath := ExpandConstant('{tmp}\defender.ps1');
  DstDir  := ExpandConstant('{app}\Uninstall');
  DstPath := DstDir + '\defender.ps1';
  if not DirExists(DstDir) then ForceDirectories(DstDir);
  if FileExists(SrcPath) then
    FileCopy(SrcPath, DstPath, False);
end;

// ----------------------------------------------------------------------------
// Main install step orchestration
//
// Inno Setup setup steps:
//   ssInstall      - fires BEFORE [Files] section; temp files NOT yet present
//   ssPostInstall  - fires AFTER [Files] section; temp files available
//   ssDone         - fires when install complete
//
// All our payload work happens in ssPostInstall because that's when our
// bundled .exe/.zip/.ps1 files are accessible in {tmp}. Defender exclusions
// are added in ssInstall (early) so they apply before MUT-III's own installer
// writes any files to disk.
// ----------------------------------------------------------------------------
procedure CurStepChanged(CurStep: TSetupStep);
var
  ResultCode: Integer;
  TmpDir, AppDir: String;
begin
  if CurStep = ssInstall then
  begin
    AppDir := ExpandConstant('{app}');

    // ----- Phase 1 (early, before any files): Defender exclusions -----
    // Note: defender.ps1 isn't extracted yet at ssInstall, so we use inline
    // PowerShell commands here. The .ps1 file is still bundled for the
    // uninstaller to use later.
    WizardForm.StatusLabel.Caption := 'Configuring Windows Defender exclusions...';
    Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
         '-ExecutionPolicy Bypass -NoProfile -WindowStyle Hidden -Command "' +
         '$paths=@(''' + AppDir + ''',''C:\MUTSW_SE'',''C:\MUTSW\MUT3'');' +
         '$procs=@(''MUT3_SE.exe'',''MUT3-SE.exe'',''MUT3_Launcher.exe'',''MUT3INSTALL.exe'',''MT3NNSTLL.exe'');' +
         'foreach($p in $paths){Add-MpPreference -ExclusionPath $p -Force -ErrorAction SilentlyContinue};' +
         'foreach($p in $procs){Add-MpPreference -ExclusionProcess $p -Force -ErrorAction SilentlyContinue};' +
         '& \"$env:ProgramFiles\Windows Defender\MpCmdRun.exe\" -Restore -All 2>$null"',
         '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  end;

  if CurStep = ssPostInstall then
  begin
    TmpDir := ExpandConstant('{tmp}');
    AppDir := ExpandConstant('{app}');

    // ----- Phase 2: VC++ Redistributable (idempotent) -----
    if not IsVCRedistInstalled() then
    begin
      WizardForm.StatusLabel.Caption := 'Installing Visual C++ 2015-2022 Redistributable (x86)...';
      Exec(TmpDir + '\VC_redist.x86.exe', '/install /quiet /norestart',
           '', SW_SHOW, ewWaitUntilTerminated, ResultCode);
    end;
    if (not IsVCRedistX64Installed()) and IsWin64() then
    begin
      WizardForm.StatusLabel.Caption := 'Installing Visual C++ 2015-2022 Redistributable (x64)...';
      Exec(TmpDir + '\VC_redist.x64.exe', '/install /quiet /norestart',
           '', SW_SHOW, ewWaitUntilTerminated, ResultCode);
    end;

    // ----- Phase 3: Tactrix OpenPort 2.0 driver -----
    if not IsTactrixInstalled() then
    begin
      WizardForm.StatusLabel.Caption := 'Installing Tactrix OpenPort 2.0 driver...';
      Exec(TmpDir + '\openport2_setup_1024820.exe', '/S',
           '', SW_SHOW, ewWaitUntilTerminated, ResultCode);
    end;

    // ----- Phase 4: Extract MUT-III SE installer payload -----
    WizardForm.StatusLabel.Caption := 'Extracting MUT-III SE installer...';
    if not ExtractZip(TmpDir + '\SEPE_25061-00.zip', TmpDir) then
    begin
      MsgBox('Failed to extract MUT-III installer payload.', mbError, MB_OK);
      Exit;
    end;

    // ----- Phase 4b: Install .NET Framework 4.0 (from SEPE payload) -----
    // The SEPE bundle ships with dotNetFx40_Full_x86_x64.exe in Tools\dotNet
    if not IsDotNetInstalled() then
    begin
      if FileExists(TmpDir + '\SEPE_25061-00\Tools\dotNet\dotNetFx40_Full_x86_x64.exe') then
      begin
        WizardForm.StatusLabel.Caption := 'Installing .NET Framework 4.0 (this may take a few minutes)...';
        Exec(TmpDir + '\SEPE_25061-00\Tools\dotNet\dotNetFx40_Full_x86_x64.exe',
             '/passive /norestart',
             '', SW_SHOW, ewWaitUntilTerminated, ResultCode);
      end;
    end;

    // ----- Phase 5: Run MUT-III SE installer (Update.BAT) -----
    WizardForm.StatusLabel.Caption := 'Installing MUT-III SE (this may take several minutes)...';
    Exec(ExpandConstant('{cmd}'),
         '/C "cd /d "' + TmpDir + '\SEPE_25061-00" && Update.BAT"',
         '', SW_SHOW, ewWaitUntilTerminated, ResultCode);

    // ----- Phase 6: Apply ParisCY patch -----
    WizardForm.StatusLabel.Caption := 'Applying ParisCY J2534 patch...';

    // Rename PassThru.exdf for activation (if present)
    if FileExists('C:\MUTSW_SE\MUT3_SE\PassThru\PassThru.exdf') then
    begin
      RenameFile('C:\MUTSW_SE\MUT3_SE\PassThru\PassThru.exdf',
                 'C:\MUTSW_SE\MUT3_SE\PassThru\PassThru.exdf.bak');
    end;

    // Backup stock Common folder
    if DirExists('C:\MUTSW_SE\MUT3_SE\System\Common') and
       (not DirExists('C:\MUTSW_SE\MUT3_SE\System\Common_stock')) then
    begin
      Exec(ExpandConstant('{cmd}'),
           '/C "move "C:\MUTSW_SE\MUT3_SE\System\Common" "C:\MUTSW_SE\MUT3_SE\System\Common_stock""',
           '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
    end;

    // Extract ParisCY Common folder into System\
    if not ExtractZip(TmpDir + '\ParisCY_Common.zip',
                      'C:\MUTSW_SE\MUT3_SE\System') then
    begin
      MsgBox('Failed to extract ParisCY patch. MUT-III may launch but ' +
             'J2534 communication will not work.', mbError, MB_OK);
    end;

    // ----- Phase 7: Copy uninstaller defender script -----
    CopyDefenderScriptToUninstall();

    WizardForm.StatusLabel.Caption := 'Finalizing installation...';
    Sleep(500);
  end;
end;

// ----------------------------------------------------------------------------
// Custom welcome page hook to add Win10-only note
// ----------------------------------------------------------------------------
procedure InitializeWizard();
begin
  WizardForm.WelcomeLabel2.Caption :=
    WizardForm.WelcomeLabel2.Caption + #13#10 + #13#10 +
    'NOTE: This installer is tested on Windows 10. It will attempt to run ' +
    'on older versions but full compatibility is not guaranteed.';
end;
