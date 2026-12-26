extends RefCounted
## What every 3D building is made of. Sizes in picture metres (see model_kit.gd): x to the right, z towards the front, before the building's own turn.
## Each building is turned about 35 degrees, so you see its front, its left side and its roof, as in the old pictures.
## build(kind, level) makes the mesh from scratch, which takes seconds: test/models_bake.gd saves them all.

const Kit := preload("model_kit.gd")
const TownShapes := preload("town_shapes.gd")
const TILES := "res://assets/models/tiles.json"
const TURNED := {"hq": 35.0, "farm": 35.0, "drill": 32.0, "generator": 35.0, "refinery": 24.0, "kitchen": 33.0, "tower": 45.0, "factory": 33.0, "warehouse": 28.0,
	"barracks": 32.0, "armory": 30.0, "forge": 30.0, "shield": 45.0, "reactor": 45.0, "exchange": 38.0, "fence": 45.0,
	"camp": 30.0, "camp_store": 30.0, "mortar": 30.0, "mortar_tube": 30.0, "warp_pad": 30.0, "rampart": 0.0, "rampart_gate": 0.0, "package": 0.0,
	"base_steel": 0.0, "base_roof": 0.0, "base_door": 0.0, "base_vault": 0.0, "base_lock": 0.0, "base_box": 0.0}
const WARM := Color(1.0, 0.50, 0.14)
const COLD := Color(0.72, 0.84, 1.0)
const ICE := Color(0.80, 0.92, 1.0)      # cold white: was teal, which is the player's colour now
const BLUE := Color(0.25, 0.6, 1.0)
const GOLD := Color(1.0, 0.80, 0.45)     # was violet, which belongs to the Land
const FIRE := Color(1.0, 0.45, 0.1)


static func build(kind: String, level: int = 0) -> ArrayMesh:
	var k := Kit.new(deg_to_rad(TURNED.get(kind, TownShapes.TURNED.get(kind, 35.0))))
	k.tiles = JSON.parse_string(FileAccess.get_file_as_string(TownShapes.TILES if kind.begins_with("town_") else TILES)).tiles
	var real: Array = []                  # lamps for the game: [place, colour, energy, range]
	match kind:
		"hq": _hq(k, level, real)
		"farm": _farm(k, level, real)
		"drill": _drill(k, level, real)
		"generator": _generator(k, level, real)
		"refinery": _refinery(k, level, real)
		"kitchen": _kitchen(k, level, real)
		"tower": _tower(k, level, real)
		"factory": _factory(k, level, real)
		"warehouse": _warehouse(k, level, real)
		"barracks": _barracks(k, level, real)
		"armory": _armory(k, level, real)
		"forge": _forge(k, level, real)
		"shield": _shield(k, level, real)
		"reactor": _reactor(k, level, real)
		"exchange": _exchange(k, level, real)
		"fence": _fence(k)
		"camp": _camp(k, real)
		"camp_store": _camp_store(k, level)
		"mortar": _mortar(k, real)
		"mortar_tube": _mortar_tube(k)
		"warp_pad": _warp_pad(k, real)
		"rampart": _rampart(k)
		"rampart_gate": _rampart_gate(k, real)
		"base_steel": _base_steel(k)
		"base_roof": _base_roof(k, level)
		"base_door": _base_door(k, level, real)
		"base_vault": _base_vault(k, real)
		"base_lock": _base_lock(k, real)
		"base_box": _base_box(k, real)
		"package": _package(k, level)
		_: TownShapes.build(k, kind, level, real)
	var mesh := k.bake()
	var lamps := []
	for l: Array in real:
		lamps.append({"at": k.stretch(k.at * (l[0] as Vector3)), "color": l[1], "energy": l[2], "range": l[3]})
	mesh.set_meta("lamps", lamps)
	mesh.set_meta("smoke", k.smoke)
	var high := 0.0
	for v: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		high = maxf(high, v.y)
	mesh.set_meta("top", high)
	var box := mesh.get_aabb().grow(0.6)
	mesh.custom_aabb = box.merge(AABB(box.position, box.size + Vector3(0, 2, 0)))
	return mesh


# ---------------------------------------------------------------- small things that turn up everywhere

static func _crate(k: Kit, p: Vector3, s: float, yaw: float = 0.0) -> void:
	var keep := k.at
	k.at = k.on(p, yaw)
	k.box(Vector3.ZERO, Vector3(s, s * 0.9, s), "crate", "cratetop", {"fits": true, "fit_top": true})
	k.at = keep


static func _barrel(k: Kit, p: Vector3, tile: String = "barrel") -> void:
	k.can(p, 0.16, 0.42, tile, "platefine", 7)


## A box on a roof with a grille
static func _unit(k: Kit, p: Vector3, s: Vector3, fan: bool = false) -> void:
	k.box(p, s, "platefine", "platefine", {"front": "vent", "fit": true})
	if fan:
		k.disc(p + Vector3(0, s.y + 0.012, 0), minf(s.x, s.z) * 0.44, "dark", 8)
		_fan(k, p + Vector3(0, s.y + 0.04, 0), minf(s.x, s.z) * 0.42)


static func _fan(k: Kit, p: Vector3, r: float, speed: float = 0.7) -> void:
	k.move = Kit.TURN
	k.speed = speed
	k.pivot = p
	k.quad(p + Vector3(-r, 0, -r), p + Vector3(r, 0, -r), p + Vector3(r, 0, r), p + Vector3(-r, 0, r), "fan", true, false)
	k.move = Kit.STILL


## A dish that slowly turns
static func _dish(k: Kit, p: Vector3, r: float, speed: float = 0.06) -> void:
	k.move = Kit.TURN
	k.speed = speed
	k.pivot = Vector3.ZERO
	var keep := k.at
	k.at = k.at * Transform3D(Basis(Vector3.RIGHT, 1.0), p)
	k.disc(Vector3(0, 0.12, 0), r, "platefine", 9)
	k.can(Vector3(0, -0.06, 0), r * 0.35, 0.16, "tank", "", 9, r)
	k.at = keep
	k.move = Kit.STILL


## A painted sheet of company colour with the double arrow
static func _badge(k: Kit, a: Vector3, right: Vector3, s: float) -> void:
	var h := right * s * 0.5
	k.quad(a - h + Vector3(0, s, 0), a + h + Vector3(0, s, 0), a + h, a - h, "chevron", true, false)


static func _flat(k: Kit, a: Vector3, right: Vector3, w: float, h: float, tile: String, fit: bool = true) -> void:
	var x := right * w * 0.5
	k.quad(a - x + Vector3(0, h, 0), a + x + Vector3(0, h, 0), a + x, a - x, tile, fit, false)


const F := Vector3(0, 0, 1)
const R := Vector3(1, 0, 0)               # along the front, left to right
const L := Vector3(0, 0, 1)               # along the left side, back to front


# ---------------------------------------------------------------- the buildings

## Headquarters: a small cathedral of business. A hall between pillars, a gate under a rose window, two towers, and the board's glass floor on top.
static func _hq(k: Kit, level: int, real: Array) -> void:
	k.box(Vector3(0.1, 0, 0.05), Vector3(4.5, 0.2, 4.3), "concrete", "bunker", {"noshade": 1})
	k.box(Vector3(0.1, 0.2, -0.35), Vector3(3.7, 2.2, 2.9), "ribdark", "plateroof")
	for x: float in [-1.25, -0.72, 1.15, 1.85]:
		k.buttress(Vector3(x, 0.2, 1.1), F, 2.25)
	for z: float in [-1.55, -0.85, -0.15]:
		k.buttress(Vector3(-1.75, 0.2, z), Vector3.LEFT, 2.25)
	_flat(k, Vector3(1.5, 0.75, 1.112), R, 0.52, 1.25, "winwarm", false)
	for z: float in [-1.2, -0.5]:
		_flat(k, Vector3(-1.762, 0.75, z), L, 0.5, 1.0, "winwarm", false)
	# the gate
	k.box(Vector3(0.22, 0.2, 1.35), Vector3(1.45, 1.65, 0.95), "rib", "", {"front": "gate", "fit": true})
	k.gable(Vector3(0.22, 1.85, 1.35), Vector3(1.45, 1.35, 0.95), "plateroof", "rib", true, 0.12)
	k.quad(Vector3(-0.13, 2.68, 1.845), Vector3(0.57, 2.68, 1.845), Vector3(0.57, 1.98, 1.845), Vector3(-0.13, 1.98, 1.845), "skylight", false, false, Vector2(4.8, 4.8))
	for x: float in [-0.6, 1.04]:
		k.buttress(Vector3(x, 0.2, 1.72), F, 1.75, 0.16)
	k.stairs(Vector3(0.22, 0.0, 2.55), Vector3(0.22, 0.2, 1.95), 1.3, 3)
	for x: float in [-0.72, 1.16]:         # lamps on both sides of the way in
		k.can(Vector3(x, 0, 2.42), 0.09, 0.14, "stack", "", 7, 0.05)
		k.can(Vector3(x, 0.14, 2.42), 0.03, 0.95, "pipe", "", 5)
		k.can(Vector3(x, 1.09, 2.42), 0.05, 0.06, "piperust", "", 6, 0.12)
		k.amber(Vector3(x, 1.25, 2.42), 1.5)
		k.can(Vector3(x, 1.36, 2.42), 0.13, 0.10, "steelflat", "", 6, 0.03)
		k.spike(Vector3(x, 1.45, 2.42), 0.03, 0.16)
	# the round tower at the front corner
	var t := Vector3(-1.55, 0, 1.15)
	k.can(t, 0.70, 0.35, "stack", "steelflat", 12, 0.62)
	k.can(t + Vector3(0, 0.35, 0), 0.56, 3.0, "tankband", "", 12, -1.0, 2.0)
	for i in 5:                            # windows round it
		var a := -1.6 + i * 0.62
		var d := Vector3(sin(a), 0, cos(a))
		var r := Vector3(cos(a), 0, -sin(a))
		_flat(k, t + d * 0.575 + Vector3(0, 0.75 + 0.42 * (i % 2), 0), r, 0.30, 0.62, "cabwin", false)
		_flat(k, t + d * 0.60 + Vector3(0, 2.35, 0), r, 0.30, 0.78, "cabwin", false)
	k.can(t + Vector3(0, 3.25, 0), 0.58, 0.16, "piperust", "", 12, 0.72)
	k.can(t + Vector3(0, 3.41, 0), 0.72, 0.10, "steelflat", "", 12)
	for i in 10:
		var a := TAU * i / 10.0
		k.spike(t + Vector3(sin(a) * 0.68, 3.5, cos(a) * 0.68), 0.04, 0.24)
	_cone(k, t + Vector3(0, 3.5, 0), 0.62, 1.75)
	# the board's floor: glass all round, hanging over the hall
	k.box(Vector3(0.3, 2.42, -0.6), Vector3(3.3, 0.16, 2.2), "platefine", "steelflat", {"low": true})
	k.box(Vector3(0.3, 2.58, -0.6), Vector3(3.1, 1.03, 2.0), "officewin", "", {"fits": true, "left": "officeside", "back": "ribdark"})
	k.box(Vector3(0.3, 3.61, -0.6), Vector3(3.4, 0.16, 2.3), "platefine", "plateroof", {"low": true})
	for x: float in [-1.27, 0.3, 1.87]:
		k.box(Vector3(x, 2.58, 0.42), Vector3(0.13, 1.03, 0.13), "beam", "", {"noshade": 1})
	for x: float in [-1.0, 0.0, 1.0, 1.8]:
		k.bar(Vector3(x, 2.45, 0.48), Vector3(x, 2.0, 0.12), 0.09, "beamrust")
	k.halo(Vector3(0.3, 3.05, 0.6), 0.9, Color(WARM, 0.18))
	# the clock tower behind, with what listens to the markets
	var c := Vector3(1.45, 0, -1.55)
	k.box(c + Vector3(0, 0, 0), Vector3(1.05, 4.7, 1.05), "ribdark", "")
	k.box(c + Vector3(0, 4.7, 0), Vector3(1.2, 0.16, 1.2), "platefine", "steelflat", {"low": true})
	k.box(c + Vector3(0, 4.86, 0), Vector3(1.0, 0.95, 1.0), "drum", "", {"fits": true})
	k.box(c + Vector3(0, 5.81, 0), Vector3(1.2, 0.12, 1.2), "platefine", "steelflat", {"low": true})
	for x: float in [-0.56, 0.56]:
		for z: float in [-0.56, 0.56]:
			k.finial(c + Vector3(x, 5.93, z), 1.1)
	_pyramid(k, c + Vector3(0, 5.93, 0), 0.52, 1.7)
	k.amber(c + Vector3(0, 7.72, 0), 1.0, Color(1.0, 0.2, 0.12), "redlamp")
	# banners in blood red with the company's sign
	_banner(k, Vector3(-0.98, 1.95, 1.36), R, 0.42, 1.15)
	_banner(k, Vector3(1.45, 4.5, -1.01), R, 0.62, 1.35)
	_unit(k, Vector3(-0.75, 3.77, -1.1), Vector3(0.8, 0.4, 0.65), true)
	# lamps, pipes, clutter
	k.amber(Vector3(1.85, 1.35, 1.42), 1.0)
	k.amber(Vector3(-2.05, 1.35, -0.85), 1.0)
	k.pipe([Vector3(-1.98, 0, -1.75), Vector3(-1.98, 2.0, -1.75), Vector3(-1.98, 2.0, -1.2)], 0.06, "piperust")
	k.pipe([Vector3(2.05, 0, 0.2), Vector3(2.05, 2.5, 0.2), Vector3(1.9, 2.5, 0.0)], 0.06, "piperust")
	_crate(k, Vector3(1.75, 0.2, 1.75), 0.45, 0.15)
	_crate(k, Vector3(2.1, 0.2, 1.4), 0.38, -0.3)
	_crate(k, Vector3(1.8, 0.61, 1.72), 0.3, 0.6)
	_barrel(k, Vector3(-2.0, 0.2, 0.25), "piperust")
	_barrel(k, Vector3(-2.02, 0.2, -0.1))
	k.lamp(Vector3(0.22, 1.0, 2.4), WARM, 0.8, 1.9)
	k.lamp(Vector3(0.3, 2.6, 0.9), WARM, 0.35, 1.6)
	real.append([Vector3(0.2, 2.0, 3.0), WARM, 2.0, 10.0])
	real.append([Vector3(-2.7, 1.4, 0.8), Color(1.0, 0.6, 0.25), 1.0, 6.0])
	_cannon(k, Vector3(1.25, 3.77, -0.05))
	if level >= 1:                         # a strip in the company's colour, and a smaller tower on the right
		k.box(Vector3(0.3, 3.60, 0.56), Vector3(3.4, 0.07, 0.05), "neon", "neon", {"noshade": 1})
		k.box(Vector3(-1.41, 3.60, -0.6), Vector3(0.05, 0.07, 2.3), "neon", "neon", {"noshade": 1})
		var u := Vector3(2.12, 0, 0.75)
		k.can(u, 0.42, 0.3, "stack", "steelflat", 9, 0.38)
		k.can(u + Vector3(0, 0.3, 0), 0.33, 2.3, "tankband", "", 9, -1.0, 2.0)
		k.can(u + Vector3(0, 2.6, 0), 0.34, 0.12, "piperust", "steelflat", 9, 0.44)
		_cone(k, u + Vector3(0, 2.72, 0), 0.38, 1.15)
	if level >= 2:                         # another floor of glass
		k.box(Vector3(-0.45, 3.8, -0.8), Vector3(1.7, 0.85, 1.4), "officewin", "", {"fits": true, "left": "officeside", "back": "ribdark"})
		k.gable(Vector3(-0.45, 4.65, -0.8), Vector3(1.7, 1.0, 1.4), "plateroof", "ribred")
		k.box(Vector3(-0.45, 4.62, -0.08), Vector3(1.7, 0.07, 0.04), "neon", "neon", {"noshade": 1})
	if level >= 3:                         # the company's sign over everything
		for x: float in [-0.95, 0.05]:
			k.bar(Vector3(x, 4.7, -0.2), Vector3(x, 6.6, -0.2), 0.08)
		k.box(Vector3(-0.45, 5.45, -0.15), Vector3(1.5, 1.25, 0.12), "ribdark", "platefine")
		k.quad(Vector3(-1.05, 6.62, -0.08), Vector3(0.15, 6.62, -0.08), Vector3(0.15, 5.52, -0.08), Vector3(-1.05, 5.52, -0.08), "chevron", true, false)
		for y: float in [5.39, 6.7]:
			k.box(Vector3(-0.45, y, -0.15), Vector3(1.6, 0.08, 0.16), "neon", "neon", {"noshade": 1})
		k.finial(Vector3(-1.2, 6.75, -0.15), 1.3)
		k.finial(Vector3(0.3, 6.75, -0.15), 1.3)


## A pointed round roof
static func _cone(k: Kit, p: Vector3, r: float, h: float) -> void:
	var keep := k.at
	var n := 12
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var low := p + Vector3(sin(a), 0, cos(a)) * r
		var low2 := p + Vector3(sin(b), 0, cos(b)) * r
		k.tri(p + Vector3(0, h, 0), low2, low, "plateroof")
		if i % 2 == 0:
			k.bar(low, p + Vector3(0, h, 0), 0.03, "steelflat")
	k.finial(p + Vector3(0, h - 0.05, 0), 1.2)
	k.at = keep


## A pointed square roof
static func _pyramid(k: Kit, p: Vector3, r: float, h: float) -> void:
	var q := [Vector3(-r, 0, r), Vector3(r, 0, r), Vector3(r, 0, -r), Vector3(-r, 0, -r)]
	for i in 4:
		k.tri(p + Vector3(0, h, 0), p + q[(i + 1) % 4], p + q[i], "plateroof")
		k.bar(p + q[i], p + Vector3(0, h, 0), 0.06, "steelflat")
	k.finial(p + Vector3(0, h - 0.05, 0), 1.3)


## A cloth that hangs from a rod: p = the middle of the rod
static func _banner(k: Kit, p: Vector3, right: Vector3, w: float, h: float) -> void:
	var x := right * w * 0.5
	var out := Vector3.UP.cross(right).normalized() * -1.0
	if out.dot(F + Vector3.LEFT) < 0.0:
		out = -out
	k.bar(p - x * 1.25, p + x * 1.25, 0.05, "piperust")
	var a := p + out * 0.03
	k.quad(a - x, a + x, a + x - Vector3(0, h * 0.8, 0), a - x - Vector3(0, h * 0.8, 0), "red", false, false)
	k.tri(a - x - Vector3(0, h * 0.8, 0), a - Vector3(0, h, 0) , a + Vector3(0, -h * 0.8, 0), "red")
	k.tri(a + Vector3(0, -h * 0.8, 0), a - Vector3(0, h, 0), a + x - Vector3(0, h * 0.8, 0), "red")
	var s := w * 0.72
	var b := a + out * 0.012 - Vector3(0, h * 0.22, 0)
	k.quad(b - right * s * 0.5, b + right * s * 0.5, b + right * s * 0.5 - Vector3(0, s, 0), b - right * s * 0.5 - Vector3(0, s, 0), "chevron", true, false)


