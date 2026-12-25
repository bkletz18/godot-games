extends RefCounted
## What the host does with the moves of 5.6: drawn attacks, the ultimates of the three classes and Throw it back.
## A fighter sends {"kind": "move", "what": ...} (see Fighter); the host checks it against what it knows and tells everybody with its own "move" events.
## No class_name on purpose: Foes preloads it. What is running lives in Foes.mv.

const BAR_TRUST := 6.0                # seconds in which the host believes one bar of the meter can fill
const CUT_TRUST := 0.75               # share of CUTS_GAP that must lie between two cuts
const HOLD_MOST := 1.5                # seconds after its last word that a running ultimate is given up
const FROM := ["dash", "volley", "trail", "cuts", "cut", "sheathe", "storm", "spray", "carpet", "blow", "throw"]


static func fresh() -> Dictionary:
	return {"bars": {}, "dash": [], "volleys": [], "cuts": {}, "storms": {}, "carpets": {}, "caught": {}}


## The class a player is seen as: the family with two or more items (Gear.playing)
static func klass(h: Foes, pid: int) -> String:
	return Gear.playing(h.company(pid).get("kit", [])).id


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
	return h.ults.has(pid) or h.mv.cuts.has(pid) or h.mv.storms.has(pid) or h.t - float(h.ult_end.get(pid, -99.0)) < Arsenal.REST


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
	match what:
		"dash":
			var pts := _line(e, at, Foes.LATE + 2.0, Fighter.DRAW_LEN + Fighter.DASH_LEAST)
			if k != "blade" or pts.size() < 2 or not _spend(h, pid, 1.0):
				_no(h, pid, what)
				return
			var weapon := h.owned(pid, "weapon", me.get("weapon", "pipe"))
			var w: Dictionary = Defs.WEAPONS.get(weapon, Defs.WEAPONS.pipe)
			h.mv.dash.append({"pid": pid, "pts": pts, "d": 0.0, "hit": {}, "posture": w.posture * Fighter.DASH_POSTURE,
				"n": w.dmg * Fighter.DASH_DMG * (1.0 + Arsenal.stat(h, pid, "melee")) * Arsenal.hone(h, pid, weapon)})
			h.emit({"kind": "move", "what": "dash", "cid": pid, "at": pts[0], "pts": pts})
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
