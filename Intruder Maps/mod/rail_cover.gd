extends RefCounted
## Fixed freight and additional random markers. The team and capture
## groups remain separate. Install once while the level is building.
const PAD := preload("res://levels/mechanics/random_spawnpoint.tscn")

const FRAME := Color("30383c")
const CASE := Color("596152")
const WEBBING := Color("b58e4e")

static func fit(world: Node3D) -> void:
	if world.get_node_or_null("Freight"): return
	var rack := Node3D.new()
	rack.name = "Freight"
	world.add_child(rack)
	add_pads(world.get_parent().get_node("random_spawnpoints"))
	# Existing pallets in the central car. Leave the aisle on both sides.
	for a in [[-32.17,-26.82],[-26.18,-21.41]]:
		_box(rack,Vector3((a[0]+a[1])*0.5,1.87,9),Vector3(a[1]-a[0],1.18,1.76))
	_box(rack,Vector3(-3.40,1.68,9.0),Vector3(3.18,1.32,1.72))
	_box(rack,Vector3(-10.36,1.68,9.0),Vector3(2.6,1.32,1.68))
	# Side baffles sit in the open crossover, clear of both walking lanes.
	_box(rack,Vector3(-7.18,1.42,7.07),Vector3(0.2,1.84,0.92))
	_box(rack,Vector3(-7.95,1.42,10.93),Vector3(0.2,1.84,0.92))
	for z in [7.49,10.51]:
		_box(rack,Vector3(-46.0,1.87,z),Vector3(5.85,1.18,1.55))

static func add_pads(group: Node3D) -> void:
	for z in [6.98,11.02]:
		for x in [-31.77,-27.7,-23.62,-10.5]:
			_add(group,Vector3(x,0.6,z),0.0 if z < 9.0 else PI)
	_add(group,Vector3(-63.85,0.6,10.25),PI*0.5)
	_add(group,Vector3(-63.85,0.6,7.75),PI*0.5)
	_add(group,Vector3(-51.45,0.6,7.55),0.0)
	_add(group,Vector3(-51.45,0.6,10.45),PI)

static func _add(group: Node3D, at: Vector3, yaw: float) -> void:
	var pad := PAD.instantiate() as Spawnpoint
	pad.name = "rail_%02d" % group.get_child_count()
	group.add_child(pad)
	pad.position = at
	pad.rotation.y = yaw

static func _box(rack: Node3D, at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "Load_%02d" % rack.get_child_count()
	body.position = at
	rack.add_child(body)
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)

	# Batch the trim, straps and handles into one draw per solid load.
	# All details are inside the same collision envelope.
	var parts := []
	if size.x < 0.3:
		parts.append([Vector3.ZERO, size - Vector3(0.04,0,0.04), Color("435159")])
		for side in [-1.0,1.0]:
			parts.append([Vector3(0,0,side*(size.z-0.06)/2),Vector3(size.x, size.y,0.06),FRAME])
		for h in [0.20,0.32]:
			parts.append([Vector3(0,h,0), Vector3(size.x,0.063,size.z-0.12),WEBBING])
	else:
		var cases := maxi(1,roundi(size.x/1.34))
		var pitch := size.x/cases
		parts.append([Vector3.ZERO,size-Vector3(0,0.02,0.048),FRAME])
		for index in cases:
			var center := -size.x*0.5+(index+0.5)*pitch
			var tint := CASE if index%2 == 0 else Color("586263")
			parts.append([Vector3(center,0,0),Vector3(pitch-0.035,size.y-0.07,size.z-0.033),tint])
			parts.append([Vector3(center,size.y*0.5-0.10,0),Vector3(pitch-0.027,0.045,size.z-0.02),FRAME])
			for side in [-1.0,1.0]:
				parts.append([Vector3(center+side*pitch*0.34,0,0),Vector3(0.047,size.y,size.z),WEBBING])
				parts.append([Vector3(center,0.18,side*(size.z-0.025)*0.5),Vector3(0.26,0.092,0.025),FRAME])
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.82
	material.metallic = 0.12
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	cube.material = material
	var pieces := MultiMesh.new()
	pieces.transform_format = MultiMesh.TRANSFORM_3D
	pieces.use_colors = true
	pieces.mesh = cube
	pieces.instance_count = parts.size()
	for index in parts.size():
		pieces.set_instance_transform(index, Transform3D(Basis.from_scale(parts[index][1]),parts[index][0]))
		pieces.set_instance_color(index,parts[index][2])
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = pieces
	body.add_child(visual)
