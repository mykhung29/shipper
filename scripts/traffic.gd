class_name Traffic
extends Node
## Dòng xe trên đường: chạy bên phải, ôm cua theo cung tròn, dừng đèn đỏ, xe buýt ghé trạm.
## Không xe nào đi xuyên xe nào, nhờ ba lớp:
##  1. nhìn trước theo đúng quỹ đạo sắp đi (_look) để giảm tốc từ xa,
##  2. chỉ vào giao lộ khi quỹ đạo không cắt xe đang ở trong đó (_may_enter),
##  3. trước mỗi bước đều thử va chạm, chạm thì không bước (_blocked).
## Chỉ mô phỏng xe quanh người chơi; xe đi quá xa được đưa về một đoạn đường khác ngoài màn hình.

const MAX_AGENTS := 70
const SUPERCAR_CHANCE := 0.03  ## xác suất một ô tô mới xuất hiện là siêu xe (mỗi lúc nhiều nhất một chiếc)
const BUS_DWELL := 4.5  ## giây đón khách ở trạm
const CARS: Array[String] = ["sedan", "sedan", "suv", "suv", "taxi", "taxi", "car"]
const CAR_PAINTS: Array[Color] = [Color("ecebe4"), Color("ecebe4"), Color("b0242f"), Color("3a3d46"), Color("a9aeb4"), Color("2f4a74"), Color("8a6f4e")]
const BIKE_LANES: Array[float] = [8.0, 15.0, 22.0, 29.0, 35.0, 38.0]
const CAR_LANES: Array[float] = [13.0, 34.0]
const BRAKE := 180.0

class Agent extends RoadBody:
	var view := VehicleView.new()
	var is_car: bool  ## xe bốn bánh, kể cả xe buýt
	var is_bus: bool
	var is_police := false
	var parked := false  ## CSGT đang đậu trên vỉa hè, police.gd điều khiển
	var halt_at := 1.0  ## âm = phải dừng ở vị trí along này
	var kind := ""
	var target: Vector2i  ## giao lộ đang chạy tới
	var dir: Vector2i
	var turn: Vector2i  ## hướng sẽ đi sau giao lộ
	var side := 0  ## -1 rẽ trái, 0 đi thẳng, 1 rẽ phải
	var along: float  ## vị trí dọc đường so với tâm giao lộ target (âm = chưa tới)
	var lane: float  ## cách tim đường bao xa, về bên phải
	var home_lane: float
	var detour := -1.0  ## làn lách tạm
	var detour_left := 0.0
	var arc := -1.0  ## tiến độ ôm cua 0..1, âm = đang chạy thẳng
	var arc_r: float
	var arc_start: float
	var cruise: float
	var active: bool
	var inside := false  ## đã được phép vào giao lộ
	var inside_node: Vector2i
	var free := INF  ## khoảng trống phía trước
	var ahead: RoadBody  ## xe chắn phía trước
	var near: Array[RoadBody] = []
	var wait := 0.0
	var jam := 0.0  ## đã đứng bao lâu dù đáng lẽ đi được
	var leaving := 0.0  ## đang mờ dần để rời khỏi đường
	var dwell := 0.0
	var served := false
	var path: PackedVector2Array

var near := 290.0  ## trong tầm này là có thể thấy trên màn hình
var far := 560.0
var agents: Array[Agent] = []
var player: Player
var police: Police
var hull := RoadBody.new()  ## khối va chạm của người chơi
var ran_red := 0  ## số lần người chơi vượt đèn đỏ
var jams := 0  ## số lần phải dùng tới _unjam
var bumps := 0  ## số lần người chơi tông trúng xe khác
var _layout: CityLayout
var _nodes: Array
var _inside: Dictionary = {}  ## giao lộ -> các xe đang ở trong
var _left_parked: Dictionary = {}  ## xe của người chơi để lại trên đường
var _player_was := Vector2.ZERO
var _tick := 0
var _honk := 0.0
var _p: Vector2  # kết quả của _pose
var _f: Vector2


