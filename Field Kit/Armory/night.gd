extends Node
## Field Kit owns the shop and receipts. The server owns issue and toggle
## state. Only the wearer renders the intensified view.
const Goggles = preload("goggles.gd")
const MODES := ["AUTO","ON","OFF"]
var manager
var owners := {}
var models := {}
var active := false
var _mode: GamemodeManager
var _night := false
var _view: CanvasLayer
var _note: Label
var _notice: CanvasLayer
var _until := 0
var _camera: Camera3D
var _original: Environment
var _override: Environment
var _source: Environment
var _gain := false
var _suns := {}
var _last := {}
var aiming := {}
var _sent_aim := false
var _retry_frame := 0

func _ready() -> void:
	process_priority = 88
	_notice = CanvasLayer.new()
	_notice.layer = 6
	add_child(_notice)
	_note = Label.new()
	_note.name = "GearStatus"
	_notice.add_child(_note)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_note.offset_left = -165
	_note.offset_right = 165
	_note.offset_top = -100
	_note.offset_bottom = -69
	_note.add_theme_font_size_override("font_size",18)
	_note.add_theme_color_override("font_color",Color("f1f5d8"))
	_note.add_theme_constant_override("outline_size",4)
	_note.add_theme_color_override("font_outline_color",Color("121f27"))
	_note.hide()

func _message(text: String) -> void:
	_note.text = text
	_until = Time.get_ticks_msec() + 1850

func clear_round() -> void:
	owners.clear()
	aiming.clear()
	_sent_aim = false
	_retry_frame = 0
	_last.clear()
	for model in models.values():
		if is_instance_valid(model):
			model.hide()
			model.queue_free()
	models.clear()
	_until = 0
	_note.hide()
	_switch_view(false)
	_release_camera()

func clear_match() -> void:
	clear_round()
	for light in _suns:
		if is_instance_valid(light):
			light.light_energy = _suns[light]
	_suns.clear()
	_night = false
	_mode = null

func _in_play() -> bool:
	var m = manager.mode
	return is_instance_valid(m) and m == Globals.gamemode and m.current_phase in [m.PHASE.SETUP,m.PHASE.INGAME]

func _body(uid: int) -> Human:
	var h = Globals.get_human_by_id(uid)
	if not is_instance_valid(h) or not h.alive or h.is_arrested: return null
	return h

func _wearer() -> Human:
	if not _in_play():return null
	var h := _body(Network.steam_id)
	var p = Globals.get_player_by_id(Network.steam_id)
	if not is_instance_valid(h) or not is_instance_valid(p) or p.avatar != h: return null
	if get_viewport().get_camera_3d() != p.camera: return null
	return h

func _held(h: Human) -> Array:
	var lamps := []
	for arm in [h.armR_manager,h.armL_manager]:
		var gun = arm.attached_item
		if gun is Weapon and gun.is_attached and gun.anchor_master == arm:
			var fitting = gun.get_node_or_null("Fittings")
			if fitting and is_instance_valid(fitting.lamp):
				lamps.append(fitting)
	return lamps

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed or event.shift_pressed: return
	var key: int = event.keycode
	if key not in [KEY_N, KEY_L] or not _in_play() or Network.paused: return
	var h := _wearer()
	if not h or h.free_mouse_override or h.consciousness < 0.33: return
	var p = Globals.get_player_by_id(Network.steam_id)
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit or p.is_typing or p.comms_center.is_typing: return
	if p.pause_menu.visible or p.buy_menu_active or manager.mode.buy_menu_active or p.admin_menu_active or p.input_holding_show_inventory: return
	if key==KEY_N and not owners.has(Network.steam_id):return
	if key==KEY_L and _held(h).is_empty():return
	Network.send(1,self,"RPC_request_switch",[manager.mode.current_round, key==KEY_N])
	get_viewport().set_input_as_handled()

func issue(uid: int) -> void:
	if Network.is_host:
		Network.send(0,self,"RPC_goggles",[manager.mode.current_round,uid,false])

# Aim input belongs to the player controlling the avatar. Replicate only
# changes that affect Auto lamps. If equip reached the host later, retry.
func _aims_with_light(h: Human) -> bool:
	if not is_instance_valid(h):return false
	for fit in _held(h):
		if fit.light_mode==0:return true
	return false

