class_name ArenaMap
extends Node3D
## Строит любую из карт по её id. Задаёт точки старта и контрольные точки.

var map_id := "sky"
var wet := false
var radius := 24.0                    # для миникарты
var spawns: Array[Transform3D] = []
var checkpoints: Array[Vector3] = []
var track: PackedVector3Array = PackedVector3Array()
var rng := RandomNumberGenerator.new()
var visual := true
var props: Array[RigidBody3D] = []

const STYLE := {
	"sky": {"top": Color(0.2,0.45,0.9), "hor": Color(0.75,0.87,0.98), "sun": Color(1,0.95,0.85), "energy": 1.1, "pitch": -50.0, "clouds": true},
	"industrial": {"top": Color(0.35,0.4,0.47), "hor": Color(0.65,0.62,0.58), "sun": Color(1,0.88,0.72), "energy": 1.0, "pitch": -40.0, "clouds": true},
	"neon": {"top": Color(0.14,0.1,0.42), "hor": Color(0.62,0.3,0.85), "sun": Color(0.85,0.82,1.0), "energy": 1.0, "pitch": -55.0, "clouds": false},
	"desert": {"top": Color(0.25,0.3,0.65), "hor": Color(1.0,0.6,0.35), "sun": Color(1.0,0.68,0.42), "energy": 1.3, "pitch": -24.0, "clouds": true},
	"rainy": {"top": Color(0.3,0.33,0.37), "hor": Color(0.56,0.58,0.59), "sun": Color(0.95,0.93,0.9), "energy": 0.85, "pitch": -60.0, "clouds": true},
	"circuit": {"top": Color(0.18,0.45,0.88), "hor": Color(0.72,0.86,0.95), "sun": Color(1,0.96,0.88), "energy": 1.1, "pitch": -55.0, "clouds": true},
	"sunset": {"top": Color(0.18,0.12,0.4), "hor": Color(1.0,0.45,0.3), "sun": Color(1.0,0.78,0.6), "energy": 1.1, "pitch": -35.0, "clouds": true},
}

func _init(id := "sky") -> void:
	map_id = id
	wet = id == "rainy"

func _ready() -> void:
	rng.seed = hash(map_id)
	visual = DisplayServer.get_name() != "headless"
	if visual:
		_environment()
	call("_map_" + map_id)

