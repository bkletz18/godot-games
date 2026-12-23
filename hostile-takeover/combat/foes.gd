class_name Foes
extends RefCounted
## Creatures, hired guards and bosses: how they think, move, strike and get hurt. Runs on the host and works on sim.state.
## Guns, spells, shots, zones and ultimates are in arsenal.gd.
## Each foe carries two fields beyond the contract: "dealt" {cid: damage} for splitting loot, and "target", the company it raids.

const AGGRO := 11.0
const DROP := 18.0
const TOKENS := 2                     # creatures allowed to swing at one fighter at the same time
const TOKENS_BOSS := 1                # fewer while a boss is on them
const ARENA := 26.0
const PHASES := [1.0, 0.65, 0.3]
const ROAR := 1.7
const TILT := [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9]
const HEAL_LEFT := 6.0
const ROCK := 1                       # kinds of solid cell
const HOUSE := 2
const FENCE := 3
const DETOUR := 16.0                  # metres further than the straight line that a creature walks round a fence before it breaks through
const ULT_PAST := 0.1                 # an ultimate may carry on this far into a boss's next phase, never through it
const LATE := 4.0                     # metres of slack for a guest whose position is up to 150 ms old

var st: Dictionary
var t := 0.0
var _sim: WeakRef                     # the sim owns us, so a plain reference would never be freed
var _world: Object
var _emits := false
var _hurts := false
var rng := RandomNumberGenerator.new()
var _ai := {}                         # fid -> private memory, rebuilt when missing (after loading)
var _next := 1
var _seq := 1
var shot_n := 1
var shot_info := {}                   # shot id -> what only the host needs to know
var spiked := {}
var cast_n := 0
var mags := {}                        # cid -> {"gun","n","t"}: the host's own count of what's loaded
var manas := {}
var ults := {}                        # cid -> its running ultimate
var ult_end := {}
var _fence := {}                      # cell index -> [bid, owner]
var _grid := AStarGrid2D.new()
var _solid := PackedByteArray()       # ROCK (or water), HOUSE or FENCE
var _rock := PackedByteArray()
var _built := []
var _built_n := -1
var _built_at := 0.0
var _by_cid := {}                     # cid -> [bid]
var _tokens := {}                     # target key -> attackers
var _pos := PackedVector2Array()
var _tick := 0
var _paths := 0
var hostile := []
var friendly := []
var _strikes := {}
var casts := {}


func _init(sim: Object) -> void:
	_sim = weakref(sim)
	_emits = sim.has_method("emit_event")
	_hurts = sim.has_method("hurt_build")
	_world = sim.get("world")
	st = sim.state
	rng.seed = int(st.get("seed", 1)) + 77
	_rock.resize(Defs.MAP.x * Defs.MAP.y)
	_grid.region = Rect2i(Vector2i.ZERO, Defs.MAP)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	var can := _world != null and _world.has_method("blocked")
	for y in Defs.MAP.y:
		for x in Defs.MAP.x:
			if can and _world.blocked(x, y):
				_rock[y * Defs.MAP.x + x] = 1
				_grid.set_point_solid(Vector2i(x, y))
	_solid = _rock.duplicate()


## Called first by everything public: loading a save may have replaced the whole state
func _fresh() -> void:
	var sim: Object = _sim.get_ref()
	if sim != null:
		st = sim.state
	for k: String in ["foes", "fighters", "builds"]:
		if not st.has(k):
			st[k] = {}
	for k: String in ["shots", "zones"]:
		if not st.has(k):
			st[k] = []


func emit(e: Dictionary) -> void:
	if _emits:
		var sim: Object = _sim.get_ref()
		if sim != null:
			sim.emit_event(e)


## For a creature cid is the company it raids (0 = none, it just roams). For a guard it's the owner.
func spawn(kind: String, at: Vector2, cid: int = 0) -> int:
	_fresh()
	var d: Dictionary = Attacks.FOES.get(kind, {})
	if d.is_empty():
		return 0
	for k: int in st.foes:
		_next = maxi(_next, k + 1)
	var fid := _next
	_next += 1
	var own := kind == "guard"
	st.foes[fid] = {"kind": kind, "x": at.x, "y": at.y, "dir": rng.randf_range(-PI, PI), "hp": float(d.hp), "max": float(d.hp), "posture": 0.0, "cid": cid if own else 0,
		"act": "spawn", "act_t": 0.0, "atk": {}, "stag": 0.0, "slow": 0.0, "phase": 1, "dealt": {}, "target": 0 if own else cid, "home": at}
	return fid


func wake_boss(kind := "warden") -> int:
	_fresh()
	if st.get("boss", 0) != 0 and st.foes.has(st.boss):
		return st.boss
	var at := (Vector2(Defs.PORTAL_CLAIM) + Vector2.ONE * 0.5) * Defs.CLAIM * Defs.CELL
	if not Attacks.FOES.get(kind, {}).get("boss", false):
		kind = "warden"
	var fid := spawn(kind, at, 0)
	st.boss = fid
	st.boss_kind = kind
	_act(st.foes[fid], "roar")
	emit({"kind": "boss", "what": "wake", "fid": fid, "boss": kind})
	return fid


## Turns a creature into a friend of that company
func tame(fid: int, cid: int) -> void:
	_fresh()
	if st.foes.has(fid):
		var f: Dictionary = st.foes[fid]
		f.cid = cid
		f.target = 0
		f.home = Vector2(f.x, f.y)
		f.atk = {}
		f.hp = maxf(f.hp, f.max * 0.6)
		_act(f, "idle")
		_ai.erase(fid)


## Damage from anything that isn't a fighter's own strike. cid gets the credit. how: "tower", "fence"... Returns what it really took.
func hurt(fid: int, n: float, cid: int = 0, posture: float = 0.0, how := "tower") -> float:
	_fresh()
	return damage(fid, n, cid, posture, how)


