extends RefCounted
## What the host does with the moves of 5.6: drawn attacks, the ultimates of the classes and Throw it back. The parts of the Engineer, Medic and Mage are in six.gd.
## A fighter sends {"kind": "move", "what": ...} (see Fighter); the host checks it against what it knows and tells everybody with its own "move" events.
## No class_name on purpose: Foes preloads it. What is running lives in Foes.mv.

const BAR_TRUST := 6.0                # seconds in which the host believes one bar of the meter can fill
const CUT_TRUST := 0.75               # share of CUTS_GAP that must lie between two cuts
const HOLD_MOST := 1.5                # seconds after its last word that a running ultimate is given up
const FLASH_TRUST := 0.4              # seconds longer than the fighter's own window that the host still believes a flash: a guest's click is on its way
const SLIP_TIME := 0.5                # a roll must have been seen this short a while ago for a blow to have gone through it
const FLASH_LATE := 1.5               # metres a creature may have moved since the fighter chose where to land
const Specials := preload("res://combat/specials.gd")
const Six := preload("res://combat/six.gd")
const Mergers := preload("res://combat/mergers.gd")
const FROM := ["wire", "rounds", "spines", "mech", "nobody", "dragon", "slash", "toss", "dash", "volley", "trail", "cuts", "cut", "sheathe", "storm", "spray", "carpet", "blow", "throw", "flash", "slip", "merge"]


static func fresh() -> Dictionary:
	var out := {"bars": {}, "dash": [], "volleys": [], "cuts": {}, "storms": {}, "carpets": {}, "caught": {},
		"waves": [], "tosses": [], "stuck": 0,      # 5.9: Flying slashes and Sticky charges in the air, how many charges leaders have dropped
		"flash": {}, "flashes": [], "mute": {}}      # 5.8: pid -> [open until, opened by], the flashes on their way, pid -> no window opens before this time
	out.merge(Six.fresh())
	out.merge(Mergers.fresh())
	out["own"] = {"used": {}, "queue": [], "owe": {}, "n": {}, "first": {}}      # 6.3: see combat/own.gd
	return out


## The class a player is: what the rules stored for them (Gear.klass_of)
static func klass(h: Foes, pid: int) -> String:
	return Gear.klass_of(h.company(pid))


## The host's own count of a player's meter, in bars. It starts full and never asks how it was filled
static func bars(h: Foes, pid: int) -> float:
	var b: Array = h.mv.bars.get(pid, [float(Fighter.BARS), h.t])
	b[0] = minf(Fighter.BARS, float(b[0]) + (h.t - float(b[1])) / BAR_TRUST)
	b[1] = h.t
	h.mv.bars[pid] = b
	return b[0]


static func _spend(h: Foes, pid: int, n: float) -> bool:
	if bars(h, pid) < n - 0.001:
		return false
	h.mv.bars[pid][0] -= n
	return true


## Is one of the big ones running, or only just over?
static func _resting(h: Foes, pid: int) -> bool:
	return h.ults.has(pid) or h.mv.cuts.has(pid) or h.mv.storms.has(pid) or h.mv.nobody.has(pid) or h.t - float(h.ult_end.get(pid, -99.0)) < Arsenal.REST


