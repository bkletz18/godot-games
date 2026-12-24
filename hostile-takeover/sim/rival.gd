class_name SimRival
extends RefCounted
## Computer companies. They look only at what every player can see and act only through sim.command, a few seconds apart.
## Every few seconds a rival lists what it could buy, works out what each thing earns per minute per dollar, and buys or saves for the best.

## debt: share of the bank's limit it is happy to use. shares: share of its cash it plays the exchange with. guard: how many towers it wants.
const STYLES := [
	{"title": "Careful builder", "think": 2.8, "debt": 0.5, "shares": 0.1, "guard": 1.6, "short": 0.0, "plot": 0.05},
	{"title": "Debt-fuelled industrialist", "think": 2.4, "debt": 0.85, "shares": 0.1, "guard": 1.2, "short": 0.15, "plot": 0.1},
	{"title": "Corporate raider", "think": 2.6, "debt": 0.65, "shares": 0.3, "guard": 1.3, "short": 1.0, "plot": 0.3}]
const LOOKS := 8                      # plots searched for a building spot per thought, so no single step takes long
const CLIMB := 1.5
const CLIMB_UP := 2.0
const NAMES := ["Synergy & Sons", "Profitable Doom Ltd", "Moist Holdings", "Grim Reaper Realty", "Mildly Evil Inc", "Beige Industries", "Quarterly Dread",
	"Bucket & Regret", "Mandatory Fun Co", "Leveraged Goblins", "Paperclip Dynasty", "Soggy Assets", "Golden Parachute", "Layoff Logistics", "Pivot Brothers", "Unpaid Interns LLC"]


static func pick_name(sim: Sim) -> String:
	var used: Array = sim.state.companies.values().map(func(c): return c.name)
	var free := NAMES.filter(func(n): return n not in used)
	return free[int(sim.rnd(0, free.size() - 0.001))]


static func step(sim: Sim) -> void:
	for cid: int in sim.state.companies:
		if not sim.state.companies[cid].ai:
			continue
		var b := brain(sim, cid)
		if sim.state.t >= b.next:
			b.next = sim.state.t + STYLES[b.style].think * sim.rnd(0.8, 1.2)
			think(sim, cid, b, STYLES[b.style])
			return     # at most one rival thinks per step


static func brain(sim: Sim, cid: int) -> Dictionary:
	if not sim.hid.brain.has(cid):
		var n: int = sim.hid.brain.size()
		sim.hid.brain[cid] = {"style": (n + int(sim.state.seed)) % STYLES.size(), "next": sim.state.t + sim.rnd(0.5, 2.5), "turn": 0, "spots": {}, "short_t": 0.0, "wants": ""}
	return sim.hid.brain[cid]


static func think(sim: Sim, cid: int, b: Dictionary, style: Dictionary) -> void:
	b.turn += 1
	sim.asking = cid
	sim.looks = LOOKS
	var c: Dictionary = sim.state.companies[cid]
	if c.points > 0 and c.ai:
		_learn(sim, cid)
	var info := look(sim, cid)
	_supplies(sim, cid, c, info)
	_council(sim, cid, c, info, style)
	_auctions(sim, cid, c)
	match b.turn % 5:
		0:
			if c.ai:                       # full shelves mean the asking price is too high
				for g: String in c.auto:
					c.auto[g] = maxi(1, floori(SimMarket.base(g) * (0.3 if int(c.stock.get(g, 0)) > c.cap * 0.8 else 0.5)))
			_recipes(sim, cid, info)
		1:
			_contracts(sim, cid, c)
			_cover_up(sim, cid, c)
			_fence(sim, cid, c, info)
		2:
			_exchange(sim, cid, c, b, style)
		3:
			_loans(sim, cid, c, style)
			_contracts(sim, cid, c)
		4:
			_paint(sim, cid, info)
	_invest(sim, cid, c, b, info, style)
	sim.looks = 1000000


