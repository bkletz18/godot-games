class_name Checks
extends RefCounted
## What is allowed on the land. Needs only a state (or a guest's copy) and the World, and the host's Sim uses the same code.
## occ (cell -> building id) and land (claim -> company) are lookup tables the Sim already has; leave them out elsewhere.

const SIDES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const HOME := "farm"                  # the region where companies start
const OUTPOST_FROM := 4               # plots a company needs before it may buy one away from its own
const OUTPOST_COST := 1.6
const CAMP_NEAR := 22.0               # a siege camp stands this far from the lair at least, in metres
const CAMP_FAR := 60.0                # and at most
const CAMP_GROUND := 16.0             # round a camp the open ground counts as the company's for these:
const ON_CAMP: Array[String] = ["tower", "fence", "barracks", "mortar", "warp_pad"]


## "" = fine, otherwise the reason to show.
static func can_build(state: Dictionary, world: World, cid: int, kind: String, x: int, y: int) -> String:
	if not state.companies.has(cid):
		return "No such company"
	if not Defs.BUILDS.has(kind) or kind == "hq":
		return "You can't build that"
	var no := spot(state, world, cid, kind, x, y, occupied(state), owners(state))
	return no if no != "" else afford(state, cid, build_cost(state, cid, kind))


static func can_claim(state: Dictionary, world: World, cid: int, cx: int, cy: int) -> String:
	if not state.companies.has(cid):
		return "No such company"
	var no := claim_free(state, cid, cx, cy)
	return no if no != "" else afford(state, cid, claim_cost(state, world, cid, cx, cy))


## -1 = it can't be bought by this company. Cash doesn't matter here.
static func claim_cost(state: Dictionary, world: World, cid: int, cx: int, cy: int) -> int:
	if claim_free(state, cid, cx, cy) != "":
		return -1
	var own: int = state.claims.values().count(cid)
	return roundi(claim_value(world, cx, cy) * pow(1.25, maxi(0, own - 1)) * (OUTPOST_COST if is_outpost(state, cid, cx, cy) else 1.0) / 10.0) * 10


## What the land itself is worth, before the "you already own a lot" surcharge.
static func claim_value(world: World, cx: int, cy: int) -> int:
	var at := Vector2i(cx, cy)
	if not claim_ok(cx, cy) or not Defs.region_of(at).open:
		return 0
	if not world.values.has(at):
		var s := world.survey(cx, cy)
		var ore := 0.0
		for g in Defs.DEPOSITS:
			ore += s[g] * SimMarket.base(g)
		world.values[at] = roundi((220.0 + s.soil * 5.0 + ore * 0.012 - s.blocked * 4.0) / 10.0) * 10
	return world.values[at]


static func claim_ok(cx: int, cy: int) -> bool:
	return cx >= 0 and cy >= 0 and cx < Defs.CLAIMS.x and cy < Defs.CLAIMS.y


static func claim_free(state: Dictionary, cid: int, cx: int, cy: int) -> String:
	if not claim_ok(cx, cy):
		return "That's off the map"
	if Vector2i(cx, cy) == Defs.PORTAL_CLAIM:
		return "Nobody can own the portal"
	if Vector2i(cx, cy) == World.lair_claim("hills"):
		return "Nobody can own the Warden's lair"
	if Sim.Raid.keeps(state, cx, cy):
		return "The ground of the ore depot is kept for your mortar"
	var region := Defs.region_of(Vector2i(cx, cy))
	if not region.open:
		return "Nobody can get into %s yet" % region.title.replace("The ", "the ")
	if region.id != HOME and state.companies.get(cid, {}).get("ai", false):
		return "They stay in the Lowlands"
	var who: int = state.claims.get("%d,%d" % [cx, cy], 0)
	if who == cid:
		return "You already own this"
	if who != 0:
		return "%s owns this" % state.companies[who].name
	if region.id != HOME and nest_by(state, cx, cy) != 0:
		return "Creatures nest there. Destroy the nest first"
	if touches(state, cid, cx, cy):
		return ""
	if region.id == HOME:
		return "It has to touch land you own"
	var had := String(state.companies[cid].get("outpost", ""))
	if had != "" and state.claims.get(had, 0) == cid:
		return "You already have an outpost. This has to touch land you own"
	if state.claims.values().count(cid) < OUTPOST_FROM:
		return "An outpost takes a company with %d plots" % OUTPOST_FROM
	return ""


static func touches(state: Dictionary, cid: int, cx: int, cy: int) -> bool:
	for d in SIDES:
		if state.claims.get("%d,%d" % [cx + d.x, cy + d.y], 0) == cid:
			return true
	return false


## Would this be the one plot a company may buy away from its own land? For showing it: claim_free says whether it may.
static func is_outpost(state: Dictionary, cid: int, cx: int, cy: int) -> bool:
	return claim_ok(cx, cy) and Defs.region_of(Vector2i(cx, cy)).id != HOME and not touches(state, cid, cx, cy)


