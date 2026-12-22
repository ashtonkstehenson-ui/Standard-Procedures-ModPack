extends Node
## Isolated test autoload after DoubleStitch. Headless, fixed-fps 60, -- 1 or -- 2.
## Optional second argument is a zero-based accessory index. Choose a tall prop.
## All cosmetics are equipped on the live avatar only. No preference edits.
const OWNER_ID := 900301
const SPEED := 75.0
const OFFSET := 0.55
const SWEEP := SPEED / 50.0
const MIN_ABOVE := 0.185
var team: int
var wearer: Human
var source: Player
var layer: CosmeticLayer
var mesh: MeshInstance3D
var bone_index := -1
var bind_index := -1
var faces: PackedVector3Array
var lobby

func _fail(reason: String) -> bool:
	print("PROJECTILE FAIL team=", team, " ", reason)
	return false

func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

func _private() -> bool:
	return Network.is_offline_lobby and Network.is_host and Network.lobby_members == [Network.steam_id]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if OS.get_user_data_dir().get_file() != "SP Double Stitch Lab Hits" or Network.lobby_id != 0 or DisplayServer.get_name() != "headless" or not has_node("/root/DoubleStitch") or args.is_empty() or args.size() > 2 or args[0] not in ["1", "2"] or (args.size() == 2 and not args[1].is_valid_int()):
		_fail("requires isolated SP Double Stitch Lab Hits, headless and -- 1 or -- 2 [accessory index]")
		get_tree().quit(2)
		return
	team = args[0].to_int()
	AudioServer.set_bus_mute(0, true)
	get_window().unfocusable = true
	var passed := await _run(args)
	if _private():
		if is_instance_valid(source):
			Globals.remove_player(OWNER_ID)
			await _frames(3)
		if is_instance_valid(lobby) and lobby.in_level:
			lobby.RPC_exit_level(Network.steam_id)
			await _frames(75)
			if lobby.in_level or not lobby.visible:
				passed = _fail("level cleanup")
		Network.leave_lobby()
		await _frames(60)
		if Network.is_host or Network.is_offline_lobby:
			passed = _fail("offline cleanup")
	if passed:
		print("PROJECTILE PASS team=", team, " native cosmetic miss and head control")
	get_tree().quit(0 if passed else 1)

