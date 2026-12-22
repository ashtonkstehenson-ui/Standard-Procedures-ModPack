extends Node3D
## Mechanics outside the stock scene format. All transforms are in map space.
const FAN := Vector3(-10.53, 5.743, 28.98)
const ENTRANCE := Vector3(-48.311,-5.131,10.471)
const BUCKET := Vector3(-12.238,-2.99,23.418)
const NOTE := Vector3(-10.56,-2.14,-14.32)
const BASE := Vector3(-15.52,-3.3,-13.79)
const TOP := Vector3(-14.07,3.30,-13.79)
const SPIN := 0.51
const ROTOR := 3.3
var fan: Node3D
var fan_sound: AudioStreamPlayer3D
var turnstile := AnimatableBody3D.new()
var bucket := RigidBody3D.new()
var _climber: Human
var _ascending := false
var _time := 0.0
var _start: Vector3
var _climb_prompt := Label.new()
var _cooldowns := {}
var _clock := 0.0
var _sync := 0.0
var _bound := false
var _note: Label3D

func setup() -> void:
	process_physics_priority = 88
	var map = get_parent()
	fan = Node3D.new()
	fan.name = "Rotor"
	add_child(fan)
	fan.position = FAN
	map.moving_mesh(int(map.data.fan)).reparent(fan,true)
	fan_sound = AudioStreamPlayer3D.new()
	fan_sound.stream = AudioStreamWAV.load_from_file(map.content.path_join("a519.wav"))
	fan_sound.volume_db = -5
	fan.add_child(fan_sound)

	turnstile.name = "RevolvingDoor"
	turnstile.position = ENTRANCE
	add_child(turnstile)
	map.moving_mesh(1422).reparent(turnstile,true)
	for n in 2:
		var wing := CollisionShape3D.new()
		var leaf := BoxShape3D.new()
		leaf.size = Vector3(3.65,2.17,0.055)
		wing.shape = leaf
		wing.rotation.y = n * PI / 2
		turnstile.add_child(wing)

	bucket.name = "Pail"
	bucket.position = BUCKET
	bucket.mass = 0.40
	bucket.freeze = not Network.is_host
	bucket.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.248
	cyl.height = 0.48
	var hull := CollisionShape3D.new()
	hull.shape = cyl
	bucket.add_child(hull)
	add_child(bucket)
	map.moving_mesh(1314).reparent(bucket,true)

	var canvas := CanvasLayer.new()
	add_child(canvas)
	canvas.add_child(_climb_prompt)
	_climb_prompt.set_anchors_preset(Control.PRESET_CENTER)
	_climb_prompt.position = Vector2(-180,130)
	_climb_prompt.size = Vector2(360,45)
	_climb_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_climb_prompt.add_theme_font_size_override("font_size",19)
	_climb_prompt.add_theme_constant_override("outline_size",6)
	_climb_prompt.hide()
	_note = Label3D.new()
	_note.text = map.data.note
	_note.pixel_size = 0.00066
	_note.font_size = 24
	_note.position = NOTE
	_note.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_note.modulate = Color("fff5ce")
	add_child(_note)

func _reset(_previous: int) -> void:
	if get_parent().get_parent().gamemode.current_phase != GamemodeManager.PHASE.WAITINGROOM: return
	_cooldowns.clear()
	bucket.transform = Transform3D(Basis.IDENTITY, BUCKET)
	bucket.linear_velocity = Vector3.ZERO
	bucket.angular_velocity = Vector3.ZERO

func _local() -> Human:
	var p := Globals.get_player_by_id(Network.steam_id)
	if p and p.avatar is Human and p.avatar.authority and p.avatar.alive:
		return p.avatar
	return null

func _side(h: Human) -> int:
	if not h or h.frozen or h.is_ragdoll or h.is_stunned or h.is_bound or h.is_restrained or h.is_arrested: return 0
	var p := h.player
	if p.is_typing or p.pause_menu.visible or p.admin_menu_active or p.buy_menu_active or h.free_mouse_override: return 0
	var hip := h.hips.global_position
	# The controller briefly reports airborne on the last step and under
	# the skylight. Accept a slow-moving hip at either mount in that frame.
	if not h.is_grounded and absf(h.hips.linear_velocity.y) > 2.0: return 0
	if hip.distance_to(BASE+Vector3.UP*0.9)<1.15: return 1
	if hip.distance_to(TOP+Vector3.UP*0.9)<1.04: return -1
	return 0

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.physical_keycode != KEY_J and event.keycode != KEY_J: return
	var h := _local()
	if not h: return
	if h == _climber:
		_climber = null
	else:
		var side := _side(h)
		if side == 0: return
		_climber = h
		_ascending = side > 0
		_time = 0
		_start = h.hips.global_position
	get_viewport().set_input_as_handled()

