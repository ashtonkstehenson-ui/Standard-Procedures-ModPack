extends RefCounted
## Three oversized mascots fitted to the Vityaz open shell. Dimensions
## are in millimetres, Y is up and +Z is the front of the helmet.
const TRIM := "custom2"
const INK := "20242e"
const STEEL := "59616a"
const SILVER := "b1bbc2"
const WHITE := "fff6df"
const GOLD := "ffcc36"
const AMBER := "f7ac23"
const BILL := "fb8122"
const NAVY := "304669"
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
var _parts := {}

func build(index: int) -> ArrayMesh:
	_parts.clear()
	match index:
		0: _duck()
		1: _lights()
		2: _dish()
	var result := ArrayMesh.new()
	for key in _parts:
		var st: SurfaceTool = _parts[key]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("ebaa4d" if key == TRIM else key)
		mat.roughness = 0.74
		if key in [STEEL, SILVER]:
			mat.metallic = 0.52
			mat.roughness = 0.42
		elif index == 1 and key != INK:
			mat.roughness = 0.25
		st.set_material(mat)
		st.index()
		st.commit(result)
		result.surface_set_name(result.get_surface_count()-1, key if key == TRIM else "mascot_" + key)
	return result

func _tri(key: String, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b-a).cross(c-a)
	if n.length_squared() < 0.0001:
		return
	if not _parts.has(key):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_parts[key] = tool
	var st: SurfaceTool = _parts[key]
	n = n.normalized()
	var dominant := n.abs().max_axis_index()
	for v: Vector3 in [a,c,b]:
		st.set_normal(n)
		st.set_uv(Vector2(v[(dominant+1)%3], v[(dominant+2)%3]) * 0.01)
		st.add_vertex(v * 0.001)

func _ring(center: Vector3, u: Vector3, v: Vector3, count: int = 16) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in count:
		var theta := TAU*i/count
		points.append(center + u*cos(theta) + v*sin(theta))
	return points

func _link(key: String, a: PackedVector3Array, b: PackedVector3Array) -> void:
	for i in a.size():
		var j := (i+1)%a.size()
		_tri(key, a[i], a[j], b[j])
		_tri(key, a[i], b[j], b[i])

func _tube(key: String, a: Vector3, b: Vector3, ra: float, rb: float = -1, sides: int = 10) -> void:
	var direction := (b-a).normalized()
	var u := (Y if absf(direction.y)<0.95 else Z).cross(direction).normalized()
	var v := direction.cross(u)
	if rb < 0.0:
		rb = ra
	var lo := _ring(a, u*ra, v*ra, sides)
	var hi := _ring(b, u*rb, v*rb, sides)
	_link(key, lo, hi)
	for i in sides:
		var j := (i+1)%sides
		_tri(key, a, lo[j], lo[i])
		_tri(key, b, hi[i], hi[j])

func _oval(key: String, center: Vector3, radii: Vector3, pitch: float = 0.0, count: int = 12) -> void:
	var b := Basis(X, pitch)
	var previous := PackedVector3Array()
	for i in 9:
		var t := PI*(float(i)/8-0.5)
		var points := _ring(center+b.y*radii.y*sin(t), b.x*radii.x*cos(t), -b.z*radii.z*cos(t), count)
		if i > 0:
			_link(key, previous, points)
		previous = points

# Rounded rectangular profile in the horizontal plane, winding around +Y.
func _slab(key: String, p: Vector3, width: float, height: float, depth: float, bevel: float, inset: float = 0) -> void:
	var previous := PackedVector3Array()
	for layer in 2:
		var w := width*0.5-layer*inset
		var d := depth*0.5-layer*inset
		var r := minf(bevel, minf(w,d)*0.96)
		var y := p.y+height*(layer-0.5)
		var ring := PackedVector3Array()
		for c in 4:
			var theta := (c+0.5)*PI*0.5
			var corner := Vector3(p.x+signf(cos(theta))*(w-r), y, p.z-signf(sin(theta))*(d-r))
			for k in 3:
				var t := (2*c+k)*PI*0.25
				ring.append(corner + Vector3(cos(t),0,-sin(t))*r)
		if layer:
			_link(key, previous, ring)
		var middle := Vector3(p.x,y,p.z)
		for i in ring.size():
			var j := (i+1)%ring.size()
			if layer:
				_tri(key,middle,ring[i],ring[j])
			else:
				_tri(key,middle,ring[j],ring[i])
		previous = ring

