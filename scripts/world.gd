class_name World
extends Node2D
## Dựng thành phố isometric từ CityLayout, chạy ngày đêm, nối người chơi với HUD.
## Va chạm nằm trên bản đồ phẳng (StaticBody ở _build_walls); hình ảnh đặt qua Iso.at().

const MARGIN := 18  ## số ô rừng cây bao quanh thành phố
const MINUTES_PER_SECOND := 1.0  ## 1 giây thật = 1 phút game
const SLICE := 12  ## công trình được cắt thành dải dọc để che khuất đúng với người, xe
const CHUNK := 256
const LAMP_REACH := 11  ## đèn đường rọi xa bao nhiêu ô
const ZOOMS: Array[float] = [1.0, 1.5, 2.0, 3.0, 4.0]  ## các nấc lăn chuột

var player := Player.new()
var cam := Camera2D.new()
var hud := Hud.new()
var traffic := Traffic.new()
var crowd := Crowd.new()
var police := Police.new()
var clients := Clients.new()
var _sorted := Node2D.new()
var _shadows := Node2D.new()
var _tint := CanvasModulate.new()
var _lights: Array[PointLight2D] = []
var _halos := Node2D.new()  ## quầng sáng quanh bóng đèn đường
var _parked: Dictionary = {}
var _standing := ShaderMaterial.new()
var _ground := ShaderMaterial.new()
var _blockers: Dictionary = {}  ## ô 64px trên màn hình -> các mảnh nhà, tán cây [khung, mốc y, điểm ảnh đặc, gốc ảnh]
var _masks: Dictionary = {}
var _hidden := 0.0
var _hidden_for := 0.0  ## còn giữ lỗ nhìn thêm bao lâu, để nó không nhấp nháy
static var _glow: GradientTexture2D


static func glow_texture() -> GradientTexture2D:
	if _glow == null:
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(0, 0, 0, 1))
		_glow = GradientTexture2D.new()
		_glow.gradient = g
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(1.0, 0.5)
		_glow.width = 192
		_glow.height = 128
	return _glow


func _ready() -> void:
	var layout := Game.layout
	_standing.shader = preload("res://scripts/standing.gdshader")
	_build_ground(layout)
	add_child(preload("res://scripts/route_view.gd").new())
	add_child(_shadows)
	_sorted.y_sort_enabled = true
	add_child(_sorted)
	_build_city(layout)
	_build_walls(layout)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_halos.material = add
	_halos.visible = false
	add_child(_halos)
	add_child(_tint)

	for npc in Npcs.LIST:
		var view: Node2D = preload("res://scripts/npc_view.gd").new()
		view.npc = npc
		_sorted.add_child(view)
	var wires: Node2D = preload("res://scripts/power_lines.gd").new()
	wires.rows = layout.poles
	add_child(wires)

	player.position = Game.player_pos
	player.traffic = traffic
	add_child(player)
	_sorted.add_child(player.view)
	add_child(traffic)
	traffic.setup(player, _sorted)
	_sorted.add_child(crowd)
	crowd.setup(traffic.hull)
	player.crowd = crowd
	add_child(police)
	police.setup(traffic, crowd)
	add_child(clients)
	clients.setup(crowd)
	cam.zoom = Vector2.ONE * Game.view_zoom
	cam.position.y = -20
	player.view.add_child(cam)
	cam.make_current()

	var markers: Node2D = preload("res://scripts/stop_markers.gd").new()
	markers.player = player
	var overlay := CanvasLayer.new()  # lớp riêng để ban đêm không bị tối theo
	overlay.follow_viewport_enabled = true
	overlay.add_child(markers)
	add_child(overlay)
	hud.layer = 2

	add_child(hud)
	hud.setup(player)
	player.open_building.connect(hud.open_building)
	player.talk.connect(hud.open_talk)
	Game.vehicles_changed.connect(_refresh_vehicles)
	Game.changed.connect(player.refresh)
	_refresh_vehicles()
	_update_daylight()
	Game.playing = true


