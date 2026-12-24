class_name SimFeud
extends RefCounted
## Bad blood: rivals' grudges, raids by hired thugs, feuds and truces.
## state.raids: [{"id","from","on","bid","mode":"wreck"|"rob","squad","x","y","phase":"warn"|"on","at_t","ends"}]. company.grudge is what a rival holds against others, company.feud who may be hit until when.

const WARN := 15.0
const EARLIEST := 480.0
const LASTS := 75.0                    # seconds the thugs keep trying
const FEUD := 240.0
const REST := 150.0                    # between two raids by the same company
const SPARE := 330.0                   # and between two raids on the same one
const GANGS := [{"thug": 2}, {"thug": 3, "enforcer": 1}, {"thug": 4, "enforcer": 2}]
const ROB := 14.0                      # thug-seconds beside a building until it is robbed
const NERVE := [75.0, 60.0, 45.0]      # grudge at which each style of rival sends people
const REACH := 4.0


static func _h(sim: Sim) -> Dictionary:
	if not sim.hid.has("feud"):
		sim.hid.feud = {"why": {}, "purse": {}, "rest": {}, "spared": {}, "peace": {}, "next": EARLIEST + 60.0, "blows": {}, "said": {}, "offer": {}}
	return sim.hid.feud


static func _key(a: int, b: int) -> String:
	return "%d:%d" % [a, b]


static func at_war(state: Dictionary, a: int, b: int) -> bool:
	return state.companies.has(a) and state.companies[a].get("feud", {}).get(b, 0.0) > state.t


## A rival thinks better or worse of someone. why: "outgrown", "shares", "poach", "raid" or "" for no letter.
static func grudge(sim: Sim, holder: int, who: int, n: float, why: String) -> void:
	var all: Dictionary = sim.state.companies
	if holder == who or not all.has(holder) or not all.has(who) or not all[holder].ai:
		return
	var g: Dictionary = all[holder].grudge
	var was: float = g.get(who, 0.0)
	g[who] = clampf(was + n, 0.0, 100.0)
	if g[who] <= 0.0:
		g.erase(who)
	if why == "" or n <= 0.0:
		return
	var h := _h(sim)
	if why != "outgrown" or not h.why.has(_key(holder, who)):      # a real insult is remembered longer than envy
		h.why[_key(holder, who)] = why
	if g[who] >= 30.0 and (was < 30.0 or why != "outgrown") and sim.state.t > h.said.get(_key(holder, who), -INF):
		h.said[_key(holder, who)] = sim.state.t + 420.0
		SimMail.on(sim, who, "grudge_" + why, {"who": holder})


# ---------------------------------------------------------------- raids

## What a raid may carry off in all, in dollars.
static func purse(sim: Sim, of: int, squad: int) -> float:
	return minf(15000.0, Defs.RAID_COST[squad - 1] * 0.5 + maxf(0.0, sim.state.companies[of].worth) * 0.01)


## "" = this company may send thugs there now. Works on a guest's state.
static func can_raid(state: Dictionary, cid: int, on: int, squad: int) -> String:
	if not state.companies.has(cid) or not state.companies.has(on) or on == cid:
		return "Raid whom?"
	if squad < 1 or squad > 3:
		return "One, two or three squads"
	if state.t < EARLIEST:
		return "Nobody is for hire yet. Try in %d seconds" % ceili(EARLIEST - state.t)
	var c: Dictionary = state.companies[cid]
	var o: Dictionary = state.companies[on]
	if o.owner == cid:
		return "You own them. Send a memo"
	if c.owner == on:
		return "They own you. Think it over"
	if not o.ai and o.worth < c.worth * 0.3:
		return "They have nothing worth taking"
	for r: Dictionary in state.get("raids", []):
		if r.on == on:
			return "Somebody is already on the way there"
		if r.from == cid:
			return "Your people are busy"
	if c.get("raid_rest", 0.0) > state.t:
		return "Your people need %d seconds" % ceili(c.raid_rest - state.t)
	return Checks.afford(state, cid, Defs.RAID_COST[squad - 1])


