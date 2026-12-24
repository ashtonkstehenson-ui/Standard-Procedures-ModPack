extends "premium.gd"
## Run as the last autoload with the isolated Field Kit QA profile, FK_OUT
## and -- regent (one offline Street match).
func purchase(_key: String) -> bool:
	var desk = kit.desk
	var budget: int = kit.balance()
	# Keep the real starting budget and clock for the rendered screenshots.
	mode.round_timer.start(60.0)
	if not check(budget >= 230, "enough for Trooper and two magazines"): return false
	await frames(5)
	await shot("briefing")
	await click(desk.tabs["Equipment"])
	await shot("equipment")
	await click(desk.tabs["Kits"])
	await click(desk.cards[2].button)
	await shot("starter")
	await click(desk.more_kits)
	await shot("extra")
	await click(shop.page_buttons["Weapons"])
	await shot("weapons")
	for index in 3: await click(shop.next_page)
	await click(shop._rows[0].button)
	await shot("regent")
	await click(shop._rows[2].button)
	await shot("falcon")
	await click(shop._rows[3].button)
	await shot("premium")
	await click(shop.page_buttons["Night"])
	await shot("night")
	await click(shop.page_buttons["Ammo"])
	if not check(shop._page == "Ammo" and shop._items.is_empty() and not shop.order_button.is_visible_in_tree(), "empty ammo state"): return false
	await shot("empty")
	await click(shop._empty.get_node("StarterKits"))
	if not check(desk.page == "Kits" and desk.selected_id == "kit_trooper" and not shop._blocker.visible, "empty ammo links back to starter kits"): return false
	await click(desk.confirm)
	await frames(15)
	if not check(kit.targets().size() == 1 and kit.balance() == budget - 200, "first paid kit"): return false
	await click(desk.cards[1].button)
	await click(desk.confirm)
	await frames(15)
	if not check(kit.targets().size() == 2 and kit.balance() == budget - 200, "free kit after paid kit"): return false
	if not check(kit.kit_count() == 2 and desk.confirm.disabled, "second free kit locked and count updated"): return false
	await shot("two-kits")
	await click(desk.ammo)
	await frames(3)
	if not check(shop._page == "Ammo" and shop._items.size() == 2, "direct ammo button shows two compatible spares"): return false
	await shot("ammo")
	var id := "magazine_fk_kestrel"
	var cost := 0
	var selected := -1
	for i in shop._items.size():
		if shop._items[i].id == id:
			cost = shop._items[i].price
			selected = i
			await click(shop._rows[i].button)
	if not check(cost > 0 and shop.selected_id == id and not shop.order_button.disabled, "compatible ammo selected"): return false
	for i in 2:
		var before: int = kit.balance()
		await click(shop.order_button)
		await frames(12)
		var found := 0
		for spare in Globals.get_human_by_id(uid).inventory.get_all_items():
			if spare.id == id: found += 1
		if not check(kit.balance() == before - cost and found == i + 2 and shop.selected_id == id, "matching spare %d with one debit" % (i + 1)): return false
	if not check("3 carried" in shop._rows[selected].slot.text, "three spares shown after second order"): return false
	await shot("paid-ammo")
	await click(shop.page_buttons["Sights"])
	await shot("fit")
	var first_gun: String = shop.target_path
	await click(shop.target_next)
	if not check(shop.target_path != first_gun, "fit controls can reach both guns"): return false
	await shot("alternate")
	await click(shop.page_buttons["Handling"])
	await shot("handling")
	await click(shop.page_buttons["Ammo"])
	await funds(cost - 1)
	if not check(shop.order_button.disabled, "no overdraw"): return false
	await shot("short")
	await click(shop._back)
	await click(desk.tabs["Kits"])
	await shot("short-kits")
	await click(desk.done)
	await frames(28)
	return check(not desk.is_visible_in_tree() and desk._stock_tints.is_empty(), "Done closes store and restores original UI")
