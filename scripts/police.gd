class_name Police
extends Node
## Tổ CSGT: hai người một xe, chạy tuần tra cùng dòng xe; lâu lâu tấp lên đậu trên vỉa hè gần ngã tư,
## một người đi xuống đứng ở vạch sang đường điều tiết, một người đứng cạnh xe quan sát, xong thì chạy tiếp.
## Điều tiết có tác dụng thật: chiều đang xanh mà vắng, chiều kia đông xe chờ thì chuyển đèn sớm (Signals.skip).

const TEAMS := 3
const PARK := -118.0  ## chỗ đậu, tính từ tâm ngã tư
const POST := -57.0  ## vạch sang đường, trước mặt hàng xe đang chờ
const CURB := 40.0  ## làn sát lề
const WALK := 56.0  ## giữa vỉa hè

class Team extends RefCounted:
	var bike: Traffic.Agent
	var state := "patrol"
	var left := 0.0
	var k := 0.0  ## tiến độ lên, xuống lề
	var stuck := 0.0
	var men: Array[Crowd.Walker] = []
	var talk: Dictionary = {}
	var light := -1

var teams: Array[Team] = []
var traffic: Traffic
var crowd: Crowd


func setup(t: Traffic, c: Crowd) -> void:
	traffic = t
	crowd = c
	t.police = self
	for a in t.agents:
		if a.is_police:
			var team := Team.new()
			team.bike = a
			team.left = 3.0 + teams.size() * 9.0
			for i in 2:
				var man := crowd._new_walker("csgt")
				man.scripted = true
				man.from = 99.0  # chỉ hiện khi xuống xe
				man.speed = 32.0
				team.men.append(man)
			teams.append(team)


## Có CSGT đang đứng gác ở giao lộ này không.
func guards(node: Vector2i) -> bool:
	return teams.any(func(t: Team) -> bool: return t.men[0].from < 24.0 and t.bike.target == node)


func _at(a: Traffic.Agent, along: float, side: float) -> Vector2:
	return Game.layout.crossing(a.target) + Vector2(a.dir) * along + Traffic._right(a.dir) * side


func _physics_process(delta: float) -> void:
	if Game.modal:
		return
	for t in teams:
		var a := t.bike
		if not a.active:
			if t.state != "patrol":
				_reset(t)
			continue
		if a.parked and a.pos.distance_to(Game.player_pos) > traffic.far + 160.0:
			traffic._retire(a)
			_reset(t)
			continue
		t.left -= delta
		if a.parked and (traffic._tick + a.target.x) % 8 == 0:
			traffic._find_near(a)
		match t.state:
			"patrol": _patrol(t)
			"pull": _pull(t)
			"climb": _glide(t, delta, _at(a, PARK - 24, a.lane), _at(a, PARK, WALK), 0.5)
			"walk": _walk_out(t, delta)
			"direct": _direct(t, delta)
			"back": _walk_back(t, delta)
			"leave": _glide(t, delta, _at(a, PARK, WALK), _at(a, PARK + 26, CURB - 3), -0.5)


func _reset(t: Team) -> void:
	_remove_men(t)
	t.state = "patrol"
	t.left = randf_range(6, 14)
	t.k = 0.0
	t.stuck = 0.0
	t.bike.halt_at = 1.0


func _patrol(t: Team) -> void:
	var a := t.bike
	if t.left > 0.0 or a.inside or a.arc >= 0.0 or a.along < -290.0 or a.along > -190.0 or a.lane < 20.0 or not a.target in Game.layout.signals:
		return
	# chỉ đậu bên lề xa camera, bên kia bị nhà phía trước che mất
	var right := Traffic._right(a.dir)
	if right.x + right.y > 0.0 or guards(a.target) or not _room(a):
		return
	t.state = "pull"
	t.left = 12.0
	a.home_lane = CURB
	a.detour_left = 0.0
	a.halt_at = PARK - 24


