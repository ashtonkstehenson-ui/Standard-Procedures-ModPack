extends "res://levels/gamemodes/tdm/gamemode_tdm.gd"

const Sites = preload("sites.gd")
const Display = preload("defusal_hud.gd")
const INTERACT := &"sp_defusal_hold"
const RADIUS := 1.5
const HEARTBEAT := 0.1
const MAX_GAP := 0.45

var plant_seconds := 3.0
var disarm_seconds := 5.0
var fuse_seconds := 40.0
var payout := 2500
var sites: Array[Vector3]
var armed := -1
var hud: CanvasLayer
var practice := false
var nearby := -1
var progress := 0.0
var _sent := -1
var _send_in := 0.0
var _owns_action := false

# Only the host advances these clocks. Each player has an independent hold.
var _holds := {}
var _elapsed := 0.0
var _had_attackers := false
var _had_defenders := false
var _check_in := 0.0

func _ready() -> void:
	var rules: Dictionary = get_node("/root/GameModes").match_rules(self) if has_node("/root/GameModes") else {}
	plant_seconds = rules.get("plant", plant_seconds)
	disarm_seconds = rules.get("disarm", disarm_seconds)
	fuse_seconds = rules.get("fuse", fuse_seconds)
	payout = rules.get("payout", payout)
	Sites.prepare(level)
	sites = Sites.for_map(level.level_reference.name)
	if sites.size() != 2 or sites[0].distance_to(sites[1]) <= 2.0 * RADIUS:
		push_error("[Defusal] No pair of sites for " + level.level_reference.name)
		if Network.is_host:
			return_to_lobby.call_deferred()
		return
	if not InputMap.has_action(INTERACT):
		_owns_action = true
		InputMap.add_action(INTERACT)
		var key := InputEventKey.new()
		key.physical_keycode = KEY_Y
		InputMap.action_add_event(INTERACT, key)
	_scenario("df_plant", "PLANT THE BOMB", Display.GOLD, [
		"Choose A or B. Any attacker can plant.",
		"Hold Y for %s in the ring." % _duration(plant_seconds),
		"Guard the bomb for %s." % _duration(fuse_seconds)
	])
	_scenario("df_guard", "DEFEND BOTH SITES", Display.BLUE, [
		"Prevent the plant at A and B.",
		"Hold Y for %s to defuse." % _duration(disarm_seconds),
		"Defuse even if all attackers die."
	])
	hud = Display.new()
	add_child(hud)
	hud.setup(self)
	if Network.is_host:
		Globals.disable_achievements()
	profit_logger.earnings_enabled = false
	super()
	print("[Defusal] Ready on ", level.level_reference.name, " ", sites)

func _exit_tree() -> void:
	if _owns_action:
		InputMap.erase_action(INTERACT)

func _duration(seconds: float) -> String:
	return "1 second" if seconds == 1.0 else str(int(seconds)) + " seconds"

func _scenario(key: String, caption: String, color: Color, lines: Array[String]) -> void:
	var brief := Scenario.new()
	brief.name = caption
	brief.color = color
	brief.desc_lines = lines
	scenario_list[key] = brief

func setup_briefing():
	police_scenario_id = "df_guard"
	bandit_scenario_id = "df_plant"
	for id in get_all_player_ids():
		var team = get_player_stat(id, "team")
		var key := bandit_scenario_id if team == TEAM.BANDIT else police_scenario_id
		Network.send(id, buy_menu, "RPC_set_briefing_info", [team, key, "DEFUSAL"])

func RPC_request_join_team(remote_id: int, team: TEAM):
	if Network.is_host and current_phase in [PHASE.WAITINGROOM, PHASE.PREGAME] and team in [TEAM.BANDIT, TEAM.POLICE, TEAM.SPECTATOR]:
		super(remote_id, team)

func RPC_request_respawn_self(remote_id: int):
	if current_phase in [PHASE.WAITINGROOM, PHASE.PREGAME]:
		super(remote_id)

func _on_phase_started(prev_phase: GamemodeManager.PHASE) -> void:
	if not Network.is_host:
		return
	super(prev_phase)
	profit_logger.earnings_enabled = false
	match current_phase:
		PHASE.WAITINGROOM, PHASE.SETUP:
			_holds.clear()
			Network.send(0, self, "RPC_bomb_site", [-1, 0.0])
		PHASE.INGAME:
			# Include members admitted after the previous waiting-room transition.
			Network.send(0, self, "RPC_update_current_round", [current_round])
			_guard_portraits()
			_elapsed = 0.0
			_check_in = 0.25
			_had_attackers = not get_all_player_ids(TEAM.BANDIT).is_empty()
			_had_defenders = not get_all_player_ids(TEAM.POLICE).is_empty()
			# Solo defenders can practice either retake without a second player.
			practice = Network.is_offline_lobby and _had_defenders and not _had_attackers

