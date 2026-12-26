extends RefCounted
## 6.1: what the host does for the Engineer, the Medic and the Mage: turrets, wires and the mech; shields, mending and Nobody Dies; chills, ice and
## the Storm Dragon. Foes, Arsenal and Moves call it. What is running lives in Foes.mv (see fresh); a turret is a zone and the mech is a creature
## of the company, so both travel to every player with the state and into a save.
## No class_name on purpose: Moves preloads it.

const MECH := "mech"                    # its kind in Attacks.FOES


static func fresh() -> Dictionary:
	return {"wires": [], "drops": [], "dragons": [], "nobody": {}, "saved": {}, "cover": {}, "bull": {}}


## The players of one company who stand, and how far they are: [[metres, pid], ...], nearest first. me is left out
static func mates(h: Foes, pid: int, at: Vector2, far: float) -> Array:
	var out := []
	var own := h.firm(pid)
	for o: int in h.st.fighters:
		var p: Dictionary = h.st.fighters[o]
		var d := at.distance_to(Vector2(p.x, p.y))
		if o != pid and h.firm(o) == own and not p.get("down", false) and d <= far:
			out.append([d, o])
	out.sort()
	return out


# ---- the Engineer ----

## Sets down a turret, if a new one is ready. One too many: the oldest goes
static func turret(h: Foes, pid: int, at: Vector2) -> bool:
	var k := h.kit(pid)
	var tune: Dictionary = Gear.KIT_TUNE
	if int(k.turrets) < 1 or not h._now_and_then("turret%d" % pid, maxf(tune.turret_least, tune.turret_wait + float(k.get("turret_wait", 0.0)))):
		return false
	var mine: Array = h.st.zones.filter(func(z: Dictionary) -> bool: return z.kind == "turret" and int(z.cid) == pid)
	while mine.size() >= int(k.turrets) + int(Arsenal.stat(h, pid, "turret_more")):
		h.st.zones.erase(mine.pop_front())
	var life: float = tune.turret_left + Arsenal.stat(h, pid, "turret_left")
	h.st.zones.append({"kind": "turret", "x": at.x, "y": at.y, "r": 0.8, "left": life, "life": life, "cid": pid, "tick": 0.35, "dir": 0.0})
	h.emit({"kind": "move", "what": "turret", "cid": pid, "at": at})
	return true


static func step_turret(h: Foes, z: Dictionary, dt: float) -> void:
	z.tick -= dt
	if z.tick > 0.0:
		return
	var tune: Dictionary = Gear.KIT_TUNE
	var at := Vector2(z.x, z.y)
	var k := h.kit(int(z.cid))
	var best := 0
	var close: float = tune.turret_r
	for fid: int in h.near(at, tune.turret_r):
		var f: Dictionary = h.st.foes[fid]
		var gap := at.distance_to(Vector2(f.x, f.y)) - Attacks.radius_of(f)
		if gap < close and f.act != "sleep" and not Attacks.on_side(f, h.firm(int(z.cid))) and h.Moves.open_way(h, at, Vector2(f.x, f.y)):
			close = gap
			best = fid
	if best == 0:
		z.tick = 0.15
		return
	z.tick = float(tune.turret_every) * (float(tune.turret_fast) if int(k.turrets) > 1 else 1.0)
	var to := Vector2(h.st.foes[best].x, h.st.foes[best].y)
	z.dir = (to - at).angle()
	h.emit({"kind": "move", "what": "zap", "cid": int(z.cid), "at": at, "to": to, "fid": best})
	zap(h, best, float(tune.turret_dmg), int(z.cid), float(tune.turret_posture))


## Anything the Engineer built hits something: the wire, a turret, the mech's landing
static func zap(h: Foes, fid: int, n: float, pid: int, posture: float) -> void:
	h.damage(fid, n * (1.0 + float(h.kit(pid).get("turret", 0.0))), pid, posture, "turret")
	h.brand(fid, "short", pid)


