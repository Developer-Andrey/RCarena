extends CanvasLayer

signal action(name: String)

var game: Match
var touch: Control
var info: Label
var list: Label
var message: Label
var fps: Label
var map_view: Control
var overlay: Control
var is_host := true

func _init(m: Match = null) -> void:
	game = m

func _ready() -> void:
	touch = preload("res://scripts/touch.gd").new()
	add_child(touch)
	touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	touch.car = game.cars.get(game.local_id)
	touch.race = game.mode == "race"
	info = UI.label("", 28)
	add_child(info)
	info.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.offset_top = 12
	list = UI.label("", 18)
	add_child(list)
	list.position = Vector2(20, 16)
	message = UI.label("", 72, UI.ACCENT)
	add_child(message)
	message.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fps = UI.label("", 16)
	add_child(fps)
	fps.position = Vector2(20, 190)
	map_view = Control.new()
	map_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_view.position = Vector2(20, 220)
	map_view.size = Vector2(150, 150)
	map_view.draw.connect(_draw_map)
	add_child(map_view)
	var menu := UI.button("☰", func(): action.emit("pause"), false, 64)
	add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	menu.offset_left = -84
	menu.offset_right = -20
	menu.offset_top = 16

func flash(text: String, time := 1.0) -> void:
	message.text = text
	message.modulate.a = 1.0
	var t := message.create_tween()
	t.tween_interval(time)
	t.tween_property(message, "modulate:a", 0.0, 0.3)

func _process(_delta: float) -> void:
	var t := maxf(game.time, 0.0)
	var text := "%d:%02d" % [int(t) / 60, int(t) % 60]
	var order := game.standings()
	if game.mode == "race":
		var r: Dictionary = game.race[game.local_id]
		text += "    Место %d/%d    Круг %d/%d" % [order.find(game.local_id) + 1, order.size(), mini(r["lap"] + 1, Match.LAPS), Match.LAPS]
	else:
		text += "    Осталось: %d" % game.cars.values().filter(func(c): return c.alive).size()
	info.text = text
	var lines := PackedStringArray()
	for id in order:
		var car: Car = game.cars[id]
		var mark := "▶ " if id == game.local_id else "   "
		var team := "" if car.team < 0 else (" [синие]" if car.team == 0 else " [красные]")
		lines.append(mark + car.nick + team + ("" if car.alive else "  ✖"))
	list.text = "\n".join(lines)
	fps.text = "Кадров/с: %d" % Engine.get_frames_per_second() if Settings.get_value("show_fps") else ""
	map_view.queue_redraw()

func _draw_map() -> void:
	var c := Vector2(75, 75)
	map_view.draw_circle(c, 72, Color(0, 0, 0, 0.4))
	var scale: float = 68.0 / game.map.radius
	if game.map.track.size() > 0:
		var line := PackedVector2Array()
		for p in game.map.track:
			line.append(c + Vector2(p.x, p.z) * scale)
		line.append(line[0])
		map_view.draw_polyline(line, Color(1, 1, 1, 0.6), 3.0)
	else:
		map_view.draw_arc(c, 68, 0, TAU, 48, UI.ACCENT, 2.0)
	for car in game.cars.values():
		if car.alive:
			var color: Color = Data.TEAM_COLORS[car.team] if car.team >= 0 else car.info["color"]
			map_view.draw_circle(c + Vector2(car.position.x, car.position.z) * scale, 6.0 if car.id == game.local_id else 4.0, color)

func close_overlay() -> void:
	if overlay:
		overlay.queue_free()
		overlay = null

func pause(online: bool) -> void:
	if overlay:
		close_overlay()
		return
	var col := UI.column()
	col.add_child(UI.label("МЕНЮ", 36, UI.ACCENT))
	col.add_child(UI.button("Продолжить", close_overlay, true))
	if not online:
		col.add_child(UI.button("Заново", func(): action.emit("rematch")))
	col.add_child(UI.button("Выйти", func(): action.emit("menu")))
	overlay = UI.center(self, UI.panel(col))

func results(data: Dictionary, online: bool) -> void:
	close_overlay()
	touch.hide()
	var col := UI.column(10)
	col.add_child(UI.label("ПОБЕДИТЕЛЬ: " + str(data["winner"]), 36, UI.ACCENT))
	var place := 1
	for row in data["rows"]:
		var extra := ""
		if data["mode"] == "race":
			extra = "%.1f с" % row["finish"] if row["finish"] >= 0.0 else "не финишировал"
			extra += "   кругов: %d" % row["lap"]
		else:
			extra = "выжил" if row["alive"] else "выбыл"
			if row["team"] >= 0:
				extra += "   команда " + ["синих", "красных"][row["team"]]
		col.add_child(UI.label("%d.  %s — %s" % [place, row["name"], extra], 24))
		place += 1
	var buttons := UI.row()
	if is_host or not online:
		buttons.add_child(UI.button("РЕВАНШ", func(): action.emit("rematch"), true, 200))
		if online:
			buttons.add_child(UI.button("В ЛОББИ", func(): action.emit("lobby"), false, 170))
	else:
		col.add_child(UI.label("Реванш запускает создатель комнаты", 18))
	buttons.add_child(UI.button("ГЛАВНОЕ МЕНЮ", func(): action.emit("menu"), false, 200))
	col.add_child(buttons)
	overlay = UI.center(self, UI.panel(col))
