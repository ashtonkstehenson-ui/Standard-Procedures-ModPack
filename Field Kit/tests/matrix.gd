extends Node
## Mounted after FieldKit by the isolated test profile only. All weapon
## instances remain outside the scene tree. No spawning, purchases or network.
const Catalog = preload("../Armory/catalog.gd")
const Sidearms = preload("../Armory/sidearms.gd")
const Guns = preload("../Armory/guns.gd")
const Parts = preload("../Armory/attachments.gd")

# Fixed test oracle for the supported game build, independent of the live lists.
const NATIVE := [
	"rpg","rg","osa","aks","aks_gl","akms","bubenka","devyatka","asa","izh",
	"kedr","pm","pps","samo","suchka","svds","kiparis","ppn","pb","tt","aps",
	"snubnose","revolver","groza","toz","hunter","sw","mp"
]
const MODELS := {
	"kestrel":"aks", "lynx":"kedr", "argus":"svds", "swift":"mp", "jackal":"akms",
	"warden":"bubenka", "atlas":"bubenka", "pike":"hunter", "rook":"pm", "hush":"aps",
	"bison":"izh", "sable":"toz", "regent":"pm", "vector":"mp", "falcon":"svds", "claw":"mp"
}
const REFILLS := {
	"kestrel":30, "lynx":30, "argus":10, "swift":30, "jackal":30,
	"warden":100, "atlas":100, "pike":5, "rook":15, "hush":20,
	"bison":6, "sable":6, "regent":7, "vector":32, "falcon":20, "claw":6
}
const MELEE := {"talon":"knife_A", "cobalt":"baton"}
const SMALL := ["rook","hush","bison","sable"]
const INTERNAL := ["bison","sable","pike"]
const COVERS := ["warden","atlas"]
const ALIAS := ["swift","jackal","warden","atlas","pike","rook","hush","bison","sable","vector","falcon"]
const PREMIUM := {"regent":"Regent .50","vector":"Vortex 9","falcon":"Falcon DMR","claw":"Shadowclaw"}
const PRICES := {
	"kestrel":165, "lynx":135, "argus":195, "rook":55, "hush":85, "swift":155,
	"jackal":185, "warden":220, "atlas":245, "pike":235, "bison":125, "sable":95,
	"talon":25, "cobalt":30, "regent":175, "vector":215, "falcon":250, "claw":250,
	"dot":35, "prism":55, "laser":30, "vertical":35, "angled":35, "wrap":15,
	"pad":25, "cheek":30, "well":25, "brake":35, "can":50, "light":20, "nvg":125,
	"kit_patrol":0, "kit_medic":0, "kit_trooper":200, "kit_ranger":225,
	"kit_flanker":160, "kit_controller":175, "kit_defender":240, "kit_breacher":150,
	"kit_scout":110, "kit_sniper":250
}
# Each entry is the local root position in mm and the visual mesh scale.
const REGENT_MOUNTS := {
	"dot":[Vector3(0,14,90),Vector3.ONE * 0.76],
	"laser":[Vector3(18,129,69.164),Vector3.ONE * 0.68],
	"light":[Vector3(-18,129,69.164),Vector3.ONE * 0.68],
	"brake":[Vector3(0,194,69.164),Vector3.ONE * 0.75],
	"wrap":[Vector3(0,-20,0),Vector3(0.95,1.06,0.90)]
}
const CLAW_MOUNTS := {
	"dot":[Vector3(0,48,136),Vector3.ONE],
	"laser":[Vector3(28,325,93),Vector3.ONE],
	"light":[Vector3(-28,325,93),Vector3.ONE],
	"wrap":[Vector3.ZERO,Vector3.ONE]
}
# Each card names a weapon and the actual fitted accessories in its preview.
const KITS := {
	"kit_patrol":["rook","wrap"], "kit_medic":["hush","light"],
	"kit_trooper":["kestrel","dot","vertical"], "kit_ranger":["argus","prism","cheek"],
	"kit_flanker":["lynx","well","laser"], "kit_controller":["swift","angled"],
	"kit_defender":["warden","pad"], "kit_breacher":["bison","light","wrap"],
	"kit_scout":["sable","wrap"], "kit_sniper":["pike","pad"]
}
const STARTERS := ["kit_patrol","kit_medic","kit_trooper","kit_ranger"]
const ACCESSORIES := [
	"dot","prism","laser","vertical","angled","wrap","pad","cheek","well","brake","can","light"
]
const EXCLUDED := ["rpg","rg","osa"]
const SHORT := ["pm","pb","tt","aps","snubnose","revolver","sw","toz"]
const MARKERS := {
	"dot":"Eye","prism":"Eye","vertical":"Support","angled":"Support",
	"brake":"Tip","can":"Tip","light":"Light","laser":"Emitter"
}

