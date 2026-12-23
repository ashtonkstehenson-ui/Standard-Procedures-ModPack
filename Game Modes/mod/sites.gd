extends RefCounted

# Floor centres in world space, in A / B order. Keep the two pads off the
# team spawn points.
static func for_map(level_name: String) -> Array[Vector3]:
	match level_name:
		"Street": # West courtyard / roadway between parked vehicles
			return [Vector3(-18, 0, 13.6), Vector3(4.4, -0.25, 27.5)]
		"Firm": # Lobby by the couch / rear hall
			return [Vector3(-18.8, 5, 2.4), Vector3(-9.3, 5, 10.8)]
		"Mountainside": # Lodge west passage / east passage
			return [Vector3(1.7, 6.1873, 30.3), Vector3(19.7, 6.1873, 27.25)]
		"Riverside": # Skybridge / laboratory wing beyond the steps
			return [Vector3(-31.8, 4.1096, -13.6), Vector3(-51.6, 3.5, -8.4)]
		"Cliffside": # Office junction / entrance hall
			return [Vector3(-15, 10, 1.3), Vector3(3.1, 10, 3)]
		"Headquarters": # Side room off the central hall / opposite wing
			return [Vector3(0, 500, 14.1), Vector3(12.8, 500, 16)]
		"Tutorial": # Upper gallery / lower training yard by the ladder
			return [Vector3(-16.5, 4, 12.2), Vector3(-13.8, 0, 19.3)]
		"CleanLevel3": # West yard / center crossing
			return [Vector3(-9, 0, 7.1), Vector3(3, 0, -2.5)]
		"Sperm Bank": # Inside the garage shutter / far end of the lower concourse
			return [Vector3(-8.6, -3.3, -17.6), Vector3(-25.8, -3.3, 16.4)]
		"Phil's Tower":
			return [Vector3(-5.2, 27.0042, -10.7), Vector3(-9.0, 19.0, -5.4)]
		"Phil's Saloon":
			return [Vector3(25.9, 0.5, -19.2), Vector3(28.6, 3.5, -12.7)]
		"Phil's House":
			return [Vector3(6.9, 60.3152, -44.1), Vector3(-10.2, 57.0642, -43.5)]
		"Professional":
			return [Vector3(210.9, 53.4475, -46.4), Vector3(219.0, 53.4475, -2.2)]
		"Train Heist":
			return [Vector3(-51.1, 0.5, 9.0), Vector3(-20.05, 0.5, 9.0)]
		"Phil's Gas":
			return [Vector3(-5.0, 39.3675, 1.8), Vector3(-11.0, 39.3675, 15.0)]
	return []

# The Tutorial gallery has a high window over the only ladder to the yard.
# Lower the sill on this level instance so the open half becomes a doorway.
# Match its four corners and remaining half-pane in both the visible shell and the static collision.
static func prepare(level: Level) -> void:
	if level.level_reference.name != "Tutorial" or level.level_reference.get_meta("map_pack_id", "") != "tutorial":
		return
	var collision := level.map.get_node("MapCollision").get_child(0) as CollisionShape3D
	var shell := collision.shape as ConcavePolygonShape3D
	var faces := shell.get_faces()
	if _lower_sill(faces):
		shell.set_faces(faces)
	for part: MeshInstance3D in level.map.get_node("Architecture").get_children():
		var mesh := part.mesh as ArrayMesh
		var material := mesh.surface_get_material(0)
		if material.resource_name not in ["VRWall1", "VRFloor", "Glass01"]:
			continue
		var arrays := mesh.surface_get_arrays(0)
		if _lower_sill(arrays[Mesh.ARRAY_VERTEX]):
			var replacement := ArrayMesh.new()
			replacement.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			replacement.surface_set_material(0, material)
			part.mesh = replacement

static func _lower_sill(vertices: PackedVector3Array) -> bool:
	var changed := false
	for i in vertices.size():
		var v := vertices[i]
		if absf(v.y - 5.086) < 0.003 and v.x >= -15.52 and v.x <= -12.01 and v.z >= 14.5 and v.z <= 15.0:
			vertices[i].y = 4.005 # Keep the sill faces non-degenerate.
			changed = true
	return changed
