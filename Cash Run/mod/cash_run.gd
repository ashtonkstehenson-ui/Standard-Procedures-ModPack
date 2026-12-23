extends "res://levels/gamemodes/tdm/gamemode_tdm.gd"

# The inherited scene supplies native team selection, kits, setup barriers,
# match progression and score screens. Only the host resolves captures and team defeats.
const StatusHUD = preload("status.gd")
const Bag = preload("sealed_bag.gd")
enum State { GUARDED, RELOCATING, STOLEN, DROPPED, RETURNED, CAPTURED, DEFENDED, ELIMINATED }

var bag_return := 20.0
var payout := Bag.CASH
var fixed_bag := false
var home: CollisionShape3D
var extraction: CollisionShape3D
var bag: Item
var hud: CanvasLayer
var state := -1
var had_attackers := false
var had_defenders := false
var fallen_officers := {}
var returning := false
var orphan_seconds := 0.0
var dropped_at := Vector3.ZERO
var loose_seconds := 0.0
var had_thief := false
var check_players_in := 0.0

func respawn_player(player_id: int, override_spawnpoint_pool: Array = []) -> Avatar:
	var modes := get_node_or_null("/root/GameModes")
	if modes and modes.has_method("spawn_pool"):
		return super(player_id, modes.spawn_pool(self, player_id, override_spawnpoint_pool))
	return super(player_id, override_spawnpoint_pool)

func _ready() -> void:
	var rules: Dictionary = get_node("/root/GameModes").match_rules(self) if has_node("/root/GameModes") else {}
	bag_return = rules.get("bag_return", bag_return)
	payout = rules.get("payout", payout)
	fixed_bag = rules.get("fixed_bag", fixed_bag)
	# Let a custom level align its native spawns and depots before the HUD,
	# round setup and team selection read them. Stock maps need no changes.
	if level.has_method("configure_cash_run"):
		level.call("configure_cash_run")
	home = _depot_box(level.hostage_depot)
	extraction = _depot_box(level.duffel_depot)
	if not home or not extraction or not level.duffel_spawnpoint or not inside(home, level.duffel_spawnpoint.global_position):
		push_error("[Cash Run] This map lacks compatible spawn zones.")
		if Network.is_host:
			return_to_lobby.call_deferred()
		return
	_add_briefing("cr_guard", "GUARD THE CASH", Color("85d8ff"), [
		"Keep the sealed bag inside the blue line.",
		"Only attackers can carry the bag." if fixed_bag else "Carry it by hand to reposition it.",
		"Stop the thieves or hold until timeout."
	])
	_add_briefing("cr_steal", "STEAL THE CASH", Color("ffd077"), [
		"Take the sealed bag from the blue zone.",
		"Carry it into the gold extraction zone.",
		"Or eliminate every SMOG officer."
	])
	hud = StatusHUD.new()
	add_child(hud)
	hud.setup(self, home, extraction)
	if Network.is_host:
		Globals.disable_achievements()
	profit_logger.earnings_enabled = false
	super()
	print("[Cash Run] Ready on ", level.level_reference.name)

func _depot_box(depot: Area3D) -> CollisionShape3D:
	if depot:
		for child in depot.get_children():
			if child is CollisionShape3D and child.shape is BoxShape3D and not child.disabled:
				return child
	return null

# Both native depots are oriented boxes. Check their actual local bounds even
# when a held item has collision layers disabled by the game.
func inside(zone: CollisionShape3D, point: Vector3) -> bool:
	var p := zone.to_local(point).abs()
	var half: Vector3 = zone.shape.size * 0.5
	return p.x <= half.x and p.y <= half.y and p.z <= half.z

func _add_briefing(key: String, title: String, tint: Color, lines: Array[String]) -> void:
	var briefing := Scenario.new()
	briefing.name = title
	briefing.color = tint
	briefing.desc_lines = lines
	scenario_list[key] = briefing

func setup_briefing():
	police_scenario_id = "cr_guard"
	bandit_scenario_id = "cr_steal"
	for id in get_all_player_ids():
		var team = get_player_stat(id, "team")
		var key := bandit_scenario_id if team == TEAM.BANDIT else police_scenario_id
		Network.send(id, buy_menu, "RPC_set_briefing_info", [team, key, "CASH RUN"])

