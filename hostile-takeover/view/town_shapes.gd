extends RefCounted
## What stands in the town (view/town.gd), made of the same parts as the company's own buildings. Sizes in picture metres, see model_kit.gd.
## model_shapes.gd asks for these: build("town_...") there, and test/models_bake.gd saves them like the rest.

const Kit := preload("model_kit.gd")
const WARM := Color(1.0, 0.62, 0.24)
const ROSE := Color(1.0, 0.45, 0.55)
const MINT := Color(0.45, 1.0, 0.7)
const GOLD := Color(1.0, 0.80, 0.45)
const TURNED := {"town_stall": 22.0, "town_clinic": -24.0, "town_pawn": 24.0, "town_canteen": 16.0, "town_stamp": 32.0, "town_lamp": 20.0, "town_desk": 14.0, "town_house": 20.0}


static func build(k: Kit, kind: String, level: int, real: Array) -> void:
	match kind:
		"town_stall": _stall(k, real)
		"town_clinic": _clinic(k, real)
		"town_pawn": _pawn(k, real)
		"town_canteen": _canteen(k, real)
		"town_stamp": _stamp(k, real)
		"town_lamp": _lamp(k, real)
		"town_desk": _desk(k, real)
		"town_house": _house(k, level, real)


static func _crate(k: Kit, p: Vector3, s: float, yaw := 0.0) -> void:
	var keep := k.at
	k.at = k.on(p, yaw)
	k.box(Vector3.ZERO, Vector3(s, s * 0.9, s), "crate", "cratetop", {"fits": true, "fit_top": true})
	k.at = keep


## Cloth over a counter, in stripes, from high at the back to low at the front
static func _awning(k: Kit, a: Vector3, w: float, deep: float, drop: float, tiles: Array, n := 7) -> void:
	for i in n:
		var x0 := a.x + w * i / n
		var x1 := a.x + w * (i + 1) / n
		var tile: String = tiles[i % tiles.size()]
		var f := Vector3(0, -drop, deep)
		k.quad(Vector3(x0, a.y, a.z), Vector3(x1, a.y, a.z), Vector3(x1, a.y, a.z) + f, Vector3(x0, a.y, a.z) + f, tile, false, false)
		k.quad(Vector3(x0, a.y, a.z) + f, Vector3(x1, a.y, a.z) + f, Vector3(x1, a.y - 0.24, a.z) + f, Vector3(x0, a.y - 0.24, a.z) + f, tile, false, false)
		k.tri(Vector3(x0, a.y - 0.24, a.z) + f, Vector3(x1, a.y - 0.24, a.z) + f, Vector3((x0 + x1) * 0.5, a.y - 0.4, a.z) + f, tile)


static func _lantern(k: Kit, p: Vector3, hang: float, color := WARM, tile := "amber") -> void:
	k.move = Kit.SWING
	k.pivot = p
	k.bar(p, p - Vector3(0, hang, 0), 0.03, "beam")
	k.box(p - Vector3(0, hang + 0.26, 0), Vector3(0.18, 0.26, 0.18), tile, "steelflat", {"noshade": 1})
	k.move = Kit.STILL
	k.halo(p - Vector3(0, hang + 0.12, -0.08), 0.85, Color(color, 0.7))
	k.lamp(p - Vector3(0, hang + 0.15, -0.2), color, 1.2, 2.2)


static func _bottle(k: Kit, p: Vector3, tile: String, h := 0.3) -> void:
	k.can(p, 0.08, h * 0.65, tile, "", 6)
	k.can(p + Vector3(0, h * 0.65, 0), 0.08, h * 0.15, tile, "", 6, 0.03)
	k.can(p + Vector3(0, h * 0.8, 0), 0.035, h * 0.2, "crate", "crate", 5)


