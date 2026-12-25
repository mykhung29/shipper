extends Node
## App Giao Lẹ: sinh đơn, nhận / từ chối, và từng bước của ba dịch vụ. Autoload: Orders
##
## Mỗi đơn đi qua các bước (stage), người chơi bấm E ở đúng chỗ để xác nhận từng bước:
##   go    chạy tới điểm đón / lấy hàng
##   wait  đã báo tới nơi; chờ quán nấu xong hoặc chờ khách ra
##   ready lấy món / đón khách được rồi
##   carry đang chở tới nơi giao
##   call  đã gọi, người nhận đang ra
##   meet  người nhận đứng ngoài cửa
## Chở khách: go > wait > ready > carry.   Đồ ăn: go > wait > ready > carry > call > meet.
## Giao hàng: go > carry > call > meet, có kiểm tra kiện hàng lúc lấy và thu hộ COD lúc giao.

signal changed
signal arrived(o: Dictionary)  ## có đơn mới
signal ask(o: Dictionary)  ## cần người chơi xác nhận trong bảng (kiểm tra kiện, thu COD); xong thì gọi confirm()
signal finished(o: Dictionary)

const MAX_BOARD := 6
const MAX_ACTIVE := 6
const SERVICES := {"ride": "Chở khách", "food": "Đồ ăn", "send": "Giao hàng"}
const TYPES := {
	"ride": {name = "Chở khách", service = "ride", level = 1, base = 13_000, slots = [2, 2], hurry = 1.0},
	"food": {name = "Đồ ăn", service = "food", level = 1, base = 14_000, slots = [1, 1], hurry = 0.85},
	"drink": {name = "Đồ uống", service = "food", level = 1, base = 13_000, slots = [1, 1], hurry = 0.9},
	"goods": {name = "Hàng hóa", service = "send", level = 1, base = 16_000, slots = [1, 2], hurry = 1.2},
	"parcel": {name = "Bưu kiện", service = "send", level = 2, base = 20_000, slots = [2, 3], hurry = 1.6},
	"special": {name = "Đặc biệt", service = "send", level = 3, base = 45_000, slots = [3, 5], hurry = 1.3},
}
const PER_TILE := 260
const COOK := Vector2(8, 30)  ## quán làm món mất mấy phút, tính từ lúc nhận đơn
const COME_OUT := Vector2(2, 6)  ## khách ra tới cửa mất mấy phút sau khi gọi
const ROADSIDE := 130.0  ## chỉ đón, trả khách ở những cửa gần mặt đường
const BIKE_RIDE := 75  ## chưa có xe máy thì chỉ có cuốc ngắn hơn ngần này ô
const ITEMS := {
	"Cơm Tấm Sáu Mập": ["Cơm tấm sườn bì chả", "Cơm tấm sườn trứng"], "Cà Phê Vợt Ông Tám": ["Cà phê sữa đá", "Bạc xỉu"],
	"Hủ Tiếu Cô Ba": ["Hủ tiếu Nam Vang", "Hủ tiếu khô"], "Trà Sữa Bông": ["Trà sữa trân châu", "Hồng trà sữa"],
	"Phở Ông Tư": ["Phở bò tái nạm", "Phở gà"], "Bún Thịt Nướng Dì Năm": ["Bún thịt nướng", "Bún chả giò"],
	"Nước Mía Siêu Lẹ": ["Nước mía tắc", "Nước mía sầu riêng"], "Bánh Mì Chú Tám": ["Bánh mì thịt", "Bánh mì ốp la"],
	"Ốc Đêm Cô Út": ["Ốc hương rang muối", "Nghêu hấp sả"], "Sinh Tố Nhiệt Đới": ["Sinh tố bơ", "Nước ép dưa hấu"],
	"Bún Bò Chú Bảy": ["Bún bò giò heo", "Bún bò chả cua"], "Gỏi Cuốn Bà Chín": ["Gỏi cuốn tôm thịt", "Bò bía"],
	"Chè Ba Màu": ["Chè ba màu", "Chè bưởi"], "Cơm Gà Anh Hai": ["Cơm gà xối mỡ", "Cơm gà luộc"], "Rau Má Mix": ["Rau má đậu xanh", "Rau má sữa dừa"],
	"Siêu Thị Mini": ["Giỏ đi chợ", "Trái cây"], "Nhà Sách Cá Chép": ["Bộ truyện tranh", "Sách nấu ăn"], "Thời Trang Mơ": ["Áo khoác", "Áo dài"],
	"Nhà Thuốc An": ["Hộp vitamin", "Thuốc cảm"], "Tiệm Hoa Nắng": ["Bó hoa hướng dương", "Chậu sen đá"], "Cà Phê Cao Ốc": ["Cà phê muối", "Latte đá"],
	"Điện Máy Tia Chớp": ["Tivi", "Nồi chiên không dầu"], "Nội Thất Gỗ Ấm": ["Kệ sách", "Ghế mây"], "Bánh Kem Tuyết": ["Bánh cưới 3 tầng", "Bánh sinh nhật lớn"],
	"Kho Chuyển Phát": ["Thùng hàng online", "Kiện sách"], "Bưu Điện Thành Phố": ["Bưu kiện quê gửi lên", "Hộp quà"],
	"Trà Đào Phố Đi Bộ": ["Trà đào cam sả", "Trà tắc xí muội"], "Quà Lưu Niệm": ["Nón lá", "Xích lô mô hình"],
	"Kem Dừa Bến Tre": ["Kem dừa", "Dừa tắc"], "Cà Phê Chung Cư Cũ": ["Cà phê trứng", "Cacao nóng"],
	"Chợ Bến Thành": ["Khô bò, mứt dừa", "Vải may áo dài"], "Tạp Hóa Bác Tư": ["Thùng mì gói", "Gạo và trứng"],
	"Nhà Hàng Sen Vàng": ["Cá lóc nướng trui", "Lẩu mắm"], "Nhà Hàng Bếp Quê": ["Cơm niêu cá kho", "Canh chua cá bông lau"],
	"Quán Nhậu Năm Dảnh": ["Khô mực nướng", "Gà nướng muối ớt"], "Quán Nhậu Bảy Bụng": ["Lòng xào nghệ", "Đậu hũ chiên giòn"], "Quán Lai Rai": ["Nem nướng", "Sụn gà chiên mắm"],
	"Hải Sản Cô Mười": ["Sò điệp nướng mỡ hành", "Cua rang me"], "Lẩu Dê Út Đen": ["Lẩu dê", "Vú dê nướng chao"], "Cà Phê Kính Mây": ["Cold brew cam", "Matcha latte"],
	"Cà Phê Sân Vườn": ["Bạc xỉu đá", "Trà sen vàng"], "Cà Phê Xưa 1975": ["Cà phê phin", "Sữa tươi cà phê"],
	"Tiện Lợi 24 Giờ": ["Bịch bánh snack", "Nước suối"], "Tiện Lợi Góc Phố": ["Khăn giấy, dầu gội", "Sữa tươi"],
}
const THANKS := {
	"ride": ["Cảm ơn nghen, chạy êm ghê!", "Tới đúng giờ luôn, cảm ơn nha!", "Tuyệt vời, 5 sao!", "Lẹ dữ thần, cảm ơn nghen!"],
	"food": ["Trời ơi thơm quá!", "Đang đói xỉu luôn, cảm ơn nha!", "Còn nóng hổi nè, 5 sao!", "Nắng nôi vầy cực cho bạn quá."],
	"send": ["Hàng nguyên vẹn, cảm ơn nghen!", "Đúng lúc đang đợi luôn.", "Cảm ơn nghen, chạy xe cẩn thận!", "Trời, lẹ dữ thần!"],
}
const SCARED: Array[String] = ["Á! Từ từ thôi!", "Trời ơi, hết hồn!", "Chạy cẩn thận giùm cái!"]