## Hostile creatures pressed against this building, or attacking it. For fences: who gets the shock
func touching(bid: int) -> Array:
	_fresh()
	var out := []
	if not st.builds.has(bid):
		return out
	var box := _rect(st.builds[bid])
	for fid: int in st.foes:
		var f: Dictionary = st.foes[fid]
		if f.cid != 0 or f.act == "dead":
			continue
		var p := Vector2(f.x, f.y)
		var gap := p.distance_to(p.clamp(box.position, box.end))
		if gap <= Attacks.radius_of(f) + 0.35 or (f.act == "attack" and raids(fid) == bid and gap <= Attacks.radius_of(f) + 2.5):
			out.append(fid)
	return out


## The building a creature is after, or 0
func raids(fid: int) -> int:
	return _ai[fid].id if _ai.has(fid) and _ai[fid].what == "build" else 0


func company(cid: int) -> Dictionary:
	return st.get("companies", {}).get(cid, {})


## Holds a creature still for an ultimate
func hold(fid: int) -> void:
	var f: Dictionary = st.foes[fid]
	if f.act == "stagger":
		f.posture = 0.0
	f.stag = 0.0
	f.atk = {}
	_act(f, "held")


func release(fid: int) -> void:
	for u: Dictionary in ults.values():
		if u.fid == fid:
			return
	if st.foes.has(fid) and st.foes[fid].act == "held":
		_mind(fid, st.foes[fid]).gap = 0.9
		_act(st.foes[fid], "idle")


## Dragged towards a void well. Bosses don't budge, heavy ones barely
func pull(fid: int, to: Vector2, dt: float) -> void:
	var f: Dictionary = st.foes[fid]
	var d: Dictionary = Attacks.FOES[f.kind]
	if d.get("boss", false) or f.act == "held":
		return
	var here := Vector2(f.x, f.y)
	var p := _slide(here, here.move_toward(to, dt * 3.4 / (d.rad + 0.3)), d.rad, f.cid)
	f.x = p.x
	f.y = p.y


## Is a stone shield between this creature and the place a hit comes from?
func shielded(f: Dictionary, from: Vector2) -> bool:
	var d: Dictionary = Attacks.FOES[f.kind]
	return d.has("shield") and not f.act in ["stagger", "held", "flinch"] and absf(angle_difference(f.dir, (from - Vector2(f.x, f.y)).angle())) < d.shield


## The place a fighter says it did something from, if that's believable
func near_me(at: Vector2, e: Dictionary, far: float) -> Vector2:
	return e.at if e.get("at") is Vector2 and e.at.distance_to(at) < far else at


func step(dt: float) -> void:
	_fresh()
	t += dt
	_tick += 1
	_paths = 0
	_refresh_builds()
	hostile = []
	friendly = []
	_tokens = {}
	_pos.clear()
	for fid: int in st.foes:
		var f: Dictionary = st.foes[fid]
		_pos.append(Vector2(f.x, f.y))
		if f.act == "dead":
			continue
		if f.cid != 0:
			friendly.append(fid)
		else:
			hostile.append(fid)
		if f.act == "attack" and _ai.has(fid):
			var key: String = _ai[fid].key
			_tokens[key] = _tokens.get(key, 0) + 1
	for fid: int in st.foes.keys():
		if st.foes.has(fid):
			_step_foe(fid, st.foes[fid], dt)
	for fid: int in _ai.keys():
		if not st.foes.has(fid):
			_ai.erase(fid)
	Arsenal.step_ults(self, dt)
	Arsenal.step_shots(self, dt)
	Arsenal.step_zones(self, dt)


# ---- one creature ----

func _mind(fid: int, f: Dictionary) -> Dictionary:
	if not _ai.has(fid):
		if not f.has("home"):
			f.home = Vector2(f.x, f.y)
		if not f.has("dealt"):
			f.dealt = {}
		_ai[fid] = {"what": "", "id": 0, "key": "", "look": rng.randf() * 0.4, "gap": rng.randf_range(0.3, 1.2), "cd": {}, "side": 1.0 if rng.randf() < 0.5 else -1.0, "tilt": 0,
			"push": Vector2.ZERO, "path": PackedVector2Array(), "pi": 0, "path_left": 0.0, "mark": Vector2(f.x, f.y), "mark_t": 0.0, "landed": false, "done": {}, "heat": {}, "last": "",
			"poise": -9.0, "flinch": -9.0, "alone": 0.0, "shot": 0, "parried": {}, "met": {}, "at": Vector2.ZERO, "trad": 0.0, "swap": 0.0, "roam": Vector2(f.x, f.y), "summoned": false, "strafe": 0.0, "bleed_t": 0.0, "bleed_by": 0, "fence": 0, "wall": 0, "wall_until": 0.0, "tries": 0, "held": 0.0}
	return _ai[fid]


func _act(f: Dictionary, a: String) -> void:
	f.act = a
	f.act_t = 0.0


func _step_foe(fid: int, f: Dictionary, dt: float) -> void:
	var a := _mind(fid, f)
	var d: Dictionary = Attacks.FOES[f.kind]
	if f.hp <= 0.0 and f.act != "dead":
		_die(fid, f)
	var k := 1.0
	if f.slow > 0.0:
		f.slow = maxf(0.0, f.slow - dt)
		k = Attacks.SLOW
	var sd := dt * k
	f.act_t += sd
	if f.act == "dead":
		if f.act_t > 1.0:
			st.foes.erase(fid)
		return
	if f.get("bleed", 0.0) > 0.0:
		_bleed(fid, f, a, dt)
		if f.act == "dead":
			return
	if d.get("boss", false):
		_boss_sense(fid, f, a, dt)
	if f.act != "stagger" and f.posture > 0.0 and t - a.poise > 1.5:
		f.posture = maxf(0.0, f.posture - d.calm * dt)
	match f.act:
		"spawn":
			if f.act_t > 0.6:
				_act(f, "idle")
		"roar":
			if f.act_t > ROAR:
				_act(f, "idle")
				a.gap = 0.4
		"flinch":
			if f.act_t > 0.32:
				_act(f, "idle")
		"stagger":
			f.stag = maxf(0.0, f.stag - dt)
			if f.stag <= 0.0:
				f.posture = 0.0
				a.gap = 0.35
				_act(f, "idle")
		"held":
			# only a save made in the middle of an ultimate can leave one hanging
			a.held = 0.0 if ults.values().any(func(u: Dictionary) -> bool: return u.fid == fid) else a.held + dt
			if a.held > 0.5:
				_act(f, "idle")
		"attack":
			_swing(fid, f, a, d, sd)
		_:
			_think(fid, f, a, d, sd, dt)