# The native camera binds head nodes to delayed portrait callbacks. A short
# round or disconnect can free the subject before that timer fires.
func _guard_portraits() -> void:
	for link in newspaper_manager.get_incoming_connections():
		var trigger: Signal = link.signal
		var photo: Callable = link.callable
		if not trigger.get_object() is SceneTreeTimer or photo.get_method() != &"take_photo":
			continue
		var args := photo.get_bound_arguments()
		if args.size() == 3 and args[2] == NewspaperManager.PHOTOTYPE.HEADSHOT:
			trigger.disconnect(photo)
			trigger.connect(_take_portrait.bind(args[0]), CONNECT_ONE_SHOT)

func _take_portrait(subject) -> void:
	if is_instance_valid(subject) and current_phase == PHASE.INGAME:
		newspaper_manager.take_photo(subject, subject, NewspaperManager.PHOTOTYPE.HEADSHOT)

func _on_phase_ended(prev_phase: GamemodeManager.PHASE) -> void:
	if not Network.is_host:
		return
	if current_phase == PHASE.PREGAME:
		var solo: bool = Network.is_offline_lobby
		var attackers := get_all_player_ids(TEAM.BANDIT)
		var defenders := get_all_player_ids(TEAM.POLICE)
		if (attackers.is_empty() and defenders.is_empty()) or (not solo and (attackers.is_empty() or defenders.is_empty())):
			Globals.send_system_message(0, "Choose a team to practice." if solo else "Defusal needs players on both teams.")
			_on_cancel_button_hold_pressed()
			return
	if current_phase == PHASE.INGAME:
		if armed >= 0:
			_finish(true, "Bomb detonated at " + letter(armed), true)
		else:
			_finish(false, "Sites held until timeout")
		return
	super(prev_phase)
	profit_logger.earnings_enabled = false

func _on_team_defeated(_team):
	# Recheck the current avatars after death/arrest. Also catches disconnects.
	_check_in = 0.0

func _alive(id: int) -> Human:
	var player := Globals.get_player_by_id(id)
	if not is_instance_valid(player) or not is_instance_valid(player.avatar):
		return null
	var human := player.avatar as Human
	if not human or human.id != id or not human.alive or human.is_arrested:
		return null
	if human.team != get_player_stat(id, "team") or human.team not in [TEAM.BANDIT, TEAM.POLICE]:
		return null
	return human

func _survivors(team: int) -> bool:
	for id in get_all_player_ids(team):
		if _alive(id):
			return true
	return false

func _check_elimination() -> void:
	if armed < 0 and _had_attackers and not _survivors(TEAM.BANDIT):
		_finish(false, "Attackers eliminated")
	elif _had_defenders and not _survivors(TEAM.POLICE):
		_finish(true, "Defenders eliminated")

func letter(index: int) -> String:
	return "A" if index == 0 else "B"

# Use the same volume and unobstructed path on the client and host. The
# native player only computes is_grounded on the owning peer.
func _site_at(human: Human) -> int:
	if not human or human.is_ragdoll or human.is_stunned or human.is_restrained:
		return -1
	var body := human.hips.global_position
	for i in sites.size():
		var diff := body - sites[i]
		if diff.y < 0.15 or diff.y > 1.55 or Vector2(diff.x, diff.z).length() > RADIUS:
			continue
		var query := PhysicsRayQueryParameters3D.create(body, sites[i] + Vector3.UP * 0.28, 1)
		if level.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			return i
	return -1

func _can_work(human: Human, index: int) -> bool:
	if not human or index < 0 or index >= sites.size():
		return false
	if armed == -1:
		return human.team == TEAM.BANDIT
	return human.team == TEAM.POLICE and armed == index

func _local_input(delta: float) -> void:
	var human := _alive(Network.steam_id)
	var player := Globals.get_player_by_id(Network.steam_id)
	var index := -1
	if human and not (player.is_typing or player.pause_menu.visible or player.buy_menu_active
			or player.admin_menu_active or player.input_holding_show_inventory or human.free_mouse_override):
		index = _site_at(human)
		if practice and armed < 0 and index >= 0:
			_plant(index)
	nearby = index if _can_work(human, index) else -1
	var held := nearby if Input.is_action_pressed(INTERACT) else -1
	_send_in -= delta
	if held != _sent or (held >= 0 and _send_in <= 0.0):
		if held != _sent:
			progress = 0.0
		_sent = held
		_send_in = HEARTBEAT
		Network.send(1, self, "RPC_bomb_hold", [held, current_round])

