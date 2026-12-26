extends Node
## Field Kit only extends the native shop in modes that offer a buying period.
const Catalog = preload("catalog.gd")
const Shop = preload("shop.gd")
const Guns = preload("guns.gd")
const Parts = preload("attachments.gd")
const Sidearms = preload("sidearms.gd")
const Crossbow = preload("crossbow.gd")
const Sounds = preload("sounds.gd")
const Ammo = preload("ammo.gd")
const Desk = preload("desk.gd")
const Bundles = preload("loadouts.gd")
const SMALL = ["rook","hush","regent","sable","bison","talon","cobalt"]
const INTERNAL = ["sable","bison","pike"]
const Night = preload("night.gd")
var night: Night
const Fit = preload("fitting.gd")
signal receipt(message:String, ok:bool)

var mode:GamemodeManager
var shop:Control
var desk:Control
var starters=[]
var icons={}
var chosen={}
var kit_counts := {}
var free_kits := {}
var last_order := {}
var supplies := preload("resupply.gd").new()
var blades={}
var order_serial:=0
var equipment_pending:=false
var seen_phase:=-1
var pending_at:=0
var automatic=false
var goods := Catalog.make_stock()
var listings := {}
var seen_round := -1
var purchases := {}
var pending := false
var wanted_sync := false
var sync_after := 0
var last_request := {}

# Kit inspects an off-tree instance, before our ready hook replaces the
# stock magazine ID. Match automatic spares to the actual starter gun.
class StarterKit extends Kit:
	func get_loadout(r_base:int,team:int=0):
		var kit:Dictionary=super(r_base,team)
		for i in [1,2]:
			var primary:String=kit[0][i-1]
			if primary in ["fk_startrook","fk_starthush"]:
				kit[i].fill(Catalog.WEAPONS[primary.trim_prefix("fk_start")].mag)
		return kit

func _ready() -> void:
	var startup := preload("startup.gd").new()
	startup.name = "Startup"
	add_child(startup)
	night = Night.new()
	night.name = "NightGear"
	night.manager = self
	add_child(night)
	for offer in Bundles.bundles():
		if offer.page=="Starter":starters.append(offer)
		else:goods.append(offer)
	for product in goods+starters:
		listings[product.id]=product
	for key in Catalog.WEAPONS:
		var info=Catalog.WEAPONS[key]
		Globals.object_list["fk_"+key]=Globals.object_list[info.base]
		Globals.object_list[info.mag]=Globals.object_list[info.shell]
	get_tree().node_added.connect(_added)
	for key in Catalog.MELEE:
		Globals.object_list["fk_"+key]=Globals.object_list[Catalog.MELEE[key].base]
	for key in ["rook","hush"]:
		Globals.object_list["fk_start"+key]=Globals.object_list["fk_"+key]
	# MapPack negotiates a single protocol for all six autoloads. GameModes
	# owns the final title and MapPack has already locked the host settings.
	var version = ProjectSettings.get_setting("application/config/version")
	if not has_node("/root/GameModes") or version!="1.0.8-cr13maps1142":
		push_error("[Field Kit] Start the matching ModPack with Play Cash Run.cmd.")
		get_tree().quit(1)
		return
	print("[Field Kit] ",version," | ",listings.size()," listings")

func _added(n:Node) -> void:
	if n is Item and str(n.name).begins_with("object_fk_"):
		var name_id=str(n.name).trim_prefix("object_fk_").get_slice("_",0)
		var key=name_id.trim_prefix("start")
		if key in Catalog.WEAPONS or key in Catalog.MELEE:
			n.ready.connect(_equip_model.bind(n,key,name_id!=key),CONNECT_ONE_SHOT)
	elif n is Item and str(n.name).begins_with("object_magazine_fk_"):
		var key=str(n.name).trim_prefix("object_magazine_fk_").get_slice("_",0)
		if key in Catalog.WEAPONS:
			n.ready.connect(Ammo.equip.bind(n,key,Catalog.WEAPONS[key],ammo_name(key)),CONNECT_ONE_SHOT)
	elif n is InventoryItem or n is InventoryItemPreview:
		n.ready.connect(_watch_icon.bind(n),CONNECT_ONE_SHOT)