## Miss Margin's: a container with one side cut open, a counter and a striped awning
static func _stall(k: Kit, real: Array) -> void:
	k.box(Vector3(0, 0, 0), Vector3(5.2, 0.14, 3.4), "wood", "wood", {"noshade": 1})
	k.box(Vector3(0, 0.14, -1.0), Vector3(4.6, 2.2, 1.3), "ribred", "roofrib")
	k.box(Vector3(0, 0.5, -0.33), Vector3(3.9, 1.45, 0.06), "dark", "")
	for y: float in [0.85, 1.4]:          # shelves with wares
		k.box(Vector3(0, y, -0.2), Vector3(3.8, 0.07, 0.3), "wood", "wood", {"noshade": 1})
	for i in 8:
		var x := -1.65 + i * 0.47
		if i % 3 == 0:
			_bottle(k, Vector3(x, 0.92, -0.16), ["amber", "blue", "red"][i / 3], 0.36)
		else:
			_crate(k, Vector3(x, 0.92, -0.18), 0.26 + 0.05 * (i % 2), 0.2 * i)
		k.box(Vector3(x, 1.47, -0.18), Vector3(0.2 + 0.08 * (i % 2), 0.16 + 0.07 * (i % 3), 0.2), ["steelflat", "piperust", "ceramic", "amber"][i % 4], "", {"noshade": 1})
	k.box(Vector3(0, 0.14, 0.75), Vector3(4.2, 0.72, 0.55), "crate", "wood")          # the counter
	k.box(Vector3(0, 0.86, 0.75), Vector3(4.4, 0.08, 0.7), "wood", "wood", {"low": true})
	k.box(Vector3(-1.5, 0.94, 0.7), Vector3(0.44, 0.3, 0.34), "ribdark", "steelflat", {"front": "controls", "fit": true})      # the till
	k.box(Vector3(0.1, 0.94, 0.75), Vector3(0.7, 0.05, 0.4), "blue", "bluewin")
	for i in 3:
		k.can(Vector3(1.2 + 0.18 * i, 0.94, 0.75 + 0.08 * (i % 2)), 0.07, 0.08 + 0.07 * i, "amber", "amber", 7)
	_awning(k, Vector3(-2.5, 2.5, -0.35), 5.0, 1.75, 0.62, ["red", "ceramic"], 9)
	for x: float in [-2.4, 2.4]:
		k.can(Vector3(x, 0, 1.36), 0.05, 1.8, "beamrust", "", 5)
	for x: float in [-1.3, 0.4, 1.9]:
		_lantern(k, Vector3(x, 1.9, 1.2), 0.18)
	k.box(Vector3(0, 2.34, -0.95), Vector3(2.0, 0.86, 0.14), "wood", "wood")          # the sign: a coin
	k.halo(Vector3(0, 2.8, -0.8), 0.9, Color(GOLD, 0.5))
	k.can(Vector3(0, 2.52, -0.84), 0.27, 0.5, "amber", "amber", 10)
	_crate(k, Vector3(2.55, 0, 0.3), 0.6, 0.25)
	_crate(k, Vector3(2.5, 0.54, 0.25), 0.42, -0.2)
	_crate(k, Vector3(-2.6, 0, 0.9), 0.52, 0.5)
	k.can(Vector3(-2.65, 0, 0.1), 0.24, 0.6, "drum", "platefine", 8)
	k.box(Vector3(-1.7, 2.34, -1.1), Vector3(0.7, 0.45, 0.6), "ribblue", "platefine")
	real.append([Vector3(0.0, 1.8, 2.0), WARM, 2.3, 9.0])


