extends "pickups_decoy.gd"
## The host detects crossings. Every peer projects the visible beam locally
## against solid surfaces so doors can open and close across it.

const RANGE := 10.0
const SOURCE := Vector3(0, 0.32, 0.082)

var _beam: MeshInstance3D
var _lens: MeshInstance3D
var _sound: AudioStreamPlayer3D
var _blocked := false
var _cooldown := 0.0
var _flashes := 0
var _pulse := 0.0


func _make_device() -> MeshInstance3D:
	var pack := _part(Vector3.ZERO, Vector3(0.077, 0.145, 0.109), "273338")
	_part(Vector3(0, 0.065, 0), Vector3(0.081, 0.02, 0.114), "ef6f37")
	_part(Vector3(0, -0.071, 0), Vector3(0.053, 0.016, 0.054), "e52439")
	return pack


func _dimensions() -> Vector3:
	return Vector3(0.21, 0.39, 0.21)


func _build() -> void:
	_panel(Vector3(0, 0.024, 0), Vector3(0.2, 0.048, 0.19), "24252e")
	_panel(Vector3(0, 0.145, 0), Vector3(0.07, 0.22, 0.07), "505b59")
	_panel(Vector3(0, 0.317, 0), Vector3(0.144, 0.122, 0.14), "273338")
	_part(Vector3(0, 0.29, 0), Vector3(0.148, 0.024, 0.143), "ef6f37")
	_lens = _part(SOURCE, Vector3(0.055, 0.055, 0.02), "ff1e27")
	_beam = _part(SOURCE, Vector3.ONE, "ff1534")
	for piece in [_lens, _beam]:
		piece.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.hide()
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = load("res://assets/audio/item/beep.ogg")
	_sound.max_distance = 33
	_sound.unit_size = 8
	add_child(_sound)


func _physics_process(delta: float) -> void:
	super(delta)
	if not _used or is_destroyed:
		return
	_cooldown = maxf(0, _cooldown - delta)
	_pulse = maxf(0, _pulse - delta)
	if _pulse <= 0.0 and _flashes > 0:
		_flashes -= 1
		_pulse = 0.28
		_sound.pitch_scale = 1.02 if _flashes % 2 else 1.25
		_sound.play()
	var pulse := _pulse > 0.11
	_lens.material_override.albedo_color = Color("fff3aa") if pulse else Color("ff1e27")
	_beam.material_override.albedo_color = Color("ffb02e") if pulse else Color("ff1534")
	var start := to_global(SOURCE)
	var ray := PhysicsRayQueryParameters3D.create(start, start + global_basis.z * RANGE, 727, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var length := RANGE if hit.is_empty() else start.distance_to(hit.position)
	_beam.scale = Vector3(0.009, 0.009, maxf(0.001, length))
	_beam.position = SOURCE + Vector3.BACK * length / 2
	_beam.show()
	if not Network.is_host:
		return
	var crossing: bool = not hit.is_empty() and hit.collider is HumanBone and is_instance_valid(hit.collider.human) and hit.collider.human.alive
	if crossing and not _blocked and _cooldown <= 0.0:
		Network.send(0, self, "RPC_ring")
	_blocked = crossing


func RPC_ring(sender: int) -> void:
	if Network.is_member_host(sender) and _used:
		_flashes = 4
		_cooldown = 1.25
