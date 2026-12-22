extends Node
var errors=0
var items=0
var extras=0
var kits=0
var dyes=0
var menu
var ds
var current_team
var available=[]
func check(ok,reason):
	if not ok:
		print("TEST FAIL ",current_team," / ",reason)
		errors+=1

func frames(count):
	for f in count: await get_tree().process_frame

func _ready():
	if not OS.get_user_data_dir().get_file().begins_with("SP Double Stitch Lab") or Network.lobby_id!=0:
		get_tree().quit(2)
		return
	await frames(133)
	ds=get_node("/root/DoubleStitch")
	Globals.main.new_player_popup.hide()
	Globals.main.get_node("boot_canvas").end(true)
	var main=Globals.main.main_menu
	main.switch_tab(MainMenu.MENUTAB.CUSTOMIZE)
	menu=main.MenuTabContainer.get_tab_control(MainMenu.MENUTAB.CUSTOMIZE)
	await frames(90)
	for team in [1,2]:
		current_team=team
		menu.Tabs.current_tab=team-1
		await frames(5)
		var tab=menu.Tabs.get_tab_control(team-1)
		var rows=ds.picker.rows[team]
		for slot in [1,2,0]:
			var row=rows[slot]
			var refs=tab.get_cosmetic_references(slot)
			var names=[]
			check(refs.size()==row.size*3+3+(1 if team==1 and slot==0 else 0)+(1 if slot==0 else 0),"wrong slot count")
			for i in refs.size():
				var page=mini(3,int(i/row.size))
				var b=tab.find_cosmetic_selector(slot,i)
				var r=refs[i]
				row.pages[page].pressed.emit()
				await frames(2)
				check(b.visible and b.is_visible_in_tree() and b.can_process() and b.get_global_rect().end.y<672 and b.get_global_rect().end.x<=370,"inaccessible "+r.name)
				check(not names.has(r.name),"duplicate "+r.name)
				names.append(r.name)
				b.pressed.emit()
				await frames(5)
				check(tab.get_selected_cosmetic(slot)==b,"selector "+r.name)
				check(rows[0].cell.get_global_rect().end.y<=672,"overlap "+r.name)
				items+=1
				var manager=menu.human.visual_layer_manager
				var l=manager.get_layer_of_type(0,slot)
				check(l.cosmetic_reference==r,"wrong layer "+r.name)
				if r.forced_pants_resource!=null:
					check(manager.get_layer_of_type(0,2).cosmetic_reference==r.forced_pants_resource,"linked garment "+r.name)
				if page==0: continue
				extras+=1
				check(l.mesh_instance.mesh==r.get_meta("ds_mesh") and l.mesh_instance.get_parent()==manager.skeleton_manager.RE_skeleton,"mesh "+r.name)
				check(l.mesh_instance.skin!=null,"skin "+r.name)
				check(r.pattern_list_1.size()>=2,"no dyes "+r.name)
				# Test the last swatch in each active channel after the initial fabric.
				for step in [0,1]:
					for idx in range(1,5):
						var options=r["pattern_list_%d"%idx]
						var swatch=tab[ds.picker.SLOTS[slot]+"_pattern"+str(idx)]
						check(swatch.patterns.size()==options.size(),"pattern count "+r.name)
						if step and not options.is_empty():
							swatch.set_selected(options.size()-1)
							dyes+=1
					await frames(4)
					for idx in range(1,5):
						var options=r["pattern_list_%d"%idx]
						if options.is_empty(): continue
						var found=false
						for layer in [l,manager.get_layer_of_type(0,2) if r.forced_pants_resource!=null else null]:
							if not layer: continue
							var m=layer.mesh_instance
							for surface in m.mesh.get_surface_count():
								if m.mesh.surface_get_name(surface)=="custom%d"%idx:
									found=true
									check(m.get_active_material(surface)==layer.cosmetic_reference["pattern_list_%d"%idx][0 if not step else -1],"dye "+r.name+" channel "+str(idx)+" step "+str(step))
						check(found,"absent channel "+r.name+" "+str(idx))
				available.append("%d / %s / %02d / %s"%[team,ds.picker.SLOTS[slot],i+1,r.name])
			if slot==1:
				rows[1].pages[0].pressed.emit()
				tab.find_cosmetic_selector(1,0).pressed.emit()
				await frames(6)
		for i in ds.picker.preset_buttons[team].size():
			ds.picker.preset_buttons[team][i].pressed.emit()
			await frames(7)
			var data=ds.picker.SETS[team-1][i]
			for s in 3:
				var layer=menu.human.visual_layer_manager.get_layer_of_type(0,s)
				if s==2 and menu.human.visual_layer_manager.pants_locked: continue
				check(layer.cosmetic_reference==tab.get_cosmetic_reference(s,data[s+1]),"kit "+data[0])
				check(tab.get_selected_cosmetic(s).visible,"kit page "+data[0])
			kits+=1
		# Save deliberately non-default colors on the last page.
		for s in [1,2,0]:
			var i=tab.get_cosmetic_references(s).size()-1
			tab.find_cosmetic_selector(s,i).pressed.emit()
			await frames(5)
			tab[ds.picker.SLOTS[s]+"_pattern1"].pressed.emit()
			await frames(4)
		print("TEST through team ",team," items ",items," additions ",extras," errors ",errors)
	menu._on_apply_changes_button_pressed()
	await frames(6)
	var f=FileAccess.open("user://catalog.txt",FileAccess.WRITE)
	f.store_string("\n".join(available))
	f.close()
	print("TEST TOTAL items=",items," additions=",extras," outfits=",kits," dye_channels=",dyes," failures=",errors)
	get_tree().quit(0 if errors==0 else 1)
