extends Node
## Run alone as the last autoload in an SP Pack Lab test copy. No boot input.
var failed := false
func check(ok:bool,msg:String):
	if not ok:failed=true
	print(("PASS " if ok else "FAIL ")+msg)

func _ready():
	if OS.get_user_data_dir().get_file()!="SP Pack Lab":
		get_tree().quit(2)
		return
	get_window().unfocusable=true
	AudioServer.set_bus_mute(0,true)
	var args := OS.get_cmdline_user_args()
	if args.size():
		var value := clampf(args[0].to_float(),0,1)
		var path := OS.get_environment("MP_RESULTS").path_join("fixture.save")
		var file := FileAccess.open(path,FileAccess.WRITE)
		file.store_var({"settings_masteraudio":value,"settings_saw_new_player_popup":true})
		file.close()
		SaveSystem.settings_save_path=path
	while not is_instance_valid(Globals.main) or not Globals.main.is_node_ready():
		await get_tree().process_frame
	var main=Globals.main
	var boot=main.get_node("boot_canvas")
	var init=Engine.get_process_frames()
	var ready_frame=-1
	var baseline:float=SaveSystem.settings_masteraudio
	if args.size():check(is_equal_approx(baseline,args[0].to_float()),"saved master setting loaded")
	for i in 220:
		await get_tree().process_frame
		if ready_frame<0 and boot.can_skip:ready_frame=Engine.get_process_frames()
		if boot.done and not boot.visible:break
	check(ready_frame>=0 and boot.done and not boot.visible and main.main_menu.visible and Engine.get_process_frames()-ready_frame<28,"menu visible after native warmup. Frames %d / %d / %d" % [init,ready_frame,Engine.get_process_frames()])
	check(main.new_player_popup.visible==not SaveSystem.settings_saw_new_player_popup,"tutorial prompt unchanged")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("MP_RESULTS").path_join("menu.png"))
	var startup=get_node("/root/FieldKit/Startup")
	check(is_equal_approx(baseline,SaveSystem.settings_masteraudio) and is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(0)),baseline*0.5),"half volume from saved setting without editing it")
	var slider=main.settings.masteraudio_slider
	main.settings.initialize_settings(false)
	Signalbuffer.update_settings.emit()
	check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(0)),baseline*0.5),"menu reset does not stack or remove attenuation")
	check(absf(slider.value-baseline*0.5)<0.011,"slider displays effective level")
	slider.value=0.73 if not is_equal_approx(baseline,0.73) else 0.84
	Signalbuffer.update_settings.emit()
	check(startup.adjusted and is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(0)),slider.value),"player volume override works")
	SaveSystem.settings_masteraudio=baseline
	check(AudioServer.is_bus_mute(0),"mute preserved")
	get_tree().quit(1 if failed else 0)
