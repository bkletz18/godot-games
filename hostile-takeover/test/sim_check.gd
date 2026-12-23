extends SceneTree
## Rules that must hold: land, money, saving, nonsense commands, speed. godot --headless -s test/sim_check.gd

var bad := 0
const DT := 1.0 / 30.0


func ok(yes: bool, what: String) -> void:
	if not yes:
		bad += 1
		print("FAILED ", what)


func _init() -> void:
	_land()
	_rules()
	_money()
	_practice()
	_grown()
	_late()
	_fence()
	_graves()
	_bosses()
	_help()
	_rescue()
	_save()
	_old_save()
	_v2_save()
	_rift()
	_feuds()
	_items()
	_chapters()
	_trucks()
	_mail()
	_fuzz()
	_speed()
	print("sim_check: ", "all fine" if bad == 0 else "%d failed" % bad)
	quit(bad)


func _run(sim: Sim, seconds: float) -> void:
	for i in int(seconds * 30):
		sim.step(DT)


func _land() -> void:
	for s in 40:
		var w := World.new(s)
		var again := World.new(s)
		ok(w._soil == again._soil and w._dep == again._dep and w._block == again._block, "same seed, same land")
		for hq in Defs.HQ_CLAIMS:
			ok(w.survey(hq.x, hq.y).soil >= 16, "soil at hq, seed %d" % s)
			var ores := 0
			var near := 0
			for cy in Defs.CLAIMS.y:
				for cx in Defs.CLAIMS.x:
					if absi(cx - hq.x) + absi(cy - hq.y) <= 2:
						for g in Defs.DEPOSITS:
							ores += 1 if w.survey(cx, cy)[g] > 400 else 0
			ok(ores >= 2, "ore near hq, seed %d" % s)
			for y in range(5, 9):
				for x in range(2, 5):
					ok(not w.blocked(hq.x * 8 + x, hq.y * 8 + y), "way out of hq")
			for y in range(2, 5):
				for x in range(2, 5):
					ok(not w.blocked(hq.x * 8 + x, hq.y * 8 + y), "room for hq")
		var seen := {}
		var todo := [Vector2i(44, 36)]
		seen[todo[0]] = true
		var open := 0
		while not todo.is_empty():
			var p: Vector2i = todo.pop_back()
			for d in Checks.SIDES:
				if not w.blocked(p.x + d.x, p.y + d.y) and not seen.has(p + d):
					seen[p + d] = true
					todo.append(p + d)
		for y in Defs.LAND.y:
			for x in Defs.MAP.x:
				open += 0 if w.blocked(x, y) else 1
				if Vector2(x + 0.5 - 44, y + 0.5 - 36).length() <= 9.0:
					ok(not w.blocked(x, y), "clear arena")
		ok(open == seen.size(), "nothing sealed off, seed %d" % s)


func _rules() -> void:
	var sim := Sim.new(3)
	var a := sim.add_company("A", false, "banker")
	var b := sim.add_company("", true, "mage")
	ok(a == 1 and b == 2 and sim.state.companies[1].cash == Defs.START_CASH + 500.0, "companies")
	ok(sim.state.companies[b].name.length() > 4, "rival names itself")
	ok(sim.command(a, "claim", {"cx": 5, "cy": 5}) != "", "claims must touch")
	ok(sim.claim_cost(a, 5, 5) == -1 and sim.claim_cost(a, 1, 0) > 0, "claim cost")
	ok(sim.command(a, "claim", {"cx": 1, "cy": 0}) == "", "claim")
	ok(sim.command(a, "build", {"kind": "farm", "x": 80, "y": 60}) != "", "only on own land")
	ok(sim.command(a, "build", {"kind": "field", "x": 8, "y": 13}) != "", "field needs a farm")
	ok(sim.command(a, "build", {"kind": "tower", "x": 10, "y": 13}) != "", "door stays clear")
	sim.state.companies[a].cash = 1e6
	SimRival.think(sim, a, {"style": 0, "next": 0.0, "turn": 0, "spots": {}, "short_t": 0.0, "wants": ""}, SimRival.STYLES[0])
	var brain := {"style": 0, "next": 0.0, "turn": 0, "spots": {}, "short_t": 0.0, "wants": ""}
	var f := SimRival._spot(sim, a, brain, "farm")
	if f.x >= 0:
		sim.command(a, "build", {"kind": "farm", "x": f.x, "y": f.y})
	var q := SimRival._spot(sim, a, brain, "field")
	ok(q.x >= 0 and sim.command(a, "build", {"kind": "field", "x": q.x, "y": q.y}) == "", "field")
	ok(Checks.can_build(sim.state, sim.world, a, "field", q.x, q.y) == "Something already stands here", "guest's check agrees")
	for bid: int in sim.state.builds.keys():
		if sim.state.builds.has(bid) and sim.state.builds[bid].kind == "farm" and sim.state.builds[bid].cid == a:
			sim.command(a, "demolish", {"bid": bid})
	sim.step(DT)
	_run(sim, 1.0)
	for x: Dictionary in sim.state.builds.values():
		if x.kind == "field" and x.cid == a:
			ok(not x.farm and x.short == "No farm nearby", "fields idle without a farm")
	ok(sim.command(a, "gear", {"id": "edge"}).contains("relic"), "relic gear")
	for kind: String in Defs.BUILDS:
		if kind != "hq":
			var no := Checks.can_build(sim.state, sim.world, a, kind, 0, 0)
			ok(no != "", "guest check runs for " + kind)
	var ha := sim.hq_bid(b)
	ok(sim.command(a, "upgrade", {"bid": ha}) != "" and sim.command(a, "demolish", {"bid": ha}) != "", "hands off others' buildings")
	for i in 60:
		sim.hurt_build(ha, 100.0)
	ok(sim.state.builds.has(ha) and sim.state.companies[b].weak, "a headquarters survives, weakened")
	ok(bytes_to_var(var_to_bytes(sim.state)).size() == sim.state.size(), "state fits in bytes")


func _money() -> void:
	var sim := Sim.new(8)
	var a := sim.add_company("A", false, "banker")
	var b := sim.add_company("B", false, "banker")
	var c := sim.add_company("C", false, "mage")
	var A: Dictionary = sim.state.companies[a]
	var B: Dictionary = sim.state.companies[b]
	A.cash = 50000.0
	A.skills = {"deals": 4}              # the best seller there can be: all deals and the trading tower
	sim._place(a, "exchange", 24, 24)
	sim._refresh(a)
	ok(is_equal_approx(SimMarket.sell_rate(sim.state, a), 1.08 * 1.12) and SimMarket.sell_rate(sim.state, a) < SimMarket.SPREAD, "sell rate")
	_run(sim, 2.0)
	# round trips never pay
	for g: String in Defs.GOODS:
		if not Defs.trades(g):
			ok(sim.command(a, "buy", {"good": g, "n": 5}) != "" and sim.command(a, "sell", {"good": g, "n": 5}) != "" and sim.command(a, "auto", {"good": g, "floor": 5}) != "", "nobody trades " + g)
			continue
		var cash: float = A.cash
		var n := 60 if SimMarket.base(g) < 500 else 10
		sim.command(a, "buy", {"good": g, "n": n})
		sim.command(a, "sell", {"good": g, "n": n})
		ok(A.cash < cash, "no free money from " + g)
	var cash: float = A.cash
	sim.command(a, "shares_buy", {"of": b, "n": 20})
	sim.command(a, "shares_sell", {"of": b, "n": 20})
	ok(A.cash < cash, "no free money from shares")
	cash = A.cash
	sim.command(a, "short", {"on": b, "n": 20})
	sim.command(a, "cover", {"i": 0})
	ok(A.cash < cash, "no free money from shorts")
	cash = A.cash
	sim.command(a, "shares_buy", {"of": b, "n": 10})
	sim.command(a, "short", {"on": b, "n": 20})
	sim.command(a, "shares_sell", {"of": b, "n": 10})
	sim.command(a, "cover", {"i": 0})
	ok(A.cash < cash, "no free money from pushing a price")
	var worth := sim.net_worth(b)
	sim.command(b, "shares_sell", {"of": b, "n": 30})
	ok(sim.net_worth(b) < worth + 60.0, "selling yourself doesn't make you richer")
	sim.command(a, "shares_buy", {"of": b, "n": 51})
	ok(B.owner == a, "takeover")
	B.cash = 90000.0
	ok(sim.command(b, "buyout_free", {}) == "" and B.owner == 0, "free again")
	for x: Dictionary in sim.state.companies.values():
		ok(x.shares.values().reduce(func(p, n): return p + n) == 100, "always 100 shares")
	sim.command(a, "lend", {"to": c, "amount": 1000, "rate": 0.05})
	var C: Dictionary = sim.state.companies[c]
	ok(sim.command(c, "accept_loan", {"id": C.offers[0].id}) == "" and C.loans.size() == 1, "lending")
	# a broke company loses land at auction
	sim.command(c, "claim", {"cx": 10, "cy": 0})
	ok(sim.state.claims.values().count(c) == 2, "second claim")
	for i in 60 * 30 * 5:
		C.cash = 0.0
		sim.step(DT)
		if not sim.state.auctions.is_empty():
			break
	ok(sim.state.auctions.size() == 1, "auction after missed payments")
	if sim.state.auctions.size() == 1:
		ok(sim.command(a, "bid", {"id": sim.state.auctions[0].id, "amount": 2000}) == "", "bid")
		for i in 60 * 30:
			C.cash = 0.0
			sim.step(DT)
		ok(sim.state.claims.values().count(a) == 2, "the winner gets the land")


