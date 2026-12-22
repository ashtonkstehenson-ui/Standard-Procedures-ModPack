# Cash Run Vent Test

**One download brings seven maps to Standard Procedures.** Steal the sealed cash bag on any of them, or play Bank Raid on Sperm Bank.

[**Download the Windows installer**](https://github.com/ashtonkstehenson-ui/Standard-Procedures-ModPack/releases/download/v1.4.0-vents.1/Cash-Run-Vent-Test-1.4.0-Setup.exe) · [Portable ZIP](https://github.com/ashtonkstehenson-ui/Standard-Procedures-ModPack/releases/download/v1.4.0-vents.1/Cash-Run-Vent-Test-1.4.0.zip) · [SHA-256 checksums](https://github.com/ashtonkstehenson-ui/Standard-Procedures-ModPack/releases/download/v1.4.0-vents.1/SHA256SUMS.txt) · [Install with an AI assistant](AI-INSTALL.md)

![Mountainside in Standard Procedures](Intruder%20Maps/Maps/mountainside/thumbnail.png)

Sign in with an invited GitHub account. This test build keeps its own launcher, game copy and settings. Keep your previous shortcut for [Cash Run Map Pack v1.3.0](https://github.com/ashtonkstehenson-ui/Standard-Procedures-ModPack/releases/tag/v1.3.0) to play with friends still on that version.

## Install once, play all seven maps

Version **1.4.0** requires **Standard Procedures 1.0.6** for Windows x64, Steam build **27543873**. Sign in to Steam and close the game. The pack includes the converted maps, both modes and the launcher. You can play without Intruder, a Workshop subscription, Python, a mod loader or administrator rights.

Choose **one** download. The Windows executables are unsigned. Check your release file against [SHA256SUMS.txt](https://github.com/ashtonkstehenson-ui/Standard-Procedures-ModPack/releases/download/v1.4.0-vents.1/SHA256SUMS.txt) before running it. Stop if the hash differs or a security warning appears.

- **Installer** — Open `Cash-Run-Vent-Test-1.4.0-Setup.exe`. If needed, browse to the Steam game folder containing `Standard_Procedures.exe`. Choose **Install**, then **Play**. The optional desktop shortcut opens **Play Cash Run.cmd**.
- **Portable ZIP** — Extract all of `Cash-Run-Vent-Test-1.4.0.zip` into a fresh, writable folder outside Steam. Double-click **Play Cash Run.cmd** beside `Play.exe`. Choose the named release ZIP. The **Code → Download ZIP** option can retrieve another version and has a different checksum.

Keep the pack together. To play again, use the desktop shortcut or **Play Cash Run.cmd**. The gold **CASH RUN  +  VENT TEST** banner above **HOST** confirms the combined pack loaded. Starting the game normally through Steam opens the original game.

## Start a round

1. Choose **Host → Offline** to practice alone. There are no bots.
2. In the lobby, choose **CASH RUN**, then select a map. For the two briefcases, choose **BANK RAID → Sperm Bank**.
3. Start the level, choose a team and hold **Start Round**.

For a private match, everyone should open version 1.4.0 through the same launcher before joining through Steam. The host creates a friends-only modded lobby and chooses the map and mode. Multiplayer across separate Steam accounts remains unverified.

## Cash Run

**SMOG** guards a sealed 2,500P bag. Reposition it during setup or play, keeping both the carrier and the bag in the blue police zone. Crossing the boundary releases the bag and sends it home. Hold until the five-minute timer expires or stop all attackers to win.

**Zelenomash** wins by carrying the bag into the gold zone at their own spawn or by killing the last SMOG officer while an attacker survives. For delivery, the living carrier and bag must both be inside. Throwing the bag across the line earns nothing. An empty SMOG team in solo practice never triggers a win. A teammate can recover a bag dropped outside the blue zone before it returns after 20 seconds.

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

Hold **F8** and look around for nearby vent openings, ladders and cable stations. Crouch before entering a vent and walk through it using your movement keys. Press **J** at a vertical ladder even while crouched. Stand upright on a cable pad and press **J** to ride downhill or **K** to winch uphill. Press **J** again to let go.

The six built-in Intruder maps have 37 ladders and six cables. Five maps have 33 vent route segments between them. CleanLevel3 has no vents. We removed the original guns, ammunition and gear placed in those six scenes. Standard Procedures kits and player drops still work. Sperm Bank retains its own movement controls and map layout.

**Bank Raid on Sperm Bank** starts the raiders on the freeway. Take either briefcase from security or the vault and carry it into the green extraction ring outside. Raiders can also win by eliminating all guards. Hold **F8** for case photos. **J** operates the three downhill ziplines and garage ladder. Hold **K** at a vent to travel.

See the [Intruder map controls and limits](Intruder%20Maps/README.md), [Sperm Bank guide](Sperm%20Bank/README.md) and [Cash Run rules](Cash%20Run/README.md) for more detail.

## Troubleshooting and removal

- **Missing the banner?** Close the game and open **Play Cash Run.cmd** from this pack. The installer places it in `%LOCALAPPDATA%\Standard Procedures Mods\Cash Run Vent Test\1.4.0`. Earlier shortcuts can still open older versions.
- **Checking without starting a match?** Open Command Prompt in the launcher folder and run `".\Play Cash Run.cmd" --prepare-only`. A successful check returns exit code 0 and prepares the separate game copy without launching it.
- **Game folder missing?** Use the command below with your actual Steam game path. The launcher reads the original files and prepares an isolated copy in `Game` beside the command file. Your Steam game files stay unchanged.

```bat
".\Play Cash Run.cmd" --game-dir "D:\SteamLibrary\steamapps\common\Standard Procedures"
```

To uninstall, close the game and remove only the installed `1.4.0` folder or the extracted portable folder, plus the shortcut if present. The `Game` copy is inside that folder. Keep settings and logs in `%APPDATA%\Godot\app_userdata\Standard Procedures - Cash Run Vent Test`.

## Compatibility and credits

The [movement tests](Intruder%20Maps/TESTS.md) passed all 66 crouch walks and 42 ladder trips on the changed routes. Five [round checks](Cash%20Run/QA.md) covered both win conditions, practice, losing the last attacker and a simultaneous wipe. Tests ran offline. The automated sessions faulted on exit after logging completion.

Before the vent changes, scripted offline checks covered cash deliveries on all seven maps, both Bank Raid briefcases, the 18 ladders and the six downhill and uphill cable routes on the built-in Intruder maps. The original game also crashed on exit during comparison tests.

The six Intruder scenes use Standard Procedures movement and weapons. Their doorways are open. Original scripted events, locks, breakable glass, swimming, elevators and tutorial prompts are omitted. Lighting, foliage and materials can differ from the originals.

This unofficial pack includes converted levels and textures with permission. See [credits and asset terms](CREDITS.md) for the original creators, adaptation details and tools.