# ---------- помощники ----------
func mat(color: Color, rough := 0.8, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	return CarModel.paint(color, metal, rough, glow)

func textured(dark: Color, light: Color, scale_uv: float, rough := 0.95, metal := 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = mat(Color.WHITE, rough, metal).duplicate()   # у каждой поверхности своя текстура
	if not visual:
		return m
	var noise := FastNoiseLite.new()
	noise.frequency = 0.03
	noise.seed = rng.randi()
	var ramp := Gradient.new()
	ramp.set_color(0, dark)
	ramp.set_color(1, light)
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.noise = noise
	tex.color_ramp = ramp
	tex.seamless = true
	m.albedo_texture = tex
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale_uv
	return m

func add_mesh(mesh: Mesh, m: Material, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.position = pos
	(parent if parent else self).add_child(n)
	return n

func body(shape: Shape3D, pos: Vector3, rot := Vector3.ZERO) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = shape
	b.add_child(c)
	b.position = pos
	b.rotation_degrees = rot
	add_child(b)
	return b

func box(size: Vector3, pos: Vector3, m: Material, solid := true, rot := Vector3.ZERO) -> Node3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	if not solid:
		var n := add_mesh(mesh, m, pos)
		n.rotation_degrees = rot
		return n
	var shape := BoxShape3D.new()
	shape.size = size
	var b := body(shape, pos, rot)
	add_mesh(mesh, m, Vector3.ZERO, b)
	return b

func cyl(top: float, bottom: float, height: float, pos: Vector3, m: Material, segments := 32) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	return add_mesh(mesh, m, pos)

func pillar(r: float, height: float, pos: Vector3, m: Material) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = height
	var b := body(shape, pos + Vector3(0, height / 2.0, 0))
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = height
	mesh.radial_segments = 16
	add_mesh(mesh, m, Vector3.ZERO, b)

func ring(r: float, width: float, y: float, m: Material, segments := 96) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = r - width
	mesh.outer_radius = r
	mesh.rings = segments
	mesh.ring_segments = 6
	add_mesh(mesh, m, Vector3(0, y, 0)).scale.y = 0.1

func disc(r: float, m: Material, under: Material, segments := 96) -> void:
	radius = r
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = 1.0
	mesh.radial_segments = segments
	# коллизия по форме диска
	var points := PackedVector3Array()
	# для физики не больше 16 граней: на многогранниках с сотней граней предметы проваливались
	var sides := mini(segments, 16)
	for i in sides:
		var a := TAU * i / sides
		for y in [0.0, -3.0]:
			points.append(Vector3(sin(a) * r, y, cos(a) * r))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	body(shape, Vector3.ZERO)
	add_mesh(mesh, m, Vector3(0, -0.5, 0))
	cyl(r - 0.2, 3.0, 12.0, Vector3(0, -7.0, 0), under, segments if segments < 20 else 40)

func arena_spawns(r: float) -> void:
	for i in Data.MAX_CARS:
		var a := TAU * i / Data.MAX_CARS
		var pos := Vector3(cos(a) * r, 0.9, sin(a) * r)
		spawns.append(Transform3D(Basis(Vector3.UP, atan2(-pos.x, -pos.z)), pos))

# ---------- физические предметы ----------
func prop(shape: Shape3D, mass: float, pos: Vector3, rot := Vector3.ZERO, sound := "") -> RigidBody3D:
	var b := RigidBody3D.new()
	b.mass = mass
	b.collision_layer = 2
	b.collision_mask = 3
	b.position = pos
	b.rotation_degrees = rot
	b.continuous_cd = true
	b.set_meta("home", pos)
	var mat_p := PhysicsMaterial.new()
	mat_p.bounce = 0.35
	mat_p.friction = 0.6
	b.physics_material_override = mat_p
	var c := CollisionShape3D.new()
	c.shape = shape
	b.add_child(c)
	b.set_meta("sound", sound)
	add_child(b)
	props.append(b)
	return b

func crate(pos: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE * 1.1
	var b := prop(shape, 0.35, pos + Vector3(0, 0.56, 0), Vector3.ZERO, "wood")
	if not visual:
		return
	CarModel.box(b, Vector3.ONE * 1.02, mat(Color(0.72, 0.49, 0.24)), Vector3.ZERO)
	var edge := mat(Color(0.45, 0.28, 0.12))
	for x in [-0.5, 0.5]:
		for y in [-0.5, 0.5]:
			CarModel.box(b, Vector3(0.11, 0.11, 1.11), edge, Vector3(x, y, 0))
			CarModel.box(b, Vector3(1.11, 0.11, 0.11), edge, Vector3(0, x, y))
			CarModel.box(b, Vector3(0.11, 1.11, 0.11), edge, Vector3(x, 0, y))

func barrel(pos: Vector3, color: Color, lying := false) -> void:
	# цилиндр против многоугольной платформы в Godot Physics может проваливаться, поэтому призма
	var points := PackedVector3Array()
	for i in 12:
		var a := TAU * i / 12.0
		for y in [-0.6, 0.6]:
			points.append(Vector3(cos(a) * 0.5, y, sin(a) * 0.5))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var b := prop(shape, 0.45, pos + Vector3(0, 0.52 if lying else 0.62, 0), Vector3(0, 0, 90) if lying else Vector3.ZERO, "metal")
	if not visual:
		return
	add_mesh(CarModel.cylinder(0.49, 1.18, 18), mat(color, 0.3, 0.5), Vector3.ZERO, b)
	for y in [-0.57, -0.2, 0.2, 0.57]:
		add_mesh(CarModel.cylinder(0.52, 0.07, 18), mat(Color(0.75, 0.77, 0.8), 0.3, 0.7), Vector3(0, y, 0), b)

func bush(pos: Vector3, color: Color, roll := false) -> void:
	var shape := SphereShape3D.new()
	shape.radius = 0.55
	var b := prop(shape, 0.06, pos + Vector3(0, 0.56, 0))
	b.angular_damp = 0.3
	if roll:        # перекати-поле гонит ветер
		b.gravity_scale = 0.9
		b.constant_force = Vector3(0.05, 0, 0.025)
		b.can_sleep = false
	if not visual:
		return
	for i in 26:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		if roll:
			CarModel.tube(b, d * 0.55, -d.rotated(Vector3.UP, 1.3) * 0.5, 0.018, mat(color))
		else:
			var leaf := SphereMesh.new()
			leaf.radius = rng.randf_range(0.15, 0.27)
			leaf.height = leaf.radius * 2.0
			leaf.radial_segments = 6
			leaf.rings = 3
			add_mesh(leaf, mat(color.lightened(rng.randf() * 0.25)), d * 0.38, b)

func bumper(pos: Vector3) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = 0.85
	shape.height = 1.2
	var b := body(shape, pos + Vector3(0, 0.6, 0))
	var bounce := PhysicsMaterial.new()
	bounce.bounce = 1.0
	bounce.friction = 0.0
	b.physics_material_override = bounce
	if not visual:
		return
	for k in 3:
		add_mesh(CarModel.cylinder(0.86 - k * 0.04, 0.4, 20), mat(Color(0.95, 0.2, 0.15) if k % 2 == 0 else Color(0.97, 0.97, 0.97), 0.5), Vector3(0, -0.4 + k * 0.4, 0), b)

## Клин без ступеньки: въезжают со стороны -Z (после поворота yaw)
func ramp(pos: Vector3, yaw: float, m: Material, width := 4.0, length := 5.0, height := 1.3) -> void:
	var w := width / 2.0
	var l := length / 2.0
	var p := [Vector3(-w, -0.02, -l), Vector3(w, -0.02, -l), Vector3(w, -0.02, l), Vector3(-w, -0.02, l), Vector3(-w, height, l), Vector3(w, height, l)]
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array(p)
	var b := body(shape, pos, Vector3(0, yaw, 0))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for tri in [[0,5,1],[0,4,5],[2,5,4],[2,4,3],[0,3,4],[1,5,2]]:
		for i in tri:
			st.add_vertex(p[i])
	st.generate_normals()
	var two: StandardMaterial3D = m.duplicate()
	two.cull_mode = BaseMaterial3D.CULL_DISABLED
	add_mesh(st.commit(), two, Vector3.ZERO, b)
	for x in [-w + 0.1, w - 0.1]:
		CarModel.tube(b, Vector3(x, 0.02, -l), Vector3(x, height + 0.02, l), 0.08, mat(Color(1.0, 0.75, 0.05), 0.4))

# ---------- небо и погода ----------
func _environment() -> void:
	var s: Dictionary = STYLE[map_id]
	var quality: int = Settings.get_value("quality")
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = s["top"]
	sky_mat.sky_horizon_color = s["hor"]
	sky_mat.ground_horizon_color = s["hor"]
	sky_mat.ground_bottom_color = s["top"].darkened(0.4)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = s["hor"].lerp(Color.WHITE, 0.65)
	env.ambient_light_energy = 0.75 if map_id == "neon" else (0.55 if wet else 0.42)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled = true
	env.fog_light_color = s["hor"]
	env.fog_density = 0.007 if wet else 0.002
	env.fog_sky_affect = 0.0
	env.glow_enabled = quality >= 2
	env.glow_intensity = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(s["pitch"], -35, 0)
	sun.light_color = s["sun"]
	sun.light_energy = s["energy"] * 0.85
	sun.shadow_enabled = quality >= 1
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25, 145, 0)
	fill.light_color = Color(0.82, 0.82, 0.84) if wet else Color(0.75, 0.82, 1.0)
	fill.light_energy = 0.25 if wet else 0.35
	add_child(fill)
	if s["clouds"] and quality >= 1:
		_clouds(s["hor"].lightened(0.45) if not wet else Color(0.45, 0.47, 0.5))

func _clouds(color: Color) -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.75))
	grad.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.disable_fog = true
	for i in 14:
		var a := rng.randf() * TAU
		var centre := Vector3(cos(a), 0, sin(a)) * rng.randf_range(80, 150) + Vector3(0, rng.randf_range(-12, 35), 0)
		for j in 4:
			var q := QuadMesh.new()
			q.size = Vector2(rng.randf_range(18, 32), rng.randf_range(9, 15))
			add_mesh(q, m, centre + Vector3(rng.randf_range(-12, 12), rng.randf_range(-3, 3), rng.randf_range(-12, 12)))

func _lowland(dark: Color, light: Color, y: float) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(700, 700)
	add_mesh(plane, textured(dark, light, 0.01), Vector3(0, y, 0))

# ---------- карты ----------
func _map_sky() -> void:
	arena_spawns(14.0)
	disc(24.0, textured(Color(0.17,0.37,0.1), Color(0.38,0.55,0.18), 0.08), textured(Color(0.25,0.15,0.08), Color(0.5,0.34,0.2), 0.12))
	ring(24.0, 0.7, 0.02, mat(Color(1.0, 0.5, 0.05), 0.5))
	var wood := textured(Color(0.45,0.28,0.12), Color(0.72,0.5,0.28), 0.3)
	ramp(Vector3(0, 0, 6), 0.0, wood)
	ramp(Vector3(0, 0, -6), 180.0, wood)
	for p in [Vector3(8, 0, 0), Vector3(9.2, 0, 0), Vector3(8.6, 1.1, 0), Vector3(-8, 0, 1)]:
		crate(p)
	barrel(Vector3(-9, 0, -2), Color(0.85, 0.15, 0.1))
	barrel(Vector3(-4, 0, 14), Color(0.15, 0.4, 0.8), true)
	for p in [Vector3(16, 0, 6), Vector3(-15, 0, -8), Vector3(2, 0, -19)]:
		bush(p, Color(0.18, 0.45, 0.12))
	for p in [Vector3(2, 0, 17), Vector3(3.2, 0, 17), Vector3(2.6, 1.1, 17)]:
		crate(p)
	barrel(Vector3(17, 0, -7), Color(0.95, 0.7, 0.1))
	barrel(Vector3(15.8, 0, -7.6), Color(0.85, 0.15, 0.1))
	ramp(Vector3(-15, 0, 9), -55.0, wood, 3.0, 4.0, 1.0)
	# пружинящие отбойники: от них машинки отскакивают
	for p in [Vector3(12, 0, 12), Vector3(-12, 0, -12), Vector3(13, 0, -13)]:
		bumper(p)
	# камни по краю, флаги и воздушные шары
	var stone := textured(Color(0.42, 0.42, 0.45), Color(0.65, 0.65, 0.68), 0.5)
	for i in 6:
		var a := TAU * i / 6.0 + 0.35
		var p := Vector3(cos(a) * 21.5, 0, sin(a) * 21.5)
		var rock := SphereMesh.new()
		rock.radius = 1.0
		rock.height = 1.4
		rock.radial_segments = 8
		rock.rings = 4
		var shape := SphereShape3D.new()
		shape.radius = 0.9
		add_mesh(rock, stone, Vector3.ZERO, body(shape, p))
		var flag_at := Vector3(cos(a + 0.5) * 23.2, 0, sin(a + 0.5) * 23.2)
		CarModel.tube(self, flag_at, flag_at + Vector3(0, 3.2, 0), 0.07, mat(Color(0.9, 0.9, 0.92), 0.3, 0.5))
		box(Vector3(1.1, 0.65, 0.04), flag_at + Vector3(0.6, 2.8, 0), mat([Color(0.95, 0.25, 0.2), Color(0.2, 0.55, 0.95), Color(1.0, 0.75, 0.1)][i % 3]), false)
	for i in 5:
		var a := TAU * i / 5.0 + 0.2
		var p := Vector3(cos(a) * 36, 5.0 + i % 3 * 3.0, sin(a) * 36)
		var balloon := SphereMesh.new()
		balloon.radius = 2.4
		balloon.height = 5.6
		add_mesh(balloon, mat([Color(0.95, 0.3, 0.25), Color(1.0, 0.7, 0.15), Color(0.3, 0.6, 0.95)][i % 3], 0.4), p)
		box(Vector3(1.0, 0.8, 1.0), p + Vector3(0, -4.2, 0), mat(Color(0.45, 0.28, 0.12)), false)
	_lowland(Color(0.07,0.15,0.11), Color(0.15,0.27,0.17), -40.0)
	var woods: Array = []
	for i in 90:
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(20, 160) + Vector3(0, -40, 0)
		woods.append(Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(1.6, 2.8)), p))
	if visual:
		_scatter(_tree_mesh(Color(0.18, 0.4, 0.16)), woods)

