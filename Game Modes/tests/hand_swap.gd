extends "ladder.gd"
## Last SP Pack Lab autoload. Use MP_RESULTS and --fixed-fps 60.
## Exercise the native X and R actions, magazine depletion and host resupplies.

func run_matches():
	uid = Network.steam_id
	if not check(Network.is_offline_lobby and Network.is_host and Network.lobby_members == [uid], "solo offline host"):return
	if not await choose_mode("GUN GAME"):return
	if not await _street({"order":["pm","fk_regent","pb"],"length":3,"resupply":1.0,"kills":1}):return
	await _exercise()
	if is_instance_valid(mode):
		mode.return_to_lobby()
		await frames(75)
	check(lobby.visible and not is_instance_valid(mode), "hand test returned to lobby")

func _exercise():
	var left := human.armL_manager
	var right := human.armR_manager
	var gun: Weapon = mode.issued[uid][0]
	if not check(_held(gun,right) and gun.id=="pm","initial PM in right hand"):return
	await _press("swap_items")
	if not check(_held(gun,left),"X puts PM in left hand"):return
	# The support hand holds the magazine while reloading. Keep the left
	# hand as the active one for the native insertion when both are full.
	var mag: Item = gun.find_attachment("magazine")
	await _press("mount_item")
	if not check(_held(gun,left) and mag.anchor_master==right, "left PM, magazine removed by right hand"):return
	Input.action_press("swap_arm_priority")
	await frames(4)
	await _press("mount_item")
	Input.action_release("swap_arm_priority")
	await frames(6)
	if not check(_held(gun,left) and gun.find_attachment("magazine")==mag, "native reload kept PM on left"):return
	for i in 2:
		if not await _exhaust(left,0):return
	gun = mode.issued[uid][0]
	if not await _shoot_target(gun,mode.practice_target):return
	await frames(120)
	gun = mode.issued[uid][0]
	if not check(_at(1,0) and gun.id=="fk_regent" and _held(gun,left),"credited kill upgraded to left-handed Regent"):return
	if not await _exhaust(left,1):return
	gun = mode.issued[uid][0]
	await _press("swap_items")
	if not check(_held(gun,right),"X moves Regent back to right hand"):return
	if not await _exhaust(right,1):return
	if not await _shoot_target(mode.issued[uid][0],mode.practice_target):return
	await frames(120)
	gun = mode.issued[uid][0]
	if not check(not right.hand.disabled and not left.hand.disabled,"both hands usable for second promotion"):return
	check(_at(2,0) and gun.id=="pb" and _held(gun,right),"second promotion respected switch back to right")

func _press(action: String):
	Input.action_press(action)
	await frames(3)
	Input.action_release(action)
	await frames(111)

func _held(gun: Weapon, arm: Arm) -> bool:
	return is_instance_valid(gun) and gun.is_attached and gun.anchor_master==arm and arm.attached_item==gun

func _exhaust(arm: Arm, stage: int) -> bool:
	var gun: Weapon = mode.issued[uid][0]
	var mag: Item = gun.find_attachment("magazine")
	if not _loaded(gun,mode.issued[uid],uid):return false
	var rounds := gun.bullets_left + mag.bullets_left
	var label := gun.id + (" left" if arm==human.armL_manager else " right")
	for index in rounds:
		for n in 65:
			if gun.can_chamber_round and gun.bullets_left>0:break
			await frames(1)
		if not _held(gun,arm):return check(false,label+" changed hands during fire")
		# Fire above Street without tilting the barrel. Forcing it straight up
		# sends the Regent's recoil into the wrist and can break the firing hand.
		var saved := gun.muzzle_point.transform
		gun.muzzle_point.global_position += Vector3.UP * 40.0
		var before := gun.bullets_left
		gun.do_primary_action.emit(arm,_other_arm(gun))
		gun.muzzle_point.transform = saved
		if before!=gun.bullets_left+1:return check(false,label+" trigger failed at shot "+str(index+1))
		# Keep this depletion test below the Regent's forced-drop cadence.
		# regent.gd separately exercises that drop and the resupply it triggers.
		await frames(29 if gun.id=="fk_regent" else 2)
	if not check(gun.bullets_left==0 and mag.bullets_left==0,label+" exhausted "+str(rounds)+" rounds"):return false
	await frames(112)
	if not check(mode.issued.has(uid) and _at(stage,0), label+" resupply preserved score"):return false
	var replacement: Weapon = mode.issued[uid][0]
	return check(replacement.id==mode.GUNS[stage] and _held(replacement,arm), label+" resupplied on selected side") and _loaded(replacement,mode.issued[uid],uid)
