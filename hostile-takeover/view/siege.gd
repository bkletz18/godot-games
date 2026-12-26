extends RefCounted
## The siege of the Iron Hills as you see it: the Warden's lair and his sleep, what he has hardened against, anchors and the roots that
## run to them, shells in the air, marks on creatures and a team mate who is down. It reads state.siege, a creature's "mark", "pin" and
## "crack" and the events; any of them may be missing, and each piece works without the others.

const FAMILY := {
	"blade": {"c": Color(0.90, 0.94, 1.0), "word": "BLADES"},
	"gun": {"c": Color(1.0, 0.80, 0.28), "word": "BULLETS"},
	"blast": {"c": Color(1.0, 0.42, 0.10), "word": "BLASTS"},
	"spell": {"c": Color(0.30, 0.78, 1.0), "word": "SPELLS"}}
const MARKS := {"mark": [Color(0.92, 0.95, 1.0), 6.0], "pin": [Color(1.0, 0.80, 0.28), 2.0], "crack": [Color(1.0, 0.45, 0.12), 5.0],
	"short": [Color(0.80, 1.0, 0.25), 4.0], "dose": [Color(0.35, 1.0, 0.65), 5.0], "cold": [Color(0.70, 0.86, 1.0), 5.0]}      # colour, seconds it lasts
const HIS := Color("9a4dff")
const WARN := 4.0                      # seconds a hardening is announced ahead
const SKIN := 0.85                      # how far his whole body turns to the family's colour once he is hardened: steel, brass, scorched
const GROW := 0.9                      # seconds the plates take to close over him
const SKIN_WARN := 0.7                 # and at the top of each beat while it is announced
const SKIN_OF := {"blade": Color(0.88, 0.93, 1.0), "gun": Color(1.0, 0.76, 0.22), "blast": Color(1.0, 0.36, 0.08), "spell": Color(0.25, 0.75, 1.0)}
const BADGE := 30.0                    # half the size of the sign over him, pixels
const REACH := 2.0                     # metres a mate has to stand within
const REVIVE := 3.0                    # seconds it takes
const CANNON_FLIGHT := 5.0             # seconds a cannon shell is on its way (SimSiege.CANNON_FLIGHT)
const CANNON_FALL := 1.1               # of which it is seen coming down
const RING := 15.0                     # metres from the middle of the lair to its stones
const STONES := 11

const Crew := preload("crew.gd")
const CAVES := [0.34, 0.62, 0.85]      # how hurt a camp is when the small tent, the big one and the flag go (model_shapes.gd)
const SNAP := 0.7                      # seconds a root takes to whip back

var lair := Vector2.INF                # the middle of his place, metres
var _view: Node3D
var _rng := RandomNumberGenerator.new()
var _stones: Array[MeshInstance3D] = []
var _anchors := {}                     # id -> {"node","at","hp","full","flash","alive","age"}
var _shells: Array[Dictionary] = []    # {"from","to","t","life","r","peak"}
var _hard := ""                        # what he was hardened against a frame ago
var _shed := ""                        # the family he was hardened against before this one, "" = none
var _warn := ""
var _since := 9.0                      # seconds since a hardening took hold
var _knock := 0.0                      # a blocked hit just rang on the shell
var _known := false                    # the state has been looked at once: nothing flares for what was already so
var _help := {}                        # pid of somebody down -> seconds a mate has stood by
var _slept := {}                       # fid -> it was asleep a frame ago
var _lord: Object                      # the Warden's FoeView, while he is drawn
var _lord_t := -1.0
var _roots := 0.0                      # how far the roots have grown out, 0..1
var _snapped: Array[Dictionary] = []   # roots whose anchor broke, whipping back: {"to","t"}
var _caved := {}                       # building's id -> how many parts of that camp have come down
var _crew: Crew


func _init(view: Node3D) -> void:
	_view = view
	_rng.seed = 5
	_crew = Crew.new(view)


func clear() -> void:
	_stones.clear()
	_anchors.clear()
	_shells.clear()
	_help.clear()
	_slept.clear()
	_snapped.clear()
	_caved.clear()
	_crew.clear()
	_lord = null
	_hard = ""
	_shed = ""
	_warn = ""
	_known = false
	_roots = 0.0
	lair = Vector2.INF


## Stands the stones. Call once the land is there.
func build(world: Object) -> void:
	lair = _find(world)
	for i in STONES:
		var a := TAU * (i + 0.5) / STONES + 0.21
		var near := sin(a) > 0.3                  # on the camera's side only stumps, so nothing stands in front of the fight
		var id := 2 if near else (1 if i % 3 == 1 else 0)
		var at := lair + Vector2.from_angle(a) * (RING + 0.8 * sin(i * 2.4))
		var n: MeshInstance3D = _view._stand("lair_stone_%d" % id, _view._home)
		n.position = Vector3(at.x, 0, at.y)
		n.set_instance_shader_parameter("i_flip", -1.0 if i % 2 else 1.0)
		n.set_meta("at", at)
		_stones.append(n)


## World.lair once the rules have it; until then the most open ground deep in the hills
func _find(world: Object) -> Vector2:
	if world.has_method("lair"):
		var p: Variant = world.call("lair", "hills")
		if p is Vector2 and p != Vector2.ZERO:
			return p
	var r := Rect2i(96, 0, 96, 72)
	for reg: Dictionary in Defs.REGIONS:
		if reg.id == "hills":
			r = Rect2i(reg.rect.position * Defs.CLAIM, reg.rect.size * Defs.CLAIM)
	var best := Vector2(r.get_center())
	var least := 1e9
	for cy in range(r.position.y + 10, r.end.y - 10, 3):
		for cx in range(r.position.x + 30, r.end.x - 10, 3):
			var bad := 0.0
			for dy in range(-7, 8, 2):
				for dx in range(-7, 8, 2):
					if dx * dx + dy * dy <= 50 and (world.blocked(cx + dx, cy + dy) or world.steep(cx + dx, cy + dy)):
						bad += 1.0
			bad -= (cx - r.position.x) * 0.004        # deeper in wins a tie
			if bad < least:
				least = bad
				best = Vector2(cx, cy)
	return (best + Vector2(0.5, 0.5)) * Defs.CELL


func _siege() -> Dictionary:
	var s: Variant = _view._state.get("siege", {})
	return s if s is Dictionary else {}


func _fighting() -> bool:
	var s := _siege()
	return not s.is_empty() and String(s.get("phase", "fight")) == "fight"


static func color(family: String) -> Color:
	return FAMILY[family].c if FAMILY.has(family) else Color(0.8, 0.8, 0.85)


# ---------------------------------------------------------------- the Warden

