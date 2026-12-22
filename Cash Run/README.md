# Cash Run + Sperm Bank 1.2.0

[**Download setup for Windows x64**](https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/download/v1.2.0/Cash-Run-and-Sperm-Bank-1.2.0-Setup.exe) · [Portable ZIP](https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/download/v1.2.0/Cash-Run-and-Sperm-Bank-1.2.0.zip) · [Release files and checksums](https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/tag/v1.2.0) · [AI install guide](AI-INSTALL.md)

**One download includes both mods.** Version 1.2.0 bundles Cash Run, Sperm Bank and Bank Raid. Both GitHub projects offer the same two packages. Choose either setup or portable. GitHub's automatic **Source code** archives omit the converted map assets.

You need **Standard Procedures 1.0.6** on Steam, build **27543873**, on 64-bit Windows. Keep Steam open and close the game. You can play without Intruder, a Workshop subscription, Python or administrator access.

## Install and play

The Windows executables are unsigned. Compare your file's SHA-256 with its entry in [SHA256SUMS.txt](https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/download/v1.2.0/SHA256SUMS.txt). Stop if the checksum differs or you see a security warning.

1. Open **Cash-Run-and-Sperm-Bank-1.2.0-Setup.exe**. If setup needs the game folder, browse to the Steam folder containing `Standard_Procedures.exe`. Let setup validate the game.
2. Choose **Install**, then **Play**. Keep the optional **Cash Run + Sperm Bank** desktop shortcut to launch both mods next time. Without the shortcut, use `%LOCALAPPDATA%\Standard Procedures Mods\Cash Run + Sperm Bank\1.2.0\Play.exe`.
3. Look for the gold **CASH RUN + SPERM BANK** label above **HOST** and version **1.0.6-bankcash1**. Starting the game from your Steam library opens the original game.

**Portable option** — Extract the entire **Cash-Run-and-Sperm-Bank-1.2.0.zip** to a new writable folder outside Steam. Open `Cash Run + Sperm Bank\Play.exe`. It prepares a `Game` folder beside itself. Keep the whole folder together.

## Find the game modes

For solo play, choose **Host → Offline**. In the lobby, choose **CASH RUN** at the top of the game-mode list, then **Sperm Bank**, **Street** or **Firm**. Start the level, choose a team and hold **Start Round**. Choose **BANK RAID** and **Sperm Bank** for the two briefcases. Offline play has no bots.

To play with friends, have everyone open version 1.2.0 through the shortcut or `Play.exe` first. The host creates a friends-only modded lobby and chooses the mode and map. Friends join through Steam. The lobby stays private. Multiplayer across separate Steam accounts remains unverified.

## Sperm Bank route

SMOG guards the bag in security. Zelenomash starts on the street beyond the barricades. Follow the road to the main doors, go up the entrance stairs and take the lower corridor to security. Carry the bag back to your starting point. Bank Raid keeps the freeway start and a separate green extraction ring. See [map controls and Bank Raid rules](https://github.com/ashtonkstehenson-ui/standard-procedures-sperm-bank/blob/v1.2.0/README.md#start-a-raid).

## Rules

| Side | How to win |
| --- | --- |
| SMOG · police | Keep the bag out of enemy spawn until time expires or eliminate all attackers. |
| Zelenomash · attackers | Carry the bag into the gold zone at your own spawn. Both the living carrier and the bag must be inside. Eliminating the cops or throwing the bag over the line does not score. |

Stand close, look at **SEALED CASH**, and press **Interact** with a free hand. The default key is **E**. Use **Q** to drop it and **X** to switch hands. Your existing key bindings take precedence.

- SMOG can reposition the bag during setup and play. Both the carrier and the bag have to stay in the blue zone. Crossing the boundary releases the bag and returns it to its original spot. The cop can keep moving freely.
- The colored lines follow the game's own spawn depot volumes. Blue marks the police guard zone and gold marks the attackers' delivery zone. Objects and walls can cover parts of a line. The game has no separately named dead-zone volume on these maps.
- Attackers can take the bag once play starts. A teammate can recover a dropped bag outside the blue zone. It returns after 20 seconds unattended or if displaced more than 3 meters from its drop point. SMOG cannot pick up a bag outside the zone.
- The whole 2,500P stays inside. Nobody can open, unload, refill or stow the bag. The normal duffel used in other modes is unchanged.
- Defaults are a five-minute live round, 2,500P per win and a 7,500P match target. The lobby can change the timer and match target. Standard team loadouts, kit purchasing and results screens remain. Round earnings and the game's equipment salary are separate from the sealed bag.
- The game disables achievements during Cash Run. Offline play lets you try either team alone. There are no added bots.

## Troubleshooting and removal

- **Missing the gold label?** Close the game. Open the **Cash Run + Sperm Bank** shortcut or the new `Play.exe`. Older launchers and the Steam library entry open different sessions. Only the host can change the mode and map.
- **Game check failed?** Confirm Steam build **27543873** and the folder containing the original game files. A different build or modified game files can prevent startup. Keep the Steam installation intact.
- **Where are my files?** Setup installs to `%LOCALAPPDATA%\Standard Procedures Mods\Cash Run + Sperm Bank\1.2.0`. The `Game` subfolder holds an isolated copy of the game files, about 409 MiB. Portable play keeps the same cache beside `Play.exe`. Both use the existing Bank Raid settings profile at `%APPDATA%\Godot\app_userdata\Standard Procedures - Bank Raid`.
- **Return to the original game** by closing the mod and launching from Steam. To uninstall, close the game, remove just the installed `1.2.0` folder or the extracted portable folder and delete the mod shortcut if present. Keep your settings profile.

## Test coverage and known limits

Previous scripted offline tests covered Street, Firm and a 243 m round trip on Sperm Bank. The attacker reached security, picked up the sealed bag, walked back to the street spawn and earned 2,500P once. Tests also covered all 16 team spawn markers, the setup walls, guard boundary, sealed cash, drops, recovery, round reset and the original Bank Raid start.

Some test sessions crashed on shutdown after the gameplay checks. The unmodified game also crashed on exit during comparison tests. Steam invitations, real player disconnects and live multiplayer between separate accounts remain unverified. See the [gameplay test notes](https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/blob/v1.2.0/Cash%20Run/QA.md).

## Credits

AshManGamingMan designed Cash Run, inspired by Intruder. The [original Sperm Bank map](https://steamcommunity.com/sharedfiles/filedetails/?id=3125601941) is by the Workshop author listed as Bosnian Daniel Hentschel. The converted map assets are included with permission. The original map credits Renafox for vehicle models under [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/). The conversion changes mesh coordinates, texture sizes, materials, lighting and collision.

The mod scripts, Godot scenes, interface, setup tools, tests and documentation were developed with OpenAI Codex (GPT-6). This unofficial release uses your own copy of Standard Procedures and includes no game binaries from it.

## Developer notes

For a standalone source test on Street and Firm, run `Play Cash Run.cmd` in the Cash Run source folder. This older wrapper uses `Launch.ps1` with a process-only PowerShell execution policy override. It checks the five Steam files, prepares `%LOCALAPPDATA%\CashRun\27543873` and uses the regular game profile. This source test shows `1.0.6-cashrun1`. For a custom library, run the following from the same folder in PowerShell with the correct path.

```powershell
& '.\Play Cash Run.cmd' -GameDir 'X:\SteamLibrary\steamapps\common\Standard Procedures'
```

For a combined source test, follow the [map developer notes](https://github.com/ashtonkstehenson-ui/standard-procedures-sperm-bank/blob/v1.2.0/README.md#developer-notes).
