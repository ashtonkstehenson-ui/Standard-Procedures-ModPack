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
			var watched := 0
			var transparent: Array[RID] = []
			for group in ["setupbarrier", "workshop_window"]:
				for pane in get_tree().get_nodes_in_group(group):
					if pane is CollisionObject3D: transparent.append(pane.get_rid())
			var arrivals: Array[Transform3D] = []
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
					# Unseen markers can outrank a more distant exposed one.
					# Require separation from a body before accepting cover.
					var required := 4.0 if possible >= 4.0 else minf(2.0, possible)
					worst = maxf(worst, required-distance)
					if possible >= 2:
						var danger := _seen(here, arrivals, transparent)
						if danger > 0:
							watched += 1
							for p in pads:
								var other: Vector3 = p.global_position + Vector3.UP * 0.5
								if Spacing.nearest(other, occupied) < required: continue
								if _seen(other, arrivals, transparent) < danger:
									check(false,"avoidable sightline in %s %s #%d" % [caption,title,index+1])
									return
				occupied.append(here)
				arrivals.append(Transform3D(avatar.pivot.global_basis, here + Vector3.UP * 0.95))
			record("%s %s unavoidable watched starts %d/16" % [caption,title,watched])
			if not check(gap >= 1.8 and worst < 0.06, "16 players %s %s min %.2f m clearance shortfall %.2f m" % [caption,title,gap,worst]): return
			for actor in guests: Globals.remove_human(actor)
			await frames(85)
			human = Globals.get_human_by_id(uid)
			if not check(is_instance_valid(human) and human.is_grounded and human.alive, "sixteenth player landed"): return
			mode.return_to_lobby()
			await frames(68)
			completed += 1
	check(completed >= (34 if args.has("all") else 1), "completed %d crowded lobbies" % completed)

# Rebuild the first-frame sightlines from the physical teleports, without
# calling the selector. Count a watcher only once if several rays connect.
func _seen(hips: Vector3, arrivals: Array[Transform3D], transparent: Array[RID]) -> int:
	var world: PhysicsDirectSpaceState3D = mode.level.get_world_3d().direct_space_state
	var count := 0
	for view in arrivals:
		for height in [0.0, 0.45, 0.95]:
			var target := hips + Vector3.UP * float(height)
			if view.basis.z.dot(view.origin.direction_to(target)) < 0.25: continue
			var ray := PhysicsRayQueryParameters3D.create(view.origin, target, 1)
			ray.exclude = transparent
			if world.intersect_ray(ray).is_empty():
				count += 1
				break
	return count