## The headquarters cannon on the roof: a turntable, a cradle and a long barrel pointing over the front of the house.
static func _cannon(k: Kit, p: Vector3) -> void:
	k.can(p, 0.5, 0.12, "tankband", "steelflat", 10)
	k.box(p + Vector3(-0.1, 0.12, -0.1), Vector3(0.55, 0.3, 0.5), "platefine", "plateroof", {"in": Vector2(0.03, 0.03)})
	var foot := p + Vector3(-0.15, 0.3, -0.2)
	var mouth := p + Vector3(0.55, 2.0, 0.85)
	k.move = Kit.KICK                     # the barrel slides back along itself when it fires
	k.pivot = (foot - mouth).normalized()
	k.pipe([foot, mouth], 0.15, "stack", 7)
	k.pipe([foot.lerp(mouth, 0.9), foot.lerp(mouth, 1.03)], 0.2, "piperust", 7)
	k.move = Kit.STILL
	k.pipe([foot.lerp(mouth, 0.05), foot.lerp(mouth, 0.4)], 0.2, "beamrust", 7)
	for x: float in [-0.3, 0.3]:          # two struts hold it up
		k.bar(foot.lerp(mouth, 0.5), p + Vector3(x + 0.25, 0.12, 0.38), 0.05, "beam")
	k.box(p + Vector3(-0.42, 0.12, 0.28), Vector3(0.26, 0.2, 0.2), "hazbox", "dark", {"fits": true})
	k.amber(p + Vector3(-0.42, 0.36, 0.28), 0.9)


static func _glasshouse(k: Kit, p: Vector3, s: Vector3) -> void:
	var x := s.x * 0.5
	var z := s.z * 0.5
	var w := s.y * 0.55
	var keep := k.at
	k.at = k.on(p)
	k.box(Vector3.ZERO, Vector3(s.x + 0.1, 0.12, s.z + 0.1), "platefine", "slab", {"noshade": 1})
	k.box(Vector3(0, 0.1, 0), Vector3(s.x - 0.1, 0.26, s.z - 0.1), "plants", "plants", {"noshade": 1})
	for i in 5:                           # taller ones here and there
		k.box(Vector3(-x + s.x * (i + 0.5) / 5.0, 0.3, (0.12 if i % 2 else -0.14) * s.z), Vector3(0.24, 0.16 + 0.05 * (i % 3), 0.24), "plants", "plants", {"noshade": 1, "in": Vector2(0.05, 0.05), "back": ""})
	k.box(Vector3(0, s.y - 0.24, 0), Vector3(s.x - 0.2, 0.06, 0.1), "tealbar", "tealbar", {"noshade": 1})
	var a := Vector3(-x, 0.1, z)
	var up := Vector3(0, w, 0)
	var ridge := Vector3(0, s.y, 0)
	var keep_seg := k.seg
	k.seg = 99.0
	k.quad(a + up, Vector3(x, 0.1, z) + up, Vector3(x, 0.1, z), a, "glass", false, false)
	k.quad(Vector3(-x, 0, 0) + ridge, Vector3(x, 0, 0) + ridge, Vector3(x, 0.1, z) + up, a + up, "glass", false, false)
	k.quad(Vector3(x, 0, 0) + ridge, Vector3(-x, 0, 0) + ridge, Vector3(-x, 0.1, -z) + up, Vector3(x, 0.1, -z) + up, "glass", false, false)
	k.quad(Vector3(-x, 0.1, -z) + up, a + up, a, Vector3(-x, 0.1, -z), "glass", false, false)
	k.tri(Vector3(-x, 0, 0) + ridge, a + up, Vector3(-x, 0.1, -z) + up, "glass")
	k.seg = keep_seg
	for e: float in [-x, x]:              # frame
		k.bar(Vector3(e, 0.1, z), Vector3(e, 0.1, z) + up, 0.07, "pipe")
		k.bar(Vector3(e, 0.1, z) + up, Vector3(e, 0, 0) + ridge, 0.07, "pipe")
	k.bar(Vector3(-x, 0.1, -z) + up, Vector3(-x, 0, 0) + ridge, 0.07, "pipe")
	k.bar(Vector3(-x, 0, 0) + ridge, Vector3(x, 0, 0) + ridge, 0.07, "pipe")
	k.bar(a + up, Vector3(x, 0.1, z) + up, 0.05, "pipe")
	for o: float in [-0.6, 0.6]:
		k.halo(Vector3(o * x, w, z * 0.5), 0.7, Color(ICE, 0.16))
	k.lamp(Vector3(0, 0.7, z + 0.5), ICE, 0.6, 1.5)
	k.lamp(Vector3(-x - 0.4, 0.7, 0), ICE, 0.7, 1.6)
	k.at = keep


static func _silo(k: Kit, p: Vector3, r: float, h: float) -> void:
	k.can(p, r + 0.06, 0.3, "stack", "", 11)
	k.can(p + Vector3(0, 0.3, 0), r, h - 0.3, "tankband", "", 11, -1.0, 2.4)
	k.dome(p + Vector3(0, h, 0), r, r * 0.42, "tankband", 11, 2)
	k.can(p + Vector3(0, h + r * 0.38, 0), 0.12, 0.2, "stack", "steelflat", 6)
	for i in 5:                           # a crown of railing on the front half
		var a := -1.5 + i * 0.62
		var b := a + 0.62
		k.rail([p + Vector3(sin(a) * r, h, cos(a) * r), p + Vector3(sin(b) * r, h, cos(b) * r)], "rail", 0.32)


static func _farm(k: Kit, level: int, real: Array) -> void:
	k.box(Vector3(0.1, 0, 0.35), Vector3(2.9, 0.42, 2.05), "plate", "platefine", {})
	_glasshouse(k, Vector3(0.28, 0.42, 0.88), Vector3(2.2, 0.98, 0.86))
	_glasshouse(k, Vector3(-0.15, 0.42, -0.16), Vector3(2.2, 0.98, 0.86))
	# the shed and the silo behind
	k.box(Vector3(-0.72, 0, -1.2), Vector3(1.55, 1.95, 0.95), "ribdark", "plateroof", {})
	k.flood(Vector3(-0.55, 1.85, -0.73), F, 0.8, 0.8)
	k.can(Vector3(-0.9, 1.95, -1.2), 0.2, 0.3, "tankband", "", 8)
	k.dome(Vector3(-0.9, 2.25, -1.2), 0.2, 0.16, "tankband", 8, 2)
	_silo(k, Vector3(0.75, 0, -1.15), 0.68, 3.35)
	k.ladder(Vector3(0.22, 0.3, -0.72), 3.1, Vector3(-0.77, 0, 0.64))
	k.pipe([Vector3(0.75, 3.75, -1.15), Vector3(0.75, 3.95, -1.15), Vector3(-0.15, 3.95, -1.0), Vector3(-0.15, 1.95, -1.0)], 0.07)
	k.pipe([Vector3(1.5, 0, -0.75), Vector3(1.5, 2.2, -0.75), Vector3(1.25, 2.4, -0.9)], 0.06, "piperust")
	k.amber(Vector3(0.75, 3.85, -0.75), 1.1)
	k.amber(Vector3(0.35, 1.7, -0.5), 1.0)
	k.amber(Vector3(1.4, 1.75, -0.8), 1.0)
	# in front: containers and a gas bottle
	k.container(Vector3(-1.45, 0, 0.75), Vector3(0.72, 0.72, 1.5), 0.0, "rib", {"left": "contdoor", "fit": true, "front": "ribdark"})
	k.halo(Vector3(-1.86, 0.45, 0.4), 0.4, Color(WARM, 0.5))
	k.halo(Vector3(-1.86, 0.4, 1.1), 0.4, Color(WARM, 0.5))
	k.can(Vector3(1.7, 0, 0.35), 0.2, 0.7, "tank", "", 8)
	k.dome(Vector3(1.7, 0.7, 0.35), 0.2, 0.16, "tank", 8, 2)
	k.box(Vector3(0.95, 0, 1.5), Vector3(0.42, 0.5, 0.35), "platefine", "vent", {"fit_top": true})
	k.box(Vector3(0.0, 0, 1.55), Vector3(0.36, 0.36, 0.36), "ribdark", "platefine")
	_crate(k, Vector3(-0.55, 0, 1.65), 0.36, 0.2)
	k.amber(Vector3(1.3, 0.3, 1.42), 1.1)
	k.rail([Vector3(-1.05, 0.42, 1.38), Vector3(1.52, 0.42, 1.38)], "rail", 0.2)
	real.append([Vector3(0.0, 1.6, 2.6), ICE, 1.3, 8.0])
	real.append([Vector3(1.4, 1.6, 0.4), WARM, 0.9, 5.0])
	k.puff(Vector3(-0.9, 2.45, -1.2), "steam")
	if level >= 1:                        # a second, smaller silo
		_silo(k, Vector3(-0.05, 0, -1.55), 0.42, 2.75)
		k.box(Vector3(-0.72, 1.95, -0.78), Vector3(1.55, 0.09, 0.06), "neon", "neon", {"noshade": 1})
	if level >= 2:                        # a mirror mast of grow lamps over the glass
		for x: float in [-1.25, 1.45]:
			k.mast(Vector3(x, 0.42, -0.62), 0.16, 0.16, 1.7, "trussrust", 6)
		k.bar(Vector3(-1.25, 2.1, -0.62), Vector3(1.45, 2.1, -0.62), 0.1, "piperust")
		for x: float in [-0.75, 0.1, 0.95]:
			k.box(Vector3(x, 1.92, -0.55), Vector3(0.55, 0.12, 0.2), "tealbar", "platefine", {"noshade": 1})
			k.halo(Vector3(x, 1.95, -0.45), 0.6, Color(ICE, 0.5))


static func _track(k: Kit, p: Vector3, s: Vector3) -> void:
	var z := s.z * 0.5
	var y := s.y
	var x := s.x * 0.5
	var keep := k.at
	k.at = k.on(p)
	k.move = Kit.STILL
	k.quad(Vector3(-x, y, -z + 0.2), Vector3(x, y, -z + 0.2), Vector3(x, y, z - 0.2), Vector3(-x, y, z - 0.2), "tread", false, true)
	k.quad(Vector3(-x, y, z - 0.2), Vector3(x, y, z - 0.2), Vector3(x, y * 0.55, z), Vector3(-x, y * 0.55, z), "tread", false, true)
	k.quad(Vector3(-x, y * 0.55, z), Vector3(x, y * 0.55, z), Vector3(x, -0.4, z - 0.2), Vector3(-x, -0.4, z - 0.2), "tread", false, true)
	k.quad(Vector3(-x, y, -z + 0.2), Vector3(-x, y, z - 0.2), Vector3(-x, -0.3, z - 0.2), Vector3(-x, -0.3, -z + 0.2), "beam", false, true)
	k.quad(Vector3(-x, y, z - 0.2), Vector3(-x, y * 0.55, z), Vector3(-x, 0.0, z - 0.12), Vector3(-x, 0, z - 0.2), "beam", false, false)
	for i in 3:
		_flat(k, Vector3(-x - 0.02, y * 0.08, -z + 0.45 + i * (s.z - 0.9) * 0.5), L, y * 0.95, y * 0.82, "wheel")
	k.block(Vector3(0, y * 0.5, 0), Vector3(x, y * 0.5, z))
	k.at = keep


static func _drill(k: Kit, level: int, real: Array) -> void:
	_track(k, Vector3(-1.12, 0, -0.1), Vector3(0.62, 0.68, 2.9))
	_track(k, Vector3(1.12, 0, -0.1), Vector3(0.62, 0.68, 2.9))
	k.box(Vector3(0, 0.45, -0.45), Vector3(2.5, 0.28, 2.2), "platefine", "grate", {"low": true})
	# the engine house and the cab, back and left
	k.box(Vector3(-0.75, 0.73, -1.05), Vector3(1.0, 0.95, 0.95), "ribdark", "roofrib")
	k.box(Vector3(-0.85, 0.73, -0.2), Vector3(0.8, 0.88, 0.75), "cabwin", "platefine", {"fits": true})
	k.box(Vector3(-0.85, 1.61, -0.2), Vector3(0.92, 0.07, 0.86), "beam", "platefine", {"low": true})
	k.lamp(Vector3(-0.85, 1.2, 0.45), WARM, 0.8, 1.4)
	k.halo(Vector3(-0.85, 1.25, 0.24), 0.5, Color(WARM, 0.55))
	k.halo(Vector3(-1.28, 1.25, -0.2), 0.45, Color(WARM, 0.5))
	_unit(k, Vector3(0.85, 0.73, -1.0), Vector3(0.8, 0.7, 0.8), true)
	k.rail([Vector3(-1.25, 0.73, 0.6), Vector3(-0.5, 0.73, 0.6)], "rail", 0.4)
	k.rail([Vector3(0.65, 0.73, 0.6), Vector3(1.25, 0.73, 0.6)], "rail", 0.4)
	# the mast
	k.mast(Vector3(0.1, 0.73, 0.1), 0.78, 0.62, 3.9, "truss", 5)
	for y: float in [1.7, 3.1, 4.5]:
		k.box(Vector3(0.1, y, 0.1), Vector3(0.86, 0.12, 0.86), "beamrust", "", {"noshade": 1})
	k.box(Vector3(0.1, 0.73, 0.1), Vector3(0.3, 3.8, 0.3), "ribdark", "", {})
	k.box(Vector3(0.1, 4.62, 0.12), Vector3(0.9, 0.34, 0.95), "platefine", "beamrust", {"low": true})
	k.pipe([Vector3(-0.38, 5.12, 0.25), Vector3(0.58, 5.12, 0.25)], 0.22, "pipe", 8)
	for x: float in [-0.42, 0.06, 0.54]:
		k.pipe([Vector3(x, 5.12, 0.25), Vector3(x + 0.09, 5.12, 0.25)], 0.27, "piperust", 9)
	_flat(k, Vector3(-0.43, 4.9, 0.25), L, 0.46, 0.4, "wheel")
	k.bar(Vector3(0.1, 4.9, 0.6), Vector3(0.1, 4.75, 1.12), 0.12, "beamrust")
	for x: float in [-0.75, -0.95]:       # stays
		k.pipe([Vector3(x * 0.3, 4.5, -0.25), Vector3(x, 1.65, -1.35)], 0.03, "pipe", 3)
	k.pipe([Vector3(0.45, 4.5, -0.2), Vector3(1.1, 1.4, -1.2)], 0.03, "pipe", 3)
	# the head and the screw in front
	k.bar(Vector3(0.1, 4.75, 1.08), Vector3(0.1, 2.5, 1.08), 0.07, "pipe")
	k.box(Vector3(0.1, 1.95, 1.02), Vector3(0.72, 0.62, 0.66), "controls", "platefine", {"fits": true, "low": true})
	k.box(Vector3(0.1, 2.57, 1.02), Vector3(0.5, 0.3, 0.45), "beamrust", "steelflat", {"in": Vector2(0.08, 0.08)})
	k.can(Vector3(0.1, 1.74, 1.05), 0.44, 0.22, "piperust", "", 9)
	k.bar(Vector3(-0.35, 0.73, 0.75), Vector3(-0.2, 2.2, 0.9), 0.09, "beamrust")
	k.bar(Vector3(0.55, 0.73, 0.75), Vector3(0.4, 2.2, 0.9), 0.09, "beamrust")
	k.move = Kit.RISE
	k.speed = 0.6
	k.pivot = Vector3(0.1, 0, 1.05)
	k.can(Vector3(0.1, 0.62, 1.05), 0.36, 1.15, "screw", "", 9, 0.38)
	k.can(Vector3(0.1, -0.3, 1.05), 0.05, 0.92, "screw", "", 9, 0.36)
	k.move = Kit.STILL
	k.flood(Vector3(0.1, 2.7, 1.26), F, 0.7, 0.7)
	k.halo(Vector3(0.1, 0.9, 1.2), 1.0, Color(ICE, 0.35))
	k.lamp(Vector3(0.1, 0.7, 1.75), ICE, 1.3, 2.4)
	k.lamp(Vector3(-0.5, 0.6, 1.4), ICE, 0.8, 1.6)
	k.pool(Vector3(0.1, 0.07, 1.1), Vector2(2.4, 2.2), Color(ICE, 0.3))
	# spoil around the hole
	k.can(Vector3(0.1, 0, 1.05), 1.02, 0.2, "slab", "", 13, 0.66)
	k.disc(Vector3(0.1, 0.17, 1.05), 0.7, "dark", 13)
	for i in 6:
		var a := i * TAU / 6.0 + 0.5
		k.can(Vector3(0.1 + sin(a) * 0.86, 0.04, 1.05 + cos(a) * 0.86), 0.2 + 0.05 * (i % 3), 0.14 + 0.05 * (i % 2), "concrete", "slab", 5, 0.11)
	k.amber(Vector3(0.62, 2.0, 1.0), 0.9)
	k.amber(Vector3(1.2, 1.2, 0.62), 1.0)
	k.amber(Vector3(0.1, 4.2, 0.56), 0.8)
	k.amber(Vector3(0.1, 5.45, 0.3), 1.1, Color(1.0, 0.2, 0.12), "redlamp")
	real.append([Vector3(0.1, 1.2, 2.4), ICE, 1.4, 7.5])
	k.puff(Vector3(0.1, 0.15, 1.3), "dig")
	k.puff(Vector3(-0.75, 1.75, -1.2), "smoke")
	k.can(Vector3(-0.75, 1.68, -1.2), 0.09, 0.45, "pipe", "", 6)
	if level >= 1:                        # a belt that throws the ore into a hopper
		k.box(Vector3(1.05, 0.73, 0.0), Vector3(0.7, 0.75, 0.75), "ribdark", "", {"in": Vector2(-0.12, -0.12)})
		k.quad(Vector3(0.74, 1.4, -0.32), Vector3(1.36, 1.4, -0.32), Vector3(1.36, 1.4, 0.32), Vector3(0.74, 1.4, 0.32), "slab", false, false)
		_badge(k, Vector3(1.05, 0.85, 0.44), R, 0.45)
		k.box(Vector3(0.1, 4.98, 0.62), Vector3(0.9, 0.08, 0.06), "neon", "neon", {"noshade": 1})
	if level >= 2:                        # side pistons with their own light
		for x: float in [-0.42, 0.62]:
			k.can(Vector3(x, 0.9, 1.0), 0.1, 1.5, "tank", "", 6)
			k.can(Vector3(x, 1.6, 1.0), 0.14, 0.7, "piperust", "steelflat", 6)
			k.box(Vector3(x, 1.75, 1.15), Vector3(0.08, 0.4, 0.04), "tealbar", "", {"noshade": 1})
			k.halo(Vector3(x, 1.95, 1.2), 0.45, Color(ICE, 0.6))


