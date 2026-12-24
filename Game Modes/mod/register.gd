extends Node

# Append after the seven-map pack. The order of these references is part of
# the game protocol. Only move the presentation rows once the menu exists.
const Spacing = preload("spawn_spacing.gd")
const TeamSpawns := preload("team_spawns.gd")
const ORDER := ["DEFUSAL", "GUN GAME", "CASH RUN", "BANK RAID"]
const VERSION := "1.0.7-cr13maps1141"

const Rules = preload("match_rules.gd")
const RuleSpawner = preload("rule_spawner.gd")
var saved := {}
const RulesMenu = preload("rules_menu.gd")
const RoundGear := preload("round_gear.gd")
const SetupWeapons := preload("setup_weapons.gd")
const FreeplayItems = preload("freeplay.gd")
var freeplay := FreeplayItems.new()
var editor

func set_rules(caption: String, values: Dictionary) -> void:
	if not Network.is_host:
		return
	var draft := Rules.defaults(caption) if values.is_empty() else get_rules(caption)
	draft.merge(values, true)
	saved[caption] = Rules.normalize(caption, draft)

func get_rules(caption: String) -> Dictionary:
	return Rules.normalize(caption, saved.get(caption))

func attach_rules(caption: String, settings: Dictionary) -> void:
	settings.other_settings[Rules.KEY] = get_rules(caption)

# Cash Run and Bank Raid can still run as standalone mods.
func spawn_pool(mode: GamemodeManager, id: int, requested: Array) -> Array:
	return Spacing.pool(mode, id, requested)

func match_rules(mode: GamemodeManager) -> Dictionary:
	return Rules.resolve(mode)

func _watch_level(node: Node) -> void:
	if node is Level:
		node.child_entered_tree.connect(_watch_mode)

# The native player removes the next action label from its queue after
# processing a swap or reload. Free that detached label once removal finishes.
func _watch_player(node: Node) -> void:
	if node is Player:
		var queue := node.get_node_or_null("CanvasLayer/queue_vbox")
		if queue and not queue.child_exiting_tree.is_connected(_release_action):
			queue.child_exiting_tree.connect(_release_action, CONNECT_DEFERRED)

func _release_action(child: Node) -> void:
	if is_instance_valid(child) and child is Label and not child.get_parent():
		child.queue_free()

# The native item list builds a temporary 3D scene per entry. It never adds
# those previews to the tree, so removing the menu cannot release them.
# Keep the original buttons, icons, filters, colours and input handlers.
class ItemPreview extends SpawnableListing:
	func setup(id: String) -> String:
		if id.begins_with("fk_") or id.begins_with("magazine_fk_"):
			return get_node("/root/GameModes/FreeplayItems").setup_item(self, id)
		var preview: Node3D = Globals.object_list[id].instantiate()
		var ammunition := ""
		if not is_instance_valid(preview):
			queue_free()
			return ammunition
		if preview.is_in_group("magazine") and id != "vog_grenade":
			queue_free()
		else:
			icon_texturerect.texture = Globals.get_item_inventory_icon(id)
			text = preview.inventory_name if preview is Item else id.capitalize()
			keywords.append(id)
			if preview is Item:
				keywords.append(text)
			if preview is Melee:
				keywords.append("melee")
			if preview is Medicine:
				keywords.append("medicine")
			if preview is Weapon:
				keywords.append("weapon")
				if not preview.valid_magazine_ids.is_empty():
					ammunition = preview.valid_magazine_ids.front()
			set_color(preview)
			if not preview is PhysicsObject:
				queue_free()
		preview.free()
		return ammunition

func _prepare_listing(button: Node) -> void:
	if button is SpawnableListing:
		button.set_script(ItemPreview)

