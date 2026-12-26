extends RefCounted
## What stands in the town (view/town.gd): white marble and gold over the clouds, made of the same parts as the company's own buildings.
## Sizes in picture metres, see model_kit.gd. The tiles are the town's own: tools/town_tiles.py.
## model_shapes.gd asks for these: build("town_...") there, and test/models_bake.gd saves them like the rest.

const Kit := preload("model_kit.gd")
const TILES := "res://assets/models/town_tiles.json"
const WARM := Color(1.0, 0.72, 0.36)
const MINT := Color(0.45, 1.0, 0.7)
const GOLD := Color(1.0, 0.82, 0.48)
const TURNED := {"town_forge": 20.0, "town_stall": -20.0, "town_clinic": 24.0, "town_pawn": -24.0, "town_canteen": -14.0, "town_stamp": 0.0, "town_lamp": 0.0, "town_desk": 14.0, "town_house": 0.0,
	"town_statue": 0.0, "town_gate": 0.0, "town_isle": 0.0, "town_spire": 0.0, "town_bridge": 0.0, "town_tree": 0.0, "town_urn": 0.0, "town_folk": 0.0, "town_booth": 0.0, "town_bed": 0.0, "town_quarter": 0.0, "town_wing": 0.0, "town_raven": 0.0}


static func build(k: Kit, kind: String, level: int, real: Array) -> void:
	match kind:
		"town_forge": _forge(k, real)
		"town_stall": _stall(k, real)
		"town_clinic": _clinic(k, real)
		"town_pawn": _pawn(k, real)
		"town_canteen": _canteen(k, real)
		"town_stamp": _stamp(k, real)
		"town_lamp": _lamp(k, real)
		"town_desk": _desk(k, real)
		"town_house": _house(k, level, real)
		"town_statue": _statue(k, level)
		"town_gate": _gate(k, real)
		"town_isle": _isle(k)
		"town_spire": _spire(k, level)
		"town_bridge": _bridge(k)
		"town_tree": _tree(k, level)
		"town_urn": _urn(k)
		"town_folk": _folk(k, level)
		"town_booth": _booth(k, level, real)
		"town_bed": _bed(k, level)
		"town_quarter": _quarter(k, level)
		"town_wing": _wing(k)
		"town_raven": _raven(k, level)


# ---------------------------------------------------------------- the parts temples are made of

## Steps all round, h high, on which something stands
static func _steps(k: Kit, w: float, d: float, h := 0.3, n := 2, z := 0.0) -> void:
	for i in n:
		var out := 0.28 * (n - 1 - i)
		k.box(Vector3(0, h * i / n, z), Vector3(w + out * 2, h / n, d + out * 2), "marble", "marble", {"noshade": 1})


static func _column(k: Kit, p: Vector3, h: float, r := 0.17) -> void:
	k.box(p, Vector3(r * 2.7, 0.1, r * 2.7), "marble", "marble", {"noshade": 1})
	k.can(p + Vector3(0, 0.1, 0), r * 1.15, 0.08, "marble", "", 9, r)
	k.can(p + Vector3(0, 0.18, 0), r, h - 0.42, "flute", "", 9, r * 0.86)
	k.can(p + Vector3(0, 0.62, 0), r * 1.06, 0.06, "gold", "", 9)
	k.can(p + Vector3(0, h - 0.42, 0), r * 0.95, 0.12, "frieze", "", 9, r * 1.08)
	k.can(p + Vector3(0, h - 0.24, 0), r * 0.9, 0.14, "gold", "", 9, r * 1.3)
	k.box(p + Vector3(0, h - 0.1, 0), Vector3(r * 2.8, 0.1, r * 2.8), "marble", "marble", {"noshade": 1})


## A beam with a gold line and small teeth, on top of columns or walls
static func _beam(k: Kit, p: Vector3, w: float, d: float, h := 0.34) -> void:
	k.box(p, Vector3(w, h, d), "cornice", "marble", {"fits": false, "low": true})
	k.box(p + Vector3(0, h, 0), Vector3(w + 0.22, 0.09, d + 0.22), "marble", "marble", {"low": true, "noshade": 1})


## The gable roof of a temple: p is the middle of its foot
static func _roof(k: Kit, p: Vector3, w: float, d: float, h: float, tile := "ashlar") -> void:
	var a := p + Vector3(-w * 0.5, 0, d * 0.5)
	var b := p + Vector3(w * 0.5, 0, d * 0.5)
	var t := p + Vector3(0, h, d * 0.5)
	var back := Vector3(0, 0, -d)
	k.tri(t, b, a, "marble")
	var g := Vector3(0, 0, 0.05)          # a gold triangle inside the gable, and a disc in it
	k.tri(t + g - Vector3(0, h * 0.24, 0), b + g + Vector3(-w * 0.13, h * 0.12, 0), a + g + Vector3(w * 0.13, h * 0.12, 0), "gold")
	k.tri(t + g * 1.4 - Vector3(0, h * 0.34, 0), b + g * 1.4 + Vector3(-w * 0.185, h * 0.17, 0), a + g * 1.4 + Vector3(w * 0.185, h * 0.17, 0), "marble")
	k.quad(t + back, t, a, a + back, tile, false, false)
	k.quad(t, t + back, b + back, b, tile, false, false)
	if h > 0.8:
		_face(k, p + Vector3(0, h * 0.14, d * 0.5 + 0.09), h * 0.42, h * 0.42, "plaque")
	for q: Array in [[a, t], [t, b]]:     # the rim along the slope
		k.bar(q[0] + Vector3(0, 0.05, 0.04), q[1] + Vector3(0, 0.05, 0.04), 0.13, "marble")
	k.bar(t + Vector3(0, 0.03, 0), t + back + Vector3(0, 0.03, 0), 0.1, "gold")
	k.can(t + Vector3(0, 0.05, -0.05), 0.09, 0.2, "gold", "", 7, 0.02)
	k.block(p + Vector3(0, h * 0.35, 0), Vector3(w * 0.36, h * 0.35, d * 0.5))


static func _dome(k: Kit, p: Vector3, r: float, h: float, tile := "domegold", n := 14) -> void:
	k.can(p, r * 1.06, 0.1, "marble", "marble", n)
	k.dome(p + Vector3(0, 0.1, 0), r, h, tile, n, 4)
	k.can(p + Vector3(0, h + 0.06, 0), r * 0.14, 0.14 + r * 0.1, "marble", "", 7)
	k.dome(p + Vector3(0, h + 0.2 + r * 0.1, 0), r * 0.15, r * 0.16, "gold", 7)
	k.can(p + Vector3(0, h + 0.2 + r * 0.22, 0), 0.035, 0.35 + r * 0.2, "gold", "", 5, 0.01)
	k.block(p + Vector3(0, h * 0.4, 0), Vector3(r * 0.7, h * 0.4, r * 0.7))


## A wall w wide and h high with one round-headed opening, as thick as `deep`. p: the middle of its foot, at the front. y of the opening's shoulders in `up`
static func _arch(k: Kit, p: Vector3, w: float, h: float, deep: float, half: float, up: float, tile := "marble", inside := "marble", n := 8) -> void:
	var rise := half * 0.8
	var l := []
	for i in n + 1:
		var a := PI - PI * i / n
		l.append(p + Vector3(cos(a) * half, up + sin(a) * rise, 0))
	var top := p.y + h
	var back := Vector3(0, 0, -deep)
	for s: float in [-1.0, 1.0]:          # the pillars
		var x0 := p.x + (-w * 0.5 if s < 0.0 else half)
		var x1 := p.x + (-half if s < 0.0 else w * 0.5)
		k.quad(Vector3(x0, p.y + up, p.z), Vector3(x1, p.y + up, p.z), Vector3(x1, p.y, p.z), Vector3(x0, p.y, p.z), tile, false, false)
		k.block(Vector3((x0 + x1) * 0.5, p.y + h * 0.5, p.z - deep * 0.5), Vector3((x1 - x0) * 0.5, h * 0.5, deep * 0.5))
	k.quad(Vector3(p.x - w * 0.5, top, p.z), Vector3(p.x - half, top, p.z), Vector3(p.x - half, p.y + up, p.z), Vector3(p.x - w * 0.5, p.y + up, p.z), tile, false, false)
	k.quad(Vector3(p.x + half, top, p.z), Vector3(p.x + w * 0.5, top, p.z), Vector3(p.x + w * 0.5, p.y + up, p.z), Vector3(p.x + half, p.y + up, p.z), tile, false, false)
	for i in n:                           # what is over the curve, and the curve's own underside
		var a: Vector3 = l[i]
		var b: Vector3 = l[i + 1]
		k.quad(Vector3(a.x, top, p.z), Vector3(b.x, top, p.z), b, a, tile, false, false)
		k.quad(a, b, b + back, a + back, inside, false, false)
	k.quad(p + Vector3(-half, up, 0), p + Vector3(-half, up, 0) + back, p + Vector3(-half, 0, 0) + back, p + Vector3(-half, 0, 0), inside, false, false)
	k.quad(p + Vector3(half, up, 0) + back, p + Vector3(half, up, 0), p + Vector3(half, 0, 0), p + Vector3(half, 0, 0) + back, inside, false, false)
	k.quad(p + Vector3(-w * 0.5, h, 0) + back, p + Vector3(-w * 0.5, h, 0), p + Vector3(-w * 0.5, 0, 0), p + Vector3(-w * 0.5, 0, 0) + back, tile, false, false)
	k.quad(p + Vector3(w * 0.5, h, 0), p + Vector3(w * 0.5, h, 0) + back, p + Vector3(w * 0.5, 0, 0) + back, p + Vector3(w * 0.5, 0, 0), tile, false, false)
	k.quad(p + Vector3(-w * 0.5, h, 0) + back, p + Vector3(w * 0.5, h, 0) + back, p + Vector3(w * 0.5, h, 0), p + Vector3(-w * 0.5, h, 0), "marble", false, false)


## A raised band that follows an arch
static func _band(k: Kit, p: Vector3, half: float, up: float, wide: float, tile := "gold", n := 12) -> void:
	for i in n:
		var a := PI - PI * i / n
		var b := PI - PI * (i + 1) / n
		var q := func(t: float, r: float) -> Vector3: return p + Vector3(cos(t) * r, up + sin(t) * r * 0.8, 0)
		k.quad(q.call(a, half + wide), q.call(b, half + wide), q.call(b, half), q.call(a, half), tile, false, false)
	for s: float in [-1.0, 1.0]:
		var x := half * s if s > 0.0 else -half - wide
		k.quad(p + Vector3(x, up, 0), p + Vector3(x + wide, up, 0), p + Vector3(x + wide, 0, 0), p + Vector3(x, 0, 0), tile, false, false)


static func _bush(k: Kit, p: Vector3, r: float, tile := "bloom") -> void:
	k.dome(p, r, r * 0.8, tile, 8, 3)
	k.dome(p + Vector3(r * 0.7, 0, r * 0.25), r * 0.62, r * 0.55, tile, 7, 2)
	k.dome(p + Vector3(-r * 0.65, 0, r * 0.3), r * 0.55, r * 0.5, "bush", 7, 2)


static func _pot(k: Kit, p: Vector3, s := 1.0) -> void:
	k.can(p, 0.16 * s, 0.1 * s, "marble", "", 8, 0.1 * s)
	k.can(p + Vector3(0, 0.1, 0) * s, 0.1 * s, 0.3 * s, "marble", "", 9, 0.3 * s)
	k.can(p + Vector3(0, 0.4, 0) * s, 0.33 * s, 0.07 * s, "gold", "bush", 9)
	k.dome(p + Vector3(0, 0.45, 0) * s, 0.3 * s, 0.28 * s, "bloom", 8, 2)


## A bowl with fire on a column or on the ground
static func _fire(k: Kit, p: Vector3, s := 1.0) -> void:
	k.can(p, 0.08 * s, 0.16 * s, "gold", "", 8, 0.27 * s)
	k.can(p + Vector3(0, 0.16, 0) * s, 0.27 * s, 0.05 * s, "gold", "amber", 8)
	k.move = Kit.FLICK
	k.pivot = p + Vector3(0, 0.2, 0) * s
	k.both(p + Vector3(-0.2, 0.75, 0.02) * s, p + Vector3(0.2, 0.75, 0.02) * s, p + Vector3(0.2, 0.2, 0.02) * s, p + Vector3(-0.2, 0.2, 0.02) * s, "flame", true)
	k.move = Kit.STILL
	k.halo(p + Vector3(0, 0.45, 0.1) * s, 0.9 * s, Color(WARM, 0.55))


