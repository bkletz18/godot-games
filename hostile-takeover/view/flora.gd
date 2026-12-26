extends RefCounted
## What grows and lies on the land as true 3D: trees, thorns, rocks, ore, grass, and the graves and bones along the cliffs. It took the place of the flat pictures.
## Every shape is worked out once a run from its name and number (`mesh(id)`), in metres, standing on y = 0, and drawn many times over by a MultiMesh with flora.gdshader.
## COLOR.rgb = its colour, COLOR.a = how much it is polished metal (0 dull .. 1 chrome), UV.x = how much it shines by itself, UV.y = how open the spot is, 0..1.
## SHAPES says how many different ones there are of each. TALL is how much things are stretched upwards, because the camera looks down on them (people are stretched too).

const TALL := 1.32
const SHAPES := {"tree_0": 3, "tree_1": 2, "tree_2": 2, "rock_0": 3, "rock_1": 2, "rock_2": 2, "deposit_iron_ore": 3, "deposit_coal": 3, "deposit_crystal": 3, "deposit_oil": 2, "grass": 3, "grave": 4, "bones": 3, "iron": 2}

const INK := Color(0.030, 0.028, 0.032, 0.35)
const BARK := Color(0.082, 0.058, 0.046, 0.34)
const STEEL := Color(0.42, 0.43, 0.46, 0.95)
const BONE := Color(0.62, 0.56, 0.46, 0.10)
const BLOOD := Color(0.40, 0.012, 0.020, 0.45)
const GOLD := Color(0.42, 0.27, 0.09, 0.90)
const STONE := Color(0.135, 0.133, 0.138, 0.22)
const LAND := Color(0.24, 0.07, 0.46, 0.30)      # the Land's violet
const ICE := Color(0.50, 0.63, 0.74, 0.60)

static var _made := {}

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var t := PackedVector2Array()
var r := RandomNumberGenerator.new()
var rough := false                      # only what throws a shadow worth seeing: fewer sides, no thorns, no rubble


## How finely a thing is made. SHADE: only for its shadow. PLAIN: for the low setting. GOOD: medium and high. FULL: ultra
enum {SHADE, PLAIN, GOOD, FULL}
var bare := false                       # only the shadow
var fine_most := 2                      # stones are cut from a ball of 20 faces (0), 80 (1) or 320 (2)
var sides_most := 99


static func mesh(id: String, nr: int = 0, look := FULL) -> ArrayMesh:
	var key := "%s:%d:%d" % [id, nr, look]
	if not _made.has(key):
		var f := new()
		f.rough = look <= PLAIN
		f.bare = look == SHADE
		f.fine_most = [0, 1, 1, 2][look]
		f.sides_most = 7 if look == GOOD else 99
		f.r.seed = hash("%s:%d" % [id, nr]) + 11
		f.call("_" + id.get_slice("_", 0) if not id.begins_with("deposit_") else "_" + id.trim_prefix("deposit_"), int(id.right(1)) if id.right(1).is_valid_int() else 0, nr)
		_made[key] = f._done()
	return _made[key]


static func forget() -> void:
	_made.clear()


func _done() -> ArrayMesh:
	var high := 0.01
	for p in v:
		high = maxf(high, p.y)
	for i in v.size():
		v[i].y *= TALL
		n[i] = (n[i] / Vector3(1, TALL, 1)).normalized()
		t[i].y *= lerpf(0.35, 1.0, smoothstep(0.0, minf(0.5, high * 0.5) * TALL, v[i].y))      # darker towards the ground
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = t
	var st := SurfaceTool.new()
	st.create_from_arrays(a)
	st.index()
	return st.commit()


# ---------------------------------------------------------------- pieces

func _p(at: Vector3, nn: Vector3, col: Color, glow: float, open: float) -> void:
	v.append(at)
	n.append(nn)
	c.append(col)
	t.append(Vector2(glow, open))


## A flat face, turned away from `core`
func _face(a: Vector3, b: Vector3, d: Vector3, core: Vector3, col: Color, glow := 0.0, open := 1.0) -> void:
	var nn := (d - a).cross(b - a)
	if nn.length_squared() < 1e-12:
		return
	nn = nn.normalized()
	if nn.dot(a + b + d - core * 3.0) < 0.0:
		nn = -nn
		var s := b
		b = d
		d = s
	for q: Vector3 in [a, b, d]:
		_p(q, nn, col, glow, open)


func _side(d: Vector3) -> Vector3:
	return d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP).normalized()


