extends "../../Game Modes/tests/arsenal.gd"
## SP Pack Lab only. Trace fresh projectiles in an empty part of the sky.
## Pass -- center for exact centers with only the native random cone zeroed.
## Leave the cone enabled for the separate full-magazine and pellet run.
var centers: bool
var fitted: bool
var trace: FileAccess
var count := 0
var projectiles := 0
var signatures := {}

func run_matches():
	if not check(Network.is_offline_lobby and Network.is_host and Network.lobby_members == [Network.steam_id], "private offline practice"): return
	centers = OS.get_cmdline_user_args().has("center")
	fitted = OS.get_cmdline_user_args().has("fitted")
	trace = FileAccess.open(root.path_join("shots.csv"),FileAccess.WRITE)
	trace.store_line("weapon,round,age,offset_x,offset_y,actual_x,actual_y,pellets,cone_degrees")
	if not await choose_mode("GUN GAME"): return
	for row in lobby.level_picker_vbox.get_children():
		if row.visible and not row.select_button.disabled and row.level_reference.name == "Street":
			await load_mode(row, "GUN GAME")
			break
	if failed: return
	await start(false)
	if failed: return
	if not check(not mode.issued[Network.steam_id][0].has_node("Fittings"),"no handling override on stock PM"): return
	for key in CUSTOM:
		if failed: return
		await _burst(key)
		if failed: return
	check(signatures.size()==CUSTOM.size(),"different second-shot centers for all %d weapons" % CUSTOM.size())
	record("MEASURED %d shots, %d projectiles, centers=%s" % [count,projectiles,centers])
	trace.close()
	mode.return_to_lobby()
	await frames(60)
	check(lobby.visible,"clean return")

func _burst(key: String):
	var uid := Network.steam_id
	await mode._retire(uid)
	mode.scores[uid] = mode.GUNS.find("fk_"+key)
	mode._equip(human)
	# Let the equip animation finish its initial hand transfer before firing.
	await frames(42)
	var gear: Array = mode.issued[uid].duplicate()
	var gun: Weapon = gear[0]
	if not _loaded(gun,gear,uid): return
	var control = gun.get_node("Fittings").handling
	if fitted:
		var kit = get_node("/root/FieldKit")
		var part := "dot" if key != "pike" else "pad"
		kit._mount(gun,part)
		await frames(3)
		if not check(gun.has_node("FK_"+part) and gun.recoil < control.base_recoil,key+" fitted "+part): return
	var mag: Item = gun.find_attachment("magazine")
	var initial := gun.bullets_left + (mag.bullets_left if mag else 0)
	var start_count := count
	var first := 0
	var last := 0
	var second := Vector2.ZERO
	var earliest := 0.0
	var data: Dictionary = control.profile
	var step := 0
	for index in initial:
		if index > 0:
			# Rest after each three-shot Regent burst so the measured run
			# can finish the magazine. actions.gd exercises the forced drop.
			if key=="regent" and index%3==0:
				await frames(ceili(0.45*Engine.physics_ticks_per_second))
			if key in ["pike","bison"]:
				gun.do_secondary_action.emit(gun.anchor_master, _other_arm(gun))
			for t in 150:
				await frames(1)
				if key in ["pike","bison"]:
					if gun.get("is_chambered_shell_active") and gun.get("is_shell_in_chamber") and gun.can_chamber_round: break
				elif gun is Barrel:
					if t+1 >= ceili(gun.firing_speed*60): break
				elif gun.can_chamber_round and gun.bullets_left > 0: break
		if not is_instance_valid(gun) or not gun.is_attached or not human.alive:
			check(false,key+" lost weapon or shooter at "+str(index))
			return
		var now := Engine.get_physics_frames()
		if index==0: first=now
		var elapsed := float(now-last)/Engine.physics_ticks_per_second if index else 0.0
		if index==1: earliest=elapsed
		if elapsed>=data.reset: step=0
		var strength := 1.0 - smoothstep(data.hold,data.reset,elapsed)
		if human.input_movement_state==2 and gun.offhand_point_occupied: strength*=0.8
		if human.input_is_crouching: strength*=0.9
		if fitted: strength *= (0.88 if key=="pike" else 0.95)
		var expected: Vector2=data.path[step]*strength
		if not _sample(gun,key,index,elapsed,expected): return
		if index==1: second=control.last_offset
		last=now
		step+=1
		if step>=data.path.size(): step=data.loop
	if not check(count-start_count==initial and second.length()>0.001 and not signatures.has(second),key+" distinct follow-up "+str(second)):return
	signatures[second]=key
	record("MAG %s %d shots first gap %.3fs duration %.3fs" % [key,initial,earliest,float(last-first)/Engine.physics_ticks_per_second])
	await frames(ceili(data.reset*60)+4)
	if not is_instance_valid(gun) or not check(control.next_index==0 and control.last_offset.is_zero_approx() and gun.original_shooter_rotation.is_equal_approx(control.rest) and gun.crosshair_raycast.basis.is_equal_approx(control.ray_rest),key+" recovery and reticle"): return
	var prior := gun.muzzle_light_tween
	gun.do_primary_action.emit(gun.anchor_master,_other_arm(gun))
	await frames(3)
	check(gun.muzzle_light_tween==prior and control.next_index==0,key+" dry trigger")

func _sample(gun: Weapon,key: String,index:int,elapsed:float,expected:Vector2)->bool:
	var saved:=gun.muzzle_point.transform
	var control = gun.get_node("Fittings").handling
	var pose:=Basis.from_euler(control.rest).inverse()
	gun.muzzle_point.global_transform=Transform3D(pose,human.head_center.global_position+Vector3.UP*2.0)
	var spread := gun.final_accuracy
	if centers: gun.final_accuracy=0.0
	var before:=gun.bullets_left
	var initial_speed:=gun.linear_velocity
	if gun.get("automatic") or key in ["warden","atlas"]:
		gun.hold_primary_action.emit(gun.anchor_master,_other_arm(gun))
	else:
		gun.do_primary_action.emit(gun.anchor_master,_other_arm(gun))
	gun.muzzle_point.transform=saved
	gun.final_accuracy=spread
	var fired:=0
	var mean := Vector2.ZERO
	for b in Globals.main.world.bullet_spawner.get_children():
		if b is Bullet and b.owner_item==gun and b.start_buffer==b.base_start_buffer:
			var dir:Vector3=(b.init_velocity-initial_speed).normalized()
			var actual:=Vector2(rad_to_deg(atan2(dir.x,dir.y)),rad_to_deg(asin(clampf(dir.z,-1,1))))
			var limit:=0.003 if centers else 1.61*rad_to_deg(spread)+0.01
			if actual.distance_to(expected)>limit:
				return check(false,"%s shot %d expected %s actual %s limit %.4f"%( [key,index,expected,actual,limit]))
			mean+=actual
			fired+=1
	if fired!=gun.bullets_per_shot or before!=gun.bullets_left+1:
		return check(false,"%s shot %d rounds %d -> %d, %d projectiles, gap %f" % [key,index,before,gun.bullets_left,fired,elapsed])
	mean/=fired
	if not control.last_offset.is_equal_approx(expected):
		return check(false,"%s controller disagrees at %d: %s / %s" % [key,index,control.last_offset,expected])
	trace.store_line("%s,%d,%.6f,%.5f,%.5f,%.5f,%.5f,%d,%.4f"%[key,index+1,elapsed,expected.x,expected.y,mean.x,mean.y,fired,rad_to_deg(spread)])
	trace.flush()
	count+=1
	projectiles+=fired
	return true