## Called for every creature while it is drawn. d: its pose so far ("pose","lift","tilt","glow","edge","push","sq","tint"); gives it back changed
func foe(fid: int, v: Object, f: Dictionary, delta: float, d: Dictionary) -> Dictionary:
	if v.kind != "warden":
		return d
	var fx: ViewFx = _view.fx
	_lord = v
	_lord_t = _view._clock
	var skin := Color(1, 1, 1, 0)                  # what his hide is recoloured to this frame
	if String(f.get("act", "")) == "sleep":
		v.node.set_instance_shader_parameter("i_tone", skin)
		var breath := sin(fx.now * 1.15)
		d.pose = "stagger"                        # down on one knee, head low
		d.push = Vector2.ZERO
		d.tilt = 0.0
		d.lift = 0.0
		d.sq = Vector2(1.0 - 0.006 * breath, 1.0 + 0.02 * breath)
		d.glow = 0.16 + 0.12 * breath
		d.edge = Color(HIS, 0.16)
		d.tint = Vector4(0.05, 0.06, 0.12, 0.5)
		if _rng.randf() < delta * 2.5:            # what he breathes out
			fx.spark(Vector3(v.at.x + v.flip * 0.9 + _rng.randf_range(-0.4, 0.4), v.top * 0.42, v.at.y + 0.3), Vector3(v.flip * 0.5, 0.45, 0), 2.4, 0.5, Color(0.5, 0.36, 0.8, 0.16), 1, -0.1, 0.8)
		_slept[fid] = true
		return d
	if _slept.has(fid):
		_slept.erase(fid)
		_wake(v)
	if v.act == "dead":
		v.node.set_instance_shader_parameter("i_tone", skin)
		return d
	var s := _siege()
	var hard := String(s.get("hard", ""))
	var warn: Variant = s.get("warn", {})
	var w: float = _view.w_of(v)
	var mid := Vector3(v.at.x, v.top * 0.5, v.at.y + 0.35)
	var twice := int(s.get("stage", 0)) >= 2      # his second skin: a second rim and a heavier shell, so it reads as more of the same
	if FAMILY.has(hard):
		var c := color(hard)
		var flare := maxf(0.0, 1.0 - _since * 1.2) + _knock
		if v.act != "attack":                     # the colours of a blow about to land always win
			d.edge = Color(c, 1.0)
			d.glow = maxf(d.glow, 1.0 + flare)
		skin = Color(SKIN_OF[hard], SKIN + (0.1 if twice else 0.0))         # his skin itself turns, by family
		if _since < GROW:                         # plate by plate, from the feet up
			skin.a += 2.0 + floorf(100.0 * minf(0.99, _since / GROW))
		if d.tint.w == 0.0:
			d.tint = Vector4(c.r, c.g, c.b, 0.14 + 0.4 * minf(flare, 1.0))
		fx.glow(4, mid, w * 3.4 + 1.2, v.top * 1.06, Color(c, 0.6 + 0.5 * minf(flare, 1.0)), 1.0, float(fid))
		fx.mark(v.at, w * 2.2 + 1.6, 0.0, 0.07, {"shape": 17, "r": w * 1.8 + 1.0, "width": 0.16, "p": 1.0, "col": c, "fade": 0.8})
		if twice:
			fx.glow(4, mid, w * 4.1 + 1.6, v.top * 1.2, Color(c, 0.4), 1.0, float(fid) + 3.0)
			fx.mark(v.at, w * 2.2 + 2.3, 0.0, 0.07, {"shape": 17, "r": w * 1.8 + 1.7, "width": 0.16, "p": 1.0, "col": c, "fade": 0.8})
	if warn is Dictionary and FAMILY.has(String(warn.get("family", ""))):
		var c := color(String(warn.family))
		var k := clampf(1.0 - (float(warn.get("at", 0.0)) - float(_view._state.get("t", 0.0))) / WARN, 0.0, 1.0)
		var beat := 0.5 + 0.5 * sin(fx.now * (7.0 + 14.0 * k))      # faster as it comes
		if v.act != "attack":
			d.edge = Color(c, 0.3 + 0.7 * beat)
			d.glow = maxf(d.glow, 1.0 + 0.8 * beat)
		var through := SKIN_WARN * beat * (0.4 + 0.6 * k)      # the new colour beats through his skin, over the old one if there is one
		skin = Color(Color(skin, 1.0).lerp(SKIN_OF[warn.family], through if skin.a > 0.0 else 1.0), maxf(skin.a, through)) if _since >= GROW else skin
		d.sq = d.sq * (1.0 + 0.02 * beat)
		fx.glow(4, mid, w * 3.4 + 1.2, v.top * 1.06, Color(c, 0.35 + 0.35 * beat), k, float(fid))
		fx.mark(v.at, w * 2.2 + 1.6, 0.0, 0.07, {"shape": 17, "r": w * 1.8 + 1.0, "width": 0.2, "p": k, "col": c})
		fx.mark(v.at, w * 2.2 + 5.0, 0.0, 0.07, {"shape": 5, "r": w * 1.8 + 4.0, "p": 1.0 - fposmod(fx.now * (0.8 + k), 1.0), "col": c, "fade": 0.9})      # rings drawn in to him
		if _rng.randf() < delta * 22.0:           # grit drawn up out of the ground onto him
			var a := _rng.randf() * TAU
			fx.spark(Vector3(v.at.x + cos(a) * (w + 2.5), 0.1, v.at.y + sin(a) * 1.6), Vector3(-cos(a) * 3.0, 3.0 * _rng.randf_range(0.5, 1.2), -sin(a) * 1.6), 0.7, 0.13, c, 0, -1.0)
	v.node.set_instance_shader_parameter("i_tone", skin)
	return d


func _wake(v: Object) -> void:
	var fx: ViewFx = _view.fx
	for i in 3:
		fx.ring(v.at, 7.0 + i * 6.0, 0.7 + i * 0.4, HIS)
	fx.burst(v.at, 1.0, 60, 11.0, 1.6, 0.2, HIS.lightened(0.2), 0, 5.0)
	fx.dust(v.at, 22, 3.4)
	_view.flash(v.at, 3.5, HIS.lightened(0.3), 14.0, 26.0, 1.1)
	_view._white = maxf(_view._white, 0.22)
	_view.shake(1.0)
	for n in _stones:                             # every stone answers
		var at: Vector2 = n.get_meta("at")
		fx.cut(12, Vector3(at.x, 0.3, at.y + 0.2), Vector3(at.x, 9.0, at.y + 0.2), 0.7, 0.8, HIS.lightened(0.25), 0.1 + 0.03 * _stones.find(n))


## A hit that did little because he is hardened against it: dull chips, a knock on the shell, nothing bright
func blocked(v: Object, at: Vector2, out: Vector2) -> void:
	var fx: ViewFx = _view.fx
	var c := color(_hard)
	var h: float = (v.top if v else 2.0) * 0.45
	fx.burst(at - out * 0.9, h, 6, 3.2, 0.4, 0.1, Color(0.42, 0.44, 0.5), 0, 15.0, -out)
	fx.burst(at - out * 0.9, h, 3, 2.0, 0.5, 0.5, Color(0.2, 0.21, 0.25, 0.4), 1, -0.3, -out)
	fx.spark(Vector3(at.x - out.x * 0.9, h, at.y - out.y * 0.9 + 0.4), Vector3.ZERO, 0.12, 1.1, Color(c, 0.45), 3)
	_knock = 0.35


# ---------------------------------------------------------------- every frame

