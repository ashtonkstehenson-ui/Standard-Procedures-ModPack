extends Node3D
## Per-level scene data belongs to this instance. A round reset keeps the
## static world, while leaving the lobby level releases its textures and mesh.
var content := ""
var map_id := ""
var data: Dictionary
var materials := {}
var textures := {}
var moving := {}

var vent_runs: Array = []

func _ready() -> void:
	var level = get_parent()
	var ref: LevelReference = level.level_reference
	map_id = ref.get_meta("map_pack_id")
	content = ref.get_meta("map_pack_path")
	var scene = JSON.parse_string(FileAccess.get_file_as_string(content.path_join("scene.json")))
	var mission = JSON.parse_string(FileAccess.get_file_as_string(content.path_join("mission.json")))
	if not scene is Dictionary or not mission is Dictionary or not _valid_mission(mission):
		_fail("Invalid scene or mission descriptor")
		return
	data = scene
	_environment()
	if not _geometry():
		return
	level.build_mission(mission)
	if map_id == "trainheist":
		load(get_script().resource_path.get_base_dir().path_join("rail_cover.gd")).fit(self)
	if FileAccess.file_exists(content.path_join("actions.json")):
		var unit = load(get_script().resource_path.get_base_dir().path_join("workshop.gd")).new()
		unit.name = "Mechanisms"
		add_child(unit)
		unit.setup()
	_traversal()
	for route in data.get("vent_ducts", []):
		for j in range(1,route.size()):
			var start := vec(route[j-1])
			var segment := vec(route[j]) - start
			vent_runs.append([start,segment,Vector2(segment.x,segment.z).length_squared()])
	process_physics_priority = 90
	set_physics_process(not vent_runs.is_empty())
	var guide = load((get_script() as Script).resource_path.get_base_dir().path_join("guide.gd")).new()
	guide.name = "Routes"
	add_child(guide)
	print("[Map Pack] Ready ", map_id, " / ", data.surfaces.size(), " surfaces / ", data.triangles, " collision triangles / ", textures.size(), " textures")

# Help the crouching character plant their feet on shallow ramps. The actual
# ragdoll, contact response and steering stay active. No automatic path travel.
func _physics_process(delta: float) -> void:
	var p := Globals.get_player_by_id(Network.steam_id)
	if not is_instance_valid(p) or not p.avatar is Human: return
	var h := p.avatar as Human
	if not h.authority or not h.alive or h.player != p or not h.is_grounded: return
	if not h.input_is_crouching or h.current_state != 1 or h.is_ragdoll or h.forced_ragdoll or h.frozen or h.is_stunned or h.is_bound or h.is_arrested or h.is_restrained: return
	if p.is_typing or p.pause_menu.visible or p.admin_menu_active or p.buy_menu_active: return
	var ladder := get_node_or_null("Ladders")
	if ladder and is_instance_valid(ladder.climber): return
	var dir := h.rotated_input_dir
	if dir.length_squared() < 0.3: return
	var closest := 0.55 * 0.55
	var incline := 0.0
	for pair in vent_runs:
		var d: Vector3 = pair[1]
		var offset: Vector3 = h.hips.global_position - pair[0]
		var t := clampf((offset.x*d.x + offset.z*d.z) / float(pair[2]), 0.0, 1.0)
		var error := offset - d*t
		if error.y < 0.32 or error.y > 1.04: continue
		var dist := error.x*error.x + error.z*error.z
		if dist >= closest: continue
		closest = dist
		incline = d.y*(dir.x*d.x + dir.z*d.z)/float(pair[2])
	if closest >= 0.55 * 0.55: return
	dir.y = incline
	dir = dir.normalized()
	var uphill := clampf(incline,0.0,0.65)
	var extra := clampf((1.16 - h.hips.linear_velocity.dot(dir))*6.0 + uphill*13.5,0.0,12.0)
	if extra <= 0.0: return
	var drive := dir * extra * delta
	for part: HumanBone in h.bones.get_children():
		if not part.disabled and not part.severed:
			part.linear_velocity += drive

