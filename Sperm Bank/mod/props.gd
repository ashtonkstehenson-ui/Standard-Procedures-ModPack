extends Node3D
## Native Standard Procedures 1.0.6 map props. Add this node under a stable
## name before calling the methods below. Coordinates are local, in metres.
## Yaw is in degrees. Zero faces +Z. Keep parent transforms at unit scale.

const SINGLE = preload("res://objects/props/firm/interactable/firm_door_1.tscn")
const DOUBLE = preload("res://objects/props/firm/interactable/firm_door_double_1.tscn")
const WINDOW = preload("res://objects/other/glass/glass.tscn")
const TINT = preload("res://map_prod/textures/special/glass.tres")
const SWITCH = preload("res://objects/interactable/switch.tscn")
const RESPAWNER = preload("res://levels/mechanics/object_respawner.tscn")
const FURNITURE = {
	"desk": preload("res://objects/props/firm/firm_desk_1.tscn"),
	"chair": preload("res://objects/props/firm/firm_office_chair_1.tscn"),
	"table": preload("res://objects/props/factory/factory_table_1.tscn"),
	"crate": preload("res://objects/props/sprawl/sprawl_crate_1.tscn"),
	"stack": preload("res://objects/props/sprawl/sprawl_crate_stack.tscn"),
	"barrel": preload("res://objects/props/storage/tin_barrel_1.tscn"),
	"lamp": preload("res://objects/props/firm/interactable/firm_lamp_destructible.tscn"),
}

var _serial := 0


func _attach(node: Node3D, kind: String, origin: Vector3, yaw: float) -> Node3D:
	# Network.send addresses props by node path. The level spawner stamps
	# authority before the map builds, so do the same for each new subtree.
	_serial += 1
	node.name = "%s_%03d" % [kind, _serial]
	node.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), origin)
	Network.set_authority(node, 1)
	add_child(node)
	return node


## The opening includes the frame. Single 1.0 x 2.1875, double 1.75 x 2.1875.
## Position is the threshold midpoint. A yaw of zero spans the X axis.
func door(floor_center: Vector3, yaw_deg := 0.0, is_double := false) -> Node3D:
	if is_double:
		return _attach(DOUBLE.instantiate(), "pair", floor_center, yaw_deg + 90.0)
	var origin := floor_center - Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(yaw_deg)) * 0.5
	return _attach(SINGLE.instantiate(), "door", origin, yaw_deg)


## A pane with native bullet, melee, shatter and round reset behavior.
func glass(center: Vector3, width: float, height: float, yaw_deg := 0.0, health := 2) -> Glass:
	if width <= 0.0 or height <= 0.0 or health < 1:
		push_error("Glass dimensions and hit count must be positive.")
		return null
	var pane: Glass = WINDOW.instantiate()
	pane.base_health = health
	var box := BoxMesh.new()
	box.size = Vector3(width, height, 0.035)
	# Glass reads vertices from an ArrayMesh in _ready to set particle bounds.
	# Keep the root aligned with those world-space bounds for rotated windows.
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box.get_mesh_arrays())
	surface.surface_set_material(0, TINT)
	var visual := MeshInstance3D.new()
	visual.name = "Pane"
	visual.mesh = surface
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.rotation.y = deg_to_rad(yaw_deg)
	pane.add_child(visual)
	var collision := CollisionShape3D.new()
	collision.name = "PaneCollision"
	var shape := BoxShape3D.new()
	shape.size = box.size
	collision.shape = shape
	collision.rotation = visual.rotation
	pane.add_child(collision)
	_attach(pane, "window", center, 0.0)
	return pane


## Place on the finished wall surface. Pass lamps returned by place("lamp", ...).
func light_switch(wall_face: Vector3, yaw_deg: float, lamps: Array) -> Switch:
	var control: Switch = SWITCH.instantiate()
	control.toggled_on_by_default = true
	for lamp in lamps:
		if lamp is DestructableProp:
			control.attached_destructable_props.append(lamp)
	_attach(control, "switch", wall_face, yaw_deg - 90.0)
	return control


## Width, height, depth at zero yaw
## desk 1.50 x .78 x .75, station includes loose monitor and keyboard
## chair .56 x 1.0 x .59, table 1.80 x .815 x .80
## crate 1.38 x .71 x .82, stack 1.64 x 1.41 x 1.67
## barrel .39 x .68 x .39 (static), canister .53 x .48 x .53 (explosive)
## lamp 1.17 x .14 x .26 uses the CEILING center instead of the floor
func place(kind: String, floor_center: Vector3, yaw_deg := 0.0) -> Node3D:
	var orient := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	match kind:
		"canister":
			# The stock canister is modelled with local +Z as its top.
			return _loose("propane_tank", floor_center + Vector3.UP * 0.16,
					orient * Basis(Vector3.RIGHT, -PI / 2.0))
		"station":
			var desk := place("desk", floor_center, yaw_deg)
			_loose("pc_monitor_1", floor_center + orient * Vector3(0, 0.793, -0.08), orient)
			_loose("pc_keyboard_1", floor_center + orient * Vector3(0, 0.793, 0.26), orient)
			return desk
		"desk":
			yaw_deg -= 90.0
		"crate":
			yaw_deg += 90.0
		"stack":
			floor_center += orient * Vector3(0.4, 0.0, 0.386)
		"barrel":
			floor_center.y += 0.204
	if not FURNITURE.has(kind):
		push_error("Unknown map prop '%s'." % kind)
		return null
	var prop: Node3D = FURNITURE[kind].instantiate()
	if prop is DestructableProp:
		prop.health = prop.base_health
	return _attach(prop, kind, floor_center, yaw_deg)


func _loose(id: String, origin: Vector3, orientation: Basis) -> ObjectRespawner:
	# The host's World.reset_objects() instantiates and replicates these at
	# round start. Define the spawn without creating a temporary live item.
	var spawner: ObjectRespawner = RESPAWNER.instantiate()
	_attach(spawner, id, origin, 0.0)
	spawner.saved_object_ids.append(id)
	spawner.saved_object_transforms.append(global_transform * Transform3D(orientation, origin))
	return spawner