func _duck() -> void:
	# Cradle with a striped life ring around the belly.
	_tube(INK, Y*1945, Y*1975, 55, 70, 16)
	for i in 24:
		var theta := i*TAU/24.0
		var next_theta := (i+1)*TAU/24.0
		var u := Vector3(cos(theta),0,-sin(theta))
		var v := Vector3(cos(next_theta),0,-sin(next_theta))
		var a := _ring(u*66+Y*1977, u*14, Y*14, 8)
		var b := _ring(v*66+Y*1977, v*14, Y*14, 8)
		_link(TRIM if i%6 in [0,5] else "c8472c",b,a)
	# Tail quills lean up beyond the back of the ring.
	_oval(GOLD, Vector3(0,2019,-9), Vector3(66,48,84), 0.03, 16)
	_oval(GOLD, Vector3(0,2045,-75), Vector3(37,18,47), 0.66)
	for s in [-1,1]:
		_oval(AMBER, Vector3(56*s,2024,-13), Vector3(16,29,54), 0.2)
		_oval(GOLD, Vector3(63*s,2026,-10), Vector3(12,24,47), 0.2)
		for k in 2:
			_oval(AMBER, Vector3(73*s,2017+10*k,-17), Vector3(3,3,20), 0.21, 8)
	_oval(GOLD, Vector3(0,2090,36), Vector3(55,54,55), 0, 16)
	# Two halves of the bill with a dark orange smile seam.
	_oval("e85920",Vector3(0,2068,91),Vector3(34,10,32),0.04)
	_oval("9e431f",Vector3(0,2074,94),Vector3(36,5,33),-0.02)
	_oval(BILL,Vector3(0,2081,92),Vector3(39,11,38),0.05)
	for s in [-1,1]:
		_oval("a95127",Vector3(s*11,2090,103),Vector3(3,1.6,4),0,8)
		var eye := Vector3(s*33,2102,76)
		_oval(INK,eye,Vector3(9,12,10))
		_oval(WHITE,eye+Vector3(-1,4,8),Vector3(3.5,3.5,3),0,8)
	# A tiny peaked cap with an enamel badge.
	var p := Vector3(0,2131,34)
	_oval(INK,p+Vector3(0,1,35),Vector3(48,5,34),0.08)
	_tube(INK,p,p+Y*12,45,46,16)
	_tube(TRIM,p+Y*5,p+Y*9,47,47,16)
	_tube(NAVY,p+Y*11,p+Y*31,46,57,16)
	_tube(NAVY,p+Y*30,p+Y*41,57,41,16)
	_tube(NAVY,p+Y*40,p+Y*45,42,5,16)
	_tube(AMBER,p+Vector3(0,23,46),p+Vector3(0,23,58),12,12,6)
	_tube(WHITE,p+Vector3(0,23,57),p+Vector3(0,23,60),6,6,6)