## A bent round thing through all points, `rad` thick at each. ridge: how deep its bark is cut
func _tube(at: Array[Vector3], rad: Array[float], sides: int, col: Color, ridge := 0.0, glow := 0.0, turn := 0.0) -> void:
	if rough:
		sides = 4 if rad[0] > 0.08 else 3
		ridge = 0.0
	sides = mini(sides, sides_most)
	var rings: Array = []
	var across := Vector3.ZERO
	for i in at.size():
		var d := (at[mini(i + 1, at.size() - 1)] - at[maxi(i - 1, 0)]).normalized()
		across = _side(d) if across == Vector3.ZERO else (across - d * across.dot(d)).normalized()
		var up := d.cross(across)
		var ring: Array = []
		for s in sides:
			var a := TAU * s / sides + turn * i
			var k := 1.0 + ridge * (1.0 if s % 2 == 0 else -1.0) * (0.7 + 0.3 * sin(i * 1.7 + s))
			var o := across * cos(a) + up * sin(a)
			ring.append([at[i] + o * rad[i] * k, o, k])
		rings.append(ring)
	for i in at.size() - 1:
		for s in sides:
			var q := (s + 1) % sides
			for e: Array in [rings[i][s], rings[i + 1][s], rings[i + 1][q], rings[i][s], rings[i + 1][q], rings[i][q]]:
				var bright := col
				if ridge > 0.0 and e[2] > 1.0:       # the ridges catch the light
					bright = Color(col.r * 1.7, col.g * 1.7, col.b * 1.75, minf(1.0, col.a + 0.3))
				_p(e[0], e[1], bright, glow, clampf(e[2], 0.45, 1.0) if ridge > 0.0 else 1.0)


func _spike(at: Vector3, to: Vector3, rad: float, col: Color, sides := 4, glow := 0.0) -> void:
	if rough:
		return
	var d := (to - at).normalized()
	var x := _side(d) * rad
	var y := d.cross(x)
	for s in sides:
		var a := TAU * s / sides
		var b := TAU * (s + 1) / sides
		_face(at + x * cos(a) + y * sin(a), to, at + x * cos(b) + y * sin(b), at.lerp(to, 0.3), col, glow)


func _ball(at: Vector3, rad: Vector3, col: Color, glow := 0.0, rows := 4, cols := 7) -> void:
	if rough:
		return
	for i in rows:
		for j in cols:
			var q: Array[Vector3] = []
			for e: Vector2 in [Vector2(j, i), Vector2(j + 1, i), Vector2(j + 1, i + 1), Vector2(j, i + 1)]:
				var a := TAU * e.x / cols
				var b := PI * e.y / rows
				q.append(Vector3(sin(b) * cos(a), cos(b), sin(b) * sin(a)))
			for k: int in ([0, 1, 2, 0, 2, 3] if i > 0 else [0, 2, 3]):
				_p(at + q[k] * rad, (q[k] / rad).normalized(), col, glow, 0.55 + 0.45 * maxf(q[k].y, 0.0))


