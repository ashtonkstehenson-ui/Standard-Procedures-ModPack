extends Node
## Test autoload for a disposable copy with DoubleStitch loaded first.
## Save three independent new items per team using Customize > Apply Changes.
## Run twice with --headless --audio-driver Dummy --fixed-fps 60 --quit-after 4800
## followed by -- 1 (Bandits) or -- 2 (Police). No preference writes or online lobby.

const STOCK := [{"top": 18, "pants": 7, "accessory": 3}, {"top": 13, "pants": 3, "accessory": 9}]
var team: int
var saved: Dictionary
var human: Human

func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

func _fail(reason: String) -> bool:
	print("TEST ROUND FAIL team=", team, " ", reason)
	return false

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not OS.get_user_data_dir().get_file().begins_with("SP Double Stitch Lab") or Network.lobby_id != 0 or args.is_empty() or args[0] not in ["1", "2"]:
		_fail("Requires a fresh isolated test session with -- 1 or -- 2")
		get_tree().quit(2)
		return
	team = args[0].to_int()
	get_window().unfocusable=true
	var passed := await _play()
	if passed:
		print("TEST ROUND EQUIPPED team=", team, " Street Freeplay")
	if Network.is_offline_lobby and Network.is_host:
		var lobby = Globals.main.lobby_menu
		if lobby.in_level and is_instance_valid(Globals.get_player_by_id(Network.steam_id)):
			# Clear the world through the local exit callback. The synthetic offline
			# lobby has no real Steam lobby to update or leave.
			lobby.RPC_exit_level(Network.steam_id)
			await _frames(75)
			if lobby.in_level or not lobby.visible:
				passed = _fail("offline level did not close")
	if passed:
		print("TEST ROUND PASS team=", team, " three garments, primary materials, first-person visibility and gas mask")
	get_tree().quit(0 if passed else 1)

func _play() -> bool:
	await _frames(125)
	if not is_instance_valid(Globals.main) or not Globals.main.is_node_ready() or Network.lobby_id != 0:
		return _fail("main menu unavailable or already in a lobby")
	# Read the menu's actual save as an independent expectation. Do not reload or
	# set any fields here. The game's normal startup must have restored them.
	var file := FileAccess.open("user://preferences.save", FileAccess.READ)
	if not file:
		return _fail("missing preferences.save in the test profile")
	var record = file.get_var()
	file.close()
	if not record is Dictionary:
		return _fail("invalid preferences.save")
	saved = record
	var local: Dictionary = SaveSystem.get_preferences(team - 1)
	for slot in ["top", "pants", "accessory"]:
		for key in ["pref_%s_types" % slot, "pref_%s_pattern1_indices" % slot]:
			if not saved.has(key) or not saved[key] is Array or saved[key].size() < team:
				return _fail("missing saved field " + key)
			if local.get(key) != saved[key][team - 1]:
				return _fail("menu did not restore " + key)
	if team==1 and OS.get_cmdline_user_args().has("other"):
		SaveSystem.pref_accessory_types[0]=9
		saved["pref_accessory_types"][0]=9
		local=SaveSystem.get_preferences(0)
	SaveSystem.settings_sensitivity=0.0
	Globals.main.new_player_popup.hide()
	Globals.main.get_node("boot_canvas").end(true)
	var host = Globals.main.main_menu.MenuTabContainer.get_tab_control(MainMenu.MENUTAB.HOST)
	host._on_start_offline_button_hold_pressed()
	await _frames(60)
	if not Network.is_offline_lobby or not Network.is_host:
		return _fail("offline host unavailable")
	var member: Dictionary = Network.lobby_member_preferences.get(Network.steam_id, {})
	var key := "pref_bandit" if team == 1 else "pref_police"
	if member.get(key) != local:
		return _fail("lobby preferences differ from saved outfit")
	print("TEST ROUND lobby team=", team, " exact preference match")
	var lobby = Globals.main.lobby_menu
	for mode_ref in Globals.gamemode_references:
		if mode_ref and mode_ref.name == "FREEPLAY":
			lobby._on_gamemode_selected(mode_ref)
	for level_ref in Globals.level_references:
		if level_ref and level_ref.name == "Street":
			lobby._on_level_selected(level_ref)
	if not lobby.selected_gamemode or lobby.selected_gamemode.name != "FREEPLAY" or not lobby.selected_level or lobby.selected_level.name != "Street":
		return _fail("Street Freeplay selection")
	var scene = load(lobby.selected_level.level_path)
	if not scene:
		return _fail("Street scene load")
	lobby._on_start_button_hold_pressed()
	for i in 1600:
		if is_instance_valid(Globals.gamemode) and Globals.gamemode.is_node_ready():
			break
		await _frames(1)
	await _frames(60)
	var game = Globals.gamemode
	if not is_instance_valid(game) or game.current_phase != GamemodeManager.PHASE.WAITINGROOM:
		return _fail("Freeplay waiting room timeout")
	if team == 1:
		game._on_bandit_join_button_pressed()
	else:
		game._on_police_join_button_pressed()
	await _frames(5)
	if game.get_player_stat(Network.steam_id, "team") != team:
		return _fail("team selection")
	game._on_start_match_button_hold_pressed()
	for i in 1050:
		if game.current_phase == GamemodeManager.PHASE.INGAME:
			human = Globals.get_human_by_id(Network.steam_id)
			if is_instance_valid(human) and human.is_node_ready():
				break
		await _frames(1)
	# CosmeticLayer defers skeleton reparenting and material overrides.
	await _frames(60)
	if not is_instance_valid(human) or human.team != team or not human.alive or human.is_in_cosmetic_selector:
		return _fail("no live local avatar on requested team")
	var player := Globals.get_player_by_id(Network.steam_id)
	if not is_instance_valid(player) or player.avatar != human or human.visual_layer_manager.team != team:
		return _fail("avatar ownership or cosmetic team mismatch")
	if not _garment("top", CosmeticReference.TYPES.TOP, CosmeticLayerManager.top_type_lookup[team]):
		return false
	if not _garment("pants", CosmeticReference.TYPES.PANTS, CosmeticLayerManager.pants_type_lookup[team]):
		return false
	if not _garment("accessory", CosmeticReference.TYPES.ACCESSORY, CosmeticLayerManager.accessory_type_lookup[team]):
		return false
	if not await _sweet(player):
		return false
	return await _mask(player)

