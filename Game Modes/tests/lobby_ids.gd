extends "../../Cash Run/tests/check_seven.gd"
## The host picker is reordered. Since 1.0.8 the lobby browser looks up
## numeric IDs in the original arrays. Pin both orders independently.
const MODE_ROWS := {"DEFUSAL": 9, "GUN GAME": 10, "CASH RUN": 8, "BANK RAID": 7}
const MAP_ROWS := {
	"Phil's Tower": 12, "Phil's Saloon": 13, "Phil's House": 14,
	"Professional": 15, "Train Heist": 16, "Phil's Gas": 17,
	"Mountainside": 6, "Riverside": 7, "Cliffside": 8,
	"Headquarters": 9, "Tutorial": 10, "CleanLevel3": 11, "Sperm Bank": 5
}

func offline_host() -> bool:
	return Network.is_host and Network.is_offline_lobby and Network.lobby_members == [Network.steam_id] and not lobby.in_level

func run_matches():
	if not check(offline_host(), "only the offline host is present"):
		return
	var host = Globals.main.main_menu.MenuTabContainer.get_tab_control(MainMenu.MENUTAB.HOST)
	check(host.hidden_checkbutton.button_pressed and host.hidden_checkbutton.disabled, "hidden lobby locked")
	check(host.modded_checkbutton.button_pressed and host.modded_checkbutton.disabled, "modded lobby locked")
	check(Steam.join_requested.is_connected(Network._on_lobby_join_requested), "native invite handler connected")
	check(ProjectSettings.get_setting("application/config/version") == "1.0.8-cr13maps1142", "combined protocol")
	var modes: Array = Globals.gamemode_references
	var levels: Array = Globals.level_references
	check(modes.size() == 11 and modes[0] == null, "mode slots 1-10")
	check(levels.size() == 18 and levels[0] == null, "level slots 1-17")
	if failed:
		return
	var mode_slot := 0
	for caption in MODE_ROWS:
		var mode_row = lobby.gamemode_picker_vbox.get_child(mode_slot)
		if not check(mode_row.select_button.text == caption, "mode row %d = %s" % [mode_slot, caption]):
			return
		mode_slot += 1
		if not await choose_mode(caption):
			return
		var mode_id: int = MODE_ROWS[caption]
		if not check(modes.find(lobby.selected_gamemode) == mode_id and lobby.gamemode_name_label.text == caption, "native mode label and ID %d" % mode_id):
			return
		var map_slot := 0
		for map_name in MAP_ROWS:
			var row = lobby.level_picker_vbox.get_child(map_slot)
			if not check(offline_host() and row.visible and not row.select_button.disabled and row.level_reference.name == map_name, "map row %d = %s" % [map_slot, map_name]):
				return
			map_slot += 1
			row.select_button.pressed.emit()
			await frames(3)
			var level_id: int = MAP_ROWS[map_name]
			var selected: bool = lobby.selected_level == row.level_reference and lobby.selected_level == levels[level_id] and lobby.selected_gamemode == modes[mode_id]
			var labels: bool = lobby.level_name_label.text == map_name and lobby.gamemode_name_label.text == caption
			if not check(selected and labels and levels.find(lobby.selected_level) == level_id, "%s [%d] / %s [%d]" % [caption, mode_id, map_name, level_id]):
				return
			completed += 1
		await shot("lobby-" + str(mode_id))
	check(completed == 52 and offline_host(), "all 52 offline selections stayed in the lobby")