## A line a fighter sent: only real points, starting where the fighter is (near: metres of slack; 0 = anywhere in reach), no longer than most
static func _line(e: Dictionary, at: Vector2, near: float, most: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var got: Variant = e.get("pts")
	if not (got is PackedVector2Array or got is Array) or got.size() < 1 or got.size() > Fighter.DRAW_PTS + 2:
		return out
	var n := 0.0
	for p: Variant in got:
		if not p is Vector2 or not p.is_finite() or p.distance_to(at) > Fighter.CARPET_FAR + Foes.LATE:
			return PackedVector2Array()
		if out.size() > 0:
			n += out[out.size() - 1].distance_to(p)
		out.append(p)
	if n > most + 1.0 or (near > 0.0 and out[0].distance_to(at) > near):
		return PackedVector2Array()
	return out


## Points every gap metres along a line, the first one at its start
static func _along(pts: PackedVector2Array, gap: float, most: int) -> PackedVector2Array:
	var out := PackedVector2Array([pts[0]])
	var left := gap
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var d := a.distance_to(pts[i])
		var done := 0.0
		while d - done >= left and out.size() < most:
			done += left
			left = gap
			out.append(a.lerp(pts[i], done / d))
		left -= d - done
	return out


static func from_fighter(h: Foes, pid: int, me: Dictionary, at: Vector2, e: Dictionary) -> void:
	var what := String(e.get("what", ""))
	if not what in FROM or me.get("down", false):
		return
	var k := klass(h, pid)
	if (what == "merge" or Mergers.STARTS.get(what, "none") == k) and Mergers.join(h, pid, at):      # 6.4: a friend's ultimate has just begun: this one goes into it
		return
	match what:
		"merge":                               # too late, too far or nothing to give: the meter goes back
			h.emit({"kind": "move", "what": "refuse", "cid": pid, "of": what, "for": pid})
			return
		"dash", "rounds":                      # 6.1: the Medic's Emergency rounds are the same run, with team mates in mind
			var pts := _line(e, at, Foes.LATE + 2.0, Fighter.DRAW_LEN + Fighter.DASH_LEAST)
			if k != ("blade" if what == "dash" else "medic") or pts.size() < 2 or not _spend(h, pid, 1.0):
				_no(h, pid, what)
				return
			var weapon := h.owned(pid, "weapon", me.get("weapon", "pipe"))
			var w: Dictionary = Defs.WEAPONS.get(weapon, Defs.WEAPONS.pipe)
			h.mv.dash.append({"pid": pid, "pts": pts, "d": 0.0, "hit": {}, "posture": w.posture * Fighter.DASH_POSTURE,
				"n": w.dmg * (Fighter.DASH_DMG if what == "dash" else Fighter.ROUNDS_DMG) * (1.0 + Arsenal.stat(h, pid, "melee")) * Arsenal.hone(h, pid, weapon)})
			if what == "rounds":
				h.mv.dash[-1]["aid"] = {}
				Six.cover(h, pid, pid, pts[0], true)
			h.emit({"kind": "move", "what": what, "cid": pid, "at": pts[0], "pts": pts})
		"wire", "spines":
			var pts := _line(e, at, 0.0, Fighter.DRAW_LEN)
			if k != ("engineer" if what == "wire" else "mage") or pts.is_empty() or not _spend(h, pid, 1.0):
				_no(h, pid, what)
				return
			if pts.size() < 2:            # a tap on one spot is a short piece of line there
				pts.append(pts[0] + (pts[0] - at).normalized().orthogonal() * 2.0)
				pts[0] -= pts[1] - pts[0]
			if what == "wire":
				Six.wire(h, pid, pts)
			else:
				Six.spines(h, pid, _along(pts, Fighter.SPINE_GAP, Fighter.SPINE_MOST))
		"mech", "nobody":
			if k != ("engineer" if what == "mech" else "medic") or _resting(h, pid) or not _spend(h, pid, float(Fighter.BARS)):
				_no(h, pid, what)
				return
			if what == "mech":
				Six.mech(h, pid, me, at, e.get("to"))
			else:
				Six.nobody(h, pid, at)
		"dragon":
			var pts := _line(e, at, 0.0, Fighter.CARPET_LEN)
			if k != "mage" or pts.size() < 2 or _resting(h, pid) or not _spend(h, pid, float(Fighter.BARS)):
				_no(h, pid, what)
				return
			Six.dragon(h, pid, pts)
		"volley":
			var fids: Variant = e.get("fids")
			var id: String = h.owned(pid, "gun", me.get("gun", ""))
			if k != "gun" or not fids is Array or fids.is_empty() or fids.size() > Fighter.MARK_MOST:
				_no(h, pid, what)
				return
			for fid: Variant in fids:
				if not fid is int or fids.count(fid) > Fighter.MARK_SAME:
					_no(h, pid, what)
					return
			if not _spend(h, pid, 1.0):
				_no(h, pid, what)
				return
			var g: Dictionary = Gear.GUNS.get(id, Gear.GUNS.pistol)
			h.mv.volleys.append({"pid": pid, "fids": fids.duplicate(), "i": 0, "t": h.t, "gun": id if Gear.GUNS.has(id) else "pistol",
				"n": g.dmg * g.shots * Fighter.MARK_DMG * (1.0 + Arsenal.stat(h, pid, "gun")) * Arsenal.hone(h, pid, id), "posture": g.posture * 2.0})
			h.emit({"kind": "move", "what": "volley", "cid": pid, "at": at, "fids": fids.duplicate()})
		"trail":
			var pts := _line(e, at, 0.0, Fighter.DRAW_LEN)
			if k != "blast" or pts.is_empty() or not _spend(h, pid, 1.0):
				_no(h, pid, what)
				return
			var spots := _along(pts, Fighter.BOMB_GAP, Fighter.BOMB_MOST)
			for i in spots.size():
				h.charge(spots[i], pid, Fighter.BOMB_FUSE + i * Fighter.BOMB_EVERY, Fighter.BOMB_DMG, Fighter.BOMB_R, Fighter.BOMB_POSTURE)
				h.st.zones[-1]["row"] = true
			h.emit({"kind": "move", "what": "trail", "cid": pid, "at": spots[0], "pts": spots})
		"cuts":
			if k != "blade" or _resting(h, pid) or not _spend(h, pid, float(Fighter.BARS)):
				_no(h, pid, what)
				return
			var weapon := h.owned(pid, "weapon", me.get("weapon", "pipe"))
			var most := ceili(Fighter.CUTS_TIME / Fighter.CUTS_GAP)
			h.mv.cuts[pid] = {"t": h.t, "last": h.t, "n": 0, "most": most, "on": {},
				"each": Ult.whole(weapon) * Arsenal.hone(h, pid, weapon) * (1.0 + Arsenal.stat(h, pid, "melee")) * (1.0 + Arsenal.stat(h, pid, "ult")) / most}
			h.emit({"kind": "move", "what": "cuts", "cid": pid, "at": at})
		"cut":
			_cut(h, pid, at, _whole(e, "fid"))
		"sheathe":
			_sheathe(h, pid, at, clampi(_whole(e, "grade"), 0, 3))
		"storm":
			if k != "gun" or _resting(h, pid) or not _spend(h, pid, float(Fighter.BARS)):
				_no(h, pid, what)
				return
			var id: String = h.owned(pid, "gun", me.get("gun", ""))
			var g: Dictionary = Gear.GUNS.get(id, Gear.GUNS.pistol)
			h.mv.storms[pid] = {"t": h.t, "last": -9.0, "posture": g.posture, "gun": id if Gear.GUNS.has(id) else "pistol",
				"n": g.dmg * g.shots / g.wait * Fighter.STORM_WORTH * Fighter.STORM_TICK / Fighter.STORM_TIME * (1.0 + Arsenal.stat(h, pid, "gun")) * Arsenal.hone(h, pid, id) * (1.0 + Arsenal.stat(h, pid, "ult"))}
			h.emit({"kind": "move", "what": "storm", "cid": pid, "at": at, "gun": h.mv.storms[pid].gun})
		"spray":
			_spray(h, pid, h.near_me(at, e, 3.0), _number(e, "dir", me.get("dir", 0.0)))
		"carpet":
			var pts := _line(e, at, 0.0, Fighter.CARPET_LEN)
			if k != "blast" or pts.size() < 2 or _resting(h, pid) or h.mv.carpets.has(pid) or not _spend(h, pid, float(Fighter.BARS)):
				_no(h, pid, what)
				return
			var spots := _along(pts, Fighter.CARPET_GAP, Fighter.CARPET_MOST)
			var fly := Fighter.CARPET_IN + (spots.size() - 1) * Fighter.CARPET_GAP / Fighter.CARPET_SPEED
			h.mv.carpets[pid] = {"t": h.t, "spots": spots, "i": 0, "end": h.t + fly + Fighter.CARPET_AUTO}
			h.ult_end[pid] = h.t
			h.emit({"kind": "move", "what": "bomber", "cid": pid, "at": spots[0], "pts": spots, "t": fly, "wait": Fighter.CARPET_IN})
		"blow":
			if h.mv.carpets.has(pid):
				_blow(h, pid, true)
		"throw":
			_throw(h, pid, at, _number(e, "dir", NAN))
		"slash", "toss":
			_special(h, pid, me, at, e, what)
		"slip":
			_slip(h, pid, me, at, e)
		"flash":
			_flash(h, pid, me, at, e)
	if Mergers.STARTS.has(what):               # a refused one has returned by now
		Mergers.began(h, pid, what, at, e)


## A number a fighter sent, or the fallback when it sent something else
static func _number(e: Dictionary, key: String, fallback: float) -> float:
	var v: Variant = e.get(key, fallback)
	return float(v) if (v is float or v is int) and is_finite(v) else fallback


static func _whole(e: Dictionary, key: String) -> int:
	return int(clampf(_number(e, key, 0.0), -1.0, 1e9))


## Told only to whoever asked, so their own screen can say it did not count
static func _no(h: Foes, pid: int, what: String) -> void:
	h.emit({"kind": "move", "what": "refuse", "cid": pid, "of": what})


static func step(h: Foes, dt: float) -> void:
	var mv: Dictionary = h.mv
	Arsenal.Own.step(h, dt)
	# the Swordsman's dash: the cut runs along the line at the speed he does
	for i in range(mv.dash.size() - 1, -1, -1):
		var d: Dictionary = mv.dash[i]
		var from: float = d.d
		d.d = from + Fighter.DASH_SPEED * dt
		var pts: PackedVector2Array = d.pts
		var gone := 0.0
		for j in range(1, pts.size()):
			var seg := pts[j - 1].distance_to(pts[j])
			if gone + seg >= from and gone <= d.d and seg > 0.0:
				var a := pts[j - 1].lerp(pts[j], clampf((from - gone) / seg, 0.0, 1.0))
				var b := pts[j - 1].lerp(pts[j], clampf((d.d - gone) / seg, 0.0, 1.0))
				if d.has("aid"):
					Six.aid(h, d, a, b)
				for fid: int in h.near((a + b) * 0.5, a.distance_to(b) * 0.5 + Fighter.DASH_WIDE):
					var f: Dictionary = h.st.foes[fid]
					var p := Vector2(f.x, f.y)
					if d.hit.has(fid) or Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) > Fighter.DASH_WIDE + Attacks.radius_of(f):
						continue
					d.hit[fid] = true
					h.damage(fid, d.n, d.pid, d.posture, "heavy", {"drawn": true})
			gone += seg
		if d.d >= gone:
			mv.dash.remove_at(i)
	# the Gunner's marks, one shot after another
	for i in range(mv.volleys.size() - 1, -1, -1):
		var v: Dictionary = mv.volleys[i]
		var me: Dictionary = h.st.fighters.get(v.pid, {})
		while not me.is_empty() and v.i < v.fids.size() and h.t >= v.t + v.i * Fighter.MARK_GAP:
			var fid: int = v.fids[v.i]
			v.i += 1
			var f: Dictionary = h.st.foes.get(fid, {})
			var at := Vector2(me.x, me.y)
			if f.is_empty() or f.act == "dead" or f.hp <= 0.0 or Attacks.on_side(f, h.firm(v.pid)) or at.distance_to(Vector2(f.x, f.y)) > Fighter.MARK_FAR + Foes.LATE:
				continue
			h.emit({"kind": "move", "what": "bolt", "cid": v.pid, "at": at, "to": Vector2(f.x, f.y), "fid": fid, "gun": v.gun})
			h.damage(fid, v.n * (Arsenal.LIGHT if h.shielded(f, at) else 1.0), v.pid, v.posture, "gun", {"drawn": true})
			if h.kit(v.pid).pin:
				h.brand(fid, "pin", v.pid)
		if me.is_empty() or v.i >= v.fids.size():
			mv.volleys.remove_at(i)
	# Thousand Cuts that never got its last word: the sword goes back by itself
	for pid: int in mv.cuts.keys():
		var c: Dictionary = mv.cuts[pid]
		var p: Dictionary = h.st.fighters.get(pid, {})
		if p.is_empty() or p.get("down", false) or h.t - c.t > Fighter.CUTS_TIME + Fighter.SHEATHE_WINDOW + HOLD_MOST:
			_sheathe(h, pid, Vector2(p.get("x", 0.0), p.get("y", 0.0)), 0)
	for pid: int in mv.storms.keys():
		var p: Dictionary = h.st.fighters.get(pid, {})
		if h.t - mv.storms[pid].t > Fighter.STORM_TIME + 0.5 or p.get("down", true) or (h.t - mv.storms[pid].t > 0.5 and p.get("act", "") != "storm"):
			mv.storms.erase(pid)
			h.ult_end[pid] = h.t
			h.emit({"kind": "move", "what": "storm_end", "cid": pid})
	# the bomber drops its bombs as it passes, and they go off by themselves if nobody clicks
	for pid: int in mv.carpets.keys():
		var c: Dictionary = mv.carpets[pid]
		var spots: PackedVector2Array = c.spots
		while c.i < spots.size() and h.t >= c.t + Fighter.CARPET_IN + c.i * Fighter.CARPET_GAP / Fighter.CARPET_SPEED:
			var k := h.kit(pid)
			h.st.zones.append({"kind": "charge", "x": spots[c.i].x, "y": spots[c.i].y, "r": Fighter.CARPET_R * (1.0 + float(k.get("blast_r", 0.0))), "left": 99.0, "cid": pid, "row": true,
				"dmg": Fighter.CARPET_DMG * (1.0 + float(k.get("blast", 0.0))) * (1.0 + Arsenal.stat(h, pid, "ult")), "posture": Fighter.CARPET_POSTURE, "carpet": pid})
			c.i += 1
		if h.t >= c.end:
			_blow(h, pid, false)
	for pid: int in mv.caught.keys():
		if h.st.fighters.get(pid, {}).get("down", true):
			mv.caught.erase(pid)          # down or gone: what hung beside them falls
	_step_specials(h, dt)
	Six.step(h, dt)
	Mergers.step(h)
	# flashes that have arrived: the one strike, or the Gunner's shot
	for i in range(mv.flashes.size() - 1, -1, -1):
		if h.t >= float(mv.flashes[i].t):
			var d: Dictionary = mv.flashes[i]
			mv.flashes.remove_at(i)
			_flash_lands(h, d)


