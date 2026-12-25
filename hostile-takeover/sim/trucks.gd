class_name SimTrucks
extends RefCounted
## Trucks fetch what far-off buildings make and bring plants their ingredients.
## state.trucks {id: {"cid","x","y","dir","load":{good:n},"to": building or 0,"state":"idle"|"go"|"back","hp"}}; hid.trucks holds the plans.
## A far building keeps what it made in b.load and, if it is a plant, its ingredients in b.feed. b.far says whether it is one. Fields pile up at their farm (b.hub).

const NEAR := 16.0                     # metres between the walls of a building and a depot (headquarters or warehouse)
const PILE := 60                       # goods that fit beside a building
const HOLDS := [30, 45, 60]            # by company.truck_level
const SPEED := [7.0, 8.5, 10.0]
const MOST := 8
const HP := 120.0
const BACK := 60.0                     # seconds until a wrecked truck is replaced
const UPGRADE := [2500, 6000]
const BATCHES := 8
const CRATE_STAYS := 240.0
const PRODUCERS := ["farm", "drill", "kitchen", "refinery", "factory"]


static func price(c: Dictionary) -> int:
	return roundi(900.0 * (1.0 + 0.3 * maxi(0, int(c.trucks) - 2)) / 50.0) * 50


static func _box(b: Dictionary) -> Rect2:
	return Rect2(Vector2(b.x, b.y) * Defs.CELL, Vector2(Defs.BUILDS[b.kind].size) * Defs.CELL)


static func gap(a: Rect2, b: Rect2) -> float:
	return Vector2(maxf(0.0, maxf(b.position.x - a.end.x, a.position.x - b.end.x)), maxf(0.0, maxf(b.position.y - a.end.y, a.position.y - b.end.y))).length()


## Would something here hand its goods over by itself? For showing it while placing. Works on a guest's state.
static func is_near(state: Dictionary, cid: int, kind: String, x: int, y: int) -> bool:
	var box := _box({"kind": kind, "x": x, "y": y})
	for b: Dictionary in state.builds.values():
		if b.cid == cid and b.kind in ["hq", "warehouse"] and gap(box, _box(b)) <= NEAR:
			return true
	return false


## After any change of buildings: who is far from every depot.
static func mark(sim: Sim) -> void:
	var depots := {}
	sim._far = {}
	for cid: int in sim._depots:
		depots[cid] = sim._depots[cid].map(func(d: int) -> Rect2: return _box(sim.state.builds[d]))
	var same: bool = sim._depots == sim._marked      # only a new or lost depot changes how far the others are
	sim._marked = sim._depots.duplicate(true)
	for bid: int in sim.state.builds:
		var b: Dictionary = sim.state.builds[bid]
		if b.kind == "camp":                       # trucks always drive to a siege camp
			b.far = false
			sim._far.get_or_add(b.cid, []).append(bid)
			continue
		if same and b.has("far"):
			if b.far and b.kind != "field":
				sim._far.get_or_add(b.cid, []).append(bid)
			continue
		if not b.kind in PRODUCERS and b.kind != "field":
			b.far = false
			continue
		var box := _box(b)
		var far := true
		for d: Rect2 in depots.get(b.cid, []):
			if gap(box, d) <= NEAR:
				far = false
				break
		if b.get("far", false) and not far:      # a depot came to it: everything goes inside
			for pile in ["load", "feed"]:
				for g: String in b.get(pile, {}):
					sim.add_stock(b.cid, g, b[pile][g])
				if b.has(pile):
					b[pile] = {}
		b.far = far
		if far and b.kind != "field":
			sim._far.get_or_add(b.cid, []).append(bid)
	sim._road_new = true


static func total(pile: Dictionary) -> int:
	var n := 0
	for g: String in pile:
		n += pile[g]
	return n


## Where a building leaves its goods: null = straight into storage.
static func pile(sim: Sim, b: Dictionary) -> Variant:
	if not b.get("far", false):
		return null
	if b.kind != "field":
		return b
	var farm = sim.state.builds.get(b.get("hub", 0))
	return farm if farm != null and farm.get("far", false) else null


