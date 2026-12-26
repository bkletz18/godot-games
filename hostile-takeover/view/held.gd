extends RefCounted
## Where hands are and what they hold: assets/art/hands.json, held.json and held_<id>.png. Without hands.json nothing is drawn
## in the hand, because the old character pictures have their sword painted in.

const Body := preload("body.gd")
const DIR := "res://assets/art/"
## Used when a picture is missing its line in held.json: grip as a share of the picture, length in metres
const SPARE := {"pipe": 1.35, "sabre": 1.4, "daggers": 0.8, "spear": 2.7, "hammer": 1.7, "ripper": 1.6, "edge": 1.75, "glaive": 2.5, "pistol": 0.55, "shotgun": 1.0, "rail": 1.35, "cannon": 1.2,
	"wrench": 1.35, "breaker": 1.82, "rivet": 0.77, "arc": 1.19, "drip": 2.43, "bonesaw": 0.92, "dart": 0.89, "needle": 1.54, "cane": 1.49, "scythe": 2.27, "shard": 0.92, "icicle": 1.26, "returner": 0.66, "launcher": 1.0,
	"cards": 0.73, "gavel": 0.96, "writ": 1.81, "ticker": 1.07, "magnum": 0.92, "bayonet": 0.99, "knuckles": 0.5, "bar": 1.09, "flamer": 1.19, "cluster": 0.86, "wrecker": 1.58, "grinder": 1.53, "cable": 2.08, "spiker": 1.15, "tube": 1.01, "flushot": 0.95, "sprayer": 0.91, "crutch": 1.85, "paddles": 0.81, "wand": 1.16, "storm": 2.34, "fan": 0.86, "mace": 1.34,
	"scales": 1.23, "contract": 0.8, "ball": 0.86, "ledger": 0.89, "case": 0.77, "skull": 1.12, "magnet": 1.16, "watch": 1.07, "vials": 0.8, "heart": 0.99, "globe": 0.81, "stormorb": 1.01}
const POLES := ["spear", "glaive", "drip", "scythe"]      # carried upright, or the tip would drag through the ground

## Copies of both files, in case an exported game leaves them out
const HANDS := {
	"front_idle": {"x": -22.3, "y": 55.4, "a": 59.2, "behind": false},
	"front_walk": {"x": -26.1, "y": 53.2, "a": 81.0, "behind": false},
	"front_windup": {"x": 8.0, "y": 119.3, "a": -158.1, "behind": false},
	"front_swing": {"x": 62.4, "y": 76.9, "a": 12.8, "behind": false},
	"front_heavy": {"x": -9.3, "y": 137.7, "a": 146.9, "behind": false},
	"front_guard": {"x": -4.8, "y": 94.2, "a": -130.7, "behind": false},
	"front_roll": {"x": -28.6, "y": 68.9, "a": 140.9, "behind": false},
	"front_down": {"x": 25.5, "y": 9.5, "a": 4.9, "behind": false},
	"back_idle": {"x": 30.8, "y": 49.4, "a": 51.5, "behind": false},
	"back_walk": {"x": 40.9, "y": 58.6, "a": 63.4, "behind": false},
	"back_windup": {"x": 1.5, "y": 122.8, "a": -15.5, "behind": true},
	"back_swing": {"x": 71.7, "y": 102.8, "a": -14.3, "behind": true},
	"back_heavy": {"x": 16.0, "y": 128.3, "a": 33.4, "behind": true},
	"back_guard": {"x": 19.0, "y": 91.9, "a": -48.5, "behind": true},
	"back_roll": {"x": 36.2, "y": 61.8, "a": 38.5, "behind": false},
	"back_down": {"x": 33.4, "y": 10.3, "a": -8.8, "behind": false}}
