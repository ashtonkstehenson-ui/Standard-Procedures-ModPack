extends RefCounted

const Sites = preload("sites.gd")
const Spread = preload("spread_starts.gd")
const RANDOM_SPAWN = preload("res://levels/mechanics/random_spawnpoint.tscn")
const SCATTERED := ["ARENA", "UNDERCOVER", "GUN GAME"]
const CLEARANCE := 4.0
const ENEMY_GAP := 8.0

# Build once per host decision. The projection uses a generous 150-degree
# cone, including room for sprint FOV, wide screens and remote pose lag.
# Temporary setup barriers disappear when the round opens. Window panes
# can stop movement, but a camper can still see the player through them.
class Sightlines:
	var views: Array[Transform3D] = []
	var arrivals: Array[Vector3] = []
	var physics: PhysicsDirectSpaceState3D
	var ray := PhysicsRayQueryParameters3D.new()

	func _init(level: Level):
		physics = level.get_world_3d().direct_space_state
		ray.collision_mask = 1
		var excluded: Array[RID] = []
		for barrier in level.get_tree().get_nodes_in_group("setupbarrier"):
			if barrier is SetupBarrier:
				excluded.append(barrier.get_rid())
		for pane in level.get_tree().get_nodes_in_group("workshop_window"):
			if pane is CollisionObject3D:
				excluded.append(pane.get_rid())
		ray.exclude = excluded

	func track(actor: Human) -> void:
		# Human forward is +Z. Remote players replicate the head, not the
		# local camera. During teleport every bone briefly shares one point;
		# use the host-set spawn yaw and projected standing eyes until then.
		var hips := actor.hips.global_position
		if actor.head.global_position.distance_squared_to(hips) < 0.04:
			views.append(Transform3D(actor.pivot.global_basis, hips + Vector3.UP * 0.95))
			arrivals.append(hips - Vector3.UP * 0.5)
		elif actor.id == Network.steam_id:
			views.append(actor.camera_target.global_transform)
		else:
			# The unowned eye marker retains the authored 180-degree
			# turn. Only its position and the replicated head basis agree
			# with the other player's actual viewpoint.
			views.append(Transform3D(actor.head.global_basis, actor.eyespoint.global_position))

	func _sees(view: Transform3D, feet: Vector3) -> bool:
		ray.from = view.origin
		for height in [1.45, 0.95, 0.5]:
			# Include a peek over low cover as well as a gap underneath.
			ray.to = feet + Vector3.UP * height
			if view.basis.z.dot(ray.from.direction_to(ray.to)) < 0.25: continue
			if physics.intersect_ray(ray).is_empty(): return true
		return false

	func watchers(feet: Vector3) -> int:
		var exposed := 0
		for view in views:
			if _sees(view, feet): exposed += 1
		return exposed

	# The first arrival couldn't see future participants when its marker
	# was chosen. Check the reciprocal angle when the next player arrives.
	func visible_arrivals(point: Spawnpoint) -> int:
		var exposed := 0
		var view := Transform3D(point.global_basis, point.global_position + Vector3.UP * 1.45)
		for feet in arrivals:
			if _sees(view, feet): exposed += 1
		return exposed

static func add_starts(parent: Node3D, starts: Array) -> void:
	for i in starts.size():
		var entry: Vector4 = starts[i]
		var point := RANDOM_SPAWN.instantiate() as Spawnpoint
		point.name = "spread_%02d" % i
		parent.add_child(point)
		point.global_position = Vector3(entry.x, entry.y + 0.10, entry.z)
		point.global_rotation.y = deg_to_rad(entry.w)

static func prepare_arena(level: Level) -> void:
	Sites.prepare(level)
	var sites := Sites.for_map(level.level_reference.name)
	for i in sites.size():
		var point := RANDOM_SPAWN.instantiate() as Spawnpoint
		point.name = "gun_site_" + str(i)
		var facing := sites[1 - i] - sites[i]
		level.random_spawnpoints.add_child(point)
		point.global_position = sites[i] + Vector3.UP * 0.05
		point.global_rotation.y = atan2(facing.x, facing.z)
		if level.level_reference.name == "Sperm Bank" and i == 1:
			point.global_rotation.y = PI # Face down the concourse away from the divider.
	add_starts(level.random_spawnpoints, Spread.PADS.get(level.level_reference.name, []))
	preload("opening.gd").aim(level)

