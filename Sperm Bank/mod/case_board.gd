extends CanvasLayer
## Hold F8 for the supplied location photographs. No input bindings are changed.

var _board := ColorRect.new()
var _hint := Label.new()
var _loaded := false
var photos: Array[TextureRect] = []


func _ready() -> void:
	layer = 6
	visible = false
	add_child(_hint)
	add_child(_board)


func setup(content: String, target := 0) -> void:
	if content.is_empty():
		return
	var files := ["t286.png", "t259.png", "t322.png", "t190.png"]
	if target in [1, 2]:
		files = files.slice(2 * (target - 1), 2 * target)
	for file in files:
		var path := content.path_join(file)
		if not FileAccess.file_exists(path):
			return
		var image := Image.load_from_file(path)
		if not image or image.is_empty():
			return
		var picture := TextureRect.new()
		picture.texture = ImageTexture.create_from_image(image)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		photos.append(picture)
		_board.add_child(picture)

	_hint.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hint.offset_left = -185
	_hint.offset_right = 185
	_hint.offset_top = 12
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_constant_override("outline_size", 5)
	_hint.add_theme_font_size_override("font_size", 15)
	_hint.text = "HOLD F8    /    OBJECTIVE PHOTOS"
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_board.color = Color(0.018, 0.031, 0.04, 0.95)
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.hide()
	for i in photos.size():
		var x := 0.09 if i % 2 == 0 else 0.505
		var y := 0.32 if target != 0 else (0.137 if i < 2 else 0.573)
		_rect(photos[i], x, y, 0.405, 0.355)
	if target != 2:
		_caption("SPECIMEN A    /    SECURITY ROOM", 0.26 if target == 1 else 0.077)
	if target != 1:
		_caption("SPECIMEN B    /    VAULT", 0.26 if target == 2 else 0.513)
	_loaded = true


func _rect(control: Control, x: float, y: float, w: float, h: float) -> void:
	control.anchor_left = x
	control.anchor_top = y
	control.anchor_right = x + w
	control.anchor_bottom = y + h


func _caption(title: String, y: float) -> void:
	var label := Label.new()
	_board.add_child(label)
	_rect(label, 0.09, y, 0.82, 0.054)
	label.text = title
	label.modulate = Color("ffc766")
	label.add_theme_font_size_override("font_size", 20)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_for(active: bool) -> void:
	visible = active and _loaded
	_board.visible = visible and Input.is_key_pressed(KEY_F8)
	_hint.visible = visible and not _board.visible
