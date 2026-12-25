class_name CityMap
extends Control
## Bản đồ nhìn thẳng từ trên xuống, vẽ từ CityLayout. Bản đồ nhỏ là ô vuông luôn lấy người chơi làm tâm;
## bản đồ lớn (phím M) hiện cả thành phố, chú thích quán xá ở cột bên phải.

const GROUND := {
	CityLayout.T.SIDEWALK: Color("948e80"), CityLayout.T.PATH: Color("a09680"), CityLayout.T.PLAZA: Color("b0a48e"),
	CityLayout.T.SQUARE: Color("484a56"), CityLayout.T.WATER: Color("3c6a74"), CityLayout.T.WATER2: Color("3c6a74"), CityLayout.T.FIELD: Color("6a4c36"), CityLayout.T.WALL: Color("a05c4e"),
}
const KINDS := {
	"home": Color("f29e4c"), "food": Color("e06050"), "drink": Color("a46e50"), "goods": Color("6aa464"),
	"parcel": Color("5680ba"), "special": Color("a070b4"), "garage": Color("5c5c74"), "station": Color("eeb240"),
	"resident": Color("c0a684"), "sight": Color("c86852"),
}

const MAJOR := {
	"palace": "Dinh Độc Lập", "cathedral": "Nhà thờ Đức Bà", "post_office": "Bưu điện", "market": "Chợ Bến Thành", "opera": "Nhà hát TP",
	"city_hall": "UBND TP", "museum": "Bảo tàng", "college": "Cao Thắng", "bitexco": "Bitexco",
}

const MINI := 176.0  ## cạnh của bản đồ nhỏ
const LEGEND := 366.0  ## bề ngang phần chú thích của bản đồ lớn

var px := 1.5  ## số px cho mỗi ô
var big := false
var _tex: ImageTexture
var _icons: Texture2D = load("res://assets/sprites/icons.png")
var _offset := Vector2.ZERO
var _was := Vector2.ZERO
var _heading := Vector2.UP


func _init(scale_px: float, is_big: bool) -> void:
	px = scale_px
	big = is_big
	custom_minimum_size = Vector2(Game.layout.size) * px + Vector2(LEGEND, 0) if is_big else Vector2(MINI, MINI)
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE


## Các địa điểm có tên, đánh số trên bản đồ lớn.
static func places() -> Array[CityLayout.Building]:
	return Game.layout.buildings.filter(func(b: CityLayout.Building) -> bool: return b.kind != "resident")


func _ready() -> void:
	var l := Game.layout
	var img := Image.create_empty(l.size.x, l.size.y, false, Image.FORMAT_RGB8)
	for y in l.size.y:
		for x in l.size.x:
			var t := l.tile(Vector2i(x, y))
			img.set_pixel(x, y, Color("3c3e4a") if l.is_road(Vector2i(x, y)) else GROUND.get(t, Color("5e7a3c")))
	for b in l.buildings:
		img.fill_rect(b.tiles, KINDS[b.kind])
	_tex = ImageTexture.create_from_image(img)


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	_offset = Vector2.ZERO if big else (Game.player_pos / CityLayout.TILE * px - size / 2).clamp(Vector2.ZERO, Vector2(Game.layout.size) * px - size)
	draw_texture_rect(_tex, Rect2(-_offset, Vector2(Game.layout.size) * px), false)
	var r := 5.0 if big else 3.5
	var path := Gps.current()
	if path.size() > 1:
		var line := PackedVector2Array()
		for p in path:
			line.append(_to_map(p))
		draw_polyline(line, UiKit.EDGE, r + 1.5)
		draw_polyline(line, Color("5cb8ff"), r - 1.0)
	if big:
		_draw_names(get_theme_default_font())
	_dot(Game.layout.home.door, r, KINDS.home)
	for o in Orders.active:
		_dot(Orders.stop_of(o).door, r + 1, Color("e4506a") if o.picked else Color("f6a33c"))
	for id: String in Game.vehicles:
		if id != Game.riding:
			_bike(id)
	if Game.player_pos.distance_to(_was) > 0.5:
		_heading = _was.direction_to(Game.player_pos)
		_was = Game.player_pos
	var me := _to_map(Game.player_pos)
	for k: Array in [[r + 5, UiKit.EDGE], [r + 3, Color.WHITE], [r, Color("4a90e0")]]:  # mũi tên chỉ hướng đang đi
		var f: Vector2 = _heading * k[0]
		draw_colored_polygon(PackedVector2Array([me + f * 1.3, me - f * 0.8 + f.orthogonal() * 0.9, me - f * 0.3, me - f * 0.8 - f.orthogonal() * 0.9]), k[1])


