extends Node
# Offline probe. Load as the last autoload only in a disposable lab copy with
# config/name="SP Gun Game Lab". Test shots originate above a stationary
# training target to exercise native bullet collisions without input automation.
var mode
var lobby
var visual := false
var failed := false
var player_id: int

func frames(count: int):
	for i in count:
		await get_tree().process_frame

func check(ok: bool, caption: String) -> bool:
	print("GUNQA ", "PASS " if ok else "FAIL ", caption)
	failed = failed or not ok
	return ok

func shot(tag: String):
	if visual:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://" + tag + ".png")

func _ready():
	if not OS.get_user_data_dir().ends_with("SP Gun Game Lab"):
		get_tree().quit(2)
		return
	visual = DisplayServer.get_name() != "headless"
	get_window().unfocusable = true
	AudioServer.set_bus_mute(0, true)
	await frames(135)
	if Network.lobby_id != 0:
		get_tree().quit(2)
		return
	Globals.main.new_player_popup.hide()
	Globals.main.get_node("boot_canvas").end(true)
	await frames(45)
	Globals.main.main_menu.MenuTabContainer.get_tab_control(MainMenu.MENUTAB.HOST)._on_start_offline_button_hold_pressed()
	await frames(60)
	lobby = Globals.main.lobby_menu
	player_id = Network.steam_id
	if check(Network.is_offline_lobby and Network.is_host and lobby.visible, "offline and isolated"):
		await exercise()
	if Network.is_offline_lobby:
		Network.leave_lobby()
		await frames(45)
	print("GUNQA RESULT ", "failed" if failed else "complete")
	get_tree().quit(1 if failed else 0)