func step(state: Dictionary, delta: float, real: float) -> void:
	_since += real
	_knock = maxf(0.0, _knock - real * 2.5)
	if _lord_t != _view._clock:
		_lord = null
	var s := _siege()
	var hard := String(s.get("hard", ""))
	var warn: Variant = s.get("warn", {})
	var warned := String(warn.get("family", "")) if warn is Dictionary else ""
	if _known and _lord:
		if hard != _hard:
			_took_hold(hard)
		if warned != _warn and FAMILY.has(warned):      # the words are on the sign over his head
			_view.fx.ring(_lord.at, 9.0, 0.8, color(warned))
	_hard = hard
	_warn = warned
	_known = true
	_step_shells(delta)
	_step_cannon(state)
	_step_down(state, real)
	if _view.inside:
		return
	_step_lair(state, s)
	_step_anchors(s, delta)
	_step_roots(s, delta)
	_crew.step(_view.near_builds)
	for b: Object in _view.near_builds:          # the camp's pile and where the mortars point
		if not b.solid or b.node == null or not is_instance_valid(b.node):
			continue
		if b.kind == "camp":
			var held := 0.0
			for good: String in b.store:
				held += float(b.store[good])
			if _view.freight.coming(b.id) == 0:       # it grows when the crates have landed
				BuildModels.set_store(b.node, clampf(held / 80.0, 0.0, 1.0))
			_step_cave(b)
		elif b.kind == "mortar" and _lord and not s.is_empty() and b.node.get_meta("way") == INF:
			BuildModels.aim(b.node, (_lord.at - b.mid).angle())


func _took_hold(hard: String) -> void:
	var fx: ViewFx = _view.fx
	var at: Vector2 = _lord.at
	_shed = _hard if FAMILY.has(_hard) and FAMILY.has(hard) else ""
	if FAMILY.has(_hard):                         # the old plates fall off him
		fx.burst(at, _lord.top * 0.5, 26, 6.0, 1.0, 0.2, color(_hard).darkened(0.35), 0, 16.0)
		fx.dust(at, 10, 2.2)
	if not FAMILY.has(hard):
		return
	var c := color(hard)
	_since = 0.0
	for i in 2:
		fx.ring(at, 6.0 + i * 5.0, 0.5 + i * 0.3, c)
	fx.burst(at, _lord.top * 0.5, 34, 9.0, 0.6, 0.14, c, 2)
	fx.play(at, 5.0, _rng.randf() * TAU, 0.06, 1.6, {"shape": 16, "r": 4.4, "col": c})
	_view.flash(at, 3.0, c, 12.0, 20.0, 0.6)
	_view.shake(0.6)
	Audio.cue("hardened", at)


func _step_lair(state: Dictionary, s: Dictionary) -> void:
	if lair == Vector2.INF or not _view._seen.grow(RING + 8.0).has_point(lair):
		return
	var fx: ViewFx = _view.fx
	var ours := String(state.get("regions", {}).get("hills", {}).get("held", "boss")) == "ours"
	var awake := not s.is_empty() and _fighting()
	var beat := 0.5 + 0.5 * sin(fx.now * (3.4 if awake else 1.15))
	var glow := 0.0 if ours else (1.1 + 0.9 * beat if awake else 0.35 + 0.45 * beat)      # asleep the stones breathe with him
	for n in _stones:
		var at: Vector2 = n.get_meta("at")
		n.set_instance_shader_parameter("i_fx", Vector4(0.0, glow, 0.0, 0.3))
		fx.decal(at + Vector2(0, 0.2), Vector2(3.4, 1.8), Color(0, 0, 0, 0.8), 0)
		if not ours:
			fx.decal(at + Vector2(0, 0.7), Vector2(4.2, 3.2), Color(HIS, 0.10 + 0.10 * glow), 5, at.x)
	if not ours:
		fx.mark(lair, RING, fx.now * 0.02, 0.05, {"shape": 4, "r": RING - 2.2, "col": HIS, "p": 0.0, "fade": 0.34 if awake else 0.17})      # p 0: lines only, or the whole arena would turn violet on charcoal


func _step_anchors(s: Dictionary, delta: float) -> void:
	var fx: ViewFx = _view.fx
	var here := {}
	var list: Variant = s.get("anchors", [])
	if list is Array:
		for a: Variant in list:
			if not (a is Dictionary and a.has("x")):
				continue
			var id: Variant = a.get("id", here.size())
			here[id] = true
			var at := Vector2(a.x, a.y)
			var v: Dictionary = _anchors.get(id, {})
			if v.is_empty():
				v = {"node": _view._stand("anchor", _view._home), "at": at, "hp": float(a.get("hp", 1.0)), "flash": 0.0, "alive": float(a.get("hp", 1.0)) > 0.0, "age": 0.0 if _roots < 0.5 else 9.0}
				_anchors[id] = v
				if v.age == 0.0 and v.alive:        # it rises
					fx.dust(at, 14, 2.4)
					fx.ring(at, 5.0, 0.6, HIS)
			var hp := float(a.get("hp", 1.0))
			var full := maxf(float(a.get("max", hp)), 1.0)
			if hp < v.hp - 0.5:
				v.flash = 0.6
				fx.burst(at, 1.4, 8, 5.0, 0.5, 0.13, HIS.lightened(0.2), 0, 10.0)
			if v.alive and hp <= 0.0:
				_break(at)
				_snapped.append({"to": at, "t": 0.0})
			if hp > 0.0 and not v.alive:            # it came back: somebody was too slow
				v.age = 0.0
				fx.dust(at, 14, 2.4)
				fx.ring(at, 5.0, 0.6, HIS)
			v.alive = hp > 0.0
			v.hp = hp
			v.at = at
			v.age += delta
			v.flash = maxf(0.0, v.flash - delta * 6.0)
			var beat := 0.5 + 0.5 * sin(fx.now * 3.0 + at.x)
			var rise := clampf(v.age / 1.2, 0.0, 1.0)
			var node: MeshInstance3D = v.node
			var worn := 0 if hp > full * 0.66 else (1 if hp > full * 0.33 else 2)
			if worn > int(v.get("worn", worn)) and v.alive:      # a piece splits off
				fx.burst(at, 1.8, 16, 6.0, 0.8, 0.22, Color(0.2, 0.2, 0.26), 0, 14.0)
				fx.burst(at, 1.8, 14, 6.0, 0.6, 0.14, HIS.lightened(0.3), 2)
				fx.dust(at, 6, 1.6)
			v.worn = worn
			_view._dress(node, ["anchor", "anchor_1", "anchor_2"][worn] if v.alive else "anchor_dead")
			node.position = Vector3(at.x + sin(fx.now * 70.0) * 0.10 * v.flash, -1.6 * (1.0 - rise) * (1.0 - rise), at.y + 0.3)
			node.set_instance_shader_parameter("i_fx", Vector4(v.flash, 0.9 + 0.9 * beat if v.alive else 0.0, 0.0, 0.2))
			node.set_instance_shader_parameter("i_edge", Color(1.0, 0.3, 0.45, 0.55 if v.alive else 0.0))      # the outline of everything you can strike
			fx.decal(at + Vector2(0, 0.3), Vector2(4.6, 2.6), Color(0, 0, 0, 0.85), 0)
			if v.alive:
				fx.decal(at + Vector2(0, 0.8), Vector2(8.0, 6.0), Color(HIS, 0.2 + 0.14 * beat), 5, at.x)
				fx.mark(at, 3.2, 0.0, 0.07, {"shape": 17, "r": 2.6, "width": 0.22, "p": clampf(hp / full, 0.0, 1.0), "col": HIS.lightened(0.25).lerp(Color(1.0, 0.3, 0.3), clampf(1.0 - hp / full * 2.0, 0.0, 1.0))})
				_view._wants.append({"id": "anchor%s" % id, "at": at + Vector2(0, 1.2), "h": 2.0, "c": HIS.lightened(0.2), "e": 1.6 + 1.2 * beat, "r": 10.0, "w": 2.2})
				if _rng.randf() < delta * 6.0:
					fx.spark(Vector3(at.x + _rng.randf_range(-0.3, 0.3), 1.2, at.y + 0.5), Vector3(0, 1.5, 0), 1.3, 0.1, HIS.lightened(0.3), 0, -0.4)
	for id: Variant in _anchors.keys():
		if not here.has(id):
			var v: Dictionary = _anchors[id]
			if v.alive:
				_break(v.at)
				_snapped.append({"to": v.at, "t": 0.0})
			v.node.queue_free()
			_anchors.erase(id)


