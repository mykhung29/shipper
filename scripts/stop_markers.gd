extends Node2D
## Dấu chỉ điểm lấy/giao trên cửa, mũi tên quanh người chơi, và bảng tên quán.

const PICK := Color("f6a33c")
const DROP := Color("ec4a62")
const DARK := Color("16151f")
const ICONS := ["food", "drink", "goods", "parcel", "special", "garage", "station", "home", "sight", "clothes", "bike"]
const BIKE := 10  ## ô biểu tượng xe đậu

var player: Player
var _icons: Texture2D = load("res://assets/sprites/icons.png")
var _places: Array[CityLayout.Building] = CityMap.places()


func _ready() -> void:
	z_index = 50


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var here := Game.player_pos
	for b in _places:
		var d := b.door.distance_to(here)
		if d < maxf(330.0, 540.0 / Game.view_zoom):
			_tag(b, d < 60)
	var bob := roundf(sin(Time.get_ticks_msec() / 180.0) * 3.0)
	_draw_parked(bob)
	for o in Orders.active:
		var at := Orders.stop_of(o).door
		var color := DROP if o.picked else PICK
		var p := Iso.at(at) + Vector2(0, -44 + bob)
		_tri(p + Vector2(0, 11), Vector2.DOWN, 12, DARK)
		_tri(p + Vector2(0, 8), Vector2.DOWN, 8, color)
	var now := Orders.current()
	var goal: Vector2 = Gps.pin.pos if Gps.pin else (Orders.stop_of(now).door if now else here)
	var tint := Color("5cb8ff") if Gps.pin else (DROP if now and now.picked else PICK)
	if Gps.pin:  # ghim xanh ở nơi đã chọn trên bản đồ
		var top := Iso.at(goal) + Vector2(0, -44 + bob)
		_tri(top + Vector2(0, 11), Vector2.DOWN, 12, DARK)
		_tri(top + Vector2(0, 8), Vector2.DOWN, 8, tint)
	if goal.distance_to(here) > 60:
		var c := Iso.at(here)
		var dir := (Iso.at(goal) - c).normalized() * Vector2(1, 0.6)
		_tri(c + dir * 50, dir.normalized(), 10, DARK)
		_tri(c + dir * 47.5, dir.normalized(), 6.5, tint)


## Xe đang đậu: biểu tượng nhún trên xe. Chiếc vừa dùng mà ở ngoài tầm nhìn thì có thêm dấu quanh người
## chơi, chỉ hướng và ghi khoảng cách.
func _draw_parked(bob: float) -> void:
	var cam := get_viewport().get_camera_2d()
	var me := Iso.at(Game.player_pos)
	for id: String in Game.vehicles:
		if id == Game.riding:
			continue
		var pos: Vector2 = Game.vehicles[id].pos
		var at := Iso.at(pos)
		var off := (at - me) * cam.zoom.x
		var mine := id == Game.last_vehicle and Game.riding == ""
		if off.length() < 1100.0:
			var p := (at - Vector2(0, 40.0 + (bob if mine else 0.0))).round()
			if mine:
				_tri(p + Vector2(0, 7), Vector2.DOWN, 9, DARK)
			_icon(p, BIKE)
		if mine and (absf(off.x) > 330.0 or absf(off.y) > 230.0):
			var dir := off.normalized()
			draw_set_transform(me + dir * Vector2(250, 190) / cam.zoom.x, 0, Vector2.ONE / cam.zoom.x)
			var words := Gps.meters(pos.distance_to(Game.player_pos))
			var w := UiKit.font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
			_tri(dir * Vector2(62 + w / 2, 42), dir, 15, Color("5cb8ff"))
			draw_style_box(UiKit.box(DARK, 6, 2, 0, Color("5cb8ff")), Rect2(-w / 2 - 26, -18, w + 52, 36))
			draw_texture_rect_region(_icons, Rect2(-w / 2 - 20, -14, 28, 28), Rect2(BIKE * 20, 0, 20, 20))
			draw_string(UiKit.font(), Vector2(-w / 2 + 16, 7), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("f4ecd8"))
			draw_set_transform(Vector2.ZERO)


func _icon(p: Vector2, i: int) -> void:
	draw_texture_rect_region(_icons, Rect2(p - Vector2(10, 20), Vector2(20, 20)), Rect2(i * 20, 0, 20, 20))


## Ô biểu tượng, lại gần thì hiện thêm tên trong khung đen.
func _tag(b: CityLayout.Building, named: bool) -> void:
	var lift := minf(44.0 + CityLayout.height_of(b.sprite) * 1.28, 150.0) if b.tiles.size.y == 5 else 132.0
	var p := (Iso.at(b.door) - Vector2(0, lift)).round()
	_icon(p, ICONS.find("clothes" if Wardrobe.sells_at(b) else b.kind))
	if not named:
		return
	var font := UiKit.font()
	var w := font.get_string_size(b.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	# chữ luôn giữ cỡ cố định trên màn hình, zoom mức nào cũng đọc được
	draw_set_transform(p, 0, Vector2.ONE / get_viewport().get_camera_2d().zoom.x)
	draw_style_box(UiKit.box(DARK, 5, 0, 0), Rect2(-w / 2 - 10, 1, w + 20, 38))
	draw_string(font, Vector2(-w / 2, 30), b.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("f4ecd8"))
	draw_set_transform(Vector2.ZERO)


func _tri(tip: Vector2, dir: Vector2, s: float, color: Color) -> void:
	var side := dir.orthogonal() * s * 0.8
	draw_colored_polygon(PackedVector2Array([tip, tip - dir * s * 1.4 + side, tip - dir * s * 1.4 - side]), color)