func _practice() -> void:
	var sim := Sim.new(2)
	var a := sim.add_company("A", false, "mage")
	if not sim.need_foes():
		return
	ok(sim.command(a, "wake", {"practice": true}) == "" and sim.state.boss != 0, "practice")
	var first: int = sim.state.boss
	_run(sim, 5.0)
	ok(sim.command(a, "wake", {"practice": true}) == "" and sim.state.boss != first and sim.state.foes.size() == 1, "a fresh Warden each time")
	_run(sim, 200.0)
	ok(sim.state.anger == 0.0 and sim.state.wave.is_empty(), "no waves in practice")
	sim.foes.hurt(sim.state.boss, 1e6, a)
	sim.add_company("", true, "mage")
	ok(sim.command(a, "wake", {"practice": true}) != "", "not with rivals")


func _put(sim: Sim, cid: int, kind: String) -> int:
	var before: Array = sim.state.builds.keys()
	var spots := Checks.help_cells(sim.state, sim.world, cid, kind)
	spots.sort_custom(func(x, y): return x.good > y.good)
	for h: Dictionary in spots:
		if not h.has("land") and sim.command(cid, "build", {"kind": kind, "x": h.x, "y": h.y}) == "":
			for bid: int in sim.state.builds:
				if bid not in before:
					return bid
	return 0


func _seen(list: Array, kind: String, what := "") -> Array:
	return list.filter(func(e): return e.kind == kind and (what == "" or e.get("what", "") == what))


## Experience, skills, honing, spells and guns.
func _grown() -> void:
	var sim := Sim.new(12)
	var a := sim.add_company("A", false, "mage")
	var c: Dictionary = sim.state.companies[a]
	ok(c.level == 1 and c.points == 0 and c.spells.size() == 4 and c.gun == "" and sim.state.goal == Defs.GOAL, "new fields")
	ok(sim.command(a, "learn", {"id": "deals"}) == "You need a skill point", "no free skills")
	SimGrowth.add_xp(sim, a, 60.0 + 105.0 + 10.0, "test")
	ok(c.level == 3 and c.points == 2 and is_equal_approx(c.xp, 10.0) and _seen(sim.drain_events(), "level").size() == 2, "levels")
	ok(sim.command(a, "learn", {"id": "frugal"}) != "" and sim.command(a, "learn", {"id": "deals"}) == "" and c.skills.deals == 1 and c.points == 1, "learn in order")
	c.points = 30
	for id in ["deals", "frugal", "frugal", "frugal", "hardhat", "hardhat", "hardhat", "output", "output", "output", "output", "terms", "terms", "terms", "crown"]:
		ok(sim.command(a, "learn", {"id": id}) == "", "learn " + id)
	c.cash = 1e5
	ok(Checks.build_cost(sim.state, a, "drill") == roundi(Defs.BUILDS.drill.cost * 0.88), "build cost")
	var cash: float = c.cash
	ok(_put(sim, a, "generator") != 0 and is_equal_approx(cash - c.cash, Checks.build_cost(sim.state, a, "generator") - SimGrowth.BACKING.generator), "charged what was shown")
	c.cash = Checks.build_cost(sim.state, a, "refinery") - 1.0
	ok(_put(sim, a, "refinery") == 0, "one dollar short")
	c.cash += 1.0
	ok(_put(sim, a, "refinery") != 0 and c.cash < SimGrowth.BACKING.refinery + 1.0, "exactly enough")
	c.cash = 1e5
	ok(is_equal_approx(sim.fx(a, "drill"), 1.16 * minf(1.0, c.pow_made / maxf(1.0, c.pow_used))), "output skill")
	var other := Sim.new(12)
	other.add_company("A", false, "mage")
	other.state.companies[1].cash = c.cash
	other._second(1)
	sim._second(1)
	c.worth = other.state.companies[1].worth
	ok(absf(SimFinance.rate(sim, a, 500.0) - SimFinance.rate(other, 1, 500.0) * 0.7) < 0.00011, "loan skill")
	var hq := sim.hq_bid(a)
	sim.hurt_build(hq, 100.0)
	ok(is_equal_approx(sim.state.builds[hq].hp, 1200.0 - 64.0), "safety skill")
	# respec gives everything back
	var n := 0
	for v in c.skills.values():
		n += v
	cash = c.cash
	var had: int = c.points
	ok(sim.command(a, "respec", {}) == "" and c.skills.is_empty() and c.points == had + n and is_equal_approx(cash - c.cash, 2000 + 500 * c.level), "respec")
	ok(sim.command(a, "respec", {}) != "", "nothing to give back")
	# guns and honing
	c.stock = {"steel": 150, "parts": 100, "crystal": 200}
	ok(_put(sim, a, "armory") == 0 and Checks.can_build(sim.state, sim.world, a, "armory", 0, 0).contains("chapter 2"), "no armory in chapter 1")
	c.chapter = 2
	ok(sim.command(a, "gear", {"id": "pistol"}) == "" and c.gun == "pistol" and "pistol" in c.owned_gear and c.weapon == "pipe", "buy a gun")
	ok(sim.command(a, "equip", {"id": "pistol"}) == "" and c.gun == "" and sim.command(a, "equip", {"id": "pistol"}) == "" and c.gun == "pistol", "put a gun away and back")
	ok(sim.command(a, "hone", {"id": "sabre"}) != "" and sim.command(a, "hone", {"id": "suit"}) != "", "hone only what you own")
	for i in 2:
		var cost := Gear.hone_cost("pistol", i)
		cash = c.cash
		ok(sim.command(a, "hone", {"id": "pistol"}) == "" and c.hone.pistol == i + 1 and is_equal_approx(cash - c.cash, cost.cash), "hone step %d" % (i + 1))
	ok(sim.command(a, "hone", {"id": "pistol"}).contains("armory"), "step 3 needs an armory")
	ok(_put(sim, a, "armory") != 0, "armory")
	for i in 3:
		ok(sim.command(a, "hone", {"id": "pistol"}) == "", "hone with an armory")
	ok(sim.command(a, "hone", {"id": "pistol"}) != "" and c.hone.pistol == 5, "five steps at most")
	# spells
	ok(sim.command(a, "spell_set", {"slot": 0, "id": "lance"}) != "", "unknown spell")
	ok(sim.command(a, "spell_learn", {"id": "lance"}) == "" and sim.command(a, "spell_learn", {"id": "lance"}) != "", "learn a spell once")
	ok(sim.command(a, "spell_set", {"slot": 0, "id": "lance"}) == "" and c.spells == ["lance", "frost", "chain", "heal"], "ready a spell")
	ok(sim.command(a, "spell_set", {"slot": 3, "id": "lance"}) == "" and c.spells == ["heal", "frost", "chain", "lance"], "swap slots")
	ok(sim.command(a, "spell_set", {"slot": 4, "id": "lance"}) != "" and sim.command(a, "spell_set", {"id": "lance"}) != "", "four slots")
	# firsts and milestones
	var f: Array = _seen(sim.drain_events(), "xp")
	ok(f.filter(func(e): return e.why == "First generator").size() == 1, "a first counts once")
	c.worth = 31000.0
	SimGrowth.book(sim, a).mark = 0
	SimGrowth.milestones(sim, a)
	SimGrowth.milestones(sim, a)
	ok(_seen(sim.drain_events(), "xp").size() == 3, "three milestones")


