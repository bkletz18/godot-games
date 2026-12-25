class_name SimFinance
extends RefCounted
## Bank, lending, insurance, shares, shorts, auctions and takeovers.

const INSURED := 0.7                  # part of a wrecked building's cost that insurance pays back
const STEP := 1.02                    # each share traded moves the price 2%
const FEE := 1.04                     # buying costs this much over the price
const DIVIDEND := 0.1
const YOUNG := 1.8                    # early on, sellers want this much on top: they know a company will grow
const YOUNG_FOR := 540.0              # and that fades with this many seconds
const RELIEF := 600                   # the bank always has this for a company with nothing left
const TRIBUTE := 0.25                 # of a subsidiary's profit


## Cash, land, buildings, goods and holdings, less debts. Founder shares count against the 60 a founder starts with,
## so selling your own shares brings in cash without making you richer.
static func worth(sim: Sim, cid: int) -> float:
	var c: Dictionary = sim.state.companies[cid]
	var w: float = c.cash
	for key: String in sim.hid.paid:
		if sim.state.claims.get(key, 0) == cid:
			w += sim.hid.paid[key] * 0.6
	for b: Dictionary in sim.state.builds.values():
		if b.cid == cid:
			w += Sim.invested(b) * 0.5 * clampf(b.hp / Sim.max_hp(b), 0.0, 1.0)
	for i in range(1, c.machine + 1):
		w += Defs.MACHINES[i].cost * 0.5
	if c.robots:
		w += Defs.ROBOTS_COST * 0.5
	for i in c.hq_level:
		w += Sim.HQ_COST[i] * 0.5
	for id: String in c.research:
		w += Defs.RESEARCH[id].cost * 0.4
	for g: String in c.stock:
		w += int(c.stock[g]) * minf(sim.state.market[g].price, SimMarket.base(g)) * 0.7
	for other: int in sim.state.companies:
		var o: Dictionary = sim.state.companies[other]
		var n := int(o.shares.get(cid, 0)) - (60 if other == cid else 0)
		w += n * (minf(o.price, sim.hid.fair.get(other, 0.0)) if n > 0 else sim.hid.fair.get(other, 0.0))
		for l: Dictionary in o.loans:
			if other == cid:
				w -= l.left
			elif l.from == cid:
				w += l.left * (0.9 if l.missed == 0 else 0.5)
	for s: Dictionary in c.shorts:
		w += short_value(sim, s)
	for a: Dictionary in sim.state.auctions:
		if a.by == cid:
			w += a.bid
	return w


static func fair_target(sim: Sim, cid: int) -> float:
	var c: Dictionary = sim.state.companies[cid]
	return maxf(1.0, (c.worth + c.profit * 8.0 * (0.75 if c.owner else 1.0)) / 100.0)


static func debt(c: Dictionary) -> float:
	var sum := 0.0
	for l: Dictionary in c.loans:
		sum += l.left
	return sum


static func set_limit(sim: Sim, cid: int) -> void:
	var c: Dictionary = sim.state.companies[cid]
	c.debt_limit = _limit(c)
	if c.debt_limit < RELIEF and needy(sim, cid):
		c.debt_limit = RELIEF
	c.weak = weak(sim, cid)


static func _limit(c: Dictionary) -> int:
	return maxi(0, roundi((500.0 + (c.worth + debt(c)) * 0.5 - debt(c)) / 10.0) * 10)


## Nothing in the till, nothing on the shelves, nothing coming in: the bank's emergency desk still lends a little, once every 4 minutes.
static func needy(sim: Sim, cid: int) -> bool:
	var c: Dictionary = sim.state.companies[cid]
	if c.cash > 350.0 or c.profit > 80.0 or sim.state.t < SimGrowth.book(sim, cid).relief:
		return false
	var goods := 0.0
	for g: String in c.stock:
		goods += int(c.stock[g]) * sim.state.market[g].price
	return goods < 200.0


