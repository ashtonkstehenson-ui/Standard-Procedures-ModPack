extends Node
# Offline-only QA autoload. Native Player and Human nodes, no additional network peers.
var report: FileAccess
var failed := false
var lobby
var mode
var attacker: Human
var participants: Array[int] = []
var defeats: Array[int] = []
var map_id := "cleanlevel3"

func frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

func record(s: String) -> void:
	print("CASHWIPE ", s)
	report.store_line(s)
	report.flush()

func check(ok: bool, s: String) -> bool:
	record(("PASS " if ok else "FAIL ") + s)
	if not ok:
		failed = true
	return ok

func _ready() -> void:
	var root := OS.get_environment("MP_RESULTS")
	if root.is_empty() or not OS.get_user_data_dir().ends_with("SP Pack Lab") or DisplayServer.get_name() != "headless":
		get_tree().quit(2)
		return
	report = FileAccess.open(root.path_join("wipe.txt"), FileAccess.WRITE)
	if report == null:
		get_tree().quit(2)
		return
	if not OS.get_environment("WIPE_MAP").is_empty():
		map_id = OS.get_environment("WIPE_MAP")
	get_window().unfocusable = true
	AudioServer.set_bus_mute(0, true)
	await frames(128)
	if not check(Network.lobby_id == 0, "no active lobby"):
		get_tree().quit(2)
		return
	Globals.main.new_player_popup.hide()
	Globals.main.get_node("boot_canvas").end(true)
	await frames(39)
	var host = Globals.main.main_menu.MenuTabContainer.get_tab_control(MainMenu.MENUTAB.HOST)
	host._on_start_offline_button_hold_pressed()
	await frames(60)
	lobby = Globals.main.lobby_menu
	if not check(isolated() and lobby.visible, "solo offline host"):
		get_tree().quit(2)
		return
	for row in lobby.gamemode_picker_vbox.get_children():
		if row.select_button.text == "CASH RUN":
			row.select_button.pressed.emit()
			break
	await frames(5)
	var cases := {"solo_timeout": 0, "last_officer": 2, "last_attacker": 1, "simultaneous": 1, "capture": 0}
	for scenario in cases:
		record("BEGIN " + scenario + " " + map_id)
		if await start_match(cases[scenario]):
			await exercise(scenario)
		await cleanup()
		if not check(isolated() and lobby.visible and get_tree().get_nodes_in_group("cash_run_bag").is_empty(), "lobby cleanup " + scenario):
			break
	if Network.is_offline_lobby:
		Network.leave_lobby()
		await frames(80)
	check(not Network.is_host and not Network.is_offline_lobby, "offline session closed")
	record("RESULT fail" if failed else "RESULT complete")
	report.close()
	get_tree().quit(1 if failed else 0)

func isolated() -> bool:
	return Network.is_offline_lobby and Network.is_host and Network.lobby_members == [Network.steam_id]

func start_match(count: int) -> bool:
	mode = null
	defeats.clear()
	var selected = null
	for row in lobby.level_picker_vbox.get_children():
		if row.level_reference.get_meta("map_pack_id", "") == map_id:
			selected = row
			break
	if not check(selected != null and selected.visible and not selected.select_button.disabled, "selectable " + map_id):
		return false
	selected.select_button.pressed.emit()
	await frames(3)
	if not check(lobby.selected_level == selected.level_reference and lobby.selected_gamemode.name == "CASH RUN", "picked Cash Run"):
		return false
	lobby._on_start_button_hold_pressed()
	for i in 1200:
		if is_instance_valid(Globals.gamemode):
			break
		await frames(1)
	mode = Globals.gamemode
	await frames(60)
	if not check(isolated() and is_instance_valid(mode) and mode.home != null and mode.extraction != null, "Cash Run loaded offline"):
		return false
	mode._on_bandit_join_button_pressed()
	await frames(3)
	# Use normal team stats and TDM setup respawn. Never add these local fixtures to the lobby.
	for index in count:
		var id: int = 900101 + index
		if not check(isolated() and Globals.get_player_by_id(id) == null, "free offline fixture id " + str(id)):
			return false
		Globals.spawn_player(id)
		participants.append(id)
		if not check(is_instance_valid(Globals.get_player_by_id(id)), "native Player " + str(id)):
			return false
		mode.setup_player_stats(id)
		mode.set_player_stat(id, "team", mode.TEAM.POLICE)
	mode._on_start_match_button_hold_pressed()
	await frames(7)
	mode._on_skip_button_hold_pressed()
	await frames(90)
	if not check(mode.current_phase == mode.PHASE.SETUP and is_instance_valid(mode.bag) and mode.had_defenders == (count > 0), "setup and initial roster"):
		return false
	mode._on_skip_button_hold_pressed()
	await frames(85)
	attacker = Globals.get_human_by_id(Network.steam_id)
	if not check(mode._active(attacker) and attacker.team == mode.TEAM.BANDIT and mode.get_all_player_ids(mode.TEAM.POLICE).size() == count, "one live attacker and %d SMOG" % count):
		return false
	for id in participants:
		var officer: Human = Globals.get_human_by_id(id)
		if not check(mode._active(officer) and officer.team == mode.TEAM.POLICE, "native live SMOG avatar " + str(id)):
			return false
	mode.team_defeated.connect(on_defeat)
	return ongoing("round live before trigger")