static func _stack(k: Kit, p: Vector3, r: float, h: float, top: String = "stack") -> void:
	k.can(p, r * 1.3, h * 0.3, "stack", "steelflat", 9)
	if top == "stacktop":
		k.can(p + Vector3(0, h * 0.3, 0), r, h * 0.7 - 2.0 if h * 0.7 > 2.4 else 0.1, "stack", "", 9, -1.0, 2.0)
		k.can(p + Vector3(0, h - minf(2.0, h * 0.7 - 0.1), 0), r, minf(2.0, h * 0.7 - 0.1), top, "", 9)
	else:
		k.can(p + Vector3(0, h * 0.3, 0), r, h * 0.7, "stack", "", 9, -1.0, 2.0)
	k.can(p + Vector3(0, h - 0.02, 0), r * 1.12, 0.1, "piperust" if top == "stacktop" else "tank", "", 9)
	k.disc(p + Vector3(0, h + 0.03, 0), r * 1.12, "dark", 9)


static func _generator(k: Kit, level: int, real: Array) -> void:
	k.box(Vector3(0, 0, 0), Vector3(3.0, 0.22, 2.9), "plate", "platefine")
	# the hall with its gate, right
	k.box(Vector3(0.72, 0.22, -0.15), Vector3(1.5, 1.75, 1.9), "ribdark", "plateroof", {"front": "gengate", "fit": true})
	k.box(Vector3(0.72, 1.92, -0.15), Vector3(1.62, 0.1, 2.02), "platefine", "plateroof", {"low": true})
	_unit(k, Vector3(0.45, 2.02, -0.55), Vector3(0.62, 0.24, 0.62), true)
	_unit(k, Vector3(1.1, 2.02, 0.2), Vector3(0.5, 0.2, 0.62), true)
	k.lamp(Vector3(0.75, 1.5, 1.3), COLD, 0.9, 1.8)
	k.halo(Vector3(0.5, 1.45, 0.9), 0.5, Color(COLD, 0.5))
	k.halo(Vector3(0.95, 1.45, 0.9), 0.5, Color(COLD, 0.5))
	# the turbine: a drum lying on its side, a wheel spinning in its mouth
	k.box(Vector3(-0.75, 0.22, 0.62), Vector3(1.25, 0.25, 1.4), "beam", "platefine")
	k.pipe([Vector3(-0.75, 0.95, -0.1), Vector3(-0.75, 0.95, 1.2)], 0.62, "tankband", 12)
	k.pipe([Vector3(-0.75, 0.95, 1.12), Vector3(-0.75, 0.95, 1.3)], 0.68, "piperust", 12)
	_wheel(k, Vector3(-0.75, 0.95, 1.31), 0.62)
	for z: float in [0.15, 0.7]:
		k.pipe([Vector3(-0.75, 0.95, z), Vector3(-0.75, 0.95, z + 0.1)], 0.66, "pipe", 12)
	k.halo(Vector3(-0.75, 0.95, 1.5), 0.85, Color(WARM, 0.4))
	k.lamp(Vector3(-0.75, 0.9, 1.85), WARM, 0.6, 1.8)
	# hot pipes
	k.pipe([Vector3(-0.1, 0.22, 1.2), Vector3(-0.1, 1.45, 1.2), Vector3(-0.1, 1.45, 0.2), Vector3(-0.1, 2.1, 0.0), Vector3(-0.1, 2.1, -0.9)], 0.1, "piperust", 6)
	k.pipe([Vector3(-1.5, 0, -0.35), Vector3(-1.5, 1.75, -0.35), Vector3(-1.2, 2.0, -0.7)], 0.13, "pipe", 6)
	k.pipe([Vector3(-1.5, 0, 0.0), Vector3(-1.5, 1.45, 0.0), Vector3(-1.0, 1.45, 0.0)], 0.11, "pipe", 6)
	# three stacks, each taller than the last
	k.box(Vector3(-0.6, 0.22, -0.95), Vector3(1.7, 1.5, 0.95), "plate", "plateroof")
	_stack(k, Vector3(-1.1, 1.72, -0.85), 0.23, 1.15)
	_stack(k, Vector3(-0.42, 1.72, -1.0), 0.24, 1.65)
	_stack(k, Vector3(0.3, 1.0, -1.35), 0.26, 2.95)
	for q: Vector3 in [Vector3(-1.1, 2.95, -0.85), Vector3(-0.42, 3.45, -1.0), Vector3(0.3, 4.03, -1.35)]:
		k.halo(q, 0.55, Color(FIRE, 0.9))
		k.lamp(q + Vector3(0, 0.1, 0.3), FIRE, 0.6, 1.2)
		k.puff(q, "smoke")
	k.disc(Vector3(-1.1, 2.93, -0.85), 0.18, "amber", 7)
	k.disc(Vector3(-0.42, 3.43, -1.0), 0.19, "amber", 7)
	k.disc(Vector3(0.3, 4.01, -1.35), 0.21, "amber", 7)
	# clutter
	k.container(Vector3(0.95, 0, 1.35), Vector3(1.05, 0.62, 0.6), 0.0, "ribdark", {"left": "ribgrey"})
	k.amber(Vector3(0.36, 0.45, 1.4), 1.2)
	k.amber(Vector3(1.5, 0.75, 0.95), 1.1)
	k.amber(Vector3(-0.1, 1.55, 1.2), 1.1)
	k.box(Vector3(-1.62, 0, 0.9), Vector3(0.4, 0.75, 0.75), "ribdark", "platefine")
	k.rail([Vector3(-1.45, 0.22, 1.42), Vector3(0.3, 0.22, 1.42)], "rail", 0.32)
	_barrel(k, Vector3(-0.2, 0, 1.75), "piperust")
	_barrel(k, Vector3(0.15, 0, 1.8))
	real.append([Vector3(-0.6, 1.4, 2.0), Color(1.0, 0.62, 0.25), 1.9, 8.0])
	if level >= 1:                        # insulators and a transformer on the roof
		for x: float in [0.3, 0.72, 1.14]:
			k.can(Vector3(x, 2.02, 0.65), 0.09, 0.45, "ceramic", "", 6)
			k.can(Vector3(x, 2.47, 0.65), 0.05, 0.12, "tank", "", 5)
			k.halo(Vector3(x, 2.65, 0.65), 0.3, Color(BLUE, 0.8))
		k.pipe([Vector3(0.3, 2.55, 0.65), Vector3(1.14, 2.55, 0.65)], 0.03, "piperust", 3)
	if level >= 2:                        # a second drum on top of the first
		k.pipe([Vector3(-0.75, 2.05, -0.2), Vector3(-0.75, 2.05, 0.95)], 0.45, "tankband", 10)
		k.pipe([Vector3(-0.75, 2.05, 0.9), Vector3(-0.75, 2.05, 1.05)], 0.5, "piperust", 10)
		_wheel(k, Vector3(-0.75, 2.05, 1.06), 0.44)
		k.halo(Vector3(-0.75, 2.05, 1.2), 0.6, Color(WARM, 0.5))
		k.box(Vector3(0.72, 1.93, 0.88), Vector3(1.62, 0.09, 0.05), "neon", "neon", {"noshade": 1})


## Blades in a round mouth that faces the front. The heights are stretched, so the hole is an oval there and round on the screen.
static func _wheel(k: Kit, p: Vector3, r: float) -> void:
	var y := r / Kit.UP
	var t := []
	for i in 12:
		var a := TAU * i / 12.0
		t.append(p + Vector3(sin(a) * r, cos(a) * r / Kit.UP, 0.0))
	for i in 10:
		k.tri(t[0], t[i + 1], t[i + 2], "dark")
	k.move = Kit.ROLL
	k.speed = 0.8
	k.pivot = p
	var o := Vector3(0, 0, 0.02)
	k.quad(p + o + Vector3(-r, y, 0), p + o + Vector3(r, y, 0), p + o + Vector3(r, -y, 0), p + o + Vector3(-r, -y, 0), "fan", true, false)
	k.move = Kit.STILL


static func _column(k: Kit, p: Vector3, r: float, h: float, tile: String = "tank") -> void:
	k.can(p, r * 1.15, 0.25, "stack", "steelflat", 10)
	k.can(p + Vector3(0, 0.25, 0), r, h - 0.25, tile, "", 10, -1.0, 2.0)
	k.dome(p + Vector3(0, h, 0), r, r * 0.6, tile, 10, 2)
	k.can(p + Vector3(0, h + r * 0.55, 0), 0.07, 0.18, "pipe", "", 5)


## A round walkway with a railing, on the side you see
static func _collar(k: Kit, p: Vector3, r: float) -> void:
	k.can(p - Vector3(0, 0.08, 0), r, 0.08, "piperust", "grate", 8)
	for i in 5:
		var a := -1.95 + i * TAU / 8.0
		k.rail([p + Vector3(sin(a) * r, 0, cos(a) * r), p + Vector3(sin(a + TAU / 8.0) * r, 0, cos(a + TAU / 8.0) * r)], "rail", 0.34)


static func _flame(k: Kit, p: Vector3, w: float, h: float) -> void:
	k.move = Kit.FLICK
	k.pivot = Vector3.ZERO
	var keep := k.at
	k.at = Transform3D(Basis(), k.at * p)
	k.quad(Vector3(-w * 0.5, h, 0), Vector3(w * 0.5, h, 0), Vector3(w * 0.5, 0, 0), Vector3(-w * 0.5, 0, 0), "flame", true, false)
	k.at = keep
	k.move = Kit.STILL
	k.halo(p + Vector3(0, h * 0.5, 0), h * 1.1, Color(FIRE, 0.75))
	k.lamp(p + Vector3(0, h * 0.4, 0.1), FIRE, 1.4, 2.6)


static func _refinery(k: Kit, level: int, real: Array) -> void:
	k.box(Vector3(-0.2, 0, -0.25), Vector3(4.7, 0.3, 2.3), "plate", "grate")
	# the hall with the gate, front right
	k.box(Vector3(1.05, 0, 0.62), Vector3(2.0, 1.5, 1.35), "rib", "plateroof", {"front": "refgate", "fit": true})
	k.box(Vector3(1.05, 1.5, 0.62), Vector3(2.14, 0.1, 1.5), "platefine", "plateroof", {"low": true})
	_unit(k, Vector3(0.65, 1.6, 0.6), Vector3(0.6, 0.25, 0.6), true)
	_unit(k, Vector3(1.45, 1.6, 0.6), Vector3(0.6, 0.25, 0.6), true)
	k.halo(Vector3(0.75, 1.25, 1.4), 0.5, Color(COLD, 0.55))
	k.halo(Vector3(1.3, 1.25, 1.4), 0.5, Color(COLD, 0.55))
	k.halo(Vector3(0.38, 0.72, 1.4), 0.5, Color(WARM, 0.7))
	k.halo(Vector3(1.85, 0.62, 1.4), 0.5, Color(WARM, 0.7))
	k.lamp(Vector3(1.0, 1.1, 1.75), COLD, 0.8, 1.8)
	k.lamp(Vector3(0.4, 0.6, 1.7), WARM, 0.8, 1.3)
	# columns
	_column(k, Vector3(-1.05, 0.3, -0.5), 0.4, 4.1)
	_collar(k, Vector3(-1.05, 3.55, -0.5), 0.56)
	_collar(k, Vector3(-1.05, 1.5, -0.5), 0.56)
	k.ladder(Vector3(-0.72, 1.5, -0.22), 2.1, Vector3(0.6, 0, 0.8))
	_column(k, Vector3(0.12, 0.3, -0.6), 0.44, 2.75)
	k.pipe([Vector3(0.12, 3.2, -0.6), Vector3(0.12, 3.5, -0.6), Vector3(-0.42, 3.5, -0.6), Vector3(-0.42, 0.3, -0.55)], 0.09, "pipe", 6)
	k.pipe([Vector3(-1.05, 4.75, -0.5), Vector3(-1.05, 4.95, -0.5), Vector3(-1.65, 4.95, -0.6), Vector3(-1.65, 0.3, -0.6)], 0.08, "pipe", 5)
	k.pipe([Vector3(0.68, 0.3, -0.5), Vector3(0.68, 2.5, -0.5), Vector3(0.4, 2.5, -0.5)], 0.06, "piperust")
	# the flare
	k.mast(Vector3(1.55, 0.3, -0.75), 0.85, 0.34, 3.6, "trussrust", 5)
	k.can(Vector3(1.55, 0.3, -0.75), 0.13, 4.2, "stack", "", 7, 0.1, 2.0)
	_collar(k, Vector3(1.55, 3.9, -0.75), 0.36)
	k.can(Vector3(1.55, 4.42, -0.75), 0.1, 0.18, "piperust", "", 7, 0.18)
	_flame(k, Vector3(1.55, 4.52, -0.75), 0.62, 1.1)
	for i in 3:                           # arches of pipe to the left of the columns and to the right of the hall
		var x := -2.05 + i * 0.2
		var y := 2.1 - i * 0.35
		k.pipe([Vector3(x, 0.3, -0.75 + i * 0.24), Vector3(x, y, -0.75 + i * 0.24), Vector3(-1.3, y, -0.75 + i * 0.24)], 0.08, "pipe" if i != 2 else "piperust", 5)
	for i in 3:
		var z := -0.55 + i * 0.32
		var y := 1.55 - i * 0.28
		k.pipe([Vector3(2.0, 0.3, z), Vector3(2.0, y, z), Vector3(2.35, y, z), Vector3(2.35, 0, z)], 0.085, "pipe", 5)
	k.pipe([Vector3(0.12, 1.1, -0.2), Vector3(0.12, 1.1, 0.12), Vector3(-0.35, 1.1, 0.12), Vector3(-0.35, 0.3, 0.12)], 0.06, "piperust", 5)
	k.can(Vector3(0.95, 0.3, -0.5), 0.24, 1.55, "tankband", "", 9)
	k.dome(Vector3(0.95, 1.85, -0.5), 0.24, 0.18, "tank", 9, 2)
	k.box(Vector3(-0.45, 0.3, -1.15), Vector3(1.4, 1.1, 0.5), "ribdark", "platefine")
	# the pipe rack along the left, with railings, and small tanks before it
	k.box(Vector3(-1.45, 1.05, 0.35), Vector3(1.9, 0.12, 0.7), "platefine", "grate", {"low": true})
	for x: float in [-2.3, -1.45, -0.6]:
		k.box(Vector3(x, 0, 0.62), Vector3(0.12, 1.05, 0.12), "beam", "")
	k.rail([Vector3(-2.4, 1.17, 0.7), Vector3(-0.5, 1.17, 0.7)], "rail", 0.42)
	k.rail([Vector3(-2.4, 1.17, 0.0), Vector3(-2.4, 1.17, 0.7)], "rail", 0.42)
	for i in 3:
		k.pipe([Vector3(-2.6 + 0.14 * i, 0, 0.1 + i * 0.22), Vector3(-2.6 + 0.14 * i, 0.85 - i * 0.12, 0.1 + i * 0.22), Vector3(-0.1, 0.85 - i * 0.12, 0.1 + i * 0.22)], 0.07, "pipe" if i != 1 else "piperust")
	k.can(Vector3(-0.5, 0, 1.15), 0.32, 0.75, "tank", "", 9)
	k.dome(Vector3(-0.5, 0.75, 1.15), 0.32, 0.22, "tank", 9, 2)
	k.pipe([Vector3(-0.5, 0.95, 1.15), Vector3(-0.5, 1.2, 1.15), Vector3(-0.95, 1.2, 1.15), Vector3(-0.95, 0, 1.15)], 0.06)
	k.box(Vector3(-1.45, 0, 1.15), Vector3(0.75, 0.75, 0.5), "steelflat", "platefine", {"front": "controls", "fit": true})
	k.pipe([Vector3(-2.15, 0.45, 0.95), Vector3(-2.15, 0.45, 1.75)], 0.27, "tank", 9)
	k.amber(Vector3(-1.05, 1.95, -0.02), 1.2)
	k.amber(Vector3(0.12, 1.3, -0.1), 1.2)
	k.amber(Vector3(-0.68, 4.0, -0.1), 1.1)
	k.amber(Vector3(1.55, 2.2, -0.3), 1.0)
	k.amber(Vector3(2.2, 0.5, 1.2), 1.1)
	_barrel(k, Vector3(2.25, 0, 0.6), "piperust")
	_barrel(k, Vector3(2.3, 0, 0.2))
	real.append([Vector3(1.55, 4.7, -0.3), Color(1.0, 0.5, 0.16), 1.8, 9.0])
	real.append([Vector3(0.6, 1.2, 2.2), Color(1.0, 0.6, 0.25), 1.6, 7.0])
	k.puff(Vector3(1.55, 5.5, -0.75), "fire")
	k.puff(Vector3(-1.05, 5.05, -0.5), "steam")
	if level >= 1:                        # a round gas tank on legs behind the rack
		k.dome(Vector3(-2.0, 1.75, -0.55), 0.48, 0.4, "tankband", 10, 2)
		k.can(Vector3(-2.0, 1.3, -0.55), 0.3, 0.45, "tankband", "", 10, 0.48)
		for x: float in [-2.35, -1.7]:
			k.bar(Vector3(x, 0.3, -0.3), Vector3(x, 1.6, -0.3), 0.08, "piperust")
		k.box(Vector3(1.05, 1.51, 1.38), Vector3(2.14, 0.09, 0.05), "neon", "neon", {"noshade": 1})
	if level >= 2:                        # a third column and another flame
		_column(k, Vector3(0.75, 0.3, -0.95), 0.28, 3.7, "tankband")
		k.can(Vector3(-0.42, 0.3, -1.0), 0.09, 4.5, "stack", "", 6, 0.08, 2.0)
		_flame(k, Vector3(-0.42, 4.8, -1.0), 0.42, 0.8)


