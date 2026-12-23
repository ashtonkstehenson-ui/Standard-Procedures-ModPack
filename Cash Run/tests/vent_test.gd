extends Node
# Private, headless QA autoload. No movement RPCs after the optional start reset.
var report: FileAccess
var root := ""
var routes := ""
var failed := false
var mode
var lobby
var player: Player
var metres := 0.0

func frames(n: int):
	for count in n: await get_tree().process_frame

func ticks(n: int):
	for count in n: await get_tree().physics_frame

func record(s: String):
	print("PACKWALK ",s)
	report.store_line(s)
	report.flush()

func check(ok: bool,s: String) -> bool:
	record(("PASS " if ok else "FAIL ")+s)
	if not ok: failed = true
	return ok

func _ready():
	root = OS.get_environment("MP_RESULTS")
	routes = OS.get_environment("MP_ROUTES")
	if routes.is_empty(): routes = root.simplify_path().get_base_dir().path_join("missions")
	if root.is_empty() or not OS.get_user_data_dir().ends_with("SP Pack Lab") or DisplayServer.get_name()!="headless":
		get_tree().quit(2)
		return
	report = FileAccess.open(root.path_join("walk.txt"),FileAccess.WRITE)
	if report == null:
		get_tree().quit(2)
		return
	get_window().unfocusable = true
	AudioServer.set_bus_mute(0,true)
	await frames(128)
	if not check(Network.lobby_id==0,"no active lobby"):
		get_tree().quit(2)
		return
	Globals.main.new_player_popup.hide()
	Globals.main.get_node("boot_canvas").end(true)
	await frames(39)
	var host = Globals.main.main_menu.MenuTabContainer.get_tab_control(MainMenu.MENUTAB.HOST)
	host._on_start_offline_button_hold_pressed()
	await frames(60)
	lobby = Globals.main.lobby_menu
	if not check(Network.is_offline_lobby and Network.is_host and lobby.visible and Network.lobby_members==[Network.steam_id],"solo offline lobby"):
		get_tree().quit(1)
		return
	player = Globals.get_player_by_id(Network.steam_id)
	for row in lobby.gamemode_picker_vbox.get_children():
		if row.select_button.text=="CASH RUN": row.select_button.pressed.emit()
	await frames(5)
	var keys := OS.get_cmdline_user_args()
	if keys.is_empty():
		keys = PackedStringArray(["riverside","mountainside","cliffside","tutorial","cleanlevel3","headquarters",
			"tower","saloon","house","professional","trainheist","gas"])
	for key in keys:
		var selected = null
		for row in lobby.level_picker_vbox.get_children():
			if row.level_reference.get_meta("map_pack_id","")==key:
				selected = row
				break
		if not check(selected!=null,"registered "+key): continue
		mode = null
		metres = 0.0
		var ok: bool = await test(selected,key)
		release_controls()
		check(ok,"vent traversals "+key+" %.2f m" % metres)
		if is_instance_valid(mode):
			record("PAYOUT %s bandits=%s police=%s" % [key,mode.profit_logger.get_total_bandit_profits(),mode.profit_logger.get_total_police_profits()])
			mode.return_to_lobby()
			await frames(65)
		if not check(lobby.visible and get_tree().get_nodes_in_group("cash_run_bag").is_empty(),"lobby cleanup "+key):
			break
	if Network.is_offline_lobby:
		Network.leave_lobby()
		await frames(80)
	check(not Network.is_host and not Network.is_offline_lobby,"offline session closed")
	record("RESULT fail" if failed else "RESULT complete")
	report.close()
	get_tree().quit(1 if failed else 0)

