# Installing Cash Run + Sperm Bank 1.2.0 with an AI assistant

## Prompt to copy

> Help me install Cash Run + Sperm Bank 1.2.0 for Standard Procedures from https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/tag/v1.2.0. Ask before downloading, installing or launching anything. Verify my Steam build and the SHA-256 of the single combined installer against SHA256SUMS.txt. Use the portable ZIP only if I prefer it. Keep my Steam files, mods and profiles intact. Stop on a mismatch or security warning. Tell me how to launch the mods next time and which checks passed.

## Before starting

1. Confirm Windows x64 and Steam's **Standard Procedures 1.0.6**, app **3585490**, build **27543873**. Check `appmanifest_3585490.acf` in the game's Steam library. Keep Steam signed in. Ask before closing a running game.
2. With the player's approval, use the [v1.2.0 release](https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/tag/v1.2.0) and choose **one** package under **Assets**. Both repositories ship the same files. Both packages include the converted map and both game modes. Skip the automatic **Source code** archives. No Intruder, Workshop subscription, Python, separate loader or administrator access is required.
3. The Windows executables are unsigned. Compare the entire SHA-256 of the selected package with the matching filename in [SHA256SUMS.txt](https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/download/v1.2.0/SHA256SUMS.txt). This checks file integrity. Leave system protections enabled. Stop on warnings, unexpected elevation requests or mismatches. In PowerShell, replace the example path with the actual file.

```powershell
Get-FileHash -Algorithm SHA256 -LiteralPath 'C:\Downloads\Cash-Run-and-Sperm-Bank-1.2.0-Setup.exe'
```

## Choose one method

**Setup** — With installation approval, run `Cash-Run-and-Sperm-Bank-1.2.0-Setup.exe`. If needed, browse to the Steam folder containing `Standard_Procedures.exe`. Let setup validate the game, choose the optional **Cash Run + Sperm Bank** desktop shortcut if wanted and click **Install**. Confirm `%LOCALAPPDATA%\Standard Procedures Mods\Cash Run + Sperm Bank\1.2.0\Play.exe`. The isolated game copy lives in the adjacent `Game` folder. Click **Play** only with launch approval.

**Portable** — Use `Cash-Run-and-Sperm-Bank-1.2.0.zip`. Before extracting, check for unsafe paths, duplicate files and links. Extract the entire archive into a fresh writable folder outside Steam with the player's permission. With launch approval, run `Cash Run + Sperm Bank\Play.exe`. It prepares `Game` beside itself. Keep the folder together.

## Verify the result

- Open the new shortcut or `Play.exe` for modded sessions. Confirm the gold **CASH RUN + SPERM BANK** label above **HOST** and **1.0.6-bankcash1**. Launching from Steam opens the original game.
- Choose **Host → Offline**. Check that **CASH RUN** appears first and **BANK RAID** second. Select **CASH RUN** and confirm **Sperm Bank**, **Street** and **Firm** are available. Only the host can change the selections.
- Report the exact launcher path, checksum result and checks actually performed. If launch approval was withheld, leave the game closed and report startup as unverified. Every friend should open the same combined release before joining a private lobby through Steam. Live multiplayer remains unverified. Earlier gameplay tests sometimes crashed during shutdown.

With removal approval and the game closed, remove only the installed `1.2.0` folder or the extracted portable folder and any shortcut created for it. Preserve `%APPDATA%\Godot\app_userdata\Standard Procedures - Bank Raid` and other game files.
