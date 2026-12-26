extends RefCounted
## Repair crews at the ore depot: while a spawner stands, two workers walk out and rebuild one broken wall or gun. No class_name, use Sim.Mend.
## A worker walks to the breach and works. It leaves you alone until you hit it. A worker that was hit fights and never goes back to work.
## Everything here is the host's own, in hid.raid: "fell" {part: when}, "fix" {} or {"i","at","left","seen"}, "fix_at": no crew before.

const AFTER := 75.0                   # seconds a wall or gun lies broken before a crew comes for it. Only counted by the clock, people have to be near
const AGAIN := 30.0                   # between the end of one crew and the next
const MOST := 3                       # crews in one raid: the rest of what is broken stays so (5.17)
const WORK := 10.0                    # seconds of work for one worker. Two of them take half of that
const REACH := 3.5                    # metres from their spot at which they work
const BACK := 0.6                     # of its health a rebuilt part has
const CREW := ["thug", "thug"]


## Something of the depot's just broke.
static func fell(sim: Sim, h: Dictionary, i: int) -> void:
	h.get_or_add("fell", {})[i] = sim.state.t


## Ten times a second while somebody is near the depot. at: spawners send, breaches are mended.
static func step(sim: Sim, b: Dictionary, h: Dictionary, dt: float) -> void:
	var t: float = sim.state.t
	var fix: Dictionary = h.get_or_add("fix", {})
	if fix.is_empty():
		_call(sim, b, h, t)
		return
	var on := 0
	var alive := 0
	for x: Array in h.fids:
		var f = sim.state.foes.get(x[0])
		if x[1] != "m" or f == null or not works(f):
			continue
		alive += 1
		on += 1 if Vector2(f.x, f.y).distance_to(fix.at) <= REACH else 0
	if alive == 0 or Sim.Raid.alive(b, int(fix.i)) or Sim.Raid.left(b).spawner == 0:
		_over(sim, h, t)
		if alive == 0:
			sim.emit_event({"kind": "base", "what": "mend_off", "part": int(fix.i), "at": fix.at, "text": "The repair crew is stopped"})
		return
	if on > 0 and not fix.seen:
		fix.seen = true
		sim.emit_event({"kind": "base", "what": "mend_on", "part": int(fix.i), "at": Sim.Raid.at_of(b, int(fix.i)), "t": WORK / on, "text": "They are rebuilding a %s" % Sim.Raid.kind(int(fix.i))})
	if on == 0 or _stands_in(sim, b, int(fix.i)):      # nobody is walled in
		return
	fix.left -= dt * on
	if fix.left <= 0.0:
		var i := int(fix.i)
		b.hp[i] = Sim.Raid.HP[Sim.Raid.kind(i)] * BACK
		b.v = int(b.v) + 1
		h.fell.erase(i)
		sim._road_new = true
		_over(sim, h, t)
		sim.emit_event({"kind": "base", "what": "mended", "part": i, "at": Sim.Raid.at_of(b, i), "text": "They rebuilt a %s" % Sim.Raid.kind(i)})


## Does this creature still do its job? Foes asks too: then it looks for nobody to fight.
static func works(f: Dictionary) -> bool:
	return f.has("job") and f.act != "dead" and f.hp >= f.max


static func _over(sim: Sim, h: Dictionary, t: float) -> void:
	h.fix = {}
	h["fix_at"] = t + AGAIN
	for x: Array in h.fids:               # they are done working and fight like the others
		if x[1] == "m" and sim.state.foes.has(x[0]):
			sim.state.foes[x[0]].erase("job")


static func _call(sim: Sim, b: Dictionary, h: Dictionary, t: float) -> void:
	if int(h.get("crews", 0)) >= MOST or t < float(h.get("fix_at", 0.0)) or sim.state.foes.size() > 60 or h.fids.any(func(x: Array) -> bool: return x[1] == "m"):
		return
	var pick := -1
	var first := INF
	for i: int in h.get("fell", {}):
		if not Sim.Raid.alive(b, i) and t - float(h.fell[i]) >= AFTER and float(h.fell[i]) < first:
			first = h.fell[i]
			pick = i
	if pick < 0:
		return
	var at := _beside(sim, b, pick)
	var from := -1
	for i in Sim.Raid.PARTS.size():
		if Sim.Raid.kind(i) == "spawner" and Sim.Raid.alive(b, i) and (from < 0 or Sim.Raid.at_of(b, i).distance_to(at) < Sim.Raid.at_of(b, from).distance_to(at)):
			from = i
	if at == Vector2.INF or from < 0:
		h.fell.erase(pick)
		return
	var out: Vector2 = Sim.Raid.beside(b, from)
	var n := 0
	for k in CREW.size():
		var fid: int = Sim.Raid._send(sim, h, CREW[k], out + Vector2(k * 1.4, 0), "m", 0)
		if fid != 0:
			var f: Dictionary = sim.state.foes[fid]
			f["job"] = true
			f["xp"] = Sim.Raid.LATER
			f.home = at
			n += 1
	if n > 0:
		h["crews"] = int(h.get("crews", 0)) + 1
		h.fix = {"i": pick, "at": at, "left": WORK, "seen": false}
		sim.emit_event({"kind": "base", "what": "mend", "part": pick, "at": out, "to": at, "text": "A repair crew is out for the broken %s" % Sim.Raid.kind(pick)})


## The free cell beside a part from where it is mended, inside the walls and nearest to the middle.
static func _beside(sim: Sim, b: Dictionary, i: int) -> Vector2:
	var c: Rect2i = Sim.Raid.cells(b, i)
	var mid := Sim.Raid.middle(sim.state)
	var box := Sim.Raid.ground(b)
	var best := Vector2.INF
	for q: Vector2i in Checks.rim(c.position.x, c.position.y, c.size):
		var at := (Vector2(q) + Vector2.ONE * 0.5) * Defs.CELL
		if box.has_point(at) and not sim.world.blocked(q.x, q.y) and Sim.Raid.solid(sim.state, q) < 0 and (best == Vector2.INF or at.distance_to(mid) < best.distance_to(mid)):
			best = at
	return best


static func _stands_in(sim: Sim, b: Dictionary, i: int) -> bool:
	var r: Rect2 = Sim.Raid.rect(b, i).grow(0.5)
	return sim.state.fighters.keys().any(func(pid: int) -> bool: return r.has_point(sim.where(pid)))
