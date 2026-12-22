extends RefCounted

# Only send the base order. The expanded ladder is derived independently
# on each machine so even a 100-stage match has a small spawn packet.
const TITLES = preload("gun_game.gd").WEAPON_TITLES
const KEY := "mp_rules_190"
const CLOCK := [0, 5, 10, 15, 20, 30, 45, 60, 90]
const PERCENT := [50, 75, 100, 125, 150, 200]
const CUSTOM := ["GUN GAME", "DEFUSAL", "CASH RUN", "BANK RAID"]
const BUY_MODES := ["DEFUSAL", "CASH RUN", "BANK RAID", "HOSTAGE", "TEAM DEATHMATCH", "ARENA", "SKIRMISH"]

static func defaults(caption: String) -> Dictionary:
	var result := {"damage":100, "jump":100, "protection":-1}
	if caption != "FREEPLAY":
		result.setup = 60 if caption in BUY_MODES else 0
	if caption in ["CASH RUN", "BANK RAID", "DEFUSAL"]:
		result.night = false
	match caption:
		"GUN GAME":
			result.merge({"order":TITLES.keys(), "length":TITLES.size(), "kills":1, "minutes":0, "demote":false, "respawn":3.0, "resupply":3.0})
		"DEFUSAL":
			result.merge({"plant":3.0, "disarm":5.0, "fuse":40.0, "payout":2500})
		"CASH RUN":
			result.merge({"bag_return":20.0, "fixed_bag":false, "payout":2500})
		"BANK RAID":
			result.merge({"case_return":25.0, "case_target":0, "payout":2500})
	return result

static func valid_order(value) -> bool:
	if not value is Array or value.size() < 1 or value.size() > TITLES.size():
		return false
	for id in value:
		if not id is String or not TITLES.has(id):
			return false
	return true

static func normalize(caption: String, values) -> Dictionary:
	var result := defaults(caption)
	if not values is Dictionary:
		return result
	for key in result:
		if not values.has(key):
			continue
		var value = values[key]
		if key == "order":
			if valid_order(value):
				result.order = value.duplicate()
			continue
		if result[key] is bool:
			if value is bool:
				result[key] = value
			continue
		if (not value is float and not value is int) or not is_finite(float(value)):
			continue
		var n := roundi(clampf(float(value), -1.0, 5000.0))
		match key:
			"damage", "jump":
				if n in PERCENT: result[key] = n
			"setup": result.setup = 0 if n <= 0 else clampi(n, 5, 300 if caption in BUY_MODES else 120)
			"protection": result.protection = clampi(n, -1, 10)
			"minutes":
				if n in CLOCK: result.minutes = n
			"length": result.length = clampi(n, 1, 100)
			"kills": result.kills = clampi(n, 1, 5)
			"respawn", "resupply", "disarm": result[key] = clampf(n, 1, 10)
			"plant": result.plant = clampf(n, 1, 8)
			"fuse": result.fuse = clampf(n, 10, 90)
			"payout": result.payout = clampi(roundi(n / 500.0), 1, 10) * 500
			"bag_return", "case_return": result[key] = clampf(n, 5, 60)
			"case_target": result.case_target = clampi(n, 0, 2)
	return result

static func resolve(mode: GamemodeManager) -> Dictionary:
	if mode.has_meta(KEY):
		return mode.get_meta(KEY)
	var caption := str(mode.gamemode_reference.name)
	var rules := normalize(caption, mode.other_settings.get(KEY))
	# The native team screen expects flag values only. Do not erase the
	# original snapshot, which the server retains for late joiners.
	if mode.other_settings.has(KEY):
		mode.other_settings = mode.other_settings.duplicate()
		mode.other_settings.erase(KEY)
	if rules.get("setup", 0) > 0:
		mode.setup_length = rules.setup
	if caption == "GUN GAME":
		if rules.minutes > 0:
			mode.round_length = rules.minutes * 60
		rules.roster = []
		for i in rules.length:
			rules.roster.append(rules.order[i % rules.order.size()])
	mode.set_meta(KEY, rules)
	return rules

static func on_spawn(h: Human) -> void:
	if not is_instance_valid(Globals.gamemode) or not Globals.gamemode.has_meta(KEY):
		return
	if h.has_meta(KEY) or str(h.name).begins_with("human_dummy_") or not Network.lobby_members.has(h.id):
		return
	var rules: Dictionary = Globals.gamemode.get_meta(KEY)
	h.set_meta(KEY, true)
	h.jump_velocity *= rules.jump / 100.0
	if rules.damage != 100:
		for part in h.bones.get_children():
			if part is HumanBone:
				part.damage_resistance /= rules.damage / 100.0
	if rules.protection >= 0:
		var timer: Timer = h.get_node("spawn_protection_timer")
		if rules.protection == 0:
			timer.stop()
			h._on_spawn_protection_timer_timeout()
		else:
			timer.start(float(rules.protection))