## What this kind of insult is about, and so which building they go for.
static func _mark(sim: Sim, on: int, why: String) -> int:
	var home := sim.hq_pos(on)
	var best := 0
	var top := -INF
	for bid: int in sim.state.builds:
		var b: Dictionary = sim.state.builds[bid]
		if b.cid != on or b.kind in ["hq", "fence", "field"]:
			continue
		var at := Sim.build_pos(b)
		var v := minf(4000.0, Sim.invested(b)) + at.distance_to(home) * 25.0 + sim.rnd(0, 900)
		if why == "poach" and Defs.RECIPES.has(b.make) or why == "shares" and b.kind in ["exchange", "warehouse"]:
			v += 2500.0
		for o: Dictionary in sim.state.builds.values():      # they aren't stupid
			if o.cid == on and o.kind == "tower" and o.on and Sim.build_pos(o).distance_to(at) < SimAnger.RANGE:
				v -= 500.0
		if v > top:
			top = v
			best = bid
	return best


static func _send(sim: Sim, cid: int, on: int, squad: int, why: String) -> String:
	var bid := _mark(sim, on, why)
	if bid == 0:
		return "They have nothing to break yet"
	var s := sim.state
	var h := _h(sim)
	var c: Dictionary = s.companies[cid]
	sim.pay(cid, -Defs.RAID_COST[squad - 1], "Hired thugs", false)
	c.raid_rest = s.t + REST + WARN
	h.spared[on] = s.t + SPARE
	h.purse[_key(cid, on)] = purse(sim, on, squad)
	var at := Sim.build_pos(s.builds[bid])
	var home := sim.hq_pos(on)
	var out := (at - home).normalized() if at.distance_to(home) > 1.0 else Vector2.from_angle(sim.rnd(0, TAU))
	var from := (at + out.rotated(sim.rnd(-0.6, 0.6)) * 24.0).clamp(Vector2(4, 4), Vector2(Defs.LAND) * Defs.CELL - Vector2(4, 4))
	from = SimAnger._free(sim, from)
	s.raids.append({"id": sim.new_id(), "from": cid, "on": on, "bid": bid, "mode": "rob" if sim.rnd() < 0.4 else "wreck", "squad": squad, "x": from.x, "y": from.y, "phase": "warn", "at_t": s.t + WARN, "ends": s.t + WARN + LASTS})
	for pair: Array in [[cid, on], [on, cid]]:
		s.companies[pair[0]].feud[pair[1]] = maxf(s.companies[pair[0]].feud.get(pair[1], 0.0), s.t + WARN + FEUD)
	var o: Dictionary = s.companies[on]
	var because: String = {"outgrown": "%s has grown too big for their taste" % o.name, "shares": "They want their shares left alone", "poach": "It's about a contract", "raid": "They haven't forgotten the last time"}.get(why, "It isn't a social call")
	sim.news("%s has sent people to see %s's %s. %s. They arrive in 15 seconds" % [c.name, o.name, Defs.BUILDS[s.builds[bid].kind].title.to_lower(), because])
	sim.emit_event({"kind": "raid", "what": "warn", "from": cid, "on": on, "at": from, "bid": bid})
	SimMail.on(sim, on, "raid_warn", {"who": cid, "what": Defs.BUILDS[s.builds[bid].kind].title.to_lower()})
	return ""


static func _start(sim: Sim, r: Dictionary) -> void:
	r.phase = "on"
	r.ends = sim.state.t + LASTS
	var gang: Dictionary = GANGS[r.squad - 1]
	var fids := []
	if sim.need_foes():
		for kind: String in gang:
			for i: int in gang[kind]:
				var at := SimAnger._free(sim, Vector2(r.x, r.y) + Vector2.from_angle(sim.rnd(0, TAU)) * sim.rnd(0.5, 2.5))
				var fid: int = sim.foes.spawn(kind, at, r.on, {"from": r.from})
				if fid == 0:
					fid = sim.foes.spawn("crawler", at, r.on)      # this build has no people in it
				var f: Dictionary = sim.state.foes[fid]
				f.from = r.from
				f.aim = r.bid
				fids.append(fid)
	_h(sim).get_or_add("gang", {})[r.id] = {"fids": fids, "rob": 0.0}
	sim.emit_event({"kind": "raid", "what": "start", "from": r.from, "on": r.on, "at": Vector2(r.x, r.y), "bid": r.bid})


