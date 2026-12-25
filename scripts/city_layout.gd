class_name CityLayout
extends RefCounted
## Dữ liệu thuần của trung tâm Sài Gòn (không có node), phỏng theo example/map.png.
## Trục x của bản đồ chạy theo hướng tây bắc -> đông nam (chiều đường Đồng Khởi, Pasteur), trục y chạy
## đông bắc -> tây nam (chiều đường Lê Lợi, Lê Thánh Tôn), nên trên màn hình hướng bắc nằm phía trên như bản đồ thật.
## Muốn đổi quy hoạch: sửa XS, YS, ROADS, BLOCKS. Đổi rồi thì tăng SAVE_VERSION trong game.gd vì số nhà bị đổi.

enum T { GRASS, TUFT, FLOWER, SIDEWALK, ROAD, DASH_H, DASH_V, CROSS_V, CROSS_H, PATH, WATER, WATER2, PLAZA, FIELD, WALL, LANE_H, LANE_V, BUS_H, BUS_V, SQUARE }

const TILE := 16
const ROAD_W := 6
## Mép đầu của từng tuyến đường (ô). Đường dọc nằm ở XS, đường ngang nằm ở YS.
## Khoảng cách đo từ example/map.png, khoảng 0,3 ô cho mỗi điểm ảnh, lấy Nhà thờ Đức Bà làm gốc.
const XS: Array[int] = [0, 18, 34, 50, 84, 130, 160, 192, 230, 262]
const YS: Array[int] = [0, 28, 50, 64, 80, 96, 122, 148, 182, 208]
## [trục, tuyến, từ tuyến cắt ngang số, đến số, tên]. "v" = nằm ở XS, "h" = nằm ở YS.
const ROADS: Array = [
	["v", 0, 0, 9, "Nguyễn Thị Minh Khai"], ["v", 1, 1, 6, "Alexandre de Rhodes"], ["v", 2, 0, 6, "Lê Duẩn"],
	["v", 3, 2, 6, "Hàn Thuyên"], ["v", 4, 0, 9, "Nguyễn Du"], ["v", 5, 0, 9, "Lý Tự Trọng"], ["v", 6, 0, 9, "Lê Thánh Tôn"],
	["v", 7, 1, 8, "Lê Lợi"], ["v", 7, 8, 9, "Lê Lai"], ["v", 8, 3, 7, "Huỳnh Thúc Kháng"], ["v", 8, 7, 9, "Trần Hưng Đạo"],
	["v", 9, 0, 6, "Tôn Đức Thắng"], ["v", 9, 6, 9, "Võ Văn Kiệt"],
	["h", 0, 0, 9, "Hai Bà Trưng"], ["h", 1, 0, 2, "Phạm Ngọc Thạch"], ["h", 1, 4, 9, "Đồng Khởi"],
	["h", 2, 2, 4, "Công xã Paris"], ["h", 2, 6, 9, "Nguyễn Huệ"], ["h", 3, 6, 9, "Nguyễn Huệ"], ["h", 4, 8, 9, "Hồ Tùng Mậu"],
	["h", 5, 0, 9, "Pasteur"], ["h", 6, 0, 9, "Nam Kỳ Khởi Nghĩa"],
	["h", 7, 4, 6, "Thủ Khoa Huân"], ["h", 7, 6, 7, "Phan Bội Châu"], ["h", 7, 7, 9, "Phó Đức Chính"],
	["h", 8, 0, 4, "Huyền Trân Công Chúa"], ["h", 8, 4, 6, "Trương Định"], ["h", 8, 6, 7, "Phan Chu Trinh"], ["h", 8, 7, 9, "Calmette"],
	["h", 9, 0, 7, "Cách Mạng Tháng 8"], ["h", 9, 7, 9, "Nguyễn Thái Học"],
]
## Hai đường trong danh sách này gặp nhau thì có đèn xanh đèn đỏ.
const MAIN_STREETS: Array[String] = [
	"Nguyễn Thị Minh Khai", "Lê Duẩn", "Lê Thánh Tôn", "Lê Lợi", "Lê Lai", "Trần Hưng Đạo", "Tôn Đức Thắng", "Võ Văn Kiệt",
	"Hai Bà Trưng", "Phạm Ngọc Thạch", "Đồng Khởi", "Pasteur", "Nam Kỳ Khởi Nghĩa", "Cách Mạng Tháng 8", "Nguyễn Thái Học",
]
## Khối phố: [x từ, x đến, y từ, y đến (số thứ tự tuyến đường), kiểu, tên khu, các quán ở mặt tiền [tên, loại, hình]].
## Kiểu: R nhà ống + hẻm, F phố ăn uống, C trung tâm có cao ốc, N như C nhưng nhà thấp để khỏi che công trình phía sau, A chung cư, V biệt thự, P công viên, S quảng trường nhựa trước chợ, các chữ khác là khối riêng (_build_block).
const BLOCKS: Array = [
	# giữa Hai Bà Trưng và Phạm Ngọc Thạch / Đồng Khởi
	[0, 2, 0, 1, "V", "Khu biệt thự cũ", []],
	[2, 4, 0, 2, "D", "Quảng trường Công xã Paris", []],
	[4, 5, 0, 1, "C", "Đồng Khởi", [["Thời Trang Mơ", "goods", "thoi_trang"], ["Nhà Thuốc An", "goods", "thuoc"], ["Trạm Xăng Đồng Khởi", "station", "station"]]],
	[5, 6, 0, 1, "C", "Đồng Khởi", [["Tiệm Hoa Nắng", "goods", "hoa"], ["Bánh Kem Tuyết", "special", "banh_kem"], ["Nhà Hàng Sen Vàng", "food", "nha_hang"]]],
	[6, 9, 0, 1, "O", "Công trường Lam Sơn", [["Rau Má Mix", "drink", "rau_ma"]]],
	# từ Đồng Khởi tới Pasteur
	[0, 1, 1, 5, "C", "Khu lãnh sự", []],
	[1, 2, 1, 5, "P", "Công viên 30/4", []],
	[2, 3, 2, 5, "P", "Công viên 30/4", []],
	[3, 4, 2, 5, "F", "Hàn Thuyên", [["Cà Phê Vợt Ông Tám", "drink", "ca_phe_vot"], ["Trà Sữa Bông", "drink", "tra_sua"], ["Sinh Tố Nhiệt Đới", "drink", "sinh_to"]]],
	[4, 5, 1, 5, "C", "Đồng Khởi", [["Siêu Thị Mini", "goods", "sieu_thi"], ["Cà Phê Cao Ốc", "drink", "cao_oc"]]],
	[5, 6, 1, 5, "H", "Ủy ban Nhân dân Thành phố", []],
	[6, 7, 1, 2, "N", "Phố đi bộ Nguyễn Huệ", [["Điện Máy Tia Chớp", "special", "dien_may"], ["Nội Thất Gỗ Ấm", "special", "noi_that"]]],
	[7, 9, 1, 2, "N", "Phố đi bộ Nguyễn Huệ", [["Trà Đào Phố Đi Bộ", "drink", "tra_dao"], ["Quà Lưu Niệm", "goods", "luu_niem"], ["Kem Dừa Bến Tre", "food", "kem_dua"], ["Cà Phê Chung Cư Cũ", "drink", "cc_cu"]]],
	[6, 7, 2, 3, "W", "Phố đi bộ Nguyễn Huệ", []],
	[7, 9, 2, 3, "W", "Phố đi bộ Nguyễn Huệ", []],
	[6, 7, 3, 5, "N", "Lê Lợi", [["Gỏi Cuốn Bà Chín", "food", "goi_cuon"]]],
	[7, 8, 3, 5, "C", "Lê Lợi", [["Tiện Lợi Góc Phố", "goods", "goc_pho"]]],
	[8, 9, 3, 4, "F", "Hồ Tùng Mậu", [["Bún Bò Chú Bảy", "food", "bun_bo"], ["Cà Phê Kính Mây", "drink", "cf_kinh"]]],
	[8, 9, 4, 5, "T", "Hồ Tùng Mậu", [["Chè Ba Màu", "drink", "che"]]],
	# từ Pasteur tới Nam Kỳ Khởi Nghĩa
	[0, 1, 5, 6, "V", "Khu biệt thự cũ", []],
	[1, 2, 5, 6, "P", "Công viên 30/4", []],
	[2, 3, 5, 6, "P", "Công viên 30/4", []],
	[3, 4, 5, 6, "F", "Hàn Thuyên", [["Bánh Mì Chú Tám", "food", "banh_mi"], ["Nhà Sách Cá Chép", "goods", "sach"]]],
	[4, 5, 5, 6, "B", "Bảo tàng Thành phố", []],
	[5, 6, 5, 6, "R", "Lý Tự Trọng", [["Hủ Tiếu Cô Ba", "food", "hu_tieu"], ["Quán Lai Rai", "food", "lai_rai"]]],
	[6, 7, 5, 6, "F", "Lê Thánh Tôn", [["Nước Mía Siêu Lẹ", "drink", "nuoc_mia"], ["Cơm Gà Anh Hai", "food", "com_ga"]]],
	[7, 8, 5, 6, "C", "Lê Lợi", []],
	[8, 9, 5, 6, "K", "Huỳnh Thúc Kháng", []],
	# từ Nam Kỳ Khởi Nghĩa tới chợ Bến Thành
	[0, 4, 6, 8, "I", "Dinh Độc Lập", []],
	[4, 5, 6, 7, "R", "Khu dân cư Nguyễn Du", [["Phở Ông Tư", "food", "pho"], ["Cà Phê Sân Vườn", "drink", "cf_vuon"], ["Trạm Xăng Nguyễn Du", "station", "station"]]],
	[5, 6, 6, 7, "F", "Khu dân cư Lý Tự Trọng", [["Bún Thịt Nướng Dì Năm", "food", "bun_thit"]]],
	[6, 7, 6, 7, "F", "Chợ Bến Thành", [["Ốc Đêm Cô Út", "food", "oc"], ["Cơm Tấm Sáu Mập", "food", "com_tam"]]],
	[7, 8, 6, 7, "C", "Lê Lợi", [["Kho Chuyển Phát", "parcel", "kho"], ["Trạm Xăng Lê Lợi", "station", "station"]]],
	[8, 9, 6, 7, "R", "Phó Đức Chính", [["Sửa Xe Cô Lan", "garage", "garage"]]],
	[4, 5, 7, 8, "R", "Khu dân cư Nguyễn Du", []],
	[5, 6, 7, 8, "R", "Khu dân cư Lý Tự Trọng", [["Tiệm Xe Anh Tài", "garage", "garage"], ["Quán Nhậu Năm Dảnh", "food", "quan_nhau"]]],
	[6, 7, 7, 8, "M", "Chợ Bến Thành", []],
	[7, 8, 7, 8, "S", "Công trường Quách Thị Trang", [["Nhà Hàng Bếp Quê", "food", "bep_que"]]],
	[8, 9, 7, 8, "A", "Khu chung cư Calmette", []],
	# tây nam chợ
	[0, 4, 8, 9, "P", "Công viên Tao Đàn", []],
	[4, 5, 8, 9, "R", "Khu dân cư Trương Định", [["Tạp Hóa Bác Tư", "goods", "tap_hoa"], ["Tiện Lợi 24 Giờ", "goods", "tien_loi"], ["Phòng trọ của bạn", "home"]]],
	[5, 6, 8, 9, "R", "Khu dân cư Trương Định", [["Cà Phê Xưa 1975", "drink", "cf_xua"], ["Lẩu Dê Út Đen", "food", "lau_de"]]],
	[6, 7, 8, 9, "A", "Lê Lai", []],
	[7, 8, 8, 9, "R", "Nguyễn Thái Học", [["Trạm Xăng Nguyễn Thái Học", "station", "station"], ["Quán Nhậu Bảy Bụng", "food", "quan_nhau"]]],
	[8, 9, 8, 9, "R", "Nguyễn Thái Học", [["Hải Sản Cô Mười", "food", "hai_san"]]],
]
const SQUARE_W := 11  ## bề ngang quảng trường nhựa phía đông Lê Lợi (ô)
## Quán to hơn nhà ống 3 ô: hình -> bề ngang (ô).
const WIDE_SHOPS := {"nha_hang": 6, "bep_que": 6, "quan_nhau": 6, "lai_rai": 6, "hai_san": 6, "cf_vuon": 5, "cf_kinh": 4, "station": 8}
## Nhà phố: [bề ngang, số tầng, số mẫu]; trùng với NHA trong tools/gen_assets.py.
const NHA: Array = [[2, 2, 4], [2, 3, 4], [2, 4, 3], [3, 1, 4], [3, 2, 6], [3, 3, 6], [3, 4, 3], [4, 1, 4], [4, 2, 5], [4, 3, 5], [4, 4, 3]]
## Câu hiện ra khi ghé một công trình (theo tên hình).
const SIGHTS := {
	"cathedral": "Gạch đỏ, chuông ngân, bồ câu bay đầy trời.", "palace": "Rèm hoa đá dáng đốt trúc, thảm cỏ tròn xanh mướt.",
	"opera": "Tối nay có diễn, xe đưa khách nối đuôi nhau.", "city_hall": "Tháp đồng hồ nhìn thẳng xuống phố Nguyễn Huệ.",
	"museum": "Cô dâu chú rể đang chụp hình cưới trên bậc thềm.", "college": "Trống tan trường, sinh viên ùa ra mua nước mía.",
	"bitexco": "Ngước lên mỏi cổ mới thấy sân bay trực thăng.",
}
const NAMES: Array[String] = [
	"An", "Bình", "Chi", "Dũng", "Giang", "Hà", "Hải", "Hạnh", "Hiếu", "Hoa", "Hùng", "Khánh", "Lan", "Linh",
	"Long", "Mai", "Minh", "My", "Nam", "Nga", "Ngọc", "Nhi", "Phúc", "Phương", "Quân", "Quỳnh", "Sơn", "Tâm",
	"Thảo", "Trang", "Trung", "Tuấn", "Uyên", "Vy", "Yến",
]
const TITLES: Array[String] = ["Anh", "Chị", "Cô", "Chú", "Bạn", "Bác"]

