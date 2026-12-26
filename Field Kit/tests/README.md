# Field Kit offline checks

Use the five local game files from a fresh prepared 1.14.2 copy outside Steam. Use another disposable copy for the checks. Keep its six game autoloads in launcher order. Append the selected probe as the last autoload. Set the application name in that copy only and point both FK_OUT and MP_RESULTS to an empty, writable output directory. Use dummy audio, 60 fixed frames per second and a limit of at least 25,000 frames. These probes are excluded from the installer.

| Probe | Application name | Arguments after `--` | Coverage |
| --- | --- | --- | --- |
| startup.gd | SP Pack Lab | none, then 0, 0.33, 0.6, 1 | Starts without simulated input. Checks intro skip after effect warmup, prompt, scaled master, mute, slider override and settings refresh. Numeric arguments use a test settings file in MP_RESULTS. |
| menu.gd | Field Kit QA | `regent` | Click through kits, compatible spares, fitting, a short balance and closing the shop. Check images at 1280 × 720 and a 4∶3 resolution. |
| feeds.gd | Field Kit QA | regent | Buy, inspect and drop the matching magazine, drum, refill or bolt cassette for each of 44 weapons. Verify the player has authority over the weapon and spare. |
| resupply.gd | Field Kit QA | `regent` | Repeat purchases, free kit allowance, ammo compatibility, full inventory, insufficient funds, duplicate orders and buying cutoff. |
| models.gd | Field Kit QA | optional `icons` | Check meshes and geometry budget. Render inventory icons in the shop viewport. |
| ../../Game Modes/tests/round_gear.gd | SP Pack Lab | `all` | Test 1v1 results, survivor inventory, death, team changes and objectives in all six normal shop modes. |
| night.gd | SP Pack Lab | `reset`, `paid defender ui`, `cash death`, `bank paid`, `day` | Render at 1280 × 720. Checks both teams across runs, the host lighting option, purchases, aim sync, chat, input, light states, goggles, death, a second round and lobby cleanup. |
| matrix.gd | Field Kit QA | none | Headless geometry, attachments, prices, previews and exclusions. Native skin bins are an optional local comparison. |
| premium.gd | Field Kit QA | none | Render at 1280 × 720 for screenshots. Tests all four purchases, insufficient funds, a second purchase, optics and a starter kit in separate offline matches. |
| sounds.gd | SP Pack Lab | optional `wav` | Play 21 spatial effects with dummy audio, check sample identity, headroom and Regent energy. |
| ammo_icons.gd | Field Kit QA | optional `parts` | Render the crossbow, ammo and accessories as transparent inventory icons. |
| ../../Game Modes/tests/regent.gd | SP Pack Lab | none | Check deliberate and rapid fire, recovery in Defusal and replacement in Gun Game. |
| ../../Game Modes/tests/freeplay.gd | SP Pack Lab | none | Check filtered items, click actions, shop exclusions and buy time in Defusal. |
| actions.gd | Field Kit QA | one catalog key, e.g. `regent` | Purchase at the default balance, inventory icon, pickup authority, aim, fire, action cycle and spare reload. Use `auto` for the default pistol, `warden` for the belt cover, `sable` for the breech and `pike` for the bolt action. Start fresh for each key. |
| removal.gd | Field Kit QA | regent | Verify removal, purchases, gear stats, a stripped gun and replicated slot changes. |
| capture.gd | Field Kit QA | weapon key, optional dot, grip or bare | Log 360 frames of hip fire stance, sight alignment, strafing, one shot and aim exit. A rendered test also records the viewport to view.mjpg. Use 60 fixed FPS and a dedicated test desktop. |
| stability.gd | Field Kit QA | `pike`, `pike fit`, `argus`, `argus dot`, `falcon`, `falcon dot` | Compare the projected sight to the uncorrected pose at rest, strafing and firing. Check Pike magnification, next-shot direction and fitted grip. Check both rims of the prism and reflex, image size, hand swap and magazine reload. Verify third person, aim exit and drop cleanup. Use a fresh run per option. A rendered run saves sight pictures for visual review. |
| timing.gd | SP Pack Lab | none | Check native reticle direction and partial recovery for every gun. Verify drop resets and authority after switching hands with detachable magazines. |
| spray.gd | SP Pack Lab | `center`, no arguments, then `center fitted` | Fire all 15 guns to empty. Measure initial projectile velocity relative to the moving weapon. Save shots.csv and check recovery and dry triggers. |
| ../../Game Modes/tests/arsenal.gd | SP Pack Lab | none | Aim the muzzle by script and fire each issued weapon to a credited kill. Check the 25-stage win and automatic return. |

The center run suppresses native random dispersion for the instant of each test shot. The normal run leaves it enabled. Both use native triggers and measure actual projectile directions with a controlled muzzle pose. The fitted pass checks a reflex dot or, on the scoped Pike, a recoil pad. The spray chart plots the first 20 centers or a complete magazine, whichever comes first.

Read the completion markers and process exit codes separately. Verify a clean exit independently of gameplay assertions to catch regressions in the 1.9.1 preview cleanup. Separate Steam clients and manual aim remain unverified.
