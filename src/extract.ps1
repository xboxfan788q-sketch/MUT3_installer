# extract.ps1
# Generic ZIP extraction helper used by the Inno Setup installer
# Usage: extract.ps1 -ZipPath <path> -DestPath <path>

param(
    [Parameter(Mandatory=$true)]
    [string]$ZipPath,

    [Parameter(Mandatory=$true)]
    [string]$DestPath
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $ZipPath)) {
    Write-Error "Zip not found: $ZipPath"
    exit 1
}

if (-not (Test-Path $DestPath)) {
    New-Item -ItemType Directory -Path $DestPath -Force | Out-Null
}

try {
    Expand-Archive -LiteralPath $ZipPath -DestinationPath $DestPath -Force
    Write-Host "Extracted: $ZipPath -> $DestPath"
    exit 0
} catch {
    Write-Error "Extraction failed: $($_.Exception.Message)"
    exit 1
}
