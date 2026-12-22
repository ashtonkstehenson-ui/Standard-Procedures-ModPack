extends "modes.gd"
## Use only with the disposable SP Pack Lab profile. Replaces that profile's
## saved Gun Game preset. Run with the regular renderer to capture screenshots.
var ui
var manager

func _click(button: Button):
	if not check(is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled, "click " + (button.text if button else "missing")): return
	var pos := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	get_viewport().push_input(motion, true)
	await frames(1)
	for state in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = pos
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = state
		get_viewport().push_input(event, true)
		await frames(1)
	await frames(2)

func _btn(title: String):
	for child in ui.page.get_children():
		if child is Button and child.text == title:
			return child
	return null

func _key(key: int):
	for down in [true,false]:
		var input := InputEventKey.new()
		input.keycode = key
		input.pressed = down
		get_viewport().push_input(input, true)
		await frames(2)

func run_matches():
	manager = get_node("/root/GameModes")
	ui = manager.editor
	if not await choose_mode("GUN GAME"):return
	await frames(6)
	await _click(ui.trigger)
	if not check(ui.visible and ui.draft.order.size()==25,"open classic"): return
	for i in ui.PRESETS.size():
		await _click(_btn(ui.PRESETS[i]))
		if not check(ui.draft.length == [25,10,15,6,9,5,6,25,50][i] and ui.Rules.valid_order(ui.draft.order),"preset "+ui.PRESETS[i]):return
	await _click(_btn("Clear order"))
	if not check(ui.apply_btn.disabled and ui.save_btn.disabled, "empty blocked"): return
	for id in ["fk_regent","mp","fk_regent","pm"]:
		await _click(ui.kit_buttons[id])
	if not check(ui.draft.order == ["fk_regent","mp","fk_regent","pm"] and ui.draft.length==4,"custom order with repeats"):return
	var order = ui.list.get_child(0)
	await _click(order.get_child(0).get_child(4))
	await _click(order.get_child(3).get_child(5))
	if not check(ui.draft.order == ["mp","fk_regent","fk_regent"] and ui.draft.length==3, "move and remove"):return
	await _click(_btn("100"))
	await _click(ui.fields.kills)
	await _click(ui.fields.demote)
	await _click(_btn("PLAYER RULES"))
	await _click(ui.fields.setup)
	for i in 6: await _click(ui.fields.minutes)
	await _click(ui.fields.damage)
	if not check(ui.draft.kills==2 and ui.draft.demote and ui.draft.setup==5 and ui.draft.damage==125,"combined player rules"):return
	await _click(ui.save_btn)
	await _click(_btn("Defaults"))
	if not check(ui.draft.order.size()==25 and ui.draft.setup==0, "defaults reset both tabs"):return
	await _click(_btn("Load preset"))
	if not check(ui.draft.length==100 and ui.draft.damage==125 and ui.draft.order.size()==3, "disk preset round trip"):return
	await _click(ui.apply_btn)
	if not check(not ui.visible and manager.get_rules("GUN GAME").length==100,"applied"):return
	await _key(KEY_F6)
	if not check(ui.visible, "F6 opens"):return
	await _click(_btn("Close quarters"))
	await _click(_btn("50"))
	await _click(ui.fields.kills)
	await _click(ui.fields.demote)
	await frames(400)
	await shot("Match-Rules")
	await _click(_btn("Shuffle"))
	var shuffled = ui.draft.order.duplicate()
	shuffled.sort()
	var original = ["kedr","fk_lynx","mp","fk_swift","fk_vector","fk_bison","fk_sable","toz","fk_hush"]
	original.sort()
	if not check(shuffled == original,"shuffle preserves order contents"):return
	await _key(KEY_ESCAPE)
	if not check(not ui.visible and manager.get_rules("GUN GAME").length==100, "cancel keeps applied roster"):return
	for caption in ["CASH RUN","BANK RAID","DEFUSAL","VIP","HOSTAGE","TEAM DEATHMATCH","FREEPLAY","UNDERCOVER","ARENA"]:
		if not await choose_mode(caption): return
		await _click(ui.trigger)
		if not check(ui.visible and ui.caption==caption, "open "+caption):return
		if caption in ui.Rules.CUSTOM:
			var k: String = {"DEFUSAL":"fuse","BANK RAID":"case_target","CASH RUN":"fixed_bag"}[caption]
			await _click(ui.fields[k])
			await _click(_btn("PLAYER RULES"))
		await _click(ui.fields.protection)
		if not check(ui.draft.protection==0 and ui.fields.has("setup") == (caption!="FREEPLAY"),"player options "+caption):return
		await _click(ui.apply_btn)
		if not check(manager.get_rules(caption).protection==0,"separate overrides "+caption):return
	var bad = ui.Rules.normalize("GUN GAME",{"order":["invalid"],"length":500,"kills":-5,"demote":"yes","damage":-20})
	if not check(bad.order.size()==25 and bad.length==100 and bad.kills==1 and not bad.demote and bad.damage==100, "malformed options bounded"): return
	if args.has("menu"):return
	if not await choose_mode("GUN GAME"):return
	for row in lobby.level_picker_vbox.get_children():
		if row.visible and not row.select_button.disabled and row.level_reference.name=="Street":
			await load_mode(row, "GUN GAME")
			break
	if failed: return
	if not check(mode.GUNS.size()==100 and mode.GUNS[99]=="mp" and mode.kills_per_stage==2 and mode.setup_length==5 and mode.round_length==2700,"applied UI choices reached match"):return
	var data = Globals.main.world.level_spawner.spawned_objects[0].data
	var raw = var_to_bytes(data)
	var snapshot = bytes_to_var(raw).gamemode_settings.other_settings.mp_rules_190
	if not check(snapshot==manager.get_rules("GUN GAME"), "serialized snapshot " + str(raw.size()) + " bytes"):return
	mode.return_to_lobby()
	await frames(45)
