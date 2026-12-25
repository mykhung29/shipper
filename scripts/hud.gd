class_name Hud
extends CanvasLayer
## Toàn bộ giao diện trong game: thông số, điện thoại, bản đồ, bảng menu.

var player: Player
var phone := Phone.new()
var offer := OfferCard.new()
var shop := ShopPanel.new()
var _shop_panel: Control
var _trip := PanelContainer.new()  ## đơn đang chạy: việc cần làm, chỉ đường, giờ hẹn
var _trip_lines: Array[Label] = []
var _root := Control.new()
var _money: Label
var _level: Label
var _stats: Label
var _energy := ProgressBar.new()
var _fuel := ProgressBar.new()
var _fuel_row: Control
var _clock: Label
var _place: Label
var _hint: Label
var _hint_box := PanelContainer.new()
var _toasts := VBoxContainer.new()
var _phone_button: Button
var _map_panel: Control
var _map_note := UiKit.wrapped("", 14)
var _unpin: Button
var _menu: Control
var _menu_box := VBoxContainer.new()
var _menu_builder: Callable


func setup(p: Player) -> void:
	player = p
	_root.theme = UiKit.theme()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_stats()
	_build_clock()

	var hint_center := CenterContainer.new()
	hint_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_center.add_child(_hint_box)
	_place_at(hint_center, Control.PRESET_CENTER_BOTTOM, 18)
	_hint = UiKit.label("", 18)
	_hint_box.add_child(_hint)

	_toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place_at(_toasts, Control.PRESET_CENTER_TOP, 16)

	_phone_button = UiKit.button("", toggle_phone)
	_place_at(_phone_button, Control.PRESET_BOTTOM_RIGHT, 16)
	phone.visible = false
	_place_at(phone, Control.PRESET_BOTTOM_RIGHT, 66)
	phone.offset_right = -16
	phone.offset_left = -16
	_place_at(offer, Control.PRESET_BOTTOM_RIGHT, 66)
	offer.offset_right = -16
	offer.offset_left = -16
	_build_trip()

	_map_panel = _overlay()
	var map_box := PanelContainer.new()
	var map_col := VBoxContainer.new()
	map_col.add_child(CityMap.new(2.85, true))
	var foot := HBoxContainer.new()
	_map_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	foot.add_child(_map_note)
	_unpin = UiKit.button("Hủy dẫn đường", func() -> void: Gps.pin = {}, UiKit.RED)
	foot.add_child(_unpin)
	foot.add_child(UiKit.button("Đóng [M]", toggle_map, UiKit.SOFT))
	map_col.add_child(foot)
	map_box.add_child(map_col)
	_map_panel.get_child(0).add_child(map_box)
	_map_panel.gui_input.connect(_map_clicked)
	_map_panel.get_child(0).mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_col.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_shop_panel = _overlay()
	_shop_panel.get_child(0).add_child(shop)
	phone.shop.connect(func() -> void: open_shop("vehicle", "Shop trên điện thoại"))

	_menu = _overlay()
	var menu_panel := PanelContainer.new()
	menu_panel.add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL, 12, 4, 20))
	menu_panel.custom_minimum_size.x = 480
	_menu_box.add_theme_constant_override("separation", 10)
	menu_panel.add_child(_menu_box)
	_menu.get_child(0).add_child(menu_panel)

	Game.toast.connect(show_toast)
	Orders.arrived.connect(_offer)
	Orders.ask.connect(func(o: Dictionary) -> void: open_menu((_parcel_menu if o.stage == "go" else _cod_menu).bind(o)))
	if Game.delivered == 0:
		show_toast("Chào mừng tới Sài Gòn! Bấm Tab mở điện thoại để nhận đơn đầu tiên.", "info")


## Có đơn mới: cất điện thoại thì hiện thông báo, đang ôm nhiều đơn thì chỉ kêu nhẹ.
func _offer(o: Dictionary) -> void:
	if phone.visible:
		return
	Sfx.play("notify")
	if not offer.visible and Orders.active.size() < 3:
		offer.show_order(o)


