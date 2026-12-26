extends RefCounted
## 6.3: every item has a light and a heavy attack of its own. This file holds how long each takes (TIME, which Fighter reads) and what the host does with it.
## The way of an attack: Fighter plays act "own" and sends {"kind":"own","id","what","at","dir","to","held"}; use() checks it and does it.
## Ordinary swings and bullets still go their old way. struck() and shot_info() add what is special about them.
## Everything an item does to a creature goes through hit(), which names the item (more.item) in Foes.damage. The forge's abilities hang there.
## What lasts is a zone of kind "own" with id (the item) and what. What clings to a creature is f.own[item] = a number.
## No class_name on purpose: Arsenal preloads it.

const Six := preload("res://combat/six.gd")
const Spells := preload("res://combat/spells.gd")
const POWER := [1.0, 1.15, 1.3, 1.5]  # what a heavy attack is worth at each level of power
const BLOWN := 6.0                    # metres "throws them" means

## Seconds: w = until it comes, end = the whole move. sta: stamina of something in the melee slot. cost: bullets of something in the gun slot (99: all).
## wait: until a gun may fire again. dash + dash_t: metres and seconds you travel from w on (leap: only as far as you aim). land: it comes when you arrive.
## hold + tick: goes on while the key is down, this long at most, with a bite every so often (tick_sta: stamina a bite, tick_cost: bullets). let: the end of it counts too.
## safe: seconds nothing hurts you. still: your feet are planted. cd: seconds until this one works again. warp: you appear at your aim, this far at most
const HEAVY := {
	"sabre": {"w": 0.42, "end": 0.85, "sta": 26.0, "dash": 4.0, "dash_t": 0.16, "safe": 0.2},
	"spear": {"w": 0.45, "end": 0.95, "sta": 30.0},
	"edge": {"w": 0.55, "end": 1.05, "sta": 30.0},
	"glaive": {"w": 0.5, "end": 0.95, "sta": 28.0},
	"scales": {"w": 0.45, "end": 0.9, "cost": 2, "wait": 1.0},
	"contract": {"w": 0.4, "end": 0.8, "cost": 2, "wait": 1.0},
	"returner": {"w": 0.25, "end": 0.55, "cost": 2, "wait": 0.7},
	"cards": {"w": 0.3, "end": 0.6, "cost": 1, "wait": 0.7},
	"writ": {"w": 0.3, "end": 0.7, "cost": 1, "wait": 0.8},
	"gavel": {"w": 0.35, "end": 0.75, "cost": 2, "wait": 1.2},

	"pistol": {"w": 0.2, "end": 0.6, "cost": 99, "wait": 0.6},
	"ticker": {"w": 0.3, "end": 0.6, "cost": 1, "wait": 0.3, "hold": 2.6, "tick": 0.07, "tick_cost": 1, "still": true},
	"shotgun": {"w": 0.3, "end": 0.75, "cost": 2, "wait": 1.1},
	"magnum": {"w": 0.45, "end": 0.85, "cost": 3, "wait": 0.9},
	"ball": {"w": 0.45, "end": 0.9, "sta": 28.0, "cd": 6.0},
	"ledger": {"w": 0.45, "end": 0.9, "sta": 26.0},
	"daggers": {"w": 0.3, "end": 0.6, "sta": 24.0, "warp": 6.0, "safe": 0.35},
	"bayonet": {"w": 0.4, "end": 0.95, "sta": 28.0, "dash": 6.0, "dash_t": 0.32},
	"knuckles": {"w": 0.36, "end": 0.8, "sta": 24.0},
	"bar": {"w": 0.5, "end": 0.95, "sta": 32.0},

	"launcher": {"w": 0.25, "end": 0.55, "cost": 2, "wait": 0.5},
	"flamer": {"w": 0.4, "end": 0.8, "cost": 8, "wait": 0.7},
	"cluster": {"w": 0.4, "end": 0.85, "cost": 1, "wait": 1.0},
	"cannon": {"w": 0.4, "end": 0.8, "cost": 1, "wait": 0.6, "cd": 3.0},
	"case": {"w": 0.55, "end": 1.05, "sta": 34.0, "cd": 5.0},
	"skull": {"w": 0.5, "end": 0.95, "sta": 28.0},
	"pipe": {"w": 0.52, "end": 0.95, "sta": 28.0},
	"hammer": {"w": 0.4, "end": 1.15, "sta": 34.0, "dash": 5.0, "dash_t": 0.36, "leap": true, "land": true, "safe": 0.3},
	"ripper": {"w": 0.4, "end": 0.75, "sta": 24.0, "dash": 6.0, "dash_t": 0.7},
	"wrecker": {"w": 0.35, "end": 0.8, "sta": 16.0, "hold": 2.8, "tick": 0.35, "tick_sta": 6.0, "let": true},

	"wrench": {"w": 0.45, "end": 1.0, "sta": 28.0},
	"breaker": {"w": 0.55, "end": 1.05, "sta": 32.0},
	"grinder": {"w": 0.4, "end": 0.8, "sta": 26.0},
	"cable": {"w": 0.42, "end": 0.95, "sta": 30.0},
	"magnet": {"w": 0.25, "end": 0.55, "cost": 2, "wait": 0.6, "cd": 4.0},
	"watch": {"w": 0.3, "end": 0.6, "cost": 2, "wait": 0.6, "cd": 14.0, "safe": 0.5},
	"rivet": {"w": 0.25, "end": 0.55, "cost": 1, "wait": 0.6},
	"arc": {"w": 0.35, "end": 0.7, "cost": 1, "wait": 0.8},
	"spiker": {"w": 0.4, "end": 0.8, "cost": 1, "wait": 1.0},
	"tube": {"w": 0.4, "end": 0.8, "cost": 2, "wait": 0.9},

	"dart": {"w": 0.3, "end": 0.65, "cost": 2, "wait": 0.6},
	"flushot": {"w": 0.3, "end": 0.65, "cost": 1, "wait": 0.7},
	"sprayer": {"w": 0.4, "end": 0.8, "cost": 8, "wait": 0.6},
	"needle": {"w": 0.4, "end": 0.85, "cost": 1, "wait": 1.1},
	"vials": {"w": 0.45, "end": 0.95, "sta": 32.0},
	"heart": {"w": 0.35, "end": 0.75, "sta": 26.0, "cd": 6.0},
	"drip": {"w": 0.4, "end": 0.85, "sta": 28.0, "cd": 5.0},
	"bonesaw": {"w": 0.42, "end": 0.95, "sta": 28.0},
	"crutch": {"w": 0.25, "end": 0.85, "sta": 28.0, "dash": 3.8, "dash_t": 0.3, "land": true, "safe": 0.4},
	"paddles": {"w": 0.6, "end": 1.1, "sta": 34.0},

	"wand": {"w": 0.35, "end": 0.7, "cost": 3, "wait": 0.5},
	"shard": {"w": 0.25, "end": 0.55, "cost": 1, "wait": 0.5},
	"storm": {"w": 0.45, "end": 0.9, "cost": 2, "wait": 0.9},
	"icicle": {"w": 0.3, "end": 0.65, "cost": 1, "wait": 1.0, "hold": 1.5, "let": true},
	"globe": {"w": 0.45, "end": 0.9, "sta": 28.0, "cd": 4.0},
	"stormorb": {"w": 0.2, "end": 0.5, "sta": 26.0, "safe": 0.35},
	"cane": {"w": 0.45, "end": 0.9, "sta": 28.0},
	"fan": {"w": 0.35, "end": 0.75, "sta": 26.0},
	"mace": {"w": 0.6, "end": 1.1, "sta": 32.0},
	"scythe": {"w": 0.4, "end": 0.9, "sta": 28.0, "dash": 6.0, "dash_t": 0.45}}
## Light attacks that are no swing and no bullet: magic items in the melee slot, and saws that run while you hold the key
const LIGHT := {
	"ball": {"w": 0.16, "end": 0.42, "sta": 11.0}, "ledger": {"w": 0.16, "end": 0.42, "sta": 11.0}, "case": {"w": 0.2, "end": 0.5, "sta": 13.0}, "skull": {"w": 0.18, "end": 0.46, "sta": 12.0},
	"vials": {"w": 0.2, "end": 0.52, "sta": 13.0}, "heart": {"w": 0.12, "end": 0.38, "sta": 11.0}, "globe": {"w": 0.2, "end": 0.5, "sta": 12.0}, "stormorb": {"w": 0.14, "end": 0.4, "sta": 11.0},
	"ripper": {"w": 0.12, "end": 0.32, "sta": 6.0, "hold": 20.0, "tick": 0.16, "tick_sta": 3.6}, "grinder": {"w": 0.12, "end": 0.32, "sta": 6.0, "hold": 20.0, "tick": 0.16, "tick_sta": 3.6}}
## Swings that send something along: the host hears of every one of them, hit or not
const SWUNG := ["bayonet", "wrench", "pipe", "fan"]
## The bite of the things that follow or stay
const T := {
	"far_off": 0.5,
	"flag_r": 5.0, "flag_left": 6.0, "flag": 0.2, "rift_wait": 1.0, "rift": 0.22, "tear_left": 1.6, "tear_len": 6.0,
	"scales_far": 11.0, "scales_part": 1.2, "scales_most": 60.0, "scales_time": 9.0, "tie_left": 7.0, "tie_far": 7.0, "tie_part": 0.4,
	"circle_left": 2.0, "cards_most": 12, "card": 8.5,
	"fourth": 2.0, "ball_time": 6.0, "ball_crit": 2.2, "ball_r": 10.0, "coins": 60.0, "debt": 9.0, "debt_more": 5.0, "debt_old": 6.0, "debt_time": 14.0,
	"parcel_left": 8.0, "patch_left": 3.0, "gate_left": 9.0, "small": 130.0, "swallow": 3,
	"armour_time": 8.0, "armour": 0.2, "poles": 2.2, "stash": 2.0, "stash_more": 1.25, "rivets_most": 10, "rivet": 12.0, "fence_left": 5.0, "spikes_left": 6.0, "tube_every": 0.9,
	"poison": 3.5, "poison_boss": 0.3, "poison_time": 5.0, "sick_time": 7.0, "sleep_left": 4.0, "acid_time": 5.0, "acid": 0.2, "beat": 0.8, "beat_in": 0.2, "link_left": 6.0, "drip_r": 2.6, "drip_left": 10.0, "drip": 1.6,
	"deep": 0.07, "deep_most": 8, "deep_time": 5.0, "limb_time": 12.0, "limb": 0.5, "up_r": 4.0, "up_cd": 25.0,
	"rune_left": 5.0, "rune_every": 0.45, "splinters_most": 10, "splinter": 12.0, "wall_left": 4.0, "globe_left": 4.0, "trap": 3.0, "orb_left": 7.0, "orb_every": 0.7, "crystal_left": 9.0, "crystal": 7.0, "trail_left": 3.0}