## Shield, reactor, trading tower, ammo.
func _late() -> void:
	var sim := Sim.new(12)
	var a := sim.add_company("A", false, "mage")
	var c: Dictionary = sim.state.companies[a]
	c.cash = 1e6
	for cx in 4:
		for cy in 3:
			sim.command(a, "claim", {"cx": cx, "cy": cy})
			sim.command(a, "claim", {"cx": 3 - cx, "cy": 2 - cy})
	ok(_put(sim, a, "reactor") == 0, "no reactor in chapter 1")
	c.chapter = 4
	var r := _put(sim, a, "reactor")
	if r == 0:
		return
	ok(r != 0, "reactor stands")
	_run(sim, 2.0)
	ok(sim.state.builds[r].short == "Needs crystal" and c.pow_made == 6 + 7, "a cold reactor makes a tenth (%d)" % c.pow_made)
	sim.add_stock(a, "crystal", 100)
	c.keep.crystal = 0
	c.auto.crystal = 0
	_run(sim, 60.0)
	ok(c.pow_made == 76 and absi(100 - c.stock.crystal - 11) <= 1, "10 crystal a minute (%d left)" % c.stock.crystal)
	ok(is_equal_approx(sim.fx(a, "drill"), Sim.OVERDRIVE), "overdrive")
	c.auto.crystal = 5
	_run(sim, 10.0)
	ok(c.stock.crystal >= 17, "auto-sell leaves the reactor its fuel")
	c.auto.crystal = 0
	var s := _put(sim, a, "shield")
	ok(s != 0 and sim.command(a, "upgrade", {"bid": s}).contains("voidglass"), "dome stands, its upgrade takes voidglass")
	_run(sim, 1.5)
	var hp: float = sim.state.builds[s].hp
	sim.hurt_build(s, 100.0)
	ok(is_equal_approx(sim.state.builds[s].hp, hp - 50.0), "half damage under the dome")
	c.orders.repair = false
	hp = sim.state.builds[s].hp
	_run(sim, 5.0)
	ok(sim.state.builds[s].hp > hp, "the dome repairs")
	sim.command(a, "toggle", {"bid": s})
	hp = sim.state.builds[s].hp
	sim.hurt_build(s, 100.0)
	ok(is_equal_approx(sim.state.builds[s].hp, hp - 100.0), "not when it's off")
	ok(_put(sim, a, "exchange") != 0 and _put(sim, a, "exchange") == 0, "one trading tower")
	c.stock.wheat = 1
	sim.state.market.wheat.price = 10.0
	var cash: float = c.cash
	sim.command(a, "sell", {"good": "wheat", "n": 1})
	ok(is_equal_approx(c.cash - cash, 11.2), "12% more for goods")
	var f := _put(sim, a, "factory")
	ok(sim.command(a, "make", {"bid": f, "good": "ammo"}) == "", "a factory makes ammo")
	c.stock = {"steel": 20, "coal": 20}
	_run(sim, 30.0)
	ok(c.stock.get("ammo", 0) >= 15, "ammo made")
	ok(sim.command(a, "buy", {"good": "ammo", "n": 30}) == "", "ammo for sale")


func _fence() -> void:
	var sim := Sim.new(12)
	var a := sim.add_company("A", false, "mage")
	var c: Dictionary = sim.state.companies[a]
	c.cash = 10 * Defs.BUILDS.fence.cost + 5.0
	var cells := []
	for i in 12:
		cells.append(Vector2i(8 + i, 8))        # runs off the claim after 8
	cells.append_array([null, "x", Vector2(NAN, 1), Vector2i(-5, 900), Vector2(8, 9), Vector2(9, 9), Vector2(10, 9), 7, []])
	ok(sim.command(a, "build", {"kind": "fence", "cells": cells}) == "", "a line of fence")
	var n: int = sim.state.builds.values().filter(func(b): return b.kind == "fence").size()
	ok(n == 10 and is_equal_approx(c.cash, 5.0), "as many as allowed and affordable (%d)" % n)
	ok(sim.command(a, "build", {"kind": "fence", "cells": cells}) != "", "none left to build")
	ok(sim.command(a, "build", {"kind": "fence", "cells": []}) != "" and sim.command(a, "build", {"kind": "fence", "cells": "no"}) != "", "nonsense cells")
	_run(sim, 1.5)
	ok(c.pow_used == 3, "10 fences use 3 power")
	if not sim.need_foes():
		return
	c.cash = 1000.0
	var fid: int = sim.foes.spawn("crawler", Vector2(19, 15.6), a)
	var f: Dictionary = sim.state.foes[fid]
	sim.drain_events()
	var zaps := 0
	var hits := 0
	for i in 90:
		f.x = 19.0
		f.y = 15.6
		sim.step(DT)
		var e := sim.drain_events()
		zaps += _seen(e, "zap").size()
		hits += _seen(e, "foe_hit").size()
	ok(zaps >= 2 and zaps <= 4 and hits >= zaps and f.hp < f.max and f.slow > 0.0, "shocked about once a second (%d, hp %.0f)" % [zaps, f.hp])
	sim.command(a, "toggle", {"bid": sim.hq_bid(a)})
	sim.state.builds[sim.hq_bid(a)].on = false      # no power at all
	sim._refresh(a)
	sim.drain_events()
	zaps = 0
	for i in 60:
		f.x = 19.0
		f.y = 15.6
		sim.step(DT)
		zaps += _seen(sim.drain_events(), "zap").size()
	ok(zaps == 0, "no power, no shock")
	# repair orders mend fences, cheaply
	sim.state.builds[sim.hq_bid(a)].on = true
	sim.state.foes.clear()
	var bid: int = sim.build_at(8, 8)
	sim.state.builds[bid].hp = 50.0
	var cash: float = c.cash
	_run(sim, 50.0)
	ok(sim.state.builds[bid].hp > 149.0 and cash - c.cash < 40.0, "fences are repaired (%.0f)" % (cash - c.cash))


func _graves() -> void:
	var sim := Sim.new(12)
	var a := sim.add_company("A", false, "mage")
	var c: Dictionary = sim.state.companies[a]
	c.cash = 10000.0
	c.auto = {}
	var me := {"x": 60.0, "y": 40.0, "dir": 0.0, "hp": 0.0, "max": 100.0, "down": false, "weapon": "pipe", "armor": "suit"}
	sim.state.fighters[a] = me
	sim.fighter_event(a, {"kind": "down"})
	ok(is_equal_approx(c.cash, 8800.0) and is_equal_approx(sim.state.graves[a].cash, 1200.0) and sim.state.graves[a].x == 60.0, "12% drops where you fell")
	sim.fighter_event(a, {"kind": "down"})
	ok(is_equal_approx(c.cash, 8800.0), "one death, one bill")
	_run(sim, 1.0)
	ok(sim.state.graves.has(a), "not taken back by dying on it")
	me.down = true
	_run(sim, 0.5)
	me.down = false
	me.x = 20.0
	_run(sim, 5.5)
	var before: float = c.cash
	me.x = 59.0
	_run(sim, 0.4)
	ok(sim.state.graves.is_empty() and is_equal_approx(c.cash, before + 1200.0) and _seen(sim.drain_events(), "grave", "taken").size() == 1, "walk over it to take it back")
	sim.fighter_event(a, {"kind": "down"})
	_run(sim, 6.0)
	me.down = true
	_run(sim, 0.3)
	c.cash = 60.0
	me.x = 100.0
	sim.fighter_event(a, {"kind": "down"})
	ok(is_equal_approx(c.cash, 10.0) and sim.state.graves[a].x == 100.0 and _seen(sim.drain_events(), "grave", "lost").size() == 1, "dying again loses the first one; at least $50")
	c.cash = 1e6
	_run(sim, 6.0)
	sim.fighter_event(a, {"kind": "down"})
	ok(is_equal_approx(sim.state.graves[a].cash, 5000.0), "at most $5,000")


