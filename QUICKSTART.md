# Quickstart

## On a Windows 10/11 machine:

1. **Install Inno Setup 6**
   Download from https://jrsoftware.org/isdl.php and install with defaults.

2. **Place your files into resources/**
   ```
   resources/drivers/openport2_setup_1024820.exe
   resources/mut3/SEPE_25061-00.zip
   resources/paris/ParisCY_Common.zip
   ```

3. **Open PowerShell in this folder and run:**
   ```powershell
   .\build.ps1
   ```

4. **Done.** Output goes to `Output/MUT3_SE_Installer_v1.0.0.exe`

## To rebuild after changing the patch or MUT-III version:

Just replace the file in `resources/` and run `.\build.ps1` again.

## To install the resulting installer on a clean machine:

Right-click `MUT3_SE_Installer_v1.0.0.exe` → Run as administrator.

If Windows SmartScreen warns about unknown publisher: click "More info" → "Run anyway". This is normal for unsigned installers.

The installer takes 5-15 minutes depending on prerequisites already present.