var report: FileAccess
var failures: Array[String] = []
var reviews: Array[String] = []
var skin_bins: Dictionary = {}
var preview_boxes: Dictionary = {}
var checks := 0
var cases := 0
var accepted := 0
var built := 0
var rejected := 0
var weapons := 0
var marker_count := 0
var fit_checks := 0
var inspected := 0
var kits := 0
var kit_parts := 0
var kit_checks := 0
var blades := 0
var melee_denied := 0
var alias_checks := 0
var native_mounts := {}
var kit_mounts := {}

func _expect(pass_test: bool, why: String) -> void:
	checks += 1
	if not pass_test:
		failures.append(why)
		report.store_line("FAIL " + why)

func _expected(id: String, gun: String) -> bool:
	if gun in EXCLUDED or gun in MELEE:
		return false
	if gun=="claw":return id in CLAW_MOUNTS
	var base: String = MODELS.get(gun,gun)
	match id:
		"dot": return base != "hunter"
		"prism": return base not in SHORT and base != "hunter"
		"laser": return base != "suchka"
		"vertical","angled": return base not in SHORT and base not in ["aks_gl","groza","suchka"]
		"pad": return base not in SHORT and gun not in ["akms","pps","kedr","samo","izh","bison","jackal"]
		"cheek": return gun in ["argus","svds"]
		"well": return gun=="lynx"
		"brake": return base not in ["devyatka","pb","sw","snubnose","revolver","toz","izh"]
		"can": return gun in ["aks","mp","kestrel","lynx","swift"]
		"wrap","light": return true
	return false

func _rigid(t: Transform3D) -> bool:
	return t.is_finite() and t.origin.length() < 2.0 and absf(t.basis.determinant()-1.0) < 0.001 and t.basis.is_equal_approx(t.basis.orthonormalized())

func _valid_box(b: AABB) -> bool:
	return b.position.is_finite() and b.size.is_finite() and b.size.x > 0.001 and b.size.y > 0.001 and b.size.z > 0.001 and b.size.length() < 2.0

func _mesh(root: Node3D, path: String, label: String, inspect := false) -> AABB:
	var instance := root.get_node_or_null(path) as MeshInstance3D
	_expect(instance != null and instance.mesh != null, label + " missing mesh " + path)
	if not instance or not instance.mesh:
		return AABB()
	var mesh := instance.mesh
	var t := instance.transform
	var b := t * instance.get_aabb()
	_expect(instance.visible and t.is_finite() and t.basis.determinant() > 0.0, label + " hidden or invalid transform " + path)
	_expect(mesh.get_surface_count() > 0 and _valid_box(b), label + " degenerate bounds " + path + " " + str(b))
	if inspect:
		# Read once per preview part, not once for each shared mesh instance.
		for i in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(i)
			if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
				_expect(false,label + " no vertex array for " + path)
				continue
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var valid := vertices.size() >= 3
			var box := mesh.get_aabb().grow(0.0001)
			for p in vertices:
				if not p.is_finite() or not box.has_point(p):
					valid = false
					break
			_expect(valid, label + " invalid vertex data " + path)
			_expect(mesh.surface_get_material(i) != null, label + " missing material " + path)
			inspected += 1
	return b

