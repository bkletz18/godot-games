extends "flora.gd"
## The single things of the far lands as true 3D: the stones round the lair, the Warden's anchors, nests, lost crates, the portal and the gates of the Rift, and the Rift's own rocks.
## They took the place of the flat pictures of the same names (art.gd). WorldView._dress() asks HAS first, so whoever stands one up by its name needs to know nothing of this.
## Built with the pieces of flora.gd, drawn with relic.gdshader: the same stone and light, and besides that a flash, a glow that can be turned up, a coloured edge, and a skin of light (UV.x = SKIN).
## Sizes are those of the pictures: Art.info(id).top still says how high each one is.

const HAS := {"lair_stone_0": ["pillar", 6.6, 0], "lair_stone_1": ["pillar", 5.4, 1], "lair_stone_2": ["pillar", 2.0, 2],
	"anchor": ["claw", 0, 0], "anchor_1": ["claw", 1, 0], "anchor_2": ["claw", 2, 0], "anchor_dead": ["claw", 3, 0],
	"nest": ["brood", true, 0], "nest_dead": ["brood", false, 0],
	"cache": ["coffer", false, "iron"], "cache_open": ["coffer", true, "iron"], "chest_0": ["coffer", false, "rift"], "chest_1": ["coffer", true, "rift"], "grave": ["coffer", true, "money"],
	"portal": ["arch", 1.0, 0], "gate_door": ["arch", 0.56, 0], "gate_home": ["arch", 0.60, 0], "gate_deeper": ["arch", 0.60, 0],
	"rift_stone_0": ["heap", 0, 0], "rift_stone_1": ["heap", 1, 0], "rift_stone_2": ["heap", 2, 0], "rift_crystal": ["shards", 0, 0],
	"rift_rock_0": ["drift", 0, 0], "rift_rock_1": ["drift", 1, 0], "rift_rock_2": ["drift", 2, 0]}
const TALL_ONES := ["portal", "gate_door", "gate_home", "gate_deeper", "lair_stone_0", "lair_stone_1", "rift_stone_0", "rift_stone_1", "rift_stone_2", "rift_crystal"]      # these turn see-through where they stand in front of you
const SKIN := 4.0                        # in UV.x: this face is no stone but a swirl of light. Its place in it (0..1) is in COLOR.rg
const SLATE := Color(0.075, 0.072, 0.082, 0.42)
const PALE := Color(0.15, 0.146, 0.158, 0.48)
const IRON := Color(0.050, 0.048, 0.054, 0.80)
const LIT := Color(0.50, 0.13, 1.0, 0.0)
const AMBER := Color(1.0, 0.62, 0.22, 0.0)

static var _cut := {}


static func shape(id: String) -> ArrayMesh:
	if not _cut.has(id):
		var f := new()
		var e: Array = HAS[id]
		f.fine_most = 1
		f.sides_most = 8
		f.r.seed = hash(id.trim_suffix("_1").trim_suffix("_2")) if id.begins_with("anchor") else hash(id) + 5
		f.call("_" + e[0], e[1], e[2])
		_cut[id] = f._done()
	return _cut[id]


