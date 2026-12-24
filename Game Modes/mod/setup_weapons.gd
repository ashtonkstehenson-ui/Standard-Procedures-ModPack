extends "res://multiplayer/bullet_spawner.gd"
## A drawn rifle can straddle a thin pre-round barrier. The hand joint then
## fights the wall every physics tick. Only the held gun and installed parts
## may cross that barrier. Players, thrown items and shots still hit it.
const OWNED := &"pack_held_gun_barriers"

static func _setup_active() -> bool:
	return is_instance_valid(Globals.gamemode) and Globals.gamemode.current_phase == GamemodeManager.PHASE.SETUP

# Apply this on the host before native replication, including pooled bullets.
# A muzzle through a barrier would start the bullet behind the wall. Bring
# the origin just inside so the usual impact code handles the shot.
func propagate_spawn(authority_id: int, unique_id: int, data: Dictionary = {}):
	if Network.is_host and _setup_active() and not str(data.get("owner_item_path", "")).is_empty():
		var gun := get_node_or_null(data.owner_item_path) as Weapon
		if gun and _in_hand(gun) and gun.has_meta(OWNED):
			var human: Human = gun.anchor_master.human
			if is_instance_valid(human) and is_instance_valid(human.head):
				var query := PhysicsRayQueryParameters3D.create(human.head.global_position, data.position, 1)
				var hit := gun.get_world_3d().direct_space_state.intersect_ray(query)
				if hit.get("collider") is SetupBarrier:
					data.position = hit.position + hit.normal * 0.02
	return super(authority_id, unique_id, data)

static func phase_changed(previous: int) -> void:
	if previous == GamemodeManager.PHASE.SETUP or _setup_active():
		for item in Globals.main.world.object_spawner.get_children():
			if item is Weapon:
				_refresh(item)

static func observe(node: Node) -> void:
	if node is Item:
		var refresh := _refresh.bind(node)
		node.attached.connect(refresh)
		node.detached.connect(refresh)

static func _in_hand(gun: Weapon) -> bool:
	return gun.is_attached and is_instance_valid(gun.anchor_master) and gun.anchor_master is Arm

static func _refresh(item: Item) -> void:
	if item is Weapon:
		var held := _setup_active() and _in_hand(item)
		_set_held(item, held)
		for part in item.attachments:
			if is_instance_valid(part):
				_set_held(part, held)
	elif item.is_attached and is_instance_valid(item.anchor_master) and item.anchor_master is Weapon:
		# Magazines can be inserted or ejected without redrawing the gun.
		_set_held(item, _setup_active() and _in_hand(item.anchor_master))
	elif item.has_meta(OWNED):
		_set_held(item, false)

static func _set_held(item: Item, held: bool) -> void:
	if item.has_meta(OWNED):
		if held:
			return
		for barrier in item.get_meta(OWNED):
			if is_instance_valid(barrier):
				item.remove_collision_exception_with(barrier)
		item.remove_meta(OWNED)
	elif held:
		var added: Array[SetupBarrier] = []
		var existing := item.get_collision_exceptions()
		for barrier in item.get_tree().get_nodes_in_group(&"setupbarrier"):
			if barrier is SetupBarrier and barrier not in existing:
				item.add_collision_exception_with(barrier)
				added.append(barrier)
		if not added.is_empty():
			item.set_meta(OWNED, added)
