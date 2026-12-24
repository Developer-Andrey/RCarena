extends Node
## Сеть: WebSocket. Один и тот же код работает в клиенте и на выделенном сервере.
## Запуск сервера:  godot --headless --path godot -- --server --port=8910

signal joined(room: Dictionary)          # лобби изменилось
signal failed(message: String)
signal match_started(config: Dictionary)
signal snapshot_received(data: Array)
signal event_received(type: String, data: Variant)
signal social_changed                    # друзья, заявки или связь с сервером изменились
signal invited(info: Dictionary, code: String)
signal notice_received(message: String)

const TICK := 1.0 / 30.0
const GRACE := 30.0                      # сколько секунд держим место после обрыва

var is_server := false
var my_id := 0
var room := {}                           # копия лобби у клиента
var rooms := {}                          # только на сервере: code -> комната
var peers := {}                          # только на сервере: peer -> [code, id]
var token := ""
var _pending: Callable
var online_now := false                  # есть связь с сервером
var social := {"friends": [], "requests": []}
var _retry := 0.0
var _deadline := 0
var _url := ""
var _invite_after := ""
# сервер: профили и друзья
var db := {}
var online_ids := {}                     # id -> peer
var peer_ids := {}                       # peer -> id
var _dirty := false
var _save_clock := 0.0
const DB_PATH := "user://players.json"
var _clock := 0.0

func _ready() -> void:
	if str(Settings.values.get("token", "")) == "":
		Settings.set_value("token", Crypto.new().generate_random_bytes(24).hex_encode())
	token = Settings.values["token"]
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(func():
		var was_in_room := not room.is_empty()
		_disconnect()
		if was_in_room:
			failed.emit("Связь с сервером потеряна. Войдите по тому же коду."))
	multiplayer.peer_disconnected.connect(_on_peer_left)

## Открытый ID игрока получается из секретного ключа: сам ключ никому не показывается
static func id_of(key: String) -> String:
	var h := key.sha256_text().left(8).to_upper()
	return h.left(4) + "-" + h.right(4)

func player_id() -> String:
	return id_of(token)

static func clean_id(text: String) -> String:
	var h := text.to_upper().replace("-", "").replace(" ", "")
	return h.left(4) + "-" + h.substr(4) if h.length() == 8 else ""

func start_server(port: int) -> void:
	is_server = true
	var peer := WebSocketMultiplayerPeer.new()
	var error := peer.create_server(port)
	if error != OK:
		push_error("Порт %d занят" % port)
		get_tree().quit(1)
		return
	multiplayer.multiplayer_peer = peer
	_load_db()
	print("RC Arena server: порт %d" % port)

func connected() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer is WebSocketMultiplayerPeer and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

func _open() -> bool:
	var peer := multiplayer.multiplayer_peer
	if peer is WebSocketMultiplayerPeer and peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED:
		return true
	_url = Settings.server_url()
	var ws := WebSocketMultiplayerPeer.new()
	ws.handshake_timeout = 60.0           # бесплатный сервер может «просыпаться» около минуты
	if ws.create_client(_url) != OK:
		return false
	multiplayer.multiplayer_peer = ws
	return true

func _connect_then(action: Callable) -> void:
	if connected():
		action.call()
		return
	_pending = action
	_deadline = Time.get_ticks_msec() + 90000
	if not _open():
		_pending = Callable()
		failed.emit("Неверный адрес сервера")

func _on_connected() -> void:
	online_now = true
	c_hello.rpc_id(1, token, Settings.get_value("nick"), Settings.get_value("avatar"), Settings.get_value("friends").keys())
	if _pending.is_valid():
		_pending.call()
		_pending = Callable()
	social_changed.emit()

func _on_connection_failed() -> void:
	_close_peer()
	_retry = 3.0
	if _pending.is_valid() and Time.get_ticks_msec() > _deadline:
		_pending = Callable()
		failed.emit("Сервер не отвечает. Проверьте интернет и адрес в настройках.")

func _close_peer() -> void:
	if multiplayer.multiplayer_peer is WebSocketMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()

func _disconnect() -> void:
	_close_peer()
	room = {}
	online_now = false
	social = {"friends": [], "requests": []}
	_retry = 3.0
	social_changed.emit()