class Building:
	var id: int
	var name: String  ## tên quán hoặc tên khách
	var kind: String  ## home, resident, sight, food, drink, goods, parcel, special, garage, station
	var sprite: String
	var tiles: Rect2i  ## phần chân đế, tính theo ô
	var door: Vector2  ## điểm đứng trước cửa (px)
	var address: String

	func is_shop() -> bool:
		return kind in ["food", "drink", "goods", "parcel", "special"]

var size := Vector2i(288, 214)
var bank_x := XS[-1] + ROAD_W  ## ô đầu tiên của lề sông; bờ sông nằm phía đông nam
var ground := PackedInt32Array()
var solid := PackedByteArray()
var axis := PackedByteArray()  ## 0 không phải đường, 1 đường ngang (dọc trục x), 2 đường dọc, 3 giao lộ
var exits: Dictionary = {}  ## giao lộ (Vector2i chỉ số tuyến) -> các hướng có đường đi tiếp
var blocks: Array[Rect2i] = []  ## cùng thứ tự với BLOCKS, tính cả vỉa hè
var signals: Array[Vector2i] = []  ## giao lộ có đèn tín hiệu
var signs: Array = []  ## bảng tên đường ở góc phố: [vị trí, tên đường ngang, tên đường dọc]
var buildings: Array[Building] = []
var trees: Array[Vector3] = []  ## x, y (px, ở gốc cây), z = loại cây
var trunks: Array[Vector2] = []  ## những gốc cây có va chạm
var lamps: Array[Vector2] = []
var poles: Array = []  ## mỗi phần tử là một hàng cột điện nối dây với nhau
var props: Array = []  ## [tên hình, vị trí]
var gates: Array[Rect2i] = []  ## cổng sắt có vòm, xe chạy lọt qua
var fences: Array = []  ## [tên hình, ô]
var walls: Array[Rect2i] = []  ## tường gạch cuối hẻm cụt
var parked: Array[Vector2] = []  ## xe của dân đậu trên vỉa hè
var cars: Array = []  ## ô tô đậu: [vị trí, hướng 0-7]
var stops: Array[Dictionary] = []  ## trạm xe buýt: {at, dir, node, along, tiles, sprite, panel, boarded}
var stop_on: Dictionary = {}  ## [giao lộ sắp tới, hướng chạy] -> trạm trên đoạn đường đó
var stalls: Array = []  ## bàn cà phê, bàn nhậu, xe đẩy ở vỉa hè: [hình, vị trí, từ giờ, đến giờ]
var rings: Array[Rect2] = []  ## đường đi bộ quanh từng khối phố (px, giữa vỉa hè)
var rails: Array[Rect2] = []  ## dải phân cách ở quảng trường trước chợ
## Sân ở các địa danh, nơi khách du lịch tụ tập: {area, look = hướng công trình, says = lời hướng dẫn viên,
## slots = các chỗ chụp hình {cam, sub}, groups = số người từng nhóm (-1 đôi chụp hình cưới, -6 đoàn có hướng dẫn viên)}
var sights: Array[Dictionary] = []
var solids: Array[Rect2i] = []  ## hồ, sông, tường (ngoài công trình)
var unplaced: Array = []  ## quán không còn chỗ đặt (test bắt lỗi này)
var lawn: Vector4  ## thảm cỏ bầu dục trước Dinh: tâm và bán kính (px)
var home: Building

