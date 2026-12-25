class_name SimNests
extends RefCounted
## The wild things of the bigger world: creature nests, hidden crates, and how much of the map each player has seen.
## state.nests {id: {"x","y","hp","max","tier" 1..3,"left": guards it can still send,"again": time it grows back, 0 while it lives,
##   "dead": guards that were killed and stay dead, "dead_t": when the last of them fell, "grown": times it grew back, "stale": its guards came back by the clock}}. hp 0 = destroyed.
## A guard carries "nest": id in state.foes, and "xp": the share of its experience it is still worth.
## state.caches {id: {"x","y","kind" "cash"|"goods"|"item","open"}}. state.seen {cid: PackedByteArray}, one byte per claim, players only.
## hid.nests {id: {"fids","dealt","send","alone"}}

const HEALTH := [700.0, 1150.0, 1800.0]
const GUARDS := [["crawler", "crawler", "stalker", "crawler"], ["crawler", "needler", "stalker", "crawler", "brute"], ["stalker", "brute", "needler", "stalker", "bulwark", "spitter"]]
const AT_ONCE := [2, 3, 3]            # guards on their feet at the same time
const PAY := [900, 1700, 3000]
const XP := [40, 75, 120]             # was 70, 130, 230
const REGROWN := 0.25                 # of the experience: a nest that grew back, and its guards. The money and goods stay whole
const GUARD_BACK := 600.0             # seconds a killed guard stays dead while its nest lives. Walking off and back brings none of them out again
const GOODS := [{"crystal": 6, "coal": 15}, {"crystal": 14, "steel": 10}, {"crystal": 25, "essence": 6}]
const FIND := [0.25, 0.5, 1.0]        # chance of a weapon in it
const WAKES := 16.0                   # metres at which it notices a fighter
const RESTS := 42.0                   # and at which it forgets about them again
const SIZE := 1.3                     # metres, for hitting it
const BACK := 600.0
const CASH := [250, 500, 800, 1200]   # what a crate holds, by how high it lies
const CRATE := [{"steel": 6, "ammo": 30}, {"steel": 12, "crystal": 8}, {"steel": 18, "crystal": 14, "parts": 2}, {"crystal": 24, "parts": 5, "arms": 2}]
const REACH := 2.0
const SIGHT := 2                      # claims


## Fills a new game with what World has hidden.
static func begin(sim: Sim) -> void:
	for i in sim.world.nests.size():
		var n: Dictionary = sim.world.nests[i]
		var hp: float = HEALTH[n.tier - 1]
		sim.state.nests[i + 1] = {"x": n.at.x, "y": n.at.y, "hp": hp, "max": hp, "tier": n.tier, "left": GUARDS[n.tier - 1].size(), "again": 0.0}
	for i in sim.world.caches.size():
		var c: Dictionary = sim.world.caches[i]
		sim.state.caches[i + 1] = {"x": c.at.x, "y": c.at.y, "kind": c.kind, "open": false}


## The land is new under an old save (Sim._new_hills): nests and crates as the new land has them. Ones already destroyed or opened elsewhere can't be told
## apart any more, so everything is there again, except nests on plots somebody owns and in hills that are won.
static func again(sim: Sim) -> void:
	for id: int in sim.state.caches.keys():
		sim.state.caches.erase(id)
	for id: int in sim.state.nests.keys():
		sim.state.nests.erase(id)
	sim.hid.erase("nests")
	begin(sim)
	var ours: bool = sim.state.regions.get("hills", {}).get("held", "") == "ours"
	for id: int in sim.state.nests:
		var n: Dictionary = sim.state.nests[id]
		var c := Vector2i((Vector2(n.x, n.y) / (Defs.CELL * Defs.CLAIM)).floor())
		if ours or sim.state.claims.has("%d,%d" % [c.x, c.y]):
			n.merge({"hp": 0.0, "left": 0, "again": 1.0e12, "gone": true}, true)


static func _mind(sim: Sim, id: int) -> Dictionary:
	return sim.hid.get_or_add("nests", {}).get_or_add(id, {"fids": [], "dealt": {}, "send": 0.0, "alone": 0.0})


## Where the players' fighters stand, without those in the Rift: {pid: Vector2}
static func _people(sim: Sim, standing: bool) -> Dictionary:
	var out := {}
	for pid: int in sim.state.fighters:
		if Sim.firm(sim.state, pid) != 0 and not SimRift.inside(sim.state, pid) and not (standing and sim.is_down(pid)):
			var at := sim.where(pid)
			if at != Vector2.INF:
				out[pid] = at
	return out


