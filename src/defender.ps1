# defender.ps1
# Manages Windows Defender exclusions for MUT-III installation
# Usage:
#   defender.ps1 -Action Add    -InstallPath "C:\MUTSW_SE"
#   defender.ps1 -Action Remove -InstallPath "C:\MUTSW_SE"
#   defender.ps1 -Action Verify -InstallPath "C:\MUTSW_SE"

param(
    [Parameter(Mandatory=$true)]
    [ValidateSet("Add","Remove","Verify")]
    [string]$Action,

    [Parameter(Mandatory=$true)]
    [string]$InstallPath
)

$ErrorActionPreference = "SilentlyContinue"

# Paths and processes to manage
$ExclusionPaths = @(
    $InstallPath,
    "$InstallPath\MUT3_SE",
    "C:\MUTSW_SE",
    "C:\MUTSW\MUT3"
)

$ExclusionProcesses = @(
    "MUT3_SE.exe",
    "MUT3-SE.exe",
    "MUT3_Launcher.exe",
    "MUT3INSTALL.exe",
    "MT3NNSTLL.exe"
)

function Test-DefenderAvailable {
    try {
        $null = Get-MpPreference -ErrorAction Stop
        return $true
    } catch {
        return $false
    }
}

function Test-TamperProtection {
    try {
        $status = Get-MpComputerStatus -ErrorAction Stop
        return $status.IsTamperProtected
    } catch {
        return $false
    }
}

function Add-Exclusions {
    if (-not (Test-DefenderAvailable)) {
        Write-Host "Windows Defender not available (third-party AV in use?). Skipping exclusions."
        return $true
    }

    if (Test-TamperProtection) {
        Write-Warning "Tamper Protection is enabled. Defender exclusions may not persist."
        Write-Warning "If installation fails, manually disable Tamper Protection in:"
        Write-Warning "  Settings -> Update & Security -> Windows Security ->"
        Write-Warning "  Virus & threat protection -> Manage settings -> Tamper Protection"
    }

    $allOk = $true

    foreach ($path in $ExclusionPaths) {
        try {
            Add-MpPreference -ExclusionPath $path -Force -ErrorAction Stop
            Write-Host "  Added path exclusion: $path"
        } catch {
            Write-Warning "  Failed to add path exclusion: $path - $($_.Exception.Message)"
            $allOk = $false
        }
    }

    foreach ($proc in $ExclusionProcesses) {
        try {
            Add-MpPreference -ExclusionProcess $proc -Force -ErrorAction Stop
            Write-Host "  Added process exclusion: $proc"
        } catch {
            Write-Warning "  Failed to add process exclusion: $proc"
            $allOk = $false
        }
    }

    return $allOk
}

function Remove-Exclusions {
    if (-not (Test-DefenderAvailable)) {
        return $true
    }

    foreach ($path in $ExclusionPaths) {
        Remove-MpPreference -ExclusionPath $path -Force -ErrorAction SilentlyContinue
        Write-Host "  Removed path exclusion: $path"
    }

    foreach ($proc in $ExclusionProcesses) {
        Remove-MpPreference -ExclusionProcess $proc -Force -ErrorAction SilentlyContinue
        Write-Host "  Removed process exclusion: $proc"
    }

    return $true
}

function Verify-Exclusions {
    if (-not (Test-DefenderAvailable)) {
        Write-Host "Defender not available - cannot verify"
        return $false
    }

    $prefs = Get-MpPreference
    $foundPaths = $prefs.ExclusionPath
    $foundProcs = $prefs.ExclusionProcess

    Write-Host "Current exclusions:"
    Write-Host "  Paths:"
    foreach ($p in $foundPaths) { Write-Host "    $p" }
    Write-Host "  Processes:"
    foreach ($p in $foundProcs) { Write-Host "    $p" }

    return $true
}

# Restore any quarantined files matching install path
function Restore-Quarantine {
    $mpCmd = "$env:ProgramFiles\Windows Defender\MpCmdRun.exe"
    if (Test-Path $mpCmd) {
        Write-Host "Restoring any quarantined files..."
        & $mpCmd -Restore -All 2>&1 | Out-Null
    }
}

# Main
switch ($Action) {
    "Add" {
        $ok = Add-Exclusions
        if ($ok) { Restore-Quarantine }
        if ($ok) { exit 0 } else { exit 1 }
    }
    "Remove" {
        Remove-Exclusions
        exit 0
    }
    "Verify" {
        Verify-Exclusions
        exit 0
    }
}
