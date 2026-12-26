extends RefCounted
## 6.3: the attacks that belong to one item, as you see them. combat/own.gd makes them happen; this only looks: how a fighter holds himself ("own" act), what flies
## (shots of kind "own", and the bullets of the newer guns), what lies or stands there (zones of kind "own"), what sticks to a creature (foe.own) and the host's "own" events.
## No two items share a look. Colours: nothing teal but the company's ribbon, violet only for what the Land gave (the Warden's edge, the Portal cannon), bright red only for warnings.

const Rules := preload("res://combat/own.gd")
const Held := preload("held.gd")
const Hero := preload("hero.gd")
const BONE := Color(0.93, 0.85, 0.70)
const PAPER := Color(0.94, 0.90, 0.80)
const WAX := Color(0.55, 0.03, 0.05)
const BLOOD := Color(0.50, 0.015, 0.035)
const BRASS := Color(0.95, 0.62, 0.24)
const GOLD := Color(1.0, 0.72, 0.26)
const FIRE := Color(0.95, 0.34, 0.05)
const EMBER := Color(1.0, 0.58, 0.18)
const ICE := Color(0.70, 0.86, 1.0)
const SILVER := Color(0.82, 0.87, 0.98)
const STEEL := Color(0.62, 0.62, 0.66)
const IRON := Color(0.30, 0.30, 0.34)
const VIOLET := Color(0.60, 0.25, 1.0)
const ACID := Color(0.85, 0.66, 0.10)
const POISON := Color(0.52, 0.55, 0.10)
const LIGHTNING := Color(1.0, 0.95, 0.80)
const SMOKE := Color(0.11, 0.11, 0.13, 0.28)
const SPIN := 0.3                      # seconds one whole turn takes
const HIGH := 1.05                    # how high most things fly

## item -> [its colour, the kind of spark it gathers (0 square 1 smoke 2 streak 3 star 4 paper 5 coin), how he moves in the light attack, how in the heavy one]
## Moves: over (from above), spin, cut1 cut2 cut3, rise, stab, cast (hand raised), throw, aim (one shot), hold (arm out as long as it lasts), whirl (round and round)
const LOOK := {
	"sabre": [SILVER, 2, "", "cut3"], "spear": [BONE, 0, "", "over"], "edge": [VIOLET, 3, "", "over"], "glaive": [Color(0.86, 0.72, 0.64), 2, "", "spin"],
	"scales": [GOLD, 5, "cast", "cast"], "contract": [WAX, 4, "throw", "cast"], "returner": [BONE, 2, "", "throw"], "cards": [PAPER, 4, "", "cast"], "writ": [BONE, 4, "", "cast"], "gavel": [BRASS, 0, "", "over"],
	"pistol": [EMBER, 2, "", "hold"], "ticker": [PAPER, 4, "", "hold"], "shotgun": [EMBER, 1, "", "aim"], "magnum": [GOLD, 5, "", "aim"],
	"ball": [GOLD, 3, "cast", "cast"], "ledger": [PAPER, 4, "cut1", "cast"], "daggers": [SILVER, 2, "", "cut2"], "bayonet": [EMBER, 2, "", "stab"], "knuckles": [GOLD, 5, "", "rise"], "bar": [GOLD, 5, "", "cast"],
	"launcher": [EMBER, 0, "", "aim"], "flamer": [FIRE, 0, "", "aim"], "cluster": [EMBER, 0, "", "aim"], "cannon": [VIOLET, 3, "", "aim"],
	"case": [EMBER, 1, "hold", "hold"], "skull": [FIRE, 0, "throw", "cast"], "pipe": [STEEL, 0, "", "cut3"], "hammer": [EMBER, 0, "", "over"], "ripper": [EMBER, 2, "stab", "stab"], "wrecker": [STEEL, 1, "", "whirl"],
	"wrench": [BRASS, 0, "", "cut1"], "breaker": [BONE, 0, "", "over"], "grinder": [EMBER, 2, "stab", "spin"], "cable": [LIGHTNING, 2, "", "cut2"],
	"magnet": [STEEL, 0, "cast", "cast"], "watch": [GOLD, 3, "cast", "cast"], "rivet": [EMBER, 0, "", "aim"], "arc": [LIGHTNING, 2, "", "aim"], "spiker": [IRON, 0, "", "over"], "tube": [EMBER, 1, "", "over"],
	"dart": [POISON, 0, "", "aim"], "flushot": [ACID, 0, "", "aim"], "sprayer": [BONE, 1, "", "aim"], "needle": [BONE, 2, "", "aim"],
	"vials": [ACID, 0, "throw", "throw"], "heart": [BLOOD, 0, "cast", "cast"], "drip": [BONE, 3, "", "over"], "bonesaw": [BLOOD, 0, "", "cut3"], "crutch": [BONE, 1, "", "rise"], "paddles": [LIGHTNING, 2, "", "stab"],
	"wand": [ICE, 3, "", "cast"], "shard": [ICE, 3, "", "cast"], "storm": [LIGHTNING, 2, "", "over"], "icicle": [ICE, 3, "", "hold"],
	"globe": [ICE, 3, "cast", "cast"], "stormorb": [LIGHTNING, 2, "cast", "cast"], "cane": [ICE, 3, "", "over"], "fan": [SILVER, 2, "", "cut3"], "mace": [ICE, 3, "", "over"], "scythe": [SILVER, 1, "", "cut2"]}
## item/what -> [sound, pitch]: what is heard when the attack comes. "" says nothing here, something later does
const HEARD := {
	"sabre/heavy": ["thrust", 1.25], "spear/heavy": ["slam", 1.1], "edge/heavy": ["void", 1.5], "glaive/heavy": ["wind", 1.25],
	"scales/light": ["bell", 0.8], "scales/heavy": ["bell", 0.5], "contract/light": ["paper", 0.9], "contract/heavy": ["chain_slam", 1.4], "returner/heavy": ["wind", 1.7], "cards/heavy": ["paper", 1.25], "writ/heavy": ["paper", 0.7],
	"shotgun/heavy": ["gun_shotgun", 0.75], "magnum/heavy": ["gun_cannon", 1.3], "ball/light": ["bell", 1.6], "ball/heavy": ["bell", 0.65], "ledger/light": ["paper", 1.1], "ledger/heavy": ["paper", 0.6],
	"daggers/heavy": ["thrust", 1.5], "bayonet/heavy": ["thrust", 0.8], "knuckles/heavy": ["coins", 0.8], "bar/heavy": ["coins", 0.6],
	"launcher/heavy": ["shell_fire", 1.3], "flamer/heavy": ["flame", 0.7], "cluster/heavy": ["shell_fire", 1.6], "cannon/heavy": ["void", 1.2], "case/light": ["chainwhip", 0.7], "case/heavy": ["void", 0.7],
	"skull/light": ["flame", 1.4], "skull/heavy": ["flame", 0.55], "pipe/heavy": ["heavy", 0.9], "hammer/heavy": ["flame", 0.8], "ripper/heavy": ["saw", 0.7],
	"wrench/heavy": ["clang", 0.8], "breaker/heavy": ["slam", 0.8], "grinder/heavy": ["saw", 1.4], "cable/heavy": ["chainwhip", 0.8], "magnet/light": ["clang", 1.3], "magnet/heavy": ["truck", 1.6],
	"watch/light": ["clock", 1.2], "watch/heavy": ["clock", 0.8], "rivet/heavy": ["zap", 0.9], "arc/heavy": ["thunder", 1.5], "spiker/heavy": ["spikes", 1.2], "tube/heavy": ["block", 0.8],
	"dart/heavy": ["flask", 0.7], "flushot/heavy": ["spray", 1.5], "sprayer/heavy": ["spray", 0.6], "needle/heavy": ["thrust", 1.8], "vials/light": ["roll", 1.4], "vials/heavy": ["roll", 1.0],
	"drip/heavy": ["slam", 1.4], "bonesaw/heavy": ["splat", 0.8], "crutch/heavy": ["roll", 0.8], "paddles/heavy": ["thunder", 1.2],
	"wand/heavy": ["frost", 1.2], "shard/heavy": ["glass", 0.8], "storm/heavy": ["thunder", 0.8], "icicle/heavy": ["frost", 0.7], "globe/light": ["wind", 0.9], "globe/heavy": ["glass", 1.3], "stormorb/heavy": ["thunder", 1.0],
	"cane/heavy": ["frost", 0.9], "fan/heavy": ["wind", 0.6], "mace/heavy": ["glass", 0.6], "scythe/heavy": ["wind", 0.8]}

var _view: Node3D
var _rng := RandomNumberGenerator.new()
var _soon: Array[Dictionary] = []      # {"t","do"}: something that shows a moment later
var _flying: Array[Dictionary] = []    # thrown in a bow: {"from","to","t","life","high","what","c"}
var _tugs: Array[Dictionary] = []      # a rope or a chain between two places for a moment: {"a","fid","pid","t","life","kind","c"}
var _props: Array[MeshInstance3D] = []
var _props_n := 0
var _away := {}                        # "pid/item": thrown out of the hand, seen this frame
var _shapes := {}
var _mats := {}
var _clock := 0.0
var _named := {}                       # item -> when the name of its signature ability was last shown


func _init(view: Node3D) -> void:
	_view = view


## A new game, or the other side of the portal
func clear(nodes := false) -> void:
	_soon.clear()
	_flying.clear()
	_tugs.clear()
	_away.clear()
	if nodes:                             # they go with the old land
		_props.clear()
	for p: MeshInstance3D in _props:
		p.visible = false
	_props_n = 0


# ---- small tools ----

static func v3(p: Vector2, h := HIGH) -> Vector3:
	return Vector3(p.x, h, p.y + 0.1)


static func col(id: String) -> Color:
	return LOOK[id][0] if LOOK.has(id) else BONE


func _r(a := -1.0, b := 1.0) -> float:
	return _rng.randf_range(a, b)


func _later(t: float, what: Callable) -> void:
	_soon.append({"t": t, "do": what})


func _shake(at: Vector2, k: float, far := 14.0) -> void:
	_view.shake(k * clampf(1.0 - at.distance_to(_view.me_at) / far, 0.0, 1.0))


## Something solid for this frame. y is metres above the ground; the land's height and the stretch of the picture are added here
func _put(mesh: Mesh, mat: Material, at: Vector3, basis: Basis) -> void:
	if _props_n == _props.size():
		var n := MeshInstance3D.new()
		n.extra_cull_margin = 14.0
		_view._root.add_child(n)
		_props.append(n)
	var p := _props[_props_n]
	if not is_instance_valid(p):
		return
	_props_n += 1
	p.mesh = mesh
	p.material_override = mat
	p.visible = true
	p.transform = Transform3D(Basis.from_scale(Vector3(1, _view._stretch, 1)) * basis, Vector3(at.x, _view.ground_y(Vector2(at.x, at.z)) + at.y * _view._stretch, at.z))


## The item itself out in the world: along = where its point goes, up = the side that is up, its grip at `at`. middle: `at` is its middle instead
func item(id: String, pid: int, at: Vector3, along: Vector3, up: Vector3, k := 1.0, middle := false) -> void:
	var it: Dictionary = Held.item(id)
	var art: Dictionary = Art.info("held_" + id)
	var m: float = float(it.m) * k
	along = along.normalized()
	up = (up - along * up.dot(along)).normalized()
	var b := Basis(along * m, up * m * art.h / art.w, along.cross(up) * m)
	if _props_n == _props.size():
		var n := MeshInstance3D.new()
		n.extra_cull_margin = 14.0
		_view._root.add_child(n)
		_props.append(n)
	var p := _props[_props_n]
	if not is_instance_valid(p):
		return
	_props_n += 1
	var v: RefCounted = _view.fighters.get(pid)
	p.mesh = Held.solid(id)
	p.material_override = _view._mat("solid_%s_%d" % [id, v.look if v else 0])      # this shader adds the land and the stretch by itself
	p.visible = true
	p.transform = Transform3D(b, at - b * Vector3(0.0 if middle else float(it.x) - 0.5, 0.5 if middle else 1.0 - float(it.y), 0))
	p.set_instance_shader_parameter("i_foot", Vector2(at.x - p.position.x, at.z - p.position.z))


func _shape(id: String) -> Mesh:
	if not _shapes.has(id):
		match id:
			"cone", "spike":
				var c := CylinderMesh.new()
				c.top_radius = 0.0
				c.bottom_radius = 0.5
				c.height = 1.0
				c.radial_segments = 5 if id == "cone" else 4
				c.rings = 1
				_shapes[id] = c
			"ball":
				var c := SphereMesh.new()
				c.radius = 0.5
				c.height = 1.0
				c.radial_segments = 12
				c.rings = 7
				_shapes[id] = c
			"disc":
				var c := CylinderMesh.new()
				c.top_radius = 0.5
				c.bottom_radius = 0.5
				c.height = 0.08
				c.radial_segments = 14
				_shapes[id] = c
			"box":
				_shapes[id] = BoxMesh.new()
	return _shapes[id]


func _stuff(id: String) -> Material:
	if not _mats.has(id):
		var m := StandardMaterial3D.new()
		m.metallic = 0.75
		m.roughness = 0.45
		match id:
			"ice":
				m.albedo_color = Color(0.42, 0.49, 0.56)
				m.metallic = 0.3
				m.emission_enabled = true
				m.emission = Color(0.10, 0.15, 0.21)
			"iron":
				m.albedo_color = Color(0.13, 0.13, 0.15)
			"steel":
				m.albedo_color = Color(0.42, 0.42, 0.46)
			"gold":
				m.albedo_color = Color(0.86, 0.58, 0.18)
				m.emission_enabled = true
				m.emission = Color(0.16, 0.08, 0.01)
			"void":
				m.albedo_color = Color(0.03, 0.01, 0.06)
				m.metallic = 0.1
				m.emission_enabled = true
				m.emission = Color(0.07, 0.01, 0.16)
		_mats[id] = m
	return _mats[id]


## A spike or a crystal: root, tip, how thick
func _spike(mat: String, root: Vector3, tip: Vector3, wide: float, shape := "cone") -> void:
	var way := tip - root
	var long := maxf(way.length(), 0.01)
	var y := way / long
	var x := y.cross(Vector3(0.3, 0.1, 1.0)).normalized()
	_put(_shape(shape), _stuff(mat), (root + tip) * 0.5, Basis(x * wide, y * long, x.cross(y) * wide))


func _ball(mat: String, at: Vector3, wide: float) -> void:
	_put(_shape("ball"), _stuff(mat), at, Basis.from_scale(Vector3.ONE * wide))


## Lightning from a to b this frame, new every time
func _jag(a: Vector3, b: Vector3, w: float, c: Color, wild := 0.35) -> void:
	var n := clampi(int(a.distance_to(b) / 0.8), 2, 9)
	var was := a
	for i in range(1, n + 1):
		var p := a.lerp(b, float(i) / n)
		if i < n:
			p += Vector3(_r(), _r(), _r()) * wild
		_view.fx.line(13, was, p, w * 2.2, Color(c, 0.35), 0.1)
		_view.fx.line(10, was, p, w, c, 1.0)
		was = p


## Lightning that stays for a moment
func _strike(a: Vector3, b: Vector3, w: float, life: float, c: Color, wild := 0.5) -> void:
	var n := clampi(int(a.distance_to(b) / 1.1), 3, 9)
	var was := a
	for i in range(1, n + 1):
		var p := a.lerp(b, float(i) / n)
		if i < n:
			p += Vector3(_r() * wild, _r() * 0.2, _r() * wild * 0.4)
		_view.fx.cut(13, was, p, w, life, c)
		if i < n and _rng.randf() < 0.4:
			_view.fx.cut(13, p, p + Vector3(_r() * 1.2, -_r(0.3, 1.0), 0), w * 0.4, life * 0.7, c)
		was = p


