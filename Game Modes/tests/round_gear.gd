extends "modes.gd"
## Last offline autoload, SP Pack Lab. Run at 60 fixed FPS. Optional filters
## after -- are arena, bomb, raid, cash, gas, tdm, hostage. No remote connections.
const GUEST := 913702
const SUITES := {
	"arena": ["ARENA", "Street"],
	"bomb": ["DEFUSAL", "Street"],
	"raid": ["BANK RAID", "Sperm Bank"],
	"cash": ["CASH RUN", "CleanLevel3"],
	"gas": ["CASH RUN", "Phil's Gas"],
	"tdm": ["TEAM DEATHMATCH", "Street"],
	"hostage": ["HOSTAGE", "Street"],
}
var field
var uid: int
var simulate_join := false

func run_matches():
	uid = Network.steam_id
	field = get_node("/root/FieldKit")
	for suite in SUITES:
		if not args.is_empty() and not args.has(suite) and not args.has("all"): continue
		if not check(Network.is_host and Network.is_offline_lobby and Network.lobby_members == [uid], "offline host only"): return
		simulate_join = suite == "gas"
		var caption: String = SUITES[suite][0]
		if not await choose_mode(caption): return
		var selected
		for row in lobby.level_picker_vbox.get_children():
			if row.visible and not row.select_button.disabled and row.level_reference.name == SUITES[suite][1]:
				selected = row
				break
		if not check(selected != null, "map for " + caption): return
		if suite == "bomb":
			get_node("/root/GameModes").set_rules(caption, {"payout":1000})
		await load_mode(selected, caption)
		if failed: return
		if not visual:
			# The headless renderer cannot provide a stock newspaper photo.
			mode.newspaper_manager.photo_dummy = Image.create(280,220,false,Image.FORMAT_RGB8)
		mode.target_profits = 50000
		mode._on_bandit_join_button_pressed()
		await frames(5)
		Globals.spawn_player(GUEST)
		mode.setup_player_stats(GUEST)
		mode.set_player_stat(GUEST, "team", mode.TEAM.BANDIT if suite == "arena" else mode.TEAM.POLICE)
		mode.set_player_stat(uid, "cash", 650)
		var gear = mode.get_node_or_null("RoundGear")
		if not check(gear != null, "round observer " + caption): return
		await _setup()
		if not failed:
			if suite == "arena": await _arena(gear)
			else: await _team(suite)
		var guest = Globals.get_human_by_id(GUEST)
		if guest: Globals.remove_human(guest)
		mode.remove_player_stats(GUEST)
		Globals.remove_player(GUEST)
		await frames(5)
		mode.return_to_lobby()
		await frames(75)
		if failed or not check(lobby.visible and not is_instance_valid(gear), "match data released"): return
		completed += 1
	check(completed > 0, "completed %d round tests" % completed)

func _setup():
	mode._on_start_match_button_hold_pressed()
	await frames(7)
	mode._on_skip_button_hold_pressed()
	await frames(95)
	human = Globals.get_human_by_id(uid)
	check(mode.current_phase == mode.PHASE.SETUP and field.available() and is_instance_valid(human), "normal setup with buy menu")

func _play():
	mode._on_skip_button_hold_pressed()
	await frames(85)
	check(mode.current_phase == mode.PHASE.INGAME, "round started")

func _next():
	var previous: int = mode.current_round
	for i in 2700:
		if mode.current_phase == mode.PHASE.WAITINGROOM: break
		await frames(1)
	await frames(55)
	if not check(mode.current_phase == mode.PHASE.WAITINGROOM and mode.current_round == previous + 1, "native world reset"): return
	if simulate_join:
		Signalbuffer.human_spawned.connect(_transient_holster)
	await _setup()
	if Signalbuffer.human_spawned.is_connected(_transient_holster):
		Signalbuffer.human_spawned.disconnect(_transient_holster)

func _find(id: String) -> Item:
	return human.inventory.find_item_by_id(id)

func _ids() -> Array:
	var ids := []
	for item in human.inventory.get_all_items(): ids.append(item.id)
	ids.sort()
	return ids

