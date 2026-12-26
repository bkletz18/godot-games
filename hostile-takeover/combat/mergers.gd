extends RefCounted
## Merger ultimates (6.4): one player fires the ultimate of their class, a friend presses the same key right after, and the two become one move.
## The first one's ultimate runs as it always does and gives the merger its shape. The partner's comes on top of it: PULSES blows on whatever that
## shape reaches, dealt, credited and typed as the partner's own, each with what their class does (see _touch).
## Moves calls it. What is running lives in Foes.mv: "offers" and "mergers". No class_name on purpose: Moves and Fighter preload it.

const WINDOW := 2.0                    # seconds a friend has to join
const LATE := 0.4                      # and this much more for a press that is still on its way to the host
const FAR := 15.0                      # metres between the two
const SAFE := 1.2                      # seconds nothing can hurt the partner
const STANCE := 0.7                    # seconds the partner stands and gives. After that they fight on
const PULSES := 8
## The partner's part, times worth(): first the class that gives the shape, then the partner's. Set so that on a boss every merger does 1.1 to 1.25
## times what the same two do when they fire at once and do not merge (test/mergers.gd measures it)
const WORTH := {
	"blade": {"blade": 2.01, "gun": 1.39, "blast": 2.61, "engineer": 1.60, "medic": 2.97, "mage": 2.69},
	"gun": {"blade": 2.10, "gun": 1.37, "blast": 1.95, "engineer": 1.31, "medic": 2.41, "mage": 2.56},
	"blast": {"blade": 2.45, "gun": 1.39, "blast": 2.11, "engineer": 1.71, "medic": 2.10, "mage": 2.73},
	"engineer": {"blade": 1.85, "gun": 1.26, "blast": 1.95, "engineer": 1.38, "medic": 1.51, "mage": 2.44},
	"medic": {"blade": 1.42, "gun": 1.22, "blast": 1.75, "engineer": 1.20, "medic": 1.32, "mage": 2.28},
	"mage": {"blade": 2.10, "gun": 1.48, "blast": 1.95, "engineer": 1.83, "medic": 1.85, "mage": 2.56}}
const CROWD := 3.0                     # so many creatures get all of a pulse. More of them share it
const CROWD_CUTS := 1.5                # Thousand Cuts is made for one or two, alone and here
const SWEEP := 1.8                     # seconds the pulses take along a line (Carpet Bomb, Storm Dragon)
const LONG := 5.0                      # and round something that stays (Mech Drop, Nobody Dies)
const LEAST := 1.0
const REACH := {"blade": 7.0, "gun": 12.0, "blast": 4.5, "engineer": 6.0, "medic": 7.0, "mage": 4.5}      # metres each shape's pulses reach
const LINES := ["blast", "mage"]       # shapes that run along a drawn line
const LINE_HITS := 2                   # pulses of a line that can count on one creature
const STARTS := {"cuts": "blade", "storm": "gun", "carpet": "blast", "mech": "engineer", "nobody": "medic", "dragon": "mage"}
const HOW := {"blade": "ult", "gun": "gun", "blast": "blast", "engineer": "turret", "medic": "ult", "mage": "spell"}
const POSTURE := {"blade": 12.0, "gun": 8.0, "blast": 12.0, "engineer": 10.0, "medic": 8.0, "mage": 6.0}
const BOMBS := 2.4                     # bombs of a Carpet Bomb that reach one creature
const STRIKES := 3.2                   # and strikes of a Storm Dragon
const MECH_BLOWS := 150.0              # what a mech's fists do on one creature in its time
const HEAL := 5.0                      # the Medic's part: to each friend near it, each pulse
const THROW := 7.0                     # the Explosives expert's: metres the last pulse throws them
const SHORT := 0.8                     # the Engineer's: seconds of slowness each pulse
const ICE := 3                         # the Mage's: every so many pulses freeze

## The two classes in the order of ORDER -> what the merger is called
const ORDER := ["blade", "gun", "blast", "engineer", "medic", "mage"]
const NAMES := {
	"blade+blade": "Double Severance", "blade+gun": "Cut and Dried", "blade+blast": "Slash and Burn", "blade+engineer": "Cutting Edge", "blade+medic": "Clean Cut", "blade+mage": "Cold Cuts",
	"gun+gun": "Crossfire", "gun+blast": "Fire Sale", "gun+engineer": "Smart Money", "gun+medic": "Shot in the Arm", "gun+mage": "Frozen Assets",
	"blast+blast": "Total Write-off", "blast+engineer": "Controlled Demolition", "blast+medic": "Shock Therapy", "blast+mage": "Market Meltdown",
	"engineer+engineer": "Mass Production", "engineer+medic": "Life Support", "engineer+mage": "Power Surge",
	"medic+medic": "Full Coverage", "medic+mage": "Cold Storage", "mage+mage": "Perfect Storm"}