func ammo_name(key:String) -> String:
	var spec=Catalog.WEAPONS[key]
	return "%s  /  %d %s" % [listings[key].title,spec.rounds,"bolts" if key=="claw" else "rd"]

func icon(id:String) -> Texture2D:
	var key=listings.get(id,{}).get("weapon",id)
	if not icons.has(key):
		var path=get_script().resource_path.get_base_dir().path_join("icons/"+key+".png")
		if FileAccess.file_exists(path):
			var img=Image.load_from_file(path)
			if img and not img.is_empty():icons[key]=ImageTexture.create_from_image(img)
		if not icons.has(key):
			var d=Catalog.WEAPONS.get(key,Catalog.MELEE.get(key,{}))
			var ammo=Catalog.WEAPONS.get(key.trim_prefix("magazine_fk_"),{})
			icons[key]=Globals.get_item_inventory_icon(d.get("base",ammo.get("shell",key if key.begins_with("magazine_") else "box")))
	return icons[key]

func _watch_icon(n):
	n.item_icon_sprite.texture_changed.connect(_update_icon.bind(n),CONNECT_DEFERRED)
	_update_icon.call_deferred(n)

func _update_icon(n):
	if not is_instance_valid(n):return
	var slot=n if n is InventoryItem else n.inventory_item
	if not is_instance_valid(slot) or not is_instance_valid(slot.item):return
	var key=slot.item.get_meta("fk_model","")
	if slot.item.has_meta("fk_ammo"):key=slot.item.id
	if key!="" and (slot.item.id=="fk_"+key or slot.item.id==key):
		var img=icon(key)
		if n.item_icon_sprite.texture!=img:
			n.item_icon_sprite.texture=img
			n.item_icon_shadow_sprite.texture=img

func _equip_model(w:Item,key:String,starter:bool) -> void:
	var melee=Catalog.MELEE.has(key)
	var info=Catalog.MELEE[key] if melee else Catalog.WEAPONS[key]
	w.set_meta("fk_base",info.base)
	w.set_meta("fk_model",key)
	w.id="fk_"+key
	w.inventory_name=listings[key].title.to_upper()
	w.description=listings[key].desc
	for n in w.find_children("*","MeshInstance3D",true,false):
		var path=str(w.get_path_to(n))
		if path.begins_with("muzzle_point/") or "/chamber_" in path or path in ["ScopeViewport","scope_back"] or "/belt" in path:continue
		n.hide()
	var model=Sidearms.build(w,key) if key in SMALL else (Crossbow.build(w,key) if key=="claw" else Guns.build(w,key))
	if melee:
		w.set("damage",info.damage)
		w.set("knockback",info.knockback)
		w.set("swing_rest_duration",info.rest)
		return
	var weapon=w as Weapon
	var compatible:Array[String]=[str(info.mag)]
	weapon.valid_magazine_ids=compatible
	Sounds.apply(weapon,key)
	if key=="regent": weapon.muzzle_point.position.y=0.194
	weapon.bullet_spread=info.spread
	weapon.recoil=info.recoil
	weapon.bullet_velocity=info.velocity
	weapon.bullet_damage_multiplier=info.damage
	weapon.firing_speed=info.interval
	weapon.mag_insert_speed=info.reload
	if "automatic" in weapon:weapon.set("automatic",info.auto)
	_controller(weapon).configure_model(model,key)
	if key in INTERNAL:
		weapon.bullets_left=weapon.max_bullets
		if weapon is Barrel:
			for c in weapon.barrel.get_children():weapon.set_chamber_active(c)
		else:
			weapon.set("is_shell_in_chamber",true)
			weapon.set("is_chambered_shell_active",true)
	if starter:
		_mount(weapon,"wrap")
		if Network.is_host:_starter_magazine.call_deferred(weapon,info.mag)