# Called only at the native respawn boundary. The host hands the original
# manager a single legal marker. It still owns removal, cameras, spawn gear,
# protection and the one replicated teleport. No client-side corrections.
static func pool(mode: GamemodeManager, id: int, override_pool: Array = []) -> Array:
	if not Network.is_host or mode.current_phase in [mode.PHASE.WAITINGROOM, mode.PHASE.PREGAME]:
		return override_pool
	var team: int = mode.get_player_stat(id, "team")
	if team not in [mode.TEAM.BANDIT, mode.TEAM.POLICE] or override_pool.size() == 1:
		return override_pool
	var ffa: bool = mode.gamemode_reference.name in SCATTERED
	var level := mode.level
	var group := level.bandit_spawnpoints if team == mode.TEAM.BANDIT else level.police_spawnpoints
	var points := override_pool.duplicate()
	if points.is_empty():
		points = level.random_spawnpoints.get_children() if ffa else group.get_children()
	if points.is_empty():
		return override_pool

	# RPC_teleport_to sets hips immediately, even when several players arrive
	# in the same frame. Area overlaps alone aren't current until physics runs.
	var players: Array[Vector3] = []
	var enemies: Array[Vector3] = []
	var sight := Sightlines.new(level)
	for other: Human in Globals.get_all_humans():
		if other.id == id or not other.alive or other.is_queued_for_deletion():
			continue
		var pos := other.hips.global_position
		players.append(pos)
		if other.team in [mode.TEAM.BANDIT, mode.TEAM.POLICE] and (ffa or other.team != team):
			enemies.append(pos)
			sight.track(other)
	if ffa and players.is_empty() and override_pool.is_empty():
		points = preload("opening.gd").first(level,points)
	var selected := choose(points, players, enemies, ffa, sight)
	# Don't bypass buy barriers or scripted spawn pools. Once play has begun,
	# look just outside a camped base if every normal pad is under pressure.
	if not ffa and override_pool.is_empty() and mode.current_phase == mode.PHASE.INGAME and not players.is_empty():
		var landing := selected.global_position + Vector3.UP * 0.5
		if nearest(landing, enemies) < ENEMY_GAP or nearest(landing, players) < CLEARANCE or sight.watchers(selected.global_position) > 0:
			var nearby := reserves(level, group)
			if not nearby.is_empty():
				selected = choose(points + nearby, players, enemies, false, sight)
	return [selected]

static func nearest(pos: Vector3, others: Array[Vector3]) -> float:
	var gap := INF
	for other in others:
		gap = minf(gap, pos.distance_squared_to(other))
	return sqrt(gap)

static func choose(points: Array, players: Array[Vector3], enemies: Array[Vector3], ffa: bool, sight: Sightlines) -> Spawnpoint:
	var best: Spawnpoint
	var best_rank := Vector4i(-1, 0, 0, 0)
	var best_score := -INF
	points.shuffle()
	for point: Spawnpoint in points:
		var at := point.global_position + Vector3.UP * 0.5
		var gap := nearest(at, players)
		var threat := nearest(at, enemies)
		# A live body on a marker is worse than a clear marker whose short
		# occupancy timer hasn't expired. Never let that timer cost safety.
		var tier := 0
		if gap >= CLEARANCE and threat >= ENEMY_GAP:
			tier = 6
		elif gap >= 2.0 and threat >= ENEMY_GAP:
			tier = 5
		elif gap >= CLEARANCE:
			tier = 4
		elif gap >= 2.0 and threat >= CLEARANCE:
			tier = 3
		elif gap >= 1.0 and threat >= CLEARANCE:
			tier = 2
		elif gap >= 1.0:
			tier = 1
		# Lexicographic order: avoid contact first, then minimize exposed
		# angles, then favor the widest safe spacing. A crowded fallback
		# never beats a position clear of both friends and opponents.
		var clearance := 3 if tier >= 3 else (2 if gap >= 1.5 and threat >= 2.0 else mini(1, tier))
		if clearance < best_rank.x: continue
		var watched := sight.watchers(point.global_position)
		if clearance == best_rank.x and -watched < best_rank.y: continue
		var rank := Vector4i(clearance, -watched, -sight.visible_arrivals(point), tier)
		var score := gap if not players.is_empty() else 0.0
		if not ffa and not enemies.is_empty() and tier > 0:
			score += threat * 2.0
		if point.is_occupied():
			score -= 0.05
		if rank > best_rank or (rank == best_rank and score > best_score):
			best_rank = rank
			best_score = score
			best = point
	return best

static func reserves(level: Level, group: Node3D) -> Array:
	# Keep backups separate from the native groups so buy barriers, capture
	# points and round starts keep their original layout. Use the physical
	# group after side swaps. Only the host needs the alternate markers.
	var folder_name := "Reserve_" + str(group.name)
	var folder := level.get_node_or_null(folder_name) as Node3D
	if not folder:
		folder = Node3D.new()
		folder.name = folder_name
		level.add_child(folder)
		var key := str(level.level_reference.name) + "_" + str(group.name)
		add_starts(folder, Spread.RESERVES.get(key, []))
	return folder.get_children()
