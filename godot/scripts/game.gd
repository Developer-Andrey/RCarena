extends Node3D
## Связывает матч, камеру, HUD и эффекты на стороне игрока

signal finished(where: String)

var config: Dictionary
var online := false
var game: Match
var hud: CanvasLayer
var camera: Camera3D
var heading := Vector3.FORWARD
var shake := 0.0
var rain: CPUParticles3D
var marks: MultiMesh
var mark_index := 0
var _prop_last := {}
var _prop_speed := {}
var _quiet := 0

func _init(c := {}, is_online := false) -> void:
	config = c
	online = is_online

func _ready() -> void:
	var me: int = Net.my_id if online else 1
	game = Match.new(config, not online, me)
	game.event.connect(_on_event)
	add_child(game)
	camera = Camera3D.new()
	camera.fov = 72.0
	camera.far = 500.0
	add_child(camera)
	var car: Car = game.cars[me]
	heading = car.basis.z
	camera.position = car.position - heading * 7.5 + Vector3.UP * 3.8
	camera.look_at(car.position + Vector3.UP)
	camera.current = true
	var listener := AudioListener3D.new()
	camera.add_child(listener)
	listener.make_current()
	hud = preload("res://scripts/hud.gd").new(game)
	hud.is_host = not online or Net.room.get("host", 0) == Net.my_id
	hud.action.connect(_on_action)
	add_child(hud)
	_skids()
	if game.map.wet:
		_rain()
	_ambient("rain" if game.map.wet else "wind", -10.0 if game.map.wet else -20.0)
	if online:
		Net.snapshot_received.connect(game.apply_snapshot)
		Net.event_received.connect(_net_event)

func _ambient(id: String, volume: float) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = Sfx.stream(id, true)
	p.bus = "SFX"
	p.volume_db = volume
	add_child(p)
	p.play()

func _rain() -> void:
	rain = CPUParticles3D.new()
	rain.amount = [300, 700, 1200][int(Settings.get_value("quality"))]
	rain.lifetime = 0.8
	rain.preprocess = 1.0
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(18, 1, 18)
	rain.direction = Vector3.DOWN
	rain.spread = 3.0
	rain.initial_velocity_min = 16.0
	rain.initial_velocity_max = 20.0
	rain.gravity = Vector3(0, -10, 0)
	var drop := BoxMesh.new()
	drop.size = Vector3(0.015, 0.45, 0.015)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.85, 1.0, 0.5)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = m
	rain.mesh = drop
	add_child(rain)

func _skids() -> void:
	var quad := BoxMesh.new()
	quad.size = Vector3(0.2, 0.004, 0.55)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0, 0, 0, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.material = m
	marks = MultiMesh.new()
	marks.transform_format = MultiMesh.TRANSFORM_3D
	marks.mesh = quad
	marks.instance_count = 400
	for i in marks.instance_count:
		marks.set_instance_transform(i, Transform3D(Basis(), Vector3(0, -500, 0)))
	var n := MultiMeshInstance3D.new()
	n.multimesh = marks
	add_child(n)

func _draw_skids() -> void:
	for car in game.cars.values():
		var v: Vector3 = car._net_vel if car.puppet else car.linear_velocity
		if not car.alive or absf(v.dot(car.global_basis.x)) < 3.0:
			continue
		for w in car.wheels:
			if not w["front"] and w.get("length", Car.REST) < Car.REST:
				var p: Vector3 = car.global_transform * (w["mount"] as Vector3)
				p.y -= w["length"] + car.radius - 0.03
				marks.set_instance_transform(mark_index, Transform3D(Basis(Vector3.UP, atan2(v.x, v.z)), p))
				mark_index = (mark_index + 1) % marks.instance_count

func _prop_sounds(delta: float) -> void:
	for i in game.map.props.size():
		var p: RigidBody3D = game.map.props[i]
		var sound: String = p.get_meta("sound")
		if sound == "" or not p.visible:
			continue
		var velocity: Vector3 = (p.position - _prop_last.get(i, p.position)) / delta
		var jolt: float = (velocity - _prop_speed.get(i, Vector3.ZERO)).length()
		_prop_last[i] = p.position
		_prop_speed[i] = velocity
		if jolt > 2.5 and game.time > 1.0 and Time.get_ticks_msec() > _quiet:
			_quiet = Time.get_ticks_msec() + 120
			Sfx.play(sound, -6.0 - camera.position.distance_to(p.position) * 0.4, randf_range(0.85, 1.15))

