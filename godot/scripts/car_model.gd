class_name CarModel
## Кузова строятся по сечениям вдоль машины (гладкие формы). Нос смотрит в +Z.
# body: [z, полуширина, низ, верх]; cab: стёкла [z, полуширина, низ, верх]; roof: [z_зад, z_перед, высота, полуширина]

const SHAPES := {
	"buggy": {"body": [[-1.25,0.34,0.05,0.34],[-1.0,0.46,0.0,0.46],[-0.3,0.48,0.0,0.38],[0.5,0.44,0.0,0.36],[1.1,0.36,0.02,0.26],[1.38,0.2,0.06,0.18]],
		"cab": [], "roof": [], "wheel": 0.38, "track": 0.82, "extra": ["cage","seat","spoiler"]},
	"monster": {"body": [[-1.3,0.56,0.34,0.68],[-1.15,0.66,0.28,0.76],[0.5,0.66,0.28,0.76],[0.7,0.62,0.28,0.72],[1.25,0.6,0.3,0.66],[1.4,0.48,0.36,0.56]],
		"cab": [[-0.6,0.56,0.72,1.0],[-0.4,0.55,0.72,1.22],[0.2,0.55,0.72,1.22],[0.62,0.54,0.72,0.82]], "roof": [-0.48,0.24,1.24,0.56], "wheel": 0.54, "track": 0.98, "extra": ["pipes","lightbar"]},
	"sport": {"body": [[-1.38,0.56,0.04,0.34],[-1.15,0.66,0.0,0.46],[-0.6,0.62,0.0,0.42],[0.3,0.6,0.0,0.38],[1.0,0.62,0.0,0.32],[1.4,0.54,0.02,0.2],[1.52,0.4,0.05,0.13]],
		"cab": [[-0.85,0.44,0.36,0.46],[-0.45,0.46,0.34,0.7],[0.0,0.46,0.34,0.69],[0.55,0.42,0.32,0.38]], "roof": [-0.48,0.05,0.71,0.4], "wheel": 0.32, "track": 0.74, "visual_track": 0.83, "extra": ["spoiler","stripe"]},
	"rally": {"body": [[-1.32,0.54,0.04,0.46],[-1.15,0.62,0.0,0.52],[0.5,0.6,0.0,0.48],[1.15,0.6,0.0,0.4],[1.38,0.52,0.02,0.3],[1.45,0.4,0.06,0.24]],
		"cab": [[-1.14,0.5,0.44,0.62],[-0.92,0.52,0.44,0.94],[0.12,0.52,0.44,0.94],[0.68,0.48,0.42,0.5]], "roof": [-0.95,0.14,0.96,0.5], "wheel": 0.35, "track": 0.74, "visual_track": 0.81, "extra": ["lightbar","stripe","scoop","flaps"]},
	"drift": {"body": [[-1.35,0.58,0.04,0.4],[-1.15,0.68,0.0,0.48],[-0.3,0.6,0.0,0.4],[0.7,0.62,0.0,0.4],[1.25,0.64,0.0,0.3],[1.45,0.54,0.02,0.2]],
		"cab": [[-0.8,0.46,0.38,0.48],[-0.45,0.48,0.36,0.78],[0.05,0.48,0.36,0.78],[0.55,0.44,0.34,0.42]], "roof": [-0.5,0.1,0.8,0.43], "wheel": 0.32, "track": 0.79, "visual_track": 0.85, "extra": ["bigwing","glow","splitter"]},
	"offroad": {"body": [[-1.4,0.54,0.14,0.56],[-1.25,0.62,0.1,0.6],[0.8,0.62,0.1,0.6],[1.25,0.58,0.12,0.54],[1.4,0.48,0.18,0.44]],
		"cab": [[-0.2,0.54,0.56,0.92],[0.0,0.54,0.56,1.1],[0.55,0.52,0.56,1.08],[0.88,0.5,0.54,0.62]], "roof": [-0.1,0.55,1.12,0.53], "wheel": 0.44, "track": 0.84, "extra": ["cage","lightbar","spare"]},
	"classic": {"body": [[-1.35,0.34,0.08,0.3],[-1.05,0.54,0.0,0.52],[-0.55,0.56,0.0,0.56],[0.4,0.54,0.0,0.56],[0.95,0.46,0.0,0.52],[1.3,0.34,0.04,0.4],[1.42,0.2,0.1,0.3]],
		"cab": [[-0.8,0.44,0.5,0.66],[-0.5,0.46,0.5,0.96],[0.05,0.46,0.5,0.96],[0.45,0.42,0.5,0.6]], "roof": [-0.55,0.1,0.98,0.43], "wheel": 0.34, "track": 0.74, "extra": ["antenna","stripe","chrome"]},
	"future": {"body": [[-1.35,0.56,0.08,0.44],[-0.9,0.66,0.02,0.5],[-0.1,0.5,0.0,0.4],[0.7,0.58,0.0,0.32],[1.3,0.42,0.02,0.2],[1.65,0.12,0.06,0.12]],
		"cab": [[-0.75,0.3,0.4,0.52],[-0.4,0.42,0.36,0.74],[0.1,0.4,0.34,0.7],[0.75,0.2,0.3,0.34]], "roof": [], "wheel": 0.36, "track": 0.82, "visual_track": 0.85, "extra": ["glow","fins"]},
	"heavy": {"body": [[-1.38,0.64,0.06,0.66],[-1.25,0.72,0.0,0.72],[0.8,0.72,0.0,0.72],[1.25,0.66,0.02,0.58],[1.52,0.54,0.1,0.4]],
		"cab": [[-0.75,0.58,0.68,0.96],[-0.6,0.58,0.68,1.08],[0.25,0.58,0.68,1.08],[0.55,0.54,0.68,0.76]], "roof": [-0.68,0.32,1.1,0.6], "wheel": 0.42, "track": 0.94, "extra": ["pipes","plates","chrome"]},
	"speedster": {"body": [[-1.42,0.46,0.04,0.36],[-1.1,0.56,0.0,0.42],[-0.2,0.46,0.0,0.34],[0.7,0.44,0.0,0.28],[1.3,0.3,0.02,0.2],[1.68,0.14,0.04,0.13]],
		"cab": [[-0.7,0.3,0.32,0.4],[-0.45,0.34,0.3,0.6],[-0.1,0.34,0.3,0.56],[0.3,0.28,0.28,0.32]], "roof": [], "wheel": 0.33, "track": 0.73, "extra": ["fins","stripe","splitter"]},
}
static var _cache := {}

