class_name SimDeck
extends RefCounted
## What a player does with their cards (data/deck.gd): puts them on a move, takes them off, raises, lets go of and trades them.
## Command deck{"do"}:
##   put{c, slot}  off{c}  merge{c}: another copy of the same card raises it  scrap{c}: for essence
##   ask{to, give: [c], want: [c]}  yes{from}  no{from}: trading. One open question a player: players[pid].deck.ask = {"to","give","want","until"}
## Cards change places at headquarters, the siege camp and in the town, never in a fight.
## companies[cid].deck_step = which row of Deck.STEPS they have reached. It never goes back.
## Events {"kind":"deck","what":"put"|"off"|"merge"|"scrap"|"step"|"ask"|"traded"|"refused","pid","cid","id": the card, ...}

const FAR := "Cards change places at headquarters, at the siege camp and in the town"
const ASK_TIME := 120.0
const ASK_MOST := 5
const BAG_MOST := 200


static func book(p: Dictionary) -> Dictionary:
	if not p.get("deck") is Dictionary:
		p["deck"] = {"bag": [], "on": {}, "seen": {}}
	return p.deck


## A new card in the bag. Returns it
static func add(sim: Sim, pid: int, id: String, lv := 1, bound := false) -> Dictionary:
	var d := book(sim.state.players[pid])
	var card := {"c": sim.new_id(), "id": id, "lv": clampi(lv, 1, Deck.LEVELS)}
	if bound:
		card["bound"] = true
	d.bag.append(card)
	if not d.seen.has(id):
		card["new"] = true
	d.seen[id] = true
	return card


## Every card of a player, on a move or not
static func every(p: Dictionary) -> Array:
	var out := Deck.bag(p).duplicate()
	for slot: String in Deck.SLOTS:
		out.append_array(Deck.stack(p, slot))
	return out


## Would one more copy still raise something of theirs?
static func can_grow(p: Dictionary, id: String) -> bool:
	var sum := 0
	for x: Dictionary in every(p):
		sum += int(x.lv) if x.id == id else 0
	return sum > 0 and sum < Deck.LEVELS


## "" = no fight here. Works on a guest's state
static func calm(state: Dictionary, pid: int) -> String:
	var f: Variant = state.get("fighters", {}).get(pid)
	if not f is Dictionary or not f.has("x"):
		return "You aren't here"
	if f.get("down", false):
		return "Not lying down"
	if Sim.Warp.foe_near(state, Vector2(f.x, f.y), Sim.firm(state, pid)):
		return "Not with enemies this close"
	if Sim.Warp.fighting(state, pid) != "":
		return "Catch your breath first. You were just fighting"
	return ""


## "" = this player can change their cards where they stand. Works on a guest's state
static func can_change(state: Dictionary, pid: int) -> String:
	if not Sim.together(state) or not state.get("players", {}).has(pid):
		return "Not in this mode"
	var no := calm(state, pid)
	if no != "":
		return no
	var at := Vector2(state.fighters[pid].x, state.fighters[pid].y)
	if World.in_town(at):
		return ""
	var cid := Sim.firm(state, pid)
	for b: Dictionary in state.get("builds", {}).values():
		if (b.kind == "hq" or b.kind == "camp") and int(b.cid) == cid and at.distance_to(Sim.build_pos(b)) <= SimSiege.KIT_REACH:
			return ""
	return FAR