## One pass over the company's buildings: what it makes and uses per minute.
static func look(sim: Sim, cid: int) -> Dictionary:
	var info := {"count": {}, "prod": {}, "use": {}, "builds": [], "harvests": 0.0, "far": 0.0, "stuck": false, "plants": 0, "away": 0, "waiting": 0}
	var at := sim.ceo_pos(cid)
	for bid: int in sim.state.builds:
		var b: Dictionary = sim.state.builds[bid]
		if b.cid != cid:
			continue
		if b.kind == "fence":
			info.count.fence = info.count.get("fence", 0) + 1
			continue
		info.builds.append(bid)
		info.count[b.kind] = info.count.get(b.kind, 0) + 1
		var up: float = 1.0 + Sim.LEVEL_SPEED * b.level
		match b.kind:
			"field":
				if b.farm:
					var n: float = 60.0 * sim.fx(cid, "field") * sim.field_speed(b) / Defs.CROPS[b.make]
					info.harvests += n
					if at == Vector2.INF or at.distance_to(Sim.build_pos(b)) > Sim.NEAR:
						info.far += n
					info.prod[b.make] = info.prod.get(b.make, 0.0) + n * Sim.YIELD[b.make]
			"drill":
				if b.short != "Dug out":
					info.prod[b.make] = info.prod.get(b.make, 0.0) + 60.0 * Sim.dig_speed(b.make, 4) * sim.fx(cid, "drill") * up
			"kitchen", "refinery", "factory":
				info.plants += 1
				var rec: Dictionary = Defs.RECIPES[b.make]
				var runs: float = 60.0 / rec.time * sim.fx(cid, b.kind) * up
				info.prod[b.make] = info.prod.get(b.make, 0.0) + rec.n * runs
				for g: String in rec["in"]:
					info.use[g] = info.use.get(g, 0.0) + rec["in"][g] * runs
		if b.short == "Storage is full":
			info.stuck = true
		if b.get("far", false) and b.kind != "field":
			info.away += 1
			info.waiting += 1 if b.short == "Waiting for a truck" or Defs.RECIPES.has(b.make) and b.short.begins_with("Needs") else 0
	return info


# ---------------------------------------------------------------- what things are worth

## What each of q more a minute brings in, less what that takes off the `own` a minute we already sell.
static func sells(sim: Sim, good: String, q: float, own := 0.0) -> float:
	var p: float = sim.hid.avg.get(good, SimMarket.base(good))      # the last minute or so, as on the price chart
	return p * SimMarket.sell_rate(sim.state, sim.asking) * maxf(0.1, 1.0 - (q + own * 0.7) / 60.0 / SimMarket.depth(sim, good) / SimMarket.DRIFT)


static func _spare(info: Dictionary, good: String) -> float:
	return maxf(0.0, info.prod.get(good, 0.0) - info.use.get(good, 0.0))


static func costs(sim: Sim, info: Dictionary, good: String, q: float) -> float:
	var spare := clampf((info.prod.get(good, 0.0) - info.use.get(good, 0.0)) / maxf(q, 0.01), 0.0, 1.0)
	return sells(sim, good, 0.0) * (spare + (1.0 - spare) * 1.25 * (1.0 + q / 60.0 / SimMarket.depth(sim, good) / SimMarket.DRIFT))


## Dollars a minute from running a recipe once more, at a speed.
static func margin(sim: Sim, info: Dictionary, good: String, speed: float) -> float:
	var rec: Dictionary = Defs.RECIPES[good]
	var runs: float = 60.0 / rec.time * speed
	var sum: float = rec.n * runs * sells(sim, good, rec.n * runs, _spare(info, good))
	for g: String in rec["in"]:
		sum -= rec["in"][g] * runs * costs(sim, info, g, rec["in"][g] * runs)
	return sum


static func best_recipe(sim: Sim, info: Dictionary, kind: String, speed: float) -> Array:
	var best := ["", -INF]
	for g: String in Defs.RECIPES:
		if Defs.RECIPES[g].at == kind and not Checks.needs_rift(g) and not Defs.for_siege(g):       # rivals never enter the Rift; a player's plant set to it is left alone
			var m := margin(sim, info, g, speed)
			if m > best[1]:
				best = [g, m]
	return best


static func best_crop(sim: Sim, info: Dictionary) -> Array:
	var best := ["wheat", 0.0]
	for g: String in Defs.CROPS:
		var q: float = Sim.YIELD[g] * 60.0 / Defs.CROPS[g]
		var p := sells(sim, g, q, _spare(info, g))
		if info.use.get(g, 0.0) > info.prod.get(g, 0.0) + q * 0.4:
			p *= 1.3
		if p * q > best[1]:
			best = [g, p * q]
	return best


# ---------------------------------------------------------------- investing

static func _invest(sim: Sim, cid: int, c: Dictionary, b: Dictionary, info: Dictionary, style: Dictionary) -> void:
	# money that is already spoken for at the next payday
	var due: float = c.wages + (SimFinance.premium(sim, cid) if c.insured else 0.0)
	for l: Dictionary in c.loans:
		due += l.left * (l.rate + 0.05)
	if sim.state.t < 60.0 or c.profit < 60.0:
		due = 0.0                           # with no income, building some is all that helps
	if c.ai and c.profit > 1000.0:
		due += c.profit * 0.8              # they like a cushion
	for i in 2:
		var list := _options(sim, cid, c, b, info, style)
		var income: float = maxf(60.0, c.profit)
		var top := {}
		var score := 0.0
		for o: Dictionary in list:
			var wait: float = maxf(0.0, o.cost - c.cash) / income
			o.gain -= o.cost * Sim.WAGES * Sim.committee(c) * (0.2 + info.builds.size() / 25.0) if o.do[0] in ["build", "claim", "upgrade"] and not o.do[1].get("kind", "") in Sim.GRAND else 0.0
			var s: float = o.gain / o.cost / (1.0 + wait * 0.5)
			if s > score:
				score = s
				top = o
		if top.is_empty():
			b.wants = ""
			return
		b.wants = "%s %s" % [top.do[0], top.do[1]]
		var first: float = top.get("now", top.cost)          # what the first step costs
		if c.cash - due < first:
			var short := ceili(first + due - c.cash) + 50
			if top.gain / top.cost > SimFinance.rate(sim, cid, short) * 2.0 and SimFinance.debt(c) + short < (c.debt_limit + SimFinance.debt(c)) * style.debt:
				sim.command(cid, "loan", {"amount": maxi(300, short)})
			if c.cash - due < first:
				return
		if sim.command(cid, top.do[0], top.do[1]) != "" or i == 1:
			return
		info.merge(look(sim, cid), true)