func _on_phase_started(prev_phase: GamemodeManager.PHASE) -> void:
	if not Network.is_host:
		return
	super(prev_phase)
	match current_phase:
		PHASE.SETUP:
			had_attackers = not get_all_player_ids(TEAM.BANDIT).is_empty()
			had_defenders = not get_all_player_ids(TEAM.POLICE).is_empty()
			fallen_officers.clear()
			check_players_in = 0.0
			returning = false
			_spawn_bag()
		PHASE.INGAME:
			check_players_in = 0.20
			profit_logger.earnings_enabled = false
		PHASE.WAITINGROOM:
			bag = null
			state = -1

func _on_phase_ended(prev_phase: GamemodeManager.PHASE) -> void:
	if not Network.is_host:
		return
	if current_phase == PHASE.INGAME:
		_finish(false, "Time expired")
		return
	super(prev_phase)
	profit_logger.earnings_enabled = false

func human_killed(human: Human):
	if Network.is_host and current_phase in [PHASE.SETUP, PHASE.INGAME] and human.team == TEAM.POLICE:
		fallen_officers[human.id] = true
		had_defenders = true
	super(human)

func _on_team_defeated(_team):
	# Native death processing can emit defeat before detaching the victim.
	if Network.is_host and current_phase == PHASE.INGAME and not game_ended:
		_check_teams.call_deferred()

func _check_teams() -> void:
	if not Network.is_host or current_phase != PHASE.INGAME or game_ended:
		return
	if not Globals.main.lobby_menu.in_level or round_timer.time_left <= 0.0:
		return
	var attackers_alive := false
	for id in get_all_player_ids(TEAM.BANDIT):
		if _active(Globals.get_human_by_id(id)):
			attackers_alive = true
			had_attackers = true
			break
	# As in Bank Raid, a simultaneous wipe leaves the objective defended.
	if not attackers_alive:
		if had_attackers:
			_finish(false, "No attackers remaining")
		return
	var defenders = get_all_player_ids(TEAM.POLICE)
	# An empty practice side or a disconnect is not proof of a death.
	if defenders.is_empty():
		return
	for id in defenders:
		var officer: Human = Globals.get_human_by_id(id)
		if is_instance_valid(officer) and officer.alive:
			had_defenders = true
			return
		if not is_instance_valid(officer) and not fallen_officers.has(id):
			return
	if had_defenders:
		_finish(true, "All SMOG officers eliminated", true)

func _active(human: Human) -> bool:
	if not is_instance_valid(human) or not human.alive or human.is_arrested:
		return false
	var player := Globals.get_player_by_id(human.id)
	return is_instance_valid(player) and player.avatar == human and human.team in [TEAM.POLICE, TEAM.BANDIT] \
		and get_player_stat(human.id, "team") == human.team

func _spawn_bag() -> void:
	var marker := level.duffel_spawnpoint
	bag = Globals.spawn_object("cash_run_bag", Network.steam_id, marker.global_position, marker.global_rotation)
	# Loose gear can drive an untouched bag through the floor. Hold it at
	# the marker until the first legal pickup. Native Item.RPC_attach
	# enables physics for the carrying peer, including on a later drop.
	bag.freeze = true
	had_thief = false
	orphan_seconds = 0.0
	loose_seconds = 0.0
	_publish(State.GUARDED)

func can_take(item: Item, human: Human) -> bool:
	if not Network.is_host or game_ended or returning or item != bag or not _active(human):
		return false
	if current_phase not in [PHASE.SETUP, PHASE.INGAME]:
		return false
	if human.team == TEAM.POLICE:
		if fixed_bag:
			Globals.send_system_message(human.id, "Guard the bag. Only attackers can carry it this match.")
			return false
		if not inside(home, item.global_position) or not inside(home, human.hips.global_position):
			Globals.send_system_message(human.id, "SMOG can only move the bag inside the blue zone.")
			return false
		return true
	return current_phase == PHASE.INGAME and (had_thief or inside(home, item.global_position))