static func room(sim: Sim, b: Dictionary, good: String) -> int:
	var p = pile(sim, b)
	return sim.room(b.cid, good) if p == null else maxi(0, PILE - total(p.load))


static func put(sim: Sim, b: Dictionary, good: String, n: int) -> void:
	var p = pile(sim, b)
	if p == null:
		sim.add_stock(b.cid, good, n)
	else:
		p.load[good] = int(p.load.get(good, 0)) + n


# ---------------------------------------------------------------- driving

static func step(sim: Sim, dt: float) -> void:
	var all: Dictionary = sim.state.trucks
	for id: int in all.keys():
		var tr: Dictionary = all[id]
		var p = _plans(sim).get(id)
		if p == null:
			p = {"path": PackedVector2Array(), "i": 0, "stops": [], "wait": 0.0}
			sim.hid.trucks[id] = p
			tr.state = "back" if tr.state != "idle" else "idle"
		if tr.state == "idle":
			continue
		if p.wait > 0.0:
			p.wait -= dt
			continue
		var go: float = SPEED[sim.state.companies[tr.cid].truck_level] * dt * (Sim.Work.SLOW if Sim.Work.has(sim.state, "roads") else 1.0)
		var at := Vector2(tr.x, tr.y)
		while go > 0.0 and p.i < p.path.size():
			var to: Vector2 = p.path[p.i]
			var d := at.distance_to(to)
			if d > 0.05:
				tr.dir = at.angle_to_point(to)
			if d <= go:
				at = to
				go -= d
				p.i += 1
			else:
				at = at.move_toward(to, go)
				go = 0.0
		tr.x = at.x
		tr.y = at.y
		if p.i >= p.path.size() and sim.paths > 0:       # one new route a step
			_arrive(sim, id, tr, p)


static func _plans(sim: Sim) -> Dictionary:
	return sim.hid.get_or_add("trucks", {})


static func _arrive(sim: Sim, id: int, tr: Dictionary, p: Dictionary) -> void:
	if tr.state == "back":
		if p.path.is_empty() and p.get("lost", true):        # no route yet
			p.lost = false
			_route(sim, tr, p, _depot(sim, tr))
			return
		tr.state = "idle"
		tr.to = 0
		_unload(sim, tr)
		return
	var b = sim.state.builds.get(tr.to)
	if b != null and b.cid == tr.cid:
		if b.has("feed"):
			for g: String in tr.load.keys():
				if Defs.RECIPES[b.make]["in"].has(g):
					b.feed[g] = int(b.feed.get(g, 0)) + tr.load[g]
					tr.load.erase(g)
		if b.has("store"):
			SimSiege.unload(sim, b, tr)
		if b.has("load"):
			var space: int = HOLDS[sim.state.companies[tr.cid].truck_level] - total(tr.load)
			for g: String in b.load.keys():
				var n := mini(space, b.load[g])
				if n > 0:
					tr.load[g] = int(tr.load.get(g, 0)) + n
					b.load[g] -= n
					space -= n
				if b.load[g] <= 0:
					b.load.erase(g)
	p.wait = 1.0
	while not p.stops.is_empty() and not sim.state.builds.has(p.stops[0]):
		p.stops.pop_front()
	if p.stops.is_empty():
		tr.state = "back"
		tr.to = _depot(sim, tr)
	else:
		tr.to = p.stops.pop_front()
	_route(sim, tr, p, tr.to)


static func _depot(sim: Sim, tr: Dictionary) -> int:
	var best := sim.hq_bid(tr.cid)
	var near := INF
	for bid: int in sim._depots.get(tr.cid, []):
		var b = sim.state.builds.get(bid)
		if b != null and Sim.build_pos(b).distance_to(Vector2(tr.x, tr.y)) < near:
			near = Sim.build_pos(b).distance_to(Vector2(tr.x, tr.y))
			best = bid
	return best


