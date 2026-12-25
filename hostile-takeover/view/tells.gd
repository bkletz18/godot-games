extends RefCounted
## What sets somebody apart at a glance: elites and their traits, what burns or freezes, traits on the weapon in a hand, bosses' entrances,
## phases and deaths, rivals' raids and buildings you may attack, and loot lying on the ground in the colour of its tier.
## Trait ids and colours come from Gear.TRAITS. A foe may carry "elite": rank 1 or 2, "traits": [ids], "from": who sent it, and any of the
## seconds-left fields in STATES. Unknown ids just get their colour.

const STATES := {"fire": ["burn", "burning", "fire"], "cold": ["chill", "cold", "frozen", "freeze"], "shell": ["shell", "insured"]}
const FAMILY := {"inflammatory": "fire", "combustible": "fire", "burnout": "fire", "sponsored": "fire", "final": "fire", "coldcalling": "cold", "frozen": "cold", "shocking": "shock", "networking": "shock",
	"vampiric": "blood", "clawback": "blood", "leveraged": "blood", "overdrawn": "blood", "desperate": "blood", "contagious": "blood", "spellbound": "arcane", "echoing": "arcane", "acquisitive": "arcane"}
const PAPER := Color("efe6cf")
const LAST := {"warden": 2.6, "foreman": 2.6, "repo": 2.4, "board": 4.4}      # seconds a boss takes to go
const PHASE := {"repo": [Color(1.0, 0.55, 0.14), Color(1.0, 0.38, 0.10), Color(1.0, 0.22, 0.10)], "board": [Color(1.0, 0.88, 0.55), Color(1.0, 0.45, 0.3), Color(0.80, 0.62, 1.0)]}

var _view: Node3D
var _rng := RandomNumberGenerator.new()
var _entry := {}                       # boss fid -> seconds since it came
var _landed := {}
var _raids: Array[Dictionary] = []     # {"from","on","at","left","what"}
var _ruins: Array[Dictionary] = []
var _loot: Array[Dictionary] = []      # {"node","from","at","t","c","tier","text","stay"}
var _fell := Vector2.INF               # where something that carries items just died
var _fell_t := 9.0
var _haul_t := 9.0                     # seconds since a haul was shown, so its items don't show twice
var _named := {}                       # trait -> when its name was last shown
var _echo := {}                        # fid -> second shadow of an "echoing" elite


func _init(view: Node3D) -> void:
	_view = view


func clear() -> void:
	for a: Array in [_raids, _ruins, _loot]:
		a.clear()
	for d: Dictionary in [_entry, _landed, _echo, _named]:
		d.clear()
	_fell = Vector2.INF


# ---------------------------------------------------------------- creatures

static func _on(f: Dictionary, what: String) -> bool:
	for k: String in STATES[what]:
		var n: Variant = f.get(k, 0)
		if (n is float or n is int or n is bool) and float(n) > 0.0 or n is Dictionary and not n.is_empty():
			return true
	return false


static func trait_color(id: String) -> Color:
	return Gear.TRAITS.get(id, {}).get("color", Color("ffc24a"))


## The one colour of an elite
func tone(v: Object) -> Color:
	if v.lead != "":                      # 5.9: a leader wears the colour of the move it carries
		return Fighter.Specials.color(v.lead)
	return trait_color(v.traits[0]) if v.traits.size() > 0 else Color("ffc24a")


## What it falls apart into
func ash(v: Object) -> Color:
	if v.kind == "board":
		return PAPER
	if v.from:
		return _view._color(v.from)
	if v.kind in _view.BIG:
		return _view.HOT[v.kind]
	return tone(v) if v.elite else Color(0.62, 0.28, 1.0)