## Выйти из комнаты (связь с сервером остаётся: нужна для друзей)
func leave() -> void:
	room = {}
	_invite_after = ""

## Клиент держит соединение, чтобы друзья видели статус и приходили приглашения
func _process(delta: float) -> void:
	if is_server:
		return
	if online_now and _url != Settings.server_url():
		_disconnect()
	_retry -= delta
	if _retry <= 0.0 and not connected():
		_retry = 8.0
		_open()

func send_profile() -> void:
	if connected():
		c_hello.rpc_id(1, token, Settings.get_value("nick"), Settings.get_value("avatar"), Settings.get_value("friends").keys())

func social_action(action: String, target: String) -> void:
	if action == "remove":
		var list: Dictionary = Settings.get_value("friends")
		list.erase(target)
		Settings.set_value("friends", list)
	if not connected():
		social_changed.emit()
		failed.emit("Нет связи с сервером")
		return
	c_social.rpc_id(1, action, target)

func invite(target: String) -> void:
	if not connected():
		failed.emit("Нет связи с сервером")
	elif room.is_empty():
		_invite_after = target
		create_room()
	else:
		c_social.rpc_id(1, "invite", target)

# ---------- запросы клиента ----------
func create_room() -> void:
	_connect_then(func(): c_create.rpc_id(1, Settings.get_value("nick"), Settings.get_value("car"), token))

func join_room(code: String) -> void:
	_connect_then(func(): c_join.rpc_id(1, ("RC" + code.strip_edges().to_upper().trim_prefix("RC")), Settings.get_value("nick"), Settings.get_value("car"), token))

func update(key: String, value: Variant) -> void:
	c_update.rpc_id(1, key, value)

func send_input(throttle: float, steer: float, nitro: bool, push: bool) -> void:
	c_input.rpc_id(1, throttle, steer, nitro, push)

# ---------- профили и друзья ----------
func _load_db() -> void:
	if FileAccess.file_exists(DB_PATH):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DB_PATH))
		if data is Dictionary:
			db = data

func _save_db() -> void:
	var file := FileAccess.open(DB_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(db))

func _record(id: String) -> Dictionary:
	if not db.has(id):
		db[id] = {"nick": "Игрок", "avatar": 0, "friends": {}, "requests": {}, "removed": {}}
	return db[id]

func _card(id: String) -> Dictionary:
	var r: Dictionary = db.get(id, {})
	return {"id": id, "nick": r.get("nick", ""), "avatar": int(r.get("avatar", 0))}

func _mutual(a: String, b: String) -> bool:
	return db.has(a) and db.has(b) and db[a]["friends"].has(b) and db[b]["friends"].has(a)

@rpc("any_peer", "reliable")
func c_hello(key: String, nick: String, avatar: int, friends: Array) -> void:
	if not is_server or key.length() < 8 or key.length() > 128:
		return
	var peer := multiplayer.get_remote_sender_id()
	var id := id_of(key)
	online_ids[id] = peer
	peer_ids[peer] = id
	var r := _record(id)
	r["nick"] = nick.strip_edges().left(14)
	r["avatar"] = clampi(avatar, 0, Data.AVATARS - 1)
	# телефон хранит свой список друзей: так он переживает перезапуск бесплатного сервера
	for other in friends.slice(0, 100):
		if other is String and clean_id(other) == other and other != id and not r["removed"].has(other):
			r["friends"][other] = true
	_dirty = true
	_push_around(id)

## Отправить состояние игроку и его друзьям (у них меняется статус)
func _push_around(id: String) -> void:
	_push_social(id)
	for other in db.get(id, {}).get("friends", {}):
		_push_social(other)

func _push_social(id: String) -> void:
	if not online_ids.has(id) or not db.has(id):
		return
	var r: Dictionary = db[id]
	var friends: Array = []
	for other in r["friends"]:
		var card := _card(other)
		var mutual := _mutual(id, other)
		card["mutual"] = mutual
		card["online"] = mutual and online_ids.has(other)
		card["playing"] = card["online"] and peers.has(online_ids[other])
		friends.append(card)
	var requests: Array = []
	for other in r["requests"]:
		requests.append(_card(other))
	s_social.rpc_id(online_ids[id], {"friends": friends, "requests": requests, "removed": r["removed"].keys()})

