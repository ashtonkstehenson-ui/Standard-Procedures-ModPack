extends RefCounted
## Double-faced fairground pop. Model units are millimetres, with the
## palm at zero, +Y along the stick, and +Z towards the viewer.
const CENTER := Vector3(0, 265, 0)
const CORE := 104.5
const ROLL := 13.0
const FACE := 24
const EDGE := 10
const STEPS := FACE*2 + EDGE
const WIDTH := 6
const SPIN := TAU * 0.78
# Broader fruit stripes alternate with narrow vanilla ribbons.
const COLORS := ["ed2744","ff8423","ffe042","fff4d9","48cd6c","1bbbe0","6947d5","ef4899","fff4d9"]
const BREAKS := [0.0, 0.133, 0.25, 0.369, 0.433, 0.557, 0.692, 0.819, 0.941, 1.0]
const STICK := "fff5df"
const GLINT := "fffffb"
var _tools := {}

func build() -> ArrayMesh:
	_tools.clear()
	# One contiguous wrapper around both faces and the bullnose edge.
	for i in COLORS.size():
		_ribbon(COLORS[i], TAU*BREAKS[i], TAU*(BREAKS[i+1]-BREAKS[i]))
	_handle()
	for side in [-1, 1]:
		_gloss(side, 1.77, 2.24, 91, 3.5)
		_gloss(side, 2.31, 2.49, 91, 2.8)
		_gloss(side, 4.96, 5.39, 102, 1.6)
	var result := ArrayMesh.new()
	for key in _tools:
		var st: SurfaceTool = _tools[key]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(key)
		mat.emission_enabled = true
		mat.emission = Color(key)
		mat.emission_energy_multiplier = 0.14
		mat.roughness = 0.64 if key == STICK else 0.23
		if key == GLINT:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		elif key != STICK:
			mat.clearcoat_enabled = true
			mat.clearcoat = 0.56
			mat.clearcoat_roughness = 0.15
		st.set_material(mat)
		st.index()
		st.commit(result)
		result.surface_set_name(result.get_surface_count()-1,"sugar_" + key)
	return result

func _tool(key: String) -> SurfaceTool:
	if not _tools.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[key] = st
	return _tools[key]

# At each longitudinal station, sweep the ribbon across the disc. The
# angular phase is continuous around the lip. Both faces have real relief.
func _point(step: float, angle: float, f: float) -> Vector3:
	var u := minf(step, STEPS-step)
	var r := CORE
	var z := 0.0
	var turn := SPIN
	var bulge := 0.72*sin(PI*f)
	if u <= FACE:
		var q := u / FACE
		r = CORE*q
		z = ROLL+4.5*(1.0-q*q)+bulge*q
		turn = SPIN*q
		if step > FACE:
			z = -z
	else:
		var t := PI*(step-FACE)/EDGE
		r += ROLL*sin(t)
		z = (ROLL+bulge)*cos(t)
	var phi := angle+turn
	return CENTER + Vector3(r*cos(phi),r*sin(phi),z)

func _ribbon(key: String, start: float, span: float) -> void:
	var st := _tool(key)
	var prev := PackedVector3Array()
	var prev_n := PackedVector3Array()
	for i in STEPS+1:
		var curr := PackedVector3Array()
		var curr_n := PackedVector3Array()
		for j in WIDTH+1:
			var f := float(j)/WIDTH
			var a := start+span*f
			var pos := _point(i,a,f)
			var n := Vector3.BACK if i == 0 else Vector3.FORWARD
			if i > 0 and i < STEPS:
				var tangent := _point(i+0.01,a,f)-_point(i-0.01,a,f)
				var across := _point(i,a+0.01*span,f+0.01)-_point(i,a-0.01*span,f-0.01)
				n = tangent.cross(across).normalized()
			curr.append(pos)
			curr_n.append(n)
		if i > 0:
			# Split each patch across its short diagonal. The angular sweep
			# reverses on the back, so the diagonal reverses with it.
			var shift := 1 if i <= FACE else 0
			for j in WIDTH:
				if i < STEPS:
					_vertex(st,prev[j+shift],prev_n[j+shift])
					_vertex(st,curr[j+1],curr_n[j+1])
					_vertex(st,curr[j],curr_n[j])
				if i > 1:
					_vertex(st,prev[j],prev_n[j])
					_vertex(st,prev[j+1],prev_n[j+1])
					_vertex(st,curr[j+1-shift],curr_n[j+1-shift])
		prev = curr
		prev_n = curr_n

func _vertex(st: SurfaceTool,p: Vector3,n: Vector3) -> void:
	st.set_normal(n)
	st.set_uv(Vector2(p.x, p.y) * 0.004)
	st.add_vertex(p * 0.001)

# Narrow broken crescents on the glaze retain the candy's shape under
# low-contrast lighting. Offset from the relief, tapered at both ends.
func _gloss(side: int, start: float, end: float, radius: float, width: float) -> void:
	var st := _tool(GLINT)
	var n := Vector3.BACK*side
	var prev_a := Vector3.ZERO
	var prev_b := Vector3.ZERO
	for i in 13:
		var t := i/12.0
		var a := lerpf(start,end,t)
		var v := Vector3(cos(a)*side,sin(a),0)
		var w := width*sqrt(maxf(0.0,sin(PI*t)))
		var z := ROLL + 4.5*(1.0-pow(radius/CORE,2.0)) + 1.4
		var p := CENTER+v*radius+n*z
		var inner := p-v*w
		var outer := p+v*w
		if i > 0:
			if i < 12:
				_vertex(st,prev_a,n)
				_vertex(st,inner,n)
				_vertex(st,outer,n)
			if i > 1:
				_vertex(st,prev_a,n)
				_vertex(st,outer,n)
				_vertex(st,prev_b,n)
		prev_a = inner
		prev_b = outer

func _handle() -> void:
	# Paper tube with a rounded heel and two lacquer bands at the throat.
	_section(STICK,-80,-78,4,6)
	_section(STICK,-78,265,6,6)
	_section("ed2744",121,126,6.8,6.8)
	_section("1bbbe0",130,134,6.8,6.8)
	_section(STICK,137,155,6.6,9.8)
	var st := _tool(STICK)
	for i in 12:
		_vertex(st,Vector3.DOWN*80,Vector3.DOWN)
		_vertex(st,Vector3.DOWN*80+_radial(i)*4,Vector3.DOWN)
		_vertex(st,Vector3.DOWN*80+_radial(i+1)*4,Vector3.DOWN)

func _radial(i: int) -> Vector3:
	var t := TAU*i/12.0
	return Vector3(cos(t),0,-sin(t))

func _section(key: String, low: float, high: float, r1: float, r2: float) -> void:
	var st := _tool(key)
	for i in 12:
		var a := _radial(i)
		var b := _radial(i+1)
		var pa := Vector3.UP*low+a*r1
		var pb := Vector3.UP*low+b*r1
		var qa := Vector3.UP*high+a*r2
		var qb := Vector3.UP*high+b*r2
		_vertex(st,pa,a)
		_vertex(st,qb,b)
		_vertex(st,pb,b)
		_vertex(st,pa,a)
		_vertex(st,qa,a)
		_vertex(st,qb,b)
