extends Node
var file:FileAccess
var mode
var h:Human
var uid:int
var out:String
func frames(n:int):
	for i in n: await get_tree().process_frame
func logit(s):
	file.store_line(str(s))
	file.flush()
func shot(tag:String):
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join(tag+".png"))
func _ready():
	if not OS.get_user_data_dir().ends_with("Field Kit QA"):get_tree().quit(2);return
	out=OS.get_environment("FK_OUT")
	file=FileAccess.open(out.path_join("result.txt"),FileAccess.WRITE)
	get_window().unfocusable=true
	AudioServer.set_bus_mute(0,true)
	await frames(128)
	if Network.lobby_id!=0: get_tree().quit(2);return
	Globals.main.new_player_popup.hide()
	Globals.main.get_node("boot_canvas").end(true)
	await frames(34)
	var host=Globals.main.main_menu.MenuTabContainer.get_tab_control(MainMenu.MENUTAB.HOST)
	host._on_start_offline_button_hold_pressed()
	await frames(60)
	var lobby=Globals.main.lobby_menu
	uid=Network.steam_id
	if not Network.is_offline_lobby or not Network.is_host or Network.lobby_members!=[uid]:get_tree().quit(2);return
	for row in lobby.gamemode_picker_vbox.get_children():
		logit(row.select_button.text)
		if "DEATHMATCH" in row.select_button.text:row.select_button.pressed.emit()
	await frames(5)
	for row in lobby.level_picker_vbox.get_children():
		if row.visible and not row.select_button.disabled and row.level_reference.name=="Street":
			row.select_button.pressed.emit()
	await frames(4)
	logit("Selected "+str(lobby.selected_gamemode.name)+" "+str(lobby.selected_level.name))
	var cache=load(lobby.selected_level.level_path)
	lobby._on_start_button_hold_pressed()
	for i in 1000:
		if is_instance_valid(Globals.gamemode):break
		await frames(1)
	mode=Globals.gamemode
	await frames(75)
	if "police" in OS.get_cmdline_user_args():mode._on_police_join_button_pressed()
	else:mode._on_bandit_join_button_pressed()
	await frames(3)
	mode._on_start_match_button_hold_pressed()
	await frames(6)
	mode._on_skip_button_hold_pressed()
	await frames(118)
	h=Globals.get_human_by_id(uid)
	logit("setup %s menu=%s cash=%s active=%s"%[mode.current_phase,mode.buy_menu.visible,mode.get_player_stat(uid,"cash"),mode.buy_menu_active])
	if mode.current_phase==mode.PHASE.SETUP:mode.round_timer.start(600.0)
	await run()
	logit("FINISHED")
	mode.return_to_lobby()
	await frames(60)
	Network.leave_lobby()
	await frames(25)
	get_tree().quit(1 if errors else 0)
var errors=0
func test(ok:bool,label:String):
	if not ok:errors+=1
	logit(("PASS " if ok else "FAIL ")+label)
var bullets=0
func made(n):
	if n is Bullet:bullets+=1
func pause_input(action):
	Input.action_press(action)
	await frames(3)
	Input.action_release(action)
	await frames(15)
