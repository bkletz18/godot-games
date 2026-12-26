class_name SimItems
extends RefCounted
## Weapons with traits: finding them, holding them, breaking them up and changing a trait. What they do is in data/gear.gd.
## The plain weapon and gun stay in player.weapon and player.gun; player.item and player.gun_item go in front of them (Gear.held on Sim.look).
## The items themselves are the company's, and one can be in one hand at a time.

const ESSENCE := [3, 6, 12, 24]        # what scrapping gives, by tier


static func reroll_cost(state: Dictionary, cid: int, it: Dictionary) -> Dictionary:
	var cheap := 1.0
	for b: Dictionary in state.builds.values():
		if b.cid == cid and b.kind == "armory" and b.level > 0:
			cheap = 0.6
	var n := ceili((5 + 5 * it.tier) * cheap)
	return {"essence": n} if it.tier < 2 else {"essence": n, "voidglass": it.tier - 1}


## power: 1 for the first depth of the Rift, about 9 for the deepest anyone goes. least: the lowest tier it may be.
static func roll(sim: Sim, power: float, least := 0) -> Dictionary:
	var r := sim.rnd()
	var tier := maxi(least, 3 if r < power * 0.008 else 2 if r < power * 0.035 else 1 if r < 0.25 + power * 0.05 else 0)
	var classes := []                     # 6.1: what turns up fits somebody who plays
	for p: Dictionary in sim.state.get("players", {}).values():
		var f := Gear.klass_of(p) if p.get("on", true) else ""
		if f != "" and f not in classes:
			classes.append(f)
	var it := Gear.roll_item(sim._rng, tier, "", classes)
	while Sim.together(sim.state) and Town.only_from(it.base) != "":      # those come from the town's quests alone
		it = Gear.roll_item(sim._rng, tier, "", classes)
	it.id = sim.new_id()
	return it


static func give(sim: Sim, cid: int, it: Dictionary) -> void:
	var c: Dictionary = sim.state.companies[cid]
	if c.ai:
		return
	if c.items.size() >= Defs.ITEMS_MOST:
		sim.add_stock(cid, "essence", ESSENCE[it.tier])
		sim.news("%s has no room for another weapon. The %s was broken up for essence" % [c.name, Gear.item_title(it)])
		return
	c.items.append(it)
	sim.emit_event({"kind": "item", "cid": cid, "item": it.duplicate(true)})
	if it.tier >= 2:
		SimMail.on(sim, cid, "item", {"item": Gear.item_title(it)})


## The player who has it in hand, 0 when it lies in the store.
static func holder(state: Dictionary, cid: int, id: int) -> int:
	for pid: int in state.get("players", {}):
		var p: Dictionary = state.players[pid]
		if int(p.get("cid", 0)) == cid and id != 0 and (int(p.get("item", 0)) == id or int(p.get("gun_item", 0)) == id):
			return pid
	return 0


static func command(sim: Sim, pid: int, what: String, args: Dictionary) -> String:
	var cid := Sim.firm(sim.state, pid)
	var c: Dictionary = sim.state.companies[cid]
	var p: Dictionary = sim.state.players[pid]
	var it := Gear.item_of(c, Sim.num(args, "id"))
	if it.is_empty():
		return "You don't have that"
	var key := "gun_item" if Gear.is_gun(it.base) else "item"
	var has := holder(sim.state, cid, it.id)
	match what:
		"item_equip":                  # what you already hold goes away again
			if has != 0 and has != pid:
				return "%s is holding that" % sim.state.players[has].name
			if not Gear.can_hold(Gear.klass_of(p), it.base):
				return Sim._not_yours(it.base)
			p[key] = 0 if p[key] == it.id else it.id
		"item_scrap":
			if has != 0 and has != pid:
				return "%s is holding that" % sim.state.players[has].name
			if p[key] == it.id:
				p[key] = 0
			c.items.erase(it)
			sim.add_stock(cid, "essence", ESSENCE[clampi(it.tier, 0, 3)])
			if it.tier >= 3:
				sim.add_stock(cid, "voidglass", 2)
		"item_reroll":
			var slot := Sim.num(args, "slot")
			if slot < 0 or slot >= it.traits.size():
				return "It has no such trait"
			var cost := reroll_cost(sim.state, cid, it)
			for g: String in cost:
				var miss: int = cost[g] - int(c.stock.get(g, 0))
				if miss > 0:
					return "You need %d more %s" % [miss, Defs.GOODS[g].title.to_lower()]
			var fresh := Gear.roll_trait(sim._rng, it.tier, it.base, it.traits)
			if fresh == "":
				return "There is nothing else it could be"
			for g: String in cost:
				sim.add_stock(cid, g, -cost[g])
			it.traits[slot] = fresh
	return ""


## Turns a creature into an elite: rank 1 on the open land, 2 as the mini-boss of the Rift. The combat side does it when it knows how.
static func elite(sim: Sim, fid: int, rank: int) -> void:
	var f = sim.state.foes.get(fid)
	if f == null:
		return
	if sim.foes.has_method("make_elite"):
		sim.foes.make_elite(fid, rank)
		return
	var pool := Gear.elite_traits()
	f.traits = []
	for i in rank:
		f.traits.append(pool.pop_at(int(sim.rnd(0, pool.size() - 0.001))))
	f.elite = rank
	f.max *= 2.0 if rank == 1 else 5.0
	f.hp = f.max