static func is_gun(id: String) -> bool:
	return Gear.GUNS.has(id)


static func of(id: String) -> Dictionary:
	return Gear.GUNS.get(id, Gear.WEAPONS.get(id, {}))


static func magic(id: String) -> bool:
	return of(id).get("magic", false)


static func timing(id: String, what: String) -> Dictionary:
	return LIGHT.get(id, {}) if what == "light" else (HEAVY.get(id, {}) if what == "heavy" else {})


static func fresh() -> Dictionary:
	return {"used": {}, "queue": [], "owe": {}, "n": {}}


# ---- what every attack goes through ----

## What this item does in the hands of this player: honing and skills
static func worth(h: Foes, pid: int, id: String) -> float:
	return (1.0 + Arsenal.stat(h, pid, "spell" if magic(id) else ("gun" if is_gun(id) else "melee"))) * Arsenal.hone(h, pid, id)


static func how_of(id: String, light := false) -> String:
	return "spell" if magic(id) else ("gun" if is_gun(id) else ("melee" if light else "heavy"))


## One item hurts one creature. n is a finished number. from: where it comes from, for shields and the bosses' distance. Returns the damage dealt
static func hit(h: Foes, pid: int, id: String, fid: int, n: float, posture: float, from := Vector2.INF, more := {}) -> float:
	var f: Dictionary = h.st.foes.get(fid, {})
	if f.is_empty() or f.act == "dead" or f.cid != 0:
		return 0.0
	var how: String = more.get("how", how_of(id, more.has("light")))
	var there := Vector2(f.x, f.y)
	var info: Dictionary = more.duplicate()
	info.erase("how")
	info.erase("light")
	info["item"] = id
	if info.has("lvl") and not is_gun(id):
		var had: Dictionary = Gear.held(h.company(pid)).traits
		if had.has("litigious") and f.get("served", 0.0) > 0.0:
			n *= 1.0 + Gear.TUNE.mark
			f.served = minf(f.served, 0.6)
			h._tell("litigious", there, pid, fid)
		if had.has("disruptive") and f.act == "attack" and not f.atk.is_empty() and f.act_t < f.atk.windup:
			posture *= Gear.TUNE.disrupt
			h._tell("disruptive", there, pid, fid)
	if from != Vector2.INF:
		if how == "gun":
			n *= Arsenal.gun_part(h, pid, f, from.distance_to(there))
		if h.shielded(f, from):
			var opens: bool = how == "heavy" and Attacks.FOES[f.kind].has("opens")
			n *= 0.35 if opens else (Arsenal.MAGIC_LIGHT if how == "spell" else Arsenal.LIGHT)
			posture *= 1.0 if opens else Arsenal.LIGHT
			info["blocked"] = true
			if opens:
				f.open = maxf(f.get("open", 0.0), 1.0)
	var dealt := h.damage(fid, n, pid, posture, how, info)
	if dealt > 0.0 and not info.has("blocked") and not info.has("plain"):
		_fed(h, pid, id)
	if info.has("lvl") and not is_gun(id) and dealt > 0.0:
		var perks: Dictionary = Gear.held(h.company(pid)).traits
		if not perks.is_empty() and h.st.foes.has(fid):
			h._answer(pid, fid, f, {"act": "own"}, true, dealt, perks, from if from != Vector2.INF else there)      # found items answer to it as to any heavy blow
	if info.has("lvl") and h.kit(pid).burst and h._now_and_then("burst%d" % pid, Gear.KIT_TUNE.burst_wait):
		Arsenal.boom(h, there, Gear.KIT_TUNE.burst_r, n * Gear.KIT_TUNE.burst, Gear.KIT_TUNE.burst_posture, pid, "blast")      # 6.2: their heavy blows burst
	return dealt


## Everybody hostile in a circle (or the part of it ahead), nests and what a base is built of too. Returns who was hit
static func area(h: Foes, pid: int, id: String, at: Vector2, r: float, n: float, posture: float, more := {}, dir := INF, half := PI) -> Array:
	var out := []
	for fid: int in h.near(at, r):
		var f: Dictionary = h.st.foes.get(fid, {})
		if f.is_empty():
			continue
		var to := Vector2(f.x, f.y) - at
		if dir != INF and to.length() > Attacks.radius_of(f) and absf(angle_difference(dir, to.angle())) > half + atan2(Attacks.radius_of(f), to.length()):
			continue
		hit(h, pid, id, fid, n, posture, at, more)
		out.append(fid)
	var how: String = more.get("how", how_of(id))
	var spot := at if dir == INF else at + Vector2.from_angle(dir) * r * 0.5
	for nest: Variant in h._nests_near(spot, r if dir == INF else r * 0.6):
		h._hurt_nest(nest, n, pid, how)
	if how == "blast":
		h.blast_stones(at, r, n, pid)
	return out


## Everybody on a line
static func line(h: Foes, pid: int, id: String, at: Vector2, to: Vector2, wide: float, n: float, posture: float, more := {}) -> Array:
	var out := []
	for fid: int in h.near((at + to) * 0.5, at.distance_to(to) * 0.5 + wide):
		var f: Dictionary = h.st.foes.get(fid, {})
		if f.is_empty() or Geometry2D.get_closest_point_to_segment(Vector2(f.x, f.y), at, to).distance_to(Vector2(f.x, f.y)) > wide + Attacks.radius_of(f):
			continue
		hit(h, pid, id, fid, n, posture, at, more)
		out.append(fid)
	var seen := {}
	for i in 4:
		for nest: Variant in h._nests_near(at.lerp(to, i / 3.0), wide):
			if not seen.has(nest):
				seen[nest] = true
				h._hurt_nest(nest, n, pid, more.get("how", how_of(id)))
	return out


static func tell(h: Foes, pid: int, id: String, what: String, at: Vector2, more := {}) -> void:
	var e := {"kind": "own", "id": id, "what": what, "cid": pid, "at": at}
	e.merge(more)
	h.emit(e)


static func zone(h: Foes, pid: int, id: String, what: String, at: Vector2, r: float, left: float, power: float, more := {}) -> Dictionary:
	var z := {"kind": "own", "id": id, "what": what, "x": at.x, "y": at.y, "r": r, "left": left, "life": left, "tick": 0.0, "dir": 0.0, "cid": pid, "power": power}
	z.merge(more, true)
	h.st.zones.append(z)
	return z


static func zones_of(h: Foes, pid: int, id: String, what: String) -> Array:
	return h.st.zones.filter(func(z: Dictionary) -> bool: return z.kind == "own" and z.id == id and z.what == what and int(z.cid) == pid)


static func clear(h: Foes, pid: int, id: String, what: String) -> void:
	for z: Dictionary in zones_of(h, pid, id, what):
		h.st.zones.erase(z)


static func shot(h: Foes, pid: int, id: String, what: String, at: Vector2, dir: float, n: float, posture: float, spd: float, far: float, more := {}) -> void:
	var info := {"own": [id, what], "spd": spd, "left": far / spd, "dmg": n, "posture": posture, "how": how_of(id), "pierce": 0, "of": 1}
	info.merge(more, true)
	Arsenal.add_shot(h, "own", at, dir, pid, 0, info)


static func later(h: Foes, wait: float, what: Callable) -> void:
	h.mv.own.queue.append([h.t + wait, what])


## Something of this item clings to a creature: n more of it, at most so many, for so long
static func cling(h: Foes, fid: int, id: String, time: float, n := 1.0, most := 1.0) -> float:
	var f: Dictionary = h.st.foes.get(fid, {})
	if f.is_empty() or f.act == "dead" or f.hp <= 0.0 or f.cid != 0:
		return 0.0
	var own: Dictionary = f.get_or_add("own", {})
	own[id] = minf(most, float(own.get(id, 0.0)) + n)
	h._mind(fid, f).get_or_add("own", {})[id] = h.t + time
	return own[id]


static func on(f: Dictionary, id: String) -> float:
	return float(f.get("own", {}).get(id, 0.0))


static func loose(f: Dictionary, id: String) -> void:
	if f.has("own"):
		f.own.erase(id)


static func place(h: Foes, fid: int) -> Vector2:
	var f: Dictionary = h.st.foes.get(fid, {})
	return Vector2(f.x, f.y) if not f.is_empty() else Vector2.INF


static func alive(h: Foes, fid: int) -> bool:
	var f: Dictionary = h.st.foes.get(fid, {})
	return not f.is_empty() and f.act != "dead" and f.hp > 0.0


static func big(f: Dictionary) -> bool:
	return Attacks.FOES[f.kind].get("boss", false) or int(f.get("elite", 0)) == 2


## Who the player means: whoever stands at the aim, or the nearest ahead of them. 0 = nobody
static func meant(h: Foes, at: Vector2, to: Vector2, far: float, sees := true) -> int:
	var best := 0
	var close := INF
	for fid: int in h.near(at, far):
		var p := place(h, fid)
		if h.st.foes[fid].act == "held" or sees and not h.Moves.open_way(h, at, p):
			continue
		var off := p.distance_to(to)
		if off > 2.5:
			var turn := absf(angle_difference((to - at).angle(), (p - at).angle()))
			if turn > 0.7:
				continue
			off += 2.5 + turn * 3.0
		if off < close:
			close = off
			best = fid
	return best