func _exit_tree() -> void:
	Game.playing = false


## Lăn chuột: phóng to / thu nhỏ. Lăn trên điện thoại hay menu thì giao diện nhận trước, không zoom.
func _unhandled_input(event: InputEvent) -> void:
	if Game.modal or not event is InputEventMouseButton or not event.pressed:
		return
	var step := int(event.button_index == MOUSE_BUTTON_WHEEL_UP) - int(event.button_index == MOUSE_BUTTON_WHEEL_DOWN)
	if step:
		Game.view_zoom = ZOOMS[clampi(ZOOMS.find(Game.view_zoom) + step, 0, ZOOMS.size() - 1)]


func _process(delta: float) -> void:
	var z := lerpf(cam.zoom.x, Game.view_zoom, 1.0 - exp(-14.0 * delta))
	if absf(z - Game.view_zoom) < 0.01:
		z = Game.view_zoom
	cam.zoom = Vector2(z, z)
	if not Game.modal:
		Game.advance(delta * MINUTES_PER_SECOND)
	_update_daylight()
	RenderingServer.global_shader_parameter_set("player_iso", player.view.position)
	_hidden_for = 0.3 if is_covered(player.view.position) else _hidden_for - delta
	_hidden = move_toward(_hidden, float(_hidden_for > 0.0), delta * 6.0)
	RenderingServer.global_shader_parameter_set("player_hidden", _hidden)


## Người đứng ở p (tọa độ màn hình) có bị nhà hay tán cây phía trước che gần hết không.
func is_covered(p: Vector2) -> bool:
	var covered := 0
	for k: Vector2 in [Vector2(0, -8), Vector2(0, -18), Vector2(0, -29), Vector2(-6, -15), Vector2(6, -15)]:
		var at := p + k
		for b: Array in _blockers.get(Vector2i((at / 64.0).floor()), []):
			var box: Rect2 = b[0]
			if b[1] > p.y + 3.0 and box.has_point(at) and (b[2] as BitMap).get_bitv(Vector2i(at - box.position) + b[3]):
				covered += 1
				break
	return covered >= 3


func _blocks_view(box: Rect2, base: float, tex: Texture2D, from: Vector2i) -> void:
	if not _masks.has(tex):
		var m := BitMap.new()
		m.create_from_image_alpha(tex.get_image(), 0.5)
		_masks[tex] = m
	var a := Vector2i((box.position / 64.0).floor())
	var b := Vector2i((box.end / 64.0).floor())
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			_blockers.get_or_add(Vector2i(x, y), []).append([box, base, _masks[tex], from])


func _update_daylight() -> void:
	var g := [[0.0, Color("8088bc")], [5.0, Color("878cbc")], [6.5, Color("ffdcb8")], [8.0, Color.WHITE], [16.0, Color.WHITE],
		[17.8, Color("ffc48c")], [19.2, Color("9a8cba")], [21.0, Color("8088bc")], [24.0, Color("8088bc")]]
	var h := Game.hour()
	for i in g.size() - 1:
		if h <= g[i + 1][0]:
			_tint.color = g[i][1].lerp(g[i + 1][1], inverse_lerp(g[i][0], g[i + 1][0], h))
			break
	_ground.set_shader_parameter("sunlight", smoothstep(5.5, 7.5, h) * (1.0 - smoothstep(17.5, 19.0, h)))
	_ground.set_shader_parameter("lamplight", 1.0 - smoothstep(5.2, 6.2, h) * (1.0 - smoothstep(17.8, 18.8, h)))
	var night := Game.is_night()
	if _lights and _lights[0].enabled != night:
		for l in _lights:
			l.enabled = night
		_halos.visible = night


