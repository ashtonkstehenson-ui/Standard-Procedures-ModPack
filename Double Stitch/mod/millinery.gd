extends RefCounted
## Six accessories, built once when the wardrobe is registered.
## Local design units are millimetres. X spans the temples, Y points
## towards the face, Z is height above the bottom of the hat.

const BODY := 0
const TRIM := 1
const INK := 2
const METAL := 3
const Z_AXIS := Vector3(0, 0, 1)
const Y_AXIS := Vector3(0, 1, 0)
var tools: Array[SurfaceTool] = []
var filled: Array[bool] = []

func build(index: int) -> ArrayMesh:
	tools.clear()
	filled.clear()
	for i in 4:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools.append(tool)
		filled.append(false)
	match index:
		0: _dock()
		1: _baseball(false)
		2: _angler()
		3: _newsboy()
		4: _trapper()
		5: _baseball(true)
	var result := ArrayMesh.new()
	for i in 4:
		if not filled[i]:
			continue
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(["863a2c", "eedcac", "211f22", "c39756"][i])
		mat.roughness = 0.88 if i != METAL else 0.38
		mat.metallic = 0.0 if i != METAL else 0.75
		tools[i].set_material(mat)
		tools[i].index()
		tools[i].commit(result)
		result.surface_set_name(result.get_surface_count() - 1, ["custom1", "custom2", "binding", "brass"][i])
	return result

# Accessory meshes use +Y up, +Z forward in bind space.
func _orient(p: Vector3) -> Vector3:
	return Vector3(-p.x, p.z, p.y)

func _point(p: Vector3) -> Vector3:
	return _orient(p) * 0.001 + Vector3(0, 1.835, -0.008)