func _think(fid: int, f: Dictionary, a: Dictionary, d: Dictionary, sd: float, dt: float) -> void:
	var here := Vector2(f.x, f.y)
	a.look -= dt
	if a.look <= 0.0 or not _aim_at(a, here):
		a.look = 0.4 + rng.randf() * 0.15
		_retarget(fid, f, a, here)
		if a.what != "":
			_aim_at(a, here)
			_mind_fences(f, a, d, here)
	if (_tick + fid) % 3 == 0:
		a.push = _crowd(here, d.rad)
	var speed: float = d.speed * (1.2 if f.phase == 3 else 1.0)
	var go := Vector2.ZERO
	a.gap -= sd
	if a.what == "":
		# nobody to fight: walk home, then wander round it
		if here.distance_to(a.roam) < 1.0 or a.mark_t < -4.0:
			a.roam = f.home + (Vector2.ZERO if d.get("boss", false) else Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.0, 6.0))
		if here.distance_to(a.roam) > 0.8:
			go = _way(a, here, a.roam, dt) * speed * 0.6
	else:
		var to: Vector2 = a.at - here
		var dist: float = maxf(0.0, to.length() - a.trad - d.rad)
		var ang := to.angle()
		if a.gap <= 0.0:
			var pick := _pick(fid, f, a, d, dist)
			if pick != "":
				_start(f, a, pick, here)
				return
		if a.what == "build":
			if dist > 0.4:
				go = _way(a, here, a.at, dt) * speed
		else:
			var keep: float = d.keep
			var ready: bool = a.gap <= 0.0 and _token_free(f, a)
			var ranged: bool = d.get("ranged", false)
			if a.what == "fighter" and ults.has(a.id):
				keep = maxf(keep, 6.0)    # give an ultimate room
			elif ready and not ranged:
				keep = 0.6
			if dist > keep + 1.0 or a.fence != 0 and not ranged:
				go = _way(a, here, a.at, dt) * speed
			elif dist < keep - 1.0 and not ready:
				go = -to.normalized() * speed * 0.7
			elif not ready or ranged:
				# circle while waiting for a turn
				a.strafe -= dt
				if a.strafe <= 0.0:
					a.strafe = rng.randf_range(1.2, 3.0)
					a.side = -a.side
				go = to.normalized().rotated(PI * 0.5 * a.side) * speed * d.get("circle", 0.45)
			elif dist > 0.6:
				go = to.normalized() * speed
		f.dir = rotate_toward(f.dir, ang if a.what != "build" or go == Vector2.ZERO else go.angle(), d.turn * sd)
	if go != Vector2.ZERO and a.what == "":
		f.dir = rotate_toward(f.dir, go.angle(), d.turn * sd)
	var moved := _move(f, a, here, go, sd, d.rad)
	var act := "walk" if moved > 0.4 * sd else "idle"
	if f.act != act:
		_act(f, act)


## Where the target is now. False when it's gone.
func _aim_at(a: Dictionary, here: Vector2) -> bool:
	match a.what:
		"fighter":
			var p: Dictionary = st.fighters.get(a.id, {})
			if p.is_empty() or p.get("down", false):
				return false
			a.at = Vector2(p.x, p.y)
			a.trad = Fighter.RADIUS
			return true
		"foe":
			var o: Dictionary = st.foes.get(a.id, {})
			if o.is_empty() or o.act == "dead":
				return false
			a.at = Vector2(o.x, o.y)
			a.trad = Attacks.radius_of(o)
			return true
		"build":
			var b: Dictionary = st.builds.get(a.id, {})
			if b.is_empty() or b.hp <= 0:
				return false
			var r := _rect(b)
			a.at = here.clamp(r.position, r.end)
			a.trad = 0.0
			return true
	return false


func _set_target(a: Dictionary, what: String, id: int) -> void:
	if a.what != what or a.id != id:
		a.path_left = 0.0
		a.mark_t = 0.0
	a.what = what
	a.id = id
	a.key = what + str(id)


func _retarget(fid: int, f: Dictionary, a: Dictionary, here: Vector2) -> void:
	if a.wall != 0:
		# breaking through a fence, unless someone gets close on this side of it
		var on: bool = t < a.wall_until and st.builds.has(a.wall)
		for cid: int in st.fighters:
			var p: Dictionary = st.fighters[cid]
			var q := Vector2(p.x, p.y)
			if on and f.cid == 0 and not p.get("down", false) and here.distance_to(q) < 5.0 + Attacks.radius_of(f) and _fence_between(here, q, f.cid) == 0:
				on = false
		if on:
			_set_target(a, "build", a.wall)
			return
		a.wall = 0
	if Attacks.FOES[f.kind].get("boss", false):
		_boss_target(f, a, here)
		return
	if f.cid != 0:
		var best := 0
		var near := 13.0
		for o: int in hostile:
			var e: Dictionary = st.foes.get(o, {})
			if e.is_empty() or e.act == "dead" or e.cid != 0:
				continue
			var q := Vector2(e.x, e.y)
			if here.distance_to(q) < near and q.distance_to(f.home) < 20.0:
				near = here.distance_to(q)
				best = o
		_set_target(a, "foe" if best != 0 else "", best)
		return
	var who := 0
	var score := AGGRO
	for cid: int in st.fighters:
		var p: Dictionary = st.fighters[cid]
		if p.get("down", false):
			continue
		var dist := here.distance_to(Vector2(p.x, p.y))
		if dist > DROP or (dist > AGGRO and not f.dealt.has(cid) and not (a.what == "fighter" and a.id == cid)):
			continue
		dist -= 3.0 if a.what == "fighter" and a.id == cid else 0.0
		if who == 0 or dist < score:
			score = dist
			who = cid
	if who != 0:
		_set_target(a, "fighter", who)
		return
	var pal := 0
	var by := 7.0
	for o: int in friendly:
		var e: Dictionary = st.foes.get(o, {})
		if not e.is_empty() and e.act != "dead" and here.distance_to(Vector2(e.x, e.y)) < by:
			by = here.distance_to(Vector2(e.x, e.y))
			pal = o
	if pal != 0:
		_set_target(a, "foe", pal)
		return
	if a.what == "build" and _aim_at(a, here):
		return
	var bid := _near_build(f.get("target", 0), here, 9999.0)
	_set_target(a, "build" if bid != 0 else "", bid)


