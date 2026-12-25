class_name SimMarket
extends RefCounted
## The shared market, news that moves it, and delivery contracts. Everything lives in sim.state / sim.hid.

const SPREAD := 1.22                  # must stay above the best sell_rate, or buying and selling back would pay
const EXCHANGE := 0.12
const DEPTH := {"crop": 240.0, "ore": 240.0, "food": 110.0, "made": 240.0, "rift": 90.0}   # units that move a price by a factor of e
const DEPTH_AMMO := 1600.0
const DEPTH_TOP := 90.0               # for advanced goods
const DRIFT := 0.0032                  # share of the gap to normal closed per second
## Prices for goods whose Defs price is below what their ingredients cost. Raise them in Defs and these stop mattering.
const FAIR := {"parts": 170, "arms": 200, "golem": 420}
const NEWS := [
	{"up": "Drought in the south", "down": "Record harvest abroad", "kind": "crop"},
	{"up": "A mine collapsed across the border", "down": "Cheap imports are flooding in", "kind": "ore"},
	{"up": "Festival season makes everyone hungry", "down": "A food scare empties the restaurants", "kind": "food"},
	{"up": "The army is stocking up", "down": "Peace talks go well", "kind": "made"}]


static func base(good: String) -> int:
	return maxi(Defs.GOODS[good].base, FAIR.get(good, 0))


static func depth(sim: Sim, good: String) -> float:
	return (DEPTH_AMMO if good == "ammo" else DEPTH_TOP if Defs.GOODS[good].tier == 2 else DEPTH[Defs.GOODS[good].kind]) * (0.75 + 0.25 * sim.state.companies.size())


## What news does to the normal price right now.
static func demand(sim: Sim, good: String) -> float:
	var m := 1.0
	for s in sim.hid.shocks:
		if s.good == good and sim.state.t >= s.from:
			m *= s.mul
	return m


static func open(sim: Sim) -> bool:
	return not sim.state.policy.has("holiday")


## What this company gets for each dollar of the market price: its deals skill and its trading tower.
static func sell_rate(state: Dictionary, cid: int) -> float:
	return state.companies[cid].get("sell_rate", 1.0)


static func buy_price(sim: Sim, good: String) -> float:
	return sim.state.market[good].price * SPREAD


static func step(sim: Sim, dt: float) -> void:
	var t: float = sim.state.t
	var write := int(t / 5.0) != int((t - dt) / 5.0)
	var pull := 1.0 - exp(-DRIFT * dt)
	for g: String in Defs.GOODS:
		var m: Dictionary = sim.state.market[g]
		var want := base(g) * demand(sim, g)
		m.price = clampf(m.price + (want - m.price) * pull + sim.rnd(-1, 1) * base(g) * 0.004, base(g) * 0.15, base(g) * 5.0)
		sim.hid.avg[g] = lerpf(sim.hid.avg.get(g, m.price), m.price, dt / 45.0)
		if write:
			m.hist.append(snappedf(m.price, 0.01))
			if m.hist.size() > 60:
				m.hist.pop_front()
	sim.hid.shocks = sim.hid.shocks.filter(func(s): return t < s.until)
	if t >= sim.hid.news_at:
		sim.hid.news_at = t + sim.rnd(75, 150)
		_make_news(sim)
	for s in sim.hid.shocks:
		if not s.told and t >= s.from:
			s.told = true
			sim.news("%s: %s prices %s" % [s.why, Defs.GOODS[s.good].title.to_lower(), "jump" if s.mul > 1.0 else "slump"])
	_contracts(sim, t)


static func _make_news(sim: Sim) -> void:
	var n: Dictionary = NEWS[int(sim.rnd(0, NEWS.size() - 0.001))]
	var goods := Defs.GOODS.keys().filter(func(g): return Defs.GOODS[g].kind == n.kind and not Defs.GOODS[g].get("rift", false))
	var good: String = goods[int(sim.rnd(0, goods.size() - 0.001))]
	var up := sim.rnd() < 0.6
	var from: float = sim.state.t + sim.rnd(25, 40)
	sim.news("Rumour: %s prices may %s in about 30 seconds" % [Defs.GOODS[good].title.to_lower(), "rise" if up else "fall"])
	if sim.rnd() < 0.15:
		return   # only talk
	sim.hid.shocks.append({"good": good, "mul": sim.rnd(1.5, 2.2) if up else sim.rnd(0.45, 0.7), "from": from, "until": from + sim.rnd(80, 150),
		"why": n.up if up else n.down, "told": false})


