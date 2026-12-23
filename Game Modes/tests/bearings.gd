extends "modes.gd"
## Offline survey only. Find clear initial bearings, avoiding the other
## scattered markers and retaining at least a short walk forward.
const Spacing = preload("../mod/spawn_spacing.gd")
func run_matches():
	if not await choose_mode("ARENA"):return
	var rows := {}
	for row in lobby.level_picker_vbox.get_children():
		if not row.visible or row.select_button.disabled: continue
		var title: String = row.level_reference.name
		if title=="Train Heist":continue
		await load_mode(row,"ARENA")
		if failed:return
		mode._on_bandit_join_button_pressed()
		await frames(6)
		mode._on_start_match_button_hold_pressed()
		await frames(9)
		mode._on_skip_button_hold_pressed()
		await frames(125)
		var sight := Spacing.Sightlines.new(mode.level)
		var pads: Array = mode.level.random_spawnpoints.get_children()
		var cap := CapsuleShape3D.new()
		cap.height = 1.68
		cap.radius = .34
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = cap
		query.collision_mask = 1
		query.exclude = sight.ray.exclude
		var starts := []
		for p in pads:
			var foot: Vector3 = p.global_position
			var eye := foot+Vector3.UP*1.45
			var exposed: Array[Vector3] = []
			for other in pads:
				if other==p:continue
				for height in [1.45,.95,.5]:
					sight.ray.from=eye
					sight.ray.to=other.global_position+Vector3.UP*height
					if sight.physics.intersect_ray(sight.ray).is_empty():
						exposed.append(eye.direction_to(sight.ray.to))
						break
			var score := INF
			var heading:float = p.global_rotation.y
			for i in 32:
				var a: float = p.global_rotation.y+TAU*i/32
				var direction := Vector3(sin(a),0,cos(a))
				var risk := 0.0
				for other in exposed:
					if direction.dot(other)>.2: risk+=1.0
				var cost := risk+absf(angle_difference(a,p.global_rotation.y))*.085
				if cost>=score:continue
				if i>0:
					query.transform.origin=foot+Vector3.UP*.91+direction*.69
					if not sight.physics.intersect_shape(query,1).is_empty():continue
					sight.ray.from=foot+direction*.72+Vector3.UP*.28
					sight.ray.to=sight.ray.from-Vector3.UP*.65
					if sight.physics.intersect_ray(sight.ray).is_empty():continue
					sight.ray.from=eye
					sight.ray.to=eye+direction*2.85
					if not sight.physics.intersect_ray(sight.ray).is_empty():continue
				heading = a
				score = cost
			if absf(angle_difference(heading,p.global_rotation.y))>.01:
				starts.append([foot.x,foot.y,foot.z,wrapf(heading,-PI,PI)])
		rows[title] = starts
		record("CHOICES "+title+" "+str(starts.size()))
		mode.return_to_lobby()
		await frames(59)
		var f := FileAccess.open(root.path_join("headings.json"),FileAccess.WRITE)
		f.store_string(JSON.stringify(rows))
		f.close()
	check(rows.size()==16,"compiled opening directions")