func _bosses() -> void:
	var sim := Sim.new(2)
	var a := sim.add_company("A", false, "mage")
	var c: Dictionary = sim.state.companies[a]
	ok(SimAnger.can_wake(sim.state, a, "warden") != "", "too poor for the Warden")
	c.cash = 50000.0
	ok(SimAnger.can_wake(sim.state, a, "warden") == "Beat the Repo Man first" and SimAnger.can_wake(sim.state, 9, "warden") != "" and SimAnger.can_wake(sim.state, a, "nobody") != "", "can_wake")
	if not sim.need_foes():
		return
	c.chapter = 4
	ok(SimAnger.can_wake(sim.state, a, "board").begins_with("First: "), "goals before the Chairman")
	ok(sim.command(a, "wake", {"boss": "warden"}) == "" and c.cash == 47000.0 and sim.state.boss_kind == "warden", "wake the Warden")
	ok(sim.command(a, "wake", {"boss": "warden"}) != "", "only one boss at a time")
	for kind in ["warden", "foreman"]:
		var relics: int = c.relics
		var cash: float = c.cash
		sim.drain_events()
		for i in 600:
			if sim.state.boss != 0:
				sim.foes.hurt(sim.state.boss, 400.0, a)
			sim.step(DT)
		ok(c.items.size() == c.bosses, "a boss drops an item")
		ok(sim.state.boss == 0 and c.relics == relics + 1 and c.bosses == (1 if kind == "warden" else 2), "%s dead, relic taken" % kind)
		print("%s: hoard %s, level now %d" % [kind, Defs.fmt(c.cash - cash), c.level])
		if kind == "warden":
			ok(SimAnger.can_wake(sim.state, a, "foreman").contains("quiet"), "the portal rests")
			sim.state.wake_at = 0.0
			ok(sim.command(a, "wake", {"boss": "foreman"}) == "" and sim.state.boss_kind == "foreman" and sim.state.foes[sim.state.boss].kind == "foreman", "wake the Foreman")
	# every creature a wave can hold exists and pays
	var kinds := {}
	for i in 3000:
		sim.state.anger = float(i % 100)
		kinds[SimAnger._pick(sim, 12.0, float(i * 2), {})] = true
	ok(kinds.size() == SimAnger.POWER.size(), "all kinds come: %s" % [kinds.keys()])
	for i in 200:
		sim.state.anger = 0.0
		ok(SimAnger._pick(sim, 12.0, 100.0, {}) == "crawler", "only crawlers at first")
	sim.state.foes.clear()
	for kind: String in SimAnger.POWER:
		ok(SimAnger.BOUNTY.has(kind) and SimGrowth.KILLS.has(kind), "worth something: " + kind)
		var fid: int = sim.foes.spawn(kind, Vector2(20, 90), a)
		ok(fid != 0, "spawns: " + kind)
		_run(sim, 0.8)
		sim.drain_events()
		sim.foes.hurt(fid, 9999.0, a)
		var e := sim.drain_events()
		ok(_seen(e, "xp").size() == 1 and _seen(e, "cash").size() == 1, "bounty and experience: " + kind)


## What the ground help says must be what happens.
func _help() -> void:
	for s in [12, 5]:
		var sim := Sim.new(s)
		var a := sim.add_company("A", false, "engineer")
		var c: Dictionary = sim.state.companies[a]
		c.cash = 1e6
		sim.hid.wave_at = 1e9
		for cx in 4:
			for cy in 3:
				sim.command(a, "claim", {"cx": cx, "cy": cy})
				sim.command(a, "claim", {"cx": 3 - cx, "cy": 2 - cy})
		for i in 2:
			_put(sim, a, "generator")
		for g: String in Defs.GOODS:
			c.auto[g] = 0
		c.chapter = 4
		c.trucks = 0                       # what far drills dig is counted beside them
		var t0 := Time.get_ticks_usec()
		var list := Checks.help_cells(sim.state, sim.world, a, "drill")
		var t1 := Time.get_ticks_usec()
		var all := Checks.help_cells(sim.state, sim.world, a, "tower")
		print("help_cells on %d claims: drill %.1f ms (%d), tower %.1f ms (%d)" % [sim.claims_of(a).size(), (t1 - t0) / 1000.0, list.size(), (Time.get_ticks_usec() - t1) / 1000.0, all.size()])
		ok(list.size() > 0 and list.filter(func(h): return h.has("land")).size() > 0, "spots and land to buy")
		for h: Dictionary in list + all:
			ok(h.good >= 0.0 and h.good <= 1.0 and (h.has("land") or sim.spot_ok(a, "drill" if h in list else "tower", h.x, h.y) == ""), "help only shows allowed spots")
		list = list.filter(func(h): return not h.has("land"))
		for k in 3:
			# drill: promised against dug
			var h: Dictionary = list[(k * 7) % list.size()]
			if sim.spot_ok(a, "drill", h.x, h.y) != "":
				continue
			var info := Checks.spot_info(sim.state, sim.world, a, "drill", h.x, h.y)
			ok(info.ok and info.why == "" and (k > 0 or is_equal_approx(info.good, h.good)), "spot_info agrees with help_cells")
			var said := _dollars(info.line)
			if k == 0:
				print("  ", info.line)
			for o: Dictionary in sim.state.builds.values():
				o.on = o.kind != "drill"
			for o: Dictionary in sim.state.builds.values():
				if o.has("load"):
					o.load = {}
			c.stock = {}
			sim.command(a, "build", {"kind": "drill", "x": h.x, "y": h.y})
			var b: Dictionary = sim.state.builds[sim.build_at(h.x, h.y)]
			var price: float = sim.state.market[b.make].price
			_run(sim, 60.0)
			var got: float = (c.stock.get(b.make, 0) + b.load.get(b.make, 0)) * price
			ok(absf(got - said) < price * 1.6 + 1.0, "drill said %d, dug %d" % [said, got])
		# plant: promised against made
		c.stock = {"iron_ore": 200, "coal": 200, "steel": 0}
		var spot: Dictionary = Checks.help_cells(sim.state, sim.world, a, "refinery")[0]
		var info := Checks.spot_info(sim.state, sim.world, a, "refinery", spot.x, spot.y)
		print("  ", info.line)
		ok(info.line.contains("steel") and info.line.contains("You have the ingredients"), "steel with ore at hand")
		var p := {}
		for g: String in Defs.GOODS:
			p[g] = sim.state.market[g].price
		for o: Dictionary in sim.state.builds.values():
			o.on = o.kind != "drill"
		sim.command(a, "build", {"kind": "refinery", "x": spot.x, "y": spot.y})
		var ref: Dictionary = sim.state.builds[sim.build_at(spot.x, spot.y)]
		if ref.far:
			ref.far = false                # as if a depot stood here
		_run(sim, 60.0)
		var made: float = c.stock.steel * p.steel - (200 - c.stock.iron_ore) * p.iron_ore - (200 - c.stock.coal) * p.coal
		ok(absf(made - _dollars(info.line)) < 2.2 * p.steel + 40.0, "refinery said %d, made %d" % [_dollars(info.line), made])
		for kind: String in ["field", "farm", "kitchen", "factory", "generator", "tower", "fence", "shield", "reactor", "exchange", "armory", "warehouse", "barracks"]:
			var spots := Checks.help_cells(sim.state, sim.world, a, kind).filter(func(q): return not q.has("land"))
			if spots.is_empty():
				continue
			var i := Checks.spot_info(sim.state, sim.world, a, kind, spots[0].x, spots[0].y)
			ok(i.ok and i.line != "", "a line for " + kind)
			if s == 12:
				print("  %s: %s" % [kind, i.line])
	# no power is mentioned, and nonsense is refused
	var sim := Sim.new(12)
	var a := sim.add_company("A", false, "engineer")
	sim.state.companies[a].cash = 1e6
	for i in 3:
		_put(sim, a, "kitchen")
	var q: Dictionary = Checks.help_cells(sim.state, sim.world, a, "kitchen")[0]
	ok(Checks.spot_info(sim.state, sim.world, a, "kitchen", q.x, q.y).line.contains("Not enough power"), "lack of power is said")
	ok(not Checks.spot_info(sim.state, sim.world, 7, "drill", 1, 1).ok and not Checks.spot_info(sim.state, sim.world, a, "zeppelin", 1, 1).ok and not Checks.spot_info(sim.state, sim.world, a, "drill", -4, 999).ok, "nonsense spots")
	ok(Checks.help_cells(sim.state, sim.world, 7, "drill").is_empty() and Checks.help_cells(sim.state, sim.world, a, "zeppelin").is_empty(), "nonsense help")


## The first dollar amount in a line.
func _dollars(line: String) -> float:
	var s := line.get_slice("$", 1).get_slice(" ", 0).replace(",", "")
	return float(s)


## A company with nothing left can always borrow enough for a farm and a field, and live off it.
func _rescue() -> void:
	for s in [3, 4]:
		var sim := Sim.new(s)
		var a := sim.add_company("A", false, "mage")
		var c: Dictionary = sim.state.companies[a]
		for i in 8:
			c.loans.append({"id": sim.new_id(), "from": 0, "left": 900.0, "rate": 0.05, "missed": 0})
		c.cash = 0.0
		_run(sim, 2.0)
		ok(c.debt_limit == SimFinance.RELIEF, "the emergency desk is open")
		ok(sim.command(a, "loan", {"amount": SimFinance.RELIEF}) == "" and is_equal_approx(c.cash, SimFinance.RELIEF), "and lends")
		c.cash = 0.0
		ok(sim.command(a, "loan", {"amount": SimFinance.RELIEF}) != "", "not twice in a row")
		_run(sim, 245.0)
		c.cash = 0.0
		c.profit = 0.0
		ok(sim.command(a, "loan", {"amount": SimFinance.RELIEF}) == "", "but again later")
		c.loans = []
		c.cash = SimFinance.RELIEF
		ok(_put(sim, a, "farm") != 0 and _put(sim, a, "field") != 0, "that buys a farm and a field")