static func _over(sim: Sim, r: Dictionary, how: String) -> void:
	sim.state.raids.erase(r)
	var gang: Dictionary = _h(sim).get("gang", {}).get(r.id, {"fids": []})
	_h(sim).get("gang", {}).erase(r.id)
	for fid: int in gang.fids:
		var f = sim.state.foes.get(fid)
		if f != null and f.act != "dead":
			sim.state.foes.erase(fid)
	var a: Dictionary = sim.state.companies[r.from]
	var o: Dictionary = sim.state.companies[r.on]
	var vars := {"who": r.from, "what": r.get("title", "building")}
	match how:
		"held":
			sim.news("%s's people went home from %s empty-handed" % [a.name, o.name])
			SimMail.on(sim, r.on, "raid_held", vars)
		"wrecked", "robbed":
			SimMail.on(sim, r.on, "raid_lost", vars)
	sim.emit_event({"kind": "raid", "what": "over", "from": r.from, "on": r.on, "at": Vector2(r.x, r.y), "how": how})


## Takes goods from a company, first what lies beside the building, up to what is left of the purse. Returns their value.
static func _steal(sim: Sim, thief: int, of: int, b: Dictionary, share: float) -> float:
	var h := _h(sim)
	var left: float = h.purse.get(_key(thief, of), 0.0)
	var o: Dictionary = sim.state.companies[of]
	var got := 0.0
	var names := []
	var take := {}
	for pile: Dictionary in [b.get("load", {}), o.stock]:
		var part := 1.0 if not is_same(pile, o.stock) else share
		for g: String in pile.keys():
			if not Defs.trades(g):
				continue
			var each: float = sim.state.market[g].price
			var n := mini(int(int(pile[g]) * part), int((left - got) / each))
			if n > 0:
				pile[g] -= n
				got += n * each
				take[g] = take.get(g, 0) + n
	for g: String in take:
		sim.add_stock(thief, g, mini(take[g], sim.room(thief, g)))
		names.append("%d %s" % [take[g], Defs.GOODS[g].title.to_lower()])
	h.purse[_key(thief, of)] = left - got
	if not names.is_empty():
		sim.news("%s made off with %s from %s" % [sim.state.companies[thief].name, ", ".join(names.slice(0, 3)), o.name])
	return got


## Called by Sim when a building falls.
static func wrecked(sim: Sim, bid: int, b: Dictionary) -> void:
	for r: Dictionary in sim.state.raids.duplicate():
		if r.bid == bid:
			r.title = Defs.BUILDS[b.kind].title.to_lower()
			if r.phase == "on":
				_steal(sim, r.from, r.on, b, 0.12)
				_over(sim, r, "wrecked")
			else:
				sim.state.raids.erase(r)
	var last: Array = _h(sim).blows.get(bid, [])
	_h(sim).blows.erase(bid)
	if not last.is_empty() and sim.state.t - last[1] < 6.0 and sim.state.companies.has(last[0]) and at_war(sim.state, last[0], b.cid):
		_steal(sim, last[0], b.cid, b, 0.12)
		grudge(sim, b.cid, last[0], 20.0, "raid")


