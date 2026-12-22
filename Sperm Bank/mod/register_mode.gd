extends RefCounted


func register(folder: String) -> void:
	if Globals.object_list.has("bank_case"):
		return
	var mode := GamemodeReference.new()
	mode.gamemode_scene = load(folder.path_join("raid.tscn"))
	var case_scene := load(folder.path_join("case.tscn")) as PackedScene
	if not case_scene or not mode.gamemode_scene:
		push_error("[Bank Raid] Mode scenes unavailable.")
		return
	mode.name = "BANK RAID"
	mode.description = "Extract a marked briefcase or eliminate the guards. SMOG wins by stopping all raiders or holding until time expires. Other maps use test objectives."
	mode.compatable_with_atkdef = true
	mode.compatable_with_arena = false
	mode.compatable_with_vip = false
	mode.default_round_length = 300
	mode.default_starting_cash = 1000
	mode.default_target_profits = 7500
	mode.other_settings = {"Team Differences": true, "Melee Kits": false, "Free Market Kits": false}
	mode.other_settings_descriptions = ["Team-specific kits.", "Melee loadouts.", "Free Market loadouts."]
	Globals.object_list["bank_case"] = case_scene
	Globals.gamemode_references.append(mode)
	print("[Bank Raid] Registered mode ", Globals.gamemode_references.find(mode))