var online := true
var services := {"ride": true, "food": true, "send": true}  ## dịch vụ đang bật
var board: Array[Dictionary] = []
var active: Array[Dictionary] = []
var focus := 0  ## đơn đang được GPS dẫn đường; 0 = tự chọn
var income: Dictionary = {}  ## doanh thu: {day, money, trips, all_money, all_trips}, mỗi mục là dịch vụ -> số
var _next_id := 1
var _next_spawn := 0.0


func _ready() -> void:
	Game.minute_passed.connect(_on_minute)


func reset() -> void:
	online = true
	services = {"ride": true, "food": true, "send": true}
	income = {day = Game.day(), money = {}, trips = {}, all_money = {}, all_trips = {}}
	board.clear()
	active.clear()
	focus = 0
	_next_id = 1
	_next_spawn = 0.0
	for type: String in ["ride", "food", "goods"]:
		board.append(_generate(type))
	changed.emit()


func set_online(on: bool) -> void:
	online = on
	if not on:
		board.clear()
	else:
		_next_spawn = Game.minutes + 3
	changed.emit()


func toggle_service(id: String) -> void:
	services[id] = not services[id]
	if services[id]:
		_next_spawn = minf(_next_spawn, Game.minutes + 3)
	else:
		board = board.filter(func(o: Dictionary) -> bool: return service_of(o) != id)
	changed.emit()


