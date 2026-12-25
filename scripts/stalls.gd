extends Node2D
## Bàn cà phê, bàn nhậu, xe đẩy trên vỉa hè: tới giờ thì dọn ra, khuya dọn vào. Quầng sáng là hình cộng màu
## (không phải đèn thật) nên bày bao nhiêu cũng không nặng máy.

var list: Array
var _nodes: Array[Sprite2D] = []
var _shown_at := -1.0


func _ready() -> void:
	y_sort_enabled = true
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	for s: Array in list:
		var n := Sprite2D.new()
		n.texture = load("res://assets/sprites/%s.png" % s[0])
		n.position = Iso.snapped_at(s[1])
		n.offset.y = 12 - n.texture.get_height() / 2.0
		var glow := Sprite2D.new()
		glow.texture = World.glow_texture()
		glow.material = add
		glow.modulate = Color(0.55, 0.36, 0.16)
		glow.position.y = -4
		glow.show_behind_parent = true
		n.add_child(glow)
		add_child(n)
		_nodes.append(n)
	_refresh()


func _process(_delta: float) -> void:
	if absf(Game.hour() - _shown_at) > 0.05:
		_refresh()


func _refresh() -> void:
	var h := Game.hour()
	_shown_at = h
	var night := Game.is_night()
	for i in _nodes.size():
		_nodes[i].visible = h >= list[i][2] and h < list[i][3]
		_nodes[i].get_child(0).visible = night