func _map_industrial() -> void:
	radius = 23.0
	arena_spawns(13.0)
	var metal := textured(Color(0.28,0.3,0.33), Color(0.5,0.52,0.55), 0.15, 0.45, 0.7)
	box(Vector3(40, 1, 40), Vector3(0, -0.5, 0), metal)
	var yellow := mat(Color(0.95,0.72,0.05), 0.5)
	var black := mat(Color(0.08,0.08,0.08), 0.7)
	for i in range(-19, 20, 2):
		var m := yellow if posmod(i, 4) == 1 else black
		for s in [-19.5, 19.5]:
			box(Vector3(2, 0.04, 1), Vector3(i, 0.02, s), m, false)
			box(Vector3(1, 0.04, 2), Vector3(s, 0.02, i), m, false)
	var rust := textured(Color(0.35,0.16,0.07), Color(0.68,0.36,0.14), 0.4, 0.6, 0.3)
	var steel := textured(Color(0.45,0.47,0.5), Color(0.68,0.7,0.73), 0.3, 0.45, 0.4)
	ramp(Vector3(-6, 0, 0), -90.0, steel)
	ramp(Vector3(6, 0, 0), 90.0, steel)
	for p in [Vector3(-7,0,-7), Vector3(7,0,7), Vector3(-7,0,7), Vector3(7,0,-7)]:
		crate(p)
		crate(p + Vector3(1.2, 0, 0))
		crate(p + Vector3(0.6, 1.1, 0))
	for p in [Vector3(0,0,8), Vector3(0,0,-8), Vector3(1.2,0,-8.5)]:
		barrel(p, Color(0.85, 0.45, 0.05))
	barrel(Vector3(14,0,-14), Color(0.2, 0.45, 0.3), true)
	for i in 8:
		var a := TAU * i / 8.0
		var p := Vector3(cos(a) * 40, -20, sin(a) * 40)
		cyl(3, 3.5, 40, p, rust, 16)
		cyl(3.3, 3.3, 1.5, p + Vector3(0, 20, 0), black, 16)
		var pipe := cyl(0.8, 0.8, 30, Vector3(cos(a) * 36, -6 - i % 3 * 3, sin(a) * 36), metal, 10)
		pipe.rotation = Vector3(PI / 2, -a, 0)
	_lowland(Color(0.12,0.12,0.13), Color(0.28,0.26,0.24), -40.0)