var _rng := RandomNumberGenerator.new()  ## quyết định nhà cửa: đổi thứ tự gọi là đổi bản đồ, hỏng file lưu cũ
var _decor := RandomNumberGenerator.new()  ## đồ trang trí, đổi thoải mái
var _names := PackedByteArray()  ## số thứ tự trong ROADS + 1
var _pole_rows: Dictionary = {}
var _block: Rect2i  ## khối đang dựng
var _type := ""
var _alley_no := 0
var _recent: Array[String] = []  ## hình nhà vừa dùng, để không xây hai căn giống nhau gần nhau
var _last_floors := 0


func _init() -> void:
	_rng.seed = 1975
	_decor.seed = 30
	var n := size.x * size.y
	ground.resize(n)
	solid.resize(n)
	axis.resize(n)
	_names.resize(n)
	for y in size.y:
		for x in size.x:
			var r := _rng.randf()
			if x >= bank_x + 6:
				_put(x, y, T.WATER2 if r < 0.15 else T.WATER)
			elif x >= bank_x:
				_put(x, y, T.SIDEWALK if x == bank_x else T.PLAZA)
			else:
				_put(x, y, T.FLOWER if r < 0.05 else (T.TUFT if r < 0.25 else T.GRASS))
	_block_off(Rect2i(bank_x + 6, 0, size.x - bank_x - 6, size.y))
	_build_roads()
	for b: Array in BLOCKS:
		var from := Vector2i(XS[b[0]], YS[b[2]]) + Vector2i(ROAD_W, ROAD_W)
		var full := Rect2i(from, Vector2i(XS[b[1]], YS[b[3]]) - from)
		blocks.append(full)
		# trước cửa Nam chợ và bên kia đường là mặt nhựa trống, người đi bộ vòng phía trong
		var walk := Rect2(full.position * TILE, full.size * TILE)
		if b[4] == "M":
			walk.size.x -= 4 * TILE
		elif b[4] == "S":
			walk = walk.grow_side(SIDE_LEFT, -SQUARE_W * TILE)
		rings.append(walk.grow(-TILE / 2.0))
	for i in BLOCKS.size():
		_build_block(i)
	_build_riverside()
	_build_bus_stops()
	_build_night_life()
	_build_sights()
	for g in gates:
		lamps = lamps.filter(func(p: Vector2) -> bool: return not Rect2(g.position * TILE, g.size * TILE).grow(20).has_point(p))
	for row: Array in _pole_rows.values():
		row.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
		poles.append(row)


func in_bounds(c: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, size).has_point(c)


func tile(c: Vector2i) -> int:
	if in_bounds(c):
		return ground[c.y * size.x + c.x]
	return T.WATER if c.x >= bank_x + 6 else T.GRASS


func is_solid(c: Vector2i) -> bool:
	return not in_bounds(c) or solid[c.y * size.x + c.x] == 1


func road_axis(c: Vector2i) -> int:
	return axis[c.y * size.x + c.x] if in_bounds(c) else 0


func is_road(c: Vector2i) -> bool:
	return road_axis(c) > 0


func is_offroad(pos: Vector2) -> bool:
	return tile(Vector2i(pos / TILE)) in [T.GRASS, T.TUFT, T.FLOWER, T.FIELD]


func pixel_size() -> Vector2:
	return Vector2(size * TILE)


func district_at(pos: Vector2) -> String:
	var c := Vector2i(pos / TILE)
	if c.x >= bank_x:
		return "Bến Bạch Đằng"
	for i in blocks.size():
		if blocks[i].grow(ROAD_W / 2).has_point(c):  # đứng nửa đường bên nào tính khu bên đó
			return BLOCKS[i][5]
	return "Quận 1"


## Tên đường đang đứng, rỗng nếu không ở trên đường.
func street_at(pos: Vector2) -> String:
	return _street(Vector2i(pos / TILE))


## Tên con đường gần nhất, dùng để chỉ chỗ xe đậu trong hẻm hay trên vỉa hè.
func street_near(pos: Vector2) -> String:
	var c := Vector2i(pos / TILE)
	for r in 40:
		for k in range(-r, r + 1):
			for d: Vector2i in [Vector2i(k, r), Vector2i(k, -r), Vector2i(r, k), Vector2i(-r, k)]:
				if is_road(c + d):
					return _street(c + d)
	return district_at(pos)


## Chỗ trống trên vỉa hè gần p để đậu xe, chừa cây, cột đèn, trạm xe buýt và các xe khác.
func parking_spot(p: Vector2, others: Array) -> Vector2:
	var best := p
	var best_d := INF
	var c := Vector2i(p / TILE)
	for y in range(c.y - 32, c.y + 33):
		for x in range(c.x - 32, c.x + 33):
			var at := Vector2(x + 0.5, y + 0.5) * TILE
			var d := at.distance_to(p)
			if d < 20.0 or d >= best_d:
				continue
			# xe đậu dọc trục x nên cần cả dải ô ngang là vỉa hè
			if not range(-1, 2).all(func(k: int) -> bool: return tile(Vector2i(x + k, y)) == T.SIDEWALK and not is_solid(Vector2i(x + k, y))):
				continue
			if others.any(func(v: Dictionary) -> bool: return (v.pos as Vector2).distance_to(at) < 46.0) or parked.any(func(q: Vector2) -> bool: return q.distance_to(at) < 34.0) \
				or trunks.any(func(q: Vector2) -> bool: return q.distance_to(at) < 28.0) or stops.any(func(s: Dictionary) -> bool: return s.at.distance_to(at) < 90.0) \
				or buildings.any(func(b: Building) -> bool: return b.door.distance_to(at) < 18.0):
				continue
			best = at
			best_d = d
	return best


func _street(c: Vector2i) -> String:
	return ROADS[_road_at(c)][4] if is_road(c) else ""


func _road_at(c: Vector2i) -> int:
	return _names[c.y * size.x + c.x] - 1


## Tâm giao lộ, dùng cho xe cộ.
func crossing(n: Vector2i) -> Vector2:
	return (Vector2(XS[n.x], YS[n.y]) + Vector2.ONE * ROAD_W / 2.0) * TILE


