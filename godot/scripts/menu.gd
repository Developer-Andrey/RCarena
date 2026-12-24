extends Node
## Все экраны меню поверх 3D-сцены с машинкой

signal play(config: Dictionary)

var stage: Node3D
var model: Node3D
var camera: Camera3D
var layer: CanvasLayer
var page: Control
var screen := "main"
var solo_mode := "arena"
var solo_map := "sky"
var solo_bots := 3
var _friend_input := ""
var notice := ""
var spin := 0.0
var idle := 0.0
var clock := 0.0

func _ready() -> void:
	_stage()
	layer = CanvasLayer.new()
	add_child(layer)
	Net.joined.connect(_on_joined)
	Net.failed.connect(_on_failed)
	Net.notice_received.connect(_status)
	Net.social_changed.connect(_on_social)
	show_screen("lobby" if not Net.room.is_empty() else "main")

func _stage() -> void:
	stage = Node3D.new()
	add_child(stage)
	var map := ArenaMap.new("sky")
	stage.add_child(map)
	camera = Camera3D.new()
	camera.fov = 45.0
	stage.add_child(camera)
	camera.current = true
	_show_car(Settings.get_value("car"))

func _show_car(index: int) -> void:
	if model:
		model.queue_free()
	model = CarModel.showcase(index)
	stage.add_child(model)
	# в гараже и меню машина стоит на подиуме над картой
	model.position = Vector3(0, 6.0, 0)
	model.scale = Vector3.ONE * 0.2
	model.create_tween().tween_property(model, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var podium := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 2.2
	mesh.bottom_radius = 2.5
	mesh.height = 0.4
	podium.mesh = mesh
	podium.material_override = CarModel.paint(Color(0.12, 0.16, 0.3), 0.8, 0.15)
	podium.position.y = -0.2
	model.add_child(podium)

func _process(delta: float) -> void:
	clock += delta
	idle += delta
	if idle > 2.0:
		spin += delta * 0.4
	model.rotation.y = spin
	var side := 2.0 if screen in ["main", "garage"] else 0.0
	camera.position = Vector3(sin(clock * 0.15) * 1.2, 8.4 + sin(clock * 0.3) * 0.2, 7.6)
	camera.look_at(Vector3(0, 6.3, 0))
	camera.h_offset = lerpf(camera.h_offset, -side, 1.0 - exp(-5.0 * delta))

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag or (event is InputEventMouseMotion and event.button_mask & 1):
		spin += event.relative.x * 0.008
		idle = 0.0

func show_screen(name: String) -> void:
	var fresh := name != screen or page == null
	screen = name
	if page:
		page.hide()
		page.queue_free()
	page = Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	call("_screen_" + name)
	if fresh:
		page.modulate.a = 0.0
		page.create_tween().tween_property(page, "modulate:a", 1.0, 0.18)
	_fit.call_deferred(page)
	if notice != "":
		var l := UI.label(notice, 22, Color(1.0, 0.8, 0.3))
		page.add_child(l)
		l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.offset_top = -44
		notice = ""

## Если раздел не помещается на экран (узкий или низкий телефон), уменьшаем его целиком
func _fit(target: Control) -> void:
	if not is_instance_valid(target) or target != page:
		return
	for child in target.find_children("*", "PanelContainer", true, false):
		var panel: Control = child
		var view := target.get_viewport_rect().size
		var need := panel.get_combined_minimum_size()
		var k := minf(1.0, minf((view.x - 24) / need.x, (view.y - 24) / need.y))
		panel.pivot_offset = Vector2(0, panel.size.y / 2) if screen in ["main", "garage"] else panel.size / 2
		panel.scale = Vector2.ONE * k
		break

func _side_panel(content: Control) -> void:
	var p := UI.panel(content)
	page.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 40)
	p.grow_vertical = Control.GROW_DIRECTION_BOTH

func _dialog(title: String, back := "main") -> VBoxContainer:
	var col := UI.column(10)
	var head := UI.row()
	head.add_child(UI.button("←", func(): show_screen(back), false, 64))
	head.add_child(UI.label(title, 34, UI.ACCENT))
	col.add_child(head)
	UI.center(page, UI.panel(col))
	return col

func _screen_main() -> void:
	var col := UI.column(9)
	col.add_child(UI.label("RC Arena", 56, UI.ACCENT))
	col.add_child(UI.icon_button("play", "Играть", func(): show_screen("modes"), true))
	var asks: int = Net.social["requests"].size()
	for item in [["garage", "Гараж"], ["multi", "Мультиплеер"],
			["profile", "Профиль" + ("  (%d)" % asks if asks > 0 else "")], ["settings", "Настройки"]]:
		var target: String = item[0]
		col.add_child(UI.icon_button(target, item[1], func(): show_screen("lobby" if target == "multi" and not Net.room.is_empty() else target)))
	_side_panel(col)

