class_name Bot
## Водители-боты. Все уровни ездят на тех же машинах с той же физикой: отличается только поведение.

# cruise — доля газа; grip — смелость в поворотах; line — срезает ли повороты по оптимальной траектории;
# noise — неточность руля; mistake — вероятность ошибки в секунду; nitro_at — с каким запасом включает нитро
const LEVELS := [
	{"cruise": 0.8, "grip": 13.0, "line": 0.0, "noise": 0.22, "mistake": 0.12, "nitro_at": 0.95, "nitro_chance": 0.25, "overtake": false, "push": 0.008, "wait": 8.0},
	{"cruise": 0.95, "grip": 19.0, "line": 0.6, "noise": 0.07, "mistake": 0.03, "nitro_at": 0.6, "nitro_chance": 0.7, "overtake": true, "push": 0.03, "wait": 4.0},
	{"cruise": 1.0, "grip": 26.0, "line": 1.0, "noise": 0.0, "mistake": 0.0, "nitro_at": 0.35, "nitro_chance": 1.0, "overtake": true, "push": 0.08, "wait": 3.0},
]

static func _brain(m: Match, id: int) -> Dictionary:
	if not m.brains.has(id):
		m.brains[id] = {"slow": 0.0, "back": 0.0, "detour": 0.0, "side": 1.0, "point": Vector3.ZERO, "tries": 0,
			"nitro": 0.0, "nitro_rest": 1.0, "think": 0.0, "noise": 0.0, "oops": 0.0, "offset": 0.0,
			"mark": 0, "mark_time": 0.0, "aim": Vector3.ZERO, "wander": false, "calm": 0.0}
	return m.brains[id]

static func _ray(car: Car, angle: float, length: float) -> float:
	var from := car.global_position + Vector3(0, 0.15, 0)
	var dir := (car.global_basis.z * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, angle)
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * length, 1)
	var hit := car.get_world_3d().direct_space_state.intersect_ray(query)
	return length if hit.is_empty() else from.distance_to(hit["position"])

static func _dir(track: PackedVector3Array, i: int) -> Vector3:
	var n := track.size()
	return (track[(i + 1) % n] - track[i % n]).normalized()

## Нитро держится не меньше секунды и потом отдыхает: без мигания каждый кадр
static func _nitro(b: Dictionary, want: bool, safe: bool, p: Dictionary, step: float) -> bool:
	b["nitro_rest"] -= step
	if b["nitro"] > 0.0:
		b["nitro"] = b["nitro"] - step if safe else 0.0
		if b["nitro"] <= 0.0:
			b["nitro_rest"] = 2.0
	elif want and safe and b["nitro_rest"] <= 0.0:
		if randf() < p["nitro_chance"]:
			b["nitro"] = 1.2
		else:
			b["nitro_rest"] = 2.0
	return b["nitro"] > 0.0