func _model_parts(model: Node3D, key: String, label: String, preview: bool, inspect: bool) -> AABB:
	var body := _mesh(model,"Body",label,inspect)
	_expect(body.grow(0.001).has_point(Vector3.ZERO),label+" grip misses item origin")
	if key in MELEE:
		var tip := 0.177915 if key=="talon" else 0.545275
		_expect(absf(body.end.z-tip)<0.002,label+" tip disagrees with native melee reach")
		return body
	var action := "Barrels" if key=="sable" else "ChargingHandle"
	if key=="claw":action="Limbs"
	var moving := _mesh(model,action,label,inspect)
	_expect(moving.grow(0.002).intersects(body),label+" action disconnected from frame")
	if key=="claw":
		var bolt := _mesh(model,"Bolt",label,inspect)
		_expect(bolt.intersects(body) and bolt.size.y>0.16,label+" bolt off rail")
		for side in ["Left","Right"]:
			var cam := _mesh(model,"Cam"+side,label,inspect)
			var cord := _mesh(model,"Cord"+side,label,inspect)
			_expect(cam.intersects(moving) and cord.intersects(cam) and cord.intersects(bolt),label+" crossbow cable disconnected "+side)
	if key in COVERS:
		var cover := _mesh(model,"FeedCover",label,inspect)
		var pivot := model.get_node_or_null("FeedCover") as MeshInstance3D
		_expect(pivot!=null and pivot.position.distance_to(Vector3(0,0.303,0.131))<0.001,label+" incorrect feed-cover hinge")
		_expect(cover.intersects(body),label+" cover misses feed tray")
	var show_mag := preview and key not in INTERNAL
	_expect(model.has_node("Magazine")==show_mag,label+" incorrect detachable-magazine visibility")
	if show_mag:
		var mag := _mesh(model,"Magazine",label,inspect)
		_expect(mag.intersects(body) and mag.position.z<0.0,label+" preview magazine alignment")
	return body.merge(moving)

func _previews(fk: Node) -> void:
	var stock: Array = fk.call("stock")
	var cards: Array = fk.call("cards")
	var ids := MODELS.keys() + MELEE.keys() + ACCESSORIES + KITS.keys() + ["nvg"]
	_expect(stock.size()==ids.size()-STARTERS.size() and cards.size()==STARTERS.size(),"wrong shop or starter count")
	_expect(PRICES.size()==ids.size(),"incomplete price list")
	var listings := {}
	for row in stock + cards:
		var id: String = row.id
		_expect(not listings.has(id),id+" duplicate listing")
		_expect((row in cards)==(id in STARTERS),id+" wrong store section")
		_expect(PRICES.has(id) and PRICES[id]==row.price,id+" unexpected price "+str(row.price))
		if id in MODELS or id in MELEE:
			_expect(row.page=="Weapons" and (row.slot=="Melee")==(id in MELEE),id+" wrong weapon section")
		if id in PREMIUM:
			_expect(row.title==PREMIUM[id],id+" wrong display name")
		listings[id] = row
	for id in ids:
		var label := "preview/" + str(id)
		_expect(listings.has(id),label+" missing listing")
		if not listings.has(id):
			continue
		var row: Dictionary = listings[id]
		var preview := fk.call("preview",id,"") as Node3D
		_expect(preview != null,label+" construction failed")
		if not preview:
			continue
		_expect(preview.get_parent()==null and preview.visible and _rigid(preview.transform),label+" hidden, mounted or malformed root")
		# A fitted flashlight stays off in the preview.
		for lamp in preview.find_children("*","Light3D",true,false):
			_expect(not lamp.visible,label+" active light in preview")
		var body: AABB
		if id in KITS:
			var spec: Array = KITS[id]
			var gun: String = spec[0]
			var expected_parts := spec.slice(1)
			_expect(row.get("weapon","")==gun and row.get("parts",[])==expected_parts,label+" kit contents differ")
			_expect((row.page=="Starter" if id in STARTERS else row.page=="Kits"),label+" wrong page")
			body = _model_parts(preview,gun,label,true,false)
			_expect(preview_boxes.has(gun) and body.is_equal_approx(preview_boxes[gun]),label+" kit weapon differs from standalone")
			var used_slots: Array = []
			for part in expected_parts:
				var key := gun+"/"+str(part)
				var mount := preview.get_node_or_null("FK_"+str(part)) as Node3D
				_expect(mount!=null and _rigid(mount.transform),label+" missing or malformed "+str(part))
				_expect(Catalog.compatible(part,gun) and _expected(part,gun),label+" incompatible "+str(part))
				if listings.has(part):
					var slot: String = listings[part].slot
					_expect(slot not in used_slots,label+" duplicate fit slot "+slot)
					used_slots.append(slot)
				if mount:
					var part_box := _mesh(mount,"Body",label+"/"+str(part))
					_expect(_valid_box(mount.transform*part_box),label+" degenerate mounted part")
					if MARKERS.has(part):
						_expect(mount.has_node(MARKERS[part]),label+" missing attachment marker for "+str(part))
					kit_mounts[key] = mount.transform
					kit_parts += 1
			_expect(preview.find_children("FK_*","Node3D",false,false).size()==expected_parts.size(),label+" extra/missing parts")
			for supply in row.get("supplies",[]):
				var code: String = "fk_"+supply if supply in MELEE else supply
				_expect(Globals.object_list.has(code),label+" unknown supply "+code)
			kits += 1
		elif id=="nvg":
			body = _mesh(preview,"Optics",label,true)
			_mesh(preview,"Mount",label,true)
			_expect(preview.find_children("*","CollisionObject3D",true,false).is_empty(),"goggle preview has collision")
		elif id in ACCESSORIES:
			body = _mesh(preview,"Body",label,true)
		else:
			body = _model_parts(preview,id,label,true,true)
			if id in MODELS:
				var ammo_id: String = "magazine_fk_"+id
				var ammo := fk.call("preview",ammo_id,"") as MeshInstance3D
				_expect(ammo!=null and ammo.mesh!=null and _rigid(ammo.transform) and _valid_box(ammo.get_aabb()),label+" invalid ammo model")
				if ammo:
					if id not in INTERNAL:
						var donor := (Globals.object_list[MODELS[id]] as PackedScene).instantiate()
						var socket := donor.get_node("magazine_point") as Marker3D
						var mounted := socket.transform*ammo.transform
						_expect(mounted.is_equal_approx(Transform3D.IDENTITY),label+" magazine offset in socket")
						var expected := preview.get_node_or_null("Magazine") as MeshInstance3D
						# Live drums use the animated belt from their native rig.
						if id not in COVERS and expected:
							_expect(expected.get_aabb().is_equal_approx(ammo.get_aabb()),label+" ammo differs from preview")
						donor.free()
					ammo.free()
		preview_boxes[id] = body
		report.store_line("PREVIEW %s bounds=%s" % [id,body])
		preview.free()

