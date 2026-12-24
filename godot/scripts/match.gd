class_name Match
extends Node3D
## Правила матча. authority = true на сервере и в одиночной игре, false у сетевого клиента.

signal event(type: String, data: Variant)

var mode := "arena"
var map_id := "sky"
var players: Array = []
var authority := true
var local_id := 1
var map: ArenaMap
var cars := {}            # id -> Car
var time := -3.0          # отрицательное время = обратный отсчёт
var over := false
var over_seen := false   # клиент получил итоги
var out_order: Array = [] # кто выбыл, по порядку
var race := {}            # id -> {next, lap, finish}
var first_finish := -1.0
var _last_count := 9
var _tick := 0
var _prop_targets := {}
var brains := {}
var level := 1            # сложность ботов 0..2
const LAPS := 3

func _init(config := {}, is_authority := true, me := 1) -> void:
	if config.is_empty():
		return
	mode = config["mode"]
	map_id = config["map"]
	players = config["players"]
	level = config.get("level", 1)
	authority = is_authority
	local_id = me

func _ready() -> void:
	map = ArenaMap.new(map_id)
	add_child(map)
	for i in players.size():
		var p: Dictionary = players[i]
		var car := Car.new()
		car.setup(p["car"])
		car.id = p["id"]
		car.nick = p["name"]
		car.team = p.get("team", -1)
		car.puppet = not authority
		car.wet = map.wet
		car.race = mode == "race"
		car.transform = map.spawns[i]
		add_child(car)
		cars[car.id] = car
		race[car.id] = {"next": 0, "lap": 0, "finish": -1.0}

func started() -> bool:
	return time >= 0.0

func set_input(id: int, throttle: float, steer: float, nitro: bool, push: bool) -> void:
	var car: Car = cars.get(id)
	if car:
		car.throttle = clampf(throttle, -1, 1) if started() and not over else 0.0
		car.steer = clampf(steer, -1, 1)
		car.nitro_held = nitro and started()
		car.push_held = push and started() and not over and mode != "race"

func _physics_process(delta: float) -> void:
	if not authority:
		time += delta
		for i in _prop_targets:
			var p: Node3D = map.props[i]
			p.transform = p.transform.interpolate_with(_prop_targets[i], 1.0 - exp(-14.0 * delta))
		return
	if over:
		return
	time += delta
	if time < 0.0:
		var n := int(ceil(-time))
		if n != _last_count:
			_last_count = n
			emit("count", n)
		return
	if _last_count != 0:
		_last_count = 0
		emit("count", 0)
	for prop in map.props:
		# страховка: предмет оказался под платформой — возвращаем на место
		if mode != "race" and prop.position.y < -0.7 and Vector2(prop.position.x, prop.position.z).length() < map.radius - 2.0:
			prop.linear_velocity = Vector3.ZERO
			prop.position = prop.get_meta("home") + Vector3(0, 0.3, 0)
			prop.set_meta("rescued", true)
		if prop.visible and prop.position.y < -12.0:
			prop.visible = false
			prop.set_deferred("freeze", true)
	for player in players:
		if player.get("bot", false):
			Bot.drive(self, player["id"])
	for car in cars.values():
		if car.can_push():
			_push(car)
		if car.alive and car.position.y < -8.0:
			_fell(car)
		if mode == "race" and car.alive:
			_progress(car)
	_check_end()

func emit(type: String, data: Variant) -> void:
	event.emit(type, data)

func _push(source: Car) -> void:
	source.cooldown = Car.WAVE_COOLDOWN
	emit("push", [source.id, source.position])
	for car in cars.values():
		if car == source or not car.alive or (source.team >= 0 and car.team == source.team):
			continue
		var diff: Vector3 = car.position - source.position
		diff.y = 0
		var dist := diff.length()
		if dist < Car.WAVE_RADIUS:
			var strength: float = Car.WAVE_POWER * source.info["push"] * (1.0 - 0.5 * dist / Car.WAVE_RADIUS)
			car.hit(diff.normalized() * strength + Vector3.UP * 5.0)
			emit("hit", [car.id, strength])

func car_crashed(car: Car, force: float) -> void:
	if authority:
		emit("crash", [car.id, force])

func _fell(car: Car) -> void:
	if mode == "race":
		_respawn(car)
		return
	car.alive = false
	out_order.append(car.id)
	car.set_deferred("freeze", true)
	car.visible = false
	car.collision_layer = 0
	car.collision_mask = 0
	emit("out", car.id)