func _start_solo() -> void:
	var me := {"id": 1, "name": Settings.get_value("nick"), "car": Settings.get_value("car")}
	play.emit({"mode": solo_mode, "map": solo_map, "level": Settings.get_value("bot_level"), "players": Net.roster([me], solo_bots, solo_mode)})

func _map_picker(mode: String, current: String, enabled: bool, pick: Callable, width := 214.0) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.custom_minimum_size.x = width * 5 + 48
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	for id in Data.maps_for(mode):
		var key: String = id
		var b := UI.button("", func(): pick.call(key), id == current, width)
		b.disabled = not enabled and id != current
		var picture := width * 0.5625
		b.custom_minimum_size = Vector2(width, picture + 62)
		var col := UI.column(0)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(col)
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
		var image := TextureRect.new()
		image.texture = load("res://previews/%s.jpg" % id)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.custom_minimum_size = Vector2(width - 10, picture - 6)
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(image)
		for line in [[Data.MAPS[id]["name"], 22 if width > 180 else 18], [Data.MAPS[id]["text"], 14 if width > 180 else 11]]:
			var l := UI.label(line[0], line[1])
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			col.add_child(l)
		flow.add_child(b)
	return flow

func _screen_modes() -> void:
	var col := _dialog("РЕЖИМ И КАРТА")
	var cards := UI.row()
	for id in Data.MODES:
		var key: String = id
		var b := UI.button(Data.MODES[id] + "\n\n" + Data.MODE_HINTS[id], func():
			solo_mode = key
			solo_map = Data.maps_for(key)[0]
			show_screen("modes"), id == solo_mode, 360)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size.y = 120
		b.add_theme_font_size_override("font_size", 22)
		cards.add_child(b)
	col.add_child(cards)
	col.add_child(_map_picker(solo_mode, solo_map, true, func(id):
		solo_map = id
		show_screen("modes")))
	var bottom := UI.row()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	var total := Net.car_count(1, solo_bots, solo_mode)
	var amount := "Команды %d × %d" % [total / 2, total / 2] if solo_mode == "team" else "Ботов: %d" % solo_bots
	bottom.add_child(UI.button(amount, func():
		if solo_mode == "team":
			solo_bots = 1 if total >= 6 else total + 1
		else:
			solo_bots = solo_bots % 4 + 1
		show_screen("modes"), false, 280))
	bottom.add_child(UI.button("Боты: " + Data.LEVELS[Settings.get_value("bot_level")], func():
		Settings.set_value("bot_level", (int(Settings.get_value("bot_level")) + 1) % 3)
		show_screen("modes"), false, 300))
	bottom.add_child(UI.button("▶  ИГРАТЬ", _start_solo, true, 340))
	col.add_child(bottom)

func _stat(name: String, value: float, low: float, high: float) -> HBoxContainer:
	var r := UI.row()
	var l := UI.label(name, 21)
	l.custom_minimum_size.x = 180
	r.add_child(l)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(170, 14)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.value = remap(value, low, high, 15, 100)
	bar.add_theme_stylebox_override("fill", UI.style(UI.ACCENT, Color.TRANSPARENT, 7))
	r.add_child(bar)
	return r

func _screen_garage() -> void:
	var index: int = Settings.get_value("car")
	var car: Dictionary = Data.CARS[index]
	var col := UI.column(5)
	var head := UI.row()
	head.add_child(UI.button("←", func(): show_screen("lobby" if not Net.room.is_empty() else "main"), false, 64))
	head.add_child(UI.label("ГАРАЖ %d/10" % (index + 1), 28, UI.ACCENT))
	col.add_child(head)
	col.add_child(UI.label(car["name"], 34))
	for s in [["Скорость", "speed", 11.0, 19.0], ["Ускорение", "accel", 18.0, 25.0], ["Управляемость", "turn", 2.3, 3.4],
			["Масса", "mass", 0.8, 1.65], ["Таран", "ram", 0.75, 1.5], ["Устойчивость", "stab", 0.82, 1.4],
			["Волна", "push", 0.85, 1.2], ["Нитро", "nitro", 0.8, 1.2]]:
		col.add_child(_stat(s[0], car[s[1]], s[2], s[3]))
	var arrows := UI.row()
	for step in [-1, 1]:
		var d: int = step
		arrows.add_child(UI.button("◀" if step < 0 else "▶", func():
			var next := posmod(index + d, Data.CARS.size())
			Settings.set_value("car", next)
			_show_car(next)
			Sfx.rev(next)
			if not Net.room.is_empty():
				Net.update("car", next)
			show_screen("garage"), false, 180))
	col.add_child(arrows)
	col.add_child(UI.label("Крутите машинку пальцем", 18, Color(0.7, 0.8, 1.0)))
	_side_panel(col)