# Optional broad-phase check against the sibling skin.gd rest-pose scan. Each
# 50 mm bin covers the min/max height and maximum absolute half-width of its
# sampled vertices. Sparse spans, animated furniture and cutouts are ambiguous.
func _load_bins() -> void:
	var path: String = get_script().resource_path.get_base_dir().path_join("skin/scan.txt")
	if not FileAccess.file_exists(path):
		reviews.append("No local skin/scan.txt, skipped native rest-pose comparison.")
		return
	var input := FileAccess.open(path,FileAccess.READ)
	if not input:
		reviews.append("Could not read skin/scan.txt.")
		return
	while not input.eof_reached():
		var row := input.get_line().strip_edges().split(" ",false,2)
		if row.size()!=3 or row[0] not in NATIVE or not row[1].is_valid_float() or not row[2].begins_with("("):
			continue
		var xyz := row[2].trim_prefix("(").trim_suffix(")").split(",")
		if xyz.size()!=3:
			continue
		var lo := xyz[0].to_float()
		var hi := xyz[1].to_float()
		var w := xyz[2].to_float()
		if not skin_bins.has(row[0]):
			skin_bins[row[0]] = []
		skin_bins[row[0]].append(AABB(Vector3(-w,row[1].to_float(),lo),Vector3(w*2,0.05,hi-lo)))
	input.close()

func _review(gun: String, id: String, box: AABB) -> void:
	if not skin_bins.has(gun):
		return
	fit_checks += 1
	var nearest := INF
	for bin: AABB in skin_bins[gun]:
		var gap := Vector3.ZERO.max(bin.position - box.end).max(box.position - bin.end)
		nearest = minf(nearest,gap.length())
	if nearest > 0.002:
		reviews.append("%s/%s sampled envelope gap %.1f mm" % [gun,id,nearest*1000.0])