func _map_neon() -> void:
	arena_spawns(14.0)
	var floor_mat := mat(Color(0.2,0.17,0.42), 0.25, 0.35)
	disc(23.0, floor_mat, mat(Color(0.22,0.14,0.4), 0.4, 0.3), 8)
	var cyan := mat(Color(0.05,0.9,1.0), 0.4, 0.0, 2.5)
	var pink := mat(Color(1.0,0.1,0.7), 0.4, 0.0, 2.5)
	for r in [5.0, 12.0, 19.0]:
		ring(r, 0.25, 0.01, cyan if r != 12.0 else pink, 8)
	for i in 8:
		var a := TAU * i / 8.0
		box(Vector3(0.12, 0.02, 21), Vector3(sin(a) * 10.5, 0.01, cos(a) * 10.5), pink, false, Vector3(0, rad_to_deg(a), 0))
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4
		var p := Vector3(cos(a) * 9, 0, sin(a) * 9)
		ramp(p, rad_to_deg(atan2(-p.x, -p.z)) + 180.0, mat(Color(0.35,0.25,0.7), 0.3, 0.3), 3.0, 4.0, 1.0)
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(0.1,0.9,1.0) if i % 2 else Color(1.0,0.2,0.75)
		lamp.light_energy = 2.5
		lamp.omni_range = 16.0
		lamp.position = p * 1.4 + Vector3(0, 4, 0)
		add_child(lamp)
	for p in [Vector3(3,0,3), Vector3(-3,0,-3), Vector3(-3,0,3), Vector3(3,0,-3)]:
		barrel(p, Color(0.9, 0.1, 0.65))
	for i in 40:
		var a := rng.randf() * TAU
		var h := rng.randf_range(20, 60)
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(50, 120) + Vector3(0, -45 + h / 2, 0)
		box(Vector3(6, h, 6), p, floor_mat, false)
		box(Vector3(6.2, 0.4, 6.2), p + Vector3(0, h / 2, 0), cyan if i % 2 else pink, false)

