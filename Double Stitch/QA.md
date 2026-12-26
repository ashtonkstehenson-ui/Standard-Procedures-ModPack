# Double Stitch verification

## Standalone on Standard Procedures 1.0.8, Steam build 27664263

The game crashed on exit after Street Freeplay for both teams. After Double Stitch began freeing temporary item previews, the same tests exited cleanly. The combined pack already handles these previews in Game Modes.

* The headless catalog check covered 180 items, 127 additions, 23 outfits and 249 dye controls. Both teams restored Incognito and passed camera and gas mask checks. Linked outfits preserved independent trouser colors across save and reload.
* The Freeplay menu contained 104 entries. Searching for the RPK-74 and SAIGA returned their icons. Each left click spawned the weapon and each right click spawned a matching magazine.
* All 45 accessory slots matched the original head across 78,030 ray samples. Shots through the upper parts of Catch of the Day and Duck Patrol missed the wearer. Direct hits retained the original armor and damage behavior.

These checks used isolated offline profiles. The verifier reported known headless renderer diagnostics. Separate Steam clients remain untested.

## Pack 1.7.0

* All 180 wardrobe items, 23 quick outfits and 249 dye or finish controls on the 127 additions passed the catalog check. Both teams restored Incognito in Street Freeplay and passed the first-person visibility and gas mask checks.
* The 45 accessory slots matched the original head in 78,030 shot paths from three axes. There were 63,000 misses and 15,030 head contacts. Projectiles passed through the parts of Catch of the Day and Duck Patrol extending above the head. Direct shots retained native armor and damage behavior.
* Linked outfits now leave each team's independent pants swatches intact when saved. Separate save and reload checks passed. A Whirlybird wearer kept one lollipop alongside the issued pistol on Gun Game spawn and respawn.
* Tests used local offline profiles. Several match processes faulted on shutdown after completing their assertions. These checks do not verify separate Steam clients.

![Whirlybird in Customize](../images/06-Whirlybird.png)

![Duck Patrol in Customize](../images/07-Duck-Patrol.png)

![Large rainbow lollipop in Street Freeplay](../images/08-Lollipop.png)

## Pack 1.5.1

The 626-file portable archive and installer were built together. Both passed fresh preparation and repeat verification, the shortcut check, the mouse setting, all five autoloads in order, and rejection of altered scripts and an altered game copy. A rendered startup of the prepared portable copy reached the menu with version `1.0.6-cr7maps150` and exited cleanly on repeat. The first hidden startup was stopped while it appeared unresponsive.

| Offline run | Combinations | Checks |
| --- | ---: | ---: |
| Default gear | 28 | 457 |
| Silly outfits after cleanup fix | 28 | 623 |

The 1.5.1 installer adds the file list. Its runtime scripts and art are unchanged from the tested 1.5.0 build. The matrix includes seven Cash Run maps, Bank Raid on Sperm Bank, nine Defusal maps and eleven Gun Game maps. Each returned to the lobby. The Silly pass checked the meshes on 48 live spawns. All 39 Whirlybird spawns had one candy, while the nine SMOG spawns had none. The 22 Gun Game spawns and respawns kept the pistol in the right hand and candy in the left. A separate five-respawn check also found one lollipop in the world after another 15 seconds.

For source regression checks, use the isolated SP Pack Lab profile as in the [base tests](../Cash%20Run/tests/check_seven.gd). Set MP_RESULTS to an existing empty directory for each run. Add the test as the final autoload in the prepared **test copy** only. Run check_seven.gd and [modes.gd](../Game%20Modes/tests/modes.gd) once each with default gear and again with the environment variable DS_SILLY set to 1. Both passes should finish with RESULT complete. Inspect the exit code separately.

## Wardrobe

Tested on Windows with Standard Procedures 1.0.6 build 27543873. The rendered Customize pass selected all 178 entries, tested all 23 quick outfits and checked the first and last choices in 245 fabric and finish controls on the 125 new items. The test verified actual active meshes and materials, then saved non-default selections through Apply Changes. Both teams restored their choices in separate Street Freeplay sessions.

The fit review covered every addition using 469 dressing-room images. The outfit views include front, back, both sides and a weapon pose. Headwear has four additional close-ups. Corrections included closing open collars, adjusting the way patterns wrap at sleeves and legs, tucking fabric under armor, and checking helmet clearances. These views cover representative pairings. Some hand or fabric overlap may still occur in animated poses and untested combinations.

## Whirlybird

The blades rotated and the wearer's camera excluded the hat and propeller. A gas mask removed the incompatible hat. A Zelenomash player spawned holding one lollipop. The native arm motion test moved it through a swing while damage, knockback, contact layers and the hit cast stayed off. Inventory icon lookup also passed. Bubble Trouble and SMOG spawned with zero lollipops.

## Earlier limits on 1.0.6

Scripted offline sessions sometimes crashed after completing the assertions and leaving the lobby. A stock Street control also faulted on shutdown. The dummy graphics backend sometimes reported shader or material diagnostics. Rendered catalog verification completed with zero failed checks and a clean exit. Separate Steam accounts, late joins and internet play remain unverified.