func service_of(o: Dictionary) -> String:
	return TYPES[o.type].service


func _on_minute() -> void:
	var before := board.size()
	board = board.filter(func(o: Dictionary) -> bool: return o.expires > Game.minutes)
	var dirty := board.size() != before
	for o in active:
		if o.stage in ["wait", "call"] and Game.minutes >= o.at:
			_come(o)
			dirty = true
	if online and services.values().has(true) and Game.minutes >= _next_spawn:
		# ban đêm ít đơn hơn
		_next_spawn = Game.minutes + randf_range(10, 22) * (2.5 if Game.hour() < 6 or Game.hour() > 22 else 1.0)
		if board.size() < MAX_BOARD:
			board.append(_generate())
			dirty = true
			arrived.emit(board[-1])
	if dirty:
		changed.emit()


# ---------- Sinh đơn ----------
func _generate(type := "") -> Dictionary:
	if type == "":
		var kinds := TYPES.keys().filter(func(t: String) -> bool: return TYPES[t].level <= Game.level and services[TYPES[t].service])
		# chở khách và đồ ăn phổ biến hơn
		var common := ["ride", "food", "drink"].filter(func(t: String) -> bool: return t in kinds)
		type = kinds.pick_random() if common.is_empty() or randf() < 0.5 else common.pick_random()
	var info: Dictionary = TYPES[type]
	var service: String = info.service
	var client := _pick_client(service == "ride")
	var shop: CityLayout.Building
	var dest := client
	if service == "ride":
		shop = client
		dest = _pick_far(client)
		if randf() < 0.4:  # chiều ngược lại: khách đi chơi, đi làm về nhà
			shop = dest
			dest = client
	else:
		shop = Game.layout.of_kind([type]).pick_random()
	var slots := randi_range(info.slots[0], info.slots[1])
	var tiles := _manhattan(shop.door, dest.door) / CityLayout.TILE
	var pay: float = (info.base + tiles * PER_TILE + (slots - 1) * 5000) * (0.85 + Game.reputation * 0.05)
	_next_id += 1
	var o := {
		id = _next_id, type = type, item = "", shop = shop.id, dest = dest.id, slots = slots, tiles = int(tiles),
		pay = int(pay / 1000) * 1000, expires = Game.minutes + randf_range(60, 130), deadline = 0.0, limit = 0, picked = false,
	}
	_fill(o, client.id)
	match service:
		"ride":
			o.item = "Chở %s" % client.name
		"food":
			var dishes: Array = ITEMS[shop.name].duplicate()
			dishes.shuffle()
			o.dishes = ["%d x %s" % [randi_range(1, 2), dishes[0]]]
			if randf() < 0.4:
				o.dishes.append("1 x %s" % dishes[1])
			o.item = dishes[0]
			o.leave = randf() < 0.25
		"send":
			o.item = ITEMS[shop.name].pick_random()
			o.kg = snappedf(slots * randf_range(1.2, 3.6), 0.5)
			if randf() < 0.5:
				@warning_ignore("integer_division")
				o.cod = randi_range(16, 60 + slots * 40) * 5000
	return o