func _marker(w: Weapon, id: String, root: Node3D, box: AABB, label: String) -> void:
	var path: String = MARKERS[id]
	var marker := root.get_node_or_null(path) as Node3D
	_expect(marker != null and _rigid(marker.transform),label+" invalid "+path)
	if not marker:
		return
	marker_count += 1
	var local := marker.position
	var mount := root.transform * marker.transform
	var muzzle := w.get_node_or_null("muzzle_point") as Marker3D
	_expect(_rigid(mount),label+" invalid world-in-item marker basis")
	if path!="Light":
		_expect(marker is Marker3D,label+" wrong marker type")
	match path:
		"Tip":
			if not muzzle:
				_expect(false,label+" missing muzzle")
				return
			_expect(root.transform.is_equal_approx(muzzle.transform),label+" shifted muzzle mount")
			var delta := muzzle.transform.affine_inverse() * mount.origin
			_expect(absf(delta.x)<0.0001 and absf(delta.z)<0.0001 and delta.y>0.04 and delta.y<0.18,label+" off-axis or reversed tip")
			_expect(absf(local.y-box.end.y)<0.002,label+" tip misses end of mesh")
		"Support":
			var hand := w.get_node_or_null("offhand_point") as Marker3D
			_expect(hand != null and mount.basis.is_equal_approx(hand.basis),label+" changed native wrist orientation")
			_expect(local.x >= -0.064 and local.x <= -0.043 and local.z< -0.03 and local.z>box.position.z,label+" wrist misses grip")
			_expect(mount.origin.y>0.02 and muzzle!=null and mount.origin.y<muzzle.position.y,label+" wrist not between grip and muzzle")
		"Eye":
			_expect(absf(local.x)<0.0001 and local.y<0 and local.z>0.015 and box.grow(0.001).has_point(local),label+" invalid optic aperture")
			_expect(absf(mount.origin.x)<0.0001 and muzzle!=null and mount.origin.z>muzzle.position.z,label+" optic off centre or below barrel")
		"Emitter":
			_expect(mount.origin.x>0 and absf(local.y-box.end.y)<0.003 and mount.basis.y.dot(Vector3.UP)>0.999,label+" invalid laser outlet")
		"Light":
			_expect(marker is SpotLight3D and not marker.visible and -mount.basis.z.dot(Vector3.UP)>0.999,label+" spotlight not off and facing forward")
			_expect(mount.origin.x<0 and absf(local.y-box.end.y)<0.004,label+" light misses lamp housing")

func _cell(w: Weapon, gun: String, id: String) -> void:
	cases += 1
	var label := gun+"/"+id
	var allowed := Catalog.compatible(id,gun)
	_expect(allowed==_expected(id,gun), label+" compatibility differs from oracle")
	if not allowed:
		# The shop and RPC both check compatible() before calling the builder.
		# Do not use a forced build as evidence for an unsupported pairing.
		rejected += 1
		return
	accepted += 1
	var root := Parts.build(w,id)
	_expect(root != null,label+" accepted without model")
	if not root:
		return
	built += 1
	_expect(root.get_parent()==w and root.name=="FK_"+id and root.visible and _rigid(root.transform),label+" invalid parent, name or transform")
	var box := _mesh(root,"Body",label)
	var world_box := root.transform * box
	_expect(_valid_box(world_box) and world_box.get_center().length()<1.6,label+" implausible mounted volume")
	if preview_boxes.has(id):
		var body := root.get_node_or_null("Body") as MeshInstance3D
		if body:
			_expect(body.get_aabb().is_equal_approx(preview_boxes[id]), label+" visual and preview meshes disagree")
	if MARKERS.has(id):
		_marker(w,id,root,box,label)
	if id=="well":
		var mag := w.get_node_or_null("magazine_point") as Marker3D
		_expect(mag!=null and root.position.is_equal_approx(mag.position),label+" offset from magazine")
	var mesh := root.get_node_or_null("Body") as MeshInstance3D
	if mesh:
		if gun in NATIVE:
			native_mounts[label] = [root.transform,mesh.transform]
		elif gun in ["regent","claw"]:
			var stations := REGENT_MOUNTS if gun=="regent" else CLAW_MOUNTS
			_expect(stations.has(id),label+" lacks a mount fixture")
			if stations.has(id):
				var station: Array = stations[id]
				_expect(root.position.distance_to(station[0]*0.001)<0.0001,label+" shifted mount")
				_expect(mesh.scale.is_equal_approx(station[1]),label+" incorrect mesh scale")
		elif gun in ALIAS:
			var native_key: String = MODELS[gun]+"/"+id
			_expect(native_mounts.has(native_key),label+" lacks corresponding base mount")
			if native_mounts.has(native_key):
				var pair: Array = native_mounts[native_key]
				_expect(root.transform.is_equal_approx(pair[0]) and mesh.transform.is_equal_approx(pair[1]),label+" fk_base transform or scale changed")
				alias_checks += 1
		if kit_mounts.has(label):
			_expect(root.transform.is_equal_approx(kit_mounts[label]),label+" kit preview differs from live fit")
			kit_checks += 1
	_review(gun,id,world_box)
	root.free()

