extends "spacing_rules.gd"
## Both teams under a live spawn camp, including bases with no legal extra pads.
func run_matches():
	if not check(Network.is_host and Network.is_offline_lobby and Network.lobby_members == [Network.steam_id],"isolated"): return
	if not await choose_mode("FREEPLAY"): return
	for row in lobby.level_picker_vbox.get_children():
		if not row.visible or row.select_button.disabled: continue
		var title: String = row.level_reference.name
		if args.size() and not args.has("all") and not args.has(title.replace(" ", "")): continue
		await load_mode(row, "FREEPLAY")
		if failed: return
		mode._on_bandit_join_button_pressed()
		await frames(6)
		mode._on_start_match_button_hold_pressed()
		await frames(9)
		mode._on_skip_button_hold_pressed()
		await frames(160)
		if not check(mode.current_phase == mode.PHASE.INGAME,"live"): return
		for team in [mode.TEAM.BANDIT, mode.TEAM.POLICE]:
			await challenge(title, team)
			if failed: return
		mode.return_to_lobby()
		await frames(72)
		if not check(lobby.visible,"lobby"): return
		completed += 1
	check(completed > 0,"completed %d camped bases" % (completed*2))