static func fresh() -> Dictionary:
	return {"offers": {}, "mergers": []}


static func title(a: String, b: String) -> String:
	return NAMES.get("%s+%s" % ([a, b] if ORDER.find(a) <= ORDER.find(b) else [b, a]), "Merger")


## An ultimate has just started: for a moment the friends of that player can join it
static func began(h: Foes, pid: int, what: String, at: Vector2, e: Dictionary) -> void:
	var o := {"t": h.t, "klass": STARTS[what], "at": at}
	if STARTS[what] in LINES:
		o.pts = e.pts if e.pts is PackedVector2Array else PackedVector2Array(e.pts)
	elif what == "mech" and not h.mv.drops.is_empty():
		o.at = h.mv.drops[-1].to
	h.mv.offers[pid] = o
	var whom := []
	for o2: int in h.st.fighters:
		if o2 != pid and h.firm(o2) == h.firm(pid) and h.Moves.klass(h, o2) != "":
			whom.append(o2)
	if not whom.is_empty():
		h.emit({"kind": "move", "what": "offer", "cid": pid, "for": whom, "at": at, "t": WINDOW, "klass": o.klass})


## A friend's ultimate, or the word that they join. True when the two are now one: the caller does nothing more
static func join(h: Foes, pid: int, at: Vector2) -> bool:
	var k: String = h.Moves.klass(h, pid)
	var best := 0
	for o: int in h.mv.offers:
		var p: Dictionary = h.st.fighters.get(o, {})
		if o == pid or p.is_empty() or h.firm(o) != h.firm(pid) or h.t - float(h.mv.offers[o].t) > WINDOW + LATE or at.distance_to(Vector2(p.x, p.y)) > FAR + Foes.LATE:
			continue
		if best == 0 or float(h.mv.offers[o].t) > float(h.mv.offers[best].t):
			best = o
	if best == 0 or k == "" or h.Moves._resting(h, pid) or not h.Moves._spend(h, pid, float(Fighter.BARS)):
		return false
	var a: Dictionary = h.mv.offers[best]
	h.mv.offers.erase(best)
	h.ult_end[pid] = h.t
	var time := maxf(LEAST, _left(a, h.t - float(a.t)))
	var m := {"a": best, "b": pid, "ka": a.klass, "kb": k, "at": a.at, "gap": time / PULSES, "next": h.t + 0.25, "n": 0, "got": {}, "pool": worth(h, pid, k) * WORTH[a.klass][k]}
	if a.has("pts"):
		m.pts = a.pts
	h.mv.mergers.append(m)
	var said := {"kind": "move", "what": "merger", "cid": best, "with": pid, "a": a.klass, "b": k, "at": _spot(h, m), "to": at, "t": time, "for": [best, pid]}
	h.emit(said)
	if k == "medic":                       # as in Nobody Dies the company hits harder meanwhile (Fighter.NOBODY_MORE), and both get a shield
		h.mv.saved[h.firm(pid)] = maxf(float(h.mv.saved.get(h.firm(pid), -9.0)), h.t + time)
		for whom: int in [best, pid]:
			var p: Dictionary = h.st.fighters[whom]
			h.Moves.Six.cover(h, pid, whom, Vector2(p.x, p.y), true)
	return true


## Seconds the pulses have, when the partner joins that long after the start
static func _left(a: Dictionary, gone: float) -> float:
	match String(a.klass):
		"blade":
			return Fighter.CUTS_TIME - gone
		"gun":
			return Fighter.STORM_TIME - gone
		"blast", "mage":
			return SWEEP
	return minf(LONG, Fighter.NOBODY_TIME - gone)


## What a class's ultimate does to one creature that stays in it, with this player's weapons and boosts
static func worth(h: Foes, pid: int, k: String) -> float:
	var me: Dictionary = h.st.fighters.get(pid, {})
	var more := 1.0 + Arsenal.stat(h, pid, "ult")
	match k:
		"blade":
			var id: String = h.owned(pid, "weapon", me.get("weapon", "pipe"))
			return Ult.whole(id) * Arsenal.hone(h, pid, id) * (1.0 + Arsenal.stat(h, pid, "melee")) * more
		"gun":
			var id: String = h.owned(pid, "gun", me.get("gun", ""))
			var g: Dictionary = Gear.GUNS.get(id, Gear.GUNS.pistol)
			return g.dmg * g.shots / g.wait * Fighter.STORM_WORTH * (1.0 + Arsenal.stat(h, pid, "gun")) * Arsenal.hone(h, pid, id) * more
		"blast":
			return Fighter.CARPET_DMG * BOMBS * (1.0 + float(h.kit(pid).get("blast", 0.0))) * more
		"engineer":
			return Fighter.MECH_DMG * more + MECH_BLOWS
		"medic":
			return Fighter.NOBODY_DMG * more
		"mage":
			return Fighter.DRAGON_DMG * STRIKES * Arsenal.spell_power(h, pid) * more
	return 0.0


