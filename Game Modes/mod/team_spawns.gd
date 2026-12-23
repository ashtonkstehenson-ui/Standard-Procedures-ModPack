extends RefCounted
## Select sides before the mode's _ready. Inherit each native scene so the
## packed properties, HUD, signal connections and match rules stay intact.
const WRAPPERS := {
	"ARENA": "arena_spawns.tscn",
	"UNDERCOVER": "undercover_spawns.tscn",
	"HOSTAGE": "hostage_spawns.tscn",
	"TEAM DEATHMATCH": "tdm_spawns.tscn",
	"FREEPLAY": "freeplay_spawns.tscn",
	"VIP": "vip_spawns.tscn",
}
const IntruderStarts := preload("intruder_starts.gd")
const Sites := preload("sites.gd")
const TEAM_MODES := ["DEFUSAL", "CASH RUN", "BANK RAID", "HOSTAGE", "TEAM DEATHMATCH", "FREEPLAY", "VIP"]
const PIPES_POLICE := [-25, -5, 0, 0, -30, -5, -30, 0]

static func register(folder: String) -> void:
	for ref in Globals.level_references:
		if ref and ref.has_meta("map_pack_id") and IntruderStarts.PADS.has(ref.name):
			ref.set_meta("team_starts", IntruderStarts.PADS[ref.name])
	for ref in Globals.gamemode_references:
		if ref and WRAPPERS.has(ref.name):
			ref.gamemode_scene = load(folder.path_join(WRAPPERS[ref.name]))

static func on_level(node: Node) -> void:
	if node is Level and node.level_reference in Globals.level_references:
		# LevelSpawner adds the mode as a direct child after the map is ready.
		node.child_entered_tree.connect(_on_child)

static func _on_child(child: Node) -> void:
	if not child is GamemodeManager:
		return
	var mode := child as GamemodeManager
	var level := mode.level
	level.child_entered_tree.disconnect(_on_child)
	var caption := mode.gamemode_reference.name
	if caption not in TEAM_MODES:
		return
	mode.use_random_spawns = false
	var map_name := level.level_reference.name
	_face_exits(level, map_name)
	if level.map.has_meta("bank_exit"):
		# No uphill cable on Sperm Bank. Return objectives stay at street
		# level while the attacking players always deploy on the freeway.
		if caption == "CASH RUN":
			level.set_meta("keep_freeway_start", true)
		elif caption == "HOSTAGE":
			level.duffel_depot.global_position = level.map.get_meta("bank_exit")
			level.hostage_spawnpoint.global_position = level.duffel_depot.global_position + Vector3.UP * 0.3
			level.wallet_spawnpoint.global_position = level.hostage_spawnpoint.global_position
	elif caption == "BANK RAID":
		# The fallback raid uses the hostage marker as the second case.
		# At the attacker base this used to give a case away at extraction.
		var sites := Sites.for_map(map_name)
		if not sites.is_empty():
			level.hostage_spawnpoint.global_position = sites[0] + Vector3.UP * 0.3
	if caption == "HOSTAGE" and mode.other_settings.get("Attack/Defense Mode", false):
		# In rescue-only rounds SMOG attacks. The hostage stays with the
		# defending team and is rescued at the attack-side exit.
		var attack := level.bandit_spawnpoints
		level.bandit_spawnpoints = level.police_spawnpoints
		level.police_spawnpoints = attack
		level.hostage_spawnpoint.global_position = level.duffel_spawnpoint.global_position
		level.hostage_spawnpoint.global_rotation.y += PI
		level.wallet_spawnpoint.global_position = level.hostage_spawnpoint.global_position
		level.hostage_depot.global_position = level.duffel_depot.global_position

static func _face_exits(level: Level, map_name: String) -> void:
	# Keep stock positions and aim down the lane instead of into a wall.
	match map_name:
		"District":
			_yaw(level.bandit_spawnpoints, 180)
			_yaw(level.police_spawnpoints, 0)
		"Firm":
			_yaw(level.bandit_spawnpoints, 90)
		"Pipes":
			_yaw(level.bandit_spawnpoints, 135)
			for pad in level.police_spawnpoints.get_children():
				pad.global_rotation.y = deg_to_rad(PIPES_POLICE[pad.get_index()])

static func _yaw(group: Node3D, degrees: float) -> void:
	for pad in group.get_children():
		pad.global_rotation.y = deg_to_rad(degrees)