func setup(p: Player, parent: Node2D) -> void:
	player = p
	_layout = Game.layout
	_nodes = _layout.exits.keys()
	_update_hull()
	for i in MAX_AGENTS:
		var a := Agent.new()
		a.is_bus = i % 14 == 3
		a.is_car = a.is_bus or i % 14 in [0, 5, 10]
		a.view.visible = false
		parent.add_child(a.view)
		agents.append(a)
	for i in Police.TEAMS:
		var a := Agent.new()
		a.is_police = true
		a.view.visible = false
		parent.add_child(a.view)
		agents.append(a)
	for a in agents:
		_place(a, 0.0)


## Tỉ lệ xe trên đường theo giờ; cao điểm 7-9h và 16:30-19h.
static func density(hour: float) -> float:
	if (hour >= 7 and hour < 9) or (hour >= 16.5 and hour < 19):
		return 1.0
	if hour < 5 or hour >= 23:
		return 0.15
	if hour >= 19 and hour < 22:
		return 0.75  # tối Sài Gòn vẫn đông
	return 0.35 if hour < 6 or hour >= 22 else 0.6


## 0 = đường thoáng, 1 = đang chen giữa nhiều xe. Người chơi bị chậm lại theo số này.
func crowding(pos: Vector2) -> float:
	var n := 0
	for a in agents:
		if a.active and a.pos.distance_squared_to(pos) < 400.0:
			n += 1
	return minf(n / 3.0, 1.0)


static func _right(dir: Vector2i) -> Vector2:
	return Vector2(-dir.y, dir.x)


# ---------- Người chơi ----------
func _update_hull() -> void:
	hull.pos = player.global_position
	hull.fwd = player.facing.normalized()
	hull.speed = player.velocity.length()
	hull.set_size(VehicleView.half_size(Game.riding) if Game.riding else Vector2(3.5, 3.5))
	for id: String in Game.vehicles:
		if not _left_parked.has(id):
			var b := RoadBody.new()
			b.halted = true
			b.set_size(VehicleView.half_size(id))
			_left_parked[id] = b
		_left_parked[id].pos = Game.vehicles[id].pos if id != Game.riding else Vector2(-9999, -9999)
		_left_parked[id].fwd = Vector2.from_angle(Game.vehicles[id].get("angle", 0.0))


## Vận tốc người chơi sau khi va chạm với xe cộ: chạm thì trượt dọc thân xe, không trượt được thì đứng lại.
func collide(v: Vector2, delta: float) -> Vector2:
	_update_hull()
	var close: Array[Agent] = []
	for a in agents:
		if a.active and a.pos.distance_squared_to(hull.pos) < 6400.0:
			close.append(a)
	var hit := _wall_of(v, delta, close)
	if hit == null:
		return v
	if v.length() > 80.0:
		bumps += 1
		if _honk <= 0:
			Orders.jolt()
		if _honk <= 0:
			_honk = 2.0
			Sfx.play("horn")
	for axis: Vector2 in [hit.fwd, hit.fwd.orthogonal()]:
		var w := axis * v.dot(axis) * 0.9
		if w.length() > 1.0 and _wall_of(w, delta, close) == null:
			return w
	return Vector2.ZERO


## Bẻ lái sang hướng f có quẹt vào xe kế bên không.
func can_turn(f: Vector2) -> bool:
	return not agents.any(func(a: Agent) -> bool: return a.active and hull.hits(hull.pos, f, a) and not hull.hits(hull.pos, hull.fwd, a))


func _wall_of(v: Vector2, delta: float, close: Array[Agent]) -> Agent:
	for a in close:
		if hull.blocked_by(hull.pos + v * delta, hull.fwd, a):
			return a
	return null


# ---------- Đưa xe ra đường ----------
## Chọn dáng xe mỗi lần xuất hiện, nên siêu xe chỉ thỉnh thoảng mới gặp.
func _dress(a: Agent) -> void:
	if a.is_bus:
		a.kind = ["bus_green", "bus_blue", "bus_cyan"].pick_random()
		a.view.show_traffic(a.kind, -1, Color.WHITE)
	elif a.is_police:
		a.kind = "csgt_bike"
		a.view.show_traffic(a.kind, 0, Color.WHITE)
	elif a.is_car:
		a.kind = pick_car(agents.any(func(o: Agent) -> bool: return o != a and o.active and o.kind == "supercar"))
		a.view.show_traffic(a.kind, -1, [Color("2a8fd8"), Color("f0b020"), Color("58b83c")].pick_random() if a.kind == "supercar" else CAR_PAINTS.pick_random())
	else:
		a.kind = ["motorbike", "scooter", "scooter", "motorbike", "escooter"].pick_random()
		a.view.show_traffic(a.kind, randi() % 7, Game.PAINTS.pick_random()[1])
	a.set_size(VehicleView.half_size(a.kind))