## Signs on a living creature. Gives back the tint it should wear.
func foe(v: Object, f: Dictionary, delta: float, tint: Vector4) -> Vector4:
	var fx: ViewFx = _view.fx
	var at: Vector2 = v.at
	var top: float = v.top
	var wide: float = _view.w_of(v)
	var danger: bool = tint.w > 0.0 and tint.y < 0.2              # a red attack's colour always wins
	if _on(f, "fire"):
		_embers(at, top, wide, delta * 26.0, Color(1.0, 0.5, 0.12), -1.6)
		fx.decal(at, Vector2(3.6, 2.8) * wide, Color(1.0, 0.4, 0.08, 0.5), 5, at.x)
		if not danger:
			tint = Vector4(1.0, 0.55, 0.25, 0.45)
	if _on(f, "cold"):
		fx.decal(at, Vector2(3.0, 2.2) * wide, Color(0.4, 0.8, 1.0, 0.45), 1)
		if _rng.randf() < delta * 8.0:
			fx.spark(Vector3(at.x + _rng.randf_range(-wide, wide), top * _rng.randf(), at.y + 0.1), Vector3(0, -0.4, 0), 0.8, 0.12, Color(0.75, 0.95, 1.0), 0)
		if not danger:
			tint = Vector4(0.45, 0.82, 1.0, 0.7)
	if float(f.get("mark", 0.0)) > 0.0 and String(_view._state.get("mode", "")) != "together":      # papers have been served (together "mark" is a blade's mark: siege.gd)
		fx.spark(Vector3(at.x + v.flip * wide * 0.3, top * 0.62, at.y + 0.3), Vector3.ZERO, 0.09, 0.6, PAPER, 4)
	if v.elite:
		var c := tone(v)
		fx.mark(at, wide * 1.4 + 0.5, 0.0, 0.07, {"shape": 15, "r": wide * 1.4 + 0.2, "col": c, "fade": 0.26})
		fx.decal(at, Vector2(5.0, 4.0) * wide, Color(c, 0.22), 5, at.y)
	for id: String in v.traits:
		var c := trait_color(id)
		match id:
			"inflammatory":
				_embers(at, top, wide, delta * 16.0, c, 6.0)
			"fasttracked":
				if v.act == "walk" or v.act == "attack":
					var back := Vector2.from_angle(v.dir) * -1.0
					for i in 2:
						var y := top * (0.3 + 0.35 * i)
						fx.line(12, Vector3(at.x + back.x * (wide + 1.7), y, at.y + back.y * 1.6 - 0.1), Vector3(at.x, y, at.y - 0.1), 0.22, Color(c, 0.75), 0.25)
			"coldcalling":
				fx.decal(at, Vector2(4.4, 3.2) * wide, Color(c, 0.35), 1)
				if fmod(fx.now + at.x, 1.3) < 0.45 and _rng.randf() < delta * 30.0:
					fx.spark(Vector3(at.x + v.flip * wide * 0.7, top * 0.78, at.y + 0.2), Vector3(v.flip * 1.4, 0.2, 0.2), 0.9, 0.55, Color(0.75, 0.92, 1.0, 0.35), 1, -0.2, 1.5)
			"combustible":
				var weak: float = 1.0 - v.hp / maxf(v.full, 1.0)
				var beat := 0.5 + 0.5 * sin(fx.now * (4.0 + 16.0 * weak))
				fx.glow(2, Vector3(at.x, top * 0.5, at.y + 0.25), (1.6 + weak * 2.4) * wide, (1.2 + weak * 1.8) * wide, Color(c, (0.25 + 0.5 * weak) * beat))
				if not danger:
					tint = Vector4(1.0, 0.6, 0.2, 0.2 + 0.5 * weak * beat)
			"echoing":
				_shadow(v, c)
			"insured":
				if not (f.get("risen", false) or f.get("saved", false)):
					fx.glow(1, Vector3(at.x, top * 0.46, at.y + 0.3), wide * 2.7 + 0.6, top * 1.02, Color(c, 0.42), 1.0)
			"leveraged":
				fx.decal(at, Vector2(5.0, 4.0) * wide, Color(1.0, 0.1, 0.08, 0.45), 5, at.x)
				if not danger:
					tint = Vector4(1.0, 0.3, 0.25, 0.4)
			"weighty":
				for s: float in [-1.0, 1.0]:
					var a := Vector3(at.x + s * wide * 0.35, top * 0.70, at.y + 0.18)
					fx.line(14, a, a + Vector3(s * wide * 0.85, top * 0.16, 0), wide * 0.7, Color(0.62, 0.62, 0.68), 0.4)
			"clawback":
				var d := at.distance_to(_view.me_at)
				if d < 9.0:
					var a := Vector3(_view.me_at.x, 1.0, _view.me_at.y + 0.1)
					var b := Vector3(at.x, top * 0.5, at.y + 0.1)
					for i in 2:
						fx.line(12, a + Vector3(0, i * 0.3, 0), b - Vector3(0, i * 0.4, 0), 0.10, Color(c, (0.75 - d * 0.06) * (0.6 + 0.4 * sin(fx.now * 5.0 + i * 2.0))), 0.3)
			"sponsored":
				var a: float = fx.now * 3.6
				var q := at + Vector2(cos(a) * (wide + 0.5), sin(a) * 0.6)
				fx.glow(2, Vector3(q.x, top * 0.72, q.y), 0.9, 0.6, c)
			_:
				if _rng.randf() < delta * 6.0:
					_embers(at, top, wide, 1.0, c, -0.6)
	return tint


func _embers(at: Vector2, top: float, wide: float, n: float, c: Color, fall: float) -> void:
	if _rng.randf() < n:
		_view.fx.spark(Vector3(at.x + _rng.randf_range(-0.7, 0.7) * wide, top * _rng.randf_range(0.35, 0.95), at.y + 0.2), Vector3(_rng.randf_range(-0.4, 0.4), 0.5, 0), 0.7, 0.13, c, 0, fall)


