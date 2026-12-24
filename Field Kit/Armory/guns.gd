extends RefCounted
## Original Field Kit meshes. All modeling coordinates below are in millimetres
## in the item's frame (+X right, +Y forward, +Z up). No physics or game logic.

static var _cache: Dictionary = {}


static func build(w: Weapon, key: String) -> Node3D:
	var model := _assemble(key, false)
	w.add_child(model)
	return model


static func preview(key: String) -> Node3D:
	# In play the real detachable magazine and its animations belong to Weapon.
	return _assemble(key, true)


static func _assemble(key: String, with_magazine: bool) -> Node3D:
	var model := Node3D.new()
	model.name = "FieldKitModel"
	if key not in ["kestrel", "lynx", "argus", "warden", "atlas", "pike", "jackal", "swift", "vector", "falcon"]:
		push_error("Unknown Field Kit weapon: " + key)
		return model
	if not _cache.has(key):
		var draw := Modeler.new()
		match key:
			"kestrel": draw.kestrel()
			"lynx": draw.lynx()
			"argus": draw.argus()
			"warden": draw.warden()
			"atlas": draw.atlas()
			"pike": draw.pike()
			"jackal": draw.jackal()
			"swift": draw.swift()
			"vector": draw.vortex()
			"falcon": draw.falcon()
		var body := draw.finish()
		draw.handle(key)
		var handle := draw.finish()
		_cache[key] = {"Body": body, "ChargingHandle": handle}
		if key != "pike": # The fixed five-round well is part of the chassis.
			draw.magazine(key)
			_cache[key]["Magazine"] = draw.finish()
		if key in ["warden","atlas"]:
			draw.cover(key == "warden")
			_cache[key]["FeedCover"] = draw.finish()
	for part in _cache[key]:
		if part == "Magazine" and not with_magazine:
			continue
		var instance := MeshInstance3D.new()
		instance.name = part
		instance.mesh = _cache[key][part]
		if part == "FeedCover":
			instance.position = Vector3(0,0.303,0.131)
		model.add_child(instance)
	return model