func _save() -> void:
	var sim := Sim.new(21)
	for i in 4:
		sim.add_company("", true, "engineer")
	_run(sim, 400.0)
	var text := JSON.stringify(sim.to_save())
	var other := Sim.new(1)
	ok(other.from_save(JSON.parse_string(text)), "loads")
	ok(JSON.stringify(other.to_save()) == text, "round trip")
	ok(other.state.companies.keys() == sim.state.companies.keys(), "same companies")
	for bid in sim.state.builds:
		for k in sim.state.builds[bid]:
			var x = sim.state.builds[bid][k]
			var y = other.state.builds[bid][k]
			ok(typeof(x) == typeof(y) and (absf(x - y) < 1e-6 if x is float else x == y), "%s %s became %s" % [k, x, y])
	_run(other, 30.0)
	ok(not other.from_save({}) and not other.from_save({"state": {}, "hid": {}}), "bad saves are refused")
	print("save size %d kB" % (text.length() / 1024))


## A game saved by version 1 (its fields removed again, as the old version never wrote them) loads and plays on.
func _old_save() -> void:
	var path := "res://test/sim_old_save.json"
	if not FileAccess.file_exists(path):
		print("old save: no sample, skipped")
		return
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var sim := Sim.new(1)
	ok(sim.from_save(d), "old save loads")
	ok(sim.state.goal == 100000 and sim.state.graves.is_empty() and sim.state.boss_kind == "warden" and sim.state.market.has("ammo"), "state filled in, old goal kept")
	for c: Dictionary in sim.state.companies.values():
		for k: String in SimGrowth.fields():
			ok(c.has(k), "company field " + k)
		ok(c.auto.has("ammo") and c.level == 1 and c.points == 0, "goods and level filled in")
	var before: Array = sim.state.companies.values().map(func(c): return c.worth)
	_run(sim, 120.0)
	for c: Dictionary in sim.state.companies.values():
		ok(is_finite(c.worth) and c.worth > 0.5 * before.pop_front(), "business goes on")
	ok(sim.command(1, "buy", {"good": "ammo", "n": 5}) == "" or sim.state.companies[1].cash < 40.0, "old company buys ammo")
	var again := Sim.new(1)
	ok(again.from_save(JSON.parse_string(JSON.stringify(sim.to_save()))), "and saves as the new version")


const COMMANDS := ["claim", "build", "demolish", "upgrade", "make", "toggle", "sell", "buy", "auto", "machine", "robots", "research", "hq", "gear", "equip", "orders",
	"loan", "repay", "insure", "lend", "accept_loan", "shares_buy", "shares_sell", "short", "cover", "buyout_free", "bid", "deliver", "propose", "vote", "name", "gift", "wake", "hone", "learn", "respec", "spell_learn", "spell_set", "nonsense",
	"rift", "raid", "truce", "item_equip", "item_scrap", "item_reroll", "trucks", "mail_read", "mail_choose"]
const KEYS := ["cx", "cy", "kind", "x", "y", "bid", "good", "n", "floor", "id", "key", "on", "amount", "to", "rate", "of", "i", "effect", "yes", "text", "practice", "slot", "boss", "cells", "do", "enter", "deeper", "leave", "squad", "with", "choice", "buy", "upgrade"]


func _fuzz() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var sim := Sim.new(77)
	for i in 4:
		sim.add_company("F%d" % i, i > 1, "engineer")
	var odd := [-1, 0, 1, 2, 3, 5, 40, 100, -100, 9223372036854775807, -9223372036854775807, NAN, INF, -INF, 0.5, -3.7, 1e300, "", "wheat", "field", "farm", "hq", "drill", "steel", "sell", "drill_cap", "plate", "fence", "reactor", "pistol", "pipe", "deals", "stamina", "lance", "bolt", "foreman", "warden", [Vector2i(9, 9), Vector2i(10, 9), null], [Vector2(INF, 3), 5, "x", Vector2(12, 9)],
		"💥".repeat(500), "enter", "deeper", "leave", "buy", "upgrade", "thanks", "yes", "no", null, [], {}, true, false, Vector2(1, 2), [1, [2]], {"a": 1}]
	for i in 60000:
		var cid := rng.randi_range(-1, 5)
		var args := {}
		for k: String in KEYS:
			if rng.randf() < 0.8:
				args[k] = odd[rng.randi() % odd.size()] if rng.randf() < 0.5 else rng.randi_range(0, 60)
		if rng.randf() < 0.3 and not sim.state.builds.is_empty():
			args.bid = sim.state.builds.keys()[rng.randi() % sim.state.builds.size()]
		var what: String = COMMANDS[rng.randi() % COMMANDS.size()]
		var others := 0.0
		for o: int in sim.state.companies:
			others += sim.state.companies[o].cash if o != cid else 0.0
		var cash := 0.0
		if sim.state.companies.has(cid):
			cash = sim.state.companies[cid].cash
		var got := sim.command(cid, what, args)
		if what != "gift" and what != "accept_loan" and what != "repay" and what != "buyout_free" and what != "shares_buy" and what != "bid" and what != "truce":
			var after := 0.0
			for o: int in sim.state.companies:
				after += sim.state.companies[o].cash if o != cid else 0.0
			ok(is_equal_approx(after, others), what + " touched somebody else's cash")
		if got != "" and sim.state.companies.has(cid):
			ok(sim.state.companies[cid].cash == cash, what + " failed but cost money: " + got)
		if i % 40 == 0:
			for c: Dictionary in sim.state.companies.values():
				ok(c.points >= 0 and c.level >= 1 and c.spells.size() == 4 and c.spells.all(func(x): return x in c.known_spells) and (c.gun == "" or c.gun in c.owned_gear) and c.items.size() <= Defs.ITEMS_MOST and c.mail.size() <= 40 and c.trucks <= 8, "sane boss after " + what)
				if i % 4000 == 0:                  # keep them rich enough that things happen
					c.cash = maxf(c.cash, 20000.0)
					c.points += 1
					c.stock.steel = 60
					c.stock.crystal = 60
					c.stock.essence = 60
					c.stock.voidglass = 20
					SimItems.give(sim, sim.state.companies.find_key(c), SimItems.roll(sim, 5.0))
			sim.state.fighters[1] = {"x": rng.randf_range(0, 192), "y": rng.randf_range(0, 144), "down": rng.randf() < 0.5, "weapon": "pipe", "armor": "suit"}
			sim.state.fighters[2] = {"x": "here", "y": NAN, "down": 3} if rng.randf() < 0.3 else {"x": 5.0, "y": 5.0, "act": 7} if rng.randf() < 0.2 else sim.state.fighters[1].duplicate()
			if rng.randf() < 0.3:              # someone at the portal, so trips happen
				sim.state.fighters[1].merge({"x": SimRift.gate().x, "y": SimRift.gate().y, "down": false}, true)
				sim.state.boss = 0
			for e in [{"kind": "down"}, {"kind": 5}, {}, {"kind": "hit_build"}, {"kind": "hit_build", "bid": args.get("bid"), "dmg": args.get("n")}, {"kind": "hit_build", "bid": NAN, "dmg": INF}]:
				sim.fighter_event(cid, e)
			sim.step(DT)
			sim.drain_events()
			for c: Dictionary in sim.state.companies.values():
				ok(is_finite(c.cash) and c.cash >= 0.0 and is_finite(c.worth) and is_finite(c.price), "sane money after " + what)
				for g in c.stock:
					ok(int(c.stock[g]) >= 0, "stock below zero")
				ok(c.shares.values().reduce(func(p, n): return p + n) == 100, "100 shares after " + what)
				ok(c.name.length() <= 24, "name length")
	print("fuzz: 60000 commands, goods and money still add up")


