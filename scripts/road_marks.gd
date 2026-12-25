extends Node2D
## Mũi tên chỉ hướng sơn trên mặt đường trước đèn tín hiệu của một giao lộ.

const PAINT := Color(0.86, 0.85, 0.8, 0.72)

var node: Vector2i


func _draw() -> void:
	var l := Game.layout
	var exits: Array = l.exits[node]
	for back: Vector2i in exits:
		var dir := -back
		var f := Vector2(dir)
		var r := Traffic._right(dir)
		var right := Vector2i(r)
		for lane: float in [12.0, 34.0]:
			var side := -right if lane < 20 else right
			var at := l.crossing(node) - f * 112 + r * lane
			if dir in exits:
				_arrow(at, f, r, 24.0)
			if side in exits:
				var s := Vector2(side)
				_quad(at + f * (0.0 if dir in exits else 0.0), f, r, 10.0)
				_arrow(at + f * 9, s, f, 11.0)


func _quad(at: Vector2, f: Vector2, r: Vector2, length: float) -> void:
	draw_colored_polygon(PackedVector2Array([Iso.at(at - r * 1.2), Iso.at(at + r * 1.2), Iso.at(at + r * 1.2 + f * length), Iso.at(at - r * 1.2 + f * length)]), PAINT)


func _arrow(at: Vector2, f: Vector2, r: Vector2, length: float) -> void:
	_quad(at, f, r, length - 7)
	draw_colored_polygon(PackedVector2Array([Iso.at(at + f * (length - 7) - r * 3.6), Iso.at(at + f * (length - 7) + r * 3.6), Iso.at(at + f * length)]), PAINT)