## Nobody there to aim at: then it strikes the first nest, siege anchor or part of a base on the way
static func stone(h: Foes, pid: int, id: String, at: Vector2, to: Vector2, far: float, n: float) -> void:
	var way := (to - at).normalized()
	for i in range(1, ceili(minf(far, at.distance_to(to) + 1.0) / 0.5) + 1):
		var found: Array = h._nests_near(at + way * i * 0.5, 0.5)
		if not found.is_empty():
			h._hurt_nest(found[0], n, pid, how_of(id))
			return


## The nearest one from a point
static func nearest(h: Foes, at: Vector2, far: float, not_these: Array = []) -> int:
	var best := 0
	var close := INF
	for fid: int in h.near(at, far):
		var p := place(h, fid)
		if fid in not_these or h.st.foes[fid].act in ["held", "sleep"] or p.distance_to(at) >= close or not h.Moves.open_way(h, at, p):
			continue
		close = p.distance_to(at)
		best = fid
	return best


## As far as nothing solid is in the way
static func reach(h: Foes, at: Vector2, to: Vector2) -> Vector2:
	var out := at
	var n := maxi(1, ceili(at.distance_to(to) / 0.4))
	for i in range(1, n + 1):
		var p := at.lerp(to, float(i) / n)
		var cell := h.solid_at(p)
		if cell != 0 and cell != Foes.FENCE:
			break
		out = p
	return out


static func drag(h: Foes, pid: int, fid: int, to: Vector2, stop := 1.2) -> void:
	if alive(h, fid):
		var way := to - place(h, fid)
		if way.length() > stop:
			h.shove(fid, way.limit_length(way.length() - stop), pid)


static func slow(h: Foes, fid: int, time: float) -> void:
	if alive(h, fid):
		h.st.foes[fid].slow = maxf(h.st.foes[fid].slow, time)


## Off its feet for a moment. The big ones lose balance instead
static func trip(h: Foes, fid: int, time: float) -> void:
	if not alive(h, fid):
		return
	var f: Dictionary = h.st.foes[fid]
	if big(f):
		if f.act != "stagger" and f.act != "roar":
			h._unbalance(fid, f, h._mind(fid, f), Attacks.FOES[f.kind], 30.0)
	else:
		h.stagger(fid, time * (0.6 if int(f.get("elite", 0)) == 1 else 1.0))


## Forks from one place to several creatures
static func fork(h: Foes, from: Vector2, fids: Array) -> void:
	var pts := [from]
	for fid: int in fids:
		if h.st.foes.has(fid):
			pts.append(place(h, fid))
	if pts.size() > 1:
		h.emit({"kind": "chain", "pts": pts})


# ---- hooks in Foes.damage ----

## Before a creature is hurt. Returns what is left of n, or -1 when it is kept for later (the Clockwork watch)
static func before(h: Foes, fid: int, f: Dictionary, n: float, cid: int, how: String, more: Dictionary) -> float:
	if cid <= 0 or more.has("plain"):
		return n
	var by := String(more.get("item", ""))
	if is_gun(by) and magic(by) and not f.act in ["stagger", "held"] and not Arsenal.earned(h, cid, f):
		n *= T.far_off                    # the second hand alone, and it never runs dry: a boss feels it whole once you fight it up close
	if f.has("own") and not f.own.is_empty():
		if on(f, "wrench") > 0.0:
			n *= 1.0 + T.armour
		if on(f, "vials") > 0.0:
			n *= 1.0 + T.acid
		if on(f, "ball") > 0.0 and how == "gun":
			n *= T.ball_crit
			loose(f, "ball")
			tell(h, cid, "ball", "crit", Vector2(f.x, f.y), {"fid": fid})
		if on(f, "watch") > 0.0 and how != "bleed" and how != "burn":
			f.own.watch += n
			tell(h, cid, "watch", "kept", Vector2(f.x, f.y), {"fid": fid, "n": n})
			return -1.0
	for z: Dictionary in h.st.zones:      # the Lawyer's flag
		if z.kind == "own" and z.id == "spear" and h.firm(int(z.cid)) == h.firm(cid):
			var p: Dictionary = h.st.fighters.get(cid, {})
			if not p.is_empty() and Vector2(p.x, p.y).distance_to(Vector2(z.x, z.y)) <= float(z.r):
				return n * (1.0 + T.flag)
	return n


## After it was hurt by n
static func after(h: Foes, fid: int, f: Dictionary, n: float, cid: int, more: Dictionary) -> void:
	if cid <= 0 or n <= 0.0 or more.has("plain"):
		return
	for z: Dictionary in h.st.zones.duplicate():      # a Binding contract: what one of them feels, the other feels too
		if z.kind == "own" and z.id == "contract" and fid in z.fids:
			for o: int in z.fids:
				if o != fid and alive(h, o):
					h.damage(o, n * T.tie_part, cid, 2.0, "spell", {"plain": true, "item": "contract"})
	if f.hp <= 0.0 and more.get("item", "") == "magnum" and more.has("gold") and f.get("cid", 0) == 0:
		var c: Dictionary = h.st.get("companies", {}).get(h.firm(cid), {})
		if c.has("cash"):
			c.cash += T.coins
		tell(h, cid, "magnum", "coins", Vector2(f.x, f.y), {"n": T.coins})


## A creature hurt a player: the Scales remember it
static func owed(h: Foes, pid: int, fid: int, n: float) -> void:
	if Gear.GUNS.has("scales") and h.owned(pid, "gun", "") == "scales":
		var owe: Dictionary = h.mv.own.owe.get_or_add(pid, {})
		owe[fid] = minf(80.0, float(owe.get(fid, 0.0)) + clampf(n, 0.0, 60.0))


# ---- light attacks ----

## A swing of theirs landed on fid for n. third: the last of a combo. at: where they stand
static func struck(h: Foes, pid: int, id: String, fid: int, n: float, third: bool, heavy: bool, at: Vector2) -> void:
	if heavy or not alive(h, fid):
		return
	var there := place(h, fid)
	var f: Dictionary = h.st.foes[fid]
	match id:
		"edge":
			if h._now_and_then("rift%d.%d" % [pid, fid], 0.3):
				zone(h, pid, id, "rift", there, 1.4, T.rift_wait, worth(h, pid, id), {"dir": (there - at).angle()})
		"bar":
			slow(h, fid, 1.0)
		"hammer":
			if Attacks.FOES[f.kind].has("shield"):
				f.open = maxf(f.get("open", 0.0), 1.5)
		"cable":
			if at.distance_to(there) - Attacks.radius_of(f) > 2.6:
				hit(h, pid, id, fid, n * 0.35, 4.0, Vector2.INF, {"light": true})
				tell(h, pid, id, "crack", there)
		"drip":
			h.shove(fid, (there - at).normalized() * 0.7, pid)
		"bonesaw":
			var deep := on(f, id)
			if deep >= 1.0 and deep < 90.0:
				hit(h, pid, id, fid, n * T.deep * deep, 0.0, Vector2.INF, {"light": true})
			if deep < 90.0:
				cling(h, fid, id, T.deep_time, 1.0, T.deep_most)
		"crutch":
			if third:
				trip(h, fid, 0.7)
				tell(h, pid, id, "trip", there)
		"paddles":
			slow(h, fid, 0.6)
			tell(h, pid, id, "jolt", there)
		"cane":
			if third:
				Six.freeze(h, fid, pid)
		"mace":
			if h._now_and_then("crystal%d" % pid, 0.6):
				zone(h, pid, id, "crystal", there + Vector2.from_angle(h.rng.randf() * TAU) * 0.9, 1.2, T.crystal_left, 1.0)
		"scythe":
			slow(h, fid, 0.8)


## A swing left the hand, hit or not (SWUNG)
static func _swung(h: Foes, pid: int, id: String, at: Vector2, dir: float, n: int) -> void:
	var w := worth(h, pid, id)
	var ahead := Vector2.from_angle(dir)
	match id:
		"bayonet":
			shot(h, pid, id, "round", at + ahead * 1.6, dir, of(id).dmg * 0.35 * w, 3.0, 30.0, 6.0, {"how": "gun", "light": true})
			tell(h, pid, id, "round", at + ahead * 1.6, {"dir": dir})
		"wrench":
			for z: Dictionary in h.st.zones:
				if z.kind == "turret" and h.firm(int(z.cid)) == h.firm(pid) and Vector2(z.x, z.y).distance_to(at) < 3.0:
					z.left = minf(14.0, z.left + 2.0)
					z.life = maxf(z.life, z.left)
					tell(h, pid, id, "mend", Vector2(z.x, z.y))
		"pipe":
			_bat(h, pid, id, at, dir, 2.8, 1.3)
		"fan":
			shot(h, pid, id, "wind", at + ahead * 1.0, dir, of(id).dmg * 0.4 * w, 2.0, 14.0, 5.0, {"how": "spell", "pierce": 99, "light": true})


## Shots of creatures ahead are knocked back. Returns how many
static func _bat(h: Foes, pid: int, id: String, at: Vector2, dir: float, r: float, half: float) -> int:
	var out := 0
	for s: Dictionary in h.st.shots:
		var p := Vector2(s.x, s.y)
		if s.cid == 0 and p.distance_to(at) <= r and (half >= PI or absf(angle_difference(dir, (p - at).angle())) <= half):
			Arsenal.reflect(h, s, pid, p, s.dir + PI)
			tell(h, pid, id, "back", p)
			out += 1
	return out


## One bullet of an ordinary gun is about to leave: what is special about it. i: which of the pull. m: the host's count for this gun
static func shot_info(h: Foes, pid: int, id: String, m: Dictionary, info: Dictionary, i: int) -> void:
	info.own = [id, "light"]
	match id:
		"pistol":
			if i == 0:
				m.own_n = int(m.get("own_n", 0)) + 1
			if int(m.own_n) % 4 == 0:
				info.dmg *= T.fourth
				info.fourth = true
		"returner":
			info.pierce = 99
			info.home = true
		"launcher":
			info.bounces = 1


## Where a pull of the trigger comes from: the Portal cannon shoots out of its far gate
static func muzzle(h: Foes, pid: int, id: String, at: Vector2, dir: float) -> Array:
	if id == "cannon":
		var gates := zones_of(h, pid, id, "gate")
		if not gates.is_empty():
			var far := Vector2(gates[0].x, gates[0].y)
			var who := nearest(h, far, 12.0)
			tell(h, pid, id, "through", at, {"to": far})
			return [far, (place(h, who) - far).angle() if who != 0 else dir]
	return [at, dir]


