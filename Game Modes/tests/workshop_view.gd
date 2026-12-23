extends "modes.gd"

func run_matches():
	if not visual or not await choose_mode("CASH RUN"): return
	await shot("picker")
	for row in lobby.level_picker_vbox.get_children():
		var title: String = row.level_reference.name
		if title not in MAPS.slice(9): continue
		var slug: String = row.level_reference.get_meta("map_pack_id","")
		if args.size() and not args.has(slug) and not args.has("all"): continue
		await load_mode(row,"CASH RUN")
		if failed: return
		var map = mode.level.map
		var view := SubViewport.new()
		view.size = Vector2i(600,600)
		view.msaa_3d = Viewport.MSAA_2X
		view.world_3d = map.get_world_3d()
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		map.add_child(view)
		var cam := Camera3D.new()
		view.add_child(cam)
		cam.current = true
		cam.fov = 72
		var cfg = JSON.parse_string(FileAccess.get_file_as_string(map.content.path_join("mission.json")))
		var angles := [[cfg.camera,cfg.look_at]]
		var custom := {
			"tower":[[23,26,-42],[-8,31,-6]],
			"gas":[[18,48,10],[-10,40,0]],
			"house":[[4,66,-4],[-2,60,-35]],
			"saloon":[[6.4,6.8,14],[8,2,-21]],
			"professional":[[238,62,-53],[210,53,-18]],
			"trainheist":[[-3,7,15],[-33,2,9]],
		}
		angles.append(custom[slug])
		angles.append([cfg.exit,cfg.approach])
		for i in angles.size():
			var loc: Vector3 = map.vec(angles[i][0])
			cam.global_position = loc+Vector3.UP*1.65 if i==2 else loc
			cam.look_at(map.vec(angles[i][1]))
			view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
			await frames(8)
			await RenderingServer.frame_post_draw
			var img := view.get_texture().get_image()
			img.resize(360,360,Image.INTERPOLATE_LANCZOS)
			img.save_png(root.path_join(slug+str(i)+".png"))
		view.queue_free()
		record("SHOT "+slug)
		mode.return_to_lobby()
		await frames(60)
		completed+=1
	check(completed>0,"rendered previews")

