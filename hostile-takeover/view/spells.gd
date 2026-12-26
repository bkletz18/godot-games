extends Node3D
## The spells as you see them (6.2), for every player alike. world_view.gd calls it: begin() and finish() round the frame, zone() and shot() for what is
## in the state, cast() and the rest for events. Everything here is drawn with a handful of draws: one for the ground, one for fire, smoke and light,
## one for each solid shape in use. Nothing is made while playing, so the first cast costs no more than the tenth.
## The look: black ink, bone and chrome, and one colour for each class.

const Shapes := preload("spell_shapes.gd")
const Rules := preload("res://combat/spells.gd")
const T := Rules.T
const BONE := Color(0.93, 0.90, 0.82)
const WAX := Color(0.90, 0.07, 0.09)
const GOLD := Color(1.0, 0.74, 0.22)
const FIRE := Color(1.0, 0.42, 0.08)
const LIME := Color(0.80, 1.0, 0.25)
const GREEN := Color(0.35, 1.0, 0.65)
const BLOOD := Color(1.0, 0.10, 0.16)
const ICE := Color(0.46, 0.78, 1.0)
const SMOKE := Color(0.46, 0.45, 0.47)
const OF_CLASS := {"blade": BONE, "gun": GOLD, "blast": FIRE, "engineer": LIME, "medic": GREEN, "mage": ICE}
const INKS := 620                      # cards in the air at once, over all spells
const FLATS := 96
const SOLIDS := {"sword": 24, "shard": 220, "splinter": 110, "coin": 48, "rock": 130, "mine": 24, "coil": 14, "magnet": 6, "bullet": 110, "horns": 6, "canopy": 6, "stamp": 12, "plate": 32, "ball": 24,
	"gun": 24, "bomb": 48, "plane": 4, "pod": 4, "cross": 24, "crescent": 16, "head": 3, "jaw": 3, "rib": 90, "wing": 6, "wingtip": 6, "leg": 12, "fluke": 3}
const MOST := 1000                      # things that play by themselves
const ROW := 20                        # floats: 12 transform, 4 colour, 4 custom
enum {SMOKE_K, BLAST_K, FLAME_K, STAR_K, SHELL_K, GLOW_K, CANDLE_K, CROSS_K, ROLL_K, JET_K, CAP_K, SPRAY_K, MUZZLE_K, WINGS_K, CUT_K, BOLT_K = 20, HELIX_K, BRUSH_K, TAIL_K, STREAK_K, WALL_K = 30, CURTAIN_K}
enum {SCORCH, FROST, PULSE, FILINGS, SEAL, CHART, TEAR, GAS, SNOW, TARGET, FIELD, SPLASH}
enum {CHROME, ICY, GILT, EMBER, GHOST}

var now := 0.0                         # the clock of fx: it stops with a hit
var _view: Node3D
var _rng := RandomNumberGenerator.new()
var _low := PackedFloat32Array()       # smoke, under the rest
var _top := PackedFloat32Array()
var _flat := PackedFloat32Array()
var _ink := MultiMesh.new()
var _ground := MultiMesh.new()
var _solid := {}                       # shape -> {"mm","buf","n"}
var _mats: Array[ShaderMaterial] = []
var _plays: Array[Dictionary] = []     # {"what","born","life", ...}
var _zones := {}                       # what a zone showed so far: key -> {"age","born","seen","at","kind","n","done"}
var _warm := 4                         # frames in which every shape is drawn once, far too small to see
var _bolts: Array = []                 # where fire bolts were last: [place, time]
var _hit := {}                         # pid -> when their ward was struck last
var _walls: Array = []                 # where a firewall was struck last: [place, time]
var _charge := {}                      # pid -> seconds until the next thread of light into the hand
var _shot_seen := {}                   # shot id -> time, for tails that are laid as they go


func _init(view: Node3D) -> void:
	_view = view
	_rng.seed = 5
	var quad := QuadMesh.new()
	_add(_ink, quad, preload("spell_ink.gdshader"), INKS, 5)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	plane.subdivide_width = 13
	plane.subdivide_depth = 13
	_add(_ground, plane, preload("spell_ground.gdshader"), FLATS, -1)
	var chrome := ShaderMaterial.new()
	chrome.shader = preload("spell_chrome.gdshader")
	_mats.append(chrome)
	for id: String in SOLIDS:
		var mm := MultiMesh.new()
		_add(mm, Shapes.of(id), null, SOLIDS[id], 0, chrome)
		_solid[id] = {"mm": mm, "buf": PackedFloat32Array(), "n": 0}


func _add(mm: MultiMesh, mesh: Mesh, shader: Shader, most: int, order: int, mat: ShaderMaterial = null) -> void:
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = most
	mm.visible_instance_count = 0
	if mat == null:
		mat = ShaderMaterial.new()
		mat.shader = shader
		mat.render_priority = order
		_mats.append(mat)
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ViewFx.wide(n)
	add_child(n)


func set_stretch(s: float) -> void:
	for m in _mats:
		m.set_shader_parameter("stretch", s)


## A new game, or through the portal
func clear() -> void:
	_plays.clear()
	_zones.clear()
	_bolts.clear()
	_walls.clear()
	_hit.clear()
	_shot_seen.clear()


# ---- the parts: each of these draws one thing in this frame ----

static func _row(b: Basis, at: Vector3, c: Color, k: float, p: float, s: float, x: float) -> PackedFloat32Array:
	return PackedFloat32Array([b.x.x, b.y.x, b.z.x, at.x, b.x.y, b.y.y, b.z.y, at.y, b.x.z, b.y.z, b.z.z, at.z, c.r, c.g, c.b, c.a, k, p, s, x])


## An upright card, at = its middle
func card(kind: int, at: Vector3, w: float, h: float, c: Color, p := 0.0, s := 0.0, x := 0.0) -> void:
	var row := _row(Basis(Vector3(w, 0, 0), Vector3(0, h, 0), Vector3(0, 0, 1)), at, c, kind, p, s, x)
	if kind == SMOKE_K or (kind == ROLL_K and p > 0.62):      # what has burnt out lies behind what still burns
		_low.append_array(row)
	else:
		_top.append_array(row)


## A card from a to b. For the kinds from WALL_K on: standing on that line, w high
func line(kind: int, a: Vector3, b: Vector3, w: float, c: Color, p := 0.0, s := 0.0, x := 0.0) -> void:
	var up := Vector3(0, w, 0)
	_top.append_array(_row(Basis(b - a, up, Vector3(0, 0, 1)), (a + b) * 0.5, c, kind, p, s, x))


## Something flat on the ground, r metres in radius
func flat(kind: int, at: Vector2, r: float, c: Color, p := 0.0, s := 0.0, dir := 0.0) -> void:
	var wide := r * (3.7 if kind == TARGET else 2.5)
	_flat.append_array(_row(Basis(Vector3.UP, -dir) * Basis.from_scale(Vector3(wide, 1, wide)), Vector3(at.x, 0.05, at.y), c, kind, p, s, r))


## A solid thing. gone: 0 whole .. 1 dissolved
func solid(id: String, b: Basis, at: Vector3, c: Color, finish := CHROME, glow := 0.0, gone := 0.0, s := 0.0) -> void:
	var d: Dictionary = _solid[id]
	if d.n < SOLIDS[id] and gone < 1.0:
		d.n += 1
		d.buf.append_array(_row(b, at, c, finish, glow, gone, s))


static func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


## A basis whose y looks along way
static func _along(way: Vector3, size: float, turn := 0.0) -> Basis:
	var y := way.normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.98 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y)) * Basis(Vector3.UP, turn) * Basis.from_scale(Vector3.ONE * size)


static func _r(i: float, s: float) -> float:       # the same number every time
	return fposmod(sin(i * 12.9898 + s * 78.233) * 43758.5453, 1.0)


func _light(id: String, at: Vector2, c: Color, e: float, r: float, h := 1.5) -> void:
	_view._wants.append({"id": id, "at": at, "h": h, "c": c, "e": e, "r": r, "w": 2.4})


# ---- things that play by themselves ----

func _play(e: Dictionary, wait := 0.0) -> void:
	if _plays.size() < MOST:
		e.born = now + wait
		_plays.append(e)


## Left on the ground for life seconds
func leave(kind: int, at: Vector2, r: float, life: float, c: Color, wait := 0.0, dir := 0.0) -> void:
	_play({"what": "flat", "k": kind, "at": at, "r": r, "life": life, "c": c, "s": _rng.randf(), "dir": dir}, wait)


## An upright card that flies on and grows. from, to: its size at the start and the end
func puff(kind: int, at: Vector3, way: Vector3, from: float, to: float, life: float, c: Color, wait := 0.0, x := 0.0) -> void:
	_play({"what": "card", "k": kind, "at": at, "way": way, "from": from, "to": to, "life": life, "c": c, "s": _rng.randf(), "x": x}, wait)


func streak(kind: int, a: Vector3, b: Vector3, w: float, life: float, c: Color, wait := 0.0, x := 0.0) -> void:
	_play({"what": "line", "k": kind, "a": a, "b": b, "w": w, "life": life, "c": c, "s": _rng.randf(), "x": x}, wait)


## A solid piece thrown off: falls, bounces once or twice, dissolves
func chunk(id: String, at: Vector3, way: Vector3, size: float, life: float, c: Color, finish := CHROME, glow := 0.0, wait := 0.0, pull := 14.0) -> void:
	_play({"what": "chunk", "id": id, "at": at, "way": way, "size": size, "life": life, "c": c, "f": finish, "g": glow, "pull": pull, "s": _rng.randf() * 9.0, "axis": Vector3(_rng.randf() - 0.5, _rng.randf() - 0.5, _rng.randf() - 0.5).normalized()}, wait)


## A crystal that shoots out of the ground, stands and dissolves
func grow(at: Vector2, lean: Vector2, high: float, thick: float, life: float, c: Color, wait := 0.0) -> void:
	_play({"what": "grow", "at": at, "way": Vector3(lean.x, 1.0, lean.y), "high": high, "thick": thick, "life": life, "c": c, "s": _rng.randf() * 9.0}, wait)