## One of our shots met a creature, after its damage n. True: the shot is used up, whatever it could pierce
static func shot_hit(h: Foes, s: Dictionary, info: Dictionary, fid: int, n: float) -> bool:
	var id: String = info.own[0]
	var what: String = info.own[1]
	var pid: int = s.cid
	var w := worth(h, pid, id)
	var at := Vector2(s.x, s.y)
	var there := place(h, fid)
	var live := alive(h, fid)
	_fed(h, pid, id)
	match id + "/" + what:
		"cards/light":
			cling(h, fid, id, 12.0, 1.0, T.cards_most)
		"writ/light":
			if live:
				cling(h, fid, id, 5.0)
				Spells.hold(h, fid, 1.0)
				tell(h, pid, id, "pin", there, {"fid": fid})
		"contract/light":
			var other := nearest(h, there, T.tie_far, [fid])
			if live and other != 0:
				zone(h, pid, id, "tie", there, 0.5, T.tie_left, w, {"fids": [fid, other]})
				tell(h, pid, id, "tie", there, {"to": place(h, other)})
		"ledger/light":
			if live:
				if on(h.st.foes[fid], id) <= 0.0:
					h._mind(fid, h.st.foes[fid])["debt"] = h.t
				cling(h, fid, id, T.debt_time, 1.0, 9.0)
		"skull/light":
			h.ignite(fid, 9.0, pid)
		"flamer/light":
			_patch(h, pid, there)
		"flamer/ball":
			h.ignite(fid, 16.0, pid)
		"rivet/light":
			cling(h, fid, id, 14.0, 1.0, T.rivets_most)
		"spiker/light":
			if live and not big(h.st.foes[fid]):
				var far := there + Vector2.from_angle(s.dir) * 3.0
				var end := reach(h, there, far)
				h.shove(fid, end - there, pid)
				if end.distance_to(far) > 0.5 and alive(h, fid):
					Spells.hold(h, fid, 1.6)
					hit(h, pid, id, fid, info.dmg * 0.4, 20.0)
					tell(h, pid, id, "nail", end, {"fid": fid})
		"dart/light":
			cling(h, fid, id, T.poison_time, 1.0, 8.0)
		"flushot/light":
			cling(h, fid, id, T.sick_time)
		"needle/light":
			if live:
				h.st.foes[fid].bleed = minf(60.0, h.st.foes[fid].get("bleed", 0.0) + 10.0)
				h._mind(fid, h.st.foes[fid]).bleed_by = pid
			_mend_one(h, pid, pid, minf(9.0, n * 0.12))
		"shard/light":
			cling(h, fid, id, 9.0, 1.0, T.splinters_most)
			slow(h, fid, 0.5)
		"sprayer/light":
			slow(h, fid, 1.0)
		"glaive/saw", "grinder/disc":
			h.st.foes[fid].bleed = minf(60.0, h.st.foes[fid].get("bleed", 0.0) + 5.0)
			h._mind(fid, h.st.foes[fid]).bleed_by = pid
		"fan/wind":
			slow(h, fid, 0.4)
		"wrecker/loose":
			if live:
				h.launch(fid, Vector2.from_angle(s.dir) * BLOWN, pid, at, true)
	return false


static func _patch(h: Foes, pid: int, at: Vector2) -> void:
	if h._now_and_then("patch%d" % pid, 0.3):
		var old := zones_of(h, pid, "flamer", "patch")
		if old.size() >= 8:
			h.st.zones.erase(old[0])
		zone(h, pid, "flamer", "patch", at, 1.3, T.patch_left, worth(h, pid, "flamer"))


## Every step of a shot that is ours
static func shot_step(h: Foes, s: Dictionary, info: Dictionary, dt: float) -> void:
	var at := Vector2(s.x, s.y)
	if info.get("coming", false):
		var p: Dictionary = h.st.fighters.get(int(s.cid), {})
		if p.is_empty() or Vector2(p.x, p.y).distance_to(at) < 0.9:
			s.left = 0.0
			info.coming = false
			info.home = false
			info.erase("blast")
		else:
			s.dir = (Vector2(p.x, p.y) - at).angle()
	if info.own[1] == "ball" and info.own[0] == "flamer":
		for z: Dictionary in zones_of(h, int(s.cid), "flamer", "patch"):
			if Vector2(z.x, z.y).distance_to(at) < 1.8 and z.left > 0.05:
				z.left = 0.0
				Arsenal.boom(h, Vector2(z.x, z.y), 2.2, 26.0 * worth(h, s.cid, "flamer"), 14.0, s.cid, "blast")
	if info.has("again"):                 # it may bite the same one again after a moment
		info.again -= dt
		if info.again <= 0.0:
			info.again = 0.45
			info.hit.clear()


## A shot is spent. wall: something solid stopped it. met: a creature did. True: it goes on after all
static func shot_over(h: Foes, s: Dictionary, info: Dictionary, wall: bool, met: bool) -> bool:
	var id: String = info.own[0]
	var pid: int = s.cid
	var at := Vector2(s.x, s.y)
	if info.get("home", false):           # it turns round and hits everybody once more
		info.home = false
		info.coming = true
		info.hit = {}
		s.left = 2.5
		s.dir += PI
		tell(h, pid, id, "turn", at)
		return true
	if info.get("coming", false) and wall:
		return s.left > 0.0               # on its way back nothing stops it
	if int(info.get("bounces", 0)) > 0 and not met:
		info.bounces -= 1
		tell(h, pid, id, "bounce", at)
		if wall:
			var back := at - Vector2.from_angle(s.dir) * 0.6
			var sideways: bool = h.solid_at(back + Vector2(cos(s.dir), 0.0) * 0.9) != 0
			s.dir = PI - s.dir if sideways else -s.dir
			s.x = back.x
			s.y = back.y
		if id == "launcher":
			s.left = 0.22
		return s.left > 0.0
	match id + "/" + String(info.own[1]):
		"icicle/light":
			zone(h, pid, id, "wall", at, 1.6, T.wall_left, 1.0, {"dir": s.dir})
	return false


## A magic item in the gun slot is fired, or a magic item or a saw in the melee slot is used
static func _light(h: Foes, pid: int, id: String, me: Dictionary, at: Vector2, dir: float, to: Vector2) -> void:
	var w := worth(h, pid, id)
	var d: Dictionary = of(id)
	var n: float = d.dmg * w
	var ahead := Vector2.from_angle(dir)
	match id:
		"scales":
			var fid := meant(h, at, to, T.scales_far)
			if fid != 0:
				var owe: Dictionary = h.mv.own.owe.get(pid, {})
				var debt := minf(T.scales_most, float(owe.get(fid, 0.0)) * T.scales_part)
				owe.erase(fid)
				tell(h, pid, id, "weigh", place(h, fid), {"fid": fid, "n": debt})
				cling(h, fid, id, T.scales_time)
				hit(h, pid, id, fid, n + debt * w, d.posture, at)
			else:
				stone(h, pid, id, at, to, T.scales_far, n)
		"contract":
			shot(h, pid, id, "light", at + ahead * 0.6, dir, n, d.posture, d.speed, d.range)
		"magnet":
			var from := at + Vector2.from_angle(dir + (0.9 if h.rng.randf() < 0.5 else -0.9)) * 1.2
			shot(h, pid, id, "light", from, (to - from).angle() if to.distance_to(at) > 2.0 else dir, n, d.posture, d.speed, d.range, {"blast": 1.2})
		"watch":
			var fid := meant(h, at, to, 10.0)
			if fid != 0:
				hit(h, pid, id, fid, n, d.posture, at)
				if alive(h, fid) and on(h.st.foes[fid], id) <= 0.0 and h._now_and_then("watch%d" % fid, 5.0):
					Spells.hold(h, fid, T.stash)
					cling(h, fid, id, T.stash, 0.001, 1e6)
					tell(h, pid, id, "stop", place(h, fid), {"fid": fid})
			else:
				stone(h, pid, id, at, to, 10.0, n)
		"ball":
			var fid := meant(h, at, to, 12.0)
			if fid != 0:
				hit(h, pid, id, fid, n, d.posture, at)
				cling(h, fid, id, T.ball_time)
				tell(h, pid, id, "mark", place(h, fid), {"fid": fid})
			else:
				stone(h, pid, id, at, to, 12.0, n)
		"ledger":
			for i in 3:
				shot(h, pid, id, "light", at + ahead * 0.5, dir + (i - 1) * 0.22, n * 0.6, d.posture * 0.5, 17.0, 8.0, {"pierce": 2})
		"case":
			var fid := meant(h, at, to, 7.0)
			if fid != 0:
				tell(h, pid, id, "grab", place(h, fid), {"fid": fid})
				hit(h, pid, id, fid, n, d.posture, at)
				slow(h, fid, 0.8)
				drag(h, pid, fid, at, maxf(1.6, place(h, fid).distance_to(at) - 1.5) if alive(h, fid) else 1.6)
			else:
				stone(h, pid, id, at, to, 7.0, n)
		"skull":
			var lock := meant(h, at, to, 13.0)
			shot(h, pid, id, "light", at + ahead * 0.6, dir, n, d.posture, 11.0, 14.0, {"after": lock})
		"vials":
			var spot := at + (to - at).limit_length(9.0)
			var c: Dictionary = h.mv.own.n
			c[pid] = (int(c.get(pid, -1)) + 1) % 3
			var kind := ["acid", "ice", "fire"][c[pid]] as String
			tell(h, pid, id, kind, spot, {"from": at})
			for fid: int in area(h, pid, id, spot, 1.9, n, d.posture):
				_vial(h, pid, fid, kind)
		"heart":
			var beat := fposmod(h.t, T.beat)
			var good: bool = minf(beat, T.beat - beat) <= T.beat_in
			tell(h, pid, id, "beat" if good else "pulse", at, {"r": 4.0})
			area(h, pid, id, at, 4.0, n * (2.0 if good else 1.0), d.posture)
			if good:
				Six.mend(h, pid, at, 1.0, 5.0)
		"globe":
			var on_: Array = zones_of(h, pid, id, "storm")
			if on_.is_empty():
				zone(h, pid, id, "storm", at, 3.2, T.globe_left, w)
			else:
				on_[0].left = T.globe_left
			area(h, pid, id, at, 3.2, n * 0.5, d.posture)
		"stormorb":
			var orb: Array = zones_of(h, pid, id, "orb")
			var spot := reach(h, at, at + (to - at).limit_length(4.0))
			if orb.is_empty():
				orb = [zone(h, pid, id, "orb", spot, 0.6, T.orb_left, w, {"tick": T.orb_every})]
			orb[0].left = T.orb_left
			orb[0].x = spot.x
			orb[0].y = spot.y
			_orb_zap(h, orb[0], n)
		"ripper":
			for fid: int in area(h, pid, id, at, d.reach, n * 0.42, d.posture * 0.4, {"light": true, "how": "melee"}, dir, 0.7):
				if alive(h, fid):
					h.st.foes[fid].bleed = minf(80.0, h.st.foes[fid].get("bleed", 0.0) + 1.5)
					h._mind(fid, h.st.foes[fid]).bleed_by = pid
		"grinder":
			for fid: int in area(h, pid, id, at, d.reach + 0.6, n * 0.34, d.posture * 0.4, {"light": true, "how": "melee"}, dir, 0.6):
				h.ignite(fid, 1.6, pid)