func _starter_magazine(w,mag_key:String):
	# Host status and the starter can change before the deferred spawn runs.
	if not Network.is_host or not is_instance_valid(w) or w.is_queued_for_deletion() or not w.is_inside_tree():return
	if w.find_attachment("magazine") or not is_instance_valid(Globals.main) or not is_instance_valid(Globals.main.world):return
	var mag=Globals.spawn_object(mag_key,Network.get_authority(w),w.global_position,w.global_rotation)
	if mag is Item:_load(w,mag)

func _controller(w:Weapon) -> Node:
	var node=w.get_node_or_null("Fittings")
	if not node:
		node=Fit.new()
		node.name="Fittings"
		node.night=night
		w.add_child(node)
		node.setup(w)
	return node

func _process(_dt:float) -> void:
	if not is_instance_valid(Globals.gamemode):
		if wanted_sync or seen_round!=-1:_reset()
		return
	var live=Globals.gamemode
	if not live is GamemodeManager or not live.is_node_ready():return
	if not is_instance_valid(mode) or live!=mode:
		_reset()
		mode=live
		if is_instance_valid(mode.buy_menu):
			desk=Desk.new()
			desk.name="FieldKitDesk"
			mode.buy_menu.add_child(desk)
			shop=Shop.new()
			shop.name="FieldKitShop"
			mode.buy_menu.add_child(shop)
			shop.setup(self,mode.buy_menu)
			desk.setup(self,mode.buy_menu)
	if seen_round!=mode.current_round or (seen_phase!=mode.current_phase and mode.current_phase==mode.PHASE.SETUP):
		night.clear_round()
		# Refresh once the native phase transition and host debounce settle.
		if mode.current_phase==mode.PHASE.SETUP:
			wanted_sync=false
			sync_after=Time.get_ticks_msec()+2100
		seen_round=mode.current_round
		purchases.clear()
		chosen.clear()
		kit_counts.clear()
		free_kits.clear()
		last_order.clear()
		blades.clear()
		pending=false
		equipment_pending=false
		automatic=false
	seen_phase=mode.current_phase
	if not automatic and mode.current_phase==mode.PHASE.SETUP and _normal_shop():
		automatic=true
		# Bank Raid has its own team fallback with explosives and a detonator.
		if Network.is_host and mode.gamemode_reference.name!="BANK RAID":
			var backup=StarterKit.new()
			backup.bandit_primary_item_options["fk_startrook"]=1
			backup.police_primary_item_options["fk_starthush" if mode.other_settings.get("Team Differences",true) else "fk_startrook"]=1
			mode.default_kit=backup
		if is_instance_valid(desk):desk.refresh()
	if pending and Time.get_ticks_msec()-pending_at>5500:
		pending=false
		wanted_sync=false
		receipt.emit("No reply from host",false)
	if not wanted_sync and not Network.is_host and not Network.paused and is_instance_valid(Globals.main.world) and Time.get_ticks_msec()>=sync_after:
		wanted_sync=true
		Network.send(1,self,"RPC_fk_sync",[])

func _reset():
	night.clear_match()
	seen_round=-1
	seen_phase=-1
	purchases.clear()
	chosen.clear()
	kit_counts.clear()
	free_kits.clear()
	last_order.clear()
	blades.clear()
	last_request.clear()
	sync_after=0
	pending=false
	equipment_pending=false
	wanted_sync=false
	automatic=false
	mode=null

func _normal_shop() -> bool:
	if not is_instance_valid(mode.buy_menu) or mode.buy_menu.briefing_only:return false
	if not is_instance_valid(mode.gamemode_reference) or mode.gamemode_reference.name=="GUN GAME":return false
	if mode.other_settings.get("Melee Kits",false) or mode.other_settings.get("Free Market Kits",false):return false
	# The server generates the loadout table. Only the listings reach clients.
	return not Network.is_host or not mode.loadouts.is_empty()

func _eligible(uid:int) -> bool:
	if not is_instance_valid(mode) or mode!=Globals.gamemode or not is_instance_valid(mode.buy_menu):return false
	if mode.current_phase!=mode.PHASE.SETUP or mode.round_timer.time_left<=0 or not _normal_shop():return false
	if not mode.player_stats.has(uid) or mode.get_player_stat(uid,"team") not in [1,2]:return false
	var human=Globals.get_human_by_id(uid)
	return is_instance_valid(human) and human.alive and not human.is_arrested

