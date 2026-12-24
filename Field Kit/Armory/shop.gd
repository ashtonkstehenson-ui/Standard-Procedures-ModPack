extends Control
# Child of the game's buy_menu. Its toggle, timer and player input remain authoritative.
const PAGES := ["Kits", "Weapons", "Ammo", "Sights", "Handling", "Barrel", "Night"]
const PREMIUM := ["regent", "vector", "falcon", "claw"]
const ROWS_PER_PAGE := 6
const SHEET := Vector2(1160, 626)
# Keep text, the highlighted selection and the single checkout action
# readable in both daylight and night scenes without full-bright surfaces.
const PAPER := Color("19242c")
const CARD := Color("25343e")
const INK := Color("dce5e8")
const FADED := Color("aec1c8")
const RULE := Color("435660")
const RED := Color("ffafa0")
const GREEN := Color("9ed8b9")
const WHITE := Color("edf2ef")
const GOLD := Color("e5be7a")
const HOVER := Color("354b56")
const PANEL := Color("202f39")
const LIGHT := Color("c0d1d5")
const HEADER := Color("111c24")
const SELECTED := Color("36525e")
const PLATE := Color("708187")

var manager
var buy: Control
var open_button: Button
var order_button: Button
var remove_button: Button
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
var _count_label: Label
var _empty: Control
var _product: Control
var _stats: Control
var _metrics := []
var _subtitle: Label
var _rotate_hint: Label
var _night_guide: Control
var _target_label: Label
var _close_hint: Label
var _title: Label
var _details: Label
var _fit: Label
var _notice: Label
var _ledger: Label
var _font: Font
var _bold: Font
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

# The native posterization shader bands gradients, so use a matte
# work surface with a few fine registration marks along the edges.
class DrawingBoard extends Control:
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO,size), Color("71828b"))
		var ink := Color("b1c0c4")
		for i in range(-7,8):
			var x := size.x * 0.5 + i*36
			draw_line(Vector2(x,0), Vector2(x,9 if i%5==0 else 5), Color("52646d"), 1.5)
		for corner in [Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2(-1,-1)]:
			var start: Vector2 = size*0.5 - corner*(size*0.5 - Vector2(14,14))
			draw_line(start, start + Vector2(corner.x*13,0), ink, 1.5)
			draw_line(start, start + Vector2(0,corner.y*13), ink, 1.5)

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
	for px in range(20, 15, -1):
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
	button.add_theme_stylebox_override("disabled", _fill(Color("283740")))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(k, fg)
	button.add_theme_color_override("font_disabled_color", Color("98abb2"))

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
	_style(button, SELECTED, Color("46616b"), WHITE)
	_place(parent, button, box)
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.pressed.connect(callback)
	return button

func _typeface(weight:int) -> Font:
	var face := SystemFont.new()
	face.font_names = PackedStringArray(["Segoe UI", "Arial"])
	face.font_weight = weight
	face.hinting = TextServer.HINTING_NORMAL
	face.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return face if face.get_rids().size() else buy.get_theme_font("font","Label")

func setup(controller: Node, menu: Control) -> void:
	manager = controller
	buy = menu
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = _typeface(450)
	_bold = _typeface(650)
	open_button = _button(self, "Armory", "ARMORY", Rect2(0, 0, 194, 48), open, 22)
	_rect(open_button, Rect2(0, 0, 7, 48), GOLD)
	_blocker = _rect(self, Rect2(), Color.TRANSPARENT)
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

# Both views use one header, navigation strip and checkout bar. The desk
# handles starter kits and native items, the armory handles the extra pages.
func frame(parent: Control, section: String) -> Label:
	_rect(parent, Rect2(Vector2(4, 6), SHEET), Color("0b12184d"))
	_rect(parent, Rect2(Vector2.ZERO, SHEET), PAPER)
	_rect(parent, Rect2(0, 0, 1160, 64), HEADER)
	_rect(parent, Rect2(24, 22, 38, 26), GOLD)
	_rect(parent, Rect2(33, 15, 20, 7), GOLD)
	_rect(parent, Rect2(37, 18, 12, 4), HEADER)
	_rect(parent, Rect2(24, 32, 38, 3), HEADER)
	_rect(parent, Rect2(40, 30, 6, 8), HEADER)
	_label(parent, Rect2(76, 0, 174, 64), "FIELD KIT", 31, WHITE, true)
	_rect(parent, Rect2(242, 18, 1, 28), RULE)
	_label(parent, Rect2(265, 0, 326, 64), section, 23, LIGHT, false)
	_rect(parent, Rect2(0, 64, 1160, 54), PANEL)
	_rect(parent, Rect2(0, 550, 1160, 76), HEADER)
	_label(parent, Rect2(710, 0, 220, 64), "BALANCE", 19, LIGHT, true, HORIZONTAL_ALIGNMENT_RIGHT)
	return _label(parent, Rect2(942, 0, 194, 64), "", 33, GOLD, true, HORIZONTAL_ALIGNMENT_RIGHT)

