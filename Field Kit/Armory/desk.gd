extends Control
# The stock scene still owns the round, loadouts, equipment and B toggle.
const Paper = preload("shop.gd")
const PAGES := ["Briefing", "Kits", "Equipment"]
const INK := Paper.INK
const RED := Paper.RED
const CARD := Paper.CARD
const RULE := Paper.RULE
const FADED := Paper.FADED
const WHITE := Paper.WHITE
const SHEET := Paper.SHEET
const PER_PAGE := 8

var manager
var _ui
var _menu
var _mode
var page := "Briefing"
var tabs := {}
var armory: Button
var ammo: Button
var _kit_counter: Label
var more_kits: Button
var done: Button
var confirm: Button
var cards: Array = []
var equipment: Array = []
var selected_id := ""
var _veil: ColorRect
var _stock_tints := {}
var _saved: Control
var _sheet: Control
var _wallet: Label
var _message: Label
var _sections := {}
var _brief_title: Label
var _scenario: Label
var _objectives: Label
var _stamp: TextureRect
var _team: Label
var _kit_title: Label
var _kit_desc: Label
var _kit_gear: Label
var _catalog: Array = []
var _gear_desc: Label
var _gear_page := 0
var _gear_index: Label
var _older: Button
var _newer: Button
var _waiting := false
var _last_round := -1
var _queued := false

func setup(controller: Node, menu: Control) -> void:
	manager = controller
	_menu = menu
	_mode = manager.mode
	_ui = manager.shop
	hide()
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil = _ui._rect(self, Rect2(), Color("08131bbb"))
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	_veil.mouse_force_pass_scroll_events = false
	_sheet = Control.new()
	_ui._place(_veil, _sheet, Rect2(Vector2.ZERO, SHEET))
	_build()
	_build_briefing()
	_build_kits()
	_build_gear()
	resized.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	_menu.visibility_changed.connect(_queue_update)
	_mode.phase_started.connect(_phase)
	_mode.equipment_listing_flowbox.child_order_changed.connect(_queue_update)
	_menu.briefing_description_vbox.child_order_changed.connect(_queue_update)
	manager.receipt.connect(_receipt)
	_ui.open_button.visibility_changed.connect(_keep_one_entry)
	_ui._blocker.visibility_changed.connect(_queue_update)
	_saved = menu.get_node_or_null("equipment_selection_panel/saved_equipment_popup")
	if not _saved:
		_saved = menu.get_node_or_null("saved_equipment_popup")
	if _saved:
		_saved.visibility_changed.connect(_queue_update)
	visibility_changed.connect(_sync_stock)
	_keep_one_entry()
	_layout()
	_queue_update()

func _keep_one_entry() -> void:
	if _ui.open_button.visible:
		_ui.open_button.hide()

func _phase(_previous: int) -> void:
	_queue_update()

func _queue_update() -> void:
	if not _queued and is_inside_tree():
		_queued = true
		refresh.call_deferred()

func _layout() -> void:
	if not is_inside_tree() or not is_instance_valid(_sheet):
		return
	var bounds := get_global_transform_with_canvas().affine_inverse() * get_viewport().get_visible_rect()
	_veil.position = bounds.position
	_veil.size = bounds.size
	_ui.place_sheet(_sheet, bounds)

# The original menu spans a different aspect ratio and several labels can
# extend past it. Leave the game in control of panel visibility and restore
# its exact tints for saved equipment, briefing-only and other native views.
func _sync_stock() -> void:
	if is_visible_in_tree():
		for key in ["buy_menu_background", "dummy_panel", "briefing_panel", "kit_selection_panel", "equipment_selection_panel", "continue_button", "back_button"]:
			var node: CanvasItem = _menu.get_node_or_null(key)
			if node and not _stock_tints.has(node):
				_stock_tints[node] = node.modulate
				node.modulate.a = 0.0
	else:
		for node in _stock_tints:
			if is_instance_valid(node):
				node.modulate = _stock_tints[node]
		_stock_tints.clear()

func _picture(parent: Node, area: Rect2) -> TextureRect:
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_ui._place(parent, image, area)
	return image

func _paragraph(parent: Node, area: Rect2, px: int) -> Label:
	var label: Label = _ui._label(parent, area, "", px)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	return label