func _respawn(car: Car) -> void:
	var next: int = race[car.id]["next"]
	var total := map.checkpoints.size()
	var from: Vector3 = map.checkpoints[posmod(next - 1, total)] if next > 0 or race[car.id]["lap"] > 0 else map.track[0]
	var dir := map.checkpoints[next % total] - from
	car.teleport(Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), from + Vector3(0, 1.5, 0)))

func _progress(car: Car) -> void:
	var r: Dictionary = race[car.id]
	if r["finish"] >= 0.0:
		return
	if car.position.distance_to(map.checkpoints[r["next"]]) < 9.0:
		r["next"] += 1
		if r["next"] >= map.checkpoints.size():
			r["next"] = 0
			r["lap"] += 1
			if r["lap"] >= LAPS:
				r["finish"] = time
				if first_finish < 0.0:
					first_finish = time
		emit("race", [car.id, r["lap"], r["next"], r["finish"]])

func standings() -> Array:
	var ids := cars.keys()
	if mode == "race":
		var score := func(id):
			var r: Dictionary = race[id]
			if r["finish"] >= 0.0:
				return 1000000.0 - r["finish"]
			var done: float = r["lap"] * map.checkpoints.size() + r["next"]
			return done * 1000.0 - cars[id].position.distance_to(map.checkpoints[r["next"]])
		ids.sort_custom(func(a, b): return score.call(a) > score.call(b))
	else:
		ids.sort_custom(func(a, b):
			var ia := out_order.find(a)
			var ib := out_order.find(b)
			return (999 if ia < 0 else ia) > (999 if ib < 0 else ib))
	return ids

func _check_end() -> void:
	var alive := cars.values().filter(func(c): return c.alive)
	var done := false
	var winner := ""
	if mode == "race":
		var finished := 0
		for r in race.values():
			finished += int(r["finish"] >= 0.0)
		done = finished == cars.size() or (first_finish >= 0.0 and time - first_finish > 30.0) or time > 420.0
		if done:
			winner = cars[standings()[0]].nick
	elif mode == "team":
		var teams := {}
		for c in alive:
			teams[c.team] = true
		done = teams.size() <= 1 or time > 180.0
		if done:
			winner = "Ничья" if teams.size() != 1 else ["Синяя команда", "Красная команда"][teams.keys()[0]]
	else:
		done = alive.size() <= 1 or time > 180.0
		if done:
			winner = alive[0].nick if alive.size() == 1 else "Ничья"
	if done:
		over = true
		halt()
		var rows: Array = []
		for id in standings():
			rows.append({"id": id, "name": cars[id].nick, "team": cars[id].team, "alive": cars[id].alive,
				"lap": race[id]["lap"], "finish": race[id]["finish"]})
		emit("end", {"winner": winner, "rows": rows, "mode": mode})

# ---------- боты ----------
func halt() -> void:
	for car in cars.values():
		car.halt()
	for prop in map.props:
		prop.set_deferred("freeze", true)

# ---------- сеть ----------
func snapshot() -> Array:
	var states: Array = []
	for car in cars.values():
		states.append(car.get_state())
	_tick += 1
	var moved: Array = []
	for i in map.props.size():
		var p: RigidBody3D = map.props[i]
		if _tick % 30 == 0 or not (p.sleeping or p.freeze):
			var q := p.quaternion
			moved.append([i, p.position.x, p.position.y, p.position.z, q.x, q.y, q.z, q.w, p.visible])
	return [time, states, moved]

func apply_snapshot(data: Array) -> void:
	if over:
		return
	time = data[0]
	for s in data[2]:
		var i := int(s[0])
		_prop_targets[i] = Transform3D(Basis(Quaternion(s[4], s[5], s[6], s[7]).normalized()), Vector3(s[1], s[2], s[3]))
		map.props[i].visible = s[8]
	for s in data[1]:
		var car: Car = cars.get(int(s[0]))
		if car:
			car.set_state(s)
			car.visible = car.alive

func apply_event(type: String, data: Variant) -> void:
	if type == "end":
		over_seen = true
		over = true
		halt()
	if type == "race":
		race[data[0]] = {"lap": data[1], "next": data[2], "finish": data[3]}
	elif type == "out":
		out_order.append(data)
		cars[data].alive = false
		cars[data].visible = false
