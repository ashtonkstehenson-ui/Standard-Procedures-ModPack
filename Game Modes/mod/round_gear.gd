extends Node
## This node lives exactly as long as one match. The native world reset
## destroys every item and avatar, so keep values only, never node handles.
const DUEL_MINIMUM := 200
const EQUIPMENT := [
	"explosive_charge", "detonator", "plank", "tripwire", "circular_saw",
	"shield_bzt", "gasmask", "megaphone", "drill", "molotov", "vog_grenade",
	"camera", "beer_case"
]
const WEAPON_FLAGS := ["is_locked_in", "is_shell_in_chamber", "is_chambered_shell_active"]
var roster := {}
var survivors := {}
var round_number := -1
var winner := -1
var before_cut := 0
@onready var mode := get_parent() as GamemodeManager
@onready var field = get_node("/root/FieldKit")

static func install(manager: GamemodeManager) -> void:
	if not is_instance_valid(manager.buy_menu) or manager.buy_menu.briefing_only:
		return
	var gear := new()
	gear.name = "RoundGear"
	manager.add_child(gear)

func _ready() -> void:
	Signalbuffer.human_spawned.connect(_watch_portrait)
	if Network.is_host:
		mode.phase_started.connect(_on_phase)

# In short rounds the native newspaper can still be waiting for a portrait
# when the body disappears. Drop only the callback for that specific head.
func _watch_portrait(h: Human) -> void:
	h.head_center.tree_exiting.connect(_cancel_portrait.bind(h.head_center), CONNECT_ONE_SHOT)

func _cancel_portrait(head: Node) -> void:
	if not is_instance_valid(mode.newspaper_manager):
		return
	for link in mode.newspaper_manager.get_incoming_connections():
		var trigger: Signal = link.signal
		var photo: Callable = link.callable
		if trigger.get_object() is SceneTreeTimer and photo.get_method() == &"take_photo":
			var args := photo.get_bound_arguments()
			if args.size() == 3 and args[0] == head and args[2] == NewspaperManager.PHOTOTYPE.HEADSHOT:
				trigger.disconnect(photo)

func _on_phase(previous: GamemodeManager.PHASE) -> void:
	if not Network.is_host:
		return
	match mode.current_phase:
		mode.PHASE.SETUP:
			if mode.current_round == round_number + 1 and field._normal_shop():
				_restore()
			survivors.clear()
			winner = -1
		mode.PHASE.INGAME:
			roster.clear()
			for uid in mode.get_all_player_ids():
				var team: int = mode.get_player_stat(uid, "team")
				if team in [mode.TEAM.BANDIT, mode.TEAM.POLICE]:
					roster[uid] = team
		mode.PHASE.WIN:
			# The first WIN opens the scoreboard. The second starts its
			# countdown after ProfitLogger has applied each player's salary.
			if previous == mode.PHASE.INGAME and round_number != mode.current_round:
				_snapshot()
			elif previous == mode.PHASE.WIN and winner != -1:
				_pay_minimum()

func _body(uid: int) -> Human:
	var player := Globals.get_player_by_id(uid)
	if not is_instance_valid(player) or not player.avatar is Human:
		return null
	var h := player.avatar as Human
	if not h.alive or h.is_arrested or h.id != uid or h.team != roster[uid]:
		return null
	return h if mode.get_player_stat(uid, "team") == h.team else null

func _snapshot() -> void:
	round_number = mode.current_round
	survivors.clear()
	for uid in roster:
		var h := _body(uid)
		if h:
			survivors[uid] = {"items": _inventory(h), "goggles": field.night.owners.has(uid)}
	winner = _duel_winner()
	if winner != -1:
		before_cut = mode.get_player_stat(winner, "cash")

func _duel_winner() -> int:
	# Count entrants, not just the last two survivors or lobby spectators.
	if roster.size() != 2:
		return -1
	for uid in roster:
		if mode.get_player_stat(uid, "team") != roster[uid]:
			return -1
	if mode.gamemode_reference.name == "ARENA":
		# Arena puts every fighter on the bandit team and gives the same
		# base cut even to the loser. Only the sole survivor won the duel.
		return survivors.keys()[0] if survivors.size() == 1 else -1
	if not roster.values().has(mode.TEAM.BANDIT) or not roster.values().has(mode.TEAM.POLICE):
		return -1
	# Objective wins can occur after a player's death. Compare just this
	# round's scored profits, independent of both survival and match totals.
	var logger: ProfitLogger = mode.profit_logger
	if logger.bandit_total_profits_log.is_empty() or logger.police_total_profits_log.is_empty():
		return -1
	var bandits: int = logger.bandit_total_profits_log.back()
	var police: int = logger.police_total_profits_log.back()
	if bandits == police:
		return -1
	return roster.find_key(mode.TEAM.BANDIT if bandits > police else mode.TEAM.POLICE)

func _pay_minimum() -> void:
	var uid := winner
	winner = -1
	if mode.get_player_stat(uid, "team") != roster[uid]:
		return
	var minimum := before_cut + DUEL_MINIMUM
	if mode.get_player_stat(uid, "cash") < minimum:
		mode.set_player_stat(uid, "cash", minimum)
		Network.send(uid, mode, "RPC_update_player_cash", [minimum, DUEL_MINIMUM, "1V1 WIN"])

