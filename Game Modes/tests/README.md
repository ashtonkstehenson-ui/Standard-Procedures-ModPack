# Game mode regression tests

Use the private SP Pack Lab profile, the matching six autoloads, MP_RESULTS, a fixed 60 FPS and an isolated copy of the prepared game. Load one test at a time as the last autoload and require process exit 0, RESULT complete and no script errors. Never attach test scripts to a public lobby.

## Lobby IDs

Run `lobby_ids.gd` without arguments. It checks the combined protocol, locked host controls, native invite signal connection and all 52 added mode/map combinations in the offline picker. It compares the reordered rows and host labels with the numeric IDs used by the 1.0.8 lobby browser. Public listings and actual Steam invites require separate live testing.

## Rounds and equipment

Run `round_gear.gd -- all` with at least 25,000 frames. Use `arena`, `bomb`, `cash`, `raid`, `tdm` or `hostage` for one suite. Arena checks the winner's 200 P floor, loser and tie salaries, a fired pistol, spent shotgun shells, partial spares and medical supplies, dropped gear, fittings, goggles, buying after survival and the next starter after death. Team rounds check equipment, mission resets, team changes and larger payouts. The headless test supplies a blank newspaper photo because the renderer has no camera image.

## Spawning

- `arena_spacing.gd -- all` exercises four same-side players in Arena and Gun Game. Only the nearby marker is fresh in one trial and all cooldowns are active in the other. Gun Game uses a real death, the respawn timer and gear restoration.
- `crowd.gd -- all` uses fifteen local human stand-ins and a real final spawn within the same frame. Measure each placement against the best available distance.
- `spacing_rules.gd` exercises all ten modes on Street. `reinforcements.gd -- all` puts an opposing human on each base in turn in live Freeplay.
- `team_spawns.gd`, `roster.gd`, `pads.gd` and `vip.gd` cover the assigned side, full teams, walking from team pads and VIP reinforcement waves.
- `spread_walk.gd -- all` and `spread_walk.gd -- all bases` check landing, survival and forward travel from each added position.

To review new positions, save the output of `survey.gd -- all` and `survey.gd -- all bases` to two separate directories. Run `python bake_starts.py ARENA_DIRECTORY BASE_DIRECTORY`, review the generated table and rerun both walking probes. Update any exclusions for the new survey. Only the checked-in coordinates ship. No runtime floor scan is needed.

Offline participants exercise the host's placements. They do not simulate network latency or a second Steam client.
