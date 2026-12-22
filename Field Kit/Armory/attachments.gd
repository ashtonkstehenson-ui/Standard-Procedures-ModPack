extends RefCounted
## The weapon's local axes are +Y forward and +Z up. All authored points use
## millimetres. Each model is baked once into one vertex-painted draw surface.

static var _meshes: Dictionary = {}

class Parts:
	const BLACK := Color("191d22")
	const RUBBER := Color("282e32")
	const GRAPHITE := Color("363f48")
	const GUNMETAL := Color("515e67")
	const STEEL := Color("859398")
	const BRASS := Color("ce914d")
	const TAN := Color("958264")
	const PAPER := Color("e9e4ca")
	const GLASS := Color("388890")
	const RED := Color("ff4035")

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()

	func tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
		var n := (b - a).cross(c - a).normalized()
		# Godot uses clockwise front faces.
		vertices.append(a * 0.001)
		vertices.append(c * 0.001)
		vertices.append(b * 0.001)
		for i in 3:
			normals.append(n)
			colors.append(col)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
		tri(a, b, c, col)
		tri(a, c, d, col)

	# Sweep an XZ profile. A second loop makes a genuinely open aperture.
	func sweep(a: Vector3, b: Vector3, outline: PackedVector2Array, col: Color, hole := PackedVector2Array(), taper := 1.0) -> void:
		var axis := (b - a).normalized()
		var base := Vector3.RIGHT if absf(axis.x) < 0.99 else Vector3.UP
		var z := base.cross(axis).normalized()
		var x := axis.cross(z)
		for i in outline.size():
			var j := (i + 1) % outline.size()
			var p := x * outline[i].x + z * outline[i].y
			var q := x * outline[j].x + z * outline[j].y
			var u := b + p * taper
			var v := b + q * taper
			quad(a + p, u, v, a + q, col)
			if hole.is_empty():
				tri(a, a + p, a + q, col)
				tri(b, v, u, col)
			else:
				var r := x * hole[i].x + z * hole[i].y
				var s := x * hole[j].x + z * hole[j].y
				quad(a + r, a + p, a + q, a + s, col)
				quad(b + s, v, u, b + r, col)
				quad(a + s, b + s, b + r, a + r, col.darkened(0.24))

	func rect(w: float, h: float, bevel: float) -> PackedVector2Array:
		w *= 0.5
		h *= 0.5
		if bevel <= 0:
			return PackedVector2Array([Vector2(w,h), Vector2(-w,h), Vector2(-w,-h), Vector2(w,-h)])
		var k := minf(bevel, minf(w, h) * 0.95)
		return PackedVector2Array([Vector2(w,h-k), Vector2(w-k,h), Vector2(k-w,h),
			Vector2(-w,h-k), Vector2(-w,k-h), Vector2(k-w,-h), Vector2(w-k,-h), Vector2(w,k-h)])

	func bar(a: Vector3, b: Vector3, w: float, h: float, col: Color, bevel := 0.0) -> void:
		sweep(a, b, rect(w, h, bevel), col)

	func box(c: Vector3, size: Vector3, col: Color, bevel := 0.0) -> void:
		var offset := Vector3.UP * size.y * 0.5
		bar(c - offset, c + offset, size.x, size.z, col, bevel)

	func tube(a: Vector3, b: Vector3, radius: float, col: Color, sides := 12, bore := 0.0, taper := 1.0) -> void:
		var outline := PackedVector2Array()
		var hole := PackedVector2Array()
		for i in sides:
			var p := Vector2.from_angle(TAU * float(i) / sides)
			outline.append(p * radius)
			if bore > 0.0:
				hole.append(p * bore)
		sweep(a, b, outline, col, hole, taper)

	func ring(start: float, stop: float, radius: float, bore: float, col: Color, height := 0.0, taper := 1.0) -> void:
		tube(Vector3(0,start,height), Vector3(0,stop,height), radius, col, 16, bore, taper)

	func rivet(x: float, y: float, z: float, size := 3.0) -> void:
		var c := Vector3(x,y,z)
		var d := Vector3.RIGHT * signf(x)
		tube(c - d, c + d * 1.5, size, STEEL, 8)
		tube(c + d * 1.5, c + d * 1.8, size * 0.54, BLACK, 6)

	func mount(length: float) -> void:
		box(Vector3(0,0,-2), Vector3(25,length+8,12), GRAPHITE, 3)
		box(Vector3(0,0,5), Vector3(34,length,10), GUNMETAL, 3)
		for side in [-1.0, 1.0]:
			for i in [-1.0, 1.0]:
				rivet(17 * side, length * 0.33 * i, 5)

	func dot() -> void:
		mount(46)
		box(Vector3(0,-2,12), Vector3(39,56,10), BLACK, 3)
		# Chamfered hood with a coated inside rim. Reticle is drawn by the HUD.
		var outer := rect(43, 37, 8)
		var inner := rect(35, 29, 6)
		sweep(Vector3(0,-20,32), Vector3(0,8,32), outer, GRAPHITE, inner)
		sweep(Vector3(0,-21,32), Vector3(0,-20,32), rect(41,35,7), GUNMETAL, inner)
		sweep(Vector3(0,6,32), Vector3(0,8.5,32), inner, GLASS, rect(33.5,27.5,5))
		for side in [-1.0, 1.0]:
			var x: float = 18 * side
			bar(Vector3(x,-2,12), Vector3(x,-3,27), 7, 28, GRAPHITE, 2)
			rivet(21.5 * side,-6,22)
			box(Vector3(13 * side,-30.4,13), Vector3(4,1,1.5), PAPER)
		tube(Vector3(0,17,15), Vector3(0,17,20), 8, GUNMETAL, 10)
		box(Vector3(0,17,20.3), Vector3(2,10,1), BLACK)
		box(Vector3(-6,-30.5,13), Vector3(3,1.2,2), RED)
		box(Vector3(0,-30.5,13), Vector3(4,1.2,2), BRASS)

	func prism() -> void:
		mount(76)
		box(Vector3(0,0,14), Vector3(29,69,15), GRAPHITE, 4)
		ring(-53,49,21,17,GRAPHITE,35)
		ring(-66,-53,26,18,RUBBER,35,0.90)
		ring(-65,-62,18.1,16.7,GLASS,35)
		ring(-62,-57,26.5,24,BLACK,35)
		ring(-52,-48,23,20,BRASS,35)
		ring(-46,-33,24,20,RUBBER,35)
		for n in 16:
			var d := Vector3(cos(TAU*n/16),0,sin(TAU*n/16))
			var c := Vector3(0,-39.5,35) + d * 24
			tube(c - Vector3.UP * 5.5, c + Vector3.UP * 5.5, 1.3, GUNMETAL, 5)
		ring(35,48,22,20,BLACK,35,1.22)
		ring(48,70,26.8,19,GUNMETAL,35)
		ring(66,71,27.5,18,BLACK,35)
		ring(67,69,18,16.5,GLASS,35)
		for d in [Vector3.BACK, Vector3.RIGHT]:
			var c := Vector3(0,3,35)
			tube(c + d * 18, c + d * 28, 11, BLACK)
			tube(c + d * 25, c + d * 32, 13, GUNMETAL)
			tube(c + d * 32, c + d * 33, 9, GRAPHITE)
		box(Vector3(0,3,68.5),Vector3(2,13,1),PAPER)
		box(Vector3(0,-9,64),Vector3(1.5,2,5),BRASS)

	func grip(angled: bool) -> void:
		var length := 96 if angled else 54
		box(Vector3.ZERO, Vector3(30,length,15), GUNMETAL, 4)
		box(Vector3(0,0,-8), Vector3(35,length-6,11), BLACK, 3)
		for side in [-1.0, 1.0]:
			for i in [-1.0, 1.0]:
				rivet(17 * side, length * 0.32 * i,-8)
		if angled:
			# Open triangular hand stop with ribs perpendicular to the grip.
			var a := Vector3(0,-44,-12)
			var b := Vector3(0,31,-49)
			bar(a,b,34,19,GRAPHITE,6)
			bar(Vector3(0,38,-10),b,32,17,GRAPHITE,5)
			for i in 6:
				var p := a.lerp(b,0.16 + i * 0.123) + Vector3(0,-4,-8.3)
				bar(p,p + Vector3(0,4,-2),30,4,RUBBER,1.4)
			box(Vector3(0,31,-48),Vector3(38,23,16),RUBBER,5)
			for side in [-1.0,1.0]:
				rivet(19 * side,31,-48,4)
			return
		var d := Vector3(0,-0.115,-1)
		tube(d * 10,d * 27,21,GRAPHITE,10,0,0.83)
		tube(d * 26,d * 96,17,RUBBER)
		for i in 7:
			tube(d * (28 + i*9), d * (32 + i*9),18.5,GRAPHITE)
		tube(d * 92,d * 100,17,GRAPHITE,12,0,1.24)
		tube(d * 100,d * 104,21,BLACK)
		tube(d * 104,d * 105,14,GUNMETAL)
		tube(d * 105,d * 106,5,BLACK,6)

	func brake() -> void:
		ring(-9,11,17,7,GRAPHITE)
		ring(0,6,18,16,STEEL)
		ring(11,15,17,7,BLACK,0,1.16)
		# Open side ports, with two continuous bridges.
		for side in [-1.0,1.0]:
			box(Vector3(0,39,14*side),Vector3(21,52,8),GRAPHITE,3)
		for i in 3:
			ring(24+i*15,30+i*15,19.5,9,GUNMETAL)
		ring(60,66,19.5,8,GRAPHITE,0,0.9)

	func can() -> void:
		ring(-17,4,18,8,BLACK)
		ring(-12,-2,20,17,GRAPHITE)
		ring(4,12,18,8,GUNMETAL,0,1.24)
		ring(12,35,22.5,8,GRAPHITE)
		for i in 3:
			ring(13+i*7,16+i*7,23.5,22,RUBBER)
		ring(35,38,22,8,BRASS)
		ring(38,151,22.5,8,RUBBER)
		for i in 12:
			var c := Vector3(cos(i*TAU/12),0,sin(i*TAU/12)) * 22
			tube(c + Vector3.UP*50,c + Vector3.UP*133,1.3,GRAPHITE,5)
		ring(143,146,23,22,BLACK)
		ring(151,162,22.5,8,GRAPHITE,0,0.90)
		ring(162,169,20,7,GUNMETAL)
		ring(166,169.3,16,6,BLACK)
		for i in 6:
			var p := Vector3(cos(i*TAU/6)*12,169.3,sin(i*TAU/6)*12)
			tube(p,p + Vector3.UP*0.3,1.7,GRAPHITE,6)

	func side_mount(side: float) -> void:
		box(Vector3(4 * side,0,0), Vector3(20,47,24), BLACK, 4)
		box(Vector3(9 * side,0,0), Vector3(11,60,16), GUNMETAL, 3)
		for i in [-1.0,1.0]:
			rivet(14 * side,25 * i,0)

	func laser() -> void:
		side_mount(1)
		box(Vector3(23,0,0), Vector3(26,73,30), TAN, 6)
		box(Vector3(23,-34,0), Vector3(27,11,31), GRAPHITE, 5)
		box(Vector3(23,-41,0), Vector3(18,4,19), RUBBER, 4)
		box(Vector3(23,-43.5,0), Vector3(8,1,2), RED)
		for y in [-21,20]:
			rivet(36,y,0)
		for i in 4:
			box(Vector3(36,i*5-8,-2),Vector3(2,2,11),GRAPHITE)
		tube(Vector3(23,6,13),Vector3(23,6,19),10,BLACK,10)
		tube(Vector3(23,6,19),Vector3(23,6,20),7,GUNMETAL,10)
		box(Vector3(23,6,20.5),Vector3(10,2,1.2),PAPER)
		tube(Vector3(23,35,0),Vector3(23,47,0),12,GRAPHITE)
		tube(Vector3(23,43,0),Vector3(23,48,0),9,BLACK,10)
		tube(Vector3(23,48,0),Vector3(23,48.5,0),5,RED,10)

	func light() -> void:
		side_mount(-1)
		var c := Vector3(-23,0,0)
		var d := Vector3.UP
		tube(c-d*44,c+d*30,14,GRAPHITE)
		tube(c-d*51,c-d*43,12,BLACK)
		tube(c-d*54,c-d*51,8,RUBBER)
		for i in 4:
			tube(c-d*(42-i*6),c-d*(39-i*6),15,GUNMETAL)
		tube(c-d*13,c+d*13,16,BLACK)
		rivet(-39,0,0,4)
		tube(c+d*25,c+d*29,15,BRASS)
		tube(c+d*29,c+d*39,15,GUNMETAL,12,0,1.32)
		tube(c+d*39,c+d*58,20,GRAPHITE,16,15)
		tube(c+d*42,c+d*45,21,BLACK,16,19)
		tube(c+d*55,c+d*60,20.5,BLACK,16,16)
		tube(c+d*45,c+d*58,15,STEEL,16,6)
		tube(c+d*45,c+d*58.4,6,PAPER,10)

	func wrap() -> void:
		# Overlapping diagonal bands, following the rake of the grip.
		var d := Vector3(0,0.245,1)
		bar(d * -62,d * 13,38,55,RUBBER,10)
		for i in 6:
			var h := -61 + i * 12
			var col := TAN if i % 2 == 0 else TAN.darkened(0.10)
			bar(d * h,d * (h+11),40,57,col,11)
			var rear := d * h + Vector3(0,-22,10)
			var front := d * h + Vector3(0,23,1)
			bar(rear,front,40.8,3,TAN.darkened(0.32),1)
		bar(d * 10,d * 15,41,58,BLACK,11)
		bar(d * -64,d * -59,41,58,BLACK,11)

	func pad() -> void:
		box(Vector3(0,4,0), Vector3(42,26,125), GRAPHITE, 10)
		box(Vector3(0,-12,0), Vector3(45,14,128), BLACK, 12)
		box(Vector3(0,-22,0), Vector3(44,10,126), RUBBER, 11)
		for i in 10:
			box(Vector3(0,-28,i*12-54),Vector3(34,3,6),GRAPHITE,2)
		for side in [-1.0,1.0]:
			rivet(21 * side,5,-43,4)
			rivet(21 * side,5,43,4)
			for i in 4:
				box(Vector3(21.5 * side,3,i*13-19.5),Vector3(2,13,6),BLACK)

	func cheek() -> void:
		for i in [-1.0,1.0]:
			box(Vector3(0,38*i,-6),Vector3(44,19,34),GUNMETAL,5)
			for side in [-1.0,1.0]:
				rivet(22 * side,38*i,-14,4)
		box(Vector3(0,0,11),Vector3(51,126,18),BLACK,7)
		box(Vector3(0,0,21),Vector3(54,132,22),RUBBER,9)
		for i in [-1.0,1.0]:
			box(Vector3(26*i,0,20),Vector3(3,114,5),GRAPHITE)
			box(Vector3(27*i,42,20),Vector3(2,14,4),BRASS)

	func well() -> void:
		# The opening stays clear for the animated Lynx magazine.
		var bore := rect(34,48,3)
		sweep(Vector3(0,0,16),Vector3(0,0,8),rect(49,63,5),GRAPHITE,bore)
		sweep(Vector3(0,0,8),Vector3(0,0,-6),rect(49,63,5),GUNMETAL,bore,1.17)
		sweep(Vector3(0,0,-6),Vector3(0,0,-10),rect(58,75,6),BLACK,rect(39,56,5))
		for side in [-1.0,1.0]:
			rivet(26 * side,0,2,3.5)
			box(Vector3(29 * side,0,-8),Vector3(1,18,2),BRASS)

	func finish() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 0.62
		material.metallic = 0.22
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0,material)
		return mesh


