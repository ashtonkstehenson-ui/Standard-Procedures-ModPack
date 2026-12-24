extends Node
## Last autoload in an isolated Field Kit QA copy. FK_OUT must already exist.
## Choose one premium weapon after -- or run all four in fresh matches.
const PREMIUM := ["regent", "vector", "falcon", "claw"]
const STARTERS := ["kit_patrol", "kit_medic", "kit_trooper", "kit_ranger"]
const KITS := ["kit_flanker", "kit_controller", "kit_defender", "kit_breacher", "kit_scout", "kit_sniper"]
var output: String
var report: FileAccess
var receipts := []
var uid: int
var lobby
var mode
var kit
var shop

func frames(count: int):
	for i in count:
		await get_tree().process_frame

func log_line(message: String):
	print("PREMIUM ", message)
	report.store_line(message)
	report.flush()

func check(ok: bool, message: String) -> bool:
	log_line(("PASS " if ok else "FAIL ") + message)
	return ok

func shot(tag: String):
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(output.path_join(tag + ".png"))

func _ready():
	var args := OS.get_cmdline_user_args()
	output = OS.get_environment("FK_OUT")
	if OS.get_user_data_dir().get_file() != "Field Kit QA" or output.is_empty() or args.size() > 1 or (args.size() and args[0] not in PREMIUM):
		get_tree().quit(2)
		return
	report = FileAccess.open(output.path_join("result.txt"), FileAccess.WRITE)
	if not report:
		get_tree().quit(2)
		return
	get_window().unfocusable = true
	AudioServer.set_bus_mute(0, true)
	await frames(128)
	if not check(Network.lobby_id == 0, "fresh menu"):
		get_tree().quit(2)
		return
	Globals.main.new_player_popup.hide()
	Globals.main.get_node("boot_canvas").end(true)
	await frames(36)
	var host = Globals.main.main_menu.MenuTabContainer.get_tab_control(MainMenu.MENUTAB.HOST)
	host._on_start_offline_button_hold_pressed()
	await frames(60)
	uid = Network.steam_id
	lobby = Globals.main.lobby_menu
	if not check(Network.is_host and Network.is_offline_lobby and Network.lobby_members == [uid] and lobby.visible, "solo offline host"):
		get_tree().quit(2)
		return
	kit = get_node("/root/FieldKit")
	kit.receipt.connect(func(message, ok): receipts.append([message, ok]))
	var keys: Array = PREMIUM if args.is_empty() else [args[0]]
	var completed := 0
	for key in keys:
		log_line("BEGIN " + key)
		var passed: bool = await start_match() and await purchase(key)
		if is_instance_valid(mode):
			mode.return_to_lobby()
			await frames(75)
		if not passed or not check(lobby.visible and not is_instance_valid(mode), "clean lobby"): break
		completed += 1
	Network.leave_lobby()
	await frames(25)
	var success := completed == keys.size()
	log_line("RESULT complete" if success else "RESULT failed")
	report.close()
	get_tree().quit(0 if success else 1)

func start_match() -> bool:
	for row in lobby.gamemode_picker_vbox.get_children():
		if "DEATHMATCH" in row.select_button.text:
			row.select_button.pressed.emit()
	await frames(5)
	for row in lobby.level_picker_vbox.get_children():
		if row.visible and not row.select_button.disabled and row.level_reference.name == "Street":
			row.select_button.pressed.emit()
	await frames(5)
	if not check("DEATHMATCH" in lobby.selected_gamemode.name and lobby.selected_level.name == "Street", "Street deathmatch"): return false
	var _cached = load(lobby.selected_level.level_path)
	lobby._on_start_button_hold_pressed()
	for i in 1200:
		if is_instance_valid(Globals.gamemode): break
		await frames(1)
	mode = Globals.gamemode
	await frames(75)
	if not check(is_instance_valid(mode), "level started"): return false
	mode._on_bandit_join_button_pressed()
	await frames(4)
	mode._on_start_match_button_hold_pressed()
	await frames(7)
	mode._on_skip_button_hold_pressed()
	await frames(118)
	if not check(mode.current_phase == mode.PHASE.SETUP and kit.available() and kit.desk.is_visible_in_tree() and kit.targets().is_empty() and kit.chosen.is_empty() and kit.purchases.is_empty(), "fresh buying period"): return false
	mode.round_timer.start(600.0)
	shop = kit.shop
	receipts.clear()
	return true

func click(button: Button):
	var p := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.global_position = p
	get_viewport().push_input(motion, true)
	await frames(2)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = p
		event.global_position = p
		get_viewport().push_input(event, true)
		await frames(3)

func visible_ids() -> Array:
	var ids := []
	for row in shop._rows:
		if row.button.is_visible_in_tree():
			for item in kit.stock():
				if item.page == shop._page and item.title == row.title.text:
					ids.append(item.id)
	return ids

