extends "res://levels/gamemodes/tdm/gamemode_tdm.gd"
## The native team mode supplies setup, equipment, arrest and death signals,
## round cleanup, payouts and the final match screen. Only the host scores.

const RADIUS := 2.4
const HEIGHT := 2.7
const EXIT_COLOR := Color("72efbe")
const CASE_COLOR := Color("ffc766")

var payout := 2500
var case_return := 25.0
var case_target := 0
# Keep the original A/B indices even when only B is in play. The inactive
# slot stays empty through setup, recovery and later rounds.
var _targets: Array[int] = [0, 1]
var homes: Array[Vector3] = []
var extraction: Vector3
var depot_station: Node3D
const FREIGHT := Vector3(-10,0.25,-69.55)
var cases: Array[Item] = [null, null]
var test_layout := false
var _away := [0.0, 0.0]
var _orphan_time := [0.0, 0.0]
var _had_raiders := false
var _had_guards := false
var _next_count := 0.0
var _markers := Node3D.new()
var _board := preload("case_board.gd").new()


class BankKit extends Kit:
	# A native kit allows four utility items. Preserve the two starting
	# weapon roles and leave the player's explicit kit selection alone.
	func get_loadout(_seed: int, team: int = 0):
		var guard := team == GamemodeManager.TEAM.POLICE
		return {
			0: ["mp", "tt"] if guard else ["pm"],
			1: ["magazine_mp", "magazine_mp", "magazine_mp"] if guard else ["magazine_pm", "magazine_pm", "magazine_pm", "magazine_pm"],
			2: ["magazine_tt", "magazine_tt", "magazine_tt"] if guard else [],
			3: ["frag_grenade", "smoke_grenade", "explosive_charge", "detonator"]
		}


func respawn_player(player_id: int, override_spawnpoint_pool: Array = []) -> Avatar:
	var modes := get_node_or_null("/root/GameModes")
	if modes and modes.has_method("spawn_pool"):
		return super(player_id, modes.spawn_pool(self, player_id, override_spawnpoint_pool))
	return super(player_id, override_spawnpoint_pool)

func _ready() -> void:
	var rules: Dictionary = get_node("/root/GameModes").match_rules(self) if has_node("/root/GameModes") else {}
	payout = rules.get("payout", payout)
	case_return = rules.get("case_return", case_return)
	case_target = rules.get("case_target", case_target)
	if case_target in [1, 2]:
		_targets = [case_target - 1]
	if not _locations():
		push_error("[Bank Raid] Map needs two objective locations and an exit.")
		if Network.is_host:
			return_to_lobby.call_deferred()
		return
	_markers.name = "Objectives"
	_board.name = "LocationPhotos"
	add_child(_board)
	if not test_layout:
		default_kit = BankKit.new()
		var content = level.map.get("content")
		if content is String:
			_board.setup(content, case_target)
	_markers.hide()
	add_child(_markers)
	for i in _targets:
		_marker("SPECIMEN A" if i == 0 else "SPECIMEN B", homes[i], CASE_COLOR)
	_marker("EXTRACT", extraction, EXIT_COLOR)
	_exit_ring()
	if level.level_reference.get_meta("map_pack_id","") == "saloon":
		depot_station = Node3D.new()
		_markers.add_child(depot_station)
		_marker("FREIGHT  /  EXTRACT",FREIGHT,EXIT_COLOR)
		_markers.get_child(-1).reparent(depot_station)
		_exit_ring(FREIGHT)
		_markers.get_child(-1).reparent(depot_station)
		depot_station.visible = false
	var objective := "SPECIMEN A" if case_target == 1 else "SPECIMEN B"
	var either := _targets.size() == 2
	_scenario("raid", "TAKE A BRIEFCASE" if either else "TAKE " + objective, CASE_COLOR, [
		"Take either case with a free hand." if either else "Pick up the case with a free hand.",
		"Carry it into the green extraction ring.",
		"Or eliminate every guard before timeout."
	])
	_scenario("guard", "DEFEND BOTH CASES" if either else "DEFEND " + objective, EXIT_COLOR, [
		"Stop the raiders reaching extraction.",
		"Eliminate or arrest every raider,",
		"or hold until the clock runs out."
	])
	if Network.is_host:
		Globals.disable_achievements()
	profit_logger.earnings_enabled = false
	super()
	print("[Bank Raid] ", "Test layout" if test_layout else "Map objectives", " ", homes, " exit ", extraction)