func _one(e: Dictionary, age: float) -> void:
	var k: float = age / e.life
	match e.what:
		"flat":
			flat(e.k, e.at, e.r, e.c, k, e.s, e.dir)
		"card":
			var slow := (1.0 - exp(-3.0 * age)) / 3.0
			var size: float = lerpf(e.from, e.to, 1.0 - pow(1.0 - k, 3.0))
			var c: Color = e.c
			if e.k == GLOW_K or e.k == CROSS_K or e.k == CANDLE_K:
				c.a *= minf(1.0, (1.0 - k) * 2.0)
			card(e.k, e.at + e.way * slow, size * (0.55 if e.k == CANDLE_K else 1.0), size, c, k, e.s, e.x)
		"line":
			line(e.k, e.a, e.b, e.w, e.c, k, e.s, e.x)
		"chunk":
			var p: Vector3 = e.at + e.way * age
			p.y -= 0.5 * e.pull * age * age
			var turn: float = age * (9.0 + e.s)
			if e.pull > 0.0 and p.y < 0.08:                   # one hop, then it lies
				var hit: float = (e.way.y + sqrt(maxf(0.0, e.way.y * e.way.y + 2.0 * e.pull * (e.at.y - 0.08)))) / e.pull
				var t: float = age - hit
				var up: float = (e.pull * hit - e.way.y) * 0.32
				var air: float = minf(t, 2.0 * up / e.pull)
				p = e.at + e.way * (hit + air * 0.45)
				p.y = maxf(0.08, 0.08 + up * air - 0.5 * e.pull * air * air)
				turn = (hit + air) * (9.0 + e.s)
			solid(e.id, Basis(e.axis, turn) * Basis.from_scale(Vector3.ONE * e.size), p, e.c, e.f, e.g * (1.0 - k), smoothstep(0.7, 1.0, k), e.s)
		"comet":                               # a burning piece that flies in a bow and draws fire and smoke behind it
			var way: Vector3 = e.way - Vector3(0, 13.0 * age, 0)
			var p5: Vector3 = e.at + e.way * age - Vector3(0, 6.5 * age * age, 0)
			if p5.y > 0.05:
				var g: Vector3 = way.normalized()
				line(TAIL_K, p5 - g * minf(2.6 * e.size / 0.3, way.length() * minf(age, 0.22)), p5 + g * 0.15, 0.55 * e.size / 0.3 * (1.0 - 0.5 * k), e.c, 0.15 + 0.5 * k, e.s)
				solid("rock", Basis(e.axis, age * 11.0) * Basis.from_scale(Vector3.ONE * e.size), p5, e.c, EMBER, 1.5 * (1.0 - k), 0.0, e.s)
			elif not e.has("down"):
				e.down = true
				puff(ROLL_K, Vector3(p5.x, 0.25, p5.z), Vector3(0, 0.6, 0), e.size * 1.6, e.size * 3.4, 0.45, e.c)
				leave(SCORCH, Vector2(p5.x, p5.z), e.size * 2.2, 1.8, e.c)
		"burn":                                # fire that stays on the ground for a while
			var hot: float = minf(1.0, age * 7.0) * minf(1.0, (1.0 - k) * 2.2)
			var tall: float = e.size * (0.8 + 0.2 * sin(now * 9.0 + e.s * 40.0))
			card(FLAME_K, _v3(e.at, tall * 0.42), e.size * 0.95, tall * 1.15, e.c, hot, e.s)
		"grow":
			var up := minf(1.0, age * 14.0) * (1.0 + 0.18 * exp(-age * 9.0) * sin(age * 40.0))
			var b := _along(e.way, 1.0, e.s) * Basis.from_scale(Vector3(e.thick, e.high * up, e.thick))
			if age < 0.12 and e.s < 3.0 and not e.has("out"):      # it throws up what lay there
				e.out = true
				puff(SPRAY_K, _v3(e.at, 0.4), Vector3.ZERO, e.high * 0.9, e.high * 1.5, 0.35, e.c)
			solid("shard", b, _v3(e.at, -0.05), e.c, ICY, 0.5 * exp(-age * 5.0), smoothstep(0.72, 1.0, k), e.s)
		"blade":                               # the great sword once it stands in the ground
			solid("sword", _along(e.way, e.size, 0.35), _v3(e.at, -0.45) + Vector3(sin(age * 60.0) * 0.07 * exp(-age * 9.0), 0, 0), BONE, CHROME, 0.9 * exp(-age * 4.0), smoothstep(0.55, 1.0, k), 0.0)
		"fly":                                 # goes from a to b, solid
			solid(e.id, _along(e.b - e.a, e.size, age * 12.0), e.a.lerp(e.b, k), e.c, e.f, e.g, 0.0, 1.0)
		"canopy":                              # opens with a jerk, is torn upwards
			var open := minf(1.0, age * 7.0)
			var wide: float = e.size * (0.25 + 0.75 * open + 0.12 * sin(age * 26.0) * exp(-age * 6.0))
			var high: float = 0.9 + 3.2 * k * k
			solid("canopy", Basis(Vector3(0.1, 1, 0).normalized(), 0.3 + k) * Basis.from_scale(Vector3(wide, e.size * (0.8 + 0.3 * open) * 0.62, wide)), _v3(e.at, high), Color(0.16, 0.11, 0.08), GILT, 0.0, smoothstep(0.55, 1.0, k), 0.0)
		"horns":
			var up2 := 1.0 - pow(1.0 - minf(1.0, k * 2.2), 3.0)
			var v: RefCounted = _view.fighters.get(e.pid)
			var p2: Vector2 = v.at if v else e.at
			solid("horns", Basis.from_scale(Vector3.ONE * (0.8 + 1.5 * up2)), _v3(p2 + Vector2(0, 0.05), 1.0 + 1.5 * up2), GOLD, GILT, 1.0 - k, smoothstep(0.6, 1.0, k), 2.0)
		"cross":                               # rises over the medic, turning, and dissolves
			var rise := 1.0 - pow(1.0 - minf(1.0, k * 2.0), 3.0)
			solid("cross", Basis(Vector3.UP, (1.0 - rise) * 4.0 + 0.45 * sin(age * 2.2)) * Basis.from_scale(Vector3.ONE * e.size * (0.3 + 0.7 * rise)), _v3(e.at, 0.8 + 2.2 * rise), e.c, CHROME, 0.35 + 0.6 * (1.0 - k), smoothstep(0.6, 1.0, k), 1.0)
		"wings":                               # spread behind the cross and fade
			var open2 := 1.0 - pow(1.0 - minf(1.0, k * 2.4), 3.0)
			card(WINGS_K, _v3(e.at, 1.0 + 1.9 * open2) - Vector3(0, 0, 0.3), e.size, e.size, e.c, open2, 0.0, 1.1 * minf(1.0, (1.0 - k) * 2.2))
		"ring":                                # a curtain of light that runs outwards
			var far: float = e.r * (1.0 - pow(1.0 - k, 2.0))
			for i in 12:
				var p3: Vector2 = e.at + Vector2.from_angle(i * TAU / 12.0) * far
				var p4: Vector2 = e.at + Vector2.from_angle((i + 1) * TAU / 12.0) * far
				line(CURTAIN_K, _v3(p3 if p3.x < p4.x else p4), _v3(p4 if p3.x < p4.x else p3), 2.4 * (1.0 - 0.5 * k), Color(e.c, 0.9 * (1.0 - k)), 1.0 - k, _r(i, e.r))
		"stamp":                               # comes down on whoever is held
			var fall := minf(1.0, age / 0.1)
			var y: float = lerpf(5.0, e.top, fall * fall) + maxf(0.0, age - 0.28) * 7.0
			solid("stamp", Basis(Vector3.UP, 0.2) * Basis.from_scale(Vector3.ONE * e.size), _v3(e.at, y), WAX, CHROME, 0.4, smoothstep(0.6, 1.0, k), 0.0)


# ---- shared scenes ----

## A blast worth the name. how: what kind of blast it is. "" lets the place choose, so no two beside each other are the same:
## "ball" rolls outwards, "tower" throws the earth straight up, "burn" splashes low and wide and goes on burning, "air" bursts over the ground and rains
## fire, "crackle" is many small ones, "cap" is the big one with a mushroom over it
const BLASTS := ["ball", "tower", "air", "burn", "crackle"]

