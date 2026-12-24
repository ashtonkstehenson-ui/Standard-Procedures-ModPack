extends CanvasLayer
## F7 requests a short step away from a snag. Only the host samples the
## stationary player, tests the way out and selects the displacement.
const HOLD := 1.25
const COOLDOWN := 15.0
const LIMIT := 1.05
const WORLD := 1
var pending := {}
var cooldowns := {}
var _held := false
var _waiting := false
var _time := 0.0
var _request := 0
var _avatar: Human
var _approval := []
var _notice := Label.new()

func _ready() -> void:
	layer = 15
	add_child(_notice)
	_notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_notice.position = Vector2(-330, 142)
	_notice.size = Vector2(660, 42)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.add_theme_font_size_override("font_size", 19)
	_notice.add_theme_constant_override("outline_size", 5)
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.hide()

func _blocked(h: Human) -> bool:
	if not is_instance_valid(h) or not h.alive or h.is_queued_for_deletion(): return true
	if h.frozen or h.is_stunned or h.is_arrested or h.is_bound or h.is_restrained or h.forced_ragdoll or h.is_ragdoll: return true
	if h.grabbed_object_L or h.grabbed_object_R: return true
	for arm in [h.armL_manager, h.armR_manager]:
		var item: Item = arm.attached_item
		if item and (not item.can_stow or item.id in ["cash_run_bag","bank_case"]): return true
	return false

func _active() -> bool:
	return is_instance_valid(Globals.gamemode) and Globals.gamemode.current_phase == GamemodeManager.PHASE.INGAME

func _local_request() -> bool:
	var p := Globals.get_player_by_id(Network.steam_id)
	if not p or not p.avatar is Human or p.is_typing or p.pause_menu.visible or p.admin_menu_active or p.buy_menu_active or p.input_holding_show_inventory: return false
	var h := p.avatar as Human
	if not h.authority or h.free_mouse_override: return false
	var map := Globals.gamemode.level.map as Node
	var ladder := map.get_node_or_null("Ladders") if is_instance_valid(map) else null
	if ladder and ladder.get("climber") == h: return false
	for line in get_tree().get_nodes_in_group("BankRaidZipline"):
		if line.rider == h: return false
	return not _blocked(h)

func _physics_process(delta: float) -> void:
	if not _active():
		_approval.clear()
		_avatar = null
		pending.clear()
		cooldowns.clear()
		_held = false
		_waiting = false
		_time = 0.0
		_notice.hide()
		return
	var key := Input.is_physical_key_pressed(KEY_F7)
	if key and not _held and _local_request():
		_held = true
		_waiting = true
		_time = HOLD
		_request += 1
		_avatar = Globals.get_human_by_id(Network.steam_id)
		_approval.clear()
		Network.send(1, self, "RPC_start", [_request, str(_avatar.name)])
	elif not key:
		_held = false
	if _waiting and (not key or not _local_request() or _avatar != Globals.get_human_by_id(Network.steam_id)):
		Network.send(1, self, "RPC_cancel", [_request])
		_approval.clear()
		_waiting = false
		_time = 0.0
	if Network.is_host:
		for id in cooldowns.keys():
			cooldowns[id] -= delta
			if cooldowns[id] <= 0.0: cooldowns.erase(id)
		for id in pending.keys(): _advance(id, delta)
	if _waiting and not _approval.is_empty():
		# The owner consumes host approval on a physics tick, after checking
		# input again. Release, respawn or a closing door cancels the move.
		var applied := _apply_step(_avatar, _approval[0], _approval[1])
		_feedback("Freed from obstruction" if applied else "Path changed. Step cancelled.")
	_time -= delta
	if _waiting:
		_notice.text = "Keep still    /    Hold F7 to get unstuck    %.1f" % maxf(_time,0.0)
		if _time < -2.0: _waiting = false
	_notice.visible = (_waiting or _time > 0.0) and not Globals.hud_hidden

