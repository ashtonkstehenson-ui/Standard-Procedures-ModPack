extends "modes.gd"
## Developer survey for potential arena pads. Only expand over clear, connected floor
## from the map's own player starts or tested bomb sites. Never use untested points at runtime.
const Sites = preload("../mod/sites.gd")
const STEP := 0.75
var physics: PhysicsDirectSpaceState3D
var query := PhysicsShapeQueryParameters3D.new()

func run_matches():
	for ref in Globals.gamemode_references:
		if ref:
			record("REF %s %s" % [ref.name, ref.gamemode_scene.resource_path])
	var bases := args.has("bases")
	var caption := "FREEPLAY" if bases else "ARENA"
	if not await choose_mode(caption): return
	var box := BoxShape3D.new()
	box.size = Vector3(0.72, 1.79, 0.72)
	query.shape = box
	query.collision_mask = 1
	for row in lobby.level_picker_vbox.get_children():
		if not row.visible or row.select_button.disabled: continue
		var title: String = row.level_reference.name
		if args.size() and not args.has("all") and not args.has(title.replace(" ", "")): continue
		await load_mode(row,caption)
		if failed: return
		physics = mode.level.get_world_3d().direct_space_state
		if bases:
			mode._on_bandit_join_button_pressed()
			await frames(5)
			mode._on_start_match_button_hold_pressed()
			await frames(8)
			mode._on_skip_button_hold_pressed()
			await frames(160)
			if not check(mode.current_phase == mode.PHASE.INGAME,"live"): return
			for group in [mode.level.bandit_spawnpoints,mode.level.police_spawnpoints]:
				var marks: Array[Vector3] = []
				for pad in group.get_children(): marks.append(pad.global_position)
				survey(title+"_"+group.name, marks, [])
		else:
			var anchors: Array[Vector3] = []
			for pad in mode.level.random_spawnpoints.get_children():
				if not pad.name.begins_with("spread_") and not pad.name.begins_with("gun_site_"):
					anchors.append(pad.global_position)
			survey(title, anchors, Sites.for_map(title))
		mode.return_to_lobby()
		await frames(60)
		completed += 1
	check(completed > 0, "surveyed " + str(completed))

func ray(a: Vector3, b: Vector3) -> Dictionary:
	return physics.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1))

func clear(p: Vector3) -> bool:
	query.transform = Transform3D(Basis.IDENTITY,p+Vector3.UP*1.04)
	return physics.intersect_shape(query, 1).is_empty()

func floor_at(p: Vector3) -> Vector3:
	var hit := ray(p+Vector3.UP*0.42,p-Vector3.UP*0.78)
	if hit.is_empty() or hit.normal.y < 0.84: return Vector3.INF
	return hit.position

func survey(title: String, anchors: Array[Vector3], sites: Array[Vector3]):
	var seeds := anchors + sites
	var todo := []
	var visited := {}
	for seed in seeds:
		todo.append(seed)
	var data := []
	var i := 0
	while i < todo.size() and visited.size() < 22000:
		var near: Vector3 = todo[i]
		i += 1
		var spot := floor_at(near)
		if not spot.is_finite(): continue
		var key := (spot/STEP).round()
		if visited.has(key): continue
		visited[key] = true
		if not clear(spot): continue
		var open := 0
		var yaw := 0.0
		var best := 0.0
		for k in 8:
			var a := k*PI/4
			var step := Vector3(sin(a),0,cos(a))*STEP
			var neighbor := floor_at(spot+step)
			if not neighbor.is_finite() or absf(neighbor.y-spot.y) > 0.3: continue
			if not clear(spot.lerp(neighbor,0.5)) or not clear(neighbor): continue
			if not ray(spot+Vector3.UP, neighbor+Vector3.UP).is_empty(): continue
			if not visited.has((neighbor/STEP).round()):
				var nearby := false
				for origin in seeds:
					if neighbor.distance_to(origin) < (12.0 if args.has("bases") else 19.0):
						nearby = true
						break
				if nearby: todo.append(neighbor)
			open += 1
			var reach := 1.0
			for j in range(2,6):
				var far := floor_at(spot+step*j)
				if not far.is_finite() or absf(far.y-spot.y)>0.25 or not clear(far): break
				if not ray(spot+Vector3.UP,far+Vector3.UP).is_empty(): break
				reach += 1
			if reach > best:
				yaw = a
				best = reach
		if open < 4 or best < 3: continue
		var good := true
		for k in 8:
			var a := k*PI/4
			var edge := floor_at(spot+Vector3(sin(a),0,cos(a))*0.46)
			if not edge.is_finite() or absf(edge.y-spot.y)>0.08: good = false
		if good: data.append([spot.x,spot.y,spot.z,roundi(rad_to_deg(yaw)),open,best])
	var report_data := {"existing": [],"cells":data}
	for p in seeds: report_data.existing.append([p.x,p.y,p.z])
	var f := FileAccess.open(root.path_join(title+".json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report_data))
	f.close()
	record("GRID %s %d %d" % [title,visited.size(),data.size()])