func _fail(message: String) -> void:
	# Do not start a match with a missing collision world or missing markers.
	push_error("[Map Pack] " + map_id + " / " + message)
	get_tree().quit(1)

func _valid_mission(layout: Dictionary) -> bool:
	for key in ["guard", "exit", "camera", "look_at"]:
		if not layout.get(key) is Array or layout[key].size() != 3:
			return false
	for team in ["police", "bandits"]:
		if not layout.get(team) is Array or layout[team].size() != 8:
			return false
		for point in layout[team]:
			if not point is Array or point.size() != 3:
				return false
	return true

func vec(p: Array) -> Vector3:
	return Vector3(p[0], p[1], p[2])

func _texture(file: String) -> Texture2D:
	if not textures.has(file):
		var image := Image.load_from_file(content.path_join(file))
		if not image or image.is_empty():
			_fail("Unreadable texture " + file)
			return null
		image.generate_mipmaps()
		textures[file] = ImageTexture.create_from_image(image)
	return textures[file]

# Continuous seams across the separately clipped faces of each metal duct.
func _liner() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled;
varying vec3 position;
varying vec3 face;
void vertex(){
	position = VERTEX;
	face = abs(NORMAL);
}
void fragment(){
	vec2 uv = face.y > 0.68 ? position.xz : (face.x > face.z ? position.zy : position.xy);
	vec2 size = vec2(1.24,0.82);
	vec2 panel = floor(uv / size);
	float value = fract(sin(dot(panel,vec2(31.3,78.21))) * 1053.27);
	vec2 edge = abs(fract(uv / size + 0.5) - 0.5) * size;
	float dist = min(edge.x,edge.y);
	float aa = clamp(length(fwidth(uv)),0.001,0.018);
	float seam = 1.0 - smoothstep(0.004,0.007+aa,dist);
	float lip = 1.0 - smoothstep(0.015,0.020+aa,dist);
	float rivet = 1.0 - smoothstep(0.006,0.009+aa,length(edge-vec2(0.036)));
	vec3 steel = vec3(0.32,0.39,0.43) * (0.8+0.20*value+0.27*lip-0.8*seam-0.6*rivet);
	ALBEDO = steel;
	METALLIC = 0.36;
	ROUGHNESS = 0.55;
	EMISSION = steel*0.25;
}
"""
	var finish := ShaderMaterial.new()
	finish.shader = shader
	return finish

func _material(key: int) -> Material:
	if materials.has(key):
		return materials[key]
	var m := StandardMaterial3D.new()
	var d: Dictionary = data.materials[str(key)]
	if d.name == "GalvanizedVent":
		materials[key] = _liner()
		return materials[key]
	m.resource_name = d.name
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.83
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.albedo_color = Color(d.color[0], d.color[1], d.color[2], d.color[3])
	if d.name in ["MountainsideWater", "Water4ExampleSimple", "HubWater", "UnlitWaterDay"]:
		m.albedo_color = Color("36737d")
		m.roughness = 0.24
		m.metallic = 0.13
		m.albedo_texture = null
		materials[key] = m
		return m
	if int(d.texture) != 0:
		m.albedo_texture = _texture("t%d.png" % int(d.texture))
		m.uv1_scale = Vector3(d.scale[0], d.scale[1], 1.0)
		m.uv1_offset = Vector3(d.offset[0], 1.0 - d.scale[1] - d.offset[1], 0.0)
	match d.alpha:
		"TransparentCutout", "Cutout":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.4
		"Transparent", "Fade":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if vec(d.glow).length_squared() > 0.005:
		m.emission_enabled = true
		m.emission = Color(d.glow[0], d.glow[1], d.glow[2]).clamp()
		m.emission_energy_multiplier = 1.1
	materials[key] = m
	return m

func _geometry() -> bool:
	var f := FileAccess.open(content.path_join("scene.bin"), FileAccess.READ)
	if not f:
		_fail("Unreadable scene.bin")
		return false
	var triangles := int(data.triangles)
	var expected := triangles * 36
	for group in data.surfaces:
		expected += 32 * int(group[2]) + 4 * int(group[3])
	if triangles <= 0 or f.get_length() != expected:
		_fail("Collision missing or scene.bin length mismatch")
		return false
	var art := Node3D.new()
	art.name = "Architecture"
	add_child(art)
	var seq := 0
	for group in data.surfaces:
		var id := int(group[0])
		var count := int(group[2])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = f.get_buffer(12 * count).to_vector3_array()
		arrays[Mesh.ARRAY_NORMAL] = f.get_buffer(12 * count).to_vector3_array()
		arrays[Mesh.ARRAY_TEX_UV] = f.get_buffer(8 * count).to_vector2_array()
		arrays[Mesh.ARRAY_INDEX] = f.get_buffer(4 * int(group[3])).to_int32_array()
		# Unity volume shaders and old case markers must not cover the new objective.
		var surface_name: String = data.materials[str(int(group[1]))].name
		if surface_name in ["LightConeMat", "GoalPoint", "GoalPoint Bottom", "StartZone", "CircleZoneMat", "Transmitting_Icon"]:
			continue
		var model := ArrayMesh.new()
		model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		model.surface_set_material(0, _material(int(group[1])))
		if id < 0:
			_forest(art, model, data.trees[str(id)])
			continue
		var part := MeshInstance3D.new()
		part.name = "Surface_%05d" % seq
		part.mesh = model
		seq += 1
		if id == 0:
			art.add_child(part)
		else:
			if not moving.has(id):
				var node := Node3D.new()
				node.name = "Section_%d" % id
				add_child(node)
				moving[id] = node
			moving[id].add_child(part)
	var body := StaticBody3D.new()
	body.name = "MapCollision"
	var collision := CollisionShape3D.new()
	var shell := ConcavePolygonShape3D.new()
	shell.backface_collision = true
	shell.set_faces(f.get_buffer(triangles * 36).to_vector3_array())
	collision.shape = shell
	body.add_child(collision)
	add_child(body)
	f.close()
	return true

func _forest(parent: Node3D, model: ArrayMesh, rows: Array) -> void:
	# Spatially group the original tree instances for frustum culling.
	var cells := {}
	for rec in rows:
		var cell := Vector2i(floori(float(rec[0])/55.0), floori(float(rec[2])/55.0))
		if not cells.has(cell):
			cells[cell] = []
		var size := Vector3(float(rec[4]), float(rec[5]), float(rec[4]))
		var axes := Basis(Vector3.UP, float(rec[3])).scaled(size)
		cells[cell].append(Transform3D(axes, vec(rec)))
	for batch in cells.values():
		var inst := MultiMesh.new()
		inst.transform_format = MultiMesh.TRANSFORM_3D
		inst.mesh = model
		inst.instance_count = batch.size()
		for i in batch.size():
			inst.set_instance_transform(i, batch[i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = inst
		node.visibility_range_end = 320
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)

func _traversal() -> void:
	var folder := (get_script() as Script).resource_path.get_base_dir()
	if FileAccess.file_exists(content.path_join("ladders.json")) and FileAccess.file_exists(folder.path_join("ladders.gd")):
		var climbing = load(folder.path_join("ladders.gd")).new()
		climbing.name = "Ladders"
		add_child(climbing)
		climbing.setup()
	if not FileAccess.file_exists(content.path_join("zips.json")):
		return
	var runs = JSON.parse_string(FileAccess.get_file_as_string(content.path_join("zips.json")))
	if not runs is Array:
		_fail("Unreadable cable endpoints")
		return
	var pads := {}
	for i in runs.size():
		var spec: Dictionary = runs[i]
		for anchor in spec.get("pads", []):
			var at := vec(anchor)
			if not pads.has(at):
				_platform(at)
				pads[at] = true
		var line = load(folder.path_join("zipline.gd")).new()
		line.name = "Cable_%02d" % i
		add_child(line)
		line.cruise_speed = float(spec.get("speed", 11.0))
		line.extra_clearance = float(spec.get("clearance", 0.0))
		if spec.has("mounts"):
			line.existing_mounts = PackedVector3Array([vec(spec.mounts[0]), vec(spec.mounts[1])])
		if not line.setup(vec(spec.start), vec(spec.end), str(spec.name), false):
			_fail("Cannot set up cable " + str(spec.name))
			return

func _platform(at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = at - Vector3.UP * 0.10
	var mesh := BoxMesh.new()
	mesh.size = Vector3(3.0, 0.20, 3.0)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("8b6746")
	mesh.material = paint
	var art := MeshInstance3D.new()
	art.mesh = mesh
	body.add_child(art)
	var platform := BoxShape3D.new()
	platform.size = mesh.size
	var hit := CollisionShape3D.new()
	hit.shape = platform
	body.add_child(hit)
	add_child(body)

func _environment() -> void:
	var world := WorldEnvironment.new()
	world.name = "Weather"
	var env := Environment.new()
	env.sky = Sky.new()
	if FileAccess.file_exists(content.path_join("sky.png")):
		var panorama := PanoramaSkyMaterial.new()
		panorama.panorama = _texture("sky.png")
		env.sky.sky_material = panorama
	else:
		var sky := ProceduralSkyMaterial.new()
		sky.sky_top_color = Color("5084b7")
		sky.sky_horizon_color = Color("c4d5e2")
		if map_id in ["tower","trainheist","professional"]:
			sky.sky_top_color = Color("07102a")
			sky.sky_horizon_color = Color("3d516f")
		sky.ground_horizon_color = sky.sky_horizon_color
		sky.ground_bottom_color = Color("485664")
		env.sky.sky_material = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d4dfef")
	env.ambient_light_energy = 0.48
	env.ambient_light_sky_contribution = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.13
	env.tonemap_white = 3.2
	env.fog_enabled = true
	env.fog_density = 0.00095
	env.fog_light_color = Color("b8cbd8")
	env.fog_sky_affect = 0.04
	if map_id in ["tower","trainheist","professional"]:
		env.ambient_light_color = Color("9dadc8")
		env.ambient_light_energy = 0.39
		env.fog_light_color = Color("293850")
		env.fog_density = 0.002
	elif map_id=="house":
		env.fog_light_color = Color("88979c")
		env.fog_density = 0.0035
	world.environment = env
	add_child(world)
	var has_sun := false
	for d in data.get("lights", []):
		var kind := int(d.kind)
		var light: Light3D
		if kind == 1:
			if has_sun:
				continue
			has_sun = true
			light = _sun()
		elif kind == 2:
			var bulb := OmniLight3D.new()
			bulb.omni_range = clampf(d.radius, 0.1, 16.0)
			bulb.omni_attenuation = 0.82
			light = bulb
		else:
			var beam := SpotLight3D.new()
			beam.spot_angle = clampf(d.spot * 0.5, 1.0, 89.0)
			beam.spot_range = clampf(d.radius, 0.1, 24.0)
			light = beam
		light.position = vec(d.point)
		light.light_color = Color(d.color[0], d.color[1], d.color[2])
		light.light_energy = d.power * (0.96 if kind == 1 else 1.45)
		add_child(light)
		if kind != 2:
			var direction := vec(d.direction).normalized()
			if not direction.is_zero_approx():
				light.look_at(light.global_position + direction, Vector3.RIGHT if absf(direction.y) > 0.99 else Vector3.UP)
	if not has_sun:
		var sun := _sun()
		sun.light_color = Color("fff1dc")
		sun.light_energy = 1.05
		sun.rotation_degrees = Vector3(-51, -33, 0)
		add_child(sun)

func _sun() -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.name = "Sun"
	light.directional_shadow_max_distance = 165.0
	light.shadow_enabled = true
	return light
