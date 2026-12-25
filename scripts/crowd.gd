class_name Crowd
extends Node2D
## Mọi người đi bộ trên phố, có va chạm thật: không ai đi xuyên ai, né bàn ghế, cột đèn, xe đậu và người chơi.
##  - Người đi dạo và hàng rong đi vòng vỉa hè một khối phố. Vị trí là (s, n): s = quãng đường dọc vỉa hè,
##    n = lệch ngang so với giữa vỉa hè (dương = ra phía lòng đường). Ai cũng đi bên phải nên hai chiều tránh được nhau.
##  - Khách du lịch đi theo nhóm trong các sân ở địa danh (CityLayout.sights): đi ngắm, dừng chụp hình cho nhau.
##  - Chó mèo có dây dắt đi theo chủ (owner), mèo hoang tự đi dạo trên vỉa hè.
##  - CSGT do police.gd điều khiển, dùng chung phần va chạm ở đây.
## Chỉ mô phỏng người ở quanh người chơi, người ở xa đứng yên và ẩn đi.

const SPACING := 170.0  ## trung bình bao nhiêu đơn vị vỉa hè thì có một người đi bộ
const BODY := 3.4  ## bán kính một người
const SIDES: Array[float] = [-4.4, -3.6, -2.0, 0.0, 2.0, 4.0, 5.6, 7.2, 8.8, 10.0]
const TURNS: Array[float] = [0.0, 0.45, -0.45, 0.9, -0.9, 1.4, -1.4, 2.1, -2.1]
const CELL := 32
## Nửa kích thước chỗ đứng của đồ vật (đơn vị bản đồ); vật không có tên ở đây thì đi qua được.
const FOOTPRINT := {"bench": Vector2(10, 4), "stools": Vector2(12, 9), "flags": Vector2(12, 3), "crates": Vector2(8, 6), "planter": Vector2(8, 5),
	"statue": Vector2(12, 12), "book_stall": Vector2(15, 8), "fountain": Vector2(21, 21), "flowerbed": Vector2(13, 13), "red_flag": Vector2(2, 2),
	"bush": Vector2(7, 5), "barrier": Vector2(2, 16), "billboard": Vector2(16, 3), "tarp": Vector2(19, 10)}
const VENDORS: Array[Dictionary] = [
	{name = "Cô gánh trái cây", sells = ["Bịch cóc ổi muối ớt", 12_000, 12], cries = ["Cóc ổi xoài đây…", "Trái cây tươi hônggg!"],
		lines = ["Gánh này nuôi hai đứa nhỏ học đại học đó con.", "Mua mở hàng cho cô đi, cô bớt cho."]},
	{name = "Chú xe đẩy", sells = ["Bánh chưng gai giò", 15_000, 18], cries = ["Bánh chưng bánh gai giò đâyyy!", "Hột vịt lộn hônggg?"],
		lines = ["Chú đẩy từ Quận 4 qua, ngày nào cũng mười mấy cây số.", "Trời mưa là ế, trời nắng là mệt. Mà quen rồi."]},
	{name = "Anh bán bong bóng", sells = ["Kẹo kéo", 5_000, 6], cries = ["Bong bóng đây bé ơi!", "Kẹo kéo, kẹo kéo!"],
		lines = ["Cuối tuần phố đi bộ đông con nít, bán đỡ lắm.", "Ban đêm bong bóng có đèn, đẹp dữ lắm."]},
	{name = "Dì bán vé số", sells = ["Tờ vé số lấy hên", 10_000, 3], cries = ["Vé số chiều xổ đây!", "Mua giùm dì tờ vé số con ơi."],
		lines = ["Trúng thì nhớ dì nghen!", "Đi bộ riết thuộc hết hẻm Sài Gòn luôn."]},
]
## Thú cưng: tên hình -> [tên gọi, tiếng kêu]. Muốn thêm con mới thì vẽ trong PETS của tools/actors.py.
const PETS := {
	"dog_0": ["Vàng", "Gâu gâu!"], "dog_1": ["Bánh Mì", "Gâu!"], "dog_2": ["Cà Phê", "Ẳng ẳng!"], "dog_3": ["Mực", "Gâu gâu!"], "dog_4": ["Tuyết", "Húuuu…"],
	"cat_0": ["Mỡ", "Meo~"], "cat_1": ["Mướp", "Meo meo!"], "cat_2": ["Bông", "Méo?"], "cat_3": ["Than", "Meo…"],
}
const WALK_HOURS: Array = [[5.5, 23.3], [5.5, 10.5], [15.5, 23.0]]
const PET_BODY := 3.0
const PET_SPACING := 600.0  ## trung bình bao nhiêu đơn vị vỉa hè thì có một người dắt thú cưng
const CHEERS: Array[String] = ["1, 2, 3… cười!", "Say cheese!", "Đẹp quá trời!", "So beautiful!", "Thêm tấm nữa nha!", "Kimchi!", "Nhích qua trái xíu!"]

