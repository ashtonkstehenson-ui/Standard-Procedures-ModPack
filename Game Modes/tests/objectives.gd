extends "modes.gd"
## Last autoload in an isolated SP Pack Lab profile. Set MP_RESULTS, run at
## --fixed-fps 60 and optionally filter with -- bomb, -- cash or -- raid.
## Match selection, rule snapshot, holds, timers and payouts use the game.

func run_matches():
	var options = get_node_or_null("/root/GameModes")
	if not check(options != null and options.has_method("set_rules") and options.has_method("match_rules"), "rule provider"):
		return
	for suite in ["bomb", "cash", "raid"]:
		if not args.is_empty() and not args.has("all") and not args.has(suite):
			continue
		var caption: String = {"bomb":"DEFUSAL", "cash":"CASH RUN", "raid":"BANK RAID"}[suite]
		var map_title: String = {"bomb":"Street", "cash":"CleanLevel3", "raid":"Sperm Bank"}[suite]
		var variants: Array = {
			"bomb": [{"plant":1.0, "disarm":2.0, "fuse":10.0, "payout":1500}],
			"cash": [{"fixed_bag":true, "bag_return":5.0, "payout":1000},
				{"fixed_bag":false, "bag_return":20.0, "payout":2500}],
			"raid": [{"case_target":1, "case_return":5.0, "payout":2000},
				{"case_target":2, "case_return":5.0, "payout":2000},
				{"case_target":0, "case_return":25.0, "payout":2500}]
		}[suite]
		for variant in variants:
			if not check(Network.is_offline_lobby and Network.is_host and Network.lobby_members == [Network.steam_id], "solo offline host"):
				return
			if not await choose_mode(caption): return
			var selected = null
			for row in lobby.level_picker_vbox.get_children():
				if row.visible and not row.select_button.disabled and row.level_reference.name == map_title:
					selected = row
					break
			if not check(selected != null, "available " + map_title): return
			record("RULES " + caption + " " + str(variant))
			options.set_rules(caption, variant.duplicate())
			await frames(4)
			await load_mode(selected, caption)
			if failed: return
			if not check(mode.payout == variant.payout, "mode payout %d" % variant.payout): return
			match suite:
				"bomb": await _bomb()
				"cash": await _cash(variant.fixed_bag)
				"raid": await _raid(variant.case_target)
			if failed: return
			mode.return_to_lobby()
			await frames(65)
			if not check(lobby.visible and not InputMap.has_action("sp_defusal_hold")
					and get_tree().get_nodes_in_group("cash_run_bag").is_empty()
					and get_tree().get_nodes_in_group("bank_case").is_empty(), "objectives cleaned up"):
				return
			completed += 1
	check(completed > 0, "completed %d objective matches" % completed)

func _score(bandits: int, police: int) -> bool:
	var actual_b: int = mode.profit_logger.get_total_bandit_profits()
	var actual_p: int = mode.profit_logger.get_total_police_profits()
	record("PAYOUT bandits=%d police=%d" % [actual_b, actual_p])
	return check(mode.game_ended and mode.current_phase == mode.PHASE.WIN
			and actual_b == bandits and actual_p == police, "round award exactly once")

func _bomb():
	if not check(mode.plant_seconds == 1 and mode.disarm_seconds == 2 and mode.fuse_seconds == 10, "new hold times and fuse"):
		return
	if not check("1 second" in mode.scenario_list.df_plant.desc_lines[1]
			and "10 seconds" in mode.scenario_list.df_plant.desc_lines[2]
			and "2 seconds" in mode.scenario_list.df_guard.desc_lines[1], "briefings match rules"): return
	await start(false)
	if failed: return
	await to_site(0)
	if failed: return
	Input.action_press(mode.INTERACT)
	await frames(41)
	check(mode.armed < 0 and mode.progress > 0.4 and mode.progress < 0.85 and "1s" in mode.hud.banner.text, "one-second plant progress")
	await frames(50)
	Input.action_release(mode.INTERACT)
	if failed or not check(mode.armed == 0 and mode.round_timer.time_left > 9.0 and mode.round_timer.time_left <= 10.0, "new fuse started"):
		return
	await frames(630)
	if not _score(1500, 0): return
	await next_round()
	if failed: return
	await start(true)
	if failed: return
	await to_site(1)
	if failed or not check(mode.armed == 1, "retake practice at B"): return
	Input.action_press(mode.INTERACT)
	await frames(75)
	check(mode.progress > 0.4 and mode.progress < 0.8 and "2s" in mode.hud.banner.text, "two-second defuse progress")
	await frames(80)
	Input.action_release(mode.INTERACT)
	mode._finish(true, "late signal")
	_score(1500, 1500)

func _enter_round(defending: bool):
	if defending:
		mode._on_police_join_button_pressed()
	else:
		mode._on_bandit_join_button_pressed()
	await frames(5)
	mode._on_start_match_button_hold_pressed()
	await frames(8)
	mode._on_skip_button_hold_pressed()
	await frames(100)
	if not check(mode.current_phase == mode.PHASE.SETUP, "setup"): return
	mode._on_skip_button_hold_pressed()
	await frames(90)
	human = Globals.get_human_by_id(Network.steam_id)
	check(mode.current_phase == mode.PHASE.INGAME and mode._active(human)
			and human.team == (mode.TEAM.POLICE if defending else mode.TEAM.BANDIT), "live solo round")