func blast(at: Vector2, r: float, c := FIRE, stones := true, how := "", wait := 0.0) -> void:
	if how == "":
		how = BLASTS[int(absf(at.x * 1.7 + at.y * 2.3)) % 4]
	var fx: Node3D = _view.fx
	var mid := _v3(at, 0.5 + r * 0.16)
	var pale := c.lerp(Color(1.0, 0.92, 0.75), 0.75)
	var soot := Color(SMOKE.lerp(c, 0.06), 0.85)
	puff(STAR_K, mid + Vector3(0, 0.2, 0.5), Vector3.ZERO, r * 2.2, r * 3.0, 0.20, pale, wait)
	puff(SPRAY_K, mid + Vector3(0, 0.1, 0.4), Vector3.ZERO, r * 2.6, r * 3.4, _rng.randf_range(0.5, 0.7), c, wait)
	leave(TEAR, at, r * 1.25, 0.45, c, wait)
	leave(SCORCH, at, r * 0.95, 3.2 + r * 0.3, c, wait)
	var turn := _rng.randf() * TAU
	match how:
		"tower":
			puff(JET_K, _v3(at, r * 0.95), Vector3.ZERO, r * 2.2, r * 2.6, 0.85, c, wait)
			puff(JET_K, _v3(at + Vector2(r * 0.12, 0.05), r * 0.62), Vector3.ZERO, r * 1.5, r * 1.8, 0.65, pale.lerp(c, 0.5), wait + 0.04)
			for i in 4:                            # fire that climbs in it, each a little later and higher
				puff(ROLL_K, _v3(at + Vector2(_rng.randf_range(-0.12, 0.12) * r, 0.05), 0.3 + i * r * 0.30), Vector3(0, r * 0.9, 0), r * (0.75 - i * 0.10), r * (1.15 - i * 0.12), 0.62 + i * 0.08, c, wait + i * 0.05)
			for i in 6:                            # dust runs out over the ground
				var g := Vector3(cos(turn + i * TAU / 6.0), 0.08, sin(turn + i * TAU / 6.0) * 0.8)
				puff(SMOKE_K, _v3(at, 0.3) + g * r * 0.3, g * r * 2.2, r * 0.35, r * 0.85, 0.9, Color(0.40, 0.35, 0.32, 0.75), wait + 0.05)
			puff(SMOKE_K, _v3(at, r * 1.3), Vector3(0.3, r * 0.6, 0), r * 0.7, r * 1.5, 1.3, soot, wait + 0.25)
		"burn":
			for i in 7:
				var a := turn + i * TAU / 7.0
				var g := Vector3(cos(a), 0.10, sin(a) * 0.85)
				puff(ROLL_K, _v3(at, 0.35) + g * r * 0.15, g * r * 2.0, r * 0.45, r * _rng.randf_range(0.75, 1.0), _rng.randf_range(0.45, 0.65), c, wait + i * 0.012, 0.45)
				_play({"what": "burn", "at": at + Vector2(g.x, g.z) * r * _rng.randf_range(0.35, 0.95), "size": r * _rng.randf_range(0.26, 0.50), "life": _rng.randf_range(0.9, 2.0), "c": c, "s": _rng.randf()}, wait + 0.10 + i * 0.02)
			_play({"what": "burn", "at": at, "size": r * 0.75, "life": 1.7, "c": c, "s": _rng.randf()}, wait + 0.08)
			for i in 4:
				puff(SMOKE_K, _v3(at + Vector2(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.4, 0.2)) * r, 0.8), Vector3(0.4, 2.6, 0), r * 0.4, r * 1.0, 1.2, soot, wait + 0.25 + i * 0.18)
		"air":
			var up := _v3(at, 1.2 + r * 0.45)
			puff(ROLL_K, up, Vector3(0, 0.6, 0), r * 0.9, r * 1.55, 0.6, c, wait)
			for i in 5:
				var a := turn + i * TAU / 5.0
				var g := Vector3(cos(a), sin(a) * 0.8, 0.05)
				puff(ROLL_K, up + g * r * 0.30, g * r * 1.1, r * 0.4, r * 0.75, _rng.randf_range(0.4, 0.6), c, wait + 0.02 * i)
			for i in 8:                            # and it rains fire
				var a := turn + i * TAU / 8.0
				_play({"what": "comet", "at": up, "way": Vector3(cos(a) * r * _rng.randf_range(0.9, 1.7), _rng.randf_range(2.0, 5.5), sin(a) * r * _rng.randf_range(0.7, 1.3)), "size": _rng.randf_range(0.16, 0.28), "life": 1.3, "c": c, "s": _rng.randf() * 9.0, "axis": Vector3(0.3, 0.8, 0.5).normalized()}, wait)
			puff(SMOKE_K, up, Vector3(0.4, 1.4, 0), r * 0.8, r * 1.7, 1.2, soot, wait + 0.15)
		"crackle":
			puff(ROLL_K, mid, Vector3(0, r * 0.4, 0), r * 0.55, r * 1.05, 0.5, c, wait)
			for i in 8:
				var a := turn + i * 2.4
				var p := at + Vector2(cos(a), sin(a) * 0.85) * r * sqrt((i + 0.6) / 8.0) * 0.95
				var when := wait + 0.04 + i * 0.05
				var high := _rng.randf_range(0.3, 0.3 + r * 0.45)
				puff(ROLL_K, _v3(p, high), Vector3(0, 0.9, 0), r * 0.16, r * _rng.randf_range(0.38, 0.55), 0.38, c if i % 3 else pale.lerp(c, 0.4), when)
				puff(SPRAY_K, _v3(p, high) + Vector3(0, 0, 0.3), Vector3.ZERO, r * 0.7, r * 1.1, 0.4, pale, when)
				puff(STAR_K, _v3(p, high) + Vector3(0, 0, 0.3), Vector3.ZERO, r * 0.5, r * 0.8, 0.14, pale, when)
				if i % 2:
					puff(SMOKE_K, _v3(p, high + 0.2), Vector3(0, 1.8, 0), r * 0.2, r * 0.55, 0.8, soot, when + 0.12)
		"cap":
			puff(CAP_K, _v3(at, r * 0.85), Vector3(0, r * 0.25, 0), r * 1.8, r * 2.5, 1.5, c, wait)
			for i in 9:
				var a := turn + i * TAU / 9.0
				var g := Vector3(cos(a), 0.06, sin(a) * 0.85)
				puff(ROLL_K, _v3(at, 0.35) + g * r * 0.3, g * r * 2.6, r * 0.4, r * 0.8, _rng.randf_range(0.45, 0.65), c, wait + 0.02, 0.35)
				puff(SMOKE_K, _v3(at, 0.3) + g * r * 0.5, g * r * 3.2, r * 0.4, r * 0.95, 1.1, Color(0.38, 0.34, 0.32, 0.7), wait + 0.08)
			for i in 6:
				var a := turn + i * TAU / 6.0
				_play({"what": "comet", "at": mid, "way": Vector3(cos(a) * r * 1.6, _rng.randf_range(7.0, 11.0), sin(a) * r * 1.2), "size": _rng.randf_range(0.22, 0.36), "life": 1.9, "c": c, "s": _rng.randf() * 9.0, "axis": Vector3(0.6, 0.6, 0.5).normalized()}, wait)
			leave(TEAR, at, r * 2.4, 0.7, BONE, wait + 0.05)
		_:                                         # ball
			var n := 4 + int(r * 1.2)
			for i in n:
				var a := turn + i * TAU / n
				var out := Vector3(cos(a), 0.30 + _rng.randf() * 0.45, sin(a) * 0.8)
				puff(ROLL_K, mid + out * r * 0.18, out * r * 1.6, r * 0.5, r * _rng.randf_range(0.85, 1.15), _rng.randf_range(0.55, 0.85), c, wait + i * 0.012)
			puff(ROLL_K, mid + Vector3(0, 0.1, 0.1), Vector3(0, r * 0.9, 0), r * 0.9, r * 1.7, 0.8, c, wait)
			for i in 3:
				puff(SMOKE_K, mid + Vector3((i - 1) * r * 0.4, 0.3, 0), Vector3((i - 1) * 0.6, 1.2 + r * 0.45, 0), r * 0.45, r * 1.1, _rng.randf_range(0.9, 1.3), soot, wait + 0.22 + i * 0.05)
			for i in 3:
				var a := turn + i * TAU / 3.0
				_play({"what": "comet", "at": mid, "way": Vector3(cos(a) * r * 1.3, _rng.randf_range(5.0, 7.5), sin(a) * r), "size": _rng.randf_range(0.14, 0.24), "life": 1.2, "c": c, "s": _rng.randf() * 9.0, "axis": Vector3(0.3, 0.8, 0.5).normalized()}, wait)
	if stones:
		for i in 3 + int(r * (3.4 if how == "tower" else 2.0)):
			var a := _rng.randf() * TAU
			var v := _rng.randf_range(1.2, 2.6) * (1.0 + r * 0.5)
			chunk("rock", _v3(at, 0.4), Vector3(cos(a) * v, _rng.randf_range(4.0, 7.5) + r * (1.5 if how == "tower" else 0.6), sin(a) * v), _rng.randf_range(0.10, 0.28) * (0.7 + r * 0.2), _rng.randf_range(0.9, 1.5), c, EMBER, 1.0, wait)
	fx.burst(at, 0.6, int(6 + r * 3.0), 6.0 + r * 1.8, 0.5, 0.10, pale, 2, 9.0)
	_view.flash(at, 1.6, c, 7.0 + r, r * 2.4 + 5.0, 0.45)


func _papers(at: Vector2, n: int, speed: float) -> void:
	for i in n:
		var a := _rng.randf() * TAU
		_view.fx.spark(_v3(at, _rng.randf_range(0.6, 1.6)), Vector3(cos(a) * speed, _rng.randf_range(1.0, 3.0), sin(a) * speed), _rng.randf_range(0.7, 1.3), _rng.randf_range(0.22, 0.4), BONE, 4, 3.0, 1.6)


## Ice bursts apart
func _shatter(at: Vector2, high: float, n: int, speed: float, size := 0.4) -> void:
	for i in n:
		var a := _rng.randf() * TAU
		var v := speed * _rng.randf_range(0.4, 1.0)
		chunk("splinter", _v3(at, high), Vector3(cos(a) * v, _rng.randf_range(1.5, 5.0), sin(a) * v), size * _rng.randf_range(0.5, 1.2), _rng.randf_range(0.5, 0.9), ICE, ICY, 0.6)


# ---- events ----

