extends Node3D
## The bank has both wall hinges and horizontal carton hinges, sliding grilles
## and inset panes. Move their original surfaces and collisions together.

const INTERACT := preload("res://objects/interaction_point.tscn")
const OPEN := preload("res://assets/audio/misc/door_open.ogg")
const CLOSE := preload("res://assets/audio/misc/door_closed.ogg")
const BREACH := preload("res://assets/audio/misc/door_break.ogg")
const CLICK := preload("res://assets/audio/interface/button_click_in.ogg")


# Native bullet impacts, explosions and World.RPC_batch_reset_objects all
# address DestructableProp nodes. Use stable names so peer paths match.
class Part extends DestructableProp:
	signal restored

	func RPC_reset(remote_id: int) -> void:
		super(remote_id)
		visible = true
		for child in get_children():
			if child is CollisionShape3D:
				child.disabled = false
		restored.emit()

	func break_apart() -> void:
		visible = false
		for child in get_children():
			if child is CollisionShape3D:
				child.set_deferred("disabled", true)


var leaves := {}
var panes := {}
var slabs := {}
var garage: Dictionary
var gate: Part
var raised := false
var _lift: Tween
var _siren: AudioStreamPlayer3D
var _red: OmniLight3D
var _keypad: InteractionPoint
var _code := ""
var _typing := false
var _digits := ""
var _ui: Label
var _notice_timeout := 0.0
var _crumble: AudioStream
var _white: Node3D
var _green: Node3D
var _broken_edges := {}


func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _basis(s: Dictionary) -> Basis:
	var x := _v(s.x)
	var y := _v(s.y)
	return Basis(x, y, x.cross(y)).orthonormalized()


func _mesh(id: int) -> Node3D:
	return get_parent().moving_mesh(id)


func _part(label: String, pivot: Vector3, boxes: Array, meshes: Array, hp: float) -> Part:
	var part := Part.new()
	part.name = label
	part.position = pivot
	part.base_health = hp
	part.health = hp
	part.can_destroy = hp > 0
	for box in boxes:
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = _v(box.size)
		collision.shape = shape
		collision.transform = Transform3D(_basis(box), _v(box.at) - pivot)
		part.add_child(collision)
	Network.set_authority(part, 1)
	add_child(part)
	for id in meshes:
		var node := _mesh(int(id))
		if node:
			node.reparent(part, true)
	part.destroyed.connect(part.break_apart)
	return part


func _interaction(parent: Node3D, at: Vector3, title: String, handler: Callable) -> InteractionPoint:
	var point := INTERACT.instantiate() as InteractionPoint
	point.name = "Handle_%02d" % parent.get_child_count()
	point.title = title
	point.interact_range = 2.2
	point.position = at - parent.global_position
	# Use a small outline around the handle. Drawing the whole source mesh
	# would put the labels off-screen when standing close to the door.
	var marker := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.14, 0.14, 0.14)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box.get_mesh_arrays())
	marker.mesh = mesh
	marker.visible = false
	point.add_child(marker)
	point.display_mesh = marker
	point.get_node("CollisionShape3D").shape = SphereShape3D.new()
	point.get_node("CollisionShape3D").shape.radius = 0.27
	point.interacted_with.connect(handler)
	parent.add_child(point)
	return point


func _play(clip: AudioStream, at: Vector3) -> void:
	if not clip: return
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = clip
	speaker.position = at
	speaker.max_distance = 22.0
	speaker.unit_size = 2.0
	speaker.finished.connect(speaker.queue_free)
	add_child(speaker)
	speaker.play()


