# Standard Procedures ModPack 1.4.0 verification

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
| `Game Modes/tests/modes.gd` | `all` for all new-mode starts, `all bomb reverse` to swap sites, `edge bomb` for the Street cases, or individual map names with spaces removed |
| `Game Modes/tests/mouse_lobbies.gd` | None |
| `Cash Run/tests/check_seven.gd` | None |
| `Game Modes/tests/gun_probe.gd` | None. Set the application name to `SP Gun Game Lab` and set `GUN_TEST_MAP` to the exact map name. Look for `GUNQA RESULT complete` in the log. |

For a private test, use two separate Steam accounts with the same pack. Check simultaneous attempts at opposite sites, interruptions, a disconnected planter, a post-plant retake, remote weapon progression, respawn position, the final score and a tied timeout. Open a second lobby, switch away from the game and back, then check both mouse axes for ten seconds. These checks remain unverified.