## The "cast" event. own: it is mine
func cast(id: String, pid: int, at: Vector2, dir: float, to: Vector2, own: bool, near: float) -> void:
	var fx: Node3D = _view.fx
	var g := Vector2.from_angle(dir)
	var hand := _v3(at + g * 0.7, 1.15)
	var c: Color = OF_CLASS.get(String(Gear.SPELLS.get(id, {}).get("klass", "")), ICE)
	var kick := 0.15
	puff(STAR_K, hand + Vector3(0, 0, 0.2), Vector3.ZERO, 1.4, 2.2, 0.2, c)
	match id:
		"injunction":
			_papers(at + g * 0.6, 5, 2.0)
			leave(SEAL, at, 1.3, 0.5, WAX)
			streak(BRUSH_K, hand - _v3(g) * 0.6, hand + _v3(g) * 2.2, 0.9, 0.3, BONE)
			puff(CUT_K, hand + _v3(g) * 0.7, _v3(g) * 3.0, 1.6, 2.3, 0.32, WAX)
		"blades":
			leave(SEAL, at, 2.5, 0.8, BONE)
			fx.burst(at, 0.8, 16, 6.0, 0.4, 0.11, BONE, 2)
			for i in 4:                        # they are drawn, one after the other
				var a := i * TAU / 4.0 + 0.4
				puff(CUT_K, _v3(at + Vector2(cos(a), sin(a) * 0.7) * 1.7, 1.0), Vector3(cos(a), 0.3, sin(a)) * 2.0, 1.4, 2.2, 0.36, BONE if i % 2 else WAX, i * 0.05)
			_view.flash(at, 1.4, BONE, 4.0, 9.0, 0.35)
			kick = 0.2
		"verdict":
			streak(BRUSH_K, _v3(at, 1.4), _v3(at, 5.5), 0.8, 0.35, BONE)
			_papers(at, 6, 1.4)
			puff(SPRAY_K, _v3(at, 1.6), Vector3(0, 2.0, 0), 1.4, 2.6, 0.5, BONE)
		"coins":
			for i in 3:
				streak(STREAK_K, hand, hand + _v3(g.rotated((i - 1) * 0.25)) * 2.6, 0.4, 0.16, GOLD)
			puff(MUZZLE_K, hand + _v3(g) * 0.5, Vector3.ZERO, 1.6, 2.3, 0.15, GOLD)
			puff(SPRAY_K, hand + _v3(g) * 0.8, _v3(g) * 5.0, 1.2, 2.2, 0.4, GOLD)
			fx.burst(at + g * 0.8, 1.1, 7, 6.0, 0.6, 0.18, GOLD, 5, 12.0, g)
			_view.flash(at + g, 1.3, GOLD, 4.0, 7.0, 0.2)
			kick = 0.2
		"smoke":
			_toss_smoke(at, to)
		"bull":
			_play({"what": "horns", "pid": pid, "at": at, "life": 1.15})
			_play({"what": "flat", "k": CHART, "at": at, "r": 2.3, "life": 1.2, "c": GOLD, "s": 1.0, "dir": 0.0})
			leave(TEAR, at, 3.4, 0.5, GOLD)
			for i in 9:                        # candles that climb, all round
				var a := i * TAU / 9.0
				puff(CANDLE_K, _v3(at + Vector2(cos(a), sin(a) * 0.8) * 1.7, 0.4), Vector3(0, 3.0 + i * 0.7, 0), 0.5, 1.3, 0.9, GOLD, i * 0.03, 1.0)
			fx.burst(at, 0.6, 18, 6.0, 1.0, 0.18, GOLD, 5, 11.0)
			_view.flash(at, 1.8, GOLD, 7.0, 11.0, 0.6)
			kick = 0.35
		"crash":
			streak(STREAK_K, hand, _v3(at + g, 8.0), 0.6, 0.25, GOLD)
			leave(TARGET, to, T.crash_r, 0.35, GOLD)
		"bolt":
			for i in 3:
				puff(ROLL_K, hand, _v3(g.rotated((i - 1) * 0.5)) * 3.0, 0.5, 1.1, 0.25, FIRE)
			puff(MUZZLE_K, hand + _v3(g) * 0.4, Vector3.ZERO, 1.7, 2.5, 0.16, FIRE)
			puff(SPRAY_K, hand + _v3(g) * 0.6, _v3(g) * 4.0, 1.2, 2.2, 0.4, FIRE)
			_view.flash(at + g, 1.3, FIRE, 4.0, 7.0, 0.2)
		"mines":
			for i in int(T.mines):
				_play({"what": "fly", "id": "mine", "a": hand, "b": _v3(to + Vector2.from_angle(dir + TAU * i / T.mines) * 1.3, 0.1), "size": 0.7, "c": WAX, "f": CHROME, "g": 0.2, "life": 0.14})
			kick = 0.2
		"shock":
			_play({"what": "canopy", "at": at, "size": 2.0, "life": 0.8})
			leave(TEAR, at, T.shock_r * 1.15, 0.5, GOLD)
			leave(TEAR, at, T.shock_r * 0.8, 0.4, FIRE, 0.07)
			leave(SCORCH, at, 2.2, 1.6, FIRE)
			for i in 6:                        # earth jumps up all round
				var q := at + Vector2(cos(i * TAU / 6.0), sin(i * TAU / 6.0) * 0.85) * T.shock_r * 0.62
				puff(JET_K, _v3(q, 0.75), Vector3.ZERO, 1.3, 1.9, 0.6, FIRE, 0.06)
			for i in 12:
				var a := i * TAU / 12.0
				var out := Vector3(cos(a), 0.12, sin(a) * 0.85)
				puff(SMOKE_K, _v3(at, 0.4) + out * 0.9, out * T.shock_r * 2.6, 0.7, 2.0, 0.65, Color(SMOKE.lightened(0.15), 0.75), 0.03, 0.0)
				if i % 2 == 0:
					puff(ROLL_K, _v3(at, 0.5) + out * 0.6, out * T.shock_r * 2.2, 0.6, 1.3, 0.36, FIRE)
				chunk("rock", _v3(at, 0.2) + out, out * 8.0 + Vector3(0, 3.5, 0), 0.18, 0.9, FIRE, EMBER, 1.0)
			fx.burst(at, 0.8, 14, 9.0, 0.9, 0.18, GOLD, 5, 12.0)
			_view.flash(at, 1.6, FIRE, 9.0, 13.0, 0.4)
			kick = 0.6
		"meteor":
			streak(TAIL_K, _v3(at, 1.6), _v3(at, 9.0), 1.0, 0.3, FIRE)
			_view.flash(at, 1.6, FIRE, 4.0, 8.0, 0.3)
		"chain":
			for i in 5:
				var a := _rng.randf() * TAU
				streak(BOLT_K, hand, hand + Vector3(cos(a), _rng.randf_range(-0.6, 0.9), sin(a)) * 1.2, 0.5, 0.16, LIME)
			kick = 0.2
		"coil":
			_play({"what": "fly", "id": "coil", "a": _v3(to, 9.0), "b": _v3(to, 0.1), "size": -1.1, "c": LIME, "f": CHROME, "g": 0.3, "life": 0.1})
		"barrier":
			streak(BOLT_K, _v3(at, 1.2), _v3(at + g * T.barrier_ahead, 0.4), 0.8, 0.2, LIME)
		"void":
			leave(TEAR, to, 4.5, 0.4, LIME)
			fx.dust(to, 8, 1.2)
			_view.flash(to, 1.8, LIME, 5.0, 10.0, 0.35)
		"heal":
			_play({"what": "wings", "at": at, "size": 3.6, "life": 1.0, "c": GREEN})
			for i in 10:
				var a := i * TAU / 10.0
				puff(CROSS_K, _v3(at + Vector2(cos(a), sin(a) * 0.8) * _rng.randf_range(0.8, 2.6), 0.3), Vector3(0, _rng.randf_range(4.0, 8.0), 0), 0.2, 0.55, _rng.randf_range(0.7, 1.1), GREEN, i * 0.03)
			_view.flash(at, 1.6, GREEN, 5.0, 10.0, 0.6)
		"transfuse":
			var end := _v3(at + g * T.transfuse_len, 1.1)
			streak(HELIX_K, hand, end, 1.25, 0.55, BLOOD)
			puff(STAR_K, hand, Vector3.ZERO, 2.4, 3.0, 0.25, BLOOD)
			for i in 3:
				puff(SPRAY_K, _v3(at + g * (2.5 + i * 2.5), 1.0), Vector3.ZERO, 1.4, 2.4, 0.45, BLOOD, 0.05 * i)
				leave(SPLASH, at + g * (2.5 + i * 2.5) + g.orthogonal() * 0.4, 0.8, 1.4, BLOOD, 0.05 * i)
			for i in 9:                        # drops that run back to the hand
				var p := at + g * _rng.randf_range(2.5, 8.0) + g.orthogonal() * _rng.randf_range(-0.7, 0.7)
				_play({"what": "fly", "id": "ball", "a": _v3(p, _rng.randf_range(0.6, 1.8)), "b": _v3(at, 1.2), "size": 0.13, "c": BLOOD, "f": ICY, "g": 0.8, "life": 0.3 + 0.03 * i}, 0.1 + i * 0.03)
			for i in 4:
				puff(CROSS_K, _v3(at + Vector2(_rng.randf_range(-0.6, 0.6), 0.2), 1.0), Vector3(0, 5.0, 0), 0.2, 0.5, 0.8, GREEN, 0.35 + i * 0.07)
			leave(SPLASH, at + g * T.transfuse_len, 1.2, 1.6, BLOOD)
			_view.flash(at + g * 3.0, 1.3, BLOOD, 6.0, 10.0, 0.4)
			kick = 0.3
		"quarantine":
			_toss_smoke(at, to)
		"lance":
			for i in 7:                        # ice grows along its way as it passes
				var p := at + g * (1.8 + i * 2.1)
				var side := g.orthogonal() * (0.45 if i % 2 else -0.45)
				grow(p + side, side * 0.8 + g * 0.5, _rng.randf_range(0.7, 1.3), 0.9, 0.9 + i * 0.05, ICE, 0.07 + i * 0.085)
				leave(FROST, p, 1.1, 1.5, ICE, 0.05 + i * 0.085)
			puff(MUZZLE_K, hand + _v3(g) * 0.4, Vector3.ZERO, 1.8, 2.6, 0.16, ICE)
			_view.flash(at + g, 1.3, ICE, 5.0, 9.0, 0.25)
			kick = 0.25
		"frost":
			for ring in 3:                     # crystals break out of the ground in three rings, one after the other
				var n: int = [7, 12, 16][ring]
				for i in n:
					var a := (i + _rng.randf() * 0.5) * TAU / n
					var out := Vector2(cos(a), sin(a))
					grow(at + out * (1.5 + ring * 1.45 + _rng.randf() * 0.3), out * 0.75, _rng.randf_range(0.7, 1.1) * (0.9 + ring * 0.32), 1.0 + ring * 0.2, 1.0 + _rng.randf() * 0.35, ICE, ring * 0.075 + _rng.randf() * 0.03)
			leave(TEAR, at, 5.6, 0.45, ICE)
			for i in 8:
				var a := i * TAU / 8.0
				puff(SMOKE_K, _v3(at + Vector2(cos(a), sin(a)) * 1.2, 0.3), Vector3(cos(a) * 7.0, 0.4, sin(a) * 6.0), 0.8, 2.3, 0.8, Color(0.62, 0.74, 0.86, 0.45))
			fx.burst(at, 0.6, 24, 9.0, 0.6, 0.12, ICE, 2, 5.0)
			_view.flash(at, 1.4, ICE, 8.0, 13.0, 0.5)
			kick = 0.4
		"orb":
			leave(FROST, at + g, 1.4, 1.2, ICE)
			_shatter(at + g, 1.1, 6, 3.0, 0.3)
		"blizzard":
			streak(STREAK_K, hand, _v3(at + g, 8.0), 0.7, 0.25, ICE)
			leave(TARGET, to, T.blizzard_r, 0.4, ICE)
	if own:
		_view.shake(kick)


## Something small thrown from the hand that bursts into cloud where it lands
func _toss_smoke(at: Vector2, to: Vector2) -> void:
	_play({"what": "fly", "id": "ball", "a": _v3(at, 1.4), "b": _v3(to, 0.2), "size": 0.35, "c": BONE, "f": CHROME, "g": 0.2, "life": 0.12})


## The Lawyer's Objection: a stroke of ink from where they stood to where they are
func blink(from: Vector2, at: Vector2) -> void:
	var fx: Node3D = _view.fx
	var way := (at - from).normalized()
	streak(BRUSH_K, _v3(from, 1.0), _v3(at + way * 0.5, 1.0), 1.9, 0.38, BONE)
	streak(BRUSH_K, _v3(from, 0.5), _v3(at, 0.5), 0.9, 0.5, WAX, 0.02)
	leave(SPLASH, from, 1.5, 0.9, BONE)
	leave(SPLASH, at, 1.1, 0.6, WAX, 0.03)
	_papers(from, 9, 2.6)
	puff(CUT_K, _v3(from, 1.1), Vector3.ZERO, 2.0, 2.8, 0.40, WAX)
	puff(CUT_K, _v3(at, 1.2) + Vector3(0, 0, 0.4), Vector3.ZERO, 2.2, 3.0, 0.34, BONE, 0.03)
	puff(SMOKE_K, _v3(from, 1.0), Vector3(0, 1.5, 0), 1.3, 2.2, 0.55, Color(0.16, 0.15, 0.17, 0.9))
	puff(STAR_K, _v3(at, 1.3) + Vector3(0, 0, 0.5), Vector3.ZERO, 2.6, 3.4, 0.24, BONE)
	fx.burst(at, 1.0, 12, 7.0, 0.35, 0.12, BONE, 2, 6.0, way)
	_view.flash(at, 1.4, BONE, 4.0, 8.0, 0.2)