func tab_style(tab: Button, active: bool) -> void:
	if active:
		_style(tab, SELECTED, SELECTED, WHITE)
		for state in ["normal", "hover", "pressed"]:
			var style := tab.get_theme_stylebox(state) as StyleBoxFlat
			style.border_color = GOLD
			style.border_width_bottom = 3
	else:
		_style(tab, PANEL, HOVER, LIGHT)

func checkout(button: Button) -> void:
	_style(button, GOLD, Color("ebcb8b"), HEADER)

func feedback(label: Label, message: String, success: bool = false) -> void:
	label.text = message
	label.add_theme_color_override("font_color", GREEN if success else RED)

func _build_catalog() -> void:
	_wallet = frame(_sheet, "Armory")
	for key in PAGES:
		var title := "Extra kits" if key == "Kits" else str(key)
		page_buttons[key] = _button(_sheet, key, title, Rect2(0, 64, 158, 54), _select_page.bind(key), 21)
	_ledger = _label(_sheet, Rect2(24, 129, 203, 40), "", 21, INK, true)
	_count_label = _label(_sheet, Rect2(199, 129, 269, 40), "", 19, FADED, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_pager = Control.new()
	_place(_sheet, _pager, Rect2(193, 129, 275, 40))
	previous_page = _button(_pager, "PreviousPage", "<", Rect2(0, 0, 47, 40), _turn.bind(-1), 23)
	_page_count = _label(_pager, Rect2(52, 0, 91, 40), "", 20, INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	next_page = _button(_pager, "NextPage", "Next  ›", Rect2(148, 0, 127, 40), _turn.bind(1), 18)
	_target_control = Control.new()
	_place(_sheet, _target_control, Rect2(24, 129, 444, 40))
	_label(_target_control, Rect2(0, 0, 76, 40), "FIT TO", 19, FADED, true)
	_previous = _button(_target_control, "PreviousGun", "<", Rect2(79, 0, 42, 40), _cycle.bind(-1), 23)
	_target_label = _label(_target_control, Rect2(125, 0, 273, 40), "", 20, INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	target_next = _button(_target_control, "NextGun", ">", Rect2(402, 0, 42, 40), _cycle.bind(1), 23)
	for i in ROWS_PER_PAGE:
		var row := _button(_sheet, "Entry%d" % (i + 1), "", Rect2(24, 178 + i * 61, 444, 56), _select_row.bind(i))
		var stripe := _rect(row, Rect2(0, 0, 6, 56), GOLD)
		var mat := _rect(row, Rect2(12, 5, 81, 46), PLATE)
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_place(mat, icon, Rect2(4, 3, 73, 40))
		var title := _label(row, Rect2(106, 0, 224, 30), "", 22, INK, true)
		var slot := _label(row, Rect2(106, 28, 238, 26), "", 17, FADED)
		var price := _label(row, Rect2(334, 0, 95, 56), "", 22, INK, true, HORIZONTAL_ALIGNMENT_RIGHT)
		_rows.append({"button":row, "stripe":stripe, "title":title, "slot":slot, "price":price, "icon":icon, "mat":mat})
	_build_night_guide()
	_product = Control.new()
	_place(_sheet, _product, Rect2(Vector2.ZERO, SHEET))
	_rect(_product, Rect2(486, 132, 650, 405), CARD)
	_empty = Control.new()
	_place(_sheet, _empty, Rect2(24, 132, 1112, 405))
	_rect(_empty, Rect2(0, 0, 1112, 405), CARD)
	# A simple three-round inventory glyph, visible before the first purchase.
	for i in 3:
		var x := 510 + 34 * i
		_rect(_empty, Rect2(x, 87, 24, 50), PLATE)
		_rect(_empty, Rect2(x + 5, 69, 14, 18), INK)
		_rect(_empty, Rect2(x, 127, 24, 5), GOLD)
	_label(_empty, Rect2(0, 153, 1112, 48), "No compatible weapon carried", 32, INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	_label(_empty, Rect2(0, 207, 1112, 40), "Pick up a gun or choose a kit to see matching ammo here.", 22, FADED, false, HORIZONTAL_ALIGNMENT_CENTER)
	_button(_empty, "StarterKits", "KITS", Rect2(344, 271, 200, 52), _starter_kits, 21)
	_button(_empty, "Browse", "WEAPONS", Rect2(568, 271, 200, 52), _select_page.bind("Weapons"), 21)

func _starter_kits() -> void:
	close()
	manager.desk.select("Kits")

func _build_night_guide() -> void:
	_night_guide = Control.new()
	_night_guide.name = "NightControls"
	_place(_sheet, _night_guide, Rect2(24, 342, 444, 188))
	_night_guide.hide()
	_rect(_night_guide, Rect2(0, 0, 444, 1), RULE)
	_label(_night_guide, Rect2(0, 6, 400, 30), "IN THE FIELD", 16, FADED, true)
	for i in 2:
		var top := 43 + 66 * i
		_rect(_night_guide, Rect2(0, top, 48, 48), SELECTED)
		_label(_night_guide, Rect2(0, top, 48, 48), ["N", "L"][i], 24, WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
		_label(_night_guide, Rect2(62, top - 4, 335, 27), ["Night vision", "Weapon flashlight"][i], 19, INK, true)
		_label(_night_guide, Rect2(62, top + 22, 335, 28), ["On  /  Off", "On  /  Off  /  Auto when aiming"][i], 17, GREEN)

func _build_details() -> void:
	_title = _label(_product, Rect2(504, 341, 294, 45), "", 30, INK, true)
	_subtitle = _label(_product, Rect2(798, 341, 320, 45), "", 19, FADED, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_details = _label(_product, Rect2(504, 386, 614, 74), "", 20, LIGHT)
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_rect(_product, Rect2(504, 463, 614, 1), RULE)
	_fit = _label(_product, Rect2(504, 467, 614, 64), "", 20, FADED, true)
	_stats = Control.new()
	_place(_product, _stats, Rect2(504, 469, 614, 63))
	for i in 4:
		var x := 157 * i
		if i > 0:
			_rect(_stats, Rect2(x - 15, 5, 1, 48), RULE)
		var key := _label(_stats, Rect2(x, 0, 137, 25), "", 17, FADED, true)
		var value := _label(_stats, Rect2(x, 22, 137, 35), "", 23, INK, true)
		_metrics.append({"key":key, "value":value})
	_back = _button(_sheet, "Back", "‹  Back", Rect2(24, 562, 150, 52), close, 20)
	_style(_back, PANEL, HOVER, WHITE, RULE)
	_close_hint = _label(_sheet, Rect2(191, 562, 191, 52), "", 18, LIGHT, true)
	_notice = _label(_sheet, Rect2(384, 555, 421, 65), "", 20, WHITE, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	order_button = _button(_sheet, "Order", "Buy", Rect2(825, 562, 311, 52), _order, 22)
	checkout(order_button)
	# Keep discard away from checkout so a second click cannot undo a purchase.
	remove_button = _button(_sheet, "Remove", "Remove part", Rect2(390, 562, 177, 52), _remove, 20)
	_style(remove_button, PANEL, HOVER, RED, RULE)
	remove_button.hide()

# The original panel has fixed margins. On narrow or ultrawide displays
# center both views in the viewport while leaving room for the native HUD.
func place_sheet(sheet: Control, bounds: Rect2) -> void:
	var area := bounds.size
	if buy.clip_contents:
		area = size.min(area)
	else:
		area.x *= 0.95
		area.y -= minf(144.0, area.y * 0.25)
	var ratio := minf(area.x / SHEET.x, area.y / SHEET.y)
	sheet.scale = Vector2.ONE * ratio
	sheet.position = ((bounds.size - SHEET * ratio) * 0.5).round()

func _layout() -> void:
	if not is_instance_valid(_blocker) or not is_inside_tree():
		return
	var bounds := get_global_transform_with_canvas().affine_inverse() * get_viewport().get_visible_rect()
	_blocker.position = bounds.position
	_blocker.size = bounds.size
	place_sheet(_sheet, bounds)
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
	open_page("Kits")

func open_page(key: String) -> void:
	_page = key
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
	var step := floori(1120.0 / (PAGES.size() if has_kits else PAGES.size() - 1))
	var offset := 20
	for key in PAGES:
		var tab: Button = page_buttons[key]
		if tab.visible:
			tab.position.x = offset
			tab.size.x = step
			offset += step
	_targets = manager.targets()
	if _target_index() < 0:
		target_path = "" if _targets.is_empty() else _targets.front().path
	var close_key: String = SaveSystem.get_keybind_name(SaveSystem.keybind_show_buy_menu)
	_fit_text(_close_hint, "[ %s ]  Close" % close_key, 17)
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
	# Re-query carried guns when opening Ammo, including after an equip RPC.
	if page == "Ammo":
		_stock = manager.stock()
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
	if _items.is_empty() and page != "Ammo":
		close()
		return
	for key in PAGES:
		tab_style(page_buttons[key], key == page)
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
	return _page not in ["Kits", "Weapons", "Ammo"] and id != "nvg"

func _path(id: String = "") -> String:
	return target_path if _needs_gun(selected_id if id.is_empty() else id) else ""

func _slot_text(item: Dictionary, reason: String) -> String:
	var slot: String = item.slot
	if item.page == "Ammo":
		return "%s  /  %d carried" % [slot, item.count]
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
	_empty.visible = _items.is_empty()
	_product.visible = not _empty.visible
	order_button.visible = not _empty.visible
	remove_button.hide()
	_notice.position.x = 384
	_notice.size.x = 421
	_target_control.visible = _needs_gun(selected_id)
	_night_guide.visible = _page == "Night"
	_pager.visible = _starts.size() > 1
	_ledger.visible = not _empty.visible and not _target_control.visible
	_count_label.visible = _ledger.visible and not _pager.visible
	if _empty.visible:
		selected_id = ""
		order_button.disabled = true
		_notice.text = ""
		_clear_model()
		for row in _rows:
			row.button.hide()
		return
	var number := _starts.find(_first) + 1
	var count := _row_count()
	previous_page.disabled = _first == 0
	next_page.disabled = number == _starts.size()
	var upcoming := "" if next_page.disabled else _section(_items[_starts[number]])
	next_page.text = "Premium ›" if upcoming == "Premium" else "Next  ›"
	_page_count.text = "%d / %d" % [number, _starts.size()]
	var index := _target_index()
	_fit_text(_target_label, "No weapon" if index < 0 else _targets[index].title, 20)
	_previous.disabled = _targets.size() < 2
	target_next.disabled = _previous.disabled
	var section := _section(_items[_first])
	_ledger.text = "YOUR WEAPONS" if _page == "Ammo" else section.to_upper()
	_count_label.text = "PRICE"
	if _page == "Kits":
		_count_label.text = "Kits this round    %d" % manager.kit_count()
	var spacing := 61 if count > 5 else 72
	for i in _rows.size():
		var row: Dictionary = _rows[i]
		row.button.visible = i < count
		if not row.button.visible:
			continue
		var height := spacing - 5
		row.button.position.y = 178 + i * spacing
		row.button.size.y = height
		row.stripe.size.y = height
		row.title.position.y = 0 if spacing == 61 else 5
		row.slot.position.y = 28 if spacing == 61 else 33
		row.mat.position.y = (height - 46) / 2.0
		row.price.size.y = height
		var item: Dictionary = _items[_first + i]
		var active: bool = selected_id == item.id
		row.stripe.visible = active
		row.icon.texture = manager.icon(item.id)
		_style(row.button, SELECTED if active else CARD, SELECTED if active else HOVER, WHITE)
		_fit_text(row.title, item.title, 22)
		var reason: String = manager.reason(item.id, _path(item.id))
		_fit_text(row.slot, _slot_text(item, reason), 18)
		_fit_text(row.price, "FREE" if item.price == 0 else _money(item.price), 22)
		row.title.add_theme_color_override("font_color", WHITE if active else INK)
		var slot_color := GREEN if reason in ["Already fitted", "Already equipped"] else FADED
		row.slot.add_theme_color_override("font_color", LIGHT if active else slot_color)
		row.price.add_theme_color_override("font_color", GOLD if active else (RED if item.price > balance else INK))
		if active:
			_product_info(item)
			order_button.disabled = _waiting or not reason.is_empty()
			var action := "Buy"
			if _page == "Kits": action = "Add kit"
			if _page == "Ammo": action = "Buy spare"
			order_button.text = "Ordering…" if _waiting else action + "     ·     " + _money(item.price)
			if reason == "Already fitted":
				remove_button.show()
				remove_button.disabled = _waiting
				_notice.position.x = 580
				_notice.size.x = 225
				order_button.text = "Fitted     ·     No refund"
				feedback(_notice, "Already fitted", true)
			elif reason.is_empty():
				_notice.add_theme_color_override("font_color", LIGHT)
				_notice.text = _money(balance - item.price) + " left after purchase"
			else:
				feedback(_notice, reason)
			_show_model()

func _product_info(item: Dictionary) -> void:
	_stats.visible = item.id in manager.Catalog.WEAPONS
	_fit.visible = not _stats.visible
	if not _stats.visible:
		_title.size.x = 614
		_subtitle.text = ""
		_fit_text(_title, item.title + "  /  " + item.slot if item.page == "Ammo" else item.title, 30)
		_fit_description(item.desc)
		_fit_text(_fit, item.fit, 20)
		return
	_title.size.x = 294
	_fit_text(_title, item.title, 30)
	var weapon: Dictionary = manager.Catalog.WEAPONS[item.id]
	var handling: Dictionary = manager.Catalog.Handling.PATTERNS[item.id]
	_fit_text(_subtitle, item.fit.trim_prefix(item.title + "  /  "), 19)
	_fit_description(item.summary + "\n" + handling.feel)
	var fields := ["SPREAD", "RECOIL", "RECOVERY", "FIRE RATE" if weapon.auto else "INTERVAL"]
	var cadence := "%d rpm" % roundi(60.0 / weapon.interval) if weapon.auto else "%.3f s" % weapon.interval
	var values := [str(weapon.spread) + "°", str(weapon.recoil), "%.2f s" % handling.reset, cadence]
	for i in _metrics.size():
		_metrics[i].key.text = fields[i]
		_metrics[i].value.text = values[i]

func _order() -> void:
	if _waiting or order_button.disabled or not _blocker.visible or not manager.available():
		return
	if not manager.reason(selected_id, _path()).is_empty():
		refresh()
		return
	_waiting = true
	order_button.disabled = true
	order_button.text = "Ordering…"
	manager.order(selected_id, _path())

func _remove() -> void:
	if _waiting or remove_button.disabled or not remove_button.is_visible_in_tree() or not manager.available():
		return
	if not manager.reason(selected_id, _path(), true).is_empty():
		refresh()
		return
	_waiting = true
	remove_button.disabled = true
	manager.order(selected_id, _path(), true)

func _receipt(message: String, ok: bool) -> void:
	_waiting = false
	if not _blocker.visible:
		return
	refresh()
	feedback(_notice, message, ok)

func _build_preview() -> void:
	# An isolated world and one-shot rendering keep inspection out of level physics.
	var board := DrawingBoard.new()
	_place(_product, board, Rect2(486, 132, 650, 204))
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
	_rect(board, Rect2(22, 160, 128, 27), Color("19242cbe"))
	_rotate_hint = _label(board, Rect2(22, 160, 128, 27), "Drag to rotate", 16, WHITE, false, HORIZONTAL_ALIGNMENT_CENTER)

func _light(angle: Vector3, color: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angle
	light.light_color = color
	light.light_energy = energy
	_viewport.add_child(light)

func _clear_model() -> void:
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_preview.hide()
	_rotate_hint.hide()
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
	# Stock magazines use a horizontal local axis. Turn the preview upright
	# without affecting the in-game item or Field Kit's own ammo models.
	if selected_id.begins_with("magazine_") and not selected_id.begins_with("magazine_fk_"):
		_model.rotate(Vector3.BACK, PI / 2.0)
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
	_rotate_hint.show()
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
	# Refill box labels are on different faces in the native scenes.
	match selected_id:
		"nvg": return Vector3(12, -60, 0)
		"magazine_revolver": return Vector3(45, -122, -22)
		"magazine_hunter": return Vector3(8, -14, 82)
		"magazine_izh": return Vector3(13, 54, 0)
		_: return Vector3(12, -20, 0)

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
