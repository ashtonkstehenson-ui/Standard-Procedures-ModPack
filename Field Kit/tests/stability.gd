extends "actions.gd"
## Field Kit QA, Street, 60 fixed FPS. Arguments: pike [fit], argus [dot] or falcon [dot].
## Sample after the ordinary camera and weapon controllers each frame.
signal frame_done

func _process(_delta: float):
	frame_done.emit()

func run():
	process_priority = 100
	var args := OS.get_cmdline_user_args()
	var key := args[0]
	var fk = get_node("/root/FieldKit")
	fk.order(key,"")
	await frames(9)
	var gun := h.inventory.find_item_by_id("fk_"+key) as Weapon
	test(is_instance_valid(gun),"purchased "+key)
	if not gun: return
	var reticle_top := gun.crosshair.top_level
	var reticle_mode := gun.crosshair.physics_interpolation_mode
	var scoped := key == "pike"
	var sight := "dot" if args.has("dot") else "prism"
	if not scoped:
		fk._mount(gun,sight)
		if key == "argus": fk._mount(gun,"cheek")
	elif args.has("fit"):
		for part in ["pad","wrap","light"]: fk._mount(gun,part)
	var lens := gun.get_node_or_null("ScopeViewport") as MeshInstance3D
	var rest := lens.transform if scoped else Transform3D.IDENTITY
	var mount := gun.get_node_or_null("FK_"+sight) as Node3D
	var glass := mount.get_node("Body") as MeshInstance3D if mount else null
	var rear := mount.get_node("Eye").position as Vector3 if mount else Vector3.ZERO
	var front := rear + Vector3.UP * (0.137 if sight == "prism" else 0.0295)
	var muzzle := gun.muzzle_point.transform
	var recoil := gun.recoil
	var spread := gun.bullet_spread
	var model := gun.get_node("FieldKitModel") as Node3D
	var original := model.transform
	var zoom := gun.zoom_point.transform if scoped else Transform3D.IDENTITY
	mode.distributed_kit_player_ids.append(uid)
	mode._on_skip_button_hold_pressed()
	await frames(100)
	h.inventory.access_hotbar_slot(0,false)
	await frames(65)
	test(gun.anchor_master==h.armR_manager and gun.visible,"held")
	await pause_input("increment_movement_mode")
	await frames(81)
	var cam := h.player.camera as Camera3D
	test(h.input_movement_state==2 and gun.offhand_point_occupied,"supported aim")
	var image: Camera3D
	if scoped:
		image = lens.get_node("SubViewport").get_camera_3d()
		test(lens.is_visible_in_tree() and image.is_current() and is_equal_approx(image.fov,6.0) and absf(cam.fov-gun.zoom_fov)<0.1,"native magnification intact")
	else:
		test(not lens and not gun.zoom_point and gun.get_node("Fittings").optic.visible,"ordinary "+sight+" sight")
	var center := cam.get_viewport().get_visible_rect().size / 2.0
	var raw := [0.0,0.0,0.0]
	var corrected := [0.0,0.0,0.0]
	var aim_error := 0.0
	var worst := -1
	var closest := INF
	var pad_error := 0.0
	var shots := gun.bullets_left
	var mag = gun.find_attachment("magazine")
	var left = mag.bullets_left if mag else 0
	var fitted := true
	var ammo := mag.get_node("FieldKitAmmo") as MeshInstance3D if mag else null
	var mag_rest := gun.magazine_point.transform.affine_inverse() if mag else Transform3D.IDENTITY
	var min_radius := INF
	var max_radius := 0.0
	var worst_front := 0.0
	var peak_idle := 0.0
	var last_mark := Vector2.ZERO
	var worst_depth := 0.0
	var peak_shift := 0.0
	var bolt_jitter := 0.0
	var bolt := model.get_node("ChargingHandle") as MeshInstance3D
	for i in 300:
		match i:
			20: Input.action_press("right")
			60:
				Input.action_release("right")
				Input.action_press("left")
			100: Input.action_release("left")
			150:
				h.primary_item_action()
				h.released_primary_item_action()
		await frame_done
		var ray := gun.crosshair_raycast
		var phase := 0 if i<20 else (1 if i<150 else 2)
		if scoped:
			var stock := gun.get_global_transform_interpolated() * rest
			var display := lens.get_global_transform_interpolated()
			# Compare against the uncorrected eyepiece on the identical
			# physics pose, projected through the same camera at each step.
			raw[phase] = maxf(raw[phase],cam.unproject_position(stock.origin).distance_to(center))
			corrected[phase] = maxf(corrected[phase],cam.unproject_position(display.origin).distance_to(center))
			closest = minf(closest,-(cam.get_camera_transform().affine_inverse()*display.origin).z)
			var direction := ray.global_basis * ray.target_position
			var error := rad_to_deg((-image.global_basis.z).angle_to(direction))
			if error > aim_error:
				aim_error = error
				worst = i
			if args.has("fit"):
				var pad := gun.get_node("FK_wrap/Body") as MeshInstance3D
				var delta: Vector3 = pad.get_parent().basis * pad.position
				pad_error = maxf(pad_error,delta.distance_to(model.position))
		else:
			var mark := gun.get_node("Fittings").optic as Node2D
			var projected := cam.unproject_position(gun.crosshair.global_position)
			aim_error = maxf(aim_error,mark.global_position.distance_to(projected))
			var pose := glass.global_transform
			var stock := gun.get_global_transform_interpolated() * mount.transform
			var offset := cam.unproject_position(pose*rear)-projected
			# Camera and gun are interpolated independently. A second
			# interpolation would trail the moving reticle by a full frame.
			fitted = fitted and (glass.top_level and gun.crosshair.top_level and mark.visible
					and not glass.is_physics_interpolated_and_enabled()
					and not gun.crosshair.is_physics_interpolated_and_enabled()
					and not mark.is_physics_interpolated_and_enabled()
					and glass.global_position.distance_to(model.global_transform * mount.position)<0.0001
					and ammo.global_position.distance_to(model.global_position)<0.0001)
			var start := cam.get_camera_transform().affine_inverse()*(pose*rear)
			var orig := cam.get_camera_transform().affine_inverse()*(stock*rear)
			raw[phase] = maxf(raw[phase],cam.unproject_position(stock*rear).distance_to(projected))
			corrected[phase] = maxf(corrected[phase],offset.length())
			worst_front = maxf(worst_front,cam.unproject_position(pose*front).distance_to(projected))
			var radius := cam.unproject_position(pose*(rear + Vector3.RIGHT*0.016)).distance_to(cam.unproject_position(pose*rear))
			min_radius = minf(min_radius,radius)
			max_radius = maxf(max_radius,radius)
			closest = minf(closest,-start.z)
			worst_depth = maxf(worst_depth,-start.z)
			peak_shift = maxf(peak_shift,orig.distance_to(start))
			if i < 150:
				bolt_jitter = maxf(bolt_jitter,absf(bolt.position.y))
				if i>0 and i<20: peak_idle = maxf(peak_idle,last_mark.distance_to(projected))
				last_mark = projected
			if i in [0,47,80,152,153,215]: await shot("view"+str(i))
	if scoped:
		logit("peak pixels [rest, strafe, recoil] native %s corrected %s at %s" % [raw,corrected,center*2])
		logit("min depth %.4f m, max ray error %.5f degrees (frame %d)" % [closest,aim_error,worst])
		test(corrected[0]<center.y*0.04 and corrected[1]<center.y*0.18 and corrected[2]<center.y*0.22,"eyepiece stays near center")
		test(raw[2]>center.y and corrected[2]<raw[2]*0.20 and closest>cam.near,"no recoil clipping")
		test(aim_error<0.01 and gun.bullets_left==shots-1,"fired and kept the sight on the next shot")
		test(gun.zoom_point.transform==zoom,"zoom reference unchanged")
		test(pad_error<0.0001,"fitted meshes stay on the rifle")
		h.player.input_thirdperson_state = 1
		await frames(4)
		test(lens.transform.is_equal_approx(rest) and model.transform.is_equal_approx(original),"third person restores raw rig")
		h.player.input_thirdperson_state = 0
		await frames(50)
	else:
		logit("peak rear error [rest, strafe, recoil] native %s corrected %s at %s" % [raw,corrected,center*2])
		logit("front error %.2fpx, radius %.2f..%.2fpx, depth %.4f..%.4f m, camera correction %.4f m" % [worst_front,min_radius,max_radius,closest,worst_depth,peak_shift])
		logit("peak idle reticle jump %.2fpx, idle bolt movement %.4f m" % [peak_idle,bolt_jitter])
		test(aim_error<0.1 and mag.bullets_left==left-1,"fired and held the native aim point")
		test(corrected.max()<4 and worst_front<4,"both apertures contain the reticle")
		test(closest>cam.near and max_radius<min_radius*1.08 and peak_idle < 2.0,"steady sight picture")
		test(bolt_jitter<0.001,"no bolt motion while holding aim")
		test(fitted and peak_shift<0.1,"receiver, optic and magazine track together throughout")
		h.player.input_thirdperson_state = 1
		await frames(4)
		test(glass.transform.is_equal_approx(Transform3D.IDENTITY) and model.transform.is_equal_approx(original) and ammo.transform.is_equal_approx(mag_rest),"third person restores native rig")
		h.player.input_thirdperson_state = 0
		await frames(50)
		gun.mount_item.emit(h.armR_manager,h.armL_manager)
		await frames(6)
		test(h.armL_manager.is_occupied_with_action and model.transform.is_equal_approx(original) and ammo.transform.is_equal_approx(mag_rest),"release sight and magazine for reload")
		await frames(75)
		test(mag.anchor_master==h.armL_manager and ammo.transform.is_equal_approx(mag_rest),"detached magazine at original pose")
		gun.mount_item.emit(h.armR_manager,h.armL_manager)
		await frames(110)
		test(gun.find_attachment("magazine")==mag and model.top_level,"sight resumes after reload")
		await pause_input("swap_items")
		await frames(94)
		var left_aim := cam.unproject_position(gun.crosshair.global_position)
		var left_rim := cam.unproject_position(glass.global_transform*rear)
		test(gun.anchor_master==h.armL_manager and left_aim.distance_to(left_rim)<4,"left-handed aim lines up after X")
	test(gun.recoil==recoil and gun.bullet_spread==spread and gun.muzzle_point.transform.is_equal_approx(muzzle),"unchanged recoil, accuracy and muzzle")
	await pause_input("decrement_movement_mode")
	await frames(30)
	test(model.transform.is_equal_approx(original) and gun.crosshair.top_level==reticle_top and gun.crosshair.physics_interpolation_mode==reticle_mode and (not scoped or lens.transform.is_equal_approx(rest)),"aim exit clears offsets")
	await pause_input("increment_movement_mode")
	await frames(50)
	Network.send(0,gun,"RPC_detach")
	await frames(6)
	test(not gun.is_attached and gun.crosshair.top_level==reticle_top and gun.crosshair.physics_interpolation_mode==reticle_mode and model.transform.is_equal_approx(original) and (not scoped or lens.transform.is_equal_approx(rest)),"drop clears offsets")
	logit("RESULT "+key+" errors="+str(errors))