## The Medic's ward goes up: four shields fly in and lock
func ward(pid: int, at: Vector2) -> void:
	leave(PULSE, at, 1.7, 0.9, GREEN)
	puff(STAR_K, _v3(at, 1.3) + Vector3(0, 0, 0.6), Vector3.ZERO, 2.6, 3.6, 0.3, Color(0.7, 1.0, 0.9), 0.16)
	_hit[pid] = now + 0.16
	_zones["ward%d" % pid] = {"age": 0.0, "seen": now, "kind": "ward", "at": at}
	_view.flash(at, 1.5, GREEN, 5.0, 9.0, 0.4)


func ward_hit(pid: int, at: Vector2) -> void:
	_hit[pid] = now
	for i in 5:
		var a := _rng.randf() * TAU
		chunk("splinter", _v3(at, 1.3), Vector3(cos(a) * 4.0, _rng.randf_range(1.0, 4.0), sin(a) * 4.0), 0.25, 0.6, GREEN, ICY, 0.8)
	_view.flash(at, 1.5, GREEN, 4.0, 7.0, 0.2)


## The shield as long as it stands. left: 0..1
func shell(pid: int, q: Vector2, left: float, delta: float) -> void:
	var key := "ward%d" % pid
	var e: Dictionary = _zones.get(key, {})
	if e.is_empty():
		e = {"age": 1.0, "seen": now, "kind": "ward", "at": q}
		_zones[key] = e
	e.age += delta
	e.seen = now
	e.at = q
	var struck := clampf(1.0 - (now - float(_hit.get(pid, -9.0))) * 5.0, 0.0, 1.0) if now >= float(_hit.get(pid, -9.0)) else 0.0
	var open := minf(1.0, float(e.age) * 5.0)
	card(SHELL_K, Vector3(q.x, 1.2, q.y + 0.5), 2.7 * open, 2.7 * open, Color(0.42, 1.0, 0.78, 0.55 + 0.35 * left), left, float(pid), struck)
	var far := 1.6 + (1.0 - open) * 3.0 + struck * 0.18
	for i in 4:
		if left < i * 0.25:
			continue                           # one falls away with every quarter it soaked up
		var a := now * 1.5 + i * TAU / 4.0
		var out := Vector2(cos(a), sin(a))
		solid("plate", Basis(Vector3.UP, PI / 2 - a) * Basis.from_scale(Vector3.ONE * 1.05), _v3(q + out * far, 0.95), GREEN, CHROME, 0.1 + struck, 0.0, i)


## Chain lightning. It leaps from one to the next, and each struck one burns with it for a moment
func chain(pts: Array) -> void:
	var fx: Node3D = _view.fx
	for i in pts.size() - 1:
		var a := _v3(pts[i], 1.2 if i == 0 else 0.9)
		var b := _v3(pts[i + 1], 0.9)
		var wait := i * 0.045
		streak(BOLT_K, a, b, 2.0, 0.34, LIME, wait, 1.0)
		streak(BOLT_K, a, b, 1.1, 0.22, Color(0.95, 1.0, 0.8), wait)
		leave(FIELD, pts[i + 1], 1.5, 0.5, LIME, wait)
		puff(STAR_K, b + Vector3(0, 0.1, 0.6), Vector3.ZERO, 1.8, 2.6, 0.2, LIME, wait)
		puff(SPRAY_K, b + Vector3(0, 0.1, 0.5), Vector3.ZERO, 1.6, 2.6, 0.45, LIME, wait)
		for k in 3:
			var q := _rng.randf() * TAU
			streak(BOLT_K, b + Vector3(0, 0.5, 0.3), b + Vector3(cos(q) * 1.2, _rng.randf_range(-0.8, 0.9), sin(q) * 0.8 + 0.3), 0.55, 0.3, LIME, wait + k * 0.05)
		fx.burst(pts[i + 1], 0.9, 6, 6.0, 0.4, 0.1, LIME, 2, 9.0)
		_view.flash(pts[i + 1], 1.4, LIME, 5.0, 8.0, 0.22)


## A coil's own lightning. False: there is no coil there, it is a turret's shot
func zap(at: Vector2, to: Vector2) -> bool:
	for key: String in _zones:
		var e: Dictionary = _zones[key]
		if e.kind == "coil" and e.at.distance_to(at) < 0.3:
			e.zap = now
			streak(BOLT_K, _v3(at, 1.6), _v3(to, 0.9), 1.7, 0.3, LIME, 0.0, 1.0)
			puff(STAR_K, _v3(to, 1.0) + Vector3(0, 0, 0.5), Vector3.ZERO, 1.6, 2.2, 0.18, LIME)
			_view.fx.burst(to, 0.9, 5, 5.0, 0.35, 0.1, LIME, 2, 9.0)
			_view.flash(at, 2.0, LIME, 4.0, 8.0, 0.18)
			Audio.cue("chain", at, 1.25)
			return true
	return false


## A shot dies on the firewall
func wall_hit(at: Vector2) -> void:
	_walls.append([at, now])
	if _walls.size() > 6:
		_walls.pop_front()
	puff(STAR_K, _v3(at, 1.0) + Vector3(0, 0, 0.2), Vector3.ZERO, 1.4, 2.2, 0.2, LIME)
	_view.fx.burst(at, 1.0, 10, 5.0, 0.4, 0.1, LIME, 2, 8.0)
	Audio.cue("fence", at, 1.2)


## The host's "boom" where a spell landed. True: it was one of ours and is drawn
func boom(at: Vector2, r: float, near: float) -> bool:
	for key: String in _zones:
		var e: Dictionary = _zones[key]
		if e.at.distance_to(at) > 0.4 or e.get("done", false):
			continue
		match e.kind:
			"verdict":
				e.done = true
				_verdict(at, r, near)
				return true
			"meteor":
				e.done = true
				blast(at, r, FIRE, true, "cap")
				for i in 5:                            # molten pools round the hole
					var a := i * TAU / 5.0 + 0.4
					_play({"what": "burn", "at": at + Vector2(cos(a), sin(a)) * r * 0.6, "size": 1.2, "life": 2.2, "c": FIRE, "s": _rng.randf()}, 0.3)
				chunk("rock", _v3(at, 0.6), Vector3(-2.2, 5.0, 1.4), 1.0, 2.2, FIRE, EMBER, 1.4)
				chunk("rock", _v3(at, 0.6), Vector3(2.8, 4.2, 0.7), 0.7, 2.0, FIRE, EMBER, 1.4)
				_view.shake(1.1 * near)
				_view.hitstop(0.07 * near)
				return true
			"mines":
				e.done = true
				blast(at, r, WAX.lerp(FIRE, 0.45), true, "tower")
				for i in 5:
					var a := _rng.randf() * TAU
					chunk("splinter", _v3(at, 0.5), Vector3(cos(a) * 6.0, _rng.randf_range(3.0, 7.0), sin(a) * 6.0), 0.35, 0.8, BONE)
				_view.shake(0.4 * near)
				_view.hitstop(0.03 * near)
				return true
	for i in range(_bolts.size() - 1, -1, -1):
		if now - _bolts[i][1] > 0.3:
			_bolts.remove_at(i)
		elif is_equal_approx(r, T.bolt_r) and _bolts[i][0].distance_to(at) < 2.0:
			_bolts.remove_at(i)
			blast(at, r, FIRE, true, "ball" if now * 3.0 - floorf(now * 3.0) < 0.5 else "burn")
			_view.shake(0.3 * near)
			return true
	return false


func _verdict(at: Vector2, r: float, near: float) -> void:
	var fx: Node3D = _view.fx
	_play({"what": "blade", "at": at, "way": Vector3(-0.10, 1.0, 0.0), "size": 4.1, "life": 1.3})
	leave(SEAL, at, r, 1.5, WAX)
	leave(TEAR, at, r * 1.7, 0.5, BONE)
	leave(SPLASH, at, r * 0.9, 1.8, WAX)
	leave(SCORCH, at, r * 0.8, 1.6, BONE)
	puff(STAR_K, _v3(at, 0.9) + Vector3(0, 0, 0.8), Vector3.ZERO, 7.0, 9.0, 0.26, BONE)
	puff(JET_K, _v3(at, r * 0.7), Vector3.ZERO, r * 1.7, r * 2.1, 0.8, WAX)
	puff(SPRAY_K, _v3(at, 0.9) + Vector3(0, 0, 0.7), Vector3.ZERO, r * 2.4, r * 3.2, 0.6, BONE)
	for i in 10:
		var a := i * TAU / 10.0
		var out := Vector3(cos(a), 0.15, sin(a) * 0.85)
		puff(SMOKE_K, _v3(at, 0.3) + out * 0.7, out * r * 2.4, 0.7, 1.9, 0.75, Color(SMOKE, 0.75))
		chunk("rock", _v3(at, 0.3), out * _rng.randf_range(3.0, 6.0) + Vector3(0, _rng.randf_range(4.0, 7.0), 0), _rng.randf_range(0.14, 0.34), 1.2, BONE, CHROME)
	_papers(at, 14, 4.5)
	fx.burst(at, 0.5, 26, 12.0, 0.5, 0.13, BONE, 2, 8.0)
	_view.flash(at, 2.0, BONE, 10.0, 14.0, 0.4)
	_view.shake(0.95 * near)
	_view.hitstop(0.07 * near)


# ---- shots ----