func _befriend(a: String, b: String) -> void:
	for pair in [[a, b], [b, a]]:
		var r := _record(pair[0])
		r["friends"][pair[1]] = true
		r["requests"].erase(pair[1])
		r["removed"].erase(pair[1])

func _tell(peer: int, message: String) -> void:
	s_notice.rpc_id(peer, message)

@rpc("any_peer", "reliable")
func c_social(action: String, target: String) -> void:
	if not is_server:
		return
	var peer := multiplayer.get_remote_sender_id()
	if not peer_ids.has(peer):
		return
	var id: String = peer_ids[peer]
	var me := _record(id)
	if action == "find" or action == "request":
		if target == id:
			_tell(peer, "Это ваш собственный ID")
			return
		if not db.has(target):
			_tell(peer, "Игрок не найден. Пусть друг откроет игру с этим же сервером.")
			return
	match action:
		"find":
			s_found.rpc_id(peer, _card(target))
		"request":
			var other := _record(target)
			if _mutual(id, target):
				_tell(peer, "Вы уже друзья")
			elif me["requests"].has(target) or other["friends"].has(id):
				_befriend(id, target)
				_tell(peer, "Теперь вы друзья")
			elif other["requests"].size() < 30:
				me["removed"].erase(target)
				other["requests"][id] = true
				_tell(peer, "Заявка отправлена")
		"accept":
			if me["requests"].has(target):
				_befriend(id, target)
		"decline":
			me["requests"].erase(target)
		"remove":
			me["friends"].erase(target)
			me["removed"][target] = true
			if db.has(target):
				db[target]["friends"].erase(id)
				db[target]["removed"][id] = true
		"invite":
			if _mutual(id, target) and online_ids.has(target) and peers.has(peer):
				s_invite.rpc_id(online_ids[target], _card(id), peers[peer][0])
				_tell(peer, "Приглашение отправлено")
			else:
				_tell(peer, "Друг сейчас не в сети")
			return
		_:
			return
	_dirty = true
	_push_social(id)
	_push_social(target)

@rpc("authority", "reliable")
func s_social(state: Dictionary) -> void:
	var list: Dictionary = Settings.get_value("friends")
	for gone in state.get("removed", []):
		list.erase(gone)
	var shown: Array = state["friends"]
	for card in shown:
		var old: Dictionary = list.get(card["id"], {})
		if card["nick"] == "":          # сервер перезапускался и ещё не видел этого друга
			card["nick"] = old.get("nick", card["id"])
			card["avatar"] = old.get("avatar", 0)
		list[card["id"]] = {"nick": card["nick"], "avatar": card["avatar"]}
	Settings.set_value("friends", list)
	social = {"friends": shown, "requests": state["requests"]}
	social_changed.emit()

@rpc("authority", "reliable")
func s_found(card: Dictionary) -> void:
	notice_received.emit("Найден игрок: %s (%s)" % [card["nick"], card["id"]])

@rpc("authority", "reliable")
func s_invite(card: Dictionary, code: String) -> void:
	invited.emit(card, code)

# ---------- сервер ----------
func _new_player(peer: int, nick: String, car: int, key: String, id: int) -> Dictionary:
	return {"id": id, "peer": peer, "name": nick.strip_edges().left(14), "car": clampi(car, 0, Data.CARS.size() - 1),
		"ready": false, "token": key, "gone": 0.0}

@rpc("any_peer", "reliable")
func c_create(nick: String, car: int, key: String) -> void:
	if not is_server:
		return
	var peer := multiplayer.get_remote_sender_id()
	_on_peer_left(peer)
	var code := ""
	while code == "" or rooms.has(code):
		code = "RC%04d" % randi_range(0, 9999)
	rooms[code] = {"code": code, "host": 1, "mode": "arena", "map": "sky", "bots": 0, "level": 1, "next_id": 2,
		"players": [_new_player(peer, nick, car, key, 1)], "world": null, "results": {}}
	peers[peer] = [code, 1]
	_send_room(code)

