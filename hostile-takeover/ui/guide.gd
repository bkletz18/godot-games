class_name Guide
extends RefCounted
## Works out the one thing a new company should do next, from its real land, cash and power, so a step is never impossible.
## Only needs a state and the world, so test/guide.gd can play by it.

const STEPS: Array[String] = ["farm", "fields", "hunt", "drill", "kitchen", "tower", "tractor", "skill", "refinery", "weapon", "boss"]
## Together there is no boss to wake: the last step makes room on the power line, and the reward is a free factory (SimSiege.guide).
## The tower and the tractor come after it (later_step). Skill comes while the refinery makes the first steel
const STEPS_TOGETHER: Array[String] = ["farm", "fields", "hunt", "drill", "kitchen", "refinery", "skill", "weapon", "power"]


## The steps of this game, in order.
static func steps(state: Dictionary) -> Array[String]:
	return STEPS_TOGETHER if Sim.together(state) else STEPS


## The steps to show as done on the row of marks: only the unbroken run from the left. A later step that happens to be done already
## (nothing to learn yet, say) lights up when its turn comes, so the row never looks half filled from the middle.
static func lit(done_now: Dictionary, ids: Array) -> Dictionary:
	var out := {}
	for id: String in ids:
		if not done_now.has(id):
			break
		out[id] = true
	return out


## Power the free factory will draw: the last step leaves this much spare.
static func spare_power() -> int:
	return maxi(0, -int(Defs.BUILDS["factory"].power))


## Everything the steps ask about, gathered once.
## pid: the player who reads it (0: nobody in particular), for the lines that depend on what their fighter is doing.
static func look(state: Dictionary, world: World, cid: int, pid := 0) -> Dictionary:
	var n := {}
	var digs := {}
	for b: Dictionary in state.builds.values():
		if int(b.cid) == cid:
			n[b.kind] = int(n.get(b.kind, 0)) + 1
			if b.kind == "drill":
				digs[b.make] = true
	return {"n": n, "digs": digs, "state": state, "world": world, "cid": cid, "c": state.companies[cid], "pid": pid}


## Has the reader (or, for nobody in particular, anybody of the company) learned a skill, or is there no point to spend yet?
static func _spent(k: Dictionary) -> bool:
	var rest := 0
	for pid: int in k.state.get("players", {}):
		var p: Dictionary = k.state.players[pid]
		if int(p.get("cid", 0)) != int(k.cid) or int(k.pid) not in [0, pid]:
			continue
		if not p.get("skills", {}).is_empty():
			return true
		rest += int(p.get("points", 0))
	return rest == 0


static func done(k: Dictionary, id: String) -> bool:
	var c: Dictionary = k.c
	match id:
		"farm": return k.n.has("farm")
		"fields": return int(k.n.get("field", 0)) >= 4 or (int(k.n.get("field", 0)) >= 2 and not _spot(k, "field", true))      # enough for now
		"hunt": return int(c.get("hunts", 0)) > 0 or k.n.has("kitchen") or k.n.has("refinery")
		"drill": return k.n.has("drill")
		"kitchen": return k.n.has("kitchen") or k.n.has("refinery")
		"tower": return k.n.has("tower") or k.n.has("barracks") or int(k.n.get("fence", 0)) >= 4
		"tractor": return int(c.machine) > 0
		"skill": return _spent(k)
		"refinery": return k.n.has("refinery")
		"weapon": return "sabre" in c.owned_gear or Sim.crew(k.state, k.cid).any(func(p: int) -> bool: return k.state.players[p].weapon != "pipe" or Gear.klass_of(k.state.players[p]) != "")
		"power": return k.n.has("factory") or int(c.pow_made) - int(c.pow_used) >= spare_power()
		"boss":
			if Sim.together(k.state):         # not a step there any more (see STEPS_TOGETHER)
				return true
			return int(c.get("chapter", 1)) > 1 or int(c.bosses) > 0 or int(c.relics) > 0
	return true