const HELD := {
	"pipe": {"x": 0.21, "y": 0.55, "m": 1.05},
	"sabre": {"x": 0.135, "y": 0.42, "m": 1.25},
	"daggers": {"x": 0.2, "y": 0.5, "m": 0.75},
	"spear": {"x": 0.35, "y": 0.5, "m": 2.1},
	"hammer": {"x": 0.2, "y": 0.5, "m": 1.35},
	"edge": {"x": 0.14, "y": 0.5, "m": 1.6},
	"ripper": {"x": 0.075, "y": 0.42, "m": 1.4},
	"glaive": {"x": 0.29, "y": 0.44, "m": 2.0},
	"pistol": {"x": 0.215, "y": 0.62, "m": 0.55},
	"shotgun": {"x": 0.12, "y": 0.66, "m": 1.0},
	"rail": {"x": 0.255, "y": 0.8, "m": 1.35},
	"cannon": {"x": 0.175, "y": 0.8, "m": 1.2},
	"wrench": {"x": 0.237, "y": 0.457, "m": 1.35},
	"breaker": {"x": 0.203, "y": 0.477, "m": 1.82},
	"rivet": {"x": 0.263, "y": 0.393, "m": 0.77},
	"arc": {"x": 0.157, "y": 0.487, "m": 1.19},
	"drip": {"x": 0.333, "y": 0.565, "m": 2.43},
	"bonesaw": {"x": 0.372, "y": 0.573, "m": 0.92},
	"dart": {"x": 0.227, "y": 0.475, "m": 0.89},
	"needle": {"x": 0.232, "y": 0.542, "m": 1.54},
	"cane": {"x": 0.165, "y": 0.5, "m": 1.49},
	"scythe": {"x": 0.337, "y": 0.254, "m": 2.27},
	"shard": {"x": 0.219, "y": 0.493, "m": 0.92},
	"icicle": {"x": 0.116, "y": 0.583, "m": 1.26},
	"returner": {"x": 0.197, "y": 0.5, "m": 0.66},
	"launcher": {"x": 0.189, "y": 0.481, "m": 1.0},
	"cards": {"x": 0.306, "y": 0.5, "m": 0.73},
	"gavel": {"x": 0.275, "y": 0.5, "m": 0.96},
	"writ": {"x": 0.4, "y": 0.5, "m": 1.81},
	"ticker": {"x": 0.177, "y": 0.369, "m": 1.07},
	"magnum": {"x": 0.206, "y": 0.469, "m": 0.92},
	"bayonet": {"x": 0.317, "y": 0.5, "m": 0.99},
	"knuckles": {"x": 0.521, "y": 0.5, "m": 0.5},
	"bar": {"x": 0.294, "y": 0.5, "m": 1.09},
	"flamer": {"x": 0.157, "y": 0.497, "m": 1.19},
	"cluster": {"x": 0.218, "y": 0.503, "m": 0.86},
	"wrecker": {"x": 0.203, "y": 0.469, "m": 1.58},
	"grinder": {"x": 0.211, "y": 0.512, "m": 1.53},
	"cable": {"x": 0.155, "y": 0.59, "m": 2.08},
	"spiker": {"x": 0.164, "y": 0.551, "m": 1.15},
	"tube": {"x": 0.185, "y": 0.523, "m": 1.01},
	"flushot": {"x": 0.199, "y": 0.418, "m": 0.95},
	"sprayer": {"x": 0.222, "y": 0.499, "m": 0.91},
	"crutch": {"x": 0.31, "y": 0.5, "m": 1.85},
	"paddles": {"x": 0.309, "y": 0.5, "m": 0.81},
	"wand": {"x": 0.26, "y": 0.5, "m": 1.16},
	"storm": {"x": 0.368, "y": 0.499, "m": 2.34},
	"fan": {"x": 0.302, "y": 0.5, "m": 0.86},
	"mace": {"x": 0.256, "y": 0.5, "m": 1.34},
	"scales": {"x": 0.262, "y": 0.5, "m": 1.23},
	"contract": {"x": 0.29, "y": 0.746, "m": 0.8},
	"ball": {"x": 0.269, "y": 0.5, "m": 0.86},
	"ledger": {"x": 0.291, "y": 0.601, "m": 0.89},
	"case": {"x": 0.111, "y": 0.509, "m": 0.77},
	"skull": {"x": 0.286, "y": 0.5, "m": 1.12},
	"magnet": {"x": 0.224, "y": 0.5, "m": 1.16},
	"watch": {"x": 0.273, "y": 0.539, "m": 1.07},
	"vials": {"x": 0.279, "y": 0.5, "m": 0.8},
	"heart": {"x": 0.286, "y": 0.5, "m": 0.99},
	"globe": {"x": 0.275, "y": 0.5, "m": 0.81},
	"stormorb": {"x": 0.259, "y": 0.388, "m": 1.01}}

static var _hands := {}
static var _held := {}
static var _read := false


static func _load() -> void:
	_read = true
	for q: Array in [["hands.json", _hands], ["held.json", _held]]:
		if ResourceLoader.exists(DIR + q[0]):
			var j: JSON = load(DIR + q[0])
			if j and j.data is Dictionary:
				q[1].merge(j.data, true)
	if _hands.is_empty() and ResourceLoader.exists(DIR + "held_pipe.png"):
		_hands = HANDS.duplicate()
		_held = HELD.duplicate()


static func ready() -> bool:
	if not _read:
		_load()
	return not _hands.is_empty()


## side "front" or "back". {"x","y" pixels from the middle of the bottom edge, y up,"a" degrees, positive points down,"behind"}
static func hand(side: String, pose: String) -> Dictionary:
	var h: Dictionary = _hands.get(side + "_" + pose, _hands.get(side + "_idle", {}))
	return h


