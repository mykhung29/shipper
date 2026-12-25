class_name ShopPanel
extends PanelContainer
## Cửa hàng: mua xe và quần áo, chọn món nào thì xem thử món đó xoay vòng bên trái.
## Mở ở tiệm xe, tiệm quần áo, hoặc bấm B để mua qua điện thoại (xe được giao tới chỗ đậu gần bạn).

const TABS := {"vehicle": "Mua xe", "clothes": "Quần áo"}

var tab := "vehicle"
var pick := "escooter"  ## món đang xem
var paint := 1
var _title := UiKit.label("", 24, UiKit.YELLOW)
var _money := UiKit.label("", 20, UiKit.YELLOW)
var _tabs: Dictionary = {}
var _stage := PanelContainer.new()
var _pivot := Node2D.new()
var _model: Node2D
var _name := UiKit.wrapped("", 18, UiKit.YELLOW)
var _info := UiKit.wrapped("", 14)
var _swatches := HBoxContainer.new()
var _buy: Button
var _list := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _mat := Wardrobe.material()  ## đồ đang thử, tách khỏi đồ đang mặc
var _spin := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(860, 590)
	add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL, 12, 4, 18))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	add_child(col)
	var top := HBoxContainer.new()
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(_title)
	top.add_child(_money)
	col.add_child(top)
	var tabs := HBoxContainer.new()
	for t: String in TABS:
		var b := UiKit.button(TABS[t], show_tab.bind(t))
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		tabs.add_child(b)
		_tabs[t] = b
	col.add_child(tabs)
	var body := HBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	col.add_child(body)

	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 330
	left.add_theme_constant_override("separation", 8)
	body.add_child(left)
	_stage.custom_minimum_size.y = 230
	_stage.add_theme_stylebox_override("panel", UiKit.box(Color("4a5468"), 8, 3, 0))
	_stage.clip_contents = true
	_stage.add_child(Control.new())
	_stage.get_child(0).add_child(_pivot)
	left.add_child(_stage)
	left.add_child(_name)
	_info.size_flags_vertical = SIZE_EXPAND_FILL
	left.add_child(_info)
	_swatches.add_theme_constant_override("separation", 6)
	left.add_child(_swatches)
	_buy = UiKit.button("", buy)
	left.add_child(_buy)

	_scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_scroll)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	_scroll.add_child(_list)


func open(at: String, title: String) -> void:
	_title.text = title
	show_tab(at)


func show_tab(t: String) -> void:
	tab = t
	_scroll.scroll_vertical = 0
	if t == "vehicle":
		var fresh := Game.VEHICLES.keys().filter(func(id: String) -> bool: return not Game.vehicles.has(id))
		select(fresh[0] if fresh else Game.VEHICLES.keys()[0])
	else:
		select(Game.outfit.shirt)


func select(id: String) -> void:
	pick = id
	if tab == "vehicle":
		paint = Game.vehicles[id].paint if Game.vehicles.has(id) else Game.VEHICLES.keys().find(id) % Game.PAINTS.size()
	_refresh()


## Bộ đồ đang mặc, thay món đang xem vào.
func trying() -> Dictionary:
	var o: Dictionary = Game.outfit.duplicate()
	o[Wardrobe.ITEMS[pick].part] = pick
	return o


func buy() -> void:
	if tab == "vehicle":
		Game.buy_vehicle(pick, Game.layout.parking_spot(Game.player_pos, Game.vehicles.values()), paint)
	elif pick in Game.wardrobe or Game.buy_clothes(pick):
		Game.wear(pick)
	_refresh()


func _refresh() -> void:
	_money.text = Game.vnd(Game.money)
	for t: String in _tabs:
		_tabs[t].modulate = Color.WHITE if t == tab else Color(1, 1, 1, 0.55)
	UiKit.clear(_list)
	UiKit.clear(_swatches)
	if tab == "vehicle":
		_show_vehicles()
	else:
		_show_clothes()
	_show_model()


