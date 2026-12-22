# Cash Run + Sperm Bank for Standard Procedures

**One sealed bag. Five minutes. Get it home.**

SMOG can hide the 2,500P bag anywhere inside the blue police depot. Zelenomash has to steal it and carry it back to the gold zone at spawn. Even with every cop down, the attackers still have to make the run.

[**Download setup for Windows x64**](https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/download/v1.2.0/Cash-Run-and-Sperm-Bank-1.2.0-Setup.exe) · [Portable ZIP](https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/download/v1.2.0/Cash-Run-and-Sperm-Bank-1.2.0.zip) · [Release files and checksums](https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/tag/v1.2.0) · [AI install guide](AI-INSTALL.md)

**One download includes both mods.** Version 1.2.0 bundles Cash Run, Sperm Bank and Bank Raid. Both GitHub projects offer the same two packages. Choose either setup or portable. GitHub's automatic **Source code** archives omit the converted map assets.

You need **Standard Procedures 1.0.6** on Steam, build **27543873**, on 64-bit Windows. Keep Steam open and close the game. You can play without Intruder, a Workshop subscription, Python or administrator access.

![The sealed cash bag and blue boundary on Street](images/01-Sealed-Cash.jpg)

## Install and play

The Windows executables are unsigned. Compare your file's SHA-256 with its entry in [SHA256SUMS.txt](https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/download/v1.2.0/SHA256SUMS.txt). Stop if the checksum differs or you see a security warning.

1. Open **Cash-Run-and-Sperm-Bank-1.2.0-Setup.exe**. If setup needs the game folder, browse to the Steam folder containing `Standard_Procedures.exe`. Let setup validate the game.
2. Choose **Install**, then **Play**. Keep the optional **Cash Run + Sperm Bank** desktop shortcut to launch both mods next time. Without the shortcut, use `%LOCALAPPDATA%\Standard Procedures Mods\Cash Run + Sperm Bank\1.2.0\Play.exe`.
3. Look for the gold **CASH RUN + SPERM BANK** label above **HOST** and version **1.0.6-bankcash1**. Starting the game from your Steam library opens the original game.

**Portable option** — Extract the entire **Cash-Run-and-Sperm-Bank-1.2.0.zip** to a new writable folder outside Steam. Open `Cash Run + Sperm Bank\Play.exe`. It prepares a `Game` folder beside itself. Keep the whole folder together.

## Find the game modes

For solo play, choose **Host → Offline**. In the lobby, choose **CASH RUN** at the top of the game-mode list, then **Sperm Bank**, **Street** or **Firm**. Start the level, choose a team and hold **Start Round**. Choose **BANK RAID** and **Sperm Bank** for the two briefcases. Offline play has no bots.

To play with friends, have everyone open version 1.2.0 through the shortcut or `Play.exe` first. The host creates a friends-only modded lobby and chooses the mode and map. Friends join through Steam. The lobby stays private. Multiplayer across separate Steam accounts remains unverified.

On Sperm Bank, SMOG guards the bag in security. Zelenomash starts on the street past the barricades so a carrier can walk all the way home. Bank Raid keeps its original freeway start and three downhill ziplines. See [map controls and Bank Raid rules](https://github.com/ashtonkstehenson-ui/standard-procedures-sperm-bank/blob/v1.2.0/README.md#start-a-raid) or the [full Cash Run rules](Cash%20Run/README.md#rules).

## How to win

| SMOG · blue | Zelenomash · gold |
| --- | --- |
| ![A guard carrying the bag inside the police boundary](images/02-Police-Boundary.jpg) | ![An attacker returning to the gold spawn with the bag](images/04-Carrying-the-Bag.jpg) |
| Keep the bag away from extraction until the timer expires, or eliminate the attackers. Crossing the blue line with the bag releases it and returns it to its original spot. | Both the living carrier and the bag have to enter the gold zone. Throwing the bag across the line earns nothing. Recover a dropped bag outside the blue zone within 20 seconds. |

Stand close with a free hand and look at **SEALED CASH**. Press **E** to pick up, **Q** to drop and **X** to change hands. Custom controls still apply. Nobody can open the bag, remove money, add cash or stow it. The game uses the existing depot boundaries on each map. Each round pays 2,500P toward the default 7,500P match target.

| Attacker briefing on Firm | Extraction point on Firm |
| --- | --- |
| ![The round briefing explains how to steal and return the bag](images/03-Attacker-Briefing.jpg) | ![Gold lines mark the extraction zone in the office](images/05-Gold-Spawn.jpg) |

## Troubleshooting and removal

- **Missing the gold label?** Close the game. Open the **Cash Run + Sperm Bank** shortcut or the new `Play.exe`. Older launchers and the Steam library entry open different sessions. Only the host can change the mode and map.
- **Game check failed?** Confirm Steam build **27543873** and the folder containing the original game files. A different build or modified game files can prevent startup. Keep the Steam installation intact.
- **Where are my files?** Setup installs to `%LOCALAPPDATA%\Standard Procedures Mods\Cash Run + Sperm Bank\1.2.0`. The `Game` subfolder holds an isolated copy of the game files, about 409 MiB. Portable play keeps the same cache beside `Play.exe`. Both use the existing Bank Raid settings profile at `%APPDATA%\Godot\app_userdata\Standard Procedures - Bank Raid`.
- **Return to the original game** by closing the mod and launching from Steam. To uninstall, close the game, remove just the installed `1.2.0` folder or the extracted portable folder and delete the mod shortcut if present. Keep your settings profile.

## Test coverage and known limits

Previous scripted offline tests covered Street, Firm and a 243 m round trip on Sperm Bank. The attacker reached security, picked up the sealed bag, walked back to the street spawn and earned 2,500P once. Tests also covered all 16 team spawn markers, the setup walls, guard boundary, sealed cash, drops, recovery, round reset and the original Bank Raid start.

Some test sessions crashed on shutdown after the gameplay checks. The unmodified game also crashed on exit during comparison tests. Steam invitations, real player disconnects and live multiplayer between separate accounts remain unverified. See the [gameplay test notes](https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/blob/v1.2.0/Cash%20Run/QA.md).

Nexus quarantined the earlier 1.0 ZIP on upload and a review was requested. The 1.2.0 release uses different files.

## Credits

AshManGamingMan designed Cash Run, inspired by Intruder. The [original Sperm Bank map](https://steamcommunity.com/sharedfiles/filedetails/?id=3125601941) is by the Workshop author listed as Bosnian Daniel Hentschel. The converted map assets are included with permission. The original map credits Renafox for vehicle models under [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/). The conversion changes mesh coordinates, texture sizes, materials, lighting and collision.

The mod scripts, Godot scenes, interface, setup tools, tests and documentation were developed with OpenAI Codex (GPT-6). This unofficial release uses your own copy of Standard Procedures and includes no game binaries from it.

The screenshots above come from scripted offline play. For development, see the [Cash Run source and launcher notes](Cash%20Run/README.md#developer-notes).
