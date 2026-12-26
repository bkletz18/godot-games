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
const CALL_LINES := ["", "Called again so soon, these teach half", "Creatures you call teach nothing more for now"]
const OFF_ARENA := 10.0               # metres outside a lair's arena (Foes.ARENA) where no pack gathers
const ARENA := 34.0                   # the same number as Foes.ARENA, for a game without the fighting code
const BRUTE_PACK := {"brute": 1, "crawler": 2}      # together, the first pack after the guide: one brute, to try the Takeover on before the siege
const BRUTE_LINE := "A brute leads this group. Break its balance, then take it over"
## Leaders (5.9, together only): one pack in LEAD_OF, somewhere in each row of that many, so there is never a long wait. The packs of the guide have none
const Specials := preload("res://combat/specials.gd")
const LEAD_OF := 4
const LEAD_PAY := 2.0                 # times the bounty of others of its kind
const LEAD_CROWD := 0.5               # more health for each further player at the table
const SHARE := 0.1                    # of the damage to a leader: from here up you get its move too
const SLOT_FAR := "You change moves at headquarters or the siege camp"
const PACKS := [
	[{"crawler": 3}, {"crawler": 2, "spitter": 1}, {"crawler": 4}],
	[{"crawler": 3, "stalker": 1}, {"spitter": 2, "crawler": 3}, {"brute": 1, "crawler": 2}],
	[{"brute": 1, "needler": 1, "stalker": 1}, {"bulwark": 1, "stalker": 2}, {"brute": 2, "spitter": 2}],
	[{"bulwark": 1, "needler": 2, "stalker": 1}, {"brute": 2, "stalker": 2}, {"bulwark": 2, "needler": 2}],
	[{"bulwark": 1, "needler": 2, "stalker": 2}, {"brute": 2, "stalker": 3}, {"bulwark": 2, "needler": 2, "spitter": 1}]]

## 5.10, together only: what the first two rows are there. Three packs in four have somebody who shoots from the back
const MIXED := [
	[{"crawler": 3}, {"crawler": 2, "spitter": 1}, {"crawler": 3, "spitter": 1}, {"crawler": 2, "needler": 1}],
	[{"crawler": 3, "stalker": 1}, {"spitter": 2, "crawler": 3}, {"brute": 1, "crawler": 1, "spitter": 1}, {"needler": 1, "crawler": 3}]]
const BACK := 5.0                     # metres behind the middle of their pack that the shooters stand, seen from whoever it came for
const FRONT := 1.0                    # and the others in front of it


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
	return at if at != Vector2.INF and not World.off_land(at) and _region(at) != Checks.HOME and _region(at) != "" else sim.hq_pos(cid)


static func _region(at: Vector2) -> String:
	return Defs.region_at(Vector2i((at / Defs.CELL).floor())).get("id", "")