## Draws a player's shot that is a spell. False: it is not one
func shot(s: Dictionary, at: Vector2, delta: float) -> bool:
	var fx: Node3D = _view.fx
	var g := Vector2.from_angle(s.dir)
	var here := _v3(at, 1.05)
	var way := _v3(g)
	var fresh: bool = now - float(_shot_seen.get(s.id, -9.0)) > 0.04
	if fresh:
		_shot_seen[s.id] = now
	match s.kind:
		"bolt":
			_bolts = _bolts.filter(func(b: Array) -> bool: return b[2] != s.id)
			_bolts.append([at, now, s.id])
			line(TAIL_K, here - way * 2.8, here + way * 0.55, 1.5, FIRE, 0.0, float(s.id % 7))
			solid("rock", Basis(Vector3(0.3, 1, 0.2).normalized(), now * 14.0) * Basis.from_scale(Vector3.ONE * 0.42), here, FIRE, EMBER, 1.6, 0.0, s.id)
			if fresh:
				puff(SMOKE_K, here - way * 1.4, Vector3(0, 1.4, 0), 0.4, 0.95, 0.5, Color(SMOKE.darkened(0.4), 0.7))
				fx.spark(here, Vector3(-g.x * 3.0, _rng.randf_range(0.5, 2.5), -g.y * 3.0 + _rng.randf_range(-1, 1)), 0.5, 0.11, FIRE, 0, 8.0)
			fx.decal(at, Vector2(3.8, 3.0), Color(FIRE, 0.7), 1)
			_light("s%d" % s.id, at, FIRE, 3.0, 7.5)
		"lance":
			line(STREAK_K, here - way * 4.4, here + way * 1.1, 1.0, ICE)
			solid("shard", _along(way, 1.0, now * 10.0) * Basis.from_scale(Vector3(1.25, 2.6, 1.25)), here - way * 1.4, ICE, ICY, 0.7, 0.0, 1.0)
			for i in 3:                        # splinters that circle it
				var a := now * 16.0 + i * TAU / 3.0
				var off := (way.cross(Vector3.UP) * cos(a) + Vector3.UP * sin(a)) * 0.42
				solid("splinter", _along(way, 0.5), here - way * (0.9 + 0.3 * i) + off, ICE, ICY, 0.8)
			if fresh:
				_view.fx.spark(here, Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0, 1.5), _rng.randf_range(-1, 1)), 0.6, 0.1, Color.WHITE, 0, 5.0)
			fx.decal(at, Vector2(4.0, 2.8), Color(ICE, 0.55), 1)
			_light("s%d" % s.id, at, ICE, 3.0, 7.5)
		"stamp":
			line(BRUSH_K, here - way * 2.6, here + way * 0.2, 0.8, BONE, 0.15, float(s.id % 7))
			solid("stamp", Basis(way.cross(Vector3.UP), -way, Vector3.UP) * Basis(Vector3.UP, now * 5.0) * Basis.from_scale(Vector3.ONE * 0.72), here, WAX, CHROME, 0.35)
			if fresh:
				fx.spark(here - way * 0.8, Vector3(-g.x * 2.0, 1.0, -g.y * 2.0 + _rng.randf_range(-1, 1)), 0.7, 0.24, BONE, 4, 2.5, 1.5)
			fx.decal(at, Vector2(1.5, 1.0), Color(0, 0, 0, 0.5), 0)
			_light("s%d" % s.id, at, WAX, 1.8, 5.0)
		"coin":
			line(STREAK_K, here - way * 1.9, here + way * 0.2, 0.42, GOLD)
			solid("coin", Basis(Vector3.UP, -float(s.dir)) * Basis(Vector3.BACK, now * 26.0 + s.id) * Basis.from_scale(Vector3.ONE * 0.52), here, GOLD, GILT, 0.35)
			fx.decal(at, Vector2(1.9, 1.4), Color(GOLD, 0.45), 1)
		_:
			return false
	return true


## A shot of a spell is gone: it struck something, or its way was over
func shot_ends(kind: String, at: Vector2) -> bool:
	match kind:
		"coin":
			_view.fx.burst(at, 1.0, 3, 4.0, 0.7, 0.17, GOLD, 5, 13.0)
			puff(STAR_K, _v3(at, 1.0) + Vector3(0, 0, 0.3), Vector3.ZERO, 0.9, 1.4, 0.16, GOLD)
		"lance":
			_shatter(at, 1.0, 9, 5.0, 0.42)
			puff(STAR_K, _v3(at, 1.0), Vector3.ZERO, 1.6, 2.4, 0.2, ICE)
		"stamp":
			_papers(at, 5, 2.5)
		"bolt":
			pass
		_:
			return false
	return true


# ---- creatures and players ----

## Held by the Injunction: sealed, and four chains pull at it
func held(fid: int, v: RefCounted, left: float) -> void:
	var fx: Node3D = _view.fx
	var key := "halt%d" % fid
	var e: Dictionary = _zones.get(key, {})
	var wide: float = clampf(v.top * 0.7, 1.1, 2.4)
	if e.is_empty():
		e = {"kind": "halt", "born": now, "at": v.at, "age": 0.0, "seen": now}
		_zones[key] = e
		_play({"what": "stamp", "at": v.at, "top": v.top, "size": wide * 0.85, "life": 0.55})
		puff(STAR_K, _v3(v.at, v.top) + Vector3(0, 0, 0.6), Vector3.ZERO, 3.0, 4.0, 0.22, WAX, 0.1)
		_papers(v.at, 7, 3.0)
		_view.flash(v.at, 1.6, WAX, 6.0, 8.0, 0.3)
		Audio.cue("slam", v.at, 1.3)
	e.seen = now
	e.at = v.at
	var age: float = now - e.born
	var fade := clampf(left * 4.0, 0.0, 1.0)
	flat(SEAL, v.at, wide * 1.35, Color(WAX, fade), clampf(age * 2.5, 0.0, 1.0), 0.3)
	var taut := clampf(age * 7.0 - 0.6, 0.0, 1.0)
	for i in 4:
		var a := PI / 4 + i * TAU / 4.0
		var foot: Vector2 = v.at + Vector2(cos(a), sin(a) * 0.9) * wide * 1.35
		var on: Vector3 = _v3(v.at + Vector2(0, 0.25), v.top * 0.55)
		fx.line(15, _v3(foot, 0.05), _v3(foot, 0.05).lerp(on, taut), 0.24, Color(0.85, 0.84, 0.82, fade), 0.0)
		solid("splinter", Basis.from_scale(Vector3(0.7, 0.5, 0.7)), _v3(foot, 0.1), BONE, CHROME, 0.0, 1.0 - fade)


## Called for every fighter, every frame
func fighter(v: RefCounted, net: Dictionary, delta: float) -> void:
	if v.down:
		return
	var c: Color = OF_CLASS.get(String(net.get("klass", "")), v.color)
	var bull := float(net.get("bull", 0.0))
	if bull > 0.0:                             # the Bull market
		var k := clampf(bull * 2.0, 0.0, 1.0)
		flat(CHART, v.at, 1.5, Color(GOLD, 0.75 * k), 0.5, 1.0)
		for i in 3:
			var a := now * 3.4 + i * TAU / 3.0
			solid("coin", Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, now * 6.0) * Basis.from_scale(Vector3.ONE * 0.36), _v3(v.at + Vector2(cos(a), sin(a)) * 1.05, 1.1 + 0.25 * sin(now * 3.0 + i * 2.0)), GOLD, GILT, 0.4, 1.0 - k)
		card(GLOW_K, Vector3(v.at.x, 1.1, v.at.y - 0.2), 3.0, 3.4, Color(GOLD, 0.32 * k))
		_charge[v.pid] = float(_charge.get(v.pid, 0.0)) - delta
		if _charge[v.pid] <= 0.0:
			_charge[v.pid] = 0.16
			puff(CANDLE_K, _v3(v.at + Vector2(_rng.randf_range(-0.9, 0.9), _rng.randf_range(-0.3, 0.5)), 0.3), Vector3(0, 5.0, 0), 0.25, 0.6, 0.7, GOLD, 0.0, 1.0)
	if String(net.get("act", "")) == "cast" and v.t < Fighter.CAST_AT:      # the hand gathers it
		var k: float = v.t / Fighter.CAST_AT
		var hand := _v3(v.at + Vector2.from_angle(v.dir) * 0.6, 1.2)
		card(GLOW_K, hand, 0.6 + 1.2 * k, 0.6 + 1.2 * k, c)
		card(STAR_K, hand + Vector3(0, 0, 0.1), 1.5 * k, 1.5 * k, c, 0.5)
		for i in 5:
			var a: float = i * TAU / 5.0 + v.pid
			var far := Vector3(cos(a), sin(a) * 0.8, 0.2) * (1.5 * (1.0 - k) + 0.15)
			line(STREAK_K, hand + far * 1.5, hand + far * 0.5, 0.16, c)


# ---- zones ----

