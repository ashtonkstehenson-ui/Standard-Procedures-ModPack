extends Node
## Last autoload in the seven-map pack. The menu reads Globals just once.
## Register in manifest order and reorder only the visual rows afterwards.

const RESERVED := ["1.0.7", "1.0.7-cashrun1", "1.0.7-bankraid1", "1.0.7-bankcash1", "1.0.7-bankcash2", "1.0.7-cashrun2"]
var entries: Array[LevelReference] = []

func _ready() -> void:
	var folder := (get_script() as Script).resource_path.get_base_dir()
	var root := folder.get_base_dir()
	var scene := folder.path_join("map.tscn")
	if not Globals.object_list.has("cash_run_bag") or not Globals.object_list.has("bank_case"):
		_fail("Load BankRaid, CashRun and MapPack in order.")
		return
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(root.path_join("maps.json")))
	if not manifest is Dictionary or not manifest.get("maps") is Array or manifest.maps.size() != 12:
		_fail("Missing map list in maps.json.")
		return
	var version := str(manifest.get("version", "")).strip_edges()
	if version.is_empty() or version in RESERVED:
		_fail("Choose a distinct combined pack version.")
		return
	var ids := {}
	var names := {}
	for existing in Globals.level_references:
		if existing:
			names[existing.name.to_lower()] = true
	var allowed := RegEx.new()
	allowed.compile("^[A-Za-z0-9][A-Za-z0-9_-]*$")
	for row in manifest.maps:
		if not row is Dictionary:
			_fail("Invalid map entry.")
			return
		var id := str(row.get("id", ""))
		var title := str(row.get("name", "")).strip_edges()
		if not allowed.search(id) or ids.has(id.to_lower()) or title.is_empty() or names.has(title.to_lower()):
			_fail("Invalid or duplicate map ID or name: " + id + " / " + title)
			return
		var path := root.path_join("Maps").path_join(id)
		for file in ["mission.json", "scene.json", "scene.bin"]:
			if not FileAccess.file_exists(path.path_join(file)):
				_fail("Missing file " + id + "/" + file)
				return
		var ref := LevelReference.new()
		ref.name = title
		ref.description = str(row.get("description", ""))
		ref.level_path = scene
		ref.is_atkdef = true
		ref.is_arena = false
		ref.is_vip = id in ["tower","saloon","gas","house","professional","trainheist"]
		ref.set_meta("map_pack_id", id)
		ref.set_meta("map_pack_path", path)
		ref.thumbnail = _thumbnail(path.path_join("thumbnail.png"))
		entries.append(ref)
		ids[id.to_lower()] = true
		names[title.to_lower()] = true
	var recovery := preload("recovery.gd").new()
	recovery.name = "Recovery"
	add_child(recovery)
	for ref in entries:
		print("[Map Pack] Map ", Globals.level_references.size(), " / ", ref.name)
		Globals.level_references.append(ref)
	ProjectSettings.set_setting("application/config/version", version)
	print("[Map Pack] Combined version ", version, " / ", entries.size(), " maps")
	while not is_instance_valid(Globals.main) or not Globals.main.is_node_ready():
		await get_tree().process_frame
	# The CashRun autoload creates the title on the first menu frame.
	await get_tree().process_frame
	_setup_menu()

func _fail(message: String) -> void:
	push_error("[Map Pack] " + message)
	get_tree().quit(1)

func _thumbnail(path: String) -> Texture2D:
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	if not img or img.is_empty():
		return null
	var side := mini(img.get_width(), img.get_height())
	var crop := Rect2i((img.get_width() - side) / 2, (img.get_height() - side) / 2, side, side)
	img = img.get_region(crop)
	img.resize(64, 64, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)

func _setup_menu() -> void:
	var tabs: TabContainer = Globals.main.main_menu.MenuTabContainer
	var host = tabs.get_tab_control(MainMenu.MENUTAB.HOST)
	for toggle in [host.modded_checkbutton, host.hidden_checkbutton]:
		toggle.button_pressed = true
		toggle.disabled = true
	var main_tab := tabs.get_tab_control(MainMenu.MENUTAB.MAIN)
	var title := main_tab.get_node_or_null("CashRunTitle") as Label
	if not title:
		title = Label.new()
		title.name = "CashRunTitle"
		main_tab.add_child(title)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 20)
		title.add_theme_color_override("font_color", Color("ffcb60"))
		title.set_anchors_preset(Control.PRESET_CENTER)
		title.offset_top = -129
		title.offset_bottom = -101
	title.text = "CASH RUN  +  13 MAPS"
	title.offset_left = -163
	title.offset_right = 163
	var lobby = Globals.main.lobby_menu
	var levels: VBoxContainer = lobby.level_picker_vbox
	for row in levels.get_children():
		var index := entries.find(row.level_reference)
		if row.level_reference.name == "Sperm Bank": index = entries.size()
		if index != -1:
			# Keep the larger list compact in the scroll panel.
			row.custom_minimum_size.y = 36.0
			row.thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			row.thumbnail.custom_minimum_size = Vector2(40,40)
			row.select_button.custom_minimum_size.y = 36.0
			var group := row.get_node("HBoxContainer") as HBoxContainer
			group.custom_minimum_size.y = 36.0
			group.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			levels.move_child(row, index)
	for row in lobby.gamemode_picker_vbox.get_children():
		if row.select_button.text == "CASH RUN":
			lobby.gamemode_picker_vbox.move_child(row, 0)
			break
	print("[Map Pack] Private lobby and map picker ready.")
