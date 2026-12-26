extends RefCounted
## What the signature abilities (data/signature.gd) do in a fight, and what counts towards them. Host only. Three doors lead in here:
## hit() from Forged.after for every hit of an item, told() from Own.tell for every word about an item's attack, died() from Foes._die.
## Whatever an ability does itself comes a moment later (Own.later) and is more.plain, so it sets nothing else off and never runs inside another hit.
## Counting: "deed" events, which Sim.Smith.deed writes into players[pid].mastery.
## No class_name on purpose: Own and Forged preload it.

const Table := preload("res://data/signature.gd")
const Own := Arsenal.Own
const SOON := 0.07               # seconds until what an ability adds comes


## What is remembered of a player's weapon: streaks, charges, times
static func memo(h: Foes, pid: int, id: String) -> Dictionary:
	return h.mv.get_or_add("signature", {}).get_or_add("%d/%s" % [pid, id], {})


## And of what a player did to one creature with it
static func mind(h: Foes, fid: int, pid: int, id: String) -> Dictionary:
	var f: Dictionary = h.st.foes[fid]
	return h._mind(fid, f).get_or_add("signature", {}).get_or_add("%d/%s" % [pid, id], {})



## One plain use of it: a whole pull of the trigger, or one ordinary blow
static func base(h: Foes, pid: int, id: String) -> float:
	var d: Dictionary = Own.of(id)
	return float(d.dmg) * int(d.get("shots", 1)) * Own.worth(h, pid, id)


# ---- counting ----

static func deed(h: Foes, pid: int, id: String, step: int, n := 1) -> void:
	var b := Table.book(h.company(pid), id)
	if b[0] == step and step < Table.MOST:
		h.emit({"kind": "deed", "pid": pid, "id": id, "step": step, "n": n})


static func _counts(h: Foes, pid: int, id: String, what: String) -> bool:
	return Table.ALL[id].deed[0] == what


# ---- the three doors ----

## n: the damage it dealt. alive: it is still standing
static func hit(h: Foes, fid: int, pid: int, id: String, how: String, n: float, more: Dictionary, alive: bool) -> void:
	if not Table.ALL.has(id):
		return
	var f: Dictionary = h.st.foes[fid]
	if more.has("sig"):                   # a shot that an ability sent out sets off nothing more
		if id == "wand" and alive and f.slow > 0.0 and Table.rank(h.company(pid), id) >= Table.MOST:
			Own.Six.freeze(h, fid, pid)
		return
	var there := Vector2(f.x, f.y)
	var p: Dictionary = h.st.fighters.get(pid, {})
	var me := Vector2(p.get("x", f.x), p.get("y", f.y))
	var far := me.distance_to(there) - Attacks.radius_of(f)
	var heavy: bool = more.has("lvl") or how == "heavy" or how == "blast" and Gear.WEAPONS.has(id)
	var m := memo(h, pid, id)
	# everybody one attack hits comes in the same moment
	if float(m.get("same_t", -9.0)) != h.t:
		m["same_t"] = h.t
		m["same"] = []
	var fresh_: bool = not fid in m.same
	if fresh_:
		m.same.append(fid)
	# ---- the deed
	var what: Array = Table.ALL[id].deed
	var key := String(what[0])
	var done := false
	if key == "hit":
		done = true
	elif key == "heavy":
		done = heavy
	elif key.begins_with("far:"):
		done = far >= float(key.trim_prefix("far:")) - 0.001
	elif key.begins_with("near:"):
		done = far <= float(key.trim_prefix("near:"))
	elif key == "crowd":
		done = fresh_ and m.same.size() == 3
	elif key == "ice":
		done = f.get("ice", 0.0) > 0.0
	elif key.begins_with("stack:"):
		done = Own.on(f, id) >= float(key.trim_prefix("stack:"))
	elif key == "fourth":
		done = more.has("fourth")
	if done and (key == "crowd" or h._now_and_then("deed%d_%d%s" % [pid, fid, id], 0.12)):
		deed(h, pid, id, 0)
	var rank := Table.rank(h.company(pid), id)
	if rank > 0:
		_hit(h, fid, f, pid, id, n, more, heavy, alive, there, me, far, m, rank)


## Own.tell: something happened in this item's attack
static func told(h: Foes, pid: int, id: String, what: String, at: Vector2, more: Dictionary) -> void:
	if pid <= 0 or what == "sig" or not Table.ALL.has(id):
		return
	if _counts(h, pid, id, "tell:" + what) and not more.has("sig"):
		deed(h, pid, id, 0)
	var rank := Table.rank(h.company(pid), id)
	if rank > 0:
		_told(h, pid, id, what, at, more, memo(h, pid, id), rank)