# Emit clockwise faces in model coordinates. Planar UVs also allow
# patterned fabrics to continue across neighbouring low-poly panels.
func _face(id: int, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (c - a).cross(b - a)
	if normal.length_squared() < 0.00001:
		return
	normal = normal.normalized()
	var dominant := normal.abs().max_axis_index()
	var world_normal := _orient(normal)
	var tool := tools[id]
	filled[id] = true
	for p: Vector3 in [a, b, c]:
		var uv := Vector2(p.x, -p.z)
		if dominant == 0:
			uv.x = p.y
		elif dominant == 2:
			uv.y = p.y
		tool.set_uv(uv / 180.0)
		tool.set_normal(world_normal)
		tool.add_vertex(_point(p))

func _quad(id: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_face(id, a, b, c)
	_face(id, a, c, d)

# Join two equal-length open or closed curves.
func _strip(id: int, lower: PackedVector3Array, upper: PackedVector3Array) -> void:
	for i in range(lower.size() - 1):
		_quad(id, lower[i], lower[i + 1], upper[i + 1], upper[i])

# Profile [half width, half depth, height, forward offset, front lift, lateral offset].
func _at(profile: Array, angle: float) -> Vector3:
	var center_y: float = profile[3] if profile.size() > 3 else 0.0
	var lift: float = profile[4] if profile.size() > 4 else 0.0
	var center_x: float = profile[5] if profile.size() > 5 else 0.0
	return Vector3(center_x + sin(angle) * profile[0], center_y + cos(angle) * profile[1], profile[2] + cos(angle) * lift)

func _arc(profile: Array, count: int, first: float = 0.0, last: float = TAU) -> PackedVector3Array:
	var line := PackedVector3Array()
	for i in count + 1:
		line.append(_at(profile, lerpf(first, last, float(i) / count)))
	return line

func _lathe(id: int, profiles: Array, count: int = 20, first: float = 0.0, last: float = TAU) -> void:
	var prev := _arc(profiles[0], count, first, last)
	for i in range(1, profiles.size()):
		var line := _arc(profiles[i], count, first, last)
		_strip(id, prev, line)
		prev = line

# Disc perpendicular to an arbitrary facing direction, for snaps,
# enamel pins and punched holes.
func _disc(id: int, pos: Vector3, facing: Vector3, radius: float, depth: float, count: int = 8) -> void:
	var axis := facing.normalized()
	var u := axis.cross(Z_AXIS if absf(axis.z) < 0.95 else Y_AXIS).normalized()
	var v := u.cross(axis)
	var cap := pos + axis * depth
	for i in count:
		var a := TAU * i / count
		var b := TAU * (i + 1) / count
		var p := radius * (cos(a) * u + sin(a) * v)
		var q := radius * (cos(b) * u + sin(b) * v)
		_quad(id, pos + p, pos + q, cap + q, cap + p)
		_face(id, cap, cap + p, cap + q)

# Sew a rectangular strip into the curve of a band.
func _patch(id: int, profile: Array, angle: float, span: float, height: float) -> void:
	var line := _arc(profile, 4, angle - span, angle + span)
	var upper := PackedVector3Array()
	for p in line:
		upper.append(p + Z_AXIS * height)
	_strip(id, line, upper)


func _dock() -> void:
	# A slouched crown with a gathered top leaning towards the nape.
	_lathe(BODY, [
		[102, 123, 25], [103, 123, 51, -2], [94, 112, 78, -9, 2, -4],
		[74, 91, 99, -15, 4, -9], [39, 59, 114, -30, 2, -14], [0, 0, 116, -43, 0, -15]
	])
	# Vertical knitted welts on the folded cuff catch the key light.
	var first := true
	var prev: PackedVector3Array
	for dims in [[90, 107, -4], [108, 129, -5], [111, 132, 1], [111, 132, 10],
			[111, 132, 15], [110, 131, 35], [107, 128, 41], [97, 119, 40]]:
		var line := PackedVector3Array()
		for i in 73:
			var drop := 2.8 if i % 2 == 1 else 0.0
			line.append(_at([dims[0] - drop, dims[1] - drop, dims[2], 0, 6], TAU * i / 72.0))
		if not first:
			_strip(TRIM if dims[2] == 15 else BODY, prev, line)
		first = false
		prev = line
	_patch(TRIM, [112, 133, 3, 0, 6], 0.40, 0.137, 30)
	_patch(INK, [113, 134, 7, 0, 6], 0.40, 0.098, 22)
	_patch(TRIM, [114, 135, 13, 0, 6], 0.40, 0.068, 4)
	_patch(TRIM, [114, 135, 21, 0, 6], 0.40, 0.044, 3)

func _peak(backward: bool, short_peak: bool) -> void:
	var roots := PackedVector3Array()
	var tips := PackedVector3Array()
	var roots_top := PackedVector3Array()
	var tips_top := PackedVector3Array()
	var stitch_a := PackedVector3Array()
	var stitch_b := PackedVector3Array()
	var width := 79.0 if short_peak else 90.0
	var extra := 33.0 if short_peak else 83.0
	var turn := -1.0 if backward else 1.0
	for i in 17:
		var x := (i - 8.0) / 8.0
		var y0 := 116.0 * sqrt(1.0 - pow(width * x / 99.0, 2))
		var y1 := 120.0 + extra * pow(1.0 - pow(x, 4), 0.55) - 48.0 * x * x
		var arch := (3.0 if backward else 17.0) * x * x
		var mid := 2.0 if backward else 7.0
		var bend := -8.0 if short_peak else (2.0 if backward else -4.0)
		var a := Vector3(turn * width * x, turn * y0, mid - arch * 0.36)
		var b := Vector3(turn * width * x, turn * y1, mid + bend - arch)
		var thickness := 6.0 * Z_AXIS
		roots.append(a)
		tips.append(b)
		roots_top.append(a + thickness)
		tips_top.append(b + thickness)
		stitch_a.append(b.lerp(a, 0.09) + thickness + 1.2 * Z_AXIS)
		stitch_b.append(b.lerp(a, 0.12) + thickness + 1.2 * Z_AXIS)
	_strip(INK, roots, tips)
	_strip(TRIM, tips, tips_top)
	_strip(TRIM, tips_top, roots_top)
	_strip(BODY, stitch_a, stitch_b)
	_quad(TRIM, roots[0], tips[0], tips_top[0], roots_top[0])
	_quad(TRIM, roots[-1], roots_top[-1], tips_top[-1], tips[-1])

func _baseball(backward: bool) -> void:
	# Six panel cap. Leave the lower back open between the adjustment tabs.
	var turn := PI if backward else 0.0
	var base := [[90, 109, 1, 0, 4], [103, 124, 0, 0, 4],
		[104, 125, 7, 0, 4], [103, 125, 27, 0, 2], [101, 123, 41]]
	_lathe(BODY, base, 22, turn - PI + PI / 12, turn + PI - PI / 12)
	_lathe(BODY, [[101, 123, 41], [91, 112, 65, -3], [68, 85, 87, -5],
		[39, 50, 99, -7], [0, 0, 103, -8]], 24, turn, turn + TAU)
	# Close the two rear corners with a shallow arch and sew on the strap.
	var rear := turn + PI
	var arch := PackedVector3Array()
	var seam := PackedVector3Array()
	for i in 9:
		var x := (i - 4.0) / 4.0
		var a := rear + x * PI / 12
		var endpoint := _at(base[3], a)
		endpoint.z += (36.0 - endpoint.z) * sqrt(1.0 - x * x)
		arch.append(endpoint)
		# Follow the two flat crown panels exactly at the upper join.
		var side := rear + (PI / 12 if x > 0.0 else -PI / 12)
		seam.append(_at(base[4], rear).lerp(_at(base[4], side), absf(x)))
	_strip(BODY, arch, seam)
	_lathe(TRIM, [[89, 105, -1], [105, 126, -1], [105, 126, 13], [89, 105, 13]],
		8, rear - 0.34, rear + 0.34)
	for i in 6:
		var a := rear + (i - 2.5) * 0.079
		_disc(INK, _at([105, 126, 6], a), Vector3(sin(a), cos(a), 0), 2.3, 1.5, 6)
	_patch(BODY, [106, 127, -1], rear + 0.19, 0.06, 14)
	_peak(backward, false)
	for i in 6:
		var a := PI * (i + 0.5) / 3.0
		var dir := Vector3(sin(a), cos(a), 0.52).normalized()
		var pos := _at([91, 112, 63, -3], a)
		_disc(TRIM, pos, dir, 5.0, 2.6)
		_disc(INK, pos + dir * 2.5, dir, 2.8, 0.6)
	_disc(TRIM, Vector3(0, -8, 101), Z_AXIS, 10, 6, 12)
	# Raised double-chevron patch, with a different panel on the snapback.
	if backward:
		for side in [-1.0, 1.0]:
			_patch(TRIM, [105, 126, 12], side * 1.35, 0.38, 9)
			_patch(TRIM, [105, 126, 26], side * 1.35, 0.22, 5)
	else:
		for h in [23, 40]:
			for x in [-23, 0]:
				var a := _embroidery(x, h)
				var b := _embroidery(x + 23, h)
				var c := _embroidery(x + 23, h + 10)
				var d := _embroidery(x, h + 10)
				var inset := Y_AXIS * 5
				_quad(TRIM, a, b, c, d)
				_quad(TRIM, d, c, c - inset, d - inset)
				_quad(TRIM, b, a, a - inset, b - inset)
				if x < 0:
					_quad(TRIM, a, d, d - inset, a - inset)
				else:
					_quad(TRIM, c, b, b - inset, c - inset)

func _embroidery(x: float, height: float) -> Vector3:
	# Slope the raised stitch with the cap's front panels.
	var z := height + absf(x) * (9.0 / 23.0)
	var y := 127.0 - maxf(z - 29.0, 0.0) / 6.0 - maxf(z - 41.0, 0.0) * (5.0 / 12.0)
	return Vector3(x, y - 0.16 * absf(x), z)

func _angler() -> void:
	# Tapered canvas crown, bound brim with the front edge turned up.
	_lathe(BODY, [[104, 125, 0, 0, 8], [103, 124, 27], [94, 114, 77, -4],
		[89, 108, 92, -4], [72, 88, 95, -4], [0, 0, 93, -4]])
	_lathe(TRIM, [[105, 126, 8], [105, 126, 28], [101, 122, 30]])
	_lathe(BODY, [[88, 108, -2, 0, 6], [125, 144, -18, 0, 10], [155, 172, -31, 0, 21]])
	_lathe(TRIM, [[155, 172, -31, 0, 21], [157, 174, -28, 0, 21], [156, 173, -24, 0, 21],
		[148, 165, -21, 0, 19]])
	_lathe(BODY, [[148, 165, -21, 0, 19], [124, 143, -11, 0, 10], [98, 119, 6, 0, 6]])
	for a in [-1.64, -1.31, 1.31, 1.64]:
		var dir := Vector3(sin(a), cos(a), 0.18).normalized()
		var pos := _at([98, 118, 49, -2], a)
		_disc(METAL, pos, dir, 6.0, 3.5, 10)
		_disc(INK, pos + dir * 3.4, dir, 3.6, 0.5)
	for a in [0.5, 0.68]:
		_patch(BODY, [108, 129, 5], a, 0.05, 26)

func _newsboy() -> void:
	# Short bill, close-fitting band, eight pleated gores and a cloth button.
	_lathe(TRIM, [[89, 108, 0], [102, 123, -1, 0, 4], [103, 124, 28, 0, 4]], 24)
	_peak(false, true)
	var prev: PackedVector3Array
	var first := true
	for dims in [[95, 119, 20, 0, 2], [121, 144, 25, 13, -11],
			[120, 142, 47, 9, -16], [103, 123, 73, -3, -14], [70, 93, 93, -17, -8],
			[29, 40, 102, -23, -2], [0, 0, 104, -25, 0]]:
		var line := PackedVector3Array()
		for i in 33:
			var p := _at(dims, TAU * i / 32.0)
			if i % 4 == 2 and dims[0] > 0:
				p = p.move_toward(Vector3(0, -12, 56), 6)
			line.append(p)
		if not first:
			_strip(BODY, prev, line)
		first = false
		prev = line
	_disc(TRIM, Vector3(0, -25, 101), Z_AXIS, 11, 7, 10)
	_disc(METAL, Vector3(0, 156, 16), Y_AXIS, 5, 3)

func _trapper() -> void:
	# Quilted crown, a padded nape and two independent hanging ear flaps.
	_lathe(BODY, [[86, 105, 0, 0, 7], [109, 129, 0, 0, 7], [109, 129, 62, -2], [99, 118, 89, -5],
		[80, 99, 104, -5], [0, 0, 107, -5]])
	_lathe(TRIM, [[90, 104, -67], [111, 128, -71], [116, 131, -60], [114, 131, 18],
		[102, 121, 21]], 14, 1.52, TAU - 1.52)
	for side in [-1.0, 1.0]:
		var center: float = side * PI * 0.5
		var prev: PackedVector3Array
		var first := true
		for row in [[59, 76, -101, 0.23], [106, 127, -112, 0.24], [120, 141, -101, 0.33],
				[123, 146, -69, 0.42], [122, 144, 9, 0.49], [109, 128, 35, 0.42], [95, 112, 39, 0.37]]:
			var line := _arc([row[0], row[1], row[2]], 6, center - row[3], center + row[3])
			if not first:
				_strip(BODY if row[2] == 9 or row[2] == 35 else TRIM, prev, line)
				for i in [0, 6]:
					var inner := Vector3(-38 * side, 0, 0)
					if i == 0:
						_quad(TRIM, prev[i] + inner, prev[i], line[i], line[i] + inner)
					else:
						_quad(TRIM, prev[i], prev[i] + inner, line[i] + inner, line[i])
			prev = line
			first = false
		_disc(INK, Vector3(122 * side, 0, -51), Vector3.RIGHT * side, 15, 3)
		_disc(METAL, Vector3(124 * side, 0, -51), Vector3.RIGHT * side, 7, 4)
	# Folded fur panel above the brow, with a scalloped edge.
	var last: PackedVector3Array
	var start := true
	for row in [[91, 111, 11], [114, 136, 7], [121, 146, 17], [119, 141, 76], [109, 132, 89], [93, 115, 90]]:
		var line := _arc(row, 14, -1.11, 1.11)
		for i in line.size():
			var v := line[i]
			var t := absf(i - 7) / 7.0
			v.z -= t * t * (15.0 if row[2] > 40 else 7.0)
			v.y += 2.5 if i % 2 == 0 else -1.5
			line[i] = v
		if not start:
			_strip(TRIM, last, line)
			_quad(TRIM, last[0] - Y_AXIS * 39, last[0], line[0], line[0] - Y_AXIS * 39)
			_quad(TRIM, last[-1], last[-1] - Y_AXIS * 39, line[-1] - Y_AXIS * 39, line[-1])
		last = line
		start = false
	_disc(INK, Vector3(0, 142, 49), Y_AXIS, 19, 6, 6)
	_disc(METAL, Vector3(0, 148, 49), Y_AXIS, 12, 3, 6)