func _near_build(cid: int, here: Vector2, within: float) -> int:
	var best := 0
	var near := within
	for bid: int in _by_cid.get(cid, []):
		var b: Dictionary = st.builds.get(bid, {})
		if b.is_empty() or b.hp <= 0 or b.kind == "fence":
			continue
		var r := _rect(b)
		var d := here.distance_to(here.clamp(r.position, r.end)) + (8.0 if b.kind == "field" else 0.0)
		if d < near:
			near = d
			best = bid
	return best


## Walks round fences when there's a short way, otherwise picks the one in the way to break
func _mind_fences(f: Dictionary, a: Dictionary, d: Dictionary, here: Vector2) -> void:
	a.fence = 0
	if _fence.is_empty() or a.wall != 0:
		return
	if d.get("ranged", false) and here.distance_to(a.at) < d.keep + 2.0:
		return                        # it can shoot over
	a.fence = _fence_between(here, a.at, f.cid)
	if a.fence == 0:
		a.tries = 0
		return
	if (a.path_left > 0.0 and a.pi < a.path.size()) or _paths >= 1:
		return
	_paths += 1
	a.tries += 1
	var path := _find(here, a.at)
	var far := 0.0
	var last := here
	for p in path:
		far += last.distance_to(p)
		last = p
	var goal: Vector2 = (a.at / Defs.CELL).floor()
	var end := (last / Defs.CELL).floor()
	var there := maxf(absf(goal.x - end.x), absf(goal.y - end.y)) <= 1.0 and _fence_between(last, a.at, f.cid) == 0
	if not path.is_empty() and there and a.tries < 4 and far <= here.distance_to(a.at) + DETOUR:
		_follow(a, path, here)
	else:
		a.tries = 0
		a.wall = a.fence
		a.wall_until = t + 12.0
		_set_target(a, "build", a.wall)
		_aim_at(a, here)


## The first fence on the straight line that this side's creatures can't pass, or 0
func _fence_between(from: Vector2, to: Vector2, own: int) -> int:
	if _fence.is_empty():
		return 0
	var n := mini(16, ceili(from.distance_to(to)))
	var way := from.direction_to(to)
	for i in range(1, n + 1):
		var p := from + way * minf(i, from.distance_to(to))
		if solid_at(p) == FENCE:
			var e: Array = _fence[_index(p)]
			if (own == 0 or e[1] != own) and st.builds.has(e[0]):
				return e[0]
	return 0


# ---- bosses ----

func _boss_sense(fid: int, f: Dictionary, a: Dictionary, dt: float) -> void:
	for cid: int in a.heat:
		a.heat[cid] *= 1.0 - 0.08 * dt
	# health grows as each more fighter joins in, and never shrinks again
	for cid: int in st.fighters:
		if a.met.has(cid):
			continue
		var p: Dictionary = st.fighters[cid]
		if not p.get("down", false) and Vector2(p.x, p.y).distance_to(f.home) < ARENA:
			a.met[cid] = true
			# counted from max, so loading a save mid-fight doesn't add the same people twice
			var want: float = Attacks.FOES[f.kind].hp * (1.0 + 0.7 * (a.met.size() - 1))
			if want > f.max:
				f.hp *= want / f.max
				f.max = want
	if a.what == "":
		a.alone += dt
		if a.alone > 9.0 and f.hp < f.max:
			f.hp = minf(f.max, f.hp + f.max * 0.03 * dt)
			f.posture = 0.0
			if f.hp >= f.max:
				# everyone gave up: the next attempt starts from scratch
				f.max = float(Attacks.FOES[f.kind].hp)
				f.hp = f.max
				a.met = {}
				a.heat = {}
				f.phase = 1
				f.dealt = {}
	else:
		a.alone = 0.0
	if f.phase < 3 and f.act != "held" and f.hp / f.max <= PHASES[f.phase] + 0.0001 and f.act != "dead":
		f.phase += 1
		f.stag = 0.0
		f.posture = 0.0
		f.atk = {}
		a.cd = {"quake": t + 4.0, "whirl": t + 4.0}
		_act(f, "roar")
		emit({"kind": "boss", "what": "phase", "fid": fid, "phase": f.phase, "boss": f.kind})


func _boss_target(f: Dictionary, a: Dictionary, here: Vector2) -> void:
	var who := 0
	var best := -INF
	var now_ok := false
	for cid: int in st.fighters:
		var p: Dictionary = st.fighters[cid]
		var at := Vector2(p.x, p.y)
		if p.get("down", false) or at.distance_to(f.home) > ARENA:
			continue
		var score: float = a.heat.get(cid, 0.0) * 0.04 - at.distance_to(here)
		if a.what == "fighter" and a.id == cid:
			now_ok = true
			score += 3.0
		if score > best:
			best = score
			who = cid
	if who != 0:
		if not now_ok or t > a.swap:
			a.swap = t + rng.randf_range(3.0, 6.0)
			_set_target(a, "fighter", who)
		return
	var bid := 0
	for cid: int in _by_cid:
		if bid == 0:
			bid = _near_build(cid, f.home, ARENA - 4.0)
	_set_target(a, "build" if bid != 0 else "", bid)


# ---- attacks ----