static func _options(sim: Sim, cid: int, c: Dictionary, b: Dictionary, info: Dictionary, style: Dictionary) -> Array:
	var list := []
	var crop := best_crop(sim, info)
	# ripe fields wait when the machine can't keep up
	var hands: float = 60.0 / Sim.WORK * sim.fx(cid, "work")
	var busy: float = info.harvests / hands
	var field_gain: float = crop[1] * (1.0 if busy < 0.9 else 0.12)
	var per: float = crop[1] / (60.0 / Defs.CROPS[crop[0]])       # dollars per harvest
	var farms: int = info.count.get("farm", 0)
	if c.machine < 2:
		var more: float = hands * Defs.MACHINES[c.machine + 1].speed / Defs.MACHINES[c.machine].speed
		var gain: float = (minf(info.harvests, more) - minf(info.harvests, hands)) * per
		list.append({"gain": gain * 1.1, "cost": Defs.MACHINES[c.machine + 1].cost, "do": ["machine", {}]})
	if not c.robots:
		list.append({"gain": info.far * 0.7 * per + minf(120.0, c.worth * 0.004), "cost": Defs.ROBOTS_COST, "do": ["robots", {}]})
	var spot := _spot(sim, cid, b, "field")
	if spot.x >= 0:
		list.append({"gain": field_gain, "cost": _cost(sim, cid, "field"), "do": ["build", {"kind": "field", "x": spot.x, "y": spot.y}]})
	else:
		spot = _spot(sim, cid, b, "farm")
		if spot.x >= 0:
			list.append({"gain": field_gain * 3.0, "cost": _cost(sim, cid, "farm") + 3 * _cost(sim, cid, "field"), "now": _cost(sim, cid, "farm"), "do": ["build", {"kind": "farm", "x": spot.x, "y": spot.y}], "power": 1})
	var dig: float = 60.0 / Sim.DIG * sim.fx(cid, "drill")
	var ore_gain := {}
	for g in Defs.DEPOSITS:
		var out: float = dig * Sim.ORE_SPEED[g]
		var p := sells(sim, g, out, _spare(info, g))
		if info.use.get(g, 0.0) > info.prod.get(g, 0.0) + 2.0:
			p *= 1.25
		if info.count.get("drill", 0) < 4:
			p *= 1.5                       # ore is the way to steel, and food alone floods its market
		ore_gain[g] = out * p
		spot = _spot(sim, cid, b, "drill", g)
		if spot.x >= 0:
			list.append({"gain": ore_gain[g], "cost": _cost(sim, cid, "drill"), "do": ["build", {"kind": "drill", "x": spot.x, "y": spot.y}], "power": 2})
	var pressed := {}                          # best plant that doesn't fit on our land
	for kind: String in ["kitchen", "refinery", "factory"]:
		if kind != "kitchen" and c.profit < _cost(sim, cid, kind) * 0.12 or kind == "kitchen" and farms == 0:
			continue                            # a plant with nothing to eat has ruined many a founder
		var gain: float = best_recipe(sim, info, kind, sim.fx(cid, kind))[1]
		if gain <= 0.0:
			continue
		if not info.count.has(kind):
			gain *= style.get("climb", CLIMB if kind == "kitchen" else CLIMB_UP)                # the first of its kind opens up gear, contracts and the next step
		var o := {"gain": gain, "cost": _cost(sim, cid, kind), "power": -Defs.BUILDS[kind].power}
		spot = _spot(sim, cid, b, kind)
		if spot.x >= 0:
			o["do"] = ["build", {"kind": kind, "x": spot.x, "y": spot.y}]
			list.append(o)
		elif pressed.is_empty() or gain / o.cost > pressed.gain / pressed.cost:
			pressed = o
	_land_options(sim, cid, list, field_gain, ore_gain, pressed)
	_upgrades(sim, cid, info, list, crop)
	for id: String in Defs.RESEARCH:
		if id in c.research:
			continue
		var gain := 0.0
		match id:
			"yield": gain = 0.25 * minf(info.harvests, hands) * per * (1.0 if busy < 0.9 else 0.1)
			"deep": gain = 0.3 * info.count.get("drill", 0) * 100.0
			"line": gain = 0.25 * info.plants * 170.0
			"quiet": gain = sim.state.anger * 0.5
			"ward": gain = sim.hid.heat[cid] * 0.3
		list.append({"gain": gain, "cost": Defs.RESEARCH[id].cost, "do": ["research", {"id": id}]})
	if c.hq_level < 3 and (c.hq_level < 2 or c.relics > 0):
		list.append({"gain": c.profit * 0.06 + 30.0 + (120.0 if info.stuck else 0.0), "cost": Sim.HQ_COST[c.hq_level], "do": ["hq", {}]})
	if info.stuck and info.count.get("warehouse", 0) < 2:
		spot = _spot(sim, cid, b, "warehouse")
		if spot.x >= 0:
			list.append({"gain": 120.0, "cost": _cost(sim, cid, "warehouse"), "do": ["build", {"kind": "warehouse", "x": spot.x, "y": spot.y}]})
	elif info.away >= 3 and info.count.get("warehouse", 0) < 5:       # a depot out there beats driving
		spot = _spot(sim, cid, b, "warehouse")
		if spot.x >= 0 and not SimTrucks.is_near(sim.state, cid, "warehouse", spot.x, spot.y):
			list.append({"gain": 35.0 * info.away, "cost": _cost(sim, cid, "warehouse"), "do": ["build", {"kind": "warehouse", "x": spot.x, "y": spot.y}]})
	if info.waiting > 0 and c.trucks < SimTrucks.MOST:
		list.append({"gain": 60.0 * info.waiting, "cost": SimTrucks.price(c), "do": ["trucks", {"do": "buy"}]})
	# towers follow how much there is to lose and how angry the land is
	var want: float = style.guard * (info.builds.size() / 14.0 + sim.state.anger / 40.0 + sim.hid.heat[cid] / 300.0)
	want = minf(want, 0.9 + c.worth / 1400.0)       # a small company can't live behind walls
	var towers: int = info.count.get("tower", 0)
	if sim.state.t > 150.0 and want > towers + 0.8 and sim.foes != null:
		spot = _spot(sim, cid, b, "tower")
		if spot.x >= 0:
			list.append({"gain": 70.0 + 110.0 * (want - towers), "cost": _cost(sim, cid, "tower"), "do": ["build", {"kind": "tower", "x": spot.x, "y": spot.y}], "power": 1})
	if sim.state.t > 600.0 and c.profit > 600.0 and want > 4.0 + 5.0 * info.count.get("barracks", 0) and sim.foes != null:
		spot = _spot(sim, cid, b, "barracks")
		if spot.x >= 0:
			list.append({"gain": 60.0 + 30.0 * want, "cost": _cost(sim, cid, "barracks"), "do": ["build", {"kind": "barracks", "x": spot.x, "y": spot.y}], "power": 1})
	_grand(sim, cid, c, b, info, list)
	# whatever needs power comes with its share of a generator, and the generator goes first
	var spare: int = c.pow_made - c.pow_used
	spot = _spot(sim, cid, b, "generator")
	var plug := ["build", {"kind": "generator", "x": spot.x, "y": spot.y}]
	if spare < 0 and spot.x >= 0:
		list.append({"gain": maxf(150.0, c.profit * -spare / maxf(1.0, c.pow_used)) * 1.5, "cost": _cost(sim, cid, "generator"), "do": plug})
	for o: Dictionary in list:
		var need: int = o.get("power", 0)
		if need > 0 and spare < need:
			o.cost += 30.0 * need
			if spot.x >= 0:
				o["do"] = plug
				o.now = _cost(sim, cid, "generator")
			else:
				o.gain *= 0.3
	return list


