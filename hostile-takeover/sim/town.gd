class_name SimTown
extends RefCounted
## The town behind the portal: when it opens, who may go, what its shops sell, and quests. Who lives there is in data/town.gd.
## state.town {"open": bool, "goods": [offer], "next": when Miss Margin restocks}. The goods are the same for the whole table, and what is sold is gone.
## players[pid].town {"on": {quest: progress}, "done": [quest], "has": [ability], "first": bool, "dose": "", "till": state.t}. Quests, abilities, boons and doses are each player's own.
## companies[cid].meal {"id", "till"}: what the caterer served, for everybody in the company. One at a time.
## Together it opens when the ore depot is yours and the counterattack is over (Sim.Spoils.owes): by then a company has money to spare. In a world without a depot, or against other companies, see step().
## Money and goods are the company's, as everywhere. Most checks are static and work on a guest's state.

const REACH := 12.0                    # from the portal, to go in. A little more than the menus ask, for a guest's late position
const GATE_REACH := 6.0                # from the gate in the town, to go home
const HURT := 6.0                      # seconds since your last blow, given or taken
const RESTOCK := 480.0
const PACK_THERE := 0.5                 # the chance that a restock brings a pack of cards
const SLACK := 2.0                     # metres more than the menus ask
const MARKUP := 1.5
const FIRST := "merchant"              # who waves on a first visit. The others talk too, but only show their mark after the first quest
const PAWN := 0.45                     # of what an item is worth
const GOODS := [["essence", 10, 550], ["voidglass", 3, 850], ["heartstone", 1, 1900]]      # nothing a factory or a workshop makes: those keep their use


# ---------------------------------------------------------------- where somebody is

static func inside(state: Dictionary, pid: int) -> bool:
	var f: Variant = state.get("fighters", {}).get(pid)
	return f is Dictionary and f.get("x") is float and f.get("y") is float and World.in_town(Vector2(f.x, f.y))


## Does this player stand beside somebody of Town.PEOPLE, or at the "gate"?
static func at(state: Dictionary, pid: int, who: String, more := 0.0) -> bool:
	if not inside(state, pid):
		return false
	var f: Dictionary = state.fighters[pid]
	return Vector2(f.x, f.y).distance_to(Town.spot(who)) <= (GATE_REACH if who == "gate" else Town.NEAR) + more


## Who this player can talk to: the nearest of the people or "gate", "" for nobody
static func near(state: Dictionary, pid: int) -> String:
	if not inside(state, pid):
		return ""
	var here := Vector2(state.fighters[pid].x, state.fighters[pid].y)
	var best := ""
	for who: String in Town.PEOPLE.keys() + ["gate"]:
		if at(state, pid, who) and (best == "" or here.distance_to(Town.spot(who)) < here.distance_to(Town.spot(best))):
			best = who
	return best


static func open(state: Dictionary) -> bool:
	return state.get("town", {}).get("open", false)


## What opens it, in words
static func how(state: Dictionary) -> String:
	if not Sim.together(state):
		return "The way opens with chapter 2"
	if Sim.Spoils.owes(state, "town"):
		return "Hold the ore depot first. The key comes after the counterattack"
	return "Take the ore depot. The key hangs in its office" if not Sim.Raid.base(state).is_empty() else "Destroy a nest in the Iron Hills. One of them hides the key"


## "" = this player may go to the town now
static func can_enter(state: Dictionary, pid: int) -> String:
	if not open(state):
		return how(state)
	if inside(state, pid) or SimRift.inside(state, pid):
		return "You are already on the other side"
	if int(state.get("boss", 0)) != 0:
		return "Not while a boss is awake"
	if SimSiege.on(state):
		return "Not during a siege"
	var f: Variant = state.get("fighters", {}).get(pid)
	if not f is Dictionary or not f.has("x"):
		return "You aren't here"
	if f.get("down", false):
		return "Not lying down"
	return Sim.Warp.fighting(state, pid)      # the same rule as the warp pad: no way out of a fight


# ---------------------------------------------------------------- a player's own page

static func book(p: Dictionary) -> Dictionary:
	var b: Variant = p.get("town")
	return b if b is Dictionary else {"on": {}, "done": [], "has": [], "first": true}


## Changes always make a new dictionary, so whoever compares with the old one sees it
static func _edit(p: Dictionary) -> Dictionary:
	p["town"] = book(p).duplicate(true)
	return p.town