## A block with the given turn: corners in at the top by `lean`
func _block(at: Transform3D, size: Vector3, col: Color, lean := 0.0) -> void:
	var h := size * 0.5
	var q: Array[Vector3] = []
	for y in 2:
		for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			q.append(at * Vector3(e.x * h.x * (1.0 - lean * y), size.y * y, e.y * h.z * (1.0 - lean * y)))
	var core := at * Vector3(0, h.y, 0)
	for f: Array in [[4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]:
		_face(q[f[0]], q[f[1]], q[f[2]], core, col)
		_face(q[f[0]], q[f[2]], q[f[3]], core, col)


static var _round: Array = []             # [corners, triangles] of a ball of 320 or 80 even faces

static func _even(fine: int) -> Array:
	while _round.size() <= fine:
		if _round.is_empty():
			var g := (1.0 + sqrt(5.0)) * 0.5
			var p: Array[Vector3] = []
			for q: Array in [[-1, g, 0], [1, g, 0], [-1, -g, 0], [1, -g, 0], [0, -1, g], [0, 1, g], [0, -1, -g], [0, 1, -g], [g, 0, -1], [g, 0, 1], [-g, 0, -1], [-g, 0, 1]]:
				p.append(Vector3(q[0], q[1], q[2]).normalized())
			_round.append([p, [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]])
			continue
		var was: Array = _round[-1]
		var pts: Array[Vector3] = was[0].duplicate()
		var tris: Array = []
		var mid := {}
		var half := func(a: int, b: int) -> int:
			var key := Vector2i(mini(a, b), maxi(a, b))
			if not mid.has(key):
				mid[key] = pts.size()
				pts.append((pts[a] + pts[b]).normalized())
			return mid[key]
		for i in range(0, was[1].size(), 3):
			var a: int = was[1][i]
			var b: int = was[1][i + 1]
			var d: int = was[1][i + 2]
			var ab: int = half.call(a, b)
			var bd: int = half.call(b, d)
			var da: int = half.call(d, a)
			tris.append_array([a, ab, da, b, bd, ab, d, da, bd, ab, bd, da])
		_round.append([pts, tris])
	return _round[fine]


## A stone as if broken with a chisel: a ball with flat cuts, their edges chipped. The broad cuts stay flat, so edges are sharp and catch the light.
func _stone(at: Vector3, size: Vector3, col: Color, fine := 2, cuts := 11, veins := Color(0, 0, 0, 0)) -> void:
	var ball := _even(mini(fine, fine_most))
	var planes: Array[Vector4] = []
	for i in cuts:
		var d := Vector3(r.randf_range(-1, 1), r.randf_range(-0.35, 1.0), r.randf_range(-1, 1)).normalized()
		planes.append(Vector4(d.x, d.y, d.z, r.randf_range(0.52, 0.86)))
	var pts: Array[Vector3] = []
	var cut: PackedInt32Array = []
	var spin := Basis(Vector3.UP, r.randf() * TAU)
	for p: Vector3 in ball[0]:
		var q := p
		var which := -1
		for i in planes.size():
			var pl := planes[i]
			var over := q.x * pl.x + q.y * pl.y + q.z * pl.z - pl.w
			if over > 0.0:
				q -= Vector3(pl.x, pl.y, pl.z) * over
				which = i
		var chip := (fmod(absf(p.x * 91.7 + p.y * 37.3 + p.z * 53.9) * 17.0, 1.0) - 0.5) * 0.035
		q *= 1.0 + chip
		q.y = maxf(q.y, -0.35)
		pts.append(at + spin * (q * size))
		cut.append(which)
	var tris: Array = ball[1]
	for i in range(0, tris.size(), 3):
		var a: int = tris[i]
		var b: int = tris[i + 1]
		var d: int = tris[i + 2]
		var same := cut[a] == cut[b] and cut[b] == cut[d]
		var mine := col
		var glow := 0.0
		if not same:                             # a chipped edge, paler
			mine = Color(col.r * 1.55, col.g * 1.55, col.b * 1.58, minf(1.0, col.a + 0.25))
		if veins.a > 0.0 and (cut[a] + 3) % 3 == 0:
			mine = veins if same else veins.lightened(0.25)
		_face(pts[a], pts[b], pts[d], at, mine, glow, 0.75 if pts[a].y < at.y else 1.0)


## A crystal: six sides, a belt and a point
func _shard(at: Vector3, to: Vector3, rad: float, col: Color, glow: float) -> void:
	var d := (to - at).normalized()
	var x := _side(d).rotated(d, r.randf() * TAU)
	var y := d.cross(x)
	var neck := at.lerp(to, r.randf_range(0.68, 0.82))
	var w: Array[float] = []
	for s in 6:
		w.append(rad * r.randf_range(0.8, 1.15))
	for s in 6:
		var q := (s + 1) % 6
		var a := x * cos(TAU * s / 6.0) + y * sin(TAU * s / 6.0)
		var b := x * cos(TAU * q / 6.0) + y * sin(TAU * q / 6.0)
		var k := 0.55 + 0.45 * fmod(s * 0.618 + 0.2, 1.0)
		var mine := Color(col.r * k, col.g * k, col.b * k, col.a)
		var low := at + a * w[s] * 0.8
		var low2 := at + b * w[q] * 0.8
		var hi := neck + a * w[s]
		var hi2 := neck + b * w[q]
		_face(low, hi, hi2, at.lerp(to, 0.5), mine, glow * k)
		_face(low, hi2, low2, at.lerp(to, 0.5), mine, glow * k)
		_face(hi, to, hi2, at.lerp(to, 0.5), mine.lightened(0.12), glow * k * 1.3)


# ---------------------------------------------------------------- trees

## One limb, and the ones that grow out of it. Thorns all along, like the spikes on the heroes' shoulders.
func _limb(at: Vector3, dir: Vector3, long: float, rad: float, deep: int, col: Color, tips: Array) -> void:
	var count := 9 if deep == 0 else (7 if deep == 1 else 5)
	var line: Array[Vector3] = [at]
	var wide: Array[float] = [rad]
	var d := dir.normalized()
	var bend := Vector3(r.randf_range(-1, 1), r.randf_range(-0.2, 0.7), r.randf_range(-1, 1)) * (0.24 if deep == 0 else 0.36)
	for i in count:
		d = (d + bend * (0.8 if i % 3 else -0.9) + Vector3(r.randf_range(-1, 1), r.randf_range(-0.5, 0.8), r.randf_range(-1, 1)) * 0.17).normalized()
		line.append(line[-1] + d * long / count)
		wide.append(rad * lerpf(1.0, 0.34 if deep < 2 else 0.08, float(i + 1) / count) * r.randf_range(0.9, 1.12))
	_tube(line, wide, [10, 7, 5][mini(deep, 2)], col, 0.16 if deep < 2 else 0.0, 0.0, 0.12)
	for i in range(1, line.size()):
		if r.randf() < (0.5 if deep == 0 else 0.75):
			var out := Vector3(r.randf_range(-1, 1), r.randf_range(-0.1, 1.0), r.randf_range(-1, 1)).normalized()
			_spike(line[i], line[i] + out * (wide[i] + 0.09 + 0.10 * r.randf()), 0.018 + wide[i] * 0.12, STEEL if r.randf() < 0.45 else col, 3)
	if deep >= 2:
		tips.append(line[-1])
		return
	for i in (5 if deep == 0 else 4):
		var k := int(lerpf(count * 0.42, count, (i + 0.6) / (5.0 if deep == 0 else 4.0)))
		var out := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4 + r.randf_range(-0.5, 0.5) + at.x * 3.0)
		_limb(line[k], (out + d * 0.55 + Vector3(0, 0.42, 0)).normalized(), long * r.randf_range(0.46, 0.66), wide[k] * 0.80, deep + 1, col, tips)


func _roots(rad: float, many: int, col: Color) -> void:
	for i in many:
		var a := TAU * i / many + r.randf_range(-0.3, 0.3)
		var line: Array[Vector3] = []
		var wide: Array[float] = []
		var far := rad * r.randf_range(3.4, 6.0)
		for j in 7:
			var k := j / 6.0
			var b := a + sin(k * 5.0 + i) * 0.28
			line.append(Vector3(cos(b), 0, sin(b)) * lerpf(rad * 0.35, far, k) + Vector3(0, rad * 1.9 * pow(1.0 - k, 2.6) + 0.02 - 0.09 * k, 0))
			wide.append(rad * lerpf(0.52, 0.05, pow(k, 0.7)))
		_tube(line, wide, 6, col, 0.14)


