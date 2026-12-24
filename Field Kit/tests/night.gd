extends "../../Game Modes/tests/modes.gd"
## Last autoload, SP Pack Lab, MP_RESULTS and --fixed-fps 60. Use -- day
## to verify the same purchases and controls under normal level lighting.
var uid: int
var fk
var gun: Weapon
var fit
var goggles: Node3D
var player: Player
var receipts := []

func _tap(key: int):
	for state in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = state
		get_viewport().push_input(event, true)
		await frames(2)
	await frames(10)

func run_matches():
	uid = Network.steam_id
	if not check(Network.is_host and Network.is_offline_lobby and Network.lobby_members == [uid], "solo offline host"): return
	var rules = get_node("/root/GameModes")
	var dark := not args.has("day")
	fk = get_node("/root/FieldKit")
	fk.receipt.connect(func(message, ok): receipts.append([message, ok]))
	var caption := "BANK RAID" if args.has("bank") else ("CASH RUN" if args.has("cash") else "DEFUSAL")
	var selected_map := "Sperm Bank" if args.has("bank") else ("Mountainside" if args.has("cash") else "Street")
	if not await choose_mode(caption): return
	if args.has("ui"):
		var editor = rules.editor
		editor.trigger.pressed.emit()
		await frames(3)
		editor._tab(true)
		await frames(3)
		if not check(editor.fields.has("night") and not editor.draft.night, "default map light in Player Rules"): return
		editor.fields.night.pressed.emit()
		await frames(5)
		await shot("night-rules")
		editor.apply_btn.pressed.emit()
	else: rules.set_rules(caption, {"night":dark})
	for row in lobby.level_picker_vbox.get_children():
		if row.visible and not row.select_button.disabled and row.level_reference.name == selected_map:
			await load_mode(row, caption)
			break
	if failed or not check(is_instance_valid(mode) and rules.match_rules(mode).get("night") == dark, selected_map + " lighting option " + str(dark)): return
	await _buy()
	if not failed: await _field()
	if not failed and args.has("reset") and caption=="DEFUSAL":
		mode.round_timer.start(0.6)
		await next_round()
		mode._on_bandit_join_button_pressed()
		await frames(4)
		mode._on_start_match_button_hold_pressed()
		await frames(7)
		mode._on_skip_button_hold_pressed()
		await frames(90)
		var kept := not args.has("death") and not args.has("defender")
		check(fk.available() and not fk.night.active and not is_instance_valid(goggles) and fk.night.aiming.is_empty(),"fresh round resets night view and old models")
		if kept:
			check(fk.night.owners.get(uid)==false and fk.reason("nvg","")=="Already equipped","survivor keeps one folded pair")
		else:
			check(fk.night.owners.is_empty() and fk.reason("nvg","")=="","death or team change allows repurchase")
	if is_instance_valid(mode):
		mode.return_to_lobby()
		await frames(80)
	check(lobby.visible and not is_instance_valid(mode) and not is_instance_valid(goggles) and not fk.night.active and fk.night.owners.is_empty(), "lobby reset clears goggles, filter and owners")