## 5.8: the first hunt teaches three moves, one line at a time, from what the reader's fighter is doing right now:
## a kill or a perfect parry opens the flash; the two rings while it is near; hits build charge; with a mark of charge, the heavy key spends it; and with a gun, the swap key (once the first creature is down).
const RINGS_NEAR := 12.0              # metres to the nearest of the pack at which the line about the rings shows
const HUNT_POWER := 1.0               # charge (Fighter.built) from which the line about the heavy blow shows
static func hunt_line(k: Dictionary) -> String:
	var pid := int(k.get("pid", 0))
	var f: Dictionary = k.state.get("fighters", {}).get(pid, {})
	var w: Dictionary = k.state.get("hunt", {}).get(k.cid, {})
	if float(f.get("flash", 0.0)) > 0.0 and int(f.get("flash_fid", 0)) != 0:
		return "Now! %s on the marked enemy and you flash to it" % UiSkin.key("attack")
	var fresh: bool = int(w.get("left", 0)) >= int(w.get("all", 0))      # none of the pack is down yet
	if fresh and float(f.get("power", 0.0)) < HUNT_POWER * 2.0 and _pack_near(k, f):
		return "Gold ring: %s as it touches you. Red ring: %s out of the way" % [UiSkin.key("guard"), UiSkin.key("roll")]
	if float(f.get("power", 0.0)) >= HUNT_POWER:
		return "Charge is up. %s spends it all in one heavy blow" % UiSkin.key("heavy")
	if pid != 0 and String(Gear.held(Sim.look(k.state, pid)).gun) != "" and int(w.get("left", 0)) < int(w.get("all", 0)):
		return "%s swaps blade and gun. A click uses the one in your hand" % UiSkin.key("swap")
	return "Follow the gold marker. %s hits, %s guards. Every hit builds charge" % [UiSkin.key("attack"), UiSkin.key("guard")]


## g: the step to do now. While it waits (for cash from the refinery on, or for steel) there is something to do that costs nothing:
## the skill point, then a look at your class. {} when neither is open.
static func meanwhile(k: Dictionary, g: Dictionary) -> Dictionary:
	var id := String(g.get("id", ""))
	if not id in ["refinery", "weapon", "power"] or not (float(g.cost) > float(k.c.cash) or id == "weapon" and g.nav == "" and g.cost == 0):
		return {}
	if not done(k, "skill"):
		return todo(k, "skill")
	if Gear.klass_of(k.state.get("players", {}).get(int(k.get("pid", 0)), {})) != "" and not k.get("seen_class", false):
		return {"id": "look", "text": "While you wait, look at your class", "nav": "gear", "tab": "kit", "in": "This page shows what your class can do and what it unlocks", "cost": 0}
	return {}


static func _pack_near(k: Dictionary, f: Dictionary) -> bool:
	if not f.has("x"):
		return false
	var w: Dictionary = k.state.get("hunt", {}).get(k.cid, {})
	if w.is_empty() or Vector2(w.x, w.y).distance_to(Vector2(f.x, f.y)) > 60.0:
		return false
	return k.state.get("foes", {}).values().any(func(o: Dictionary) -> bool: return Vector2(o.x, o.y).distance_to(Vector2(f.x, f.y)) < RINGS_NEAR)


## After the free factory: a tower, then a tractor, each only once there is cash for it. {} otherwise, and once the camp stands.
static func later_step(state: Dictionary, world: World, cid: int) -> Dictionary:
	if not Sim.together(state) or not state.get("guide_done", false) or not state.companies.has(cid):
		return {}
	var k := look(state, world, cid)
	if not k.n.has("factory") or k.n.has("camp"):
		return {}
	for id: String in ["tower", "tractor"]:
		if not done(k, id):
			var g := todo(k, id)
			g["short"] = {"tower": "Build a tower near your farm", "tractor": "Buy a tractor: faster fields"}[id] if g.get("pick", id) in ["tower", id] else "Build a generator"
			return g if g.get("pick", "") != "claim" and float(g.cost) <= float(k.c.cash) else {}
	return {}


