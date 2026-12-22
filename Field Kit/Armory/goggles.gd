extends RefCounted
## Two shared draw surfaces per wearer. Field Kit dimensions are millimetres,
## +Y forward and +Z up. The brow hinge is the only moving joint.
const Parts = preload("attachments.gd").Parts
const HINGE := Vector3(0, 0.151, 0.130)
const FOLDED := 2.20
const BRONZE := Color("bc9157")
const DRAB := Color("656c58")
const COATING := Color("18655e")
const GLINT := Color("89d8af")

static var _mounts := {}
static var _optics: ArrayMesh

static func preview() -> Node3D:
	return _assembly(false, 1)

static func attach(h: Human) -> Node3D:
	if not is_instance_valid(h) or not is_instance_valid(h.head):
		return null
	# Like the game's cosmetic layers, the wearer is on layer four, which
	# the first-person camera excludes. Camera feeds still see the equipment.
	var model := _assembly(h.has_helmet, 8 if h.id == Network.steam_id else 1)
	model.basis = Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP)
	deploy(model, false)
	# Follow the skull, not eyespoint, which moves while aiming a rifle.
	h.head.add_child(model)
	return model

static func deploy(model: Node3D, on: bool) -> void:
	if is_instance_valid(model):
		var optics := model.get_node("Optics") as MeshInstance3D
		optics.rotation.x = 0.0 if on else FOLDED

static func _assembly(helmet: bool, mask: int) -> Node3D:
	if not _mounts.has(helmet):
		_mounts[helmet] = _mount(helmet)
	if not _optics:
		_optics = _binoculars()
	var root := Node3D.new()
	root.name = "FK_NVG"
	for key in ["Mount", "Optics"]:
		var part := MeshInstance3D.new()
		part.name = key
		part.mesh = _mounts[helmet] if key == "Mount" else _optics
		part.position = HINGE
		part.layers = mask
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(part)
	return root

static func _mount(helmet: bool) -> ArrayMesh:
	var p := Parts.new()
	# Independent elastic harness on a bare head. Helmets get a compact
	# front plate so a strap never cuts through bulky earpieces.
	if not helmet:
		var last := Vector3(0, -41, 0)
		for i in range(1, 17):
			var angle := TAU * i / 16.0
			var point := Vector3(100*sin(angle), 119*cos(angle)-160, -7+7*cos(angle))
			p.bar(last, point, 8, 25, Parts.RUBBER)
			last = point
		p.box(Vector3(0,-279,-14), Vector3(62,22,42), Parts.GRAPHITE, 7)
		p.box(Vector3(0,-292,-14), Vector3(46,5,26), DRAB, 3)
		for side in [-1,1]:
			p.box(Vector3(100*side,-155,-7), Vector3(10,26,32), Parts.GUNMETAL, 3)
			p.rivet(106*side,-155,-7,4)
	var front := -7.0 if helmet else -28.0
	p.box(Vector3(0,front-13,0), Vector3(65,32,43), Parts.GRAPHITE, 9)
	p.box(Vector3(0,front+4,0), Vector3(53,7,36), DRAB, 6)
	p.box(Vector3(0,front*0.5,0), Vector3(26,absf(front)+10,24), Parts.BLACK, 3)
	p.tube(Vector3(-25,0,0), Vector3(25,0,0), 10, Parts.GUNMETAL)
	for side in [-1,1]:
		p.rivet(25*side,0,0,6)
		p.tube(Vector3(20*side,front+7,10), Vector3(20*side,front+9,10), 3, Parts.STEEL, 8)
	return p.finish()

static func _binoculars() -> ArrayMesh:
	var p := Parts.new()
	# Folding yoke and quick-release latch.
	p.bar(Vector3(0,0,0), Vector3(0,13,-32), 21, 18, Parts.GRAPHITE, 3)
	p.box(Vector3(0,13,-32), Vector3(99,33,19), DRAB, 5)
	p.box(Vector3(0,31,-32), Vector3(32,6,15), Parts.BLACK, 3)
	p.box(Vector3(0,35,-32), Vector3(18,3,7), BRONZE, 2)
	for side in [-1,1]:
		var x := float(side)*39.0
		p.box(Vector3(x,13,-40), Vector3(27,36,25), Parts.GUNMETAL, 4)
		p.tube(Vector3(x,13,-24), Vector3(x,13,-18), 10, Parts.BLACK, 10)
		p.box(Vector3(x,13,-17), Vector3(3,13,2), Parts.STEEL)
		# Rubber eye cup, body, twin focus collars and objective bezel.
		var c := Vector3(x,0,-60)
		var axis := Vector3.UP
		p.tube(c-axis*43, c-axis*22, 29, Parts.BLACK, 12, 16, 0.78)
		p.tube(c-axis*27, c-axis*14, 25, Parts.RUBBER, 12)
		p.tube(c-axis*14, c+axis*59, 23, Parts.GRAPHITE, 12)
		p.tube(c-axis*8, c-axis*2, 24, DRAB, 12)
		p.tube(c+axis*38, c+axis*43, 24, BRONZE, 12)
		p.tube(c+axis*51, c+axis*72, 27, Parts.RUBBER, 12)
		for i in 12:
			var phi := TAU*i/12
			var rib := c + Vector3(cos(phi),0,sin(phi))*26
			p.tube(rib+axis*53, rib+axis*70, 1.9, Parts.GUNMETAL, 5)
		p.tube(c+axis*72, c+axis*86, 25, Parts.GUNMETAL, 12, 19)
		p.tube(c+axis*84, c+axis*91, 27, Parts.BLACK, 12, 20)
		# Painted glass with a recessed dark centre and two staggered highlights.
		p.tube(c+axis*75, c+axis*80, 19, COATING, 12)
		p.tube(c+axis*80, c+axis*81, 14, Color("143039"), 12)
		p.tube(c+Vector3(-7,81,7), c+Vector3(-7,82,7), 4.5, GLINT, 8)
		p.tube(c+Vector3(9,81,-9), c+Vector3(9,82,-9), 2.2, Parts.GLASS, 6)
	return p.finish()
