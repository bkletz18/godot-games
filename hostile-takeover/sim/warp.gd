extends RefCounted
## Together, 5.17: fast travel between headquarters and the front. Reached as Sim.Warp (no class_name on purpose, like Sim.Crew).
## Somebody has to build a warp pad beside the siege camp first, and it can be destroyed. Headquarters is the other end.
## It is not a way out of a fight: nobody leaves with an enemy close by or just after a blow, a hit while it charges calls it off,
## and after a trip home the same player waits before the next one. All numbers are first guesses.
##
## state.travel (absent until needed) {"go": {pid: {"to": "hq"|"camp", "at": arrival time, "from": start, "x","y","hp"}},
##   "next": {pid: when they may go home again}, "fought": {pid: when they last hit or were hit}, "hp": {pid: health a moment ago}}
## Events {"kind": "travel", "what": "start"|"cancel" ("why": "moved"|"hurt"|"gone")|"done", "pid","cid","to","at"} and the usual "warp".
## They are not "ride" events: those belong to the Takeover (combat/fighter.gd), and the view draws them as one.

const KIND := "warp_pad"
const REACH := 6.0                    # metres from the pad (at headquarters: SimSiege.CANNON_REACH)
const WARMS := 20.0                   # seconds after it was built until it works, so nobody puts one up to run away
const TIME := {"hq": 5.0, "camp": 3.0}      # seconds of standing still. Going to the fight is quicker than leaving it
const SLACK := 0.8                    # metres: more than this is walking off
const NEAR := 16.0                    # an enemy on its feet this near keeps you here
const QUIET := 6.0                    # seconds without hitting or being hit
const AGAIN := 90.0                   # seconds after a trip home until the same player may go home again
const SOFT := ["bleed", "burn", "turret"]      # damage that goes on by itself is not fighting
const NO_PAD := "Build a warp pad by the siege camp first"


## The company's pad, or 0. Works on a guest's state, like everything here without a Sim.
static func pad_of(state: Dictionary, cid: int) -> int:
	for bid: int in state.get("builds", {}):
		if state.builds[bid].kind == KIND and int(state.builds[bid].cid) == cid:
			return bid
	return 0


static func pad_at(state: Dictionary, cid: int) -> Vector2:
	var bid := pad_of(state, cid)
	return Sim.build_pos(state.builds[bid]) if bid != 0 else Vector2.INF


static func book(state: Dictionary) -> Dictionary:
	var b: Variant = state.get("travel")
	return b if b is Dictionary else {}


## {} or this player's trip while it charges
static func going(state: Dictionary, pid: int) -> Dictionary:
	return book(state).get("go", {}).get(pid, {})


## Which way from here: "hq" beside the pad, "camp" beside headquarters while a pad stands, "" anywhere else
static func way(state: Dictionary, pid: int) -> String:
	if not Sim.together(state) or not state.get("players", {}).has(pid):
		return ""
	var at := _stands(state, pid)
	var cid := Sim.firm(state, pid)
	var pad := pad_at(state, cid)
	var home: Variant = SimSiege.hq_at(state, cid)
	if at == Vector2.INF or pad == Vector2.INF or home == null:
		return ""
	if at.distance_to(pad) <= REACH:
		return "hq"
	return "camp" if at.distance_to(home) <= SimSiege.CANNON_REACH else ""


## "" = this player may leave from here now, otherwise the reason to show
static func can(state: Dictionary, pid: int, to: String) -> String:
	if not Sim.together(state) or not state.get("players", {}).has(pid):
		return "Not in this mode"
	if to != "hq" and to != "camp":
		return "Travel where?"
	var f: Variant = state.get("fighters", {}).get(pid)
	if f is Dictionary and f.get("down", false):
		return "You can't travel while you are down"
	if _stands(state, pid) == Vector2.INF:
		return "You are not there"
	var no := _broken(state, pid, to)
	if no != "":
		return no
	return held(state, pid, to)


