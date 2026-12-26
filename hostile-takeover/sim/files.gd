extends RefCounted
## Company files: pages of the story that are also keys. MOST are hidden in a run and NEED of them open the Warden's siege, the last fight there is today.
## They belong to the whole company, can't be lost or sold. The ones past NEED each take a strength from the Warden (EDGES). No class_name, use Sim.Files. Shared games only.
## state.files {} (no lock: a lesson, versus) or {"found": [ids, oldest first], "free": an old save that had already come this far}
## Where they are: SOURCES. Nothing here knows the plan of a base, only its events, so a base can be rebuilt without touching this.
## A file whose place is gone (the strongbox of a depot that is taken) turns up at the next nest or with the next pack leader. Nests grow back and packs
## never end, so nobody can get stuck.
## The lock is one function, locked(). When another boss becomes the last one, it moves there.

const NEED := 3
const ALL := {
	"vault": {"title": "Minutes of a meeting", "sort": "Recording", "from": "The Chairman and Pam", "where": "In the ore depot. Take the depot",
		"text": "CHAIRMAN: Item four. If they win the hills, their shares are worth something. Then I would have to pay them.\nPAM: That is what the contract says, sir.\nCHAIRMAN: So we shut the portal the day before. Nobody can cash a share on the wrong side of a door.\nPAM: And the people?\nCHAIRMAN: What people?"},
	"box": {"title": "Payroll, final", "sort": "Memo", "from": "The Chairman's office", "where": "In the ore depot. Break the strongbox in the treasury",
		"text": "To Finance. Print no pay for the new company. The portal shuts before payday, and ink costs money. If anybody asks, the pay is in the post. If anybody asks where the post is, it is behind the portal."},
	"leader": {"title": "Terms of employment", "sort": "Memo", "from": "The Chairman's office", "where": "With a leader of creatures. Beat one",
		"text": "To the Warden of the Iron Hills. You will sleep. You will let nobody pass who has read less than three of our files, because they are only lost. Whoever has read three knows too much. Wake up for those.\nInitial every page.\n(Every page is initialled with a claw.)"},
	"nest": {"title": "Staff list, Harrow Mining", "sort": "Memo", "from": "Personnel", "where": "In a creature nest in the Iron Hills. Destroy one",
		"text": "The company before you. 41 staff. They reached the hills in spring, and the portal shut the same afternoon.\nStatus of all 41: left to pursue other opportunities.\nThe nest was lined with their name badges."},
	"nest2": {"title": "A message never sent", "sort": "Recording", "from": "Pam", "where": "In a creature nest in the Iron Hills. Destroy another",
		"text": "It's Pam. I was at the desk when he shut the portal on Harrow Mining. I had booked the room for it. He told me it was a drill, and I wrote down that it was a drill.\nIf you hear this, it is happening again. Take the hills. Then he has to open it, because then you own the side it opens from."}}
const MOST := 5                       # how many there are, for the words on the screen
## What the files past NEED do to the Warden: how many files -> which of his strengths is gone. Each is asked for in one place with has().
## "packs": nobody comes to help him (SimSiege._packs). "anchors": ANCHORS_LEFT rises in his last third instead of three, ANCHORS_BIG for a big team (SimSiege._raise)
const EDGES := {4: "packs", 5: "anchors"}
const EDGE_SAYS := {"packs": "No creatures will come to help the Warden", "anchors": "He raises fewer anchors now"}
const ANCHORS_LEFT := 1
const ANCHORS_BIG := 2                # for five or six players (SimSiege.big_team): two must still fall together, so they still have to split up
const BEST := 3                       # with all of them: the lowest tier of the weapon he drops, 3 = Legendary (SimAnger._loot)
const NESTS := ["nest", "nest2"]
const DEPOT := ["vault", "box"]
const SPOTS := {"depot": "in the ore depot", "nest": "in a nest", "leader": "with a leader of creatures"}
const TELL := 6.0                     # seconds between two times he shrugs a blow off with words


# ---------------------------------------------------------------- reading it. Everything here works on a guest's state

static func found(state: Dictionary) -> Array:
	return state.get("files", {}).get("found", [])


## Do the files matter in this game? Old saves that were past the lock still find them, for the story.
static func on(state: Dictionary) -> bool:
	return not state.get("files", {}).is_empty()


