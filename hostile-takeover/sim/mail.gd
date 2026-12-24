class_name SimMail
extends RefCounted
## The inbox: what happens turns into letters, at most one in 40 seconds, and choices have small real effects.

const MOST := 40
const GAP := 40.0
const STALE := 150.0                   # a letter that waited longer than this is old news
const AGAIN := 1500.0                  # the same letter comes back after this long at the earliest
const URGENT := ["welcome", "won", "raid_warn", "chapter_2", "chapter_3", "chapter_4", "goals_1", "goals_2", "goals_3", "goals_4", "broke", "missed", "rift_first", "truce_offer"]


static func _box(sim: Sim, cid: int) -> Dictionary:
	var all: Dictionary = sim.hid.get_or_add("post", {})
	if not all.has(cid):
		all[cid] = {"q": [{"what": "welcome", "vars": {}, "t": sim.state.t}, {"what": "pam", "vars": {}, "t": sim.state.t}] if sim.state.t < 60.0 else [], "next": sim.state.t + 12.0, "sent": {}, "any": sim.state.t + 330.0, "fx": {}}
	return all[cid]


## Something happened. vars: "who" (a company's id) and whatever else the letters mention.
static func on(sim: Sim, cid: int, what: String, vars := {}) -> void:
	var c = sim.state.companies.get(cid)
	if c == null or c.ai or sim.hid.get("practice", false) or not SimLetters.ALL.has(what):
		return
	var q: Array = _box(sim, cid).q
	for x: Dictionary in q:
		if x.what == what:
			return
	var it := {"what": what, "vars": vars, "t": sim.state.t}
	if what in URGENT:
		q.push_front(it)
	else:
		q.append(it)
	if q.size() > 6:
		q.pop_back()


## Once a second for each company of a player.
static func step(sim: Sim, cid: int) -> void:
	var c: Dictionary = sim.state.companies[cid]
	if c.ai or sim.hid.get("practice", false):
		return
	var b := _box(sim, cid)
	var t: float = sim.state.t
	if t < b.next:
		return
	while not b.q.is_empty():
		var it: Dictionary = b.q.pop_front()
		if t - it.t < STALE and _write(sim, cid, b, it.what, it.vars):
			return
	if t >= b.any:
		b.any = t + sim.rnd(110.0, 190.0)
		var fit := _fits(sim, cid, c)
		if not fit.is_empty() and sim.rnd() < 0.6:
			var one: Array = fit[int(sim.rnd(0, fit.size() - 0.001))]
			if _write(sim, cid, b, one[0], one[1]):
				return
		_write(sim, cid, b, "any", {})


## Letters about how things stand.
static func _fits(sim: Sim, cid: int, c: Dictionary) -> Array:
	var out := []
	var debt := SimFinance.debt(c)
	if not SimGrowth.has_build(sim.state, cid, "tower") and not SimGrowth.has_build(sim.state, cid, "barracks"):
		out.append(["no_tower", {}])
	if sim.state.anger > 60.0:
		out.append(["anger_high", {}])
	if c.pow_used > c.pow_made and c.pow_made > 0:
		out.append(["no_power", {"n": str(int((float(c.pow_used) / c.pow_made - 1.0) * 100.0))}])
	if c.cash > 20000.0 and c.cash > c.worth * 0.4:
		out.append(["rich", {"n": Defs.fmt(c.cash)}])
	if debt > 1500.0:
		out.append(["debt", {"n": Defs.fmt(debt)}])
	if not c.insured and c.profit > 500.0:
		out.append(["insurance", {}])
	for g: String in c.stock:
		if int(c.stock[g]) >= c.cap and Defs.trades(g):
			out.append(["full", {"what": Defs.GOODS[g].title.to_lower()}])
			break
	if not sim.state.trucks.is_empty() and c.trucks > 0:
		out.append(["far", {}])
	return out