## The same picture again, a beat late
func _shadow(v: Object, c: Color) -> void:
	var fid := -1
	for id: int in _view.foes:
		if _view.foes[id] == v:
			fid = id
	var e: Dictionary = _echo.get(fid, {})
	if e.is_empty() or not is_instance_valid(e.node):
		e = {"node": _view._stand("foe_%s_idle" % v.kind), "past": []}
		_echo[fid] = e
	e.seen = _view._clock
	e.past.append([v.node.transform, v.node.material_override, v.flip, v.node.get_instance_shader_parameter("i_box"), v.node.get_instance_shader_parameter("i_at"), v.node.mesh, v.node.get_instance_shader_parameter("i_pose"), v.node.get_instance_shader_parameter("i_was")])
	if e.past.size() > 9:
		var p: Array = e.past.pop_front()
		var n: MeshInstance3D = e.node
		n.transform = p[0]
		n.position += Vector3(-p[2] * 0.35, 0.05, -0.12)
		n.material_override = p[1]
		n.set_instance_shader_parameter("i_flip", p[2])
		if p[3] != null:                      # a drawn move: the same small picture too
			n.set_instance_shader_parameter("i_box", p[3])
			n.set_instance_shader_parameter("i_at", p[4])
		n.mesh = p[5]
		if p[6] != null:                      # a true body: the same moment of its move
			n.set_instance_shader_parameter("i_pose", p[6])
			n.set_instance_shader_parameter("i_was", p[7] if p[7] != null else p[6])
		n.set_instance_shader_parameter("i_tint", Vector4(c.r, c.g, c.b, 1.0))
		n.set_instance_shader_parameter("i_edge", Color(c, 0.8))
		n.set_instance_shader_parameter("i_fx", Vector4(0, 1.5, 0.45, 0.6))


## Every frame while it goes. Gives back how long that takes.
func dying(v: Object, delta: float) -> float:
	var fx: ViewFx = _view.fx
	var k: float = v.gone
	match v.kind:
		"board":                              # light breaks out of him, then he is only paper
			if _rng.randf() < delta * 60.0:
				_paper(v.at, v.top * _rng.randf(), 1, 4.0, 2.6)
			if k < 3.4 and _rng.randf() < delta * (4.0 + k * 5.0):
				var a := _rng.randf() * TAU
				var m := Vector3(v.at.x, v.top * 0.55, v.at.y + 0.4)
				fx.cut(12, m, m + Vector3(cos(a), sin(a), 0) * (5.0 + k * 3.0), 0.7 + k * 0.3, 0.45, Color(1.0, 0.93, 0.72))
			fx.glow(0, Vector3(v.at.x, 9.0, v.at.y), 2.0 + k * 1.5, 18.0, Color(1.0, 0.9, 0.65, minf(1.0, k)), 0.0, 1.0)
			if v.spin < 1.0 and k > 3.3:
				v.spin = 1.0
				_view._white = 1.0
				_view.shake(1.25)
				_paper(v.at, 3.5, 130, 13.0, 4.5)
				for i in 3:
					fx.ring(v.at, 9.0 + i * 8.0, 0.8 + i * 0.4, Color(1.0, 0.9, 0.65))
				Audio.cue("finisher")
		"repo":
			if _rng.randf() < delta * 45.0:
				fx.burst(v.at, v.top * _rng.randf(), 1, 5.0, 1.4, 0.24, Color(1.0, 0.80, 0.3), 5, 11.0)
	if v.kind in _view.BIG:
		return LAST[v.kind]
	return 1.1 if v.elite else (0.4 if v.from else 0.55)


func _paper(at: Vector2, y: float, n: int, speed: float, life: float) -> void:
	_view.fx.burst(at, y, n, speed, life, 0.46, PAPER, 4, 1.3)


