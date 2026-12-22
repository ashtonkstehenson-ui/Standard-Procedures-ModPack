extends Node3D
## Runtime for the local map export. Only ordinary arrays, pictures and PCM are
## read here. No source-game code or assemblies are executed.
var folder := (get_script() as Script).resource_path.get_base_dir()
var content := folder.get_base_dir().path_join("Local")
var moving := {}
var materials := {}
var textures := {}
var data: Dictionary

func _ready() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string(content.path_join("scene.json")))
	_environment()
	_geometry()
	_mission()
	var props = load(folder.path_join("props.gd")).new()
	props.name = "Fittings"
	add_child(props)
	if not data.doors.is_empty() and FileAccess.file_exists(folder.path_join("doors.gd")):
		var doors = load(folder.path_join("doors.gd")).new()
		doors.name = "Access"
		add_child(doors)
		doors.setup(data.doors, props)
	for module in ["cables", "systems", "pickups"]:
		var path := folder.path_join(module + ".gd")
		if FileAccess.file_exists(path):
			var node = load(path).new()
			node.name = module.capitalize()
			add_child(node)
			node.setup()
	print("[Bank Raid] Map loaded / ",data.triangles," collision triangles / ",moving.size()," dynamic parts")

func moving_mesh(id: int) -> Node3D:
	return moving.get(id)

func vec(p: Array) -> Vector3:
	return Vector3(p[0],p[1],p[2])

func _texture(file: String) -> Texture2D:
	if not textures.has(file):
		var im := Image.load_from_file(content.path_join(file))
		if im == null or im.is_empty():
			push_error("Cannot read " + file)
			return null
		im.generate_mipmaps()
		textures[file] = ImageTexture.create_from_image(im)
	return textures[file]

func _material(key: int) -> StandardMaterial3D:
	if materials.has(key): return materials[key]
	var m := StandardMaterial3D.new()
	var d: Dictionary = data.materials[str(key)]
	m.resource_name = d.name
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.83
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.albedo_color = Color(d.color[0], d.color[1], d.color[2], d.color[3])
	if int(d.texture) != 0:
		m.albedo_texture = _texture("t%d.png" % int(d.texture))
		m.uv1_scale = Vector3(d.scale[0],d.scale[1],1)
		m.uv1_offset = Vector3(d.offset[0],1.0-d.scale[1]-d.offset[1],0)
	if d.alpha == "TransparentCutout" or key in [102,103,125,132]:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
	elif d.alpha == "Transparent" or key == 12:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if key == 12:
		m.albedo_color = Color(0.09,0.28,0.34,0.90)
		m.roughness = 0.22
	if key in [36,66,67,78] or vec(d.glow).length_squared() > 0.005:
		m.emission_enabled = true
		m.emission = Color(d.glow[0],d.glow[1],d.glow[2]).clamp()
		if m.emission.get_luminance() < 0.02: m.emission = m.albedo_color
		m.emission_energy_multiplier = 1.1
	materials[key] = m
	return m

func _geometry() -> void:
	var f := FileAccess.open(content.path_join("scene.bin"),FileAccess.READ)
	var static_art := Node3D.new()
	static_art.name = "Architecture"
	add_child(static_art)
	for group in data.surfaces:
		var id := int(group[0])
		var count := int(group[2])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(12*count).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(12*count).to_vector3_array()
		a[Mesh.ARRAY_TEX_UV] = f.get_buffer(8*count).to_vector2_array()
		a[Mesh.ARRAY_INDEX] = f.get_buffer(4*int(group[3])).to_int32_array()
		var model := ArrayMesh.new()
		model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		model.surface_set_material(0,_material(int(group[1])))
		var part := MeshInstance3D.new()
		part.mesh = model
		part.name = "Surface_%d" % int(group[1])
		if id == 0:
			static_art.add_child(part)
		else:
			if not moving.has(id):
				var node := Node3D.new()
				node.name = "Section_%d" % id
				add_child(node)
				moving[id] = node
			moving[id].add_child(part)
	var body := StaticBody3D.new()
	body.name = "BankCollision"
	var collision := CollisionShape3D.new()
	var shell := ConcavePolygonShape3D.new()
	shell.backface_collision = true
	shell.set_faces(f.get_buffer(int(data.triangles)*36).to_vector3_array())
	collision.shape = shell
	body.add_child(collision)
	# The glass steps have narrow open risers. Bridge the tops for the
	# character's feet without closing the space below either staircase.
	for z in [3.082,14.46]:
		var path := PackedVector3Array()
		for span in [[-36.38,-6.30,-30.40,-3.30],[-30.40,-3.30,-30.16,-3.30]]:
			var a := Vector3(span[0],span[1],z)
			var b := Vector3(span[2],span[3],z)
			var depth := Vector3.BACK * 3.458
			path.append_array(PackedVector3Array([a,b,b+depth,b+depth,a+depth,a]))
		var slope := ConcavePolygonShape3D.new()
		slope.backface_collision = true
		slope.set_faces(path)
		var ramp := CollisionShape3D.new()
		ramp.shape = slope
		body.add_child(ramp)
	add_child(body)
	if f.get_position() != f.get_length(): push_error("Bank scene geometry length mismatch")
	f.close()