static func material(id: String, noise_tex: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("relic.gdshader")
	m.set_shader_parameter("noise_tex", noise_tex)
	m.set_shader_parameter("tall", id in TALL_ONES)
	m.set_shader_parameter("tint", Vector3.ONE * (0.42 if id.begins_with("lair") else 0.7))      # broad pale stone must not outshine whoever fights in front of it
	return m


func _slab(at: Vector3, size: Vector3, col: Color, turn := 0.0, lean := 0.0, glow := 0.0) -> void:
	var first := t.size()
	_block(Transform3D(Basis(Vector3.UP, turn), at), size, col, lean)
	for i in range(first, t.size()):
		t[i].x = glow


func _line(at: Array, rad: float, col: Color, glow := 0.0, sides := 4) -> void:
	var p: Array[Vector3] = []
	var w: Array[float] = []
	for q: Vector3 in at:
		p.append(q)
		w.append(rad)
	_tube(p, w, sides, col, 0.0, glow)


## A root that climbs from the ground up to a place and holds on to it
func _creeper(a: float, far: float, to: Vector3, rad: float) -> void:
	var line: Array[Vector3] = []
	var wide: Array[float] = []
	var from := Vector3(cos(a) * far, 0.0, sin(a) * far)
	for j in 8:
		var k := j / 7.0
		var q := from.lerp(to, k)
		q.y = to.y * pow(k, 1.7) + 0.06
		line.append(q + Vector3(sin(k * 7.0 + a * 3.0), 0, cos(k * 6.0 + a)) * 0.10)
		wide.append(rad * lerpf(1.0, 0.25, k))
	_tube(line, wide, 7, BARK, 0.15)
	for j in range(1, 7, 2):
		var out := (line[j] - Vector3(0, line[j].y * 0.7, 0)).normalized()
		_spike(line[j], line[j] + (out + Vector3.UP * 0.5).normalized() * 0.20, 0.028, STEEL if j == 3 else BARK, 3)


# ---------------------------------------------------------------- the lair

## A standing stone, hewn by nobody: eight uneven sides, bands of iron, signs that burn in its face. kind 2: only the stump is left
func _pillar(high: float, kind: int) -> void:
	var rows := 4 if kind == 2 else 9
	var foot := 0.92 if kind == 2 else 0.72
	var rings: Array = []
	var form := [Vector2(0.62, 0.86), Vector2(1.0, 0.36), Vector2(0.96, -0.42), Vector2(0.5, -0.9), Vector2(-0.46, -0.92), Vector2(-1.0, -0.36), Vector2(-0.94, 0.42), Vector2(-0.58, 0.86)]
	var tips := [0.62, 0.70, 1.0, 1.16, 0.92, 0.78, 0.98, 0.72] if kind == 2 else [0.90, 0.94, 1.0, 1.03, 1.0, 0.95, 0.91, 0.885]
	for i in rows + 1:
		var k := float(i) / rows
		var w := foot * lerpf(1.0, 0.70 if kind == 2 else 0.60, pow(k, 0.8)) * (1.0 + 0.10 * exp(-k * 12.0))
		var ring: Array = []
		for s in 8:
			var rough_k := r.randf_range(0.90, 1.07) if s not in [0, 7] else 1.0
			var e: Vector2 = form[s] * w * rough_k
			var up: float = high * k * lerpf(1.0, tips[s], pow(k, 3.0))
			ring.append(Vector3(e.x + 0.10 * k * high * 0.2, up + (r.randf_range(-0.10, 0.10) if i > 0 and i < rows else 0.0), e.y))
		rings.append(ring)
	for i in rows:
		for s in 8:
			var q := (s + 1) % 8
			var core: Vector3 = (rings[i][s] + rings[i + 1][s] + rings[i][(s + 4) % 8] + rings[i + 1][(s + 4) % 8]) * 0.25
			var c0 := SLATE.lerp(PALE, r.randf() * 0.5)
			var c1 := SLATE.lerp(PALE, r.randf() * 0.5)
			_face(rings[i][s], rings[i + 1][s], rings[i + 1][q], core, c0)
			_face(rings[i][s], rings[i + 1][q], rings[i][q], core, c1)
			if s not in [7] and r.randf() < 0.55:           # chipped bright along an edge
				_line([rings[i][s], rings[i + 1][s]], 0.022, PALE * Color(1.7, 1.7, 1.75, 1.3), 0.0, 3)
	var top := Vector3.ZERO
	for q: Vector3 in rings[rows]:
		top += q / 8.0
	for s in 8:
		_face(rings[rows][s], rings[rows][(s + 1) % 8], top - Vector3(0, 0.25 if kind == 2 else 0.0, 0), top - Vector3(0, 2, 0), SLATE)
	var face := func(x: float, y: float) -> Vector3:        # a place on its front
		var k := clampf(y / high, 0.0, 1.0)
		return Vector3(x + 0.02 * high * k, y, 0.86 * foot * lerpf(1.0, 0.70 if kind == 2 else 0.60, pow(k, 0.8)) * (1.0 + 0.10 * exp(-k * 12.0)) + 0.012)
	var signs := 1 if kind == 2 else (5 if kind == 0 else 4)
	for i in signs:
		var y := high * (0.42 if kind == 2 else 0.24 + 0.145 * i)
		var s := 0.22 if kind == 2 else 0.24
		match (i + kind) % 5:
			0:
				_line([face.call(0, y + s), face.call(s * 0.6, y), face.call(0, y - s), face.call(-s * 0.6, y), face.call(0, y + s)], 0.024, LIT, 1.0)
				_line([face.call(0, y + s * 1.7), face.call(0, y - s * 1.7)], 0.016, LIT, 0.9)
			1:
				_line([face.call(0, y + s * 1.4), face.call(0, y - s * 1.4)], 0.026, LIT, 1.0)
				_line([face.call(-s * 0.8, y + s * 0.6), face.call(s * 0.8, y + s * 0.6)], 0.022, LIT, 0.9)
			2:
				_line([face.call(-s * 0.8, y - s), face.call(0, y + s * 1.2), face.call(s * 0.8, y - s)], 0.024, LIT, 1.0)
				_line([face.call(0, y + s * 0.2), face.call(0, y - s * 1.3)], 0.018, LIT, 0.9)
			3:
				_line([face.call(-s * 0.7, y + s), face.call(s * 0.5, y + s * 0.3), face.call(-s * 0.5, y - s * 0.4), face.call(s * 0.7, y - s)], 0.024, LIT, 1.0)
			4:
				var round_line: Array = []
				for j in 9:
					round_line.append(face.call(cos(TAU * j / 8.0) * s * 0.7, y + sin(TAU * j / 8.0) * s * 0.7))
				_line(round_line, 0.022, LIT, 1.0)
				_line([face.call(0, y + s * 1.4), face.call(0, y - s * 1.6)], 0.018, LIT, 0.9)
	if kind != 2:                             # iron holds it together, with thorns on it
		for y: float in [high * 0.16, high * 0.83]:
			var k := y / high
			var w := foot * lerpf(1.0, 0.60, pow(k, 0.8)) * 1.07
			var hoop: Array = []
			for s in 9:
				var e: Vector2 = form[s % 8] * w
				hoop.append(Vector3(e.x + 0.02 * high * k, y, e.y))
			_line(hoop, 0.075, IRON, 0.0, 4)
			for s in 8:
				var p: Vector3 = hoop[s]
				_spike(p, p + Vector3(p.x, 0.10, p.z).normalized() * 0.34, 0.06, STEEL)
	for i in 7:
		var a := TAU * (i + 0.3) / 7.0 + kind
		_creeper(a, r.randf_range(1.35, 1.9), Vector3(cos(a) * foot * 0.86, r.randf_range(0.5, 1.5) * minf(1.0, high / 3.0), sin(a) * foot * 0.80), 0.13)
	if kind != 1:
		_skull(Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, -0.15), Vector3(0.75, 0.06, 1.05)), 1.9)
	_rubble_round(1.25, 9, 0.24, STONE)


