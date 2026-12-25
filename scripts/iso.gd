class_name Iso
## Luật chơi chạy trên bản đồ phẳng (x, y); mọi thứ hiển thị đi qua phép chiếu isometric 2:1 này.
## Phải khớp với tools/iso.py.

const UP := 1.837  ## px trên màn hình cho mỗi đơn vị chiều cao


static func at(p: Vector2) -> Vector2:
	return Vector2((p.x - p.y) * 1.5, (p.x + p.y) * 0.75)


static func snapped_at(p: Vector2) -> Vector2:
	return at(p).round()


## Hướng bấm phím trên màn hình -> hướng trên bản đồ.
static func from_screen(d: Vector2) -> Vector2:
	return Vector2(d.x + d.y, d.y - d.x).normalized() * minf(d.length(), 1.0)


## Cột trong sheet 8 hướng.
static func dir8(v: Vector2) -> int:
	return posmod(roundi(v.angle() / (PI / 4)), 8)
