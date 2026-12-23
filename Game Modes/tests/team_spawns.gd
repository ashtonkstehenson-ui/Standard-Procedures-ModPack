extends "modes.gd"
## Offline lab only. Load with -- all, a category, or a map (omit spaces).
## Physical side centers are independent of the runtime's spawn table.
const SIDES := {
	"Phil's Tower": [Vector3(3.5,10.6865,17.1), Vector3(-6.0,27.0042,-3.3)],
	"Phil's Saloon": [Vector3(6.45,0.1165,27.9), Vector3(17.2,0.5,-24.8)],
	"Phil's House": [Vector3(-7.4,63.1467,60.55), Vector3(-1.6,60.3115,-39.35)],
	"Professional": [Vector3(213.7,53.4475,-33.7), Vector3(220.8,53.4375,-46.8)],
	"Train Heist": [Vector3(0.0,0.5,9.0), Vector3(-66.9,0.5,9.0)],
	"Phil's Gas": [Vector3(36.4,39.1495,-60.8), Vector3(-25.6,39.369,2.15)],

	"Mountainside": [Vector3(201.91,49.41,-22.64), Vector3(5.8,6.19,37.1)],
	"Riverside": [Vector3(8.4,4.12,-9.6), Vector3(-54,3.5,-26.2)],
	"Cliffside": [Vector3(22.3,10,3.2), Vector3(-27.6,10,6.5)],
	"Headquarters": [Vector3(0.8,500,-2.1), Vector3(5.4,500,25.4)],
	"Tutorial": [Vector3(-11,4,12), Vector3(-22,4,11.9)],
	"CleanLevel3": [Vector3(7.4,0,9.9), Vector3(4.34,0,-9.26)],
	"Sperm Bank": [Vector3(-104.47,11.255,-30.03), Vector3(-11.3,-3.3,-4.5)]
}
const TYPES := {"objectives":["DEFUSAL","CASH RUN","BANK RAID"], "teams":["TEAM DEATHMATCH","FREEPLAY"], "hostages":["HOSTAGE","RESCUE"], "random":["GUN GAME","ARENA","UNDERCOVER"]}

func run_matches():
	if not check(not visual and Network.is_offline_lobby and Network.is_host and Network.lobby_members == [Network.steam_id], "isolated lab host"): return
	var filters := Array(args)
	filters.erase("all")
	for key in TYPES:
		filters.erase(key)
	for key in TYPES:
		if not args.has(key) and args.size() > filters.size() and not args.has("all"): continue
		for scenario in TYPES[key]:
			var rescue: bool = scenario == "RESCUE"
			var caption: String = "HOSTAGE" if rescue else scenario
			if not await choose_mode(caption): return
			if caption == "HOSTAGE":
				for setting in lobby.lobby_settings_vbox.get_children():
					if setting.has_meta("other_setting") and setting.text == "Attack/Defense Mode":
						setting.button_pressed = rescue
				lobby.sync_settings()
				await frames(4)
			var count := 0
			for row in lobby.level_picker_vbox.get_children():
				if not row.visible or row.select_button.disabled: continue
				var map_name: String = row.level_reference.name
				if filters.size() and not filters.has(map_name.replace(" ", "")): continue
				record("BEGIN " + scenario + " / " + map_name)
				await load_mode(row, caption)
				if failed: return
				if key == "random":
					var size: int = mode.level.random_spawnpoints.get_child_count()
					if map_name in SIDES and map_name != "Sperm Bank":
						check(size > 18, "expanded pool on converted map")
					check(mode.use_random_spawns and size >= 2, "scattered starts " + str(size))
				else:
					await exercise(map_name, rescue, caption)
				mode.return_to_lobby()
				await frames(64)
				if not check(lobby.visible, "clean lobby") or failed: return
				completed += 1
				count += 1
			if not filters.size():
				if not check(count == (17 if key in ["teams","random"] else 15), "all maps in " + scenario): return
	check(completed > 0, "completed " + str(completed) + " matches")

func exercise(map_name: String, rescue: bool, caption: String):
	var level: Level = mode.level
	var centers: Array = SIDES.get(map_name, [level.get_node("bandit_spawnpoints").global_position, level.get_node("police_spawnpoints").global_position])
	var reach := 6.0 if map_name in MAPS.slice(9) else 3.5
	var groups := [level.bandit_spawnpoints, level.police_spawnpoints]
	if rescue:
		groups.reverse()
		if not check(mode.other_settings["Attack/Defense Mode"] and level.hostage_spawnpoint.global_position.distance_to(centers[1]) < 4.5 and level.hostage_depot.global_position.distance_to(level.duffel_depot.global_position) < 0.1, "SMOG rescue and hostage on correct sides"): return
	if not check(not mode.use_random_spawns and level.random_spawnpoints.get_child_count() == 0, "team pools only"): return
	for side in 2:
		var valid: bool = groups[side].get_child_count() == 8
		for pad in groups[side].get_children():
			valid = valid and pad.global_position.distance_to(centers[side]) < reach
		if not check(valid, "eight pads around " + str(centers[side])): return
	if caption == "BANK RAID":
		for point in mode.homes:
			if not check(point.distance_to(centers[0]) > 4.0 and point.distance_to(mode.extraction) > mode.RADIUS, "case away from insertion and extraction"): return
	# A fake remote player has no physics owner. Run the actual local player
	# on both rosters and exercise the host respawn selector in isolation.
	if rescue: mode._on_police_join_button_pressed()
	else: mode._on_bandit_join_button_pressed()
	await frames(4)
	mode._on_start_match_button_hold_pressed()
	await frames(8)
	mode._on_skip_button_hold_pressed()
	await frames(164)
	if not check(mode.current_phase == (mode.PHASE.INGAME if caption == "FREEPLAY" else mode.PHASE.SETUP), "spawn phase"): return
	for wave in ["opening", "respawn", "all occupied"]:
		for side in 2:
			var team: int = mode.TEAM.POLICE if (side == 0) == rescue else mode.TEAM.BANDIT
			if wave != "opening" or side == 1:
				if wave == "all occupied":
					for pad in groups[side].get_children(): pad.occupy()
				mode.set_player_stat(Network.steam_id, "team", team)
				mode.respawn_player(Network.steam_id)
				await frames(74)
			var actor: Human = Globals.get_human_by_id(Network.steam_id)
			if not check(is_instance_valid(actor) and actor.alive and actor.is_grounded, wave + " grounded " + str(side)): return
			var pos := actor.hips.global_position
			var nearest := INF
			for pad in groups[side].get_children():
				nearest = minf(nearest, pos.distance_to(pad.global_position))
			if not check(actor.team == team and nearest < 1.7 and pos.distance_to(centers[side]) < reach + .5, wave + (" attacker " if side == 0 else " defender ") + str(pos)): return