static func pick_car(has_supercar: bool) -> String:
	return "supercar" if not has_supercar and randf() < SUPERCAR_CHANCE else CARS.pick_random()


## Đặt xe vào một đoạn đường ngẫu nhiên, cách người chơi ít nhất min_dist.
func _place(a: Agent, min_dist: float) -> void:
	_retire(a)
	if a.is_bus and (Game.hour() < 5 or Game.hour() >= 22):
		return
	for attempt in 40:
		var from: Vector2i = _nodes.pick_random()
		var dir: Vector2i = _layout.exits[from].pick_random()
		if a.is_bus and attempt < 25:  # ưu tiên đoạn đường có trạm
			var stop: Dictionary = _layout.stops.pick_random()
			dir = stop.dir
			from = stop.node
		var length := _layout.crossing(from).distance_to(_layout.crossing(from + dir))
		var room := Signals.STOP_LINE + (45.0 if a.is_bus else 30.0)
		var lane: float = 34.0 if a.is_bus else (CAR_LANES if a.is_car else BIKE_LANES).pick_random()
		var along := -randf_range(room, length - room)
		var p := _layout.crossing(from + dir) + Vector2(dir) * along + _right(dir) * lane
		var d := p.distance_to(player.global_position)
		if d < maxf(min_dist, 60.0) or d > far - 40:
			continue
		a.fwd = Vector2(dir)
		a.hl = 45.0 if a.is_car else 13.0
		a.hw = 11.0 if a.is_car else 5.0
		if a.hits(p, a.fwd, hull, 20.0) or agents.any(func(o: Agent) -> bool: return o.active and a.hits(p, a.fwd, o, 14.0)) \
				or _left_parked.values().any(func(o: RoadBody) -> bool: return a.hits(p, a.fwd, o, 14.0)):
			continue
		_dress(a)
		a.pos = p
		a.dir = dir
		a.target = from + dir
		a.along = along
		a.lane = lane
		a.arc = -1.0
		a.cruise = randf_range(52, 64) if a.is_bus or a.is_police else (randf_range(105, 125) if a.kind == "supercar" else (randf_range(62, 85) if a.is_car else randf_range(70, 115)))
		a.speed = a.cruise * 0.7
		a.active = true
		a.wait = 0.0
		a.dwell = 0.0
		a.halted = false
		a.detour_left = 0.0
		a.near.clear()
		_plan(a)
		_find_near(a)
		a.view.visible = true
		_draw_agent(a)
		return


func _retire(a: Agent) -> void:
	_leave(a)
	a.active = false
	a.view.visible = false
	a.view.modulate.a = 1.0
	a.leaving = 0.0
	a.jam = 0.0
	a.parked = false
	a.halt_at = 1.0


func _leave(a: Agent) -> void:
	if a.inside:
		a.inside = false
		_inside[a.inside_node].erase(a)


## Chọn hướng ở giao lộ tới và làn phù hợp: rẽ trái đi sát tim đường, rẽ phải đi sát lề.
func _plan(a: Agent) -> void:
	var options: Array[Vector2i] = []
	for d: Vector2i in [a.dir, a.dir, a.dir, Vector2i(-a.dir.y, a.dir.x), Vector2i(-a.dir.y, a.dir.x), Vector2i(a.dir.y, -a.dir.x)]:
		if d in _layout.exits[a.target]:
			options.append(d)
	if a.is_bus and randf() < 0.75:  # xe buýt thích đi đường có trạm
		var routes := options.filter(func(d: Vector2i) -> bool: return _layout.stop_on.has([a.target + d, d]))
		if routes:
			options = routes
	# xe buýt dài, quẹo phải lấn qua chiều ngược lại: có lối khác thì đi lối khác
	if a.is_bus:
		var easy := options.filter(func(d: Vector2i) -> bool: return Vector2(d) != _right(a.dir))
		if easy:
			options = easy
	_set_turn(a, options.pick_random())
	a.served = false
	if a.is_car:
		a.home_lane = 13.0 if a.side < 0 else (34.0 if a.side > 0 or a.is_bus else CAR_LANES.pick_random())
	else:
		a.home_lane = randf_range(8, 15) if a.side < 0 else (randf_range(32, 38) if a.side > 0 else BIKE_LANES.pick_random())