func _run(args: PackedStringArray) -> bool:
	await _frames(128)
	if Network.lobby_id != 0 or not is_instance_valid(Globals.main) or not Globals.main.is_node_ready():
		return _fail("not at the main menu")
	Globals.main.new_player_popup.hide()
	Globals.main.get_node("boot_canvas").end(true)
	await _frames(35)
	var host = Globals.main.main_menu.MenuTabContainer.get_tab_control(MainMenu.MENUTAB.HOST)
	host._on_start_offline_button_hold_pressed()
	await _frames(60)
	lobby = Globals.main.lobby_menu
	if not _private() or not lobby.visible:
		return _fail("offline host required")
	for mode_ref in Globals.gamemode_references:
		if mode_ref and mode_ref.name == "FREEPLAY":
			lobby._on_gamemode_selected(mode_ref)
	for level_ref in Globals.level_references:
		if level_ref and level_ref.name == "Street":
			lobby._on_level_selected(level_ref)
	if not lobby.selected_gamemode or lobby.selected_gamemode.name != "FREEPLAY" or not lobby.selected_level or lobby.selected_level.name != "Street":
		return _fail("Street Freeplay selection")
	var cached_scene = load(lobby.selected_level.level_path)
	if not cached_scene:
		return _fail("Street scene load")
	lobby._on_start_button_hold_pressed()
	for i in 1600:
		if is_instance_valid(Globals.gamemode) and Globals.gamemode.is_node_ready():
			break
		await _frames(1)
	await _frames(60)
	var game = Globals.gamemode
	if not _private() or not is_instance_valid(game) or game.current_phase != GamemodeManager.PHASE.WAITINGROOM:
		return _fail("waiting room unavailable")
	# Configure the native spawn options before the match. Human.RPC_setup is
	# responsible for all armor values. Never edit the player's body or hit shapes.
	game.bandit_armored = false
	game.police_armored = true
	if team == 1:
		game._on_bandit_join_button_pressed()
	else:
		game._on_police_join_button_pressed()
	await _frames(5)
	game._on_start_match_button_hold_pressed()
	for i in 1200:
		if game.current_phase == GamemodeManager.PHASE.INGAME:
			wearer = Globals.get_human_by_id(Network.steam_id)
			if is_instance_valid(wearer) and wearer.is_node_ready() and not wearer.protected:
				break
		await _frames(1)
	if not _private() or not is_instance_valid(wearer) or wearer.protected or not wearer.alive or wearer.team != team or not wearer.head.is_head:
		return _fail("unprotected living avatar not available")
	if wearer.has_helmet != (team == 2) or (wearer.head.armor > 0) != (team == 2):
		return _fail("unexpected native helmet or spawn armor")
	# An offline Player supplies a real, distinct faulted_player_path to the
	# native damage logger. It never joins the lobby or simulates weapon input.
	if Network.steam_id == OWNER_ID or Globals.get_player_by_id(OWNER_ID) != null:
		return _fail("owner id already occupied")
	source = Globals.spawn_player(OWNER_ID)
	if not is_instance_valid(source) or source == wearer.player or not _private():
		return _fail("offline projectile owner")
	var refs: Array = CosmeticLayerManager.accessory_type_lookup[team]
	var index := -1
	for i in refs.size():
		if refs[i] and refs[i].name == ("Catch of the Day" if team == 1 else "Duck Patrol"):
			index = i
	if args.size() == 2:
		index = args[1].to_int()
	if index < 0 or index >= refs.size() or not refs[index] or not refs[index].has_meta("ds_mesh"):
		return _fail("missing Double Stitch accessory")
	layer = wearer.visual_layer_manager.spawn_accessory_layer(refs[index])
	await _frames(35)
	if not is_instance_valid(layer) or layer.cosmetic_reference != refs[index]:
		return _fail("accessory did not equip")
	mesh = layer.mesh_instance
	if not mesh or not mesh.visible or mesh.mesh != refs[index].get_meta("ds_mesh") or not mesh.skin or mesh.get_parent() != wearer.skeleton_manager.RE_skeleton:
		return _fail("accessory is not the attached live skin")
	bone_index = wearer.skeleton_manager.RE_skeleton.find_bone("head")
	for i in mesh.skin.get_bind_count():
		if mesh.skin.get_bind_name(i) == &"head":
			bind_index = i
	if bind_index < 0 or bone_index < 0:
		return _fail("head binding")
	faces = mesh.mesh.get_faces()
	print("PROJECTILE team=", team, " item=", refs[index].name, " index=", index, " head armor=", wearer.head.armor, " skin triangles=", int(faces.size() / 3.0))
	if not await _miss():
		return false
	if team == 2:
		if not await _hit(true):
			return false
	return await _hit(false)

func _pose() -> Transform3D:
	var rig: Skeleton3D = wearer.skeleton_manager.RE_skeleton
	return rig.global_transform * rig.get_bone_global_pose(bone_index) * mesh.skin.get_bind_pose(bind_index)