static func _cost(sim: Sim, cid: int, kind: String) -> int:
	return Checks.build_cost(sim.state, cid, kind)


## The big late purchases.
static func _grand(sim: Sim, cid: int, c: Dictionary, b: Dictionary, info: Dictionary, list: Array) -> void:
	if c.profit < 1500.0:
		return
	var sales := 0.0                     # what leaves the gate, before ingredients
	for g: String in info.prod:
		var q := _spare(info, g)
		sales += q * sells(sim, g, 0.0, q)
	var wish := {}
	if not info.count.has("exchange"):
		wish.exchange = [sales * SimMarket.EXCHANGE, 14]
	if not info.count.has("reactor"):
		var fuel := minf(10.0, _spare(info, "crystal"))
		wish.reactor = [sales * (Sim.OVERDRIVE - 1.0) * 0.8 - 10.0 * costs(sim, info, "crystal", 10.0 - fuel), 0]
	if sim.foes != null and not info.count.has("shield") and sim.state.t > 1800.0:
		wish.shield = [sim.hid.heat[cid] * 0.6 + 40.0, 10]
	for kind: String in wish:
		if c.cash + c.profit * 3.0 < _cost(sim, cid, kind):
			continue
		if wish[kind][0] > 0.0:
			var spot := _spot(sim, cid, b, kind)
			if spot.x >= 0:
				list.append({"gain": wish[kind][0], "cost": _cost(sim, cid, kind), "do": ["build", {"kind": kind, "x": spot.x, "y": spot.y}], "power": wish[kind][1]})


