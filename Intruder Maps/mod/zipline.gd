extends Node3D
## Downhill run and powered return for Standard Procedures 1.0.7. Add to the live map, then
## call setup() with the world-space floor centers of two unobstructed pads.
## The map provides the floors. Leave 3.8 m of headroom, at most 3 m of deck
## ahead at launch, and at least 4 m of runout for the rough landing.
##
## Only the player's own simulation drives their body. The regular Human
## networker replicates it. No new network commands or remote body writes.

signal boarded(human: Human)
signal released(human: Human, landed: bool)

const CABLE_HEIGHT := 3.0
const HIP_HEIGHT := 1.57
const BOARD_RADIUS := 1.06
const BOARD_KEY := KEY_J
const WINCH_KEY := KEY_K
const STEEL := Color("28363f")
const PAINT := Color("ed732f")
const REFLECTOR := Color("f8e4a1")

var rough_landing := true
var cruise_speed := 10.5
var extra_clearance := 0.0
var existing_mounts := PackedVector3Array()
var rider: Human
var powered_return := false
var launch: Vector3
var landing: Vector3
var _heading: Vector3
var _span: float
var _lead: float
var _duration: float
var _elapsed := 0.0
var _pickup: Vector3
var _progress := 0.0
var _line_name: String
var _prompt: Label
var _cart: Node3D
var _palette := {}

func setup(start: Vector3, finish: Vector3, line_name: String, tumble := true) -> bool:
    if not is_inside_tree() or _cart != null or not start.is_finite() or not finish.is_finite():
        return false
    var flat := (finish - start) * Vector3(1, 0, 1)
    if flat.length() < 8.0 or start.y <= finish.y or start.y - finish.y > flat.length():
        return false
    launch = start
    landing = finish
    _heading = flat.normalized()
    _span = flat.length()
    _lead = minf(3.4, _span * 0.30)
    _duration = maxf(2.0, start.distance_to(finish) / clampf(cruise_speed, 5.0, 12.0) + 0.4)
    _line_name = line_name.to_upper()
    rough_landing = tumble
    add_to_group("BankRaidZipline")
    process_physics_priority = 90 # Update after Human's own motor impulses.
    global_transform = Transform3D(Basis.looking_at(_heading, Vector3.UP), launch)
    _build_stations()
    return true

func _local_human() -> Human:
    var p := Globals.get_player_by_id(Network.steam_id)
    if not is_instance_valid(p) or not (p.avatar is Human):
        return null
    var h := p.avatar as Human
    if h.authority and h.player == p and h.alive and not h.is_queued_for_deletion():
        return h
    return null

func _can_use(h: Human) -> bool:
    var p := h.player
    return not (p.is_typing or p.pause_menu.visible or p.buy_menu_active or p.admin_menu_active
        or p.input_holding_show_inventory or h.free_mouse_override or h.frozen or h.is_stunned
        or h.is_bound or h.is_restrained or h.is_arrested or h.forced_ragdoll or h.is_ragdoll)

func _at_pad(h: Human, pad: Vector3) -> bool:
    var offset := h.hips.global_position - pad
    return offset.y >= 0.52 and offset.y <= 1.25 and Vector2(offset.x, offset.z).length() <= BOARD_RADIUS

func _unhandled_key_input(event: InputEvent) -> void:
    if not (event is InputEventKey) or not event.pressed or event.echo or _cart == null:
        return
    var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
    if key != BOARD_KEY and key != WINCH_KEY:
        return
    var h := _local_human()
    if h == null or not _can_use(h):
        return
    if rider == h:
        _release(false)
    elif rider == null and _at_pad(h, landing if key == WINCH_KEY else launch) and h.is_grounded and h.is_standing:
        for other in get_tree().get_nodes_in_group("BankRaidZipline"):
            if is_instance_valid(other.rider):
                return
        var ladders := get_parent().get_node_or_null("Ladders")
        if ladders and is_instance_valid(ladders.get("climber")):
            return
        powered_return = key == WINCH_KEY
        rider = h
        _pickup = h.hips.global_position
        _elapsed = 0.0
        _progress = 1.0 if powered_return else 0.0
        boarded.emit(h)
    else:
        return
    get_viewport().set_input_as_handled()

