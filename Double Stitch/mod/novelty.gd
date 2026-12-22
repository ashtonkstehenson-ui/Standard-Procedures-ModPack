extends RefCounted
## Comic props in the same head bind space as millinery.gd.
## The separate propeller turns around its own local Y axis.

const BODY := 0
const TRIM := 1
const DARK := 2
const LIGHT := 3
const GOLD := 4
const GLASS := 5
const JADE := 6
const GRASS := 7
const CHERRY := 8
const SUN := 9
const BIND_ORIGIN := Vector3(0, 1.835, -0.008)
const PIVOT_HEIGHT := 150.0
const LABELS := ["custom1", "custom2", "ink", "glint", "tangerine", "aqua_glass", "scales", "grass", "cherry", "sunshine"]
const COLORS := ["45bfb6", "c2e857", "28202b", "fff9e4", "f59935", "96eced", "256269", "39af52", "ed3731", "ffcb28"]
const Z := Vector3(0, 0, 1)
const Y := Vector3(0, 1, 0)
const X := Vector3(1, 0, 0)
var tools: Array[SurfaceTool] = []
var active: Array[bool] = []

var origin := BIND_ORIGIN

func _begin(offset: Vector3) -> void:
	origin = offset
	tools.clear()
	active.clear()
	for i in LABELS.size():
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools.append(tool)
		active.append(false)

func build(index: int) -> ArrayMesh:
	_begin(BIND_ORIGIN)
	match index:
		0: _bubble_trouble()
		1: _drain_brain()
		2: _catch()
		3: _whirlybird()
	return _finish()

func _finish() -> ArrayMesh:
	var result := ArrayMesh.new()
	for i in LABELS.size():
		if not active[i]: continue
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(COLORS[i])
		mat.roughness = 0.55
		if i == GLASS:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color.a = 0.37
			mat.roughness = 0.12
		tools[i].set_material(mat)
		tools[i].index()
		tools[i].commit(result)
		result.surface_set_name(result.get_surface_count() - 1, LABELS[i])
	return result

func _model(p: Vector3) -> Vector3:
	return Vector3(-p.x, p.z, p.y)

