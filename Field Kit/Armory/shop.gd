extends Control
# Child of the game's buy_menu. Its toggle, timer and player input remain authoritative.
const PAGES := ["Kits", "Weapons", "Sights", "Handling", "Barrel", "Night"]
const PREMIUM := ["regent", "vector", "falcon", "claw"]
const ROWS_PER_PAGE := 6
const SHEET := Vector2(1160, 626)
const PAPER := Color("eee8d7")
const CARD := Color("f8f4e9")
const INK := Color("203448")
const FADED := Color("526372")
const RULE := Color("c5c2b4")
const RED := Color("9f342d")
const GREEN := Color("30634c")
const WHITE := Color("fffdf6")

var manager
var buy: Control
var open_button: Button
var order_button: Button
var target_next: Button
var previous_page: Button
var next_page: Button
var _pager: Control
var _page_count: Label
var _starts: Array[int] = []
var _first := 0
var page_buttons := {}
var selected_id := ""
var target_path := ""
var _page := "Weapons"
var _stock: Array = []
var _targets: Array = []
var _items: Array = []
var _rows: Array = []
var _tab_ids := {}
var _previous: Button
var _back: Button
var _blocker: ColorRect
var _sheet: Control
var _wallet: Label
var _target_control: Control
var _kit_hint: Label
var _night_guide: Control
var _target_label: Label
var _close_hint: Label
var _title: Label
var _details: Label
var _fit: Label
var _notice: Label
var _ledger: Label
var _font: Font
var _bold: FontVariation
var _preview: TextureRect
var _viewport: SubViewport
var _camera: Camera3D
var _pivot: Node3D
var _model: Node3D
var _preview_key := ""
var _extents := Vector3.ZERO
var _rest_height := 0.1
var _dragging := false
var _waiting := false
var _return_focus: Control

# Fine technical drawing grid. Drawn once at the panel's logical resolution.
class DrawingBoard extends Control:
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("e0e2da"))
		var line := Color("344e6312")
		for x in range(0, int(size.x), 20):
			draw_line(Vector2(x, 0), Vector2(x, size.y), line)
		for y in range(0, int(size.y), 20):
			draw_line(Vector2(0, y), Vector2(size.x, y), line)
		var ink := Color("6c7b81")
		for i in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var corner: Vector2 = size * 0.5 - i * (size * 0.5 - Vector2(9, 9))
			draw_line(corner, corner + Vector2(i.x * 15, 0), ink, 2.0)
			draw_line(corner, corner + Vector2(0, i.y * 15), ink, 2.0)

func _place(parent: Node, node: Control, box: Rect2) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	node.position = box.position
	node.size = box.size

func _rect(parent: Node, box: Rect2, color: Color) -> ColorRect:
	var node := ColorRect.new()
	node.color = color
	_place(parent, node, box)
	return node

