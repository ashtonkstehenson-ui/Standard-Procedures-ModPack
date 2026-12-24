extends "round_gear.gd"
## SP Pack Lab, --headless --fixed-fps 60. No other player needed.
## Default: four real rounds at the exposed eastern Phil's Gas SMOG start.
## -- custom or -- stock checks every Field Kit or supported stock weapon.
## -- suites checks all buying modes. -- left tests the other hand.
## Keep --quit-after at 25000 or higher. Measurements use raw physics poses.
var gun: Weapon
var walls := []
var left := false
var checking := false
var hits := 0
var catalogue := false
var gas := false

func run_matches():
	uid = Network.steam_id
	field = get_node("/root/FieldKit")
	if not check(Network.is_host and Network.is_offline_lobby and Network.lobby_members == [uid], "offline host only"): return
	for key in SUITES:
		if not args.has("suites") and key != "gas": continue
		gas = key == "gas"
		await _probe(SUITES[key])
		if failed: return

func _probe(suite: Array):
	if not await choose_mode(suite[0]): return
	for row in lobby.level_picker_vbox.get_children():
		if row.visible and not row.select_button.disabled and row.level_reference.name == suite[1]:
			await load_mode(row, suite[0])
			break
	if not check(is_instance_valid(mode), "loaded " + suite[1]): return
	if not visual: mode.newspaper_manager.photo_dummy = Image.create(280,220,false,Image.FORMAT_RGB8)
	mode.target_profits = 50000
	mode._on_police_join_button_pressed()
	await frames(8)
	left = args.has("left")
	await _setup()
	if failed: return
	if args.has("custom") or args.has("stock"):
		await _catalogue(args.has("custom"))
	else:
		await _survivor()
	gun = null
	walls.clear()
	mode.return_to_lobby()
	await frames(75)
	check(lobby.visible, "match released")

func _setup():
	await super._setup()
	if failed: return
	mode.round_timer.start(1200.0)
	walls = get_tree().get_nodes_in_group("setupbarrier")
	record("SETUP %s / %d barriers" % [mode.gamemode_reference.name, walls.size()])
	if gas and not check(not walls.is_empty() and walls[0].visible, "setup barriers active"): return
	if gas:
		# Actual SMOG spawn with the front wall 0.55 m from the standing player.
		Network.send(0, human, "RPC_teleport_to", [Vector3(-21.75,39.969,3.9),Vector3(0,1.507722,0)])
		await frames(95)

func _survivor():
	mode.set_player_stat(uid, "cash", 5500)
	field.order("argus", "")
	await frames(12)
	gun = _find("fk_argus")
	if not check(is_instance_valid(gun), "bought Argus"): return
	field._mount(gun, "prism")
	field._mount(gun, "cheek")
	var rounds := 4 if gas else 1
	for seq in rounds:
		gun = _find("fk_argus")
		if not check(is_instance_valid(gun), "equipped survivor Argus"): return
		mode.RPC_toggle_buy_menu(uid, false)
		await frames(35)
		await _exercise()
		if failed: return
		if gas and seq == 0: await _fire(true)
		await _play()
		if failed or not check(_filter_ok(false), "live round restores all collisions"): return
		await _measure("live")
		if gas and seq == 0: await _fire(false)
		if seq+1 < rounds:
			mode._finish(false, "QA")
			await _next()
			if failed: return

func _catalogue(custom: bool):
	catalogue = true
	mode.RPC_toggle_buy_menu(uid, false)
	var ids: Array = field.Catalog.WEAPONS.keys() if custom else field.Catalog.SUPPORTED
	for model in ids:
		gun = Globals.spawn_and_equip_object(("fk_" if custom else "") + model, uid, human.get_path(), 0)
		if not check(gun is Weapon, "spawn " + model): return
		var ammo: Item
		if custom and model not in field.INTERNAL:
			ammo = Globals.spawn_object(field.Catalog.WEAPONS[model].mag, uid, human.hips.global_position)
			field._load(gun, ammo)
		elif not custom and not gun.valid_magazine_ids.is_empty() and not gun is Barrel:
			ammo = Globals.spawn_object(gun.valid_magazine_ids.front(), uid, human.hips.global_position)
			Network.send(0, ammo, "RPC_attach", [gun.magazine_point.get_path(), gun.get_path(), true])
		await frames(8)
		await _exercise()
		if failed: return
		if ammo:
			Network.send(0, ammo, "RPC_detach")
			await frames(4)
			if not check(_filtered(ammo, false), "ejected magazine collides"): return
		Network.send(0, gun, "RPC_detach")
		await frames(4)
		if not check(_filtered(gun, false), "dropped gun collides"): return
		if ammo: Globals.remove_object(ammo)
		Globals.remove_object(gun)
		if human.input_movement_state == 2: await _button("decrement_movement_mode")
		await frames(20)
	check(true, "checked %d weapons" % ids.size())

