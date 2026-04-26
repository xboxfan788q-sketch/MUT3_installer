# cleanup.ps1
# Aggressive removal of MUT-III SE files, shortcuts, and prerequisites
# RUN AS ADMINISTRATOR

$ErrorActionPreference = "Continue"

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host " MUT-III SE TOTAL CLEANUP" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan

# 1. Kill any processes that might lock the folders
Write-Host "`n[1/5] Closing MUT-III and Paris processes..."
$procs = @("MUT3", "MUT3SE", "MUTSW", "MutMain", "MAParis", "MUT3_SE_Installer")
foreach ($p in $procs) {
    Get-Process -Name $p -ErrorAction SilentlyContinue | Stop-Process -Force
}
Start-Sleep -Seconds 1

# 2. Uninstall Prerequisites
Write-Host "`n[2/5] Uninstalling VC++ 2015-2022 Redists..."
$vcRedists = Get-Package -Name "Microsoft Visual C++ 2015-2022*" -ErrorAction SilentlyContinue
foreach ($pkg in $vcRedists) {
    Write-Host "  Removing: $($pkg.Name)..."
    Uninstall-Package -InputObject $pkg -Force
}

Write-Host "`n[2/5] Uninstalling Tactrix OpenPort Drivers..."
$openPortUninst = Get-ItemProperty "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\OpenPort 2.0" -ErrorAction SilentlyContinue
if ($openPortUninst.UninstallString) {
    Write-Host "  Running Tactrix uninstaller..."
    Start-Process -FilePath $openPortUninst.UninstallString -ArgumentList "/S" -Wait
}

# 3. Force Remove All Potential Install Folders
Write-Host "`n[3/5] Deleting installation directories..."
$targetFolders = @(
    "C:\MUTSW_SE",
    "C:\MUT3-SE", 
    "C:\Program Files (x86)\MUT3_SE"
)

foreach ($folder in $targetFolders) {
    if (Test-Path $folder) {
        Write-Host "  Processing $folder..."
        Get-ChildItem -Path $folder -Recurse -Force | ForEach-Object { $_.Attributes = 'Normal' }
        Remove-Item -Path $folder -Recurse -Force -ErrorAction SilentlyContinue
        if (Test-Path $folder) {
            cmd /c "rmdir /s /q `"$folder`""
        }
    }
}

# 4. Cleanup Shortcuts
Write-Host "`n[4/5] Removing Desktop shortcuts..."
$shortcutNames = @("*MUT3*", "*MUT-III*", "*MUTSW*")
$desktopPaths = @(
    [Environment]::GetFolderPath("Desktop"),
    "C:\Users\Public\Desktop"
)

foreach ($path in $desktopPaths) {
    foreach ($name in $shortcutNames) {
        Get-ChildItem -Path $path -Filter "$name.lnk" -ErrorAction SilentlyContinue | Remove-Item -Force
    }
}

# 5. Clear Inno Setup Registry AppId
Write-Host "`n[5/5] Clearing Registry..."
$innoAppId = "MUT3_SE_Installer" 
$registryPath = "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\${innoAppId}_is1"
if (Test-Path $registryPath) {
    Remove-Item -Path $registryPath -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host "`n============================================================" -ForegroundColor Green
Write-Host " CLEANUP COMPLETE - NO TRACE LEFT" -ForegroundColor Green
Write-Host "============================================================" -ForegroundColor Green