## Mặt đất là lưới ô vuông 256px dùng chung một shader; dữ liệu ô nằm trong một ảnh nhỏ.
func _build_ground(layout: CityLayout) -> void:
	var full := layout.size + Vector2i(MARGIN, MARGIN) * 2
	var img := Image.create_empty(full.x, full.y, false, Image.FORMAT_RGB8)
	for y in full.y:
		for x in full.x:
			img.set_pixel(x, y, Color8(layout.tile(Vector2i(x - MARGIN, y - MARGIN)), 0, 0))
	for b in layout.buildings:
		_mark_height(img, b.tiles, CityLayout.height_of(b.sprite))
	for w in layout.walls:
		_mark_height(img, w, 20)
	_mark_lamps(img, layout)
	_ground.shader = preload("res://scripts/ground.gdshader")
	_ground.set_shader_parameter("mats", load("res://assets/sprites/ground.png"))
	_ground.set_shader_parameter("grid", ImageTexture.create_from_image(img))
	_ground.set_shader_parameter("grid_size", Vector2(full))
	_ground.set_shader_parameter("lawn", layout.lawn)
	_ground.set_shader_parameter("margin", float(MARGIN))
	var white := ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGB8))
	var far := layout.pixel_size()
	var left := int(floorf(Iso.at(Vector2(0, far.y)).x / CHUNK)) - 4
	var right := int(ceilf(Iso.at(Vector2(far.x, 0)).x / CHUNK)) + 4
	for cy in range(-3, int(ceilf(Iso.at(far).y / CHUNK)) + 3):
		for cx in range(left, right):
			var s := Sprite2D.new()
			s.texture = white
			s.centered = false
			s.scale = Vector2(CHUNK, CHUNK)
			s.position = Vector2(cx, cy) * CHUNK
			s.material = _ground
			add_child(s)


func _mark_height(img: Image, tiles: Rect2i, height: float) -> void:
	for y in range(tiles.position.y, tiles.end.y):
		for x in range(tiles.position.x, tiles.end.x):
			var c := Vector2i(x, y) + Vector2i(MARGIN, MARGIN)
			var old := img.get_pixelv(c)
			img.set_pixelv(c, Color(old.r, height / 255.0, 0))


## Kênh xanh dương của lưới ô = độ sáng đèn đường tại ô đó, shader mặt đất cộng vào ban đêm.
func _mark_lamps(img: Image, layout: CityLayout) -> void:
	var light: Dictionary = {}
	for p in layout.lamps:
		var at := p / 16.0 + Vector2(0.7, 0.7)
		var c := Vector2i(at)
		for y in range(c.y - LAMP_REACH, c.y + LAMP_REACH + 1):
			for x in range(c.x - LAMP_REACH, c.x + LAMP_REACH + 1):
				var k := 1.0 - at.distance_to(Vector2(x + 0.5, y + 0.5)) / LAMP_REACH
				if k > 0.0:
					light[Vector2i(x, y)] = light.get(Vector2i(x, y), 0.0) + k * k * (3.0 - 2.0 * k)
	for t: Vector2i in light:
		var c := t + Vector2i(MARGIN, MARGIN)
		if Rect2i(Vector2i.ZERO, img.get_size()).has_point(c):
			var old := img.get_pixelv(c)
			img.set_pixelv(c, Color(old.r, old.g, minf(light[t], 1.0)))


## Công trình chiếm nhiều ô: cắt dải dọc, mỗi dải có mốc y riêng theo mép trước của chân đế.
func _block(sprite: String, tiles: Rect2i) -> void:
	var tex: Texture2D = load("res://assets/sprites/%s.png" % sprite)
	var corner := Iso.at(Vector2(tiles.end * 16))  # góc gần camera nhất
	var anchor := Vector2(24 + tiles.size.x * 24, tex.get_height() - 12)
	var origin := corner - anchor
	for sx in range(0, tex.get_width(), SLICE):
		var cx := sx + SLICE / 2.0 - anchor.x
		var rise := minf(-cx, tiles.size.x * 24) if cx < 0 else minf(cx, tiles.size.y * 24)
		var base := corner.y - rise * 0.5
		var s := Sprite2D.new()
		s.texture = tex
		s.centered = false
		s.region_enabled = true
		s.region_rect = Rect2(sx, 0, mini(SLICE, tex.get_width() - sx), tex.get_height())
		s.position = Vector2(origin.x + sx, base)
		s.offset.y = origin.y - base
		s.material = _standing
		_blocks_view(Rect2(origin.x + sx, origin.y, s.region_rect.size.x, tex.get_height()), base, tex, Vector2i(sx, 0))
		_sorted.add_child(s)