static func drive(m: Match, id: int) -> void:
	var car: Car = m.cars[id]
	if not car.alive:
		return
	var b := _brain(m, id)
	var p: Dictionary = LEVELS[m.level]
	var step := 1.0 / Engine.physics_ticks_per_second
	var fast := Vector2(car.linear_velocity.x, car.linear_velocity.z).length()
	var racing := m.mode == "race"
	if racing and m.race[id]["finish"] >= 0.0:
		m.set_input(id, -1.0 if car.speed > 2.0 else 0.0, 0.0, false, false)
		return

	b["think"] -= step
	if b["think"] <= 0.0:          # не каждый кадр: у водителя есть реакция
		b["think"] = 0.5
		b["noise"] = randf_range(-1.0, 1.0) * p["noise"]
		b["wander"] = m.level == 0 and randf() < 0.3
		if randf() < p["mistake"] * 0.5:
			b["oops"] = 0.8
	b["oops"] = maxf(b["oops"] - step, 0.0)

	var target := Vector3.ZERO
	var limit := 99.0
	var want_nitro := false
	var straight := true
	var push := false
	var squeeze := 0.0
	var best := 0
	if racing:
		var track := m.map.track
		var n := track.size()
		for i in n:
			if car.position.distance_squared_to(track[i]) < car.position.distance_squared_to(track[best]):
				best = i
		# скорость: заранее тормозим перед тем, что реально крутое
		for k in range(1, 16):
			var bend := _dir(track, best + k).angle_to(_dir(track, best + k + 3))
			if bend > 0.06:
				var corner := sqrt(p["grip"] * 6.0 / bend)
				limit = minf(limit, sqrt(corner * corner + 2.0 * 14.0 * (k - 1) * 2.0))
		# прямая впереди: ~30 метров без заметных поворотов
		for k in range(0, 14, 3):
			straight = straight and _dir(track, best + k).angle_to(_dir(track, best + k + 3)) < 0.17
		var look := best + 3 + int(fast / 5.0)
		var turn_ahead := _dir(track, look).signed_angle_to(_dir(track, look + 6), Vector3.UP)
		var line: float = clampf(turn_ahead * 6.0, -3.2, 3.2) * p["line"]
		var want_offset: float = line
		var d := _dir(track, best)
		var side := Vector3(d.z, 0, -d.x)
		for other in m.cars.values():
			if other == car:
				continue
			var local: Vector3 = car.global_transform.affine_inverse() * other.global_position
			if p["overtake"] and local.z > 0.5 and local.z < 11.0 and absf(local.x) < 2.6:
				var theirs: float = (other.position - track[best]).dot(side)
				want_offset = theirs - 3.0 if theirs > 0.0 else theirs + 3.0
			elif m.level == 2 and absf(local.z) < 1.8 and absf(local.x) > 1.2 and absf(local.x) < 2.8 and fast > 6.0:
				squeeze = signf(local.x) * 0.18     # слегка теснит соперника бортом
		if b["oops"] > 0.0:
			want_offset = -line * 1.3 + b["noise"] * 8.0
		b["offset"] = move_toward(b["offset"], clampf(want_offset, -4.0, 4.0), 6.0 * step)
		var at := look % n
		var ad := _dir(track, at)
		target = track[at] + Vector3(ad.z, 0, -ad.x) * b["offset"]
		want_nitro = straight and car.boost >= p["nitro_at"] and m.time > 1.5
		if m.level == 2:            # на последнем круге или в погоне тратит запас смелее
			var last: bool = m.race[id]["lap"] == m.LAPS - 1
			want_nitro = straight and car.boost >= (0.32 if last or m.standings()[0] != id else 0.55) and m.time > 1.0
	else:
		var near := 1e9
		var foe: Car
		for other in m.cars.values():
			if other != car and other.alive and (car.team < 0 or other.team != car.team):
				var dist := car.position.distance_to(other.position)
				if dist < near:
					near = dist
					foe = other
		var foe_edge := false
		if foe:
			var out := Vector3(foe.position.x, 0, foe.position.z)
			foe_edge = out.length() > m.map.radius * 0.55
			if m.level == 0:
				if b["think"] >= 0.5:
					b["aim"] = foe.position + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
					if b["wander"]:
						var a := randf() * TAU
						b["aim"] = Vector3(cos(a), 0, sin(a)) * m.map.radius * 0.45
				target = b["aim"]
			else:
				target = foe.position + foe.linear_velocity * clampf(near / 20.0, 0.0, 0.5)
				# сложный заходит со стороны центра, чтобы выталкивать наружу
				if m.level == 2 and near > 5.0 and out.length() > 4.0:
					target -= out.normalized() * 3.0
		b["calm"] = maxf(b["calm"] - step, 0.0)
		push = near < 5.0 and m.time > p["wait"] and b["calm"] <= 0.0 and randf() < p["push"] * (2.0 if foe_edge and m.level > 0 else 1.0)
		if push:
			b["calm"] = 1.0
		want_nitro = car.boost >= p["nitro_at"] and near < 14.0 and near > 2.5 and (m.level < 2 or foe_edge)
		var ahead := car.position + car.linear_velocity * (0.35 + 0.1 * m.level)
		if Vector2(ahead.x, ahead.z).length() > m.map.radius - 4.5:
			target = Vector3.ZERO
			straight = false
			limit = 7.0

	if b["detour"] > 0.0:
		b["detour"] -= step
		target = b["point"]
		straight = false
	var local_target := car.global_transform.affine_inverse() * target
	var angle := atan2(local_target.x, local_target.z)
	var gas: float = p["cruise"] if absf(angle) < 2.3 else -0.8
	var turn := clampf(angle * 2.5 + b["noise"] + squeeze, -1, 1) * signf(gas)
	if gas > 0.0 and fast > limit:
		gas = -0.5 if fast > limit + 2.0 else 0.0
		turn = clampf(angle * 2.5, -1, 1)
		straight = false

	# препятствия: три луча
	var reach := 2.5 + fast * (0.12 if racing else 0.25)
	var middle := _ray(car, 0.0, reach)
	var left := _ray(car, 0.5, reach)
	var right := _ray(car, -0.5, reach)
	if gas > 0.0 and middle < reach - 0.1:
		turn = 1.0 if left >= right else -1.0
		straight = false
	elif gas > 0.0 and minf(left, right) < reach * 0.6:
		turn = clampf(turn + (left - right) / reach, -1, 1)

	# застрял: стоит на месте или (в гонке) давно не продвигается по трассе
	var stuck := false
	if m.time > 1.5 and b["back"] <= 0.0:
		b["slow"] = b["slow"] + step if fast < 1.2 else 0.0
		stuck = b["slow"] > 0.6
		if racing:
			var total := m.map.track.size()
			var moved := posmod(best - int(b["mark"]), total)
			if moved >= 3 and moved < total / 2:
				b["mark"] = best
				b["mark_time"] = m.time
				b["tries"] = 0
			elif m.time - b["mark_time"] > 3.0:
				stuck = true
	if stuck:
		b["slow"] = 0.0
		b["mark_time"] = m.time
		b["back"] = 0.9
		b["side"] = 1.0 if left < right else -1.0
		var a := randf() * TAU
		b["point"] = m.map.track[(best + 3) % m.map.track.size()] if racing else Vector3(cos(a), 0, sin(a)) * m.map.radius * 0.35
		b["detour"] = 1.8
		b["tries"] += 1
	if b["back"] > 0.0:
		b["back"] -= step
		gas = -1.0
		turn = b["side"]
		straight = false
	# крайний случай: вылетел с дороги или не может выбраться
	if racing and (car.position.distance_to(m.map.track[best]) > 11.0 or b["tries"] > 3):
		b["tries"] = 0
		b["mark"] = best
		m._respawn(car)
	var nitro := _nitro(b, want_nitro, straight and absf(angle) < 0.35 and gas > 0.0, p, step)
	m.set_input(id, gas, turn, nitro, push)