## It fell. by: whoever gets the kill
static func died(h: Foes, fid: int, f: Dictionary, by: int) -> void:
	if by <= 0 or f.cid != 0 or not h._ai.has(fid):
		return
	var with: Dictionary = h._ai[fid].get("with", {})
	var boss: bool = Attacks.FOES[f.kind].get("boss", false)
	var big := Table.BIG if boss else 1 if int(f.get("elite", 0)) > 0 else 0
	for pid: int in with:                 # everybody who fought it with something has that something counted for a big one, the kill itself for one
		if big > 0 and float(f.get("dealt", {}).get(pid, 0.0)) >= float(f.max) * 0.1:
			deed(h, pid, with[pid], 2, big)
	var id := String(with.get(by, ""))
	if id == "" or not Table.ALL.has(id):
		return
	deed(h, by, id, 1)
	if _counts(h, by, id, "burning") and f.get("burn", 0.0) > 0.0:
		deed(h, by, id, 0)
	var rank := Table.rank(h.company(by), id)
	if rank > 0:
		_died(h, fid, f, by, id, Vector2(f.x, f.y), memo(h, by, id), rank)


# ---- what they are made of ----

static func _val(id: String, rank: int) -> float:
	return float(Table.ALL[id].v[rank - 1])


static func show(h: Foes, pid: int, id: String, at: Vector2, r := 1.4, more := {}) -> void:
	var e := {"r": r}
	e.merge(more)
	Own.tell(h, pid, id, "sig", at, e)


## One more hit on the same creature. then: what happens to it afterwards
static func again(h: Foes, pid: int, id: String, fid: int, n: float, then := Callable(), wait := SOON) -> void:
	Own.later(h, wait, func() -> void:
		if Own.alive(h, fid):
			show(h, pid, id, Own.place(h, fid), 0.8, {"fid": fid})
			Own.hit(h, pid, id, fid, n, 1.0, Vector2.INF, {"plain": true, "light": true})
			if then.is_valid() and Own.alive(h, fid):
				then.call(fid))


## Everybody in a circle. not_these: who is left out. then: what happens to each one that still stands
static func burst(h: Foes, pid: int, id: String, at: Vector2, r: float, n: float, then := Callable(), wait := SOON, not_these: Array = [], posture := 5.0) -> void:
	Own.later(h, wait, func() -> void:
		show(h, pid, id, at, r)
		for fid: int in h.near(at, r):
			if not fid in not_these and Own.alive(h, fid):
				if n > 0.0:
					Own.hit(h, pid, id, fid, n, posture, Vector2.INF, {"plain": true, "light": true})
				if then.is_valid() and Own.alive(h, fid):
					then.call(fid))


static func _others(h: Foes, at: Vector2, r: float, most: int, not_these: Array = []) -> Array:
	var out := h.near(at, r).filter(func(o: int) -> bool: return not o in not_these and Own.alive(h, o) and not h.st.foes[o].act in ["held", "sleep"])
	out.sort_custom(func(a: int, b: int) -> bool: return Own.place(h, a).distance_squared_to(at) < Own.place(h, b).distance_squared_to(at))
	return out.slice(0, most)


## How often in a row: goes up by one, and starts again after a pause
static func _streak(m: Dictionary, h: Foes, pause: float, most: int, key := "streak") -> int:
	m[key] = 1 if h.t - float(m.get(key + "_t", -99.0)) > pause else mini(most, int(m.get(key, 0)) + 1)
	m[key + "_t"] = h.t
	return m[key]


## Once for a moment, however many pellets there were
static func _once(m: Dictionary, h: Foes, key: String, every := 0.12) -> bool:
	if h.t - float(m.get(key, -99.0)) < every:
		return false
	m[key] = h.t
	return true


static func _halt(h: Foes, fid: int, time: float) -> void:
	var f: Dictionary = h.st.foes[fid]
	if Own.big(f) or f.act in ["held", "sleep"]:
		Own.slow(h, fid, time)
		return
	f["halt"] = maxf(float(f.get("halt", 0.0)), time * (0.5 if int(f.get("elite", 0)) == 1 else 1.0))


## The friend of ours who needs it most, or yourself
static func _hurt_most(h: Foes, pid: int, at: Vector2, r: float) -> int:
	var best := pid
	var low := 2.0
	for o: int in h.st.fighters:
		var p: Dictionary = h.st.fighters[o]
		if h.firm(o) == h.firm(pid) and not p.get("down", false) and (o == pid or Vector2(p.x, p.y).distance_to(at) <= r) and float(p.hp) / maxf(1.0, p.max) < low:
			low = float(p.hp) / maxf(1.0, p.max)
			best = o
	return best


static func _homing(h: Foes, pid: int, id: String, what: String, at: Vector2, n: float, fid: int, far := 11.0) -> void:
	var there := Own.place(h, fid)
	show(h, pid, id, at, 0.6)
	Own.shot(h, pid, id, what, at, (there - at).angle(), n, 4.0, 13.0, far, {"after": fid, "sig": true})


# ---- hits ----