static func _cut(h: Foes, pid: int, at: Vector2, fid: int) -> void:
	var c: Dictionary = h.mv.cuts.get(pid, {})
	var f: Dictionary = h.st.foes.get(fid, {})
	if c.is_empty() or f.is_empty() or f.act == "dead" or f.hp <= 0.0 or Attacks.on_side(f, h.firm(pid)):
		return
	if c.n >= c.most or h.t - c.t > Fighter.CUTS_TIME + 0.5 or c.n > (h.t - c.t) / (Fighter.CUTS_GAP * CUT_TRUST) + 1.0:
		return
	var there := Vector2(f.x, f.y)
	if at.distance_to(there) > Fighter.CUTS_REACH + Attacks.radius_of(f) + Foes.LATE:
		return
	c.n += 1
	c.last = h.t
	h.mv.mute[pid] = h.t                  # no flash opens from inside Thousand Cuts
	if not c.on.has(fid):
		c.on[fid] = [0, _others(f, pid)]
		if f.act != "held":
			h.hold(fid)                   # what is cut stays where it is until the sword is sheathed
	c.on[fid][0] += 1
	h.emit({"kind": "move", "what": "cut", "cid": pid, "fid": fid, "from": at, "at": there, "n": c.n})
	h.damage(fid, c.each * Fighter.CUTS_NOW, pid, 4.0, "ult", {"cut": true})