func _physics_process(delta: float) -> void:
	_prop_sounds(delta)
	var t: Control = hud.touch
	if online:
		Net.send_input(t.throttle, t.steer, t.nitro, t.push)
	else:
		game.set_input(1, t.throttle, t.steer, t.nitro, t.push)
	_draw_skids()

func _process(delta: float) -> void:
	var car: Car = game.cars[game.local_id]
	var watch: Car = car
	if not car.alive:      # выбыли: смотрим за лидером
		for id in game.standings():
			if game.cars[id].alive:
				watch = game.cars[id]
				break
	var flat := Vector3(watch.global_basis.z.x, 0, watch.global_basis.z.z)
	if flat.length() > 0.5:
		heading = heading.slerp(flat.normalized(), 1.0 - exp(-5.0 * delta)).normalized()
	var target := watch.position
	target.y = maxf(target.y, 0.0)
	var distance := 8.5 if watch.boosting else 7.5
	var wanted := target - heading * distance + Vector3.UP * 3.8
	camera.position = camera.position.lerp(wanted, 1.0 - exp(-10.0 * delta))
	camera.look_at(watch.position + Vector3.UP * 0.8)
	shake = move_toward(shake, 0.0, delta * 1.5)
	camera.h_offset = randf_range(-shake, shake)
	camera.v_offset = randf_range(-shake, shake)
	camera.fov = lerpf(camera.fov, 84.0 if watch.boosting else 72.0, 1.0 - exp(-6.0 * delta))
	if rain:
		rain.position = camera.position + Vector3(0, 7, 0) - camera.basis.z * 10.0

func _net_event(type: String, data: Variant) -> void:
	game.apply_event(type, data)
	_on_event(type, data)

func _on_event(type: String, data: Variant) -> void:
	var me := game.local_id
	match type:
		"count":
			hud.flash("СТАРТ!" if data == 0 else str(data), 0.7)
			Sfx.play("go" if data == 0 else "beep")
		"push":
			_wave(data[0], data[1])
		"hit":
			Sfx.play("hit", -4.0)
			if data[0] == me:
				shake = 0.35
				if Settings.get_value("quality") > 0:
					Input.vibrate_handheld(120)
		"crash":
			var car: Car = game.cars[data[0]]
			var level := 1 if data[1] < 7.0 else (2 if data[1] < 13.0 else 3)
			var far := camera.position.distance_to(car.position)
			Sfx.play("crash%d" % level, -far * 0.4, randf_range(0.9, 1.1))
			if data[0] == me:
				shake = 0.07 * level
		"out":
			hud.flash("Выбыл: " + game.cars[data].nick, 1.2)
			Sfx.play("wave", 0.0, 0.6)
		"end":
			Sfx.play("win")
			hud.results(data, online)

func _wave(id: int, pos: Vector3) -> void:
	Sfx.play("push", -2.0 if id == game.local_id else -8.0)
	Sfx.play("wave", -8.0)
	var color: Color = game.cars[id].info["color"].lightened(0.35)
	for i in 3:
		var mesh := TorusMesh.new()
		mesh.inner_radius = 0.86
		mesh.outer_radius = 1.0
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var ring := MeshInstance3D.new()
		ring.mesh = mesh
		ring.material_override = m
		ring.position = pos
		ring.scale = Vector3(0.5, 0.6, 0.5)
		add_child(ring)
		var t := ring.create_tween()
		t.tween_interval(i * 0.07)
		t.tween_property(ring, "scale", Vector3(Car.WAVE_RADIUS, 0.6, Car.WAVE_RADIUS), 0.35)
		t.parallel().tween_property(m, "albedo_color:a", 0.0, 0.35)
		t.tween_callback(ring.queue_free)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 4.0
	light.omni_range = 10.0
	light.position = pos + Vector3.UP
	add_child(light)
	var lt := light.create_tween()
	lt.tween_property(light, "light_energy", 0.0, 0.4)
	lt.tween_callback(light.queue_free)

func _on_action(what: String) -> void:
	if what == "pause":
		hud.pause(online)
	else:
		finished.emit(what)