## Once a second.
static func step(sim: Sim) -> void:
	if sim.hid.get("practice", false):
		return
	var people := _people(sim, false)
	for cid: int in people:
		look(sim, Sim.firm(sim.state, cid), Vector2i((people[cid] / (Defs.CELL * Defs.CLAIM)).floor()))
	if sim.foes == null:
		return
	var t: float = sim.state.t
	for id: int in sim.state.nests:
		var n: Dictionary = sim.state.nests[id]
		if n.get("gone", false):          # dead for good: the region is the company's
			continue
		var at := Vector2(n.x, n.y)
		var near := INF
		var who := 0
		for cid: int in people:
			if at.distance_to(people[cid]) < near:
				near = at.distance_to(people[cid])
				who = cid
		if n.hp <= 0.0:
			if near > RESTS and sim.hid.get("nests", {}).has(id):      # the last guards wander off
				for fid: int in _mind(sim, id).fids:
					sim.state.foes.erase(fid)
				sim.hid.nests.erase(id)
			if t >= n.again and near > RESTS and _wild(sim, at):
				_heal(sim, id, n)
				sim.emit_event({"kind": "nest", "what": "back", "id": id, "at": at})
			continue
		if near > RESTS:
			if sim.hid.get("nests", {}).has(id):      # left alone for a while: it mends, and the guards that live go back in. The dead stay dead
				var m := _mind(sim, id)
				_count(sim, n, m)
				m.alone += 1.0
				if m.alone > 12.0:
					for fid: int in m.fids:
						sim.state.foes.erase(fid)
					_rest(sim, id, n)
			elif int(n.get("dead", 0)) > 0 and t >= float(n.get("dead_t", 0.0)) + GUARD_BACK:
				n["dead"] = 0             # long enough: new guards have grown, worth as little as a regrown nest's
				n["stale"] = true
				n.left = GUARDS[n.tier - 1].size()
			continue
		if near > WAKES and n.hp >= n.max:
			continue
		var m := _mind(sim, id)
		m.alone = 0.0
		_count(sim, n, m)
		if n.left <= 0 or t < m.send or m.fids.size() >= AT_ONCE[n.tier - 1] or near > RESTS * 0.7 or sim.state.foes.size() > 60:
			continue
		var list: Array = GUARDS[n.tier - 1]
		var out := at.direction_to(people[who]).rotated(-0.7 if int(n.left) % 2 == 0 else 0.7)
		var fid: int = sim.foes.spawn(list[list.size() - n.left], SimAnger._free(sim, at + out * 2.6), 0)
		n.left -= 1
		m.send = t + 2.5
		if fid != 0:
			m.fids.append(fid)
			sim.state.foes[fid]["nest"] = id
			if int(n.get("grown", 0)) > 0 or n.get("stale", false):
				sim.state.foes[fid]["xp"] = REGROWN
			sim.state.foes[fid].home = at
			sim.state.foes[fid].dealt[who] = 0.0      # so it goes after whoever woke the nest
			sim.emit_event({"kind": "nest", "what": "send", "id": id, "at": at, "fid": fid})


## No land that anybody owns within a plot of it.
static func _wild(sim: Sim, at: Vector2) -> bool:
	var c := Vector2i((at / (Defs.CELL * Defs.CLAIM)).floor())
	for y in range(-1, 2):
		for x in range(-1, 2):
			if sim.claim_owner(c.x + x, c.y + y) != 0:
				return false
	return true


## Guards of this nest that are no longer alive are counted as dead for good, and dropped from the list of those on their feet.
static func _count(sim: Sim, n: Dictionary, m: Dictionary) -> void:
	var live := []
	for fid: int in m.fids:
		if sim.state.foes.has(fid) and sim.state.foes[fid].act != "dead":
			live.append(fid)
		else:
			n["dead"] = int(n.get("dead", 0)) + 1
			n["dead_t"] = sim.state.t
	m.fids = live


## Left alone: the nest mends and takes back the guards that live. Killed ones stay dead until it grows back or GUARD_BACK has passed.
static func _rest(sim: Sim, id: int, n: Dictionary) -> void:
	n.hp = n.max
	n.again = 0.0
	n.left = maxi(0, GUARDS[n.tier - 1].size() - int(n.get("dead", 0)))
	sim.hid.get("nests", {}).erase(id)


## A destroyed nest grows back (by the clock, or when a siege is lost): whole, with all its guards, and worth REGROWN of the experience from now on.
static func _heal(sim: Sim, id: int, n: Dictionary) -> void:
	for fid: int in sim.hid.get("nests", {}).get(id, {}).get("fids", []):
		sim.state.foes.erase(fid)
	n.hp = n.max
	n.again = 0.0
	n.left = GUARDS[n.tier - 1].size()
	n["dead"] = 0
	n["grown"] = int(n.get("grown", 0)) + 1
	sim.hid.get("nests", {}).erase(id)


## The share of a nest's experience it is still worth.
static func xp_share(n: Dictionary) -> float:
	return REGROWN if int(n.get("grown", 0)) > 0 else 1.0