## A game saved by version 2, in chapter 3 by what it has done.
func _v2_save() -> void:
	var sim := Sim.new(1)
	ok(sim.from_save(JSON.parse_string(FileAccess.get_file_as_string("res://test/sim_v2_save.json"))), "version 2 save loads")
	var c: Dictionary = sim.state.companies[1]
	ok(sim.state.win == "worth" and c.chapter == 3 and c.beaten == ["repo", "warden"] and c.trucks == 2 and c.gun == "pistol" and sim.state.rift.is_empty(), "its place in the story (%d)" % c.chapter)
	for b: Dictionary in sim.state.builds.values():
		ok(not b.kind in SimTrucks.PRODUCERS or b.has("load") and b.has("far"), "piles filled in")
	var worth: float = c.worth
	_run(sim, 150.0)
	ok(c.worth > worth * 0.8, "business goes on (%d to %d)" % [worth, c.worth])
	c.worth = sim.state.goal + 1.0
	c.cash = sim.state.goal + 1.0
	_run(sim, 1.5)
	ok(sim.hid.won, "an old game is still won by worth")


func _stand(sim: Sim, cid: int, at: Vector2) -> void:
	sim.state.fighters[cid] = {"x": at.x, "y": at.y, "dir": 0.0, "hp": 100.0, "max": 100.0, "down": false, "weapon": "pipe", "armor": "suit"}


## Kills everything in the Rift until the depth is clear.
func _clear(sim: Sim, cid: int) -> bool:
	for i in 3000:
		sim.step(DT)
		if sim.state.rift.is_empty():
			return false
		if sim.state.rift.phase == "choose":
			return true
		for fid: int in sim.hid.rift.fids:
			if sim.state.foes.has(fid):
				sim.foes.hurt(fid, 60.0, cid)
	return false


func _rift() -> void:
	for depth in range(1, 13):
		for s in 6:
			var w := World.new(1)
			w.set_rift(s * 77 + 1, depth)
			var open := 0
			for y in range(Defs.RIFT.position.y, Defs.RIFT.end.y):
				for x in range(Defs.RIFT.position.x, Defs.RIFT.end.x):
					open += 0 if w.blocked(x, y) else 1
			var d := Vector2i((World.rift_door() / Defs.CELL).floor())
			ok(open > 350 and not w.blocked(d.x, d.y) and not w.blocked(d.x - 2, d.y - 2) and not w.blocked(48, 92), "room to fight, depth %d (%d)" % [depth, open])
			ok(w.blocked(48, 73) and w.blocked(48, 75) and w.blocked(48, 110), "sealed off")
	var sim := Sim.new(5)
	var a := sim.add_company("A", false, "mage")
	var b := sim.add_company("B", false, "mage")
	var c: Dictionary = sim.state.companies[a]
	if not sim.need_foes():
		return
	_stand(sim, a, sim.hq_pos(a))
	ok(sim.command(a, "rift", {"do": "enter"}) != "", "only at the portal")
	_stand(sim, a, SimRift.gate())
	var cash: float = c.cash
	ok(sim.command(a, "rift", {"enter": true}) == "" and c.cash == cash and SimRift.inside(sim.state, a), "the first trip is free")
	ok(_seen(sim.drain_events(), "warp").size() == 1 and sim.command(a, "rift", {"do": "leave"}) != "" and sim.command(a, "rift", {"do": "deeper"}) != "", "no way back in a fight")
	var hq := sim.hq_bid(a)
	var hp: float = sim.state.builds[hq].hp
	sim.hurt_build(hq, 500.0)
	ok(sim.state.builds[hq].hp == hp, "home is safe while the boss is away")
	ok(_clear(sim, a) and sim.state.rift.bag[a].essence >= 5 and c.jobs == 1 and c.depth == 1, "depth 1 clear, loot in the bag")
	var mid := Vector2(sim.state.rift.chests[0].x, sim.state.rift.chests[0].y)
	var had: int = sim.state.rift.bag[a].essence
	_stand(sim, a, mid)
	_run(sim, 1.0)
	ok(sim.state.rift.chests[0].open and sim.state.rift.bag[a].essence > had, "the chest opens")
	_stand(sim, b, SimRift.gate())
	ok(sim.command(b, "rift", {"do": "enter"}) == "" and sim.state.rift.party == [a, b], "a friend follows")
	for d in 2:
		ok(sim.command(a, "rift", {"do": "deeper"}) == "" and _clear(sim, a), "depth %d" % (d + 2))
	ok(sim.state.rift.depth == 3 and sim.state.rift.bag[a].get("heartstone", 0) == 1 and sim.state.rift.items[a].size() >= 1, "a mini-boss drops a heartstone and an item")
	ok(sim.command(a, "rift", {"do": "deeper"}).contains("chapter 2"), "chapter 1 goes no deeper")
	var bag: Dictionary = sim.state.rift.bag[a].duplicate()
	var bag_b: Dictionary = sim.state.rift.bag[b].duplicate()
	ok(sim.command(a, "rift", {"do": "leave"}) == "" and c.stock.essence == bag.essence and c.stock.voidglass == bag.voidglass and c.items.size() >= 1 and not SimRift.inside(sim.state, a), "home with everything")
	ok(sim.state.rift.party == [b], "the other one stays")
	sim.state.companies[b].chapter = 2
	ok(sim.command(b, "rift", {"do": "deeper"}) == "", "and goes on alone")
	cash = sim.state.companies[b].cash
	sim.fighter_event(b, {"kind": "down"})
	ok(sim.state.rift.is_empty() and sim.state.companies[b].stock.essence == roundi(bag_b.essence / 3.0) and sim.state.companies[b].cash == cash and sim.state.graves.is_empty(), "death costs two thirds of the bag and closes the Rift")
	ok(sim.state.foes.values().filter(func(f): return World.in_rift(Vector2(f.x, f.y))).is_empty(), "nothing left inside")
	_stand(sim, a, SimRift.gate())
	c.cash = 300.0
	ok(sim.command(a, "rift", {"do": "enter"}) == "" and c.cash == 50.0, "then $250 a chapter")
	sim.hid.wave_at = 0.0
	_run(sim, 3.0)
	ok(sim.state.wave.get("cid", b) != a, "no wave for an empty base")
	# a game saved in there comes back outside, with the haul
	_clear(sim, a)
	var goods: int = sim.state.rift.bag[a].essence + c.stock.essence
	var other := Sim.new(1)
	ok(other.from_save(JSON.parse_string(JSON.stringify(sim.to_save()))) and other.state.rift.is_empty() and other.state.companies[a].stock.essence == goods, "saved inside, loaded outside")
	# someone whose computer is gone
	sim.state.fighters.erase(a)
	_run(sim, 14.0)
	ok(sim.state.rift.is_empty(), "nobody left, closed")
	for d in range(1, 11):
		ok(SimRift.waves(sim, d, 1).all(func(w): return w.size() > 0), "waves at depth %d" % d)
	print("loot by depth: ", range(1, 11).map(func(d): return SimRift.loot(d)))


