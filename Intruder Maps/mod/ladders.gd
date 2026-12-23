extends Node3D
## One local motor for all map-authored ladder volumes. Native Human physics
## handles limbs, damage and replication. No remote avatar is moved here.
signal finished(id: int, reached: bool)

var routes: Array[Dictionary] = []
var climber: Human
var current_id := -1
var _route: Dictionary
var _ascending := false
var _elapsed := 0.0
var _start: Vector3
var _prompt := Label.new()
var _world: StaticBody3D
var _assisted := false
var _metal := StandardMaterial3D.new()
var _paint := StandardMaterial3D.new()

func _vec(v: Array) -> Vector3:
	return Vector3(v[0], v[1], v[2])

func setup() -> void:
	process_physics_priority = 88
	var map = get_parent()
	var file: String = map.content.path_join("ladders.json")
	_world = map.get_node_or_null("MapCollision") as StaticBody3D
	var descriptors = JSON.parse_string(FileAccess.get_file_as_string(file))
	_metal.albedo_color = Color("61696b")
	_metal.metallic = 0.48
	_metal.roughness = 0.68
	_paint.albedo_color = Color("e4ac42")
	for desc in descriptors:
		var b := _vec(desc.bottom)
		var t := _vec(desc.top)
		var shaft := Vector3(desc.shaft[0], b.y, desc.shaft[1])
		var lip := Vector3(shaft.x, t.y + desc.rise, shaft.z)
		var duration := (lip.y - shaft.y) / 2.55
		var approach := maxf(0.38, b.distance_to(shaft) / 1.9)
		var transfer := maxf(0.58, t.distance_to(lip) / 1.9)
		var r := {"id": int(desc.id), "bottom": b, "top": t, "shaft": shaft,
			"lip": lip, "rise": float(desc.rise), "tight": bool(desc.tight),
			"a": approach, "b": approach + duration, "c": approach + duration + transfer,
			"duration": approach + duration + transfer + maxf(0.3, float(desc.rise) / 1.85)}
		if desc.has("lid"):
			r["lid"] = int(desc.lid)
		routes.append(r)
		if desc.has("base_grate"):
			_landing(b, Vector3(desc.base_grate[0], 0.09, desc.base_grate[1]))
		if not desc.grate.is_empty():
			var deck := _vec(desc.grate_center) if desc.has("grate_center") else t
			_landing(deck, Vector3(desc.grate[0], 0.09, desc.grate[1]))
		# Some sources use an unmarked trigger in place of physical rungs.
		if r.id >= 6800 or r.id in [4231, 4503, 2502, 3876, 57, 116]:
			_rails(r)
	if routes.is_empty():
		set_physics_process(false)
		set_process_unhandled_key_input(false)
		return
	var canvas := CanvasLayer.new()
	canvas.layer = 5
	add_child(canvas)
	canvas.add_child(_prompt)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.set_anchors_preset(Control.PRESET_CENTER)
	_prompt.offset_left = -220
	_prompt.offset_right = 220
	_prompt.offset_top = 95
	_prompt.offset_bottom = 133
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 20)
	_prompt.add_theme_constant_override("outline_size", 6)
	_prompt.add_theme_color_override("font_color", Color("ffdf96"))
	_prompt.hide()
	print("[Map Pack] Ladders ", routes.size())

func _human() -> Human:
	var p := Globals.get_player_by_id(Network.steam_id)
	if is_instance_valid(p) and p.avatar is Human and p.avatar.player == p and p.avatar.authority and p.avatar.alive:
		return p.avatar
	return null

func _busy(h: Human) -> bool:
	return h.is_ragdoll or h.forced_ragdoll or h.is_stunned or h.frozen or h.is_arrested or h.is_bound or h.is_restrained

func _nearest(h: Human) -> Array:
	if not h or _busy(h) or not is_instance_valid(h.hips):
		return []
	var p := h.player
	if p.is_typing or p.pause_menu.visible or p.admin_menu_active or p.buy_menu_active or p.input_holding_show_inventory or h.free_mouse_override:
		return []
	if not h.is_grounded and absf(h.hips.linear_velocity.y) > 2.0:
		return []
	var best: Array = []
	var limit := 1.30 * 1.30
	var mechanisms := get_parent().get_node_or_null("Mechanisms")
	for r in routes:
		if r.has("lid") and mechanisms and not mechanisms.lid_open(int(r.lid)):
			continue
		for up in [true, false]:
			var floor_pos: Vector3 = r.bottom if up else r.top
			var d := h.hips.global_position - floor_pos
			var score := (d - Vector3.UP * 0.9).length_squared()
			if score < limit and d.y > 0.27 and d.y < 1.60:
				best = [r, up]
				limit = score
	return best

func try_climb(h: Human) -> bool:
	if h != _human() or not h or is_instance_valid(climber):
		return false
	var mount := _nearest(h)
	if mount.is_empty():
		return false
	_route = mount[0]
	_ascending = mount[1]
	current_id = _route.id
	_start = h.hips.global_position
	_elapsed = 0.0
	climber = h
	return true

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode != KEY_J and event.keycode != KEY_J:
		return
	var h := _human()
	if not h or h.player.is_typing or h.player.pause_menu.visible:
		return
	if h == climber:
		_release(false)
	elif not try_climb(h):
		return
	get_viewport().set_input_as_handled()

