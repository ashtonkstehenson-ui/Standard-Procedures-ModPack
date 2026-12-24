extends RefCounted
## Field Kit sidearms, shotguns and melee items. Models use the native Item
## frame. The game owns the actions, physical magazine, shells and hit tests.

static var _cache: Dictionary = {}


static func build(w: Item, key: String) -> Node3D:
	var model := _assemble(key, w)
	w.add_child(model)
	return model


static func preview(key: String) -> Node3D:
	return _assemble(key, null)


static func _assemble(key: String, item: Item) -> Node3D:
	var model := Node3D.new()
	model.name = "FieldKitModel"
	if not _cache.has(key):
		var draw := Artisan.new()
		var parts := {}
		match key:
			"rook", "hush":
				var heavy := key == "hush"
				draw.pistol_frame(heavy)
				parts["Body"] = draw.finish()
				draw.slide(heavy)
				parts["ChargingHandle"] = draw.finish()
				draw.pistol_mag(heavy)
				parts["Magazine"] = draw.finish()
			"regent":
				draw.regent()
				parts["Body"] = draw.finish()
				draw.regent_slide()
				parts["ChargingHandle"] = draw.finish()
				draw.pistol_mag(false,true)
				parts["Magazine"] = draw.finish()
			"bison":
				draw.bison()
				parts["Body"] = draw.finish()
				draw.pump()
				parts["ChargingHandle"] = draw.finish()
			"sable":
				draw.sable()
				parts["Body"] = draw.finish()
				draw.twin_barrels()
				parts["Barrels"] = draw.finish()
			"talon":
				draw.talon()
				parts["Body"] = draw.finish()
			"cobalt":
				draw.cobalt()
				parts["Body"] = draw.finish()
			_:
				push_error("Unknown Field Kit model " + key)
				return model
		_cache[key] = parts
	for part in _cache[key]:
		if part == "Magazine" and item != null:
			continue
		var piece: MeshInstance3D
		if part == "Barrels" and item is Barrel:
			var follower := BreechFollower.new()
			follower.gun = item
			follower.process_priority = 60
			piece = follower
		else:
			piece = MeshInstance3D.new()
		piece.name = part
		piece.mesh = _cache[key][part]
		model.add_child(piece)
	return model


# The native Barrel enumerates its immediate children as live chambers.
# Read the animated pivot after pose evaluation, leaving that subtree intact.
class BreechFollower extends MeshInstance3D:
	const REST := Vector3(0.000002, 0.176767, 0.015342)
	var gun: Barrel
	var rail: Node3D
	var rail_rest := Transform3D.IDENTITY
	var initialized := false

	func _process(_dt: float) -> void:
		if not is_instance_valid(gun) or not is_instance_valid(gun.barrel):
			return
		if not is_instance_valid(rail):
			rail = gun.get_node_or_null("FK_light") as Node3D
			if not rail:
				rail = gun.get_node_or_null("FK_laser") as Node3D
			if rail:
				rail_rest = rail.transform
		var pose := gun.global_transform.affine_inverse() * gun.barrel.global_transform
		# A newly instantiated skeleton has not evaluated its rest pose yet.
		if not initialized:
			if pose.origin.y < 0.05:
				return
			initialized = true
		var frame := pose.basis.orthonormalized()
		transform = Transform3D(frame, pose.origin - frame * REST)
		if is_instance_valid(rail):
			rail.transform = transform * rail_rest


