extends Node

# Register before the lobby constructs its list. Every participant uses the same
# extra index, and the stock version check keeps unmodified peers out.
func _ready() -> void:
	var with_bank := ProjectSettings.has_setting("autoload/BankRaid")
	if with_bank and not Globals.object_list.has("bank_case"):
		push_error("Load Sperm Bank before Cash Run using the combined launcher.")
		get_tree().quit(1)
		return
	var folder := (get_script() as Script).resource_path.get_base_dir()
	var mode_scene := load(folder.path_join("cash_run.tscn")) as PackedScene
	var bag_scene := load(folder.path_join("sealed_bag.tscn")) as PackedScene
	if not mode_scene or not bag_scene:
		push_error("Cash Run could not load its scenes.")
		get_tree().quit(1)
		return
	var mode := GamemodeReference.new()
	mode.name = "CASH RUN"
	mode.description = "SMOG guards the sealed cash bag inside the blue zone. Zelenomash must carry it back to their own spawn before time runs out."
	mode.compatable_with_arena = false
	mode.compatable_with_atkdef = true
	mode.compatable_with_vip = false
	mode.default_round_length = 300
	mode.default_starting_cash = 1000
	mode.default_target_profits = 7500
	mode.gamemode_scene = mode_scene
	mode.other_settings = {"Team Differences": true, "Melee Kits": false, "Free Market Kits": false}
	mode.other_settings_descriptions = ["Use team-specific kits.", "Use melee loadouts.", "Use Free Market loadouts."]
	Globals.object_list["cash_run_bag"] = bag_scene
	Globals.gamemode_references.append(mode)
	# A combined lobby has an extra level and BANK RAID precedes CASH RUN.
	var version := "1.0.6-bankcash1" if with_bank else "1.0.6-cashrun1"
	ProjectSettings.set_setting("application/config/version", version)
	print("[Cash Run] Registered mode ", Globals.gamemode_references.find(mode))
	while not is_instance_valid(Globals.main) or not Globals.main.is_node_ready():
		await get_tree().process_frame
	var tabs: TabContainer = Globals.main.main_menu.MenuTabContainer
	var host = tabs.get_tab_control(MainMenu.MENUTAB.HOST)
	for check in [host.modded_checkbutton, host.hidden_checkbutton]:
		check.button_pressed = true
		check.disabled = true
	_show_title(tabs.get_tab_control(MainMenu.MENUTAB.MAIN), with_bank)
	var lobby = Globals.main.lobby_menu
	_pin_row(lobby.gamemode_picker_vbox, mode.name, 0)
	if with_bank:
		_pin_row(lobby.gamemode_picker_vbox, "BANK RAID", 1)
		_pin_row(lobby.level_picker_vbox, "Sperm Bank", 0)

# The main tab has a gap between the logo and HOST. Parenting the label to
# this tab hides it automatically when opening the host settings or lobby.
func _show_title(tab: Control, with_bank: bool) -> void:
	var title := Label.new()
	title.name = "CashRunTitle"
	title.text = "CASH RUN  +  SPERM BANK" if with_bank else "CASH RUN"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color("ffcb60"))
	var bar := StyleBoxFlat.new()
	bar.bg_color = Color("090d12ee")
	bar.border_color = Color("ffcb60")
	bar.border_width_left = 2
	bar.border_width_right = 2
	title.add_theme_stylebox_override("normal", bar)
	tab.add_child(title)
	title.set_anchors_preset(Control.PRESET_CENTER)
	title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var half_width := 138 if with_bank else 68
	title.offset_left = -half_width
	title.offset_right = half_width
	title.offset_top = -129
	title.offset_bottom = -101

# Native buttons already bind the correct reference. Reorder their display
# only, leaving Globals' reference arrays and all network indices unchanged.
func _pin_row(list: VBoxContainer, caption: String, index: int) -> void:
	for row in list.get_children():
		if row.select_button.text == caption:
			list.move_child(row, index)
			return