func _build_trip() -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.custom_minimum_size.x = 250
	_trip.add_child(col)
	for k: Array in [[14, UiKit.YELLOW], [16, UiKit.INK], [15, Color("8fd0ff")], [14, UiKit.MUTED]]:
		var l := UiKit.wrapped("", k[0], k[1])
		_trip_lines.append(l)
		col.add_child(l)
	_place_at(_trip, Control.PRESET_TOP_LEFT, 16)
	_trip.position.y = 232


func _update_trip() -> void:
	var o := Orders.current()
	_trip.visible = not o.is_empty() or not Gps.pin.is_empty()
	if o.is_empty() and Gps.pin.is_empty():
		return
	var texts: Array = ["GPS theo bản đồ", "Tới " + Gps.pin.name, Gps.say(Gps.current(), player.facing),
		"Mở bản đồ để đổi hoặc hủy" if o.is_empty() else "Đơn %s đang chờ: %s" % [o.code, Phone.timing(o)]] if Gps.pin else ["%s · %s" % [Orders.SERVICES[Orders.service_of(o)], o.code], Orders.status(o), "GPS: " + Gps.say(Gps.current(), player.facing), "Giờ hẹn: " + Phone.timing(o)]
	for i in 4:
		if _trip_lines[i].text != texts[i]:
			_trip_lines[i].text = texts[i]
			_trip.reset_size.call_deferred()


func _place_at(c: Control, preset: Control.LayoutPreset, margin: int) -> void:
	_root.add_child(c)
	c.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, margin)
	# nở về phía trong màn hình khi nội dung thay đổi
	c.grow_horizontal = [Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BEGIN][int(c.anchor_left * 2)]
	c.grow_vertical = [Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BEGIN][int(c.anchor_top * 2)]


func _overlay() -> Control:
	var dim := ColorRect.new()
	dim.color = Color(0.2, 0.14, 0.2, 0.45)
	dim.visible = false
	_root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	dim.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return dim


func _bar(bar: ProgressBar, title: String, color: Color) -> Control:
	var row := HBoxContainer.new()
	var l := UiKit.label(title, 14)
	l.custom_minimum_size.x = 76
	row.add_child(l)
	bar.custom_minimum_size = Vector2(120, 14)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	bar.add_theme_stylebox_override("fill", UiKit.box(color, 5, 2, 0))
	row.add_child(bar)
	return row


func _build_stats() -> void:
	var panel := PanelContainer.new()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	panel.add_child(col)
	_money = UiKit.label("", 24, UiKit.YELLOW)
	_level = UiKit.label("", 15)
	_stats = UiKit.label("", 15)
	col.add_child(_money)
	col.add_child(_level)
	col.add_child(_stats)
	col.add_child(_bar(_energy, "Sức lực", UiKit.GREEN))
	_fuel_row = _bar(_fuel, "Nhiên liệu", Color("eeb240"))
	col.add_child(_fuel_row)
	_fuel_row.visibility_changed.connect(func() -> void: panel.reset_size.call_deferred())
	_place_at(panel, Control.PRESET_TOP_LEFT, 16)


func _build_clock() -> void:
	var panel := PanelContainer.new()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	panel.add_child(col)
	_clock = UiKit.label("", 22)
	_place = UiKit.label("", 15, UiKit.MUTED)
	for l: Label in [_clock, _place]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		col.add_child(l)
	# góc phải: bản đồ nhỏ (bấm vào là mở bản đồ lớn); đồng hồ ở góc trái dưới để điện thoại không che
	var mini := PanelContainer.new()
	mini.add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL, 6, 2, 4))
	mini.add_child(CityMap.new(1.7, false))
	mini.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mini.tooltip_text = "Bấm để mở bản đồ lớn (M)"
	mini.gui_input.connect(_map_clicked)
	_place_at(mini, Control.PRESET_TOP_RIGHT, 16)
	_place_at(panel, Control.PRESET_BOTTOM_LEFT, 16)