func _map_desert() -> void:
	arena_spawns(14.0)
	var sand := textured(Color(0.72,0.5,0.28), Color(0.93,0.74,0.46), 0.06)
	var rock := textured(Color(0.45,0.22,0.13), Color(0.72,0.42,0.24), 0.15)
	disc(24.0, sand, rock, 14)
	# тёмный каменный бортик по самому краю
	var rim := mat(Color(0.3, 0.12, 0.08), 0.9)
	var stripe := mat(Color(1.0, 0.93, 0.78), 0.8)
	for i in 14:
		var a := Vector3(sin(TAU * i / 14.0), 0, cos(TAU * i / 14.0))
		var c := Vector3(sin(TAU * (i + 1) / 14.0), 0, cos(TAU * (i + 1) / 14.0))
		CarModel.tube(self, a * 23.85 + Vector3(0, 0.02, 0), c * 23.85 + Vector3(0, 0.02, 0), 0.24, rim)
		CarModel.tube(self, a * 23.2 + Vector3(0, 0.0, 0), c * 23.2 + Vector3(0, 0.0, 0), 0.08, stripe)
	for i in 3:
		var a := TAU * i / 3.0 + 0.6
		var mesh := SphereMesh.new()
		mesh.radius = 1.5
		mesh.height = 3.0
		mesh.radial_segments = 9
		mesh.rings = 4
		var shape := SphereShape3D.new()
		shape.radius = 1.4
		add_mesh(mesh, rock, Vector3.ZERO, body(shape, Vector3(cos(a), 0, sin(a)) * 8.0))
	ramp(Vector3(0, 0, 0), 30.0, rock)
	for p in [Vector3(10,0,4), Vector3(-6,0,-11), Vector3(-12,0,3), Vector3(4,0,12)]:
		bush(p, Color(0.5,0.34,0.14), true)
	for p in [Vector3(17,0,-6), Vector3(-17,0,8), Vector3(2,0,-18), Vector3(-9,0,16)]:
		bush(p, Color(0.4,0.45,0.18))
	crate(Vector3(12, 0, -8))
	crate(Vector3(13.2, 0, -8))
	var green := mat(Color(0.25,0.5,0.2), 0.7)
	for p in [Vector3(20,0,8), Vector3(-19,0,-10), Vector3(-5,0,21)]:
		pillar(0.4, 2.8, p, green)
		for side in [-1.0, 1.0]:
			CarModel.tube(self, p + Vector3(0, 1.2 + side * 0.2, 0), p + Vector3(side * 0.9, 1.4 + side * 0.2, 0), 0.22, green)
			CarModel.tube(self, p + Vector3(side * 0.9, 1.3 + side * 0.2, 0), p + Vector3(side * 0.9, 2.3 + side * 0.2, 0), 0.22, green)
	for i in 160:
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(4, 22)
		CarModel.tube(self, p, p + Vector3(rng.randf_range(-0.2,0.2), rng.randf_range(0.2,0.45), rng.randf_range(-0.2,0.2)), 0.02, mat(Color(0.55,0.5,0.2)))
	_lowland(Color(0.12,0.07,0.13), Color(0.23,0.12,0.17), -35.0)
	for i in 26:
		var a := rng.randf() * TAU
		var h := rng.randf_range(12, 42)
		var r := rng.randf_range(5, 11)
		cyl(r * 0.65, r, h, Vector3(cos(a), 0, sin(a)) * rng.randf_range(55, 150) + Vector3(0, -35 + h / 2, 0), rock, 7)