static func _bottle(k: Kit, p: Vector3, tile: String, h := 0.3) -> void:
	k.can(p, 0.08, h * 0.65, tile, "", 6)
	k.can(p + Vector3(0, h * 0.65, 0), 0.08, h * 0.15, tile, "", 6, 0.03)
	k.can(p + Vector3(0, h * 0.8, 0), 0.035, h * 0.2, "gold", "gold", 5)


static func _crate(k: Kit, p: Vector3, s: float, yaw := 0.0) -> void:
	var keep := k.at
	k.at = k.on(p, yaw)
	k.box(Vector3.ZERO, Vector3(s, s * 0.9, s), "wood", "wood")
	k.at = keep


## Cloth over a counter, in stripes, from high at the back to low at the front
static func _awning(k: Kit, a: Vector3, w: float, deep: float, drop: float, tiles: Array, n := 7) -> void:
	for i in n:
		var x0 := a.x + w * i / n
		var x1 := a.x + w * (i + 1) / n
		var tile: String = tiles[i % tiles.size()]
		var f := Vector3(0, -drop, deep)
		k.quad(Vector3(x0, a.y, a.z), Vector3(x1, a.y, a.z), Vector3(x1, a.y, a.z) + f, Vector3(x0, a.y, a.z) + f, tile, true, false)
		k.quad(Vector3(x0, a.y, a.z) + f, Vector3(x1, a.y, a.z) + f, Vector3(x1, a.y - 0.24, a.z) + f, Vector3(x0, a.y - 0.24, a.z) + f, tile, false, false)
		k.tri(Vector3(x0, a.y - 0.24, a.z) + f, Vector3(x1, a.y - 0.24, a.z) + f, Vector3((x0 + x1) * 0.5, a.y - 0.4, a.z) + f, tile)
	k.bar(a + Vector3(0, -drop - 0.24, deep + 0.01), a + Vector3(w, -drop - 0.24, deep + 0.01), 0.035, "gold")


# ---------------------------------------------------------------- what is hung, carved and lit on them

## A torn cloth with a sign, from a gold rod. p: the middle of the rod
static func _flag(k: Kit, p: Vector3, w: float, h: float, tile := "flagred") -> void:
	k.bar(p + Vector3(-w * 0.62, 0.03, 0.06), p + Vector3(w * 0.62, 0.03, 0.06), 0.06, "gold")
	for x: float in [-0.62, 0.62]:
		k.can(p + Vector3(w * x, -0.03, 0.06), 0.06, 0.12, "gold", "gold", 5)
	k.move = Kit.SWING
	k.pivot = p
	k.both(p + Vector3(-w * 0.5, 0, 0.08), p + Vector3(w * 0.5, 0, 0.08), p + Vector3(w * 0.5, -h, 0.1), p + Vector3(-w * 0.5, -h, 0.1), tile, true)
	k.move = Kit.STILL


## A flat picture on a wall that looks to the front, w by h, p: the middle of its foot
static func _face(k: Kit, p: Vector3, w: float, h: float, tile: String) -> void:
	k.quad(p + Vector3(-w * 0.5, h, 0), p + Vector3(w * 0.5, h, 0), p + Vector3(w * 0.5, 0, 0), p + Vector3(-w * 0.5, 0, 0), tile, true, false)


## A band of carving along a wall
static func _carve(k: Kit, p: Vector3, w: float, h := 0.5) -> void:
	var n := maxi(1, roundi(w / (h * 2.0)))
	for i in n:
		_face(k, p + Vector3(w * ((i + 0.5) / n - 0.5), 0, 0), w / n, h, "frieze")


## A stepped pier against a wall, with a point on top
static func _pier(k: Kit, p: Vector3, h: float, w := 0.42) -> void:
	k.box(p, Vector3(w, h * 0.45, w * 1.7), "ashlar", "marble", {"noshade": 1})
	k.box(p + Vector3(0, h * 0.45, -w * 0.2), Vector3(w * 0.86, h * 0.4, w * 1.2), "ashlar", "marble", {"noshade": 1})
	_face(k, p + Vector3(0, h * 0.12, w * 0.86), w * 0.72, h * 0.27, "niche")
	_needle(k, p + Vector3(0, h * 0.85, -w * 0.2), w * 0.36, h * 0.3)


## Candles of different heights, melted together
static func _candles(k: Kit, p: Vector3, n := 4, s := 1.0) -> void:
	for i in n:
		var q := p + Vector3(cos(i * 2.4) * 0.13, 0, sin(i * 2.4) * 0.1) * s * (0.4 + 0.2 * i)
		var h: float = [0.34, 0.2, 0.27, 0.14, 0.23][i % 5] * s
		k.can(q, 0.055 * s, h, "silk", "silk", 5, 0.042 * s)
		k.box(q + Vector3(0, h, 0), Vector3(0.035, 0.09, 0.035) * s, "amber", "amber", {"noshade": 1})
	k.halo(p + Vector3(0, 0.34, 0.08) * s, 0.5 * s, Color(WARM, 0.5))


## A lantern on a chain, long: the chain's length
static func _lantern(k: Kit, p: Vector3, long := 0.5, s := 1.0) -> void:
	k.move = Kit.SWING
	k.pivot = p
	k.both(p + Vector3(-0.05, 0, 0), p + Vector3(0.05, 0, 0), p + Vector3(0.05, -long, 0), p + Vector3(-0.05, -long, 0), "chain")
	var q := p - Vector3(0, long + 0.34 * s, 0)
	k.can(q, 0.1 * s, 0.24 * s, "amber", "", 6, 0.13 * s)
	k.can(q + Vector3(0, 0.24 * s, 0), 0.17 * s, 0.13 * s, "gold", "", 6, 0.03)
	k.can(q - Vector3(0, 0.05 * s, 0), 0.05 * s, 0.06 * s, "gold", "", 6, 0.12 * s)
	k.move = Kit.STILL
	k.halo(q + Vector3(0, 0.12, 0.12) * s, 0.75 * s, Color(WARM, 0.5))


## A shop sign on an iron arm: a black board with the star, and something in front of it that says what is sold here
static func _sign(k: Kit, p: Vector3, reach := 0.8) -> void:
	k.bar(p, p + Vector3(0, 0, reach), 0.07, "beam")
	k.bar(p - Vector3(0, 0.4, 0), p + Vector3(0, 0, reach * 0.6), 0.05, "beam")
	var q := p + Vector3(0, -0.12, reach * 0.8)
	for x: float in [-0.3, 0.3]:
		k.both(q + Vector3(x - 0.04, 0.12, 0), q + Vector3(x + 0.04, 0.12, 0), q + Vector3(x + 0.04, -0.1, 0), q + Vector3(x - 0.04, -0.1, 0), "chain")
	k.box(q + Vector3(0, -0.92, 0), Vector3(0.86, 0.84, 0.08), "dark", "gold", {"noshade": 1})
	_face(k, q + Vector3(0, -0.9, 0.05), 0.8, 0.8, "plaque")


static func _skull(k: Kit, p: Vector3, s := 1.0) -> void:
	k.box(p, Vector3(0.12, 0.07, 0.12) * s, "ceramic", "", {"noshade": 1})
	k.dome(p + Vector3(0, 0.06, -0.02) * s, 0.12 * s, 0.13 * s, "ceramic", 7, 2)
	for x: float in [-0.045, 0.045]:
		k.box(p + Vector3(x, 0.07, 0.075) * s, Vector3(0.045, 0.05, 0.03) * s, "dark", "dark", {"noshade": 1})


# ---------------------------------------------------------------- the shops

## Ingot's: an open temple with the fire where the altar was
static func _forge(k: Kit, real: Array) -> void:
	_steps(k, 6.2, 4.4, 0.36, 3)
	k.box(Vector3(0, 0.36, -1.7), Vector3(5.6, 2.5, 0.5), "ashlar", "marble")
	for x: float in [-2.55, 2.55]:
		k.box(Vector3(x, 0.36, -0.9), Vector3(0.45, 2.5, 1.2), "ashlar", "marble")
	for x: float in [-2.5, -1.35, 1.35, 2.5]:
		_column(k, Vector3(x, 0.36, 1.5), 2.5, 0.2)
	_beam(k, Vector3(0, 2.86, -0.1), 5.8, 3.7, 0.36)
	_roof(k, Vector3(0, 3.3, -0.1), 6.1, 3.9, 1.1, "terra")
	k.box(Vector3(0, 2.8, -2.5), Vector3(2.6, 3.6, 1.8), "ashlar", "marble")          # the chimney is a tower
	k.box(Vector3(0, 3.6, -1.58), Vector3(1.3, 2.3, 0.05), "gothic", "", {"fit": true})
	_beam(k, Vector3(0, 6.4, -2.5), 2.8, 2.0, 0.3)
	_fire(k, Vector3(0, 6.8, -2.5), 2.6)
	k.puff(Vector3(0, 8.2, -2.5), "smoke")
	for q: Vector2 in [Vector2(-1.2, -1.7), Vector2(1.2, -1.7)]:
		_needle(k, Vector3(q.x, 6.79, q.y), 0.2, 1.7)
	for x: float in [-2.8, 2.8]:
		_needle(k, Vector3(x, 3.3, 1.6), 0.2, 1.7)
	# the hearth, seen between the two middle columns
	k.box(Vector3(0, 0.36, -0.7), Vector3(1.9, 0.85, 1.2), "ashlar", "dark")
	k.box(Vector3(0, 0.5, -0.09), Vector3(1.2, 0.5, 0.05), "amber", "", {"noshade": 1})
	k.move = Kit.FLICK
	k.pivot = Vector3(0, 1.2, -0.5)
	for x: float in [-0.45, 0.0, 0.45]:
		k.both(Vector3(x - 0.35, 2.2 - absf(x), -0.5), Vector3(x + 0.35, 2.2 - absf(x), -0.5), Vector3(x + 0.35, 1.2, -0.5), Vector3(x - 0.35, 1.2, -0.5), "flame", true)
	k.move = Kit.STILL
	k.halo(Vector3(0, 1.5, -0.2), 2.2, Color(1.0, 0.55, 0.2, 0.8))
	k.lamp(Vector3(0, 1.5, 0.2), Color(1.0, 0.5, 0.2), 1.7, 4.0)
	k.puff(Vector3(0, 1.8, -0.3), "sparks")
	_sign(k, Vector3(2.5, 2.75, 1.65), 0.9)
	for x: float in [-1.9, 1.9]:
		_flag(k, Vector3(x, 2.75, 1.72), 0.62, 1.5, "flagred")
	for i in 4:                           # shields and blades on the back wall
		var x: float = [-2.0, -1.35, 1.35, 2.0][i]
		k.can(Vector3(x, 1.5, -1.42), 0.03, 0.02, "gold", "", 5)
		_face(k, Vector3(x, 1.35, -1.42), 0.5, 0.5, "plaque")
		k.bar(Vector3(x - 0.26, 2.5, -1.4), Vector3(x + 0.26, 1.95, -1.4), 0.06, "steelflat")
		k.bar(Vector3(x + 0.26, 2.5, -1.4), Vector3(x - 0.26, 1.95, -1.4), 0.06, "steelflat")
	for x: float in [-0.9, 0.9]:
		_lantern(k, Vector3(x, 2.86, 1.4), 0.45, 0.9)
	for i in 6:                           # bars of gold and steel, stacked
		k.box(Vector3(-2.75 + 0.24 * (i % 3), 0.11 * (i / 3), 2.2 + 0.05 * (i / 3)), Vector3(0.2, 0.1, 0.42), "gold" if i % 2 else "steelflat", "gold" if i % 2 else "steelflat", {"noshade": 1})
	k.box(Vector3(-1.05, 0.36, 0.75), Vector3(0.7, 0.28, 0.42), "ashlar", "dark", {"noshade": 1})          # coals
	for i in 5:
		k.box(Vector3(-1.3 + 0.12 * i, 0.62, 0.68 + 0.09 * (i % 2)), Vector3(0.1, 0.08, 0.1), "amber" if i % 2 else "dark", "amber" if i % 2 else "dark", {"noshade": 1})
	k.bar(Vector3(-1.5, 0.72, 2.45), Vector3(-2.2, 0.84, 2.6), 0.06, "wood")          # a hammer left on the anvil
	k.box(Vector3(-2.2, 0.78, 2.6), Vector3(0.16, 0.14, 0.26), "steelflat", "steelflat", {"noshade": 1})
	_carve(k, Vector3(0, 2.92, 1.77), 5.8, 0.28)
	# the anvil on its block, swords on a rack, a barrel of water
	k.can(Vector3(-1.9, 0, 2.55), 0.32, 0.45, "wood", "wood", 9)
	k.box(Vector3(-1.9, 0.45, 2.55), Vector3(0.3, 0.14, 0.24), "steelflat", "steelflat", {"noshade": 1})
	k.box(Vector3(-1.9, 0.59, 2.55), Vector3(0.75, 0.18, 0.28), "steelflat", "steelflat")
	k.can(Vector3(2.6, 0, 2.5), 0.3, 0.62, "wood", "water", 9)
	k.box(Vector3(1.55, 0, 2.6), Vector3(1.1, 0.12, 0.3), "wood", "wood")
	for i in 4:
		k.bar(Vector3(1.15 + i * 0.27, 0.1, 2.6), Vector3(1.15 + i * 0.27, 1.15, 2.5), 0.07, "steelflat" if i % 2 else "gold")
	real.append([Vector3(0.0, 1.6, 2.2), Color(1.0, 0.55, 0.25), 2.6, 10.0])


