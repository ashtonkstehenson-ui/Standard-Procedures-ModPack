extends Node
## Lab-only offline probe. With no filters this starts eight matches.
## Pass -- spermbank for both bank modes or -- bankraid for just the raid.
const BANNER := "CASH RUN   /   4 MODES   /   13 MAPS   /   DOUBLE STITCH   /   FIELD KIT"
const MARKERS := {"mountainside":57,"riverside":30,"cliffside":10,"headquarters":9,"tutorial":8,"cleanlevel3":2,"tower":90,"house":8,"professional":22,"trainheist":6,"gas":34,"saloon":24}
var report: FileAccess
var root := ""
var visual := false
var failed := false
var mode
var lobby
var completed := 0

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
	report=FileAccess.open(root.path_join("probe.txt"),FileAccess.WRITE)
	if report == null:
		get_tree().quit(2)
		return
	await frames(128)
	if not check(Network.lobby_id==0,"no active lobby"):
		get_tree().quit(2)
		return
	Globals.main.new_player_popup.hide()
	Globals.main.get_node("boot_canvas").end(true)
	await frames(39)
	await shot("menu")
	var tabs=Globals.main.main_menu.MenuTabContainer
	var title=tabs.get_tab_control(MainMenu.MENUTAB.MAIN).get_node_or_null("CashRunTitle")
	if title: record("BANNER "+str(title.text))
	check(title!=null and title.is_visible_in_tree() and title.text==BANNER,"visible banner "+BANNER)
	var host=tabs.get_tab_control(MainMenu.MENUTAB.HOST)
	check(host.hidden_checkbutton.button_pressed and host.modded_checkbutton.button_pressed,"private defaults")
	if OS.get_environment("DS_SILLY")=="1":
		for i in 2:
			SaveSystem.pref_top_types[i]=[56,41][i]
			SaveSystem.pref_pants_types[i]=[23,11][i]
			SaveSystem.pref_accessory_types[i]=[12,29][i]
			SaveSystem.pref_top_pattern1_indices[i]=0
			SaveSystem.pref_pants_pattern1_indices[i]=0
			SaveSystem.pref_accessory_pattern1_indices[i]=0
	host._on_start_offline_button_hold_pressed()
	await frames(60)
	lobby=Globals.main.lobby_menu
	if not check(Network.is_offline_lobby and Network.is_host and lobby.visible,"native offline lobby"):
		get_tree().quit(1)
		return
	await run_matches()
	if Network.is_offline_lobby:
		Network.leave_lobby()
		await frames(40)
	record("RESULT fail" if failed else "RESULT complete")
	report.close()
	get_tree().quit(1 if failed else 0)

func choose_mode(caption:String)->bool:
	var found=[]
	for row in lobby.gamemode_picker_vbox.get_children():
		if row.select_button.text==caption:
			found.append(row)
	if not check(found.size()==1 and not found[0].select_button.disabled,"unique mode "+caption):
		return false
	found[0].select_button.pressed.emit()
	await frames(5)
	return check(lobby.selected_gamemode!=null and lobby.selected_gamemode.name==caption,"mode "+caption)

func run_matches():
	if not await choose_mode("CASH RUN"): return
	await shot("picker")
	var offers={}
	for row in lobby.level_picker_vbox.get_children():
		var ref=row.level_reference
		var key:String="spermbank" if ref.name=="Sperm Bank" else str(ref.get_meta("map_pack_id",""))
		if key.is_empty(): continue
		if not check(not offers.has(key) and (key=="spermbank" or MARKERS.has(key)) and row.visible and not row.select_button.disabled,"unique selectable "+key):
			return
		offers[key]=row
	record("OFFERS "+str(offers.size()))
	if not check(offers.size()==13 and offers.has("spermbank"),"13 Cash Run maps"):return
	var filt:=OS.get_cmdline_user_args()
	if filt.has("bank") or filt.has("sperm_bank"): filt.append("spermbank")
	for key in offers:
		if not filt.is_empty() and not filt.has(key):continue
		await test(offers[key],key)
		if failed:return
	if filt.is_empty() or filt.has("spermbank") or filt.has("bankraid"):
		if not await choose_mode("BANK RAID"):return
		await shot("raid-picker")
		await test(offers["spermbank"],"bankraid")
	check(completed==14 if filt.is_empty() else completed>0,"completed matches "+str(completed))

