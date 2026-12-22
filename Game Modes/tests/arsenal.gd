extends "modes.gd"
## Offline SP Pack Lab probe. Load as the last lab autoload with MP_RESULTS set.
## Only the muzzle pose is scripted. Trigger, projectiles, damage, respawns,
## weapon swaps and the final win must come from the game.

const STOCK := ["pm", "aps", "kedr", "mp", "suchka", "akms", "devyatka", "svds", "toz", "pb"]
const CUSTOM := ["rook", "hush", "regent", "lynx", "swift", "vector", "kestrel", "jackal",
	"warden", "atlas", "argus", "falcon", "pike", "bison", "sable"]
const PREMIUM := {
	"regent": {"base": "pm", "auto": false},
	"vector": {"base": "mp", "auto": true},
	"falcon": {"base": "svds", "auto": false}
}

func run_matches():
	await _play_ladder()
	check(completed == 1, "finished Street progression")

func _play_ladder():
	var uid := Network.steam_id
	if not check(Network.is_offline_lobby and Network.is_host and Network.lobby_members == [uid], "solo offline practice"):
		return
	if not await choose_mode("GUN GAME"): return
	for row in lobby.level_picker_vbox.get_children():
		if row.visible and not row.select_button.disabled and row.level_reference.name == "Street":
			await load_mode(row, "GUN GAME")
			break
	if failed or not check(is_instance_valid(mode), "Street available"): return
	var expected := STOCK.duplicate()
	for key in CUSTOM:
		expected.append("fk_" + key)
	var total := expected.size()
	if not check(mode.GUNS.size() == total and mode.GUNS.front() == "pm" and mode.GUNS[1] == "fk_rook" and mode.GUNS.back() == "pb" and expected.all(func(id): return mode.GUNS.count(id) == 1), "10 stock and 15 Field Kit weapons, once each"):
		return
	if not check(mode.TITLES.size() == total and mode.TITLES.all(func(title): return not title.is_empty()), "all stages named"): return
	await start(false)
	if failed: return
	for stage in mode.GUNS.size():
		var id: String = mode.GUNS[stage]
		record("STAGE %d/%d %s %s" % [stage + 1, total, id, mode.TITLES[stage]])
		if not check(mode.scores.get(uid) == stage and mode.hud.ranks.get(uid) == stage and not mode.game_ended and mode.issued.has(uid), "host and HUD agree before trigger"): return
		var caption := "%02d/%02d    %s" % [stage + 1, total, mode.TITLES[stage]]
		if not check(mode.hud.title.text.begins_with(caption), "visible rank and weapon " + caption): return
		var gear: Array = mode.issued[uid].duplicate()
		if not check(not gear.is_empty() and is_instance_valid(gear[0]) and gear[0] is Weapon and gear[0].id == id, "issued " + id): return
		var gun: Weapon = gear[0]
		if not _loaded(gun, gear, uid): return
		var target: Human = mode.practice_target
		if not check(is_instance_valid(target) and target.alive and not target.protected and target.death_contributors.is_empty(), "fresh practice target"): return
		for attempt in 6:
			if not _fire(gun, target): return
			await frames(35)
			if mode.scores[uid] != stage or not target.alive: break
			if id in ["fk_pike", "fk_bison"]:
				gun.do_secondary_action.emit(gun.anchor_master, _other_arm(gun))
				await frames(110)
				if mode.scores[uid] != stage: break
		if not check(is_instance_valid(target) and not target.alive and target.get_meta("gg_hit", []) == [target.death_contributors.size(), uid, id], "lethal hit credited to " + id): return
		if not check(mode.scores[uid] == stage + 1 and mode.hud.ranks[uid] == stage + 1, "one promotion to %d/%d" % [stage + 1, total]): return
		if not check(mode.bandage_count(uid) == stage + 2, "one starter and %d kill bandages" % (stage + 1)): return
		if stage + 1 < mode.GUNS.size():
			await frames(120)
			if not check(not is_instance_valid(target) and gear.all(func(item): return not is_instance_valid(item)), "target and old equipment removed"): return
	if not check(mode.game_ended and mode.current_phase == mode.PHASE.FINALWIN and mode.winner_id == uid, "%d credited kills won Gun Game" % total): return
	await shot("arsenal-win")
	for tick in 1200:
		if lobby.visible and not is_instance_valid(mode): break
		await frames(1)
	await frames(30)
	if check(lobby.visible and not is_instance_valid(mode) and Globals.get_all_humans().is_empty(), "automatic return to clean lobby"):
		completed += 1