static func _kitchen(k: Kit, level: int, real: Array) -> void:
	k.box(Vector3(-0.35, 0, 0.45), Vector3(2.3, 0.5, 1.5), "plate", "grate", {"left": "ribblue"})
	_flat(k, Vector3(-1.1, 0.02, 1.215), R, 0.7, 0.46, "bluewin")
	k.halo(Vector3(-1.0, 0.25, 1.3), 0.5, Color(BLUE, 0.6))
	k.lamp(Vector3(-1.0, 0.3, 1.6), BLUE, 0.7, 1.2)
	# three steel tanks
	for q: Array in [[Vector3(-0.98, 0.5, 0.05), 1.75], [Vector3(-0.3, 0.5, 0.5), 1.55], [Vector3(0.42, 0.5, 0.62), 1.55]]:
		var p: Vector3 = q[0]
		var h: float = q[1]
		k.can(p, 0.4, h, "tank", "", 11)
		k.can(p + Vector3(0, h, 0), 0.4, 0.2, "tank", "steelflat", 11, 0.2)
		_collar(k, p + Vector3(0, h + 0.24, 0), 0.32)
		k.can(p + Vector3(0, h + 0.2, 0), 0.1, 0.3, "stack", "steelflat", 6)
	k.pipe([Vector3(-0.3, 2.55, 0.5), Vector3(-0.3, 2.75, 0.5), Vector3(0.42, 2.75, 0.62), Vector3(0.42, 2.45, 0.62)], 0.08, "tank", 6)
	k.pipe([Vector3(-0.98, 2.7, 0.05), Vector3(-0.98, 3.0, 0.05), Vector3(-1.6, 3.0, -0.1), Vector3(-1.6, 0, -0.1)], 0.1, "pipe", 6)
	k.pipe([Vector3(-1.75, 0, 0.35), Vector3(-1.75, 1.3, 0.35), Vector3(-1.35, 1.3, 0.2)], 0.1, "pipe", 6)
	k.rail([Vector3(-1.5, 0.5, 1.2), Vector3(0.8, 0.5, 1.2)], "rail", 0.38)
	k.rail([Vector3(-1.5, 0.5, -0.3), Vector3(-1.5, 0.5, 1.2)], "rail", 0.38)
	for x: float in [-0.72, 0.05, 0.78]:
		k.amber(Vector3(x, 0.95, 1.16), 1.1)
	# the chimney block at the back
	k.box(Vector3(0.3, 0, -0.95), Vector3(2.3, 1.7, 1.05), "ribdark", "plateroof")
	k.box(Vector3(0.75, 1.7, -0.95), Vector3(0.85, 0.75, 0.75), "platefine", "plateroof")
	k.flood(Vector3(0.85, 1.65, -0.42), F, 0.9, 0.9)
	k.can(Vector3(0.75, 2.45, -0.95), 0.27, 0.7, "stack", "", 10)
	k.can(Vector3(0.75, 3.15, -0.95), 0.27, 1.25, "stacktop", "", 10)
	k.can(Vector3(0.75, 4.36, -0.95), 0.3, 0.1, "piperust", "", 10)
	k.disc(Vector3(0.75, 4.42, -0.95), 0.27, "dark", 10)
	k.puff(Vector3(0.75, 4.5, -0.95), "steam")
	k.can(Vector3(-0.45, 1.7, -0.9), 0.3, 0.7, "tankband", "", 9)
	k.dome(Vector3(-0.45, 2.4, -0.9), 0.3, 0.24, "tank", 9, 2)
	k.pipe([Vector3(0.15, 1.7, -0.75), Vector3(0.15, 2.75, -0.75), Vector3(0.62, 2.75, -0.95)], 0.09, "pipe", 6)
	k.rail([Vector3(-0.85, 1.7, -0.44), Vector3(1.45, 1.7, -0.44)], "rail", 0.36)
	# the cold store on the right
	k.container(Vector3(1.32, 0, 0.35), Vector3(0.9, 0.95, 1.35), 0.0, "ribblue", {"front": "blueshed", "fit": true, "left": "ribblue"})
	k.box(Vector3(1.4, 0.95, 0.05), Vector3(0.7, 0.55, 0.7), "ribdark", "platefine")
	_unit(k, Vector3(1.4, 1.5, 0.05), Vector3(0.5, 0.18, 0.5), true)
	k.halo(Vector3(1.4, 0.65, 1.15), 0.55, Color(WARM, 0.6))
	k.lamp(Vector3(1.35, 0.6, 1.45), WARM, 0.8, 1.4)
	k.ladder(Vector3(0.88, 0.5, 0.95), 1.6, F)
	# in front
	k.container(Vector3(-1.75, 0, 1.0), Vector3(0.62, 0.62, 0.95), 0.0, "ribdark", {})
	k.amber(Vector3(-1.7, 0.42, 1.52), 1.0)
	_crate(k, Vector3(-0.35, 0, 1.6), 0.42, 0.1)
	_crate(k, Vector3(0.15, 0, 1.72), 0.34, 0.5)
	_barrel(k, Vector3(0.75, 0, 1.5), "tank")
	real.append([Vector3(0.0, 1.3, 2.0), Color(1.0, 0.82, 0.6), 1.7, 7.5])
	if level >= 1:                        # a fourth tank and the company's stripe on the store
		k.can(Vector3(-1.55, 0, -0.95), 0.42, 2.5, "tankband", "", 10)
		k.dome(Vector3(-1.55, 2.5, -0.95), 0.42, 0.25, "tankband", 10, 2)
		k.box(Vector3(1.32, 0.97, 1.05), Vector3(0.9, 0.08, 0.05), "neon", "neon", {"noshade": 1})
	if level >= 2:                        # a second chimney, and a neon ring on the first
		k.can(Vector3(1.35, 1.7, -1.05), 0.2, 2.0, "stacktop", "dark", 9)
		k.puff(Vector3(1.35, 3.8, -1.05), "steam")
		for y: float in [3.2, 3.5]:
			k.can(Vector3(0.75, y, -0.95), 0.3, 0.07, "neon", "", 10)


static func _gun(k: Kit, p: Vector3, big: float = 1.0) -> void:
	var keep := k.at
	k.at = Transform3D(Basis(), k.at * p)      # guns point along +x of the map until i_aim turns them
	k.can(Vector3.ZERO, 0.17 * big, 0.16, "pipe", "steelflat", 7)
	k.move = Kit.AIM
	k.pivot = Vector3.ZERO
	k.box(Vector3(-0.04, 0.16, 0) * big, Vector3(0.5, 0.34, 0.4) * big, "platefine", "plateroof", {"in": Vector2(0.03, 0.04)})
	k.box(Vector3(-0.2, 0.22, 0) * big, Vector3(0.28, 0.2, 0.52) * big, "beamrust", "beamrust", {})
	for z: float in [-0.1, 0.1]:
		k.pipe([Vector3(0.18, 0.32, z) * big, Vector3(0.82, 0.32, z) * big], 0.055 * big, "pipe", 6)
		k.pipe([Vector3(0.72, 0.32, z) * big, Vector3(0.86, 0.32, z) * big], 0.075 * big, "stack", 6)
	k.move = Kit.STILL
	k.at = keep


static func _crystal(k: Kit, p: Vector3, r: float, h: float, n: int = 6) -> void:
	k.can(p, r * 0.62, h * 0.38, "crystal", "", n, r)
	k.can(p + Vector3(0, h * 0.38, 0), r, h * 0.62, "crystal", "", n, 0.02)


static func _tower(k: Kit, level: int, real: Array) -> void:
	k.box(Vector3.ZERO, Vector3(1.35, 0.55, 1.35), "bunker", "platefine", {"in": Vector2(0.04, 0.04)})
	k.box(Vector3(0, 0.55, 0), Vector3(1.0, 1.85, 1.0), "rib", "", {"in": Vector2(0.14, 0.14)})
	for s: Array in [[Vector3(0, 0.98, 0.49), R], [Vector3(-0.49, 0.98, 0), L]]:      # banners in the company's colour
		var h: Vector3 = s[1] * 0.34
		var lean := Vector3(0, 0, -0.08) if s[1] == R else Vector3(0.08, 0, 0)
		k.quad(s[0] - h + Vector3(0, 1.05, 0) + lean, s[0] + h + Vector3(0, 1.05, 0) + lean, s[0] + h, s[0] - h, "chevron", true, false)
	for x: float in [-1.0, 1.0]:          # buttresses on the corners you see
		for z: float in [-1.0, 1.0]:
			if x > 0.0 and z < 0.0:
				continue
			k.box(Vector3(x * 0.62, 0, z * 0.62), Vector3(0.34, 0.75, 0.34), "platefine", "steelflat", {"in": Vector2(0.03, 0.03)})
			k.bar(Vector3(x * 0.6, 0.7, z * 0.6), Vector3(x * 0.4, 1.9, z * 0.4), 0.11, "beam")
	_flat(k, Vector3(0.12, 0.02, 0.69), R, 0.36, 0.56, "doorwarm")
	k.halo(Vector3(0.12, 0.45, 0.8), 0.45, Color(WARM, 0.8))
	k.lamp(Vector3(0.12, 0.4, 1.0), WARM, 0.8, 1.2)
	# the platform
	k.box(Vector3(0, 2.4, 0), Vector3(1.0, 0.16, 1.0), "beam", "", {"low": true, "in": Vector2(-0.14, -0.14)})
	k.box(Vector3(0, 2.56, 0), Vector3(1.42, 0.2, 1.42), "platefine", "plateroof", {"low": true})
	k.box(Vector3(0, 2.6, 0.72), Vector3(1.42, 0.07, 0.03), "neon", "", {"noshade": 1})
	k.box(Vector3(-0.72, 2.6, 0), Vector3(0.03, 0.07, 1.42), "neon", "", {"noshade": 1})
	k.box(Vector3(0, 2.76, 0), Vector3(0.72, 0.5, 0.72), "plate", "", {"in": Vector2(0.1, 0.1)})
	k.can(Vector3(0, 3.2, 0), 0.27, 0.16, "piperust", "tealbar", 8)
	_crystal(k, Vector3(0, 3.28, 0), 0.24, 1.25)
	k.halo(Vector3(0, 3.85, 0), 0.95, Color(ICE, 0.5))
	k.lamp(Vector3(-0.25, 3.9, 0.25), ICE, 0.7, 1.5)
	for s: float in [-1.0, 1.0]:          # four fins around it
		k.box(Vector3(s * 0.32, 2.76, 0.32), Vector3(0.17, 0.62, 0.17), "platefine", "steelflat", {"in": Vector2(0.03, 0.03)})
	k.box(Vector3(-0.32, 2.76, -0.32), Vector3(0.17, 0.62, 0.17), "platefine", "steelflat", {"in": Vector2(0.03, 0.03)})
	# guns left and right on the screen: along the diagonal
	_gun(k, Vector3(-0.56, 2.76, -0.56))
	_gun(k, Vector3(0.56, 2.76, 0.56))
	k.flood(Vector3(0.5, 2.38, 0.55), F, 1.1, 0.5)      # floodlights under both ends, clear of the banners
	k.flood(Vector3(-0.55, 2.38, -0.5), Vector3(-1, 0, 0), 1.1, 0.5)
	k.amber(Vector3(-0.62, 0.85, 0.62), 1.1)
	k.amber(Vector3(0.36, 2.95, 0.42), 0.9)
	k.can(Vector3(0.55, 2.76, -0.55), 0.02, 0.9, "pipe", "", 4)
	_crate(k, Vector3(-0.98, 0, 0.18), 0.34, 0.1)
	k.box(Vector3(-0.2, 0, 1.0), Vector3(0.3, 0.32, 0.26), "ribgrey", "platefine")
	real.append([Vector3(0.0, 3.6, 1.3), ICE, 1.0, 7.0])
	if level >= 1:                        # armour on the shaft and a rail
		k.box(Vector3(0, 1.5, 0), Vector3(1.0, 0.16, 1.0), "beamrust", "steelflat", {})
		k.rail([Vector3(-0.7, 2.76, 0.7), Vector3(0.7, 2.76, 0.7)], "rail", 0.26)
		k.rail([Vector3(-0.7, 2.76, -0.7), Vector3(-0.7, 2.76, 0.7)], "rail", 0.26)
	if level >= 2:                        # crystals around the big one, and a third gun
		_crystal(k, Vector3(-0.3, 3.32, 0.3), 0.11, 0.6, 5)
		_crystal(k, Vector3(0.32, 3.32, 0.32), 0.1, 0.5, 5)
		_crystal(k, Vector3(-0.32, 3.32, -0.32), 0.1, 0.5, 5)
		_gun(k, Vector3(-0.52, 2.76, 0.52), 0.8)


static func _arm(k: Kit, p: Vector3, yaw: float) -> void:
	var keep := k.at
	k.at = k.on(p, yaw)
	k.box(Vector3.ZERO, Vector3(0.6, 0.35, 0.6), "ribdark", "platefine", {"front": "hazard"})
	k.can(Vector3(0, 0.35, 0), 0.22, 0.14, "stack", "steelflat", 8)
	k.bar(Vector3(0, 0.45, 0), Vector3(-0.32, 1.12, 0), 0.15, "piperust")
	k.bar(Vector3(-0.32, 1.12, 0), Vector3(0.55, 1.4, 0.12), 0.12, "piperust")
	k.pipe([Vector3(-0.32, 1.12, -0.14), Vector3(-0.32, 1.12, 0.14)], 0.15, "stack", 8)
	k.pipe([Vector3(0, 0.52, -0.16), Vector3(0, 0.52, 0.16)], 0.16, "stack", 8)
	k.pipe([Vector3(0.55, 1.4, 0.02), Vector3(0.55, 1.4, 0.22)], 0.11, "stack", 7)
	k.bar(Vector3(0.55, 1.38, 0.12), Vector3(0.68, 0.95, 0.12), 0.08, "pipe")
	k.box(Vector3(0.68, 0.85, 0.12), Vector3(0.26, 0.08, 0.1), "steelflat", "steelflat", {"noshade": 1})
	k.amber(Vector3(0.55, 1.52, 0.12), 0.9)
	k.at = keep


static func _factory(k: Kit, level: int, real: Array) -> void:
	# an open hall: floor, back and side walls, a lit inside
	k.box(Vector3(0, 0, -0.35), Vector3(4.3, 0.12, 3.3), "beam", "floor", {"noshade": 1})
	k.box(Vector3(-2.1, 0, -0.35), Vector3(0.14, 1.75, 3.3), "rib", "")
	k.box(Vector3(2.1, 0, -0.35), Vector3(0.14, 1.75, 3.3), "rib", "")
	k.quad(Vector3(-2.05, 1.75, -1.7), Vector3(2.05, 1.75, -1.7), Vector3(2.05, 0.1, -1.7), Vector3(-2.05, 0.1, -1.7), "floor", false, false)
	k.block(Vector3(0, 0.9, -1.8), Vector3(2.1, 0.9, 0.08))
	for x: float in [-1.35, 0.0, 1.35]:
		k.box(Vector3(x - 0.35, 0.12, -0.35), Vector3(0.62, 0.75, 0.5), "plate", "platefine", {"front": "controls", "fit": true})
		k.box(Vector3(x - 0.35, 0.87, -0.35), Vector3(0.3, 0.05, 0.3), "amber", "amber", {"noshade": 1})
	k.box(Vector3(0, 1.62, 1.25), Vector3(4.34, 0.28, 0.14), "ribdark", "platefine", {"low": true})
	k.box(Vector3(0, 1.57, 1.31), Vector3(4.34, 0.07, 0.1), "beamrust", "beamrust", {})
	for x: float in [-2.02, 0.7, 2.02]:
		k.box(Vector3(x, 0, 1.25), Vector3(0.2, 1.62, 0.2), "platefine", "")
	# three roofs in a row, windows glowing in the slopes
	for i in 3:
		var x0 := -2.18 + i * 1.453
		var x1 := x0 + 1.453
		var xm := (x0 + x1) * 0.5
		var z0 := -2.0
		var z1 := 1.42
		k.quad(Vector3(xm, 2.68, z0), Vector3(xm, 2.68, z1), Vector3(x0, 1.8, z1), Vector3(x0, 1.8, z0), "roofwin" if i > 0 else "roofrib", i > 0, false)
		k.quad(Vector3(xm, 2.68, z1), Vector3(xm, 2.68, z0), Vector3(x1, 1.8, z0), Vector3(x1, 1.8, z1), "roofrib", false, false)
		k.tri(Vector3(xm, 2.66, 1.32), Vector3(x1, 1.8, 1.32), Vector3(x0, 1.8, 1.32), "ribdark")
		k.bar(Vector3(xm, 2.7, z0), Vector3(xm, 2.7, z1 + 0.03), 0.09, "tank")
		k.bar(Vector3(x0, 1.84, z1), Vector3(xm, 2.7, z1), 0.08, "pipe")
		k.bar(Vector3(xm, 2.7, z1), Vector3(x1, 1.84, z1), 0.08, "pipe")
		k.block(Vector3(xm, 2.1, -0.3), Vector3(0.55, 0.3, 1.7))
		k.flood(Vector3(xm, 1.88, 1.33), F, 0.8, 0.8)
		if i > 0:
			k.halo(Vector3(x0 + 0.3, 2.3, 0.4), 0.8, Color(WARM, 0.35))
			k.halo(Vector3(x0 + 0.3, 2.3, -0.8), 0.8, Color(WARM, 0.35))
	for x: float in [-1.2, 0.1, 1.4]:
		k.lamp(Vector3(x, 1.15, 0.2), WARM, 1.5, 2.3)
	k.halo(Vector3(-0.7, 0.8, 0.9), 1.3, Color(FIRE, 0.3))
	k.halo(Vector3(1.3, 0.8, 0.9), 1.1, Color(FIRE, 0.3))
	# the belt comes out at the front; the arm feeds it
	k.box(Vector3(-0.55, 0, 1.62), Vector3(2.7, 0.42, 0.55), "beam", "", {"front": "beltside"})
	k.move = Kit.SCROLL
	k.speed = 0.35
	k.quad(Vector3(-1.9, 0.43, 1.34), Vector3(0.8, 0.43, 1.34), Vector3(0.8, 0.43, 1.9), Vector3(-1.9, 0.43, 1.9), "belt", false, false)
	k.move = Kit.STILL
	_crate(k, Vector3(-1.4, 0.43, 1.62), 0.3)
	_crate(k, Vector3(-0.35, 0.43, 1.62), 0.3, 0.2)
	_arm(k, Vector3(1.25, 0, 1.75), PI * 0.92)
	_arm(k, Vector3(-0.35, 0.12, 0.55), 0.5)
	_crate(k, Vector3(-1.55, 0.12, 0.6), 0.45, 0.2)
	_barrel(k, Vector3(1.0, 0.12, 0.6), "piperust")
	# left side: a duct tower, a gantry, containers
	k.box(Vector3(-2.42, 0, -0.6), Vector3(0.5, 1.95, 1.1), "ribdark", "plateroof")
	_unit(k, Vector3(-2.4, 1.95, -0.6), Vector3(0.42, 0.4, 0.55), false)
	k.pipe([Vector3(-2.3, 0, 1.0), Vector3(-2.3, 1.6, 1.0), Vector3(-2.3, 1.9, 0.5)], 0.09, "piperust", 6)
	k.container(Vector3(-2.75, 0, 0.55), Vector3(0.62, 0.72, 1.1), 0.0, "ribblue", {})
	k.container(Vector3(-2.3, 0, 1.75), Vector3(0.5, 0.5, 0.5), 0.2, "ribgrey", {})
	k.can(Vector3(1.0, 1.8, -1.75), 0.2, 2.1, "stacktop", "dark", 9)
	k.can(Vector3(1.55, 1.8, -1.7), 0.17, 1.7, "stacktop", "dark", 9)
	k.puff(Vector3(1.0, 4.0, -1.75), "smoke")
	k.puff(Vector3(1.55, 3.6, -1.7), "smoke")
	k.puff(Vector3(1.25, 1.0, 2.0), "sparks")
	k.amber(Vector3(-2.02, 1.0, 1.42), 1.2)
	k.amber(Vector3(-2.3, 1.65, 1.1), 1.0)
	k.amber(Vector3(2.02, 1.05, 1.42), 1.2)
	_crate(k, Vector3(2.2, 0, 1.8), 0.42, 0.2)
	_barrel(k, Vector3(2.45, 0, 1.35), "piperust")
	real.append([Vector3(-0.2, 1.3, 2.4), Color(1.0, 0.62, 0.28), 2.1, 9.0])
	real.append([Vector3(1.6, 1.4, 2.0), Color(1.0, 0.55, 0.2), 1.0, 5.0])
	if level >= 1:                        # a crane over the roofs and neon along the beam
		k.box(Vector3(0, 1.38, 1.38), Vector3(4.34, 0.08, 0.04), "neon", "", {"noshade": 1})
		k.can(Vector3(0.45, 1.8, -1.75), 0.2, 2.5, "stacktop", "dark", 9)
		_badge(k, Vector3(-1.45, 1.92, 1.335), R, 0.4)
	if level >= 2:                        # a hall on the right with its own fans
		for z: float in [-1.3, 0.8]:
			k.mast(Vector3(-2.35, 0, z) if z < 0.0 else Vector3(-1.95, 1.8, 1.3), 0.25, 0.25, 3.6 if z < 0.0 else 1.8, "trussrust", 5)
		k.bar(Vector3(-2.35, 3.6, -1.3), Vector3(-1.95, 3.6, 1.3), 0.16, "piperust")
		k.bar(Vector3(-1.95, 3.6, 1.3), Vector3(1.6, 3.6, 1.3), 0.16, "piperust")
		k.mast(Vector3(1.95, 1.8, 1.3), 0.25, 0.25, 1.8, "trussrust", 4)
		k.bar(Vector3(0.6, 3.6, 1.3), Vector3(0.6, 2.9, 1.3), 0.05, "pipe")
		k.box(Vector3(0.6, 2.7, 1.3), Vector3(0.3, 0.22, 0.2), "hazard", "beamrust", {})
		k.amber(Vector3(1.95, 3.75, 1.3), 1.2)


