extends RefCounted
## Stock feeds come from the weapon itself. Never accept an arbitrary object
## ID from a client, even if it exists in the game's object registry.
const Catalog = preload("catalog.gd")
const REFILLS := ["magazine_izh","magazine_hunter","magazine_revolver","magazine_osa"]
var _sizes := {}
var _feeds := {}

func size_of(id:String) -> int:
	if not Globals.object_list.has(id):return 1000
	if not _sizes.has(id):
		var item = Globals.object_list[id].instantiate()
		_sizes[id] = item.inventory_size if item is Item and item.can_stow else 1000
		item.free()
	return _sizes[id]

func fits(h:Human, ids:Array) -> bool:
	var used := 0
	for item in h.inventory.get_all_items():
		used += item.inventory_size
	for id in ids:
		used += size_of(id)
	return used <= h.inventory.MAX_WEIGHT

func _feed(id:String) -> Dictionary:
	if _feeds.has(id):return _feeds[id]
	var key := id.trim_prefix("magazine_fk_")
	var spec: Dictionary = Catalog.WEAPONS.get(key,{})
	var rounds := 0
	var kind := "Magazine"
	if not spec.is_empty():
		rounds = spec.rounds
		if key == "claw":kind = "Cassette"
		elif key in ["pike","sable","bison"]:kind = "Refill"
	else:
		var spare = Globals.object_list[id].instantiate()
		if spare is Item:rounds = spare.max_bullets
		spare.free()
		if id in REFILLS:kind = "Refill"
	if rounds<=0:return {}
	if rounds>=80:kind = "Drum"
	var price := 10 if rounds<=20 else (15 if rounds<=35 else (20 if rounds<=50 else 35))
	var unit := "bolts" if key=="claw" else ("shells" if key in ["bison","sable"] or id in ["magazine_saiga","magazine_izh"] else "rounds")
	var fit := "%d %s" % [rounds,unit]
	if not spec.is_empty() and key!="claw":fit += "  /  "+spec.caliber
	var desc := "Adds one full %s to your inventory. Reload when ready." % ("refill pack" if kind=="Refill" else kind.to_lower())
	_feeds[id] = {"id":id,"page":"Ammo","price":price,"slot":kind,"fit":fit,"desc":desc,"summary":desc}
	return _feeds[id]

func offers(guns:Array, human:Human) -> Array:
	var rows := {}
	for gun in guns:
		# The first feed is the same one the native kit and Freeplay issue.
		# Shared feeds (e.g. PM and PB) appear only once.
		if gun.valid_magazine_ids.is_empty():continue
		var id:String = gun.valid_magazine_ids.front()
		if not id.begins_with("magazine_") or not Globals.object_list.has(id):continue
		if rows.has(id):
			if gun.inventory_name not in rows[id].title.split(" / "):
				rows[id].title += " / "+gun.inventory_name
			continue
		var row := _feed(id).duplicate()
		if row.is_empty():continue
		row.title = gun.inventory_name
		row.count = 0
		rows[id] = row
	if not rows.is_empty():
		for item in human.inventory.get_all_items():
			if rows.has(item.id) and item.bullets_left>0 and item.anchor_master==human:
				rows[item.id].count += 1
	return rows.values()

# A shop preview must never run item physics, network or inventory scripts.
func preview(id:String) -> Node3D:
	var model := Node3D.new()
	var sample = Globals.object_list[id].instantiate()
	_collect(sample,model,Transform3D.IDENTITY)
	sample.free()
	return model

func _collect(node:Node,model:Node3D,pose:Transform3D):
	if node is Node3D:
		if not node.visible and node.get_parent():return
		pose = pose*node.transform
	if node is MeshInstance3D and node.mesh:
		var mesh := MeshInstance3D.new()
		mesh.mesh=node.mesh
		mesh.material_override=node.material_override
		for i in node.mesh.get_surface_count():
			mesh.set_surface_override_material(i,node.get_surface_override_material(i))
		mesh.transform=pose
		model.add_child(mesh)
	for child in node.get_children():_collect(child,model,pose)
