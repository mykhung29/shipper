extends Node2D
## Mớ dây điện chằng chịt nối các cột trên cùng một con đường.

const HEIGHT := 62.0

var rows: Array


func _ready() -> void:
	z_index = 40


func _draw() -> void:
	for row: Array in rows:
		for i in range(1, row.size()):
			if row[i - 1].distance_to(row[i]) > 300:
				continue
			for w in 6:
				var side := Vector2(0, w * 3.0 - 7.5)
				var up := Vector2(0, -(HEIGHT - (w % 3) * 4) * Iso.UP)
				var start := Iso.at(row[i - 1] + side) + up
				var end := Iso.at(row[i] + side) + up
				var pts := PackedVector2Array()
				for k in 17:
					var t := k / 16.0
					pts.append(start.lerp(end, t) + Vector2(0, (12 + w * 3) * 4 * t * (1 - t)))
				draw_polyline(pts, Color(0.09, 0.08, 0.12, 0.8), 1.0)
