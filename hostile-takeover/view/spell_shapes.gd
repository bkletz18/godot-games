extends RefCounted
## The solid things the spells throw about, made once out of a few flat faces each: sword, shard, coin, rock, mine, coil, magnet ...
## Sizes are about one metre; y is up. UV.x says what a face is made of (spell_chrome.gdshader): 0 metal, 0.5 dark grip, 1 the spell's colour.

static var _made := {}


static func of(id: String) -> ArrayMesh:
	if not _made.has(id):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_build(st, id)
		_made[id] = st.commit()
	return _made[id]


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, part: float) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	for p: Vector3 in [a, b, c]:
		st.set_normal(n)
		st.set_uv(Vector2(part, 0))
		st.add_vertex(p)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, part: float) -> void:
	_tri(st, a, b, c, part)
	_tri(st, a, c, d, part)


## Turned on a lathe round y. prof: [[radius, height, part of the face that ends here]]
static func _turn(st: SurfaceTool, prof: Array, sides: int, xf := Transform3D(), rough := 0.0) -> void:
	for i in range(1, prof.size()):
		var ring := []
		for k in sides + 1:
			var a := (k % sides) * TAU / sides
			for j: int in [i - 1, i]:
				var bump := 1.0 + rough * (fposmod(sin((k % sides) * 12.9 + j * 78.2) * 43758.5, 1.0) - 0.5)
				ring.append(xf * (Vector3(cos(a) * prof[j][0], prof[j][1], sin(a) * prof[j][0]) * bump))
		for k in sides:
			_quad(st, ring[k * 2], ring[k * 2 + 1], ring[k * 2 + 3], ring[k * 2 + 2], prof[i][2] if prof[i].size() > 2 else 0.0)


static func _box(st: SurfaceTool, mid: Vector3, size: Vector3, part: float) -> void:
	_turn(st, [[0.0, -0.5, part], [sqrt(0.5), -0.5, part], [sqrt(0.5), 0.5, part], [0.0, 0.5, part]], 4, Transform3D(Basis.from_scale(size) * Basis(Vector3.UP, PI / 4), mid))


## Along a bent line in the x-y plane, four-sided. pts: [[Vector2, half its thickness, part]]
static func _bend(st: SurfaceTool, pts: Array) -> void:
	var rings := []
	for i in pts.size():
		var on: Vector2 = (pts[mini(i + 1, pts.size() - 1)][0] - pts[maxi(i - 1, 0)][0]).normalized().orthogonal() * float(pts[i][1])
		var p := Vector3(pts[i][0].x, pts[i][0].y, 0)
		var z := Vector3(0, 0, pts[i][1])
		var o := Vector3(on.x, on.y, 0)
		rings.append([p + o + z, p - o + z, p - o - z, p + o - z])
	for i in range(1, rings.size()):
		for k in 4:
			_quad(st, rings[i - 1][k], rings[i][k], rings[i][(k + 1) % 4], rings[i - 1][(k + 1) % 4], pts[i][2])
	for e: Array in [rings[0], rings[rings.size() - 1]]:
		_quad(st, e[0], e[1], e[2], e[3], pts[0][2])


static func _ball(r: float, y: float, part: float, rings := 5) -> Array:
	var out := []
	for i in rings + 1:
		out.append([sin(PI * i / rings) * r, y - cos(PI * i / rings) * r, part])
	return out