func _rose(at: Vector3, up: Vector3, s: float) -> void:
	var x := _side(up)
	var y := up.cross(x)
	for ring in 3:
		var many: int = [3, 5, 6][ring]
		for i in many:
			var a := TAU * (i + ring * 0.4) / many
			var b := a + TAU / many * 1.05
			var out := lerpf(0.28, 1.0, ring / 2.0) * s
			var lift := lerpf(0.75, 0.16, ring / 2.0) * s
			var m := x * cos((a + b) * 0.5) + y * sin((a + b) * 0.5)
			var red := Color(BLOOD.r * (0.55 + 0.32 * ring), BLOOD.g, BLOOD.b, 0.3)
			_face(at, at + (x * cos(a) + y * sin(a)) * out + up * lift, at + m * out * 1.22 + up * (lift + 0.10 * s), at - up * s, red, 0.10)
			_face(at, at + m * out * 1.22 + up * (lift + 0.10 * s), at + (x * cos(b) + y * sin(b)) * out + up * lift, at - up * s, red * Color(0.8, 0.8, 0.8, 1), 0.10)


func _pearls(from: Vector3, to: Vector3, hang: float, many: int, s: float, col := BONE) -> void:
	for i in many:
		var k := (i + 0.5) / many
		_ball(from.lerp(to, k) - Vector3(0, sin(k * PI) * hang, 0), Vector3.ONE * s, col, 0.0, 3, 5)


func _tree(kind: int, nr: int) -> void:
	match kind:
		0:                                      # a dead thorn tree
			var tips: Array = []
			_roots(0.36, 8, BARK)
			_limb(Vector3(0, 0.05, 0), Vector3(0.45 - 0.45 * nr, 1, 0.1), 2.6 + 0.25 * nr, 0.33, 0, BARK, tips)
			if nr != 1:                         # strings of pearls that somebody left there
				for i in 2:
					var a: Vector3 = tips[(i * 5 + nr) % tips.size()]
					var b: Vector3 = tips[(i * 5 + nr + 3) % tips.size()]
					if a.distance_to(b) < 2.2:
						_pearls(a, b, 0.35, 13, 0.034)
			if nr == 1:
				for p: Vector3 in tips:
					if r.randf() < 0.35:
						_rose(p, Vector3(r.randf_range(-0.4, 0.4), 1, r.randf_range(-0.2, 0.6)).normalized(), 0.15)
		1:                                      # the Land's own: caps that glow from below
			_roots(0.24, 7, BARK)
			var line: Array[Vector3] = []
			var wide: Array[float] = []
			for i in 9:
				var k := i / 8.0
				line.append(Vector3(sin(k * 4.0 + nr) * 0.22, k * 2.75, cos(k * 3.1 + nr) * 0.16 - 0.1))
				wide.append(lerpf(0.27, 0.11, pow(k, 0.6)))
			_tube(line, wide, 10, BARK, 0.18, 0.0, 0.25)
			_cap(line[-1], 1.36, 0.42)
			for i in 4:
				var k := 3 + i
				var out := Vector3.RIGHT.rotated(Vector3.UP, i * 2.2 + nr) * r.randf_range(0.5, 0.85)
				var tip := line[k] + out + Vector3(0, 0.36, 0)
				_tube([line[k], line[k] + out * 0.6 + Vector3(0, 0.05, 0), tip] as Array[Vector3], [0.09, 0.065, 0.045] as Array[float], 6, BARK, 0.1)
				_cap(tip, r.randf_range(0.42, 0.72), 0.22)
			for i in 5:
				var a := i * 1.4 + nr
				var foot := Vector3(cos(a), 0, sin(a)) * r.randf_range(0.5, 0.9)
				_tube([foot, foot + Vector3(0.02, 0.16, 0)] as Array[Vector3], [0.03, 0.02] as Array[float], 5, BONE)
				_cap(foot + Vector3(0.02, 0.16, 0), 0.10, 0.07)
		2:                                      # a ball of thorns with blood roses
			for i in 26:
				var a := i * 2.399
				var line: Array[Vector3] = []
				var wide: Array[float] = []
				var far := r.randf_range(0.55, 1.0)
				var high := r.randf_range(0.25, 0.95)
				for j in 8:
					var k := j / 7.0
					var b := a + k * 1.5 * (1 if i % 2 else -1)
					line.append(Vector3(cos(b), 0, sin(b)) * far * sin(k * 2.3) + Vector3(0, high * sin(k * 2.6) + 0.02, 0))
					wide.append(lerpf(0.050, 0.014, k))
				_tube(line, wide, 5, BARK if i % 3 else BLOOD * Color(0.45, 1, 1, 1), 0.0)
				for j in range(1, 8):
					var out := (line[j] - Vector3(0, 0.3, 0)).normalized().rotated(Vector3.UP, r.randf_range(-0.8, 0.8))
					_spike(line[j], line[j] + out * r.randf_range(0.10, 0.20), 0.020, STEEL if r.randf() < 0.5 else BLOOD, 3)
				if i % 4 == nr:
					_rose(line[4] + Vector3(0, 0.05, 0), (line[4].normalized() + Vector3.UP).normalized(), 0.13)