# Bake one indexed surface per moving part. Repeated purchases reuse its mesh,
# not a tree of individual primitives or a separate draw call per small detail.
class Modeler:
	# Restrained blued steel, oil-finished timber and dyed stocks. The small
	# identification marks are the only saturated accents on shared pieces.
	const VOID := Color("141417")
	const RUBBER := Color("222124")
	const GRIP := Color("312f30")
	const STEEL := Color("4d4a4a")
	const EDGE := Color("65605d")
	const BOLT := Color("88847c")
	const INK := Color("999183")
	const RED := Color("a94632")
	const OLIVE := Color("454638")
	const SAGE := Color("6b6b57")
	const MOSS := Color("34362f")
	const SLATE := Color("414547")
	const STORM := Color("303435")
	const ICE := Color("696965")
	const SAND := Color("69523a")
	const EARTH := Color("49392d")
	const OCHRE := Color("aa7d3d")
	const CLAY := Color("724927")
	const UMBER := Color("482e23")
	const TAUPE := Color("564739")
	const LICHEN := Color("636044")
	const PINE := Color("35372f")
	const CERAMIC := Color("555856")
	const MARINE := Color("333639")
	const COPPER := Color("996441")
	const BRASS := Color("b4995e")
	const GLASS := Color("2e575a")
	const PORCELAIN := Color("797772")
	const SMOKE := Color("454544")
	const EMBER := Color("ab6834")
	const DUNE := Color("82674b")
	const KHAKI := Color("584533")
	const SIENNA := Color("3c3029")
	const SIDES := [-1.0, 1.0]

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var finishes := PackedVector2Array()
	static var shared: StandardMaterial3D

	# Each surface uses one draw call. UVs select a finish from a shared
	# two-texel lookup (R = metalness, G = roughness) without extra meshes.
	const METAL := Vector2(0.75,0.5)
	const MATTE := Vector2(0.25,0.5)
	const METALS := {STEEL:true, EDGE:true, BOLT:true, SLATE:true, STORM:true,
		MARINE:true, COPPER:true, BRASS:true, SMOKE:true, PORCELAIN:true}

	func _init() -> void:
		if shared:return
		var swatches := Image.create_empty(2,1,false,Image.FORMAT_RGBA8)
		swatches.set_pixel(0,0, Color(0.0,0.6,0))
		swatches.set_pixel(1,0, Color(0.94,0.49,0))
		var palette := ImageTexture.create_from_image(swatches)
		shared = StandardMaterial3D.new()
		shared.vertex_color_use_as_albedo = true
		shared.vertex_color_is_srgb = true
		shared.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		shared.metallic_texture = palette
		shared.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		shared.metallic = 1.0
		shared.roughness_texture = palette
		shared.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		shared.roughness = 1.0

	func finish() -> ArrayMesh:
		var data: Array = []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = verts
		data[Mesh.ARRAY_NORMAL] = normals
		data[Mesh.ARRAY_COLOR] = colors
		data[Mesh.ARRAY_TEX_UV] = finishes
		data[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		mesh.surface_set_material(0, shared)
		finishes = PackedVector2Array()
		verts = PackedVector3Array()
		normals = PackedVector3Array()
		colors = PackedColorArray()
		indices = PackedInt32Array()
		return mesh

	func _vertex(p: Vector3, normal: Vector3, color: Color) -> void:
		verts.append(p * 0.001)
		normals.append(normal)
		colors.append(color)
		finishes.append(METAL if _metal(color) else MATTE)

	func _metal(color: Color) -> bool:
		return METALS.has(color)

	# Construct with outward cross products. Godot displays clockwise faces.
	func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, bevel_side := 0) -> void:
		var base := verts.size()
		var axis := (b - a).cross(c - a).normalized()
		var first := axis
		var last := axis
		if bevel_side != 0:
			# Let the highlight roll across broad chamfers. Keep adjacent
			# panels flat and leave small hardware crisp at inventory scale.
			var face := Vector3.RIGHT * bevel_side
			var edge := Vector3(0,axis.y,axis.z).normalized()
			first = face if bevel_side < 0 else edge
			last = edge if bevel_side < 0 else face
		_vertex(a, first, color)
		_vertex(b, first, color)
		_vertex(c, last, color)
		_vertex(d, last, color)
		indices.append_array(PackedInt32Array([base, base + 2, base + 1, base, base + 3, base + 2]))

	func _join(a: PackedVector3Array, b: PackedVector3Array, color: Color, bevel_side := 0) -> void:
		for i in a.size():
			var j := (i + 1) % a.size()
			_quad(a[i], a[j], b[j], b[i], color, bevel_side)

	func _cap(ring: PackedVector3Array, normal: Vector3, color: Color, tris: PackedInt32Array, flip: bool) -> void:
		var base := verts.size()
		for p in ring:
			_vertex(p, normal, color)
		for i in range(0, tris.size(), 3):
			indices.append(base + tris[i])
			indices.append(base + tris[i + (1 if flip else 2)])
			indices.append(base + tris[i + (2 if flip else 1)])

	# Extrude an outline given as [forward, height, ...]. Bevel the silhouette
	# using intersections of the inset edge lines, keeping long flats parallel.
	func _shape(color: Color, width: float, yz: Array, bevel := 0.0, x := 0.0) -> void:
		var loop := PackedVector2Array()
		for i in range(0, yz.size(), 2):
			loop.append(Vector2(yz[i], yz[i + 1]))
		if Geometry2D.is_polygon_clockwise(loop):
			loop.reverse()
		var left := PackedVector3Array()
		var right := PackedVector3Array()
		var face_l := PackedVector3Array()
		var face_r := PackedVector3Array()
		var inset := PackedVector2Array()
		var half := width * 0.5
		for i in loop.size():
			var p := loop[i]
			left.append(Vector3(x - half + bevel, p.x, p.y))
			right.append(Vector3(x + half - bevel, p.x, p.y))
			if bevel > 0.0:
				var prev := (p - loop[i - 1]).normalized()
				var next := (loop[(i + 1) % loop.size()] - p).normalized()
				var bisector := Vector2(-prev.y - next.y, prev.x + next.x)
				p += bisector * (bevel / maxf(0.18, 1.0 + prev.dot(next)))
			inset.append(p)
			face_l.append(Vector3(x - half, p.x, p.y))
			face_r.append(Vector3(x + half, p.x, p.y))
		_join(left, right, color)
		if bevel > 0.0:
			_join(face_l, left, color, -1 if bevel >= 1.5 else 0)
			_join(right, face_r, color, 1 if bevel >= 1.5 else 0)
		var triangles := Geometry2D.triangulate_polygon(inset)
		_cap(face_l, Vector3.LEFT, color, triangles, true)
		_cap(face_r, Vector3.RIGHT, color, triangles, false)

	func _box(c: Color, w: float, y0: float, y1: float, z0: float, z1: float, x := 0.0, bevel := 0.0) -> void:
		_shape(c, w, [y0,z0, y1,z0, y1,z1, y0,z1], bevel, x)

	func _plate(c: Color, w: float, y0: float, y1: float, z0: float, z1: float, cut: float, x := 0.0) -> void:
		_shape(c, w, [y0+cut,z0, y1-cut,z0, y1,z0+cut, y1,z1-cut, y1-cut,z1, y0+cut,z1, y0,z1-cut, y0,z0+cut], 0.0, x)

	# Share the rim vertices along the turned surface, with independent
	# cap normals. The taper term keeps the highlight continuous on cones.
	func _round(c: Color, a: Vector3, b: Vector3, r: float, count := 10, end_r := -1.0) -> void:
		var axis := (b - a).normalized()
		var u := axis.cross(Vector3.UP if absf(axis.y) < 0.95 else Vector3.RIGHT).normalized()
		var v := axis.cross(u)
		var end := r if end_r < 0.0 else end_r
		var slope := axis * ((r - end) / a.distance_to(b))
		var near_ring := PackedVector3Array()
		var far_ring := PackedVector3Array()
		var fan := PackedInt32Array()
		var base := verts.size()
		for i in count:
			var angle := TAU * (float(i) + 0.5) / count
			var spoke := u * cos(angle) + v * sin(angle)
			var normal := (spoke + slope).normalized()
			near_ring.append(a + spoke * r)
			far_ring.append(b + spoke * end)
			_vertex(near_ring[i], normal, c)
			_vertex(far_ring[i], normal, c)
			var j := base + 2*i
			var k := base + 2*((i+1)%count)
			indices.append_array(PackedInt32Array([j,k+1,k, j,j+1,k+1]))
			if i >= 2:
				fan.append_array(PackedInt32Array([0, i - 1, i]))
		_cap(near_ring, -axis, c, fan, true)
		_cap(far_ring, axis, c, fan, false)

	func _tube(c: Color, y0: float, y1: float, z: float, r: float, end_r := -1.0) -> void:
		_round(c, Vector3(0,y0,z), Vector3(0,y1,z), r, 12, end_r)

	func _disc(c: Color, x0: float, x1: float, y: float, z: float, radius: float, count := 8) -> void:
		_round(c, Vector3(x0,y,z), Vector3(x1,y,z), radius, count)

	func _pin(x: float, y: float, z: float, radius := 4.0) -> void:
		var d := signf(x)
		_disc(STEEL, x - d, x + d * 1.3, y, z, radius)
		_disc(VOID, x + d, x + d * 1.5, y, z, radius * 0.44, 6)

	# The top and lower mounting faces are the tips of the teeth, not the base.
	func _rail(y0: float, y1: float, tip: float, under := false) -> void:
		var direction := -1.0 if under else 1.0
		var base := tip - 3.8 * direction
		_box(RUBBER, 16, y0,y1, base-6*direction,base)
		# Broad lands stay clear in first-person views at game resolution.
		var count := maxi(1, roundi((y1 - y0) / 18.0))
		var step := (y1-y0)/count
		for i in count:
			var y := y0 + step*i
			_box(STEEL, 21, y+1.6,y+step-1.6, base-0.3*direction,tip)

	func _side_rail(y0: float, count: int, z: float, outer := 31.0) -> void:
		for s: float in SIDES:
			_plate(GRIP, 5.5, y0, y0 + count*10.0, z-9,z+9, 3, (outer-5.5)*s)
			for i in range(0,count,2):
				var y := y0 + i * 10.0
				_box(STEEL, 3.5, y+1.5,y+minf(count-i,2)*10-1.5, z-10,z+10, (outer-1.75)*s)

	func _vents(y0: float, count: int, pitch: float, z: float, x: float, length: float, h: float, rim: Color) -> void:
		for s: float in SIDES:
			for i in count:
				var y := y0 + pitch * i
				_plate(VOID, 1.6, y,y+length, z-h,z+h, h*0.75, x*s)
				_box(rim, 1.0, y+h,y+length-h, z-h-0.8,z-h, x*s)

	func _pad(y: float, top: float, low: float, width: float) -> void:
		_shape(RUBBER, width, [y+5,low+9, y+12,low, y+22,low+2, y+22,top-1, y+10,top, y+2,top-7], 3)
		for i in floori((top - low - 18.0) / 8.0):
			var z := low + 11 + 8.0*i
			var back := y + lerpf(5,2,(z-low)/(top-low))
			_box(GRIP, width-10, back-2,back+2, z,z+3.6, 0,1.1)

	func _grip(color: Color, angle: float, guard_end: float, low: float) -> void:
		# Leave room around the palm for the optional grip wrap.
		_shape(color, 33, [-30-angle,low+5, 12-angle,low+2, 37,35, 31,50, -19,50, -18,25, -26-angle,low+20], 5)
		_shape(RUBBER, 37, [-33-angle,low+8, -27-angle,low-1, 13-angle,low-3, 16-angle,low+7], 2.8)
		for s: float in SIDES:
			_shape(GRIP, 2.8, [-20-angle,low+14, 8-angle,low+13, 20,16, 17,22, -12,22], 0.7, 16.4*s)
			for i in 4:
				var y := -18-angle + (angle + 10)*i/4.0
				var z := low + 23 + i*14
				_shape(RUBBER, 1.25, [y,z, y+23,z+2, y+24,z+5, y+1,z+3], 0.0, 17.8*s)
			_pin(17.7*s, 6,15, 2.5)
		_shape(STEEL, 15, [21,-3, guard_end-9,-3, guard_end+4,8, guard_end+4,40,
			guard_end-3,40, guard_end-3,11, guard_end-11,3, 21,3], 1.8)
		var at := 28 + (guard_end-28)*0.44
		_shape(EDGE, 10, [at+3,38, at-4,20, at,11, at+7,8, at+1,18, at+12,38], 1.1)

	func _selector(x: float, y: float, z: float) -> void:
		for s: float in SIDES:
			_disc(RUBBER, (x-1)*s,(x+2.5)*s, y,z, 7.5)
			_shape(STEEL, 3, [y-3,z-4, y+19,z-14, y+24,z-12, y+23,z-7, y+2,z+5], 0.8,(x+3)*s)
			_pin((x+4.4)*s, y,z, 3.1)
			_disc(RED, x*s, (x+0.9)*s, y+13,z+3, 2.2, 8)
			_disc(INK, x*s, (x+0.9)*s, y+9,z+9, 1.8, 8)

	# A small proof mark and index ticks on the receiver.
	func _stamp(x: float, y: float, z: float, accent: Color, bars: int) -> void:
		for s: float in SIDES:
			_box(accent, 0.65, y,y+9, z+3,z+5, s*x)
			for i in bars:
				var pos := y + 12 + 4*i
				_box(INK, 0.65, pos,pos+1.8, z+2,z+6, s*x)

	func _action(port: float, track_z: float, x: float, travel: float, handle_y: float, side: float) -> void:
		# Keep the ejection window on the right even on the left-charging Lynx.
		_plate(VOID, 2.0, port-29,port+33, track_z-10,track_z+10, 4, x)
		_plate(EDGE, 1.8, port-25,port+29, track_z-7,track_z+7, 3, x+0.65)
		_box(GRIP, 1.0, port+16,port+20, track_z-7,track_z+7, x+1.3)
		_plate(VOID, 2, handle_y-travel-8,handle_y+10, track_z-5,track_z+5, 3, (x+1)*side)

	func handle(key: String) -> void:
		var y := 116.7
		var z := 88.5
		var x := 22.0
		var s := 1.0
		if key == "lynx":
			y = -10.8
			z = 68.9
			x = 20
			s = -1
		elif key in ["argus","falcon"]:
			y = 180.3
			z = 77.4
			x = 24
		elif key in ["warden","atlas"]:
			y = 78.65
			z = 99
			x = 27
		elif key in ["swift","vector"]:
			y = 220.8
			z = 116.0
			x = 21
			s = -1
		elif key == "pike":
			# The bolt handle and its swept stem move with the action.
			_disc(STEEL, 16,40, -24,69.3, 6)
			_round(EDGE, Vector3(36,-24,69.3), Vector3(52,-37,41), 5.5)
			_round(GRIP, Vector3(50,-36,46), Vector3(62,-43,27), 9, 12, 12)
			_round(RUBBER, Vector3(61,-42.5,28), Vector3(64,-44,23), 12)
			_tube(STEEL, -47,9,69.3, 13.5)
			_tube(EDGE, -51,-46,69.3, 14)
			return
		_disc(STEEL, (x-2)*s, (x+17)*s, y,z, 5)
		_disc(RUBBER, (x+15)*s, (x+29)*s, y,z, 8)
		for i in 3:
			_disc(GRIP, (x+16+i*4)*s, (x+18+i*4)*s, y,z, 8.8)
		_disc(EDGE, (x+29)*s, (x+29.6)*s, y,z, 4.2, 6)

	func _brake(y: float, z: float, radius: float, ports: int) -> void:
		var start := y - 17 - ports * 12
		_tube(STEEL, start-8,start, z,radius-3,radius)
		_tube(GRIP, start,y-2, z,radius)
		_tube(EDGE, start+2,start+5, z,radius+0.7)
		for i in ports:
			var f := start + i*12.0 + 9
			for s: float in SIDES:
				_plate(VOID, 2.5, f,f+7, z-6,z+6, 1.8, s*(radius-1.1))
			_box(VOID, 10, f,f+7, z+radius-2,z+radius+0.1)
		# Open muzzle with a recessed dark bore and a narrow steel lip.
		_sleeve(STEEL, y-2,y, z,radius-0.4,radius*0.56)
		_tube(VOID, y-2,y-1.8, z,radius*0.62)

	# Protected blade and low notched rear sight. Their tips stay below
	# the clear aperture of a mounted reflex or prism sight.
	func _irons(rear: float, front: float, z: float, front_base: float) -> void:
		_box(STEEL, 25, rear-9,rear+19, z-6,z+4, 0,1.7)
		for s:float in SIDES:
			_shape(STEEL, 8, [rear-8,z+2, rear+16,z+2, rear+3,z+12, rear-7,z+12], 1, 8.5*s)
			_box(INK, 3, rear-8.6,rear-7.3, z+7,z+9, 8*s)
		_shape(STEEL, 18, [front-16,front_base, front+12,front_base, front+7,z+2, front-8,z+2], 2)
		for s:float in SIDES:
			_shape(STEEL, 4, [front-8,z, front+8,z, front+5,z+14, front-4,z+14], 0.8, 9*s)
		_box(GRIP, 4, front-4,front+3, z,z+11)
		_box(INK, 3.5, front-4.4,front-3.6, z+7,z+10)

	func kestrel() -> void:
		# Open, adjustable carbine stock. Keep the strut clear of the rear hand.
		_pad(-310, 78,-36, 41)
		_shape(MOSS, 38, [-291,-34, -257,-27, -244,49, -266,75, -291,75], 4)
		_shape(OLIVE, 27, [-267,-25, -245,-21, -126,32, -136,48, -158,41, -263,-5], 4)
		_tube(GRIP, -221,-33, 62,16)
		_tube(STEEL, -90,-69, 62,18)
		_shape(OLIVE, 43, [-284,35, -150,33, -113,53, -113,77, -138,85, -277,81], 5.5)
		_shape(MOSS, 46, [-278,71, -127,71, -137,87, -265,87], 4)
		_shape(GRIP, 22, [-183,32, -151,18, -126,30, -130,40], 3)
		for s: float in SIDES:
			_plate(MOSS, 1.6, -260,-150, 47,63, 5, 21.5*s)
			_plate(SAGE, 1.2, -252,-179, 53,56, 1, 22.2*s)
			_pin(21.5*s, -134,60)
			_disc(STEEL, 16*s,21*s, -274,-9, 10)
			_disc(VOID, 20*s,22*s, -274,-9, 6.1)

		# Receiver, magwell, safety and hinge.
		_shape(GRIP, 45, [-65,43, -39,30, 94,30, 120,39, 238,38, 247,85, -57,85], 5)
		_shape(STEEL, 44, [-55,70, 243,70, 250,95, 236,110, -37,110, -55,95], 5)
		_shape(OLIVE, 46, [-39,37, 95,37, 124,44, 124,64, -43,64], 3)
		_shape(MOSS, 47, [103,21, 124,12, 207,15, 225,37, 222,65, 108,65], 4.5)
		_shape(OLIVE, 49, [107,23, 119,12, 210,15, 214,26, 135,27], 2.2)
		_box(RUBBER, 19, 99,112, 6,32, 0,3)
		_round(STEEL, Vector3(-18,-53,41), Vector3(-18,-53,87), 9)
		_grip(MOSS, 9, 96, -74)
		_action(161, 88.5, 22, 60, 116.7, 1)
		_selector(23, 9,50)
		_stamp(23.6, 146,39, OCHRE, 2)
		for s: float in SIDES:
			_pin(23*s, -22,50)
			_pin(23*s, 88,53)
			_pin(22*s, 218,89)
			_plate(EDGE, 1.2, -28,27, 83,89, 2, 22*s)
			for i in 4:
				_box(GRIP, 1, 121+i*5,123+i*5, 36,56, 23.6*s)

		# Two-piece slotted shroud, interrupted by the steel barrel nut.
		_box(RUBBER, 48, 228,252, 38,111, 0,5)
		_shape(OLIVE, 49, [249,39, 523,39, 553,60, 553,88, 529,110, 249,110], 7)
		_shape(MOSS, 51, [255,41, 494,41, 523,55, 519,62, 255,62], 3)
		_vents(268, 6,41, 94,24.5, 31,5, SAGE)
		_vents(270, 5,43, 52,25.5, 34,4, OLIVE)
		_vents(268, 3,44, 75,24.5, 33,5.7, MOSS)
		_side_rail(403, 12, 76)
		_rail(-40,216, 118)
		_rail(290,417, 31, true)
		_irons(-22,513,118,105)
		for s: float in SIDES:
			_pin(24*s, 240,60)
			_pin(24*s, 240,90)
			_pin(24.5*s, 537,74)
		_tube(RUBBER, 541,587, 76.056,16)
		_tube(STEEL, 582,677, 76.056,10.4)
		_tube(GRIP, 578,591, 76.056,16.8)
		_tube(EDGE, 655,662, 76.056,11.6)
		_brake(727.285, 76.056,15,3)

	func lynx() -> void:
		# Compact machine pistol, collapsed twin-strut stock and short shroud.
		_pad(-107, 78,-2, 31)
		_shape(STORM, 34, [-87,4, -75,6, -64,42, -59,73, -88,77], 3)
		_shape(GRIP, 40, [-78,37, -58,27, 77,28, 143,42, 144,85, 126,96, -62,96, -78,80], 4)
		_shape(SLATE, 40.8, [-72,55, 136,55, 142,80, 132,94, -63,94, -72,86], 3.5)
		_shape(STORM, 44, [-65,32, 87,32, 92,54, -64,54], 2.7)
		for s: float in SIDES:
			_round(STEEL, Vector3(s*23,-90,41), Vector3(s*23,-20,41), 4.8)
			_box(RUBBER, 9, -51,-25, 32,50, 24*s,2.4)
			_pin(28.5*s, -38,41, 3)
			_pin(20.5*s, 47,71, 3)
			_pin(20.5*s, -60,81, 3)
			_plate(ICE, 0.9, -48,-16, 82,86, 1.1, 20.5*s)
		_grip(STORM, 2, 75, -70)
		_selector(22, 0,43)
		_action(93, 68.9, 20.4,45, -10.8,-1)
		_stamp(20.5, 3,72, RED, 1)
		_shape(SLATE, 44, [80,-6, 134,-6, 143,17, 141,54, 80,54], 4)
		_box(RUBBER, 47, 77,138, -10,1, 0,2.4)
		for s: float in SIDES:
			_plate(STORM, 1.6, 90,127, 6,45, 5, 22*s)
			for i in 4:
				_box(GRIP, 1, 94,123, 11+i*7,14+i*7, 23*s)
			_pin(22*s, 68,43, 3)
		_box(RUBBER, 46, 136,149, 34,96, 0,4)
		_shape(SLATE, 48, [147,34, 202,34, 214,48, 214,77, 190,96, 147,96], 4)
		_side_rail(148,6,64)
		_vents(154, 3,14, 84,24, 9,3.4, ICE)
		_rail(-61,107, 104)
		_rail(148,208, 26, true)
		_irons(-53,177,104,92)
		_box(STORM, 25, 202,215, 18,47, 0,4)
		_tube(RUBBER, 208,224, 64.07,15.5)
		_tube(EDGE, 219,225, 64.07,14.2)
		_brake(258.389, 64.07,13,1)

	func argus() -> void:
		# Adjustable cheek piece on a twin-post saddle. The lower strut ends
		# in the grip heel, defining a large, genuinely open thumbhole.
		_pad(-346, 73,-68, 43)
		_shape(EARTH, 40, [-327,-65, -290,-65, -279,57, -291,72, -326,72], 4)
		_shape(SAND, 33, [-297,-65, -23,-70, -24,-52, -282,-38, -298,-32], 4)
		_shape(EARTH, 38, [-297,14, -83,21, -41,36, -40,68, -298,61], 5)
		_box(GRIP, 44, -81,-40, 29,72, 0,4)
		for y: float in [-257.0,-137.0]:
			_round(EDGE, Vector3(0,y,52), Vector3(0,y,85), 8)
			for s: float in SIDES:
				_pin(19*s, y,39, 5)
		_shape(SAND, 46, [-291,73, -105,73, -95,80, -119,94, -271,94, -293,86], 4)
		_shape(GRIP, 47, [-286,84, -112,84, -122,95, -271,95], 3)
		for s: float in SIDES:
			_plate(GRIP, 1.5, -230,-165, 33,45, 4, 19*s)
			for i in 5:
				_box(BOLT, 1.0, -222+i*12,-220+i*12, 34,41, 20*s)
			_disc(RUBBER, 18*s,25*s, -306,6, 16, 16)
			_disc(STEEL, 24*s,27*s, -306,6, 12, 12)
			_pin(27*s, -306,6, 5)
			_pin(16.5*s, -270,-52)
			_pin(16.5*s, -75,-60)

		_grip(EARTH, 13, 128, -70)
		_shape(GRIP, 48, [-56,42, -33,33, 133,33, 154,37, 322,36, 337,66, 319,94, -41,94, -56,90], 5)
		_shape(STEEL, 48.8, [-45,84, 317,84, 323,100, 314,114, -38,114], 3)
		_shape(EARTH, 50, [-42,40, 135,40, 153,49, 139,63, -43,63], 3)
		_shape(SAND, 51, [139,25, 166,17, 278,23, 295,59, 143,62], 4)
		_shape(EARTH, 53, [143,25, 161,17, 280,22, 281,31, 163,28], 2)
		_action(272,77.4, 24,80, 180.3,1)
		_selector(25, 10,52)
		_stamp(25.6, 188,39, INK, 3)
		for s: float in SIDES:
			_pin(25*s, -23,51)
			_pin(25*s, 111,51)
			_pin(25.5*s, 264,44)
			_pin(24*s, 298,98)
			_plate(GRIP, 1.4, -19,125, 94,103, 3, 24*s)
			_plate(EDGE, 1.1, -12,118, 99,101, 0.7, 24.7*s)
			for i in 3:
				_box(EARTH, 1, 158+i*6,161+i*6, 36,54, 25.6*s)

		# Slim free-floating handguard with an inset heat shield and fore-end rail.
		_box(RUBBER, 51, 309,339, 36,115, 0,6)
		_shape(SAND, 50, [337,35, 773,35, 804,56, 804,95, 789,114, 337,114], 8)
		_shape(EARTH, 52, [344,61, 787,61, 798,80, 781,86, 344,86], 3)
		_vents(350, 9,47, 98,25, 36,4.8, EARTH)
		_vents(349, 6,70, 51,25, 46,4.6, EARTH)
		_side_rail(635,14,74)
		_rail(-40,306, 122)
		_rail(344,480, 27, true)
		_irons(-21,749,122,110)
		for s: float in SIDES:
			_pin(25.5*s, 324,53)
			_pin(25.5*s, 324,94)
			_pin(26*s, 787,73)
		_tube(RUBBER, 776,853, 74.05,18)
		_tube(STEEL, 825,1101, 74.05,14.2,11.3)
		_tube(GRIP, 839,862, 74.05,19)
		_tube(EDGE, 862,867, 74.05,15.4)
		_tube(RUBBER, 1064,1101, 74.05,13)
		_tube(EDGE, 1078,1083, 74.05,13.5)
		_brake(1164.68, 74.05,15,4)

	# The front-hinged feed cover is built relative to (0,303,131). Its
	# underside, latch and fasteners remain visible during the cover animation.
	func cover(is_warden: bool) -> void:
		var coat := PINE if is_warden else STEEL
		_shape(coat, 69, [-189,-5, -6,-5, 6,7, -19,23, -158,23, -189,11], 5)
		_plate(GRIP, 49, -179,-12, -6,1, 2)
		_box(RUBBER, 51, -173,-26, -9,-5, 0,1)
		_box(STEEL, 22, -148,-35, -12,-8, 0,1)
		_box(GRIP, 48, -189,-162, 6,19, 0,3)
		for i in 4:
			_box(EDGE, 41, -185+i*6,-182+i*6, 18,20.5)
		for s: float in SIDES:
			_pin(34.5*s, -28,7)
			_pin(34.5*s, -161,7)
			_box(RUBBER, 2, -138,-49, 4,13, 34.5*s)
			for i in 5:
				_shape(EDGE, 1.2, [-133+i*17,6, -123+i*17,6, -120+i*17,11, -130+i*17,11], 0,35.5*s)
		if is_warden:
			for s: float in SIDES:
				_box(MOSS, 8, -158,-21, 22,26, 17*s,1.2)
		else:
			_plate(TAUPE, 44, -156,-25, 21,28, 3)
			for i in 7:
				_box(GRIP, 38, -145+i*17,-136+i*17, 27,30)

	func _belt_receiver(coat: Color, trim: Color) -> void:
		# Open left feed throat meets the native animated belt. Its right side
		# has a separate ejection window high on the receiver.
		_shape(GRIP, 54, [-99,53, -44,33, 135,33, 169,42, 302,40, 315,70, 301,114, -82,115, -99,97], 6)
		_shape(coat, 57, [-53,43, 121,43, 142,53, 147,81, -61,81], 4)
		_box(STEEL, 59, 115,301, 73,111, 0,4)
		_shape(coat, 56, [150,-7, 175,-21, 270,-21, 293,-4, 290,72, 155,72], 6)
		_box(RUBBER, 61, 168,282, -23,-9, 0,2)
		_box(STEEL, 34, 136,164, -2,47, 0,3)
		_box(GRIP, 71, 124,300, 107,117, 0,2)
		_box(RUBBER, 62, 133,290, 116,121)
		_plate(VOID, 5, 175,262, 108,125, 3, 35)
		_plate(EDGE, 3, 183,245, 110,123, 3, 37)
		_box(GRIP, 4, 230,235, 110,123, 37.2)
		_disc(GRIP,-37,37,303,131, 9)
		_plate(VOID, 2, 1,92, 93,105, 4,27.3)
		_grip(GRIP, 11,107,-76)
		_rail(-68,99,123)
		_selector(28.5, 11,63)
		_stamp(28.5, 65,58, trim,3)
		for s: float in SIDES:
			_pin(27*s, -75,90, 5)
			_pin(28.5*s, -26,63)
			_pin(28.5*s, 122,62)
			_pin(29.5*s, 163,92)
			_pin(29.5*s, 273,92)
			_pin(37*s, 303,131, 5)
			_plate(RUBBER, 1.6, 171,264, 5,48, 8,28*s)
			for i in 4:
				var f := 181 + i*20
				_shape(STEEL, 1.5, [f,12, f+10,12, f+17,41, f+7,41],0,29*s)
		_box(RUBBER, 57, 295,320, 49,128, 0,6)

	func warden() -> void:
		# Full stock, raised carrying loop and folded support legs.
		_pad(-382,78,-79, 51)
		_shape(PINE, 48, [-363,-76, -279,-57, -148,21, -75,42, -75,85, -137,92, -363,72], 7)
		_shape(LICHEN, 52, [-353,40, -166,49, -128,76, -164,89, -343,79], 5)
		_shape(GRIP, 52, [-143,25, -86,37, -80,90, -133,96], 4)
		for s: float in SIDES:
			_shape(MOSS, 2.6, [-340,-47, -295,-35, -181,27, -335,20], 0.8,24*s)
			for i in 4:
				_shape(PINE, 1.5, [-323+i*21,-26+i*7, -314+i*21,-21+i*7, -297+i*21,13, -306+i*21,13],0,25.5*s)
			_disc(GRIP, 23*s,28*s,-332,-48,10)
			_disc(VOID, 27*s,29*s,-332,-48,6)
			_pin(26*s,-117,55,5)
		_belt_receiver(PINE, OCHRE)
		_shape(LICHEN, 46, [314,53, 561,53, 605,71, 605,123, 564,141, 318,141], 6)
		_shape(PINE, 49, [322,57, 555,57, 596,74, 569,83, 322,83],3)
		_rail(322,516,45,true)
		_side_rail(350,10,101.236,28)
		_vents(333,7,35,127,23,25,4.8,PINE)
		_vents(461,3,39,102,23,29,6,PINE)
		_vents(342,5,42,70,24.5,30,5,LICHEN)
		# Offset the loop left so it stays outside the optic's line of sight.
		_shape(GRIP, 20, [455,133, 479,133, 462,191, 444,192], 3,-37)
		_shape(GRIP, 20, [557,134, 579,124, 595,187, 576,192], 3,-37)
		_shape(RUBBER, 29, [444,182, 597,182, 598,198, 581,204, 456,204, 439,197], 4,-37)
		_disc(GRIP,-49,-17,466,134,12)
		_disc(GRIP,-49,-17,567,130,12)
		for i in 9:
			_box(GRIP, 31, 459+i*14,465+i*14, 181,205, -37,1.5)
		_tube(STEEL, 600,844,101.236,14)
		_tube(RUBBER, 597,648,101.236,21)
		_tube(STEEL, 582,809,67,10)
		_box(GRIP, 39, 627,653, 50,121, 0,5)
		_box(GRIP, 35, 792,817, 55,124, 0,5)
		_tube(EDGE, 817,823,101.236,15.7)
		for s: float in SIDES:
			_pin(23*s, 335,102)
			_pin(23*s, 580,103)
			_disc(RUBBER, 15*s,31*s, 639,63,11.5)
			_pin(31*s, 639,63)
			_round(STEEL,Vector3(25*s,640,63),Vector3(21*s,768,53),7.5)
			_round(GRIP,Vector3(21*s,761,54),Vector3(21*s,832,48),5.7)
			_box(RUBBER, 13, 823,843, 37,61, 21*s,3)
		_brake(903.483,101.236,17,4)

	func atlas() -> void:
		# Skeletal recoil frame and a long, interrupted barrel jacket.
		_pad(-382,75,-77, 46)
		_shape(TAUPE, 45, [-363,-73, -325,-63, -302,65, -362,72],5)
		_shape(STEEL, 33, [-341,-63, -314,-61, -115,26, -113,47, -327,-33], 5)
		_box(GRIP, 32, -334,-81, 46,79, 0,6)
		_shape(TAUPE, 46, [-329,46, -193,46, -169,59, -158,90, -314,88],5)
		_box(GRIP, 50, -312,-166, 78,97, 0,4)
		_box(STEEL, 46, -143,-85, 27,96, 0,5)
		for s: float in SIDES:
			_plate(EARTH, 2, -304,-197, 55,69, 5,23*s)
			_pin(22.5*s,-341,5)
			_pin(23*s,-120,48,5)
			_pin(23*s,-120,76,5)
			for i in 4:
				_box(INK, 1, -286+i*16,-279+i*16, 60,63,24*s)
		_belt_receiver(TAUPE, INK)
		_shape(STEEL,46,[315,53, 510,53, 554,71, 554,134, 329,134, 315,124],5)
		_box(TAUPE,49,330,511,54,80,0,4)
		_rail(322,500,45,true)
		_side_rail(348,11,101.236,28)
		_vents(343,4,39,67,24.5,29,4,EARTH)
		_vents(338,5,40,122,23,29,4.3,EDGE)
		_tube(GRIP, 525,764,101.236,30)
		_tube(STEEL, 556,747,101.236,31.4)
		_tube(RUBBER, 747,757,101.236,33.5)
		_tube(STEEL, 754,839,101.236,15)
		_tube(GRIP, 770,790,101.236,19)
		_tube(EDGE, 791,796,101.236,16)
		_tube(STEEL, 506,773,61,9.5)
		_box(RUBBER, 47, 745,764, 48,112,0,4)
		_box(TAUPE, 54, 511,548, 50,141,0,5)
		_box(STEEL, 28,470,517,131,141,0,2)
		_rail(472,540,149)
		_vents(564,5,35,102,31,23,6,GRIP)
		for s: float in SIDES:
			_pin(27*s, 531,66)
			_pin(27*s, 531,119)
			for i in 5:
				var f := 563 + i*35
				_plate(VOID,3, f,f+22,118,124,2,23.8*s)
				_plate(VOID,3, f,f+22,79,85,2,23.8*s)
		_brake(903.483,101.236,18,5)

	# Open-sleeve annulus for the eyepiece. Keep a clear aperture to the
	# original scope viewport at Y=-25.585, Z=139.745 in the hunter scene.
	func _sleeve(c: Color, y0: float, y1: float, h: float, r: float, aperture: float) -> void:
		var outside := PackedVector3Array()
		var inside := PackedVector3Array()
		var far_out := PackedVector3Array()
		var far_in := PackedVector3Array()
		for i in 20:
			var angle := TAU * i / 20.0
			var p := Vector3(cos(angle),0,-sin(angle))
			outside.append(Vector3(0,y0,h) + p*r)
			inside.append(Vector3(0,y0,h) + p*aperture)
			far_out.append(Vector3(0,y1,h) + p*r)
			far_in.append(Vector3(0,y1,h) + p*aperture)
		_join(outside,far_out,c)
		_join(far_in,inside,VOID)
		_join(inside,outside,c)
		_join(far_out,far_in,c)

	func _scope() -> void:
		var z := 139.745
		# Rear glass sits just behind the native image, and is visible in the
		# detached preview. Keep the objective behind CameraPosition (Y 321.466).
		_sleeve(RUBBER,-37,-19,z,28,19.4)
		_sleeve(GRIP,-33,-27,z,30,27.5)
		_tube(GLASS,-24,-17,z,20.2)
		_tube(GRIP,-19,30,z,26)
		for i in 4:
			_tube(STEEL,-14+i*9,-9+i*9,z,27.1)
		_tube(STEEL,29,55,z,26,19)
		_tube(GRIP,54,219,z,19)
		_tube(BRASS,41,44,z,23)
		_tube(STEEL,217,259,z,19,33)
		_tube(GRIP,258,294,z,33)
		_sleeve(RUBBER,292,312,z,34,28)
		_tube(GLASS,294,298,z,28)
		_sleeve(STEEL,305,309,z,35,33)
		_tube(BRASS,262,265,z,33.6)
		for y: float in [73.0,193.0]:
			_box(STEEL, 32, y-16,y+16, 94,130, 0,3)
			_box(GRIP, 41, y-18,y+18, 95,110, 0,3)
			_tube(STEEL,y-13,y+13,z,23)
			for s: float in SIDES:
				_box(RUBBER, 7, y-10,y+10, 136,144,23*s,1)
				_pin(20.5*s, y,102, 3)
		_box(STEEL, 42, 109,153, 117,162, 0,6)
		_round(GRIP,Vector3(0,131,159),Vector3(0,131,182),16,16)
		_round(STEEL,Vector3(0,131,172),Vector3(0,131,176),17,16)
		_disc(GRIP,-37,37,131,z,15,16)
		for s: float in SIDES:
			_disc(STEEL,31*s,34*s,131,z,16,16)
			_pin(37*s,131,z,6)
		for i in 12:
			var a := TAU*i/12
			var p := Vector3(sin(a)*15.5,131+cos(a)*15.5,163)
			_round(EDGE,p,p+Vector3.BACK*6,0.85,5)

	func pike() -> void:
		# A steeply raked integrated stock follows the hunter's native wrist
		# and internal magazine. Its bolt clears the low comb when drawn back.
		_pad(-395,28,-133,51)
		_shape(MARINE, 48, [-376,-129, -340,-106, -235,-43, -148,-34, -116,7, -159,32, -346,28, -375,24], 6)
		_shape(CERAMIC, 51, [-367,-33, -259,-14, -173,5, -186,36, -336,33, -369,19], 5)
		_shape(GRIP, 53, [-326,24, -185,23, -174,36, -199,49, -308,47],4)
		_shape(MARINE, 40, [-178,-42, -77,-46, -4,8, 39,9, 32,59, -37,50, -132,2], 4)
		_shape(GRIP, 42, [-142,-41, -85,-54, -28,0, -59,23, -85,6],4)
		for s: float in SIDES:
			_shape(GRIP,2,[-349,-90, -263,-43, -266,-31, -349,-49],0,24*s)
			_plate(MARINE,1.6,-334,-215,1,14,5,25.5*s)
			_pin(25.5*s,-345,-10,5)
			_pin(25.5*s,-206,14)
			_disc(GRIP,23*s,28*s,-354,-107,8)
			_disc(VOID,27*s,29*s,-354,-107,4)
			for i in 4:
				_shape(MARINE,2,[-122+i*14,-33+i*10, -117+i*14,-35+i*10, -95+i*14,-13+i*10, -100+i*14,-10+i*10],0,21*s)
		_shape(CERAMIC, 43, [-42,14, 14,2, 208,3, 238,24, 238,85, 26,85, -44,56], 5)
		_shape(GRIP, 45, [81,8, 94,-14, 193,-13, 209,16, 205,28, 79,28], 3)
		_box(STEEL, 46, 97,191, -17,-9, 0,2)
		# Trigger bow and curved trigger blade.
		_shape(GRIP,17,[-30,6, -4,-36, 60,-36, 90,8, 81,9, 56,-28, 0,-28, -20,8],2)
		_shape(STEEL,9,[26,7, 16,-8, 20,-19, 31,-23, 23,-11, 37,7],1)
		_box(GRIP, 44, -12,242, 48,93, 0,5)
		_box(STEEL, 30, 16,232, 90,99, 0,3)
		_tube(GRIP,-38,10,69.56,17.7)
		_plate(VOID,2,99,179,62,83,4,22)
		_plate(EDGE,2,103,173,65,81,3,22.7)
		_box(GRIP,1.5,157,164,65,81,23.3)
		_selector(21.5,2,34)
		_stamp(21.6,140,33,INK,1)
		for s: float in SIDES:
			_pin(22*s, 25,71)
			_pin(22*s, 215,71)
			_pin(22.5*s,116,1)
			_pin(22.5*s,175,1)
		_scope()
		_shape(MARINE, 39, [222,20, 506,20, 586,51, 586,88, 227,88], 5)
		_shape(CERAMIC,41,[233,24, 480,24, 551,46, 553,57, 232,57],3)
		_rail(258,440,12,true)
		_side_rail(365,9,69.561,24)
		_vents(247,5,52,39,20.5,39,5.6,MARINE)
		_vents(250,2,51,71,19.5,38,5,STEEL)
		_vents(467,2,49,71,19.5,36,5,STEEL)
		_tube(STEEL,557,887,69.561,13.3,11.4)
		_tube(GRIP,571,609,69.561,16)
		_tube(EDGE,605,610,69.561,17)
		_tube(GRIP,850,886,69.561,14)
		_tube(EDGE,874,880,69.561,15)
		_brake(949.246,69.561,16,4)

	func jackal() -> void:
		# Short folded stock on the left. The two bars end at the forward
		# catch, well behind the grip and rail stations on the shroud.
		_shape(GRIP, 46, [-58,39, -41,32, 100,29, 229,49, 233,86, -57,89], 5)
		_shape(STEEL, 47, [-52,36, 97,32, 122,45, 119,67, -53,67], 3)
		_shape(STEEL, 44, [-55,71, 227,71, 230,102, 209,112, -42,112, -55,96], 4)
		_shape(STEEL, 48, [105,24, 117,12, 198,10, 224,39, 219,67, 110,67], 4)
		_shape(GRIP, 50, [112,26, 115,12, 204,7, 211,25], 2)
		_box(RUBBER, 24, 96,111, 10,44,0,3)
		_grip(CLAY,11,94,-75)
		_rail(-39,211,120)
		_action(161,88.5,22,60,116.7,1)
		_selector(23.5,7,51)
		_stamp(24.1,142,38,INK,2)
		_round(STEEL,Vector3(-24,-45,33),Vector3(-24,-45,100),10)
		_disc(GRIP,-35,-20,-45,63,16)
		_round(GRIP,Vector3(-31,-45,71),Vector3(-31,213,102),6.5)
		_round(GRIP,Vector3(-31,-45,52),Vector3(-31,209,39),6.5)
		_shape(RUBBER, 14, [196,32, 217,25, 230,30, 228,104, 213,111, 197,107], 3,-30)
		_box(GRIP,11,194,208,33,107,-27,2)
		_pin(-37,211,48)
		_pin(-37,211,95)
		_pin(-35,-45,63,6)
		for s: float in SIDES:
			_pin(23.5*s,-20,50)
			_pin(23.5*s,83,51)
			_pin(24*s,204,42)
			_plate(GRIP,1.8,-33,21,83,92,3,22*s)
		_box(RUBBER, 49,214,242,41,114,0,5)
		# Stained two-piece furniture with a thumb groove. The gap exposes
		# the slim return tube between the front band and sight tower.
		_shape(CLAY, 44,[237,44, 269,36, 411,36, 439,44, 450,71, 433,83, 237,80],8)
		_shape(CLAY, 38,[243,85, 414,85, 420,98, 403,110, 252,110, 243,101],6)
		_rail(263,395,33,true)
		_side_rail(328,9,76.056,26)
		for s: float in SIDES:
			_plate(UMBER, 1.5, 252,319, 57,71, 6.3, 22*s)
			_plate(CLAY, 1.4, 260,309, 59,64, 1, 22.8*s)
			_pin(22*s,426,65)
		_box(STEEL,42,430,451,43,93,0,6)
		_tube(STEEL,438,601,76.056,12)
		_tube(GRIP,448,465,76.056,15)
		_tube(STEEL,392,503,100,8.5)
		_tube(GRIP,414,445,100,11)
		_shape(STEEL,23,[490,68, 520,68, 519,88, 506,109, 490,109],3)
		_tube(STEEL,555,584,76.056,15)
		_irons(-15,571,120,84)
		_pin(9,570,95,3)
		_tube(EDGE,573,579,76.056,15.7)
		_brake(660.798,76.056,17,4)

	func swift() -> void:
		# Collapsible double rail and swept heel on a high, short receiver.
		_pad(-195,110,-7,37)
		_shape(MARINE,37,[-176,-5, -150,11, -142,57, -121,84, -138,111, -176,109],4)
		for s: float in SIDES:
			_round(STEEL,Vector3(s*20,-173,89),Vector3(s*20,59,89),5.3)
			_box(GRIP,8,-165,-146,79,99,20*s,2)
			_pin(24*s,-156,89)
			_pin(18.5*s,-162,30)
		_shape(MARINE, 45, [-86,73, -63,52, 92,46, 195,61, 193,115, 159,129, -70,129, -86,113],5)
		_shape(STORM, 48, [-62,65, -21,32, 102,30, 146,56, 135,80, -49,80],4)
		_shape(STEEL, 43, [-69,98, 203,98, 210,124, 181,128, -66,128],4)
		_box(GRIP,49,-79,-60,69,129,0,4)
		_shape(MARINE, 49, [95,24, 117,11, 171,17, 193,71, 99,71],4)
		_shape(RUBBER,51,[104,25, 112,11, 174,16, 176,32],3)
		_grip(STORM,7,89,-84)
		_selector(24, 7,55)
		_action(104,116,22.5,65,220.8,-1)
		_stamp(24.5,121,43,RED,1)
		for s: float in SIDES:
			_pin(24*s,-24,55)
			_pin(24*s,81,57)
			_pin(24.5*s,-68,105)
			_plate(GRIP,2,-53,31,105,117,4,22.5*s)
			for i in 6:
				_box(EDGE,1.5,-45+i*11,-40+i*11,108,114,23.5*s)
		_shape(SLATE, 42, [180,73, 330,73, 356,84, 356,115, 332,128, 184,128],4)
		_box(RUBBER, 45, 183,202, 70,129,0,4)
		_box(GRIP, 39, 340,358, 66,123,0,4)
		_side_rail(264,8,92.856,26)
		_vents(239,4,26,115,21,18,4,ICE)
		_vents(211,2,26,91,21,18,5,MARINE)
		_rail(-60,178,136)
		_rail(212,333,65,true)
		_irons(-35,311,136,124)
		_tube(STEEL,349,362,92.856,16)
		_tube(GRIP,359,430,92.856,21)
		_tube(STEEL,361,376,92.856,21.7)
		_tube(STEEL,418,428,92.856,21.7)
		_sleeve(STEEL,428,435.411,92.856,20.5,8.5)
		_tube(VOID,430,431,92.856,9)

	func vortex() -> void:
		# A compact open stock. The two web members meet at the hinge and
		# carry the native MP shoulder pad without crossing the rear wrist.
		_pad(-195,105,-3,38)
		_shape(SMOKE,36,[-177,0, -153,5, -142,70, -151,105, -177,104],4)
		_shape(GRIP,29,[-164,5, -144,6, -59,63, -65,78, -158,25],3)
		_shape(SMOKE,38,[-168,74, -72,68, -59,104, -72,115, -155,106, -168,99],4)
		_shape(PORCELAIN,40,[-163,93, -90,87, -77,101, -81,114, -149,110],3)
		for s: float in SIDES:
			_pin(18*s,-163,19)
			_plate(GRIP,1.7,-138,-90,96,104,3,20*s)
			_box(EMBER,1,-126,-108,98,102,21*s)
			_disc(VOID,17*s,20*s,-162,64,7)
		# Swept lower housing and deep magazine funnel. The angle changes
		# just before the MP magazine starts to curl toward the muzzle.
		_grip(RUBBER,8,88,-84)
		_shape(MARINE,43,[-74,61, -29,31, 110,31, 185,55, 209,109, -64,110],5)
		_shape(GRIP,49,[-53,54, -17,29, 106,29, 125,48, 96,67, -24,67],4)
		_shape(SMOKE,48,[92,19, 110,-39, 176,-30, 216,64, 210,88, 129,88],5)
		_shape(PORCELAIN,50,[91,22, 106,-23, 176,-18, 210,64, 192,82, 134,82],4)
		_shape(RUBBER,51,[101,-12, 108,-41, 177,-34, 184,-14, 171,-20, 118,-24],2)
		_selector(24.5,7,49)
		for s: float in SIDES:
			_shape(GRIP,1.8,[110,9, 131,-8, 168,-4, 190,54, 182,67, 154,67],0.6,25*s)
			for i in 4:
				var y := 127 + 8*i
				var z := 9 + 14*i
				_shape(SMOKE,1.5,[y,z, y+37,z+3, y+40,z+10, y+6,z+8],0,26*s)
			_shape(EMBER,1.6,[128,-5, 166,-2, 169,5, 122,2],0,26*s)
			_pin(25*s,185,68,3)
			_pin(24.5*s,78,47)
			_pin(24.5*s,-21,50)
		# Keep a shoulder between the upper shell and inset spine. Equal
		# widths on these two overlapping panels caused flicker when rotated.
		_shape(PORCELAIN,46,[-70,80, -48,64, 88,64, 122,79, 220,79, 243,99, 212,125, -66,125],5)
		_shape(GRIP,41,[-72,96, 225,96, 257,115, 233,128, -62,128],3)
		_shape(SMOKE,47,[-65,98, 221,98, 233,111, 222,127, -59,127],2)
		_box(RUBBER,48,-77,-58,64,119,0,4)
		_action(104,116,23.5,65,220.8,-1)
		for s: float in SIDES:
			_disc(GRIP,23*s,27*s,-62,87,14,12)
			_pin(27*s,-62,87,6)
			_plate(STEEL,1.5,-37,40,105,117,4,23.5*s)
			_box(EDGE,1.5,-30,5,108,113,24.4*s)
			for i in 3:
				var y := -27+i*14
				_shape(EMBER if i==2 else MARINE,1.3,[y,72, y+8,72, y+20,91, y+12,91],0,23*s)
			_plate(GRIP,1.6,37,86,75,91,4,23*s)
			_pin(23*s,112,89,3)
			_pin(23.5*s,146,109,2.8)
		_stamp(24,46,78,EMBER,1)
		_shape(RUBBER,42,[199,72, 350,72, 379,88, 360,121, 339,128, 220,128, 195,100],4)
		_shape(PORCELAIN,44,[235,74, 346,74, 372,88, 352,119, 331,128, 246,128, 221,91],4)
		_rail(-57,189,136)
		_rail(210,335,65,true)
		_irons(-35,308,136,124)
		_side_rail(264,8,92.856,26)
		for s: float in SIDES:
			for i in 5:
				var y := 247+i*18
				_shape(MARINE,1.6,[y,109, y+11,109, y+19,122, y+8,122],0,22*s)
			_pin(22*s,248,87)
			_pin(22*s,352,92,3.5)
		_tube(RUBBER,358,391,92.856,20)
		_tube(EMBER,373,379,92.856,20.6)
		_tube(STEEL,388,403,92.856,14)
		_brake(435.411,92.856,16,2)

	func falcon() -> void:
		# Free-standing precision stock with twin sliders, a sloping toe
		# and a padded comb under the optional SVD riser (-192,95).
		_pad(-347,73,-71,43)
		_shape(KHAKI,40,[-327,-68, -299,-63, -266,37, -294,72, -327,71],4)
		_shape(DUNE,43,[-306,-58, -273,-55, -109,18, -93,67, -290,69],6)
		_shape(SIENNA,44,[-292,-35, -249,-27, -151,18, -177,38, -282,29],4)
		_shape(RUBBER,45,[-282,-25, -254,-19, -176,17, -185,26, -274,19],3)
		for z: float in [36.0,69.0]:
			_tube(STEEL,-150,-49,z,11)
			_tube(GRIP,-132,-120,z,13)
		_shape(KHAKI,46,[-295,43, -110,43, -97,60, -115,84, -269,84, -295,67],4)
		_shape(GRIP,47,[-287,67, -112,67, -105,81, -126,95, -266,95],4)
		_box(KHAKI,48,-82,-51,25,91,0,5)
		for s: float in SIDES:
			_plate(SIENNA,1.5,-255,-158,50,61,4,23*s)
			for i in 7:
				var y := -243+i*12
				_box(DUNE,1.5,y,y+2,52,58,23.9*s)
			_disc(GRIP,19*s,24*s,-302,-38,11)
			_pin(24*s,-302,-38,6)
			_pin(23*s,-130,53,5)
			_pin(24*s,-66,73)
			_pin(24*s,-66,40)
		_grip(GRIP,12,126,-72)
		_shape(KHAKI,48,[-59,37, 116,31, 156,39, 316,39, 336,68, 311,98, -61,98],5)
		_shape(DUNE,50,[-57,42, -20,30, 123,30, 148,45, 134,62, -50,62],3)
		_shape(SIENNA,50,[137,31, 154,13, 281,19, 304,55, 288,64, 137,64],3)
		_shape(KHAKI,52,[145,32, 165,17, 272,22, 296,54, 280,61, 145,61],3)
		_shape(DUNE,54,[147,32, 155,17, 279,22, 286,34, 161,29],2)
		_shape(DUNE,49,[-61,64, 318,64, 330,80, 308,102, -44,102, -61,92],3)
		_action(272,77.4,24.5,80,180.3,1)
		_selector(25,7,48)
		for s: float in SIDES:
			_plate(SIENNA,1.4,-30,86,78,88,4,24.5*s)
			_box(KHAKI,1.4,-21,78,82,86,25.3*s)
			_plate(GRIP,1.8,188,242,36,54,3,26*s)
			_pin(25*s,-27,49,3.6)
			_pin(25*s,106,46)
			_pin(26*s,260,45,3.6)
			for i in 3:
				var y := 148+i*10
				_shape(SIENNA,1.6,[y,54, y+5,54, y+13,35, y+8,35],0,26*s)
		_stamp(27,196,39,DUNE,3)
		# Slotted two-piece shroud with an interrupted lower rail. Keep the
		# forward grip and the side lamp on separate mounting faces.
		_box(GRIP,47,308,336,44,103,0,5)
		_shape(KHAKI,39,[330,57, 744,57, 800,75, 765,102, 330,102],5)
		_shape(DUNE,41,[332,59, 718,59, 780,79, 759,101, 332,101],3)
		_rail(-39,325,110)
		_rail(670,748,110)
		_rail(336,470,49,true)
		_side_rail(506,10,74.05,24)
		_vents(346,4,37,72,20.5,26,5.5,KHAKI)
		_vents(346,7,37,91,20.5,26,4,SIENNA)
		for s: float in SIDES:
			for i in 4:
				var y := 619+i*33
				_shape(SIENNA,1.6,[y,71, y+22,71, y+34,95, y+12,95],0,20.5*s)
				_shape(VOID,1.6,[y+4,74, y+20,74, y+29,92, y+13,92],0,21.3*s)
			_pin(23.5*s,322,63)
			_pin(23.5*s,322,89)
			_pin(20.5*s,495,73,3)
			_pin(20.5*s,754,85,3)
		# Folded back-up sights clear the optics and the native SVD bore.
		_shape(GRIP,26,[-36,107, 13,107, 22,117, 1,125, -31,125],2)
		_shape(GRIP,24,[676,107, 736,107, 744,121, 700,121],2)
		for s: float in SIDES:
			_pin(13*s,-21,117,4)
			_pin(12*s,728,115,3)
		_tube(GRIP,766,823,74.05,18)
		_tube(KHAKI,788,806,74.05,19)
		_tube(STEEL,813,1095,74.05,13.4,11.8)
		_tube(EDGE,822,830,74.05,14.5)
		_tube(GRIP,1004,1030,74.05,15)
		_tube(GRIP,1078,1099,74.05,15)
		_tube(DUNE,1081,1087,74.05,15.6)
		_brake(1164.68,74.05,18,5)

	# The weapon already animates its own belt during play.
	func _drum(coat: Color, show_belt := true) -> void:
		_tube(coat,171,287,-90,96)
		_tube(RUBBER,167,178,-90,99)
		_tube(RUBBER,282,293,-90,99)
		_tube(GRIP,165,170,-90,80)
		_tube(GRIP,291,295,-90,80)
		_tube(STEEL,160,298,-90,23)
		_tube(RUBBER,158,300,-90,15)
		_box(GRIP,18,181,278,-87,-12,-93,4)
		for i in 5:
			_tube(STEEL,184+i*20,190+i*20,-90,97)
		if not show_belt:return
		for i in 14:
			var t := float(i)/13.0
			var angle := minf(t*1.8,1.0)*PI*0.5
			var x := -29 - 72*sin(angle)
			var z := 45 + 72*cos(angle) - 154*maxf(0.0,t-0.55)
			_round(BRASS,Vector3(x,186,z),Vector3(x,232,z),5.7,8)
			_round(COPPER,Vector3(x,232,z),Vector3(x,251,z),4.4,8,1.3)
			_round(GRIP,Vector3(x,198,z),Vector3(x,213,z),6.5,8)

	func magazine(key: String, show_belt := true) -> void:
		match key:
			"warden","atlas":
				_drum(PINE if key=="warden" else TAUPE,show_belt)
			"jackal":
				_shape(STEEL,35,[118,26, 121,-33, 138,-97, 180,-161, 214,-192, 271,-136, 225,-92, 201,-33, 198,26],4)
				_shape(RUBBER,38,[205,-189, 214,-199, 277,-138, 268,-129],2)
				for s: float in SIDES:
					for i in 3:
						var f := 130+i*21
						_shape(GRIP,1.9,[f,0, f+3,-34, f+19,-93, f+60,-150+i*12, f+83,-174+i*14, f+91,-167+i*14, f+69,-144+i*12, f+29,-88, f+13,-30, f+11,0],0,17.5*s)
			"swift","vector":
				_box(Color("43625d") if key=="swift" else EMBER,34,123,180,-77,-67,0,1)
				_shape(GRIP,29,[112,24, 115,-66, 133,-120, 161,-172, 211,-146, 177,-80, 168,-36, 167,25],3)
				_shape(RUBBER,33,[155,-167, 161,-179, 216,-150, 208,-138],2)
				for s: float in SIDES:
					_shape(STEEL,1.5,[125,-1, 127,-59, 141,-110, 167,-157, 176,-153, 152,-106, 137,-54, 135,-1],0,14.5*s)
					for i in 4:
						_disc(VOID,14*s,15.5*s,154+i*i*2,-25-i*29,2.8)
			"kestrel":
				_shape(GRIP, 33, [122,27, 125,-41, 137,-99, 164,-156, 183,-181, 249,-144, 215,-101, 201,-46, 199,27], 3)
				_shape(RUBBER, 37, [176,-177, 185,-188, 254,-149, 249,-138], 2)
				for s: float in SIDES:
					for i in 4:
						var a := 136 + i*15
						_shape(STEEL, 1.8, [a,0, a+3,-44, a+14,-92, a+49,-156+i*7, a+56,-152+i*7, a+21,-90, a+11,-44, a+9,0], 0, 16.5*s)
			"lynx":
				_box(STEEL, 28, 86,128, -155,2, 0,2.5)
				_box(RUBBER, 32, 82,132, -163,-151, 0,2)
				for s: float in SIDES:
					_plate(GRIP, 1.2, 92,103, -141,-23, 3, 14*s)
					for i in 5:
						_disc(VOID, 14*s,15*s, 117,-130+i*22, 2.4, 8)
			"argus","falcon":
				_box(Color("6f3933") if key=="argus" else OCHRE,40,159,271,-61,-51,0,1)
				_shape(GRIP, 36, [155,38, 161,-88, 271,-77, 269,38], 3)
				_shape(RUBBER, 40, [156,-94, 275,-82, 275,-71, 156,-83], 2)
				for s: float in SIDES:
					for i in 5:
						var y := 171 + i*18
						_plate(STEEL, 1.6, y,y+10, -74+i*2,8, 3.5, 18*s)
