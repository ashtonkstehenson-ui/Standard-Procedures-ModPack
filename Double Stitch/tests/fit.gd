extends Node
# Capture each cut through the actual dressing room. No changes to preferences.
var out=OS.get_executable_path().get_base_dir()+"/fit"
var menu
func frames(count):
	for i in count: await get_tree().process_frame

func shot(angle,path,zoom=false):
	menu.ViewportCamera.fov=3.52 if zoom else 10.0
	menu.camera_offset=Vector2(0,-0.795 if zoom else 0.0)
	menu._on_rotation_slider_value_changed(PI+angle)
	get_node("/root/DoubleStitch").picker.frame_hat()
	await frames(2)
	await RenderingServer.frame_post_draw
	menu.ViewportWorld.get_texture().get_image().save_png(out+"/"+path+".png")
	await frames(1)

func _ready():
	await frames(132)
	Globals.main.new_player_popup.hide()
	Globals.main.get_node("boot_canvas").end(true)
	var mm=Globals.main.main_menu
	mm.switch_tab(MainMenu.MENUTAB.CUSTOMIZE)
	menu=mm.MenuTabContainer.get_tab_control(MainMenu.MENUTAB.CUSTOMIZE)
	await frames(165)
	var args=OS.get_cmdline_user_args()
	for j in 2:
		if not args.is_empty() and not args.has(str(j)): continue
		menu.Tabs.current_tab=j
		var tab=menu.Tabs.get_tab_control(j)
		await frames(12)
		var n=[18,13][j]
		var pants=[7,3][j]
		var acc=[3,9][j]
		for i in range(n*3+3 if args.has("spin") else 0,n*3+(4 if j==0 else 3)):
			var own=[3*acc+i-n*3,i,3*pants+i-n*3] if i>=n*3 else [i%acc if i<n else acc+(i-n)%(2*acc),i,i%pants if i<n else pants+(i-n)%(2*pants)]
			if i==57: own=[12,54,21]
			for s in [1,2,0]:
				var b=tab.find_cosmetic_selector(s,own[s])
				if b.can_process(): b.pressed.emit()
				await frames(2)
			await frames(7)
			if not args.has("head"):
				for k in 4:
					await shot([0.0,1.48,PI,-1.51][k],"t%d_%03d"%[j,i*4+k])
			if not args.has("body") and (i<acc or i>=n and i<n+2*acc or i>=n*3):
				for k in 4:
					await shot([-0.23,1.35,2.98,-1.46][k],"h%d_%03d"%[j,own[0]*4+k],true)
			if i%6==0: print("TEST FIT ",j," ",i)
		if not args.has("head"):
			menu.ViewportCamera.fov=10.0
			menu.camera_offset=Vector2.ZERO
			menu._on_rotation_slider_value_changed(PI)
			menu._on_weapon_button_pressed()
			await frames(100)
			for i in range(n*3+3 if args.has("spin") else 0,n*3+(4 if j==0 else 3)):
				for s in [1,2,0]:
					var ix=[3*acc+i-n*3,i,3*pants+i-n*3][s] if i>=n*3 else [i%acc if i<n else acc+(i-n)%(acc*2),i,i%pants if i<n else pants+(i-n+5)%(pants*2)][s]
					if i==57: ix=[12,54,21][s]
					var b=tab.find_cosmetic_selector(s,ix)
					if b.can_process(): b.pressed.emit()
					await frames(2)
				await frames(5)
				await shot(0.48,"w%d_%03d"%[j,i])
			menu._on_weapon_button_pressed()
			await frames(16)
	print("TEST FIT PASS")
	get_tree().quit()

