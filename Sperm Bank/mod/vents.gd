extends Node3D
## The game's full ragdoll cannot stand up in a 66 cm shaft. Keep the
## operator at the entrance while they hold K, then transfer their pose
## intact. Only the host chooses and tests the destination.
## Entries are [floor, grille ID, destination, description, time].
## The long under-building crawl and storage loft end at full standing height.
const ROUTES := [
	[Vector3(-13.67,-3.3,-3.45), 1000, 1, "Desk to garage", 2.5],
	[Vector3(-13.67,-3.3,-10.75), 1005, 0, "Garage to desk", 2.5],
	[Vector3(-20.11,-3.3,13.0), 1004, 3, "Up to gallery", 4.5],
	[Vector3(-5.0,0.0,13.0), 1001, 2, "Down to service hall", 4.5],
	[Vector3(-16.5,-3.3,2.10), 1002, 5, "Into storage", 2.0],
	[Vector3(-17.55,-3.3,5.55), 0, 4, "Out of storage", 2.0],
	[Vector3(-31.25,-6.3,16.65), 999, 7, "Underpass to exterior", 8.5],
	[Vector3(-22.62,-6.334,-10.8), 0, 6, "Underpass to stairs", 8.5],
	[Vector3(-47.635,1.731,12.55), 1003, 9, "Drop to atrium stairs", 5.0],
	[Vector3(-29.48,-3.30,16.1), 0, -1, "", 0.0]
]

var _active := {}
var _prompt := Label.new()
var _source := -1
var _remaining := 0.0
var _until_release := false
var _feedback := ""
var _feedback_time := 0.0
var _reserved := {}


func _ready() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	canvas.layer = 20
	canvas.add_child(_prompt)
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.position = Vector2(-270, -142)
	_prompt.size = Vector2(540, 44)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_constant_override("outline_size", 5)
	_prompt.add_theme_color_override("font_outline_color", Color("12202a"))
	_prompt.visible = false


func _entrance(human: Human) -> int:
	if not human or not human.alive or human.is_arrested or human.is_stunned or human.frozen:
		return -1
	if human.is_restrained or human.is_bound or human.is_ragdoll: return -1
	if human.grabbed_object_L or human.grabbed_object_R: return -1
	if not Globals.gamemode or Globals.gamemode.current_phase != GamemodeManager.PHASE.INGAME:
		return -1
	for i in ROUTES.size():
		if ROUTES[i][2] < 0: continue
		var diff: Vector3 = human.hips.global_position - ROUTES[i][0]
		if diff.y < 0.25 or diff.y > 1.4 or Vector2(diff.x, diff.z).length() > 1.32: continue
		return i
	return -1


func _physics_process(delta: float) -> void:
	if Network.is_host:
		for index in _reserved.keys():
			_reserved[index] -= delta
			if _reserved[index] <= 0: _reserved.erase(index)
		for id in _active.keys():
			_advance(id, delta)
	var p := Globals.get_player_by_id(Network.steam_id)
	var index := -1
	if p and p.avatar is Human and not (p.is_typing or p.pause_menu.visible or p.buy_menu_active
			or p.admin_menu_active or p.input_holding_show_inventory or p.avatar.free_mouse_override):
		index = _entrance(p.avatar)
	var held := Input.is_physical_key_pressed(KEY_K)
	if not held: _until_release = false
	if _source >= 0 and (index != _source or not held):
		Network.send(1, self, "RPC_cancel")
		_source = -1
	if held and not _until_release and _source == -1 and index >= 0:
		_until_release = true
		_source = index
		_remaining = ROUTES[index][4]
		Network.send(1, self, "RPC_enter", [index])
	_feedback_time -= delta
	_prompt.visible = (index >= 0 or _feedback_time > 0) and not Globals.hud_hidden
	if _feedback_time > 0:
		_prompt.text = _feedback
	elif index >= 0:
		var suffix := "Hold K" if _source < 0 else "%.1f s" % maxf(_remaining, 0.0)
		_prompt.text = "VENT   /   %s     [ %s ]" % [ROUTES[index][3], suffix]
		_remaining -= delta


