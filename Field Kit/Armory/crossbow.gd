extends RefCounted
## Original compact repeating crossbow. Local +Y points down the rail.
## The weapon keeps the MP grip, inventory, trigger and magazine animation.
const Parts = preload("attachments.gd").Parts
const CAM := Vector3(0.201,0.277,0.093)
const NOCK := Vector3(0,0.129,0.093)
static var _meshes := {}

static func _bake() -> void:
	if not _meshes.is_empty():return
	var draw := Frame.new()
	draw.chassis()
	_meshes.Body = draw.finish()
	draw.cartridge()
	_meshes.Magazine = draw.finish()
	_meshes.Limbs = _limbs()
	_meshes.Cam = _cam()
	_meshes.Bolt = _bolt()
	var cord := Parts.new()
	cord.tube(Vector3.ZERO, Vector3.UP*1000, 1.9, Color("302e2a"), 7)
	cord.tube(Vector3.ZERO, Vector3.UP*83, 2.3, Color("dfb660"), 7)
	_meshes["String"] = cord.finish()

static func _part(key: String) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = key
	piece.mesh = _meshes[key]
	return piece

# Same weapon-relative coordinates as the preview, for the live ammo module.
static func magazine() -> MeshInstance3D:
	_bake()
	return _part("Magazine")

static func build(w: Weapon, _key: String) -> Node3D:
	var model := _assemble(w)
	w.muzzle_point.position = Vector3(0,0.438,0.093)
	w.bullet_type = Bullet.TYPE.NAIL
	w.bullet_casing_effect_override = ""
	w.muzzle_light.light_cull_mask = 0
	w.add_child(model)
	return model

static func preview(_key: String) -> Node3D:
	return _assemble(null)

static func _assemble(w: Weapon) -> Node3D:
	_bake()
	var model := Mechanism.new()
	model.name = "FieldKitModel"
	model.gun = w
	model.add_child(_part("Body"))
	model.add_child(_part("Limbs"))
	if not w:model.add_child(magazine())
	model.loaded = _part("Bolt")
	# Bullet.display points along local +Z. Turn the same bolt onto the rail.
	model.loaded.rotation.x = -PI/2
	model.loaded.position = NOCK + Vector3.UP*0.163
	model.add_child(model.loaded)
	for side in [-1,1]:
		var wheel := _part("Cam")
		wheel.name = "CamLeft" if side<0 else "CamRight"
		wheel.position = Vector3(CAM.x*side,CAM.y,CAM.z)
		model.add_child(wheel)
		model.wheels.append(wheel)
		var string := _part("String")
		string.name = "CordLeft" if side<0 else "CordRight"
		model.add_child(string)
		model.cords.append(string)
	model.pose(0.0)
	return model

class Mechanism extends Node3D:
	var gun: Weapon
	var loaded: MeshInstance3D
	var wheels: Array[MeshInstance3D] = []
	var cords: Array[MeshInstance3D] = []
	var drawn := true
	var stroke := 1.0

	func _ready() -> void:
		if not is_instance_valid(gun):
			set_process(false)
			return
		drawn = gun.bullets_left>0
		loaded.visible = drawn
		gun.bullets_left_changed.connect(_on_charge)
		if not is_instance_valid(Globals.main) or not is_instance_valid(Globals.main.world):return
		var spawner = Globals.main.world.bullet_spawner
		if is_instance_valid(spawner) and not spawner.has_node("FK_BoltFlight"):
			var observer := Flight.new()
			observer.name = "FK_BoltFlight"
			observer.projectile = loaded.mesh
			observer.process_physics_priority = -100
			spawner.add_child(observer)

	# The native Item setter emits before writing the new count.
	func _on_charge() -> void:
		if gun.bullets_left>0:
			stroke = 0.0
			gun.muzzle_light.hide()

	func _process(delta: float) -> void:
		if not is_instance_valid(gun):return
		if stroke<1.0:
			stroke = minf(1.0,stroke+delta/maxf(0.15,gun.firing_speed))
			var release := smoothstep(0.0,0.085,stroke)
			pose(release*(1.0-smoothstep(0.11,0.92,stroke)))
		var ready_now := gun.bullets_left>0 and stroke>=0.92
		if ready_now!=drawn:
			drawn = ready_now
			loaded.visible = drawn

	func pose(advance: float) -> void:
		var nock := NOCK + Vector3.UP*(0.123*advance)
		for i in 2:
			var wheel := wheels[i]
			var dir := -1.0 if i==0 else 1.0
			wheel.rotation.z = dir*(0.32+advance*1.62)
			var toward := nock - wheel.position
			# Tangency on the rear side of the cam keeps the cable taut.
			var along := toward.normalized()
			var normal := Vector3(-along.y,along.x,0)*dir
			var cosine := 0.027 / toward.length()
			var end := wheel.position + 0.027*(along*cosine+normal*sqrt(1.0-cosine*cosine))
			var axis := end-nock
			var frame := Basis(axis.normalized().cross(Vector3.BACK),axis,Vector3.BACK)
			cords[i].transform = Transform3D(frame,nock)