static func _warehouse(k: Kit, level: int, real: Array) -> void:
	k.box(Vector3(0.05, 0, -0.35), Vector3(3.1, 1.85, 2.1), "rib", "", {})
	k.box(Vector3(0.05, 1.85, -0.35), Vector3(3.26, 0.13, 2.26), "platefine", "roofrib", {"low": true})
	for x: float in [-0.72, 0.82]:
		k.quad(Vector3(x - 0.7, 1.82, 0.712), Vector3(x + 0.7, 1.82, 0.712), Vector3(x + 0.7, 0, 0.712), Vector3(x - 0.7, 0, 0.712), "gate", true, false)
		k.halo(Vector3(x + 0.1, 1.68, 0.8), 0.6, Color(COLD, 0.6))
		k.halo(Vector3(x - 0.05, 0.6, 0.8), 0.6, Color(WARM, 0.55))
		k.lamp(Vector3(x, 1.4, 1.1), COLD, 0.7, 1.6)
		k.lamp(Vector3(x, 0.5, 1.15), WARM, 0.8, 1.4)
		k.box(Vector3(x - 0.72, 0, 0.8), Vector3(0.13, 0.5, 0.13), "hazard", "steelflat", {"noshade": 1})
		k.box(Vector3(x + 0.72, 0, 0.8), Vector3(0.13, 0.5, 0.13), "hazard", "steelflat", {"noshade": 1})
		# skylights with a frame, and the glow over them
		k.box(Vector3(x, 1.98, -0.4), Vector3(0.6, 0.12, 1.5), "platefine", "skylight", {"fit_top": true})
		k.halo(Vector3(x, 2.15, -0.1), 0.65, Color(WARM, 0.4))
		k.halo(Vector3(x, 2.15, -0.8), 0.65, Color(WARM, 0.4))
	_unit(k, Vector3(0.05, 1.98, -0.9), Vector3(0.5, 0.35, 0.5), true)
	k.can(Vector3(0.1, 1.98, 0.15), 0.1, 0.4, "stack", "steelflat", 7)
	k.can(Vector3(-1.3, 1.98, -1.2), 0.08, 0.5, "pipe", "steelflat", 6)
	k.pipe([Vector3(-1.62, 0, -1.0), Vector3(-1.62, 1.75, -1.0)], 0.06)
	k.pipe([Vector3(-1.62, 1.6, -1.0), Vector3(-1.62, 1.6, 0.4), Vector3(-1.62, 0.9, 0.4)], 0.05, "piperust")
	# containers and crates around it
	k.container(Vector3(-1.75, 0, -0.35), Vector3(0.62, 1.05, 0.62), 0.05, "ribgrey", {})
	k.container(Vector3(-1.78, 0, 0.62), Vector3(0.7, 0.75, 1.05), -0.06, "ribblue", {})
	k.container(Vector3(-1.25, 0, 1.42), Vector3(0.66, 0.68, 0.72), 0.05, "ribred", {})
	k.container(Vector3(1.9, 0, 0.25), Vector3(0.5, 0.6, 0.7), 0.0, "ribblue", {})
	_crate(k, Vector3(-0.68, 0, 1.52), 0.36, -0.1)
	_crate(k, Vector3(1.2, 0, 1.35), 0.42, 0.25)
	_crate(k, Vector3(1.18, 0.38, 1.33), 0.3, -0.2)
	k.amber(Vector3(0.05, 0.75, 0.78), 1.3)
	k.box(Vector3(0.05, 0.03, 1.3), Vector3(1.0, 0.06, 0.7), "hazard", "slab", {"noshade": 1})
	real.append([Vector3(0.0, 1.5, 2.0), Color(0.85, 0.9, 1.0), 1.9, 8.0])
	if level >= 1:                        # more on top: a second storey of containers and the badge
		k.container(Vector3(-1.78, 0.77, 0.6), Vector3(0.66, 0.66, 0.95), 0.1, "ribred", {})
		_badge(k, Vector3(0.05, 1.05, 0.72), R, 0.5)
		k.box(Vector3(0.05, 1.87, 0.8), Vector3(3.26, 0.08, 0.04), "neon", "", {"noshade": 1})
	if level >= 2:                        # a gantry crane on the roof
		for x: float in [-1.45, 1.55]:
			k.mast(Vector3(x, 1.98, 0.5), 0.2, 0.2, 1.15, "trussrust", 4)
		k.bar(Vector3(-1.6, 3.15, 0.5), Vector3(1.7, 3.15, 0.5), 0.17, "piperust")
		k.box(Vector3(0.4, 2.95, 0.5), Vector3(0.34, 0.26, 0.34), "hazard", "beamrust")
		k.bar(Vector3(0.4, 2.95, 0.5), Vector3(0.4, 2.75, 0.5), 0.04, "pipe")
		k.container(Vector3(0.4, 2.35, 0.5), Vector3(0.8, 0.4, 0.4), 0.0, "ribblue", {"low": true})
		k.amber(Vector3(-1.45, 3.3, 0.5), 1.1)
		k.amber(Vector3(1.55, 3.3, 0.5), 1.1)


## A stretch of sandbags, two bags deep, uneven along the top
static func _bags(k: Kit, a: Vector3, b: Vector3, h: float) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / 0.5))
	var d := (b - a) / n
	var keep := k.at
	for i in n:
		k.at = keep * Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)), a + d * (i + 0.5))
		var y: float = h * [1.0, 0.86, 1.08, 0.92][i % 4]
		k.box(Vector3.ZERO, Vector3(d.length() + 0.03, y, 0.42), "sandbag", "sandbag", {"in": Vector2(0.05, 0.1), "smooth": 1})
		k.at = keep


static func _barracks(k: Kit, level: int, real: Array) -> void:
	# a squat bunker with leaning walls, two rooms and a dark way in between
	k.box(Vector3(-0.55, 0, -0.55), Vector3(1.9, 1.05, 1.9), "bunker", "concrete", {"in": Vector2(0.1, 0.1)})
	k.box(Vector3(1.05, 0, -0.45), Vector3(1.15, 1.0, 1.9), "bunker", "concrete", {"in": Vector2(0.18, 0.1)})
	k.box(Vector3(0.45, 0.82, 0.2), Vector3(1.0, 0.24, 0.85), "bunker", "concrete", {"low": true})
	_flat(k, Vector3(0.44, 0, 0.42), R, 0.4, 0.8, "dark", false)
	_flat(k, Vector3(-0.1, 0.02, 0.385), R, 0.42, 0.78, "doorwarm")
	_flat(k, Vector3(0.95, 0.02, 0.49), R, 0.42, 0.78, "doorside")
	for x: float in [-0.1, 0.95]:
		k.halo(Vector3(x, 0.62, 0.55), 0.55, Color(WARM, 0.75))
		k.lamp(Vector3(x, 0.6, 0.85), WARM, 1.0, 1.5)
	_flat(k, Vector3(-0.95, 0.35, 0.36), R, 0.5, 0.42, "winwarm")
	# second storey
	k.box(Vector3(-0.6, 1.05, -0.75), Vector3(1.35, 0.62, 1.15), "bunker", "concrete", {"in": Vector2(0.06, 0.06)})
	_flat(k, Vector3(-0.45, 1.13, -0.13), R, 0.55, 0.42, "winwarm")
	k.halo(Vector3(-0.45, 1.4, 0.0), 0.5, Color(WARM, 0.6))
	k.lamp(Vector3(-0.45, 1.35, 0.25), WARM, 0.8, 1.4)
	# the lookout under its little roof
	k.box(Vector3(-0.6, 1.67, -0.8), Vector3(0.75, 0.32, 0.75), "platefine", "slab", {})
	k.rail([Vector3(-1.0, 1.95, -0.4), Vector3(-0.2, 1.95, -0.4)], "rail", 0.28)
	k.rail([Vector3(-1.0, 1.95, -1.2), Vector3(-1.0, 1.95, -0.4)], "rail", 0.28)
	for q: Vector3 in [Vector3(-0.96, 1.95, -0.44), Vector3(-0.24, 1.95, -0.44), Vector3(-0.96, 1.95, -1.16), Vector3(-0.24, 1.95, -1.16)]:
		k.bar(q, q + Vector3(0, 0.85, 0), 0.06)
	k.box(Vector3(-0.6, 2.78, -0.8), Vector3(1.05, 0.1, 1.05), "platefine", "plateroof", {"low": true, "in": Vector2(0.04, 0.04)})
	k.box(Vector3(-0.6, 2.0, -0.5), Vector3(0.12, 0.3, 0.12), "beam", "", {})
	k.pipe([Vector3(-0.6, 2.35, -0.75), Vector3(-0.6, 2.3, 0.0)], 0.04, "pipe", 5)
	k.can(Vector3(-1.25, 1.05, -1.2), 0.03, 2.4, "pipe", "", 4)
	k.can(Vector3(-1.4, 1.05, -0.9), 0.025, 1.9, "pipe", "", 4)
	# floodlights on a pole
	k.can(Vector3(1.2, 1.0, -0.6), 0.07, 1.75, "stack", "", 6)
	k.bar(Vector3(0.8, 2.6, -0.6), Vector3(1.6, 2.6, -0.6), 0.07)
	for x: float in [0.86, 1.54]:
		for y: float in [2.3, 2.66]:
			k.box(Vector3(x, y, -0.55), Vector3(0.42, 0.3, 0.16), "beam", "steelflat", {"noshade": 1})
			_flat(k, Vector3(x - 0.09, y + 0.07, -0.465), R, 0.13, 0.16, "white")
			_flat(k, Vector3(x + 0.09, y + 0.07, -0.465), R, 0.13, 0.16, "white")
		k.halo(Vector3(x, 2.62, -0.35), 0.65, Color(COLD, 0.45))
	k.lamp(Vector3(1.2, 2.4, 0.1), COLD, 1.4, 2.6)
	# bags around the yard, the barrier across the way in
	_bags(k, Vector3(-1.85, 0, -0.7), Vector3(-1.75, 0, 1.0), 0.72)
	_bags(k, Vector3(-1.7, 0, 1.25), Vector3(-0.35, 0, 1.45), 0.66)
	_bags(k, Vector3(1.75, 0, 0.0), Vector3(1.75, 0, 0.9), 0.7)
	k.box(Vector3(-0.1, 0, 1.45), Vector3(0.5, 0.62, 0.45), "hazbox", "wood", {"fits": true})
	k.box(Vector3(0.45, 0, 1.4), Vector3(0.24, 0.5, 0.24), "platefine", "steelflat", {})
	k.box(Vector3(1.6, 0, 1.2), Vector3(0.26, 0.55, 0.26), "platefine", "steelflat", {})
	k.pipe([Vector3(0.45, 0.42, 1.55), Vector3(1.62, 0.42, 1.38)], 0.055, "barrier", 4)
	k.amber(Vector3(0.45, 0.58, 1.42), 1.0)
	k.amber(Vector3(1.6, 0.63, 1.2), 1.0)
	k.box(Vector3(0.6, 0, 0.85), Vector3(1.9, 0.05, 0.9), "slab", "concrete", {"noshade": 1})
	_crate(k, Vector3(-1.0, 0, 0.85), 0.4, 0.3)
	real.append([Vector3(0.6, 1.4, 1.6), Color(1.0, 0.75, 0.45), 1.7, 7.0])
	real.append([Vector3(1.2, 3.0, 0.2), COLD, 1.3, 9.0])
	if level >= 1:                        # a flag
		k.can(Vector3(0.25, 1.06, -1.2), 0.03, 2.5, "tank", "", 4)
		k.both(Vector3(0.27, 3.5, -1.2), Vector3(1.05, 3.42, -1.15), Vector3(1.05, 2.95, -1.15), Vector3(0.27, 2.98, -1.2), "paint", true)
	if level >= 2:                        # an armoured turret on the right-hand room
		k.box(Vector3(1.05, 1.0, 0.1), Vector3(0.7, 0.25, 0.6), "plate", "platefine", {"in": Vector2(0.06, 0.06)})
		k.can(Vector3(1.05, 1.25, 0.1), 0.24, 0.28, "tankband", "steelflat", 8, 0.18)
		k.pipe([Vector3(1.0, 1.4, 0.25), Vector3(0.95, 1.36, 0.85)], 0.05, "pipe", 5)
		k.pipe([Vector3(1.12, 1.4, 0.25), Vector3(1.07, 1.36, 0.85)], 0.05, "pipe", 5)
		_bags(k, Vector3(-1.3, 1.05, 0.2), Vector3(0.2, 1.05, 0.2), 0.3)


static func _armory(k: Kit, level: int, real: Array) -> void:
	# a workshop open to the front, everything inside in lamplight
	k.box(Vector3(0, 0, -0.1), Vector3(3.0, 0.1, 2.6), "beam", "floor", {"noshade": 1})
	k.box(Vector3(-1.4, 0, -0.2), Vector3(0.34, 1.85, 2.3), "plate", "platefine")
	k.box(Vector3(1.4, 0, -0.2), Vector3(0.3, 1.85, 2.3), "plate", "platefine")
	k.block(Vector3(0, 0.9, -1.3), Vector3(1.4, 0.95, 0.08))
	k.box(Vector3(0, 0, -0.95), Vector3(2.7, 1.85, 0.8), "plate", "")
	_flat(k, Vector3(-0.55, 0.12, -0.53), R, 1.3, 1.25, "rack")
	_flat(k, Vector3(0.65, 0.12, -0.53), R, 1.1, 1.25, "hooks")
	# the bent roof: three plates, the front one shorter so you can look in
	var y := [1.85, 2.25, 2.25, 1.85]
	var x := [-1.62, -0.75, 0.75, 1.62]
	for i in 3:
		k.quad(Vector3(x[i], y[i], -1.4), Vector3(x[i + 1], y[i + 1], -1.4), Vector3(x[i + 1], y[i + 1], 0.35), Vector3(x[i], y[i], 0.35), "plateroof")
		k.quad(Vector3(x[i], y[i], 0.35), Vector3(x[i + 1], y[i + 1], 0.35), Vector3(x[i + 1], y[i + 1] - 0.24, 0.35), Vector3(x[i], y[i] - 0.24, 0.35), "platefine")
	k.quad(Vector3(-1.62, 1.85, -1.4), Vector3(-1.62, 1.85, 0.35), Vector3(-1.62, 1.6, 0.35), Vector3(-1.62, 1.6, -1.4), "platefine")
	k.block(Vector3(0, 2.0, -0.5), Vector3(1.5, 0.2, 0.85))
	k.box(Vector3(0.25, 2.25, -0.75), Vector3(1.0, 0.24, 0.8), "platefine", "vent", {})
	_fan(k, Vector3(-0.35, 2.29, 0.02), 0.22)
	for q: Vector3 in [Vector3(-1.45, 2.0, 0.4), Vector3(-0.75, 2.36, 0.38), Vector3(0.75, 2.36, 0.38), Vector3(1.45, 2.0, 0.4)]:
		k.amber(q, 1.1)
	# chimneys
	k.box(Vector3(-1.15, 1.85, -1.1), Vector3(0.62, 0.35, 0.55), "plate", "platefine")
	_stack(k, Vector3(-1.15, 2.1, -1.1), 0.25, 1.75)
	k.can(Vector3(-1.55, 1.7, -0.75), 0.09, 1.1, "pipe", "dark", 6)
	k.puff(Vector3(-1.15, 3.95, -1.1), "smoke")
	k.puff(Vector3(0.1, 0.9, 0.55), "sparks")
	# the crane beam and its chain
	k.bar(Vector3(0.85, 1.95, -0.9), Vector3(0.85, 1.95, 1.05), 0.17, "piperust")
	k.bar(Vector3(0.85, 1.9, 0.9), Vector3(0.85, 1.15, 0.9), 0.05, "piperust")
	k.box(Vector3(0.85, 1.0, 0.9), Vector3(0.22, 0.2, 0.12), "beam", "steelflat", {"noshade": 1})
	# the anvil, right in the light
	k.box(Vector3(0.0, 0.1, 0.55), Vector3(0.75, 0.22, 0.55), "beam", "steelflat")
	k.box(Vector3(0.0, 0.32, 0.55), Vector3(0.34, 0.22, 0.3), "beam", "")
	k.box(Vector3(0.0, 0.54, 0.55), Vector3(0.85, 0.2, 0.36), "beam", "pipe", {"low": true})
	k.tri(Vector3(-0.42, 0.74, 0.37), Vector3(-0.42, 0.74, 0.73), Vector3(-0.78, 0.72, 0.55), "pipe")
	k.box(Vector3(0.12, 0.74, 0.55), Vector3(0.32, 0.07, 0.1), "amber", "amber", {"noshade": 1})
	k.halo(Vector3(0.12, 0.82, 0.65), 0.6, Color(FIRE, 0.8))
	# the forge at the back
	k.box(Vector3(0.78, 0.1, -0.25), Vector3(0.62, 0.42, 0.5), "bunker", "platefine", {})
	k.box(Vector3(0.78, 0.5, -0.25), Vector3(0.36, 0.06, 0.28), "amber", "amber", {"noshade": 1})
	k.halo(Vector3(0.78, 0.65, -0.2), 0.65, Color(FIRE, 0.7))
	k.lamp(Vector3(0.78, 0.9, 0.0), FIRE, 0.9, 1.6)
	k.lamp(Vector3(-0.4, 1.4, 0.0), WARM, 1.1, 2.0)
	k.lamp(Vector3(-0.2, 1.0, 1.4), WARM, 0.5, 1.6)
	k.halo(Vector3(-0.4, 1.2, -0.3), 0.8, Color(WARM, 0.22))
	k.flood(Vector3(-1.58, 1.72, 0.3), Vector3(-1, 0, 0), 1.0, 0.8)
	k.flood(Vector3(-1.4, 1.65, 0.96), F, 1.0, 0.5)
	k.flood(Vector3(1.4, 1.65, 0.96), F, 1.0, 0.5)
	# round about
	k.box(Vector3(-1.75, 0, 0.55), Vector3(0.34, 0.75, 0.6), "ribgrey", "cratetop", {"fit_top": true})
	k.box(Vector3(-1.4, 0, 1.2), Vector3(0.55, 0.62, 0.4), "hazbox", "platefine", {"fits": true})
	k.box(Vector3(-0.72, 0, 1.4), Vector3(0.42, 0.5, 0.36), "ribgrey", "cratetop", {"fit_top": true})
	k.box(Vector3(-0.8, 0.1, 0.95), Vector3(0.36, 0.36, 0.32), "red", "red", {})
	_barrel(k, Vector3(1.05, 0.1, 0.75))
	_barrel(k, Vector3(1.4, 0, 1.25))
	k.amber(Vector3(1.05, 0.62, 0.75), 1.2)
	_crate(k, Vector3(1.75, 0, 0.8), 0.42, 0.1)
	real.append([Vector3(0.0, 1.3, 2.4), Color(1.0, 0.58, 0.24), 1.6, 7.5])
	if level >= 1:                        # a second chimney and a big sword of light over the door
		k.box(Vector3(0, 2.26, 0.36), Vector3(1.5, 0.08, 0.06), "neon", "neon", {"noshade": 1})
		k.can(Vector3(-0.55, 2.2, -1.2), 0.17, 1.3, "stacktop", "dark", 8)
		k.box(Vector3(0.0, 2.5, 0.2), Vector3(1.7, 0.16, 0.08), "neon", "neon", {"noshade": 1, "in": Vector2(0.04, 0.0)})
		k.box(Vector3(-0.5, 2.35, 0.2), Vector3(0.1, 0.46, 0.1), "beamrust", "beamrust", {})
		k.box(Vector3(-0.85, 2.52, 0.2), Vector3(0.4, 0.12, 0.1), "beamrust", "beamrust", {})
		k.bar(Vector3(0.5, 2.25, 0.1), Vector3(0.5, 2.55, 0.1), 0.06)