func _label(parent: Node, box: Rect2, value: String, px: int, color: Color = INK, bold: bool = false, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = value
	label.clip_text = true
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", _bold if bold else _font)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_constant_override("outline_size", 0)
	label.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	label.add_theme_color_override("font_color", color)
	_place(parent, label, box)
	return label

func _fit_text(label: Label, value: String, px: int, minimum: int = 14) -> void:
	var font := label.get_theme_font("font")
	while px > minimum and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > label.size.x - 2:
		px -= 1
	label.add_theme_font_size_override("font_size", px)
	label.text = value

func _fit_description(value: String) -> void:
	if _details.text == value:
		return
	_details.text = value
	for px in range(20, 13, -1):
		_details.add_theme_font_size_override("font_size", px)
		if _details.get_line_count() <= _details.get_visible_line_count():
			break

func _fill(color: Color, border: Color = Color.TRANSPARENT, width: int = 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(width)
	box.set_content_margin_all(0)
	return box

func _style(button: Button, bg: Color, hover: Color, fg: Color, edge: Color = Color.TRANSPARENT) -> void:
	button.add_theme_stylebox_override("normal", _fill(bg, edge, int(edge.a > 0)))
	button.add_theme_stylebox_override("hover", _fill(hover, edge, int(edge.a > 0)))
	button.add_theme_stylebox_override("pressed", _fill(hover.darkened(0.11)))
	button.add_theme_stylebox_override("disabled", _fill(Color("d1d0c5")))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(k, fg)
	button.add_theme_color_override("font_disabled_color", Color("5b6265"))

func _button(parent: Node, key: String, value: String, box: Rect2, callback: Callable, px: int = 19) -> Button:
	var button := Button.new()
	button.name = key
	button.text = value
	button.clip_text = true
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", _bold)
	button.add_theme_font_size_override("font_size", px)
	button.add_theme_constant_override("outline_size", 0)
	_style(button, INK, Color("35536b"), WHITE)
	_place(parent, button, box)
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.pressed.connect(callback)
	return button

func setup(controller: Node, menu: Control) -> void:
	manager = controller
	buy = menu
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = buy.get_theme_font("font", "Label")
	_bold = FontVariation.new()
	_bold.base_font = _font
	_bold.variation_embolden = 0.5
	open_button = _button(self, "Armory", "ARMORY", Rect2(0, 0, 194, 48), open, 22)
	_rect(open_button, Rect2(0, 0, 7, 48), RED)
	_blocker = _rect(self, Rect2(), Color("0d1927b8"))
	_blocker.name = "ArmoryOverlay"
	_blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	_blocker.mouse_force_pass_scroll_events = false
	_blocker.hide()
	_sheet = Control.new()
	_sheet.name = "FieldKit"
	_place(_blocker, _sheet, Rect2(Vector2.ZERO, SHEET))
	_build_catalog()
	_build_preview()
	_build_details()
	get_viewport().size_changed.connect(_layout)
	buy.resized.connect(_layout)
	buy.visibility_changed.connect(_visibility)
	manager.receipt.connect(_receipt)
	_layout()
	_visibility()

func _build_catalog() -> void:
	_rect(_sheet, Rect2(Vector2(4, 6), SHEET), Color("0b12184d"))
	_rect(_sheet, Rect2(Vector2.ZERO, SHEET), PAPER)
	_rect(_sheet, Rect2(0, 0, 1160, 6), INK)
	# A small case mark and a separate ink stamp identify the modded page.
	_rect(_sheet, Rect2(28, 29, 36, 25), INK)
	_rect(_sheet, Rect2(37, 22, 18, 7), INK)
	_rect(_sheet, Rect2(41, 25, 10, 4), PAPER)
	_rect(_sheet, Rect2(28, 39, 36, 2), PAPER)
	_rect(_sheet, Rect2(43, 37, 6, 7), PAPER)
	_label(_sheet, Rect2(77, 10, 215, 58), "FIELD KIT", 34, INK, true)
	var seal := Panel.new()
	seal.add_theme_stylebox_override("panel", _fill(Color.TRANSPARENT, RED, 2))
	_place(_sheet, seal, Rect2(282, 21, 137, 37))
	seal.pivot_offset = seal.size / 2
	seal.rotation = -0.044
	_label(seal, Rect2(0, 0, 137, 37), "ARMORY", 22, RED, true, HORIZONTAL_ALIGNMENT_CENTER)
	_label(_sheet, Rect2(738, 20, 184, 38), "AVAILABLE", 17, FADED, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_wallet = _label(_sheet, Rect2(932, 10, 200, 57), "", 33, INK, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_rect(_sheet, Rect2(28, 74, 1104, 1), RULE)
	for i in PAGES.size():
		var key: String = PAGES[i]
		page_buttons[key] = _button(_sheet, key, key.to_upper(), Rect2(28 + i * 100, 86, 96, 44), _select_page.bind(key), 18)
	_kit_hint = _label(_sheet, Rect2(640, 86, 492, 44), "1 kit per round • Includes fitted gear", 19, FADED, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_pager = Control.new()
	_place(_sheet, _pager, Rect2(698, 86, 434, 44))
	previous_page = _button(_pager, "PreviousPage", "<   PREV", Rect2(0, 0, 127, 44), _turn.bind(-1), 18)
	_page_count = _label(_pager, Rect2(134, 0, 166, 44), "", 18, INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	next_page = _button(_pager, "NextPage", "NEXT   >", Rect2(307, 0, 127, 44), _turn.bind(1), 18)
	_target_control = Control.new()
	_place(_sheet, _target_control, Rect2(630, 86, 502, 44))
	_label(_target_control, Rect2(0, 0, 118, 44), "FIT TO", 17, FADED, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_previous = _button(_target_control, "PreviousGun", "<", Rect2(136, 0, 44, 44), _cycle.bind(-1), 24)
	_target_label = _label(_target_control, Rect2(188, 0, 262, 44), "", 20, INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	target_next = _button(_target_control, "NextGun", ">", Rect2(458, 0, 44, 44), _cycle.bind(1), 24)
	_ledger = _label(_sheet, Rect2(29, 140, 275, 30), "", 16, FADED, true)
	_label(_sheet, Rect2(298, 140, 115, 30), "COST", 16, FADED, true, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in ROWS_PER_PAGE:
		var row := _button(_sheet, "Entry%d" % (i + 1), "", Rect2(28, 176 + i * 74, 400, 70), _select_row.bind(i))
		var stripe := _rect(row, Rect2(0, 0, 6, 70), RED)
		var title := _label(row, Rect2(18, 3, 245, 37), "", 22, INK, true)
		var slot := _label(row, Rect2(18, 36, 262, 28), "", 16, FADED)
		var price := _label(row, Rect2(268, 0, 115, 70), "", 21, INK, true, HORIZONTAL_ALIGNMENT_RIGHT)
		_rows.append({"button":row, "stripe":stripe, "title":title, "slot":slot, "price":price})
	_rect(_sheet, Rect2(445, 146, 1, 396), RULE)
	_build_night_guide()

func _build_night_guide() -> void:
	_night_guide = Control.new()
	_night_guide.name = "NightControls"
	_place(_sheet, _night_guide, Rect2(28, 342, 400, 188))
	_night_guide.hide()
	_rect(_night_guide, Rect2(0, 0, 400, 1), RULE)
	_label(_night_guide, Rect2(0, 6, 400, 30), "IN THE FIELD", 16, FADED, true)
	for i in 2:
		var top := 43 + 66 * i
		_rect(_night_guide, Rect2(0, top, 48, 48), INK)
		_label(_night_guide, Rect2(0, top, 48, 48), ["N", "L"][i], 24, WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
		_label(_night_guide, Rect2(62, top - 4, 335, 27), ["Night vision", "Weapon flashlight"][i], 19, INK, true)
		_label(_night_guide, Rect2(62, top + 22, 335, 28), ["On  /  Off", "On  /  Off  /  Auto when aiming"][i], 17, GREEN)

func _build_details() -> void:
	_title = _label(_sheet, Rect2(464, 363, 668, 47), "", 30, INK, true)
	_details = _label(_sheet, Rect2(464, 412, 668, 85), "", 20, INK)
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_fit = _label(_sheet, Rect2(464, 505, 668, 36), "", 18, FADED, true)
	_rect(_sheet, Rect2(28, 550, 1104, 2), INK)
	_back = _button(_sheet, "Back", "<  BACK", Rect2(28, 563, 148, 52), close, 19)
	_style(_back, PAPER, CARD, INK, INK)
	_close_hint = _label(_sheet, Rect2(196, 563, 170, 52), "", 17, FADED, true)
	_notice = _label(_sheet, Rect2(358, 557, 446, 63), "", 18, RED, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	order_button = _button(_sheet, "Order", "BUY", Rect2(825, 563, 307, 52), _order, 22)
	_style(order_button, RED, Color("b34032"), WHITE)

func _layout() -> void:
	if not is_instance_valid(_blocker) or not is_inside_tree():
		return
	var bounds := get_global_transform_with_canvas().affine_inverse() * get_viewport().get_visible_rect()
	_blocker.position = bounds.position
	_blocker.size = bounds.size
	var ratio := minf(minf(size.x, bounds.size.x) / SHEET.x, minf(size.y, bounds.size.y) / SHEET.y)
	_sheet.scale = Vector2.ONE * ratio
	_sheet.position = ((size - SHEET * ratio) / 2 - bounds.position).round()
	var below := size.y + 12
	if buy.clip_contents or below + open_button.size.y > bounds.end.y:
		below = size.y - 64
	open_button.position = Vector2((size.x - open_button.size.x) * 0.5, below)

func _visibility() -> void:
	if not buy.is_visible_in_tree():
		close()
		_waiting = false
		_tab_ids.clear()
		_page = "Weapons"
		selected_id = ""
		target_path = ""
		return
	open_button.visible = manager.available() and not _blocker.visible
	_layout()

func open() -> void:
	if _blocker.visible or not buy.is_visible_in_tree() or not manager.available():
		return
	_return_focus = get_viewport().gui_get_focus_owner()
	if is_instance_valid(_return_focus):
		_return_focus.release_focus()
	open_button.hide()
	_blocker.show()
	_layout()
	refresh()

func open_kits() -> void:
	_page = "Kits"
	if _blocker.visible:
		refresh()
	else:
		open()

func close() -> void:
	_blocker.hide()
	_dragging = false
	_clear_model()
	if is_instance_valid(_return_focus) and _return_focus.is_visible_in_tree():
		_return_focus.grab_focus()
	_return_focus = null
	open_button.visible = buy.is_visible_in_tree() and is_instance_valid(manager) and manager.available()

func refresh() -> void:
	if not _blocker.visible:
		_visibility()
		return
	if not manager.available():
		close()
		return
	_stock = manager.stock()
	var has_kits := false
	for item in _stock:
		if item.page == "Kits":
			has_kits = true
			break
	page_buttons["Kits"].visible = has_kits
	if not has_kits and _page == "Kits":
		_page = "Weapons"
	# Reserve the right side of the strip for weapon selection or paging.
	var step := floori(600.0 / (PAGES.size() if has_kits else PAGES.size() - 1))
	var px := 18
	for key in PAGES:
		while px > 14 and _bold.get_string_size(page_buttons[key].text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > step - 8:
			px -= 1
	var offset := 28
	for key in PAGES:
		var tab: Button = page_buttons[key]
		if tab.visible:
			tab.position.x = offset
			tab.size.x = step - 4
			tab.add_theme_font_size_override("font_size", px)
			offset += step
	_targets = manager.targets()
	if _target_index() < 0:
		target_path = "" if _targets.is_empty() else _targets.front().path
	var close_key: String = SaveSystem.get_keybind_name(SaveSystem.keybind_show_buy_menu)
	_fit_text(_close_hint, "[ %s ]  CLOSE" % close_key, 17)
	_select_page(_page)

func _target_index() -> int:
	for i in _targets.size():
		if _targets[i].path == target_path:
			return i
	return -1

func _cycle(step: int) -> void:
	if _targets.size() > 1:
		choose_target(_targets[posmod(_target_index() + step, _targets.size())].path)

func choose_target(path: String) -> void:
	for entry in _targets:
		if entry.path == path:
			target_path = path
			_render()
			return

func inspect(id: String) -> void:
	for item in _stock:
		if item.id == id:
			var page: String = _page if _on_page(item, _page) else item.page
			_tab_ids[page] = id
			_select_page(page)
			return

func _on_page(item: Dictionary, page: String) -> bool:
	# The Night and Barrel tabs offer the same flashlight and share a rail.
	return item.page == page or (page == "Night" and item.id == "light")

func _section(item: Dictionary) -> String:
	if _page == "Night":
		return "Night"
	if item.page == "Weapons":
		if item.id in PREMIUM:
			return "Premium"
		if item.slot == "Melee":
			return "Melee"
	return item.page

func _select_page(page: String) -> void:
	_page = page
	_items.clear()
	_starts.clear()
	_first = 0
	var remembered: String = _tab_ids.get(page, "")
	# A short section (e.g. melee) ends its own page, even with rows to spare.
	var section := ""
	for item in _stock:
		if not _on_page(item, page):
			continue
		var group := _section(item)
		if _starts.is_empty() or group != section or _items.size() - _starts[-1] == ROWS_PER_PAGE:
			_starts.append(_items.size())
			section = group
		if _items.is_empty() or item.id == remembered:
			_first = _starts[-1]
			selected_id = item.id
		_items.append(item)
	if _items.is_empty():
		close()
		return
	for key in PAGES:
		if key == page:
			_style(page_buttons[key], INK, INK, WHITE)
		else:
			_style(page_buttons[key], Color("dcd9cc"), CARD, INK)
	_render()

func _turn(step: int) -> void:
	var pos := _starts.find(_first) + step
	if pos >= 0 and pos < _starts.size():
		_first = _starts[pos]
		_select_row(0)

func _row_count() -> int:
	var following := _starts.find(_first) + 1
	var limit := _starts[following] if following < _starts.size() else _items.size()
	return limit - _first

func _select_row(index: int) -> void:
	if index >= 0 and index < _row_count():
		selected_id = _items[_first + index].id
		_tab_ids[_page] = selected_id
		_render()

func _money(amount: int) -> String:
	var value := str(amount)
	var pos := value.length() - 3
	while pos > 0:
		value = value.insert(pos, ",")
		pos -= 3
	return value + " P"

func _needs_gun(id: String) -> bool:
	return _page not in ["Kits", "Weapons"] and id != "nvg"

func _path(id: String = "") -> String:
	return target_path if _needs_gun(selected_id if id.is_empty() else id) else ""

func _slot_text(item: Dictionary, reason: String) -> String:
	var slot: String = item.slot
	if item.id == "nvg":
		return slot + "  /  Equipped" if reason == "Already equipped" else slot
	if item.id == "light" and target_path.is_empty():
		return slot + "  /  Needs a gun"
	if not _needs_gun(item.id) or target_path.is_empty():
		return slot
	match reason:
		"", "Insufficient funds":
			return slot + "  /  Fits"
		"Already fitted":
			return slot + "  /  Fitted"
		"Does not fit this gun":
			return slot + "  /  Incompatible"
	if reason.ends_with(" occupied"):
		return slot + "  /  Occupied"
	return slot

func _render() -> void:
	var balance: int = manager.balance()
	_fit_text(_wallet, _money(balance), 33)
	_target_control.visible = _needs_gun(selected_id)
	_night_guide.visible = _page == "Night"
	var number := _starts.find(_first) + 1
	var count := _row_count()
	_pager.visible = _starts.size() > 1
	_kit_hint.visible = _page == "Kits" and not _pager.visible
	previous_page.disabled = _first == 0
	next_page.disabled = number == _starts.size()
	var upcoming := "" if next_page.disabled else _section(_items[_starts[number]])
	next_page.text = "PREMIUM >" if upcoming == "Premium" else "NEXT   >"
	_page_count.text = "PAGE  %d  /  %d" % [number, _starts.size()]
	var index := _target_index()
	_fit_text(_target_label, "No weapon" if index < 0 else _targets[index].title, 20)
	_previous.disabled = _targets.size() < 2
	target_next.disabled = _previous.disabled
	var section := _section(_items[_first])
	_ledger.text = "%s   /   %02d" % [section.to_upper(), _items.size() if section == _page else count]
	var spacing := 61 if count > 5 else 74
	for i in _rows.size():
		var row: Dictionary = _rows[i]
		row.button.visible = i < count
		if not row.button.visible:
			continue
		row.button.position.y = 176 + i * spacing
		row.button.size.y = spacing - 4
		row.stripe.size.y = spacing - 4
		row.title.position.y = 0 if spacing == 61 else 3
		row.slot.position.y = 29 if spacing == 61 else 36
		row.price.size.y = spacing - 4
		var item: Dictionary = _items[_first + i]
		var active: bool = selected_id == item.id
		row.stripe.visible = active
		_style(row.button, INK if active else CARD, INK if active else Color("e2e6df"), WHITE)
		_fit_text(row.title, item.title, 22)
		var reason: String = manager.reason(item.id, _path(item.id))
		_fit_text(row.slot, _slot_text(item, reason), 17)
		_fit_text(row.price, "FREE" if item.price == 0 else _money(item.price), 21)
		row.title.add_theme_color_override("font_color", WHITE if active else INK)
		var slot_color := GREEN if reason in ["Already fitted", "Already equipped"] else FADED
		row.slot.add_theme_color_override("font_color", Color("d9e5ec") if active else slot_color)
		row.price.add_theme_color_override("font_color", WHITE if active else (RED if item.price > balance else INK))
		if active:
			_fit_text(_title, item.title, 30)
			_fit_description(item.desc)
			_fit_text(_fit, item.fit, 18)
			order_button.disabled = _waiting or not reason.is_empty()
			var action := "TAKE KIT" if _page == "Kits" else "BUY    /    " + _money(item.price)
			order_button.text = "ORDERING..." if _waiting else action
			_notice.add_theme_color_override("font_color", RED)
			_notice.text = reason
			_show_model()

func _order() -> void:
	if _waiting or order_button.disabled or not _blocker.visible or not manager.available():
		return
	if not manager.reason(selected_id, _path()).is_empty():
		refresh()
		return
	_waiting = true
	order_button.disabled = true
	order_button.text = "ORDERING..."
	manager.order(selected_id, _path())

func _receipt(message: String, ok: bool) -> void:
	_waiting = false
	if not _blocker.visible:
		return
	refresh()
	_notice.add_theme_color_override("font_color", GREEN if ok else RED)
	_notice.text = message

func _build_preview() -> void:
	# An isolated world and one-shot rendering keep inspection out of level physics.
	var board := DrawingBoard.new()
	_place(_sheet, board, Rect2(464, 146, 668, 210))
	_viewport = SubViewport.new()
	_viewport.name = "Sample"
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.size = Vector2i(1336, 420)
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.gui_disable_input = true
	add_child(_viewport)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 1.0
	_camera.near = 0.005
	_camera.far = 20.0
	_camera.position.z = 4.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dce7f4")
	env.ambient_light_energy = 0.85
	_camera.environment = env
	_viewport.add_child(_camera)
	_camera.current = true
	_light(Vector3(-47, -35, 0), Color("fff2de"), 2.1)
	_light(Vector3(-32, 147, 0), Color("dce9ff"), 2.8)
	_light(Vector3(22, 22, 0), Color("e6eeff"), 0.65)
	_pivot = Node3D.new()
	_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_viewport.add_child(_pivot)
	_preview = TextureRect.new()
	_preview.name = "Preview"
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.texture = _viewport.get_texture()
	_place(board, _preview, Rect2(Vector2.ZERO, board.size))
	_preview.mouse_filter = Control.MOUSE_FILTER_STOP
	_preview.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_preview.gui_input.connect(_preview_input)
	_label(board, Rect2(25, 176, 165, 26), "DRAG TO ROTATE", 14, FADED, true)

func _light(angle: Vector3, color: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angle
	light.light_color = color
	light.light_energy = energy
	_viewport.add_child(light)

func _clear_model() -> void:
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_preview.hide()
	_preview_key = ""
	if is_instance_valid(_model):
		_model.free()
	_model = null

func _show_model() -> void:
	var key := selected_id + "|" + _path()
	if key == _preview_key and is_instance_valid(_model):
		return
	_clear_model()
	_model = manager.preview(selected_id, _path())
	if not is_instance_valid(_model):
		return
	_preview_key = key
	# Local axes on the equipment are +Y forward and +Z up.
	_model.transform = Transform3D(Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP), Vector3.ZERO) * _model.transform
	_pivot.add_child(_model)
	var bounds := _bounds(_model, Transform3D.IDENTITY)
	if not bounds.has_surface():
		_clear_model()
		return
	_model.position -= bounds.get_center()
	_extents = bounds.size
	_rest_height = 1.22 * maxf(bounds.size.x / 3.18, maxf(bounds.size.y, bounds.size.z * 0.65))
	_pivot.rotation_degrees = _initial_pose()
	_preview.show()
	_draw_pose()

func _bounds(node: Node, pose: Transform3D) -> AABB:
	var box := AABB()
	if node is Node3D:
		if not node.visible:
			return box
		pose = pose * node.transform
	if node is MeshInstance3D and node.mesh:
		box = pose * node.get_aabb()
	for child in node.get_children():
		var part := _bounds(child, pose)
		if part.has_surface():
			box = part if not box.has_surface() else box.merge(part)
	return box

func _initial_pose() -> Vector3:
	return Vector3(12, -60, 0) if selected_id == "nvg" else Vector3(12, -20, 0)

func _preview_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if event.double_click:
			_pivot.rotation_degrees = _initial_pose()
			_draw_pose()
	elif event is InputEventMouseMotion and _dragging:
		_pivot.rotation.y += event.relative.x * 0.012
		_pivot.rotation.x = clampf(_pivot.rotation.x + event.relative.y * 0.01, -1.25, 1.25)
		_draw_pose()

func _draw_pose() -> void:
	# Keep the orthographic projection fixed. A camera zoom change can reach a
	# one-shot viewport one frame late when switching between guns and small sights.
	var pose := Transform3D(_pivot.basis.orthonormalized(), Vector3.ZERO)
	var span := (pose * AABB(-_extents * 0.5, _extents)).size
	var height := maxf(_rest_height, maxf(span.y, span.x / 3.18) * 1.09)
	_pivot.scale = Vector3.ONE / maxf(height, 0.001)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
