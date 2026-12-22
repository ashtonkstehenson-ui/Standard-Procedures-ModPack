# Install Cash Run Map Pack 1.3.0 with an AI assistant

## Prompt to copy

> Help me install Cash Run Map Pack 1.3.0 for Standard Procedures from https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/tag/v1.3.0. Ask before downloading, installing, closing a running game or launching anything. Check my Steam build and verify the chosen release package against SHA256SUMS.txt. Use one installer for all seven maps unless I prefer the portable ZIP. Leave my original Steam files, mods and settings intact. Stop on a mismatch or security warning. Tell me where Play Cash Run.cmd is and which checks passed.

## Verify the package

1. Confirm Windows x64 and **Standard Procedures 1.0.6** from Steam, app **3585490**, build **27543873**. Check `steamapps\appmanifest_3585490.acf` in the game's library. Keep Steam signed in and close the game with the player's approval.
2. Obtain permission before downloading anything. Use the [setup EXE](https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/download/v1.3.0/Cash-Run-Map-Pack-1.3.0-Setup.exe) or the [portable ZIP](https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/download/v1.3.0/Cash-Run-Map-Pack-1.3.0.zip). Each contains all seven maps, Cash Run and Bank Raid. No additional mod, Workshop subscription, Intruder installation, Python or administrator access is needed.
3. Compare the complete SHA-256 of the selected file with its matching entry in [SHA256SUMS.txt](https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/download/v1.3.0/SHA256SUMS.txt). In PowerShell, replace the example path with the actual downloaded file.

```powershell
Get-FileHash -Algorithm SHA256 -LiteralPath 'C:\Downloads\Cash-Run-Map-Pack-1.3.0-Setup.exe'
```

The Windows executables are unsigned. The checksum verifies file integrity. Leave system protections enabled. Stop on security warnings, unexpected elevation requests or mismatches. GitHub's **Code → Download ZIP** also runs after extraction, but its hash differs from the release ZIP. Use the named release for this checksum check.

## Install one copy

**Setup** — With approval, run `Cash-Run-Map-Pack-1.3.0-Setup.exe`. If needed, browse to the folder containing the original `Standard_Procedures.exe`. Choose **Install** and create the optional desktop shortcut if wanted. It should target `%LOCALAPPDATA%\Standard Procedures Mods\Cash Run Map Pack\1.3.0\Play Cash Run.cmd`. Use **Play** only with launch approval.

**Portable** — Check the ZIP for unsafe paths, duplicate entries and links. With approval, extract the whole archive to a fresh writable folder outside Steam. Use the root **Play Cash Run.cmd** beside `Play.exe`. Keep the extracted layout intact. Do not merge it with an older mod folder.

## Prepare without starting the game

With permission to run the launcher, open **Command Prompt** in the folder containing **Play Cash Run.cmd**. Run these lines separately.

```bat
".\Play Cash Run.cmd" --prepare-only
echo %ERRORLEVEL%
```

Require exit code **0** and confirm that the launcher prepared an isolated `Game` folder beside the command file. This verifies preparation only. It does not establish that a map loaded.

If Steam detection fails, substitute the player's actual game folder and repeat the check. The `--game-dir` option supplies the original game as a read-only source. Keep the mod pack and the Steam game in separate folders.

```bat
".\Play Cash Run.cmd" --prepare-only --game-dir "D:\SteamLibrary\steamapps\common\Standard Procedures"
```

Report any other error exactly. Preserve existing files and avoid bypassing checks or deleting unknown cache contents.

## Verify play and report

With launch approval, open the new shortcut or double-click **Play Cash Run.cmd**. For a custom Steam path, repeat the working command without `--prepare-only`.

- Check for **CASH RUN + 7 MAPS** above **HOST**. Launching from the Steam library opens the original game.
- Choose **Host → Offline → CASH RUN**. Confirm Mountainside, Riverside, Cliffside, Headquarters, Tutorial, CleanLevel3 and Sperm Bank are available. Check that **BANK RAID** can be selected with **Sperm Bank**. Only the host controls the selections.
- Report the exact command-file path, hash result, preparation status and in-game checks actually completed. If launch permission was withheld, leave the game closed and report startup as unverified.

Every friend should open the same release before joining a private lobby through Steam. Live multiplayer remains unverified. Some earlier automated tests crashed during shutdown.

For removal, get approval and close the game. Remove only the installed `1.3.0` folder or extracted portable folder, including its dedicated `Game` copy, and the matching shortcut. Preserve `%APPDATA%\Godot\app_userdata\Standard Procedures - Cash Run Map Pack`.