func run():
	var fk=get_node("/root/FieldKit")
	var sh=fk.shop
	var desk=fk.desk
	var key=OS.get_cmdline_user_args()[0]
	var product=fk.listings.get(key,{})
	var kit=product.has("weapon")
	var id=product.get("weapon",key)
	var melee=id in fk.Catalog.MELEE
	var auto=key=="auto"
	test(desk.is_visible_in_tree() and fk.available(),"B shop available")
	var orig=fk.balance()
	if auto:
		id="rook" if h.team==1 else "hush"
	else:
		if product.page=="Starter":
			desk.select("Kits")
			desk.choose(product.index)
			desk.confirm.pressed.emit()
		else:
			sh.open()
			sh.inspect(key)
			await frames(7)
			test(not sh.order_button.disabled and sh.selected_id==key,"selectable in armory")
			sh.order_button.pressed.emit()
		await frames(24)
		test(fk.balance()==orig-product.price,"exact cost")
		test(fk.reason(key,"")!="","repeat purchase blocked")
		if kit:
			test(uid in mode.distributed_kit_player_ids,"no extra default")
			test(fk.reason("kit_patrol","")=="Kit already taken","no second kit")
		sh.close()
	await pause_input("show_buy_menu")
	mode._on_skip_button_hold_pressed()
	await frames(104)
	test(mode.current_phase==mode.PHASE.INGAME and not fk.available(),"live purchase lock")
	var w=null
	var spare=null
	var stored=h.inventory.get_all_items()
	for item in stored:
		if item.get_meta("fk_model","")==id:w=item
		if not melee and item.id==fk.Catalog.WEAPONS[id].mag:spare=item
	logit("INVENTORY "+str(stored.map(func(n):return n.id)))
	if not test_weapon(w,id):return
	var slots=w.get_meta("fk_slots",{})
	if auto:test(slots.get("Grip")=="wrap","auto-kit grip fitted")
	if kit:
		for part in product.parts:test(part in slots.values(),"kit part "+part)
		for k in product.supplies:test(stored.any(func(n):return n.id==k or n.id=="fk_"+k),"kit item "+k)
	test(h.inventory.find_inventory_item(w).item_icon_sprite.texture==fk.icon(id),"custom icon")
	for arm in [h.armR_manager,h.armL_manager]:
		if arm.attached_item:arm.attached_item.RPC_detach(uid)
	w.RPC_detach(uid)
	await frames(5)
	h.RPC_equip_item(uid,-1,str(w.get_path()))
	await frames(62)
	test(w.anchor_master==h.armR_manager and w.visible,"usable right hand")
	if melee:
		test(w is Melee and w.hurtcast!=null and not w.hurtcast.shape==null,"native melee hit shape")
		test(is_equal_approx(w.damage, fk.Catalog.MELEE[id].damage) and is_equal_approx(w.knockback, fk.Catalog.MELEE[id].knockback),"damage and knockback")
		w.held_direction=Vector2(0.85,0.5)
		w.linear_velocity=Vector3(-5,0,2)
		w._physics_process(1.0/60)
		test(w.hurtcast.enabled and w.is_swinging,"melee swing activates hit detection")
		w.interupt_swing()
		test(w.is_resting,"impact cooldown")
		await frames(44)
		test(not w.is_resting,"swing recovered")
	else:
		if not is_instance_valid(spare):
			test(false,"spare ammunition missing")
			return
		var internal=id in fk.INTERNAL
		var mag=w.find_attachment("magazine")
		var drum=id in ["warden","atlas"]
		test(w.bullets_left==w.max_bullets,"gun loaded")
		test(spare.bullets_left==spare.max_bullets,"spare full")
		if not internal:
			test(mag!=null and mag.bullets_left==mag.max_bullets-1,"chambered from magazine")
		get_tree().node_added.connect(made)
		await pause_input("increment_movement_mode")
		await frames(60)
		await shot("aim")
		if id=="pike":test(w.zoom_point!=null and h.player.camera.fov<56.0,"scoped aim")
		if slots.has("Optic"):test(w.get_node("Fittings").optic.visible,"aim reticle")
		var cfg=fk.Catalog.WEAPONS[id]
		if cfg.auto:w.hold_primary_action.emit(h.armR_manager,h.armL_manager)
		else:w.do_primary_action.emit(h.armR_manager,h.armL_manager)
		await frames(38)
		logit("PROJECTILES %d expected %d"%[bullets,w.bullets_per_shot])
		test(bullets==w.bullets_per_shot,"bullet or pellet count")
		await pause_input("decrement_movement_mode")
		if internal:
			test(w.bullets_left==w.max_bullets-1,"internal chamber spent")
			w.do_secondary_action.emit(h.armR_manager,h.armL_manager)
			await frames(115)
			if id=="sable":test(w.open and w.get_clear_chamber()!=null,"breach opens")
			else:test(w.is_chambered_shell_active,"cycled action")
		else:
			test(mag.bullets_left==mag.max_bullets-2 and w.bullets_left==1,"auto cycle")
			if drum:
				w.mount_item.emit(h.armR_manager,h.armL_manager)
				await frames(100)
				test(w.is_cover_raised and w.get_node("FieldKitModel/FeedCover").rotation.x< -0.5,"drum cover opens")
			w.mount_item.emit(h.armR_manager,h.armL_manager)
			await frames(114)
			test(mag.anchor_master==h.armL_manager,"magazine removed")
			if h.armL_manager.attached_item:h.armL_manager.attached_item.RPC_detach(uid)
			await frames(10)
		spare.RPC_detach(uid)
		await frames(8)
		h.RPC_equip_item(uid,-1,str(spare.get_path()))
		await frames(42)
		w.mount_item.emit(h.armR_manager,h.armL_manager)
		await frames(106)
		if internal:
			test(w.bullets_left==w.max_bullets and spare.bullets_left==spare.max_bullets-1,"refilled internal magazine")
			if id=="sable":
				w.do_secondary_action.emit(h.armR_manager,h.armL_manager)
				await frames(95)
				test(not w.open,"breech closed")
		else:
			test(w.find_attachment("magazine")==spare,"spare inserted")
			if drum:
				w.mount_item.emit(h.armR_manager,h.armL_manager)
				await frames(103)
				test(w.is_locked_in and not w.is_cover_raised,"cover locked")
	logit("RESULT "+key+" errors="+str(errors))

func test_weapon(w,id):
	var ok=is_instance_valid(w) and w.has_node("FieldKitModel/Body")
	test(ok,"spawn and model "+id)
	return ok