## A rival has no fighter, so its points go into the business.
static func _learn(sim: Sim, cid: int) -> void:
	for id: String in ["deals", "frugal", "output", "terms", "hardhat", "crown", "deals", "stamina", "health"]:
		if sim.command(cid, "learn", {"id": id}) == "":
			return


## A short line of fence between the outermost building and the portal, once creatures have become a real cost.
static func _fence(sim: Sim, cid: int, c: Dictionary, info: Dictionary) -> void:
	var have: int = info.count.get("fence", 0)
	if sim.foes == null or have >= 24 or c.profit < 500.0 or c.cash < 1200.0 or sim.hid.heat[cid] < 150.0 + 40.0 * have or c.pow_made < c.pow_used + 2:
		return
	var portal := (Vector2(Defs.PORTAL_CLAIM) + Vector2.ONE * 0.5) * Defs.CLAIM
	var front := Vector2.INF
	for bid: int in info.builds:
		if sim.state.builds.has(bid):
			var p := Sim.build_pos(sim.state.builds[bid]) / Defs.CELL
			if p.distance_to(portal) < front.distance_to(portal):
				front = p
	if front == Vector2.INF:
		return
	var way := (portal - front).normalized()
	var across := Vector2i(0, 1) if absf(way.x) > absf(way.y) else Vector2i(1, 0)
	var mid := Vector2i((front + way * (3.5 + have / 8)).floor())
	var cells := []
	for i in range(-4, 4):
		if i != 0:                                # a gap, so its own guards and visitors get through
			cells.append(mid + across * i)
	sim.command(cid, "build", {"kind": "fence", "cells": cells})


static func _land_options(sim: Sim, cid: int, list: Array, field_gain: float, ore_gain: Dictionary, pressed: Dictionary) -> void:
	var field := _cost(sim, cid, "field")
	var farm := _cost(sim, cid, "farm")
	var drill := _cost(sim, cid, "drill") + 60
	var seen := {}
	for own in sim.claims_of(cid):
		for d in Checks.SIDES:
			var p := own + d
			if seen.has(p) or sim.claim_owner(p.x, p.y) != 0:
				continue
			seen[p] = true
			var cost := sim.claim_cost(cid, p.x, p.y)
			if cost < 0:
				continue
			var s := sim.world.survey(p.x, p.y)
			var bonus := 0.0
			var best := {}
			var plans := []
			var nf := mini(6, s.soil / 6)
			if nf >= 2:
				plans.append({"gain": field_gain * nf, "cost": cost + farm + field * nf})
			for g in Defs.DEPOSITS:
				var nd := mini(3, s[g] / 420)
				if nd > 0:
					plans.append({"gain": ore_gain[g] * nd, "cost": cost + drill * nd})
			if not pressed.is_empty() and s.blocked < 14:
				plans.append({"gain": pressed.gain, "cost": cost + pressed.cost, "power": pressed.power})
			for o: Dictionary in plans:
				if best.is_empty() or o.gain / o.cost > best.gain / best.cost:
					best = o
				bonus += o.gain * 0.1
			if not best.is_empty():
				best.gain += bonus
				best.now = cost
				best.erase("power")
				best["do"] = ["claim", {"cx": p.x, "cy": p.y}]
				list.append(best)


static func _upgrades(sim: Sim, cid: int, info: Dictionary, list: Array, crop: Array) -> void:
	var done := {}
	for bid: int in info.builds:
		var b = sim.state.builds.get(bid)
		if b == null:
			continue
		var key := "%s%s%d" % [b.kind, b.make, b.level]
		if b.level >= 2 or done.has(key) or b.kind in Sim.NO_UPGRADE or Sim.RARE.has(b.kind):
			continue
		done[key] = true
		var gain := 0.0
		match b.kind:
			"field":
				gain = crop[1] * 0.35 if info.harvests < 60.0 / Sim.WORK * sim.fx(cid, "work") * 0.9 else 0.0
			"drill":
				if b.get("spent", false) or sim._ores_left(b) < 150:
					continue
				gain = 60.0 * Sim.dig_speed(b.make, 4) * sells(sim, b.make, 6.0) * Sim.LEVEL_SPEED * sim.fx(cid, "drill")
			"kitchen", "refinery", "factory":
				gain = maxf(0.0, margin(sim, info, b.make, sim.fx(cid, b.kind) * Sim.LEVEL_SPEED))
			"generator":
				gain = 45.0 if sim.state.companies[cid].pow_made < sim.state.companies[cid].pow_used + 2 else 0.0
		if gain > 0.0:
			list.append({"gain": gain, "cost": Sim.upgrade_cost(b), "do": ["upgrade", {"bid": bid}]})