## Miss Margin's: three arches, a blue dome, and everything she has in them
static func _stall(k: Kit, real: Array) -> void:
	_steps(k, 6.2, 4.0, 0.24, 2)
	k.box(Vector3(0, 0.24, -1.5), Vector3(5.8, 2.6, 0.5), "ashlar", "marble")
	for i in 3:
		_arch(k, Vector3(-1.93 + 1.93 * i, 0.24, 0.6), 1.93, 2.6, 0.45, 0.74, 1.45)
		_band(k, Vector3(-1.93 + 1.93 * i, 0.24, 0.63), 0.74, 1.45, 0.09)
	for i in 4:
		_column(k, Vector3(-2.9 + 1.93 * i, 0.24, 0.85), 2.6, 0.13)
	_beam(k, Vector3(0, 2.84, -0.45), 6.1, 2.7, 0.32)
	k.can(Vector3(0, 3.25, -0.5), 1.25, 0.5, "arcade", "marble", 14, -1.0, 0.0)
	_dome(k, Vector3(0, 3.75, -0.5), 1.2, 1.05, "domeblue")
	for x: float in [-2.4, 2.4]:
		_dome(k, Vector3(x, 3.25, -0.2), 0.42, 0.42, "domegold", 9)
	for x: float in [-3.0, -1.0, 1.0, 3.0]:
		_needle(k, Vector3(x, 3.2, 0.75), 0.17, 1.4)
	for y: float in [0.95, 1.5]:          # wares on shelves behind the arches
		k.box(Vector3(0, y, -0.6), Vector3(5.2, 0.07, 0.35), "wood", "wood", {"noshade": 1})
		for i in 11:
			var x := -2.4 + i * 0.48
			match (i + int(y * 2.0)) % 4:
				0: _bottle(k, Vector3(x, y + 0.07, -0.55), ["amber", "blue", "red"][i % 3], 0.34)
				1: k.box(Vector3(x, y + 0.07, -0.55), Vector3(0.26, 0.2, 0.22), "gold", "gold", {"noshade": 1})
				2: k.can(Vector3(x, y + 0.07, -0.55), 0.1, 0.26, "domeblue", "gold", 8)
				_: k.box(Vector3(x, y + 0.07, -0.55), Vector3(0.18, 0.3, 0.16), "silkgold", "", {"noshade": 1})
	k.lamp(Vector3(0, 1.8, -0.1), WARM, 1.2, 3.4)
	_sign(k, Vector3(-2.9, 2.75, 1.0), 1.0)
	for x: float in [-0.97, 0.97]:
		_lantern(k, Vector3(x, 2.3, 1.2), 0.25, 0.85)
	_carve(k, Vector3(0, 2.9, 0.92), 6.0, 0.26)
	_face(k, Vector3(0, 0.03, 2.11), 0.7, 0.68, "panel")
	for x: float in [-1.0, 1.0]:
		_face(k, Vector3(x, 0.08, 2.11), 0.9, 0.55, "frieze")
	for i in 5:                           # rolled carpets against the wall
		k.can(Vector3(2.35 + 0.17 * (i % 3), 0, 1.2 + 0.14 * (i / 3)), 0.09, 0.95 + 0.1 * (i % 3), ["clothred", "clothgold", "clothink"][i % 3], "gold", 7)
	k.bar(Vector3(0.42, 0.83, 1.85), Vector3(0.42, 1.28, 1.85), 0.04, "gold")          # scales, never level
	k.bar(Vector3(0.2, 1.3, 1.85), Vector3(0.64, 1.18, 1.85), 0.035, "gold")
	k.can(Vector3(0.2, 1.08, 1.85), 0.03, 0.04, "gold", "amber", 7, 0.1)
	k.can(Vector3(0.64, 0.95, 1.85), 0.03, 0.04, "gold", "", 7, 0.1)
	_skull(k, Vector3(-1.3, 0.83, 1.9), 1.1)
	_candles(k, Vector3(1.35, 0.83, 1.8), 3, 0.8)
	k.box(Vector3(-1.75, 0, 2.2), Vector3(0.7, 0.34, 0.42), "wood", "dark")          # the chest of finds
	k.box(Vector3(-1.75, 0.34, 2.0), Vector3(0.7, 0.3, 0.07), "wood", "gold", {"noshade": 1})
	for i in 7:
		k.box(Vector3(-2.0 + 0.085 * i, 0.33, 2.16 + 0.07 * (i % 3)), Vector3(0.08, 0.05 + 0.03 * (i % 2), 0.08), ["amber", "gold", "red"][i % 3], ["amber", "gold", "red"][i % 3], {"noshade": 1})
	# the counter, a coin and an open chest
	k.box(Vector3(0.0, 0, 1.85), Vector3(2.9, 0.75, 0.5), "marble", "marble")
	k.box(Vector3(0.0, 0.75, 1.85), Vector3(3.1, 0.08, 0.66), "gold", "marble", {"low": true})
	for i in 3:
		k.can(Vector3(0.9 + 0.17 * i, 0.83, 1.85 + 0.08 * (i % 2)), 0.07, 0.08 + 0.07 * i, "amber", "amber", 7)
	k.box(Vector3(-0.9, 0.83, 1.8), Vector3(0.44, 0.24, 0.34), "wood", "amber")
	k.box(Vector3(0.0, 0.83, 1.85), Vector3(0.6, 0.05, 0.4), "silkblue", "silkblue")
	_awning(k, Vector3(-2.9, 2.35, 0.95), 5.8, 0.9, 0.35, ["tentink", "tentink", "tentbone"], 13)
	_crate(k, Vector3(2.4, 0, 1.75), 0.55, 0.3)
	_pot(k, Vector3(-2.5, 0, 1.9), 1.1)
	real.append([Vector3(0.0, 1.8, 2.2), WARM, 2.0, 9.0])


## Dr. Copay's: a round temple. Its dome is a capsule, half white and half red
static func _clinic(k: Kit, real: Array) -> void:
	for i in 3:
		k.can(Vector3(0, 0.12 * i, 0), 2.45 - 0.22 * i, 0.12, "marble", "marble", 18)
	k.can(Vector3(0, 0.36, 0), 1.25, 2.2, "ashlar", "", 16)
	for i in 10:
		var a := TAU * (i + 0.5) / 10.0
		_column(k, Vector3(sin(a) * 1.75, 0.36, cos(a) * 1.75), 2.2, 0.15)
	k.can(Vector3(0, 2.56, 0), 2.0, 0.34, "marble", "marble", 18)
	k.can(Vector3(0, 2.66, 0), 2.03, 0.08, "gold", "", 18)
	k.can(Vector3(0, 2.9, 0), 1.4, 0.75, "domewhite", "", 16)
	k.can(Vector3(0, 3.18, 0), 1.44, 0.12, "gold", "", 16)
	k.can(Vector3(0, 3.65, 0), 1.4, 0.3, "domered", "", 16)
	k.dome(Vector3(0, 3.95, 0), 1.4, 1.1, "domered", 16, 5)
	for i in 10:
		var a := TAU * i / 10.0
		_needle(k, Vector3(sin(a) * 1.85, 2.9, cos(a) * 1.85), 0.12, 0.75)
	var keep := k.at
	k.at = Transform3D(Basis(), k.at.origin)      # the door and the window look at you
	k.box(Vector3(-0.1, 0.36, 1.2), Vector3(0.95, 1.5, 0.12), "gothic", "marble", {"fit": true})
	k.box(Vector3(0, 2.62, 2.02), Vector3(0.6, 0.18, 0.1), "tealbar", "tealbar", {"noshade": 1})      # a green cross
	k.box(Vector3(0, 2.44, 2.02), Vector3(0.18, 0.54, 0.1), "tealbar", "tealbar", {"noshade": 1})
	k.halo(Vector3(0, 2.7, 2.2), 1.0, Color(MINT, 0.6))
	k.box(Vector3(1.75, 0, 2.1), Vector3(1.6, 0.7, 0.5), "marble", "marble")
	k.box(Vector3(1.75, 0.7, 2.1), Vector3(1.75, 0.07, 0.62), "gold", "marble", {"low": true})
	for i in 6:
		_bottle(k, Vector3(1.15 + i * 0.24, 0.77, 2.1), ["violet", "blue", "red", "tealbar", "amber", "blue"][i], 0.36 + 0.1 * (i % 3))
	_pot(k, Vector3(-1.9, 0, 2.0), 1.2)
	_carve(k, Vector3(1.75, 0.08, 2.36), 1.6, 0.5)
	_skull(k, Vector3(2.45, 0.77, 2.25), 1.1)
	_candles(k, Vector3(1.0, 0.77, 2.25), 3, 0.7)
	for i in 3:                           # jars with something in them
		k.can(Vector3(1.2 + 0.42 * i, 0, 2.6), 0.15, 0.4, ["tealbar", "red", "violet"][i], "gold", 8)
		k.can(Vector3(1.2 + 0.42 * i, 0.4, 2.6), 0.12, 0.06, "wood", "wood", 8)
	for x: float in [-1.15, 0.95]:
		_flag(k, Vector3(x, 2.5, 1.95), 0.5, 1.3, "flagbone")
	for i in 4:                           # herbs hung up to dry
		_bush(k, Vector3(-0.55 + 0.36 * i, 2.05 - 0.08 * (i % 2), 2.0), 0.1, "bush")
	_lantern(k, Vector3(0.55, 2.4, 2.05), 0.3, 0.8)
	k.at = keep
	k.lamp(Vector3(0.3, 1.2, 2.4), MINT, 0.9, 2.4)
	real.append([Vector3(0.4, 1.4, 2.6), Color(0.75, 1.0, 0.8), 1.5, 8.0])