func _process(_delta: float) -> void:
	_money.text = Game.vnd(Game.money)
	_level.text = "Cấp %d   (%d/%d XP)" % [Game.level, Game.xp, Game.xp_needed()]
	_stats.text = "★ %.1f     Chở hàng %d/%d" % [Game.reputation, Orders.load_used(), Game.capacity()]
	_energy.value = Game.energy
	_fuel_row.visible = Game.riding != "" and Game.VEHICLES[Game.riding].drain > 0
	if _fuel_row.visible:
		_fuel.value = Game.vehicles[Game.riding].fuel
	_clock.text = "Ngày %d   %s" % [Game.day(), Game.clock()]
	var street := Game.layout.street_at(Game.player_pos)
	_place.text = ("đường %s\n" % street if street else "") + Game.layout.district_at(Game.player_pos)
	if Game.riding == "" and Game.vehicles.has(Game.last_vehicle):
		_place.text += "\n" + Game.where_is(Game.last_vehicle).replace("Đang đậu: ", "Xe đậu: ").replace("cách bạn ", "")
	if Gps.pin and Game.player_pos.distance_to(Gps.pin.pos) < CityMap.ARRIVED:
		show_toast("Đã tới %s." % Gps.pin.name, "good")
		Sfx.play("notify")
		Gps.pin = {}
	_unpin.visible = not Gps.pin.is_empty()
	_map_note.text = "Đang dẫn tới %s · %s" % [Gps.pin.name, Gps.meters(Gps.length(Gps.current()))] if Gps.pin else "Bấm vào địa điểm bất kỳ để GPS dẫn đường tới đó.   ● cam: lấy hàng   ● đỏ: giao hàng"
	_update_trip()
	_hint.text = player.hint()
	_hint_box.visible = _hint.text != "" and not Game.modal
	_phone_button.text = "[Tab] Điện thoại · %d đơn mới" % Orders.board.size()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("phone"):
		if not Game.modal:
			toggle_phone()
		get_viewport().set_input_as_handled()
	elif offer.visible and not Game.modal and event.is_action_pressed("accept"):
		offer.accept()
	elif offer.visible and not Game.modal and event.is_action_pressed("decline"):
		offer.decline()
	elif event.is_action_pressed("shop"):
		if _shop_panel.visible:
			close_shop()
		elif not Game.modal:
			open_shop("vehicle", "Shop trên điện thoại")
	elif event.is_action_pressed("map"):
		toggle_map()
	elif event.is_action_pressed("back"):
		if _map_panel.visible:
			toggle_map()
		elif _shop_panel.visible:
			close_shop()
		elif _menu.visible:
			close_menu()
		elif phone.visible:
			phone.hide()
		else:
			open_menu(_pause_menu)


func toggle_map() -> void:
	if _map_panel.visible or not Game.modal:
		_map_panel.visible = not _map_panel.visible
		Game.modal = _map_panel.visible


func open_shop(at: String, title: String) -> void:
	_menu.hide()
	phone.hide()
	offer.hide()
	shop.open(at, title)
	_shop_panel.show()
	Game.modal = true


func close_shop() -> void:
	_shop_panel.hide()
	Game.modal = false


## Bấm bản đồ nhỏ để mở, bấm ra ngoài khung để đóng bản đồ lớn.
func _map_clicked(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		toggle_map()
		get_viewport().set_input_as_handled()


func toggle_phone() -> void:
	if not Game.modal:
		phone.visible = not phone.visible
		offer.hide()


func show_toast(text: String, kind: String) -> void:
	var colors := {"good": Color("24452f"), "bad": Color("5a2430"), "info": UiKit.PANEL}
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.box(colors[kind], 8, 3, 9))
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(UiKit.label(text, 17))
	_toasts.add_child(p)
	if _toasts.get_child_count() > 4:
		var old := _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()
	var tw := p.create_tween()
	tw.tween_interval(3.5)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)


# ---------- Menu chung: builder trả về {title, text, options = [[chữ, bật?, Callable], ...]} ----------
func open_menu(builder: Callable) -> void:
	_menu_builder = builder
	_menu.show()
	Game.modal = true
	_refresh_menu()


func close_menu() -> void:
	_menu.hide()
	Game.modal = false


func _refresh_menu() -> void:
	var m: Dictionary = _menu_builder.call()
	UiKit.clear(_menu_box)
	_menu_box.add_child(UiKit.label(m.title, 24, UiKit.YELLOW))
	_menu_box.add_child(UiKit.wrapped(m.text))
	for opt: Array in m.options:
		var b := UiKit.button(opt[0], _choose.bind(opt[2]))
		b.disabled = not opt[1]
		_menu_box.add_child(b)
	_menu_box.add_child(UiKit.button("Đóng", close_menu, UiKit.SOFT))