## A shell of ice going off: the mage's blasts burst in splinters, not in fire
func shatter(at: Vector2, r: float, near: float) -> void:
	var fx: Node3D = _view.fx
	fx.ring(at, r + 0.8, 0.4, ICE.darkened(0.25))
	_crack(at, r, ICE.darkened(0.5), 1.6)
	fx.spark(v3(at, 0.9), Vector3.ZERO, 0.18, r * 1.5, ICE, 3)
	for i in 12:
		var a := Vector2.from_angle(TAU * i / 12.0 + _r() * 0.25)
		fx.cut(18, v3(at + a * 0.3, 0.1), v3(at + a * r * _r(0.55, 0.95), _r(0.7, 1.7)), 0.34, 0.4, ICE)
		fx.spark(v3(at + a * 0.5, 0.5), Vector3(a.x * _r(4, 9), _r(3, 7), a.y * _r(4, 9)), 0.8, _r(0.1, 0.22), ICE, 0, 13.0)
	fx.dust(at, int(4 + r * 2), 1.0 + r * 0.4)
	_view.flash(at, 1.6, ICE, 6.0 + r, r * 2.2 + 5.0, 0.4)
	_view.shake(minf(1.0, 0.25 + r * 0.16) * near)
	_view.hitstop(0.04 * near)


## A lick of flame: soft, not a spark
func _fire(at: Vector3, vel: Vector3, life: float, size: float) -> void:
	_view.fx.spark(at, vel, life, size * 1.25, Color(0.62, 0.05 + 0.12 * _rng.randf(), 0.008, 0.5), 1, -2.0, 1.0)
	if _rng.randf() < 0.35:
		_view.fx.spark(at, vel * 1.3, life, 0.07, EMBER, 0, -1.0)


func _paper(at: Vector3, w: float, h: float, tilt := 0.0, seal := 0.0, seed_n := 0.0, c := PAPER) -> void:
	var x := Vector3(cos(tilt), sin(tilt), 0) * w * 0.5
	_view.fx.line(17, at - x, at + x, h, c, seal, seed_n)


## Pages, coins or shards that fly off
func _shed(at: Vector2, h: float, n: int, kind: int, c: Color, speed := 4.0, size := 0.3, dir := Vector2.ZERO, gravity := 5.0) -> void:
	_view.fx.burst(at, h, n, speed, 0.9, size, c, kind, gravity, dir)


func _crack(at: Vector2, r: float, c: Color, life := 1.2) -> void:
	_view.fx.play(at, r + 0.4, _rng.randf() * TAU, 0.06, life, {"shape": 16, "r": r, "col": c})


## A sweep over the ground, as a blow leaves it
func _sweep(at: Vector2, dir: float, r: float, half: float, c: Color, life := 0.16, style := 0, soft := 0.35) -> void:
	_view.fx.play(at, r + 0.3, dir, 1.15, life, {"shape": 6, "r": r, "half_a": half, "col": c, "style": style, "soft": soft}, 0.1)


func _top(fid: int) -> float:
	var f: RefCounted = _view.foes.get(fid)
	return f.top if f else 1.8


func _foe(e: Dictionary, at: Vector2) -> Vector2:
	var f: RefCounted = _view.foes.get(int(e.get("fid", 0)))
	return f.at if f else at


## Thrown from one place to another: "vial", "bomb", "bar"
func _throw(from: Vector2, to: Vector2, life: float, high: float, what: String, c: Color) -> void:
	_flying.append({"from": from, "to": to, "t": 0.0, "life": maxf(life, 0.05), "high": high, "what": what, "c": c, "spin": _r(6.0, 14.0)})


# ---- the fighter ----

## His act is "own" now. v: his FighterView, net: what is known of him
func begin(v: RefCounted, net: Dictionary) -> void:
	v.own = String(net.get("own", ""))
	v.own_what = String(net.get("own_what", ""))
	if v.own_what == "heavy" and LOOK.has(v.own):
		var c := col(v.own)
		Audio.cue("charge", v.at, 1.25 if Rules.is_gun(v.own) else 1.0)
		_view.fx.ring(v.at, 1.5, 0.25, Color(c, 0.5))


## How he moves: see LOOK
func move(v: RefCounted) -> String:
	return LOOK.get(v.own, ["", 0, "cut1", "over"])[2 if v.own_what == "light" else 3]


func _times(v: RefCounted) -> Dictionary:
	var d: Dictionary = Rules.timing(v.own, v.own_what)
	return d if not d.is_empty() else {"w": 0.3, "end": 0.7}


## [the drawn move, its picture, whether the blade cuts]
func clip(v: RefCounted, t := -1.0) -> Array:
	var d := _times(v)
	var w: float = d.w
	t = t if t >= 0.0 else v.t
	var past: float = t - w
	var s := {"w": w, "a": 0.16, "end": float(d.end) + float(d.get("dash_t", 0.0))}
	match move(v):
		"over": return Hero.blow("heavy", t, s)
		"cut1": return Hero.blow("swing1", t, s)
		"cut2": return Hero.blow("swing2", t, s)
		"cut3": return Hero.blow("swing3", t, s)
		"rise": return Hero.blow("rise", t, s)
		"spin":                               # his whole body goes round with the arm out: turn()
			return Hero.blow("spin", t, s) if past < 0.0 or past > SPIN else ["s2", 5.0, true]
		"whirl":
			return Hero.blow("spin", t, s) if past < 0.0 else ["s2", 5.0, past < float(d.get("hold", SPIN))]
		"stab": return Hero.blow("thrust", t, s)
		"cast":
			return ["cast", lerpf(5.0, 11.0, clampf(t / w, 0, 1)) if past < 0.0 else lerpf(11.0, 21.0, clampf(past / maxf(0.1, float(d.end) - w), 0, 1)), false]
		"throw":
			return ["cast", lerpf(6.0, 13.0, clampf(t / w, 0, 1)) if past < 0.0 else lerpf(13.0, 22.0, clampf(past / 0.22, 0, 1)), false]
		"aim":
			if past > 0.0:
				return ["shotbig", past * Hero.KEYED, false]
	return ["s2", 5.0, false]


## Where his body faces in a turn, as map angle. INF: as always
func turn(v: RefCounted) -> float:
	var past: float = v.t - float(_times(v).w)
	match move(v):
		"spin":
			if past >= 0.0 and past <= SPIN:
				return v.dir + TAU * past / SPIN
		"whirl":
			if past >= 0.0 and past < float(_times(v).get("hold", SPIN)):
				return v.dir + past * 17.0
	return INF


## Is the item in his hand pointed where he aims? Magic items only follow the hand
func points(v: RefCounted) -> bool:
	return move(v) in ["aim", "hold", "stab"]


## The item flies, so the hand is empty
func thrown(v: RefCounted, id: String) -> bool:
	return _away.has("%d/%s" % [v.pid, id])


## Every frame of an attack. Gives back how far his body leans out
func fighter(v: RefCounted, delta: float) -> Vector2:
	var fx: Node3D = _view.fx
	var id: String = v.own
	if not LOOK.has(id):
		return Vector2.ZERO
	var d := _times(v)
	var c := col(id)
	var look := Vector2.from_angle(v.dir)
	var how := move(v)
	var heavy: bool = v.own_what == "heavy"
	if points(v):
		v.arm = v.dir
	var tip: Vector3 = v.hold.transform * Vector3(0.45, 0.5, 0) if v.hold else v3(v.at)
	if v.t < d.w:                          # it gathers what it is made of
		var k := clampf(v.t / float(d.w), 0, 1)
		if heavy:
			v.charge = k
			fx.decal(v.at, Vector2.ONE * (1.6 + 1.6 * k), Color(c, 0.4 * k), 1)
			if _rng.randf() < delta * 40.0:
				var from := tip + Vector3(_r(), _r(-0.6, 0.9), _r() * 0.4) * 0.9
				var kind: int = LOOK[id][1]
				fx.spark(from, (tip - from) * 3.5, 0.28, [0.09, 0.4, 0.05, 0.2, 0.26, 0.2][kind], Color(c, 0.35) if kind == 1 else (PAPER if kind == 4 else c), kind)
		return -look * (0.14 if heavy else 0.06) * k
	var past: float = v.t - float(d.w)
	if not v.slashed:
		v.slashed = true
		if how in ["aim"]:
			v.kick = 1.0
		_comes(v, id, heavy, look, c)
	_goes_on(v, id, heavy, past, d, look, tip, delta)
	if how in ["hold", "whirl"]:
		return -look * 0.12 if how == "hold" else Vector2.ZERO
	return look * (0.7 if how == "stab" else (-0.16 if how == "aim" else 0.24)) * maxf(0.0, 1.0 - past * 4.0)


## The moment it comes, on the fighter himself
func _comes(v: RefCounted, id: String, heavy: bool, look: Vector2, c: Color) -> void:
	var fx: Node3D = _view.fx
	var said: Array = HEARD.get(id + ("/heavy" if heavy else "/light"), [])
	if not said.is_empty():
		Audio.cue(said[0], v.at, said[1])
	var how := move(v)
	if heavy and how in ["over", "cut1", "cut2", "cut3", "rise", "spin", "stab"]:
		Audio.cue("heavy", v.at)
		fx.dust(v.at + look, 5, 1.2)
		var r: float = float(Defs.WEAPONS.get(id, {}).get("reach", 2.2)) + 0.4
		match how:
			"cut1", "cut2", "cut3": _sweep(v.at, v.dir, r, 1.3, c, 0.16, 2)
			"rise": _sweep(v.at, v.dir, r, 0.9, c, 0.18, 1)
			"spin": _sweep(v.at, v.dir, r, PI, c, 0.3, 3)


## As long as it lasts: what stays at the hand while the key is down or the way goes on
func _goes_on(v: RefCounted, id: String, heavy: bool, past: float, d: Dictionary, look: Vector2, tip: Vector3, delta: float) -> void:
	var fx: Node3D = _view.fx
	v.trail -= delta
	var now_: bool = v.trail <= 0.0
	match id + ("/heavy" if heavy else "/light"):
		"pistol/heavy":                       # fanned from the hip: six flashes and their smoke
			if past < 0.24 and now_:
				v.trail = 0.035
				v.kick = 0.7
				fx.spark(tip, Vector3.ZERO, 0.05, 1.5, EMBER, 3)
				fx.spark(tip, Vector3(look.x * 1.5, 0.8, look.y * 1.5), 0.8, 0.6, SMOKE, 1, -0.4, 2.0)
				fx.spark(v3(v.at, 1.1), Vector3(_r(), 3.0, 0.5), 0.8, 0.12, GOLD, 0, 11.0)
				Audio.cue("gun_pistol", v.at, _r(1.0, 1.25))
				if v.pid == _view.me:
					_view.shake(0.16)
		"ticker/heavy":                       # tape and brass, on and on
			if v.t < float(d.w) + float(d.hold) and past < float(d.hold):
				v.kick = 0.35
				if now_:
					v.trail = 0.07
					fx.spark(tip, Vector3.ZERO, 0.04, _r(0.9, 1.4), EMBER, 3)
					fx.spark(v3(v.at, 1.15), Vector3(-look.x * 2.0 + _r(), 3.2, 0.6), 0.7, 0.1, GOLD, 0, 11.0)
					fx.spark(v3(v.at, 1.0), Vector3(-look.x * 1.4 + _r(), 1.6, _r()), 1.1, 0.26, PAPER, 4, 3.0, 1.0)
					Audio.cue("gun_pistol", v.at, 1.5)
		"wrecker/heavy":                      # the ball goes round and drags the air along
			if past < float(d.hold):
				if now_:
					v.trail = 0.17
					fx.play(v.at, 3.9, fx.now * 18.0, 1.0, 0.2, {"shape": 6, "r": 3.5, "half_a": 2.2, "col": STEEL, "style": 2, "soft": 0.3}, 0.06)
					fx.dust(v.at + Vector2.from_angle(_r(-PI, PI)) * 2.8, 2, 1.1)
					Audio.cue("wind", v.at, 0.7)
		"ripper/heavy", "ripper/light":
			if past < float(d.get("dash_t", 0.0)) + 0.15 or not heavy:
				v.arm = v.dir + _r() * 0.05
				if now_:
					v.trail = 0.05
					fx.burst(v.at + look * 1.7, 0.9, 3, 7.0, 0.3, 0.1, EMBER, 2, 12.0, look.orthogonal() * (1.0 if _rng.randf() < 0.5 else -1.0))
					fx.spark(v3(v.at + look * 1.6, 0.9), Vector3(look.x * 3.0 + _r() * 2.0, 2.0, look.y * 3.0), 0.5, 0.11, BLOOD, 0, 9.0)
					Audio.cue("saw", v.at)
				if heavy:
					fx.decal(v.at - look * 0.4, Vector2(1.4, 1.0), Color(FIRE, 0.5), 1)
		"grinder/light":                      # a stone against the world: one long spray to the side
			v.arm = v.dir + _r() * 0.03
			if now_:
				v.trail = 0.04
				var side := look.orthogonal() * 0.5 - look * 0.6
				for i in 3:
					fx.spark(v3(v.at + look * 1.9, 0.8), Vector3(side.x * 7.0 + _r(), 2.6 + _r(), side.y * 7.0 + _r()), 0.45, 0.12, GOLD if i else EMBER, 2, 13.0)
				fx.glow(2, v3(v.at + look * 1.9, 0.8), 0.9, 0.9, FIRE)
				Audio.cue("saw", v.at, 1.35)
		"bayonet/heavy", "sabre/heavy", "scythe/heavy":
			if past < float(d.dash_t):
				fx.spark(v3(v.at, _r(0.3, 1.7)), Vector3(-look.x * 3.0, 0, -look.y * 3.0), 0.22, 0.06, col(id), 2)
				if now_:
					v.trail = 0.05
					if id == "scythe":
						fx.spark(v3(v.at, 0.6), Vector3(0, 0.4, 0), 0.7, 1.0, Color(SILVER, 0.2), 1)
		"icicle/heavy":                       # it grows in the cold in front of the barrel
			if past < float(d.hold) + 0.05:
				var k := clampf(past / 1.5, 0.0, 1.0)
				var g := Vector3(look.x, 0, look.y)
				_spike("ice", tip - g * 0.2, tip + g * (0.5 + 1.6 * k), 0.22 + 0.5 * k)
				fx.glow(2, tip + g * 0.4, 0.8 + k, 0.8 + k, Color(ICE, 0.35))
				if _rng.randf() < delta * 30.0:
					var from := tip + Vector3(_r(), _r(), _r()) * 1.1
					fx.spark(from, (tip - from) * 3.0, 0.3, 0.12, ICE, 3)
				if k >= 1.0 and now_:
					v.trail = 0.3
					fx.ring(v.at, 1.6, 0.25, ICE)
					Audio.cue("glass", v.at, 1.8)
		"hammer/heavy":                       # the furnace in its head burns while he is in the air
			if past < float(d.dash_t) + 0.1:
				fx.spark(tip, Vector3(_r(), 1.0, _r()), 0.5, 0.2, FIRE, 0, -1.0)
				fx.glow(2, tip, 1.4, 1.4, FIRE)
		"crutch/heavy":                       # over the crutch, and down on both feet
			if past >= float(d.dash_t) and v.cuts == 0:
				v.cuts = 1
				fx.ring(v.at, 2.6, 0.28, BONE)
				_crack(v.at, 1.7, BONE.darkened(0.5))
				fx.dust(v.at, 14, 1.5)
				Audio.cue("slam", v.at, 1.15)
				_shake(v.at, 0.4)
			elif past < float(d.dash_t):
				v.high = sin(past / float(d.dash_t) * PI) * 1.0
		"paddles/heavy":
			if past < 0.12:
				_jag(tip + Vector3(-0.35, 0.1, 0), tip + Vector3(0.45, 0, 0), 0.14, LIGHTNING, 0.25)
		"heart/heavy":
			if past < 0.3:
				fx.glow(2, tip, 1.6 * (1.0 - past * 2.0), 1.6 * (1.0 - past * 2.0), Color(0.8, 0.05, 0.08))


