extends CanvasLayer

const GOLD := Color("ffcb60")
const BLUE := Color("8ee4ff")

var mode
var panel: PanelContainer
var title: Label
var sub: Label
var supplies: Label
var marker: Label
var steps: Array[ColorRect] = []
var ranks := {}
var partial := {}
var wait := 0.0
var lead_text := ""
var results := ""

func setup(manager) -> void:
	mode = manager
	layer = 3
	panel = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.offset_left = -225
	panel.offset_right = 225
	panel.offset_top = 18
	var style := StyleBoxFlat.new()
	style.bg_color = Color("0a1019e6")
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", style)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	title = _label(stack, 20, GOLD)
	var row := HBoxContainer.new()
	stack.add_child(row)
	# Keep every stage visible, even when the host chooses a 100-stage loop.
	if mode.GUNS.size() > 50:
		row.add_theme_constant_override("separation", 1)
	for i in mode.GUNS.size():
		var step := ColorRect.new()
		step.custom_minimum_size.y = 4
		step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(step)
		steps.append(step)
	sub = _label(stack, 15, Color.WHITE)
	supplies = _label(stack, 15, BLUE)
	supplies.hide()
	marker = _label(self, 15, BLUE)
	marker.add_theme_constant_override("outline_size", 6)
	visible = false

func _label(parent: Node, size: int, tint: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label

func _points(id: int) -> int:
	return ranks[id] * mode.kills_per_stage + partial.get(id, 0)

func _score(id: int) -> String:
	return "%d/%d" % [_points(id), steps.size() * mode.kills_per_stage]

func set_scores(standings: Dictionary, progress: Dictionary) -> void:
	if standings.get(Network.steam_id, 0) > ranks.get(Network.steam_id, 0):
		title.modulate = Color(1.6, 1.6, 1.6)
		create_tween().tween_property(title, "modulate", Color.WHITE, 0.7)
	ranks = standings
	partial = progress
	var level: int = ranks.get(Network.steam_id, -1)
	for i in steps.size():
		steps[i].color = GOLD if i < level else (BLUE if i == level else Color("394551"))
	var order := ranks.keys()
	order.sort_custom(func(a, b): return _points(a) > _points(b))
	lead_text = "FREE FOR ALL"
	results = ""
	for i in order.size():
		var id = order[i]
		var score_line := "%s    %s" % [Globals.get_displayname_by_id(id), _score(id)]
		if i == 0:
			lead_text = "LEAD   " + score_line
		elif i == 1 and _points(id) == _points(order[0]):
			lead_text = "TIED LEAD    " + _score(id)
		results += ("\n" if i > 0 else "") + score_line

func _process(delta: float) -> void:
	visible = mode.current_phase in [mode.PHASE.SETUP, mode.PHASE.INGAME, mode.PHASE.FINALWIN] and not Globals.hud_hidden
	if not visible:
		return
	var stage: int = ranks.get(Network.steam_id, -1)
	var maximum: int = mode.GUNS.size()
	var human: Human = Globals.get_human_by_id(Network.steam_id)
	var target: Human = mode.practice_target
	marker.visible = false
	supplies.visible = stage >= 0 and mode.current_phase == mode.PHASE.INGAME and is_instance_valid(human) and human.alive
	if supplies.visible:
		var amount: int = mode.bandage_count(Network.steam_id)
		var slot := human.inventory.inventory_item_capture_slot_4
		var quick: bool = is_instance_valid(slot.inventory_item) and slot.inventory_item.item == mode.bandages.get(Network.steam_id)
		supplies.text = ("[4]   " if quick else "") + "BANDAGES   %d" % amount
	if mode.current_phase == mode.PHASE.FINALWIN or stage == maximum:
		panel.offset_top = 160
		title.text = "GUN GAME    /    RESULTS"
		sub.text = results
		return
	if stage < 0:
		title.text = "GUN GAME    /    SPECTATING"
	elif mode.current_phase == mode.PHASE.SETUP:
		title.text = "GUN GAME    /    FREE FOR ALL"
		var goal := "One kill" if mode.kills_per_stage == 1 else "%d kills" % mode.kills_per_stage
		sub.text = "%s per stage. Finish with the %s." % [goal, mode.TITLES.back()]
		sub.text += "\nStart with one bandage. Earn one per kill until you die."
		if mode.demote_on_death:
			sub.text += "\nDeath costs one stage and resets its progress."
		return
	elif not is_instance_valid(human) or not human.alive:
		wait += delta
		title.text = "RESPAWN    /    %d" % maxi(0, ceili(mode.RESPAWN - wait))
	else:
		wait = 0.0
		var next := "FINAL WEAPON" if stage == maximum - 1 else "NEXT   " + str(mode.TITLES[stage + 1])
		title.text = "%02d/%02d    %s    /    %s" % [stage + 1, maximum, mode.TITLES[stage], next]
	var detail := lead_text
	if Network.is_offline_lobby:
		if is_instance_valid(target) and target.alive:
			detail = "PRACTICE    /    SHOOT THE TARGET"
			_target_marker(target)
		else:
			detail = "NEW TARGET INBOUND"
	if stage >= 0 and mode.kills_per_stage > 1:
		detail = "STAGE KILLS   %d/%d    /    %s" % [partial.get(Network.steam_id, 0), mode.kills_per_stage, detail]
	# The native timer fades with the context menu, even while visible.
	var seconds := floori(mode.round_timer.time_left)
	sub.text = ("%d:%02d     /     %s" % [seconds / 60, seconds % 60, detail]) if mode.context_menu.phase_info.position.y < -30 else detail

func _target_marker(target: Human) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var pos := target.head.global_position + Vector3.UP * 0.38
	var screen := get_viewport().get_visible_rect().size
	var point := camera.unproject_position(pos)
	var behind := camera.is_position_behind(pos)
	var suffix := ""
	if behind or point.x < 0 or point.x > screen.x:
		var left := camera.to_local(pos).x < 0
		suffix = "  <" if left else "  >"
		point = Vector2(0 if left else screen.x, screen.y * 0.5)
	marker.text = "TARGET   %dm%s" % [roundi(camera.global_position.distance_to(pos)), suffix]
	marker.reset_size()
	point.y -= 12.0
	marker.position = (point - marker.size * 0.5).clamp(Vector2(16, 106), screen - marker.size - Vector2(16, 16))
	marker.visible = true
