extends RefCounted
## The solid things the spells throw about, made once out of a few flat faces each: sword, shard, coin, rock, mine, coil, magnet ...
## Sizes are about one metre; y is up. UV.x says what a face is made of (spell_chrome.gdshader): 0 metal, 0.5 dark grip, 1 the spell's colour,
## 2 the skin of a wing (UV.y: 1 at its torn edge), 3 horn and teeth, 4 light, 5 a hull of riveted plates, 6 scales.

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


## Rings of the same number of corners, skinned one after the other, with soft edges
static func _skin(st: SurfaceTool, rings: Array, part: float) -> void:
	var n: int = rings[0].size()
	var last := rings.size() - 1
	for i in last:
		for k in n:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var a := i + c.x
				var b := (k + c.y) % n
				var along: Vector3 = rings[mini(a + 1, last)][b] - rings[maxi(a - 1, 0)][b]
				var round_: Vector3 = rings[a][(b + 1) % n] - rings[a][(b + n - 1) % n]
				if round_.length_squared() < 1e-9:           # a point: the ring beside it knows
					var o: int = 1 if a == 0 else last - 1
					round_ = rings[o][(b + 1) % n] - rings[o][(b + n - 1) % n]
				st.set_normal(round_.cross(along).normalized())
				st.set_uv(Vector2(part, float(a) / last))
				st.add_vertex(rings[a][b])


## A hull along y. cuts: [[y, half its width, top, bottom]]
static func _hull(st: SurfaceTool, cuts: Array, sides: int, part: float, square := 1.0) -> void:
	var rings := []
	for c: Array in cuts:
		var ring := []
		for k in sides:
			var a := k * TAU / sides
			var x := signf(cos(a)) * pow(absf(cos(a)), square)
			var z := signf(sin(a)) * pow(absf(sin(a)), square)
			ring.append(Vector3(x * c[1], c[0], (c[2] + c[3]) * 0.5 + z * (c[2] - c[3]) * 0.5))
		rings.append(ring)
	_skin(st, rings, part)


## A round thing along any line: horns, bones, cables. thick: its radius at each place. ringed: it swells between the places, like a horn
static func _tube(st: SurfaceTool, pts: Array, thick: Array, sides: int, part: float, ringed := 0.0) -> void:
	var rings := []
	var side := Vector3.ZERO
	for i in pts.size():
		var way: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
		side = (side - way * side.dot(way)).normalized()
		var other := way.cross(side)
		for q: float in ([1.0 + ringed, 1.0 - ringed] if ringed > 0.0 and i < pts.size() - 1 else [1.0]):
			var ring := []
			for k in sides:
				var a := k * TAU / sides
				ring.append(pts[i] + (side * cos(a) + other * sin(a)) * thick[i] * q + (way * thick[i] * 0.25 if q < 1.0 else Vector3.ZERO))
			rings.append(ring)
	_skin(st, rings, part)


## A bent line through three places
static func _arc(a: Vector3, b: Vector3, c: Vector3, n: int) -> Array:
	var out := []
	for i in n + 1:
		var k := float(i) / n
		out.append(a.lerp(b, k).lerp(b.lerp(c, k), k))
	return out


static func _thin(from: float, to: float, n: int) -> Array:
	var out := []
	for i in n + 1:
		out.append(lerpf(from, to, float(i) / n))
	return out


## The skin between two fingers that start at the same place: hangs a little, and its edge is cut in
static func _web(st: SurfaceTool, root: Vector3, a: Vector3, b: Vector3, cut := 0.22, sag := 0.16) -> void:
	var at := func(u: float, v: float) -> Vector3:
		var f := u * (1.0 - cut * sin(PI * v))
		return root + (a - root).lerp(b - root, v) * f - Vector3(0, 0, sag * sin(PI * v) * u)
	for i in 6:
		for j in 6:
			var c := []
			for q: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
				c.append([at.call(q.x / 6.0, q.y / 6.0), q.x / 6.0])
			var n: Vector3 = (c[1][0] - c[3][0]).cross(c[2][0] - c[0][0])
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(n.normalized() if n.length_squared() > 1e-10 else Vector3(0, 0, 1))
				st.set_uv(Vector2(2.0, c[k][1]))
				st.add_vertex(c[k][0])


## A wing of a machine: front and back edge at its root and its tip, thick at a third of its depth
static func _foil(st: SurfaceTool, front0: Vector3, back0: Vector3, front1: Vector3, back1: Vector3, thick0: float, thick1: float, part: float, up := Vector3(0, 0, 1)) -> void:
	var m0 := front0.lerp(back0, 0.35)
	var m1 := front1.lerp(back1, 0.35)
	for q: float in [1.0, -1.0]:
		var a := m0 + up * thick0 * q
		var b := m1 + up * thick1 * q
		_quad(st, front0, front1, b, a, part)
		_quad(st, a, b, back1, back0, part)
	_quad(st, front1, m1 + up * thick1, back1, m1 - up * thick1, part)