static func _hit(h: Foes, fid: int, f: Dictionary, pid: int, id: String, n: float, more: Dictionary, heavy: bool, alive: bool, there: Vector2, me: Vector2, far: float, m: Dictionary, rank: int) -> void:
	var v := _val(id, rank)
	var top := rank >= Table.MOST
	var a := mind(h, fid, pid, id)
	var ahead := (there - me).normalized() if there != me else Vector2.RIGHT
	match id:
		"sabre":
			if heavy:
				a["cut"] = h.t + 4.0
			elif float(a.get("cut", -9.0)) > h.t:
				a.erase("cut")
				if top:
					burst(h, pid, id, there, 2.2, n * v, Callable(), 0.12)
				else:
					again(h, pid, id, fid, n * v, Callable(), 0.12)
		"spear":
			if not heavy and far >= 2.0:
				again(h, pid, id, fid, n * v)
				Own.hit(h, pid, id, fid, 0.01, 8.0, Vector2.INF, {"plain": true, "light": true})
				if top:
					var end := there + ahead * 3.4
					Own.later(h, SOON, func() -> void:
						show(h, pid, id, end, 0.8, {"from": there})
						for o: int in _others(h, there.lerp(end, 0.5), 2.2, 6, [fid]):
							Own.hit(h, pid, id, o, n * 0.7, 6.0, Vector2.INF, {"plain": true, "light": true}))
		"glaive":
			if heavy:
				if float(m.get("charge", 0)) < 5.0:
					m["charge"] = int(m.get("charge", 0)) + 1
			elif int(m.get("charge", 0)) > 0 or float(m.get("swing", -9.0)) == h.t:
				if float(m.get("swing", -9.0)) != h.t:
					m["swing"] = h.t
					m["worth"] = int(m.charge)
					m["charge"] = 0
					if top and int(m.worth) >= 5:
						Own.shot(h, pid, id, "saw", me + ahead * 0.8, ahead.angle(), base(h, pid, id) * 0.6, 8.0, 15.0, 8.0, {"home": true, "pierce": 99, "sig": true, "rad": 0.7})
				again(h, pid, id, fid, n * v * int(m.worth))
		"scales":
			if not heavy:
				for o: int in h.near(there, 14.0):
					if o != fid and Own.on(h.st.foes[o], id) > 0.0:
						again(h, pid, id, o, n * v)
		"returner":
			if a.has("out") and h.t - float(a.out) > 0.12 and h.t - float(a.out) < 2.5 and not heavy:
				a.erase("out")
				again(h, pid, id, fid, n * v)
				if top:
					for o: int in _others(h, there, 5.0, 1, [fid]):
						again(h, pid, id, o, n * 0.6)
			elif not heavy:
				a["out"] = h.t
		"cards":
			if alive and Own.on(f, id) >= 5.0 and _once(a, h, "bleed"):
				_bleed(h, fid, f, pid, v)
				show(h, pid, id, there, 0.8, {"fid": fid})
		"writ":
			if not heavy and alive and _once(m, h, "beside", 0.4):
				burst(h, pid, id, there, 3.0, n * v, func(o: int) -> void:
					if top:
						_halt(h, o, 1.0), SOON, [fid])
		"pistol":
			if more.has("fourth"):
				for o: int in _others(h, there, 7.0, 1, [fid]):
					again(h, pid, id, o, n * v)
					h.emit({"kind": "chain", "pts": [there, Own.place(h, o)], "small": true})
		"ticker":
			if alive and _count(a, h, 10, 1.2):
				if top:
					burst(h, pid, id, there, 2.6, n * v)
				else:
					again(h, pid, id, fid, n * v)
		"shotgun":
			if far <= 2.8:
				a["close"] = h.t
				again(h, pid, id, fid, n * v)
		"magnum":
			var up := int(m.get("bull", 0)) if float(m.get("bull_t", -99.0)) + 8.0 > h.t else 0
			if up > 0:
				again(h, pid, id, fid, n * v * up)
		"ledger", "launcher", "cluster", "globe", "ball", "contract", "watch":
			if id == "globe" and top and alive and not heavy:
				for z: Dictionary in Own.zones_of(h, pid, id, "storm"):
					if float(z.r) >= 5.4:
						Own.Six.freeze(h, fid, pid)
		"daggers":
			if heavy:
				m["behind"] = h.t
			elif h.t - float(m.get("behind", -99.0)) < 2.4:
				again(h, pid, id, fid, n * v)
		"bayonet":
			if heavy and alive:
				a["rounds"] = int(v)
			elif int(a.get("rounds", 0)) > 0 and _once(a, h, "round", 0.2):
				a.rounds -= 1
				var bang := base(h, pid, id) * 0.6
				if top and a.rounds == 0:
					burst(h, pid, id, there, 2.6, bang * 1.8)
				else:
					again(h, pid, id, fid, bang)
		"knuckles":
			if not heavy and _once(m, h, "punch") and _count(m, h, 5, 2.0):
				again(h, pid, id, fid, n * v, func(o: int) -> void:
					if top:
						Own.trip(h, o, 0.9), 0.14)
		"flamer":
			if alive and _count(a, h, 12, 1.5):
				again(h, pid, id, fid, n * v)
				if top:
					Own._patch(h, pid, there)
		"case":
			if not heavy and int(m.get("fed", 0)) > 0 and _once(m, h, "slap"):
				m.fed -= 1
				again(h, pid, id, fid, n * v * mini(3, int(m.get("ate", 1))))
		"pipe":
			if heavy and alive:
				Own.later(h, 0.45, func() -> void:
					if h.st.foes.has(fid):
						burst(h, pid, id, Own.place(h, fid), 2.2, base(h, pid, id) * v, Callable(), 0.0))
		"ripper":
			if not heavy:
				var up := _streak(a, h, 0.7, 11) - 1
				if up > 0:
					again(h, pid, id, fid, n * v * up)
				if top and up >= 10:
					for o: int in _others(h, there, 2.4, 3, [fid]):
						again(h, pid, id, o, n)
		"wrecker":
			if heavy:
				var up := int(m.get("turn", 0)) if h.t - float(m.get("turn_t", -99.0)) < 1.6 else 0
				if _once(m, h, "turned", 0.2):
					up = _streak(m, h, 1.6, 7, "turn") - 1
				else:
					up = maxi(0, up - 1)
				if up > 0:
					again(h, pid, id, fid, n * v * up)
				if top and up >= 6 and _once(a, h, "bang", 0.3):
					burst(h, pid, id, there, 2.0, base(h, pid, id) * 0.35, Callable(), SOON, [fid])
		"wrench":
			if Own.on(f, id) > 0.0 and not heavy:
				for o: int in _others(h, there, 7.0, 2 if top else 1, [fid]):
					show(h, pid, id, Own.place(h, o), 0.6, {"from": there})
					again(h, pid, id, o, n * v, Callable(), 0.15)
		"grinder":
			if heavy:
				for o: int in _others(h, there, 5.0, 1, [fid]):
					show(h, pid, id, Own.place(h, o), 0.6, {"from": there})
					again(h, pid, id, o, n * v, func(x: int) -> void:
						if top:
							h.ignite(x, 5.0, pid))
				if top and alive:
					h.ignite(fid, 5.0, pid)
		"magnet":
			m["scrap"] = mini(6, int(m.get("scrap", 0)) + 1)
			if _once(m, h, "throw", 0.25):
				m["throws"] = int(m.get("throws", 0)) + 1
				if m.throws >= 3 and m.scrap > 1:
					var pieces: int = m.scrap
					m.throws = 0
					m.scrap = 0
					var full := top and pieces >= 6
					burst(h, pid, id, there, 3.4 if full else 1.8, base(h, pid, id) * v * pieces)
		"rivet":
			if Own.on(f, id) >= 4.0:
				for o: int in h.near(there, 12.0):
					if o != fid and Own.on(h.st.foes[o], id) >= 4.0:
						again(h, pid, id, o, n * v)
						if top:
							Own.slow(h, o, 1.0)
		"arc":
			for z: Dictionary in Own.zones_of(h, pid, id, "fence"):
				var side := Vector2.from_angle(z.dir) * float(z.r)
				var mid := Vector2(z.x, z.y)
				if Geometry2D.get_closest_point_to_segment(there, mid - side, mid + side).distance_to(there) < 3.2 and _once(m, h, "fence", 0.5):
					Own.later(h, SOON, func() -> void:
						show(h, pid, id, mid, 1.2)
						h.emit({"kind": "chain", "pts": [mid - side, mid, mid + side]})
						for o: int in h.near(mid, float(z.r) + 1.4):
							var p := Own.place(h, o)
							if Own.alive(h, o) and Geometry2D.get_closest_point_to_segment(p, mid - side, mid + side).distance_to(p) < 1.4 + Attacks.radius_of(h.st.foes[o]):
								Own.hit(h, pid, id, o, base(h, pid, id) * v, 8.0, Vector2.INF, {"plain": true})
								if top and Own.alive(h, o) and _once(mind(h, o, pid, id), h, "stun", 3.0):
									_halt(h, o, 0.6))
		"spiker":
			var up := _streak(m, h, 0.7, 6) - 1 if n > base(h, pid, id) * 0.4 else 0      # the row of spikes on the ground is no spike that flies
			if up > 0:
				again(h, pid, id, fid, n * v * up)
		"rail":
			var up := _streak(m, h, 0.35, 6) - 1
			m["last"] = fid
			m["line"] = up
			if up > 0 and _once(m, h, "ends", 0.3):
				Own.later(h, 0.35, func() -> void:
					var last := int(m.last)
					if Own.alive(h, last):
						var much: float = n * v * int(m.line)
						if top:
							burst(h, pid, id, Own.place(h, last), 2.4, much * 0.4, Callable(), 0.0, [last])
						again(h, pid, id, last, much, Callable(), 0.0))
		"tube":
			if not _once(m, h, "shell", 0.2):
				pass
			elif there.distance_to(m.get("spot", Vector2.INF)) < 3.0:
				var up := _streak(m, h, 6.0, 6) - 1
				again(h, pid, id, fid, n * v * up)
				if top and up >= 5:
					m.streak = 1
					for i in 3:
						Own.lob(h, pid, id, me, there + Vector2.from_angle(TAU * i / 3.0) * 1.2, base(h, pid, id) * 0.5, 1.8)
			else:
				m["streak"] = 1
				m["streak_t"] = h.t
			m["spot"] = there
		"sprayer":
			if alive and h.t > float(a.get("rest", -9.0)) and _count(a, h, 8, 1.5):
				a["rest"] = h.t + v + 4.0
				_halt(h, fid, v)
				show(h, pid, id, there, 1.0, {"fid": fid})
				if top:
					again(h, pid, id, fid, n * 8.0, Callable(), v)
		"needle":
			if _once(m, h, "mend", 0.1):
				show(h, pid, id, me, 0.7, {"from": there})
				Own._mend_one(h, pid, _hurt_most(h, pid, me, 10.0), v)
			if top and alive and heavy and f.get("bleed", 0.0) > 1.0:
				var all: float = f.bleed
				f.bleed = 0.0
				again(h, pid, id, fid, all)
		"vials":
			if a.get("had", {}).size() >= 3:
				a.had = {}
				burst(h, pid, id, there, 2.8, n * v, func(o: int) -> void:
					if top:
						for kind: String in ["acid", "ice", "fire"]:
							Own._vial(h, pid, o, kind), 0.15)
		"heart":
			var up := int(m.get("beats", 0))
			if up > 1 and h.t - float(m.get("beats_t", -9.0)) < 0.1:
				again(h, pid, id, fid, n * v * (up - 1))
		"drip":
			for z: Dictionary in Own.zones_of(h, pid, id, "stand"):
				if there.distance_to(Vector2(z.x, z.y)) <= float(z.r) + 2.5 and not heavy:
					again(h, pid, id, fid, n * v)
					if top and _once(m, h, "mend", 0.3):
						Own._mend_one(h, pid, _hurt_most(h, pid, there, 6.0), 2.0)
		"bonesaw":
			if alive and Own.on(f, id) >= 7.0 and f.get("bleed", 0.0) > 2.0 and _once(a, h, "deep", 0.2):
				var out: float = float(f.bleed) * v
				f.bleed -= out
				again(h, pid, id, fid, out)
				if top:
					Own._mend_one(h, pid, pid, out * 0.1)
		"crutch":
			if f.act == "stagger":
				again(h, pid, id, fid, n * v)
		"paddles":
			if not heavy and alive:
				a["volts"] = mini(4, int(a.get("volts", 0)) + 1)
			elif int(a.get("volts", 0)) > 0:
				var out: float = base(h, pid, id) * v * int(a.volts)
				a.volts = 0
				if top:
					burst(h, pid, id, there, 2.8, out * 0.6, Callable(), SOON, [fid])
				again(h, pid, id, fid, out)
		"wand":
			if _count(m, h, 7, 99.0):
				for o: int in _others(h, there, 9.0, 3, [fid]):
					_homing(h, pid, id, "spark", there, n * v, o)
		"storm":
			if alive and _once(a, h, "hits", 0.1) and _count(a, h, 3, 6.0) and _once(m, h, "thunder", 0.4):
				var on_: Array = [there]
				if top:
					for o: int in _others(h, there, 6.0, 1, [fid]):
						on_.append(Own.place(h, o))
				for i in on_.size():
					var spot: Vector2 = on_[i]
					Own.later(h, 0.2 + i * 0.15, func() -> void:
						Own.tell(h, pid, id, "bolt", spot, {"r": 1.6, "sig": true}))
					burst(h, pid, id, spot, 1.7, base(h, pid, id) * v * (1.0 if i == 0 else 0.6), Callable(), 0.22 + i * 0.15)
		"icicle":
			for z: Dictionary in Own.zones_of(h, pid, id, "wall"):
				var spot := Vector2(z.x, z.y)
				if z.left > 0.05 and float(z.life) - float(z.left) > 0.3 and spot.distance_to(there) < 4.0:
					z.left = 0.0
					burst(h, pid, id, spot, 4.2, base(h, pid, id) * v, func(o: int) -> void:
						Own.slow(h, o, 1.5)
						if top:
							Own.trip(h, o, 0.9), 0.15)
		"cane":
			if not heavy and (f.get("ice", 0.0) > 0.0 or f.slow > 0.0):
				a["ice"] = h.t if f.get("ice", 0.0) > 0.0 else -9.0
				again(h, pid, id, fid, n * v)
		"scythe":
			if m.same.size() == 3:
				for o: int in m.same:
					again(h, pid, id, o, n * v)
			elif m.same.size() > 3:
				again(h, pid, id, fid, n * v)


