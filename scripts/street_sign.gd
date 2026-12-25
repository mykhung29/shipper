extends Node2D
## Bảng tên đường màu xanh ở góc phố: mỗi tấm nằm dọc theo con đường mang tên đó.

const HEIGHT := 58.0
const NEAR := 36.0  ## xếp lớp như thể đứng gần hơn chừng này px, để nhà sau lưng không che mất bảng
const SMALL := 0.8  ## cỡ bảng so với cỡ chữ gốc
const BLUE := Color("1f4f96")

var along_x: String
var along_y: String


func _draw() -> void:
	draw_set_transform(Vector2(0, -NEAR))
	draw_rect(Rect2(-1.5, -HEIGHT, 3, HEIGHT), Color("22222c"))
	draw_rect(Rect2(-0.5, -HEIGHT, 1, HEIGHT), Color("9a9ca4"))
	_plate(along_x, Vector2(1, 0.5), 1)
	_plate(along_y, Vector2(1, -0.5), -1)


## Viết tắt cho gọn: giữ hai chữ cuối, các chữ trước còn chữ cái đầu. Tên đầy đủ có ở góc màn hình và bản đồ lớn.
static func short(street: String) -> String:
	if street == "Cách Mạng Tháng 8":
		return "CMT8"
	var words := street.split(" ")
	var out := ""
	for i in words.size() - 2:
		out += words[i][0] + "."
	return out + " ".join(words.slice(-2))


## side = 1: tấm bảng vươn sang phải cột, -1: sang trái.
func _plate(full_name: String, along: Vector2, side: int) -> void:
	var font := UiKit.font()
	var text := short(full_name)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 8
	# đường dọc trục x chạy xuống phải, đường dọc trục y chạy lên phải
	draw_set_transform_matrix(Transform2D(along, Vector2(0, 1), Vector2(0, -HEIGHT - NEAR)) * Transform2D(0, Vector2.ONE * SMALL, 0, Vector2(2.0 if side > 0 else -w * SMALL - 2.0, 0)))
	draw_rect(Rect2(-1, -1, w + 2, 16), Color("16151f"))
	draw_rect(Rect2(0, 0, w, 14), Color("e8e4d8"))
	draw_rect(Rect2(1, 1, w - 2, 12), BLUE)
	draw_string(font, Vector2(4, 11), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
	draw_set_transform_matrix(Transform2D.IDENTITY)