## A mushroom's cap: a wide bell with a flared, uneven brim. Nearly black on top, the light shines through towards the brim and drips from it
func _cap(at: Vector3, rad: float, high: float) -> void:
	var cols := 10 if bare else (18 if rough else (20 if sides_most < 99 else 30))
	if rad < 0.2:
		cols = mini(cols, 9)
	var skin := Color(0.030, 0.010, 0.075, 0.30)
	var brim := Color(0.62, 0.30, 1.0, 0.0)
	var prof := [[0.0, 1.0, 0.0], [0.22, 0.93, 0.0], [0.43, 0.76, 0.02], [0.63, 0.53, 0.08], [0.80, 0.27, 0.22], [0.93, 0.0, 0.55], [1.03, -0.20, 1.0], [0.97, -0.34, 1.0], [0.60, -0.10, 0.35]]
	var rows: Array = []
	for i in prof.size():
		var row: Array = []
		var e: Array = prof[i]
		var up := Vector2(1.0, 0.0)              # outwards and upwards, square to the line of the cap here
		if i > 0 and i < prof.size() - 1:
			var go := Vector2((prof[i + 1][0] - prof[i - 1][0]) * rad, (prof[i + 1][1] - prof[i - 1][1]) * high)
			up = Vector2(-go.y, go.x).normalized()
		elif i == 0:
			up = Vector2(0.0, 1.0)
		for j in cols:
			var g := TAU * j / cols
			var low: float = e[0]
			var wave := (sin(g * 3.0 + rad * 9.0) * 0.07 + sin(g * 5.0 + rad * 4.0) * 0.045) * low
			var out := Vector3(cos(g), 0, sin(g))
			var rib := 0.75 + 0.25 * cos(j * PI)
			var spot := 1.0 if (j * 7 + i * 5) % 11 == 0 and i > 0 and i < 5 else 0.0      # lit freckles
			var much := clampf(float(e[2]) * rib + spot * 0.45, 0.0, 1.0)
			row.append([at + out * low * rad * (1.0 + wave) + Vector3(0, float(e[1]) * high + wave * high * 1.6, 0), (out * up.x + Vector3(0, up.y, 0)).normalized(), skin.lerp(LAND, minf(much * 1.6, 1.0)).lerp(brim, maxf(0.0, much - 0.6) * 2.0), much * much * 1.35])
		rows.append(row)
	for i in prof.size() - 1:
		for j in cols:
			var k := (j + 1) % cols
			for q: Array in [rows[i][j], rows[i][k], rows[i + 1][k], rows[i][j], rows[i + 1][k], rows[i + 1][j]]:
				_p(q[0], q[1], q[2], q[3], 1.0)
	if rough:
		return
	for j in int(rad * 17.0):                 # threads of light hang from the brim
		var q: Array = rows[6][(j * 7 + 2) % cols]
		var long := r.randf_range(0.10, 0.50) * (0.35 + rad * 0.6)
		_spike(q[0], q[0] - Vector3(0, long, 0), 0.022, brim, 3, 1.1)


func _grass(_kind: int, nr: int) -> void:
	for i in 12:
		var a := i * 2.399 + nr
		var out := Vector3(cos(a), 0, sin(a))
		var foot := out * r.randf_range(0.0, 0.13)
		var high := r.randf_range(0.28, 0.72)
		var far := r.randf_range(0.10, 0.42)
		var wide := out.cross(Vector3.UP) * r.randf_range(0.017, 0.030)
		var k := r.randf_range(0.6, 1.25)
		var col := Color(0.30 * k, 0.225 * k, 0.145 * k, 0.06)
		var last := foot
		for j in 3:
			var e := (j + 1) / 3.0
			var next := foot + out * far * e * e + Vector3(0, high * (e - 0.22 * e * e), 0)
			var w0 := wide * (1.0 - j / 3.0)
			var w1 := wide * (1.0 - e)
			_face(last - w0, next - w1, next + w1, last - out, col.darkened(0.55 * (1.0 - e)))
			_face(last - w0, next + w1, last + w0, last - out, col.darkened(0.55 * (1.0 - e)))
			last = next
		if i % 7 == 0:                          # an ear of thorns
			for j in 4:
				var p := foot.lerp(last, 0.82 + 0.06 * j)
				p.y = last.y - 0.10 + 0.04 * j
				_spike(p + out * 0.0, p + (out * (1 if j % 2 else -1) + Vector3.UP * 1.4).normalized() * 0.07, 0.012, BONE.darkened(0.45), 3)
	if nr == 2:
		var tip := Vector3(0.05, 0.5, 0.04)
		_tube([Vector3.ZERO, Vector3(0.03, 0.28, 0), tip] as Array[Vector3], [0.012, 0.010, 0.008] as Array[float], 4, BARK)
		_rose(tip, Vector3(0.2, 1, 0.35).normalized(), 0.085)


# ---------------------------------------------------------------- stone and ore

