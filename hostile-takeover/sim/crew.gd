extends RefCounted
## No class_name on purpose: a new global name needs the project to be imported again, and the others load this as Sim.Crew.
## Together: what friends who share one company need from the rules. Everybody sees who spent what, the host may ask to be asked before big spending,
## anybody can ping a spot, and the tutorial ends here for the whole company (state.guide_done) with a free factory.
## state.rules {"ask_spend": bool, "ask_over": int}, state.asks [{"id","pid","cost","what","text","until"}], hid.asks {id: {"cmd","args"}}. All numbers are first guesses.

const HOST := 1                       # pid 1 is always the host
const SPEND_SHOWN := 500              # dollars: a purchase this big is told to everybody
const ASK_OVER := 2000                # with ask_spend on, a guest's purchase from here up waits for the host
const ASK_WAIT := 30.0                # seconds the host has to answer. No answer is a no
const PING_MOST := 3                  # pings a player may send
const PING_SPAN := 5.0                # in this many seconds
const GUIDE_EVERY := 1.0              # seconds between looks at the tutorial steps
const FREE := {"factory": 1}          # the reward for finishing the tutorial
## Commands that buy something. Paying a loan back, shares and the like are not purchases
const BUYS := ["claim", "build", "upgrade", "hq", "machine", "robots", "research", "gear", "hone", "forge", "spell_learn", "respec", "trucks", "buy", "item_reroll", "rift", "rush", "breaker", "depot_fix"]


static func rules() -> Dictionary:
	return {"ask_spend": false, "ask_over": ASK_OVER}


## Everything a player of a shared company orders comes through here first.
static func command(sim: Sim, pid: int, what: String, args: Dictionary, asked := false) -> String:
	var s := sim.state
	match what:
		"rule": return _rule(sim, pid, args)
		"spend_answer": return _answer(sim, pid, Sim.num(args, "id"), args.get("ok") is bool and args.ok)
		"ping": return _ping(sim, pid, args)
		"call": return _call(sim, pid, args)
		"guide":
			if args.get("skip") is bool and args.skip and not s.get("guide_done", false):
				_done(sim, Sim.firm(s, pid), "skip")
			return ""
	if what == "orders" and Sim.word(args, "key") in ["rush", "breaker"]:
		what = Sim.word(args, "key")      # the wheel's emergency delivery and breaker shell are purchases like any other
	if not what in BUYS:
		return sim._command(pid, what, args)
	var r: Dictionary = s.get("rules", {})
	var cid := Sim.firm(s, pid)
	if not asked and pid != HOST and r.get("ask_spend", false) and Sim.crew(s, cid).has(HOST):
		var cost := cost_of(sim, pid, what, args)
		if cost >= int(r.get("ask_over", ASK_OVER)) and cost <= s.companies[cid].cash:
			return _ask(sim, pid, what, args, cost)
	var outer: Variant = sim._spent
	sim._spent = []
	var said := sim._command(pid, what, args)
	var paid: Array = sim._spent
	sim._spent = outer
	if said == "":
		var sum := 0.0
		var why := ""
		var top := 0.0
		for x: Array in paid:
			sum += x[0]
			if x[0] > top:
				top = x[0]
				why = x[1]
		if sum >= SPEND_SHOWN:
			var name := named(what, args, why)
			sim.emit_event({"kind": "spend", "pid": pid, "cid": cid, "cost": roundi(sum), "what": name, "text": "%s spent %s on %s" % [sim.who(pid), Defs.fmt(roundf(sum)), name]})
	return said


## What a purchase is called in a sentence: "a factory", "land", "20 steel".
static func named(what: String, args: Dictionary, why: String) -> String:
	match what:
		"claim": return "land"
		"build":
			var kind := Sim.word(args, "kind")
			if kind == "fence":
				return "fences"
			return _a(String(Defs.BUILDS[kind].title).to_lower()) if Defs.BUILDS.has(kind) else "a building"
		"upgrade": return "an upgrade"
		"hq": return "a bigger headquarters"
		"robots": return "robots"
		"research": return String(Defs.RESEARCH.get(Sim.word(args, "id"), {}).get("title", "research")).to_lower()
		"buy": return why.trim_prefix("Bought ") if why.begins_with("Bought ") else "goods"
		"machine", "gear", "spell_learn": return _a(why.to_lower()) if why != "" else "gear"
		"hone": return "honing"
		"forge": return "forging"
		"respec": return "retraining"
		"item_reroll": return "a new trait"
		"rift": return "a trip into the Rift"
		"trucks": return "a truck" if why == "Truck" else "better trucks"
		"rush": return "an emergency delivery"
		"breaker": return "a breaker shell"
	return why.to_lower() if why != "" else "something"