## What everybody but this player has taken off a creature so far
static func _others(f: Dictionary, pid: int) -> float:
	var n := 0.0
	for id: int in f.get("dealt", {}):
		if id != pid:
			n += float(f.dealt[id])
	return n


## The sword goes back and every cut bursts: harder for a well timed click, and for what friends did to those who were held
static func _sheathe(h: Foes, pid: int, at: Vector2, grade: int) -> void:
	var c: Dictionary = h.mv.cuts.get(pid, {})
	if c.is_empty():
		return
	if grade > 0 and h.t - c.t < Fighter.CUTS_TIME * 0.8:
		grade = 0                         # no click can come before the cutting is over
	h.mv.cuts.erase(pid)
	h.ult_end[pid] = h.t
	h.mv.mute[pid] = h.t
	var whole: float = c.each * c.most
	var hit := 0
	var more := 0.0
	for fid: int in c.on:
		var f: Dictionary = h.st.foes.get(fid, {})
		if f.is_empty():
			continue
		if f.act == "held":
			h.release(fid)
		if f.act == "dead" or f.hp <= 0.0:
			continue
		var mates := clampf((_others(f, pid) - float(c.on[fid][1])) / maxf(whole, 1.0), 0.0, Fighter.CUTS_MATES)
		more = maxf(more, mates)
		hit += 1
		h.damage(fid, c.each * int(c.on[fid][0]) * (1.0 - Fighter.CUTS_NOW) * float(Fighter.SHEATHE[grade]) * (1.0 + mates), pid, 30.0, "ult", {"burst": true, "grade": grade})
	h.emit({"kind": "move", "what": "sheathe", "cid": pid, "at": at, "grade": grade, "n": c.n, "hit": hit, "mates": more})