## What the Warden hangs his strength on: thorns of stone that close round a burning heart. worn 0..2: a thorn less each time, 3: broken
func _claw(worn: int, _k: int) -> void:
	var dead := worn == 3
	for i in 6:
		var a := PI * 0.5 + TAU * (i + 0.5) / 6.0
		var gone := dead or (worn >= 1 and i == 5) or (worn >= 2 and i == 1)
		var line: Array[Vector3] = []
		var wide: Array[float] = []
		var steps := 4 if gone else 9
		var reach := 3.25 if i in [2, 3] else (2.7 if i in [1, 4] else 1.9)       # those in front are low, so the heart is seen
		for j in steps:
			var k := j / 8.0
			var far := 1.02 + 0.30 * sin(k * PI * 0.8) - 0.92 * k * k
			line.append(Vector3(cos(a) * far, reach * k, sin(a) * far * 0.85))
			wide.append(maxf(0.36 * (1.0 - pow(k, 1.4)), 0.02))
		_tube(line, wide, 7, SLATE.lerp(PALE, 0.35), 0.14, 0.0, 0.18)
		if gone:
			_spike(line[-1], line[-1] + Vector3(cos(a) * 0.2, 0.42, sin(a) * 0.1), wide[-1] * 0.8, PALE, 5)
			_stone(Vector3(cos(a) * 1.9, 0.15, sin(a) * 1.6), Vector3(0.34, 0.24, 0.28), SLATE, 1, 8)
		else:
			for j in range(2, 8, 2):
				var out := Vector3(cos(a), 0.4, sin(a)).normalized()
				_spike(line[j], line[j] + out * (wide[j] + 0.26), 0.055, STEEL)
			var inner: Array = []
			for j in range(1, 7):                  # the side towards the heart is cracked and lit
				inner.append(line[j] - Vector3(cos(a), 0, sin(a) * 0.85) * wide[j] * 1.02)
			_line(inner, 0.028 + 0.018 * worn, LIT, 0.8)
	if not dead:
		_shard(Vector3(0, 0.45, 0), Vector3(0.04, 2.35, 0), 0.36, LIT, 0.95)
		_shard(Vector3(-0.1, 0.4, 0.1), Vector3(-0.50, 1.55, 0.16), 0.17, LIT, 0.75)
		_shard(Vector3(0.1, 0.4, 0.1), Vector3(0.46, 1.35, 0.22), 0.15, LIT, 0.75)
	else:
		for i in 6:
			var a := i * 2.399
			_shard(Vector3(cos(a), 0.05, sin(a)) * 0.5, Vector3(cos(a) * 1.1, 0.35, sin(a) * 0.9), 0.12, LAND * Color(0.35, 0.5, 0.35, 1), 0.0)
	for i in 6:
		var a := TAU * i / 6.0 + 0.2
		_creeper(a, r.randf_range(1.8, 2.4), Vector3(cos(a) * 0.95, 0.55, sin(a) * 0.8), 0.13)
	_rubble_round(1.35, 9, 0.22, STONE)


