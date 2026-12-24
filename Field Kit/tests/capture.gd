extends "actions.gd"
## Optional offline visual regression. Run in Field Kit QA with a rendered viewport,
## 60 Hz fixed physics and FK_OUT set. Writes 6 seconds of 60 fps Motion JPEG.
signal sampled

func _process(_delta: float):
	sampled.emit()

func _ready():
	process_priority = 100
	if OS.get_user_data_dir().ends_with("Field Kit QA") and Steam.join_requested.is_connected(Network._on_lobby_join_requested):
		Steam.join_requested.disconnect(Network._on_lobby_join_requested)
	await super._ready()

func run():
	var args := OS.get_cmdline_user_args()
	var key := args[0]
	var fk = get_node("/root/FieldKit")
	fk.order(key,"")
	await frames(12)
	var w := h.inventory.find_item_by_id("fk_"+key) as Weapon
	test(is_instance_valid(w),"purchased "+key)
	if not w: return
	if not args.has("bare"):
		var fit := "prism" if fk.Catalog.compatible("prism",key) and not args.has("dot") else "dot"
		if key != "pike": fk._mount(w,fit)
		if key == "argus": fk._mount(w,"cheek")
		if key == "pike": fk._mount(w,"wrap")
		if args.has("grip"): fk._mount(w,"vertical")
	mode.distributed_kit_player_ids.append(uid)
	mode._on_skip_button_hold_pressed()
	await frames(104)
	h.inventory.access_hotbar_slot(0,false)
	await frames(72)
	test(w.anchor_master==h.armR_manager and w.visible,"held")
	var camera := h.player.camera as Camera3D
	var mag = w.find_attachment("magazine")
	var before = w.bullets_left + (mag.bullets_left if mag else 0)
	var film: FileAccess
	if DisplayServer.get_name()!="headless":
		film = FileAccess.open(out.path_join("view.mjpg"),FileAccess.WRITE)
	var table := FileAccess.open(out.path_join("view.csv"),FileAccess.WRITE)
	var optic := w.get_node_or_null("FK_prism") as Node3D
	if not optic: optic = w.get_node_or_null("FK_dot") as Node3D
	var eye := optic.get_node_or_null("Eye") as Node3D if optic else null
	var glass := optic.get_node_or_null("Body") as Node3D if optic else null
	var lens := w.get_node_or_null("ScopeViewport") as MeshInstance3D
	var body := w.get_node_or_null("FieldKitModel") as Node3D
	if not body: body = w
	table.store_line("tick,aim,supported,aimX,aimY,eyeX,eyeY,gunX,gunY,stockX,stockY,stockZ")
	logit(str([key,w.get_meta("fk_slots",{}),get_viewport().get_visible_rect().size]))
	var worst := 0.0
	for i in 360:
		match i:
			48: Input.action_press("increment_movement_mode")
			51: Input.action_release("increment_movement_mode")
			116:
				test(h.input_movement_state==2,"aiming")
				Input.action_press("right")
			146:
				Input.action_release("right")
				Input.action_press("left")
			176: Input.action_release("left")
			210:
				if fk.Catalog.WEAPONS[key].auto: h.holding_primary_item_action()
				else: h.primary_item_action()
				h.released_primary_item_action()
			276: Input.action_press("decrement_movement_mode")
			279: Input.action_release("decrement_movement_mode")
		await sampled
		if film:
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			film.store_buffer(im.save_jpg_to_buffer(0.94))
		var mark := camera.unproject_position(w.crosshair.global_position)
		var ring := Vector2.ZERO
		if eye and glass: ring = camera.unproject_position(glass.global_transform.orthonormalized()*eye.position)
		elif lens: ring = camera.unproject_position(lens.get_global_transform_interpolated().origin)
		if i >= 88 and i < 275 and eye:
			worst = maxf(worst,ring.distance_to(mark))
		var stock := body.global_transform*Vector3(0,-0.12,0.055)
		var root := camera.unproject_position(body.global_position)
		var rel := camera.get_camera_transform().affine_inverse()*stock
		table.store_csv_line(PackedStringArray([i,h.input_movement_state,int(w.offhand_point_occupied),mark.x,mark.y,ring.x,ring.y,root.x,root.y,rel.x,rel.y,rel.z]))
	if film: film.close()
	table.close()
	if eye: test(worst<2.0, "aim, movement and recoil alignment "+str(worst))
	test(h.input_movement_state!=2 and w.anchor_master==h.armR_manager,"lowered")
	var after = w.bullets_left + (mag.bullets_left if mag else 0)
	test(after==before-1,"single shot "+str([before,after]))
