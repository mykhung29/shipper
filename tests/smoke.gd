extends Node
## Kiểm tra tự động:  godot --headless --path . res://tests/smoke.tscn
## Chạy riêng một phần (các phần độc lập, chạy song song được):  ... -- --part=logic|world|traffic|crowd|police
## Chụp màn hình (bỏ --headless):  ... -- --part=shots --shots=<thư mục>

## Số bước mỗi phần; script lỗi giữa chừng sẽ làm thiếu bước
const EXPECTED := {"logic": 61, "world": 42, "traffic": 13, "crowd": 10, "police": 7, "shots": 0, "appshots": 0, "shopshots": 0, "petshots": 0, "mapshots": 0}
var _fails := 0
var _count := 0
var _world: World


func _ready() -> void:
	var part := ""
	var dir := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--part="):
			part = arg.trim_prefix("--part=")
		elif arg.begins_with("--shots="):
			dir = arg.trim_prefix("--shots=")
	# không đụng tới file lưu thật, và mỗi phần một file để chạy song song
	Game.save_path = "user://test_save_%s.dat" % (part if part else "all")
	seed(1)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			seed(int(arg.trim_prefix("--seed=")))
			Game.save_path = Game.save_path.replace(".dat", arg.trim_prefix("--seed=") + ".dat")
	var want := 0
	for name_: String in ([part] if part else ["logic", "world", "traffic", "crowd", "police"]):
		want += EXPECTED[name_]
		if name_ == "logic":
			_test_layout()
			_test_orders()
			_test_gps()
			_test_vehicles_and_time()
			_test_shop()
			_test_save()
			continue
		Game.new_game()
		_world = load("res://scenes/world.tscn").instantiate()
		add_child(_world)
		await _frames(5)
		match name_:
			"world": await _test_world()
			"traffic": await _test_traffic()
			"crowd": await _test_crowd()
			"police": await _test_police()
			"shots": await _shots(dir)
			"appshots": await _app_shots(dir)
			"shopshots": await _shop_shots(dir)
			"petshots": await _pet_shots(dir)
			"mapshots": await _map_shots(dir)
		_world.queue_free()
		await _frames(2)
	if FileAccess.file_exists(Game.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	if _count != want:
		_fails += 1
		print("  LỖI  chạy %d bước, đáng lẽ %d" % [_count, want])
	print("KẾT QUẢ: %s" % ("ĐẠT" if _fails == 0 else "%d LỖI" % _fails))
	get_tree().quit(_fails)


func check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  LỖI  ") + what)
	_count += 1
	if not ok:
		_fails += 1


func _test_layout() -> void:
	var l := Game.layout
	var seen := {}
	var queue: Array[Vector2i] = [Vector2i(l.home.door / 16)]
	seen[queue[0]] = true
	while queue:
		var c: Vector2i = queue.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not seen.has(c + d) and not l.is_solid(c + d):
				seen[c + d] = true
				queue.append(c + d)
	check(l.buildings.all(func(b: CityLayout.Building) -> bool: return seen.has(Vector2i(b.door / 16))), "mọi cửa nhà đều đi tới được (%d nhà)" % l.buildings.size())
	check(l.unplaced.is_empty(), "mọi cửa hàng đều được đặt lên bản đồ")
	check(l.of_kind(["station"]).size() >= 4 and l.home != null, "có nhà và %d cây xăng" % l.of_kind(["station"]).size())
	var addresses := {}
	for b in l.buildings:
		addresses[b.address] = true
		if b.is_shop() and not Orders.ITEMS.has(b.name):
			check(false, "quán %s thiếu danh sách món" % b.name)
	check(addresses.size() == l.buildings.size(), "địa chỉ không trùng nhau")


	# quy hoạch: mọi giao lộ rẽ được, mọi khối phố không đè lên đường, mốc chính nằm đúng tương quan như bản đồ thật
	check(l.exits.values().all(func(e: Array) -> bool: return e.size() >= 2), "không có giao lộ cụt")
	var paved_over := 0
	for i in l.blocks.size():
		for y in range(l.blocks[i].position.y, l.blocks[i].end.y):
			for x in range(l.blocks[i].position.x, l.blocks[i].end.x):
				paved_over += int(l.is_road(Vector2i(x, y)))
	var covered := 0
	for r in l.blocks:
		covered += r.get_area()
	var road := 0
	for a in l.axis:
		road += int(a > 0)
	check(paved_over == 0 and covered + road == l.bank_x * l.size.y, "khối phố và đường ghép kín, không đè nhau")
	var pin := {}
	for b in l.buildings:
		if b.kind == "sight" or b.name in ["Chợ Bến Thành", "Bưu Điện Thành Phố"]:
			pin[b.sprite] = Iso.at(b.door)
	check(pin.palace.x < pin.cathedral.x and pin.cathedral.y < pin.palace.y and pin.market.y > pin.palace.y and pin.market.x < pin.opera.x and pin.opera.y < pin.market.y and pin.post_office.x > pin.cathedral.x and pin.city_hall.x < pin.opera.x, "vị trí các công trình khớp bản đồ thật")
	check(l.exits.keys().all(func(n: Vector2i) -> bool: return (l.exits[n].size() > 2) == (n in l.signals)), "ngã ba ngã tư nào cũng có đèn (%d giao lộ)" % l.signals.size())
	Game.minutes = 8 * 60
	var clash := 0
	for k in 60:
		Signals.time = k * 0.5
		for n in l.signals:
			clash += int(Signals.state(n, Vector2i.RIGHT) != Signals.RED and Signals.state(n, Vector2i.DOWN) != Signals.RED)
	check(clash == 0, "không bao giờ hai chiều cùng xanh")
	check(l.stops.size() >= 8 and l.stops.all(func(s: Dictionary) -> bool: return l.is_road(Vector2i(s.at / 16)) and l.tile(Vector2i(s.at / 16)) in [CityLayout.T.BUS_H, CityLayout.T.BUS_V]), "có %d trạm xe buýt kèm ô đậu dưới đường" % l.stops.size())
	# nhà cửa đa dạng: không hai căn liền nhau trùng mẫu
	var twins := 0
	var looks := {}
	var tall := {}
	for i in range(1, l.buildings.size()):
		var a := l.buildings[i - 1]
		var b := l.buildings[i]
		looks[b.sprite] = looks.get(b.sprite, 0) + 1
		if b.sprite.begins_with("nha_"):
			tall[b.sprite.split("_")[2]] = true
		twins += int(a.sprite == b.sprite and a.tiles.position.y == b.tiles.position.y and b.tiles.position.x - a.tiles.end.x <= 3 and b.tiles.position.x >= a.tiles.end.x)
	check(twins == 0, "không có hai căn giống nhau đứng liền nhau")
	check(looks.size() > 80 and tall.size() == 4 and looks.values().max() < l.buildings.size() / 14, "%d kiểu nhà, từ 1 tới 4 tầng, kiểu nhiều nhất %d căn" % [looks.size(), looks.values().max()])
	var evening := l.stalls.filter(func(s: Array) -> bool: return s[2] <= 19.0 and s[3] > 19.0).size()
	var noon := l.stalls.filter(func(s: Array) -> bool: return s[2] <= 12.0 and s[3] > 12.0).size()
	check(evening > 100 and noon < evening / 2, "tối có %d bàn cà phê, bàn nhậu, xe đẩy; trưa %d" % [evening, noon])
	check(l.stalls.all(func(s: Array) -> bool: return not l.is_road(Vector2i(s[1] / 16))), "hàng quán vỉa hè không tràn xuống lòng đường")
	var rare := 0
	for k in 10000:
		rare += int(Traffic.pick_car(false) == "supercar")
	check(rare > 150 and rare < 450, "siêu xe hiếm gặp (%d trên 10.000 ô tô)" % rare)
	# tỉ lệ đo trên example/map.png: Nhà thờ - Nhà hát xa hơn Nhà thờ - Dinh khoảng 1,12 lần
	var spot := {}
	for b in l.buildings:
		spot[b.sprite] = Vector2(b.tiles.position) + Vector2(b.tiles.size) / 2
	var ratio: float = spot.cathedral.distance_to(spot.opera) / spot.cathedral.distance_to(spot.palace)
	print("       Nhà thờ cách Nhà hát %d ô, cách Dinh %d ô, cách chợ %d ô" % [spot.cathedral.distance_to(spot.opera), spot.cathedral.distance_to(spot.palace), spot.cathedral.distance_to(spot.market)])
	check(absf(ratio - 1.12) < 0.12, "khoảng cách các công trình đúng tỉ lệ (%.2f)" % ratio)


func _order(type: String, slots := 1) -> Dictionary:
	var o := Orders._generate(type)
	o.slots = slots
	o.cod = 0
	o.leave = false
	Orders.board.append(o)
	return o


## Chờ cho hết bước "wait" hoặc "call".
func _wait_for(o: Dictionary) -> void:
	for i in 60:
		if o.stage in ["wait", "call"]:
			Game.advance(1)


func _test_orders() -> void:
	Game.new_game()
	Orders.set_online(false)  # chỉ dùng các đơn do test tạo ra
	# Đồ ăn: đọc mã -> chờ quán làm -> nhận món -> gọi khách -> giao tận tay
	var o := _order("food")
	check(Orders.accept(o.id) and Orders.active.size() == 1 and o.stage == "go", "nhận đơn")
	check(not Orders.step(o.dest), "chưa lấy hàng thì không giao được")
	var due: float = o.deadline
	check(Orders.step(o.shop) and o.stage == "wait" and not o.picked and o.deadline > due, "đồ ăn: đọc mã đơn, quán chưa làm xong thì chờ, app cộng giờ")
	check(not Orders.step(o.shop) and Orders.at_building(o.shop).is_empty(), "đồ ăn: món chưa xong thì chưa lấy được")
	_wait_for(o)
	check(o.stage == "ready" and Orders.step(o.shop) and o.picked, "đồ ăn: món xong, xác nhận đã lấy")
	check(Orders.step(o.dest) and o.stage == "call" and Orders.active.size() == 1, "đồ ăn: tới nơi thì gọi khách")
	_wait_for(o)
	var money := Game.money
	check(o.stage == "meet" and Orders.step(o.dest) and Game.money >= money + o.pay and Game.delivered == 1 and Game.reputation > 4 and Game.regulars[o.dest] == 1, "đồ ăn: giao tận tay, đúng hẹn nhận đủ tiền")
	o = _order("drink")
	o.leave = true
	Orders.accept(o.id)
	o.stage = "ready"
	Orders.step(o.shop)
	check(Orders.step(o.dest) and Orders.active.is_empty() and Game.delivered == 2, "đồ ăn: khách dặn treo ở cổng thì giao liền")

	# Giao hàng: kiểm tra kiện -> gọi người nhận -> thu hộ COD
	var asked: Array = []
	var note := func(k: Dictionary) -> void: asked.append(k)
	Orders.ask.connect(note)
	o = _order("goods")
	o.cod = 250_000
	Orders.accept(o.id)
	check(Orders.step(o.shop) and asked.size() == 1 and not o.picked, "giao hàng: phải kiểm tra thông tin kiện trước")
	Orders.confirm(o)
	Orders.step(o.dest)
	_wait_for(o)
	money = Game.money
	check(o.picked and Orders.step(o.dest) and asked.size() == 2 and Game.money == money, "giao hàng: gọi người nhận, rồi phải xác nhận thu COD")
	Orders.confirm(o)
	check(Orders.active.is_empty() and Game.money >= money + o.pay and Game.money < money + o.pay + 100_000, "giao hàng: tiền COD nộp về người gửi, chỉ nhận tiền công")

	# Chở khách
	o = _order("ride", 2)
	var other := _order("ride", 2)
	check(o.shop != o.dest and o.tiles > 25 and Orders.accept(o.id) and not Orders.accept(other.id), "chở khách: mỗi lần một khách")
	Orders.step(o.shop)
	_wait_for(o)
	check(o.stage == "ready" and not Orders.step(o.shop) and not o.picked, "chở khách: phải ngồi trên xe mới đón được")
	Game.riding = "bike"
	check(Orders.step(o.shop) and Orders.passenger() == o, "chở khách: khách lên xe")
	var parcel := _order("goods")
	Orders.accept(parcel.id)
	Orders.step(parcel.shop)
	check(asked.size() == 2 and not parcel.picked, "đang chở khách thì không ghé lấy hàng")
	Orders.jolt()
	check(Orders.stars_for(o) == 4, "chạy ẩu làm khách sợ thì mất sao")
	money = Game.money
	check(Orders.step(o.dest) and Orders.passenger().is_empty() and Game.money >= money + o.pay and Orders.today().trips == {"food": 2, "send": 1, "ride": 1}, "chở khách: tới nơi, doanh thu ghi đủ ba dịch vụ")
	Orders.active.clear()
	Orders.ask.disconnect(note)

	o = _order("food")
	Orders.accept(o.id)
	o.stage = "ready"
	Orders.step(o.shop)
	o.leave = true
	Game.minutes = o.deadline + 1
	money = Game.money
	var was := Game.reputation
	Orders.step(o.dest)
	check(Game.money > money and Game.money < money + o.pay and Game.reputation < was, "giao trễ vẫn có tiền nhưng ít hơn")
	check(not Orders.accept(_order("goods", 5).id), "từ chối đơn quá khổ so với xe đang có")
	for i in 4:
		Orders.accept(_order("food").id)
	for a in Orders.active:
		a.stage = "ready"
	for a in Orders.active:
		Orders.step(a.shop)
	check(Orders.load_used() == 3 and Orders.active.size() == 4, "xe đạp chỉ chở 3 chỗ, đơn thứ 4 phải chờ")
	Orders.set_online(false)
	Game.advance(600)
	check(Orders.board.is_empty(), "tắt app thì không có đơn mới")
	Orders.set_online(true)
	Orders.toggle_service("food")
	Orders.toggle_service("send")
	for i in 300:
		Game.advance(1)
	check(Orders.board.size() > 0 and Orders.board.size() <= Orders.MAX_BOARD and Orders.board.all(func(k: Dictionary) -> bool: return k.type == "ride"), "chỉ bật chở khách thì chỉ có khách đặt xe")
	var first: int = Orders.board[0].id
	Orders.decline(first)
	check(not Orders.board.any(func(k: Dictionary) -> bool: return k.id == first), "từ chối đơn")
	Orders.toggle_service("food")
	Orders.toggle_service("send")
	Game.add_xp(1000)
	var kinds := {}
	for i in 300:
		kinds[Orders._generate().type] = true
	check(kinds.size() == 6, "cấp cao có đủ 6 loại đơn")


## Đường ngắn nhất tính độc lập với Gps.route: lan dần từ hai đầu đoạn đường gần a (Bellman-Ford).
func _shortest(a: Vector2, b: Vector2) -> float:
	var l := Game.layout
	var ends: Array = []
	for p: Vector2 in [a, b]:
		var best := [INF]
		for n: Vector2i in l.exits:
			for d: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				if d in l.exits[n]:
					var q := p.clamp(l.crossing(n), l.crossing(n + d))
					if q.distance_to(p) < best[0]:
						best = [q.distance_to(p), q, n, n + d]
		ends.append(best)
	var from: Array = ends[0]
	var to: Array = ends[1]
	var dist := {}
	for n: Vector2i in l.exits:
		dist[n] = INF
	for n: Vector2i in [from[2], from[3]]:
		dist[n] = l.crossing(n).distance_to(from[1])
	for round_ in 40:
		for n: Vector2i in l.exits:
			for d: Vector2i in l.exits[n]:
				dist[n] = minf(dist[n], dist[n + d] + l.crossing(n).distance_to(l.crossing(n + d)))
	var best_way := INF
	if from[2] == to[2] and from[3] == to[3]:
		best_way = (from[1] as Vector2).distance_to(to[1])
	for n: Vector2i in [to[2], to[3]]:
		best_way = minf(best_way, dist[n] + l.crossing(n).distance_to(to[1]))
	return best_way + from[0] + to[0]


func _test_gps() -> void:
	var l := Game.layout
	var off := 0
	var detour := 0
	for i in 200:
		var a: Vector2 = l.buildings.pick_random().door
		var b: Vector2 = l.buildings.pick_random().door
		var path := Gps.route(a, b)
		if path[0] != a or path[-1] != b:
			off += 1
		for k in range(1, path.size() - 2):
			for j in 9:  # đoạn giữa phải nằm trên đường, và chỉ đi ngang hoặc dọc
				if not l.is_road(Vector2i(path[k].lerp(path[k + 1], j / 8.0) / 16)):
					off += 1
		if Gps.length(path) > _shortest(a, b) + 1.0:
			detour += 1
	check(off == 0, "GPS luôn đi trên đường phố (%d)" % off)
	check(detour == 0, "GPS không dẫn đi vòng (%d)" % detour)
	var c := l.crossing(Vector2i(4, 5))
	var words := Gps.say(PackedVector2Array([c - Vector2(160, 20), c - Vector2(160, 0), c, l.crossing(Vector2i(4, 6)), l.crossing(Vector2i(4, 6)) + Vector2(50, 0)]), Vector2.RIGHT)
	check(words.contains("100 m nữa rẽ phải vào Nguyễn Du"), "GPS đọc đúng ngã rẽ: " + words)


func _test_vehicles_and_time() -> void:
	Game.new_game()
	check(not Game.buy_vehicle("car", Vector2.ZERO), "không đủ tiền thì không mua được xe")
	Game.money = 2_000_000
	check(Game.buy_vehicle("motorbike", Vector2(50, 50)) and Game.money == 800_000, "mua xe máy")
	check(not Game.buy_vehicle("motorbike", Vector2.ZERO), "không mua trùng xe")
	Game.vehicles.motorbike.fuel = 50.0
	check(Game.refuel_price("motorbike") == 20_000, "giá đổ xăng")
	Game.minutes = 23 * 60
	Game.energy = 5
	Game.sleep()
	check(Game.day() == 2 and Game.clock() == "06:00" and Game.energy == 100, "ngủ qua đêm")
	Game.minutes = Game.DAY + 60
	Game.sleep()
	check(Game.day() == 2 and Game.clock() == "06:00", "ngủ lúc 1 giờ sáng thì dậy cùng ngày")
	check(Game.vnd(1234567) == "1.234.567đ" and Game.vnd(500) == "500đ", "định dạng tiền")


func _test_shop() -> void:
	Game.new_game()
	var l := Game.layout
	check(Wardrobe.ITEMS.keys().all(func(k: String) -> bool: return Wardrobe.PARTS.has(Wardrobe.ITEMS[k].part)) and l.buildings.filter(Wardrobe.sells_at).size() >= 2, "có tiệm quần áo và %d món đồ" % Wardrobe.ITEMS.size())
	Game.wear("shirt_do")
	check(Game.outfit.shirt == "shirt_giaole", "chưa mua thì không mặc được")
	check(Game.buy_clothes("shirt_do") and Game.money == 110_000 and not Game.buy_clothes("shirt_do") and not Game.buy_clothes("shirt_jean") and Game.money == 110_000, "mua áo: trừ đúng tiền, không mua trùng, thiếu tiền thì thôi")
	Game.wear("shirt_do")
	check(Game.outfit.shirt == "shirt_do" and Game.outfit.pants == "pants_giaole", "mặc áo mới, quần giữ nguyên")
	# mua xe ở bất cứ đâu: xe phải đậu trên vỉa hè, không đè nhà, không đè xe khác, không quá xa
	var bad := 0
	var far := 0.0
	for b in l.buildings:
		var one := l.parking_spot(b.door, [])
		var two := l.parking_spot(b.door, [{pos = one}])
		for p: Vector2 in [one, two]:
			for x: float in [-21.0, 0.0, 21.0]:
				bad += int(l.is_road(Vector2i((p + Vector2(x, 0)) / 16)) or l.is_solid(Vector2i((p + Vector2(x, 0)) / 16)))
			far = maxf(far, p.distance_to(b.door))
		bad += int(one.distance_to(two) < 44.0)
	check(bad == 0 and far < 560.0, "xe mới luôn có chỗ đậu trên vỉa hè (%d lỗi, xa nhất %d)" % [bad, far])
	Game.money = 700_000
	Game.buy_vehicle("escooter", l.parking_spot(Game.player_pos, Game.vehicles.values()), 6)
	check(Game.vehicles.escooter.paint == 6 and Game.last_vehicle == "escooter" and Game.where_is("escooter").begins_with("Đang đậu: "), "mua xe đúng màu đã chọn: " + Game.where_is("escooter"))


func _test_save() -> void:
	Game.new_game()
	var o := _order("food")
	Orders.accept(o.id)
	o.stage = "ready"
	Orders.step(o.shop)
	Game.money = 777_000
	Game.vehicles.bike.paint = 4
	Game.wardrobe.append("hat_la")
	Game.wear("hat_la")
	check(Game.save_game(), "lưu game")
	Game.new_game()
	check(Game.load_game() and Game.money == 777_000 and Game.vehicles.bike.paint == 4 and Game.outfit.hat == "hat_la" and "hat_la" in Game.wardrobe and Orders.active.size() == 1 and Orders.active[0].picked, "tải lại đúng trạng thái")
	# đơn lưu từ trước khi có các bước mới
	var old: Dictionary = FileAccess.open(Game.save_path, FileAccess.READ).get_var()
	var lean: Dictionary = old.orders.active[0]
	for k: String in lean.keys():
		if not k in ["id", "type", "item", "shop", "dest", "slots", "tiles", "pay", "expires", "deadline", "limit", "picked"]:
			lean.erase(k)
	for k: String in ["services", "income", "focus"]:
		old.orders.erase(k)
	Orders.from_save(old.orders)
	o = Orders.active[0]
	check(o.stage == "carry" and Orders.step(o.dest) and o.stage == "call" and Orders.today().trips.is_empty(), "đơn trong file lưu cũ vẫn giao tiếp được")
	# file lưu của bản đồ cũ (phiên bản 2)
	old.version = 2
	old.player_pos = Vector2(5, 5)
	old.riding = "bike"
	old.erase("wardrobe")  # bản cũ chưa có quần áo
	old.erase("outfit")
	var f := FileAccess.open(Game.save_path, FileAccess.WRITE)
	f.store_var(old)
	f.close()
	check(Game.load_game() and Game.money == 777_000 and Game.outfit == Wardrobe.DEFAULT and Game.riding == "" and Game.player_pos == Game.layout.home.door and Orders.active.is_empty() and Game.vehicles.bike.pos.distance_to(Game.player_pos) < 30, "file lưu bản đồ cũ được chuyển sang bản đồ mới")
	f = FileAccess.open(Game.save_path, FileAccess.WRITE)
	f.store_string("file hỏng lung tung")
	f.close()
	check(not Game.load_game() and Game.money == 777_000, "file lưu hỏng bị từ chối an toàn")


func _test_world() -> void:
	var p := _world.player
	var wrong_zoom := 0
	var start := p.global_position
	await _hold(["down", "left"], 30)
	var walked := p.global_position.distance_to(start)
	check(walked > 10, "đi bộ được")
	p.global_position = Game.vehicles.bike.pos
	await _frames(2)
	p.toggle_mount()
	check(Game.riding == "bike", "lên xe đạp")
	await _hold(["up"], 60)
	check(p.velocity.length() > Game.WALK_SPEED, "xe đạp nhanh hơn đi bộ")
	p.toggle_mount()
	check(Game.riding == "" and Game.vehicles.bike.pos.distance_to(p.global_position) < 1, "xe đậu ở chỗ xuống xe")
	p.global_position = Game.layout.home.door
	await _hold(["up", "right"], 60)
	check(p.global_position.y > Game.layout.home.tiles.end.y * 16, "không đi xuyên tường")
	# chạy xe: W theo đầu xe, thả lái thì xe tự song song với đường
	p.global_position = Game.vehicles.bike.pos
	p.toggle_mount()
	p.global_position = Game.layout.crossing(Vector2i(1, 1)) + Vector2(60, 16)
	p.facing = Vector2.RIGHT.rotated(0.3)
	await _hold(["up"], 60)
	check(absf(p.facing.angle()) < 0.01 and p.velocity.x > 60 and Game.layout.is_road(Vector2i(p.global_position / 16)), "đầu xe hơi lệch thì tự thẳng lại theo đường")
	var flips := 0
	var free := Game.layout.crossing(Vector2i(4, 5))
	for k in 16:
		p.global_position = free
		p.velocity = Vector2.ZERO
		p.facing = Vector2.from_angle(k * TAU / 16)
		var nose := p.facing
		await _hold(["up"], 12)
		flips += int(p.facing.dot(nose) < 0.8 or (p.global_position - free).dot(nose) < 3.0)
	check(flips == 0, "đầu xe hướng nào bấm W cũng đi tới, không quay đầu (%d)" % flips)
	var swung: Array[float] = []
	for key: String in ["left", "right"]:
		p.global_position = free
		p.velocity = Vector2(100, 0)
		p.facing = Vector2.RIGHT
		await _hold(["up", key], 24)
		swung.append(p.facing.angle())
	check(swung[0] < -0.8 and swung[1] > 0.8, "A quẹo trái, D quẹo phải (%.1f, %.1f)" % swung)
	p.global_position = free
	p.velocity = Vector2(100, 0)
	p.facing = Vector2.RIGHT
	await _hold(["down"], 10)
	var slowed := p.velocity.x
	await _hold(["down"], 60)
	check(slowed < 60.0 and p.velocity.x < -30.0 and p.facing == Vector2.RIGHT, "S thắng lại rồi lùi, đầu xe giữ nguyên")
	p.facing = Vector2.DOWN
	await _frames(2)
	p.toggle_mount()
	p.toggle_mount()
	check(p.facing.dot(Vector2.DOWN) > 0.99, "xuống xe rồi lên lại, đầu xe vẫn hướng cũ")
	p.toggle_mount()
	for turn: Array in [[MOUSE_BUTTON_WHEEL_DOWN, 1.0], [MOUSE_BUTTON_WHEEL_UP, 4.0]]:
		for i in 6:
			var ev := InputEventMouseButton.new()
			ev.button_index = turn[0]
			ev.pressed = true
			ev.position = Vector2(640, 300)
			get_viewport().push_input(ev)
		wrong_zoom += int(Game.view_zoom != turn[1])
	await _frames(60)
	check(wrong_zoom == 0 and _world.cam.zoom.x == 4.0, "lăn chuột zoom được và dừng ở hai đầu")
	Game.view_zoom = 2.0
	# người chơi vượt đèn đỏ thì bị nhắc
	var lit := Vector2i(6, 5)
	p.global_position = Game.vehicles.bike.pos
	p.toggle_mount()
	while Signals.state(lit, Vector2i.RIGHT) != Signals.RED or Signals.left(lit, Vector2i.RIGHT) < 8:
		Signals.time += 0.5
	p.global_position = Game.layout.crossing(lit) + Vector2(-180, 16)
	p.facing = Vector2.RIGHT
	var rep := Game.reputation
	await _hold(["up"], 100)
	check(_world.traffic.ran_red == 1 and Game.reputation < rep, "vượt đèn đỏ bị nhắc và giảm uy tín")
	p.toggle_mount()
	# lỗ nhìn xuyên nhà chỉ mở khi người chơi bị che: ngoài đường lớn thì không, sau dãy nhà thì có
	var open_road := 0
	for n: Vector2i in Game.layout.exits:
		open_road += int(_world.is_covered(Iso.at(Game.layout.crossing(n))))
	var behind := 0
	var deep := 0
	for b in Game.layout.buildings:
		if b.sprite.begins_with("nha_") and int(b.sprite.split("_")[2]) >= 2:  # sát lưng nhà từ hai tầng trở lên
			deep += 1
			behind += int(_world.is_covered(Iso.at(Vector2(b.tiles.position * 16) + Vector2(b.tiles.size.x * 8, -8))))
	check(open_road <= 6, "giữa ngã tư thoáng thì không mở lỗ nhìn (chỉ %d trên %d chỗ có tán cây, cao ốc che thật)" % [open_road, Game.layout.exits.size()])
	check(deep > 50 and behind == deep, "đứng sau nhà thì luôn mở lỗ nhìn (%d trên %d)" % [behind, deep])
	p.global_position = Game.layout.crossing(lit)
	await _frames(60)
	var clear := _world._hidden
	p.global_position = Game.layout.home.door
	await _frames(30)
	check(clear == 0.0 and _world._hidden == 1.0, "vào hẻm thì mở, ra đường thì đóng")
	# cửa hàng: bấm B mở, chọn xe, mua, đóng; quần áo hiện trên người lẫn trên xe
	var hud := _world.hud
	Game.money = 2_000_000
	await _key(KEY_B)
	check(hud._shop_panel.visible and Game.modal and hud.shop.tab == "vehicle", "bấm B mở shop")
	hud.shop.select("motorbike")
	hud.shop._pick_paint(3)
	hud.shop.buy()
	check(Game.vehicles.motorbike.paint == 3 and Game.money == 800_000 and hud.shop._buy.disabled, "mua xe trong shop")
	hud.shop.show_tab("clothes")
	hud.shop.select("shirt_hoa")
	check(Game.outfit.shirt == "shirt_giaole" and hud.shop.trying().shirt == "shirt_hoa", "thử áo chưa tính là mặc")
	hud.shop.buy()
	check(Game.outfit.shirt == "shirt_hoa" and Wardrobe.mine().get_shader_parameter("shirt_kind") == 3 and p._person._wear.texture.get_size() == p._person._sprite.texture.get_size(), "mua áo xong mặc luôn lên người")
	await _key(KEY_ESCAPE)
	p.global_position = Game.vehicles.motorbike.pos
	p.toggle_mount()
	await _frames(2)
	check(not Game.modal and Game.riding == "motorbike" and p._vehicle._wear.visible and p._vehicle._wear.region_rect == p._vehicle._strips[0].region_rect, "đóng shop, lên xe mới vẫn mặc áo đó")
	p.toggle_mount()
	Game.vehicles.erase("motorbike")
	Game.last_vehicle = "bike"
	p.global_position = Game.vehicles.bike.pos
	_world._parked.motorbike.hide()
	_world.traffic._left_parked.motorbike.pos = Vector2(-9999, -9999)
	# tông vào đuôi xe khác thì bị chặn lại, không xuyên qua
	var t := _world.traffic
	for a in t.agents:
		t._retire(a)
	t.set_physics_process(false)
	var wall := t.agents[3]
	t._dress(wall)
	wall.active = true
	wall.pos = Game.layout.crossing(lit) + Vector2(300, 34)
	wall.fwd = Vector2.RIGHT
	p.toggle_mount()
	p.global_position = wall.pos - Vector2(120, 0)
	p.facing = Vector2.RIGHT
	await _hold(["up"], 150)
	check(t.bumps > 0 and p.global_position.x < wall.pos.x - wall.hl, "tông vào đuôi xe buýt thì bị chặn lại")
	p.global_position = wall.pos - Vector2(120, -10)
	await _hold(["up", "right"], 1)
	check(not t.hull.hits(t.hull.pos, t.hull.fwd, wall), "không bị kẹt trong xe khác")
	p.toggle_mount()
	t.set_physics_process(true)
	# bấm bản đồ nhỏ ở góc phải thì mở bản đồ lớn, bấm M hay nút Đóng thì đóng
	await _click(get_viewport().get_visible_rect().size * Vector2(1, 0) + Vector2(-140, 80))
	check(_world.hud._map_panel.visible and Game.modal, "bấm chuột mở bản đồ lớn")
	await _key(KEY_M)
	check(not _world.hud._map_panel.visible and not Game.modal, "bấm M đóng bản đồ lớn")
	await _test_pin()
	# cửa của mọi công trình phải nhận đúng công trình đó
	var wrong := 0
	for b in Game.layout.buildings:
		p.global_position = b.door
		if p.nearby_building() != b:
			wrong += 1
	check(Npcs.LIST.all(func(n: Dictionary) -> bool: return not Game.layout.is_solid(Vector2i(Npcs.position_of(n) / 16))), "NPC không đứng trong tường")
	# mua hàng rong
	var seller: Dictionary = Npcs.wandering[0]
	Game.minutes = 10 * 60
	p.global_position = Npcs.position_of(seller)
	await _frames(3)
	check(Npcs.near(p.global_position, 26).has("sells"), "gặp người bán hàng rong đang đi trên phố")
	Game.money = 50_000
	Game.energy = 40
	var menu: Dictionary = _world.hud._talk_menu(seller)
	menu.options[1][2].call()
	check(Game.money == 50_000 - seller.sells[1] and Game.energy > 40, "mua hàng rong thì tốn tiền và lại sức")
	_world.hud.open_talk(Npcs.LIST[1])
	await _frames(1)
	_world.hud.close_menu()
	check(wrong == 0, "đứng trước cửa nào nhận đúng nhà đó")
	await _test_trip(p)
	for kind: String in ["home", "food", "drink", "garage", "station", "goods", "resident"]:
		_world.hud.open_building(Game.layout.of_kind([kind])[0])
		await _frames(1)
		_world.hud.close_menu()


## Một cuốc xe thật trong thành phố: thông báo, khách ra cửa, lên xe, xuống xe.
func _test_trip(p: Player) -> void:
	var hud := _world.hud
	Game.minutes = 10 * 60
	Orders.board.clear()
	Orders.active.clear()
	hud.phone.hide()
	hud.offer.hide()
	Orders.set_online(false)  # không để đơn khác chen vào
	var o := _order("ride", 2)
	Orders.arrived.emit(o)
	await _frames(12)
	check(hud.offer.visible and hud.offer.size.y < 260 and absf(hud.offer.get_global_rect().end.y - hud._phone_button.get_global_rect().position.y) < 30, "có khách đặt xe thì hiện thông báo")
	var key := InputEventAction.new()
	key.action = "accept"
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(3)
	check(not hud.offer.visible and Orders.active.size() == 1, "bấm Y là nhận chuyến")
	if Game.riding == "":
		p.global_position = Game.vehicles.bike.pos
		p.toggle_mount()
	p.global_position = Orders.stop_of(o).door
	await _frames(3)
	check(p.hint().contains("điểm đón") and hud._trip.visible, "tới điểm đón thì có nút báo đã tới")
	p.interact()
	_wait_for(o)
	await _frames(20)
	var man: Crowd.Walker = _world.clients._here.get(o.id)
	check(man != null and man.on and man.pos.distance_to(p.global_position) < 40 and not Crowd._touches(_world.crowd.hull, man.pos, Crowd.BODY), "khách ra đứng chờ, không trùng lên xe")
	p.interact()
	await _frames(3)
	check(p._vehicle._sheet.contains("khach") and _world.clients._here.is_empty(), "khách ngồi sau xe")
	p.toggle_mount()
	check(Game.riding != "", "đang chở khách thì không bỏ xe xuống được")
	p.global_position = Orders.stop_of(o).door
	await _frames(3)
	p.interact()
	await _frames(10)
	check(Orders.active.is_empty() and not p._vehicle._sheet.contains("khach") and _world.clients._leaving.size() == 1, "tới nơi khách xuống xe, cảm ơn")
	await _frames(240)
	check(_world.clients._leaving.is_empty(), "khách đi vào nhà")
	# giao hàng có COD phải qua hai bảng xác nhận
	o = _order("goods")
	o.cod = 180_000
	Orders.accept(o.id)
	for at: int in [o.shop, o.dest, o.dest]:
		p.global_position = Game.layout.buildings[at].door
		await _frames(2)
		p.interact()
		if Game.modal:
			hud._choose((hud._menu_builder.call() as Dictionary).options[0][2])
		_wait_for(o)
	check(Orders.active.is_empty() and not Game.modal, "giao hàng COD qua bảng xác nhận")
	p.toggle_mount()
	Orders.set_online(true)


func _test_traffic() -> void:
	var t := _world.traffic
	Game.minutes = 8 * 60
	var spot := Game.layout.crossing(Vector2i(6, 5)) + Vector2(180, 16)  # đứng giữa làn, trên đường Pasteur
	_world.player.global_position = spot
	var off := 0
	var overlap := 0
	var moved := 0.0
	var jumped := 0
	var last := {}
	var no_reason := 0  # đứng ở vạch của chỗ không có đèn
	var crashes := 0
	var leaned := {}
	var turned := 0
	var boarded := 0
	var stuck := 0.0
	for i in 1800:
		await get_tree().physics_frame
		for a in t.agents:
			if a.active:
				var d := (Game.layout.crossing(a.target) - a.pos).dot(Vector2(a.dir))
				var key := [a.target, a.dir]
				d -= a.hl
				if a.speed < 2 and a.arc < 0 and d < 90 and d > 60 and not a.target in Game.layout.signals and a.free > 20:
					no_reason += 1
				if last.get(a, [null, 0.0])[0] == key and last[a][1] > 66.0 and d <= 66.0 and Signals.state(a.target, a.dir) == Signals.RED:
					jumped += 1
				last[a] = [key, d]
				moved += a.speed / 60.0
				if not a.parked and not Game.layout.is_road(Vector2i(a.pos / 16)):
					off += 1
				if a.hits(a.pos, a.fwd, t.hull):
					overlap += 1
				if a.arc > 0.3 and a.arc < 0.7 and not a.is_car and a.speed > 12:
					turned += 1
					if a.view._shown_row == (1 if a.side < 0 else 2):
						leaned[a.side] = true
				if a.dwell > 0:
					boarded += 1
				stuck = maxf(stuck, a.wait)
		if i % 5 == 0:
			crashes += _crashes(t)
	var on := t.agents.filter(func(a: Traffic.Agent) -> bool: return a.active)
	print("       %d xe, tốc độ trung bình %d px/s, chạm người chơi %d lượt" % [on.size(), int(moved / 1800 / maxi(on.size(), 1) * 60), overlap])
	print("       ôm cua %d lượt, xe buýt đón khách %d khung hình, chờ lâu nhất %d giây" % [turned, boarded, stuck])
	check(no_reason == 0, "không xe nào dừng ở chỗ không có đèn (%d)" % no_reason)
	check(t.jams <= 4, "không kẹt cứng ở giao lộ (gỡ kẹt %d lần)" % t.jams)
	check(crashes == 0, "không xe nào đè lên xe nào (%d lần)" % crashes)
	check(leaned.size() == 2, "xe máy nghiêng trái khi rẽ trái, nghiêng phải khi rẽ phải")
	check(on.filter(func(a: Traffic.Agent) -> bool: return a.is_bus).size() >= 3, "có xe buýt trên đường")
	check(off == 0, "xe cộ luôn ở trên mặt đường")
	check(on.size() > 50, "giờ cao điểm đường đông")
	check(jumped == 0, "xe cộ dừng đèn đỏ (vượt %d lượt)" % jumped)
	check(overlap == 0, "xe không cán qua người chơi đứng yên")
	check(on.all(func(a: Traffic.Agent) -> bool: return a.arc >= 0 or (a.pos - Game.layout.crossing(a.target)).dot(Traffic._right(a.dir)) > 0), "xe chạy đúng bên phải")
	# xe buýt ghé trạm: đứng gần một trạm và đợi
	var visited := 0
	Game.minutes = 10 * 60
	var around := func(k: Dictionary) -> int: return Game.layout.stops.filter(func(o: Dictionary) -> bool: return o.at.distance_to(k.at) < 520).size()
	var busy: Dictionary = Game.layout.stops[0]
	for k in Game.layout.stops:
		if around.call(k) > around.call(busy):
			busy = k
	_world.player.global_position = busy.at + Traffic._right(busy.dir) * 28
	for i in 5400:
		await get_tree().physics_frame
		if i % 10 == 0:
			crashes += _crashes(t)
			visited = maxi(visited, t.agents.filter(func(a: Traffic.Agent) -> bool: return a.active and a.dwell > 0).size())
	check(visited > 0, "xe buýt dừng đón khách ở trạm")
	check(crashes == 0, "thêm 90 giây vẫn không xe nào đè nhau (%d lần)" % crashes)
	Game.minutes = 26 * 60
	await _frames(2400)
	var late := t.agents.filter(func(a: Traffic.Agent) -> bool: return a.active).size()
	check(late < 30, "khuya đường vắng (%d xe)" % late)


## Người đi bộ và khách du lịch: không ai đè lên ai, không ai đi xuyên đồ vật, và phải thật sự đi lại.
func _click(at: Vector2) -> void:
	for down: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = at
		ev.global_position = at
		get_viewport().push_input(ev, true)
		await _frames(2)


func _big_map() -> CityMap:
	return _world.hud._map_panel.find_children("*", "CityMap", true, false)[0]


## Bấm địa điểm trên bản đồ lớn thì GPS dẫn tới đó.
func _test_pin() -> void:
	var hud := _world.hud
	var p := _world.player
	var l := Game.layout
	Orders.active.clear()
	p.global_position = l.home.door
	await _frames(3)
	hud.toggle_map()
	await _frames(3)
	var map := _big_map()
	var market: CityLayout.Building = l.buildings.filter(func(b: CityLayout.Building) -> bool: return b.sprite == "market")[0]
	await _click(map.global_position + map._to_map(Vector2(market.tiles.get_center()) * 16))
	check(Gps.pin.get("name") == "Chợ Bến Thành" and hud._map_panel.visible and Gps.current()[-1] == market.door, "bấm chợ Bến Thành thì hiện đường tới chợ")
	# mọi quán có số, bấm trên bản đồ hay ở chú thích đều ra đúng quán đó
	var wrong := 0
	var listed := CityMap._listed()
	for i in listed.size():
		wrong += int(map.spot_at(map._legend_at(i, listed.size()) + Vector2(20, -3)).get("name") != listed[i].name)
		var at := map._to_map(Vector2(listed[i].tiles.position * 16) + Vector2(listed[i].tiles.size) * 8)
		if not Game.vehicles.values().any(func(v: Dictionary) -> bool: return map._to_map(v.pos).distance_to(at) < 12.0):
			wrong += int(map.spot_at(at).get("name") != listed[i].name)
	check(wrong == 0, "bấm số hay bấm tên đều chọn đúng quán (%d sai trên %d)" % [wrong, listed.size()])
	await _click(map.global_position + map._to_map(l.crossing(Vector2i(2, 5)) + Vector2(110, 0)))
	check(Gps.pin.name == "đường Pasteur", "bấm giữa đường cũng được: " + Gps.pin.name)
	await _click(map.global_position + map._to_map(l.crossing(Vector2i(2, 5)) + Vector2(110, 0)))
	check(Gps.pin.is_empty() and Gps.current().is_empty(), "bấm lại thì hủy dẫn đường")
	Gps.pin = {name = "thử", pos = l.home.door + Vector2(300, 0)}
	hud.toggle_map()
	await _frames(3)
	var led := Gps.current().size() > 1 and hud._trip.visible
	p.global_position = l.home.door + Vector2(280, 0)
	await _frames(3)
	check(led and Gps.pin.is_empty(), "tới nơi thì GPS tự tắt")


func _test_crowd() -> void:
	var strayed := 0.0
	var pets := {}
	var c := _world.crowd
	var l := Game.layout
	var overlaps := 0
	var inside := 0
	var frozen := 0
	var seen := 0
	var least := 999
	for spot: Array in [["cathedral", 10.0, 30], ["market", 20.0, 30], ["palace", 9.0, 0], ["post_office", 16.0, 25], ["opera", 17.0, 0], ["shop_oc", 19.5, 0]]:
		Game.minutes = spot[1] * 60
		_world.player.global_position = l.buildings.filter(func(b: CityLayout.Building) -> bool: return b.sprite == spot[0])[0].door + Vector2(spot[2], 12)
		await _frames(5)
		var was := {}
		for a in c.walkers:
			if a.on:
				was[a] = a.pos
		var tourists := was.keys().filter(func(a: Crowd.Walker) -> bool: return a.party != null and a.pos.distance_to(Game.player_pos) < 230.0).size()
		if spot[0] in ["cathedral", "market", "post_office", "palace"]:
			least = mini(least, tourists)
		var far := {}
		for i in 900:
			await get_tree().physics_frame
			if i % 15 == 0:
				var on := c.walkers.filter(func(a: Crowd.Walker) -> bool: return a.on)
				for k in on.size():
					if was.has(on[k]):
						far[on[k]] = maxf(far.get(on[k], 0.0), on[k].pos.distance_to(was[on[k]]))
					if i >= 300 and c.solid_at(on[k].pos, Crowd.BODY - 0.5):  # vài giây đầu để người ta tránh quán vừa dọn ra
						inside += 1
					for m in range(k + 1, on.size()):
						overlaps += int(on[k].pos.distance_to(on[m].pos) < minf(on[k].r, Crowd.BODY) + minf(on[m].r, Crowd.BODY) - 0.2)
					if on[k].owner:
						pets[on[k]] = true
						strayed = maxf(strayed, on[k].pos.distance_to(on[k].owner.pos))
		for a: Crowd.Walker in was:
			if a.on and a.party == null and not a.scripted and a.pos.distance_to(Game.player_pos) > 60:
				seen += 1
				frozen += int(far.get(a, 0.0) < 12.0)
	check(pets.size() >= 5 and strayed < 45.0, "%d người dắt chó mèo, dây dài nhất %.0f" % [pets.size(), strayed])
	check(c.walkers.filter(func(w: Crowd.Walker) -> bool: return w.pet != "" and w.owner == null).size() > 8, "có mèo hoang đi dạo")
	check(overlaps == 0, "không ai đi trùng lên ai (%d lần)" % overlaps)
	check(inside == 0, "không ai đi xuyên nhà, bàn ghế, cột đèn (%d lần)" % inside)
	check(seen > 15 and frozen <= seen * 0.05, "người đi bộ không bị kẹt (%d trên %d người)" % [frozen, seen])
	check(least >= 12, "địa danh nào cũng đông khách du lịch (ít nhất %d người)" % least)
	check(c.photos > 10, "khách chụp hình cho nhau (%d tấm)" % c.photos)
	# người chơi đi bộ thì va vào người ta, không xuyên qua; chạy xe tới thì người ta nhảy tránh
	var p := _world.player
	var a: Crowd.Walker = c.walkers.filter(func(w: Crowd.Walker) -> bool: return w.on and w.party != null and w.pos.distance_to(Game.player_pos) < 300)[0] if c.walkers.any(func(w: Crowd.Walker) -> bool: return w.on and w.party != null and w.pos.distance_to(Game.player_pos) < 300) else null
	if a == null:
		p.global_position = l.sights[0].area.get_center()
		Game.minutes = 10 * 60
		await _frames(5)
		a = c.walkers.filter(func(w: Crowd.Walker) -> bool: return w.on and w.party != null)[0]
	c.set_physics_process(false)
	p.global_position = a.pos + Vector2(-20, 0)
	a.near.clear()
	await _hold(["down", "right"], 1)
	var gap := 99.0
	Input.action_press("right")
	Input.action_press("down")
	for i in 60:
		await get_tree().physics_frame
		gap = minf(gap, p.global_position.distance_to(a.pos))
	Input.action_release("right")
	Input.action_release("down")
	check(gap > 5.5, "đi bộ thì va vào người ta chứ không đi xuyên qua (gần nhất %.1f)" % gap)
	c.set_physics_process(true)
	var ring: Crowd.Walker = c.walkers[0]
	p.global_position = Crowd.ring_point(ring.ring, ring.s + 60, 0)
	Game.minutes = 10 * 60
	await _frames(3)
	c._push(ring, Vector2.RIGHT)
	var before := ring.pos
	await _frames(12)
	check(ring.pos != before or ring.shove == Vector2.ZERO, "người đi bộ nhảy tránh khi có xe tới")
	var back := Crowd.ring_project(ring.ring, Crowd.ring_point(ring.ring, 77.0, 3.0))
	check(absf(back.x - 77.0) < 0.1 and absf(back.y - 3.0) < 0.1, "vị trí vỉa hè quy đổi hai chiều khớp nhau")


## Tổ CSGT: chạy tuần, tấp lên vỉa hè, xuống điều tiết, rồi đi tiếp.
func _test_police() -> void:
	var t := _world.traffic
	var z := _world.police
	Game.minutes = 8 * 60
	_world.player.global_position = Game.layout.crossing(Vector2i(6, 5)) + Vector2(56, 56)
	var states := {}
	var hit := 0
	var on_road := 0
	var crashes := 0
	var duty := 0.0
	var returned := false
	var together := 0
	for i in 9000:
		await get_tree().physics_frame
		for team in z.teams:
			var before: String = states.get(team, "")
			if before == "leave" and team.state == "patrol" and team.bike.active:
				returned = true
			states[team] = team.state
			states[team.state] = true
			if team.state == "direct":
				duty += 1 / 60.0
			if team.state in ["walk", "direct", "back"]:
				on_road += int(Game.layout.is_road(Vector2i((team.bike.pos + team.bike.fwd * 8) / 16)))
				for man in team.men:
					for a in t.agents:
						hit += int(a.active and not a.parked and Crowd._touches(a, man.pos, 1.2))
		if i % 10 == 0:
			crashes += _crashes(t)
			together = maxi(together, z.teams.filter(func(k: Police.Team) -> bool: return k.bike.active).size())
		if returned and duty > 60.0 and i > 3600:
			break
	print("       CSGT đứng gác %d giây, các trạng thái: %s" % [duty, ", ".join(states.keys().filter(func(k: Variant) -> bool: return k is String))])
	check(together >= 2, "có %d tổ CSGT đi tuần" % together)
	check(states.has("direct") and duty > 20.0, "CSGT xuống ngã tư điều tiết giao thông")
	check(on_road == 0, "xe CSGT đậu gọn trên vỉa hè (%d)" % on_road)
	check(hit == 0, "không xe nào đụng CSGT (%d lần)" % hit)
	check(returned, "gác xong thì lên xe chạy tuần tiếp")
	check(crashes == 0, "không xe nào đè nhau quanh chốt (%d lần)" % crashes)
	var node := Vector2i(6, 5)
	while Signals.state(node, Vector2i.RIGHT) != Signals.GREEN or Signals.left(node, Vector2i.RIGHT) < 5:
		Signals.time += 0.5
	Signals.skip(node)
	check(Signals.state(node, Vector2i.RIGHT) == Signals.YELLOW and Signals.state(node, Vector2i.DOWN) == Signals.RED, "CSGT cho chuyển đèn sớm vẫn qua đèn vàng")


func _crashes(t: Traffic) -> int:
	var on := t.agents.filter(func(a: Traffic.Agent) -> bool: return a.active)
	var n := 0
	for i in on.size():
		for j in range(i + 1, on.size()):
			n += int(on[i].hits(on[i].pos, on[i].fwd, on[j], -0.05))
	return n


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = down
		get_viewport().push_input(ev)
		await _frames(2)


func _hold(actions: Array, frames: int) -> void:
	for a: String in actions:
		Input.action_press(a)
	await _frames(frames)
	for a: String in actions:
		Input.action_release(a)


func _shot(dir: String, file: String, where: Vector2, at_hour: float) -> void:
	_world.player.global_position = where
	_world.player._update_view()
	Game.minutes = at_hour * 60
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, file])


