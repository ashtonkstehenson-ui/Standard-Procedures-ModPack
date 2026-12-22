# Standard Procedures ModPack verification

## 1.7.0 Gun Game

Use the `SP Pack Lab` profile, the six normal autoloads in launcher order and `Game Modes/tests/arsenal.gd` as the final test autoload. Set `MP_RESULTS` to a separate writable folder and run offline at 60 fixed frames per second. Allow at least 12,000 frames.

On Street, 10 stock guns and 12 Field Kit guns each received one credited kill. The test aims the muzzle by script, then activates the weapon, checks live projectiles, tracks damage and observes the stage change. It reached a PB win and returned to the lobby. The separate `modes.gd` run with `-- all guns` verified spawn, death and re-equipping on eleven maps. Several tests exited abnormally during shutdown after recording their final result. Separate-account multiplayer remains untested.

## 1.4.2 archive

Windows, Standard Procedures 1.0.6, Steam build 27543873. Use the same pack on every machine. The version in the game log should be `1.0.6-cr7maps142`. Earlier desktop launchers can still open older copies.

## Spawn and movement checks

* **Both teams** stayed on their assigned sides in 294 checks across 49 offline matches. These covered all seven community maps in Cash Run, Bank Raid, Defusal, Team Deathmatch, Freeplay and both Hostage variants. Each match checked both teams at first placement, ordinary respawn and with all eight positions occupied. SMOG used the attacking approach in rescue-only Hostage.
* **All 176 starts** passed placement and forward movement checks on the eleven maps. The lab spawned a local player at each marker in Freeplay, waited 70 frames, then held forward for 50 frames at 60 Hz. Each player stayed upright and grounded and advanced more than 0.2 m along the assigned heading.
* **Sperm Bank** originally passed the grounded check with a guard just 10 cm from the wall. Forward progress measured 0.077 m. The revised start moved that guard clear of the wall inside security. Progress measured 0.643 m. The guard room, objective, extraction and attacker freeway start stay on their respective sides.
* **Mountainside** guard position 07 advanced 0.632 m compared with 0.356 m before adjusting the direction. All eight attackers still start on the high road.
* **Full rosters** tested eight attackers and eight guards in Cash Run on each of the seven community maps. The host assigned 16 distinct positions on every opening. After forcing all pads to show as occupied, all 16 assignments stayed on the proper side for every map. The fallback allows reuse on the same side. That makes 224 host assignments. These were local stand-ins with one real offline player, so they check the host's placement decisions, not remote physics or internet latency.

## Packages and limitations

The installer, ZIP, source checkout and prepared player copy matched on all 534 payload files. Both release digests and all five original Steam files verified. The installer, shortcut, repeated preparation, mouse setting, autoload order and changed-file rejection passed on a clean run. A first attempt at the rejection check reported access denied while other lab processes were exiting.

The completed headless probes still faulted at shutdown after logging the test results. The dummy renderer can report shader and material messages. Live multiplayer and physical mouse behavior remain unverified.

## Prior 1.4.1 verification

Tested on Windows with Steam build 27543873, game 1.0.6 and lobby protocol `1.0.6-cr7maps141`. Use the same pack on every machine. These are offline tests. Live multiplayer, raw input from a physical mouse and switching focus during an online match are unverified.

## Team starts

| Test | Observed result |
| --- | --- |
| Team selection | 402 positions checked in 67 team matches. Each side landed at its own end on initial placement, normal respawn and fallback with all eight spawn timers occupied. |
| Per-map coverage | All seven community maps and the two compatible stock maps passed in Defusal, Cash Run, Bank Raid, Hostage and rescue-only Hostage. All eleven maps passed Team Deathmatch and Freeplay. |
| Pad clearance | A separate Freeplay pass forced each pad individually on the packaged maps. The player was alive, grounded, upright and within 1.6 m on 112 community pads and 64 stock pads. |
| VIP | 95 checks across six matches on Street, District and Firm, including VIP phone assignments, all three calls and both delayed SMOG waves on each map. |
| Free-for-all | Gun Game, Arena and Undercover retained the random pool on all eleven maps. Each of the six converted built-in maps had 16 arena starts and two additional Gun Game starts. |
| Traversal | All 33 crouch routes passed in both directions. From a random Mountainside freeway start, the player rode Bridge and Roof, climbed down to the lodge, took the cash and scored 2,500P at the lower exit. Walks from the new starts reached both sites on Riverside and CleanLevel3. |

The selector test changes the local player's team stat in the isolated host, then calls the native respawn method. This exercises the host selector without a remote client. It does not add respawns to one-life modes. The separate pad test explicitly supplies one spawn at a time to check each location. The VIP test triggers call events directly. No game binaries or lab probes are in the packages.

## Packaged build

Both SHA-256 values matched. All 534 payload files in the installer and portable ZIP matched the checkout byte for byte. The setup shortcut, both CMD launchers, repeated preparation, startup setting and rejection of a changed site list passed. The five original Steam files kept their hashes.

* The portable pack passed 335 checks in 20 matches, covering both bomb outcomes across nine maps and Gun Game respawn and re-equipping across eleven.
* The installed pack passed 122 checks in all seven Cash Run starts and the Sperm Bank raid. Another 72 checks covered the last officer, last attacker, simultaneous wipe, delivery and empty-team timeout.
* Two successive offline lobbies passed 41 checks with simulated mouse input. The launcher setting was enabled on startup.
* A windowed copy with the normal four autoloads opened the menu and exited with code 0. Headless gameplay probes reported completion and lobby cleanup, then exited with Windows fault `0xC0000374`. A matching signature predates the pack. The cause is unresolved. The dummy renderer also reported shader or material messages. The completed gameplay runs had no script errors.

