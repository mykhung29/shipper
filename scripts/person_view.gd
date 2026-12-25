class_name PersonView
extends Node2D
## Hình một người: 8 hướng, hàng 0-3 là bước chân, các hàng sau (nếu có) là dáng riêng:
## khách du lịch 4 = giơ máy chụp, 5 = tạo dáng; CSGT 4 = giơ tay dừng, 5 = dang tay, 6 = vẫy đi.

const FOOT := {64: 22, 80: 22, 112: 40}  ## cạnh ô hình -> số px từ bàn chân tới đáy ô

var _sprite := Sprite2D.new()
var _wear: Sprite2D  ## lớp quần áo nhuộm màu, chỉ người chơi có
var _bubble := Node2D.new()  ## vẽ trên cùng để nhà, cây không che mất chữ
var _words := ""
var _words_left := 0.0
var _flash := 0.0


func _init(look: String) -> void:
	var shade := Sprite2D.new()
	shade.texture = preload("res://assets/sprites/shade_small.png")
	shade.scale = Vector2(0.7, 0.7)
	add_child(shade)
	_sprite.texture = load("res://assets/sprites/%s.png" % look)
	@warning_ignore("integer_division")
	var cell := _sprite.texture.get_width() / 8
	_sprite.hframes = 8
	@warning_ignore("integer_division")
	_sprite.vframes = _sprite.texture.get_height() / cell
	_sprite.offset.y = FOOT[cell] - cell / 2.0
	add_child(_sprite)
	if look.begins_with("dog_") or look.begins_with("cat_"):
		_bubble.position.y = 34  # con vật thấp nên bong bóng nằm thấp theo
	_bubble.z_index = 40
	_bubble.draw.connect(_draw_words)
	add_child(_bubble)
	set_process(false)


func pose(dir: int, step := 0) -> void:
	_sprite.frame = mini(step, _sprite.vframes - 1) * 8 + dir
	if _wear:
		_wear.frame = _sprite.frame


## Mặc đồ cho người chơi (xem Wardrobe).
func wear(outfit: Dictionary, mat: ShaderMaterial) -> void:
	Wardrobe.dress(mat, outfit)
	if _wear == null:
		_wear = Sprite2D.new()
		_wear.hframes = _sprite.hframes
		_wear.vframes = _sprite.vframes
		_wear.offset = _sprite.offset
		_wear.material = mat
		add_child(_wear)
	_sprite.texture = load("res://assets/sprites/%s.png" % Wardrobe.look(outfit))
	_wear.texture = load("res://assets/sprites/%s_do.png" % Wardrobe.look(outfit))
	_wear.frame = _sprite.frame


## Bong bóng lời nói trên đầu.
func say(words: String, seconds := 3.5) -> void:
	_words = words
	_words_left = seconds
	set_process(true)
	queue_redraw()


## Đèn flash lóe lên.
func flash() -> void:
	_flash = 0.14
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_words_left -= delta
	_flash -= delta
	if _words_left <= 0.0:
		_words = ""
	if _words == "" and _flash <= 0.0:
		set_process(false)
	queue_redraw()
	_bubble.queue_redraw()


func _draw() -> void:
	if _flash > 0.0:
		draw_circle(Vector2(0, -36), 15, Color(1, 1, 0.92, 0.28))
		draw_circle(Vector2(0, -36), 7, Color(1, 1, 0.95, 0.75))


func _draw_words() -> void:
	if _words == "":
		return
	var font := UiKit.font()
	var w := font.get_string_size(_words, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	_bubble.draw_rect(Rect2(-w / 2 - 5, -76, w + 10, 18), Color("16151f"))
	_bubble.draw_rect(Rect2(-w / 2 - 4, -75, w + 8, 16), Color("f4ecd8"))
	_bubble.draw_string(font, Vector2(-w / 2, -62), _words, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("2a2430"))
