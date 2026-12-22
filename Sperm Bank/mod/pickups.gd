extends Node3D
## Bank Raid pickup table. The host rolls the supplied map's three
## Activators when the game resets its objects. All resulting objects use
## the native network spawner, interaction, hand physics and inventory.

# The scoped hunting rifle uses cartridges rather than an SVD magazine.
# The laser carbine has an integral sight. No seasonal variant or timed respawn
# was specified by the 39 active pickup records in the supplied scene.
const ITEMS = {
	"Medkit": "medkit", "SniperRifle": "hunter", "SniperAmmo": "magazine_hunter",
	"Shotgun": "izh", "ShotgunAmmo": "magazine_izh",
	"SMG": "mp", "SMGAmmo": "magazine_mp", "Pistol": "pm", "PistolAmmo": "magazine_pm",
	"heavyarmor": "bank_vest", "Binoculars": "bank_optic", "BloonCam": "bank_balloon",
	"CardboardDecoy": "bank_decoy", "RemoteCharge": "explosive_charge",
	"Grenade": "frag_grenade", "SmokeGrenade": "smoke_grenade",
	"CSGrenade": "tear_gas_grenade", "LaserSensor": "bank_sensor",
	"RedDot": "suchka", "Banana": "bank_peel",
}
const FALLBACKS = {
	"bank_vest": "shield_bzt", "bank_optic": "camera", "bank_peel": "beer",
	"bank_decoy": "plank", "bank_sensor": "tripwire", "bank_balloon": "camera",
}
const GUN_WEIGHTS = {"SMG": 4, "Pistol": 4, "Sniper": 1, "Empty": 3}
const ITEM_WEIGHTS = {
	"SMGAmmo": 3, "PistolAmmo": 3, "SniperAmmo": 1, "Grenade": 1, "SmokeGrenade": 1,
	"CSGrenade": 1, "LaserSensor": 1, "RemoteCharge": 1, "CardboardDecoy": 1,
	"Banana": 1, "Binoculars": 1, "RedDot": 1, "Empty": 4,
}


class RoundSpawner extends ObjectRespawner:
	func respawn():
		# Wait until the physics space can be safely queried. Reset may run
		# while last round's objects are still queued for deletion.
		get_parent().set_physics_process(true)


var _fixed: Array = []
var _groups: Dictionary = {}
var _shapes: Dictionary = {}
var _occupied: Array[AABB] = []
var _rng := RandomNumberGenerator.new()
var spawned: Array[Item] = []


func setup() -> void:
	set_physics_process(false)
	var folder: String = get_script().resource_path.get_base_dir()
	# All peers need to resolve the same scene IDs before the host resets.
	var items := ITEMS.duplicate()
	for key in items:
		var id: String = items[key]
		if not FALLBACKS.has(id):
			continue
		var file := "balloon" if id == "bank_balloon" else "pickups_" + id.trim_prefix("bank_")
		var path := folder.path_join(file + ".tscn")
		if not Globals.object_list.has(id) and ResourceLoader.exists(path):
			var scene := load(path) as PackedScene
			if scene:
				Globals.object_list[id] = scene
		if not Globals.object_list.has(id) or Globals.object_list[id].resource_path != path:
			items[key] = FALLBACKS[id]
	if not Network.is_host:
		return
	var map = get_parent()
	for row in map.data.loot:
		var source: String = row[0]
		if not ITEMS.has(source):
			push_warning("[Bank Raid] Unknown pickup " + source)
			continue
		var point: Vector3 = map.vec(row[1])
		var path: PackedStringArray = row[2].split("/", false)
		if path.size() >= 4 and path[1].begins_with("Random"):
			var group := path[1]
			# Group the gun and its own ammunition into a single roll.
			var option := path[2].trim_suffix("Parent")
			if not _groups.has(group):
				_groups[group] = {}
			if not _groups[group].has(option):
				_groups[group][option] = []
			_groups[group][option].append([items[source], point])
		else:
			if items[source] == "shield_bzt" and path[-1].ends_with("(2)"):
				# The native shields are wider than the vests. Lay the
				# second beside the desk so neither blocks the other.
				point += Vector3.LEFT * 0.82
			_fixed.append([items[source], point])
			# The two fixed weapon proxies have no local ammo proxy. The
			# shotgun and all three jeep options already have a matching one.
			if source in ["SMG", "SniperRifle"]:
				_fixed.append(["magazine_" + ITEMS[source], point + Vector3.BACK * 0.37])
	var reset := RoundSpawner.new()
	reset.name = "RoundSpawner"
	add_child(reset)