func valid_cases()->bool:
	if mode.cases.size()!=2 or get_tree().get_nodes_in_group("bank_case").size()!=2:return false
	for n in 2:
		var item=mode.cases[n]
		if not is_instance_valid(item) or not item.is_in_group("bank_case"):return false
		if item.inventory_name!=["Specimen A","Specimen B"][n]: return false
		if item.global_position.distance_to(mode.homes[n])>1.5:return false
	return true

func test(row,key:String):
	record("BEGIN "+key)
	var raid:=key=="bankraid"
	var bank:=raid or key=="spermbank"
	var caption:="BANK RAID" if raid else "CASH RUN"
	if not check(Network.is_host and Network.is_offline_lobby and row.visible and not row.select_button.disabled, "selectable "+key):return
	row.select_button.pressed.emit()
	await frames(3)
	if not check(lobby.selected_level==row.level_reference and lobby.selected_gamemode.name==caption,"picked "+key):return
	lobby._on_start_button_hold_pressed()
	for i in 1200:
		if is_instance_valid(Globals.gamemode):break
		await frames(1)
	mode=Globals.gamemode
	await frames(60)
	if not check(is_instance_valid(mode) and mode.level.level_reference.name==row.level_reference.name,"matching "+key):return
	var level=mode.level
	if bank:
		if not check(level.map.has_meta("bank_cases") and level.map.has_meta("bank_exit") and level.map.has_node("BankCollision"),"bank scene "+key):return
		var street:Vector3=level.map.get_meta("bank_exit")
		if raid:
			if not check(mode.has_method("can_take_case") and not mode.test_layout and mode.homes==level.map.get_meta("bank_cases") and mode.extraction.is_equal_approx(street),"original Bank Raid objectives"):return
			check(level.duffel_depot.global_position.distance_to(street)>10.0,"freeway spawn for raid")
		else:
			check(level.duffel_depot.global_position.is_equal_approx(street),"street extraction for Cash Run")
	else:
		if not check(level.map.map_id==key,"map id "+key):return
	if not raid and not check(mode.has_method("inside") and mode.home!=null and mode.extraction!=null,"Cash Run zones "+key):return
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
	if not check(mode.current_phase==mode.PHASE.SETUP and (valid_cases() if raid else is_instance_valid(mode.bag)),"setup "+key):return
	var kit=get_node_or_null("/root/FieldKit")
	if not check(kit!=null and kit.available() and kit.desk.is_visible_in_tree(),"Field Kit shop "+key):return
	if raid:
		if not check("detonator" in mode.default_kit.get_loadout(42,1)[3],"native Bank Raid equipment retained"):return
	else:
		var balance=kit.balance()
		kit.order("kit_trooper","")
		await frames(10)
		if not check(kit.targets().size()==1 and kit.balance()==balance-200,"Trooper price and delivery "+key):return
		var path=kit.targets()[0].path
		kit.order("can", path)
		await frames(6)
		var gun=get_node(path)
		if not check(kit.balance()==balance-250 and gun.get_meta("fk_slots",{}).size()==3 and gun.has_node("FK_can"),"third attachment "+key):return
		if not check(kit.reason("kit_patrol","")=="Kit already taken","second kit denied "+key):return
		await shot(key+"-shop")
	mode._on_skip_button_hold_pressed()
	await frames(85)
	if not check(not kit.available(),"shop locked "+key):return
	var human=Globals.get_human_by_id(Network.steam_id)
	if not check(mode.current_phase==mode.PHASE.INGAME and is_instance_valid(human),"live "+key):return
	if raid:
		check(valid_cases() and get_tree().get_nodes_in_group("cash_run_bag").is_empty(),"two guarded briefcases without cash bag")
	else:
		var bag=mode.bag
		check(is_instance_valid(bag) and mode.inside(mode.home,bag.global_position) and bag.cash==2500 and not bag.can_stow,"guarded sealed bag "+key)
		check(get_tree().get_nodes_in_group("bank_case").is_empty(),"no raid cases "+key)
	var goal:Vector3=mode.extraction if raid else level.duffel_depot.global_position
	record("POSITION "+str(human.hips.global_position)+" / goal "+str(goal))
	if bank: check(human.hips.global_position.distance_to(Vector3(-104.47,11.255,-30.03))<4.0,"bandit at expected base "+key)
	if visual:
		var c=get_viewport().get_camera_3d()
		if c:record("CAMERA "+str(c.get_path())+" "+str(c.global_position))
	await shot(key+"-live")
	if not bank:
		var routes=level.map.get_node_or_null("Routes")
		var rows:int=routes.pins.size() if routes else -1
		check(rows==MARKERS[key],"travel markers "+key+" "+str(rows))
	verify_silly(human,key)
	check(human.alive and human.is_grounded, "live spawn grounded "+key)
	mode.return_to_lobby()
	await frames(42)
	if check(lobby.visible and get_tree().get_nodes_in_group("cash_run_bag").is_empty() and get_tree().get_nodes_in_group("bank_case").is_empty(),"lobby cleanup "+key):
		completed+=1


