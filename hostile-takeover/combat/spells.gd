extends RefCounted
## 6.2: the spells of the classes. Arsenal.cast checks who may cast what and what it costs, then asks here first; the older spells stay in arsenal.gd.
## What lasts is a zone whose kind is the spell's id, so it travels to every player with the state.
## No class_name on purpose: Arsenal preloads it.

const Six := preload("res://combat/six.gd")
const T := {
	"hold": 2.0, "hold_elite": 0.8, "hold_boss": 0.8,                              # injunction
	"blades_r": 2.5, "blades_left": 5.0, "blades": 11.0, "blades_every": 0.5,
	"verdict_r": 3.0, "verdict_wait": 0.8, "verdict": 120.0, "verdict_posture": 80.0,
	"coins": 5, "coins_fan": 0.5,
	"smoke_r": 4.0, "smoke_left": 4.0,
	"bull_time": 6.0, "bull_wait": 0.65,                                           # share of the wait between two shots
	"crash_r": 4.5, "crash_left": 3.0, "crash_every": 0.3, "crash": 9.0,
	"bolt_r": 1.5, "bolt": 12.0,
	"mines": 3, "mines_most": 6, "mines_left": 10.0, "mines_arm": 0.5, "mines_near": 0.8, "mines_r": 2.0, "mine": 42.0,
	"shock_r": 4.0, "shock": 18.0, "shock_posture": 30.0, "shock_push": 3.5,
	"coil_r": 6.0, "coil_left": 8.0, "coil_every": 1.0, "coil": 13.0, "coil_most": 3,
	"barrier_ahead": 2.0, "barrier_half": 2.5, "barrier_left": 6.0,
	"ward_r": 6.0,
	"transfuse_len": 8.0, "transfuse_wide": 0.7, "transfuse": 30.0, "transfuse_part": 0.3, "transfuse_most": 24.0,
	"quarantine_r": 4.0, "quarantine_left": 5.0, "quarantine_every": 0.5, "quarantine": 7.0,
	"orb_r": 3.0, "orb_left": 4.0, "orb_spd": 2.5, "orb_every": 0.4, "orb": 8.0,
	"blizzard_r": 5.0, "blizzard_left": 4.0, "blizzard_every": 0.5, "blizzard": 9.0}


## Everything hostile round a point: hurt once, nests and the parts of a base too. Returns the damage dealt to creatures
static func area(h: Foes, at: Vector2, r: float, n: float, posture: float, pid: int, mark := "") -> float:
	var sum := 0.0
	for fid: int in h.near(at, r):
		sum += h.damage(fid, n, pid, posture, "spell")
		if mark != "" and h.st.foes.has(fid):
			h.brand(fid, mark, pid)
	for id: Variant in h._nests_near(at, r):
		h._hurt_nest(id, n, pid, "spell")
	return sum


static func _zone(h: Foes, id: String, at: Vector2, r: float, left: float, pid: int, power: float, more := {}) -> void:
	left += Arsenal.stat(h, pid, "long_" + id)      # 6.3: skills that make it last
	var z := {"kind": id, "x": at.x, "y": at.y, "r": r, "left": left, "life": left, "tick": 0.0, "cid": pid, "power": power}
	z.merge(more, true)
	h.st.zones.append(z)