func setup(data: Dictionary, props: Node3D) -> void:
	var folder: String = get_parent().content
	_crumble = AudioStreamWAV.load_from_file(folder.path_join("a521.wav"))
	for d in data.leaves:
		var id := int(d.id)
		# Use 22 cm of the stairwell sidelight for extra shoulder room.
		# The surrounding frame stays put. Move the glass, handle, panel
		# and collisions together so the doorway still closes completely.
		if id == 561:
			var factor := 1.23
			d.angle = deg_to_rad(-178.0)
			var pivot_z: float = d.pivot[2]
			d.grip[2] = pivot_z + (d.grip[2] - pivot_z) * factor
			for shape in d.boxes:
				shape.at[2] = pivot_z + (shape.at[2] - pivot_z) * factor
				shape.size[0] *= factor
			for pane in data.glass:
				if int(pane.leaf) == id:
					pane.at[2] = pivot_z + (pane.at[2] - pivot_z) * factor
					pane.size[0] *= factor
				elif int(pane.id) == 13:
					pane.size[0] -= 0.219
					pane.at[2] -= 0.1095
			for key in d.meshes:
				var panel := _mesh(int(key))
				panel.scale.z = factor
				panel.position.z = pivot_z * (1.0 - factor)
		var body := _part("Hinge_%d" % id, _v(d.pivot), d.boxes, d.meshes,
			120.0 if d.kind == "door" else 35.0)
		var leaf := { "data": d, "body": body, "handles": [], "panes": [],
			"target": float(d.start), "motion": null, "locked": d.locked }
		leaves[id] = leaf
		body.restored.connect(_reset_leaf.bind(id))
		body.destroyed.connect(_breach.bind(id))
		for side in [-1.0, 1.0]:
			var grip: Vector3 = _v(d.grip) + _v(d.normal) * (side * 0.12)
			leaf.handles.append(_interaction(body, grip, "", _use_leaf.bind(id)))
	for d in data.glass:
		var size := _v(d.size)
		var pane: Glass = props.glass(_v(d.at), size.x, size.y, 0.0, int(d.hp))
		pane.basis = _basis(d)
		panes[int(d.id)] = pane
		if int(d.leaf) != 0:
			var leaf: Dictionary = leaves[int(d.leaf)]
			pane.reparent(leaf.body, true)
			leaf.panes.append(pane)
	for id in leaves:
		_reset_leaf(id)

	for section in data.cover:
		var id := int(section.id)
		var slab := _part("Concrete_%d" % id, _v(section.boxes[0].at),
				section.boxes, [id], float(section.hp) * 35.0)
		slabs[id] = slab
		for piece_id in section.pieces:
			var edge := _mesh(int(piece_id))
			if edge:
				_broken_edges[int(piece_id)] = edge
				edge.visible = false
		slab.destroyed.connect(_crack.bind(section))
		slab.restored.connect(_reset_edges)
	_setup_garage(data.garage, folder)
	var ducts = load(get_script().resource_path.get_base_dir().path_join("vents.gd")).new()
	ducts.name = "Ducts"
	add_child(ducts)
	SaveSystem.keybinds_updated.connect(_refresh_prompts)
	_refresh_prompts()
	if not Network.is_host:
		Network.send(1, self, "RPC_request_access_state")


func _reset_edges() -> void:
	for mesh in _broken_edges.values():
		mesh.visible = false


func _crack(section: Dictionary) -> void:
	for id in section.pieces:
		if _broken_edges.has(int(id)): _broken_edges[int(id)].visible = true
	for id in section.remove:
		if _broken_edges.has(int(id)): _broken_edges[int(id)].visible = false
	_play(_crumble, _v(section.boxes[0].at))


func _reset_leaf(id: int) -> void:
	var leaf: Dictionary = leaves[id]
	leaf.locked = leaf.data.locked
	_set_pose(id, leaf.data.start, false)
	_prompt_leaf(leaf)


func _breach(id: int) -> void:
	var leaf: Dictionary = leaves[id]
	for point in leaf.handles:
		point.enabled = false
	for pane in leaf.panes:
		pane.collision_shape.set_deferred("disabled", true)
	_play(BREACH, leaf.body.global_position)


func _prompt_leaf(leaf: Dictionary) -> void:
	var action := "Close" if leaf.target != 0.0 else "Open"
	if leaf.locked: action = "Hold to pick lock"
	for point in leaf.handles:
		point.enabled = not leaf.body.is_destroyed
		point.duration = 2.5 if leaf.locked else 0.0
		point.title = leaf.data.kind.to_upper()
		point.description = "[%s] %s" % [SaveSystem.get_keybind_name(SaveSystem.keybind_grab), action]
		point.update()


func _refresh_prompts() -> void:
	for leaf in leaves.values():
		_prompt_leaf(leaf)
	for point in [_keypad, $Note]:
		point.description = "[%s] %s" % [SaveSystem.get_keybind_name(SaveSystem.keybind_grab),
				"Read note" if point == $Note else "Enter code"]
		point.update()


func _use_leaf(human: Human, pull: bool, id: int) -> void:
	if human and human.authority:
		Network.send(1, self, "RPC_use_leaf", [id, pull])


func _near(sender: int, position_on_map: Vector3) -> Human:
	if not Network.is_host or not Network.has_member(sender): return null
	var human: Human = Globals.get_human_by_id(sender)
	if not human or not human.alive or human.is_arrested or human.is_stunned: return null
	if human.head.global_position.distance_to(position_on_map) > 3.0: return null
	return human


