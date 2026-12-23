extends "modes.gd"
## Isolate each additional marker with the native one-pad override and walk
## the actual player forwards. Freeplay has no setup freeze or score limit.
const Spacing = preload("../mod/spawn_spacing.gd")
func run_matches():
	if not check(not visual and Network.is_offline_lobby and Network.lobby_members == [Network.steam_id], "isolated"): return
	if not await choose_mode("FREEPLAY"): return
	var count := 0
	var misses := 0
	for row in lobby.level_picker_vbox.get_children():
		if not row.visible or row.select_button.disabled: continue
		var title: String = row.level_reference.name
		if args.size() and not args.has("all") and not args.has(title.replace(" ", "")): continue
		await load_mode(row,"FREEPLAY")
		if failed: return
		mode._on_bandit_join_button_pressed()
		await frames(4)
		mode._on_start_match_button_hold_pressed()
		await frames(8)
		mode._on_skip_button_hold_pressed()
		await frames(162)
		if not check(mode.current_phase == mode.PHASE.INGAME, "live"): return
		var pads: Array = []
		if args.has("bearings"):
			var starts := []
			for v in preload("../mod/opening.gd").ANGLES.get(title,[]):
				starts.append(Vector4(v.x,v.y-.10,v.z,rad_to_deg(v.w)))
			Spacing.add_starts(mode.level.random_spawnpoints,starts)
			pads = mode.level.random_spawnpoints.get_children()
		elif args.has("bases"):
			for group in [mode.level.bandit_spawnpoints,mode.level.police_spawnpoints]:
				var extra := Spacing.reserves(mode.level, group)
				if not check(extra.size() > 0,"reserves for " + str(group.name)): return
				pads.append_array(extra)
		else:
			Spacing.prepare_arena(mode.level)
			pads = mode.level.random_spawnpoints.get_children()
		for pad in pads:
			var actor: Human = mode.respawn_player(Network.steam_id, [pad])
			await frames(70)
			var ok := is_instance_valid(actor) and actor.is_grounded and actor.alive and not actor.is_ragdoll
			var travel := -1.0
			if ok and actor.hips.global_position.distance_to(pad.global_position) < 1.6:
				var pos := actor.hips.global_position
				Input.action_press("forward")
				await frames(50)
				Input.action_release("forward")
				travel = (actor.hips.global_position - pos).dot(pad.global_basis.z)
				ok = travel > 0.2 and actor.is_grounded and not actor.is_ragdoll and actor.alive
			else:
				ok = false
			count += 1
			if not ok: misses += 1
			record("%s walk %s %s %s %.3f" % ["PASS" if ok else "BLOCKED",title,str(pad.get_parent().name)+"/"+str(pad.name),pad.global_position,travel])
		mode.return_to_lobby()
		await frames(65)
		completed += 1
	check(misses == 0 and completed > 0, "tested %d starts in %d levels, %d blocked" % [count,completed,misses])