func _break(at: Vector2) -> void:
	var fx: ViewFx = _view.fx
	if not _view.here_too(at):
		return
	for i in 2:
		fx.ring(at, 6.0 + i * 5.0, 0.6 + i * 0.3, HIS)
	fx.burst(at, 1.4, 60, 10.0, 1.3, 0.2, HIS.lightened(0.25), 0, 9.0)
	fx.burst(at, 1.4, 18, 7.0, 0.9, 0.3, Color(0.2, 0.2, 0.26), 0, 14.0)
	fx.burst(at, 1.6, 12, 8.0, 0.5, 0.2, Color(1.0, 0.92, 1.0), 2)
	fx.play(at, 5.0, _rng.randf() * TAU, 0.06, 3.0, {"shape": 16, "r": 4.4, "col": HIS})
	fx.cut(12, Vector3(at.x, 0.2, at.y + 0.3), Vector3(at.x, 11.0, at.y + 0.3), 1.2, 0.6, HIS.lightened(0.4))
	fx.dust(at, 16, 2.8)
	_view.flash(at, 2.0, HIS.lightened(0.3), 11.0, 18.0, 0.8)
	_view.shake(0.8 * clampf(1.0 - at.distance_to(_view.me_at) / 30.0, 0.15, 1.0))
	_view.overlay.number(at, 3.4, "ANCHOR BROKEN", HIS.lightened(0.45), 22, 1.6)
	Audio.cue("anchor_break", at)


## Stage 2: roots run over the ground from him to every anchor that stands
func _step_roots(s: Dictionary, delta: float) -> void:
	var second := int(s.get("stage", 0)) >= 2 and _lord != null
	_step_snapped(delta, second)
	var on := second and not _anchors.is_empty()
	_roots = clampf(_roots + delta / 2.2, 0.0, 1.0) if on else 0.0
	if not on:
		return
	var fx: ViewFx = _view.fx
	var from: Vector2 = _lord.at
	var seen: Rect2 = _view._seen.grow(3.0)
	for v: Dictionary in _anchors.values():
		if not v.alive:
			continue
		var to: Vector2 = v.at
		var long := from.distance_to(to)
		var u := (to - from) / maxf(long, 0.01)
		var side := Vector2(-u.y, u.x)
		var n := maxi(1, ceili(long / 2.0))            # short pieces, so it lies on the land
		var last := from + u * 1.2
		for i in range(1, n + 1):
			var m := long * i / n
			if m > long * _roots:
				break
			var p := from + u * m + side * (0.9 * sin(m * 0.37 + to.x) * minf(1.0, minf(m, long - m) / 4.0))      # it wanders, and meets both ends straight
			if seen.has_point(p) or seen.has_point(last):
				fx.line(16, Vector3(last.x, 0.24, last.y), Vector3(p.x, 0.24, p.y), 1.8, HIS.lightened(0.1), 1.0, long * (i - 1) / n)
			last = p
		fx.decal(from.lerp(to, 0.04), Vector2(3.0, 2.2), Color(HIS, 0.3), 5, to.x)


## The roots of a broken anchor whip back to him
func _step_snapped(delta: float, on: bool) -> void:
	var i := 0
	while i < _snapped.size():
		var r := _snapped[i]
		r.t += delta
		var k: float = r.t / SNAP
		if k >= 1.0 or not on:
			_snapped.remove_at(i)
			continue
		i += 1
		var from: Vector2 = _lord.at
		var long: float = from.distance_to(r.to) * (1.0 - k * k)
		var u: Vector2 = (r.to - from).normalized()
		var side := Vector2(-u.y, u.x)
		var n := maxi(2, ceili(long / 1.2))
		var last := from + u * 1.2
		for q in range(1, n + 1):
			var m := long * q / n
			var loose := float(q) / n                 # the free end lashes about and lifts off the ground
			var p := from + u * m + side * sin(m * 0.9 - r.t * 26.0) * 1.5 * loose * (1.0 - k)
			_view.fx.line(16, Vector3(last.x, 0.24 + 1.1 * loose * sin(k * PI), last.y), Vector3(p.x, 0.24 + 1.1 * loose * sin(k * PI), p.y), 1.8 * (1.0 - 0.5 * k), HIS.lightened(0.3), 1.0, m)
			last = p


## A camp that is hurt comes down piece by piece
func _step_cave(b: Object) -> void:
	var hurt: float = 1.0 - b.hp / maxf(b.full, 1.0)
	var n := 0
	for at: float in CAVES:
		n += 1 if hurt > at else 0
	if n > int(_caved.get(b.id, n)):
		var fx: ViewFx = _view.fx
		fx.dust(b.mid, 16, 2.4)
		fx.burst(b.mid, 1.2, 14, 5.0, 0.9, 0.2, Color(0.36, 0.3, 0.22), 0, 12.0)      # planks and cloth
		fx.burst(b.mid, 1.0, 16, 4.0, 0.9, 0.1, Color(1.0, 0.55, 0.15), 0, 4.0)
		_view.shake(0.35 * clampf(1.0 - b.mid.distance_to(_view.me_at) / 24.0, 0.0, 1.0))
	_caved[b.id] = n


# ---------------------------------------------------------------- shells

func _step_shells(delta: float) -> void:
	var fx: ViewFx = _view.fx
	var i := 0
	while i < _shells.size():
		var s := _shells[i]
		s.t += delta
		var u: float = s.t / s.life
		if u >= 1.0:
			_land(s)
			_shells.remove_at(i)
			continue
		var at := _on_arc(s, u)
		var back := _on_arc(s, maxf(0.0, u - 0.05))
		fx.line(11, back, at, 0.6, Color(1.0, 0.66, 0.3))
		fx.glow(2, at, 0.9, 0.9, Color(1.0, 0.75, 0.4, 0.9))
		if delta > 0.0 and _rng.randf() < delta * 40.0:      # a thin thread of smoke behind it
			fx.spark(back, Vector3(_rng.randf_range(-0.2, 0.2), 0.15, 0), 1.1, 0.34, Color(0.34, 0.36, 0.42, 0.2), 1, -0.05, 1.0)
		var ground: Vector2 = (s.from as Vector2).lerp(s.to, u)
		fx.decal(ground, Vector2(1.5, 1.0) * (1.0 - 0.5 * at.y / maxf(s.peak, 1.0)), Color(0, 0, 0, 0.55), 0)
		fx.mark(s.to, s.r + 1.0, 0.0, 0.07, {"shape": 14, "r": s.r, "p": u, "col": Color(1.0, 0.62, 0.2), "fade": 0.5 + 0.4 * u})
		i += 1