## Uncle Lien's: a small bank with bars, and three gold balls over the steps
static func _pawn(k: Kit, real: Array) -> void:
	_steps(k, 4.8, 4.0, 0.36, 3)
	k.box(Vector3(0, 0.36, -0.5), Vector3(4.0, 2.5, 2.4), "ashlar", "marble")
	k.box(Vector3(-0.95, 0.75, 0.73), Vector3(1.15, 1.35, 0.06), "amber", "", {})
	for i in 6:
		k.box(Vector3(-1.45 + i * 0.2, 0.7, 0.8), Vector3(0.05, 1.45, 0.05), "beam", "", {"noshade": 1})
	k.box(Vector3(0.75, 0.36, 0.72), Vector3(1.0, 1.75, 0.08), "gothic", "marble", {"fit": true})
	for x: float in [-1.95, -0.2, 0.0 + 1.95]:
		_column(k, Vector3(x, 0.36, 1.45), 2.5, 0.2)
	_beam(k, Vector3(0, 2.86, 0.1), 4.6, 3.3, 0.36)
	_roof(k, Vector3(0, 3.3, 0.1), 4.9, 3.5, 1.0, "slate")
	k.box(Vector3(0, 2.8, -1.7), Vector3(2.2, 4.2, 1.6), "ashlar", "marble")          # a tower with a clock that is always late
	_beam(k, Vector3(0, 7.0, -1.7), 2.4, 1.8, 0.28)
	k.quad(Vector3(-0.8, 6.8, -0.88), Vector3(0.8, 6.8, -0.88), Vector3(0.8, 5.2, -0.88), Vector3(-0.8, 5.2, -0.88), "rosewin", true, false)
	k.can(Vector3(0, 7.35, -1.7), 1.0, 2.6, "domeblue", "", 8, 0.03)
	for x: float in [-1.05, 1.05]:
		_needle(k, Vector3(x, 7.35, -1.0), 0.17, 1.4)
	for x: float in [-2.2, 2.2]:
		_needle(k, Vector3(x, 3.3, 1.65), 0.18, 1.5)
	k.bar(Vector3(0.9, 3.0, 1.75), Vector3(0.9, 3.0, 2.35), 0.09, "gold")
	k.bar(Vector3(0.35, 2.85, 2.3), Vector3(1.45, 2.85, 2.3), 0.07, "gold")
	for q: Vector3 in [Vector3(0.4, 2.3, 2.3), Vector3(1.4, 2.3, 2.3), Vector3(0.9, 2.05, 2.35)]:
		k.can(q, 0.08, 0.12, "domegold", "", 9, 0.25)
		k.can(q + Vector3(0, 0.12, 0), 0.25, 0.14, "domegold", "", 9)
		k.dome(q + Vector3(0, 0.26, 0), 0.25, 0.2, "domegold", 9)
	k.halo(Vector3(0.9, 2.4, 2.5), 1.1, Color(GOLD, 0.45))
	k.lamp(Vector3(-0.9, 1.4, 1.3), WARM, 1.0, 2.4)
	_carve(k, Vector3(0, 2.92, 1.77), 4.6, 0.28)
	_flag(k, Vector3(-1.05, 2.75, 1.7), 0.62, 1.35, "flagink")
	_lantern(k, Vector3(1.95, 2.8, 1.75), 0.35, 0.9)
	k.box(Vector3(-2.35, 0, 1.6), Vector3(0.5, 1.5, 0.34), "wood", "gold")          # a long clock, a painting, a harp, somebody's helmet
	_face(k, Vector3(-2.35, 0.95, 1.78), 0.42, 0.42, "plaque")
	k.box(Vector3(1.3, 0, 2.75), Vector3(0.62, 0.8, 0.07), "gold", "gold", {"noshade": 1, "in": Vector2(0, 0.03)})
	_face(k, Vector3(1.3, 0.07, 2.8), 0.5, 0.66, "niche")
	k.pipe([Vector3(2.5, 0.05, 2.3), Vector3(2.75, 0.5, 2.35), Vector3(2.6, 1.0, 2.35), Vector3(2.2, 0.95, 2.35)], 0.05, "gold", 5)
	k.dome(Vector3(-1.75, 0.48, 2.5), 0.17, 0.22, "steelflat", 8, 2)
	_candles(k, Vector3(0.2, 0.0, 2.65), 5, 1.0)
	_skull(k, Vector3(1.95, 1.0, 2.55), 0.9)
	# what people left here
	_crate(k, Vector3(-1.9, 0, 2.5), 0.55, 0.2)
	k.bar(Vector3(-1.8, 0.4, 2.55), Vector3(-1.2, 1.25, 2.4), 0.07, "gold")
	k.bar(Vector3(-2.0, 0.4, 2.5), Vector3(-2.2, 1.3, 2.4), 0.06, "steelflat")
	k.can(Vector3(-1.2, 0, 2.6), 0.22, 0.45, "domeblue", "dark", 8)
	k.box(Vector3(1.95, 0, 2.45), Vector3(0.5, 0.95, 0.4), "wood", "wood")
	k.disc(Vector3(1.95, 0.97, 2.45), 0.14, "ceramic", 8)
	real.append([Vector3(0.4, 1.5, 2.6), GOLD, 1.7, 8.0])


## Per Diem's: a long table under a gold and white sail between four columns, and the pot
static func _canteen(k: Kit, real: Array) -> void:
	_steps(k, 4.6, 2.6, 0.12, 1)
	for x: float in [-2.05, 2.05]:
		_column(k, Vector3(x, 0.12, -1.0), 2.8, 0.16)
		_column(k, Vector3(x, 0.12, 1.0), 2.0, 0.16)
	_awning(k, Vector3(-2.35, 2.95, -1.15), 4.7, 2.4, 0.8, ["tentred"], 11)
	k.box(Vector3(0, 0.12, 0.1), Vector3(3.3, 0.7, 0.9), "marble", "marble", {"low": true})
	k.box(Vector3(0, 0.82, 0.1), Vector3(3.5, 0.08, 1.05), "gold", "marble", {"low": true})
	k.can(Vector3(-1.05, 0.9, 0.05), 0.38, 0.5, "domegold", "", 11, 0.42)          # the pot
	k.can(Vector3(-1.05, 1.36, 0.05), 0.39, 0.05, "orange", "orange", 11)
	k.puff(Vector3(-1.05, 1.6, 0.05), "steam")
	for i in 4:                           # bread, pizza, cups
		k.dome(Vector3(-0.35 + 0.24 * i, 0.9, 0.3), 0.12, 0.13, "crate", 7)
	k.can(Vector3(0.75, 0.9, 0.1), 0.28, 0.05, "orange", "amber", 11)
	k.can(Vector3(0.75, 0.95, 0.1), 0.28, 0.05, "orange", "amber", 11)
	for i in 3:
		k.can(Vector3(1.2 + 0.17 * i, 0.9, 0.2), 0.06, 0.2, "gold", "red", 6)
	_carve(k, Vector3(0, 0.2, 0.57), 3.3, 0.5)
	k.bar(Vector3(-2.05, 2.1, 0.95), Vector3(2.05, 2.1, 0.95), 0.05, "beam")          # what hangs over the table: sausages, a ham, garlic
	for i in 6:
		var x := -1.6 + 0.62 * i
		k.bar(Vector3(x, 2.1, 0.95), Vector3(x, 1.92, 0.95), 0.02, "beam")
		k.can(Vector3(x, 1.55 + 0.1 * (i % 2), 0.95), 0.05, 0.36 - 0.1 * (i % 2), ["clothred", "crate", "silk"][i % 3], "", 6, 0.1)
	for i in 2:                           # wine
		k.can(Vector3(2.75 + 0.1 * i, 0.0, -0.5 - 0.6 * i), 0.3, 0.72, "wood", "wood", 9)
		k.can(Vector3(2.75 + 0.1 * i, 0.5, -0.5 - 0.6 * i), 0.315, 0.05, "gold", "", 9)
	k.dome(Vector3(0.3, 0.9, -0.1), 0.24, 0.2, "crate", 8, 2)          # the roast
	k.can(Vector3(0.3, 0.89, -0.1), 0.34, 0.03, "gold", "gold", 10)
	_candles(k, Vector3(1.55, 0.9, -0.15), 4, 0.8)
	k.lamp(Vector3(0, 1.7, 0.6), WARM, 1.2, 2.6)
	k.box(Vector3(-2.75, 0, 0.85), Vector3(0.75, 1.05, 0.09), "gold", "gold")          # the menu
	k.box(Vector3(-2.75, 0.12, 0.91), Vector3(0.62, 0.82, 0.03), "dark", "")
	for i in 4:
		k.box(Vector3(-2.79 + 0.04 * (i % 2), 0.26 + 0.17 * i, 0.93), Vector3(0.38 - 0.08 * (i % 2), 0.05, 0.02), "ceramic", "", {"noshade": 1})
	_pot(k, Vector3(2.7, 0, 0.9), 1.1)
	real.append([Vector3(0.0, 1.7, 1.4), WARM, 1.6, 8.0])


# ---------------------------------------------------------------- statues

## Somebody in a long robe, about three metres tall with s = 1. hold: "stamp" (raised over the head), "book" or "cup"
static func _figure(k: Kit, p: Vector3, s: float, hold: String) -> void:
	var v := func(x: float, y: float, z: float) -> Vector3: return p + Vector3(x, y, z) * s
	k.can(v.call(0, 0, 0), 0.46 * s, 0.85 * s, "robe", "", 11, 0.36 * s)
	k.can(v.call(0, 0.85, 0), 0.36 * s, 0.42 * s, "robe", "", 11, 0.31 * s)
	k.can(v.call(0, 1.27, 0), 0.31 * s, 0.4 * s, "robe", "", 11, 0.38 * s)
	k.dome(v.call(0, 1.67, 0), 0.38 * s, 0.14 * s, "robe", 11, 2)
	k.bar(v.call(-0.34, 1.7, 0.2), v.call(0.3, 1.0, 0.33), 0.16 * s, "robe")          # the fold across the chest
	k.can(v.call(0, 1.76, 0.02), 0.1 * s, 0.12 * s, "marble", "", 7)
	k.can(v.call(0, 1.86, 0.03), 0.12 * s, 0.13 * s, "domewhite", "", 9, 0.17 * s)
	k.can(v.call(0, 1.99, 0.03), 0.17 * s, 0.08 * s, "domewhite", "", 9)
	k.dome(v.call(0, 2.07, 0.03), 0.17 * s, 0.13 * s, "domewhite", 9, 2)
	k.can(v.call(0, 2.05, 0.03), 0.185 * s, 0.045 * s, "gold", "", 9)          # a wreath
	match hold:
		"stamp":
			k.bar(v.call(0.32, 1.62, 0.05), v.call(0.62, 2.05, 0.12), 0.17 * s, "robe")
			k.bar(v.call(0.62, 2.05, 0.12), v.call(0.5, 2.5, 0.15), 0.12 * s, "marble")
			k.box(v.call(0.48, 2.42, 0.16), Vector3(0.62, 0.08, 0.42) * s, "red", "red", {"noshade": 1, "low": true})
			k.box(v.call(0.48, 2.5, 0.16), Vector3(0.6, 0.15, 0.4) * s, "gold", "gold", {"noshade": 1, "in": Vector2(0.05, 0.05) * s})
			k.can(v.call(0.48, 2.65, 0.16), 0.07 * s, 0.24 * s, "gold", "", 8, 0.1 * s)
			k.dome(v.call(0.48, 2.89, 0.16), 0.15 * s, 0.13 * s, "domegold", 9, 2)
			k.bar(v.call(-0.32, 1.6, 0.05), v.call(-0.42, 1.2, 0.3), 0.16 * s, "robe")
			k.box(v.call(-0.4, 1.02, 0.4), Vector3(0.3, 0.42, 0.06) * s, "silk", "silk", {"noshade": 1})      # and the list of names
		"book":
			for x: float in [-1.0, 1.0]:
				k.bar(v.call(0.33 * x, 1.6, 0.05), v.call(0.2 * x, 1.2, 0.42), 0.16 * s, "robe")
			k.box(v.call(0, 1.16, 0.45), Vector3(0.46, 0.08, 0.34) * s, "gold", "silk", {"noshade": 1, "low": true})
		_:
			k.bar(v.call(0.32, 1.62, 0.05), v.call(0.66, 1.5, 0.3), 0.16 * s, "robe")
			k.can(v.call(0.7, 1.5, 0.34), 0.05 * s, 0.24 * s, "gold", "red", 8, 0.13 * s)
			k.bar(v.call(-0.32, 1.62, 0.05), v.call(-0.4, 1.05, 0.12), 0.16 * s, "robe")