func _shots(dir: String) -> void:
	var l := Game.layout
	var hud := _world.hud
	Game.new_game()
	Game.changed.emit()
	Game.vehicles_changed.emit()
	await _shot(dir, "1_home", l.home.door + Vector2(0, 14), 9)
	Orders.accept(Orders.board[1].id)
	hud.toggle_phone()
	await _shot(dir, "2_phone", l.of_kind(["food"])[0].door + Vector2(20, 10), 12)
	hud.toggle_phone()
	var garage := l.of_kind(["garage"])[0]
	Game.money = 9_000_000
	Game.add_vehicle("car", garage.door + Vector2(60, 34))
	Game.add_vehicle("escooter", garage.door + Vector2(-60, 34))
	Game.add_vehicle("motorbike", garage.door + Vector2(0, 40))
	_world.player.global_position = garage.door + Vector2(0, 40)
	_world.player.toggle_mount()
	await _shot(dir, "3_night", garage.door + Vector2(0, 40), 21)
	hud.open_building(garage)
	await _shot(dir, "4_garage", garage.door, 17.5)
	hud.close_menu()
	hud._map_panel.show()
	await _shot(dir, "5_map", garage.door, 13)
	hud._map_panel.hide()
	for shot: Array in [["6_market", 188, 168, 8], ["7_cathedral", 64, 36, 10], ["8_nguyenhue", 170, 62, 17.8], ["9_river", 270, 60, 7],
			["10_palace", 40, 171, 9], ["11_opera", 196, 33, 15], ["16_lawn", 38, 159, 10], ["17_lotus", 248, 84, 11], ["18_park", 43, 90, 9], ["19_leloi", 196, 110, 8]]:
		await _shot(dir, shot[0], Vector2(shot[1], shot[2]) * 16, shot[3])
	for z: Array in [["12_out_market", 188, 168], ["13_out_church", 66, 37], ["14_out_palace", 38, 164], ["15_out_opera", 196, 29]]:
		Game.view_zoom = 1.0
		await get_tree().create_timer(0.3).timeout
		await _shot(dir, z[0], Vector2(z[1], z[2]) * 16, 10)
	Game.view_zoom = 2.0
	await get_tree().create_timer(0.4).timeout
	await _shot(dir, "20_lights", l.crossing(Vector2i(7, 5)) + Vector2(-110, 30), 8)
	await _shot(dir, "21_lights_night", l.crossing(Vector2i(7, 5)) + Vector2(-110, 30), 20)
	Game.view_zoom = 1.0
	await get_tree().create_timer(0.6).timeout
	await _shot(dir, "22_bitexco", Vector2(262, 88) * 16, 10)
	await _shot(dir, "24_busstop", l.stops[0].at + Vector2(-30, -30), 9)
	await _shot(dir, "25_palace_gate", Vector2(37, 176) * 16, 9)
	Game.view_zoom = 2.0
	await get_tree().create_timer(0.6).timeout
	for k in 3:
		await _shot(dir, "26_stop%d" % k, l.stops[(k * 4 + 1) % l.stops.size()].at + Vector2(-40, -20), 9)
	for v: Array in [["30_night_f", "Ốc Đêm Cô Út", 19.5], ["31_nhau", "Quán Nhậu Năm Dảnh", 20.0], ["32_station", "Trạm Xăng Nguyễn Du", 9.0], ["33_nha_hang", "Nhà Hàng Sen Vàng", 18.6], ["34_vuon", "Cà Phê Sân Vườn", 10.0], ["35_kinh", "Cà Phê Kính Mây", 20.0], ["36_cho_dem", "Chợ Bến Thành", 20.0]]:
		var place: CityLayout.Building = l.buildings.filter(func(b: CityLayout.Building) -> bool: return b.name == v[1])[0]
		await _shot(dir, v[0], place.door + Vector2(4, 24), v[2])
	for v: Array in [["40_church", "cathedral", Vector2(70, 10), 10], ["41_post", "post_office", Vector2(20, 60), 9], ["42_market", "market", Vector2(60, 40), 8], ["43_palace", "palace", Vector2(20, 60), 9], ["44_opera", "opera", Vector2(10, 40), 17]]:
		var place: CityLayout.Building = l.buildings.filter(func(b: CityLayout.Building) -> bool: return b.sprite == v[1])[0]
		await _shot(dir, v[0], place.door + v[2], v[3])
		await get_tree().create_timer(3.0).timeout
		await _shot(dir, v[0], place.door + v[2], v[3])
	Game.view_zoom = 1.0
	await get_tree().create_timer(0.6).timeout
	await _shot(dir, "45_out_market", Vector2(196, 172) * 16, 8)
	await _shot(dir, "46_out_church", Vector2(64, 26) * 16, 10)
	Game.view_zoom = 2.0
	await _shot(dir, "37_walk_night", Vector2(185, 61) * 16, 20)
	await _shot(dir, "23_crossing", l.crossing(Vector2i(7, 5)) + Vector2(-110, 30), 17)