static func command(sim: Sim, pid: int, args: Dictionary) -> String:
	var s := sim.state
	if sim.hid.get("practice", false):
		return "Not in a practice fight"
	var no := can_change(s, pid)
	if no != "":
		return no
	var p: Dictionary = s.players[pid]
	var d := book(p)
	var c := Sim.num(args, "c")
	match Sim.word(args, "do"):
		"put":
			return _put(sim, pid, d, c, Sim.word(args, "slot"))
		"off":
			return _off(sim, pid, d, c)
		"merge":
			return _merge(sim, pid, p, d, c)
		"scrap":
			var x := Deck.find(d.bag, c)
			if x.is_empty():
				return "Take it off your build first"
			_drop_ask(d)
			d.bag.erase(x)
			var n := int(Deck.WORTH[Deck.tier(x.id)]) * int(x.lv)
			sim.add_stock(Sim.firm(s, pid), "essence", n)
			_tell(sim, "scrap", pid, x.id, {"n": n})
			return ""
		"ask":
			return _ask(sim, pid, d, args)
		"yes":
			return _yes(sim, pid, Sim.num(args, "from"))
		"no":
			var from := Sim.num(args, "from")
			if from == pid:
				_drop_ask(d)
				return ""
			var ask: Dictionary = asks(s, from)
			if ask.is_empty() or int(ask.to) != pid:
				return "That offer is gone"
			_drop_ask(book(s.players[from]))
			_tell(sim, "refused", from, "", {"by": pid})
			return ""
	return "Nothing happened"


static func _tell(sim: Sim, what: String, pid: int, id: String, more := {}) -> void:
	var e := {"kind": "deck", "what": what, "pid": pid, "cid": Sim.firm(sim.state, pid), "id": id}
	e.merge(more)
	sim.emit_event(e)


static func _put(sim: Sim, pid: int, d: Dictionary, c: int, slot: String) -> String:
	var x := Deck.find(d.bag, c)
	if x.is_empty():
		return "That card isn't in your hand"
	var on: Array = d.on.get(slot, [])
	var company: Dictionary = sim.state.companies[Sim.firm(sim.state, pid)]
	var no := Deck.why_not(company, on, slot, x.id)
	if no != "":
		return no
	_drop_ask(d)
	d.bag.erase(x)
	x.erase("new")
	d.on[slot] = on + [x]
	_tell(sim, "put", pid, x.id, {"slot": slot})
	return ""


## Takes a card off. What can't stand without it comes along: everything when the first effect goes, the second effect when Merger goes
static func _off(sim: Sim, pid: int, d: Dictionary, c: int) -> String:
	for slot: String in d.on:
		var on: Array = d.on[slot]
		var x := Deck.find(on, c)
		if x.is_empty():
			continue
		_drop_ask(d)
		var company: Dictionary = sim.state.companies[Sim.firm(sim.state, pid)]
		var left := []
		var loose := [x]
		for o: Dictionary in on:
			if o == x:
				continue
			if Deck.why_not(company, left, slot, o.id) == "":
				left.append(o)
			else:
				loose.append(o)
		d.on[slot] = left
		d.bag.append_array(loose)
		_tell(sim, "off", pid, x.id, {"slot": slot})
		return ""
	return "That card isn't on a move"


static func _merge(sim: Sim, pid: int, p: Dictionary, d: Dictionary, c: int) -> String:
	var x := Deck.find(every(p), c)
	if x.is_empty():
		return "You don't have that card"
	if int(x.lv) >= Deck.LEVELS:
		return "%s is at its highest level" % Deck.title(x.id)
	var other := {}
	for o: Dictionary in d.bag:
		if o.id == x.id and int(o.c) != c and (other.is_empty() or int(o.lv) < int(other.lv)):
			other = o
	if other.is_empty():
		return "You need another %s in your hand" % Deck.title(x.id)
	_drop_ask(d)
	d.bag.erase(other)
	x.lv = mini(Deck.LEVELS, int(x.lv) + int(other.lv))
	x.erase("new")
	if other.get("bound", false):
		x["bound"] = true
	_tell(sim, "merge", pid, x.id, {"lv": x.lv})
	return ""


# ---- trading ----

## {} or the open question of this player
static func asks(state: Dictionary, pid: int) -> Dictionary:
	var a: Variant = Deck.of(state.get("players", {}).get(pid, {})).get("ask")
	return a if a is Dictionary and float(a.until) > float(state.t) else {}


## Who waits for an answer from this player: [pid, ...]
static func asked(state: Dictionary, pid: int) -> Array:
	return state.get("players", {}).keys().filter(func(o: int) -> bool: return int(asks(state, o).get("to", 0)) == pid)