## The best place on our own land, remembered claim by claim until something there changes. (-1,-1) = none.
static func _spot(sim: Sim, cid: int, b: Dictionary, kind: String, good := "") -> Vector2i:
	var key := kind + good
	if not b.spots.has(key):
		b.spots[key] = {}
	var known: Dictionary = b.spots[key]
	var best := Vector2i(-1, -1)
	var top := -INF
	for claim in sim.claims_of(cid):
		var at := sim._ci(claim.x, claim.y)
		if (not known.has(at) or known[at][0] != sim._cver[at]) and sim.looks > 0:      # the rest waits for the next thought
			sim.looks -= 1
			known[at] = [sim._cver[at]] + _spot_in(sim, cid, claim, kind, good)
		if known.has(at) and known[at][2] > top:
			best = known[at][1]
			top = known[at][2]
	return best


static func _spot_in(sim: Sim, cid: int, claim: Vector2i, kind: String, good: String) -> Array:
	var best := Vector2i(-1, -1)
	var top := -INF
	var none := [best, top]
	var land := sim.world.survey(claim.x, claim.y)
	if good != "" and land[good] == 0 or kind == "field" and land.soil == 0:
		return none
	var size: Vector2i = Defs.BUILDS[kind].size
	var home := sim.hq_pos(cid) / Defs.CELL
	var o := claim * Defs.CLAIM
	var near := []                       # for towers: what stands close to this claim
	if kind == "tower":
		var mid := Vector2(o) + Vector2.ONE * Defs.CLAIM * 0.5
		for b: Dictionary in sim.state.builds.values():
			if b.cid == cid and b.kind != "fence" and mid.distance_squared_to(Vector2(b.x, b.y)) < 225.0:
				near.append(Vector3(b.x, b.y, 1.0 if b.kind == "tower" else 0.0))
	for y in range(o.y, o.y + Defs.CLAIM):
		for x in range(o.x, o.x + Defs.CLAIM):
			if sim._occ[y * Defs.MAP.x + x] != 0 or sim.spot_ok(cid, kind, x, y) != "":
				continue
			var s := 0.0
			if kind == "drill":
				for i in 4:
					if sim.world.deposit(x + i % 2, y + i / 2) == good:
						s += 60.0 + sim.ore_left(x + i % 2, y + i / 2) * 0.3
				if s < 120.0:
					continue
			elif kind == "farm":
				for j in range(maxi(0, y - 3), mini(Defs.LAND.y, y + 5)):
					for i in range(maxi(0, x - 3), mini(Defs.MAP.x, x + 5)):
						if sim.world.soil(i, j) > 0.25 and sim._occ[j * Defs.MAP.x + i] == 0 and sim.claim_owner(i / Defs.CLAIM, j / Defs.CLAIM) == cid:
							s += -2.0 if i >= x and j >= y and i < x + 2 and j < y + 2 else 1.0
				if s < 10.0:
					continue
			elif kind == "tower":
				s = _tower_score(near, Vector2(x, y))
			elif kind == "warehouse":          # beside what has the longest way
				for bid: int in sim._far.get(cid, []):
					var d := Vector2(x, y).distance_to(Vector2(sim.state.builds[bid].x, sim.state.builds[bid].y)) * Defs.CELL
					s += 3.0 if d < SimTrucks.NEAR else 0.0
				if s == 0.0:
					s = -Vector2(x, y).distance_to(home) * 0.1
			else:
				# snug against others, off the good ground, near home
				for p in Checks.rim(x, y, size):
					if sim.world.blocked(p.x, p.y) or sim.build_at(p.x, p.y) != 0 or (kind == "field" and sim.world.soil(p.x, p.y) < 0.25):
						s += 1.0
				if kind != "field":
					for j in range(y, y + size.y):
						for i in range(x, x + size.x):
							if sim.world.soil(i, j) > 0.0 or sim.world.rich(i, j) > 0:
								s -= 2.0
					s -= Vector2(x, y).distance_to(home) * 0.1
			if s > top:
				top = s
				best = Vector2i(x, y)
	return [best, top]


## Buildings a tower here would cover that no other tower does.
static func _tower_score(near: Array, at: Vector2) -> float:
	var s := 0.0
	for o: Vector3 in near:
		var d := at.distance_to(Vector2(o.x, o.y))
		if o.z > 0.0:
			s -= maxf(0.0, 9.0 - d)
		elif d < 6.0:
			s += 1.0
	return s