## Chỗ đậu xe. Trên bản đồ nhỏ, chiếc vừa dùng luôn hiện: ở xa thì ghim vào mép.
func _bike(id: String) -> void:
	var p := _to_map(Game.vehicles[id].pos)
	var half := Vector2(10, 10)
	var last := id == Game.last_vehicle and Game.riding == ""
	if not big:
		if last:
			p = p.clamp(half, size - half)
		elif not Rect2(Vector2.ZERO, size).has_point(p):
			return
	draw_texture_rect_region(_icons, Rect2((p - half).round(), half * 2), Rect2(200, 0, 20, 20), Color.WHITE if last or big else Color(1, 1, 1, 0.75))
	if big:
		_text(get_theme_default_font(), p + Vector2(13, 5), Game.VEHICLES[id].name, 14, Color("9ad4ff"))


## Mốc lớn ghi tên thẳng lên bản đồ, quán xá đánh số và chú thích ở cột bên phải, tên đường nằm dọc theo đường.
func _draw_names(font: Font) -> void:
	var taken: Array[Vector2] = []  # các điểm đã có chữ, để tên đường né ra
	var listed: Array[CityLayout.Building] = []
	for b in places():
		var at := _to_map(Vector2(b.tiles.position * 16) + Vector2(b.tiles.size) * 8)
		if MAJOR.has(b.sprite):
			var w := _width(font, MAJOR[b.sprite], 16)
			_text(font, at + Vector2(-w / 2, 5), MAJOR[b.sprite], 16, Color.WHITE)
			for x in range(0, int(w) + 1, 8):
				taken.append(at + Vector2(x - w / 2, 0))
		else:
			listed.append(b)
			var n := str(listed.size())
			_text(font, at + Vector2(-_width(font, n, 13) / 2, 4), n, 13, UiKit.INK)
			taken.append(at)
	_draw_streets(font, taken)
	@warning_ignore("integer_division")
	var rows := (listed.size() + 1) / 2
	for i in listed.size():
		@warning_ignore("integer_division")
		var at := Vector2(size.x - LEGEND + 12 + i / rows * (LEGEND / 2 - 2), 14 + i % rows * minf(19.0, size.y / rows))
		draw_circle(at + Vector2(3, -4), 3.5, KINDS[listed[i].kind])
		_text(font, at + Vector2(10, 0), "%d. %s" % [i + 1, listed[i].name], 13, UiKit.INK)


func _draw_streets(font: Font, taken: Array[Vector2]) -> void:
	for r: Array in CityLayout.ROADS:
		var along_x: bool = r[0] == "h"
		var from := _to_map(Game.layout.crossing(Vector2i(r[2], r[1]) if along_x else Vector2i(r[1], r[3])))
		var to := _to_map(Game.layout.crossing(Vector2i(r[3], r[1]) if along_x else Vector2i(r[1], r[2])))
		var dir := from.direction_to(to)
		var w := _width(font, r[4], 14)
		var room := maxf(0.0, from.distance_to(to) - w)
		# thử lần lượt từ giữa đường ra hai đầu, lấy chỗ trống đầu tiên
		var best := from + dir * room / 2
		var best_gap := -1.0
		for k in 15:
			var start := from + dir * room * (0.5 + (k + 1) / 2 * (0.07 if k % 2 else -0.07))
			var gap := 14.0
			for p in taken:
				gap = minf(gap, p.distance_to(Geometry2D.get_closest_point_to_segment(p, start, start + dir * w)))
			if gap > best_gap:
				best = start
				best_gap = gap
		for x in range(0, int(w) + 1, 8):
			taken.append(best + dir * x)
		draw_set_transform(best, dir.angle())
		_text(font, Vector2(0, 5), r[4], 14, Color("ffe9a8"))
		draw_set_transform(Vector2.ZERO)


func _width(font: Font, text: String, s: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x


func _text(font: Font, at: Vector2, text: String, s: int, color: Color) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, 5, UiKit.EDGE)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, color)


func _to_map(world: Vector2) -> Vector2:
	return world / CityLayout.TILE * px - _offset


func _dot(world: Vector2, r: float, color: Color) -> void:
	var p := _to_map(world)
	if not big:  # điểm ở xa thì ghim vào mép bản đồ nhỏ
		p = p.clamp(Vector2(r + 2, r + 2), size - Vector2(r + 2, r + 2))
	draw_circle(p, r + 1.5, UiKit.EDGE)
	draw_circle(p, r, color)