## Chiều cao công trình (đơn vị bản đồ), dùng để đổ bóng xuống đất.
static func height_of(sprite: String) -> float:
	if sprite.begins_with("nha_"):
		return 25.0 + (int(sprite.split("_")[2]) - 1) * 21.0
	if sprite.begins_with("tower"):
		return 100.0
	if sprite.begins_with("apt"):
		return 90.0
	return {"market": 38.0, "cathedral": 70.0, "palace": 54.0, "opera": 58.0, "city_hall": 48.0, "bitexco": 130.0,
		"post_office": 58.0, "museum": 50.0, "college": 50.0,
		"shop_station": 38.0, "shop_quan_nhau": 30.0, "shop_lai_rai": 30.0, "shop_hai_san": 30.0, "shop_cf_vuon": 26.0, "shop_cf_kinh": 68.0, "shop_nha_hang": 60.0, "shop_bep_que": 60.0}.get(sprite, 34.0 if sprite.begins_with("house") else 58.0)


func of_kind(kinds: Array) -> Array[Building]:
	return buildings.filter(func(b: Building) -> bool: return b.kind in kinds)


func _put(x: int, y: int, t: int) -> void:
	ground[y * size.x + x] = t


func _fill(r: Rect2i, t: int) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			_put(x, y, t)


func _mark_solid(r: Rect2i) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			solid[y * size.x + x] = 1


func _block_off(r: Rect2i) -> void:
	_mark_solid(r)
	solids.append(r)


# ---------- Đường sá ----------
func _build_roads() -> void:
	for i in ROADS.size():
		var r: Array = ROADS[i]
		var along_x: bool = r[0] == "h"
		var cuts := XS if along_x else YS
		var from := Vector2i(cuts[r[2]], YS[r[1]]) if along_x else Vector2i(XS[r[1]], cuts[r[2]])
		var length: int = cuts[r[3]] - cuts[r[2]] + ROAD_W
		var area := Rect2i(from, Vector2i(length, ROAD_W) if along_x else Vector2i(ROAD_W, length))
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				axis[y * size.x + x] |= 1 if along_x else 2
				_names[y * size.x + x] = i + 1
		var step := Vector2i.RIGHT if along_x else Vector2i.DOWN
		for k in range(r[2], r[3]):
			var node := Vector2i(k, r[1]) if along_x else Vector2i(r[1], k)
			exits.get_or_add(node, []).append(step)
			exits.get_or_add(node + step, []).append(-step)
	for y in size.y:
		for x in size.x:
			var c := Vector2i(x, y)
			match road_axis(c):
				1: _put(x, y, T.CROSS_H if road_axis(c + Vector2i.LEFT) == 3 or road_axis(c + Vector2i.RIGHT) == 3 else (T.DASH_H if YS.has(y - 2) else (T.LANE_H if YS.has(y - 1) or YS.has(y - 4) else T.ROAD)))
				2: _put(x, y, T.CROSS_V if road_axis(c + Vector2i.UP) == 3 or road_axis(c + Vector2i.DOWN) == 3 else (T.DASH_V if XS.has(x - 2) else (T.LANE_V if XS.has(x - 1) or XS.has(x - 4) else T.ROAD)))
				3: _put(x, y, T.ROAD)
	for node: Vector2i in exits:
		var c := Vector2i(XS[node.x], YS[node.y])
		if road_axis(c) != 3:
			continue
		var below: bool = exits[node].has(Vector2i.DOWN)
		var ahead: bool = exits[node].has(Vector2i.RIGHT)
		var at := Vector2(c * TILE) - Vector2(8, 8)  # góc xa camera, ít bị nhà che
		if exits[node].size() > 2:
			signals.append(node)
		signs.append([at, _street(c + Vector2i(ROAD_W + 1 if ahead else -2, 1)), _street(c + Vector2i(1, ROAD_W + 1 if below else -2))])


# ---------- Dựng từng khối phố ----------
func _build_block(index: int) -> void:
	var info: Array = BLOCKS[index]
	var full := blocks[index]
	var i := full.grow(-1)
	_block = full
	_type = info[4]
	_alley_no = 0
	for x in range(full.position.x, full.end.x):
		_put(x, full.position.y, T.SIDEWALK)
		_put(x, full.end.y - 1, T.SIDEWALK)
	for y in range(full.position.y, full.end.y):
		_put(full.position.x, y, T.SIDEWALK)
		_put(full.end.x - 1, y, T.SIDEWALK)
	var from := Vector2(full.position * TILE)
	var w := full.size.x * TILE
	var h := full.size.y * TILE
	var across := maxi(1, roundi(w / 176.0))
	for k in across + 1:
		for y: int in [13, h - 3]:
			lamps.append(from + Vector2(lerpf(46, w - 46, float(k) / across), y))
	var down := maxi(1, roundi(h / 190.0))
	for k in range(1, down):
		for x: int in [8, w - 8]:
			lamps.append(from + Vector2(x, float(h) * k / down))
	if _type in ["R", "F", "A"]:
		var row: Array = _pole_rows.get_or_add(full.end.y, [])
		for x: int in [74, w - 74]:
			row.append(from + Vector2(x, h - 2))
	if not _type in ["W", "H"]:
		for x in range(48, w - 40, 96):  # cây trên vỉa hè phía bắc, thưa cho dễ thấy mặt đường
			if _decor.randf() < 0.55:
				trees.append(Vector3(from.x + x, from.y + 9, [0, 3, 5, 5][_decor.randi() % 4]))
	match _type:
		"P": _build_park(i, info[5] == "Công viên Tao Đàn")
		"D": _build_cathedral(i)
		"I": _build_palace(i)
		"O": _build_opera(i, info[6])
		"H": _build_city_hall(i)
		"W": _build_walking_street(i)
		"M": _build_market(i)
		"S": _build_square(i, info[6])
		"B":
			_garden(i)
			_landmark("Bảo tàng Thành phố", "sight", "museum", Rect2i(i.get_center() - Vector2i(4, 1), Vector2i(8, 5)), "65 Lý Tự Trọng")
			_fill(Rect2i(i.get_center() + Vector2i(-4, 4), Vector2i(8, i.end.y - i.get_center().y - 4)), T.PLAZA)
		"K":
			_houses(Rect2i(i.position, Vector2i(i.size.x - 10, i.size.y)), info[6])
			_fill(Rect2i(i.end.x - 10, i.position.y, 10, i.size.y), T.PLAZA)
			_landmark("Trường Cao đẳng Cao Thắng", "sight", "college", Rect2i(i.end - Vector2i(9, 8), Vector2i(8, 5)), "65 Huỳnh Thúc Kháng")
		"T":
			_houses(Rect2i(i.position, Vector2i(i.size.x - 9, i.size.y)), info[6])
			_fill(Rect2i(i.end.x - 9, i.position.y, 9, i.size.y), T.PLAZA)
			_landmark("Tháp Bitexco", "sight", "bitexco", Rect2i(i.end - Vector2i(7, 6), Vector2i(6, 6)), "2 Hồ Tùng Mậu")
		_: _houses(i, info[6])