func _roll(weights: Dictionary) -> String:
	var choices: Array[String] = []
	for key in weights:
		for i in weights[key]:
			choices.append(key)
	return choices[_rng.randi_range(0, choices.size() - 1)]


func _physics_process(_delta: float) -> void:
	set_physics_process(false)
	if not Network.is_host:
		return
	var rolls := {}
	for group: String in _groups:
		rolls[group] = _roll(GUN_WEIGHTS if group.begins_with("RandomGun") else ITEM_WEIGHTS)
	_spawn(rolls)


func _spawn(rolls: Dictionary) -> void:
	var entries := _fixed.duplicate()
	for group: String in rolls:
		var option: String = rolls[group]
		if option == "Empty":
			continue
		var batch: Array = _groups[group][option]
		entries.append_array(batch)
		if option == "RemoteCharge":
			entries.append(["detonator", batch[0][1] + Vector3.RIGHT * 0.23])
		elif option == "RedDot":
			entries.append(["magazine_suchka", batch[0][1] + Vector3.RIGHT * 0.25])
	spawned.clear()
	_occupied.clear()
	# Reserve the larger footprints first so a magazine doesn't take the
	# only usable patch of a table, jeep roof or chair.
	entries.sort_custom(func(a, b): return _bounds(a[0]).size.length_squared() > _bounds(b[0]).size.length_squared())
	for entry in entries:
		_place(entry[0], entry[1])
	print("[Bank Raid] ", spawned.size(), " native pickups / ", rolls)


func _bounds(id: String) -> AABB:
	if not _shapes.has(id):
		var sample: Item = Globals.get_object(id).instantiate()
		var result := AABB()
		for child in sample.get_children():
			if child is CollisionShape3D and child.shape and not child.disabled:
				var box: AABB = child.transform * child.shape.get_debug_mesh().get_aabb()
				result = result.merge(box) if result.has_volume() else box
		sample.free()
		_shapes[id] = result
	return _shapes[id]


func _place(id: String, point: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var box := _bounds(id)
	var fit := BoxShape3D.new()
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = fit
	query.collision_mask = 1
	# Search around the authored position, not around the origin of the
	# replacement item's grip. A native gun's pivot can be far from its center.
	for radius in [0.0, 0.2, 0.42, 0.68, 1.0, 1.3]:
		for i in (1 if radius == 0.0 else 8):
			var candidate: Vector3 = point + Vector3.BACK.rotated(Vector3.UP, i * PI / 4) * radius
			var ray := PhysicsRayQueryParameters3D.create(candidate + Vector3.UP * 0.3, candidate + Vector3.DOWN * 1.8, 1)
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or hit.normal.y < 0.82:
				continue
			for yaw in [0.0, PI / 2]:
				var rotation := Vector3(0, yaw, PI / 2)
				var basis := Basis.from_euler(rotation)
				var bounds := Transform3D(basis, Vector3.ZERO) * box
				var center: Vector3 = hit.position + Vector3.UP * (bounds.size.y / 2 + 0.065)
				var volume := AABB(center - bounds.size / 2, bounds.size).grow(0.018)
				if _intersects(volume):
					continue
				query.transform = Transform3D(Basis.IDENTITY, center)
				fit.size = volume.size
				if not space.intersect_shape(query, 1).is_empty():
					continue
				var item: Item = Globals.spawn_object(id, Network.steam_id, center - bounds.get_center(), rotation)
				if item:
					_occupied.append(volume)
					spawned.append(item)
				return
	push_warning("[Bank Raid] No clear surface for %s near %s" % [id, point])


func _intersects(volume: AABB) -> bool:
	for other in _occupied:
		if other.intersects(volume):
			return true
	return false