## A player's own fighter hits a building of a company it has a feud with.
static func hit_build(sim: Sim, pid: int, e: Dictionary) -> void:
	var cid := Sim.firm(sim.state, pid)
	var bid := Sim.num(e, "bid")
	var b = sim.state.builds.get(bid)
	var dmg = e.get("dmg")
	if b == null or not (dmg is float or dmg is int) or not is_finite(dmg) or dmg <= 0.0 or b.kind == "hq" or not at_war(sim.state, cid, b.cid):
		return
	var at := sim.where(pid)
	if at == Vector2.INF or sim.is_down(pid):
		return
	var c := Sim.look(sim.state, pid)
	var w: Dictionary = Gear.WEAPONS.get(Gear.held(c).weapon, Gear.WEAPONS.pipe)
	var box := Rect2(Vector2(b.x, b.y) * Defs.CELL, Vector2(Defs.BUILDS[b.kind].size) * Defs.CELL)
	if at.distance_to(at.clamp(box.position, box.end)) > w.reach + REACH:
		return
	# no faster than the weapon in hand can swing
	var most: float = w.dmg * (1.0 + Checks.skill(sim.state, cid, "melee")) * (1.0 + Gear.HONE_DMG * int(c.hone.get(Gear.held(c).weapon, 0))) * 1.4
	var arm: Dictionary = _h(sim).get_or_add("arm", {})
	var a: Array = arm.get(pid, [sim.state.t, most * 3.0])
	var have := minf(most * 3.0, a[1] + (sim.state.t - a[0]) * most * w.speed * 1.6)
	var n := minf(minf(dmg, most * 2.2), have)
	arm[pid] = [sim.state.t, have - n]
	if n < 0.5:
		return
	sim.emit_event({"kind": "build_hit", "bid": bid, "cid": cid, "pid": pid, "n": n, "at": at.clamp(box.position, box.end)})
	_h(sim).blows[bid] = [cid, sim.state.t]
	sim.hurt_build(bid, n)


## A shot or spell the host itself worked out has hit a building. Counts only in a feud.
static func shot(sim: Sim, pid: int, bid: int, n: float) -> void:
	var cid := Sim.firm(sim.state, pid)
	var b = sim.state.builds.get(bid)
	if b == null or not is_finite(n) or n <= 0.0 or b.kind == "hq" or not at_war(sim.state, cid, b.cid):
		return
	_h(sim).blows[bid] = [cid, sim.state.t]
	sim.hurt_build(bid, n)


static func truce_cost(state: Dictionary, cid: int) -> int:
	return maxi(800, roundi(state.companies[cid].worth * 0.025 / 50.0) * 50)


static func peace(sim: Sim, a: int, b: int) -> void:
	var s := sim.state
	s.companies[a].feud.erase(b)
	s.companies[b].feud.erase(a)
	grudge(sim, a, b, -55.0, "")
	grudge(sim, b, a, -55.0, "")
	_h(sim).peace[_key(mini(a, b), maxi(a, b))] = s.t + 480.0
	for r: Dictionary in s.raids.duplicate():
		if r.from in [a, b] and r.on in [a, b]:
			_over(sim, r, "truce")
	sim.news("%s and %s have shaken hands, and counted their fingers" % [s.companies[a].name, s.companies[b].name])


static func command(sim: Sim, cid: int, what: String, args: Dictionary) -> String:
	if sim.hid.get("practice", false):
		return "Not in practice"
	if what == "raid":
		var on := Sim.num(args, "on")
		var squad := Sim.num(args, "squad")
		var no := can_raid(sim.state, cid, on, squad)
		if no == "":
			no = _send(sim, cid, on, squad, "")
		if no == "":
			grudge(sim, on, cid, 40.0, "raid")
		return no
	var with := Sim.num(args, "with")
	if not sim.state.companies.has(with) or with == cid:
		return "Truce with whom?"
	if not at_war(sim.state, cid, with) and sim.state.companies[with].grudge.get(cid, 0.0) < 20.0:
		return "There is nothing to make peace about"
	var cost := truce_cost(sim.state, cid)
	var no := Checks.afford(sim.state, cid, cost)
	if no == "":
		sim.pay(cid, -cost, "Truce", false)
		sim.pay(with, cost, "Truce", false)
		peace(sim, cid, with)
	return no


# ---------------------------------------------------------------- once a second