func _contact(origin: Vector3, end: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(origin, end, 727)
	query.collide_with_bodies = true
	query.collide_with_areas = true
	return wearer.get_world_3d().direct_space_state.intersect_ray(query)

func _candidate() -> Dictionary:
	# Double Stitch weights each extra vertex entirely to the head. Pick a
	# broad triangle *on the visible prop*, above the native skull. A box around
	# the hat is insufficient because that would allow a shot through empty air.
	var pose := _pose()
	var center := wearer.head_center.global_position
	var best := 0.0
	var picked := {}
	for i in range(0, faces.size(), 3):
		var a := pose * faces[i]
		var b := pose * faces[i + 1]
		var c := pose * faces[i + 2]
		var point := (a + b + c) / 3.0
		if point.y < center.y + MIN_ABOVE or point.distance_to(center) > 0.85:
			continue
		var normal := (b - a).cross(c - a)
		normal.y = 0.0
		var score := normal.length_squared()
		if score <= best:
			continue
		var direction := normal.normalized()
		var origin := point - direction * OFFSET
		if _contact(origin, origin + direction * SWEEP).is_empty():
			picked = {"origin":origin, "direction":direction, "height":point.y - center.y}
			best = score
	return picked

func _crosses_prop(origin: Vector3, end: Vector3) -> bool:
	var inverse := _pose().affine_inverse()
	var start := inverse * origin
	var finish := inverse * end
	for i in range(0, faces.size(), 3):
		if Geometry3D.segment_intersects_triangle(start, finish, faces[i], faces[i + 1], faces[i + 2]) != null:
			return true
	return false

func _shots() -> int:
	return maxi(0, Globals.get_action_value(OWNER_ID, Globals.ACTION_TYPE.HEADSHOT))

func _snapshot() -> Array:
	var h := wearer.head
	return [wearer.blood, h.skin_health, h.bone_health, h.armor, h.bleeding, wearer.has_helmet, mesh.visible, wearer.alive, _shots(), wearer.death_contributors.size()]

func _shoot(origin: Vector3, direction: Vector3, through_prop: bool) -> Bullet:
	if not _private() or not wearer.alive or wearer.protected:
		return null
	var projectile: Bullet = Globals.spawn_bullet(Bullet.TYPE.PISTOL, origin, direction * SPEED, 1.0, source)
	if not is_instance_valid(projectile) or projectile.owner_player != source:
		return null
	# Wait for the stock start buffer and collision sweep. Check the visual
	# intersection again at launch, not just at selection time.
	for i in 12:
		if projectile.start_buffer == 1:
			var end := origin + direction * SWEEP
			var contact = projectile.get_ray_result(origin, end)
			if through_prop:
				if contact != null or not _crosses_prop(origin, end):
					return null
			elif contact == null or contact.collider != wearer.head:
				return null
		await get_tree().physics_frame
		if not is_instance_valid(projectile):
			return null
		if projectile.stopped or projectile.distance_travelled > OFFSET:
			return projectile
	return null

func _miss() -> bool:
	await get_tree().physics_frame
	var path := _candidate()
	if path.is_empty():
		return _fail("no clear triangle ray through tall headwear")
	var origin: Vector3 = path.origin
	var direction: Vector3 = path.direction
	var before := _snapshot()
	var shot := await _shoot(origin, direction, true)
	if not shot or shot.stopped or shot.distance_travelled <= OFFSET:
		return _fail("native shot failed to pass the accessory")
	var travel: float = shot.distance_travelled
	var crossed := _crosses_prop(origin, shot.global_position)
	# Retire only the outgoing miss, already beyond the wearer, to exclude any
	# later ricochet from the independent positive control.
	Globals.remove_bullet(shot)
	await get_tree().physics_frame
	if not crossed or before != _snapshot():
		return _fail("miss did not traverse the moving mesh cleanly: %s -> %s" % [before, _snapshot()])
	print("PROJECTILE MISS triangle crossed at ", path.height, " m above head center, travel=", travel, " unchanged=", before)
	return true

func _hit(armored: bool) -> bool:
	await get_tree().physics_frame
	var center := wearer.head_center.global_position
	var origin := Vector3.ZERO
	var direction := Vector3.ZERO
	for axis in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK, Vector3.DOWN]:
		var start: Vector3 = center - axis * OFFSET
		var hit := _contact(start, start + axis * SWEEP)
		if hit.get("collider") == wearer.head:
			direction = axis
			origin = start
			break
	if direction == Vector3.ZERO:
		return _fail("native head collision not found")
	var before := _snapshot()
	var shot := await _shoot(origin, direction, false)
	if not shot or not shot.stopped or _shots() != int(before[8]) + 1:
		return _fail("no native headshot event: %s -> %s" % [before, _snapshot()])
	if armored:
		if before[3] <= 0.0 or wearer.head.armor > 0.0 or wearer.has_helmet or mesh.visible:
			return _fail("SMOG helmet did not absorb the first impact")
		if wearer.blood != before[0] or wearer.head.skin_health != before[1]:
			return _fail("first armored impact leaked damage")
		print("PROJECTILE HELMET absorbed first impact ", before, " -> ", _snapshot())
	else:
		if before[3] > 0.0 or wearer.blood >= before[0] or wearer.head.skin_health >= before[1] or not wearer.head.bleeding:
			return _fail("unarmored control failed to damage the real head")
		print("PROJECTILE HEAD native damage ", before, " -> ", _snapshot())
	return true