## Sells up to n, one unit at a time so a big sale gets a worse average. Returns {"n","money"}.
static func sell(sim: Sim, cid: int, good: String, n: int, floor_price := 0.0) -> Dictionary:
	var c: Dictionary = sim.state.companies[cid]
	var m: Dictionary = sim.state.market[good]
	var k := 1.0 - 1.0 / depth(sim, good)
	var low := base(good) * 0.15
	n = mini(n, int(c.stock.get(good, 0)))
	var money := 0.0
	var done := 0
	while done < n and m.price >= floor_price:
		money += m.price
		m.price = maxf(low, m.price * k)
		done += 1
	c.stock[good] = int(c.stock.get(good, 0)) - done
	if money > 2500.0 and money > c.worth * 0.04:
		SimMail.on(sim, cid, "big_sale", {"n": Defs.fmt(money)})
	return {"n": done, "money": money * sell_rate(sim.state, cid)}


## What n units would cost, without buying them.
static func quote(sim: Sim, good: String, n: int) -> float:
	var p: float = sim.state.market[good].price
	var k := 1.0 - 1.0 / depth(sim, good)
	var sum := 0.0
	for i in n:
		p = minf(base(good) * 5.0, p / k)
		sum += p * SPREAD
	return sum


static func command(sim: Sim, cid: int, what: String, args: Dictionary) -> String:
	var c: Dictionary = sim.state.companies[cid]
	var n := Sim.num(args, "n")
	if what == "deliver":
		return _deliver(sim, cid, Sim.num(args, "id"), n)
	var good := Sim.word(args, "good")
	if not Defs.GOODS.has(good) or not Defs.trades(good):
		return "Nobody trades that"
	if what == "auto":
		var f := Sim.num(args, "floor")
		if f < 0:
			return "That isn't a price"
		c.auto[good] = f
		return ""
	if what == "keep":
		if n < 0:
			return "That isn't an amount"
		c.keep[good] = mini(n, 99999)
		return ""
	if n <= 0:
		return "How many?"
	if not open(sim):
		return "The market is closed for the holiday"
	if what == "sell":
		if int(c.stock.get(good, 0)) <= 0:
			return "You have none to sell"
		var got := sell(sim, cid, good, n)
		sim.pay(cid, got.money, "Sold %d %s" % [got.n, Defs.GOODS[good].title.to_lower()])
		return ""
	n = mini(n, sim.room(cid, good))
	if n <= 0:
		return "Your storage is full"
	var cost := quote(sim, good, n)
	if cost > c.cash:
		return "You need %s more" % Defs.fmt(ceilf(cost - c.cash))
	var m: Dictionary = sim.state.market[good]
	m.price = minf(base(good) * 5.0, m.price / pow(1.0 - 1.0 / depth(sim, good), n))
	sim.pay(cid, -cost, "Bought %d %s" % [n, Defs.GOODS[good].title.to_lower()])
	sim.add_stock(cid, good, n)
	if not c.ai:                         # you bought it to use it, so don't sell it straight back
		c.keep[good] = maxi(int(c.keep.get(good, 0)), int(c.stock[good]))
	return ""


## Goods this company's own plants need: automatic selling leaves them alone.
static func reserve(sim: Sim, cid: int) -> Dictionary:
	var keep := {}
	if SimGrowth.has_build(sim.state, cid, "reactor"):
		keep.crystal = 20
	for b: Dictionary in sim.state.builds.values():
		if b.cid == cid and b.on and Defs.RECIPES.has(b.make):
			var need: Dictionary = Defs.RECIPES[b.make]["in"]
			for g: String in need:
				keep[g] = keep.get(g, 0) + need[g] * (12 if b.get("far", false) else 5)
	return keep