func _photo(label):
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_executable_path().get_base_dir()+"/"+label+".png")
	await _frames(1)

func _sweet(player):
	var hat=human.visual_layer_manager.get_layer_of_type(0,0)
	var expected=hat.cosmetic_reference.name=="Whirlybird" and human.team==1
	var sweets=[]
	for item in Globals.main.world.object_spawner.get_children():
		if item is Item and item.id=="ds_lollipop": sweets.append(item)
	print("TEST ROUND candy count=",sweets.size()," expected=",expected)
	if sweets.size()!=(1 if expected else 0): return _fail("gift count on spawn")
	if not expected: return true
	var candy=sweets[0]
	if not candy.anchor_master is Arm or candy.anchor_master.human!=human: return _fail("not held")
	var arm=candy.anchor_master
	var rotor=hat.get_meta("ds_blades")
	var turn=rotor.rotation.y
	if rotor.layers & player.camera.cull_mask: return _fail("rotor in camera")
	var tex=Globals.get_item_inventory_icon("ds_lollipop")
	if not tex.resource_path.contains("icon_ds_lollipop"): return _fail("icon")
	await _frames(30)
	if is_equal_approx(turn,rotor.rotation.y): return _fail("blades stopped")
	print("TEST ROUND holding ",arm.direction," origin ",player.camera.global_transform.affine_inverse()*candy.global_transform)
	await _photo("lollipop")
	var initial=candy.global_transform
	for i in 25:
		human.input_holding_primary_item_action=true
		human.input_holding_alt_primary_item_action=true
		human.input_mouse_motion=Vector2(1.37,-0.41)
		arm.melee_process(1.0/60.0)
		await _frames(1)
		if i in [4,11,20]: await _photo("swing"+str(i))
		if candy.hurtcast.enabled or candy.hurtcast.collision_mask or candy.damage or candy.knockback or candy.collision_layer or candy.collision_mask:
			return _fail("active contact or damage")
	print("TEST ROUND after swing ",player.camera.global_transform.affine_inverse()*candy.global_transform," motion ",initial.basis.get_rotation_quaternion().angle_to(candy.global_basis.get_rotation_quaternion()))
	if initial.basis.get_rotation_quaternion().angle_to(candy.global_basis.get_rotation_quaternion())<0.2: return _fail("swing movement")
	human.input_holding_primary_item_action=false
	human.input_holding_alt_primary_item_action=false
	human.input_mouse_motion=Vector2.ZERO
	await _frames(14)
	return true