func _set_turn(a: Agent, turn: Vector2i) -> void:
	a.turn = turn
	a.side = 0 if turn == a.dir else (1 if Vector2(turn) == _right(a.dir) else -1)


# ---------- Mỗi khung hình ----------
func _physics_process(delta: float) -> void:
	if Game.modal:
		return
	_tick += 1
	Signals.time += delta
	_update_hull()
	_watch_player()
	near = maxf(290.0, 540.0 / Game.view_zoom)  # thu nhỏ thì thấy xa hơn, xe phải xuất hiện xa hơn
	far = near + 270.0
	_honk = maxf(0.0, _honk - delta)
	var wanted := int(MAX_AGENTS * density(Game.hour()))
	for i in agents.size():
		var a := agents[i]
		# xe buýt chạy đủ chuyến từ 5h tới 22h, không theo mật độ
		var on_duty := (Game.hour() >= 5 and Game.hour() < 22) if a.is_bus else (i < wanted or (a.is_police and Game.hour() >= 5.5 and Game.hour() < 23))
		if not a.active:
			if on_duty and (i + _tick) % 20 == 0:
				_place(a, near)
			continue
		if a.parked:
			continue
		var gap := a.pos.distance_to(player.global_position)
		if gap > far or (gap > near and (not on_duty or a.wait > 25.0)):
			_place(a, near) if on_duty else _retire(a)
			continue
		if (i + _tick) % 8 == 0:
			_find_near(a)
		if (i + _tick) % 3 == 0:
			_look(a)
		_drive(a, delta, (i + _tick) % 5 == 0)
		_unjam(a, delta)


## Lưới an toàn: xe đầu hàng đứng quá lâu dù đèn cho đi (hai xe ghì nhau, lối ra tắc) thì mờ dần rồi
## chuyển sang đường khác, để không bao giờ kẹt cứng cả con đường.
func _unjam(a: Agent, delta: float) -> void:
	if a.leaving > 0.0:
		a.leaving -= delta
		a.view.modulate.a = clampf(a.leaving / 0.6, 0.0, 1.0)
		if a.leaving <= 0.0:
			_place(a, near)
		return
	if a.speed > 4.0:
		a.jam = 0.0
		return
	var queued := a.ahead != null and a.free < 12.0 and (a.ahead == hull or a.ahead.halted or (a.ahead.fwd.dot(a.fwd) > 0.9 and (a.ahead.pos - a.pos).dot(a.fwd) > a.hl))
	if a.dwell > 0.0 or a.halt_at < 0.0 or queued or (not a.inside and Signals.state(a.target, a.dir) in [Signals.RED, Signals.YELLOW]):
		return
	a.jam += delta
	if a.jam > (5.0 if a.inside else 13.0):
		jams += 1
		a.leaving = 0.6


func _find_near(a: Agent) -> void:
	a.near.clear()
	for o in agents:
		if o != a and o.active and o.pos.distance_squared_to(a.pos) < 25600.0:
			a.near.append(o)
	for o: RoadBody in _left_parked.values():
		if o.pos.distance_squared_to(a.pos) < 25600.0:
			a.near.append(o)
	a.near.append(hull)
	_look(a)