func _token_free(f: Dictionary, a: Dictionary) -> bool:
	if a.what == "fighter" and ults.has(a.id):
		return false                  # keep off while they perform
	if Attacks.FOES[f.kind].get("boss", false) or a.what == "build":
		return true
	var most := TOKENS
	var boss: int = st.get("boss", 0)
	if boss != 0 and f.cid == 0 and _ai.has(boss) and _ai[boss].key == a.key:
		most = TOKENS_BOSS
	return _tokens.get(a.key, 0) < most


func _pick(fid: int, f: Dictionary, a: Dictionary, d: Dictionary, dist: float) -> String:
	if not _token_free(f, a):
		return ""
	var total := 0.0
	var can := []
	for m: String in d.moves:
		var v: Dictionary = Attacks.MOVES[m]
		var near: float = v.near
		if a.what == "build" and not v.get("ranged", false):
			near = 0.0
		if dist < near or dist > v.far or t < a.cd.get(m, 0.0) or f.phase < v.get("phase", 1):
			continue
		if a.what == "build" and (m == "summon" or m == "rocks" or m == "quake" or m == "whirl"):
			continue
		if m == "summon" and hostile.size() > 1 and _adds() >= 4:
			continue
		var w: float = v.w * (0.35 if a.last == m else 1.0)
		total += w
		can.append([m, w])
	var r := rng.randf() * total
	for c: Array in can:
		r -= c[1]
		if r <= 0.0:
			return c[0]
	return ""


func _adds() -> int:
	var n := 0
	for o: int in hostile:
		if st.foes.has(o) and st.foes[o].get("summoned", false):
			n += 1
	return n


func _start(f: Dictionary, a: Dictionary, m: String, here: Vector2) -> void:
	var v: Dictionary = Attacks.MOVES[m]
	_seq += 1
	f.atk = Attacks.make(m, here, f.dir, _seq)
	f.atk.who = a.id if a.what == "fighter" else 0
	if v.has("every") and f.phase == 3:
		f.atk.shots += 1
	if v.has("every"):
		f.atk.active = v.every * (f.atk.shots - 1) + 0.05
	a.last = m
	a.landed = false
	a.done = {}
	a.cd[m] = t + v.cd + v.windup
	_tokens[a.key] = _tokens.get(a.key, 0) + 1
	if m == "rocks":
		var spots := []
		for cid: int in st.fighters:
			var p: Dictionary = st.fighters[cid]
			if not p.get("down", false) and Vector2(p.x, p.y).distance_to(f.home) < ARENA:
				spots.append(Vector2(p.x, p.y))
		if spots.is_empty():
			spots.append(a.at)
		var first: Array = spots.duplicate()
		for i in (3 if f.phase == 2 else 5) * first.size():
			spots.append(first[i % first.size()] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(3.4, 7.5))
		f.atk.spots = spots
		f.atk.at = spots[0]
	_act(f, "attack")


func _swing(fid: int, f: Dictionary, a: Dictionary, d: Dictionary, sd: float) -> void:
	var atk: Dictionary = f.atk
	if atk.is_empty():
		_act(f, "idle")
		return
	var v: Dictionary = Attacks.MOVES[atk.name]
	var here := Vector2(f.x, f.y)
	var there := _aim_at(a, here)
	var left: float = atk.windup - f.act_t
	var to: Vector2 = a.at - here
	if left > 0.0:
		if left > Attacks.LOCK and there:
			f.dir = rotate_toward(f.dir, to.angle(), d.turn * sd)
		if v.has("lunge") and left < Attacks.LOCK and to.length() > d.rad + a.trad + 0.3:
			here = _slide(here, here + Vector2.from_angle(f.dir) * v.lunge * minf(sd, left) / Attacks.LOCK, d.rad, f.cid)
			f.x = here.x
			f.y = here.y
		atk.dir = f.dir
		if not atk.has("spots"):
			if v.get("ahead", 0.0) > 0.0:
				if left > Attacks.LOCK:
					atk.at = here + Vector2.from_angle(f.dir) * clampf(to.length(), d.rad + 0.6, v.ahead)
			else:
				atk.at = here
		return
	if not a.landed:
		a.landed = true
		_land(fid, f, a, v, here)
	elif v.has("every"):
		if there:
			f.dir = rotate_toward(f.dir, to.angle(), d.turn * sd)
			atk.dir = f.dir
		if a.shot < atk.shots and f.act_t >= atk.windup + a.shot * v.every:
			_fire(fid, f, a, here)
	if Attacks.landing(atk, f.act_t) or a.done.is_empty() and f.act_t - sd < atk.windup:
		if atk.get("travel", false):
			var want: Vector2 = atk.at + Vector2.from_angle(atk.dir) * atk.r * Attacks.progress(atk, f.act_t)
			var got := _slide(here, want, d.rad, f.cid)
			if got.distance_to(want) > 0.7:
				# ran into a rock or a building: the charge ends there, off balance
				atk.r = maxf(0.1, atk.at.distance_to(got))
				atk.active = maxf(0.01, f.act_t - atk.windup)
				f.posture = minf(99.0, f.posture + 8.0)
			f.x = got.x
			f.y = got.y
		_hit_others(fid, f, a, atk)
	if f.act_t < atk.windup + atk.active + atk.recover * (0.8 if f.phase == 3 else 1.0):
		return
	var follow: String = v.get("next", v.get("next2", "") if f.phase >= 2 else "")
	if follow == "" and f.phase == 3:
		follow = v.get("next3", "")
	if a.what == "fighter" and ults.has(a.id):
		follow = ""
	if follow != "" and there and here.distance_to(a.at) < Attacks.MOVES[follow].r + 2.5:
		_start(f, a, follow, here)
		return
	f.atk = {}
	var g: Vector2 = d.gap
	a.gap = rng.randf_range(g.x, g.y) * (1.0 - 0.25 * (f.phase - 1))
	_act(f, "idle")