class Walker extends RefCounted:
	var view: PersonView
	var pos: Vector2
	var r := BODY  ## bán kính khi tránh người khác (xe đẩy, quang gánh thì lớn hơn)
	var speed := 20.0
	var from := 5.5  ## giờ ra đường
	var to := 23.3
	var on := false  ## đang được mô phỏng
	var face := Vector2(1, 1)
	var row := 0  ## dáng khi đứng yên
	var time := 0.0
	var moved := false
	var near: Array[Walker] = []
	var pause := 0.0
	var wait := 0.0
	var shove := Vector2.ZERO  ## đang nhảy tránh người chơi
	# đi vòng vỉa hè
	var ring := Rect2()
	var s := 0.0
	var n := 0.0
	var side := 0.0  ## n muốn tới
	var d := 1.0
	var info: Dictionary = {}  ## hàng rong
	var next_cry := 0.0
	# đi tự do
	var party: Party
	var goal: Vector2
	var heading := Vector2.ZERO
	var bias := 1.0
	var scripted := false  ## CSGT
	# chó mèo
	var pet := ""  ## tên hình trong PETS, rỗng nếu là người
	var owner: Walker
	var leash: Line2D
	var idle := 0.0

class Party extends RefCounted:
	var spot: Dictionary
	var members: Array[Walker] = []
	var state := "go"
	var left := 0.0
	var slot: Dictionary = {}
	var wedding := false
	var guided := false
	var snap := 0.0

var walkers: Array[Walker] = []
var bodies: Array[RoadBody] = []  ## xe CSGT đậu trên vỉa hè
var hull: RoadBody  ## người chơi
var photos := 0  ## số tấm hình khách đã chụp
var _layout: CityLayout
var _grid: Dictionary = {}  ## ô 32 đơn vị -> các vật cản [Rect2, từ giờ, đến giờ]
var _parties: Array[Party] = []
var _tick := 0
var _hour := 0.0


func setup(player_hull: RoadBody) -> void:
	y_sort_enabled = true
	hull = player_hull
	_layout = Game.layout
	_hour = Game.hour()
	_build_obstacles()
	Npcs.wandering.clear()
	for ring in _layout.rings:
		for i in ceili((ring.size.x + ring.size.y) * 2 / SPACING):
			_stroll(ring, "npc_%d" % (randi() % 5))
	for i in 18:
		var a := _stroll(_layout.rings[(i * 7 + 3) % _layout.rings.size()], "rong_%d" % (i % 4))
		a.r = 7.0 if i % 4 < 3 else BODY
		a.speed = randf_range(9, 14)
		a.next_cry = randf_range(2, 9)
		a.info = VENDORS[i % 4].duplicate()
		a.info.merge({at = a.pos / CityLayout.TILE, hours = [a.from, a.to]})
		Npcs.wandering.append(a.info)
	var homes: Array[Rect2] = []
	for ring in _layout.rings:
		for k in ceili((ring.size.x + ring.size.y) * 2 / PET_SPACING):
			homes.append(ring)
	for i in homes.size():
		var a := _stroll(homes[i], "npc_%d" % (i * 3 % 5))
		a.speed = randf_range(14, 19)
		a.from = WALK_HOURS[i % 3][0]
		a.to = WALK_HOURS[i % 3][1]
		_adopt(a, PETS.keys()[(i * 2 + i / 9) % PETS.size()])
		if i % 4 == 0:  # mèo hoang
			var cat := _stroll(homes[(i + 4) % homes.size()], "cat_%d" % (i / 4 % 4))
			cat.pet = "cat_%d" % (i / 4 % 4)
			cat.r = PET_BODY
			cat.row = 4
			cat.speed = randf_range(9, 15)
			cat.to = 24.0
			cat.from = 0.0
	for spot in _layout.sights:
		for size: int in spot.groups:
			_gather(spot, size)