## Bosses. d holds how it stands this frame; gives it back changed.
func boss_pose(v: Object, f: Dictionary, delta: float, d: Dictionary) -> Dictionary:
	var fx: ViewFx = _view.fx
	if not PHASE.has(v.kind):
		return d
	var fid := int(_view._state.get("boss", 0))
	var c: Color = PHASE[v.kind][clampi(v.phase - 1, 0, 2)]
	if not _entry.has(fid):
		_entry[fid] = 0.0 if v.act in ["roar", "spawn"] and v.t < 1.0 else 99.0
	var t: float = _entry[fid] + delta
	if v.act in ["attack", "stagger", "held"]:       # the fight has started: no more show
		t = maxf(t, 9.0)
	_entry[fid] = t
	if v.act != "dead" and v.act != "attack":
		d.edge = Color(c, 0.75)
	if v.kind == "repo":
		if t < 0.55:                              # drops out of the sky
			d.lift = 20.0 * (1.0 - pow(t / 0.55, 2.0))
			d.pose = "slam"
			fx.decal(v.at, Vector2(6, 4) * (t / 0.55), Color(0, 0, 0, 0.9), 0)
		elif not _landed.has(fid):
			_landed[fid] = true
			if t < 5.0:
				for i in 3:
					fx.ring(v.at, 7.0 + i * 6.0, 0.6 + i * 0.35, c)
				fx.play(v.at, 6.0, 0.4, 0.06, 4.0, {"shape": 16, "r": 5.4, "col": c})
				fx.dust(v.at, 26, 3.0)
				fx.burst(v.at, 0.4, 30, 9.0, 1.4, 0.24, Color(1.0, 0.8, 0.3), 5, 12.0)
				for i in 7:
					var a := i * TAU / 7.0 + 0.2
					fx.cut(15, Vector3(v.at.x, 0.3, v.at.y), Vector3(v.at.x + cos(a) * 9.0, 0.1, v.at.y + sin(a) * 9.0), 0.55, 1.1, c)
				_view.shake(1.25)
				_view.hitstop(0.1)
				Audio.cue("chain_slam", v.at)
		if v.act != "dead":
			_chain(v, f, c)
		if v.open and v.act != "dead":            # the shield hangs aside: now
			d.edge = Color(1.0, 0.9, 0.5, 1.0)
			fx.mark(v.at, 3.6, v.dir, 0.08, {"shape": 7, "r": 2.6, "half_a": 1.0, "p": 0.6 + 0.4 * sin(fx.now * 9.0), "col": _view.GOLD, "fade": 0.8})
	else:
		if t < 2.0 and v.act != "dead":            # pages fly together into a man
			d.melt = clampf(1.0 - t / 1.8, 0, 1)
			d.edge = PAPER
			fx.glow(0, Vector3(v.at.x, 10.0, v.at.y), 5.0 * minf(1.0, t * 2.0), 20.0, Color(1.0, 0.9, 0.62, 0.9 * (1.0 - t / 2.2)), 0.0, 2.0)
			for i in 2:
				if _rng.randf() < delta * 60.0:
					var a := _rng.randf() * TAU
					var r := _rng.randf_range(4.0, 8.0)
					fx.spark(Vector3(v.at.x + cos(a) * r, _rng.randf() * v.top, v.at.y + sin(a) * r), Vector3(-cos(a) * r * 1.4, 0.6, -sin(a) * r * 1.4), 0.75, 0.5, PAPER, 4)
		elif v.act != "dead":
			var rate: float = 5.0 + 5.0 * v.phase
			if _rng.randf() < delta * rate:       # contracts circle him
				var a := _rng.randf() * TAU
				var r := _rng.randf_range(2.0, 3.6)
				fx.spark(Vector3(v.at.x + cos(a) * r, _rng.randf_range(0.6, v.top), v.at.y + sin(a) * r), Vector3(-sin(a) * 3.0, 0.7, cos(a) * 3.0), 1.5, 0.40, PAPER.lerp(c, 0.35), 4)
			fx.decal(v.at, Vector2(9, 7), Color(c, 0.35), 5)
			if v.phase >= 2:
				fx.mark(v.at, 4.4, fx.now * 0.3, 0.06, {"shape": 15, "r": 3.8, "col": c, "fade": 0.35 + 0.15 * v.phase})
			if v.phase >= 3:
				fx.glow(0, Vector3(v.at.x, 6.0, v.at.y - 0.2), 4.0, 13.0, Color(c, 0.45), 0.0, 3.0)
				d.glow = maxf(d.glow, 1.7)
	return d


## The Repo Man's chain: whirls over his head while he winds up a long attack and flies out along it. Otherwise his picture has it
func _chain(v: Object, f: Dictionary, c: Color) -> void:
	var fx: ViewFx = _view.fx
	var hand := Vector3(v.at.x + v.flip * v.top * 0.26, v.top * 0.48, v.at.y + 0.3)
	if WorldView.Body.has(v.kind):             # his own right hand, thrown out ahead of him
		var way: Vector2 = Vector2.from_angle(v.dir) * float(v.top) * 0.42
		hand = Vector3(v.at.x + way.x, v.top * 0.5, v.at.y + way.y + 0.1)
	var a: Dictionary = f.get("atk", {})
	if v.act == "attack" and not a.is_empty():
		var wind: float = a.windup
		var hot := clampf(v.t / wind, 0, 1)
		var far: bool = a.get("drag", false) or a.get("name", "") == "chain"
		if v.t < wind and far:                   # round and round over his head
			var s: float = v.t * 13.0
			var up := Vector3(v.at.x, v.top * 1.0, v.at.y + 0.2)
			fx.line(15, up, up + Vector3(cos(s) * 2.6, sin(s) * 0.5, sin(s) * 1.0), 0.5, c, hot)
			return
		if v.t >= wind and far and v.t < wind + a.active + 0.35:
			var k := clampf((v.t - wind) / maxf(a.active, 0.08), 0, 1)
			var u := Vector2.from_angle(a.dir) * float(a.r) * k
			fx.line(15, hand, Vector3(a.at.x + u.x, 0.9, a.at.y + u.y), 0.6, c, 1.0)
			fx.spark(Vector3(a.at.x + u.x, 0.9, a.at.y + u.y), Vector3.ZERO, 0.1, 1.6, c, 3)
			return


# ---------------------------------------------------------------- the weapon in a hand

## The item a company's fighter holds now, or {}
func item_of(pid: int, gun: bool) -> Dictionary:
	var c := Sim.look(_view._state, pid)
	return Gear.item_of(c, int(c.get("gun_item" if gun else "item", 0))) if c.has("items") else {}


