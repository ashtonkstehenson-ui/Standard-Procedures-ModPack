# Offline test results

## 1.4.0 movement checks

An offline player on Steam build 27543873 crossed each of the following 33 route segments in both directions. All 66 trials passed. Each run put the player at the entrance or landing first. From there the test used crouch, steering and walking inputs to follow the bends and reach the exit. The test allowed extra round time to cover every segment in one visit.

| Map | Segments | Walks passed | Imported item objects removed |
| --- | ---: | ---: | ---: |
| Mountainside | 14 | 28 | 136 |
| Riverside | 8 | 16 | 382 |
| Cliffside | 4 | 8 | 63 |
| Headquarters | 6 | 12 | 80 |
| Tutorial | 1 | 2 | 103 |
| CleanLevel3 | 0 | 0 | 199 |

All 21 new or adjusted ladder connections passed an ascent and a descent using the game's player. These tests begin at each ladder end. They do not establish every route from a random player spawn. CleanLevel3 has no duct network.

Across the six scenes, the conversion matched and removed 963 rendered objects belonging to old pickups, loose gear and weapon displays. It also removed 201 unused texture files. The game still supplies its own equipment and allows players to drop it.

The headless test processes reported all checks complete and then faulted on shutdown with code 0xC0000374. Testing used one machine. A two-account match remains unverified.

## Earlier results before the vent changes

Tested in a separate copy of Windows Steam build 27543873, using the game's offline lobby, standard player, native weapons and Cash Run objectives. Each walking test checked the spawn, then centered the attacker at the gold depot before driving movement. After starting along the route, no teleport was used to reach or return from the bag. The harness triggered the pickup interaction at the bag.

| Map | Round trip | Award |
| --- | ---: | ---: |
| Mountainside | 90.92 m | 2,500P |
| Riverside | 142.92 m | 2,500P |
| Cliffside | 109.21 m | 2,500P |
| Headquarters | 64.93 m | 2,500P |
| Tutorial | 19.58 m | 2,500P |
| CleanLevel3 | 48.13 m | 2,500P |

The ladder tests positioned a player at each entrance and used the actual climb controller. All 18 ladder paths completed in both directions. Cable tests used the ride controls to check all five Mountainside lines and the training cable, including all six return winches. These checks verify individual paths and landings. They do not establish that all approaches are reachable in a live match.

At 1280 × 720 the offline lobby showed all six entries with their own screenshots. The F8 guide displayed ladder and cable labels in the live player view.

Limitations include unverified multiplayer and faults on shutdown after automated tests. The two PCs and network conditions of a real match have not been tested.
