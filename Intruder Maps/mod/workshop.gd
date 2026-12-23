extends Node3D
## The level owns its interaction state. Only the host chooses actions and all
## peers animate the same source mesh and collision under the same pivot.
const INTERACT := preload("res://objects/interaction_point.tscn")
const OPEN := preload("res://assets/audio/misc/door_open.ogg")
const CLOSE := preload("res://assets/audio/misc/door_closed.ogg")
const BREACH := preload("res://assets/audio/misc/door_break.ogg")
const CLICK := preload("res://assets/audio/interface/button_click_in.ogg")


# Native bullet impacts, explosions and World.RPC_batch_reset_objects all
# address DestructableProp nodes. Use stable names so peer paths match.
class Part extends DestructableProp:
	signal restored

	func RPC_reset(remote_id: int) -> void:
		super(remote_id)
		visible = true
		for child in get_children():
			if child is CollisionShape3D:
				child.set_deferred("disabled", false)
		restored.emit()

	func break_apart() -> void:
		visible = false
		for child in get_children():
			if child is CollisionShape3D:
				child.set_deferred("disabled", true)



var world
var slug: String
var bodies := {}
var origins := {}
var descriptors: Dictionary
var actions: Array
var tracks: Dictionary
var handles := {}
var targets := {}
var tweens := {}
var clips := {}
var decisions := {}
var _clock := 0.0
var _sync := 0.0
var _rail: Array
var train_stopped := false
var _car_horn := false
var _label := Label.new()
var _code_id := -1
var _digits := ""
var _until := 0.0
var _reset_id := -1

func _v(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])

func _interaction(parent: Node3D, at: Vector3, title: String, handler: Callable) -> InteractionPoint:
	var point := INTERACT.instantiate() as InteractionPoint
	point.name = "Handle_%02d" % parent.get_child_count()
	point.title = title
	point.interact_range = 2.35
	point.position = parent.to_local(at)
	# Use a small outline around the handle. Drawing the whole source mesh
	# would put the labels off-screen when standing close to the door.
	var marker := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.14, 0.14, 0.14)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box.get_mesh_arrays())
	marker.mesh = mesh
	marker.visible = false
	point.add_child(marker)
	point.display_mesh = marker
	point.get_node("CollisionShape3D").shape = SphereShape3D.new()
	point.get_node("CollisionShape3D").shape.radius = 0.27
	point.interacted_with.connect(handler)
	parent.add_child(point)
	return point


func _play(clip: AudioStream, at: Vector3) -> void:
	if not clip: return
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = clip
	speaker.position = at
	speaker.max_distance = 22.0
	speaker.unit_size = 2.0
	speaker.finished.connect(speaker.queue_free)
	add_child(speaker)
	speaker.play()