# ---- the host's events ----

## A signature ability came (combat/signature.gd): a ring in the item's colour with its sparks, a line from where it came. Its name now and then, over your own
func _signature(id: String, at: Vector2, r: float, e: Dictionary, mine: bool, fid: int) -> void:
	var fx: Node3D = _view.fx
	var c := col(id)
	var kind := int(LOOK[id][1]) if LOOK.has(id) else 0
	if e.get("from") is Vector2:
		fx.cut(12, v3(e.from), v3(at), 0.26, 0.22, c)
	if r >= 1.5:
		fx.ring(at, r * 1.15, 0.32, c)
		fx.ring(at, r * 0.6, 0.2, Color.WHITE.lerp(c, 0.5))
		_view.flash(at, 0.9, c, 3.0, 6.0, 0.16)
	fx.burst(at, maxf(0.5, _top(fid) * 0.5), clampi(int(5 + r * 4.0), 6, 20), 3.0 + r, 0.4, 0.12, c, kind, 3.0)
	if mine and fx.now - float(_named.get(id, -99.0)) > 6.0:
		_named[id] = fx.now
		_view.overlay.number(at, _top(fid) + 0.9, String(Gear.Signature.ALL[id].title).to_upper(), c.lightened(0.25), 18, 1.0)


func event(e: Dictionary, at: Vector2, near: float) -> void:
	var fx: Node3D = _view.fx
	var id := String(e.get("id", ""))
	if e.get("what", "") == "sig":
		_signature(id, at, float(e.get("r", 1.4)), e, int(e.get("cid", 0)) == _view.me, int(e.get("fid", 0)))
		return
	if not LOOK.has(id):
		return
	var pid := int(e.get("cid", 0))
	var mine: bool = pid == _view.me
	var dir := float(e.get("dir", 0.0))
	var d := Vector2.from_angle(dir)
	var to: Vector2 = e.to if e.get("to") is Vector2 else at + d * 3.0
	var fid := int(e.get("fid", 0))
	var n := float(e.get("n", 0.0))
	var r := float(e.get("r", 2.5))
	var c := col(id)
	var h := _top(fid) * 0.6
	match id + "/" + String(e.get("what", "")):
		# ---- the Lawyer
		"sabre/heavy":                        # one clean line, and everything on it opens a moment later
			var end := at + d * 5.2
			fx.cut(12, v3(at - d * 0.3), v3(end), 0.75, 0.3, SILVER)
			fx.cut(12, v3(at, 1.12), v3(end, 1.12), 0.22, 0.45, Color.WHITE)
			for i in 5:
				_later(0.08 + i * 0.03, func() -> void:
					var p := at + d * (0.9 + i * 1.0)
					var s := d.orthogonal() * (0.9 if i % 2 else -0.9)
					fx.cut(12, v3(p - s, 0.6), v3(p + s, 1.6), 0.2, 0.2, SILVER))
			fx.dust(at, 6, 1.2)
			_view.flash(at + d * 2.5, 1.2, SILVER, 3.5, 8.0, 0.18)
			_shake(at, 0.25)
		"spear/heavy":
			var p := at + d * 1.2
			fx.ring(p, 5.0, 0.5, GOLD)
			fx.ring(p, 2.4, 0.25, BONE)
			_crack(p, 2.0, BRASS.darkened(0.4))
			fx.dust(p, 12, 1.6)
			_view.flash(p, 2.0, GOLD, 4.0, 10.0, 0.4)
			Audio.cue("raid", p, 1.7)
			_shake(p, 0.5)
		"edge/heavy":                         # the air is torn open from here to there
			for i in 4:
				var a := at + d * (0.5 + i * 1.4)
				fx.cut(13, v3(a, 0.7 + 0.5 * (i % 2)), v3(a + d * 1.7, 1.2 - 0.5 * (i % 2)), 1.1, 0.35, VIOLET, i * 0.03)
			fx.burst(at + d * 3.0, 1.0, 16, 5.0, 0.6, 0.12, VIOLET, 0, -2.0, d)
			_view.flash(at + d * 3.0, 1.4, VIOLET, 5.0, 10.0, 0.3)
			_shake(at, 0.4)
		"edge/cut":                           # the old wound opens again
			var s := d.orthogonal()
			fx.cut(12, v3(at - s * 1.5, 0.5), v3(at + s * 1.5, 1.7), 0.55, 0.22, VIOLET)
			fx.burst(at, 1.1, 8, 5.0, 0.4, 0.1, VIOLET, 2)
			Audio.cue("thrust", at, 0.7)
		"glaive/heavy":
			fx.dust(at + d, 6, 1.2)
		"glaive/turn", "returner/turn", "wrecker/turn":
			fx.spark(v3(at), Vector3.ZERO, 0.1, 1.3, c, 3)
			fx.burst(at, HIGH, 6, 5.0, 0.25, 0.09, c, 2)
			Audio.cue("swing", at, 1.4)
		"scales/weigh":                       # a balance above it. The heavier the debt, the deeper that side goes
			var deep := clampf(n / 50.0, 0.1, 1.0)
			var mid := v3(_foe(e, at), _top(fid) + 0.9)
			for i in 14:
				_later(i / 30.0, func() -> void: _balance(mid, lerpf(-0.5, 0.5, minf(1.0, i / 7.0)) * deep, 1.0 - i / 14.0))
			_later(0.12, func() -> void:
				fx.cut(12, mid + Vector3(0.5, -0.4, 0), Vector3(mid.x, 0.2, mid.z), 0.3 + 0.5 * deep, 0.2, GOLD)
				_shed(at, _top(fid), 4 + int(n / 5.0), 5, GOLD, 4.0, 0.22, Vector2.ZERO, 11.0))
			_view.flash(at, 1.6, GOLD, 2.0 + 3.0 * deep, 7.0, 0.3)
			if mine and n > 1.0:
				_view.overlay.number(at, _top(fid) + 1.2, "DEBT", GOLD, 18, 0.8)
		"scales/heavy":
			fx.ring(at, 14.0, 0.5, Color(GOLD, 0.35))
		"scales/knees":                       # pressed down by a weight
			at = _foe(e, at)
			for x: float in [-0.5, 0.5]:
				fx.cut(11, v3(at + Vector2(x, 0), 5.0), v3(at + Vector2(x, 0), 0.4), 0.7, 0.25, GOLD)
			fx.ring(at, 2.0, 0.3, GOLD)
			_crack(at, 1.5, BRASS.darkened(0.4))
			fx.dust(at, 8, 1.2)
			_shed(at, 1.5, 6, 5, GOLD, 4.0, 0.22, Vector2.ZERO, 11.0)
			Audio.cue("slam", at, 0.8)
			_shake(at, 0.3)
		"contract/tie":
			fx.cut(15, v3(at, 1.2), v3(to, 1.2), 0.5, 0.3, WAX)
			for p: Vector2 in [at, to]:
				_shed(p, 1.4, 4, 4, PAPER, 3.0, 0.3)
				fx.spark(v3(p, 1.2), Vector3.ZERO, 0.25, 0.7, WAX, 3)
			Audio.cue("clang", at, 0.8)
		"contract/yank":
			fx.ring(at, 2.6, 0.3, BRASS)
			fx.dust(at, 12, 1.5)
			_shed(at, 1.2, 16, 4, PAPER, 6.0, 0.34)
			_view.flash(at, 1.3, EMBER, 4.0, 8.0, 0.25)
			Audio.cue("slam", at)
			_shake(at, 0.5)
		"cards/back":                         # every one of them pulls itself out and flies home, edge first
			for i in mini(12, int(n)):
				var p := at + Vector2(_r(), _r() * 0.6) * 0.7
				var over := Vector3(0, _r(-0.3, 0.8), 0)
				fx.cut(12, v3(p, 1.2) + over, v3(to, 1.2) + over * 0.3, 0.24, 0.3, PAPER, i * 0.025)
				fx.spark(v3(p, 1.2) + over, Vector3(to.x - p.x, 0.0, to.y - p.y) * 3.0, 0.32, 0.36, PAPER, 4)
			fx.burst(at, 1.1, 6 + int(n), 5.0, 0.5, 0.1, BLOOD, 0, 11.0)
			Audio.cue("splat", at, 1.3)
		"writ/pin":                           # nailed to the spot, and served
			fx.ring(at, 1.3, 0.2, BONE)
			_shed(at, 1.6, 3, 4, PAPER, 2.5, 0.3)
			fx.dust(at, 4, 0.9)
			Audio.cue("nail", at)
		"writ/rip":
			_tugs.append({"a": to, "fid": fid, "pid": pid, "at": at, "t": 0.0, "life": 0.28, "kind": 15, "c": WAX})
			fx.burst(at, 1.2, 14, 7.0, 0.5, 0.12, BLOOD, 0, 10.0, (to - at).normalized())
			_shed(at, 1.5, 8, 4, PAPER, 5.0, 0.3)
			Audio.cue("splat", at)
			_shake(at, 0.3)
		"gavel/knock":                        # order! Each knock is wider and lower
			fx.ring(at, r, 0.28, BRASS)
			_crack(at, r * 0.9, BRASS.darkened(0.35))
			_flying.append({"from": at, "to": at, "t": 0.0, "life": 0.24, "high": 0.0, "what": "gavel", "c": c, "spin": 2.2 + 0.7 * n, "pid": pid})
			fx.spark(v3(at, 0.6), Vector3.ZERO, 0.13, 1.6 + n * 0.7, GOLD, 3)
			fx.dust(at, 6 + int(n) * 4, 1.0 + 0.4 * n)
			fx.burst(at, 0.3, 10, 6.0, 0.6, 0.13, BRASS, 0, 15.0)
			_view.flash(at, 1.2, BRASS, 3.0 + n, 7.0 + n, 0.2)
			Audio.cue("gavel", at, 1.15 - 0.17 * n)
			_shake(at, 0.25 + 0.15 * n)
			if n >= 2.0 and mine:
				_view.overlay.number(at, 2.8, "ORDER!", BRASS.lightened(0.3), 24, 0.8)
		# ---- the Banker
		"shotgun/heavy":                      # both barrels: a wall of fire, and smoke that rolls
			for i in 9:
				var a := Vector2.from_angle(dir + (i - 4) * 0.105)
				fx.cut(11, v3(at + a * 0.9), v3(at + a * _r(4.6, 5.8)), 0.42, 0.16, EMBER)
			fx.spark(v3(at + d * 1.1), Vector3.ZERO, 0.12, 4.2, EMBER, 3)
			for i in 9:
				fx.spark(v3(at + d * 1.4), Vector3(d.x * _r(2, 7) + _r(), _r(0.2, 1.0), d.y * _r(2, 7) + _r()), 1.1, _r(0.9, 1.6), SMOKE, 1, -0.4, 2.2)
			_view.flash(at + d * 1.5, 1.4, EMBER, 10.0, 12.0, 0.2)
			_shake(at, 0.8)
		"magnum/heavy":
			fx.spark(v3(at + d * 1.1), Vector3.ZERO, 0.14, 3.2, GOLD, 3)
			fx.ring(at - d * 0.4, 2.0, 0.25, GOLD)
			_shed(at + d, 1.1, 8, 5, GOLD, 6.0, 0.2, d, 11.0)
			_view.flash(at + d, 1.4, GOLD, 8.0, 11.0, 0.2)
			_shake(at, 0.55)
		"magnum/coins":
			_shed(at, 1.2, 26, 5, GOLD, 6.0, 0.28, Vector2.ZERO, 12.0)
			fx.ring(at, 2.4, 0.4, GOLD)
			Audio.cue("coins", at)
			if mine:
				_view.overlay.number(at, 2.2, "+%d" % int(n), GOLD, 24, 1.2)
		"ball/mark":
			var p := v3(_foe(e, at), h)
			fx.cut(10, v3(at if fid == 0 else _of(pid, at), 1.3), p, 0.1, 0.25, GOLD)
			fx.spark(p, Vector3.ZERO, 0.3, 1.4, GOLD, 3)
		"ball/crit":                          # the weak spot it saw
			fx.cut(12, v3(at + Vector2(-1.4, 0), h + 0.9), v3(at + Vector2(1.4, 0), h - 0.9), 0.5, 0.2, GOLD)
			fx.cut(12, v3(at + Vector2(1.4, 0), h + 0.9), v3(at + Vector2(-1.4, 0), h - 0.9), 0.5, 0.2, GOLD)
			fx.burst(at, h, 14, 8.0, 0.4, 0.12, GOLD, 2)
			Audio.cue("crit", at)
			if mine:
				_view.overlay.number(at, _top(fid) + 0.7, "FORESEEN", GOLD, 20, 0.8)
		"ball/heavy":                         # everybody near is seen through, slowed by it
			fx.ring(at, 10.0, 0.7, GOLD)
			fx.ring(at, 6.0, 0.55, Color(GOLD, 0.6))
			fx.glow(1, v3(at, 1.6), 3.0, 2.2, GOLD, 1.0)
			_view.flash(at, 2.0, GOLD, 5.0, 14.0, 0.6)
		"ledger/heavy":
			fx.ring(at, 9.0, 0.5, Color(BONE, 0.4))
			_shed(at, 1.4, 10, 4, PAPER, 5.0, 0.32)
		"ledger/burst":                       # what was owed, with interest
			at = _foe(e, at)
			for i in 3 + int(n):
				var a := Vector2.from_angle(_r(-PI, PI))
				fx.spark(v3(at, 1.2), Vector3(a.x * 6.0, _r(1.0, 4.0), a.y * 6.0), 0.8, 0.42, Color(PAPER, 1.0), 4, 5.0, 1.0)
			fx.ring(at, 1.6, 0.3, BONE)
			fx.spark(v3(at, 1.1), Vector3.ZERO, 0.16, 1.6 + 0.3 * n, EMBER, 3)
			_shed(at, 1.2, 3 + int(n), 5, GOLD, 5.0, 0.2, Vector2.ZERO, 11.0)
			Audio.cue("cash", at)
			Audio.cue("paper", at, 0.75)
			_shake(at, 0.12 + 0.05 * n)
		"daggers/heavy":                      # gone here, there behind them, and the cuts come after
			fx.spark(v3(at), Vector3.ZERO, 0.4, 1.7, Color(0.1, 0.1, 0.12, 0.6), 1)
			fx.cut(12, v3(at), v3(to), 0.4, 0.22, SILVER)
			var way := (to - at).normalized()
			for i in 4:
				_later(0.06 + i * 0.05, func() -> void:
					var p := at.lerp(to, 0.25 + i * 0.22)
					var s := way.rotated(1.0 if i % 2 else -1.0) * 1.1
					fx.cut(12, v3(p - s, 0.7 if i % 2 else 1.5), v3(p + s, 1.5 if i % 2 else 0.7), 0.24, 0.16, Color.WHITE))
			_shake(at, 0.2)
		"bayonet/round":                      # every thrust fires a round as well
			fx.spark(v3(at), Vector3.ZERO, 0.07, 1.5, EMBER, 3)
			fx.burst(at, HIGH, 5, 8.0, 0.2, 0.09, EMBER, 2, 4.0, d)
			fx.spark(v3(at - d), Vector3(_r(), 3.0, 0.5), 0.7, 0.11, GOLD, 0, 11.0)
			Audio.cue("gun_pistol", at, 0.85)
		"bayonet/heavy":
			fx.dust(at, 10, 1.4)
			fx.cut(11, v3(at), v3(at + d * 6.6), 0.8, 0.3, EMBER)
			_shake(at, 0.3)
		"knuckles/heavy":                     # the seal of the bank, stamped on somebody
			var p := at + d * 1.4
			fx.spark(v3(p, 1.3), Vector3.ZERO, 0.16, 2.6, GOLD, 3)
			fx.ring(p, 2.2, 0.25, GOLD)
			fx.glow(1, v3(p, 1.2), 1.8, 1.8, GOLD, 1.0)
			_shed(p, 1.3, 12, 5, GOLD, 7.0, 0.22, d, 9.0)
			_view.flash(p, 1.3, GOLD, 5.0, 7.0, 0.16)
			_view.hitstop(0.05 * near)
			_shake(at, 0.45)
		"bar/heavy":
			_shed(at, 1.6, 4, 5, GOLD, 3.0, 0.2)
		"bar/land":
			fx.ring(at, r + 0.6, 0.35, GOLD)
			_crack(at, r, BRASS.darkened(0.3), 1.8)
			fx.dust(at, 18, 2.0)
			_shed(at, 0.4, 16, 5, GOLD, 7.0, 0.24, Vector2.ZERO, 12.0)
			_view.flash(at, 1.4, GOLD, 7.0, 10.0, 0.25)
			_view.hitstop(0.05 * near)
			Audio.cue("slam", at, 0.7)
			Audio.cue("gavel", at, 0.6)
			_shake(at, 0.9)
		# ---- the Liquidator
		"launcher/bounce", "grinder/bounce":
			fx.burst(at, 0.4 if id == "launcher" else 1.0, 8, 5.0, 0.35, 0.1, EMBER, 2, 9.0)
			Audio.cue("clang", at, 1.0 if id == "launcher" else 1.7)
		"launcher/heavy":
			fx.spark(v3(at + d), Vector3.ZERO, 0.1, 1.6, EMBER, 3)
			fx.spark(v3(at + d), Vector3(d.x, 0.6, d.y), 0.8, 0.9, SMOKE, 1)
			fx.cut(11, v3(at + d), v3(to, 0.4), 0.3, 0.2, EMBER)
		"launcher/burst", "cluster/land", "tube/land":
			_crack(at, 1.6, FIRE.darkened(0.5), 1.8)
			for i in 6:
				fx.spark(v3(at, 0.5), Vector3(_r() * 2.0, _r(1.5, 4.0), _r()), 1.0, _r(0.8, 1.4), SMOKE, 1, 0.0, 1.5)
		"flamer/heavy":
			for i in 12:
				_fire(v3(at + d), Vector3(d.x * _r(2, 9) + _r(), _r(0, 1.5), d.y * _r(2, 9) + _r()), 0.45, _r(0.4, 0.8))
			_view.flash(at + d, 1.4, FIRE, 6.0, 9.0, 0.3)
			_shake(at, 0.3)
		"cluster/heavy":                      # six of them go up, and come down round him
			for i in 6:
				_throw(at, at + Vector2.from_angle(dir + TAU * i / 6.0) * 3.2, 0.7 + i * 0.07, 5.5, "bomb", EMBER)
			fx.spark(v3(at, 1.6), Vector3(0, 2.0, 0), 0.7, 1.2, SMOKE, 1)
		"cannon/heavy", "cannon/through":
			for p: Vector2 in [at, to]:
				fx.ring(p, 1.6, 0.35, VIOLET)
				fx.burst(p, 1.0, 12, 4.0, 0.5, 0.11, VIOLET, 0, -2.0)
			_view.flash(to, 1.3, VIOLET, 5.0, 8.0, 0.25)
			if e.what == "through":
				Audio.cue("blink", to, 0.8)
		"case/grab":                          # a grey hand out of the open case
			_tugs.append({"a": at, "fid": fid, "pid": pid, "at": at, "t": 0.0, "life": 0.3, "kind": 15, "c": EMBER})
			fx.burst(at, 1.1, 6, 4.0, 0.4, 0.12, EMBER, 0, 6.0)
		"case/swallow":                       # in it goes, all of it
			for i in 16:
				var p := at + Vector2(_r(), _r()) * 0.8
				var from := v3(p, _r(0.2, 2.0))
				fx.spark(from, (v3(to, 1.1) - from) * 2.2, 0.45, _r(0.1, 0.3), Color(0.16, 0.14, 0.15) if i % 3 else EMBER, 0)
			fx.cut(13, v3(at, 1.0), v3(to, 1.1), 1.2, 0.3, FIRE)
			Audio.cue("blink", to, 0.6)
			if mine:
				_view.overlay.number(to, 2.6, "FILED", EMBER, 22, 0.8)
		"case/heavy":                         # everything ahead is drawn towards the lid
			for i in 26:
				var a := Vector2.from_angle(dir + _r(-0.8, 0.8))
				var from := v3(at + a * _r(2.0, 5.2), _r(0.1, 1.8))
				fx.spark(from, (v3(at + d * 0.9, 1.1) - from) * 2.6, 0.38, _r(0.09, 0.2), SMOKE if i % 2 else EMBER, 1 if i % 4 == 0 else 2)
			fx.spark(v3(at + d * 0.9, 1.1), Vector3.ZERO, 0.4, 1.6, FIRE, 3)
			_view.flash(at + d, 1.1, FIRE, 5.0, 8.0, 0.35)
			_shake(at, 0.4)
		"skull/heavy":                        # it opens its jaws, and every fire answers
			fx.ring(at, 11.0, 0.55, Color(FIRE, 0.6))
			fx.ring(at, 3.4, 0.3, EMBER)
			for i in 10:
				var a := Vector2.from_angle(TAU * i / 10.0)
				_fire(v3(at + a * 0.6, 1.4), Vector3(a.x * 7.0, 1.0, a.y * 7.0), 0.55, 0.6)
			_view.flash(at, 1.8, FIRE, 7.0, 12.0, 0.4)
			_shake(at, 0.4)
		"pipe/back", "magnet/back":
			fx.spark(v3(at), Vector3.ZERO, 0.12, 1.8, c if id == "magnet" else BONE, 3)
			fx.burst(at, HIGH, 10, 7.0, 0.35, 0.1, BONE, 2)
			Audio.cue("clash" if id == "pipe" else "clang", at, 1.0 if id == "pipe" else 1.5)
		"pipe/heavy":                         # out of the park
			fx.cut(12, v3(at + d.orthogonal() * -1.8 + d, 1.0), v3(at + d.orthogonal() * 1.8 + d, 1.3), 0.9, 0.18, BONE)
			fx.dust(at + d * 1.4, 10, 1.6)
			_shake(at, 0.5)
		"hammer/crater":                      # hot metal poured into the ground
			fx.ring(at, r + 1.0, 0.4, EMBER)
			_crack(at, r, FIRE, 2.4)
			_crack(at, r * 0.5, EMBER, 1.6)
			for i in 14:
				var a := Vector2.from_angle(TAU * i / 14.0 + _r() * 0.2)
				fx.spark(v3(at + a * 0.8, 0.3), Vector3(a.x * _r(3, 7), _r(3, 7), a.y * _r(3, 7)), 0.9, _r(0.12, 0.24), EMBER if i % 2 else FIRE, 0, 14.0)
			fx.dust(at, 16, 2.2)
			_view.flash(at, 1.2, FIRE, 9.0, 12.0, 0.45)
			_view.hitstop(0.06 * near)
			Audio.cue("slam", at, 0.75)
			_shake(at, 1.0)
		"ripper/heavy":
			fx.cut(12, v3(at, 0.7), v3(at + d * 7.0, 0.7), 0.5, 0.7, FIRE)
			for i in 8:
				_later(i * 0.08, func() -> void:
					var p := at + d * (0.8 + i * 0.8)
					fx.burst(p, 0.9, 5, 6.0, 0.5, 0.12, BLOOD, 0, 11.0)
					fx.burst(p, 0.8, 4, 8.0, 0.3, 0.1, EMBER, 2, 10.0))
			_shake(at, 0.4)
		"wrecker/heavy":
			fx.dust(at, 8, 1.4)
		# ---- the Engineer
		"wrench/mend":
			fx.burst(at, 1.0, 10, 4.0, 0.5, 0.11, BRASS, 2, 8.0)
			fx.ring(at, 1.6, 0.3, BRASS)
			Audio.cue("build", at, 1.3)
		"wrench/clamp":                       # the jaws close, a turn, and the plates come off
			at = _foe(e, at)
			for x: float in [-1.0, 1.0]:
				fx.cut(18, v3(at + Vector2(x * 1.3, 0), h + 0.2), v3(at + Vector2(x * 0.35, 0), h), 0.42, 0.4, BRASS)
			_later(0.4, func() -> void:
				fx.play(at, 1.8, 0.0, 1.1, 0.25, {"shape": 6, "r": 1.5, "half_a": PI, "col": BRASS, "style": 3, "soft": 0.5}, 0.1)
				fx.burst(at, h, 14, 7.0, 0.8, 0.2, IRON, 0, 13.0)
				fx.burst(at, h, 10, 7.0, 0.4, 0.1, EMBER, 2)
				Audio.cue("anchor_break", at, 1.6)
				_shake(at, 0.4))
			Audio.cue("block", at, 0.8)
		"breaker/split":                      # the ground tears open along his blow
			var way := (to - at).normalized()
			var long := at.distance_to(to)
			for i in int(long / 0.9):
				_later(i * 0.022, func() -> void:
					var p := at + way * (0.9 + i * 0.9)
					_crack(p, 1.0, BONE.darkened(0.55), 1.6)
					fx.burst(p, 0.2, 5, 6.0, 0.7, 0.18, Color(0.30, 0.28, 0.27), 0, 15.0)
					fx.dust(p, 2, 1.3)
					for s: float in [-1.0, 1.0]:
						var q := p + way.orthogonal() * s * 0.45
						fx.cut(14, v3(q, 0.0), v3(q + way.orthogonal() * s * 0.35, 1.1), 0.5, 0.6, Color(0.20, 0.18, 0.17)))
			_view.flash(at + way, 0.8, EMBER, 4.0, 8.0, 0.2)
			_shake(at, 0.8)
		"grinder/heavy":
			fx.burst(at + d, HIGH, 14, 9.0, 0.4, 0.12, EMBER, 2, 10.0, d)
		"cable/crack":                        # only the very end of it bites
			fx.spark(v3(at, 1.3), Vector3.ZERO, 0.1, 1.5, LIGHTNING, 3)
			fx.burst(at, 1.2, 6, 7.0, 0.25, 0.09, LIGHTNING, 2)
			Audio.cue("chainwhip", at, 1.5)
		"cable/wrap":
			at = _foe(e, at)
			_tugs.append({"a": at, "fid": fid, "pid": pid, "at": at, "t": 0.0, "life": 0.55, "kind": 0, "c": LIGHTNING})
			for i in 3:
				_later(i * 0.07, func() -> void:
					_strike(v3(at + Vector2(_r(), _r()) * 0.9, _top(fid)), v3(at + Vector2(_r(), _r()) * 0.9, 0.1), 0.4, 0.2, LIGHTNING, 0.4))
			fx.ring(at, 3.2, 0.3, LIGHTNING)
			_view.flash(at, 1.4, LIGHTNING, 7.0, 9.0, 0.3)
			Audio.cue("zap", at, 0.7)
			_shake(at, 0.4)
		"magnet/light":
			fx.spark(v3(at + d * 0.8, 1.4), Vector3.ZERO, 0.12, 0.9, SILVER, 3)
		"magnet/heavy":
			fx.ring(at, 3.4, 0.35, SILVER)
			fx.dust(at, 8, 1.4)
		"watch/stop":                         # nothing moves on it any more
			fx.ring(at, 1.8, 0.4, GOLD)
			Audio.cue("clock", at, 1.5)
		"watch/kept":
			fx.spark(v3(at + Vector2(_r(), 0) * 0.6, h + _r() * 0.5), Vector3.ZERO, 0.35, 0.5, GOLD, 3)
		"watch/lands":                        # and then all of it happens at once
			fx.ring(at, 2.4, 0.35, GOLD)
			fx.spark(v3(at, h), Vector3.ZERO, 0.18, 2.2 + minf(3.0, n / 60.0), GOLD, 3)
			fx.burst(at, h, 18, 8.0, 0.6, 0.13, GOLD, 0, 9.0)
			for i in 4:
				var a := Vector2.from_angle(TAU * i / 4.0 + 0.5) * 1.3
				fx.cut(12, v3(at - a, h - 0.4), v3(at + a, h + 0.4), 0.3, 0.2, Color.WHITE, i * 0.02)
			Audio.cue("crit", at, 0.8)
			_shake(at, 0.4)
		"watch/heavy":                        # back to where he was: his last seconds stand in the air
			for i in 7:
				var p := at.lerp(to, i / 6.0)
				fx.spark(v3(p, 0.9), Vector3.ZERO, 0.25 + 0.06 * i, 1.0, Color(GOLD, 0.16), 1)
			for p: Vector2 in [at, to]:
				fx.ring(p, 2.0, 0.4, GOLD)
			_clocks(to, 0.5)
			_view.flash(to, 1.6, GOLD, 5.0, 9.0, 0.35)
		"rivet/current":                      # the current finds every one
			at = _foe(e, at)
			for i in mini(10, int(n)):
				var p := _spot(at, fid, i)
				fx.spark(p, Vector3.ZERO, 0.22, 0.8, EMBER, 3)
				fx.spark(p, Vector3(_r() * 4.0, _r(1.0, 5.0), _r() * 3.0), 0.7, 0.13, EMBER, 0, 12.0)
			_view.flash(at, 1.4, EMBER, 3.0 + 0.5 * n, 8.0, 0.25)
			Audio.cue("zap", at)
			_shake(at, 0.1 + 0.04 * n)
		"arc/heavy":
			fx.spark(v3(at + d), Vector3.ZERO, 0.12, 2.0, LIGHTNING, 3)
			_view.flash(at + d * 3.0, 1.4, LIGHTNING, 6.0, 11.0, 0.25)
			_shake(at, 0.25)
		"spiker/nail":                        # and there it hangs
			fx.dust(at, 6, 1.0)
			fx.burst(at, 1.2, 8, 5.0, 0.4, 0.1, STEEL, 2)
			Audio.cue("nail", at, 0.8)
			_shake(at, 0.25)
		"spiker/heavy":
			for i in 7:
				var p := at + d * (1.0 + i)
				_later(i * 0.03, func() -> void:
					fx.burst(p, 0.1, 4, 4.0, 0.5, 0.14, IRON.lightened(0.1), 0, 13.0)
					fx.dust(p, 2, 0.9))
			_shake(at, 0.4)
		"tube/lob", "cluster/lob":
			_throw(at, to, float(e.get("t", 0.6)), 6.0, "bomb", EMBER)
			fx.spark(v3(at, 1.5), Vector3.ZERO, 0.1, 1.5, EMBER, 3)
			fx.spark(v3(at, 1.5), Vector3(0, 1.4, 0), 0.9, 0.9, SMOKE, 1)
			Audio.cue("shell_fire", at, 1.4)
		"tube/heavy":
			fx.dust(at + d * 0.9, 10, 1.3)
			_shake(at, 0.2)
		# ---- the Medic
		"dart/overdose":                      # all the poison at once: it boils
			at = _foe(e, at)
			for i in 8 + int(n) * 3:
				fx.spark(v3(at + Vector2(_r(), 0) * 0.6, _r(0.4, _top(fid))), Vector3(_r() * 0.6, _r(1.0, 2.6), _r() * 0.3), 0.7, _r(0.1, 0.26), POISON, 0, -1.0)
			fx.spark(v3(at, h), Vector3(0, 0.6, 0), 0.9, 1.8, Color(POISON.darkened(0.5), 0.5), 1)
			fx.ring(at, 1.5, 0.3, POISON)
			Audio.cue("splat", at, 0.7)
		"flushot/sneeze":
			at = _foe(e, at)
			fx.ring(at, r, 0.35, ACID)
			for i in 22:
				var a := Vector2.from_angle(_r(-PI, PI))
				fx.spark(v3(at, _top(fid) * 0.8), Vector3(a.x * _r(2, 7), _r(0, 2.4), a.y * _r(2, 7)), 0.6, _r(0.07, 0.16), ACID, 0, 7.0, 1.5)
			for i in 4:
				fx.spark(v3(at, _top(fid) * 0.8), Vector3(_r() * 2.0, 0.5, _r() * 2.0), 0.9, 1.3, Color(ACID.darkened(0.6), 0.4), 1, 0.0, 1.5)
			Audio.cue("spray", at, 1.7)
			if mine and _rng.randf() < 0.5:
				_view.overlay.number(at, _top(fid) + 0.5, "ACHOO", ACID, 17, 0.7)
		"flushot/heavy", "sprayer/heavy":
			for i in 8:
				fx.spark(v3(at + d * 0.9), Vector3(d.x * _r(3, 7) + _r(), _r(0, 0.8), d.y * _r(3, 7) + _r()), 0.7, _r(0.5, 1.0), Color(c.darkened(0.45), 0.35), 1, 0.0, 2.0)
		"needle/thread":                      # one stitch through all of them, then it is pulled tight
			var way := (to - at).normalized()
			fx.cut(12, v3(at), v3(to), 0.3, 0.25, BONE)
			var was := v3(at)
			for i in range(1, 13):
				var p := at.lerp(to, i / 12.0) + way.orthogonal() * (0.45 if i % 2 else -0.45)
				fx.cut(18, was, v3(p, 1.3 if i % 2 else 0.8), 0.07, 0.5, WAX.lightened(0.15), i * 0.008)
				was = v3(p, 1.3 if i % 2 else 0.8)
			Audio.cue("chainwhip", at, 1.9)
		"vials/acid", "vials/ice", "vials/fire", "vials/bang":
			var from: Vector2 = e.get("from", at)
			var kinds: Array = [String(e.what)] if e.what != "bang" else ["acid", "ice", "fire"]
			for i in kinds.size():
				var vc: Color = {"acid": ACID, "ice": ICE, "fire": FIRE}[kinds[i]]
				_throw(from + Vector2(0, (i - 1) * 0.3 if kinds.size() > 1 else 0.0), at, 0.14, 0.7, "vial", vc)
				_later(0.14, func() -> void: _splash(at + (Vector2.from_angle(TAU * i / 3.0) * 1.0 if kinds.size() > 1 else Vector2.ZERO), String(kinds[i]), vc, 1.9))
			if e.what == "bang":
				_later(0.16, func() -> void:
					fx.ring(at, 3.4, 0.4, BONE)
					fx.spark(v3(at, 0.8), Vector3.ZERO, 0.16, 4.0, EMBER, 3)
					_view.flash(at, 1.4, EMBER, 8.0, 11.0, 0.3)
					Audio.cue("boom", at, 1.2)
					_shake(at, 0.6))
		"heart/pulse", "heart/beat":          # lub. On the beat: dub, and it gives something back
			var good: bool = e.what == "beat"
			fx.ring(at, r, 0.32, Color(0.34, 0.012, 0.025) if good else Color(0.2, 0.008, 0.016))
			if good:
				_later(0.11, func() -> void: fx.ring(at, r + 0.6, 0.35, Color(BONE, 0.5)))
				fx.burst(at, 0.8, 10, 3.0, 0.8, 0.12, Color(0.85, 0.08, 0.1), 0, -2.0)
				_view.flash(at, 1.3, Color(0.9, 0.1, 0.1), 4.0, 8.0, 0.25)
				if mine:
					_view.overlay.number(at, 2.7, "BEAT", Color(1.0, 0.5, 0.42), 19, 0.5)
			Audio.cue("heartbeat", at, 1.0 if good else 0.85)
		"heart/heavy":
			fx.ring(at, 1.8, 0.35, Color(0.3, 0.012, 0.025))
			Audio.cue("heartbeat", at, 0.7)
		"drip/heavy":
			fx.ring(at + d * 0.8, 2.6, 0.45, BONE)
			fx.dust(at + d * 0.8, 10, 1.4)
			_shake(at, 0.35)
		"bonesaw/limb":                       # the operation was a success
			at = _foe(e, at)
			fx.cut(12, v3(at + Vector2(-1.2, 0), h + 0.6), v3(at + Vector2(1.2, 0), h - 0.6), 0.5, 0.25, BONE)
			fx.burst(at, h, 24, 6.0, 0.8, 0.15, BLOOD, 0, 11.0)
			fx.spark(v3(at, h), Vector3(_r() * 4.0, 5.0, 1.0), 1.0, 0.5, BLOOD.darkened(0.3), 0, 13.0)
			Audio.cue("saw", at, 0.6)
			_shake(at, 0.35)
		"crutch/heavy":
			fx.dust(at, 8, 1.2)
		"crutch/trip":
			fx.dust(at, 7, 1.1)
			fx.cut(12, v3(at + Vector2(-0.9, 0.1), 0.2), v3(at + Vector2(0.9, 0.1), 0.25), 0.3, 0.16, BONE)
		"paddles/jolt":
			_strike(v3(at, h + 0.7), v3(at, 0.2), 0.3, 0.14, LIGHTNING, 0.6)
			fx.burst(at, h, 6, 6.0, 0.25, 0.09, LIGHTNING, 2)
			Audio.cue("zap", at, 1.4)
		"paddles/clear":                      # clear!
			for i in 7:
				var a := Vector2.from_angle(TAU * i / 7.0 + _r() * 0.3) * r
				_strike(v3(at, 0.8), v3(at + a, 0.2), 0.5, 0.26, LIGHTNING, 0.5)
			fx.ring(at, r + 0.4, 0.3, LIGHTNING)
			fx.spark(v3(at, 0.9), Vector3.ZERO, 0.14, 3.6, LIGHTNING, 3)
			_view.flash(at, 1.4, LIGHTNING, 10.0, 12.0, 0.25)
			_view.hitstop(0.05 * near)
			_shake(at, 0.7)
			if mine:
				_view.overlay.number(at, 2.8, "CLEAR!", LIGHTNING, 26, 0.8)
		"paddles/up":
			fx.cut(13, v3(at, 0.0), v3(at, 6.0), 1.3, 0.5, LIGHTNING)
			fx.ring(at, 3.0, 0.5, BONE)
			fx.burst(at, 0.5, 24, 5.0, 0.9, 0.12, LIGHTNING, 0, -2.0)
			_view.flash(at, 1.6, LIGHTNING, 8.0, 11.0, 0.5)
			Audio.cue("revive", at)
		# ---- the Mage
		"shard/break":
			at = _foe(e, at)
			for i in 6 + int(n) * 2:
				var a := Vector2.from_angle(_r(-PI, PI))
				fx.spark(v3(at, h), Vector3(a.x * _r(3, 8), _r(1, 6), a.y * _r(3, 8)), 0.6, _r(0.12, 0.3), ICE, 0 if i % 3 else 2, 11.0)
			fx.ring(at, 1.8, 0.25, ICE)
			fx.spark(v3(at, h), Vector3.ZERO, 0.14, 1.6 + 0.2 * n, ICE, 3)
			Audio.cue("glass", at, 1.0)
			_shake(at, 0.1 + 0.04 * n)
		"storm/bolt":                         # one step of lightning after another, away from him
			_strike(v3(at + Vector2(_r() * 1.5, 0), 11.0), v3(at, 0.0), 0.9, 0.28, LIGHTNING, 0.9)
			fx.ring(at, r, 0.25, LIGHTNING)
			_crack(at, r * 0.8, SILVER.darkened(0.5))
			fx.burst(at, 0.2, 9, 7.0, 0.4, 0.11, LIGHTNING, 2, 9.0)
			_view.flash(at, 2.4, LIGHTNING, 8.0, 11.0, 0.2)
			Audio.cue("thunder", at, _r(1.0, 1.25))
			_shake(at, 0.35)
		"icicle/stopped":
			fx.burst(at, 1.1, 8, 4.0, 0.4, 0.11, ICE, 2, 8.0)
			Audio.cue("glass", at, 1.6)
		"icicle/heavy":
			pass
		"globe/trap":
			at = _foe(e, at)
			fx.ring(at, 1.6, 0.35, ICE)
			fx.burst(at, h, 14, 3.0, 0.8, 0.1, Color.WHITE, 0, 2.0)
		"globe/light":
			fx.ring(at, 3.2, 0.4, Color(ICE, 0.6))
		"stormorb/zap":
			_strike(v3(at, 1.7), v3(to, 1.0), 0.35, 0.16, LIGHTNING, 0.45)
			fx.spark(v3(at, 1.7), Vector3.ZERO, 0.12, 1.2, LIGHTNING, 3)
			Audio.cue("zap", at, 1.5)
		"stormorb/thunder":                   # both ends of the jump
			_strike(v3(at + Vector2(_r(), 0), 9.0), v3(at, 0.0), 1.1, 0.3, LIGHTNING, 0.8)
			fx.ring(at, r, 0.3, LIGHTNING)
			_crack(at, r * 0.7, SILVER.darkened(0.5))
			fx.burst(at, 0.4, 14, 7.0, 0.45, 0.12, LIGHTNING, 2, 8.0)
			_view.flash(at, 2.0, LIGHTNING, 9.0, 12.0, 0.25)
			_shake(at, 0.5)
		"cane/ring":                          # ice stands up in a ring round him
			fx.ring(at, r, 0.35, ICE)
			for i in 14:
				var a := Vector2.from_angle(TAU * i / 14.0)
				var p := at + a * r * _r(0.72, 0.98)
				fx.cut(18, v3(p, 0.0), v3(p + a * 0.3, _r(0.9, 1.7)), 0.36, 0.6, ICE, _r(0.0, 0.06))
				fx.cut(12, v3(p, 0.0), v3(p + a * 0.3, 1.2), 0.2, 0.3, Color.WHITE)
			_crack(at, r, ICE.darkened(0.5), 1.8)
			_view.flash(at, 1.2, ICE, 5.0, 10.0, 0.4)
			_shake(at, 0.5)
		"fan/heavy":                          # a storm out of one wrist
			for i in 5:
				_later(i * 0.05, func() -> void:
					fx.play(at + d * (0.6 + i * 1.1), 2.6 + i * 0.3, dir, 1.0, 0.28, {"shape": 6, "r": 1.6 + i * 0.35, "half_a": 0.75, "col": SILVER, "style": 1, "soft": 0.4}, 0.1)
					fx.dust(at + d * (1.4 + i * 1.2), 4, 1.5))
			for i in 16:
				var a := Vector2.from_angle(dir + _r(-0.6, 0.6))
				fx.spark(v3(at + a * _r(0.8, 3.0), _r(0.3, 1.8)), Vector3(a.x, 0.05, a.y) * _r(9, 16), 0.35, 0.3, Color(SILVER, 0.6), 2)
			_shake(at, 0.3)
		"mace/smash":
			fx.ring(at, r + 0.5, 0.35, ICE)
			_crack(at, r, ICE.darkened(0.45), 1.8)
			for i in 9:
				var a := Vector2.from_angle(TAU * i / 9.0 + _r() * 0.3)
				fx.cut(18, v3(at + a * 0.3, 0.0), v3(at + a * _r(1.2, 2.2), _r(1.0, 2.0)), 0.5, 0.45, ICE)
				fx.spark(v3(at + a * 0.5, 0.4), Vector3(a.x * 6.0, _r(3, 7), a.y * 6.0), 0.8, _r(0.14, 0.3), ICE, 0, 14.0)
			fx.dust(at, 12, 1.8)
			_view.flash(at, 1.2, ICE, 6.0, 9.0, 0.25)
			_view.hitstop(0.06 * near)
			Audio.cue("slam", at, 0.9)
			_shake(at, 0.8)
		"scythe/heavy":
			fx.cut(12, v3(at, 0.9), v3(at + d * 7.0, 0.9), 1.4, 0.35, SILVER)
			fx.dust(at, 6, 1.2)
			_shake(at, 0.25)


