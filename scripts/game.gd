extends Node
## Trạng thái chung của ván chơi + lưu/tải. Autoload: Game

signal changed  ## tiền, xp, xe... thay đổi
signal minute_passed
signal vehicles_changed
signal toast(text: String, kind: String)

const SAVE_VERSION := 7  ## tăng mỗi khi đổi bản đồ; file từ bản 2 trở đi vẫn đọc được
const DAY := 1440.0
## accel = độ bốc; grip = độ ăn lái khi đổi hướng / phanh (thấp thì trôi hơn)
const VEHICLES := {
	"bike": {name = "Xe đạp Thong Dong", price = 0, speed = 120.0, accel = 260.0, grip = 520.0, capacity = 3, drain = 0.0, fuel_price = 0, tiring = 0.07, radius = 5.0},
	"escooter": {name = "Xe máy điện Gió Xanh", price = 600_000, speed = 155.0, accel = 340.0, grip = 520.0, capacity = 4, drain = 0.05, fuel_price = 120, tiring = 0.0, radius = 6.0},
	"motorbike": {name = "Xe số Bền 110", price = 1_200_000, speed = 185.0, accel = 260.0, grip = 460.0, capacity = 5, drain = 0.022, fuel_price = 400, tiring = 0.0, radius = 6.0},
	"scooter": {name = "Xe tay ga Lướt 125", price = 2_400_000, speed = 205.0, accel = 420.0, grip = 540.0, capacity = 6, drain = 0.035, fuel_price = 450, tiring = 0.0, radius = 6.0},
	"car": {name = "Ô tô Cóc Nhỏ", price = 6_000_000, speed = 230.0, accel = 220.0, grip = 380.0, capacity = 14, drain = 0.045, fuel_price = 900, tiring = 0.0, radius = 9.0},
	"sedan": {name = "Ô tô Phố Lớn", price = 9_000_000, speed = 250.0, accel = 260.0, grip = 420.0, capacity = 16, drain = 0.05, fuel_price = 1000, tiring = 0.0, radius = 9.0},
	"supercar": {name = "Siêu xe Tia Chớp", price = 25_000_000, speed = 290.0, accel = 520.0, grip = 640.0, capacity = 4, drain = 0.09, fuel_price = 1600, tiring = 0.0, radius = 9.5},
}
const WALK_SPEED := 75.0
const BAG_CAPACITY := 2
const MAX_ENGINE := 3
const PAINTS: Array = [
	["Đỏ đô", Color("c4423a")], ["Xanh biển", Color("3c70b4")], ["Xanh ngọc", Color("58c0ae")],
	["Vàng nghệ", Color("e8b83c")], ["Đen nhám", Color("4a4c58")], ["Xám bạc", Color("aab0b8")], ["Trắng sữa", Color("f0eadc")],
]

var save_path := "user://save.dat"
var layout := CityLayout.new()

var playing := false
var view_zoom := 2.0  ## mức zoom đang chọn (lăn chuột)
var modal := false  ## đang mở bảng menu: dừng thời gian và di chuyển
var money: int
var xp: int
var level: int
var reputation: float
var energy: float
var minutes: float  ## tổng số phút trong game kể từ 0:00 ngày 1
var delivered: int
var regulars: Dictionary  ## id nhà khách -> số lần đã giao
var vehicles: Dictionary  ## id xe -> {pos, fuel, engine, paint}
var wardrobe: Array  ## mã quần áo đã mua, xem Wardrobe.ITEMS
var outfit: Dictionary  ## phần (shirt, pants, hat) -> mã đang mặc
var riding: String
var last_vehicle: String
var player_pos: Vector2


func _ready() -> void:
	var keys := {
		"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "up": [KEY_W, KEY_UP], "down": [KEY_S, KEY_DOWN],
		"interact": [KEY_E], "mount": [KEY_F], "phone": [KEY_TAB], "accept": [KEY_Y], "decline": [KEY_N], "map": [KEY_M], "shop": [KEY_B], "back": [KEY_ESCAPE],
	}
	for action: String in keys:
		InputMap.add_action(action)
		for key: Key in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	new_game()


func new_game() -> void:
	money = 200_000
	xp = 0
	level = 1
	reputation = 4.0
	energy = 100.0
	minutes = 6.5 * 60
	delivered = 0
	regulars = {}
	wardrobe = Wardrobe.DEFAULT.values()
	outfit = Wardrobe.DEFAULT.duplicate()
	riding = ""
	last_vehicle = "bike"
	modal = false
	Gps.pin = {}
	player_pos = layout.home.door
	vehicles = {}
	add_vehicle("bike", layout.home.door + Vector2(20, 2))
	Orders.reset()


# ---------- Thời gian ----------
func advance(game_minutes: float) -> void:
	var before := int(minutes)
	minutes += game_minutes
	energy = maxf(0.0, energy - game_minutes * 0.03)
	if int(minutes) != before:
		minute_passed.emit()


func day() -> int:
	return int(minutes / DAY) + 1


func hour() -> float:
	return fmod(minutes, DAY) / 60.0


func is_night() -> bool:
	return hour() < 5.7 or hour() > 18.2


func clock(at := minutes) -> String:
	var m := int(fmod(at, DAY))
	@warning_ignore("integer_division")
	return "%02d:%02d" % [m / 60, m % 60]


func sleep() -> void:
	var next := floorf(minutes / DAY) * DAY + 6 * 60
	if next <= minutes:
		next += DAY
	minutes = next
	energy = 100.0
	minute_passed.emit()
	save_game()
	toast.emit("Chào buổi sáng! Ngày %d bắt đầu." % day(), "good")


