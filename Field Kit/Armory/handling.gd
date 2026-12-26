extends RefCounted
## Shot centers in degrees relative to the barrel. The native random cone,
## movement, chamber state, recoil impulse and network shot path stay active.
## Hold at cadence, blend toward center during pauses, then start fresh.
const PATTERNS = {
	"claw": {"feel":"Soft string kick.", "hold":0.48, "reset":0.68, "loop":1, "path":[
		Vector2.ZERO, Vector2(0.05,0.17), Vector2(-0.04,0.23), Vector2(0.08,0.28) ]},
	"rook": {"feel":"Quick upward steps, slight right.", "hold":0.2, "reset":0.46, "loop":4, "path":[
		Vector2(0,0),Vector2(0.11,0.32),Vector2(0.18,0.57),Vector2(0.12,0.74),
		Vector2(0.29,0.87),Vector2(0.43,0.91),Vector2(0.22,0.97),Vector2(0.08,0.88) ]},
	"hush": {"feel":"Tight left hook.", "hold":0.19, "reset":0.5, "loop":4, "path":[
		Vector2(0,0),Vector2(-0.14,0.28),Vector2(-0.3,0.47),Vector2(-0.41,0.58),
		Vector2(-0.39,0.74),Vector2(-0.24,0.82),Vector2(-0.16,0.79),Vector2(-0.32,0.67) ]},
	"swift": {"feel":"Low, smooth left sweep.", "hold":0.123, "reset":0.39, "loop":6, "path":[
		Vector2(0,0),Vector2(-0.04,0.17),Vector2(-0.12,0.31),Vector2(-0.24,0.48),
		Vector2(-0.32,0.6),Vector2(-0.44,0.7),Vector2(-0.56,0.77),Vector2(-0.67,0.85),
		Vector2(-0.72,0.91),Vector2(-0.66,0.98),Vector2(-0.51,0.96),Vector2(-0.35,0.91),
		Vector2(-0.31,0.84),Vector2(-0.39,0.81) ]},
	"jackal": {"feel":"Hard climb, swings right then left.", "hold":0.15, "reset":0.67, "loop":7, "path":[
		Vector2(0,0),Vector2(0.14,0.49),Vector2(0.34,0.92),Vector2(0.62,1.35),
		Vector2(0.96,1.69),Vector2(1.15,2.03),Vector2(1.04,2.24),Vector2(0.79,2.39),
		Vector2(0.41,2.48),Vector2(0.03,2.33),Vector2(-0.36,2.26),Vector2(-0.57,2.35),
		Vector2(-0.44,2.56),Vector2(-0.16,2.65),Vector2(0.24,2.49),Vector2(0.57,2.41) ]},
	"warden": {"feel":"Wide, climbing zigzag.", "hold":0.146, "reset":0.79, "loop":8, "path":[
		Vector2(0,0),Vector2(-0.19,0.49),Vector2(-0.55,0.95),Vector2(-0.88,1.29),
		Vector2(-0.55,1.61),Vector2(-0.25,1.85),Vector2(0.29,2.14),Vector2(0.61,2.33),
		Vector2(1.02,2.39),Vector2(1.4,2.52),Vector2(1.17,2.79),Vector2(0.62,2.7),
		Vector2(0.08,2.84),Vector2(-0.49,2.96),Vector2(-1.02,2.77),Vector2(-1.37,2.58),
		Vector2(-1.08,2.46),Vector2(-0.46,2.53),Vector2(0.04,2.38),Vector2(0.52,2.32) ]},
	"atlas": {"feel":"Gradual rise, long left drift.", "hold":0.165, "reset":0.72, "loop":8, "path":[
		Vector2(0,0),Vector2(0.04,0.33),Vector2(0.12,0.61),Vector2(0.14,0.85),
		Vector2(0.1,1.06),Vector2(-0.04,1.34),Vector2(-0.22,1.53),Vector2(-0.39,1.77),
		Vector2(-0.48,1.83),Vector2(-0.71,1.87),Vector2(-0.94,1.91),Vector2(-1.12,2.03),
		Vector2(-1.19,2.14),Vector2(-0.98,2.22),Vector2(-0.76,2.18),Vector2(-0.52,2.1),
		Vector2(-0.33,2.06),Vector2(-0.12,2.02),Vector2(-0.09,1.91),Vector2(-0.29,1.84) ]},
	"pike": {"feel":"Strong vertical lift after cycling.", "hold":0.74, "reset":1.52, "loop":2, "path":[
		Vector2(0,0),Vector2(0.07,1.35),Vector2(0.12,1.62),Vector2(0.05,1.81),
		Vector2(-0.09,1.72) ]},
	"bison": {"feel":"Pump follow-ups climb left.", "hold":0.67, "reset":1.27, "loop":3, "path":[
		Vector2(0,0),Vector2(-0.43,1.08),Vector2(-0.88,1.52),Vector2(-0.69,1.85),
		Vector2(-0.41,2.03),Vector2(-0.64,1.96) ]},
	"sable": {"feel":"Second barrel kicks high right.", "hold":0.26, "reset":1.03, "loop":1, "path":[
		Vector2(0,0),Vector2(0.91,2.16) ]},
	"kestrel": {"feel":"Straight opening, short right hook.", "hold":0.129, "reset":0.43, "loop":6, "path":[
		Vector2(0,0),Vector2(0.01,0.22),Vector2(0.03,0.44),Vector2(0.03,0.66),
		Vector2(0.11,0.83),Vector2(0.24,1.01),Vector2(0.42,1.12),Vector2(0.55,1.17),
		Vector2(0.65,1.21),Vector2(0.5,1.29),Vector2(0.3,1.31),Vector2(0.17,1.27),
		Vector2(0.09,1.19),Vector2(0.26,1.14) ]},
	"lynx": {"feel":"Fast alternating side kicks.", "hold":0.118, "reset":0.34, "loop":5, "path":[
		Vector2(0,0),Vector2(0.17,0.18),Vector2(-0.11,0.39),Vector2(0.32,0.55),
		Vector2(-0.24,0.62),Vector2(0.42,0.71),Vector2(-0.36,0.78),Vector2(0.55,0.93),
		Vector2(-0.44,1.02),Vector2(0.39,1.07),Vector2(-0.29,1.13),Vector2(0.28,0.97),
		Vector2(-0.21,0.89) ]},
	"argus": {"feel":"Sharp upward steps to the right.", "hold":0.26, "reset":0.69, "loop":3, "path":[
		Vector2(0,0),Vector2(0.16,0.65),Vector2(0.29,1.08),Vector2(0.31,1.42),
		Vector2(0.49,1.59),Vector2(0.39,1.66),Vector2(0.2,1.49) ]},
	"regent": {"feel":"Huge upward kick.", "hold":0.31, "reset":0.91, "loop":4, "path":[
		Vector2(0,0),Vector2(-0.67,3.10),Vector2(-1.31,5.80),Vector2(-1.90,8.45),
		Vector2(-1.25,7.10),Vector2(-0.95,6.80),Vector2(-0.42,6.35),Vector2(-0.96,6.23) ]},
	"vector": {"feel":"Fast, flat opening, rightward arc.", "hold":0.105, "reset":0.37, "loop":7, "path":[
		Vector2(0,0),Vector2(0.11,0.06),Vector2(0.24,0.12),Vector2(0.43,0.19),
		Vector2(0.65,0.28),Vector2(0.83,0.41),Vector2(1.02,0.57),Vector2(1.14,0.76),
		Vector2(1.19,0.99),Vector2(1.12,1.16),Vector2(0.9,1.21),Vector2(0.64,1.08),
		Vector2(0.55,0.86),Vector2(0.67,0.74),Vector2(0.91,0.69) ]},
	"falcon": {"feel":"Short, precise diagonal rise.", "hold":0.24, "reset":0.57, "loop":4, "path":[
		Vector2(0,0),Vector2(-0.18,0.33),Vector2(-0.35,0.65),Vector2(-0.46,0.92),
		Vector2(-0.58,1.09),Vector2(-0.64,1.18),Vector2(-0.49,1.11),Vector2(-0.41,1.05) ]}
}

