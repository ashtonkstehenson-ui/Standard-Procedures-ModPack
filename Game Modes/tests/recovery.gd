extends "modes.gd"
## Isolated offline run only. Use -- gas, -- spermbank or -- all.
func _wall(at: Vector3, size: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	wall.add_child(collision)
	mode.level.add_child(wall)
	wall.global_position = at
	return wall

func _press(held: bool) -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_F7
	key.physical_keycode = KEY_F7
	key.pressed = held
	Input.parse_input_event(key)

func run_matches():
	if not check(Network.is_host and Network.is_offline_lobby and not visual, "offline only"): return
	if not await choose_mode("CASH RUN"): return
	var aid = get_node("/root/MapPack/Recovery")
	for row in lobby.level_picker_vbox.get_children():
		if not row.visible or row.select_button.disabled: continue
		var key: String = row.level_reference.get_meta("map_pack_id","")
		if row.level_reference.name == "Sperm Bank": key = "spermbank"
		if not key or not (args.is_empty() or "all" in args or key in args): continue
		await load_mode(row,"CASH RUN")
		if failed: return
		mode._on_bandit_join_button_pressed()
		await frames(6)
		mode._on_start_match_button_hold_pressed()
		await frames(9)
		mode._on_skip_button_hold_pressed()
		await frames(105)
		var uid := Network.steam_id
		aid.RPC_start(uid,1,"waiting")
		if not check(mode.current_phase == mode.PHASE.SETUP and aid.pending.is_empty(),"no setup escape"): return
		var kit = get_node("/root/FieldKit")
		kit.order("kit_trooper","")
		await frames(10)
		mode._on_skip_button_hold_pressed()
		await frames(110)
		human = Globals.get_human_by_id(uid)
		if not check(mode.current_phase == mode.PHASE.INGAME and human.alive and human.is_grounded,"alive on "+key): return
		var gun: Weapon
		var magazine: Item
		if key == "gas":
			gun = get_node(kit.targets()[0].path) as Weapon
			if gun.anchor_master == human:
				human.inventory.access_hotbar_slot(0,false)
				await frames(55)
			magazine = gun.find_attachment("magazine")
			if not check(gun.anchor_master in [human.armL_manager,human.armR_manager] and magazine and magazine.anchor_master==gun,"loaded gun in hand before retreat"): return
		var pos := human.hips.global_position
		var space := human.get_world_3d().direct_space_state
		var ground: Dictionary = aid._floor(space,pos,1.38)
		if not check(not ground.is_empty(),"floor under spawn "+str(pos)): return
		var at: Vector3 = ground.position
		var before: Vector3 = aid._escape(human)
		record("baseline "+str(before))
		aid.RPC_start(-777,1,str(human.name))
		aid.RPC_step(-777,1,str(human.name),pos,pos + Vector3.RIGHT)
		if not check(not aid._apply_step(human,pos + Vector3.LEFT * 0.25,pos + Vector3.LEFT * 0.44),"stale owner position rejected"): return
		if not check(aid.pending.is_empty() and human.hips.global_position == pos,"forged, stale and excessive steps ignored"): return
		if key == "gas":
			var trim := _wall(at + Vector3(.37,.08,0),Vector3(.065,.16,1.0))
			await frames(3)
			if not check(aid._escape(human).x < -0.05,"shoe-height lip detected"): return
			trim.queue_free()
			await frames(3)
		var wall := _wall(at + Vector3(.36,1,0),Vector3(.12,2.0,2.0))
		var corner: StaticBody3D
		if key == "gas":
			# Test a corner formed by two perpendicular faces.
			corner = _wall(at + Vector3(0,1,.36),Vector3(1.2,2.0,.12))
		await frames(4)
		if not check(not aid._clear_path(space,at,at+Vector3.RIGHT),"solid barrier not crossed"): return
		var step: Vector3 = aid._escape(human)
		if not check((step.x < -0.015 or (key == "gas" and step.z < -0.015)) and step.length() < 1.09,"short clear retreat "+str(step)): return
		if not check(aid._local_request(),"local player eligible"): return
		_press(true)
		await frames(10)
		if not check(aid.pending.has(uid) and human.hips.global_position.distance_to(pos)<0.2,"no immediate step"): return
		var token: int = aid._request
		aid.RPC_step(-777,token,str(human.name),pos,pos + step)
		aid.RPC_step(uid,token + 1,str(human.name),pos,pos + step)
		aid.RPC_step(uid,token,"previous avatar",pos,pos + step)
		aid.RPC_step(uid,token,str(human.name),pos,pos + Vector3.LEFT * 3)
		if not check(aid._approval.is_empty(),"reject forged or mismatched approval"): return
		_press(false)
		aid.RPC_step(uid,token,str(human.name),pos,pos + step)
		await frames(4)
		if not check(aid.pending.is_empty() and aid._approval.is_empty() and human.hips.global_position.distance_to(pos) < 0.2,"key release cancels late approval"): return
		if key == "gas":
			var obstruction := _wall(at + step + Vector3.UP, Vector3(0.1,1.7,0.18))
			await frames(2)
			var here := human.hips.global_position
			if not check(not aid._apply_step(human,here,here + step),"closing door invalidates old approval"): return
			obstruction.queue_free()
			await frames(2)
		_press(true)
		await frames(110)
		_press(false)
		await frames(2)
		var moved := human.hips.global_position - pos
		record("APPLIED "+str(moved)+" "+aid._notice.text)
		if not check(aid.cooldowns.has(uid) and (moved.x < -0.1 or (key == "gas" and moved.z < -0.1)) and moved.length() < 1.30 and human.alive and human.is_grounded and not human.is_ragdoll,"safe host step"): return
		if key == "gas":
			if not check(gun.anchor_master in [human.armL_manager,human.armR_manager] and gun.find_attachment("magazine") == magazine and magazine.anchor_master == gun and magazine.global_position.distance_to(gun.global_position) < 0.60,"gun and attached magazine follow the owner"): return
		_press(true)
		await frames(3)
		_press(false)
		if not check(aid.pending.is_empty() and kit.targets().size()==1,"cooldown and weapon retained"): return
		wall.queue_free()
		if corner: corner.queue_free()
		await frames(5)
		if not check(aid._escape(human) == Vector3.ZERO,"cannot trigger on open floor"): return
		Input.action_press("forward")
		var now := human.hips.global_position
		await frames(40)
		Input.action_release("forward")
		if not check(human.hips.global_position.distance_to(now) > 0.15 and human.alive, "player can walk again"): return
		mode.return_to_lobby()
		await frames(75)
		if not check(aid.cooldowns.is_empty() and aid.pending.is_empty() and lobby.visible,"no state across levels"): return
		completed += 1
	check(completed > 0,"completed %d recovery tests" % completed)
