extends Node
# Capture each cut through the actual dressing room. No changes to preferences.
var out=OS.get_executable_path().get_base_dir()+"/fit"
var menu
const INCOGNITO_ROWS=[58,42]
const WHIRLYBIRD_ROW=57

# The appended hats have dedicated captures but no extra tops or pants.
# Keep Whirlybird and both Incognito outfits on the first Silly outfit.
func capture_rows(team,args):
	if args.has("spin"): return [WHIRLYBIRD_ROW] if team==0 else []
	if args.has("incognito"): return [INCOGNITO_ROWS[team]]
	return range(INCOGNITO_ROWS[team]+1)

func outfit(team,i,armed):
	var n=[18,13][team]
	var pants=[7,3][team]
	var acc=[3,9][team]
	if i>=3*n:
		var extra=i-3*n
		var suit=extra if extra<3 else 0
		return [3*acc+extra,3*n+suit,3*pants+suit]
	if i<n: return [i%acc,i,i%pants]
	return [acc+(i-n)%(2*acc),i,pants+(i-n+(5 if armed else 0))%(2*pants)]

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
		var acc=[3,9][j]
		var rows=capture_rows(j,args)
		if rows.is_empty(): continue
		for i in rows:
			var own=outfit(j,i,false)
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
			for i in rows:
				var own=outfit(j,i,true)
				for s in [1,2,0]:
					var b=tab.find_cosmetic_selector(s,own[s])
					if b.can_process(): b.pressed.emit()
					await frames(2)
				await frames(5)
				await shot(0.48,"w%d_%03d"%[j,i])
			menu._on_weapon_button_pressed()
			await frames(16)
	print("TEST FIT PASS")
	get_tree().quit()

