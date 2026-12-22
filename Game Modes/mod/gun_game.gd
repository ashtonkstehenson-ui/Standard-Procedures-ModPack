extends "res://levels/gamemodes/arena/gamemode_arena.gd"

# All contestants join the native Arena side. The host owns the scores, the
# issued weapon identities, the respawn queue and the terminal result.
const HUD = preload("gun_hud.gd")
const Sites = preload("sites.gd")
const RANDOM_SPAWN = preload("res://levels/mechanics/random_spawnpoint.tscn")
const WEAPON_TITLES := {
	"pm": "PM", "fk_rook": "ROOK 9", "aps": "STECHKIN", "fk_hush": "HUSH 20", "fk_regent": "REGENT .50",
	"kedr": "KEDR", "fk_lynx": "LYNX 9", "mp": "MP5", "fk_swift": "SWIFT SD", "fk_vector": "VORTEX 9",
	"suchka": "AKS-74U", "fk_kestrel": "KESTREL 54", "akms": "AKMS", "fk_jackal": "JACKAL 762", "devyatka": "AS VAL",
	"fk_warden": "WARDEN L", "fk_atlas": "ATLAS 100", "svds": "SVD", "fk_argus": "ARGUS 76", "fk_falcon": "FALCON DMR",
	"fk_pike": "PIKE LR", "fk_bison": "BISON 6", "fk_sable": "SABLE 2", "toz": "SAWED-OFF", "pb": "PB"
}

var GUNS: Array
var TITLES: Array[String] = []
var RESPAWN := 3.0
var RESUPPLY := 3.0
var kills_per_stage := 1
var demote_on_death := false

var hud: CanvasLayer
# Scores count completed stages. Partial progress stays with the stage
# through resupplies and ordinary respawns.
var scores := {}
var stage_kills := {}
var _stage_tokens := {}
var _next_token := 0
var issued := {}
var without_gun := {}
var _left_handed := {}
var bandages := {}
var respawning := {}
var practice_target: Human
var winner_id := -1

# Native kill messages only name the last contributor. Record which issued
# weapon made that hit, including delayed bleed-outs. The world clears the
# bullet pool on leaving a level. No changes to the game's global resources.
class ScoringBullet extends Bullet:
	# A player can be killed and lose the weapon before a shot lands. Keep
	# its identity on that shot and reset it each time the pool reuses it.
	var assigned_id := ""
	var stage_token := 0

	func trigger(new_type: TYPE, new_position: Vector3, new_velocity: Vector3,
			new_damage_multiplier: float, new_owner_player: Player, new_owner_item: Node3D):
		assigned_id = ""
		stage_token = 0
		if new_owner_player and new_owner_item is Weapon and new_owner_item.get_meta("gg_owner", -1) == new_owner_player.id:
			assigned_id = new_owner_item.id
			stage_token = new_owner_item.get_meta("gg_stage", 0)
		super(new_type, new_position, new_velocity, new_damage_multiplier, new_owner_player, new_owner_item)

	func RPC_hit_humanbone(remote_id: int, collider_path: String, new_velocity: Vector3,
			impact_position: Vector3, impact_normal: Vector3, owner_player_path: String):
		if not Network.is_host or not Network.is_member_host(remote_id):
			return
		var part := get_node_or_null(collider_path) as HumanBone
		if not part or not is_instance_valid(part.human):
			return
		var victim := part.human
		var count := victim.death_contributors.size()
		super(remote_id, collider_path, new_velocity, impact_position, impact_normal, owner_player_path)
		if victim.death_contributors.size() == count + 1 and is_instance_valid(owner_player):
			if not assigned_id.is_empty() and victim.death_contributors.back() == owner_player.id:
				victim.set_meta("gg_hit", [count + 1, owner_player.id, assigned_id])
				victim.set_meta("gg_stage", stage_token)