## 5.7, after the free factory: "Make your next class item", then take it. For one player, from the rules' own plan (SimSiege.make_plan).
## {} when there is nothing to do: no class, the item beyond the two starting ones is already carried, or no factory or goods yet (the Class page says what is missing).
## {"id": "klass", "text", "in", "nav": "gear", "tab": "kit", "fix": "" (press Make this) | "wait" | "take"}
const KLASS_STEP_ITEMS := 3           # the step is done once you carry this many items of your class: one more than you started with
static func klass_step(state: Dictionary, pid: int) -> Dictionary:
	var p: Dictionary = state.get("players", {}).get(pid, {})
	var st := Gear.standing(p)
	if not Sim.together(state) or st.id == "" or int(st.n) >= KLASS_STEP_ITEMS:
		return {}
	var plan := SimSiege.make_plan(state, pid)
	var id := String(plan.id)
	if id == "" or not String(plan.fix) in ["", "wait", "take"]:
		return {}
	var name_ := String(Gear.KIT[id].title)
	var out := {"id": "klass", "nav": "gear", "tab": "kit", "fix": String(plan.fix), "item": id, "cost": 0}
	match String(plan.fix):
		"wait":
			out.merge({"text": "Your %s is being made" % name_, "in": String(plan.why) + ". Nothing to press"})
		"take":
			out.merge({"text": "Take your %s" % name_, "in": "It is ready. Stand at headquarters or the siege camp, open Class and press Take it"})
		_:
			out.merge({"text": "Make your next class item", "in": "Open Character, Class, and press Make this. A factory makes one %s" % name_})
	return out


## {"id","text","nav","tab","pick","name","place","cost"}: what to do for this step right now. It may be something it needs first.
static func todo(k: Dictionary, id: String) -> Dictionary:
	match id:
		"farm":
			if _spot(k, "field"):
				return _build(k, id, "Start with a farm", "farm", "farm", "Click a green spot, next to brown soil")
			return _land(k, id, "farm", "Your land has no fertile soil")
		"fields":
			var left := 4 - int(k.n.get("field", 0))
			if not _spot(k, "field", true):
				if _spot(k, "field"):
					return _build(k, id, "Your fields have run out of room", "farm", "farm", "Click a green spot, next to brown soil")
				return _land(k, id, "farm", "You need more soil")
			return _build(k, id, "Plant %d field%s. Wheat sells by itself" % [left, "" if left == 1 else "s"], "farm", "field", "Pick the wheat seed, then click or drag over brown soil near your farm")
		"hunt":
			var on: bool = k.state.get("hunt", {}).has(k.cid)
			return {"id": id, "text": "Quick cash: beat a group of creatures", "nav": "", "in": hunt_line(k) if on else "Press %s to call one near you" % UiSkin.cap("hunt"), "cost": 0}
		"drill": return _dig(k, id, "", "Dig up something to sell")
		"kitchen": return _build(k, id, "Turn wheat into bread. It sells for three times as much", "make", "kitchen", "Click any green spot")
		"tower": return _build(k, id, "Creatures will come. Protect your buildings", "defend", "tower", "Click a spot close to your farm and drill")
		"tractor": return {"id": id, "text": "A tractor works fields much faster", "nav": "build", "tab": "farm", "name": "the tractor", "in": "Scroll down and buy the Tractor", "cost": Defs.MACHINES[1].cost}
		"skill": return {"id": id, "text": "You have a skill point", "nav": "skills", "in": "Pick a skill with a bright ring, then press Learn", "cost": 0}
		"refinery":
			for g: String in ["iron_ore", "coal"]:
				if not k.digs.has(g):
					return _dig(k, id, g, "Steel needs iron ore and coal")
			return _build(k, id, "Turn iron ore and coal into steel", "make", "refinery", "Click any green spot")
		"weapon":
			var steel := int(k.c.stock.get("steel", 0))
			var need: int = Defs.WEAPONS.sabre.needs.steel
			if steel < need:
				return {"id": id, "text": "Your refinery is making steel", "nav": "", "in": "You have %d of the %d steel a sabre takes. Nothing to press, just wait" % [steel, need], "cost": 0}
			return {"id": id, "text": "Arm yourself", "nav": "gear", "in": "Pick the Steel sabre, then press Make", "cost": Defs.WEAPONS.sabre.cost}
		"power":
			var more := int(k.n.get("generator", 0)) > 0
			return {"id": id, "text": "Build a second generator" if more else "Build a generator", "nav": "build", "tab": "power", "pick": "generator",
				"in": "Pick the Generator. The factory you get next needs the power", "name": String(Defs.BUILDS["generator"].title), "place": "Click any green spot", "cost": Checks.build_cost(k.state, k.cid, "generator")} if _spot(k, "generator") else _land(k, id, "", "You have run out of room")
		"boss":
			if Sim.together(k.state):
				return {}
			for g: Dictionary in _goals(k.state, k.cid):
				if not g.done:
					return _goal(k, id, g)
			return {"id": id, "text": "Everything is ready for the Repo Man", "nav": "", "in": "", "cost": _wake_cost()}
	return {}