func _physics_process(delta: float) -> void:
    if _cart == null:
        return
    var h := _local_human()
    if not is_instance_valid(rider):
        rider = null
    elif h != rider or h.is_ragdoll or h.forced_ragdoll or h.is_stunned or h.frozen or h.is_restrained:
        _release(false)
    else:
        _drive(delta)

    _cart.global_position = _path(_progress if rider else 0.0) + Vector3.UP * CABLE_HEIGHT
    var low := h != null and _at_pad(h, landing)
    _prompt.visible = h != null and _can_use(h) and (rider != null or ((low or _at_pad(h, launch)) and h.is_grounded and h.is_standing))
    if _prompt.visible:
        _prompt.offset_top = 115 if low and not rider else 84
        _prompt.offset_bottom = _prompt.offset_top + 34
        if rider:
            _prompt.text = "%s    %d m     [J]  LET GO" % [_line_name, ceili((_progress if powered_return else 1.0 - _progress) * _span)]
        elif low:
            _prompt.text = "[K]  WINCH UP    /    %s" % _line_name
        else:
            _prompt.text = "[J]  RIDE ZIPLINE    /    %s" % _line_name

# A short level lead-out keeps boots clear of the deck before the descent.
# Ease the slope at each roller so the rider sees no sudden vertical jolt.
func _path(t: float) -> Vector3:
    var distance := _span * t
    var u := clampf((distance - _lead) / (_span - _lead), 0.0, 1.0)
    var ease := 0.12
    var slope := u - 0.5 * ease
    if u < ease:
        slope = 0.5 * u * u / ease
    elif u > 1.0 - ease:
        slope = 1.0 - ease - 0.5 * (1.0 - u) * (1.0 - u) / ease
    return launch + _heading * distance + Vector3.UP * (extra_clearance + (landing.y - launch.y) * slope / (1.0 - ease))

func _drive(delta: float) -> void:
    _elapsed += delta
    var t := clampf((_elapsed - 0.26) / (_duration * (1.25 if powered_return else 1.0)), 0.0, 1.0)
    _progress = smoothstep(0.0, 1.0, t)
    if powered_return:
        _progress = 1.0 - _progress
    var hook := smoothstep(0.0, 0.33, _elapsed)
    var height := HIP_HEIGHT
    if not rough_landing:
        height = lerpf(HIP_HEIGHT, 0.98, smoothstep(0.84, 1.0, t))
    var target := _pickup.lerp(_path(_progress) + Vector3.UP * height, hook)
    var error := target - rider.hips.global_position
    if error.length_squared() > 1.6 * 1.6:
        # The rider met an obstruction or was moved by the game. Never drag
        # a trapped body through a wall or across the map after a respawn.
        _release(false)
        return
    # Keep the game's unsupported-fall timer from tripping while harnessed.
    # Nothing is frozen or made invulnerable. Damage and grabbing stay live.
    rider.get_node("falling_ragdoll_timer").stop()
    var velocity := (error / delta).limit_length(19.0)
    var upright := Vector3.UP
    var right := rider.pivot.global_basis.x
    for bone: HumanBone in rider.bones.get_children():
        if bone.severed or bone.disabled:
            continue
        var correction := Vector3.ZERO
        if bone == rider.shoulders:
            correction = upright * 0.45
        elif bone == rider.head:
            correction = upright * 0.71
        elif bone == rider.foot_L:
            correction = -upright * 0.91 + right * 0.12
        elif bone == rider.foot_R:
            correction = -upright * 0.91 - right * 0.12
        if correction != Vector3.ZERO:
            correction = (rider.hips.global_position + correction - bone.global_position) * 10.0
        bone.linear_velocity = velocity + correction.limit_length(3.0)
    if (rough_landing and t >= 0.93 and (1.0 - _progress) * _span < 0.62) or (not rough_landing and t >= 1.0):
        _release(true)

func _release(landed: bool) -> void:
    var h := rider
    rider = null
    if landed and rough_landing:
        # Hand back to the native fall controller at a bounded speed. Give the
        # chest a little more momentum so the feet catch and the rider tumbles.
        h.is_falling_ragdoll = true
        for bone: HumanBone in h.bones.get_children():
            if not bone.severed and not bone.disabled:
                var upper := clampf(bone.global_position.y - h.hips.global_position.y, -0.9, 0.7)
                bone.linear_velocity = _heading * (3.1 + 1.5 * upper) + Vector3.DOWN * 0.9
    released.emit(h, landed)