static func _unload(sim: Sim, tr: Dictionary) -> void:
	for g: String in tr.load.keys():
		var n := mini(tr.load[g], sim.room(tr.cid, g) if Defs.trades(g) else 9999)
		if n > 0:
			sim.add_stock(tr.cid, g, n)
			tr.load[g] -= n
		if tr.load[g] <= 0:
			tr.load.erase(g)


static func _roads(sim: Sim) -> AStarGrid2D:
	if sim._roads == null:
		var g := AStarGrid2D.new()
		g.region = World.open_land()
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.update()
		for y in range(g.region.position.y, g.region.end.y):
			for x in range(g.region.position.x, g.region.end.x):
				if sim.world.blocked(x, y):
					g.set_point_solid(Vector2i(x, y))
		sim._roads = g
		sim._road_builds = []
		sim._road_new = true
	if sim._road_new:                                         # nothing is ever built on rock, so what is taken out was open before
		sim._road_new = false
		var now: Array[Rect2i] = []
		for b: Dictionary in sim.state.builds.values():
			if b.kind != "field" and b.kind != "fence":       # there is a gate in every fence for a man with a horn
				now.append(Rect2i(Vector2i(b.x, b.y), Defs.BUILDS[b.kind].size))
		var depot := Sim.Raid.base(sim.state)               # 5.12: nobody drives through its walls
		if depot.get("held", "") == "them":
			for y in range(int(depot.y), int(depot.y) + Sim.Raid.SIZE.y):
				for x in range(int(depot.x), int(depot.x) + Sim.Raid.SIZE.x):
					if not sim.world.blocked(x, y):
						now.append(Rect2i(x, y, 1, 1))
		if now != sim._road_builds:
			for r in sim._road_builds:
				sim._roads.fill_solid_region(r, false)
			for r in now:
				sim._roads.fill_solid_region(r)
			sim._road_builds = now
	return sim._roads


## To the free cell beside a building that is nearest by air. Without a way there it drives straight on: a truck never strands.
static func _route(sim: Sim, tr: Dictionary, p: Dictionary, bid: int) -> void:
	p.i = 0
	p.path = PackedVector2Array()
	var b = sim.state.builds.get(bid)
	if b == null:
		return
	sim.paths -= 1
	var grid := _roads(sim)
	var here := Vector2(tr.x, tr.y)
	var from := Vector2i((here / Defs.CELL).floor()).clamp(grid.region.position, grid.region.end - Vector2i.ONE)
	var goal := Vector2i(-1, -1)
	var near := INF
	for c in Checks.rim(b.x, b.y, Defs.BUILDS[b.kind].size):
		var d := here.distance_to((Vector2(c) + Vector2.ONE * 0.5) * Defs.CELL)
		if d < near and grid.is_in_boundsv(c) and not grid.is_point_solid(c):
			near = d
			goal = c
	if goal.x >= 0:
		var shut := grid.is_point_solid(from)
		if shut:
			grid.set_point_solid(from, false)
		for c in grid.get_id_path(from, goal).slice(1):
			p.path.append((Vector2(c) + Vector2.ONE * 0.5) * Defs.CELL)
		if shut:
			grid.set_point_solid(from)
		if from == goal:
			return
	if p.path.is_empty():
		p.path.append((Vector2(goal) + Vector2.ONE * 0.5) * Defs.CELL if goal.x >= 0 else Sim.build_pos(b))


# ---------------------------------------------------------------- once a second per company