func _watch_mode(node: Node) -> void:
	if not node is GamemodeManager:
		return
	node.phase_started.connect(SetupWeapons.phase_changed)
	# Called before the mode's children enter the tree. Only observe this
	# menu's list so the hook also goes away when the match ends.
	for box in node.find_children("spawnable_item_box", "HFlowContainer", true, false):
		box.child_entered_tree.connect(_prepare_listing)
		if node is GamemodeFreeplay:
			box.set_meta("fk_freeplay", true)
			node.ready.connect(freeplay.add_actions.bind(node, box), CONNECT_ONE_SHOT)
	if node.gamemode_reference in Globals.gamemode_references:
		Rules.resolve(node)
		if node.gamemode_reference.name in Rules.BUY_MODES:
			node.ready.connect(RoundGear.install.bind(node), CONNECT_ONE_SHOT)
		if node.gamemode_reference.name in Spacing.SCATTERED:
			Spacing.prepare_arena(node.level)

func _ready() -> void:
	if ProjectSettings.get_setting("application/config/version") != VERSION or not has_node("/root/MapPack"):
		push_error("[Game Modes] Load the matching MapPack first.")
		get_tree().quit(1)
		return
	# The engine reads this before autoloads start. Only report the effective
	# value here. The launcher owns the startup configuration.
	print("[Game Modes] Windows mouse fix active: ", ProjectSettings.get_setting("input_devices/compatibility/windows/disable_raw_event_bulk_processing", false))
	freeplay.name = "FreeplayItems"
	add_child(freeplay)
	var folder := (get_script() as Script).resource_path.get_base_dir()
	TeamSpawns.register(folder)
	var bomb := GamemodeReference.new()
	bomb.name = ORDER[0]
	bomb.description = "Zelenomash plants at A or B. SMOG must defuse before detonation. Hold Y inside the ring. One life each."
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
	guns.description = "Free for all. Score kills with your assigned weapon to advance. Finish the last weapon first to win."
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
	var spawner = Globals.main.world.level_spawner
	# At title startup the native level spawner is idle, before any menu
	# selections, level load request, or spawned object exists.
	spawner.set_script(RuleSpawner)
	spawner.child_entered_tree.connect(_watch_level)
	Globals.main.world.object_spawner.child_entered_tree.connect(SetupWeapons.observe)
	# Extend the idle native bullet spawner before any pooled shots exist.
	var bullets := Globals.main.world.bullet_spawner
	var bullet_channel := bullets.channel
	bullets.set_script(SetupWeapons)
	bullets.channel = bullet_channel
	get_tree().node_added.connect(_watch_player)
	spawner.child_entered_tree.connect(TeamSpawns.on_level)
	Signalbuffer.human_spawned.connect(Rules.on_spawn)
	await get_tree().process_frame
	# MapPack finishes configuring the seven level rows on the first frame.
	var lobby = Globals.main.lobby_menu
	editor = RulesMenu.new()
	editor.setup(self, lobby)
	var list: VBoxContainer = lobby.gamemode_picker_vbox
	for caption in ORDER:
		for row in list.get_children():
			if row.select_button.text == caption:
				list.move_child(row, ORDER.find(caption))
				break
	# Put Workshop rows first in the scroll list, preserving network IDs.

	var levels: VBoxContainer = lobby.level_picker_vbox
	var order := ["tower","saloon","house","professional","trainheist","gas",
		"mountainside","riverside","cliffside","headquarters","tutorial","cleanlevel3","spermbank"]
	for slot in order.size():
		for row in levels.get_children():
			var ref: LevelReference = row.level_reference
			var key := "spermbank" if ref.name=="Sperm Bank" else str(ref.get_meta("map_pack_id",""))
			if key==order[slot]:
				levels.move_child(row,slot)
				break
	var tab = Globals.main.main_menu.MenuTabContainer.get_tab_control(MainMenu.MENUTAB.MAIN)
	var title: Label = tab.get_node("CashRunTitle")
	title.text = "CASH RUN   /   4 MODES   /   13 MAPS   /   DOUBLE STITCH   /   FIELD KIT"
	title.offset_left = -394
	title.offset_right = 394