func _loaded(gun: Weapon, gear: Array, uid: int) -> bool:
	if not check(gun.get_meta("gg_owner", -1) == uid and Network.get_authority(gun) == uid and gun.is_attached and gun.anchor_master in [human.armR_manager, human.armL_manager], "held by assigned player"): return false
	var key := gun.id.trim_prefix("fk_")
	var donor := key
	var ammo := "magazine_" + gun.id
	var capacity := 0
	if key in CUSTOM:
		var kit = get_node("/root/FieldKit")
		var spec: Dictionary = kit.Catalog.WEAPONS[key]
		donor = spec.base
		capacity = spec.rounds
		if not check(spec.mag == ammo and gun.valid_magazine_ids.size() == 1 and ammo in gun.valid_magazine_ids, "exclusive Field Kit ammo " + ammo): return false
		if not check(gun.get_meta("fk_model", "") == key and gun.get_meta("fk_base", "") == donor and gun.has_node("FieldKitModel/Body"), "Field Kit model and base"): return false
		if key in PREMIUM:
			var requirement: Dictionary = PREMIUM[key]
			if not check(donor == requirement.base and gun.get("automatic") == requirement.auto, "premium donor and trigger " + key): return false
	var reference: Weapon = Globals.object_list[donor].instantiate()
	var matches := gun.bullet_type == reference.bullet_type and gun.bullets_per_shot == reference.bullets_per_shot and gun.max_bullets == reference.max_bullets
	reference.free()
	if not check(matches and gun.bullets_left == gun.max_bullets and gun.bullets_left > 0, "loaded %s x%d" % [Bullet.TYPE.keys()[gun.bullet_type], gun.bullets_per_shot]): return false
	var mag: Item = gun.find_attachment("magazine")
	if donor == "toz":
		return check(gear.size() == 1 and not mag and gun is Barrel and gun.get_current_chamber_state() == Barrel.CHAMBER_STATE.ACTIVE, "active break-action chamber")
	if key in ["pike", "bison"]:
		return check(gear.size() == 1 and not mag and gun.get("is_chambered_shell_active") and gun.get("is_shell_in_chamber"), "internal feed ready")
	if key in ["warden", "atlas"]:
		if not check(gun.get("is_locked_in") and not gun.get("is_cover_raised"), "drum locked and cover closed"): return false
	if capacity and not check(mag and mag.max_bullets == capacity, ammo + " capacity " + str(capacity)): return false
	return check(gear.size() == 2 and mag and gear[1] == mag and mag.anchor_master == gun and mag.id == ammo and ammo in gun.valid_magazine_ids and mag.bullets_left == mag.max_bullets - 1, ammo + " fitted and chambered")

func _other_arm(gun: Weapon) -> Arm:
	return human.armL_manager if gun.anchor_master == human.armR_manager else human.armR_manager

func _fire(gun: Weapon, target: Human) -> bool:
	var original := gun.muzzle_point.transform
	var before := gun.bullets_left
	# At 26 cm a 3-degree deviation moves impact by just 14 mm. Leave
	# spread, recoil and the firing controller active on every trigger.
	var offset := Vector3(0.025, 0.26, 0.0)
	var pose := Basis(Quaternion(Vector3.UP, -offset.normalized())) * Basis.from_euler(gun.original_shooter_rotation).inverse()
	var origin := target.head_center.global_position + offset
	gun.muzzle_point.global_transform = Transform3D(pose, origin - pose * gun.shooter.position)
	if gun.get("automatic") or gun.id in ["fk_warden", "fk_atlas"]:
		gun.hold_primary_action.emit(gun.anchor_master, _other_arm(gun))
	else:
		gun.do_primary_action.emit(gun.anchor_master, _other_arm(gun))
	gun.muzzle_point.transform = original
	var fired := 0
	for projectile in Globals.main.world.bullet_spawner.get_children():
		if projectile is Bullet and is_instance_valid(projectile.owner_item) and projectile.owner_item == gun and projectile.start_buffer == projectile.base_start_buffer:
			if projectile.get("assigned_id") == gun.id and projectile.type == gun.bullet_type:
				fired += 1
	return check(before == gun.bullets_left + 1 and fired == gun.bullets_per_shot, "spent one round, %d/%d assigned projectiles" % [fired, gun.bullets_per_shot])
