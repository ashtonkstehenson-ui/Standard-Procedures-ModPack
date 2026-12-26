# Build Cash Run Map Pack 1.14.2

[Player install instructions](../README.md) · [AI install guide](../AI-INSTALL.md)

## Build the Windows release

Run these commands from the repository root on Windows x64 with Windows PowerShell 5.1 or PowerShell 7 and the .NET Framework compiler. Use a fresh output folder. Allow at least 14 GB for staging and local package tests, plus space for each extra player copy.

For local testing on any build machine, run `./installer/Build.ps1 -OutputDir ./Output`. This creates the full installer, portable ZIP, online launcher and checksums. Only the release owner should build the public update.

```powershell
.\installer\Build.ps1 -OutputDir .\Output -SignUpdate
```

The switch runs `Make-UpdateIndex.ps1` against the completed ZIP, verifies the signature and adds the index hash to `SHA256SUMS.txt`. Attach all five files from the same build to the stable GitHub release tagged `v1.14.2`. Keep the exact filenames.

| Release asset | Purpose |
|---|---|
| `Cash-Run-Launcher.exe` | Small online launcher for fresh installs and updating existing copies |
| `Cash-Run-Map-Pack-1.14.2-Setup.exe` | Full installer with the portable ZIP embedded |
| `Cash-Run-Map-Pack-1.14.2.zip` | Manual installation and source of HTTP byte ranges |
| `Cash-Run-Map-Pack-1.14.2.update` | Signed list of files, SHA-256 hashes, lengths, compression methods and ZIP offsets |
| `SHA256SUMS.txt` | SHA-256 checksums for all four assets above |

Keep the signed ZIP byte-for-byte unchanged. Repacking it invalidates its digest and offsets. After tests pass, refresh the root checksums with `Copy-Item -LiteralPath .\Output\SHA256SUMS.txt -Destination .\SHA256SUMS` and commit the matching root `Play.exe` with the source. Verify all uploaded asset digests before marking the release latest.

### Signing key

The release owner signs on the original Windows computer under the original account. The nonexportable 3,072-bit RSA key is in the current-user Windows CSP container `StandardProceduresModPack.Update.v1` (provider type 24, Signature). Only the public `installer/UpdateKey.xml` belongs in the repository. Every launcher embeds it. The RSA/SHA-256 signature authenticates the update index. The Windows EXEs do not have Authenticode signatures.

`-InitializeKey` is a one-time bootstrap for a new trust chain. This project is already initialized. Never regenerate the key or replace the checked-in public XML for an ordinary build. Preserve access to the original Windows profile and computer. If the key is lost, existing launchers cannot verify updates signed by a replacement key. A new trusted launcher must be distributed separately.

### How updates work

The launcher checks the latest stable GitHub release on startup. **Check now** repeats the check. Players review the size and confirm the download by default. **Always update when the launcher opens** opts into automatic updates when local files can be reused. The preference lives in `%LOCALAPPDATA%\Standard Procedures Mods\Cash Run Map Pack\update-mode.txt`. Players on 1.13.0 or 1.13.1 can run the new online launcher and select the previous pack if needed.

The planner verifies the signed index and hashes local files. A fresh installation downloads the full ZIP. When files match, the updater copies them locally and requests ranges for the remaining files, grouping nearby changes. A failed range request stops the update without silently downloading a full ZIP. A fully matching copy needs zero payload bytes.

Updates are staged separately under the managed installation directory or the portable pack's `Updates` folder. The new launcher must pass `--prepare-only` before the signed `Active.update` record switches subsequent launches to it. Earlier files remain available if the update fails. Allow space for another complete copy even for a small download. The full installer can use its bundled files offline.

## Payload and map recovery

The builder validates the Cash Run scripts and scenes, the bank manifest, the twelve Intruder and Workshop maps and the lobby version. It uses an explicit list of runtime files for Defusal, Gun Game, team spawn routing, match rules and the Freeplay item menu. Both packages include `rules_menu.gd`, `match_rules.gd`, `rule_spawner.gd` and `freeplay.gd` under `Game Modes/mod`, plus `images/Match-Rules.png`. Keep test scripts in `Game Modes/tests`.

Four scenes exceed the GitHub file limit. The build runs `.\installer\Restore-Scenes.ps1` to expand the four files from `installer/scenes` and check their SHA-256 hashes. The 1.14.2 launcher restores a clean source checkout automatically. Both release packages include the complete scenes and local recovery copies. Build verifies the expanded gzip contents against the packaged scene hashes. During first launch or repair, the launcher verifies the gzip against the embedded manifest, stages the expanded scene in the target directory and verifies the raw bytes before moving it into place. A replaced file is preserved as a unique .bak. No extra download or Git LFS is required.

Each run builds `Play.exe` in the repository root with a manifest of all player files, verifies the portable ZIP and embeds the same archive in the installer. Steam game files, developer tools and test scripts stay outside the package. Rebuild after editing any shipped file. The root launcher and both packages must come from the same build.

Both launchers write the Windows mouse workaround into the isolated game's `Game\override.cfg` before startup. Godot keeps raw mouse input enabled and processes events individually. No separate mouse utility is required.

```ini
[input_devices]
compatibility/windows/disable_raw_event_bulk_processing=true
```

## Field Kit