func _prop(sprite: String, at: Vector2, below := 12) -> void:
	var s := Sprite2D.new()
	s.texture = load("res://assets/sprites/%s.png" % sprite)
	s.position = Iso.snapped_at(at)
	s.offset.y = below - s.texture.get_height() / 2.0
	s.material = _standing
	_sorted.add_child(s)


func _tree(at: Vector2, kind: int) -> void:
	_prop("tree_%d" % kind, at)
	var tex: Texture2D = load("res://assets/sprites/tree_%d.png" % kind)
	_blocks_view(Rect2(Iso.snapped_at(at) + Vector2(-tex.get_width() / 2.0, 12 - tex.get_height()), tex.get_size()), Iso.snapped_at(at).y, tex, Vector2i.ZERO)
	var s := Sprite2D.new()
	s.texture = preload("res://assets/sprites/shade_tree.png")
	s.position = Iso.snapped_at(at + Vector2(9, -14))
	_shadows.add_child(s)


func _light(at: Vector2, up: float, color: Color, energy: float, size: float) -> void:
	var l := PointLight2D.new()
	l.texture = glow_texture()
	l.texture_scale = size
	l.color = color
	l.energy = energy
	l.position = Iso.at(at) - Vector2(0, up)
	l.enabled = false
	add_child(l)
	_lights.append(l)


