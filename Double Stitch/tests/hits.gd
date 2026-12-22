extends Node
## Offline-only test autoload for SP Double Stitch Lab Hits. Append -- 1 or -- 2.
## Query the actual bullet ray method on a live avatar without sending hits,
## applying damage, changing its physics, or writing any player preferences.

const OFFSETS := [-0.35, -0.24, -0.17, -0.139, -0.116, -0.093, -0.067, -0.037, 0.0,
	0.037, 0.067, 0.093, 0.116, 0.139, 0.17, 0.24, 0.35]
const AXES := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
const ACCESSORY := CosmeticReference.TYPES.ACCESSORY
const EPSILON := 0.001
var team: int
var actor: Human
var head: HumanBone
var ray: Bullet
var pivot: Vector3
var geometry: Array
var rays: Array = []
var reference: PackedFloat32Array
var contacts := 0
var misses := 0
var max_error := 0.0
var cases := 0

func _frames(count: int):
	for i in count:
		await get_tree().process_frame

func _fail(message: String) -> bool:
	print("TEST HITS FAIL team=", team, " ", message)
	return false

func _ready():
	var args := OS.get_cmdline_user_args()
	if OS.get_user_data_dir().get_file() != "SP Double Stitch Lab Hits" or args.size() != 1 or args[0] not in ["1", "2"]:
		_fail("Requires the isolated SP Double Stitch Lab Hits profile and -- 1 or -- 2")
		get_tree().quit(2)
		return
	team = int(args[0])
	get_window().unfocusable = true
	AudioServer.set_bus_mute(0, true)
	var passed := await _enter_street()
	if passed:
		passed = await _check_catalog()
	if is_instance_valid(ray):
		ray.free()
	if Network.is_offline_lobby and Network.is_host and Network.lobby_members == [Network.steam_id]:
		var lobby = Globals.main.lobby_menu
		if lobby.in_level:
			lobby.RPC_exit_level(Network.steam_id)
			await _frames(75)
			if lobby.in_level or not lobby.visible:
				passed = _fail("failed to return to lobby")
		Network.leave_lobby()
		await _frames(25)
	if passed:
		print("TEST HITS PASS team=", team, " accessories=", cases, " samples=", contacts+misses,
			" head=", contacts, " clear=", misses, " max_depth_delta_m=", max_error)
	get_tree().quit(0 if passed else 1)

func _enter_street() -> bool:
	await _frames(135)
	if Network.lobby_id != 0 or not is_instance_valid(Globals.main) or not Globals.main.is_node_ready():
		return _fail("not at a fresh main menu")
	Globals.main.new_player_popup.hide()
	Globals.main.get_node("boot_canvas").end(true)
	var host = Globals.main.main_menu.MenuTabContainer.get_tab_control(MainMenu.MENUTAB.HOST)
	host._on_start_offline_button_hold_pressed()
	await _frames(60)
	if not Network.is_offline_lobby or not Network.is_host or Network.lobby_members != [Network.steam_id]:
		return _fail("not a local single-player lobby")
	var lobby = Globals.main.lobby_menu
	for mode in Globals.gamemode_references:
		if mode and mode.name == "FREEPLAY":
			lobby._on_gamemode_selected(mode)
	for level in Globals.level_references:
		if level and level.name == "Street":
			lobby._on_level_selected(level)
	if not lobby.selected_level or lobby.selected_level.name != "Street" or not lobby.selected_gamemode or lobby.selected_gamemode.name != "FREEPLAY":
		return _fail("Street Freeplay unavailable")
	var cached_scene = load(lobby.selected_level.level_path)
	if not cached_scene:
		return _fail("could not load Street")
	lobby._on_start_button_hold_pressed()
	for i in 1600:
		if is_instance_valid(Globals.gamemode) and Globals.gamemode.is_node_ready():
			break
		await _frames(1)
	await _frames(60)
	var mode = Globals.gamemode
	if not is_instance_valid(mode) or mode.current_phase != GamemodeManager.PHASE.WAITINGROOM:
		return _fail("no Freeplay waiting room")
	if team == 1:
		mode._on_bandit_join_button_pressed()
	else:
		mode._on_police_join_button_pressed()
	await _frames(5)
	if mode.get_player_stat(Network.steam_id, "team") != team:
		return _fail("could not select team")
	mode._on_start_match_button_hold_pressed()
	for i in 1050:
		if mode.current_phase == GamemodeManager.PHASE.INGAME:
			actor = Globals.get_human_by_id(Network.steam_id)
			if is_instance_valid(actor) and actor.is_node_ready():
				break
		await _frames(1)
	await _frames(60)
	if not is_instance_valid(actor) or not actor.alive or actor.team != team or actor.is_in_cosmetic_selector or not is_instance_valid(actor.player) or actor.player.avatar != actor:
		return _fail("missing live local player")
	# Spawn protection toggles collision mask bit 3 for every bone at 3 s.
	# Take the reference only after the native transition has completed.
	for i in 300:
		if not actor.protected:
			break
		await _frames(1)
	if actor.protected:
		return _fail("spawn protection timeout")
	head = actor.head
	return is_instance_valid(head) and head.is_head or _fail("no native head")

# Include the native shape resources and their data to detect either replacement
# or in-place resizing, even when the changed boundary falls between grid rays.
func _head_state() -> Array:
	var result := [head.get_rid(), head.collision_layer, head.collision_mask, head.armor, head.is_head]
	for owner in head.get_shape_owners():
		result.append(head.shape_owner_get_transform(owner))
		result.append(head.is_shape_owner_disabled(owner))
		for index in head.shape_owner_get_shape_count(owner):
			var shape := head.shape_owner_get_shape(owner, index)
			result.append(shape.get_rid())
			result.append(PhysicsServer3D.shape_get_data(shape.get_rid()))
	return result

