extends "round.gd"
## Check native Freeplay listings after standalone preview cleanup.
## Run catalog first, then grid -Extra 1 or grid -Extra 2.

func _amount(id: String) -> int:
	var count := 0
	for item in Globals.main.world.object_spawner.get_children():
		if item is Item and item.id == id:
			count += 1
	return count

func _play() -> bool:
	if not await super._play():
		return false
	var mode = Globals.gamemode
	var box = mode.find_child("spawnable_item_box", true, false)
	if not is_instance_valid(box) or box.has_meta("fk_freeplay"):
		return _fail("wrong standalone spawnable box")
	var panel = box.get_node("../../..")
	panel._on_yes_button_hold_pressed()
	panel.toggle(true)
	await _frames(8)
	var entries := {}
	for button in box.get_children():
		if button is SpawnableListing and not button.keywords.is_empty():
			entries[button.keywords.front()] = button
	if entries.is_empty():
		return _fail("no standalone spawnables")
	print("TEST GRID entries=", entries.size())
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	for id in ["rpk", "saiga"]:
		var ammo: String = "magazine_" + id
		if not entries.has(id) or entries.has(ammo):
			return _fail(id + " listing or hidden ammo")
		panel.filter_text.text = id
		panel.filter(id)
		await _frames(4)
		var button = entries[id]
		if not button.visible or not button.icon_texturerect.texture or button.text.is_empty() or not button.keywords.has("weapon"):
			return _fail(id + " stock name, icon or search")
		var weapons := _amount(id)
		button.pressed.emit()
		await _frames(20)
		if _amount(id) != weapons + 1:
			return _fail("spawn " + id)
		var spares := _amount(ammo)
		button.gui_input.emit(right)
		await _frames(20)
		if _amount(ammo) != spares + 1:
			return _fail("extra magazine " + id)
		print("TEST GRID working name=", button.text, " weapon=", id, " spare=", ammo)
	panel.toggle(false)
	print("TEST GRID PASS")
	return true