## Draws what lies there. False: not a spell of ours
func zone(z: Dictionary, delta: float) -> bool:
	var kind: String = z.kind
	if not kind in ["heal", "frost", "void", "meteor", "blades", "verdict", "smoke", "crash", "mines", "coil", "barrier", "quarantine", "orb", "blizzard"] or kind == "smoke" and not z.has("power"):      # a mortar's smoke is drawn in raid.gd
		return false
	var fx: Node3D = _view.fx
	var at := Vector2(z.x, z.y)
	var pid := int(z.get("cid", 0))
	var left := float(z.left)
	var key := "%s%d" % [kind, pid] if kind in ["blades", "orb", "coil", "barrier"] else "%s%d,%.1f,%.1f" % [kind, pid, z.x, z.y]
	var e: Dictionary = _zones.get(key, {})
	if e.is_empty() or left > float(e.left) + 0.3:
		e = {"kind": kind, "at": at, "born": now, "age": maxf(0.0, float(z.get("life", left)) - left), "life": float(z.get("life", left)), "seen": now, "due": 0.0, "s": _rng.randf(), "left": left}
		_zones[key] = e
		_opens(kind, at, float(z.r), z)
	e.age += delta
	var told: float = e.life - left
	if absf(told - e.age) > 0.2:
		e.age = told
	e.left = left
	e.seen = now
	e.at = at if e.at.distance_to(at) > 2.0 else e.at.lerp(at, 1.0 - exp(-delta * 25.0))
	at = e.at
	e.due -= delta
	var due: bool = e.due <= 0.0
	var r := float(z.r)
	var age: float = e.age
	var k := clampf(age / maxf(e.life, 0.05), 0.0, 1.0)
	var fade := clampf(minf(age * 5.0, left * 3.0), 0.0, 1.0)
	var s: float = e.s
	match kind:
		"blades":
			var v: RefCounted = _view.fighters.get(pid)
			if v:
				at = v.at
			var spin := now * 5.4
			flat(SEAL, at, r * 1.02, Color(BONE, 0.30 * fade), 1.0, s)
			for i in 6:
				var a := spin + i * TAU / 6.0
				var out := Vector2(cos(a), sin(a))
				var ahead := out.orthogonal() * -1.0
				ahead = Vector2(-sin(a), cos(a))
				var far := r * lerpf(0.3, 0.92, fade)
				var tip := _v3(at + out * far + ahead * 0.75, 0.95 + 0.12 * sin(now * 4.0 + i))
				solid("sword", _along(_v3(-ahead + out * 0.12, 0.0), 1.75, 1.2), tip, BONE, GHOST, 0.35, 1.0 - fade, i)
				for q in 3:                    # the arc it leaves
					var a1 := a - 0.10 - q * 0.26
					var a2 := a1 - 0.27
					line(STREAK_K, _v3(at + Vector2(cos(a2), sin(a2)) * far, 0.95), _v3(at + Vector2(cos(a1), sin(a1)) * far, 0.95), 0.34 - q * 0.09, Color(BONE, (0.55 - q * 0.16) * fade))
			_light("bl%d" % pid, at, BONE, 1.8 * fade, 6.0)
		"verdict":
			flat(SEAL, at, r, WAX, clampf(age / 0.6, 0.0, 1.0), s)
			flat(TARGET, at, r, BONE, k, s)
			var fall := smoothstep(e.life - 0.13, e.life, age)
			var hang := 1.0 - pow(1.0 - minf(1.0, age * 2.6), 3.0)
			var high := lerpf(8.0, 2.7, hang) + 0.6 * smoothstep(0.5, 0.67, age)
			high = lerpf(high, 0.0, fall * fall)
			solid("sword", _along(Vector3(-0.10 * fall, 1.0, 0.0), 4.1, 0.35 + (1.0 - hang) * 5.0), _v3(at, high), BONE, CHROME, 0.25 + 0.4 * k, 1.0 - minf(1.0, age * 5.0))
			if fall > 0.0:
				line(STREAK_K, _v3(at, high + 9.0), _v3(at, high), 2.2, BONE)
			fx.decal(at, Vector2(1.2 + 2.0 * k, 0.8 + 1.4 * k), Color(0, 0, 0, 0.8 * k), 0)
			_light("v" + key, at, BONE.lerp(WAX, 0.4), 3.0 * k, 9.0, 3.0)
		"smoke":
			for i in 16:
				var a := i * 2.4 + s * TAU + now * 0.16 + 0.2 * sin(now * 0.8 + i)
				var d := sqrt((i + 0.5) / 16.0) * r * 0.92
				var up := minf(1.0, age * 4.0 - _r(i, 9.0) * 0.6)
				if up <= 0.0:
					continue
				var size := (1.9 + _r(i, 7.0) * 1.3) * up
				card(SMOKE_K, _v3(at + Vector2(cos(a), sin(a)) * d * up, 0.35 + _r(i, 11.0) * 0.7), size, size * 0.85, Color(SMOKE.lightened(0.1 * _r(i, 2.0)), 0.72 * fade), 0.18 * (1.0 - up) + 0.5 * (1.0 - clampf(left * 2.0, 0.0, 1.0)), _r(i, s + 1.0), 0.0)
			flat(TARGET, at, r, Color(GOLD, 0.55 * fade), 0.0, s)
			if due:
				e.due = 0.22
				var a := _rng.randf() * TAU
				fx.spark(_v3(at + Vector2(cos(a), sin(a)) * _rng.randf() * r * 0.8, 1.6), Vector3(_rng.randf_range(-1, 1), 0.6, _rng.randf_range(-0.6, 0.6)), 1.4, 0.3, Color(0.62, 0.78, 0.55), 4, 0.8, 0.6)
		"crash":
			flat(CHART, at, r, GOLD, k, 0.0)
			if due:
				e.due = 0.035
				var p := at + Vector2.from_angle(_rng.randf() * TAU) * r * sqrt(_rng.randf()) * 0.95
				var top := _v3(p + Vector2(1.6, -0.4), 9.0)
				_play({"what": "fly", "id": "bullet", "a": top, "b": _v3(p, 0.1), "size": -1.2, "c": GOLD, "f": CHROME, "g": 0.3, "life": 0.17})
				streak(STREAK_K, top, _v3(p, 0.1), 0.34, 0.22, GOLD, 0.04)
				puff(STAR_K, _v3(p, 0.3) + Vector3(0, 0, 0.2), Vector3.ZERO, 0.8, 1.5, 0.16, GOLD, 0.17)
				puff(SPRAY_K, _v3(p, 0.35), Vector3.ZERO, 0.9, 1.5, 0.32, GOLD, 0.17)
				_play({"what": "flat", "k": SPLASH, "at": p, "r": 0.55, "life": 0.7, "c": GOLD, "s": _rng.randf(), "dir": 0.0}, 0.17)
				if _rng.randf() < 0.45:
					puff(SMOKE_K, _v3(p, 0.2), Vector3(0, 1.6, 0), 0.4, 1.1, 0.5, Color(SMOKE, 0.6), 0.17)
					chunk("coin", _v3(p, 0.2), Vector3(_rng.randf_range(-2, 2), 5.0, _rng.randf_range(-2, 2)), 0.24, 0.7, GOLD, GILT, 0.3, 0.17)
			_light("c" + key, at, GOLD, 3.0 + 1.6 * sin(now * 40.0), r + 5.0)
		"mines":
			var arm := float(z.get("arm", 0.0))
			var beat := 5.0 if left > 2.0 else 16.0
			var on := arm <= 0.0 and sin(now * beat + s * 6.0) > 0.3
			var hop := maxf(0.0, 0.5 - age) * 1.2
			solid("mine", Basis(Vector3.UP, s * 6.0) * Basis.from_scale(Vector3.ONE * 0.95), _v3(at, hop), WAX if on or arm > 0.0 else WAX.darkened(0.7), CHROME, 0.35 if on else 0.0)
			fx.decal(at, Vector2(1.3, 0.9), Color(0, 0, 0, 0.7), 0)
			if on:
				card(STAR_K, _v3(at, 0.78 + hop) + Vector3(0, 0, 0.2), 0.9, 0.9, WAX, 0.5)
				fx.decal(at, Vector2(2.6, 2.0), Color(WAX, 0.6), 1)
			flat(TARGET, at, 0.8, Color(BONE, 0.45), 0.0, s)
		"coil":
			var lit := clampf(1.0 - (now - float(e.get("zap", -9.0))) * 4.0, 0.0, 1.0)
			flat(FIELD, at, r, Color(LIME, 0.8), k, s)
			solid("coil", Basis(Vector3.UP, s * 6.0) * Basis.from_scale(Vector3.ONE * 1.12), _v3(at, 0.0), LIME, CHROME, 0.12 + 0.8 * lit, 1.0 - clampf(left * 4.0, 0.0, 1.0))
			fx.decal(at, Vector2(2.0, 1.4), Color(0, 0, 0, 0.7), 0)
			var ball := _v3(at, 1.6)
			card(GLOW_K, ball + Vector3(0, 0, 0.2), 1.5 + lit, 1.5 + lit, Color(LIME, 0.7))
			for i in 2:
				var a: float = floorf(now * 9.0 + i * 0.5) * 2.4 + i * 3.0
				line(BOLT_K, ball, ball + Vector3(cos(a) * 0.9, -0.55 - 0.4 * _r(a, 1.0), sin(a) * 0.7 + 0.2), 0.42, LIME, 0.15, a)
			_light("o" + key, at, LIME, 1.6 + 3.0 * lit, 7.0, 2.2)
		"barrier":
			var g := Vector2.from_angle(float(z.dir))
			var side := g.orthogonal() * r
			var struck := 0.0
			for w: Array in _walls:
				if w[0].distance_to(at) < r + 1.0:
					struck = maxf(struck, 1.0 - (now - w[1]) * 5.0)
			var a: Vector2 = at - side
			var b: Vector2 = at + side
			if a.x > b.x:
				var c := a
				a = b
				b = c
			line(WALL_K, _v3(a), _v3(b), 2.1, LIME, k, s, maxf(0.0, struck))
			for p: Vector2 in [a, b]:
				var lean := Vector3(-0.55 * absf(side.normalized().y), 1.0, 0.0)
				var high := 2.2 * minf(1.0, age * 8.0)
				solid("bullet", Basis(Vector3(1.8, 0, 0), -lean * 2.2, Vector3(0, 0, 1.8)), _v3(p) + lean * high, LIME, CHROME, 0.3, 1.0 - clampf(left * 4.0, 0.0, 1.0))
				fx.decal(p, Vector2(1.0, 0.7), Color(0, 0, 0, 0.7), 0)
			for i in 6:
				fx.decal(a.lerp(b, (i + 0.5) / 6.0), Vector2(2.4, 2.0), Color(LIME, 0.45 * fade), 1)
			_light("w" + key, at, LIME, 2.2 * fade + 2.0 * maxf(0.0, struck), 7.0)
		"void":                                # the Engineer's magnet
			flat(FILINGS, at, r, LIME, k, s)
			var drop := 1.0 - minf(1.0, age * 6.0)
			var y := 1.75 + 5.0 * drop + 0.12 * sin(now * 5.0)
			solid("magnet", Basis(Vector3.UP, 0.3 * sin(now * 1.7)) * Basis(Vector3.BACK, 0.12 * sin(now * 23.0)) * Basis.from_scale(Vector3.ONE * 1.75), _v3(at, y), WAX, CHROME, 0.12, 1.0 - clampf(left * 5.0, 0.0, 1.0))
			fx.decal(at, Vector2(2.4, 1.6), Color(0, 0, 0, 0.75), 0)
			for q: float in [-0.6, 0.6]:
				line(BOLT_K, _v3(at + Vector2(q, 0.1), y - 0.8), _v3(at + Vector2(q * 0.4, 0.1), 0.05), 0.6, LIME, 0.1, q + s)
			if due:
				e.due = 0.14
				puff(SPRAY_K, _v3(at + Vector2(-0.6 if _rng.randf() < 0.5 else 0.6, 0.2), y - 0.7), Vector3.ZERO, 0.8, 1.5, 0.35, LIME)
			for i in 22:                       # scrap that is dragged in, round and up
				var f := fposmod(now * (0.55 + 0.3 * _r(i, 2.0)) + _r(i, s), 1.0)
				var a := _r(i, 4.0) * TAU + f * f * 5.0
				var d := r * (1.0 - f * f) + 0.3
				var p := _v3(at + Vector2(cos(a), sin(a)) * d, 0.12 + f * f * 1.1 + 0.2 * _r(i, 6.0))
				solid("splinter" if i % 3 else "coin", Basis(Vector3(_r(i, 1.0), 0.5, _r(i, 3.0)).normalized(), now * 9.0 + i) * Basis.from_scale(Vector3.ONE * (0.34 if i % 3 else 0.2)), p, LIME, CHROME, 0.1 + 0.6 * f, maxf(0.0, 1.0 - fade) + maxf(0.0, 0.15 - f) * 5.0, i)
			_light("m" + key, at, LIME, 2.8 * fade, r + 4.0, 2.0)
		"heal":
			flat(PULSE, at, r, GREEN, k, s)
			var pts := []
			for i in 9:
				var a := i * TAU / 8.0 + 0.2
				pts.append(at + Vector2(cos(a), sin(a)) * r * 0.97)
			for i in 8:
				var a: Vector2 = pts[i] if pts[i].x < pts[i + 1].x else pts[i + 1]
				var b: Vector2 = pts[i + 1] if pts[i].x < pts[i + 1].x else pts[i]
				line(CURTAIN_K, _v3(a), _v3(b), 1.5, Color(GREEN, 0.7), fade, _r(i, s))
			if due:
				e.due = 0.12
				var p := at + Vector2.from_angle(_rng.randf() * TAU) * r * 0.9 * sqrt(_rng.randf())
				puff(CROSS_K, _v3(p, 0.15), Vector3(0, 4.2, 0), 0.16, 0.42, 1.1, Color(GREEN, 0.9))
			_light("h" + key, at, GREEN, 1.9 * fade, r + 4.0)
		"quarantine":
			flat(GAS, at, r, GREEN, k, s)
			for i in 11:
				var f := fposmod(now * 0.28 + _r(i, s), 1.0)
				var a := i * 2.4 + s * TAU + now * 0.25
				var d := sqrt((i + 0.5) / 11.0) * r * 0.9
				var size := 1.3 + 1.7 * f
				card(SMOKE_K, _v3(at + Vector2(cos(a), sin(a)) * d, 0.25 + 1.3 * f), size, size * 0.8, Color(0.34, 0.62, 0.36, 0.55 * fade * minf(1.0, f * 5.0)), f * 0.8, _r(i, 8.0), 0.12)
			if due:
				e.due = 0.07
				var p := at + Vector2.from_angle(_rng.randf() * TAU) * r * sqrt(_rng.randf())
				fx.spark(_v3(p, 0.1), Vector3(_rng.randf_range(-0.4, 0.4), 1.6, 0), 1.1, 0.1, GREEN, 0, -0.4)
			_light("q" + key, at, GREEN, 1.8 * fade, r + 4.0)
		"frost":
			flat(FROST, at, r, ICE, k, s)
			_light("f" + key, at, ICE, 1.6 * fade, r + 4.0)
		"orb":
			var g := Vector2.from_angle(float(z.get("dir", 0.0)))
			var mid := _v3(at, 1.15 + 0.08 * sin(now * 4.0))
			var big := 1.25 * minf(1.0, age * 5.0) * (1.0 + 0.05 * sin(now * 15.0))
			flat(SNOW, at, r, Color(ICE, 0.8), clampf(k, 0.12, 0.92), s)
			solid("ball", Basis(_v3(g).cross(Vector3.DOWN), now * 3.0) * Basis.from_scale(Vector3.ONE * big), mid, ICE, ICY, 0.45, 0.0, 2.0)
			card(GLOW_K, mid + Vector3(0, 0, 0.1), 3.4, 3.0, Color(ICE, 0.55))
			for i in 11:                       # a crown of shards round it
				var a := now * (2.6 if i % 2 else -2.1) + i * TAU / 11.0
				var tilt := 0.55 * sin(i * 2.4)
				var out := Vector3(cos(a), tilt, sin(a)).normalized()
				solid("shard", _along(out, 1.0, i) * Basis.from_scale(Vector3(0.7, 0.55 + 0.3 * absf(sin(now * 5.0 + i)), 0.7)), mid + out * big * 0.5, ICE, ICY, 0.4, 0.0, i)
			for i in 3:
				var a: float = floorf(now * 8.0) * 1.7 + i * TAU / 3.0
				line(BOLT_K, mid, _v3(at + Vector2(cos(a), sin(a)) * r * 0.9, 0.1), 0.7, ICE, 0.35, a)
			if due:                            # it leaves ice where it rolled
				e.due = 0.3
				leave(FROST, at, 1.3, 1.6, ICE)
				var q := g.orthogonal() * (0.8 if _rng.randf() < 0.5 else -0.8)
				grow(at + q, q * 0.6, _rng.randf_range(0.6, 1.1), 0.9, 1.0, ICE)
			_light("r%d" % pid, at, ICE, 3.6, r + 5.0)
		"blizzard":
			flat(SNOW, at, r, ICE, k, s)
			for i in 12:                       # wind that runs round
				var a := now * (3.0 + 1.4 * _r(i, 1.0)) + _r(i, 2.0) * TAU
				var d := r * (0.30 + 0.66 * _r(i, 3.0))
				var y := 0.4 + 2.4 * _r(i, 4.0)
				line(STREAK_K, _v3(at + Vector2(cos(a - 0.42), sin(a - 0.42)) * d, y), _v3(at + Vector2(cos(a), sin(a)) * d, y), 0.22, Color(0.86, 0.94, 1.0, 0.75 * fade))
			for i in 6:
				var a := now * 1.3 + i * TAU / 6.0
				card(SMOKE_K, _v3(at + Vector2(cos(a), sin(a)) * r * 0.72, 0.7 + 0.5 * _r(i, 6.0)), 2.4, 1.7, Color(0.60, 0.72, 0.86, 0.34 * fade), 0.15, _r(i, 5.0))
			if due:                            # and spears of ice fall out of it
				e.due = 0.075
				var p := at + Vector2.from_angle(_rng.randf() * TAU) * r * sqrt(_rng.randf()) * 0.95
				_play({"what": "fly", "id": "shard", "a": _v3(p + Vector2(-2.2, -0.5), 8.0), "b": _v3(p, 0.0), "size": 1.2, "c": ICE, "f": ICY, "g": 0.4, "life": 0.2})
				_play({"what": "line", "k": STREAK_K, "a": _v3(p + Vector2(-2.2, -0.5), 8.0), "b": _v3(p, 0.1), "w": 0.4, "life": 0.22, "c": ICE, "s": 0.0, "x": 0.0}, 0.05)
				grow(p, Vector2(-0.45, -0.1), _rng.randf_range(0.6, 1.1), 0.9, 0.7, ICE, 0.19)
				if _rng.randf() < 0.5:
					chunk("splinter", _v3(p, 0.2), Vector3(_rng.randf_range(-3, 3), 3.5, _rng.randf_range(-3, 3)), 0.26, 0.6, ICE, ICY, 0.5, 0.2)
				for i in 2:
					fx.spark(_v3(at + Vector2.from_angle(_rng.randf() * TAU) * r * sqrt(_rng.randf()), 3.0), Vector3(4.0, -3.0, 1.0), 0.8, 0.09, Color.WHITE, 0)
			_light("z" + key, at, ICE, 2.6 * fade, r + 5.0)
		"meteor":
			flat(TARGET, at, r, BONE, k, s)
			var up := (1.0 - k) * 17.0
			var rock := Vector3(at.x + up * 0.5, up + 0.5, at.y)
			var tail := Vector3(0.5, 1.0, 0.0).normalized()
			line(TAIL_K, rock + tail * 8.5, rock - tail * 1.5, 4.6, FIRE, 0.0, s)
			line(TAIL_K, rock + tail * 5.5, rock - tail * 1.3, 2.6, Color(1.0, 0.7, 0.3), 0.0, s + 0.4)
			solid("rock", Basis(Vector3(0.4, 0.3, 1.0).normalized(), now * 5.0) * Basis.from_scale(Vector3.ONE * 2.5), rock, FIRE, EMBER, 1.7, 0.0, 3.0)
			fx.decal(at, Vector2.ONE * (2.0 + 6.0 * k), Color(0, 0, 0, 0.7 * k), 0)
			fx.decal(at, Vector2.ONE * (3.0 + 7.0 * k), Color(FIRE, 0.7 * k * k), 1)
			if due:
				e.due = 0.04
				puff(SMOKE_K, rock + tail * 2.0, Vector3(0.6, 0.5, 0), 1.3, 2.4, 0.7, Color(SMOKE.darkened(0.45), 0.8))
				chunk("rock", rock, Vector3(_rng.randf_range(-3, 3), 2.0, _rng.randf_range(-2, 2)), 0.2, 0.7, FIRE, EMBER, 1.5)
			_light("t" + key, at, FIRE, 5.0 * k, 12.0, 2.5)
	return true