func exercise():
	for row in lobby.gamemode_picker_vbox.get_children():
		if row.select_button.text == "GUN GAME":
			row.select_button.pressed.emit()
			break
	await frames(6)
	if not check(lobby.selected_gamemode and lobby.selected_gamemode.name == "GUN GAME", "selected Gun Game"):
		return
	var name_wanted := OS.get_environment("GUN_TEST_MAP")
	if name_wanted.is_empty():
		name_wanted = "Tutorial"
	for row in lobby.level_picker_vbox.get_children():
		if row.level_reference.name == name_wanted:
			row.select_button.pressed.emit()
			break
	await frames(5)
	if not check(lobby.selected_level and lobby.selected_level.name == name_wanted, "map " + name_wanted):
		return
	var _cached_level = load(lobby.selected_level.level_path)
	lobby._on_start_button_hold_pressed()
	for i in 1200:
		if is_instance_valid(Globals.gamemode):
			break
		await frames(1)
	mode = Globals.gamemode
	await frames(100)
	if not check(is_instance_valid(mode) and mode.current_phase == mode.PHASE.WAITINGROOM, "waiting room"):
		return
	if not check(mode.GUNS.size() == 25 and mode.TITLES.size() == 25 and mode.hud.steps.size() == 25, "25 stages, labels and HUD steps"):
		return
	if not check(mode.GUNS[0] == "pm" and mode.GUNS[1] == "fk_rook" and mode.GUNS.back() == "pb", "PM and Rook start, PB finish"):
		return
	for pair in [["fk_hush", "fk_regent", "REGENT .50"], ["fk_swift", "fk_vector", "VORTEX 9"], ["fk_argus", "fk_falcon", "FALCON DMR"]]:
		var index: int = mode.GUNS.find(pair[1])
		if not check(index > 0 and mode.GUNS[index - 1] == pair[0] and mode.TITLES[index] == pair[2], "stage placement and title " + pair[2]):
			return
	mode._on_bandit_join_button_pressed()
	await frames(5)
	await shot("teams")
	mode._on_start_match_button_hold_pressed()
	await frames(10)
	mode._on_skip_button_hold_pressed()
	await frames(100)
	if not check(mode.current_phase == mode.PHASE.SETUP and mode.scores.get(player_id, -1) == 0, "setup"):
		return
	if not check(Globals.get_human_by_id(player_id) == null, "camera-only setup"):
		return
	await shot("setup")
	mode._on_skip_button_hold_pressed()
	await frames(15)
	var start: Human = Globals.get_human_by_id(player_id)
	if not check(is_instance_valid(start) and start.alive, "initial spawn"):
		return
	var pm: Weapon = mode.issued[player_id][0]
	var magazine := pm.find_attachment("magazine")
	var loaded := magazine.bullets_left
	pm.do_primary_action.emit(start.armR_manager, start.armL_manager)
	await frames(24)
	if not check(magazine.bullets_left == loaded - 1 and pm.bullets_left == 1, "native PM fired and cycled"):
		return
	Network.send(0, start, "RPC_kill")
	await frames(340)
	if not check(not is_instance_valid(start) and mode.scores[player_id] == 0, "early death and respawn"):
		return
	if not check(mode.current_phase == mode.PHASE.INGAME and is_instance_valid(mode.practice_target), "live"):
		return
	await shot("live")
	var human: Human = Globals.get_human_by_id(player_id)
	if not check(human.alive and human.is_grounded and mode.practice_target.is_grounded, "grounded starts"):
		return
	if not check(equipped(0), "initial PM loaded"):
		return
	var first: Weapon = mode.issued[player_id][0]
	Network.send(0, first, "RPC_detach")
	await frames(210)
	if not check(not is_instance_valid(first) and equipped(0), "orphaned loadout replaced"):
		return
	var wrong: Weapon = Globals.spawn_object("akms", player_id, human.hips.global_position)
	if not await shoot(wrong):
		return
	Globals.remove_object(wrong)
	await frames(145)
	if not check(mode.scores[player_id] == 0, "unissued weapon did not advance"):
		return
	for stage in mode.GUNS.size():
		if not check(equipped(stage), "loaded and attached " + mode.TITLES[stage]):
			return
		var gun: Weapon = mode.issued[player_id][0]
		if not await shoot(gun):
			return
		if not check(mode.scores[player_id] == stage + 1 and mode.hud.ranks[player_id] == stage + 1, "score and HUD " + str(stage + 1)):
			return
		if stage + 1 < mode.GUNS.size():
			await frames(145)
			if not check(not is_instance_valid(gun), "retired weapon removed"):
				return
		if stage == 1:
			var previous: Human = Globals.get_human_by_id(player_id)
			Network.send(0, previous, "RPC_kill")
			await frames(40)
			if not check(not previous.alive and mode.scores[player_id] == 2, "no suicide promotion"):
				return
			await shot("death")
			await frames(230)
			var replacement: Human = Globals.get_human_by_id(player_id)
			if not check(not is_instance_valid(previous) and replacement.alive and replacement.is_grounded and equipped(2), "respawn preserved rank"):
				return
			await shot("respawn")
		if stage == mode.GUNS.size()-2:
			await shot("final-weapon")
	await frames(90)
	if not check(mode.current_phase == mode.PHASE.FINALWIN and mode.winner_id == player_id, "single winner"):
		return
	await shot("win")
	await frames(510)
	if not check(lobby.visible and not is_instance_valid(mode) and Globals.get_all_humans().is_empty(), "returned to lobby"):
		return
	# Enter the same level again. Confirm standings and weapons from the
	# previous level cannot follow players through the lobby.
	lobby._on_start_button_hold_pressed()
	for i in 1200:
		if is_instance_valid(Globals.gamemode):
			break
		await frames(1)
	mode = Globals.gamemode
	await frames(100)
	if not check(is_instance_valid(mode) and mode.scores.is_empty(), "fresh standings after re-entry"):
		return
	mode._on_bandit_join_button_pressed()
	await frames(5)
	mode._on_start_match_button_hold_pressed()
	await frames(10)
	mode._on_skip_button_hold_pressed()
	await frames(100)
	mode._on_skip_button_hold_pressed()
	await frames(120)
	if not check(mode.current_phase == mode.PHASE.INGAME and equipped(0), "fresh weapon after re-entry"):
		return
	if mode.level.level_reference.has_meta("map_pack_id"):
		if not check(mode._spawn_pool().size() > 18, "base pads, site pads and spread starts"):
			return
		for i in 2:
			var point: Spawnpoint = mode.level.random_spawnpoints.get_node("gun_site_" + str(i))
			var fresh: Human = mode.respawn_player(player_id, [point])
			await frames(100)
			if not check(fresh.is_grounded and fresh.hips.global_position.distance_to(point.global_position) < 1.5 and equipped(0), "grounded spawn at site " + str(i)):
				return
	mode._on_skip_button_hold_pressed()
	await frames(10)
	if not check(mode.current_phase == mode.PHASE.FINALWIN and mode.winner_id == -1, "timeout without a winner"):
		return
	await frames(600)
	check(lobby.visible and not is_instance_valid(mode) and Globals.get_all_humans().is_empty(), "second lobby cleanup")

func equipped(stage: int) -> bool:
	var human: Human = Globals.get_human_by_id(player_id)
	if not mode.issued.has(player_id):
		return false
	var gun: Weapon = mode.issued[player_id][0]
	if not is_instance_valid(gun) or gun.id != mode.GUNS[stage] or human.armR_manager.attached_item != gun or gun.bullets_left <= 0:
		return false
	if gun is Barrel:
		return gun.get_current_chamber_state() == Barrel.CHAMBER_STATE.ACTIVE
	if gun.id in ["fk_pike","fk_bison"]:
		return gun.get("is_chambered_shell_active") and gun.bullets_left==gun.max_bullets
	if gun.id in ["fk_warden","fk_atlas"] and not gun.get("is_locked_in"):return false
	var mag = gun.find_attachment("magazine")
	return mag and mag.bullets_left > 0 and mag.id in gun.valid_magazine_ids

func shoot(gun: Weapon) -> bool:
	var gun_id := gun.id
	var target: Human = mode.practice_target
	if not check(is_instance_valid(target) and target.alive and not target.protected, "fresh target"):
		return false
	var owner_player: Player = Globals.get_player_by_id(player_id)
	var offset := Vector3(0.025, 0.26, 0.0)
	for i in 7:
		if not target.alive:
			break
		var start := target.head_center.global_position + offset
		Globals.spawn_bullet(gun.bullet_type, start, -offset.normalized() * gun.bullet_velocity, gun.bullet_damage_multiplier, owner_player, gun)
		await frames(12)
	return check(not target.alive and target.death_contributors.has(player_id), "physical projectile kill " + gun_id)
