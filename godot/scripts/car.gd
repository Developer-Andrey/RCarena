class_name Car
extends RigidBody3D
## Физика из прошлой версии (подвеска на 4 лучах). Числа берутся из Data.CARS.

const SPRING := 32.0        # мягче: подвеска заметнее
const DAMPING := 3.0
const WAVE_COOLDOWN := 3.0
const WAVE_RADIUS := 9.0
const WAVE_POWER := 18.0
const REST := 0.45
const MOUNT_Y := 0.1

var info: Dictionary
var car_index := 0
var id := 0
var team := -1
var nick := ""
var puppet := false          # true: физику считает сервер, здесь только картинка
var alive := true
var wet := false
var race := false
var halted := false          # матч окончен
var arms: Array = []
var lean := Vector2.ZERO

var throttle := 0.0
var steer := 0.0
var nitro_held := false
var push_held := false

var cooldown := 0.0
var boost := 1.0
var boosting := false
var exhausted := false
var stun := 0.0
var flip_time := 0.0
var speed := 0.0
var last_hit_by := {}

var wheels: Array = []
var shell: Node3D
var radius := 0.33
var engine_audio: AudioStreamPlayer3D
var nitro_audio: AudioStreamPlayer3D
var nitro_fx: AudioStreamPlayer3D
var _fx_wait := 0.0
var dust: CPUParticles3D
var flame: CPUParticles3D
var _teleport: Variant = null
var _net_pos := Vector3.ZERO
var _net_rot := Quaternion.IDENTITY
var _net_vel := Vector3.ZERO
var _was_boosting := false
var _was_cooling := false
var _last_velocity := Vector3.ZERO
var _crash_wait := 0.0

func setup(index: int) -> void:
	car_index = index
	info = Data.CARS[index]

func _ready() -> void:
	var shape: Dictionary = CarModel.SHAPES[info["body"]]
	radius = shape["wheel"]
	mass = info["mass"]
	gravity_scale = 2.0
	can_sleep = false
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.2, 0)
	collision_layer = 2
	collision_mask = 3
	contact_monitor = not puppet
	max_contacts_reported = 4
	freeze = puppet
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	var mat := PhysicsMaterial.new()
	mat.friction = 0.2
	mat.bounce = 0.4
	physics_material_override = mat
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.4, 0.6, 2.6)
	col.shape = box
	col.position.y = 0.15
	add_child(col)
	for z in [0.86, -0.86]:
		for x in [1.0, -1.0]:
			var node := CarModel.wheel(radius, Color(0.85, 0.85, 0.9), x)
			var mount := Vector3(x * shape["track"], MOUNT_Y, z)
			# только картинка: колесо чуть шире точки подвески, чтобы не входить в борт
			node.position = Vector3(x * shape.get("visual_track", shape["track"]), MOUNT_Y - 0.3, z)
			add_child(node)
			wheels.append({"node": node, "mount": mount, "front": z > 0.0, "spin": 0.0})
	_net_pos = position
	_net_rot = quaternion
	if DisplayServer.get_name() == "headless":
		body_entered.connect(_on_body)
		return
	shell = CarModel.body(info)
	shell.position.y = -0.23 + (radius - 0.3)
	add_child(shell)
	for wheel in wheels:
		var metal := CarModel.paint(Color(0.75, 0.77, 0.8), 0.7, 0.3)
		arms.append([CarModel.tube(self, Vector3.ZERO, Vector3.UP, 0.05, metal),
			CarModel.tube(self, Vector3.ZERO, Vector3.UP, 0.07, CarModel.paint(Color(1.0, 0.75, 0.05), 0.3, 0.35))])
	_effects()
	body_entered.connect(_on_body)

func _effects() -> void:
	engine_audio = _audio("engine%d" % car_index, -14.0)
	engine_audio.play()
	nitro_audio = _audio("nitro_loop", -9.0)
	nitro_fx = _audio("nitro_on", -8.0)
	nitro_fx.stream = Sfx.stream("nitro_on")
	nitro_fx.max_distance = 30.0
	dust = _particles(Color(0.7, 0.85, 1.0, 0.5) if wet else Color(0.75, 0.65, 0.5, 0.45), 0.32, 0.6, Vector3(0, -0.3, -1.1))
	flame = _particles(Color(0.3, 0.7, 1.0, 0.9), 0.22, 0.25, Vector3(0, 0.05, -1.45))
	var tag := Label3D.new()
	tag.text = nick
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 40
	tag.outline_size = 10
	tag.position.y = 1.7
	tag.modulate = Data.TEAM_COLORS[team] if team >= 0 else info["color"].lightened(0.3)
	add_child(tag)