func _physics_process(dt: float) -> void:
	_prompt.hide()
	var h := _human()
	if current_id >= 0:
		if not is_instance_valid(climber) or h != climber or _busy(h):
			_release(false)
			return
		_drive(h, dt)
		_prompt.text = "[J]   LET GO"
		_prompt.visible = current_id >= 0 and not Globals.hud_hidden
		return
	var mount := _nearest(h)
	if not mount.is_empty() and not Globals.hud_hidden:
		_prompt.text = "[J]   CLIMB " + ("UP" if mount[1] else "DOWN")
		_prompt.show()

func _path(u: float) -> Vector3:
	var r := _route
	var pos: Vector3
	if u < r.a:
		pos = r.bottom.lerp(r.shaft, smoothstep(0.0, r.a, u))
	elif u < r.b:
		pos = r.shaft.lerp(r.lip, (u-r.a)/(r.b-r.a))
	elif u < r.c:
		pos = r.lip.lerp(r.top + Vector3.UP * r.rise, smoothstep(r.b, r.c, u))
	else:
		pos = r.top + Vector3.UP * r.rise * (1.0 - smoothstep(r.c, r.duration, u))
	return pos + Vector3.UP * (0.72 if r.id >= 6800 or r.id in [758,3876] else 0.96)

func _drive(h: Human, dt: float) -> void:
	_elapsed += dt
	var total: float = _route.duration
	var t := clampf(_elapsed - 0.46, 0.0, total)
	var u := t if _ascending else total - t
	var target := _start.lerp(_path(u), smoothstep(0.0, 0.46, _elapsed))
	var error := target - h.hips.global_position
	if error.length() > 1.25:
		_release(false)
		return
	# Several ladder mouths are narrow crawl vents. Guide the native ragdoll
	# across that short, fixed mantle, restoring contacts before releasing.
	# Thin ledges and projecting rungs can catch the boots of the native
	# ragdoll. Only the fixed ladder path receives this clearance.
	var mantle: bool = u > _route.b - 1.0 and u < _route.duration - 0.07
	var lower_lip: bool = _route.id == 1795 and u < _route.a + 0.90
	var vent_climb: bool = _route.id >= 6800 or _route.id in [758,3876]
	_assist((vent_climb and t < total-0.025) or (mantle and (_route.tight or _route.id in [72,1795])) or lower_lip)
	h.get_node("falling_ragdoll_timer").stop()
	var speed := (error / dt).limit_length(4.25)
	var right := h.pivot.global_basis.x
	for bone: HumanBone in h.bones.get_children():
		if bone.disabled or bone.severed:
			continue
		var offset := Vector3.ZERO
		if bone == h.head:
			offset.y = 0.65
		elif bone == h.shoulders:
			offset.y = 0.43
		elif bone == h.foot_L or bone == h.foot_R:
			var s := 1.0 if bone == h.foot_L else -1.0
			offset = right * (0.12 * s) + Vector3.UP * (-0.82 + 0.08 * s * sin(_elapsed * 11))
		var correction := (h.hips.global_position + offset - bone.global_position) * 12.0
		bone.linear_velocity = speed + (correction.limit_length(3.0) if offset != Vector3.ZERO else Vector3.ZERO)
	if _elapsed >= total + 0.60:
		_release(error.length() < 0.50)

func _assist(value: bool) -> void:
	if value == _assisted:
		return
	_assisted = value
	if not is_instance_valid(_world) or not is_instance_valid(climber):
		return
	for bone: HumanBone in climber.bones.get_children():
		if value:
			bone.add_collision_exception_with(_world)
		else:
			bone.remove_collision_exception_with(_world)

func _exit_tree() -> void:
	_assist(false)

func _release(reached: bool) -> void:
	_assist(false)
	var id := current_id
	current_id = -1
	climber = null
	finished.emit(id, reached)

func _part(at: Vector3, size: Vector3, material: Material, yaw := 0.0) -> void:
	var panel := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	panel.mesh = box
	panel.material_override = material
	panel.position = at
	panel.rotation.y = yaw
	add_child(panel)

func _landing(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = at - Vector3.UP * size.y * 0.5
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	for n in 12:
		_part(body.position + Vector3.RIGHT * size.x * ((n+0.5)/12.0 - 0.5), Vector3(size.x/15.0, size.y, size.z), _metal)
	for side in [-1, 1]:
		_part(body.position + Vector3.BACK * (side * size.z * 0.5), Vector3(size.x, size.y, 0.06), _paint)

func _rails(r: Dictionary) -> void:
	var inward: Vector3 = (r.top - r.shaft) * Vector3(1,0,1)
	inward = inward.normalized()
	var axis := inward.cross(Vector3.UP)
	var base: Vector3 = r.shaft + inward * 0.34
	var height: float = r.top.y - base.y
	var yaw := atan2(-axis.z, axis.x)
	for sign_dir in [-1.0,1.0]:
		var at: Vector3 = base + axis * sign_dir * 0.32
		_part(at + Vector3.UP * height * 0.5, Vector3(0.055,height,0.055), _metal, yaw)
		_part(at + Vector3.UP * (height - 0.16), Vector3(0.062,0.32,0.062), _paint, yaw)
	for i in range(1, ceili(height/0.31)):
		_part(base + Vector3.UP * i * 0.31, Vector3(0.64,0.038,0.044), _metal, yaw)