func _of(pid: int, at: Vector2) -> Vector2:
	var v: RefCounted = _view.fighters.get(pid)
	return v.at if v else at


## A glass breaks
func _splash(at: Vector2, kind: String, c: Color, r: float) -> void:
	var fx: Node3D = _view.fx
	fx.ring(at, r, 0.3, c)
	fx.burst(at, 0.4, 10, 5.0, 0.5, 0.1, SILVER, 2, 10.0)
	match kind:
		"acid":                               # eats into the ground
			for i in 9:
				fx.spark(v3(at + Vector2(_r(), _r() * 0.7) * r * 0.7, 0.1), Vector3(0, _r(0.4, 1.4), 0), 1.0, _r(0.1, 0.26), c, 0, -0.4)
			fx.spark(v3(at, 0.4), Vector3(0, 0.7, 0), 1.1, 1.7, Color(c.darkened(0.6), 0.45), 1)
		"ice":
			for i in 5:
				var a := Vector2.from_angle(TAU * i / 5.0 + _r()) * 0.8
				fx.cut(18, v3(at + a * 0.4, 0.0), v3(at + a, _r(0.6, 1.2)), 0.34, 0.7, ICE)
		"fire":
			for i in 12:
				_fire(v3(at + Vector2(_r(), _r() * 0.7) * r * 0.6, 0.2), Vector3(_r(), _r(0.8, 2.4), _r()), 0.7, _r(0.4, 0.8))
			_view.flash(at, 1.0, c, 5.0, 7.0, 0.3)
	Audio.cue("glass", at, {"acid": 0.9, "ice": 1.3, "fire": 0.75}[kind])


