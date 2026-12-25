class_name SimHunt
extends RefCounted
## Packs of wild creatures near each player's base. They leave buildings alone and pay cash, so a fight is always a way to earn.
## state.hunt: {cid: {"x","y","left","all","pay" (what the whole pack is worth),"ends","xp": share of the experience it is worth}}. hid.hunt: {cid: {"fids","next","called"}}
## hid.hunt_calls: {cid: [times packs were called]} (kept through a save, unlike hid.hunt)

const FIRST := 35.0                   # seconds into the game
const EVERY := 50.0                   # after a pack is beaten the next one turns up by itself
const CALL := 15.0                    # or this soon, when the player calls
const STAYS := 240.0
const PAY := [2.5, 4.5, 8.0, 13.0, 19.0]      # times the usual bounty, by chapter. Away from the Lowlands packs are one step up
const BONUS := 0.6                    # of the pack's bounties again, for beating all of it
const CALLS_FOR := 600.0              # seconds a called pack is remembered
const CALL_XP := [1.0, 0.5, 0.0]      # experience from the first, second and every further pack called within CALLS_FOR. The money stays whole
const CALL_LINES := ["", "Called again so soon, this pack teaches half", "Called packs teach nothing more for now"]
const OFF_ARENA := 10.0               # metres outside a lair's arena (Foes.ARENA) where no pack gathers
const ARENA := 34.0                   # the same number as Foes.ARENA, for a game without the fighting code
const BRUTE_PACK := {"brute": 1, "crawler": 2}      # together, the first pack after the guide: one brute, to try the Takeover on before the siege
const BRUTE_LINE := "A brute leads this pack. Break its balance, then take it over"
const PACKS := [
	[{"crawler": 3}, {"crawler": 2, "spitter": 1}, {"crawler": 4}],
	[{"crawler": 3, "stalker": 1}, {"spitter": 2, "crawler": 3}, {"brute": 1, "crawler": 2}],
	[{"brute": 1, "needler": 1, "stalker": 1}, {"bulwark": 1, "stalker": 2}, {"brute": 2, "spitter": 2}],
	[{"bulwark": 1, "needler": 2, "stalker": 1}, {"brute": 2, "stalker": 2}, {"bulwark": 2, "needler": 2}],
	[{"bulwark": 1, "needler": 2, "stalker": 2}, {"brute": 2, "stalker": 3}, {"bulwark": 2, "needler": 2, "spitter": 1}]]


static func step(sim: Sim) -> void:
	var s := sim.state
	if sim.foes == null or sim.hid.get("practice", false):
		return
	for cid: int in s.companies:
		if s.companies[cid].ai:
			continue
		var h: Dictionary = sim.hid.get_or_add("hunt", {}).get_or_add(cid, {"fids": [], "next": s.t + FIRST, "called": -99.0})
		if s.hunt.has(cid):
			_watch(sim, cid, h)
		elif s.t >= h.next and can_call(s, cid) == "":
			_send(sim, cid, h, _base(sim, cid), 20.0, 34.0)


## Where a company's packs gather: by its headquarters, or round its boss when that one is out in wilder country.
static func _base(sim: Sim, cid: int) -> Vector2:
	var at := sim.ceo_pos(cid)
	return at if at != Vector2.INF and not World.in_rift(at) and _region(at) != Checks.HOME and _region(at) != "" else sim.hq_pos(cid)


static func _region(at: Vector2) -> String:
	return Defs.region_at(Vector2i((at / Defs.CELL).floor())).get("id", "")


## "" = a pack could come now
static func can_call(state: Dictionary, cid: int) -> String:
	if state.hunt.has(cid):
		return "Beat the pack you have first. Follow the marker"
	if SimRift.away(state, cid):
		return "Not in here"
	if state.get("boss", 0) != 0:
		return "Not while a boss is awake"
	if SimSiege.on(state):
		return "Not during a siege"
	if state.foes.size() > 50:
		return "There are plenty of creatures about already"
	return ""


## pid: the player who called, the pack gathers near them.
static func call_pack(sim: Sim, cid: int, pid := 0) -> String:
	if sim.foes == null:
		return "Nothing answers"
	var no := can_call(sim.state, cid)
	if no != "":
		return no
	var h: Dictionary = sim.hid.get_or_add("hunt", {}).get_or_add(cid, {"fids": [], "next": 0.0, "called": -99.0})
	var wait: float = h.called + CALL - sim.state.t
	if wait > 0.0:
		return "The next pack is %d seconds away" % ceili(wait)
	if SimRift.inside(sim.state, pid):
		return "Not in here"
	var from := sim.where(pid if pid != 0 else cid)
	if from == Vector2.INF:
		from = sim.hq_pos(cid)
	return "" if _send(sim, cid, h, from, 11.0, 17.0, pid if pid != 0 else cid) else "No room for a pack here. Try more open ground"


## What the next pack this company calls is worth in experience: 1, 0.5 or 0. Works on a guest's state only as far as the host has told it (the event).
static func call_share(sim: Sim, cid: int) -> float:
	var calls: Array = sim.hid.get("hunt_calls", {}).get(cid, [])
	var n := 0
	for at: float in calls:
		n += 1 if sim.state.t - at < CALLS_FOR else 0
	return CALL_XP[mini(n, CALL_XP.size() - 1)]


