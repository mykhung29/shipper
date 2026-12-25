extends Node2D
## Vệt GPS màu xanh trên mặt đường, chạy bên phải theo hướng đi.

const LANE := 22.0  ## lệch sang phải so với tim đường
const COLOR := Color(0.25, 0.66, 1.0, 0.8)
const EDGE := Color(0.04, 0.1, 0.26, 0.55)

var _drawn := PackedVector2Array()


func _process(_delta: float) -> void:
	var path := Gps.current()
	if path != _drawn:
		_drawn = path
		queue_redraw()


func _draw() -> void:
	if _drawn.size() < 4 or _drawn[0].distance_to(_drawn[-1]) < 40.0:
		return
	var road := _drawn.slice(1, -1)
	var line := PackedVector2Array()
	for i in road.size():
		var side := Vector2.ZERO
		if i > 0:
			side += _right(road[i - 1].direction_to(road[i]))
		if i < road.size() - 1:
			side += _right(road[i].direction_to(road[i + 1]))
		line.append(Iso.at(road[i] + side * LANE))
	line.append(Iso.at(_drawn[-1]))
	draw_polyline(line, EDGE, 13.0)
	draw_polyline(line, COLOR, 8.0)
	draw_circle(line[-1], 9.0, EDGE)
	draw_circle(line[-1], 6.0, COLOR)


static func _right(dir: Vector2) -> Vector2:
	return Vector2(-dir.y, dir.x)