func _open(index: int) -> void:
	var id: int = ROUTES[index][1]
	if id == 0: return
	var leaf: Dictionary = get_parent().leaves[id]
	if not leaf.body.is_destroyed and leaf.target == 0.0:
		Network.send(0, get_parent(), "RPC_turn", [id, 1.0])


func RPC_enter(sender: int, source: int) -> void:
	if not Network.is_host or not Network.has_member(sender) or _active.has(sender): return
	if source < 0 or source >= ROUTES.size() or ROUTES[source][2] < 0: return
	var human: Human = Globals.get_human_by_id(sender)
	if _entrance(human) != source: return
	_open(source)
	_active[sender] = [source, ROUTES[source][4]]


func RPC_cancel(sender: int) -> void:
	if Network.is_host: _active.erase(sender)


func _advance(sender: int, delta: float) -> void:
	var trip: Array = _active[sender]
	var human: Human = Globals.get_human_by_id(sender)
	if _entrance(human) != trip[0]:
		_active.erase(sender)
		return
	var dest: int = ROUTES[trip[0]][2]
	trip[1] -= delta
	if trip[1] < 0.7: _open(dest)
	if trip[1] > 0: return
	_active.erase(sender)
	if _reserved.has(dest) or not _clear(dest):
		Network.send(sender, self, "RPC_finished", [false])
		return
	_reserved[dest] = 1.0
	Network.send(0, self, "RPC_arrive", [sender, dest])
	Network.send(sender, self, "RPC_finished", [true])


func RPC_arrive(sender: int, rider_id: int, dest: int) -> void:
	if not Network.is_member_host(sender) or dest < 0 or dest >= ROUTES.size(): return
	var h: Human = Globals.get_human_by_id(rider_id)
	if not h or not h.alive: return
	# Avoid compressing the skeleton into a single point as the spawn helper
	# does. This can trigger a fall or an injury when weapons are already held.
	var foot_y := minf(h.foot_L.global_position.y, h.foot_R.global_position.y)
	var change: Vector3 = ROUTES[dest][0] - h.hips.global_position
	change.y = ROUTES[dest][0].y + 0.125 - foot_y
	for bone: HumanBone in h.bones.get_children():
		if bone.severed: continue
		bone.global_position += change
		bone.linear_velocity = Vector3.ZERO
		bone.angular_velocity = Vector3.ZERO
	# Human computes balance using the previous physics frame's centroid
	# before refreshing these floor tests. Shift the cached pose as well.
	h.center_of_mass += change
	h.counterweight += change
	for cast in [h.ground_shapecast, h.stability_shapecast, h.belly_shapecast, h.waist_shapecast]:
		cast.force_shapecast_update()
	var moved := []
	for arm in [h.armL_manager, h.armR_manager]:
		var item: Item = arm.attached_item
		if item and not item in moved:
			item.global_position += change
			item.linear_velocity = Vector3.ZERO
			moved.append(item)


func _clear(index: int) -> bool:
	var floor_at: Vector3 = ROUTES[index][0]
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(floor_at + Vector3.UP * 0.2,
			floor_at - Vector3.UP * 0.3, 1)
	var result := space.intersect_ray(ray)
	if result.is_empty() or result.normal.y < 0.75: return false
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.80, 1.92, 0.80)
	q.shape = box
	q.transform = Transform3D(Basis.IDENTITY, floor_at + Vector3.UP * 1.02)
	q.collision_mask = 1 | 4 | 16 | 64 | 32768 | 65536 | 131072
	return space.intersect_shape(q, 1).is_empty()


func RPC_finished(sender: int, success: bool) -> void:
	if not Network.is_member_host(sender): return
	_source = -1
	_feedback = "Exit blocked" if not success else "Vent cleared"
	_feedback_time = 1.4
