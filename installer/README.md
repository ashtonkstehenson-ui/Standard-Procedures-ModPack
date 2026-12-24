# Build Cash Run Map Pack 1.13.1

The repository includes four modes, thirteen maps, Field Kit, Double Stitch and the combined launcher. Players can [start here](../README.md).

Run from a clean checkout on Windows x64 with the existing .NET Framework compiler and PowerShell. Allow 14 GB for staging, packages and verification.

```powershell
.\installer\Build.ps1 -OutputDir .\Output
```

The builder validates the Cash Run scripts and scenes, the bank manifest, the twelve Intruder and Workshop maps and the lobby version. It uses an explicit list of runtime files for Defusal, Gun Game, team spawn routing, match rules and the Freeplay item menu. Both packages include `rules_menu.gd`, `match_rules.gd`, `rule_spawner.gd` and `freeplay.gd` under `Game Modes/mod`, plus `images/Match-Rules.png`. Keep test scripts in `Game Modes/tests`.

Four scenes exceed the GitHub file limit. The build runs `.\installer\Restore-Scenes.ps1` to expand the four files from `installer/scenes` and check their SHA-256 hashes. The 1.13.1 launcher restores a clean source checkout automatically. Both release packages include the complete scenes and local recovery copies. Build verifies the expanded gzip contents against the packaged scene hashes. During first launch or repair, the launcher verifies the gzip against the embedded manifest, stages the expanded scene in the target directory and verifies the raw bytes before moving it into place. A replaced file is preserved as a unique .bak. No extra download or Git LFS is required.

Each run builds `Play.exe` in the repository root with a manifest of all player files, verifies the portable ZIP and embeds the same archive in the installer. Steam game files, developer tools and test scripts stay outside the package. Rebuild after editing any shipped file. The root launcher and both packages must come from the same build.

Both launchers write the Windows mouse workaround into the isolated game's `Game\override.cfg` before startup. Godot keeps raw mouse input enabled and processes events individually. No separate mouse utility is required.

```ini
[input_devices]
compatibility/windows/disable_raw_event_bulk_processing=true
```

## Field Kit

Both packages include the Field Kit guide and 15 runtime scripts in `Field Kit/Armory`, including `ammo.gd`, `crossbow.gd` and `sounds.gd`. The `Field Kit/Armory/icons` folder holds 18 weapon icons, 16 ammunition icons and 13 Freeplay icons for attachments and night vision goggles. The combined launcher loads `Field Kit/Armory/register.gd` after Double Stitch. Press **B** during a buying phase to choose a kit or visit the Armory. The [Field Kit guide](../Field%20Kit/README.md) covers the equipment.

When changing the roster or adding scripts, update the file lists in `Build.ps1`, `Program.cs` and `Test-Package.ps1` together. Keep standalone installers and developer tests outside the combined payload.

## Double Stitch preparation

The payload contains the runtime tree under `Double Stitch/mod`, its README and `Double Stitch/tools/prepare.gd`. The build checks the wardrobe scripts and maps each swatch in `mod/fabric/colors.json` to a PNG. Keep test scripts, standalone launchers and local output outside the runtime tree. The lobby version for this pack is `1.0.7-cr13maps1130`.

Both Setup and Play verify the original five Steam files and the package manifest. On first preparation, including `--prepare-only`, the launcher copies those files into a fresh `SPDoubleStitch\Stage-…` folder under the pack. It runs that verified copy once in headless mode with only the wardrobe builder as an extra autoload. This takes no player input and opens no lobby.

The builder makes the three clothing lists extensible. The launcher checks the temporary patch against its expected SHA-256, applies it to a new PCK in staging and verifies the result. The prepared PCK must match `052E9CD93DD0185BAF71A12F79CE639390555C587DD04A5E1C406D13E04CEE2B`. The other four files must match Steam. Only then does the launcher rename the prepared directory to `Game`. Further runs verify the private copy and refresh the autoload paths if the portable folder moved.

An interrupted or failed preparation may leave a staging folder with a diagnostic `prepare.log`. Keep that folder separate from `Game`. A retry uses a fresh staging directory. If an existing `Game` fails verification, close that copy and move its `Game` folder aside before retrying. Leave the Steam folder untouched.

## Offline preparation test

Point the test at a copy of the five original game files from Steam build 27607833.

```powershell
.\installer\Test-Package.ps1 -OutputDir .\Output -GameDir 'D:\Test\Standard Procedures'
```

The test uses a fresh temporary folder with its own Desktop. It checks the release hashes, installer, versioned shortcut, portable ZIP, both command launchers and the isolated game copies. It compares the hashes of all 63 Field Kit files, the three match rules scripts, the Freeplay script and the match rules screenshot across both packages. It also verifies the spawn routing files, 1,499 Intruder and Workshop map assets and 68 vent segments. The builder verifies the six Cash Run files against the matching bank manifest.

Both configurations must retain one mouse setting under `[input_devices]` and the autoloads BankRaid, CashRun, MapPack, GameModes, DoubleStitch and FieldKit in that order. This version uses **Standard Procedures - Cash Run Map Pack 1.13 Workshop** for outfits and settings. Keep the profile intact. The game files, launcher and shortcut remain separate for each version.

The test checks the prepared PCK hash and confirms that its timestamp stays unchanged on repeat preparation. In the disposable portable copy it changes the match rules scripts, Freeplay script, screenshot, site list, selected wardrobe and Field Kit files, all 13 equipment icons and the prepared PCK one at a time. Each change must be rejected. The test restores each file, verifies the original PCK again and leaves the temporary folders for inspection. Check actual gameplay and mouse turning separately, including a second lobby after switching windows.

When both packages pass, refresh the repository checksums before distributing the build.

```powershell
Copy-Item -LiteralPath .\Output\SHA256SUMS.txt -Destination .\SHA256SUMS
```

Use the combined launcher at the root. The installer and ZIP include `File locations.cmd` beside it. This command opens `Play.exe --files` to show the pack’s file locations. Subfolder scripts are for developing individual mods. The older bank installer project remains under Sperm Bank for historical builds.
To check Steam discovery, add `-AutoDetect` to Test-Package.ps1. For a trusted source ZIP of the same revision, test Play.exe directly without pre-running the build or Restore-Scenes.ps1.

```powershell
.\installer\Test-SourceArchive.ps1 -Archive .\source.zip -DamageTests
```

This test extracts an isolated copy, expects four missing scenes, runs Play.exe twice, damages the gas map and its local recovery file, and confirms that the launcher preserves existing data until a verified replacement is ready.