func verify_silly(actor: Human, stage: String, gun = null):
	if OS.get_environment("DS_SILLY")!="1": return
	var layer=actor.visual_layer_manager
	var is_bandit=actor.team==1
	var expected_names=["Sushi Special","Fish Sticks","Whirlybird"] if is_bandit else ["Mission Control","Moon Walk","Deep Space"]
	var actual=[]
	var meshes=true
	for kind in [CosmeticReference.TYPES.TOP, CosmeticReference.TYPES.PANTS, CosmeticReference.TYPES.ACCESSORY]:
		var garment=layer.get_layer_of_type(0,kind)
		if not is_instance_valid(garment) or not is_instance_valid(garment.mesh_instance):
			meshes=false
			continue
		var chosen=garment.cosmetic_reference
		actual.append(chosen.name)
		if not chosen.has_meta("ds_mesh") or chosen.get_meta("ds_mesh")!=garment.mesh_instance.mesh:
			meshes=false
	check(meshes and expected_names==actual,"actual Silly meshes "+stage+" "+str(actual))
	var total=0
	var held=0
	var candy_arm=null
	var inventory=[]
	for item in Globals.main.world.object_spawner.get_children():
		if item is Item and item.id=="ds_lollipop":
			total+=1
			if item.is_attached and item.anchor_master is Arm and item.anchor_master.human==actor and item.anchor_master.attached_item==item:
				held+=1
				candy_arm=item.anchor_master
				inventory.append(str(item.name)+":held")
			else:
				inventory.append(str(item.name)+":other")
	var hands=[]
	for arm in [actor.armL_manager,actor.armR_manager]:
		hands.append(arm.attached_item.id if is_instance_valid(arm.attached_item) else "-")
	record("HANDS "+stage+" team="+str(actor.team)+" left/right="+str(hands)+" held="+str(held)+" in world="+str(total)+" "+str(inventory))
	check(total==held, "no loose gifts at "+stage)
	check(held==(1 if is_bandit else 0),"held lollipop count "+stage+" "+str(held))
	if gun!=null:
		check(gun.is_attached and gun.anchor_master is Arm and gun.anchor_master.human==actor and gun.anchor_master.attached_item==gun and gun.anchor_master!=candy_arm, "Gun Game weapon held by second hand at "+stage)