func RPC_use_leaf(sender: int, id: int, pull: bool) -> void:
	if not leaves.has(id): return
	var leaf: Dictionary = leaves[id]
	if leaf.body.is_destroyed or (leaf.motion and leaf.motion.is_running()): return
	var handle: Vector3 = leaf.handles[0].global_position
	var human := _near(sender, handle)
	if not human: return
	if leaf.locked and not leaf.data.pick: return
	var next := 0.0 if leaf.target != 0.0 else 1.0
	if next != 0.0 and leaf.data.kind == "door":
		var tangent := _v(leaf.data.axis).cross(_v(leaf.data.grip) - _v(leaf.data.pivot))
		var toward := tangent.dot(human.hips.global_position - handle) * float(leaf.data.angle) > 0.0
		if toward != pull: next = -1.0
	Network.send(0, self, "RPC_turn", [id, next])


func RPC_turn(sender: int, id: int, target: float) -> void:
	if not Network.is_member_host(sender) or not leaves.has(id): return
	for key in [id, int(leaves[id].data.pair)]:
		if not leaves.has(key) or leaves[key].body.is_destroyed: continue
		leaves[key].locked = false
		_set_pose(key, target, true)
		_prompt_leaf(leaves[key])
	_play(CLOSE if target == 0.0 else OPEN, leaves[id].body.position)


func _set_pose(id: int, target: float, animate: bool) -> void:
	var leaf: Dictionary = leaves[id]
	if leaf.motion: leaf.motion.kill()
	if animate:
		var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_method(_move.bind(id), float(leaf.target), target, 0.52)
		leaf.motion = tween
	else:
		_move(target, id)
	leaf.target = target


func _move(t: float, id: int) -> void:
	var leaf: Dictionary = leaves[id]
	var slide := _v(leaf.data.slide)
	if slide.is_zero_approx():
		leaf.body.basis = Basis(_v(leaf.data.axis).normalized(), float(leaf.data.angle) * t)
	else:
		leaf.body.position = _v(leaf.data.pivot) + slide * t
	for pane in leaf.panes:
		pane.particle_position = pane.global_position


func _setup_garage(d: Dictionary, folder: String) -> void:
	garage = d
	# The spawner gives every peer the same unique level name.
	_code = str(1000 + (get_parent().get_parent().name.hash() % 9000))
	gate = _part("Shutter", _v(d.shape.at), [d.shape], [d.panel], 0.0)
	gate.restored.connect(_lift_gate.bind(false, false))
	_green = _mesh(int(d.green))
	_white = _mesh(int(d.white))
	_red = OmniLight3D.new()
	_red.light_color = Color("ff2517")
	_red.position = _v(d.light)
	_red.omni_range = 6.5
	add_child(_red)
	_siren = AudioStreamPlayer3D.new()
	_siren.position = _red.position
	_siren.max_distance = 54.0
	_siren.unit_size = 6.0
	var siren_clip := AudioStreamWAV.load_from_file(folder.path_join("a%d.wav" % int(d.alarm)))
	siren_clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	siren_clip.loop_end = roundi(siren_clip.get_length() * siren_clip.mix_rate)
	_siren.stream = siren_clip
	add_child(_siren)
	_keypad = _interaction(self, _v(d.keypad) - Vector3.RIGHT * 0.12, "GARAGE", _start_code)
	var note := _interaction(self, _v(d.note) + Vector3.RIGHT * 0.08, "MEMO", _read_note)
	note.name = "Note"
	# The source note is an invisible interaction proxy in play. A paper
	# mesh marks the inside surface so the code can be found without a HUD.
	var paper := MeshInstance3D.new()
	var card := BoxMesh.new()
	card.size = Vector3(0.008, 0.33, 0.24)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("ecd8a7")
	card.material = mat
	paper.mesh = card
	paper.position = _v(d.note)
	add_child(paper)
	var printout := Label3D.new()
	printout.text = "MEMO\n──────\nGARAGE\nACCESS\n\n[ %s ]" % _code
	printout.pixel_size = 0.001
	printout.font_size = 32
	printout.outline_size = 0
	printout.modulate = Color("292725")
	printout.position = paper.position + Vector3.RIGHT * 0.006
	printout.rotation.y = PI * 0.5
	add_child(printout)
	var layer := CanvasLayer.new()
	layer.layer = 25
	add_child(layer)
	_ui = Label.new()
	_ui.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ui.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ui.add_theme_font_size_override("font_size", 19)
	_ui.add_theme_constant_override("outline_size", 6)
	_ui.add_theme_color_override("font_outline_color", Color("12181c"))
	_ui.visible = false
	layer.add_child(_ui)
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lift_gate(false, false)