func _buy():
	if args.has("defender"): mode._on_police_join_button_pressed()
	else: mode._on_bandit_join_button_pressed()
	await frames(4)
	mode._on_start_match_button_hold_pressed()
	await frames(7)
	mode._on_skip_button_hold_pressed()
	await frames(110)
	if not check(mode.current_phase == mode.PHASE.SETUP and fk.available() and fk.desk.is_visible_in_tree() and fk.targets().is_empty(), "fresh Field Kit shop"): return
	human = Globals.get_human_by_id(uid)
	player = Globals.get_player_by_id(uid)
	if not check(is_instance_valid(human) and human.id == uid and player.avatar == human and fk.night.owners.is_empty(), "local avatar starts without goggles"): return
	var cash: int = fk.balance()
	if not check(cash >= 125 and fk.listings.nvg.price == 125 and fk.listings.light.price == 20, "goggles and light prices"): return
	fk.desk.armory.pressed.emit()
	await frames(4)
	var shop = fk.shop
	shop._select_page("Night")
	shop.inspect("nvg")
	await frames(12)
	if not check(shop._blocker.is_visible_in_tree() and shop._page == "Night" and shop.selected_id == "nvg" and is_instance_valid(shop._model) and not shop.order_button.disabled and shop._path() == "", "goggles offered and modeled before choosing a gun"): return
	await shot("night-shop")
	shop.inspect("light")
	await frames(3)
	if not check(shop._page == "Night" and shop.selected_id == "light" and shop.order_button.disabled, "light requires a firearm"): return
	shop.inspect("nvg")
	shop.order_button.pressed.emit()
	await frames(12)
	if not check(receipts.size() == 1 and receipts[0][1] and fk.balance() == cash - 125 and not fk.pending and fk.night.owners.get(uid) == false, "host issued folded goggles once for 125 P"): return
	if not check(fk.reason("nvg","") == "Already equipped", "duplicate reason"): return
	fk.order("nvg","")
	await frames(5)
	if not check(receipts.size() == 2 and not receipts[1][1] and fk.balance() == cash - 125 and fk.night.owners.size() == 1, "duplicate refused with no charge"): return
	await _tap(KEY_N)
	if not check(not fk.night.active and not fk.night.owners[uid], "shop blocks night vision hotkey"): return
	shop.close()
	var kit := "kit_patrol" if args.has("paid") else "kit_medic"
	fk.order(kit, "")
	await frames(20)
	if not check(receipts.size() == 3 and receipts[2][1] and fk.chosen.get(uid) == kit and fk.targets().size() == 1 and fk.balance() == cash - 125, "starter kit after buying goggles"): return
	gun = get_node(fk.targets()[0].path) as Weapon
	if args.has("paid"):
		fk.desk.armory.pressed.emit()
		await frames(5)
		shop._select_page("Night")
		shop.inspect("light")
		await frames(9)
		if not check(shop._target_control.visible and shop._path()==str(gun.get_path()) and not shop.order_button.disabled, "Night targets the held kit"): return
		await shot("night-shop-light")
		shop.order_button.pressed.emit()
		await frames(12)
		if not check(receipts.size()==4 and receipts[3][1] and fk.balance()==cash-145 and fk.reason("laser",shop._path())=="Rail occupied", "paid flashlight and rail exclusion"):return
		shop.inspect("nvg")
		if not check(shop._path()=="" and not shop._target_control.visible and shop.order_button.disabled,"wearable needs no target and blocks double buy"):return
		shop.close()
	if not check(is_instance_valid(gun) and gun.id == ("fk_rook" if args.has("paid") else "fk_hush") and gun.has_node("FK_light/Light") and gun.has_node("Fittings"), "pistol with physical flashlight"):return
	fit = gun.get_node("Fittings")
	if not check(fit.light_mode == 0 and fit.lamp is SpotLight3D and fit.lamp == gun.get_node("FK_light/Light") and not fit.lamp.visible, "stowed Auto light stays off"):return
	await _tap(KEY_L)
	if not check(fit.light_mode == 0 and not fit.lamp.visible, "no activation from shop or holster"):return