func _rubble_round(rad: float, many: int, big: float, col: Color, veins := Color(0, 0, 0, 0)) -> void:
	for i in many:
		var a := i * 2.399 + r.randf()
		var s := big * r.randf_range(0.35, 1.0)
		if rough:
			for k in 24:                        # the dice stay where they are
				r.randf()
			continue
		_stone(Vector3(cos(a), 0, sin(a)) * rad * r.randf_range(0.8, 1.25) + Vector3(0, s * 0.35, 0), Vector3(s, s * 0.8, s * 0.9), col, 0, 7, veins)


func _rock(kind: int, nr: int) -> void:
	match kind:
		0:                                      # a heap of broken blocks
			for i in 5:
				var a := i * 2.399 + nr
				var s := r.randf_range(0.42, 0.62)
				_stone(Vector3(cos(a), 0, sin(a) * 0.8) * (0.0 if i == 0 else 0.62) + Vector3(0, 0.62 if i == 0 else 0.28, 0), Vector3(s, s * 0.95, s), STONE, 2 if i < 3 else 1, 12)
			_rubble_round(1.05, 7, 0.15, STONE)
		1:                                      # needles of stone, like a broken cathedral
			for i in 8:
				var a := i * 2.399 + nr
				var far := 0.0 if i == 0 else r.randf_range(0.28, 0.72)
				var high := 2.75 if i == 0 else r.randf_range(0.8, 1.9)
				var foot := Vector3(cos(a), 0, sin(a) * 0.8) * far
				_shard(foot - Vector3(0, 0.2, 0), foot * 1.35 + Vector3(0.06 * i, high, 0), 0.18 + high * 0.075, STONE * Color(1.15, 1.13, 1.15, 1.2), 0.0)
			_rubble_round(0.95, 8, 0.19, STONE)
		2:                                      # one great boulder under dry thorns
			_stone(Vector3(0, 0.62, 0), Vector3(1.05, 0.95, 0.95), STONE, 2, 15)
			_stone(Vector3(0.75, 0.2, 0.45), Vector3(0.4, 0.38, 0.4), STONE, 2, 9)
			for i in 6:
				var line: Array[Vector3] = []
				var wide: Array[float] = []
				var a := i * 1.05 + nr
				for j in 9:
					var k := j / 8.0
					var b := lerpf(-0.1, PI * 0.80, k)
					var side := sin(k * 6.0 + i * 1.7) * 0.20
					line.append(Vector3(0, 0.55, 0) + Vector3(cos(a) * cos(b) * 1.10 + side, sin(b) * 0.98, sin(a) * cos(b) * 1.02 + side * 0.5))
					wide.append(0.030 * (1.0 - 0.6 * k))
				_tube(line, wide, 5, BARK)
				for j in range(1, 9):
					_spike(line[j], line[j] + (line[j] - Vector3(0, 0.5, 0)).normalized() * 0.13, 0.015, STEEL if j % 2 else BARK, 3)
			_rubble_round(1.2, 7, 0.16, STONE)


func _iron_ore(_k: int, nr: int) -> void:
	var rust := Color(0.17, 0.040, 0.014, 0.75)
	for i in 6:
		var a := i * 2.399 + nr * 1.3
		var s := r.randf_range(0.30, 0.46) * (1.35 if i == 0 else 1.0)
		_stone(Vector3(cos(a), 0, sin(a) * 0.85) * (0.0 if i == 0 else 0.55) + Vector3(0, s * (1.15 if i == 0 else 0.5), 0), Vector3(s, s * 1.15, s), Color(0.085, 0.072, 0.072, 0.18), 2 if i == 0 else 1, 10, rust)
	for i in 5:                               # bare iron breaks out of it
		var a := i * 2.399 + 0.8 + nr
		var foot := Vector3(cos(a), 0.12, sin(a) * 0.8) * 0.48
		_shard(foot, foot * 1.5 + Vector3(0, r.randf_range(0.45, 0.95), 0), r.randf_range(0.055, 0.10), STEEL, 0.0)
	_rubble_round(0.85, 7, 0.13, Color(0.085, 0.072, 0.072, 0.18), rust)


func _coal(_k: int, nr: int) -> void:
	var black := Color(0.022, 0.022, 0.028, 0.95)
	for i in 8:
		var a := i * 2.399 + nr * 1.3
		var s := r.randf_range(0.24, 0.40) * (1.4 if i == 0 else 1.0)
		_stone(Vector3(cos(a), 0, sin(a) * 0.85) * (0.0 if i == 0 else r.randf_range(0.4, 0.65)) + Vector3(0, s * (1.2 if i == 0 else 0.5), 0), Vector3(s, s * 1.05, s * 0.9), black, 2 if i == 0 else 1, 8)
	for i in 6:
		var a := i * 2.399 + 1.0 + nr
		var foot := Vector3(cos(a), 0.1, sin(a) * 0.8) * 0.4
		_shard(foot, foot * 1.7 + Vector3(0, r.randf_range(0.5, 1.0), 0), r.randf_range(0.10, 0.17), black, 0.0)
	_rubble_round(0.85, 10, 0.13, black)


func _crystal(_k: int, nr: int) -> void:
	for i in 10:
		var a := i * 2.399 + nr * 1.7
		var far := 0.0 if i == 0 else r.randf_range(0.18, 0.6)
		var high := 1.75 if i == 0 else r.randf_range(0.5, 1.25)
		var foot := Vector3(cos(a), 0, sin(a) * 0.85) * far
		_shard(foot, foot * 1.9 + Vector3(0.07 * nr, high, 0), 0.07 + high * 0.085, ICE, 0.16)
	_rubble_round(0.78, 9, 0.24, STONE * Color(0.6, 0.6, 0.65, 1))


