# Cash Run test notes

## 1.4.0 round checks

Five offline scenarios passed in CleanLevel3 with the actual round manager and native player avatars. An empty SMOG side left practice running until timeout. Killing the first of two SMOG officers left the round live. Killing the second awarded attackers 2,500P with the bag still at home. Losing the last attacker or losing both teams in one frame awarded SMOG. Delivering the bag still won for the attackers. Repeated events never paid twice. The headless game faulted on exit after logging completion. No remote Steam players took part.

See [the test harness](tests/README.md) for the current build.

## 1.2.0 installer and lobby

Tests used a separate folder containing only the five verified files of Steam build 27543873. An independent download of the old combined ZIP reproduced the missing map cache. Even after conversion, CASH RUN was at the bottom of the mode list, clipped at 1280 × 720. Both mods loaded from the new installer without running any conversion steps on the player side.

An offline GUI probe clicked the native controls for BANK RAID and CASH RUN, selected Sperm Bank, and checked both selections. The new lobby puts CASH RUN and Sperm Bank first, while the global reference indices stay unchanged. The menu now identifies both mods directly above HOST.

With the installed game files and a separate test profile, 55 guard checks passed. An attacker followed the playable route for 241.75 m, brought the sealed bag to spawn and earned 2,500P. Both automated gameplay processes faulted during shutdown (0xC0000374) after the final checks. The interactive launcher opened the game with version 1.0.6-bankcash1. This is a same-machine test with isolated files. A two-account match and another PC remain unverified.

## 1.1.0

## Sperm Bank compatibility

Tested offline on the Windows Steam 27543873 game with the prepared Sperm Bank map. A scripted run covered 242.72 m from a randomized street spawn into security and back with the sealed bag. It used movement inputs, timed door and pickup callbacks, the regular starting kit and the default 300-second round. The harness skipped setup and used no player teleports during the trip. It verified a single 2,500P attacker payout and lobby cleanup.

The separate guard and attacker checks passed 49 and 54 assertions respectively, including lobby selection, 16 spawn markers, eight setup walls, sealed cash, boundary resets, hand swaps, recovery, payouts and cleanup. These checks used scripted positions. Bank Raid passed 24 checks with both modes registered, including the original freeway layout, two cases and no cash bag. The standalone Street guard test passed 28 assertions. The processes faulted during shutdown after the final assertions (0xC0000374). Two-account multiplayer remains untested.

For a new bank check, [prepare the map](../Sperm%20Bank/README.md#prepare-the-map) in this checkout and use the [offline test setup](#repeat-an-offline-check) below. Keep the launcher's own cache untouched.

## Original 1.0 tests

Windows Steam build 27543873, game 1.0.6, Godot 4.8.0. The isolated game copy loaded the original PCK and both stock game libraries. The tests used the native offline lobby, the regular level spawner and one local Steam player. They used script-driven positioning and timer shortcuts. The preview is a silent edit of scripted offline play on Street, with a shot of the gold spawn on Firm. Travel between the objectives is cut.

## Observed in game

- Both maps loaded through the seventh lobby entry. The new mode selects attack/defense maps, with a five-minute clock and 7,500P target. The team selector, briefings, kits, scoring and newspaper worked.
- Street passed 36 checks in the final two-round run. The police collected the bag, changed hands, moved within the zone and lost possession when they crossed the boundary. Moving a loose bag straight into extraction did not award points. A simulated orphaned hand joint triggered recovery. The clock expired and police received 2,500P once.
- The next Street round spawned one bag. The attacker picked it up, crossed the boundary, dropped and recovered it. A forced move of the loose bag into extraction failed to score. An attacker holding it in their own depot scored successfully. The game returned to the lobby, removed the bag and left the offline session.
- On Firm, the attacker used the in-game Interact action, dropped and recovered the bag, and earned 2,500P for extraction. In the next round, the death of the last attacker awarded SMOG the round. This run preceded the last hand-swap and disconnected-carrier checks, which were tested on Street.
- The objective's primary and offhand interactions did not open it. The bag rejected cash mutation and had no withdrawal, deposit or cash-update RPCs. A grab submitted for the wrong sender failed.
- The prepared launcher detected the owned game, verified the executable, PCK and DLLs and generated an isolated override file. The release archive contains no game binaries or extracted assets.

## Limits

The game process faulted on shutdown after the test had already returned to the menu. The same shutdown failure occurred in a comparison run with stock Team Deathmatch, the offline test harness and no Cash Run scripts. The cause is unresolved. Earlier automated attempts also encountered headless rendering problems and invalid scripted spawn positions. The final gameplay checks used graphics and tested drop locations with floor queries.

A real two-account session, latency, actual player disconnects and Steam invites are untested. The host checks the active avatar, the native team and the locations of both the carrier and the bag. Physics uses the game's normal authority transfer. This is intended for friends who all run the same release.

## Repeat an offline check

Use a separate copy of the five original Steam game files with Steam signed in. Keep the live game closed. In the test copy only, create an override.cfg beside the copied executable using the actual absolute paths of the source checkout. For Street or Firm use the following autoloads.

```ini
[application]
config/name="SP CashRun Lab"
[autoload]
CashRun="*C:/Path/Cash Run/mod/register.gd"
CashCheck="*C:/Path/Cash Run/tests/offline.gd"
```

For Sperm Bank, register Bank Raid first. The two source folders sit side by side under `C:/Path` in this example.

```ini
[application]
config/name="SP CashRun Lab"
[autoload]
BankRaid="*C:/Path/Sperm Bank/mod/register.gd"
CashRun="*C:/Path/Cash Run/mod/register.gd"
CashCheck="*C:/Path/Cash Run/tests/offline.gd"
```

Run the copied executable once per case. These scripts move the local player, skip setup timers, write trace.txt and screenshots to that test copy and quit the game. A complete trace ends in `PASS offline session complete`. Inspect the process exit separately.

```powershell
.\Standard_Procedures.exe --windowed --fixed-fps 60 --log-file guard.log -- Street guard
.\Standard_Procedures.exe --windowed --fixed-fps 60 --log-file steal.log -- Firm steal
```

With the Sperm Bank autoloads, use the following cases.

```powershell
.\Standard_Procedures.exe --windowed --fixed-fps 60 --log-file bank-guard.log -- "Sperm Bank" guard
.\Standard_Procedures.exe --windowed --fixed-fps 60 --log-file bank-steal.log -- "Sperm Bank" steal
```

The included regression script tests one role per launch. The final recording used a variation that changed teams for the second round. Never add the test autoload to a normal session.

## Private match checks still needed

Host and guest should alternate teams and try both maps. Verify the visible status, hand swaps, release at the blue boundary, recovery by another attacker, a disconnect while holding, refusal to score a loose bag, one result per round, and the final match result. Confirm both players return to the lobby after reaching the target.