## Ảnh của app và ba dịch vụ. Chạy riêng: --part=appshots
func _app_shots(dir: String) -> void:
	var hud := _world.hud
	var p := _world.player
	var l := Game.layout
	Game.level = 3
	Game.money = 350_000
	Game.add_vehicle("motorbike", l.home.door + Vector2(30, 10))
	Game.changed.emit()
	await _frames(3)
	Orders.board.clear()
	var ride := _order("ride", 2)
	Orders.arrived.emit(ride)
	await _shot(dir, "50_offer", l.crossing(Vector2i(6, 5)) + Vector2(-200, 20), 9)
	hud.offer.accept()
	p.global_position = Game.vehicles.motorbike.pos
	p.toggle_mount()
	p.facing = Vector2.RIGHT
	await _shot(dir, "51_gps", l.crossing(Vector2i(5, 6)) + Vector2(-120, 20), 9)
	var door := Orders.stop_of(ride).door
	p.global_position = door
	Orders.step(ride.shop)
	ride.stage = "ready"
	await _frames(10)
	await _shot(dir, "52_passenger", door, 9)
	Orders.step(ride.shop)
	await _frames(5)
	await _shot(dir, "53_riding", l.crossing(Vector2i(7, 5)) + Vector2(-160, 24), 9)
	Orders.active.clear()
	Game.changed.emit()
	var food := _order("food")
	Orders.accept(food.id)
	var cod := _order("goods")
	cod.cod = 265_000
	Orders.accept(cod.id)
	Orders.focus = food.id
	door = Orders.stop_of(food).door
	Orders.step(food.shop)
	for t: String in ["ride", "food", "special"]:
		_order(t)
	Orders._earn("ride", 32_000)
	Orders._earn("food", 47_000)
	hud.phone._tab = "active"
	hud.toggle_phone()
	await _shot(dir, "54_active", door, 12)
	hud.phone._show_tab("board")
	await _shot(dir, "55_board", door, 12)
	hud.phone._show_tab("income")
	await _shot(dir, "56_income", door, 12)
	hud.toggle_phone()
	cod.picked = true
	cod.stage = "meet"
	Orders.focus = cod.id
	Orders.changed.emit()
	door = Orders.stop_of(cod).door
	p.global_position = door
	await _frames(20)
	Orders.step(cod.dest)
	await _shot(dir, "57_cod", door, 12)
	hud.close_menu()
	hud.toggle_map()
	Orders.focus = food.id
	await _shot(dir, "58_map", l.crossing(Vector2i(2, 2)), 12)
	hud.toggle_map()