# Native bullets are pooled. A single early observer per world recognizes
# the crossbow's own bolts, including recycled nodes, before the first ray.
# No extra raycasts, damage messages, physics bodies or replicated spawns.
class Flight extends Node:
	var projectile: Mesh
	func _physics_process(_dt: float) -> void:
		for entry in get_parent().spawned_objects:
			var b := entry.node as Bullet
			if not is_instance_valid(b) or b.stopped:continue
			if b.start_buffer==b.base_start_buffer:
				if b.has_meta("fk_claw_damage"):
					b.damage_multiplier = b.get_meta("fk_claw_damage")
					b.remove_meta("fk_claw_damage")
				if b.type==Bullet.TYPE.NAIL and is_instance_valid(b.owner_item) and b.owner_item.get_meta("fk_model","")=="claw":
					b.display.mesh = projectile
					# trigger() accepts but does not store the multiplier.
					# Undo our adjustment on reuse before checking the next owner.
					b.set_meta("fk_claw_damage",b.damage_multiplier)
					b.damage_multiplier = entry.data.get("damage_multiplier", b.damage_multiplier)
			if b.display.mesh == projectile and b.velocity.length_squared()>0.001:
				var v: Vector3 = b.velocity.normalized()
				b.display.look_at(b.global_position+v,Vector3.UP if absf(v.y)<0.98 else Vector3.RIGHT,true)

class Frame extends "guns.gd".Modeler:
	const JADE := Color("496764")
	const LIME := Color("d2da63")
	const BRONZE := Color("a5754a")
	func chassis() -> void:
		_pad(-195,108,-6,36)
		_shape(JADE,38,[-176,-4,-154,2,-142,64,-116,97,-132,109,-176,102],4)
		_shape(GRIP,29,[-160,1,-139,11,-40,64,-42,86,-81,62,-151,27],2.5)
		_plate(STEEL,32,-164,-29,78,105,8)
		_shape(RUBBER,42,[-164,103,-156,109,-91,112,-74,99,-99,96,-165,97],2)
		_grip(JADE,7,89,-84)
		_shape(JADE,49,[-82,69,-56,48,-15,33,102,31,143,55,102,87,-53,101,-82,92],4)
		_shape(GRIP,52,[95,28,106,10,175,10,187,55,175,69,107,72],3)
		_box(STEEL,54,104,177,10,24,0,2.5)
		_selector(24.5,5,56)
		_shape(STEEL,46,[-76,81,-57,69,121,69,121,112,101,129,-48,129,-75,109],3)
		_plate(RUBBER,49,-69,-49,84,117,6)
		_rail(-42,100,136)
		# Angled riser and split open track. The cables skim above the bed.
		_shape(JADE,46,[165,40,198,52,364,50,400,31,428,53,425,78,160,79],3)
		_box(GRIP,44,115,432,71,83,0,2)
		_box(VOID,12,118,436,81,85)
		_rail(217,328,53,true)
		for s: float in SIDES:
			_plate(STORM,3,22,106,95,120,6,23*s)
			_box(VOID,2,28,96,104,112,24.6*s,0.6)
			_box(BRONZE,2,70,94,104,112,25*s,0.6)
			_box(LIME,2,37,55,105,111,25*s)
			_pin(24*s,-50,68)
			_pin(25*s,80,59)
			_pin(26*s,119,44)
			_pin(26*s,164,44)
			_box(LIME,2,114,138,34,39,26*s)
			_box(STEEL,9,121,433,80,88,10*s,1.5)
			_box(BOLT,2,121,434,85,88,6*s)
			_plate(GRIP,3,194,292,57,74,5,23*s)
			for i in 5:
				var y := 197+17*i
				_shape(VOID,1.4,[y,60,y+9,60,y+15,72,y+6,72],0,25*s)
			_shape(STEEL,8,[291,69,300,57,349,57,358,74,355,98,292,98],2,23*s)
			_plate(RUBBER,4,297,354,84,100,4,26*s)
			for i in 6:
				_box(GRIP,3,300+i*9,305+i*9,84,102,28*s,0.7)
			_plate(BRONZE,2,374,417,53,66,4,23*s)
			_pin(24*s,400,59)
			_pin(19*s,-162,23)
			_pin(19*s,-154,80)

	func cartridge() -> void:
		# Six short darts nest tip-up. A window reveals the bundle, and
		# contrasting floorplate ribs distinguish this cassette from an SMG.
		_box(GRIP,38,112,169,-119,28,0,4)
		_box(JADE,46,110,171,-128,-110,0,3.5)
		_box(RUBBER,38,111,170,-124,-117,0,2.5)
		for s: float in SIDES:
			_plate(VOID,2,118,163,-100,-15,5,19*s)
			for j in 3:
				var f := 126+j*14
				_round(BRONZE,Vector3(18*s,f,-92),Vector3(18*s,f,-22),4,8)
				_round(LIME,Vector3(18*s,f,-91),Vector3(18*s,f,-76),4.4,8)
			_box(GRIP,3,115,166,-57,-50,21*s,1.2)
			_box(LIME,2,118,153,-121,-116,23*s)
			_pin(20*s,140,-7,3)

