extends "modes.gd"
## Last autoload in SP Pack Lab. Requires MP_RESULTS, --headless --fixed-fps 60.
## Two Street matches per mode. Optional filters after -- e.g. hostage tdm vip.
const STOCK := ["HOSTAGE", "VIP", "TEAM DEATHMATCH", "ARENA", "UNDERCOVER", "FREEPLAY"]
const OVERRIDES := {"setup":10, "protection":6, "jump":125, "damage":150}
const KEY := "mp_rules_190"
var manager
var base_jump: float
var base_protection: float
var resistance := {}

func run_matches():
	if not check(not visual and Network.is_host and Network.is_offline_lobby and Network.lobby_members == [Network.steam_id], "isolated offline host"): return
	manager = get_node_or_null("/root/GameModes")
	if not check(manager != null and manager.has_method("set_rules") and manager.has_method("get_rules") and manager.has_method("match_rules"), "host rule provider"): return
	var selected := []
	for arg in args:
		var key := arg.to_upper().replace("_", " ").replace("-", " ")
		if key == "ALL": continue
		if key in ["TDM", "TEAMDEATHMATCH"]: key = "TEAM DEATHMATCH"
		if not check(key in STOCK, "known mode " + key): return
		if key not in selected: selected.append(key)
	if selected.is_empty(): selected = STOCK.duplicate()

	# The untouched scene is never added to the tree or registered as a player.
	var baseline := preload("res://human/human.tscn").instantiate() as Human
	base_jump = baseline.jump_velocity
	base_protection = baseline.spawn_protection_duration
	for bone in baseline.get_node("bones").get_children():
		if bone is HumanBone: resistance[bone.name] = bone.damage_resistance
	baseline.free()
	if not check(not resistance.is_empty(), "native resistance values for %d bones" % resistance.size()): return

	for caption in selected:
		if not await choose_mode(caption): return
		var street = null
		for row in lobby.level_picker_vbox.get_children():
			if row.visible and not row.select_button.disabled and row.level_reference.name == "Street":
				street = row
				break
		if not check(street != null, caption + " offers Street"): return
		var native := lobby.selected_gamemode.gamemode_scene.instantiate() as GamemodeManager
		var default_setup := native.setup_length
		native.free()
		var custom := OVERRIDES.duplicate()
		if caption == "FREEPLAY": custom.erase("setup")
		for modified in [false, true]:
			if not check(Network.is_host and Network.is_offline_lobby and Network.lobby_members == [Network.steam_id], "solo host before match"): return
			var requested: Dictionary = custom if modified else {}
			record("BEGIN " + caption + " / " + ("overrides" if modified else "defaults"))
			manager.set_rules(caption, requested.duplicate())
			await frames(4)
			await load_mode(street, caption)
			if failed: return
			await _exercise(caption, default_setup, requested, {} if modified else custom)
			if failed: return
			mode.return_to_lobby()
			await frames(70)
			if not check(lobby.visible and not is_instance_valid(mode), "clean return to lobby"): return
			completed += 1
	check(completed == selected.size() * 2, "completed %d shared-rule matches" % completed)

func _snapshot() -> Dictionary:
	for entry in Globals.main.world.level_spawner.spawned_objects:
		if entry.node != mode.level: continue
		var saved = entry.data.get("gamemode_settings", {}).get("other_settings", {}).get(KEY)
		if not check(saved is Dictionary, "level catch-up stores " + KEY): return {}
		return saved.duplicate(true)
	check(false, "active level registered for catch-up")
	return {}

func _exercise(caption: String, default_setup: int, requested: Dictionary, next: Dictionary):
	var saved := _snapshot()
	if failed: return
	if not check(mode.has_meta(KEY) and not mode.other_settings.has(KEY), "rules already resolved outside native team flags"): return
	var active: Dictionary = manager.match_rules(mode).duplicate(true)
	record("RULES " + str(active) + " STORED " + str(saved))
	var expected := {"damage":100, "jump":100, "protection":-1}
	if caption != "FREEPLAY":
		expected.setup = 60 if caption in ["HOSTAGE", "TEAM DEATHMATCH", "ARENA"] else 0
	expected.merge(requested, true)
	if not check(active == expected and saved == expected, "active and stored rules equal expected " + str(expected)): return
	var setup: int = expected.get("setup", 0)
	if setup == 0: setup = default_setup
	if not check(mode.setup_length == setup, "effective setup length %d" % setup): return
	# Change the host's selection BEFORE spawning. The current player must
	# use the rule snapshot even when the next match has different settings.
	manager.set_rules(caption, next.duplicate())
	await frames(4)
	if not check(manager.get_rules(caption) != active, "host changed next match"): return
	if not check(_snapshot() == saved and manager.match_rules(mode) == active and mode.setup_length == setup, "host edits leave current match and catch-up unchanged"): return
	mode._on_bandit_join_button_pressed()
	await frames(4)
	if not check(mode.get_player_stat(Network.steam_id, "team") == mode.TEAM.BANDIT, "joined Zelenomash"): return
	mode._on_start_match_button_hold_pressed()
	await frames(8)
	mode._on_skip_button_hold_pressed()
	var phase: int = mode.PHASE.INGAME if caption == "FREEPLAY" else mode.PHASE.SETUP
	for i in 240:
		if mode.current_phase == phase and is_instance_valid(Globals.get_human_by_id(Network.steam_id)): break
		await frames(1)
	await frames(8)
	human = Globals.get_human_by_id(Network.steam_id)
	if not check(mode.current_phase == phase and is_instance_valid(human) and human.alive, "live player in expected spawn phase"): return
	if caption != "FREEPLAY":
		if not check(is_equal_approx(mode.round_timer.wait_time, setup) and mode.round_timer.time_left > 0, "running native setup clock"): return
	var shield := human.get_node("spawn_protection_timer") as Timer
	var seconds := float(requested.get("protection", base_protection))
	var jump := base_jump * float(requested.get("jump", 100)) / 100.0
	var damage := float(requested.get("damage", 100)) / 100.0
	record("SPAWN timer=%.2f remaining=%.2f jump=%.2f damage=%.2f" % [shield.wait_time, shield.time_left, human.jump_velocity, damage])
	if not check(human.protected and is_equal_approx(shield.wait_time, seconds) and shield.time_left > 0 and shield.time_left <= seconds, "spawn protection active for %.1f seconds" % seconds): return
	if not check(is_equal_approx(human.jump_velocity, jump), "jump velocity %.1f" % jump): return
	for bone_name in resistance:
		var part := human.bones.get_node_or_null(NodePath(str(bone_name))) as HumanBone
		if not part or not is_equal_approx(part.damage_resistance, resistance[bone_name] / damage):
			check(false, "damage resistance mismatch on " + str(bone_name))
			return
	check(true, "damage resistance on %d bones" % resistance.size())
	check(_snapshot() == saved and manager.match_rules(mode) == active, "spawn preserved snapshot")