## The spell happens. False: it is one of the older ones
static func cast(h: Foes, id: String, pid: int, at: Vector2, dir: float, to: Vector2, power: float) -> bool:
	var ahead := Vector2.from_angle(dir)
	match id:
		"injunction":
			shot(h, "stamp", at + ahead * 0.6, dir, pid, {"power": power, "how": "spell", "hold": T.hold + Arsenal.stat(h, pid, "long_injunction")})
		"blades":
			h.st.zones = h.st.zones.filter(func(z: Dictionary) -> bool: return z.kind != "blades" or int(z.cid) != pid)
			_zone(h, id, at, T.blades_r, T.blades_left, pid, power)
		"verdict":
			_zone(h, id, to, T.verdict_r, T.verdict_wait, pid, power)
		"coins":
			for i in int(T.coins):
				shot(h, "coin", at + ahead * 0.6, dir + (i - (T.coins - 1) * 0.5) * T.coins_fan / (T.coins - 1), pid, {"power": power, "how": "spell", "mark": "pin"})
		"smoke":
			_zone(h, id, to, T.smoke_r, T.smoke_left, pid, power)
		"bull":
			h.mv.bull[pid] = h.t + T.bull_time + Arsenal.stat(h, pid, "long_bull")
		"crash":
			_zone(h, id, to, T.crash_r, T.crash_left, pid, power)
		"mines":
			var mine: Array = h.st.zones.filter(func(z: Dictionary) -> bool: return z.kind == "mines" and int(z.cid) == pid)
			while mine.size() > int(T.mines_most) - int(T.mines):
				h.st.zones.erase(mine.pop_front())
			for i in int(T.mines):
				var p := to + Vector2.from_angle(dir + TAU * i / T.mines) * 1.3
				_zone(h, id, p if h.Moves.open_way(h, at, p) else at + ahead, T.mines_r, T.mines_left, pid, power, {"arm": T.mines_arm})
		"shock":
			for fid: int in h.near(at, T.shock_r):
				h.damage(fid, T.shock * power, pid, T.shock_posture, "blast")
				if h.st.foes.has(fid) and h.st.foes[fid].act != "dead":
					var f: Dictionary = h.st.foes[fid]
					h.shove(fid, (Vector2(f.x, f.y) - at).normalized() * T.shock_push, pid)
			h.blast_stones(at, T.shock_r, T.shock * power, pid)
		"coil":
			h.st.zones = h.st.zones.filter(func(z: Dictionary) -> bool: return z.kind != "coil" or int(z.cid) != pid)
			_zone(h, id, to, T.coil_r, T.coil_left, pid, power, {"tick": 0.4})
		"barrier":
			h.st.zones = h.st.zones.filter(func(z: Dictionary) -> bool: return z.kind != "barrier" or int(z.cid) != pid)
			_zone(h, id, at + ahead * T.barrier_ahead, T.barrier_half, T.barrier_left, pid, power, {"dir": dir})
		"ward":                       # the one who casts it has theirs already (Fighter)
			for m: Array in Six.mates(h, pid, at, T.ward_r):
				var p: Dictionary = h.st.fighters[m[1]]
				Six.cover(h, pid, m[1], Vector2(p.x, p.y), true)
		"transfuse":
			var got := 0.0
			for fid: int in h.near(at, T.transfuse_len):
				var f: Dictionary = h.st.foes[fid]
				var rel := (Vector2(f.x, f.y) - at).rotated(-dir)
				var rad := Attacks.radius_of(f)
				if rel.x > -rad and rel.x < T.transfuse_len + rad and absf(rel.y) < T.transfuse_wide + rad and h.Moves.open_way(h, at, Vector2(f.x, f.y)):
					got += h.damage(fid, T.transfuse * power, pid, 8.0, "spell")
			for id_: Variant in h._nests_near(at + ahead * T.transfuse_len * 0.5, 1.0):
				h._hurt_nest(id_, T.transfuse * power, pid, "spell")
			if got > 0.0:
				Six.mend(h, pid, at, minf(T.transfuse_most, got * T.transfuse_part), T.transfuse_len)
		"quarantine":
			_zone(h, id, to, T.quarantine_r, T.quarantine_left, pid, power)
		"orb":
			_zone(h, id, at + ahead, T.orb_r, T.orb_left, pid, power, {"dir": dir})
		"blizzard":
			_zone(h, id, to, T.blizzard_r, T.blizzard_left, pid, power)
		_:
			return false
	return true


## One of its shots
static func shot(h: Foes, kind: String, at: Vector2, dir: float, pid: int, info: Dictionary) -> void:
	Arsenal.add_shot(h, kind, at, dir, pid, 0, info)


## Held in place by the Lawyer's Injunction: it neither moves nor strikes. A boss is only slowed
static func hold(h: Foes, fid: int, time: float) -> void:
	var f: Dictionary = h.st.foes.get(fid, {})
	if f.is_empty() or f.act in ["dead", "held", "sleep"] or f.hp <= 0.0:
		return
	if Attacks.FOES[f.kind].get("boss", false) or int(f.get("elite", 0)) == 2:
		f.slow = maxf(f.slow, T.hold_boss)
		return
	f["halt"] = time * (T.hold_elite / T.hold if int(f.get("elite", 0)) == 1 else 1.0)
	if f.act != "stagger":
		f.atk = {}
		h._act(f, "flinch")