static func _statue(k: Kit, level: int) -> void:
	k.box(Vector3.ZERO, Vector3(1.5, 0.22, 1.5), "marble", "marble")
	k.box(Vector3(0, 0.22, 0), Vector3(1.15, 0.85, 1.15), "panel", "marble", {"fits": true})
	_candles(k, Vector3(-0.35, 0.22, 0.68), 4, 0.9)
	_candles(k, Vector3(0.45, 0.22, 0.66), 3, 0.8)
	k.box(Vector3(0, 0.95, 0), Vector3(1.2, 0.08, 1.2), "gold", "", {"noshade": 1})
	k.box(Vector3(0, 1.07, 0), Vector3(1.35, 0.12, 1.35), "marble", "marble", {"low": true})
	_figure(k, Vector3(0, 1.19, 0), 1.25, ["book", "cup"][level])
	_bush(k, Vector3(-0.8, 0, 0.75), 0.42)
	_bush(k, Vector3(0.85, 0, 0.7), 0.34, "bush")


## The monument in the middle: whoever let everybody go, stamp in hand, over a pool
static func _stamp(k: Kit, real: Array) -> void:
	k.can(Vector3.ZERO, 2.75, 0.3, "marble", "marble", 24)
	k.can(Vector3(0, 0.3, 0), 2.78, 0.07, "gold", "marble", 24)
	k.disc(Vector3(0, 0.38, 0), 2.45, "water", 24)
	k.can(Vector3(0, 0.3, 0), 1.0, 0.7, "ashlar", "marble", 12, 0.8)
	k.can(Vector3(0, 1.0, 0), 1.5, 0.12, "marble", "marble", 18)          # the upper bowl
	k.disc(Vector3(0, 1.14, 0), 1.36, "water", 18)
	k.move = Kit.RISE
	k.speed = 0.7
	for i in 9:                           # water falls from it all round
		var a := (i - 4) * 0.42
		var b := a + 0.26
		var p := Vector3(sin(a) * 1.5, 1.1, cos(a) * 1.5)
		var q := Vector3(sin(b) * 1.5, 1.1, cos(b) * 1.5)
		k.quad(p, q, q * Vector3(1.12, 0, 1.12) + Vector3(0, 0.38, 0), p * Vector3(1.12, 0, 1.12) + Vector3(0, 0.38, 0), "fall", false, false)
	k.move = Kit.STILL
	k.speed = 0.0
	k.box(Vector3(0, 1.12, 0), Vector3(1.1, 0.75, 1.1), "panel", "marble", {"fits": true})
	k.box(Vector3(0, 1.75, 0), Vector3(1.16, 0.09, 1.16), "gold", "", {"noshade": 1})
	k.box(Vector3(0, 1.87, 0), Vector3(1.3, 0.12, 1.3), "marble", "marble", {"low": true})
	_figure(k, Vector3(0, 1.99, 0), 1.3, "stamp")
	for i in 6:
		var a := TAU * i / 6.0 + 0.5
		_bush(k, Vector3(sin(a) * 2.6, 0.3, cos(a) * 2.6), 0.24)
	real.append([Vector3(0, 1.6, 2.6), Color(0.6, 0.95, 1.0), 1.0, 8.0])


# ---------------------------------------------------------------- the square

static func _lamp(k: Kit, real: Array) -> void:
	k.box(Vector3.ZERO, Vector3(0.7, 0.24, 0.7), "marble", "marble")
	_column(k, Vector3(0, 0.24, 0), 2.2, 0.15)
	_flag(k, Vector3(0, 2.0, 0.17), 0.36, 0.95, "flagred")
	_candles(k, Vector3(0.2, 0.24, 0.26), 3, 0.7)
	_fire(k, Vector3(0, 2.44, 0), 1.1)
	k.lamp(Vector3(0, 2.6, 0.4), WARM, 0.9, 2.2)
	real.append([Vector3(0, 2.4, 0.6), WARM, 1.0, 7.0])


static func _urn(k: Kit) -> void:
	k.box(Vector3.ZERO, Vector3(0.62, 0.45, 0.62), "marble", "marble")
	_pot(k, Vector3(0, 0.45, 0), 1.3)


## Ms. Clause's desk: marble, gold and paper to the edges
static func _desk(k: Kit, real: Array) -> void:
	k.box(Vector3(0, 0.62, 0), Vector3(1.95, 0.1, 0.98), "gold", "marble", {"low": true})
	for x: float in [-0.65, 0.65]:
		k.box(Vector3(x, 0, 0), Vector3(0.5, 0.62, 0.8), "ashlar", "marble")
	for q: Array in [[-0.68, 0.0, 9, 0.1], [-0.3, -0.12, 6, -0.2], [0.72, -0.1, 12, 0.15]]:
		for i: int in q[2]:
			var keep := k.at
			k.at = k.on(Vector3(q[0], 0.72 + i * 0.045, q[1]), q[3] + 0.12 * (i % 3))
			k.box(Vector3.ZERO, Vector3(0.36, 0.04, 0.28), "ceramic", "ceramic" if i % 4 else "rose", {"noshade": 1})
			k.at = keep
	k.box(Vector3(0.15, 0.72, 0.15), Vector3(0.4, 0.02, 0.3), "ceramic", "ceramic", {"noshade": 1})
	k.box(Vector3(0.4, 0.72, 0.25), Vector3(0.16, 0.06, 0.1), "red", "gold")
	k.can(Vector3(0.4, 0.78, 0.25), 0.03, 0.14, "gold", "", 5)
	k.dome(Vector3(0.4, 0.9, 0.25), 0.06, 0.06, "gold", 6)
	k.can(Vector3(-0.05, 0.72, -0.25), 0.05, 0.22, "ceramic", "", 6)
	k.amber(Vector3(-0.05, 1.0, -0.25), 1.0)
	_candles(k, Vector3(0.95, 0.0, 0.62), 5, 1.0)
	_candles(k, Vector3(-0.92, 0.72, 0.3), 3, 0.7)
	k.quad(Vector3(-0.12, 0.74, 0.5), Vector3(0.24, 0.74, 0.5), Vector3(0.24, 0.02, 0.56), Vector3(-0.12, 0.02, 0.56), "silk", false, false)          # the contract runs over the edge and across the floor
	k.quad(Vector3(-0.12, 0.03, 0.56), Vector3(0.24, 0.03, 0.56), Vector3(0.3, 0.03, 1.5), Vector3(-0.06, 0.03, 1.5), "silk", false, false)
	for i in 8:
		k.box(Vector3(0.06, 0.035, 0.68 + 0.1 * i), Vector3(0.24 - 0.05 * (i % 3), 0.01, 0.025), "ink", "ink", {"noshade": 1})
	for x: float in [-0.65, 0.65]:
		_face(k, Vector3(x, 0.04, 0.41), 0.48, 0.55, "panel")
	_skull(k, Vector3(0.62, 0.72, 0.32), 0.8)
	_crate(k, Vector3(1.35, 0, 0.1), 0.5, 0.2)
	k.box(Vector3(1.35, 0.45, 0.1), Vector3(0.34, 0.2, 0.28), "ceramic", "ceramic", {"noshade": 1})
	real.append([Vector3(0, 1.1, 0.8), WARM, 0.8, 5.0])


## The way home: arches inside one another at the top of a flight of steps. The light in the innermost is drawn by view/town.gd
static func _gate(k: Kit, real: Array) -> void:
	for i in 4:
		k.box(Vector3(0, 0.13 * i, -0.2 - 0.2 * i), Vector3(8.4 - 0.7 * i, 0.13, 3.6 - 0.4 * i), "marble", "marble", {"noshade": 1})
		k.box(Vector3(0, 0.13 * i + 0.1, 1.61 - 0.4 * i), Vector3(8.4 - 0.7 * i, 0.03, 0.02), "amber", "", {"noshade": 1})
	for i in 3:
		var half := 2.7 - 0.45 * i
		_arch(k, Vector3(0, 0.52, -0.5 - 0.5 * i), half * 2 + 1.1, 4.7 - 0.35 * i, 0.5, half, 2.0, "marble", "marble", 14)
		_band(k, Vector3(0, 0.52, -0.47 - 0.5 * i), half, 2.0, 0.12, "gold" if i != 2 else "amber", 16)
	_beam(k, Vector3(0, 5.22, -0.75), 6.9, 1.0, 0.36)
	_carve(k, Vector3(0, 4.72, -0.46), 6.6, 0.46)
	_roof(k, Vector3(0, 5.67, -0.75), 7.2, 1.2, 1.15, "slate")
	for s: float in [-1.0, 1.0]:
		_column(k, Vector3(3.75 * s, 0.26, 0.3), 4.2, 0.27)
		k.can(Vector3(3.75 * s, 4.46, 0.3), 0.3, 0.12, "marble", "marble", 9)
		_figure(k, Vector3(3.75 * s, 4.58, 0.3), 0.62, "book" if s < 0.0 else "cup")
		_fire(k, Vector3(2.9 * s, 0.4, 1.15), 1.2)
		_flag(k, Vector3(3.05 * s, 4.7, 0.05), 0.72, 2.9, "flagred")
		_candles(k, Vector3(2.2 * s, 0.13, 1.45), 5, 1.2)
		_candles(k, Vector3(3.5 * s, 0.0, 1.8), 5, 1.3)
	real.append([Vector3(0, 1.8, 2.4), GOLD, 2.0, 11.0])


static func _tree(k: Kit, level: int, p := Vector3.ZERO, s := 1.0) -> void:
	match level:
		0, 1:                             # a cypress
			var h: float = [4.2, 3.2][level] * s
			k.can(p, 0.1 * s, 0.4 * s, "wood", "", 6)
			k.can(p + Vector3(0, 0.3 * s, 0), 0.34 * s, h * 0.3, "cypress", "", 9, 0.5 * s)
			k.can(p + Vector3(0, 0.3 * s + h * 0.3, 0), 0.5 * s, h * 0.35, "cypress", "", 9, 0.36 * s)
			k.can(p + Vector3(0, 0.3 * s + h * 0.65, 0), 0.36 * s, h * 0.4, "cypress", "", 9, 0.02)
		_:                                # a tree in pink flower
			k.pipe([p, p + Vector3(0.1, 0.8, 0) * s, p + Vector3(-0.1, 1.5, 0.05) * s], 0.13 * s, "wood", 6)
			for q: Array in [[Vector3(-0.1, 1.4, 0), 1.0], [Vector3(-0.85, 1.25, 0.2), 0.65], [Vector3(0.7, 1.3, 0.15), 0.72], [Vector3(0.1, 1.9, -0.1), 0.7]]:
				k.dome(p + q[0] * s, q[1] * s, q[1] * 0.75 * s, "bloom", 10, 3)
				k.can(p + (q[0] - Vector3(0, 0.22, 0)) * s, q[1] * 0.6 * s, 0.24 * s, "bush", "", 10, q[1] * s)


## A pinnacle: a small square post under a long point with a gold tip
static func _needle(k: Kit, p: Vector3, r: float, h: float) -> void:
	k.box(p, Vector3(r * 2, h * 0.32, r * 2), "marble", "", {"noshade": 1, "smooth": 1})
	k.box(p + Vector3(0, h * 0.32, 0), Vector3(r * 2.5, h * 0.05, r * 2.5), "gold", "gold", {"noshade": 1, "smooth": 1})
	k.can(p + Vector3(0, h * 0.37, 0), r * 1.1, h * 0.6, "domewhite", "", 6, 0.02)
	k.can(p + Vector3(0, h * 0.95, 0), 0.03, h * 0.1, "gold", "", 4, 0.01)


## A tower with tall windows, w wide, crowned with a point (h: to the foot of the point)
static func _tower(k: Kit, p: Vector3, w: float, h: float, tip: float, roof := "domeblue", tile := "gothic") -> void:
	var n := maxi(1, roundi(h / 3.4))
	for i in n:
		var y := p.y + h * i / n
		k.box(Vector3(p.x, y, p.z), Vector3(w, h / n, w), "ashlar", "")
		k.box(Vector3(p.x, y + h / n * 0.1, p.z + w * 0.5), Vector3(w * 0.62, h / n * 0.78, 0.05), tile, "", {"fit": true, "noshade": 1})
		k.box(Vector3(p.x, y + h / n - 0.18, p.z), Vector3(w + 0.22, 0.2, w + 0.22), "cornice", "marble", {"noshade": 1})
	k.can(Vector3(p.x, p.y + h, p.z), w * 0.5, tip, roof, "", 8, 0.03)
	k.can(Vector3(p.x, p.y + h + tip * 0.96, p.z), 0.05, 0.6, "gold", "", 5, 0.01)
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_needle(k, Vector3(p.x + q.x * w * 0.46, p.y + h, p.z + q.y * w * 0.46), w * 0.075, tip * 0.5)


