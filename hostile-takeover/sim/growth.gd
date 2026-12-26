class_name SimGrowth
extends RefCounted
## What a company's boss learns and owns as a fighter: experience, levels, skills, honed gear, spells, and the cash dropped on death.

const SPELLS_FIRST := ["bolt", "frost", "chain", "heal"]
const KILLS := {"crawler": 9, "spitter": 14, "brute": 34, "bulwark": 38, "stalker": 24, "needler": 24, "warden": 420, "foreman": 850, "repo": 220, "board": 1600, "thug": 16, "enforcer": 34}
const FIRSTS := {"field": 10, "farm": 20, "drill": 25, "generator": 15, "kitchen": 30, "refinery": 45, "factory": 90, "tower": 20, "barracks": 20, "warehouse": 15, "fence": 10,
	"armory": 60, "shield": 160, "reactor": 220, "exchange": 320}
## Your backers pay for each kind of building the first time, which carries a new company through its opening
const BACKING := {"farm": 150, "field": 100, "drill": 250, "generator": 150, "kitchen": 400, "tower": 250, "refinery": 500, "factory": 800, "warehouse": 100, "barracks": 150}
const MILE := 10000.0                 # worth between milestones
const GRAVE_NEAR := 2.0


## Every field version 2 added to a company, with what it is worth on day one. Together, Sim moves gun, spells, item and gun_item to the players.
static func fields() -> Dictionary:
	return {"gun": "", "spells": SPELLS_FIRST.duplicate(), "known_spells": SPELLS_FIRST.duplicate(), "hone": {}, "skills": {}, "points": 0, "xp": 0.0, "level": 1, "bosses": 0,
		"sell_rate": 1.0, "overdrive": false,
		"feud": {}, "grudge": {}, "items": [], "item": 0, "gun_item": 0, "chapter": 1, "beaten": [], "jobs": 0, "depth": 0, "rift_trips": 0, "trucks": 2, "truck_level": 0, "raid_rest": 0.0, "boost": {}, "mail": [], "outpost": ""}


static func book(sim: Sim, cid: int) -> Dictionary:
	if not sim.hid.has("growth"):
		sim.hid.growth = {}
	if not sim.hid.growth.has(cid):
		sim.hid.growth[cid] = {"firsts": [], "mark": maxi(0, int(sim.state.companies[cid].worth / MILE)), "relief": 0.0}
	return sim.hid.growth[cid]


## What a kill is worth in experience, from its "foe_dead" event: the kind's number (KILLS) times the creature's own share ("xp" on it: a regrown
## nest's guard, a pack called too often).
static func kill_xp(sim: Sim, e: Dictionary) -> float:
	return float(KILLS.get(e.get("foe", ""), 8)) * clampf(float(sim.state.foes.get(e.get("fid", 0), {}).get("xp", 1.0)), 0.0, 1.0)


static func add_xp(sim: Sim, cid: int, n: float, why: String) -> void:
	if n <= 0.0 or not is_finite(n) or not sim.state.companies.has(cid) or sim.hid.get("practice", false):
		return
	var c: Dictionary = sim.state.companies[cid]
	c.xp += n
	sim.emit_event({"kind": "xp", "cid": cid, "n": roundi(n), "why": why})
	while c.xp >= Gear.xp_for(c.level):
		c.xp -= Gear.xp_for(c.level)
		c.level += 1
		if Sim.together(sim.state):       # 6.3: everybody has their own tree, so everybody gets the point
			for p: Dictionary in sim.state.players.values():
				if int(p.cid) == cid:
					p.points = int(p.get("points", 0)) + 1
		else:
			c.points += 1
		sim.emit_event({"kind": "level", "cid": cid, "level": c.level})
		SimMail.on(sim, cid, "level_%d" % c.level)


## Experience for doing something the first time.
static func first(sim: Sim, cid: int, what: String) -> void:
	var b := book(sim, cid)
	if FIRSTS.has(what) and what not in b.firsts:
		SimMail.on(sim, cid, what)
		b.firsts.append(what)
		add_xp(sim, cid, FIRSTS[what], "First " + Defs.BUILDS[what].title.to_lower())
		if BACKING.has(what) and not sim.state.companies[cid].ai:
			sim.pay(cid, BACKING[what], "Backers: first " + Defs.BUILDS[what].title.to_lower(), false)


