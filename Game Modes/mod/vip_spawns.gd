extends "res://levels/gamemodes/vip/gamemode_vip.gd"

const Spacing = preload("spawn_spacing.gd")

# VIP passes a capture's pads at setup and on both delayed SMOG waves.
# Omit that override so the native manager uses the player's own team pads.
func respawn_player(player_id: int, _override_spawnpoint_pool: Array = []) -> Avatar:
	return super(player_id, Spacing.pool(self, player_id))

# Solo lobbies have an empty side. Avoid starting a kit tween with no recipients.
func spawn_team_on_capture_point(capture_point: CapturePoint, team: int):
	if not get_all_player_ids(team).is_empty():
		super(capture_point, team)