static func auto_sell(sim: Sim, cid: int) -> void:
	if not open(sim):
		return
	var c: Dictionary = sim.state.companies[cid]
	var keep := reserve(sim, cid)
	var total := 0.0
	for g: String in c.stock:
		var f: int = c.auto.get(g, 0)
		if f <= 0 or not Defs.trades(g):
			continue
		var spare := int(c.stock[g]) - maxi(mini(keep.get(g, 0), int(c.cap * 0.6)), int(c.keep.get(g, 0)))
		if spare > 0 and sim.state.market[g].price >= f:
			total += sell(sim, cid, g, spare, f).money
	if total > 0.0:
		sim.pay(cid, total, "Sales")


# ---------------------------------------------------------------- contracts

static func _contracts(sim: Sim, t: float) -> void:
	for d: Dictionary in sim.state.contracts.duplicate():
		if t >= d.ends:
			for cid: int in d.done:
				sim.add_stock(cid, d.good, mini(d.done[cid], sim.room(cid, d.good)))
			sim.state.contracts.erase(d)
	if t < sim.hid.deal_at:
		return
	sim.hid.deal_at = t + sim.rnd(60, 110)
	if sim.state.contracts.size() >= 3 or sim.state.companies.is_empty():
		return
	var top := 0 if t < 300.0 else (1 if t < 840.0 else 2)
	var goods := Defs.GOODS.keys().filter(func(g): return Defs.GOODS[g].tier <= top and Defs.GOODS[g].tier >= top - 1 and Defs.trades(g) and not Defs.GOODS[g].get("rift", false))
	var good: String = goods[int(sim.rnd(0, goods.size() - 0.001))]
	var value := sim.rnd(130, 230) * (1.0 + t / 500.0)
	var n := clampi(roundi(value / base(good)), 4, 300 if good == "ammo" else [90, 90, 45][Defs.GOODS[good].tier])
	var bonus := minf(0.3, t / 4000.0)        # early customers are stingy
	sim.state.contracts.append({"id": sim.new_id(), "good": good, "n": n, "pay": roundi(n * base(good) * sim.rnd(1.25, 1.55 + bonus) / 10.0) * 10,
		"ends": t + sim.rnd(150, 240), "done": {}})
	sim.news(("Contract: deliver %d %s for %s" if Sim.together(sim.state) else "Contract: deliver %d %s for %s. First to finish is paid") % [n, Defs.GOODS[good].title.to_lower(), Defs.fmt(sim.state.contracts[-1].pay)])


static func _deliver(sim: Sim, cid: int, id: int, n: int) -> String:
	for d: Dictionary in sim.state.contracts:
		if d.id != id:
			continue
		var have := int(sim.state.companies[cid].stock.get(d.good, 0))
		var give := mini(mini(n, have), d.n - int(d.done.get(cid, 0)))
		if give <= 0:
			return "You have no %s to deliver" % Defs.GOODS[d.good].title.to_lower()
		sim.add_stock(cid, d.good, -give)
		d.done[cid] = int(d.done.get(cid, 0)) + give
		if d.done[cid] >= d.n:
			sim.pay(cid, d.pay, "Contract")
			sim.state.companies[cid].jobs += 1
			SimMail.on(sim, cid, "contract", {"n": Defs.fmt(d.pay)})
			SimGrowth.add_xp(sim, cid, 22.0 + minf(120.0, d.pay / 22.0), "Contract")
			sim.news("%s finished the %s contract" % [sim.state.companies[cid].name, Defs.GOODS[d.good].title.to_lower()])
			for other: int in d.done:       # the others take their goods home
				if other != cid:
					sim.add_stock(other, d.good, mini(d.done[other], sim.room(other, d.good)))
					SimFeud.grudge(sim, other, cid, 18.0, "poach")
					SimMail.on(sim, other, "poached", {"who": cid, "what": Defs.GOODS[d.good].title.to_lower()})
			sim.state.contracts.erase(d)
		return ""
	return "That contract is gone"
