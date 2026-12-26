extends "../../Cash Run/tests/check_seven.gd"
## Last lab autoload. Requires the isolated SP Pack Lab profile and MP_RESULTS.
## Optional filters after -- are map names, guns, bomb, reverse or edge.
const MAPS := ["Street", "Firm", "Mountainside", "Riverside", "Cliffside", "Headquarters", "Tutorial", "CleanLevel3", "Sperm Bank", "Phil's Tower", "Phil's Gas", "Phil's House", "Phil's Saloon", "Train Heist", "Professional"]
var args := OS.get_cmdline_user_args()
var human: Human

func run_matches():
	for i in 4:
		var row = lobby.gamemode_picker_vbox.get_child(i)
		if not check(row.select_button.text == ["DEFUSAL", "GUN GAME", "CASH RUN", "BANK RAID"][i], "mode row " + str(i + 1)):
			return
	if not check(ProjectSettings.get_setting("application/config/version") == "1.0.8-cr13maps1142", "combined version"):
		return
	if not check(ProjectSettings.get_setting("input_devices/compatibility/windows/disable_raw_event_bulk_processing", false) == true, "Windows mouse fix active at startup"):
		return
	for caption in ["DEFUSAL", "GUN GAME"]:
		var bomb: bool = caption == "DEFUSAL"
		if (bomb and args.has("guns")) or (not bomb and args.has("bomb")):
			continue
		if not await choose_mode(caption):
			return
		await shot(caption + "-picker")
		var list: VBoxContainer = lobby.level_picker_vbox
		for i in 13:
			var option = list.get_child(i)
			if not check(option.level_reference.name in MAPS.slice(2) and option.visible and not option.select_button.disabled, "community map row " + str(i + 1)):
				return
		var choices := {}
		for row in lobby.level_picker_vbox.get_children():
			if row.visible and not row.select_button.disabled:
				choices[row.level_reference.name] = row
		var expected := MAPS.duplicate()
		if not bomb:
			expected.append_array(["Pipes", "District"])
		if not check(choices.size() == expected.size() and choices.has_all(expected), caption + " offers " + str(choices.keys())):
			return
		for map_name in expected:
			if args.has("edge") and map_name != "Street":
				continue
			if args.size() and not args.has(map_name.replace(" ", "")) and not args.has("all") and not args.has("edge"):
				continue
			record("BEGIN " + caption + " / " + map_name)
			await load_mode(choices[map_name], caption)
			if failed: return
			if bomb:
				if args.has("edge"):
					await edge_cases()
				else:
					var first := 1 if args.has("reverse") else 0
					await plant(first)
					if failed: return
					await next_round()
					if failed: return
					await defuse(1 - first)
			else:
				await guns()
			if failed: return
			mode.return_to_lobby()
			await frames(60)
			if not check(lobby.visible and not InputMap.has_action("sp_defusal_hold") and get_tree().get_nodes_in_group("cash_run_bag").is_empty() and get_tree().get_nodes_in_group("bank_case").is_empty(), "clean lobby " + map_name):
				return
			completed += 1
	check(completed > 0, "completed " + str(completed) + " matches")

func load_mode(row, caption: String):
	row.select_button.pressed.emit()
	await frames(5)
	if not check(lobby.selected_level == row.level_reference and lobby.selected_gamemode.name == caption, "picked " + row.level_reference.name):
		return
	var _cached_level = load(row.level_reference.level_path)
	lobby._on_start_button_hold_pressed()
	for i in 1200:
		if is_instance_valid(Globals.gamemode): break
		await frames(1)
	mode = Globals.gamemode
	await frames(70)
	if not check(is_instance_valid(mode) and mode.level.level_reference.name == row.level_reference.name and mode.gamemode_reference.name == caption, "level and mode"):
		return
	await shot(row.level_reference.name + "-" + caption + "-teams")