# ---------------------------------------------------------------- running the business

## Keeps plants fed when buying ingredients still pays.
static func _supplies(sim: Sim, cid: int, c: Dictionary, info: Dictionary) -> void:
	for bid: int in info.builds:
		var b = sim.state.builds.get(bid)
		if b == null:
			continue
		if b.get("spent", false) and b.short == "Dug out":
			sim.command(cid, "demolish", {"bid": bid})
			continue
		if c.ai and c.cash < 100.0 and c.profit < 30.0 and b.kind in ["refinery", "factory"] and b.short.begins_with("Needs"):
			sim.command(cid, "demolish", {"bid": bid})      # better scrap than nothing
			return
		if not b.short.begins_with("Needs") or not Defs.RECIPES.has(b.make):
			continue
		var rec: Dictionary = Defs.RECIPES[b.make]
		var cost := 0.0
		for g: String in rec["in"]:
			cost += SimMarket.buy_price(sim, g) * rec["in"][g]
		if cost > sim.state.market[b.make].price * rec.n * 0.92:
			continue
		for g: String in rec["in"]:
			var miss: int = rec["in"][g] * 2 - int(c.stock.get(g, 0))
			if miss > 0 and Defs.trades(g):
				sim.command(cid, "buy", {"good": g, "n": miss})


static func _recipes(sim: Sim, cid: int, info: Dictionary) -> void:
	for bid: int in info.builds:
		var b = sim.state.builds.get(bid)
		if b == null or not b.kind in ["kitchen", "refinery", "factory"] or b.next != "" or Checks.needs_rift(b.make):
			continue
		var speed: float = sim.fx(cid, b.kind)
		var best := best_recipe(sim, info, b.kind, speed)
		if best[0] != b.make and best[1] > margin(sim, info, b.make, speed) * 1.2 + 15.0:
			sim.command(cid, "make", {"bid": bid, "good": best[0]})
			return


static func _paint(sim: Sim, cid: int, info: Dictionary) -> void:
	var crop: String = best_crop(sim, info)[0]
	var n := 0
	for bid: int in info.builds:
		var b = sim.state.builds.get(bid)
		if b != null and b.kind == "field" and b.make != crop and b.next == "" and n < 2:
			sim.command(cid, "make", {"bid": bid, "good": crop})
			n += 1


static func _contracts(sim: Sim, cid: int, c: Dictionary) -> void:
	for d: Dictionary in sim.state.contracts.duplicate():
		var left: int = d.n - int(d.done.get(cid, 0))
		var have := int(c.stock.get(d.good, 0))
		var spite := 0.75                  # taking it from under someone they hate is worth losing money on
		for o: int in d.done:
			if o != cid and c.grudge.get(o, 0.0) >= 40.0:
				spite = 1.1
		if have < left and sim.room(cid, d.good) >= left - have and SimMarket.quote(sim, d.good, left - have) < minf(c.cash, d.pay * spite):
			sim.command(cid, "buy", {"good": d.good, "n": left - have})
		if int(c.stock.get(d.good, 0)) >= left:
			sim.command(cid, "deliver", {"id": d.id, "n": left})
			return


static func _cover_up(sim: Sim, cid: int, c: Dictionary) -> void:
	var want: bool = sim.state.anger > 25.0 and sim.foes != null and c.profit > SimFinance.premium(sim, cid) * 5.0
	if want != c.insured:
		sim.command(cid, "insure", {"on": want})


static func _loans(sim: Sim, cid: int, c: Dictionary, style: Dictionary) -> void:
	if c.owner != 0 and c.cash > SimFinance.free_cost(sim, cid) * 1.2:
		sim.command(cid, "buyout_free", {})
	if c.cash < 150.0 and SimFinance.needy(sim, cid):
		sim.command(cid, "loan", {"amount": SimFinance.RELIEF})
	var due := 0.0
	for l: Dictionary in c.loans.duplicate():
		due += l.left * (l.rate + 0.05)
		if l.missed > 0 or c.cash > l.left * 4.0:
			sim.command(cid, "repay", {"id": l.id, "amount": ceili(l.left)})
	if due > c.cash:                      # raise cash before the bank does it for us
		for of: int in sim.state.companies:
			var n := int(sim.state.companies[of].shares.get(cid, 0))
			if of != cid and n > 0:
				sim.command(cid, "shares_sell", {"of": of, "n": mini(n, 10)})
				return
	for o: Dictionary in c.offers.duplicate():
		if o.rate < SimFinance.rate(sim, cid, o.amount) and SimFinance.debt(c) < c.worth * 0.3:
			sim.command(cid, "accept_loan", {"id": o.id})
			return
	if style.shares > 0.3 and c.cash > 9000.0:
		for to: int in sim.state.companies:
			var o: Dictionary = sim.state.companies[to]
			if to != cid and not o.weak and SimFinance.debt(o) < o.worth * 0.25 and o.offers.is_empty() and o.cash < 1500.0 and o.worth > 6000.0:
				sim.command(cid, "lend", {"to": to, "amount": 2000, "rate": 0.022})
				return