# ---------- Vật cản ----------
func _build_obstacles() -> void:
	var l := _layout
	for t in l.trees:
		_obstacle(Vector2(t.x, t.y), Vector2(2.6, 2.6))
	for p in l.trunks:
		_obstacle(p, Vector2(2.6, 2.6))
	for p in l.lamps:
		_obstacle(p, Vector2(1.4, 1.4))
	for row: Array in l.poles:
		for p: Vector2 in row:
			_obstacle(p, Vector2(1.6, 1.6))
	for p: Array in l.props:
		var size: Vector2 = FOOTPRINT.get(p[0], Vector2(1.5, 1.5) if p[0].begins_with("co_") else Vector2.ZERO)
		if size:
			_obstacle(p[1], size)
	for p in l.parked:
		_obstacle(p, Vector2(12.5, 4.2))
	for s: Array in l.stalls:
		_obstacle(s[1], Vector2(12, 8), s[2], s[3])
	for s: Array in l.signs:
		_obstacle(s[0], Vector2(1.4, 1.4))
	for node in l.signals:
		for exit: Vector2i in l.exits[node]:
			_obstacle(l.crossing(node) + Vector2(exit) * 70 + Traffic._right(-exit) * 54, Vector2(1.4, 1.4))
	for s in l.stops:
		_add(s.panel, 0, 24)
		var along := Vector2(s.dir).abs()
		_obstacle(s.at + Traffic._right(s.dir) * 24.5, along * 40 + (Vector2.ONE - along) * BODY, 5, 22)
	for npc: Dictionary in Npcs.LIST:
		_obstacle(Npcs.position_of(npc), Vector2(BODY, BODY), npc.hours[0], npc.hours[1])
		if npc.prop:
			_obstacle(Npcs.position_of(npc) + Vector2(20, -4), Vector2(11, 7), npc.hours[0], npc.hours[1])


func _obstacle(at: Vector2, half: Vector2, from := 0.0, to := 24.0) -> void:
	_add(Rect2(at - half, half * 2), from, to)


func _add(r: Rect2, from: float, to: float) -> void:
	var a := Vector2i(((r.position - Vector2(10, 10)) / CELL).floor())
	var b := Vector2i(((r.end + Vector2(10, 10)) / CELL).floor())
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			_grid.get_or_add(Vector2i(x, y), []).append([r, from, to])


## Vòng tròn bán kính r đặt ở p có đụng nhà hay đồ vật không.
func solid_at(p: Vector2, r := BODY) -> bool:
	for k: Vector2 in [Vector2(r, r), Vector2(-r, r), Vector2(r, -r), Vector2(-r, -r)]:
		if _layout.is_solid(Vector2i((p + k * 0.7) / CityLayout.TILE)):
			return true
	for o: Array in _grid.get(Vector2i((p / CELL).floor()), []):
		if _hour >= o[1] and _hour < o[2]:
			var box: Rect2 = o[0]
			if p.distance_squared_to(p.clamp(box.position, box.end)) < r * r:
				return true
	return false


static func _touches(b: RoadBody, p: Vector2, r: float) -> bool:
	var d := p - b.pos
	return Vector2(maxf(absf(d.dot(b.fwd)) - b.hl, 0.0), maxf(absf(d.cross(b.fwd)) - b.hw, 0.0)).length_squared() < r * r