# ---------------------------------------------------------------- nests

## A nest: ribs of root over a mouth that glows, hung with eggs. Dead: burst open, dark
func _brood(alive: bool, _k: int) -> void:
	for i in 9:                               # the mound
		var a := i * 2.399
		var far := 0.0 if i == 0 else r.randf_range(1.2, 1.9)
		var s := r.randf_range(0.62, 0.90)
		_stone(Vector3(cos(a) * far, 0.12, sin(a) * far * 0.72), Vector3(s, s * (0.75 if alive else 0.5), s * 0.9), Color(0.075, 0.055, 0.075, 0.4), 1, 9)
	for i in 11:                              # ribs, those in front low so the mouth is seen
		var a := TAU * (i + 0.5) / 11.0
		var front := maxf(0.0, sin(a))
		var high := lerpf(3.1, 1.05, front) * (1.0 if alive else 0.42)
		var line: Array[Vector3] = []
		var wide: Array[float] = []
		for j in 9:
			var k := j / 8.0
			var far := lerpf(2.45, 0.35 if alive else 1.7, pow(k, 1.5)) + 0.22 * sin(k * 9.0 + i)
			line.append(Vector3(cos(a + 0.35 * k) * far, high * sin(k * (1.75 if alive else 2.6)) + 0.03, sin(a + 0.35 * k) * far * 0.74))
			wide.append(lerpf(0.20, 0.05, k))
		_tube(line, wide, 7, BARK, 0.17, 0.0, 0.2)
		for j in range(1, 9, 2):
			var out := (line[j] - Vector3(0, 0.6, 0)).normalized()
			_spike(line[j], line[j] + out * r.randf_range(0.24, 0.40), 0.045, STEEL if (i + j) % 3 == 0 else BARK, 4)
	for i in 8:                               # eggs
		var a := TAU * (i + 0.5) / 8.0 + 0.2
		var s := r.randf_range(0.27, 0.40)
		var at := Vector3(cos(a) * 1.75, 0.55 + 0.75 * maxf(0.0, -sin(a)), sin(a) * 1.35 + 0.1)
		if alive:
			_ball(at, Vector3(s, s * 1.2, s), Color(0.34, 0.10, 0.66, 0.4), 0.55, 7, 10)
			_ball(at + Vector3(0.0, 0.02, s * 0.45), Vector3(s, s * 1.15, s) * 0.66, LIT, 0.95, 5, 8)
			for j in 3:
				var b := a + j * 1.1
				_line([at + Vector3(cos(b) * s, -s * 0.9, sin(b) * s), at + Vector3(cos(b) * s * 1.05, 0.0, sin(b) * s * 1.05), at + Vector3(cos(b) * s * 0.4, s * 1.2, sin(b) * s * 0.4)], 0.028, BARK)
		else:
			for j in 5:                         # a broken shell
				var b := TAU * j / 5.0
				_face(at + Vector3(cos(b), -0.4, sin(b)) * s, at + Vector3(cos(b + 1.2), -0.4, sin(b + 1.2)) * s, at + Vector3(cos(b + 0.6) * 1.2, r.randf_range(0.4, 1.0), sin(b + 0.6) * 1.2) * s, at, Color(0.12, 0.05, 0.20, 0.5))
	if alive:                                 # the mouth
		_ball(Vector3(0, 0.62, 0.55), Vector3(0.74, 0.62, 0.5), LIT, 0.85, 7, 12)
		_ball(Vector3(0, 0.66, 0.86), Vector3(0.42, 0.36, 0.28), Color(0.92, 0.72, 1.0, 0.0), 0.8, 6, 10)
		for i in 10:                            # teeth round it
			var a := TAU * i / 10.0
			var p := Vector3(cos(a) * 0.82, 0.62 + sin(a) * 0.68, 0.86)
			if p.y > 0.1:
				_spike(p, p + Vector3(-cos(a) * 0.36, -sin(a) * 0.30, 0.22), 0.075, BONE, 4)
	for i in 3:
		_skull(Transform3D(Basis(Vector3.UP, 0.6 - 0.7 * i) * Basis(Vector3.RIGHT, -0.2), Vector3(-1.5 + 1.45 * i, 0.10, 1.75 + 0.2 * (i % 2))), 1.7)
	_rubble_round(2.35, 9, 0.22, STONE)