## Ảnh cửa hàng, quần áo, dấu xe đậu và phố đêm. Chạy riêng: --part=shopshots
func _shop_shots(dir: String) -> void:
	var hud := _world.hud
	var p := _world.player
	var l := Game.layout
	Game.money = 3_400_000
	Orders.set_online(false)
	Orders.board.clear()
	await _shot(dir, "60_night", l.crossing(Vector2i(7, 5)) + Vector2(-110, 60), 20)
	Game.view_zoom = 1.0
	await get_tree().create_timer(0.6).timeout
	await _shot(dir, "61_night_out", l.crossing(Vector2i(7, 5)) + Vector2(-110, 60), 22)
	await _shot(dir, "62_night_home", l.home.door + Vector2(0, 14), 23)
	await _shot(dir, "63_night_palace", Vector2(38, 164) * 16, 21)
	Game.view_zoom = 2.0
	await get_tree().create_timer(0.6).timeout
	await _shot(dir, "64_parked", l.home.door + Vector2(0, 14), 9)
	await _shot(dir, "65_badge", l.crossing(Vector2i(4, 7)) + Vector2(60, 60), 17)
	hud.toggle_map()
	await _shot(dir, "66_map", l.crossing(Vector2i(4, 7)) + Vector2(60, 60), 9)
	hud.toggle_map()
	hud.open_shop("vehicle", "Shop trên điện thoại")
	await _shot(dir, "67_vehicles", l.home.door, 9)
	hud.shop.select("supercar")
	await _shot(dir, "68_supercar", l.home.door, 9)
	hud.shop.select("motorbike")
	hud.shop.buy()
	hud.shop.show_tab("clothes")
	hud.shop.select("shirt_hoa")
	await _shot(dir, "69_clothes", l.home.door, 9)
	hud.close_shop()
	for look: Array in [["70_walk", ["shirt_hoa", "pants_kaki", "hat_la"], ""], ["71_ride", ["shirt_soc", "pants_jean", "hat_dua"], "motorbike"], ["72_ride", ["shirt_do", "pants_trang", "hat_hong"], "bike"]]:
		for id: String in look[1]:
			Game.wardrobe.append(id)
			Game.wear(id)
		if look[2]:
			p.global_position = Game.vehicles[look[2]].pos
			p.toggle_mount()
		await _shot(dir, look[0], l.crossing(Vector2i(6, 7)) + Vector2(-150, 20), 9)
		if look[2]:
			p.toggle_mount()
	hud.toggle_phone()
	await _shot(dir, "73_phone", l.home.door, 9)


