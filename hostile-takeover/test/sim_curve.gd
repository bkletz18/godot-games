extends SceneTree
## Money curves. godot --headless -s test/sim_curve.gd -- seeds=5,8,11 minutes=60 rivals=1 who=plan|brain|idle|wheat|tomato|emberroot|iron_ore|coal|oil|crystal|bread|trade|shares|contracts 
## Company 1 is a script. Creatures near it are dealt with, but it earns nothing from fighting, so this shows the business alone.
## With fights=1 it is paid for them, and wakes the Foreman when it can (needs version 2).

const PLAYER := {"title": "Player", "think": 2.5, "debt": 0.5, "shares": 0.1, "guard": 1.3, "short": 0.0, "plot": 0.0, "climb": 1.6}
## What a sensible person builds, in order. After that the same head for figures as the rivals takes over.
const PLAN := ["farm", "field", "field", "field", "iron_ore", "coal", "tower", "machine", "field", "iron_ore", "generator", "refinery", "field", "field", "kitchen", "generator", "iron_ore", "coal", "tower", "crystal", "field", "generator", "factory"]
const AT := [2, 5, 10, 15, 20, 30, 45, 60, 75, 90, 105, 120]
var opt := {"rivals": "1", "minutes": "60", "seeds": "5,8,11", "who": "plan", "dt": "0.033333333", "ceo": "engineer"}


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	for who in opt.who.split(","):
		for s in opt.seeds.split(","):
			_game(who, int(s))
	quit()


func _game(who: String, s: int) -> void:
	var sim := Sim.new(s)
	if opt.has("together"):               # one shared company, no rivals: how soon is a siege within reach?
		sim.set_mode("together")
	var me := sim.add_company("Player", false, opt.ceo)
	sim.add_player(me, "Player", opt.ceo)
	for i in int(opt.rivals):
		sim.add_company("", true, Defs.CEOS.keys()[i % 3])
	var c: Dictionary = sim.state.companies[me]
	var b := {"style": 0, "next": 0.0, "turn": 0, "spots": {}, "short_t": 0.0, "wants": "", "calm": 0.0}
	var dt := float(opt.dt)
	var row := {}
	var first := {}
	var buys := []
	var won := {}
	var lost := {}
	var next := 0.0
	var gap := 0.0
	var last := 0.0
	var broke := 0.0
	for i in int(int(opt.minutes) * 60 / dt) + 2:
		var t: float = sim.state.t
		for m in AT:
			if t >= m * 60 and not row.has(m):
				row[m] = "%5.1fk $%-5d" % [c.worth / 1000.0, c.cash]
		var at := sim.hq_pos(me)
		for bid in sim._fields.get(me, []):
			if sim.state.builds.has(bid):
				at = Sim.build_pos(sim.state.builds[bid])
			break
		var paid: int = me if opt.has("fights") else 0
		if sim.foes != null and i % int(ceilf(1.0 / dt)) == 0:
			if sim.state.boss != 0 and t > 60.0:
				sim.foes.hurt(sim.state.boss, 16.0 + t / 300.0, paid)
			for fid: int in sim.state.foes.keys():
				var f = sim.state.foes.get(fid)
				if f != null and f.cid == 0 and fid != sim.state.boss and Vector2(f.x, f.y).distance_to(at) < 25.0:
					sim.foes.hurt(fid, 14.0, paid)
					break
		if paid != 0 and sim.state.boss != 0:
			at = Vector2(88, 74)          # the boss heals when nobody stands near it
		sim.state.fighters[me] = {"x": at.x, "y": at.y, "dir": 0.0, "hp": 100.0, "max": 100.0, "down": false, "weapon": "pipe", "armor": "suit"}
		sim.step(dt)
		if t >= next:
			next = t + 2.5
			if who == "plan" and b.get("step", 0) < PLAN.size():
				_plan(sim, me, c, b)
			elif who in ["brain", "plan"]:
				SimRival.think(sim, me, b, PLAYER)
			elif who != "idle":
				_trick(sim, me, c, b, who)
		if sim.has_method("_fence") and i % 300 == 0 and c.points > c.level / 2:      # every other point goes into the business, the rest into fighting
			SimRival._learn(sim, me)
		if i % 300 == 0:                      # the chapter's shopping list
			for g: Dictionary in SimStory.progress(sim.state, me):
				if g.done or g.id in ["worth", "jobs"]:
					continue
				if g.id == "weapon":
					if t > 540.0 and c.cash > 1500.0:
						sim.command(me, "buy", {"good": "steel", "n": maxi(0, 10 - int(c.stock.get("steel", 0)))})
						sim.command(me, "gear", {"id": "sabre"})
				elif c.cash > Checks.build_cost(sim.state, me, g.id) * 1.3 and b.get("step", 99) >= PLAN.size():
					_put(sim, me, b, g.id)
		if i % 900 == 0 and SimStory.ready(sim.state, me):
			var boss: String = SimStory.BOSSES[c.chapter - 1]
			if paid == 0:                 # beats the chapter's boss once it could, for no reward
				if boss not in c.beaten:
					won["%s %s" % [boss, _mmss(t)]] = c.chapter
					SimStory.beat(sim, me, boss)
			elif c.cash > SimAnger.wake_cost(boss) * 2.0 and SimAnger.can_wake(sim.state, me, boss) == "":
				sim.command(me, "wake", {"boss": boss})
		if c.cash < 5.0 and c.profit < 20.0:
			broke += dt
		for e: Dictionary in sim.drain_events():
			if opt.has("log") and e.kind == "cash" and e.cid == me and not e.why in ["Sales", "Bounty"]:
				print("   ", _mmss(t), " ", e.why, " ", e.n, "  cash ", int(c.cash), " profit ", int(c.profit))
			if e.kind == "built" and e.cid == me:
				var k: String = e.what
				if not first.has(k): first[k] = t
				buys.append(t)
				if t < 1200.0 and t > 20.0: gap = maxf(gap, t - last)
				last = t
			elif e.kind == "wrecked" and e.cid == me:
				first["LOST"] = t
				lost[int(t / 600.0)] = lost.get(int(t / 600.0), 0) + 1
			elif e.kind == "boss" and e.what in ["wake", "dead"]:
				won[e.what + " " + _mmss(t)] = sim.state.boss_kind if "boss_kind" in sim.state else ""
			elif e.kind == "raid" and e.what == "over":
				won["raid %s>%s %s" % [e.from, e.on, _mmss(t)]] = e.how
			elif e.kind == "won":
				won[e.cid] = _mmss(t)
	print("%-9s seed %-3d " % [who, s], " | ".join(row.keys().map(func(m): return "%d: %s" % [m, row[m]])))
	var keys := first.keys()
	print("      firsts ", ", ".join(keys.map(func(k): return "%s %s" % [k, _mmss(first[k])])), "  buys 0-5 %d, 5-10 %d, 10-20 %d, longest wait in 20 min %ds, broke %ds" % [
		buys.filter(func(x): return x < 300).size(), buys.filter(func(x): return x >= 300 and x < 600).size(), buys.filter(func(x): return x >= 600 and x < 1200).size(), gap, broke])
	print("      won ", won, "  rivals now ", sim.state.companies.keys().filter(func(o): return o != me).map(func(o): return "%.1fk" % (sim.state.companies[o].worth / 1000.0)), " anger %d" % sim.state.anger, " lost per 10 min ", lost, " bosses ", c.get("bosses", 0), " builds ", sim.state.builds.size(), "" if not c.has("level") else " level %d, rivals %s" % [c.level, sim.state.companies.values().slice(1).map(func(o): return [o.level, o.skills])])


