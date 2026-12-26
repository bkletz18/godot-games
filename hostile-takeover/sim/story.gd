class_name SimStory
extends RefCounted
## The four chapters: what a company has to do, which boss closes each one, and what that opens. The static questions work on a guest's state too.

const BOSSES: Array[String] = ["repo", "warden", "foreman", "board"]       # boss of chapter 1, 2, 3, 4
const LAST := 4
## Computer companies have no fighter: they move up when they are worth this much.
const AI_WORTH := [0.0, 15000.0, 30000.0, 60000.0]


static func chapter(state: Dictionary, cid: int) -> int:
	return clampi(int(state.companies[cid].get("chapter", 1)), 1, LAST)


## The goals of the chapter this company is in: [{"id","text","have","need","done"}]
static func progress(state: Dictionary, cid: int) -> Array:
	var out := []
	if not state.companies.has(cid):
		return out
	var c: Dictionary = state.companies[cid]
	for g: Dictionary in Defs.CHAPTERS[chapter(state, cid) - 1].goals:
		var n := 0.0
		match g.id:
			"weapon":
				n = 1.0 if c.get("items", []).size() > 0 or c.owned_gear.any(func(id: String) -> bool: return id != "pipe" and (Gear.WEAPONS.has(id) or Gear.GUNS.has(id))) else 0.0
			"worth":
				n = maxf(0.0, c.worth)
			"jobs":
				n = float(c.get("jobs", 0))
			_:
				n = 1.0 if SimGrowth.has_build(state, cid, g.id) else 0.0
		out.append({"id": g.id, "text": g.text, "have": mini(int(n), int(g.need)), "need": int(g.need), "done": n >= g.need})
	return out


static func ready(state: Dictionary, cid: int) -> bool:
	return progress(state, cid).all(func(g: Dictionary) -> bool: return g.done)


## "" = this company has come far enough for that boss, whatever it costs.
static func boss_open(state: Dictionary, cid: int, boss: String) -> String:
	var at := BOSSES.find(boss) + 1
	var now := chapter(state, cid)
	if at < now or boss in state.companies[cid].get("beaten", []):
		return ""
	if at > now:
		return "Beat %s first" % SimAnger.BOSSES[BOSSES[now - 1]].replace("The", "the")
	var left := progress(state, cid).filter(func(g: Dictionary) -> bool: return not g.done)
	return "" if left.is_empty() else "First: " + String(left[0].text).left(1).to_lower() + String(left[0].text).substr(1)


## "" = this company may build it, chapters aside.
static func build_open(state: Dictionary, cid: int, kind: String) -> String:
	var need: int = Defs.BUILD_CHAPTER.get(kind, 1)
	if Sim.together(state):               # no chapters there: the armory is open, the grand buildings come later
		return "" if need <= 2 else "Not in this venture yet"
	return "" if chapter(state, cid) >= need else "Opens in chapter %d, %s" % [need, Defs.CHAPTERS[need - 1].title]


## Once a second per company.
static func step(sim: Sim, cid: int) -> void:
	var c: Dictionary = sim.state.companies[cid]
	if c.ai:
		while c.chapter < LAST and c.worth >= AI_WORTH[c.chapter]:
			c.chapter += 1
		return
	if c.chapter > LAST or sim.hid.get("practice", false) or not ready(sim.state, cid):
		return
	var boss := BOSSES[c.chapter - 1]
	if boss in c.beaten:
		if c.chapter < LAST:           # already met on the way
			_open(sim, cid)
		return
	var told: Dictionary = sim.hid.get_or_add("told", {})
	if int(told.get(cid, 0)) < c.chapter:
		told[cid] = c.chapter
		SimMail.on(sim, cid, "goals_%d" % c.chapter)


## This company helped to kill a boss.
static func beat(sim: Sim, cid: int, boss: String) -> void:
	var c: Dictionary = sim.state.companies[cid]
	if boss not in c.beaten:
		c.beaten.append(boss)
	if boss == BOSSES[c.chapter - 1] and c.chapter < LAST and ready(sim.state, cid):
		_open(sim, cid)
	elif boss == "board" and not sim.hid.won:
		sim.hid.won = true
		sim.emit_event({"kind": "won", "cid": cid})
		sim.news("%s has beaten the Chairman and owns the board. Business goes on" % c.name)
		SimMail.on(sim, cid, "won")


static func _open(sim: Sim, cid: int) -> void:
	var c: Dictionary = sim.state.companies[cid]
	c.chapter += 1
	sim.emit_event({"kind": "chapter", "cid": cid, "chapter": c.chapter})
	sim.news("%s enters chapter %d: %s" % [c.name, c.chapter, Defs.CHAPTERS[c.chapter - 1].title])
	SimMail.on(sim, cid, "chapter_%d" % c.chapter)


## Where a company from an older save stands: nothing it could already build is taken away.
static func catch_up(state: Dictionary, cid: int) -> void:
	var c: Dictionary = state.companies[cid]
	c.beaten = []
	if int(c.bosses) >= 1:
		c.beaten = ["repo", "warden"]
	if int(c.bosses) >= 2:
		c.beaten.append("foreman")
	c.chapter = 1 + c.beaten.size()
	for b: Dictionary in state.builds.values():
		if b.cid == cid:
			c.chapter = maxi(c.chapter, Defs.BUILD_CHAPTER.get(b.kind, 1))
	if SimGrowth.has_build(state, cid, "factory"):
		c.chapter = maxi(c.chapter, 2)
	for i in c.chapter - 1:
		if BOSSES[i] not in c.beaten:
			c.beaten.append(BOSSES[i])