static func _vial(h: Foes, pid: int, fid: int, kind: String) -> void:
	if not alive(h, fid):
		return
	match kind:
		"acid":
			cling(h, fid, "vials", T.acid_time)
		"ice":
			slow(h, fid, 2.0)
		"fire":
			h.ignite(fid, 12.0, pid)


static func _orb_zap(h: Foes, z: Dictionary, n: float) -> void:
	var at := Vector2(z.x, z.y)
	var fid := nearest(h, at, 7.0)
	if fid != 0:
		fork(h, at, [fid])
		tell(h, z.cid, "stormorb", "zap", at, {"to": place(h, fid), "fid": fid})
		hit(h, z.cid, "stormorb", fid, n, 5.0)
		return
	var near: Array = h._nests_near(at, 2.5)
	if not near.is_empty():
		h._hurt_nest(near[0], n, z.cid, "spell")


static func _mend_one(h: Foes, by: int, who: int, n: float) -> void:
	if n > 0.0:
		h.emit({"kind": "move", "what": "mend", "cid": by, "at": Vector2(h.st.fighters[who].x, h.st.fighters[who].y), "for": [who], "n": n})


# ---- heavy attacks ----

## What a fighter sends. At most one of each kind in the time the move takes, so a cheater gains nothing
static func use(h: Foes, pid: int, me: Dictionary, at: Vector2, e: Dictionary) -> void:
	var id := _word(e, "id")
	var what := _word(e, "what")
	if me.get("down", false) or not (id == h.owned(pid, "gun", me.get("gun", "")) if is_gun(id) else id == h.owned(pid, "weapon", me.get("weapon", ""))):
		return
	var dir := h.Moves._number(e, "dir", float(me.get("dir", 0.0)))
	var there := timing(id, what)
	at = h.near_me(at, e, 3.0 + float(there.get("warp", 9.0 if id == "stormorb" and what == "heavy" else 0.0)))      # these say where they left from
	var to: Vector2 = e.to if e.get("to") is Vector2 and e.to.is_finite() else at + Vector2.from_angle(dir) * 5.0
	to = at + (to - at).limit_length(14.0)
	var used: Dictionary = h.mv.own.used.get_or_add(pid, {})
	var key := id + "/" + what
	if what == "swing":
		if id in SWUNG and h.t - float(used.get(key, -9.0)) > 0.16:
			used[key] = h.t
			_swung(h, pid, id, at, dir, h.Moves._whole(e, "n"))
		return
	var step := _word(e, "step")       # "" the attack itself, "tick" a bite while the key is held, "let" the key was let go, "land" the leap ended
	var d := timing(id, what)
	if d.is_empty():
		return
	if step != "":
		var run: Dictionary = used.get("run", {})
		if run.get("key", "") != key or h.t - float(run.t) > float(d.get("hold", 0.0)) + d.end + 2.0:
			return
		if step == "tick":
			if not d.has("tick") or h.t - float(run.tick) < float(d.tick) * 0.6 or (what == "heavy" and d.has("tick_cost") and not _take(h, pid, id, int(d.tick_cost))):
				return
			run.tick = h.t
		elif run.has(step) or not d.has(step):
			return
		else:
			run[step] = true
		if what == "light":
			_feeds(h, pid)
			_light(h, pid, id, me, at, dir, to)
		else:
			_heavy(h, pid, id, me, at, dir, to, int(run.lvl), step, clampf(h.Moves._number(e, "held", 0.0), 0.0, h.t - float(run.t) + 0.3))
		return
	var again: float = maxf(d.end * 0.75, float(d.get("cd", 0.0)) - 0.4)
	if h.t - float(used.get(key, -99.0)) < again:
		return
	var free := magic(id) and free_use(h, pid, id, e)
	if is_gun(id) and not free and not _take(h, pid, id, int(d.cost)):
		return
	used[key] = h.t
	var lvl := 0
	if what == "heavy":
		lvl = clampi(h.Moves._whole(e, "lvl"), 0, h.power_of(pid))
		h.add_power(pid, -9.0)
	used["run"] = {"key": key, "t": h.t, "tick": -9.0, "lvl": lvl}
	tell(h, pid, id, what, at, {"dir": dir, "to": to, "lvl": lvl})
	if what == "light":
		if not d.has("hold"):
			h.add_power(pid, Fighter.POWER_GAIN)
			_feeds(h, pid)
			_light(h, pid, id, me, at, dir, to)
	else:
		_feeds(h, pid)
		_heavy(h, pid, id, me, at, dir, to, lvl, "", 0.0)


## A light attack is on its way: the first creature it hurts puts a bullet in the gun
static func _feeds(h: Foes, pid: int) -> void:
	h.mv.own.n["feed%d" % pid] = -int(h.t * 1000.0) - 1


## 5.10: what the second hand hits loads the gun, once for each attack
static func _fed(h: Foes, pid: int, id: String) -> void:
	var due: Dictionary = h.mv.own.n
	if due.has("feed%d" % pid) and not is_gun(id):
		Arsenal.feed_blow(h, pid, id, due["feed%d" % pid])
		due.erase("feed%d" % pid)


## A guest may send anything
static func _word(e: Dictionary, key: String) -> String:
	var v: Variant = e.get(key, "")
	return String(v) if v is String or v is StringName else ""


## The forge's Free cast: counts this use, and says whether it is the one that costs nothing. The fighter counts the same way (Fighter._count_use);
## one use too early is let through, since the two can miss one of each other's
static func free_use(h: Foes, pid: int, id: String, e: Dictionary) -> bool:
	var every := int(Gear.Forge.num(h.company(pid), id, "free"))
	if every <= 0:
		return false
	var n: Dictionary = h.mv.own.n
	var key := "free%d/%s" % [pid, id]
	n[key] = int(n.get(key, 0)) + 1
	if not e.get("free", false) or n[key] < every - 1:
		return false
	n[key] = 0
	return true


## Bullets for something in the gun slot. False: it is empty
static func _take(h: Foes, pid: int, id: String, n: int) -> bool:
	var m := Arsenal.magazine(h, pid, id)
	if int(m.n) <= 0:
		return false
	m.took = mini(int(m.n), n)
	m.n = maxi(0, int(m.n) - n)
	return true


