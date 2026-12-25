class_name Gps
## Tìm đường ngắn nhất theo mạng lưới đường phố (CityLayout.exits), dùng cho app dẫn đường.

const METERS := 10.0 / CityLayout.TILE  ## một ô phố tính là 10 m, như trên app

static var pin: Dictionary = {}  ## nơi người chơi tự chọn trên bản đồ {name, pos}; có thì dẫn tới đây trước, xong mới tới đơn
static var _net: AStar2D
static var _edges: Array = []  ## [id đầu, id cuối]
static var _path := PackedVector2Array()
static var _from := Vector2.INF
static var _to := Vector2.INF


static func _id(n: Vector2i) -> int:
	return n.y * 10 + n.x


static func _build() -> void:
	_net = AStar2D.new()
	var l := Game.layout
	for n: Vector2i in l.exits:
		_net.add_point(_id(n), l.crossing(n))
	for n: Vector2i in l.exits:
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			if d in l.exits[n]:
				_net.connect_points(_id(n), _id(n + d))
				_edges.append([_id(n), _id(n + d)])


## Đoạn đường gần p nhất: [điểm trên tim đường, đoạn].
static func _snap(p: Vector2) -> Array:
	if _net == null:
		_build()
	var best := []
	var best_d := INF
	for e: Array in _edges:
		var q := Geometry2D.get_closest_point_to_segment(p, _net.get_point_position(e[0]), _net.get_point_position(e[1]))
		if q.distance_squared_to(p) < best_d:
			best_d = q.distance_squared_to(p)
			best = [q, e]
	return best


## Từ p ra tim con đường gần nhất bao xa.
static func road_gap(p: Vector2) -> float:
	return p.distance_to(_snap(p)[0])


## [chỗ đang đứng, điểm ra đường, các góc cua, điểm rời đường, đích]
static func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	var a := _snap(from)
	var b := _snap(to)
	var mid := PackedVector2Array([a[0], b[0]])
	if a[1] != b[1]:
		_net.add_point(1000, a[0])
		_net.add_point(1001, b[0])
		for i in 2:
			_net.connect_points(1000, a[1][i])
			_net.connect_points(1001, b[1][i])
		mid = _net.get_point_path(1000, 1001)
		_net.remove_point(1000)
		_net.remove_point(1001)
	var out := PackedVector2Array([from])
	for i in mid.size():  # bỏ các điểm nằm giữa đoạn thẳng
		if i > 0 and mid[i].distance_to(mid[i - 1]) < 0.5:
			continue
		if i == 0 or i == mid.size() - 1 or absf((mid[i] - out[-1]).normalized().cross((mid[i + 1] - mid[i]).normalized())) > 0.1:
			out.append(mid[i])
	out.append(to)
	return out


static func length(path: PackedVector2Array) -> float:
	var sum := 0.0
	for i in path.size() - 1:
		sum += path[i].distance_to(path[i + 1])
	return sum


## Đường tới nơi đã chọn trên bản đồ, không có thì tới điểm kế tiếp của đơn đang dẫn; rỗng nếu không có gì.
static func current() -> PackedVector2Array:
	var o := Orders.current()
	if o.is_empty() and pin.is_empty():
		_to = Vector2.INF
		return PackedVector2Array()
	var goal: Vector2 = pin.pos if pin else Orders.stop_of(o).door
	if goal != _to or Game.player_pos.distance_squared_to(_from) > 36.0:
		_to = goal
		_from = Game.player_pos
		_path = route(_from, _to)
	return _path


static func meters(units: float) -> String:
	var m := units * METERS
	return ("%.1f km" % (m / 1000.0)).replace(".", ",") if m >= 1000 else "%d m" % maxi(10, int(m / 10) * 10)


## Câu chỉ đường: "Còn 420 m. 80 m nữa rẽ phải vào Lê Lợi."
static func say(path: PackedVector2Array, facing: Vector2) -> String:
	if path.size() < 3 or path[0].distance_to(path[-1]) < 40.0:
		return "Tới nơi rồi."
	var left := "Còn %s. " % meters(length(path))
	var road := path.slice(1, -1)
	if road.size() < 2:
		return left + "Điểm đến ngay gần đây."
	var dir := road[0].direction_to(road[1])
	if path[0].distance_to(road[0]) < 50.0 and facing.dot(dir) < -0.7:
		return left + "Quay đầu xe lại."
	if road.size() == 2:
		return left + "Chạy thẳng, điểm đến bên %s." % ("phải" if dir.cross(path[-1] - road[1]) > 0 else "trái")
	return left + "%s nữa rẽ %s vào %s." % [meters(road[0].distance_to(road[1])),
		"phải" if dir.cross(road[1].direction_to(road[2])) > 0 else "trái", Game.layout.street_at((road[1] + road[2]) / 2)]