func open_catalog(key: String) -> bool:
	var desk = kit.desk
	await click(desk.tabs["Kits"])
	for i in STARTERS.size():
		var card = desk.cards[i]
		var data = kit.listings[STARTERS[i]]
		if not check(card.button.is_visible_in_tree() and card.title.text == data.title and data.price == [0, 0, 200, 225][i], "starter " + data.title): return false
	await click(desk.armory)
	await click(shop.page_buttons["Kits"])
	if not check(visible_ids() == KITS, "six original armory kits"): return false
	await click(shop.page_buttons["Weapons"])
	var seen := []
	for i in 4:
		if i > 0: await click(shop.next_page)
		var ids := visible_ids()
		var label: String = shop._page_count.text.replace(" ", "")
		if not check(ids.size() == [6, 6, 2, 4][i] and ("%d/4" % (i+1)) in label and shop.previous_page.disabled == (i == 0) and shop.next_page.disabled == (i == 3), "page %d %s" % [i+1, ids]): return false
		seen.append_array(ids)
		if i == 3:
			if not check(PREMIUM.all(func(id): return id in ids), "premium page"): return false
			await click(shop._rows[ids.find(key)].button)
	for id in kit.Catalog.WEAPONS.keys() + kit.Catalog.MELEE.keys():
		if not check(seen.count(id) == 1, "listed once " + id): return false
	return check(shop.selected_id == key and shop._preview.visible and is_instance_valid(shop._model) and shop._title.text == kit.listings[key].title, "premium 3D preview " + key)

func funds(amount: int):
	# Set only the offline host's fixture balance. The shop computes all debits.
	mode.set_player_stat(uid, "cash", amount)
	shop.refresh()
	await frames(3)

func expect_receipt(message: String, ok: bool) -> bool:
	var matched: bool = receipts == [[message, ok]] and not kit.pending
	var actual := str(receipts)
	receipts.clear()
	return check(matched, "expected %s, received %s" % [message, actual])

func host_denies(id: String, reason: String) -> bool:
	# Simulate a request already in flight when the client's offer expired.
	# The solo host must revalidate it even when the button is disabled.
	var before: int = kit.balance()
	var items: Array = Globals.get_human_by_id(uid).inventory.get_all_items().duplicate()
	kit.pending = true
	kit.pending_at = Time.get_ticks_msec()
	kit.order_serial += 1
	Network.send(1, kit, "RPC_fk_order", [id, "", mode.current_round, kit.order_serial])
	await frames(10)
	return expect_receipt(reason, false) and check(kit.balance() == before and Globals.get_human_by_id(uid).inventory.get_all_items() == items, "denial kept funds and inventory")

func purchase(key: String) -> bool:
	if not await open_catalog(key): return false
	await shot(key + "-starting")
	var row: Dictionary = kit.listings[key]
	var other: String = PREMIUM[(PREMIUM.find(key) + 1) % PREMIUM.size()]
	var spec: Dictionary = kit.Catalog.WEAPONS[key]
	var budget: int = row.price + kit.listings[other].price + kit.listings.dot.price
	await funds(row.price - 1)
	if not check(row.price > 0 and shop.order_button.disabled and shop._notice.text == "Insufficient funds", "disabled one short of price %d" % row.price): return false
	await shot(key + "-short")
	if not await host_denies(key, "Insufficient funds"): return false
	await funds(budget)
	if not check(not shop.order_button.disabled and shop.selected_id == key and kit.purchases.is_empty(), "funded order available"): return false
	await shot(key + "-page4")
	await click(shop.order_button)
	await frames(20)
	if not expect_receipt(row.title + " issued", true): return false
	if not check(kit.balance() == budget - row.price and kit.purchases.get(uid) == key and kit.targets().size() == 1, "exact debit and one weapon"): return false
	var gun := get_node(kit.targets()[0].path) as Weapon
	if not check(gun and gun.id == "fk_" + key and gun.get_meta("fk_model", "") == key and gun.has_node("FieldKitModel/Body") and gun.get("automatic") == spec.auto, "purchased model and trigger"): return false
	var mag: Item = gun.find_attachment("magazine")
	if not check(mag and mag.id == "magazine_fk_" + key and mag.id == spec.mag and mag.max_bullets == spec.rounds and mag.anchor_master == gun and mag.bullets_left == mag.max_bullets - 1 and gun.bullets_left == 1, "matching full magazine including chamber"): return false
	var inventory = Globals.get_human_by_id(uid).inventory
	var spare := 0
	for item in inventory.get_all_items():
		if item != mag and item.id == spec.mag and item.bullets_left == spec.rounds and item.max_bullets == spec.rounds: spare += 1
	if not check(spare == 1 and inventory.find_inventory_item(gun).item_icon_sprite.texture == kit.icon(key), "one full spare and inventory icon"): return false
	shop.inspect(other)
	if not check(shop.order_button.disabled and shop._notice.text == "One firearm per round" and kit.balance() >= kit.listings[other].price, "second affordable gun blocked"): return false
	if not await host_denies(other, "One firearm per round"): return false
	await click(shop.page_buttons["Sights"])
	await click(shop._rows[0].button)
	if not check(shop.selected_id == "dot" and shop.target_path == str(gun.get_path()) and not shop.order_button.disabled, "reflex sight fits purchased gun"): return false
	var spread := gun.bullet_spread
	await click(shop.order_button)
	await frames(10)
	if not expect_receipt(kit.listings.dot.title + " fitted", true): return false
	if not check(gun.has_node("FK_dot") and gun.get_meta("fk_slots", {}).get("Optic") == "dot" and gun.bullet_spread < spread and shop.order_button.disabled and kit.balance() == budget - row.price - kit.listings.dot.price, "paid optic fitted once and reduced spread"): return false
	await shot(key + "-optic")
	await click(shop._back)
	await click(kit.desk.tabs["Kits"])
	await click(kit.desk.cards[0].button)
	var before: int = kit.balance()
	await click(kit.desk.confirm)
	await frames(18)
	if not expect_receipt(kit.listings.kit_patrol.title + " issued", true): return false
	return check(kit.balance() == before and kit.chosen.get(uid) == "kit_patrol" and kit.purchases.get(uid) == key and kit.targets().size() == 2 and kit.reason("kit_medic", "") == "Free kit already taken", "free Patrol still works with one paid firearm")