## What stands round the square. 0 a cathedral front, 1 a basilica with a great dome, 2 a bell tower, 3 a palace of arches, 4 a tower that is mostly height, 5 a narrow house
static func _house(k: Kit, level: int, real: Array) -> void:
	match level:
		0:
			_steps(k, 9.0, 4.4, 0.36, 3)
			k.box(Vector3(0, 0.36, -0.6), Vector3(4.6, 6.6, 2.6), "ashlar", "marble")
			_roof(k, Vector3(0, 6.96, -0.6), 4.8, 2.7, 2.0, "slate")
			k.quad(Vector3(-1.35, 6.5, 0.74), Vector3(1.35, 6.5, 0.74), Vector3(1.35, 3.9, 0.74), Vector3(-1.35, 3.9, 0.74), "rosewin", true, false)
			k.box(Vector3(0, 3.5, 0.75), Vector3(4.6, 0.26, 0.3), "cornice", "marble", {"noshade": 1})
			for i in 3:
				var x := (i - 1) * 1.5
				var big := 1.25 if i == 1 else 1.0
				_arch(k, Vector3(x, 0.36, 1.25), 1.5, 2.7, 0.55, 0.52 * big, 1.25 * big, "marble", "gold")
				_band(k, Vector3(x, 0.36, 1.28), 0.52 * big, 1.25 * big, 0.1)
				k.box(Vector3(x, 0.36, 0.72), Vector3(1.2, 2.2, 0.04), "gothic", "", {"fit": true, "noshade": 1})
			for x: float in [-3.4, 3.4]:
				_tower(k, Vector3(x, 0.36, -0.3), 2.3, 8.6, 5.0)
				_flag(k, Vector3(x, 5.9, 0.98), 0.95, 3.2, "flagred")
			_carve(k, Vector3(0, 3.02, 1.29), 4.5, 0.42)
			for x: float in [-2.2, 2.2, -4.7, 4.7]:
				_pier(k, Vector3(x, 0.36, 1.25), 5.4)
			for x: float in [-1.85, 1.85]:
				_face(k, Vector3(x, 4.0, 0.76), 0.75, 2.2, "niche")
			for x: float in [-0.75, 0.75]:
				_candles(k, Vector3(x, 0.36, 1.5), 5, 1.4)
		1:
			_steps(k, 8.6, 4.6, 0.36, 3)
			k.box(Vector3(0, 0.36, -0.4), Vector3(8.0, 3.4, 3.4), "ashlar", "marble")
			for i in 5:
				k.box(Vector3(-3.2 + 1.6 * i, 0.5, 1.31), Vector3(1.4, 2.9, 0.05), "arcade", "", {"fit": true, "noshade": 1})
				_column(k, Vector3(-4.0 + 2.0 * i, 0.36, 1.65), 3.3, 0.16)
			_beam(k, Vector3(0, 3.76, 0.1), 8.4, 4.2, 0.4)
			_carve(k, Vector3(0, 3.78, 2.23), 8.3, 0.34)
			for x: float in [-3.0, -1.0, 1.0, 3.0]:
				_flag(k, Vector3(x, 3.6, 1.75), 0.8, 2.3, "flagink" if absf(x) < 2.0 else "flagred")
				_figure(k, Vector3(x, 4.2, 1.85), 0.55, "book" if x < 0.0 else "cup")
			k.can(Vector3(0, 4.25, -0.3), 2.5, 1.9, "arcade", "marble", 18)
			for i in 9:
				var a := TAU * i / 9.0
				_needle(k, Vector3(sin(a) * 2.6, 6.1, -0.3 + cos(a) * 2.6), 0.13, 1.1)
			_dome(k, Vector3(0, 6.15, -0.3), 2.4, 2.5, "domegold", 20)
			for x: float in [-3.4, 3.4]:
				k.can(Vector3(x, 4.25, 0.9), 0.75, 0.9, "arcade", "marble", 11)
				_dome(k, Vector3(x, 5.15, 0.9), 0.72, 0.75, "domeblue", 11)
		2:
			_steps(k, 3.2, 3.2, 0.24, 2)
			k.box(Vector3(0, 0.24, 0), Vector3(2.6, 5.4, 2.6), "ashlar", "marble")
			k.box(Vector3(0, 0.5, 1.32), Vector3(1.0, 2.5, 0.04), "arcade", "", {"fit": true})
			k.box(Vector3(0, 3.2, 1.32), Vector3(0.9, 2.2, 0.04), "gothic", "", {"fit": true})
			_beam(k, Vector3(0, 5.64, 0), 2.8, 2.8, 0.3)
			for x: float in [-1.25, 1.25]:
				_pier(k, Vector3(x, 0.24, 1.35), 4.4, 0.36)
			_carve(k, Vector3(0, 5.2, 1.33), 2.4, 0.42)
			_lantern(k, Vector3(0.75, 3.1, 1.6), 0.4)
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				_column(k, Vector3(q.x * 0.95, 6.03, q.y * 0.95), 1.8, 0.16)
				_needle(k, Vector3(q.x * 1.1, 8.15, q.y * 1.1), 0.15, 1.5)
			k.can(Vector3(0, 6.8, 0), 0.42, 0.5, "domegold", "", 9, 0.16)          # the bell
			_beam(k, Vector3(0, 7.83, 0), 2.6, 2.6, 0.24)
			k.can(Vector3(0, 8.15, 0), 0.95, 4.0, "domeblue", "", 10, 0.03)
			k.can(Vector3(0, 12.0, 0), 0.04, 0.6, "gold", "", 5, 0.01)
		3:
			_steps(k, 10.2, 3.2, 0.24, 2)
			k.box(Vector3(0, 0.24, -0.8), Vector3(9.8, 5.4, 1.4), "arcade", "terra")
			for i in 6:
				var x := -4.1 + 1.64 * i
				_arch(k, Vector3(x, 0.24, 1.0), 1.64, 2.8, 0.45, 0.6, 1.5)
				_band(k, Vector3(x, 0.24, 1.02), 0.6, 1.5, 0.08)
				k.box(Vector3(x, 3.55, 0.36), Vector3(1.0, 1.95, 0.05), "gothic", "", {"fit": true, "noshade": 1})
			_beam(k, Vector3(0, 3.04, 0.35), 10.0, 1.6, 0.34)
			k.both(Vector3(-4.95, 4.0, 1.05), Vector3(4.95, 4.0, 1.05), Vector3(4.95, 3.47, 1.05), Vector3(-4.95, 3.47, 1.05), "baluster")
			_beam(k, Vector3(0, 5.64, -0.6), 10.2, 2.1, 0.36)
			_carve(k, Vector3(0, 5.66, 0.46), 10.1, 0.32)
			for i in 5:
				_flag(k, Vector3(-3.28 + 1.64 * i, 5.5, 0.4), 0.52, 1.7, "flagred" if i % 2 == 0 else "flagink")
				_lantern(k, Vector3(-3.28 + 1.64 * i, 3.0, 1.1), 0.35, 0.9)
			for i in 7:
				var x := -4.92 + 1.64 * i
				if i % 2 == 0:
					_needle(k, Vector3(x, 6.08, 0.3), 0.17, 1.6)
				else:
					_figure(k, Vector3(x, 6.08, 0.25), 0.62, ["book", "cup"][i / 2 % 2])
			_dome(k, Vector3(0, 6.08, -0.7), 1.2, 1.2, "domegold", 14)
		4:
			_steps(k, 4.4, 4.0, 0.24, 2)
			for i in 4:
				var w: float = [3.8, 3.1, 2.3, 1.4][i]
				var y: float = [0.24, 6.2, 10.4, 13.4][i]
				var h: float = [6.0, 4.2, 3.0, 2.4][i]
				k.box(Vector3(0, y, 0), Vector3(w, h, w * 0.85), "ribs", "marble", {"smooth": 1})
				for q: Vector2 in [Vector2(-1, 1), Vector2(1, 1)]:
					_needle(k, Vector3(q.x * w * 0.48, y + h, q.y * w * 0.4), 0.15, 1.5)
			k.box(Vector3(0, 0.24, 1.65), Vector3(1.6, 2.6, 0.1), "arcade", "marble", {"fit": true})
			_face(k, Vector3(0, 0.3, 1.72), 0.85, 1.6, "door")
			_carve(k, Vector3(0, 5.7, 1.64), 3.7, 0.5)
			_carve(k, Vector3(0, 10.0, 1.34), 3.0, 0.4)
			_face(k, Vector3(0, 6.7, 1.34), 1.7, 1.7, "plaque")
			for x: float in [-1.35, 1.35]:
				_flag(k, Vector3(x, 5.2, 1.68), 0.7, 3.2, "flagred")
				_pier(k, Vector3(x * 1.35, 0.24, 1.6), 3.6, 0.4)
			k.can(Vector3(0, 15.8, 0), 0.3, 4.0, "gold", "", 7, 0.02)
		_:
			_steps(k, 3.4, 2.8, 0.24, 2)
			k.box(Vector3(0, 0.24, 0), Vector3(3.0, 4.6, 2.4), "ashlar", "marble")
			_arch(k, Vector3(0, 0.24, 1.5), 1.8, 2.4, 0.4, 0.55, 1.2)
			_band(k, Vector3(0, 0.24, 1.53), 0.55, 1.2, 0.09)
			_face(k, Vector3(0, 0.24, 1.22), 1.1, 1.9, "door")
			_carve(k, Vector3(0, 2.68, 1.51), 1.8, 0.22)
			_flag(k, Vector3(-1.2, 2.7, 1.25), 0.45, 1.7, "flagink")
			_lantern(k, Vector3(1.1, 2.7, 1.5), 0.4)
			for i in 6:                    # roses have climbed up the corner
				_bush(k, Vector3(1.4 - 0.05 * i, 0.3 + 0.62 * i, 1.2), 0.3 - 0.025 * i, "bloom" if i % 2 else "bush")
			for x: float in [-0.85, 0.0, 0.85]:
				k.box(Vector3(x, 2.85, 1.22), Vector3(0.62, 1.8, 0.04), "gothic", "", {"fit": true, "noshade": 1})
			_roof(k, Vector3(0, 4.84, 0), 3.3, 2.7, 2.1, "terra")
			for x: float in [-1.5, 1.5]:
				_needle(k, Vector3(x, 4.84, 1.2), 0.16, 1.7)
	k.lamp(Vector3(0, 1.4, 2.4), WARM, 0.8, 2.6)
	real.append([Vector3(0.0, 1.2, 2.6), WARM, 0.8, 6.0])


## A length of colonnade, 6 m long: double columns, a beam and somebody in stone on top of every second one
static func _wing(k: Kit) -> void:
	_steps(k, 6.0, 1.5, 0.2, 1)
	for i in 4:
		for z: float in [-0.4, 0.4]:
			_column(k, Vector3(-2.25 + 1.5 * i, 0.2, z), 3.2, 0.17)
	_beam(k, Vector3(0, 3.4, 0), 6.0, 1.3, 0.4)
	_carve(k, Vector3(0, 3.44, 0.67), 6.0, 0.32)
	for i in 3:
		_flag(k, Vector3(-1.5 + 1.5 * i, 3.3, 0.42), 0.6, 1.9, "flagred" if i != 1 else "flagink")
	_figure(k, Vector3(-1.5, 3.89, 0.1), 0.6, "book")
	_needle(k, Vector3(0, 3.89, 0.2), 0.17, 1.5)
	_figure(k, Vector3(1.5, 3.89, 0.1), 0.6, "cup")
	_needle(k, Vector3(3.0, 3.89, 0.2), 0.17, 1.5)