## Những mục chung của mọi đơn. File lưu từ bản cũ thiếu mục nào thì cũng được bù ở đây.
func _fill(o: Dictionary, who: int) -> void:
	o.merge({
		who = who,  # khách: người đi xe, người đặt món, người nhận hàng
		stage = "carry" if o.picked else "go", at = 0.0, cook = 0.0,
		code = "GL-%d" % (1000 + o.id * 37 % 9000), cash = randf() < 0.5,
		dishes = ["1 x %s" % o.item], leave = false, kg = 1.0, cod = 0, scares = 0,
	})


## Khách quen thì hay đặt lại.
func _pick_client(roadside: bool) -> CityLayout.Building:
	if Game.regulars and randf() < 0.35:
		var b := Game.layout.buildings[Game.regulars.keys().pick_random()]
		if not roadside or Gps.road_gap(b.door) < ROADSIDE:
			return b
	return Game.layout.of_kind(["resident"]).filter(func(b: CityLayout.Building) -> bool: return not roadside or Gps.road_gap(b.door) < ROADSIDE).pick_random()


## Nơi khách muốn đi: địa danh, hàng quán hoặc nhà người quen, không gần quá.
func _pick_far(from: CityLayout.Building) -> CityLayout.Building:
	var most := 999 if Game.vehicles.keys().any(func(id: String) -> bool: return id != "bike") else BIKE_RIDE
	var ok := Game.layout.buildings.filter(func(b: CityLayout.Building) -> bool:
		var tiles := _manhattan(b.door, from.door) / CityLayout.TILE
		return b.kind != "home" and tiles > 25 and tiles < most and Gps.road_gap(b.door) < ROADSIDE)
	var famous := ok.filter(func(b: CityLayout.Building) -> bool: return b.kind == "sight")
	return famous.pick_random() if famous and randf() < 0.4 else ok.pick_random()


func _manhattan(a: Vector2, b: Vector2) -> float:
	return absf(a.x - b.x) + absf(a.y - b.y)


## Tên điểm đến để đọc trên app: quán thì tên quán, nhà dân thì địa chỉ.
func place_name(b: CityLayout.Building) -> String:
	return b.address if b.kind == "resident" else b.name


## Số phút được giao nếu nhận ngay lúc này. Dư dả cho xe đạp, kể cả khi ghép vài đơn.
func time_limit(o: Dictionary) -> int:
	var shop := Game.layout.buildings[o.shop].door
	var travel: float = (_manhattan(Game.player_pos, shop) + o.tiles * CityLayout.TILE) / 60.0
	return int((40 + travel) * TYPES[o.type].hurry)


# ---------- Nhận, từ chối, hủy ----------
func accept(id: int) -> bool:
	var i := board.find_custom(func(o: Dictionary) -> bool: return o.id == id)
	if i < 0:
		return false
	var o := board[i]
	if active.size() >= MAX_ACTIVE:
		return _refuse("Bạn đang ôm %d đơn rồi, chạy bớt đã." % MAX_ACTIVE)
	if service_of(o) == "ride" and active.any(func(k: Dictionary) -> bool: return service_of(k) == "ride"):
		return _refuse("Mỗi lần chỉ chở được một khách, xong cuốc này đã.")
	if o.slots > Game.best_capacity():
		return _refuse("Món này cồng kềnh quá, cần xe chở được %d chỗ." % o.slots)
	o.limit = time_limit(o)
	o.deadline = Game.minutes + o.limit
	o.cook = Game.minutes + randf_range(COOK.x, COOK.y)
	board.remove_at(i)
	active.append(o)
	Gps.pin = {}  # nhận đơn thì GPS chuyển sang dẫn đơn
	Sfx.play("click")
	changed.emit()
	return true