## Where a called shot is drawn, INF when it can't be seen from here. The state's own spot of a creature comes seldom, so it follows the creature itself.
func _call_spot(state: Dictionary, x: Dictionary) -> Vector2:
	var at := SimSiege.call_at(state, x)
	return at if at != Vector2.INF and _view.here_too(at) else Vector2.INF


## The headquarters cannon: a warning circle on the ground from the shot to the landing, read from state.cannon so everybody sees the same,
## and the shell itself coming down out of the sky in the last second.
func _step_cannon(state: Dictionary) -> void:
	var gun: Variant = state.get("cannon", {})
	if not gun is Dictionary or _view.inside:
		return
	var fx: ViewFx = _view.fx
	var now := float(state.get("t", 0.0))
	for x: Variant in gun.get("calls", []):      # 5.14: a shot was called and waits: a cross in the caller's colour
		if x is Dictionary and _call_spot(state, x) != Vector2.INF:
			var u := fmod(fx.now * 0.9, 1.0)
			var c: Color = _view._pcolor(int(x.get("pid", 0)))
			fx.mark(_call_spot(state, x), 3.4, 0.0, 0.09, {"shape": 17, "r": 2.8, "width": 0.24, "p": 1.0, "col": c})
			fx.mark(_call_spot(state, x), 7.0, 0.0, 0.08, {"shape": 17, "r": 6.5 - 3.6 * u, "width": 0.14, "p": 1.0, "col": Color(1.0, 0.4, 0.2), "fade": u})
	for x: Variant in gun.get("shells", []):
		if not (x is Dictionary and x.get("at") is Vector2):
			continue
		var at: Vector2 = x.at
		var left := float(x.get("t", now)) - now
		if left < -0.3 or not _view.here_too(at):
			continue
		var r := float(x.get("r", 7.0))
		var u := clampf(1.0 - left / CANNON_FLIGHT, 0.0, 1.0)
		var beat := 0.5 + 0.5 * sin(fx.now * (6.0 + 10.0 * u))
		var col := Color(1.0, 0.25, 0.12)
		fx.mark(at, r + 1.0, 0.0, 0.07, {"shape": 14, "r": r, "p": u, "col": col, "fade": 0.75 + 0.25 * u})
		fx.mark(at, r + 1.0, 0.0, 0.08, {"shape": 17, "r": r, "width": 0.3 + 0.2 * beat, "p": 1.0, "col": col.lerp(Color(1.0, 0.6, 0.3), beat * 0.5)})
		fx.mark(at, r + 1.0, 0.0, 0.08, {"shape": 17, "r": maxf(0.4, r * (1.0 - u)), "width": 0.18, "p": 1.0, "col": Color(1.0, 0.5, 0.25)})      # closes in on the middle
		_view._wants.append({"id": "cannon%s" % x.get("id", 0), "at": at, "h": 1.5, "c": col, "e": 1.2 + 1.8 * beat * u, "r": r + 4.0, "w": 2.0})
		if left < CANNON_FALL:                # it comes down steeply from the side it was fired from
			var k := clampf(left / CANNON_FALL, 0.0, 1.0)
			var from: Vector2 = x.from if x.get("from") is Vector2 else at + Vector2(-1, 0)
			var side := (from - at).normalized() * 16.0 * k
			var head := Vector3(at.x + side.x, 1.0 + 46.0 * k, at.y + side.y)
			var tail := head + Vector3(side.x, 46.0, side.y).normalized() * 5.0
			fx.line(11, tail, head, 1.3, Color(1.0, 0.7, 0.35))
			fx.glow(2, head, 2.0, 2.0, Color(1.0, 0.75, 0.4, 0.95))
			fx.decal(at + side * 0.3, Vector2(2.6, 1.7) * (1.3 - k), Color(0, 0, 0, 0.6), 0)


## The cannon speaks: smoke and a flash at headquarters for whoever stands there.
func _cannon_fire(e: Dictionary) -> void:
	if not e.get("from") is Vector2 or not _view.here_too(e.from):
		return
	var fx: ViewFx = _view.fx
	var from: Vector2 = e.from
	for b: Object in _view.near_builds:
		if b.kind == "hq" and b.solid and b.node and is_instance_valid(b.node) and b.mid.distance_to(from) < 6.0:
			BuildModels.fire(b.node, 0.0)
	var top := Vector3(from.x, 6.5, from.y)
	fx.spark(top, Vector3.ZERO, 0.2, 4.5, Color(1.0, 0.8, 0.5), 3)
	for i in 12:
		fx.spark(top, Vector3(_rng.randf_range(-1.4, 1.4), 2.0 + _rng.randf() * 2.5, _rng.randf_range(-0.6, 0.6)), 1.8, 1.4, Color(0.3, 0.31, 0.36, 0.45), 1, -0.2, 1.6)
	fx.cut(12, top, top + Vector3(0, 30.0, 0), 1.0, 0.5, Color(1.0, 0.8, 0.5))
	fx.ring(from, 7.0, 0.5, Color(1.0, 0.7, 0.35))
	fx.dust(from, 14, 2.2)
	_view.flash(from, 6.0, Color(1.0, 0.7, 0.35), 12.0, 20.0, 0.25)
	_view.shake(0.6 * clampf(1.0 - from.distance_to(_view.me_at) / 30.0, 0.0, 1.0))


## And lands: a mortar's blast, twice as wide.
func _cannon_land(e: Dictionary) -> void:
	if not e.get("at") is Vector2 or not _view.here_too(e.at):
		return
	var r := float(e.get("r", 7.0))
	_land({"to": e.at, "r": r})
	var fx: ViewFx = _view.fx
	fx.ring(e.at, r * 1.8, 0.7, Color(1.0, 0.75, 0.4))
	fx.burst(e.at, 0.8, 40, 16.0, 1.1, 0.2, Color(1.0, 0.5, 0.12), 0, 14.0)
	fx.cut(12, Vector3(e.at.x, 0.2, e.at.y), Vector3(e.at.x, 14.0, e.at.y), 2.4, 0.5, Color(1.0, 0.85, 0.6))
	_view.shake(1.0 * clampf(1.0 - e.at.distance_to(_view.me_at) / 40.0, 0.0, 1.0))


static func _on_arc(s: Dictionary, u: float) -> Vector3:
	var p: Vector2 = (s.from as Vector2).lerp(s.to, u)
	return Vector3(p.x, 1.7 * (1.0 - u) + s.peak * 4.0 * u * (1.0 - u), p.y)