func _arena(gear):
	field.order("kit_medic", "")
	await frames(8)
	field.order("nvg", "")
	await frames(8)
	field.order("kit_scout", "")
	await frames(8)
	if not check(field.balance() == 415 and field.night.owners.has(uid) and _find("fk_sable") != null, "free and paid kits plus goggles"): return
	await _play()
	if failed: return
	var pistol := _find("fk_hush") as Weapon
	var shotgun := _find("fk_sable") as Barrel
	if not check(pistol != null and shotgun != null, "two guns issued"): return
	human.inventory.access_hotbar_slot(0, false)
	await frames(55)
	if not check(pistol.anchor_master == human.armR_manager, "survivor holds a gun"): return
	var saved := pistol.muzzle_point.transform
	pistol.muzzle_point.global_transform = Transform3D(Basis.from_euler(pistol.original_shooter_rotation).inverse(),human.head_center.global_position+Vector3.UP*2)
	pistol.do_primary_action.emit(human.armR_manager, human.armL_manager)
	pistol.muzzle_point.transform = saved
	await frames(28)
	if not check(pistol.find_attachment("magazine").bullets_left == 18, "one live shot"): return
	pistol.get_node("Fittings").light_mode = 2
	_find("magazine_fk_hush").bullets_left = 7
	_find("bandage").bullets_left = 1
	shotgun.spend_round(shotgun.chambers.keys()[0])
	shotgun.cycle_barrel()
	shotgun.bullets_left -= 1
	Network.send(0, _find("medkit"), "RPC_detach")
	await frames(10)
	var before := _ids()
	if "fk_hush" not in before:
		before.append("fk_hush")
		before.sort()
	if not check("medkit" not in before, "dropped medkit excluded"): return
	Globals.get_human_by_id(GUEST).RPC_kill(GUEST)
	await _next()
	if failed: return
	if not check(field.balance() == 615 and mode.get_player_stat(GUEST, "cash") == mode.starting_cash + 100 and mode.profit_logger.get_total_bandit_profits() == 1000, "winner earns 200, loser gets 100, score unchanged"): return
	if not check(_ids() == before, "held and stowed equipment retained once " + str(_ids())): return
	pistol = _find("fk_hush") as Weapon
	shotgun = _find("fk_sable") as Barrel
	if not check(pistol.bullets_left == 1 and pistol.find_attachment("magazine").bullets_left == 18 and _find("magazine_fk_hush").bullets_left == 7, "separate chamber, partial magazine and spare"): return
	if not check(shotgun.bullets_left == 1 and shotgun.current_chamber_index == 1 and shotgun.chambers.values() == [Barrel.CHAMBER_STATE.SPENT, Barrel.CHAMBER_STATE.ACTIVE], "spent and live shotgun shells"): return
	if not check(pistol.has_node("FK_light") and pistol.get_node("Fittings").light_mode == 2 and field.night.owners.has(uid), "fitted light, switch and goggles"): return
	var bandages := []
	for item in human.inventory.get_all_items():
		if item.id == "bandage": bandages.append(item.bullets_left)
	bandages.sort()
	if not check(bandages == [1,2] and _find("medkit") == null, "partial bandage and no dropped medkit"): return
	gear.RPC_restore_item(GUEST, str(pistol.name), {"id":"fk_hush","left":0})
	if not check(pistol.bullets_left == 1, "non-host restore ignored"): return
	field.order("magazine_fk_hush", "")
	await frames(7)
	if not check(_ids().count("magazine_fk_hush") == 2, "survivor can buy ammunition"): return
	await _play()
	await _draw_and_fire("fk_hush")
	if failed: return
	if not check(field.targets().size() == 2, "no automatic third gun"): return
	var cash: int = field.balance()
	mode.round_timer.start(0.2)
	await _next()
	if failed or not check(field.balance() == cash + 100 and field.targets().size() == 2, "tie leaves base salary and survivor inventory intact"): return
	field.order("kit_trooper", "")
	await frames(8)
	if not check(_find("fk_kestrel") != null, "survivor can buy another kit"): return
	await _play()
	if failed: return
	Network.send(0, human, "RPC_kill")
	await _next()
	if failed: return
	if not check(_ids() == ["knife_A"] and not field.night.owners.has(uid), "death clears all carried items and goggles"): return
	await _play()
	check(field.targets().size() == 1 and _find("fk_rook") != null, "fresh starter after death")