## Interest per minute on a new bank loan.
static func rate(sim: Sim, cid: int, extra := 0.0) -> float:
	var c: Dictionary = sim.state.companies[cid]
	var lean := clampf((debt(c) + extra) / maxf(1000.0, c.worth + debt(c) + extra), 0.0, 1.0)
	var r := 0.012 + 0.05 * lean
	for l: Dictionary in c.loans:
		r += 0.01 * l.missed
	return snappedf(r * (0.7 if Sim.perk(sim.state, cid, "banker") else 1.0) * (1.0 - Checks.skill(sim.state, cid, "loan")), 0.0001)


## Per minute.
static func premium(sim: Sim, cid: int) -> float:
	var value := 0.0
	for b: Dictionary in sim.state.builds.values():
		if b.cid == cid and b.kind != "hq":
			value += Sim.invested(b)
	var risk: float = 0.003 + 0.012 * sim.state.anger / 100.0
	if not sim.state.wave.is_empty() or sim.state.boss != 0:
		risk *= 2.5
	return (5.0 + value * risk) * (0.5 if Sim.perk(sim.state, cid, "lawyer") else 1.0)


## In trouble: rivals may then buy shares straight from the founder.
static func weak(sim: Sim, cid: int) -> bool:
	var c: Dictionary = sim.state.companies[cid]
	for l: Dictionary in c.loans:
		if l.missed > 0:
			return true
	return sim.hid.down.get(cid, 0.0) > sim.state.t - 120.0 and sim.hid.down.get(cid, 0.0) > 0.0


static func step(sim: Sim, dt: float) -> void:
	var t: float = sim.state.t
	for cid: int in sim.state.companies:
		var c: Dictionary = sim.state.companies[cid]
		var phase: float = t + cid * 7.0          # companies pay at different moments
		var before := phase - dt
		var led: Array = sim.hid.led[cid]
		if int(phase / 5.0) != int(before / 5.0):
			led.append(0.0)
			if led.size() > 13:
				led.pop_front()
		var sum := 0.0
		for x: float in led:
			sum += x
		c.profit = lerpf(c.profit, sum * 60.0 / clampf(t, 20.0, 62.0), 0.1)
		# steady income: only what comes and goes by itself, over two minutes, so one big sale does not move it
		var even: Array = sim.hid.get_or_add("steady", {}).get_or_add(cid, [0.0])
		if int(phase / 5.0) != int(before / 5.0):
			even.append(0.0)
			if even.size() > Sim.STEADY_SPAN + 1:
				even.pop_front()
		var flat := 0.0
		for x: float in even:
			flat += x
		c.steady = lerpf(float(c.get("steady", 0.0)), flat * 60.0 / clampf(t, 20.0, Sim.STEADY_SPAN * 5.0 + 2.0), 0.1)
		if int(phase / 60.0) != int(before / 60.0):
			_payday(sim, cid)
		if int(phase / 120.0) != int(before / 120.0):
			_dividend(sim, cid)
		if c.owner != 0 and int(phase / 30.0) != int(before / 30.0) and c.profit > 0.0:
			var cut := minf(c.cash, c.profit * 0.5 * (TRIBUTE + Checks.skill(sim.state, c.owner, "dividend")))
			sim.pay(cid, -cut, "To your owner")
			sim.pay(c.owner, cut, "From " + c.name)
		set_limit(sim, cid)
		# price: worth and profit, times what traders feel like
		sim.hid.fair[cid] = lerpf(sim.hid.fair[cid], fair_target(sim, cid), 0.05)
		sim.hid.mood[cid] = lerpf(sim.hid.mood[cid], 1.0, 0.006)
		c.price = maxf(0.5, sim.hid.fair[cid] * sim.hid.mood[cid])
		if int(phase / 5.0) != int(before / 5.0):
			c.price_hist.append(snappedf(c.price, 0.01))
			if c.price_hist.size() > 60:
				c.price_hist.pop_front()
		c.offers = c.offers.filter(func(o): return t < o.ends)
		for i in range(c.shorts.size() - 1, -1, -1):
			var s: Dictionary = c.shorts[i]
			if sim.state.companies[s.on].price >= s.at * 1.95:
				_cover(sim, cid, i)
				sim.news("%s's bet against %s blew up" % [c.name, sim.state.companies[s.on].name])
	for a: Dictionary in sim.state.auctions.duplicate():
		if t >= a.ends:
			_end_auction(sim, a)