func _fire(e: Dictionary) -> void:
	if not (e.get("from") is Vector2 and e.get("to") is Vector2):
		return
	var from: Vector2 = e.from
	var to: Vector2 = e.to
	if not (_view.here_too(from) or _view.here_too(to)):
		return
	var fx: ViewFx = _view.fx
	var way := (to - from).angle()
	_shells.append({"from": from, "to": to, "t": 0.0, "life": maxf(float(e.get("t", 1.5)), 0.2), "r": float(e.get("r", 3.0)), "peak": clampf(from.distance_to(to) * 0.3, 5.0, 13.0)})
	for b: Object in _view.builds.values():
		if b.kind == "mortar" and b.solid and b.node and is_instance_valid(b.node) and b.mid.distance_to(from) < 3.0:
			BuildModels.fire(b.node, way)
			_crew.fire(b.id)
			from = b.mid
	var u := Vector2.from_angle(way)
	fx.spark(Vector3(from.x + u.x * 0.5, 1.9, from.y + u.y * 0.5 + 0.2), Vector3.ZERO, 0.14, 2.2, Color(1.0, 0.8, 0.5), 3)
	for i in 6:
		fx.spark(Vector3(from.x + u.x * 0.5, 1.8, from.y + u.y * 0.5 + 0.2), Vector3(u.x * 1.5 + _rng.randf_range(-0.8, 0.8), 1.6 + _rng.randf(), u.y * 1.5), 1.3, 0.8, Color(0.3, 0.31, 0.36, 0.4), 1, -0.2, 2.0)
	fx.dust(from, 8, 1.3)
	fx.ring(from, 2.6, 0.3, Color(1.0, 0.7, 0.35))
	_view.flash(from, 2.2, Color(1.0, 0.7, 0.35), 7.0, 11.0, 0.18)


func _land(s: Dictionary) -> void:
	var fx: ViewFx = _view.fx
	var at: Vector2 = s.to
	var r: float = s.r
	fx.ring(at, r + 1.6, 0.45, Color(1.0, 0.6, 0.25))
	fx.play(at, r + 0.6, _rng.randf() * TAU, 0.06, 2.2, {"shape": 16, "r": r, "col": Color(1.0, 0.4, 0.1)})
	fx.spark(Vector3(at.x, 1.0, at.y + 0.3), Vector3.ZERO, 0.2, r * 2.8, Color(1.0, 0.8, 0.5), 3)
	fx.burst(at, 0.6, 34, 10.0, 0.9, 0.16, Color(1.0, 0.55, 0.15), 0, 14.0)
	fx.burst(at, 0.6, 12, 9.0, 0.5, 0.2, Color(1.0, 0.9, 0.7), 2)
	fx.burst(at, 0.4, 10, 6.0, 1.2, 0.22, Color(0.16, 0.16, 0.2), 0, 16.0)      # earth thrown up
	for i in 7:
		fx.spark(Vector3(at.x + _rng.randf_range(-1.0, 1.0), 0.6, at.y + _rng.randf_range(-0.5, 0.5)), Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(1.2, 2.6), 0), 2.6, 1.7, Color(0.07, 0.07, 0.09, 0.6), 1, -0.15, 0.8)
	fx.dust(at, 14, 2.6, Color(0.06, 0.06, 0.08, 0.75))
	_view.flash(at, 1.6, Color(1.0, 0.6, 0.25), 10.0, 17.0, 0.5)
	_view.shake(0.7 * clampf(1.0 - at.distance_to(_view.me_at) / 26.0, 0.0, 1.0))
	Audio.cue("shell_land", at)


# ---------------------------------------------------------------- team mates

## Somebody is down: where a mate has to stand, and the ring that fills while one does
func _step_down(_state: Dictionary, real: float) -> void:
	var fx: ViewFx = _view.fx
	for v: Object in _view.fighters.values():
		if not v.down or v.away or not _waits(_state, v.pid):
			_help.erase(v.pid)
			continue
		var by := false
		var pace := 1.0                     # 6.1: a Medic does it in a third of the time
		for o: Object in _view.fighters.values():
			if o != v and not o.down and not o.away and o.at.distance_to(v.at) <= REACH + 0.3 and _state.get("fighters", {}).get(o.pid, {}).get("help", false):
				by = true
				pace = maxf(pace, REVIVE / SimSiege.revive_hold(_state, o.pid))
		var t: float = minf(REVIVE, float(_help.get(v.pid, 0.0)) + real * pace) if by else 0.0
		_help[v.pid] = t
		var c: Color = v.color.lightened(0.25)
		fx.mark(v.at, REACH + 0.5, 0.0, 0.06, {"shape": 12, "r": REACH, "col": c, "fade": 0.7 + 0.3 * sin(fx.now * 4.0)})
		if t > 0.0:
			fx.mark(v.at, REACH + 0.6, 0.0, 0.08, {"shape": 17, "r": REACH, "width": 0.2, "p": t / REVIVE, "col": c})
			fx.decal(v.at, Vector2(4.4, 3.6), Color(c, 0.25 + 0.3 * t / REVIVE), 5, v.at.x)
			if _rng.randf() < real * (8.0 + 20.0 * t / REVIVE):
				var a := _rng.randf() * TAU
				fx.spark(Vector3(v.at.x + cos(a) * REACH * 0.8, 0.1, v.at.y + sin(a) * REACH * 0.5), Vector3(0, 1.9, 0), 0.8, 0.1, c, 0, -0.5)


## Can this fallen player still be helped up where they lie?
func _waits(state: Dictionary, pid: int) -> bool:
	return _fighting() or state.get("fallen", {}).has(pid)


## Seconds a mate has stood by this downed fighter, 0..REVIVE
func helped(pid: int) -> float:
	return float(_help.get(pid, 0.0))


func _revived(e: Dictionary) -> void:
	var v: Object = _view.fighters.get(int(e.get("pid", 0)))
	if v == null or v.away:
		return
	var fx: ViewFx = _view.fx
	var c: Color = v.color.lightened(0.3)
	_help.erase(v.pid)
	v.flash = 1.0
	fx.ring(v.at, 3.2, 0.5, c)
	fx.cut(12, Vector3(v.at.x, 0.1, v.at.y + 0.2), Vector3(v.at.x, 5.0, v.at.y + 0.2), 1.3, 0.45, c)
	fx.burst(v.at, 0.3, 26, 3.0, 1.0, 0.11, c, 0, -3.5)
	fx.spark(Vector3(v.at.x, 1.1, v.at.y + 0.3), Vector3.ZERO, 0.22, 3.2, Color(1.0, 1.0, 1.0, 0.9), 3)
	_view.flash(v.at, 1.6, c, 7.0, 11.0, 0.5)
	_view.overlay.number(v.at, 2.3, "BACK UP", c, 20, 1.2)


# ---------------------------------------------------------------- events

func event(e: Dictionary) -> void:
	match e.get("kind", ""):
		"shell":
			_fire(e)
		"cannon":
			if e.get("what", "") == "fire":
				_cannon_fire(e)
			elif e.get("what", "") == "land":
				_cannon_land(e)
		"revive":
			_revived(e)
		"siege":
			var at: Vector2 = e.at if e.get("at") is Vector2 else (_lord.at if _lord else lair)
			if at == Vector2.INF or not _view.here_too(at):
				return
			match e.get("what", ""):
				"start":
					_view.fx.ring(at, 18.0, 1.2, HIS)
					_view.shake(0.5)
				"stage":
					_view.fx.ring(at, 14.0, 0.9, HIS.lightened(0.2))
					_view.fx.dust(at, 16, 3.0)
					_view.shake(0.7)
				"breaker":
					if e.get("do", "") == "broke":      # his hide flies off in pieces
						_view.fx.ring(at, 9.0, 0.6, Color(1.0, 0.85, 0.6))
						_view.fx.ring(at, 15.0, 0.9, HIS.lightened(0.3))
						_view.fx.burst(at, 1.6, 40, 13.0, 1.0, 0.2, HIS.lightened(0.2), 0, 14.0)
						_view.flash(at, 2.2, Color(1.0, 0.85, 0.6), 9.0, 14.0, 0.3)
						_view.overlay.number(at, 3.4, "CRACKED", UiSkin.BONE, 24, 1.4)
						_view.shake(0.8)
				"lost", "retreat":
					for i in 3:
						_view.fx.ring(at, 8.0 + i * 7.0, 1.0 + i * 0.5, Color(0.55, 0.2, 0.9))
				"won":
					for i in 4:
						_view.fx.ring(at, 8.0 + i * 7.0, 0.8 + i * 0.5, Color(0.7, 1.0, 0.95))


