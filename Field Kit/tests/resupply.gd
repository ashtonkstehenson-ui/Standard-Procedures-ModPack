extends "premium.gd"
## Last autoload, isolated Field Kit QA. One offline match via -- regent.
func purchase(_key:String) -> bool:
	var human:Human = Globals.get_human_by_id(uid)
	await funds(2400)
	if not await host_denies("magazine_fk_rook","No matching weapon"):return false
	if not await host_denies("magazine_aks","No matching weapon"):return false
	if not await host_denies("explosive_charge","Unknown item"):return false
	for id in ["kit_trooper","kit_trooper","kit_medic"]:
		kit.order(id,"")
		await frames(8)
	if not check(kit.kit_count()==3 and kit.balance()==2000 and kit.targets().size()==3,"two paid kits and a free choice"):return false
	receipts.clear()
	if not await host_denies("kit_patrol","Free kit already taken"):return false
	var offers:Array=kit._ammo_offers(uid)
	if not check(offers.size()==2 and offers.any(func(o):return o.id=="magazine_fk_kestrel" and o.count==2),"one row per compatible feed"):return false
	var feed:="magazine_fk_kestrel"
	kit.order(feed,"")
	await frames(8)
	if not expect_receipt("KESTREL 54 ammo issued",true):return false
	var serial:int=kit.order_serial
	kit.RPC_fk_order(uid,feed,"",mode.current_round,serial)
	await frames(8)
	if not check(kit.balance()==1985 and kit._offer(uid,feed).count==3,"replayed request neither charged nor issued twice"):return false
	if not await host_denies("magazine_fk_lynx","No matching weapon"):return false
	await funds(14)
	if not await host_denies(feed,"Insufficient funds"):return false
	await funds(750)
	for i in 22:
		if kit.reason(feed,"")!="":break
		kit.order(feed,"")
		await frames(5)
	receipts.clear()
	if not await host_denies(feed,"Inventory full"):return false
	if not await host_denies("kit_scout","Not enough space"):return false
	if not check(kit.kit_count()==3 and kit.reason("kit_patrol","")=="Free kit already taken","inventory rejection preserves allowances"):return false
	mode._on_skip_button_hold_pressed()
	await frames(95)
	if not await host_denies(feed,"Shop closed"):return false
	return check(human.alive and mode.current_phase==mode.PHASE.INGAME,"play with purchases")
