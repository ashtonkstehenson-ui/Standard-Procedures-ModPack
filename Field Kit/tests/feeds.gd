extends "premium.gd"
## Field Kit QA, -- regent for a single Street fixture. Equip each model
## separately so real carry limits keep applying to every order.
func purchase(_key:String) -> bool:
	var human:Human=Globals.get_human_by_id(uid)
	await funds(2500)
	var guns := []
	for model in kit.Catalog.WEAPONS:guns.append("fk_"+model)
	for id in kit.Catalog.SUPPORTED+["saiga","rpk","osa"]:guns.append(id)
	for id in guns:
		var gun=Globals.spawn_object(id,uid,human.player.get_front_pos(),human.pivot.global_rotation)
		if not check(gun is Weapon,"fixture "+id):return false
		Network.send(uid,human,"RPC_equip_item",[0,gun.get_path()])
		await frames(5)
		var offers:Array=kit._ammo_offers(uid)
		if not check(offers.size()==1 and offers[0].id in gun.valid_magazine_ids and offers[0].count==0,"compatible spare for "+id):return false
		var row:Dictionary=offers[0]
		var preview=kit.preview(row.id,"")
		var visible_mesh:bool=preview is MeshInstance3D or not preview.find_children("*","MeshInstance3D",true,false).is_empty()
		preview.free()
		if not check(visible_mesh and is_instance_valid(kit.icon(row.id)),"preview "+row.id):return false
		var before:int=kit.balance()
		kit.order(row.id,"")
		await frames(6)
		var spare
		for item in human.inventory.get_all_items():
			if item.id==row.id:spare=item
		if not check(is_instance_valid(spare) and spare.bullets_left==spare.max_bullets and spare.max_bullets>0 and kit.balance()==before-row.price and kit._offer(uid,row.id).count==1,"full paid "+row.id):return false
		if not check(Network.get_authority(gun)==uid and Network.get_authority(spare)==uid,"player owns weapon and spare "+id):return false
		for item in [gun,spare]:
			Network.send(0,item,"RPC_detach")
			Globals.remove_object(item)
		await frames(6)
		if not check(kit._offer(uid,row.id).is_empty(),"feed disappears after dropping "+id):return false
	return check(guns.size()==44,"all 44 Field Kit and stock weapons")