## Anything of a player's that hits a nest ends here. n is what the host worked out, never what a guest claims.
static func hurt(sim: Sim, id: int, n: float, pid: int, how: String) -> void:
	var s := sim.state
	var x = s.nests.get(id)
	var cid := Sim.firm(s, pid)
	if x == null or x.hp <= 0.0 or not is_finite(n) or n <= 0.0 or not s.companies.has(cid) or sim.hid.get("practice", false):
		return
	n = minf(n, x.hp)
	x.hp -= n
	var m := _mind(sim, id)
	m.alone = 0.0
	m.dealt[pid] = m.dealt.get(pid, 0.0) + n
	var at := Vector2(x.x, x.y)
	sim.emit_event({"kind": "nest", "what": "hit", "id": id, "at": at, "cid": cid, "pid": pid, "n": n, "how": how, "hp": x.hp, "max": x.max})
	if x.hp > 0.0:
		return
	x.hp = 0.0
	x.left = 0
	x.again = s.t + BACK
	var tier: int = x.tier - 1
	var most := cid
	var dealt := Sim.by_firm(s, m.dealt)
	for o: int in dealt:
		if dealt[o] > dealt.get(most, 0.0):
			most = o
		sim.pay(o, PAY[tier] * dealt[o] / x.max, "Nest destroyed", true, at)
		SimGrowth.add_xp(sim, o, XP[tier] * xp_share(x) * dealt[o] / x.max, "Nest destroyed")
	for g: String in GOODS[tier]:
		sim.add_stock(most, g, mini(GOODS[tier][g], sim.room(most, g)) if Defs.trades(g) else GOODS[tier][g])
	if sim.rnd() < FIND[tier]:
		SimItems.give(sim, most, SimItems.roll(sim, 1.0 + 1.5 * x.tier))
	sim.emit_event({"kind": "nest", "what": "dead", "id": id, "at": at, "cid": most, "tier": x.tier, "n": PAY[tier], "goods": GOODS[tier].duplicate(), "dealt": dealt, "by": m.dealt.duplicate()})
	sim.news("%s has burned out a nest in the Iron Hills" % s.companies[most].name)


# ---------------------------------------------------------------- crates

## Twice a second: whoever walks up to a crate opens it.
static func crates(sim: Sim) -> void:
	if sim.state.fighters.is_empty() or sim.hid.get("practice", false):
		return
	var people := _people(sim, true)
	for id: int in sim.state.caches:
		var x: Dictionary = sim.state.caches[id]
		if x.open:
			continue
		var at := Vector2(x.x, x.y)
		for cid: int in people:
			if people[cid].distance_to(at) <= REACH:
				_open(sim, id, x, cid, at)
				break


static func _open(sim: Sim, id: int, x: Dictionary, pid: int, at: Vector2) -> void:
	var cid := Sim.firm(sim.state, pid)
	x.open = true
	var tier: int = sim.world.caches[id - 1].tier if id <= sim.world.caches.size() else 0
	var e := {"kind": "cache", "what": "open", "id": id, "cid": cid, "pid": pid, "at": at, "cash": 0, "goods": {}, "item": {}}
	match x.kind:
		"cash":
			e.cash = CASH[tier]
			sim.pay(cid, e.cash, "Found a crate", false, at)
		"goods":
			for g: String in CRATE[tier]:
				var n := mini(CRATE[tier][g], sim.room(cid, g))
				if n > 0:
					sim.add_stock(cid, g, n)
					e.goods[g] = n
		"item":
			var it := SimItems.roll(sim, 1.5 + 1.5 * tier, 1 if tier >= 2 else 0)
			e.item = it.duplicate(true)
			SimItems.give(sim, cid, it)
	sim.emit_event(e)


# ---------------------------------------------------------------- the map

## Uncovers the plots around one, for a player's company.
static func look(sim: Sim, cid: int, claim: Vector2i) -> void:
	if sim.state.companies[cid].ai or not Checks.claim_ok(claim.x, claim.y):
		return
	if not sim.state.seen.has(cid):
		var blank := PackedByteArray()
		blank.resize(Defs.CLAIMS.x * Defs.CLAIMS.y)
		sim.state.seen[cid] = blank
	var map: PackedByteArray = sim.state.seen[cid]
	var fresh := false
	for y in range(maxi(0, claim.y - SIGHT), mini(Defs.CLAIMS.y, claim.y + SIGHT + 1)):
		for x in range(maxi(0, claim.x - SIGHT), mini(Defs.CLAIMS.x, claim.x + SIGHT + 1)):
			if map[y * Defs.CLAIMS.x + x] == 0:
				map[y * Defs.CLAIMS.x + x] = 1
				fresh = true
	if fresh:
		sim.state.seen[cid] = map
