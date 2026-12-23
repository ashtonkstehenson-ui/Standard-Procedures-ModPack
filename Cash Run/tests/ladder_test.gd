extends Node
var report: FileAccess
var root := ""
var visual := false
var failed := false
var mode
var lobby
func frames(n:int):
	for count in n: await get_tree().process_frame
func record(s:String):
	print("PACKQA ",s)
	report.store_line(s)
	report.flush()
func check(ok:bool,s:String)->bool:
	record(("PASS " if ok else "FAIL ")+s)
	if not ok:
		failed = true
	return ok
func shot(tag:String):
	if not visual: return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(root.path_join(tag+".png"))
func _ready():
	if not OS.get_user_data_dir().ends_with("SP Pack Lab"):
		get_tree().quit(2)
		return
	visual = DisplayServer.get_name() != "headless"
	get_window().unfocusable = true
	AudioServer.set_bus_mute(0,true)
	root=OS.get_environment("MP_RESULTS")
	if root.is_empty():
		get_tree().quit(2)
		return
	report=FileAccess.open(root.path_join("walk.txt"),FileAccess.WRITE)
	await frames(128)
	if not check(Network.lobby_id==0,"no active lobby"):
		get_tree().quit(2)
		return
	Globals.main.new_player_popup.hide()
	Globals.main.get_node("boot_canvas").end(true)
	await frames(39)
	await shot("menu")
	var host=Globals.main.main_menu.MenuTabContainer.get_tab_control(MainMenu.MENUTAB.HOST)
	check(host.hidden_checkbutton.button_pressed and host.modded_checkbutton.button_pressed,"private defaults")
	host._on_start_offline_button_hold_pressed()
	await frames(60)
	lobby=Globals.main.lobby_menu
	if not check(Network.is_offline_lobby and Network.is_host and lobby.visible,"native offline lobby"):
		get_tree().quit(1)
		return
	for row in lobby.gamemode_picker_vbox.get_children():
		if row.select_button.text=="CASH RUN": row.select_button.pressed.emit()
	await frames(5)
	await shot("picker")
	var all=[]
	for row in lobby.level_picker_vbox.get_children():
		if row.level_reference.has_meta("map_pack_id"):
			all.append(row)
	record("OFFERS "+str(all.size()))
	var filt:=OS.get_cmdline_user_args()
	for row in all:
		var key:String=row.level_reference.get_meta("map_pack_id")
		if not filt.is_empty() and not filt.has(key):continue
		await test(row,key)

	if Network.is_offline_lobby:
		Network.leave_lobby()
		await frames(40)
	record("RESULT fail" if failed else "RESULT complete")
	report.close()
	get_tree().quit(1 if failed else 0)
func test(row,key:String):
	record("BEGIN "+key)
	if not check(row.visible and not row.select_button.disabled, "selectable "+key):return
	row.select_button.pressed.emit()
	await frames(3)
	if not check(lobby.selected_level==row.level_reference and lobby.selected_gamemode.name=="CASH RUN","picked "+key):return
	lobby._on_start_button_hold_pressed()
	for i in 1200:
		if is_instance_valid(Globals.gamemode):break
		await frames(1)
	mode=Globals.gamemode
	await frames(60)
	if not check(is_instance_valid(mode) and mode.home!=null and mode.extraction!=null and mode.level.map.map_id==key,"matching "+key):return
	var level=mode.level
	check(level.bandit_spawnpoints.get_child_count()==8 and level.police_spawnpoints.get_child_count()==8,"16 spawns")
	var look=level.level_camera_base
	if visual and OS.get_environment("WITH_CAMERA")=="1":
		var cam:=Camera3D.new()
		level.add_child(cam)
		cam.global_transform=look.global_transform
		cam.current=true
		for layer in get_tree().root.find_children("*","CanvasLayer",true,false):
			if layer.visible:layer.set_meta("show_again",true);layer.visible=false
		await frames(5)
		await shot(key+"-overview")
		cam.current=false
		cam.queue_free()
		for layer in get_tree().root.find_children("*","CanvasLayer",true,false):
			if layer.has_meta("show_again"):
				layer.visible=true
				layer.remove_meta("show_again")
	mode._on_bandit_join_button_pressed()
	await frames(3)
	mode._on_start_match_button_hold_pressed()
	await frames(7)
	mode._on_skip_button_hold_pressed()
	await frames(90)
	if not check(mode.current_phase==mode.PHASE.SETUP and is_instance_valid(mode.bag),"setup "+key):return
	mode._on_skip_button_hold_pressed()
	await frames(85)
	var human=Globals.get_human_by_id(Network.steam_id)
	if not check(mode.current_phase==mode.PHASE.INGAME and is_instance_valid(human),"live "+key):return
	var bag=mode.bag
	check(mode.inside(mode.home,bag.global_position) and bag.cash==2500 and not bag.can_stow,"guarded sealed bag "+key)
	record("POSITION "+str(human.hips.global_position)+" / goal "+str(level.duffel_depot.global_position))
	if visual:
		var c=get_viewport().get_camera_3d()
		if c:record("CAMERA "+str(c.get_path())+" "+str(c.global_position))
	await shot(key+"-live")
	# Repeating a long tower shaft in both directions can outlast the normal round.
	mode.round_timer.start(2600.0)
	await traversal(human,level,key)
	mode.return_to_lobby()
	await frames(42)
	check(lobby.visible and get_tree().get_nodes_in_group("cash_run_bag").is_empty(),"lobby cleanup "+key)

