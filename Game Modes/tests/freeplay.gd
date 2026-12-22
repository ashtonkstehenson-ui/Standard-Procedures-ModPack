extends "modes.gd"
## SP Pack Lab. Use -- grid for only Freeplay, -- timer for just buy settings.
var uid: int
var fk
var manager

func run_matches():
	uid = Network.steam_id
	if not check(Network.is_host and Network.is_offline_lobby and Network.lobby_members==[uid], "solo offline host"):return
	fk = get_node("/root/FieldKit")
	manager = get_node("/root/GameModes")
	if not args.has("timer"):
		if not await choose_mode("FREEPLAY"):return
		await _street("FREEPLAY")
		if not failed:await _grid()
		await _leave()
	if failed or args.has("grid"):return
	if not check(manager.get_rules("GUN GAME").setup==0 and not manager.get_rules("FREEPLAY").has("setup"),"no extra time on non-buy modes"):return
	for caption in manager.Rules.BUY_MODES:
		if not check(manager.get_rules(caption).setup==60, "one minute by default in "+caption):return
	if not await choose_mode("DEFUSAL"):return
	var editor = manager.editor
	editor.trigger.pressed.emit()
	await frames(4)
	editor._tab(true)
	await frames(4)
	if not check(editor.draft.setup==60 and editor.fields.setup.visible, "visible one minute buy time"):return
	for step in 12:editor.fields.setup.pressed.emit()
	await frames(5)
	if not check(editor.draft.setup==300,"five minute upper limit"):return
	await shot("buy-time")
	editor.apply_btn.pressed.emit()
	await frames(4)
	await _street("DEFUSAL")
	if not failed:
		check(mode.current_phase==mode.PHASE.SETUP and mode.setup_length==300 and mode.round_timer.time_left>295 and fk.available(),"five minutes reached active Field Kit shop")
		var before := _amount("fk_regent")
		manager.freeplay.RPC_field_spawn(uid,mode.current_round,"regent",false)
		await frames(4)
		check(_amount("fk_regent")==before, "free spawns disabled in purchase mode")
	await _leave()

func _street(caption: String):
	for row in lobby.level_picker_vbox.get_children():
		if row.visible and not row.select_button.disabled and row.level_reference.name=="Street":
			await load_mode(row,caption)
			break
	if failed or not check(is_instance_valid(mode),"Street loaded"):return
	mode._on_bandit_join_button_pressed()
	await frames(4)
	mode._on_start_match_button_hold_pressed()
	await frames(8)
	mode._on_skip_button_hold_pressed()
	await frames(110)
	human=Globals.get_human_by_id(uid)
	check(is_instance_valid(human) and human.alive,"living player")

func _leave():
	if is_instance_valid(mode):mode.return_to_lobby()
	await frames(70)
	check(lobby.visible and not is_instance_valid(mode),"lobby restored")

func _amount(id: String) -> int:
	var n:=0
	for item in Globals.main.world.object_spawner.get_children():
		if item is Item and item.id==id:n+=1
	return n

func _grid():
	if not check(mode.current_phase==mode.PHASE.INGAME and Globals.additional_client_permissions,"Freeplay item permissions"):return
	var box = mode.find_child("spawnable_item_box",true,false)
	if not check(is_instance_valid(box) and box.has_meta("fk_freeplay"),"native grid hooked"):return
	var admin = box.get_node("../../..")
	record("OPEN FREEPLAY MENU "+str(InputMap.action_get_events("show_admin_menu")))
	admin._on_yes_button_hold_pressed()
	admin.toggle(true)
	await frames(8)
	var entries := {}
	for b in box.get_children():
		if b is SpawnableListing and not b.keywords.is_empty():entries[b.keywords.front()]=b
	if not check(entries.has_all(["pm","fk_regent","fk_talon","fk_cobalt","magazine_fk_regent","nvg","light","wrap","kit_medic"]) and not entries.has("fk_startrook") and not entries.has("fk_claw") and not entries.has("magazine_fk_claw"), "guns, melee, ammo, parts, kits and goggles without hidden aliases or purchase-only weapon"):return
	for key in fk.Catalog.WEAPONS:
		if key=="claw":continue
		var id: String="fk_"+key
		var ammo: String=fk.Catalog.WEAPONS[key].mag
		if not check(entries.has_all([id,ammo]) and entries[id].text==fk.listings[key].title and entries[id].icon_texturerect.texture!=null and entries[ammo].icon_texturerect.texture!=null,"correct gun name, icon and ammo "+key):return
	admin.filter_text.text="Regent"
	admin.filter("Regent")
	await frames(5)
	if not check(entries.fk_regent.visible and entries.magazine_fk_regent.visible and not entries.pm.visible,"native search by gun name"):return
	await shot("freeplay-regent")
	admin.filter("attachment")
	await frames(3)
	if not check(entries.light.visible and entries.wrap.visible and not entries.fk_regent.visible,"search Field Kit parts"):return
	admin.filter_text.text="attachment"
	await shot("freeplay-parts")
	admin.filter_text.text=""
	admin.filter("Field Kit")
	await frames(5)
	await shot("freeplay-grid")
	human.RPC_disarm(uid)
	await frames(12)
	entries.fk_regent.pressed.emit()
	await frames(20)
	var gun = human.armR_manager.attached_item
	if not check(gun is Weapon and gun.id=="fk_regent" and gun.bullets_left==1 and gun.find_attachment("magazine").id=="magazine_fk_regent","left click gives loaded Regent"):return
	var n:=_amount("magazine_fk_regent")
	var right:=InputEventMouseButton.new()
	right.button_index=MOUSE_BUTTON_RIGHT
	right.pressed=true
	entries.fk_regent.gui_input.emit(right)
	await frames(15)
	if not check(_amount("magazine_fk_regent")==n+1,"right click spawns matching ammo"):return
	entries.magazine_fk_regent.pressed.emit()
	await frames(15)
	if not check(_amount("magazine_fk_regent")==n+2,"ammo listing gives a spare"):return
	entries.light.pressed.emit()
	entries.nvg.pressed.emit()
	entries.kit_medic.pressed.emit()
	await frames(18)
	if not check(gun.has_node("FK_light/Light") and fk.night.owners.has(uid) and _amount("fk_hush")==1,"native panel equips light, night vision and full medic kit"):return
	entries.laser.pressed.emit()
	manager.freeplay.RPC_field_spawn(uid,mode.current_round,"claw",false)
	await frames(8)
	check(gun.get_meta("fk_slots",{}).get("Rail")=="light" and _amount("fk_claw")==0,"rail and purchase-only restrictions")
	# The game added two native weapon scenes and magazines in 1.0.7.
	# Exercise both native button callbacks after using the Field Kit rows.
	for id in ["rpk","saiga"]:
		var ammo: String = "magazine_" + id
		if not check(entries.has(id) and not entries.has(ammo),id+" native weapon row with ammo shortcut"):return
		admin.filter_text.text=id
		admin.filter(id)
		await frames(4)
		var button = entries[id]
		if not check(button.visible and button.icon_texturerect.texture!=null,id+" searchable native icon"):return
		var weapons := _amount(id)
		button.pressed.emit()
		await frames(20)
		if not check(_amount(id)==weapons+1,id+" native spawn"):return
		var spares := _amount(ammo)
		button.gui_input.emit(right)
		await frames(20)
		if not check(_amount(ammo)==spares+1,id+" matching native magazine"):return
	admin.toggle(false)