func _ladder(h: Human, dt: float) -> void:
	_climb_prompt.hide()
	if not h or _climber != h or h.is_ragdoll or h.forced_ragdoll or h.is_stunned or h.frozen or h.is_restrained:
		_climber = null
		var side := _side(h)
		if side:
			_climb_prompt.text = "[J]   CLIMB " + ("UP" if side == 1 else "DOWN")
			_climb_prompt.show()
		return
	_time += dt
	_climb_prompt.show()
	_climb_prompt.text = "[J]   LET GO"
	var u := _time if _ascending else 4.8-_time
	var target := Vector3(-15.31, -2.36, BASE.z)
	target.y = lerpf(-2.36,4.53,clampf((u-.45)/3.55,0,1)) - 0.22*smoothstep(4.50,4.8,u)
	target.x = lerpf(-15.31,TOP.x,smoothstep(4.0,4.8,u))
	target = _start.lerp(target,smoothstep(0,.42,_time))
	var delta := target-h.hips.global_position
	if delta.length() > 1.15 or _time >= 4.92:
		_climber = null
		return
	h.get_node("falling_ragdoll_timer").stop()
	var v := (delta/dt).limit_length(3.4)
	for bone: HumanBone in h.bones.get_children():
		if bone.disabled or bone.severed: continue
		var offset := Vector3.ZERO
		if bone == h.head: offset.y = 0.64
		if bone == h.shoulders: offset.y = 0.42
		if bone == h.foot_L or bone == h.foot_R:
			var s := 1 if bone == h.foot_L else -1
			offset = Vector3(0.08,-0.83+0.07*s*sin(_time*11),0.13*s)
		var correction := (h.hips.global_position + offset - bone.global_position) * 12.0
		bone.linear_velocity = v + (correction.limit_length(3.0) if offset!=Vector3.ZERO else Vector3.ZERO)

func _hazards(dt: float) -> void:
	for h: Human in Globals.get_all_humans():
		if not h.alive or not is_instance_valid(h.hips): continue
		var hip := h.hips.global_position
		if hip.y < -17.0:
			Network.send(0,h,"RPC_kill")
			continue
		if hip.distance_squared_to(FAN)>38.0: continue
		_cooldowns[h.id] = float(_cooldowns.get(h.id,0.0))-dt
		if _cooldowns[h.id]>0: continue
		for bone: HumanBone in h.bones.get_children():
			if bone.severed or bone.disabled: continue
			var p := fan.to_local(bone.global_position)
			if absf(p.y)>0.2 or Vector2(p.x,p.z).length()>4.35: continue
			if minf(absf(p.x),absf(p.z))>0.5 and absf(absf(p.x)-absf(p.z))>0.65: continue
			_cooldowns[h.id] = 0.6
			Network.send(0,bone,"RPC_take_damage",[8.5,HumanBone.DAMAGETYPE.SHARP])
			Network.send(0,h,"RPC_toggle_ragdoll",[true])
			Network.send(0,self,"RPC_fan_noise")
			break

func RPC_fan_noise(sender: int) -> void:
	if Network.is_member_host(sender): fan_sound.play()

func RPC_mechanics(sender: int, stamp: float, pose: Transform3D) -> void:
	if Network.is_host or not Network.is_member_host(sender): return
	_clock = stamp
	bucket.global_transform = pose

func _physics_process(dt: float) -> void:
	if not _bound:
		var mode = get_parent().get_parent().gamemode
		if not mode: return
		mode.phase_started.connect(_reset)
		_bound = true
	_clock += dt
	fan.rotation.y = _clock*ROTOR
	turnstile.rotation.y = _clock*SPIN
	var h := _local()
	_note.visible = h != null and h.head.global_position.distance_squared_to(NOTE)<9.0
	_ladder(h,dt)
	if Network.is_host:
		_hazards(dt)
		_sync -= dt
		if _sync<=0 and Network.lobby_verified_members.size()>1:
			_sync = 0.5 if bucket.sleeping else 0.08
			Network.send(-1,self,"RPC_mechanics",[_clock,bucket.global_transform])
