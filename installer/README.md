# Build Cash Run Map Pack 1.4.2

The repository includes the four modes, seven maps and prebuilt launcher. Players can [start here](../README.md).

Run from a clean checkout on Windows x64 with the existing .NET Framework compiler and PowerShell. Allow 5 GB for staging, packages and verification.

```powershell
.\installer\Build.ps1 -OutputDir .\Output
```

The builder validates the Cash Run scripts and scenes, the bank manifest, the six Intruder maps and the lobby version. It uses an explicit list of runtime files for Defusal, Gun Game and team spawn routing. Update `$modeFiles` in Build.ps1 when adding scripts or scenes. Keep test scripts in `Game Modes/tests`.

Each run builds `Play.exe` in the repository root with a manifest of all player files, verifies the portable ZIP and embeds the same archive in the installer. Steam game files, developer tools and test scripts stay outside the package. Rebuild after editing any shipped file. The root launcher and both packages must come from the same build.

Both launchers write the Windows mouse workaround into the isolated game's `Game\override.cfg` before startup. Godot keeps raw mouse input enabled and processes events individually. No separate mouse utility is required.

```ini
[input_devices]
compatibility/windows/disable_raw_event_bulk_processing=true
```

## Offline preparation test

Point the test at a copy of the five original game files from Steam build 27543873.

```powershell
.\installer\Test-Package.ps1 -OutputDir .\Output -GameDir 'D:\Test\Standard Procedures'
```

The test uses a fresh temporary folder with its own Desktop. It checks the release hashes, installer, versioned shortcut, portable ZIP, both command launchers and the isolated game copies. It verifies the four spawn routing files, 363 Intruder map assets and 33 vent routes. The builder verifies the six Cash Run files against the matching bank manifest.

Both configurations must retain a single mouse setting under **[input_devices]**, the profile **Standard Procedures - Cash Run Map Pack** and autoloads BankRaid, CashRun, MapPack and GameModes in order on first and repeat preparation. A changed site list must fail verification. The test restores that file and prints the location of the test folders. It leaves the game closed. Check the intermittent turning issue separately in a second lobby after switching windows.

When both packages pass, refresh the repository checksums before distributing the build.

```powershell
Copy-Item -LiteralPath .\Output\SHA256SUMS.txt -Destination .\SHA256SUMS
```

Use the combined launcher at the root. Subfolder scripts are for developing individual mods. The older bank installer project remains under Sperm Bank for historical builds.