static func _auctions(sim: Sim, cid: int, c: Dictionary) -> void:
	for a: Dictionary in sim.state.auctions:
		var p: PackedStringArray = a.claim.split(",")
		if Defs.region_of(Vector2i(int(p[0]), int(p[1]))).id != Checks.HOME:
			continue                      # they stay in the Lowlands
		var value := float(sim.claim_value(int(p[0]), int(p[1])))
		for b: Dictionary in sim.state.builds.values():
			if b.x / Defs.CLAIM == int(p[0]) and b.y / Defs.CLAIM == int(p[1]):
				value += Sim.invested(b) * 0.7
		var next: int = maxi(a.bid + 10, roundi(a.bid * 1.12))
		if a.by != cid and next < minf(c.cash * 0.6, value * 0.8):
			sim.command(cid, "bid", {"id": a.id, "amount": next})


static func _council(sim: Sim, cid: int, c: Dictionary, info: Dictionary, style: Dictionary) -> void:
	var all: Dictionary = sim.state.companies
	if all.size() < 3:
		return
	var mean := 0.0
	var drills: int = info.count.get("drill", 0)
	for o: Dictionary in all.values():
		mean += o.anger / all.size()
	var v: Dictionary = sim.state.vote
	if not v.is_empty():
		if v.yes.has(cid):
			return
		var yes := false
		match v.effect:
			"drill_cap": yes = drills <= 2 or sim.state.anger > 80.0
			"anger_tax": yes = c.anger < mean
			"holiday": yes = false
		var caller: int = v.yes.keys()[0]
		if sim.hid.gifts[cid].get(caller, 0.0) >= 150.0 + maxf(0.0, c.worth) * 0.02:
			yes = true                    # cash speaks louder
		sim.command(cid, "vote", {"id": v.id, "yes": yes})
	elif sim.state.t > 400.0 and sim.state.t > sim.hid.vote_at and c.cash > 1500.0 and sim.rnd() < style.plot * 0.12:
		if c.anger < mean * 0.7:
			sim.command(cid, "propose", {"effect": "anger_tax"})
		elif drills <= 1:
			sim.command(cid, "propose", {"effect": "drill_cap"})


static func _exchange(sim: Sim, cid: int, c: Dictionary, b: Dictionary, style: Dictionary) -> void:
	var t: float = sim.state.t
	for i in range(c.shorts.size() - 1, -1, -1):
		var s: Dictionary = c.shorts[i]
		var now: float = sim.state.companies[s.on].price
		if now < s.at * 0.82 or now > s.at * 1.25 or t - b.short_t > 150.0:
			sim.command(cid, "cover", {"i": i})
	if t < 240.0:
		return
	var extra := 1.0 + SimFinance.premium_young(t)
	var purse: float = (c.cash - 400.0) * style.shares
	for of: int in sim.state.companies:
		if of == cid:
			continue
		var o: Dictionary = sim.state.companies[of]
		var held := int(o.shares.get(cid, 0))
		var pool := int(o.shares.get(0, 0))
		var need := 51 - held
		# a company in trouble: go for the throat
		if o.weak and held <= 50 and o.owner != cid:
			if pool > 0 and SimFinance.share_cost(sim, of, mini(pool, need)) < c.cash * 0.8:
				sim.command(cid, "shares_buy", {"of": of, "n": mini(pool, need)})
				return
			if pool == 0 and SimFinance.share_cost(sim, of, need) * 1.6 < c.cash * 0.8:
				sim.command(cid, "shares_buy", {"of": of, "n": need})
				return
		if style.short > 0.0 and c.shorts.is_empty() and sim.state.wave.get("cid", 0) == of and sim.state.anger > 25.0 and sim.rnd() < style.short * 0.5 and purse > 200.0:
			var n := clampi(int(purse / o.price), 0, 12)
			if n > 0 and sim.command(cid, "short", {"on": of, "n": n}) == "":
				b.short_t = t
				return
		var fair := maxf(1.0, (o.worth + o.profit * 8.0) / 100.0)
		if pool > 0 and o.profit > 100.0 and o.price * extra < fair * 1.35:
			var n := mini(5, pool)
			if SimFinance.share_cost(sim, of, n) < purse:
				sim.command(cid, "shares_buy", {"of": of, "n": n})
				return
		elif held > 0 and held <= 50 and o.price > fair * 1.6:
			sim.command(cid, "shares_sell", {"of": of, "n": mini(held, 5)})
			return