func _feuds() -> void:
	var sim := Sim.new(8)
	var a := sim.add_company("A", false, "mage")
	var r := sim.add_company("", true, "mage")
	var c: Dictionary = sim.state.companies[a]
	var o: Dictionary = sim.state.companies[r]
	c.cash = 1e5
	ok(sim.command(a, "raid", {"on": r, "squad": 1}).contains("hire"), "nobody for hire in the first 8 minutes")
	_run(sim, 482.0)
	c.cash = 1e5
	_stand(sim, a, Vector2(60, 60))
	ok(o.grudge.is_empty() or o.grudge.get(a, 0.0) < 100.0, "grudges are numbers")
	ok(sim.command(a, "raid", {"on": r, "squad": 4}) != "" and sim.command(a, "raid", {"on": a, "squad": 1}) != "" and sim.command(a, "raid", {"on": 77, "squad": 1}) != "", "nonsense raids")
	var target := 0
	for bid: int in sim.state.builds:
		if sim.state.builds[bid].cid == r and sim.state.builds[bid].kind == "farm":
			target = bid
	sim.fighter_event(a, {"kind": "hit_build", "bid": target, "dmg": 50})
	ok(sim.state.builds[target].hp == Sim.max_hp(sim.state.builds[target]), "no feud, no damage")
	sim.drain_events()
	ok(sim.command(a, "raid", {"on": r, "squad": 1}) == "" and SimFeud.at_war(sim.state, a, r) and SimFeud.at_war(sim.state, r, a) and o.grudge[a] >= 40.0, "a raid starts a feud")
	ok(_seen(sim.drain_events(), "raid", "warn").size() == 1 and sim.command(a, "raid", {"on": r, "squad": 1}) != "", "announced, one at a time")
	_run(sim, 17.0)
	ok(_seen(sim.drain_events(), "raid", "start").size() == 1 and sim.state.foes.values().filter(func(f): return f.get("from", 0) == a).size() == 2, "two thugs arrive")
	_run(sim, 80.0)
	ok(sim.state.raids.is_empty() and _seen(sim.drain_events(), "raid", "over").size() == 1 and sim.state.foes.values().filter(func(f): return f.has("from") and f.act != "dead").is_empty(), "and go again")
	# by hand
	if not sim.state.builds.has(target):
		for bid: int in sim.state.builds:
			if sim.state.builds[bid].cid == r and sim.state.builds[bid].kind in ["farm", "drill", "generator"]:
				target = bid
	var b: Dictionary = sim.state.builds[target]
	_stand(sim, a, Vector2(2, 2))
	var hp: float = b.hp
	sim.fighter_event(a, {"kind": "hit_build", "bid": target, "dmg": 20})
	ok(b.hp == hp, "out of reach")
	_stand(sim, a, Sim.build_pos(b) + Vector2(0, 4))
	sim.fighter_event(a, {"kind": "hit_build", "bid": target, "dmg": 1e9})
	ok(_seen(sim.drain_events(), "build_hit").size() == 1, "the blow is told")
	ok(b.hp < hp and b.hp > hp - 60.0, "a blow counts, a claim doesn't (%.0f)" % (hp - b.hp))
	o.stock.wheat = 400
	var secs := 0.0
	while sim.state.builds.has(target) and secs < 60.0:
		_stand(sim, a, Sim.build_pos(b) + Vector2(0, 4))
		sim.fighter_event(a, {"kind": "hit_build", "bid": target, "dmg": 30})
		_run(sim, 0.4)
		secs += 0.4
	ok(secs > 4.0 and secs < 45.0 and not sim.state.builds.has(target), "a %s falls to a pipe in %.0f s" % [b.kind, secs])
	ok(c.stock.values().any(func(n) -> bool: return int(n) > 0), "and gives up some stock (%s)" % [c.stock])
	var hq := sim.hq_bid(r)
	hp = sim.state.builds[hq].hp
	sim.hurt_rival(a, hq, 50.0)
	sim.hurt_rival(a, -4, NAN)
	_stand(sim, a, sim.hq_pos(r) + Vector2(0, 5))
	sim.fighter_event(a, {"kind": "hit_build", "bid": hq, "dmg": 30})
	ok(sim.state.builds[hq].hp >= hp, "headquarters are off limits")
	var fresh := sim._place(r, "tower", 0, 0)
	sim.hurt_rival(a, fresh, 40.0)
	ok(sim.state.builds[fresh].hp < 340.0, "shots count in a feud")
	var cost := SimFeud.truce_cost(sim.state, a)
	var cash: float = c.cash
	ok(sim.command(a, "truce", {"with": r}) == "" and is_equal_approx(cash - c.cash, cost) and not SimFeud.at_war(sim.state, a, r) and sim.command(a, "truce", {"with": 9}) != "", "truce")
	hp = sim.state.builds[fresh].hp
	sim.hurt_rival(a, fresh, 40.0)
	ok(sim.state.builds[fresh].hp >= hp, "and not after it")
	# a rival with a grudge sends people, with a reason
	sim.state.companies[r].cash = 1e5
	c.cash = 1e5
	for k in ["tower"]:
		_put(sim, a, k)
	for i in 3:
		_put(sim, a, "generator")
	sim.hid.feud.peace = {}
	o.profit = 1000.0
	var said := ""
	var came := 0
	SimFeud.grudge(sim, r, a, 100.0, "shares")
	for i in 60 * 30:
		sim.state.anger = 0.0
		sim.state.wave = {}
		sim.hid.wave_at = 1e9
		o.profit = 1000.0
		sim.step(DT)
		for e: Dictionary in sim.drain_events():
			came += 1 if e.kind == "raid" and e.what == "start" else 0
			if e.kind == "news" and e.text.contains("sent people"):
				said = e.text
	ok(came == 1 and said.contains("shares"), "a grudge comes to a head: " + said)
	ok(o.grudge.get(a, 0.0) < 100.0, "and is let off")


## One tower must hold off the smallest raid most of the time, without anyone there.
	var held := 0
	for s in 6:
		var g := Sim.new(30 + s)
		var p := g.add_company("P", false, "mage")
		var q := g.add_company("Q", false, "mage")
		g.hid.wave_at = 1e9
		g.state.companies[p].cash = 1e5
		g.state.companies[q].cash = 1e5
		_put(g, p, "generator")
		_put(g, p, "farm")
		_put(g, p, "tower")
		g.state.t = 600.0
		ok(g.command(q, "raid", {"on": p, "squad": 1}) == "", "raid %d" % s)
		var lost := 0
		for i in 100 * 30:
			g.step(DT)
			lost += _seen(g.drain_events(), "wrecked").size()
		held += 1 if lost == 0 else 0
	print("one tower against one squad: held %d of 6" % held)
	ok(held >= 4, "one tower is enough")


func _items() -> void:
	var sim := Sim.new(8)
	var a := sim.add_company("A", false, "mage")
	var c: Dictionary = sim.state.companies[a]
	ok(Gear.TRAITS.size() >= 24, "traits")
	for i in 40:
		SimItems.give(sim, a, SimItems.roll(sim, i / 4.0))
	ok(c.items.size() == Defs.ITEMS_MOST and c.stock.essence > 0, "24 at most, the rest is broken up")
	for it: Dictionary in c.items:
		ok((Gear.WEAPONS.has(it.base) or Gear.GUNS.has(it.base)) and it.traits.size() >= 1 and it.tier in [0, 1, 2, 3], "a whole item")
	var sword: Dictionary = c.items.filter(func(it): return not Gear.is_gun(it.base))[0]
	var gun: Dictionary = c.items.filter(func(it): return Gear.is_gun(it.base))[0]
	ok(sim.command(a, "item_equip", {"id": sword.id}) == "" and Gear.held(c).weapon == sword.base and sim.command(a, "item_equip", {"id": gun.id}) == "" and Gear.held(c).gun == gun.base, "in hand")
	ok(sim.command(a, "equip", {"id": "pipe"}) == "" and c.item == 0 and Gear.held(c).weapon == "pipe" and c.gun_item == gun.id, "a plain weapon again")
	ok(sim.command(a, "item_scrap", {"id": gun.id}) == "" and c.gun_item == 0 and c.items.size() == 23 and sim.command(a, "item_scrap", {"id": gun.id}) != "", "scrapped once")
	c.stock = {}
	ok(sim.command(a, "item_reroll", {"id": sword.id, "slot": 0}).contains("essence"), "a reroll takes essence")
	c.stock = {"essence": 99, "voidglass": 9}
	var was: String = sword.traits[0]
	ok(sim.command(a, "item_reroll", {"id": sword.id, "slot": 0}) == "" and sword.traits[0] != was and c.stock.essence < 99 and sim.command(a, "item_reroll", {"id": sword.id, "slot": 7}) != "", "a new trait")


func _chapters() -> void:
	var sim := Sim.new(12)
	var a := sim.add_company("A", false, "mage")
	var c: Dictionary = sim.state.companies[a]
	c.cash = 1e6
	ok(c.chapter == 1 and SimStory.progress(sim.state, a).size() == 3 and SimAnger.can_wake(sim.state, a, "repo").begins_with("First: ") and SimAnger.can_wake(sim.state, a, "board").begins_with("Beat"), "chapter 1")
	for k in ["generator", "refinery"]:
		ok(_put(sim, a, k) != 0, k)
	c.stock.steel = 50
	sim.command(a, "gear", {"id": "sabre"})
	_run(sim, 1.5)
	ok(SimStory.ready(sim.state, a) and SimAnger.can_wake(sim.state, a, "repo") == "" and SimAnger.can_wake(sim.state, a, "warden") != "", "ready for the Repo Man")
	SimStory.beat(sim, a, "repo")
	ok(c.chapter == 2 and _seen(sim.drain_events(), "chapter").size() == 1 and SimStory.build_open(sim.state, a, "armory") == "" and SimStory.build_open(sim.state, a, "shield") != "", "chapter 2 opens the armory")
	SimStory.beat(sim, a, "warden")
	ok(c.chapter == 2, "not before the goals")
	c.jobs = 9
	for cx in 4:
		for cy in 3:
			sim.command(a, "claim", {"cx": cx, "cy": cy})
			sim.command(a, "claim", {"cx": 3 - cx, "cy": 2 - cy})
	ok(_put(sim, a, "factory") != 0, "factory")
	_run(sim, 1.5)
	ok(c.chapter == 3, "a boss beaten early counts later")
	_put(sim, a, "armory")
	SimStory.beat(sim, a, "foreman")
	ok(c.chapter == 4 and _put(sim, a, "exchange") != 0, "chapter 4 opens the trading tower")
	ok(not sim.hid.won and sim.state.win == "board", "money alone doesn't win")
	SimStory.beat(sim, a, "board")
	ok(sim.hid.won and _seen(sim.drain_events(), "won").size() == 1, "the Chairman does")