## Live wire: lies along the drawn line for WIRE_TIME and bites whatever stands on it
static func wire(h: Foes, pid: int, pts: PackedVector2Array) -> void:
	h.mv.wires.append({"pid": pid, "pts": pts, "end": h.t + Fighter.WIRE_TIME, "next": h.t + 0.15})
	h.emit({"kind": "move", "what": "wire", "cid": pid, "at": pts[0], "pts": pts, "t": Fighter.WIRE_TIME})


static func _step_wire(h: Foes, w: Dictionary) -> void:
	w.next += Fighter.WIRE_TICK
	var pts: PackedVector2Array = w.pts
	var hit := {}
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var b := pts[i]
		for fid: int in h.near((a + b) * 0.5, a.distance_to(b) * 0.5 + Fighter.WIRE_WIDE):
			var f: Dictionary = h.st.foes.get(fid, {})
			if hit.has(fid) or f.is_empty():
				continue
			var p := Vector2(f.x, f.y)
			if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) > Fighter.WIRE_WIDE + Attacks.radius_of(f):
				continue
			hit[fid] = true
			if not Attacks.FOES[f.kind].get("boss", false):
				f.slow = maxf(f.slow, 0.8)
			zap(h, fid, Fighter.WIRE_DMG, int(w.pid), Fighter.WIRE_POSTURE)
	if not hit.is_empty():
		h.emit({"kind": "move", "what": "bite", "cid": int(w.pid), "at": pts[0], "fids": hit.keys()})


## Mech Drop: it is on its way down to this spot
static func mech(h: Foes, pid: int, me: Dictionary, at: Vector2, to: Variant) -> void:
	var spot: Vector2 = to if to is Vector2 and to.is_finite() else at + Vector2.from_angle(float(me.get("dir", 0.0))) * 3.0
	spot = at + (spot - at).limit_length(Fighter.MECH_FAR)
	while spot.distance_to(at) > 0.5 and h.blocked(spot, h.firm(pid)):
		spot = spot.move_toward(at, 0.5)
	h.mv.drops.append({"pid": pid, "to": spot, "t": h.t + Fighter.MECH_IN})
	h.ult_end[pid] = h.t
	h.emit({"kind": "move", "what": "mech", "cid": pid, "at": spot, "t": Fighter.MECH_IN})


static func _mech_lands(h: Foes, d: Dictionary) -> void:
	var pid: int = d.pid
	var to: Vector2 = d.to
	Arsenal.boom(h, to, Fighter.MECH_R, Fighter.MECH_DMG * (1.0 + Arsenal.stat(h, pid, "ult")), Fighter.MECH_POSTURE, pid, "turret")
	var fid := h.spawn(MECH, to)
	var f: Dictionary = h.st.foes.get(fid, {})
	if f.is_empty():
		return
	f.cid = h.firm(pid)
	f.target = 0
	f.mech = pid
	f.act = "idle"                       # it does not grow out of the ground as they do
	f.mech_left = Fighter.MECH_TIME
	h.emit({"kind": "move", "what": "mech_land", "cid": pid, "at": to, "fid": fid})


## Its time runs out wherever it stands. It stays near whoever called it
static func _step_mechs(h: Foes, dt: float) -> void:
	for fid: int in h.friendly:
		var f: Dictionary = h.st.foes.get(fid, {})
		if not f.has("mech"):
			continue
		var p: Dictionary = h.st.fighters.get(int(f.mech), {})
		if not p.is_empty():
			f.home = Vector2(p.x, p.y)
		f.mech_left -= dt
		if f.mech_left <= 0.0 and f.act != "dead":
			h.emit({"kind": "move", "what": "mech_end", "cid": int(f.mech), "at": Vector2(f.x, f.y)})
			h.st.foes.erase(fid)


# ---- the Medic ----

## A shield for that player, unless they had one a moment ago
static func cover(h: Foes, pid: int, whom: int, at: Vector2, must := false) -> void:
	var tune: Dictionary = Gear.KIT_TUNE
	if not must and h.t < float(h.mv.cover.get(whom, -9.0)):
		return
	h.mv.cover[whom] = h.t + float(tune.cover_wait)
	h.emit({"kind": "move", "what": "cover", "cid": pid, "for": whom, "at": at, "n": (tune.cover if whom != pid or must else tune.cover_self) * (1.0 + Arsenal.stat(h, pid, "cover")), "t": tune.cover_time})