## A stall on the square: 0 fruit, 1 books and scrolls, 2 lamps and jars, 3 cloth
static func _booth(k: Kit, level: int, real: Array) -> void:
	var cloths: Array = [["tentred", "tentred", "tentbone"], ["tentink"], ["tentink", "tentink", "tentred"], ["tentbone", "tentbone", "tentred"]][level]
	for x: float in [-1.6, 1.6]:
		k.can(Vector3(x, 0, -0.7), 0.07, 2.35, "gold", "", 6)
		k.can(Vector3(x, 0, 0.75), 0.07, 1.75, "gold", "", 6)
	_awning(k, Vector3(-1.85, 2.4, -0.85), 3.7, 1.85, 0.6, cloths, 9)
	k.box(Vector3(0, 0, 0.15), Vector3(3.0, 0.66, 0.95), "ashlar", "marble")
	k.box(Vector3(0, 0.66, 0.15), Vector3(3.2, 0.08, 1.1), "wood", "wood", {"low": true})
	_carve(k, Vector3(0, 0.08, 0.64), 3.0, 0.5)
	for x: float in [-1.15, 1.15]:
		_lantern(k, Vector3(x, 1.95, 0.85), 0.12, 0.7)
	_candles(k, Vector3(1.45, 0.74, 0.45), 3, 0.7)
	_skull(k, Vector3(-1.45, 0.74, 0.45), 0.8)
	for i in 7:
		var x := -1.32 + 0.44 * i
		for z: float in [-0.1, 0.4]:
			match level:
				0:
					k.can(Vector3(x, 0.74, z), 0.16, 0.12, "wood", "wood", 7, 0.19)
					for j in 3:
						k.dome(Vector3(x + 0.08 * (j - 1), 0.85, z + 0.05 * (j % 2)), 0.09, 0.1, ["orange", "red", "bush", "amber"][(i + int(z * 10)) % 4], 6)
				1:
					for j in 1 + (i * 5 + int(z * 10)) % 4:
						k.box(Vector3(x, 0.74 + 0.08 * j, z), Vector3(0.3, 0.07, 0.22), ["silkred", "silkblue", "clothgreen", "wood"][(i + j) % 4], "silk", {"noshade": 1})
				2:
					if i % 2 == 0:
						_bottle(k, Vector3(x, 0.74, z), ["amber", "domeblue", "domered"][i / 2 % 3], 0.42)
					else:
						k.box(Vector3(x, 0.74, z), Vector3(0.16, 0.26, 0.16), "amber", "gold", {"noshade": 1})
				_:
					k.box(Vector3(x, 0.74, z), Vector3(0.36, 0.1 + 0.08 * (i % 3), 0.4), ["silkred", "silkblue", "silkgold", "rose"][i % 4], ["silkred", "silkblue", "silkgold", "rose"][i % 4], {"noshade": 1})
	_crate(k, Vector3(1.85, 0, 1.0), 0.42, 0.3)
	k.can(Vector3(-1.95, 0, 0.7), 0.2, 0.45, "wood", "wood", 8)
	k.lamp(Vector3(0, 1.5, 0.6), WARM, 1.0, 2.4)
	real.append([Vector3(0, 1.6, 1.2), WARM, 0.7, 5.0])


## A raised garden on the square, 4 m by 4: 0 a tree in flower with benches, 1 a small fountain, 2 clipped hedges round somebody in stone, 3 (2 m by 2) one tree
static func _bed(k: Kit, level: int) -> void:
	var w: float = 1.7 if level == 3 else 3.7
	k.box(Vector3.ZERO, Vector3(w, 0.42, w), "marble", "marble")
	_carve(k, Vector3(0, 0.03, w * 0.5 + 0.01), w, 0.36)
	for x: float in [-0.5, 0.5]:          # iron round the flowers, not at the front
		k.both(Vector3(x * (w - 0.1), 0.85, -w * 0.47), Vector3(x * (w - 0.1), 0.85, w * 0.47), Vector3(x * (w - 0.1), 0.42, w * 0.47), Vector3(x * (w - 0.1), 0.42, -w * 0.47), "fence")
		k.box(Vector3(x * (w - 0.12), 0.42, w * 0.47), Vector3(0.14, 0.5, 0.14), "marble", "gold", {"noshade": 1})
	k.both(Vector3(-w * 0.47, 0.85, -w * 0.47), Vector3(w * 0.47, 0.85, -w * 0.47), Vector3(w * 0.47, 0.42, -w * 0.47), Vector3(-w * 0.47, 0.42, -w * 0.47), "fence")
	k.box(Vector3(0, 0.42, 0), Vector3(w - 0.3, 0.05, w - 0.3), "gold", "bush", {"noshade": 1})
	match level:
		0:
			_tree(k, 2, Vector3(0, 0.4, -0.3), 1.35)
			for i in 6:
				_bush(k, Vector3(-1.4 + 0.56 * i, 0.46, 1.35), 0.27, "bloom" if i % 2 else "bush")
			for x: float in [-1.45, 1.45]:
				_bush(k, Vector3(x, 0.46, -0.9), 0.34)
				_bush(k, Vector3(x, 0.46, 0.2), 0.3, "bush")
		1:
			k.can(Vector3(0, 0.42, 0), 1.3, 0.3, "marble", "marble", 16)
			k.disc(Vector3(0, 0.74, 0), 1.15, "water", 16)
			k.can(Vector3(0, 0.6, 0), 0.24, 0.9, "flute", "", 8, 0.18)
			k.can(Vector3(0, 1.5, 0), 0.2, 0.2, "marble", "water", 12, 0.7)
			k.move = Kit.RISE
			k.speed = 0.8
			for i in 5:
				var a := (i - 2) * 0.62
				var p := Vector3(sin(a) * 0.7, 1.68, cos(a) * 0.7)
				var q := Vector3(sin(a + 0.34) * 0.7, 1.68, cos(a + 0.34) * 0.7)
				k.quad(p, q, q * Vector3(1.25, 0, 1.25) + Vector3(0, 0.74, 0), p * Vector3(1.25, 0, 1.25) + Vector3(0, 0.74, 0), "fall", false, false)
			k.move = Kit.STILL
			k.speed = 0.0
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				_bush(k, Vector3(q.x * 1.45, 0.46, q.y * 1.4), 0.33)
		2:
			for i in 5:
				k.can(Vector3(-1.45 + 0.72 * i, 0.44, 1.35), 0.2, 0.5, "cypress", "cypress", 7, 0.12)
				k.can(Vector3(-1.45 + 0.72 * i, 0.44, -1.35), 0.2, 0.5, "cypress", "cypress", 7, 0.12)
			for x: float in [-1.45, 1.45]:
				_tree(k, 1, Vector3(x, 0.4, 0), 0.75)
			k.box(Vector3(0, 0.42, 0), Vector3(1.0, 0.9, 1.0), "panel", "marble", {"fits": true})
			k.box(Vector3(0, 1.25, 0), Vector3(1.05, 0.07, 1.05), "gold", "", {"noshade": 1})
			_figure(k, Vector3(0, 1.32, 0), 1.0, "cup")
			for x: float in [-0.75, 0.75]:
				_bush(k, Vector3(x, 0.46, 0.75), 0.28)
		_:
			_tree(k, 0, Vector3(0, 0.4, 0), 0.8)
			for q: Vector2 in [Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2(-0.5, -0.4), Vector2(0.5, -0.4)]:
				_bush(k, Vector3(q.x, 0.44, q.y), 0.24)
	if level < 3:                          # a bench at the front
		for x: float in [-0.8, 0.8]:
			k.box(Vector3(x, 0, 2.0), Vector3(0.18, 0.3, 0.34), "marble", "")
		k.box(Vector3(0, 0.3, 2.0), Vector3(2.1, 0.09, 0.42), "marble", "marble", {"low": true})
		_candles(k, Vector3(1.35, 0.0, 2.05), 5, 0.9)


## Whoever lives here. A robe, a hood or hair, and something to carry. They turn round, so nothing of them is left out
static func _folk(k: Kit, level: int) -> void:
	k.whole = true
	var cloth: String = ["hemwhite", "hemink", "hemred", "hemink", "hemwhite", "hemgrey", "hemred", "hemwhite"][level]
	var plain: String = {"hemwhite": "robe", "hemink": "clothink", "hemred": "clothred", "hemgrey": "clothgrey"}[cloth]
	var over: String = ["silkgold", "silkred", "gold", "gold", "silkred", "silk", "silk", "gold"][level]
	k.can(Vector3.ZERO, 0.31, 0.5, cloth, "", 9, 0.23)
	k.can(Vector3(0, 0.5, 0), 0.23, 0.22, plain, "", 9, 0.19)
	k.can(Vector3(0, 0.71, 0), 0.2, 0.05, over, "", 9)          # the belt
	k.can(Vector3(0, 0.75, 0), 0.19, 0.26, plain, "", 9, 0.25)
	k.dome(Vector3(0, 1.01, 0), 0.25, 0.1, plain, 9, 2)
	k.box(Vector3(0, 0.12, 0.235), Vector3(0.13, 0.86, 0.03), over, over, {"noshade": 1, "smooth": 1, "in": Vector2(0.0, 0.0)})
	k.can(Vector3(0, 1.07, 0.02), 0.075, 0.07, "skin", "", 6)
	k.can(Vector3(0, 1.12, 0.02), 0.09, 0.1, "skin", "", 8, 0.115)
	k.dome(Vector3(0, 1.22, 0.02), 0.115, 0.1, "skin", 8, 2)
	if level == 3:                        # a tall hat, for somebody who was a director
		k.dome(Vector3(0, 1.2, -0.01), 0.128, 0.135, "ink", 8, 2)
		k.can(Vector3(0, 1.24, 0.0), 0.125, 0.26, "ink", "gold", 8, 0.15)
	else:                                 # a hood that leaves the face in the dark
		k.can(Vector3(0, 1.03, -0.05), 0.2, 0.18, plain, "", 9, 0.165)
		k.dome(Vector3(0, 1.21, -0.045), 0.165, 0.2, plain, 9, 3)
	for x: float in [-1.0, 1.0]:          # gold cuffs, dark hands
		k.can(Vector3(0.175 * x, 0.70, 0.2), 0.062, 0.05, "gold", "", 6)
		k.box(Vector3(0.13 * x, 0.69, 0.25), Vector3(0.07, 0.06, 0.07), "beam", "beam", {"noshade": 1})
	k.box(Vector3(0, 0.84, 0.25), Vector3(0.09, 0.09, 0.02), "gold", "gold", {"noshade": 1})          # what hangs from the neck
	k.bar(Vector3(-0.12, 1.05, 0.16), Vector3(0, 0.9, 0.255), 0.022, "gold")
	k.bar(Vector3(0.12, 1.05, 0.16), Vector3(0, 0.9, 0.255), 0.022, "gold")
	if level in [2, 5, 6]:                # plates on the shoulders, and a cape
		for x: float in [-0.23, 0.23]:
			k.dome(Vector3(x, 0.96, 0.0), 0.12, 0.12, "steelflat", 7, 2)
			k.can(Vector3(x, 0.94, 0.0), 0.125, 0.03, "gold", "", 7)
		k.box(Vector3(0, 0.05, -0.27), Vector3(0.46, 0.98, 0.04), plain, "", {"noshade": 1, "in": Vector2(0.06, -0.04)})
	if level in [1, 6]:                   # a mask
		k.box(Vector3(0, 1.13, 0.115), Vector3(0.13, 0.17, 0.03), "ceramic", "gold", {"noshade": 1, "in": Vector2(0.01, 0)})
		for x: float in [-0.032, 0.032]:
			k.box(Vector3(x, 1.215, 0.128), Vector3(0.03, 0.025, 0.01), "dark", "dark", {"noshade": 1})
	if level in [0, 4, 7]:                # a red cloth slung round the hips, over white
		k.can(Vector3.ZERO, 0.315, 0.62, "hemred", "", 9, 0.225)
		k.bar(Vector3(-0.2, 0.62, 0.16), Vector3(0.2, 0.98, 0.17), 0.09, "clothred")
	if level in [0, 5]:                   # a crown of thorns in old metal
		k.can(Vector3(0, 1.26, -0.04), 0.178, 0.05, "gold", "", 9, 0.185)
		for i in 9:
			var a := TAU * i / 9.0
			var foot := Vector3(sin(a) * 0.18, 1.3, cos(a) * 0.18 - 0.04)
			k.bar(foot, foot + Vector3(sin(a) * 0.05, [0.2, 0.11, 0.15][i % 3], cos(a) * 0.05), 0.035, "gold")
	k.bar(Vector3(-0.23, 0.98, 0.03), Vector3(-0.17, 0.72, 0.22), 0.1, plain)
	k.bar(Vector3(0.23, 0.98, 0.03), Vector3(0.17, 0.72, 0.22), 0.1, plain)
	match level:
		0, 5: k.box(Vector3(0, 0.68, 0.28), Vector3(0.3, 0.06, 0.2), "silk", "silk", {"noshade": 1})          # papers
		1, 6:                             # a basket
			k.can(Vector3(0, 0.6, 0.3), 0.14, 0.14, "wood", "bush", 7, 0.17)
			k.dome(Vector3(0.03, 0.73, 0.3), 0.08, 0.08, "orange", 6)
		2, 7: k.can(Vector3(0.22, 0.0, 0.26), 0.025, 1.45, "gold", "gold", 5)          # a staff
		3: k.box(Vector3(0.24, 0.42, 0.16), Vector3(0.1, 0.26, 0.36), "wood", "gold", {"noshade": 1})          # a briefcase
		4: _bottle(k, Vector3(0.0, 0.7, 0.28), "domered", 0.3)


