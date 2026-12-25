class_name Wardrobe
## Quần áo người chơi: danh sách bán trong shop và cách nhuộm màu lên hình. Thêm món mới thì thêm một dòng ở ITEMS.

const PARTS := {"shirt": "Áo", "pants": "Quần", "hat": "Nón"}
const DEFAULT := {"shirt": "shirt_giaole", "pants": "pants_giaole", "hat": "hat_giaole"}
## Tiệm bán quần áo trên bản đồ (theo tên hình).
const SHOPS: Array[String] = ["shop_thoi_trang", "market"]
## color bỏ trống = đồ hãng phát sẵn; kind = hoa văn trong wear.gdshader với màu thứ hai color2.
const ITEMS := {
	"shirt_giaole": {part = "shirt", name = "Đồng phục Giao Lẹ", price = 0},
	"shirt_trang": {part = "shirt", name = "Áo thun trắng", price = 60_000, color = Color("f4f1e8")},
	"shirt_den": {part = "shirt", name = "Áo thun đen", price = 60_000, color = Color("3a3a46")},
	"shirt_do": {part = "shirt", name = "Áo đỏ đi bão", price = 90_000, color = Color("e0342e")},
	"shirt_soc": {part = "shirt", name = "Áo sọc thủy thủ", price = 120_000, color = Color("f4f1e8"), color2 = Color("3a5fae"), kind = 1},
	"shirt_baba": {part = "shirt", name = "Áo bà ba tím", price = 140_000, color = Color("9a5cb4")},
	"shirt_caro": {part = "shirt", name = "Áo ca rô", price = 150_000, color = Color("c8463c"), color2 = Color("3c2a34"), kind = 2},
	"shirt_hoa": {part = "shirt", name = "Áo hoa đi biển", price = 180_000, color = Color("2fa8a0"), color2 = Color("ffd24a"), kind = 3},
	"shirt_jean": {part = "shirt", name = "Áo khoác jean", price = 250_000, color = Color("6f96c4")},
	"pants_giaole": {part = "pants", name = "Quần tây hãng phát", price = 0},
	"pants_the_thao": {part = "pants", name = "Quần thể thao đỏ", price = 80_000, color = Color("c63a3a")},
	"pants_kaki": {part = "pants", name = "Quần kaki", price = 100_000, color = Color("c4a878")},
	"pants_jean": {part = "pants", name = "Quần jean xanh", price = 120_000, color = Color("4f78b0")},
	"pants_trang": {part = "pants", name = "Quần trắng", price = 130_000, color = Color("eeeae0")},
	"hat_giaole": {part = "hat", name = "Nón bảo hiểm Giao Lẹ", price = 0},
	"hat_la": {part = "hat", name = "Nón lá (lên xe tự đổi nón bảo hiểm)", price = 40_000, leaf = true},
	"hat_do": {part = "hat", name = "Nón bảo hiểm đỏ", price = 80_000, color = Color("d83a34")},
	"hat_den": {part = "hat", name = "Nón bảo hiểm đen nhám", price = 90_000, color = Color("44454f")},
	"hat_trang": {part = "hat", name = "Nón bảo hiểm trắng", price = 90_000, color = Color("f2f0ea")},
	"hat_hong": {part = "hat", name = "Nón bảo hiểm hồng", price = 100_000, color = Color("f08cb0")},
	"hat_dua": {part = "hat", name = "Nón bảo hiểm dưa hấu", price = 160_000, color = Color("57b04a"), color2 = Color("2c6a30"), kind = 1},
}

static var _mine: ShaderMaterial


## Vật liệu dùng chung cho mọi hình của người chơi: đổi đồ một lần là cả người đi bộ lẫn người ngồi xe đổi theo.
static func mine() -> ShaderMaterial:
	if _mine == null:
		_mine = material()
	return _mine


static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/wear.gdshader")
	return m


static func dress(m: ShaderMaterial, outfit: Dictionary) -> void:
	for part: String in PARTS:
		var it: Dictionary = ITEMS[outfit[part]]
		var color: Color = it.get("color", Color(0, 0, 0, 0))
		m.set_shader_parameter(part, color)
		if part != "pants":
			m.set_shader_parameter(part + "2", it.get("color2", color))
			m.set_shader_parameter(part + "_kind", it.get("kind", 0))


## Hình người đi bộ ứng với nón đang đội.
static func look(outfit: Dictionary) -> String:
	return "player_la" if ITEMS[outfit.hat].get("leaf", false) else "player"


static func sells_at(b: CityLayout.Building) -> bool:
	return b.sprite in SHOPS