## Why somebody at the right place has to wait: the pad warms up, enemies, a fight just now, the trip before. "" = nothing
static func held(state: Dictionary, pid: int, to: String) -> String:
	var now := float(state.t)
	var bid := pad_of(state, Sim.firm(state, pid))
	if bid != 0 and now < float(state.builds[bid].get("warm", 0.0)):
		return "The warp pad warms up: %d s" % ceili(float(state.builds[bid].warm) - now)
	var no := fighting(state, pid)
	if no != "":
		return no
	var again := float(book(state).get("next", {}).get(pid, 0.0)) - now
	if to == "hq" and again > 0.0:
		return "Your trip home recharges: %d s" % ceili(again)
	return ""


## "" or why this player counts as being in a fight. For everything that must not be a way out of one
static func fighting(state: Dictionary, pid: int) -> String:
	if foe_near(state, _stands(state, pid), Sim.firm(state, pid)):
		return "Enemies are too close to travel"
	var calm := float(book(state).get("fought", {}).get(pid, -INF)) + QUIET - float(state.t)
	return "You are in a fight: %d s" % ceili(calm) if calm > 0.0 else ""


## An enemy that is awake and near this spot?
static func foe_near(state: Dictionary, at: Vector2, cid: int) -> bool:
	for f: Dictionary in state.get("foes", {}).values():
		if String(f.get("act", "")) in ["dead", "sleep"] or float(f.get("hp", 0.0)) <= 0.0 or int(f.get("cid", 0)) != 0 or int(f.get("from", 0)) == cid or int(f.get("rider", 0)) != 0:
			continue                      # with a company's number it is a guard or a mech
		if at.distance_to(Vector2(f.x, f.y)) <= NEAR:
			return true
	return false


## travel{to}: stand still beside the pad (or headquarters) until it has charged, unhurt, and you are at the other end
static func command(sim: Sim, pid: int, to: String) -> String:
	var s := sim.state
	var no := can(s, pid, to)
	if no != "":
		return no
	var go := _part(s, "go")
	if go.has(pid):
		return "You are on your way"
	var f: Dictionary = s.fighters[pid]
	go[pid] = {"to": to, "at": s.t + float(TIME[to]), "from": s.t, "x": float(f.x), "y": float(f.y), "hp": _hp(f, 0.0)}
	sim.emit_event({"kind": "travel", "what": "start", "pid": pid, "cid": Sim.firm(s, pid), "to": to, "at": Vector2(f.x, f.y), "t": float(TIME[to])})
	return ""


static func step(sim: Sim) -> void:
	var s := sim.state
	_watch(sim)
	var go: Dictionary = book(s).get("go", {})
	for pid: int in go.keys():
		var r: Dictionary = go[pid]
		var at := sim.where(pid)
		if at == Vector2.INF or not s.players.has(pid):          # they left the table
			go.erase(pid)
			continue
		var cid := Sim.firm(s, pid)
		var hp := _hp(s.fighters[pid], float(r.hp))
		var why := ""
		if sim.is_down(pid) or hp < float(r.hp) - 0.5:
			why = "hurt"
		elif at.distance_to(Vector2(r.x, r.y)) > SLACK:
			why = "moved"
		elif float(book(s).get("fought", {}).get(pid, -INF)) > float(r.from):
			why = "fought"
		elif _broken(s, pid, String(r.to)) != "":
			why = "gone"                  # the pad fell meanwhile
		if why != "":
			go.erase(pid)
			sim.emit_event({"kind": "travel", "what": "cancel", "pid": pid, "cid": cid, "to": r.to, "at": at, "why": why})
			continue
		r.hp = hp
		if s.t < float(r.at):
			continue
		go.erase(pid)
		if r.to == "hq":
			_part(s, "next")[pid] = s.t + AGAIN
		var to := _beside(sim, sim.hq_pos(cid) if r.to == "hq" else pad_at(s, cid), 4.0 if r.to == "hq" else 3.4, pid)
		sim.emit_event({"kind": "travel", "what": "done", "pid": pid, "cid": cid, "to": r.to, "from": at, "at": to})
		sim.emit_event({"kind": "warp", "cid": cid, "pid": pid, "at": to})
		s.fighters[pid].x = to.x
		s.fighters[pid].y = to.y