## Người a bước tới p được không. Lỡ đang chạm sẵn thì vẫn cho bước ra xa.
func _clear(a: Walker, p: Vector2) -> bool:
	for o in a.near:
		var reach := a.r + o.r
		var d := p.distance_squared_to(o.pos)
		if o.on and d < reach * reach and d < a.pos.distance_squared_to(o.pos):
			return false
	for b in bodies:
		if _touches(b, p, BODY) and p.distance_squared_to(b.pos) < a.pos.distance_squared_to(b.pos):
			return false
	if _touches(hull, p, BODY) and p.distance_squared_to(hull.pos) < a.pos.distance_squared_to(hull.pos):
		return false
	return not solid_at(p) or solid_at(a.pos)


# ---------- Đưa người ra phố ----------
func _new_walker(look: String) -> Walker:
	var a := Walker.new()
	a.view = PersonView.new(look)
	a.view.visible = false
	add_child(a.view)
	walkers.append(a)
	return a


func _occupied(a: Walker, p: Vector2) -> bool:
	return solid_at(p) or walkers.any(func(o: Walker) -> bool: return o != a and o.pos.distance_to(p) < a.r + o.r + 1.0)


func _stroll(ring: Rect2, look: String) -> Walker:
	var a := _new_walker(look)
	a.ring = ring
	a.speed = randf_range(16, 26)
	a.d = [-1.0, 1.0].pick_random()
	for attempt in 30:
		a.s = randf() * 2 * (ring.size.x + ring.size.y)
		a.n = -3.6 * a.d
		a.pos = ring_point(ring, a.s, a.n)
		if not _occupied(a, a.pos):
			break
	a.side = a.n
	return a


## Cho người a dắt theo một con chó hoặc mèo.
func _adopt(a: Walker, kind: String) -> void:
	var name_: String = PETS[kind][0]
	var sort := "chó" if kind.begins_with("dog") else "mèo"
	a.info = {name = "chủ bé %s" % name_, pet = PETS[kind], at = a.pos / CityLayout.TILE, hours = [a.from, a.to],
		cries = ["%s ơi, đi từ từ!" % name_, "Giỏi quá %s!" % name_, "Đi chơi nè %s!" % name_],
		lines = ["Bé %s nhà mình hiền lắm, vuốt được á." % name_, "Ngày nào không dắt đi dạo là bé %s cào cửa liền." % name_, "Dắt %s đi dạo nhớ mang theo bịch dọn vệ sinh nha." % sort]}
	a.next_cry = randf_range(4, 18)
	Npcs.wandering.append(a.info)
	var b := _new_walker(kind)
	b.pet = kind
	b.owner = a
	b.ring = a.ring
	b.r = PET_BODY
	b.row = 4
	b.pos = a.pos
	b.next_cry = randf_range(5, 25)
	b.leash = Line2D.new()
	b.leash.width = 1.0
	b.leash.default_color = Color("b03038")
	b.view.add_child(b.leash)


## Đặt con vật vào chỗ trống sát bên chủ.
func _bring(a: Walker) -> bool:
	var o := a.owner
	for k: Vector2 in [Vector2(-11, 0), Vector2(11, 0), Vector2(-9, 6), Vector2(9, 6), Vector2(0, 9), Vector2(0, -9), Vector2(-18, 0), Vector2(18, 0)]:
		var p := ring_point(o.ring, o.s + k.x * o.d, clampf(o.n + k.y, SIDES[0], SIDES[-1]))
		if p.distance_to(o.pos) > o.r + a.r + 1.0 and not _occupied(a, p):
			a.pos = p
			a.wait = 0.0
			a.heading = Vector2.ZERO
			return true
	return false


## Con vật lon ton theo sau chủ, chủ đứng thì ngồi. Dây căng quá thì chủ dừng lại chờ.
func _follow(a: Walker, delta: float) -> void:
	var o := a.owner
	var gap := a.pos.distance_to(o.pos)
	if gap > 22.0:
		o.pause = maxf(o.pause, 0.2)
	var goal := ring_point(o.ring, o.s - o.d * 7.5, o.n)
	var left := goal.distance_to(a.pos)
	if gap > 11.0 and (left > 4.0 or o.moved):
		a.speed = clampf(left * 3.0, 6.0, o.speed * 2.0)
		walk(a, goal, delta)
	if a.wait > 3.0 or gap > 60.0:  # bị kẹt sau đồ vật
		_bring(a)
		a.wait = 0.0
	a.next_cry -= delta
	if a.next_cry <= 0.0:
		a.next_cry = randf_range(14, 40)
		a.view.say(PETS[a.pet][1], 1.4)