## Heals the Medic and everybody of the company who stands within r
static func mend(h: Foes, pid: int, at: Vector2, n: float, r: float) -> void:
	var whom := [pid]
	for m: Array in mates(h, pid, at, r):
		whom.append(m[1])
	h.emit({"kind": "move", "what": "mend", "cid": pid, "for": whom, "at": at, "n": n, "r": r})


## A parry that counted
static func parried(h: Foes, pid: int, at: Vector2) -> void:
	var k := h.kit(pid)
	if k.triage:
		cover(h, pid, pid, at)
		var by := mates(h, pid, at, Gear.KIT_TUNE.cover_r)
		if not by.is_empty():
			var p: Dictionary = h.st.fighters[by[0][1]]
			cover(h, pid, by[0][1], Vector2(p.x, p.y))
	if k.tonic and h._now_and_then("mend%d" % pid, Gear.KIT_TUNE.mend_wait):
		mend(h, pid, at, Gear.KIT_TUNE.mend, Gear.KIT_TUNE.mend_r)


## A hostile creature died near a Medic
static func killed(h: Foes, at: Vector2) -> void:
	for pid: int in h.st.fighters:
		var p: Dictionary = h.st.fighters[pid]
		var there := Vector2(p.x, p.y)
		if not p.get("down", false) and there.distance_to(at) <= Gear.KIT_TUNE.mend_r and h.kit(pid).tonic and h._now_and_then("mend%d" % pid, Gear.KIT_TUNE.mend_wait):
			mend(h, pid, there, Gear.KIT_TUNE.mend, Gear.KIT_TUNE.mend_r)


## Gets a fallen team mate up where they lie. Only a siege leaves anybody lying (SimSiege)
static func lift(h: Foes, pid: int, by: int) -> void:
	var sim: Object = h._sim.get_ref()
	if sim is Sim:
		SimSiege.lift(sim, pid, by)


## Emergency rounds: the Medic runs past, and whoever is on the way is shielded, mended and pulled to their feet
static func aid(h: Foes, d: Dictionary, a: Vector2, b: Vector2) -> void:
	var own := h.firm(d.pid)
	for o: int in h.st.fighters:
		var p: Dictionary = h.st.fighters[o]
		var at := Vector2(p.x, p.y)
		if o == int(d.pid) or d.aid.has(o) or h.firm(o) != own or Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at) > Fighter.ROUNDS_WIDE:
			continue
		d.aid[o] = true
		if p.get("down", false):
			lift(h, o, d.pid)
		cover(h, d.pid, o, at, true)
		h.emit({"kind": "move", "what": "mend", "cid": d.pid, "for": [o], "at": at, "n": Fighter.ROUNDS_HEAL, "r": 1.0})


## Nobody Dies: for a few seconds nobody of the company can fall, everybody hits harder and is mended, and the fallen get up
static func nobody(h: Foes, pid: int, at: Vector2) -> void:
	var own := h.firm(pid)
	var whom := []
	for o: int in h.st.fighters:
		if h.firm(o) == own:
			whom.append(o)
			if h.st.fighters[o].get("down", false):
				lift(h, o, pid)
	h.mv.saved[own] = h.t + Fighter.NOBODY_TIME
	h.mv.nobody[pid] = {"end": h.t + Fighter.NOBODY_TIME, "next": h.t + 0.5}
	h.emit({"kind": "move", "what": "nobody", "cid": pid, "at": at, "t": Fighter.NOBODY_TIME, "for": whom})
	Arsenal.boom(h, at, Fighter.NOBODY_R, Fighter.NOBODY_DMG * (1.0 + Arsenal.stat(h, pid, "ult")), Fighter.NOBODY_POSTURE, pid, "ult")