## A raven: 0 stands, 1 wings up, 2 wings down
static func _raven(k: Kit, level: int) -> void:
	k.whole = true
	var y := 0.16 if level == 0 else 0.0
	k.pipe([Vector3(0, y + 0.02, -0.26), Vector3(0, y + 0.07, -0.05), Vector3(0, y + 0.13, 0.1)], 0.075, "ink", 6)
	k.dome(Vector3(0, y + 0.13, 0.13), 0.07, 0.09, "ink", 6, 2)
	k.bar(Vector3(0, y + 0.17, 0.17), Vector3(0, y + 0.15, 0.27), 0.03, "gold")
	if level == 0:
		for x: float in [-0.035, 0.035]:
			k.bar(Vector3(x, 0, 0), Vector3(x, 0.18, 0), 0.02, "gold")
	else:
		var up := 0.26 if level == 1 else -0.14
		for x: float in [-1.0, 1.0]:
			k.both(Vector3(0.05 * x, y + 0.1, 0.1), Vector3(0.55 * x, y + 0.1 + up, 0.02), Vector3(0.5 * x, y + 0.08 + up, -0.2), Vector3(0.04 * x, y + 0.08, -0.14), "ink")


## More of the city on a rock of its own, further down: towers, domes and roofs close together
static func _quarter(k: Kit, level: int) -> void:
	k.seg = 6.0
	var r := RandomNumberGenerator.new()
	r.seed = 40 + level
	k.can(Vector3(0, -7.0, 0), 9.6, 7.0, "arcade", "marble", 26, -1.0, 7.0)
	k.can(Vector3(0, -0.3, 0), 9.9, 0.35, "cornice", "marble", 26)
	k.can(Vector3(0, -24.0, 0), 11.0, 17.0, "ashlar", "marble", 22, 10.4, 2.0)
	var big: int = level
	match big:
		0:
			k.can(Vector3(0, 0, -1.0), 3.4, 5.0, "arcade", "marble", 18)
			_dome(k, Vector3(0, 5.0, -1.0), 3.2, 3.2, "domegold", 20)
		1:
			_tower(k, Vector3(-1.8, 0, -1.0), 3.0, 11.0, 7.0)
			_tower(k, Vector3(2.4, 0, -0.6), 2.4, 8.0, 5.0)
		2:
			for i in 3:
				k.box(Vector3(0, [0.0, 8.0, 13.0][i], -1.0), Vector3([4.4, 3.4, 2.2][i], [8.0, 5.0, 4.0][i], [4.0, 3.0, 2.0][i]), "ribs", "marble", {"smooth": 1})
			k.can(Vector3(0, 17.0, -1.0), 0.4, 4.0, "gold", "", 7, 0.02)
	for ring in 2:
		var n: int = [9, 13][ring]
		for i in n:
			var a := TAU * (i + 0.5 * ring) / n
			var far: float = [5.2, 8.0][ring]
			var p := Vector3(sin(a) * far, 0, cos(a) * far)
			var w := r.randf_range(1.5, 2.5)
			var h := r.randf_range(2.2, 4.6) * (1.2 if ring == 0 else 0.85)
			k.box(p, Vector3(w, h, w), ["arcade", "gothic", "ashlar"][r.randi() % 3], "marble", {"smooth": 1, "noshade": 1})
			match r.randi() % 5:
				0: _dome(k, p + Vector3(0, h, 0), w * 0.46, w * 0.45, ["domegold", "domeblue"][r.randi() % 2], 9)
				1, 2: k.can(p + Vector3(0, h, 0), w * 0.52, w * 1.2, ["domeblue", "domered", "domewhite"][r.randi() % 3], "", 7, 0.02)
				3: _roof(k, p + Vector3(0, h, 0), w * 1.1, w * 1.1, w * 0.55, ["terra", "slate"][r.randi() % 2])
				_: _bush(k, p + Vector3(0, h, 0), w * 0.3)
	for i in 7:
		var a := r.randf() * TAU
		_tree(k, i % 2, Vector3(sin(a) * 9.0, 0, cos(a) * 9.0), 0.8)


# ---------------------------------------------------------------- what the town stands on, and what stands far below

## The edge of the island on the map, metres from the middle: a rounded square, longer at the back. The shader town.gdshader has the same shape
static func edge(turn: float) -> Vector2:
	var d := Vector2(cos(turn), sin(turn))
	var q := d / Town.WIDE
	q.y *= 0.90 if d.y < 0.0 else 1.14
	return d * 1.2 / pow(pow(absf(q.x), 3.0) + pow(absf(q.y), 3.0), 1.0 / 3.0)


## Walls of arches going down into the clouds, and the balustrade round the garden
static func _isle(k: Kit) -> void:
	k.seg = 4.0
	var n := 84
	for i in n:
		var a := edge(TAU * i / n)
		var b := edge(TAU * (i + 1) / n)
		var p := Vector3(b.x, 0, b.y)      # seen from outside, b is on the left
		var q := Vector3(a.x, 0, a.y)
		var out := Vector3(a.x + b.x, 0, a.y + b.y).normalized()
		var wall := func(y0: float, y1: float, o0: float, o1: float, tile: String) -> void:
			k.quad(p + out * o0 + Vector3(0, y0, 0), q + out * o0 + Vector3(0, y0, 0), q + out * o1 + Vector3(0, y1, 0), p + out * o1 + Vector3(0, y1, 0), tile, tile != "marble" and tile != "ashlar", false)
		# down: a cornice, arches, a ledge, taller arches, then rough stone into the clouds
		wall.call(0.04, 0.04, -0.7, 0.35, "marble")
		wall.call(0.04, -0.5, 0.35, 0.25, "cornice")
		wall.call(-0.5, -4.6, 0.0, 0.0, "arcade")
		wall.call(-4.6, -4.6, 0.0, 0.5, "marble")
		wall.call(-4.6, -5.1, 0.5, 0.4, "cornice")
		wall.call(-5.1, -11.0, 0.3, 0.3, "arcade")
		wall.call(-11.0, -11.0, 0.3, 0.9, "marble")
		wall.call(-11.0, -26.0, 0.9, 1.6, "ashlar")
		# the balustrade. It is seen from both sides
		var h := Vector3(0, 0.62, 0)
		k.both(p + h - out * 0.1, q + h - out * 0.1, q - out * 0.1, p - out * 0.1, "baluster")
		k.quad(p + h - out * 0.24, q + h - out * 0.24, q + h + out * 0.04, p + h + out * 0.04, "marble", false, false)
		k.quad(q + h - out * 0.24, p + h - out * 0.24, p + h - out * 0.24 - Vector3(0, 0.1, 0), q + h - out * 0.24 - Vector3(0, 0.1, 0), "marble", false, false)
		if i % 4 == 0:
			k.box(q - out * 0.1 + Vector3(0, 0.02, 0), Vector3(0.42, 0.82, 0.42), "marble", "gold", {"noshade": 1})
	k.move = Kit.RISE                     # water leaves the garden here and falls into the sky
	k.speed = 0.35
	for f: Vector2 in Town.FALLS:
		var e := edge(f.angle())
		var out := e.normalized()
		var side := Vector2(-out.y, out.x)
		var c := Vector3(e.x, 0, e.y) + Vector3(out.x, 0, out.y) * 0.4
		var s := Vector3(side.x, 0, side.y) * 1.7
		var o := Vector3(out.x, 0, out.y)
		k.quad(c + s + Vector3(0, 0.1, 0), c - s + Vector3(0, 0.1, 0), c - s + o * 0.7 - Vector3(0, 2.0, 0), c + s + o * 0.7 - Vector3(0, 2.0, 0), "fall", false, false)
		k.quad(c + s + o * 0.7 - Vector3(0, 2.0, 0), c - s + o * 0.7 - Vector3(0, 2.0, 0), c - s * 1.5 + o * 1.2 - Vector3(0, 22.0, 0), c + s * 1.5 + o * 1.2 - Vector3(0, 22.0, 0), "fall", false, false)
	k.move = Kit.STILL


## Towers of a city further down. They stand in the clouds, so only the upper part is there
static func _spire(k: Kit, level: int) -> void:
	k.seg = 5.0
	match level:
		0:                                # a gothic needle
			var w := 6.0
			for i in 4:
				var h: float = [15.0, 9.0, 6.0, 4.0][i]
				var y: float = [0.0, 15.0, 24.0, 30.0][i]
				k.box(Vector3(0, y, 0), Vector3(w, h, w), "gothic", "marble", {"smooth": 1, "in": Vector2(0.15, 0.15)})
				k.box(Vector3(0, y + h - 0.4, 0), Vector3(w + 0.5, 0.5, w + 0.5), "cornice", "marble", {"noshade": 1})
				for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
					k.can(Vector3(q.x * w * 0.5, y + h, q.y * w * 0.5), w * 0.09, 2.6, "marble", "", 6, 0.02)
				w *= 0.72
			k.can(Vector3(0, 34.0, 0), 1.3, 11.0, "domewhite", "", 8, 0.04)
		1:                                # a drum with a gold dome
			k.can(Vector3(0, 0, 0), 5.0, 16.0, "arcade", "marble", 18, 4.6, 5.4)
			k.can(Vector3(0, 16.0, 0), 5.2, 0.8, "cornice", "marble", 18)
			k.can(Vector3(0, 16.8, 0), 3.8, 5.0, "arcade", "marble", 16)
			_dome(k, Vector3(0, 21.8, 0), 3.9, 3.8, "domegold", 18)
		2:                                # a block of the business district
			for i in 4:
				var w: float = [7.0, 5.4, 3.8, 2.2][i]
				k.box(Vector3(0.4 * i, [0.0, 18.0, 26.0, 32.0][i], 0), Vector3(w, [18.0, 8.0, 6.0, 5.0][i], w * 0.9), "gothic", "marble", {"smooth": 1})
			k.can(Vector3(1.2, 37.0, 0), 0.7, 8.0, "gold", "", 7, 0.02)


## One arch of a viaduct, 12 m long along x, its road at y = 0
static func _bridge(k: Kit) -> void:
	k.seg = 4.0
	_arch(k, Vector3(0, -22.0, 1.7), 12.0, 22.0, 3.4, 4.6, 16.0, "ashlar", "marble", 14)
	_band(k, Vector3(0, -22.0, 1.76), 4.6, 16.0, 0.3, "marble", 16)
	k.box(Vector3(0, -0.6, 0), Vector3(12.0, 0.6, 4.0), "cornice", "marble", {"low": true, "smooth": 1})
	for z: float in [1.85, -1.85]:
		k.both(Vector3(-6, 0.62, z), Vector3(6, 0.62, z), Vector3(6, 0, z), Vector3(-6, 0, z), "baluster")
		k.box(Vector3(0, 0.6, z), Vector3(12.0, 0.09, 0.24), "marble", "marble", {"noshade": 1})
	for x: float in [-6.0, 0.0]:
		k.box(Vector3(x, 0.02, 1.85), Vector3(0.45, 0.85, 0.45), "marble", "gold", {"noshade": 1})
