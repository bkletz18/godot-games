class_name SimCatchup
extends RefCounted
## A friend who missed time, or who joins late, is brought level with the others as they sit down. Nobody grinds alone for what the team did without them.
## Shared games only. It closes the gap and never pays for staying away: everything here stops at what the others at the table have, or below it.
##   Skill points: one for every company level, on every seat, whether somebody sits in it or not (SimGrowth.add_xp, Sim.add_player). Nothing to do here but say so.
##   Mystery boxes (sim/box.gd): one pick for each boss's box missed, out of CHOICES things, a tier below what a draw from it would give.
##   The Rift's own boxes don't count: whoever was away can still go down and earn them.
##   Class items: lent, up to what the player with the fewest carries. A lent item goes back to nobody, and a real one takes its place.
##   Special moves: those that everybody else at the table owns.
##   Town quests: one that a friend finished meanwhile can be handed in without doing it again (waived).
##
## companies[cid].boxes = [{"boss","tier"}]: every box this company opened, for friends who come later.
## players[pid].catch = {"away": state.t when they left, "was": {level, bosses, builds, plots} at that time,
##   "owed": [{"boss","tier","ids": [what to pick from, once rolled]}], "quests": [waived], "page": {} or what the page shows (ui/p_catchup.gd)}
## players[pid].lent = [kit ids]: which of the items in .kit are lent

const LONG := 300.0                    # seconds of play missed before items are lent: dropping out for a moment gives nothing
const CHOICES := 2
const TOP := 3                         # no pick is above Epic, whatever the box would have given


static func of(p: Dictionary) -> Dictionary:
	var c: Variant = p.get("catch")
	return c if c is Dictionary else {}


static func owed(p: Dictionary) -> Array:
	return of(p).get("owed", [])


static func waived(p: Dictionary, quest_: String) -> bool:
	return quest_ in of(p).get("quests", [])


static func _book(p: Dictionary) -> Dictionary:
	if not p.get("catch") is Dictionary:
		p["catch"] = {}
	p.catch.merge({"owed": [], "quests": [], "page": {}})
	return p.catch


static func _off(sim: Sim) -> bool:
	return not Sim.together(sim.state) or sim.hid.get("practice", false)


## Seats of this company with nobody in them
static func _empty(sim: Sim, cid: int) -> Array:
	return sim.state.players.keys().filter(func(pid: int) -> bool: return int(sim.state.players[pid].cid) == cid and not sim.state.players[pid].get("on", true))


# ---------------------------------------------------------------- what happens while somebody is away

static func _now(sim: Sim, cid: int) -> Dictionary:
	var s := sim.state
	var c: Dictionary = s.companies[cid]
	return {"level": int(c.level), "bosses": int(c.bosses), "plots": s.claims.values().count(cid),
		"builds": s.builds.values().filter(func(b: Dictionary) -> bool: return int(b.cid) == cid and b.kind != "fence").size()}


## Somebody left (Sim.drop_player), or a game was loaded and their chair is empty
static func left(sim: Sim, pid: int) -> void:
	if _off(sim) or not sim.state.players.has(pid):
		return
	var b := _book(sim.state.players[pid])
	if not b.has("away"):
		b["away"] = float(sim.state.t)
		b["was"] = _now(sim, int(sim.state.players[pid].cid))


static func loaded(sim: Sim) -> void:
	for cid: int in sim.state.companies:
		for pid: int in _empty(sim, cid):
			left(sim, pid)


## A boss left a box for the company (Box.saw). tier: 0..5, or -1 to draw it by that boss's odds, for each player their own
static func box(sim: Sim, cid: int, boss: String, tier := -1) -> void:
	if _off(sim):
		return
	var c: Dictionary = sim.state.companies[cid]
	if not c.has("boxes"):
		c["boxes"] = []
	c.boxes.append({"boss": boss, "tier": tier})
	for pid: int in _empty(sim, cid):
		owe(sim, pid, boss, tier)


static func owe(sim: Sim, pid: int, boss: String, tier := -1) -> void:
	if not _off(sim):
		if tier < 0:
			tier = _drawn(Sim.Box.ODDS.get(boss, Sim.Box.ODDS.warden), sim.rnd(0.0, 100.0))
		_book(sim.state.players[pid]).owed.append({"boss": boss, "tier": tier, "ids": []})


static func _drawn(odds: Array, r: float) -> int:
	for t in odds.size():
		r -= float(odds[t])
		if r < 0.0:
			return t
	return 0


## This player finished a town quest. It is off their own list, and on that of whoever is away
static func quest(sim: Sim, pid: int, id: String) -> void:
	if _off(sim):
		return
	of(sim.state.players[pid]).get("quests", []).erase(id)
	for other: int in _empty(sim, Sim.firm(sim.state, pid)):
		_waive(sim.state.players[other], id)


static func _waive(p: Dictionary, id: String) -> void:
	var done: Variant = p.get("town", {}).get("done", [])
	if not id in done and not waived(p, id):
		_book(p).quests.append(id)
		if SimTown.book(p).on.has(id):    # they had taken it on already
			SimTown._edit(p).on[id] = Town.WAIVED


# ---------------------------------------------------------------- sitting down

