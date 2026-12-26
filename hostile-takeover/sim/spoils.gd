extends RefCounted
## What follows once the ore depot is taken: the company picks one of three prizes, and one counterattack comes for the ground. No class_name, use Sim.Spoils.
## In state.bases.depot: "prize" {"offer": [ids],"votes": [[pid, id]],"until","pick": "" | id}
##   "storm" {} or {"at": when it comes,"on": bool,"n": how many are left,"hold": 1..0,"from": Vector2}
##   "shut": bool, the mortar on its ground is silent and the cannon has no reach round it until somebody pays FIX. The depot itself stays yours whatever happens.
## All numbers are first guesses.

const ALL := {
	"smoke": {"title": "Smoke shells", "icon": "defend", "says": "Creatures in the smoke can't shoot or charge from afar for 8 seconds. The Warden can't throw or slam from afar"},
	"tar": {"title": "Tar shells", "icon": "down", "says": "Creatures in the tar walk at half speed for 8 seconds. The Warden loses a quarter of his"},
	"move": {"title": "A special move", "icon": "melee", "says": "Everybody learns one they don't have, their own class's first. Whoever has them all brings in $5,000"}}
const VOTE := 30.0                    # seconds after the first vote before those who voted decide
const CASH := 5000
const EVERY := 4                      # each fourth mortar shell carries it. The cannon's always do
const LASTS := 8.0
const WIDE := 5.0                     # metres of tar or smoke, for a mortar shell
## What else the depot gives comes after the counterattack, whichever way that went, and one thing at a time: new players met six new things at once here
const REST: Array[String] = ["pack", "file", "town"]
const APART := 8.0                    # seconds between two of them
## The counterattack
const COMES := 90.0                   # seconds after the capture
const POWER := 15.0                   # SimAnger.POWER, for one player
const MORE := 0.5                     # for each one past the first
const POOL := {"crawler": 1.0, "spitter": 0.7, "stalker": 0.5, "brute": 0.45}
const FROM := 30.0                    # metres from the middle
const HOLD := 45.0                    # seconds they need alone on the yard
const REGAIN := 60.0                  # and seconds to win all of it back
const PAY := 1500
const SHELLS := 6
const FIX := 1000


static func _b(state: Dictionary) -> Dictionary:
	return Sim.Raid.base(state)


# ---------------------------------------------------------------- the prize

static func prize(state: Dictionary) -> String:
	return String(_b(state).get("prize", {}).get("pick", ""))


static func offers(state: Dictionary) -> Array:
	var p: Dictionary = _b(state).get("prize", {})
	return p.get("offer", []) if String(p.get("pick", "")) == "" else []


## What this player voted for, "" = nothing yet.
static func vote_of(state: Dictionary, pid: int) -> String:
	for v: Array in _b(state).get("prize", {}).get("votes", []):
		if int(v[0]) == pid:
			return String(v[1])
	return ""


## Right after the core broke.
static func taken(sim: Sim, b: Dictionary, pid := 0) -> void:
	b["rest"] = {"left": REST.duplicate(), "next": 0.0, "pid": pid}
	b["prize"] = {"offer": ALL.keys(), "votes": [], "until": 0.0, "pick": ""}
	b["storm"] = {"at": sim.state.t + COMES, "on": false, "n": 0, "hold": 1.0, "from": _from(sim)}
	b["shut"] = false
	sim.emit_event({"kind": "base", "what": "prize", "at": Sim.Raid.middle(sim.state), "cid": SimSiege._cid(sim)})


## prize{"id"}: alone it is yours at once, together it is a vote. You may change it until it is settled.
static func command(sim: Sim, pid: int, args: Dictionary) -> String:
	var s := sim.state
	var id := Sim.word(args, "id")
	if offers(s).is_empty():
		return "Nothing to choose at the depot"
	if not id in offers(s):
		return "That is not on offer"
	var p: Dictionary = _b(s).prize
	p.votes = p.votes.filter(func(v: Array) -> bool: return int(v[0]) != pid)
	p.votes.append([pid, id])
	if float(p.until) <= 0.0:
		p.until = s.t + VOTE
	_count(sim)
	return ""


