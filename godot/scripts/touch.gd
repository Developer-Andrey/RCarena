extends Control
## Сенсорное управление: педали, повороты (кнопки или руль), нитро и отталкивание

var throttle := 0.0
var steer := 0.0
var nitro := false
var push := false
var car: Car
var race := false           # в гонках отталкивания нет

var _fingers := {}
var _buttons := {}          # имя -> [центр, радиус]
var _wheel_at := Vector2.ZERO
var _wheel_r := 110.0
var _wheel_finger := -1
var _wheel_angle := 0.0
var _last_angle := 0.0
const WHEEL_MAX := 1.9

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _layout() -> void:
	var s: float = Settings.get_value("button_scale")
	var w := size.x
	var h: float = size.y - float(Settings.get_value("button_offset"))
	_buttons = {"gas": [Vector2(w - 105 * s, h - 125 * s), 86 * s], "brake": [Vector2(w - 275 * s, h - 95 * s), 66 * s],
		"nitro": [Vector2(w - 90 * s, h - 300 * s), 62 * s]}
	if not race:
		_buttons["push"] = [Vector2(w - 250 * s, h - 255 * s), 66 * s]
	if Settings.get_value("steering") == "buttons":
		_buttons["left"] = [Vector2(105 * s, h - 110 * s), 76 * s]
		_buttons["right"] = [Vector2(280 * s, h - 110 * s), 76 * s]
	_wheel_r = 112.0 * s
	_wheel_at = Vector2(185 * s, h - 150 * s)
	if Settings.get_value("swap_sides"):
		var shift := {}
		for k in _buttons:
			var p: Vector2 = _buttons[k][0]
			# повороты и педали меняются сторонами, порядок «влево-вправо» сохраняется
			if k in ["left", "right"]:
				p.x += w - 385 * s
			else:
				p.x = w - p.x
			shift[k] = [p, _buttons[k][1]]
		_buttons = shift
		_wheel_at.x = w - _wheel_at.x

