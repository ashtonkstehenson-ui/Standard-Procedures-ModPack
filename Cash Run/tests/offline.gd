extends Node

# This second autoload is only for the developer's isolated game copy.
var mode
var human: Human
var trace: FileAccess
var output: String
var failed := false

func frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

func check(ok: bool, what: String) -> bool:
	var line := ("PASS " if ok else "FAIL ") + what
	trace.store_line(line)
	trace.flush()
	print("QA ", line)
	if not ok:
		failed = true
		get_tree().quit(1)
	return ok

func shot(tag: String) -> void:
	if DisplayServer.get_name() != "headless":
		get_viewport().get_texture().get_image().save_png(output.path_join(tag + ".png"))

func picker_button(list: VBoxContainer, caption: String, index: int) -> Button:
	var scroll := list.get_parent() as ScrollContainer
	for row in list.get_children():
		var button: Button = row.select_button
		if button.text != caption:
			continue
		if not check(row.get_index() == index and button.is_visible_in_tree() and not button.disabled and scroll.get_global_rect().encloses(button.get_global_rect().grow(-3.0)), caption + " in view at row " + str(index + 1)):
			return null
		return button
	check(false, "missing picker button " + caption)
	return null

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or not OS.get_user_data_dir().ends_with("SP CashRun Lab"):
		get_tree().quit(2)
		return
	get_window().unfocusable = true
	output = OS.get_executable_path().get_base_dir()
	trace = FileAccess.open(output.path_join("trace.txt"), FileAccess.WRITE)
	var guard := args[1] == "guard"
	await frames(125)
	var host = Globals.main.main_menu.MenuTabContainer.get_tab_control(MainMenu.MENUTAB.HOST)
	if not check(host.modded_checkbutton.button_pressed and host.hidden_checkbutton.button_pressed, "private mod host defaults"):
		return
	Globals.main.new_player_popup.hide()
	Globals.main.get_node("boot_canvas").end(true)
	await frames(35)
	var combined := has_node("/root/BankRaid")
	var main_tab: Control = Globals.main.main_menu.MenuTabContainer.get_tab_control(MainMenu.MENUTAB.MAIN)
	var title := main_tab.get_node_or_null("CashRunTitle") as Label
	var host_button := main_tab.get_node("VBoxContainer/host_lobby_button") as Button
	shot("menu")
	if not check(title != null and title.is_visible_in_tree() and "CASH RUN" in title.text and ("SPERM BANK" in title.text) == combined, "main menu mod title"): return
	if not check(title.mouse_filter == Control.MOUSE_FILTER_IGNORE and main_tab.get_global_rect().encloses(title.get_global_rect()) and not title.get_global_rect().intersects(host_button.get_global_rect()), "title clear of HOST"): return
	host._on_start_offline_button_hold_pressed()
	await frames(55)
	var lobby = Globals.main.lobby_menu
	if not check(Network.is_offline_lobby and Network.is_host and lobby.visible, "offline lobby"):
		return
	shot("picker")
	if not check(not title.is_visible_in_tree(), "menu title hidden in lobby"): return
	var cash_button := picker_button(lobby.gamemode_picker_vbox, "CASH RUN", 0)
	if not cash_button: return
	if combined and not picker_button(lobby.gamemode_picker_vbox, "BANK RAID", 1): return
	cash_button.pressed.emit()
	await frames(3)
	if not check(lobby.selected_gamemode != null and lobby.selected_gamemode.name == "CASH RUN" and Globals.gamemode_references.back() == lobby.selected_gamemode, "picker selection and original mode index"):
		return
	var expected_version := "1.0.7-bankcash2" if combined else "1.0.7-cashrun2"
	if not check(ProjectSettings.get_setting("application/config/version") == expected_version, "lobby version " + expected_version): return
	if combined and not picker_button(lobby.level_picker_vbox, "Sperm Bank", 0): return
	var playable := []
	for row in lobby.level_picker_vbox.get_children():
		if row.visible and not row.select_button.disabled:
			playable.append(row.level_reference.name)
			if row.level_reference.name == args[0]:
				row.select_button.pressed.emit()
	if not check("Street" in playable and "Firm" in playable and ("Sperm Bank" in playable) == combined, "playable maps " + str(playable)): return
	await frames(4)
	if not check(lobby.selected_level != null and lobby.selected_level.name == args[0] and lobby.target_profits_spinbox.value == 7500, "map and match target"):
		return
	shot("lobby")
	var cache = load(lobby.selected_level.level_path)
	lobby._on_start_button_hold_pressed()
	for i in 1200:
		if is_instance_valid(Globals.gamemode):
			break
		await frames(1)
	mode = Globals.gamemode
	await frames(75)
	if not check(is_instance_valid(mode) and mode.has_method("can_take") and mode.home != null and mode.extraction != null, "native depots on " + args[0]):
		return
	if args[0] == "Sperm Bank" and not check_bank(): return
	shot("teams")
	if guard:
		mode._on_police_join_button_pressed()
	else:
		mode._on_bandit_join_button_pressed()
	await frames(2)
	await start_round()
	if failed: return
	shot("live")
	var bag = mode.bag
	if not check(mode.inside(mode.home,bag.global_position) and not bag.can_stow and not bag.has_method("RPC_extract_cash") and not bag.has_method("RPC_deposit_cash") and not bag.has_method("RPC_update_cash"), "sealed at spawn"):
		return
	if not check(not mode.inside(mode.extraction,bag.global_position) and not mode.inside(mode.home, mode.extraction.global_position), "separate objectives"):
		return
	human.RPC_disarm(Network.steam_id)
	await frames(12)
	var spot: Vector3 = mode.home.global_position + Vector3(0, -0.7, -1.25)
	human.RPC_teleport_to(Network.steam_id, spot, Vector3.ZERO)
	await frames(65)
	shot("approach")
	bag.RPC_authenticate_grab(-999, human.armR_manager.get_path())
	if not check(not bag.is_attached, "wrong sender rejected"): return
	bag.interaction_point.interacted_with.emit(human, false)
	await frames(35)
	if not check(is_instance_valid(bag) and bag.is_attached and bag.anchor_master.attached_item == bag, "native pickup"):
		return
	bag.do_primary_action.emit(human.armR_manager, human.armL_manager)
	bag.mount_item.emit(human.armR_manager, human.armL_manager)
	bag.cash = 0
	await frames(18)
	if not check(bag.cash == 2500, "cash is immutable"): return
	if not check(is_zero_approx(bag.bag_mesh.get("blend_shapes/opened_zipper")) and not bag.get_node("duffel_bag/duffle_bag/Skeleton3D/cash_label").visible, "primary and offhand cannot open bag"): return
	shot("held")
	var other_arm := human.armL_manager if bag.anchor_master == human.armR_manager else human.armR_manager
	Network.send(0, bag, "RPC_reattach", [other_arm.hand.get_path(), other_arm.get_path()])
	await frames(18)
	if not check(bag.is_attached and bag.anchor_master == other_arm, "switch hands while carrying"): return
	if guard:
		await defend(bag)
	else:
		await attack(bag)
	if failed: return
	await frames(45)
	if not check(mode.current_phase == mode.PHASE.WIN, "round end"): return
	mode._finish(guard, "duplicate")
	var cops: int = mode.profit_logger.get_total_police_profits()
	var robbers: int = mode.profit_logger.get_total_bandit_profits()
	if not check(cops == (2500 if guard else 0) and robbers == (0 if guard else 2500), "single payout, SMOG %d / Zelenomash %d" % [cops, robbers]): return
	await frames(265)
	shot("result")
	for i in 1800:
		if mode.current_phase == mode.PHASE.WAITINGROOM: break
		await frames(1)
	if not check(mode.current_round == 2 and mode.current_phase == mode.PHASE.WAITINGROOM, "round reset"): return
	await frames(85)
	await start_round()
	if failed: return
	if not check(get_tree().get_nodes_in_group("cash_run_bag").size() == 1 and mode.inside(mode.home, mode.bag.global_position), "one fresh bag"): return
	if not guard:
		human.RPC_kill(Network.steam_id)
		await frames(40)
		if not check(mode.current_phase == mode.PHASE.WIN and mode.profit_logger.get_total_police_profits() == 2500, "last attacker eliminated"): return
	mode.return_to_lobby()
	await frames(60)
	if not check(lobby.visible and get_tree().get_nodes_in_group("cash_run_bag").is_empty(), "return to lobby and cleanup"): return
	Network.leave_lobby()
	await frames(100)
	check(not Network.is_host and not Globals.main.in_lobby, "offline session complete")
	trace.close()
	Globals.main.main_menu._on_quit_button_pressed()

