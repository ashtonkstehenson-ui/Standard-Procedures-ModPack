# Field Kit offline checks

Use the five local game files from a fresh prepared 1.11.1 copy outside Steam. Use another disposable copy for the checks. Keep its six game autoloads in launcher order. Append the selected probe as the last autoload. Set the application name in that copy only and point both FK_OUT and MP_RESULTS to an empty, writable output directory. Use dummy audio, 60 fixed frames per second and a limit of at least 15,000 frames. These probes are excluded from the installer.

| Probe | Application name | Arguments after `--` | Coverage |
| --- | --- | --- | --- |
| night.gd | SP Pack Lab | `reset`, `paid defender ui`, `cash death`, `bank paid`, `day` | Render at 1280 × 720. Checks both teams across runs, the host lighting option, purchases, aim sync, chat, input, light states, goggles, death, a second round and lobby cleanup. |
| matrix.gd | Field Kit QA | none | Headless geometry, attachments, prices, previews and exclusions. Native skin bins are an optional local comparison. |
| premium.gd | Field Kit QA | none | Render at 1280 × 720 for screenshots. Tests all four purchases, insufficient funds, a second purchase, optics and a starter kit in separate offline matches. |
| sounds.gd | SP Pack Lab | optional `wav` | Play 21 spatial effects with dummy audio, check sample identity, headroom and Regent energy. |
| ammo_icons.gd | Field Kit QA | optional `parts` | Render the crossbow, ammo and accessories as transparent inventory icons. |
| ../../Game Modes/tests/regent.gd | SP Pack Lab | none | Check deliberate and rapid fire, recovery in Defusal and replacement in Gun Game. |
| ../../Game Modes/tests/freeplay.gd | SP Pack Lab | none | Check filtered items, click actions, shop exclusions and buy time in Defusal. |
| actions.gd | Field Kit QA | one catalog key, e.g. `regent` | Purchase at the default balance, inventory icon, aim, fire, action cycle and spare reload. Start fresh for each key. |
| timing.gd | SP Pack Lab | none | Check native reticle direction and partial recovery for every gun. Verify drop resets and hand switching with detachable magazines. |
| spray.gd | SP Pack Lab | `center`, no arguments, then `center fitted` | Fire all 15 guns to empty. Measure initial projectile velocity relative to the moving weapon. Save shots.csv and check recovery and dry triggers. |
| ../../Game Modes/tests/arsenal.gd | SP Pack Lab | none | Aim the muzzle by script and fire each issued weapon to a credited kill. Check the 25-stage win and automatic return. |

The center run suppresses native random dispersion for the instant of each test shot. The normal run leaves it enabled. Both use native triggers and measure actual projectile directions with a controlled muzzle pose. The fitted pass checks a reflex dot or, on the scoped Pike, a recoil pad. The spray chart plots the first 20 centers or a complete magazine, whichever comes first.

Read the completion markers and process exit codes separately. Verify a clean exit independently of gameplay assertions to catch regressions in the 1.9.1 preview cleanup. Separate Steam clients and manual aim remain unverified.