func _inventory(h: Human) -> Array:
	var items := []
	var seen := {}
	# Prioritize the weapon in hand when the new inventory assigns hotkeys.
	for item in [h.armR_manager.attached_item, h.armL_manager.attached_item] + h.inventory.get_all_items():
		if not is_instance_valid(item) or seen.has(item) or not item.is_attached:
			continue
		if item.anchor_master not in [h, h.armR_manager, h.armL_manager] or not _eligible(item):
			continue
		seen[item] = true
		items.append(_state(item))
	return items

func _eligible(item: Item) -> bool:
	# Native modes reissue the appropriate knife, baton, wallet and cuffs.
	# Mission objects, loot and props never qualify as personal equipment.
	if not item.can_stow or item.disabled or not Globals.object_list.has(item.id):
		return false
	if item.disable_on_empty and item.bullets_left <= 0:
		return false
	if item is Grenade:
		return not (item.primed or item.active or item.exploded)
	if (item is Molotov and item.primed) or (item is ExplosiveCharge and item.active):
		return false
	if item is Beer:
		return not item.opened
	if item is Melee:
		return item.id not in ["knife_A", "baton"]
	if item.id == "rpg" and item.bullets_left <= 0:
		return false
	return item is Weapon or item is Medicine or item.is_in_group("magazine") or item.id in EQUIPMENT

func _state(item: Item) -> Dictionary:
	var data := {"id": item.id, "left": item.bullets_left}
	if item is Weapon:
		var mag := item.find_attachment("magazine")
		if is_instance_valid(mag) and mag.anchor_master == item and mag.id in item.valid_magazine_ids:
			data.mag = _state(mag)
		data.parts = item.get_meta("fk_slots", {}).values()
		var fittings := item.get_node_or_null("Fittings")
		if fittings and is_instance_valid(fittings.lamp):
			data.light = fittings.light_mode
		for flag in WEAPON_FLAGS:
			if flag in item:
				data[flag] = item.get(flag)
		if item is Barrel or item is Revolver:
			data.chambers = item.chambers.values()
			data.index = item.current_chamber_index
		if item is WeaponLauncher:
			data.launcher = item.launcher_loaded
	return data

func _restore() -> void:
	for uid in survivors:
		var h := _body(uid)
		if not h:
			continue
		for data in survivors[uid].items:
			var item := _spawn(h, data)
			if not item:
				continue
			# An owner-side RPC_equip_item can send an outfit holster path
			# before that cosmetic exists on the host. Losing that anchor
			# causes a quick detach that leaves the tile but transfers ownership.
			# The native hip marker exists on every avatar from spawn. Broadcast
			# one ordinary attach so only the owner creates an inventory tile.
			Network.send(0, item, "RPC_attach", [h.stow_point_L.get_path(), h.get_path()])
			# Skip only the automatic starter. The new round's kit choices
			# and cash remain available to the survivor.
			if item is Weapon and not mode.distributed_kit_player_ids.has(uid):
				mode.distributed_kit_player_ids.append(uid)
		if survivors[uid].goggles:
			_return_goggles(uid, mode.current_round)

func _return_goggles(uid: int, number: int) -> void:
	# Field Kit clears the previous round's night gear on its first SETUP
	# frame. Return the goggles folded after that pass.
	await get_tree().process_frame
	await get_tree().process_frame
	if mode.current_round == number and mode.current_phase == mode.PHASE.SETUP and _body(uid):
		field.night.issue(uid)

func _spawn(h: Human, data: Dictionary) -> Item:
	var item: Item = Globals.spawn_object(data.id, h.id, h.pivot.global_position, h.pivot.global_rotation)
	if not item:
		return null
	if item is Weapon:
		if data.has("mag"):
			var mag := _spawn(h, data.mag)
			if mag:
				# Chamber and magazine were counted separately. Do not run
				# the first-purchase reload or consume another round.
				Network.send(0, mag, "RPC_attach", [item.magazine_point.get_path(), item.get_path(), true])
		for id in data.parts:
			Network.send(0, field, "RPC_fk_mount", [str(item.name), id])
	if item is Weapon or item.bullets_left != data.left:
		Network.send(0, self, "RPC_restore_item", [str(item.name), data])
	return item

func RPC_restore_item(sender: int, key: String, data: Dictionary) -> void:
	if sender != Network.get_host_member_id():
		return
	var item = field._spawned(key)
	if not item is Item or item.id != data.id:
		return
	item.bullets_left = clampi(data.left, 0, item.max_bullets)
	if item is BeerCase:
		item.beer_index = clampi(item.all_beer_meshes.size() - data.left, 0, item.all_beer_meshes.size())
		for i in item.beer_index:
			item.all_beer_meshes[i].hide()
	if not item is Weapon:
		return
	for flag in WEAPON_FLAGS:
		if data.has(flag) and flag in item:
			item.set(flag, data[flag])
	if item is Barrel or item is Revolver:
		item.current_chamber_index = data.index
		var cells: Array = item.chambers.keys()
		if item is Revolver:
			item.cylinder.rotation_degrees.y -= 360.0 * data.index / cells.size()
		for i in cells.size():
			var cell = cells[i]
			match data.chambers[i]:
				Barrel.CHAMBER_STATE.ACTIVE: item.set_chamber_active(cell)
				Barrel.CHAMBER_STATE.SPENT: item.spend_round(cell)
				_:
					item.chambers[cell] = Barrel.CHAMBER_STATE.EMPTY
					cell.mesh = null
	if item is WeaponLauncher:
		item.launcher_loaded = data.launcher
		if item.launcher_ammo_mesh:
			item.launcher_ammo_mesh.visible = data.launcher
	if data.has("light"):
		var fit = item.get_node_or_null("Fittings")
		if fit:
			fit.light_mode = data.light
