extends "arsenal.gd"
## Disposable SP Pack Lab only, MP_RESULTS set. Reuses the real trigger and
## projectile checks from arsenal.gd. Each match starts with host rules.
const ORDER := ["fk_regent", "fk_vector", "fk_falcon"]
const FIVE := ["fk_regent", "fk_vector", "fk_falcon", "fk_regent", "fk_vector"]
const LABELS := ["REGENT .50", "VORTEX 9", "FALCON DMR", "REGENT .50", "VORTEX 9"]
var uid: int

func run_matches():
	uid = Network.steam_id
	if not check(Network.is_host and Network.is_offline_lobby and Network.lobby_members == [uid], "solo offline host"): return
	if not await choose_mode("GUN GAME"): return
	await _five_stages()
	if not check(completed == 1, "custom match completed"): return
	await _repeating_stages()
	check(completed == 2, "repeated weapon and large HUD completed")

func _street(rules: Dictionary) -> bool:
	var manager = get_node("/root/GameModes")
	manager.set_rules("GUN GAME", rules)
	await frames(5)
	for row in lobby.level_picker_vbox.get_children():
		if row.visible and not row.select_button.disabled and row.level_reference.name == "Street":
			await load_mode(row, "GUN GAME")
			break
	if failed or not check(is_instance_valid(mode), "Street loaded"): return false
	mode._on_bandit_join_button_pressed()
	await frames(4)
	mode._on_start_match_button_hold_pressed()
	await frames(7)
	mode._on_skip_button_hold_pressed()
	await frames(105)
	if not check(mode.current_phase == mode.PHASE.SETUP and mode.hud.visible, "setup HUD"): return false
	if not check(mode.TITLES.back() in mode.hud.sub.text and mode.GUNS.size() == rules.length, "custom finisher and length"): return false
	await shot("ladder-setup-%d" % rules.length)
	mode._on_skip_button_hold_pressed()
	await frames(100)
	human = Globals.get_human_by_id(uid)
	return check(mode.current_phase == mode.PHASE.INGAME and is_instance_valid(human) and human.alive and mode.issued.has(uid), "entered match with issued weapon")

func _five_stages():
	if not await _street({"order": ORDER.duplicate(), "length": 5, "minutes": 90, "respawn": 1.0, "resupply": 1.0, "kills": 2, "demote": true}): return
	if not check(mode.round_timer.time_left > 5395 and mode.round_timer.time_left <= 5400, "90-minute clock running"): return
	if not check(mode.GUNS == FIVE and mode.TITLES == LABELS and mode.hud.steps.size() == 5, "repeated roster and matching titles"): return
	if not check(mode.RESPAWN == 1.0 and mode.RESUPPLY == 1.0 and mode.kills_per_stage == 2 and mode.demote_on_death, "received all match rules"): return
	# A separate, off-tree copy isolates timeout ranking from live scoring.
	var sample = mode.get_script().new()
	sample.kills_per_stage = 2
	sample.scores = {1: 3, 2: 3, 3: 2}
	sample.stage_kills = {1: 0, 2: 1, 3: 1}
	check(sample._leader() == 2, "partial kills break equal-stage scores")
	sample.stage_kills[1] = 1
	check(sample._leader() == -1, "equal partial progress draws")
	sample.free()
	if failed or not await _credit(0, 0): return
	await shot("ladder-partial")
	var dropped: Weapon = mode.issued[uid][0]
	Network.send(0, dropped, "RPC_detach")
	await frames(30)
	if not check(is_instance_valid(dropped) and mode.issued[uid][0] == dropped, "resupply grace period"): return
	await frames(55)
	if not check(not is_instance_valid(dropped) and _at(0, 1), "one-second resupply preserved partial progress"): return
	if not await _credit(0, 1) or not await _credit(1, 0): return
	var previous := human
	Network.send(0, human, "RPC_kill")
	await frames(30)
	if not check(not previous.alive and not mode.issued.has(uid) and _at(0, 0) and "RESPAWN" in mode.hud.title.text, "one-stage demotion clears partial progress"): return
	await frames(65)
	human = Globals.get_human_by_id(uid)
	if not check(not is_instance_valid(previous) and is_instance_valid(human) and human.alive and mode.issued[uid][0].id == FIVE[0], "respawned with demoted weapon"): return
	for stage in FIVE.size():
		var next: String = "FINAL WEAPON" if stage == 4 else "NEXT   " + LABELS[stage + 1]
		if not check(LABELS[stage] in mode.hud.title.text and next in mode.hud.title.text, "current and next HUD " + LABELS[stage]): return
		if stage == 4: await shot("ladder-finisher")
		for progress in 2:
			if not await _credit(stage, progress): return
	if not check(mode.game_ended and mode.current_phase == mode.PHASE.FINALWIN and mode.winner_id == uid and "10/10" in mode.hud.results, "Vortex finisher and full results"): return
	await shot("ladder-winner")
	await frames(600)
	if check(lobby.visible and not is_instance_valid(mode), "automatic lobby return"): completed += 1

