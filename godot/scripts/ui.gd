class_name UI
## Единый стиль интерфейса

const ACCENT := Color(1.0, 0.56, 0.08)
const PANEL := Color(0.05, 0.08, 0.17, 0.86)

static func style(color: Color, border := Color.TRANSPARENT, r := 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(r)
	s.border_color = border
	s.set_border_width_all(2 if border.a > 0 else 0)
	s.set_content_margin_all(12)
	s.shadow_color = Color(0, 0, 0, 0.3)
	s.shadow_size = 4
	return s

static func button(text: String, action: Callable, primary := false, width := 240.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 70)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 27)
	var base := ACCENT if primary else Color(0.1, 0.16, 0.32, 0.94)
	b.add_theme_stylebox_override("normal", style(base, ACCENT.lightened(0.2)))
	b.add_theme_stylebox_override("hover", style(base.lightened(0.15), Color.WHITE))
	b.add_theme_stylebox_override("pressed", style(base.darkened(0.25), Color.WHITE))
	b.add_theme_stylebox_override("disabled", style(Color(0.2, 0.2, 0.25, 0.7)))
	# плавное увеличение при наведении и «вдавливание» при нажатии
	var zoom := func(to: float):
		if b.is_inside_tree():
			b.pivot_offset = b.size / 2
			b.create_tween().tween_property(b, "scale", Vector2.ONE * to, 0.1)
	b.mouse_entered.connect(zoom.bind(1.035))
	b.mouse_exited.connect(zoom.bind(1.0))
	b.button_down.connect(zoom.bind(0.95))
	b.button_up.connect(zoom.bind(1.0))
	b.pressed.connect(func():
		Sfx.play("click")
		action.call())
	return b

## Кнопка с тематической иконкой слева
static func icon_button(icon: String, text: String, action: Callable, primary := false, width := 360.0) -> Button:
	var b := button(text, action, primary, width)
	b.icon = load("res://icons/%s.png" % icon)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("h_separation", 18)
	return b

static func avatar(index: int, size := 64.0) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://icons/avatars/%d.png" % clampi(index, 0, Data.AVATARS - 1))
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size, size)
	return t

static func label(text: String, size := 25, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	return l

static func column(gap := 12) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", gap)
	return c

static func row(gap := 12) -> HBoxContainer:
	var c := HBoxContainer.new()
	c.add_theme_constant_override("separation", gap)
	return c

static func panel(content: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style(PANEL, Color(1, 1, 1, 0.12), 22))
	p.add_child(content)
	return p

static func center(parent: Node, content: Control) -> CenterContainer:
	var c := CenterContainer.new()
	parent.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(content)
	return c