@rpc("any_peer", "reliable")
func c_join(code: String, nick: String, car: int, key: String) -> void:
	if not is_server:
		return
	var peer := multiplayer.get_remote_sender_id()
	_on_peer_left(peer)
	if not rooms.has(code):
		s_failed.rpc_id(peer, "Комната %s не найдена" % code)
		return
	var r: Dictionary = rooms[code]
	for p in r["players"]:
		if p["token"] == key and p["peer"] == 0:      # возвращение после обрыва
			p["peer"] = peer
			p["gone"] = 0.0
			peers[peer] = [code, p["id"]]
			_send_room(code)
			if r["world"] != null:
				s_start.rpc_id(peer, _config(r))
			return
	if r["world"] != null:
		s_failed.rpc_id(peer, "Матч уже идёт, дождитесь конца")
		return
	if r["players"].size() >= Data.MAX_PLAYERS:
		s_failed.rpc_id(peer, "Комната заполнена")
		return
	var id: int = r["next_id"]
	r["next_id"] += 1
	r["players"].append(_new_player(peer, nick, car, key, id))
	peers[peer] = [code, id]
	_send_room(code)

@rpc("any_peer", "reliable")
func c_update(key: String, value: Variant) -> void:
	if not is_server:
		return
	var peer := multiplayer.get_remote_sender_id()
	if not peers.has(peer):
		return
	var code: String = peers[peer][0]
	var r: Dictionary = rooms[code]
	var me := _player(r, peers[peer][1])
	var host: bool = me["id"] == r["host"]
	match key:
		"car":
			if r["world"] == null and value is int:
				me["car"] = clampi(value, 0, Data.CARS.size() - 1)
		"ready":
			me["ready"] = bool(value)
		"mode":
			if host and r["world"] == null and Data.MODES.has(value):
				r["mode"] = value
				r["map"] = Data.maps_for(value)[0]
		"map":
			if host and r["world"] == null and value in Data.maps_for(r["mode"]):
				r["map"] = value
		"bots":
			if host and r["world"] == null:
				r["bots"] = clampi(int(value), 0, Data.MAX_PLAYERS - 1)
		"level":
			if host and r["world"] == null:
				r["level"] = clampi(int(value), 0, 2)
		"start":
			if host and r["world"] == null:
				_start(r)
				return
		"lobby":
			if host:
				_stop(r)
				for p in r["players"]:
					p["ready"] = false
		"rematch":
			if host:
				_stop(r)
				_start(r)
				return
		"leave":
			peers.erase(peer)
			r["players"].erase(me)
			_after_leave(code)
			return
	_send_room(code)

@rpc("any_peer", "unreliable_ordered")
func c_input(throttle: float, steer: float, nitro: bool, push: bool) -> void:
	if not is_server:
		return
	var peer := multiplayer.get_remote_sender_id()
	if peers.has(peer):
		var world: Variant = rooms[peers[peer][0]]["world"]
		if world != null:
			world.get_child(0).set_input(peers[peer][1], throttle, steer, nitro, push)

func _online(p: Dictionary) -> bool:
	return p["peer"] > 0 and p["peer"] in multiplayer.get_peers()

func _player(r: Dictionary, id: int) -> Dictionary:
	for p in r["players"]:
		if p["id"] == id:
			return p
	return {}

## Сколько машин будет в матче. В командной битве команды всегда равны.
static func car_count(humans: int, bots: int, mode: String) -> int:
	var total := maxi(mini(humans + bots, Data.MAX_PLAYERS), humans)
	if mode == "team":
		total = maxi(total, 2)
		if total % 2 == 1:
			total += 1          # не больше MAX_CARS = 6
	return total

static func roster(players: Array, bots: int, mode: String) -> Array:
	var list: Array = []
	for p in players:
		list.append({"id": p["id"], "name": p["name"], "car": p["car"], "bot": false})
	var total := car_count(players.size(), bots, mode)
	for i in total - players.size():
		list.append({"id": 100 + i, "name": "Бот %d" % (i + 1), "car": randi() % Data.CARS.size(), "bot": true})
	for i in list.size():
		list[i]["team"] = i % 2 if mode == "team" else -1
	return list

func _config(r: Dictionary) -> Dictionary:
	return {"mode": r["mode"], "map": r["map"], "level": r["level"], "players": r["roster"]}