func _stand_by_bag() -> bool:
	# RPC_teleport_to places every bone at the supplied point for six ticks.
	# Start at hip height so contact with the floor cannot launch the actor.
	human.RPC_teleport_to(Network.steam_id, mode.home.global_position + Vector3(0,0,-1.5), Vector3.ZERO)
	await frames(65)
	return check(human.is_grounded and not human.is_ragdoll and mode._active(human)
			and mode.inside(mode.home,human.hips.global_position),"standing live player in guard zone")

func _cash(fixed: bool):
	await _enter_round(true)
	if failed: return
	var bag = mode.bag
	if not check(mode.fixed_bag == fixed and mode.bag_return == (5.0 if fixed else 20.0), "bag rules applied"): return
	var expected := 1000 if fixed else 2500
	bag.cash = 0
	if not check(bag.cash == expected and str(expected) in bag.interaction_point.title and not bag.can_stow
			and not bag.has_method("RPC_extract_cash") and not bag.has_method("RPC_deposit_cash"), "sealed award and label"): return
	var start: Vector3 = bag.global_position
	bag.apply_central_impulse(Vector3.DOWN * 6.0 * bag.mass)
	human.RPC_disarm(Network.steam_id)
	await frames(12)
	if not await _stand_by_bag():return
	if not check(is_instance_valid(bag) and mode.bag==bag and bag.global_position.distance_to(start)<0.01,
			"loose gear cannot dislodge the untouched bag"):return
	record("HOME center=%s size=%s local player=%s local bag=%s fixed=%s alive=%s" % [
		mode.home.global_position, mode.home.shape.size, mode.home.to_local(human.hips.global_position),
		mode.home.to_local(bag.global_position), mode.fixed_bag, mode._active(human)])
	if not check(mode.inside(mode.home, human.hips.global_position) and mode.inside(mode.home, bag.global_position)
			and mode.can_take(bag, human) == (not fixed), "SMOG permission inside home"): return
	bag.interaction_point.interacted_with.emit(human, false)
	await frames(35)
	if not check(is_instance_valid(bag) and bag.is_attached == (not fixed) and bag.freeze==fixed, "native pickup enforces host choice"): return
	if not fixed:
		human.RPC_teleport_to(Network.steam_id,mode.extraction.global_position,Vector3.ZERO)
		await frames(48)
		if not check(mode.bag!=bag and is_instance_valid(mode.bag) and mode.inside(mode.home,mode.bag.global_position)
				and mode.state==mode.State.GUARDED,"guard boundary returns bag without awarding capture"):return
	if fixed:
		# Simulate an unattended stolen bag, avoiding drift and throw resets.
		bag.freeze = true
		bag.global_position = mode.extraction.global_position
		mode.had_thief = true
		await frames(265)
		if not check(is_instance_valid(bag) and mode.state == mode.State.DROPPED and mode.loose_seconds > 4.0, "loose until five seconds"): return
		await frames(65)
		if not check(not is_instance_valid(bag) and mode.inside(mode.home, mode.bag.global_position)
				and mode.bag.cash == expected, "replacement bag at five seconds retains payout"): return
	mode.round_timer.start(0.2)
	await frames(45)
	mode._finish(true, "late signal")
	if not _score(0, expected) or not fixed: return
	# An attacker must still be able to pick up and extract the fixed bag.
	for i in 2000:
		if mode.current_phase == mode.PHASE.WAITINGROOM: break
		await frames(1)
	await frames(65)
	if not check(mode.current_phase == mode.PHASE.WAITINGROOM, "fixed bag round reset"): return
	await _enter_round(false)
	if failed: return
	bag = mode.bag
	human.RPC_disarm(Network.steam_id)
	await frames(12)
	if not await _stand_by_bag():return
	bag.interaction_point.interacted_with.emit(human, false)
	await frames(35)
	if not check(is_instance_valid(bag) and bag.is_attached and not bag.freeze and bag.anchor_master.attached_item == bag
			and mode.fixed_bag and mode.state == mode.State.STOLEN, "attacker carries fixed bag"): return
	human.RPC_teleport_to(Network.steam_id, mode.extraction.global_position, Vector3.ZERO)
	await frames(45)
	if not check(mode.state == mode.State.CAPTURED, "attacker extracts fixed bag"): return
	_score(expected, expected)

func _raid(target: int):
	await _enter_round(false)
	if failed: return
	var count := 2 if target == 0 else 1
	if not check(not mode.test_layout and mode.case_target == target and mode.case_return == (25.0 if target == 0 else 5.0)
			and get_tree().get_nodes_in_group("bank_case").size() == count
			and mode._board.photos.size() == count * 2 and mode._markers.get_child_count() == count + 2, "correct case, markers and F8 photos"): return
	if target == 0:
		check(valid_cases(), "both default objectives restored")
		return
	var i := target - 1
	var item = mode.cases[i]
	if not check(is_instance_valid(item) and mode.cases[1-i] == null and item.inventory_name == ["Specimen A","Specimen B"][i]
			and item.global_position.distance_to(mode.homes[i]) < 1.5, "only the selected specimen spawned"): return
	item.freeze = true
	item.global_position = mode.extraction + Vector3.UP
	await frames(265)
	if not check(is_instance_valid(item) and mode._away[i] > 4.0 and not mode.game_ended, "loose case in exit cannot score"): return
	await frames(65)
	if not check(not is_instance_valid(item) and is_instance_valid(mode.cases[i]) and mode.cases[1-i] == null
			and mode.cases[i].global_position.distance_to(mode.homes[i]) < 1.5, "five-second return preserves selected specimen"): return
	mode.round_timer.start(0.2)
	await frames(45)
	mode._finish(mode.TEAM.BANDIT, "late signal")
	_score(0, 2000)