func RPC_start(sender: int, serial: int, body: String) -> void:
	if not Network.is_host or not _active() or not Network.lobby_members.has(sender) or pending.has(sender): return
	var h: Human = Globals.get_human_by_id(sender)
	if _blocked(h) or str(h.name) != body: return
	if cooldowns.has(sender):
		Network.send(sender,self,"RPC_result",[serial,"Try again in %d seconds" % ceili(cooldowns[sender])])
		return
	pending[sender] = [h, h.hips.global_position, HOLD, serial]

func RPC_cancel(sender: int, serial: int) -> void:
	if Network.is_host and pending.has(sender) and pending[sender][3] == serial:
		pending.erase(sender)

func RPC_result(sender: int, serial: int, message: String) -> void:
	if sender != Network.get_host_member_id() or serial != _request or not _waiting: return
	_feedback(message)

func _feedback(message: String) -> void:
	_approval.clear()
	_waiting = false
	_notice.text = message
	_time = 1.8

func _advance(id: int, delta: float) -> void:
	var attempt: Array = pending[id]
	var h: Human = Globals.get_human_by_id(id)
	if not Network.lobby_members.has(id) or _blocked(h) or attempt[0] != h:
		pending.erase(id)
		return
	if h.hips.global_position.distance_to(attempt[1]) > 0.19:
		pending.erase(id)
		Network.send(id,self,"RPC_result",[attempt[3],"Stop moving, then hold F7"])
		return
	attempt[2] -= delta
	if attempt[2] > 0.0: return
	pending.erase(id)
	var change := _escape(h)
	if change == Vector3.ZERO:
		Network.send(id,self,"RPC_result",[attempt[3],"No safe step away from an obstruction here"])
		return
	cooldowns[id] = COOLDOWN
	var origin := h.hips.global_position
	Network.send(id,self,"RPC_step",[attempt[3],str(h.name),origin,origin + change])

func _floor(space: PhysicsDirectSpaceState3D, at: Vector3, depth: float) -> Dictionary:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at - Vector3.UP * depth, WORLD))
	if hit.is_empty() or hit.normal.y < 0.78: return {}
	return hit

func _escape(h: Human) -> Vector3:
	var space := h.get_world_3d().direct_space_state
	var origin := h.hips.global_position
	var ground := _floor(space,origin,1.38)
	if ground.is_empty() or origin.y - ground.position.y < 0.28: return Vector3.ZERO
	var start: Vector3 = ground.position
	var shape := CapsuleShape3D.new()
	shape.radius = 0.43
	# The host can inspect replicated bone positions even if the remote
	# client's crouch input isn't replicated. Only use the shorter envelope
	# when both head and hips are actually down.
	var height := _height(h,start)
	shape.height = height - 0.10
	var check := PhysicsShapeQueryParameters3D.new()
	check.shape = shape
	check.collision_mask = WORLD
	check.transform = Transform3D(Basis.IDENTITY,start + Vector3.UP * (height * 0.5 + 0.03))
	var contact := space.get_rest_info(check)
	if contact.is_empty() or absf(contact.normal.y) > 0.80:
		# A small lip under the rounded end of the capsule can still catch
		# a foot. Test low horizontal faces without treating a slope as a wall.
		contact = {}
		var toe := start + Vector3.UP * 0.13
		for i in 8:
			var ray := PhysicsRayQueryParameters3D.create(toe,toe + Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8) * 0.38,WORLD)
			var hit := space.intersect_ray(ray)
			if not hit.is_empty() and absf(hit.normal.y) < 0.65:
				contact = hit
				break
		if contact.is_empty(): return Vector3.ZERO
	var away: Vector3 = contact.normal.slide(Vector3.UP).normalized()
	for distance in [0.44, 0.72, LIMIT]:
		for angle in [0, 30, -30, 60, -60, 85, -85]:
			var flat: Vector3 = away.rotated(Vector3.UP,deg_to_rad(angle)) * distance
			var target := _floor(space,start + flat + Vector3.UP * 0.24,0.48)
			if target.is_empty(): continue
			var end: Vector3 = target.position
			if _clear(h,space,start,end,height): return end - start
	return Vector3.ZERO

func _height(h: Human, start: Vector3) -> float:
	var low := h.head.global_position.y - start.y < 1.20 and h.hips.global_position.y - start.y < 0.81
	return 1.30 if low else 1.82

