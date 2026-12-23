extends "modes.gd"
## Native collision survey of all 16-player opening waves, cycling the
## first participant through each legal marker. No network peers required.
const Spacing = preload("../mod/spawn_spacing.gd")

func run_matches():
	if not check(Network.is_host and Network.is_offline_lobby, "offline host"): return
	if not await choose_mode("ARENA"): return
	for row in lobby.level_picker_vbox.get_children():
		if not row.visible or row.select_button.disabled: continue
		var title: String = row.level_reference.name
		if not args.has("all") and not args.has(title.replace(" ", "")): continue
		await load_mode(row, "ARENA")
		if failed: return
		mode._on_bandit_join_button_pressed()
		await frames(6)
		mode._on_start_match_button_hold_pressed()
		await frames(9)
		mode._on_skip_button_hold_pressed()
		await frames(135)
		if not check(mode.current_phase == mode.PHASE.SETUP, "Arena setup"): return
		var pads: Array = mode.level.random_spawnpoints.get_children()
		var rows := []
		var waves := []
		for pad: Spawnpoint in pads: pad.occupancy_timer.stop()
		var best := 16
		var worst := 0
		var total := 0
		var reverse := 0
		var first: Array = preload("../mod/opening.gd").first(mode.level,pads) if args.has("preferred") else pads
		for i in first.size():
			seed(8192+i if args.has("preferred") else 128+i)
			var occupied: Array[Vector3] = []
			var sight := Spacing.Sightlines.new(mode.level)
			var picked := []
			var exposed := []
			for j in 16:
				var marker: Spawnpoint = first[i] if j == 0 else Spacing.choose(pads.duplicate(),occupied,occupied,true,sight)
				var foot := marker.global_position
				var id := pads.find(marker)
				picked.append(id)
				if sight.watchers(foot) > 0: exposed.append(id)
				if sight.visible_arrivals(marker) > 0: reverse += 1
				occupied.append(foot + Vector3.UP * 0.5)
				sight.arrivals.append(foot)
				sight.views.append(Transform3D(marker.global_basis, foot+Vector3.UP*1.45))
				if j == 0:
					var bearings := []
					for p in pads:
						if p != marker and sight.watchers(p.global_position) > 0: bearings.append(pads.find(p))
					rows.append([foot.x,foot.y,foot.z,marker.global_rotation.y,bearings])
			best = mini(best, exposed.size())
			worst = maxi(worst, exposed.size())
			total += exposed.size()
			waves.append([picked,exposed])
		var f := FileAccess.open(root.path_join(title+".json"),FileAccess.WRITE)
		f.store_string(JSON.stringify({"pads":rows,"waves":waves}))
		f.close()
		record("WAVES %s %d openings, visible %d/%d min %d max %d" % [title,first.size(),total,16*first.size(),best,worst])
		if title == "Train Heist":
			if not check(pads.size() == 48 and total == 0 and reverse == 0, "no watched or reciprocal train arrivals"): return
		mode.return_to_lobby()
		await frames(68)
		completed += 1
	check(completed > 0,"covered " + str(completed))
