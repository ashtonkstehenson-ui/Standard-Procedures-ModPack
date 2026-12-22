# Legacy two-mod installer

For all seven maps, use the [combined builder](../../installer/README.md). The steps below are for the earlier two-mod layout.

Use the current combined checkout with `Cash Run` and `Sperm Bank` side by side. Follow the [map preparation steps](../DEVELOPMENT.md#prepare-the-map) to supply `Sperm Bank\Local`. The optional thumbnail appears in the map picker.

Run from the repository root in Windows PowerShell 5.1 or PowerShell 7 on Windows x64.

```powershell
& '.\Sperm Bank\installer\Build.ps1' -CashRepo . -BankRepo '.\Sperm Bank' -MapDir '.\Sperm Bank\Local' -OutputDir '.\Sperm Bank\Output'
```

This command writes the installer, portable ZIP and `SHA256SUMS.txt` to `Sperm Bank\Output`. To use other locations, pass `-CashRepo` for the root containing `Cash Run`, `-BankRepo` for the folder containing `installer`, `-MapDir` for the converted assets or `-OutputDir` for a separate build folder. A local rebuild has its own checksums.

The build uses the .NET Framework compiler included with Windows. It verifies the six Cash Run runtime files and 106 map resources, packages only the listed mod files, and embeds the portable ZIP in setup. It reads no Steam installation and downloads no software. No game files belong in the release.

For a disposable install test, use a **new** test folder outside Steam and a fresh copy of the five supported game files. These commands write only the test installation and its shortcut under the selected test folder. They do not open the game.

```powershell
$test = Join-Path $env:TEMP ([guid]::NewGuid().ToString())
$steamCopy = 'D:\Test\Standard Procedures'
& '.\Sperm Bank\Output\Cash-Run-and-Sperm-Bank-1.2.0-Setup.exe' --test-root $test --game-dir $steamCopy --prepare-only | Out-Host
if ($LASTEXITCODE -ne 0) { throw 'Setup failed' }
& "$test\Local\Standard Procedures Mods\Cash Run + Sperm Bank\1.2.0\Play.exe" --game-dir $steamCopy --prepare-only | Out-Host
if ($LASTEXITCODE -ne 0) { throw 'Verification failed' }
```

Interactive setup runs as the current user. It creates a per-version folder and checks existing files before reuse. Player settings stay in the separate Bank Raid profile. The launcher verifies both mods and the stock file hashes at every launch. It refuses to launch a second game.