func _oil(_k: int, nr: int) -> void:
	var black := Color(0.010, 0.009, 0.014, 1.0)
	var cols := 26
	for j in cols:
		var q: Array[Vector3] = []
		for e: int in [j, j + 1]:
			var a := TAU * e / cols
			q.append(Vector3(cos(a), 0, sin(a) * 0.85) * (0.86 + 0.12 * sin(a * 3.0 + nr) + 0.07 * sin(a * 7.0)) + Vector3(0, 0.035, 0))
		_face(Vector3(0, 0.07, 0), q[0], q[1], Vector3(0, -1, 0), black)
	for i in 5:
		var a := i * 2.399 + nr
		_ball(Vector3(cos(a), 0, sin(a)) * r.randf_range(0.1, 0.5) + Vector3(0, 0.05, 0), Vector3(1, 0.8, 1) * r.randf_range(0.07, 0.17), black, 0.0, 5, 9)
	for i in 3:
		_ball(Vector3(0.05 * i, 0.35 + 0.28 * i, 0), Vector3.ONE * (0.09 - 0.022 * i), black, 0.0, 5, 8)
	for i in 7:
		var a := TAU * i / 7.0 + nr + r.randf_range(-0.3, 0.3)
		var s := r.randf_range(0.10, 0.30)
		_stone(Vector3(cos(a), 0, sin(a) * 0.85) * 0.95 + Vector3(0, s * 0.4, 0), Vector3(s, s, s), STONE * Color(0.35, 0.34, 0.36, 2.4), 1, 9)


# ---------------------------------------------------------------- what others left behind

func _skull(at: Transform3D, s: float) -> void:
	var was := rough                          # a skull without a skull is nothing: whole, however plain the rest
	rough = bare
	var o := at.origin
	_ball(o + at.basis * Vector3(0, 0.12, -0.02) * s, Vector3(0.105, 0.105, 0.125) * s, BONE, 0.0, 6, 9)
	_block(at * Transform3D(Basis(), Vector3(0, -0.02, 0.055) * s), Vector3(0.115, 0.075, 0.09) * s, BONE * Color(0.85, 0.83, 0.8, 1), 0.1)
	for x: float in [-1.0, 1.0]:
		_ball(o + at.basis * Vector3(0.043 * x, 0.105, 0.092) * s, Vector3(0.030, 0.032, 0.02) * s, Color(0.008, 0.006, 0.008, 0), 0.0, 4, 6)
	_ball(o + at.basis * Vector3(0, 0.065, 0.105) * s, Vector3(0.012, 0.018, 0.012) * s, Color(0.008, 0.006, 0.008, 0), 0.0, 3, 5)
	for i in 5:
		_block(at * Transform3D(Basis(), Vector3((i - 2) * 0.021, -0.025, 0.103) * s), Vector3(0.015, 0.03, 0.01) * s, BONE)
	rough = was


func _bones(_k: int, nr: int) -> void:
	_skull(Transform3D(Basis(Vector3.UP, 0.4 - 0.6 * nr) * Basis(Vector3.RIGHT, -0.2), Vector3(0.05, 0.05, 0.12)), 1.5)
	if nr == 2:
		_skull(Transform3D(Basis(Vector3.UP, 1.4) * Basis(Vector3.FORWARD, 0.5), Vector3(-0.36, 0.05, 0.02)), 1.4)
	for i in 6:                               # ribs stick out of the ash
		var x := (i - 2.5) * 0.13
		for side: float in [-1.0, 1.0]:
			var line: Array[Vector3] = []
			var wide: Array[float] = []
			for j in 6:
				var k := j / 5.0
				line.append(Vector3(x, sin(k * 2.4) * 0.34 * (1.0 - absf(x) * 0.6), side * (0.05 + sin(k * PI * 0.9) * 0.25) - 0.42))
				wide.append(lerpf(0.022, 0.009, k))
			if (i + nr + int(side)) % 4 != 0:
				_tube(line, wide, 5, BONE * Color(0.9, 0.9, 0.9, 1))
	for i in 3:
		var a := i * 1.9 + nr
		var p := Vector3(cos(a) * 0.5, 0.03, sin(a) * 0.3 + 0.2)
		var d := Vector3(cos(a * 2.0), 0.02, sin(a * 2.0)) * 0.20
		_tube([p - d, p - d * 0.75, p + d * 0.75, p + d] as Array[Vector3], [0.036, 0.017, 0.017, 0.036] as Array[float], 6, BONE)