## Dr. Copay's: a hut under a pill bottle as big as a car, with more bottles in the window
static func _clinic(k: Kit, real: Array) -> void:
	k.box(Vector3(0, 0, 0), Vector3(3.8, 0.16, 3.6), "slab", "concrete", {"noshade": 1})
	k.box(Vector3(0, 0.16, -0.35), Vector3(3.2, 1.75, 2.3), "ribgrey", "plateroof")
	k.box(Vector3(0, 1.91, -0.35), Vector3(3.5, 0.14, 2.6), "beam", "plateroof", {"low": true})
	k.box(Vector3(-0.75, 0.16, 0.83), Vector3(0.85, 1.35, 0.08), "doorwarm", "beam", {"fit": true})
	k.box(Vector3(0.65, 0.62, 0.83), Vector3(1.5, 0.86, 0.06), "dark", "")          # the window
	k.box(Vector3(0.65, 0.56, 0.95), Vector3(1.7, 0.08, 0.36), "wood", "wood", {"low": true})
	for i in 6:
		var tile: String = ["violet", "blue", "red", "tealbar", "amber", "blue"][i]
		_bottle(k, Vector3(0.05 + i * 0.24, 0.64, 0.98), tile, 0.34 + 0.1 * (i % 3))
	k.halo(Vector3(0.65, 0.9, 1.05), 0.9, Color(MINT, 0.45))
	k.lamp(Vector3(0.65, 0.95, 1.35), MINT, 1.0, 2.0)
	_awning(k, Vector3(-0.15, 1.8, 0.8), 1.65, 0.7, 0.3, ["tealbar", "ceramic"], 6)
	# the pill bottle, and a pill leaning on it
	k.can(Vector3(0.1, 2.05, -0.5), 0.72, 1.15, "orange", "", 12)
	k.can(Vector3(0.1, 2.3, -0.5), 0.735, 0.55, "ceramic", "", 12)
	k.can(Vector3(0.1, 3.2, -0.5), 0.72, 0.12, "orange", "", 12, 0.55)
	k.can(Vector3(0.1, 3.3, -0.5), 0.62, 0.34, "ceramic", "ceramic", 12)
	k.box(Vector3(0.1, 2.5, 0.2), Vector3(0.5, 0.12, 0.1), "tealbar", "tealbar", {"noshade": 1})
	k.box(Vector3(0.1, 2.4, 0.2), Vector3(0.14, 0.32, 0.1), "tealbar", "tealbar", {"noshade": 1})
	k.halo(Vector3(0.1, 2.6, 0.35), 1.0, Color(MINT, 0.6))
	k.lamp(Vector3(0.1, 2.6, 0.7), MINT, 1.0, 2.2)
	k.can(Vector3(1.15, 2.05, 0.2), 0.2, 0.3, "red", "", 8)
	k.can(Vector3(1.15, 2.35, 0.2), 0.2, 0.3, "ceramic", "ceramic", 8, 0.15)
	k.can(Vector3(-1.2, 2.05, -0.8), 0.11, 1.1, "stack", "dark", 7)
	k.puff(Vector3(-1.2, 3.2, -0.8), "steam")
	k.box(Vector3(-1.55, 0.16, 1.2), Vector3(0.55, 0.3, 0.45), "crate", "plants", {})
	k.box(Vector3(1.6, 0.16, 1.35), Vector3(0.5, 0.3, 0.45), "crate", "plants", {})
	_lantern(k, Vector3(-0.75, 1.75, 1.05), 0.12)
	real.append([Vector3(0.4, 1.4, 2.0), Color(0.7, 1.0, 0.75), 1.9, 8.0])