## Quests somebody offers this player now
static func offers(p: Dictionary, who: String) -> Array:
	var b := book(p)
	return Town.QUESTS.keys().filter(func(id: String) -> bool:
		var q: Dictionary = Town.QUESTS[id]
		return q.from == who and not b.on.has(id) and not id in b.done and q.get("after", []).all(func(x: String) -> bool: return x in b.done))


## Quests this player carries that end with this person
static func due(p: Dictionary, who: String) -> Array:
	return book(p).on.keys().filter(func(id: String) -> bool: return Town.QUESTS.has(id) and Town.QUESTS[id].to == who)


## "" = this dose can be had, money aside
static func can_dose(state: Dictionary, pid: int, id: String) -> String:
	if not Town.DOSES.has(id):
		return "Nobody makes that"
	if book(state.players[pid]).get("dose", "") == id and left(state, pid) > Town.DOSE_TIME * 0.5:
		return "You had one just now"
	return _takes(state, pid, Town.DOSES[id].goods)


static func _takes(state: Dictionary, pid: int, goods: Dictionary) -> String:
	var stock: Dictionary = state.companies[Sim.firm(state, pid)].stock
	for g: String in goods:
		if int(stock.get(g, 0)) < int(goods[g]):
			return "It takes %d %s" % [goods[g], String(Defs.GOODS[g].title).to_lower()]
	return ""


## "" = this meal can be served, money aside
static func can_meal(state: Dictionary, pid: int, id: String) -> String:
	if not Town.MEALS.has(id):
		return "That isn't on the menu"
	var cid := Sim.firm(state, pid)
	if state.companies[cid].get("meal", {}).get("id", "") == id and full(state, cid) > Town.MEAL_TIME * 0.5:
		return "Everybody just had that"
	return _takes(state, pid, Town.MEALS[id].goods)


## Seconds until the company's meal wears off
static func full(state: Dictionary, cid: int) -> float:
	var m: Dictionary = state.companies.get(cid, {}).get("meal", {})
	return maxf(0.0, float(m.get("till", 0.0)) - float(state.get("t", 0.0))) if not m.is_empty() else 0.0


## Seconds until this player's dose wears off
static func left(state: Dictionary, pid: int) -> float:
	var b := book(state.players.get(pid, {}))
	return maxf(0.0, float(b.get("till", 0.0)) - float(state.get("t", 0.0))) if b.get("dose", "") != "" else 0.0


static func offer(state: Dictionary, id: int) -> Dictionary:
	for o: Dictionary in state.get("town", {}).get("goods", []):
		if int(o.id) == id:
			return o
	return {}


static func pawn_price(it: Dictionary) -> int:
	return roundi(Gear.item_value(it) * PAWN / 10.0) * 10


## What a command would cost, for the host's say in big purchases (SimCrew)
static func cost_of(state: Dictionary, args: Dictionary) -> int:
	match Sim.word(args, "do"):
		"buy": return int(offer(state, Sim.num(args, "id")).get("price", 0))
		"meal": return int(Town.MEALS.get(Sim.word(args, "id"), {}).get("cost", 0))
		"dose": return int(Town.DOSES.get(Sim.word(args, "id"), {}).get("cost", 0))
	return 0


# ---------------------------------------------------------------- commands

