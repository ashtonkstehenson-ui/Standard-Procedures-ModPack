extends "modes.gd"
## Test each selectable mode at its real host spawn boundary. On the team
## maps the only fresh pad is deliberately under an opponent's feet.
const Spacing = preload("../mod/spawn_spacing.gd")

func run_matches():
	if not check(Network.is_host and Network.is_offline_lobby and Network.lobby_members == [Network.steam_id], "lab host"): return
	for ref in Globals.gamemode_references:
		if not ref: continue
		var caption: String = ref.name
		if not await choose_mode(caption): return
		var row = null
		for option in lobby.level_picker_vbox.get_children():
			if option.visible and not option.select_button.disabled and option.level_reference.name == "Street":
				row = option
		if not check(row != null,"Street offered"): return
		record("BEGIN " + caption)
		await load_mode(row, caption)
		if failed: return
		mode._on_bandit_join_button_pressed()
		await frames(6)
		mode._on_start_match_button_hold_pressed()
		await frames(9)
		mode._on_skip_button_hold_pressed()
		await frames(133)
		if caption == "GUN GAME":
			mode._on_skip_button_hold_pressed()
			await frames(100)
			if is_instance_valid(mode.practice_target):
				Globals.remove_human(mode.practice_target)
				mode.practice_target = null
				await frames(5)
		if not check(mode.current_phase in [mode.PHASE.SETUP, mode.PHASE.INGAME], "active round"): return
		var sides := [mode.TEAM.BANDIT]
		if caption not in Spacing.SCATTERED: sides.append(mode.TEAM.POLICE)
		for team in sides:
			await challenge(caption, team)
			if failed: return
		mode.return_to_lobby()
		await frames(72)
		if not check(lobby.visible and not is_instance_valid(mode), "lobby restored"): return
		completed += 1
	check(completed == 10, "checked %d modes" % completed)

func challenge(caption: String, team: int):
	var uid := Network.steam_id
	mode.set_player_stat(uid,"team",team)
	var ffa := caption in Spacing.SCATTERED
	var side: Node3D = mode.level.bandit_spawnpoints if team == mode.TEAM.BANDIT else mode.level.police_spawnpoints
	var points: Array = mode.level.random_spawnpoints.get_children() if ffa else side.get_children()
	var opponent: Human = Globals.spawn_human(0, team if ffa else (3-team))
	opponent.enable_brainless = true
	opponent.RPC_setup(uid, false, false, false, false, false)
	var target: Spawnpoint = points[0]
	opponent.RPC_teleport_to(uid, target.global_position + Vector3.UP * 0.5, Vector3.ZERO)
	for point in points: point.occupy()
	target.occupancy_timer.stop()
	var expected := points.duplicate()
	if not ffa and mode.current_phase == mode.PHASE.INGAME:
		expected.append_array(Spacing.reserves(mode.level,side))
	var optimal := 0.0
	for point in expected:
		optimal = maxf(optimal, point.global_position.distance_to(target.global_position))
	var actor: Human = mode.respawn_player(uid)
	if not check(is_instance_valid(actor) and actor.team == team, "same team"): return
	var pos := actor.hips.global_position
	var gap := pos.distance_to(opponent.hips.global_position)
	var legal := false
	for point in expected:
		if (point.global_position + Vector3.UP * 0.5).distance_to(pos) < 0.1: legal = true
	# Preserve the best available clearance band. Within it a screened
	# location may be closer than the furthest watched marker.
	var required := 4.0 if optimal >= 4.0 else minf(2.0, optimal)
	if not check(legal and gap >= required - 0.1, "%s team %d safe %.2f m, best %.2f m, legal pads %d" % [caption,team,gap,optimal,expected.size()]): return
	Globals.remove_human(opponent)
	await frames(78)
	check(actor.alive and actor.is_grounded and not actor.is_ragdoll, "grounded on correct side")