## The living nest on this plot or right beside it, 0 = none.
static func nest_by(state: Dictionary, cx: int, cy: int) -> int:
	for id: int in state.get("nests", {}):
		var n: Dictionary = state.nests[id]
		if n.hp > 0.0 and absi(int(n.x / Defs.CELL) / Defs.CLAIM - cx) <= 1 and absi(int(n.y / Defs.CELL) / Defs.CLAIM - cy) <= 1:
			return id
	return 0


## What this company pays for a building, after its procurement skill.
static func build_cost(state: Dictionary, cid: int, kind: String) -> int:
	if int(state.companies.get(cid, {}).get("free", {}).get(kind, 0)) > 0:      # handed over for nothing (the tutorial's factory)
		return 0
	return roundi(Defs.BUILDS[kind].cost * (1.0 + skill(state, cid, "build_cost")))


## What a company's skills add up to for one thing (see Gear.SKILLS). 0 when it has none.
## Together skills belong to the players (SkillTree): the best one at the table counts for the company.
static func skill(state: Dictionary, cid: int, what: String) -> float:
	if Sim.together(state):
		var best := 0.0
		for pid: int in Sim.crew(state, cid):
			var n := Gear.stat(state.players[pid].get("skills", {}), what)
			if absf(n) > absf(best):
				best = n
		return best
	var c = state.companies.get(cid)
	return Gear.stat(c.get("skills", {}), what) if c != null else 0.0


static func afford(state: Dictionary, cid: int, cost: float) -> String:
	var need: float = cost - state.companies[cid].cash
	return "You need %s more" % Defs.fmt(ceilf(need)) if need > 0.0 else ""


## Everything about a building spot except the money.
const FARM_REACH := 3                 # free squares there may be between a field and its farm, or the next field


static func spot(state: Dictionary, world: World, cid: int, kind: String, x: int, y: int, occ: PackedInt32Array, land: PackedInt32Array) -> String:
	var def: Dictionary = Defs.BUILDS[kind]
	var size: Vector2i = def.size
	var w := Defs.MAP.x
	if x < 0 or y < 0 or x + size.x > w or y + size.y > Defs.LAND.y:
		return "That's off the map"
	if Defs.BUILD_CHAPTER.has(kind) and SimStory.build_open(state, cid, kind) != "":
		return SimStory.build_open(state, cid, kind)
	if kind == "exchange" and SimGrowth.has_build(state, cid, kind):
		return "One trading tower is all a company may have"
	var mid := (Vector2(x, y) + Vector2(size) * 0.5) * Defs.CELL
	if World.in_lair(mid, Defs.CELL):
		return "That is the Warden's lair"
	if World.by_anchor(mid):
		return "The ground stirs here. Nothing holds on it"
	var camp := Vector2.INF               # where this company's siege camp stands
	if (kind == "camp" or kind == "mortar" or kind == Sim.Warp.KIND) and not Sim.together(state):
		return "You can't build that"
	if Sim.together(state) and (kind == "camp" or kind in ON_CAMP):
		camp = camp_at(state, cid)
	if kind == "camp":
		if camp != Vector2.INF:
			return "One siege camp at a time"
		if state.get("regions", {}).get("hills", {}).get("held", "") != "boss":
			return "The Iron Hills are yours. There is nothing left to besiege"
		var far := mid.distance_to(World.lair("hills"))
		if far < CAMP_NEAR:
			return "Too close to the lair. Stay %d m away" % int(CAMP_NEAR)
		if far > CAMP_FAR:
			return "Too far from the lair: within %d m of it" % int(CAMP_FAR)
		if Sim.Raid.camp_no(state, mid) != "":
			return Sim.Raid.camp_no(state, mid)
	elif kind == "mortar" and camp != Vector2.INF and mid.distance_to(camp) > CAMP_GROUND:
		return "Mortars stand within %d m of your siege camp" % int(CAMP_GROUND)
	elif kind == "mortar" and camp == Vector2.INF and Sim.Raid.mortar_no(state, mid) != "":
		return Sim.Raid.mortar_no(state, mid)      # 5.12: before there is a camp, for the raid on the ore depot
	elif kind == "mortar" and SimGrowth.has_build(state, cid, "mortar"):
		return "One mortar per camp. Upgrade the one you have"
	elif kind == Sim.Warp.KIND:
		if camp == Vector2.INF:
			return "Set a siege camp first. The warp pad goes beside it"
		if mid.distance_to(camp) > CAMP_GROUND:
			return "A warp pad stands within %d m of your siege camp" % int(CAMP_GROUND)
		if Sim.Warp.one(state, cid, camp) != "":
			return Sim.Warp.one(state, cid, camp)
	if Sim.Raid.in_way(state, Rect2i(x, y, size.x, size.y)):
		return "The ore depot stands here"
	var loose: bool = kind == "mortar" and camp == Vector2.INF and Defs.region_at(Vector2i(x, y)).get("id", "") == "hills"
	var ore := false
	for j in range(y, y + size.y):
		for i in range(x, x + size.x):
			var owner := land[(j / Defs.CLAIM) * Defs.CLAIMS.x + i / Defs.CLAIM]
			if kind == "camp":
				if owner != 0:
					return "A camp goes on open ground that nobody owns"
				if Defs.region_at(Vector2i(i, j)).get("id", "") != "hills":
					return "Siege camps belong in the Iron Hills"
			elif owner != cid and not (owner == 0 and loose) and not (owner == 0 and camp != Vector2.INF and kind in ON_CAMP and mid.distance_to(camp) <= CAMP_GROUND):
				return "You don't own this land"
			if occ[j * w + i] != 0:
				return "Something already stands here"
			if world.blocked(i, j):
				return "Rock or water is in the way"
			if world.steep(i, j):
				return "Too steep to build on"
			if world.way_up(i, j):
				return "Keep the way up the ramp clear"
			if kind != "field" and i % Defs.CLAIM >= 2 and i % Defs.CLAIM <= 4 and j % Defs.CLAIM >= 5 and j % Defs.CLAIM <= 6:
				var home := occ[(j / Defs.CLAIM * Defs.CLAIM + 3) * w + i / Defs.CLAIM * Defs.CLAIM + 3]
				if home != 0 and state.builds[home].kind == "hq":
					return "Keep the door of your headquarters clear"
			if def.on == "soil" and world.soil(i, j) < 0.25:
				return "Fields need fertile soil"
			if def.on == "deposit" and ore_left(state, world, i, j) > 0:
				ore = true
	if def.on == "deposit" and not ore:
		return "Drills go on a deposit"
	if kind == "field":
		var r := Rect2i(x, y, size.x, size.y).grow(FARM_REACH).intersection(Rect2i(Vector2i.ZERO, Defs.MAP))
		var last := 0
		for j in range(r.position.y, r.end.y):
			for i in range(r.position.x, r.end.x):
				var o := occ[j * w + i]
				if o == 0 or o == last:
					continue
				last = o
				var b: Dictionary = state.builds[o]
				if b.cid == cid and (b.kind == "farm" or (b.kind == "field" and b.farm)):
					return ""
		return "Too far from your farm. Plant within %d squares of it, or of another field" % FARM_REACH
	return ""