static func _forge(k: Kit, level: int, real: Array) -> void:
	# 6.3: the blacksmith's forge in the town. No roof, so you look right into it: a hearth with an iron maw at the back, the anvil in front, weapons round about
	k.box(Vector3(0, 0, -0.05), Vector3(3.7, 0.14, 3.0), "beam", "floor", {"noshade": 1})
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(1.78 * s, 0, -0.05), Vector3(0.16, 0.26, 3.1), "beam", "beam")
	# the hearth: two shoulders, a bed of coals between them and a hood over it
	k.box(Vector3(0, 0.1, -1.0), Vector3(2.5, 0.62, 1.0), "bunker", "platefine")
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(1.05 * s, 0.7, -1.0), Vector3(0.5, 1.15, 0.95), "bunker", "platefine")
		k.box(Vector3(1.05 * s, 0.62, -0.5), Vector3(0.6, 0.14, 0.12), "beam", "beam")
		k.box(Vector3(1.05 * s, 1.72, -0.5), Vector3(0.6, 0.14, 0.12), "beam", "beam")
	k.box(Vector3(0, 0.7, -1.42), Vector3(1.6, 1.15, 0.12), "stack", "")
	k.box(Vector3(0, 0.72, -0.95), Vector3(1.56, 0.1, 0.82), "amber", "amber", {"noshade": 1})
	for q: Vector3 in [Vector3(-0.5, 0.8, -0.72), Vector3(-0.1, 0.8, -0.62), Vector3(0.42, 0.8, -0.75), Vector3(0.15, 0.8, -1.0), Vector3(-0.35, 0.8, -1.05)]:
		k.box(q, Vector3(0.24, 0.13, 0.2), "dark", "dark", {})
	for f: Array in [[-0.42, 0.62, 0.95, -1.05], [0.1, 0.8, 1.2, -0.98], [0.5, 0.55, 0.85, -1.08]]:
		_flame(k, Vector3(f[0], 0.8, f[3]), f[1], f[2])
	# the hood narrows to the chimney. Its front edge has teeth
	var low := [Vector3(-1.4, 1.85, -0.38), Vector3(1.4, 1.85, -0.38), Vector3(1.4, 1.85, -1.5), Vector3(-1.4, 1.85, -1.5)]
	var high := [Vector3(-0.42, 2.85, -0.72), Vector3(0.42, 2.85, -0.72), Vector3(0.42, 2.85, -1.4), Vector3(-0.42, 2.85, -1.4)]
	for i in 4:
		var j := (i + 1) % 4
		k.quad(high[i], high[j], low[j], low[i], "plate")
	k.box(Vector3(0, 1.78, -0.42), Vector3(2.86, 0.16, 0.14), "beam", "beam")
	k.box(Vector3(-1.38, 1.78, -0.95), Vector3(0.12, 0.16, 1.1), "beam", "beam")
	k.box(Vector3(1.38, 1.78, -0.95), Vector3(0.12, 0.16, 1.1), "beam", "beam")
	for i in 7:                           # the teeth of the maw
		var x := -0.75 + i * 0.25
		k.tri(Vector3(x - 0.1, 1.8, -0.35), Vector3(x + 0.1, 1.8, -0.35), Vector3(x, 1.42 if i % 2 == 0 else 1.55, -0.33), "ceramic")
	for s: float in [-1.0, 1.0]:          # two horns on the hood
		var h := [Vector3(1.2 * s, 1.95, -0.55), Vector3(1.72 * s, 2.2, -0.5), Vector3(1.95 * s, 2.7, -0.48), Vector3(1.78 * s, 3.2, -0.5)]
		k.bar(h[0], h[1], 0.34, "ceramic")
		k.bar(h[1], h[2], 0.25, "ceramic")
		k.bar(h[2], h[3], 0.13, "ceramic")
	k.box(Vector3(0, 2.8, -1.06), Vector3(0.95, 0.16, 0.8), "beam", "beam")
	_stack(k, Vector3(0, 2.9, -1.06), 0.32, 1.25)
	k.puff(Vector3(0, 4.35, -1.06), "smoke")
	k.puff(Vector3(0.1, 1.0, -0.6), "sparks")
	# the anvil, larger than any you have seen, with a blade on it that still glows
	k.box(Vector3(-0.1, 0.12, 0.72), Vector3(1.0, 0.26, 0.72), "beam", "beam")
	k.box(Vector3(-0.1, 0.38, 0.72), Vector3(0.46, 0.26, 0.4), "beam", "")
	k.box(Vector3(-0.05, 0.62, 0.72), Vector3(1.16, 0.28, 0.5), "beam", "steelflat", {"low": true})
	for z: float in [0.47, 0.97]:
		k.tri(Vector3(-0.63, 0.9, z), Vector3(-0.63, 0.66, z), Vector3(-1.14, 0.88, 0.72), "beam")
	k.tri(Vector3(-0.63, 0.9, 0.47), Vector3(-0.63, 0.9, 0.97), Vector3(-1.14, 0.88, 0.72), "steelflat")
	k.box(Vector3(0.12, 0.9, 0.72), Vector3(0.92, 0.06, 0.13), "amber", "amber", {"noshade": 1})
	k.tri(Vector3(0.58, 0.95, 0.65), Vector3(0.58, 0.95, 0.79), Vector3(0.84, 0.95, 0.72), "amber")
	k.box(Vector3(-0.4, 0.9, 0.72), Vector3(0.14, 0.09, 0.3), "beam", "beam")
	k.halo(Vector3(0.15, 1.0, 0.82), 0.85, Color(FIRE, 0.8))
	# hammer, leaning on it
	k.bar(Vector3(0.75, 0.14, 1.25), Vector3(0.52, 0.98, 1.02), 0.07, "crate")
	k.box(Vector3(0.5, 0.95, 1.0), Vector3(0.42, 0.2, 0.2), "steelflat", "steelflat")
	# right: a rack with weapons on it. Left: the trough to cool them in, and the bellows
	k.box(Vector3(1.66, 0.1, 0.35), Vector3(0.12, 1.55, 1.6), "plate", "platefine")
	k.box(Vector3(1.6, 1.62, 0.35), Vector3(0.2, 0.12, 1.7), "piperust", "piperust")
	_flat(k, Vector3(1.59, 0.25, -0.35), Vector3(0, 0, 1), 1.4, 1.3, "rack")
	for i in 4:
		var z := -0.22 + i * 0.36
		k.bar(Vector3(1.38, 0.16, z), Vector3(1.52, 1.8 + 0.22 * (i % 2), z), 0.085, "steelflat")
		k.box(Vector3(1.43, 0.72, z), Vector3(0.1, 0.08, 0.27), "piperust", "piperust")
		k.box(Vector3(1.40, 0.36, z), Vector3(0.09, 0.3, 0.09), "crate", "crate")
	k.box(Vector3(-1.36, 0.12, 0.62), Vector3(0.62, 0.42, 1.1), "crate", "cratetop")
	k.box(Vector3(-1.36, 0.52, 0.62), Vector3(0.48, 0.05, 0.96), "dark", "bluewin")
	for z: float in [0.25, 0.99]:
		k.box(Vector3(-1.36, 0.14, z), Vector3(0.68, 0.44, 0.08), "piperust", "piperust")
	k.can(Vector3(-1.5, 0.12, -0.25), 0.27, 0.62, "red", "cratetop", 8, 0.17, 3.0)
	k.pipe([Vector3(-1.5, 0.5, -0.4), Vector3(-1.5, 0.5, -0.75), Vector3(-1.25, 0.5, -0.9)], 0.07, "pipe")
	_barrel(k, Vector3(1.3, 0.1, 1.32))
	k.box(Vector3(-0.75, 0.12, 1.32), Vector3(0.4, 0.34, 0.34), "hazbox", "platefine", {"fits": true})
	# light
	k.lamp(Vector3(0, 1.1, -0.4), FIRE, 1.5, 3.0)
	k.lamp(Vector3(0.1, 1.3, 0.9), FIRE, 0.9, 2.0)
	k.halo(Vector3(0, 1.15, -0.55), 1.5, Color(FIRE, 0.6))
	k.amber(Vector3(1.6, 1.85, 1.15), 1.2)
	k.amber(Vector3(-1.72, 0.4, 1.35), 1.2)
	real.append([Vector3(0.0, 1.4, 1.6), Color(1.0, 0.52, 0.2), 2.1, 8.5])
	if level >= 1:                        # a second fire in the chimney and glowing runes on the hearth
		for y: float in [3.2, 3.6]:
			k.box(Vector3(0, y, -0.72), Vector3(0.3, 0.1, 0.06), "amber", "amber", {"noshade": 1})
		for i in 5:
			k.box(Vector3(-0.9 + i * 0.45, 0.28, -0.485), Vector3(0.1 + 0.08 * (i % 2), 0.2, 0.03), "amber", "amber", {"noshade": 1})
		k.can(Vector3(-0.95, 2.35, -1.2), 0.15, 1.2, "stacktop", "dark", 8)
		k.can(Vector3(0.95, 2.35, -1.2), 0.15, 1.2, "stacktop", "dark", 8)


static func _shield(k: Kit, level: int, real: Array) -> void:
	k.at = k.at * Transform3D(Basis.from_scale(Vector3(1.2, 1.12, 1.2)), Vector3.ZERO)
	k.can(Vector3.ZERO, 1.62, 0.7, "plate", "plateroof", 8, 1.5, 2.0)
	k.can(Vector3(0, 0.7, 0), 1.56, 0.12, "stack", "", 8)
	for i in 4:                           # corner blocks with a blue cap; the field springs from them
		var a := PI * 0.5 * i
		var d := Vector3(sin(a), 0, cos(a))
		var keep := k.at
		k.at = k.on(d * 1.45, a)
		k.box(Vector3.ZERO, Vector3(0.62, 0.95, 0.5), "bunker", "platefine", {"front": "hazard", "in": Vector2(0.04, 0.04)})
		k.box(Vector3(0, 0.95, 0), Vector3(0.34, 0.42, 0.3), "platefine", "blue", {"in": Vector2(0.05, 0.05)})
		k.halo(Vector3(0, 1.45, 0), 0.5, Color(BLUE, 0.8))
		k.lamp(Vector3(0, 1.4, 0.2), BLUE, 0.8, 1.3)
		k.at = keep
	for i in 4:                           # ribs that carry blue windows
		var a := PI * 0.5 * i + PI * 0.25
		var d := Vector3(sin(a), 0, cos(a))
		var keep := k.at
		k.at = k.on(d * 1.12, a)
		k.box(Vector3(0, 0, 0.3), Vector3(0.7, 0.8, 0.3), "plate", "platefine", {"front": "grille", "fit": true})
		k.box(Vector3(0, 0.8, 0), Vector3(0.5, 0.32, 0.55), "platefine", "blue", {"in": Vector2(0.04, 0.1)})
		k.halo(Vector3(0, 1.0, 0.3), 0.5, Color(BLUE, 0.55))
		k.lamp(Vector3(0, 1.0, 0.6), BLUE, 0.8, 1.4)
		k.at = keep
	# the stepped core
	k.can(Vector3(0, 0.82, 0), 0.95, 0.45, "stack", "steelflat", 12, 0.85)
	k.can(Vector3(0, 1.27, 0), 0.62, 0.4, "tankband", "steelflat", 12, 0.56)
	k.can(Vector3(0, 1.55, 0), 0.585, 0.08, "blue", "", 12)
	k.can(Vector3(0, 1.67, 0), 0.46, 0.35, "stack", "steelflat", 12)
	k.can(Vector3(0, 1.8, 0), 0.475, 0.07, "blue", "", 12)
	k.can(Vector3(0, 2.02, 0), 0.38, 0.12, "tank", "blue", 12)
	k.move = Kit.TURN
	k.speed = 0.12
	k.pivot = Vector3.ZERO
	for i in 3:                           # claws that circle the beam
		var a := TAU * i / 3.0
		k.bar(Vector3(sin(a) * 0.36, 2.1, cos(a) * 0.36), Vector3(sin(a) * 0.2, 2.6, cos(a) * 0.2), 0.09, "piperust")
	k.move = Kit.STILL
	k.move = Kit.FLICK
	k.pivot = Vector3(0, 2.1, 0)
	k.can(Vector3(0, 2.1, 0), 0.13, 0.9, "blue", "", 6, 0.02)
	k.move = Kit.STILL
	k.halo(Vector3(0, 2.4, 0.2), 1.2, Color(BLUE, 0.8))
	k.lamp(Vector3(0, 2.6, 0.3), BLUE, 1.6, 2.6)
	for i in 3:
		k.amber(Vector3(sin(i * 0.8 - 0.2) * 0.95, 1.05, cos(i * 0.8 - 0.2) * 0.95), 0.8)
	k.dome(Vector3(0, 0.82, 0), 1.6, 1.75, "field", 16, 6)
	k.rim(Vector3(0, 0.82, 0), Vector2(1.6 * 1.2, 1.75 * 1.12), Color(0.12, 0.45, 1.0, 0.9))
	real.append([Vector3(0.6, 2.0, 2.0), Color(0.35, 0.65, 1.0), 1.5, 9.0])
	if level >= 1:                        # pylons outside the dome
		for i in 4:
			var a := PI * 0.5 * i
			var d := Vector3(sin(a), 0, cos(a)) * 1.72
			k.can(d + Vector3(0, 0.6, 0), 0.1, 1.5, "ceramic", "", 6, 0.07)
			k.can(d + Vector3(0, 2.1, 0), 0.13, 0.14, "blue", "blue", 6)
			k.halo(d + Vector3(0, 2.2, 0), 0.55, Color(BLUE, 0.9))
		k.can(Vector3(0, 0.72, 0), 1.585, 0.08, "neon", "", 8)
		k.can(Vector3(0, 0.95, 0), 0.98, 0.07, "neon", "", 12)


static func _ring(k: Kit, y: float, r0: float, r1: float, h: float, n: int = 12) -> void:
	k.can(Vector3(0, y, 0), r1, h, "stack", "", n)
	for i in n:                           # the top, open in the middle, and the inside of the far half
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var p := Vector3(sin(a), 0, cos(a))
		var q := Vector3(sin(b), 0, cos(b))
		var u := Vector3(0, y + h, 0)
		k.quad(q * r0 + u, p * r0 + u, p * r1 + u, q * r1 + u, "platefine", false, true)
		k.quad(q * r0 + u, p * r0 + u, p * r0 + u - Vector3(0, h, 0), q * r0 + u - Vector3(0, h, 0), "beam", false, false) if (k.at.basis * (p + q)).z < 0.0 else null