func _field(value: String, hint: String, width := 340.0) -> LineEdit:
	var e := LineEdit.new()
	e.text = value
	e.placeholder_text = hint
	e.custom_minimum_size = Vector2(width, 66)
	e.add_theme_font_size_override("font_size", 27)
	return e

func _screen_multi() -> void:
	var col := _dialog("МУЛЬТИПЛЕЕР")
	var who := UI.row()
	who.add_child(UI.avatar(Settings.get_value("avatar")))
	who.add_child(UI.label("%s\nID %s" % [Settings.get_value("nick"), Net.player_id()], 24))
	col.add_child(who)
	col.add_child(UI.button("Создать комнату", func():
		_status("Подключаемся… сервер может просыпаться до минуты")
		Net.create_room(), true, 460))
	var r := UI.row()
	var code := _field("", "Код комнаты", 280)
	r.add_child(code)
	r.add_child(UI.button("Войти", func():
		var text := code.text
		_status("Подключаемся…")
		Net.join_room(text), false, 168))
	col.add_child(r)
	col.add_child(UI.icon_button("multi", "Друзья: %d" % Settings.get_value("friends").size(), func(): show_screen("friends"), false, 460))
	col.add_child(UI.label("●  Сервер на связи" if Net.online_now else "○  Нет связи с сервером", 20, Color(0.6, 1.0, 0.6) if Net.online_now else Color(1.0, 0.6, 0.5)))

func _screen_profile() -> void:
	var col := _dialog("ПРОФИЛЬ")
	var top := UI.row()
	top.add_child(UI.avatar(Settings.get_value("avatar"), 96))
	var who := UI.column(6)
	var nick := _field(Settings.get_value("nick"), "Ник", 420)
	nick.max_length = 14
	nick.text_changed.connect(func(t):
		Settings.set_value("nick", t))
	nick.focus_exited.connect(Net.send_profile)
	nick.text_submitted.connect(func(_t): Net.send_profile())
	who.add_child(nick)
	var id_row := UI.row()
	id_row.add_child(UI.label("ID  " + Net.player_id(), 30, UI.ACCENT))
	id_row.add_child(UI.button("Копировать", func():
		DisplayServer.clipboard_set(Net.player_id())
		_status("ID скопирован"), false, 190))
	who.add_child(id_row)
	top.add_child(who)
	col.add_child(top)
	col.add_child(UI.label("Аватарка", 22))
	var grid := GridContainer.new()
	grid.columns = 8
	for i in Data.AVATARS:
		var index := i
		var b := UI.button("", func():
			Settings.set_value("avatar", index)
			Net.send_profile()
			show_screen("profile"), i == int(Settings.get_value("avatar")), 84)
		b.custom_minimum_size = Vector2(84, 84)
		var picture := UI.avatar(i)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(picture)
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
		grid.add_child(b)
	col.add_child(grid)
	var asks: int = Net.social["requests"].size()
	col.add_child(UI.icon_button("multi", "Друзья" + ("  (заявок: %d)" % asks if asks > 0 else ""), func():
		Net.send_profile()
		show_screen("friends"), false, 460))

func _person(card: Dictionary, status: String, color: Color) -> HBoxContainer:
	var r := UI.row(10)
	r.add_child(UI.avatar(card["avatar"], 56))
	var l := UI.label("%s   %s\n%s" % [card["nick"], card["id"], status], 20, color)
	l.custom_minimum_size.x = 390
	r.add_child(l)
	return r

