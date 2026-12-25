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
const ARRIVED := 40.0  ## lại gần chừng này là coi như tới nơi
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
	mouse_filter = MOUSE_FILTER_STOP if is_big else MOUSE_FILTER_IGNORE
	if is_big:
		mouse_default_cursor_shape = CURSOR_POINTING_HAND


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


## Bấm vào đâu trên bản đồ lớn thì GPS dẫn tới đó; bấm lại đúng chỗ đang dẫn thì hủy.
func _gui_input(event: InputEvent) -> void:
	if not big or not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	var spot := spot_at(event.position)
	if spot.is_empty():
		return
	Sfx.play("click")
	if Gps.pin and Gps.pin.pos.distance_to(spot.pos) < 24.0:
		Gps.pin = {}
	elif Game.player_pos.distance_to(spot.pos) < ARRIVED:
		Game.toast.emit("Bạn đang ở ngay %s rồi." % spot.name, "info")
	else:
		Gps.pin = spot


## Địa điểm nằm dưới con trỏ: {name, pos}. Ưu tiên chú thích, xe đậu, quán và địa danh, rồi tới nhà dân, đường phố.
func spot_at(at: Vector2) -> Dictionary:
	var listed := _listed()
	if at.x > size.x - LEGEND:
		for i in listed.size():
			if Rect2(_legend_at(i, listed.size()) + Vector2(-4, -15), Vector2(LEGEND / 2 - 6, 19)).has_point(at):
				return {name = listed[i].name, pos = listed[i].door}
		return {}
	var world := at / px * CityLayout.TILE
	for id: String in Game.vehicles:
		if id != Game.riding and _to_map(Game.vehicles[id].pos).distance_to(at) < 11.0:
			return {name = Game.VEHICLES[id].name, pos = Game.vehicles[id].pos}
	var best: CityLayout.Building = null
	var best_d := 11.0
	for b in places():
		var box := Rect2(b.tiles.position * 16, b.tiles.size * 16)
		var d := 0.0 if box.has_point(world) else _to_map(box.get_center()).distance_to(at)
		if d < best_d:
			best = b
			best_d = d
	var tile := Vector2i(world / CityLayout.TILE)
	if best == null:
		for b in Game.layout.buildings:
			if b.tiles.has_point(tile):
				best = b
	if best:
		return {name = best.name if best.kind != "resident" else "nhà %s, %s" % [best.name, best.address], pos = best.door}
	if not Game.layout.in_bounds(tile) or Game.layout.is_solid(tile) or Game.layout.tile(tile) in [CityLayout.T.WATER, CityLayout.T.WATER2]:
		return {}
	var street := Game.layout.street_at(world)
	return {name = "đường " + street if street else Game.layout.district_at(world), pos = world}


## Các nơi có số trên bản đồ lớn, theo thứ tự chú thích.
static func _listed() -> Array[CityLayout.Building]:
	return places().filter(func(b: CityLayout.Building) -> bool: return not MAJOR.has(b.sprite))


func _legend_at(i: int, count: int) -> Vector2:
	@warning_ignore("integer_division")
	var rows := (count + 1) / 2
	@warning_ignore("integer_division")
	return Vector2(size.x - LEGEND + 12 + i / rows * (LEGEND / 2 - 2), 14 + i % rows * minf(19.0, size.y / rows))


## Chỗ đang trỏ chuột: khoanh tròn và ghi tên.
func _draw_hover(font: Font) -> void:
	var mouse := get_local_mouse_position()
	if not Rect2(Vector2.ZERO, size).has_point(mouse):
		return
	var spot := spot_at(mouse)
	if spot.is_empty():
		return
	var p := _to_map(spot.pos)
	draw_arc(p, 9.0, 0, TAU, 24, UiKit.EDGE, 5.0)
	draw_arc(p, 9.0, 0, TAU, 24, UiKit.YELLOW, 2.5)
	var words: String = spot.name
	var w := _width(font, words, 16)
	var at := Vector2(clampf(p.x - w / 2, 6, size.x - w - 6), p.y - 16 if p.y > 40 else p.y + 30)
	draw_rect(Rect2(at + Vector2(-5, -15), Vector2(w + 10, 21)), UiKit.EDGE)
	draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiKit.YELLOW)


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
	if Gps.pin:  # nơi đã chọn: ghim xanh
		_dot(Gps.pin.pos, r + 2, Color.WHITE)
		_dot(Gps.pin.pos, r, Color("2f8fff"))
	if Game.player_pos.distance_to(_was) > 0.5:
		_heading = _was.direction_to(Game.player_pos)
		_was = Game.player_pos
	var me := _to_map(Game.player_pos)
	for k: Array in [[r + 5, UiKit.EDGE], [r + 3, Color.WHITE], [r, Color("4a90e0")]]:  # mũi tên chỉ hướng đang đi
		var f: Vector2 = _heading * k[0]
		draw_colored_polygon(PackedVector2Array([me + f * 1.3, me - f * 0.8 + f.orthogonal() * 0.9, me - f * 0.3, me - f * 0.8 - f.orthogonal() * 0.9]), k[1])
	if big:
		_draw_hover(get_theme_default_font())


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
	var listed := _listed()
	var number := 0
	for b in places():
		var at := _to_map(Vector2(b.tiles.position * 16) + Vector2(b.tiles.size) * 8)
		if MAJOR.has(b.sprite):
			var w := _width(font, MAJOR[b.sprite], 16)
			_text(font, at + Vector2(-w / 2, 5), MAJOR[b.sprite], 16, Color.WHITE)
			for x in range(0, int(w) + 1, 8):
				taken.append(at + Vector2(x - w / 2, 0))
		else:
			number += 1
			var n := str(number)
			_text(font, at + Vector2(-_width(font, n, 13) / 2, 4), n, 13, UiKit.INK)
			taken.append(at)
	_draw_streets(font, taken)
	for i in listed.size():
		var at := _legend_at(i, listed.size())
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
