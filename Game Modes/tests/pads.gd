extends "team_spawns.gd"
## Complements the normal random selector tests. Use a one-point pool here
## to exercise clearance and footing on every pad with the local player.
func run_matches():
	if not check(not visual and Network.is_offline_lobby and Network.is_host and Network.lobby_members == [Network.steam_id], "isolated lab host"): return
	if not await choose_mode("FREEPLAY"): return
	var tested := 0
	for row in lobby.level_picker_vbox.get_children():
		if not row.visible or row.select_button.disabled: continue
		var map_name: String = row.level_reference.name
		if args.size() and not args.has("all") and not args.has(map_name.replace(" ", "")): continue
		record("BEGIN FREEPLAY / " + map_name)
		await load_mode(row, "FREEPLAY")
		if failed: return
		mode._on_bandit_join_button_pressed()
		await frames(4)
		mode._on_start_match_button_hold_pressed()
		await frames(8)
		mode._on_skip_button_hold_pressed()
		await frames(162)
		if not check(mode.current_phase == mode.PHASE.INGAME, "live"): return
		for team in [mode.TEAM.BANDIT, mode.TEAM.POLICE]:
			mode.set_player_stat(Network.steam_id, "team", team)
			var group: Node3D = mode.level.bandit_spawnpoints if team == mode.TEAM.BANDIT else mode.level.police_spawnpoints
			if not check(group.get_child_count() == 8, "eight pads"): return
			for pad in group.get_children():
				var actor: Human = mode.respawn_player(Network.steam_id, [pad])
				await frames(70)
				var valid := is_instance_valid(actor) and actor.is_grounded and actor.alive and not actor.is_ragdoll
				if is_instance_valid(actor):
					valid = valid and actor.hips.global_position.distance_to(pad.global_position) < 1.6
				check(valid, str("pad ", map_name, " ", group.name, " ", pad.name, " ", pad.global_position))
				if valid:
					var start := actor.hips.global_position
					var forward: Vector3 = pad.global_basis.z
					Input.action_press("forward")
					await frames(50)
					Input.action_release("forward")
					var travel := (actor.hips.global_position - start).dot(forward)
					check(travel > 0.2 and actor.is_grounded and not actor.is_ragdoll,
						"walk %s %s %s %.3f" % [map_name, group.name, pad.name, travel])
				tested += 1
		mode.return_to_lobby()
		await frames(64)
		check(lobby.visible, "lobby")
		completed += 1
	check(tested == completed * 16 and completed > 0, "tested " + str(tested) + " pads in " + str(completed) + " levels")