## The cards a list of numbers means, [] when one of them is not free to go
static func _free(p: Dictionary, list: Variant) -> Array:
	var out := []
	if not list is Array or list.size() > ASK_MOST:
		return []
	for c: Variant in list:
		var x := Deck.find(Deck.bag(p), int(c)) if c is int or c is float else {}
		if x.is_empty() or x.get("bound", false) or x in out:
			return []
		out.append(x)
	return out


static func _drop_ask(d: Dictionary) -> void:
	d.erase("ask")


static func _ask(sim: Sim, pid: int, d: Dictionary, args: Dictionary) -> String:
	var s := sim.state
	var to := Sim.num(args, "to")
	if to == pid or not to in Sim.crew(s, Sim.firm(s, pid)):
		return "Pick a team mate"
	var give := _free(s.players[pid], args.get("give"))
	var want := _free(s.players[to], args.get("want"))
	if give.is_empty() and want.is_empty() or give.size() != Array(args.get("give", [])).size() or want.size() != Array(args.get("want", [])).size():
		return "One of these cards can't be traded"
	d["ask"] = {"to": to, "give": give.map(func(x: Dictionary) -> int: return x.c), "want": want.map(func(x: Dictionary) -> int: return x.c), "until": s.t + ASK_TIME}
	_tell(sim, "ask", to, "", {"by": pid})
	return ""


static func _yes(sim: Sim, pid: int, from: int) -> String:
	var s := sim.state
	var ask := asks(s, from)
	if ask.is_empty() or int(ask.to) != pid:
		return "That offer is gone"
	if can_change(s, from) != "":
		return "%s has to be at headquarters, the siege camp or in the town too" % sim.who(from)
	var a := book(s.players[from])
	var b := book(s.players[pid])
	var give := _free(s.players[from], ask.give)
	var want := _free(s.players[pid], ask.want)
	if give.size() != ask.give.size() or want.size() != ask.want.size():
		_drop_ask(a)
		return "One of these cards is gone"
	_drop_ask(a)
	_drop_ask(b)
	for side: Array in [[give, a, b], [want, b, a]]:
		for x: Dictionary in side[0]:
			side[1].bag.erase(x)
			side[2].bag.append(x)
			x.erase("new")
			side[2].seen[x.id] = true
	for who: int in [from, pid]:
		_tell(sim, "traded", who, "", {"by": pid if who == from else from, "n": give.size() + want.size()})
	return ""


# ---- what opens over the game ----

## The company got this far: more moves, higher stacks
static func reach(sim: Sim, cid: int, step: int) -> void:
	var c: Dictionary = sim.state.companies.get(cid, {})
	if c.is_empty() or int(c.get("deck_step", 0)) >= step or not Sim.together(sim.state):
		return
	c["deck_step"] = step
	for pid: int in Sim.crew(sim.state, cid):
		_tell(sim, "step", pid, "", {"step": step})


## Twice a second: the siege camp, and the first pack of whoever has none yet. It waits until the start guide is over, so it comes with the free factory
static func step(sim: Sim) -> void:
	var s := sim.state
	if not Sim.together(s) or sim.hid.get("practice", false) or s.has("school"):
		return
	if s.get("bases", {}).get("depot", {}).get("held", "") == "ours" and not Sim.Spoils.owes(s, "pack"):      # a save from before the cards
		reach(sim, SimSiege._cid(sim), 2)
	for pid: int in s.players:
		var p: Dictionary = s.players[pid]
		if not p.has("first_pack"):       # settled on the first look, so a pack found during the guide does not count as this one
			p["first_pack"] = p.has("deck")
		if s.get("guide_done", false) and p.get("on", true) and not p.first_pack and s.fighters.has(pid):
			p["first_pack"] = true
			book(p)
			SimPacks.give(sim, pid, "basic", "", false, "first")
	for b: Dictionary in s.builds.values():
		if b.kind == "camp" and int(s.companies.get(int(b.cid), {}).get("deck_step", 0)) < 3:
			var cid := int(b.cid)
			reach(sim, cid, 3)
			SimPacks.all(sim, cid, "rare", Sim.build_pos(b), "camp")