static func _spike(st: SurfaceTool, at: Vector3, way: Vector3, thick: float, part: float, sides := 5) -> void:
	_turn(st, [[thick, 0.0, part], [thick * 0.62, way.length() * 0.5, part], [0.0, way.length(), part]], sides, Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())), at))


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
			for z: float in [-1.0, 1.0]:              # a blade with a groove, and light in the groove
				for x: float in [-1.0, 1.0]:
					var edge := [Vector3(0, 0, 0), Vector3(0.040 * x, 0.085, 0), Vector3(0.050 * x, 0.30, 0), Vector3(0.062 * x, 0.69, 0)]
					var ridge := [Vector3(0, 0, 0), Vector3(0.012 * x, 0.10, 0.017 * z), Vector3(0.015 * x, 0.30, 0.020 * z), Vector3(0.018 * x, 0.69, 0.022 * z)]
					var deep := [Vector3(0, 0, 0), Vector3(0, 0.12, 0.010 * z), Vector3(0, 0.30, 0.011 * z), Vector3(0, 0.69, 0.012 * z)]
					for i in 3:
						_quad(st, edge[i], edge[i + 1], ridge[i + 1], ridge[i], 0.0)
						_quad(st, ridge[i], ridge[i + 1], deep[i + 1], deep[i], 1.0 if i == 2 else 0.0)
			for x: float in [-1.0, 1.0]:              # the guard: two claws, and barbs above them
				_tube(st, _arc(Vector3(0, 0.715, 0), Vector3(0.17 * x, 0.745, 0), Vector3(0.225 * x, 0.640, 0), 6), [0.034, 0.030, 0.026, 0.023, 0.019, 0.013, 0.002], 6, 0.0)
				_spike(st, Vector3(0.045 * x, 0.700, 0), Vector3(0.050 * x, -0.085, 0), 0.016, 0.0, 4)
				_turn(st, _ball(0.017, 0.0, 1.0, 4), 6, Transform3D(Basis(), Vector3(0.105 * x, 0.722, 0.026)))
			_turn(st, _ball(0.040, 0.715, 1.0, 5), 8, Transform3D(Basis.from_scale(Vector3(1, 1, 0.9)), Vector3(0, 0, 0)))
			for i in 6:                               # the grip, wound with cord
				_turn(st, [[0.017, 0.745 + i * 0.027, 0.5], [0.025, 0.755 + i * 0.027, 0.5], [0.017, 0.772 + i * 0.027, 0.5]], 8)
			_turn(st, [[0.022, 0.905], [0.034, 0.918], [0.030, 0.935], [0.036, 0.950], [0.022, 0.975], [0.0, 0.990]], 8)
		"shard":                              # a crystal, its foot at 0 and its point at 1, with smaller ones round its foot
			_turn(st, [[0.0, 0.0], [0.115, 0.12], [0.130, 0.34], [0.098, 0.70], [0.045, 0.90], [0.0, 1.0]], 6, Transform3D(), 0.14)
			for i in 3:
				var a := i * TAU / 3.0 + 0.5
				var tall: float = [0.50, 0.36, 0.42][i]
				_turn(st, [[0.0, 0.0], [0.060, 0.08], [0.052, tall * 0.7], [0.0, tall]], 5, Transform3D(Basis(Quaternion(Vector3.UP, Vector3(cos(a) * 0.42, 1.0, sin(a) * 0.42).normalized())), Vector3(cos(a) * 0.075, 0.0, sin(a) * 0.075)), 0.16)
		"splinter":
			_turn(st, [[0.0, -0.5], [0.16, -0.1], [0.0, 0.5]], 4, Transform3D(Basis.from_scale(Vector3(1, 1, 0.5)), Vector3.ZERO), 0.2)
		"coin":                               # lies flat, one metre wide, with a milled edge
			var rim := []
			for y: float in [0.055, -0.055]:
				var ring := []
				for k in 40:
					var a := k * TAU / 40.0
					ring.append(Vector3(cos(a), 0, sin(a)) * (0.5 if k % 2 else 0.475) + Vector3(0, y, 0))
				rim.append(ring)
			for k in 40:
				_quad(st, rim[0][k], rim[0][(k + 1) % 40], rim[1][(k + 1) % 40], rim[1][k], 0.0)
			for s: float in [-1.0, 1.0]:
				_turn(st, [[0.475, 0.055 * s], [0.44, 0.075 * s], [0.40, 0.070 * s], [0.375, 0.030 * s], [0.0, 0.030 * s, 0.5]], 20)
				for i in 16:                          # beads inside the rim
					var a := i * TAU / 16.0
					_box(st, Vector3(cos(a) * 0.335, 0.036 * s, sin(a) * 0.335), Vector3(0.035, 0.022, 0.035), 0.0)
				_box(st, Vector3(0, 0.045 * s, 0), Vector3(0.055, 0.03, 0.52), 0.0)
				for e: Array in [[0.17, 0.0], [0.0, 0.0], [-0.17, 0.0]]:
					_box(st, Vector3(0, 0.045 * s, e[0]), Vector3(0.24, 0.03, 0.05), 0.0)
				_box(st, Vector3(-0.10, 0.045 * s, 0.09), Vector3(0.05, 0.03, 0.16), 0.0)
				_box(st, Vector3(0.10, 0.045 * s, -0.09), Vector3(0.05, 0.03, 0.16), 0.0)
		"rock":
			_turn(st, _ball(0.44, 0.0, 0.0, 8), 11, Transform3D(), 0.44)
			for i in 5:                               # lumps on it
				var out := Vector3(sin(i * 2.4), cos(i * 1.7), cos(i * 2.4)).normalized()
				_turn(st, _ball(0.17 + 0.03 * (i % 3), 0.0, 0.0, 5), 7, Transform3D(Basis(out, i), out * 0.34), 0.5)
		"mine":
			_turn(st, [[0.42, 0.0, 0.5], [0.46, 0.05, 0.5], [0.40, 0.09, 0.0], [0.34, 0.12, 0.5]], 14)
			for i in 6:                               # feet with bolts
				var a := (i + 0.5) * TAU / 6.0
				_box(st, Vector3(cos(a) * 0.44, 0.05, sin(a) * 0.44), Vector3(0.11, 0.09, 0.11), 0.0)
			_turn(st, _ball(0.32, 0.34, 0.0, 9), 14)
			_turn(st, [[0.318, 0.305, 0.5], [0.342, 0.315, 1.0], [0.342, 0.365, 1.0], [0.318, 0.375, 0.5]], 14)
			for i in 9:
				var a := i * TAU / 9.0
				var out := Vector3(cos(a), 0.15 if i % 3 == 0 else (0.62 if i % 3 == 1 else 0.95), sin(a)).normalized()
				_turn(st, [[0.066, 0.29, 0.5], [0.062, 0.335, 0.5], [0.036, 0.345], [0.030, 0.42], [0.0, 0.50]], 6, Transform3D(Basis(Quaternion(Vector3.UP, out)), Vector3(0, 0.34, 0)))
			_turn(st, [[0.15, 0.62, 0.5], [0.15, 0.665, 0.5], [0.10, 0.67, 0.0], [0.10, 0.70, 0.0], [0.080, 0.70, 4.0], [0.062, 0.77, 4.0], [0.0, 0.79, 4.0]], 10)
			for i in 4:                               # a cage over the lamp
				var a := i * TAU / 4.0 + 0.4
				_tube(st, _arc(Vector3(cos(a) * 0.125, 0.66, sin(a) * 0.125), Vector3(cos(a) * 0.13, 0.84, sin(a) * 0.13), Vector3(0, 0.83, 0), 4), _thin(0.011, 0.011, 4), 4, 0.0)
		"coil":
			for i in 3:
				var a := i * TAU / 3.0 + PI / 6
				var foot := Vector3(cos(a) * 0.54, 0, sin(a) * 0.54)
				_tube(st, [foot + Vector3(0, 0.02, 0), foot * 0.62 + Vector3(0, 0.30, 0), Vector3(cos(a) * 0.10, 0.44, sin(a) * 0.10)], [0.045, 0.038, 0.045], 6, 0.5)
				_turn(st, [[0.0, 0.0, 0.0], [0.11, 0.0, 0.0], [0.09, 0.05, 0.0], [0.0, 0.07, 0.0]], 8, Transform3D(Basis(), foot))
				_tube(st, _arc(foot * 0.95 + Vector3(0, 0.03, 0), foot * 0.5 + Vector3(0, -0.02, 0), Vector3(cos(a + 0.9) * 0.28, 0.14, sin(a + 0.9) * 0.28), 5), _thin(0.018, 0.018, 5), 5, 1.0)
			_turn(st, [[0.24, 0.08, 0.5], [0.32, 0.12, 0.0], [0.34, 0.18, 0.0], [0.27, 0.22, 0.5], [0.27, 0.27, 0.5], [0.16, 0.31, 0.0], [0.09, 0.40, 0.5], [0.07, 1.28, 0.5]], 14)
			for i in 6:
				_box(st, Vector3(cos(i * TAU / 6.0) * 0.30, 0.20, sin(i * TAU / 6.0) * 0.30), Vector3(0.05, 0.06, 0.05), 0.0)
			for i in 11:                              # windings, and three plates between them
				var y := 0.44 + i * 0.074
				var r := 0.20 - i * 0.0085
				if i % 4 == 0:
					_turn(st, [[0.07, y - 0.03], [r + 0.07, y - 0.022], [r + 0.10, y], [r + 0.07, y + 0.022], [0.07, y + 0.03]], 16)
				else:
					_turn(st, [[r - 0.035, y - 0.026, 1.0], [r, y, 1.0], [r - 0.035, y + 0.026, 1.0]], 14)
			_turn(st, _ball(0.21, 1.42, 0.0, 9), 14)
			_turn(st, [[0.205, 1.385, 0.0], [0.250, 1.400, 0.0], [0.250, 1.440, 0.0], [0.205, 1.455, 0.0]], 16)
			_turn(st, [[0.252, 1.410, 4.0], [0.256, 1.420, 4.0], [0.252, 1.430, 4.0]], 16)
			_spike(st, Vector3(0, 1.60, 0), Vector3(0, 0.22, 0), 0.030, 0.0)
		"magnet":                             # hangs with its two ends down
			var pts := [[Vector2(-0.36, -0.42), 0.12, 0.0], [Vector2(-0.36, -0.20), 0.12, 0.0], [Vector2(-0.36, 0.0), 0.12, 1.0]]
			for i in range(1, 9):
				pts.append([Vector2(-cos(PI * i / 8.0), sin(PI * i / 8.0)) * 0.36, 0.12, 1.0])
			pts.append([Vector2(0.36, -0.20), 0.12, 1.0])
			pts.append([Vector2(0.36, -0.42), 0.12, 0.0])
			_bend(st, pts)
			for x: float in [-0.36, 0.36]:             # bands, and wire wound round its arms
				for i in 5:
					_box(st, Vector3(x, -0.17 + i * 0.045, 0), Vector3(0.275, 0.026, 0.275), 0.5 if i % 2 else 4.0)
				_box(st, Vector3(x, -0.425, 0), Vector3(0.19, 0.03, 0.19), 4.0)
			_box(st, Vector3(0, 0.385, 0), Vector3(0.16, 0.20, 0.30), 0.0)
			_turn(st, [[0.0, 0.0, 0.5], [0.05, 0.0, 0.5], [0.05, 0.16, 0.5], [0.0, 0.18, 0.5]], 8, Transform3D(Basis(), Vector3(0, 0.46, 0)))
		"bullet":                             # its nose at 0
			_turn(st, [[0.0, 0.0], [0.026, 0.02], [0.052, 0.08], [0.074, 0.17], [0.085, 0.28], [0.085, 0.36], [0.076, 0.365], [0.076, 0.385], [0.085, 0.39], [0.085, 0.46], [0.10, 0.47, 1.0], [0.10, 0.86, 1.0], [0.078, 0.875, 0.5], [0.078, 0.895, 0.5], [0.108, 0.905, 1.0], [0.108, 0.95, 1.0], [0.045, 0.95, 1.0], [0.040, 0.935, 0.0], [0.0, 0.935, 0.0]], 12)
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
			_box(st, Vector3(0, 0.03, 0), Vector3(0.96, 0.06, 0.70), 4.0)
			_box(st, Vector3(0, 0.085, 0), Vector3(1.02, 0.05, 0.76), 1.0)
			_box(st, Vector3(0, 0.19, 0), Vector3(1.06, 0.14, 0.80), 0.0)
			_box(st, Vector3(0, 0.275, 0), Vector3(0.94, 0.03, 0.68), 0.5)
			for x: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					_turn(st, [[0.055, 0.0], [0.055, 0.03], [0.0, 0.045]], 8, Transform3D(Basis(), Vector3(0.42 * x, 0.262, 0.29 * z)))
			_turn(st, [[0.27, 0.28, 0.0], [0.27, 0.31, 0.0], [0.17, 0.34, 1.0], [0.10, 0.40, 0.0], [0.085, 0.47, 0.5], [0.095, 0.55, 0.5], [0.11, 0.57, 0.0], [0.11, 0.60, 0.0], [0.13, 0.62, 0.5], [0.205, 0.72, 0.5], [0.215, 0.80, 0.5], [0.19, 0.88, 0.5], [0.10, 0.945, 0.0], [0.0, 0.96, 0.0]], 16)
		"plate":                              # a small shield, its front to +z
			var rim := [Vector3(-0.34, 0.42, -0.10), Vector3(0, 0.50, 0.0), Vector3(0.34, 0.42, -0.10), Vector3(0.32, -0.05, -0.10), Vector3(0, -0.55, 0.0), Vector3(-0.32, -0.05, -0.10)]
			for i in 6:
				var a: Vector3 = rim[i]
				var b: Vector3 = rim[(i + 1) % 6]
				var mid := Vector3(0, 0.05, 0.10)
				_quad(st, a, b, b.lerp(mid, 0.20), a.lerp(mid, 0.20), 0.0)
				_quad(st, a.lerp(mid, 0.20), b.lerp(mid, 0.20), b.lerp(mid, 0.27) - Vector3(0, 0, 0.02), a.lerp(mid, 0.27) - Vector3(0, 0, 0.02), 4.0)
				_tri(st, a.lerp(mid, 0.27), b.lerp(mid, 0.27), mid, 1.0)
				_turn(st, _ball(0.028, 0.0, 0.0, 4), 6, Transform3D(Basis(), a.lerp(mid, 0.10) + Vector3(0, 0, 0.012)))
			_box(st, Vector3(0, 0.05, 0.11), Vector3(0.09, 0.34, 0.05), 0.0)
			_box(st, Vector3(0, 0.05, 0.11), Vector3(0.34, 0.09, 0.05), 0.0)
		"gun":                                # six barrels in a drum, the muzzle at 1, y forward and z up
			for i in 6:
				var a := i * TAU / 6.0
				_turn(st, [[0.0, 0.20], [0.040, 0.20], [0.040, 0.90], [0.050, 0.91], [0.050, 1.0], [0.028, 1.0, 0.5], [0.0, 0.95, 0.5]], 8, Transform3D(Basis(), Vector3(cos(a) * 0.118, 0, sin(a) * 0.118)))
			_turn(st, [[0.0, 0.20, 0.5], [0.055, 0.20, 0.5], [0.055, 0.86, 0.5], [0.0, 0.90, 0.5]], 8)
			for y: float in [0.34, 0.60, 0.84]:
				_turn(st, [[0.0, y, 1.0], [0.185, y, 1.0], [0.200, y + 0.012, 1.0], [0.200, y + 0.042, 1.0], [0.185, y + 0.054, 1.0], [0.0, y + 0.054, 1.0]], 16)
			_turn(st, [[0.0, -0.20, 0.5], [0.13, -0.20, 0.5], [0.19, -0.15, 0.0], [0.19, 0.14, 0.0], [0.22, 0.15, 1.0], [0.22, 0.20, 1.0], [0.15, 0.24, 0.0], [0.0, 0.24, 0.0]], 14)
			for i in 5:                               # cooling fins
				_box(st, Vector3(0, -0.11 + i * 0.052, 0), Vector3(0.44, 0.016, 0.40), 0.0)
			_box(st, Vector3(0, 0.06, 0.235), Vector3(0.05, 0.34, 0.05), 0.5)                     # rail and sight
			_box(st, Vector3(0, 0.20, 0.275), Vector3(0.022, 0.03, 0.08), 0.0)
			_box(st, Vector3(0, -0.06, 0.275), Vector3(0.075, 0.03, 0.08), 0.0)
			_turn(st, [[0.0, -0.13, 0.5], [0.15, -0.13, 0.5], [0.17, -0.10, 0.0], [0.17, 0.10, 0.0], [0.15, 0.13, 0.5], [0.0, 0.13, 0.5]], 14, Transform3D(Basis(Vector3.BACK, 0.0), Vector3(0.33, 0.0, -0.10)))
			_turn(st, [[0.0, 0.131, 1.0], [0.07, 0.131, 1.0], [0.0, 0.16, 1.0]], 8, Transform3D(Basis(), Vector3(0.33, 0.0, -0.10)))
			for i in 7:                               # the belt that runs from the box into it
				var a := i / 6.0
				_turn(st, [[0.0, 0.0], [0.020, 0.04], [0.022, 0.09, 1.0], [0.022, 0.17, 1.0], [0.0, 0.17, 1.0]], 6, Transform3D(Basis(), Vector3(lerpf(0.33, 0.12, a), -0.07, 0.09 + 0.13 * sin(a * PI))))
		"bomb":                               # its nose at 0
			_turn(st, [[0.0, 0.0, 0.5], [0.035, 0.0, 0.5], [0.040, 0.035, 0.0], [0.085, 0.045, 0.0], [0.135, 0.09, 1.0], [0.180, 0.16, 1.0], [0.186, 0.17, 0.0], [0.215, 0.25], [0.230, 0.36], [0.238, 0.365, 0.5], [0.238, 0.385, 0.5], [0.230, 0.39, 1.0], [0.230, 0.44, 1.0], [0.226, 0.445, 0.0], [0.205, 0.58], [0.150, 0.72], [0.105, 0.81], [0.070, 0.87, 0.5], [0.070, 0.95, 0.5], [0.0, 0.95, 4.0]], 16)
			for i in 4:                               # fins in a box, and straps to hang it by
				var a := i * TAU / 4.0 + PI / 4
				var out := Vector3(cos(a), 0, sin(a))
				var side := Vector3(-sin(a), 0, cos(a)) * 0.012
				for q: float in [-1.0, 1.0]:
					_quad(st, out * 0.15 + Vector3(0, 0.70, 0) + side * q, out * 0.27 + Vector3(0, 0.84, 0) + side * q, out * 0.27 + Vector3(0, 0.98, 0) + side * q, out * 0.06 + Vector3(0, 0.94, 0) + side * q, 0.0)
				var next := Vector3(cos(a + PI / 2), 0, sin(a + PI / 2))
				_quad(st, out * 0.265 + Vector3(0, 0.87, 0), next * 0.265 + Vector3(0, 0.87, 0), next * 0.265 + Vector3(0, 0.96, 0), out * 0.265 + Vector3(0, 0.96, 0), 1.0)
				_box(st, Vector3(cos(a), 0, sin(a)) * 0.232 + Vector3(0, 0.30, 0), Vector3(0.035, 0.05, 0.035), 0.0)
		"plane":                              # one metre from nose to tail, y forward, x along its wings, z up
			_hull(st, [[0.64, 0.004, 0.004, -0.004], [0.60, 0.030, 0.022, -0.030], [0.52, 0.058, 0.044, -0.060], [0.40, 0.080, 0.064, -0.078], [0.24, 0.092, 0.082, -0.084], [0.04, 0.094, 0.086, -0.084], [-0.16, 0.088, 0.076, -0.076], [-0.34, 0.066, 0.058, -0.050], [-0.48, 0.040, 0.044, -0.020], [-0.56, 0.018, 0.030, 0.004]], 20, 5.0)
			_hull(st, [[0.47, 0.004, 0.056, 0.050], [0.43, 0.030, 0.088, 0.040], [0.36, 0.043, 0.112, 0.050], [0.27, 0.042, 0.118, 0.060], [0.16, 0.026, 0.104, 0.066], [0.08, 0.004, 0.086, 0.076]], 12, 4.0)      # the glass, lit from inside
			for y: float in [0.42, 0.35, 0.27, 0.18]:                     # and its frame
				var w := 0.048 - absf(y - 0.32) * 0.13
				_tube(st, _arc(Vector3(-w, y, 0.055), Vector3(0, y, 0.182 - absf(y - 0.32) * 0.20), Vector3(w, y, 0.055), 8), _thin(0.0045, 0.0045, 8), 4, 0.5)
			_tube(st, [Vector3(0, 0.46, 0.070), Vector3(0, 0.36, 0.115), Vector3(0, 0.27, 0.121), Vector3(0, 0.10, 0.090)], [0.004, 0.005, 0.005, 0.004], 4, 0.5)
			for i in 8:                               # a hump of plates along its back
				_box(st, Vector3(0, 0.05 - i * 0.052, 0.088 - i * 0.004), Vector3(0.034, 0.040, 0.020), 0.5 if i % 2 else 0.0)
			for s: float in [-1.0, 1.0]:
				_foil(st, Vector3(0.080 * s, 0.26, 0.0), Vector3(0.080 * s, -0.14, 0.0), Vector3(0.62 * s, -0.10, 0.045), Vector3(0.62 * s, -0.24, 0.045), 0.026, 0.008, 5.0)
				_foil(st, Vector3(0.620 * s, -0.10, 0.045), Vector3(0.620 * s, -0.24, 0.045), Vector3(0.68 * s, -0.20, 0.15), Vector3(0.68 * s, -0.29, 0.15), 0.008, 0.003, 1.0)      # bent tips
				_foil(st, Vector3(0.060 * s, 0.42, 0.012), Vector3(0.080 * s, 0.24, 0.006), Vector3(0.20 * s, 0.27, 0.012), Vector3(0.20 * s, 0.21, 0.012), 0.010, 0.004, 1.0)      # small wings in front
				for e: Array in [[0.40, 0.020, 0.115], [0.47, 0.020, 0.105], [0.54, 0.018, 0.095]]:      # three stripes on each wing
					var x: float = e[0]
					var f := lerpf(0.26, -0.10, (x - 0.08) / 0.54)
					var b := lerpf(-0.14, -0.24, (x - 0.08) / 0.54)
					var m := lerpf(f, b, 0.35)
					var z := 0.045 * (x - 0.08) / 0.54 + lerpf(0.026, 0.008, (x - 0.08) / 0.54) + 0.010
					_quad(st, Vector3(x * s, f, z - 0.018), Vector3((x + e[1]) * s, f - 0.015, z - 0.018), Vector3((x + e[1]) * s, m, z), Vector3(x * s, m, z), 1.0)
					_quad(st, Vector3(x * s, m, z), Vector3((x + e[1]) * s, m, z), Vector3((x + e[1]) * s, b, z - 0.022), Vector3(x * s, b, z - 0.022), 1.0)
				_foil(st, Vector3(0.050 * s, -0.36, 0.010), Vector3(0.030 * s, -0.54, 0.010), Vector3(0.27 * s, -0.52, 0.030), Vector3(0.27 * s, -0.61, 0.030), 0.012, 0.004, 5.0)
				_foil(st, Vector3(0.050 * s, -0.28, 0.030), Vector3(0.040 * s, -0.52, 0.030), Vector3(0.135 * s, -0.52, 0.27), Vector3(0.135 * s, -0.62, 0.27), 0.012, 0.004, 5.0, Vector3(1, 0, 0))
				_foil(st, Vector3(0.112 * s, -0.43, 0.18), Vector3(0.112 * s, -0.585, 0.18), Vector3(0.137 * s, -0.52, 0.275), Vector3(0.137 * s, -0.625, 0.275), 0.014, 0.008, 1.0, Vector3(1, 0, 0))
				for x: float in [0.225, 0.36]:         # four engines: a mouth with blades, a ribbed body, a burning end
					var y := 0.02 - (x - 0.225) * 0.75
					var hold := Transform3D(Basis(), Vector3(x * s, y, -0.028 + (x - 0.225) * 0.08))
					_turn(st, [[0.0, 0.19, 0.5], [0.020, 0.17, 0.0], [0.040, 0.165, 0.5], [0.044, 0.205, 1.0], [0.054, 0.200, 1.0], [0.058, 0.16, 5.0], [0.060, 0.02, 5.0], [0.062, 0.01, 0.5], [0.060, -0.01, 5.0], [0.054, -0.10, 5.0], [0.048, -0.11, 0.5], [0.050, -0.13, 0.0], [0.040, -0.165, 0.0], [0.032, -0.150, 4.0], [0.0, -0.13, 4.0]], 14, hold)
					for i in 8:
						var a := i * TAU / 8.0
						_quad(st, hold * Vector3(0, 0.185, 0), hold * Vector3(cos(a) * 0.041, 0.172, sin(a) * 0.041), hold * Vector3(cos(a + 0.35) * 0.041, 0.182, sin(a + 0.35) * 0.041), hold * Vector3(0, 0.19, 0), 0.0)
				for i in 2:                            # rockets under the wing
					var c := Vector3((0.45 + i * 0.09) * s, -0.02 - i * 0.05, -0.005 + i * 0.008)
					_turn(st, [[0.0, 0.13, 1.0], [0.012, 0.09, 1.0], [0.014, 0.08, 0.0], [0.014, -0.10, 0.0], [0.0, -0.11, 4.0]], 8, Transform3D(Basis(), c))
				_turn(st, _ball(0.020, 0.0, 4.0, 5), 8, Transform3D(Basis(), Vector3(0.052 * s, 0.500, 0.016)))      # an angry eye
				_tube(st, [Vector3(0.038 * s, 0.560, 0.022), Vector3(0.064 * s, 0.475, 0.052)], [0.007, 0.010], 5, 0.5)
				_quad(st, Vector3(0.042 * s, 0.585, -0.006), Vector3(0.082 * s, 0.400, 0.004), Vector3(0.078 * s, 0.400, -0.054), Vector3(0.040 * s, 0.570, -0.034), 0.5)      # and a mouth
				for i in 7:                            # full of teeth
					var k := i / 7.0
					var up := Vector3(lerpf(0.045, 0.086, k) * s, lerpf(0.580, 0.410, k), lerpf(-0.006, 0.004, k))
					var low := Vector3(lerpf(0.043, 0.082, k) * s, lerpf(0.566, 0.410, k), lerpf(-0.034, -0.054, k))
					var on := Vector3(0.0055 * s, -0.022, 0)
					_tri(st, up, up + on, (up + on * 0.5).lerp(low, 0.55) + Vector3(0.002 * s, 0, 0), 3.0)
					_tri(st, low, low + on, (low + on * 0.5).lerp(up, 0.45) + Vector3(0.002 * s, 0, 0), 3.0)
				_turn(st, _ball(0.013, 0.0, 4.0, 4), 6, Transform3D(Basis(), Vector3(0.68 * s, -0.24, 0.155)))
			for i in 3:                               # the open bay
				_box(st, Vector3(0, 0.10 - i * 0.10, -0.084), Vector3(0.090, 0.075, 0.012), 0.5)
		"pod":                                # what the mech comes down in, stands at 0
			_turn(st, [[0.0, 0.0, 0.5], [0.20, 0.0, 0.5], [0.30, 0.10, 0.5], [0.44, 0.22, 0.0], [0.46, 0.24, 5.0], [0.48, 0.40, 5.0], [0.505, 0.41, 0.0], [0.505, 0.44, 0.0], [0.49, 0.45, 4.0], [0.49, 0.49, 4.0], [0.505, 0.50, 0.0], [0.505, 0.53, 0.0], [0.45, 0.54, 5.0], [0.41, 0.86, 5.0], [0.42, 0.87, 1.0], [0.42, 0.92, 1.0], [0.38, 0.93, 5.0], [0.29, 1.06, 5.0], [0.16, 1.13, 0.0], [0.15, 1.18, 0.5], [0.0, 1.20, 0.5]], 16)
			for i in 4:
				var a := i * TAU / 4.0 + PI / 4
				var out := Vector3(cos(a), 0, sin(a))
				var side := Vector3(-sin(a), 0, cos(a)) * 0.022
				for q: float in [-1.0, 1.0]:
					_quad(st, out * 0.42 + Vector3(0, 0.72, 0) + side * q, out * 0.80 + Vector3(0, 0.14, 0) + side * q, out * 0.72 + Vector3(0, -0.14, 0) + side * q, out * 0.42 + Vector3(0, 0.18, 0) + side * q, 5.0)
				_quad(st, out * 0.42 + Vector3(0, 0.72, 0) - side, out * 0.42 + Vector3(0, 0.72, 0) + side, out * 0.80 + Vector3(0, 0.14, 0) + side, out * 0.80 + Vector3(0, 0.14, 0) - side, 1.0)
				_turn(st, [[0.0, -0.05, 4.0], [0.055, -0.07, 4.0], [0.075, -0.09, 0.5], [0.050, 0.05, 0.0], [0.0, 0.07, 0.0]], 10, Transform3D(Basis(), out * 0.30 + Vector3(0, 0.02, 0)))      # jets
				var b := i * TAU / 4.0
				var door := Vector3(cos(b), 0, sin(b))
				_box(st, door * 0.425 + Vector3(0, 0.70, 0), Vector3(0.13, 0.20, 0.13), 0.5)
				_box(st, door * 0.470 + Vector3(0, 0.74, 0), Vector3(0.075, 0.035, 0.075), 4.0)
				_tube(st, _arc(door * 0.30 + Vector3(0, 1.04, 0), door * 0.58 + Vector3(0, 0.98, 0), door * 0.50 + Vector3(0, 0.52, 0), 5), _thin(0.018, 0.018, 5), 5, 0.5)
		"cross":                              # its middle at 0: a plated cross with light set into it, and points at its ends
			for flip: Basis in [Basis(), Basis(Vector3.BACK, PI / 2)]:
				var hold := Transform3D(flip, Vector3.ZERO)
				for q: float in [-1.0, 1.0]:
					var pts := [Vector3(-0.13, 0.0, 0.08), Vector3(0.13, 0.0, 0.08), Vector3(0.15, 0.36, 0.08), Vector3(0.19, 0.46, 0.06), Vector3(0.0, 0.56, 0.03), Vector3(-0.19, 0.46, 0.06), Vector3(-0.15, 0.36, 0.08)]
					for z: float in [-1.0, 1.0]:
						for i in range(1, 6):
							_tri(st, hold * (pts[0] * Vector3(1, q, z)), hold * (pts[i] * Vector3(1, q, z)), hold * (pts[i + 1] * Vector3(1, q, z)), 0.0)
					for i in 7:
						var a: Vector3 = pts[i] * Vector3(1, q, 1)
						var b: Vector3 = pts[(i + 1) % 7] * Vector3(1, q, 1)
						_quad(st, hold * a, hold * b, hold * (b * Vector3(1, 1, -1)), hold * (a * Vector3(1, 1, -1)), 0.0)
					_box(st, hold * Vector3(0, 0.22 * q, 0), (flip * Vector3(0.10, 0.40, 0.20)).abs(), 1.0)
					_box(st, hold * Vector3(0, 0.22 * q, 0), (flip * Vector3(0.035, 0.36, 0.225)).abs(), 4.0)
			_turn(st, [[0.0, -0.13, 1.0], [0.10, -0.13, 1.0], [0.13, -0.10, 0.0], [0.13, 0.10, 0.0], [0.10, 0.13, 1.0], [0.0, 0.13, 1.0]], 12, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
		"crescent":                           # a blade that flies along y, two metres wide
			var pts := []
			for i in 13:
				var a := lerpf(-1.35, 1.35, i / 12.0)
				pts.append([Vector2(sin(a), cos(a) - 0.75), 0.012 + 0.15 * pow(cos(a * 1.12), 2.0), 0.0])
			_bend(st, pts)
		"head":                               # the dragon's upper head, y forward, z up. The jaw hangs at (0, -0.05, -0.14)
			_hull(st, [[-0.70, 0.26, 0.26, -0.24], [-0.45, 0.36, 0.36, -0.26], [-0.18, 0.44, 0.44, -0.20], [0.04, 0.45, 0.45, -0.14], [0.22, 0.38, 0.38, -0.10], [0.42, 0.27, 0.25, -0.09], [0.66, 0.215, 0.19, -0.09], [0.90, 0.205, 0.175, -0.09], [1.08, 0.185, 0.185, -0.09], [1.20, 0.120, 0.130, -0.07], [1.25, 0.02, 0.03, 0.0]], 18, 6.0, 0.86)
			_hull(st, [[1.18, 0.12, -0.08, -0.12], [0.90, 0.17, -0.08, -0.13], [0.40, 0.20, -0.08, -0.14], [0.05, 0.24, -0.08, -0.16]], 8, 4.0)      # its throat burns
			for i in 6:                               # a ridge down its nose
				_spike(st, Vector3(0, 1.02 - i * 0.17, 0.17 + i * 0.035), Vector3(0, -0.12, 0.08 + i * 0.022), 0.042, 3.0)
			for s: float in [-1.0, 1.0]:
				_tube(st, _arc(Vector3(0.17 * s, 0.60, 0.17), Vector3(0.33 * s, 0.40, 0.40), Vector3(0.50 * s, -0.10, 0.46), 6), [0.030, 0.050, 0.064, 0.070, 0.064, 0.048, 0.010], 7, 6.0)      # brows
				_turn(st, _ball(0.082, 0.0, 4.0, 6), 10, Transform3D(Basis.from_scale(Vector3(0.7, 1.2, 0.8)), Vector3(0.325 * s, 0.24, 0.205)))
				_box(st, Vector3(0.384 * s, 0.24, 0.205), Vector3(0.014, 0.030, 0.12), 0.5)
				_turn(st, _ball(0.038, 0.0, 0.5, 4), 8, Transform3D(Basis.from_scale(Vector3(1, 1.4, 1)), Vector3(0.115 * s, 1.12, 0.135)))
				_tube(st, _arc(Vector3(0.21 * s, -0.10, 0.36), Vector3(0.52 * s, -0.95, 1.02), Vector3(0.30 * s, -1.75, 0.80), 10), [0.125, 0.120, 0.112, 0.102, 0.092, 0.080, 0.068, 0.054, 0.040, 0.024, 0.003], 8, 3.0, 0.13)      # great horns
				_tube(st, _arc(Vector3(0.36 * s, -0.16, 0.22), Vector3(0.78 * s, -0.55, 0.34), Vector3(0.74 * s, -1.10, 0.18), 7), [0.080, 0.076, 0.068, 0.058, 0.046, 0.032, 0.018, 0.002], 7, 3.0, 0.12)
				_tube(st, _arc(Vector3(0.14 * s, 1.10, 0.02), Vector3(0.60 * s, 1.25, 0.10), Vector3(0.95 * s, 0.35, 0.36), 8), _thin(0.022, 0.003, 8), 5, 1.0)      # a whisker
				var frill := []
				for i in 5:                            # a frill behind the cheeks
					var a := -0.75 + i * 0.36
					frill.append(Vector3(0.36 * s, -0.24, 0.02) + Vector3(cos(a) * 0.72 * s, -0.52 - 0.10 * (i % 2), sin(a) * 0.72))
					_tube(st, [Vector3(0.36 * s, -0.24, 0.02), Vector3(0.36 * s, -0.24, 0.02).lerp(frill[i], 0.55) + Vector3(0, 0.05, 0), frill[i]], [0.040, 0.028, 0.002], 5, 3.0)
				for i in 4:
					_web(st, Vector3(0.36 * s, -0.24, 0.02), frill[i], frill[i + 1], 0.30, 0.0)
				for i in 8:                            # teeth, the front ones long
					var k := i / 7.0
					_spike(st, Vector3(lerpf(0.10, 0.27, pow(k, 0.7)) * s, 1.16 - k * 0.80, -0.07), Vector3(0.012 * s, 0.03, -0.25 if i == 1 else -0.13 + 0.035 * (i % 2)), 0.028, 3.0, 5)
		"jaw":                                # hangs at 0, its tip about 1.15 in front
			_hull(st, [[-0.16, 0.10, 0.02, -0.10], [0.00, 0.27, 0.05, -0.17], [0.25, 0.25, 0.02, -0.17], [0.55, 0.185, 0.0, -0.145], [0.85, 0.150, 0.0, -0.125], [1.05, 0.115, 0.015, -0.10], [1.15, 0.02, 0.01, -0.03]], 14, 6.0, 0.86)
			_hull(st, [[0.05, 0.18, 0.062, 0.03], [0.50, 0.13, 0.030, 0.0], [0.95, 0.09, 0.025, 0.0]], 8, 4.0)
			for s: float in [-1.0, 1.0]:
				for i in 7:
					var k := i / 6.0
					_spike(st, Vector3(lerpf(0.085, 0.20, k) * s, 1.04 - k * 0.66, 0.0), Vector3(0.01 * s, 0.02, 0.20 if i == 0 else 0.12 - 0.03 * (i % 2)), 0.024, 3.0, 5)
				for i in 3:                            # a beard of horn
					_spike(st, Vector3((0.05 + i * 0.06) * s, 0.85 - i * 0.26, -0.11 - i * 0.01), Vector3(0.05 * s, -0.24 - i * 0.05, -0.18), 0.036, 3.0, 5)
		"rib":                                # one piece of its back: a collar of scales that lies over the one behind it. One wide, one long
			_hull(st, [[0.62, 0.40, 0.36, -0.36], [0.30, 0.485, 0.44, -0.42], [-0.05, 0.520, 0.47, -0.44], [-0.34, 0.500, 0.45, -0.42], [-0.62, 0.400, 0.37, -0.36]], 18, 6.0)
			for i in 5:                               # big plates over the spine that stand off
				var a := (i - 2) * 0.52
				var out := Vector3(sin(a), 0, cos(a))
				var side := Vector3(cos(a), 0, -sin(a)) * 0.115
				var root := out * 0.44 + Vector3(0, 0.28, 0)
				_tri(st, root - side, root + side, out * 0.60 + Vector3(0, -0.48, 0), 6.0)
				_tri(st, root - side, out * 0.60 + Vector3(0, -0.48, 0), out * 0.44 + Vector3(0, -0.30, 0), 3.0)
				_tri(st, root + side, out * 0.60 + Vector3(0, -0.48, 0), out * 0.44 + Vector3(0, -0.30, 0), 3.0)
			_tube(st, _arc(Vector3(0, 0.22, 0.40), Vector3(0, 0.05, 0.95), Vector3(0, -0.72, 1.16), 6), [0.115, 0.100, 0.084, 0.066, 0.046, 0.024, 0.001], 6, 3.0)
			for s: float in [-1.0, 1.0]:
				_tube(st, _arc(Vector3(0.44 * s, 0.10, 0.10), Vector3(0.78 * s, 0.0, 0.10), Vector3(0.84 * s, -0.55, 0.0), 4), [0.068, 0.056, 0.042, 0.024, 0.001], 5, 3.0)
		"wing":                               # from the shoulder (0) out along +x to the wrist (1.9, 0.55, 0): bones and the skin behind them
			var wrist := Vector3(1.9, 0.55, 0.0)
			var elbow := Vector3(0.95, 0.05, 0.10)
			_tube(st, _arc(Vector3(-0.15, 0.0, 0.0), Vector3(0.45, 0.20, 0.06), elbow, 5), [0.20, 0.19, 0.16, 0.13, 0.11, 0.12], 9, 6.0)
			_tube(st, _arc(elbow, Vector3(1.40, 0.16, 0.10), wrist, 5), [0.12, 0.115, 0.10, 0.085, 0.080, 0.095], 9, 6.0)
			_spike(st, elbow, Vector3(-0.10, -0.42, 0.10), 0.07, 3.0)
			_spike(st, wrist, Vector3(0.16, 0.44, 0.12), 0.07, 3.0)
			var ends := [wrist + Vector3(0.12, -2.35, -0.06), Vector3(1.05, -1.75, -0.08), Vector3(0.10, -1.65, -0.02)]
			_web(st, elbow, wrist, ends[0], 0.05, 0.10)
			_web(st, elbow, ends[0], ends[1], 0.20, 0.14)
			_web(st, elbow, ends[1], ends[2], 0.20, 0.14)
			_web(st, elbow, ends[2], Vector3(0.0, 0.0, 0.0), 0.10, 0.05)
			_tube(st, [elbow, elbow.lerp(ends[1], 0.5) + Vector3(0, 0, 0.04), ends[1]], [0.050, 0.032, 0.003], 6, 3.0)
		"wingtip":                            # from the wrist (0): the four long fingers
			var tips := [Vector3(2.55, 0.10, 0.10), Vector3(2.30, -1.10, 0.0), Vector3(1.30, -2.05, -0.06), Vector3(0.12, -2.35, -0.06)]
			for i in 4:
				var far: Vector3 = tips[i]
				_tube(st, _arc(Vector3.ZERO, far * 0.5 + Vector3(0.16, 0.24, 0.08) * (1.0 - i * 0.2), far * 1.07, 8), [0.080, 0.064, 0.060, 0.050, 0.046, 0.036, 0.028, 0.016, 0.001], 6, 3.0, 0.06)
			for i in 3:
				_web(st, Vector3.ZERO, tips[i], tips[i + 1], 0.24, 0.16)
			_spike(st, Vector3.ZERO, Vector3(0.30, 0.34, 0.16), 0.055, 3.0)
		"leg":                                # held under the body, back along -y, from the hip (0)
			_tube(st, _arc(Vector3(0, 0.10, 0.05), Vector3(0.10, -0.05, -0.35), Vector3(0.12, -0.55, -0.40), 5), [0.17, 0.20, 0.19, 0.15, 0.11, 0.085], 9, 6.0)
			_tube(st, _arc(Vector3(0.12, -0.55, -0.40), Vector3(0.12, -0.75, -0.42), Vector3(0.12, -0.92, -0.72), 4), [0.085, 0.080, 0.068, 0.062, 0.075], 8, 6.0)
			_spike(st, Vector3(0.12, -0.55, -0.40), Vector3(0.0, -0.26, 0.12), 0.05, 3.0)
			for i in 4:
				var a := (i - 1) * 0.55 if i < 3 else PI
				var toe := Vector3(0.12 + sin(a) * 0.17, -0.92 + cos(a) * 0.17, -0.80)
				_tube(st, [Vector3(0.12, -0.92, -0.72), toe], [0.058, 0.044], 6, 6.0)
				_tube(st, _arc(toe, toe + Vector3(sin(a) * 0.17, cos(a) * 0.17, 0.02), toe + Vector3(sin(a) * 0.20, cos(a) * 0.20, -0.20), 4), [0.044, 0.037, 0.028, 0.016, 0.001], 6, 3.0)
		"fluke":                              # the end of its tail, back along -y from 0
			var fan := []
			for i in 7:
				var a := (i - 3) * 0.36
				fan.append(Vector3(sin(a) * 0.95, -cos(a) * (1.25 - 0.10 * absf(i - 3)), 0.0))
				_tube(st, [Vector3.ZERO, fan[i] * 0.55 + Vector3(0, 0, 0.05), fan[i] * 1.12], [0.055, 0.036, 0.001], 5, 3.0)
			for i in 6:
				_web(st, Vector3.ZERO, fan[i], fan[i + 1], 0.26, 0.04)
		_:                                    # ball
			_turn(st, _ball(0.5, 0.0, 0.0, 7), 12)