static func _heavy(h: Foes, pid: int, id: String, me: Dictionary, at: Vector2, dir: float, to: Vector2, lvl: int, step: String, held: float) -> void:
	var d: Dictionary = of(id)
	var t: Dictionary = HEAVY[id]
	var w := worth(h, pid, id) * float(POWER[lvl])
	var n: float = d.dmg * int(d.get("shots", 1)) * w      # one whole pull, or one plain blow
	var ahead := Vector2.from_angle(dir)
	var more := {"lvl": lvl}
	if step == "" and (t.has("land") or t.has("hold")):
		return                            # these come when you land, or bite by bite
	match id:
		# ---- the Lawyer
		"sabre":
			line(h, pid, id, at, reach(h, at, at + ahead * (t.dash + 1.2)), 1.2, n * 2.0, 34.0, more)
		"spear":
			clear(h, pid, id, "flag")
			zone(h, pid, id, "flag", at + ahead * 1.2, T.flag_r, T.flag_left, 1.0)
			area(h, pid, id, at + ahead * 1.2, 2.2, n * 1.5, 34.0, more)
		"edge":
			var end := reach(h, at, at + ahead * T.tear_len)
			line(h, pid, id, at, end, 1.0, n * 1.1, 26.0, more)
			zone(h, pid, id, "tear", (at + end) * 0.5, at.distance_to(end) * 0.5, T.tear_left, w, {"dir": dir})
		"glaive":
			shot(h, pid, id, "saw", at + ahead * 0.8, dir, n * 1.05, 14.0, 15.0, 8.0, {"home": true, "pierce": 99, "lvl": lvl, "rad": 0.7})
		"scales":
			for fid: int in h.near(at, 14.0):
				if on(h.st.foes[fid], id) > 0.0:
					loose(h.st.foes[fid], id)
					hit(h, pid, id, fid, n * 1.4, 0.0, Vector2.INF, more)
					trip(h, fid, 2.2)
					tell(h, pid, id, "knees", place(h, fid), {"fid": fid})
		"contract":
			var tied := {}
			for z: Dictionary in zones_of(h, pid, id, "tie"):
				for fid: int in z.fids:
					if alive(h, fid):
						tied[fid] = true
				h.st.zones.erase(z)
			var mid := Vector2.ZERO
			for fid: int in tied:
				mid += place(h, fid) / tied.size()
			for fid: int in tied:
				hit(h, pid, id, fid, n * 2.0, 30.0, Vector2.INF, more)
				drag(h, pid, fid, mid, 0.4)
			if not tied.is_empty():
				tell(h, pid, id, "yank", mid)
		"returner":
			clear(h, pid, id, "circle")
			zone(h, pid, id, "circle", reach(h, at, at + (to - at).limit_length(9.0)), 1.9, T.circle_left, w)
		"cards":
			for fid: int in h.near(at, 16.0):
				var cards := on(h.st.foes[fid], id)
				if cards > 0.0:
					var from := place(h, fid)
					loose(h.st.foes[fid], id)
					tell(h, pid, id, "back", from, {"to": at, "n": cards})
					hit(h, pid, id, fid, cards * T.card * w, 4.0 * cards, Vector2.INF, more)
					for o: int in line(h, pid, id, from, at, 0.5, T.card * w * 1.5, 6.0, {"plain": true}):
						slow(h, o, 0.3)
		"writ":
			var some := false
			for fid: int in h.near(at, 26.0):
				if on(h.st.foes[fid], id) > 0.0:
					some = true
					loose(h.st.foes[fid], id)
					h.st.foes[fid].erase("halt")
					hit(h, pid, id, fid, n * 1.1, 20.0, Vector2.INF, more)
					drag(h, pid, fid, at, 1.8)
					tell(h, pid, id, "rip", place(h, fid) if h.st.foes.has(fid) else at, {"to": at})
			if not some:
				shot(h, pid, id, "light", at + ahead * 0.6, dir, n * 1.2, d.posture, d.speed, d.range, {"lvl": lvl})
		"gavel":
			var spot := reach(h, at, at + (to - at).limit_length(d.range))
			for i in 3:
				later(h, 0.05 + i * 0.4, func() -> void:
					tell(h, pid, id, "knock", spot, {"r": 1.6 + i * 0.8, "n": i})
					area(h, pid, id, spot, 1.6 + i * 0.8, n * 0.65, 26.0, more))
		# ---- the Banker
		"pistol":
			var rounds := maxi(1, int(Arsenal.magazine(h, pid, id).get("took", 1)))
			for i in rounds:
				later(h, i * 0.03, func() -> void:
					var from := _where(h, pid, at)
					shot(h, pid, id, "hip", from + ahead * 0.6, dir + h.rng.randf_range(-0.16, 0.16), d.dmg * w * 1.05, d.posture, d.speed, d.range, {"lvl": lvl, "pin": h.kit(pid).pin}))
		"ticker":
			shot(h, pid, id, "stream", at + ahead * 0.6, dir + h.rng.randf_range(-0.05, 0.05), n * 1.25, d.posture, d.speed, d.range + 3.0, {"lvl": lvl, "pin": h.kit(pid).pin, "pierce": 1})
		"shotgun":
			for fid: int in area(h, pid, id, at, 5.5, n * 1.7, 40.0, more, dir, 0.45):
				if h.kit(pid).pin:
					h.brand(fid, "pin", pid)
				h.launch(fid, ahead * BLOWN, pid, at, true)
		"magnum":
			shot(h, pid, id, "gold", at + ahead * 0.6, dir, n * 2.7, 50.0, d.speed, d.range + 4.0, {"lvl": lvl, "pin": h.kit(pid).pin, "pierce": 1, "gold": true})
		"ball":
			for fid: int in h.near(at, T.ball_r):
				slow(h, fid, 2.2)
				hit(h, pid, id, fid, n * 0.8, 10.0, Vector2.INF, more)
		"ledger":
			for fid: int in h.near(at, 16.0):
				var debts := on(h.st.foes[fid], id)
				if debts > 0.0:
					var old := clampf(h.t - float(h._mind(fid, h.st.foes[fid]).get("debt", h.t)), 0.0, T.debt_old)
					loose(h.st.foes[fid], id)
					tell(h, pid, id, "burst", place(h, fid), {"n": debts})
					area(h, pid, id, place(h, fid), 1.5, debts * (T.debt + T.debt_more * old * 0.5) * w * 0.7, 10.0, more)
		"daggers":
			line(h, pid, id, at, to, 0.9, n * 2.0, 24.0, more)
		"bayonet":
			var end := reach(h, at, at + ahead * (t.dash + 1.0))
			var on_point := 0
			for fid: int in line(h, pid, id, at, end, 1.0, n * 2.0, 34.0, more):
				if on_point == 0 and alive(h, fid) and not big(h.st.foes[fid]):
					on_point = fid
			if on_point != 0:
				h.shove(on_point, end - place(h, on_point), pid)
				Spells.hold(h, on_point, 0.6)
		"knuckles":
			for fid: int in area(h, pid, id, at, 2.4, n * 2.3, 46.0, more, dir, 0.9):
				h.launch(fid, ahead * 2.0, pid, at, true)
				trip(h, fid, 1.3)
		"bar":
			var spot := reach(h, at, at + (to - at).limit_length(8.0))
			zone(h, pid, id, "drop", spot, 2.4, 0.6, w)
		# ---- the Liquidator
		"launcher":
			var lying := zones_of(h, pid, id, "parcel")
			if lying.is_empty():
				var spot := reach(h, at, at + (to - at).limit_length(d.range))
				zone(h, pid, id, "parcel", spot, 2.6, T.parcel_left, w, {"stick": nearest(h, spot, 1.6)})
			else:
				for z: Dictionary in lying:
					z.left = 0.0
				var m := Arsenal.magazine(h, pid, id)
				m.n = int(m.n) + int(m.get("took", 0))      # setting it off costs nothing
		"flamer":
			shot(h, pid, id, "ball", at + ahead * 0.8, dir, 60.0 * w, 26.0, 12.0, 11.0, {"blast": 2.4, "lvl": lvl})
		"cluster":
			for i in 6:
				var spot := at + Vector2.from_angle(dir + TAU * i / 6.0) * 3.2
				later(h, 0.7 + i * 0.07, func() -> void:
					tell(h, pid, id, "land", spot)
					Arsenal.boom(h, spot, 1.8, d.dmg * w * 2.0, 18.0, pid, "blast"))
		"cannon":
			clear(h, pid, id, "gate")
			clear(h, pid, id, "foot")
			zone(h, pid, id, "foot", at, 0.9, T.gate_left, 1.0)
			zone(h, pid, id, "gate", reach(h, at, at + (to - at).limit_length(12.0)), 0.9, T.gate_left, 1.0)
		"case":
			var room := int(T.swallow)
			for fid: int in h.near(at, 5.0):
				var f: Dictionary = h.st.foes[fid]
				var way := place(h, fid) - at
				if room > 0 and int(f.get("elite", 0)) == 0 and not big(f) and float(f.max) <= T.small and absf(angle_difference(dir, way.angle())) < 0.9:
					room -= 1
					tell(h, pid, id, "swallow", place(h, fid), {"fid": fid, "to": at})
					hit(h, pid, id, fid, float(f.hp) + 1.0, 0.0, Vector2.INF, {"plain": true})
			for fid: int in area(h, pid, id, at, 5.0, n * 1.6, 24.0, more, dir, 0.8):
				drag(h, pid, fid, at, 1.8)
		"skull":
			var lit := h.near(at, 11.0).filter(func(o: int) -> bool: return float(h.st.foes[o].get("burn", 0.0)) > 0.0)
			for fid: int in lit:
				if alive(h, fid):
					h.st.foes[fid].burn = 0.0
					Arsenal.boom(h, place(h, fid), 2.4, 46.0 * w, 26.0, pid, "blast")
			area(h, pid, id, at, 3.0, n * 0.8, 20.0, more)
		"pipe":
			_bat(h, pid, id, at, dir, 3.2, 1.6)
			for fid: int in area(h, pid, id, at, 2.7, n * 2.4, 36.0, more, dir, 0.9):
				h.launch(fid, ahead * (BLOWN + 3.0), pid, at, true)
		"hammer":
			tell(h, pid, id, "crater", at, {"r": 3.0})
			for fid: int in area(h, pid, id, at, 3.0, n * 1.9, 70.0, more):
				slow(h, fid, 1.2)
		"ripper":
			var end := reach(h, at, at + ahead * (t.dash + 1.2))
			for i in 4:
				later(h, i * 0.16, func() -> void:
					for fid: int in line(h, pid, id, at.lerp(end, i / 4.0), at.lerp(end, (i + 1.4) / 4.0), 1.2, n * 0.7, 12.0, more):
						if alive(h, fid):
							h.st.foes[fid].bleed = minf(80.0, h.st.foes[fid].get("bleed", 0.0) + 5.0)
							h._mind(fid, h.st.foes[fid]).bleed_by = pid)
		"wrecker":
			if step == "tick":
				area(h, pid, id, at, 3.6, n * 0.6, 14.0, more)
			else:
				shot(h, pid, id, "loose", at + ahead * 1.0, dir, n * (1.4 + 0.5 * minf(held, 2.8)), 50.0, 16.0, 8.0, {"lvl": lvl, "pierce": 3, "home": true})
		# ---- the Engineer
		"wrench":
			var fid := _ahead(h, at, dir, 2.9, 0.8)
			if fid != 0:
				hit(h, pid, id, fid, n * 0.8, 20.0, at, more)
				if alive(h, fid):
					h.st.foes[fid].open = maxf(h.st.foes[fid].get("open", 0.0), 2.0)
					Spells.hold(h, fid, 0.7)
					cling(h, fid, id, T.armour_time)
					tell(h, pid, id, "clamp", place(h, fid), {"fid": fid})
					later(h, 0.4, func() -> void: hit(h, pid, id, fid, n * 1.1, 22.0, Vector2.INF, more))
		"breaker":
			var end := reach(h, at, at + ahead * 9.0)
			tell(h, pid, id, "split", at, {"to": end})
			for fid: int in line(h, pid, id, at, end, 1.1, n * 1.7, 44.0, more):
				trip(h, fid, 1.4)
		"grinder":
			shot(h, pid, id, "disc", at + ahead * 0.8, dir, n * 1.0, 10.0, 13.0, 30.0, {"lvl": lvl, "pierce": 99, "bounces": 6, "again": 0.45})
		"cable":
			var fid := meant(h, at, to, 6.5)
			if fid != 0:
				var spot := place(h, fid)
				tell(h, pid, id, "wrap", spot, {"fid": fid})
				Spells.hold(h, fid, 1.2)
				var all := area(h, pid, id, spot, 3.2, n * 1.6, 24.0, more)
				fork(h, spot, all.filter(func(o: int) -> bool: return o != fid))
				for o: int in all:
					h.brand(o, "short", pid)
		"magnet":
			clear(h, pid, id, "poles")
			zone(h, pid, id, "poles", at, 3.2, T.poles, w)
			_bat(h, pid, id, at, dir, 3.6, PI)
		"watch":
			area(h, pid, id, at, 2.6, n, 20.0, more)
		"rivet":
			for fid: int in h.near(at, 16.0):
				var rivets := on(h.st.foes[fid], id)
				if rivets > 0.0:
					loose(h.st.foes[fid], id)
					var spot := place(h, fid)
					tell(h, pid, id, "current", spot, {"fid": fid, "n": rivets})
					fork(h, at, [fid])
					hit(h, pid, id, fid, rivets * T.rivet * w, 4.0 * rivets, Vector2.INF, more)
					for o: int in h.near(spot, 2.5):
						if o != fid:
							hit(h, pid, id, o, rivets * T.rivet * 0.4 * w, 4.0, Vector2.INF, {"plain": true})
		"arc":
			clear(h, pid, id, "fence")
			var end := reach(h, at, at + (to - at).limit_length(8.0))
			zone(h, pid, id, "fence", (at + end) * 0.5, at.distance_to(end) * 0.5, T.fence_left, w, {"dir": (end - at).angle()})
		"spiker":
			clear(h, pid, id, "row")
			var end := reach(h, at + ahead, at + ahead * 7.0)
			zone(h, pid, id, "row", (at + ahead + end) * 0.5, (at + ahead).distance_to(end) * 0.5, T.spikes_left, w, {"dir": dir})
			line(h, pid, id, at + ahead, end, 0.8, n * 1.2, 34.0, more)
		"tube":
			clear(h, pid, id, "post")
			zone(h, pid, id, "post", at + ahead * 0.9, 0.7, T.tube_every * 5.0 + 0.3, w, {"tick": 0.5})
		# ---- the Medic
		"dart":
			for fid: int in h.near(at, 14.0):
				var much := on(h.st.foes[fid], id)
				if much > 0.0:
					loose(h.st.foes[fid], id)
					tell(h, pid, id, "overdose", place(h, fid), {"fid": fid, "n": much})
					hit(h, pid, id, fid, much * T.poison * T.poison_time * w, 5.0 * much, Vector2.INF, more)
		"flushot":
			var sick := h.near(at, 14.0).filter(func(o: int) -> bool: return on(h.st.foes[o], id) > 0.0)
			for fid: int in sick:
				if alive(h, fid):
					loose(h.st.foes[fid], id)
					var spot := place(h, fid)
					tell(h, pid, id, "sneeze", spot, {"fid": fid, "r": 3.4})
					for o: int in area(h, pid, id, spot, 3.4, n * 0.55, 16.0, more):
						if o != fid:
							cling(h, o, id, T.sick_time)
			if sick.is_empty():
				area(h, pid, id, at, 4.0, n, 18.0, more, dir, 0.5)
		"sprayer":
			clear(h, pid, id, "cloud")
			zone(h, pid, id, "cloud", reach(h, at, at + (to - at).limit_length(8.0)), 3.4, T.sleep_left, w)
		"needle":
			var end := reach(h, at, at + ahead * 16.0)
			var all := line(h, pid, id, at, end, 0.7, n * 1.0, 24.0, more).filter(func(o: int) -> bool: return alive(h, o))
			var mid := Vector2.ZERO
			for fid: int in all:
				mid += place(h, fid) / all.size()
			tell(h, pid, id, "thread", at, {"to": end})
			for fid: int in all:
				drag(h, pid, fid, mid, 0.3)
		"vials":
			var spot := at + (to - at).limit_length(9.0)
			tell(h, pid, id, "bang", spot, {"from": at, "r": 3.4})
			for fid: int in area(h, pid, id, spot, 3.4, n * 2.0, 40.0, more):
				for kind: String in ["acid", "ice", "fire"]:
					_vial(h, pid, fid, kind)
		"heart":
			var near_ := Six.mates(h, pid, at, 12.0)
			clear(h, pid, id, "link")
			zone(h, pid, id, "link", at, 0.6, T.link_left, 1.0, {"to": near_[0][1] if not near_.is_empty() else pid})
		"drip":
			clear(h, pid, id, "stand")
			zone(h, pid, id, "stand", at + ahead * 0.8, T.drip_r, T.drip_left, 1.0 + Arsenal.stat(h, pid, "heal"))
			area(h, pid, id, at + ahead * 0.8, 2.0, n * 1.6, 30.0, more)
		"bonesaw":
			var fid := _ahead(h, at, dir, 2.6, 0.8)
			if fid != 0:
				hit(h, pid, id, fid, n * 2.6, 26.0, at, more)
				if alive(h, fid):
					loose(h.st.foes[fid], id)
					cling(h, fid, id, T.limb_time, 99.0, 99.0)
					h.st.foes[fid].bleed = minf(90.0, h.st.foes[fid].get("bleed", 0.0) + 24.0)
					h._mind(fid, h.st.foes[fid]).bleed_by = pid
					tell(h, pid, id, "limb", place(h, fid), {"fid": fid})
		"crutch":
			for fid: int in area(h, pid, id, at, 2.4, n * 2.1, 36.0, more):
				h.launch(fid, (place(h, fid) - at).normalized() * 4.0 if alive(h, fid) else Vector2.ZERO, pid, at, true)
		"paddles":
			tell(h, pid, id, "clear", at + ahead, {"r": 3.0})
			for fid: int in area(h, pid, id, at + ahead, 3.0, n * 1.9, 70.0, more):
				slow(h, fid, 1.2)
			if h.t - float(h.mv.own.used[pid].get("up", -99.0)) > T.up_cd:
				for o: int in h.st.fighters:
					var p: Dictionary = h.st.fighters[o]
					if o != pid and p.get("down", false) and h.firm(o) == h.firm(pid) and Vector2(p.x, p.y).distance_to(at) <= T.up_r:
						h.mv.own.used[pid]["up"] = h.t
						tell(h, pid, id, "up", Vector2(p.x, p.y), {"up": o})
						break
		# ---- the Mage
		"wand":
			clear(h, pid, id, "rune")
			zone(h, pid, id, "rune", at + ahead * 1.2, 0.7, T.rune_left, w, {"tick": 0.3, "dir": dir, "lvl": lvl})
		"shard":
			for fid: int in h.near(at, 14.0):
				var many := on(h.st.foes[fid], id)
				if many > 0.0:
					loose(h.st.foes[fid], id)
					var spot := place(h, fid)
					tell(h, pid, id, "break", spot, {"fid": fid, "n": many})
					hit(h, pid, id, fid, many * T.splinter * w, 5.0 * many, Vector2.INF, more)
					for o: int in h.near(spot, 1.8):
						if o != fid:
							hit(h, pid, id, o, many * T.splinter * 0.4 * w, 4.0, Vector2.INF, {"plain": true})
		"storm":
			for i in 5:
				var spot := at + ahead * (2.4 + i * 2.2)
				later(h, 0.05 + i * 0.16, func() -> void:
					tell(h, pid, id, "bolt", spot, {"r": 1.6})
					area(h, pid, id, spot, 1.6, n * 1.1, 22.0, more))
		"icicle":
			var grown := clampf(held / 1.5, 0.0, 1.0)
			shot(h, pid, id, "huge", at + ahead * 0.8, dir, n * lerpf(1.1, 2.6, grown), lerpf(30.0, 70.0, grown), 17.0, 15.0, {"lvl": lvl, "blast": lerpf(2.0, 3.6, grown), "size": grown})
		"globe":
			var fid := meant(h, at, to, 9.0)
			if fid != 0:
				hit(h, pid, id, fid, n * 1.2, 16.0, at, more)
				Spells.hold(h, fid, T.trap)
				if alive(h, fid) and big(h.st.foes[fid]):
					slow(h, fid, 2.5)
				tell(h, pid, id, "trap", place(h, fid) if h.st.foes.has(fid) else to, {"fid": fid})
		"stormorb":
			for spot: Vector2 in [at, to]:
				tell(h, pid, id, "thunder", spot, {"r": 2.8})
				area(h, pid, id, spot, 2.8, n * 1.5, 30.0, more)
			var orb: Array = zones_of(h, pid, id, "orb")
			if not orb.is_empty():
				orb[0].x = at.x
				orb[0].y = at.y
		"cane":
			tell(h, pid, id, "ring", at, {"r": 3.4})
			for fid: int in area(h, pid, id, at, 3.4, n * 1.6, 30.0, more):
				Six.freeze(h, fid, pid)
		"fan":
			for i in range(h.st.shots.size() - 1, -1, -1):
				var s: Dictionary = h.st.shots[i]
				if s.cid == 0 and Vector2(s.x, s.y).distance_to(at) < 7.0 and absf(angle_difference(dir, (Vector2(s.x, s.y) - at).angle())) < 0.8:
					h.shot_info.erase(s.id)
					h.st.shots.remove_at(i)
			for fid: int in area(h, pid, id, at, 6.5, n * 2.0, 26.0, more, dir, 0.6):
				h.launch(fid, ahead * BLOWN, pid, at, true)
		"mace":
			area(h, pid, id, at + ahead * 1.6, 2.4, n * 2.2, 70.0, more)      # "heavy" shatters what is frozen
			tell(h, pid, id, "smash", at + ahead * 1.6, {"r": 2.4})
		"scythe":
			var end := reach(h, at, at + ahead * (t.dash + 1.0))
			for fid: int in line(h, pid, id, at, end, 1.7, n * 1.9, 30.0, more):
				slow(h, fid, 1.5)
			zone(h, pid, id, "trail", (at + end) * 0.5, at.distance_to(end) * 0.5, T.trail_left, w, {"dir": dir})