## "" = a pack could come now
static func can_call(state: Dictionary, cid: int) -> String:
	if state.hunt.has(cid):
		return "Beat the creatures you called first. Follow the marker"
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
		return "You can call again in %d seconds" % ceili(wait)
	if SimRift.inside(sim.state, pid):
		return "Not in here"
	var from := sim.where(pid if pid != 0 else cid)
	if from == Vector2.INF:
		from = sim.hq_pos(cid)
	return "" if _send(sim, cid, h, from, 11.0, 17.0, pid if pid != 0 else cid) else "No room for creatures here. Try more open ground"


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
	var packs: Array = MIXED[tier] if Sim.together(s) and tier < MIXED.size() else PACKS[tier]
	var easy: bool = h.get("sent", 0) == 0 and not (Sim.together(s) and s.get("guide_done", false))      # a loaded game counts from nought again, but its guide is long over
	var pack: Dictionary = packs[0] if easy else packs[int(sim.rnd(0, packs.size())) % packs.size()]      # the first one is always an easy one
	var brute: bool = Sim.together(s) and s.get("guide_done", false) and not s.companies[cid].get("brute_met", false)
	if brute:
		pack = BRUTE_PACK
	elif Sim.Work.has(s, "night"):       # the work order: somebody more who shoots
		pack = pack.duplicate()
		pack["spitter"] = int(pack.get("spitter", 0)) + 1
	var lead := "" if brute else _leader(sim, cid)
	if lead != "":                        # it takes the place of the toughest one
		pack = pack.duplicate()
		var top := ""
		for kind: String in pack:
			if tier < MIXED.size() and _shoots(kind):
				continue                  # an early pack keeps its shooter
			if top == "" or SimAnger.BOUNTY.get(kind, 0) > SimAnger.BOUNTY.get(top, 0):
				top = kind
		pack[top] -= 1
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
	var ways := _ways(sim, cid, at, from, by) if Sim.together(s) else []
	var share := call_share(sim, cid) if by != 0 and Sim.together(s) else 1.0
	var crowd := sim.present() if Sim.together(s) else 1      # a shared company's pack is sized for everyone at the table: half as many again for each
	for kind: String in pack:
		for i: int in pack[kind] + (pack[kind] * (crowd - 1) + 1) / 2:
			var off := Vector2.from_angle(sim.rnd(0, TAU)) * sim.rnd(0.5, 2.5)
			if not ways.is_empty():       # shooters at the back, a little apart, the others in front of them
				off = ways[1] + ways[0].orthogonal() * off.y * 0.8 if _shoots(kind) else ways[0] * FRONT + off
			var fid: int = sim.foes.spawn(kind, SimAnger._free(sim, at + off), 0)
			if fid != 0:
				fids.append(fid)
				pay += SimAnger.BOUNTY.get(kind, 10) * PAY[tier]
				if share < 1.0:
					s.foes[fid]["xp"] = share
				if by != 0 and Sim.together(s):
					s.foes[fid].dealt[by] = 0.0      # a called pack comes to whoever called it
	var boss := 0
	if lead != "":
		boss = sim.foes.spawn(Specials.LEADERS[lead].foe, SimAnger._free(sim, at + (ways[1] if _shoots(Specials.LEADERS[lead].foe) else Vector2.ZERO)), 0)
	if boss != 0:
		var f: Dictionary = s.foes[boss]
		sim.foes.make_leader(boss, lead, 1.0 + LEAD_CROWD * (crowd - 1))
		fids.append(boss)
		pay += SimAnger.BOUNTY.get(f.kind, 10) * PAY[tier] * LEAD_PAY
		f["xp"] = share if _wanted(s, cid, lead) else 0.0      # everybody has its move: only cash from now on
		if by != 0:
			f.dealt[by] = 0.0
	if fids.is_empty():
		return false
	h.fids = fids
	h.pay = pay
	h.tier = tier
	h.sent = h.get("sent", 0) + 1
	s.hunt[cid] = {"x": at.x, "y": at.y, "left": fids.size(), "all": fids.size(), "pay": roundi(pay * (1.0 + BONUS)), "ends": s.t + STAYS, "xp": share}
	if lead != "" or not brute and Sim.together(s) and s.get("guide_done", false):
		_dealt_card(sim, cid)
	if boss != 0:
		s.hunt[cid]["lead"] = lead        # the marker and the maps read it
		s.hunt[cid]["lead_fid"] = boss
	var e := {"kind": "hunt", "what": "start", "cid": cid, "n": s.hunt[cid].pay, "at": at, "xp": share, "called": by != 0}
	if brute:
		s.companies[cid]["brute_met"] = true
		e["brute"] = true
		e["text"] = BRUTE_LINE
		sim.news(BRUTE_LINE)
	if boss != 0:
		e["lead"] = lead
		e["text"] = "%s leads this group. It carries %s" % [Specials.carrier(lead), Specials.title(lead)]
		sim.news(e.text)
	if by != 0 and Sim.together(s):
		var calls: Array = sim.hid.get_or_add("hunt_calls", {}).get_or_add(cid, [])
		calls.append(s.t)
		while calls.size() > 8:
			calls.pop_front()
		var line: String = CALL_LINES[CALL_XP.find(share)] if CALL_XP.has(share) else ""
		if line != "" and not brute and boss == 0:
			e["text"] = line
			sim.news(line)
	sim.emit_event(e)
	return true