func _face(id: int, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 0.0001: return
	var axis := n.abs().max_axis_index()
	n = _model(n.normalized())
	var tool := tools[id]
	active[id] = true
	for p: Vector3 in [a,b,c]:
		tool.set_normal(n)
		tool.set_uv(Vector2(p[(axis + 1) % 3], p[(axis + 2) % 3]) / 180.0)
		tool.add_vertex(_model(p) * 0.001 + origin)

func _quad(id: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_face(id,a,b,c)
	_face(id,a,c,d)

# A succession of oval sections along an axis in mm.
# Each row holds position, width radius, optional depth radius and vertical shift.
func _form(id: int, start: Vector3, axis: Vector3, rows: Array, count: int = 16, belly: bool = false, panels: Array = []) -> void:
	var w := axis.normalized()
	var u := Y if absf(w.x) > 0.95 else X
	u = (u - u.dot(w) * w).normalized()
	var v := w.cross(u)
	var prev := PackedVector3Array()
	for row in rows:
		var a: float = row[1]
		var b: float = row[2] if row.size() > 2 else a
		var center := start + w * float(row[0])
		if row.size() > 3: center += v * float(row[3])
		var ring := PackedVector3Array()
		for j in count:
			var angle := TAU * j / count
			ring.append(center + u * (a * cos(angle)) - v * (b * sin(angle)))
		if not prev.is_empty():
			for j in count:
				var k := (j + 1) % count
				var shade := TRIM if belly and sin(TAU * (j + 0.5) / count) > 0.62 else id
				if not panels.is_empty():
					shade = panels[floori(float(j * panels.size()) / count)]
				_quad(shade, prev[j], prev[k], ring[k], ring[j])
		prev = ring

func _rod(id: int, a: Vector3, b: Vector3, radius: float, sides: int = 8) -> void:
	var length := a.distance_to(b)
	_form(id, a, b - a, [[0,0],[0,radius],[length,radius],[length,0]], sides)

func _ball(id: int, pos: Vector3, size: Vector3, sides: int = 10) -> void:
	var rows := []
	for i in 7:
		var a := PI * i / 6.0
		rows.append([-size.z * cos(a), size.x * sin(a), size.y * sin(a)])
	_form(id, pos, Z, rows, sides)

func _bubble_trouble() -> void:
	# Oversized novelty glass. A solid turquoise fill hides the balaclava
	# under the translucent outer shell, even when viewed from above.
	_form(TRIM, Vector3.ZERO, Z, [[0,86,106],[0,124,143],[5,132,151],
		[16,132,151],[21,123,142],[19,100,119]], 24)
	_form(BODY, Vector3.ZERO, Z, [[12,100,120],[14,116,135],[44,125,139],
		[72,124,136],[102,115,125],[105,0]], 24)
	_form(GLASS, Vector3.ZERO, Z, [[15,123,142],[44,132,146],[72,131,143],
		[103,121,131],[131,99,106],[152,64,67],[164,44],[177,37],[286,37]], 24)
	_form(BODY, Vector3.ZERO, Z, [[153,52],[155,54],[165,46],[170,36]])
	_form(TRIM, Vector3.ZERO, Z, [[175,35],[177,41],[185,41],[187,35]])
	_form(TRIM, Vector3.ZERO, Z, [[278,36],[282,46],[286,49],[300,49],
		[305,43],[305,30],[286,30]], 24)
	_form(BODY, Vector3.ZERO, Z, [[268,33],[270,38],[275,38],[276,32]])
	_form(DARK, Vector3.ZERO, Z, [[286,31],[286,0]])
	# Slanted side bowl with a chunky rolled lip and a recessed dark top.
	var joint := Vector3(-69, 26, 67)
	var lean := Vector3(-0.78,0.20,0.60).normalized()
	_form(BODY, joint, lean, [[0,17],[48,17],[55,24],[66,24],[70,18],[112,18]])
	_form(TRIM, joint, lean, [[58,22],[60,26],[67,26],[69,19]])
	var cup := joint + lean * 106
	var tilt := Vector3(-0.22, 0.12, 1)
	_form(GOLD, cup, tilt, [[-9,0],[-9,20],[2,26],[41,37],[48,37],[50,26],[41,26]])
	_form(TRIM, cup, tilt, [[39,35],[42,41],[52,41],[55,26],[47,26]])
	_form(DARK, cup, tilt, [[46,28],[46,0]])
	# Broad white glints and bubbles sell the clear neck at character scale.
	for side in [-1.0,1.0]:
		_rod(LIGHT, Vector3(21*side,30*side,202), Vector3(21*side,30*side,265), 3.2)
		_rod(LIGHT, Vector3(-28*side,24*side,236), Vector3(-28*side,24*side,250), 2.1)
		_rod(LIGHT, Vector3(99*side,94*side,48), Vector3(92*side,90*side,92), 5)
		_rod(LIGHT, Vector3(88*side,87*side,99), Vector3(78*side,81*side,114), 4)
	for p in [Vector3(-34,42,124),Vector3(-18,21,147),Vector3(9,5,194),
			Vector3(-11,-4,219),Vector3(8,-4,251)]:
		var r := 11.0 if p.z < 200 else 7.0
		_ball(BODY,p,Vector3.ONE*r,8)
		_ball(LIGHT,p+Vector3(0,0.76,0.36)*r,Vector3.ONE*r*0.34,6)
	# A leaf decal on each side of the lower glass.
	for side in [-1.0,1.0]:
		var root := Vector3(0,143*side,39)
		_rod(TRIM, root - Z*14, root + Z*8, 4)
		for i in range(-3,4):
			var direction := Vector3(sin(i*0.48),0,cos(i*0.48))
			var length := 56.0 - 6.5*absf(i)
			var depth := 6.0 + absf(i)*1.8
			var tip: Vector3 = root + direction*length - Y*side*depth
			_form(TRIM,root,tip-root,[[0,2],[length*0.48,8],[length,0]],6)

func _drain_brain() -> void:
	# Rolled rubber flange, two compression ribs and a varnished handle.
	_form(DARK, Vector3.ZERO, Z, [[-4,83,104],[-4,139,159],[2,145,165],[6,141,160]],24)
	_form(BODY, Vector3.ZERO, Z, [[0,140,160],[4,149,168],[16,149,168],
		[22,141,159],[23,124,142],[35,118,136],[59,113,130],[85,97,110],
		[107,68,78],[118,44,48],[123,35],[140,35],[145,26],[145,0]],24)
	_form(BODY, Vector3.ZERO, Z, [[31,119,137],[36,128,146],[43,127,145],
		[47,115,133]],24)
	_form(BODY, Vector3.ZERO, Z, [[64,108,125],[69,116,132],[76,113,129],
		[80,95,111]],24)
	_form(DARK, Vector3.ZERO, Z, [[124,34],[128,37],[137,37],[140,32]])
	var foot := Vector3(0,0,130)
	var tilt := Vector3(-0.30,-0.14,1).normalized()
	_form(TRIM, foot, tilt, [[0,19],[29,19],[36,16],[166,16],[183,21],
		[198,21],[207,16],[210,0]])
	_form(BODY, foot, tilt, [[166,16],[170,21],[177,21],[180,19]])
	# Thin, broken lacquer highlights on both sides of the stick.
	var grain := (Y - tilt*tilt.y).normalized()
	for side in [-1.0,1.0]:
		var start: Vector3 = foot + grain*(15*side)
		_rod(GOLD,start+tilt*50,start+tilt*105,1.9,6)
		_rod(GOLD,start+tilt*116,start+tilt*133,1.5,6)
		_rod(LIGHT, Vector3(54*side,95*side,84), Vector3(41*side,69*side,104), 4.2)
		_rod(LIGHT, Vector3(120*side,99*side,12), Vector3(99*side,125*side,12), 2.5)

# Extruded fin, traced counterclockwise in the side view.
func _fin(id: int, edge: PackedVector2Array, thickness: float) -> void:
	var near := PackedVector3Array()
	var far := PackedVector3Array()
	for p in edge:
		near.append(Vector3(p.x, thickness, p.y))
		far.append(Vector3(p.x, -thickness, p.y))
	for i in edge.size():
		var j := (i + 1) % edge.size()
		_quad(id, far[i], far[j], near[j], near[i])
	var tris := Geometry2D.triangulate_polygon(edge)
	for i in range(0,tris.size(),3):
		var a := tris[i]
		var b := tris[i+1]
		var c := tris[i+2]
		_face(id,near[a],near[b],near[c])
		_face(id,far[c],far[b],far[a])

func _catch() -> void:
	# A whole fish across the head, with an oval cream lining below the belly.
	_form(TRIM, Vector3.ZERO, Z, [[1,85,103],[0,104,122],[10,109,127],
		[33,100,121],[60,87,103],[69,0]], 24)
	_form(BODY,Vector3(0,0,114),X,[[-203,0,0],[-197,33,33],[-171,69,70],
		[-132,98,98],[-94,119,114],[-40,141,123],[26,137,115],
		[85,106,90,4],[124,77,61,10],[164,39,38,12],[187,27,27,14],[190,0,0,14]],20,true)
	# A large forked tail and scalloped dorsal fin, visible from either shoulder.
	_fin(GOLD, PackedVector2Array([
		Vector2(157,108),Vector2(211,55),Vector2(248,45),Vector2(261,46),
		Vector2(230,124),Vector2(265,227),Vector2(229,217),Vector2(180,172),
		Vector2(157,148)
	]), 16)
	_fin(GOLD, PackedVector2Array([
		Vector2(-75,209),Vector2(101,179),Vector2(85,219),Vector2(91,233),
		Vector2(44,231),Vector2(55,261),Vector2(1,245),Vector2(12,275),
		Vector2(-35,253)
	]), 13)
	# Puckered lips and a dark inset mouth.
	_form(GOLD, Vector3(-179,0,113), -X, [[0,39,33],[17,45,38],
		[31,40,31],[34,29,22],[22,22,16]])
	_form(DARK,Vector3(-179,0,113),-X,[[24,25,19],[24,0]])
	for side in [-1.0,1.0]:
		var eye := Vector3(-137,85*side,151)
		var gaze := Vector3(-0.51,0.86*side,0.04).normalized()
		_ball(LIGHT,eye,Vector3(41,39,42),14)
		_ball(DARK,eye + gaze*29,Vector3.ONE*23,12)
		_ball(LIGHT,eye + gaze*47 + Z*9,Vector3.ONE*6.5,8)
		# Ribbed fins and dotted scales, repeated on the far side.
		for d in [Vector3(245,17*side,201),Vector3(235,17*side,174),
				Vector3(233,17*side,75),Vector3(245,17*side,56)]:
			_rod(BODY,Vector3(175,17*side,128),d,3.0,6)
		for d in [Vector3(-8,14*side,260),Vector3(36,14*side,249),Vector3(76,14*side,224)]:
			_rod(BODY,d-Vector3(27,0,39),d,3.0,6)
		for mark in [Vector3(-66,95,190),Vector3(-13,97,192),
				Vector3(33,97,188),Vector3(76,84,170),Vector3(110,75,148)]:
			mark.y *= side
			_ball(JADE,mark,Vector3(11,10,10),8)
		# The gill line follows the curve of the head.
		var gill := [Vector3(-106,90*side,177),Vector3(-84,118*side,146),
			Vector3(-85,123*side,111),Vector3(-99,111*side,83)]
		for i in 3:
			_rod(JADE,gill[i],gill[i+1],4.5,7)
		_form(GOLD,Vector3(-59,132*side,112),X,[[0,0,0],[14,15,19],
			[39,18,31,-6],[73,14,28,-13],[103,0,0,-21]],10)
		for j in [-1,0,1]:
			_rod(BODY,Vector3(-36,147*side,109),Vector3(9,145*side,98 + j*15),2.4,6)

func _whirlybird() -> void:
	# Eight pieced gores, a contrast band and a short, curved baseball bill.
	_form(TRIM, Vector3.ZERO,Z, [[0,89,105],[0,105,125],[4,109,129],
		[18,109,129],[22,102,122]],24)
	_form(SUN, Vector3.ZERO,Z, [[16,109,129],[18,110,130],[21,110,130],[24,102,122]],24)
	_form(BODY,Vector3.ZERO,Z, [[15,105,125],[32,105,124],[61,95,112],
		[84,76,92],[101,44,52],[107,0]], 24,false,
		[GRASS,BODY,SUN,TRIM,GRASS,BODY,SUN,TRIM])
	# Eyelets sit in the middle of each fabric panel.
	for i in 8:
		var a := -TAU * (i + 0.5)/8.0
		var axis := Vector3(cos(a),sin(a),0.56).normalized()
		var p := Vector3(95*cos(a),112*sin(a),58)
		_rod(LIGHT,p-axis*2,p+axis*3,5.3)
		_rod(DARK,p+axis*2.9,p+axis*3.9,2.8)
	var inner := PackedVector3Array()
	var outer := PackedVector3Array()
	for i in 17:
		var t := (i - 8.0)/8.0
		var z := 5.0 - 11.0*t*t
		inner.append(Vector3(79*t,121*sqrt(1.0-0.63*t*t),z+2))
		outer.append(Vector3(79*t,123.0+54.0*sqrt(1.0-t*t)-42*t*t,z))
	var lift := 7.0*Z
	for i in 16:
		var a := inner[i]
		var b := inner[i+1]
		var c := outer[i+1]
		var d := outer[i]
		_quad(TRIM,a,b,c,d)
		_quad(SUN,d,c,c+lift,d+lift)
		_quad(BODY,d+lift,c+lift,b+lift,a+lift)
	_quad(BODY,inner[0],outer[0],outer[0]+lift,inner[0]+lift)
	_quad(BODY,inner[-1],inner[-1]+lift,outer[-1]+lift,outer[-1])
	# The stem stays fixed. Its washer sits immediately under the moving hub.
	_form(SUN,Vector3.ZERO,Z,[[100,18],[106,20],[113,16],[116,10],[116,0]])
	_rod(DARK,Z*111,Z*PIVOT_HEIGHT,6,12)
	_form(LIGHT,Z*PIVOT_HEIGHT,Z,[[-16,6],[-16,12],[-12,12],[-12,0]],12)

func hub() -> Vector3:
	return BIND_ORIGIN + _model(Z * PIVOT_HEIGHT) * 0.001

func rotor() -> ArrayMesh:
	_begin(Vector3.ZERO)
	# The blade pitch tapers as the broad, swept paddles reach the tips.
	# Mirroring both horizontal axes preserves winding on the second blade.
	for sign_x: float in [-1.0,1.0]:
		var prev := PackedVector3Array()
		for row in [[6,0,8,0.63,CHERRY],[38,1,13,0.55,CHERRY],
				[77,6,23,0.48,CHERRY],[91,8,24,0.43,LIGHT],
				[111,10,23,0.38,CHERRY],[121,10,20,0.35,SUN],[130,10,13,0.33,SUN]]:
			var center := Vector3(row[0]*sign_x,row[1]*sign_x,0)
			var wide := Vector3(0,sign_x*cos(row[3]),sin(row[3])) * float(row[2])
			var thick := Vector3(0,-sign_x*sin(row[3]),cos(row[3])) * 3.8
			var line := PackedVector3Array([center+wide+thick,center+wide-thick,
				center-wide-thick,center-wide+thick])
			if not prev.is_empty():
				for j in 4:
					var k := (j+1)%4
					_quad(row[4],prev[j],prev[k],line[k],line[j])
			prev = line
		_quad(SUN,prev[0],prev[1],prev[2],prev[3])
	_form(SUN,Vector3.ZERO,Z,[[-12,0],[-12,14],[-9,18],[9,18],[15,13],[15,0]])
	_ball(CHERRY,Z*14,Vector3(11,11,8),12)
	return _finish()
