class_name SimPacks
extends RefCounted
## Packs: where they come from, who gets them and what is in them. Tables: data/packs.gd (packs) and data/deck.gd (cards). Shared games only.
## players[pid].packs [{"id","kind","world","bound": true or missing}], .had_packs = how many were handed to them by turn.
## Command pack{"id"}. Events {"kind":"pack","what":"got"|"open","pid","cid","id","pack": kind,"world","from"}; "open" has "cards" (three, as in the bag) too.
## What is in a pack is theirs at once, so nothing is lost when somebody closes the screen or leaves in the middle.

const TELL := 5.0                      # seconds until the news may say what was in it: whoever ripped it sees it first
const ELITE := 0.4                     # the chance that an elite holds a pack
const CRATE := 0.5                     # and a crate


## Gives a sealed pack to one player. where: a world with cards of its own ("" = where they stand). bound: its cards can't be traded.
## Returns its number, or 0 when there is nobody to give it to (not a shared game, a practice fight, no such player). A player who left can be given one.
static func give(sim: Sim, pid: int, kind: String, where := "", bound := false, from := "") -> int:
	if not Sim.together(sim.state) or sim.hid.get("practice", false) or not sim.state.players.has(pid) or not Packs.KINDS.has(kind):
		return 0
	if not where in Packs.WORLDS:
		where = Packs.world_at(sim.where(pid))
	var p: Dictionary = sim.state.players[pid]
	var pack := {"id": sim.new_id(), "kind": kind, "world": where}
	if bound:
		pack["bound"] = true
	var list: Array = p.get("packs", []).duplicate()
	list.append(pack)
	p["packs"] = list
	sim.emit_event({"kind": "pack", "what": "got", "id": pack.id, "pack": kind, "world": where, "pid": pid, "cid": Sim.firm(sim.state, pid), "from": from})
	return pack.id


## A find for one: whoever was handed the fewest so far gets it
static func find(sim: Sim, cid: int, kind: String, at: Vector2, from := "") -> int:
	var pid := turn(sim.state, cid)
	if pid == 0 or give(sim, pid, kind, Packs.world_at(at), false, from) == 0:
		return 0
	sim.state.players[pid]["had_packs"] = int(sim.state.players[pid].get("had_packs", 0)) + 1
	return pid


## A find for everybody at the table
static func all(sim: Sim, cid: int, kind: String, at: Vector2, from := "") -> void:
	for pid: int in Sim.crew(sim.state, cid):
		give(sim, pid, kind, Packs.world_at(at), false, from)
	SimCatchup.missed(sim, cid, kind, Packs.world_at(at))      # and one is kept for friends who are away


static func turn(state: Dictionary, cid: int) -> int:
	var best := 0
	for pid: int in Sim.crew(state, cid):
		if best == 0 or int(state.players[pid].get("had_packs", 0)) < int(state.players[best].get("had_packs", 0)):
			best = pid
	return best


## From Sim.emit_event: what the land and the bosses leave behind
static func saw(sim: Sim, e: Dictionary) -> void:
	if sim.hid.get("practice", false):
		return
	match String(e.get("kind", "")):
		"foe_dead":
			var f: Dictionary = sim.state.foes.get(e.get("fid", 0), {})
			if int(e.get("cid", 0)) == 0 and int(f.get("elite", 0)) > 0 and e.get("at") is Vector2 and sim.rnd() < ELITE:
				var dealt := Sim.by_firm(sim.state, e.get("dealt", {}))
				if not dealt.is_empty():
					find(sim, dealt.keys()[0], "basic", e.at, "elite")
		"nest":
			if e.get("what", "") == "dead":
				all(sim, int(e.cid), "basic", e.at, "nest")
				SimDeck.reach(sim, int(e.cid), 1)
		"cache":
			if e.get("what", "") == "open" and sim.rnd() < CRATE:
				find(sim, int(e.cid), "basic", e.at, "crate")
		"base":
			if e.get("what", "") == "rest" and e.get("part", "") == "pack":
				all(sim, int(e.cid), "rare", e.at, "depot")
				SimDeck.reach(sim, int(e.cid), 2)


## "" = this player can open one here and now. Works on a guest's state
static func can_open(state: Dictionary, pid: int) -> String:
	if not Sim.together(state) or not state.get("players", {}).has(pid):
		return "Not in this mode"
	if Packs.of(state.players[pid]).is_empty():
		return "You have no pack"
	return SimDeck.calm(state, pid)


static func command(sim: Sim, pid: int, args: Dictionary) -> String:
	if sim.hid.get("practice", false):
		return "Not in a practice fight"
	var s := sim.state
	var no := can_open(s, pid)
	if no != "":
		return no
	var p: Dictionary = s.players[pid]
	var id := Sim.num(args, "id")
	var mine := Packs.of(p).filter(func(x: Dictionary) -> bool: return int(x.id) == id)
	if mine.is_empty():
		return "You don't have that pack"
	var pack: Dictionary = mine[0]
	p["packs"] = p.packs.filter(func(x: Dictionary) -> bool: return int(x.id) != id)
	var cards := []
	for what: String in roll(sim, p, pack.kind, pack.get("world", "farm")):
		cards.append(SimDeck.add(sim, pid, what, 1, pack.get("bound", false)))
	var cid := Sim.firm(s, pid)
	sim.emit_event({"kind": "pack", "what": "open", "id": id, "pack": pack.kind, "world": pack.get("world", "farm"), "pid": pid, "cid": cid, "at": sim.where(pid), "cards": cards.duplicate(true)})
	for c: Dictionary in cards:
		if Deck.tier(c.id) >= 3:
			sim.hid.get_or_add("pack_news", []).append({"t": s.t + TELL, "text": "%s ripped a Legendary card out of a pack: %s" % [sim.who(pid), Deck.title(c.id)]})
	return ""


## The three cards for this player, by id. The host's dice, nobody else's
static func roll(sim: Sim, p: Dictionary, kind: String, where: String) -> Array:
	var out := []
	for i in Packs.CARDS:
		var pool := Deck.pool(where, Packs.tier(kind, i == Packs.CARDS - 1, sim.rnd())).filter(func(id: String) -> bool: return not id in out)
		if sim.rnd() < Packs.KNOWN:      # one they have and can still raise
			var known := pool.filter(func(id: String) -> bool: return SimDeck.can_grow(p, id))
			if not known.is_empty():
				pool = known
		out.append(pool[mini(int(sim.rnd() * pool.size()), pool.size() - 1)])
	return out


## Twice a second
static func step(sim: Sim) -> void:
	var list: Array = sim.hid.get("pack_news", [])
	while not list.is_empty() and sim.state.t >= float(list[0].t):
		sim.news(list.pop_front().text)
	SimDeck.step(sim)