static func _payday(sim: Sim, cid: int) -> void:
	var c: Dictionary = sim.state.companies[cid]
	sim.pay(cid, -c.wages, "Wages")
	if c.insured:
		var p := premium(sim, cid)
		if c.cash >= p:
			sim.pay(cid, -p, "Insurance premium")
		else:
			c.insured = false
			sim.news("%s can't pay its insurance and is no longer covered" % c.name)
	for l: Dictionary in c.loans.duplicate():
		var interest: float = l.left * l.rate
		var part := minf(l.left, maxf(25.0, l.left * 0.05))
		if c.cash >= interest + part:
			sim.pay(cid, -interest, "Interest")
			sim.pay(cid, -part, "Loan payment", false)
			l.left -= part
			l.missed = 0
			if l.from != 0:
				sim.pay(l.from, interest, "Interest from " + c.name)
				sim.pay(l.from, part, "Loan payment from " + c.name, false)
			if l.left < 1.0:
				c.loans.erase(l)
			continue
		l.missed += 1
		l.left += interest * 1.5
		sim.news("%s missed a loan payment" % c.name)
		SimMail.on(sim, cid, "missed")
		if l.missed >= 3:
			_foreclose(sim, cid, l)


static func _dividend(sim: Sim, cid: int) -> void:
	var c: Dictionary = sim.state.companies[cid]
	if c.profit <= 0.0:
		return
	var each: float = minf(c.profit * 2.0 * DIVIDEND, c.cash) / 100.0
	for who: int in c.shares:
		if who != 0 and who != cid and c.shares[who] > 0:
			sim.pay(cid, -each * c.shares[who], "Dividend", true, Vector2.INF, true)
			sim.pay(who, each * c.shares[who], "Dividend from " + c.name)


static func _foreclose(sim: Sim, cid: int, l: Dictionary) -> void:
	if Sim.together(sim.state):           # nobody to sell the land to: the debt just grows
		return
	for id: int in sim.hid.auct:
		if sim.hid.auct[id].cid == cid:
			return
	var c: Dictionary = sim.state.companies[cid]
	var home := Vector2i((sim.hq_pos(cid) / Defs.CELL / Defs.CLAIM).floor())
	var pick := Vector2i(-1, -1)
	var far := 0.0
	for p in sim.claims_of(cid):
		var d := Vector2(p - home).length()
		if p != home and d > far:
			far = d
			pick = p
	if pick.x < 0:
		# nothing left but the office: the bank sells the founder's shares instead
		var n := mini(20, int(c.shares.get(cid, 0)))
		var got := 0.0
		for i in n:
			got += c.price
			_nudge(sim, cid, -1)
		c.shares[cid] = int(c.shares.get(cid, 0)) - n
		c.shares[0] = int(c.shares.get(0, 0)) + n
		_settle(sim, cid, l, got)
		l.missed = 0
		if n > 0:
			sim.news("The bank sold %d of %s's own shares to cover its debt" % [n, c.name])
		_control(sim, cid)
		return
	var id := sim.new_id()
	sim.state.auctions.append({"id": id, "claim": "%d,%d" % [pick.x, pick.y], "bid": roundi(sim.claim_value(pick.x, pick.y) * 0.4), "by": 0, "ends": sim.state.t + 45.0})
	sim.hid.auct[id] = {"cid": cid, "loan": l.id}
	SimMail.on(sim, cid, "auction")
	sim.news("%s can't pay its debts. A piece of its land is up for auction" % c.name)


## Money towards a loan; anything left over goes to the borrower.
static func _settle(sim: Sim, cid: int, l: Dictionary, money: float) -> void:
	var c: Dictionary = sim.state.companies[cid]
	var part := minf(money, l.left)
	l.left -= part
	if l.from != 0:
		sim.pay(l.from, part, "Loan payment from " + c.name, false)
	if l.left < 1.0:
		c.loans.erase(l)
	if money > part:
		sim.pay(cid, money - part, "Left over from the sale", false)