func _ready() -> void:
	var rules: Dictionary = get_node("/root/GameModes").match_rules(self)
	GUNS = rules.roster.duplicate()
	for key in GUNS:
		TITLES.append(WEAPON_TITLES[key])
	RESPAWN = rules.respawn
	RESUPPLY = rules.resupply
	kills_per_stage = rules.kills
	demote_on_death = rules.demote
	Sites.prepare(level)
	# The converted Intruder maps otherwise have all their arena starts at
	# two team bases. Add the tested floor pads between those bases as well.
	if level.level_reference.has_meta("map_pack_id"):
		var sites := Sites.for_map(level.level_reference.name)
		for i in sites.size():
			var point := RANDOM_SPAWN.instantiate() as Spawnpoint
			point.name = "gun_site_" + str(i)
			var facing := sites[1 - i] - sites[i]
			level.random_spawnpoints.add_child(point)
			point.global_position = sites[i] + Vector3.UP * 0.05
			point.global_rotation.y = atan2(facing.x, facing.z)
	if Network.is_host:
		Globals.disable_achievements()
		Globals.main.world.bullet_spawner.child_entered_tree.connect(_watch_bullet)
	profit_logger.earnings_enabled = false
	hud = HUD.new()
	add_child(hud)
	hud.setup(self)
	super()
	gamemode_desc_label.text = "%d %s per stage. Finish with %s.\n%s\nTime limit  %d:%02d" % [
		kills_per_stage, "kill" if kills_per_stage == 1 else "kills", TITLES.back(),
		"Death costs one stage." if demote_on_death else "Death keeps your progress.", round_length / 60, round_length % 60]
	police_join_button.hide()
	zelenomash_progress_label.hide()
	smog_progress_label.hide()
	game_progress_label.text = "FREE FOR ALL  /  %d %s" % [GUNS.size(), "STAGE" if GUNS.size() == 1 else "STAGES"]
	cash_label.get_parent().hide()
	print("[Gun Game] Ready on ", level.level_reference.name, " / ", _spawn_pool().size(), " spawn points")

func _watch_bullet(node: Node) -> void:
	# Runs before _ready and trigger(). Pooled bullets retain this subclass.
	if node is Bullet:
		node.set_script(ScoringBullet)

func RPC_request_join_team(remote_id: int, team: TEAM):
	if Network.is_host and current_phase in [PHASE.WAITINGROOM, PHASE.PREGAME] and team in [TEAM.BANDIT, TEAM.SPECTATOR]:
		super(remote_id, team)

# The admin menu's built-in respawn request also schedules a replacement.
# Use the regular Gun Game death queue so there is never a double spawn.
func RPC_request_respawn_self(remote_id: int):
	if Network.is_host and current_phase == PHASE.INGAME and scores.has(remote_id) and not game_ended:
		var human: Human = Globals.get_human_by_id(remote_id)
		if is_instance_valid(human) and human.alive:
			Network.send(0, human, "RPC_kill")

func _on_phase_ended(_prev_phase: GamemodeManager.PHASE) -> void:
	if not Network.is_host:
		return
	match current_phase:
		PHASE.PREGAME:
			if get_all_player_ids(TEAM.BANDIT).is_empty():
				Globals.send_system_message(0, "Join the arena before starting Gun Game.")
				_on_cancel_button_hold_pressed()
				return
			disable_setup_barriers()
			Network.send(0, self, "RPC_start_phase", [PHASE.SETUP, setup_length, 1.5])
		PHASE.SETUP:
			Network.send(0, self, "RPC_start_phase", [PHASE.INGAME, round_length])
		PHASE.INGAME:
			_finish(_leader() if not Network.is_offline_lobby else -1)
		PHASE.FINALWIN:
			return_to_lobby()

func _on_phase_started(prev_phase: GamemodeManager.PHASE) -> void:
	if not Network.is_host:
		return
	match current_phase:
		PHASE.WAITINGROOM:
			if prev_phase != PHASE.PREGAME:
				respawn_all_players()
		PHASE.SETUP:
			for id in get_all_player_ids(TEAM.BANDIT):
				_begin_stage(id, 0)
			_publish()
			toggle_all_buy_menus(false)
		PHASE.INGAME:
			# Arena schedules a delayed newspaper photo of each setup avatar
			# before this callback. Keep the camera during setup so an early
			# respawn cannot leave that timer pointing at a freed character.
			respawn_all_players()
			if Network.is_offline_lobby:
				_spawn_target()

# Keep the arena's spawn pool, falling back to team starts on custom layouts.
# Spread players across distant unoccupied pads even on two-base maps.
func _spawn_pool() -> Array:
	var points := level.random_spawnpoints.get_children()
	if points.is_empty():
		points = level.bandit_spawnpoints.get_children() + level.police_spawnpoints.get_children()
	return points