static func _shoots(kind: String) -> bool:
	return Attacks.FOES.get(kind, {}).get("ranged", false)


## [the way from a pack at this place to whoever it came for, where its back is from there]. By itself it comes for the nearest of the company, else for headquarters
static func _ways(sim: Sim, cid: int, at: Vector2, from: Vector2, by: int) -> Array:
	var goal := from
	if by == 0:
		var near := 60.0
		for pid: int in Sim.crew(sim.state, cid):
			var p := sim.where(pid)
			if p != Vector2.INF and p.distance_to(at) < near:
				near = p.distance_to(at)
				goal = p
	var way := at.direction_to(goal)
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0]:      # straight behind, or a bit to the side when a rock or a house is there
		if _fine(sim, at - way.rotated(turn) * BACK):
			return [way, -way.rotated(turn) * BACK]
	return [way, -way * BACK]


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
	if w.has("lead") and s.foes.get(int(w.get("lead_fid", 0)), {}).get("act", "dead") == "dead":
		w.erase("lead")                   # the leader is down: the rest is a plain pack
		w.erase("lead_fid")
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
		sim.pay(cid, n, "Group beaten", true, Vector2(w.x, w.y))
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
			return PAY[h.get("tier", 0)] * (LEAD_PAY if sim.state.foes.get(fid, {}).has("lead") else 1.0)
	return 1.0


# ---------------------------------------------------------------- leaders and the moves they carry (5.9)

## The move the leader of this pack carries, "" for a pack without one
static func _leader(sim: Sim, cid: int) -> String:
	var s := sim.state
	if not Sim.together(s) or not s.get("guide_done", false):
		return ""
	var card: Array = sim.hid.get_or_add("hunt_lead", {}).get_or_add(cid, [0, int(sim.rnd(0, _row(sim))) % _row(sim)])      # [packs of this row so far, which of them has the leader]
	return _pick_move(sim, cid) if int(card[0]) == int(card[1]) else ""


## How many packs a row has, with one leader in it: half as many on the night shift
static func _row(sim: Sim) -> int:
	return LEAD_OF / 2 if Sim.Work.has(sim.state, "night") else LEAD_OF


## This pack has come: on to the next one of the row, or a new row
static func _dealt_card(sim: Sim, cid: int) -> void:
	var all: Dictionary = sim.hid.get_or_add("hunt_lead", {})
	var card: Array = all.get(cid, [0, 0])
	card[0] = int(card[0]) + 1
	if int(card[0]) >= _row(sim):
		card = [0, int(sim.rnd(0, _row(sim))) % _row(sim)]
	all[cid] = card


## Is there somebody at the table who does not own this move yet?
static func _wanted(state: Dictionary, cid: int, move: String) -> bool:
	return Sim.crew(state, cid).any(func(pid: int) -> bool: return not Specials.owns(state.players[pid], move))


## First a move that somebody lacks and that is their own class's, then any that somebody lacks, then any
static func _pick_move(sim: Sim, cid: int) -> String:
	var s := sim.state
	var own := []
	var lack := []
	for move: String in Specials.LEADERS:
		for pid: int in Sim.crew(s, cid):
			if Specials.owns(s.players[pid], move):
				continue
			if not move in lack:
				lack.append(move)
			if Gear.klass_of(s.players[pid]) == Specials.MOVES[move].klass and not move in own:
				own.append(move)
	var from: Array = own if not own.is_empty() else (lack if not lack.is_empty() else Specials.LEADERS.keys())
	return from[int(sim.rnd(0, from.size())) % from.size()]


