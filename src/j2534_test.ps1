# j2534_test.ps1
# Post-install hardware test: verifies the J2534 stack can open the OpenPort cable
# Does NOT require a vehicle - only needs the cable connected to USB
#
# This test:
#   1. Checks that OpenPort is registered in HKLM\SOFTWARE\WOW6432Node\PassThruSupport.04.04
#   2. Verifies the FunctionLibrary DLL exists on disk
#   3. Calls PassThruOpen() via P/Invoke to actually open the device
#   4. If successful, calls PassThruReadVersion() to confirm comms
#   5. Reports success or detailed failure reason

$ErrorActionPreference = "Continue"

function Show-Result {
    param([string]$Message, [bool]$Success)
    if ($Success) {
        Write-Host "[ OK ] $Message" -ForegroundColor Green
    } else {
        Write-Host "[FAIL] $Message" -ForegroundColor Red
    }
}

function Show-Info {
    param([string]$Message)
    Write-Host "[INFO] $Message" -ForegroundColor Cyan
}

Clear-Host
Write-Host "============================================================"
Write-Host " MUT-III SE PassThru - OpenPort Communication Test"
Write-Host "============================================================"
Write-Host ""
Write-Host "This test verifies that the OpenPort 2.0 cable can be opened"
Write-Host "by the J2534 stack. A vehicle is NOT required - only the cable"
Write-Host "must be connected to a USB port."
Write-Host ""
Write-Host "Press Enter to begin, or Ctrl+C to cancel..."
$null = Read-Host

# ---------- Step 1: Registry check ----------
Show-Info "Checking PassThru registry entries..."

$regBase = "HKLM:\SOFTWARE\WOW6432Node\PassThruSupport.04.04"
$tactrixDevice = $null

if (Test-Path $regBase) {
    $devices = Get-ChildItem $regBase -ErrorAction SilentlyContinue
    foreach ($dev in $devices) {
        if ($dev.PSChildName -like "*Tactrix*OpenPort*") {
            $tactrixDevice = $dev
            break
        }
    }
}

if ($null -eq $tactrixDevice) {
    Show-Result "OpenPort 2.0 not registered as J2534 device" $false
    Write-Host ""
    Write-Host "The Tactrix OpenPort drivers do not appear to be installed."
    Write-Host "Please ensure the OpenPort cable is plugged in and drivers"
    Write-Host "have been installed."
    Read-Host "Press Enter to close"
    exit 1
}

Show-Result "OpenPort 2.0 registered: $($tactrixDevice.PSChildName)" $true

$dllPath = (Get-ItemProperty $tactrixDevice.PSPath -Name "FunctionLibrary").FunctionLibrary
Show-Info "FunctionLibrary: $dllPath"

# ---------- Step 2: DLL existence check ----------
if (-not (Test-Path $dllPath)) {
    Show-Result "J2534 DLL missing: $dllPath" $false
    Write-Host ""
    Write-Host "The driver registry points to a DLL that does not exist."
    Write-Host "Try reinstalling the Tactrix OpenPort 2.0 drivers."
    Read-Host "Press Enter to close"
    exit 1
}

Show-Result "J2534 DLL exists at $dllPath" $true

# ---------- Step 3: Attempt PassThruOpen via P/Invoke ----------
Show-Info "Attempting to open OpenPort device..."
Write-Host ""

# Define the J2534 DLL signature via Add-Type
# Note: PowerShell must run in 32-bit mode to load this DLL since op20pt32.dll is x86
# We start a 32-bit PowerShell to do the actual opening

$x86Powershell = "$env:windir\SysWOW64\WindowsPowerShell\v1.0\powershell.exe"
if (-not (Test-Path $x86Powershell)) {
    Show-Result "32-bit PowerShell not available" $false
    Read-Host "Press Enter to close"
    exit 1
}

$probeScript = @'
param([string]$DllPath)

$signature = @"
using System;
using System.Runtime.InteropServices;

public static class J2534 {
    [DllImport("kernel32.dll", SetLastError=true, CharSet=CharSet.Ansi)]
    public static extern IntPtr LoadLibrary(string lpFileName);

    [DllImport("kernel32.dll", SetLastError=true, CharSet=CharSet.Ansi)]
    public static extern IntPtr GetProcAddress(IntPtr hModule, string procName);

    [DllImport("kernel32.dll", SetLastError=true)]
    public static extern bool FreeLibrary(IntPtr hModule);