# ---------------------------------------------------------------- flat over the world

func paint(o: Control) -> void:
	var state: Dictionary = _view._state
	var all: Dictionary = state.get("foes", {})
	if String(state.get("mode", "")) == "together":
		for fid: int in _view.foes:
			var v: Object = _view.foes[fid]
			var f: Variant = all.get(fid)
			if v.gone > 0.0 or v.act == "dead" or not f is Dictionary:
				continue
			var list := []
			for id: String in MARKS:
				var left: Variant = f.get(id, 0.0)
				if (left is float or left is int) and float(left) > 0.0:
					list.append([id, float(left)])
			if list.is_empty():
				continue
			var p: Vector2 = _view.world_to_screen(v.at, v.top + 0.2) - Vector2((list.size() - 1) * 14.0, 26.0)
			for q: Array in list:
				mark(o, q[0], p, clampf(q[1] / MARKS[q[0]][1], 0.0, 1.0))
				p.x += 28.0
	if _lord and _lord_t == _view._clock and _lord.act != "dead":
		var s := _siege()
		var warn: Variant = s.get("warn", {})
		var p: Vector2 = _view.world_to_screen(_lord.at, _lord.top + 0.45) - Vector2(0, 52)
		var hard := String(s.get("hard", ""))
		var warned: String = String(warn.get("family", "")) if warn is Dictionary else ""
		var twice := int(s.get("stage", 0)) >= 2
		if FAMILY.has(warned):                    # the new one beats in the middle, what he has now waits small beside it
			var left := maxf(0.0, float(warn.get("at", 0.0)) - float(state.get("t", 0.0)))
			var beat := 1.0 + 0.14 * absf(sin(_view.fx.now * (5.0 + 9.0 * clampf(1.0 - left / WARN, 0.0, 1.0))))
			if FAMILY.has(hard):
				badge(o, hard, p - Vector2(BADGE * 2.3, -6), BADGE * 0.6, -1.0, _view.fx.now)
			badge(o, warned, p, BADGE * beat, clampf(1.0 - left / WARN, 0.0, 1.0), _view.fx.now)
			o._text(p + Vector2(0, BADGE + 24), "HARDENING: %s IN %d" % [FAMILY[warned].word, ceili(left)], 15, color(warned))
		elif FAMILY.has(hard):
			var pop := 1.0 + 0.6 * maxf(0.0, 1.0 - _since * 3.0)
			if twice and FAMILY.has(_shed) and _shed != hard:      # what he gave up for it: small, grey, struck through
				var q := p - Vector2(BADGE * 2.3, -6)
				badge(o, _shed, q, BADGE * 0.6, -1.0, _view.fx.now, true)
			badge(o, hard, p, BADGE * pop, -1.0, _view.fx.now)
			if twice:                                 # two studs under the shield: his second skin
				for i in 2:
					o.draw_circle(p + Vector2((i - 0.5) * 16.0, BADGE * 1.15 + 9.0), 5.5, Color(0.02, 0.02, 0.05, 0.9))
					o.draw_circle(p + Vector2((i - 0.5) * 16.0, BADGE * 1.15 + 9.0), 3.5, color(hard))
			o._text(p + Vector2(0, BADGE + (38 if twice else 24)), "HARD TO " + FAMILY[hard].word, 14, color(hard))
	for v: Object in _view.fighters.values():
		if v.down and not v.away and v.pid != _view.me:
			_downed(o, v)
	var gun: Variant = state.get("cannon", {})
	if gun is Dictionary and not _view.inside:      # the seconds over each warning circle
		var told := {}                    # 5.14: a shot that was called, once for each target
		for x: Variant in gun.get("calls", []):
			if x is Dictionary and _call_spot(state, x) != Vector2.INF:
				var key := "%s%d" % [x.get("of", ""), int(x.get("tid", 0))]
				told[key] = [_call_spot(state, x), int(told[key][1]) + 1 if told.has(key) else 1, int(x.get("pid", 0))]
		for l: Array in told.values():
			o._text(_view.world_to_screen(l[0], 0.0) + Vector2(0, 42), "SHOT CALLED" + ("" if l[1] == 1 else " x%d" % l[1]), 14, _view._pcolor(l[2]).lightened(0.35))
		for x: Variant in gun.get("shells", []):
			if x is Dictionary and x.get("at") is Vector2 and _view.here_too(x.at):
				var left := float(x.get("t", 0.0)) - float(state.get("t", 0.0))
				if left > 0.0:
					var p: Vector2 = _view.world_to_screen(x.at, 0.3)
					o._text(p + Vector2(0, -8), "CANNON SHELL", 14, Color(1.0, 0.55, 0.4))
					o._text(p + Vector2(0, 26), str(ceili(left)), 30, Color(1.0, 0.9, 0.8))


## The sign over somebody who is down: a cross that calls for help, and the ring of the three seconds
func _downed(o: Control, v: Object) -> void:
	var now: float = _view.fx.now
	var on := _waits(_view._state, v.pid)
	var p: Vector2 = _view.world_to_screen(v.at, 1.5) - Vector2(0, 26.0 + 4.0 * sin(now * 4.0))
	var area := o.get_viewport_rect().grow(-60.0)
	var far := not area.has_point(p)
	if far:                                       # out of sight: at the edge of the screen, towards them
		var flat: Vector2 = (v.at - _view.me_at) * Vector2(1.0, 0.707)
		var u := flat.normalized()
		p = area.get_center() + u * minf(area.size.x * 0.5 / maxf(absf(u.x), 0.001), area.size.y * 0.5 / maxf(absf(u.y), 0.001))
	if not on:
		o._text(p, "%s is down" % v.title, 13, Color(0.75, 0.75, 0.8))
		return
	var t := helped(v.pid) / REVIVE
	var beat := 0.5 + 0.5 * sin(now * 7.0)
	var red := Color(1.0, 0.16, 0.2)
	o.draw_circle(p, 21.0 + 5.0 * beat, Color(red, 0.22 * (1.0 - beat)))
	o.draw_circle(p, 17.0, Color(0.02, 0.02, 0.05, 0.9))
	o.draw_circle(p, 13.0, red.darkened(0.15 * beat))
	o.draw_rect(Rect2(p - Vector2(3, 9), Vector2(6, 18)), Color.WHITE)
	o.draw_rect(Rect2(p - Vector2(9, 3), Vector2(18, 6)), Color.WHITE)
	o.draw_arc(p, 17.0, 0, TAU, 32, Color(v.color, 0.35), 3.0)
	if t > 0.0:
		o.draw_arc(p, 17.0, -PI / 2, -PI / 2 + TAU * t, 32, v.color.lightened(0.4), 5.0)
	o._text(p - Vector2(0, 26), v.title, 14, v.color.lightened(0.35))
	o._text(p + Vector2(0, 36), "REVIVING" if t > 0.0 else ("DOWN  %d m" % roundi(v.at.distance_to(_view.me_at)) if far else "DOWN: STAND BY THEM"), 12, Color(1.0, 0.9, 0.85) if t > 0.0 else Color(1.0, 0.55, 0.5))


