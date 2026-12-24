extends CanvasLayer
## Local route guide. Mark ladders, cable anchors and walk-in duct entrances.
var pins: Array = []
var legend := Label.new()

func _ready() -> void:
	layer = 12
	visible = false
	var terrain := get_parent()
	var ladder = terrain.get_node_or_null("Ladders")
	if ladder:
		for route in ladder.routes:
			_pin(route.bottom, "J   LADDER UP", Color("ffdb85"), str(route.id))
			_pin(route.top, "J   LADDER DOWN", Color("ffdb85"), str(route.id))
	for cable in terrain.get_children():
		if cable.is_in_group("BankRaidZipline"):
			_pin(cable.launch, "J   ZIP   " + cable._line_name, Color("ffab64"))
			_pin(cable.landing, "K   WINCH   " + cable._line_name, Color("80e7fa"))
	for port in terrain.data.get("vent_entries", []):
		_pin(terrain.vec(port), "CROUCH   VENT", Color("95f5c8"))
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	legend.text = "ROUTES    /    J   Ride or climb    /    K   Winch up    /    Crouch   Vents"
	if pins.is_empty():
		legend.text = "No travel markers on this map"
	legend.text += "    /    Hold F7   Unstuck"
	_style(legend, Color.WHITE)
	add_child(legend)
	legend.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	legend.position.y = 82

func _style(tag: Label, tint: Color) -> void:
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_theme_font_size_override("font_size", 16)
	tag.add_theme_color_override("font_color", tint)
	tag.add_theme_color_override("font_outline_color", Color("0a1117"))
	tag.add_theme_constant_override("outline_size", 3)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("08121ddd")
	panel.content_margin_left = 6
	panel.content_margin_right = 6
	panel.content_margin_top = 3
	panel.content_margin_bottom = 3
	panel.border_width_left = 2
	panel.border_color = tint
	tag.add_theme_stylebox_override("normal", panel)

func _pin(at: Vector3, caption: String, tint: Color, pair_id: String = "") -> void:
	var tag := Label.new()
	_style(tag, tint)
	add_child(tag)
	pins.append({"pair":pair_id,"at": at + Vector3.UP * 1.2, "label": tag, "caption": caption})

func _process(_dt: float) -> void:
	var camera := get_viewport().get_camera_3d()
	visible = is_instance_valid(camera) and Input.is_physical_key_pressed(KEY_F8) and not Globals.hud_hidden
	if not visible:
		return
	_draw_pins(camera)

func _draw_pins(camera: Camera3D) -> void:
	var bounds := get_viewport().get_visible_rect().grow(-8.0)
	var used: Array[Rect2] = [legend.get_global_rect(),Rect2(bounds.get_center()-Vector2(95,32),Vector2(190,75))]
	var picked := {}
	var counts := [0,0]
	for pin in pins:
		pin.distance = camera.global_position.distance_to(pin.at)
	pins.sort_custom(func(a,b): return a.distance < b.distance)
	for pin in pins:
		var tag: Label = pin.label
		var point: Vector3 = pin.at
		tag.hide()
		var kind := 0 if str(pin.pair).is_empty() else 1
		if counts[kind] >= 3 or picked.has(pin.pair):
			continue
		if camera.is_position_behind(point):
			continue
		var center := camera.unproject_position(point)
		if not bounds.has_point(center):
			continue
		tag.text = "%s    %d m" % [pin.caption, roundi(camera.global_position.distance_to(point))]
		tag.reset_size()
		var pos := center - tag.size * 0.5
		pos.x = clampf(pos.x, bounds.position.x, bounds.end.x - tag.size.x)
		var box := Rect2(pos, tag.size).grow(2.0)
		var clear := false
		for i in 4:
			clear = true
			for other in used:
				if other.intersects(box):
					clear = false
					break
			if clear: break
			box.position.y += box.size.y + 2
		if clear and bounds.encloses(box):
			counts[kind] += 1
			if kind == 1: picked[pin.pair] = true
			used.append(box)
			tag.position = box.position + Vector2(2,2)
			tag.show()