static func _reactor(k: Kit, level: int, real: Array) -> void:
	k.can(Vector3.ZERO, 2.35, 0.5, "plate", "plateroof", 8, 2.25, 2.0)
	k.can(Vector3(0, 0.5, 0), 1.35, 0.55, "stack", "platefine", 12, 1.2)
	k.can(Vector3(0, 1.05, 0), 0.85, 0.12, "tealbar", "", 12)
	# the crystal in its cage
	_crystal(k, Vector3(0, 1.05, 0), 0.92, 3.2, 7)
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		_crystal(k, Vector3(sin(a) * 0.78, 1.05, cos(a) * 0.78), 0.3, 1.5 + 0.35 * (i % 2), 5)
	_ring(k, 1.5, 1.25, 1.72, 0.5)
	_ring(k, 3.45, 0.72, 1.12, 0.36)
	for i in 8:                           # studs around the rings
		var a := TAU * (i + 0.5) / 8.0
		k.box(Vector3(sin(a) * 1.7, 1.46, cos(a) * 1.7), Vector3(0.2, 0.6, 0.2), "platefine", "steelflat", {"noshade": 1})
	k.can(Vector3(0, 3.55, 0), 0.5, 0.5, "stack", "platefine", 9, 0.42)
	k.can(Vector3(0, 4.05, 0), 0.36, 0.95, "stack", "", 9)
	k.can(Vector3(0, 4.3, 0), 0.38, 0.08, "tealbar", "", 9)
	k.can(Vector3(0, 4.6, 0), 0.38, 0.08, "tealbar", "", 9)
	for i in 6:
		var a := TAU * i / 6.0
		k.box(Vector3(sin(a) * 0.38, 3.95, cos(a) * 0.38), Vector3(0.13, 1.15, 0.13), "platefine", "steelflat", {"noshade": 1})
	k.can(Vector3(0, 5.0, 0), 0.3, 0.12, "stack", "tealbar", 9, 0.25)
	for x: float in [-0.12, 0.12]:
		k.can(Vector3(x, 5.05, 0), 0.03, 0.8, "pipe", "", 4)
	k.halo(Vector3(0, 2.6, 0.9), 1.9, Color(ICE, 0.32))
	k.halo(Vector3(0, 1.3, 1.2), 1.2, Color(ICE, 0.2))
	k.lamp(Vector3(-0.6, 2.7, 1.7), ICE, 0.9, 2.4)
	k.lamp(Vector3(0.9, 2.7, 1.5), ICE, 0.8, 2.4)
	k.lamp(Vector3(0, 1.3, 2.0), ICE, 0.6, 1.6)
	# arms that hold it: one on each corner, bending inwards
	for i in 4:
		var a := PI * 0.5 * i + PI * 0.25
		var keep := k.at
		k.at = k.on(Vector3.ZERO, a)
		k.box(Vector3(0, 0, 2.0), Vector3(0.72, 1.45, 0.62), "plate", "platefine", {"in": Vector2(0.07, 0.08)})
		k.box(Vector3(0, 1.45, 1.86), Vector3(0.46, 0.75, 0.42), "platefine", "steelflat", {"in": Vector2(0.05, 0.05)})
		k.bar(Vector3(0, 2.1, 1.82), Vector3(0, 3.6, 1.05), 0.27, "stack")
		k.box(Vector3(0, 3.4, 1.12), Vector3(0.4, 0.5, 0.3), "platefine", "steelflat", {"in": Vector2(0.04, 0.04)})
		k.amber(Vector3(0, 2.3, 1.95), 1.2)
		k.box(Vector3(0, 0.7, 2.27), Vector3(0.1, 0.5, 0.05), "amber", "", {"noshade": 1})
		k.halo(Vector3(0, 0.95, 2.35), 0.45, Color(WARM, 0.7))
		k.at = keep
	# tanks and machine blocks between them
	for q: Array in [[0.0, "tank"], [PI * 1.5, "tank"], [PI * 0.5, "tankband"]]:
		var a: float = q[0]
		var d := Vector3(sin(a), 0, cos(a))
		var keep := k.at
		k.at = k.on(Vector3.ZERO, a)
		k.box(Vector3(0, 0, 2.05), Vector3(1.5, 0.72, 0.7), "plate", "platefine", {"in": Vector2(0.05, 0.05)})
		_flat(k, Vector3(-0.3, 0.08, 2.41), R, 0.5, 0.52, "grille")
		k.can(Vector3(0.45, 0.72, 2.0), 0.27, 1.0, q[1], "", 9)
		k.dome(Vector3(0.45, 1.72, 2.0), 0.27, 0.2, q[1], 9, 2)
		k.amber(Vector3(0.45, 1.98, 2.0), 1.2)
		k.flood(Vector3(-0.35, 1.45, 1.42), F, 0.8, 0.7)
		k.pipe([Vector3(-0.45, 0.72, 2.0), Vector3(-0.45, 1.1, 2.0), Vector3(-0.45, 1.1, 1.3)], 0.08, "piperust")
		k.at = keep
	real.append([Vector3(0.0, 2.6, 3.0), ICE, 1.9, 13.0])
	k.puff(Vector3(0, 5.3, 0), "steam")
	if level >= 1:                        # a third ring that turns, neon on the foot
		k.can(Vector3(0, 0.42, 0), 2.38, 0.09, "neon", "", 8)
		k.move = Kit.TURN
		k.speed = 0.08
		k.pivot = Vector3.ZERO
		for i in 6:
			var a := TAU * i / 6.0
			var d := Vector3(sin(a), 0, cos(a)) * 1.5
			k.bar(d + Vector3(0, 2.75, 0), Vector3(sin(a + TAU / 6.0), 0, cos(a + TAU / 6.0)) * 1.5 + Vector3(0, 2.75, 0), 0.1, "piperust")
			k.box(d + Vector3(0, 2.62, 0), Vector3(0.2, 0.26, 0.2), "tealbar", "steelflat", {})
		k.move = Kit.STILL


static func _exchange(k: Kit, _level: int, real: Array) -> void:
	k.box(Vector3.ZERO, Vector3(4.2, 0.25, 4.2), "concrete", "slab")
	# the tower itself, stepping in twice
	k.box(Vector3(0, 0.25, -0.5), Vector3(1.75, 5.9, 1.75), "ribdark", "plateroof")
	k.quad(Vector3(-0.5, 5.75, 0.39), Vector3(0.5, 5.75, 0.39), Vector3(0.5, 2.0, 0.39), Vector3(-0.5, 2.0, 0.39), "winstall", true, false)
	k.quad(Vector3(-0.89, 5.75, -1.0), Vector3(-0.89, 5.75, 0.0), Vector3(-0.89, 2.0, 0.0), Vector3(-0.89, 2.0, -1.0), "winstall", true, false)
	for x: float in [-0.84, -0.56, 0.56, 0.84]:
		k.box(Vector3(x, 0.25, 0.42), Vector3(0.14, 6.05, 0.14), "platefine", "steelflat", {"noshade": 1})
	for z: float in [-1.3, -1.06, 0.06]:
		k.box(Vector3(-0.91, 0.25, z), Vector3(0.12, 6.05, 0.14), "platefine", "steelflat", {"noshade": 1})
	k.box(Vector3(0, 6.1, -0.5), Vector3(1.95, 0.2, 1.95), "platefine", "plateroof", {"low": true})
	k.box(Vector3(0, 6.3, -0.5), Vector3(1.2, 0.5, 1.2), "plate", "plateroof")
	k.box(Vector3(0, 6.8, -0.5), Vector3(0.55, 1.1, 0.55), "platefine", "steelflat", {"in": Vector2(0.08, 0.08)})
	k.box(Vector3(0, 6.85, -0.2), Vector3(0.12, 0.9, 0.05), "violet", "", {"noshade": 1})
	k.box(Vector3(-0.29, 6.85, -0.5), Vector3(0.05, 0.9, 0.12), "violet", "", {"noshade": 1})
	k.can(Vector3(0, 7.9, -0.5), 0.05, 0.95, "violet", "", 5, 0.015)
	k.halo(Vector3(0, 8.3, -0.4), 0.7, Color(GOLD, 0.7))
	k.halo(Vector3(0, 7.3, -0.1), 0.8, Color(GOLD, 0.55))
	k.can(Vector3(0.45, 6.8, -0.9), 0.025, 1.1, "pipe", "", 4)
	k.amber(Vector3(-0.45, 6.4, 0.45), 1.1)
	k.flood(Vector3(0.7, 6.0, 0.5), F, 1.3, 0.55)
	k.flood(Vector3(-0.7, 6.0, 0.5), F, 1.3, 0.55)
	k.flood(Vector3(-0.98, 6.0, -1.18), Vector3(-1, 0, 0), 1.3, 0.6)
	# wings with the big screens
	k.box(Vector3(-1.45, 0.25, -0.35), Vector3(1.15, 3.7, 1.3), "ribdark", "plateroof")
	k.box(Vector3(-1.45, 3.95, -0.35), Vector3(1.25, 0.12, 1.4), "platefine", "plateroof", {"low": true})
	k.box(Vector3(-1.45, 4.07, -0.35), Vector3(0.5, 0.3, 0.5), "platefine", "steelflat")
	k.box(Vector3(-1.45, 1.75, 0.34), Vector3(1.0, 2.05, 0.08), "beam", "steelflat", {"front": "screen1", "fit": true})
	k.box(Vector3(-2.06, 1.75, -0.35), Vector3(0.08, 2.05, 1.0), "beam", "steelflat", {"left": "screen2", "fit": true})
	k.box(Vector3(1.45, 0.25, -0.35), Vector3(1.15, 4.3, 1.3), "ribdark", "plateroof")
	k.box(Vector3(1.45, 4.55, -0.35), Vector3(1.25, 0.12, 1.4), "platefine", "plateroof", {"low": true})
	k.box(Vector3(1.45, 2.0, 0.36), Vector3(1.05, 2.45, 0.1), "beam", "steelflat", {"front": "screen2", "fit": true})
	for q: Vector3 in [Vector3(-1.45, 2.8, 0.6), Vector3(1.45, 3.2, 0.6), Vector3(-2.3, 2.8, -0.35)]:
		k.halo(q, 1.3, Color(GOLD, 0.32))
		k.lamp(q + Vector3(0, 0, 0.35), GOLD, 1.1, 2.0)
	# the front blocks and the entrance
	k.box(Vector3(-1.45, 0.25, 0.95), Vector3(1.05, 1.6, 1.1), "ribdark", "plateroof", {"front": "wincone", "fit": true, "left": "winlow"})
	k.box(Vector3(-1.45, 1.85, 0.95), Vector3(1.15, 0.1, 1.2), "platefine", "plateroof", {"low": true})
	k.box(Vector3(1.45, 0.25, 0.95), Vector3(1.05, 1.9, 1.1), "ribdark", "plateroof", {"front": "winlow", "fit": true, "left": "winlow"})
	k.box(Vector3(1.45, 2.15, 0.95), Vector3(1.15, 0.1, 1.2), "platefine", "plateroof", {"low": true})
	k.box(Vector3(0, 0.25, 0.85), Vector3(1.5, 1.5, 0.9), "ribdark", "plateroof", {"front": "ticker", "fit": true})
	k.box(Vector3(0, 0.25, 1.35), Vector3(1.25, 0.95, 0.35), "platefine", "platefine", {"front": "entrance", "fit": true})
	k.box(Vector3(0, 1.2, 1.4), Vector3(1.45, 0.12, 0.65), "platefine", "plateroof", {"low": true})
	k.box(Vector3(0, 1.22, 1.73), Vector3(1.45, 0.08, 0.03), "neon", "", {"noshade": 1})
	for i in 3:
		k.box(Vector3(0, 0, 1.95 + i * 0.14), Vector3(1.5, 0.25 - 0.08 * i, 0.16), "concrete", "steelflat", {"noshade": 1})
	k.lamp(Vector3(0, 0.8, 1.95), WARM, 1.6, 2.0)
	k.halo(Vector3(0, 0.7, 1.7), 0.95, Color(WARM, 0.6))
	k.halo(Vector3(-1.45, 0.7, 1.65), 0.7, Color(WARM, 0.35))
	k.halo(Vector3(1.45, 0.7, 1.65), 0.7, Color(WARM, 0.35))
	for x: float in [-0.75, 0.75]:
		k.box(Vector3(x, 0.25, 1.6), Vector3(0.2, 1.15, 0.2), "platefine", "steelflat")
		k.amber(Vector3(x, 1.5, 1.6), 1.1)
	real.append([Vector3(0.0, 1.8, 3.0), Color(1.0, 0.7, 0.4), 1.8, 8.0])
	real.append([Vector3(1.6, 3.2, 2.0), Color(1.0, 0.78, 0.48), 1.8, 10.0])
	real.append([Vector3(-2.6, 2.8, 0.8), Color(1.0, 0.78, 0.48), 1.4, 9.0])
	# a halo of the company's colour around the top
	for q: Array in [[Vector3(0, 6.14, 0.49), Vector3(1.95, 0.12, 0.04)], [Vector3(-0.99, 6.14, -0.5), Vector3(0.04, 0.12, 1.95)], [Vector3(-1.45, 3.97, 0.36), Vector3(1.25, 0.09, 0.04)], [Vector3(1.45, 4.57, 0.36), Vector3(1.25, 0.09, 0.04)]]:
		k.box(q[0], q[1], "neon", "", {"noshade": 1})
	k.box(Vector3(1.45, 4.67, -0.35), Vector3(0.6, 0.7, 0.6), "plate", "steelflat", {"in": Vector2(0.08, 0.08)})
	k.can(Vector3(1.45, 5.37, -0.35), 0.03, 1.0, "violet", "", 4)


static func _fence(k: Kit) -> void:
	k.at = k.at * Transform3D(Basis.from_scale(Vector3(1.0, 1.35, 1.0)), Vector3.ZERO)
	k.box(Vector3.ZERO, Vector3(0.6, 0.32, 0.6), "bunker", "platefine", {"front": "hazard", "in": Vector2(0.05, 0.05)})
	k.box(Vector3(-0.27, 0, 0.27), Vector3(0.2, 0.6, 0.2), "platefine", "steelflat", {"in": Vector2(0.03, 0.03)})
	k.mast(Vector3(0, 0.42, 0), 0.34, 0.16, 0.95, "truss", 3)
	k.can(Vector3(0, 0.42, 0), 0.05, 1.35, "stack", "", 5)
	k.box(Vector3(0, 1.35, 0), Vector3(0.2, 0.1, 0.2), "beamrust", "steelflat", {})
	var keep := k.at
	k.at = Transform3D(Basis.from_scale(Vector3(1.0, 1.35, 1.0)), Vector3.ZERO)      # the arms lie along the screen, whatever way the wires go
	k.bar(Vector3(-0.26, 1.5, 0), Vector3(0.26, 1.5, 0), 0.07, "pipe")
	for x: float in [-0.26, 0.26]:
		k.can(Vector3(x, 1.08, 0), 0.07, 0.36, "ceramic", "", 6)
		k.can(Vector3(x, 1.5, 0), 0.035, 0.28, "tealbar", "", 5)
	k.move = Kit.FLICK
	k.pivot = Vector3(0, 1.62, 0)
	k.quad(Vector3(-0.26, 1.88, 0.02), Vector3(0.26, 1.88, 0.02), Vector3(0.26, 1.5, 0.02), Vector3(-0.26, 1.5, 0.02), "arc", true, false)
	k.move = Kit.STILL
	k.halo(Vector3(0, 1.72, 0), 0.55, Color(ICE, 0.35))
	k.at = keep
	k.amber(Vector3(-0.27, 0.64, 0.27), 0.7)
	k.lamp(Vector3(0, 1.6, 0.3), ICE, 0.8, 1.3)


# ---------------------------------------------------------------- an enemy base (5.12)

## One cell of a thick wall. The same on every side, so it runs any way: plates of concrete, a steel band, a parapet with gaps
static func _rampart(k: Kit) -> void:
	k.box(Vector3.ZERO, Vector3(2.04, 0.3, 2.04), "slab", "concrete", {"in": Vector2(0.06, 0.06)})
	k.box(Vector3(0, 0.3, 0), Vector3(1.84, 0.95, 1.84), "bunker", "plateroof", {"in": Vector2(0.08, 0.08)})
	k.box(Vector3(0, 0.72, 0), Vector3(1.86, 0.16, 1.86), "beamrust", "beamrust", {"noshade": 1})
	for x: float in [-0.62, 0.62]:
		for z: float in [-0.62, 0.62]:
			k.box(Vector3(x, 1.25, z), Vector3(0.44, 0.34, 0.44), "bunker", "platefine", {"in": Vector2(0.03, 0.03)})
	k.box(Vector3(-0.4, 0.34, 0.93), Vector3(0.5, 0.32, 0.06), "piperust", "steelflat", {"noshade": 1})


## The gate, two cells wide: a post on each side and a striped steel door between them
static func _rampart_gate(k: Kit, real: Array) -> void:
	for x: float in [-1.62, 1.62]:
		k.box(Vector3(x, 0, 0), Vector3(0.74, 1.75, 1.5), "bunker", "plateroof", {"in": Vector2(0.05, 0.05)})
		k.amber(Vector3(x, 1.8, 0.4), 1.4)
	k.box(Vector3(0, 0, 0), Vector3(2.6, 1.3, 0.5), "hazard", "steelflat", {"front": "gate", "back": "gate", "fit": true})
	k.box(Vector3(0, 1.3, 0), Vector3(2.6, 0.16, 0.66), "hazard", "beamrust", {})
	k.halo(Vector3(0, 1.0, 0.9), 0.9, Color(WARM, 0.35))
	k.lamp(Vector3(0, 1.5, 1.2), WARM, 0.9, 2.2)
	real.append([Vector3(0, 1.6, 1.4), Color(1.0, 0.45, 0.2), 1.4, 7.0])


## One cell of a wall between two rooms (5.17): smooth steel with a flat top, so it reads as another thing than the thick outer walls
static func _base_steel(k: Kit) -> void:
	k.box(Vector3.ZERO, Vector3(2.04, 0.2, 2.04), "slab", "", {"noshade": 1})
	k.box(Vector3(0, 0.2, 0), Vector3(2.02, 0.95, 2.02), "platefine", "ribdark", {"smooth": 1})
	k.box(Vector3(0, 1.15, 0), Vector3(1.3, 0.1, 1.3), "plate", "plate", {"noshade": 1})
	k.box(Vector3(0, 0.92, 0), Vector3(2.03, 0.1, 2.03), "red", "", {"noshade": 1, "smooth": 1})


## One cell of the roof over a room nobody has broken into
static func _base_roof(k: Kit, level: int) -> void:
	k.box(Vector3(0, 1.0, 0), Vector3(2.02, 0.2, 2.02), "steelflat", "roofrib", {"noshade": 1, "smooth": 1})
	if level == 1:
		k.box(Vector3(0, 1.2, 0), Vector3(1.3, 0.16, 1.0), "beamrust", "roofwin", {"noshade": 1})
		k.halo(Vector3(0, 1.45, 0.1), 0.8, Color(WARM, 0.35))
	elif level == 2:
		k.box(Vector3(0, 1.2, 0), Vector3(0.9, 0.3, 0.9), "platefine", "vent", {"in": Vector2(0.05, 0.05), "noshade": 1})


## A steel door between two posts, two cells wide
static func _base_door(k: Kit, level: int, real: Array) -> void:
	var keep := k.at
	if level == 1:
		k.at = k.on(Vector3.ZERO, PI * 0.5)
	for x: float in [-1.8, 1.8]:
		k.box(Vector3(x, 0, 0), Vector3(0.4, 1.3, 1.5), "platefine", "steelflat", {"in": Vector2(0.03, 0.03)})
	k.box(Vector3.ZERO, Vector3(3.2, 1.0, 0.36), "shutter", "hazard", {})
	k.box(Vector3(0, 1.0, 0), Vector3(3.2, 0.14, 0.5), "hazard", "hazard", {"noshade": 1})
	for z: float in [-0.3, 0.3]:
		k.amber(Vector3(0, 1.2, z), 0.8)
	k.at = keep
	k.halo(Vector3(0, 0.9, 0.7), 0.7, Color(WARM, 0.35))
	k.lamp(Vector3(0, 1.3, 1.0), WARM, 0.8, 2.0)
	real.append([Vector3(0, 1.4, 1.2), Color(1.0, 0.55, 0.22), 1.1, 6.0])


## The vault door: thick, barred and red. It sinks away when both locks are gone
static func _base_vault(k: Kit, real: Array) -> void:
	for x: float in [-1.7, 1.7]:
		k.box(Vector3(x, 0, 0), Vector3(0.6, 1.6, 1.9), "bunker", "plateroof", {"in": Vector2(0.04, 0.04)})
		k.amber(Vector3(x, 1.65, 0.6), 1.3, Color(1.0, 0.16, 0.1), "redlamp")
	k.box(Vector3.ZERO, Vector3(2.8, 1.35, 1.1), "plate", "steelflat", {})
	k.box(Vector3(0, 1.35, 0), Vector3(2.8, 0.12, 1.2), "hazard", "hazard", {"noshade": 1})
	for y: float in [0.3, 0.85]:
		k.box(Vector3(0, y, 0.58), Vector3(2.7, 0.18, 0.12), "beamrust", "beamrust", {"noshade": 1})
	k.box(Vector3(0, 0.45, 0.62), Vector3(0.6, 0.5, 0.16), "ribred", "steelflat", {"noshade": 1})
	k.box(Vector3(0, 0.6, 0.71), Vector3(0.24, 0.2, 0.05), "redlamp", "redlamp", {"noshade": 1, "smooth": 1})
	k.halo(Vector3(0, 0.75, 0.95), 1.0, Color(1.0, 0.12, 0.08, 0.5))
	k.lamp(Vector3(0, 0.9, 1.4), Color(1.0, 0.16, 0.1), 1.0, 2.4)
	real.append([Vector3(0, 1.2, 1.6), Color(1.0, 0.16, 0.1), 1.6, 7.0])


