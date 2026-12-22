extends RefCounted
## Keep native item physics and animation. Match each removable magazine to the
## same mesh and reference frame as its preview, including when it is dropped.
const Parts = preload("attachments.gd").Parts
const Guns = preload("guns.gd")
const Sidearms = preload("sidearms.gd")
const Crossbow = preload("crossbow.gd")
static var meshes := {}
static var poses := {}

static func _refill(key: String) -> ArrayMesh:
	var p := Parts.new()
	var rifle := key=="pike"
	var brass := Color("cfa55e")
	var hull := Color("9e312d") if key=="bison" else Color("435d4b")
	var n := 5 if rifle else 6
	for i in n:
		var center := Vector3((i - 2)*14 if rifle else ((i%3)-1)*22, 0, 0 if rifle else (floori(i/3.0)-0.5)*22)
		var r := 6.2 if rifle else 10.1
		p.tube(center-Vector3.UP*34, center-Vector3.UP*24, r+0.5, brass)
		p.tube(center-Vector3.UP*24, center+Vector3.UP*(19 if rifle else 32), r, brass if rifle else hull)
		p.tube(center-Vector3.UP*35, center-Vector3.UP*34, r*0.4, Color("777165"))
		if rifle:
			p.tube(center+Vector3.UP*19,center+Vector3.UP*26, r, brass,12,0.0,0.65)
			p.tube(center+Vector3.UP*26,center+Vector3.UP*42,4,Color("a56348"),12,0.0,0.17)
		else:
			p.tube(center+Vector3.UP*32,center+Vector3.UP*34,r,hull,12,6)
	p.box(Vector3.ZERO,Vector3(72,17,15 if rifle else 45),Color("383636"),2)
	return p.finish()

static func model(key: String, spec: Dictionary) -> MeshInstance3D:
	if not meshes.has(key):
		poses[key] = Transform3D.IDENTITY
		if key in ["pike","bison","sable"]:
			meshes[key] = _refill(key)
		else:
			if key in ["rook","hush","regent"]:
				var pistol := Sidearms.Artisan.new()
				pistol.pistol_mag(key=="hush",key=="regent")
				meshes[key] = pistol.finish()
			elif key=="claw":
				var cassette := Crossbow.magazine()
				meshes[key] = cassette.mesh
				cassette.free()
			else:
				var rifle := Guns.Modeler.new()
				rifle.magazine(key,false)
				meshes[key] = rifle.finish()
			var sample = Globals.object_list[spec.base].instantiate()
			poses[key] = sample.get_node("magazine_point").transform.affine_inverse()
			sample.free()
	var part := MeshInstance3D.new()
	part.name = "FieldKitAmmo"
	part.mesh = meshes[key]
	part.transform = poses[key]
	return part

static func equip(item: Item, key: String, spec: Dictionary, title: String) -> void:
	item.id = spec.mag
	item.set_meta("fk_ammo",key)
	item.inventory_name = title.to_upper()
	item.description = "%s only  /  %s  /  %d per pack" % [title,spec.caliber,spec.rounds]
	item.max_bullets = spec.rounds
	item.bullets_left = spec.rounds
	for n in item.find_children("*","MeshInstance3D",true,false):
		n.hide()
	item.add_child(model(key,spec))