func _screen_friends() -> void:
	var col := _dialog("ДРУЗЬЯ", "lobby" if not Net.room.is_empty() else "profile")
	col.add_child(UI.label("Мой ID: %s    %s" % [Net.player_id(), "● на связи" if Net.online_now else "○ нет связи с сервером"], 22))
	var add := UI.row()
	var input := _field(_friend_input, "ID друга", 280)
	input.text_changed.connect(func(t): _friend_input = t)
	add.add_child(input)
	for item in [["Найти", "find", 150], ["Добавить", "request", 180]]:
		var action: String = item[1]
		add.add_child(UI.button(item[0], func():
			var id := Net.clean_id(input.text)
			if id == "":
				_status("ID состоит из 8 знаков, например 7F3A-91C2")
			else:
				Net.social_action(action, id), action == "request", item[2]))
	col.add_child(add)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(760, 300)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := UI.column(8)
	scroll.add_child(list)
	col.add_child(scroll)
	for card in Net.social["requests"]:
		var id: String = card["id"]
		var r := _person(card, "хочет добавить вас в друзья", Color(1.0, 0.85, 0.4))
		r.add_child(UI.button("Принять", func(): Net.social_action("accept", id), true, 150))
		r.add_child(UI.button("✕", func(): Net.social_action("decline", id), false, 70))
		list.add_child(r)
	var known := {}
	for card in Net.social["friends"]:
		known[card["id"]] = card
	var saved: Dictionary = Settings.get_value("friends")
	for key in saved:
		var id: String = key
		var card: Dictionary = known.get(id, {"id": id, "nick": saved[id]["nick"], "avatar": saved[id]["avatar"], "online": false, "playing": false})
		var online: bool = card["online"]
		var state := "играет" if card.get("playing", false) else ("в сети" if online else "не в сети")
		var r := _person(card, state, Color(0.6, 1.0, 0.6) if online else Color(0.75, 0.78, 0.9))
		if online:
			r.add_child(UI.button("Позвать", func(): Net.invite(id), true, 150))
		var remove := UI.button("Удалить", func(): pass, false, 130)
		remove.pressed.connect(func():
			if remove.text == "Точно?":
				Net.social_action("remove", id)
			else:
				remove.text = "Точно?")
		r.add_child(remove)
		list.add_child(r)
	if list.get_child_count() == 0:
		list.add_child(UI.label("Пока никого. Обменяйтесь ID с другом и нажмите «Добавить».", 20))

func _on_social() -> void:
	# поля ввода не перерисовываем, пока в них печатают
	var focus := get_viewport().gui_get_focus_owner()
	if screen in ["friends", "main", "multi"] and not focus is LineEdit:
		show_screen(screen)

func _status(text: String) -> void:
	notice = text
	show_screen(screen)

func _invite_text() -> String:
	return "Заходи в мою комнату в RC Arena! Код: %s (Мультиплеер → ввести код)" % Net.room["code"]

func _share() -> void:
	DisplayServer.clipboard_set(_invite_text())
	if OS.has_feature("android"):
		var runtime: Object = Engine.get_singleton("AndroidRuntime")
		var Intent: Variant = JavaClassWrapper.wrap("android.content.Intent")
		var intent: Variant = Intent.Intent()
		intent.setAction(Intent.ACTION_SEND)
		intent.setType("text/plain")
		intent.putExtra(Intent.EXTRA_TEXT, _invite_text())
		runtime.getActivity().startActivity(Intent.createChooser(intent, "Пригласить друзей"))
	else:
		_status("Приглашение скопировано")

func _lobby_bots(room: Dictionary) -> String:
	var total := Net.car_count(room["players"].size(), room["bots"], room["mode"])
	if room["mode"] == "team":
		return "Команды %d × %d" % [total / 2, total / 2]
	return "Ботов: %d" % (total - room["players"].size())

## В командах счётчик ботов перепрыгивает сразу к следующему равному составу
func _bot_step(room: Dictionary) -> int:
	var humans: int = room["players"].size()
	var now := Net.car_count(humans, room["bots"], room["mode"])
	for step in range(1, 7):
		if Net.car_count(humans, (int(room["bots"]) + step) % 6, room["mode"]) != now:
			return step
	return 1

