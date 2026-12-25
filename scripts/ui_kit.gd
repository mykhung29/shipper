class_name UiKit
## Màu sắc và khối giao diện dùng chung.

const INK := Color("f4ecd8")  ## chữ
const EDGE := Color("08080e")  ## viền
const ON_YELLOW := Color("221d28")
const PANEL := Color("1a1b27")
const SOFT := Color("3a3d52")
const YELLOW := Color("f6c636")  ## màu hãng Giao Lẹ
const NAVY := Color("203a6e")
const GREEN := Color("7cc46c")
const RED := Color("b04450")
const MUTED := Color("a8a294")


static func box(bg: Color, radius := 8, border := 3, pad := 10, border_color := EDGE) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border)
	s.border_color = border_color
	s.set_content_margin_all(pad)
	return s


static var _font: Font


static func font() -> Font:
	if _font == null:
		var f := FontVariation.new()
		f.base_font = preload("res://assets/fonts/pixel.ttf")
		f.variation_embolden = 0.5
		f.fallbacks = [ThemeDB.fallback_font]  # ký hiệu ★ ♥ ●
		_font = f
	return _font


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 20
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("panel", "PanelContainer", box(PANEL))
	t.set_stylebox("normal", "Button", box(YELLOW, 6, 2, 7))
	t.set_stylebox("hover", "Button", box(YELLOW.lightened(0.18), 6, 2, 7))
	t.set_stylebox("pressed", "Button", box(YELLOW.darkened(0.15), 6, 2, 7))
	t.set_stylebox("disabled", "Button", box(Color("2a2c3a"), 6, 2, 7))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(state, "Button", ON_YELLOW)
	t.set_color("font_disabled_color", "Button", MUTED)
	t.set_stylebox("background", "ProgressBar", box(SOFT, 5, 2, 0))
	t.set_stylebox("fill", "ProgressBar", box(GREEN, 5, 2, 0))
	return t


static func label(text := "", font_size := 16, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", roundi(font_size * 1.28))
	l.add_theme_color_override("font_color", color)
	return l


static func wrapped(text: String, font_size := 16, color := INK) -> Label:
	var l := label(text, font_size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func button(text: String, action: Callable, color := YELLOW) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE  # để phím di chuyển/Tab không nhảy vào nút
	if color != YELLOW:
		for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(state, INK)
		b.add_theme_stylebox_override("normal", box(color, 6, 2, 7))
		b.add_theme_stylebox_override("hover", box(color.lightened(0.18), 6, 2, 7))
		b.add_theme_stylebox_override("pressed", box(color.darkened(0.12), 6, 2, 7))
	b.pressed.connect(action)
	return b


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()