## Uncle Lien's: bars before the window, somebody's old things outside and three gold balls over the door
static func _pawn(k: Kit, real: Array) -> void:
	k.box(Vector3(0, 0, 0), Vector3(3.8, 0.16, 3.6), "slab", "concrete", {"noshade": 1})
	k.box(Vector3(0, 0.16, -0.4), Vector3(3.3, 2.0, 2.2), "bunker", "plateroof")
	k.box(Vector3(0, 2.16, -0.4), Vector3(3.6, 0.2, 2.5), "beamrust", "roofrib", {"low": true})
	k.box(Vector3(-0.5, 2.36, -0.7), Vector3(1.9, 0.9, 1.3), "ribdark", "plateroof")
	k.box(Vector3(-0.5, 2.5, -0.03), Vector3(1.3, 0.5, 0.05), "winwarm", "", {})
	k.box(Vector3(0.85, 0.16, 0.73), Vector3(0.9, 1.45, 0.08), "entrance", "beam", {"fit": true})
	k.box(Vector3(-0.65, 0.65, 0.72), Vector3(1.6, 0.95, 0.06), "rack", "", {"fit": true})
	for i in 7:
		k.box(Vector3(-1.35 + i * 0.235, 0.62, 0.82), Vector3(0.05, 1.0, 0.05), "beam", "", {"noshade": 1})
	k.box(Vector3(-0.65, 1.6, 0.82), Vector3(1.75, 0.08, 0.12), "beamrust", "beamrust", {"noshade": 1})
	k.box(Vector3(-0.65, 0.56, 0.82), Vector3(1.75, 0.08, 0.12), "beamrust", "beamrust", {"noshade": 1})
	# three balls on a bracket
	k.bar(Vector3(0.85, 2.7, 0.6), Vector3(0.85, 2.7, 1.45), 0.08, "beam")
	k.bar(Vector3(0.35, 2.55, 1.35), Vector3(1.35, 2.55, 1.35), 0.06, "beam")
	for q: Vector3 in [Vector3(0.4, 2.08, 1.35), Vector3(1.3, 2.08, 1.35), Vector3(0.85, 1.86, 1.4)]:
		k.can(q, 0.08, 0.1, "amber", "", 9, 0.22)
		k.can(q + Vector3(0, 0.1, 0), 0.22, 0.14, "amber", "", 9)
		k.dome(q + Vector3(0, 0.24, 0), 0.22, 0.18, "amber", 9)
	k.halo(Vector3(0.85, 2.15, 1.6), 1.2, Color(GOLD, 0.6))
	k.lamp(Vector3(0.85, 2.0, 1.8), GOLD, 1.2, 2.2)
	# what people left here
	_crate(k, Vector3(-1.45, 0.16, 1.25), 0.5, 0.2)
	k.bar(Vector3(-1.3, 0.62, 1.3), Vector3(-0.7, 1.35, 0.95), 0.07, "steelflat")
	k.bar(Vector3(-1.5, 0.62, 1.2), Vector3(-1.75, 1.5, 1.05), 0.06, "steelflat")
	k.can(Vector3(-0.75, 0.16, 1.35), 0.2, 0.42, "drum", "dark", 8)
	k.box(Vector3(1.65, 0.16, 1.15), Vector3(0.45, 0.8, 0.35), "wood", "wood")          # a clock
	k.disc(Vector3(1.65, 0.97, 1.15), 0.12, "ceramic", 8)
	k.can(Vector3(1.35, 2.36, -1.0), 0.14, 0.9, "stack", "dark", 7)
	k.puff(Vector3(1.35, 3.3, -1.0), "smoke")
	_lantern(k, Vector3(-1.5, 2.1, 0.95), 0.14)
	real.append([Vector3(0.4, 1.5, 2.0), GOLD, 2.0, 8.0])