func _environment() -> void:
	var world := WorldEnvironment.new()
	world.name = "Weather"
	var env := Environment.new()
	var sky_mat := PanoramaSkyMaterial.new()
	sky_mat.panorama = _texture("sky-v2.png")
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c3d2e5")
	env.ambient_light_energy = 0.51
	env.ambient_light_sky_contribution = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.13
	env.tonemap_white = 3.2
	env.fog_enabled = true
	env.fog_density = 0.00185
	env.fog_light_color = Color(0.50,0.55,0.60)
	env.fog_sky_affect = 0.04
	world.environment = env
	add_child(world)
	for d in data.lights:
		var light: Light3D
		if int(d.kind) == 1:
			var sun := DirectionalLight3D.new()
			sun.directional_shadow_max_distance = 145.0
			sun.shadow_enabled = true
			light = sun
		elif int(d.kind) == 2:
			var bulb := OmniLight3D.new()
			bulb.omni_range = minf(d.radius,9)
			bulb.omni_attenuation = 0.82
			light = bulb
		else:
			var beam := SpotLight3D.new()
			beam.spot_angle = d.spot * 0.5
			beam.spot_range = d.radius
			beam.spot_attenuation = 0.7
			light = beam
		light.position = vec(d.point)
		light.light_color = Color(d.color[0],d.color[1],d.color[2])
		light.light_energy = d.power * (0.96 if int(d.kind) == 1 else 2.4)
		add_child(light)
		var direction := vec(d.direction)
		if int(d.kind) != 2:
			light.look_at(light.position + direction,Vector3.RIGHT if absf(direction.y)>0.99 else Vector3.UP)
	for cue in data.clips:
		var clip := AudioStreamWAV.load_from_file(content.path_join("a%d.wav" % int(cue[0])))
		if not clip: continue
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = roundi(clip.get_length()*clip.mix_rate)
		var player := AudioStreamPlayer3D.new()
		player.stream = clip
		player.position = vec(cue[1])
		player.volume_db = linear_to_db(float(cue[2])*0.64)
		player.unit_size = 2.5 if int(cue[0]) != 520 else 75.0
		player.max_distance = 28 if int(cue[0]) != 520 else 140
		add_child(player)
		player.play()

func _mission() -> void:
	var level = get_parent()
	var raid := Vector3(-104.47,11.255,-30.03)
	var guard := Vector3(-11.30,-3.30,-4.50)
	var exit := Vector3(-72.62,-6.119,-48.46)
	var cases := [Vector3(-13.36,-2.367,-4.56),Vector3(-10.47,0,28.8)]
	set_meta("bank_cases",cases)
	set_meta("bank_exit",exit)
	level.team_spawn(false,raid,Vector3(-83.16,8.13,-30.24))
	level.team_spawn(true,guard,Vector3(-9,-3.30,-1))
	level.objectives(raid,guard,guard,raid)
	for pt in [raid,guard,exit,Vector3(-73,-6.07,6),Vector3(-24.5,3.3,-6.5),Vector3(-44,-6.115,-14),Vector3(-24,3.3,10),Vector3(-12,0,28),Vector3(-15.5,-3.3,-16.5),Vector3(-15,-3.3,-21)]:
		level.random_spawn(pt,Vector3(-14,0,7))
	for camera in [
		["Observer",Vector3(-42.072,-5.177,13.113),Vector3(-32.91,-3.495,9.474)],
		["Overpass",Vector3(-111,16,-36),raid],["Approach",Vector3(-60,7,-40),exit],
		["Roof",Vector3(-32,10,-18),Vector3(-15,3,0)],["Vault",Vector3(-13,4,27),cases[1]],
		["Security",Vector3(-14,-0.7,-3),guard],["Garage",Vector3(-17,1,-20),Vector3(-15,-3,-15)],
		["Forecourt",Vector3(-47,4,14),Vector3(-20,0,10)]]:
		level.security_camera(camera[0],camera[1],camera[2])
	var base: Camera3D = level.get_node("level_camera_base")
	base.position = Vector3(-63,14,-21)
	base.look_at(Vector3(-17,0,8))
	for center in [raid,guard]:
		for s in [-1,1]:
			level.setup_barrier(center+Vector3(0,1.55,2.5*s),Vector3(5.05,3.10,0.06),center == raid)
			level.setup_barrier(center+Vector3(2.5*s,1.55,0),Vector3(0.06,3.10,5.05),center == raid)