func _melee(key: String) -> void:
	var base: String = MELEE[key]
	var scene := Globals.object_list.get(base) as PackedScene
	_expect(scene!=null and Globals.object_list.get("fk_"+key)==scene,key+" melee registration mismatch")
	_expect(Catalog.MELEE.has(key) and Catalog.MELEE[key].base==base,key+" melee base mismatch")
	if not scene:
		return
	var src := scene.instantiate()
	var item := src as Melee
	_expect(item!=null,key+" scene is not a melee item")
	if not item:
		src.free()
		return
	item.set_meta("fk_base",base)
	item.set_meta("fk_model",key)
	item.id = "fk_"+key
	var cast := item.get_node_or_null("hurtcast") as ShapeCast3D
	var offhand := item.get_node_or_null("offhand_point") as Marker3D
	_expect(cast!=null and cast.shape!=null and _rigid(cast.transform),key+" invalid native hit test")
	_expect(offhand!=null and _rigid(offhand.transform),key+" invalid native grip")
	var model := Sidearms.build(item,key)
	_expect(model!=null and model.get_parent()==item and _rigid(model.transform),key+" failed melee build")
	if model:
		var body := _model_parts(model,key,key,false,false)
		_expect(preview_boxes.has(key) and body.is_equal_approx(preview_boxes[key]),key+" melee preview mismatch")
		_expect(cast!=null and body.grow(0.001).has_point(cast.position),key+" hit test misses visual model bounds")
	for id in ACCESSORIES:
		_expect(not Catalog.compatible(id,key),key+"/"+id+" unexpectedly permitted")
		if not Catalog.compatible(id,key):
			melee_denied += 1
	blades += 1
	report.store_line("MELEE "+key+" checked native grip, hurtcast, reach and all accessory exclusions")
	item.free()

func _check_rig(w: Weapon, key: String, model: Node3D) -> void:
	var info: Dictionary = Catalog.WEAPONS[key]
	_expect(Globals.object_list.get(info.mag) is PackedScene,key+" missing ammo scene "+str(info.mag))
	_expect(info.mag=="magazine_fk_"+key and info.mag!=info.shell and info.rounds==REFILLS[key] and not info.caliber.is_empty(),key+" wrong ammo identity or capacity")
	if key in PREMIUM:
		_expect(w.valid_magazine_ids.size()==1 and info.mag in w.valid_magazine_ids,key+" fitted weapon accepts wrong ammo")
	_expect(w.has_node("anim_slide_manager") and w.has_node("magazine_point"),key+" incomplete action rig")
	match key:
		"claw":
			_expect(w.bullet_type==Bullet.TYPE.NAIL and w.bullet_casing_effect_override.is_empty() and Globals.get_bullet_casing(w.bullet_type).is_empty(),key+" wrong projectile or casing")
		"warden","atlas":
			_expect(w.has_node("cover_point") and w.has_node("weapon_bubenka/belt1") and w.has_node("weapon_bubenka/belt2"),key+" native belt/cover rig missing")
		"pike":
			_expect(w.has_node("ScopeViewport/CameraPosition") and w.has_node("scope_back") and w.has_node("zoom_point"),"pike scope rig missing")
			_expect(w.max_bullets==5 and w.get("shotgun_style_reload")==true,"pike internal five-round action changed")
		"sable":
			var breech := w.get_node_or_null("weapon_toz/weapon_toz_rig/Skeleton3D/barrel_attachment/barrel")
			_expect(w is Barrel and breech!=null and breech.has_node("chamber_1") and breech.has_node("chamber_2"),"sable native two chambers missing")
			_expect(model.get_node_or_null("Barrels") is Sidearms.BreechFollower,"sable barrel does not follow native pivot")
		"bison":
			_expect(w.max_bullets==6 and w.has_node("rack_point"),"bison pump or capacity changed")
		_:
			# Only premium rigs passed through _equip_model in this off-tree
			# matrix. The other raw rigs still have their native magazine IDs.
			if key not in PREMIUM:_expect(info.shell in w.valid_magazine_ids,key+" wrong native ammo scene")

