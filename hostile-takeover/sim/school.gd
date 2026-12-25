extends RefCounted
## The rules' side of a lesson (ui/lessons.gd): a small game of its own that is never saved, with what the lesson needs already in hand.
## No class_name on purpose: a new global name needs the project to be imported again.
## Everything here runs on the host, and a lesson is always played alone, so it may write to the state the way the rules do.
## state.school: the lesson's id while one runs. Two marks on a creature belong here too: "still" (it only stands there) and
## "only" [moves] (it uses nothing else). Foes reads both.

const SEED := 57                       # one land for every lesson: open ground beside headquarters, soil under it and ore next door
const NEVER := 1.0e12
const CASH := 40000.0                  # nobody waits for money in a lesson
const FULL := 400                      # of a good, when a lesson hands goods out


## A fresh lesson. What the first minutes of a real game bring by themselves stays away: the goal card, packs, letters.
static func begin(sim: Sim, id: String) -> void:
	var s := sim.state
	s["school"] = id
	s["guide_gift"] = true                # the free factory belongs to a real game
	s["bases"] = {}                       # no lesson raids the ore depot yet, and the siege lesson needs its ground for the camp
	sim._road_new = true
	hold(sim)


## Every so often: keeps packs and letters from turning up by themselves. A pack that was called is still looked after.
static func hold(sim: Sim) -> void:
	var s := sim.state
	for cid: int in s.companies:
		var h: Dictionary = sim.hid.get_or_add("hunt", {}).get_or_add(cid, {"fids": [], "next": NEVER, "called": -99.0})
		h.next = NEVER
		var post: Dictionary = SimMail._box(sim, cid)
		if s.school != "money":
			post.next = NEVER
	s.graves.clear()                      # falling costs nothing here


static func on(state: Dictionary) -> bool:
	return String(state.get("school", "")) != ""


# ---------------------------------------------------------------- what the lesson hands out

static func cash(sim: Sim, cid: int, n := CASH) -> void:
	sim.state.companies[cid].cash = maxf(sim.state.companies[cid].cash, n)


## goods: {id: how many at least}
static func stock(sim: Sim, cid: int, goods: Dictionary) -> void:
	var have: Dictionary = sim.state.companies[cid].stock
	for g: String in goods:
		have[g] = maxi(int(have.get(g, 0)), int(goods[g]))


## Puts up what these steps of the start guide ask for, the way a player would: buying land, then building on the best spot.
static func base(sim: Sim, pid: int, steps: Array) -> void:
	var cid := Sim.firm(sim.state, pid)
	cash(sim, cid)
	stock(sim, cid, {"steel": 60})
	for id: String in steps:
		for i in 20:                      # land, a generator or the building itself: one thing at a time
			sim._refresh(cid)
			var k := Guide.look(sim.state, sim.world, cid, pid)
			if Guide.done(k, id):
				break
			var g := Guide.todo(k, id)
			var ok := false
			if g.get("pick", "") == "claim":
				ok = sim.command(pid, "claim", {"cx": g.plot.x, "cy": g.plot.y}) == ""
			elif id == "tractor":
				ok = sim.command(pid, "machine", {}) == ""
			elif g.has("pick"):
				ok = put(sim, pid, String(g.pick), _ore(String(g.get("place", ""))))
			if not ok:
				break
	sim._refresh(cid)


static func _ore(place: String) -> String:
	return "iron_ore" if place.contains("iron") else "coal" if place.contains("coal") else ""


## Builds one of these on the best free spot. ore: what a drill has to dig there.
static func put(sim: Sim, pid: int, kind: String, ore := "") -> bool:
	var cid := Sim.firm(sim.state, pid)
	var k := Guide.look(sim.state, sim.world, cid, pid)
	var top := {}
	for h: Dictionary in Checks.help_cells(sim.state, sim.world, cid, kind):
		if not h.has("land") and (ore == "" or Guide.under(k, h.x, h.y) == ore) and (top.is_empty() or h.good > top.good):
			top = h
	return not top.is_empty() and sim.command(pid, "build", {"kind": kind, "x": top.x, "y": top.y}) == ""