## Lấp một vùng bằng các dãy nhà quay mặt về phía +y, giữa hai dãy là hẻm rộng 3 ô.
## Dãy ngoài cùng là mặt tiền, quán xá nằm ở đó. Nhà to nhỏ cao thấp xen kẽ; dãy trong cùng và căn đầu
## phía tây giữ thấp để không che con đường nằm sau lưng.
func _houses(area: Rect2i, shops: Array) -> void:
	var paved := _type in ["C", "N", "O", "H"]
	if _type != "V":
		_fill(area, T.PLAZA if paved else T.PATH)
	var queue := shops.filter(func(s: Array) -> bool: return s[1] != "home")
	var homes := shops.filter(func(s: Array) -> bool: return s[1] == "home")
	@warning_ignore("integer_division")
	var rows := (area.size.y + 3) / 8
	for k in rows:
		var y := area.end.y - 5 - 8 * k
		@warning_ignore("integer_division")
		var slots := area.size.x / 3
		# chừa một căn làm lối thông vào hẻm phía sau
		var gap := 3 * _rng.randi_range(1, slots - 2) if rows > 1 and slots > 3 and k < rows - 1 else -1
		var had_gap := gap > 0
		var x := 0
		while x + 2 <= area.size.x:
			var at := Vector2i(area.position.x + x, y)
			var room := area.size.x - x
			if gap > 0 and x >= gap and room >= 3:
				if k == 0 and _type == "F":
					props.append(["stools", Vector2(at + Vector2i(1, 2)) * TILE])
				gap = -1
				x += 3
				continue
			var low := k == rows - 1 or x == 0
			var shop: Array = []
			var sprite := ""
			var width := 0
			if k == 0 and queue:
				var need := 3 if gap > 0 else 0
				for s: Array in queue:
					need += WIDE_SHOPS.get(s[2], 3)
				if WIDE_SHOPS.get(queue[0][2], 3) <= room and (room < need + 5 or _rng.randf() < 0.45):
					shop = queue.pop_front()
			elif k == 1 and homes and x > 5 and room >= 3:
				shop = homes.pop_back()
			if shop:
				width = WIDE_SHOPS.get(shop[2], 3) if shop.size() > 2 else 3
			elif _type == "V":
				if room < 5:
					break
				width = 5
				sprite = _fresh("house_", 8)
			elif room >= 8 and _type == "A" and not low and (k > 0 or x >= 6):
				width = 8
				sprite = _fresh("apt_", 4)
			elif room >= 8 and _type in ["C", "O", "H"] and not low and k > 0 and _rng.randf() < 0.55:
				width = 8
				sprite = _fresh("tower_", 4)
			else:
				var pick := _pick_house(room, 2 if low or _type == "N" else 4)
				width = pick[0]
				sprite = pick[1]
			_house(Rect2i(at, Vector2i(width, 5)), k, shop, sprite)
			if k == 0 and width in [3, 4] and _decor.randf() < 0.45:
				parked.append(Vector2(at + Vector2i(0, 5)) * TILE + Vector2(0, 5))
			if k > 0 and not paved and _decor.randf() < 0.3:
				props.append(["planter" if _decor.randf() < 0.6 else "crates", Vector2(at + Vector2i(0, 5)) * TILE + Vector2(0, 5)])
			x += width + (1 if _type == "V" else (2 if width == 8 else 0))
		if k > 0:
			for lamp_x in range(6, area.size.x - 3, 10):
				lamps.append(Vector2(area.position.x + lamp_x, y + 5) * TILE + Vector2(0, 4))
			if k == 1 and _type in ["R", "F"] and had_gap:  # một đầu hẻm là ngõ cụt
				_wall(Rect2i(area.position.x if blocks.find(_block) % 2 else area.end.x - 1, y + 5, 1, 3))
	unplaced.append_array(queue + homes)


## Bốc một mẫu chưa dùng gần đây.
func _fresh(prefix: String, count: int) -> String:
	var options: Array[String] = []
	for i in count:
		if not "%s%d" % [prefix, i] in _recent.slice(-mini(count - 1, 5)):
			options.append("%s%d" % [prefix, i])
	return _remember(options[_rng.randi() % options.size()])


func _remember(sprite: String) -> String:
	_recent.append(sprite)
	if _recent.size() > 9:
		_recent.pop_front()
	return sprite


## [bề ngang, hình]: khác 9 căn vừa xây và khác số tầng với căn sát bên.
func _pick_house(room: int, top: int) -> Array:
	var options: Array = []
	for strict: bool in [true, false]:  # hết lựa chọn thì cho phép bằng tầng với căn bên cạnh
		for n: Array in NHA:
			if n[0] > room or room - n[0] == 1 or n[1] > top or (strict and n[1] == _last_floors):
				continue
			for i: int in n[2]:
				var key := "nha_%d_%d_%d" % [n[0], n[1], i]
				if not key in _recent:
					options.append([n[0], key, n[1]])
		if options:
			break
	var pick: Array = options[_rng.randi() % options.size()]
	_last_floors = pick[2]
	_remember(pick[1])
	return pick


func _garden(area: Rect2i) -> void:
	_scatter(area, 5, [])


## Rải cây trên phần còn là cỏ, tránh các vùng cho trước.
func _scatter(area: Rect2i, step: int, avoid: Array) -> void:
	for y in range(area.position.y + 1, area.end.y - 1, step):
		for x in range(area.position.x + 1, area.end.x - 1, step):
			var c := Vector2i(x + _decor.randi() % (step - 1), y + _decor.randi() % (step - 1))
			if not area.has_point(c) or is_solid(c) or not tile(c) in [T.GRASS, T.TUFT, T.FLOWER] or avoid.any(func(r: Rect2i) -> bool: return r.has_point(c)):
				continue
			var roll := _decor.randf()
			if roll < 0.78:
				_tree(Vector2(c) + Vector2(0.5, 0.5), [0, 0, 1, 2, 3, 5][_decor.randi() % 6])
			elif roll < 0.92:
				props.append(["bush", (Vector2(c) + Vector2(0.5, 0.5)) * TILE])


func _build_park(i: Rect2i, pond: bool) -> void:
	var mid := i.get_center()
	_fill(Rect2i(mid.x - 1, i.position.y, 2, i.size.y), T.PATH)
	if i.size.x >= i.size.y:
		_fill(Rect2i(i.position.x, mid.y - 1, i.size.x, 2), T.PATH)
	for y in range(i.position.y + 6, i.end.y - 4, 13):
		_fill(Rect2i(i.position.x, y, i.size.x, 2), T.PATH)
		for x: float in [mid.x - 3.0, mid.x + 3.0]:
			props.append(["bench", Vector2(x, y - 0.2) * TILE])
	if pond:
		var water := Rect2i(mid + Vector2i(6, -5), Vector2i(12, 3))
		_fill(water, T.WATER)
		_block_off(water)
	_scatter(i, 4, [])


## Nhà thờ nằm đúng trục đường Đồng Khởi, mặt quay về đông nam; Bưu điện và đường sách ở phía đông bắc.
func _build_cathedral(i: Rect2i) -> void:
	_fill(i, T.PLAZA)
	_fill(Rect2i(i.position + Vector2i(1, 31), Vector2i(38, 9)), T.GRASS)
	_landmark("Nhà thờ Đức Bà", "sight", "cathedral", Rect2i(i.position + Vector2i(2, 19), Vector2i(15, 9)), "1 Công xã Paris", true)
	_landmark("Bưu Điện Thành Phố", "parcel", "post_office", Rect2i(i.position + Vector2i(10, 5), Vector2i(15, 7)), "2 Công xã Paris")
	var statue := Rect2i(i.position + Vector2i(21, 22), Vector2i(2, 2))
	_fill(statue.grow(1), T.FLOWER)
	_block_off(statue)
	props.append(["statue", Vector2(statue.get_center()) * TILE])
	for k in 4:  # đường sách
		for x: float in [28.2, 32.4]:
			props.append(["book_stall", (Vector2(i.position) + Vector2(x, 2.2 + k * 4.4)) * TILE])
	for p: Vector2 in [Vector2(1.5, 2), Vector2(1.5, 7), Vector2(5, 3), Vector2(5, 12), Vector2(36, 2), Vector2(36, 9), Vector2(36, 16)]:
		_tree(Vector2(i.position) + p, 0)
	for p: Vector2 in [Vector2(15, 29), Vector2(21, 29), Vector2(24, 26)]:
		props.append(["bench", (Vector2(i.position) + p) * TILE])
	_scatter(Rect2i(i.position + Vector2i(1, 31), Vector2i(38, 9)), 5, [])
	# mảng xanh giữa quảng trường và đường Nguyễn Du
	var green := Rect2i(i.position + Vector2i(28, 20), Vector2i(11, 9))
	_fill(green, T.GRASS)
	_scatter(green, 4, [])


