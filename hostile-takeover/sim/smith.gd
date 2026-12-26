extends RefCounted
## The blacksmith: who may put which ability on what, where, and for how much. What there is to put on: data/forge.gd.
## Commands: forge {id: weapon, ability} puts it on or takes it one level up, forge_off {id, ability} takes it off for half its goods.
## item: the number of a found weapon, in place of id. over: the trait on it that makes room for a new ability, gone for good.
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


## "" when it can go on now, or one level up, money and goods aside. it: the found weapon, {} for a plain one
static func can_forge(state: Dictionary, pid: int, id: String, ability: String, it := {}, over := "", practice := false) -> String:
	var c: Dictionary = state.companies[Sim.firm(state, pid)]
	if Forge.kind(id) == "":
		return "Only weapons can be forged"
	if not ability in Forge.choices(id):
		return "That does not go on this"
	if it.is_empty() and id not in c.owned_gear and int(Gear.WEAPONS.get(id, Gear.GUNS.get(id, {})).cost) > 0:
		return "You don't own that"
	if not Gear.can_hold(Gear.klass_of(Sim.look(state, pid)), id):
		return "That belongs to another class"
	var mine := Forge.of(c, id, it)
	if int(mine.get(ability, 0)) >= Forge.MOST:
		return "It can't get any better"
	var traits := Forge.traits(it)
	if not mine.has(ability) and mine.size() + traits.size() >= Forge.slots(id, it) and not over in traits:
		return "No room. Pick the trait it replaces" if mine.is_empty() and not traits.is_empty() else "No room. Take an ability off first"
	return at_forge(state, pid, practice)


## The weapon the arguments name: [id, item]. ["", {}] when there is none
static func _named(c: Dictionary, args: Dictionary) -> Array:
	if not args.has("item"):
		return [Sim.word(args, "id"), {}]
	var it := Gear.item_of(c, Sim.num(args, "item"))
	return [String(it.get("base", "")), it]


static func command(sim: Sim, pid: int, what: String, args: Dictionary) -> String:
	var cid := Sim.firm(sim.state, pid)
	var c: Dictionary = sim.state.companies[cid]
	var named := _named(c, args)
	var id: String = named[0]
	var it: Dictionary = named[1]
	var ability := Sim.word(args, "ability")
	var practice: bool = sim.hid.get("practice", false)
	var mine := Forge.of(c, id, it)
	if what == "forge_off":
		if not mine.has(ability):
			return "It has no such ability"
		var no := at_forge(sim.state, pid, practice)
		if no != "":
			return no
		give_back(sim, cid, Forge.refund(ability, mine[ability], id, it))
		mine.erase(ability)
		_put(c, id, it, mine)
		return ""
	var over := Sim.word(args, "over")
	var no := can_forge(sim.state, pid, id, ability, it, over, practice)
	if no != "":
		return no
	var level := int(mine.get(ability, 0)) + 1
	var swaps := level == 1 and over in Forge.traits(it) and mine.size() + Forge.traits(it).size() >= Forge.slots(id, it)
	var cost := Forge.cost(ability, level, id, it, swaps)
	no = SimGrowth._buy(sim, cid, "Forging", cost.cash, cost.needs)
	if no != "":
		return no
	if swaps:
		it.traits.erase(over)
	mine[ability] = level
	_put(c, id, it, mine)
	sim.emit_event({"kind": "forged", "cid": cid, "pid": pid, "id": id, "item": int(it.get("id", 0)), "ability": ability, "level": level, "at": sim.where(pid)})
	return ""


static func _put(c: Dictionary, id: String, it: Dictionary, mine: Dictionary) -> void:
	if not it.is_empty():
		it["forged"] = mine
		return
	if not c.get("forged") is Dictionary:
		c["forged"] = {}
	c.forged[id] = mine
	if mine.is_empty():
		c.forged.erase(id)


static func give_back(sim: Sim, cid: int, goods: Dictionary) -> void:
	for g: String in goods:
		sim.add_stock(cid, g, goods[g])


## A found weapon is broken up: half of what was forged on it comes back
static func scrapped(sim: Sim, cid: int, it: Dictionary) -> void:
	var mine := Forge.of({}, it.base, it)
	for a: String in mine:
		give_back(sim, cid, Forge.refund(a, mine[a], it.base, it))


## What the next level costs in cash, 0 when it cannot be bought. For the host's "ask me first" rule
static func price(state: Dictionary, pid: int, args: Dictionary) -> int:
	var c: Dictionary = state.companies[Sim.firm(state, pid)]
	var named := _named(c, args)
	var ability := Sim.word(args, "ability")
	if can_forge(state, pid, named[0], ability, named[1], Sim.word(args, "over")) != "":
		return 0
	return int(Forge.cost(ability, int(Forge.of(c, named[0], named[1]).get(ability, 0)) + 1, named[0], named[1]).cash)


## A save from before the forge had honing, five steps of +10% for each weapon. All of its money and goods come back, once. Returns the money
static func unhone(c: Dictionary) -> int:
	var sum := 0
	if c.get("hone") is Dictionary:
		for id: Variant in c.hone:
			var own: float = Gear.WEAPONS.get(id, Gear.GUNS.get(id, {})).get("cost", 0)
			for step in clampi(int(c.hone[id]), 0, 5):
				sum += roundi((600.0 + own * 0.6) * pow(1.9, step) / 50.0) * 50
				var needs: Dictionary = {"steel": 8 * (step + 1)} if step < 2 else {"parts": 3 * step, "crystal": 6 * step}
				for g: String in needs:
					c.stock[g] = int(c.stock.get(g, 0)) + needs[g]
	c.erase("hone")
	c.cash += sum
	return sum