func _local(at: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * at

func _hit(p: Vector2) -> String:
	for k in _buttons:
		if p.distance_to(_buttons[k][0]) < _buttons[k][1] * 1.12:
			return k
	return ""

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			var p := _local(event.position)
			var k := _hit(p)
			if k != "":
				_fingers[event.index] = k
			elif Settings.get_value("steering") == "wheel" and p.distance_to(_wheel_at) < _wheel_r * 1.35:
				_wheel_finger = event.index
				_last_angle = (p - _wheel_at).angle()
		else:
			_fingers.erase(event.index)
			if event.index == _wheel_finger:
				_wheel_finger = -1
	elif event is InputEventScreenDrag:
		var p := _local(event.position)
		if event.index == _wheel_finger:
			var a := (p - _wheel_at).angle()
			_wheel_angle = clampf(_wheel_angle + angle_difference(_last_angle, a), -WHEEL_MAX, WHEEL_MAX)
			_last_angle = a
		elif _fingers.get(event.index, "") in ["left", "right"]:
			var k := _hit(p)        # палец можно перекатить с «влево» на «вправо»
			if k in ["left", "right"]:
				_fingers[event.index] = k

func _process(delta: float) -> void:
	_layout()
	if _wheel_finger < 0:
		_wheel_angle = move_toward(_wheel_angle, 0.0, delta * 8.0)
	var held := _fingers.values()
	var key := func(k): return Input.is_physical_key_pressed(k)
	var kx := float(key.call(KEY_A) or key.call(KEY_LEFT)) - float(key.call(KEY_D) or key.call(KEY_RIGHT))
	var ky := float(key.call(KEY_W) or key.call(KEY_UP)) - float(key.call(KEY_S) or key.call(KEY_DOWN))
	var wheel := 0.0
	if Settings.get_value("steering") == "wheel":
		wheel = -clampf(_wheel_angle / WHEEL_MAX * 1.4 * float(Settings.get_value("sensitivity")), -1, 1)
	steer = clampf(kx + float("left" in held) - float("right" in held) + wheel, -1, 1)
	throttle = clampf(ky + float("gas" in held) - float("brake" in held), -1, 1)
	nitro = "nitro" in held or key.call(KEY_SHIFT)
	push = not race and ("push" in held or key.call(KEY_SPACE))
	queue_redraw()

func _pedal(p: Vector2, r: float, color: Color) -> void:
	var w := r * 0.62
	var h := r * 0.95
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(int(r * 0.18))
	draw_style_box(box, Rect2(p - Vector2(w, h) / 2.0 - Vector2(0, r * 0.14), Vector2(w, h)))
	for i in 4:
		var y := p.y - r * 0.47 + i * r * 0.21
		draw_line(Vector2(p.x - w * 0.36, y), Vector2(p.x + w * 0.36, y), Color(0, 0, 0, 0.45), r * 0.07)

func _draw() -> void:
	var font := get_theme_default_font()
	if Settings.get_value("steering") == "wheel":
		var rim := Color(1, 1, 1, 0.8 if _wheel_finger >= 0 else 0.55)
		draw_circle(_wheel_at, _wheel_r, Color(0, 0, 0, 0.22))
		draw_arc(_wheel_at, _wheel_r, 0, TAU, 64, Color(0.05, 0.05, 0.07, 0.85), _wheel_r * 0.22)
		draw_arc(_wheel_at, _wheel_r * 1.11, 0, TAU, 64, rim, 3.0)
		for a in [0.0, PI / 2, PI]:
			draw_line(_wheel_at, _wheel_at + Vector2.from_angle(a + _wheel_angle) * _wheel_r * 0.95, rim, _wheel_r * 0.11)
		draw_circle(_wheel_at, _wheel_r * 0.24, UI.ACCENT)
		draw_circle(_wheel_at + Vector2.from_angle(-PI / 2 + _wheel_angle) * _wheel_r, _wheel_r * 0.09, UI.ACCENT)
	var colors := {"gas": Color(0.12, 0.72, 0.3), "brake": Color(0.88, 0.2, 0.18), "nitro": Color(0.1, 0.55, 0.95),
		"push": Color(0.95, 0.52, 0.05), "left": Color(0.15, 0.2, 0.35), "right": Color(0.15, 0.2, 0.35)}
	var titles := {"gas": "ГАЗ", "brake": "ТОРМОЗ", "nitro": "НИТРО", "push": "ОТТАЛКИВАНИЕ", "left": "", "right": ""}
	for k in _buttons:
		var p: Vector2 = _buttons[k][0]
		var r: float = _buttons[k][1]
		var c: Color = colors[k]
		var down: bool = k in _fingers.values()
		c.a = 0.85 if down else 0.55
		draw_circle(p, r, c)
		draw_arc(p, r, 0, TAU, 48, Color(1, 1, 1, 0.9 if down else 0.6), 3.0)
		var white := Color(1, 1, 1, 0.95)
		match k:
			"gas", "brake":
				_pedal(p, r, white)
			"left", "right":
				var d := -1.0 if k == "left" else 1.0
				draw_colored_polygon(PackedVector2Array([p + Vector2(d * r * 0.5, 0), p + Vector2(-d * r * 0.25, -r * 0.46), p + Vector2(-d * r * 0.25, r * 0.46)]), white)
			"nitro":
				draw_colored_polygon(PackedVector2Array([p + Vector2(r * 0.1, -r * 0.6), p + Vector2(-r * 0.32, r * 0.04),
					p + Vector2(-r * 0.02, r * 0.04), p + Vector2(-r * 0.14, r * 0.4), p + Vector2(r * 0.34, -r * 0.18), p + Vector2(r * 0.04, -r * 0.18)]), white)
			"push":
				for i in 3:
					draw_arc(p - Vector2(0, r * 0.1), r * (0.14 + i * 0.18), 0, TAU, 32, white, 4.0)
		var text: String = titles[k]
		if car and k == "nitro":
			draw_arc(p, r + 8, -PI / 2, -PI / 2 + TAU * car.boost, 48, Color(0.4, 0.9, 1.0) if not car.exhausted else Color.GRAY, 8.0)
		if car and k == "push":
			draw_arc(p, r + 8, -PI / 2, -PI / 2 + TAU * (1.0 - car.cooldown / Car.WAVE_COOLDOWN), 48, Color(1.0, 0.85, 0.2), 8.0)
			if car.cooldown > 0.05:
				text = "%.1f с" % car.cooldown
		if text != "":
			var at := p + Vector2(-r * 1.2, r * 0.75)
			var fs := 13 if text.length() > 8 else 17
			draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, r * 2.4, fs, 6, Color(0, 0, 0, 0.8))
			draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, r * 2.4, fs)