## Adds one, and is true on every so-manieth
static func _count(m: Dictionary, h: Foes, every: int, pause: float) -> bool:
	if _streak(m, h, pause, every, "count") < every:
		return false
	m["count"] = 0
	return true


static func _bleed(h: Foes, fid: int, f: Dictionary, pid: int, n: float) -> void:
	f.bleed = minf(60.0, float(f.get("bleed", 0.0)) + n)
	h._mind(fid, f).bleed_by = pid


# ---- what its attack tells ----

static func _told(h: Foes, pid: int, id: String, what: String, at: Vector2, more: Dictionary, m: Dictionary, rank: int) -> void:
	var v := _val(id, rank)
	var top := rank >= Table.MOST
	var n := base(h, pid, id)
	var dir := float(more.get("dir", 0.0))
	var ahead := Vector2.from_angle(dir)
	match id + "/" + what:
		"gavel/knock":
			if int(more.get("n", 0)) == 2:
				burst(h, pid, id, at, 4.4, n * v, func(o: int) -> void:
					if top:
						Own.trip(h, o, 1.0), 0.4)
		"ball/crit":
			burst(h, pid, id, at, 2.6, n * v, Callable(), SOON)
			if top:
				for o: int in _others(h, at, 8.0, 1, [int(more.get("fid", 0))]):
					Own.later(h, 0.1, func() -> void:
						Own.cling(h, o, id, Own.T.ball_time)
						Own.tell(h, pid, id, "mark", Own.place(h, o), {"fid": o}))
		"bar/land":
			if top:
				Own.later(h, 0.2, func() -> void:
					for o: int in _others(h, at, 5.0, 8):
						Own.drag(h, pid, o, at, 0.6))
			burst(h, pid, id, at, 2.8, n * v, Callable(), 0.6, [], 30.0)
		"launcher/burst":
			for i in int(v):
				var spot := at + Vector2.from_angle(TAU * i / v + h.rng.randf()) * 2.6
				burst(h, pid, id, spot, 1.7, n * 0.9, func(o: int) -> void:
					if top:
						h.ignite(o, 8.0, pid), 0.35 + i * 0.1)
		"case/swallow":
			m["ate"] = mini(3, (int(m.get("ate", 0)) if h.t - float(m.get("ate_t", -99.0)) < 0.5 else 0) + 1)
			m["ate_t"] = h.t
			m["fed"] = 3
			if top and _once(m, h, "spit", 1.0):
				Own.later(h, 0.5, func() -> void:
					for o: int in _others(h, at, 9.0, 3):
						_homing(h, pid, id, "bone", more.get("to", at), n * 0.8, o))
		"skull/heavy":
			Own.later(h, 0.15, func() -> void:
				_ghosts(h, pid, at, n * 0.7, int(v)))
		"pipe/back":
			if top:
				burst(h, pid, id, at, 2.4, n * 0.8)
		"hammer/crater":
			for i in 2 if top else 1:
				burst(h, pid, id, at, 4.6 + i * 1.6, n * v * (1.0 - i * 0.25), func(o: int) -> void: Own.slow(h, o, 1.0), 0.35 + i * 0.3)
		"breaker/split":
			var end: Vector2 = more.get("to", at)
			for i in 3:
				var spot := at.lerp(end, (i + 0.5) / 3.0)
				var seen := memo(h, pid, id)
				Own.later(h, 0.55 + i * 0.12, func() -> void:
					if i == 0:
						seen["done"] = []
					show(h, pid, id, spot, 1.8)
					for o: int in h.near(spot, 1.8):
						if not o in seen.get("done", []) and Own.alive(h, o):
							seen.get_or_add("done", []).append(o)
							Own.hit(h, pid, id, o, n * v, 8.0, Vector2.INF, {"plain": true, "light": true})
							if top and Own.alive(h, o):
								Own.trip(h, o, 0.9))
		"cable/crack":
			if _count(m, h, 3, 99.0):
				Own.later(h, SOON, func() -> void: Own.fork(h, at, _others(h, at, 3.4, 5)))
				burst(h, pid, id, at, 3.4, n * v, func(o: int) -> void:
					if top:
						h.brand(o, "short", pid))
		"watch/lands":
			burst(h, pid, id, at, 3.2, float(more.get("n", 0.0)) * v, func(o: int) -> void:
				if top:
					_halt(h, o, 0.8), SOON, [int(more.get("fid", 0))])
		"spiker/nail":
			if top:
				burst(h, pid, id, at, 2.8, n * 0.8)
		"dart/overdose":
			var doses := v
			if h.st.foes.has(int(more.get("fid", 0))):
				mind(h, int(more.fid), pid, id)["had"] = h.t
			for o: int in _others(h, at, 4.0, 2, [int(more.get("fid", 0))]):
				Own.later(h, SOON, func() -> void:
					Own.cling(h, o, id, Own.T.poison_time, doses, 8.0)
					show(h, pid, id, Own.place(h, o), 0.8, {"from": at}))
		"ledger/burst", "flushot/sneeze":      # it had these when it died, if it dies of this
			if h.st.foes.has(int(more.get("fid", 0))):
				mind(h, int(more.fid), pid, id)["had"] = h.t
		"contract/tie":
			for fid: int in more.get("fids", []):
				if h.st.foes.has(fid):
					mind(h, fid, pid, id)["tied"] = [more.fids.filter(func(o: int) -> bool: return o != fid), h.t + Own.T.tie_left]
		"vials/acid", "vials/ice", "vials/fire":
			for o: int in h.near(at, 1.9):
				mind(h, o, pid, id).get_or_add("had", {})[what] = true
		"heart/beat":
			var up := _streak(m, h, 1.9, 5, "beats")
			if top and up >= 5:
				for one: Variant in h.st.fighters:
					var p: Dictionary = h.st.fighters[one]
					if h.firm(one) == h.firm(pid) and not p.get("down", false) and Vector2(p.x, p.y).distance_to(at) <= 6.0:
						Own._mend_one(h, pid, one, 3.0)
		"heart/pulse":
			m["beats"] = 0
		"crutch/trip":
			if top:
				var near_ := _others(h, at, 3.0, 2)
				for o: int in near_:
					if h.st.foes[o].act != "stagger":
						Own.later(h, 0.15, func() -> void:
							Own.trip(h, o, 0.7)
							show(h, pid, id, Own.place(h, o), 1.0))
						break
		"shard/break":
			if float(more.get("n", 0.0)) >= 4.0 and _once(m, h, "ring", 0.3):
				for i in int(v):
					var way := TAU * i / v
					Own.later(h, SOON, func() -> void:
						Own.shot(h, pid, id, "light" if top else "chip", at + Vector2.from_angle(way) * 0.7, way, n * 0.8, 3.0, 16.0, 7.0, {"sig": true}))
				show(h, pid, id, at, 1.6)
		"stormorb/heavy":
			var to: Vector2 = more.get("to", at)
			for i in int(v):
				Own.later(h, 0.35 + i * 0.12, func() -> void:
					var from := at
					for z: Dictionary in Own.zones_of(h, pid, id, "orb"):
						from = Vector2(z.x, z.y)
					var on_ := _others(h, from, 7.0, 6)
					if on_.is_empty():
						on_ = _others(h, to, 7.0, 6)
					if on_.is_empty():
						return
					var first: int = on_[i % on_.size()]
					var all := [first]
					if top and on_.size() > 1:
						all.append(on_[(i + 1) % on_.size()])
					Own.fork(h, from, all)
					show(h, pid, id, Own.place(h, first), 0.7)
					for o: int in all:
						Own.hit(h, pid, id, o, n * 0.55, 4.0, Vector2.INF, {"plain": true}))
		"fan/heavy":
			Own.later(h, 0.75, func() -> void:
				var at_ := Own._where(h, pid, at)
				show(h, pid, id, at_ + ahead * 3.0, 3.0, {"from": at_})
				for o: int in h.near(at_, 6.5):
					var way := Own.place(h, o) - at_
					if Own.alive(h, o) and absf(angle_difference(dir, way.angle())) < 0.7:
						Own.hit(h, pid, id, o, n * v, 12.0, Vector2.INF, {"plain": true, "light": true})
						if Own.alive(h, o):
							Own.slow(h, o, 1.0)
							if top:
								Own.Six.freeze(h, o, pid))
		"mace/smash":
			for z: Dictionary in Own.zones_of(h, pid, id, "crystal"):
				var spot := Vector2(z.x, z.y)
				if spot.distance_to(at) < 6.0:
					h.st.zones.erase(z)
					burst(h, pid, id, spot, 2.2, n * v, Callable(), 0.12)
					if top:
						h.emit({"kind": "move", "what": "mana", "cid": pid, "at": spot, "for": [pid], "n": Own.T.crystal})


