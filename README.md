# MUT-III SE PassThru Installer Project

A self-contained Windows installer for Mitsubishi M.U.T.-III SE Second Edition with the ParisCY J2534 patch, designed for use with the Tactrix OpenPort 2.0 cable.

## What It Installs

1. **Visual C++ 2015-2022 Redistributable** (x86 and x64)
2. **Tactrix OpenPort 2.0 J2534 driver**
3. **Mitsubishi M.U.T.-III SE Second Edition** (build SEPE_25061-00)
4. **ParisCY J2534 patch** (replaces System\Common with patched version)
5. **PassThru.exdf rename** (activation step)
6. **Windows Defender exclusions** for installation paths

## Why VC++ Redist Matters

The ParisCY wrapper DLLs (`MutPASSTHRUWrapper.dll`, `MutVciPassThru.dll`) are unmanaged C++ binaries that link against the Visual C++ runtime. On a fresh Windows 10/11 install without VC++ Redist, MUT-III silently fails when trying to communicate with the OpenPort cable, producing the cryptic "No Response from V.C.I." error. This installer ensures the runtime is present.

## Project Structure

```
installer-project/
├── build.ps1                          Build script
├── README.md                          This file
├── src/
│   ├── MUT3_Installer.iss             Inno Setup script
│   ├── defender.ps1                   Defender exclusion management
│   ├── extract.ps1                    ZIP extraction helper
│   └── j2534_test.ps1                 Post-install hardware test
└── resources/                         (created during build)
    ├── disclaimer.txt
    ├── credits.txt
    ├── icon.ico
    ├── prereqs/
    │   ├── VC_redist.x86.exe          (downloaded by build.ps1)
    │   └── VC_redist.x64.exe          (downloaded by build.ps1)
    ├── drivers/
    │   └── openport2_setup_1024820.exe
    ├── mut3/
    │   └── SEPE_25061-00.zip
    ├── paris/
    │   └── ParisCY_Common.zip
    └── scripts/
        ├── defender.ps1               (copied from src/)
        ├── extract.ps1
        └── j2534_test.ps1
```

## Building

### Prerequisites

- Windows 10 or newer
- [Inno Setup 6.2+](https://jrsoftware.org/isdl.php) installed
- PowerShell 5.1+
- Internet connection (only for first build, to download VC++ Redist)

### Steps

1. Place provided source files into `resources/`:
   - `resources/drivers/openport2_setup_1024820.exe`
   - `resources/mut3/SEPE_25061-00.zip`
   - `resources/paris/ParisCY_Common.zip`
   - `resources/disclaimer.txt`
   - `resources/credits.txt`
   - `resources/icon.ico`

2. Copy helper scripts from `src/` to `resources/scripts/`:
   ```powershell
   Copy-Item src\defender.ps1, src\extract.ps1, src\j2534_test.ps1 resources\scripts\
   ```

3. Run the build:
   ```powershell
   .\build.ps1
   ```

   The first run will download VC++ Redists (~25MB each). Subsequent builds skip this if files are present.

4. Output appears in `Output/MUT3_SE_Installer_v<version>.exe`

### Build Output Size

Roughly 450-500 MB total:
- MUT-III SE payload: ~210 MB
- ParisCY Common folder: ~15 MB
- VC++ Redist x86+x64: ~50 MB
- Tactrix driver: ~6 MB
- .NET 4.0 (optional, embedded in MUT-III payload): ~50 MB
- Inno Setup overhead: minimal

## Installer Behavior

### Pre-install
- Checks Administrator privileges (required)
- Detects Windows version; warns if older than Windows 10 but allows proceed
- Shows credits page (informational)
- Shows disclaimer (must accept)

### Install Phase 1 (before files written)
- Adds Windows Defender exclusions for install paths and processes
- Restores any previously quarantined files matching install paths
- Installs VC++ Redist x86 and x64 (skipped if already installed)
- Installs Tactrix OpenPort 2.0 driver (skipped if already detected)

### Install Phase 2 (file deployment)
- Extracts SEPE_25061-00.zip to temp
- Runs MUT-III's stock `Update.BAT` (which runs MUT3INSTALL.exe)
- This produces a stock MUT-III install at `C:\MUTSW_SE\MUT3_SE\`

### Install Phase 3 (patching)
- Renames `PassThru.exdf` → `PassThru.exdf.bak` (ParisCY activation step)
- Backs up stock `Common` → `Common_stock`
- Extracts `ParisCY_Common.zip` to replace the stock folder

### Post-install
- Optional: Runs J2534 communication test
  - Verifies driver registry entry
  - Loads op20pt32.dll via 32-bit PowerShell
  - Calls `PassThruOpen()` to verify hardware comms
  - Reports firmware/DLL/API versions on success
- Creates Start Menu and optional Desktop shortcuts

### Uninstall
- Removes installed files
- Removes Defender exclusions
- Leaves Tactrix driver installed (other software may use it)
- Leaves VC++ Redist installed (used by many applications)

## Known Limitations

- **Code signing**: Not signed. Windows will display "Unknown publisher" SmartScreen warning. To bypass, click "More info" → "Run anyway".
- **Tamper Protection**: If Windows Defender Tamper Protection is enabled, exclusions may not persist. Installer warns user.
- **Third-party AV**: If a non-Defender AV is in use, exclusions are not added. User must manually configure their AV.
- **OpenPort firmware**: Driver installer covers default firmware. If the cable has been re-flashed with non-stock firmware, manual driver setup may be required.
- **64-bit only**: Tested on 64-bit Windows. 32-bit Windows support not validated.

## Customization

To rebuild with different files (e.g. newer ParisCY patch), simply replace the file in `resources/paris/ParisCY_Common.zip` and rebuild.

To change install path, edit `DefaultDir` in `src/MUT3_Installer.iss`.

To change version number, edit `AppVersion` in `src/MUT3_Installer.iss`.

## License & Credits

This installer bundles third-party software. See `resources/credits.txt` for credits and `resources/disclaimer.txt` for terms of use.

The installer scripts themselves are released without warranty for community use.