## Is it time for the next bite of this zone?
static func _due(z: Dictionary, dt: float, every: float) -> bool:
	z.tick -= dt
	if z.tick > 0.0:
		return false
	z.tick += every
	return true


static func step(h: Foes, z: Dictionary, dt: float) -> void:
	var at := Vector2(z.x, z.y)
	var pid := int(z.get("cid", 0))
	var power: float = z.get("power", 1.0)
	match z.kind:
		"blades":                     # they go where the Lawyer goes
			var p: Dictionary = h.st.fighters.get(pid, {})
			if p.is_empty() or p.get("down", false):
				z.left = 0.0
				return
			z.x = p.x
			z.y = p.y
			if _due(z, dt, T.blades_every):
				area(h, Vector2(p.x, p.y), z.r, T.blades * power, 4.0, pid)
		"verdict":
			if z.left <= 0.0:
				h.emit({"kind": "boom", "at": at, "r": z.r})
				area(h, at, z.r, T.verdict * power, T.verdict_posture, pid)
		"crash":
			if _due(z, dt, T.crash_every):
				area(h, at, z.r, T.crash * power, 3.0, pid, "pin")
		"mines":
			if z.arm > 0.0:
				z.arm -= dt
			elif z.left <= 0.0 or not h.near(at, T.mines_near).is_empty():
				z.left = 0.0
				Arsenal.boom(h, at, z.r, T.mine * power, 24.0, pid, "blast")
		"coil":
			if _due(z, dt, T.coil_every):
				var hit := 0
				for fid: int in h.near(at, z.r):
					var f: Dictionary = h.st.foes.get(fid, {})
					if hit >= int(T.coil_most) or f.is_empty() or f.act == "sleep" or not h.Moves.open_way(h, at, Vector2(f.x, f.y)):
						continue
					hit += 1
					h.emit({"kind": "move", "what": "zap", "cid": pid, "at": at, "to": Vector2(f.x, f.y), "fid": fid})
					Six.zap(h, fid, T.coil * power, pid, 4.0)
				if hit == 0:
					z.tick = 0.15
		"barrier":
			var side := Vector2.from_angle(z.dir).orthogonal() * float(z.r)
			for i in range(h.st.shots.size() - 1, -1, -1):
				var s: Dictionary = h.st.shots[i]
				if s.cid != 0:
					continue
				var now := Vector2(s.x, s.y)
				var next: Vector2 = now + Vector2.from_angle(s.dir) * float(s.get("spd", Attacks.SHOTS[s.kind].spd)) * dt * 1.5
				if Geometry2D.segment_intersects_segment(now, next, at - side, at + side) != null:
					h.emit({"kind": "move", "what": "barrier", "cid": pid, "at": now})
					h.shot_info.erase(s.id)
					h.st.shots.remove_at(i)
			for fid: int in h.near(at, z.r):
				var f: Dictionary = h.st.foes[fid]
				var p := Vector2(f.x, f.y)
				if Geometry2D.get_closest_point_to_segment(p, at - side, at + side).distance_to(p) < 0.4 + Attacks.radius_of(f) and not Attacks.FOES[f.kind].get("boss", false):
					f.slow = maxf(f.slow, 0.5)
		"quarantine":
			if _due(z, dt, T.quarantine_every):
				area(h, at, z.r, T.quarantine * power, 2.0, pid, "dose")
		"orb":
			var next: Vector2 = at + Vector2.from_angle(z.dir) * T.orb_spd * dt
			if h.Moves.open_way(h, at, next):
				z.x = next.x
				z.y = next.y
			if _due(z, dt, T.orb_every):
				area(h, Vector2(z.x, z.y), z.r, T.orb * power, 2.0, pid)
		"blizzard":
			if _due(z, dt, T.blizzard_every):
				area(h, at, z.r, T.blizzard * power, 2.0, pid)
				for fid: int in h.near(at, z.r):
					h.st.foes[fid].slow = maxf(h.st.foes[fid].slow, 0.8)
