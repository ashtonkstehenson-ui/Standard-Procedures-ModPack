# Defusal and Gun Game development log

## 1.14.2

The combined lobby version is 1.0.8-cr13maps1142 for Steam build 27664263. The native lobby now uses numeric map and mode IDs. The offline lobby test checks the existing registration order against all 52 custom selections after the menu rows move.

The Defusal probe moves the player's intact pose into position and walks into both Phil's Saloon sites. The hand swap probe keeps the barrel aligned with the wrist when firing test rounds above the map. Both checks keep the original game rules for injury, planting and scoring.

## 1.14.1

RoundGear sends one host-initiated native attachment to the avatar’s permanent stow marker for each restored item. Cosmetic holsters can be missing while peers build a new character. Native lost-anchor cleanup can transfer the item to the host without removing its inventory tile. The Phil’s Gas test creates and removes a temporary holster with a distinct simulated host. It checks the hand attachment, magazine owner, firing, stowing and drawing again. This is an offline regression, not a separate-account Steam test.

F7 requests a short, collision-checked recovery step during a live round. Run the offline recovery probe on all 13 community maps with `Game Modes/tests/recovery.gd` and `-- all`.

While a gun is in hand, its collision body and inserted magazine ignore the temporary SetupBarrier. The change ends on release. All normal map scenery and player boundaries remain in place. When a barrel extends through a setup barrier the host starts the shot just inside the barrier so the game can stop it. On Phil's Gas a gun could straddle a barrier and the hand joint would fight it every frame.

## 1.14.0

The host tracks entrants when play starts and captures survivor inventories at the first WIN transition. Only players still on the same side in the next normal buying period receive their gear. Separate weapon and magazine counts prevent an extra chambered round. A second WIN notification follows the base salary calculation. A 1v1 winner receives the difference up to 200 P without changing team profits. The round_gear.gd probe covers all six normal shop modes with a local stand-in. Remote Steam peers remain unverified.

Working from Cash Run Map Pack 1.3.0 (eaf4c4a), Steam 3585490 build 27543873.
Use the existing Godot 4.8 autoload system after BankRaid, CashRun and MapPack.
Append both modes without changing earlier network indices. Reuse native team
and arena scenes for teams, inventory, phases, scoring and networking. Keep
site data local to Defusal. Preserve the original game files and map geometry.

Five-file lab and profile snapshots are in the sibling Modes QA folder, outside
the source tree. No loader installation or real saves are needed. The local um
wrapper was absent. Tests use Godot's offline lobby and isolated user data.

## 1.4.0 results

* New references occupy slots 9 and 10. The launcher sets the Windows mouse
  bulk-processing workaround directly in override.cfg before game startup.
  No helper executable is needed. The independent scoring patch mentioned
  in the handoff is outside this change.
* Tutorial uses an instance-only adjustment to the gallery opening for both
  new modes. The lower training yard is reachable by the existing ladder.
  Defusal uses the street raid start for Sperm Bank. Moving the garage site
  inside the shutter avoids requiring a code.
* Two short-round problems surfaced during tests. Delayed portraits could
  reference a removed head, and holding an item during a scripted relocation
  could make the test avatar fall. The portrait callbacks are guarded and
  the lab disarms before relocating the player. Walking checks use the
  original movement system and avatar.
* See QA.md for results and remaining multiplayer and shutdown limits. The
  final installer and ZIP are local in the sibling Compatibility 1.4.0 folder.
  Raw logs live outside version control under Modes QA. The repo was renamed
  to Standard-Procedures-ModPack and retains private visibility.

## 1.4.1

* Integrated the six vent maps and both Cash Run win conditions from
  7514ae9. Kept the four-mode launcher, versioned lobby and mouse fix.
* Compared the original SpawnA guard and SpawnB attacker markers with the
  converted layouts. Kept distinct starts in Tutorial and Headquarters
  where the original markers overlap or are inactive. Separated deployment
  from lower delivery zones on Mountainside and Sperm Bank.
* Moved CleanLevel3 site B outside the guard start. Assigned the second
  fallback raid case away from insertion. Added rescue-side swapping and
  fixed VIP's capture-point spawn override.
* See QA.md for all 176 pad checks and release testing.

## 1.4.2

The prior test checked grounding at every spawn, which missed a Sperm Bank
guard snagging on the security wall. Added a forward movement check and a
full-roster Cash Run probe. Moved the affected guard away from the wall
and adjusted the Mountainside guard view. Trial angles on Headquarters and
Cliffside reduced forward clearance during actual play and were discarded.