## Tư thế của xe sau khi đi thêm s dọc theo quỹ đạo, để vào _p và _f.
func _pose(a: Agent, s: float) -> void:
	var node := _layout.crossing(a.target)
	var f := Vector2(a.dir)
	var r := _right(a.dir)
	var start := a.arc_start if a.arc >= 0.0 or a.inside else _arc_start(a)
	if a.side == 0:
		_p = node + f * (a.along + s) + r * a.lane
		_f = f
		return
	var radius := a.arc_r if a.arc >= 0.0 or a.inside else _arc_radius(a)
	var length := radius * PI / 2
	var on := (a.arc * length if a.arc >= 0.0 else a.along - start) + s  # quãng đường tính từ đầu cung
	if on <= 0.0:
		_p = node + f * (start + on) + r * a.lane
		_f = f
		return
	var t := Vector2(a.turn)
	var angle := minf(on / radius, PI / 2)
	var axle := _axle(a)  # chính trục sau chạy theo cung tròn, thân xe vươn ra trước nó
	_f = f * cos(angle) + t * sin(angle)
	_p = node + f * (start - axle + radius * sin(angle)) + r * a.lane + t * (radius * (1.0 - cos(angle)) + maxf(0.0, on - length)) + _f * axle


## Trục sau cách giữa xe bao xa; càng xa thì đuôi càng ít vẫy ra ngoài.
func _axle(a: Agent) -> float:
	return a.hl * ((0.9 if a.side > 0 else 0.75) if a.is_bus else 0.8)


func _arc_radius(a: Agent) -> float:
	if a.is_bus:
		return 22.0 if a.side > 0 else 60.0
	if a.is_car:
		return 24.0 if a.side > 0 else 40.0
	return 20.0 if a.side > 0 else 30.0


func _arc_start(a: Agent) -> float:
	return -a.side * a.lane - _arc_radius(a) + _axle(a)


## Đo khoảng trống phía trước theo đúng quỹ đạo sắp đi.
func _look(a: Agent) -> void:
	a.free = INF
	a.ahead = null
	var curving := a.side != 0 and (a.arc >= 0.0 or _arc_start(a) - a.along < 50.0)
	if curving:
		for s in range(6, 55, 8):
			_pose(a, s)
			for o in a.near:
				# xe đang kề bên thì chỉ cần không chạm; xe ở phía trước thì chừa thêm chút hở
				var beside := absf((o.pos - a.pos).dot(a.fwd)) < a.hl + o.hl
				if a.hits(_p, _f, o, -0.4 if beside else 1.0) and not (a.hits(a.pos, a.fwd, o, 1.0) and (o.pos - a.pos).dot(a.fwd) < 0.0):
					a.free = s - 6.0
					a.ahead = o
					return
		return
	for o in a.near:
		var d := o.pos - a.pos
		var ahead := d.dot(a.fwd)
		if ahead <= 0.0 or ahead > 150.0:
			continue
		var c := absf(a.fwd.dot(o.fwd))
		var s := absf(a.fwd.cross(o.fwd))
		var gap := ahead - a.hl - o.hl * c - o.hw * s
		# đã đi song song thì chỉ cần không chạm, chưa tới thì chừa thêm chút hở
		if absf(d.cross(a.fwd)) < a.hw + o.hl * s + o.hw * c + (1.0 if gap > -4.0 else 0.0):
			if gap < a.free:
				a.free = gap
				a.ahead = o


func _blocked(a: Agent, p: Vector2, f: Vector2) -> bool:
	for o in a.near:
		if a.blocked_by(p, f, o):
			return true
	return false