static func milestones(sim: Sim, cid: int) -> void:
	var b := book(sim, cid)
	var at := int(sim.state.companies[cid].worth / MILE)
	while b.mark < at:
		b.mark += 1
		add_xp(sim, cid, 45.0 + 9.0 * b.mark, "Worth %s" % Defs.fmt(b.mark * MILE))
		SimMail.on(sim, cid, "worth_%d" % (b.mark * 10))


# ---------------------------------------------------------------- skills, honing, spells

static func respec_cost(c: Dictionary) -> int:
	return 2000 + 500 * int(c.level)


## Goods and money for something from a recipe of needs. "" = taken, otherwise what is missing.
static func _buy(sim: Sim, cid: int, title: String, cash: int, needs: Dictionary) -> String:
	var c: Dictionary = sim.state.companies[cid]
	for g: String in needs:
		var miss: int = needs[g] - int(c.stock.get(g, 0))
		if miss > 0:
			return "You need %d more %s" % [miss, Defs.GOODS[g].title.to_lower()]
	var no := Checks.afford(sim.state, cid, cash)
	if no != "":
		return no
	sim.pay(cid, -cash, title, false)
	for g: String in needs:
		sim.add_stock(cid, g, -needs[g])
	return ""


## "" = this can be honed one more step now, money and goods aside. Works on a guest's state too.
static func can_hone(state: Dictionary, cid: int, id: String) -> String:
	var c: Dictionary = state.companies[cid]
	if not Gear.WEAPONS.has(id) and not Gear.GUNS.has(id):
		return "Only weapons and guns can be honed"
	if id not in c.owned_gear and not c.items.any(func(it: Dictionary) -> bool: return it.base == id):
		return "You don't own that"
	var step := int(c.hone.get(id, 0))
	if step >= Gear.HONE_MOST:
		return "It can't get any sharper"
	if step >= 2 and not has_build(state, cid, "armory"):
		return "Steps past the second need an armory"
	return ""


static func has_build(state: Dictionary, cid: int, kind: String) -> bool:
	for b: Dictionary in state.builds.values():
		if b.cid == cid and b.kind == kind:
			return true
	return false


## pid: who asks. spell_set is theirs alone, and together so are learn and respec; the rest is the company's.
static func command(sim: Sim, pid: int, what: String, args: Dictionary) -> String:
	var cid := Sim.firm(sim.state, pid)
	var c: Dictionary = sim.state.companies[cid]
	var p: Dictionary = sim.state.players[pid]
	var id := Sim.word(args, "id")
	match what:
		"hone":
			var no := can_hone(sim.state, cid, id)
			if no != "":
				return no
			var step := int(c.hone.get(id, 0))
			var cost := Gear.hone_cost(id, step)
			no = _buy(sim, cid, "Honing", cost.cash, cost.needs)
			if no == "":
				c.hone[id] = step + 1
			return no
		"learn":
			if Sim.together(sim.state):
				var not_yet := SkillTree.can_learn(Gear.klass_of(p), p.skills, int(p.points), id)
				if not_yet == "":
					p.points -= int(SkillTree.node(id).cost)
					p.skills[id] = 1
					sim._refresh(cid)
				return not_yet
			var no := Gear.can_learn(c, id)
			if no == "":
				c.points -= 1
				c.skills[id] = int(c.skills.get(id, 0)) + 1
				sim._refresh(cid)
			return no
		"respec":
			var whose := p if Sim.together(sim.state) else c
			var n := SkillTree.spent(p.skills) if Sim.together(sim.state) else 0
			if not Sim.together(sim.state):
				for r in c.skills.values():
					n += int(r)
			if n == 0:
				return "You haven't learned anything yet"
			var no := Checks.afford(sim.state, cid, respec_cost(c))
			if no == "":
				sim.pay(cid, -respec_cost(c), "Retraining", false)
				whose.points += n
				whose.skills = {}
				sim._refresh(cid)
			return no
		"spell_learn":
			if not Gear.SPELLS.has(id):
				return "No such spell"
			if Gear.knows(c, id):
				return "You already know it"
			var k := Gear.klass_of(p)
			if not Gear.can_cast(k, id):
				return "That spell belongs to another class"
			if Sim.together(sim.state) and Town.only_from(id) != "":
				return Town.ONLY
			var no := _buy(sim, cid, Gear.SPELLS[id].title, Gear.SPELLS[id].cost, Gear.SPELLS[id].needs)
			if no == "":
				c.known_spells.append(id)
				if p.spells.has(""):          # a free key takes it at once
					p.spells[p.spells.find("")] = id
			return no
		"spell_set":
			var slot := Sim.num(args, "slot")
			if slot < 0 or slot > 3:
				return "Pick one of the four slots"
			if not Gear.can_cast(Gear.klass_of(p), id):
				return "That spell belongs to another class"
			if not Gear.knows(c, id):
				return "You don't know that spell"
			var old: int = p.spells.find(id)
			if old >= 0:
				p.spells[old] = p.spells[slot]
			p.spells[slot] = id
			return ""
	return "Unknown command"


