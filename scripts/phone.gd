class_name Phone
extends PanelContainer
## Điện thoại với app "Giao Lẹ": bật/tắt từng dịch vụ, bảng đơn mới, đơn đang chạy, thu nhập.

signal shop  ## bấm nút Shop

const COLORS := {"ride": Color("24425a"), "food": Color("4a2c2a"), "send": Color("2a4032")}

var _tab := "board"
var _toggle: Button
var _tabs: Dictionary = {}
var _services: Dictionary = {}
var _list := VBoxContainer.new()
var _timers: Array = []  ## [Label, order]


func _ready() -> void:
	custom_minimum_size = Vector2(420, 540)
	add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL, 22, 6, 14, UiKit.NAVY))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	var top := HBoxContainer.new()
	var title := UiKit.label("Giao Lẹ", 22, UiKit.YELLOW)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(UiKit.button("Shop", func() -> void: shop.emit(), UiKit.NAVY))
	_toggle = UiKit.button("", func() -> void: Orders.set_online(not Orders.online))
	top.add_child(_toggle)
	col.add_child(top)
	var row := HBoxContainer.new()
	for id: String in Orders.SERVICES:
		var b := UiKit.button("", Orders.toggle_service.bind(id), COLORS[id].lightened(0.12))
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.tooltip_text = "Bật / tắt nhận đơn %s" % (Orders.SERVICES[id] as String).to_lower()
		row.add_child(b)
		_services[id] = b
	col.add_child(row)
	var tabs := HBoxContainer.new()
	for t: String in ["board", "active", "income"]:
		var b := UiKit.button("", _show_tab.bind(t))
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		tabs.add_child(b)
		_tabs[t] = b
	col.add_child(tabs)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)
	Orders.changed.connect(rebuild)
	Game.minute_passed.connect(_update_timers)
	visibility_changed.connect(rebuild)
	rebuild()


func _show_tab(t: String) -> void:
	_tab = t
	rebuild()


func rebuild() -> void:
	if not visible:
		return
	_toggle.text = "● Đang bật" if Orders.online else "○ Đang tắt"
	for id: String in _services:
		var on: bool = Orders.online and Orders.services[id]
		_services[id].text = "%s %s" % ["●" if on else "○", Orders.SERVICES[id]]
		_services[id].modulate = Color.WHITE if on else Color(1, 1, 1, 0.5)
	_tabs.board.text = "Đơn mới (%d)" % Orders.board.size()
	_tabs.active.text = "Đang chạy (%d)" % Orders.active.size()
	_tabs.income.text = "Thu nhập"
	for t: String in _tabs:
		_tabs[t].modulate = Color.WHITE if t == _tab else Color(1, 1, 1, 0.55)
	_timers.clear()
	UiKit.clear(_list)
	if _tab == "income":
		_show_income()
		return
	var orders := Orders.board if _tab == "board" else Orders.active
	for o in orders:
		_list.add_child(_card(o))
	if orders.is_empty():
		var text := "Chưa nhận đơn nào.\nQua tab “Đơn mới” xem thử nhé."
		if _tab == "board":
			text = "Đang chờ đơn mới…" if Orders.online and Orders.services.values().has(true) else "Đang tắt nhận đơn.\nCứ thong thả tận hưởng thành phố."
		var l := UiKit.wrapped(text, 16, UiKit.MUTED)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_list.add_child(l)
	_update_timers()


func _show_income() -> void:
	var data := Orders.today()
	for part: Array in [["Hôm nay", data.money, data.trips], ["Tổng cộng", data.all_money, data.all_trips]]:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiKit.box(Color("262838"), 8, 2, 10))
		var col := VBoxContainer.new()
		card.add_child(col)
		var sum := 0
		var trips := 0
		for id: String in Orders.SERVICES:
			sum += part[1].get(id, 0)
			trips += part[2].get(id, 0)
		col.add_child(_pair("%s · %d chuyến" % [part[0], trips], Game.vnd(sum), 18, UiKit.YELLOW))
		for id: String in Orders.SERVICES:
			col.add_child(_pair("%s · %d chuyến" % [Orders.SERVICES[id], part[2].get(id, 0)], Game.vnd(part[1].get(id, 0)), 14, UiKit.INK))
		_list.add_child(card)