func _draw_leash(a: Walker) -> void:
	var neck := Vector2(a.face.x - a.face.y, (a.face.x + a.face.y) * 0.5).normalized() * 5.0 + Vector2(0, -13)
	var hand := a.owner.view.position - a.view.position + Vector2(0, -20)
	var sag := maxf(0.0, 9.0 - neck.distance_to(hand) * 0.15)
	var points := PackedVector2Array()
	for k in 7:
		var u := k / 6.0
		points.append(neck.lerp(hand, u) + Vector2(0, sag * 4.0 * u * (1.0 - u)))
	a.leash.points = points


## Lập một nhóm khách ở địa danh. size -1 = đôi chụp hình cưới, -6 = đoàn đi theo hướng dẫn viên.
func _gather(spot: Dictionary, size: int) -> void:
	var g := Party.new()
	g.spot = spot
	g.wedding = size == -1
	g.guided = size < -1
	var looks: Array[String] = []
	if g.wedding:
		looks = ["photog", "bride", "groom"]
	else:
		if g.guided:
			looks.append("guide")
		while looks.size() < absi(size):
			looks.append(["tour_0", "tour_1", "tour_2", "tour_3", "tour_4", "tour_5", "tour_6", "tour_3", "tour_6", "aodai_0", "aodai_1"].pick_random())
	for look in looks:
		var a := _new_walker(look)
		a.party = g
		a.from = 8.0 if g.wedding else 6.5
		a.to = 18.0 if g.wedding else 22.0
		a.r = 5.6 if look == "bride" else BODY
		a.speed = 15.0 if g.wedding else randf_range(17, 22)
		a.bias = [-1.0, 1.0].pick_random()
		a.pos = _free_point(spot.area, a)
		a.goal = a.pos
		g.members.append(a)
	g.left = randf_range(0, 4)
	g.state = "look"
	_parties.append(g)


func _free_point(area: Rect2, a: Walker) -> Vector2:
	var p := area.get_center()
	for attempt in 40:
		p = area.position + Vector2(randf(), randf()) * area.size
		if not _occupied(a, p):
			break
	return p


# ---------- Mỗi khung hình ----------
func _physics_process(delta: float) -> void:
	if Game.modal:
		return
	_tick += 1
	_hour = Game.hour()
	var eye := Game.player_pos
	var reach := maxf(360.0, 620.0 / Game.view_zoom)
	for i in walkers.size():
		var a := walkers[i]
		var want := _hour >= a.from and _hour < a.to and a.pos.distance_squared_to(eye) < reach * reach
		if a.owner:  # đi với chủ; lúc xuất hiện mà chưa có chỗ đứng thì chờ
			want = a.owner.on and (a.on or _bring(a))
		if want != a.on:
			a.on = want
			a.view.visible = want
			if want:
				_find_near(a)
				# lúc ở ngoài màn hình có thể đã có quán dọn ra, hoặc có người đi tới đúng chỗ đang đứng
				if not a.scripted and a.owner == null and (solid_at(a.pos) or a.near.any(func(o: Walker) -> bool: return o.pos.distance_to(a.pos) < a.r + o.r)):
					_move_out(a)
					_find_near(a)
				for o in a.near:
					if not a in o.near:
						o.near.append(a)
		if not a.on:
			continue
		if (i + _tick) % 10 == 0:
			_find_near(a)
		if a.scripted:
			continue
		a.moved = false
		_dodge(a)
		if a.shove:
			_leap(a, delta)
		elif a.owner:
			_follow(a, delta)
		elif a.party == null:
			_walk_ring(a, delta, i)
		show_walker(a, delta)
	for g in _parties:
		if g.members[0].on:
			_lead(g, delta)


## Dời một người ra chỗ trống gần đó.
func _move_out(a: Walker) -> void:
	for attempt in 12:
		if a.party:
			a.pos = _free_point(a.party.spot.area, a)
		else:
			a.s += 24.0 * a.d
			a.pos = ring_point(a.ring, a.s, a.n)
		if not _occupied(a, a.pos):
			return