## Per Diem's: a cart with a pot nobody has ever seen the bottom of, and a table for everybody
static func _canteen(k: Kit, real: Array) -> void:
	k.box(Vector3(0, 0.35, -0.2), Vector3(3.0, 0.75, 1.1), "crate", "wood", {"low": true})
	k.box(Vector3(0, 1.1, -0.2), Vector3(3.2, 0.09, 1.3), "wood", "wood", {"low": true})
	for x: float in [-1.0, 1.0]:          # wheels
		_flat(k, Vector3(x, 0.02, 0.42), 0.72, 0.72, "wheel")
	k.bar(Vector3(1.6, 0.75, -0.2), Vector3(2.15, 0.95, -0.2), 0.07, "beamrust")
	k.can(Vector3(-0.75, 1.19, -0.25), 0.42, 0.55, "tankband", "", 11, 0.46)          # the pot
	k.can(Vector3(-0.75, 1.68, -0.25), 0.43, 0.05, "orange", "orange", 11)
	k.bar(Vector3(-0.6, 1.72, -0.25), Vector3(-0.25, 2.2, -0.3), 0.05, "steelflat")
	k.halo(Vector3(-0.75, 1.8, -0.1), 0.8, Color(WARM, 0.5))
	k.puff(Vector3(-0.75, 1.9, -0.25), "steam")
	for i in 4:                           # bread, pizza, cups
		k.dome(Vector3(0.0 + 0.24 * i, 1.19, 0.18), 0.12, 0.13, "crate", 7)
	k.can(Vector3(0.45, 1.19, -0.35), 0.28, 0.05, "orange", "amber", 11)
	k.can(Vector3(0.45, 1.24, -0.35), 0.28, 0.05, "orange", "amber", 11)
	for i in 3:
		k.can(Vector3(1.05 + 0.17 * i, 1.19, -0.4), 0.06, 0.16, "ceramic", "dark", 6)
	for x: float in [-1.45, 1.45]:
		k.can(Vector3(x, 1.1, -0.65), 0.045, 1.55, "beamrust", "", 5)
	_awning(k, Vector3(-1.8, 2.75, -0.75), 3.6, 1.5, 0.45, ["orange", "ceramic"], 9)
	for x: float in [-0.9, 0.9]:
		_lantern(k, Vector3(x, 2.25, 0.62), 0.14)
	k.box(Vector3(-2.1, 0, 0.75), Vector3(0.75, 1.05, 0.09), "wood", "wood")          # the menu
	k.box(Vector3(-2.1, 0.12, 0.81), Vector3(0.62, 0.82, 0.03), "dark", "")
	for i in 4:
		k.box(Vector3(-2.14 + 0.04 * (i % 2), 0.26 + 0.17 * i, 0.83), Vector3(0.38 - 0.08 * (i % 2), 0.05, 0.02), "ceramic", "", {"noshade": 1})
	k.can(Vector3(2.05, 0, 0.75), 0.22, 0.5, "drum", "wood", 8)
	_crate(k, Vector3(1.95, 0, -0.75), 0.55, 0.2)
	real.append([Vector3(0.0, 1.7, 1.4), WARM, 2.0, 8.0])


static func _flat(k: Kit, a: Vector3, w: float, h: float, tile: String) -> void:
	k.quad(a + Vector3(-w * 0.5, h, 0), a + Vector3(w * 0.5, h, 0), a + Vector3(w * 0.5, 0, 0), a + Vector3(-w * 0.5, 0, 0), tile, true, false)


## The monument in the middle: the stamp that let everybody go
static func _stamp(k: Kit, real: Array) -> void:
	k.can(Vector3.ZERO, 2.0, 0.16, "slab", "concrete", 12)
	k.can(Vector3(0, 0.16, 0), 1.6, 0.18, "slab", "concrete", 12)
	k.can(Vector3(0, 0.34, 0), 1.25, 0.2, "bunker", "slab", 12)
	k.box(Vector3(0, 0.54, 0), Vector3(1.75, 0.1, 1.15), "red", "red", {"noshade": 1})      # ink
	k.box(Vector3(0, 0.64, 0), Vector3(1.8, 0.4, 1.2), "wood", "wood", {"in": Vector2(0.06, 0.06)})
	k.box(Vector3(0, 1.04, 0), Vector3(1.5, 0.16, 0.95), "beamrust", "beamrust", {"in": Vector2(0.12, 0.1)})
	k.can(Vector3(0, 1.2, 0), 0.34, 0.25, "wood", "", 10, 0.2)
	k.can(Vector3(0, 1.45, 0), 0.2, 0.75, "wood", "", 10, 0.26)
	k.can(Vector3(0, 2.2, 0), 0.26, 0.2, "wood", "", 10, 0.5)
	k.can(Vector3(0, 2.4, 0), 0.5, 0.22, "wood", "", 10)
	k.dome(Vector3(0, 2.62, 0), 0.5, 0.36, "wood", 10, 3)
	k.can(Vector3(0, 1.42, 0), 0.24, 0.08, "amber", "amber", 10)
	k.halo(Vector3(0, 0.62, 0.75), 1.5, Color(ROSE, 0.55))
	k.lamp(Vector3(0, 0.7, 1.2), ROSE, 1.2, 2.4)
	for i in 8:                           # pink slips lying about its foot
		var a := TAU * i / 8.0 + 0.3
		var keep := k.at
		k.at = k.on(Vector3(cos(a) * 1.35, 0.35, sin(a) * 1.35), a * 2.0)
		k.box(Vector3.ZERO, Vector3(0.3, 0.02, 0.2), "ceramic", "ceramic" if i % 3 else "red", {"noshade": 1})
		k.at = keep
	for x: float in [-1.5, 1.5]:
		k.can(Vector3(x, 0.16, 1.05), 0.06, 0.34, "ceramic", "", 5)
		k.amber(Vector3(x, 0.56, 1.05), 1.0)
	real.append([Vector3(0, 1.4, 2.4), Color(1.0, 0.6, 0.5), 1.8, 9.0])


