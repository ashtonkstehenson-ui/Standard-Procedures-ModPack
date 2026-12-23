extends "modes.gd"

func run_matches():
	if not await choose_mode("GUN GAME"):return
	for row in lobby.level_picker_vbox.get_children():
		var title: String = row.level_reference.name
		if title not in MAPS.slice(9): continue
		var slug: String = row.level_reference.get_meta("map_pack_id","")
		if args.size() and not args.has(slug) and not args.has("all"): continue
		record("BEGIN mechanisms "+slug)
		await load_mode(row,"GUN GAME")
		if failed: return
		await start(false)
		if failed: return
		var unit = mode.level.map.get_node("Mechanisms")
		if slug=="tower":
			var monitor = unit.get_node("OfficeMonitor")
			var feed := {}
			for n in 8:
				monitor._select(human,false)
				feed[monitor._camera.global_position]=true
			if not check(feed.size()==8,"eight security feeds"):return
		var panes := 0
		var broken := 0
		var moving := 0
		var player := Network.steam_id
		var door := -1
		var ids := {}
		for i in unit.actions.size():
			var a: Dictionary = unit.actions[i]
			if a.get("on",0) and door<0 and a.title in ["Door","Sliding door"]: door=i
			for raw in a.items:
				var id := int(raw)
				if not unit.bodies.has(id) or not unit.tracks.has(str(id)):
					check(false,"unbound "+str(id))
					return
				ids[id]=true
			if not unit.handles.has(i) or not unit.handles[i][0].enabled:
				check(false,"missing handle "+str(i))
				return
		if not check(door>=0 and ids.size()==unit.tracks.size(),"every action has a handle and every track is wired"): return
		for id in ids:
			unit.pose(id,1.0,0)
			if unit.bodies[id].transform.is_equal_approx(unit.origins[id]):
				check(false,"no motion id "+str(id))
				return
			moving+=1
			unit.pose(id,0.0,0)
		check(moving>0,"open and close "+str(moving)+" tracks")
		for id in unit.bodies:
			var b: DestructableProp = unit.bodies[id]
			if not b.can_destroy: continue
			if not b.has_node("Hit"):
				record("Missing collider "+str(id))
				continue
			panes+=1
			b.RPC_take_damage(player,300)
			if b.is_destroyed and not b.visible: broken+=1
		await frames(4)
		for id in unit.bodies:
			var b: DestructableProp = unit.bodies[id]
			if b.can_destroy and b.has_node("Hit"):
				if not b.get_node("Hit").disabled: check(false,"solid broken glass "+str(id))
			b.RPC_reset(player)
		await frames(4)
		for id in unit.bodies:
			var b: DestructableProp = unit.bodies[id]
			if b.can_destroy and b.has_node("Hit"):
				if b.is_destroyed or not b.visible or b.get_node("Hit").disabled: check(false,"reset glass "+str(id))
		if not check(panes==broken and panes>0,"break and reset "+str(broken)+" panes and shutters"): return
		var data: Dictionary = unit.actions[door]
		var id := int(data.on)
		var handle: InteractionPoint = unit.handles[door][0]
		var loc: Vector3 = handle.global_position+unit._v(data.normal)*3
		var before: Transform3D = unit.bodies[id].global_transform
		unit.RPC_act(-300,door,{id:1.0})
		if not check(unit.targets[id]==0,"unknown peer rejected"): return
		human.RPC_teleport_to(player,loc-Vector3.UP*.45,Vector3.ZERO)
		await frames(11)
		record("DOOR "+str(id)+" head distance "+str(handle.global_position.distance_to(human.head.global_position)))
		handle.interacted_with.emit(human,false)
		await frames(42)
		if not check(not unit.bodies[id].global_transform.is_equal_approx(before) and absf(unit.targets[id])==1,"host operated door using interaction point"):return
		for item in unit.bodies.values():item.RPC_reset(player)
		await frames(4)
		if not check(unit.bodies[id].global_transform.is_equal_approx(before) and unit.targets[id]==0,"restored on reset"): return
		if slug=="gas":
			for lid in [572,1211,2576,5125,5205]:
				if not check(not unit.lid_open(lid),"closed "+str(lid)): return
				unit.pose(lid,1,0)
				if not check(unit.lid_open(lid),"open "+str(lid)):return
		if slug in ["trainheist","saloon"]:
			var hazard := 587 if slug=="trainheist" else 5505
			var start_pos: Vector3 = unit.bodies[hazard].global_position
			await frames(18)
			if not check(start_pos.distance_to(unit.bodies[hazard].global_position)>.1,"moving railway"): return
		mode.return_to_lobby()
		await frames(62)
		completed+=1
	check(completed>0,"completed "+str(completed)+" mechanism checks")