func show_walker(a: Walker, delta: float) -> void:
	a.view.position = Iso.snapped_at(a.pos)
	a.time = a.time + delta if a.moved else 0.0
	a.idle = 0.0 if a.moved else a.idle + delta
	var rest := a.row if a.pet == "" or a.idle > 0.7 else 0  # chó mèo đứng một chút rồi mới ngồi
	a.view.pose(Iso.dir8(a.face), int(a.time * (6 if a.pet == "" else 9)) % 4 if a.moved else rest)
	if a.leash:
		_draw_leash(a)


func _find_near(a: Walker) -> void:
	a.near.clear()
	for o in walkers:
		if o != a and o.on and o.pos.distance_squared_to(a.pos) < 2500.0:
			a.near.append(o)


# ---------- Tránh người chơi ----------
## Thấy xe của người chơi lao tới thì nhảy sang bên trước khi bị đụng.
func _dodge(a: Walker) -> void:
	if hull.speed < 30.0 or a.shove:
		return
	var d := a.pos - hull.pos
	var ahead := d.dot(hull.fwd)
	if ahead > 0.0 and ahead < hull.hl + 12.0 + hull.speed * 0.22 and absf(d.cross(hull.fwd)) < hull.hw + BODY + 2.0:
		_push(a, hull.fwd)
		if hull.speed > 90.0 and randf() < 0.4:
			a.view.say(["Ê ê, từ từ!", "Úi trời!", "Coi chừng!"].pick_random() if a.pet == "" else PETS[a.pet][1], 1.6)


func _push(a: Walker, along: Vector2) -> void:
	var out := along.orthogonal()
	if (a.pos - hull.pos).dot(out) < 0.0:
		out = -out
	for v: Vector2 in [out, -out, along]:
		if not solid_at(a.pos + v * 8.0):
			a.shove = v * 85.0
			return
	a.shove = along * 60.0


func _leap(a: Walker, delta: float) -> void:
	var p := a.pos + a.shove * delta
	a.shove = a.shove.move_toward(Vector2.ZERO, 240.0 * delta)
	if a.party == null and not a.scripted:  # vẫn phải ở trên vỉa hè của mình
		var sn := ring_project(a.ring, p)
		p = ring_point(a.ring, sn.x, clampf(sn.y, SIDES[0], SIDES[-1]))
		if _clear(a, p):
			a.s = sn.x
			a.n = clampf(sn.y, SIDES[0], SIDES[-1])
			a.pos = p
			a.moved = true
	elif _clear(a, p):
		a.pos = p
		a.moved = true


## Vận tốc người chơi sau khi va vào người đi bộ: bị chặn lại, còn người kia thì tránh ra.
func collide(v: Vector2, delta: float) -> Vector2:
	var out := v
	for a in walkers:
		if a.on and a.pos.distance_squared_to(hull.pos) < 1600.0 and _hits_player(a, out, delta):
			if not a.shove and not a.scripted:
				_push(a, v.normalized())
			# trượt qua một bên nếu được
			var slide := out.slide((a.pos - hull.pos).normalized())
			out = slide * 0.8 if not _hits_player(a, slide, delta) else Vector2.ZERO
	return out


func _hits_player(a: Walker, v: Vector2, delta: float) -> bool:
	var p := a.pos - v * delta  # dời người chơi tới cũng như dời người kia lui
	return _touches(hull, p, BODY) and p.distance_squared_to(hull.pos) < a.pos.distance_squared_to(hull.pos)


# ---------- Đi vòng vỉa hè ----------
static func ring_point(ring: Rect2, s: float, n: float) -> Vector2:
	var w := ring.size.x
	var h := ring.size.y
	var b := ring.grow(n)
	s = fposmod(s, 2 * (w + h))
	if s < w:
		return b.position + Vector2(s / w * b.size.x, 0)
	if s < w + h:
		return Vector2(b.end.x, b.position.y + (s - w) / h * b.size.y)
	if s < 2 * w + h:
		return Vector2(b.end.x - (s - w - h) / w * b.size.x, b.end.y)
	return Vector2(b.position.x, b.end.y - (s - 2 * w - h) / h * b.size.y)


