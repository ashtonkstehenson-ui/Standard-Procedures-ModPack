extends Level

const SPAWN := preload("res://levels/mechanics/spawnpoint.tscn")
const RANDOM_SPAWN := preload("res://levels/mechanics/random_spawnpoint.tscn")
const CAMERA := preload("res://levels/mechanics/security_camera.tscn")
const RESCUE := preload("res://levels/mechanics/hostage_depot.tscn")
const CASH := preload("res://levels/mechanics/duffel_depot.tscn")
const BARRIER := preload("res://levels/mechanics/setup_barrier.tscn")

var _raider_barriers: Array[SetupBarrier] = []

# The freeway's downhill ziplines have no return path. In the modpack
# only the delivery zone moves to the street. Preserve the original
# street start for the standalone version of Cash Run.
func configure_cash_run() -> void:
	var street: Vector3 = map.get_meta("bank_exit")
	if has_meta("keep_freeway_start"):
		duffel_depot.position = street
		return
	var shift := street - duffel_depot.position
	var approach := Vector3(-61.0, -6.2, -21.0)
	for point: Spawnpoint in bandit_spawnpoints.get_children():
		point.position += shift
		point.rotation.y = atan2(approach.x - point.position.x, approach.z - point.position.z)
	for wall in _raider_barriers:
		wall.position += shift
	duffel_depot.position = street

# The map calls these while its parent is entering the scene. Add nodes to
# the ready sibling containers rather than changing the root's child list.
# Positions specify floor level, facing is an absolute point. Human pivots
# use +Z forward, spectator cameras use -Z.
func _make_spawn(group: Node3D, scene: PackedScene, at: Vector3, facing: Vector3) -> void:
	var point := scene.instantiate() as Spawnpoint
	point.name = "spawn_%02d" % group.get_child_count()
	point.position = at + Vector3.UP * 0.25
	point.rotation.y = atan2(facing.x - at.x, facing.z - at.z)
	group.add_child(point)

func spawn_at(police: bool, at: Vector3, facing: Vector3) -> void:
	var group: Node3D = $police_spawnpoints if police else $bandit_spawnpoints
	_make_spawn(group, SPAWN, at, facing)

func team_spawn(police: bool, center: Vector3, facing: Vector3) -> void:
	# Leave the middle open for an objective or the path out.
	for x in [-1.1, 0.0, 1.1]:
		for z in [-1.1, 0.0, 1.1]:
			if x == 0.0 and z == 0.0:
				continue
			var offset := Vector3(x, 0, z)
			# The back corner in security is only 10 cm from the wall.
			# Stagger that guard toward the clear strip behind the row.
			if police and x < 0 and z < 0:
				offset = Vector3(-0.70, 0, -1.95)
			spawn_at(police, center + offset, facing)

func random_spawn(at: Vector3, facing: Vector3) -> void:
	_make_spawn($random_spawnpoints, RANDOM_SPAWN, at, facing)

func security_camera(label: String, at: Vector3, target: Vector3) -> void:
	var cam := CAMERA.instantiate() as SecurityCamera
	cam.name = label
	cam.position = at
	$security_cameras.add_child(cam, true)
	cam.look_at(target)

func _marker(label: String, at: Vector3) -> Marker3D:
	var point := Marker3D.new()
	point.name = label
	point.position = at + Vector3.UP * 0.3
	$mission.add_child(point)
	return point

func objectives(hostage: Vector3, duffel: Vector3, police_depot: Vector3, bandit_depot: Vector3) -> void:
	hostage_spawnpoint = _marker("hostage_spawnpoint", hostage)
	hostage_spawnpoint.rotation.y = atan2(police_depot.x - hostage.x, police_depot.z - hostage.z)
	duffel_spawnpoint = _marker("duffel_spawnpoint", duffel)
	duffel_spawnpoint.rotation.z = PI
	wallet_spawnpoint = _marker("wallet_spawnpoint", hostage)
	# Native scenes supply the collision layers, 5 x 2 x 5 metre volumes,
	# objective labels and reset behavior that Hostage mode expects.
	hostage_depot = RESCUE.instantiate()
	hostage_depot.position = police_depot
	$mission.add_child(hostage_depot)
	duffel_depot = CASH.instantiate()
	duffel_depot.position = bandit_depot
	$mission.add_child(duffel_depot)

func setup_barrier(center: Vector3, size: Vector3, raider: bool) -> void:
	var wall := BARRIER.instantiate() as SetupBarrier
	if raider:
		_raider_barriers.append(wall)
	wall.name = "barrier_%02d" % $mission.get_child_count()
	wall.position = center
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	wall.add_child(collider)
	var panel := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.4, 0.75, 1.0, 0.22)
	mesh.material = mat
	panel.mesh = mesh
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.add_child(panel)
	$mission.add_child(wall)