## Lights up a weapon with traits. Gives back the colour of its edge.
func weapon(v: Object, item: Dictionary, delta: float, c: Color) -> Color:
	var traits: Array = item.get("traits", [])
	if traits.is_empty():
		return c
	var fx: ViewFx = _view.fx
	var n := 0
	for id: String in traits:
		var tc := trait_color(id)
		if _rng.randf() < delta * 9.0 / traits.size():
			var p: Vector3 = v.hold.transform * Vector3(_rng.randf_range(-0.1, 0.5), 0.5, 0)
			match FAMILY.get(id, ""):
				"fire": fx.spark(p, Vector3(0, 0.9, 0), 0.55, 0.14, tc, 0, -1.2)
				"cold": fx.spark(p, Vector3(0, -0.2, 0), 0.9, 0.34, Color(tc, 0.3), 1, 0.3)
				"shock": fx.spark(p, Vector3(_rng.randf_range(-3, 3), _rng.randf_range(-2, 3), 0), 0.13, 0.10, tc, 2)
				"blood": fx.spark(p, Vector3.ZERO, 0.6, 0.12, tc, 0, 9.0)
				"arcane": fx.spark(p, Vector3(_rng.randf_range(-0.5, 0.5), 0.4, 0), 0.7, 0.45, tc, 3)
				_: fx.spark(p, Vector3.ZERO, 0.3, 0.55, tc, 3)
		n += 1
	var i := int(fx.now * 0.8) % n                 # more than one trait: the edge drifts from one to the next
	return trait_color(traits[i]).lerp(trait_color(traits[(i + 1) % n]), smoothstep(0.6, 1.0, fmod(fx.now * 0.8, 1.0)))


## A trait has just done something. Its name shows now and then, not every time.
func trait_shown(id: String, at: Vector2, mine: bool) -> void:
	var fx: ViewFx = _view.fx
	var c := trait_color(id)
	fx.burst(at, 1.2, 9, 4.0, 0.5, 0.12, c, 0, 2.0)
	var saved := id == "insured"
	if saved:
		fx.ring(at, 7.0, 0.7, c)
		fx.glow(0, Vector3(at.x, 4.0, at.y), 2.0, 9.0, c)
		fx.burst(at, 1.0, 40, 7.0, 1.0, 0.15, c, 0, 3.0)
		_view._white = maxf(_view._white, 0.25)
		Audio.cue("ward", at)
	if (mine or saved) and _view._clock - float(_named.get(id, -9.0)) > (4.0 if not saved else 0.0):
		_named[id] = _view._clock
		_view.overlay.number(at, 2.5, Gear.TRAITS.get(id, {}).get("title", id), c.lightened(0.2), 15, 0.9)


# ---------------------------------------------------------------- rivals

## Does the rule book let me hit this company's buildings right now?
func at_war(cid: int) -> bool:
	var all: Dictionary = _view._state.get("companies", {})
	var t: float = _view._state.get("t", 0.0)
	return float(all.get(_view.firm, {}).get("feud", {}).get(cid, 0.0)) > t or float(all.get(cid, {}).get("feud", {}).get(_view.firm, 0.0)) > t


## A rival's building lost health
func struck(v: Object, lost: float) -> void:
	var fx: ViewFx = _view.fx
	var p := Vector2(clampf(_view.me_at.x, v.mid.x - v.size.x * 0.45, v.mid.x + v.size.x * 0.45), v.front + 0.1)
	v.flash = 0.8
	fx.burst(p, 1.2, 10, 6.0, 0.7, 0.18, Color(0.36, 0.38, 0.45), 0, 15.0)
	fx.burst(p, 1.2, 7, 7.0, 0.3, 0.12, Color(1.0, 0.75, 0.4), 2)
	if Settings.v("numbers"):
		_view.overlay.number(p, 1.8, str(roundi(lost)), Color(1.0, 0.72, 0.5), 20, 0.7)
	Audio.cue("wall_hit", p)


## Takes over a building's picture when it is gone and lets it fall
func collapse(v: Object) -> void:
	if v.solid:
		_view.models.set_edge(v.node, Color(1.0, 0.42, 0.1), 0.8)
	else:
		v.node.set_instance_shader_parameter("i_edge", Color(1.0, 0.42, 0.1, 1.0))
	_ruins.append({"solid": v.solid, "node": v.node, "t": 0.0, "mid": v.mid, "front": v.front, "size": v.size, "side": 1.0 if _rng.randf() < 0.5 else -1.0, "scale": v.node.scale})


# ---------------------------------------------------------------- loot