## False when every letter of this kind was sent too recently.
static func _write(sim: Sim, cid: int, b: Dictionary, what: String, vars: Dictionary) -> bool:
	var t: float = sim.state.t
	var list: Array = SimLetters.ALL[what]
	var can := []
	for i in list.size():
		var last: float = b.sent.get("%s/%d" % [what, i], -INF)
		if last == -INF:
			can.append(i)
	if can.is_empty():
		for i in list.size():
			if t - b.sent["%s/%d" % [what, i]] > AGAIN:
				can.append(i)
	elif what != "any":                # in order: the first death's letter is about the first death
		can = [can[0]]
	if can.is_empty():
		return false
	var i: int = can[int(sim.rnd(0, can.size() - 0.001))]
	var d: Dictionary = list[i]
	var c: Dictionary = sim.state.companies[cid]
	var who := int(vars.get("who", 0))
	if d.from == SimLetters.RIVAL and not sim.state.companies.has(who):
		return false
	var fill := {"co": c.name}
	fill.merge(vars)
	fill.who = sim.state.companies[who].name if sim.state.companies.has(who) else "somebody"
	var id := sim.new_id()
	var choices := []
	var fx := {}
	for x: Array in d.choices:
		var e: Dictionary = x[2].duplicate(true)
		var text: String = x[1].format(fill)
		if e.has("cash"):
			e.cash = signf(e.cash) * roundi(absf(e.cash) * clampf(c.profit, 400.0, 12000.0) / 10.0) * 10.0
			text += " (%s%s)" % ["+" if e.cash > 0.0 else "", Defs.fmt(e.cash)]
		e.who = who
		fx[x[0]] = e
		choices.append({"id": x[0], "text": text})
	var from: String = "rival:%d" % who if d.from == SimLetters.RIVAL else d.from
	c.mail.append({"id": id, "t": t, "from": from, "subject": String(d.subject).format(fill), "text": String(d.text).format(fill), "read": false, "choices": choices, "chosen": "", "reply": ""})
	if not fx.is_empty():
		b.fx[id] = fx
	while c.mail.size() > MOST:
		b.fx.erase(c.mail.pop_front().id)
	b.sent["%s/%d" % [what, i]] = t
	b.next = t + GAP + 1.0
	sim.emit_event({"kind": "mail", "cid": cid, "id": id})
	return true


static func command(sim: Sim, cid: int, what: String, args: Dictionary) -> String:
	var c: Dictionary = sim.state.companies[cid]
	var id := Sim.num(args, "id")
	for m: Dictionary in c.mail:
		if m.id != id:
			continue
		if what == "mail_read":
			m.read = true
			return ""
		if m.chosen != "":
			return "You have already answered"
		var pick := Sim.word(args, "choice")
		var e = _box(sim, cid).fx.get(id, {}).get(pick)
		if e == null:
			return "That isn't one of the answers"
		var no := _do(sim, cid, c, e)
		if no != "":
			return no
		m.read = true
		m.chosen = pick
		m.reply = e.get("say", "")
		_box(sim, cid).fx.erase(id)
		return ""
	return "That letter is gone"


static func _do(sim: Sim, cid: int, c: Dictionary, e: Dictionary) -> String:
	if e.get("cash", 0.0) < 0.0:
		var no := Checks.afford(sim.state, cid, -e.cash)
		if no != "":
			return no
	if e.has("loan"):
		var no := sim.command(cid, "loan", {"amount": e.loan})
		if no != "":
			return no
	if e.has("insure") and not c.insured:
		var no := sim.command(cid, "insure", {"on": true})
		if no != "":
			return no
	if e.has("cash"):
		sim.pay(cid, e.cash, "Mail", false)
	if e.has("anger") and sim.state.boss == 0 and not Sim.together(sim.state):
		sim.state.anger = clampf(sim.state.anger + e.anger, 0.0, 99.0)
	if e.has("xp"):
		SimGrowth.add_xp(sim, cid, e.xp, "Mail")
	if e.has("boost"):
		c.boost = {"mult": float(e.boost[0]), "until": sim.state.t + e.boost[1]}
	for g: String in e.get("stock", {}):
		sim.add_stock(cid, g, mini(e.stock[g], sim.room(cid, g)))
	if sim.state.companies.has(e.who) and e.who != cid:
		if e.has("grudge"):
			SimFeud.grudge(sim, e.who, cid, e.grudge, "")
		if e.has("truce"):
			SimFeud.peace(sim, cid, e.who)
	return ""