## Khúc vỉa hè có đủ chỗ đậu xe và đi ra góc ngã tư không.
func _room(a: Traffic.Agent) -> bool:
	for k in range(int(PARK) - 14, int(PARK) + 15, 7):
		for side: float in [WALK - 4, WALK + 3]:
			var p := _at(a, k, side)
			if crowd.solid_at(p, 2.0) or Game.layout.tile(Vector2i(p / CityLayout.TILE)) != CityLayout.T.SIDEWALK:
				return false
	return not Game.layout.buildings.any(func(b: CityLayout.Building) -> bool: return b.kind != "resident" and b.door.distance_to(_at(a, PARK, WALK + 8)) < 30.0)


func _pull(t: Team) -> void:
	var a := t.bike
	if a.inside or t.left < 0.0:
		_reset(t)
		return
	a.home_lane = CURB
	if a.along > a.halt_at - 5.0 and a.lane > CURB - 5.0 and a.speed < 6.0:
		a.parked = true
		a.halted = true
		a.speed = 0.0
		t.state = "climb"
		t.k = 0.0


## Chạy chậm từ lòng đường lên vỉa hè (hoặc ngược lại), vướng ai thì chờ.
func _glide(t: Team, delta: float, from: Vector2, to: Vector2, tilt: float) -> void:
	var a := t.bike
	if t.state == "leave" and t.k == 0.0 and not _lane_free(a, to):
		return
	var k := minf(1.0, t.k + delta / 1.5)
	var p := from.lerp(to, k)
	var f := Vector2(a.dir).rotated(tilt * sin(k * PI))
	var blocked := traffic._blocked(a, p, f) or crowd.walkers.any(func(w: Crowd.Walker) -> bool: return w.on and Crowd._touches(a, w.pos - (p - a.pos), Crowd.BODY) and not Crowd._touches(a, w.pos, Crowd.BODY))
	if blocked:
		t.stuck += delta
		if t.stuck > 10.0:  # kẹt mãi thì thôi, đi chỗ khác
			traffic._retire(a)
			_reset(t)
		return
	t.k = k
	a.pos = p
	a.fwd = f
	traffic._draw_agent(a)
	if k < 1.0:
		return
	t.k = 0.0
	t.stuck = 0.0
	if t.state == "climb":
		a.view.show_traffic("csgt_bike", -1, Color.WHITE)
		crowd.bodies.append(a)
		for i in 2:
			var man := t.men[i]
			man.pos = _at(a, PARK + 10 - i * 18, WALK - 8.5)
			man.from = 0.0
			man.to = 24.0
			man.wait = 0.0
			man.face = Vector2(a.dir)
		t.talk = {name = "Anh CSGT", lines = ["Đội nón bảo hiểm đàng hoàng, chạy chậm thôi bạn nha.", "Đèn đỏ thì dừng sau vạch. Vội mấy cũng ráng chờ vài giây.", "Giờ tan tầm ngã tư này đông lắm, tụi anh phải xuống đứng gác."], at = t.men[1].pos / CityLayout.TILE, hours = [0, 24]}
		Npcs.wandering.append(t.talk)
		t.state = "walk"
	else:
		a.parked = false
		a.halted = false
		a.lane = CURB - 3
		a.along = PARK + 26
		a.arc = -1.0
		a.speed = 15.0
		a.wait = 0.0
		traffic._plan(a)
		traffic._find_near(a)
		_reset(t)
		t.left = randf_range(35, 70)


func _lane_free(a: Traffic.Agent, spot: Vector2) -> bool:
	for o in traffic.agents:
		if o == a or not o.active or o.parked:
			continue
		var d := o.pos - spot
		var behind := -d.dot(Vector2(a.dir))
		if absf(d.cross(Vector2(a.dir))) < 18.0 and behind > -34.0 and behind < 36.0 + o.speed * 0.8:
			return false
	return true


## Nửa đường phía xe đang chờ có an toàn để bước xuống không: đèn đỏ còn đủ lâu và không xe nào đang trờ tới.
func _safe(a: Traffic.Agent) -> bool:
	var s := Signals.state(a.target, a.dir)
	if s != Signals.BLINK and (s != Signals.RED or Signals.left(a.target, a.dir) < 4):
		return false
	var middle := _at(a, POST, 25)
	for o in traffic.agents:
		if o.active and not o.parked and o.speed > 5.0 and o.pos.distance_to(middle) < 60.0 and (o.dir == a.dir or o.arc >= 0.0):
			return false
	return Game.riding == "" or traffic.hull.pos.distance_to(middle) > 45.0