static func _where(h: Foes, pid: int, fallback: Vector2) -> Vector2:
	var p: Dictionary = h.st.fighters.get(pid, {})
	return Vector2(p.x, p.y) if not p.is_empty() else fallback


## The one right in front
static func _ahead(h: Foes, at: Vector2, dir: float, r: float, half: float) -> int:
	var best := 0
	var close := INF
	for fid: int in h.near(at, r):
		var to := place(h, fid) - at
		if to.length() < close and (absf(angle_difference(dir, to.angle())) <= half + atan2(Attacks.radius_of(h.st.foes[fid]), to.length())):
			close = to.length()
			best = fid
	return best


# ---- what goes on by itself ----

static func step(h: Foes, dt: float) -> void:
	var q: Array = h.mv.own.queue
	for i in range(q.size() - 1, -1, -1):
		if h.t >= float(q[i][0]):
			var go: Callable = q[i][1]
			q.remove_at(i)
			go.call()
	for fid: int in h.st.foes.keys():
		var f: Dictionary = h.st.foes.get(fid, {})
		if not f.has("own") or f.act == "dead":
			continue
		var until: Dictionary = h._mind(fid, f).get_or_add("own", {})
		if f.own.has("dart"):             # the poison works on
			var a := h._mind(fid, f)
			a["poison"] = float(a.get("poison", 0.0)) + dt
			if a.poison >= 0.5:
				a.poison = 0.0
				h.damage(fid, T.poison * 0.5 * float(f.own.dart) * (T.poison_boss if big(f) else 1.0), int(a.get("hit_by", 0)), 0.0, "bleed", {"plain": true, "item": "dart"})
				if not alive(h, fid):
					continue
		for id: String in f.own.keys():
			if h.t >= float(until.get(id, 0.0)):
				var n: float = f.own[id]
				f.own.erase(id)
				until.erase(id)
				if id == "watch" and n > 0.01:      # time goes on: all of it lands at once
					var by := int(h._mind(fid, f).get("hit_by", 0))
					tell(h, by, id, "lands", Vector2(f.x, f.y), {"fid": fid, "n": n})
					h.damage(fid, n * T.stash_more, by, minf(60.0, n * 0.5), "spell", {"plain": true, "item": id})
					break
		if f.own.is_empty():
			f.erase("own")


