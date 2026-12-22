extends "ladder.gd"
## Disposable SP Pack Lab, MP_RESULTS. Earn points via physical bullet hits
## and use the actual inventory and timed Medicine action to heal.

func run_matches():
	uid = Network.steam_id
	if not check(Network.is_host and Network.is_offline_lobby and Network.lobby_members == [uid], "solo offline host"):return
	if not await choose_mode("GUN GAME"):return
	if not await _street({"order": ORDER.duplicate(), "length": 5, "respawn": 1.0, "resupply": 1.0, "kills": 2}):return
	await _exercise()
	if is_instance_valid(mode):
		mode.return_to_lobby()
		await frames(75)
	check(lobby.visible and not is_instance_valid(mode),"bandage test returned to lobby")

func _count(n: int) -> bool:
	return mode.bandage_count(uid) == n and mode.hud.supplies.visible and mode.hud.supplies.text.ends_with("BANDAGES   %d" % n)

func _exercise():
	var med: Medicine = mode.bandages.get(uid)
	if not check(is_instance_valid(med) and med.id=="bandage" and med.bullets_left==1 and _count(1), "spawned with exactly one bandage and HUD count"):return
	if not check(human.inventory.find_item_by_id("bandage")==med and mode.hud.supplies.text.begins_with("[4]"),"native bandage in hotbar 4"):return
	await shot("gun-game-inventory")
	if not await _credit(0,0):return
	if not check(_count(2) and mode.bandages[uid]==med,"partial kill adds one bandage"):return
	if not await _credit(0,1):return
	if not check(_count(3) and mode.bandages[uid]==med,"promotion adds a third use without losing previous uses"):return
	var gun: Weapon = mode.issued[uid][0]
	human.inventory.access_hotbar_slot(3,false)
	await frames(55)
	var left := human.armL_manager
	if not check(left.attached_item==med and human.armR_manager.attached_item==gun,"4 draws bandage in free hand"):return
	human.blood = 72.0
	human.hand_L.bleeding = true
	human.hand_L.skin_health = 0.45
	for tick in 320:
		if med.bullets_left<3:break
		med.hold_primary_action.emit(left,human.armR_manager)
		await frames(1)
	await frames(5)
	if not check(_count(2) and not human.hand_L.bleeding and human.hand_L.skin_health>0.70 and human.blood>73.0, "normal hold heals injury and spends one use"):return
	await shot("gun-game-bandages")
	Network.send(0, human, "RPC_kill")
	await frames(22)
	if not check(not human.alive and not is_instance_valid(med) and not mode.bandages.has(uid),"death removes remaining bandages"):return
	await frames(90)
	human = Globals.get_human_by_id(uid)
	if not check(is_instance_valid(human) and human.alive and _count(1) and _at(1,0),"respawn gives one and keeps weapon progress"):return
	med = mode.bandages[uid]
	human.inventory.access_hotbar_slot(3,false)
	await frames(53)
	if not check(human.armL_manager.attached_item==med,"respawn quick slot works"):return
	for tick in 320:
		if not is_instance_valid(med) or med.bullets_left==0:break
		med.hold_primary_action.emit(human.armL_manager,human.armR_manager)
		await frames(1)
	await frames(50)
	if not check(_count(0),"last bandage consumed"):return
	if not await _credit(1,0):return
	check(_count(1) and mode.hud.supplies.text.begins_with("[4]"),"kill after depletion replenishes one usable bandage")