func setup() -> void:
	world = get_parent()
	slug = world.map_id
	var path: String = world.content
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path.path_join("actions.json")))
	descriptors = JSON.parse_string(FileAccess.get_file_as_string(path.path_join("interactive.json")))
	actions = config.controls
	tracks = config.tracks
	_rail = config.rail
	var f := FileAccess.open(path.path_join("interactive.bin"),FileAccess.READ)
	for key in descriptors:
		var d: Dictionary = descriptors[key]
		var id := int(key)
		var body := Part.new()
		body.name = "Motion_%d" % id
		body.position = _v(d.p)
		body.can_destroy = d.kind in ["glass","shutter"]
		body.base_health = clampf(float(d.get("hp",55)),5,120)
		body.health = body.base_health
		Network.set_authority(body,1)
		add_child(body)
		if d.kind == "glass" and not world.moving.has(id): body.can_destroy = false
		if d.kind == "glass": body.add_to_group("workshop_window")
		var node: Node3D = world.moving.get(id)
		var faces := PackedVector3Array()
		if int(d.count) > 0:
			f.seek(int(d.offset))
			faces = f.get_buffer(int(d.count)*36).to_vector3_array()
		elif d.kind == "glass" and node:
			for surface: MeshInstance3D in node.get_children():
				faces.append_array(surface.mesh.get_faces())
		if node: node.reparent(body,true)
		if not faces.is_empty():
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(faces)
			var hit := CollisionShape3D.new()
			hit.name = "Hit"
			hit.position = -body.position
			hit.shape = shape
			body.add_child(hit)
		bodies[id] = body
		if body.can_destroy:
			body.destroyed.connect(_break.bind(id))
		if _reset_id == -1:
			_reset_id = id
			body.restored.connect(_reset_all)
	for id in bodies:
		var parent := int(descriptors[str(id)].get("parent",0))
		if parent and descriptors[str(id)].kind!="roof_gate": bodies[id].reparent(bodies[parent],true)
		origins[id] = bodies[id].transform
		targets[id] = 0.0
	for c in config.cameras:
		world.get_parent()._camera(c.name,_v(c.at),_v(c.target))
	if not config.cameras.is_empty():
		var monitor = load(get_script().resource_path.get_base_dir().path_join("monitor.gd")).new()
		monitor.name = "OfficeMonitor"
		add_child(monitor)
		monitor.setup(config.cameras)
	for i in actions.size():
		var a: Dictionary = actions[i]
		var parent: Node3D = bodies.get(int(a.get("on",0)),self)
		var normal := _v(a.get("normal",[0,0,0]))
		var at := _v(a.at)
		handles[i] = []
		for p in ([at] if normal.is_zero_approx() else [at+normal,at-normal]):
			var point := _interaction(parent,p,a.title,_use.bind(i))
			point.duration = float(a.get("hold",0.0))
			handles[i].append(point)
		if a.has("note"):
			var note := _interaction(self,_v(a.note)+Vector3.UP*.10,"ACCESS NOTE",_read.bind(i))
			note.description = a.title
			note.update()
		if a.get("sound","") and not clips.has(a.sound):
			var file := path.path_join(str(a.sound)+".wav")
			if FileAccess.file_exists(file):
				clips[a.sound] = AudioStreamWAV.load_from_file(file)
	var layer := CanvasLayer.new()
	layer.layer = 24
	add_child(layer)
	layer.add_child(_label)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size",22)
	_label.add_theme_constant_override("outline_size",6)
	_label.visible = false
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SaveSystem.keybinds_updated.connect(_refresh)
	_reset_all()
	set_physics_process(slug in ["saloon","trainheist"])
	if not Network.is_host: Network.send(1,self,"RPC_query")

func _break(id: int) -> void:
	var body: Part = bodies[id]
	body.break_apart()
	var d: Dictionary = descriptors[str(id)]
	_play(BREACH,_v(d.p))
	_refresh()

func _reset_all() -> void:
	for tween in tweens.values():
		if tween and tween.is_valid(): tween.kill()
	tweens.clear()
	decisions.clear()
	_clock = 0
	train_stopped = false
	_car_horn = false
	_sync = 0
	_code_id = -1
	_label.visible = false
	for id in bodies:
		bodies[id].transform = origins[id]
		targets[id] = 0.0
	_refresh.call_deferred()

func lid_open(id: int) -> bool:
	return targets.get(id,0) > 0.0 and not _busy(id)

func _busy(id: int) -> bool:
	return tweens.has(id) and tweens[id].is_valid() and tweens[id].is_running()

func _refresh() -> void:
	var key := SaveSystem.get_keybind_name(SaveSystem.keybind_grab)
	for i in handles:
		var a: Dictionary = actions[i]
		var id := int(a.get("on",0))
		var damaged: bool = id > 0 and bodies[id].is_destroyed
		var text := "Use"
		if a.has("note"): text = "Enter code"
		elif a.get("role","") in ["bypass","hack"]: text = "Hold to override"
		elif a.has("on"): text = "Close" if targets[id] else ("Hold to unlock" if a.get("hold") else "Open")
		elif a.get("hold"): text = "Hold to use"
		for p in handles[i]:
			p.enabled = not damaged
			p.description = "[%s] %s" % [key,text]
			p.update()

func _message(text: String,seconds: float=2.5) -> void:
	_label.visible = true
	_label.text = text
	_until = seconds

func _code(i: int) -> String:
	return str(1000+abs((str(world.get_parent().name)+str(i)).hash())%9000)

func _read(h: Human,_alt: bool,i: int) -> void:
	if h and h.authority:
		_message(actions[i].title+"   /   "+_code(i),4.0)

func _use(h: Human,alt: bool,i: int) -> void:
	if not h or not h.authority: return
	var a: Dictionary = actions[i]
	if a.has("note"):
		_digits = ""
		_code_id = i
		_message(a.title+"   [ _ _ _ _ ]    Esc",12)
		return
	var error := _denial(h,a)
	if not error.is_empty():
		_message(error)
		return
	Network.send(1,self,"RPC_use",[i,alt,""])