func _at(stage: int, progress: int) -> bool:
	return mode.scores.get(uid) == stage and mode.stage_kills.get(uid) == progress and mode.hud.ranks.get(uid) == stage and mode.hud.partial.get(uid) == progress

func _credit(stage: int, progress: int) -> bool:
	var gun: Weapon = mode.issued[uid][0]
	var target: Human = mode.practice_target
	if not check(_at(stage, progress) and is_instance_valid(gun) and gun.id == FIVE[stage] and gun.is_attached and target.alive and not target.protected, "ready %s %d/2" % [FIVE[stage], progress]): return false
	if not await _shoot_target(gun, target): return false
	var promoted := progress == 1
	var result := _at(stage + 1, 0) if promoted else _at(stage, 1)
	if not check(result and mode._leader() == uid, "host and HUD credited one kill"): return false
	if not promoted:
		if not check(mode.issued[uid][0] == gun and "1/2" in mode.hud.sub.text and not mode.game_ended, "partial kill retained weapon"): return false
	if stage != 4 or not promoted:
		await frames(120)
		if promoted and not check(not is_instance_valid(gun), "previous stage retired"): return false
	return true

func _shoot_target(gun: Weapon, target: Human) -> bool:
	var id := gun.id
	for attempt in 5:
		if not _fire(gun, target): return false
		await frames(35)
		if not target.alive: break
	return check(not target.alive and target.get_meta("gg_hit", []) == [target.death_contributors.size(), uid, id], "physical hit " + id)

func _repeating_stages():
	if not await _street({"order": ["fk_regent"], "length": 100, "respawn": 3.0, "resupply": 3.0, "kills": 5, "demote": false}): return
	var steps: Array = mode.hud.steps
	if not check(steps.size() == 100 and steps.all(func(step): return step.size.x > 0) and mode.hud.panel.size.x <= get_viewport().get_visible_rect().size.x, "100 visible steps fit the viewport"): return
	if not check(mode.kills_per_stage == 5 and not mode.demote_on_death and "0/500" in mode.hud.results, "500-kill score limit"): return
	if not await _shoot_target(mode.issued[uid][0], mode.practice_target): return
	Network.send(0, human, "RPC_kill")
	await frames(255)
	human = Globals.get_human_by_id(uid)
	if not check(is_instance_valid(human) and human.alive and _at(0, 1), "ordinary respawn kept partial kills"): return
	for progress in range(1, 4):
		if not await _shoot_target(mode.issued[uid][0], mode.practice_target): return
		await frames(120)
		if not check(_at(0, progress + 1), "no early promotion at %d/5" % (progress + 1)): return
	var gun: Weapon = mode.issued[uid][0]
	var target: Human = mode.practice_target
	if not await _shoot_target(gun, target): return
	if not check(_at(1, 0) and not is_instance_valid(gun) and mode.issued[uid][0].id == "fk_regent", "same weapon reissued for a distinct stage"): return
	if not check(not mode._award(target) and _at(1, 0), "stale stage hit cannot advance identical weapon"): return
	await shot("ladder-100")
	mode.return_to_lobby()
	await frames(75)
	if check(lobby.visible and not is_instance_valid(mode), "large roster cleanup"): completed += 1