## Từ chối thì không bị trừ gì.
func decline(id: int) -> void:
	board = board.filter(func(o: Dictionary) -> bool: return o.id != id)
	Sfx.play("click")
	changed.emit()


func cancel(id: int) -> void:
	for o in active:
		if o.id == id:
			Game.add_rating(1 if o.picked else 2)
	active = active.filter(func(o: Dictionary) -> bool: return o.id != id)
	Game.toast.emit("Đã hủy đơn, danh tiếng giảm nhẹ.", "bad")
	Game.changed.emit()
	changed.emit()


func load_used() -> int:
	var used := 0
	for o in active:
		if o.picked:
			used += o.slots
	return used


## Cuốc đang có khách ngồi trên xe, không có thì {}.
func passenger() -> Dictionary:
	for o in active:
		if o.picked and service_of(o) == "ride":
			return o
	return {}


# ---------- Các bước của một đơn ----------
## Điểm cần đến tiếp theo của một đơn.
func stop_of(o: Dictionary) -> CityLayout.Building:
	return Game.layout.buildings[o.dest if o.picked else o.shop]


func client(o: Dictionary) -> CityLayout.Building:
	return Game.layout.buildings[o.who]


## Đơn mà GPS đang dẫn: khách trên xe trước nhất, rồi đơn người chơi chọn, rồi điểm gần nhất chưa phải chờ.
func current() -> Dictionary:
	var best := passenger()
	if best:
		return best
	var best_d := INF
	for o in active:
		if o.id == focus:
			return o
		var d := stop_of(o).door.distance_to(Game.player_pos) + (1500.0 if o.stage in ["wait", "call"] else 0.0)
		if d < best_d:
			best = o
			best_d = d
	return best


## Việc bấm E sẽ làm ở bước hiện tại; rỗng nếu đang phải chờ.
func action(o: Dictionary) -> String:
	var who := client(o).name
	match service_of(o) + "/" + o.stage:
		"ride/go": return "Báo đã tới điểm đón"
		"ride/ready": return "Đón %s lên xe" % who
		"ride/carry": return "Kết thúc chuyến, trả %s" % who
		"food/go": return "Đọc mã đơn %s cho quán" % o.code
		"food/ready": return "Nhận món, xác nhận đã lấy (%s)" % o.code
		"food/carry": return "Treo đồ ở cổng, chụp hình báo khách" if o.leave else "Gọi %s ra nhận đồ ăn" % who
		"food/meet": return "Giao đồ ăn cho %s" % who
		"send/go": return "Kiểm tra và nhận kiện hàng"
		"send/carry": return "Gọi %s ra nhận hàng" % who
		"send/meet": return ("Thu hộ %s, giao hàng" % Game.vnd(o.cod)) if o.cod else "Bàn giao hàng cho %s" % who
	return ""


## Một câu cho biết đơn đang ở đâu.
func status(o: Dictionary) -> String:
	var who := client(o).name
	var left := maxi(1, ceili(o.at - Game.minutes))
	match o.stage:
		"go": return ("Tới đón %s ở %s" % [who, place_name(stop_of(o))]) if service_of(o) == "ride" else "Tới %s lấy %s" % [stop_of(o).name, "món" if service_of(o) == "food" else "hàng"]
		"wait": return ("Chờ %s ra xe, khoảng %d phút" % [who, left]) if service_of(o) == "ride" else "Quán đang làm món, khoảng %d phút" % left
		"ready": return ("%s đang chờ lên xe" % who) if service_of(o) == "ride" else "Món xong rồi, vào %s lấy" % stop_of(o).name
		"carry": return ("Chở %s tới %s" % [who, place_name(stop_of(o))]) if service_of(o) == "ride" else "Giao cho %s, %s" % [who, stop_of(o).address]
		"call": return "%s đang ra, khoảng %d phút" % [who, left]
	return "%s đang đứng chờ ngoài cửa" % who


