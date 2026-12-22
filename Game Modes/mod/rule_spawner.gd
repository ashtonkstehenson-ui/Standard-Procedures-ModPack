extends "res://multiplayer/level_spawner.gd"

# Extend just the host's spawn path. Keep the original loader, RPC,
# authority checks and late-join replay, including for practice levels.
func propagate_spawn(authority_id: int, unique_id: int, data: Dictionary = {}):
	var idx: int = data.get("gamemode_idx", -1)
	if Network.is_host and idx > 0 and idx < Globals.gamemode_references.size():
		var caption: String = Globals.gamemode_references[idx].name
		get_node("/root/GameModes").attach_rules(caption, data.gamemode_settings)
	return super(authority_id, unique_id, data)
