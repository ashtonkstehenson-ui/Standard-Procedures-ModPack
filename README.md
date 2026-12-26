# Standard Procedures ModPack 1.14.2

**Already installed?** Update Standard Procedures in Steam first. Close the game, open your existing launcher and choose **Check Now → Update**. Everyone in the lobby needs **1.14.2**, including the host.

## Install with the launcher (recommended)

**[Download Cash-Run-Launcher.exe](https://github.com/hoecakes/Standard-Procedures-ModPack/releases/download/v1.14.2/Cash-Run-Launcher.exe)** · [Checksums](https://github.com/hoecakes/Standard-Procedures-ModPack/releases/download/v1.14.2/SHA256SUMS.txt)

1. Sign in to Steam and close the game. You need Standard Procedures **1.0.8** on Windows x64, Steam build **27664263**.
2. Open **Cash-Run-Launcher.exe**. Stay on **Play**. If the game isn't found, select **Locate Game** and choose `Standard_Procedures.exe` in Steam.
3. Choose **Install**, confirm the download size and wait for **Ready to play**. Then press **Play**. Use the desktop shortcut or reopen the launcher next time.

**Already on 1.13.0 or 1.13.1?** Run the small launcher above once. It finds standard installations automatically. For a portable copy, click **Find my pack** and select the old folder’s **Play.exe**. Check the number of reused files, then choose **Update**. Keep the old folder until the new one works. If you deleted it, choose **Install** for a fresh copy.

## Manual install

1. [Download the portable ZIP](https://github.com/hoecakes/Standard-Procedures-ModPack/releases/download/v1.14.2/Cash-Run-Map-Pack-1.14.2.zip). Use **Extract All** into a new writable folder outside Steam. Keep every subfolder.
2. Start Steam, close the game and open **Play Cash Run.cmd** or **Play.exe** inside the extracted **Cash Run Map Pack** folder.
3. Choose **Play**. First launch prepares a private game copy. Look for **13 MAPS** above **HOST** in the game.

For an offline install, [download the full setup EXE](https://github.com/hoecakes/Standard-Procedures-ModPack/releases/download/v1.14.2/Cash-Run-Map-Pack-1.14.2-Setup.exe) and choose **Install**, then **Play**. GitHub’s **Code → Download ZIP** also works after complete extraction. Keep `installer/scenes` so four large maps can be restored locally. No extra loader or Workshop subscription is required.

![Dark launcher with the Play tab and duck-uniform officer](https://raw.githubusercontent.com/hoecakes/Standard-Procedures-ModPack/v1.14.2/images/Launcher.png)

## Updates

The launcher checks GitHub on startup. By default it asks before downloading game files. Choose **Settings → Always update when the launcher opens** to opt in to automatic updates for an existing copy. **Check Now** refreshes the offer. You can use **Play Current** to skip an offer or play from installed files if the check fails.

An update verifies a signed file list, copies matching files locally and fetches changed or missing parts of the ZIP. If partial downloads fail, the launcher stops and keeps the previous installation. A new release takes its own folder and uses the same Workshop profile. Older update-aware shortcuts follow the last verified update. To open a specific older copy without forwarding or automatic installation, run `Play Cash Run.cmd --current` inside its folder.

Setup leaves the Steam game files alone. The first launch briefly runs a private copy without a window to prepare outfits. No service runs after you quit. See the [installation checklist](AI-INSTALL.md).

## Changes in 1.14.2

This release supports Standard Procedures **1.0.8** for Windows (Steam build **27664263**). The launcher checks the new game files and prepares Double Stitch in a separate copy. The update keeps your Workshop profile, settings and outfits. Use **1.0.8-cr13maps1142** to check that everyone is running the same version.

## Changes in 1.14.1

* **Survivor weapons** now use a permanent slot on the new character when the round resets. This keeps the weapon attached while other players’ outfits load. Use the hotbar or drag the item to either hand.
* **Gun shake** at the edge of a spawn area is fixed. The temporary setup barrier still stops players. Held weapons no longer bounce against it.
* **Sights** on Field Kit weapons line up with the aim marker. The Pike LR keeps a steadier magnified view when moving and firing. Normal recoil, spread and damage still apply.
* **Remove attachments** during setup with **B → Armory**. Choose your weapon with **Fit to**, select a fitted part and press **Remove part**. You can then buy a different part for that slot. There are no refunds.
* **Stuck against scenery?** During an active round, stop moving and hold **F7 for 1.25 seconds**. Release grabbed objects and objectives first. Close menus and stay crouched in low spaces. The host checks for a nearby obstruction and clear floor, then moves you a short step if safe. Successful uses have a 15-second cooldown. This cannot rescue every terrain snag.

## What's included

**Survive the round and keep your gear.** In Arena, Defusal, Cash Run, Bank Raid, Hostage and Team Deathmatch, stay on the same team to bring your weapons, attachments, remaining ammo and unused supplies into the next buying period. Winning a 1v1 pays at least **200 P**. Larger payouts and team scores stay the same.

Press **B → Ammo** to buy spares for guns you carry. Choose one free kit per round and buy more kits while you have cash and space. Field Kit also has a redesigned shop, updated models for all 15 firearms and 21 original shot sounds including the crossbow and suppressed variants.

**Startup** skips the intro after the game warms up its effects. The game starts at half your saved master level. You can turn it back up in Settings. Existing profiles and the first-run prompt are preserved.

**Workshop edition** brings Phil’s Tower, Phil’s Saloon, Phil’s House, Professional, Train Heist and Phil’s Gas to the top of the map list. Use **Host → Offline** to try them. The six maps have sites for Defusal, phone locations for VIP and team and scattered starts. New players prefer cover from live enemy sightlines. A full lobby can still exhaust the available cover.

- **Hold F8** to see nearby routes. Crouch to walk into a duct. **J** climbs or descends a ladder and rides a cable. **K** operates the return winch.
- Aim at a handle, terminal or switch and use your **Grab** binding. Hold it for locked controls. Watch for a nearby prompt on each side of a door. Shoot glass to break it.
- **Tower** has shaft landings on each floor, security terminals and camera views. Upper shaft keypads are restricted to SMOG in team matches. Try the terminals to unlock another route.
- **Saloon** has destructible shutters, a working bell and piano, and a freight stop. In Bank Raid a second extraction opens at the station in the final 35 seconds. Cash Run still requires delivery at your spawn.
- **House** has five blast-door groups. SMOG works the controls inside. The attackers can override one group per round from the van.
- **Professional** has keypad notes, sliding panels, an exterior climb, two cable crossings with winch returns and a vertical climb.
- **Train Heist** has sliding doors, carriage crossings and a roof route. Crouch before the overhead sign passes.
- **Gas** has culverts and ducts, four manholes, a roof hatch, a vehicle lift and tablet controls. In team modes SMOG can secure one entrance, and attackers can open manholes and bypass the selected lock.

Use the Standard Procedures objectives, equipment and round rules. Intruder-specific objectives, scripted secrets, original weapon pickups and all cosmetic events are outside the tested interactions.

**Steam 1.0.8 compatibility** • Use this release with Windows build **27664263**. Install 1.14.2 in its own folder or extract the ZIP to a fresh folder. Start **Play Cash Run.cmd** from that folder. Shortcuts created before the online launcher still open the previous version. Everyone joining a lobby needs **1.0.8-cr13maps1142**.

In Freeplay, search **RPK** or **Saiga** and right-click the gun to spawn its magazine. These use the game's native loadouts. The 25-stage Gun Game rotation and Field Kit attachment list are unchanged.

**Weapons update** • Each Field Kit firearm now has its own shot sound and matching ammunition. The Regent .50 kicks hard enough to leave your hand on the fourth rapid shot. Space shots at least 0.4 seconds apart to hold on.

- Press **B → Armory → Weapons → page 4** to buy the **Shadowclaw** repeating crossbow for **250 P**. It comes with two six-bolt cassettes and is exclusive to the shop.
- Shopping now lasts **60 seconds** by default. Hosts can choose **F6 → Player Rules → Buy time → Apply** before starting a match. Select up to **300 seconds**, or **Map** for the original duration.
- In **Freeplay**, hold the **backtick** key (usually below Esc) for the item menu. Search for a gun or caliber. Click a gun for a loaded weapon or right-click for its ammo. Search **attachment** and click a part to fit it to a held gun. Kits and night gear are available here too.

**Night gear** is available to both teams. Press **B → Armory → Night** during setup. **N** lowers or raises night vision goggles. **L** cycles the flashlight on a held weapon.

**Gun Game** gives you one bandage per life and another for each credited kill. Swap hands with **X** and your weapon stays on the chosen side through reloads, unlimited resupplies and weapon upgrades.

**New in 1.9.0** — Select a mode in the lobby and press **F6** to [edit match rules](#match-rules-host). Build your own Gun Game order, choose from nine presets or play up to 100 stages.

**Field Kit** brings 15 firearms, a crossbow, a knife, a baton, 12 modeled attachments and 10 starting kits to the pre-round shop. Press **B** during setup, then choose **Kits** or **Armory**.

The same launcher includes Double Stitch’s 127 extra wearable choices, Defusal, Gun Game, Cash Run, Bank Raid, all 13 community maps and the Windows mouse fix.

![Mountainside in Standard Procedures](Intruder%20Maps/Maps/mountainside/thumbnail.png)

## Where the files go

Select **Settings → File Locations** to view or copy them. Later, open **File locations.cmd** from the pack folder, even with Steam closed.

* The default install is `%LOCALAPPDATA%\Standard Procedures Mods\Cash Run Map Pack\1.14.2`. A portable copy lives where you extract it and keeps updates in its own `Updates` subfolder. Allow 3 GiB per playable copy and extra space for the archive and temporary files.
* The game keeps outfit choices, settings, logs and cached shaders in `%APPDATA%\Godot\app_userdata\Standard Procedures - Cash Run Map Pack 1.13 Workshop`. The first-run helper may also leave settings in `%APPDATA%\Godot\app_userdata\SP Double Stitch Builder`.
* The installer can create a versioned desktop shortcut. You can remove the download after installation. The pack stays on disk when closed and needs no background service. Keep the settings folders to preserve your outfits and preferences.

## Pick your kit

Start any mode with normal buying rules, including Arena. While the setup timer is running, press **B** for the buy menu.

- **[Ammo](images/Field-Kit-Ammo.png)** lists compatible spares with the price, capacity and how many you carry. One purchase supplies one spare.
- **Kits** offers Patrol and Field Medic for free. Trooper and Ranger come with sights and extra handling upgrades. **More Kits** adds six specialist choices.
- **Armory → Weapons** has four pages, including the Talon knife and Cobalt baton on page three. Every gun arrives loaded with a spare.
- **Sights, Handling and Barrel** show prices, compatibility and stat changes. Use the arrows next to **Fit to** to switch guns. Drag a preview to rotate it.
- Gun Game issues all 15 Field Kit firearms alongside the 10 original guns. Buying stays disabled. Melee Kits, Free Market Kits and briefing-only rounds keep their original rules. Skipping kit selection in Bank Raid preserves the team’s mission equipment.

### Play a night round

Choose Cash Run, Bank Raid or Defusal in the lobby. As host, open **F6 → Player Rules → Lighting**, select **Night** and click **Apply**. The default **Map** setting keeps the original lighting. Both settings allow the same equipment under normal buying rules.

Start with the free **Field Medic** kit for a Hush 20 with a flashlight. For another gun, buy a **20 P** light from [Armory → Night](images/Night-Armory.png). It uses the same rail as the laser. **Auto** lights up while aiming. Press **L** with the gun in hand for **On → Off → Auto**. A dropped or stowed gun goes dark.

Spend **125 P** on goggles. They return folded when you survive. Press **N** with the shop closed to see in the dark. Only your view changes. Teammates and opponents can see the goggles on your head and the beam of a weapon light.

| Weapon flashlight | Night vision |
| --- | --- |
| ![Flashlight on the Mountainside guard booth](images/Night-Flashlight.png) | ![Mountainside through the goggles](images/Night-Vision.png) |

### Premium weapons and spray patterns

Open **B → Armory → Weapons → page 4**. The **Regent .50** heavy pistol costs **175 P**, the **Vortex 9** SMG costs **215 P** and the **Falcon DMR** costs **250 P**. The **Shadowclaw** costs **250 P**. All four come loaded with spare ammunition. Each purchase uses the usual one-firearm allowance. You can still take a free starter kit.

![Shadowclaw in the pre-round shop](images/Field-Kit-Premium.png)

Each Field Kit gun has its own shot path and recovery time. Short pauses let the next shot settle partway. After a full reset, the pattern starts again. The reticle follows the center of the next shot. The usual spread, stance, attachments and the movement of your hands still matter. [Compare all 15 patterns](images/Field-Kit-Patterns.svg).

Try Trooper and add the compact suppressor for a combined 250 P. Scroll up to aim and keep the support hand free for the vertical grip. See the [Field Kit guide](Field%20Kit/README.md) for the full list and weapon controls. Everyone in the lobby needs the same game protocol, shown in-game as `1.0.8-cr13maps1142`.

## Choose a look

Open **Customize**, choose your team and try the quick outfits on the right. Zelenomash has 95 selections and SMOG has 85. Mix pieces from different pages, cycle the fabrics and click **Apply Changes** before joining a lobby.

For the **Incognito** disguise, open **Accessory → Silly** and choose **14** on Zelenomash or **31** on SMOG. The glasses, bushy eyebrows, rubber nose and mustache come together. Gas masks hide the disguise. Hats and helmets leave the original head hit area and team armor unchanged.

![Zelenomash wearing Incognito](images/Incognito-Zelenomash.png) ![SMOG wearing Incognito](images/Incognito-SMOG.png)

For the propeller beanie, pick **Zelenomash → Accessory → Silly → 13**. Whirlybird gives its wearer a giant rainbow lollipop at spawn. Hold the item action for that hand and move the mouse to swing it harmlessly. Put it away with **Z** to free a hand. See the [wardrobe guide](Double%20Stitch/README.md) for controls.

### Built-in Windows mouse fix

The launcher applies the Windows mouse workaround before every game start, including after repeated preparation. It disables bulk processing of raw mouse events in Godot. Raw mouse input stays enabled. Use the pack's normal **Play Cash Run.cmd**. No separate mouse utility, patched shortcut or manual edit is needed.

To check it, open the pack's `Game\override.cfg` after preparation. Look for the following setting.

```ini
[input_devices]
compatibility/windows/disable_raw_event_bulk_processing=true
```

The setting applies only to the modded copy. The intermittent turning issue still needs confirmation in a second private lobby after switching windows. If it recurs, note the lobby, focus changes and whether the mouse still works in menus.

## Start a match

Choose **Host → Offline** for solo practice. For a private match, everyone must use the same protocol before joining through Steam. Update the host and every player to 1.14.2 before joining. The host picks the mode and map, then holds **Start**. Choose a team and hold **Start Round**. The lobby stays friends-only and modded. Separate-account multiplayer has yet to be tested.

### Match Rules (host)

In the lobby, select a mode and click **Match Rules** beside Lobby Settings or press **F6**. Click **Apply** to use your changes the next time this mode starts. **Escape** cancels. **Defaults** resets the draft for both tabs. **Save preset** stores one local preset per mode in `user://mp_host_presets.cfg`. **Load preset** brings it into the editor. Apply after loading. Applied choices last until you quit, and the host sends them when the level loads.

![Gun Game host editor showing Close quarters, 50 stages and three kills per stage](images/Match-Rules.png)

**Build a Gun Game order**

1. Start with Classic, Stock, Field Kit, Sidearms, Close quarters, Marksmen, Heavy hitters, Reverse or Marathon. Marathon uses the Classic order twice. The presets change just the order and length.
2. To start from scratch, click **Clear order**. Add guns from the middle list, including repeats. Use **Up**, **Dn**, **X** or **Shuffle** on the left. An order holds 1–25 entries. At 25, remove one before adding another.
3. Set **Stages to win** from 1 to 100 and **Kills per stage** from 1 to 5. A shorter match stops partway through the order. Longer matches loop it. The green panel shows the final weapon and total kills before penalties. For example, three guns over five stages play A, B, C, A, B.
4. Set separate respawn and replacement delays from 1 to 10 seconds. Keep progress on death or lose one stage and its partial progress. Only kills credited to the issued weapon for the current stage count. The timer breaks equal stages by partial kills.
5. For a long match, open **Player Rules → Match clock**. Keep the lobby time or choose 5–90 minutes. Click **Apply** and start normally.

**Player Rules** apply to both sides in every mode. Change wound damage and jump strength from 50% to 200%. Spawn protection can use the game's default, be turned off or last 1–10 seconds from spawn, including time spent in setup. Shop modes let the host set a buy time of 5–300 seconds, with a default of 60 seconds. Choose Map to keep the original duration. Other timed setups allow 5–120 seconds or the mode default. Freeplay has no setup. Hostage, VIP, Team Deathmatch, Arena, Undercover and Freeplay open straight to these controls.

| Objective | Host controls |
| --- | --- |
| Defusal | Plant in 1–8 seconds, defuse in 1–10 seconds and set a 10–90 second fuse. |
| Cash Run | Restrict SMOG to moving the sealed bag inside the guard zone or lock defender pickup entirely. Set a 5–60 second return delay. |
| Bank Raid | Activate either case or require A or B. Set a 5–60 second return delay. On Sperm Bank, A is security and B is the vault. |

All three objective modes offer a round payout from 500 to 5,000 P. The lobby's target earnings still decide the match. The guides below describe the defaults.

### Spawn spacing

In **Arena, Gun Game and Undercover**, every other living contestant counts as a threat, even on the same scoreboard team. The host chooses the position with the most room to the nearest player. A short marker cooldown only breaks close calls. There are 233 additional surveyed positions across the eleven maps, plus the available site markers. The offline Gun Game target also keeps its distance.

In **team modes**, eight starting positions on each side preserve the setup barriers. Zelenomash attacks in Defusal, Cash Run and Bank Raid. In Hostage with **Attack/Defense Mode** on, SMOG attacks and brings the hostage back to the approach. VIP reinforcements use their own side.

Once the round is live, a crowded or camped base also has backup positions on its own side. The host aims for at least 8 metres from enemies and 4 metres from any living player, then favors distance from the closest enemy. On a small map or in a packed room, those distances may be impossible. The host uses the safest available legal spot so nobody gets stuck waiting to respawn.

| Intruder map | Attackers | Defenders |
| --- | --- | --- |
| Mountainside | High road near Bridge | Lodge classroom |
| Riverside | Office approach | Laboratory side |
| Cliffside | Entrance side | Office wing |
| Headquarters | Near end of the hall | Far end of the hall |
| Tutorial | Gallery entrance | Opposite end of the gallery |
| CleanLevel3 | South yard | North yard |
| Sperm Bank | Freeway above the bank | Security room |

### Defusal

**Zelenomash** can plant one bomb per round. Follow either **A** or **B**, stand inside the ring and hold **Y** for three seconds. Any living attacker can plant. The first completed plant locks the other site and replaces the remaining round time with a **40-second fuse**. Guard the bomb until it detonates.

**SMOG** defends both sites. Stop all attackers before they plant, or keep the sites clear until time runs out. After a plant, follow the active site marker and hold **Y** in the ring for five seconds. You still need to defuse if the last attacker dies. If no defenders survive, Zelenomash wins.

Everyone gets one life. Releasing Y, leaving the ring, losing access to the site or being incapacitated interrupts the hold. You can use either hand for your gear. The host measures time and checks who is in the ring. A round win pays 2,500P. The default target of 7,500P takes three wins.

**Solo practice** — Choose Zelenomash to plant. Choose SMOG to practice a retake. Enter either ring to start a live fuse and hold Y to disarm it. Private rounds need players on both teams.

| Map | Site A | Site B |
| --- | --- | --- |
| Mountainside | West lodge passage | East lodge passage |
| Riverside | Skybridge | Laboratory wing |
| Cliffside | Office junction | Entrance hall |
| Headquarters | Side room by the central hall | Opposite wing |
| Tutorial | Upper gallery | Lower yard at the ladder |
| CleanLevel3 | West yard | Center crossing |
| Sperm Bank | Inside the garage shutter | Far end of the lower concourse |
| Street | West courtyard | Roadway between parked vehicles |
| Firm | Lobby by the couch | Rear hall |

On Tutorial, walk through the opening in the gallery and press **J** at the ladder to reach the yard. On Sperm Bank, use a downhill cable from the freeway and head for the bank.

### Gun Game

Join **ZELENOMASH** to compete. Everyone plays for themselves. The camera stays overhead during setup. With the default rules you start with a loaded PM, advance one stage per kill with your issued weapon and finish with the PB to win. Death costs three seconds and preserves your stage.

**Bandages** start at one on every spawn. Each credited kill adds one use, even when the stage takes several kills. The HUD shows the total. Press **4** when prompted to draw the stack into a free hand. Hold that hand’s use button to heal. If slot 4 is already taken, open the inventory with **Tab**. Unused bandages expire on death.

**Weapon hand** follows your last **X** swap. Reloads, weapon upgrades and respawns preserve your chosen side while that hand is usable. Empty or dropped guns get a fully loaded replacement after three seconds by default. Resupplies are unlimited and leave the bandage count alone.

**PM → ROOK 9 → STECHKIN → HUSH 20 → REGENT .50 → KEDR → LYNX 9 → MP5 → SWIFT SD → VORTEX 9 → AKS-74U → KESTREL 54 → AKMS → JACKAL 762 → AS VAL → WARDEN L → ATLAS 100 → SVD → ARGUS 76 → FALCON DMR → PIKE LR → BISON 6 → SABLE 2 → SAWED-OFF → PB**

The default time limit is ten minutes. In a private match the sole leader wins on time. Tied leaders draw. Cash and profit settings have no effect. In solo practice, shoot the marked stationary targets and finish your chosen stages before timeout. There are no combat bots.

## Cash Run

**SMOG** guards a sealed 2,500P bag. Reposition it during setup or play, keeping both the carrier and the bag in the blue police zone. Crossing the boundary releases the bag and sends it home. Hold until the five-minute timer expires or stop all attackers to win.

**Zelenomash** can win by carrying the bag into the gold extraction zone or by eliminating every SMOG officer while at least one attacker survives. An empty defense in solo practice does not count. If both teams die together, SMOG wins.

For a delivery, the living carrier and bag must both enter the gold zone. A throw across the line earns no capture. A teammate can recover a dropped bag before it returns after 20 seconds.

Look at **SEALED CASH** and press **E** with a free hand. Press **Q** to drop it or **X** to swap hands. Custom bindings take precedence. Nobody can open the bag, remove money, add cash or stow it. A round win pays 2,500P toward the default 7,500P match target.

## Pick a route

| Map | First route to try |
| --- | --- |
| Mountainside | Take the Bridge cable, then Roof. Descend the east ladder. Deliver cash at the lower lodge approach. |
| Riverside | Cross the walkway connecting the buildings. |
| Cliffside | Approach the offices along the main floor. |
| Headquarters | Push through the central hall. |
| Tutorial | Practice a short run along the upper gallery. |
| CleanLevel3 | Try a quick round in the compact test arena. |
| Sperm Bank | Ride down from the freeway, enter the main doors and take the lower corridor to security. Extract on the street beyond the barricades. |

Hold **F8** to find nearby vents, ladders and cable stations. Crouch before walking into a duct. Press **J** to climb a ladder, even while crouched. Stand on a cable pad and press **J** to ride downhill or **K** to winch uphill. Press **J** again to let go. The six built-in Intruder maps have 37 ladders, six cables and 33 vent segments. CleanLevel3 has no vents.

**Bank Raid on Sperm Bank** starts the raiders on the freeway. Take either briefcase from security or the vault and carry it into the green extraction ring outside. Raiders can also win by eliminating all guards. Hold **F8** for case photos. **J** operates the three downhill ziplines and garage ladder. Hold **K** at a vent to travel.

See the [Intruder map controls and limits](Intruder%20Maps/README.md), [Sperm Bank guide](Sperm%20Bank/README.md) and [Cash Run rules](Cash%20Run/README.md) for more detail.

## Troubleshooting and removal

- **Missing or changed scene.bin?** Version 1.14.2 restores Phil’s Gas, House, Saloon and Tower using verified local copies. An existing damaged scene is saved beside the repaired file with a `.bak` extension. If the recovery copy is also missing or changed, run the setup EXE in a clean location or extract the complete ZIP again. No separate Workshop download is needed.
- **Missing the banner?** Close the game and open **Play Cash Run.cmd** from this pack. The installer places it in `%LOCALAPPDATA%\Standard Procedures Mods\Cash Run Map Pack\1.14.2`. Earlier shortcuts can still open older versions. To confirm this build, open `Game\override.cfg` in the prepared pack. The first line should read `; Cash Run Map Pack 1.14.2`.
- **Checking without starting a match?** Open Command Prompt in the launcher folder and run `".\Play Cash Run.cmd" --prepare-only`. A successful check returns exit code 0 and prepares the separate game copy without starting a playable session.
- **Game folder missing?** Use the command below with your actual Steam game path. The launcher reads the original files and prepares an isolated copy in `Game` beside the command file. Your Steam game files stay unchanged.

```bat
".\Play Cash Run.cmd" --game-dir "D:\SteamLibrary\steamapps\common\Standard Procedures"
```

To uninstall, close the game and remove only the installed `1.14.2` folder or the extracted portable folder, plus the shortcut if present. The `Game` copy is inside that folder. Keep settings and logs in `%APPDATA%\Godot\app_userdata\Standard Procedures - Cash Run Map Pack 1.13 Workshop`.

## Compatibility and credits

Scripted offline checks covered the wardrobe and all four modes. Some automated sessions crashed during shutdown after returning to the menu. A shutdown fault with the same Windows signature also occurred in the original game.

The six Intruder scenes use Standard Procedures movement and weapons. Their doorways are open. Original scripted events, locks, breakable glass, swimming, elevators and tutorial prompts are omitted. Lighting, foliage and materials can differ from the originals.

The six additional Workshop maps are adaptations of supplied files. See [credits and asset terms](CREDITS.md).