func check_bank() -> bool:
	var level: Level = mode.level
	var street: Vector3 = level.map.get_meta("bank_exit")
	if not check(level.duffel_depot.global_position.is_equal_approx(street), "return depot at street level"): return false
	for side in [level.bandit_spawnpoints, level.police_spawnpoints]:
		var zone = mode.home if side == level.police_spawnpoints else mode.extraction
		if not check(side.get_child_count() == 8, "eight spawns in " + side.name): return false
		for point in side.get_children():
			if not check(mode.inside(zone, point.global_position), "spawn inside depot " + point.name): return false
		var count := 0
		for wall in get_tree().get_nodes_in_group("setupbarrier"):
			var delta: Vector3 = (wall.global_position - zone.global_position).abs()
			if absf(delta.y - 0.55) < 0.01 and is_equal_approx(delta.x + delta.z, 2.5):
				count += 1
		if not check(count == 4, "four setup walls in " + side.name): return false
	return true

func start_round() -> void:
	mode._on_start_match_button_hold_pressed()
	await frames(6)
	mode._on_skip_button_hold_pressed()
	await frames(110)
	if not check(mode.current_phase == mode.PHASE.SETUP and is_instance_valid(mode.bag), "setup bag"): return
	shot("setup")
	mode._on_skip_button_hold_pressed()
	await frames(90)
	human = Globals.get_human_by_id(Network.steam_id)
	check(mode.current_phase == mode.PHASE.INGAME and is_instance_valid(human), "live round")

