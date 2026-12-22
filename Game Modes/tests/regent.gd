extends "hand_swap.gd"
## Last SP Pack Lab autoload, --fixed-fps 60 and MP_RESULTS set.
## Optional filters after -- are paid (Defusal) or guns (Gun Game).
## Use real shots and native hand release. Never call the handling controller.

func run_matches():
	uid = Network.steam_id
	if not check(Network.is_host and Network.is_offline_lobby and Network.lobby_members == [uid], "solo offline host"):return
	if not args.has("guns"):
		await _paid()
		await _return_after_regent()
	if failed or args.has("paid"):return
	if not await choose_mode("GUN GAME"):return
	if not await _street({"order":["fk_regent","pb"], "length":2, "resupply":1.0, "kills":1}):return
	await _reissue()
	await _return_after_regent()

func _return_after_regent():
	if is_instance_valid(mode):
		mode.return_to_lobby()
		await frames(75)
	check(lobby.visible and not is_instance_valid(mode), "clean lobby after Regent")

func _paid():
	if not await choose_mode("DEFUSAL"):return
	for row in lobby.level_picker_vbox.get_children():
		if row.visible and not row.select_button.disabled and row.level_reference.name == "Street":
			await load_mode(row, "DEFUSAL")
			break
	if failed or not check(is_instance_valid(mode), "Defusal Street available"):return
	mode._on_bandit_join_button_pressed()
	await frames(4)
	mode._on_start_match_button_hold_pressed()
	await frames(7)
	mode._on_skip_button_hold_pressed()
	await frames(105)
	var kit = get_node("/root/FieldKit")
	if not check(mode.current_phase == mode.PHASE.SETUP and kit.available(), "Field Kit open"):return
	var cash: int = kit.balance()
	kit.order("regent","")
	await frames(20)
	if not check(kit.targets().size()==1 and kit.balance()==cash-kit.listings.regent.price, "paid for Regent"):return
	var gun := get_node(kit.targets()[0].path) as Weapon
	mode._on_skip_button_hold_pressed()
	await frames(105)
	human = Globals.get_human_by_id(uid)
	if not check(mode.current_phase==mode.PHASE.INGAME and is_instance_valid(human) and human.alive and is_instance_valid(gun), "live with purchased pistol"):return
	if not gun.anchor_master is Arm:
		gun.RPC_detach(uid)
		await frames(5)
		human.RPC_equip_item(uid,-1,str(gun.get_path()))
	await frames(65)
	# Three slow intervals keep the first four shots in hand. Shot four
	# starts a fresh rapid streak, so the final shot should disarm us.
	if not await _cadence(gun, [27,27,27,19,19,19]):return
	await frames(80)
	# The round also issues a free Rook when the player skips kit selection.
	var regents = Globals.main.world.object_spawner.get_children().filter(func(n):return n is Weapon and n.id=="fk_regent")
	if not check(is_instance_valid(gun) and not gun.is_attached and regents==[gun], "dropped gun persists in Defusal without free replacement"):return
	human.RPC_equip_item(uid,-1,str(gun.get_path()))
	await frames(50)
	check(gun.anchor_master is Arm and gun.anchor_master.human==human,"recover original pistol")

func _reissue():
	var gun: Weapon = mode.issued[uid][0]
	if not _loaded(gun, mode.issued[uid], uid):return
	var arm := gun.anchor_master as Arm
	if not await _cadence(gun, [19,19,19]):return
	# There are still rounds left. The release itself must trigger the swap.
	if not check(gun.bullets_left + gun.find_attachment("magazine").bullets_left == 3, "fourth rapid shot dropped gun with three rounds remaining"):return
	await frames(105)
	if not check(not is_instance_valid(gun) and mode.issued.has(uid) and _at(0,0), "resupply retired dropped gun at same stage"):return
	var next: Weapon = mode.issued[uid][0]
	if not check(next.id=="fk_regent" and _held(next,arm), "Regent reissued to original hand"):return
	_loaded(next,mode.issued[uid],uid)

func _cadence(gun: Weapon, gaps: Array) -> bool:
	var arm := gun.anchor_master as Arm
	var mag: Item = gun.find_attachment("magazine")
	if not check(arm and _held(gun,arm) and gun.id=="fk_regent" and mag and mag.id=="magazine_fk_regent" and mag.bullets_left+gun.bullets_left==7, "held with seven .50 rounds"):return false
	var previous := -1
	for i in range(gaps.size()+1):
		if i>0:
			await frames(gaps[i-1]-3)
			var ticks := Engine.get_physics_frames()-previous
			if not check(ticks==gaps[i-1], "actual interval %d physics ticks" % ticks):return false
		if not check(_held(gun,arm) and gun.bullets_left==1 and gun.can_chamber_round, "ready for shot %d" % (i+1)):return false
		var saved := gun.muzzle_point.transform
		gun.muzzle_point.global_transform = Transform3D(Basis.from_euler(gun.original_shooter_rotation).inverse(),human.head_center.global_position+Vector3.UP*2)
		previous = Engine.get_physics_frames()
		gun.do_primary_action.emit(arm,_other_arm(gun))
		gun.muzzle_point.transform = saved
		if not check(gun.bullets_left==0 and mag.bullets_left==6-i, "trigger consumed shot %d" % (i+1)):return false
		await frames(3)
		if i<gaps.size() and not check(_held(gun,arm), "retained after shot %d" % (i+1)):return false
	return check(is_instance_valid(gun) and not gun.is_attached and arm.attached_item!=gun, "fourth consecutive rapid shot released the grip")