## A pair of scales in the air. tip: how far it leans, k: how clearly it shows
func _balance(at: Vector3, tip: float, k: float) -> void:
	var fx: Node3D = _view.fx
	var a := at + Vector3(-0.75, tip, 0)
	var b := at + Vector3(0.75, -tip, 0)
	var life := 0.045
	var c := Color(GOLD, k)
	fx.cut(18, at - Vector3(0, 0.5, 0), at + Vector3(0, 0.15, 0), 0.09, life, c)
	fx.cut(18, a, b, 0.09, life, c)
	for p: Vector3 in [a, b]:
		fx.cut(18, p, p - Vector3(0.22, 0.45, 0), 0.04, life, c)
		fx.cut(18, p, p - Vector3(-0.22, 0.45, 0), 0.04, life, c)
		fx.cut(18, p - Vector3(0.3, 0.47, 0), p - Vector3(-0.3, 0.47, 0), 0.13, life, c)


func _clocks(at: Vector2, life: float) -> void:
	for i in int(life * 30.0):
		_later(i / 30.0, func() -> void: _view.fx.glow(19, v3(at, 1.7), 1.7, 1.7, Color(GOLD, 0.8 * (1.0 - i / (life * 30.0))), fposmod(-i * 0.09, 1.0)))


## Where the i-th thing sticks in a creature: always the same place on it
func _spot(at: Vector2, fid: int, i: int) -> Vector3:
	var top := _top(fid)
	var a := i * 2.4 + fid * 0.7
	return Vector3(at.x + cos(a) * top * 0.24, top * (0.32 + 0.4 * fposmod(i * 0.618 + fid * 0.13, 1.0)), at.y + 0.35 + 0.1 * sin(a))


# ---- what flies ----