## Khuôn viên Dinh Độc Lập: cổng chính nhìn thẳng ra đường Lê Duẩn, thảm cỏ hình bầu dục, dinh ở giữa.
func _build_palace(i: Rect2i) -> void:
	var cx := XS[2] + 3
	var oval := Vector2(cx, i.position.y + 15)
	lawn = Vector4(oval.x, oval.y, 15, 11) * TILE
	for y in range(i.position.y, i.end.y):
		for x in range(i.position.x, i.end.x):
			var d := ((Vector2(x + 0.5, y + 0.5) - oval) / Vector2(15, 11)).length()
			if d < 1.0:
				_put(x, y, T.PATH if d > 0.78 else T.GRASS)
	var house := Rect2i(cx - 10, i.position.y + 30, 20, 7)
	_fill(Rect2i(cx - 3, i.position.y, 6, 4), T.PATH)
	_fill(house.grow(2), T.PLAZA)
	_fill(Rect2i(cx - 3, house.end.y, 6, i.end.y - house.end.y), T.PATH)
	for x: int in [cx - 9, cx + 4]:
		_fill(Rect2i(x, house.end.y + 3, 5, 2), T.FLOWER)
	_landmark("Dinh Độc Lập", "sight", "palace", house, "135 Nam Kỳ Khởi Nghĩa")
	var pool := Rect2i(cx - 1, int(oval.y) - 1, 3, 3)
	_block_off(pool)
	props.append(["fountain", Vector2(pool.position * TILE) + Vector2(32, 32)])
	for k in 5:  # cờ hai bên sân trước mặt dinh
		for side: int in [-1, 1]:
			props.append(["red_flag", Vector2(cx + side * (5 + k * 2.6), house.end.y + 6.2) * TILE])
	# hàng rào, chừa cổng trước và cổng sau
	for y: int in [i.position.y, i.end.y - 1]:
		gates.append(Rect2i(cx - 3, y, 6, 1))
		for r: Rect2i in [Rect2i(i.position.x, y, cx - 3 - i.position.x, 1), Rect2i(cx + 3, y, i.end.x - cx - 3, 1)]:
			_block_off(r)
			for x in range(r.position.x, r.end.x):
				fences.append(["fence_x", Vector2i(x, y)])
	for x: int in [i.position.x, i.end.x - 1]:
		_block_off(Rect2i(x, i.position.y + 1, 1, i.size.y - 2))
		for y in range(i.position.y + 1, i.end.y - 1):
			fences.append(["fence_y", Vector2i(x, y)])
	_scatter(i.grow(-1), 4, [Rect2i(cx - 15, int(oval.y) - 11, 30, 23), Rect2i(cx - 12, house.position.y - 2, 24, 18)])


## Nhà hát nằm cuối đường Lê Lợi: trước là sân gạch, hai bên là vườn hoa tròn và hàng cây, ngoài cùng là khách sạn.
func _build_opera(i: Rect2i, shops: Array) -> void:
	var cx := XS[7] + 3
	_fill(i, T.PLAZA)
	_landmark("Nhà hát Thành phố Hồ Chí Minh", "sight", "opera", Rect2i(cx - 6, i.position.y, 12, 16), "7 Công trường Lam Sơn")
	for side: int in [-1, 1]:
		var garden := Rect2i(cx + 7 if side > 0 else cx - 14, i.position.y + 1, 7, 15)
		_fill(garden, T.GRASS)
		for y: int in [4, 11]:
			var bed := garden.position + Vector2i(3, y)
			props.append(["flowerbed", Vector2(bed) * TILE + Vector2(12, 12)])
			_block_off(Rect2i(bed, Vector2i.ONE))
		for k in 4:
			_tree(Vector2(cx + side * 14.6, i.position.y + 1.5 + k * 4.2), 0)
		for k in 3:
			cars.append([(Vector2(cx + side * (8 + k * 2.4), i.end.y - 1.6)) * TILE, 6])
			_block_off(Rect2i(int(cx + side * (8 + k * 2.4) - 0.5), i.end.y - 3, 1, 2))
	_houses(Rect2i(i.position, Vector2i(cx - 17 - i.position.x, i.size.y)), shops)
	_houses(Rect2i(cx + 17, i.position.y, i.end.x - cx - 17, i.size.y), [])


## Trụ sở Ủy ban nhìn thẳng xuống phố đi bộ Nguyễn Huệ.
func _build_city_hall(i: Rect2i) -> void:
	var cy := (YS[2] + YS[3] + ROAD_W) / 2
	_houses(Rect2i(i.position, Vector2i(i.size.x, cy - 12 - i.position.y)), [])
	_houses(Rect2i(i.position.x, cy + 12, i.size.x, i.end.y - cy - 12), [])
	_landmark("Ủy ban Nhân dân Thành phố", "sight", "city_hall", Rect2i(i.end.x - 6, cy - 10, 6, 20), "86 Lê Thánh Tôn", true)
	_fill(Rect2i(i.position.x, cy - 11, 12, 1), T.PATH)
	_scatter(Rect2i(i.position.x, cy - 10, 11, 20), 4, [])


func _build_walking_street(i: Rect2i) -> void:
	_fill(i, T.PLAZA)
	var mid := i.get_center()
	props.append(["fountain", Vector2(mid) * TILE + Vector2(16, 16)])
	_block_off(Rect2i(mid - Vector2i(1, 1), Vector2i(3, 3)))
	for x in range(i.position.x + 2, i.end.x - 3, 7):
		if absi(x + 1 - mid.x) < 4:
			continue
		for y: int in [i.position.y, i.end.y - 1]:
			_fill(Rect2i(x, y, 3, 1), T.FLOWER)
		_tree(Vector2(x + 1.5, i.position.y + 0.6), 4)
		props.append(["bench", Vector2(x + 1.5, i.end.y - 1.6) * TILE])


## Chợ Bến Thành chiếm gần trọn khối phố, bốn phía là đường; tháp đồng hồ cửa Nam quay về phía Lê Lợi.
func _build_market(i: Rect2i) -> void:
	_fill(i, T.PLAZA)
	var hall := Rect2i(i.position + Vector2i(1, 2), Vector2i(18, 22))
	_landmark("Chợ Bến Thành", "goods", "market", hall, "Cửa Nam, Lê Lợi", true)
	for y: float in [3.0, 21.0]:
		props.append(["stools", (Vector2(i.position) + Vector2(20.2, y)) * TILE])
	for y: float in [8.5, 17.5]:
		props.append(["flags", (Vector2(i.position) + Vector2(20.2, y)) * TILE])
	for p: Vector2 in [Vector2(20.4, 6), Vector2(20.4, 24.6)]:
		props.append(["crates", (Vector2(i.position) + p) * TILE])
	for x in range(6, 19, 2):  # dãy xe máy gửi dọc hông chợ
		parked.append((Vector2(i.position) + Vector2(x + 1.0, 25.0)) * TILE)
	props.append(["tarp", (Vector2(i.position) + Vector2(3, 25)) * TILE])
	# từ hiên chợ ra Lê Lợi là mặt đường nhựa trống
	_fill(Rect2i(i.end.x - 3, _block.position.y + 3, 4, _block.size.y - 6), T.SQUARE)
	lamps = lamps.filter(func(p: Vector2) -> bool: return tile(Vector2i(p / TILE)) != T.SQUARE)
	for k in [0, 1, 2, 7, 8, 9]:
		_rail(Vector2(_block.end.x - 0.3, _block.position.y + 4 + k * 2))


