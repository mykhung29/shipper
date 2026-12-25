extends Control
## Màn hình chính.

var _note: Label
var _confirming := false


func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.texture = load("res://assets/title_bg.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Color(0.62, 0.6, 0.68)
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	add_child(col)
	var title := UiKit.label("SHIPPER LIFE", 72, UiKit.YELLOW)
	title.add_theme_color_override("font_outline_color", UiKit.EDGE)
	title.add_theme_constant_override("outline_size", 18)
	col.add_child(title)
	if Game.has_save():
		col.add_child(UiKit.button("Chơi tiếp", _continue))
	col.add_child(UiKit.button("Chơi mới", _new))
	col.add_child(UiKit.button("Thoát", get_tree().quit, UiKit.SOFT))
	_note = UiKit.label("Thích thì mở app chạy đơn, không thì cứ dạo Sài Gòn.", 17)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_note)
	col.set_anchors_and_offsets_preset(PRESET_CENTER_TOP, PRESET_MODE_MINSIZE, 170)
	col.grow_horizontal = GROW_DIRECTION_BOTH


func _continue() -> void:
	if Game.load_game():
		get_tree().change_scene_to_file("res://scenes/world.tscn")
	else:
		_note.text = "File lưu bị hỏng hoặc từ phiên bản cũ. Bạn có thể bắt đầu ván mới."


func _new() -> void:
	if Game.has_save() and not _confirming:
		_confirming = true
		_note.text = "Ván cũ sẽ bị ghi đè. Bấm “Chơi mới” lần nữa để chắc chắn."
		return
	Game.new_game()
	get_tree().change_scene_to_file("res://scenes/world.tscn")