# ---------------------------------------------------------------- chests

## A small iron shrine with a gabled lid on clawed feet. of: "iron" a lost crate, "rift" the Rift's chest, "money" what somebody dropped
func _coffer(open: bool, of: String) -> void:
	var size: Vector3 = {"iron": Vector3(1.75, 0.62, 1.0), "rift": Vector3(1.35, 0.62, 0.85), "money": Vector3(0.72, 0.30, 0.46)}[of]
	var h := size * 0.5
	var gem := LIT if of == "rift" else AMBER
	var thin := 0.030 if of != "money" else 0.018
	var foot := 0.14 if of != "money" else 0.05
	_slab(Vector3(0, foot, 0), size, IRON, 0.0, 0.0)
	_slab(Vector3(0, foot - 0.02, 0), Vector3(size.x + 0.10, 0.08, size.z + 0.10), IRON * Color(1.6, 1.6, 1.6, 1))
	var y := foot + size.y
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_line([Vector3(x * h.x, foot, z * h.z), Vector3(x * h.x, y, z * h.z)], thin * 1.7, GOLD, 0.0, 5)
			_spike(Vector3(x * h.x, foot + 0.05, z * h.z), Vector3(x * (h.x + 0.13), 0.0, z * (h.z + 0.13)), thin * 2.4, GOLD, 5)
			_spike(Vector3(x * h.x, y, z * h.z), Vector3(x * (h.x + 0.05), y + (0.26 if of != "money" else 0.10), z * (h.z + 0.05)), thin * 1.8, STEEL, 5)
	for z: float in [-1.0, 1.0]:
		_line([Vector3(-h.x, y, z * h.z), Vector3(h.x, y, z * h.z)], thin, GOLD)
	for x: float in [-1.0, 1.0]:
		_line([Vector3(x * h.x, y, -h.z), Vector3(x * h.x, y, h.z)], thin, GOLD)
	var many := 3 if of != "money" else 1      # windows of light between ribs, like a chapel's
	for i in many:
		var x := (i - (many - 1) * 0.5) * size.x / (many + 0.35)
		var w := size.x / (many + 0.35) * 0.30
		var z := h.z + 0.012
		if many > 1 and i == 1:
			_skull(Transform3D(Basis(), Vector3(x, foot + size.y * 0.34, z - 0.02)), 1.9 if of == "iron" else 1.6)
			continue
		_line([Vector3(x - w, foot + 0.12 * size.y, z), Vector3(x - w, foot + size.y * 0.55, z), Vector3(x, foot + size.y * 0.88, z), Vector3(x + w, foot + size.y * 0.55, z), Vector3(x + w, foot + 0.12 * size.y, z), Vector3(x - w, foot + 0.12 * size.y, z)], thin * 0.8, GOLD)
		for q: Array in [[Vector3(x - w, foot + 0.12 * size.y, z), Vector3(x - w, foot + size.y * 0.55, z), Vector3(x + w, foot + size.y * 0.55, z)], [Vector3(x - w, foot + 0.12 * size.y, z), Vector3(x + w, foot + size.y * 0.55, z), Vector3(x + w, foot + 0.12 * size.y, z)], [Vector3(x - w, foot + size.y * 0.55, z), Vector3(x, foot + size.y * 0.88, z), Vector3(x + w, foot + size.y * 0.55, z)]]:
			_face(q[0], q[1], q[2], Vector3(x, y, 0), gem * Color(0.8, 0.7, 0.7, 1), 0.5)
	# the lid: a steep roof with a ridge of points
	var rise := size.y * 0.85
	var tip := Transform3D(Basis(), Vector3(0, y, 0))
	if open:
		tip = Transform3D(Basis(Vector3.RIGHT, -1.75), Vector3(0, y, -h.z)) * Transform3D(Basis(), Vector3(0, 0, h.z))
	var o := 0.07 if of != "money" else 0.03
	var a0 := tip * Vector3(-h.x - o, 0, h.z + o)
	var b0 := tip * Vector3(h.x + o, 0, h.z + o)
	var a1 := tip * Vector3(-h.x - o, 0, -h.z - o)
	var b1 := tip * Vector3(h.x + o, 0, -h.z - o)
	var a2 := tip * Vector3(-h.x * 0.86, rise, 0)
	var b2 := tip * Vector3(h.x * 0.86, rise, 0)
	var core := tip * Vector3(0, rise * 0.3, 0)
	for q: Array in [[a0, a2, b2], [a0, b2, b0], [a1, b2, a2], [a1, b1, b2], [a0, a1, a2], [b0, b2, b1]]:
		_face(q[0], q[1], q[2], core, IRON * Color(1.5, 1.45, 1.6, 1))
	_face(a0, b0, b1, core, INK)
	_face(a0, b1, a1, core, INK)
	for q: Array in [[a0, b0], [a1, b1], [a0, a1], [b0, b1], [a0, a2], [a1, a2], [b0, b2], [b1, b2], [a2, b2]]:
		_line([q[0], q[1]], thin, GOLD)
	for i in 5:
		var p := a2.lerp(b2, i / 4.0)
		_spike(p, p + tip.basis * Vector3(0, rise * (0.55 if i == 2 else 0.32), 0), thin * 1.6, GOLD if i != 2 else STEEL, 5)
	if open:                                  # what is in it shines
		var heap := AMBER if of != "rift" else AMBER.lerp(LIT, 0.15)
		_slab(Vector3(0, y - 0.10 * size.y, 0), Vector3(size.x * 0.9, 0.02, size.z * 0.86), heap, 0.0, 0.0, 0.35)
		for i in (22 if of != "money" else 12):
			var p := Vector3(r.randf_range(-0.40, 0.40) * size.x, y + r.randf_range(-0.06, 0.16) * size.y, r.randf_range(-0.36, 0.36) * size.z)
			_ball(p, Vector3.ONE * size.y * r.randf_range(0.08, 0.15), GOLD * Color(1.7, 1.6, 1.4, 1), r.randf_range(0.15, 0.7), 4, 6)
		for i in 3:
			_shard(Vector3((i - 1) * size.x * 0.24, y - 0.05, 0), Vector3((i - 1) * size.x * 0.30, y + size.y * 0.5, 0.05), size.y * 0.10, gem, 0.7)
	else:                                     # and through the gap under the lid
		_line([Vector3(-h.x, y + 0.02, h.z + o * 0.8), Vector3(h.x, y + 0.02, h.z + o * 0.8)], thin * 0.8, gem, 0.8)


