extends "pickups_gear.gd"
## Shared deployment for the cutout and sensor. Clients send a horizontal
## heading. The host derives the placement from the current holder's body.

var _preview: MeshInstance3D
var _pending := Vector3.ZERO
var _pending_by := -1
var _clearance := BoxShape3D.new()


func _make_device() -> MeshInstance3D:
	var box := _part(Vector3.ZERO, Vector3(0.06, 0.26, 0.23), "af8351")
	for side in [-1, 1]:
		_part(Vector3(0, 0, side * 0.067), Vector3(0.068, 0.264, 0.022), "54432e")
		_part(Vector3(side * 0.031, 0, 0), Vector3(0.004, 0.075, 0.084), "ddc496")
	return box


func _dimensions() -> Vector3:
	return Vector3(0.68, 1.76, 0.13)


func _ready() -> void:
	super()
	_clearance.size = _dimensions()
	_preview = _part(Vector3.ZERO, Vector3(_dimensions().x, 0.008, 0.15), "45eeaa")
	_preview.top_level = true
	_preview.hide()


func _heading() -> Vector3:
	var dir: Vector3 = -anchor_master.human.player.camera.global_basis.z
	dir.y = 0
	return dir.normalized()


func _on_do_primary_action(main: Arm, _off: Arm) -> void:
	if anchor_master == main and Network.is_authority(self) and not _used:
		Network.send(1, self, "RPC_request_place", [_heading()])


func _held_by(sender: int) -> bool:
	if _used or not is_attached or not anchor_master is Arm or anchor_master.attached_item != self:
		return false
	var h: Human = anchor_master.human
	return is_instance_valid(h) and is_instance_valid(h.player) and h.alive and not h.is_arrested and not h.is_stunned and h.id == sender and Network.get_authority(self) == sender


func RPC_request_place(sender: int, heading: Vector3) -> void:
	if not Network.is_host or not _held_by(sender) or not heading.is_finite() or absf(heading.y) > 0.001:
		return
	if not is_equal_approx(heading.length(), 1.0):
		return
	_pending = heading
	_pending_by = sender


func _spot(heading: Vector3) -> Vector3:
	var h: Human = anchor_master.human
	var start := h.hips.global_position + Vector3.UP * 0.18
	var ahead := start + heading * 1.1
	var space := get_world_3d().direct_space_state
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(start, ahead, 17)).is_empty():
		return Vector3.INF
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(ahead, ahead + Vector3.DOWN * 1.95, 1))
	if floor_hit.is_empty() or floor_hit.normal.y < 0.93 or not floor_hit.collider is StaticBody3D:
		return Vector3.INF
	var spot: Vector3 = floor_hit.position + Vector3.UP * 0.01
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _clearance
	query.transform = Transform3D(Basis.looking_at(heading, Vector3.UP, true), spot + Vector3.UP * (_clearance.size.y / 2 + 0.035))
	query.collision_mask = 17
	if not space.intersect_shape(query, 1).is_empty():
		return Vector3.INF
	return spot


func _physics_process(delta: float) -> void:
	super(delta)
	if _used:
		return
	_preview.hide()
	if _pending_by != -1:
		var sender := _pending_by
		_pending_by = -1
		if _held_by(sender):
			var spot := _spot(_pending)
			if spot.is_finite():
				Network.send(0, self, "RPC_detach", [0.0, Vector3.ZERO, true])
				Network.send(0, self, "RPC_plant", [spot, _pending])
				return
	if _held_by(Network.steam_id):
		var dir := _heading()
		if dir.is_zero_approx():
			return
		var spot := _spot(dir)
		if spot.is_finite():
			_preview.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP, true), spot)
			_preview.show()


func RPC_plant(sender: int, spot: Vector3, heading: Vector3) -> void:
	if not Network.is_member_host(sender) or _used:
		return
	_used = true
	_preview.hide()
	can_pick_up = false
	interaction_point.enabled = false
	can_take_bullet_damage = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	freeze = true
	update_transform = false
	networker.disabled = true
	global_transform = Transform3D(Basis.looking_at(heading, Vector3.UP, true), spot)
	$CollisionShape3D.disabled = true
	collision_layer = 16
	collision_mask = 0
	_model.hide()
	_model = Node3D.new()
	add_child(_model)
	_build()


func _panel(at: Vector3, size: Vector3, tint: String) -> MeshInstance3D:
	var box := BoxShape3D.new()
	box.size = size
	var body := CollisionShape3D.new()
	body.shape = box
	body.position = at
	add_child(body)
	return _part(at, size, tint)


func _build() -> void:
	# Two-sided print with exposed corrugated edges, belt and shoulder stock.
	for side in [-1, 1]:
		_panel(Vector3(0.124 * side, 0.423, 0), Vector3(0.15, 0.83, 0.026), "30353b")
		_panel(Vector3(0.14 * side, 0.06, 0), Vector3(0.184, 0.12, 0.03), "1e2228")
		_panel(Vector3(0.242 * side, 1.21, 0), Vector3(0.115, 0.385, 0.03), "505c56")
		_part(Vector3(0.122 * side, 0.487, 0), Vector3(0.133, 0.14, 0.03), "48534e")
		_part(Vector3(0.157 * side, 1.205, 0), Vector3(0.041, 0.425, 0.038), "38403a")
		_part(Vector3(0.13 * side, 0.019, 0), Vector3(0.12, 0.038, 0.24), "b18d60")
	_panel(Vector3(0, 1.119, 0), Vector3(0.414, 0.686, 0.033), "424d46")
	_panel(Vector3(0, 1.571, 0), Vector3(0.225, 0.29, 0.03), "292e32")
	_panel(Vector3(0, 1.69, 0), Vector3(0.264, 0.131, 0.034), "36423d")
	_part(Vector3(0, 1.678, 0), Vector3(0.289, 0.045, 0.035), "292e2d")
	_part(Vector3(0, 1.591, 0), Vector3(0.179, 0.04, 0.033), "b68f71")
	_part(Vector3(0, 0.919, 0), Vector3(0.425, 0.072, 0.038), "212523")
	for z in [-0.021, 0.021]:
		_part(Vector3(0, 1.093, z), Vector3(0.373, 0.157, 0.014), "26332f")
		_part(Vector3(-0.016, 1.245, z), Vector3(0.597, 0.086, 0.022), "222628").rotation.z = 0.22
		_part(Vector3(-0.094, 1.131, z), Vector3(0.061, 0.143, 0.025), "1b211e").rotation.z = 0.22
		_part(Vector3(0.155, 1.276, z), Vector3(0.118, 0.113, 0.026), "5a5446")