static func ring_project(ring: Rect2, p: Vector2) -> Vector2:
	var w := ring.size.x
	var h := ring.size.y
	var out: Array[float] = [ring.position.y - p.y, p.x - ring.end.x, p.y - ring.end.y, ring.position.x - p.x]
	var n: float = out.max()
	var b := ring.grow(n)
	var u := ((p - b.position) / b.size).clamp(Vector2.ZERO, Vector2.ONE)
	match out.find(n):
		0: return Vector2(u.x * w, n)
		1: return Vector2(w + u.y * h, n)
		2: return Vector2(w + h + (1 - u.x) * w, n)
	return Vector2(2 * w + h + (1 - u.y) * h, n)


func _walk_ring(a: Walker, delta: float, i: int) -> void:
	if a.info:
		a.info.at = a.pos / CityLayout.TILE
		a.next_cry -= delta
		if a.next_cry <= 0.0:
			a.next_cry = randf_range(9, 20)
			a.view.say(a.info.cries.pick_random())
		if a.pos.distance_to(Game.player_pos) < 34.0:  # khách tới thì đứng lại bán
			a.pause = maxf(a.pause, 0.3)
	if a.pause > 0.0:
		a.pause -= delta
		return
	if randf() < delta * 0.03:
		a.pause = randf_range(1.5, 4)
	if (i + _tick) % 6 == 0:
		a.side = _pick_side(a)
	var n := move_toward(a.n, a.side, a.speed * 0.8 * delta)
	var s := a.s + a.d * a.speed * delta
	for step: Vector2 in [Vector2(s, n), Vector2(s, a.n), Vector2(a.s, n)]:
		var p := ring_point(a.ring, step.x, step.y)
		if p != a.pos and _clear(a, p):
			a.face = a.face.lerp((p - a.pos).normalized(), 0.25)
			a.moved = true
			a.wait = a.wait + delta if step.x == a.s else 0.0
			a.s = fposmod(step.x, 2 * (a.ring.size.x + a.ring.size.y))
			a.n = step.y
			a.pos = p
			break
	if not a.moved:
		a.wait += delta
	if a.wait > 2.0:  # bí đường thì quay lại
		a.wait = 0.0
		a.d = -a.d
		a.side = -3.6 * a.d


## Chọn chỗ đi trên bề ngang vỉa hè: bên phải nếu trống, không thì lách qua chỗ gần nhất.
func _pick_side(a: Walker) -> float:
	var best := a.side
	var best_cost := INF
	for c in SIDES:
		var cost := absf(c + 3.6 * a.d) + 0.4 * absf(c - a.n) + (3.0 if c > 6.0 else 0.0)
		for k: float in [4.0, 10.0, 17.0]:
			var p := ring_point(a.ring, a.s + a.d * k, c)
			if solid_at(p):
				cost += 80.0 - 2.0 * k
			if _touches(hull, p, BODY + 1.0):
				cost += 30.0
			for b in bodies:
				if _touches(b, p, BODY):
					cost += 70.0
			for o in a.near:
				var reach := a.r + o.r + 0.6
				if o.on and p.distance_squared_to(o.pos) < reach * reach:
					cost += 5.0 if o.d == a.d and o.party == null and o.moved else 16.0
		if cost < best_cost:
			best_cost = cost
			best = c
	return best


# ---------- Đi tự do trong sân ----------
## Đi về phía goal, tự vòng qua vật cản. Trả về true khi tới nơi.
func walk(a: Walker, goal: Vector2, delta: float) -> bool:
	var to := goal - a.pos
	if to.length() < 1.6:
		a.wait = 0.0
		return true
	if _tick % 5 == 0 or a.heading == Vector2.ZERO:
		a.heading = _pick_heading(a, to)
	var v := a.heading if to.length() > 10.0 else to.normalized()
	var p := a.pos + v * minf(a.speed * delta, to.length())
	if _clear(a, p):
		a.pos = p
		a.face = a.face.lerp(v, 0.25)
		a.moved = true
		a.wait = maxf(0.0, a.wait - delta * 0.3)
	else:
		a.wait += delta
		a.heading = _pick_heading(a, to)
	return false