func _screen_lobby() -> void:
	var room: Dictionary = Net.room
	var host: bool = room["host"] == Net.my_id
	var col := UI.column(8)
	var head := UI.row()
	head.add_child(UI.button("←", func():
		Net.update("leave", true)
		Net.room = {}
		show_screen("multi"), false, 64))
	head.add_child(UI.label(room["code"], 40, UI.ACCENT))
	head.add_child(UI.button("Копировать код", func():
		DisplayServer.clipboard_set(room["code"])
		_status("Код скопирован"), false, 170))
	head.add_child(UI.button("Друзья", func(): show_screen("friends"), true, 170))
	head.add_child(UI.button("Поделиться", _share, false, 200))
	col.add_child(head)
	var mine := {}
	for i in Data.MAX_PLAYERS:
		if i < room["players"].size():
			var p: Dictionary = room["players"][i]
			if p["id"] == Net.my_id:
				mine = p
			var state := "нет связи" if not p["online"] else ("создатель" if p["id"] == room["host"] else ("ГОТОВ" if p["ready"] else "выбирает машину"))
			col.add_child(UI.label("●  %s — %s — %s" % [p["name"], Data.CARS[p["car"]]["name"], state], 20, Color(0.6, 1.0, 0.6) if p["ready"] else Color.WHITE))
		else:
			pass
	var modes := UI.row()
	for id in Data.MODES:
		var key: String = id
		var b := UI.button(Data.MODES[id], func(): Net.update("mode", key), id == room["mode"], 210)
		b.disabled = not host and id != room["mode"]
		modes.add_child(b)
	col.add_child(modes)
	col.add_child(_map_picker(room["mode"], room["map"], host, func(id): Net.update("map", id), 160.0))
	var actions := UI.row()
	actions.add_child(UI.button("Гараж", func(): show_screen("garage"), false, 180))
	if host:
		actions.add_child(UI.button(_lobby_bots(room), func(): Net.update("bots", (int(room["bots"]) + _bot_step(room)) % 6), false, 230))
		actions.add_child(UI.button(Data.LEVELS[room.get("level", 1)], func(): Net.update("level", (int(room.get("level", 1)) + 1) % 3), false, 190))
		actions.add_child(UI.button("▶  НАЧАТЬ МАТЧ", func(): Net.update("start", true), true, 260))
	else:
		actions.add_child(UI.button("Отменить" if mine.get("ready", false) else "ГОТОВ", func(): Net.update("ready", not mine.get("ready", false)), true, 260))
	col.add_child(actions)
	UI.center(page, UI.panel(col))

func _on_joined(_room: Dictionary) -> void:
	if not screen in ["garage", "friends"]:
		show_screen("lobby")

func _on_failed(message: String) -> void:
	notice = message
	show_screen("lobby" if not Net.room.is_empty() else (screen if screen in ["friends", "profile"] else "multi"))

func _slider(col: VBoxContainer, title: String, key: String, low: float, high: float, step: float) -> void:
	var r := UI.row()
	var l := UI.label(title, 24)
	l.custom_minimum_size.x = 360
	r.add_child(l)
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = step
	s.value = Settings.get_value(key)
	s.custom_minimum_size = Vector2(380, 48)
	s.value_changed.connect(func(v): Settings.set_value(key, v))
	r.add_child(s)
	col.add_child(r)

func _screen_settings() -> void:
	var col := _dialog("НАСТРОЙКИ")
	_slider(col, "Громкость звуков", "sfx", 0, 1, 0.05)
	_slider(col, "Чувствительность руля", "sensitivity", 0.5, 2.0, 0.1)
	_slider(col, "Размер кнопок", "button_scale", 0.7, 1.3, 0.05)
	_slider(col, "Поднять кнопки выше", "button_offset", 0, 120, 10)
	var r := UI.row()
	r.add_child(UI.button("Графика: " + ["низкая", "средняя", "высокая"][int(Settings.get_value("quality"))], func():
		Settings.set_value("quality", (int(Settings.get_value("quality")) + 1) % 3)
		show_screen("settings"), false, 260))
	r.add_child(UI.button("Лимит FPS: %d" % Settings.get_value("fps"), func():
		Settings.set_value("fps", 30 if int(Settings.get_value("fps")) == 60 else 60)
		show_screen("settings"), false, 200))
	r.add_child(UI.button("Счётчик: %s" % ("вкл" if Settings.get_value("show_fps") else "выкл"), func():
		Settings.set_value("show_fps", not Settings.get_value("show_fps"))
		show_screen("settings"), false, 180))
	col.add_child(r)
	var r2 := UI.row()
	r2.add_child(UI.button("Повороты: " + ("руль" if Settings.get_value("steering") == "wheel" else "кнопки"), func():
		Settings.set_value("steering", "buttons" if Settings.get_value("steering") == "wheel" else "wheel")
		show_screen("settings"), true, 320))
	r2.add_child(UI.button("Повороты: " + ("справа" if Settings.get_value("swap_sides") else "слева"), func():
		Settings.set_value("swap_sides", not Settings.get_value("swap_sides"))
		show_screen("settings"), false, 320))
	col.add_child(r2)
	var url := _field(Settings.get_value("server"), "Свой адрес сервера (пусто = по умолчанию)", 660)
	url.text_changed.connect(func(t): Settings.set_value("server", t.strip_edges()))
	col.add_child(url)
	col.add_child(UI.button("Об игре", func(): show_screen("about"), false, 220))

func _screen_about() -> void:
	var col := _dialog("ОБ ИГРЕ", "settings")
	col.add_child(UI.label("RC Arena 1.2\nАркада с радиоуправляемыми машинками.\nМодели и звуки созданы для этой игры.\nСделано на движке Godot (лицензия MIT).", 22))
