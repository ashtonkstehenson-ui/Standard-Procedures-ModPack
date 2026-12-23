extends "res://levels/gamemodes/freeplay/gamemode_freeplay.gd"

const Spacing = preload("spawn_spacing.gd")

func respawn_player(player_id: int, override_spawnpoint_pool: Array = []) -> Avatar:
	return super(player_id, Spacing.pool(self, player_id, override_spawnpoint_pool))