static func _step_nobody(h: Foes, pid: int) -> void:
	var d: Dictionary = h.mv.nobody[pid]
	var p: Dictionary = h.st.fighters.get(pid, {})
	if h.t >= d.end or p.is_empty():
		h.mv.nobody.erase(pid)
		h.ult_end[pid] = h.t
		return
	if h.t >= d.next:
		d.next += Fighter.NOBODY_EVERY
		mend(h, pid, Vector2(p.x, p.y), Fighter.NOBODY_HEAL, 99.0)


# ---- the Mage ----

## One chill. The second within a few seconds freezes
static func chill(h: Foes, fid: int, pid: int) -> void:
	var f: Dictionary = h.st.foes.get(fid, {})
	if f.is_empty() or f.act == "dead" or f.cid != 0 or f.get("ice", 0.0) > 0.0:
		return
	var a := h._mind(fid, f)
	if h.t < float(a.get("thaw", -9.0)) or h.t < float(a.get("chill_t", -9.0)) + float(Gear.KIT_TUNE.chill_wait):
		return
	var cold: bool = h.t < float(a.get("chill_t", -99.0)) + float(Gear.KIT_TUNE.chill_hold)
	a["chill_t"] = h.t
	if cold:
		freeze(h, fid, pid)
	else:
		h.emit({"kind": "kit", "what": "chill", "fid": fid, "at": Vector2(f.x, f.y), "cid": pid})


## Ice: it stands still until the ice is gone. A boss, or a mini-boss, is only slowed for a moment
static func freeze(h: Foes, fid: int, pid: int) -> void:
	var f: Dictionary = h.st.foes.get(fid, {})
	if f.is_empty() or f.act in ["dead", "held", "sleep"] or f.hp <= 0.0 or f.cid != 0 or f.get("ice", 0.0) > 0.0:
		return
	var a := h._mind(fid, f)
	if h.t < float(a.get("thaw", -9.0)):
		return
	var tune: Dictionary = Gear.KIT_TUNE
	var k := h.kit(pid)
	h.brand(fid, "cold", pid)
	a["chill_t"] = -99.0
	var there := Vector2(f.x, f.y)
	if Attacks.FOES[f.kind].get("boss", false) or int(f.get("elite", 0)) == 2:
		a["thaw"] = h.t + float(tune.thaw)
		f.slow = maxf(f.slow, 0.8)
	else:
		f["ice"] = (float(tune.freeze) + float(k.get("freeze", 0.0))) * (float(tune.freeze_elite) if int(f.get("elite", 0)) == 1 else 1.0)
		a["thaw"] = h.t + float(f.ice) + float(tune.thaw)
		if f.act != "stagger":
			f.atk = {}
			h._act(f, "flinch")
		h.emit({"kind": "kit", "what": "freeze", "fid": fid, "at": there, "cid": pid, "t": f.ice})
	if k.frostbite:
		for o: int in h.near(there, tune.chill_r):
			if o != fid:
				chill(h, o, pid)


## A heavy blow or a blast on ice, by anybody: it bursts over everything near it
static func shatter(h: Foes, fid: int, f: Dictionary, pid: int) -> void:
	f.ice = 0.0
	var tune: Dictionary = Gear.KIT_TUNE
	var n: float = tune.shatter * (1.0 + Arsenal.stat(h, pid, "spell") + Arsenal.stat(h, pid, "shatter")) * (float(tune.shatter_more) if h.kit(pid).frostbite else 1.0)
	var at := Vector2(f.x, f.y)
	h.emit({"kind": "kit", "what": "shatter", "fid": fid, "at": at, "cid": pid, "r": tune.shatter_r})
	for o: int in h.near(at, tune.shatter_r):
		h.damage(o, n, pid, tune.shatter_posture, "spell", {"shatter": true})