# ---------- Tiền, cấp độ ----------
func spend(amount: int) -> bool:
	if money < amount:
		toast.emit("Bạn không đủ tiền.", "bad")
		return false
	money -= amount
	changed.emit()
	return true


func xp_needed() -> int:
	return level * 60


func add_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_needed():
		xp -= xp_needed()
		level += 1
		toast.emit("Lên cấp %d!%s" % [level, {2: " Đã mở đơn bưu kiện.", 3: " Đã mở đơn đặc biệt."}.get(level, "")], "good")


## Điểm uy tín là trung bình trượt của số sao khách chấm.
func add_rating(stars: float) -> void:
	reputation = clampf(lerpf(reputation, stars, 0.08), 1.0, 5.0)


static func vnd(amount: int) -> String:
	var s := str(absi(amount))
	var out := ""
	while s.length() > 3:
		out = "." + s.right(3) + out
		s = s.left(-3)
	return ("-" if amount < 0 else "") + s + out + "đ"


# ---------- Xe ----------
func add_vehicle(id: String, pos: Vector2, paint := -1) -> void:
	vehicles[id] = {pos = pos, fuel = 100.0, engine = 0, paint = paint if paint >= 0 else VEHICLES.keys().find(id) % PAINTS.size()}
	vehicles_changed.emit()


func buy_vehicle(id: String, pos: Vector2, paint := -1) -> bool:
	if vehicles.has(id) or not spend(VEHICLES[id].price):
		return false
	add_vehicle(id, pos, paint)
	if riding == "":  # dấu chỉ chỗ đậu trỏ tới xe mới
		last_vehicle = id
	Sfx.play("coin")
	toast.emit("Đã mua %s! Đi theo dấu xe để tới chỗ đậu." % VEHICLES[id].name, "good")
	changed.emit()
	return true


## Xe đang đậu ở đâu, nói bằng lời.
func where_is(id: String) -> String:
	if id == riding:
		return "Bạn đang chạy xe này."
	var pos: Vector2 = vehicles[id].pos
	return "Đang đậu: %s, cách bạn %s" % [layout.street_near(pos), Gps.meters(pos.distance_to(player_pos))]


# ---------- Quần áo ----------
func buy_clothes(id: String) -> bool:
	if id in wardrobe or not spend(Wardrobe.ITEMS[id].price):
		return false
	wardrobe.append(id)
	Sfx.play("coin")
	return true


func wear(id: String) -> void:
	if id in wardrobe:
		outfit[Wardrobe.ITEMS[id].part] = id
		changed.emit()


func top_speed(id: String) -> float:
	return VEHICLES[id].speed * (1.0 + 0.08 * vehicles.get(id, {engine = 0}).engine)


func engine_price(id: String) -> int:
	return int((100_000 + VEHICLES[id].price * 0.15) * (vehicles[id].engine + 1))


func refuel_price(id: String) -> int:
	return int(ceil((100.0 - vehicles[id].fuel) * VEHICLES[id].fuel_price / 1000.0)) * 1000


## Sức chứa hiện tại: xe đang chạy hoặc xe vừa dùng đậu gần đó, không thì chỉ có ba lô.
func capacity() -> int:
	if riding:
		return VEHICLES[riding].capacity
	if vehicles.has(last_vehicle) and vehicles[last_vehicle].pos.distance_to(player_pos) < 200:
		return VEHICLES[last_vehicle].capacity
	return BAG_CAPACITY


func best_capacity() -> int:
	return vehicles.keys().map(func(id: String) -> int: return VEHICLES[id].capacity).max()


# ---------- Lưu / tải ----------
func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func save_game() -> bool:
	var data := {version = SAVE_VERSION, orders = Orders.to_save()}
	for k in _fields():
		data[k] = get(k)
	# ghi ra file tạm rồi mới đổi tên, để mất điện giữa chừng không hỏng file cũ
	var f := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if f == null:
		toast.emit("Không ghi được file lưu!", "bad")
		return false
	f.store_var(data)
	f.close()
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(save_path + ".tmp"), ProjectSettings.globalize_path(save_path))
	if err != OK:
		toast.emit("Không ghi được file lưu!", "bad")
	return err == OK


func load_game() -> bool:
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null or f.get_length() < 8:
		return false
	var data: Variant = f.get_var()
	if not data is Dictionary or not data.get("version") in range(2, SAVE_VERSION + 1) or not data.has("orders"):
		return false
	for k in _fields():
		if not data.has(k) and not k in ["wardrobe", "outfit"]:
			return false
	for k in _fields():
		if data.has(k):
			set(k, data[k])
	if not data.has("outfit"):  # file lưu từ trước khi có quần áo
		wardrobe = Wardrobe.DEFAULT.values()
		outfit = Wardrobe.DEFAULT.duplicate()
	Orders.from_save(data.orders)
	if data.version != SAVE_VERSION:
		_move_to_new_map()
	modal = false
	Gps.pin = {}
	return true


## File lưu từ bản đồ cũ: giữ tiền, cấp, xe, uy tín; đưa người và xe về nhà mới, bỏ đơn và khách quen của phố cũ.
func _move_to_new_map() -> void:
	riding = ""
	player_pos = layout.home.door
	regulars = {}
	var x := 20.0
	for id: String in vehicles:
		vehicles[id].pos = player_pos + Vector2(x, 2)
		x += 20.0
	Orders.reset()


func _fields() -> Array[String]:
	return ["money", "xp", "level", "reputation", "energy", "minutes", "delivered", "regulars", "vehicles", "riding", "last_vehicle", "player_pos", "wardrobe", "outfit"]


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if playing:
			save_game()
		get_tree().quit()