func _lights() -> void:
	# Separate rubber mounting shoes straddle the centre seam.
	for s in [-1,1]:
		var foot := Vector3(s*65,1960,-7)
		_slab(INK,foot,34,48,65,6)
		_slab(STEEL,foot+Y*16,44,11,77,5)
	var p := Vector3(0,1987,-7)
	_slab(INK,p,255,14,96,21)
	_slab(TRIM,p+Y*8,257,7,98,22)
	_slab(STEEL,p+Y*13,248,6,89,21)
	for s in [-1,1]:
		var main := "e32a30" if s == -1 else "2771e1"
		var edge := "99172c" if s == -1 else "174195"
		var shine := "ff7065" if s == -1 else "5ab2ff"
		var lamp := p+Vector3(72*s,16,0)
		_slab(edge,lamp+Y*6,104,14,88,23)
		_slab(main,lamp+Y*27,104,36,88,23,3)
		_slab(shine,lamp+Y*46,98,5,82,20)
		_slab(main,lamp+Y*54,98,12,82,20,7)
		_slab(edge,lamp+Y*6,106,3,90,23)
		# Optical ridges and painted glints. No lights, animation or emission.
		for face in [-1,1]:
			for j in [-2,-1,0,1,2]:
				var origin := lamp+Vector3(j*12,12,43*face)
				_tube(shine,origin,origin+Vector3(0,27,-2*face),2,2,6)
			_slab(WHITE,lamp+Vector3(-12,38,42*face),24,5,4,1)
	_slab(INK,p+Y*43,48,62,94,6)
	_slab(TRIM,p+Y*75,51,8,97,8)
	for s in [-1,1]:
		_slab(TRIM,p+Vector3(0,43,47*s),43,51,5,1)
		for i in 5:
			_slab(INK,p+Vector3(0,25+9*i,50*s),34,5,5,1)

func _dish() -> void:
	# Swivel base and fork, two spring aerials with bright ball tips.
	# Seat the turntable behind the tilted dish so its front edge stays
	# clear of the lower reflective panels.
	var seat := -Z*23
	_tube(INK,seat+Y*1943,seat+Y*1983,53,63,16)
	_tube(TRIM,seat+Y*1982,seat+Y*1991,65,65,16)
	_tube(STEEL,seat+Y*1990,seat+Y*2002,59,48,16)
	_tube(INK,Vector3(-51,2031,-31),Vector3(51,2031,-31),15)
	for s in [-1,1]:
		var joint := Vector3(41*s,2031,-31)
		_tube(STEEL,Vector3(39*s,1996,0),joint,13)
		_tube(TRIM,joint+X*s*9,joint+X*s*16,11)
		var a := Vector3(48*s,1979,-27)
		var tip := Vector3(127*s,2150,-89)
		_tube(INK,a,a.lerp(tip,0.22),10,8)
		_tube(SILVER,a.lerp(tip,0.2),tip,5,3)
		_oval(TRIM,tip,Vector3.ONE*11)
	# The paraboloid has a pale concave face and a dark, ribbed back.
	var center := Vector3(0,2042,-16)
	var axis := Vector3(0,0.60,0.80)
	var v := Vector3(0,0.80,-0.60)
	_tube(STEEL,center-axis*30,center,25,35)
	var inside := _ring(center,X*0,v*0)
	var outside := _ring(center-axis*7,X*0,v*0)
	for i in range(1,5):
		var r := i*24.0
		var mid := center+axis*(r*r/240.0)
		var front := _ring(mid,X*r,v*r)
		var back := _ring(mid-axis*7,X*r,v*r)
		_link("d7dedf" if i != 4 else WHITE,front,inside)
		_link(STEEL,outside,back)
		for j in range(0,16,2):
			_tube(SILVER,outside[j],back[j],2.6)
		inside = front
		outside = back
	# Recess the centre of the rim so the concave face stays exposed.
	var rim1 := _ring(center+axis*30,X*99,v*99)
	var rim2 := _ring(center+axis*42,X*99,v*99)
	_link(TRIM,rim1,rim2)
	_link(TRIM,rim2,inside)
	_link(TRIM,outside,rim1)
	var focal := center+axis*106
	for j in [3,8,13]:
		_tube(INK,inside[j],focal,3)
	_tube(INK,focal-axis*16,focal+axis*12,15,15)
	_tube(TRIM,focal+axis*11,focal+axis*24,19,19)
	_tube(STEEL,focal+axis*23,focal+axis*28,13,10)