# Only intent and round number cross the network. Never accept client
# positions, teams, elapsed time or a claim that the objective completed.
func RPC_bomb_hold(remote_id: int, index: int, number: int) -> void:
	if not Network.is_host or game_ended or current_phase != PHASE.INGAME or number != current_round:
		return
	if remote_id not in Network.lobby_verified_members or not _can_work(_alive(remote_id), index):
		_holds.erase(remote_id)
		return
	if not _holds.has(remote_id) or _holds[remote_id].site != index:
		_holds[remote_id] = {"site": index, "start": _elapsed, "last": _elapsed, "fresh": true}
	var work: Dictionary = _holds[remote_id]
	work.last = _elapsed
	work.fresh = true

func _tick_holds() -> void:
	for id in _holds.keys():
		var work: Dictionary = _holds[id]
		var human := _alive(id)
		if _elapsed - work.last > MAX_GAP or not _can_work(human, work.site) or _site_at(human) != work.site:
			_holds.erase(id)
			if id in Network.lobby_verified_members:
				Network.send(id, self, "RPC_bomb_progress", [work.site, 0.0])
			continue
		# Do not complete a hold on a stale heartbeat, even at the deadline.
		if not work.fresh:
			continue
		work.fresh = false
		var fraction: float = (work.last - work.start) / (plant_seconds if armed < 0 else disarm_seconds)
		if fraction < 1.0:
			Network.send(id, self, "RPC_bomb_progress", [work.site, fraction])
		elif armed < 0:
			_plant(work.site)
			return
		else:
			_finish(false, "Bomb defused at " + letter(armed))
			return

func _physics_process(delta: float) -> void:
	if current_phase != PHASE.INGAME or game_ended or not hud:
		return
	if round_timer.time_left <= 0.0:
		return
	_elapsed += delta
	_local_input(delta)
	if not Network.is_host:
		return
	_check_in -= delta
	if _check_in <= 0.0 or not _holds.is_empty():
		_check_in = 0.2
		_check_elimination()
	if not game_ended:
		_tick_holds()

func _plant(index: int) -> void:
	if not Network.is_host or armed >= 0 or game_ended or current_phase != PHASE.INGAME:
		return
	_holds.clear()
	Network.send(0, self, "RPC_bomb_site", [index, fuse_seconds])
	Globals.send_system_message(0, "Bomb planted at %s. SMOG has %s to defuse." % [letter(index), _duration(fuse_seconds)])

func RPC_bomb_progress(remote_id: int, index: int, fraction: float) -> void:
	if Network.is_member_host(remote_id) and _sent == index:
		progress = clampf(fraction, 0.0, 1.0)

func RPC_bomb_site(remote_id: int, index: int, remaining: float) -> void:
	if not Network.is_member_host(remote_id) or index < -1 or index >= sites.size():
		return
	armed = index
	progress = 0.0
	_sent = -1
	nearby = -1
	practice = false
	if armed >= 0 and remaining > 0.0:
		# Replace the round clock, including when the plant beats expiry
		# by just one frame. Keep the native timer's phase-end callback.
		round_timer.start(remaining)
		context_scenario_label.visible = false
		current_phase_label.text = "BOMB AT " + letter(armed)
	hud.show_site(armed)

func _finish(attackers: bool, reason: String, detonate := false) -> void:
	if not Network.is_host or game_ended or current_phase != PHASE.INGAME:
		return
	game_ended = true
	_holds.clear()
	round_timer.stop()
	var winner := TEAM.BANDIT if attackers else TEAM.POLICE
	profit_logger.earnings_enabled = true
	profit_logger.add_profit(winner, payout, reason)
	profit_logger.earnings_enabled = false
	if detonate:
		Globals.spawn_effect("explosion", sites[armed] + Vector3.UP * 0.25)
	Globals.send_system_message(0, reason)
	newspaper_manager.current_headline = reason
	newspaper_manager.current_photos_data = []
	for kind in [NewspaperManager.PHOTOTYPE.KILL, NewspaperManager.PHOTOTYPE.DUMMY]:
		var photo: Image = newspaper_manager.get_photo(kind)
		if not photo:
			photo = newspaper_manager.get_photo(NewspaperManager.PHOTOTYPE.DUMMY)
		if photo:
			newspaper_manager.current_photos_data.append(photo.get_data())
	newspaper_manager.clear()
	print("[Defusal] ", reason, " / team ", winner)
	Network.send(0, self, "RPC_start_phase", [PHASE.WIN, 0.0])
	profit_logger.prepare_win_sequence(true)