func available() -> bool:
	return _eligible(Network.steam_id) and mode.buy_menu_active and not mode.buy_menu.disabled

func balance() -> int:
	return maxi(0,int(mode.get_player_stat(Network.steam_id,"cash"))) if is_instance_valid(mode) else 0

func stock() -> Array:
	return goods + _ammo_offers(Network.steam_id)

func kit_count() -> int:
	return kit_counts.get(Network.steam_id,0)

func _ammo_offers(uid:int) -> Array:
	if not is_instance_valid(mode) or not is_instance_valid(Globals.main) or not is_instance_valid(Globals.main.world):return []
	var human = Globals.get_human_by_id(uid)
	return supplies.offers(_owned(uid,true),human) if is_instance_valid(human) else []

func _offer(uid:int,id:String) -> Dictionary:
	if listings.has(id):return listings[id]
	if id.begins_with("magazine_"):
		for row in _ammo_offers(uid):
			if row.id==id:return row
	return {}

func cards() -> Array:
	return starters

func preview(id:String,_path:String) -> Node3D:
	if id.begins_with("magazine_fk_"):
		var ammo=id.trim_prefix("magazine_fk_")
		return Ammo.model(ammo,Catalog.WEAPONS[ammo])
	if id.begins_with("magazine_") and Globals.object_list.has(id):return supplies.preview(id)
	if id=="claw":return Crossbow.preview(id)
	if id=="nvg":return Night.Goggles.preview()
	var key=listings[id].get("weapon",id)
	if key in SMALL or key in Catalog.WEAPONS:
		var model=Sidearms.preview(key) if key in SMALL else Guns.preview(key)
		if listings[id].has("parts"):
			var src=Globals.object_list[Catalog.WEAPONS[key].base].instantiate()
			src.set_meta("fk_model",key)
			src.set_meta("fk_base",Catalog.WEAPONS[key].base)
			for part in listings[id].parts:
				var node=Parts.build(src,part)
				if node:
					src.remove_child(node)
					model.add_child(node)
			src.free()
		return model
	return Parts.preview(id)

func _owned(uid:int,include_stock:bool=false) -> Array:
	var h=Globals.get_human_by_id(uid)
	if not is_instance_valid(h): return []
	var result=[]
	for item in [h.armR_manager.attached_item,h.armL_manager.attached_item]+h.inventory.get_all_items():
		if not is_instance_valid(item) or not item is Weapon or item in result:continue
		if item.anchor_master not in [h,h.armR_manager,h.armL_manager] or not item.is_attached:continue
		if include_stock or item.get_meta("fk_base",item.id) in Catalog.SUPPORTED:
			result.append(item)
	return result

func targets() -> Array:
	var options=[]
	for gun in _owned(Network.steam_id):
		var label=gun.inventory_name
		var mounts=gun.get_meta("fk_slots",{})
		if not mounts.is_empty():label+="  ·  "+str(mounts.size())+" fitted"
		options.append({"path":str(gun.get_path()),"title":label})
	return options

func _target(uid:int,path:String) -> Weapon:
	for item in _owned(uid):
		if str(item.get_path())==path:return item
	return null

func reason(id:String,path:String,removing:bool=false) -> String:
	if not available():return "Shop closed"
	if pending or equipment_pending:return "Ordering…"
	return _reason(Network.steam_id,id,path,removing)

