class_name OfferCard
extends PanelContainer
## Thông báo có đơn mới, hiện khi điện thoại đang cất. Bấm Y nhận, N từ chối;
## để yên thì thông báo tự ẩn, đơn vẫn nằm trong app.

const SECONDS := 14.0

var order: Dictionary = {}
var _col := VBoxContainer.new()
var _bar := ProgressBar.new()
var _left := 0.0


func _ready() -> void:
	custom_minimum_size.x = 380
	visible = false
	_col.add_theme_constant_override("separation", 3)
	add_child(_col)
	Orders.changed.connect(func() -> void:
		if visible and not Orders.board.any(func(o: Dictionary) -> bool: return o.id == order.id):
			hide())


func show_order(o: Dictionary) -> void:
	order = o
	_left = SECONDS
	UiKit.clear(_col)
	add_theme_stylebox_override("panel", UiKit.box(Phone.COLORS[Orders.service_of(o)], 12, 4, 12, UiKit.YELLOW))
	_col.add_child(Phone.heading(o))
	var lines := Phone.details(o)
	lines.append("Quãng đường %s · trong %d phút" % [Gps.meters(o.tiles * CityLayout.TILE), Orders.time_limit(o)])
	for i in lines.size():
		var l := UiKit.wrapped(lines[i], 14, UiKit.INK if i < lines.size() - 1 else UiKit.MUTED)
		l.custom_minimum_size.x = 350  # biết trước bề ngang thì mới tính đúng chiều cao
		_col.add_child(l)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 8
	_bar.max_value = SECONDS
	_bar.add_theme_stylebox_override("fill", UiKit.box(UiKit.YELLOW, 4, 1, 0))
	_col.add_child(_bar)
	var foot := HBoxContainer.new()
	for k: Array in [["[N] Từ chối", decline, UiKit.SOFT], ["[Y] Nhận", accept, UiKit.YELLOW]]:
		var b := UiKit.button(k[0], k[1], k[2])
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		foot.add_child(b)
	_col.add_child(foot)
	show()


func accept() -> void:
	hide()
	Orders.accept(order.id)


func decline() -> void:
	hide()
	Orders.decline(order.id)


func _process(delta: float) -> void:
	# chữ xuống dòng lúc chưa biết bề ngang làm thẻ cao vọt: co lại, giữ nguyên mép dưới
	if visible and size.y > get_combined_minimum_size().y + 1.0:
		offset_top = offset_bottom
	if visible and not Game.modal:
		_left -= delta
		_bar.value = _left
		if _left <= 0:
			hide()