## by: the player who called it, 0 for a pack that came by itself.
static func _send(sim: Sim, cid: int, h: Dictionary, from: Vector2, near: float, far: float, by := 0) -> bool:
	var s := sim.state
	var tier := SimStory.chapter(s, cid) - (1 if _region(from) == Checks.HOME else 0)
	if Sim.together(s) and s.get("regions", {}).get("hills", {}).get("held", "") == "ours":
		tier += 1      # 5.8: a shared company has no chapters. The Iron Hills taken, the packs come one step harder and pay for it
	tier = clampi(tier, 0, PACKS.size() - 1)
	var packs: Array = PACKS[tier]
	var pack: Dictionary = packs[0] if h.get("sent", 0) == 0 else packs[int(sim.rnd(0, packs.size())) % packs.size()]      # the first one is always an easy one
	var brute: bool = Sim.together(s) and s.get("guide_done", false) and not s.companies[cid].get("brute_met", false)
	if brute:
		pack = BRUTE_PACK
	var at := Vector2.INF
	for i in 40:
		var p := from + Vector2.from_angle(sim.rnd(0, TAU)) * sim.rnd(near, far)
		if _region(p) == _region(from) and _fine(sim, p):
			at = p
			break
	if at == Vector2.INF:
		h.next = s.t + 20.0
		return false
	var fids := []
	var pay := 0.0
	var share := call_share(sim, cid) if by != 0 and Sim.together(s) else 1.0
	var crowd := sim.present() if Sim.together(s) else 1      # a shared company's pack is sized for everyone at the table: half as many again for each
	for kind: String in pack:
		for i: int in pack[kind] + (pack[kind] * (crowd - 1) + 1) / 2:
			var fid: int = sim.foes.spawn(kind, SimAnger._free(sim, at + Vector2.from_angle(sim.rnd(0, TAU)) * sim.rnd(0.5, 2.5)), 0)
			if fid != 0:
				fids.append(fid)
				pay += SimAnger.BOUNTY.get(kind, 10) * PAY[tier]
				if share < 1.0:
					s.foes[fid]["xp"] = share
				if by != 0 and Sim.together(s):
					s.foes[fid].dealt[by] = 0.0      # a called pack comes to whoever called it
	if fids.is_empty():
		return false
	h.fids = fids
	h.pay = pay
	h.tier = tier
	h.sent = h.get("sent", 0) + 1
	s.hunt[cid] = {"x": at.x, "y": at.y, "left": fids.size(), "all": fids.size(), "pay": roundi(pay * (1.0 + BONUS)), "ends": s.t + STAYS, "xp": share}
	var e := {"kind": "hunt", "what": "start", "cid": cid, "n": s.hunt[cid].pay, "at": at, "xp": share, "called": by != 0}
	if brute:
		s.companies[cid]["brute_met"] = true
		e["brute"] = true
		e["text"] = BRUTE_LINE
		sim.news(BRUTE_LINE)
	if by != 0 and Sim.together(s):
		var calls: Array = sim.hid.get_or_add("hunt_calls", {}).get_or_add(cid, [])
		calls.append(s.t)
		while calls.size() > 8:
			calls.pop_front()
		var line: String = CALL_LINES[CALL_XP.find(share)] if CALL_XP.has(share) else ""
		if line != "" and not brute:
			e["text"] = line
			sim.news(line)
	sim.emit_event(e)
	return true


## Open ground, away from every building, the portal and the edge of the land
static func _fine(sim: Sim, p: Vector2) -> bool:
	var c := Vector2i((p / Defs.CELL).floor())
	if not Rect2i(Vector2i(3, 3), Defs.LAND - Vector2i(6, 6)).has_point(c) or p.distance_to(SimRift.gate()) < 24.0 or World.in_lair(p, 8.0):
		return false
	if Sim.together(sim.state) and p.distance_to(World.lair("hills")) < ARENA + OFF_ARENA:
		return false                      # never in or beside the arena: a fight with the Warden is nobody else's
	for y in range(-1, 2):
		for x in range(-1, 2):
			if sim.world.blocked(c.x + x, c.y + y):
				return false
	for n: Dictionary in sim.state.nests.values():
		if n.hp > 0.0 and Vector2(n.x, n.y).distance_to(p) < 22.0:
			return false
	for b: Dictionary in sim.state.builds.values():
		if Sim.build_pos(b).distance_to(p) < 9.0:
			return false
	return true


static func _watch(sim: Sim, cid: int, h: Dictionary) -> void:
	var s := sim.state
	var w: Dictionary = s.hunt[cid]
	var left := 0
	var mid := Vector2.ZERO
	for fid: int in h.fids:
		var f: Dictionary = s.foes.get(fid, {})
		if not f.is_empty() and f.act != "dead":
			left += 1
			mid += Vector2(f.x, f.y)
	w.left = left
	if left > 0:
		mid /= left
		w.x = mid.x
		w.y = mid.y
		if s.t < w.ends or sim.nearest(cid, mid, 22.0) != 0:
			return
		for fid: int in h.fids:           # nobody came: they wander off
			s.foes.erase(fid)
		h.next = s.t + 20.0
	else:
		var n := roundi(h.pay * BONUS)
		sim.pay(cid, n, "Pack beaten", true, Vector2(w.x, w.y))
		s.companies[cid]["hunts"] = int(s.companies[cid].get("hunts", 0)) + 1
		sim.emit_event({"kind": "hunt", "what": "clear", "cid": cid, "n": n + roundi(h.pay), "at": Vector2(w.x, w.y)})
		h.next = s.t + EVERY
	h.called = s.t
	h.fids = []
	s.hunt.erase(cid)


## What a creature is worth on top of its usual bounty, shared by who hurt it
static func paid(sim: Sim, fid: int) -> float:
	for h: Dictionary in sim.hid.get("hunt", {}).values():
		if fid in h.fids:
			return PAY[h.get("tier", 0)]
	return 1.0
