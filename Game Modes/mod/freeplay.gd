extends Node
## Keep the native item grid, search and modifier keys. Identify Field Kit
## objects by catalog key before the game instantiates their donor scenes.
const LISTING := preload("uid://bdyxw367cuu7t")
const GUN := Color("468a96af")
const AMMO := Color("c4853cb0")
const PART := Color("6e9771b0")
const KIT := Color("8271a8b0")

func setup_item(button: SpawnableListing, id: String) -> String:
	var fk = get_node("/root/FieldKit")
	var ammo := id.begins_with("magazine_fk_")
	var key := id.trim_prefix("magazine_fk_") if ammo else id.trim_prefix("fk_")
	# Suppress fallback starter aliases and the purchase-only crossbow.
	if key=="claw" or (key not in fk.Catalog.WEAPONS and (ammo or key not in fk.Catalog.MELEE)):
		button.queue_free()
		return ""
	var row: Dictionary = fk.listings[key]
	var extra := ""
	var label: String = row.title
	var kind := "melee"
	var hint: String = row.desc
	if ammo:
		kind = "ammo magazine refill"
		label = row.title + " ammo"
		hint = fk.ammo_name(key)
	elif key in fk.Catalog.WEAPONS:
		kind = "weapon gun"
		extra = fk.Catalog.WEAPONS[key].mag
		hint = "Right-click for " + fk.ammo_name(key)
	_style(button, id, label, kind, hint, AMMO if ammo else GUN)
	button.keywords.append(row.slot)
	if key in fk.Catalog.WEAPONS:
		button.keywords.append(fk.Catalog.WEAPONS[key].caliber)
	button.icon_texturerect.texture = fk.icon(id if ammo else key)
	# The native right-click handler uses our return value. In Freeplay
	# replace the empty-weapon left-click action with a loaded issue.
	if not ammo and key in fk.Catalog.WEAPONS and button.get_parent() and button.get_parent().has_meta("fk_freeplay"):
		for connection in button.pressed.get_connections():
			button.pressed.disconnect(connection.callable)
		button.pressed.connect(_request.bind(key))
	return extra

func _style(button: SpawnableListing, id: String, label: String, kind: String, hint: String, color: Color) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.text = label
	button.bg_color.color = color
	button.tooltip_text = "Field Kit   /   " + label + "\n" + hint
	button.keywords.assign([id,label,"Field Kit","modded",kind])

func add_actions(mode: GamemodeManager, box: HFlowContainer) -> void:
	# Freeplay's native menu can await one frame before adding its rows.
	await get_tree().process_frame
	if not is_instance_valid(mode) or not is_instance_valid(box):return
	var fk = get_node("/root/FieldKit")
	var filter := box.get_node_or_null("../../filter") as LineEdit
	if filter:
		filter.placeholder_text = "Search items, Field Kit, ammo or attachment"
		for label in filter.get_parent().find_children("*","Label",true,false):
			if "right click on a weapon" in label.text.to_lower():
				label.text = "Right-click a gun for ammo. Hold a gun to fit attachments."
	for row in fk.listings.values():
		var key: String = row.id
		if key in fk.Catalog.WEAPONS or key in fk.Catalog.MELEE or row.get("weapon","")=="claw":continue
		var button := LISTING.instantiate() as SpawnableListing
		box.add_child(button)
		var bundle: bool = row.has("weapon")
		var title: String = row.title
		var hint: String = row.desc
		if bundle:
			title += " kit"
			hint = "Send kit to inventory. " + hint
		elif key != "nvg":
			hint = "Fits the gun in your hand. " + hint
		_style(button, key, title, "kit loadout" if bundle else "attachment " + row.slot, hint, KIT if bundle else PART)
		button.icon_texturerect.texture = fk.icon(key)
		button.pressed.connect(_request.bind(key))

func _request(key: String) -> void:
	var mode = Globals.gamemode
	if not mode is GamemodeFreeplay:return
	Network.send(1, self, "RPC_field_spawn", [mode.current_round,key,Input.is_action_pressed("swap_arm_priority")])

func RPC_field_spawn(sender: int, round_no: int, key: String, alternate: bool) -> void:
	var mode = Globals.gamemode
	if not Network.is_host or not Globals.additional_client_permissions or not mode is GamemodeFreeplay:return
	if not Network.lobby_members.has(sender) or round_no!=mode.current_round or mode.current_phase!=mode.PHASE.INGAME:return
	var fk = get_node("/root/FieldKit")
	if fk.mode != mode or key=="claw" or not fk.listings.has(key):return
	var row: Dictionary = fk.listings[key]
	if row.get("weapon","")=="claw":return
	var player: Player = Globals.get_player_by_id(sender)
	if not is_instance_valid(player) or not is_instance_valid(player.avatar):return
	var human := player.avatar as Human
	if key in fk.Catalog.WEAPONS:
		var w := Globals.spawn_object("fk_"+key, sender, player.get_front_pos()) as Weapon
		if not w:return
		if key not in fk.INTERNAL:
			var mag := Globals.spawn_object(fk.Catalog.WEAPONS[key].mag, sender, w.global_position) as Item
			if mag:fk._load(w,mag)
		if not alternate and is_instance_valid(human) and human.alive:
			Network.send(sender,human,"RPC_equip_item",[-1,str(w.get_path())])
		return
	if not is_instance_valid(human) or not human.alive or human.is_arrested:
		Globals.send_system_message(sender,"Spawn as a player to use Field Kit gear.")
		return
	if row.has("weapon"):
		if fk._issue(sender,row):Globals.send_system_message(sender,row.title + " kit added to inventory.")
		return
	if key=="nvg":
		if not fk.night.owners.has(sender):fk.night.issue(sender)
		Globals.send_system_message(sender,"Goggles equipped. Press N after closing the menu.")
		return
	if key in fk.Catalog.MELEE:return
	var primary := human.armL_manager if alternate else human.armR_manager
	var gun = primary.attached_item
	if not gun is Weapon:gun = primary.other_arm.attached_item
	if not gun is Weapon or not is_instance_valid(fk._target(sender,str(gun.get_path()))):
		Globals.send_system_message(sender,"Hold a firearm before fitting " + row.title + ".")
		return
	if not fk.Catalog.compatible(key,gun.get_meta("fk_model",gun.id)):
		Globals.send_system_message(sender,"That attachment does not fit this weapon.")
		return
	if gun.get_meta("fk_slots",{}).has(row.slot):
		Globals.send_system_message(sender,row.slot + " already occupied.")
		return
	Network.send(0,fk,"RPC_fk_mount",[str(gun.name),key])
	if gun.get_meta("fk_slots",{}).get(row.slot)==key:
		Globals.send_system_message(sender,row.title + " fitted to " + gun.inventory_name + ".")
