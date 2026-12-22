extends Node
# Render the real rotating character in the Customize menu.
var out=OS.get_executable_path().get_base_dir()
func wait_frames(n):
	for i in n: await get_tree().process_frame

func _ready():
	await wait_frames(132)
	Globals.main.new_player_popup.hide()
	Globals.main.get_node("boot_canvas").end(true)
	var mm=Globals.main.main_menu
	mm.switch_tab(MainMenu.MENUTAB.CUSTOMIZE)
	var menu=mm.MenuTabContainer.get_tab_control(MainMenu.MENUTAB.CUSTOMIZE)
	await wait_frames(173)
	for j in 2:
		menu.Tabs.current_tab=j
		var tab=menu.Tabs.get_tab_control(j)
		await wait_frames(9)
		var count=[36,26][j]
		for i in count:
			var trio=[(3+i%6) if j==0 else (9+i%18),count/2+i,(7+i%14) if j==0 else (3+i%6)]
			for slot in [1,2,0]:
				var b=tab.find_cosmetic_selector(slot,trio[slot])
				if b.can_process() or slot!=2: b.pressed.emit()
				await wait_frames(2)
			menu._on_rotation_slider_value_changed(PI+[-0.31,0.0,0.38][i%3])
			await wait_frames(6)
			var manager=menu.human.visual_layer_manager
			for slot in 3:
				var l=manager.get_layer_of_type(0,slot)
				if not l or l.cosmetic_reference.get_meta("ds_mesh",null)!=l.mesh_instance.mesh:
					print("TEST FAIL mesh ",j," ",i," ",slot)
			await RenderingServer.frame_post_draw
			menu.ViewportWorld.get_texture().get_image().save_png(out+"/look%d_%02d.png"%[j,i])
			if i==1: get_viewport().get_texture().get_image().save_png(out+"/ui%d.png"%j)
			await wait_frames(1)
	print("TEST done")
	get_tree().quit()