# ---------------------------------------------------------------- death

static func _where(sim: Sim, pid: int) -> Vector2:
	return sim.where(pid)


## A fighter went down: part of the company's cash stays where it fell. Graves are kept by player.
static func died(sim: Sim, pid: int) -> void:
	if SimRift.inside(sim.state, pid):
		SimRift.died(sim, pid)
		return
	var cid := Sim.firm(sim.state, pid)
	var c: Dictionary = sim.state.companies[cid]
	if SimSiege.on(sim.state):            # down in a siege costs time, not money
		return
	SimMail.on(sim, cid, "death")
	var at := _where(sim, pid)
	if at == Vector2.INF:
		at = sim.hq_pos(cid)
	at = at.clamp(Vector2.ZERO, Vector2(Defs.MAP) * Defs.CELL - Vector2.ONE * 0.1)
	var old = sim.state.graves.get(pid)
	if old != null:
		sim.state.graves.erase(pid)
		sim.emit_event({"kind": "grave", "cid": cid, "pid": pid, "what": "lost", "n": roundi(old.cash), "at": Vector2(old.x, old.y)})
		sim.news("%s fell again. The %s dropped last time is gone for good" % [sim.who(pid), Defs.fmt(old.cash)])
	var n := minf(c.cash, clampf(c.cash * 0.12, 50.0, 5000.0))
	if n < 1.0:
		return
	sim.pay(cid, -n, "Dropped where you fell", false, at, true)
	sim.state.graves[pid] = {"x": at.x, "y": at.y, "cash": n, "t": sim.state.t}
	sim.hid.get_or_add("grave_seen", {})[pid] = false
	sim.emit_event({"kind": "grave", "cid": cid, "pid": pid, "what": "dropped", "n": roundi(n), "at": at})


## Its owner picks it up by walking over it. It counts only after the owner was seen down, so the last living position doesn't take it straight back.
static func graves(sim: Sim) -> void:
	for pid: int in sim.state.graves.keys():
		var g: Dictionary = sim.state.graves[pid]
		var f = sim.state.fighters.get(pid)
		var cid := Sim.firm(sim.state, pid)
		if not sim.state.companies.has(cid) or not f is Dictionary:
			continue
		var seen: Dictionary = sim.hid.get_or_add("grave_seen", {})
		var at := _where(sim, pid)
		if f.get("down") is bool and f.down or at.distance_to(Vector2(g.x, g.y)) > 6.0:
			seen[pid] = true
			continue
		if seen.get(pid, true) and at.distance_to(Vector2(g.x, g.y)) <= GRAVE_NEAR:
			sim.state.graves.erase(pid)
			seen.erase(pid)
			sim.pay(cid, g.cash, "Picked up what you dropped", false, at, true)
			sim.emit_event({"kind": "grave", "cid": cid, "pid": pid, "what": "taken", "n": roundi(g.cash), "at": at})