static func _lamp(k: Kit, real: Array) -> void:
	k.can(Vector3.ZERO, 0.22, 0.2, "beam", "beam", 8, 0.14)
	k.can(Vector3(0, 0.2, 0), 0.06, 2.0, "stack", "", 6)
	k.can(Vector3(0, 1.2, 0), 0.09, 0.08, "beamrust", "beamrust", 6)
	k.bar(Vector3(-0.34, 2.12, 0), Vector3(0.34, 2.12, 0), 0.05, "beam")
	k.box(Vector3(0, 2.18, 0), Vector3(0.3, 0.38, 0.3), "amber", "", {"noshade": 1})
	k.can(Vector3(0, 2.56, 0), 0.27, 0.2, "beam", "beam", 6, 0.05)
	for s: float in [-1.0, 1.0]:          # a pink slip on each arm
		k.move = Kit.SWING
		k.pivot = Vector3(0.3 * s, 2.12, 0)
		k.both(Vector3(0.3 * s - 0.09, 2.08, 0.02), Vector3(0.3 * s + 0.09, 2.08, 0.02), Vector3(0.3 * s + 0.09, 1.8, 0.02), Vector3(0.3 * s - 0.09, 1.8, 0.02), "ceramic", true)
		k.move = Kit.STILL
	k.halo(Vector3(0, 2.38, 0.15), 1.5, Color(WARM, 0.8))
	k.lamp(Vector3(0, 2.2, 0.3), WARM, 1.4, 2.6)
	k.pool(Vector3(0, 0.02, 0.3), Vector2(3.4, 2.6), Color(WARM, 0.25))
	real.append([Vector3(0, 2.0, 0.6), WARM, 1.9, 8.5])


## Ms. Clause's desk: paper to the edges, a candle and her own small stamp
static func _desk(k: Kit, real: Array) -> void:
	k.box(Vector3(0, 0.62, 0), Vector3(1.9, 0.1, 0.95), "wood", "wood", {"low": true})
	for x: float in [-0.65, 0.65]:
		k.box(Vector3(x, 0, 0), Vector3(0.5, 0.62, 0.8), "crate", "wood")
	for q: Array in [[-0.68, 0.0, 9, 0.1], [-0.3, -0.12, 6, -0.2], [0.72, -0.1, 12, 0.15]]:
		for i: int in q[2]:
			var keep := k.at
			k.at = k.on(Vector3(q[0], 0.72 + i * 0.045, q[1]), q[3] + 0.12 * (i % 3))
			k.box(Vector3.ZERO, Vector3(0.36, 0.04, 0.28), "ceramic", "ceramic", {"noshade": 1})
			k.at = keep
	k.box(Vector3(0.15, 0.72, 0.15), Vector3(0.4, 0.02, 0.3), "ceramic", "ceramic", {"noshade": 1})
	k.box(Vector3(0.4, 0.72, 0.25), Vector3(0.16, 0.06, 0.1), "red", "wood")
	k.can(Vector3(0.4, 0.78, 0.25), 0.03, 0.14, "wood", "", 5)
	k.dome(Vector3(0.4, 0.9, 0.25), 0.06, 0.06, "wood", 6)
	k.can(Vector3(-0.05, 0.72, -0.25), 0.05, 0.22, "ceramic", "", 6)
	k.amber(Vector3(-0.05, 1.0, -0.25), 1.2)
	_crate(k, Vector3(1.35, 0, 0.1), 0.5, 0.2)
	k.box(Vector3(1.35, 0.45, 0.1), Vector3(0.34, 0.2, 0.28), "ceramic", "ceramic", {"noshade": 1})
	k.box(Vector3(-0.2, 0, 0.85), Vector3(0.34, 0.03, 0.26), "ceramic", "ceramic", {"noshade": 1})
	real.append([Vector3(0, 1.1, 0.8), WARM, 1.3, 5.5])