func _clear(h: Human, space: PhysicsDirectSpaceState3D, start: Vector3, end: Vector3, height: float) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = height
	var check := PhysicsShapeQueryParameters3D.new()
	check.shape = shape
	check.collision_mask = WORLD
	check.transform = Transform3D(Basis.IDENTITY,end + Vector3.UP * (height * 0.5 + 0.05))
	if not space.intersect_shape(check,1).is_empty(): return false
	for other: Human in Globals.get_all_humans():
		if other != h and other.hips.global_position.distance_to(end + Vector3.UP * 0.85) < 1.1: return false
	return _clear_path(space,start,end,height)

func _clear_path(space: PhysicsDirectSpaceState3D, start: Vector3, end: Vector3, headroom := 1.82) -> bool:
	# Keep the feet on one continuous floor. Concave walls are two-sided.
	# Reject a clear landing behind a thin panel or across a shaft.
	for point in [start.lerp(end,0.5), end]:
		for side in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
			if _floor(space,point + side * 0.16 + Vector3.UP * 0.22,0.44).is_empty(): return false
	for height in [0.13,0.66,1.1,headroom-0.25]:
		var up: Vector3 = Vector3.UP * height
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(start + up,end + up,WORLD)).is_empty(): return false
	var shape := CapsuleShape3D.new()
	shape.radius = 0.135
	shape.height = headroom - 0.38
	var sweep := PhysicsShapeQueryParameters3D.new()
	sweep.shape = shape
	sweep.transform = Transform3D(Basis.IDENTITY,start + Vector3.UP * (headroom * 0.5 + 0.01))
	sweep.collision_mask = WORLD
	sweep.motion = end - start
	return space.cast_motion(sweep)[0] >= 1.0

func RPC_step(sender: int, serial: int, body: String, origin: Vector3, target: Vector3) -> void:
	if sender != Network.get_host_member_id() or not _active() or not _waiting or serial != _request: return
	if not is_instance_valid(_avatar) or str(_avatar.name) != body or not _approval.is_empty(): return
	if not origin.is_finite() or not target.is_finite() or origin.distance_to(target) > LIMIT + 0.04: return
	_approval = [origin,target]

func _apply_step(h: Human, origin: Vector3, target: Vector3) -> bool:
	if _blocked(h) or not h.authority or h != Globals.get_human_by_id(Network.steam_id): return false
	if h.hips.global_position.distance_to(origin) > 0.16: return false
	var change := target - h.hips.global_position
	if absf(change.y) > 0.25 or Vector2(change.x,change.z).length() > LIMIT + 0.01: return false
	var space := h.get_world_3d().direct_space_state
	var floor_hit := _floor(space,h.hips.global_position,1.38)
	if floor_hit.is_empty(): return false
	var start: Vector3 = floor_hit.position
	var end := start + change
	var landing := _floor(space,end + Vector3.UP * 0.12,0.24)
	if landing.is_empty() or not _clear(h,space,start,end,_height(h,start)): return false
	# Only the owning simulation moves its pose. Native Human replication
	# then transmits the changed pose, the same way it does on a zipline.
	for bone: HumanBone in h.bones.get_children():
		if not bone.severed: _shift(bone,change)
	h.center_of_mass += change
	h.counterweight += change
	for cast in [h.ground_shapecast,h.stability_shapecast,h.belly_shapecast,h.waist_shapecast]:
		cast.force_shapecast_update()
	var moved := []
	for arm in [h.armL_manager,h.armR_manager]:
		var item: Item = arm.attached_item
		if not item or item in moved: continue
		_shift(item,change)
		moved.append(item)
		if item is Weapon:
			var mag := item.find_attachment("magazine")
			if mag and mag.is_attached and mag.anchor_master == item and not mag in moved:
				_shift(mag,change)
				moved.append(mag)
	return true

func _shift(part: RigidBody3D, change: Vector3) -> void:
	part.global_position += change
	part.linear_velocity = Vector3.ZERO
	part.angular_velocity = Vector3.ZERO
	part.reset_physics_interpolation()