# Local receiver and rail stations from rest-pose mesh bins (including skinning).
# [optic Y, top Z, grip Y, underside Z, rail half-width, rail Y, butt Y, centre Z]
# Stock and custom guns can share an item ID, but retain their own furniture.
const MOUNTS := {
	"claw":    [48,136,271,65,28,325,-195,51],
	"regent":  [ 14,90,99,28,18,129,0,0],
	"kestrel": [ 90,118,345,31,31,463,-310, 21],
	"lynx":    [ 30,104,178,26,31,178,-107, 38],
	"argus":   [106,122,404,27,31,705,-346,  3],
	"aks":     [ 80,120,319,40,24,386,-322, 15],
	"aks_gl":  [ 80,120,319,40,25,365,-354,  0],
	"akms":    [ 80,120,324,33,26,373, -58, 11],
	"bubenka": [ 18,123,365,45,28,400,-382, -2],
	"devyatka":[ 61,113,249,42,27,302,-376,  0],
	"asa":     [ 47,111,242,47,20,285,-335,-21],
	"izh":     [ 90,105,291,18,33,377, -87, -5],
	"kedr":    [ 31, 91,176,33,23,176, -84, 32],
	"pps":     [ 86,105,353,56,22,408, -94, 37],
	"samo":    [ 25, 98,136,13,26,179,-218, 73],
	"suchka":  [ 34,120,306,38,29,364,-322, 15],
	"svds":    [ 90,110,390,49,24,558,-347,  1],
	"kiparis": [ 47,106,200,55,23,227,-404, 11],
	"ppn":     [109, 85,193,41,22,235,-366, 40],
	"groza":   [ 27,154,156, 0,34,218,-394, 43],
	"toz":     [ 68, 68,195, 0,39,221,-185,-35],
	"hunter":  [ 87,161,337,12,24,411,-395,-52],
	"mp":      [ 96,136,271,65,26,304,-195, 51],
	"pm":      [ 17, 80, 76,16,13, 89,   0,  0],
	"pb":      [ 17, 84, 76,16,14, 85,   0,  0],
	"tt":      [ 21, 78, 79,16,12,109,   0,  0],
	"aps":     [ 26, 84, 96,16,16,118,   0,  0],
	"sw":      [ 22, 86,104,16,15,116,   0,  0],
	"snubnose":[ 53, 81, 84,16,12,102,   0,  0],
	"revolver":[ 57, 93,105,16,11,125,   0,  0],
}
const SIDEARMS := ["regent","pm","pb","tt","aps","sw","snubnose","revolver"]