# ---------------------------------------------------------------- the portal and the gates

## The line of a pointed arch, from its left foot over the top to its right one: half width w, straight up to s
func _pointed(w: float, s: float, each := 8) -> Array[Vector2]:
	var left: Array[Vector2] = [Vector2(-w, 0.0), Vector2(-w, s * 0.5)]
	for i in each + 1:
		var a := PI - (PI / 3.0) * i / each
		left.append(Vector2(w + cos(a) * w * 2.0, s + sin(a) * w * 2.0))
	var all := left.duplicate()
	for i in range(left.size() - 2, -1, -1):
		all.append(Vector2(-left[i].x, left[i].y))
	return all


## A cathedral's door that leads nowhere: a pointed arch of broken stone with a skin of light in it
func _arch(k: float, _n: int) -> void:
	var w := 1.95
	var s := 2.3
	var inner := _pointed(w, s)
	var apex := s + sqrt(3.0) * w
	for i in inner.size() - 1:                # the skin, seen from both sides
		var q: Array = [Vector2(0, s), inner[i], inner[i + 1]]
		for e: Vector2 in q:
			_p(Vector3(e.x, e.y + 0.1, 0) * k, Vector3(0, 0, 1), Color(e.x / (w * 2.0) + 0.5, e.y / apex, 0, 0), SKIN, 1.0)
	for e: Vector2 in [Vector2(-w, 0), Vector2(0, s), Vector2(w, 0)]:
		_p(Vector3(e.x, e.y + 0.1, 0) * k, Vector3(0, 0, 1), Color(e.x / (w * 2.0) + 0.5, e.y / apex, 0, 0), SKIN, 1.0)
	var from := v.size()
	for lane in 3:                            # three rows of stone, each further out and further back
		var line := _pointed(w + 0.20 + 0.40 * lane, s, 7 + lane)
		var deep: float = [0.55, 0.42, 0.26][lane]
		for i in line.size() - 1:
			var a := line[i]
			var b := line[i + 1]
			var mid := (a + b) * 0.5
			var d := (b - a).normalized()
			var turn := Basis(Vector3(d.x, d.y, 0), Vector3(-d.y, d.x, 0), Vector3(0, 0, 1))
			var tone := SLATE.lerp(PALE, r.randf() * (0.8 if lane == 1 else 0.4))
			var big := r.randf_range(0.36, 0.44) if lane < 2 else r.randf_range(0.30, 0.52)
			var first := v.size()
			_block(Transform3D(turn, Vector3(mid.x, mid.y, -0.10 * lane + r.randf_range(-0.04, 0.04)) - turn.y * big * 0.5), Vector3(a.distance_to(b) * 0.97, big, deep * 2.0), tone, r.randf_range(0.0, 0.10))
			if lane == 2 and r.randf() < 0.30 and i > 1:      # some have come loose
				for j in range(first, v.size()):
					v[j] += Vector3(d.y, -d.x, 0).normalized() * -0.0 + Vector3(mid.x, mid.y - s, 0).normalized() * 0.16
			if lane == 2 and i % 2 == 1:       # points all the way up, as on a gable
				var out := Vector3(mid.x, maxf(0.0, mid.y - s) + 0.2, 0).normalized()
				_spike(Vector3(mid.x, mid.y, -0.2) + out * 0.2, Vector3(mid.x, mid.y, -0.2) + out * 0.82, 0.13, STEEL if i % 4 == 1 else PALE, 5)
	var rim: Array = []                       # a lit seam between stone and light, an iron rib between the rows
	var rib: Array = []
	for e in _pointed(w + 0.02, s, 10):
		rim.append(Vector3(e.x, e.y, 0.52))
	for e in _pointed(w + 0.42, s, 10):
		rib.append(Vector3(e.x, e.y, 0.50))
	_line(rim, 0.040, LIT, 0.9)
	_line(rib, 0.065, STEEL * Color(0.7, 0.7, 0.7, 1), 0.0, 6)
	for x: float in [-1.0, 1.0]:              # a tower on either side
		var at := Vector3(x * (w + 1.45), 0, 0.05)
		_slab(at, Vector3(1.05, 0.55, 1.15), SLATE, 0.0, 0.08)
		_slab(at + Vector3(0, 0.55, 0), Vector3(0.78, 2.9, 0.85), SLATE.lerp(PALE, 0.3), 0.0, 0.10)
		_slab(at + Vector3(0, 3.45, 0), Vector3(0.98, 0.22, 1.02), PALE)
		_spike(at + Vector3(0, 3.65, 0), at + Vector3(0, 5.75, 0), 0.52, SLATE.lerp(PALE, 0.5), 4)
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			_spike(at + Vector3(q.x * 0.42, 3.65, q.y * 0.44), at + Vector3(q.x * 0.46, 4.45, q.y * 0.48), 0.10, STEEL)
			_line([at + Vector3(q.x * 0.38, 0.55, q.y * 0.42), at + Vector3(q.x * 0.34, 3.4, q.y * 0.38)], 0.045, PALE * Color(1.4, 1.4, 1.4, 1))
		for i in 3:                             # slits with light behind them
			_slab(at + Vector3(0, 0.95 + 0.80 * i, 0.405 - 0.012 * i), Vector3(0.13, 0.46, 0.03), LIT, 0.0, 0.0, 0.8)
		var chain: Array = []                   # a chain from the tower to the arch
		for i in 9:
			var e := i / 8.0
			chain.append(Vector3(lerpf(at.x, x * 1.2, e), lerpf(3.5, 5.3, e) - sin(e * PI) * 0.75, 0.45))
		for i in 8:
			_line([chain[i].lerp(chain[i + 1], 0.08), chain[i].lerp(chain[i + 1], 0.92)], 0.045 if i % 2 else 0.065, STEEL * Color(0.6, 0.6, 0.6, 1), 0.0, 4)
		for i in 3:
			_creeper(PI * 0.5 - x * (0.4 + 0.55 * i), 3.4 + 0.3 * i, at + Vector3(0.1 * i, 0.7 + 0.4 * i, 0.4), 0.14)
	_skull(Transform3D(Basis(), Vector3(0, apex + 0.15, 0.48)), 4.6)
	_spike(Vector3(0, apex + 0.9, -0.1), Vector3(0, apex + 2.5, -0.1), 0.20, STEEL, 6)
	_line([Vector3(-0.45, apex + 1.55, -0.1), Vector3(0.45, apex + 1.55, -0.1)], 0.075, STEEL, 0.0, 5)
	for i in 3:                               # steps
		_slab(Vector3(0, -0.02, 0.75 + 0.42 * i), Vector3(4.3 + 0.5 * i, 0.34 - 0.10 * i, 0.46), SLATE.lerp(PALE, 0.25 + 0.15 * i))
	for i in range(from, v.size()):
		v[i] *= k
	for i in 8:
		var a := PI * (0.06 + 0.125 * i)
		_stone(Vector3(cos(a) * 3.9, 0.12, 0.6 + sin(a) * 1.7) * k, Vector3(0.24, 0.2, 0.22) * r.randf_range(0.7, 1.5) * k, STONE, 1, 8)