## A zone is seen for the first time
func _opens(kind: String, at: Vector2, r: float, z: Dictionary) -> void:
	var fx: Node3D = _view.fx
	match kind:
		"smoke", "quarantine":
			var c := SMOKE if kind == "smoke" else Color(0.34, 0.62, 0.36)
			for i in 10:
				var a := i * TAU / 10.0
				puff(SMOKE_K, _v3(at, 0.5), Vector3(cos(a) * r * 2.6, 0.8, sin(a) * r * 2.2), 0.6, 2.4, 0.6, Color(c.lightened(0.15), 0.8))
			leave(TEAR, at, r, 0.4, BONE if kind == "smoke" else GREEN)
			_papers(at, 6 if kind == "smoke" else 0, 3.0)
		"coil":
			fx.dust(at, 8, 1.2)
			leave(TEAR, at, 2.4, 0.4, LIME)
			puff(STAR_K, _v3(at, 1.6) + Vector3(0, 0, 0.4), Vector3.ZERO, 2.6, 3.6, 0.25, LIME)
			_view.flash(at, 2.0, LIME, 6.0, 9.0, 0.3)
		"barrier":
			var side := Vector2.from_angle(float(z.get("dir", 0.0))).orthogonal() * r
			for q: float in [-1.0, 1.0]:
				streak(BOLT_K, _v3(at, 0.6), _v3(at + side * q, 0.6), 0.9, 0.22, LIME, 0.0, 1.0)
				fx.dust(at + side * q, 4, 0.8)
			_view.flash(at, 1.6, LIME, 5.0, 9.0, 0.3)
		"mines":
			fx.dust(at, 3, 0.6)


# ---- the frame ----

func begin() -> void:
	_low.clear()
	_top.clear()
	_flat.clear()
	for id: String in _solid:
		_solid[id].buf.clear()
		_solid[id].n = 0


## After everything has been added, with the clock of fx
func finish(delta: float) -> void:
	now += delta
	var i := 0
	while i < _plays.size():
		var e := _plays[i]
		var age: float = now - e.born
		if age >= e.life:
			_plays[i] = _plays[_plays.size() - 1]
			_plays.pop_back()
			continue
		if age >= 0.0:
			_one(e, age)
		i += 1
	for key: String in _zones.keys():
		if now - float(_zones[key].seen) > 0.25:
			_zones.erase(key)
	if _shot_seen.size() > 40:
		_shot_seen.clear()
	if _warm > 0:                              # the graphics card meets each of them while the game still loads
		_warm -= 1
		var none := Basis.from_scale(Vector3.ONE * 0.0001)
		for id: String in _solid:
			solid(id, none, Vector3.ZERO, BONE)
		card(GLOW_K, Vector3.ZERO, 0.0001, 0.0001, BONE)
		flat(TARGET, Vector2.ZERO, 0.0001, BONE)
	var low := mini(_low.size(), INKS * ROW)
	_low.resize(low)
	_low.append_array(_top)
	_send(_ink, _low, INKS)
	_send(_ground, _flat, FLATS)
	for id: String in _solid:
		_send(_solid[id].mm, _solid[id].buf, SOLIDS[id])


static func _send(mm: MultiMesh, buf: PackedFloat32Array, most: int) -> void:
	var n := mini(buf.size() / ROW, most)
	mm.visible_instance_count = n
	if n > 0:
		buf.resize(most * ROW)
		mm.buffer = buf
