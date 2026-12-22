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
var more_kits: Button
var done: Button
var confirm: Button
var cards: Array = []
var equipment: Array = []
var selected_id := ""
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
	_sheet = Control.new()
	_ui._place(self, _sheet, Rect2(Vector2.ZERO, SHEET))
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
	var saved := menu.get_node_or_null("saved_equipment_popup")
	if saved:
		saved.visibility_changed.connect(_queue_update)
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
	var ratio := minf(minf(size.x, bounds.size.x) / SHEET.x, minf(size.y, bounds.size.y) / SHEET.y)
	_sheet.scale = Vector2.ONE * ratio
	_sheet.position = ((size - SHEET * ratio) * 0.5).round()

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
	_ui._rect(_sheet, Rect2(Vector2(4, 6), SHEET), Color("0b12184d"))
	_ui._rect(_sheet, Rect2(Vector2.ZERO, SHEET), Paper.PAPER)
	_ui._rect(_sheet, Rect2(0, 0, 1160, 6), INK)
	_ui._rect(_sheet, Rect2(28, 29, 36, 25), INK)
	_ui._rect(_sheet, Rect2(37, 22, 18, 7), INK)
	_ui._rect(_sheet, Rect2(41, 25, 10, 4), Paper.PAPER)
	_ui._rect(_sheet, Rect2(28, 39, 36, 2), Paper.PAPER)
	_ui._rect(_sheet, Rect2(43, 37, 6, 7), Paper.PAPER)
	_ui._label(_sheet, Rect2(77, 10, 215, 58), "FIELD KIT", 34, INK, true)
	var seal := Panel.new()
	seal.add_theme_stylebox_override("panel", _ui._fill(Color.TRANSPARENT, RED, 2))
	_ui._place(_sheet, seal, Rect2(282, 21, 137, 37))
	seal.pivot_offset = seal.size * 0.5
	seal.rotation = -0.044
	_ui._label(seal, Rect2(0, 0, 137, 37), "SETUP", 22, RED, true, HORIZONTAL_ALIGNMENT_CENTER)
	_ui._label(_sheet, Rect2(738, 20, 184, 38), "AVAILABLE", 17, FADED, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_wallet = _ui._label(_sheet, Rect2(932, 10, 200, 57), "", 33, INK, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_ui._rect(_sheet, Rect2(28, 74, 1104, 1), RULE)
	for i in PAGES.size():
		var key: String = PAGES[i]
		tabs[key] = _ui._button(_sheet, key, key.to_upper(), Rect2(28 + i * 177, 86, 173, 44), select.bind(key))
		var section := Control.new()
		section.name = key + "Body"
		_ui._place(_sheet, section, Rect2(Vector2.ZERO, SHEET))
		_sections[key] = section
	armory = _ui._button(_sheet, "Armory", "ARMORY   >", Rect2(921, 86, 211, 44), _open_armory)
	_ui._rect(armory, Rect2(0, 0, 6, 44), RED)
	more_kits = _ui._button(_sheet, "MoreKits", "MORE KITS   >", Rect2(706, 86, 202, 44), _open_kits)
	_ui._style(more_kits, Paper.PAPER, CARD, INK, INK)
	_ui._rect(_sheet, Rect2(28, 550, 1104, 2), INK)
	done = _ui._button(_sheet, "Done", "DONE", Rect2(28, 563, 191, 52), _done)
	_ui._style(done, Paper.PAPER, CARD, INK, INK)
	_message = _paragraph(_sheet, Rect2(240, 557, 562, 63), 18)
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	confirm = _ui._button(_sheet, "Confirm", "CHOOSE KIT   >", Rect2(825, 563, 307, 52), _confirm, 21)
	_ui._style(confirm, RED, Color("b34032"), WHITE)

func _build_briefing() -> void:
	var body: Control = _sections.Briefing
	_ui._rect(body, Rect2(28, 151, 349, 377), INK)
	_stamp = _picture(body, Rect2(55, 163, 295, 280))
	_ui._rect(body, Rect2(55, 450, 295, 1), Color("718190"))
	_team = _ui._label(body, Rect2(45, 459, 315, 54), "", 28, WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
	_brief_title = _ui._label(body, Rect2(409, 164, 721, 40), "", 23, RED, true)
	_scenario = _ui._label(body, Rect2(407, 205, 723, 69), "", 46, INK, true)
	_ui._rect(body, Rect2(409, 286, 719, 1), RULE)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_ui._place(body, scroll, Rect2(409, 306, 721, 220))
	scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	_objectives = _paragraph(scroll, Rect2(0, 0, 696, 215), 24)
	_objectives.clip_text = false
	_objectives.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_objectives.add_theme_constant_override("line_spacing", 6)

func _build_kits() -> void:
	var body: Control = _sections.Kits
	for i in 4:
		var tile: Button = _ui._button(body, "Kit%d" % (i + 1), "", Rect2(28 + 278 * i, 150, 270, 218), choose.bind(i))
		var stripe: ColorRect = _ui._rect(tile, Rect2(0, 0, 270, 5), RED)
		var title: Label = _ui._label(tile, Rect2(14, 11, 242, 37), "", 22, INK, true)
		_ui._rect(tile, Rect2(11, 52, 248, 106), Color("e1e3dc"))
		var icon := _picture(tile, Rect2(20, 57, 230, 96))
		var slot: Label = _ui._label(tile, Rect2(14, 163, 142, 47), "", 17, FADED)
		var price: Label = _ui._label(tile, Rect2(156, 163, 100, 47), "", 21, INK, true, HORIZONTAL_ALIGNMENT_RIGHT)
		cards.append({"button":tile, "stripe":stripe, "title":title, "icon":icon, "slot":slot, "price":price})
	_kit_title = _ui._label(body, Rect2(28, 378, 1104, 43), "", 27, INK, true)
	_kit_desc = _paragraph(body, Rect2(28, 423, 1104, 77), 20)
	_kit_gear = _ui._label(body, Rect2(28, 504, 1104, 33), "", 19, FADED, true)

func _build_gear() -> void:
	var body: Control = _sections.Equipment
	for i in PER_PAGE:
		var tile: Button = _ui._button(body, "Equipment%d" % (i + 1), "", Rect2(28 + 278 * (i % 4), 149 + 145 * floori(i / 4.0), 270, 138), _purchase.bind(i))
		_ui._style(tile, CARD, Color("dbe3df"), INK)
		tile.mouse_entered.connect(_describe.bind(i))
		var title: Label = _ui._label(tile, Rect2(13, 3, 244, 32), "", 19, INK, true)
		var icon := _picture(tile, Rect2(19, 34, 232, 65))
		var count: Label = _ui._label(tile, Rect2(13, 101, 125, 32), "", 17, FADED, true)
		var price: Label = _ui._label(tile, Rect2(139, 101, 117, 32), "", 19, INK, true, HORIZONTAL_ALIGNMENT_RIGHT)
		equipment.append({"button":tile, "title":title, "icon":icon, "count":count, "price":price, "source":null})
	_gear_desc = _paragraph(body, Rect2(28, 448, 1104, 94), 19)
	_older = _ui._button(body, "Previous", "<", Rect2(905, 565, 50, 48), _turn.bind(-1), 22)
	_gear_index = _ui._label(body, Rect2(957, 565, 122, 48), "", 19, INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	_newer = _ui._button(body, "Next", ">", Rect2(1082, 565, 50, 48), _turn.bind(1), 22)

func refresh() -> void:
	_queued = false
	if not is_inside_tree() or not is_instance_valid(manager) or not is_instance_valid(_mode):
		hide()
		return
	var saved: Control = _menu.get_node_or_null("saved_equipment_popup")
	visible = _menu.is_visible_in_tree() and manager.available() and not (saved and saved.visible)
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
	done.text = "[ %s ]   DONE" % SaveSystem.get_keybind_name(SaveSystem.keybind_show_buy_menu)
	_catalog = manager.cards()
	select(page)

func select(key: String) -> void:
	if not key in PAGES:
		return
	page = key
	for name_key in PAGES:
		_sections[name_key].visible = key == name_key
		if key == name_key:
			_ui._style(tabs[name_key], INK, INK, WHITE)
		else:
			_ui._style(tabs[name_key], Color("dcd9cc"), CARD, INK)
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
	confirm.text = "CHOOSE KIT   >" if not _catalog.is_empty() else "EQUIPMENT   >"

func _show_cards() -> void:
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
		_ui._fit_text(card.title, data.title, 22)
		_ui._fit_text(card.price, "FREE" if data.price == 0 else _ui._money(data.price), 21)
		_ui._fit_text(card.slot, data.slot, 17)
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
		_ui._style(card.button, INK if active else CARD, INK if active else Color("dce3df"), INK)
		card.title.add_theme_color_override("font_color", WHITE if active else INK)
		card.slot.add_theme_color_override("font_color", Color("d9e5ec") if active else FADED)
		card.price.add_theme_color_override("font_color", WHITE if active else INK)
	_ui._fit_text(_kit_title, data.title, 27)
	_kit_desc.text = data.desc
	_ui._fit_text(_kit_gear, data.fit, 19)
	var reason: String = manager.reason(selected_id, "")
	_message.text = "One kit per round" if reason.is_empty() else reason
	_message.add_theme_color_override("font_color", FADED if reason.is_empty() else RED)
	confirm.text = "TAKE KIT   /   " + ("FREE" if data.price == 0 else _ui._money(data.price))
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
		_message.text = message
		_message.add_theme_color_override("font_color", Paper.GREEN if ok else RED)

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
		_ui._fit_text(row.title, data.name, 19)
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
		_message.add_theme_color_override("font_color", RED)
		_message.text = "Insufficient funds"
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
	_message.add_theme_color_override("font_color", Paper.GREEN if paid else FADED)
	_message.text = listing.loaded_equipment.name + " purchased" if paid else ("Free item requested" if cost == 0 else "Awaiting host confirmation")

func _can_use() -> bool:
	return is_visible_in_tree() and not _ui._blocker.visible and manager.available() and _menu.local_player.buy_menu_active

func _open_armory() -> void:
	if _can_use():
		_ui.open()

func _open_kits() -> void:
	if _can_use():
		_ui.open_kits()

func _done() -> void:
	if _can_use():
		_menu.toggle(false)
		_menu.buy_menu_closed.emit()