static func _due(z: Dictionary, dt: float, every: float) -> bool:
	z.tick -= dt
	if z.tick > 0.0:
		return false
	z.tick += every
	return true


static func step_zone(h: Foes, z: Dictionary, dt: float) -> void:
	var at := Vector2(z.x, z.y)
	var pid := int(z.cid)
	var id := String(z.id)
	var w: float = z.power
	var d: Dictionary = of(id)
	var p: Dictionary = h.st.fighters.get(pid, {})
	var side := Vector2.from_angle(z.dir) * float(z.r)      # half of a line that lies along dir
	match id + "/" + String(z.what):
		"edge/rift":
			if z.left <= 0.0:
				tell(h, pid, id, "cut", at, {"dir": z.dir})
				area(h, pid, id, at, z.r, d.dmg * T.rift * w, 6.0, {"plain": true, "how": "melee"})
		"edge/tear":
			var bite := _due(z, dt, 0.4)
			for fid: int in h.near(at, z.r + 2.5):
				var here := place(h, fid)
				var on_line := Geometry2D.get_closest_point_to_segment(here, at - side, at + side)
				if here.distance_to(on_line) < 3.0:
					h.pull(fid, on_line, dt)
			if bite:
				line(h, pid, id, at - side, at + side, 0.8, d.dmg * 0.25 * w, 4.0, {"plain": true, "how": "melee"})
		"contract/tie":
			if not z.fids.any(func(o: int) -> bool: return alive(h, o)) or z.fids.filter(func(o: int) -> bool: return alive(h, o)).size() < 2:
				z.left = 0.0
			else:
				var one := place(h, z.fids[0])
				z.x = one.x
				z.y = one.y
		"returner/circle":
			if _due(z, dt, 0.22):
				area(h, pid, id, at, z.r, d.dmg * 0.8 * w, 4.0, {"how": "gun"})
		"bar/drop":
			if z.left <= 0.0:
				tell(h, pid, id, "land", at, {"r": z.r})
				area(h, pid, id, at, z.r, d.dmg * 2.5 * w, 80.0, {"how": "heavy"})
		"launcher/parcel":
			if int(z.stick) != 0 and alive(h, int(z.stick)):
				var on_ := place(h, int(z.stick))
				z.x = on_.x
				z.y = on_.y
			if z.left <= 0.0:
				tell(h, pid, id, "burst", Vector2(z.x, z.y), {"r": z.r})
				Arsenal.boom(h, Vector2(z.x, z.y), z.r, d.dmg * 5.0 * w, 46.0, pid, "blast")
		"flamer/patch":
			if _due(z, dt, 0.5):
				for fid: int in h.near(at, z.r):
					h.ignite(fid, 3.0 * w, pid)
		"magnet/poles":
			if p.is_empty():
				return
			z.x = p.x
			z.y = p.y
			_bat(h, pid, id, Vector2(p.x, p.y), 0.0, z.r, PI)
		"arc/fence":
			if _due(z, dt, 0.4):
				for fid: int in line(h, pid, id, at - side, at + side, 0.6, 13.0 * w, 6.0, {"how": "gun"}):
					slow(h, fid, 0.6)
		"spiker/row":
			if _due(z, dt, 0.5):
				for fid: int in line(h, pid, id, at - side, at + side, 0.8, 9.0 * w, 5.0, {"how": "gun"}):
					slow(h, fid, 0.8)
		"tube/post":
			if _due(z, dt, T.tube_every):
				var fid := nearest(h, at, 13.0)
				if fid == 0:
					z.tick = 0.2
				else:
					lob(h, pid, id, at, place(h, fid), d.dmg * 0.6 * w, 2.0)
		"sprayer/cloud":
			if _due(z, dt, 0.4):
				for fid: int in area(h, pid, id, at, z.r, 3.0 * w, 1.0, {"plain": true, "how": "gun"}):
					slow(h, fid, 1.0)
					if alive(h, fid) and not big(h.st.foes[fid]) and int(h.st.foes[fid].get("elite", 0)) == 0 and Attacks.FOES[h.st.foes[fid].kind].flinch:
						h.st.foes[fid]["halt"] = maxf(float(h.st.foes[fid].get("halt", 0.0)), 0.7)
		"heart/link":
			if p.is_empty() or p.get("down", false):
				z.left = 0.0
				return
			z.x = p.x
			z.y = p.y
			if _due(z, dt, 0.5):
				var mate := int(z.to)
				var o: Dictionary = h.st.fighters.get(mate, {})
				if mate == pid or o.is_empty() or o.get("down", false):
					_mend_one(h, pid, pid, 1.6)
				else:
					var low := pid if float(p.hp) / maxf(1.0, p.max) < float(o.hp) / maxf(1.0, o.max) else mate
					var gap := absf(float(p.hp) / maxf(1.0, p.max) - float(o.hp) / maxf(1.0, o.max))
					if gap > 0.06:
						_mend_one(h, pid, low, 5.0)
						h.emit({"kind": "move", "what": "give", "cid": pid, "at": at, "for": [mate if low == pid else pid], "n": 3.0})
					else:
						_mend_one(h, pid, pid, 1.0)
						_mend_one(h, pid, mate, 1.0)
		"drip/stand":
			if _due(z, dt, 0.5):
				for o: int in h.st.fighters:
					var m: Dictionary = h.st.fighters[o]
					if h.firm(o) == h.firm(pid) and not m.get("down", false) and Vector2(m.x, m.y).distance_to(at) <= z.r + Fighter.RADIUS:
						_mend_one(h, pid, o, T.drip * w * 0.5 * 2.0)
		"wand/rune":
			if _due(z, dt, T.rune_every):
				var fid := nearest(h, at, 11.0)
				if fid == 0:
					z.tick = 0.15
				else:
					shot(h, pid, id, "spark", at, (place(h, fid) - at).angle(), d.dmg * 0.65 * w, 3.0, d.speed, 12.0, {"after": fid, "lvl": int(z.get("lvl", 0))})
		"icicle/wall":
			var across := side.orthogonal()
			for i in range(h.st.shots.size() - 1, -1, -1):
				var s: Dictionary = h.st.shots[i]
				if s.cid != 0:
					continue
				var now := Vector2(s.x, s.y)
				var next: Vector2 = now + Vector2.from_angle(s.dir) * float(s.get("spd", Attacks.SHOTS[s.kind].spd)) * dt * 1.5
				if Geometry2D.segment_intersects_segment(now, next, at - across, at + across) != null:
					tell(h, pid, id, "stopped", now)
					h.shot_info.erase(s.id)
					h.st.shots.remove_at(i)
			for fid: int in h.near(at, z.r):
				if Geometry2D.get_closest_point_to_segment(place(h, fid), at - across, at + across).distance_to(place(h, fid)) < 0.4 + Attacks.radius_of(h.st.foes[fid]):
					slow(h, fid, 0.6)
		"globe/storm":
			if p.is_empty() or p.get("down", false):
				z.left = 0.0
				return
			z.x = p.x
			z.y = p.y
			if _due(z, dt, 0.4):
				for fid: int in area(h, pid, id, Vector2(p.x, p.y), z.r, d.dmg * 0.22 * w, 2.0):
					slow(h, fid, 0.5)
		"stormorb/orb":
			if _due(z, dt, T.orb_every):
				_orb_zap(h, z, d.dmg * 0.5 * w)
		"mace/crystal":
			if not p.is_empty() and Vector2(p.x, p.y).distance_to(at) <= z.r:
				z.left = 0.0
				h.emit({"kind": "move", "what": "mana", "cid": pid, "at": at, "for": [pid], "n": T.crystal})
		"scythe/trail":
			if _due(z, dt, 0.4):
				for fid: int in line(h, pid, id, at - side, at + side, 1.0, 6.0 * w, 2.0, {"plain": true, "how": "spell"}):
					slow(h, fid, 0.8)


## High over everything, down on a spot half a second later
static func lob(h: Foes, pid: int, id: String, from: Vector2, spot: Vector2, n: float, r: float) -> void:
	tell(h, pid, id, "lob", from, {"to": spot, "t": 0.6})
	later(h, 0.6, func() -> void:
		tell(h, pid, id, "land", spot, {"r": r})
		Arsenal.boom(h, spot, r, n, 26.0, pid, "blast"))
