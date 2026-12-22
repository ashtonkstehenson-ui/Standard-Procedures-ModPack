# Cash Run

A private, two-team game mode for **Standard Procedures 1.0.6** on Windows, Steam build **27543873**. Version 1.1.0 supports **Sperm Bank** through the combined launcher, plus **Street** and **Firm**.

## Sperm Bank

Use [Sperm-Bank-1.1.0.zip](https://github.com/ashtonkstehenson-ui/standard-procedures-sperm-bank/releases/tag/v1.1.0) for this map. The combined ZIP includes the matching Cash Run scripts. Follow [the map setup instructions](https://github.com/ashtonkstehenson-ui/standard-procedures-sperm-bank/blob/v1.1.0/README.md) to prepare your own Workshop map or copy an existing verified Sperm Bank 1.0.0 `Local` folder into the fresh map folder.

Run **Play Cash Run on Sperm Bank.cmd** and check for **1.0.6-bankcash1**. Choose **Host → Offline → CASH RUN → Sperm Bank**, or have all friends use that same launcher for a private lobby. SMOG guards the bag in security. Attackers start on the street beyond the barricades and carry the bag back there. Bank Raid keeps its separate freeway start.

## Start a standalone game on Street or Firm

1. Everyone needs the same Cash Run folder, their own game and Steam running. Extract the whole ZIP to a writable location and close Standard Procedures.
2. Double-click **Play Cash Run.cmd**. The menu should show **1.0.6-cashrun1**. No separate loader, editor, administrator account or software download is needed.
3. Use **Host** and start a friends-only modded lobby or choose the offline option. In the lobby, select **CASH RUN** first, then pick **Street** or **Firm** and start. Choose teams and hold **Start Round**.
4. Friends should open their own Cash Run launcher first, then join the host through Steam. The game uses its normal version check to separate Cash Run from stock sessions. Running the game directly from the Steam library opens the regular game.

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

## Files and compatibility

The launcher checks the five original game files and copies them locally to `%LOCALAPPDATA%\CashRun\27543873` on first use, about 409 MiB. It writes a Godot override there that loads the scripts from this folder. Keep the extracted mod files together. It never writes to the Steam installation. Normal game settings and controls use the usual game profile.

For a library the launcher cannot locate, run the following in the extracted folder, changing the path as needed.

```powershell
& '.\Play Cash Run.cmd' -GameDir 'D:\Steam\steamapps\common\Standard Procedures'
```

A different game build, modified game files, or an unexpected file in the cache may stop startup. Keep the original Steam files intact. To stop using the mod, launch normally from Steam. With the game closed, you can remove the Cash Run folder and its separate cache to reclaim space.

**Test status** — Scripted offline play passed the core objectives on both maps. A live match between separate Steam accounts has not been verified. On this machine the test process could crash during shutdown after leaving the match. The same exit issue occurred in a stock Team Deathmatch control without Cash Run. See QA.md for details.

Unofficial, built with OpenAI Codex. All game scenes and models are loaded from your own installation. This package contains the mod source and launcher only.