func _map_rainy() -> void:
	arena_spawns(14.0)
	var asphalt := textured(Color(0.2,0.205,0.215), Color(0.34,0.345,0.355), 0.3, 0.12, 0.3)
	disc(23.0, asphalt, textured(Color(0.15,0.15,0.16), Color(0.3,0.3,0.32), 0.1))
	ring(23.0, 0.7, 0.02, mat(Color(0.95,0.78,0.12), 0.3, 0.0, 0.25))
	ring(21.9, 0.25, 0.02, mat(Color(0.85,0.85,0.85), 0.3))
	var water := mat(Color(0.42,0.46,0.5), 0.02, 0.8)
	for i in 16:
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * sqrt(rng.randf()) * 19.0 + Vector3(0, 0.012 + i * 0.0003, 0)
		var r := rng.randf_range(0.8, 2.4)
		cyl(r, r, 0.004, p, water, 14).scale.z = rng.randf_range(0.5, 1.0)
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4
		var p := Vector3(cos(a) * 20, 0, sin(a) * 20)
		pillar(0.25, 4.0, p, mat(Color(0.35,0.37,0.4), 0.4, 0.6))
		cyl(0.5, 0.5, 0.4, p + Vector3(0, 4.1, 0), mat(Color(1.0,0.85,0.5), 0.4, 0.0, 2.0), 10)
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.82, 0.55)
		lamp.light_energy = 1.8
		lamp.omni_range = 14.0
		lamp.position = p + Vector3(0, 3.8, 0)
		add_child(lamp)
	ramp(Vector3(0, 0, 0), 90.0, mat(Color(0.95, 0.7, 0.1), 0.3))
	for p in [Vector3(-7,0,6), Vector3(7,0,-6)]:
		barrel(p, Color(0.1, 0.55, 0.8))
		barrel(p + Vector3(1.2, 0, 0.3), Color(0.85, 0.2, 0.1))
		crate(p + Vector3(0, 0, 2))
	_lowland(Color(0.1,0.15,0.12), Color(0.2,0.27,0.22), -35.0)
	var woods: Array = []
	for i in 80:
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(34, 110) + Vector3(0, -35, 0)
		woods.append(Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(2.0, 3.4)), p))
	if visual:
		_scatter(_tree_mesh(Color(0.14, 0.24, 0.17)), woods)

func _map_circuit() -> void:
	_race([[-10,-32],[18,-34],[38,-26],[45,-6],[38,14],[24,20],[18,32],[2,40],[-22,36],[-38,22],[-34,4],[-42,-14],[-32,-30]],
		textured(Color(0.14,0.32,0.11), Color(0.28,0.46,0.18), 0.05))

func _map_sunset() -> void:
	_race([[-14,-34],[20,-35],[42,-24],[46,0],[36,22],[14,26],[-4,38],[-30,36],[-45,18],[-40,-4],[-44,-22],[-32,-33]],
		textured(Color(0.45,0.32,0.17), Color(0.6,0.45,0.25), 0.05))

func _side(i: int) -> Vector3:
	var n := track.size()
	var d := (track[(i + 1) % n] - track[(i - 1 + n) % n]).normalized()
	return Vector3(d.z, 0, -d.x)

