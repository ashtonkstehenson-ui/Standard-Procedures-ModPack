# Build Cash Run Vent Test 1.4.0

The repository includes the runtime, seven maps and the prebuilt launcher. Players can [start here](../README.md).

Run the following from a clean checkout on Windows x64 with the existing .NET Framework compiler and PowerShell. Allow 5 GB for temporary files, both packages and verification.

```powershell
.\installer\Build.ps1 -OutputDir .\Output
```

The builder validates the six Cash Run scripts and scenes, the bank manifest and the six Intruder scenes. It builds the CMD's companion Play.exe in the repository root, generates the portable archive and embeds the archive in the installer. Output includes SHA256SUMS.txt. Preserve file bytes and rebuild after editing any shipped file. Steam game files and developer tools stay outside the package.

## Offline preparation test

Use a new test folder outside Steam. Supply a copy of the five untouched game files in the source folder. The test shortcut is created in the temporary Desktop subfolder.

```powershell
$test = Join-Path $env:TEMP ([guid]::NewGuid().ToString())
$game = 'D:\Test\Standard Procedures'
& '.\Output\Cash-Run-Vent-Test-1.4.0-Setup.exe' --test-root $test --game-dir $game --prepare-only | Out-Host
if ($LASTEXITCODE) { throw 'Setup failed' }
$pack = Join-Path $test 'Local\Standard Procedures Mods\Cash Run Vent Test\1.4.0'
& "$pack\Play Cash Run.cmd" --prepare-only --game-dir $game
if ($LASTEXITCODE) { throw 'Preparation failed' }
Get-Content "$pack\Game\override.cfg"
```

Check that BankRaid, CashRun and MapPack load in that order and refer to the new test folder. The game profile is Standard Procedures - Cash Run Vent Test. Compare hashes of the five copies with the source files.

The launcher at the root is the combined launcher. Subfolder scripts are for developing individual mods. The older bank installer project remains under Sperm Bank for historical builds.
