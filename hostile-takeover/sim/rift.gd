class_name SimRift
extends RefCounted
## The Rift: one shared trip into the place behind the portal. state.rift is what everybody sees, hid.rift the plan of the current depth.
## {"seed","depth","phase":"fight"|"boss"|"choose","left","party":[pid],"bag":{pid:{good:n}},"items":{pid:[item]},"t0","ends" (choose only),"chests":[{"x","y","open"}]}
## The party, the bags and who fell are kept by player; the fee, the haul, experience and the depth reached are their company's.

const FEE := 250
const REACH := 12.0                    # contract says 9 m; the rest is a guest's late position
const FIRST := [1, 2, 3, 4]            # a company of that chapter may start this deep, if it has been there before
const DEEP_FREE := 3                   # chapter 1 goes no deeper
const CHOOSE := 90.0                   # after this everybody still thinking goes home with what they have
const ESSENCE := 70.0                  # what a unit is worth once a plant has worked on it: sets how much a depth drops
const VOIDGLASS := 330.0
const POOL := {"crawler": 1, "spitter": 2, "stalker": 3, "brute": 4, "needler": 5, "bulwark": 6}      # from which depth
const BOSS_KINDS := ["brute", "stalker", "bulwark"]


static func gate() -> Vector2:
	return (Vector2(Defs.PORTAL_CLAIM) + Vector2.ONE * 0.5) * Defs.CLAIM * Defs.CELL + Vector2(0, -13)


static func inside(state: Dictionary, pid: int) -> bool:
	return pid in state.get("rift", {}).get("party", [])


## Is nobody of this company at home, because all of its people at the table are down there or in the town?
static func away(state: Dictionary, cid: int) -> bool:
	var party: Array = state.get("rift", {}).get("party", [])
	var crew := Sim.crew(state, cid)
	return not crew.is_empty() and crew.all(func(pid: int) -> bool: return pid in party or SimTown.inside(state, pid))


static func fee(state: Dictionary, cid: int) -> int:
	var c: Dictionary = state.companies[cid]
	return 0 if int(c.get("rift_trips", 0)) == 0 else FEE * SimStory.chapter(state, cid)


## The depth a fresh Rift opens at for this company: two above its best, as far as its chapter allows.
static func start_depth(state: Dictionary, cid: int) -> int:
	return clampi(int(state.companies[cid].get("depth", 0)) - 1, 1, FIRST[SimStory.chapter(state, cid) - 1])


## "" = this player may walk in now, the place aside. Works on a guest's state.
static func can_enter(state: Dictionary, pid: int) -> String:
	var cid := Sim.firm(state, pid)
	if not state.companies.has(cid):
		return "No such company"
	if inside(state, pid):
		return "You are already inside"
	if state.get("boss", 0) != 0:
		return "Not while %s stands in the way" % SimAnger.BOSSES.get(state.get("boss_kind", "warden"), "The Warden").replace("The", "the")
	if SimSiege.on(state):
		return "Not during a siege"
	var r: Dictionary = state.get("rift", {})
	if not r.is_empty() and int(r.depth) > DEEP_FREE and SimStory.chapter(state, cid) < 2 and not Sim.together(state):      # a shared company has no chapters: no cap
		return "They are too deep for a startup. That takes chapter 2"
	return Checks.afford(state, cid, fee(state, cid))


## What clearing one depth is worth to each member, in dollars once the plants are done with it.
static func value(depth: int) -> float:
	return 140.0 + 640.0 * pow(1.5, mini(depth, 8) - 1) * pow(1.15, maxi(0, depth - 8))


static func loot(depth: int) -> Dictionary:
	var v := value(depth)
	if depth < 2:
		return {"essence": roundi(v / ESSENCE)}
	var glass := maxi(1, roundi(v * minf(0.7, 0.42 + depth * 0.04) / VOIDGLASS))
	var out := {"essence": maxi(3, roundi((v - glass * VOIDGLASS) / ESSENCE)), "voidglass": glass}
	if depth % 3 == 0:
		out["heartstone"] = 1 + int(depth >= 9)
	return out


