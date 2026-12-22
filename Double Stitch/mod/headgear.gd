extends RefCounted
## Low-poly accessories for the nine police shells, in two sets of nine.
## Built at registration. The caller binds every vertex to the shell's head bone.

const ACCENT := 0
const RUBBER := 1
const METAL := 2
const GLASS := 3
const TAPE := 4
const LABELS := ["custom2", "guard_rubber", "guard_metal", "guard_glass", "guard_tape"]
const COLORS := ["c88b38", "212428", "565b5c", "314e59", "d7d5ba"]
const SIDE_X := [154, 133, 130, 127, 141, 141, 138, 149, 135]
const BACK_Z := [-149, -149, -151, -150, -161, -143, -143, -146, -146]
const FWD := Vector3.BACK # Model +Z points towards the face.
var _shell: int
var _tools: Array[SurfaceTool] = []
var _used: Array[bool] = []

func build(index: int) -> ArrayMesh:
	_shell = index % 9
	_tools.clear()
	_used.clear()
	for i in LABELS.size():
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools.append(tool)
		_used.append(false)
	match index:
		0: # Vityaz Dispatch
			_earcup(1, true)
			_battery(false)
		1: # Vityaz Roadblock
			_goggles(true, false)
		2: # Sfera Survey
			_headlamp(false)
			_battery(true)
		3: # STSh Relay
			_receiver(-1, true)
			_battery(false)
		4: # Kolpak Observer
			_recorder(1)
			_battery(true)
		5: # Titan Beacon
			_torch(-1, false)
			_torch(1, false)
		6: # Titan Perimeter
			_goggles(false, false)
		7: # Maska Control
			_earcup(1, false)
			_earcup(-1, false)
			_battery(true)
			_aerial(Vector3(32, 132, -156), 102, 0.18)
		8: # Maska Patrol
			_brow_camera()
		9: # Vityaz Night Watch
			_torch(1, true)
			_battery(true)
		10: # Vityaz Rescue
			_headlamp(true)
		11: # Sfera Operator
			_earcup(-1, true)
			_receiver(1, false)
		12: # STSh Driver
			_goggles(false, true)
		13: # Kolpak Signal
			_receiver(-1, false)
			_battery(true)
			_aerial(Vector3(-35, 132, -169), 132, -0.21)
			_aerial(Vector3(35, 132, -169), 94, 0.21)
		14: # Titan Witness
			_recorder(-1)
			_marker(1)
		15: # Titan Range
			_earcup(1, false)
			_earcup(-1, true)
		16: # Maska Search
			_torch(-1, true)
			_receiver(1, true)
		17: # Maska Summit
			_goggles(true, true)
	var result := ArrayMesh.new()
	for i in LABELS.size():
		if not _used[i]:
			continue
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(COLORS[i])
		mat.metallic = 0.56 if i == METAL else 0.0
		mat.roughness = [0.66, 0.84, 0.42, 0.18, 0.45][i]
		if i == GLASS and index in [12, 17]:
			mat.albedo_color = Color("805029")
		_tools[i].set_material(mat)
		_tools[i].index()
		_tools[i].commit(result)
		result.surface_set_name(result.get_surface_count() - 1, LABELS[i])
	return result

# Dimensions are millimetres from a common helmet datum. Some imports use
# the rig origin, some the neck, and the soft shells face the other way.
func _model(v: Vector3) -> Vector3:
	if _shell in [2, 3]:
		return Vector3(-v.x, v.y, -v.z) * 0.001
	if _shell in [7, 8]:
		return v * 0.001
	return (v + Vector3(0, 1700, 0)) * 0.001