func _check_catalog() -> bool:
	var manager := actor.visual_layer_manager
	var choices: Array = CosmeticLayerManager.accessory_type_lookup[team]
	if choices.size() <= [0, 3, 9][team]:
		return _fail("no custom accessories loaded")
	# Some teams have no empty slot. Explicitly remove the starting visual.
	manager.remove_layers_of_type(ACCESSORY)
	await _frames(8)
	await get_tree().physics_frame
	if not manager.get_layers_of_type(ACCESSORY).is_empty():
		return _fail("could not establish bare head baseline")
	geometry = _head_state()
	var centered := false
	for owner in head.get_shape_owners():
		if not head.is_shape_owner_disabled(owner) and head.shape_owner_get_shape_count(owner) > 0:
			pivot = head.shape_owner_get_transform(owner).origin
			centered = true
			break
	if not centered:
		return _fail("no enabled shapes on head")
	# Bullet.get_ray_result uses the game's own mask, areas and bodies. Keep
	# this script instance off tree so it cannot emit damage or create a tracer.
	ray = Bullet.new()
	ray.space_state = actor.get_world_3d().direct_space_state
	# Ignore pre-existing surroundings and the player's other bones. Taking
	# this snapshot before swaps leaves new accessory colliders detectable.
	for node in actor.find_children("*", "CollisionObject3D", true, false):
		if node != head:
			ray.exceptions.append(node.get_rid())
	for i in 3:
		for u in OFFSETS:
			for v in OFFSETS:
				var center: Vector3 = pivot + AXES[(i+1)%3]*u + AXES[(i+2)%3]*v
				rays.append([center + AXES[i]*0.55, center - AXES[i]*0.55])
	if not _sample("bare", true):
		return false
	var stride := OFFSETS.size()*OFFSETS.size()
	for axis in 3:
		if reference[axis*stride+(stride>>1)] < 0 or reference[axis*stride] >= 0:
			return _fail("expected center contact and clear outer corner on axis %d" % axis)
	print("TEST HITS BASE team=", team, " rays=", reference.size(), " contact=", contacts, " clear=", misses,
		" armor=", head.armor, " origin=", pivot, " head shape data=", geometry)
	contacts = 0
	misses = 0
	for index in choices.size():
		var item: CosmeticReference = choices[index]
		var label := "%d %s" % [index+1, item.name]
		manager.accessory_type = index
		manager.accessory_pattern1_index = 0
		manager.accessory_pattern2_index = 0
		manager.accessory_pattern3_index = 0
		manager.accessory_pattern4_index = 0
		var worn := manager.spawn_accessory_layer()
		await _frames(7)
		await get_tree().physics_frame
		if not is_instance_valid(worn) or worn.cosmetic_reference != item or manager.get_layers_of_type(ACCESSORY).size() != 1:
			return _fail("failed accessory swap " + label)
		if index >= [0, 3, 9][team]:
			if not item.has_meta("ds_mesh") or worn.mesh_instance.mesh != item.get_meta("ds_mesh") or worn.mesh_instance.get_parent() != manager.skeleton_manager.RE_skeleton:
				return _fail("wrong live mesh " + label)
			if worn.mesh_instance.layers & actor.player.camera.cull_mask:
				return _fail("first-person obstruction " + label)
		for node in actor.find_children("*", "CollisionObject3D", true, false):
			if node != head and not ray.exceptions.has(node.get_rid()):
				return _fail("unexpected collider on %s at %s" % [label, node.get_path()])
		if not _sample(label):
			return false
		await _frames(5)
		await get_tree().physics_frame
		if not _sample(label):
			return false
		cases += 1
		print("TEST HITS MATCH team=", team, " ", label, " rays=", rays.size()*2)
	return true

func _sample(label: String, baseline := false) -> bool:
	if not is_instance_valid(actor) or not actor.alive or not is_instance_valid(head):
		return _fail("lost live head " + label)
	var current := _head_state()
	if geometry != current:
		return _fail("head collider or armor changed %s %s" % [label, current])
	# The physical head sways. Read the server pose and transform each ray
	# into world space at this tick instead of comparing fixed world points.
	var pose: Transform3D = PhysicsServer3D.body_get_state(head.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM)
	for i in rays.size():
		var start: Vector3 = pose*rays[i][0]
		var end: Vector3 = pose*rays[i][1]
		var hit = ray.get_ray_result(start, end)
		# E.g. a sign or wall in the empty-head reference. Only baseline
		# objects may enter this list. Never ignore a new blocker during swaps.
		while baseline and hit and hit.collider != head:
			if ray.exceptions.has(hit.rid):
				return _fail("could not exclude scenery")
			ray.exceptions.append(hit.rid)
			hit = ray.get_ray_result(start, end)
		if hit and hit.collider != head:
			return _fail("%s ray %d intercepted by %s" % [label, i, hit.collider])
		var depth := start.distance_to(hit.position) if hit else -1.0
		if hit:
			contacts += 1
		else:
			misses += 1
		if baseline:
			reference.append(depth)
			continue
		var error := absf(depth-reference[i])
		if error > EPSILON:
			return _fail("%s ray %d expected %.6f, got %.6f m" % [label, i, reference[i], depth])
		max_error = maxf(max_error, error)
	return true
