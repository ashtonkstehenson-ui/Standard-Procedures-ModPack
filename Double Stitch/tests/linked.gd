extends Node
## Run after the DoubleStitch autoload on a disposable SP Double Stitch Lab Linked
## profile. Run again with -- reload on the same profile to verify a cold start.

const PROFILE="SP Double Stitch Lab Linked"
const BANDIT_PANTS=23
const SMOG_PANTS=11
const FREE_TOP=18
const PIT_CREW=24
var menu
var picker
var errors=0

func frames(n):
	for i in n: await get_tree().process_frame

func check(ok,reason):
	if not ok:
		print("TEST LINKED FAIL ",reason)
		errors+=1

func pick(tab,slot,id):
	var row=picker.rows[tab.team][slot]
	row.pages[mini(3,int(id/row.size))].pressed.emit()
	var button=tab.find_cosmetic_selector(slot,id)
	check(button.is_visible_in_tree() and button.can_process(),"accessible selector %d/%d"%[slot,id])
	button.pressed.emit()
	await frames(6)

func choose_dyes(tab,slot):
	for k in range(1,5):
		var swatch=tab["%s_pattern%d"%[slot,k]]
		if swatch.patterns.is_empty(): continue
		# Use different primary colors for the stored trousers and linked top.
		var index=1 if slot=="top" and swatch.patterns.size()>1 else swatch.patterns.size()-1
		check(swatch.set_selected(index),"choose "+slot+" dye "+str(k))
	await frames(6)

func verify_pants(tab,linked):
	var pants=BANDIT_PANTS if tab.team==1 else SMOG_PANTS
	var prefix="team %d linked %s "%[tab.team,linked]
	check(tab.get_selected_cosmetic(2).index==pants,prefix+"independent garment")
	var top=tab.get_cosmetic_reference(1,tab.get_selected_cosmetic(1).index)
	var independent=tab.get_cosmetic_reference(2,pants)
	var expected=top.forced_pants_resource if linked else independent
	check((top.forced_pants_resource!=null)==linked,prefix+"top link")
	var m=menu.human.visual_layer_manager
	check(m.team==tab.team and m.pants_locked==linked,prefix+"manager")
	var layer=m.get_layer_of_type(0,CosmeticReference.TYPES.PANTS)
	if not is_instance_valid(layer) or layer.cosmetic_reference!=expected:
		check(false,prefix+"actual pants reference")
		return
	for btn in picker.rows[tab.team][2].pages:
		check(btn.disabled==linked,prefix+"page lock")
	for k in range(1,5):
		var swatch=tab["pants_pattern%d"%k]
		var size=independent["pattern_list_%d"%k].size()
		var saved_index=size-1
		check(swatch.selected==saved_index,prefix+"independent dye "+str(k))
		check((swatch.modulate.a==0.0)==linked,prefix+"chip visibility")
		var idx=maxi(0,tab["top_pattern%d"%k].selected if linked else saved_index)
		check(layer["pattern%d_index"%k]==idx,prefix+"preview channel "+str(k))
		var colors=expected["pattern_list_%d"%k]
		if colors.is_empty(): continue
		var model=layer.mesh_instance
		for surface in model.mesh.get_surface_count():
			if model.mesh.surface_get_name(surface)=="custom%d"%k:
				check(model.get_active_material(surface)==colors[mini(idx,colors.size()-1)],prefix+"active material "+str(k))

func verify_save():
	var file=FileAccess.open("user://preferences.save",FileAccess.READ)
	if not file:
		check(false,"profile save missing")
		return
	var saved=file.get_var()
	file.close()
	check(saved.pref_top_types[0]==PIT_CREW and saved.pref_top_pattern1_indices[0]==1,"saved linked top and dye")
	for team in [1,2]:
		var pants=BANDIT_PANTS if team==1 else SMOG_PANTS
		check(saved.pref_pants_types[team-1]==pants,"saved pants team "+str(team))
		var ref=menu.Tabs.get_tab_control(team-1).get_cosmetic_reference(2,pants)
		for k in range(1,5):
			var slot="pref_pants_pattern%d_indices"%k
			var wanted=ref["pattern_list_%d"%k].size()-1
			check(saved[slot][team-1]==wanted and SaveSystem.get_preferences(team-1)[slot]==wanted,"saved independent dye %d/%d"%[team,k])

func _ready():
	if OS.get_user_data_dir().get_file()!=PROFILE or Network.lobby_id!=0:
		get_tree().quit(2)
		return
	get_window().unfocusable=true
	await frames(138)
	Globals.main.new_player_popup.hide()
	Globals.main.get_node("boot_canvas").end(true)
	var main=Globals.main.main_menu
	main.switch_tab(MainMenu.MENUTAB.CUSTOMIZE)
	menu=main.MenuTabContainer.get_tab_control(MainMenu.MENUTAB.CUSTOMIZE)
	await frames(60)
	picker=get_node("/root/DoubleStitch").picker
	var bandit=menu.Tabs.get_tab_control(0)
	var smog=menu.Tabs.get_tab_control(1)
	var cold=OS.get_cmdline_user_args().has("reload")
	if not cold:
		menu.Tabs.current_tab=1
		await frames(7)
		await pick(smog,2,SMOG_PANTS)
		await choose_dyes(smog,"pants")
		verify_pants(smog,false)
		menu.Tabs.current_tab=0
		await frames(7)
		await pick(bandit,1,FREE_TOP)
		await pick(bandit,2,BANDIT_PANTS)
		await choose_dyes(bandit,"pants")
		verify_pants(bandit,false)
		for button in picker.preset_buttons[1]:
			if button.text=="Pit crew": button.pressed.emit()
		await frames(7)
		check(bandit.get_selected_cosmetic(1).index==PIT_CREW,"Pit crew preset selected")
		await choose_dyes(bandit,"top")
		bandit.skincolor_slider.value=0.7 if bandit.skincolor_slider.value<0.5 else 0.2
		await frames(6)
		verify_pants(bandit,true)
		menu._on_apply_changes_button_pressed()
		await frames(6)
	verify_save()
	menu.Tabs.current_tab=1
	await frames(7)
	verify_pants(smog,false)
	menu.Tabs.current_tab=0
	await frames(7)
	verify_pants(bandit,true)
	await pick(bandit,1,FREE_TOP)
	verify_pants(bandit,false)
	await pick(bandit,1,PIT_CREW)
	verify_pants(bandit,true)
	await pick(bandit,1,FREE_TOP)
	verify_pants(bandit,false)
	print("TEST LINKED ",("reload" if cold else "save")," errors=",errors)
	get_tree().quit(0 if errors==0 else 1)