func _garment(slot: String, kind: CosmeticReference.TYPES, choices: Array) -> bool:
	var manager := human.visual_layer_manager
	var item: int = saved["pref_%s_types" % slot][team - 1]
	var pattern: int = saved["pref_%s_pattern1_indices" % slot][team - 1]
	if item < STOCK[team - 1][slot] or item >= choices.size():
		return _fail("%s item %d is outside the mod catalog" % [slot, item])
	var expected: CosmeticReference = choices[item]
	if not expected.has_meta("ds_mesh") or pattern < 0 or pattern >= expected.pattern_list_1.size():
		return _fail("%s missing mod mesh or invalid primary swatch %d" % [expected.name, pattern])
	var layers := manager.get_layers_of_type(kind)
	if layers.size() != 1 or layers[0].cosmetic_reference != expected or manager.get(slot + "_type") != item:
		return _fail("%s did not equip %s (select an independent top and pants)" % [slot, expected.name])
	var layer := layers[0]
	var instance := layer.mesh_instance
	if not is_instance_valid(instance) or not instance.mesh or instance.get_parent() != manager.skeleton_manager.RE_skeleton:
		return _fail("%s missing live skeletal mesh" % slot)
	if instance.mesh != expected.get_meta("ds_mesh"):
		return _fail("%s live mesh differs from the registered mesh" % slot)
	if layer.pattern1_index != pattern or manager.get(slot + "_pattern1_index") != pattern:
		return _fail("%s selected pattern differs from save" % slot)
	var primary := 0
	var material := expected.pattern_list_1[pattern]
	for surface in instance.mesh.get_surface_count():
		if instance.mesh.get("surface_%d/name" % surface) == "custom1":
			primary += 1
			if not material or instance.get_active_material(surface) != material:
				return _fail("%s primary material mismatch on surface %d" % [slot, surface])
	if primary == 0:
		return _fail("%s has no custom1 surfaces" % slot)
	print("TEST ROUND ", slot, " item=", item, " name=", expected.name, " swatch=", pattern, " primary_surfaces=", primary)
	return true

func _mask(player: Player) -> bool:
	var manager := human.visual_layer_manager
	var hat := manager.get_layer_of_type(0, CosmeticReference.TYPES.ACCESSORY)
	var mesh := hat.mesh_instance
	if mesh.get_layer_mask_value(1) or not mesh.get_layer_mask_value(4) or (mesh.layers & player.camera.cull_mask) != 0:
		return _fail("headwear enters the local camera, layers=%d cull=%d" % [mesh.layers, player.camera.cull_mask])
	print("TEST ROUND headwear hidden from owner, layers=", mesh.layers)
	var remove := hat.cosmetic_reference.remove_with_gasmask
	if human.has_gasmask:
		return _fail("unexpected gas mask at spawn")
	human.RPC_equip_gasmask(Network.steam_id)
	await _frames(15)
	if not is_instance_valid(human) or not human.has_gasmask or not human.user_interface.gasmask_vignette.visible:
		return _fail("gas mask equip or first-person overlay")
	var masks := 0
	for layer in manager.get_layers():
		if layer.cosmetic_reference == CosmeticLayerManager.GASMASK and is_instance_valid(layer.mesh_instance):
			masks += 1
	if masks != 1:
		return _fail("expected one live gas mask, found %d" % masks)
	if remove:
		if is_instance_valid(hat) or is_instance_valid(mesh):
			return _fail("incompatible headwear remained after mask equip")
	elif not is_instance_valid(hat) or not is_instance_valid(mesh) or hat.mesh_instance != mesh:
		return _fail("compatible headwear lost after mask equip")
	print("TEST ROUND gas mask equipped, headwear ", "removed" if remove else "retained")
	return true