func start(defender: bool):
	if defender:
		mode._on_police_join_button_pressed()
	else:
		mode._on_bandit_join_button_pressed()
	await frames(4)
	mode._on_start_match_button_hold_pressed()
	await frames(7)
	mode._on_skip_button_hold_pressed()
	await frames(105)
	if not check(mode.current_phase == mode.PHASE.SETUP, "setup"):
		return
	var kit=get_node("/root/FieldKit")
	if mode.gamemode_reference.name=="GUN GAME":
		if not check(not kit.available() and not kit._normal_shop(),"assigned loadouts only"):return
	else:
		if not check(kit.available() and kit.desk.is_visible_in_tree(),"Defusal Field Kit available"):return
		kit.order("kit_medic","")
		await frames(8)
		if not check(kit.targets().size()==1 and get_node(kit.targets()[0].path).has_node("FK_light"),"Defusal free kit and light"):return
	mode._on_skip_button_hold_pressed()
	await frames(95)
	human = Globals.get_human_by_id(Network.steam_id)
	if not check(mode.current_phase == mode.PHASE.INGAME and is_instance_valid(human) and human.alive and human.is_grounded and mode.hud.visible, "live grounded player and HUD"):
		return
	verify_silly(human,mode.gamemode_reference.name+" initial",mode.issued[Network.steam_id][0] if mode.gamemode_reference.name=="GUN GAME" else null)
	await shot(mode.level.level_reference.name + "-" + mode.gamemode_reference.name + "-live")

func next_round():
	for i in 2000:
		if mode.current_phase == mode.PHASE.WAITINGROOM: break
		await frames(1)
	await frames(55)
	check(mode.current_phase == mode.PHASE.WAITINGROOM and mode.armed == -1 and mode._holds.is_empty(), "round reset")

func to_site(index: int):
	# The native spawn teleport collapses all bones onto one point for
	# six frames. On a live player this can trigger an impact and ragdoll.
	# Shift the whole pose and its cached balance, as the bank vents do.
	human.RPC_disarm(Network.steam_id)
	await frames(10)
	var site: Vector3 = mode.sites[index]
	var walk_in: bool = mode.level.level_reference.name == "Phil's Saloon"
	var offset := Vector3(0, 0, -0.45)
	if walk_in:
		# Approach A from the east and B down the upstairs corridor.
		offset = Vector3.RIGHT * 2.0 if index == 0 else Vector3.FORWARD * 2.0
	var shift := site + offset + Vector3.UP - human.hips.global_position
	for bone: HumanBone in human.bones.get_children():
		bone.global_position += shift
		bone.linear_velocity = Vector3.ZERO
		bone.angular_velocity = Vector3.ZERO
		bone.reset_physics_interpolation()
	human.center_of_mass += shift
	human.counterweight += shift
	for cast in [human.ground_shapecast, human.stability_shapecast, human.belly_shapecast, human.waist_shapecast]:
		cast.force_shapecast_update()
	if walk_in:
		human.pivot.global_rotation.y = atan2(-offset.x, -offset.z)
		await frames(65)
		if not check(human.alive and human.is_grounded and not human.is_ragdoll and mode._site_at(human) == -1 and mode.armed < 0, "outside ring " + mode.letter(index)):
			return
		Input.action_press("forward")
		await frames(38)
		Input.action_release("forward")
		await frames(45)
	else:
		await frames(90)
	record("SITE %d hips %s floor %s nearby %d ragdoll %s" % [index, human.hips.global_position, site, mode.nearby, human.is_ragdoll])
	check(human.alive and human.is_grounded and not human.is_ragdoll and mode._site_at(human) == index, "in ring " + mode.letter(index))

func hold(count: int):
	Input.action_press(mode.INTERACT)
	await frames(count)
	Input.action_release(mode.INTERACT)
	await frames(5)