## Замкнутая лента между смещениями a и b от оси дороги, без разрывов и нахлёстов
func _strip(a: float, b: float, y: float, m: StandardMaterial3D, colors: Array = []) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := track.size()
	for i in n:
		var j := (i + 1) % n
		var p := [track[i] + _side(i) * a, track[j] + _side(j) * a, track[j] + _side(j) * b, track[i] + _side(i) * b]
		if not colors.is_empty():
			st.set_color(colors[(i / 2) % colors.size()])
		st.set_normal(Vector3.UP)
		for k in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(p[k] + Vector3(0, y, 0))
	var two: StandardMaterial3D = m.duplicate()
	two.cull_mode = BaseMaterial3D.CULL_DISABLED
	two.vertex_color_use_as_albedo = not colors.is_empty()
	add_mesh(st.commit(), two, Vector3.ZERO)

func _tree_mesh(leaf: Color) -> ArrayMesh:
	var trunk := SurfaceTool.new()
	var crown := SurfaceTool.new()
	var stem := CylinderMesh.new()
	stem.bottom_radius = 0.38
	stem.top_radius = 0.2
	stem.height = 2.6
	stem.radial_segments = 8
	stem.rings = 1
	trunk.append_from(stem, 0, Transform3D(Basis(), Vector3(0, 1.3, 0)))
	var branch := CarModel.cylinder(0.11, 1.5, 6)
	for i in 4:
		var a := TAU * i / 4.0 + 0.5
		trunk.append_from(branch, 0, Transform3D(Basis(Vector3(cos(a), 0, sin(a)), 0.8), Vector3(sin(a) * 0.45, 2.45, -cos(a) * 0.45)))
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 9
	ball.rings = 5
	for i in 11:
		var p := Vector3(rng.randf_range(-1.2, 1.2), rng.randf_range(2.7, 4.3), rng.randf_range(-1.2, 1.2))
		crown.append_from(ball, 0, Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.65, 1.05)), p))
	var mesh := trunk.commit()
	crown.commit(mesh)
	mesh.surface_set_material(0, mat(Color(0.42, 0.27, 0.15)))
	mesh.surface_set_material(1, textured(leaf.darkened(0.3), leaf.lightened(0.25), 0.9))
	return mesh

func _scatter(mesh: Mesh, list: Array) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = list.size()
	for i in list.size():
		multi.set_instance_transform(i, list[i])
	var n := MultiMeshInstance3D.new()
	n.multimesh = multi
	add_child(n)