func _start(r: Dictionary) -> void:
	var others: Array = r["players"].filter(func(p): return p["id"] != r["host"])
	if others.any(func(p): return not p["ready"]):
		s_failed_soft(r["host"], r, "Не все игроки готовы")
		return
	var bots: int = r["bots"]
	if r["players"].size() + bots < 2:
		bots = 1
	r["roster"] = roster(r["players"], bots, r["mode"])
	# каждая комната живёт в своём физическом мире
	var world := SubViewport.new()
	world.own_world_3d = true
	world.size = Vector2i(2, 2)
	world.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(world)
	var game := Match.new(_config(r), true)
	game.event.connect(_on_room_event.bind(r))
	world.add_child(game)
	r["world"] = world
	for p in r["players"]:
		if _online(p):
			s_start.rpc_id(p["peer"], _config(r))
	_send_room(r["code"])

func s_failed_soft(id: int, r: Dictionary, message: String) -> void:
	var p := _player(r, id)
	if p and _online(p):
		s_notice.rpc_id(p["peer"], message)

func _stop(r: Dictionary) -> void:
	if r["world"] != null:
		r["world"].queue_free()
		r["world"] = null

func _on_room_event(type: String, data: Variant, r: Dictionary) -> void:
	for p in r["players"]:
		if _online(p):
			s_event.rpc_id(p["peer"], type, data)

func _send_room(code: String) -> void:
	var r: Dictionary = rooms[code]
	var public := {"code": code, "host": r["host"], "mode": r["mode"], "map": r["map"], "bots": r["bots"], "level": r["level"], "players": []}
	for p in r["players"]:
		public["players"].append({"id": p["id"], "name": p["name"], "car": p["car"], "ready": p["ready"], "online": p["peer"] > 0})
	for p in r["players"]:
		if _online(p):
			s_room.rpc_id(p["peer"], public, p["id"])

func _on_peer_left(peer: int) -> void:
	if not is_server:
		return
	if peer_ids.has(peer) and not multiplayer.get_peers().has(peer):
		var id: String = peer_ids[peer]
		peer_ids.erase(peer)
		if online_ids.get(id, 0) == peer:
			online_ids.erase(id)
			_push_around(id)
	if not peers.has(peer):
		return
	var code: String = peers[peer][0]
	var r: Dictionary = rooms[code]
	var p := _player(r, peers[peer][1])
	peers.erase(peer)
	p["peer"] = 0
	if r["world"] != null:
		r["world"].get_child(0).set_input(p["id"], 0, 0, false, false)
	else:
		r["players"].erase(p)
	_after_leave(code)

func _after_leave(code: String) -> void:
	var r: Dictionary = rooms[code]
	var online: Array = r["players"].filter(func(p): return p["peer"] > 0)
	if online.is_empty():
		_stop(r)
		rooms.erase(code)
		return
	if not online.any(func(p): return p["id"] == r["host"]):
		r["host"] = online[0]["id"]
	_send_room(code)

func _physics_process(delta: float) -> void:
	if not is_server:
		return
	_clock += delta
	_save_clock += delta
	if _dirty and _save_clock > 5.0:
		_dirty = false
		_save_clock = 0.0
		_save_db()
	var send := _clock >= TICK
	if send:
		_clock = 0.0
	for code in rooms.keys():
		var r: Dictionary = rooms[code]
		for p in r["players"].duplicate():
			if p["peer"] == 0:
				p["gone"] += delta
				if p["gone"] > GRACE:
					r["players"].erase(p)
		if send and r["world"] != null:
			var data: Array = r["world"].get_child(0).snapshot()
			for p in r["players"]:
				if _online(p):
					s_snapshot.rpc_id(p["peer"], data)

# ---------- ответы сервера ----------
@rpc("authority", "reliable")
func s_room(info: Dictionary, me: int) -> void:
	room = info
	my_id = me
	joined.emit(info)
	if _invite_after != "":
		c_social.rpc_id(1, "invite", _invite_after)
		_invite_after = ""

@rpc("authority", "reliable")
func s_failed(message: String) -> void:
	leave()
	failed.emit(message)

@rpc("authority", "reliable")
func s_notice(message: String) -> void:
	notice_received.emit(message)

@rpc("authority", "reliable")
func s_start(config: Dictionary) -> void:
	match_started.emit(config)

@rpc("authority", "reliable")
func s_event(type: String, data: Variant) -> void:
	event_received.emit(type, data)

@rpc("authority", "unreliable_ordered")
func s_snapshot(data: Array) -> void:
	snapshot_received.emit(data)
