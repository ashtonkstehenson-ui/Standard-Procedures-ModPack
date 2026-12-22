extends CameraItem
## A tethered observation balloon. Only its owner renders the video. Peers
## receive the deploy/retract state and draw the rig over the holder.

const HEIGHT := 12.0
const SPEED := 3.2
var deployed := false
var altitude := 0.0
var zoomed := false
var _rig: Node3D
var _cord: MeshInstance3D
var _hud: CanvasLayer
var _readout: Label
var _screen: TextureRect

func _ready() -> void:
	super()
	# Reuse the existing camera's SubViewport and hand attachment. The
	# stock photo filter is for a printed square image, not the live display.
	VIEWPORT.size = Vector2i(560,315)
	for node in VIEWPORT.get_children():
		if node is CanvasItem:
			node.hide()
	_build_rig()
	_build_display()

func _local() -> bool:
	return (is_attached and is_instance_valid(anchor_master) and anchor_master is Arm
		and is_instance_valid(anchor_master.human) and anchor_master.human.alive
		and anchor_master.human.authority and Network.is_authority(self))

func _on_attached() -> void:
	_retract()

func _on_detached() -> void:
	_retract()

func _on_do_primary_action(main_arm: Arm, _off_arm: Arm) -> void:
	if _local() and main_arm == anchor_master:
		Network.send(0, self, "RPC_balloon", [not deployed])

func _on_do_secondary_action(main_arm: Arm, _off_arm: Arm) -> void:
	if _local() and main_arm == anchor_master and deployed:
		zoomed = not zoomed

func RPC_balloon(remote_id: int, active: bool) -> void:
	if remote_id != Network.get_authority(self):
		return
	if not active:
		_retract()
	elif is_attached and anchor_master is Arm and anchor_master.human.alive:
		deployed = true
		_rig.visible = true
		_cord.visible = true

func _retract() -> void:
	deployed = false
	altitude = 0.0
	zoomed = false
	_rig.visible = false
	_cord.visible = false
	_hud.visible = false
	enable_viewport(false)

func _physics_process(delta: float) -> void:
	super(delta)
	if not deployed:
		return
	if not is_attached or not is_instance_valid(anchor_master) or not (anchor_master is Arm) or not anchor_master.human.alive:
		_retract()
		return
	var h: Human = anchor_master.human
	var start := h.head.global_position
	# Shorten the tether under cover. Cast from the wearer each tick so
	# carrying the handset through a doorway cannot leave a lens on the roof.
	var query := PhysicsRayQueryParameters3D.create(start, start + Vector3.UP * (HEIGHT + 0.86), 1, [get_rid()])
	query.hit_back_faces = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var ceiling := HEIGHT
	if hit:
		ceiling = maxf(0.0, hit.position.y - start.y - 0.86)
	altitude = minf(ceiling, altitude + SPEED * delta)
	_rig.global_position = start + Vector3.UP * maxf(0.10, altitude)
	_rig.visible = altitude >= 0.25
	_cord.visible = _rig.visible
	if _cord.visible:
		var axis := _rig.global_position - global_position
		var up := Vector3.RIGHT if absf(axis.normalized().y) > 0.95 else Vector3.UP
		_cord.global_transform = Transform3D(Basis.looking_at(axis, up).scaled_local(Vector3(1,1,axis.length())),
			global_position + axis * 0.5)

func _process(delta: float) -> void:
	super(delta)
	if not _local():
		_hud.visible = false
		return
	var h: Human = anchor_master.human
	var player: Player = h.player
	_hud.visible = is_instance_valid(player) and player.avatar == h and not (player.pause_menu.visible
		or player.buy_menu_active or player.admin_menu_active or player.input_holding_show_inventory)
	var live := deployed and altitude >= 0.25 and _hud.visible
	if live != (VIEWPORT.render_target_update_mode == SubViewport.UPDATE_ALWAYS):
		enable_viewport(live)
		# Avoid feedback from the camera's own display.
		VIEWPORT_PLANE.visible = false
	_screen.visible = live
	if live:
		CAMERA.global_position = _rig.global_position - Vector3.UP * 0.08
		var yaw := h.pivot.global_rotation.y
		var pitch := clampf(h.pivot.global_rotation.x + 0.48, -0.3, 1.48)
		var look := Vector3.BACK.rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, yaw)
		CAMERA.look_at(CAMERA.global_position + look, Vector3.UP)
		CAMERA.fov = 33.0 if zoomed else 66.0
		_readout.text = "BLOONCAM   /   LIVE     %.1f m    %s" % [altitude,"2x" if zoomed else "1x"]
	elif deployed:
		_readout.text = "BLOONCAM   /   LOW CLEARANCE"
	else:
		_readout.text = "BLOONCAM   /   PRIMARY TO DEPLOY"

func _part(parent: Node3D, mesh: Mesh, color: Color, y: float) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	part.material_override = mat
	part.position.y = y
	parent.add_child(part)
	return part

func _build_rig() -> void:
	_rig = Node3D.new()
	_rig.top_level = true
	_rig.visible = false
	add_child(_rig)
	var shell := SphereMesh.new()
	shell.radius = 0.25
	shell.height = 0.64
	_part(_rig, shell, Color("e46936"), 0.47)
	var band := CylinderMesh.new()
	band.top_radius = 0.253
	band.bottom_radius = 0.253
	band.height = 0.075
	_part(_rig, band, Color("ffe4aa"), 0.47)
	var housing := BoxMesh.new()
	housing.size = Vector3(0.14,0.21,0.11)
	_part(_rig, housing, Color("292b31"), 0.08)
	var wire := BoxMesh.new()
	wire.size = Vector3(0.009,0.009,1)
	_cord = _part(self, wire, Color("35302e"), 0)
	_cord.top_level = true
	_cord.visible = false

func _build_display() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 4
	_hud.visible = false
	add_child(_hud)
	_readout = Label.new()
	_readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_readout.add_theme_color_override("font_color", Color("ffdf9a"))
	_readout.add_theme_color_override("font_outline_color", Color("131313"))
	_readout.add_theme_constant_override("outline_size", 6)
	_readout.position = Vector2(24,32)
	_hud.add_child(_readout)
	_screen = TextureRect.new()
	_screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_screen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	_screen.texture = VIEWPORT.get_texture()
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.visible = false
	_hud.add_child(_screen)
	_screen.anchor_right = 0.42
	_screen.anchor_bottom = 0.52
	_screen.offset_left = 24
	_screen.offset_top = 60