    public delegate int PassThruOpenDelegate(IntPtr name, out uint deviceID);
    public delegate int PassThruCloseDelegate(uint deviceID);
    public delegate int PassThruReadVersionDelegate(uint deviceID, byte[] firmware, byte[] dll, byte[] api);
}
"@
Add-Type -TypeDefinition $signature -Language CSharp

$hMod = [J2534]::LoadLibrary($DllPath)
if ($hMod -eq [IntPtr]::Zero) {
    Write-Host "ERROR: LoadLibrary failed - DLL could not be loaded"
    Write-Host "This usually means a missing dependency (e.g. VC++ Redistributable)"
    exit 2
}

$openAddr = [J2534]::GetProcAddress($hMod, "PassThruOpen")
if ($openAddr -eq [IntPtr]::Zero) {
    Write-Host "ERROR: PassThruOpen entry point not found in DLL"
    [J2534]::FreeLibrary($hMod) | Out-Null
    exit 3
}

$openFunc = [System.Runtime.InteropServices.Marshal]::GetDelegateForFunctionPointer(
    $openAddr, [Type][J2534+PassThruOpenDelegate])

$deviceID = 0
$result = $openFunc.Invoke([IntPtr]::Zero, [ref]$deviceID)

if ($result -ne 0) {
    Write-Host "ERROR: PassThruOpen returned status code $result"
    Write-Host "Common causes:"
    Write-Host "  - OpenPort cable not plugged into USB"
    Write-Host "  - Cable already in use by another application (close MMC Flash, etc.)"
    Write-Host "  - Driver issue requiring reinstall"
    [J2534]::FreeLibrary($hMod) | Out-Null
    exit 4
}

Write-Host "SUCCESS: Device opened, ID = $deviceID"

# Try ReadVersion
$verAddr = [J2534]::GetProcAddress($hMod, "PassThruReadVersion")
if ($verAddr -ne [IntPtr]::Zero) {
    $verFunc = [System.Runtime.InteropServices.Marshal]::GetDelegateForFunctionPointer(
        $verAddr, [Type][J2534+PassThruReadVersionDelegate])
    $fw  = New-Object byte[] 80
    $dll = New-Object byte[] 80
    $api = New-Object byte[] 80
    $vr = $verFunc.Invoke($deviceID, $fw, $dll, $api)
    if ($vr -eq 0) {
        $fwStr = [System.Text.Encoding]::ASCII.GetString($fw).TrimEnd([char]0)
        $dllStr = [System.Text.Encoding]::ASCII.GetString($dll).TrimEnd([char]0)
        $apiStr = [System.Text.Encoding]::ASCII.GetString($api).TrimEnd([char]0)
        Write-Host "Firmware: $fwStr"
        Write-Host "DLL:      $dllStr"
        Write-Host "API:      $apiStr"
    }
}

# Close
$closeAddr = [J2534]::GetProcAddress($hMod, "PassThruClose")
if ($closeAddr -ne [IntPtr]::Zero) {
    $closeFunc = [System.Runtime.InteropServices.Marshal]::GetDelegateForFunctionPointer(
        $closeAddr, [Type][J2534+PassThruCloseDelegate])
    $closeFunc.Invoke($deviceID) | Out-Null
}

[J2534]::FreeLibrary($hMod) | Out-Null
exit 0
'@

# Write probe to a temp file and run in 32-bit PowerShell
$probeFile = [System.IO.Path]::GetTempFileName() + ".ps1"
$probeScript | Out-File -FilePath $probeFile -Encoding ASCII

try {
    $output = & $x86Powershell -ExecutionPolicy Bypass -NoProfile -File $probeFile -DllPath $dllPath 2>&1
    $exitCode = $LASTEXITCODE

    foreach ($line in $output) { Write-Host $line }

    if ($exitCode -eq 0) {
        Write-Host ""
        Show-Result "OpenPort communication test PASSED" $true
        Write-Host ""
        Write-Host "MUT-III is ready to use with this cable."
    } else {
        Write-Host ""
        Show-Result "OpenPort communication test FAILED (exit code $exitCode)" $false
        Write-Host ""
        Write-Host "MUT-III may not be able to communicate with the cable."
        Write-Host "Common fixes:"
        Write-Host "  - Ensure cable is plugged into USB"
        Write-Host "  - Close any other tools using the cable (MMC Flash, etc.)"
        Write-Host "  - Reinstall Tactrix OpenPort drivers"
        Write-Host "  - Verify VC++ Redistributable is installed"
    }
} finally {
    Remove-Item $probeFile -ErrorAction SilentlyContinue
}

Write-Host ""
Read-Host "Press Enter to close"