static func command(sim: Sim, pid: int, args: Dictionary) -> String:
	var s := sim.state
	var what := Sim.word(args, "do")
	if sim.hid.get("practice", false):
		return "Not in a practice fight"
	if what == "enter":
		return _enter(sim, pid)
	if not inside(s, pid):
		return "You aren't in the town"
	var p: Dictionary = s.players[pid]
	var cid := Sim.firm(s, pid)
	var id := Sim.word(args, "id")
	match what:
		"leave":
			if not at(s, pid, "gate", SLACK):
				return "Walk to the gate first"
			_warp(sim, pid, SimRift.gate() + Vector2(0, 4.0))
			sim.emit_event({"kind": "town", "what": "leave", "pid": pid, "cid": cid, "at": Town.spot("gate")})
			return ""
		"accept":
			if not Town.QUESTS.has(id) or not id in offers(p, Town.QUESTS[id].from):
				return "Nobody asks for that"
			if not at(s, pid, Town.QUESTS[id].from, SLACK):
				return "Talk to %s first" % Town.PEOPLE[Town.QUESTS[id].from].title
			if book(p).on.size() >= Town.MOST:
				return "You carry %d quests already. Finish or drop one" % Town.MOST
			_edit(p).on[id] = Town.WAIVED if SimCatchup.waived(p, id) else 0
			sim.emit_event({"kind": "quest", "what": "accept", "id": id, "pid": pid, "cid": cid})
			return ""
		"drop":
			if not book(p).on.has(id):
				return "You don't carry that"
			_edit(p).on.erase(id)
			return ""
		"deliver":
			return _deliver(sim, pid, id)
		"buy":
			return _buy(sim, pid, Sim.num(args, "id"))
		"dose":
			if not at(s, pid, "doctor", SLACK):
				return "Talk to %s first" % Town.PEOPLE.doctor.title
			var no := can_dose(s, pid, id)
			if no == "":
				no = Checks.afford(s, cid, Town.DOSES[id].cost)
			if no != "":
				return no
			sim.pay(cid, -Town.DOSES[id].cost, Town.DOSES[id].title, false)
			for g: String in Town.DOSES[id].goods:
				sim.add_stock(cid, g, -int(Town.DOSES[id].goods[g]))
			_edit(p)["dose"] = id
			p.town["till"] = s.t + Town.DOSE_TIME
			sim.emit_event({"kind": "town", "what": "dose", "id": id, "pid": pid, "cid": cid, "at": sim.where(pid)})
			return ""
		"meal":
			if not at(s, pid, "chef", SLACK):
				return "Talk to %s first" % Town.PEOPLE.chef.title
			var no := can_meal(s, pid, id)
			if no == "":
				no = Checks.afford(s, cid, Town.MEALS[id].cost)
			if no != "":
				return no
			sim.pay(cid, -Town.MEALS[id].cost, Town.MEALS[id].title, false)
			for g: String in Town.MEALS[id].goods:
				sim.add_stock(cid, g, -int(Town.MEALS[id].goods[g]))
			var long := Town.MEAL_TIME + (Town.LEFTOVERS if Town.has(p, "leftovers") else 0.0)
			s.companies[cid]["meal"] = {"id": id, "till": s.t + long}
			sim.emit_event({"kind": "town", "what": "meal", "id": id, "pid": pid, "cid": cid, "time": long})
			return ""
		"pawn":
			return _pawn(sim, pid, Sim.num(args, "id"))
	return "Unknown command"


static func _warp(sim: Sim, pid: int, to: Vector2) -> void:
	SimRift._warp(sim, pid, to)


static func _enter(sim: Sim, pid: int) -> String:
	var s := sim.state
	var no := can_enter(s, pid)
	if no != "":
		return no
	if sim.where(pid).distance_to(SimRift.gate()) > REACH:
		return "Walk up to the portal first"
	var fought: Dictionary = sim.foes._fought if sim.foes != null else {}
	if s.t - float(fought.get(pid, -HURT)) < HURT:
		return "Catch your breath first. You were just fighting"
	if s.town.goods.is_empty():
		_restock(sim)
	var others := Sim.crew(s, Sim.firm(s, pid)).filter(func(o: int) -> bool: return inside(s, o)).size()
	_warp(sim, pid, Town.spot("door") + Vector2([0.0, 1.6, -1.6][others % 3], 1.4 * (others / 3)))
	var p: Dictionary = s.players[pid]
	var first: bool = book(p).first
	if first:
		_edit(p).first = false
	sim.emit_event({"kind": "town", "what": "enter", "pid": pid, "cid": Sim.firm(s, pid), "at": Town.spot("door"), "first": first})
	return ""