func _premium_model(fk: Node, w: Weapon, gun: String) -> Node3D:
	# Off-tree instances have not run Weapon._ready(). Bind the real nodes
	# consumed by the fitter, then let the mod itself adjust the muzzle.
	w.muzzle_point = w.get_node_or_null("muzzle_point") as Marker3D
	w.muzzle_light = w.get_node_or_null("muzzle_point/muzzle_light") as OmniLight3D
	w.shooter = w.get_node_or_null("muzzle_point/shooter") as Marker3D
	w.crosshair_raycast = w.get_node_or_null("muzzle_point/crosshair_raycast") as RayCast3D
	if not w.muzzle_point or not w.muzzle_light or not w.shooter or not w.crosshair_raycast:
		_expect(false,gun+" incomplete muzzle/aim rig")
		return null
	w.original_shooter_rotation = w.shooter.rotation
	var original := w.muzzle_point.transform
	fk.call("_equip_model",w,gun,false)
	var expected := original
	if gun=="regent":
		expected.origin.y = 0.194
	elif gun=="claw":
		expected.origin = Vector3(0,0.438,0.093)
	_expect(w.muzzle_point.transform.is_equal_approx(expected),gun+" incorrect fitted muzzle")
	_expect(w.id=="fk_"+gun and w.get_meta("fk_model","")==gun and w.get_meta("fk_base","")==MODELS[gun],gun+" identity lost during fitting")
	var info: Dictionary = Catalog.WEAPONS[gun]
	_expect(w.get("automatic")==info.auto and is_equal_approx(w.firing_speed,info.interval),gun+" incorrect trigger or cadence")
	_expect(is_equal_approx(w.recoil,info.recoil) and is_equal_approx(w.bullet_spread,info.spread),gun+" incorrect recoil or spread")
	_expect(is_equal_approx(w.bullet_velocity,info.velocity) and is_equal_approx(w.bullet_damage_multiplier,info.damage),gun+" incorrect projectile settings")
	var fitting := w.get_node_or_null("Fittings")
	_expect(fitting!=null and fitting.get("handling")!=null,gun+" handling controller missing")
	return w.get_node_or_null("FieldKitModel") as Node3D

func _weapon(fk: Node, gun: String) -> void:
	var base: String = MODELS.get(gun,gun)
	var scene := Globals.object_list.get(base) as PackedScene
	_expect(scene!=null,gun+" missing scene for "+base)
	if not scene:
		return
	var raw := scene.instantiate()
	var w := raw as Weapon
	_expect(w!=null,gun+" not a Weapon")
	if not w:
		if raw:
			raw.free()
		return
	weapons += 1
	var custom := MODELS.has(gun)
	if gun not in PREMIUM:
		w.set_meta("fk_base",base)
		w.set_meta("fk_model",gun if custom else "")
		w.id = "fk_"+gun if custom else gun
	_expect((base in Catalog.SUPPORTED)==(gun not in EXCLUDED),gun+" native support list mismatch")
	var muzzle := w.get_node_or_null("muzzle_point") as Marker3D
	var hand := w.get_node_or_null("offhand_point") as Marker3D
	_expect(muzzle!=null and _rigid(muzzle.transform),gun+" missing native muzzle or bad transform")
	_expect(hand!=null and _rigid(hand.transform),gun+" missing native grip or bad transform")
	if custom:
		_expect(Catalog.WEAPONS.has(gun) and Catalog.WEAPONS[gun].base==base,gun+" wrong base mapping")
		_expect(Globals.object_list.get("fk_"+gun)==scene,gun+" registration differs from base scene")
		var model: Node3D
		if gun in PREMIUM:
			model = _premium_model(fk,w,gun)
		else:
			model = Sidearms.build(w,gun) if gun in SMALL else Guns.build(w,gun)
		_expect(model!=null and model.get_parent()==w and _rigid(model.transform),gun+" off-tree model build")
		if model:
			var body := _model_parts(model,gun,gun,false,false)
			_check_rig(w,gun,model)
			_expect(muzzle!=null and absf(body.end.y-muzzle.position.y)<0.001,gun+" barrel misses fitted muzzle")
			_expect(preview_boxes.has(gun) and body.is_equal_approx(preview_boxes[gun]),gun+" shop geometry differs from live model")
	var start_built := built
	var start_rejected := rejected
	var start_failures := failures.size()
	var allowed_ids := PackedStringArray()
	var blocked_ids := PackedStringArray()
	var start_children := w.get_child_count()
	for id in ACCESSORIES:
		_cell(w,gun,id)
		if Catalog.compatible(id,gun):
			allowed_ids.append(id)
		else:
			blocked_ids.append(id)
	_expect(w.get_child_count()==start_children and not w.is_inside_tree(),gun+" leaked a mount or entered tree")
	report.store_line("ROW %s built=%d blocked=%d new_failures=%d allow=[%s] deny=[%s]" % [gun,built-start_built,rejected-start_rejected,failures.size()-start_failures,",".join(allowed_ids),",".join(blocked_ids)])
	report.flush()
	w.free()