func _reason(uid:int,id:String,path:String,removing:bool=false) -> String:
	if not _eligible(uid):return "Shop closed"
	var data := _offer(uid,id)
	if data.is_empty():return "No matching weapon" if id.begins_with("magazine_") else "Unknown item"
	if removing:
		# A stale removal must never turn into a purchase or remove a replacement.
		var gun=_target(uid,path)
		if not gun or not Catalog.compatible(id,gun.get_meta("fk_model",gun.id)):return "No matching weapon"
		return "" if gun.get_meta("fk_slots",{}).get(data.slot,"")==id else "Part no longer fitted"
	if id=="nvg":
		if night.owners.has(uid):return "Already equipped"
	elif data.page=="Ammo":
		if not supplies.fits(Globals.get_human_by_id(uid),[id]):return "Inventory full"
	elif data.has("weapon"):
		if data.price==0 and free_kits.has(uid):return "Free kit already taken"
		if not supplies.fits(Globals.get_human_by_id(uid),_stowed(data)):return "Not enough space"
	elif id in Catalog.MELEE:
		if blades.has(uid):return "Melee already issued"
	elif id in Catalog.WEAPONS:
		if purchases.has(uid):return "One firearm per round"
	else:
		var w=_target(uid,path)
		if not w:return "Choose a kit or weapon first"
		if not Catalog.compatible(id,w.get_meta("fk_model",w.id)):return "Does not fit this gun"
		var slots=w.get_meta("fk_slots",{})
		if slots.has(data.slot):
			return "Already fitted" if slots[data.slot]==id else data.slot+" occupied"
	if (id in Catalog.WEAPONS or id in Catalog.MELEE) and not supplies.fits(Globals.get_human_by_id(uid),_stowed(data)):
		return "Not enough space"
	if int(mode.get_player_stat(uid,"cash")) < data.price:return "Insufficient funds"
	return ""

func order(id:String,path:String,removing:bool=false) -> void:
	var blocked=reason(id,path,removing)
	if blocked!="":
		receipt.emit(blocked,false)
		return
	pending=true
	order_serial+=1
	pending_at=Time.get_ticks_msec()
	Network.send(1,self,"RPC_fk_order",[id,path,mode.current_round,order_serial,removing])

func RPC_fk_order(uid:int,id:String,path:String,round_no:int,serial:int,removing:bool=false) -> void:
	if not Network.is_host or not Network.has_member(uid) or not is_instance_valid(mode):return
	if id.length()>24 or path.length()>300 or serial<=0:return
	# Repeat purchases are intentional only when sent as a fresh order.
	if round_no==mode.current_round:
		if serial<=last_order.get(uid,0):
			Network.send(uid,self,"RPC_fk_result",[round_no,serial,id,"Order already processed",false])
			return
		last_order[uid]=serial
	var problem=_reason(uid,id,path,removing) if round_no==mode.current_round else "Round changed"
	if problem!="":
		Network.send(uid,self,"RPC_fk_result",[round_no,serial,id,problem,false])
		return
	var row=_offer(uid,id)
	if removing:
		# Discard only. Neither purchased nor bundled kit items are refundable.
		var gun=_target(uid,path)
		var success:=_unmount(gun,id)
		if success:
			for peer in Network.lobby_members:
				if peer!=Network.steam_id:_sync_parts(peer,gun)
		var message:String=row.title+" removed" if success else "Could not remove part"
		Network.send(uid,self,"RPC_fk_result",[round_no,serial,id,message,success])
		return
	var price:int=row.price
	var cash:int=mode.get_player_stat(uid,"cash")
	var issued:bool=row.has("weapon") or id in Catalog.WEAPONS or id in Catalog.MELEE
	if id=="nvg":
		night.issue(uid)
		issued=true
	elif issued or row.page=="Ammo":
		issued=true
		if not _issue(uid,row):
			Network.send(uid,self,"RPC_fk_result",[round_no,serial,id,"Could not issue gear",false])
			return
		_record(uid,id)
		if row.has("weapon"):
			# Skip the automatic fallback and stop the native kit page granting a second set.
			if not uid in mode.distributed_kit_player_ids:mode.distributed_kit_player_ids.append(uid)
			if row.index<4:mode.set_player_stat(uid,"kit_index",row.index)
			Network.send(uid,mode,"RPC_toggle_kit_buying",[false])
	else:
		var w=_target(uid,path)
		if not is_instance_valid(w):return
		Network.send(0,self,"RPC_fk_mount",[str(w.name),id])
		if w.get_meta("fk_slots",{}).get(row.slot,"")!=id:
			Network.send(uid,self,"RPC_fk_result",[round_no,serial,id,"Could not fit part",false])
			return
	var label:String=row.title+(" ammo" if row.page=="Ammo" else "")
	if price>0:
		mode.set_player_stat(uid,"cash",cash-price)
		Network.send(uid,mode,"RPC_update_player_cash",[cash-price,-price,"BOUGHT "+label.to_upper()])
		Globals.log_action(uid,Globals.ACTION_TYPE.SPENDING,price)
	Network.send(uid,self,"RPC_fk_result",[round_no,serial,id,label+(" issued" if issued else " fitted"),true,kit_counts.get(uid,0)])