func _team(suite: String):
	if suite != "raid":
		field.order("kit_trooper", "")
		await frames(10)
	await _play()
	if failed: return
	var before := _ids()
	# Hostage can levy a misplaced-wallet penalty before the scoreboard.
	# Measure both salaries after that deduction and before native pay.
	var balances := {}
	mode.phase_started.connect(func(_previous):
		balances[uid] = mode.get_player_stat(uid, "cash")
		balances[GUEST] = mode.get_player_stat(GUEST, "cash")
	, CONNECT_ONE_SHOT)
	if suite == "raid":
		if not check("detonator" in before and "explosive_charge" in before and "pm" in before, "native mission gear"): return
		if not check(not mode.get_node("RoundGear")._eligible(mode.cases[0]), "objective case excluded"): return
	elif not check("fk_kestrel" in before, "Trooper issued"): return
	if simulate_join:
		# Host view of the other owner. There is no second client to send
		# a follow-up equip message in the next round.
		var other := Globals.get_human_by_id(GUEST) as Human
		var rifle := Globals.spawn_object("fk_argus", GUEST, other.pivot.global_position) as Weapon
		var mag := Globals.spawn_object("magazine_fk_argus", GUEST, other.pivot.global_position) as Item
		Network.send(0, rifle, "RPC_attach", [other.armR_manager.hand.get_path(), other.armR_manager.get_path()])
		field._load(rifle, mag)
		if not check(other.armR_manager.attached_item == rifle and mag.anchor_master == rifle, "guest holds a loaded rifle"): return
	match suite:
		"bomb": mode._finish(true, "Test")
		"cash", "gas": mode._finish(true, "Test")
		"raid": mode._finish(mode.TEAM.BANDIT, "Test")
		_: mode.round_timer.start(0.2)
	await _next()
	if failed: return
	if simulate_join:
		var guest := Globals.get_human_by_id(GUEST) as Human
		var guns := Globals.get_all_objects().filter(func(obj): return obj is Weapon and obj.id == "fk_argus")
		if not check(guns.size() == 1 and guns[0].anchor_master == guest and guns[0].anchor == guest.stow_point_L, "server attached guest rifle without owner round trip"): return
		var clip: Item = guns[0].find_attachment("magazine")
		if not check(clip != null and Network.get_authority(clip) == GUEST and Network.get_authority(guns[0]) == GUEST and _find("fk_argus") == null, "guest owns weapon and magazine without a host tile"): return
	if not check(_ids() == before, "native defaults and equipment retained exactly once " + str(_ids())): return
	var profit: int = mode.profit_logger.bandit_total_profits_log.back()
	var police: int = mode.profit_logger.police_total_profits_log.back()
	var earned: int = field.balance() - balances[uid]
	var police_earned: int = mode.get_player_stat(GUEST, "cash") - balances[GUEST]
	record("CUT %s %d vs %d / scored %d vs %d" % [suite, earned, police_earned, profit, police])
	var base: int = ceili(profit * mode.salary_percentage)
	var police_base: int = ceili(police * mode.salary_percentage)
	if not check(earned == (maxi(200, base) if profit > police else base), "bandit salary matches round result"): return
	if not check(police_earned == (maxi(200, police_base) if police > profit else police_base), "police salary matches round result"): return
	if suite == "raid":
		check(get_tree().get_nodes_in_group("bank_case").size() == 2, "two native objectives")
	if suite in ["cash", "gas"]:
		check(get_tree().get_nodes_in_group("cash_run_bag").size() == 1, "one native objective")
	await _play()
	if not check(_ids() == before, "no duplicate automatic loadout"): return
	if suite != "raid":
		if simulate_join: _client_role(true)
		await _draw_and_fire("fk_kestrel")
		if simulate_join: _client_role(false)
		if failed: return
	if suite == "bomb":
		mode._finish(false, "Test")
		for i in 2200:
			if mode.current_phase == mode.PHASE.WAITINGROOM: break
			await frames(1)
		await frames(55)
		mode._on_police_join_button_pressed()
		mode.set_player_stat(GUEST,"team",mode.TEAM.BANDIT)
		await frames(4)
		await _setup()
		check(_find("fk_kestrel") == null and "baton" in _ids(), "team change resets kit")