## One tick of the Bullet Storm: everything hostile in the fan
static func _spray(h: Foes, pid: int, at: Vector2, dir: float) -> void:
	var s: Dictionary = h.mv.storms.get(pid, {})
	if s.is_empty() or not is_finite(dir) or h.t - s.t > Fighter.STORM_TIME + 0.5 or h.t - s.last < Fighter.STORM_TICK * 0.5:
		return
	s.last = h.t
	var pin: bool = h.kit(pid).pin
	for fid: int in h.near(at, Fighter.STORM_LEN):
		var f: Dictionary = h.st.foes[fid]
		var to := Vector2(f.x, f.y) - at
		var d := to.length()
		if d > 0.05 and absf(angle_difference(dir, to.angle())) > Fighter.STORM_HALF + atan2(Attacks.radius_of(f), d):
			continue
		if f.has("from") and int(f.from) == h.firm(pid):
			continue
		h.damage(fid, s.n * (Arsenal.LIGHT if h.shielded(f, at) else 1.0), pid, s.posture * 0.5, "gun", {"storm": true})
		if pin:
			h.brand(fid, "pin", pid)
	h.emit({"kind": "move", "what": "spray", "cid": pid, "at": at, "dir": dir, "gun": s.gun})


## Every bomb that lies goes off. click: the player set them off, so they are worth all of it; left alone they do CARPET_NONE
static func _blow(h: Foes, pid: int, click: bool) -> void:
	var c: Dictionary = h.mv.carpets[pid]
	h.mv.carpets.erase(pid)
	var n := 0
	for z: Dictionary in h.st.zones:
		if z.kind == "charge" and int(z.get("carpet", 0)) == pid and z.left > 1.0:
			z.left = 0.02 + 0.03 * n
			if not click:
				z.dmg *= Fighter.CARPET_NONE
			n += 1
	h.emit({"kind": "move", "what": "blow", "cid": pid, "at": c.spots[0], "n": n, "of": c.spots.size(), "click": click})


# ---- Throw it back ----

## A parried shot: true when it now hangs beside the fighter (at most CATCH_MOST), false when the old way applies and it turns round at once
static func catch(h: Foes, pid: int, s: Dictionary, at: Vector2) -> bool:
	var got: Array = h.mv.caught.get(pid, [])
	if got.size() >= Fighter.CATCH_MOST:
		return false
	got.append(String(s.kind))
	h.mv.caught[pid] = got
	h.shot_info.erase(s.id)
	h.st.shots.erase(s)
	h.emit({"kind": "move", "what": "catch", "cid": pid, "at": at, "shot": s.kind, "n": got.size()})
	return true


static func _throw(h: Foes, pid: int, at: Vector2, dir: float) -> void:
	var got: Array = h.mv.caught.get(pid, [])
	if got.is_empty() or not is_finite(dir):
		_no(h, pid, "throw")       # nothing was caught
		return
	h.mv.caught.erase(pid)
	var worth: float = Fighter.CATCH_DMG[clampi(got.size(), 1, Fighter.CATCH_DMG.size()) - 1]
	for i in got.size():
		var kind := String(got[i])
		var k: Dictionary = Attacks.SHOTS.get(kind, Attacks.SHOTS.spit)
		Arsenal.add_shot(h, kind if Attacks.SHOTS.has(kind) else "spit", at + Vector2.from_angle(dir) * 0.6, dir + (i - (got.size() - 1) * 0.5) * Fighter.CATCH_FAN, pid, 0,
			{"back_dmg": worth, "left": k.left, "spd": k.spd * 1.5})
		h.st.shots[-1].back = true
	h.emit({"kind": "move", "what": "throw", "cid": pid, "at": at, "dir": dir, "n": got.size()})


# ---- special moves (5.9) ----

## The host's own answer: does this player own that move and is it on that weapon or gun? Only where players share one company
static func has_special(h: Foes, pid: int, move: String, id: String) -> bool:
	return flash_on(h) and Specials.on(h.company(pid), id) == move


## No rock or building on the straight line. Fences do not count
static func open_way(h: Foes, a: Vector2, b: Vector2) -> bool:
	var n := maxi(1, ceili(a.distance_to(b) / 0.5))
	for i in range(1, n + 1):
		var cell := h.solid_at(a.lerp(b, float(i) / n))
		if cell != 0 and cell != Foes.FENCE:
			return false
	return true


