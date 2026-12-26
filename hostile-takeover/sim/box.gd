extends RefCounted
## The severance package: a strongbox a beaten boss leaves behind. Everybody at the table opens it once and takes a sealed pack of cards out of it
## (sim/packs.gd). No class_name, use Sim.Box. Shared games only.
## state.boxes {id: {"x","y","of": the boss,"pack": a key of Packs.KINDS,"world": whose cards,"left": seconds it stays here,"home": bool (it was brought to headquarters),
##   "for": {pid: {} = not opened yet, or {"id": the pack's kind,"tier": of Deck.TIERS,"at": when it is theirs,"got": bool}}}}
## Bosses: every one that dies, and the elite at the bottom of each third depth of the Rift, once a depth for each player.
## Command box{"id"}. Events {"kind":"box","what":"drop"|"open"|"got"|"home"}. All numbers are first guesses.

const REACH := 3.4
const LATE := 1.6                     # metres a guest's position may lag behind
const SHOW := 4.4                     # seconds the light climbs before the pack is theirs
const STAYS := 150.0                  # then what nobody opened is brought home. Nobody loses their turn
const GONE := 5.0                     # and how long an empty box stands there
const HOLDS := {"rift3": "rare", "rift6": "rare"}      # every other box holds "legend"
const TIER := {"basic": 1, "rare": 2, "legend": 3}      # how far the light climbs, of Deck.TIERS: the best card this pack is sure to hold


static func all(state: Dictionary) -> Dictionary:
	var b: Variant = state.get("boxes", {})
	return b if b is Dictionary else {}


## Is this player still to open it?
static func waits(b: Dictionary, pid: int) -> bool:
	return b.get("for", {}).has(pid) and b["for"][pid].is_empty()


## The box this player can open from where they stand, 0 for none. Works on a guest's state.
static func near(state: Dictionary, pid: int, at: Vector2, more := 0.0) -> int:
	for id: int in all(state):
		var b: Dictionary = state.boxes[id]
		if waits(b, pid) and at.distance_to(Vector2(b.x, b.y)) <= REACH + more:
			return id
	return 0


## Does one of them still have something for this player: unopened, or the light is climbing?
static func pending(state: Dictionary, pid: int, below := false) -> bool:
	for b: Dictionary in all(state).values():
		if b["for"].has(pid) and not b["for"][pid].get("got", false) and (not below or World.in_rift(Vector2(b.x, b.y))):
			return true
	return false


## Leaves a box for these players. of: the boss, or "rift" and the depth.
static func drop(sim: Sim, at: Vector2, of: String, who: Array) -> int:
	if who.is_empty() or not Sim.together(sim.state) or sim.hid.get("practice", false):
		return 0
	var id := sim.new_id()
	var to := SimAnger._free(sim, at)
	var turns := {}
	for pid: int in who:
		turns[pid] = {}
	if not sim.state.get("boxes") is Dictionary:
		sim.state["boxes"] = {}
	sim.state.boxes[id] = {"x": to.x, "y": to.y, "of": of, "pack": HOLDS.get(of, "legend"), "world": Packs.world_at(to), "left": STAYS, "home": false, "for": turns}
	sim.emit_event({"kind": "box", "what": "drop", "id": id, "at": to, "cid": SimSiege._cid(sim), "text": "A severance package. A pack of cards for everybody"})
	return id


## From Sim.emit_event
static func saw(sim: Sim, e: Dictionary) -> void:
	if e.get("kind", "") != "boss" or e.get("what", "") != "dead" or not e.get("at") is Vector2:
		return
	var of := String(e.get("boss", "warden"))
	var cid := SimSiege._cid(sim)
	var id := drop(sim, e.at + Vector2(0, 3.0), of, Sim.crew(sim.state, cid))
	if id > 0:
		SimCatchup.missed(sim, cid, sim.state.boxes[id].pack, sim.state.boxes[id].world)      # the same pack is kept for friends who are away