func _walk_out(t: Team, delta: float) -> void:
	var a := t.bike
	_stand_by(t, delta)
	var man := t.men[0]
	man.moved = false
	var corner := _at(a, POST, 50)
	if t.k == 0.0:
		if crowd.walk(man, corner, delta) or man.pos.distance_to(corner) < 5.0:
			man.face = -Traffic._right(a.dir)
			man.row = 0
			if _safe(a):
				t.k = 1.0
	elif crowd.walk(man, _at(a, POST, 0), delta):
		t.state = "direct"
		t.left = randf_range(35, 55)
		t.light = -1
	crowd.show_walker(man, delta)


## Người thứ hai đứng cạnh xe nhìn ra đường.
func _stand_by(t: Team, delta: float) -> void:
	var man := t.men[1]
	man.moved = false
	if crowd.walk(man, _at(t.bike, PARK + 20, WALK - 7), delta):
		man.face = -Traffic._right(t.bike.dir) - Vector2(t.bike.dir) * 0.6
		man.row = 0
	t.talk.at = man.pos / CityLayout.TILE
	crowd.show_walker(man, delta)


func _direct(t: Team, delta: float) -> void:
	var a := t.bike
	var man := t.men[0]
	man.pos = man.pos.move_toward(_at(a, POST, 0), 20.0 * delta)  # đứng đúng vạch tim đường, xe to hai bên vừa lọt
	_stand_by(t, delta)
	var s := Signals.state(a.target, a.dir)
	if s != t.light:
		if t.light >= 0 and s != Signals.YELLOW:
			man.view.say("Tuýt!", 1.0)
		t.light = s
	man.moved = false
	if s == Signals.RED:  # chặn hàng xe trước mặt
		man.face = -Vector2(a.dir)
		man.row = 4
	elif s == Signals.YELLOW:
		man.face = -Vector2(a.dir)
		man.row = 5
	else:
		man.face = -Vector2(a.dir)
		man.row = 6 if int(t.left * 2.5) % 2 else 5
	crowd.show_walker(man, delta)
	if traffic._tick % 60 == 0:
		_balance(a.target)
	if t.left <= 0.0 and _safe(a):
		t.state = "back"
		t.k = 0.0


## Chiều đang xanh không còn ai mà chiều kia đang dồn xe thì cho chuyển đèn.
func _balance(node: Vector2i) -> void:
	var c := Game.layout.crossing(node)
	var coming := [0, 0]
	for o in traffic.agents:
		if o.active and not o.parked and o.target == node and o.pos.distance_to(c) < 240.0:
			coming[0 if o.dir.x else 1] += 1
	var green := 0 if Signals.state(node, Vector2i.RIGHT) == Signals.GREEN else (1 if Signals.state(node, Vector2i.DOWN) == Signals.GREEN else -1)
	if green >= 0 and coming[green] == 0 and coming[1 - green] >= 2:
		Signals.skip(node)


func _walk_back(t: Team, delta: float) -> void:
	var a := t.bike
	var man := t.men[0]
	man.moved = false
	if t.k == 0.0:
		if crowd.walk(man, _at(a, POST, 50), delta) or man.pos.distance_to(_at(a, POST, 50)) < 4.0:
			t.k = 1.0
		_stand_by(t, delta)
	else:
		t.stuck += delta
		var done := 0
		for i in 2:
			var m := t.men[i]
			m.moved = false
			var seat := _at(a, PARK + 10 - i * 18, WALK - 8.5)
			if crowd.walk(m, seat, delta) or m.pos.distance_to(seat) < 5.0 or t.stuck > 15.0:
				done += 1
			crowd.show_walker(m, delta)
		if done == 2:
			_remove_men(t)
			a.view.show_traffic("csgt_bike", 0, Color.WHITE)
			t.state = "leave"
			t.k = 0.0
			t.stuck = 0.0
		return
	crowd.show_walker(man, delta)


func _remove_men(t: Team) -> void:
	crowd.bodies.erase(t.bike)
	Npcs.wandering.erase(t.talk)
	for man in t.men:
		man.from = 99.0
		man.on = false
		man.view.visible = false