static func _a(word: String) -> String:
	return ("an " if word.left(1) in ["a", "e", "i", "o", "u"] else "a ") + word


## What a command would cost in cash if it went through now. 0 for anything that buys nothing or cannot be worked out.
static func cost_of(sim: Sim, pid: int, what: String, args: Dictionary) -> int:
	var s := sim.state
	var cid := Sim.firm(s, pid)
	var c: Dictionary = s.companies[cid]
	match what:
		"claim":
			var cx := Sim.num(args, "cx")
			var cy := Sim.num(args, "cy")
			return maxi(0, Checks.claim_cost(s, sim.world, cid, cx, cy)) if cx >= 0 and cy >= 0 else 0
		"build":
			var kind := Sim.word(args, "kind")
			if not Defs.BUILDS.has(kind):
				return 0
			var n: int = mini(args.cells.size(), 400) if kind == "fence" and args.get("cells") is Array else 1
			return Checks.build_cost(s, cid, kind) * n
		"upgrade":
			var b = s.builds.get(Sim.num(args, "bid"))
			return Sim.upgrade_cost(b) if b != null and b.cid == cid and not b.kind in Sim.NO_UPGRADE and b.kind != "hq" else 0
		"hq": return int(Sim.HQ_COST[c.hq_level]) if int(c.hq_level) < Sim.HQ_COST.size() else 0
		"machine": return int(Defs.MACHINES[c.machine + 1].cost) if int(c.machine) < Defs.MACHINES.size() - 1 else 0
		"robots": return 0 if c.robots else Defs.ROBOTS_COST
		"research":
			var id := Sim.word(args, "id")
			return int(Defs.RESEARCH[id].cost) if Defs.RESEARCH.has(id) and not id in c.research else 0
		"gear":
			var id := Sim.word(args, "id")
			return int(Defs.WEAPONS.get(id, Defs.GUNS.get(id, Defs.ARMOR.get(id, {}))).get("cost", 0))
		"spell_learn":
			return int(Gear.SPELLS.get(Sim.word(args, "id"), {}).get("cost", 0))
		"respec": return SimGrowth.respec_cost(c)
		"forge": return Sim.Smith.price(s, pid, Sim.word(args, "id"), Sim.word(args, "ability"))
		"depot_fix": return Sim.Spoils.FIX if Sim.Spoils.can_fix(s, pid) == "" else 0
		"rush": return SimSiege.RUSH_COST if SimSiege.can_rush(s, pid, Sim.word(args, "good")) == "" else 0
		"breaker": return SimSiege.BREAKER_COST if SimSiege.can_breaker(s, pid) == "" else 0
		"buy":
			var good := Sim.word(args, "good")
			var n := Sim.num(args, "n")
			return ceili(SimMarket.quote(sim, good, mini(n, sim.room(cid, good)))) if Defs.GOODS.has(good) and Defs.trades(good) and n > 0 and sim.room(cid, good) > 0 else 0
		"trucks":
			if Sim.word(args, "do") == "buy" or args.has("buy"):
				return int(SimTrucks.price(c)) if int(c.trucks) < SimTrucks.MOST else 0
			return int(SimTrucks.UPGRADE[c.truck_level]) if int(c.truck_level) < 2 else 0
	return 0


# ---------------------------------------------------------------- asking the host

static func _ask(sim: Sim, pid: int, what: String, args: Dictionary, cost: int) -> String:
	var s := sim.state
	var asks: Array = s.get_or_add("asks", [])
	for a: Dictionary in asks:
		if int(a.pid) == pid:
			return "The host is still looking at your last request"
	var id := sim.new_id()
	var name := named(what, args, "")
	if what in ["machine", "gear", "spell_learn", "trucks", "buy"]:      # these are named after what was paid for: say it plainly instead
		name = {"machine": "a better machine", "gear": "gear", "spell_learn": "a spell", "trucks": "trucks", "buy": "goods"}[what]
	var text := "%s wants to spend %s on %s" % [sim.who(pid), Defs.fmt(cost), name]
	asks.append({"id": id, "pid": pid, "cost": cost, "what": name, "text": text, "until": s.t + ASK_WAIT})
	sim.hid.get_or_add("asks", {})[id] = {"cmd": what, "args": args.duplicate(true)}
	sim.emit_event({"kind": "ask_spend", "id": id, "pid": pid, "cid": Sim.firm(s, pid), "cost": cost, "what": name, "text": text, "until": s.t + ASK_WAIT})
	return "The host is asked first. Wait for the answer"