## Goods {good: n} and items [{"base","tier","traits"}] fly out of a place, lie there glowing for a moment, then come to you.
func throw_loot(at: Vector2, goods: Dictionary, items: Array, wait: float = 0.0) -> void:
	var list := []
	for good: String in goods:
		var c: Color = {"essence": Color(0.5, 1.0, 0.85), "voidglass": Color(0.7, 0.55, 1.0), "heartstone": Color(1.0, 0.4, 0.55)}.get(good, Color(0.8, 0.9, 1.0))
		for i in clampi(int(goods[good]) / 4, 1, 4):
			list.append(["icon_" + good, c, -1, "+%d %s" % [int(goods[good]), Defs.GOODS.get(good, {}).get("title", good)] if i == 0 else ""])
	for it: Dictionary in items:
		var tier := clampi(int(it.get("tier", 0)), 0, 3)
		list.append(["gear_" + String(it.get("base", "pipe")), _view.TIER[tier], tier, Gear.item_title(it)])
	for i in mini(list.size(), 14):
		var e: Array = list[i]
		var n: MeshInstance3D = _view._stand(e[0])
		var info := Art.info(e[0])
		n.scale = Vector3(info.w, info.h, 1) * (0.8 if e[2] < 0 else 1.3) / maxf(info.w, info.h)
		n.visible = false
		var a := PI * 0.5 + (i - (mini(list.size(), 14) - 1) * 0.5) * minf(0.5, 2.8 / list.size())
		var far := _rng.randf_range(2.2, 3.6)
		_loot.append({"node": n, "from": at, "at": at + Vector2(cos(a) * far * 1.25, sin(a) * far * 0.75), "t": -wait - i * 0.07, "c": e[1], "tier": e[2], "text": e[3], "stay": 2.2 + i * 0.08 + (2.2 if e[2] >= 0 else 0.0)})


func _step_loot(delta: float) -> void:
	var fx: ViewFx = _view.fx
	for i in range(_loot.size() - 1, -1, -1):
		var l := _loot[i]
		var was: float = l.t
		l.t += delta
		if l.t < 0.0:
			continue
		var n: MeshInstance3D = l.node
		n.visible = true
		var k := clampf(l.t / 0.55, 0, 1)
		var p: Vector2 = (l.from as Vector2).lerp(l.at, k)
		var y := sin(k * PI) * 2.6 + 0.25 + 0.1 * sin(fx.now * 3.0 + i)
		var go := clampf((l.t - float(l.stay)) / 0.4, 0, 1)
		if go > 0.0:
			p = p.lerp(_view.me_at, go * go)
			y = lerpf(y, 1.1, go)
		n.position = Vector3(p.x, y, p.y + 0.05)
		n.set_instance_shader_parameter("i_edge", Color(l.c, 0.9))
		n.set_instance_shader_parameter("i_fx", Vector4(0, 1.2, 0, 0.35))
		fx.decal(p, Vector2(0.9, 0.55), Color(0, 0, 0, 0.6), 0)
		fx.decal(p, Vector2(2.4, 1.9) if l.tier < 0 else Vector2(4.2, 3.3), Color(l.c, 0.5), 1)
		if l.tier >= 0 and k >= 1.0 and go <= 0.0:      # the better, the taller
			fx.glow(0, Vector3(p.x, 1.8 + l.tier * 1.2, p.y - 0.05), 0.7 + 0.25 * l.tier, 3.6 + l.tier * 2.4, Color(l.c, 0.8), 0.0, p.x)
			if l.tier >= 2:
				fx.mark(p, 1.5, 0.0, 0.07, {"shape": 15 if l.tier == 3 else 11, "r": 1.2, "col": l.c, "fade": 0.7})
				if _rng.randf() < delta * 14.0:
					fx.spark(Vector3(p.x + _rng.randf_range(-0.6, 0.6), 0.1, p.y), Vector3(0, 1.6, 0), 1.2, 0.10, l.c, 0, -0.4)
		if was < 0.55 and l.t >= 0.55:
			fx.burst(p, 0.2, 6, 2.5, 0.4, 0.09, l.c, 0)
			if l.tier >= 0:
				Audio.cue("item_%d" % l.tier, p)
			if l.text != "":
				_view.overlay.number(p, 1.2, l.text, l.c, 15 if l.tier < 0 else 19, 2.4)
		if go >= 1.0:
			fx.burst(_view.me_at, 1.0, 5, 3.0, 0.3, 0.1, l.c, 2)
			Audio.cue("pickup", _view.me_at)
			n.queue_free()
			_loot.remove_at(i)


## Things that belong to a place you have just left
func leave() -> void:
	for l in _loot:
		if is_instance_valid(l.node):
			l.node.queue_free()
	_loot.clear()
	for e: Dictionary in _echo.values():
		if is_instance_valid(e.node):
			e.node.queue_free()
	_echo.clear()


# ---------------------------------------------------------------- events and the frame

