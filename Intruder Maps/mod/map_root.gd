extends Level
## The native LevelSpawner sets level_reference before the scene enters the tree.
## Build the objective under the existing sibling nodes while map becomes ready.
const SPAWN := preload("res://levels/mechanics/spawnpoint.tscn")
const RANDOM_SPAWN := preload("res://levels/mechanics/random_spawnpoint.tscn")
const CAMERA := preload("res://levels/mechanics/security_camera.tscn")
const RESCUE := preload("res://levels/mechanics/hostage_depot.tscn")
const CASH := preload("res://levels/mechanics/duffel_depot.tscn")
const BARRIER := preload("res://levels/mechanics/setup_barrier.tscn")
const CAPTURE := preload("res://levels/mechanics/capture_point.tscn")

func _vec(v: Array) -> Vector3:
	return Vector3(v[0], v[1], v[2])

func build_mission(layout: Dictionary) -> void:
	# The combined pack supplies the original teams' landing points. Keep
	# the separate arena pool on the walkable mission floor, including the
	# lower Mountainside lodge, so a free-for-all can start on either side.
	var pads: Dictionary = level_reference.get_meta("team_starts", {})
	var guard: Vector3 = pads.get("defend_center", _vec(layout.guard))
	var insertion: Vector3 = pads.get("attack_center", _vec(layout.exit))
	var drop: Vector3 = pads.get("extraction", insertion)
	var overview := _vec(layout.camera)
	var target := _vec(layout.look_at)
	var approach := _vec(layout.approach) if layout.has("approach") else guard
	_team($police_spawnpoints, pads.get("defend", layout.police), guard, pads.get("guard_view", _vec(layout.guard_view) if layout.has("guard_view") else drop))
	_team($bandit_spawnpoints, pads.get("attack", layout.bandits), insertion, pads.get("approach", approach))
	# Use surveyed floors. VIP still deploys the two teams on their own
	# protected pads through vip_spawns.gd, including the SMOG waves.
	for floor_point in layout.get("captures", []):
		var cp := CAPTURE.instantiate() as CapturePoint
		cp.name = "Phone_%02d" % vip_capture_points.size()
		cp.position = _vec(floor_point)
		cp.use_as_spawn = true
		$mission.add_child(cp)
		vip_capture_points.append(cp)
	for point in layout.police:
		_spawn($random_spawnpoints, RANDOM_SPAWN, _vec(point), _vec(layout.exit))
	for point in layout.bandits:
		_spawn($random_spawnpoints, RANDOM_SPAWN, _vec(point), approach)
	# The native attack/defense modes also query hostage and wallet markers.
	hostage_spawnpoint = _marker("hostage_spawnpoint", drop)
	hostage_spawnpoint.rotation.y = atan2(guard.x - drop.x, guard.z - drop.z)
	wallet_spawnpoint = _marker("wallet_spawnpoint", drop)
	duffel_spawnpoint = _marker("duffel_spawnpoint", guard)
	duffel_spawnpoint.rotation.z = PI
	# Original scenes supply the two 5 x 2 x 5 metre collision volumes,
	# appropriate layers, dynamic HUD labels and reset behavior.
	hostage_depot = RESCUE.instantiate()
	hostage_depot.position = guard
	$mission.add_child(hostage_depot)
	duffel_depot = CASH.instantiate()
	duffel_depot.position = drop
	$mission.add_child(duffel_depot)

	var base: Camera3D = $level_camera_base
	base.position = overview
	_face(base, target)
	_camera("Overview", overview, target)
	# Keep local cameras inside the team's usable space on indoor maps.
	var direction := Vector3(drop.x - guard.x, 0, drop.z - guard.z).normalized()
	_camera("Guard", guard - direction * 1.6 + Vector3.UP * 1.95, guard + direction * 1.6 + Vector3.UP)
	_camera("Extraction", drop + direction * 1.6 + Vector3.UP * 1.95, drop - direction * 1.6 + Vector3.UP)

func _team(group: Node3D, positions: Array, center: Vector3, target: Vector3) -> void:
	var half_x := 2.5
	var half_z := 2.5
	var lo := center.y
	var hi := center.y
	for pos in positions:
		var point: Vector3 = pos if pos is Vector3 else _vec(pos)
		_spawn(group, SPAWN, point, target)
		half_x = maxf(half_x, absf(point.x - center.x) + 0.55)
		half_z = maxf(half_z, absf(point.z - center.z) + 0.55)
		lo = minf(lo, point.y)
		hi = maxf(hi, point.y)
	var height := hi - lo + 3.3
	var mid := Vector3(center.x, lo - 0.2 + height / 2.0, center.z)
	for sign_dir in [-1.0, 1.0]:
		_barrier(mid + Vector3(0, 0, half_z * sign_dir), Vector3(2 * half_x + 0.06, height, 0.06))
		_barrier(mid + Vector3(half_x * sign_dir, 0, 0), Vector3(0.06, height, 2 * half_z + 0.06))

func _spawn(group: Node3D, scene: PackedScene, at: Vector3, target: Vector3) -> void:
	var point := scene.instantiate() as Spawnpoint
	point.name = "spawn_%02d" % group.get_child_count()
	point.position = at + Vector3.UP * 0.05
	# Standard Procedures uses +Z for the human pivot, -Z for cameras.
	point.rotation.y = atan2(target.x - at.x, target.z - at.z)
	group.add_child(point)

func _marker(label: String, at: Vector3) -> Marker3D:
	var point := Marker3D.new()
	point.name = label
	point.position = at + Vector3.UP * 0.3
	$mission.add_child(point)
	return point

func _face(node: Node3D, target: Vector3) -> void:
	var dir := (target - node.global_position).normalized()
	if not dir.is_zero_approx():
		node.look_at(target, Vector3.RIGHT if absf(dir.y) > 0.99 else Vector3.UP)

func _camera(label: String, at: Vector3, target: Vector3) -> void:
	var cam := CAMERA.instantiate() as SecurityCamera
	cam.name = label
	cam.position = at
	$security_cameras.add_child(cam)
	_face(cam, target)

func _barrier(center: Vector3, size: Vector3) -> void:
	# SetupBarrier caches all meshes and colliders in _ready, so populate
	# these before parenting it. The game's phase RPCs toggle both together.
	var wall := BARRIER.instantiate() as SetupBarrier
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