func _record(uid:int,id:String):
	if not listings.has(id):return
	if listings[id].has("weapon"):
		chosen[uid]=id
		kit_counts[uid]=kit_counts.get(uid,0)+1
		if listings[id].price==0:free_kits[uid]=true
	elif id in Catalog.WEAPONS:purchases[uid]=id
	elif id in Catalog.MELEE:blades[uid]=id

func _stowed(row:Dictionary) -> Array:
	if row.page=="Ammo":return [row.id]
	var id=row.get("weapon",row.id)
	var keys=["fk_"+id]
	if id in Catalog.WEAPONS:keys.append(Catalog.WEAPONS[id].mag)
	for item in row.get("supplies",[]):
		keys.append("fk_"+item if item in Catalog.MELEE else item)
	return keys

func _issue(uid:int,row:Dictionary) -> bool:
	var h:Human=Globals.get_human_by_id(uid)
	var id=row.get("weapon",row.id)
	var keys=_stowed(row)
	var detachable:bool=id in Catalog.WEAPONS and id not in INTERNAL
	if detachable:keys.insert(1,Catalog.WEAPONS[id].mag)
	for k in keys:
		if not Globals.object_list.has(k):return false
	var created=[]
	for k in keys:
		var obj=Globals.spawn_object(k,uid,h.player.get_front_pos(),h.pivot.global_rotation)
		created.append(obj)
		if not obj is Item or (k.begins_with("fk_") and not obj.has_meta("fk_model")) or (k.begins_with("magazine_") and (obj.id!=k or obj.bullets_left<=0)):
			for item in created:
				if is_instance_valid(item):Globals.remove_object(item)
			return false
	var gun=created.pop_front()
	Network.send(uid,h,"RPC_equip_item",[0,gun.get_path()])
	if detachable:_load(gun,created.pop_front())
	for item in created:Network.send(uid,h,"RPC_equip_item",[0,item.get_path()])
	for part in row.get("parts",[]):
		Network.send(0,self,"RPC_fk_mount",[str(gun.name),part])
	return true

func _load(w:Weapon,mag:Item):
	if mag.id not in w.valid_magazine_ids:return
	Network.send(0,mag,"RPC_attach",[w.magazine_point.get_path(),w.get_path(),true])
	Network.send(0,self,"RPC_fk_load",[str(w.name),str(mag.name)])

func _spawned(key:String) -> Node:
	if key.length()>96 or not key.begins_with("object_") or not key.is_valid_identifier():return null
	if not is_instance_valid(Globals.main.world):return null
	return Globals.main.world.object_spawner.get_node_or_null(NodePath(key))

func RPC_fk_load(sender:int,key:String,mag_key:String) -> void:
	if not Network.is_member_host(sender):return
	var w=_spawned(key)
	var mag=_spawned(mag_key)
	if w is Weapon and mag is Item and mag.id in w.valid_magazine_ids and mag.anchor_master==w and w.has_meta("fk_model") and w.bullets_left==0:
		w.cycle_round(mag)
		if w.get_meta("fk_base","")=="bubenka":w.set("is_locked_in",true)

func RPC_fk_mount(sender:int,key:String,id:String) -> void:
	if sender!=Network.get_host_member_id() or not id in listings:return
	var w=_spawned(key)
	if w is Weapon:_mount(w,id)

func _mount(w:Weapon,id:String):
	if not Catalog.compatible(id,w.get_meta("fk_model",w.id)):return
	var slots=w.get_meta("fk_slots",{})
	var slot=listings[id].slot
	if slots.has(slot):return
	var model=Parts.build(w,id)
	if not is_instance_valid(model):return
	_controller(w).install(id,model)
	slots[slot]=id
	w.set_meta("fk_slots",slots)
	w.set_meta("fk_revision",int(w.get_meta("fk_revision",0))+1)