static func _count(sim: Sim) -> void:
	var s := sim.state
	var p: Dictionary = _b(s).get("prize", {})
	if p.is_empty() or p.pick != "" or p.votes.is_empty():
		return
	var cid := SimSiege._cid(sim)
	var open: bool = s.fighters.keys().any(func(pid: int) -> bool: return Sim.firm(s, pid) == cid and vote_of(s, pid) == "")
	if open and s.t < float(p.until):
		return
	var n := {}
	for v: Array in p.votes:
		n[v[1]] = int(n.get(v[1], 0)) + 1
	var most: int = n.values().max()
	var best: Array = p.offer.filter(func(id: String) -> bool: return int(n.get(id, 0)) == most)
	var host := vote_of(s, Sim.Crew.HOST)
	p.pick = host if host in best else best[0]      # the host breaks a tie
	if p.pick == "move":
		for pid: int in Sim.crew(s, cid):
			var move := SimHunt.lacks(s.players[pid])
			if move != "":
				SimHunt.teach(sim, pid, move, sim.where(pid))
			else:
				sim.pay(cid, float(CASH), "Ore depot prize", true, sim.hq_pos(cid))
	sim.news("%s took %s from the ore depot" % [s.companies[cid].name, String(ALL[p.pick].title).to_lower()])
	sim.emit_event({"kind": "base", "what": "picked", "id": p.pick, "at": Sim.Raid.middle(s), "cid": cid, "text": "From the depot: %s" % ALL[p.pick].title})


## A shell of the company's came down. The cannon's always carry smoke or tar, the mortar's every fourth.
static func landed(sim: Sim, at: Vector2, r: float, big: bool) -> void:
	var kind := prize(sim.state)
	if sim.foes == null or not kind in ["smoke", "tar"]:
		return
	if not big:
		sim.hid["spoil_n"] = int(sim.hid.get("spoil_n", 0)) + 1
		if int(sim.hid.spoil_n) % EVERY != 0:
			return
	sim.state.zones.append({"kind": kind, "x": at.x, "y": at.y, "r": maxf(WIDE, r), "left": LASTS})


# ---------------------------------------------------------------- the counterattack

static func storm(state: Dictionary) -> Dictionary:
	return _b(state).get("storm", {})


## Does the depot still owe this part of REST? Works on a guest's state. An old save owes nothing: it got everything at once.
static func owes(state: Dictionary, part: String) -> bool:
	var rest: Variant = _b(state).get("rest")
	return rest is Dictionary and part in rest.get("left", [])


## Hands over the next part once nobody is on the way any more. The packs, the files and the town listen for the event.
static func _rest(sim: Sim, b: Dictionary) -> void:
	var rest: Variant = b.get("rest")
	if not rest is Dictionary or rest.left.is_empty() or not (storm(sim.state).is_empty() or b.get("shut", false)):
		return
	if float(rest.next) <= 0.0:
		rest.next = sim.state.t + APART
	if sim.state.t < float(rest.next):
		return
	rest.next = sim.state.t + APART
	var part: String = rest.left.pop_front()
	sim.emit_event({"kind": "base", "what": "rest", "part": part, "pid": int(rest.pid), "cid": SimSiege._cid(sim), "at": Sim.Raid.middle(sim.state)})


static func shut(state: Dictionary) -> bool:
	return _b(state).get("shut", false)


## Does this mortar stand on ground that is shut?
static func silent(state: Dictionary, at: Vector2) -> bool:
	return shut(state) and at.distance_to(Sim.Raid.middle(state)) <= Sim.Raid.GROUND


static func _from(sim: Sim) -> Vector2:
	var mid := Sim.Raid.middle(sim.state)
	return SimAnger._free(sim, mid + mid.direction_to(World.lair(Sim.Raid.REGION)).rotated(0.8) * FROM)


static func _mine(sim: Sim) -> Array:
	return sim.state.foes.keys().filter(func(fid: int) -> bool: return sim.state.foes[fid].has("storm") and sim.state.foes[fid].act != "dead")


