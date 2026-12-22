extends "modes.gd"
## Run as the last SP Pack Lab autoload with MP_RESULTS. Check both
## "RESULT complete" and process exit 0. The original error occurred
## after the script's final assertion, during renderer shutdown.
## Optional arguments after -- are pause (quit in play) or window.
const LISTING = preload("uid://bdyxw367cuu7t")

func run_matches():
	if not check(Network.is_offline_lobby and Network.lobby_members == [Network.steam_id], "solo offline host"): return
	var baseline := 0
	for pass_number in 4:
		var caption: String = ["HOSTAGE","DEFUSAL","CASH RUN","GUN GAME"][pass_number]
		if not await choose_mode(caption): return
		var found := false
		for row in lobby.level_picker_vbox.get_children():
			if row.visible and not row.select_button.disabled and row.level_reference.name == "Street":
				await load_mode(row,caption)
				found = true
				break
		if failed or not check(found,"loaded " + caption): return
		var box = mode.find_child("spawnable_item_box",true,false)
		if not check(box != null and box.get_child_count() > 0, "item menu built"):return
		var entries := {}
		for child in box.get_children():
			if child is SpawnableListing:
				if not check(child.get_script()==get_node("/root/GameModes").ItemPreview and not child.keywords.is_empty() and child.pressed.has_connections(), "preview "+child.text):return
				entries[child.keywords[0]]=child
		if not check(entries.has_all(["pm","fk_regent","magazine_fk_regent","vog_grenade"]) and not entries.has("magazine_pm"),"stock and custom items, custom ammo only"):return
		if not check(not entries.has("fk_claw") and not entries.has("magazine_fk_claw"), "purchase-only gear excluded"):return
		if not check(entries.pm.icon_texturerect.texture != null and "weapon" in entries.pm.keywords and entries.pm.gui_input.has_connections(),"weapon search, icon and ammo shortcut"):return
		# Exercise kept, hidden and non-weapon rows without spawning live gear.
		for key in ["pm","magazine_pm","vog_grenade","fk_regent","magazine_fk_regent","fk_claw","magazine_fk_claw"]:
			var test: SpawnableListing = LISTING.instantiate()
			box.add_child(test)
			var ammo := test.setup(key)
			if not check((key in ["magazine_pm","fk_claw","magazine_fk_claw"])==test.is_queued_for_deletion(),"filter "+key):return
			if key in ["pm","fk_regent"] and not check(ammo=="magazine_"+key,"correct ammunition "+key):return
			if not test.is_queued_for_deletion():test.queue_free()
		if caption == "GUN GAME":
			await start(false)
			if failed: return
			if "pause" in args:
				record("RESULT complete")
				report.flush()
				Globals.get_player_by_id(Network.steam_id).pause_menu._on_quit_button_pressed()
				await frames(60)
				check(false,"pause did not quit")
				return
		mode.return_to_lobby()
		await frames(100)
		if not check(lobby.visible and not is_instance_valid(mode),"clean return "+caption):return
		var count := int(Performance.get_monitor(Performance.OBJECT_COUNT))
		if pass_number == 0: baseline = count
		# A leaked catalogue adds over 6,000 objects per match in this build.
		if not check(count < baseline+1500, "bounded object count %d (first %d)" % [count,baseline]):return
	if "window" in args:
		Network.leave_lobby()
		await frames(40)
		record("RESULT complete")
		report.flush()
		get_window().close_requested.emit()
		await frames(60)
		check(false,"window close did not quit")