var weapon: Weapon
var profile: Dictionary
var base_recoil: float
var rest: Vector3
var ray_rest: Basis
var next_index := 0
var last_frame := -1
var last_flash := 0
var previous_owner := 0
var last_offset := Vector2.ZERO
const FAST_GAP := 0.40
var fast_shots := 0

func setup(w: Weapon, key: String, recoil: float) -> void:
	weapon = w
	profile = PATTERNS[key]
	base_recoil = recoil
	rest = w.original_shooter_rotation
	ray_rest = w.crosshair_raycast.basis
	w.bullets_left_changed.connect(_before_projectiles)
	# The native rig can re-pin the same hand within a tick. Check the
	# settled grip in update_aim, and detect owner changes at the trigger.

func reset() -> void:
	fast_shots = 0
	next_index = 0
	last_frame = -1
	last_offset = Vector2.ZERO
	weapon.original_shooter_rotation = rest
	weapon.crosshair_raycast.basis = ray_rest

func _age() -> float:
	return float(Engine.get_physics_frames() - last_frame) / Engine.physics_ticks_per_second

func _offset() -> Vector2:
	if last_frame < 0 or not is_instance_valid(weapon.anchor_master) or not weapon.anchor_master is Arm:
		return Vector2.ZERO
	var amount := 1.0 - smoothstep(profile.hold, profile.reset, _age())
	var h: Human = weapon.anchor_master.human
	if not is_instance_valid(h): return Vector2.ZERO
	var strength := weapon.recoil / base_recoil
	var stance := 1.0
	if h.input_movement_state == 2 and weapon.offhand_point_occupied: stance -= 0.2
	if h.input_is_crouching: stance -= 0.1
	return profile.path[next_index] * (amount * strength * stance)

