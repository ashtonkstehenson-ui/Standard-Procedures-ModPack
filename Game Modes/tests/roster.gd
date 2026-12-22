extends "team_spawns.gd"
## Offline-only Cash Run integration test. Test the host's spawn transforms
## before physics takes over. The other 15 players are local stand-ins.
func run_matches():
	if not check(not visual and _isolated(), "isolated lab host"): return
	if not await choose_mode("CASH RUN"): return
	for row in lobby.level_picker_vbox.get_children():
		var title: String = row.level_reference.name
		if not title in SIDES: continue
		if args.size() and not args.has("all") and not args.has(title.replace(" ", "")): continue
		record("BEGIN 8v8 / " + title)
		await load_mode(row, "CASH RUN")
		if failed or not check(_isolated(), "only the offline host"): return
		mode._on_bandit_join_button_pressed()
		await frames(4)
		var ids := [Network.steam_id]
		for i in range(1, 16):
			var ident := 910110 + i
			if not check(Globals.get_player_by_id(ident) == null, "available fixture " + str(i)): break
			Globals.spawn_player(ident)
			ids.append(ident)
			mode.setup_player_stats(ident)
			mode.set_player_stat(ident, "team", mode.TEAM.BANDIT if i < 8 else mode.TEAM.POLICE)
		if not failed:
			await _waves(title, ids)
		for ident in ids.slice(1):
			var h: Human = Globals.get_human_by_id(ident)
			if is_instance_valid(h): Globals.remove_human(h)
			mode.remove_player_stats(ident)
			Globals.remove_player(ident)
		await frames(5)
		mode.return_to_lobby()
		await frames(65)
		if not check(lobby.visible and _isolated(), "back in clean lobby") or failed: return
		completed += 1
	check(completed > 0, "completed %d full-roster maps" % completed)

func _isolated() -> bool:
	return Network.is_offline_lobby and Network.is_host and Network.lobby_members == [Network.steam_id] and Globals.get_all_players().size() == 1

func _waves(title: String, ids: Array):
	mode._on_start_match_button_hold_pressed()
	await frames(8)
	mode._on_skip_button_hold_pressed()
	for t in 240:
		if Globals.get_all_humans().size() >= 16: break
		await frames(1)
	var groups := [mode.level.bandit_spawnpoints, mode.level.police_spawnpoints]
	for wave in 2:
		if wave == 1:
			await frames(15)
			# Simulate the exhausted-pool fallback on both sides. Reuse
			# is expected here. Crossing into the enemy pool is a failure.
			for group in groups:
				for pad in group.get_children(): pad.occupy()
			mode.respawn_all_players()
		await frames(1)
		var seen := {}
		var valid := [0, 0]
		for idx in ids.size():
			var h: Human = Globals.get_human_by_id(ids[idx])
			if not is_instance_valid(h): continue
			var side := 0 if idx < 8 else 1
			var pos := h.hips.global_position
			var expected_team := GamemodeManager.TEAM.BANDIT if side == 0 else GamemodeManager.TEAM.POLICE
			if h.team != expected_team or pos.distance_to(SIDES[title][side]) >= 4.0: continue
			for pad in groups[side].get_children():
				# The host adds half a metre above the selected marker.
				if (pad.global_position + Vector3.UP * 0.5).distance_to(pos) < 0.2:
					seen[pad] = true
					valid[side] += 1
					break
		check(valid == [8, 8], "%s wave %d correct team pads %s" % [title, wave, valid])
		if wave == 0: check(seen.size() == 16, "%s distinct pads %d" % [title, seen.size()])
	await frames(22)