## Đơn có việc làm được ngay ở công trình này, không có thì {}.
func at_building(building_id: int) -> Dictionary:
	for o in active:
		if stop_of(o).id == building_id and action(o) != "":
			return o
	return {}


## Bấm E ở công trình này: làm bước kế tiếp của một đơn. Trả về true nếu có việc được làm.
func step(building_id: int) -> bool:
	var o := at_building(building_id)
	if o.is_empty():
		return false
	var service := service_of(o)
	match o.stage:
		"go":
			if service == "send":
				if _has_room(o):
					ask.emit(o)
				return true
			var ready_at: float = o.cook if service == "food" else Game.minutes + randf_range(0, COME_OUT.y)
			o.stage = "wait"
			o.at = maxf(ready_at, Game.minutes)
			o.deadline += o.at - Game.minutes  # thời gian phải chờ thì app cộng bù
			Sfx.play("click")
			if o.at - Game.minutes < 1.0:
				_come(o)
			elif service == "food":
				Game.toast.emit("%s: “Mã %s hả, chờ xíu nghen, đang làm!”" % [stop_of(o).name, o.code], "info")
			else:
				Game.toast.emit("Đã báo %s là bạn tới rồi. Khách đang ra." % client(o).name, "info")
		"ready":
			if service == "ride":
				if Game.riding == "":
					return _refuse("Lên xe trước rồi mới đón khách được nghen.")
				if load_used() > 0:
					return _refuse("Giao hết hàng trên xe rồi mới đón khách được.")
			elif not _has_room(o):
				return true
			_pick_up(o)
		"carry":
			if service == "ride" or o.leave:
				_deliver(o)
			else:
				o.stage = "call"
				var wait := randf_range(COME_OUT.x, COME_OUT.y)
				o.at = Game.minutes + wait
				o.deadline += wait
				Sfx.play("notify")
				Game.toast.emit("%s: “Alo, chờ chút xuống liền nha!”" % client(o).name, "info")
		"meet":
			if o.cod:
				ask.emit(o)
				return true
			_deliver(o)
	_settle()
	return true


## Người chơi đã xác nhận trong bảng: kiện hàng đúng thông tin, hoặc đã thu đủ tiền COD.
func confirm(o: Dictionary) -> void:
	if not o in active:
		return
	if o.stage == "go":
		_pick_up(o)
	elif o.stage == "meet":
		_deliver(o)
	_settle()


func _settle() -> void:
	Game.changed.emit()
	changed.emit()
	Game.save_game()


## Hết thời gian chờ: món đã xong, hoặc khách đã ra tới.
func _come(o: Dictionary) -> void:
	o.stage = "ready" if o.stage == "wait" else "meet"
	Sfx.play("notify")
	if o.stage == "ready" and service_of(o) == "food":
		Game.toast.emit("%s: “Đơn %s xong rồi nè!”" % [stop_of(o).name, o.code], "good")
	else:
		Game.toast.emit("%s đã ra tới." % client(o).name, "good")


func _has_room(o: Dictionary) -> bool:
	if passenger():
		return _refuse("Đang chở khách, trả khách xong rồi lấy hàng nghen.")
	if load_used() + o.slots > Game.capacity():
		return _refuse("Hết chỗ cho %s (cần %d, còn %d)." % [o.item, o.slots, maxi(0, Game.capacity() - load_used())])
	return true