func _tilt(offset: Vector2) -> Basis:
	# The muzzle faces local +Y with +Z up.
	return Basis(Vector3.FORWARD, deg_to_rad(offset.x)) * Basis(Vector3.RIGHT, deg_to_rad(offset.y))

func _before_projectiles() -> void:
	# Build 27664263 sets a fresh flash tween, then emits the ammo signal
	# immediately before writing one shot's pellet directions. A magazine
	# change, chamber cycle or dry trigger does not create a new tween.
	var flash := weapon.muzzle_light_tween
	if not is_instance_valid(flash) or flash.get_instance_id() == last_flash: return
	last_flash = flash.get_instance_id()
	if not Network.is_authority(weapon) or not weapon.anchor_master is Arm: return
	var owner_id := weapon.anchor_master.get_instance_id()
	if previous_owner != owner_id or (last_frame >= 0 and _age() >= profile.reset):
		reset()
	previous_owner = owner_id
	if weapon.id == "fk_regent":
		fast_shots = fast_shots + 1 if last_frame >= 0 and _age() < FAST_GAP else 1
		# Fire the fourth round before releasing the pin on its original hand.
		if fast_shots >= 4: _lose_grip.call_deferred(owner_id)
	last_offset = _offset()
	weapon.original_shooter_rotation = (_tilt(last_offset) * Basis.from_euler(rest)).get_euler()
	last_frame = Engine.get_physics_frames()
	next_index += 1
	if next_index >= profile.path.size(): next_index = profile.loop

func _lose_grip(owner_id: int) -> void:
	if not is_instance_valid(weapon) or not weapon.is_attached or not Network.is_authority(weapon):return
	if not weapon.anchor_master is Arm or weapon.anchor_master.get_instance_id() != owner_id:return
	var kick := (Vector3.UP * 0.85 - weapon.global_basis.y * 0.45).normalized()
	Network.send(0, weapon, "RPC_detach", [1.8, kick])
	reset()

func update_aim() -> void:
	if last_frame < 0: return
	if (_age() >= profile.reset or not weapon.anchor_master is Arm
			or weapon.anchor_master.get_instance_id() != previous_owner or not Network.is_authority(weapon)):
		reset()
		return
	# The native reticle, dot and prism all use this ray for the next round.
	weapon.crosshair_raycast.basis = _tilt(_offset()) * ray_rest