var landed:=false
func mark_landing(_h,ok:bool):
	landed=ok
func climbed(_id,ok:bool):
	landed=ok
func check_avatar(h, key, id) -> bool:
	if is_instance_valid(h) and h.alive and mode.current_phase == mode.PHASE.INGAME:
		return true
	return check(false, "live avatar " + str(key) + " ladder " + str(id))

func traversal(h,level,key):
	var climbs=level.map.get_node_or_null("Ladders")
	if climbs==null or climbs.routes.is_empty():return
	climbs.finished.connect(climbed)
	var filter:=OS.get_environment("VENT_PATH")
	for fn in climbs.routes:
		if filter!="" and not str(fn.id) in filter.split(","):continue
		var vent:bool=fn.id>=6800 or fn.id in [758,3876]
		for up in [true,false]:
			if not check_avatar(h, key, fn.id):return
			var way:="up" if up else "down"
			var source:Vector3=fn.bottom if up else fn.top
			var target:Vector3=fn.top if up else fn.bottom
			if vent:Input.action_press("crouch")
			else:Input.action_release("crouch")
			if up or h.hips.global_position.distance_to(source+Vector3.UP*.75)>.65:
				h.RPC_teleport_to(Network.steam_id,source+Vector3.UP*(0.825 if vent else 1.15),Vector3.ZERO)
				await frames(96)
				# Repositioning all bones can leave the player crawling on
				# the floor. Use the normal get-up input before trying a rung.
				if not vent and h.current_state==Human.STATE.CRAWLING:
					record("Get up after repositioning at "+str(fn.id))
					Input.action_press("crouch")
					await frames(65)
					Input.action_release("crouch")
					await frames(45)
			if not check(h.alive and h.is_grounded and not h.is_ragdoll,
					"ready to climb "+str(fn.id)+" "+way):return
			landed=false
			var before:Vector3=h.hips.global_position
			if fn.has("lid"):
				var mechanisms=level.map.get_node_or_null("Mechanisms")
				if not check(is_instance_valid(mechanisms),"lid controller "+str(fn.id)):return
				var lid:=int(fn.lid)
				mechanisms.pose(lid,0.0,0.0)
				await frames(4)
				if not check(not climbs.try_climb(h),"locked mount "+str(fn.id)+" "+way):return
				mechanisms.pose(lid,1.0,0.0)
				await frames(4)
				if not check(mechanisms.lid_open(lid),"open lid "+str(lid)+" "+way):return
			var grabbed:bool=climbs.try_climb(h)
			var actual:int=climbs.current_id
			for n in 1800:
				if not is_instance_valid(climbs.climber):break
				await frames(1)
			await frames(52)
			if not check_avatar(h, key, fn.id):return
			var ok:bool=grabbed and actual==fn.id and landed and h.alive and not h.is_ragdoll and h.is_grounded and h.hips.global_position.distance_to(target+Vector3.UP*.80)<.88
			check(ok,"%s %d %s got=%d from=%s end=%s want=%s grounded=%s state=%d" % [key,fn.id,way,actual,before,h.hips.global_position,target,h.is_grounded,h.current_state])
	Input.action_release("crouch")