func _mmss(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]


func _plan(sim: Sim, cid: int, c: Dictionary, b: Dictionary) -> void:
	for bid: int in sim.state.builds:        # keep plants on what they can make
		var x: Dictionary = sim.state.builds[bid]
		if x.cid == cid and x.kind == "factory" and x.make != "arms" and x.next == "" and sim.state.t < 3000.0:
			sim.command(cid, "make", {"bid": bid, "good": "arms"})
	var i := 0
	for bid: int in sim._fields.get(cid, []):       # a mix of crops keeps their prices up
		var crop: String = ["wheat", "tomato", "wheat", "emberroot", "tomato"][i % 5]
		if sim.state.builds[bid].make != crop and sim.state.builds[bid].next == "":
			sim.command(cid, "make", {"bid": bid, "good": crop})
		i += 1
	var want: String = PLAN[b.get("step", 0)]
	var got := ""
	var ore: bool = want in Defs.DEPOSITS
	if want == "machine":
		got = sim.command(cid, "machine", {})
	else:
		var spot := SimRival._spot(sim, cid, b, "drill" if ore else want, want if ore else "")
		if spot.x < 0 and want == "field":
			spot = SimRival._spot(sim, cid, b, "farm")
			if spot.x >= 0:
				want = "farm"
		if spot.x < 0 and b.get("tried", -1) == b.get("step", 0):
			b.step = b.get("step", 0) + 1           # new land didn't help: move on
			return
		if spot.x >= 0:
			got = sim.command(cid, "build", {"kind": "drill" if ore else want, "x": spot.x, "y": spot.y})
		else:
			var best := []
			for own in sim.claims_of(cid):
				for d in Checks.SIDES:
					var cost := sim.claim_cost(cid, own.x + d.x, own.y + d.y)
					var v := sim.world.survey(own.x + d.x, own.y + d.y)
					var good: float = (minf(v[want], 1500.0) if ore else (v.soil * 10.0 if want in ["field", "farm"] else 64.0 - v.blocked - v.soil)) / maxf(1.0, cost)
					if cost > 0 and good > 0.0 and (best.is_empty() or good > best[0]):
						best = [good, own + d]
			if best.is_empty():
				b.step = b.get("step", 0) + 1      # none within reach
			else:
				got = sim.command(cid, "claim", {"cx": best[1].x, "cy": best[1].y})
			if got == "":
				b.tried = b.get("step", 0)
				return
	if got == "" and want == "farm" and PLAN[b.get("step", 0)] == "field":
		return
	if got == "" or not got.begins_with("You need"):
		b.step = b.get("step", 0) + 1
	elif c.loans.size() < 2 and c.debt_limit >= 600 and c.profit > 150.0 * c.loans.size():
		sim.command(cid, "loan", {"amount": 600})