## From SimSiege.step, ten times a second.
static func step(sim: Sim, dt: float) -> void:
	var s := sim.state
	var b := _b(s)
	if b.get("held", "") != "ours" or sim.foes == null:
		return
	_count(sim)
	_rest(sim, b)
	var w := storm(s)
	if w.is_empty():
		return
	if s.regions.get(Sim.Raid.REGION, {}).get("held", "") != "boss":      # the hills are won: nobody comes any more
		b.storm = {}
		b.shut = false
		return
	if not w.on:
		if SimSiege.on(s):                # one fight at a time
			w.at = float(w.at) + dt
		elif s.t >= float(w.at):
			_come(sim, b, w)
		return
	var left := _mine(sim)
	w.n = left.size()
	var mid := Sim.Raid.middle(s)
	if left.is_empty():
		b.storm = {}
		if b.shut:
			return
		var cid := SimSiege._cid(sim)
		sim.pay(cid, PAY, "The depot held", true, mid)
		sim.add_stock(cid, "shell", SHELLS)
		sim.emit_event({"kind": "base", "what": "held", "at": mid, "cid": cid, "text": "The depot holds: %s and %d shells" % [Defs.fmt(PAY), SHELLS]})
		return
	if b.shut:
		return
	var inside: bool = left.any(func(fid: int) -> bool: return Sim.Raid.off(b, Vector2(s.foes[fid].x, s.foes[fid].y)) <= 0.0)
	var kept: bool = sim.crew_at(SimSiege._cid(sim)).values().any(func(at: Vector2) -> bool: return Sim.Raid.off(b, at) <= 0.0) \
		or s.foes.values().any(func(f: Dictionary) -> bool: return f.cid != 0 and f.act != "dead" and Sim.Raid.off(b, Vector2(f.x, f.y)) <= 0.0)
	if inside and not kept:
		w.hold = maxf(0.0, float(w.hold) - dt / HOLD)
	elif not inside:
		w.hold = minf(1.0, float(w.hold) + dt / REGAIN)
	if w.hold <= 0.0:
		b.shut = true
		sim.emit_event({"kind": "base", "what": "shut", "at": mid, "cid": SimSiege._cid(sim), "text": "They shut the depot down. Drive them off and repair it"})


static func _come(sim: Sim, b: Dictionary, w: Dictionary) -> void:
	var s := sim.state
	var mid := Sim.Raid.middle(s)
	var power := POWER * (1.0 + MORE * (sim.present() - 1))
	w.on = true
	w.from = _from(sim)
	while power >= 1.0:
		var can: Array = POOL.keys().filter(func(k: String) -> bool: return SimAnger.POWER[k] <= power)
		var r := sim.rnd(0.0, can.reduce(func(sum: float, k: String) -> float: return sum + POOL[k], 0.0))
		var kind: String = can[0]
		for k: String in can:
			r -= POOL[k]
			if r <= 0.0:
				kind = k
				break
		power -= SimAnger.POWER[kind]
		var fid: int = sim.foes.spawn(kind, SimAnger._free(sim, w.from + Vector2.from_angle(sim.rnd(0.0, TAU)) * sim.rnd(0.5, 3.5)))
		if fid != 0:
			s.foes[fid]["storm"] = true
			s.foes[fid].home = mid        # with nobody to fight they walk there and stay
	w.n = _mine(sim).size()
	if w.n == 0:
		b.storm = {}
		return
	sim.emit_event({"kind": "base", "what": "storm", "at": w.from, "n": w.n, "cid": SimSiege._cid(sim), "text": "They want the depot back. Hold the yard"})


## "" = this player may repair it now. Works on a guest's state.
static func can_fix(state: Dictionary, pid: int) -> String:
	if not shut(state):
		return "Nothing to repair at the depot"
	if int(storm(state).get("n", 0)) > 0:
		return "Drive them off the depot first"
	var c: Dictionary = state.companies.get(Sim.firm(state, pid), {})
	return "" if float(c.get("cash", 0.0)) >= FIX else "The repair costs %s" % Defs.fmt(FIX)


static func fix(sim: Sim, pid: int) -> String:
	var no := can_fix(sim.state, pid)
	if no != "":
		return no
	var cid := Sim.firm(sim.state, pid)
	sim.pay(cid, -FIX, "Ore depot repaired", false, Sim.Raid.middle(sim.state))
	_b(sim.state).shut = false
	sim.emit_event({"kind": "base", "what": "fixed", "at": Sim.Raid.middle(sim.state), "pid": pid, "cid": cid, "text": "The depot is working again"})
	return ""


## After a load. Those who came are gone, and they come once more in half a minute.
static func loaded(sim: Sim) -> void:
	for fid: int in sim.state.foes.keys():
		if sim.state.foes[fid].has("storm"):
			sim.state.foes.erase(fid)
	var w := storm(sim.state)
	if w.get("on", false):
		w.merge({"on": false, "n": 0, "at": sim.state.t + 30.0}, true)
		if shut(sim.state):
			_b(sim.state).storm = {}