func _pick_up(o: Dictionary) -> void:
	o.picked = true
	o.stage = "carry"
	Sfx.play("pickup")
	if service_of(o) == "ride":
		Game.toast.emit("%s đã lên xe. Đi %s nghen!" % [client(o).name, place_name(stop_of(o))], "info")
	else:
		Game.toast.emit("Đã lấy %s. Giao cho %s, %s." % [o.item, client(o).name, stop_of(o).address], "info")


## Tông xe hoặc vượt đèn đỏ lúc đang chở khách thì khách sợ, mỗi lần bớt một sao (nhiều nhất hai).
func jolt() -> void:
	var o := passenger()
	if o:
		o.scares += 1
		Game.toast.emit("%s: “%s”" % [client(o).name, SCARED.pick_random()], "bad")


## Khách chấm sao theo độ lẹ: 5 sao nếu còn dư 1/4 thời gian, đúng hẹn 4 sao, trễ thì 3 hoặc 2.
func stars_for(o: Dictionary) -> int:
	var left: float = o.deadline - Game.minutes
	var stars := 5 if left > o.limit * 0.25 else 4
	if left < 0:
		stars = 3 if left > -30 else 2
	return maxi(1, stars - mini(o.scares, 2))


func _deliver(o: Dictionary) -> void:
	active.erase(o)
	var service := service_of(o)
	var who := client(o).name
	var stars := stars_for(o)
	var times: int = Game.regulars.get(o.who, 0) + 1
	Game.regulars[o.who] = times
	Game.delivered += 1
	Game.add_rating(stars)
	var pay: int = o.pay
	var quote := THANKS[service].pick_random() as String
	if Game.minutes > o.deadline:
		pay = int(pay * 0.6 / 1000) * 1000
		quote = "Hơi trễ rồi đó nghen…"
	elif o.scares:
		quote = "Lần sau chạy từ từ giùm nha…"
	var tip := 0
	if stars == 5 and (times >= 3 or randf() < 0.35):
		tip = randi_range(2, 5) * 1000 + mini(times, 10) * 1000
	var how := "tiền mặt" if o.cash else "qua ví Lẹ"
	Game.toast.emit("%s: “%s”  %s  +%s %s%s" % [who, quote, "★".repeat(stars), Game.vnd(pay), how, " và tip %s" % Game.vnd(tip) if tip else ""],
		"good" if stars > 3 else "bad")
	if o.cod:
		Game.toast.emit("Đã nộp %s tiền thu hộ về cho %s." % [Game.vnd(o.cod), Game.layout.buildings[o.shop].name], "info")
	if times == 3:
		Game.toast.emit("%s đã trở thành khách quen!" % who, "good")
	Game.money += pay + tip
	_earn(service, pay + tip)
	@warning_ignore("integer_division")
	Game.add_xp(12 + o.tiles / 8)
	Sfx.play("coin")
	finished.emit(o)


func _earn(service: String, amount: int) -> void:
	today()
	for k: Array in [["money", amount], ["trips", 1], ["all_money", amount], ["all_trips", 1]]:
		income[k[0]][service] = income[k[0]].get(service, 0) + k[1]


## Doanh thu, tự về 0 khi qua ngày mới.
func today() -> Dictionary:
	if income.day != Game.day():
		income.day = Game.day()
		income.money = {}
		income.trips = {}
	return income


func _refuse(why: String) -> bool:
	Sfx.play("error")
	Game.toast.emit(why, "bad")
	return false


func to_save() -> Dictionary:
	return {online = online, board = board, active = active, next_id = _next_id, next_spawn = _next_spawn, services = services, income = income, focus = focus}


func from_save(d: Dictionary) -> void:
	online = d.online
	board.assign(d.board)
	active.assign(d.active)
	for o in board + active:
		_fill(o, o.dest)
	_next_id = d.next_id
	_next_spawn = d.next_spawn
	focus = d.get("focus", 0)
	services = d.get("services", {"ride": true, "food": true, "send": true})
	income = d.get("income", {day = Game.day(), money = {}, trips = {}, all_money = {}, all_trips = {}})
	changed.emit()