func _part(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
    var m := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = size
    m.mesh = box
    if not _palette.has(color):
        var mat := StandardMaterial3D.new()
        mat.albedo_color = color
        mat.roughness = 0.7
        _palette[color] = mat
    m.material_override = _palette[color]
    m.position = at
    parent.add_child(m)
    return m

func _build_stations() -> void:
    for pad in [launch, landing]:
        var base := to_local(pad)
        if existing_mounts.size() == 2:
            var pin := to_local(existing_mounts[0 if pad == launch else 1])
            var rail := base + Vector3.UP * (CABLE_HEIGHT + extra_clearance)
            var bracket := _part(self, (pin + rail) * 0.5, Vector3(0.064, 0.064, pin.distance_to(rail)), STEEL)
            bracket.basis = Basis.looking_at(rail - pin, Vector3.UP)
            _part(self, rail, Vector3(0.12,0.16,0.22), PAINT)
            continue
        for side in [-1.4, 1.4]:
            var foot := base + Vector3(side, 0, 0)
            _part(self, foot + Vector3.UP * 1.63, Vector3(0.15, 3.26, 0.19), STEEL)
            _part(self, foot + Vector3.UP * 0.35, Vector3(0.23, 0.70, 0.26), PAINT)
            _part(self, foot + Vector3.UP * 0.57, Vector3(0.24, 0.09, 0.27), REFLECTOR)
        _part(self, base + Vector3.UP * 3.2, Vector3(3.1, 0.19, 0.24), PAINT)
    var sign := Label3D.new()
    sign.text = "ZIP   /   " + _line_name
    sign.font_size = 68
    sign.pixel_size = 0.0035
    sign.modulate = REFLECTOR
    sign.outline_size = 4
    sign.position = Vector3(0, 3.47 + extra_clearance, 0.095)
    _part(self, Vector3(0,3.47 + extra_clearance,0), Vector3(2.75,0.38,0.17), STEEL)
    if existing_mounts.size() == 2:
        _part(self, Vector3(0,3.18 + extra_clearance,0), Vector3(0.09,0.33,0.09), STEEL)
    add_child(sign)
    var low_sign := Label3D.new()
    low_sign.text = "WINCH  /  " + _line_name
    low_sign.font_size = 54
    low_sign.pixel_size = 0.0038
    low_sign.modulate = REFLECTOR
    low_sign.outline_size = 5
    low_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    low_sign.position = to_local(landing) + Vector3.UP * (2.53 + extra_clearance)
    add_child(low_sign)
    _part(self, to_local(landing) + Vector3.UP * (2.83 + extra_clearance), Vector3(0.33,0.25,0.30), PAINT)
    var previous := Vector3.UP * (CABLE_HEIGHT + extra_clearance)
    for i in range(1, 33):
        var next := to_local(_path(i / 32.0)) + Vector3.UP * CABLE_HEIGHT
        var wire := _part(self, (previous + next) * 0.5, Vector3(0.045,0.045,previous.distance_to(next)+0.01), STEEL)
        wire.basis = Basis.looking_at(next - previous, Vector3.UP)
        previous = next
    _cart = Node3D.new()
    add_child(_cart)
    _cart.position = Vector3.UP * CABLE_HEIGHT
    _part(_cart, Vector3.ZERO, Vector3(0.16,0.18,0.36), PAINT)
    _part(_cart, Vector3.DOWN * 0.29, Vector3(0.05,0.5,0.06), STEEL)
    _part(_cart, Vector3.DOWN * 0.54, Vector3(0.61,0.06,0.065), REFLECTOR)
    var layer := CanvasLayer.new()
    layer.layer = 5
    add_child(layer)
    _prompt = Label.new()
    _prompt.visible = false
    _prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _prompt.add_theme_font_size_override("font_size", 20)
    _prompt.add_theme_color_override("font_color", REFLECTOR)
    _prompt.add_theme_constant_override("outline_size", 7)
    _prompt.add_theme_color_override("font_outline_color", Color("10171b"))
    layer.add_child(_prompt)
    _prompt.set_anchors_preset(Control.PRESET_CENTER)
    _prompt.offset_left = -300
    _prompt.offset_right = 300
    _prompt.offset_top = 84
    _prompt.offset_bottom = 118