## Prior 1.4.0 verification

Tested locally on Windows with Standard Procedures 1.0.6, Steam build 27543873, Godot 4.8. The release packages retain the Cash Run Map Pack filenames. The combined version is `1.0.6-cr7maps140`.

## Final packages

| Check | Observations |
| --- | --- |
| Setup and portable ZIP | Verified both SHA-256 digests and all 731 player files against the checkout. Installer, versioned shortcut, both CMD entry points, repeat preparation and rejection of a changed site file passed. Each copy used the same four autoloads in order. |
| Game isolation | All five Steam files and the saved settings of both existing profiles matched their pre-test hashes. The player archives exclude the game, probes, separate mouse utility and developer tools. |
| Windowed startup | A prepared installer copy with no probe logged the mouse setting as true, four modes, seven community maps and the completed menu. Windows CloseMainWindow returned success and the process exited with code 0. |
| New modes | 335 checks passed across 20 matches from the portable pack. Nine maps completed a plant at A, a detonation, a round reset and a defuse at B. Eleven maps completed a Gun Game spawn, practice target, death and re-equip. |
| Original modes | 122 checks passed across seven Cash Run starts and one Bank Raid start. Verified the sealed bag, route marker counts, both briefcases, spawn layouts, map selection and lobby cleanup. |
| Windows mouse fix | 41 checks passed in a two-lobby test with the installer files. Godot reported the setting enabled. The camera changed pitch and yaw during each of ten consecutive seconds per lobby. The first match reached its target and returned to the lobby. The second lobby loaded Gun Game. |

The runtime probes use the launcher's generated configuration in an isolated game copy. Only the lab profile name and one test autoload differ. The mouse test injects motion events inside Godot. It does not exercise Windows raw-input delivery, a physical mouse, focus changes, Steam invites or an internet match. The intermittent freeze still needs confirmation under the original conditions.

## Additional gameplay checks across development builds

* A reverse-site run covered planting at B and defusing at A on all nine maps. Native movement tests also reached all 18 sites, starting from the relevant depot. The player followed scripted routes including the Tutorial ladder and Sperm Bank doors. Each route checked partial progress and cancellation on one pad and armed the other. The site checks included floor and overhead clearance. Scripted positioning was used separately in the match tests.
* The Street edge tests covered rejected intent from outside a site, stale heartbeats, switching sites, an unfinished plant at timeout, elimination before planting and a defuse that lost to the fuse. The match tests verified the fuse survives the death of the final attacker. Offline SMOG practice arms a bomb when the player reaches a site.
* The Gun Game suite reported 821 checks across 22 offline sessions on all eleven maps. It covered PM firing and cycling, controlled game projectiles with all ten issued weapons, an unissued weapon, dropped-gun replacement, deaths, respawns, finishing the ladder, a second match and timeout. Tests covered the extra twelve spawn points on the six Intruder maps. The suite spanned HUD changes.
* Earlier tests exposed stale native portrait callbacks after a quick round or immediate respawn. Defusal checks the subject before taking a portrait. Gun Game spawns competitors when live play begins. The final packaged runs had no script errors.

## Known limits

The automated gameplay processes reported success and lobby cleanup, then faulted during shutdown. Windows recorded `0xC0000374` in the headless runs. The same signature also exists for the original game before these changes. The root cause is unresolved. The movie capture exited with `0xC0000005` after completing and writing its recording. The headless renderer emits a shader compiler message that also occurs without the pack.

The local preview uses scripted offline gameplay, including positioning, controlled projectile impacts, a shortened detonation wait and cuts. The playable mod uses a 40-second fuse. The preview predates the final HUD timer adjustment and launcher mouse setting.

## Reproduce in a disposable copy

Use an isolated copy of the five original game files. Copy the prepared pack's `Game/override.cfg` to that copy. Keep the four absolute paths and the mouse setting intact. Set the lab application's `config/name` to `SP Pack Lab` and add a single final autoload below GameModes, such as `Probe="*C:/Source/Game Modes/tests/modes.gd"`. Do not alter the prepared player copy.

Create a new writable results folder and set the `MP_RESULTS` environment variable to its absolute path. Launch the lab executable in its own directory with `--headless --fixed-fps 60 --log-file lab.log -- all`. Check `probe.txt` for `RESULT complete`, inspect errors in the log and check the exit code separately.

| Probe | Parameters after -- |
| --- | --- |
| `Game Modes/tests/team_spawns.gd` | `objectives`, `hostages`, `teams`, `random` or `all`. Optional map names without spaces. |
| `Game Modes/tests/pads.gd` | `all` or selected map names without spaces. Includes forward movement. |
| `Game Modes/tests/roster.gd` | `all` for the seven community maps with two teams of eight local players |
| `Game Modes/tests/vip.gd` | `all` or one of Street, District and Firm |
| `Game Modes/tests/modes.gd` | `all` for all new-mode starts, `all bomb reverse` to swap sites, `edge bomb` for the Street cases, or individual map names with spaces removed |
| `Game Modes/tests/mouse_lobbies.gd` | None |
| `Cash Run/tests/check_seven.gd` | None |
| `Game Modes/tests/gun_probe.gd` | None. Set the application name to `SP Gun Game Lab` and set `GUN_TEST_MAP` to the exact map name. Look for `GUNQA RESULT complete` in the log. |

For a private test, use two separate Steam accounts with the same pack. Check simultaneous attempts at opposite sites, interruptions, a disconnected planter, a post-plant retake, remote weapon progression, respawn position, the final score and a tied timeout. Open a second lobby, switch away from the game and back, then check both mouse axes for ten seconds. These checks remain unverified.