static func _answer(sim: Sim, pid: int, id: int, ok: bool) -> String:
	if pid != HOST:
		return "Only the host answers that"
	for a: Dictionary in sim.state.get("asks", []):
		if int(a.id) == id:
			_close(sim, a, "yes" if ok else "no")
			return ""
	return "That request is gone"


## how: "yes" | "no" | "late" (nobody answered) | "gone" (whoever asked has left)
static func _close(sim: Sim, a: Dictionary, how: String) -> void:
	var s := sim.state
	s.asks.erase(a)
	var kept: Dictionary = sim.hid.get("asks", {}).get(int(a.id), {})
	sim.hid.get("asks", {}).erase(int(a.id))
	var pid := int(a.pid)
	var who := sim.who(pid)
	var ok := false
	var text := "The host said no. %s did not buy %s" % [who, a.what]
	match how:
		"yes":
			var said := "That request is gone"
			if not kept.is_empty() and s.players.has(pid):
				said = command(sim, pid, String(kept.cmd), kept.args, true)
			ok = said == ""
			text = "The host said yes. %s bought %s" % [who, a.what] if ok else "The host said yes, but it failed. %s" % said
		"late": text = "No answer. %s did not buy %s" % [who, a.what]
		"gone": text = "%s left before the host answered" % who
	sim.emit_event({"kind": "ask_spend_done", "id": int(a.id), "ok": ok, "pid": pid, "cid": Sim.firm(s, pid), "why": how, "text": text})


static func _rule(sim: Sim, pid: int, args: Dictionary) -> String:
	if pid != HOST:
		return "Only the host can change that"
	var r: Dictionary = sim.state.get_or_add("rules", rules())
	var any := false
	if args.get("ask_spend") is bool:
		r.ask_spend = args.ask_spend
		any = true
	if args.has("ask_over"):
		var n := Sim.num(args, "ask_over")
		if n < SPEND_SHOWN or n > 1000000:
			return "Pick an amount from %s up" % Defs.fmt(SPEND_SHOWN)
		r.ask_over = n
		any = true
	if not any:
		return "No such rule"
	sim.emit_event({"kind": "rule", "ask_spend": r.ask_spend, "ask_over": int(r.ask_over),
		"text": "The host is asked before anyone spends %s or more" % Defs.fmt(int(r.ask_over)) if r.ask_spend else "Anyone may spend without asking"})
	return ""


# ---------------------------------------------------------------- pings

static func _ping(sim: Sim, pid: int, args: Dictionary) -> String:
	var s := sim.state
	var at := SimSiege._spot(args.get("at"))
	var what := Sim.word(args, "what")
	var id := maxi(0, Sim.num(args, "id"))
	if not what in ["ground", "foe", "build"]:
		what = "ground"
	var label := ""
	if what == "foe" and s.foes.has(id):              # the mark sits on the thing itself, wherever the pointer was
		at = Vector2(s.foes[id].x, s.foes[id].y)
		label = String(s.foes[id].kind).capitalize()
	elif what == "build" and s.builds.has(id):
		at = Sim.build_pos(s.builds[id])
		label = String(Defs.BUILDS[s.builds[id].kind].title)
	else:
		what = "ground"
		id = 0
	if at == Vector2.INF:
		return "Point at a spot on the land"
	if _too_many(sim, pid):
		return "Too many pings. Wait a moment"
	sim.hid.pings[pid].append(s.t)
	if what == "ground":                  # 5.12: a part of the ore depot is named, marked and shelled
		label = Sim.Raid.pinged(sim, pid, at)
	_tell(sim, pid, at, what, id, label)
	return ""


static func _too_many(sim: Sim, pid: int) -> bool:
	var sent: Array = sim.hid.get_or_add("pings", {}).get_or_add(pid, [])
	while not sent.is_empty() and float(sent[0]) <= sim.state.t - PING_SPAN:
		sent.pop_front()
	return sent.size() >= PING_MOST