static func locked(state: Dictionary) -> bool:
	return on(state) and not state.files.get("free", false) and found(state).size() < NEED and state.get("siege", {}).is_empty() \
		and state.get("regions", {}).get(SimSiege.REGION, {}).get("held", "") == "boss"


## "" = the files don't stand in the way of the siege. With a player it also says where the nearest is.
static func why(state: Dictionary, pid := 0) -> String:
	if not locked(state):
		return ""
	var n := NEED - found(state).size()
	var line := "The lair is sealed. Find %d more company file%s" % [n, "" if n == 1 else "s"]
	var f: Dictionary = state.get("fighters", {}).get(pid, {})
	if f.has("x"):
		var me := Vector2(f.x, f.y)
		var x := nearest(state, Sim.firm(state, pid), me)
		if not x.is_empty():
			line += ". The nearest is %s, %d m away" % [SPOTS[x.what], roundi(me.distance_to(x.at))]
	return line


## Has the company taken this strength from the Warden? Asked while the siege runs, so a file found in the middle of one counts at once.
static func has(state: Dictionary, edge: String) -> bool:
	return on(state) and EDGES.values().has(edge) and found(state).size() >= int(EDGES.find_key(edge))


static func whole(state: Dictionary) -> bool:
	return on(state) and found(state).size() >= MOST


## What the team has gained and what the next file would add, once the lair is open. For the files page.
static func edge_line(state: Dictionary) -> String:
	var n := found(state).size()
	if state.get("regions", {}).get(SimSiege.REGION, {}).get("held", "") != "boss":
		return "You have the whole story." if n >= MOST else "The Warden is gone. The other files are only for the story."
	if n >= MOST:
		return "You have them all. No creatures help the Warden, he raises fewer anchors, and he drops a Legendary weapon."
	if has(state, "packs"):
		return "No creatures will help the Warden. The fifth file leaves him fewer anchors, and he drops a Legendary weapon."
	return "The way to the Warden is open. A fourth file keeps his creatures away. A fifth leaves him fewer anchors, and he drops a Legendary weapon."


## "Company files 1 of 3" while they are a key, "Company files 4 of 5" after that.
static func count(state: Dictionary) -> String:
	return "Company files %d of %d" % [found(state).size(), NEED if locked(state) else MOST]


## Nests of the hills that stand, {id: Vector2}. all: also those that will grow back
static func _nests(state: Dictionary, all := false) -> Dictionary:
	var out := {}
	for id: int in state.get("nests", {}):
		var n: Dictionary = state.nests[id]
		var at := Vector2(n.x, n.y)
		if not n.get("gone", false) and (all or n.hp > 0.0) and SimSiege._in_region(at):
			out[id] = at
	return out


## Its own place is gone, so another source hands it over.
static func moved(state: Dictionary, id: String) -> bool:
	if id == "vault" and Sim.Spoils.owes(state, "file"):
		return false
	if id in DEPOT:
		return not Sim.Raid.stands(state)
	return id in NESTS and _nests(state, true).is_empty()


## Where this one can be found now, in words.
static func where(state: Dictionary, id: String) -> String:
	if id == "vault" and Sim.Spoils.owes(state, "file"):
		return "In the vault of the ore depot. Pam opens it once the counterattack is over"
	if not moved(state, id):
		return ALL[id].where
	return "With the next leader of creatures" if _nests(state, true).is_empty() else "It was moved. Destroy a nest in the hills or beat a leader of creatures"


## Spots that hold a file nobody has found: [{"at": Vector2, "what": "depot" | "nest" | "leader"}]. A leader only while its pack is out.
static func spots(state: Dictionary, cid: int) -> Array:
	var out := []
	var left := ALL.keys().filter(func(id: String) -> bool: return not id in found(state))
	if not on(state) or left.is_empty():
		return out
	if left.any(func(id: String) -> bool: return id in DEPOT) and Sim.Raid.stands(state):
		out.append({"at": Sim.Raid.middle(state), "what": "depot"})
	var stray: bool = left.any(func(id: String) -> bool: return moved(state, id))
	if stray or left.any(func(id: String) -> bool: return id in NESTS):
		for at: Vector2 in _nests(state).values():
			out.append({"at": at, "what": "nest"})
	var pack: Dictionary = state.get("hunt", {}).get(cid, {})
	if (stray or "leader" in left) and pack.has("lead"):
		out.append({"at": Vector2(pack.x, pack.y), "what": "leader"})
	return out