## One shot this frame. False: it is none of these, and is drawn as shots always were
func shot(s: Dictionary, at: Vector2, delta: float) -> bool:
	var id := String(s.get("id_of", ""))
	if not LOOK.has(id):
		return false
	var fx: Node3D = _view.fx
	var d := Vector2.from_angle(float(s.dir))
	var g := Vector3(d.x, 0, d.y)
	var p := v3(at)
	var pid := int(s.get("cid", 0))
	var t: float = fx.now
	var odd := float(int(s.get("id", 0)) % 7)
	var c := col(id)
	var light := 1.0                       # how much it lights the ground
	match id + "/" + String(s.get("what", "")):
		"glaive/saw":                         # the whole thing, flat and turning
			_turning(id, pid, at, 26.0, 0.9)
			fx.play(at, 1.5, t * 26.0, 1.05, 0.06, {"shape": 6, "r": 1.15, "half_a": 2.4, "col": WAX.lightened(0.15), "style": 3, "soft": 0.35})
			fx.spark(p, Vector3(_r() * 3.0, _r(0, 2), _r() * 3.0), 0.3, 0.09, EMBER, 2, 6.0)
		"returner/light":
			_turning(id, pid, at, 30.0, 1.0)
		"case/bone":                          # what the case did not want
			var turn := Vector3(cos(t * 20.0 + odd), sin(t * 20.0 + odd), 0) * 0.26
			fx.line(18, p - turn, p + turn, 0.14, BONE)
			light = 0.0
		"contract/light":                     # a rolled deed on a red ribbon
			fx.line(18, p - g * 0.4, p + g * 0.4, 0.3, PAPER.darkened(0.15))
			fx.line(18, p - g * 0.07, p + g * 0.07, 0.34, WAX)
			fx.line(12, p - g * 2.0 + Vector3(0, 0.12 * sin(t * 20.0), 0), p - g * 0.4, 0.2, WAX, 0.2)
			light = 0.0
		"cards/light":
			var turn := t * 22.0 + odd
			_paper(p, 0.46, 0.05 + 0.3 * absf(sin(turn)), d.angle() * 0.2, 1.0, odd)
			fx.line(11, p - g * 1.1, p - g * 0.1, 0.14, Color(PAPER, 0.4))
			light = 0.0
		"writ/light":                         # a nail as long as an arm, the writ on it
			fx.line(18, p - g * 0.9, p + g * 0.7, 0.13, BONE, 0.9)
			_paper(p - g * 0.35 + Vector3(0, -0.05, 0.03), 0.42, 0.5 + 0.06 * sin(t * 30.0), 0.0, 1.0, odd)
			fx.line(11, p - g * 2.4, p - g * 0.6, 0.2, Color(WAX, 0.6))
			light = 0.0
		"gavel/light":
			fx.line(18, p - g * 0.25, p + g * 0.25, 0.42, Color(0.42, 0.20, 0.09))
			fx.line(11, p - g * 1.6, p, 0.5, Color(BRASS, 0.7))
			fx.ring(at, 0.7, 0.12, Color(BRASS, 0.25))
		"pistol/hip":
			fx.line(11, p - g * 1.9, p + g * 0.1, 0.22, EMBER)
			light = 0.4
		"pistol/light":
			return false
		"ticker/light", "ticker/stream":      # bullets with a tail of tape
			var big: bool = s.what == "stream"
			fx.line(11, p - g * (1.9 if big else 1.2), p + g * 0.1, 0.2 if big else 0.14, EMBER)
			if _rng.randf() < 0.25:
				fx.spark(p - g * 0.6, Vector3(_r(), _r(0, 1), _r()), 0.6, 0.18, PAPER, 4, 3.0, 1.0)
			light = 0.35
		"magnum/light", "magnum/gold":
			var k := 1.7 if s.what == "gold" else 1.0
			fx.line(18, p - g * 0.18 * k, p + g * 0.24 * k, 0.19 * k, GOLD, 0.7)
			fx.line(11, p - g * 2.6 * k, p, 0.3 * k, GOLD)
			if k > 1.0:
				fx.glow(2, p, 1.6, 1.6, Color(GOLD, 0.7))
				fx.spark(p, Vector3(_r(), 1.0, _r()), 0.6, 0.18, GOLD, 5, 9.0)
		"ledger/light":                       # a torn page, spinning on its corner
			_paper(p, 0.62, 0.5 * absf(cos(t * 13.0 + odd)) + 0.08, sin(t * 9.0 + odd) * 0.7, 0.0, odd)
			fx.line(11, p - g * 1.0, p - g * 0.2, 0.3, Color(0.12, 0.10, 0.09, 0.7))
			light = 0.0
		"bayonet/round":
			fx.line(11, p - g * 1.0, p + g * 0.1, 0.18, EMBER)
			light = 0.3
		"launcher/light":
			_ball("iron", p, 0.34)
			fx.line(18, p - g * 0.18, p + g * 0.02, 0.36, BRASS)
			fx.line(11, p - g * 1.2, p, 0.24, Color(EMBER, 0.6))
			fx.spark(p, Vector3(_r(), 1.0, _r()), 0.3, 0.09, EMBER, 0, 3.0)
			light = 0.6
		"flamer/light":                       # no bullet: a tongue of fire that thins as it goes
			for i in 2:
				_fire(p + Vector3(_r(), _r(), _r()) * 0.22, g * _r(2.0, 6.0) + Vector3(0, _r(0.4, 1.6), 0), 0.3, _r(0.3, 0.55))
			fx.glow(2, p, 0.7, 0.6, Color(FIRE, 0.45))
			if _rng.randf() < 0.2:
				fx.spark(p, Vector3(0, 1.4, 0), 0.8, 0.8, Color(0.08, 0.07, 0.07, 0.4), 1, -0.5)
		"flamer/ball":
			fx.glow(3, p, 1.9, 1.9, FIRE)
			fx.glow(2, p, 2.8, 2.8, Color(FIRE, 0.6))
			for i in 2:
				_fire(p + Vector3(_r(), _r(), _r()) * 0.5, -g * 2.0 + Vector3(0, _r(0.5, 2.0), 0), 0.55, _r(0.4, 0.8))
			fx.spark(p, Vector3(0, 1.0, 0), 0.9, 1.1, SMOKE, 1)
			light = 1.6
		"cluster/light":                      # three bound together
			for i in 3:
				var a := t * 12.0 + TAU * i / 3.0
				_ball("iron", p + Vector3(-d.y * cos(a), sin(a), d.x * cos(a)) * 0.17, 0.26)
			fx.line(11, p - g * 1.4, p, 0.26, Color(EMBER, 0.7))
			fx.spark(p, Vector3(_r(), 0.8, _r()), 0.35, 0.08, EMBER, 0, 3.0)
			light = 0.6
		"cannon/light":
			_ball("void", p, 0.62)
			fx.glow(1, p, 1.2, 1.2, VIOLET, 1.0)
			fx.line(11, p - g * 2.0, p, 0.5, VIOLET)
			fx.spark(p + Vector3(_r(), _r(), _r()) * 0.6, Vector3.ZERO, 0.3, 0.2, VIOLET, 3)
		"skull/light":                        # a skull of smoke with fire behind its eyes. It looks for somebody
			var bob := p + Vector3(0, 0.12 * sin(t * 9.0 + odd), 0)
			item(id, pid, bob, g, Vector3.UP, 0.62, true)
			fx.glow(2, bob, 1.5, 1.4, Color(FIRE, 0.75))
			_fire(bob - g * 0.3, -g * 1.6 + Vector3(_r() * 0.4, _r(0.2, 1.0), 0), 0.5, _r(0.3, 0.5))
			fx.spark(bob - g * 0.4, -g * 0.6, 0.7, 0.7, SMOKE, 1)
		"wrecker/loose":                      # off its chain, and the chain after it
			_ball("iron", p, 0.95)
			var who: Vector2 = _of(pid, at)
			if who.distance_to(at) < 12.0:
				fx.line(15, v3(who, 1.1), p, 0.34, STEEL, 0.4)
			fx.dust(at, 1, 0.8)
			fx.line(11, p - g * 1.8, p, 0.9, Color(STEEL, 0.4))
			_away["%d/%s" % [pid, id]] = true
			light = 0.0
		"magnet/light":                       # whatever lay about: a plate, a gear, a pipe
			var a := t * 14.0 + odd
			var b := Basis(Vector3(cos(a), sin(a), 0), Vector3(-sin(a), cos(a), 0), Vector3.BACK)
			match int(odd) % 3:
				0: _put(_shape("box"), _stuff("steel"), p, b.scaled_local(Vector3(0.52, 0.36, 0.1)))
				1: _put(_shape("disc"), _stuff("iron"), p, b.scaled_local(Vector3(0.5, 1.6, 0.5)))
				2: _put(_shape("box"), _stuff("iron"), p, b.scaled_local(Vector3(0.8, 0.14, 0.14)))
			fx.line(11, p - g * 1.3, p, 0.3, Color(SILVER, 0.45))
			light = 0.0
		"grinder/disc":                       # the wheel itself, throwing sparks wherever it has been
			_put(_shape("disc"), _stuff("steel"), p, Basis(Vector3.UP, t * 40.0).scaled_local(Vector3(1.1, 1.4, 1.1)))
			fx.play(at, 0.9, t * 40.0, 1.05, 0.05, {"shape": 6, "r": 0.62, "half_a": 2.6, "col": EMBER, "style": 3, "soft": 0.6})
			fx.spark(p, -g * 3.0 + Vector3(_r() * 2.0, _r(1, 3), _r() * 2.0), 0.4, 0.11, EMBER, 2, 12.0)
			light = 0.7
		"rivet/light":
			fx.line(18, p - g * 0.16, p + g * 0.12, 0.17, EMBER)
			fx.line(11, p - g * 1.3, p, 0.2, FIRE)
			light = 0.4
		"arc/light":
			_jag(p - g * 1.3, p + g * 0.5, 0.17, LIGHTNING, 0.22)
			fx.spark(p, Vector3(_r(), _r(), _r()) * 2.0, 0.18, 0.09, LIGHTNING, 2)
		"spiker/light":                       # a railway spike
			_spike("iron", p - g * 0.5, p + g * 0.75, 0.24, "spike")
			fx.line(11, p - g * 2.2, p - g * 0.2, 0.3, Color(STEEL, 0.6))
			light = 0.0
		"tube/light":
			_ball("iron", p, 0.42)
			_spike("iron", p - g * 0.1, p - g * 0.6, 0.3)
			fx.spark(p - g * 0.5, -g * 1.2 + Vector3(0, 0.6, 0), 0.7, 0.6, SMOKE, 1)
			fx.line(11, p - g * 1.4, p - g * 0.4, 0.3, EMBER)
			light = 0.7
		"dart/light":
			fx.line(18, p - g * 0.3, p + g * 0.45, 0.08, BONE, 0.9)
			fx.line(18, p - g * 0.42, p - g * 0.22, 0.2, POISON)
			if _rng.randf() < 0.5:
				fx.spark(p, Vector3(0, -0.2, 0), 0.4, 0.07, POISON, 0, 6.0)
			light = 0.0
		"flushot/light":                      # a syringe, half full
			fx.line(18, p - g * 0.34, p + g * 0.12, 0.17, BONE)
			fx.line(18, p - g * 0.2, p + g * 0.12, 0.12, ACID)
			fx.line(18, p + g * 0.12, p + g * 0.42, 0.045, STEEL, 0.8)
			light = 0.0
		"sprayer/light":                      # only mist
			fx.spark(p + Vector3(_r(), _r(), _r()) * 0.2, g * _r(1.0, 3.0) + Vector3(0, _r(-0.2, 0.5), 0), 0.5, _r(0.5, 0.9), Color(BONE.darkened(0.35), 0.3), 1, 0.0, 1.0)
			if _rng.randf() < 0.4:
				fx.spark(p, g * 2.0, 0.3, 0.07, BONE, 0, 2.0)
			light = 0.0
		"needle/light":
			fx.line(18, p - g * 0.6, p + g * 0.9, 0.07, BONE, 0.9)
			var was := p - g * 0.6
			for i in 3:                       # and the thread behind it
				var q := p - g * (1.4 + i * 0.8) + Vector3(0, 0.13 * sin(t * 25.0 + i * 1.7), 0)
				fx.line(18, was, q, 0.045, WAX.lightened(0.2))
				was = q
			light = 0.0
		"wand/light", "wand/spark":           # a small star with a tail
			var k := 1.0 if s.what == "light" else 0.8
			fx.glow(2, p, 0.95 * k, 0.95 * k, ICE)
			fx.line(11, p - g * 1.4 * k, p, 0.24 * k, ICE)
			fx.spark(p, Vector3(_r(), _r(), _r()) * 0.5, 0.35, 0.2, ICE, 3)
			light = 0.5
		"shard/light", "shard/chip":          # splinters, never the same way up
			var a := t * 7.0 + odd
			var up := Vector3(-d.y * cos(a), sin(a), d.x * cos(a)) * 0.12
			_spike("ice", p - g * 0.32, p + g * 0.5 + up, 0.2)
			fx.line(11, p - g * 0.9, p, 0.16, Color(ICE, 0.7))
			light = 0.3
		"storm/light":
			fx.glow(2, p, 1.2, 1.2, LIGHTNING)
			for i in 2:
				_jag(p, p + Vector3(_r(), _r(), _r()).normalized() * 0.9 - g * 0.4, 0.13, LIGHTNING, 0.2)
			light = 1.2
		"icicle/light", "icicle/huge":        # a spear of ice. Held back, as long as a man
			var k := 0.45 if s.what == "light" else 0.55 + 0.75 * float(s.get("size", 0.0))
			_spike("ice", p - g * 1.0 * k, p + g * 1.7 * k, 0.62 * k)
			_spike("ice", p - g * 0.7 * k, p - g * 0.1 * k + Vector3(-d.y, 0.8, d.x) * 0.5 * k, 0.3 * k)
			_spike("ice", p - g * 0.7 * k, p - g * 0.1 * k + Vector3(d.y, 0.5, -d.x) * 0.5 * k, 0.3 * k)
			fx.line(11, p - g * 3.4 * k, p, 1.1 * k, Color(ICE, 0.6))
			fx.spark(p - g * 0.6, Vector3(_r(), _r(0, 1.2), _r()), 0.5, 0.12 + 0.1 * k, ICE, 0 if _rng.randf() < 0.6 else 3, 4.0)
		"fan/wind":
			fx.play(at - d * 0.9, 2.0, float(s.dir), 1.0, 0.05, {"shape": 6, "r": 1.3, "half_a": 0.7, "col": SILVER, "style": 1, "soft": 0.45})
			fx.spark(p + Vector3(-d.y, 0, d.x) * _r(-0.8, 0.8), g * 8.0, 0.18, 0.2, Color(SILVER, 0.6), 2)
			if _rng.randf() < 0.3:
				fx.dust(at, 1, 0.8)
			light = 0.0
		_:
			return false
	if light > 0.0:
		fx.decal(at, Vector2(3.0, 2.2) * (0.6 + 0.4 * light), Color(c, 0.3 * minf(1.0, light)), 1)
		if light >= 0.5:
			_view._wants.append({"id": "s%d" % s.id, "at": at, "h": 1.2, "c": c, "e": 1.7 * light, "r": 6.0, "w": 1.6 * light})
	else:
		fx.decal(at, Vector2(0.9, 0.6), Color(0, 0, 0, 0.35), 0)
	return true


## A blade out of the hand, flat and turning
func _turning(id: String, pid: int, at: Vector2, fast: float, k: float) -> void:
	var a: float = _view.fx.now * fast
	item(id, pid, Vector3(at.x, 1.0, at.y), Vector3(cos(a), 0, sin(a)), Vector3(-sin(a), 0, cos(a)), k, true)
	_view.fx.decal(at, Vector2(1.4, 1.0), Color(0, 0, 0, 0.4), 0)
	_away["%d/%s" % [pid, id]] = true


# ---- what lies there ----