## What the chapter still asks for. The file is looked up by name, so the guide also runs on rules without chapters.
static func _goals(state: Dictionary, cid: int) -> Array:
	return load("res://sim/story.gd").progress(state, cid) if ResourceLoader.exists("res://sim/story.gd") else []


static func _wake_cost() -> int:
	var a: GDScript = load("res://sim/anger.gd")
	return int(a.wake_cost("repo"))


## A goal of the chapter as a step: {"goal"} marks that nothing has to be fought yet.
static func _goal(k: Dictionary, id: String, g: Dictionary) -> Dictionary:
	if g.id == "refinery":
		return todo(k, "refinery").merged({"id": id, "goal": g.id}, true)
	if g.id == "weapon":
		return todo(k, "weapon").merged({"id": id, "goal": g.id}, true)
	return {"id": id, "goal": g.id, "text": "%s. You are at %s" % [g.text, Defs.fmt(g.have)], "nav": "", "in": hint(g.id), "cost": 0}


## How to reach a goal of any chapter. Only things you can do in that chapter.
static func hint(goal: String) -> String:
	return {"refinery": "Build menu, Make. It takes iron ore and coal", "weapon": "Character menu, Gear. The steel sabre takes 10 steel from your refinery",
		"worth": "Buildings, goods and cash all count. Add drills and plants, and sell what they make", "factory": "Build menu, Make. It turns steel into things worth far more",
		"jobs": "Deliver a contract in the Market, or clear a depth of the Rift at the portal", "armory": "Build menu, Defend", "exchange": "Build menu, Power"}.get(goal, "")


static func _build(k: Dictionary, id: String, text: String, tab: String, kind: String, place: String) -> Dictionary:
	# a machine without power just crawls, so power comes first
	var draw := -int(Defs.BUILDS[kind].power)
	if draw > 0 and int(k.c.pow_used) + draw > int(k.c.pow_made):
		text = "The next building needs more power"
		tab = "power"
		kind = "generator"
		place = "Click any green spot"
	if kind != "field" and not _spot(k, kind):
		return _land(k, id, "", "You have run out of room")
	return {"id": id, "text": text, "nav": "build", "tab": tab, "pick": kind, "name": "Wheat" if kind == "field" else String(Defs.BUILDS[kind].title), "place": place, "cost": Checks.build_cost(k.state, k.cid, kind)}


static func _dig(k: Dictionary, id: String, ore: String, text: String) -> Dictionary:
	for h: Dictionary in Checks.help_cells(k.state, k.world, k.cid, "drill"):
		if not h.has("land") and (ore == "" or under(k, h.x, h.y) == ore):
			return _build(k, id, text, "mine", "drill", "Click the pulsing %s on your land" % ("deposit" if ore == "" else String(Defs.GOODS[ore].title).to_lower()))
	return _land(k, id, ore if ore != "" else "drill", "Your land has no %s" % ("ore" if ore == "" else String(Defs.GOODS[ore].title).to_lower()))