func _physics_process(delta: float) -> void:
	if not Network.is_host or game_ended or current_phase not in [PHASE.SETUP, PHASE.INGAME]:
		return
	check_players_in -= delta
	if check_players_in <= 0.0:
		check_players_in = 0.25
		_check_teams()
	if game_ended or returning:
		return
	if not is_instance_valid(bag):
		_spawn_bag()
		return
	var pos := bag.global_position
	var in_home := inside(home, pos)
	# A disconnect can remove the hand before Item finishes freeing its pin.
	# Allow the usual asynchronous detach to complete before recovering it.
	if not bag.is_attached and (is_instance_valid(bag.pin) or Network.get_authority(bag) not in Network.lobby_verified_members):
		orphan_seconds += delta
		if orphan_seconds > 0.5:
			_return_bag("Lost carrier. The bag is back in the guard zone.")
			return
	else:
		orphan_seconds = 0.0
	if bag.is_attached:
		var arm := bag.anchor_master as Arm if is_instance_valid(bag.anchor_master) else null
		if not is_instance_valid(arm) or not is_instance_valid(arm.human) or not _active(arm.human) or arm.attached_item != bag:
			Network.send(0, bag, "RPC_detach", [0.0, Vector3.ZERO, true])
			return
		var human: Human = arm.human
		var body := human.hips.global_position
		if human.team == TEAM.POLICE:
			had_thief = false
			if fixed_bag:
				_return_bag("Only attackers can carry the bag this match.")
			elif not in_home or not inside(home, body):
				_return_bag("SMOG must keep the bag inside the blue zone.")
			else:
				_publish(State.RELOCATING)
		elif current_phase == PHASE.INGAME:
			if not had_thief and newspaper_manager.photos_duffel_take.is_empty():
				newspaper_manager.take_photo(human.head, bag, NewspaperManager.PHOTOTYPE.DUFFEL_TAKE)
			had_thief = true
			loose_seconds = 0.0
			_publish(State.STOLEN)
			if inside(extraction, pos) and inside(extraction, body) and round_timer.time_left > 0.0:
				_finish(true, "Sealed bag delivered")
		else:
			_return_bag("The raid has not started.")
		return

	# Loose throws, kicks and physics grabs never score. A stolen bag dropped
	# outside the guard zone stays available for a teammate to recover.
	if in_home:
		had_thief = false
		loose_seconds = 0.0
		_publish(State.GUARDED)
	elif not had_thief:
		_return_bag("Bag returned to the guard zone.")
	else:
		if state != State.DROPPED:
			dropped_at = pos
			_publish(State.DROPPED)
		loose_seconds += delta
		if loose_seconds >= bag_return or pos.distance_to(dropped_at) > 3.0:
			_return_bag("Unattended bag returned to SMOG.")

func _return_bag(message: String) -> void:
	if returning:
		return
	returning = true
	bag.can_pick_up = false
	_publish(State.RETURNED)
	Globals.send_system_message(0, message)
	if bag.is_attached:
		Network.send(0, bag, "RPC_detach", [0.0, Vector3.ZERO, true])
	# The stock release clears its hand joint on the next process frame.
	# Replace through the native spawner so a previous owner's physics packets
	# and any secondary grab pins cannot pull the returned item back out.
	var old := bag
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree() or old != bag or not Network.is_host:
		return
	if is_instance_valid(old):
		Globals.remove_object(old)
	if not game_ended and current_phase in [PHASE.SETUP, PHASE.INGAME]:
		_spawn_bag()
	returning = false

func _publish(value: State) -> void:
	if state != value:
		Network.send(0, self, "RPC_cash_status", [value])

func RPC_cash_status(remote_id: int, value: int) -> void:
	if not Network.is_member_host(remote_id) or value < 0 or value >= State.size():
		return
	state = value
	hud.set_status(value)
	print("[Cash Run] ", State.keys()[value])

func _finish(attackers_won: bool, reason: String, eliminated := false) -> void:
	if not Network.is_host or game_ended or current_phase != PHASE.INGAME:
		return
	game_ended = true
	round_timer.stop()
	_publish(State.ELIMINATED if eliminated else (State.CAPTURED if attackers_won else State.DEFENDED))
	var winner := TEAM.BANDIT if attackers_won else TEAM.POLICE
	profit_logger.earnings_enabled = true
	profit_logger.add_profit(winner, payout, reason)
	profit_logger.earnings_enabled = false
	newspaper_manager.current_headline = "SMOG Squad Eliminated" if eliminated else ("Zelenomash Escapes With Sealed Cash" if attackers_won else "SMOG Foils Cash Raid")
	newspaper_manager.current_photos_data = []
	for photo_type in [NewspaperManager.PHOTOTYPE.DUFFEL_TAKE, NewspaperManager.PHOTOTYPE.KILL]:
		var photo: Image = newspaper_manager.get_photo(photo_type)
		if not photo:
			photo = newspaper_manager.get_photo(NewspaperManager.PHOTOTYPE.DUMMY)
		if photo:
			newspaper_manager.current_photos_data.append(photo.get_data())
	newspaper_manager.clear()
	Network.send(0, self, "RPC_start_phase", [PHASE.WIN, 0.0])
	profit_logger.prepare_win_sequence(true)