func _row(id: String, title: String, price: String, owned: bool) -> void:
	var b := UiKit.button("", select.bind(id), UiKit.NAVY if id == pick else UiKit.SOFT)
	b.custom_minimum_size.y = 40
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(line)
	line.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 10)
	var name_ := UiKit.label(title, 15)
	name_.size_flags_horizontal = SIZE_EXPAND_FILL
	name_.clip_text = true
	line.add_child(name_)
	line.add_child(UiKit.label(price, 15, UiKit.GREEN if owned else UiKit.YELLOW))
	_list.add_child(b)


func _show_vehicles() -> void:
	for id: String in Game.VEHICLES:
		var own := Game.vehicles.has(id)
		_row(id, Game.VEHICLES[id].name, "Đã có" if own else Game.vnd(Game.VEHICLES[id].price), own)
	var v: Dictionary = Game.VEHICLES[pick]
	var owned := Game.vehicles.has(pick)
	_name.text = v.name
	_info.text = "Tốc độ %d · chở %d chỗ\n%s\n" % [int(v.speed), v.capacity, "Không tốn xăng, chỉ tốn sức" if v.drain <= 0.0 else "Có bình nhiên liệu, nhớ ghé đổ"]
	_info.text += Game.where_is(pick) if owned else "Mua xong xe đậu ở lề gần bạn, có dấu chỉ chỗ."
	_swatches.visible = not owned
	for i in Game.PAINTS.size():
		var b := UiKit.button("", _pick_paint.bind(i))
		b.custom_minimum_size = Vector2(36, 32)
		b.tooltip_text = Game.PAINTS[i][0]
		for state: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, UiKit.box(Game.PAINTS[i][1], 6, 4 if i == paint else 2, 0, UiKit.YELLOW if i == paint else UiKit.EDGE))
		_swatches.add_child(b)
	_offer(owned, "Bạn đã có xe này", v.price)
	_buy.disabled = _buy.disabled or owned


func _show_clothes() -> void:
	for part: String in Wardrobe.PARTS:
		_list.add_child(UiKit.label(Wardrobe.PARTS[part], 16, UiKit.YELLOW))
		for id: String in Wardrobe.ITEMS:
			var it: Dictionary = Wardrobe.ITEMS[id]
			if it.part == part:
				var own: bool = id in Game.wardrobe
				_row(id, it.name, "Đang mặc" if Game.outfit[part] == id else ("Đã có" if own else Game.vnd(it.price)), own)
	var on: bool = Game.outfit[Wardrobe.ITEMS[pick].part] == pick
	_name.text = Wardrobe.ITEMS[pick].name
	_info.text = "Bạn đang mặc món này." if on else "Đang thử với bộ đồ bạn mặc. Đồ đã mua thì đổi lúc nào cũng được."
	_swatches.visible = false
	_offer(pick in Game.wardrobe, "Đang mặc" if on else "Mặc vào", Wardrobe.ITEMS[pick].price)
	_buy.disabled = _buy.disabled or on


func _offer(owned: bool, words: String, price: int) -> void:
	_buy.disabled = not owned and Game.money < price
	_buy.text = words if owned else ("Mua   %s" % Game.vnd(price) if Game.money >= price else "Còn thiếu %s" % Game.vnd(price - Game.money))


func _pick_paint(i: int) -> void:
	paint = i
	_refresh()


func _show_model() -> void:
	if _model:
		_model.queue_free()
	if tab == "vehicle":
		var v := VehicleView.new()
		v.show_model(pick, paint)
		_model = v
	else:
		var p := PersonView.new("player")
		p.wear(trying(), _mat)
		_model = p
	_pivot.add_child(_model)
	_turn()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_spin += delta * 1.1
	var big := VehicleView.BIG.has(pick)
	_pivot.scale = Vector2.ONE * (3.0 if big else 4.0)
	_pivot.position = Vector2(_stage.size.x / 2, _stage.size.y * (0.66 if big else 0.8)).round()
	_turn()


func _turn() -> void:
	if _model is VehicleView:
		(_model as VehicleView).face(_spin)
	elif _model:
		(_model as PersonView).pose(posmod(int(_spin / (PI / 4)), 8))