func _coverage() -> void:
	# Derive totals from the independent fixtures, never the live catalog.
	var firearms := NATIVE + MODELS.keys()
	var pairs := firearms.size() * ACCESSORIES.size()
	var permitted := 0
	var markers := 0
	var aliases := 0
	for gun in firearms:
		for part in ACCESSORIES:
			if not _expected(part,gun):
				continue
			permitted += 1
			if part in MARKERS:
				markers += 1
			if gun in ALIAS:
				aliases += 1
	var fitted := 0
	for spec: Array in KITS.values():
		fitted += spec.size() - 1
	var previews := MODELS.size() + MELEE.size() + ACCESSORIES.size() + KITS.size() + 1 # NV goggles
	# Each gun has a body and moving action, plus a detachable magazine
	# where applicable. Kit previews reuse the already inspected surfaces.
	var surfaces := MODELS.size()*3 - INTERNAL.size() + COVERS.size() + MELEE.size() + ACCESSORIES.size() + 2 + 5 # NV mount and optics, bolt, two cams and two cords
	_expect(Catalog.WEAPONS.size()==MODELS.size() and Catalog.MELEE.size()==MELEE.size(),"weapon catalog changed")
	_expect(weapons==firearms.size() and cases==pairs and accepted==permitted and rejected==pairs-permitted and built==accepted,"firearm matrix incomplete")
	_expect(marker_count==markers and alias_checks==aliases,"marker or base alias coverage incomplete")
	_expect(blades==MELEE.size() and melee_denied==MELEE.size()*ACCESSORIES.size(),"melee coverage incomplete")
	_expect(kits==KITS.size() and kit_parts==fitted and kit_checks==fitted,"kit preview mounts incomplete")
	_expect(preview_boxes.size()==previews and inspected>=surfaces,"preview coverage incomplete")
	report.store_line("COVERAGE kits=%d kit_parts=%d kit_fits=%d base_aliases=%d melee=%d melee_blocked=%d" % [kits,kit_parts,kit_checks,alias_checks,blades,melee_denied])

func _ready() -> void:
	if DisplayServer.get_name()!="headless" or OS.get_user_data_dir().get_file()!="Field Kit QA":
		push_error("Matrix requires the headless Field Kit QA profile")
		get_tree().quit(2)
		return
	var out := OS.get_environment("FK_OUT")
	if not out.is_absolute_path() or not DirAccess.dir_exists_absolute(out):
		push_error("FK_OUT must point to an existing QA output directory")
		get_tree().quit(2)
		return
	report = FileAccess.open(out.path_join("result.txt"),FileAccess.WRITE)
	if not report:
		push_error("Unable to open QA result.txt")
		get_tree().quit(2)
		return
	var fk := get_node_or_null("/root/FieldKit")
	if not fk or Network.lobby_id!=0:
		report.store_line("ABORT requires FieldKit autoload in an offline process with no lobby")
		report.close()
		get_tree().quit(2)
		return
	report.store_line("DIRECT | Static off-tree geometry and compatibility. No live gameplay, rendering or multiplayer checks.")
	_load_bins()
	_previews(fk)
	for gun in NATIVE + MODELS.keys():
		_weapon(fk,gun)
	for key in MELEE:
		_melee(key)
	_coverage()
	_expect(not Catalog.compatible("wrap","unknown") and not Catalog.compatible("unknown","aks"),"unknown IDs accepted")
	report.store_line("DIRECT %s weapons=%d cases=%d allowed=%d mounted=%d blocked=%d preview_items=%d preview_surfaces=%d markers=%d checks=%d failures=%d" % ["PASS" if failures.is_empty() else "FAIL",weapons,cases,accepted,built,rejected,preview_boxes.size(),inspected,marker_count,checks,failures.size()])
	report.store_line("REVIEW | Native 50 mm skin bins against mounted bounds. Advisory gaps only, no claim of exact visual contact. samples=%d flags=%d" % [fit_checks,reviews.size()])
	for review in reviews:
		report.store_line("REVIEW " + review)
	report.store_line("FINISHED")
	report.close()
	get_tree().quit(0 if failures.is_empty() else 1)