static func _limbs() -> ArrayMesh:
	var p := Parts.new()
	var jade := Color("496764")
	var stripe := Color("d2da63")
	var bronze := Color("a5754a")
	for s: float in [-1.0,1.0]:
		var heel := Vector3(21*s,390,65)
		var joint := Vector3(122*s,394,81)
		var mid := Vector3(178*s,341,90)
		var tip := Vector3(CAM.x*s,CAM.y,CAM.z)*1000
		# Triangular bracing under the rail with an open sight line.
		p.bar(heel,joint,38,27,jade,5)
		p.bar(Vector3(17*s,330,58),joint,18,17,Parts.GRAPHITE,3)
		p.bar(Vector3(26*s,387,79),Vector3(99*s,390,91),16,6,Parts.GUNMETAL,2)
		p.bar(Vector3(34*s,389,83),Vector3(74*s,391,89),6,3,stripe,1)
		p.bar(Vector3(91*s,393,76),joint,45,32,Parts.RUBBER,5)
		# Matched upper and lower limbs leave a gap for the rotating cam.
		for z: float in [-16.0,16.0]:
			var height := Vector3.BACK*z
			var bend := mid+height
			p.bar(joint+height*0.6,bend,24,10,Parts.GRAPHITE,2)
			p.bar(bend,tip+height,24,10,Parts.GRAPHITE,2)
			p.bar(bend.lerp(tip+height,0.12),bend.lerp(tip+height,0.29),25,11,bronze,2)
			p.bar(bend.lerp(tip+height,0.36),bend.lerp(tip+height,0.41),25,11,stripe,2)
			p.tube(tip+height-Vector3.BACK*6,tip+height+Vector3.BACK*6,13,Parts.GUNMETAL,12)
		p.tube(tip-Vector3.BACK*24,tip+Vector3.BACK*24,7,bronze,8)
		p.tube(tip+Vector3.BACK*24,tip+Vector3.BACK*25,3,Parts.BLACK,6)
		p.tube(joint-Vector3.BACK*19,joint+Vector3.BACK*19,8,Parts.STEEL,8)
		p.tube(joint+Vector3.BACK*19,joint+Vector3.BACK*20,5,Parts.BLACK,8)
		p.tube(tip-Vector3.BACK*9,Vector3(-74*s,382,46),1.5,Parts.RUBBER,6)
	# Short bridge under the rail tip.
	p.bar(Vector3(-72,393,61),Vector3(-28,432,48),11,11,Parts.RUBBER,2)
	p.bar(Vector3(72,393,61),Vector3(28,432,48),11,11,Parts.RUBBER,2)
	p.bar(Vector3(-31,432,48),Vector3(31,432,48),12,12,Parts.GUNMETAL,2)
	return p.finish()

static func _cam() -> ArrayMesh:
	var p := Parts.new()
	var axis := Vector3.BACK
	p.tube(-axis*9,axis*9,27,Parts.BLACK,18,21)
	p.tube(axis*7,axis*9.5,30,Parts.GUNMETAL,18,24)
	p.tube(-axis*9.5,-axis*7,30,Parts.GUNMETAL,18,24)
	p.tube(-axis*9,axis*9,11,Parts.GRAPHITE,12,6)
	for i in 5:
		var a := TAU*float(i)/5.0
		var d := Vector3(cos(a),sin(a),0)
		var v := Vector3(-d.y,d.x,0)
		p.bar(d*8+v*4,d*23-v*3,6,13,Parts.BRASS if i==0 else Parts.GRAPHITE,1)
	return p.finish()

static func _bolt() -> ArrayMesh:
	# Tip at the ray origin. The shaft extends back along local negative Z.
	var p := Parts.new()
	var axis := Vector3.BACK
	p.tube(-axis*163,-axis*30,4.3,Parts.GRAPHITE,10)
	p.tube(-axis*36,-axis*17,5.8,Parts.STEEL,8)
	p.tube(-axis*24,-axis*19,6,Parts.BRASS,8)
	p.tube(-axis*18,Vector3.ZERO,6,Parts.STEEL,8,0.0,0.07)
	p.tube(-axis*163,-axis*155,5.0,Color("d2da63"),8)
	for i in 3:
		var a := TAU*i/3.0
		var d := Vector3(cos(a),sin(a),0)
		var side := Vector3(-d.y,d.x,0)*0.8
		var back := -axis*151
		var tip := -axis*118
		var c := Parts.BRASS if i==0 else Color("d2da63")
		p.quad(back+d*3+side,back+d*11+side,tip+d*6+side,tip+d*3+side,c)
		p.quad(back+d*3-side,tip+d*3-side,tip+d*6-side,back+d*11-side,c)
	return p.finish()