func _drive(a: Agent, delta: float, think: bool) -> void:
	if a.dwell > 0.0:
		a.dwell -= delta
		if a.dwell <= 0.0:
			a.halted = false
		return
	var limit := a.cruise
	# xe phía trước
	if a.ahead:
		var keep := 9.0 if a.ahead == hull else 5.0
		var its := maxf(0.0, a.ahead.fwd.dot(a.fwd)) * a.ahead.speed
		limit = minf(limit, sqrt(its * its + 2.0 * BRAKE * maxf(0.0, a.free - keep)))
		if a.ahead == hull and limit < 5 and _honk <= 0 and player.velocity.length() < 10:
			_honk = randf_range(5, 10)
			Sfx.play("horn")
	limit = minf(limit, _junction_limit(a, think))
	if a.arc >= 0.0 or a.side != 0:  # giảm tốc khi vào cua
		var corner := (38.0 if a.side > 0 else 44.0) if a.is_bus else ((46.0 if a.side > 0 else 60.0) if a.is_car else (54.0 if a.side > 0 else 68.0))
		limit = minf(limit, corner if a.arc >= 0.0 else sqrt(corner * corner + 280.0 * maxf(0.0, _arc_start(a) - a.along)))
	if a.is_bus and not a.served and a.arc < 0.0:
		limit = minf(limit, _stop_limit(a))
	if a.halt_at < 0.0 and a.arc < 0.0:
		limit = minf(limit, sqrt(160.0 * maxf(0.0, a.halt_at - a.along)))
	a.speed = move_toward(a.speed, limit, (300.0 if limit < a.speed else (45.0 if a.is_bus else 85.0)) * delta)
	a.wait = a.wait + delta if a.speed < 2.0 else 0.0
	if a.wait > 14.0 and not a.inside and think and Signals.state(a.target, a.dir) != Signals.RED:  # kẹt lâu thì đổi ý đi hướng khác
		_plan(a)
		a.wait = 5.0
	# vướng xe kề bên nên không bẻ lái được: thôi rẽ, chạy thẳng nếu đường có lối
	if a.wait > 2.5 and a.inside and a.inside_node == a.target and a.side != 0 and a.arc < 0.1 and a.dir in _layout.exits[a.target]:
		_set_turn(a, a.dir)
		a.arc = -1.0
		a.wait = 0.0
	_step(a, delta)
	_draw_agent(a)


## Tiến một bước; nếu bước đó chạm xe khác thì đứng yên.
func _step(a: Agent, delta: float) -> void:
	var was_along := a.along
	var was_arc := a.arc
	var was_lane := a.lane
	var go := a.speed * delta
	if a.arc >= 0.0:
		a.arc += go / (a.arc_r * PI / 2)
	else:
		if not a.inside:
			a.lane = move_toward(a.lane, _wanted_lane(a, delta), minf(26.0, a.speed * 0.5 + 8.0) * delta)
		a.along += go
		if a.side != 0 and a.inside and a.along >= a.arc_start:
			a.arc = (a.along - a.arc_start) / (a.arc_r * PI / 2)
	_pose(a, 0.0)
	if _blocked(a, _p, _f):
		if was_arc < 0.0 and a.lane != was_lane:  # thử lại mà không lách ngang
			a.lane = was_lane
			_pose(a, 0.0)
		if _blocked(a, _p, _f):
			a.along = was_along
			a.arc = was_arc
			a.lane = was_lane
			a.speed = 0.0
			return
	a.pos = _p
	a.fwd = _f
	if a.arc >= 1.0:
		_next_road(a, a.lane, Vector2(a.turn))
	elif a.side == 0 and a.along >= 0.0:
		_next_road(a, a.lane, Vector2(a.dir))
	if a.inside and a.target != a.inside_node:
		var out := (a.pos - _layout.crossing(a.inside_node)).dot(a.fwd)
		if out > a.hl + 50.0:
			_leave(a)


func _next_road(a: Agent, lane: float, f: Vector2) -> void:
	a.target += a.turn
	a.dir = a.turn
	a.lane = lane
	a.arc = -1.0
	a.fwd = f
	a.along = (a.pos - _layout.crossing(a.target)).dot(f)
	_plan(a)
	_look(a)


func _wanted_lane(a: Agent, delta: float) -> float:
	a.detour_left -= delta
	if a.ahead and a.detour_left <= 0.0 and a.free < 34.0 and (a.ahead.halted or a.ahead == hull or not a.is_car) and a.ahead.speed < a.cruise * 0.6:
		var best := -1.0
		for l in (CAR_LANES if a.is_car else BIKE_LANES):
			if (a.side < 0 and l > 20.0) or (a.side > 0 and l < 28.0 and a.ahead != hull and not a.ahead.halted):
				continue  # sắp rẽ thì không lách sang phía bên kia
			if absf(l - a.lane) > 3.0 and (best < 0 or absf(l - a.lane) < absf(best - a.lane)) and _lane_clear(a, l):
				best = l
		a.detour = best if best > 0 else a.lane
		a.detour_left = 2.5 if best > 0 else 0.4
	return a.detour if a.detour_left > 0.0 else a.home_lane


