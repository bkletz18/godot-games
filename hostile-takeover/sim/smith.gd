extends RefCounted
## The blacksmith: who may put which ability on what, where, and for how much. What there is to put on: data/forge.gd.
## Commands: forge {id: weapon, ability} puts it on or takes it one level up, forge_off {id, ability} takes it off for half its goods.
## No class_name on purpose: a new global name needs the project to be imported again. Others reach it as Sim.Smith.

const Forge := preload("res://data/forge.gd")
const FAR := "Go to the blacksmith for that"
## Until the town and its blacksmith are in the game, an armory of your own does his work
const STAND_IN := "armory"


## THE one place that says where forging is allowed: "" when this player may forge where they stand. Works on a guest's copy.
## With the town (sim/town.gd) this becomes: return "" if practice or SimTown.at(state, pid, "smith") else FAR, and STAND_IN with its button goes
static func at_forge(state: Dictionary, pid: int, practice := false) -> String:
	if practice:
		return ""
	var f: Variant = state.get("fighters", {}).get(pid)
	if not f is Dictionary or f.get("down", false):
		return FAR
	for b: Dictionary in state.get("builds", {}).values():
		if b.kind == STAND_IN and int(b.cid) == Sim.firm(state, pid) and Vector2(f.x, f.y).distance_to(Sim.build_pos(b)) <= Forge.REACH:
			return ""
	return FAR


## "" when it can go on now, or one level up, money and goods aside
static func can_forge(state: Dictionary, pid: int, id: String, ability: String, practice := false) -> String:
	var c: Dictionary = state.companies[Sim.firm(state, pid)]
	if Forge.kind(id) == "":
		return "Only weapons can be forged"
	if not ability in Forge.choices(id):
		return "That does not go on this"
	if id not in c.owned_gear and not c.get("items", []).any(func(it: Dictionary) -> bool: return it.base == id):
		return "You don't own that"
	if not Gear.can_hold(Gear.klass_of(Sim.look(state, pid)), id):
		return "That belongs to another class"
	var mine := Forge.on(c, id)
	if int(mine.get(ability, 0)) >= Forge.MOST:
		return "It can't get any better"
	if not mine.has(ability) and mine.size() >= Forge.slots(id):
		return "No room. Take an ability off first"
	return at_forge(state, pid, practice)


static func command(sim: Sim, pid: int, what: String, args: Dictionary) -> String:
	var cid := Sim.firm(sim.state, pid)
	var c: Dictionary = sim.state.companies[cid]
	var id := Sim.word(args, "id")
	var ability := Sim.word(args, "ability")
	var practice: bool = sim.hid.get("practice", false)
	var mine := Forge.on(c, id)
	if what == "forge_off":
		if not mine.has(ability):
			return "It has no such ability"
		var no := at_forge(sim.state, pid, practice)
		if no != "":
			return no
		var back := Forge.refund(ability, mine[ability])
		mine.erase(ability)
		c.forged[id] = mine
		if mine.is_empty():
			c.forged.erase(id)
		for g: String in back:
			sim.add_stock(cid, g, back[g])
		return ""
	var no := can_forge(sim.state, pid, id, ability, practice)
	if no != "":
		return no
	var level := int(mine.get(ability, 0)) + 1
	var cost := Forge.cost(ability, level)
	no = SimGrowth._buy(sim, cid, "Forging", cost.cash, cost.needs)
	if no != "":
		return no
	mine[ability] = level
	if not c.get("forged") is Dictionary:
		c["forged"] = {}
	c.forged[id] = mine
	sim.emit_event({"kind": "forged", "cid": cid, "pid": pid, "id": id, "ability": ability, "level": level, "at": sim.where(pid)})
	return ""


## What the next level costs in cash, 0 when it cannot be bought. For the host's "ask me first" rule
static func price(state: Dictionary, pid: int, id: String, ability: String) -> int:
	if can_forge(state, pid, id, ability) != "":
		return 0
	return int(Forge.cost(ability, int(Forge.on(state.companies[Sim.firm(state, pid)], id).get(ability, 0)) + 1).cash)