static func _build(st: SurfaceTool, id: String) -> void:
	match id:
		"sword":                              # one metre, its point at 0
			_turn(st, [[0.0, 0.0], [0.048, 0.10], [0.064, 0.70]], 4, Transform3D(Basis.from_scale(Vector3(1, 1, 0.34)), Vector3.ZERO))
			_bend(st, [[Vector2(-0.19, 0.675), 0.010, 0.0], [Vector2(-0.12, 0.715), 0.020, 0.0], [Vector2(0.0, 0.72), 0.030, 0.0], [Vector2(0.12, 0.715), 0.020, 0.0], [Vector2(0.19, 0.675), 0.010, 0.0]])
			_turn(st, [[0.020, 0.73, 0.5], [0.024, 0.80, 0.5], [0.018, 0.91, 0.5]], 6)
			_turn(st, _ball(0.036, 0.94, 1.0, 4), 6)
		"shard":                              # a crystal, its foot at 0 and its point at 1
			_turn(st, [[0.0, 0.0], [0.13, 0.16], [0.10, 0.66], [0.0, 1.0]], 6, Transform3D(), 0.12)
		"splinter":
			_turn(st, [[0.0, -0.5], [0.16, -0.1], [0.0, 0.5]], 4, Transform3D(Basis.from_scale(Vector3(1, 1, 0.5)), Vector3.ZERO), 0.2)
		"coin":                               # lies flat, one metre wide
			_turn(st, [[0.0, 0.03], [0.36, 0.03], [0.39, 0.07], [0.5, 0.055], [0.5, -0.055], [0.39, -0.07], [0.36, -0.03], [0.0, -0.03]], 16)
			for s: float in [-1.0, 1.0]:
				_box(st, Vector3(0, 0.045 * s, 0), Vector3(0.07, 0.03, 0.56), 0.0)
				_box(st, Vector3(0, 0.045 * s, 0.14), Vector3(0.30, 0.03, 0.07), 0.0)
				_box(st, Vector3(0, 0.045 * s, -0.14), Vector3(0.30, 0.03, 0.07), 0.0)
		"rock":
			_turn(st, _ball(0.5, 0.0, 0.0, 6), 8, Transform3D(), 0.42)
		"mine":
			_turn(st, [[0.42, 0.0, 0.5], [0.46, 0.05, 0.5], [0.34, 0.12, 0.5]], 8)
			_turn(st, _ball(0.32, 0.34, 0.0, 6), 8)
			for i in 6:
				var a := i * TAU / 6.0
				var out := Vector3(cos(a), 0.45, sin(a)).normalized()
				_turn(st, [[0.055, 0.28], [0.04, 0.42], [0.0, 0.47]], 4, Transform3D(Basis(Quaternion(Vector3.UP, out)), Vector3(0, 0.34, 0)))
			_turn(st, [[0.12, 0.62, 0.5], [0.12, 0.68, 0.5], [0.085, 0.70, 1.0], [0.06, 0.77, 1.0], [0.0, 0.79, 1.0]], 8)
		"coil":
			for i in 3:
				var a := i * TAU / 3.0 + PI / 6
				_turn(st, [[0.05, 0.0, 0.5], [0.05, 0.62, 0.5]], 4, Transform3D(Basis(Vector3(sin(a), 0, -cos(a)), -0.72), Vector3(cos(a) * 0.52, 0, sin(a) * 0.52)))
			_turn(st, [[0.30, 0.10, 0.0], [0.34, 0.18, 0.0], [0.16, 0.30, 0.0], [0.09, 0.40, 0.5], [0.07, 1.28, 0.5]], 8)
			for i in 4:
				var y := 0.48 + i * 0.21
				var r := 0.27 - i * 0.035
				_turn(st, [[0.07, y - 0.045], [r, y - 0.03], [r + 0.03, y], [r, y + 0.03], [0.07, y + 0.045]], 10)
			_turn(st, _ball(0.21, 1.42, 0.0, 6), 10)
			_turn(st, [[0.225, 1.395, 1.0], [0.235, 1.42, 1.0], [0.225, 1.445, 1.0]], 10)
		"magnet":                             # hangs with its two ends down
			var pts := [[Vector2(-0.36, -0.42), 0.12, 0.0], [Vector2(-0.36, -0.20), 0.12, 0.0], [Vector2(-0.36, 0.0), 0.12, 1.0]]
			for i in range(1, 9):
				pts.append([Vector2(-cos(PI * i / 8.0), sin(PI * i / 8.0)) * 0.36, 0.12, 1.0])
			pts.append([Vector2(0.36, -0.20), 0.12, 1.0])
			pts.append([Vector2(0.36, -0.42), 0.12, 0.0])
			_bend(st, pts)
		"bullet":                             # its nose at 0
			_turn(st, [[0.0, 0.0], [0.055, 0.09], [0.085, 0.24], [0.085, 0.46], [0.10, 0.47, 1.0], [0.10, 0.95, 1.0], [0.0, 0.95, 1.0]], 8)
		"horns":
			for s: float in [-1.0, 1.0]:
				_bend(st, [[Vector2(0.10 * s, 0.0), 0.13, 0.5], [Vector2(0.32 * s, 0.0), 0.125, 0.5], [Vector2(0.55 * s, 0.10), 0.11, 0.0], [Vector2(0.70 * s, 0.30), 0.085, 0.0], [Vector2(0.72 * s, 0.55), 0.055, 0.0], [Vector2(0.62 * s, 0.82), 0.012, 0.0]])
			_turn(st, _ball(0.17, 0.02, 1.0, 4), 6)
		"canopy":                             # a parachute, its lines meet at 0
			for i in 12:
				for j in 4:
					var c := []
					for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
						var a := (i + q.x) * TAU / 12.0
						var b := (j + q.y) * 1.45 / 4.0
						c.append(Vector3(cos(a) * sin(b), 0.75 + cos(b) * 0.62, sin(a) * sin(b)))
					_quad(st, c[0], c[1], c[2], c[3], 1.0 if i % 2 else 0.0)
				var a2 := i * TAU / 12.0
				var rim := Vector3(cos(a2) * sin(1.45), 0.75 + cos(1.45) * 0.62, sin(a2) * sin(1.45))
				_quad(st, rim, rim + Vector3(0.02, 0, 0), Vector3(0.01, 0, 0), Vector3.ZERO, 0.5)
		"stamp":                              # stands on its face
			_box(st, Vector3(0, 0.05, 0), Vector3(1.0, 0.10, 0.74), 1.0)
			_box(st, Vector3(0, 0.19, 0), Vector3(1.06, 0.18, 0.80), 0.0)
			_turn(st, [[0.22, 0.28, 0.0], [0.10, 0.36, 0.0], [0.08, 0.58, 0.5], [0.20, 0.72, 0.5], [0.20, 0.86, 0.5], [0.0, 0.96, 0.5]], 8)
		"plate":                              # a small shield, its front to +z
			var rim := [Vector3(-0.34, 0.42, -0.10), Vector3(0, 0.50, 0.0), Vector3(0.34, 0.42, -0.10), Vector3(0.32, -0.05, -0.10), Vector3(0, -0.55, 0.0), Vector3(-0.32, -0.05, -0.10)]
			for i in 6:
				var a: Vector3 = rim[i]
				var b: Vector3 = rim[(i + 1) % 6]
				var mid := Vector3(0, 0.05, 0.10)
				_quad(st, a, b, b.lerp(mid, 0.22), a.lerp(mid, 0.22), 0.0)
				_tri(st, a.lerp(mid, 0.22), b.lerp(mid, 0.22), mid, 1.0)
		"gun":                                # five barrels in a drum, the muzzle at 1, y forward and z up
			for i in 5:
				var a := i * TAU / 5.0
				_turn(st, [[0.0, 0.25], [0.05, 0.25], [0.05, 1.0], [0.0, 1.0, 0.5]], 6, Transform3D(Basis(), Vector3(cos(a) * 0.115, 0, sin(a) * 0.115)))
			for y: float in [0.45, 0.88]:
				_turn(st, [[0.0, y, 1.0], [0.20, y, 1.0], [0.20, y + 0.06, 1.0], [0.0, y + 0.06, 1.0]], 10)
			_box(st, Vector3(0, 0.08, 0), Vector3(0.36, 0.42, 0.38), 0.0)
			_box(st, Vector3(0, 0.05, 0.21), Vector3(0.10, 0.50, 0.08), 1.0)
			_box(st, Vector3(0.25, 0.05, -0.04), Vector3(0.18, 0.26, 0.30), 0.5)
		"bomb":                               # its nose at 0
			_turn(st, [[0.0, 0.0], [0.13, 0.05], [0.21, 0.20], [0.23, 0.36], [0.23, 0.44, 1.0], [0.21, 0.56], [0.12, 0.76], [0.07, 0.86, 0.5], [0.0, 0.86, 0.5]], 10)
			for i in 4:
				var a := i * TAU / 4.0
				_box(st, Vector3(cos(a) * 0.14, 0.86, sin(a) * 0.14), Vector3(0.24 if i % 2 == 0 else 0.03, 0.22, 0.03 if i % 2 == 0 else 0.24), 0.0)
		"plane":                              # one metre from nose to tail, y forward, x along its wings, z up
			_turn(st, [[0.0, 0.62], [0.05, 0.54], [0.085, 0.30], [0.085, -0.15], [0.03, -0.50], [0.0, -0.52]], 8)
			_turn(st, [[0.0, 0.42, 0.5], [0.05, 0.36, 0.5], [0.05, 0.22, 0.5], [0.0, 0.14, 0.5]], 6, Transform3D(Basis(), Vector3(0, 0, 0.06)))
			for s: float in [-1.0, 1.0]:
				_quad(st, Vector3(0.06 * s, 0.24, 0.0), Vector3(0.62 * s, -0.08, 0.03), Vector3(0.62 * s, -0.22, 0.03), Vector3(0.06 * s, -0.10, 0.0), 0.0)
				_quad(st, Vector3(0.62 * s, -0.08, 0.035), Vector3(0.50 * s, -0.012, 0.035), Vector3(0.50 * s, -0.19, 0.035), Vector3(0.62 * s, -0.22, 0.035), 1.0)
				_quad(st, Vector3(0.03 * s, -0.34, 0.0), Vector3(0.26 * s, -0.48, 0.02), Vector3(0.26 * s, -0.56, 0.02), Vector3(0.03 * s, -0.48, 0.0), 0.0)
				_quad(st, Vector3(0.05 * s, -0.32, 0.0), Vector3(0.12 * s, -0.50, 0.20), Vector3(0.12 * s, -0.58, 0.20), Vector3(0.05 * s, -0.48, 0.0), 1.0)
				_turn(st, [[0.0, 0.20, 0.5], [0.05, 0.18, 0.0], [0.055, -0.08, 0.0], [0.04, -0.16, 1.0], [0.0, -0.16, 1.0]], 8, Transform3D(Basis(), Vector3(0.28 * s, 0, -0.03)))
		"pod":                                # what the mech comes down in, stands at 0
			_turn(st, [[0.0, 0.0, 0.5], [0.20, 0.0, 0.5], [0.30, 0.10, 0.5], [0.46, 0.24, 0.0], [0.48, 0.42, 0.0], [0.48, 0.50, 1.0], [0.44, 0.52, 0.0], [0.40, 0.86, 0.0], [0.40, 0.92, 1.0], [0.30, 1.06, 0.0], [0.0, 1.16, 0.5]], 8)
			for i in 4:
				var a := i * TAU / 4.0 + PI / 4
				var out := Vector3(cos(a), 0, sin(a))
				_quad(st, out * 0.44 + Vector3(0, 0.66, 0), out * 0.78 + Vector3(0, 0.10, 0), out * 0.70 + Vector3(0, -0.14, 0), out * 0.42 + Vector3(0, 0.18, 0), 0.0)
		"cross":                              # its middle at 0
			_box(st, Vector3.ZERO, Vector3(0.32, 1.0, 0.16), 0.0)
			_box(st, Vector3.ZERO, Vector3(1.0, 0.32, 0.15), 0.0)
			_box(st, Vector3.ZERO, Vector3(0.15, 0.82, 0.22), 1.0)
			_box(st, Vector3.ZERO, Vector3(0.82, 0.15, 0.21), 1.0)
		"crescent":                           # a blade that flies along y, two metres wide
			var pts := []
			for i in 13:
				var a := lerpf(-1.35, 1.35, i / 12.0)
				pts.append([Vector2(sin(a), cos(a) - 0.75), 0.012 + 0.15 * pow(cos(a * 1.12), 2.0), 0.0])
			_bend(st, pts)
		"head":                               # the dragon's, y forward, z up
			_turn(st, [[0.0, -0.55], [0.36, -0.40], [0.52, -0.05], [0.40, 0.30], [0.26, 0.85], [0.16, 1.15], [0.0, 1.25]], 6, Transform3D(Basis.from_scale(Vector3(1, 1, 0.62)), Vector3(0, 0, 0.10)))
			_turn(st, [[0.0, -0.10], [0.30, 0.05], [0.20, 0.70], [0.0, 1.00]], 6, Transform3D(Basis(Vector3.RIGHT, -0.42) * Basis.from_scale(Vector3(1, 1, 0.4)), Vector3(0, 0.0, -0.22)))
			for s: float in [-1.0, 1.0]:
				_turn(st, [[0.13, 0.0], [0.09, 0.55], [0.0, 1.25]], 5, Transform3D(Basis(Quaternion(Vector3.UP, Vector3(0.35 * s, -1.0, 0.55).normalized())), Vector3(0.24 * s, -0.20, 0.30)))
				_turn(st, [[0.10, 0.0], [0.0, 0.70]], 4, Transform3D(Basis(Quaternion(Vector3.UP, Vector3(0.9 * s, -0.8, 0.0).normalized())), Vector3(0.38 * s, -0.15, 0.0)))
				_turn(st, _ball(0.085, 0.0, 1.0, 4), 6, Transform3D(Basis(), Vector3(0.33 * s, 0.32, 0.22)))
				for q: float in [0.62, 0.86, 1.06]:
					_turn(st, [[0.045, 0.0, 1.0], [0.0, 0.24, 1.0]], 4, Transform3D(Basis(Quaternion(Vector3.UP, Vector3(0, 0.1, -1).normalized())), Vector3((0.24 - (q - 0.62) * 0.25) * s, q, 0.02)))
		"rib":                                # one piece of its back
			_turn(st, [[0.0, -0.62], [0.42, -0.30], [0.50, 0.10], [0.26, 0.50], [0.0, 0.62]], 6, Transform3D(Basis.from_scale(Vector3(1, 1, 0.85)), Vector3.ZERO))
			_turn(st, [[0.15, 0.0], [0.0, 0.85]], 4, Transform3D(Basis(Quaternion(Vector3.UP, Vector3(0, -0.75, 1).normalized())), Vector3(0, 0.05, 0.32)))
			for s: float in [-1.0, 1.0]:
				_turn(st, [[0.10, 0.0], [0.0, 0.55]], 4, Transform3D(Basis(Quaternion(Vector3.UP, Vector3(0.9 * s, -0.9, -0.1).normalized())), Vector3(0.36 * s, 0.05, 0.0)))
		"wing":                               # out along +x
			var tips := [Vector3(1.7, 0.95, 0.35), Vector3(3.9, 0.15, 0.10), Vector3(3.1, -1.25, 0.0), Vector3(2.0, -1.75, -0.05), Vector3(0.9, -1.6, -0.05)]
			var root := Vector3(0.15, 0.25, 0.0)
			for i in range(1, tips.size() - 1):
				var a: Vector3 = tips[i]
				var b: Vector3 = tips[i + 1]
				var dip: Vector3 = ((a + b) * 0.5).lerp(tips[0], 0.22)
				_tri(st, tips[0], a, dip, 0.0)
				_tri(st, tips[0], dip, b, 0.0)
			_tri(st, root, tips[0], tips[4], 0.0)
			for e: Array in [[root, tips[0]], [tips[0], tips[1]], [tips[0], tips[2]], [tips[0], tips[3]], [tips[0], tips[4]]]:
				var way: Vector3 = e[1] - e[0]
				_turn(st, [[0.085, 0.0], [0.05, way.length() * 0.6], [0.0, way.length() * 1.08]], 4, Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())), e[0]))
		_:                                    # ball
			_turn(st, _ball(0.5, 0.0, 0.0, 7), 12)