func event(e: Dictionary, at: Vector2, near: float) -> void:
	var fx: ViewFx = _view.fx
	match e.get("kind", ""):
		"foe_dead":
			var v: Object = _view.foes.get(e.get("fid", -1))
			if v and (v.elite or v.kind in _view.BIG):
				_fell = at
				_fell_t = 0.0
				if v.elite:
					_view.shake(0.5 * near)
					Audio.cue("elite_die", at)
		"boss":
			if e.get("what", "") == "dead":
				_fell = at
				_fell_t = 0.0
		"item":
			if _view._mine(e) and _haul_t > 1.5:
				throw_loot(_fell if _fell_t < 6.0 and _view.here_too(_fell) else _view.me_at + Vector2(0, -1.0), {}, [e.get("item", {})], 0.5)
		"rift":
			match e.get("what", ""):
				"loot", "home":
					if _view._mine(e):
						_haul_t = 0.0
						throw_loot(at, e.get("goods", {}), e.get("items", []), 0.95 if e.what == "loot" and _view.inside and _view.rift.falling() else 0.15)
				"wave":
					fx.ring(at, 9.0, 0.8, _view.rift.look.glow if _view.inside else _view.VIOLET)
				"open":
					fx.ring(at, 12.0, 0.9, _view.VIOLET)
					fx.burst(at, 3.0, 40, 8.0, 1.2, 0.16, Color(0.75, 0.45, 1.0), 0, -1.0)
		"raid":
			match e.get("what", ""):
				"warn", "start":
					for i in range(_raids.size() - 1, -1, -1):
						if _raids[i].on == e.get("on", 0) and _raids[i].from == e.get("from", 0):
							_raids.remove_at(i)
					var b: Object = _view.builds.get(int(e.get("bid", 0)))
					_raids.append({"from": int(e.get("from", 0)), "on": int(e.get("on", 0)), "at": b.mid if b else at, "gate": at, "left": float(e.get("in", 15.0)) if e.what == "warn" else 0.0, "what": e.what, "t": 0.0})
				"over":
					if e.get("how", "") == "robbed":
						for r in _raids:
							if r.on == e.get("on", 0) and r.from == e.get("from", 0):
								fx.burst(r.at, 1.4, 30, 7.0, 1.3, 0.24, _view.GOLD, 5, 11.0)
								Audio.cue("coins", r.at)
					_raids = _raids.filter(func(r: Dictionary) -> bool: return r.on != e.get("on", 0) or r.from != e.get("from", 0))
		"build_hit":
			var b: Object = _view.builds.get(e.get("bid", 0))
			if b and int(e.get("cid", 0)) != 0:
				b.hp -= float(e.get("n", 0))           # already shown: the next look at the state stays quiet
				struck(b, float(e.get("n", 0)))
				_view.shake(0.22 * near)
		"truck":
			if e.get("what", "") == "lost":
				fx.ring(at, 5.0, 0.5, Color(1.0, 0.5, 0.15))
				fx.burst(at, 0.9, 30, 8.0, 1.0, 0.18, Color(1.0, 0.5, 0.15), 0)
				fx.burst(at, 0.6, 14, 6.0, 1.2, 0.3, Color(0.42, 0.30, 0.2), 0, 14.0)
				fx.dust(at, 14, 2.4, Color(0.05, 0.05, 0.07, 0.8))
				_view.shake(0.5 * near)
			elif _view._mine(e):
				fx.burst(at, 0.6, 16, 4.0, 0.7, 0.12, _view.GOLD, 0, 8.0)
				fx.ring(at, 2.4, 0.4, _view.GOLD)
		"chapter":
			if _view._mine(e):
				_paper(_view.me_at, 1.6, 40, 6.0, 2.6)
				for i in 3:
					fx.ring(_view.me_at, 5.0 + i * 5.0, 0.7 + i * 0.3, _view.GOLD)
				_view._white = maxf(_view._white, 0.3)


func step(_state: Dictionary, delta: float, real: float) -> void:
	var fx: ViewFx = _view.fx
	_fell_t += real
	_haul_t += real
	_step_loot(delta)
	for id: int in _echo.keys():
		if _view._clock - float(_echo[id].seen) > 0.3:
			_echo[id].node.queue_free()
			_echo.erase(id)
	for i in range(_ruins.size() - 1, -1, -1):
		var r := _ruins[i]
		r.t += real
		var k: float = r.t / 1.1
		var n: Node3D = r.node
		if k >= 1.0:
			n.queue_free()
			_ruins.remove_at(i)
			continue
		n.transform.basis = Basis(Vector3.BACK, r.side * 0.22 * k * k) * Basis.from_scale(r.scale)
		n.position.y = -k * k * (2.2 if not r.solid else 6.5)
		if r.solid:
			_view.models.set_state(n, false, minf(1.0, 0.5 + k), maxf(0.0, 0.7 - k * 5.0))
		else:
			(n as MeshInstance3D).set_instance_shader_parameter("i_fx", Vector4(maxf(0.0, 0.7 - k * 5.0), 1.4, clampf(k * 1.05, 0.02, 1.0), 0.2))
		if _rng.randf() < real * 40.0:
			fx.dust(Vector2(r.mid.x + _rng.randf_range(-0.5, 0.5) * r.size.x, r.front), 1, 2.2, Color(0.10, 0.10, 0.12, 0.6))
	for i in range(_raids.size() - 1, -1, -1):
		var r := _raids[i]
		r.t += real
		r.left = maxf(0.0, r.left - real)
		if r.t > 90.0:
			_raids.remove_at(i)
			continue
		if _view.inside or r.what == "start" and r.t > 12.0:
			continue
		var c: Color = _view._color(r.from)          # their colour, turning round the building they are after
		var beat := 0.65 + 0.35 * sin(fx.now * 7.0)
		fx.mark(r.at, 5.2, -fx.now * 0.5, 0.08, {"shape": 11, "r": 4.4 + 0.3 * beat, "col": c, "fade": beat})
		fx.decal(r.at, Vector2(11, 9), Color(c, 0.35 * beat), 1)
		if r.what == "warn" and r.gate.distance_to(r.at) < 60.0:      # and arrows along the way they will come
			var way: Vector2 = r.at - r.gate
			for k in 6:
				var q := fposmod(k / 6.0 + fx.now * 0.12, 1.0)
				fx.beam(r.gate + way * q, way.angle(), 3.2, 1.0, Color(c, 0.9 * sin(q * PI)))