## The middle of this company's siege camp in metres, INF without one. Works on a guest's state.
static func camp_at(state: Dictionary, cid: int) -> Vector2:
	for b: Dictionary in state.builds.values():
		if b.kind == "camp" and b.cid == cid:
			return Sim.build_pos(b)
	return Vector2.INF


static func camp_bid(state: Dictionary, cid: int) -> int:
	for bid: int in state.builds:
		if state.builds[bid].kind == "camp" and state.builds[bid].cid == cid:
			return bid
	return 0


static func ore_left(state: Dictionary, world: World, x: int, y: int) -> int:
	var n := world.rich(x, y)
	return n if n == 0 or state.left.is_empty() else state.left.get("%d,%d" % [x, y], n)


## The cells around a building, without the corners.
static func rim(x: int, y: int, size: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in size.x:
		out.append(Vector2i(x + i, y - 1))
		out.append(Vector2i(x + i, y + size.y))
	for j in size.y:
		out.append(Vector2i(x - 1, y + j))
		out.append(Vector2i(x + size.x, y + j))
	return out


static func occupied(state: Dictionary) -> PackedInt32Array:
	var occ := PackedInt32Array()
	occ.resize(Defs.MAP.x * Defs.MAP.y)
	for bid: int in state.builds:
		var b: Dictionary = state.builds[bid]
		var size: Vector2i = Defs.BUILDS[b.kind].size
		for j in size.y:
			for i in size.x:
				occ[(b.y + j) * Defs.MAP.x + b.x + i] = bid
	return occ


static func owners(state: Dictionary) -> PackedInt32Array:
	var land := PackedInt32Array()
	land.resize(Defs.CLAIMS.x * Defs.CLAIMS.y)
	for key: String in state.claims:
		var p := key.split(",")
		land[int(p[1]) * Defs.CLAIMS.x + int(p[0])] = state.claims[key]
	return land


# ---------------------------------------------------------------- what a spot is worth. All of it works on a guest's copy.

## The going price of a good for this company, after its own bonuses.
static func price(state: Dictionary, cid: int, good: String) -> float:
	return state.market[good].price * SimMarket.sell_rate(state, cid)


## Does this company make the good, or have a pile of it?
static func has_input(state: Dictionary, cid: int, good: String, n := 1) -> bool:
	if int(state.companies[cid].stock.get(good, 0)) >= n * 5:
		return true
	for b: Dictionary in state.builds.values():
		if b.cid == cid and b.make == good and b.on:
			return true
	return false


## Money from one batch at today's prices. Ingredients you make cost what they would have sold for, the rest what the market asks.
static func batch(state: Dictionary, cid: int, good: String) -> float:
	var rec: Dictionary = Defs.RECIPES[good]
	var sum: float = rec.n * price(state, cid, good)
	for g: String in rec["in"]:
		sum -= rec["in"][g] * (price(state, cid, g) if has_input(state, cid, g, rec["in"][g]) else state.market[g].price * SimMarket.SPREAD)
	return sum


## Does a recipe take something only the Rift has?
static func needs_rift(good: String) -> bool:
	return Defs.RECIPES[good]["in"].keys().any(func(g: String) -> bool: return not Defs.trades(g))


static func has_rift_goods(state: Dictionary, cid: int, good: String) -> bool:
	var need: Dictionary = Defs.RECIPES[good]["in"]
	return need.keys().all(func(g: String) -> bool: return Defs.trades(g) or int(state.companies[cid].stock.get(g, 0)) >= need[g] * 3)


## What a new plant starts on: the best earner, preferring ones whose ingredients the company has.
static func first_recipe(state: Dictionary, cid: int, kind: String) -> String:
	var best := ""
	var top := -INF
	for good: String in Defs.RECIPES:
		if Defs.RECIPES[good].at != kind or good == "ammo" or Defs.for_siege(good) or (needs_rift(good) and not has_rift_goods(state, cid, good)):       # ammo is for your own guns: its price drops fast
			continue
		var s: float = batch(state, cid, good) / Defs.RECIPES[good].time
		var miss := 0
		for g: String in Defs.RECIPES[good]["in"]:
			miss += 0 if has_input(state, cid, g, Defs.RECIPES[good]["in"][g]) else 1
		s = s / (1.0 + miss) if s > 0.0 else s * (1.0 + miss)
		if s > top:
			top = s
			best = good
	return best


## Everything the two functions below need to know about a company, worked out once.
static func _facts(state: Dictionary, world: World, cid: int, kind: String) -> Dictionary:
	var c: Dictionary = state.companies[cid]
	var needs := maxi(0, -int(Defs.BUILDS[kind].power))
	if kind == "fence":
		var n := 0
		for b: Dictionary in state.builds.values():
			n += 1 if b.cid == cid and b.kind == "fence" and b.on else 0
		needs = 1 if n % 4 == 0 else 0
	var f := {"state": state, "world": world, "cid": cid, "occ": occupied(state), "land": owners(state), "more": needs,
		"power": minf(1.0, c.pow_made / maxf(1.0, c.pow_used + needs)), "fx": Sim.speeds(state, cid, needs), "at": [], "towers": [], "domes": [], "harvests": 0.0, "make": ""}
	for b: Dictionary in state.builds.values():
		if b.cid != cid or b.kind == "fence":
			continue
		match b.kind:
			"tower":
				f.towers.append([Sim.build_pos(b), SimAnger.RANGE + 2.0 * b.level])
			"shield":
				f.domes.append(Sim.build_pos(b))
			"field":
				f.harvests += 60.0 * f.fx.field * Sim.soil_speed(Sim.soil_under(world, b.x, b.y)) * (1.0 + Sim.LEVEL_SPEED * b.level) / Defs.CROPS[b.make] if b.farm else 0.0
		f.at.append([Sim.build_pos(b), Sim.invested(b) + (4000.0 if b.kind == "hq" else 0.0)])
	if kind in ["kitchen", "refinery", "factory"]:
		f.make = first_recipe(state, cid, kind)
	return f


## The ore a drill here would dig: {"ore","cells","left","rate" units a minute,"cash" a minute}. {} without ore.
static func _drill(f: Dictionary, x: int, y: int) -> Dictionary:
	var sums := {}
	var cells := {}
	for i in 4:
		var g: String = f.world.deposit(x + i % 2, y + i / 2)
		var n := ore_left(f.state, f.world, x + i % 2, y + i / 2) if g != "" else 0
		if n > 0:
			sums[g] = sums.get(g, 0) + n
			cells[g] = cells.get(g, 0) + 1
	var best := ""
	for g: String in sums:
		if best == "" or sums[g] > sums[best]:
			best = g
	if best == "":
		return {}
	var rate: float = 60.0 * f.fx.drill * Sim.dig_speed(best, cells[best])
	return {"ore": best, "cells": cells[best], "left": sums[best], "rate": rate, "cash": rate * price(f.state, f.cid, best)}


static func _field(f: Dictionary, x: int, y: int) -> Dictionary:
	var crop := "wheat"
	for p in rim(x, y, Vector2i(2, 2)):
		var b = f.state.builds.get(f.occ[p.y * Defs.MAP.x + p.x]) if World.inside(p.x, p.y) else null
		if b != null and b.cid == f.cid and b.kind == "field":
			crop = b.next if b.next != "" else b.make
	var soil: float = Sim.soil_under(f.world, x, y)
	var runs: float = 60.0 * f.fx.field * Sim.soil_speed(soil) / Defs.CROPS[crop]
	var hands: float = 60.0 / Sim.WORK * f.fx.work
	var share := clampf((hands - f.harvests) / runs, 0.0, 1.0) if runs > 0.0 else 1.0
	return {"crop": crop, "soil": soil, "share": share, "cash": runs * share * Sim.YIELD[crop] * price(f.state, f.cid, crop)}


## Fertile, free, own cells close enough for a farm's fields.
static func _ground(f: Dictionary, x: int, y: int) -> int:
	var n := 0
	for j in range(maxi(0, y - 4), mini(Defs.LAND.y, y + 6)):
		for i in range(maxi(0, x - 4), mini(Defs.MAP.x, x + 6)):
			if (i < x or j < y or i > x + 1 or j > y + 1) and f.world.soil(i, j) >= 0.25 and f.occ[j * Defs.MAP.x + i] == 0 and f.land[(j / Defs.CLAIM) * Defs.CLAIMS.x + i / Defs.CLAIM] == f.cid:
				n += 1
	return n


## Buildings within r metres that nothing in "had" covers yet, and what they cost.
static func _covers(f: Dictionary, at: Vector2, r: float, had: Array) -> Array:
	var n := 0
	var value := 0.0
	for b: Array in f.at:
		if at.distance_to(b[0]) > r:
			continue
		var safe := false
		for h in had:
			if h is Array and h[0].distance_to(b[0]) <= h[1] or h is Vector2 and h.distance_to(b[0]) <= r:
				safe = true
				break
		n += 0 if safe else 1
		value += 0.0 if safe else b[1]
	return [n, value]


## 0..1 for one allowed spot.
static func _good(f: Dictionary, kind: String, x: int, y: int) -> float:
	var size: Vector2i = Defs.BUILDS[kind].size
	var at := (Vector2(x, y) + Vector2(size) * 0.5) * Defs.CELL
	match kind:
		"drill":
			var d := _drill(f, x, y)
			if d.is_empty():
				return 0.0
			return clampf(d.cash / maxf(0.1, f.power) / 130.0, 0.05, 1.0) * clampf(d.left / 200.0, 0.2, 1.0)
		"field":
			return clampf(inverse_lerp(0.25, 0.95, Sim.soil_under(f.world, x, y)), 0.05, 1.0)
		"farm":
			return clampf(_ground(f, x, y) / 32.0, 0.0, 1.0)
		"tower":
			return clampf(_covers(f, at, SimAnger.RANGE, f.towers)[0] / 8.0, 0.0, 1.0)
		"shield":
			return clampf(_covers(f, at, Sim.DOME, f.domes)[1] / 12000.0, 0.0, 1.0)
		"fence":
			# a line belongs a few metres out, on the side the creatures come from
			var near := INF
			var from := Vector2.ZERO
			for b: Array in f.at:
				if at.distance_to(b[0]) < near:
					near = at.distance_to(b[0])
					from = b[0]
			var portal := (Vector2(Defs.PORTAL_CLAIM) + Vector2.ONE * 0.5) * Defs.CLAIM * Defs.CELL
			return clampf((0.5 + 0.5 * (at - from).normalized().dot((portal - from).normalized())) * (1.0 - absf(near - 7.0) / 9.0), 0.0, 1.0)
	# everything else: don't waste good ground, and stay close to the rest
	var s := 0.75
	for j in range(y, y + size.y):
		for i in range(x, x + size.x):
			s -= 0.12 if f.world.soil(i, j) >= 0.25 or ore_left(f.state, f.world, i, j) > 0 else 0.0
	for p in rim(x, y, size):
		if f.world.blocked(p.x, p.y) or f.occ[p.y * Defs.MAP.x + p.x] != 0:
			s += 0.04
	return clampf(s, 0.05, 1.0)


static func _and(names: Array) -> String:
	return names[0] if names.size() == 1 else ", ".join(names.slice(0, -1)) + " and " + names[-1]


## What would happen here: {"ok","why" it isn't allowed,"line" to show,"good" 0..1}. The money is today's prices after ingredients, at the speed your power allows.
static func spot_info(state: Dictionary, world: World, cid: int, kind: String, x: int, y: int) -> Dictionary:
	if not state.companies.has(cid) or not Defs.BUILDS.has(kind) or kind == "hq":
		return {"ok": false, "why": "You can't build that", "line": "", "good": 0.0}
	var f := _facts(state, world, cid, kind)
	var no := spot(state, world, cid, kind, x, y, f.occ, f.land)
	if no != "":
		return {"ok": false, "why": no, "line": "", "good": 0.0}
	var c: Dictionary = state.companies[cid]
	var def: Dictionary = Defs.BUILDS[kind]
	var at := (Vector2(x, y) + Vector2(def.size) * 0.5) * Defs.CELL
	var line := ""
	match kind:
		"drill":
			var d := _drill(f, x, y)
			line = "Digs %s, %d%% of full speed, about %s a minute. %s units left" % [Defs.GOODS[d.ore].title.to_lower(), roundi((0.4 + 0.15 * d.cells) * 100.0), Defs.fmt(d.cash), Defs.fmt(d.left).substr(1)]
		"field":
			var d := _field(f, x, y)
			line = "Grows %s in %s soil, about %s a minute" % [Defs.GOODS[d.crop].title.to_lower(), "rich" if d.soil > 0.75 else ("good" if d.soil > 0.55 else "poor"), Defs.fmt(d.cash)]
			if d.share < 0.95:
				line += ". Your %s can't keep up with more fields" % ("staff" if c.machine == 0 else Defs.MACHINES[c.machine].title.to_lower())
			elif not c.robots:
				line += " while you stay near"
		"farm":
			var n := _ground(f, x, y) / 4
			line = "Room for about %d fields around it" % n if n > 0 else "No fertile soil of yours close by"
		"kitchen", "refinery", "factory":
			var rec: Dictionary = Defs.RECIPES[f.make]
			var cash: float = 60.0 / rec.time * f.fx[kind] * batch(state, cid, f.make)
			var have := []
			var miss := []
			for g: String in rec["in"]:
				(have if has_input(state, cid, g, rec["in"][g]) else miss).append(Defs.GOODS[g].title.to_lower())
			line = "Makes %s, " % Defs.GOODS[f.make].title.to_lower() + ("about %s a minute after ingredients" % Defs.fmt(cash) if cash > 0.0 else "at a loss with today's prices")
			line += ". You have the ingredients" if miss.is_empty() else ". You have no %s: make it or buy it" % _and(miss).replace(" and ", " or ")
		"generator", "reactor":
			var spare: int = c.pow_made - c.pow_used
			line = "Adds %d power. You %s now" % [def.power, "have %d to spare" % spare if spare >= 0 else "are %d short" % -spare]
			if kind == "reactor":
				line += ". You have %d crystal, and it burns 10 a minute" % int(c.stock.get("crystal", 0))
		"tower":
			var n: int = _covers(f, at, SimAnger.RANGE, [])[0]
			var fresh: int = _covers(f, at, SimAnger.RANGE, f.towers)[0]
			line = "Covers %d building%s, %d of them not covered yet" % [n, "" if n == 1 else "s", fresh]
		"shield":
			line = "Protects %d buildings" % _covers(f, at, Sim.DOME, [])[0]
		"fence":
			line = "Shocks whatever touches it while you have power"
		_:
			line = def.about
	if kind in SimTrucks.PRODUCERS and not SimTrucks.is_near(state, cid, kind, x, y):
		line += ". Too far from storage: trucks will carry the goods"
	if f.more > 0 and f.power < 0.995:
		line += ". Not enough power: everything would run at %d%%" % roundi(f.power * 100.0)
	no = afford(state, cid, build_cost(state, cid, kind))
	return {"ok": no == "", "why": no, "line": line, "good": _good(f, kind, x, y)}


## Every allowed top-left corner on this company's land with how good it is, and for drills, farms and fields the free plots next door that are worth claiming.
## The same answers as spot() and _good(), but worked out for all cells at once: a big company has thousands. test/sim_check.gd compares the two.
static func help_cells(state: Dictionary, world: World, cid: int, kind: String) -> Array:
	var out := []
	if not state.companies.has(cid) or not Defs.BUILDS.has(kind) or kind == "hq":
		return out
	var f := _facts(state, world, cid, kind)
	if kind == "camp" or kind == "mortar" or (kind in ON_CAMP and Sim.together(state)):
		_help_camp(f, kind, out)
		if kind == "camp" or kind == "mortar" or kind == Sim.Warp.KIND:
			return out
	var own: Array[Vector2i] = []
	for i in f.land.size():
		if f.land[i] == cid:
			own.append(Vector2i(i % Defs.CLAIMS.x, i / Defs.CLAIMS.x))
	if (not Defs.BUILD_CHAPTER.has(kind) or SimStory.build_open(state, cid, kind) == "") and not (kind == "exchange" and SimGrowth.has_build(state, cid, kind)):
		_help_spots(f, kind, own, out)
		var lair := World.lair_claim("hills")
		if own.any(func(c: Vector2i) -> bool: return maxi(absi(c.x - lair.x), absi(c.y - lair.y)) <= 1):      # land beside the lair: the arena itself stays free
			var half := Vector2(Defs.BUILDS[kind].size) * 0.5
			out = out.filter(func(e: Dictionary) -> bool: return e.get("land", false) or not World.in_lair((Vector2(e.x, e.y) + half) * Defs.CELL, Defs.CELL))
	var edge := {}
	for claim in own:
		for d in SIDES:
			edge[claim + d] = true
	if not kind in ["drill", "farm", "field"]:
		return out
	for p: Vector2i in edge:
		var cost := claim_cost(state, world, cid, p.x, p.y)
		if cost < 0:
			continue
		var s := world.survey(p.x, p.y)
		if kind == "drill":
			var best := ""
			var value := 0.0
			for g in Defs.DEPOSITS:
				var v: float = minf(s[g], 1200.0) * Sim.ORE_SPEED[g] * price(state, cid, g)
				if s[g] >= 250 and v > value:
					value = v
					best = g
			if best != "":
				out.append({"land": true, "cx": p.x, "cy": p.y, "good": clampf(value / 14000.0, 0.1, 1.0), "text": "%s, %s units. %s" % [Defs.GOODS[best].title, Defs.fmt(s[best]).substr(1), Defs.fmt(cost)]})
		elif s.soil >= 14:
			out.append({"land": true, "cx": p.x, "cy": p.y, "good": clampf(s.soil / 44.0, 0.1, 1.0), "text": "Fertile soil for %d fields. %s" % [s.soil / 5, Defs.fmt(cost)]})
	return out


## Spots for a siege camp (the ring round the lair), or on the open ground round the camp for what may stand there.
static func _help_camp(f: Dictionary, kind: String, out: Array) -> void:
	if not Sim.together(f.state):
		return
	var camp := camp_at(f.state, f.cid)
	var lair := World.lair("hills")
	var mid := lair if kind == "camp" else camp
	var loose: bool = kind == "mortar" and camp == Vector2.INF
	if loose:                             # 5.12: a mortar for the raid stands in range of the ore depot
		mid = Sim.Raid.middle(f.state)
	if mid == Vector2.INF:
		return
	var far := CAMP_FAR if kind == "camp" else (SimSiege.MORTAR_RANGE if loose else CAMP_GROUND)
	var lo := Vector2i(((mid - Vector2.ONE * far) / Defs.CELL).floor()) - Vector2i.ONE
	var hi := Vector2i(((mid + Vector2.ONE * far) / Defs.CELL).ceil())
	for y in range(maxi(0, lo.y), mini(Defs.LAND.y, hi.y)):
		for x in range(maxi(0, lo.x), mini(Defs.MAP.x, hi.x)):
			if f.land[(y / Defs.CLAIM) * Defs.CLAIMS.x + x / Defs.CLAIM] != 0 or f.occ[y * Defs.MAP.x + x] != 0 or f.world.blocked(x, y):
				continue                  # own land is listed by the caller
			if spot(f.state, f.world, f.cid, kind, x, y, f.occ, f.land) != "":
				continue
			var at := (Vector2(x, y) + Vector2(Defs.BUILDS[kind].size) * 0.5) * Defs.CELL
			# a camp: nearer the lair is a shorter walk back into the fight. The rest: nearer the lair covers more of it
			out.append({"x": x, "y": y, "good": clampf(inverse_lerp(CAMP_FAR, CAMP_NEAR, at.distance_to(lair)), 0.1, 1.0)})


static func _help_spots(f: Dictionary, kind: String, own: Array[Vector2i], out: Array) -> void:
	var world: World = f.world
	var occ: PackedInt32Array = f.occ
	var soil := world._soil
	var rich := world._rich
	var hard := world._block
	var steep := world._steep
	var left: Dictionary = f.state.left
	var w := Defs.MAP.x
	var c := Defs.CLAIM
	var size: Vector2i = Defs.BUILDS[kind].size
	# how many free cells in a row start at each cell. A row of the building fits where that is at least its width
	var run := PackedByteArray()
	run.resize(occ.size())
	for k in range(own.size() - 1, -1, -1):       # east to west, so a run goes on into the next claim
		var o := own[k] * c
		var home: bool = kind != "field" and occ[(o.y + 3) * w + o.x + 3] != 0 and f.state.builds[occ[(o.y + 3) * w + o.x + 3]].kind == "hq"
		for y in range(o.y, o.y + c):
			for i in range(y * w + o.x + c - 1, y * w + o.x - 1, -1):
				if occ[i] == 0 and hard[i] == 0 and steep[i] == 0 and not (home and y - o.y >= 5 and y - o.y <= 6 and i % c >= 2 and i % c <= 4) and (kind != "field" or soil[i] >= 0.25):
					run[i] = mini(8, run[i + 1] + 1) if i % w < w - 1 else 1
	var reach := {}                               # corners from which a field touches a farm or a field that has one
	if kind == "field":
		for b: Dictionary in f.state.builds.values():
			if b.cid == f.cid and (b.kind == "farm" or (b.kind == "field" and b.farm)):
				for y in range(b.y - FARM_REACH - 1, b.y + 2 + FARM_REACH):
					for x in range(b.x - FARM_REACH - 1, b.x + 2 + FARM_REACH):
						reach[y * w + x] = true
	var sums := PackedInt32Array()                # fertile, free, own cells above and left of a place, for farms
	var box := Rect2i()
	if kind == "farm":
		for claim in own:
			box = Rect2i(claim * c, Vector2i(c, c)) if box.size == Vector2i.ZERO else box.merge(Rect2i(claim * c, Vector2i(c, c)))
		box.size += Vector2i.ONE
		sums.resize(box.size.x * box.size.y)
		for y in range(1, box.size.y):
			var row := 0
			for x in range(1, box.size.x):
				var i := (box.position.y + y - 1) * w + box.position.x + x - 1
				if soil[i] >= 0.25 and occ[i] == 0 and f.land[(i / w / c) * Defs.CLAIMS.x + i % w / c] == f.cid:
					row += 1
				sums[y * box.size.x + x] = sums[(y - 1) * box.size.x + x] + row
	var bare: Array = f.at                        # buildings a new tower or dome would be the first to cover
	var range_of := SimAnger.RANGE if kind == "tower" else Sim.DOME
	if kind in ["tower", "shield"]:
		var had: Array = f.towers if kind == "tower" else f.domes
		bare = bare.filter(func(b: Array) -> bool: return not had.any(func(h: Variant) -> bool: return h[0].distance_to(b[0]) <= h[1] if h is Array else h.distance_to(b[0]) <= range_of))
	var portal := (Vector2(Defs.PORTAL_CLAIM) + Vector2.ONE * 0.5) * Defs.CLAIM * Defs.CELL
	var half := Vector2(size) * 0.5
	for claim in own:
		var o := claim * c
		var near: Array = bare
		if kind in ["tower", "shield", "fence"]:  # only what can matter anywhere in this claim
			var mid := (Vector2(o) + Vector2.ONE * c * 0.5) * Defs.CELL
			var far := range_of
			if kind == "fence":
				far = INF
				for b: Array in f.at:
					far = minf(far, mid.distance_to(b[0]) + 12.0)
			near = bare.filter(func(b: Array) -> bool: return mid.distance_to(b[0]) < far + 14.0)
		for y in range(o.y, o.y + c):
			for x in range(o.x, o.x + c):
				var i := y * w + x
				if run[i] < size.x or size.y > 1 and run[i + w] < size.x or size.y > 2 and run[i + w * 2] < size.x:
					continue
				var good := 0.0
				match kind:
					"drill":
						if rich[i] + rich[i + 1] + rich[i + w] + rich[i + w + 1] == 0:
							continue
						good = _good(f, kind, x, y)
						if good <= 0.0:
							continue
					"field":
						if not reach.has(i):
							continue
						good = clampf(inverse_lerp(0.25, 0.95, (soil[i] + soil[i + 1] + soil[i + w] + soil[i + w + 1]) * 0.25), 0.05, 1.0)
					"farm":
						var x0 := maxi(0, x - 4 - box.position.x)
						var y0 := maxi(0, y - 4 - box.position.y) * box.size.x
						var x1 := mini(box.size.x - 1, x + 6 - box.position.x)
						var y1 := mini(box.size.y - 1, y + 6 - box.position.y) * box.size.x
						var n := sums[y1 + x1] - sums[y0 + x1] - sums[y1 + x0] + sums[y0 + x0]
						for j: int in [i, i + 1, i + w, i + w + 1]:
							n -= 1 if soil[j] >= 0.25 else 0
						good = clampf(n / 32.0, 0.0, 1.0)
					"tower":
						var at := (Vector2(x, y) + half) * Defs.CELL
						for b: Array in near:
							if at.distance_to(b[0]) <= range_of:
								good += 0.125
								if good >= 1.0:
									break
					"shield":
						var at := (Vector2(x, y) + half) * Defs.CELL
						for b: Array in near:
							good += b[1] if at.distance_to(b[0]) <= range_of else 0.0
						good = clampf(good / 12000.0, 0.0, 1.0)
					"fence":
						var at := (Vector2(x, y) + half) * Defs.CELL
						var gap := INF
						var from := Vector2.ZERO
						for b: Array in near:
							var d := at.distance_to(b[0])
							if d < gap:
								gap = d
								from = b[0]
						good = clampf((0.5 + 0.5 * (at - from).normalized().dot((portal - from).normalized())) * (1.0 - absf(gap - 7.0) / 9.0), 0.0, 1.0)
					_:
						good = 0.75
						for j in size.y:
							for q in range(i + j * w, i + j * w + size.x):
								if soil[q] >= 0.25 or rich[q] > 0 and int(left.get("%d,%d" % [q % w, q / w], rich[q]) if not left.is_empty() else rich[q]) > 0:
									good -= 0.12
							# the rim: snug against something is better
							var p := i + j * w
							if x == 0 or hard[p - 1] > 0 or occ[p - 1] != 0:
								good += 0.04
							if hard[p + size.x] > 0 or occ[p + size.x] != 0:
								good += 0.04
						for q in range(i, i + size.x):
							if y == 0 or hard[q - w] > 0 or occ[q - w] != 0:
								good += 0.04
							if hard[q + w * size.y] > 0 or occ[q + w * size.y] != 0:
								good += 0.04
						good = clampf(good, 0.05, 1.0)
				out.append({"x": x, "y": y, "good": good})
