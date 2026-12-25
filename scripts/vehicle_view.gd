class_name VehicleView
extends Node2D
## Hình xe (kèm người lái nếu có), 16 hướng. Nửa dưới mỗi sheet là lớp sơn để nhuộm màu.
## Xe hai bánh có thêm hàng dáng nghiêng trái, nghiêng phải. Xe bốn bánh dài nên được cắt thành dải dọc,
## mỗi dải sắp trước/sau riêng, nhờ vậy xe máy chạy sát bên không bị vẽ đè sai.

const DIRS := 16
## nửa dài, nửa rộng (đơn vị bản đồ) của xe bốn bánh
const BIG := {"car": Vector2(21, 9.6), "sedan": Vector2(22, 9.6), "suv": Vector2(22, 10), "taxi": Vector2(20.5, 9.6), "supercar": Vector2(22.5, 10.4),
	"bus_green": Vector2(39, 11), "bus_blue": Vector2(39, 11), "bus_cyan": Vector2(39, 11)}
const TWO_WHEELS := Vector2(12.5, 4.2)

var _strips: Array[Sprite2D] = []
var _paints: Array[Sprite2D] = []
var _wear: Sprite2D  ## quần áo người chơi, nhuộm bằng Wardrobe.mine()
var _shade := Sprite2D.new()
var _under := Polygon2D.new()
var _sheet := ""
var _size := 80
var _foot := 22
var _rows := 1
var _row := 0
var _lean_row := -1  ## hàng nghiêng trái; -1 nếu xe không nghiêng
var _dir := -1
var _shown_row := -1


static func half_size(kind: String) -> Vector2:
	return BIG.get(kind, TWO_WHEELS)


func _init() -> void:
	y_sort_enabled = true
	_shade.texture = preload("res://assets/sprites/shade_small.png")
	_shade.scale = Vector2(1.35, 1.35)
	_shade.position.y = -20
	_shade.offset.y = 20 / 1.35
	add_child(_shade)
	_under.color = Color(0.055, 0.06, 0.11, 0.36)
	_under.position.y = -60
	_under.offset.y = 60
	add_child(_under)


## Xe của người chơi: ridden = có shipper và thùng hàng trên xe.
## guest >= 0: có khách ngồi sau thay cho thùng hàng.
func show_vehicle(id: String, ridden: bool, guest := -1) -> void:
	_dress("%s_khach_%d" % [id, guest] if guest >= 0 else id, ridden and not BIG.has(id))
	if BIG.has(id):
		_use(id, 1, 0, -1, Game.PAINTS[Game.vehicles[id].paint][1])
	elif guest >= 0:
		_use("%s_khach_%d" % [id, guest], 3, 0, 1, Game.PAINTS[Game.vehicles[id].paint][1])
	else:
		_use(id, 4, int(ridden), 2 if ridden else -1, Game.PAINTS[Game.vehicles[id].paint][1])


## Xe trưng bày trong shop.
func show_model(id: String, paint: int) -> void:
	_use(id, 1 if BIG.has(id) else 4, 0, -1, Game.PAINTS[paint][1])


func _dress(sheet: String, on: bool) -> void:
	if on and _wear == null:
		_wear = _strip(null)
		_wear.material = Wardrobe.mine()
	if _wear:
		_wear.visible = on
		if on:
			_wear.texture = load("res://assets/sprites/%s_do.png" % sheet)


## Xe ngoài đường. rider < 0 là xe đậu (hoặc xe bốn bánh).
func show_traffic(kind: String, rider: int, color: Color) -> void:
	if BIG.has(kind):
		_use(kind, 1, 0, -1, color)
	elif kind == "csgt_bike":  # hàng 0 xe trống, hàng 1 có hai người
		_use(kind, 4, int(rider >= 0), 2 if rider >= 0 else -1, color)
	elif rider < 0:
		_use(kind, 4, 0, -1, color)
	else:
		_use("%s_%d" % [kind, rider], 3, 0, 1, color)


func _use(sheet: String, rows: int, row: int, lean_row: int, color: Color) -> void:
	_rows = rows
	_row = row
	_lean_row = lean_row
	_shown_row = -1
	if sheet != _sheet:
		_sheet = sheet
		var bus := sheet.begins_with("bus")
		_size = 200 if bus else (112 if BIG.has(sheet) else 80)
		_foot = 56 if bus else (40 if BIG.has(sheet) else 22)
		_shade.visible = not BIG.has(sheet)
		_under.visible = BIG.has(sheet)
		for s in _strips + _paints:
			s.queue_free()
		_strips.clear()
		_paints.clear()
		var tex: Texture2D = load("res://assets/sprites/%s.png" % sheet)
		var n := 10 if bus else (7 if BIG.has(sheet) else 1)
		for i in n:
			_strips.append(_strip(tex))
			if not bus:  # xe buýt không có lớp sơn
				_paints.append(_strip(tex))
	if _wear:
		move_child(_wear, -1)
	for p in _paints:
		p.modulate = color
	var angle := maxi(_dir, 0) * TAU / DIRS
	_dir = -1
	face(angle)


func _strip(tex: Texture2D) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.region_enabled = true
	add_child(s)
	return s


## angle = góc trên bản đồ phẳng; lean = -1 nghiêng trái, 1 nghiêng phải.
func face(angle: float, lean := 0) -> void:
	var dir := posmod(roundi(angle / (TAU / DIRS)), DIRS)
	var row := _row if lean == 0 or _lean_row < 0 else _lean_row + int(lean > 0)
	if (dir == _dir and row == _shown_row) or _strips.is_empty():
		return
	_dir = dir
	_shown_row = row
	@warning_ignore("integer_division")
	var w := _size / _strips.size()
	var foot := _footprint(dir) if _strips.size() > 1 else PackedVector2Array()
	_under.polygon = foot
	for i in _strips.size():
		var x := i * w - _size / 2.0
		var base := _near_edge(foot, x + w / 2.0) if foot else 0.0
		for layer: Sprite2D in ([_strips[i], _paints[i]] if _paints else [_strips[i]]):
			var paint := _paints and layer == _paints[i]
			layer.region_rect = Rect2(dir * _size + i * w, (row + (_rows if paint else 0)) * _size, w, _size)
			layer.position = Vector2(x, base)
			layer.offset.y = _foot - _size - base
	if _wear and _wear.visible:
		_wear.region_rect = Rect2(dir * _size, row * _size, _size, _size)
		_wear.position = Vector2(-_size / 2.0, 0)
		_wear.offset.y = _foot - _size


func _footprint(dir: int) -> PackedVector2Array:
	var half := half_size(_sheet)
	var f := Vector2.from_angle(dir * TAU / DIRS)
	var r := Vector2(-f.y, f.x)
	var out := PackedVector2Array()
	for k: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1)]:
		out.append(Iso.at(f * half.x * k.x + r * half.y * k.y))
	return out


## Mép gần camera nhất của chân xe tại cột x: mốc sắp trước/sau cho dải đó.
static func _near_edge(foot: PackedVector2Array, x: float) -> float:
	var best := -INF
	for i in 4:
		var a := foot[i]
		var b := foot[(i + 1) % 4]
		if absf(a.x - b.x) > 0.01 and x >= minf(a.x, b.x) and x <= maxf(a.x, b.x):
			best = maxf(best, lerpf(a.y, b.y, (x - a.x) / (b.x - a.x)))
	return best - 4.0 if best > -INF else 0.0