func zone(z: Dictionary, i: int) -> void:
	var fx: Node3D = _view.fx
	var id := String(z.id)
	var at := Vector2(z.x, z.y)
	var pid := int(z.get("cid", 0))
	var r := float(z.r)
	var left := float(z.left)
	var age := maxf(0.0, float(z.get("life", left)) - left)
	var up := clampf(minf(age * 6.0, left * 4.0), 0.0, 1.0)      # it comes and it goes
	var t: float = fx.now
	var dir := float(z.get("dir", 0.0))
	var d := Vector2.from_angle(dir)
	var c := col(id)
	var delta: float = _clock
	var lamp := 0.0
	match id + "/" + String(z.what):
		"spear/flag":                         # the spear itself in the ground, the company's cloth on it
			item(id, pid, v3(at, 1.0 + 0.1 * (1.0 - up)), Vector3(0.05, 1.0, 0), Vector3.LEFT, 1.0)
			fx.line(18, v3(at, 0.0), v3(at, 0.6), 0.1, Color(0.32, 0.2, 0.12))
			var cloth: Color = _view._color_of(pid)
			for k in 4:
				var x := 0.12 + k * 0.3
				var wave := 0.09 * sin(t * 7.0 - k * 1.1)
				fx.line(18, v3(at, 1.95) + Vector3(x, wave, 0.04), v3(at, 1.95) + Vector3(x + 0.33, 0.09 * sin(t * 7.0 - (k + 1) * 1.1), 0.04), 0.62 - k * 0.09, Color(cloth, 1.0).darkened(0.25))
			fx.mark(at, r + 0.4, 0.0, 0.07, {"shape": 12, "r": r, "col": GOLD, "fade": 0.28 * up})
			fx.decal(at, Vector2(1.0, 0.7), Color(0, 0, 0, 0.6), 0)
			fx.decal(at, Vector2.ONE * r * 1.6, Color(GOLD, 0.06 * up), 1)
			if _rng.randf() < delta * 8.0:
				var p := at + Vector2.from_angle(_r(-PI, PI)) * r * _rng.randf()
				fx.spark(v3(p, 0.1), Vector3(0, 1.2, 0), 0.9, 0.08, GOLD, 0, -0.3)
			lamp = 1.2
		"edge/rift":                          # a cut that has not happened yet
			var s := d.orthogonal() * (0.7 + 0.5 * age)
			fx.line(12, v3(at - s, 0.7), v3(at + s, 1.5), 0.18 + 0.06 * sin(t * 30.0), VIOLET, 0.25)
			if _rng.randf() < delta * 20.0:
				fx.spark(v3(at + s * _r(), 1.1), Vector3(0, 0.6, 0), 0.4, 0.09, VIOLET, 0)
			lamp = 0.8
		"edge/tear":                          # the wound in the world: black inside, bright at its lips
			var a := at - d * r
			var b := at + d * r
			var n := 7
			var was := a
			for k in range(1, n + 1):
				var q := a.lerp(b, float(k) / n)
				var wide := sin(PI * (k - 0.5) / n) * up
				var off := d.orthogonal() * 0.16 * sin(k * 2.3 + t * 3.0) if k < n else Vector2.ZERO
				fx.line(18, v3(was, 0.9), v3(q + off, 0.9), 0.55 * wide, Color(0.05, 0.0, 0.1))
				fx.line(13, v3(was, 0.9), v3(q + off, 0.9), 1.3 * wide, VIOLET, 0.45)
				was = q + off
			for k in 2:
				var side := d.orthogonal() * (1.0 if _rng.randf() < 0.5 else -1.0)
				var from := v3(at + d * r * _r() + side * _r(1.2, 2.6), _r(0.1, 1.4))
				fx.spark(from, Vector3(-side.x, 0.1, -side.y) * 4.0, 0.4, 0.12, VIOLET, 2)
			lamp = 2.0
		"returner/circle":                    # it goes round and round there, and nothing gets by
			for k in 2:
				var a := t * 11.0 + PI * k
				var p := at + Vector2.from_angle(a) * r * 0.72
				if k == 0:
					_turning(id, pid, p, 30.0, 1.0)
				fx.line(11, v3(at + Vector2.from_angle(a - 0.7) * r * 0.72), v3(p), 0.34, Color(BONE, 0.7 if k == 0 else 0.3))
			fx.play(at, r + 0.3, t * 11.0, 1.05, 0.05, {"shape": 6, "r": r, "half_a": 2.2, "col": BONE, "style": 1, "soft": 0.35})
			fx.mark(at, r + 0.3, 0.0, 0.07, {"shape": 12, "r": r, "col": BONE, "fade": 0.2 * up})
			Audio.cue("swing", at, 1.6)
		"contract/tie":
			var pts: Array[Vector3] = []
			for fid: int in z.get("fids", []):
				var f: RefCounted = _view.foes.get(fid)
				if f:
					pts.append(v3(f.at, f.top * 0.55))
			if pts.size() == 2:
				var mid := pts[0].lerp(pts[1], 0.5) - Vector3(0, 0.25, 0)
				fx.line(15, pts[0], mid, 0.36, WAX.lightened(0.1), 0.7)
				fx.line(15, mid, pts[1], 0.36, WAX.lightened(0.1), 0.7)
				_paper(mid + Vector3(0, -0.05, 0.05), 0.6, 0.72, 0.08 * sin(t * 3.0), 1.0, 0.3)
		"bar/drop":                           # one bar of gold, as big as a desk
			var k := clampf(1.0 - left / maxf(0.05, float(z.get("life", 0.6))), 0.0, 1.0)
			fx.mark(at, r * 2.0 + 0.4, 0.0, 0.08, {"shape": 14, "r": r, "col": GOLD, "p": k})
			fx.decal(at, Vector2(3.6, 2.4) * k, Color(0, 0, 0, 0.7 * k), 0)
			_put(_shape("box"), _stuff("gold"), Vector3(at.x, 0.45 + 13.0 * (1.0 - k * k), at.y), Basis(Vector3.UP, 0.4 + (1.0 - k) * 2.0).scaled_local(Vector3(3.0, 0.9, 1.5)))
			fx.line(11, v3(at, 13.0 * (1.0 - k * k) + 6.0), v3(at, 13.0 * (1.0 - k * k) + 1.0), 1.6, Color(GOLD, 0.35))
			lamp = 1.5 * k
		"launcher/parcel":                    # a parcel with a clock in it. Nobody ordered it
			var beat := fposmod(t * (1.5 if left > 2.0 else 5.0), 1.0) < 0.3
			var f: RefCounted = _view.foes.get(int(z.get("stick", 0)))
			var h: float = f.top * 0.6 if f else 0.24
			var p := Vector3(at.x, h, at.y + (0.45 if f else 0.0))
			_put(_shape("box"), _stuff("iron"), p, Basis(Vector3.UP, 0.5).scaled_local(Vector3(0.66, 0.44, 0.5)))
			_paper(p + Vector3(0, 0.06, 0.36), 0.36, 0.24, 0.0, 1.0)
			if beat:
				fx.glow(2, p + Vector3(0, 0.36, 0.1), 0.8, 0.8, EMBER)
			fx.mark(at, r + 0.4, 0.0, 0.07, {"shape": 12, "r": r, "col": EMBER, "fade": (0.32 if beat else 0.12) * up})
			lamp = 0.9 if beat else 0.2
		"flamer/patch":
			fx.decal(at, Vector2(r * 2.4, r * 1.9), Color(0.02, 0.015, 0.01, 0.7 * up), 0)
			fx.decal(at, Vector2.ONE * r * 2.6, Color(FIRE, (0.5 + 0.15 * sin(t * 13.0 + at.x)) * up), 1)
			for k in 2:
				if _rng.randf() < delta * 16.0:
					var p := at + Vector2(_r(), _r() * 0.8) * r * 0.75
					_fire(v3(p, 0.1), Vector3(_r() * 0.3, _r(0.8, 2.0), 0), 0.5, _r(0.3, 0.6))
			lamp = 0.9
		"cannon/gate", "cannon/foot":         # a hole he shoots into, and the hole it comes out of
			var far: bool = z.what == "gate"
			var h := 1.1 if far else 0.0
			if far:                           # stands upright
				fx.glow(2, v3(at, h), 2.2 * up, 2.4 * up, Color(VIOLET, 0.55))
				_put(_shape("ball"), _stuff("void"), v3(at, h), Basis.from_scale(Vector3(1.25, 1.35, 0.12) * up))
				for k in 9:
					var a := TAU * k / 9.0 + t * 1.6
					var e := Vector3(cos(a) * 0.72, sin(a) * 0.74, 0.12) * up
					var q := Vector3(cos(a + 0.55) * 0.72, sin(a + 0.55) * 0.74, 0.12) * up
					fx.line(13, v3(at, h) + e, v3(at, h) + q, 0.34, VIOLET, 0.15)
			else:
				fx.mark(at, r + 0.6, t, 0.07, {"shape": 13, "r": r, "col": VIOLET, "fade": 0.8 * up})
			if _rng.randf() < delta * 14.0:
				var a := Vector2.from_angle(_r(-PI, PI))
				fx.spark(v3(at + a * r, h + _r(0.0, 0.8)), Vector3(-a.x, 0.3, -a.y) * 1.5, 0.5, 0.1, VIOLET, 0)
			lamp = 1.6 if far else 0.8
		"magnet/poles":                       # lines of force, and scrap that rides on them
			at = _of(pid, at)
			for k in 6:
				var a := t * (3.2 if k % 2 else -2.6) + TAU * k / 6.0
				var tilt := 0.6 * sin(k * 1.9)
				var q := Vector3(at.x + cos(a) * r * 0.62, 1.1 + tilt * sin(a), at.y + sin(a) * r * 0.5)
				var b := Basis(Vector3(0.3, 1, 0.2).normalized(), t * 6.0 + k)
				_put(_shape("box") if k % 2 else _shape("disc"), _stuff("steel" if k % 3 else "iron"), q, b.scaled_local(Vector3(0.34, 0.22, 0.12) if k % 2 else Vector3(0.36, 1.0, 0.36)))
			fx.mark(at, r + 0.4, t * 2.0, 0.07, {"shape": 11, "r": r, "col": SILVER, "fade": 0.5 * up})
		"arc/fence":                          # two rods, and what jumps between them
			var a := at - d * r
			var b := at + d * r
			for p: Vector2 in [a, b]:
				fx.line(18, v3(p, 0.0), v3(p, 1.7 * up), 0.16, BRASS)
				fx.glow(2, v3(p, 1.75 * up), 0.6, 0.6, LIGHTNING)
				fx.decal(p, Vector2(0.8, 0.5), Color(0, 0, 0, 0.6), 0)
			if up >= 1.0 or _rng.randf() < 0.5:
				_jag(v3(a, 1.55), v3(b, 1.55), 0.16, LIGHTNING, 0.22)
				if fposmod(t * 9.0, 1.0) < 0.6:
					_jag(v3(a, 0.75), v3(b, 0.75), 0.13, LIGHTNING, 0.3)
			if _rng.randf() < delta * 14.0:
				fx.spark(v3(a.lerp(b, _rng.randf()), _r(0.4, 1.6)), Vector3(_r(), -0.5, _r()), 0.35, 0.09, LIGHTNING, 2, 6.0)
			fx.beam(a, dir, r * 2.0, 1.2, Color(LIGHTNING, 0.25))
			lamp = 1.6
		"spiker/row":
			var n := maxi(2, int(r * 2.0 / 0.62))
			for k in n:
				var p := at - d * r + d * (k + 0.5) * r * 2.0 / n + d.orthogonal() * (0.24 if k % 2 else -0.24)
				var grow := clampf(age * 9.0 - k * 0.5, 0.0, 1.0) * clampf(left * 4.0, 0.0, 1.0)
				if grow > 0.0:
					_spike("iron", Vector3(p.x, -0.05, p.y), Vector3(p.x + d.x * 0.22, (1.0 + 0.25 * sin(k * 2.7)) * grow, p.y + d.y * 0.22), 0.34, "spike")
			fx.decal(at, Vector2(absf(d.x) * r * 2.0 + 1.0, absf(d.y) * r * 2.0 + 1.0), Color(0, 0, 0, 0.4 * up), 0)
		"tube/post":                          # stood up on its foot, it goes on without him
			item(id, pid, v3(at, 0.42), Vector3(0.12, 1.0, 0.0), Vector3.LEFT, 1.25)
			for k: float in [-1.0, 1.0]:
				fx.line(18, v3(at + Vector2(k * 0.42, 0.18), 0.0), v3(at, 0.85), 0.08, IRON.lightened(0.2))
			fx.decal(at, Vector2(1.3, 0.8), Color(0, 0, 0, 0.65), 0)
			fx.mark(at, 1.0, 0.0, 0.07, {"shape": 17, "r": 0.8, "width": 0.12, "col": EMBER, "p": clampf(left / maxf(0.1, float(z.get("life", 4.8))), 0, 1), "fade": 0.7})
			lamp = 0.4
		"sprayer/cloud":                      # sleep, hanging in the air
			for k in 2:
				if _rng.randf() < delta * 22.0:
					var p := at + Vector2.from_angle(_r(-PI, PI)) * r * sqrt(_rng.randf()) * 0.85
					fx.spark(v3(p, _r(0.2, 1.4)), Vector3(_r() * 0.3, 0.15, _r() * 0.2), 1.3, _r(1.4, 2.4), Color(BONE.darkened(0.45), 0.22 * up), 1)
			if _rng.randf() < delta * 5.0:
				var p := at + Vector2(_r(), _r() * 0.7) * r * 0.7
				fx.spark(v3(p, 0.8), Vector3(_r() * 0.2, 0.7, 0), 1.3, 0.24, BONE, 3, -0.1)
			fx.mark(at, r + 0.3, 0.0, 0.07, {"shape": 12, "r": r, "col": BONE, "fade": 0.18 * up})
		"heart/link":                         # a vessel from one to the other, and the blood that runs along it
			var a := _of(pid, at)
			var b := _of(int(z.get("to", pid)), a)
			var beat := pow(maxf(0.0, cos(fposmod(float(_view._state.get("t", t)), 0.8) / 0.8 * TAU)), 4.0)
			if a.distance_to(b) > 0.6:
				var mid := v3(a.lerp(b, 0.5), 1.0 + 0.2 * sin(t * 2.0))
				fx.line(18, v3(a, 1.2), mid, 0.15 + 0.08 * beat, BLOOD.lightened(0.1))
				fx.line(18, mid, v3(b, 1.2), 0.15 + 0.08 * beat, BLOOD.lightened(0.1))
				for k in 3:
					var q := fposmod(t * 0.9 + k / 3.0, 1.0)
					fx.glow(2, v3(a, 1.2).lerp(mid, q * 2.0) if q < 0.5 else mid.lerp(v3(b, 1.2), q * 2.0 - 1.0), 0.45, 0.45, Color(0.85, 0.08, 0.08))
			else:
				fx.mark(a, 1.5, 0.0, 0.07, {"shape": 11, "r": 1.1 + 0.12 * beat, "col": Color(0.8, 0.06, 0.08), "fade": 0.4 + 0.5 * beat})
			for p: Vector2 in [a, b]:
				fx.decal(p, Vector2(2.2, 1.6) * (1.0 + 0.2 * beat), Color(0.7, 0.04, 0.05, 0.25 + 0.4 * beat), 1)
		"drip/stand":                         # the stand in the ground; stay by it
			item(id, pid, v3(at, 1.0), Vector3(0.03, 1.0, 0), Vector3.LEFT, 1.0)
			fx.mark(at, r + 0.4, t * 0.5, 0.07, {"shape": 11, "r": r, "col": BONE, "fade": 0.6 * up})
			fx.decal(at, Vector2.ONE * r * 2.0, Color(BONE, 0.2 * up), 1)
			fx.decal(at, Vector2(0.9, 0.6), Color(0, 0, 0, 0.6), 0)
			if fposmod(t, 0.5) < delta:
				fx.spark(v3(at + Vector2(0.25, 0.0), 1.7), Vector3.ZERO, 0.6, 0.12, BLOOD, 0, 9.0)
				fx.ring(at, r, 0.45, Color(BONE, 0.3))
			for p: Dictionary in _view._state.get("fighters", {}).values():      # a line to everybody it reaches
				var q := Vector2(p.x, p.y)
				if q.distance_to(at) <= r + 0.4:
					fx.line(18, v3(at, 1.9), v3(q, 1.3), 0.05, BLOOD.lightened(0.1))
			lamp = 0.9
		"wand/rune":                          # a letter of light that shoots by itself
			var p := v3(at, 1.5 + 0.1 * sin(t * 3.0))
			for k in 5:                       # a star drawn in one line
				var a := t * 1.4 + TAU * k * 2.0 / 5.0
				var b := t * 1.4 + TAU * (k + 1) * 2.0 / 5.0
				fx.line(10, p + Vector3(cos(a), sin(a), 0) * 0.52 * up, p + Vector3(cos(b), sin(b), 0) * 0.52 * up, 0.1, ICE, 1.0)
			fx.glow(2, p, 1.0, 1.0, Color(ICE, 0.45))
			fx.glow(1, p, 1.35 * up, 1.35 * up, Color(ICE, 0.5), 1.0)
			fx.decal(at, Vector2(2.2, 1.6), Color(ICE, 0.35 * up), 1)
			if _rng.randf() < delta * 8.0:
				fx.spark(p + Vector3(_r(), _r(), 0) * 0.6, Vector3(0, -0.6, 0), 0.6, 0.16, ICE, 3)
			lamp = 1.4
		"icicle/wall":                        # where the spear of ice broke, ice stands across the way
			var across := d.orthogonal()
			for k in 7:
				var x := (k - 3) / 3.0
				var p := at + across * x * r + d * 0.14 * sin(k * 2.1)
				var tall := (1.9 - 0.7 * absf(x) + 0.25 * sin(k * 3.7)) * clampf(age * 8.0 - absf(x), 0.0, 1.0) * clampf(left * 5.0, 0.0, 1.0)
				if tall > 0.05:
					_spike("ice", Vector3(p.x, -0.1, p.y), Vector3(p.x + across.x * x * 0.4, tall, p.y + across.y * x * 0.4), 0.62)
			fx.decal(at, Vector2(absf(across.x) * r * 2.0 + 1.2, absf(across.y) * r * 2.0 + 1.2), Color(ICE, 0.35 * up), 1)
			if _rng.randf() < delta * 6.0:
				fx.spark(v3(at + across * r * _r(), _r(0.4, 1.6)), Vector3.ZERO, 0.4, 0.22, ICE, 3)
			lamp = 0.8
		"globe/storm":                        # it snows round him, and only there
			at = _of(pid, at)
			for k in 3:
				if _rng.randf() < delta * 40.0:
					var a := _r(-PI, PI)
					var q := at + Vector2.from_angle(a) * r * sqrt(_rng.randf())
					var way := (q - at).orthogonal() * 1.7
					fx.spark(v3(q, _r(0.3, 2.4)), Vector3(way.x, -0.5, way.y), 0.6, 0.1, Color.WHITE if k else ICE, 0)
			fx.play(at, r + 0.2, t * 4.0, 1.0, 0.05, {"shape": 6, "r": r, "half_a": 1.6, "col": ICE, "style": 1, "soft": 0.25})
			fx.mark(at, r + 0.3, 0.0, 0.07, {"shape": 12, "r": r, "col": ICE, "fade": 0.2 * up})
			lamp = 1.0
		"stormorb/orb":                       # a small thundercloud in a ball
			var p := v3(at, 1.7 + 0.12 * sin(t * 2.6))
			_ball("iron", p, 0.5 * up)
			if _rng.randf() < delta * 26.0:
				fx.spark(p + Vector3(_r() * 0.45, _r() * 0.25, _r() * 0.3), Vector3(_r() * 0.3, 0.05, 0), 0.7, _r(0.6, 0.95), Color(0.045, 0.05, 0.075, 0.7), 1)
			fx.glow(2, p, 1.3, 1.3, Color(LIGHTNING, 0.12 + 0.5 * float(_rng.randf() < 0.12)))
			for k in 2:
				if _rng.randf() < 0.4:
					_jag(p, p + Vector3(_r(), _r(), _r() * 0.3).normalized() * 0.75, 0.1, LIGHTNING, 0.12)
			fx.decal(at, Vector2(0.9, 0.6), Color(0, 0, 0, 0.5), 0)
			fx.decal(at, Vector2(2.6, 1.9), Color(LIGHTNING, 0.25), 1)
			lamp = 1.4
		"mace/crystal":                       # one of its own that broke off. Walk over it
			var h := 0.35 + 0.08 * sin(t * 3.0 + at.x)
			for k in 3:
				var a := TAU * k / 3.0 + t * 1.2
				_spike("ice", v3(at, h - 0.25), v3(at, h) + Vector3(cos(a) * 0.2, 0.3 + 0.12 * k, sin(a) * 0.2), 0.26 * up)
			fx.glow(2, v3(at, h), 0.9, 0.9, Color(ICE, 0.4 * up))
			fx.decal(at, Vector2(1.6, 1.2), Color(ICE, 0.4 * up), 1)
			if _rng.randf() < delta * 3.0:
				fx.spark(v3(at, h), Vector3(0, 0.8, 0), 0.8, 0.18, ICE, 3)
		"scythe/trail":                       # a cold breath along the way he went
			var n := maxi(2, int(r * 2.0 / 0.9))
			for k in n:
				var p := at - d * r + d * (k + 0.5) * r * 2.0 / n
				fx.decal(p, Vector2(2.0, 1.5), Color(SILVER, 0.22 * up), 1)
				if _rng.randf() < delta * 5.0:
					fx.spark(v3(p + Vector2(_r(), _r()) * 0.5, 0.25), Vector3(_r() * 0.3, 0.25, _r() * 0.2), 1.1, _r(0.9, 1.5), Color(SILVER.darkened(0.3), 0.22 * up), 1)
				if _rng.randf() < delta * 2.0:
					fx.spark(v3(p + Vector2(_r(), _r()) * 0.6, _r(0.1, 0.8)), Vector3(0, 0.3, 0), 0.6, 0.18, ICE, 3)
			lamp = 0.6
		_:
			return
	if lamp > 0.0:
		_view._wants.append({"id": "z%d" % i, "at": at, "h": 1.5, "c": c, "e": 1.8 * lamp * up, "r": 7.0, "w": 1.5 * lamp})