static func _end_auction(sim: Sim, a: Dictionary) -> void:
	sim.state.auctions.erase(a)
	var info: Dictionary = sim.hid.auct[a.id]
	sim.hid.auct.erase(a.id)
	var c: Dictionary = sim.state.companies[info.cid]
	var loan := {}
	for l: Dictionary in c.loans:
		if l.id == info.loan:
			loan = l
	var p: PackedStringArray = a.claim.split(",")
	if loan.is_empty() or loan.missed == 0 or sim.state.claims.get(a.claim, 0) != info.cid:
		if a.by != 0:
			sim.pay(a.by, a.bid, "Auction called off", false)
		sim.news("%s paid up. The auction is off" % c.name)
		return
	if a.by == info.cid:
		_settle(sim, info.cid, loan, a.bid)
	else:
		sim.move_claim(int(p[0]), int(p[1]), a.by, a.bid)
		_settle(sim, info.cid, loan, a.bid)
		if a.by != 0:
			sim.news("%s bought %s's land for %s" % [sim.state.companies[a.by].name, c.name, Defs.fmt(a.bid)])
		else:
			sim.news("Nobody wanted %s's land. The bank cleared it" % c.name)
	loan.missed = 0


# ---------------------------------------------------------------- shares

static func _nudge(sim: Sim, of: int, n: float) -> void:
	sim.hid.mood[of] = clampf(sim.hid.mood[of] * pow(STEP, n), 0.05, 20.0)
	sim.state.companies[of].price = maxf(0.5, sim.hid.fair[of] * sim.hid.mood[of])


static func premium_young(t: float) -> float:
	return YOUNG * exp(-t / YOUNG_FOR)


## Cost of n shares bought one by one.
static func share_cost(sim: Sim, of: int, n: int) -> float:
	return sim.state.companies[of].price * STEP * (pow(STEP, n) - 1.0) / (STEP - 1.0) * FEE * (1.0 + premium_young(sim.state.t))


static func short_value(sim: Sim, s: Dictionary) -> float:
	return maxf(0.0, s.n * (2.0 * s.at - sim.state.companies[s.on].price))


static func _cover(sim: Sim, cid: int, i: int) -> float:
	var c: Dictionary = sim.state.companies[cid]
	var s: Dictionary = c.shorts[i]
	var cost := share_cost(sim, s.on, s.n) / (1.0 + premium_young(sim.state.t))      # borrowed shares go back without the premium
	var back := maxf(0.0, s.n * 2.0 * s.at - cost)
	_nudge(sim, s.on, s.n)
	c.shorts.remove_at(i)
	sim.pay(cid, back, "Closed a short", false)
	return back - s.n * s.at


## Hands over or returns control after any change of holdings.
static func _control(sim: Sim, of: int) -> void:
	var c: Dictionary = sim.state.companies[of]
	var boss := 0
	for who: int in c.shares:
		if who != 0 and who != of and c.shares[who] > 50:
			boss = who
	if boss == c.owner:
		return
	if boss == 0:
		sim.news("%s is independent again" % c.name)
	else:
		var b: Dictionary = sim.state.companies[boss]
		if b.owner == of:
			b.owner = 0      # the tables turn: nobody can own their owner
		sim.news("%s has taken over %s" % [b.name, c.name])
		SimGrowth.add_xp(sim, boss, 250.0, "Took over " + c.name)
		sim.emit_event({"kind": "takeover", "of": of, "by": boss})
		SimMail.on(sim, boss, "takeover", {"who": of})
		SimMail.on(sim, of, "owned", {"who": boss})
	c.owner = boss


static func _hold(c: Dictionary, who: int, n: int) -> void:
	c.shares[who] = int(c.shares.get(who, 0)) + n
	if c.shares[who] == 0 and who != 0:
		c.shares.erase(who)