func _locations() -> bool:
	var map := level.get_node_or_null("map")
	if map and map.has_meta("bank_cases") and map.has_meta("bank_exit"):
		var locations = map.get_meta("bank_cases")
		var destination = map.get_meta("bank_exit")
		if locations is Array and locations.size() == 2 and destination is Vector3:
			if locations[0] is Vector3 and locations[1] is Vector3:
				homes.assign(locations)
				extraction = destination
				return true
		return false
	if not level.duffel_spawnpoint or not level.hostage_spawnpoint or not level.duffel_depot:
		return false
	test_layout = true
	homes = [level.duffel_spawnpoint.global_position, level.hostage_spawnpoint.global_position]
	extraction = level.duffel_depot.global_position
	return true


func _scenario(key: String, title: String, color: Color, lines: Array[String]) -> void:
	var briefing := Scenario.new()
	briefing.name = title
	briefing.color = color
	briefing.desc_lines = lines
	scenario_list[key] = briefing


func setup_briefing():
	police_scenario_id = "guard"
	bandit_scenario_id = "raid"
	var title := "BANK RAID / TEST" if test_layout else "BANK RAID"
	for id in get_all_player_ids():
		var side = get_player_stat(id, "team")
		var scenario := bandit_scenario_id if side == TEAM.BANDIT else police_scenario_id
		Network.send(id, buy_menu, "RPC_set_briefing_info", [side, scenario, title])


func _marker(title: String, point: Vector3, tint: Color) -> void:
	# Fixed objectives only. Never track a carrier through walls.
	var label := Label3D.new()
	label.text = title
	label.modulate = tint
	label.outline_modulate = Color("101319")
	label.outline_size = 7
	label.font_size = 26
	label.pixel_size = 0.0014
	label.fixed_size = true
	label.no_depth_test = true
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = point + Vector3.UP * 1.48
	_markers.add_child(label)


func _exit_ring(at: Vector3 = extraction) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = RADIUS - 0.055
	mesh.outer_radius = RADIUS + 0.055
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = EXIT_COLOR
	mesh.material = mat
	var ring := MeshInstance3D.new()
	ring.mesh = mesh
	ring.position = at + Vector3.UP * 0.035
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_markers.add_child(ring)


func _process(delta: float) -> void:
	super(delta)
	if depot_station: depot_station.visible = _freight_ready()
	_markers.visible = current_phase == PHASE.INGAME and not Globals.hud_hidden
	_board.show_for(current_phase in [PHASE.SETUP, PHASE.INGAME] and not Globals.hud_hidden)


func _on_phase_started(previous: GamemodeManager.PHASE) -> void:
	if not Network.is_host:
		return
	super(previous)
	match current_phase:
		PHASE.WAITINGROOM:
			cases.fill(null)
		PHASE.SETUP:
			_had_raiders = not get_all_player_ids(TEAM.BANDIT).is_empty()
			_had_guards = not get_all_player_ids(TEAM.POLICE).is_empty()
			for i in _targets:
				_spawn_case(i)
		PHASE.INGAME:
			profit_logger.earnings_enabled = false
			_next_count = 0.2
			if test_layout:
				Globals.send_system_message(0, "Bank Raid test layout. Using this map's standard mission locations.")


func _on_phase_ended(previous: GamemodeManager.PHASE) -> void:
	if not Network.is_host:
		return
	if current_phase == PHASE.INGAME:
		_finish(TEAM.POLICE, "Time expired")
	else:
		super(previous)


func _spawn_case(i: int) -> void:
	_away[i] = 0.0
	_orphan_time[i] = 0.0
	# Lay the case on its broad face, with the handle oriented toward the aisle.
	var rotation := Vector3(0, PI / 2, PI / 2)
	var at := homes[i] + Vector3.UP * 0.125 - Basis.from_euler(rotation).y * 0.25
	cases[i] = Globals.spawn_object("bank_case", Network.steam_id, at, rotation)
	Network.send(0, cases[i], "RPC_specimen", [i])


func _active(human: Human) -> bool:
	return is_instance_valid(human) and human.alive and not human.is_arrested \
		and is_instance_valid(Globals.get_player_by_id(human.id)) and get_player_stat(human.id, "team") == human.team


func can_take_case(item: Item, human: Human) -> bool:
	if game_ended or current_phase != PHASE.INGAME or not is_instance_valid(item) or item not in cases or not _active(human):
		return false
	if human.team != TEAM.BANDIT:
		Globals.send_system_message(human.id, "Only raiders can carry a briefcase.")
		return false
	return human.hips.global_position.distance_to(item.global_position) < 2.75


func _freight_ready() -> bool:
	if not depot_station or current_phase != PHASE.INGAME: return false
	var station := level.map.get_node_or_null("Mechanisms")
	return station != null and station.train_stopped