static func step(h: Foes) -> void:
	for pid: int in h.mv.offers.keys():
		if h.t - float(h.mv.offers[pid].t) > WINDOW + LATE or not h.st.fighters.has(pid):
			h.mv.offers.erase(pid)
	for i in range(h.mv.mergers.size() - 1, -1, -1):
		var m: Dictionary = h.mv.mergers[i]
		while m.n < PULSES and h.t >= float(m.next):
			_pulse(h, m)
			m.n += 1
			m.next += m.gap
		if m.n >= PULSES:
			h.mv.mergers.remove_at(i)


## Where the first one's ultimate is right now. If they are gone, where it was last
static func _spot(h: Foes, m: Dictionary) -> Vector2:
	if m.has("pts"):
		m.at = h.Moves.Six.along(m.pts, h.Moves.Six._long(m.pts) * float(m.n) / (PULSES - 1))
	elif m.ka == "engineer":
		for fid: int in h.friendly:
			var f: Dictionary = h.st.foes.get(fid, {})
			if int(f.get("mech", 0)) == int(m.a):
				m.at = Vector2(f.x, f.y)
	elif h.st.fighters.has(m.a):
		m.at = Vector2(h.st.fighters[m.a].x, h.st.fighters[m.a].y)
	return m.at


static func _pulse(h: Foes, m: Dictionary) -> void:
	var at := _spot(h, m)
	var far: float = REACH[m.ka]
	var fan: bool = m.ka == "gun"
	var dir := float(h.st.fighters.get(m.a, {}).get("dir", 0.0))
	var fids := []
	for fid: int in h.near(at, far):
		var f: Dictionary = h.st.foes[fid]
		var to := Vector2(f.x, f.y) - at
		if f.hp <= 0.0 or Attacks.on_side(f, h.firm(m.b)) or (f.has("from") and int(f.from) == h.firm(m.b)):
			continue
		if fan and to.length() > 0.05 and absf(angle_difference(dir, to.angle())) > Fighter.STORM_HALF + atan2(Attacks.radius_of(f), to.length()):
			continue
		if m.has("pts") and int(m.got.get(fid, 0)) >= LINE_HITS:
			continue
		fids.append(fid)
	h.emit({"kind": "move", "what": "pulse", "cid": m.b, "with": m.a, "at": at, "dir": dir, "a": m.ka, "b": m.kb, "r": far, "fids": fids.duplicate(), "n": m.n})
	var part: float = m.pool / (LINE_HITS if m.has("pts") else PULSES) * minf(1.0, (CROWD_CUTS if m.kb == "blade" else CROWD) / maxf(1.0, fids.size()))
	for fid: int in fids:
		m.got[fid] = int(m.got.get(fid, 0)) + 1
		h.damage(fid, part, m.b, POSTURE[m.kb] * (float(PULSES) / LINE_HITS if m.has("pts") else 1.0), HOW[m.kb], {"plain": true, "merger": true})
		_touch(h, m, fid, at)
	if m.kb == "medic":
		var whom := []
		for pid: int in h.st.fighters:
			var p: Dictionary = h.st.fighters[pid]
			if h.firm(pid) == h.firm(m.b) and not p.get("down", false) and at.distance_to(Vector2(p.x, p.y)) <= far:
				whom.append(pid)
		if not whom.is_empty():
			h.emit({"kind": "move", "what": "mend", "cid": m.b, "for": whom, "at": at, "n": HEAL, "r": 1.0})


## What the partner's class does to a creature besides the damage. The Swordsman's part is the balance it takes (POSTURE)
static func _touch(h: Foes, m: Dictionary, fid: int, at: Vector2) -> void:
	var f: Dictionary = h.st.foes.get(fid, {})
	if f.is_empty() or f.act == "dead" or f.hp <= 0.0:
		return
	match String(m.kb):
		"gun":
			h.brand(fid, "pin", m.b)
		"blast":
			if m.n == PULSES - 1:              # not before: it would throw them out of the first one's ultimate
				var way := Vector2(f.x, f.y) - at
				h.launch(fid, (way.normalized() if way.length() > 0.1 else Vector2.RIGHT) * THROW, m.b, at, true)
		"engineer":
			h.brand(fid, "short", m.b)
			if not Attacks.FOES[f.kind].get("boss", false):
				f.slow = maxf(f.slow, SHORT)
		"mage":
			if m.n % ICE == ICE - 1 or m.has("pts"):
				h.Moves.Six.freeze(h, fid, m.b)
