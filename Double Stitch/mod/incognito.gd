extends "mascots.gd"
## Incognito. Open rims, sculpted brows and a rubber nose. All dimensions
## are in the costume mesh's millimetre bind space, with +Z towards the viewer.
const FRAME = "custom1"
const HAIR = "custom2"
const BEVEL = "53545c"
const GLINT = "dfdad2"
const NOSE = "ffb376"
const ROOTS = "18141b"

func disguise() -> ArrayMesh:
	_parts.clear()
	for sign_x: int in [-1,1]:
		_rim(sign_x)
		_hair(sign_x)
	# A shallow arched bridge joins the two top rails.
	for i in 8:
		var x := i*3.5-14.0
		var end := x+3.5
		_tube(FRAME,Vector3(x,1811-0.017*x*x,118),Vector3(end,1811-0.017*end*end,118),7,7,8)
	_nose()
	var result := ArrayMesh.new()
	for color in _parts:
		var mat := StandardMaterial3D.new()
		mat.albedo_color=Color("15151b" if color==FRAME else ("211e25" if color==HAIR else color))
		mat.roughness=0.27 if color in [FRAME,BEVEL,GLINT] else (0.57 if color==NOSE else 0.91)
		var tool: SurfaceTool=_parts[color]
		tool.set_material(mat)
		tool.index()
		tool.commit(result)
		result.surface_set_name(result.get_surface_count()-1,color if color in [FRAME,HAIR] else "disguise_"+color)
	return result

func _rim(s: int):
	# Rounded trapezoid. Reversing the mirrored contour keeps both fronts lit.
	var outline=[Vector2(8,1808),Vector2(9,1793),Vector2(13,1781),Vector2(22,1773),
		Vector2(36,1769),Vector2(58,1769),Vector2(73,1773),Vector2(82,1781),
		Vector2(87,1796),Vector2(89,1813),Vector2(87,1823),Vector2(71,1827),
		Vector2(49,1828),Vector2(24,1825),Vector2(13,1820)]
	if s<0:outline.reverse()
	var rings=[]
	for shape in [[1.0,0],[1.0,6],[0.945,8],[0.795,8],[0.76,6],[0.76,0]]:
		var edge=PackedVector3Array()
		for v in outline:
			var p:Vector2=Vector2(47,1797).lerp(v,shape[0])
			edge.append(Vector3(s*p.x,p.y,115.0-0.0026*p.x*p.x+shape[1]))
		rings.append(edge)
	for i in rings.size():
		_link(BEVEL if i==1 else FRAME,rings[i],rings[(i+1)%rings.size()])
	_tube(FRAME,Vector3(s*82,1816,101),Vector3(s*93,1816,99),7.2,7.2,8)
	_tube(FRAME,Vector3(s*90,1816,99),Vector3(s*91,1806,-1),5.7,4.6,8)
	_tube(FRAME,Vector3(s*91,1806,-1),Vector3(s*86,1781,-27),4.6,3.8,8)
	for x in [84,89]:
		_tube(GLINT,Vector3(s*x,1816,105),Vector3(s*x,1816,108),1.6,1.6,7)
	_tube("999496",Vector3(s*38,1826,117),Vector3(s*61,1826,111),1.0,0.7,6)

func _hair(s: int):
	# Small tapered locks give the silhouette a ragged edge in the pixel renderer.
	for k in 2:
		var brow := k==0
		var count := 13 if brow else 9
		for i in count:
			var t := float(i)/(count-1)
			var riff := float((i*7+3)%5)
			var x := 18+56*t if brow else 1+36*t
			var y := 1828+5*t-7*t*t if brow else 1736-8*t
			var z := 112-11*t if brow else 134-24*t
			var base := Vector3(s*x,y,z)
			var lean := Vector3(s*(t*10-1),20+8*sin(t*PI),0) if brow else Vector3(s*(3+6*t),-19+2*t,1)
			var tip := base+lean
			_tube(HAIR,base,tip,9,5.4,7)
			_tube(HAIR,tip,tip+lean*(0.2+riff*0.044),5.5,0.7,6)
			_tube("46404a" if i%3==1 else ROOTS,base+Z*7,tip+Z*6+Y*((riff-2)*2),2.25,0.35,5)
		if not brow:
			_tube(HAIR,Vector3(0,1726,127),Vector3(s*37,1721,109),13,8,10)

func _nose():
	# Tapered bridge, rounded tip and a darker curled-under edge.
	var last=PackedVector3Array()
	for row in [[1729,146,1,1],[1732,146,14,13],[1739,145,24,23],
			[1746,144,28,29],[1756,140,25,30],[1774,131,18,24],
			[1797,121,11,15],[1809,118,7,8],[1811,117,0,0]]:
		var ring=_ring(Vector3(0,row[0],row[1]),X*row[2],-Z*row[3],16)
		if not last.is_empty():_link(NOSE,last,ring)
		last=ring
	for s in [-1,1]:
		_oval(NOSE,Vector3(s*22,1742,133),Vector3(10,9,14),0.08,10)
		_oval("9c5037",Vector3(s*17,1735,145),Vector3(5,3,6),-0.1,8)
	_oval("ffdaab",Vector3(-5,1755,169),Vector3(3.6,6,1.2),-0.18,8)