func _trucks() -> void:
	var sim := Sim.new(12)
	var a := sim.add_company("A", false, "mage")
	var c: Dictionary = sim.state.companies[a]
	c.cash = 1e6
	sim.hid.wave_at = 1e9
	_run(sim, 2.0)
	ok(sim.state.trucks.is_empty(), "no trucks while everything is close")
	for cx in 6:
		sim.command(a, "claim", {"cx": cx, "cy": 1})
	sim.command(a, "claim", {"cx": 4, "cy": 2})
	sim.command(a, "claim", {"cx": 4, "cy": 0})
	for i in 3:
		_put(sim, a, "generator")
	c.auto = {}
	var far := 0
	for h: Dictionary in Checks.help_cells(sim.state, sim.world, a, "refinery"):
		if not h.has("land") and not SimTrucks.is_near(sim.state, a, "refinery", h.x, h.y) and sim.command(a, "build", {"kind": "refinery", "x": h.x, "y": h.y}) == "":
			far = sim.build_at(h.x, h.y)
			break
	ok(far != 0 and sim.state.builds[far].far, "a far refinery")
	c.stock = {"iron_ore": 150, "coal": 150}
	sim.command(a, "make", {"bid": far, "good": "steel"})
	_run(sim, 180.0)
	ok(sim.state.trucks.size() == 2 and c.stock.get("steel", 0) > 20, "trucks feed it and bring the steel home (%d)" % c.stock.get("steel", 0))
	var n: int = c.stock.iron_ore + c.stock.get("steel", 0) + SimTrucks.total(sim.state.builds[far].load) + sim.state.builds[far].feed.get("iron_ore", 0)
	for tr: Dictionary in sim.state.trucks.values():
		n += tr.load.get("iron_ore", 0) + tr.load.get("steel", 0)
	ok(absi(n - 150) <= 2, "nothing is lost on the road (%d of 150)" % n)
	# one is wrecked
	var id := 0
	for i in 60 * 30:
		sim.step(DT)
		for k: int in sim.state.trucks:
			if sim.state.trucks[k].state != "idle" and not sim.state.trucks[k].load.is_empty():
				id = k
		if id != 0:
			break
	sim.drain_events()
	if id != 0:
		SimTrucks.hurt(sim, id, 999.0)
		ok(sim.state.trucks.size() == 1 and sim.state.crates.size() == 1 and _seen(sim.drain_events(), "truck").size() == 2, "a wrecked truck drops a crate")
		_stand(sim, a, Vector2(sim.state.crates[0].x, sim.state.crates[0].y))
		_run(sim, 1.0)
		ok(sim.state.crates.is_empty(), "walk over it to take it")
		_run(sim, 62.0)
		ok(sim.state.trucks.size() == 2, "a new truck after a minute")
	else:
		ok(false, "a truck with a load")
	ok(sim.command(a, "trucks", {"do": "buy"}) == "" and c.trucks == 3 and sim.command(a, "trucks", {"do": "upgrade"}).contains("chapter"), "buy one more")
	c.chapter = 2
	ok(sim.command(a, "trucks", {"upgrade": 1}) == "" and sim.command(a, "trucks", {"upgrade": 1}) == "" and sim.command(a, "trucks", {"upgrade": 1}) != "" and sim.command(a, "trucks", {}) != "", "two upgrades")
	# a warehouse beside it ends the driving
	for h: Dictionary in Checks.help_cells(sim.state, sim.world, a, "warehouse"):
		if Vector2(h.x, h.y).distance_to(Vector2(sim.state.builds[far].x, sim.state.builds[far].y)) < 7.0 and sim.command(a, "build", {"kind": "warehouse", "x": h.x, "y": h.y}) == "":
			break
	ok(not sim.state.builds[far].far, "a warehouse brings it close")
	_run(sim, 40.0)
	ok(sim.state.trucks.is_empty(), "the trucks go home")


func _mail() -> void:
	print("mails written: ", SimLetters.count())
	ok(SimLetters.count() >= 60, "60 mails")
	for k: String in SimLetters.ALL:
		for d: Dictionary in SimLetters.ALL[k]:
			ok(d.subject != "" and d.text.length() > 40 and d.choices.all(func(x): return x.size() == 3 and x[2] is Dictionary), "a whole letter: " + k)
	var sim := Sim.new(12)
	var a := sim.add_company("A", false, "mage")
	sim.add_company("", true, "mage")
	var c: Dictionary = sim.state.companies[a]
	var last := -100.0
	var seen := {}
	for i in 1500 * 30:
		sim.step(DT)
		for e: Dictionary in _seen(sim.drain_events(), "mail"):
			ok(sim.state.t - last >= 40.0, "never two within 40 s")
			last = sim.state.t
			var m: Dictionary = c.mail[-1]
			ok(e.id == m.id and not m.text.contains("{") and not m.subject.contains("{"), "filled in: " + m.text)
			ok(not seen.has(m.subject + m.text), "not the same one again: " + m.subject)
			seen[m.subject + m.text] = true
	ok(c.mail.size() >= 6 and c.mail[0].from == "board" and c.mail[0].t < 30.0, "letters come (%d in 25 minutes)" % c.mail.size())
	# every choice of every letter works
	c.cash = 1e6
	sim._second(a)
	for k: String in SimLetters.ALL:
		for i in SimLetters.ALL[k].size():
			for j in SimLetters.ALL[k][i].choices.size():
				var box := SimMail._box(sim, a)
				box.sent = {}
				for q in SimLetters.ALL[k].size():
					box.sent["%s/%d" % [k, q]] = sim.state.t if q != i else -INF
				ok(SimMail._write(sim, a, box, k, {"who": 2, "n": "$5", "what": "drill", "item": "sword", "depth": 2}), "writes " + k)
				var m: Dictionary = c.mail[-1]
				ok(not m.text.contains("{") and sim.command(a, "mail_choose", {"id": m.id, "choice": "zzz"}) != "", "nonsense answer")
				var no := sim.command(a, "mail_choose", {"id": m.id, "choice": m.choices[j].id})
				ok(no == "" and m.reply != "" and m.read, "%s/%s: %s" % [k, m.choices[j].id, no])
				ok(sim.command(a, "mail_choose", {"id": m.id, "choice": m.choices[j].id}) != "", "one answer each")
				c.loans = []
				c.insured = false
	ok(c.mail.size() <= 40, "40 at most")


func _speed() -> void:
	var sim := Sim.new(9)
	for i in 8:
		sim.add_company("", true, Defs.CEOS.keys()[i % 3])
	# give everyone money until the map is full
	while sim.state.builds.size() < 300 and sim.state.t < 1500.0:
		for c: Dictionary in sim.state.companies.values():
			c.cash = maxf(c.cash, 3000.0)
		sim.step(DT)
	for cid: int in sim.state.companies:       # more on the road than a normal game has
		var n := 0
		sim.state.companies[cid].trucks = 3
		for bid: int in sim.state.builds:
			var b: Dictionary = sim.state.builds[bid]
			if b.cid == cid and b.kind in SimTrucks.PRODUCERS and n < 6:
				b.far = true
				n += 1
	SimTrucks.mark(sim)
	_run(sim, 8.0)
	print("trucks on the road: %d" % sim.state.trucks.size())
	ok(sim.state.trucks.size() >= 20, "20 trucks")
	var foes := sim.foes
	for k in 2:
		var times := PackedInt32Array()
		var spent := 0
		var worst := 0
		sim.foes = foes if k == 0 else null
		for i in 3600:
			var t0 := Time.get_ticks_usec()
			sim.step(DT)
			spent += Time.get_ticks_usec() - t0
			times.append(Time.get_ticks_usec() - t0)
			worst = maxi(worst, times[-1])
			sim.drain_events()
		print("speed %s: 8 companies, %d buildings, %d foes: %.3f ms a step, 99%% under %.1f ms, worst %.1f ms" % ["with fighting" if k == 0 else "rules only", sim.state.builds.size(), sim.state.foes.size(), spent / 3.6e6, _most(times) / 1000.0, worst / 1000.0])
		ok(k == 0 or spent / 3.6e6 < 3.0, "rules under 3 ms a step (a step has 33; about 1 on a quiet machine)")


func _most(times: PackedInt32Array) -> int:
	times.sort()
	return times[int(times.size() * 0.99)]