Both packages include the Field Kit guide and 17 runtime scripts in `Field Kit/Armory`, including `ammo.gd`, `crossbow.gd` and `sounds.gd`. The `Field Kit/Armory/icons` folder holds 18 weapon icons, 16 ammunition icons and 13 Freeplay icons for attachments and night vision goggles. The reports folder contains 21 mono WAV files, including the five suppressed variants. The combined launcher loads `Field Kit/Armory/register.gd` after Double Stitch. Press **B** during a buying phase to choose a kit or visit the Armory. The [Field Kit guide](../Field%20Kit/README.md) covers the equipment.

When changing the roster or adding scripts, update the file lists in `Build.ps1`, `Program.cs` and `Test-Package.ps1` together. Keep standalone installers and developer tests outside the combined payload.

## Double Stitch preparation

The payload contains the runtime tree under `Double Stitch/mod`, its README and `Double Stitch/tools/prepare.gd`. The build checks the wardrobe scripts and maps each swatch in `mod/fabric/colors.json` to a PNG. Keep test scripts, standalone launchers and local output outside the runtime tree. The lobby version for this pack is `1.0.8-cr13maps1142`.

Both Setup and Play verify the original five Steam files and the package manifest. On first preparation, including `--prepare-only`, the launcher copies those files into a fresh `SPDoubleStitch\Stage-…` folder under the pack. It runs that verified copy once in headless mode with only the wardrobe builder as an extra autoload. This takes no player input and opens no lobby.

The builder makes the three clothing lists extensible. The launcher checks the temporary patch against its expected SHA-256, applies it to a new PCK in staging and verifies the result. The prepared PCK must match `DE33E44DF9B9F4ABC2BEE93E3AF610359467D232711A43F84079CC83DB2D2B4E`. The other four files must match Steam. Only then does the launcher rename the prepared directory to `Game`. Further runs verify the private copy and refresh the autoload paths if the portable folder moved.

An interrupted or failed preparation may leave a staging folder with a diagnostic `prepare.log`. Keep that folder separate from `Game`. A retry uses a fresh staging directory. If an existing `Game` fails verification, close that copy and move its `Game` folder aside before retrying. Leave the Steam folder untouched.

## Offline preparation test

Point the test at a copy of the five original game files from Steam build 27664263.

```powershell
.\installer\Test-Package.ps1 -OutputDir .\Output -GameDir 'D:\Test\Standard Procedures'
```

The test uses a fresh temporary folder with its own Desktop. It checks the release hashes, installer, versioned shortcut, portable ZIP, both command launchers and the isolated game copies. It compares the hashes of all 86 Field Kit files, the three match rules scripts, the Freeplay script and the match rules screenshot across both packages. It also verifies the spawn routing files, 1,499 Intruder and Workshop map assets and 68 vent segments. The builder verifies the six Cash Run files against the matching bank manifest.

Both configurations must retain one mouse setting under `[input_devices]` and the autoloads BankRaid, CashRun, MapPack, GameModes, DoubleStitch and FieldKit in that order. This version uses **Standard Procedures - Cash Run Map Pack 1.13 Workshop** for outfits and settings. Keep the profile intact. The game files, launcher and shortcut remain separate for each version.

The test checks the prepared PCK hash and confirms that its timestamp stays unchanged on repeat preparation. In the disposable portable copy it changes the match rules scripts, Freeplay script, screenshot, site list, selected wardrobe and Field Kit files, all 13 equipment icons and the prepared PCK one at a time. Each change must be rejected. The test restores each file, verifies the original PCK again and leaves the temporary folders for inspection. Check actual gameplay and mouse turning separately, including a second lobby after switching windows.

## Verify the updater

Use the signed index and ZIP in the same directory for the offline planner test. This compiles the production parser and planner and extracts a disposable copy under the output directory. It checks the ZIP digest and entry count, damaged signatures and bodies, unsafe names, unchanged installs, missing files, same-size edits, and direct stored and deflated byte ranges. It starts neither a game nor a network request.

```powershell
.\installer\tests\Test-Plan.ps1 -OutputDir .\Output -Version 1.14.2
```

After publication, download the public launcher and verify the live plan with a fresh test root and a separate previous pack. Replace the sample paths with your own. `--check-updates` reads release metadata and the signed index without installing payloads. `--apply-update` explicitly downloads and prepares the selected version.

```powershell
$test = Join-Path $env:TEMP ('ModPack-' + [guid]::NewGuid().ToString('N'))
$launcher = '.\Output\Cash-Run-Launcher.exe'
$prior = 'D:\Test\Cash Run Map Pack'
$game = 'D:\Test\Standard Procedures'
& $launcher --check-updates --test-root $test --reuse $prior | Out-Host
& $launcher --apply-update --test-root $test --reuse $prior --game-dir $game --no-shortcut | Out-Host
& $launcher --check-updates --test-root $test | Out-Host
```

Check that the first plan reports reuse and a smaller transfer, the update succeeds and the last plan reports zero payload bytes. Repeat with a new test root and no `--reuse` to verify first installation. Use an isolated test profile when testing settings and game data.

## Check source archives

Add `-AutoDetect` to `Test-Package.ps1` to exercise Steam discovery. For a trusted source ZIP of the same revision, test `Play.exe` directly without pre-running the build or `Restore-Scenes.ps1`.

```powershell
.\installer\Test-SourceArchive.ps1 -Archive .\source.zip -DamageTests
```

This test runs the extracted launcher twice, damages the Gas map and its recovery file, and checks that repair preserves the damaged file until a verified replacement is ready. `File locations.cmd` opens `Play.exe --files` in an installed pack. Use the combined root launcher for gameplay.