static func _tell(sim: Sim, pid: int, at: Vector2, what: String, id: int, label: String) -> void:
	var s := sim.state
	var p: Dictionary = s.players[pid]
	sim.emit_event({"kind": "ping", "pid": pid, "cid": Sim.firm(s, pid), "at": at, "what": what, "id": id, "name": String(p.name), "color": int(p.get("color", 0)), "label": label, "until": s.t + Sim.PING_TIME})


## call{at, what, id}: a held ping. Calls a shot of the headquarters cannon on the enemy there (SimSiege.add_call). Everybody sees it like a ping.
## With no enemy there, or on the core of a base, it is a ping like any other.
static func _call(sim: Sim, pid: int, args: Dictionary) -> String:
	var s := sim.state
	var at := SimSiege._spot(args.get("at"))
	if at == Vector2.INF:
		return "Point at a spot on the land"
	var x := SimSiege.call_target(s, at, maxi(0, Sim.num(args, "id")) if Sim.word(args, "what") == "foe" else 0)
	if x.is_empty() or x.of == "part" and int(x.tid) == Sim.Raid.CORE:
		var no := _ping(sim, pid, args)
		return no if no != "" or not x.is_empty() else "Hold it on an enemy to call the cannon"
	if _too_many(sim, pid):
		return "Too many pings. Wait a moment"
	var said := SimSiege.add_call(sim, pid, x)
	if said != "":
		return said
	sim.hid.pings[pid].append(s.t)
	_tell(sim, pid, x.at, "foe" if x.of == "foe" else "ground", int(x.tid) if x.of == "foe" else 0, x.name)
	return ""


# ---------------------------------------------------------------- the clock

static func step(sim: Sim) -> void:
	var s := sim.state
	if sim.hid.get("practice", false) or s.companies.is_empty():
		return
	for a: Dictionary in s.get("asks", []).duplicate():
		if not s.players.has(int(a.pid)) or not s.players[int(a.pid)].get("on", false):
			_close(sim, a, "gone")
		elif s.t >= float(a.until):
			_close(sim, a, "late")
	Sim.Work.step(sim)
	if s.t >= float(sim.hid.get("guide_at", 0.0)) and not s.get("guide_gift", false):
		sim.hid.guide_at = s.t + GUIDE_EVERY
		_guide(sim, SimSiege._cid(sim))


## Called after a load: nothing that was being asked is still open.
static func loaded(sim: Sim) -> void:
	sim.state.asks = []
	sim.hid.erase("asks")
	sim.hid.erase("pings")


# ---------------------------------------------------------------- the end of the tutorial

## The tutorial is over once its steps are done (ui/guide.gd knows them), or the company is past it anyway. Finishing the steps is paid with a free factory.
static func _guide(sim: Sim, cid: int) -> void:
	var s := sim.state
	var has := {}
	for b: Dictionary in s.builds.values():
		if b.cid == cid:
			has[b.kind] = true
	if has.has("factory"):                # bought one already: nothing to give
		s.guide_gift = true
		if not s.get("guide_done", false):
			_done(sim, cid, "past")
		return
	if not s.get("guide_done", false) and (has.has("camp") or not s.siege.is_empty() or s.regions.get(SimSiege.REGION, {}).get("held", "boss") != "boss"):
		_done(sim, cid, "past")
	var k := Guide.look(s, sim.world, cid)
	for id: String in Guide.steps(s):
		if not Guide.done(k, id):
			return
	s.guide_gift = true
	var c: Dictionary = s.companies[cid]
	var gifts: Dictionary = c.get_or_add("free", {})
	for kind: String in FREE:
		gifts[kind] = int(gifts.get(kind, 0)) + int(FREE[kind])
	_done(sim, cid, "done")


## why: "done" (the steps, with the gift) | "skip" (the card was closed) | "past" (they went ahead by themselves)
static func _done(sim: Sim, cid: int, why: String) -> void:
	var s := sim.state
	var first: bool = not s.get("guide_done", false)
	s.guide_done = true
	var gift := why == "done"
	if gift:
		sim.news("%s earned a free factory" % s.companies[cid].name)
	if first or gift:
		sim.emit_event({"kind": "guide", "what": "done", "cid": cid, "why": why, "gift": gift, "first": first, "at": sim.hq_pos(cid),
			"text": "Tutorial done. Place your free factory" if gift else "Now the Iron Hills, east of here"})


## Does this company have one of these to place for nothing? Works on a guest's state.
static func has_free(state: Dictionary, cid: int, kind: String) -> bool:
	var c = state.get("companies", {}).get(cid)
	return c is Dictionary and int(c.get("free", {}).get(kind, 0)) > 0
