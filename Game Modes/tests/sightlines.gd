extends "modes.gd"
## No fictitious Steam accounts. A real local player respawns against a
## standing Human in the map's own collision world. Run -- all or map names.
const Spacing = preload("../mod/spawn_spacing.gd")
var space: PhysicsDirectSpaceState3D
var transparent: Array[RID] = []

func run_matches():
	if not check(Network.is_offline_lobby and Network.is_host and Network.lobby_members == [Network.steam_id], "offline host"): return
	if not await choose_mode("ARENA"): return
	for row in lobby.level_picker_vbox.get_children():
		if not row.visible or row.select_button.disabled: continue
		var title: String = row.level_reference.name
		if args.size() and not args.has("all") and not args.has(title.replace(" ", "")): continue
		record("BEGIN " + title)
		await load_mode(row, "ARENA")
		if failed: return
		mode._on_bandit_join_button_pressed()
		await frames(6)
		mode._on_start_match_button_hold_pressed()
		await frames(9)
		mode._on_skip_button_hold_pressed()
		await frames(135)
		if not check(mode.current_phase == mode.PHASE.SETUP, "Arena setup"): return
		space = mode.level.get_world_3d().direct_space_state
		transparent.clear()
		for group in ["setupbarrier", "workshop_window"]:
			for body in get_tree().get_nodes_in_group(group):
				if body is CollisionObject3D: transparent.append(body.get_rid())
		var points: Array = mode.level.random_spawnpoints.get_children()
		var cover := _challenge(points, true)
		# On the train, the closed carriage doors can hide every pad
		# beyond the camper's car. The independent turn challenge below
		# still demands that a shorter unseen route beat a longer one.
		if cover.is_empty() and title == "Train Heist":
			cover = _challenge(points, true, false)
		var turn := _challenge(points, false)
		if not check(not cover.is_empty(), "map has a visible and a screened route"): return
		if not check(not turn.is_empty(), "map has two opposite open bearings"): return
		if title == "Street":
			# Even solid transparent glazing must not be treated as cover.
			var pane := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(0.5, 3.0, 0.5)
			shape.shape = box
			pane.add_child(shape)
			mode.level.add_child(pane)
			pane.add_to_group("workshop_window")
			var a: Vector3 = cover[0].global_position + Vector3.UP * 1.45
			var b: Vector3 = cover[1].global_position + Vector3.UP * 1.45
			pane.global_position = a.lerp(b, 0.5)
			await frames(3)
			var obstruction := PhysicsRayQueryParameters3D.create(a,b,1)
			obstruction.exclude = transparent
			if not check(space.intersect_ray(obstruction).get("collider") == pane, "window blocks physical ray"): return
			var sight := Spacing.Sightlines.new(mode.level)
			sight.views.append(Transform3D(Basis(Vector3.UP,cover[3]),a))
			if not check(sight.watchers(cover[1].global_position) == 1,"camper sees through pane"): return
			pane.queue_free()
			await frames(2)
		var watcher: Human = Globals.spawn_human(0, mode.TEAM.BANDIT)
		watcher.enable_brainless = true
		var uid := Network.steam_id
		watcher.RPC_setup(uid, false, false, false, false, false)
		if not check(watcher.id != uid,"distinct participant"): return
		# A same-frame spawn must use the teleport yaw immediately.
		watcher.RPC_teleport_to(uid, cover[0].global_position+Vector3.UP*0.5, Vector3(0, cover[3], 0))
		var before := Spacing.pool(mode, uid, [cover[1],cover[2]])
		if not check(before == [cover[2]], "same-wave arrival avoids watched marker"): return
		# Turn the first arrival away and give the watched pad an inbound
		# heading. This would expose the first arrival if selected.
		var first_yaw: float = cover[1].global_rotation.y
		var second_yaw: float = cover[2].global_rotation.y
		watcher.pivot.global_rotation.y = cover[3] + PI
		cover[1].global_rotation.y = cover[3] + PI
		cover[2].global_rotation.y = cover[3]
		var reciprocal := Spacing.pool(mode, uid, [cover[1],cover[2]])
		cover[1].global_rotation.y = first_yaw
		cover[2].global_rotation.y = second_yaw
		if not check(reciprocal == [cover[2]], "same-wave arrival protects first player"): return
		# A remote avatar's head has turned since spawning. The stale pivot
		# deliberately points away, so using it here must fail this case.
		_aim(watcher, turn[0], turn[1])
		var pair := [turn[1], turn[2]]
		if not check(Spacing.pool(mode, uid, pair) == [turn[2]],"away from live gaze"): return
		_aim(watcher, turn[0], turn[2])
		if not check(Spacing.pool(mode, uid, pair) == [turn[1]],"turnaround reverses selection"): return
		_aim(watcher, cover[0], cover[1])
		cover[1].occupancy_timer.stop()
		cover[2].occupy()
		var all: Spawnpoint = Spacing.pool(mode, uid)[0]
		var facing := watcher.head.global_basis.z.normalized()
		var eye := watcher.eyespoint.global_position
		if not check(not _visible(eye, facing, all), "unrestricted pool avoids sightline"): return
		human = mode.respawn_player(uid, [cover[1], cover[2]])
		if not check(is_instance_valid(human), "live replacement"): return
		var foot := human.hips.global_position - Vector3.UP * 0.5
		var from: Vector3 = cover[0].global_position
		if not check(foot.distance_to(cover[2].global_position) < 0.1, "%s shielded %.2f m over exposed %.2f m" % [title, foot.distance_to(from), from.distance_to(cover[1].global_position)]): return
		Globals.remove_human(watcher)
		await frames(85)
		if not check(human.alive and human.is_grounded and not human.is_ragdoll, "safe landing"): return
		mode.return_to_lobby()
		await frames(68)
		if not check(lobby.visible, "lobby"): return
		completed += 1
	check(completed >= (17 if args.has("all") else 1), "completed %d sightline matches" % completed)

