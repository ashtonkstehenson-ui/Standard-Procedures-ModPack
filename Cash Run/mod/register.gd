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
	var host = Globals.main.main_menu.MenuTabContainer.get_tab_control(MainMenu.MENUTAB.HOST)
	for check in [host.modded_checkbutton, host.hidden_checkbutton]:
		check.button_pressed = true
		check.disabled = true