func _face(id: int, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (_model(b) - _model(a)).cross(_model(c) - _model(a)).normalized()
	var axis := normal.abs().max_axis_index()
	var st := _tools[id]
	_used[id] = true
	# Godot front faces wind clockwise.
	for v: Vector3 in [a, c, b]:
		st.set_normal(normal)
		st.set_uv(Vector2(v[(axis + 1) % 3], v[(axis + 2) % 3]) * 0.01)
		st.add_vertex(_model(v))

func _prism(id: int, center: Vector3, basis: Basis, contour: PackedVector2Array, depth: float) -> void:
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	for v in contour:
		low.append(center + basis * Vector3(v.x, v.y, -depth * 0.5))
		high.append(center + basis * Vector3(v.x, v.y, depth * 0.5))
	for i in low.size():
		var j := (i + 1) % low.size()
		_face(id, low[i], low[j], high[j])
		_face(id, low[i], high[j], high[i])
		if i >= 2:
			_face(id, high[0], high[i-1], high[i])
			_face(id, low[0], low[i], low[i-1])

func _case(id: int, center: Vector3, size: Vector3, cut: float = 0, basis: Basis = Basis.IDENTITY) -> void:
	var x := size.x * 0.5
	var y := size.y * 0.5
	var r := minf(cut, minf(x, y) * 0.97)
	var loop := PackedVector2Array()
	for corner in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
		if r == 0:
			loop.append(corner * Vector2(x, y))
		else:
			var a: Vector2 = corner * Vector2(x, y-r)
			var b: Vector2 = corner * Vector2(x-r, y)
			var flip: bool = corner.x != corner.y
			loop.append(b if flip else a)
			loop.append(a if flip else b)
	_prism(id, center, basis, loop, size.z)

func _rod(id: int, start: Vector3, end: Vector3, radius: float, steps: int = 8) -> void:
	var dir := (end - start).normalized()
	var u := (Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.UP).cross(dir).normalized()
	var basis := Basis(u, dir.cross(u), dir)
	var circle := PackedVector2Array()
	for j in steps:
		circle.append(Vector2.from_angle(TAU * j / steps) * radius)
	_prism(id, (start + end) * 0.5, basis, circle, start.distance_to(end))

# A thick elastic band fitted to the forehead and terminated in side clips.
func _band(raised: bool) -> void:
	var h := 180.0 if raised else 98.0
	for s in [-1, 1]:
		var points: Array[Vector3]
		if raised:
			points = [Vector3(81*s,h,117), Vector3(114*s,h-3,68), Vector3(127*s,h-7,4), Vector3(121*s,h-10,-57)]
		else:
			# Clear the forward pair of metal hinge studs on the Titan.
			var reach := 145 if _shell == 6 else 134
			points = [Vector3(75*s,h,97), Vector3(111*s,h,67), Vector3(reach*s,h+1,24), Vector3((reach-5)*s,h+2,-19)]
		for k in points.size()-1:
			var p := points[k]
			var q := points[k+1]
			var tangent := (q - p).normalized()
			var out := tangent.cross(Vector3.UP).normalized()
			var band_basis := Basis(tangent, out.cross(tangent), out)
			_case(RUBBER, (p+q)*0.5, Vector3(p.distance_to(q)+2, 22, 9), 0, band_basis)
			_case(ACCENT, (p+q)*0.5, Vector3(p.distance_to(q)+2, 9, 11), 0, band_basis)
		var side := Basis(Vector3.UP, s*PI*0.5)
		# Terminate the strap in a bolted clip that reaches the shell.
		var anchor := points[3]
		_case(RUBBER, anchor - side.z * 6, Vector3(27, 32, 32), 4, side)
		_case(METAL, anchor + side.z * 10, Vector3(20, 22, 5), 4, side)
		_rod(ACCENT, anchor + side.z * 12, anchor + side.z * 15, 7, 6)

func _goggles(raised: bool, vents: bool) -> void:
	_band(raised)
	var h := 180.0 if raised else 98.0
	var z := 136.0 if raised else 108.0
	var w := 48.0 if raised else 43.0
	_case(RUBBER, Vector3(0, h+6, z+16), Vector3(36, 24, 24), 6)
	_case(ACCENT, Vector3(0, h+8, z+28), Vector3(19, 12, 4), 2)
	for s in [-1, 1]:
		var b := Basis(Vector3.UP, s * 0.32)
		var p := Vector3(s*w, h, z)
		var width := 2*w - 6
		_case(RUBBER, p, Vector3(width+6, 54, 30), 13, b)
		_case(ACCENT, p+b.z*15, Vector3(width+3, 51, 6), 12, b)
		_case(RUBBER, p+b.z*19, Vector3(width-4, 44, 5), 10, b)
		_case(GLASS, p+b.z*22, Vector3(width-10, 38, 4), 8, b)
		# A small specular break on each pane, offset from the centreline.
		_case(TAPE, p+b*Vector3(-15, 12, 24), Vector3(18, 2, 1.5), 0, b)
		if vents:
			for k in [-1, 0, 1]:
				_case(METAL, p+b*Vector3(14*k, 27, 5), Vector3(9, 4, 15), 1, b)

func _earcup(s: int, boom: bool) -> void:
	var b := Basis(Vector3.UP, s*PI*0.5)
	var x := 123.0 if _shell == 2 else 136.0
	if _shell == 6:
		x = 130
	var p := Vector3(s*x, 64, -6)
	_case(RUBBER, p, Vector3(77, 91, 39), 22, b)
	_case(ACCENT, p+b.z*19, Vector3(74, 84, 10), 20, b)
	_case(METAL, p+b.z*27, Vector3(66, 73, 12), 16, b)
	_case(RUBBER, p+b.z*34, Vector3(50, 57, 6), 13, b)
	for j in [-1, 0, 1]:
		_case(ACCENT, p+b*Vector3(0, j*10, 37), Vector3(30, 4, 3), 1, b)
	# Two-point wire yoke with a clamp behind the visor hinge.
	var clamp_point := Vector3(s*(x-4), 123, -27)
	_case(RUBBER, clamp_point, Vector3(35, 33, 34), 5, b)
	for j in [-1, 1]:
		var hinge := p + b * Vector3(j*31, 3, 27)
		var top := hinge + Vector3(0, 30, -7)
		_rod(METAL, hinge, top, 3)
		_rod(METAL, top, clamp_point, 3)
		_rod(ACCENT, hinge-b.z*5, hinge+b.z*6, 6)
	if boom:
		var socket := p + Vector3(s*20, -16, 32)
		var a := Vector3(s*(x+12), 22, 78)
		var tip := Vector3(s*44, 19, 138)
		_rod(RUBBER, socket, socket+b.z*10, 10)
		_rod(METAL, socket, a, 4)
		_rod(METAL, a, tip, 4)
		_rod(ACCENT, tip, tip-b.z*10, 8)
		_rod(RUBBER, tip-b.z*9, tip-b.z*38, 12)

func _battery(large: bool) -> void:
	var p := Vector3(0, 109, BACK_Z[_shell])
	var w := 103.0 if large else 79.0
	_case(RUBBER, p, Vector3(w, 56, 33), 8)
	_case(METAL, p-FWD*19, Vector3(w-8, 44, 9), 6)
	for s in [-1, 1]:
		_case(ACCENT, p+Vector3(s*(w*0.5-16), 0, -12), Vector3(12, 59, 28), 2)
	_case(RUBBER, p-FWD*24, Vector3(29, 24, 4), 3)
	_case(TAPE, p+Vector3(0, 3, -26), Vector3(20, 8, 2))

func _aerial(p: Vector3, height: float, lean: float) -> void:
	var axis := Vector3(lean, 1, -0.16).normalized()
	_rod(METAL, p, p+axis*16, 10)
	_rod(ACCENT, p+axis*15, p+axis*25, 8)
	_rod(RUBBER, p+axis*24, p+axis*height, 4.5)
	_rod(ACCENT, p+axis*(height-8), p+axis*height, 5.5)

func _receiver(s: int, aerial: bool) -> void:
	var b := Basis(Vector3.UP, s*PI*0.5)
	var p := Vector3(s*(SIDE_X[_shell]-9), 102, -51)
	_case(RUBBER, p, Vector3(67, 80, 38), 9, b)
	_case(ACCENT, p+b.z*19, Vector3(61, 72, 7), 7, b)
	_case(METAL, p+b.z*25, Vector3(51, 63, 8), 6, b)
	for j in 4:
		_case(RUBBER, p+b*Vector3(0, -21+7*j, 29), Vector3(35, 4, 3), 1, b)
	_case(RUBBER, p+b*Vector3(0, 15, 29), Vector3(42, 18, 4), 2, b)
	_case(ACCENT, p+b*Vector3(0, 15, 31), Vector3(34, 10, 2), 1, b)
	var switch_pos := p + Vector3(s*11, 38, 15)
	_rod(METAL, switch_pos, switch_pos+Vector3.UP*12, 8)
	if aerial:
		_aerial(p+Vector3(s*9, 38, -14), 138, s*0.08)

func _marker(s: int) -> void:
	var p := Vector3(s*(SIDE_X[_shell]-2), 93, -5 if _shell == 5 else -14)
	var b := Basis(Vector3.UP, s*PI*0.5)
	_case(RUBBER, p, Vector3(79, 51, 32), 7, b)
	_case(ACCENT, p+b.z*17, Vector3(71, 45, 6), 6, b)
	for i in [-1, 1]:
		_case(TAPE, p+b*Vector3(i*11, 0, 20), Vector3(10, 31, 2), 1, b)

func _rail(s: int) -> Vector3:
	# Keep the bracket below each raised visor. The Kolpak hinge sits
	# farther aft and the Maska shield drops lower than the Titan's.
	var p := Vector3(s*SIDE_X[_shell], 109, -9)
	match _shell:
		4: p += Vector3(0, -25, -14)
		5: p += Vector3(0, -17, 0) # Place the front edge past the 6B6-2 stud.
		7: p += Vector3(0, -25, -7)
	var b := Basis(Vector3.UP, s*PI*0.5)
	_case(RUBBER, p-b.z*9, Vector3(80, 47, 45), 6, b)
	_case(ACCENT, p+b.z*9, Vector3(73, 52, 12), 5, b)
	for j in [-1, 1]:
		var bolt := p+Vector3(0, 0, j*31)
		_rod(METAL, bolt, bolt+b.z*17, 6, 6)
	return p + b.z*25

func _torch(s: int, large: bool) -> void:
	var p := _rail(s)
	var r := 21.0 if large else 15.0
	var length := 63.0 if large else 47.0
	_rod(RUBBER, p-FWD*length, p+FWD*length, r, 10)
	_rod(METAL, p-FWD*(length+3), p-FWD*(length-9), r+2, 10)
	for j in [-1, 1]:
		_rod(ACCENT, p+FWD*(j*21-6), p+FWD*(j*21+6), r+3, 10)
	var tip := p + FWD*length
	_rod(METAL, tip-FWD*11, tip+FWD*7, r+6, 10)
	_rod(RUBBER, tip+FWD*6, tip+FWD*10, r+4, 10)
	_rod(TAPE, tip+FWD*9, tip+FWD*11, r, 10)
	_rod(GLASS, tip+FWD*10, tip+FWD*12, r*0.54, 10)

func _lens(p: Vector3) -> void:
	_rod(RUBBER, p, p+FWD*14, 18, 10)
	_rod(METAL, p+FWD*13, p+FWD*17, 15, 10)
	_rod(GLASS, p+FWD*16, p+FWD*18, 12, 10)
	_rod(TAPE, p+Vector3(-4, 4, 17), p+Vector3(-4, 4, 19), 3, 6)

func _recorder(s: int) -> void:
	var p := _rail(s)
	_case(RUBBER, p, Vector3(42, 54, 84), 8)
	_case(ACCENT, p+FWD*29, Vector3(44, 57, 10), 9)
	_case(METAL, p-FWD*34, Vector3(45, 56, 11), 8)
	_lens(p+FWD*41)
	_case(METAL, p+Vector3(0, 27, 4), Vector3(23, 7, 19), 2)
	_case(ACCENT, p+Vector3(s*21, 0, -4), Vector3(4, 12, 27), 1)

func _brow_camera() -> void:
	var p := Vector3(0, 187, 135)
	_case(RUBBER, p, Vector3(101, 67, 43), 10)
	_case(ACCENT, p+FWD*22, Vector3(95, 59, 11), 8)
	_case(METAL, p+FWD*30, Vector3(87, 53, 7), 7)
	_lens(p+Vector3(-17, 0, 33))
	_case(RUBBER, p+Vector3(20, 4, 34), Vector3(26, 17, 4), 2)
	_case(ACCENT, p+Vector3(20, 4, 36), Vector3(19, 10, 3), 2)
	_rod(RUBBER, p+Vector3(24, 32, 8), p+Vector3(24, 41, 8), 10)
	_marker(-1)

func _headlamp(broad: bool) -> void:
	var p := Vector3(0, 184, 132)
	_case(RUBBER, p, Vector3(120, 54, 42), 8)
	_case(ACCENT, p+FWD*21, Vector3(114, 48, 10), 7)
	if broad:
		_case(METAL, p+FWD*28, Vector3(102, 36, 10), 5)
		_case(TAPE, p+FWD*34, Vector3(92, 28, 5), 4)
		for i in [-1, 0, 1]:
			_case(METAL, p+Vector3(24*i, 0, 37), Vector3(4, 28, 2))
		_marker(-1)
		_marker(1)
	else:
		for i in [-1, 0, 1]:
			var q := p + Vector3(i*35, 0, 25)
			_rod(RUBBER, q, q+FWD*11, 16)
			_rod(TAPE, q+FWD*10, q+FWD*13, 13)
			_rod(GLASS, q+FWD*12, q+FWD*14, 7)
