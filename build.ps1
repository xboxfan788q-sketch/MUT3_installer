# build.ps1
# Prepares the installer source tree and compiles it with Inno Setup
#
# Prerequisites:
#   - Inno Setup 6 installed (https://jrsoftware.org/isdl.php)
#   - Internet connection (for VC++ Redist download)
#
# Usage:
#   .\build.ps1
#
# This script:
#   1. Downloads VC++ Redistributables (if not already downloaded)
#   2. Stages all files into resources\ subfolders
#   3. Compiles the .iss script to produce MUT3_SE_Installer_v<version>.exe

param(
    [string]$InnoSetupPath = "C:\Program Files (x86)\Inno Setup 6\ISCC.exe",
    [switch]$SkipDownload
)

$ErrorActionPreference = "Stop"
$ProjectRoot = $PSScriptRoot
if (-not $ProjectRoot) { $ProjectRoot = Get-Location }

Write-Host "============================================================"
Write-Host " MUT-III SE Installer Build Script"
Write-Host "============================================================"
Write-Host ""

# ---------- Verify Inno Setup ----------
if (-not (Test-Path $InnoSetupPath)) {
    Write-Error "Inno Setup compiler (ISCC.exe) not found at: $InnoSetupPath"
    Write-Error "Download from https://jrsoftware.org/isdl.php and install."
    Write-Error "Or pass -InnoSetupPath to point to a different location."
    exit 1
}
Write-Host "Found Inno Setup: $InnoSetupPath"

# ---------- Stage resource folders ----------
$resourcesDir = Join-Path $ProjectRoot "resources"
$prereqsDir   = Join-Path $resourcesDir "prereqs"
$driversDir   = Join-Path $resourcesDir "drivers"
$mut3Dir      = Join-Path $resourcesDir "mut3"
$parisDir     = Join-Path $resourcesDir "paris"
$scriptsDir   = Join-Path $resourcesDir "scripts"

@($resourcesDir, $prereqsDir, $driversDir, $mut3Dir, $parisDir, $scriptsDir) | ForEach-Object {
    if (-not (Test-Path $_)) { New-Item -ItemType Directory -Path $_ -Force | Out-Null }
}

# ---------- Download VC++ Redistributables ----------
if (-not $SkipDownload) {
    $vcRedistX86Url = "https://aka.ms/vs/17/release/vc_redist.x86.exe"
    $vcRedistX64Url = "https://aka.ms/vs/17/release/vc_redist.x64.exe"
    $vcRedistX86 = Join-Path $prereqsDir "VC_redist.x86.exe"
    $vcRedistX64 = Join-Path $prereqsDir "VC_redist.x64.exe"

    if (-not (Test-Path $vcRedistX86)) {
        Write-Host "Downloading VC++ Redist x86..."
        Invoke-WebRequest -Uri $vcRedistX86Url -OutFile $vcRedistX86
    } else {
        Write-Host "VC++ Redist x86 already present, skipping download"
    }
    if (-not (Test-Path $vcRedistX64)) {
        Write-Host "Downloading VC++ Redist x64..."
        Invoke-WebRequest -Uri $vcRedistX64Url -OutFile $vcRedistX64
    } else {
        Write-Host "VC++ Redist x64 already present, skipping download"
    }
}

# ---------- Verify all required source files are present ----------
$required = @{
    "$prereqsDir\VC_redist.x86.exe" = "Visual C++ 2015-2022 Redistributable (x86)"
    "$prereqsDir\VC_redist.x64.exe" = "Visual C++ 2015-2022 Redistributable (x64)"
    "$driversDir\openport2_setup_1024820.exe" = "Tactrix OpenPort 2.0 driver installer"
    "$mut3Dir\SEPE_25061-00.zip" = "MUT-III SE installer (SEPE_25061-00)"
    "$parisDir\ParisCY_Common.zip" = "ParisCY patched Common folder (zipped)"
    "$resourcesDir\disclaimer.txt" = "Disclaimer text"
    "$resourcesDir\credits.txt" = "Credits text"
    "$resourcesDir\icon.ico" = "Installer icon"
    "$scriptsDir\defender.ps1" = "Defender exclusion script"
    "$scriptsDir\extract.ps1" = "Zip extract helper"
    "$scriptsDir\j2534_test.ps1" = "J2534 communication test script"
}

$missing = @()
foreach ($path in $required.Keys) {
    if (-not (Test-Path $path)) {
        $missing += "  - $path  ($($required[$path]))"
    }
}

if ($missing.Count -gt 0) {
    Write-Host ""
    Write-Error "Missing required files:"
    $missing | ForEach-Object { Write-Host $_ -ForegroundColor Yellow }
    Write-Host ""
    Write-Host "Place the missing files in their expected locations and re-run."
    exit 1
}

Write-Host "All required files present."

# ---------- Compile with Inno Setup ----------
$issFile = Join-Path $ProjectRoot "src\MUT3_Installer.iss"
if (-not (Test-Path $issFile)) {
    Write-Error "Inno Setup script not found: $issFile"
    exit 1
}

Write-Host ""
Write-Host "Compiling installer..."
Write-Host ""
& $InnoSetupPath $issFile
$exitCode = $LASTEXITCODE

if ($exitCode -eq 0) {
    Write-Host ""
    Write-Host "============================================================" -ForegroundColor Green
    Write-Host " Build successful" -ForegroundColor Green
    Write-Host "============================================================" -ForegroundColor Green
    $outputDir = Join-Path $ProjectRoot "Output"
    if (Test-Path $outputDir) {
        Write-Host ""
        Write-Host "Output:"
        Get-ChildItem $outputDir | ForEach-Object { Write-Host "  $($_.FullName)" }
    }
} else {
    Write-Host ""
    Write-Error "Build failed with exit code $exitCode"
    exit $exitCode
}
