extends Node

# Called as the BankRaid autoload before the lobby creates its map/mode pickers.
# Both peers append at the same index. The normal version check prevents a
# stock peer from interpreting the new index as an existing map.
func _ready() -> void:
	var folder := (get_script() as Script).resource_path.get_base_dir()
	var ref := LevelReference.new()
	ref.name = "Sperm Bank"
	ref.description = "Fight for the bank and its vault."
	ref.level_path = folder.path_join("bank.tscn")
	ref.is_atkdef = true
	ref.is_arena = true
	ref.is_vip = false
	var thumb := folder.get_base_dir().path_join("Local/thumbnail.png")
	if FileAccess.file_exists(thumb):
		var img := Image.load_from_file(thumb)
		if img != null and not img.is_empty():
			var side := mini(img.get_width(), img.get_height())
			img = img.get_region(Rect2i((img.get_width()-side)/2, (img.get_height()-side)/2, side, side))
			img.resize(64, 64, Image.INTERPOLATE_LANCZOS)
			ref.thumbnail = ImageTexture.create_from_image(img)
	Globals.level_references.append(ref)
	load(folder.path_join("register_mode.gd")).new().register(folder)
	ProjectSettings.set_setting("application/config/version", "1.0.6-bankraid1")
	print("[Bank Raid] Registered ", ref.name, " at map index ", Globals.level_references.find(ref))

	while not is_instance_valid(Globals.main) or not Globals.main.is_node_ready():
		await get_tree().process_frame
	# Hidden is the game's friends-only setting. Local offline hosting is
	# unaffected and starting the unmodified game restores the normal options.
	var host = Globals.main.main_menu.MenuTabContainer.get_tab_control(MainMenu.MENUTAB.HOST)
	for button in [host.modded_checkbutton, host.hidden_checkbutton]:
		button.button_pressed = true
		button.disabled = true
	print("[Bank Raid] Host menu ready / private modded lobby settings applied")