## The moment it lands: shots and helpers appear
func _land(fid: int, f: Dictionary, a: Dictionary, v: Dictionary, here: Vector2) -> void:
	if v.has("shots"):
		a.shot = 0
		_fire(fid, f, a, here)
	elif f.atk.name == "summon":
		for i in f.phase + (st.fighters.size() - 1) / 2:
			if _adds() + i >= 5:
				break
			var p := here + Vector2.from_angle(f.dir + PI + (i - 1) * 0.9) * 3.0
			var c := spawn("crawler", _slide(here, p, 0.5, 0), 0)
			st.foes[c].summoned = true
			st.foes[c].home = f.home
			hostile.append(c)
	elif f.atk.name == "rocks" and f.phase == 3:
		for s: Vector2 in f.atk.spots:
			st.zones.append({"kind": "fire", "x": s.x, "y": s.y, "r": 1.5, "left": 2.5})


## All its shots in a fan, or the next one of a row
func _fire(fid: int, f: Dictionary, a: Dictionary, here: Vector2) -> void:
	var atk: Dictionary = f.atk
	var kind: String = atk.get("shot", "spit")
	var n: int = 1 if atk.has("every") else atk.shots
	a.shot += 1
	for i in n:
		var dir: float = f.dir + (i - (n - 1) * 0.5) * Attacks.FAN
		Arsenal.add_shot(self, kind, here + Vector2.from_angle(dir) * 0.6, dir, f.cid, fid)


## Fighters judge hits on themselves. Everything else that can be hit is judged here.
func _hit_others(fid: int, f: Dictionary, a: Dictionary, atk: Dictionary) -> void:
	if atk.dmg <= 0:
		return
	for o: int in (hostile if f.cid != 0 else friendly):
		if a.done.has(o) or not st.foes.has(o):
			continue
		var e: Dictionary = st.foes[o]
		if e.act != "dead" and Attacks.hits(atk, f, Vector2(e.x, e.y), Attacks.radius_of(e)):
			a.done[o] = true
			damage(o, atk.dmg, 0, atk.posture * 0.6, "melee")
	if Attacks.FOES[f.kind].get("boss", false):
		# fences don't slow a boss for long: whatever its blows cover breaks
		for e: Array in _fence.values():
			if not a.done.has("f%d" % e[0]) and st.builds.has(e[0]) and Attacks.hits(atk, f, _rect(st.builds[e[0]]).get_center(), 1.0):
				a.done["f%d" % e[0]] = true
				if e[0] != a.id or a.what != "build":
					hurt_build(e[0], atk.dmg * Attacks.FOES[f.kind].vs_build)
	if a.what == "build" and not a.done.has("b") and st.builds.has(a.id):
		if Attacks.hits(atk, f, a.at, 0.6):
			a.done.b = true
			hurt_build(a.id, atk.dmg * Attacks.FOES[f.kind].vs_build)


func hurt_build(bid: int, n: float) -> void:
	if _hurts and n > 0.0 and st.builds.has(bid):
		var sim: Object = _sim.get_ref()
		if sim != null:
			sim.hurt_build(bid, n)


## how: "melee" "heavy" "gun" "spell" "ult" "tower" "fence" "bleed"
func damage(fid: int, n: float, cid: int, posture: float, how := "melee", more := {}) -> float:
	if not st.foes.has(fid):
		return 0.0
	var f: Dictionary = st.foes[fid]
	if f.act == "dead" or f.hp <= 0.0 or n < 0.0:
		return 0.0
	var a := _mind(fid, f)
	var d: Dictionary = Attacks.FOES[f.kind]
	var crit: bool = f.act == "stagger" and how != "bleed"
	if crit:
		n *= Attacks.CRIT
	elif f.act == "roar":
		n *= 0.4
	if d.get("boss", false) and f.phase < 3:
		# a big burst can't skip a phase
		n = minf(n, maxf(0.0, f.hp - f.max * (PHASES[f.phase] - (ULT_PAST if how == "ult" else 0.0))))
	n = minf(n, f.hp)
	f.hp -= n
	if cid != 0:
		f.dealt[cid] = f.dealt.get(cid, 0.0) + n
		a.heat[cid] = a.heat.get(cid, 0.0) + n
	var e := {"kind": "foe_hit", "fid": fid, "n": n, "at": Vector2(f.x, f.y), "how": how, "cid": cid, "crit": crit}
	e.merge(more)
	emit(e)
	if f.hp <= 0.0:
		_die(fid, f)
	elif f.act == "held":
		f.posture = minf(95.0, f.posture + posture * d.resist)
	elif f.act != "stagger" and f.act != "roar" and how != "bleed":
		_unbalance(fid, f, a, d, posture * d.resist)
		if d.flinch and f.act != "stagger" and t - a.flinch > 1.4 and not (f.act == "attack" and f.act_t > f.atk.windup * 0.6):
			a.flinch = t
			f.atk = {}
			_act(f, "flinch")
	return n


## Once a second it loses part of what its cuts still hold
func _bleed(fid: int, f: Dictionary, a: Dictionary, dt: float) -> void:
	a.bleed_t += dt
	if a.bleed_t < 1.0:
		return
	a.bleed_t -= 1.0
	var n := minf(f.bleed, maxf(3.0, f.bleed * 0.3))
	f.bleed -= n
	damage(fid, n, a.bleed_by, 0.0, "bleed")


func _unbalance(fid: int, f: Dictionary, a: Dictionary, d: Dictionary, n: float) -> void:
	a.poise = t
	f.posture = minf(100.0, f.posture + n)
	if f.posture >= 100.0:
		f.stag = d.stagger
		f.atk = {}
		_act(f, "stagger")
		emit({"kind": "stagger", "fid": fid})


func _die(fid: int, f: Dictionary) -> void:
	f.hp = 0.0
	f.atk = {}
	f.stag = 0.0
	_act(f, "dead")
	emit({"kind": "foe_dead", "fid": fid, "at": Vector2(f.x, f.y), "foe": f.kind, "cid": f.cid, "dealt": f.get("dealt", {}).duplicate()})
	if Attacks.FOES[f.kind].get("boss", false):
		if st.get("boss", 0) == fid:
			st.boss = 0
		emit({"kind": "boss", "what": "dead", "boss": f.kind, "fid": fid, "at": Vector2(f.x, f.y), "dealt": f.get("dealt", {}).duplicate()})
		for o: int in st.foes.keys():
			if st.foes[o].get("summoned", false) and st.foes[o].act != "dead":
				_die(o, st.foes[o])