# ---- what sticks to a creature ----

func _marks(fid: int, own: Dictionary) -> void:
	var f: RefCounted = _view.foes.get(fid)
	if f == null or f.gone > 0.0:
		return
	var fx: Node3D = _view.fx
	var at: Vector2 = f.at
	var top: float = f.top
	var t: float = fx.now
	var delta := _clock
	for id: String in own:
		var n := float(own[id])
		match id:
			"scales":                         # weighed, and not yet judged
				var p := v3(at, top + 0.55)
				var tip := 0.14 * sin(t * 2.0 + fid)
				fx.line(18, p - Vector3(0.42, -tip, 0), p + Vector3(0.42, -tip, 0), 0.07, GOLD)
				fx.line(18, p - Vector3(0, 0.3, 0), p + Vector3(0, 0.1, 0), 0.07, GOLD)
				for x: float in [-1.0, 1.0]:
					var end := p + Vector3(x * 0.42, -x * tip, 0)
					fx.line(18, end, end + Vector3(-0.15, -0.28, 0), 0.035, GOLD)
					fx.line(18, end, end + Vector3(0.15, -0.28, 0), 0.035, GOLD)
					fx.line(18, end + Vector3(-0.19, -0.3, 0), end + Vector3(0.19, -0.3, 0), 0.1, GOLD)
			"cards":
				for i in int(n):
					var p := _spot(at, fid, i)
					_paper(p, 0.3, 0.2, i * 1.3 + 0.4, 1.0, i)
			"writ":
				var p := _spot(at, fid, 0)
				fx.line(18, p + Vector3(-0.7, 0.35, 0.05), p, 0.11, BONE, 0.7)
				_paper(p + Vector3(-0.18, -0.12, 0.08), 0.42, 0.56, 0.06 * sin(t * 4.0), 1.0, 0.5)
			"ball":                           # the spot that was foreseen
				var p := v3(at, top * 0.6) + Vector3(0, 0, 0.3)
				var s := 0.5 + 0.06 * sin(t * 6.0)
				fx.glow(1, p, s * 1.5, s * 1.5, Color(GOLD, 0.45), 1.0)
				for k in 4:
					var a := t * 1.2 + TAU * k / 4.0
					fx.line(18, p + Vector3(cos(a), sin(a), 0) * s * 0.55, p + Vector3(cos(a), sin(a), 0) * s * 1.05, 0.08, GOLD, 0.8)
			"ledger":                         # its debts, one under the other
				for i in int(n):
					_paper(v3(at, top * 0.78 - (i % 5) * 0.21) + Vector3(-0.18 + 0.36 * (i / 5) + 0.05 * sin(i * 2.0 + t * 2.0), 0, 0.3 + i * 0.01), 0.36, 0.26, 0.15 * sin(i * 3.1), float(i % 2), i)
			"wrench":                         # its plates hang loose
				if _rng.randf() < delta * 5.0:
					fx.spark(v3(at + Vector2(_r(), 0) * 0.5, top * _r(0.4, 0.8)), Vector3(_r(), 1.0, 0.5), 0.6, 0.14, BRASS, 0, 11.0)
				fx.glow(4, v3(at, top * 0.5) + Vector3(0, 0, 0.25), top * 0.75, top * 1.05, Color(BRASS, 0.35), 1.0)
			"watch":
				fx.glow(19, v3(at, top * 0.55) + Vector3(0, 0, 0.4), 1.5, 1.5, Color(GOLD, 0.75), fposmod(t * 0.5, 1.0))
				fx.decal(at, Vector2(2.6, 2.0), Color(GOLD, 0.35), 1)
			"rivet":
				for i in int(n):
					var p := _spot(at, fid, i)
					fx.line(18, p, p + Vector3(0.0, 0.11, 0.02), 0.13, EMBER if fposmod(t * 1.3 + i * 0.17, 1.0) < 0.25 else BRASS.darkened(0.3))
			"dart":
				for i in int(n):
					var p := _spot(at, fid, i)
					var x := 1.0 if i % 2 else -1.0
					fx.line(18, p + Vector3(x * 0.4, 0.16, 0), p, 0.06, BONE, 0.6)
					fx.line(18, p + Vector3(x * 0.46, 0.185, 0), p + Vector3(x * 0.3, 0.12, 0), 0.15, POISON)
				if _rng.randf() < delta * (2.0 + n):
					fx.spark(_spot(at, fid, _rng.randi() % maxi(1, int(n))), Vector3(0, 0.7, 0), 0.7, 0.12, POISON, 0, -0.6)
			"flushot":
				if _rng.randf() < delta * 7.0:
					fx.spark(v3(at + Vector2(_r() * 0.3, 0), top * 0.85), Vector3(_r() * 0.4, 0.1, 0.4), 0.7, 0.09, ACID, 0, 5.0)
				if fposmod(t + fid * 0.3, 1.4) < delta:
					fx.spark(v3(at, top * 0.95), Vector3(_r() * 0.4, 0.5, 0.3), 0.9, 0.7, Color(ACID.darkened(0.5), 0.35), 1)
			"vials":                          # it is being eaten
				if _rng.randf() < delta * 14.0:
					fx.spark(v3(at + Vector2(_r() * 0.45, 0), top * _r(0.2, 0.9)), Vector3(0, -0.2, 0.2), 0.6, _r(0.08, 0.15), ACID, 0, 4.0)
				if _rng.randf() < delta * 5.0:
					fx.spark(v3(at + Vector2(_r() * 0.4, 0), top * 0.8), Vector3(0, 0.8, 0), 0.9, 0.7, Color(ACID.darkened(0.6), 0.35), 1)
			"bonesaw":
				if n >= 90.0:                 # what is missing doesn't stop
					if _rng.randf() < delta * 22.0:
						fx.spark(v3(at + Vector2(top * 0.2, 0), top * 0.6), Vector3(_r(0.5, 1.6), 0.6, 0.3), 0.6, 0.12, BLOOD, 0, 9.0)
				else:
					for i in int(n):
						var p := v3(at, top * (0.42 + 0.05 * i)) + Vector3(0, 0, 0.35)
						fx.line(12, p + Vector3(-0.3, 0.12, 0), p + Vector3(0.3, -0.12, 0), 0.1, BLOOD.lightened(0.15), 0.2)
			"shard":
				for i in int(n):
					var p := _spot(at, fid, i)
					var a := i * 2.4
					fx.line(18, p, p + Vector3(cos(a) * 0.34, 0.18 + 0.12 * sin(a), 0.1), 0.15, ICE, 0.9)


# ---- the frame ----

## Called before shots and zones are drawn
func step(state: Dictionary, delta: float) -> void:
	_clock = delta
	_props_n = 0
	_away.clear()
	var fx: Node3D = _view.fx
	for i in range(_soon.size() - 1, -1, -1):
		_soon[i].t -= delta
		if _soon[i].t <= 0.0:
			var go: Callable = _soon[i].do
			_soon.remove_at(i)
			go.call()
	for i in range(_flying.size() - 1, -1, -1):
		var f := _flying[i]
		f.t += delta
		if f.t >= f.life:
			_flying.remove_at(i)
			continue
		var k: float = f.t / f.life
		var q: Vector2 = (f.from as Vector2).lerp(f.to, k)
		var p := v3(q, 1.2 * (1.0 - k) + float(f.high) * 4.0 * k * (1.0 - k) + 0.15)
		if f.what == "bomb":
			_ball("iron", p, 0.42)
			fx.glow(2, p + Vector3(0, 0.25, 0), 0.6, 0.6, EMBER)
			fx.spark(p, Vector3(_r() * 0.4, 0.4, 0), 0.4, 0.12, EMBER, 0, 3.0)
			fx.spark(p, Vector3.ZERO, 0.5, 0.4, SMOKE, 1)
			fx.mark(f.to, 1.9, 0.0, 0.08, {"shape": 12, "r": 1.5, "col": EMBER, "fade": 0.08 + 0.3 * k})
		elif f.what == "gavel":               # a gavel as big as a door. It has just come down, and goes up again
			var along := Vector3(-0.75, -0.66 + 0.9 * k * k, 0.15).normalized()
			var big: float = f.spin
			item("gavel", int(f.pid), v3(q, 0.35 + 2.4 * k * k) - along * 0.66 * big, along, Vector3(along.y, -along.x, 0), big)
			continue
		else:
			var a: float = f.t * float(f.spin)
			fx.line(18, p - Vector3(cos(a), sin(a), 0) * 0.2, p + Vector3(cos(a), sin(a), 0) * 0.2, 0.2, f.c)
			fx.glow(2, p, 0.6, 0.6, Color(f.c, 0.6))
		fx.decal(q, Vector2(0.7, 0.5), Color(0, 0, 0, 0.4), 0)
	for i in range(_tugs.size() - 1, -1, -1):
		var g := _tugs[i]
		g.t += delta
		if g.t >= g.life:
			_tugs.remove_at(i)
			continue
		var f: RefCounted = _view.foes.get(int(g.fid))
		var there: Vector2 = f.at if f else g.at
		var a := v3(_of(g.pid, g.a), 1.15)
		var b := v3(there, _top(int(g.fid)) * 0.5)
		if int(g.kind) == 15:
			fx.line(15, a, b, 0.42, g.c, 0.6)
			fx.glow(2, b, 0.8, 0.8, Color(g.c, 0.6))
		else:                                 # the live cable: wound round it, and it glows
			_jag(a, b, 0.15, g.c, 0.15)
			for k in 3:
				var h := _top(int(g.fid)) * (0.25 + 0.22 * k)
				fx.line(10, v3(there + Vector2(-0.55, 0), h), v3(there + Vector2(0.55, 0.2), h + 0.16), 0.16, g.c, 1.0)
	for fid: int in state.get("foes", {}):
		var own: Variant = state.foes[fid].get("own")
		if own is Dictionary and not own.is_empty() and state.foes[fid].act != "dead" and _view.here_too(Vector2(state.foes[fid].x, state.foes[fid].y)):
			_marks(fid, own)


## Called after them
func finish() -> void:
	for i in range(_props_n, _props.size()):
		if is_instance_valid(_props[i]):
			_props[i].visible = false