func _build_city(layout: CityLayout) -> void:
	for b in layout.buildings:
		_block(b.sprite, b.tiles)
		if b.is_shop() or b.kind in ["garage", "station"]:
			_light(b.door, 24, Color(1, 0.74, 0.42), 0.8, 0.9)
		elif b.kind == "sight" or b.sprite in ["market", "post_office"]:  # đèn rọi mặt tiền các địa danh
			_light(b.door, 60, Color(1, 0.86, 0.62), 0.75, 3.2)
	for w in layout.walls:
		_block("alley_wall", w)
	for g in layout.gates:
		_block("gate", g)
	for s in layout.stops:
		_block(s.sprite, s.tiles)
		_light(Vector2(s.tiles.get_center()) * 16, 26, Color(0.85, 0.95, 1), 0.7, 0.9)
		var queue: Node2D = preload("res://scripts/bus_stop.gd").new()
		queue.stop = s
		_sorted.add_child(queue)
	for f: Array in layout.fences:
		_prop(f[0], (Vector2(f[1]) + Vector2(0.5, 0.5)) * 16, 24)
	for s: Array in layout.signs:
		var plate: Node2D = preload("res://scripts/street_sign.gd").new()
		plate.along_x = s[1]
		plate.along_y = s[2]
		plate.position = Iso.snapped_at(s[0]) + Vector2(0, plate.NEAR)
		_sorted.add_child(plate)
	var stalls: Node2D = preload("res://scripts/stalls.gd").new()
	stalls.list = layout.stalls
	_sorted.add_child(stalls)
	for n in layout.signals:
		var marks: Node2D = preload("res://scripts/road_marks.gd").new()
		marks.node = n
		marks.position = Vector2.ZERO
		_shadows.add_child(marks)
		for exit: Vector2i in layout.exits[n]:
			var post: Node2D = preload("res://scripts/signal_post.gd").new()
			post.node = n
			post.dir = -exit
			_sorted.add_child(post)
	for t in layout.trees:
		_tree(Vector2(t.x, t.y), int(t.z))
	for p: Array in layout.props:
		_prop(p[0], p[1])
	for row: Array in layout.poles:
		for p: Vector2 in row:
			_prop("pole", p)
	for p in layout.lamps:
		_prop("lamp", p)
		_light(p + Vector2(10, 10), 30, Color(1, 0.8, 0.52), 0.6, 1.3)
		var halo := Sprite2D.new()
		halo.texture = glow_texture()
		halo.position = Iso.at(p + Vector2(10.5, 10.5)) - Vector2(0, 98)
		halo.scale = Vector2(0.34, 0.44)
		halo.modulate = Color(1.0, 0.78, 0.42)
		halo.use_parent_material = true
		_halos.add_child(halo)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for p in layout.parked:
		var v := VehicleView.new()
		v.show_traffic(["scooter", "motorbike", "escooter"][rng.randi() % 3], -1, Game.PAINTS[rng.randi() % Game.PAINTS.size()][1])
		v.face([0.0, PI][rng.randi() % 2])
		v.position = Iso.snapped_at(p)
		_sorted.add_child(v)
	for p: Array in layout.cars:
		var v := VehicleView.new()
		v.show_traffic(["sedan", "suv", "taxi"][rng.randi() % 3], -1, Traffic.CAR_PAINTS[rng.randi() % Traffic.CAR_PAINTS.size()])
		v.face(p[1] * PI / 4)
		v.position = Iso.snapped_at(p[0])
		_sorted.add_child(v)
	# rừng cây viền quanh thành phố
	for y in range(-MARGIN, layout.size.y + MARGIN, 3):
		for x in range(-MARGIN, layout.bank_x, 3):
			var c := Vector2i(x, y)
			if not Rect2i(-2, -2, layout.size.x + 4, layout.size.y + 4).has_point(c) and rng.randf() < 0.85:
				_tree(Vector2(c * 16) + Vector2(rng.randf_range(0, 24), rng.randf_range(0, 24)), [0, 0, 1, 4][rng.randi() % 4])


func _build_walls(layout: CityLayout) -> void:
	var body := StaticBody2D.new()
	var rects: Array[Rect2] = []
	for b in layout.buildings:
		rects.append(Rect2(b.tiles.position * 16, b.tiles.size * 16))
	for p in layout.solids:
		rects.append(Rect2(p.position * 16, p.size * 16))
	for s in layout.stops:
		rects.append(s.panel)
	for p in layout.parked:
		rects.append(Rect2(p - Vector2(10, 3), Vector2(20, 6)))
	rects.append_array(layout.rails)
	for g in layout.gates:
		for x: float in [1.0, 87.0]:
			rects.append(Rect2(Vector2(g.position * 16) + Vector2(x, 4), Vector2(8, 8)))
	for t in layout.trunks:
		rects.append(Rect2(t.x - 3, t.y - 3, 6, 6))
	var s := layout.pixel_size()
	rects.append(Rect2(-40, -40, s.x + 80, 40))
	rects.append(Rect2(-40, s.y, s.x + 80, 40))
	rects.append(Rect2(-40, 0, 40, s.y))
	rects.append(Rect2(s.x, 0, 40, s.y))
	for r in rects:
		var shape := RectangleShape2D.new()
		shape.size = r.size
		var col := CollisionShape2D.new()
		col.shape = shape
		col.position = r.get_center()
		body.add_child(col)
	add_child(body)


func _refresh_vehicles() -> void:
	for id: String in Game.vehicles:
		if not _parked.has(id):
			_parked[id] = VehicleView.new()
			_sorted.add_child(_parked[id])
		var v: VehicleView = _parked[id]
		v.show_vehicle(id, false)
		v.face(Game.vehicles[id].get("angle", 0.0))
		v.position = Iso.snapped_at(Game.vehicles[id].pos)
		v.visible = id != Game.riding