## Sim.add_player calls this at the end. fresh: a seat that did not exist before
static func seat(sim: Sim, pid: int, fresh: bool) -> void:
	if _off(sim):
		return
	var s := sim.state
	var p: Dictionary = s.players[pid]
	var cid := int(p.cid)
	var c: Dictionary = s.companies[cid]
	var others := Sim.crew(s, cid).filter(func(o: int) -> bool: return o != pid)
	if fresh and others.is_empty():       # the founder
		return
	var b := _book(p)
	if fresh:
		for x: Dictionary in c.get("boxes", []):
			owe(sim, pid, x.boss, x.tier)
		for o: int in s.players:
			if int(s.players[o].cid) == cid and o != pid:
				for id: String in s.players[o].get("town", {}).get("done", []):
					_waive(p, id)
	var was: Dictionary = b.get("was", {"level": 1, "bosses": 0, "builds": 0, "plots": 0} if fresh else _now(sim, cid))
	var gone: float = float(s.t) - (0.0 if fresh else float(b.get("away", s.t)))
	b.erase("away")
	b.erase("was")
	var lent := []
	var moves := []
	if gone >= LONG:
		lent = _lend(p, _least(s, others))
		moves = _teach(p, others.map(func(o: int) -> Dictionary: return s.players[o]))
	_roll(sim, p)
	var now := _now(sim, cid)
	if gone >= LONG or not b.owed.is_empty():      # back within a moment and nothing missed: no page
		b.page = {"fresh": fresh, "gone": gone, "was": was, "now": now, "lent": lent, "moves": moves}


## The fewest items of their own class that anybody else at the table carries. 0 with nobody there
static func _least(s: Dictionary, others: Array) -> int:
	var n := -1
	for o: int in others:
		var st := Gear.standing(s.players[o])
		if st.id != "":
			n = int(st.n) if n < 0 else mini(n, int(st.n))
	return maxi(n, 0)


## Fills the kit with lent items of the player's class until they carry n of them. Only free slots: nothing of theirs is moved
static func _lend(p: Dictionary, n: int) -> Array:
	var out := []
	while int(Gear.standing(p).n) < n and p.kit.size() < SimSiege.KIT_SLOTS:
		var id := Gear.next_item(p)
		if id == "":
			break
		p.kit.append(id)
		out.append(id)
	if not out.is_empty():
		p["lent"] = p.get("lent", []) + out
	return out


static func _teach(p: Dictionary, others: Array) -> Array:
	var out := []
	for move: String in SimHunt.Specials.LEADERS:
		if not SimHunt.Specials.owns(p, move) and not others.is_empty() and others.all(func(o: Dictionary) -> bool: return SimHunt.Specials.owns(o, move)):
			if not p.get("moves") is Array:
				SimHunt.Specials.settle(p)
			p.moves.append(move)
			out.append(move)
	return out


# ---------------------------------------------------------------- lent items (SimSiege.kit_take, kit_drop, klass_change)

static func lent(p: Dictionary) -> Array:
	return p.get("lent", [])


## An item leaves the kit. True when it was a lent one, which nobody gets
static func gave_back(p: Dictionary, id: String) -> bool:
	if not id in lent(p):
		return false
	p.lent.erase(id)
	return true


## A real item is about to come in: the lent one like it, or else any lent one when the kit is full, makes room
static func make_room(p: Dictionary, id: String) -> void:
	if lent(p).is_empty():
		return
	var out := id if id in p.lent else (String(p.lent[-1]) if p.kit.size() >= SimSiege.KIT_SLOTS and p.kit.count(id) < SimSiege.KIT_SAME else "")
	if out != "":
		p.lent.erase(out)
		p.kit.erase(out)


## Before another class: takes the lent items out, so they never reach the storage. Returns how many of the class the player carried
static func unlend(p: Dictionary) -> int:
	var had := int(Gear.standing(p).n) if not lent(p).is_empty() else 0
	for id: String in lent(p):
		p.kit.erase(id)
	p.erase("lent")
	return had


# ---------------------------------------------------------------- the missed boxes

## Fills in the choices of the first missed box. One at a time, so the next one knows what was taken.
## Rolled by the host and saved: loading again changes nothing.
static func _roll(sim: Sim, p: Dictionary) -> void:
	var list: Array = _book(p).owed
	while not list.is_empty() and list[0].ids.is_empty():
		list[0].ids = _choices(sim, p, clampi(int(list[0].tier) - 1, 0, TOP))
		if list[0].ids.is_empty():        # they have all there is
			list.pop_front()


static func _choices(sim: Sim, p: Dictionary, tier: int) -> Array:
	var look := {"cid": int(p.cid), "items": sim.state.companies[int(p.cid)].get("items", [])}
	look.merge(p)
	var out := []
	for t: int in range(tier, -1, -1):    # that tier, and the ones below when it runs out
		var from: Array = Sim.Box.left_in(look, t)
		while not from.is_empty() and out.size() < CHOICES:
			out.append(from.pop_at(int(sim.rnd(0, from.size())) % from.size()))
	return out


# ---------------------------------------------------------------- commands: catchup {do: "pick", id} and {do: "seen"}

static func command(sim: Sim, pid: int, args: Dictionary) -> String:
	if _off(sim):
		return "Not in this mode"
	var p: Dictionary = sim.state.players[pid]
	match Sim.word(args, "do"):
		"seen":
			if not of(p).is_empty():
				p.catch.page = {}
			return ""
		"pick":
			var id := Sim.word(args, "id")
			var list := owed(p)
			if list.is_empty() or not id in list[0].ids:
				return "That is not one of your choices"
			list.pop_front()
			Boons.give(p, "box", id, int(Boons.BOX[id].tier))
			_roll(sim, p)
			sim.emit_event({"kind": "catchup", "what": "pick", "pid": pid, "cid": int(p.cid), "id": id, "text": "%s is yours" % Boons.BOX[id].title})
			return ""
	return "Unknown command"