func respawn_player(player_id: int, override_spawnpoint_pool: Array = []) -> Avatar:
	if not Network.is_host:
		return null
	if not scores.has(player_id) or current_phase not in [PHASE.SETUP, PHASE.INGAME]:
		return super(player_id, override_spawnpoint_pool)
	var points := _spawn_pool() if override_spawnpoint_pool.is_empty() else override_spawnpoint_pool
	points.shuffle()
	var best: Spawnpoint
	var clearance := -INF
	var humans := Globals.get_all_humans()
	for point: Spawnpoint in points:
		var distance := 40.0
		for other: Human in humans:
			if other.alive and other.id != player_id:
				distance = minf(distance, point.global_position.distance_to(other.hips.global_position))
		if point.is_occupied():
			distance -= 100.0
		if distance > clearance:
			clearance = distance
			best = point
	if not best:
		push_error("[Gun Game] No spawn points on " + level.level_reference.name)
		return_to_lobby.call_deferred()
		return null
	_retire(player_id)
	_clear_bandages(player_id)
	var next := super(player_id, [best]) as Human
	if next and current_phase == PHASE.INGAME and not game_ended:
		_equip(next)
		_give_bandage(next)
	return next

# A single native Medicine item holds all uses for this life. The game's
# normal channel, healing and charge consumption run on every peer. Keep it
# separate from issued weapons so promotions and resupplies cannot reset it.
func bandage_count(id: int) -> int:
	var item = bandages.get(id)
	if not is_instance_valid(item) or not item.is_attached or item.disabled:
		return 0
	var holder = item.anchor_master
	if holder is Arm:
		holder = holder.human
	return item.bullets_left if is_instance_valid(holder) and holder is Human and holder.id == id and holder.alive else 0

func _give_bandage(human: Human) -> void:
	if not Network.is_host or not is_instance_valid(human) or not human.alive:
		return
	var id: int = human.id
	var fresh := bandage_count(id) == 0
	var item: Medicine
	if fresh:
		_clear_bandages(id)
		item = Globals.spawn_object("bandage", id, human.hips.global_position) as Medicine
		if not item:return
	else:
		item = bandages[id]
	Network.send(0, self, "RPC_gg_bandage", [id, item.get_path(), fresh])
	if fresh:
		# Let the host broadcast the native stow attachment immediately. A
		# second kill in this tick must find the stack before a client reply.
		human.RPC_equip_item(Network.steam_id, 0, str(item.get_path()))

func RPC_gg_bandage(sender: int, id: int, path: NodePath, fresh: bool) -> void:
	if sender != Network.get_host_member_id():return
	var item := get_node_or_null(path) as Medicine
	if not item or item.id != "bandage":return
	bandages[id] = item
	var uses := 1 if fresh else item.bullets_left + 1
	item.max_bullets = maxi(item.max_bullets, uses)
	item.bullets_left = uses
	if fresh and id == Network.steam_id:
		_quick_slot(item, id)

func _quick_slot(item: Medicine, id: int) -> void:
	# Equip and inventory UI creation may arrive on different frames.
	for frame in 60:
		await get_tree().process_frame
		var h: Human = Globals.get_human_by_id(id)
		if not is_instance_valid(item) or not is_instance_valid(h) or not h.alive:return
		var entry := h.inventory.find_inventory_item(item)
		if not entry:continue
		var slot := h.inventory.inventory_item_capture_slot_4
		if not slot.inventory_item and not entry.captured:
			entry.capture(slot)
			slot.set_item(entry)
		return

func _clear_bandages(id: int) -> void:
	var item = bandages.get(id)
	bandages.erase(id)
	if not is_instance_valid(item):return
	if item.is_attached:
		Network.send(0, item, "RPC_detach")
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(item):Globals.remove_object(item)

# Two stages can use the same gun. An earlier stage's bullets and delayed
# bleed-outs cannot earn credit on a new stage, even after a demotion.
func _begin_stage(id: int, stage: int) -> void:
	scores[id] = stage
	stage_kills[id] = 0
	_next_token += 1
	_stage_tokens[id] = _next_token

# The native X action reattaches the gun to the opposite Arm on every peer.
# Only a hand change by the owner counts, never a holster, drop or pickup by
# another player. Remember the side even while the gun is detached.
func _remember_hand(gun: Weapon, id: int) -> void:
	if not issued.has(id) or issued[id][0] != gun or not gun.anchor_master is Arm:
		return
	var arm := gun.anchor_master as Arm
	if arm.human.id == id and not arm.hand.disabled and not arm.other_arm.hand.disabled:
		_left_handed[id] = arm == arm.human.armL_manager

