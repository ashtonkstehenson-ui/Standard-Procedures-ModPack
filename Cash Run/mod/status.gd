extends CanvasLayer

const BLUE := Color("76d8ff")
const GOLD := Color("ffcb60")

var mode
var label: Label
var bg: StyleBoxFlat
var marker: DynamicLabel
var outlines: Array[Node3D] = []
var status := -1
var local_team := -1
var previous_phase := -1

func setup(manager, guard: CollisionShape3D, target: CollisionShape3D) -> void:
	mode = manager
	layer = 3
	_draw_zone(guard, BLUE)
	_draw_zone(target, GOLD)
	var panel := PanelContainer.new()
	add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.offset_left = -215
	panel.offset_right = 215
	panel.offset_top = 24
	panel.offset_bottom = 64
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg = StyleBoxFlat.new()
	bg.bg_color = Color(0.035, 0.05, 0.07, 0.88)
	bg.border_width_bottom = 3
	panel.add_theme_stylebox_override("panel", bg)
	label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 20)
	panel.add_child(label)
	visible = false

func _draw_zone(box: CollisionShape3D, tint: Color) -> void:
	# These markers are purely visual. The mode queries the original shapes.
	var border := Node3D.new()
	box.add_child(border)
	border.visible = false
	outlines.append(border)
	var size: Vector3 = box.shape.size
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = tint
	for direction in [-1, 1]:
		_strip(border, paint, Vector3(size.x, 0.026, 0.055), Vector3(0, 0, direction * size.z / 2.0), size.y)
		_strip(border, paint, Vector3(0.055, 0.026, size.z), Vector3(direction * size.x / 2.0, 0, 0), size.y)

func _strip(parent: Node3D, paint: Material, size: Vector3, center: Vector3, height: float) -> void:
	var strip := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	strip.mesh = mesh
	strip.material_override = paint
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(strip)
	strip.position = center + Vector3.UP * (0.045 - height / 2.0)

func set_status(value: int) -> void:
	status = value
	_refresh()

func _process(_delta: float) -> void:
	visible = mode.current_phase == mode.PHASE.INGAME and status >= 0 and not Globals.hud_hidden
	var phase: int = mode.current_phase
	var team: int = mode.get_player_stat(Network.steam_id, "team")
	if phase != previous_phase or local_team != team:
		previous_phase = phase
		local_team = team
		_refresh()

func _refresh() -> void:
	var active: bool = previous_phase in [mode.PHASE.SETUP, mode.PHASE.INGAME]
	for border in outlines:
		border.visible = active
	var steal: bool = local_team == mode.TEAM.BANDIT
	var watching: bool = local_team == mode.TEAM.SPECTATOR
	var taken: bool = status == mode.State.STOLEN
	var tint := GOLD if taken else BLUE
	var text := "TAKE THE BAG" if steal else "GUARD THE BAG"
	match status:
		mode.State.RELOCATING:
			text = "SMOG HAS THE BAG" if steal else "STAY INSIDE THE BLUE LINE"
		mode.State.STOLEN:
			text = "DELIVER TO GOLD ZONE" if steal else "STOP THE CARRIER"
		mode.State.DROPPED:
			text = "BAG DROPPED"
			tint = GOLD
		mode.State.RETURNED:
			text = "BAG RETURNED"
		mode.State.ELIMINATED:
			text = "SMOG ELIMINATED"
			tint = GOLD
		mode.State.CAPTURED:
			text = "CASH DELIVERED"
			tint = GOLD
		mode.State.DEFENDED:
			text = "CASH DEFENDED"
	if watching:
		match status:
			mode.State.GUARDED: text = "BAG GUARDED"
			mode.State.RELOCATING: text = "SMOG HAS THE BAG"
			mode.State.STOLEN: text = "BAG STOLEN"
	label.text = "CASH RUN   /   " + text
	label.modulate = tint
	bg.border_color = tint
	var next: DynamicLabel
	if active and local_team == mode.TEAM.BANDIT:
		if taken:
			next = mode.level.duffel_depot.dynamic_label
		elif status != mode.State.DROPPED:
			next = mode.level.hostage_depot.dynamic_label
	if is_instance_valid(marker) and marker != next:
		marker.RPC_disable(Network.steam_id)
	marker = next
	if marker:
		marker.label.text = "EXTRACT" if taken else "GUARD ZONE"
		if not marker.enabled or not marker.info.visible:
			marker.RPC_enable(Network.steam_id)