static func waves(sim: Sim, depth: int, people: int) -> Array:
	var out := []
	var crowd := pow(people, 0.8)
	for w in 3 if depth % 3 != 0 else 2:
		var power := (4.0 + 2.1 * (depth - 1) + w) * crowd
		var foes := {}
		var n := 0
		while power >= 1.0 and n < 11 + 3 * people:
			var can := []
			for kind: String in POOL:
				if POOL[kind] <= depth and SimAnger.POWER[kind] <= power and (kind in ["crawler", "stalker"] or foes.get(kind, 0) < 1 + depth / 3):
					can.append(kind)
			if depth > 4 and can.size() > 2:
				can.erase("crawler")
			var kind: String = can[int(sim.rnd(0, can.size() - 0.001))]
			power -= SimAnger.POWER[kind]
			foes[kind] = foes.get(kind, 0) + 1
			n += 1
		out.append(foes)
	return out


static func _what(args: Dictionary) -> String:
	for key in ["do", "what", "act"]:
		if Sim.word(args, key) != "":
			return Sim.word(args, key)
	for key in ["enter", "deeper", "leave"]:
		if args.has(key):
			return key
	return ""


static func command(sim: Sim, pid: int, args: Dictionary) -> String:
	match _what(args):
		"enter":
			return _enter(sim, pid)
		"deeper":
			return _deeper(sim, pid)
		"leave":
			return _leave(sim, pid)
	return "Enter, deeper or leave?"


static func _enter(sim: Sim, pid: int) -> String:
	var s := sim.state
	if sim.hid.get("practice", false) or not sim.need_foes():
		return "The portal doesn't open"
	var no := can_enter(s, pid)
	if no != "":
		return no
	var cid := Sim.firm(s, pid)
	var at := sim.where(pid)
	if at == Vector2.INF or at.distance_to(gate()) > REACH:
		return "Walk up to the portal first"
	if sim.is_down(pid):
		return "Not lying down"
	var c: Dictionary = s.companies[cid]
	var cost := fee(s, cid)
	if cost > 0:
		sim.pay(cid, -cost, "Into the Rift", false)
	c.rift_trips += 1
	if s.rift.is_empty():
		s.rift = {"seed": int(sim.rnd(1, 1e6)), "depth": start_depth(s, cid), "phase": "fight", "left": 0, "party": [], "bag": {}, "items": {}, "t0": s.t, "chests": []}
		s.rift.party.append(pid)
		sim.emit_event({"kind": "rift", "what": "open", "cid": cid, "pid": pid, "at": gate()})
		sim.news("%s has stepped into the Rift" % _name(sim, pid))
		_begin(sim)
	else:
		s.rift.party.append(pid)
		sim.news("%s follows into the Rift" % _name(sim, pid))
	s.rift.bag[pid] = {}
	s.rift.items[pid] = []
	sim.hid.rift.gone[pid] = 0.0
	_warp(sim, pid, World.rift_door() + Vector2.from_angle(pid * 0.8) * (1.6 if s.rift.party.size() > 1 else 0.0))
	if c.rift_trips == 1:
		SimMail.on(sim, cid, "rift_first")
	return ""


## Who the news says went in: the company where each has one boss, the player where they share it.
static func _name(sim: Sim, pid: int) -> String:
	return sim.state.players[pid].name if Sim.together(sim.state) else sim.state.companies[Sim.firm(sim.state, pid)].name


static func _warp(sim: Sim, pid: int, at: Vector2) -> void:
	sim.emit_event({"kind": "warp", "cid": Sim.firm(sim.state, pid), "pid": pid, "at": at})
	var f = sim.state.fighters.get(pid)
	if f is Dictionary and f.has("x"):         # until the owner's machine reports from there
		f.x = at.x
		f.y = at.y