# Mirror a joining player's temporary cosmetic holster. Native equipment
# placement can see it before other peers have spawned their outfit. Removing
# that marker exercises the native lost-anchor cleanup, without a second account.
class TransientLayer extends Node3D:
	var primary_weapon_holster_point: Marker3D

func _transient_holster(h: Human):
	if h.id != uid: return
	var layer := TransientLayer.new()
	layer.primary_weapon_holster_point = Marker3D.new()
	layer.add_child(layer.primary_weapon_holster_point)
	h.visual_layer_manager.visual_layers.add_child(layer)
	# Disconnect the test layer before the avatar builds its permanent outfit.
	layer.tree_exiting.connect(_lose_holster, CONNECT_ONE_SHOT)
	layer.queue_free()
	record("temporary cosmetic anchor on joining avatar")

# Offline only. Let the local avatar retain input authority while a different
# lobby member owns the match during the lost-anchor check and weapon draws.
func _client_role(enabled: bool):
	assert(Network.is_offline_lobby)
	Network.is_host = not enabled
	Network.lobby_members = [GUEST,uid] if enabled else [uid]

func _lose_holster():
	_client_role(true)
	await frames(6)
	_client_role(false)

# Verify ownership, physical hand and a real shot. Merely moving a tile
# in the inventory does not establish that the gun can actually be used.
func _draw_and_fire(id: String):
	var weapon := _find(id) as Weapon
	if not check(is_instance_valid(weapon), "retained " + id): return
	var inv := human.inventory
	var icon = inv.find_inventory_item(weapon)
	var slot = inv.inventory_item_capture_slot_1
	record("STOW %s anchor=%s holster=%s owner=%s" % [id, weapon.anchor.name if is_instance_valid(weapon.anchor) else "null", weapon.holster_point_path, Network.is_authority(weapon)])
	if simulate_join and not check(not Network.is_host and Network.get_host_member_id() == GUEST, "joining owner input with distinct match host"): return
	if not check(icon != null and slot.inventory_item == icon, "restored hotbar slot"): return
	for left in [false, true]:
		var hand = inv.inventory_item_capture_hand_l if left else inv.inventory_item_capture_hand_r
		var arm: Arm = human.armL_manager if left else human.armR_manager
		if left:
			# Send the same capture signal as dragging the icon into the left hand.
			slot.clear_item()
			icon.capture(hand)
			hand.set_item(icon)
		else:
			inv.access_hotbar_slot(0, false)
		await frames(55)
		if not check(hand.inventory_item == icon, "icon moved into " + arm.direction): return
		if not check(arm.attached_item == weapon and weapon.anchor_master == arm and weapon.anchor == arm.hand and weapon.is_attached and is_instance_valid(weapon.pin), "hand agrees with inventory " + arm.direction): return
		if not check(weapon.visible and weapon.can_process() and not weapon.disabled and Network.is_authority(weapon), "visible and controlled by survivor " + arm.direction): return
		var mag := weapon.find_attachment("magazine")
		if not check(is_instance_valid(mag) and mag.anchor_master == weapon and Network.is_authority(mag), "magazine owned by survivor"): return
		var rounds := mag.bullets_left
		var saved := weapon.muzzle_point.transform
		weapon.muzzle_point.global_transform = Transform3D(Basis.from_euler(weapon.original_shooter_rotation).inverse(),human.head_center.global_position+Vector3.UP*2)
		if id == "fk_kestrel": human.holding_primary_item_action(left)
		else: human.primary_item_action(left)
		human.released_primary_item_action(left)
		weapon.muzzle_point.transform = saved
		await frames(35)
		if not check(mag.bullets_left == rounds-1, "survivor fired " + id + " " + arm.direction): return
		inv.access_hotbar_slot(0, left)
		await frames(55)
		if not check(weapon.anchor_master == human and not arm.attached_item and slot.inventory_item == icon and _ids().count(id) == 1, "single working gun after stow " + arm.direction): return