func _filtered(body: PhysicsBody3D, held: bool) -> bool:
	var exceptions := body.get_collision_exceptions()
	for wall in walls:
		if exceptions.has(wall) != held:
			return false
	return true

func _filter_ok(held: bool) -> bool:
	if not _filtered(gun, held): return false
	for part in gun.attachments:
		if not _filtered(part, held): return false
	for body in [human.hips, human.armR_manager.hand, human.armL_manager.hand]:
		if not _filtered(body, false): return false
	return true

func _button(action: String):
	Input.action_press(action)
	await frames(3)
	Input.action_release(action)
	await frames(18)

func _exercise():
	var inv := human.inventory
	var icon = inv.find_inventory_item(gun)
	var slot = inv.inventory_item_capture_slot_1
	if not check(icon != null and _filter_ok(false), "stowed gun collides"): return
	if slot.inventory_item != icon:
		if icon.capture_master: icon.capture_master.clear_item()
		if slot.inventory_item:
			slot.reject_item()
			slot.clear_item()
		icon.capture(slot)
		slot.set_item(icon)
	for state in ["draw","redraw"]:
		inv.access_hotbar_slot(0, left)
		await frames(64)
		var arm := human.armL_manager if left else human.armR_manager
		if not check(gun.anchor_master == arm and _filter_ok(true), "only held gun and parts bypass barrier"): return
		await _measure(state)
		if state == "draw":
			if human.input_movement_state != 2: await _button("increment_movement_mode")
			await frames(60)
			await _measure("sight")
			inv.access_hotbar_slot(0, left)
			await frames(60)
			if not check(gun.anchor_master == human and _filter_ok(false), "holster restores collisions"): return

func _physics_process(_delta: float):
	if not checking: return
	var state := PhysicsServer3D.body_get_direct_state(gun.get_rid())
	if state:
		for i in state.get_contact_count():
			if state.get_contact_collider_object(i) is SetupBarrier: hits += 1

func _measure(label: String):
	var distance := 0.0
	var rotation := 0.0
	var ray := 0.0
	var last := gun.global_transform
	var axis := gun.muzzle_point.global_basis.y.normalized()
	hits = 0
	checking = true
	for i in (65 if catalogue else 130):
		await get_tree().physics_frame
		var pose := gun.global_transform
		var direction := gun.muzzle_point.global_basis.y.normalized()
		distance = maxf(distance, pose.origin.distance_to(last.origin)*1000.0)
		rotation = maxf(rotation, rad_to_deg(pose.basis.get_rotation_quaternion().angle_to(last.basis.get_rotation_quaternion())))
		ray = maxf(ray, rad_to_deg(direction.angle_to(axis)))
		last = pose
		axis = direction
	checking = false
	record("PEAK %s r%d %s %.3fmm %.3fdeg ray=%.3fdeg contacts=%d" % [gun.id, mode.current_round, label, distance, rotation, ray, hits])
	# Allow normal shoulder settling after a draw. Before the correction the
	# same rifle jumped 99 mm and 32 degrees in one frame at this spawn.
	check(hits == 0 and distance < 16.0 and rotation < 4.0 and ray < 4.0, "no barrier contact or violent shake")
func _fire(blocked: bool):
	var origin := gun.shooter.global_position
	var query := PhysicsRayQueryParameters3D.create(human.head.global_position, origin, 1)
	var hit := gun.get_world_3d().direct_space_state.intersect_ray(query)
	if not check((hit.get("collider") is SetupBarrier) == blocked, "muzzle across active wall only in setup"): return
	var spawner := Globals.main.world.bullet_spawner
	var count := spawner.spawned_objects.size()
	var magazine := gun.find_attachment("magazine")
	var before := magazine.bullets_left
	human.primary_item_action(left)
	human.released_primary_item_action(left)
	if not check(spawner.spawned_objects.size() == count+1, "single native shot"): return
	var bullet: Bullet = spawner.spawned_objects.back().node
	if blocked:
		if not check((bullet.init_position-hit.position).dot(hit.normal) > 0.0, "shot begins inside the barrier"): return
		await frames(6)
		check(spawner.spawned_objects.size() == count, "barrier stopped shot")
	else:
		check(bullet.init_position.distance_to(origin)<0.001, "live shot begins at muzzle")
	await frames(60)
	check(magazine.bullets_left == before-1, "native round cycled")