## Ảnh người dắt chó mèo và lỗ nhìn xuyên nhà. Chạy riêng: --part=petshots
func _pet_shots(dir: String) -> void:
	var c := _world.crowd
	var l := Game.layout
	Orders.set_online(false)
	Orders.board.clear()
	await _shot(dir, "80_street", l.crossing(Vector2i(4, 8)) + Vector2(150, -40), 9)
	await _shot(dir, "81_alley", l.home.door + Vector2(0, 14), 9)
	await _shot(dir, "82_front", l.of_kind(["food"])[0].door + Vector2(10, 10), 9)
	Game.view_zoom = 3.0
	await get_tree().create_timer(0.6).timeout
	var shown := 0
	for a in c.walkers:
		if a.owner and shown < 6:
			_world.player.global_position = a.owner.pos + Vector2(38, 30)
			Game.minutes = 9 * 60 if a.from < 9 else 17 * 60
			await get_tree().create_timer(2.5).timeout
			await _shot(dir, "83_pet%d" % shown, a.owner.pos + Vector2(24, 30), Game.hour())
			shown += 1
	for a in c.walkers:
		if a.pet and a.owner == null:
			await _shot(dir, "84_cat", a.pos + Vector2(24, 24), 9)
			break


## Ảnh chọn điểm đến trên bản đồ. Chạy riêng: --part=mapshots
func _map_shots(dir: String) -> void:
	var l := Game.layout
	Orders.set_online(false)
	Orders.board.clear()
	var at := l.crossing(Vector2i(5, 8)) + Vector2(-150, 24)
	await _shot(dir, "90_before", at, 9)
	_world.hud.toggle_map()
	await _shot(dir, "91_map", at, 9)
	Gps.pin = {name = "Nhà thờ Đức Bà", pos = l.buildings.filter(func(b: CityLayout.Building) -> bool: return b.sprite == "cathedral")[0].door}
	var move := InputEventMouseMotion.new()
	move.position = _big_map().global_position + Vector2(420, 330)
	get_viewport().warp_mouse(move.position)
	await _shot(dir, "92_pinned", at, 9)
	_world.hud.toggle_map()
	await _shot(dir, "93_drive", at, 9)