## Ice wall: spikes of ice along the drawn line, one after another. Whatever they hit freezes at once
static func spines(h: Foes, pid: int, spots: PackedVector2Array) -> void:
	h.cast_n += 1
	var power := Arsenal.spell_power(h, pid) * Fighter.SPINE_WORTH
	for i in spots.size():
		var wait := 0.22 + i * 0.05
		var way := (spots[mini(i + 1, spots.size() - 1)] - spots[maxi(i - 1, 0)]).angle()
		h.st.zones.append({"kind": "spikes", "ice": true, "x": spots[i].x, "y": spots[i].y, "r": Fighter.SPINE_R, "left": wait + 0.7, "wait": wait, "dir": way, "cid": pid, "power": power, "n": h.cast_n})
	h.emit({"kind": "move", "what": "spines", "cid": pid, "at": spots[0], "pts": spots})


## Storm Dragon: it flies along the drawn line and freezes and strikes whatever is under it
static func dragon(h: Foes, pid: int, pts: PackedVector2Array) -> void:
	h.mv.dragons.append({"pid": pid, "pts": pts, "d": -Fighter.DRAGON_IN * Fighter.DRAGON_SPEED, "next": 0.0, "n": Fighter.DRAGON_DMG * Arsenal.spell_power(h, pid) * (1.0 + Arsenal.stat(h, pid, "ult"))})
	h.ult_end[pid] = h.t
	h.emit({"kind": "move", "what": "dragon", "cid": pid, "at": pts[0], "pts": pts, "wait": Fighter.DRAGON_IN})


## Where something is that has gone d metres along a line
static func along(pts: PackedVector2Array, d: float) -> Vector2:
	for i in range(1, pts.size()):
		var seg := pts[i - 1].distance_to(pts[i])
		if d <= seg and seg > 0.0:
			return pts[i - 1].lerp(pts[i], d / seg)
		d -= seg
	return pts[pts.size() - 1]


static func _long(pts: PackedVector2Array) -> float:
	var n := 0.0
	for i in range(1, pts.size()):
		n += pts[i - 1].distance_to(pts[i])
	return n


static func _step_dragon(h: Foes, d: Dictionary, dt: float) -> bool:
	d.d += Fighter.DRAGON_SPEED * dt
	d.next -= dt
	if d.d >= 0.0 and d.next <= 0.0:
		d.next += Fighter.DRAGON_TICK
		var at := along(d.pts, d.d)
		for fid: int in h.near(at, Fighter.DRAGON_R):
			h.damage(fid, d.n, d.pid, Fighter.DRAGON_POSTURE, "spell")
			freeze(h, fid, d.pid)
	return d.d >= _long(d.pts) + Fighter.DRAGON_R


# ---- hooks ----

## Somebody's hit took hold of a creature: what their class does with it. Called at the end of Foes.damage
static func after(h: Foes, fid: int, pid: int, how: String, more: Dictionary) -> void:
	if more.has("shatter") or more.has("blocked"):
		return
	var k := h.kit(pid)
	if how == "spell" and k.chill:
		chill(h, fid, pid)
	elif how == "gun" or how == "heavy" or more.has("third"):
		if k.chill:
			chill(h, fid, pid)
		if k.triage:
			h.brand(fid, "dose", pid)


## A flash left from that spot
static func flashed(h: Foes, pid: int, from: Vector2) -> void:
	match h.Moves.klass(h, pid):
		"engineer":
			turret(h, pid, from)
		"medic":
			if h.kit(pid).triage:
				cover(h, pid, pid, from)


static func step(h: Foes, dt: float) -> void:
	var mv: Dictionary = h.mv
	for i in range(mv.wires.size() - 1, -1, -1):
		var w: Dictionary = mv.wires[i]
		if h.t >= w.next:
			_step_wire(h, w)
		if h.t >= w.end:
			mv.wires.remove_at(i)
	for i in range(mv.drops.size() - 1, -1, -1):
		if h.t >= float(mv.drops[i].t):
			var d: Dictionary = mv.drops[i]
			mv.drops.remove_at(i)
			_mech_lands(h, d)
	_step_mechs(h, dt)
	for pid: int in mv.nobody.keys():
		_step_nobody(h, pid)
	for i in range(mv.dragons.size() - 1, -1, -1):
		if _step_dragon(h, mv.dragons[i], dt):
			mv.dragons.remove_at(i)
