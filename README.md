# Cash Run Map Pack

**One download brings seven maps to Standard Procedures.** Steal the sealed cash bag on any of them, or play Bank Raid on Sperm Bank.

[**Download the Windows installer**](https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/download/v1.3.0/Cash-Run-Map-Pack-1.3.0-Setup.exe) · [Portable ZIP](https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/download/v1.3.0/Cash-Run-Map-Pack-1.3.0.zip) · [SHA-256 checksums](https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/download/v1.3.0/SHA256SUMS.txt) · [Install with an AI assistant](AI-INSTALL.md)

![Mountainside in Standard Procedures](Intruder%20Maps/Maps/mountainside/thumbnail.png)

## Install once, play all seven maps

Version **1.3.0** requires **Standard Procedures 1.0.6** for Windows x64, Steam build **27543873**. Sign in to Steam and close the game. The pack includes the converted maps, both modes and the launcher. You can play without Intruder, a Workshop subscription, Python, a mod loader or administrator rights.

Choose **one** download. The Windows executables are unsigned. Check your release file against [SHA256SUMS.txt](https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/download/v1.3.0/SHA256SUMS.txt) before running it. Stop if the hash differs or a security warning appears.

- **Installer** — Open `Cash-Run-Map-Pack-1.3.0-Setup.exe`. If needed, browse to the Steam game folder containing `Standard_Procedures.exe`. Choose **Install**, then **Play**. The optional desktop shortcut opens **Play Cash Run.cmd**.
- **Portable ZIP** — Extract all of `Cash-Run-Map-Pack-1.3.0.zip` into a fresh, writable folder outside Steam. Double-click **Play Cash Run.cmd** beside `Play.exe`. GitHub's **Code → Download ZIP** also works after full extraction. Its archive hash differs from the named release ZIP.

Keep the pack together. To play again, use the desktop shortcut or **Play Cash Run.cmd**. The gold **CASH RUN + 7 MAPS** banner above **HOST** confirms the combined pack loaded. Starting the game normally through Steam opens the original game.

## Start a round

1. Choose **Host → Offline** to practice alone. There are no bots.
2. In the lobby, choose **CASH RUN**, then select a map. For the two briefcases, choose **BANK RAID → Sperm Bank**.
3. Start the level, choose a team and hold **Start Round**.

For a private match, everyone should open version 1.3.0 through the same launcher before joining through Steam. The host creates a friends-only modded lobby and chooses the map and mode. Multiplayer across separate Steam accounts remains unverified.

## Cash Run

**SMOG** guards a sealed 2,500P bag. Reposition it during setup or play, keeping both the carrier and the bag in the blue police zone. Crossing the boundary releases the bag and sends it home. Hold until the five-minute timer expires or stop all attackers to win.

**Zelenomash** must steal the bag and carry it back to the gold zone at their own spawn. The living carrier and the bag must both be inside. Throwing the bag across the line or eliminating the police alone earns no capture. A teammate can recover a bag dropped outside the blue zone before it returns after 20 seconds.

Look at **SEALED CASH** and press **E** with a free hand. Press **Q** to drop it or **X** to swap hands. Custom bindings take precedence. Nobody can open the bag, remove money, add cash or stow it. A round win pays 2,500P toward the default 7,500P match target.

## Pick a route

| Map | First route to try |
| --- | --- |
| Mountainside | Raid the lodge. Take the roof winch back up to the bridge. |
| Riverside | Cross the walkway connecting the buildings. |
| Cliffside | Approach the offices along the main floor. |
| Headquarters | Push through the central hall. |
| Tutorial | Practice a short run along the upper gallery. |
| CleanLevel3 | Try a quick round in the compact test arena. |
| Sperm Bank | From the street, enter the main doors and follow the lower corridor to security. Carry the bag back past the barricades. |

On the six built-in Intruder maps, hold **F8** to find nearby ladders and cable stations in view. Stand upright on the marked pad. Press **J** to climb or ride downhill and **K** to winch uphill. Press **J** again to let go. The six maps include 18 ladders and six ziplines.

**Bank Raid on Sperm Bank** starts the raiders on the freeway. Take either briefcase from security or the vault and carry it into the green extraction ring outside. Raiders can also win by eliminating all guards. Hold **F8** for case photos. **J** operates the three downhill ziplines and garage ladder. Hold **K** at a vent to travel.

See the [Intruder map controls and limits](Intruder%20Maps/README.md), [Sperm Bank guide](Sperm%20Bank/README.md) and [Cash Run rules](Cash%20Run/README.md) for more detail.

## Troubleshooting and removal

- **Missing the banner?** Close the game and open **Play Cash Run.cmd** from this pack. The installer places it in `%LOCALAPPDATA%\Standard Procedures Mods\Cash Run Map Pack\1.3.0`. Earlier shortcuts can still open older versions.
- **Checking without starting a match?** Open Command Prompt in the launcher folder and run `".\Play Cash Run.cmd" --prepare-only`. A successful check returns exit code 0 and prepares the separate game copy without launching it.
- **Game folder missing?** Use the command below with your actual Steam game path. The launcher reads the original files and prepares an isolated copy in `Game` beside the command file. Your Steam game files stay unchanged.

```bat
".\Play Cash Run.cmd" --game-dir "D:\SteamLibrary\steamapps\common\Standard Procedures"
```

To uninstall, close the game and remove only the installed `1.3.0` folder or the extracted portable folder, plus the shortcut if present. The `Game` copy is inside that folder. Keep settings and logs in `%APPDATA%\Godot\app_userdata\Standard Procedures - Cash Run Map Pack`.

## Compatibility and credits

Earlier scripted offline checks covered cash deliveries on all seven maps, both Bank Raid briefcases, the 18 ladders and the six downhill and uphill cable routes on the built-in Intruder maps. Some automated sessions crashed on shutdown after the checks. The original game also crashed on exit during comparison tests.

The six Intruder scenes use Standard Procedures movement and weapons. Their doorways are open. Original scripted events, locks, breakable glass, swimming, elevators and tutorial prompts are omitted. Lighting, foliage and materials can differ from the originals.

This unofficial pack includes converted levels and textures with permission. See [credits and asset terms](CREDITS.md) for the original creators, adaptation details and tools.