func _pick_heading(a: Walker, to: Vector2) -> Vector2:
	var f := to.normalized()
	for turn in TURNS:
		var v := f.rotated(turn * a.bias)
		var ok := true
		for k: float in [3.0, 8.0, 14.0]:
			if k < to.length() and not _clear(a, a.pos + v * k):
				ok = false
				break
		if ok:
			return v
	return f.rotated(randf_range(-2.5, 2.5))


# ---------- Khách du lịch ----------
func _lead(g: Party, delta: float) -> void:
	g.left -= delta
	if g.state != "go" and _tick % 30 == 0 and g.members.any(func(a: Walker) -> bool: return solid_at(a.pos, BODY - 0.5)):
		g.left = 0.0  # có quán vừa dọn ra ngay chỗ đứng
	if g.state == "go":
		var arrived := 0
		for a in g.members:
			if a.shove == Vector2.ZERO and (a.wait > 2.5 or walk(a, a.goal, delta)):
				arrived += 1
		if arrived == g.members.size() or g.left < 0.0:
			g.state = "shoot" if g.slot else "look"
			g.left = randf_range(9, 15) if g.slot else randf_range(5, 11)
			g.snap = 1.2
			_strike(g)
		return
	if g.left <= 0.0:
		_next_plan(g)
		return
	if g.state == "shoot":
		g.snap -= delta
		if g.snap <= 0.0:
			g.snap = randf_range(2.0, 3.4)
			photos += 1
			g.members[0].view.flash()
			if randf() < 0.4:
				g.members[0].view.say(CHEERS.pick_random(), 1.8)
			_strike(g)


## Vào dáng: người cầm máy quay về phía người đứng làm mẫu, còn lại nhìn vào máy hoặc ngắm công trình.
func _strike(g: Party) -> void:
	for k in g.members.size():
		var a := g.members[k]
		a.wait = 0.0
		if g.slot:
			a.face = g.members[1].pos - a.pos if k == 0 else g.members[0].pos - a.pos
			a.row = 4 if k == 0 else (5 if randf() < 0.7 or g.wedding else 0)
		else:
			a.face = Vector2(g.spot.look) - a.pos
			a.row = 4 if randf() < 0.45 else 0
			if g.guided and k == 0:  # hướng dẫn viên quay lại nói với đoàn
				a.face = -a.face
				a.row = 0
				a.view.say(g.spot.says, 4.0)
		if g.wedding and k > 0 and g.slot:  # cô dâu chú rể hơi nghiêng vào nhau
			a.face = a.face.normalized() + (g.members[3 - k].pos - a.pos).normalized() * 0.5


func _next_plan(g: Party) -> void:
	if g.slot:
		g.slot.busy = false
		g.slot = {}
	g.state = "go"
	g.left = 14.0
	var free: Array = g.spot.slots.filter(func(k: Dictionary) -> bool: return not k.get("busy", false))
	if free and g.members.size() > 1 and not g.guided and (g.wedding or randf() < 0.7):
		g.slot = free.pick_random()
		g.slot.busy = true
		var f: Vector2 = (g.slot.cam - g.slot.sub).normalized()
		var gap := 9.4 if g.wedding else 8.0
		for k in g.members.size():
			g.members[k].goal = g.slot.cam if k == 0 else g.slot.sub + f.orthogonal() * gap * (k - g.members.size() / 2.0)
	else:
		var middle := _free_point(g.spot.area.grow(-10), g.members[0])
		for k in g.members.size():
			var p := middle if k == 0 else middle + Vector2.from_angle(k * TAU / maxi(g.members.size() - 1, 1)) * (13.0 if g.guided else 9.0)
			g.members[k].goal = p.clamp(g.spot.area.position, g.spot.area.end)
			if solid_at(g.members[k].goal):
				g.members[k].goal = _free_point(g.spot.area, g.members[k])
	for a in g.members:
		a.wait = 0.0
		a.row = 0
