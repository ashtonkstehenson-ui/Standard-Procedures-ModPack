extends "modes.gd"

func run_matches():
	if not await choose_mode("BANK RAID"):return
	for row in lobby.level_picker_vbox.get_children():
		var title: String = row.level_reference.name
		if title not in MAPS.slice(9): continue
		var slug: String = row.level_reference.get_meta("map_pack_id","")
		if slug=="trainheist" or (args.size() and not args.has(slug) and not args.has("all")):continue
		await load_mode(row,"BANK RAID")
		if failed: return
		mode._on_bandit_join_button_pressed()
		await frames(6)
		mode._on_start_match_button_hold_pressed()
		await frames(9)
		mode._on_skip_button_hold_pressed()
		await frames(148)
		mode._on_skip_button_hold_pressed()
		await frames(60)
		var w = mode.level.map.get_node("Mechanisms")
		human = Globals.get_human_by_id(Network.steam_id)
		if not check(human and human.alive and mode.current_phase==mode.PHASE.INGAME,"live "+slug):return
		human.RPC_disarm(Network.steam_id)
		await frames(15)
		if slug == "saloon":
			var at := Vector3(-10,1.1,-69.55)
			if not check(not mode.in_exit(at),"no early train extraction"):return
			mode.round_timer.start(34)
			await frames(8)
			if not check(mode.in_exit(at) and mode.depot_station.visible and mode.in_exit(mode.extraction),"train and normal exits live"):return
			if not check(not mode.in_exit(at+Vector3.RIGHT*8) and not mode.in_exit(at+Vector3.UP*5),"station respects bounds"):return
		for i in w.actions.size():
			var a: Dictionary = w.actions[i]
			if a.has("on") or a.items.is_empty(): continue
			var key := int(a.items[0])
			var role: String = a.get("role","")
			var guarded := role in ["defense","secure","upper"]
			human.team = mode.TEAM.POLICE if guarded else mode.TEAM.BANDIT
			if role in ["bypass","hack"]:w.pose(key,1.0,0)
			var target: Vector3 = w._v(a.at)
			var off := Vector3(-.67,0,0) if role in ["upper","shaft"] else Vector3.ZERO
			if role == "access": off = Vector3(0,1,0)
			var p := choose_stand(target,role)
			if not p.is_finite():
				record("no stand "+str(a.title)+" "+str(target))
				p=target+off-Vector3.UP*.38
			human.RPC_teleport_to(Network.steam_id,p,Vector3.ZERO)
			await frames(32)
			var old: float = w.targets[key]
			record(str([a.title,human.alive,human.authority,human.is_stunned,human.is_bound,human.is_arrested,human.head.global_position.distance_to(target),w._busy(key),w._denial(human,a),human.head.global_position,target]))
			var okay: bool = w._denial(human,a).is_empty()
			if a.has("note"):
				w.RPC_use(Network.steam_id,i,false,"zz")
				if not check(w.targets[key]==old,"keypad rejects wrong code"):return
				w.RPC_use(Network.steam_id,i,false,w._code(i))
			else:
				w.handles[i][0].interacted_with.emit(human,false)
			await frames(2)
			if not check(okay and w.targets[key]!=old,"switch "+slug+" "+str(i)+" "+a.title+" / "+str(key)):return
			if role in ["hack","secure"]:
				if not check(not w._denial(human,a).is_empty(),"one use per round"):return
			w._reset_all()
			await frames(2)
		human.team = mode.TEAM.BANDIT
		mode.return_to_lobby()
		await frames(64)
		completed+=1
	check(completed>0,"completed "+str(completed)+" device maps")

func choose_stand(at: Vector3,role: String) -> Vector3:
	var space := human.get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.height = 1.77
	shape.radius = .37
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	for r in [.95,1.25,1.5,.72,1.8]:
		for j in 24:
			var sample := at+Vector3.LEFT.rotated(Vector3.UP,j*PI/12)*float(r)
			if role in ["shaft","upper"] and sample.x>-12.95:continue
			var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(sample+Vector3.UP*.33,sample-Vector3.UP*3.5,1))
			if not floor_hit or floor_hit.normal.y<.8:continue
			var ground: Vector3 = floor_hit.position
			var eye := ground+Vector3.UP*1.6
			if eye.distance_to(at)>2.25: continue
			query.transform = Transform3D(Basis.IDENTITY,ground+Vector3.UP*.98)
			if not space.intersect_shape(query,1).is_empty():continue
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye,at+at.direction_to(eye)*.24,1)).is_empty():
				return ground+Vector3.UP*.62
	return Vector3.INF