func defend(bag: Item) -> void:
	human.RPC_teleport_to(Network.steam_id, mode.home.global_position, Vector3.ZERO)
	await frames(50)
	if not check(is_instance_valid(bag) and bag.is_attached and mode.state == mode.State.RELOCATING, "inside relocation"): return
	human.RPC_teleport_to(Network.steam_id,mode.home.global_position + Vector3(3,0,0),Vector3.ZERO)
	await frames(30)
	if not check(not is_instance_valid(bag) and mode.inside(mode.home,mode.bag.global_position) and human.armR_manager.attached_item == null and human.armL_manager.attached_item == null, "boundary releases and returns"): return
	var loose = mode.bag
	loose.global_position = mode.extraction.global_position
	await frames(12)
	if not check(not is_instance_valid(loose) and not mode.game_ended, "loose bag cannot escape or score"): return
	# Simulate Item's interrupted detach when a carrier vanishes before
	# the hand joint is freed. This does not require another Steam account.
	var orphan = mode.bag
	orphan.pin = Generic6DOFJoint3D.new()
	orphan.add_child(orphan.pin)
	await frames(48)
	if not check(not is_instance_valid(orphan) and is_instance_valid(mode.bag), "orphan hand joint recovered"): return
	mode.round_timer.start(0.2)

func attack(bag: Item) -> void:
	mode._on_team_defeated(mode.TEAM.POLICE)
	if not check(not mode.game_ended, "empty SMOG roster does not end solo practice"): return
	var drop_spot := find_floor()
	if not check(drop_spot.is_finite(), "valid drop location outside guard zone"): return
	human.RPC_teleport_to(Network.steam_id, drop_spot, Vector3.ZERO)
	await frames(3)
	if not check(bag.is_attached and not mode.inside(mode.home, bag.global_position), "raid leaves home"): return
	Network.send(0, bag, "RPC_detach")
	await frames(8)
	if not check(mode.state == mode.State.DROPPED and not mode.game_ended, "drop outside"): return
	if not check(bag.axis_lock_linear_x and bag.axis_lock_linear_z, "no sliding after drop"): return
	await frames(35)
	bag.interaction_point.interacted_with.emit(human, false)
	await frames(30)
	if not check(bag.is_attached and not bag.axis_lock_linear_x, "attacker recovers drop"): return
	Network.send(0, bag, "RPC_detach")
	await frames(8)
	bag.global_position = mode.extraction.global_position
	await frames(3)
	if not check(not mode.game_ended, "throw does not win"): return
	await frames(24)
	bag = mode.bag
	human.RPC_teleport_to(Network.steam_id, mode.home.global_position + Vector3(0,-0.7,-1.25), Vector3.ZERO)
	await frames(55)
	bag.interaction_point.interacted_with.emit(human, false)
	await frames(32)
	if not check(bag.is_attached, "recovery"): return
	human.RPC_teleport_to(Network.steam_id,mode.extraction.global_position,Vector3.ZERO)

# Pick open ground instead of teleporting a ragdoll into the wall of a depot.
func find_floor() -> Vector3:
	var space := human.get_world_3d().direct_space_state
	for dist in [4.5, 6.0, 9.0, 12.0]:
		for angle in 16:
			var point: Vector3 = mode.home.global_position + Vector3.FORWARD.rotated(Vector3.UP, TAU * angle / 16) * dist
			var clear := true
			for edge in [Vector3.ZERO, Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
				var top: Vector3 = point + edge * 0.65 + Vector3.UP
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 2.5, 1))
				if hit.is_empty() or absf(hit.position.y - point.y + 1.0) > 0.25:
					clear = false
					break
			if clear:
				return point + Vector3.DOWN * 0.45
	return Vector3.INF