static func _mesh(id: String) -> ArrayMesh:
	if _meshes.has(id):
		return _meshes[id]
	var p := Parts.new()
	match id:
		"dot": p.dot()
		"prism": p.prism()
		"vertical", "angled": p.grip(id == "angled")
		"brake": p.brake()
		"can": p.can()
		"laser": p.laser()
		"light": p.light()
		"wrap": p.wrap()
		"pad": p.pad()
		"cheek": p.cheek()
		"well": p.well()
		_: return null
	var mesh := p.finish()
	_meshes[id] = mesh
	return mesh

## Unparented shop model, no active lights or scripts.
static func preview(id: String) -> Node3D:
	var mesh := _mesh(id)
	if not mesh:
		return null
	var root := Node3D.new()
	root.name = "FK_" + id
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = mesh
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(body)
	return root

static func _marker(root: Node3D, label: String, mm: Vector3, frame := Basis.IDENTITY) -> void:
	var marker := Marker3D.new()
	marker.name = label
	marker.transform = Transform3D(frame, mm * 0.001)
	root.add_child(marker)

## Off-tree construction works for shop weapons. Keep the root unscaled so its
## marker bases can be used directly by the hand, sight and muzzle controllers.
static func build(w: Weapon, id: String) -> Node3D:
	var gun := str(w.get_meta("fk_model",""))
	if not MOUNTS.has(gun):
		gun = str(w.get_meta("fk_base",w.id))
	var muzzle := w.get_node_or_null("muzzle_point") as Node3D
	if not muzzle or not MOUNTS.has(gun):
		return null
	var root := preview(id)
	if not root:
		return null
	var m: Array = MOUNTS[gun]
	var body := root.get_node("Body") as MeshInstance3D
	var pistol := gun in SIDEARMS
	var short_rail := gun in ["lynx","kedr","samo"]
	var size := Vector3.ONE
	var at := Vector3.ZERO
	match id:
		"dot", "prism":
			if pistol:
				size *= 0.76
			at = Vector3(0,m[0],m[1])
			var eye := Vector3(0,-21,32) if id == "dot" else Vector3(0,-66,35)
			_marker(root,"Eye",eye * size)
		"vertical", "angled":
			var hand := w.get_node_or_null("offhand_point") as Marker3D
			at = Vector3(0,m[2],m[3])
			if short_rail:
				size.y = 0.61 if id == "angled" else 0.90
			var grip := Vector3(0,-6,-56) if id == "vertical" else Vector3(0,-3,-35)
			# The native offhand marker tracks the wrist on the left of the
			# palm. Preserve its handed pose for the game's mirrored marker.
			var wrist := Vector3(-51,-26,-5)
			if hand:
				wrist.x = clampf(hand.position.x * 1000,-63,-44)
			_marker(root,"Support",grip * size + wrist,hand.basis if hand else Basis.IDENTITY)
		"can", "brake":
			at = muzzle.position * 1000
			root.basis = muzzle.basis
			if pistol:
				size *= 0.75
			elif short_rail:
				size *= 0.88
			_marker(root,"Tip",Vector3(0,169 if id == "can" else 66,0) * size)
		"laser", "light":
			var is_laser := id == "laser"
			var side := 1.0 if is_laser else -1.0
			at = Vector3(m[4] * side,m[5],muzzle.position.z * 1000)
			if pistol:
				size *= 0.68
			elif short_rail:
				size *= 0.82
			if is_laser:
				_marker(root,"Emitter",Vector3(23,50,0) * size)
			else:
				var beam := SpotLight3D.new()
				beam.name = "Light"
				beam.position = Vector3(-23,62,0) * size * 0.001
				beam.rotation.x = PI * 0.5 # Spotlight -Z to weapon +Y.
				beam.light_color = Color("fff4dc")
				# Keep a usable pool at street distances without an extreme hotspot
				# on nearby walls. The weapon carries the emitter and the shadow.
				beam.light_energy = 7.0
				beam.light_indirect_energy = 0.0
				beam.spot_attenuation = 0.62
				beam.spot_range = 29.0
				beam.spot_angle = 24.0
				beam.spot_angle_attenuation = 1.2
				beam.shadow_enabled = true
				beam.visible = false
				root.add_child(beam)
		"wrap":
			if pistol:
				size = Vector3(0.95,1.06,0.90)
				at.y = -20
			if gun in ["snubnose","revolver"]:
				at.y = -36
			elif gun == "hunter":
				at = Vector3(0,-85,-12)
				root.rotation.x = -0.64
			elif gun == "toz":
				at = Vector3(0,-90,-18)
				root.rotation.x = -0.83
		"pad":
			at = Vector3(0,m[6],m[7])
			if gun == "lynx":
				size = Vector3(0.81,0.90,0.68)
			elif gun in ["mp","kiparis","ppn","asa"]:
				size.z = 0.84
			elif gun in ["hunter","bubenka","svds","argus"]:
				size.z = 1.19
		"cheek":
			at = Vector3(0,-201,94) if gun == "argus" else Vector3(0,-192,95)
		"well":
			var mag := w.get_node_or_null("magazine_point") as Node3D
			at = mag.position * 1000 if mag else Vector3(0,107,-20)
	root.position = at * 0.001
	body.scale = size
	w.add_child(root)
	return root