## {"x","y" grip as a share of the picture, from its top left,"m" metres long}
static func item(id: String) -> Dictionary:
	var d := {"x": 0.12, "y": 0.5, "m": SPARE.get(id, 1.3)}
	d.merge(_held.get(id, _held.get(Gear.twin(id), {})), true)
	return d


static var _solid := {}


## The weapon for a true body's hand: assets/bodies/arm-<id>.res (tools/anim/arms.py), or its picture with thickness if it has none.
static func solid(id: String) -> ArrayMesh:
	if not _solid.has(id):
		var path := "res://assets/bodies/arm-%s.res" % id
		_solid[id] = load(path) if ResourceLoader.exists(path) else _thick(id)
	return _solid[id]


## The picture of a weapon with thickness, for a true body's hand: thickest in the middle of each part, thin at its edges.
## Laid out like a card (x -0.5..0.5, y 0..1), z in widths of the card, so everything that hangs on a card hangs on this too.
static func _thick(id: String) -> ArrayMesh:
	var im := Art.tex("held_" + id).get_image()
	if im.is_compressed():
		im.decompress()
	var w := im.get_width()
	var h := im.get_height()
	var far := PackedFloat32Array()            # pixels from each picture point to the nearest empty one
	far.resize((w + 2) * (h + 2))
	for y in h:
		for x in w:
			far[(y + 1) * (w + 2) + x + 1] = 99.0 if im.get_pixel(x, y).a >= 0.5 else 0.0
	for turn in 2:
		for k in range(w + 3, far.size() - w - 3):
			var i := k if turn == 0 else far.size() - 1 - k
			var s := -1 if turn == 0 else 1
			far[i] = minf(far[i], minf(minf(far[i + s], far[i + s * (w + 2)]) + 1.0, minf(far[i + s * (w + 3)], far[i + s * (w + 1)]) + 1.4))
	var most := maxf(3.0, 0.05 / float(item(id).m) * w)       # half the thickness, at most: five centimetres
	var thick := func(x: int, y: int) -> float:             # at a corner between four picture points
		var i := y * (w + 2) + x
		var least := minf(minf(far[i], far[i + 1]), minf(far[i + w + 2], far[i + w + 3]))
		if least <= 0.0:
			return 0.4
		return minf(most, 0.6 + 1.1 * sqrt((far[i] + far[i + 1] + far[i + w + 2] + far[i + w + 3]) * 0.25 * most) * 0.6)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var put := func(x: int, y: int, side: float) -> void:
		var z: float = thick.call(x, y)
		var n := Vector3(float(thick.call(maxi(x - 1, 0), y)) - float(thick.call(mini(x + 1, w), y)), float(thick.call(x, mini(y + 1, h))) - float(thick.call(x, maxi(y - 1, 0))), 1.2 * side)
		st.set_normal((n * Vector3(1, 1, 1)).normalized())
		st.set_uv(Vector2(clampf(x, 0.5, w - 0.5) / w, clampf(y, 0.5, h - 0.5) / h))
		st.add_vertex(Vector3(float(x) / w - 0.5, 1.0 - float(y) / h, z * side / w))
	for y in h:
		for x in w:
			var i := (y + 1) * (w + 2) + x + 1
			if far[i] <= 0.0:
				continue
			for side: float in [1.0, -1.0]:
				for c: Vector2i in ([Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)] if side > 0.0 else [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]):
					put.call(x + c.x, y + c.y, side)
			for e: Array in [[-1, Vector2i(0, 0), Vector2i(0, 1)], [1, Vector2i(1, 1), Vector2i(1, 0)], [-w - 2, Vector2i(1, 0), Vector2i(0, 0)], [w + 2, Vector2i(0, 1), Vector2i(1, 1)]]:      # the rim between the two sides
				if far[i + int(e[0])] <= 0.0:
					for q: Array in [[e[1], 1.0], [e[2], 1.0], [e[2], -1.0], [e[1], 1.0], [e[2], -1.0], [e[1], -1.0]]:
						put.call(x + q[0].x, y + q[0].y, q[1])
	st.index()
	return st.commit()


static func solid_material(id: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if ResourceLoader.exists("res://assets/bodies/arm-%s.res" % id):
		m.shader = preload("body_arm.gdshader")
		m.set_shader_parameter("skin", Body.strip())
		m.set_shader_parameter("shine", 1.2)
	else:
		m.shader = preload("body_held.gdshader")
		m.set_shader_parameter("skin", Art.tex("held_" + id))
	m.set_shader_parameter("bright", 1.25)
	m.set_shader_parameter("lift", 0.16)
	var line := ShaderMaterial.new()
	line.shader = preload("body_held_line.gdshader")
	m.next_pass = line
	return m