static func plan(sim: Sim, cid: int) -> void:
	var far: Array = sim._far.get(cid, [])
	var c: Dictionary = sim.state.companies[cid]
	var mine := []
	var busy := {}
	for id: int in sim.state.trucks:
		if sim.state.trucks[id].cid == cid:
			mine.append(id)
			busy[sim.state.trucks[id].to] = true
			for s: int in _plans(sim).get(id, {"stops": []}).stops:
				busy[s] = true
	if far.is_empty():
		for id: int in mine:                       # nothing to fetch: off the road
			if sim.state.trucks[id].state == "idle" and sim.state.trucks[id].load.is_empty():
				sim.state.trucks.erase(id)
				_plans(sim).erase(id)
		return
	var gone: Array = sim.hid.get_or_add("wrecks", {}).get_or_add(cid, [])
	while not gone.is_empty() and gone[0] <= sim.state.t:
		gone.pop_front()
	if mine.size() + gone.size() < c.trucks:
		var at := sim.hq_pos(cid) + Vector2(0, 4)
		var id := sim.new_id()
		sim.state.trucks[id] = {"cid": cid, "x": at.x, "y": at.y, "dir": PI * 0.5, "load": {}, "to": 0, "state": "idle", "hp": HP}
		mine.append(id)
	var hold: int = HOLDS[c.truck_level]
	var coming := {}                               # siege goods already on the road to the camp
	for id: int in mine:
		var tr: Dictionary = sim.state.trucks[id]
		if tr.state == "go" and sim.state.builds.get(tr.to, {}).get("kind", "") == "camp":
			for g: String in tr.load:
				coming[g] = int(coming.get(g, 0)) + int(tr.load[g])
	for id: int in mine:
		var tr: Dictionary = sim.state.trucks[id]
		if tr.state != "idle":
			continue
		if not tr.load.is_empty():
			_unload(sim, tr)
			if not tr.load.is_empty():
				continue                           # storage is full: it waits at the door
		tr.hp = minf(HP, tr.hp + 20.0)
		var here := Vector2(tr.x, tr.y)
		var best := 0
		var top := 0.0
		var bring := {}
		for bid: int in far:
			var b: Dictionary = sim.state.builds[bid]
			if busy.has(bid) and b.kind != "camp":       # a camp takes as many trucks as it has room for
				continue
			var n := total(b.load)
			var goods := SimSiege.wants(c, b, hold, coming) if b.kind == "camp" else _wants(c, b, hold)
			var f := total(goods)
			if n < 8 and f == 0:
				continue
			var score: float = (0.0 if b.kind != "camp" else 150.0 if SimSiege.on(sim.state) else 35.0) + mini(n, hold) + f * 1.3 + (25.0 if f > 0 and b.short.begins_with("Needs") else 0.0) + (15.0 if n >= PILE - 6 else 0.0) - minf(30.0, here.distance_to(Sim.build_pos(b)) * 0.12)      # an outpost is far, but never too far
			if score > top:
				top = score
				best = bid
				bring = goods
		if best == 0:
			return
		busy[best] = true
		for g: String in bring:
			sim.add_stock(cid, g, -bring[g])
			if sim.state.builds[best].kind == "camp":
				coming[g] = int(coming.get(g, 0)) + int(bring[g])
		tr.load = bring
		var p := {"path": PackedVector2Array(), "i": 0, "stops": [], "wait": 0.0}
		var full := total(sim.state.builds[best].load)
		var last := best
		while full < hold - 6 and p.stops.size() < 3:       # others on the way
			var next := 0
			var near := 34.0
			for bid: int in far:
				if not busy.has(bid) and total(sim.state.builds[bid].load) >= 5:
					var d := Sim.build_pos(sim.state.builds[bid]).distance_to(Sim.build_pos(sim.state.builds[last]))
					if d < near:
						near = d
						next = bid
			if next == 0:
				break
			busy[next] = true
			p.stops.append(next)
			full += total(sim.state.builds[next].load)
			last = next
		_plans(sim)[id] = p
		tr.to = best
		tr.state = "go"
		_route(sim, tr, p, best)