func _choose(action: Callable) -> void:
	action.call()
	if _menu.visible:
		_refresh_menu()


## Nhận kiện: đọc lại thông tin rồi mới xác nhận đã lấy.
func _parcel_menu(o: Dictionary) -> Dictionary:
	return {title = "Kiểm tra kiện hàng", text = "Mã đơn: %s\n%s" % [o.code, "\n".join(Phone.details(o))],
		options = [["Đúng thông tin, xác nhận đã lấy hàng", true, func() -> void:
			close_menu()
			Orders.confirm(o)]]}


func _cod_menu(o: Dictionary) -> Dictionary:
	var given := ceili(o.cod / 100_000.0) * 100_000
	var change: int = given - o.cod
	return {title = "Thu hộ COD", text = "%s nhận %s (%s).\nCần thu: %s\nKhách đưa: %s%s" % [Orders.client(o).name, o.item, o.code, Game.vnd(o.cod), Game.vnd(given),
		"\nThối lại: %s" % Game.vnd(change) if change else ""],
		options = [["Đã thu đủ %s, giao hàng thành công" % Game.vnd(o.cod), true, func() -> void:
			close_menu()
			Orders.confirm(o)]]}


func open_building(b: CityLayout.Building) -> void:
	match b.kind:
		"home": open_menu(_home_menu)
		"food", "drink": open_menu(_food_menu.bind(b))
		"garage": open_menu(_garage_menu.bind(b))
		"station": open_menu(_station_menu)
		"resident":
			var n: int = Game.regulars.get(b.id, 0)
			show_toast("Nhà của %s, %s.%s" % [b.name, b.address, " Đã giao %d lần." % n if n else ""], "info")
		"sight": show_toast("%s. %s" % [b.name, CityLayout.SIGHTS.get(b.sprite, b.address)], "info")
		_ when Wardrobe.sells_at(b): open_shop("clothes", b.name)
		_: show_toast("%s: “Có đơn thì ghé lấy hàng nghen!”" % b.name, "info")


var _line := 0


func open_talk(npc: Dictionary) -> void:
	_line = randi() % npc.lines.size()
	open_menu(_talk_menu.bind(npc))


func _talk_menu(npc: Dictionary) -> Dictionary:
	var options := [["Nói chuyện tiếp", true, func() -> void: _line = (_line + 1) % npc.lines.size()]]
	if npc.has("pet"):
		options.append(["Vuốt ve bé %s" % npc.pet[0], true, func() -> void:
			show_toast("♥ %s: “%s”" % [npc.pet[0], npc.pet[1]], "good")
			Sfx.play("pickup")])
	if npc.has("sells"):
		var s: Array = npc.sells
		options.append(["Mua %s   %s   (+%d sức)" % [s[0], Game.vnd(s[1]), s[2]], Game.energy < 99, func() -> void:
			if Game.spend(s[1]):
				Game.energy = minf(100.0, Game.energy + s[2])
				Sfx.play("pickup")])
	return {title = npc.name, text = "“%s”" % npc.lines[_line], options = options}


func _pause_menu() -> Dictionary:
	return {
		title = "Tạm nghỉ", text = "Đi bộ: WASD / phím mũi tên theo hướng màn hình\nChạy xe: W ga tới theo đầu xe, S thắng rồi lùi, A / D quẹo trái / phải\nE: tương tác     F: lên / xuống xe\nY / N: nhận / từ chối đơn vừa báo\nTab: điện thoại     B: shop     M: bản đồ\nBấm vào bản đồ lớn: chỉ đường tới chỗ đó\nLăn chuột: zoom     Esc: đóng",
		options = [
			["Lưu game", true, func() -> void:
				if Game.save_game():
					show_toast("Đã lưu.", "good")],
			["Lưu và về màn hình chính", true, func() -> void:
				if Game.save_game():
					Game.modal = false
					get_tree().change_scene_to_file("res://scenes/title.tscn")],
		],
	}


func _home_menu() -> Dictionary:
	var text := "Phòng trọ nhỏ trong hẻm, nóng chút mà ấm cúng."
	if Orders.active:
		text += "\nBạn còn %d đơn chưa xong, ngủ bây giờ có thể bị trễ." % Orders.active.size()
	return {title = "Phòng trọ của bạn", text = text, options = [
		["Ngủ tới 6:00 sáng (hồi đầy sức, lưu game)", Orders.passenger().is_empty(), func() -> void:
			close_menu()
			Game.sleep()],
	]}