func _equip(human: Human) -> void:
	var id: int = human.id
	var gun: Weapon = Globals.spawn_object(GUNS[scores[id]], id, human.hips.global_position)
	var gear := [gun]
	gun.set_meta("gg_owner", id)
	gun.set_meta("gg_stage", _stage_tokens[id])
	# A temporary injury must not change the player's preferred hand.
	var arm: Arm = human.armL_manager if _left_handed.get(id, false) else human.armR_manager
	if arm.hand.disabled:
		arm = arm.other_arm
	if not arm.hand.disabled:
		if is_instance_valid(arm.attached_item):
			var held = arm.attached_item
			Network.send(0, held, "RPC_detach")
			if held == bandages.get(id):
				human.RPC_equip_item(Network.steam_id, 0, str(held.get_path()))
				Network.send(id, self, "RPC_gg_slot", [held.get_path()])
		Network.send(0, gun, "RPC_attach", [arm.hand.get_path(), arm.get_path()])
	gun.attached.connect(_remember_hand.bind(gun, id))
	if gun.has_meta("fk_model"):
		# The same native magazine and chambering path as the Armory. Field
		# Kit fills internal chambers when each gun spawns on every peer.
		var kit=get_node("/root/FieldKit")
		var model:String=gun.get_meta("fk_model")
		if model not in kit.INTERNAL:
			var magazine:Item=Globals.spawn_object(kit.Catalog.WEAPONS[model].mag,id,human.hips.global_position)
			kit._load(gun,magazine)
			gear.append(magazine)
	else:
		if not gun is Barrel:
			var mag: Item = Globals.spawn_object("magazine_" + gun.id, id, human.hips.global_position)
			Network.send(0, mag, "RPC_attach", [gun.magazine_point.get_path(), gun.get_path()])
			gear.append(mag)
		Network.send(0, self, "RPC_load_gun", [gun.get_path()])
	issued[id] = gear
	without_gun.erase(id)

func RPC_gg_slot(sender: int, path: NodePath) -> void:
	if sender != Network.get_host_member_id():return
	var item := get_node_or_null(path) as Medicine
	if item and item == bandages.get(Network.steam_id):
		_quick_slot(item, Network.steam_id)

func RPC_load_gun(remote_id: int, path: NodePath) -> void:
	if not Network.is_member_host(remote_id):
		return
	var gun := get_node_or_null(path) as Weapon
	if gun is Barrel:
		for chamber in gun.chambers:
			gun.set_chamber_active(chamber)
		gun.bullets_left = gun.max_bullets
	elif gun:
		gun.cycle_round(gun.find_attachment("magazine"))

func _retire(id: int) -> void:
	without_gun.erase(id)
	if not issued.has(id):
		return
	var gear: Array = issued[id]
	issued.erase(id)
	# Detach the magazine first, then release the hand/inventory pin.
	for i in range(gear.size() - 1, -1, -1):
		var item = gear[i]
		if is_instance_valid(item) and item.is_attached:
			Network.send(0, item, "RPC_detach")
	await get_tree().process_frame
	await get_tree().process_frame
	for item in gear:
		if is_instance_valid(item):
			Globals.remove_object(item)

func _physics_process(delta: float) -> void:
	if not Network.is_host or current_phase != PHASE.INGAME or game_ended:
		return
	for id in issued.keys():
		var human: Human = Globals.get_human_by_id(id)
		if not is_instance_valid(human) or not human.alive or (human.hand_L.disabled and human.hand_R.disabled):
			continue
		var gun = issued[id][0]
		if is_instance_valid(gun) and gun.is_attached and Network.get_authority(gun) == id:
			var mag: Item = gun.find_attachment("magazine")
			if gun.bullets_left > 0 or (mag and mag.bullets_left > 0):
				without_gun.erase(id)
				continue
		# Allow for reload animations, dropping a gun and normal hand swaps.
		without_gun[id] = without_gun.get(id, 0.0) + delta
		if without_gun[id] >= RESUPPLY:
			_retire(id)
			_equip(human)

func human_killed(victim: Human):
	# The base Arena handler would end play with one survivor. Keep deaths
	# separate from its elimination rules and delayed switch to spectator.
	if not Network.is_host or game_ended or current_phase != PHASE.INGAME or victim.alive:
		return
	var target := victim == practice_target and Network.is_offline_lobby
	if not target and (not scores.has(victim.id) or Globals.get_human_by_id(victim.id) != victim):
		return
	if respawning.has(victim.id):
		return
	respawning[victim.id] = true
	_retire(victim.id)
	_clear_bandages(victim.id)
	var demoted := not target and demote_on_death
	if demoted:
		_begin_stage(victim.id, maxi(0, scores[victim.id] - 1))
	# Publish the killer's progress and the victim's penalty together.
	if not _award(victim) and demoted:
		_publish()
	if game_ended:
		return
	var id: int = victim.id
	await get_tree().create_timer(1.25 if target else RESPAWN).timeout
	if game_ended or current_phase != PHASE.INGAME or not Network.is_host:
		return
	respawning.erase(id)
	if target:
		if is_instance_valid(victim):
			Globals.remove_human(victim)
		_spawn_target()
	elif scores.has(id) and is_instance_valid(victim) and Globals.get_human_by_id(id) == victim:
		respawn_player(id)

