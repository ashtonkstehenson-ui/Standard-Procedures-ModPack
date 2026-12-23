extends "modes.gd"
## One real player, 15 local same-side Humans. All selections are in one
## frame before physics overlap lists update. No other Steam clients.
const Spacing = preload("../mod/spawn_spacing.gd")

func run_matches():
	if not check(Network.is_offline_lobby and Network.lobby_members == [Network.steam_id], "isolated"): return
	for caption in ["ARENA", "GUN GAME"]:
		if not await choose_mode(caption): return
		for row in lobby.level_picker_vbox.get_children():
			if not row.visible or row.select_button.disabled: continue
			var title: String = row.level_reference.name
			if args.size() and not args.has("all") and not args.has(title.replace(" ", "")): continue
			await load_mode(row, caption)
			if failed: return
			mode._on_bandit_join_button_pressed()
			await frames(5)
			mode._on_start_match_button_hold_pressed()
			await frames(8)
			mode._on_skip_button_hold_pressed()
			await frames(120)
			if caption == "GUN GAME":
				mode._on_skip_button_hold_pressed()
				await frames(95)
				if is_instance_valid(mode.practice_target):
					Globals.remove_human(mode.practice_target)
					mode.practice_target = null
					await frames(5)
			var pads: Array = mode.level.random_spawnpoints.get_children()
			var uid := Network.steam_id
			var occupied: Array[Vector3] = []
			var guests: Array[Human] = []
			var gap := INF
			var worst := 0.0
			for index in 16:
				var avatar: Human
				if index < 15:
					var pad: Spawnpoint = Spacing.pool(mode, uid)[0]
					avatar = Globals.spawn_human(0, mode.TEAM.BANDIT)
					avatar.enable_brainless = true
					avatar.RPC_setup(uid,false,false,false,false,false)
					avatar.RPC_teleport_to(uid,pad.global_position+Vector3.UP*0.5,pad.global_rotation)
					guests.append(avatar)
					pad.occupy()
				else:
					avatar = mode.respawn_player(uid)
				if not check(is_instance_valid(avatar) and avatar.alive, "live %d" % (index+1)): return
				var here := avatar.hips.global_position
				if index > 0:
					var possible := 0.0
					for p in pads:
						possible = maxf(possible,Spacing.nearest(p.global_position + Vector3.UP*0.5, occupied))
					var distance := Spacing.nearest(here, occupied)
					gap = minf(distance, gap)
					worst = maxf(worst, possible-distance)
				occupied.append(here)
			if not check(gap >= 1.8 and worst < 0.06, "16 players %s %s min %.2f m loss %.2f m" % [caption,title,gap,worst]): return
			for actor in guests: Globals.remove_human(actor)
			await frames(85)
			human = Globals.get_human_by_id(uid)
			if not check(is_instance_valid(human) and human.is_grounded and human.alive, "sixteenth player landed"): return
			mode.return_to_lobby()
			await frames(68)
			completed += 1
	check(completed > 0, "completed %d crowded lobbies" % completed)