static func paint(color: Color, metallic := 0.1, rough := 0.35, glow := 0.0) -> StandardMaterial3D:
	var key := [color, metallic, rough, glow]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	_cache[key] = m
	return m

static func _add(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.position = pos
	n.rotation_degrees = rot
	parent.add_child(n)
	return n

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, b, c, a, c, d]:
		st.add_vertex(v)

## Гладкая форма по сечениям: скруглённый прямоугольник в каждом сечении, торцы закрыты
static func loft(sections: Array, power := 0.45) -> ArrayMesh:
	const N := 20
	var rings: Array = []
	for s in sections:
		var ring: Array = []
		for i in N:
			var a := TAU * i / N
			var x: float = signf(cos(a)) * pow(absf(cos(a)), power) * s[1]
			var y: float = (s[2] + s[3]) / 2.0 + signf(sin(a)) * pow(absf(sin(a)), power) * (s[3] - s[2]) / 2.0
			ring.append(Vector3(x, y, s[0]))
		rings.append(ring)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for r in rings.size() - 1:
		for i in N:
			var j := (i + 1) % N
			_quad(st, rings[r][i], rings[r + 1][i], rings[r + 1][j], rings[r][j])
	st.set_smooth_group(1)
	for end in [0, rings.size() - 1]:
		var mid := Vector3(0, (sections[end][2] + sections[end][3]) / 2.0, sections[end][0])
		for i in N:
			var j := (i + 1) % N
			var tri := [mid, rings[end][i], rings[end][j]] if end == 0 else [mid, rings[end][j], rings[end][i]]
			for v in tri:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()

