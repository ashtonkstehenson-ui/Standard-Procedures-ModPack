extends Node

# Only the standalone launcher needs this fix. The full mod pack handles
# previews in Game Modes/mod/register.gd, including Field Kit listings.
func _ready() -> void:
	while not is_instance_valid(Globals.main) or not Globals.main.is_node_ready():
		await get_tree().process_frame
	if has_node("/root/GameModes"):
		return
	Globals.main.world.level_spawner.child_entered_tree.connect(_watch_level)

func _watch_level(node: Node) -> void:
	if node is Level:
		node.child_entered_tree.connect(_watch_mode)

func _watch_mode(node: Node) -> void:
	if node is GamemodeManager:
		for box in node.find_children("spawnable_item_box", "HFlowContainer", true, false):
			box.child_entered_tree.connect(_prepare_listing)

# The native item list builds a temporary 3D scene per entry. It never adds
# those previews to the tree, so removing the menu cannot release them.
# Keep the original buttons, icons, filters, colours and input handlers.
class ItemPreview extends SpawnableListing:
	func setup(id: String) -> String:
		var preview: Node3D = Globals.object_list[id].instantiate()
		var ammunition := ""
		if not is_instance_valid(preview):
			queue_free()
			return ammunition
		if preview.is_in_group("magazine") and id != "vog_grenade":
			queue_free()
		else:
			icon_texturerect.texture = Globals.get_item_inventory_icon(id)
			text = preview.inventory_name if preview is Item else id.capitalize()
			keywords.append(id)
			if preview is Item:
				keywords.append(text)
			if preview is Melee:
				keywords.append("melee")
			if preview is Medicine:
				keywords.append("medicine")
			if preview is Weapon:
				keywords.append("weapon")
				if not preview.valid_magazine_ids.is_empty():
					ammunition = preview.valid_magazine_ids.front()
			set_color(preview)
			if not preview is PhysicsObject:
				queue_free()
		preview.free()
		return ammunition

func _prepare_listing(button: Node) -> void:
	if button is SpawnableListing:
		button.set_script(ItemPreview)