func plant(index: int):
	await start(false)
	if failed: return
	if not check(mode.armed == -1 and mode.sites.size() == 2 and not mode.practice, "unarmed at spawn"): return
	mode.RPC_bomb_hold(-1, index, mode.current_round)
	mode.RPC_bomb_hold(Network.steam_id, index, mode.current_round - 1)
	if not check(mode._holds.is_empty(), "invalid and stale input ignored"): return
	await to_site(index)
	if failed: return
	await hold(65)
	if not check(mode.armed == -1 and mode.progress == 0 and mode._holds.is_empty(), "release cancels planting"): return
	mode.round_timer.start(3.75)
	Input.action_press(mode.INTERACT)
	await frames(125)
	if not check(mode.progress > 0.45 and mode.progress < 0.85, "host plant progress"): return
	await shot(mode.level.level_reference.name + "-planting")
	await frames(85)
	Input.action_release(mode.INTERACT)
	await frames(5)
	if not check(mode.armed == index and mode.hud.device.visible and mode.round_timer.time_left > 38 and mode.round_timer.time_left <= 40, "planted at " + mode.letter(index) + ", fresh fuse"): return
	await shot(mode.level.level_reference.name + "-armed")
	mode.RPC_bomb_hold(Network.steam_id, index, mode.current_round)
	if not check(mode._holds.is_empty(), "attacker cannot defuse"): return
	human.RPC_kill(Network.steam_id)
	await frames(35)
	if not check(not mode.game_ended and mode.armed == index, "live fuse survives last attacker"): return
	mode.round_timer.start(0.25)
	await frames(42)
	if not check(mode.current_phase == mode.PHASE.WIN and mode.profit_logger.get_total_bandit_profits() == 2500 and mode.profit_logger.get_total_police_profits() == 0, "detonation scores once"): return

func defuse(index: int):
	await start(true)
	if failed: return
	if not check(mode.practice and mode.armed == -1, "SMOG offline retake drill"): return
	mode.RPC_bomb_hold(Network.steam_id, index, mode.current_round)
	if not check(mode._holds.is_empty(), "defender cannot plant"): return
	await to_site(index)
	if failed: return
	if not check(mode.armed == index and mode.round_timer.time_left > 37, "practice bomb at " + mode.letter(index)): return
	mode.RPC_bomb_hold(Network.steam_id, 1 - index, mode.current_round)
	if not check(mode._holds.is_empty(), "wrong site cannot defuse"): return
	Input.action_press(mode.INTERACT)
	await frames(130)
	if not check(mode.progress > 0.25 and mode.progress < 0.6, "host defuse progress"): return
	await shot(mode.level.level_reference.name + "-defusing")
	await frames(205)
	Input.action_release(mode.INTERACT)
	await frames(15)
	mode._finish(true, "duplicate")
	check(mode.current_phase == mode.PHASE.WIN and mode.profit_logger.get_total_police_profits() == 2500 and mode.profit_logger.get_total_bandit_profits() == 2500, "defused and paid once")

func edge_cases():
	await start(false)
	if failed: return
	mode.RPC_bomb_hold(Network.steam_id, 0, mode.current_round)
	await frames(5)
	check(mode._holds.is_empty(), "remote request outside ring rejected")
	await to_site(0)
	if failed: return
	mode.RPC_bomb_hold(Network.steam_id, 0, mode.current_round)
	await frames(40)
	check(mode._holds.is_empty(), "single heartbeat expires")
	Input.action_press(mode.INTERACT)
	await frames(75)
	await to_site(1)
	Input.action_release(mode.INTERACT)
	await frames(5)
	check(mode.armed < 0 and mode._holds.is_empty(), "changing site cancels progress")
	mode.round_timer.start(0.6)
	await hold(64)
	check(mode.game_ended and mode.armed < 0 and mode.profit_logger.get_total_police_profits() == 2500, "round clock beats unfinished plant")
	await next_round()
	await start(false)
	human.RPC_kill(Network.steam_id)
	await frames(42)
	check(mode.game_ended and mode.profit_logger.get_total_police_profits() == 5000, "last attacker before plant")
	await next_round()
	await start(true)
	await to_site(1)
	mode.round_timer.start(2.0)
	await hold(145)
	check(mode.game_ended and mode.profit_logger.get_total_bandit_profits() == 2500, "fuse beats unfinished defuse")

func guns():
	await start(false)
	if failed: return
	var id := Network.steam_id
	if not check(mode.scores[id] == 0 and mode.issued[id][0].id == "pm" and mode.issued[id][0].is_attached, "first weapon equipped"): return
	if not check(is_instance_valid(mode.practice_target) and mode.practice_target.alive, "practice target"): return
	human.RPC_kill(id)
	await frames(235)
	var fresh: Human = Globals.get_human_by_id(id)
	check(is_instance_valid(fresh) and fresh.alive and fresh.is_grounded and mode.issued[id][0].is_attached and mode.scores[id] == 0, "respawn and re-equip")
	verify_silly(fresh,"Gun Game respawn",mode.issued[id][0])