func _pair(left: String, right: String, font_size: int, color: Color) -> Control:
	var row := HBoxContainer.new()
	row.add_child(UiKit.wrapped(left, font_size))
	row.add_child(UiKit.label(right, font_size, color))
	return row


## Những dòng mô tả một đơn, tùy dịch vụ. Dùng chung cho thẻ trong app và thông báo đơn mới.
static func details(o: Dictionary) -> Array[String]:
	var shop := Game.layout.buildings[o.shop]
	var dest := Game.layout.buildings[o.dest]
	var heart := " ♥" if Game.regulars.get(o.who, 0) >= 3 else ""
	var client := Orders.client(o).name + heart
	match Orders.service_of(o):
		"ride":
			return ["Khách: %s · %s" % [client, "tiền mặt" if o.cash else "ví Lẹ"], "Đón: %s" % Orders.place_name(shop), "Đến: %s (%s)" % [Orders.place_name(dest), Game.layout.district_at(dest.door)]]
		"food":
			return ["%s, %s" % [shop.name, shop.address], "Món: " + ", ".join(o.dishes), "Giao: %s, %s%s" % [client, dest.address, " (treo ở cổng)" if o.leave else ""]]
	return ["Gửi: %s, %s" % [shop.name, shop.address], "Nhận: %s, %s" % [client, dest.address], "Kiện: %s · %s kg · %d chỗ" % [o.item, _kg(o.kg), o.slots],
		"Thu hộ COD: %s" % Game.vnd(o.cod) if o.cod else "Không thu hộ"]


static func _kg(v: float) -> String:
	return ("%.1f" % v).trim_suffix(".0").replace(".", ",")


static func heading(o: Dictionary) -> Control:
	var head := HBoxContainer.new()
	head.add_child(UiKit.wrapped("%s · %s" % [Orders.SERVICES[Orders.service_of(o)], o.code], 16))
	head.add_child(UiKit.label(Game.vnd(o.pay), 18, UiKit.YELLOW))
	return head


func _card(o: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.box(COLORS[Orders.service_of(o)], 8, 2, 9))
	card.mouse_filter = MOUSE_FILTER_PASS
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	card.add_child(col)
	col.add_child(heading(o))
	for line in details(o):
		col.add_child(UiKit.wrapped(line, 14))
	var info := UiKit.wrapped("", 14, UiKit.YELLOW if _tab == "active" else UiKit.MUTED)
	col.add_child(info)
	_timers.append([info, o])
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	col.add_child(foot)
	if _tab == "board":
		foot.add_child(UiKit.button("Từ chối", Orders.decline.bind(o.id), UiKit.SOFT))
		foot.add_child(UiKit.button("Nhận", Orders.accept.bind(o.id)))
	else:
		var guided: bool = Orders.current().id == o.id
		foot.add_child(UiKit.button("Hủy", Orders.cancel.bind(o.id), UiKit.RED))
		var b := UiKit.button("Đang dẫn đường" if guided else "Dẫn đường", func() -> void:
			Orders.focus = o.id
			Gps.pin = {}
			Orders.changed.emit())
		b.disabled = guided
		foot.add_child(b)
	return card


static func timing(o: Dictionary) -> String:
	var left := int(o.deadline - Game.minutes)
	return "còn %d phút" % left if left >= 0 else "trễ %d phút" % -left


func _update_timers() -> void:
	if not visible:
		return
	for t: Array in _timers:
		var o: Dictionary = t[1]
		if _tab == "board":
			t[0].text = "Quãng đường %s · trong %d phút" % [Gps.meters(o.tiles * CityLayout.TILE), Orders.time_limit(o)]
		else:
			t[0].text = "%s · %s" % [Orders.status(o), timing(o)]