## One idea and nothing else.
func _trick(sim: Sim, cid: int, c: Dictionary, b: Dictionary, who: String) -> void:
	var t: float = sim.state.t
	match who:
		"trade":           # buy what is cheap, sell when it recovers
			for g: String in Defs.GOODS:
				var p: float = sim.state.market[g].price / SimMarket.base(g)
				c.auto[g] = 0
				if p < 0.72 and int(c.stock.get(g, 0)) < 150:
					sim.command(cid, "buy", {"good": g, "n": mini(40, int(c.cash / (sim.state.market[g].price * 1.4)))})
				elif p > 1.02 and int(c.stock.get(g, 0)) > 0:
					sim.command(cid, "sell", {"good": g, "n": 15})
			return
		"shares":          # borrow all there is, buy the rivals, live on dividends
			if c.debt_limit > 300 and c.loans.size() < 7:
				sim.command(cid, "loan", {"amount": c.debt_limit})
			for of: int in sim.state.companies:
				if of != cid and c.cash > 700.0:
					sim.command(cid, "shares_buy", {"of": of, "n": 5})
			return
		"contracts":
			for d: Dictionary in sim.state.contracts.duplicate():
				var left: int = d.n - int(d.done.get(cid, 0))
				var have := int(c.stock.get(d.good, 0))
				if have < left and SimMarket.quote(sim, d.good, left - have) < minf(c.cash, d.pay * 0.95):
					sim.command(cid, "buy", {"good": d.good, "n": left - have})
				if int(c.stock.get(d.good, 0)) >= left:
					sim.command(cid, "deliver", {"id": d.id, "n": left})
			return
	var ore: bool = who in Defs.DEPOSITS
	for g: String in c.keep:
		c.keep[g] = 0
	if c.pow_used + 2 > c.pow_made:
		if _put(sim, cid, b, "generator") or c.pow_used > c.pow_made: return
	if who == "bread" and sim.state.builds.values().filter(func(x): return x.cid == cid and x.kind == "field").size() > 7 * (1 + sim.state.builds.values().filter(func(x): return x.cid == cid and x.kind == "kitchen").size()):
		_put(sim, cid, b, "kitchen")
		return
	if not ore and c.machine < 2 and sim._fields.get(cid, []).size() > [3, 9][c.machine]:
		if sim.command(cid, "machine", {}) != "": return
	var spot := SimRival._spot(sim, cid, b, "drill" if ore else "field", who if ore else "")
	if spot.x < 0 and not ore:
		spot = SimRival._spot(sim, cid, b, "farm")
		if spot.x >= 0:
			sim.command(cid, "build", {"kind": "farm", "x": spot.x, "y": spot.y})
			return
	if spot.x >= 0:
		if sim.command(cid, "build", {"kind": "drill" if ore else "field", "x": spot.x, "y": spot.y}) == "" and not ore:
			for bid in sim._fields[cid]:
				sim.command(cid, "make", {"bid": bid, "good": "wheat" if who == "bread" else who})
		return
	var best := []
	for own in sim.claims_of(cid):
		for d in Checks.SIDES:
			var p := own + d
			var cost := sim.claim_cost(cid, p.x, p.y)
			if cost > 0:
				var v := sim.world.survey(p.x, p.y)
				var good: float = (v[who] if ore else v.soil * 12.0) / cost
				if best.is_empty() or good > best[0]:
					best = [good, p]
	if not best.is_empty():
		sim.command(cid, "claim", {"cx": best[1].x, "cy": best[1].y})


func _put(sim: Sim, cid: int, b: Dictionary, kind: String) -> bool:
	var s := SimRival._spot(sim, cid, b, kind)
	return s.x >= 0 and sim.command(cid, "build", {"kind": kind, "x": s.x, "y": s.y}) == ""