func _field():
	mode._on_skip_button_hold_pressed()
	await frames(105)
	if not check(mode.current_phase == mode.PHASE.INGAME and human.alive and human.is_grounded and player.avatar == human and not player.buy_menu_active, "match live with purchased equipment"): return
	goggles = human.head.get_node_or_null("FK_NVG") as Node3D
	if not check(is_instance_valid(goggles) and goggles.has_node("Optics") and goggles.find_children("*","CollisionObject3D",true,false).is_empty() and goggles.find_children("*","CollisionShape3D",true,false).is_empty(), "head-mounted goggles without hitboxes"):return
	var optics := goggles.get_node("Optics") as Node3D
	var folded := optics.transform
	# The kit arrives stowed. Use the game's native hand path for the gun.
	if not gun.anchor_master is Arm:
		gun.RPC_detach(uid)
		await frames(5)
		human.RPC_equip_item(uid,-1,str(gun.get_path()))
	player.input_movement_state = 1
	await frames(65)
	if not check(gun.anchor_master is Arm and gun.is_attached and not fit.lamp.visible and fit.light_mode == 0, "held Auto light off below aim"):return
	player.comms_center.set_textchat_active(true)
	await frames(3)
	await _tap(KEY_N)
	await _tap(KEY_L)
	var untouched: bool = player.comms_center.is_typing and not fk.night.active and not fk.night.owners[uid] and fit.light_mode == 0
	player.comms_center.set_textchat_active(false)
	await frames(5)
	if not check(untouched,"chat consumes keystrokes without toggling gear"): return
	await _tap(KEY_L)
	if not check(fit.light_mode == 1 and fit.lamp.is_visible_in_tree(), "L forces light on below aim"):return
	fk.night.RPC_lamp(uid+10,mode.current_round,str(gun.name),2,uid)
	fk.night.RPC_lamp(uid,mode.current_round-1,str(gun.name),2,uid)
	if not check(fit.light_mode == 1, "light ignores wrong host and stale round"):return
	if not check(fk.night._note.is_visible_in_tree() and fk.night._note.text.ends_with("ON"),"visible flashlight status"):return
	await _tap(KEY_L)
	player.input_movement_state = 2
	await frames(85)
	if not check(fit.light_mode == 2 and not fit.lamp.visible and human.input_movement_state == 2 and not fk.night.active, "L forces light off even when aiming"):return
	await shot("night-off")
	await _tap(KEY_L)
	if not check(fit.light_mode == 0 and fit.lamp.is_visible_in_tree() and fk.night.aiming.has(uid), "Auto illuminates and broadcasts aim"): return
	fk.night.RPC_auto_aim(uid+10,mode.current_round,uid,false)
	fk.night.RPC_auto_aim(uid,mode.current_round-1,uid,false)
	if not check(fk.night.aiming.has(uid),"Auto ignores wrong host and stale round"):return
	await _tap(KEY_L)
	if not check(not fk.night.aiming.has(uid),"manual mode clears synchronized aim"):return
	if not check(fit.light_mode == 1 and fit.lamp.visible and fit.lamp.light_energy > 0 and fit.lamp.spot_range > 0 and fit.lamp.shadow_enabled, "working spotlight with shadows"):return
	await shot("night-light")
	await _tap(KEY_L)
	await _tap(KEY_N)
	if not check(fk.night._note.is_visible_in_tree() and fk.night._note.text.ends_with("ON"),"visible night vision status"):return
	await frames(16)
	if not check(fk.night.owners.get(uid) == true and fk.night.active and not fit.lamp.visible and not optics.transform.is_equal_approx(folded), "N lowers goggles and activates vision without light"):return
	await shot("night-nvg")
	await _tap(KEY_N)
	await frames(16)
	if not check(not fk.night.active and not fk.night.owners[uid] and optics.transform.is_equal_approx(folded),"N raises goggles and restores normal view"):return
	await _tap(KEY_L)
	await _tap(KEY_L)
	if not check(fit.light_mode == 1 and fit.lamp.visible,"lamp on before drop"):return
	Network.send(0,gun,"RPC_detach")
	await frames(8)
	if not check(not gun.is_attached and not fit.lamp.visible, "dropped gun switches off"):return
	await _tap(KEY_N)
	if not check(fk.night.active, "active goggles without a held gun"):return
	fk.night.RPC_goggles(uid+10,mode.current_round,uid,false)
	fk.night.RPC_goggles(uid,mode.current_round-1,uid,false)
	if not check(fk.night.owners.get(uid),"goggles ignore wrong host and stale round"):return
	if args.has("death"):
		human.RPC_kill(uid)
		await frames(15)
		check(not fk.night.active and not is_instance_valid(goggles),"death removes goggles and view")