func _food_menu(b: CityLayout.Building) -> Dictionary:
	var options := []
	var dishes: Array = Orders.ITEMS[b.name]
	for i in dishes.size():
		var price := (30_000 if b.kind == "food" else 18_000) + i * 6_000
		var gain := (35 if b.kind == "food" else 18) + i * 8
		options.append(["%s   %s   (+%d sức)" % [dishes[i], Game.vnd(price), gain], Game.energy < 99, func() -> void:
			if Game.spend(price):
				Game.energy = minf(100.0, Game.energy + gain)
				Sfx.play("pickup")])
	return {title = b.name, text = "Ngồi nghỉ chút, dùng gì nè?\nSức lực: %d/100" % int(Game.energy), options = options}


func _station_menu() -> Dictionary:
	var options := []
	for id: String in Game.vehicles:
		if Game.VEHICLES[id].drain <= 0:
			continue
		var price := Game.refuel_price(id)
		var near: bool = id == Game.riding or Game.vehicles[id].pos.distance_to(Game.player_pos) < 120
		var text := "Đổ đầy %s (%d%%)   %s" % [Game.VEHICLES[id].name, int(Game.vehicles[id].fuel), Game.vnd(price)]
		if not near:
			text = "%s không ở gần đây" % Game.VEHICLES[id].name
		options.append([text, near and price > 0, func() -> void:
			if Game.spend(price):
				Game.vehicles[id].fuel = 100.0
				Sfx.play("coin")])
	return {title = "Trạm Xăng & Sạc", options = options,
		text = "Xe đạp thì chỉ cần cơm thôi!" if options.is_empty() else "Tiền hiện có: %s" % Game.vnd(Game.money)}


func _garage_menu(b: CityLayout.Building) -> Dictionary:
	var options := [["Xem và mua xe mới", true, open_shop.bind("vehicle", b.name)]]
	for id: String in Game.vehicles:
		options.append(["%s: nâng cấp, sơn, gọi về" % Game.VEHICLES[id].name, true, func() -> void: open_menu(_vehicle_menu.bind(b, id))])
	return {title = b.name, text = "Xe nào cũng có, tiền nào của nấy!\nTiền hiện có: %s" % Game.vnd(Game.money), options = options}


func _vehicle_menu(b: CityLayout.Building, id: String) -> Dictionary:
	var state: Dictionary = Game.vehicles[id]
	var options := []
	if state.engine < Game.MAX_ENGINE:
		var price := Game.engine_price(id)
		options.append(["Nâng cấp máy lên bậc %d (+8%% tốc độ)   %s" % [state.engine + 1, Game.vnd(price)], Game.money >= price, func() -> void:
			if Game.spend(price):
				state.engine += 1
				Sfx.play("coin")])
	else:
		options.append(["Máy đã nâng tối đa", false, func() -> void: pass])
	var next: int = (state.paint + 1) % Game.PAINTS.size()
	options.append(["Sơn màu %s   %s" % [Game.PAINTS[next][0], Game.vnd(20_000)], Game.money >= 20_000, func() -> void:
		if Game.spend(20_000):
			state.paint = next
			Game.changed.emit()
			Game.vehicles_changed.emit()])
	options.append(["Gọi xe về trước tiệm (miễn phí)", id != Game.riding, func() -> void:
		state.angle = 0.0
		state.pos = Game.layout.parking_spot(b.door, Game.vehicles.values().filter(func(v: Dictionary) -> bool: return v != state))
		Game.vehicles_changed.emit()])
	options.append(["Quay lại", true, func() -> void: open_menu(_garage_menu.bind(b))])
	return {title = Game.VEHICLES[id].name, options = options,
		text = "Máy bậc %d/%d, tốc độ %d, sức chở %d\nMàu hiện tại: %s\nTiền hiện có: %s" % [state.engine, Game.MAX_ENGINE,
			int(Game.top_speed(id)), Game.VEHICLES[id].capacity, Game.PAINTS[state.paint][0], Game.vnd(Game.money)]}
