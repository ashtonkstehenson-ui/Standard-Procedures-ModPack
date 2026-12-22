extends Item
## Small hand-held gear specific to Bank Raid. The inherited item supplies
## native grips, interaction, movement and replicated hand transfers.

var _used := false
var _arm_delay := -1.0
@onready var _model := Node3D.new()


func _ready() -> void:
	super()
	collision_layer = 0
	$duffel_bag.hide()
	add_child(_model)
	_model.position = $CollisionShape3D.position
	var display: MeshInstance3D
	match id:
		"bank_vest":
			display = _part(Vector3.ZERO, Vector3(0.075, 0.29, 0.3), "38473e")
			for side in [-1, 1]:
				_part(Vector3(0, -0.153, side * 0.096), Vector3(0.065, 0.09, 0.055), "202c26")
				for i in 4:
					_part(Vector3(side * 0.039, -0.082 + i * 0.056, 0), Vector3(0.012, 0.026, 0.27), "586549")
				_part(Vector3(side * 0.046, -0.082, 0), Vector3(0.005, 0.029, 0.08), "e3ab4a")
		"bank_optic":
			zoom_fov = 18.0
			display = _part(Vector3.ZERO, Vector3(0.035, 0.061, 0.12), "475552")
			for side in [-1, 1]:
				for dims in [[0.0, 0.14, 0.031, "202627"], [0.042, 0.058, 0.036, "43534d"], [0.072, 0.004, 0.03, "4c93aa"], [-0.073, 0.015, 0.023, "101516"]]:
					var tube := CylinderMesh.new()
					tube.top_radius = dims[2]
					tube.bottom_radius = dims[2]
					tube.height = dims[1]
					tube.radial_segments = 16
					var part := _part(Vector3(0, dims[0], side * 0.049), Vector3.ONE, dims[3])
					part.mesh = tube
		"bank_peel":
			display = _part(Vector3.ZERO, Vector3(0.042, 0.045, 0.045), "ffe961")
			for i in 4:
				var dir := Vector3.UP.rotated(Vector3.RIGHT, i * PI / 2)
				var strip := _part(dir * 0.054, Vector3(0.02, 0.09, 0.044), "ffd328")
				strip.rotation.x = i * PI / 2
				_part(dir * 0.101, Vector3(0.015, 0.018, 0.018), "6c411a")
		_:
			display = _make_device()
	interaction_point.display_mesh = display
	interaction_point.display_mesh_rotated = Vector3.ZERO
	interaction_point.local_verts.clear()
	var bounds := AABB(-$CollisionShape3D.shape.size / 2, $CollisionShape3D.shape.size)
	for i in 8:
		interaction_point.local_verts.append(bounds.get_endpoint(i))
	interaction_point.title = inventory_name
	interaction_point.update()


func _make_device() -> MeshInstance3D:
	return null


func _part(at: Vector3, size: Vector3, tint: String) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var part := MeshInstance3D.new()
	part.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint)
	mat.roughness = 0.62
	part.material_override = mat
	part.position = at
	_model.add_child(part)
	return part


func _on_attached() -> void:
	_arm_delay = -1.0
	if id == "bank_optic" and anchor_master is Arm and anchor_master.direction == "R":
		# Native aim uses the right-hand item's zoom_fov & zoom_point.
		# Keep the viewpoint at the player rather than projecting through walls.
		zoom_point = anchor_master.human.eyespoint


func _on_detached() -> void:
	zoom_point = null
	_model.show()
	if id == "bank_peel" and Network.is_host:
		_arm_delay = 1.15


func _on_do_primary_action(main: Arm, _off: Arm) -> void:
	if id == "bank_vest" and anchor_master == main and Network.is_authority(self):
		Network.send(1, self, "RPC_fit_vest")


func RPC_fit_vest(sender: int) -> void:
	if not Network.is_host or _used or id != "bank_vest" or not is_attached or not anchor_master is Arm:
		return
	var human: Human = anchor_master.human
	if not is_instance_valid(human) or not human.alive or human.is_arrested:
		return
	if human.id != sender or Network.get_authority(self) != sender or anchor_master.attached_item != self:
		return
	_used = true
	Network.send(0, self, "RPC_apply_vest", [human.get_path()])
	Network.send(0, self, "RPC_detach")
	# The holder's normal detach updates their inventory on the next frame.
	await get_tree().create_timer(0.28).timeout
	Globals.remove_object(self)


func RPC_apply_vest(sender: int, target: NodePath) -> void:
	if not Network.is_member_host(sender) or id != "bank_vest":
		return
	var human := get_node_or_null(target) as Human
	if not human:
		return
	_used = true
	can_pick_up = false
	hide()
	# Match the native armored torso. Do not override helmet / head state.
	for bone in [human.hips, human.tummy, human.midsection, human.shoulders]:
		bone.armor = maxf(50.0, bone.armor)


func _physics_process(delta: float) -> void:
	super(delta)
	if id == "bank_optic" and is_instance_valid(zoom_point) and anchor_master is Arm:
		_model.visible = not (Network.is_authority(self) and anchor_master.human.input_movement_state == 2)
	if _used or _arm_delay < 0.0 or is_attached or not Network.is_host:
		return
	_arm_delay = maxf(0.0, _arm_delay - delta)
	if _arm_delay > 0.0:
		return
	var center: Vector3 = $CollisionShape3D.global_position
	for human in Globals.get_all_humans():
		if not is_instance_valid(human) or not human.alive or human.is_arrested or human.is_stunned or human.is_ragdoll:
			continue
		# Only the local player simulates movement input. Replicated feet
		# and the floor contact below work for both remote and local players.
		if minf(center.distance_to(human.foot_L.global_position), center.distance_to(human.foot_R.global_position)) > 0.27:
			continue
		var query := PhysicsRayQueryParameters3D.create(center + Vector3.UP * 0.035, center + Vector3.DOWN * 0.09, 1)
		if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			continue
		_used = true
		Network.send(0, human, "RPC_stun", [0.75])
		Network.send(0, human, "RPC_toggle_ragdoll", [true])
		Globals.remove_object(self)
		return


# Unused signal connections inherited from the native item.
func _on_mount_item(_main: Arm, _off: Arm) -> void:
	pass


func _on_release_primary_action(_main: Arm, _off: Arm) -> void:
	pass


func _on_inspect_timer_timeout() -> void:
	pass


func _on_log_timer_timeout() -> void:
	pass