func on_defeat(team: int) -> void:
	defeats.append(team)
	record("DEFEAT " + str(team))

func profits(bandits: int, police: int) -> bool:
	var actual_b: int = mode.profit_logger.get_total_bandit_profits()
	var actual_p: int = mode.profit_logger.get_total_police_profits()
	record("PAYOUT bandits=%d police=%d" % [actual_b, actual_p])
	return actual_b == bandits and actual_p == police

func ongoing(label: String) -> bool:
	return check(profits(0, 0) and mode.current_phase == mode.PHASE.INGAME and not mode.game_ended, label)

func outcome(winner_state: int, bandits: int, police: int, label: String) -> void:
	await frames(45)
	if not check(profits(bandits, police) and mode.current_phase == mode.PHASE.WIN and mode.game_ended and mode.state == winner_state, label):
		return
	# Late signals and a conflicting resolution must not duplicate or switch the award.
	mode._on_team_defeated(mode.TEAM.POLICE)
	mode._on_team_defeated(mode.TEAM.BANDIT)
	mode._finish(bandits == 0, "QA late duplicate")
	await frames(32)
	check(profits(bandits, police) and mode.game_ended and mode.state == winner_state, "exactly one payout after delayed duplicates")

func exercise(scenario: String) -> void:
	match scenario:
		"solo_timeout":
			mode._on_team_defeated(mode.TEAM.POLICE)
			await frames(60)
			if not ongoing("empty SMOG side does not award practice victory"):
				return
			mode.round_timer.start(0.2)
			await outcome(mode.State.DEFENDED, 0, 2500, "timer expired, SMOG defended")
		"last_officer":
			var first: Human = Globals.get_human_by_id(participants[0])
			var last: Human = Globals.get_human_by_id(participants[1])
			first.RPC_kill(Network.steam_id)
			await frames(50)
			if not check(not first.alive and mode._active(last) and not defeats.has(mode.TEAM.POLICE), "first death leaves one SMOG survivor"):
				return
			if not ongoing("one SMOG still defending"):
				return
			if not check(mode.inside(mode.home, mode.bag.global_position) and not mode.bag.is_attached, "unmoved bag at home"):
				return
			last.RPC_kill(Network.steam_id)
			check(not last.alive and defeats.has(mode.TEAM.POLICE) and mode._active(attacker), "native SMOG defeat and surviving attacker")
			await outcome(mode.State.ELIMINATED, 2500, 0, "last SMOG killed, bandits win without capture")
		"last_attacker":
			attacker.RPC_kill(Network.steam_id)
			check(not attacker.alive and defeats.has(mode.TEAM.BANDIT), "native attacker defeat")
			await outcome(mode.State.DEFENDED, 0, 2500, "last attacker killed, SMOG defended")
		"simultaneous":
			var only_guard: Human = Globals.get_human_by_id(participants[0])
			only_guard.RPC_kill(Network.steam_id)
			attacker.RPC_kill(Network.steam_id)
			check(not only_guard.alive and not attacker.alive, "both killed in same frame")
			await outcome(mode.State.DEFENDED, 0, 2500, "no surviving attacker, SMOG defended")
		"capture":
			var bag: Item = mode.bag
			attacker.RPC_disarm(Network.steam_id)
			await frames(12)
			attacker.RPC_teleport_to(Network.steam_id, mode.home.global_position + Vector3(0, -0.7, -1.25), Vector3.ZERO)
			await frames(65)
			bag.interaction_point.interacted_with.emit(attacker, false)
			await frames(35)
			if not check(is_instance_valid(bag) and bag.is_attached and bag.anchor_master.attached_item == bag, "native bag pickup"):
				return
			attacker.RPC_teleport_to(Network.steam_id, mode.extraction.global_position, Vector3.ZERO)
			await outcome(mode.State.CAPTURED, 2500, 0, "carried bag reaches extraction")

func cleanup() -> void:
	if not isolated():
		return
	for id in participants:
		var h: Human = Globals.get_human_by_id(id)
		if is_instance_valid(h):
			Globals.remove_human(h)
		if is_instance_valid(mode):
			mode.remove_player_stats(id)
		Globals.remove_player(id)
	await frames(3)
	for id in participants:
		check(Globals.get_human_by_id(id) == null and Globals.get_player_by_id(id) == null, "fixture removed " + str(id))
	participants.clear()
	if is_instance_valid(mode):
		mode.return_to_lobby()
		await frames(65)
