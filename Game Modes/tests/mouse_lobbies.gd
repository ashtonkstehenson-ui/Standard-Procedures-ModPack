extends "modes.gd"
## Scripted input enters Godot after the Windows event layer. Verify the engine
## setting and camera movement in two sessions, not the physical device.

func run_matches():
	if not check(ProjectSettings.get_setting("input_devices/compatibility/windows/disable_raw_event_bulk_processing", false) == true, "mouse fix active"):
		return
	for turn in 2:
		if turn == 1:
			lobby._on_leave_lobby_button_hold_pressed()
			await frames(150)
			if not check(not Network.is_host and Network.lobby_id == 0, "left first lobby"): return
			var host = Globals.main.main_menu.MenuTabContainer.get_tab_control(MainMenu.MENUTAB.HOST)
			host._on_start_offline_button_hold_pressed()
			await frames(90)
			if not check(Network.is_offline_lobby and Network.is_host and lobby.visible, "new offline lobby"): return
		var caption := "DEFUSAL" if turn == 0 else "GUN GAME"
		if not await choose_mode(caption): return
		if turn == 0: lobby.target_profits_spinbox.value = 2500
		for row in lobby.level_picker_vbox.get_children():
			if row.level_reference.name == "Tutorial":
				await load_mode(row, caption)
				break
		if failed: return
		await start(false)
		if failed: return
		var player := Globals.get_player_by_id(Network.steam_id)
		# parse_input_event expects window pixels. Headless can expose a
		# 64x36 window for a 1280x720 viewport, amplifying motion 20-fold.
		var scale := get_viewport().get_screen_transform().get_scale()
		record("Window scale " + str(scale))
		var before := human.pivot.rotation
		for second in 10:
			var direction := 1.0 if second % 2 == 0 else -1.0
			for tick in 60:
				var motion := InputEventMouseMotion.new()
				motion.relative = Vector2(0.6, 0.35) * direction * scale
				Input.parse_input_event(motion)
				await frames(1)
			var after := human.pivot.rotation
			if not check(human.alive and player.avatar==human,"camera remains on living player"):return
			var delta := after - before
			if not check(absf(delta.x) > 0.01 and absf(delta.y) > 0.01 and player.avatar == human, "lobby %d second %d pitch and yaw %s" % [turn + 1, second + 1, str(delta)]): return
			before = after
		await shot(caption + "-camera")
		if turn == 0:
			mode.target_profits = 2500
			mode.round_timer.start(0.25)
			var final := false
			for tick in 3200:
				if not is_instance_valid(mode): break
				if mode.current_phase == mode.PHASE.FINALWIN: final = true
				await frames(1)
			await frames(65)
			if not check(final and lobby.visible and not is_instance_valid(mode), "match target reached and auto returned"): return
		else:
			mode.return_to_lobby()
			await frames(75)
			check(lobby.visible, "second lobby cleanup")