## What a far plant could do with from the storage, whole batches only.
static func _wants(c: Dictionary, b: Dictionary, hold: int) -> Dictionary:
	if not b.has("feed") or not b.on:
		return {}
	var need: Dictionary = Defs.RECIPES[b.make]["in"]
	var each := 0
	var held := BATCHES
	for g: String in need:
		each += need[g]
		held = mini(held, int(b.feed.get(g, 0)) / need[g])
	if held >= 3:
		return {}
	for k in range(mini(BATCHES, held + hold / each), held, -1):
		var out := {}
		var ok := true
		for g: String in need:
			var n: int = maxi(0, need[g] * k - int(b.feed.get(g, 0)))
			ok = ok and n <= int(c.stock.get(g, 0))
			if n > 0:
				out[g] = n
		if ok:
			return out
	return {}


## Creatures beside a moving truck tear at it, unless the combat side takes care of that (Sim.hurt_truck). Also picks up crates. Twice a second.
static func danger(sim: Sim) -> void:
	var s := sim.state
	if not s.trucks.is_empty() and not s.foes.is_empty() and sim.foes != null and sim.foes.get("_trucks") != true:
		for id: int in s.trucks.keys():
			var tr: Dictionary = s.trucks[id]
			if tr.state == "idle":
				continue
			for f: Dictionary in s.foes.values():
				if f.cid == 0 and absf(f.x - tr.x) < 3.0 and absf(f.y - tr.y) < 3.0 and not f.act in ["dead", "spawn", "stagger", "held"]:
					hurt(sim, id, 12.0 if f.act == "attack" else 5.0)
					if not s.trucks.has(id):
						break
	for x: Dictionary in s.crates.duplicate():
		var at := Vector2(x.x, x.y)
		if s.t > x.ends:
			s.crates.erase(x)
		elif sim.nearest(x.cid, at, 2.2) != 0:
			s.crates.erase(x)
			for g: String in x.goods:
				sim.add_stock(x.cid, g, mini(x.goods[g], sim.room(x.cid, g)))
			sim.emit_event({"kind": "truck", "what": "taken", "cid": x.cid, "at": at, "goods": x.goods})


static func hurt(sim: Sim, id: int, n: float) -> void:
	var tr = sim.state.trucks.get(id)
	if tr == null or not is_finite(n) or n <= 0.0 or SimRift.away(sim.state, tr.cid):
		return
	tr.hp -= n
	if tr.hp > 0.0:
		return
	var at := Vector2(tr.x, tr.y)
	sim.state.trucks.erase(id)
	_plans(sim).erase(id)
	sim.hid.get_or_add("wrecks", {}).get_or_add(tr.cid, []).append(sim.state.t + BACK)
	sim.emit_event({"kind": "truck", "what": "lost", "cid": tr.cid, "at": at})
	SimMail.on(sim, tr.cid, "truck_lost")
	if not tr.load.is_empty():
		sim.state.crates.append({"id": sim.new_id(), "cid": tr.cid, "x": at.x, "y": at.y, "goods": tr.load, "ends": sim.state.t + CRATE_STAYS})
		if sim.state.crates.size() > 20:
			sim.state.crates.pop_front()
		sim.emit_event({"kind": "truck", "what": "crate", "cid": tr.cid, "at": at})


static func command(sim: Sim, cid: int, args: Dictionary) -> String:
	var c: Dictionary = sim.state.companies[cid]
	var what := Sim.word(args, "do")
	if what == "buy" or args.has("buy"):
		if c.trucks >= MOST:
			return "%d trucks is all the road can take" % MOST
		var cost := price(c)
		var no := Checks.afford(sim.state, cid, cost)
		if no == "":
			sim.pay(cid, -cost, "Truck", false)
			c.trucks += 1
		return no
	if what == "upgrade" or args.has("upgrade"):
		if c.truck_level >= 2:
			return "They can't get any better"
		if SimStory.chapter(sim.state, cid) < 2 and not Sim.together(sim.state):
			return "Better trucks come with chapter 2"
		var no := Checks.afford(sim.state, cid, UPGRADE[c.truck_level])
		if no == "":
			sim.pay(cid, -UPGRADE[c.truck_level], "Better trucks", false)
			c.truck_level += 1
		return no
	return "Buy or upgrade?"
