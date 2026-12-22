# Cash Run for Standard Procedures

**One sealed bag. Five minutes. Get it home.**

SMOG can hide the 2,500P bag anywhere inside the blue police depot. Zelenomash has to steal it and carry it back to the gold zone at spawn. Even with every cop down, the attackers still have to make the run.

**Windows · Steam 1.0.6 · Build 27543873 · Street, Firm and Sperm Bank · Multiplayer beta**

[**Release and download**](https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/tag/v1.1.0) · [Install with an AI assistant](AI-INSTALL.md) · [Full rules and troubleshooting](Cash%20Run/README.md) · [Test notes](Cash%20Run/QA.md)

![The sealed cash bag and blue boundary on Street](images/01-Sealed-Cash.jpg)

> [!IMPORTANT]
> Nexus quarantined the previous 1.0 ZIP at upload and a review was requested. Version 1.1.0 has different contents. The ZIP includes a Windows command file and PowerShell launcher. Review [the command file](Cash%20Run/Play%20Cash%20Run.cmd) and [the PowerShell script](Cash%20Run/Launch.ps1) before running them. Stop if your security software warns you.

## Play Cash Run on Sperm Bank

Choose [**Sperm-Bank-1.1.0.zip**](https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/tag/v1.1.0) under Assets. This single download includes the mode and map converter. The map artwork comes from your own Workshop subscription. Existing Sperm Bank 1.0.0 players can copy their verified `Local` folder beside the new `Launch.ps1` and skip conversion. See [map preparation](https://github.com/ashtonkstehenson-ui/standard-procedures-sperm-bank/blob/v1.1.0/README.md) and the [combined AI guide](https://github.com/ashtonkstehenson-ui/standard-procedures-sperm-bank/blob/v1.1.0/AI-INSTALL.md).

Run **Play Cash Run on Sperm Bank.cmd**. Check for **1.0.6-bankcash1**, then choose **Host → Offline → CASH RUN → Sperm Bank**. Every player in a friends-only lobby needs that same launcher. SMOG guards the bag in security. Zelenomash starts on the street past the barricades, so a carrier can walk all the way home. Bank Raid retains its original freeway start. The combined lobby also offers Street and Firm.

This route passed a 243 m scripted offline round trip with a sealed bag and a single 2,500P payout. See [test coverage](Cash%20Run/QA.md). Live multiplayer is unverified and the shutdown issue remains.

## Standalone play on Street and Firm

1. Check that you own **Standard Procedures** on Steam for Windows, build **27543873**. Close the game and leave Steam running.
2. In [release v1.0](https://github.com/ashtonkstehenson-ui/standard-procedures-cash-run/releases/tag/v1.1.0), find **Assets** and choose **Cash-Run-1.1.0.zip**. Compare the file against its entry in [SHA256SUMS](SHA256SUMS). The automatic source archives have different contents.
3. Extract the full `Cash Run` folder to a new location outside Steam. Keep `mod`, `Launch.ps1` and `Play Cash Run.cmd` together. No administrator rights, extra loader or mod manager are required.
4. Double-click **Play Cash Run.cmd**. Look for **1.0.6-cashrun1** in the menu. Choose **Host**, then a friends-only modded lobby or offline play. Select **CASH RUN**, choose **Street** or **Firm**, pick a team and hold **Start Round**.
5. Friends should run the same release through their own launcher before joining through Steam. Offline play lets you try both roles on your own. It adds no bots.

## How to win

| SMOG · blue | Zelenomash · gold |
| --- | --- |
| ![A guard carrying the bag inside the police boundary](images/02-Police-Boundary.jpg) | ![An attacker returning to the gold spawn with the bag](images/04-Carrying-the-Bag.jpg) |
| Keep the bag away from extraction until the timer expires, or eliminate the attackers. Crossing the blue line with the bag releases it and returns it to its original spot. | Both the living carrier and the bag have to enter the gold zone. Throwing the bag across the line earns nothing. Recover a dropped bag outside the blue zone within 20 seconds. |

Stand close with a free hand and look at **SEALED CASH**. Press **E** to pick up, **Q** to drop and **X** to change hands. Custom controls still apply. Nobody can open the bag, remove money, add cash or stow it. The game uses the existing depot boundaries on each map. Each round pays 2,500P toward the default 7,500P match target.

| Attacker briefing on Firm | Extraction point on Firm |
| --- | --- |
| ![The round briefing explains how to steal and return the bag](images/03-Attacker-Briefing.jpg) | ![Gold lines mark the extraction zone in the office](images/05-Gold-Spawn.jpg) |

## What the launcher does

The launcher verifies five files from the supported Steam build and copies them into `%LOCALAPPDATA%\CashRun\27543873` (about 409 MiB). A Godot override there loads the mod from your extracted folder. The command file uses a PowerShell execution policy override for that process only. It leaves system policy and the Steam installation unchanged. The game uses your existing settings and controls. Cash Run disables achievements.

Launch through Steam to play the original game. To remove Cash Run, close the game and remove the extracted mod folder and its build-specific cache after checking their paths. Keep your game profile.

## Test coverage and credits

Scripted offline tests exercised both maps. A live match across separate Steam accounts, invitations and real player disconnects remain unverified. The game sometimes crashed on exit after leaving a test session. A stock Team Deathmatch comparison also crashed on exit. See [QA.md](Cash%20Run/QA.md) before hosting.

AshManGamingMan designed the mode and rules, inspired by Intruder. OpenAI Codex (GPT-6) generated the scripts, Godot scenes, interface text, tests and documentation. Screenshots are from scripted offline play. This unofficial mod loads the game's original assets from your own installation. The source is in [Cash Run](Cash%20Run). No build step is required.