## Plans the current depth.
static func _begin(sim: Sim) -> void:
	var r: Dictionary = sim.state.rift
	sim.world.follow(sim.state)
	var list := waves(sim, r.depth, r.party.size())
	var n := 0
	for w: Dictionary in list:
		for k: String in w:
			n += w[k]
	r.phase = "fight"
	r.chests = []
	r.erase("ends")
	r.left = n + (1 if r.depth % 3 == 0 else 0)
	_sweep(sim)
	sim.hid.rift = {"waves": list, "at": sim.state.t + 4.0, "fids": [], "since": sim.state.t, "boss": r.depth % 3 == 0, "gone": sim.hid.get("rift", {}).get("gone", {}), "big": 0}


static func _sweep(sim: Sim) -> void:
	for fid: int in sim.state.foes.keys():
		if World.in_rift(Vector2(sim.state.foes[fid].x, sim.state.foes[fid].y)) and not World.in_town(Vector2(sim.state.foes[fid].x, sim.state.foes[fid].y)):
			sim.state.foes.erase(fid)
	sim.state.shots = sim.state.shots.filter(func(x: Dictionary) -> bool: return not World.in_rift(Vector2(x.x, x.y)) or World.in_town(Vector2(x.x, x.y)))
	sim.state.zones = sim.state.zones.filter(func(x: Dictionary) -> bool: return not World.in_rift(Vector2(x.x, x.y)) or World.in_town(Vector2(x.x, x.y)))


static func _deeper(sim: Sim, pid: int) -> String:
	var r: Dictionary = sim.state.rift
	var cid := Sim.firm(sim.state, pid)
	if not inside(sim.state, pid):
		return "You aren't in the Rift"
	if r.phase != "choose":
		return "Finish this depth first"
	if r.depth >= DEEP_FREE and SimStory.chapter(sim.state, cid) < 2 and not Sim.together(sim.state):
		return "Deeper than %d opens in chapter 2" % DEEP_FREE
	r.depth += 1
	_begin(sim)
	for i in r.party.size():
		_warp(sim, r.party[i], World.rift_door() + Vector2.from_angle(i * 2.1) * (1.6 if i > 0 else 0.0))
	sim.emit_event({"kind": "rift", "what": "deeper", "cid": cid, "pid": pid, "at": World.rift_door()})
	return ""


static func _leave(sim: Sim, pid: int) -> String:
	if not inside(sim.state, pid):
		return "You aren't in the Rift"
	if sim.state.rift.phase != "choose":
		return "There is no way back until this depth is clear"
	_home(sim, pid, 1.0)
	_warp(sim, pid, gate() + Vector2(0, 4))
	return ""


## Takes one member out with this share of the bag.
static func _home(sim: Sim, pid: int, share: float) -> void:
	var r: Dictionary = sim.state.rift
	var cid := Sim.firm(sim.state, pid)
	var got := {}
	var worth := 0.0
	for g: String in r.bag.get(pid, {}):
		var n := roundi(int(r.bag[pid][g]) * share)
		if n > 0:
			got[g] = n
			sim.add_stock(cid, g, n)       # what you carried out is never turned away at the storage door
			worth += n * Defs.GOODS[g].base
	var list: Array = r.items.get(pid, [])
	var keep := list.slice(0, roundi(list.size() * share))
	for it: Dictionary in keep:
		SimItems.give(sim, cid, it)
	if share >= 1.0:
		SimMail.on(sim, cid, "rift_home", {"n": Defs.fmt(worth), "depth": r.depth})
	sim.emit_event({"kind": "rift", "what": "home", "cid": cid, "pid": pid, "at": gate(), "goods": got, "items": keep, "share": share})
	r.party.erase(pid)
	r.bag.erase(pid)
	r.items.erase(pid)
	sim.hid.rift.gone.erase(pid)
	if r.party.is_empty():
		close(sim)


static func close(sim: Sim) -> void:
	_sweep(sim)
	sim.state.rift = {}
	sim.hid.rift = {}
	sim.emit_event({"kind": "rift", "what": "closed", "cid": 0, "at": gate()})