# ---- what fighters report ----

func from_fighter(cid: int, e: Dictionary) -> void:
	_fresh()
	var me: Dictionary = st.fighters.get(cid, {})
	if me.is_empty():
		return
	for k: String in ["dmg", "posture", "dir"]:
		if e.has(k) and not ((e[k] is float or e[k] is int) and is_finite(e[k])):
			return
	var at := Vector2(me.x, me.y)
	match e.get("kind", ""):
		"strike":
			var fid: int = e.get("fid", 0)
			if not st.foes.has(fid) or st.foes[fid].cid != 0:
				return
			var f: Dictionary = st.foes[fid]
			var w: Dictionary = Defs.WEAPONS.get(owned(cid, "weapon", me.get("weapon", "pipe")), Defs.WEAPONS.pipe)
			var weapon := owned(cid, "weapon", me.get("weapon", "pipe"))
			var heavy: bool = e.get("heavy", false)
			var blow := Fighter.swing_of(Fighter.HEAVY_ACT[w.heavy] if heavy else "swing3", weapon)
			if at.distance_to(Vector2(f.x, f.y)) > maxf(w.reach, blow.reach) + Attacks.radius_of(f) + LATE:
				return
			# what they claim is cut down to what this weapon could do in that time
			var mult := (1.0 + Arsenal.stat(self, cid, "melee")) * Arsenal.hone(self, cid, weapon) * (1.0 + Arsenal.stat(self, cid, "riposte"))
			var part := clampf(float(e.get("dmg", 0)) / (w.dmg * mult), 0.0, maxf(blow.dmg, 1.05) * 1.02)
			var key := Vector2i(cid, fid)
			var due: Array = _strikes.get(key, [t, 4.2])
			due = [t, minf(4.2, due[1] + (t - due[0]) * w.speed * 4.5)]
			_strikes[key] = due
			part = minf(part, due[1])
			if part <= 0.02:
				return
			due[1] -= part
			manas[cid] = [manas.get(cid, [150.0, t])[0] + 10.0 * part, manas.get(cid, [150.0, t])[1]]
			var n: float = part * w.dmg * mult
			var posture := clampf(float(e.get("posture", 0)), 0.0, w.posture * maxf(blow.posture, 1.0) * 1.02)
			var from_front := absf(angle_difference(f.dir, (at - Vector2(f.x, f.y)).angle())) < 1.2
			var more := {}
			if not heavy and shielded(f, at):
				n *= Arsenal.LIGHT
				posture *= Arsenal.LIGHT
				more = {"blocked": true}
			elif not heavy and f.kind == "brute" and f.act != "stagger" and from_front:
				n *= 0.6              # a brute's hide turns light blows from the front. Heavies break through it
			if w.bleed > 0 and more.is_empty():
				f.bleed = minf(w.bleed * 14.0, f.get("bleed", 0.0) + w.bleed * part)
				_mind(fid, f).bleed_by = cid
			damage(fid, n, cid, posture, "heavy" if heavy else "melee", more)
		"parry":
			if e.has("shot"):
				for s: Dictionary in st.shots:
					if s.id == e.shot and s.cid == 0 and at.distance_to(Vector2(s.x, s.y)) < 5.0:
						Arsenal.reflect(self, s, cid, at, float(e.get("dir", s.dir + PI)))
						return
				return
			var fid: int = e.get("fid", 0)
			if not st.foes.has(fid):
				return
			var f: Dictionary = st.foes[fid]
			if f.cid != 0 or f.act != "attack" or f.atk.is_empty() or f.atk.red or at.distance_to(Vector2(f.x, f.y)) > f.atk.r + 5.0:
				return
			var a := _mind(fid, f)
			var seq: int = e.get("seq", f.atk.seq)
			if a.parried.get(cid, -1) >= seq or seq > f.atk.seq:
				return
			a.parried[cid] = seq
			var d: Dictionary = Attacks.FOES[f.kind]
			# the slow, heavy blows cost it more when they're turned
			_unbalance(fid, f, a, d, d.parry * (Attacks.BIG if f.atk.windup >= 0.95 else 1.0) * (1.0 + Arsenal.stat(self, cid, "parry_posture")))
		"hurt", "block":
			if e.has("shot"):
				for i in st.shots.size():
					if st.shots[i].id == e.shot and st.shots[i].cid == 0:
						st.shots.remove_at(i)
						return
		"cast":
			Arsenal.cast(self, cid, me, at, e)
		"shoot":
			Arsenal.shoot(self, cid, me, at, e)
		"reload":
			Arsenal.take_ammo(self, cid, me, e)
		"ult":
			Arsenal.ult(self, cid, me, at, e)
		"down":
			for a: Dictionary in _ai.values():
				a.heat.erase(cid)


func owned(cid: int, key: String, fallback: String) -> String:
	var c: Dictionary = st.get("companies", {}).get(cid, {})
	return c.get(key, fallback)


## Living hostile creatures touching the circle
func near(at: Vector2, r: float) -> Array:
	var out := []
	for fid: int in st.foes:
		var f: Dictionary = st.foes[fid]
		if f.cid == 0 and f.act != "dead" and at.distance_to(Vector2(f.x, f.y)) <= r + Attacks.radius_of(f):
			out.append(fid)
	return out


# ---- getting about ----

func _rect(b: Dictionary) -> Rect2:
	return Rect2(Vector2(b.x, b.y) * Defs.CELL, Vector2(Defs.BUILDS[b.kind].size) * Defs.CELL)