func paint(o: Control) -> void:
	for v: Object in _view.foes.values():             # an elite wears its name
		if v.elite and v.act != "dead" and v.gone <= 0.0 and v.traits.size() > 0:
			var p: Vector2 = _view.world_to_screen(v.at, v.top + 0.2) - Vector2(0, 9)
			if v.lead != "":              # a leader: who it is, and under that the move you win from it
				o._text(p - Vector2(0, 17), Fighter.Specials.carrier(v.lead), 18, tone(v).lightened(0.35), o.bold)
				o._text(p, Fighter.Specials.title(v.lead), 14, tone(v).lightened(0.25))
				continue
			var names: PackedStringArray = []
			for id: String in v.traits:
				names.append(Gear.TRAITS.get(id, {}).get("title", id))
			o._text(p, " ".join(names), 14, tone(v).lightened(0.25))
	if _view.inside:
		return
	for v: Object in _view.near_builds:
		if v.prey:                                     # corners and crossed blades: yours to break
			_prey(o, v)
	for r in _raids:
		if r.what == "start" and r.t > 12.0 and r.on != _view.firm:
			continue
		_raid(o, r)


func _prey(o: Control, v: Object) -> void:
	var a: Vector2 = _view.world_to_screen(Vector2(v.mid.x - v.size.x * 0.5, v.front), 0.0)
	var b: Vector2 = _view.world_to_screen(Vector2(v.mid.x + v.size.x * 0.5, v.front), v.top)
	var c := Color(1.0, 0.30, 0.24, 0.9)
	for q: Array in [[a, 1, -1], [Vector2(b.x, a.y), -1, -1], [Vector2(a.x, b.y), 1, 1], [b, -1, 1]]:
		var p: Vector2 = q[0]
		var pts := PackedVector2Array([p + Vector2(q[1] * 14, 0), p, p + Vector2(0, q[2] * 14)])
		o.draw_polyline(pts, Color(0, 0, 0, 0.7), 6.0)
		o.draw_polyline(pts, c, 2.5)
	var m := Vector2((a.x + b.x) * 0.5, b.y - 26.0 - 2.0 * sin(_view.fx.now * 4.0))
	o.draw_circle(m, 13.0, Color(0.05, 0.01, 0.02, 0.9))
	o.draw_arc(m, 13.0, 0, TAU, 24, c, 2.0)
	for s: float in [-1.0, 1.0]:
		o.draw_line(m + Vector2(-6.5 * s, 6.5), m + Vector2(6.5 * s, -6.5), Color(1.0, 0.92, 0.85), 2.5)
		o.draw_line(m + Vector2(-6.5 * s, 1.5), m + Vector2(-1.5 * s, 6.5), c, 2.5)


func _raid(o: Control, r: Dictionary) -> void:
	var c: Color = _view._color(r.from).lightened(0.15)
	var who: String = _view._state.get("companies", {}).get(r.from, {}).get("name", "A rival")
	var text := "%s sends thugs: %d s" % [who, ceili(r.left)] if r.what == "warn" else "Under attack"
	var p: Vector2 = _view.world_to_screen(r.at, 6.5)
	var area := o.get_viewport_rect().grow(-86.0)
	if not area.has_point(p):
		if r.on != _view.firm:
			return
		var mid := area.get_center()                   # an arrow at the edge of the screen
		var u: Vector2 = ((r.at - _view.me_at) * Vector2(1.0, _view.SEEN_FLAT)).normalized()
		p = mid + u * minf(area.size.x * 0.5 / maxf(absf(u.x), 0.001), area.size.y * 0.5 / maxf(absf(u.y), 0.001))
		var s := Vector2(-u.y, u.x)
		var q := p + u * 34.0
		o.draw_colored_polygon(PackedVector2Array([q + u * 16.0, q + s * 12.0, q - s * 12.0]), c)
	o.draw_circle(p, 19.0, Color(0.02, 0.02, 0.04, 0.9))
	o.draw_arc(p, 19.0, 0, TAU, 32, Color(c, 0.35), 3.0)
	o.draw_arc(p, 19.0, -PI * 0.5, -PI * 0.5 + TAU * (clampf(r.left / 15.0, 0, 1) if r.what == "warn" else 1.0), 32, c, 3.5)
	o._text(p + Vector2(0, 9), "!", 25, Color(1, 0.95, 0.9), o.bold)
	var t := p + Vector2(0, 40)
	t.x = clampf(t.x, 130.0, o.get_viewport_rect().size.x - 130.0)
	o._text(t, text, 15, c)