## Somebody fell in the Rift.
static func died(sim: Sim, pid: int) -> void:
	var who := _name(sim, pid)
	_home(sim, pid, 1.0 / 3.0)
	sim.news("%s was carried out of the Rift with a third of the haul" % who)
	SimMail.on(sim, Sim.firm(sim.state, pid), "rift_death")


## A game loaded in the middle of a trip: everybody is home, with everything.
static func rescue(sim: Sim) -> void:
	if sim.state.rift.is_empty():
		return
	for pid: int in sim.state.rift.party.duplicate():
		if sim.state.companies.has(Sim.firm(sim.state, pid)) and not sim.state.rift.is_empty():
			_home(sim, pid, 1.0)
	if not sim.state.rift.is_empty():
		close(sim)


# ---------------------------------------------------------------- twice a second

static func step(sim: Sim, dt: float) -> void:
	var r: Dictionary = sim.state.rift
	if r.is_empty():
		return
	var h: Dictionary = sim.hid.rift
	var t: float = sim.state.t
	for cid: int in r.party.duplicate():           # someone whose machine is gone doesn't hold up the rest
		h.gone[cid] = 0.0 if sim.state.fighters.has(cid) else h.gone.get(cid, 0.0) + dt
		if h.gone[cid] > 12.0:
			_home(sim, cid, 1.0 / 3.0)
	if sim.state.rift.is_empty():
		return
	if r.phase == "choose":
		_chests(sim, r)
		if t >= r.ends:
			for cid: int in r.party.duplicate():
				_leave(sim, cid)
		return
	h.fids = h.fids.filter(func(fid: int) -> bool: return sim.state.foes.has(fid) and sim.state.foes[fid].act != "dead")
	var to_come := 0
	for w: Dictionary in h.waves:
		for k: String in w:
			to_come += w[k]
	r.left = to_come + h.fids.size() + (1 if h.boss else 0)
	if h.fids.is_empty():
		if h.waves.is_empty() and not h.boss:
			_clear(sim)
		elif t >= h.at:
			_wave(sim)
	else:
		h.at = t + 3.0                             # a breath between waves
		_hunt(sim, h, t)


static func _people(sim: Sim) -> Array:
	var out := []
	for cid: int in sim.state.rift.party:
		var at := sim.where(cid)
		if at != Vector2.INF and World.in_rift(at):
			out.append(at)
	return out


static func _wave(sim: Sim) -> void:
	var r: Dictionary = sim.state.rift
	var h: Dictionary = sim.hid.rift
	var who := _people(sim)
	var tough: float = 1.0 + 0.1 * (r.depth - 1)
	var boss: bool = h.waves.is_empty()
	var foes: Dictionary = {BOSS_KINDS[(r.depth / 3 - 1) % BOSS_KINDS.size()]: 1} if boss else h.waves.pop_front()
	h.since = sim.state.t
	var middle := Vector2.ZERO
	for kind: String in foes:
		for i: int in foes[kind]:
			var by: Vector2 = who[int(sim.rnd(0, who.size() - 0.001))] if not who.is_empty() else World.rift_door()
			var at := _spot(sim, by, 13.0 if boss else sim.rnd(9.0, 14.0))
			var fid: int = sim.foes.spawn(kind, at, 0)
			if fid == 0:
				fid = sim.foes.spawn("crawler", at, 0)
			var f: Dictionary = sim.state.foes[fid]
			f.max *= tough
			f.hp = f.max
			f.home = by
			if boss:
				SimItems.elite(sim, fid, 2)
				h.big = fid
			elif r.depth >= 4 and i == 0 and sim.rnd() < 0.06 * r.depth:
				SimItems.elite(sim, fid, 1)
			for cid: int in r.party:           # they know you are here
				f.get_or_add("dealt", {}).get_or_add(cid, 0.0)
			h.fids.append(fid)
			middle = at
	if boss:
		h.boss = false
		r.phase = "boss"
	sim.emit_event({"kind": "rift", "what": "wave", "cid": 0, "at": middle})