func _input(event: InputEvent) -> void:
	if _code_id < 0 or not event is InputEventKey or not event.pressed or event.echo: return
	var k: int = event.keycode
	if k == KEY_ESCAPE:
		_code_id = -1
		_label.visible = false
	elif k == KEY_BACKSPACE:
		_digits = _digits.left(maxi(0,_digits.length()-1))
	elif (k>=KEY_0 and k<=KEY_9) or (k>=KEY_KP_0 and k<=KEY_KP_9):
		_digits += str(k-(KEY_KP_0 if k>=KEY_KP_0 else KEY_0))
	else: return
	get_viewport().set_input_as_handled()
	if _code_id < 0: return
	_message(actions[_code_id].title+"   [ "+_digits.rpad(4,"_")+" ]",10)
	if _digits.length()==4:
		if _code(_code_id)==_digits:
			Network.send(1,self,"RPC_use",[_code_id,false,_digits])
			_label.visible = false
		else: _message("Incorrect code")
		_code_id = -1

func _process(delta: float) -> void:
	if not _label.visible: return
	_until -= delta
	if _code_id >= 0:
		var h: Human = Globals.get_human_by_id(Network.steam_id)
		if not h or not h.alive or h.head.global_position.distance_to(_v(actions[_code_id].at))>2.8:
			_until = 0
	if _until<=0:
		_code_id = -1
		_label.visible = false
func _denial(h: Human,a: Dictionary) -> String:
	var role: String = a.get("role","")
	var m = Globals.gamemode
	if role.is_empty() or not is_instance_valid(m): return ""
	var teams: bool = m.gamemode_reference.name not in ["GUN GAME","ARENA","FREEPLAY"]
	if role in ["shaft","upper","terminal"] and targets[int(a.items[0])]:
		return "Shaft already unlocked"
	if teams:
		if role in ["upper","shaft"] and h.hips.global_position.x>-12.4:
			return "Access from inside shaft"
		if role=="upper" and h.team != m.TEAM.POLICE: return "SMOG keypad"
		if role in ["hack","access","bypass"] and h.team != m.TEAM.BANDIT:
			return "Attacker access only"
		if role in ["secure","defense"] and h.team != m.TEAM.POLICE:
			return "Defender access only"
	var k := int(a.items[0])
	if role=="hack" and decisions.has("hack"): return "Override already used"
	if role=="defense" and decisions.get("hack",0)==k: return "Panel overridden"
	if role=="secure" and decisions.has("secure"): return "Entrance already selected"
	if role=="bypass" and not targets[k]: return "Entrance already clear"
	return ""

func RPC_use(sender: int,i: int,alt: bool,digits: String) -> void:
	if not Network.is_host or not Network.has_member(sender) or not handles.has(i): return
	var h: Human = Globals.get_human_by_id(sender)
	if not h or not h.alive or h.is_arrested or h.is_stunned or h.is_bound or h.is_restrained: return
	var a: Dictionary = actions[i]
	if a.has("note") and digits != _code(i): return
	if not _denial(h,a).is_empty(): return
	var handle: InteractionPoint = handles[i][0]
	for p in handles[i]:
		if p.global_position.distance_squared_to(h.head.global_position)<handle.global_position.distance_squared_to(h.head.global_position):
			handle = p
	if not handle.enabled or h.head.global_position.distance_to(handle.global_position)>2.95: return
	var states := {}
	for raw in a.items:
		var id := int(raw)
		if _busy(id): return
		if bodies[id].is_destroyed: continue
		var target := 0.0 if targets[int(a.items[0])] else 1.0
		if a.get("role","") == "hack": target = 0.0
		if target and tracks[str(id)].has("axis") and a.has("on"):
			var b: Node3D = bodies[id]
			var v := _v(tracks[str(id)].axis).cross(handle.global_position-b.global_position)
			if (v.dot(h.hips.global_position-handle.global_position) > 0.0) != alt: target = -1
		states[id] = target
	Network.send(0,self,"RPC_act",[i,states])

func RPC_act(sender: int,i: int,states: Dictionary) -> void:
	if sender != Network.get_host_member_id() or not handles.has(i): return
	var a: Dictionary = actions[i]
	if a.get("role","") in ["hack","secure"]: decisions[a.role] = int(a.items[0])
	var opening := true
	for id in states:
		if tracks.has(str(id)):
			pose(id,states[id],float(a.get("seconds",.54)))
			opening = states[id]!=0
	var at: Vector3 = handles[i][0].global_position
	_play(clips.get(a.get("sound",""),(OPEN if opening else CLOSE) if a.has("on") else CLICK),at)
	if a.get("pulse",false):
		var delay := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		delay.tween_interval(.6)
		for raw in a.items:
			delay.tween_callback(pose.bind(int(raw),0.0,.58))
	if a.get("flash",false):
		var flash := OmniLight3D.new()
		flash.position = at
		flash.omni_range = 10
		flash.light_energy = 12
		add_child(flash)
		var fade := create_tween()
		fade.tween_property(flash,"light_energy",0,.42)
		fade.tween_callback(flash.queue_free)
	_refresh()

