extends Node
## Переключает меню и матч. С ключом --server становится выделенным сервером.

var current: Node
var config := {}
var online := false
var _cover: ColorRect
var _fade: Tween
var _toast: Control
var _layer: CanvasLayer

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if "--server" in args or OS.has_feature("dedicated_server"):
		var port := int(OS.get_environment("PORT")) if OS.get_environment("PORT") != "" else 8910
		for a in args:
			if a.begins_with("--port="):
				port = int(a.get_slice("=", 1))
		Net.start_server(port)
		return
	Net.match_started.connect(func(c): _play(c, true))
	Net.joined.connect(_on_room)
	Net.failed.connect(_on_failed)
	_layer = CanvasLayer.new()
	_layer.layer = 20
	add_child(_layer)
	_cover = ColorRect.new()
	_cover.color = Color(0.04, 0.06, 0.13)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_cover)
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var title := UI.label("RC Arena", 72, UI.ACCENT)
	var holder := UI.center(_cover, title)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Net.invited.connect(_on_invite)
	Net.notice_received.connect(func(text):
		if current.has_method("_net_event"):
			_show_toast(text, Callable()))
	var known := {}
	Net.social_changed.connect(func():
		for card in Net.social["requests"]:
			if not known.has(card["id"]):
				known[card["id"]] = true
				_show_toast("%s хочет дружить (Профиль → Друзья)" % card["nick"], Callable()))
	_menu()

## Экран закрывается тёмной заставкой, пока новая сцена рисует первые кадры, и плавно открывается
func _reveal() -> void:
	if _cover == null:
		return
	if _fade:
		_fade.kill()         # прошлое открытие не должно спрятать новую заставку
	_cover.modulate.a = 1.0
	_cover.show()
	for i in 4:
		await get_tree().process_frame
	_fade = create_tween()
	_fade.tween_property(_cover, "modulate:a", 0.0, 0.3)
	_fade.tween_callback(_cover.hide)

func _on_invite(card: Dictionary, code: String) -> void:
	_show_toast("%s зовёт в комнату %s" % [card["nick"], code], func():
		if current.has_method("_net_event"):
			if online:
				Net.update("leave", true)
				Net.room = {}
				online = false
			else:
				_menu()
		Net.join_room(code))

func _show_toast(text: String, accept: Callable) -> void:
	if _toast:
		_toast.queue_free()
	var row := UI.row()
	row.add_child(UI.label(text, 24))
	var panel := UI.panel(row)
	_toast = panel
	if accept.is_valid():
		row.add_child(UI.button("Войти", func():
			panel.queue_free()
			_toast = null
			accept.call(), true, 140))
	row.add_child(UI.button("✕", func():
		panel.queue_free()
		_toast = null, false, 70))
	_layer.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 12)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	get_tree().create_timer(20.0 if accept.is_valid() else 5.0).timeout.connect(func():
		if is_instance_valid(panel):
			panel.queue_free()
			if _toast == panel:
				_toast = null)

func _swap(node: Node) -> void:
	if current:
		current.queue_free()
		remove_child(current)
	current = node
	add_child(node)
	_reveal()

func _menu() -> void:
	var menu: Node = preload("res://scripts/menu.gd").new()
	menu.play.connect(func(c): _play(c, false))
	_swap(menu)

func _play(c: Dictionary, is_online: bool) -> void:
	config = c
	online = is_online
	var game: Node = preload("res://scripts/game.gd").new(c, is_online)
	game.finished.connect(_on_finished)
	_swap(game)

func _on_finished(what: String) -> void:
	match what:
		"rematch":
			if online:
				Net.update("rematch", true)
			else:
				_play(config, false)
		"lobby":
			Net.update("lobby", true)
		"menu":
			if online:
				Net.update("leave", true)
				Net.room = {}
			_menu()

# создатель вернул всех в лобби
func _on_room(_room: Dictionary) -> void:
	if online and current.has_method("_net_event") and current.game.over_seen:
		online = false
		_menu()

func _on_failed(_message: String) -> void:
	if online and current.has_method("_net_event") and Net.room.is_empty():
		online = false
		_menu()
