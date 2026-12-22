extends Node

# Append after the seven-map pack. The order of these references is part of
# the game protocol. Only move the presentation rows once the menu exists.
const TeamSpawns := preload("team_spawns.gd")
const ORDER := ["DEFUSAL", "GUN GAME", "CASH RUN", "BANK RAID"]
const VERSION := "1.0.6-cr7maps141"

func _ready() -> void:
	if ProjectSettings.get_setting("application/config/version") != VERSION or not has_node("/root/MapPack"):
		push_error("[Game Modes] Load the matching MapPack first.")
		get_tree().quit(1)
		return
	# The engine reads this before autoloads start. Only report the effective
	# value here. The launcher owns the startup configuration.
	print("[Game Modes] Windows mouse fix active: ", ProjectSettings.get_setting("input_devices/compatibility/windows/disable_raw_event_bulk_processing", false))
	var folder := (get_script() as Script).resource_path.get_base_dir()
	TeamSpawns.register(folder)
	var bomb := GamemodeReference.new()
	bomb.name = ORDER[0]
	bomb.description = "Zelenomash plants at A or B. SMOG has 40 seconds to defuse. Hold Y inside the ring. One life each."
	bomb.gamemode_scene = load(folder.path_join("defusal.tscn"))
	bomb.compatable_with_atkdef = true
	bomb.compatable_with_arena = false
	bomb.default_round_length = 180
	bomb.default_starting_cash = 1000
	bomb.default_target_profits = 7500
	bomb.other_settings = {"Team Differences": true, "Melee Kits": false, "Free Market Kits": false}
	bomb.other_settings_descriptions = ["Use team-specific kits.", "Use melee loadouts.", "Use Free Market loadouts."]

	var guns := GamemodeReference.new()
	guns.name = ORDER[1]
	guns.description = "Free for all. Score a kill with each assigned weapon to advance. Finish the last weapon first to win."
	guns.gamemode_scene = load(folder.path_join("gun_game.tscn"))
	guns.compatable_with_atkdef = true
	guns.compatable_with_arena = true
	guns.default_round_length = 600
	guns.default_starting_cash = 0
	guns.default_target_profits = 1000
	for mode in [bomb, guns]:
		if not mode.gamemode_scene or not mode.gamemode_scene.can_instantiate():
			push_error("[Game Modes] Cannot load " + mode.name)
			get_tree().quit(1)
			return
		Globals.gamemode_references.append(mode)
		print("[Game Modes] Registered ", mode.name, " at ", Globals.gamemode_references.find(mode))

	while not is_instance_valid(Globals.main) or not Globals.main.is_node_ready():
		await get_tree().process_frame
	Globals.main.world.level_spawner.child_entered_tree.connect(TeamSpawns.on_level)
	await get_tree().process_frame
	# MapPack finishes configuring the seven level rows on the first frame.
	var lobby = Globals.main.lobby_menu
	var list: VBoxContainer = lobby.gamemode_picker_vbox
	for caption in ORDER:
		for row in list.get_children():
			if row.select_button.text == caption:
				list.move_child(row, ORDER.find(caption))
				break
	# Moving the six Intruder rows pushes Sperm Bank below the stock maps.
	# Pin it last so all seven community maps fit at 1280 x 720.
	var levels: VBoxContainer = lobby.level_picker_vbox
	for row in levels.get_children():
		if row.level_reference.name == "Sperm Bank":
			levels.move_child(row, 6)
			break
	var tab = Globals.main.main_menu.MenuTabContainer.get_tab_control(MainMenu.MENUTAB.MAIN)
	var title: Label = tab.get_node("CashRunTitle")
	title.text = "CASH RUN   /   4 MODES   /   7 MAPS"
	title.offset_left = -201
	title.offset_right = 201