# ---------------------------------------------------------------- open ground

static func hard(sim: Sim, at: Vector2) -> bool:
	var c := Vector2i((at / Defs.CELL).floor())
	return sim.world.blocked(c.x, c.y) or sim.world.steep(c.x, c.y) or sim.world.water(c.x, c.y) or sim.build_at(c.x, c.y) != 0


## The middle of the widest open ground between near and far metres from a place. Never on top of what is built there.
static func open(sim: Sim, from: Vector2, near: float, far: float, room := 12.0) -> Vector2:
	var best := from
	var most := -1.0
	var r := near
	while r <= far:
		for i in 24:
			var p := from + Vector2.from_angle(i * TAU / 24.0) * r
			var free := 0.0
			while free < room and not hard(sim, p):
				var ok := true
				for j in 16:
					if hard(sim, p + Vector2.from_angle(j * TAU / 16.0) * (free + 1.5)):
						ok = false
						break
				if not ok:
					break
				free += 1.5
			if free > most:
				most = free
				best = p
		if most >= room:
			break
		r += 2.0
	return best


## A free spot about that far from somebody, on the side dir points to when there is room.
static func beside(sim: Sim, at: Vector2, dir: float, far: float) -> Vector2:
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3, PI]:
		var p := at + Vector2.from_angle(dir + turn) * far
		var clear := true
		for step in 4:                    # nothing solid on the way either
			clear = clear and not hard(sim, at.lerp(p, (step + 1) / 4.0))
		if clear:
			return p
	return at + Vector2.from_angle(dir) * 2.0


## A creature for a lesson. how: "still" it only stands there, "only" [moves], "hp" times its usual health, "elite", "lead" the move it carries
static func foe(sim: Sim, pid: int, kind: String, at: Vector2, how := {}) -> int:
	sim.need_foes()
	var fid: int = sim.foes.spawn(kind, at, 0)
	if fid == 0:
		return 0
	var f: Dictionary = sim.state.foes[fid]
	if how.has("lead"):
		sim.foes.make_leader(fid, String(how.lead))
	if how.has("hp"):
		f.max *= float(how.hp)
		f.hp = f.max
	for key: String in ["still", "only"]:
		if how.has(key):
			f[key] = how[key]
	f.dealt[pid] = 0.0                    # it knows who it came for
	return fid


static func clear(sim: Sim, fids: Array) -> void:
	for fid: int in fids:
		sim.state.foes.erase(fid)


# ---------------------------------------------------------------- places

## The nearest crate that is still shut, or nest that still stands. tier 0: any. {} when there is none
static func nearest(sim: Sim, what: String, from: Vector2, tier := 0) -> Dictionary:
	var out := {}
	var least := INF
	var all: Dictionary = sim.state.caches if what == "cache" else sim.state.nests
	for id: int in all:
		var x: Dictionary = all[id]
		if (what == "cache" and x.open) or (what == "nest" and (x.hp <= 0.0 or tier != 0 and int(x.tier) != tier)):
			continue
		var at := Vector2(x.x, x.y)
		if at.distance_to(from) < least:
			least = at.distance_to(from)
			out = {"id": id, "at": at}
	return out


## A Warden for a lesson: enough health to see how he changes, not enough to need an army
static func soften(sim: Sim, hp: float, anchor_hp: float) -> void:
	var g: Dictionary = sim.state.get("siege", {})
	var f: Variant = sim.state.foes.get(int(sim.state.regions.get(SimSiege.REGION, {}).get("fid", 0)))
	if f is Dictionary and float(f.max) > hp:
		var part: float = float(f.hp) / float(f.max)
		f["tough"] = float(f.get("tough", 1.0)) * hp / float(f.max)
		f.max = hp
		f.hp = hp * part
		if not g.is_empty():
			g.max = hp
			g.hp = f.hp
	for a: Dictionary in g.get("anchors", []):
		if float(a.hp) > anchor_hp:
			a.hp = anchor_hp
			a.max = anchor_hp
