extends "modes.gd"
## Walk each additional freight-car start using the actual host body.
const Rail = preload("../../Intruder Maps/mod/rail_cover.gd")

func run_matches():
	if not check(Network.is_host and Network.is_offline_lobby, "offline host"): return
	var misses := 0
	if not await choose_mode("FREEPLAY"): return
	for row in lobby.level_picker_vbox.get_children():
		if not row.visible or row.select_button.disabled or row.level_reference.name != "Train Heist": continue
		await load_mode(row,"FREEPLAY")
		if failed: return
		mode._on_bandit_join_button_pressed()
		await frames(6)
		mode._on_start_match_button_hold_pressed()
		await frames(9)
		mode._on_skip_button_hold_pressed()
		await frames(165)
		if not check(mode.current_phase == mode.PHASE.INGAME, "live"): return
		for lane in [[-51.5,-40.5,9.0],[-32.5,-20.25,7.5],[-32.5,-20.25,10.5],
				[-13.6,-0.3,7.5],[-13.6,-0.3,10.5]]:
			if not check(_lane(lane[0],lane[1],lane[2]), "standing aisle " + str(lane)): return
		var group: Node3D = mode.level.random_spawnpoints
		if group.get_child_count() == 0: Rail.add_pads(group)
		for pad: Spawnpoint in group.get_children():
			if not pad.name.begins_with("rail_"): continue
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
			completed += 1
			if not ok: misses += 1
			record("%s walk %s %s %.3f" % ["PASS" if ok else "BLOCKED",pad.name,pad.global_position,travel])
		mode.return_to_lobby()
		await frames(68)
	check(misses == 0 and completed == 12, "tested %d starts" % completed)

# Follow a standing capsule down each aisle, including the crossover by
# the partitions. Do not count a jump between separated pockets as a path.
func _lane(start: float, finish: float, z: float) -> bool:
	var world: PhysicsDirectSpaceState3D = mode.level.get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = 0.28
	shape.height = 1.78
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = 1
	query.shape = shape
	var reachable := []
	for column in range(roundi((finish-start)*20)+1):
		var next := []
		for row in range(-12,13):
			if column > 0 and not (row in reachable or row-1 in reachable or row+1 in reachable): continue
			query.transform.origin = Vector3(start + 0.05*column,1.48,z+0.05*row)
			if world.intersect_shape(query,1).is_empty(): next.append(row)
		if next.is_empty(): return false
		reachable = next
	return true