func _send_aim() -> void:
	if Network.paused or not _in_play():return
	var h := _body(Network.steam_id)
	var raised := is_instance_valid(h) and h.input_movement_state == 2 and _aims_with_light(h)
	var frame := Engine.get_physics_frames()
	if raised == _sent_aim and (raised == aiming.has(Network.steam_id) or frame < _retry_frame):return
	_sent_aim = raised
	_retry_frame = frame + 45
	Network.send(1,self,"RPC_request_aim",[manager.mode.current_round,raised])

func RPC_request_aim(sender: int, round_no: int, raised: bool) -> void:
	if not Network.is_host or not _in_play() or round_no!=manager.mode.current_round:return
	if not Network.lobby_members.has(sender) or raised == aiming.has(sender):return
	if raised and not _aims_with_light(_body(sender)):return
	Network.send(0,self,"RPC_auto_aim",[round_no,sender,raised])

func RPC_auto_aim(sender: int, round_no: int, uid: int, raised: bool) -> void:
	if sender != Network.get_host_member_id() or not is_instance_valid(manager.mode) or manager.mode.current_round != round_no:return
	if raised:
		if Network.lobby_members.has(uid):aiming[uid]=true
	else:
		aiming.erase(uid)

func RPC_request_switch(sender: int, round_no: int, vision: bool) -> void:
	if not Network.is_host or not _in_play() or round_no != manager.mode.current_round: return
	if not Network.lobby_members.has(sender): return
	var h := _body(sender)
	var p = Globals.get_player_by_id(sender)
	if not h or not is_instance_valid(p) or p.avatar!=h or h.consciousness<0.33:return
	var stamp := Engine.get_physics_frames()
	var key := str(sender) + ("n" if vision else "l")
	if stamp - int(_last.get(key,-99)) < 3: return
	_last[key] = stamp
	if vision:
		if owners.has(sender):
			Network.send(0,self,"RPC_goggles",[round_no,sender,not owners[sender]])
		return
	var lights := _held(h)
	if lights.is_empty():return
	# If two fitted weapons are held, set both to the same mode.
	var next := (int(lights[0].light_mode)+1)%3
	for fit in lights:
		Network.send(0,self,"RPC_lamp",[round_no,str(fit.gun.name),next,sender])

func RPC_lamp(sender: int, round_no: int, key: String, setting: int, user: int) -> void:
	if sender != Network.get_host_member_id() or not is_instance_valid(manager.mode) or manager.mode.current_round != round_no:return
	if setting<0 or setting>=MODES.size():return
	var gun=manager._spawned(key)
	if not gun is Weapon:return
	var fit=gun.get_node_or_null("Fittings")
	if fit and is_instance_valid(fit.lamp):
		fit.light_mode=setting
		if user == Network.steam_id and user != -1:
			_message("L   /   WEAPON LIGHT    "+MODES[setting])

func RPC_goggles(sender: int, round_no: int, uid: int, on: bool) -> void:
	if sender != Network.get_host_member_id() or not is_instance_valid(manager.mode) or manager.mode.current_round != round_no:return
	if not Network.lobby_members.has(uid):return
	if owners.has(uid) and uid==Network.steam_id and owners[uid]!=on:
		_message("N   /   NIGHT VISION    " + ("ON" if on else "OFF"))
	owners[uid]=on

func sync(uid: int) -> void:
	if not Network.is_host or not is_instance_valid(manager.mode):return
	var round_no: int = manager.mode.current_round
	for id in aiming:
		Network.send(uid,self,"RPC_auto_aim",[round_no,id,true])
	for id in owners:
		Network.send(uid,self,"RPC_goggles",[round_no,id,owners[id]])
	for w in Globals.main.world.object_spawner.get_children():
		if not w is Weapon or not w.has_meta("fk_slots"):continue
		var fit = w.get_node_or_null("Fittings")
		if fit and is_instance_valid(fit.lamp) and fit.light_mode!=0:
			Network.send(uid,self,"RPC_lamp",[round_no,str(w.name),fit.light_mode,-1])