## The nearest of them to a spot, {} when there is none.
static func nearest(state: Dictionary, cid: int, from: Vector2) -> Dictionary:
	var best := {}
	for x: Dictionary in spots(state, cid):
		if best.is_empty() or from.distance_squared_to(x.at) < from.distance_squared_to(best.at):
			best = x
	return best


# ---------------------------------------------------------------- the host's part

static func begin(sim: Sim) -> void:
	sim.state["files"] = {"found": [], "free": false}


## The lock is off for good: a lesson's siege, a test, an old save that had come this far.
static func open(sim: Sim) -> void:
	if on(sim.state):
		sim.state.files.free = true


## After a load, once the depot and the siege are settled. A save from before the files is never locked out of what it had begun.
static func loaded(sim: Sim) -> void:
	var s := sim.state
	if s.get("files") is Dictionary:
		return
	begin(sim)
	var r: Dictionary = s.regions.get(SimSiege.REGION, {})
	var past: bool = r.get("held", "") != "boss" or int(r.get("fails", 0)) > 0 or int(r.get("camps", 0)) > 0 or not SimSiege.waiting(s).is_empty() or not s.siege.is_empty() \
		or Sim.Raid.base(s).get("free", false) or s.builds.values().any(func(b: Dictionary) -> bool: return b.kind == "camp")
	s.files.free = past
	if Sim.Raid.ours(s):                  # they have been through it already
		s.files.found.append("vault")


## This file is the company's now. False when it had it, or when this game has no files. Any part of the game may call it.
static func find(sim: Sim, id: String, pid: int, at: Vector2) -> bool:
	var s := sim.state
	if not on(s) or not ALL.has(id) or id in found(s) or sim.hid.get("practice", false):
		return false
	var was := locked(s)
	s.files.found = found(s) + [id]
	var opens := was and not locked(s)
	var edge := String(EDGES.get(found(s).size(), "")) if s.get("regions", {}).get(SimSiege.REGION, {}).get("held", "") == "boss" else ""
	var cid := SimSiege._cid(sim)
	sim.news("%s found a company file: %s" % [s.companies[cid].name, ALL[id].title])
	sim.emit_event({"kind": "file", "what": "found", "id": id, "n": found(s).size(), "opens": opens, "count": count(s), "locked": locked(s), "pid": pid, "cid": cid, "at": at, "edge": edge, "text": EDGE_SAYS.get(edge, ALL[id].title)})
	return true


## The first of these that nobody has, else one whose own place is gone.
static func _give(sim: Sim, ids: Array, pid: int, at: Vector2) -> void:
	for id: String in ids:
		if find(sim, id, pid, at):
			return
	for id: String in ALL:
		if moved(sim.state, id) and find(sim, id, pid, at):
			return


## Whoever did most of it.
static func _top(dealt: Dictionary) -> int:
	var top := 0
	for id: int in dealt:
		if id > 0 and (top == 0 or float(dealt[id]) > float(dealt[top])):
			top = id
	return top


## Every event passes here (Sim.emit_event).
static func saw(sim: Sim, e: Dictionary) -> void:
	var s := sim.state
	if not on(s) or sim.hid.get("practice", false):
		return
	match String(e.get("kind", "")):
		"base":
			if e.what == "broken" and e.get("of", "") == "crate":
				find(sim, "box", int(e.get("pid", 0)), e.get("at", Vector2.ZERO))
			elif e.what == "rest" and e.get("part", "") == "file":
				find(sim, "vault", int(e.get("pid", 0)), e.get("at", Vector2.ZERO))
		"nest":
			if e.what == "dead" and SimSiege._in_region(e.at):
				_give(sim, NESTS, _top(e.get("by", {})), e.at)
		"foe_dead":
			if s.foes.get(int(e.get("fid", 0)), {}).has("lead"):
				_give(sim, ["leader"], _top(e.get("dealt", {})), e.at)
		"foe_hit":
			var pid: Variant = e.get("pid", 0)
			if pid is int and pid > 0 and int(e.fid) == int(s.regions.get(SimSiege.REGION, {}).get("fid", 0)) and locked(s) and s.t - float(sim.hid.get("file_told", -TELL)) >= TELL:
				sim.hid["file_told"] = s.t
				sim.emit_event({"kind": "file", "what": "sealed", "pid": pid, "cid": Sim.firm(s, pid), "at": e.at, "text": why(s, pid)})