func pose(id: int,t: float,duration: float) -> void:
	if not tracks.has(str(id)): return
	if tweens.has(id) and tweens[id].is_valid(): tweens[id].kill()
	if duration > 0:
		var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_method(_move.bind(id),float(targets[id]),t,duration)
		tweens[id] = tw
	else: _move(t,id)
	targets[id] = t

func _move(t: float,id: int) -> void:
	var track: Dictionary = tracks[str(id)]
	var x: Transform3D = origins[id]
	if track.has("shift"): x.origin += _v(track.shift)*t
	else: x.basis = Basis(_v(track.axis).normalized(),deg_to_rad(float(track.angle))*t)*x.basis
	bodies[id].transform = x

func RPC_query(sender: int) -> void:
	if not Network.is_host or not Network.has_member(sender): return
	var damage := {}
	var changes := {}
	for id in bodies:
		if targets[id]!=0.0: changes[id] = targets[id]
		if bodies[id].health<bodies[id].base_health: damage[id] = bodies[id].health
	Network.send(sender,self,"RPC_restore",[changes,damage,decisions,_clock])

func RPC_restore(sender: int,states: Dictionary,damage: Dictionary,flags: Dictionary,elapsed: float) -> void:
	if sender != Network.get_host_member_id(): return
	for id in states: pose(id,states[id],0)
	for id in damage:
		var body: Part = bodies[id]
		body.RPC_take_damage(sender,body.health-float(damage[id]))
	decisions = flags
	_clock = elapsed
	_refresh()

func RPC_time(sender: int,elapsed: float) -> void:
	if not Network.is_host and sender == Network.get_host_member_id(): _clock = elapsed

func _physics_process(delta: float) -> void:
	var m = Globals.gamemode
	if not m or m.current_phase != m.PHASE.INGAME: return
	_clock += delta
	_sync += delta
	if _sync>4.0 and Network.is_host:
		_sync = 0
		if not Network.is_offline_lobby: Network.send(0,self,"RPC_time",[_clock])
	if slug=="trainheist":
		bodies[406].position.x = -160.0+fmod(_clock,8.0)*40.0
		bodies[409].position.x = -480.0+fmod(_clock,32.0)*30.0
		var t := fmod(_clock,28.0)
		var prev: float = bodies[587].position.x-5.72
		var next := -230.0+minf(t,10)*40.0
		bodies[587].position = Vector3(next,0.67,0.0)
		if Network.is_host and next-5.72>prev and next<150:
			for h: Human in Globals.get_all_humans():
				if not h.alive or h.is_ragdoll: continue
				var pt := h.head.global_position
				if pt.x>=prev-.2 and pt.x<next-5.49 and pt.y>5.30 and absf(pt.z-9)<4.7:
					# A standing human recovers from a bare ragdoll on the next
					# physics tick. Hold it just long enough for the board to pass.
					Network.send(0,h,"RPC_stun",[1.20])
					Network.send(0,h,"RPC_toggle_ragdoll",[true])
	else:
		# Pause the original spline at the station. Bank Raid uses the
		# platform for its second exit only while the train is alongside.
		var t := fmod(_clock,150.0)
		if m.gamemode_reference.name == "BANK RAID":
			var left: float = m.round_timer.time_left
			t = clampf(88.4-left,0,53.4)
			train_stopped = left > 0 and left<=35
		if t < 42.0: _car_horn = false
		if t >= 46.0 and not _car_horn:
			_car_horn = true
			if not clips.has("horn"):
				clips.horn = AudioStreamWAV.load_from_file(world.content.path_join("TrainHorn.wav"))
			_play(clips.horn,Vector3(0,2,-73.6))
		var i := 1
		while i<_rail.size()-1 and t>float(_rail[i][0]): i+=1
		var a: Array = _rail[i-1]
		var b: Array = _rail[i]
		var f := clampf((t-a[0])/(b[0]-a[0]),0,1)
		var x: Transform3D = origins[5505]
		x.origin += Vector3(lerpf(a[1],b[1],f),0,lerpf(a[2],b[2],f))
		bodies[5505].transform = x