## Flying slash and Sticky charge leave the hand. The host checks the move, the weapon and its own count of the power, and spends it
static func _special(h: Foes, pid: int, me: Dictionary, at: Vector2, e: Dictionary, what: String) -> void:
	var move := "slash" if what == "slash" else "sticky"
	var gun_up: bool = me.get("hand", "blade") == "gun" and h.owned(pid, "gun", "") != ""
	var id := h.owned(pid, "gun", "") if gun_up else h.owned(pid, "weapon", me.get("weapon", "pipe"))
	var lvl := mini(clampi(_whole(e, "lvl"), 0, Fighter.POWER_MAX), h.power_of(pid))
	if not has_special(h, pid, move, id) or lvl < Specials.FROM_POWER:
		_no(h, pid, what)
		return
	h.add_power(pid, -9.0)
	var size := lvl - Specials.FROM_POWER
	at = h.near_me(at, e, 3.0)
	if move == "slash":
		var dir := _number(e, "dir", me.get("dir", 0.0))
		var w: Dictionary = Defs.WEAPONS.get(id, Defs.WEAPONS.pipe)
		h.mv.waves.append({"pid": pid, "at": at, "dir": dir, "d": 0.0, "len": Fighter.SLASH_LEN[size], "wide": Fighter.SLASH_WIDE[size], "hit": {}, "lvl": lvl, "posture": w.posture * Fighter.SLASH_POSTURE[size],
			"n": w.dmg * Fighter.SLASH_DMG[size] * (1.0 + Arsenal.stat(h, pid, "melee")) * Arsenal.hone(h, pid, id)})
		h.emit({"kind": "move", "what": "slash", "cid": pid, "at": at, "dir": dir, "len": Fighter.SLASH_LEN[size], "wide": Fighter.SLASH_WIDE[size], "lvl": lvl})
		return
	var to: Variant = e.get("to")
	if not to is Vector2 or not to.is_finite():
		to = at + Vector2.from_angle(_number(e, "dir", 0.0)) * Fighter.STICK_LEN
	var goal: Vector2 = at + (to - at).limit_length(Fighter.STICK_LEN)
	while at.distance_to(goal) > 0.5 and not open_way(h, at, goal):      # it falls in front of a rock or a house
		goal = goal.move_toward(at, 0.5)
	var fly := at.distance_to(goal) / Fighter.STICK_SPEED
	h.mv.tosses.append({"pid": pid, "to": goal, "t": h.t + fly, "size": size, "n": Fighter.STICK_DMG[size] * Arsenal.hone(h, pid, id)})
	h.emit({"kind": "move", "what": "toss", "cid": pid, "at": at, "to": goal, "t": fly, "lvl": lvl})


static func _step_specials(h: Foes, dt: float) -> void:
	for i in range(h.mv.waves.size() - 1, -1, -1):
		var w: Dictionary = h.mv.waves[i]
		var way := Vector2.from_angle(w.dir)
		var from: Vector2 = w.at + way * w.d
		w.d = minf(w.len, w.d + Fighter.SLASH_SPEED * dt)
		var to: Vector2 = w.at + way * w.d
		var over: bool = w.d >= w.len
		if not open_way(h, from, to):
			over = true
		for fid: int in h.near((from + to) * 0.5, from.distance_to(to) * 0.5 + w.wide):
			var f: Dictionary = h.st.foes[fid]
			var p := Vector2(f.x, f.y)
			if w.hit.has(fid) or Attacks.on_side(f, h.firm(w.pid)) or Geometry2D.get_closest_point_to_segment(p, from, to).distance_to(p) > w.wide + Attacks.radius_of(f):
				continue
			w.hit[fid] = true
			var more := {"lvl": w.lvl, "special": "slash"}
			var n: float = w.n
			if h.shielded(f, from) and Attacks.FOES[f.kind].has("opens"):      # as any heavy blow on a riot shield
				n *= 0.35
				f.open = maxf(f.get("open", 0.0), 1.0)
				more.blocked = true
			if h.damage(fid, n, w.pid, w.posture * Attacks.power_posture(f.kind, w.lvl), "heavy", more) > 0.0 and not more.has("blocked") and not w.has("fed"):
				w.fed = true              # 5.10: one bullet for the whole wave
				Arsenal.feed(h, w.pid)
		for id: Variant in h._nests_near((from + to) * 0.5, from.distance_to(to) * 0.5 + w.wide):
			if not w.hit.has("n%s" % id):
				w.hit["n%s" % id] = true
				h._hurt_nest(id, w.n, w.pid, "heavy")
		if over:
			h.mv.waves.remove_at(i)
	for i in range(h.mv.tosses.size() - 1, -1, -1):
		var d: Dictionary = h.mv.tosses[i]
		if h.t < d.t:
			continue
		h.mv.tosses.remove_at(i)
		var on := 0
		var close := INF
		for fid: int in h.near(d.to, Fighter.STICK_NEAR):
			var f: Dictionary = h.st.foes[fid]
			var gap: float = d.to.distance_to(Vector2(f.x, f.y)) - Attacks.radius_of(f)
			if gap < close and f.hp > 0.0 and not Attacks.on_side(f, h.firm(d.pid)):
				close = gap
				on = fid
		h.charge(d.to, d.pid, Fighter.STICK_FUSE, d.n, Fighter.STICK_R[d.size], Fighter.STICK_POSTURE[d.size])
		h.st.zones[-1]["special"] = true
		if on != 0:
			h.st.zones[-1]["stick"] = on
		h.emit({"kind": "move", "what": "stick", "cid": d.pid, "at": d.to, "fid": on})