## Every event passes through here (Sim.emit_event): who strikes a creature is fighting
static func saw(sim: Sim, e: Dictionary) -> void:
	if not e.get("kind", "") in ["foe_hit", "anchor_hit"] or String(e.get("how", "")) in SOFT or not e.get("pid", 0) is int:
		return
	var pid := int(e.get("pid", 0))
	if pid > 0 and float(e.get("n", 0.0)) > 0.0 and sim.state.players.has(pid):
		_part(sim.state, "fought")[pid] = sim.state.t


## Sim.command tells us that a pad went up. A new one beside a new camp takes the place of the old one
static func built(sim: Sim, cid: int, bid: int) -> void:
	var s := sim.state
	s.builds[bid].warm = s.t + WARMS
	for old: int in s.builds.keys():
		if old != bid and s.builds[old].kind == KIND and int(s.builds[old].cid) == cid:
			sim._remove(old)
	sim._index()


## "" or why no second pad may go up: the one there is stands by this camp
static func one(state: Dictionary, cid: int, camp: Vector2) -> String:
	var at := pad_at(state, cid)
	return "One warp pad per camp" if at != Vector2.INF and at.distance_to(camp) <= Checks.CAMP_GROUND + 2.0 else ""


## After a load nobody is at the table yet: no trip goes on, and nobody is in a fight
static func loaded(sim: Sim) -> void:
	for k: String in ["go", "fought", "hp"]:
		book(sim.state).erase(k)


static func going_nobody(state: Dictionary) -> bool:
	return book(state).get("go", {}).is_empty()


# ---------------------------------------------------------------- the small print

static func _part(state: Dictionary, k: String) -> Dictionary:
	return (state.get_or_add("travel", {}) as Dictionary).get_or_add(k, {})


static func _hp(f: Dictionary, other: float) -> float:
	return float(f.hp) if f.get("hp") is float else other


static func _stands(state: Dictionary, pid: int) -> Vector2:
	var f: Variant = state.get("fighters", {}).get(pid)
	return Vector2(f.x, f.y) if f is Dictionary and f.get("x") is float and f.get("y") is float and not f.get("down", false) else Vector2.INF


## The two ends: is there a pad, a headquarters, and do they stand at the right one?
static func _broken(state: Dictionary, pid: int, to: String) -> String:
	var here := way(state, pid)
	if here == to:
		return ""
	if pad_of(state, Sim.firm(state, pid)) == 0:
		return NO_PAD
	return "The way home starts at the warp pad: within %d m of it" % int(REACH) if to == "hq" else "The way to the camp starts at headquarters: within %d m of it" % int(SimSiege.CANNON_REACH)


## Who lost health since the last look was hit
static func _watch(sim: Sim) -> void:
	var s := sim.state
	var was := _part(s, "hp")
	for pid: int in s.fighters:
		if not s.players.has(pid) or not s.fighters[pid] is Dictionary:
			continue
		var hp := _hp(s.fighters[pid], 0.0)
		if hp < float(was.get(pid, hp)) - 0.5:
			_part(s, "fought")[pid] = s.t
		was[pid] = hp


## Free ground beside a building, the front first. Each player has a place of their own, so six who travel together don't stand in each other
static func _beside(sim: Sim, mid: Vector2, r: float, pid: int) -> Vector2:
	for more: float in [0.0, 1.5, 3.0]:
		for i in 12:
			var turn := (pid - 1 + i) % 12
			var at := mid + Vector2.from_angle(PI * 0.5 + ceilf(turn * 0.5) * (1.0 if turn % 2 == 1 else -1.0) * TAU / 12.0) * (r + more)
			var c := Vector2i((at / Defs.CELL).floor())
			if World.inside(c.x, c.y) and not sim.world.blocked(c.x, c.y) and not sim.world.steep(c.x, c.y) and sim.build_at(c.x, c.y) == 0 and Sim.Raid.solid(sim.state, c) < 0:
				return at
	return mid + Vector2(0, r)
