extends Item
## Inherit the game's grip, interaction point and networking. This is a plain
## hand-held item, so it has no DuffelBag balance or cash transfer methods.

var _transferring: Arm


func _ready() -> void:
	super()
	add_to_group("bank_case")
	# Use only the Item interaction, never a second free-hand physics joint.
	collision_layer = 0
	$duffel_bag.hide()
	$CollisionShape3D2.disabled = true
	var collider: CollisionShape3D = $CollisionShape3D
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.16, 0.345, 0.53)
	collider.shape = shape
	collider.transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.25, 0))
	# The original handle origin sits at the hand. Local +Y points down.
	var body := _part(collider.position, shape.size, Color("25313c"))
	_part(Vector3(0, 0.015, 0), Vector3(0.028, 0.028, 0.18), Color("101419"))
	for side in [-1, 1]:
		_part(Vector3(0, 0.049, side * 0.08), Vector3(0.026, 0.08, 0.022), Color("aeb9bc"))
		_part(Vector3(0, 0.25, side * 0.225), Vector3(0.166, 0.35, 0.021), Color("95a4ac"))
		_part(Vector3(0, 0.082, side * 0.17), Vector3(0.095, 0.023, 0.045), Color("dba657"))
		_part(Vector3(side * 0.081, 0.24, 0), Vector3(0.005, 0.083, 0.235), Color("e9b050"))
		_part(Vector3(side * 0.085, 0.24, 0), Vector3(0.005, 0.047, 0.025), Color("23272a"))
	interaction_point.display_mesh = body
	interaction_point.display_mesh_rotated = Vector3.ZERO
	interaction_point.local_verts.clear()
	for vertex in body.mesh.get_mesh_arrays()[Mesh.ARRAY_VERTEX]:
		interaction_point.local_verts.append(vertex)
	interaction_point.title = inventory_name
	interaction_point.update()


func RPC_specimen(sender: int, slot: int) -> void:
	if not Network.is_member_host(sender) or slot not in [0, 1]:
		return
	inventory_name = "Specimen A" if slot == 0 else "Specimen B"
	interaction_point.title = inventory_name
	interaction_point.update()


func _part(at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.56
	mat.metallic = 0.25
	mesh.material = mat
	part.mesh = mesh
	part.position = at
	add_child(part)
	return part


func RPC_authenticate_grab(remote_id: int, target_arm_path: String):
	if not Network.is_host or is_attached or not can_pick_up or is_instance_valid(pin):
		return
	var hand := get_node_or_null(target_arm_path) as Arm
	if not hand or hand.attached_item or not is_instance_valid(hand.human) or hand.human.id != remote_id:
		return
	var mode = Globals.gamemode
	if is_instance_valid(mode) and mode.has_method("can_take_case") and mode.can_take_case(self, hand.human):
		super(remote_id, target_arm_path)


func RPC_reattach(remote_id: int, new_anchor_path: String, new_anchor_master_path: String, quick: bool = true):
	# A dropped item retains its last owner's physics authority. A quick
	# hand transfer is only valid while the same player still holds the case.
	if not is_attached or not is_instance_valid(anchor_master) or not anchor_master is Arm:
		return
	var target := get_node_or_null(new_anchor_master_path) as Arm
	if not target or target.human != anchor_master.human or target.hand != get_node_or_null(new_anchor_path):
		return
	if Network.get_authority(self) != remote_id or target.human.id != remote_id:
		return
	_transferring = target
	await super(remote_id, new_anchor_path, new_anchor_master_path, quick)
	_transferring = null


func RPC_attach(remote_id: int, new_anchor_path: String, new_anchor_master_path: String, quick: bool = false):
	var arm := get_node_or_null(new_anchor_master_path) as Arm
	if not arm or arm.hand != get_node_or_null(new_anchor_path) or not is_instance_valid(arm.human):
		return
	if not Network.is_member_host(remote_id):
		if not quick or arm != _transferring or arm.human.id != remote_id:
			return
	super(remote_id, new_anchor_path, new_anchor_master_path, quick)


func RPC_take_damage(_sender: int, _damage: float, _point := Vector3.ZERO, _normal := Vector3.ZERO, _fire := false):
	pass


# The inherited scene connects these signals. None should initiate a wallet
# animation, create money, or queue an interaction on the other hand.
func _on_attached() -> void:
	pass


func _on_detached() -> void:
	pass


func _on_mount_item(_main: Arm, _off: Arm) -> void:
	pass


func _on_do_primary_action(_main: Arm, _off: Arm) -> void:
	pass


func _on_release_primary_action(_main: Arm, _off: Arm) -> void:
	pass


func _on_inspect_timer_timeout() -> void:
	progress = 0.0


func _on_log_timer_timeout() -> void:
	pass