func _grave(_k: int, nr: int) -> void:
	var tilt := Basis(Vector3.FORWARD, r.randf_range(-0.16, 0.16)) * Basis(Vector3.RIGHT, r.randf_range(-0.14, 0.06))
	var at := Transform3D(tilt, Vector3(0, -0.06, 0))
	var pale := STONE * Color(1.7, 1.65, 1.6, 1.0)
	_block(Transform3D(Basis(), Vector3.ZERO), Vector3(0.86, 0.13, 0.42), STONE, 0.05)
	if nr % 2 == 0:                           # a pointed stone
		var prof: Array[Vector2] = [Vector2(-0.31, 0.1), Vector2(-0.31, 0.72), Vector2(-0.26, 0.90), Vector2(-0.14, 1.06), Vector2(0, 1.20), Vector2(0.14, 1.06), Vector2(0.26, 0.90), Vector2(0.31, 0.72), Vector2(0.31, 0.1)]
		for i in prof.size() - 1:
			var a := prof[i]
			var b := prof[i + 1]
			var core := at * Vector3(0, 0.6, 0)
			_face(at * Vector3(a.x, a.y, 0.08), at * Vector3(b.x, b.y, 0.08), at * Vector3(b.x, b.y, -0.08), core, pale)
			_face(at * Vector3(a.x, a.y, 0.08), at * Vector3(b.x, b.y, -0.08), at * Vector3(a.x, a.y, -0.08), core, pale)
			_face(at * Vector3(0, 0.1, 0.08), at * Vector3(a.x, a.y, 0.08), at * Vector3(b.x, b.y, 0.08), core, STONE * Color(1.2, 1.2, 1.2, 1))
			var ai := a * Vector2(0.78, 0.86) + Vector2(0, 0.05)      # a silver line cut along the rim
			var bi := b * Vector2(0.78, 0.86) + Vector2(0, 0.05)
			_tube([at * Vector3(ai.x, ai.y, 0.085), at * Vector3(bi.x, bi.y, 0.085)] as Array[Vector3], [0.012, 0.012] as Array[float], 4, STEEL)
		_skull(at * Transform3D(Basis(), Vector3(0, 0.70, 0.07)), 0.85)
		for i in 3:
			_block(at * Transform3D(Basis(), Vector3(0, 0.28 + 0.1 * i, 0.08)), Vector3(0.32 - 0.05 * i, 0.025, 0.015), INK)
	else:                                     # a cross of iron with a point on every arm
		_block(at, Vector3(0.13, 1.25, 0.11), INK * Color(1.5, 1.5, 1.5, 2.0), 0.1)
		_block(at * Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-0.38, 0.86, 0)), Vector3(0.12, 0.76, 0.10), INK * Color(1.5, 1.5, 1.5, 2.0))
		_spike(at * Vector3(0, 1.22, 0), at * Vector3(0, 1.5, 0), 0.075, STEEL)
		for x: float in [-1.0, 1.0]:
			_spike(at * Vector3(0.36 * x, 0.86, 0), at * Vector3(0.62 * x, 0.86, 0), 0.07, STEEL)
			for i in 4:
				var a := (0.4 + i * 0.27) * PI * 0.5
				_ball(at * Vector3(x * cos(a) * 0.24, 0.86 + sin(a) * 0.24, 0.02), Vector3.ONE * 0.026, BONE, 0.0, 3, 5)
		_rose(at * Vector3(0, 0.86, 0.07), (at.basis * Vector3(0, 0.3, 1)).normalized(), 0.12)
	for i in 3:                               # candles that somebody keeps lit
		var p := Vector3(-0.30 + 0.11 * i, 0.12, 0.27 + 0.05 * (i % 2))
		var h := 0.10 + 0.07 * ((i + nr) % 3)
		_tube([p, p + Vector3(0, h, 0)] as Array[Vector3], [0.030, 0.026] as Array[float], 6, BONE)
		if nr < 2:
			_spike(p + Vector3(0, h, 0), p + Vector3(0, h + 0.085, 0), 0.016, Color(1.0, 0.45, 0.10, 0), 4, 2.6)


## What is left of a wrought iron fence
func _iron(_k: int, nr: int) -> void:
	var black := INK * Color(1.7, 1.7, 1.8, 2.2)
	for i in 6:
		if i == 3 + nr:
			continue
		var x := (i - 2.5) * 0.26
		var lean := Vector3(r.randf_range(-0.07, 0.07), 0, r.randf_range(-0.10, 0.10)) + Vector3(0, 0, 0.12 * i * nr)
		var top := Vector3(x, r.randf_range(0.78, 0.98), 0) + lean
		_tube([Vector3(x, -0.1, 0), top] as Array[Vector3], [0.022, 0.020] as Array[float], 5, black)
		_spike(top - Vector3(0, 0.02, 0), top + Vector3(0, 0.20, 0) + lean * 0.3, 0.045, STEEL)
		_ball(top, Vector3(0.036, 0.022, 0.036), GOLD, 0.0, 3, 6)
	for y: float in [0.22, 0.68]:
		_tube([Vector3(-0.78, y, 0), Vector3(0, y + 0.02, 0.05 * nr), Vector3(0.78, y - 0.05 * nr, 0.34 * nr)] as Array[Vector3], [0.020, 0.020, 0.020] as Array[float], 5, black)
	for i in 5:                               # a scroll between the bars
		var line: Array[Vector3] = []
		var wide: Array[float] = []
		for j in 10:
			var a := j * 0.75
			line.append(Vector3((i - 2) * 0.26 + cos(a) * 0.09 * (1.0 - j * 0.08), 0.45 + sin(a) * 0.12 * (1.0 - j * 0.08), 0.02))
			wide.append(0.011)
		_tube(line, wide, 4, STEEL)
