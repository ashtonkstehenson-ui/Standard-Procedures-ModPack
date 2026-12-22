extends Node
# Silent 24 fps capture. Only reads pixels from the game itself.
var out=OS.get_executable_path().get_base_dir()
var frame=0
var menu
func wait_frames(count):
	for i in count: await get_tree().process_frame

func _ready():
	if DisplayServer.get_name()=="headless" or Network.lobby_id!=0: return
	await wait_frames(140)
	Globals.main.new_player_popup.hide()
	Globals.main.get_node("boot_canvas").end(true)
	var mm=Globals.main.main_menu
	mm.switch_tab(MainMenu.MENUTAB.CUSTOMIZE)
	menu=mm.MenuTabContainer.get_tab_control(MainMenu.MENUTAB.CUSTOMIZE)
	await wait_frames(200)
	var picks=[[11,0,9,2,8,7,4,10],[8,5,9,2,10,6,7,1]]
	for j in 2:
		menu.Tabs.current_tab=j
		await wait_frames(8)
		var tab=menu.Tabs.get_tab_control(j)
		var picker=get_node("/root/DoubleStitch").picker
		for i in picks[j].size():
			picker.preset_buttons[j+1][picks[j][i]].pressed.emit()
			await wait_frames(9)
			var first= -0.53 if i%2==0 else 0.53
			if i==5:
				menu._on_weapon_button_pressed()
				await wait_frames(64)
			for k in 48:
				var u=k/47.0
				var angle=first*cos(PI*u)
				if i==2: angle=first+TAU*smoothstep(0,1,u)
				if i==4: angle=0.6*cos(PI*u)
				menu.rotation_slider.value=PI+angle
				menu._on_rotation_slider_value_changed(PI+angle)
				picker.frame_hat()
				menu.ViewportCamera.fov=5.6 if i==4 else 10.0
				menu.camera_offset.y=-0.44 if i==4 else 0.0
				await wait_frames(2)
				await RenderingServer.frame_post_draw
				var image=get_viewport().get_texture().get_image()
				image.save_jpg(out+"/capture/%04d.jpg"%frame,0.97)
				if i==0 and k==16: image.save_png(out+"/demo%d.png"%j)
				frame+=1
				await wait_frames(1)
			if i==5: menu._on_weapon_button_pressed()
			print("TEST clip ",frame)
	await wait_frames(36)
	get_tree().quit()