static func step(sim: Sim, dt: float) -> void:
	var s := sim.state
	var t: float = s.t
	var h := _h(sim)
	if sim.hid.get("practice", false):
		return
	for r: Dictionary in s.raids.duplicate():
		if r not in s.raids:
			continue
		if r.phase == "warn":
			if SimRift.away(s, r.on):          # they wait for the boss to come home
				r.at_t = maxf(r.at_t, t + 8.0)
			elif t >= r.at_t:
				_start(sim, r)
			continue
		var gang: Dictionary = h.get("gang", {}).get(r.id, {"fids": [], "rob": 0.0})
		var alive := 0
		var close := 0
		var b = s.builds.get(r.bid)
		for fid: int in gang.fids:
			var f = s.foes.get(fid)
			if f != null and f.act != "dead":
				alive += 1
				close += 1 if b != null and Vector2(f.x, f.y).distance_to(Sim.build_pos(b)) < 5.5 else 0
		if r.mode == "rob" and b != null and close > 0:
			gang.rob += close * dt
			if gang.rob >= ROB:
				r.title = Defs.BUILDS[b.kind].title.to_lower()
				_steal(sim, r.from, r.on, b, 0.12)
				_over(sim, r, "robbed")
				continue
		if alive == 0 or t >= r.ends or b == null:
			_over(sim, r, "held")
	for cid: int in s.companies:
		var c: Dictionary = s.companies[cid]
		for o: int in c.feud.keys():
			if c.feud[o] <= t:
				c.feud.erase(o)
		if not c.ai or t < 240.0:
			continue
		for o: int in s.companies:
			if o == cid:
				continue
			var x: Dictionary = s.companies[o]
			var over: float = x.worth / maxf(3000.0, c.worth)
			if over > 1.35 and x.worth > 8000.0:
				grudge(sim, cid, o, dt / 60.0 * minf(5.0, 2.2 + (over - 1.35) * 3.0) * (0.5 if x.ai else 1.0), "outgrown")
			else:
				grudge(sim, cid, o, -dt / 60.0 * 1.5, "")
	if t >= h.next:
		h.next = t + 10.0
		_scheme(sim, h, t)


## One look at whether any rival has had enough of somebody.
static func _scheme(sim: Sim, h: Dictionary, t: float) -> void:
	var s := sim.state
	for cid: int in s.companies:
		var c: Dictionary = s.companies[cid]
		if not c.ai or c.owner != 0:
			continue
		for o: int in c.grudge:
			var x: Dictionary = s.companies[o]
			if not x.ai and at_war(s, cid, o) and c.grudge[o] < 50.0 and t > h.offer.get(cid, 0.0) and s.raids.is_empty() and sim.rnd() < 0.15:
				h.offer[cid] = t + 900.0
				SimMail.on(sim, o, "truce_offer", {"who": cid})
		if not s.raids.is_empty() or c.profit < 250.0:       # never two at once
			continue
		var worst := 0
		for o: int in c.grudge:
			if c.grudge[o] >= NERVE[SimRival.brain(sim, cid).style] and c.grudge[o] > c.grudge.get(worst, 0.0):
				worst = o
		if worst == 0 or SimRift.away(s, worst) or s.wave.get("cid", 0) == worst or s.boss != 0 or t < h.spared.get(worst, 0.0) or t < h.peace.get(_key(mini(cid, worst), maxi(cid, worst)), 0.0):
			continue
		var squad := 1 + int(t > 1500.0 and s.companies[worst].worth > 30000.0) + int(t > 3000.0 and s.companies[worst].worth > 90000.0)
		while squad > 1 and Defs.RAID_COST[squad - 1] > c.cash * 0.4:
			squad -= 1
		if Defs.RAID_COST[squad - 1] <= c.cash * 0.5 and can_raid(s, cid, worst, squad) == "" and _send(sim, cid, worst, squad, h.why.get(_key(cid, worst), "outgrown")) == "":
			grudge(sim, cid, worst, -50.0, "")
			h.why.erase(_key(cid, worst))
			return