func _audio(sound: String, volume: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = Sfx.stream(sound, true)
	p.bus = "SFX"
	p.volume_db = volume
	p.unit_size = 8.0
	p.max_distance = 60.0
	add_child(p)
	return p

func _particles(color: Color, size: float, life: float, pos: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = 24
	p.lifetime = life
	p.emitting = false
	p.local_coords = false
	p.direction = Vector3(0, 0.6, -1)
	p.spread = 25.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.0
	p.gravity = Vector3(0, -1, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var mesh := SphereMesh.new()
	mesh.radius = size / 2.0
	mesh.height = size
	mesh.radial_segments = 6
	mesh.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = m
	p.mesh = mesh
	add_child(p)
	return p

func teleport(where: Transform3D) -> void:
	_teleport = where
	flip_time = 0.0
	stun = 0.0

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if _teleport != null:
		state.transform = _teleport
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		_teleport = null

func _on_body(body: Node) -> void:
	var other: Vector3 = body.linear_velocity if body is RigidBody3D else Vector3.ZERO
	var impact: float = (_last_velocity - other).length()
	if body is StaticBody3D:
		impact = Vector2(_last_velocity.x, _last_velocity.z).length() * 0.7
	if impact < 3.0 or _crash_wait > 0.0:
		return
	_crash_wait = 0.25
	if body is Car:
		# сила тарана: кто быстрее и тяжелее, тот сильнее толкает
		var dir: Vector3 = body.global_position - global_position
		dir.y = 0
		var mine := _last_velocity.dot(dir.normalized())
		if mine > 4.0 and not puppet and not race:
			body.apply_central_impulse(dir.normalized() * mine * 0.25 * info["ram"] * mass)
	var parent := get_parent()
	if parent.has_method("car_crashed"):
		parent.car_crashed(self, impact)

## Выше этой точки колесо прошло бы сквозь крыло (учитывает крен кузова)
func arch_limit(z: float, x: float) -> float:
	if shell == null:
		return MOUNT_Y
	var centre := -0.07 + (radius - 0.3) * 0.55
	var arch := shell.transform * Vector3(x, centre, z)
	return arch.y + radius + 0.1 - radius * 1.04 - 0.012

func can_push() -> bool:
	return alive and not race and not halted and cooldown <= 0.0 and push_held

func hit(velocity_change: Vector3) -> void:
	stun = 0.6
	apply_central_impulse(velocity_change * mass / info["stab"])

func _physics_process(delta: float) -> void:
	if puppet:
		_follow_network(delta)
	else:
		_simulate(delta)
	_crash_wait = maxf(_crash_wait - delta, 0.0)
	_animate(delta)
	_last_velocity = _net_vel if puppet else linear_velocity

func _simulate(delta: float) -> void:
	cooldown = maxf(cooldown - delta, 0.0)
	stun = maxf(stun - delta, 0.0)
	var xf := global_transform
	var up := xf.basis.y
	var forward := xf.basis.z
	var left := xf.basis.x
	speed = linear_velocity.dot(forward)
	var side := linear_velocity.dot(left)

	var space := get_world_3d().direct_space_state
	var grounded := 0
	for wheel in wheels:
		var mount: Vector3 = wheel["mount"]
		var from: Vector3 = xf * mount
		var query := PhysicsRayQueryParameters3D.create(from, from - up * (REST + radius), 1, [get_rid()])
		var result := space.intersect_ray(query)
		var length := REST
		if not result.is_empty():
			grounded += 1
			var point: Vector3 = result["position"]
			length = clampf(from.distance_to(point) - radius, 0.0, REST)
			var point_speed := linear_velocity + angular_velocity.cross(from - xf * center_of_mass)
			var force := SPRING * (REST - length) - DAMPING * point_speed.dot(up)
			apply_force(up * maxf(force, 0.0) * mass, from - xf.origin)
		wheel["length"] = length

	if boost <= 0.02:
		exhausted = true
	elif boost > 0.3:
		exhausted = false
	boosting = alive and nitro_held and not exhausted and throttle >= 0.0
	if boosting:
		boost = maxf(boost - delta * 0.6 / info["nitro"], 0.0)
	else:
		boost = minf(boost + delta * 0.18, 1.0)

	if grounded >= 2 and stun <= 0.0:
		var low := up * -0.35
		var top: float = info["speed"] * (1.5 if boosting else 1.0)
		var power: float = info["accel"] * (1.8 if boosting else 1.0) * (0.75 if wet else 1.0)
		# кнопка нитро сама даёт газ
		var gas := (1.0 if nitro_held and throttle >= 0.0 else throttle) if alive else 0.0
		if gas != 0.0 and speed * signf(gas) < top * absf(gas):
			apply_force(forward * gas * power * mass, low)
		else:
			apply_force(-forward * speed * (0.8 if wet else 1.5) * mass, low)
		var grip: float = info["grip"] * (0.45 if wet else 1.0)
		apply_force(-left * side * grip * mass, low)
		var factor := clampf(absf(speed) / 4.0, 0.0, 1.0)
		var target: float = steer * info["turn"] * factor * (-1.0 if speed < -0.5 else 1.0)
		var yaw := angular_velocity.dot(up)
		angular_velocity += up * (move_toward(yaw, target, (11.0 if wet else 18.0) * delta) - yaw)
	elif grounded == 0:
		apply_torque((up.cross(Vector3.UP) * 3.0 - angular_velocity * 0.3) * mass)

	if up.y < 0.4 and linear_velocity.length() < 2.0:
		flip_time += delta
		if flip_time > 1.0:
			var angle := atan2(forward.x, forward.z)
			teleport(Transform3D(Basis(Vector3.UP, angle), xf.origin + Vector3.UP * 1.2))
	else:
		flip_time = 0.0

# ----- Сеть -----
func get_state() -> Array:
	var q := global_basis.get_rotation_quaternion()
	var flags := int(boosting) + int(alive) * 2
	return [id, position.x, position.y, position.z, q.x, q.y, q.z, q.w,
		linear_velocity.x, linear_velocity.y, linear_velocity.z, steer, boost, cooldown, flags]

func set_state(s: Array) -> void:
	_net_pos = Vector3(s[1], s[2], s[3])
	_net_rot = Quaternion(s[4], s[5], s[6], s[7]).normalized()
	_net_vel = Vector3(s[8], s[9], s[10])
	steer = s[11]
	boost = s[12]
	cooldown = s[13]
	boosting = int(s[14]) & 1 == 1
	alive = int(s[14]) & 2 == 2

func _follow_network(delta: float) -> void:
	_net_pos += _net_vel * delta
	var t := 1.0 - exp(-14.0 * delta)
	if position.distance_to(_net_pos) > 6.0:
		position = _net_pos
	position = position.lerp(_net_pos, t)
	quaternion = quaternion.slerp(_net_rot, t)
	speed = _net_vel.dot(basis.z)
	var space := get_world_3d().direct_space_state
	for wheel in wheels:
		var from: Vector3 = global_transform * (wheel["mount"] as Vector3)
		var query := PhysicsRayQueryParameters3D.create(from, from - global_basis.y * (REST + radius), 1)
		var result := space.intersect_ray(query)
		wheel["length"] = REST if result.is_empty() else clampf(from.distance_to(result["position"]) - radius, 0.0, REST)

func halt() -> void:
	halted = true
	throttle = 0.0
	steer = 0.0
	nitro_held = false
	push_held = false
	boosting = false
	_net_vel = Vector3.ZERO
	speed = 0.0
	set_deferred("freeze", true)

func _animate(delta: float) -> void:
	_fx_wait = maxf(_fx_wait - delta, 0.0)
	var velocity := _net_vel if puppet else linear_velocity
	# крен в поворотах и клевки при разгоне и торможении
	if shell and delta > 0.0:
		var accel := (velocity - _last_velocity) / delta
		var want := Vector2(clampf(velocity.dot(global_basis.z) * steer * 0.009, -0.13, 0.13),
			clampf(-accel.dot(global_basis.z) * 0.004, -0.08, 0.08))
		if halted:
			want = Vector2.ZERO
		lean = lean.lerp(want, 1.0 - exp(-7.0 * delta))
		shell.rotation = Vector3(lean.y, 0, lean.x)
	var on_ground := false
	for wheel in wheels:
		var node: Node3D = wheel["node"]
		var length: float = wheel.get("length", REST)
		on_ground = on_ground or length < REST
		node.position.y = minf(MOUNT_Y - length, arch_limit(wheel["mount"].z, node.position.x))
		var turn := speed / radius
		if boosting and not wheel["front"]:
			turn *= 1.6      # пробуксовка задних колёс
		wheel["spin"] = wrapf(wheel["spin"] + turn * delta, 0.0, TAU)
		node.rotation.x = wheel["spin"]
		if wheel["front"]:
			node.rotation.y = lerp_angle(node.rotation.y, steer * 0.5, 12.0 * delta)
	for i in arms.size():
		var node: Node3D = wheels[i]["node"]
		var mount: Vector3 = wheels[i]["mount"]
		var x := signf(mount.x)
		var hub := node.position - Vector3(x * radius * 0.3, 0, 0)
		CarModel.stretch(arms[i][0], Vector3(x * 0.25, -0.08, mount.z), hub)
		CarModel.stretch(arms[i][1], Vector3(x * 0.4, 0.3, mount.z), hub - Vector3(x * 0.1, 0, 0))
	if engine_audio == null:
		return
	# «передачи»: тон растёт внутри передачи и падает при переключении
	var ratio := clampf(absf(speed) / info["speed"], 0.0, 1.5)
	var gear := fmod(ratio * 3.0, 1.0) if ratio < 1.0 else ratio - 0.3
	var pitch := 0.65 + ratio * 0.8 + gear * 0.35
	engine_audio.pitch_scale = lerpf(engine_audio.pitch_scale, pitch, 10.0 * delta)
	var side := absf((_net_vel if puppet else linear_velocity).dot(global_basis.x))
	dust.emitting = on_ground and (absf(speed) > 7.0 or side > 2.5)
	flame.emitting = boosting
	if boosting != _was_boosting:
		# звук идёт из самой машины и не чаще раза в секунду: иначе боты сливаются в гул
		if _fx_wait <= 0.0:
			_fx_wait = 1.0
			nitro_fx.stream = Sfx.stream("nitro_on" if boosting else "nitro_off")
			nitro_fx.play()
		if boosting:
			nitro_audio.play()
		else:
			nitro_audio.stop()
		_was_boosting = boosting