func _build() -> void:
	_wallet = _ui.frame(_sheet, "Round setup")
	for i in PAGES.size():
		var key: String = PAGES[i]
		tabs[key] = _ui._button(_sheet, key, key, Rect2(20 + i * 198, 64, 198, 54), select.bind(key), 21)
		var section := Control.new()
		section.name = key + "Body"
		_ui._place(_sheet, section, Rect2(Vector2.ZERO, SHEET))
		_sections[key] = section
	armory = _ui._button(_sheet, "Armory", "Armory  ›", Rect2(929, 64, 211, 54), _open_armory, 21)
	ammo = _ui._button(_sheet, "Ammo", "Ammo  ›", Rect2(732, 64, 197, 54), _open_ammo, 21)
	_ui._style(armory, Paper.PANEL, Paper.HOVER, WHITE)
	_ui._style(ammo, Paper.PANEL, Paper.HOVER, Paper.GOLD)
	_ui._rect(_sheet, Rect2(728, 76, 2, 30), Color("617a86"))
	done = _ui._button(_sheet, "Done", "DONE", Rect2(24, 562, 190, 52), _done, 20)
	_ui._style(done, Paper.PANEL, Paper.HOVER, WHITE, RULE)
	_message = _paragraph(_sheet, Rect2(230, 554, 575, 66), 20)
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	confirm = _ui._button(_sheet, "Confirm", "Choose kit  ›", Rect2(825, 562, 311, 52), _confirm, 22)
	_ui.checkout(confirm)

