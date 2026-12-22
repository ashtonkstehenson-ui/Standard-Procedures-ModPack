extends CanvasLayer

const GOLD := Color("ffcf6a")
const BLUE := Color("78dcff")
const RED := Color("ff7860")
const INK := Color("09111bf2")
const BEEP := preload("res://assets/audio/item/beep.ogg")

var mode
var banner := Label.new()
var meter := ColorRect.new()
var _trim := StyleBoxFlat.new()
var _tags: Array[Label] = []
var _zones: Array[Node3D] = []
var device := Node3D.new()
var _beacon: MeshInstance3D
var _sound := AudioStreamPlayer3D.new()
var _pulse := 0.0

func setup(manager) -> void:
	mode = manager
	layer = 3
	visible = false
	_style(banner, GOLD, 18, _trim)
	banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner.offset_left = -188
	banner.offset_right = 188
	banner.offset_top = 22
	banner.offset_bottom = 60
	banner.add_child(meter)
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter.position.y = 36
	for i in 2:
		var tint := GOLD if i == 0 else BLUE
		var tag := Label.new()
		_style(tag, tint, 16, StyleBoxFlat.new())
		_tags.append(tag)
		var zone := Node3D.new()
		mode.add_child(zone)
		zone.position = mode.sites[i]
		zone.hide()
		_zones.append(zone)
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.outer_radius = mode.RADIUS + 0.03
		torus.inner_radius = mode.RADIUS - 0.03
		torus.rings = 48
		torus.ring_segments = 6
		ring.mesh = torus
		ring.material_override = _paint(tint)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		zone.add_child(ring)
		ring.position.y = 0.04
		var glyph := Label3D.new()
		glyph.text = mode.letter(i)
		glyph.modulate = tint
		glyph.font_size = 128
		glyph.pixel_size = 0.006
		glyph.outline_size = 12
		glyph.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		zone.add_child(glyph)
		glyph.position.y = 0.63
	_device()
	show_site(-1)

func _style(label: Label, tint: Color, size: int, bg: StyleBoxFlat) -> void:
	add_child(label)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", tint)
	bg.bg_color = INK
	bg.border_width_left = 3
	bg.border_color = tint
	bg.content_margin_left = 9
	bg.content_margin_right = 9
	bg.content_margin_top = 3
	bg.content_margin_bottom = 3
	label.add_theme_stylebox_override("normal", bg)

func _paint(color: Color) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = color
	return paint

func _part(at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	part.mesh = box
	part.position = at
	part.material_override = _paint(tint)
	device.add_child(part)
	return part

# A static objective, with no physics ownership or pickup interaction.
func _device() -> void:
	mode.add_child(device)
	device.hide()
	_part(Vector3(0,0.10,0), Vector3(0.54,0.18,0.37), Color("222835"))
	_part(Vector3(0,0.115,0), Vector3(0.55,0.016,0.38), Color("697783"))
	for side in [-1,1]:
		_part(Vector3(side * 0.19,0.105,0), Vector3(0.045,0.2,0.39), Color("ee982d"))
	_part(Vector3(0,0.203,0), Vector3(0.26,0.04,0.16), Color("0a0d10"))
	_beacon = _part(Vector3(0,0.233,0), Vector3(0.20,0.025,0.07), RED)
	_sound.stream = BEEP
	_sound.volume_db = -9.0
	_sound.unit_size = 3.0
	_sound.max_distance = 24.0
	device.add_child(_sound)

func show_site(index: int) -> void:
	for i in 2:
		_zones[i].get_child(1).visible = index == -1
	device.visible = index >= 0
	_sound.stop()
	if index >= 0:
		device.position = mode.sites[index]
		_pulse = 0.0

func _process(delta: float) -> void:
	var live: bool = mode.current_phase == mode.PHASE.INGAME
	var armed: int = mode.armed
	for i in 2:
		_zones[i].visible = live and (armed < 0 or i == armed)
	device.visible = live and armed >= 0
	var remaining: float = mode.round_timer.time_left
	if device.visible:
		_pulse -= delta
		if _pulse <= 0.0:
			_pulse = clampf(remaining / 16.0, 0.24, 1.0)
			_sound.play()
		_beacon.visible = _pulse > 0.15
	visible = live and not Globals.hud_hidden
	if not visible:
		return
	var team: int = mode.get_player_stat(Network.steam_id, "team")
	var attacking: bool = team == mode.TEAM.BANDIT
	var tint := GOLD if attacking else BLUE
	var action := "PLANT AT A OR B" if attacking else "GUARD A AND B"
	if team == mode.TEAM.SPECTATOR:
		action = "DEFUSAL"
	if mode.practice:
		action = "PRACTICE   /   ENTER A OR B TO ARM"
	if armed >= 0:
		action = "GUARD " if attacking else "DEFUSE "
		if team == mode.TEAM.SPECTATOR:
			action = "BOMB AT "
		action += mode.letter(armed)
		tint = RED
	if mode.nearby >= 0:
		var verb := "PLANT" if armed < 0 else "DEFUSE"
		var duration: float = mode.plant_seconds if armed < 0 else mode.disarm_seconds
		action = "HOLD Y   /   %s %s   /   %ss" % [verb, mode.letter(mode.nearby), str(int(duration))]
	# The stock clock slides off screen between the opening and final seconds.
	if mode.context_menu.phase_info.position.y < -30:
		var seconds := floori(remaining)
		action += "    %d:%02d" % [seconds / 60, seconds % 60]
	banner.text = action
	if _trim.border_color != tint:
		_trim.border_color = tint
		banner.add_theme_color_override("font_color", tint)
	meter.color = tint
	meter.size = Vector2(banner.size.x * mode.progress, 3)
	_markers(get_viewport().get_camera_3d(), armed)

func _markers(camera: Camera3D, armed: int) -> void:
	var size := get_viewport().get_visible_rect().size
	for i in 2:
		var tag := _tags[i]
		tag.visible = camera != null and (armed < 0 or armed == i)
		if not tag.visible:
			continue
		var at: Vector3 = mode.sites[i] + Vector3.UP * 1.35
		var distance := camera.global_position.distance_to(at)
		if distance < 2.0:
			tag.hide()
			continue
		var point := camera.unproject_position(at)
		var local := camera.to_local(at)
		var arrow := ""
		if local.z >= 0.0 or point.x < 45 or point.x > size.x - 45:
			var left := local.x < 0.0
			arrow = "<  " if left else "  >"
			point = Vector2(70 if left else size.x - 70, size.y * 0.48)
		var caption := "%s   %dm" % [mode.letter(i), roundi(distance)]
		tag.text = (arrow + caption) if local.x < 0.0 else (caption + arrow)
		tag.reset_size()
		point.y = clampf(point.y - 42, 120, size.y - 120)
		point.x = clampf(point.x, 70, size.x - 70)
		if absf(point.x - size.x * 0.5) < 90 and absf(point.y - size.y * 0.5) < 55:
			point.y = size.y * 0.5 - 66
		tag.position = point - tag.size * 0.5
		if i > 0 and _tags[0].visible and tag.get_rect().intersects(_tags[0].get_rect().grow(4)):
			tag.position.y = _tags[0].position.y + _tags[0].size.y + 5