static func _deliver(sim: Sim, pid: int, id: String) -> String:
	var s := sim.state
	var p: Dictionary = s.players[pid]
	var cid := Sim.firm(s, pid)
	var c: Dictionary = s.companies[cid]
	if not book(p).on.has(id) or not Town.QUESTS.has(id):
		return "You don't carry that"
	var q: Dictionary = Town.QUESTS[id]
	if not at(s, pid, q.to, SLACK):
		return "Take it to %s" % Town.PEOPLE[q.to].title
	if not Town.ready(id, int(book(p).on[id]), c.stock):
		return "Not done yet: %s" % Town.progress(id, int(book(p).on[id]), c.stock)
	var f := Gear.klass_of(p)
	if (q.reward.has("weapon") or q.reward.has("spell")) and not Town.WEAPON.has(f):
		return "Pick a class first. This is made for one"
	if q.reward.has("weapon") and c.items.size() >= Defs.ITEMS_MOST:
		return "No room for another weapon. Sell or scrap one first"
	var free := int(book(p).on[id]) >= Town.WAIVED      # the company gave the goods and got the money when the friend handed it in
	for g: String in q.need.get("goods", {}):
		if not free:
			sim.add_stock(cid, g, -int(q.need.goods[g]))
	var b := _edit(p)
	b.on.erase(id)
	b.done.append(id)
	var got := {}
	if q.reward.has("ability"):
		b.has.append(q.reward.ability)
		got["ability"] = q.reward.ability
	if q.reward.has("boon"):
		Boons.give(p, "town", q.reward.boon, Boons.TOWN[q.reward.boon].tier)
		got["boon"] = q.reward.boon
	if q.reward.has("weapon"):            # one legendary item of the weapon nobody can make, for this player's class
		var it := Gear.roll_item(sim._rng, 3, Town.WEAPON[f])
		it.id = sim.new_id()
		SimItems.give(sim, cid, it)
		got["item"] = it.duplicate(true)
	if q.reward.has("spell"):
		var spell: String = Town.SPELL[f]
		if not Gear.knows(c, spell):
			c.known_spells.append(spell)
		if p.spells.has("") and not spell in p.spells:
			p.spells[p.spells.find("")] = spell
		got["spell"] = spell
	SimCatchup.quest(sim, pid, id)
	if q.reward.has("cash") and not free:
		sim.pay(cid, q.reward.cash, "Quest: " + q.title, true, Town.spot(q.to))
	sim.emit_event({"kind": "quest", "what": "done", "id": id, "pid": pid, "cid": cid, "at": Town.spot(q.to), "got": got, "text": q.done})
	return ""


# ---------------------------------------------------------------- shops

## Miss Margin's table: two weapons with traits, now and then a pack of cards, and what comes out of the Rift. Never something a workshop makes.
static func _restock(sim: Sim) -> void:
	var s := sim.state
	var out := []
	for least: int in [1, 2]:
		var it := SimItems.roll(sim, 3.0, least)
		out.append({"id": sim.new_id(), "kind": "item", "item": it, "price": roundi(Gear.item_value(it) * MARKUP / 50.0) * 50})
	for g: Array in GOODS:
		out.append({"id": sim.new_id(), "kind": "good", "good": g[0], "n": g[1], "price": g[2]})
	if Sim.together(s):
		for kind: String in Packs.ORDER:
			if int(Packs.KINDS[kind].price) > 0 and sim.rnd() < PACK_THERE:
				out.append({"id": sim.new_id(), "kind": "pack", "pack": kind, "world": Packs.WORLDS[int(sim.rnd() * Packs.WORLDS.size()) % Packs.WORLDS.size()], "price": Packs.KINDS[kind].price})
	s.town.goods = out
	s.town.next = s.t + RESTOCK


static func _buy(sim: Sim, pid: int, id: int) -> String:
	var s := sim.state
	var cid := Sim.firm(s, pid)
	if not at(s, pid, "merchant", SLACK):
		return "Talk to %s first" % Town.PEOPLE.merchant.title
	var o := offer(s, id)
	if o.is_empty():
		return "Somebody bought it already"
	if o.kind == "item" and s.companies[cid].items.size() >= Defs.ITEMS_MOST:
		return "No room for another weapon. Sell or scrap one first"
	var no := Checks.afford(s, cid, o.price)
	if no != "":
		return no
	if o.kind == "item":
		sim.pay(cid, -o.price, Gear.item_title(o.item), false)
		SimItems.give(sim, cid, o.item)
	elif o.kind == "pack":                # whoever buys it opens it
		sim.pay(cid, -o.price, Packs.KINDS[o.pack].title, false)
		SimPacks.give(sim, pid, o.pack, o.world, false, "town")
	else:
		sim.pay(cid, -o.price, Defs.GOODS[o.good].title, false)
		sim.add_stock(cid, o.good, o.n)
	s.town.goods = s.town.goods.filter(func(x: Dictionary) -> bool: return int(x.id) != id)
	sim.emit_event({"kind": "town", "what": "buy", "pid": pid, "cid": cid, "at": sim.where(pid)})
	return ""