# ---------------------------------------------------------------- the Rift

func _heap(kind: int, _n: int) -> void:
	_rock([0, 1, 2][kind], kind)
	for i in range(v.size()):
		v[i] *= [1.25, 1.22, 1.30][kind]
	for i in 4:                               # what the storm left in the cracks
		var a := PI * (0.15 + 0.23 * i)
		var foot := Vector3(cos(a) * 1.05, 0.05, sin(a) * 0.95)
		_shard(foot, foot * 1.25 + Vector3(0, r.randf_range(0.35, 0.8), 0), r.randf_range(0.06, 0.11), LIT, 0.55)


func _shards(_k: int, _n: int) -> void:
	for i in 13:
		var a := i * 2.399
		var far := 0.0 if i == 0 else r.randf_range(0.25, 0.85)
		var high := 2.9 if i == 0 else r.randf_range(0.7, 1.9)
		var foot := Vector3(cos(a), 0, sin(a) * 0.85) * far
		_shard(foot, foot * 1.9 + Vector3(0.12, high, 0), 0.09 + high * 0.095, LIT if i % 4 else PALE, 0.30 if i % 4 else 0.0)
	_rubble_round(1.0, 11, 0.32, SLATE)


## A piece of the plate that has come loose: flat on top, hanging in points below, with crumbs round it
func _drift(kind: int, nr: int) -> void:
	for i in 4 + kind:
		var a := i * 2.399 + nr
		var far := 0.0 if i == 0 else 0.55
		var s := r.randf_range(0.5, 0.75)
		var at := Vector3(cos(a) * far, 1.95, sin(a) * far * 0.8)
		_stone(at, Vector3(s, s * 0.45, s), PALE, 1, 9)
		_shard(at + Vector3(0, 0.1, 0), at * Vector3(0.5, 0, 0.5) + Vector3(0, r.randf_range(0.0, 0.9), 0), s * 0.72, SLATE.lerp(PALE, 0.3), 0.0)
		if i > 0:
			_shard(at + Vector3(0, -0.1, 0.25), at * Vector3(0.7, 0, 0.8) + Vector3(0, 0.95, 0.25), 0.07, LIT, 0.7)
	for i in 6:
		var a := i * 1.05 + kind
		var p := Vector3(cos(a) * 1.35, r.randf_range(0.6, 2.2), sin(a) * 1.0)
		_shard(p, p - Vector3(0, r.randf_range(0.25, 0.55), 0), r.randf_range(0.06, 0.13), SLATE.lerp(PALE, 0.4), 0.0)