## Open ground about that far from someone.
static func _spot(sim: Sim, by: Vector2, far: float) -> Vector2:
	var turn := sim.rnd(0, TAU)
	var inner := Rect2(Vector2(Defs.RIFT.position) * Defs.CELL, Vector2(Defs.RIFT.size) * Defs.CELL).grow(-3.0)
	for ring in 4:
		for i in 12:
			var p := by + Vector2.from_angle(turn + i * TAU / 12.0) * maxf(4.0, far - ring * 3.0)
			var c := Vector2i((p / Defs.CELL).floor())
			if inner.has_point(p) and not sim.world.blocked(c.x, c.y):
				return p
	return World.rift_door()


## They don't lose track of you: their home is wherever somebody stands, and one that got stuck comes round another way.
static func _hunt(sim: Sim, h: Dictionary, t: float) -> void:
	var who := _people(sim)
	if who.is_empty():
		return
	for fid: int in h.fids:
		var f: Dictionary = sim.state.foes[fid]
		var at := Vector2(f.x, f.y)
		var best: Vector2 = who[0]
		for p: Vector2 in who:
			if p.distance_to(at) < best.distance_to(at):
				best = p
		f.home = best
		if (best.distance_to(at) > 20.0 or t - h.since > 80.0) and f.act == "idle" and best.distance_to(at) > 11.0:
			var to := _spot(sim, best, 10.0)
			f.x = to.x
			f.y = to.y
	if t - h.since > 80.0:
		h.since = t - 60.0


static func _clear(sim: Sim) -> void:
	var r: Dictionary = sim.state.rift
	r.phase = "choose"
	r.left = 0
	r.ends = sim.state.t + CHOOSE
	var mid := (Vector2(Defs.RIFT.position) + Vector2(Defs.RIFT.size) * 0.5) * Defs.CELL
	r.chests = [{"x": mid.x, "y": mid.y, "open": false}]
	var goods := loot(r.depth)
	var firms := []
	for pid: int in r.party:
		var cid := Sim.firm(sim.state, pid)
		var c: Dictionary = sim.state.companies[cid]
		_bag(r, pid, goods)
		if cid not in firms:               # a company learns from a depth once, however many it sent
			firms.append(cid)
			c.depth = maxi(c.depth, r.depth)
			c.jobs += 1
			SimGrowth.add_xp(sim, cid, 26.0 + 11.0 * r.depth, "Rift, depth %d" % r.depth)
		var items := []
		if r.depth % 3 == 0:
			items.append(SimItems.roll(sim, r.depth, 1))
			r.items[pid].append_array(items)
		sim.emit_event({"kind": "rift", "what": "loot", "cid": cid, "pid": pid, "at": mid, "goods": goods.duplicate(), "items": items.duplicate(true)})
	sim.emit_event({"kind": "rift", "what": "clear", "cid": 0, "at": mid})
	if r.depth % 3 == 0:
		Sim.Box.deep(sim, r, mid)


static func _bag(r: Dictionary, cid: int, goods: Dictionary) -> void:
	for g: String in goods:
		r.bag[cid][g] = int(r.bag[cid].get(g, 0)) + goods[g]


## The first to walk up to a chest opens it for everybody.
static func _chests(sim: Sim, r: Dictionary) -> void:
	for ch: Dictionary in r.chests:
		var at := Vector2(ch.x, ch.y)
		if ch.open or not _people(sim).any(func(p: Vector2) -> bool: return p.distance_to(at) < 2.6):
			continue
		ch.open = true
		for cid: int in r.party:
			var goods := {"essence": 1 + r.depth}
			var items := []
			if sim.rnd() < 0.3:
				items.append(SimItems.roll(sim, r.depth))
			_bag(r, cid, goods)
			r.items[cid].append_array(items)
			sim.emit_event({"kind": "rift", "what": "loot", "cid": Sim.firm(sim.state, cid), "pid": cid, "at": at, "goods": goods, "items": items.duplicate(true)})