func in_exit(point: Vector3) -> bool:
	if _freight_ready():
		var site := point - FREIGHT
		if site.y >= -0.05 and site.y <= HEIGHT and site.x*site.x+site.z*site.z<=RADIUS*RADIUS:
			return true
	var v := point - extraction
	return v.y >= -0.05 and v.y <= HEIGHT and v.x * v.x + v.z * v.z <= RADIUS * RADIUS


func _on_ground(human: Human) -> bool:
	# Remote humans skip the native movement controller on the host, so
	# is_grounded is only reliable for the local avatar. Check replicated feet.
	if human.authority and not human.is_grounded:
		return false
	var space := human.get_world_3d().direct_space_state
	for foot in [human.foot_L, human.foot_R]:
		var p: Vector3 = foot.global_position
		var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.1, p + Vector3.DOWN * 0.26, 1)
		if not space.intersect_ray(ray).is_empty():
			return true
	return false


func _on_team_defeated(_team):
	if Network.is_host and current_phase == PHASE.INGAME:
		_check_teams.call_deferred()


func _has_survivor(team: TEAM) -> bool:
	for id in get_all_player_ids(team):
		if _active(Globals.get_human_by_id(id)):
			return true
	return false


func _check_teams() -> void:
	# Despawning the map also removes every player. A deferred defeat
	# callback must not pay a win after a mid-round return to the lobby.
	if not Globals.main.lobby_menu.in_level: return
	# Ignore empty teams in solo practice. Recount to handle disconnects and
	# simultaneous defeats. A raid needs a surviving bandit to win.
	if _had_raiders and not _has_survivor(TEAM.BANDIT):
		_finish(TEAM.POLICE, "All raiders stopped")
	elif _had_guards and not _has_survivor(TEAM.POLICE):
		_finish(TEAM.BANDIT, "All guards eliminated")


func _physics_process(delta: float) -> void:
	if not Network.is_host or game_ended or current_phase != PHASE.INGAME or not Globals.main.lobby_menu.in_level:
		return
	_next_count -= delta
	if _next_count <= 0.0:
		_next_count = 0.25
		_check_teams()
	if game_ended:
		return
	for i in _targets:
		var item := cases[i]
		if not is_instance_valid(item):
			_spawn_case(i)
			continue
		var pos := item.global_position
		if item.is_attached:
			_away[i] = 0.0
			var arm := item.anchor_master as Arm if is_instance_valid(item.anchor_master) else null
			if not arm or not is_instance_valid(arm.human) or not _active(arm.human) or arm.human.team != TEAM.BANDIT or arm.attached_item != item:
				Network.send(0, item, "RPC_detach", [0.0, Vector3.ZERO, true])
				continue
			if in_exit(pos) and in_exit(arm.human.hips.global_position) and round_timer.time_left > 0.0 and _on_ground(arm.human):
				_finish(TEAM.BANDIT, "Briefcase extracted")
				return
		else:
			# Normal swaps keep a pin for one frame. A disconnect may leave a
			# permanent pin or an owner who can no longer simulate this item.
			var orphan := is_instance_valid(item.pin) or Network.get_authority(item) not in Network.lobby_verified_members
			_orphan_time[i] = _orphan_time[i] + delta if orphan else 0.0
			_away[i] = _away[i] + delta if pos.distance_to(homes[i]) > 1.5 else 0.0
			if _away[i] >= case_return or _orphan_time[i] > 0.5 or pos.y < minf(homes[i].y, extraction.y) - 15.0:
				Globals.remove_object(item)
				_spawn_case(i)
				Globals.send_system_message(0, "Unattended briefcase returned to " + ("A" if i == 0 else "B"))


func _finish(winner: TEAM, reason: String) -> void:
	if not Network.is_host or game_ended or current_phase != PHASE.INGAME or not Globals.main.lobby_menu.in_level:
		return
	game_ended = true
	round_timer.stop()
	profit_logger.earnings_enabled = true
	profit_logger.add_profit(winner, payout, reason)
	profit_logger.earnings_enabled = false
	newspaper_manager.current_headline = "Raiders Overrun Bank" if winner == TEAM.BANDIT else "SMOG Stops Bank Raid"
	newspaper_manager.current_photos_data = []
	for kind in [NewspaperManager.PHOTOTYPE.KILL, NewspaperManager.PHOTOTYPE.DUFFEL_TAKE]:
		var picture: Image = newspaper_manager.get_photo(kind)
		if not picture:
			picture = newspaper_manager.get_photo(NewspaperManager.PHOTOTYPE.DUMMY)
		if picture:
			newspaper_manager.current_photos_data.append(picture.get_data())
	newspaper_manager.clear()
	Network.send(0, self, "RPC_start_phase", [PHASE.WIN, 0.0])
	profit_logger.prepare_win_sequence(true)
	print("[Bank Raid] ", reason, " / team ", winner)