func _build_briefing() -> void:
	var body: Control = _sections.Briefing
	_ui._rect(body, Rect2(24, 132, 353, 404), CARD)
	_stamp = _picture(body, Rect2(55, 163, 295, 280))
	_ui._rect(body, Rect2(55, 450, 295, 1), Color("718190"))
	_team = _ui._label(body, Rect2(45, 459, 315, 54), "", 28, Paper.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	_brief_title = _ui._label(body, Rect2(409, 151, 721, 40), "", 23, FADED, true)
	_scenario = _ui._label(body, Rect2(407, 192, 723, 69), "", 46, INK, true)
	_ui._rect(body, Rect2(409, 273, 719, 1), RULE)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_ui._place(body, scroll, Rect2(409, 293, 721, 240))
	scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	_objectives = _paragraph(scroll, Rect2(0, 0, 696, 215), 24)
	_objectives.clip_text = false
	_objectives.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_objectives.add_theme_constant_override("line_spacing", 6)

func _build_kits() -> void:
	var body: Control = _sections.Kits
	_ui._label(body, Rect2(24, 126, 644, 42), "One free kit per round. Buy extra kits with your balance.", 20, INK)
	_kit_counter = _ui._label(body, Rect2(675, 126, 235, 42), "", 19, FADED, true, HORIZONTAL_ALIGNMENT_RIGHT)
	more_kits = _ui._button(body, "MoreKits", "More kits  ›", Rect2(930, 126, 206, 42), _open_kits, 19)
	for i in 4:
		var tile: Button = _ui._button(body, "Kit%d" % (i + 1), "", Rect2(24 + 280 * i, 178, 272, 203), choose.bind(i))
		var stripe: ColorRect = _ui._rect(tile, Rect2(0, 0, 272, 5), Paper.GOLD)
		var title: Label = _ui._label(tile, Rect2(15, 6, 242, 40), "", 24, INK, true)
		_ui._rect(tile, Rect2(10, 48, 252, 104), Paper.PLATE)
		var icon := _picture(tile, Rect2(21, 52, 230, 96))
		var slot: Label = _ui._label(tile, Rect2(15, 153, 142, 49), "", 20, FADED)
		var price: Label = _ui._label(tile, Rect2(157, 153, 100, 49), "", 22, INK, true, HORIZONTAL_ALIGNMENT_RIGHT)
		cards.append({"button":tile, "stripe":stripe, "title":title, "icon":icon, "slot":slot, "price":price})
	_ui._rect(body, Rect2(24, 392, 1112, 145), CARD)
	_kit_title = _ui._label(body, Rect2(42, 396, 330, 44), "", 26, INK, true)
	_kit_gear = _ui._label(body, Rect2(378, 396, 740, 44), "", 20, FADED, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_ui._rect(body, Rect2(42, 443, 1076, 1), RULE)
	_kit_desc = _paragraph(body, Rect2(42, 455, 1076, 76), 21)

func _build_gear() -> void:
	var body: Control = _sections.Equipment
	for i in PER_PAGE:
		var tile: Button = _ui._button(body, "Equipment%d" % (i + 1), "", Rect2(24 + 280 * (i % 4), 132 + 150 * floori(i / 4.0), 272, 142), _purchase.bind(i))
		_ui._style(tile, CARD, Paper.HOVER, INK)
		tile.mouse_entered.connect(_describe.bind(i))
		var title: Label = _ui._label(tile, Rect2(13, 3, 244, 32), "", 21, INK, true)
		_ui._rect(tile, Rect2(10, 34, 252, 65), Paper.PLATE)
		var icon := _picture(tile, Rect2(19, 37, 232, 59))
		var count: Label = _ui._label(tile, Rect2(13, 104, 125, 32), "", 18, FADED, true)
		var price: Label = _ui._label(tile, Rect2(139, 104, 117, 32), "", 21, INK, true, HORIZONTAL_ALIGNMENT_RIGHT)
		equipment.append({"button":tile, "title":title, "icon":icon, "count":count, "price":price, "source":null})
	_ui._rect(body, Rect2(24, 434, 1112, 103), CARD)
	_gear_desc = _paragraph(body, Rect2(42, 441, 1076, 89), 20)
	_older = _ui._button(body, "Previous", "<", Rect2(905, 565, 50, 48), _turn.bind(-1), 22)
	_gear_index = _ui._label(body, Rect2(957, 565, 122, 48), "", 20, WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
	_newer = _ui._button(body, "Next", ">", Rect2(1082, 565, 50, 48), _turn.bind(1), 22)

func refresh() -> void:
	_queued = false
	if not is_inside_tree() or not is_instance_valid(manager) or not is_instance_valid(_mode):
		hide()
		return
	visible = _menu.is_visible_in_tree() and manager.available() and not (_saved and _saved.is_visible_in_tree())
	if not visible:
		_waiting = false
		return
	if _last_round != _mode.current_round:
		_last_round = _mode.current_round
		_gear_page = 0
		selected_id = ""
		page = "Briefing"
	_waiting = false
	_layout()
	done.text = "[ %s ]   Done" % SaveSystem.get_keybind_name(SaveSystem.keybind_show_buy_menu)
	_catalog = manager.cards()
	select(page)

func select(key: String) -> void:
	if not key in PAGES:
		return
	page = key
	for name_key in PAGES:
		_sections[name_key].visible = key == name_key
		_ui.tab_style(tabs[name_key], key == name_key)
	_ui._fit_text(_wallet, _ui._money(manager.balance()), 33)
	_message.text = ""
	more_kits.hide()
	confirm.visible = page != "Equipment"
	confirm.disabled = false
	match page:
		"Briefing":
			_show_briefing()
		"Kits":
			_show_cards()
		"Equipment":
			_show_equipment()

func _show_briefing() -> void:
	var law: bool = _mode.get_player_stat(Network.steam_id, "team") == _mode.TEAM.POLICE
	_team.text = "SMOG" if law else "ZELENOMASH"
	var original: TextureRect = _menu.police_stamp_texturerect if law else _menu.bandit_stamp_texturerect
	_stamp.texture = original.texture
	_ui._fit_text(_brief_title, _menu.briefing_title_label.text, 23)
	_ui._fit_text(_scenario, _menu.scenario_label.text, 46)
	var lines := PackedStringArray()
	for label in _menu.briefing_description_vbox.get_children():
		if label is Label and not label.is_queued_for_deletion():
			lines.append(label.text)
	_objectives.text = "\n".join(lines)
	confirm.text = "Choose kit  ›" if not _catalog.is_empty() else "Equipment  ›"

func _show_cards() -> void:
	_kit_counter.text = "Kits this round    %d" % manager.kit_count()
	for item in manager.stock():
		if item.page == "Kits":
			more_kits.show()
			break
	var selected := 0
	for i in cards.size():
		var card: Dictionary = cards[i]
		card.button.visible = i < _catalog.size()
		if not card.button.visible:
			continue
		var data: Dictionary = _catalog[i]
		card.icon.texture = manager.icon(data.id)
		_ui._fit_text(card.title, data.title, 24)
		_ui._fit_text(card.price, "FREE" if data.price == 0 else _ui._money(data.price), 21)
		_ui._fit_text(card.slot, data.slot, 20)
		if data.id == selected_id:
			selected = i
	if _catalog.is_empty():
		_kit_title.text = "No starter kits available"
		_kit_desc.text = "Check Equipment or the Armory for individual purchases."
		_kit_gear.text = ""
		confirm.hide()
	else:
		choose(selected)

func choose(index: int) -> void:
	if index < 0 or index >= _catalog.size():
		return
	var data: Dictionary = _catalog[index]
	selected_id = data.id
	for i in cards.size():
		var card: Dictionary = cards[i]
		var active := i == index
		card.stripe.visible = active
		_ui._style(card.button, Paper.SELECTED if active else CARD, Paper.SELECTED if active else Paper.HOVER, INK)
		card.title.add_theme_color_override("font_color", WHITE if active else INK)
		card.slot.add_theme_color_override("font_color", Paper.LIGHT if active else FADED)
		if card.button.visible:
			var affordable: bool = _catalog[i].price <= manager.balance()
			card.price.add_theme_color_override("font_color", Paper.GOLD if active else (INK if affordable else RED))
	_ui._fit_text(_kit_title, data.title, 27)
	_kit_desc.text = data.desc
	_ui._fit_text(_kit_gear, data.fit, 19)
	var reason: String = manager.reason(selected_id, "")
	if reason.is_empty():
		_message.text = _ui._money(manager.balance() - data.price) + " left after purchase"
		_message.add_theme_color_override("font_color", Paper.LIGHT)
	else:
		_ui.feedback(_message, reason)
	confirm.text = "Add kit     ·     " + ("FREE" if data.price == 0 else _ui._money(data.price))
	confirm.disabled = _waiting or not reason.is_empty()

func _confirm() -> void:
	if not _can_use() or _waiting or confirm.disabled:
		return
	if page == "Briefing":
		select("Equipment" if _catalog.is_empty() else "Kits")
	elif page == "Kits" and not selected_id.is_empty():
		_waiting = true
		confirm.disabled = true
		manager.order(selected_id, "")

func _receipt(message: String, ok: bool) -> void:
	var local_order := _waiting
	_waiting = false
	if not is_visible_in_tree() or _ui._blocker.visible:
		return
	refresh()
	if local_order and page == "Kits":
		_ui.feedback(_message, message, ok)

func _turn(step: int) -> void:
	_gear_page += step
	_show_equipment()

func _show_equipment() -> void:
	var stock: Array = _mode.equipment_listing_flowbox.get_children()
	var total := maxi(1, ceili(stock.size() / float(PER_PAGE)))
	_gear_page = clampi(_gear_page, 0, total - 1)
	_gear_index.text = "%d  /  %d" % [_gear_page + 1, total]
	for widget in [_older, _newer, _gear_index]:
		widget.visible = total > 1
	_older.disabled = _gear_page == 0
	_newer.disabled = _gear_page == total - 1
	for i in equipment.size():
		var row: Dictionary = equipment[i]
		var pos := i + _gear_page * PER_PAGE
		row.source = null
		row.button.visible = pos < stock.size()
		if not row.button.visible:
			continue
		var listing = stock[pos]
		var data = listing.loaded_equipment
		if not data:
			row.button.hide()
			continue
		row.source = listing
		row.icon.texture = listing.icon.texture
		_ui._fit_text(row.title, data.name, 21)
		row.count.text = "Team   %d" % listing.amount_owned
		row.price.text = _ui._money(data.cost) if data.cost > 0 else "FREE"
		row.price.add_theme_color_override("font_color", RED if data.cost > manager.balance() else INK)
		row.button.disabled = listing.disabled or manager.equipment_pending or manager.pending
	if stock.is_empty():
		_gear_desc.text = "No additional equipment is offered this round."
	else:
		_gear_desc.text = "Hover over an item for details. Click to purchase."
	_message.text = ""

func _describe(index: int) -> void:
	var listing = equipment[index].source
	if is_instance_valid(listing) and listing.loaded_equipment:
		_gear_desc.text = listing.loaded_equipment.desc

func _purchase(index: int) -> void:
	var listing = equipment[index].source
	if not _can_use() or not is_instance_valid(listing) or listing.disabled:
		return
	if manager.pending or manager.equipment_pending:
		return
	var before: int = manager.balance()
	var cost: int = listing.loaded_equipment.cost
	if cost > before:
		_ui.feedback(_message, "Insufficient funds")
		return
	var team_count: int = listing.amount_owned
	var round_no: int = _mode.current_round
	manager.equipment_pending = true
	_mode.attempt_buy_equipment(listing)
	# The stock count includes teammates. Wait for this player's debit too.
	for delay in [0.05, 0.12, 0.25, 0.5, 1.0, 2.0]:
		if not is_instance_valid(listing) or (listing.amount_owned > team_count and manager.balance() == before - cost):
			break
		await get_tree().create_timer(delay).timeout
	if not is_instance_valid(_mode) or _mode.current_round != round_no:
		return
	manager.equipment_pending = false
	if not _can_use():
		_ui.refresh()
		return
	refresh()
	if page != "Equipment" or not is_instance_valid(listing) or equipment[index].source != listing:
		return
	_describe(index)
	var paid: bool = cost > 0 and manager.balance() == before - cost and listing.amount_owned > team_count
	_message.add_theme_color_override("font_color", Paper.GREEN if paid else Paper.LIGHT)
	_message.text = listing.loaded_equipment.name + " purchased" if paid else ("Free item requested" if cost == 0 else "Awaiting host confirmation")

func _can_use() -> bool:
	return is_visible_in_tree() and not _ui._blocker.visible and manager.available() and _menu.local_player.buy_menu_active

func _open_armory() -> void:
	if _can_use():
		_ui.open_page("Weapons")

func _open_ammo() -> void:
	if _can_use():
		_ui.open_page("Ammo")

func _open_kits() -> void:
	if _can_use():
		_ui.open_kits()

func _done() -> void:
	if _can_use():
		_menu.toggle(false)
		_menu.buy_menu_closed.emit()
