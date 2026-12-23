extends "modes.gd"
## Offline SP Pack Lab only. Run with -- all, -- arena, -- guns, or add map
## names without spaces. The three other players have no remote physics owner.
## Sample their opening poses at teleport and test landing with the local body.
const GUESTS := [913701, 913702, 913703]

func run_matches():
	if not check(not visual and _isolated(), "isolated lab host"): return
	var filters := Array(args)
	for key in ["all", "arena", "guns"]: filters.erase(key)
	for caption in ["ARENA", "GUN GAME"]:
		var guns: bool = caption == "GUN GAME"
		if args.has("guns") != args.has("arena") and args.has("guns") != guns: continue
		if not await choose_mode(caption): return
		if guns: get_node("/root/GameModes").set_rules(caption, {"respawn":1.0})
		var count := 0
		var offered := 0
		for row in lobby.level_picker_vbox.get_children():
			if not row.visible or row.select_button.disabled: continue
			offered += 1
			var title: String = row.level_reference.name
			if filters.size() and not filters.has(title.replace(" ", "")): continue
			record("BEGIN %s / %s" % [caption, title])
			await load_mode(row, caption)
			if failed or not check(_isolated(), "only local player connected"): return
			mode._on_bandit_join_button_pressed()
			await frames(4)
			for id in GUESTS:
				Globals.spawn_player(id)
				mode.setup_player_stats(id)
				mode.set_player_stat(id, "team", mode.TEAM.BANDIT)
			await _exercise(guns)
			for id in GUESTS:
				var guest: Human = Globals.get_human_by_id(id)
				if is_instance_valid(guest): Globals.remove_human(guest)
				mode.remove_player_stats(id)
				Globals.remove_player(id)
			await frames(5)
			mode.return_to_lobby()
			await frames(65)
			if not check(lobby.visible and _isolated(), "clean lobby") or failed: return
			count += 1
			completed += 1
		if filters.is_empty() and not check(count == offered and count >= 17, "all maps in " + caption): return
	check(completed > 0, "completed %d spacing matches" % completed)

func _isolated() -> bool:
	return Network.is_offline_lobby and Network.is_host and Network.lobby_members == [Network.steam_id] and Globals.get_all_players().size() == 1

func _nearest(pos: Vector3, others: Array) -> float:
	var result := INF
	for other in others:
		result = minf(result, pos.distance_to(other))
	return result

func _best(pads: Array, others: Array) -> float:
	var result := 0.0
	for point in pads:
		result = maxf(result, _nearest(point.global_position + Vector3.UP * 0.5, others))
	return result

func _exercise(guns: bool):
	mode._on_start_match_button_hold_pressed()
	await frames(8)
	mode._on_skip_button_hold_pressed()
	if guns:
		await frames(105)
		if not check(mode.current_phase == mode.PHASE.SETUP, "Gun Game setup"): return
		mode._on_skip_button_hold_pressed()
	for tick in 240:
		if is_instance_valid(Globals.get_human_by_id(GUESTS.back())): break
		await frames(1)
	var pads: Array = mode.level.random_spawnpoints.get_children()
	if not check(pads.size() >= 4, "%d FFA spawn points" % pads.size()): return
	var opening := []
	for actor in Globals.get_all_humans():
		if actor.id != Network.steam_id and not actor.id in GUESTS: continue
		if not check(actor.team == mode.TEAM.BANDIT and actor.alive, "live FFA participant"): return
		var pos := actor.hips.global_position
		if not opening.is_empty():
			var actual := _nearest(pos, opening)
			var best := _best(pads, opening)
			if not check(actual >= minf(4.0, best) - 0.20 and actual > 0.5,
					"opening #%d nearest %.2f m, best %.2f m" % [opening.size() + 1, actual, best]): return
		opening.append(pos)
	if not check(opening.size() == 4, "four distinct opening participants"): return
	await frames(85)
	human = Globals.get_human_by_id(Network.steam_id)
	if not check(is_instance_valid(human) and human.alive and human.is_grounded, "local opening landing"): return
	# Arena drops players during setup. Keep that phase for the direct host
	# respawn probe. Gun Game also tests its timed death and re-equip path.
	if guns:
		if not check(mode.current_phase == mode.PHASE.INGAME and mode.RESPAWN == 1.0, "active timed respawn"): return
		# Exclude the solo target. The three same-side contestants must count
		# as opponents even with no one on the opposite team.
		if is_instance_valid(mode.practice_target):
			Globals.remove_human(mode.practice_target)
			mode.practice_target = null
			await frames(4)
	elif not check(mode.current_phase == mode.PHASE.SETUP, "Arena setup"): return
	var first: Spawnpoint = pads.front()
	for pad in pads:
		pad.occupancy_timer.stop()
		if not pad.is_occupied(): first = pad
	var second := first
	for pad in pads:
		if first.global_position.distance_to(pad.global_position) > first.global_position.distance_to(second.global_position):
			second = pad
	await _challenge(pads, first, false, false)
	if not failed: await _challenge(pads, second, true, guns)

func _challenge(pads: Array, anchor: Spawnpoint, exhausted: bool, timed: bool):
	var uid := Network.steam_id
	if timed:
		human.RPC_kill(uid)
		await frames(56)
		if not check(mode.respawning.has(uid), "queued real Gun Game death"): return
	# Place three existing players near a pad. The tempting close pad has
	# no cooldown on pass one. Pass two exhausts every occupancy timer.
	var others := []
	for i in GUESTS.size():
		var guest: Human = Globals.get_human_by_id(GUESTS[i])
		if not check(is_instance_valid(guest) and guest.alive, "live same-side opponent"): return
		var pos := anchor.global_position + Vector3(1.8, 0.5, float(i - 1) * 0.8)
		guest.RPC_teleport_to(uid, pos, Vector3.ZERO)
		others.append(guest.hips.global_position)
	for pad in pads: pad.occupy()
	if not exhausted: anchor.occupancy_timer.stop()
	var best := _best(pads, others)
	if timed:
		for tick in 30:
			if not mode.respawning.has(uid): break
			await frames(1)
		human = Globals.get_human_by_id(uid)
	else:
		human = mode.respawn_player(uid)
	if not check(is_instance_valid(human) and human.alive and human.team == mode.TEAM.BANDIT, "live replacement"): return
	var selected := human.hips.global_position
	var gap := _nearest(selected, others)
	var trial := "exhausted" if exhausted else "cooldown"
	if not check(gap >= minf(4.0, best) - 0.25,
			"%s nearest %.2f m, best %.2f m, spawn %s" % [trial, gap, best, selected]): return
	await frames(85)
	if not check(is_instance_valid(human) and human.alive and human.is_grounded and not human.is_ragdoll
			and human.hips.global_position.distance_to(selected) < 1.6, trial + " local landing"): return
	if timed:
		check(mode.issued.has(uid) and mode.issued[uid][0].is_attached and mode.bandage_count(uid) == 1, "weapon and bandage after respawn")