## The Rift: the elite of this depth is dead. Only for those who were never this deep.
static func deep(sim: Sim, r: Dictionary, mid: Vector2) -> void:
	if not Sim.together(sim.state):
		return
	var depth := int(r.depth)
	var who: Array = r.party.filter(func(pid: int) -> bool: return depth > int(sim.state.players[pid].get("box_depth", 0)))
	for pid: int in who:
		sim.state.players[pid]["box_depth"] = depth
	drop(sim, SimRift._spot(sim, mid, 4.5), "rift%d" % clampi(depth, 3, 9), who)


## What the screen shows of a pack: {"title","about","icon"}
static func prize(kind: String) -> Dictionary:
	if not Packs.KINDS.has(kind):
		return {}
	return {"title": Packs.KINDS[kind].title, "icon": Packs.icon(kind),
		"about": "%d cards. The last one is %s" % [Packs.CARDS, "always Legendary" if kind == "legend" else "%s or better" % Deck.TIERS[TIER[kind]]]}


static func command(sim: Sim, pid: int, args: Dictionary) -> String:
	var s := sim.state
	var b: Variant = all(s).get(Sim.num(args, "id"))
	if not b is Dictionary:
		return "There is no box here"
	if not b["for"].has(pid):
		return "This one is for those who were in the fight"
	if not waits(b, pid):
		return "You had your pack"
	var at := sim.where(pid)
	if at == Vector2.INF or sim.is_down(pid) or at.distance_to(Vector2(b.x, b.y)) > REACH + LATE:
		return "Walk up to the box first"
	var got := {"id": b.pack, "tier": TIER[b.pack], "at": s.t + SHOW, "got": false}
	b["for"][pid] = got
	sim.emit_event({"kind": "box", "what": "open", "id": Sim.num(args, "id"), "pid": pid, "cid": Sim.firm(s, pid), "at": Vector2(b.x, b.y), "tier": got.tier, "item": got.id})
	return ""


## Ten times a second
static func step(sim: Sim, dt: float) -> void:
	var s := sim.state
	for id: int in all(s).keys():
		var b: Dictionary = s.boxes[id]
		var busy := false
		var open := false
		for pid: int in b["for"]:
			var g: Dictionary = b["for"][pid]
			open = open or g.is_empty()
			if g.is_empty() or g.got:
				continue
			if s.t >= float(g.at):
				_theirs(sim, id, b, pid, g)
			else:
				busy = true
		b.left = float(b.left) - dt
		if busy:
			continue
		if not open:
			b.left = minf(b.left, GONE)
			if b.left <= 0.0:
				s.boxes.erase(id)
		elif not b.home and (b.left <= 0.0 or _cut_off(s, b)):
			_home(sim, id, b)


## It stands in the Rift, and the Rift closed or went deeper
static func _cut_off(s: Dictionary, b: Dictionary) -> bool:
	return World.in_rift(Vector2(b.x, b.y)) and s.rift.get("phase", "") != "choose"


static func _theirs(sim: Sim, id: int, b: Dictionary, pid: int, g: Dictionary) -> void:
	g.got = true
	SimPacks.give(sim, pid, g.id, b.world, false, "box")      # "box": it comes into their hands by itself, once nothing hostile is near
	sim.emit_event({"kind": "box", "what": "got", "id": id, "pid": pid, "cid": Sim.firm(sim.state, pid), "at": Vector2(b.x, b.y), "tier": g.tier, "item": g.id, "text": prize(g.id).title})


## Pam has it brought to headquarters, where it waits for as long as it takes.
static func _home(sim: Sim, _id: int, b: Dictionary) -> void:
	var cid := SimSiege._cid(sim)
	var to := SimAnger._free(sim, sim.hq_pos(cid) + Vector2(0, 7.0))
	b.x = to.x
	b.y = to.y
	b.home = true
	var who: Array = b["for"].keys().filter(func(pid: int) -> bool: return waits(b, pid))
	sim.emit_event({"kind": "box", "what": "home", "at": to, "cid": cid, "who": who, "text": "Pam had your severance package brought to headquarters"})
