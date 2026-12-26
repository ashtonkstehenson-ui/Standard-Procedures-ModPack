extends "spray.gd"
func run_matches():
	if not check(Network.is_offline_lobby and Network.is_host and Network.lobby_members == [Network.steam_id], "private offline practice"): return
	centers = true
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
		await _timing(key)
		if failed: return
	trace.close()
	mode.return_to_lobby()
	await frames(60)
	check(lobby.visible,"clean return")

func _timing(key: String):
	var uid := Network.steam_id
	await mode._retire(uid)
	mode.scores[uid] = mode.GUNS.find("fk_"+key)
	mode._equip(human)
	await frames(42)
	var gun:Weapon=mode.issued[uid][0]
	var c=gun.get_node("Fittings").handling
	var d: Dictionary = c.profile
	var ray := gun.crosshair_raycast
	if not _sample(gun,key,0,0.0,Vector2.ZERO): return
	var since := Engine.get_physics_frames()
	if key in ["bison","pike"]: gun.do_secondary_action.emit(gun.anchor_master, _other_arm(gun))
	await frames(2)
	var aim := (gun.muzzle_point.global_transform.basis.inverse() * ray.global_transform.basis * ray.target_position).normalized()
	var v := Vector2(rad_to_deg(atan2(aim.x,aim.y)),rad_to_deg(asin(aim.z)))
	var a: Vector2=d.path[1]
	if not check(v.distance_to(a)<.003,key+" next center vs native reticle "+str(v)+" vs "+str(a)):return
	var mid := roundi(60.0*(d.hold+d.reset)*0.5)
	if key=="pike": mid = 74
	await frames(mid-2)
	var gap:=float(Engine.get_physics_frames()-since)/60.0
	var factor:=1.0-smoothstep(d.hold,d.reset,gap)
	if not _sample(gun,key,1,gap,a*factor):return
	if not check(factor>0.15 and factor<0.6,key+" intermediate recovery %.3f"%factor): return
	if key not in ["sable","pike","bison"]:
		await frames(1)
		# Gun Game retains the chosen hand when it equips the next stage.
		# Always move to the other hand, even when this gun started on the left.
		var other := _other_arm(gun)
		Network.send(0,gun,"RPC_reattach",[other.hand.get_path(),other.get_path(),true])
		await frames(3)
		if not check(gun.anchor_master==other and c.next_index==0 and c.last_offset.is_zero_approx() and ray.basis.is_equal_approx(c.ray_rest),key+" hand swap and reticle reset"): return
		await frames(16)
		if not check(Network.get_authority(gun)==uid,key+" action authority after hand swap"):return
		if not _sample(gun,key,2,0.0,Vector2.ZERO):return
	Network.send(0,gun,"RPC_detach")
	await frames(3)
	check(not gun.is_attached and c.next_index==0 and c.last_offset.is_zero_approx() and gun.original_shooter_rotation.is_equal_approx(c.rest) and ray.basis.is_equal_approx(c.ray_rest),key+" drop reset")