## The ore a drill would dig there.
static func under(k: Dictionary, x: int, y: int) -> String:
	var n := {}
	for j in 2:
		for i in 2:
			if Checks.ore_left(k.state, k.world, x + i, y + j) > 0:
				var g: String = k.world.deposit(x + i, y + j)
				n[g] = int(n.get(g, 0)) + 1
	var best := ""
	for g: String in n:
		if best == "" or n[g] > n[best]:
			best = g
	return best


## what: "drill" any ore, an ore's name, "farm" soil, "" any land. Knows which plot is the best buy.
static func _land(k: Dictionary, id: String, what: String, text: String) -> Dictionary:
	var best := Vector2i(-1, -1)
	var top := -1.0
	var price := 0
	var next := {}                         # only plots that touch yours: the world has far too many to look at them all
	for key: String in k.state.claims:
		if int(k.state.claims[key]) == k.cid:
			var p := key.split(",")
			for d in Checks.SIDES:
				next[Vector2i(int(p[0]), int(p[1])) + d] = true
	var row: Array = next.keys()
	row.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or a.y == b.y and a.x < b.x)      # the same order for everybody
	for c: Vector2i in row:
		var cx := c.x
		var cy := c.y
		var cost := Checks.claim_cost(k.state, k.world, k.cid, cx, cy)
		if cost < 0:
			continue
		var s: Dictionary = k.world.survey(cx, cy)
		var v: float = 64.0 - s.blocked
		if what == "farm":
			v = minf(s.soil, 40.0)
		elif what == "drill":
			v = 0.0
			for g: String in ["iron_ore", "coal"]:      # the two that steel takes, so the first drill is still right later
				v += minf(s[g], 900.0)
		elif what != "":
			v = minf(s[what], 900.0) if s[what] >= 60 else 0.0
		if v > 0.0:
			v /= cost
		if v > top and v > 0.0:
			top = v
			best = Vector2i(cx, cy)
			price = cost
	if best.x < 0:                         # nothing beside you has it: take the cheapest plot and look again from there
		if what != "":
			return _land(k, id, "", text)
		return {"id": id, "text": text, "nav": "", "in": "No plot beside yours is free. Knock something down to make room", "cost": 0}
	var has: String = {"farm": "fertile soil", "drill": "ore", "": "room to build"}.get(what, "") if not Defs.GOODS.has(what) else String(Defs.GOODS[what].title).to_lower()
	return {"id": id, "text": text, "nav": "build", "tab": "land", "pick": "claim", "name": "Buy land", "place": "Click the plot marked HERE. It has %s" % has, "cost": price, "plot": best}


## joined: it has to touch a farm that stands already
static func _spot(k: Dictionary, kind: String, joined := false) -> bool:
	if kind == "field" and not joined:
		# soil for at least two fields, whether or not a farm is there yet
		var free := 0
		var occ := Checks.occupied(k.state)
		for key: String in k.state.claims:
			if int(k.state.claims[key]) != k.cid:
				continue
			var p := key.split(",")
			var used := {}                    # packed as they come, wherever they fit
			for y in Defs.CLAIM - 1:
				for x in Defs.CLAIM - 1:
					var at := Vector2i(int(p[0]) * Defs.CLAIM + x, int(p[1]) * Defs.CLAIM + y)
					var ok := true
					for j in 2:
						for i in 2:
							ok = ok and not used.has(at + Vector2i(i, j)) and occ[(at.y + j) * Defs.MAP.x + at.x + i] == 0 and not k.world.blocked(at.x + i, at.y + j) and not k.world.steep(at.x + i, at.y + j) and k.world.soil(at.x + i, at.y + j) >= 0.25
					if ok:
						free += 1
						for i in 4:
							used[at + Vector2i(i % 2, i / 2)] = true
		return free >= 3
	for h: Dictionary in Checks.help_cells(k.state, k.world, k.cid, kind):
		if not h.has("land"):
			return true
	return false