func _update_models() -> void:
	for uid in owners:
		var h := _body(uid)
		var model = models.get(uid)
		if not is_instance_valid(h) or not is_instance_valid(h.head):
			if is_instance_valid(model):
				model.hide()
				model.queue_free()
			models.erase(uid)
			continue
		if not is_instance_valid(model) or model.get_parent()!=h.head:
			if is_instance_valid(model):model.queue_free()
			model = Goggles.attach(h)
			models[uid]=model
		if not model.has_meta("fk_down") or model.get_meta("fk_down")!=owners[uid]:
			Goggles.deploy(model,owners[uid])
			model.set_meta("fk_down",owners[uid])

# Draw under the game's UI and flash overlays. The second copy ensures any
# later screen-reading effects (including concussion) sample the lit view.
func _make_view() -> void:
	_view = CanvasLayer.new()
	_view.name = "ImageIntensifier"
	_view.layer = -32
	add_child(_view)
	var display := ColorRect.new()
	_view.add_child(display)
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D scene : hint_screen_texture, filter_nearest, repeat_disable;
void fragment() {
	vec3 src = textureLod(scene, SCREEN_UV, 0.0).rgb;
	float lum = dot(src,vec3(0.2126,0.7152,0.0722));
	float root = sqrt(max(lum,0.0));
	float value = 1.87 * root / (0.84 + root);
	vec2 p = (SCREEN_UV - 0.5) * 2.0;
	float r = dot(p,p);
	float aperture = 1.0 - 0.48*smoothstep(0.48,1.95,r);
	float grain = fract(52.982 * fract(dot(FRAGCOORD.xy,vec2(0.06711,0.00584)) + floor(TIME*23.0)*0.027));
	float signal = clamp(0.018 + value + (grain-0.5)*0.034,0.0,1.0);
	vec3 phosphor = mix(vec3(0.22,1.0,0.51),vec3(0.87,1.0,0.85),smoothstep(0.62,1.0,signal));
	COLOR = vec4(phosphor * signal * aperture,1.0);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	display.material = mat
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_view.add_child(copy)

func _switch_view(enabled: bool) -> void:
	if active == enabled:return
	active = enabled
	if active and not is_instance_valid(_view):_make_view()
	if is_instance_valid(_view):_view.visible = active

func _release_camera() -> void:
	if is_instance_valid(_camera) and _camera.environment == _override:
		_camera.environment = _original
	_camera = null
	_original = null
	_override = null
	_source = null

func _light_camera(cam: Camera3D) -> void:
	if not is_instance_valid(cam) or (not _night and not active):
		_release_camera()
		return
	if cam!=_camera or cam.environment!=_override:
		_release_camera()
		_camera=cam
		_original=cam.environment
	var env:=_original if _original else cam.get_world_3d().environment
	if _override and env==_source and active==_gain:return
	_gain=active
	_source=env
	_override=env.duplicate() if env else Environment.new()
	if _night:
		_override.background_mode=Environment.BG_COLOR
		_override.background_color=Color("1d2c47")
		_override.background_energy_multiplier=1.0
		_override.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
		_override.fog_light_color=Color("152139")
		_override.volumetric_fog_albedo=Color("11172a")
		_override.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		_override.ambient_light_sky_contribution=0.0
		_override.ambient_light_color=Color("7697c2")
		_override.ambient_light_energy=0.15
	if active:
		# Give dark surfaces some diffuse illumination before intensifying
		# luminance. No change to the map resource or anyone else's camera.
		_override.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		_override.ambient_light_sky_contribution=0.0
		_override.ambient_light_color=Color("dae0de")
		_override.ambient_light_energy=0.155
	cam.environment=_override

func _process(_dt: float) -> void:
	if not is_instance_valid(manager.mode):return
	if _mode!=manager.mode:
		_mode=manager.mode
		_night=get_node("/root/GameModes").match_rules(_mode).get("night",false)
		if _night:
			for sun in _mode.level.find_children("*","DirectionalLight3D",true,false):
				# Keep isolated shop previews lit in night matches.
				if sun.get_viewport()!=_mode.level.get_viewport():continue
				_suns[sun]=sun.light_energy
				sun.light_energy *= 0.05
	_send_aim()
	if not owners.is_empty():_update_models()
	var down: bool = owners.get(Network.steam_id,false)
	_switch_view(down and is_instance_valid(_wearer()))
	_light_camera(get_viewport().get_camera_3d())
	_note.visible = _until>Time.get_ticks_msec() and not Globals.hud_hidden and _in_play() and not manager.mode.buy_menu_active