## What he is hardened against, on a shield. k: 0..1 while it is only announced (the rim fills), -1 once it holds
static func badge(o: CanvasItem, family: String, at: Vector2, s: float, k: float, now: float = 0.0, gone := false) -> void:
	var c := color(family)
	if gone:                                      # one he has shed
		c = c.lerp(Color(0.5, 0.5, 0.56), 0.75)
	var pts := PackedVector2Array()
	for q: Vector2 in [Vector2(-0.9, -1.0), Vector2(0.9, -1.0), Vector2(0.9, 0.15), Vector2(0.0, 1.15), Vector2(-0.9, 0.15)]:
		pts.append(at + q * s)
	var blink := 1.0 if k < 0.0 else 0.45 + 0.55 * absf(sin(now * (5.0 + 9.0 * k)))
	o.draw_colored_polygon(pts, Color(0.02, 0.02, 0.05, 0.92))
	pts.append(pts[0])
	if k < 0.0:
		o.draw_colored_polygon(pts.slice(0, 5), Color(c, 0.16))
		o.draw_polyline(pts, c, maxf(3.0, s * 0.16))
	else:
		o.draw_polyline(pts, Color(c, 0.3), 2.0)
		o.draw_arc(at + Vector2(0, s * 0.05), s * 1.45, -PI / 2, -PI / 2 + TAU * k, 32, Color(c, blink), 3.0)
	glyph(o, family, at - Vector2(0, s * 0.08), s * 0.62, Color(c, blink))
	if gone:
		o.draw_line(at + Vector2(-1.1, 1.0) * s, at + Vector2(1.1, -1.0) * s, Color(0.02, 0.02, 0.05, 0.95), maxf(5.0, s * 0.34))
		o.draw_line(at + Vector2(-1.1, 1.0) * s, at + Vector2(1.1, -1.0) * s, Color(0.85, 0.85, 0.9), maxf(2.0, s * 0.14))


## The four families as signs: a blade, a bullet, a burst, a rune. s = half its size in pixels
static func glyph(o: CanvasItem, family: String, at: Vector2, s: float, c: Color) -> void:
	match family:
		"blade":
			var u := Vector2(0.707, -0.707)
			var n := Vector2(0.707, 0.707)
			var hilt := at - u * s * 0.45
			o.draw_colored_polygon(PackedVector2Array([hilt - n * s * 0.17, at + u * s * 0.75 - n * s * 0.17, at + u * s * 1.05, at + u * s * 0.75 + n * s * 0.17, hilt + n * s * 0.17]), c)
			o.draw_line(hilt - n * s * 0.5, hilt + n * s * 0.5, c, maxf(2.0, s * 0.2))
			o.draw_line(hilt, at - u * s * 1.0, c, maxf(2.0, s * 0.22))
		"gun":
			o.draw_colored_polygon(PackedVector2Array([at + Vector2(-0.3, 0.5) * s, at + Vector2(-0.3, -0.2) * s, at + Vector2(-0.2, -0.65) * s, at + Vector2(0, -1.0) * s, at + Vector2(0.2, -0.65) * s, at + Vector2(0.3, -0.2) * s, at + Vector2(0.3, 0.5) * s]), c)
			o.draw_rect(Rect2(at + Vector2(-0.4, 0.66) * s, Vector2(0.8, 0.26) * s), c)
		"blast":
			var pts := PackedVector2Array()
			for i in 16:
				pts.append(at + Vector2.from_angle(i * TAU / 16.0 - PI / 2) * s * (1.05 if i % 2 == 0 else 0.42))
			o.draw_colored_polygon(pts, c)
		"spell":
			var pts := PackedVector2Array([at + Vector2(0, -1.0) * s, at + Vector2(0.75, 0) * s, at + Vector2(0, 1.0) * s, at + Vector2(-0.75, 0) * s, at + Vector2(0, -1.0) * s])
			o.draw_polyline(pts, c, maxf(2.0, s * 0.2))
			o.draw_circle(at, s * 0.24, c)
			o.draw_arc(at, s * 0.52, PI * 0.15, PI * 0.85, 8, c, maxf(1.5, s * 0.13))


## One of the three marks a creature can carry, with a rim that runs down: "mark" a reticle, "pin" a nail, "crack" a split
static func mark(o: CanvasItem, id: String, at: Vector2, left: float) -> void:
	var c: Color = MARKS[id][0]
	o.draw_circle(at, 12.0, Color(0.02, 0.02, 0.05, 0.9))
	o.draw_arc(at, 12.0, -PI / 2, -PI / 2 + TAU * left, 24, c, 2.5)
	match id:
		"mark":
			o.draw_arc(at, 5.0, 0, TAU, 16, c, 2.0)
			for i in 4:
				var u := Vector2.from_angle(i * PI * 0.5)
				o.draw_line(at + u * 3.0, at + u * 8.5, c, 2.0)
		"pin":
			o.draw_line(at + Vector2(-4.5, -6), at + Vector2(4.5, -6), c, 3.0)
			o.draw_line(at + Vector2(0, -6), at + Vector2(0, 3), c, 3.0)
			o.draw_colored_polygon(PackedVector2Array([at + Vector2(-3, 2), at + Vector2(3, 2), at + Vector2(0, 8.5)]), c)
		"crack":
			o.draw_polyline(PackedVector2Array([at + Vector2(-1, -8), at + Vector2(3, -2.5), at + Vector2(-3, 1), at + Vector2(1.5, 8)]), c, 2.5)
			o.draw_line(at + Vector2(3, -2.5), at + Vector2(6.5, -4.5), c, 2.0)
			o.draw_line(at + Vector2(-3, 1), at + Vector2(-6.5, 3), c, 2.0)
		"short":                               # 6.1: the Engineer's bolt, the Medic's drop, the Mage's flake
			o.draw_colored_polygon(PackedVector2Array([at + Vector2(2.5, -8.5), at + Vector2(-5, 1), at + Vector2(-0.5, 1), at + Vector2(-2.5, 8.5), at + Vector2(5, -1.5), at + Vector2(0.5, -1.5)]), c)
		"dose":
			o.draw_circle(at + Vector2(0, 2.5), 5.0, c)
			o.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -8.5), at + Vector2(4.4, 0.5), at + Vector2(-4.4, 0.5)]), c)
		"cold":
			for i in 3:
				var u := Vector2.from_angle(PI / 6.0 + i * PI / 3.0) * 8.0
				o.draw_line(at - u, at + u, c, 2.0)
				for q: float in [-1.0, 1.0]:
					o.draw_line(at + u * q * 0.55, at + u.rotated(0.55) * q * 0.95, c, 1.5)