func _lane_clear(a: Agent, lane: float) -> bool:
	for o in a.near:
		var d := o.pos - a.pos
		var ahead := d.dot(a.fwd)
		var c := absf(a.fwd.dot(o.fwd))
		var s := absf(a.fwd.cross(o.fwd))
		var ex := a.hl + o.hl * c + o.hw * s
		if ahead > -ex - 10.0 and ahead < ex + 30.0 and absf(d.dot(_right(a.dir)) - (lane - a.lane)) < a.hw + o.hl * s + o.hw * c + 1.5:
			return false
	return true


# ---------- Trạm xe buýt ----------
func _stop_limit(a: Agent) -> float:
	var stop: Dictionary = _layout.stop_on.get([a.target, a.dir], {})
	if stop.is_empty():
		return INF
	var rest: float = stop.along - a.along
	if rest < -4.0 or rest > 160.0:
		return INF
	if rest < 1.5:
		a.served = true
		a.halted = true
		a.speed = 0.0
		a.dwell = BUS_DWELL
		stop.boarded = Game.minutes
		return 0.0
	return maxf(6.0, sqrt(200.0 * rest))


# ---------- Giao lộ ----------
## Chưa được vào giao lộ thì dừng ngay trước vạch.
func _junction_limit(a: Agent, think: bool) -> float:
	if a.arc >= 0.0:
		return INF
	var gap := -a.along - Signals.STOP_LINE - a.hl
	if a.inside:
		if a.inside_node == a.target and gap > 0.0 and Signals.state(a.target, a.dir) == Signals.RED:
			_leave(a)
		else:
			return INF
	if gap > 90.0:
		return INF
	# chỗ hai đoạn đường nối nhau (không ai cắt ngang) thì không phải giao lộ: cứ chạy tiếp
	if _layout.exits[a.target].size() == 2:
		_enter(a)
		_trace(a, maxf(0.0, gap))
		return INF
	var braking := a.speed * a.speed / (2.0 * BRAKE)
	if think and gap < braking + 14.0 and not (a.ahead and a.free < gap and a.ahead.speed < 6.0):
		var s := Signals.state(a.target, a.dir)
		if (s == Signals.GREEN or s == Signals.BLINK or (s == Signals.YELLOW and gap < braking and Signals.left(a.target, a.dir) > 1)) and _may_enter(a, gap):
			_enter(a)
			return INF
	return sqrt(2.0 * BRAKE * maxf(0.0, gap - 1.0))


func _enter(a: Agent) -> void:
	a.arc_r = _arc_radius(a)
	a.arc_start = _arc_start(a)
	a.inside = true
	a.inside_node = a.target
	a.jam = 0.0
	_inside.get_or_add(a.target, []).append(a)


