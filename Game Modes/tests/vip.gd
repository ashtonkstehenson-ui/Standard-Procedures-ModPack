extends "modes.gd"
## Isolated SP Pack Lab. Use -- Street, District or Firm to filter by map.
## The host joins each side in turn. We trigger the native phone answer RPC
## directly, so this checks the route and redeployments without dialing by hand.

func run_matches():
	if not await choose_mode("VIP"): return
	var choices := {}
	for row in lobby.level_picker_vbox.get_children():
		if row.visible and not row.select_button.disabled:
			choices[row.level_reference.name] = row
	if not check(choices.size() == 9 and choices.has_all(["Street", "District", "Firm"]), "VIP maps " + str(choices.keys())):
		return
	for map_name in choices:
		if args.size() and not args.has(map_name.replace(" ", "")) and not args.has("all"):
			continue
		for police in [false, true]:
			record("BEGIN VIP / " + map_name + (" / SMOG" if police else " / Zelenomash"))
			await load_mode(choices[map_name], "VIP")
			if failed: return
			await exercise_team(police)
			if failed: return
			mode.return_to_lobby()
			await frames(100)
			if not check(lobby.visible, "returned to lobby"): return
			completed += 1
	check(completed > 0, "completed " + str(completed) + " VIP matches")

func exercise_team(police: bool):
	if not check(mode is GamemodeVIP and mode.get_script().resource_path.ends_with("vip_spawns.gd"), "VIP team spawns registered"):
		return
	if police:
		mode._on_police_join_button_pressed()
	else:
		mode._on_bandit_join_button_pressed()
	await frames(5)
	mode._on_start_match_button_hold_pressed()
	await frames(10)
	mode._on_skip_button_hold_pressed()
	await frames(195)
	var id := Network.steam_id
	human = Globals.get_human_by_id(id)
	if not check(mode.current_phase == mode.PHASE.SETUP and on_team_pad(human, police), "setup on team pads"): return
	var route := [mode.first_capture, mode.second_capture, mode.third_capture]
	if not check(route[0].active and not route[1].active and not route[2].active, "first objective active"): return
	mode._on_skip_button_hold_pressed()
	await frames(30)
	if not check(mode.current_phase == mode.PHASE.INGAME, "live"): return
	var phone: VipPhone
	if police:
		# The solo officer needs a stand-in for the VIP and his phone so the
		# native call event has a valid target for its newspaper photo.
		var home = mode.level.bandit_spawnpoints.get_child(0).global_position
		mode.vip = Globals.spawn_human(0, mode.TEAM.BANDIT)
		mode.vip.enable_brainless = true
		mode.vip.RPC_setup(id, false, false, false, false, false)
		mode.vip.RPC_teleport_to(id, home + Vector3.UP * 0.5, Vector3.ZERO)
		phone = Globals.spawn_object("vip_phone", id, home + Vector3.UP)
		await frames(940)
	else:
		if not check(mode.vip == human and mode.saved_vip_id == id, "VIP selected"): return
		for item in Globals.get_all_objects():
			if item is VipPhone:
				phone = item
				break
	if not check(is_instance_valid(phone), "VIP phone"): return
	for i in 2:
		if police:
			Network.send(0, human, "RPC_kill")
			await frames(5)
		Network.send(0, phone, "RPC_answer_phone")
		await frames(15)
		if not check(mode.points_captured == i + 1 and not route[i].active and route[i + 1].active, "phone call " + str(i + 1)): return
		if police:
			await frames(255)
			if not check(is_instance_valid(human) and not human.alive, "officer down during five-second delay"): return
			await frames(145)
			if not check(not is_instance_valid(human), "previous body removed"): return
			human = Globals.get_human_by_id(id)
			if not check(on_team_pad(human, true), "SMOG wave " + str(i + 1) + " on police pads"): return
	Network.send(0, phone, "RPC_answer_phone")
	await frames(220)
	check(mode.points_captured == 3 and mode.game_ended and not route[2].active and Engine.time_scale > 0.999, "third call ends play and slow motion finishes")

func on_team_pad(avatar: Human, police: bool) -> bool:
	if not is_instance_valid(avatar) or not avatar.alive or avatar.team != (mode.TEAM.POLICE if police else mode.TEAM.BANDIT):
		return false
	var group = mode.level.police_spawnpoints if police else mode.level.bandit_spawnpoints
	for pad in group.get_children():
		if avatar.hips.global_position.distance_to(pad.global_position) < 1.2:
			return true
	return false