func _message(text: String, seconds: float) -> void:
	_ui.text = text
	_ui.visible = true
	_notice_timeout = seconds


func _read_note(human: Human, _alt: bool) -> void:
	if human and human.authority:
		_message(garage.text.replace("{0}", _code), 7.0)


func _start_code(human: Human, _alt: bool) -> void:
	if not human or not human.authority: return
	_typing = true
	_digits = ""
	_display_digits()


func _display_digits() -> void:
	_message("GARAGE    " + _digits.rpad(4, "_") + "\n\n0–9   Enter digits      Backspace   Delete      Esc   Cancel", 12.0)


func _input(event: InputEvent) -> void:
	if not _typing or not (event is InputEventKey) or not event.pressed or event.echo: return
	var key: int = event.keycode
	if key == KEY_ESCAPE:
		_typing = false
		_ui.visible = false
	elif key == KEY_BACKSPACE:
		_digits = _digits.left(maxi(0, _digits.length() - 1))
		_display_digits()
	elif (key >= KEY_0 and key <= KEY_9) or (key >= KEY_KP_0 and key <= KEY_KP_9):
		_digits += str(key - (KEY_KP_0 if key >= KEY_KP_0 else KEY_0))
		_play(CLICK, _keypad.position)
		_display_digits()
		if _digits.length() == 4:
			_typing = false
			if _digits == _code:
				Network.send(1, self, "RPC_enter_code", [_digits])
			else:
				_message("Incorrect code", 1.5)
	else:
		return
	get_viewport().set_input_as_handled()


func RPC_enter_code(sender: int, digits: String) -> void:
	if raised or digits != _code or not _near(sender, _keypad.global_position): return
	Network.send(0, self, "RPC_raise_gate")


func RPC_raise_gate(sender: int) -> void:
	if Network.is_member_host(sender) and not raised:
		_lift_gate(true, true)


func _lift_gate(opened: bool, animate: bool) -> void:
	if _lift: _lift.kill()
	raised = opened
	_typing = false
	_ui.visible = false
	_keypad.enabled = not opened
	if _green: _green.visible = opened
	if _white: _white.visible = not opened
	_red.visible = opened
	var dest := _v(garage.shape.at)
	if opened: dest.y += _v(garage.shape.size).y + 0.08
	if animate:
		_lift = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		_lift.tween_property(gate, "position", dest, 2.6).set_trans(Tween.TRANS_SINE)
		_siren.play()
		var camera := get_viewport().get_camera_3d()
		if camera and _keypad.global_position.distance_to(camera.global_position) < 3.0:
			_message("Bingo", 1.6)
	else:
		gate.position = dest
		if opened: _siren.play()
		else: _siren.stop()


func _process(delta: float) -> void:
	if raised:
		_red.light_energy = 5.0 + sin(Globals.time * 10.0) * 4.9
	if not _ui or not _ui.visible: return
	_notice_timeout -= delta
	var player := Globals.get_player_by_id(Network.steam_id)
	if _notice_timeout <= 0.0 or (_typing and (not player or not (player.avatar is Human)
			or player.avatar.head.global_position.distance_to(_keypad.global_position) > 2.6
			or player.is_typing or player.pause_menu.visible)):
		_ui.visible = false
		_typing = false


# New arrivals receive current door angles and damage after the map loads.
func RPC_request_access_state(sender: int) -> void:
	if not Network.is_host or not Network.has_member(sender): return
	var state := {}
	for id in leaves:
		var leaf: Dictionary = leaves[id]
		state[id] = [leaf.target, leaf.locked, leaf.body.health]
	var damage := {}
	for id in slabs: damage[id] = slabs[id].health
	var glass := {}
	for id in panes: glass[id] = panes[id].health
	Network.send(sender, self, "RPC_access_state", [state, damage, glass, raised])


func RPC_access_state(sender: int, state: Dictionary, damage: Dictionary, glass: Dictionary, opened: bool) -> void:
	if not Network.is_member_host(sender): return
	for id in state:
		var leaf: Dictionary = leaves[id]
		leaf.locked = state[id][1]
		_set_pose(id, state[id][0], false)
		_prompt_leaf(leaf)
		leaf.body.RPC_take_damage(sender, leaf.body.health - state[id][2])
	for id in damage:
		slabs[id].RPC_take_damage(sender, slabs[id].health - damage[id])
	for id in glass:
		var pane: Glass = panes[id]
		pane.health = glass[id]
		if pane.health <= 0:
			pane.collision_shape.disabled = true
			pane.mesh_instance.visible = false
	_lift_gate(opened, false)