## A leader's shot is over: it hit somebody (hit: their pid), met a wall or came to its end. The ricochet turns round for the nearest
## fighter (another one, when it has just hit somebody), the charge lies where it fell and bursts
static func lead_shot_ends(h: Foes, s: Dictionary, at: Vector2, hit := 0) -> void:
	if int(s.cid) != 0 or s.get("back", false):
		return
	if s.kind == "stick":
		h.mv.stuck += 1
		h.st.zones.append({"kind": "stuck", "n": h.mv.stuck, "x": at.x, "y": at.y, "r": Attacks.STUCK.r, "left": Attacks.STUCK.left, "dmg": Attacks.STUCK.dmg, "fid": s.fid, "foe": true})
	elif s.kind == "skip":
		var turns := int(h.shot_info.get(s.id, {}).get("turns", 0))
		if turns <= 0:
			return
		var from := at - Arsenal.way_of(s) * (1.2 if h.solid_at(at) != 0 else 0.0)
		var best := Vector2.INF
		for pid: int in h.st.fighters:
			var p: Dictionary = h.st.fighters[pid]
			var there := Vector2(p.x, p.y)
			if pid != hit and not p.get("down", false) and int(p.get("ride", 0)) == 0 and from.distance_to(there) < minf(Attacks.SKIP_FAR, from.distance_to(best)) and open_way(h, from, there):
				best = there
		if best == Vector2.INF:
			return
		Arsenal.add_shot(h, "skip", from, (best - from).angle(), 0, s.fid, {"turns": turns - 1})
		h.emit({"kind": "move", "what": "skip", "cid": 0, "at": from, "to": best})


# ---- the flash (5.8) ----

## Is the flash part of this game? Only where players share one company
static func flash_on(h: Foes) -> bool:
	return String(h.st.get("mode", "")) == Fighter.FLASH_MODE


## The host's own word that a player may flash: by "parry", "roll" or "kill". True when it now stands open.
## One at a time: a new reason starts the time again and never adds a second flash
static func flash_open(h: Foes, pid: int, by: String) -> bool:
	if not flash_on(h) or pid <= 0 or not h.st.fighters.has(pid) or h.st.fighters[pid].get("down", false):
		return false
	if h.mv.cuts.has(pid) or h.t <= float(h.mv.mute.get(pid, -9.0)):
		return false                      # Thousand Cuts hides the hero: nothing opens from inside it
	var w: Array = h.mv.flash.get(pid, [-9.0, ""])
	if not (by == "kill" and h.t < float(w[0]) and String(w[1]) in Fighter.FLASH_BOSS):
		w[1] = by                         # a kill never takes away what a parry or a roll opened
	w[0] = h.t + Fighter.FLASH_WINDOW + FLASH_TRUST
	h.mv.flash[pid] = w
	return true


## Seconds a player's flash is still open as the host sees it, 0 when it is not
static func flash_left(h: Foes, pid: int) -> float:
	return maxf(0.0, float(h.mv.flash.get(pid, [-9.0])[0]) - h.t)


## A hostile creature died. Whoever struck last gets a flash, and the creature says so ("slain": pid), which is how that fighter learns of it
static func killed(h: Foes, f: Dictionary, by: int) -> void:
	if by > 0 and not Attacks.on_side(f, h.firm(by)) and flash_open(h, by, "kill"):
		f.slain = by


## A fighter says a blow went through their roll. Believed when the host saw the roll and that blow, or that shot, is really there; once for each blow
static func _slip(h: Foes, pid: int, me: Dictionary, at: Vector2, e: Dictionary) -> void:
	if me.get("act", "") != "roll" and h.t - float(h.rolled.get(pid, -9.0)) > SLIP_TIME:
		return
	if e.has("shot"):
		var id := _whole(e, "shot")
		for s: Dictionary in h.st.shots:
			if int(s.id) == id and int(s.cid) == 0 and at.distance_to(Vector2(s.x, s.y)) < 5.0:
				flash_open(h, pid, "roll")
				return
		return
	var fid := _whole(e, "fid")
	var f: Dictionary = h.st.foes.get(fid, {})
	if f.is_empty() or Attacks.on_side(f, h.firm(pid)) or f.act != "attack" or f.atk.is_empty() or float(f.atk.get("dmg", 0.0)) <= 0.0:
		return
	if at.distance_to(Vector2(f.x, f.y)) > float(f.atk.r) + 5.0:
		return
	var a: Dictionary = h._mind(fid, f)
	var seen: Dictionary = a.get("slipped", {})
	var seq := _whole(e, "seq")
	if seq > int(f.atk.seq) or int(seen.get(pid, -1)) >= int(f.atk.seq):
		return
	seen[pid] = int(f.atk.seq)
	a["slipped"] = seen
	flash_open(h, pid, "roll")


## Is the straight way from a to b open ground for somebody of that company? Rocks, cliffs, water, buildings and other people's fences are not
static func walkable(h: Foes, a: Vector2, b: Vector2, own: int) -> bool:
	var n := maxi(1, ceili(a.distance_to(b) / 0.5))
	for i in range(1, n + 1):
		if h.blocked(a.lerp(b, float(i) / n), own):
			return false
	return true