func _race(points: Array, ground: Material) -> void:
	radius = 55.0
	box(Vector3(150, 1, 150), Vector3(0, -0.5, 0), ground)
	var curve := Curve3D.new()
	var n := points.size()
	for i in n + 1:
		var p := Vector3(points[i % n][0], 0, points[i % n][1])
		var prev := Vector3(points[(i - 1 + n) % n][0], 0, points[(i - 1 + n) % n][1])
		var next := Vector3(points[(i + 1) % n][0], 0, points[(i + 1) % n][1])
		var tangent := (next - prev) / 6.0
		curve.add_point(p, -tangent, tangent)
	var length := curve.get_baked_length()
	var count := int(length / 2.0)
	for i in count:
		track.append(curve.sample_baked(length * i / count))
	for i in 8:
		checkpoints.append(track[(i + 1) * count / 8 % count])
	var dir0 := (track[1] - track[0]).normalized()
	var side0 := _side(0)
	for i in Data.MAX_CARS:
		var pos := track[0] - dir0 * (2.0 + 3.2 * (i / 2)) + side0 * (-2.2 if i % 2 == 0 else 2.2) + Vector3(0, 0.9, 0)
		spawns.append(Transform3D(Basis(Vector3.UP, atan2(dir0.x, dir0.z)), pos))

	# отбойники: коллизия цельными отрезками внахлёст
	var rails := {-1.0: [], 1.0: []}
	for s in [-1.0, 1.0]:
		for i in range(0, count, 2):
			var a: Vector3 = track[i] + _side(i) * s * 8.0
			var b: Vector3 = track[(i + 2) % count] + _side((i + 2) % count) * s * 8.0
			var mid: Vector3 = (a + b) / 2.0
			var near := false
			for q in track:
				near = near or mid.distance_to(q) < 7.2
			if near:
				continue
			rails[s].append([a, b, i])
			var shape := BoxShape3D.new()
			shape.size = Vector3(0.4, 1.0, a.distance_to(b) + 0.15)
			body(shape, mid + Vector3(0, 0.5, 0), Vector3(0, rad_to_deg(atan2(b.x - a.x, b.z - a.z)), 0))
	if not visual:
		return
	var asphalt := textured(Color(0.23,0.24,0.27), Color(0.33,0.34,0.37), 0.5, 0.75)
	_strip(-5.6, 5.6, 0.02, asphalt)
	for s in [-1.0, 1.0]:
		_strip(s * 5.6, s * 6.7, 0.035, mat(Color.WHITE, 0.55), [Color(0.9, 0.1, 0.08), Color(0.96, 0.96, 0.96)])
		_strip(s * 5.15, s * 5.35, 0.03, mat(Color(0.95, 0.95, 0.95), 0.6))
		_strip(s * 6.7, s * 7.6, 0.012, textured(Color(0.6,0.5,0.34), Color(0.76,0.66,0.46), 0.4))
	var steel := mat(Color(0.78, 0.8, 0.84), 0.35, 0.6)
	var accent := mat(Color(0.9, 0.12, 0.1), 0.5)
	for s in [-1.0, 1.0]:
		for part in rails[s]:
			var a: Vector3 = part[0]
			var b: Vector3 = part[1]
			CarModel.tube(self, a + Vector3(0, 0.45, 0), b + Vector3(0, 0.45, 0), 0.14, steel)
			CarModel.tube(self, a + Vector3(0, 0.82, 0), b + Vector3(0, 0.82, 0), 0.14, accent if part[2] % 8 == 0 else steel)
			CarModel.tube(self, a, a + Vector3(0, 0.95, 0), 0.1, mat(Color(0.25,0.27,0.3)))
	for i in range(2, 12, 2):
		var p := track[i % count] + _side(i % count) * 0.0
		if i % 4 == 2:
			box(Vector3(0.25, 0.02, 1.6), p + Vector3(0, 0.035, 0), mat(Color(0.95,0.95,0.95)), false, Vector3(0, rad_to_deg(atan2(dir0.x, dir0.z)), 0))
	var yaw0 := rad_to_deg(atan2(dir0.x, dir0.z))
	for i in 22:
		for j in 2:
			box(Vector3(0.5, 0.02, 0.5), track[0] + side0 * (i * 0.5 - 5.25) + dir0 * (j * 0.5) + Vector3(0, 0.045, 0), mat(Color(0.97,0.97,0.97)) if (i + j) % 2 else mat(Color(0.05,0.05,0.05)), false, Vector3(0, yaw0, 0))
	for s in [-7.0, 7.0]:
		pillar(0.3, 5.0, track[0] + side0 * s, steel)
	box(Vector3(14.5, 1.1, 0.4), track[0] + Vector3(0, 5.0, 0), accent, false, Vector3(0, yaw0, 0))
	var banner := Label3D.new()
	banner.text = "СТАРТ · ФИНИШ"
	banner.font_size = 96
	banner.outline_size = 16
	banner.position = track[0] + Vector3(0, 5.0, 0) - dir0 * 0.25
	banner.rotation_degrees.y = yaw0 + 180.0
	add_child(banner)
	# трибуна у старта
	var seats := [Color(0.9,0.2,0.15), Color(0.15,0.45,0.85), Color(0.98,0.75,0.1)]
	for row in 3:
		var at := track[0] - side0 * (10.0 + row * 1.1)
		box(Vector3(1.1, 0.6 + row * 0.6, 12), at + Vector3(0, 0.3 + row * 0.3, 0), mat(Color(0.75,0.76,0.8)), false, Vector3(0, yaw0, 0))
		for k in 16:
			var person := SphereMesh.new()
			person.radius = 0.28
			person.height = 0.56
			add_mesh(person, mat(seats[(k + row) % 3]), at + dir0 * (k * 0.7 - 5.2) + Vector3(0, 0.9 + row * 0.6, 0))
	# деревья, кусты, цветы
	var greens := [Color(0.16,0.45,0.14), Color(0.3,0.55,0.16), Color(0.12,0.36,0.2)] if map_id == "circuit" else [Color(0.55,0.5,0.14), Color(0.8,0.45,0.1), Color(0.32,0.48,0.16)]
	var spots := [[], [], []]
	var bushes: Array = []
	for i in 420:
		var p := Vector3(rng.randf_range(-70, 70), 0, rng.randf_range(-70, 70))
		var gap := 999.0
		for q in track:
			gap = minf(gap, p.distance_to(q))
		if gap < 9.5 or p.distance_to(track[0]) < 17.0:
			continue
		var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.35)), p)
		if i % 4 == 0:
			bushes.append(t)
		elif spots[0].size() + spots[1].size() + spots[2].size() < (60 if Settings.get_value("quality") == 0 else 150):
			spots[i % 3].append(t)
	for k in 3:
		_scatter(_tree_mesh(greens[k]), spots[k])
	var shrub := SphereMesh.new()
	shrub.radius = 0.8
	shrub.height = 1.1
	shrub.radial_segments = 9
	shrub.rings = 4
	shrub.material = textured(greens[0].darkened(0.2), greens[1].lightened(0.2), 1.2)
	_scatter(shrub, bushes)