func _aim(watcher: Human, origin: Spawnpoint, target: Spawnpoint):
	var eye := origin.global_position + Vector3.UP * 1.45
	var direction := origin.global_position.direction_to(target.global_position)
	direction.y = 0.0
	var basis := Basis.looking_at(direction.normalized(), Vector3.UP, true)
	watcher.pivot.global_basis = basis.rotated(Vector3.UP, PI)
	watcher.hips.global_position = origin.global_position + Vector3.UP * 0.5
	watcher.head.global_basis = basis
	watcher.head.global_position += eye - watcher.eyespoint.global_position

# The oracle builds its own queries, independent of the runtime selector.
func _clear(a: Vector3, b: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(a,b,1)
	query.exclude = transparent
	return space.intersect_ray(query).is_empty()

func _visible(eye: Vector3, direction: Vector3, point: Spawnpoint) -> bool:
	for y in [0.5, 0.95, 1.45]:
		var target := point.global_position + Vector3.UP * float(y)
		if eye.direction_to(target).dot(direction) < 0.25: continue
		if _clear(eye, target): return true
	return false

func _challenge(points: Array, cover_test: bool, closer := true) -> Array:
	# Locate actual markers, favoring a case where the selector must
	# trade distance for cover or a safe bearing.
	for origin: Spawnpoint in points:
		var pos := origin.global_position
		var eye := pos + Vector3.UP * 1.45
		for direct: Spawnpoint in points:
			var direction := direct.global_position - pos
			var distance := direction.length()
			direction.y = 0
			if direction.length() < 5: continue
			direction = direction.normalized()
			if not _visible(eye,direction,direct): continue
			if cover_test and not _clear(eye, direct.global_position + Vector3.UP*1.45): continue
			for alternate: Spawnpoint in points:
				var gap := pos.distance_to(alternate.global_position)
				if gap < 4.25 or (closer and gap > distance - 0.25): continue
				var other := alternate.global_position - pos
				other.y = 0
				if other.length() < 4: continue
				other = other.normalized()
				if cover_test:
					if direction.dot(other) < 0.65: continue
					if _visible(eye,direction,alternate): continue
				else:
					if direction.dot(other) > -0.5 or not _visible(eye,other,alternate): continue
				return [origin,direct,alternate,atan2(direction.x,direction.z)]
	return []