class Artisan extends "guns.gd".Modeler:
	const SIDE_COPPER := Color("aa7148")
	const BRONZE := Color("936144")
	const CHALK := Color("d8d3c6")
	const SIDE_MARINE := Color("252425")
	const COBALT := Color("39628b")
	const SIGNAL := Color("c8bc91")
	const WINE := Color("663d27")
	const PLUM := Color("452d20")
	const CYAN := Color("65b1c0")
	const SATIN := Color("9d9990")
	const POLISH := Color("b9b7b1")
	const PEWTER := Color("736f69")
	const GILT := Color("aa7f3d")

	func _metal(color: Color) -> bool:
		return super(color) or color in [BRONZE, SIDE_COPPER, SATIN, POLISH, PEWTER, GILT]

	# Sleeve with a real open rear, so that the two loaded shells remain
	# visible when the break action opens. Points follow the +Y barrel axis.
	func _shell_sleeve(c: Color, x: float, y0: float, y1: float, z: float, outer: float, bore: float) -> void:
		var rear := PackedVector3Array()
		var front := PackedVector3Array()
		var rim := PackedVector3Array()
		var lip := PackedVector3Array()
		for i in 16:
			var a := TAU * (i + 0.5) / 16.0
			var d := Vector3(cos(a),0,-sin(a))
			rear.append(Vector3(x,y0,z) + d * outer)
			front.append(Vector3(x,y1,z) + d * outer)
			rim.append(Vector3(x,y0,z) + d * bore)
			lip.append(Vector3(x,y1,z) + d * bore)
		_join(rear,front,c)
		_join(lip,rim,VOID)
		_join(rim,rear,BOLT)
		_join(front,lip,EDGE)

	func _blade_sight(y: float, z: float, accent: Color) -> void:
		_shape(GRIP, 7, [y-4,z-2, y+9,z-2, y+6,z+3, y-4,z+6], 1)
		_round(accent, Vector3(0,y-4.4,z+3), Vector3(0,y-3,z+3), 1.6, 8)

	func _notch(y: float, z: float, accent: Color) -> void:
		_box(RUBBER, 24, y,y+15, z-2,z+2, 0,1)
		for s: float in SIDES:
			_shape(GRIP, 8, [y,z+1, y+15,z+1, y+9,z+7, y,z+7], 1,8*s)
			_round(accent, Vector3(8*s,y-0.4,z+4), Vector3(8*s,y+1,z+4), 1.6, 8)

	func _trigger(y: float, base_z: float, h: float, accent: Color) -> void:
		_shape(STEEL, 9, [y+2,h, y-5,base_z+17, y-2,base_z+9, y+5,base_z+7, y+1,base_z+16, y+12,h], 1.1)
		_shape(accent, 3.2, [y+9,h-6, y+2,base_z+17, y+4,base_z+14, y+13,h-6])

	func pistol_frame(heavy: bool) -> void:
		var z := 74.135 if heavy else 69.164
		var length := 183.627 if heavy else 139.709
		var width := 31.0 if heavy else 29.0
		var h := 53.0 if heavy else 49.0
		var heel := -76.0 if heavy else -63.0
		var tint := STORM if heavy else STEEL
		var panel := SIDE_MARINE if heavy else WINE
		var guard := 78.0 if heavy else 65.0
		# Curved backstrap and inset grip panels. The floorplate and slide
		# remain separate parts driven by the original weapon animations.
		_shape(tint, width, [-57,heel+1, -7,heel, 11,6, 18,34, -3,45, -38,39, -41,9, -54,heel+20], 6)
		_shape(tint, width-1, [-59,h-5, -57,h-11, -42,23, 36,28, 65,33, length-31,37, length-18,h+3, -51,h+3], 4.5)
		_box(GRIP, width-4, -43,length-16, h,h+5, 0,1.5)
		_shape(tint, 15,[4,3, 19,0, guard-15,0, guard,13, guard+3,37,
			guard-4,37, guard-6,15, guard-18,6, 19,6, 4,10],2)
		_trigger(31 if heavy else 26,1,35,EDGE)
		if heavy:_rail(guard+1,length-24,33,true)
		for s: float in SIDES:
			var x := width * 0.5 * s
			_shape(panel, 7.5, [-55,heel+6, -11,heel+4, 4,11, -7,27, -32,24, -47,heel+36], 3.2,x-s*1.6)
			if heavy:
				for i in 4:
					var a := -45 + i*2.6
					var b := heel + 19 + i*11.5
					_shape(GRIP, 1, [a,b, a+25,b+5, a+25,b+7, a,b+2], 0,x+2.3*s)
			_pin(x+2*s,-23,15,2.6)
			_pin(x+2*s,-33,heel+16,2.6)
			_pin(x,18,39,2.1)
			_disc(STEEL, x-3*s,x+2*s, 5,19, 4.6)
			_shape(STEEL,5, [-35,36, -30,34, -10,36, -9,40, -30,43],1.7,x)
			_disc(RED, x-2*s,x+1*s,-14,45,1.65)
		_tube(STEEL, length-63,length-3, z,9.2)
		_tube(EDGE, length-10,length-2, z,9.9)
		_shell_sleeve(GRIP,0,length-2,length,z,9.3,6.5)
		_tube(VOID, length-2.2,length-1.95, z,6.7)
		if heavy:
			_shape(STEEL, 11, [-66,45, -52,47, -58,73, -68,79, -73,76, -65,63], 1.8)
			_disc(VOID,-6,6, -65,72,3.5)
			_shape(STORM, 28, [-72,45, -66,40, -42,33, -40,46, -69,51], 2)

	func _slide_shell(tint:Color, rear:float, nose:float, base:float, top:float, width:float, rise:float) -> void:
		# Shoulders roll around the barrel. Keep the cheeks flat for the
		# slide catch, serrations and port, and give the end caps hard normals.
		var section := PackedVector2Array([Vector2(width,base+3),Vector2(width-3,base),
			Vector2(3-width,base),Vector2(-width,base+3)])
		var faces := PackedVector3Array()
		for i in 9:
			var a := PI * i / 8.0
			section.append(Vector2(-width*cos(a), top-rise+rise*sin(a)))
			faces.append(Vector3(-rise*cos(a),0,width*sin(a)).normalized())
		var back := PackedVector3Array()
		var front := PackedVector3Array()
		var fan := PackedInt32Array()
		for i in section.size():
			var p := section[i]
			back.append(Vector3(p.x,rear,p.y))
			front.append(Vector3(p.x,nose,p.y))
			if i>=2:fan.append_array(PackedInt32Array([0,i-1,i]))
		for i in section.size():
			var j := (i + 1) % section.size()
			_quad(back[i],back[j],front[j],front[i],tint)
			if i>=4 and j>0:
				normals[-4]=faces[i-4]
				normals[-3]=faces[j-4]
				normals[-2]=faces[j-4]
				normals[-1]=faces[i-4]
		_cap(back,Vector3.DOWN,tint,fan,true)
		_cap(front,Vector3.UP,tint,fan,false)

	func slide(heavy: bool) -> void:
		var y := 177.0 if heavy else 133.0
		var z := 84.0 if heavy else 80.0
		var x := 16.0 if heavy else 13.0
		var lower := 54.0 if heavy else 50.0
		var rear := -58.0 if heavy else -52.0
		var tint := STORM if heavy else STEEL
		var accent := SIDE_COPPER if heavy else SIGNAL
		var port := 40 if heavy else 34
		_slide_shell(tint, rear,y,lower,z,x,7.0 if heavy else 11.0)
		_notch(rear+5,z,CHALK)
		_blade_sight(y-17,z,accent)
		_plate(VOID, 1.2, port-15,port+16, z-21,z-10, 2,x)
		_plate(BOLT, 1.5, port-13,port+14, z-19,z-11, 1.8,x+0.4)
		_box(GRIP, 0.9, port+8,port+10, z-19,z-11, x+1.1)
		# The rear striker plate remains visible from the player's camera.
		_plate(GRIP, 15,rear-1.3,rear+2, lower+4,z-6,1.1)
		_tube(STEEL,rear-1.6,rear,lower+14,3.8)
		for s: float in SIDES:
			for i in (5 if heavy else 3):
				var a := rear + 6 + 5*i
				_shape(RUBBER, 1.2, [a,lower+4, a+2.6,lower+4, a+7,z-10, a+4,z-10], 0,x*s)
			if heavy:
				for i in 4:
					var a := 124 + i*9
					_shape(RUBBER, 1.2, [a,z-23, a+5,z-23, a+1,z-9, a-4,z-9], 0,x*s)
				_plate(EDGE,1.4,65,111,lower+6,lower+9,1.3,x*s)
		_tube(GRIP, y-2,y+0.5, lower+6,4.9)
		_tube(EDGE, y,y+1.0, lower+6,2.6)

	func pistol_mag(heavy: bool, magnum := false) -> void:
		var z := -76.0 if heavy else -63.0
		var h := 17.0 if heavy else 9.0
		_shape(STEEL, 24, [-52,z-4, -9,z-4, 4,22, -32,22], 2)
		_shape(GRIP, 34, [-60,z-h, -3,z-h, -4,z-1, -58,z+3], 1.6)
		for s: float in SIDES:
			_box(GILT if magnum else STEEL, 1.5, -53,-10, z-h+2,z-h+6, 17*s)

	func regent() -> void:
		# The fixed, eight-sided upper stays with the muzzle when the short
		# breech slides back. Its flats catch light even in the small shop icon.
		var cross_section := PackedVector2Array([
			Vector2(17,75), Vector2(17,57), Vector2(12,51), Vector2(-12,51),
			Vector2(-17,57), Vector2(-17,75), Vector2(-8,87), Vector2(8,87)])
		var flats := [SATIN,PEWTER,EDGE,PEWTER,SATIN,POLISH,SATIN,POLISH]
		var breech := PackedVector3Array()
		var crown := PackedVector3Array()
		var mouth := PackedVector3Array()
		for v in cross_section:
			breech.append(Vector3(v.x,60,v.y))
			crown.append(Vector3(v.x,188,v.y))
			mouth.append(Vector3(v.x*0.9,191,69.164+(v.y-69.164)*0.9))
		for i in 8:
			var j := (i+1)%8
			_quad(breech[i],breech[j],crown[j],crown[i],flats[i])
		var fan := PackedInt32Array([0,1,2, 0,2,3, 0,3,4, 0,4,5, 0,5,6, 0,6,7])
		_join(crown,mouth,PEWTER)
		_cap(mouth,Vector3.UP,SATIN,fan,false)
		_cap(breech,Vector3.DOWN,EDGE,fan,true)
		_shell_sleeve(STEEL,0,190.5,194,69.164,12.8,8.5)
		_tube(VOID,191,191.2,69.164,8.6)
		_tube(EDGE,26,63,69.164,11)
		# Fluted rib with a protected, high-contrast front blade.
		_box(PEWTER,16,60,183,86,90,0,1)
		for i in 7:
			_box(STEEL,16.3,71+i*13,75+i*13,88,90.3)
		_blade_sight(173,90,GILT)
		_shape(PEWTER,36,[-70,46, -64,38, -46,27, 69,27, 85,32, 157,32, 185,44, 185,52, -60,52],3)
		_shape(SATIN,37,[-64,44, -41,31, 78,31, 91,36, 161,36, 177,44, 175,49, -62,49],2)
		_rail(85,156,28,true)
		_tube(STEEL,156,184,43,5)
		_tube(BOLT,181,186,43,4)
		# PM palm and magazine seat. Leave the native floorplate exposed.
		_shape(STEEL,34,[-59,-62, -5,-63, 14,14, 27,33, -27,42, -44,26, -45,1],4)
		_shape(RUBBER,35,[-59,-61, -9,-63, 8,11, -4,27, -42,21],3)
		_shape(PEWTER,36,[-61,-62, -4,-64, -5,-56, -55,-53],1.6)
		_shape(SATIN,17,[5,-5, 65,-5, 81,9, 85,35, 76,34, 73,12, 62,3, 5,3],1.8)
		_trigger(34,-4,33,GILT)
		_shape(STEEL,11,[-65,41, -49,47, -61,78, -71,81, -77,74, -67,62],1.6)
		_disc(PEWTER,-6,6,-68,73,6)
		_disc(VOID,-6.2,6.2,-68,73,3.5)
		for s: float in SIDES:
			_shape(VOID,1.5,[-52,-50, -14,-51, 1,9, -12,18, -38,13],0.4,17.5*s)
			for i in 7:
				var y := -47+i*1.98
				var z := -46+i*7.8
				_shape(GRIP,1,[y,z, y+13,z+3, y+28,z, y+28,z+3, y+13,z+6, y,z+3],0,18.4*s)
			_disc(STEEL,18*s,19.2*s,-26,-15,10.6,16)
			_disc(GILT,19*s,19.5*s,-26,-15,9.3,16)
			_disc(VOID,19.3*s,19.7*s,-26,-15,7.9,16)
			_shape(GILT,0.6,[-30,-19, -21,-19, -20,-13, -23,-15, -26,-10, -29,-15, -32,-13],0,19.8*s)
			_pin(18*s,-35,-47,2.6)
			_pin(18*s,-19,10,2.6)
			_pin(18.5*s,28,40,3.1)
			_disc(GRIP,16*s,19*s,3,19,5.2)
			_disc(EDGE,19*s,19.6*s,3,19,3.4)
			_plate(STEEL,1.8,-23,13,36,44,2,18.6*s)
			_box(GILT,1,-20,-3,39,41,19.6*s)
			_plate(EDGE,1,73,176,59,65,2,17*s)
			_box(POLISH,1,77,171,60,61.5,17.6*s)
			for i in 3:
				var y := 149+i*11
				_shape(GRIP,1.2,[y,68, y+6,68, y+10,75, y+4,75],0,17*s)
			# Engrave .50 left to right on both faces of the rotating preview.
			var dot := 78 if s > 0 else 96
			var zero := 91 if s > 0 else 78
			var five := [82,68,89,68,89,72.4,84,72.4,84,74,89,74,89,75.5,82,75.5,82,71,87,71,87,69.5,82,69.5]
			if s < 0:
				for i in range(0,five.size(),2):
					five[i] = 176-five[i]
			_box(STEEL,1,dot,dot+2,68,70,17*s)
			_shape(STEEL,1,five,0,17*s)
			_plate(STEEL,1,zero,zero+7,68,75.5,1,17*s)
			_box(SATIN,1,zero+2,zero+5,69.5,74,17.2*s)

	func regent_slide() -> void:
		_shape(SATIN,38,[-60,55, -55,50, 60,50, 60,78, 51,87, -52,87, -60,79],3)
		_box(PEWTER,20,-53,58,85,90,0,1.4)
		_box(STEEL,13,-41,55,89,90.2)
		_notch(-52,90,CHALK)
		_plate(VOID,1.4,17,53,65,83,3,19)
		_plate(PEWTER,1.2,20,51,68,82,2,19.7)
		_box(STEEL,1,44,47,68,82,20.2)
		for s: float in SIDES:
			_box(POLISH,1,-52,56,54,56,19*s)
			for i in 7:
				var y := -49+i*5
				_shape(EDGE,1.2,[y,59, y+2.8,59, y+9,81, y+6.2,81],0,19*s)
			_disc(STEEL,18*s,21*s,-9,67,6.1)
			_shape(GRIP,2,[-12,62, 9,58, 14,62, 9,66, -8,71],0.7,21*s)
			_disc(GILT,21*s,22.5*s,-9,67,2.8)
			_disc(RED,19*s,19.8*s,2,73,2.2,8)

	func bison() -> void:
		# The stock IZH is held by the pistol grip and has no shoulder stock.
		# A short rear buffer keeps the space behind the hand clear.
		_grip(GRIP,14,85,-82)
		_shape(GRIP, 40, [-83,40, -59,29, 112,28, 138,36, 220,36, 231,62, 209,98, 7,98, -53,76, -83,65], 5)
		_shape(EARTH, 42, [-48,61, -13,42, 101,41, 123,51, 213,52, 223,67, 210,98, 1,98, -34,85], 4)
		_shape(SAND, 43, [-26,76, -4,65, 93,65, 108,93, 3,93], 2.4)
		_plate(GRIP, 43, -93,-68, 38,68, 6)
		_rail(7,205,105)
		_notch(10,105,CHALK)
		_plate(VOID, 1.6, 125,213, 65,91, 4,21)
		_plate(BOLT, 1.5, 129,208, 68,88, 3,21.7)
		_box(GRIP, 1.0, 148,153, 68,88, 22.6)
		_plate(BRONZE, 1.4, 129,200, 65,89, 4,-21)
		for s: float in SIDES:
			_pin(21*s,18,53)
			_pin(21*s,90,53)
			_pin(20*s,-58,56,5)
			_disc(RED,20*s,22*s, -16,49, 2.3,8)
			for i in 4:
				var y := 58 + i*9
				_shape(EARTH, 1, [y,70, y+4,70, y-2,88, y-6,88], 0,21.7*s)
		_stamp(22,3,73,CHALK,3)
		# Upper heat shield and the lower tube are fixed. Leave room for
		# the ribbed pump to travel rearward under the receiver.
		var z := 85.807
		_tube(GRIP,209,741,z,14.2)
		_tube(STEEL,196,632,50,15.5)
		_tube(RUBBER,588,652,50,17)
		_tube(EDGE,642,646,50,17.5)
		_tube(GRIP,652,657,50,14,10)
		_shape(STEEL, 35, [219,72, 495,72, 547,87, 538,103, 224,103], 4)
		_vents(235,3,31,88,17.5,23,5.0,EDGE)
		_vents(425,2,31,88,17.5,23,5.0,EDGE)
		# Side-rail adapter and a ribbed bridge between the tubes.
		for s: float in SIDES:
			_plate(GRIP, 15, 336,415, 71,101, 4,24*s)
			for i in 7:
				_box(STEEL, 4.5, 342+i*10,349+i*10, 74,98, 31*s,1)
			_pin(19*s,604,68,4)
		_plate(RUBBER, 37, 586,622, 31,105, 8)
		_tube(GRIP,681,730,z,15.4)
		_tube(EDGE,682,686,z,16)
		_shape(STEEL, 19, [678,97, 713,97, 700,112, 683,112], 2)
		_blade_sight(689,112,RED)
		_shell_sleeve(STEEL,0,730,749.283,z,16.1,11.5)
		_tube(VOID,729,731,z,11.7)

	func pump() -> void:
		_shape(RUBBER, 58, [221,32, 231,25, 399,25, 418,40, 418,56, 401,67, 229,67, 221,57], 7)
		_shape(EARTH, 60, [218,37, 229,24, 389,24, 410,40, 401,54, 228,59], 4)
		for s: float in SIDES:
			for i in 10:
				var y := 234 + i*16
				_shape(GRIP, 4.0, [y,32, y+7,32, y+14,53, y+6,53], 1.2,30*s)
			_pin(29*s,403,45,3.3)
		_rail(236,371,18,true)

	func sable() -> void:
		# Swept bird's-head grip. Chambers begin just ahead of the standing
		# breech at Y=99, with the hinge centred at Y=176.77 Z=15.34.
		_shape(PLUM, 39, [-184,-55, -160,-76, -53,-30, -30,1, 7,9, 18,47, -33,47, -75,21, -141,-21], 5)
		_shape(WINE, 42, [-171,-54, -156,-68, -62,-28, -31,8, -54,23, -133,-25], 4)
		_shape(GRIP, 42, [-187,-55, -167,-76, -154,-73, -169,-49, -178,-48], 2.6)
		for s: float in SIDES:
			_shape(PLUM, 1.8, [-145,-51, -118,-52, -61,-24, -42,4, -62,4], 0.6,21*s)
			for i in 6:
				var y := -131 + i*11
				var z := -46 + i*6
				_shape(WINE, 1.2, [y,z, y+4,z, y+16,z+13, y+12,z+13], 0,22*s)
			_pin(20*s,-154,-50,4)
		_shape(GRIP, 48, [-50,27, -28,5, 100,5, 111,22, 96,64, -11,64, -50,44], 4)
		_shape(STEEL, 73, [34,15, 67,4, 178,4, 189,13, 178,23, 105,23, 97,66, 49,66, 35,43], 3)
		_shape(GRIP, 18, [-44,13, -27,-30, -10,-39, 48,-39, 65,-24, 69,10, 61,10, 57,-21, 44,-31, -8,-31, -21,-25, -36,13], 1.5)
		_trigger(3,-36,11,SIDE_COPPER)
		_trigger(27,-36,11,EDGE)
		_rail(34,97,68)
		_notch(6,64,CHALK)
		_plate(RUBBER, 16, -39,6, 57,67, 3)
		_plate(BRONZE, 18, -47,-11, 63,71, 3)
		for s: float in SIDES:
			_disc(BRONZE, 35*s,39*s,177,15,11)
			_pin(39*s,177,15,5)
			_plate(PLUM, 2,46,90, 26,56, 6,36.8*s)
			_pin(37*s,54,34,3)
			_pin(37*s,81,49,3)
			_pin(24*s,-25,35,4)
			_box(SIDE_COPPER, 1.4,105,152, 12,15,36.6*s)
		_stamp(38,56,36,SIDE_COPPER,1)

	func twin_barrels() -> void:
		# Actual chamber centres measured in the native closed animation.
		for s: float in SIDES:
			var x := 20.76*s
			var z := 48.15
			_shell_sleeve(STEEL,x,99.5,184,z,20.4,17.8)
			_round(VOID,Vector3(x,182,z),Vector3(x,184,z),17.95,16)
			_round(GRIP,Vector3(x,184,z),Vector3(x,452,z),19.9,16,17.7)
			_round(STEEL,Vector3(x,391,z),Vector3(x,452,z),18.7,16)
			_round(BRONZE,Vector3(x,411,z),Vector3(x,415,z),19.2,16)
			_shell_sleeve(STEEL,x,452,474.84,z,19.4,13.4)
			_round(VOID,Vector3(x,450,z),Vector3(x,453,z),13.5,16)
			_plate(STEEL, 4,190,253, 36,58, 4,37*s)
			for i in 5:
				_box(GRIP, 3,196+i*11,203+i*11, 38,56,39*s)
		_shape(GRIP, 14, [101,44, 464,44, 464,59, 450,65, 101,65], 2)
		_shape(PLUM, 56, [187,4, 281,1, 339,13, 348,31, 193,33], 4)
		_shape(WINE, 61, [199,8, 278,3, 331,13, 332,26, 203,29], 3)
		for s: float in SIDES:
			for i in 7:
				var y := 212 + i*15
				_shape(PLUM, 1.7, [y,11, y+4,11, y+11,23, y+7,23], 0,30.4*s)
		_box(STEEL, 9,107,450, 64,67, 0,1.3)
		_blade_sight(443,67,SIDE_COPPER)

	func talon() -> void:
		# Native knife_A holds the grip vertically, rolled 30 degrees about
		# its long axis. Keep the cutting edge inside the original tip reach.
		_shape(STEEL, 11, [-12,-86, 12,-86, 14,-59, 10,43, -13,50, -15,12], 2)
		_shape(GRIP, 22, [-14,-77, 14,-77, 17,-45, 14,-12, 12,30, 16,39, -14,39, -18,4], 3.5)
		_shape(MOSS, 23, [-13,-71, 12,-69, 14,-41, 9,21, -2,33, -13,25, -16,-11], 3)
		_shape(GRIP, 25, [-13,-89, 12,-88, 18,-78, 13,-69, -14,-72, -17,-81], 3.3)
		_shape(STEEL, 24, [-17,30, 15,30, 29,44, 25,52, -19,48, -24,40], 2.4)
		_box(BRONZE, 23,-15,16, 29,33, 0,1.3)
		for s: float in SIDES:
			_pin(11.4*s,-1,16,3.7)
			_pin(11.4*s,0,-57,3.7)
			_disc(BOLT,12*s,13*s,2,-79,5.8)
			_disc(VOID,13*s,13.5*s,2,-79,3.7)
			for i in 6:
				var z := -46 + i*9
				_shape(RUBBER, 1.4, [-12,z, -4,z+6, 10,z+1, 10,z+5, -4,z+10, -12,z+4], 0,11.5*s)
		# A faceted drop point. Each cross section gives height, spine,
		# grind line, edge and half-thickness. Both faces have real bevels.
		var previous := PackedVector3Array()
		var facets := [BOLT,STEEL,EDGE,CHALK,CHALK,EDGE,STEEL]
		for section: Array in [[44,-13,6,16,3.3],[65,-13,4,18,3.3],[117,-13,5,18,3],
				[145,-12,5,16,2.35],[166,-7,2,8,1.4],[177.9,-3,-2,-1,0.2]]:
			var z: float = section[0]
			var back: float = section[1]
			var grind: float = section[2]
			var edge: float = section[3]
			var x: float = section[4]
			var ring := PackedVector3Array([
				Vector3(-x,back,z),Vector3(x,back,z),Vector3(x,grind,z),
				Vector3(x*0.3,edge-1.6*x,z),Vector3(0,edge,z),
				Vector3(-x*0.3,edge-1.6*x,z),Vector3(-x,grind,z)])
			if not previous.is_empty():
				for i in 7:
					var j := (i+1) % 7
					_quad(previous[i],previous[j],ring[j],ring[i],facets[i])
			previous = ring
		_cap(previous,Vector3.BACK,BOLT,PackedInt32Array([0,1,2, 0,2,3, 0,3,4, 0,4,5, 0,5,6]),false)
		for s: float in SIDES:
			_shape(VOID, 0.8, [-10,62, -5,58, -5,104, -10,118], 0,3.2*s)
			_box(OCHRE, 0.8, -10,-1, 53,55,3.4*s)
		for i in 5:
			_box(GRIP, 7,-14.5,-12, 68+i*6,71+i*6, 0,0.7)
		var hand := Basis(Vector3.BACK,PI/6.0)
		for i in verts.size():
			verts[i] = hand * verts[i] + Vector3(0,-0.009904,0)
			normals[i] = hand * normals[i]

	func _shaft(c: Color, start: float, end: float, radius: float, tip := -1.0) -> void:
		_round(c, Vector3(0,-19.965,start), Vector3(0,-19.965,end), radius, 14,tip)

	func cobalt() -> void:
		# Native PR-73 hurtcast is centred on Y=-19.965. The flexible-looking
		# wrist loop occupies the remaining space below the rigid handle.
		_shaft(RUBBER,-103,62,19)
		_shaft(GRIP,-104,-91,23,21)
		_shaft(COBALT,-94,-89,22)
		_shaft(STEEL,-89,-80,21,19)
		for i in 11:
			var z := -76 + i*11
			_shaft(GRIP,z,z+6,20.5)
			_shaft(RUBBER,z+5,z+6,20.6)
		_shaft(SIDE_MARINE,44,57,20,29)
		_shaft(RUBBER,57,65,30.5)
		_shaft(COBALT,65,69,30,26)
		_shaft(SIDE_MARINE,69,82,26,22)
		_shaft(SIDE_MARINE,82,277,22,19)
		_shaft(COBALT,92,141,22.6,22)
		_shaft(CYAN,98,102,22.7)
		for s: float in SIDES:
			_plate(SIDE_MARINE, 1.4, -30,-10, 110,134, 4,21.5*s)
			_pin(22*s,-20,121,3.5)
			for i in 6:
				_shape(GRIP, 1.5, [-29,156+i*13, -11,160+i*13, -11,165+i*13, -29,161+i*13], 0,(20.5-i*0.17)*s)
		_shaft(STEEL,256,270,20.5)
		_shaft(COBALT,270,274,20.8)
		_shaft(GRIP,274,286,20,17)
		_shaft(STEEL,286,404,15.6,14)
		_shaft(BOLT,292,296,15.9)
		_shaft(SIDE_MARINE,397,409,16.4,15)
		_shaft(EDGE,409,525,12.2,11.5)
		_shaft(COBALT,519,529,13,17)
		_shaft(RUBBER,529,540,17)
		_shaft(GRIP,540,545.2,17,12)
		_shaft(STEEL,-112,-102,10)
		_round(RUBBER,Vector3(0,-20,-109),Vector3(0,-20,-130),6)
		# Braided loop, drawn as two joined arcs with a small locking sleeve.
		var last := Vector3(0,-20,-128)
		for i in range(1,17):
			var a := TAU * i/16.0
			var p := Vector3(20*sin(a),-20+6*sin(2*a),-180+52*cos(a))
			_round(GRIP,last,p,3.2,6)
			last = p
		_shaft(COBALT,-129,-122,7)