static func _pawn(sim: Sim, pid: int, id: int) -> String:
	var s := sim.state
	var cid := Sim.firm(s, pid)
	if not at(s, pid, "pawn", SLACK):
		return "Talk to %s first" % Town.PEOPLE.pawn.title
	var it := Gear.item_of(s.companies[cid], id)
	if it.is_empty():
		return "You don't have that"
	if SimItems.holder(s, cid, id) != 0:
		return "Somebody is holding that. Put it away first"
	s.companies[cid].items.erase(it)
	sim.pay(cid, pawn_price(it), "Pawned a weapon", true, sim.where(pid))
	return ""


# ---------------------------------------------------------------- what happens in the game

## Twice a second
static func step(sim: Sim) -> void:
	var s := sim.state
	var t: Dictionary = s.town
	if not t.open and (Sim.Raid.ours(s) and not Sim.Spoils.owes(s, "town") if Sim.together(s) else s.companies.values().any(func(c: Dictionary) -> bool: return not c.ai and int(c.get("chapter", 1)) >= 2)):
		unlock(sim)
	for cid: int in s.companies:
		if not s.companies[cid].get("meal", {}).is_empty() and full(s, cid) <= 0.0:
			s.companies[cid]["meal"] = {}
			sim.emit_event({"kind": "town", "what": "hungry", "cid": cid})
	for pid: int in s.players:
		var p: Dictionary = s.players[pid]
		if book(p).get("dose", "") != "" and (left(s, pid) <= 0.0 or s.fighters.get(pid, {}).get("down", false)):
			_edit(p)["dose"] = ""
			sim.emit_event({"kind": "town", "what": "sober", "pid": pid, "cid": Sim.firm(s, pid)})
	if t.open and not t.goods.is_empty() and s.t >= float(t.next):
		_restock(sim)


static func unlock(sim: Sim) -> void:
	var t: Dictionary = sim.state.town
	if t.open:
		return
	t.open = true
	sim.emit_event({"kind": "town", "what": "open", "at": SimRift.gate(), "text": "The portal leads to a town now"})
	sim.news("The portal has found a second address: %s" % Town.TITLE)


static func saw(sim: Sim, e: Dictionary) -> void:
	var s := sim.state
	if sim.hid.get("practice", false) or not s.has("town"):
		return
	match String(e.get("kind", "")):
		"nest":
			if e.what == "dead":
				if Sim.together(s) and Sim.Raid.base(s).is_empty():
					unlock(sim)
				_count(sim, _helped(sim, e.get("by", {})), "nest", "")
		"foe_dead":
			if int(e.get("cid", 0)) == 0:
				var dealt: Dictionary = e.get("dealt", {})
				_count(sim, _helped(sim, dealt), "kill", String(e.get("foe", "")))
				for pid: int in dealt:
					if pid > 0 and s.players.has(pid) and Town.has(s.players[pid], "tips"):
						sim.emit_event({"kind": "move", "what": "tips", "for": pid, "hp": Town.TIPS_HP, "mana": Town.TIPS_MANA, "at": e.at})
		"rift":
			if e.what == "clear":
				_count(sim, s.rift.party.duplicate(), "rift", "", int(s.rift.depth))


## Everybody at the table whose company had a hand in it: friends share what they do together
static func _helped(sim: Sim, dealt: Dictionary) -> Array:
	var out := []
	for cid: int in Sim.by_firm(sim.state, dealt):
		out.append_array(Sim.crew(sim.state, cid))
	return out


static func parried(sim: Sim, pid: int) -> void:
	if sim.state.has("town") and not sim.hid.get("practice", false):
		_count(sim, [pid], "parry", "")


static func _count(sim: Sim, pids: Array, kind: String, foe: String, depth := 0) -> void:
	for pid: int in pids:
		var p: Dictionary = sim.state.players.get(pid, {})
		var on: Dictionary = book(p).on
		for id: String in on.keys():
			if not Town.QUESTS.has(id):
				continue
			var need: Dictionary = Town.QUESTS[id].need
			if need.kind != kind or need.get("foe", foe) != foe or kind == "rift" and depth < int(need.n) or Town.ready(id, int(on[id]), {}):
				continue
			var n := int(on[id]) + 1
			_edit(p).on[id] = n
			on = p.town.on
			sim.emit_event({"kind": "quest", "what": "ready" if Town.ready(id, n, {}) else "step", "id": id, "n": n, "pid": pid, "cid": Sim.firm(sim.state, pid)})