static func command(sim: Sim, cid: int, what: String, args: Dictionary) -> String:
	var c: Dictionary = sim.state.companies[cid]
	var companies: Dictionary = sim.state.companies
	var n := Sim.num(args, "n")
	match what:
		"loan":
			var amount := Sim.num(args, "amount")
			if amount < 100:
				return "The bank lends %s or more" % Defs.fmt(100)
			set_limit(sim, cid)
			if amount > c.debt_limit:
				return "The bank will lend you %s at most" % Defs.fmt(c.debt_limit)
			if c.loans.size() >= 8 and not needy(sim, cid):
				return "You have enough loans already"
			if amount > _limit(c):
				SimGrowth.book(sim, cid).relief = sim.state.t + 240.0
			c.loans.append({"id": sim.new_id(), "from": 0, "left": float(amount), "rate": rate(sim, cid, amount), "missed": 0})
			sim.pay(cid, amount, "Bank loan", false)
			set_limit(sim, cid)
			return ""
		"repay":
			for l: Dictionary in c.loans:
				if l.id == Sim.num(args, "id"):
					var sum := minf(minf(Sim.num(args, "amount"), ceilf(l.left)), c.cash)
					if sum <= 0.0:
						return "How much?"
					sum = minf(sum, l.left)
					l.left -= sum
					l.missed = 0 if sum >= l.left * 0.05 else l.missed
					sim.pay(cid, -sum, "Repaid", false)
					if l.from != 0:
						sim.pay(l.from, sum, "Loan payment from " + c.name, false)
					if l.left < 1.0:
						c.loans.erase(l)
					return ""
			return "You don't have that loan"
		"insure":
			if not args.get("on") is bool:
				return "On or off?"
			if args.on == c.insured:
				return ""
			if args.on:
				var p := premium(sim, cid)
				if c.cash < p:
					return "The first minute costs %s" % Defs.fmt(ceilf(p))
				sim.pay(cid, -p, "Insurance premium")
			c.insured = args.on
			return ""
		"gift":
			var to := Sim.num(args, "to")
			var amount := Sim.num(args, "amount")
			if not companies.has(to) or to == cid:
				return "To whom?"
			if amount <= 0:
				return "How much?"
			if c.cash < amount:
				return "You don't have that much"
			sim.pay(cid, -amount, "Gift to " + companies[to].name, false)
			sim.pay(to, amount, "Gift from " + c.name, false)
			SimFeud.grudge(sim, to, cid, -minf(60.0, 1500.0 * amount / maxf(2000.0, companies[to].worth)), "")
			sim.hid.gifts[to][cid] = sim.hid.gifts[to].get(cid, 0.0) + amount
			return ""
		"lend":
			var to := Sim.num(args, "to")
			var amount := Sim.num(args, "amount")
			var r = args.get("rate")
			if not companies.has(to) or to == cid:
				return "To whom?"
			if amount < 100:
				return "Lend %s or more" % Defs.fmt(100)
			if not (r is float or r is int) or not is_finite(r) or r < 0.0 or r > 0.2:
				return "The rate has to be between 0% and 20% a minute"
			if c.cash < amount:
				return "You don't have that much"
			var offers: Array = companies[to].offers.filter(func(o): return o.from != cid)
			if offers.size() >= 8:
				return "They have too many offers already"
			offers.append({"id": sim.new_id(), "from": cid, "amount": amount, "rate": float(r), "ends": sim.state.t + 60.0})
			companies[to].offers = offers
			return ""
		"accept_loan":
			for o: Dictionary in c.offers:
				if o.id == Sim.num(args, "id"):
					if companies[o.from].cash < o.amount:
						return "They no longer have the money"
					if c.loans.size() >= 8:
						return "You have enough loans already"
					c.offers.erase(o)
					sim.pay(o.from, -o.amount, "Loan to " + c.name, false)
					sim.pay(cid, o.amount, "Loan from " + companies[o.from].name, false)
					c.loans.append({"id": sim.new_id(), "from": o.from, "left": float(o.amount), "rate": o.rate, "missed": 0})
					return ""
			return "That offer is gone"
		"shares_buy":
			var of := Sim.num(args, "of")
			if not companies.has(of):
				return "No such company"
			if n <= 0 or n > 100:
				return "How many?"
			var o: Dictionary = companies[of]
			var pool := int(o.shares.get(0, 0))
			if n <= pool:
				var cost := share_cost(sim, of, n)
				if cost > c.cash:
					return "You need %s more" % Defs.fmt(ceilf(cost - c.cash))
				sim.pay(cid, -cost, "Shares in " + o.name, false)
				_hold(o, 0, -n)
			else:
				if pool > 0:
					return "Only %d are for sale" % pool
				if of == cid or not weak(sim, of):
					return "Nobody is selling. A company in trouble can be forced to"
				if n > int(o.shares.get(of, 0)):
					return "The founder has only %d left" % int(o.shares.get(of, 0))
				var cost := share_cost(sim, of, n) * 1.6
				if cost > c.cash:
					return "You need %s more" % Defs.fmt(ceilf(cost - c.cash))
				sim.pay(cid, -cost, "Hostile offer for " + o.name, false)
				sim.pay(of, cost, "Forced to sell shares", false)
				_hold(o, of, -n)
				sim.news("%s forced %s's founder to sell %d shares" % [c.name, o.name, n])
			SimFeud.grudge(sim, of, cid, n * (1.2 if n <= pool else 3.0), "shares")
			_nudge(sim, of, n)
			_hold(o, cid, n)
			_control(sim, of)
			return ""
		"shares_sell":
			var of := Sim.num(args, "of")
			if not companies.has(of):
				return "No such company"
			var o: Dictionary = companies[of]
			if n <= 0:
				return "How many?"
			if n > int(o.shares.get(cid, 0)):
				return "You only have %d" % int(o.shares.get(cid, 0))
			if of == cid and c.owner != 0:
				return "Your owner won't allow it"
			var got := 0.0
			for i in n:
				got += o.price
				_nudge(sim, of, -1)
			sim.pay(cid, got, "Sold shares in " + o.name, false)
			_hold(o, cid, -n)
			_hold(o, 0, n)
			_control(sim, of)
			return ""
		"short":
			var on := Sim.num(args, "on")
			if not companies.has(on) or on == cid:
				return "Bet against whom?"
			var open := 0
			for s: Dictionary in c.shorts:
				open += s.n if s.on == on else 0
			if n <= 0 or n + open > 40:
				return "Between 1 and 40 shares per company"
			var got := 0.0
			var p: float = companies[on].price
			for i in n:
				got += p
				p /= STEP
			if got * FEE > c.cash:
				return "You need %s as a deposit" % Defs.fmt(ceilf(got * FEE))
			SimFeud.grudge(sim, on, cid, 6.0, "shares")
			_nudge(sim, on, -n)
			sim.pay(cid, -got * FEE, "Bet against " + companies[on].name, false)
			c.shorts.append({"on": on, "n": n, "at": got / n})
			return ""
		"cover":
			var i := Sim.num(args, "i")
			if i < 0 or i >= c.shorts.size():
				return "You have no such bet"
			_cover(sim, cid, i)
			return ""
		"buyout_free":
			if c.owner == 0:
				return "Nobody owns you"
			var held := int(c.shares.get(c.owner, 0))
			var cost := free_cost(sim, cid)
			if c.cash < cost:
				return "You need %s more" % Defs.fmt(ceilf(cost - c.cash))
			sim.pay(cid, -cost, "Bought your freedom", false)
			sim.pay(c.owner, cost, c.name + " bought itself free", false)
			_hold(c, c.owner, -held)
			_hold(c, cid, held)
			_control(sim, cid)
			return ""
		"bid":
			var amount := Sim.num(args, "amount")
			for a: Dictionary in sim.state.auctions:
				if a.id != Sim.num(args, "id"):
					continue
				if a.by == cid:
					return "Yours is already the highest bid"
				if amount < a.bid + (10 if a.by != 0 else 0):
					return "Bid %s or more" % Defs.fmt(a.bid + 10)
				if c.cash < amount:
					return "You don't have that much"
				if a.by != 0:
					sim.pay(a.by, a.bid, "Outbid", false)
				sim.pay(cid, -amount, "Bid", false)
				a.bid = amount
				a.by = cid
				a.ends = maxf(a.ends, sim.state.t + 8.0)
				return ""
			return "That auction is over"
	return "Unknown command"


## What a subsidiary pays its owner to be let go.
static func free_cost(sim: Sim, cid: int) -> float:
	var c: Dictionary = sim.state.companies[cid]
	return int(c.shares.get(c.owner, 0)) * minf(c.price, sim.hid.fair.get(cid, c.price)) * 1.3 if c.owner != 0 else 0.0