## Тело вращения вокруг оси X: profile = [x, радиус]
static func lathe(profile: Array, segments := 20) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in profile.size() - 1:
		st.set_smooth_group(k)
		for i in segments:
			var a := TAU * i / segments
			var b := TAU * (i + 1) / segments
			var p: Array = profile[k]
			var q: Array = profile[k + 1]
			_quad(st, Vector3(p[0], cos(a) * p[1], sin(a) * p[1]), Vector3(p[0], cos(b) * p[1], sin(b) * p[1]),
				Vector3(q[0], cos(b) * q[1], sin(b) * q[1]), Vector3(q[0], cos(a) * q[1], sin(a) * q[1]))
	st.generate_normals()
	return st.commit()

static func box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _add(parent, m, mat, pos, rot)

static func cylinder(radius: float, height := 1.0, segments := 10) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = segments
	m.rings = 1
	return m

## Растягивает единичный цилиндр между двумя точками (трубы, рычаги, пружины)
static func stretch(node: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var y := d.normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	node.transform = Transform3D(Basis(x, y * d.length(), x.cross(y)), (a + b) / 2.0)

static func tube(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var n := _add(parent, cylinder(radius), mat)
	stretch(n, a, b)
	return n

static func wheel(radius: float, rim: Color, side := 1.0) -> Node3D:
	var root := Node3D.new()
	var w := radius * 0.4
	var rubber := paint(Color(0.07, 0.07, 0.08), 0.0, 0.85)
	var metal := paint(rim, 0.55, 0.25)
	var key := "tire%.2f" % radius
	if not _cache.has(key):
		_cache[key] = lathe([[-w * 0.8, radius * 0.62], [-w, radius * 0.8], [-w * 0.85, radius * 0.95], [-w * 0.55, radius],
			[w * 0.55, radius], [w * 0.85, radius * 0.95], [w, radius * 0.8], [w * 0.8, radius * 0.62], [-w * 0.8, radius * 0.62]])
		_cache[key + "rim"] = lathe([[w * 0.55, 0.01], [w * 0.6, radius * 0.5], [w * 0.92, radius * 0.58], [w * 0.92, radius * 0.66], [w * 0.7, radius * 0.66]])
	_add(root, _cache[key], rubber)
	var face := Node3D.new()      # лицевая сторона смотрит наружу
	face.rotation.y = 0.0 if side > 0 else PI
	root.add_child(face)
	_add(face, _cache[key + "rim"], metal)
	for i in 5:
		var a := TAU * i / 5.0
		tube(face, Vector3(w * 0.75, 0, 0), Vector3(w * 0.85, cos(a) * radius * 0.56, sin(a) * radius * 0.56), radius * 0.07, metal)
	_add(face, cylinder(radius * 0.14, w * 0.5), paint(Color(1.0, 0.55, 0.05), 0.4, 0.3), Vector3(w * 0.8, 0, 0), Vector3(0, 0, 90))
	for i in 14:                  # протектор
		var a := TAU * i / 14.0
		box(root, Vector3(w * 1.25, radius * 0.07, radius * 0.17), rubber, Vector3(0, cos(a) * radius, sin(a) * radius), Vector3(rad_to_deg(a), 0, 0))
	return root

static func body(info: Dictionary) -> Node3D:
	var shape: Dictionary = SHAPES[info["body"]]
	var color: Color = info["color"]
	var root := Node3D.new()
	var main := paint(color, 0.15, 0.22)
	var trim := paint(color.darkened(0.35), 0.15, 0.3)
	var dark := paint(Color(0.14, 0.15, 0.18), 0.2, 0.5)
	var glass := paint(Color(0.16, 0.3, 0.45), 0.6, 0.06)
	var chrome := paint(Color(0.85, 0.86, 0.9), 0.7, 0.18)
	var white := paint(Color(0.96, 0.96, 0.96), 0.05, 0.3)
	var pts: Array = shape["body"]
	_add(root, loft(pts), main)
	var back: float = pts[0][0]
	var front: float = pts[-1][0]
	var w := 0.0
	var deck := 0.0
	for s in pts:
		w = maxf(w, s[1])
		deck = maxf(deck, s[3])
	var top := deck
	if not shape["cab"].is_empty():
		_add(root, loft(shape["cab"], 0.4), glass)
		var roof: Array = shape["roof"]
		if not roof.is_empty():
			top = roof[2]
			var mid: float = (roof[0] + roof[1]) / 2.0
			_add(root, loft([[roof[0], roof[3] * 0.9, top - 0.07, top], [mid, roof[3], top - 0.07, top + 0.04], [roof[1], roof[3] * 0.9, top - 0.07, top]], 0.35), main)
			for x in [-1.0, 1.0]:
				for z in [roof[0] + 0.04, mid, roof[1] - 0.04]:
					tube(root, Vector3(x * (roof[3] - 0.02), top - 0.05, z), Vector3(x * (roof[3] + 0.01), deck - 0.08, z), 0.03, main)
		else:
			top = shape["cab"][1][3]
	# днище, оси и бамперы: всё соединено с кузовом
	_add(root, loft([[back + 0.12, w * 0.6, -0.1, 0.08], [front - 0.3, w * 0.55, -0.1, 0.08]], 0.3), dark)
	for z in [-0.86, 0.86]:
		box(root, Vector3(w * 1.2, 0.14, 0.22), dark, Vector3(0, 0.02, z))
		# крылья над колёсами
		var r: float = shape["wheel"]
		for x in [-1.0, 1.0]:
			var cx: float = x * shape.get("visual_track", shape["track"])
			var arc: Array = []
			for i in 7:
				var a := lerpf(0.3, PI - 0.3, i / 6.0)
				arc.append(Vector3(cx, -0.07 + (r - 0.3) * 0.55 + sin(a) * (r + 0.1), z + cos(a) * (r + 0.1)))
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_smooth_group(-1)
			var half := Vector3(r * 0.46, 0, 0)
			var up := Vector3(0, 0.05, 0)
			for i in 6:
				var a: Vector3 = arc[i]
				var b: Vector3 = arc[i + 1]
				_quad(st, a - half + up, a + half + up, b + half + up, b - half + up)
				_quad(st, a - half, b - half, b + half, a + half)
				_quad(st, a - half, a - half + up, b - half + up, b - half)
				_quad(st, a + half, b + half, b + half + up, a + half + up)
			st.generate_normals()
			_add(root, st.commit(), trim)
			tube(root, Vector3(x * w * 0.55, deck - 0.12, z), arc[3], 0.045, dark)
	for end in [[front, 1.0], [back, -1.0]]:
		var bz: float = end[0] + end[1] * 0.08
		tube(root, Vector3(-w * 0.9, 0.06, bz), Vector3(w * 0.9, 0.06, bz), 0.065, dark)
		for x in [-w * 0.45, w * 0.45]:
			tube(root, Vector3(x, 0.02, end[0] - end[1] * 0.2), Vector3(x, 0.06, bz), 0.04, dark)
	var nose: Array = pts[-1]
	var tail: Array = pts[0]
	for x in [-0.55, 0.55]:
		var head := SphereMesh.new()
		head.radius = 0.085
		head.height = 0.17
		_add(root, head, paint(Color(1.0, 0.96, 0.75), 0.0, 0.1, 1.2), Vector3(x * maxf(nose[1], 0.26), lerpf(nose[2], nose[3], 0.65), front - 0.03))
		box(root, Vector3(0.2, 0.08, 0.05), paint(Color(1.0, 0.08, 0.05), 0.0, 0.3, 0.9), Vector3(x * tail[1], lerpf(tail[2], tail[3], 0.7), back - 0.01))
	box(root, Vector3(nose[1] * 0.8, 0.07, 0.04), dark, Vector3(0, lerpf(nose[2], nose[3], 0.4), front + 0.01))
	for extra in shape["extra"]:
		match extra:
			"spoiler", "bigwing":
				var y := deck + (0.44 if extra == "bigwing" else 0.22)
				var span := w + (0.18 if extra == "bigwing" else 0.0)
				box(root, Vector3(span * 2.0, 0.05, 0.3), trim, Vector3(0, y, back + 0.12), Vector3(-8, 0, 0))
				for x in [-span, span]:
					box(root, Vector3(0.05, 0.2, 0.36), main, Vector3(x, y - 0.02, back + 0.12))
				for x in [-0.3, 0.3]:
					tube(root, Vector3(x, deck - 0.15, back + 0.22), Vector3(x, y, back + 0.12), 0.035, dark)
			"cage":
				var h := maxf(top, deck + 0.52) + 0.08
				for x in [-w * 0.95, w * 0.95]:
					tube(root, Vector3(x, deck - 0.12, -0.75), Vector3(x * 0.8, h, -0.5), 0.045, chrome)
					tube(root, Vector3(x * 0.8, h, -0.5), Vector3(x * 0.8, h, 0.05), 0.045, chrome)
					tube(root, Vector3(x * 0.8, h, 0.05), Vector3(x * 0.85, deck - 0.12, 0.75), 0.045, chrome)
				for z in [-0.5, 0.05]:
					tube(root, Vector3(-w * 0.76, h, z), Vector3(w * 0.76, h, z), 0.04, chrome)
			"seat":
				_driver(root, deck, color)
			"stripe":
				for x in [-0.13, 0.13]:
					for i in pts.size() - 1:
						var a := Vector3(x, pts[i][3] + 0.006, pts[i][0])
						var b := Vector3(x, pts[i + 1][3] + 0.006, pts[i + 1][0])
						if b.z > 0.2 or b.z < -0.8:
							box(root, Vector3(0.1, 0.012, a.distance_to(b)), white, (a + b) / 2.0, Vector3(rad_to_deg(-atan2(b.y - a.y, b.z - a.z)), 0, 0))
			"lightbar":
				box(root, Vector3(0.82, 0.05, 0.08), dark, Vector3(0, top + 0.07, 0.0))
				for i in 4:
					box(root, Vector3(0.14, 0.1, 0.1), paint(Color(1, 0.88, 0.45), 0.0, 0.2, 1.0), Vector3(-0.27 + i * 0.18, top + 0.13, 0.0))
			"pipes":
				for x in [-w * 0.75, w * 0.75]:
					tube(root, Vector3(x, deck - 0.15, -0.95), Vector3(x, deck + 0.42, -1.05), 0.08, chrome)
			"scoop":
				_add(root, loft([[0.6, 0.18, deck - 0.05, deck + 0.1], [0.95, 0.15, deck - 0.1, deck + 0.04]], 0.4), dark)
			"flaps":
				for x in [-w, w]:
					box(root, Vector3(0.22, 0.24, 0.04), paint(Color(0.9, 0.1, 0.08), 0.0, 0.7), Vector3(x, -0.02, -1.3))
			"splitter":
				box(root, Vector3(w * 2.0, 0.04, 0.26), dark, Vector3(0, -0.02, front - 0.14))
			"glow":
				var neon := paint(color.lerp(Color(0.1, 0.9, 1.0), 0.7), 0.0, 0.3, 2.0)
				for x in [-w - 0.01, w + 0.01]:
					tube(root, Vector3(x * 0.93, 0.13, -0.55), Vector3(x * 0.93, 0.13, 0.55), 0.035, neon)
			"spare":
				var spare := wheel(0.34, Color(0.7, 0.7, 0.75))
				spare.position = Vector3(0, deck + 0.12, -1.0)
				spare.rotation_degrees = Vector3(0, 0, 90)
				root.add_child(spare)
			"antenna":
				tube(root, Vector3(0.4, deck - 0.1, -1.0), Vector3(0.46, deck + 0.85, -1.2), 0.015, chrome)
				box(root, Vector3(0.02, 0.13, 0.2), paint(Color(1, 0.2, 0.1), 0.0, 0.5), Vector3(0.46, deck + 0.8, -1.3))
			"fins":
				for x in [-w * 0.85, w * 0.85]:
					_add(root, loft([[-0.2, 0.025, 0.3, 0.4], [-0.9, 0.03, 0.3, 0.66], [-1.3, 0.025, 0.3, 0.72]]), trim, Vector3(x, 0, 0))
			"plates":
				for x in [-w, w]:
					box(root, Vector3(0.08, 0.3, 0.9), dark, Vector3(x, 0.34, 0))
					for z in [-0.35, 0.0, 0.35]:
						for y in [0.25, 0.43]:
							box(root, Vector3(0.11, 0.05, 0.05), chrome, Vector3(x, y, z))
			"chrome":
				for x in [-w, w]:
					tube(root, Vector3(x * 0.98, 0.12, -0.5), Vector3(x * 0.98, 0.12, 0.5), 0.035, chrome)
	return root

## Шарнир/сустав: маленький шар
static func _ball(parent: Node3D, radius: float, mat: Material, pos: Vector3) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 12
	m.rings = 6
	return _add(parent, m, mat, pos)

## Водитель открытой машины: сиденье, туловище, плечи, руки с кистями на руле и голова в шлеме
static func _driver(root: Node3D, deck: float, color: Color) -> void:
	var suit := paint(Color(0.12, 0.3, 0.75) if color.b < 0.6 else Color(0.85, 0.2, 0.15), 0.0, 0.7)
	var glove := paint(Color(0.1, 0.1, 0.12), 0.0, 0.8)
	var white := paint(Color(0.96, 0.96, 0.96), 0.05, 0.3)
	var dark := paint(Color(0.14, 0.15, 0.18), 0.2, 0.5)
	var y := deck - 0.1          # низ кабины: туловище уходит в кузов и не «висит»
	box(root, Vector3(0.5, 0.06, 0.62), dark, Vector3(0, y + 0.02, -0.16))
	box(root, Vector3(0.44, 0.5, 0.1), dark, Vector3(0, y + 0.24, -0.46), Vector3(-10, 0, 0))
	_add(root, loft([[-0.38, 0.16, y - 0.02, y + 0.3], [-0.28, 0.19, y - 0.04, y + 0.38], [-0.16, 0.14, y - 0.02, y + 0.3]], 0.6), suit)
	for x in [-1.0, 1.0]:
		var shoulder := Vector3(x * 0.2, y + 0.3, -0.26)
		var elbow := Vector3(x * 0.25, y + 0.19, -0.06)
		var hand := Vector3(x * 0.13, y + 0.29, 0.12)
		_ball(root, 0.075, suit, shoulder)
		tube(root, shoulder, elbow, 0.055, suit)
		_ball(root, 0.055, suit, elbow)
		tube(root, elbow, hand, 0.045, suit)
		_ball(root, 0.055, glove, hand)
		tube(root, Vector3(x * 0.08, y + 0.05, -0.2), Vector3(x * 0.13, y + 0.06, 0.2), 0.065, suit)
	# руль на колонке
	var rim := TorusMesh.new()
	rim.inner_radius = 0.11
	rim.outer_radius = 0.15
	rim.rings = 20
	rim.ring_segments = 8
	_add(root, rim, glove, Vector3(0, y + 0.29, 0.13), Vector3(-68, 0, 0))
	tube(root, Vector3(-0.13, y + 0.29, 0.13), Vector3(0.13, y + 0.29, 0.13), 0.016, dark)
	tube(root, Vector3(0, y + 0.29, 0.13), Vector3(0, y + 0.06, 0.3), 0.025, dark)
	_ball(root, 0.06, suit, Vector3(0, y + 0.39, -0.26))
	_ball(root, 0.165, white, Vector3(0, y + 0.52, -0.23))
	box(root, Vector3(0.23, 0.075, 0.09), paint(Color(0.16, 0.3, 0.45), 0.6, 0.06), Vector3(0, y + 0.53, -0.09))

## Целая машина на колёсах для гаража и меню
static func showcase(index: int) -> Node3D:
	var info: Dictionary = Data.CARS[index]
	var shape: Dictionary = SHAPES[info["body"]]
	var root := Node3D.new()
	var shell := body(info)
	var r: float = shape["wheel"]
	shell.position.y = r + 0.1
	root.add_child(shell)
	var metal := paint(Color(0.75, 0.77, 0.8), 0.7, 0.3)
	var spring := paint(Color(1.0, 0.75, 0.05), 0.3, 0.35)
	for x in [-1.0, 1.0]:
		for z in [-0.86, 0.86]:
			var w := wheel(r, Color(0.85, 0.85, 0.9), x)
			w.position = Vector3(x * shape.get("visual_track", shape["track"]), r, z)
			root.add_child(w)
			var hub: Vector3 = w.position - Vector3(x * r * 0.3, 0, 0)
			tube(root, Vector3(x * 0.25, r + 0.05, z), hub, 0.05, metal)
			tube(root, Vector3(x * 0.4, r + 0.45, z), hub + Vector3(-x * 0.1, 0, 0), 0.07, spring)
	return root