## A power lock: a switch cabinet with a live crystal on top
static func _base_lock(k: Kit, real: Array) -> void:
	k.box(Vector3.ZERO, Vector3(1.7, 0.18, 1.7), "hazard", "platefine", {})
	k.box(Vector3(0, 0.18, -0.15), Vector3(1.2, 0.95, 0.8), "ribdark", "platefine", {"front": "controls"})
	for x: float in [-0.7, 0.7]:
		k.can(Vector3(x, 0.18, 0.35), 0.17, 0.85, "tankband", "platefine", 8)
		k.pipe([Vector3(x, 1.0, 0.35), Vector3(x * 0.8, 1.35, 0.1), Vector3(x * 0.3, 1.35, -0.15)], 0.05, "pipe")
	_crystal(k, Vector3(0, 1.1, -0.15), 0.3, 0.95, 6)
	k.halo(Vector3(0, 1.5, 0.2), 1.0, Color(ICE, 0.5))
	k.lamp(Vector3(0, 1.4, 0.6), ICE, 1.0, 2.2)
	real.append([Vector3(0, 1.6, 0.8), ICE, 1.5, 6.0])


## The strongbox in the stores
static func _base_box(k: Kit, real: Array) -> void:
	k.box(Vector3.ZERO, Vector3(1.5, 0.14, 1.3), "wood", "wood", {"noshade": 1})
	k.box(Vector3(0, 0.14, 0), Vector3(1.3, 0.6, 1.0), "contdoor", "cratetop", {})
	k.box(Vector3(0, 0.74, 0), Vector3(1.34, 0.16, 1.04), "beamrust", "hazard", {"in": Vector2(0.06, 0.06)})
	for x: float in [-0.45, 0.45]:
		k.box(Vector3(x, 0.14, 0), Vector3(0.1, 0.78, 1.08), "beamrust", "beamrust", {"noshade": 1})
	k.box(Vector3(0, 0.4, 0.53), Vector3(0.24, 0.24, 0.08), "amber", "amber", {"noshade": 1, "smooth": 1})
	k.halo(Vector3(0, 0.7, 0.7), 0.7, Color(GOLD, 0.5))
	k.lamp(Vector3(0, 0.8, 0.9), GOLD, 0.8, 1.6)
	real.append([Vector3(0, 1.0, 1.0), GOLD, 1.0, 4.5])


# ---------------------------------------------------------------- the siege camp and its mortar

## A ridge tent standing on p, its way in at the front. s = width, height of the ridge, depth; wall = height of the low side walls
static func _tent(k: Kit, p: Vector3, s: Vector3, wall: float, yaw: float, lit: bool) -> void:
	var keep := k.at
	k.at = k.on(p, yaw)
	var w := s.x * 0.5
	var d := s.z * 0.5
	k.move = Kit.SAG                      # it caves in when the camp is badly hurt, the small one first
	k.speed = (0.62 if lit else 0.34) * 8.0
	k.pivot = Vector3.ZERO
	var over := 0.08                      # the cloth hangs over the walls a little
	k.quad(Vector3(-w, wall, -d), Vector3(-w, wall, d), Vector3(-w, 0, d), Vector3(-w, 0, -d), "sandbag")
	k.quad(Vector3(w, wall, d), Vector3(w, wall, -d), Vector3(w, 0, -d), Vector3(w, 0, d), "sandbag")
	k.quad(Vector3(0, s.y, -d - over), Vector3(0, s.y, d + over), Vector3(-w - over, wall - 0.04, d + over), Vector3(-w - over, wall - 0.04, -d - over), "sandbag", false, false)
	k.quad(Vector3(0, s.y, d + over), Vector3(0, s.y, -d - over), Vector3(w + over, wall - 0.04, -d - over), Vector3(w + over, wall - 0.04, d + over), "sandbag", false, false)
	# the gable at the front: two wings of cloth and the dark way in between them
	k.quad(Vector3(-w, wall, d), Vector3(-w * 0.3, wall, d), Vector3(-w * 0.3, 0, d), Vector3(-w, 0, d), "sandbag", false, false)
	k.quad(Vector3(w * 0.3, wall, d), Vector3(w, wall, d), Vector3(w, 0, d), Vector3(w * 0.3, 0, d), "sandbag", false, false)
	k.tri(Vector3(-w, wall, d), Vector3(0, s.y, d), Vector3(w, wall, d), "sandbag")
	k.quad(Vector3(-w * 0.3, wall, d - 0.01), Vector3(w * 0.3, wall, d - 0.01), Vector3(w * 0.3, 0, d - 0.01), Vector3(-w * 0.3, 0, d - 0.01), "doorwarm" if lit else "dark", lit, false)
	k.bar(Vector3(0, s.y + 0.03, -d - over), Vector3(0, s.y + 0.03, d + over), 0.05, "paint")      # the ridge in the company's colour
	k.bar(Vector3(0, 0, d + 0.02), Vector3(0, s.y + 0.12, d + 0.02), 0.05, "beam")
	k.move = Kit.STILL
	k.speed = 0.0
	k.block(Vector3(0, s.y * 0.4, 0), Vector3(w * 0.8, s.y * 0.4, d))
	if lit:
		k.halo(Vector3(0, wall * 0.7, d + 0.1), 0.6, Color(WARM, 0.7))
		k.lamp(Vector3(0, wall * 0.6, d + 0.35), WARM, 0.9, 1.5)
	k.at = keep


static func _camp(k: Kit, real: Array) -> void:
	_tent(k, Vector3(-0.75, 0, -0.55), Vector3(1.7, 1.3, 1.6), 0.5, 0.0, true)
	_tent(k, Vector3(0.95, 0, -1.0), Vector3(1.2, 0.95, 1.2), 0.36, -0.35, false)
	# the flag in the company's colour, on a pole that leans over when the camp is hurt
	k.move = Kit.WAVE
	k.pivot = Vector3(-1.55, 0, 1.0)
	var seg := k.seg
	k.seg = 0.12
	k.can(Vector3(-1.55, 0, 1.0), 0.04, 3.0, "tank", "", 5)
	k.both(Vector3(-1.52, 2.98, 1.0), Vector3(-0.62, 2.9, 1.06), Vector3(-0.62, 2.36, 1.06), Vector3(-1.52, 2.4, 1.0), "paint", true)
	k.both(Vector3(-1.52, 2.4, 1.0), Vector3(-0.95, 2.37, 1.04), Vector3(-0.95, 2.22, 1.04), Vector3(-1.52, 2.25, 1.0), "chevron", true)
	k.seg = seg
	k.move = Kit.STILL
	# a lantern on a post between the tents and the store
	k.can(Vector3(0.2, 0, 0.55), 0.045, 1.75, "stack", "", 5)
	k.bar(Vector3(0.2, 1.72, 0.55), Vector3(0.52, 1.72, 0.55), 0.05, "beam")
	k.move = Kit.SWING
	k.pivot = Vector3(0.5, 1.72, 0.55)
	k.bar(Vector3(0.5, 1.72, 0.55), Vector3(0.5, 1.58, 0.55), 0.03, "beam")
	k.box(Vector3(0.5, 1.34, 0.55), Vector3(0.16, 0.24, 0.16), "amber", "steelflat", {"noshade": 1})
	k.move = Kit.STILL
	k.halo(Vector3(0.5, 1.52, 0.6), 1.1, Color(WARM, 0.75))
	k.lamp(Vector3(0.5, 1.4, 0.75), WARM, 1.5, 2.6)
	k.pool(Vector3(0.5, 0.02, 0.75), Vector2(2.2, 1.8), Color(WARM, 0.22))
	# a table with a radio, a barrel, bags along the side the hills are on
	k.box(Vector3(-0.55, 0.32, 0.95), Vector3(0.7, 0.06, 0.4), "wood", "wood", {"low": true})
	for x: float in [-0.82, -0.28]:
		k.box(Vector3(x, 0, 0.95), Vector3(0.06, 0.32, 0.3), "beam", "", {"noshade": 1})
	k.box(Vector3(-0.68, 0.38, 0.95), Vector3(0.24, 0.17, 0.16), "ribdark", "steelflat", {"front": "controls", "fit": true, "noshade": 1})
	k.can(Vector3(-0.62, 0.55, 0.9), 0.012, 0.55, "pipe", "", 4)
	_barrel(k, Vector3(-1.2, 0, 0.35))
	_barrel(k, Vector3(1.75, 0, -0.25), "drum")
	_bags(k, Vector3(-1.85, 0, -1.3), Vector3(-1.85, 0, 0.1), 0.42)
	_bags(k, Vector3(1.0, 0, 1.75), Vector3(1.85, 0, 1.2), 0.42)
	k.amber(Vector3(-1.85, 0.5, 0.1), 0.9)
	real.append([Vector3(0.5, 1.6, 0.9), Color(1.0, 0.72, 0.4), 2.2, 9.0])
	real.append([Vector3(-0.75, 0.7, 0.7), WARM, 1.2, 5.0])


## What the camp holds, as a pile beside the lantern: 0 an empty pallet .. 3 stacked high
static func _camp_store(k: Kit, level: int) -> void:
	var o := Vector3(1.0, 0, 0.55)
	k.box(o, Vector3(1.3, 0.07, 1.0), "wood", "wood", {"noshade": 1})
	var low := [Vector3(-0.38, 0.07, -0.2), Vector3(0.1, 0.07, -0.24), Vector3(-0.36, 0.07, 0.24), Vector3(0.42, 0.07, 0.2), Vector3(0.06, 0.07, 0.22)]
	var high := [Vector3(-0.3, 0.44, -0.16), Vector3(0.14, 0.44, -0.06), Vector3(-0.08, 0.81, -0.12)]
	var n: int = [0, 2, 5, 5][level]
	for i in n:
		_crate(k, o + low[i], 0.42 - 0.03 * (i % 2), 0.15 * i - 0.2)
	for i: int in [0, 0, 1, 3][level]:
		_crate(k, o + high[i], 0.4 - 0.04 * (i % 2), 0.4 - 0.3 * i)
	if level >= 1:                        # shells in their box
		k.box(o + Vector3(0.5, 0.07, -0.28), Vector3(0.34, 0.26, 0.3), "hazbox", "dark", {"fits": true})
		for i in mini(level, 3):
			k.can(o + Vector3(0.42 + 0.08 * i, 0.3, -0.28), 0.045, 0.2, "stack", "amber", 5, 0.02)


static func _mortar(k: Kit, real: Array) -> void:
	k.can(Vector3.ZERO, 1.0, 0.1, "slab", "concrete", 12)
	k.can(Vector3(0, 0.1, 0), 0.62, 0.08, "piperust", "platefine", 12)
	# bags in a horseshoe, open to the front
	var ring := []
	for i in 8:
		var a := -2.2 + 4.4 * i / 7.0
		ring.append(Vector3(sin(a) * 1.5, 0, -cos(a) * 1.5))
	for i in 7:
		_bags(k, ring[i], ring[i + 1], 0.5 if i % 2 == 0 else 0.62)
	# shells standing ready, and their box
	k.box(Vector3(-1.2, 0, 1.2), Vector3(0.5, 0.34, 0.4), "hazbox", "dark", {"fits": true})
	for i in 3:
		k.can(Vector3(-1.34 + 0.14 * i, 0.3, 1.2), 0.05, 0.24, "stack", "amber", 5, 0.02)
	_crate(k, Vector3(1.25, 0, 1.15), 0.4, 0.3)
	k.can(Vector3(1.3, 0, 0.55), 0.035, 1.1, "stack", "", 5)
	k.amber(Vector3(1.3, 1.14, 0.55), 1.3)
	real.append([Vector3(1.2, 1.2, 0.8), Color(1.0, 0.6, 0.25), 1.2, 6.0])


## A round plate with a blue ring let into it and four posts that lean over it
static func _warp_pad(k: Kit, real: Array) -> void:
	k.can(Vector3.ZERO, 1.62, 0.16, "slab", "concrete", 12)
	k.can(Vector3(0, 0.16, 0), 1.36, 0.14, "stack", "platefine", 12, 1.3)
	k.can(Vector3(0, 0.3, 0), 1.08, 0.05, "blue", "blue", 12)
	k.can(Vector3(0, 0.3, 0), 0.86, 0.08, "steelflat", "plateroof", 12)
	k.can(Vector3(0, 0.38, 0), 0.34, 0.05, "neon", "blue", 8)
	for i in 4:
		var a := PI * 0.5 * i + PI * 0.25
		var d := Vector3(sin(a), 0, cos(a))
		var keep := k.at
		k.at = k.on(d * 1.36, a)
		k.box(Vector3.ZERO, Vector3(0.4, 0.5, 0.36), "bunker", "platefine", {"front": "hazard", "in": Vector2(0.04, 0.04)})
		k.at = keep
		k.bar(d * 1.36 + Vector3(0, 0.45, 0), d * 1.12 + Vector3(0, 1.5, 0), 0.1, "beam")
		k.can(d * 1.12 + Vector3(0, 1.46, 0), 0.11, 0.2, "blue", "blue", 6)
		k.halo(d * 1.12 + Vector3(0, 1.58, 0), 0.5, Color(BLUE, 0.85))
	k.pool(Vector3(0, 0.45, 0), Vector2(2.4, 2.4), Color(BLUE, 0.6))
	k.lamp(Vector3(0, 0.9, 0.3), BLUE, 1.2, 2.4)
	_crate(k, Vector3(-1.45, 0, 1.2), 0.36, 0.4)
	real.append([Vector3(0, 1.0, 0.4), Color(0.35, 0.65, 1.0), 1.4, 7.0])


## The part of the mortar that turns: its table, legs and barrel. Points along +x of the map until i_aim turns it
static func _mortar_tube(k: Kit) -> void:
	k.at = Transform3D(Basis(), Vector3(0, 0.18, 0))
	k.move = Kit.AIM
	k.pivot = Vector3.ZERO
	k.can(Vector3.ZERO, 0.5, 0.12, "tankband", "steelflat", 10)
	k.box(Vector3(-0.28, 0.12, 0), Vector3(0.4, 0.2, 0.5), "platefine", "plateroof", {"in": Vector2(0.03, 0.03)})
	var foot := Vector3(-0.3, 0.26, 0)
	var mouth := Vector3(0.62, 1.42, 0)
	k.pipe([foot, mouth], 0.17, "stack", 7)
	k.pipe([foot.lerp(mouth, 0.86), foot.lerp(mouth, 1.04)], 0.215, "piperust", 7)
	k.pipe([foot.lerp(mouth, 0.3), foot.lerp(mouth, 0.4)], 0.2, "beamrust", 7)
	for z: float in [-1.0, 1.0]:          # two legs
		k.bar(foot.lerp(mouth, 0.62), Vector3(0.5, 0.1, z * 0.42), 0.06, "beam")
	k.box(Vector3(0.05, 0.12, 0.3), Vector3(0.16, 0.3, 0.1), "controls", "steelflat", {"fits": true})
	k.move = Kit.STILL


## The severance package a beaten boss leaves (sim/box.gd): an iron strongbox on lion's feet, strapped, with a wax seal over its lock.
## Level 0 shut, level 1 open: the lid stands up behind it, the seal is broken and light comes out. Its six lamps are drawn by view/box.gd.
static func _package(k: Kit, level: int) -> void:
	var w := 1.8
	var d := 1.0
	var h := 0.72
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			k.box(Vector3(x * (w * 0.5 - 0.14), 0, z * (d * 0.5 - 0.12)), Vector3(0.26, 0.16, 0.22), "piperust", "piperust", {"in": Vector2(0.04, 0.04)})
	k.box(Vector3(0, 0.12, 0), Vector3(w, 0.1, d), "beamrust", "beamrust")
	k.box(Vector3(0, 0.22, 0), Vector3(w - 0.12, h - 0.14, d - 0.1), "ribdark", "dark")
	k.box(Vector3(0, 0.12 + h, 0), Vector3(w, 0.09, d), "steelflat", "dark" if level == 1 else "steelflat")
	for x: float in [-0.62, 0.62]:           # two straps with their buckles
		k.box(Vector3(x, 0.12, 0), Vector3(0.17, h + 0.1, d + 0.05), "piperust", "piperust")
		k.box(Vector3(x, 0.5, d * 0.5 + 0.03), Vector3(0.24, 0.16, 0.05), "orange", "orange")
	k.box(Vector3(0, 0.3, d * 0.5 - 0.02), Vector3(0.62, 0.44, 0.08), "steelflat", "steelflat")      # the lock plate
	var top := 0.12 + h + 0.09
	if level == 0:
		k.box(Vector3(0, top, 0), Vector3(w + 0.04, 0.14, d + 0.04), "ribdark", "platefine", {"in": Vector2(0.03, 0.03)})
		k.box(Vector3(0, top + 0.14, 0), Vector3(w - 0.1, 0.13, d - 0.12), "steelflat", "platefine", {"in": Vector2(0.12, 0.12)})
		for x: float in [-0.62, 0.62]:
			k.box(Vector3(x, top, 0), Vector3(0.19, 0.29, d - 0.02), "piperust", "piperust", {"in": Vector2(0.0, 0.12)})
		k.box(Vector3(0, top + 0.27, 0), Vector3(0.5, 0.05, 0.12), "piperust", "piperust")
		k.box(Vector3(0, 0.42, d * 0.5 + 0.05), Vector3(0.12, 0.52, 0.05), "red", "red")      # the ribbon and the seal
		k.box(Vector3(0, 0.44, d * 0.5 + 0.09), Vector3(0.3, 0.24, 0.07), "red", "red", {"in": Vector2(0.05, 0.02)})
		return
	k.box(Vector3(0, top - 0.06, 0.06), Vector3(w - 0.5, 0.07, d - 0.5), "winwarm", "winwarm", {"noshade": 1})      # what shines in it
	k.box(Vector3(0, top, -d * 0.5 - 0.04), Vector3(w + 0.04, 0.8, 0.14), "platefine", "steelflat", {"front": "ribdark"})
	k.box(Vector3(0, top + 0.12, -d * 0.5 + 0.05), Vector3(w - 0.3, 0.56, 0.03), "dark", "dark")
	for x: float in [-0.62, 0.62]:
		k.box(Vector3(x, top, -d * 0.5 + 0.0), Vector3(0.19, 0.84, 0.16), "piperust", "piperust")
	k.box(Vector3(-0.1, 0.4, d * 0.5 + 0.09), Vector3(0.13, 0.2, 0.06), "red", "red")
	k.box(Vector3(0.24, 0, d * 0.5 + 0.35), Vector3(0.18, 0.05, 0.14), "red", "red")