func _unmount(w:Weapon,id:String) -> bool:
	if not is_instance_valid(w) or not listings.has(id):return false
	var slots:Dictionary=w.get_meta("fk_slots",{})
	var slot:String=listings[id].slot
	if slots.get(slot,"")!=id:return false
	var model=w.get_node_or_null("FK_"+id)
	var fittings=w.get_node_or_null("Fittings")
	if not model or not fittings:return false
	slots.erase(slot)
	fittings.uninstall(id,model,slots.values())
	w.set_meta("fk_slots",slots)
	w.set_meta("fk_revision",int(w.get_meta("fk_revision",0))+1)
	return true

# Send the entire rack, even if it is empty. A late joiner's starter
# weapon can have a default grip that its owner has already discarded.
func _sync_parts(uid:int,w:Weapon):
	Network.send(uid,self,"RPC_fk_parts",[str(w.name),w.get_meta("fk_slots",{}).values(),mode.current_round,w.get_meta("fk_revision",0)])

func RPC_fk_parts(sender:int,key:String,ids:Array,round_no:int,revision:int):
	if sender!=Network.get_host_member_id() or not is_instance_valid(mode) or round_no!=mode.current_round:return
	var w=_spawned(key)
	if not w is Weapon or revision<int(w.get_meta("fk_revision",0)):return
	var wanted:Dictionary={}
	for id in ids:
		if not id is String or not listings.has(id) or not Catalog.compatible(id,w.get_meta("fk_model",w.id)):return
		var slot:String=listings[id].slot
		if wanted.has(slot):return
		wanted[slot]=id
	for old in w.get_meta("fk_slots",{}).values():
		if old not in ids:_unmount(w,old)
	for id in ids:_mount(w,id)
	w.set_meta("fk_revision",revision)

func RPC_fk_result(sender:int,round_no:int,serial:int,id:String,message:String,ok:bool,count:int=0) -> void:
	if not Network.is_member_host(sender) or not pending or serial!=order_serial:return
	if not is_instance_valid(mode) or round_no!=mode.current_round:return
	pending=false
	if ok and is_instance_valid(mode):
		if not Network.is_host:
			_record(Network.steam_id,id)
			# The initial join snapshot can arrive during a purchase.
			# Use the host's absolute count instead of counting both messages.
			if count>0:kit_counts[Network.steam_id]=count
		var sound=mode.get_node_or_null("purchase_sfx")
		if sound:sound.play()
	receipt.emit(message,ok)

func RPC_fk_sync(uid:int) -> void:
	if not Network.is_host or not Network.has_member(uid) or not is_instance_valid(mode):return
	var now=Time.get_ticks_msec()
	if now-int(last_request.get(uid,-5000))<2000:return
	last_request[uid]=now
	var issued:Array=[]
	for book in [chosen,purchases,blades]:
		if book.has(uid):issued.append(book[uid])
	Network.send(uid,self,"RPC_fk_ledger",[mode.current_round,issued,kit_counts.get(uid,0),free_kits.has(uid),last_order.get(uid,0)])
	for w in Globals.main.world.object_spawner.get_children():
		if w is Weapon and w.has_meta("fk_slots"):
			_sync_parts(uid,w)
	night.sync(uid)

func RPC_fk_ledger(sender:int,round_no:int,issued:Array,count:int,took_free:bool,serial:int) -> void:
	if not Network.is_member_host(sender) or not is_instance_valid(mode) or round_no!=mode.current_round:return
	# Add confirmed issues only. A delayed snapshot may lack a more recent order.
	var uid:=Network.steam_id
	order_serial=maxi(order_serial,serial)
	if took_free:free_kits[uid]=true
	for id in issued:
		if not id is String or not listings.has(id):continue
		if listings[id].has("weapon"):
			if count>=kit_count():
				chosen[uid]=id
				kit_counts[uid]=count
		else:_record(uid,id)
	if is_instance_valid(desk):desk.refresh()
	if is_instance_valid(shop):shop.refresh()