## Công trường Quách Thị Trang (example/benthanh.png): mặt nhựa rộng nối liền với Lê Lợi, dải phân cách đỏ trắng,
## đảo cây có bảng quảng cáo; phía trong là khách sạn và nhà hàng.
func _build_square(i: Rect2i, shops: Array) -> void:
	var x0 := _block.position.x
	_fill(Rect2i(x0, i.position.y, SQUARE_W, i.size.y), T.PLAZA)
	_fill(Rect2i(x0, _block.position.y + 3, SQUARE_W - 1, _block.size.y - 6), T.SQUARE)
	_fill(Rect2i(x0 + SQUARE_W - 1, _block.position.y, 2, _block.size.y), T.SIDEWALK)
	lamps = lamps.filter(func(p: Vector2) -> bool: return tile(Vector2i(p / TILE)) != T.SQUARE)
	trees = trees.filter(func(t: Vector3) -> bool: return tile(Vector2i(Vector2(t.x, t.y) / TILE)) != T.SQUARE)
	for k in 10:
		if k != 4 and k != 5:
			_rail(Vector2(x0 + 1.4, _block.position.y + 5 + k * 2))
	var island := Rect2i(x0 + 4, _block.position.y + 9, 3, 9)
	_fill(island, T.GRASS)
	_block_off(island)
	props.append(["billboard", Vector2(island.position.x + 1.5, island.position.y + 2) * TILE])
	for k in 3:
		trees.append(Vector3((island.position.x + 1.5) * TILE, (island.position.y + 4.2 + k * 1.9) * TILE, 4))
	for k in 5:  # taxi chờ khách
		cars.append([Vector2(x0 + 8.7, _block.position.y + 6 + k * 3.6) * TILE, 2])
		_block_off(Rect2i(x0 + 8, int(_block.position.y + 5 + k * 3.6), 1, 2))
	for y in range(_block.position.y + 6, _block.end.y - 5, 8):
		trees.append(Vector3((x0 + SQUARE_W - 0.4) * TILE, y * TILE, 5))
	_type = "A"
	_houses(Rect2i(x0 + SQUARE_W + 1, i.position.y, i.end.x - x0 - SQUARE_W - 1, i.size.y), shops)


func _rail(at: Vector2) -> void:
	props.append(["barrier", at * TILE])
	rails.append(Rect2(at * TILE - Vector2(1.5, 16), Vector2(3, 32)))


## Đặt trạm xe buýt trên các đường chính: chỗ vỉa hè không có cửa nhà, cách xa giao lộ và cách nhau.
func _build_bus_stops() -> void:
	const BAY := 8  # ô, bội của 4 để hoa văn dưới đường khép kín
	var nodes := exits.keys()
	nodes.sort()
	for node: Vector2i in nodes:
		for dir: Vector2i in exits[node]:
			var from := crossing(node)
			var length := from.distance_to(crossing(node + dir))
			var right := Vector2(-dir.y, dir.x)
			if length < 300.0 or not _street(Vector2i((from + Vector2(dir) * length / 2) / TILE)) in MAIN_STREETS:
				continue
			var mid := from + Vector2(dir) * length / 2
			for shift: int in [0, 4, -4, 8, -8]:
				var c := Vector2i(mid / TILE) + dir * shift
				var first := Vector2i(snappedi(c.x, 4) - 4, c.y) if dir.x else Vector2i(c.x, snappedi(c.y, 4) - 4)
				var at := Vector2(first * TILE) + Vector2(absi(dir.x), absi(dir.y)) * BAY * TILE / 2.0
				at = Vector2(at.x, from.y) + right * 34 if dir.x else Vector2(from.x, at.y) + right * 34
				var reach := (at - from).dot(Vector2(dir))
				if reach < 150.0 or length - reach < 150.0 or stops.any(func(s: Dictionary) -> bool: return s.at.distance_to(at) < 460.0):
					continue
				var walk := Vector2i((at + right * 22) / TILE)  # ô vỉa hè ngang giữa trạm
				var tiles := Rect2i(walk - Vector2i(3, 0), Vector2i(6, 1)) if dir.x else Rect2i(walk - Vector2i(0, 3), Vector2i(1, 6))
				var area := Rect2(tiles.position * TILE, tiles.size * TILE)
				if tile(tiles.position) == T.SQUARE or tile(tiles.end - Vector2i.ONE) == T.SQUARE:
					continue
				if not in_bounds(tiles.position) or not in_bounds(tiles.end) or _touches_solid(tiles) \
						or buildings.any(func(b: Building) -> bool: return b.door.distance_to(area.get_center()) < 66.0):
					continue
				var axis_x := dir.x != 0
				for k in BAY:
					var p := first + (Vector2i(k, 0) if axis_x else Vector2i(0, k))
					for out: int in [26, 42]:
						var t := Vector2i(((Vector2(p.x * TILE + 8, from.y) if axis_x else Vector2(from.x, p.y * TILE + 8)) + right * out) / TILE)
						_put(t.x, t.y, T.BUS_H if axis_x else T.BUS_V)
				var back := (right.x + right.y) > 0  # trạm nằm phía gần camera thì thấy lưng
				var depth := 13.4 if back else 2.6
				var panel := Rect2(area.position + (Vector2(2, depth - 2) if axis_x else Vector2(depth - 2, 2)), Vector2(92, 4) if axis_x else Vector2(4, 92))
				var stop := {node = node, at = at, dir = dir, along = reach - length, tiles = tiles, panel = panel, boarded = -999.0,
					sprite = ("shelter_b" if back else "shelter") + ("" if axis_x else ("e" if back else "_e"))}
				stops.append(stop)
				stop_on[[node + dir, dir]] = stop
				# dọn cây, cột đèn, đồ đạc vướng chỗ trạm
				var clear := area.grow(14)
				trees = trees.filter(func(t: Vector3) -> bool: return not clear.has_point(Vector2(t.x, t.y)))
				trunks = trunks.filter(func(t: Vector2) -> bool: return not clear.has_point(t))
				lamps = lamps.filter(func(t: Vector2) -> bool: return not area.grow(3).has_point(t))
				parked = parked.filter(func(t: Vector2) -> bool: return not clear.has_point(t))
				props = props.filter(func(t: Array) -> bool: return not area.grow(6).has_point(t[1]))
				break


## Vỉa hè về chiều tối: cà phê cóc, bàn nhậu, xe đẩy đồ ăn. Sáng sớm cũng có vài bàn cà phê.
func _build_night_life() -> void:
	for i in blocks.size():
		var kind: String = BLOCKS[i][4]
		var full := blocks[i]
		var chance: float = {"F": 0.95, "R": 0.75, "N": 0.8, "C": 0.6, "A": 0.65, "O": 0.5, "K": 0.6, "T": 0.6, "P": 0.45, "S": 0.5, "M": 0.0, "W": 0.0}.get(kind, 0.0)
		for x in range(full.position.x * TILE + 34, full.end.x * TILE - 30, 38):
			if _decor.randf() < chance:
				_stall(Vector2(x + _decor.randf_range(-6, 6), full.end.y * TILE - 10), kind)
	var market := blocks[BLOCKS.find_custom(func(b: Array) -> bool: return b[4] == "M")]
	for k in 9:  # chợ đêm trước chợ Bến Thành
		_stall(Vector2(market.end.x * TILE - 24, market.position.y * TILE + 40 + k * 42), "M")
	for i in blocks.size():
		if BLOCKS[i][4] == "W":  # phố đi bộ
			for x in range(blocks[i].position.x + 4, blocks[i].end.x - 3, 3):
				for y: float in [0.3, 0.72]:
					if _decor.randf() < 0.85:
						_stall(Vector2(x * TILE, (blocks[i].position.y + blocks[i].size.y * y) * TILE), "W")
	for y in range(20, size.y - 20, 9):  # bờ sông
		if _decor.randf() < 0.6:
			_stall(Vector2(bank_x + 2.4, y) * TILE, "W")