static func _ghosts(h: Foes, pid: int, at: Vector2, n: float, many: int) -> void:
	var on_ := _others(h, at, 12.0, many)
	for i in many:
		if not on_.is_empty():
			_homing(h, pid, "skull", "light", at + Vector2.from_angle(TAU * i / many) * 0.8, n, on_[i % on_.size()], 14.0)


# ---- what they leave behind ----

static func _died(h: Foes, fid: int, f: Dictionary, pid: int, id: String, at: Vector2, m: Dictionary, rank: int) -> void:
	var v := _val(id, rank)
	var top := rank >= Table.MOST
	var n := base(h, pid, id)
	var a := mind(h, fid, pid, id)
	var had: bool = Own.on(f, id) > 0.0 or not a.get("had") is Dictionary and h.t - float(a.get("had", -9.0)) < 0.3
	match id:
		"edge":
			var chained: bool = h.t - float(m.get("rift", -9.0)) < 0.02      # a rift of this ability killed it
			if not chained or top:
				Own.later(h, 0.35, func() -> void:
					Own.tell(h, pid, id, "cut", at, {"dir": h.rng.randf() * TAU, "sig": true})
					m["rift"] = h.t
					show(h, pid, id, at, 2.4)
					for o: int in h.near(at, 2.4):
						if Own.alive(h, o):
							Own.hit(h, pid, id, o, n * v, 8.0, Vector2.INF, {"plain": true, "light": true}))
		"scales":
			if top and Own.on(f, id) > 0.0:
				for o: int in _others(h, at, 14.0, 8, [fid]):
					if Own.on(h.st.foes[o], id) > 0.0:
						Own.later(h, SOON, func() -> void: Own.trip(h, o, 1.4))
		"cards":
			if top and Own.on(f, id) >= 6.0:
				var cards := Own.on(f, id)
				for o: int in _others(h, at, 7.0, 2, [fid]):
					Own.cling(h, o, id, 12.0, ceilf(cards * 0.5), Own.T.cards_most)
					show(h, pid, id, Own.place(h, o), 0.8, {"from": at})
		"pistol":
			if top:
				Arsenal.magazine(h, pid, id)["own_n"] = 3
		"shotgun":
			if top and h.t - float(a.get("close", -9.0)) < 0.3:
				burst(h, pid, id, at, 3.2, n * 0.5, Callable(), SOON, [fid])
		"magnum":
			var up := mini(3, (int(m.get("bull", 0)) if float(m.get("bull_t", -99.0)) + 8.0 > h.t else 0) + 1)
			m["bull"] = up
			m["bull_t"] = h.t
			show(h, pid, id, at, 1.0)
			if top and up >= 3:
				var c: Dictionary = h.st.get("companies", {}).get(h.firm(pid), {})
				if c.has("cash"):
					c.cash += 80.0
				Own.tell(h, pid, id, "coins", at, {"n": 80.0})
		"ledger":
			if had:
				for o: int in _others(h, at, 6.0, 8 if top else 1, [fid]):
					if Own.on(h.st.foes[o], id) <= 0.0:
						h._mind(o, h.st.foes[o])["debt"] = h.t
					Own.cling(h, o, id, Own.T.debt_time, v, 9.0)
					show(h, pid, id, Own.place(h, o), 0.8, {"from": at})
		"contract":
			var tied: Array = a.get("tied", [[], -9.0])
			if h.t < float(tied[1]):
				for o: int in tied[0]:
					if Own.alive(h, o):
						again(h, pid, id, o, n * v)
						if top:
							for x: int in _others(h, Own.place(h, o), Own.T.tie_far, 1, [o, fid]):
								Own.zone(h, pid, id, "tie", Own.place(h, o), 0.5, Own.T.tie_left, 1.0, {"fids": [o, x]})
								Own.tell(h, pid, id, "tie", Own.place(h, o), {"to": Own.place(h, x), "fids": [o, x], "sig": true})
		"daggers":
			if top and h.t - float(m.get("behind", -99.0)) < 2.4:
				m["behind"] = h.t
				Own._mend_one(h, pid, pid, 4.0)
		"cluster":
			if _once(m, h, "domino", 0.05):
				var i := 0
				for o: int in _others(h, at, 9.0, 2 if top else 1, [fid]):
					Own.later(h, 0.1 + i * 0.1, func() -> void: _lob(h, pid, id, at, o, n / 3.0 * v))
					i += 1
		"skull":
			if top:
				Own.later(h, SOON, func() -> void: _ghosts(h, pid, at, n * 0.7, 1))
		"dart":
			if top and had:
				Own._mend_one(h, pid, pid, 6.0)
		"flushot":
			if had:
				var many := _others(h, at, 3.2, 9, [fid]).size()
				burst(h, pid, id, at, 3.2, n * v * 0.5, func(o: int) -> void: Own.cling(h, o, id, Own.T.sick_time), 0.15, [fid])
				if top and many > 0:
					Own._mend_one(h, pid, pid, 2.0 * many)
		"globe":
			for z: Dictionary in Own.zones_of(h, pid, id, "storm"):
				z.r = minf(5.5, float(z.r) + v)
				z.left = minf(float(z.life) + 4.0, float(z.left) + 1.5)
				show(h, pid, id, Vector2(z.x, z.y), z.r)
		"cane":
			if top and (f.get("ice", 0.0) > 0.0 or h.t - float(a.get("ice", -9.0)) < 0.3):
				for o: int in _others(h, at, 6.0, 1, [fid]):
					Own.later(h, SOON, func() -> void:
						Own.Six.freeze(h, o, pid)
						show(h, pid, id, Own.place(h, o), 1.0, {"from": at}))
		"scythe":
			if top:
				h.emit({"kind": "move", "what": "tips", "for": pid, "hp": 3.0, "mana": 4.0, "at": at})


## A grenade thrown by a body at somebody. What it kills counts as the launcher's, so it goes on
static func _lob(h: Foes, pid: int, id: String, from: Vector2, fid: int, n: float) -> void:
	if not Own.alive(h, fid):
		return
	var spot: Vector2 = Own.place(h, fid)
	Own.tell(h, pid, id, "lob", from, {"to": spot, "t": 0.5})
	burst(h, pid, id, spot, 2.0, n * 1.5, Callable(), 0.5)


## A shell of the Portal cannon burst here
static func shell(h: Foes, pid: int, at: Vector2) -> void:
	var rank := Table.rank(h.company(pid), "cannon")
	if rank <= 0:
		return
	if rank >= Table.MOST:
		Own.later(h, 0.3, func() -> void:
			for o: int in _others(h, at, 4.5, 8):
				Own.drag(h, pid, o, at, 0.8))
	burst(h, pid, "cannon", at, 2.8, base(h, pid, "cannon") * _val("cannon", rank), Callable(), 0.75)