func _refresh_builds() -> void:
	if st.builds.size() == _built_n and t < _built_at:
		return
	_built_n = st.builds.size()
	_built_at = t + 2.0
	for c: Vector2i in _built:
		var i := c.y * Defs.MAP.x + c.x
		_solid[i] = _rock[i]
		_grid.set_point_solid(c, _rock[i] != 0)
	_built.clear()
	_fence.clear()
	_by_cid = {}
	for bid: int in st.builds:
		var b: Dictionary = st.builds[bid]
		if not _by_cid.has(b.cid):
			_by_cid[b.cid] = []
		_by_cid[b.cid].append(bid)
		if b.kind == "field":
			continue                  # fields can be walked over
		var size: Vector2i = Defs.BUILDS[b.kind].size
		for y in size.y:
			for x in size.x:
				var c := Vector2i(int(b.x) + x, int(b.y) + y)
				if _grid.is_in_boundsv(c):
					_solid[c.y * Defs.MAP.x + c.x] = FENCE if b.kind == "fence" else HOUSE
					if b.kind == "fence":
						_fence[c.y * Defs.MAP.x + c.x] = [bid, int(b.cid)]
					_grid.set_point_solid(c)
					_built.append(c)


## Can't a creature walk here? own: the company it belongs to, whose fences let it pass
func blocked(p: Vector2, own := 0) -> bool:
	var cell := solid_at(p)
	return cell != 0 and not (cell == FENCE and own != 0 and _fence[_index(p)][1] == own)


## 0 when open, otherwise ROCK, HOUSE or FENCE
func solid_at(p: Vector2) -> int:
	var x := int(floorf(p.x / Defs.CELL))
	var y := int(floorf(p.y / Defs.CELL))
	return ROCK if x < 0 or y < 0 or x >= Defs.MAP.x or y >= Defs.MAP.y else _solid[y * Defs.MAP.x + x]


func _index(p: Vector2) -> int:
	return int(floorf(p.y / Defs.CELL)) * Defs.MAP.x + int(floorf(p.x / Defs.CELL))


## Push away from neighbours
func _crowd(here: Vector2, rad: float) -> Vector2:
	var push := Vector2.ZERO
	var r := rad + 0.9
	for q in _pos:
		var dx := here.x - q.x
		if dx > r or dx < -r:
			continue
		var dy := here.y - q.y
		if dy > r or dy < -r or (dx == 0.0 and dy == 0.0):
			continue
		var d := sqrt(dx * dx + dy * dy)
		if d < r:
			push += Vector2(dx, dy) / d * (r - d) * 3.0
	return push.limit_length(3.0)


## Which way to walk: straight there, or along a path once it has been stuck for a moment
func _way(a: Dictionary, here: Vector2, to: Vector2, dt: float) -> Vector2:
	a.mark_t += dt
	a.path_left -= dt
	if a.path_left > 0.0 and a.pi < a.path.size():
		if here.distance_to(a.path[a.pi]) < 0.7:
			a.pi += 1
			a.mark = here
			a.mark_t = 0.0
		if a.pi < a.path.size() and a.mark_t < 2.0:
			return here.direction_to(a.path[a.pi])
		a.path_left = 0.0
	if a.mark_t > 0.7:
		var stuck: bool = here.distance_to(a.mark) < 0.7
		a.mark = here
		a.mark_t = 0.0
		if stuck and _paths < 1:
			_paths += 1
			_follow(a, _find(here, to), here)
	return here.direction_to(to)


## Middles of the cells on the way there, or as near as it gets
func _find(here: Vector2, to: Vector2) -> PackedVector2Array:
	var size := Vector2(Defs.MAP) * Defs.CELL - Vector2.ONE * 0.1
	var from := Vector2i((here.clamp(Vector2.ZERO, size) / Defs.CELL).floor())
	var goal := Vector2i((to.clamp(Vector2.ZERO, size) / Defs.CELL).floor())
	var out := PackedVector2Array()
	for c in _grid.get_id_path(from, goal, true).slice(1):
		out.append((Vector2(c) + Vector2.ONE * 0.5) * Defs.CELL)
	return out


func _follow(a: Dictionary, path: PackedVector2Array, here: Vector2) -> void:
	a.path = path
	a.pi = 0
	a.path_left = 8.0
	a.mark = here
	a.mark_t = 0.0


func _move(f: Dictionary, a: Dictionary, here: Vector2, go: Vector2, sd: float, rad: float) -> float:
	if go != Vector2.ZERO and a.path_left <= 0.0:
		# feel ahead and lean to the first open side, trying the side that worked last time first
		var ahead := go.normalized() * (rad + 0.7)
		for i in TILT.size():
			var turn: float = TILT[(int(a.tilt) if i == 0 else i)]
			if i == 0 and a.tilt != 0 and not blocked(here + ahead, f.cid):
				a.tilt = 0
				break
			if not blocked(here + ahead.rotated(turn), f.cid):
				if i != 0:
					a.tilt = i
				go = go.rotated(turn)
				break
	var v: Vector2 = go + a.push
	if v == Vector2.ZERO:
		return 0.0
	var to := _slide(here, here + v * sd, minf(rad, 0.6), f.cid)
	f.x = to.x
	f.y = to.y
	return go.length() * sd if to != here else 0.0


## Moves in small steps, sliding along walls. A body that starts inside one may leave
func _slide(from: Vector2, to: Vector2, rad: float, own := 0) -> Vector2:
	if blocked(from, own):
		return to.clamp(Vector2.ONE, Vector2(Defs.MAP) * Defs.CELL - Vector2.ONE)
	rad = minf(rad, 0.8)
	var n := maxi(1, ceili(from.distance_to(to) / 0.8))
	var d := (to - from) / n
	var p := from
	for i in n:
		var x := Vector2(p.x + d.x, p.y)
		if d.x != 0.0 and not blocked(x + Vector2(signf(d.x) * rad, 0), own) and not blocked(x, own):
			p = x
		var y := Vector2(p.x, p.y + d.y)
		if d.y != 0.0 and not blocked(y + Vector2(0, signf(d.y) * rad), own) and not blocked(y, own):
			p = y
	return p
