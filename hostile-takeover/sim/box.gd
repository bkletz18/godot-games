extends RefCounted
## The severance package: a strongbox a beaten boss leaves behind. Everybody at the table opens it once, and each draws one thing of their own,
## from Basic to Mythic, that helps them for the rest of the game (data/boons.gd). No class_name, use Sim.Box. Shared games only.
## state.boxes {id: {"x","y","of": the boss,"left": seconds it stays here,"home": bool (it was brought to headquarters),
##   "for": {pid: {} = not opened yet, or {"id","tier","at": when it is theirs,"got": bool,"cash": paid instead when nothing is left to draw}}}}
## Bosses: every one that dies, and the elite at the bottom of each third depth of the Rift, once a depth for each player.
## Command box{"id"}. Events {"kind":"box","what":"drop"|"open"|"got"|"home"}. All numbers are first guesses.

const REACH := 3.4
const LATE := 1.6                     # metres a guest's position may lag behind
const SHOW := 3.4                     # seconds the light climbs before the thing is theirs
const STAYS := 150.0                  # then what nobody opened is brought home. Nobody loses their turn
const GONE := 5.0                     # and how long an empty box stands there
const CASH := 2500                    # for somebody who has everything
## Out of 100, for Basic, Uncommon, Rare, Epic, Legendary, Mythic
const ODDS := {"warden": [14, 24, 28, 20, 10, 4], "repo": [30, 30, 22, 12, 5, 1], "foreman": [10, 20, 28, 24, 13, 5], "board": [0, 10, 28, 32, 20, 10],
	"rift3": [34, 30, 20, 11, 4, 1], "rift6": [22, 28, 25, 16, 7, 2], "rift9": [12, 22, 28, 22, 12, 4]}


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


## Leaves a box for these players. of: a key of ODDS.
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
	sim.state.boxes[id] = {"x": to.x, "y": to.y, "of": of, "left": STAYS, "home": false, "for": turns}
	sim.emit_event({"kind": "box", "what": "drop", "id": id, "at": to, "cid": SimSiege._cid(sim), "text": "A severance package. One draw for everybody"})
	return id


## From Sim.emit_event
static func saw(sim: Sim, e: Dictionary) -> void:
	if e.get("kind", "") != "boss" or e.get("what", "") != "dead" or not e.get("at") is Vector2:
		return
	var of := String(e.get("boss", "warden"))
	of = of if ODDS.has(of) else "warden"
	drop(sim, e.at + Vector2(0, 3.0), of, Sim.crew(sim.state, SimSiege._cid(sim)))
	SimCatchup.box(sim, SimSiege._cid(sim), of)      # friends who are away get a smaller pick when they come back


## The Rift: the elite of this depth is dead. Only for those who were never this deep.
static func deep(sim: Sim, r: Dictionary, mid: Vector2) -> void:
	if not Sim.together(sim.state):
		return
	var depth := int(r.depth)
	var who: Array = r.party.filter(func(pid: int) -> bool: return depth > int(sim.state.players[pid].get("box_depth", 0)))
	for pid: int in who:
		sim.state.players[pid]["box_depth"] = depth
	drop(sim, SimRift._spot(sim, mid, 4.5), "rift%d" % clampi(depth, 3, 9), who)


# What is in the box is decided in the next three functions and nowhere else. Everything outside them knows only an id and a tier,
# so other rewards (cards, say) need no change to the box, its timing, the light or the network.

## What the screen shows of a reward: {"title","about","icon"}, {} for cash
static func prize(id: String) -> Dictionary:
	return Boons.BOX.get(id, {})


## Hands it over. False: they can't have it, and the company gets the cash instead.
static func hand_over(p: Dictionary, id: String, tier: int) -> bool:
	return id != "" and Boons.give(p, "box", id, tier)


## What this player could still draw from a tier
static func left_in(look: Dictionary, tier: int) -> Array:
	var gun: bool = String(Gear.held(look).gun) != ""
	return Boons.BOX.keys().filter(func(id: String) -> bool:
		var d: Dictionary = Boons.BOX[id]
		return int(d.tier) == tier and not Boons.has(look, id) and (d.get("for", "") != "gun" or gun) and Boons.gains(look, d.add))


## {"id","tier"} or {} when they have everything. r: 0..1 picks the tier, r2 the thing in it.
static func draw(look: Dictionary, of: String, r: float, r2: float) -> Dictionary:
	var odds: Array = ODDS.get(of, ODDS.warden)
	var tier := 0
	var sum := 0.0
	for i in odds.size():
		if int(odds[i]) == 0:
			continue
		sum += float(odds[i]) / 100.0
		tier = i
		if r < sum:
			break
	var turns: Array = range(tier, odds.size()) + range(tier - 1, -1, -1)      # a tier with nothing left gives the next better one, and only then a lesser one
	for t: int in turns:
		var can := left_in(look, t)
		if not can.is_empty():
			return {"id": can[mini(int(r2 * can.size()), can.size() - 1)], "tier": t}
	return {}


static func command(sim: Sim, pid: int, args: Dictionary) -> String:
	var s := sim.state
	var b: Variant = all(s).get(Sim.num(args, "id"))
	if not b is Dictionary:
		return "There is no box here"
	if not b["for"].has(pid):
		return "This one is for those who were in the fight"
	if not waits(b, pid):
		return "You had your draw"
	var at := sim.where(pid)
	if at == Vector2.INF or sim.is_down(pid) or at.distance_to(Vector2(b.x, b.y)) > REACH + LATE:
		return "Walk up to the box first"
	var got := draw(Sim.look(s, pid), b.of, sim.rnd(), sim.rnd())
	if got.is_empty():
		got = {"id": "", "tier": 0, "cash": CASH}
	got.merge({"at": s.t + SHOW, "got": false})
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
	var p: Dictionary = sim.state.players[pid]
	var at := Vector2(b.x, b.y)
	var cid := Sim.firm(sim.state, pid)
	var text := ""
	if not hand_over(p, g.id, int(g.tier)):
		sim.pay(cid, float(CASH), "Severance package", false, at)
		text = "Only cash in it: %s for the company" % Defs.fmt(CASH)
	else:
		text = "%s, %s" % [prize(g.id).title, Boons.TIERS[g.tier].to_lower()]
	sim.emit_event({"kind": "box", "what": "got", "id": id, "pid": pid, "cid": cid, "at": at, "tier": g.tier, "item": g.id, "text": text})


## Pam has it brought to headquarters, where it waits for as long as it takes.
static func _home(sim: Sim, _id: int, b: Dictionary) -> void:
	var cid := SimSiege._cid(sim)
	var to := SimAnger._free(sim, sim.hq_pos(cid) + Vector2(0, 7.0))
	b.x = to.x
	b.y = to.y
	b.home = true
	var who: Array = b["for"].keys().filter(func(pid: int) -> bool: return waits(b, pid))
	sim.emit_event({"kind": "box", "what": "home", "at": to, "cid": cid, "who": who, "text": "Pam had your severance package brought to headquarters"})
