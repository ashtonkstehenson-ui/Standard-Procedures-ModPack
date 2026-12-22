# Install Cash Run Map Pack 1.11.1 with an AI assistant

## Prompt to copy

> Help me install Cash Run Map Pack 1.11.1 for Standard Procedures from my supplied package. Ask before downloading, installing, closing a running game or launching anything. Check my Steam build and verify the chosen release package against SHA256SUMS.txt. Use one installer for all seven maps unless I prefer the portable ZIP. Leave my original Steam files, mods and settings intact. Stop on a mismatch or security warning. Tell me where Play Cash Run.cmd is and which checks passed.

## Verify the package

For an upgrade from 1.11.0 or earlier, keep the old copy separate and launch the new folder's **Play Cash Run.cmd**. Avoid copying an older `Game` folder into 1.11.1. The launcher will prepare its own copy from Steam. The shared settings profile retains the name `Standard Procedures - Cash Run Map Pack 1.7` by design.

Invited friends can sign in to the [private 1.11.1 release](https://github.com/ashtonkstehenson-ui/Standard-Procedures-ModPack/releases/tag/v1.11.1) and choose the named setup EXE or portable ZIP under Assets. GitHub’s automatic source archives are for development.

1. Confirm Windows x64 and **Standard Procedures 1.0.7** from Steam, app **3585490**, build **27607833**. Check `steamapps\appmanifest_3585490.acf` in the game's library. Keep Steam signed in and close the game with the player's approval.
2. Obtain permission before downloading anything. Use the supplied Cash-Run-Map-Pack-1.11.1-Setup.exe or Cash-Run-Map-Pack-1.11.1.zip. Each contains Field Kit, Double Stitch, the seven community maps, Defusal, Gun Game, Cash Run and Bank Raid. No additional mod, Workshop subscription, Intruder installation, Python or administrator access is needed.
3. Compare the complete SHA-256 of the selected file with its matching entry in the supplied SHA256SUMS.txt. In PowerShell, replace the example path with the actual downloaded file.

```powershell
Get-FileHash -Algorithm SHA256 -LiteralPath 'C:\Downloads\Cash-Run-Map-Pack-1.11.1-Setup.exe'
```

The Windows executables are unsigned. The checksum verifies file integrity. Leave system protections enabled. Stop on security warnings, unexpected elevation requests or mismatches. Use the supplied 1.11.1 package and matching checksums. This version uses the same outfit and settings profile as 1.7.

## Install one copy

**Setup** — With approval, run `Cash-Run-Map-Pack-1.11.1-Setup.exe`. If needed, browse to the folder containing the original `Standard_Procedures.exe`. Choose **Install** and create the optional desktop shortcut if wanted. It should target `%LOCALAPPDATA%\Standard Procedures Mods\Cash Run Map Pack\1.11.1\Play Cash Run.cmd`. Use **Play** only with launch approval.

**Portable** — Check the ZIP for unsafe paths, duplicate entries and links. With approval, extract the whole archive to a fresh writable folder outside Steam. Use the root **Play Cash Run.cmd** beside `Play.exe`. Keep the extracted layout intact. Do not merge it with an older mod folder.

Setup lists all file destinations. Use **Details & removal** to review them or **File locations.cmd** in the installed pack to see the paths later. This view runs without launching the game.

## Prepare without opening a playable session

The first preparation runs the local copy briefly in headless mode to enable the wardrobe. Allow for this when requesting launch approval. Later checks verify the prepared files.

With permission to run the launcher, open **Command Prompt** in the folder containing **Play Cash Run.cmd**. Run these lines separately.

```bat
".\Play Cash Run.cmd" --prepare-only
echo %ERRORLEVEL%
```

Require exit code **0** and confirm that the launcher prepared an isolated `Game` folder beside the command file. Confirm that `Game\override.cfg` starts with `; Cash Run Map Pack 1.11.1`. In that file, check that `[input_devices]` has `compatibility/windows/disable_raw_event_bulk_processing=true`. The `[autoload]` section should list BankRaid, CashRun, MapPack, GameModes, DoubleStitch and FieldKit in that order. Check that the last entry points to the extracted `Field Kit/Armory/register.gd`. No second launcher is needed. Leave the Steam copy and any older helper utility untouched. This verifies preparation only. It does not establish that a map loaded.

If Steam detection fails, substitute the player's actual game folder and repeat the check. The `--game-dir` option supplies the original game as a read-only source. Keep the mod pack and the Steam game in separate folders.

```bat
".\Play Cash Run.cmd" --prepare-only --game-dir "D:\SteamLibrary\steamapps\common\Standard Procedures"
```

Report any other error exactly. Preserve existing files and avoid bypassing checks or deleting unknown cache contents.

## Verify play and report

With launch approval, open the new shortcut or double-click **Play Cash Run.cmd**. For a custom Steam path, repeat the working command without `--prepare-only`.

- Check for **CASH RUN / 4 MODES / 7 MAPS / DOUBLE STITCH / FIELD KIT** above **HOST**. Launching from the Steam library opens the original game.
- In **Customize**, confirm that both teams have four pages per row and the Quick outfits list. Check for **Incognito** under **Accessory → Silly**, choice 14 on Zelenomash or 31 on SMOG. Apply a selection only if requested.
- Choose **Host → Offline**. Try **DEFUSAL**, **GUN GAME** and **CASH RUN** in turn. Confirm Mountainside, Riverside, Cliffside, Headquarters, Tutorial, CleanLevel3 and Sperm Bank are available. Check that **BANK RAID** can be selected with **Sperm Bank**. Only the host controls the selections.
- Check that the prepared `Game/override.cfg` begins with `; Cash Run Map Pack 1.11.1`. The title screen shows `1.0.7-cr7maps1111`. Use 1.11.1 on every client. In an offline Cash Run round with normal buying rules, press **B** during setup. Check that **Kits** shows Patrol and Field Medic as free and **Armory → Weapons** has four pages. Verify Regent .50, Vortex 9, Falcon DMR and Shadowclaw on the Premium page. With default settings Gun Game begins with a PM, then issues a Rook 9 after the first credited kill. The HUD should show 25 stages.
- To check the weapons update, choose Defusal and open **F6 → Player Rules**. Verify a default buy time of 60 seconds. Choose 300 seconds, apply it and start the match. Check **B → Armory → Weapons → page 4** for the 250 P Shadowclaw. Buy it with sufficient cash and check for a loaded weapon and spare six-bolt cassette.
- In Freeplay, hold **backtick** below Esc and search **Regent**. Check that left-click spawns a loaded pistol and right-click gives its matching seven-round magazine. The shop-only crossbow stays hidden here.
- For an optional night test, choose Cash Run in the offline lobby. Set **F6 → Player Rules → Lighting → Night → Apply**. During setup choose the free **Field Medic** kit, then buy goggles for 125 P under [Armory → Night](images/Night-Armory.png). Close the shop and hold the Hush 20. Aim to check the flashlight. Cycle **L** through On, Off and Auto. Press **N** twice and confirm the view brightens in green, then returns to normal. Restore the previous lighting setting after the test.
- In an offline lobby select **Gun Game** and open **Match Rules** or press **F6**. Confirm that Marathon previews 50 stages and that **Player Rules** offers the match clock. Use **Cancel** to leave existing settings alone. Do not overwrite the player's saved presets. Other modes should show controls for player settings and, where applicable, objectives.
- Report the exact command-file path, hash result, preparation status and in-game checks actually completed. If launch permission was withheld, leave the game closed and report startup as unverified.

- In offline Gun Game, check for one bandage on spawn. Hit **X**, empty the starting PM and confirm the replacement comes back on that side. Shoot the practice target for a second bandage. Check that pressing **4** when prompted draws it into the free hand. After a death, confirm the next life begins with one bandage.

Every friend should open the same release before joining a private lobby through Steam. Live multiplayer remains unverified. This release includes the 1.9.1 item preview cleanup for shutdown.

For removal, get approval and close the game. Remove only the installed `1.11.1` folder or extracted portable folder, including its dedicated `Game` copy, and the matching shortcut. Preserve `%APPDATA%\Godot\app_userdata\Standard Procedures - Cash Run Map Pack 1.7`.