## Where they live: narrow houses made of what an office throws away. Three shapes
static func _house(k: Kit, level: int, real: Array) -> void:
	var w: float = [2.6, 3.4, 2.3][level]
	var wall: String = ["ribdark", "bunker", "ribblue"][level]
	var h: float = [2.6, 1.9, 3.3][level]
	k.box(Vector3.ZERO, Vector3(w, h, 2.2), wall, "plateroof")
	k.box(Vector3(0.1, h, 0.05), Vector3(w + 0.35, 0.16, 2.5), "beamrust", "roofrib", {"low": true})
	k.box(Vector3(-w * 0.22, 0, 1.12), Vector3(0.7, 1.3, 0.06), "doorside", "", {"fit": true})
	for y in int(h / 1.05):
		for x: float in [-w * 0.24, w * 0.24]:
			if y == 0 and x < 0.0:
				continue
			k.box(Vector3(x, 0.55 + y * 1.02, 1.11), Vector3(0.62, 0.55, 0.05), "winwarm", "", {"fit": true})
			k.halo(Vector3(x, 0.85 + y * 1.02, 1.2), 0.5, Color(WARM, 0.4))
	k.lamp(Vector3(w * 0.2, 1.0, 1.6), WARM, 1.0, 2.2)
	match level:
		0:                                # a second storey pushed out to one side
			k.box(Vector3(0.35, h + 0.16, -0.1), Vector3(w * 0.8, 1.2, 1.8), "wood", "plateroof")
			k.box(Vector3(0.45, h + 0.5, 0.82), Vector3(0.6, 0.5, 0.05), "winwarm", "", {"fit": true})
			k.box(Vector3(0.35, h + 1.36, -0.1), Vector3(w * 0.8 + 0.3, 0.14, 2.1), "beam", "roofrib", {"low": true})
			k.can(Vector3(-0.8, h + 0.16, -0.3), 0.13, 1.7, "stack", "dark", 7)
			k.puff(Vector3(-0.8, h + 1.9, -0.3), "smoke")
		1:
			k.box(Vector3(-0.7, h + 0.16, -0.2), Vector3(1.1, 0.7, 1.1), "ribgrey", "platefine")
			k.can(Vector3(0.95, h + 0.16, -0.3), 0.42, 0.85, "tankband", "steelflat", 9)
			k.dome(Vector3(0.95, h + 1.01, -0.3), 0.42, 0.25, "tank", 9)
			_awning(k, Vector3(-w * 0.45, 1.75, 1.1), w * 0.9, 0.7, 0.3, ["blue", "ceramic"], 7)
		2:
			k.mast(Vector3(0.5, h + 0.16, -0.3), 0.4, 0.2, 1.4, "trussrust", 3)
			k.amber(Vector3(0.5, h + 1.7, -0.3), 1.0, Color(1.0, 0.3, 0.3), "redlamp")
			k.box(Vector3(-0.5, h + 0.16, 0.1), Vector3(0.8, 0.4, 0.7), "platefine", "vent", {"fit_top": true})
	_crate(k, Vector3(w * 0.5 + 0.15, 0, 1.2), 0.5, 0.3)
	real.append([Vector3(0.0, 1.2, 2.0), WARM, 1.2, 6.0])
