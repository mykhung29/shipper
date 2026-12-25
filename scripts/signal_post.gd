extends Node2D
## Một trụ đèn tín hiệu ở góc phải trước vạch dừng, có đếm giây như ngoài đường.

const COLORS: Array[Color] = [Color("4fe08a"), Color("ffd048"), Color("ff4a3c")]
const FOOT := 46.0

var node: Vector2i
var dir: Vector2i
var _shown := ""


func _ready() -> void:
	position = Iso.snapped_at(Game.layout.crossing(node) - Vector2(dir) * 70 + Vector2(Traffic._right(dir)) * 54)
	var unshaded := CanvasItemMaterial.new()  # ban đêm đèn vẫn sáng rõ
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unshaded
	z_index = 1  # luôn nổi trên nhà và cây, để không bao giờ dừng xe mà chẳng thấy đèn


func _process(_delta: float) -> void:
	if absf(position.x - Iso.at(Game.player_pos).x) > 800.0:
		return
	var s := Signals.state(node, dir)
	var now := "%d" % (Time.get_ticks_msec() / 500 % 2) if s == Signals.BLINK else "%d:%d" % [s, Signals.left(node, dir)]
	if now != _shown:
		_shown = now
		queue_redraw()


func _draw() -> void:
	var s := Signals.state(node, dir)
	draw_rect(Rect2(-2, -FOOT, 4, FOOT), Color("16151f"))
	draw_rect(Rect2(-1, -FOOT, 2, FOOT), Color("6c7078"))
	draw_rect(Rect2(-7, -FOOT - 38, 14, 39), Color("16151f"))
	draw_rect(Rect2(-6, -FOOT - 37, 12, 37), Color("2e303a"))
	for i in 3:  # đỏ trên, vàng giữa, xanh dưới
		var lamp := 2 - i
		var on := lamp == s or (s == Signals.BLINK and lamp == 1 and _shown == "1")
		var at := Vector2(0, -FOOT - 21 + i * 8.5)
		if on:
			draw_circle(at, 6.5, Color(COLORS[lamp], 0.35))
		draw_circle(at, 3.6, COLORS[lamp] if on else COLORS[lamp].darkened(0.72))
	if s != Signals.BLINK:
		var text := str(Signals.left(node, dir))
		var w := UiKit.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(UiKit.font(), Vector2(-w / 2, -FOOT - 27), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, COLORS[s])