## A fighter flashes. The host checks the window, the enemy, the range and the way; then the strike lands by itself when they arrive
static func _flash(h: Foes, pid: int, me: Dictionary, at: Vector2, e: Dictionary) -> void:
	var w: Array = h.mv.flash.get(pid, [])
	var fid := _whole(e, "fid")
	var f: Dictionary = h.st.foes.get(fid, {})
	var to: Variant = e.get("to")
	if not flash_on(h) or w.is_empty() or h.t > float(w[0]) or f.is_empty() or not to is Vector2 or not to.is_finite():
		_no(h, pid, "flash")              # no window: a guest cannot make one up
		return
	if f.act == "dead" or f.hp <= 0.0 or f.act == "sleep" or f.has("back") or f.has("rider") or Attacks.on_side(f, h.firm(pid)):
		_no(h, pid, "flash")
		return
	if Attacks.FOES.get(f.kind, {}).get("boss", false) and not String(w[1]) in Fighter.FLASH_BOSS:
		_no(h, pid, "flash")              # on a boss only a parry or a roll opens it
		return
	var from := h.near_me(at, e, 3.0)
	var there := Vector2(f.x, f.y)
	var rad := Attacks.radius_of(f)
	var gun: bool = e.get("gun", false) == true
	var id := h.owned(pid, "gun", me.get("gun", ""))
	var fits := from.distance_to(there) - rad <= Fighter.FLASH_REACH + 0.5
	if gun:        # the Gunner's: away from it, never closer
		fits = fits and klass(h, pid) == "gun" and Gear.GUNS.has(id) and from.distance_to(to) <= Fighter.FLASH_BACK + 0.5 and to.distance_to(there) >= from.distance_to(there) - 0.5
	else:
		fits = fits and to.distance_to(there) <= rad + Fighter.RADIUS + Fighter.FLASH_GAP + FLASH_LATE
	if not fits or not walkable(h, from, to, h.firm(pid)):
		_no(h, pid, "flash")
		return
	h.mv.flash.erase(pid)                 # one flash each
	var d := {"pid": pid, "fid": fid, "t": h.t + Fighter.FLASH_TIME, "to": to, "gun": gun}
	if gun:
		var g: Dictionary = Gear.GUNS[id]
		d.id = id
		d.n = g.dmg * (Fighter.FLASH_KILL if String(w[1]) == "kill" else Fighter.FLASH_DMG) * (1.0 + Arsenal.stat(h, pid, "gun")) * Arsenal.hone(h, pid, id)
	else:
		var weapon := h.owned(pid, "weapon", me.get("weapon", "pipe"))
		var wp: Dictionary = Defs.WEAPONS.get(weapon, Defs.WEAPONS.pipe)
		var counter := String(w[1]) == "parry"
		d.n = wp.dmg * (Fighter.FLASH_COUNTER if counter else (Fighter.FLASH_KILL if String(w[1]) == "kill" else Fighter.FLASH_DMG)) * (1.0 + Arsenal.stat(h, pid, "melee")) * Arsenal.hone(h, pid, weapon)
		d.posture = wp.posture * (Fighter.FLASH_COUNTER_POSTURE if counter else Fighter.FLASH_POSTURE)
	h.mv.flashes.append(d)
	var said := {"kind": "move", "what": "flash", "cid": pid, "at": from, "to": to, "fid": fid, "gun": gun, "by": String(w[1])}
	if klass(h, pid) == "blast":          # the Explosives expert leaves a charge where they stood
		h.drop_charge(from, pid)
		said.charge = true
	Six.flashed(h, pid, from)             # the Engineer leaves a turret, the Medic a shield on themselves
	h.emit(said)


static func _flash_lands(h: Foes, d: Dictionary) -> void:
	var pid: int = d.pid
	var f: Dictionary = h.st.foes.get(int(d.fid), {})
	var me: Dictionary = h.st.fighters.get(pid, {})
	if f.is_empty() or me.is_empty() or me.get("down", false) or f.act == "dead" or f.hp <= 0.0:
		return
	var to: Vector2 = d.to
	var there := Vector2(f.x, f.y)
	if d.gun:
		var id := String(d.id)
		var g: Dictionary = Gear.GUNS[id]
		var dir := (there - to).angle()
		var info := {"perks": Gear.held(h.company(pid)).traits, "of": g.shots, "extra": 1.0, "flash": true}
		if h.kit(pid).pin:
			info.pin = true
		for i: int in g.shots:
			var way: float = dir + (i - (g.shots - 1) * 0.5) * g.spread / maxf(1.0, g.shots - 1)
			var mine := info.duplicate()
			mine.merge({"spd": g.speed, "left": g.range / g.speed, "dmg": float(d.n), "posture": g.posture,
				"pierce": 0 if g.has("blast") else int(g.pierce) + int(Arsenal.stat(h, pid, "pierce")), "blast": g.get("blast", 0.0), "how": "gun"})
			Arsenal.add_shot(h, Attacks.gun_shot(id), to + Vector2.from_angle(dir) * 0.5, way, pid, 0, mine)
		h.emit({"kind": "shot", "cid": pid, "gun": id, "at": to, "dir": dir, "flash": true})
		return
	var more := {"flash": true}
	var n := float(d.n)
	var posture := float(d.posture)
	if h.shielded(f, to):
		n *= Arsenal.LIGHT
		posture *= Arsenal.LIGHT
		more.blocked = true
	h.add_power(pid, Foes.POWER_TRUST)
	if h.damage(int(d.fid), n, pid, posture, "melee", more) > 0.0 and not more.has("blocked"):
		Arsenal.feed(h, pid)              # 5.10
	if h.st.foes.has(int(d.fid)) and f.act != "dead" and not f.has("fly"):
		h._nudge(f, to)