func _award(victim: Human) -> bool:
	var hit: Array = victim.get_meta("gg_hit", [])
	if hit.size() != 3 or victim.death_contributors.is_empty() or hit[0] != victim.death_contributors.size():
		return false
	var id: int = hit[1]
	if id == victim.id or not scores.has(id) or victim.death_contributors.back() != id:
		return false
	if victim.get_meta("gg_stage", 0) != _stage_tokens[id] or hit[2] != GUNS[scores[id]]:
		return false
	Globals.log_action(id, Globals.ACTION_TYPE.KILL, 1)
	var killer: Human = Globals.get_human_by_id(id)
	_give_bandage(killer)
	stage_kills[id] += 1
	if stage_kills[id] < kills_per_stage:
		_publish()
		return true
	_begin_stage(id, scores[id] + 1)
	_publish()
	if scores[id] == GUNS.size():
		_finish(id)
		return true
	if is_instance_valid(killer) and killer.alive:
		_retire(id)
		_equip(killer)
	if scores[id] == GUNS.size() - 1:
		Globals.send_system_message(0, "%s reached the final weapon!" % Globals.get_displayname_by_id(id))
	return true

func _publish() -> void:
	Network.send(0, self, "RPC_gun_scores", [scores, stage_kills])

func RPC_gun_scores(remote_id: int, standings: Dictionary, partial: Dictionary) -> void:
	if Network.is_member_host(remote_id):
		hud.set_scores(standings.duplicate(), partial.duplicate())

func remove_player_stats(player_id: int):
	super(player_id)
	if Network.is_host and scores.has(player_id):
		_retire(player_id)
		scores.erase(player_id)
		stage_kills.erase(player_id)
		_stage_tokens.erase(player_id)
		_left_handed.erase(player_id)
		_clear_bandages(player_id)
		_publish()

func _leader() -> int:
	var best := 0
	var leader := -1
	for id in scores:
		var points: int = scores[id] * kills_per_stage + stage_kills.get(id, 0)
		if points > best:
			best = points
			leader = id
		elif points == best:
			leader = -1
	return leader

func _finish(id: int) -> void:
	if game_ended or current_phase != PHASE.INGAME or not Network.is_host:
		return
	game_ended = true
	winner_id = id
	round_timer.stop()
	var title := "TIME EXPIRED" if Network.is_offline_lobby else "DRAW"
	if id != -1:
		title = "%s WINS!" % Globals.get_displayname_by_id(id)
	freeze_humans()
	Network.send(0, self, "RPC_start_phase", [PHASE.FINALWIN, win_length])
	Network.send(0, self, "RPC_play_final_win_sequence", [title])
	print("[Gun Game] Result ", title)

# Solo practice uses the game's stationary training character. Only this
# specific target can score offline. Never add dummies in a private match.
func _spawn_target() -> void:
	var human: Human = Globals.get_human_by_id(Network.steam_id)
	if not Network.is_offline_lobby or not is_instance_valid(human):
		return
	var points := _spawn_pool()
	points.shuffle()
	var best: Spawnpoint
	var best_cost := INF
	if points.is_empty():
		return
	for point: Spawnpoint in points:
		var distance := point.global_position.distance_to(human.hips.global_position)
		if distance < 1.8:
			continue
		var cost := absf(distance - 6.0) + randf_range(0.0, 1.5)
		var sight := PhysicsRayQueryParameters3D.create(human.head.global_position, point.global_position + Vector3.UP * 1.4, 1)
		if not human.get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
			cost += 100.0
		if cost < best_cost:
			best_cost = cost
			best = point
	if best == null:
		best = points.front()
	var facing := human.hips.global_position - best.global_position
	practice_target = Globals.spawn_human(0, TEAM.POLICE)
	practice_target.enable_brainless = true
	practice_target.RPC_setup(Network.steam_id, false, false, false, false, false)
	practice_target.RPC_teleport_to(Network.steam_id, best.global_position + Vector3.UP * 0.5, Vector3(0, atan2(facing.x, facing.z), 0))
	practice_target.get_node("spawn_protection_timer").start(0.65)