## Chỗ khách du lịch tụ tập ở các địa danh. Tọa độ tính theo ô.
func _build_sights() -> void:
	var by := {}
	for b in buildings:
		by[b.sprite] = b
	var church: Rect2i = by.cathedral.tiles
	var mid := church.position.y + church.size.y / 2.0
	_sight(Rect2(church.end.x + 1.2, mid - 6, 11, 12), Vector2(church.end.x, mid), "Nhà thờ xây từ năm 1877 nha cả đoàn!",
		[[church.end.x + 7.6, mid - 4.6, church.end.x + 2.6, mid - 3.2], [church.end.x + 7.6, mid + 4.8, church.end.x + 2.6, mid + 3.2], [church.end.x + 10.5, mid + 1.8, church.end.x + 7.0, mid + 2.2]], [2, 2, 3, 1, 4, -6, -1])
	var post: Rect2i = by.post_office.tiles
	var px := post.position.x + post.size.x / 2.0
	_sight(Rect2(post.position.x + 2.5, post.end.y + 1.2, post.size.x + 1.5, 4.6), Vector2(px, post.end.y), "Bưu điện này hơn trăm tuổi rồi đó!",
		[[px - 2, post.end.y + 5.6, px - 2.4, post.end.y + 2.0], [px + 3.4, post.end.y + 5.6, px + 3, post.end.y + 2.2], [px + 8, post.end.y + 5.4, px + 7, post.end.y + 2]], [2, 3, 2, 1, 1, -6, -1])
	var market: Rect2i = by.market.tiles
	var my := market.position.y + market.size.y / 2.0
	_sight(Rect2(market.end.x + 0.6, my - 8, 4.4, 16), Vector2(market.end.x, my), "Chợ Bến Thành đó, nhớ trả giá nha!",
		[[market.end.x + 4.6, my - 4.4, market.end.x + 1.3, my - 3], [market.end.x + 4.6, my + 4.6, market.end.x + 1.3, my + 3.2]], [2, 3, 2, 1, 2, -5])
	var opera: Rect2i = by.opera.tiles
	var ox := opera.position.x + opera.size.x / 2.0
	_sight(Rect2(ox - 7, opera.end.y + 0.5, 14, 3.6), Vector2(ox, opera.end.y), "Nhà hát kiểu Pháp, tối nay có À Ố Show!",
		[[ox - 2.6, opera.end.y + 3.8, ox - 3, opera.end.y + 1], [ox + 3.4, opera.end.y + 3.8, ox + 3, opera.end.y + 1]], [2, 3, 2, 1, -1])
	var palace: Rect2i = by.palace.tiles
	var cx := palace.position.x + palace.size.x / 2.0
	_sight(Rect2(cx - 9, palace.end.y + 0.8, 18, 5), Vector2(cx, palace.end.y), "Dinh Độc Lập, đoàn mình chụp hình ở đây nha!",
		[[cx - 1, palace.end.y + 5.2, cx - 1.4, palace.end.y + 1.8], [cx + 6, palace.end.y + 5.2, cx + 5.4, palace.end.y + 1.8]], [2, 3, 1, 4, -6])
	var hall: Rect2i = by.city_hall.tiles
	var hy := hall.position.y + hall.size.y / 2.0
	var x0: float = XS[6] + ROAD_W + 1.2
	_sight(Rect2(x0, hy - 3.2, 8, 6.4), Vector2(hall.end.x, hy), "Phía trước là trụ sở Ủy ban Thành phố!", [[x0 + 5, hy - 1.6, x0 + 1, hy - 1.2], [x0 + 5.6, hy + 2, x0 + 1.4, hy + 1.6]], [2, 2, 3, 1])
	_sight(Rect2(bank_x + 1, 62, 4.4, 22), Vector2(by.bitexco.tiles.get_center()), "Đứng đây thấy tháp Bitexco là đẹp nhất!", [[bank_x + 4.8, 73, bank_x + 1.6, 74]], [2, 2, 1])


func _sight(area: Rect2, look: Vector2, says: String, shots: Array, groups: Array) -> void:
	var slots: Array[Dictionary] = []
	for s: Array in shots:
		slots.append({cam = Vector2(s[0], s[1]) * TILE, sub = Vector2(s[2], s[3]) * TILE})
	sights.append({area = Rect2(area.position * TILE, area.size * TILE), look = look * TILE, says = says, slots = slots, groups = groups})


func _stall(at: Vector2, kind: String) -> void:
	if is_solid(Vector2i(at / TILE)) or stops.any(func(s: Dictionary) -> bool: return s.at.distance_to(at) < 76.0) \
			or parked.any(func(p: Vector2) -> bool: return p.distance_to(at) < 18.0) or lamps.any(func(p: Vector2) -> bool: return p.distance_to(at) < 14.0) \
			or stalls.any(func(s: Array) -> bool: return s[1].distance_to(at) < 34.0) or buildings.any(func(b: Building) -> bool: return b.kind != "resident" and b.door.distance_to(at) < 26.0):
		return
	for n: Dictionary in Npcs.LIST:
		if Npcs.position_of(n).distance_to(at) < 34.0:
			return
	var roll := _decor.randf()
	if kind == "M" or roll < 0.22:
		stalls.append(["xe_dem_%d" % (_decor.randi() % 4), at, 16.5 + _decor.randf(), 23.0 + _decor.randf()])
	elif roll < 0.55 and not kind in ["W", "P"]:
		stalls.append(["ban_nhau_%d" % (_decor.randi() % 3), at, 17.5 + _decor.randf(), 23.0 + _decor.randf()])
	else:
		stalls.append(["ca_phe_%d" % (_decor.randi() % 3), at, 6.0 if _decor.randf() < 0.35 else 16.5 + _decor.randf(), 22.5 + _decor.randf()])


func _touches_solid(r: Rect2i) -> bool:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if is_solid(Vector2i(x, y)):
				return true
	return false


func _build_riverside() -> void:
	for y in range(3, size.y - 2, 4):
		var at := Vector2(bank_x + 2, y) * TILE
		trees.append(Vector3(at.x + 8, at.y + 14, 4))
		trunks.append(at + Vector2(8, 14))
		if y % 8 == 3:
			lamps.append(at + Vector2(56, 30))
			props.append(["bench", at + Vector2(38, 14)])
	for k in 14:  # hàng cột cờ nhìn ra sông
		props.append(["co_%d" % (k % 5), Vector2(bank_x + 4.6, 52 + k * 2.6) * TILE])
	for k in 6:
		props.append(["boat", Vector2(bank_x + 11 + k * 3 % 5, 14 + k * 27) * TILE])


func _tree(p: Vector2, kind: int) -> void:
	trees.append(Vector3(p.x * TILE, p.y * TILE, kind))
	trunks.append(p * TILE)


func _wall(r: Rect2i) -> void:
	walls.append(r)
	_block_off(r)


func _house(tiles: Rect2i, row: int, shop: Array, sprite: String) -> void:
	var d := Building.new()
	d.kind = "resident"
	d.name = "%s %s" % [TITLES[_rng.randi() % TITLES.size()], NAMES[_rng.randi() % NAMES.size()]]
	d.tiles = tiles
	var street := _street(Vector2i(tiles.position.x, _block.end.y + 1))
	if row == 0 and tiles.end.y == _block.end.y - 1:
		d.address = "%d %s" % [tiles.position.x + 1, street]
	else:
		_alley_no += 1
		d.address = "hẻm %d/%d %s" % [_block.position.x + 3, _alley_no, street]
	d.sprite = sprite
	if shop:
		d.name = shop[0]
		d.kind = shop[1]
		d.sprite = "shop_" + shop[2] if shop.size() > 2 else d.kind
		_last_floors = 2
	_register(d)


## Công trình riêng. east = cửa chính ở phía +x thay vì +y (hình phải được vẽ bằng east() trong city_art.py).
func _landmark(title: String, kind: String, sprite: String, tiles: Rect2i, address: String, east := false) -> void:
	var d := Building.new()
	d.name = title
	d.kind = kind
	d.sprite = sprite
	d.tiles = tiles
	d.address = address
	_register(d)
	if east:
		d.door = Vector2(tiles.end.x * TILE + 7, (tiles.position.y + tiles.size.y / 2.0) * TILE)


func _register(d: Building) -> void:
	d.id = buildings.size()
	d.door = Vector2((d.tiles.position.x + d.tiles.size.x / 2.0) * TILE, d.tiles.end.y * TILE + 7)
	_mark_solid(d.tiles)
	buildings.append(d)
	if d.kind == "home":
		home = d