func test(row,key: String) -> bool:
	record("BEGIN "+key)
	if not check(row.visible and not row.select_button.disabled,"selectable "+key): return false
	row.select_button.pressed.emit()
	await frames(3)
	if not check(lobby.selected_level==row.level_reference and lobby.selected_gamemode.name=="CASH RUN","picked "+key): return false
	lobby._on_start_button_hold_pressed()
	for i in 1200:
		if is_instance_valid(Globals.gamemode): break
		await frames(1)
	mode = Globals.gamemode
	await frames(60)
	if not check(is_instance_valid(mode) and mode.home!=null and mode.extraction!=null and mode.level.map.map_id==key,"matching "+key): return false
	mode._on_bandit_join_button_pressed()
	await frames(3)
	mode._on_start_match_button_hold_pressed()
	await frames(7)
	mode._on_skip_button_hold_pressed()
	await frames(90)
	if not check(mode.current_phase==mode.PHASE.SETUP and is_instance_valid(mode.bag),"setup "+key): return false
	mode._on_skip_button_hold_pressed()
	await frames(85)
	var h: Human = Globals.get_human_by_id(Network.steam_id)
	if not check(mode.current_phase==mode.PHASE.INGAME and is_instance_valid(h) and h.authority and h==player.avatar,"live "+key): return false
	var bag: Item = mode.bag
	if not check(is_instance_valid(bag) and mode.inside(mode.home,bag.global_position) and bag.get("cash")==2500 and not bag.can_stow and not bag.has_method("RPC_extract_cash"),"guarded sealed bag "+key): return false

	mode.round_timer.start(2600.0) # lab only, long two-way traversal session
	var data=JSON.parse_string(FileAccess.get_file_as_string(routes.path_join(key+".json")))
	# Train car doors start closed. Open only those explicitly listed for this walk.
	if data.has("open_first"):
		var mechanisms = mode.level.map.get_node_or_null("Mechanisms")
		if not check(is_instance_valid(mechanisms),"mechanisms "+key): return false
		for id in data.open_first:
			if not check(mechanisms.tracks.has(str(int(id))),"door "+str(int(id))): return false
			mechanisms.pose(int(id),1.0,0.0)
		await ticks(4)
	var ok:=true
	var filter:=OS.get_environment("VENT_PATH")
	for name in data.tests:
		if filter!="" and not name in filter.split(","):continue
		var route=data.tests[name].duplicate()

		for rev in 2:
			var label=key+" "+name+(" forward" if rev==0 else " reverse")
			if rev==1:
				if OS.get_environment("ONE_WAY")=="1":break
				route.reverse()
			release_controls()
			var p0=point(route[0])
			h.RPC_teleport_to(Network.steam_id,p0+Vector3.UP*0.83,Vector3.ZERO)
			Input.action_press("crouch")
			await ticks(70)
			var valid:bool=h.alive and not h.is_ragdoll and h.is_grounded and h.current_state==1 and h.hips.global_position.distance_to(p0+Vector3.UP*.68)<.62
			record("START "+label+" at "+str(h.hips.global_position)+" floor "+str(p0)+" state="+str(h.current_state))
			if valid:
				for j in range(1,route.size()):
					var end:bool=j==route.size()-1
					if not await leg(h,point(route[j]),.23 if not end else .28,j):
						valid=false
						break
			if not check(valid,label):ok=false
			if not h.alive: return false
	return ok

func point(p: Array) -> Vector3:
	return Vector3(p[0],p[1],p[2])

func release_controls():
	Input.action_release("crouch")
	Input.action_release("forward")
	if is_instance_valid(player): player.input_mouse_motion = Vector2.ZERO

func leg(h: Human,target: Vector3,radius: float,index: int) -> bool:
	var start := h.hips.global_position
	var previous := start
	var best := INF
	var stall := 0
	var limit := ceili((6.0+start.distance_to(target))*100)
	for frame in limit:
		if mode.current_phase==mode.PHASE.WIN: return mode.state==mode.State.CAPTURED
		if not is_instance_valid(h) or not h.alive or h!=player.avatar:
			record("LOST avatar")
			return false
		var pos := h.hips.global_position
		var offset := target-pos
		var horizontal := Vector2(offset.x,offset.z).length()
		var vertical := absf(offset.y+0.68)
		metres += Vector2(previous.x-pos.x,previous.z-pos.z).length()
		previous = pos
		if horizontal<=radius and vertical<=0.38 and h.current_state==1 and h.is_grounded and not h.is_ragdoll:
			record("HIT %d goal=%s hips=%s frames=%d" % [index,target,pos,frame])
			return true
		if horizontal+vertical<best-0.07:
			best = horizontal+vertical
			stall = 0
		stall += 1
		if stall>115 or h.is_ragdoll or frame==limit-1 or pos.y<minf(start.y,target.y)-2.0:
			record("BLOCKED %d goal=%s hips=%s frames=%d state=%s grounded=%s contacts=%s" % [index,target,pos,frame,h.current_state,h.is_grounded,contacts(h)])
			return false
		var turn := angle_difference(h.pivot.global_rotation.y,atan2(offset.x,offset.z))
		player.input_mouse_motion = Vector2(-120.0*clampf(turn,-0.06,0.06),0.0)
		if absf(turn)<0.20:
			Input.action_press("forward")
		else:
			Input.action_release("forward")
		await get_tree().physics_frame
	return false

func contacts(h: Human) -> String:
	var hits := {}
	for probe in [h.waist_shapecast,h.forward_shapecast,h.ground_shapecast]:
		if probe.is_colliding():
			var body = probe.get_collider(0)
			if is_instance_valid(body):
				hits[str(probe.name)] = "%s at %s" % [body.get_path(),probe.get_collision_point(0)]
	return str(hits)