## A special move this player does not own yet, one of their own class's first. "" = they have them all
static func lacks(p: Dictionary) -> String:
	var out := ""
	for move: String in Specials.LEADERS:
		if not Specials.owns(p, move) and (out == "" or Specials.MOVES[move].klass == Gear.klass_of(p) and Specials.MOVES[out].klass != Gear.klass_of(p)):
			out = move
	return out


static func teach(sim: Sim, pid: int, move: String, at: Vector2) -> void:
	var p: Dictionary = sim.state.players[pid]
	if not p.get("moves") is Array:
		Specials.settle(p)
	p.moves.append(move)
	sim.emit_event({"kind": "special", "what": "won", "pid": pid, "cid": Sim.firm(sim.state, pid), "id": move, "at": at,
		"text": "%s is yours. Put it on at headquarters" % Specials.title(move)})


## Every event passes here (Sim.emit_event). A leader is dead: its move goes to whoever fought it and does not own it yet
static func saw(sim: Sim, e: Dictionary) -> void:
	if e.get("kind") != "foe_dead" or sim.hid.get("practice", false):
		return
	var move := String(sim.state.foes.get(e.get("fid", 0), {}).get("lead", ""))
	if not Specials.LEADERS.has(move) or not Sim.together(sim.state):
		return
	var dealt: Dictionary = e.get("dealt", {})
	var sum := 0.0
	var top := 0                          # whoever did most of all players always counts, however much the towers did
	for id: int in dealt:
		sum += float(dealt[id])
		if id > 0 and float(dealt[id]) > 0.0 and (top == 0 or float(dealt[id]) > float(dealt[top])):
			top = id
	for id: int in dealt:
		if id <= 0 or not sim.state.players.has(id) or float(dealt[id]) <= 0.0 or (id != top and float(dealt[id]) < sum * SHARE - 0.001):
			continue
		var p: Dictionary = sim.state.players[id]
		if Specials.owns(p, move):
			continue
		teach(sim, id, move, e.get("at", Vector2.INF))
		sim.news("%s won %s from the %s" % [sim.who(id), Specials.title(move), Specials.carrier(move)])


## "" when this player may change moves where they stand. Works on a guest's copy
static func can_slot(state: Dictionary, pid: int, practice := false) -> String:
	if practice:
		return ""
	var f: Variant = state.get("fighters", {}).get(pid)
	if not f is Dictionary or f.get("down", false):
		return SLOT_FAR
	var cid := Sim.firm(state, pid)
	for b: Dictionary in state.get("builds", {}).values():
		if (b.kind == "hq" or b.kind == "camp") and int(b.cid) == cid and Vector2(f.x, f.y).distance_to(Sim.build_pos(b)) <= SimSiege.KIT_REACH:
			return ""
	return SLOT_FAR


## The command special_set {on: weapon or gun id, id: move id}: free, at headquarters or the siege camp. Only a move this player owns
static func slot(sim: Sim, pid: int, on: String, move: String) -> String:
	var s := sim.state
	if not Sim.together(s):
		return "Not in this mode"
	if not Specials.MOVES.has(move):
		return "There is no such move"
	var p: Dictionary = s.players[pid]
	if not Specials.owns(p, move):
		return "Beat the %s to win that move" % Specials.carrier(move)
	if not Specials.fits(move, on):
		return "That move does not go on this"
	var no := can_slot(s, pid, sim.hid.get("practice", false))
	if no != "":
		return no
	if not p.get("move_on") is Dictionary:
		Specials.settle(p)
	if Specials.is_first(move):
		p.move_on.erase(on)
	else:
		p.move_on[on] = move
	sim.emit_event({"kind": "special", "what": "set", "pid": pid, "cid": Sim.firm(s, pid), "id": move, "on": on, "at": sim.where(pid)})
	return ""