func _may_enter(a: Agent, gap: float) -> bool:
	# chưa kịp sang đúng làn để rẽ thì đi thẳng, nếu đường có lối
	if ((a.side < 0 and a.lane > 20.0) or (a.side > 0 and a.lane < 28.0)) and a.dir in _layout.exits[a.target]:
		_set_turn(a, a.dir)
	a.arc_r = _arc_radius(a)
	a.arc_start = _arc_start(a)
	# xe dài: cả đường cua phải trống, tính luôn xe đang chờ ở các vạch; không trống thì thôi rẽ, đi thẳng
	if a.is_car and a.side != 0 and not _curve_clear(a):
		if not a.dir in _layout.exits[a.target]:
			return false
		_set_turn(a, a.dir)
	# phía bên kia đang kẹt thì không chen vào giữa ngã tư
	var node := _layout.crossing(a.target)
	var out := Vector2(a.turn)
	for o in agents:
		if o == a or not o.active or o.dir != a.turn or o.speed > 8.0:
			continue
		var d := o.pos - node
		var past := d.dot(out)
		if past > 0.0 and past - o.hl < 60.0 + 2.0 * a.hl and absf(d.dot(_right(a.turn)) - a.lane) < a.hw + o.hw + 1.0:
			return false
	var others: Array = _inside.get(a.target, [])
	if others.is_empty():
		_trace(a, maxf(0.0, gap))
		return true
	var traced := false
	for o: Agent in others:
		if o.dir == a.dir and o.target == a.target:  # cùng chiều: chỉ kẹt khi người rẽ phải cắt mặt người bên cạnh
			if (a.side - o.side) * (a.lane - o.lane) < 0.0:
				return false
			# lúc rẽ đuôi xe vẫy ra ngoài, nên hai xe kề nhau phải vào lần lượt
			if (a.side != 0 or o.side != 0) and absf(a.lane - o.lane) < a.hw + o.hw + 9.0 and o.along - a.along < a.hl + o.hl + 12.0 and o.arc < 0.7:
				return false
			continue
		if o.dir == -a.dir and o.target == a.target and a.side >= 0 and o.side >= 0:
			continue
		if not traced:
			_trace(a, maxf(0.0, gap))
			traced = true
		var reach := a.hw + o.hw + 3.0 + (6.0 if a.is_bus or o.is_bus else 0.0)
		reach *= reach
		var from := _progress(o)
		for k in range(from, o.path.size()):
			for q in a.path:
				if q.distance_squared_to(o.path[k]) < reach:
					return false
	if not traced:
		_trace(a, maxf(0.0, gap))
	return true


func _curve_clear(a: Agent) -> bool:
	var s := a.arc_start - a.along
	var end := s + a.arc_r * PI / 2 + 12.0
	while s < end:
		_pose(a, s)
		for o in a.near:
			if o.speed < 5.0 and a.hits(_p, _f, o, 0.5):
				return false
		s += 8.0
	return true


## Ghi lại quỹ đạo qua giao lộ thành các điểm cách nhau 9 đơn vị.
func _trace(a: Agent, gap: float) -> void:
	a.path = PackedVector2Array()
	var length := 2.0 * (Signals.STOP_LINE + a.hl) + gap
	if a.side != 0:
		length = a.arc_start - a.along + a.arc_r * PI / 2 + 40.0 + a.hl
	var s := gap
	while s < length:
		_pose(a, s)
		a.path.append(_p)
		s += 9.0


## Điểm đầu tiên trên quỹ đạo mà đuôi xe chưa đi qua.
func _progress(o: Agent) -> int:
	var best := 0
	var best_d := INF
	for k in o.path.size():
		var d := o.path[k].distance_squared_to(o.pos)
		if d < best_d:
			best_d = d
			best = k
	return maxi(0, best - ceili(o.hl / 9.0) - 1)


## Người chơi cán vạch lúc đèn đỏ thì bị nhắc và trừ chút uy tín.
func _watch_player() -> void:
	var v := player.velocity
	var before := _player_was
	_player_was = player.global_position
	if not Game.riding or v.length() < 30.0:
		return
	var dir := Vector2i(int(signf(v.x)), 0) if absf(v.x) > absf(v.y) else Vector2i(0, int(signf(v.y)))
	for n in _layout.signals:
		var to := _layout.crossing(n) - _player_was
		var ahead := to.dot(Vector2(dir))
		if absf(to.dot(_right(dir))) < 48.0 and ahead <= Signals.STOP_LINE and ahead > 40.0 and (_layout.crossing(n) - before).dot(Vector2(dir)) > Signals.STOP_LINE:
			if Signals.state(n, dir) == Signals.RED:
				ran_red += 1
				Orders.jolt()
				Game.reputation = maxf(1.0, Game.reputation - 0.05)
				Sfx.play("horn")
				Game.toast.emit("Tuýt! CSGT thấy bạn vượt đèn đỏ. Uy tín giảm nhẹ." if police and police.guards(n) else "Vượt đèn đỏ! Uy tín giảm nhẹ, chạy cẩn thận nghen.", "bad")


func _draw_agent(a: Agent) -> void:
	a.view.position = Iso.snapped_at(a.pos)
	var lean := a.side if a.arc > 0.06 and a.arc < 0.94 and a.speed > 12.0 else 0
	a.view.face(a.fwd.angle(), lean)
