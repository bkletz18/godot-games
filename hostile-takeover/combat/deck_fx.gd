class_name DeckFx
extends RefCounted
## What the cards on a player's moves do in a fight. The host's side: Foes tells it when a move happened (used, hurt), it works out what the stack does.
## The cards and their numbers are in data/deck.gd. What a card does by itself is in _go and T, what boosters change is in _strength, _on_one and _extras.
##
## Three rules keep it fair (see test/deck.gd):
##   - boosters strengthen what the card does, never the blow, the spell or the ultimate itself,
##   - every move rests a moment before its cards work again (REST),
##   - on a boss a player's cards add at most BOSS_PART of what they deal to him without them, and give back at most BOSS_HEAL a second.
##
## One use of a stack is a dictionary u: {"pid","slot","at": where it happens,"from": where the player stands,"dir","fid": who was struck, or 0,
##   "up": {booster: level},"mul": strength,"reach","last","gen": how many uses led to this one,"hit": {fid: times}}.
## What lasts is a zone {"kind":"card","id": the card,"x","y","r","left","life","cid": pid}, so it travels to everybody. Its use stays here (h.deck.uses).
## Events {"kind":"card","what":"use"|"fx","pid","cid","id","slot","at","dir",...}. With "for": [pid...] the fighter of that player takes it (Fighter.helped).

const REST := {"attack": 3.0, "parry": 2.0, "roll": 4.0, "spell": 4.0, "ultimate": 0.0}
## How strong a card is on each move: an ultimate comes once a minute, a third hit all the time
const WORTH := {"attack": 1.0, "parry": 1.2, "roll": 1.0, "spell": 1.2, "ultimate": 3.0}
const BOSS_PART := 0.2
const BOSS_HEAL := 0.7                 # health and shield a second that a player's cards give back while a boss is awake, at most
const BOSS_HEAL_MOST := 24.0           # and this much at once
const BOSS_FREE := 40.0                # and this much before he was struck at all
const FIGHT := 10.0                    # seconds without a blow, and the next one begins a new fight
const PERFECT := 2.0                   # seconds after a perfect parry in which every move counts as perfectly timed
const GEN := 3                         # how long a chain of uses can get
const FAR := 6.0                       # metres: "far from you"
const NEAR := 6.0                      # "near you"
const TEAM := 14.0                     # "nearby" for team mates
const FOREVER := 900.0
const LEASED := 3                      # things one Eternal lease keeps at once

## r: metres, left: seconds, n: damage, tick: seconds between bites, stun: seconds. First guesses
const T := {
	"burn": {"r": 2.3, "left": 4.0, "tick": 0.5, "n": 5.0}, "cold": {"r": 3.2, "n": 12.0, "slow": 3.0}, "zap": {"r": 8.0, "n": 28.0}, "push": {"r": 3.2, "n": 10.0, "go": 4.5},
	"heal": {"n": 9.0}, "shell": {"n": 22.0, "left": 6.0}, "hole": {"r": 4.0, "left": 2.5, "tick": 0.5, "n": 6.0}, "twin": {"r": 2.4}, "take": {"r": 8.0, "left": 5.0},
	"crop": {"r": 2.8, "left": 4.0, "tick": 0.5, "n": 4.5}, "crow": {"r": 10.0, "left": 3.0}, "fork": {"r": 8.0, "n": 14.0}, "mud": {"r": 3.2, "left": 5.0},
	"hay": {"r": 1.3, "left": 0.7, "spd": 14.0, "n": 16.0, "stun": 0.7}, "bee": {"r": 9.0, "n": 10.0}, "lunch": {"r": 0.9, "left": 12.0, "n": 15.0},
	"thresh": {"r": 2.5, "left": 3.0, "tick": 0.3, "n": 5.0}, "dog": {"r": 8.0, "left": 2.0, "n": 18.0}, "thorn": {"r": 2.4, "left": 5.0, "tick": 0.5, "n": 9.0},
	"tract": {"r": 12.0, "n": 20.0}, "hens": {"r": 4.5, "left": 5.0}, "bulls": {"r": 2.6, "left": 1.1, "spd": 16.0, "n": 30.0}, "twist": {"r": 1.9, "left": 4.0, "tick": 0.5, "n": 8.0, "spd": 4.0},
	"silo": {"r": 3.4, "n": 18.0, "stun": 2.0}, "moon": {"r": 4.2, "left": 4.0, "tick": 0.5, "n": 5.0, "heal": 2.0}, "grab": {"r": 4.0, "left": 6.0},
	"reaper": {"r": 5.0, "n": 16.0, "under": 0.2}, "mother": {"r": 2.8, "left": 6.0, "tick": 1.1, "n": 28.0, "spd": 5.0}, "actgod": {"r": 7.5, "left": 4.0, "tick": 0.3, "n": 15.0},
	"rock": {"r": 1.7, "n": 13.0, "stun": 0.5}, "dust": {"r": 2.8, "left": 6.0, "n": 36.0}, "canary": {"r": 10.0, "left": 4.0}, "pick": {"r": 9.0, "n": 20.0},
	"shard": {"r": 6.0, "n": 13.0, "bleed": 14.0}, "slag": {"r": 8.0, "n": 7.0, "burn": 26.0}, "quake": {"r": 3.4, "n": 9.0, "stun": 0.9}, "hook": {"r": 10.0, "n": 26.0},
	"cart": {"r": 2.7, "left": 0.9, "spd": 14.0, "n": 36.0}, "turret": {"r": 8.0, "left": 5.0, "tick": 0.5, "n": 8.0}, "lance": {"r": 1.3, "n": 28.0, "stun": 0.8},
	"magnet": {"r": 3.6, "left": 3.0}, "cave": {"r": 4.8, "left": 3.0, "tick": 0.25, "n": 9.0}, "forge": {"r": 4.8, "left": 2.0, "tick": 0.25, "n": 7.0},
	"golem": {"r": 2.5, "left": 6.0, "tick": 1.2, "n": 22.0, "spd": 4.0}, "prison": {"r": 3.4, "left": 1.6, "n": 28.0}, "skin": {"left": 12.0},
	"fist": {"r": 3.2, "n": 62.0, "stun": 1.6, "wait": 0.5}, "wyrm": {"r": 2.8, "n": 48.0, "wait": 0.4, "eats": 100.0},
	"boom": {"r": 2.4, "n": 18.0}, "blast": {"r": 2.2, "n": 14.0}}
const GRAB_PART := 0.2                 # Land grab
const CANARY := 1.2


static func fresh() -> Dictionary:
	return {"who": {}, "later": [], "spare": {}, "uses": {}, "n": 0}


## What the host remembers of one player
static func _me(h: Foes, pid: int) -> Dictionary:
	return h.deck.who.get_or_add(pid, {"ready": {}, "uses": {}, "grow": {}, "used": {}, "first": {}, "last": "", "hot": -99.0, "perfect": -99.0, "parry": -99.0,
		"valve": 0, "shots": 0, "still": 0.0, "at": Vector2.INF, "roll": false, "ult": -99.0})


static func _player(h: Foes, pid: int) -> Dictionary:
	return h.st.get("players", {}).get(pid, {})


# ---- what the fight tells us ----

## A move happened. at: where it landed, or the player's own spot
static func used(h: Foes, pid: int, slot: String, at: Vector2, dir: float, fid := 0, perfect := false) -> void:
	var on := Deck.stack(_player(h, pid), slot)
	var me := _me(h, pid)
	if h.t - me.hot > FIGHT:
		me.first = {}
	me.hot = h.t
	if slot == "parry":
		if perfect:
			me.perfect = h.t
	var before: String = me.last
	me.last = slot
	if on.is_empty() or h.t < me.ready.get(slot, -9.0):
		if slot == "parry":
			me.parry = h.t
		return
	var f: Dictionary = h.st.fighters.get(pid, {})
	if f.is_empty() or f.get("down", false):
		return
	me.ready[slot] = h.t + float(REST[slot])
	me.uses[slot] = int(me.uses.get(slot, 0)) + 1
	var up := {}
	var does := []
	for i in on.size():
		if not Deck.CARDS.has(on[i].id):
			continue
		if Deck.is_effect(on[i].id):
			does.append([on[i].id, Deck.PART[Deck.level_in(on, i) - 1]])
		else:
			up[on[i].id] = Deck.level_in(on, i)
	var u := {"pid": pid, "slot": slot, "at": at, "from": Vector2(f.x, f.y), "dir": dir, "fid": fid, "up": up, "does": does, "mul": 1.0, "gen": 0, "hit": {},
		"reach": 1.0 + _n(up, "wide") / 100.0, "last": 1.0 + _n(up, "long") / 100.0}
	u.mul = float(WORTH[slot]) * _hone(h, pid) * _strength(h, u, me, f, perfect or h.t - me.perfect < PERFECT and slot != "parry", before)
	if slot == "parry":
		me.parry = h.t
	me.used[slot] = h.t
	me.first[slot] = true
	if up.has("lease"):                   # the old one ends when the move is used again
		for z: Dictionary in h.st.zones:
			if z.kind == "card" and int(z.cid) == pid and z.get("lease", "") == slot:
				z.left = 0.0
	if up.has("gold"):
		_give(h, u, "hp", [pid], {"hp": -5.0})
	if up.has("supply"):
		for other: String in Deck.SLOTS:
			if other != slot and me.ready.has(other):
				me.ready[other] -= _n(up, "supply")
	h.emit({"kind": "card", "what": "use", "cid": pid, "slot": slot, "id": does[0][0] if not does.is_empty() else "", "at": at, "dir": dir, "rest": REST[slot]})
	if up.has("heavy"):
		_wait(h, 0.6, {"do": "run", "u": u})
	else:
		_run(h, u)


## A creature's blow got through to this player
static func hurt(h: Foes, pid: int) -> void:
	var me := _me(h, pid)
	me.grow = {}
	me.valve = int(me.valve) + 1
	me.hot = h.t


## Bullets have no third hit: every fifth that lands is one
static func shot(h: Foes, pid: int, fid: int, at: Vector2) -> void:
	var me := _me(h, pid)
	me.hot = h.t
	me.shots = int(me.shots) + 1
	if int(me.shots) >= 5:
		var p: Dictionary = h.st.fighters.get(pid, {})
		me.shots = 0
		used(h, pid, "attack", at, p.get("dir", 0.0), fid)


## Called for every blow a player lands on a creature: the coal dust it stands in goes off
static func struck(h: Foes, at: Vector2) -> void:
	for z: Dictionary in h.st.zones:
		if z.kind == "card" and z.id == "dust" and z.left > 0.05 and not z.get("lit", false) and at.distance_to(Vector2(z.x, z.y)) <= z.r + 0.6 and h.deck.uses.has(z.u):
			z["lit"] = true
			z.left = 0.05


## The scarecrow a creature at this spot runs to, {} for none
static func lure(h: Foes, here: Vector2) -> Dictionary:
	for z: Dictionary in h.st.zones:
		if z.kind == "card" and z.id == "crow" and here.distance_to(Vector2(z.x, z.y)) <= z.r:
			return z
	return {}


# ---- how strong ----

static func _n(up: Dictionary, id: String, i := 0) -> float:
	return Deck.n(id, up[id], i) if up.has(id) else 0.0


## Cards keep up with a weapon that was honed, but only half as fast
static func _hone(h: Foes, pid: int) -> float:
	return 1.0 + (Arsenal.hone(h, pid, h.owned(pid, "weapon", "pipe")) - 1.0) * 0.5


## 1.0 plus everything the boosters add, in one sum
static func _strength(h: Foes, u: Dictionary, me: Dictionary, f: Dictionary, perfect: bool, before: String) -> float:
	var up: Dictionary = u.up
	var slot: String = u.slot
	var pid: int = u.pid
	var add := _n(up, "gold") + _n(up, "heavy")
	if up.has("time") and perfect:
		add += _n(up, "time")
	if up.has("grow"):
		me.grow[slot] = int(me.grow.get(slot, 0)) + 1
		add += minf(150.0, _n(up, "grow") * (int(me.grow[slot]) - 1))
	if up.has("early") and not me.first.has(slot):
		add += _n(up, "early")
	if up.has("fresh") and float(f.get("hp", 0.0)) >= float(f.get("max", 1.0)) - 0.5:
		add += _n(up, "fresh")
	if up.has("rain") and float(f.get("hp", 0.0)) < float(f.get("max", 1.0)) / 3.0:
		add += _n(up, "rain")
	if up.has("turf") and _on_own_land(h, pid, u.from):
		add += _n(up, "turf")
	if up.has("union"):
		add += minf(_n(up, "union", 1), _n(up, "union") * h.Moves.Six.mates(h, pid, u.from, TEAM).size())
	if up.has("rotate") and before != "" and before != slot:
		add += _n(up, "rotate")
	if up.has("bumper") and int(me.uses[slot]) % 5 == 0:
		add += _n(up, "bumper")
	if up.has("squat") and float(me.still) >= 1.0:
		add += _n(up, "squat")
	if up.has("valve"):
		add += minf(_n(up, "valve", 1), _n(up, "valve") * int(me.valve))
		me.valve = 0
	if up.has("double") and h.t - float(me.parry) < 2.0:
		add += _n(up, "double")
	if up.has("hazard"):
		add += minf(_n(up, "hazard", 1), _n(up, "hazard") * _near(h, u.from, NEAR).size())
	if up.has("lode") and h.rng.randf() < 1.0 / 6.0:
		add += _n(up, "lode")
	if up.has("steam"):
		add += minf(_n(up, "steam", 1), _n(up, "steam") * floorf(minf(60.0, h.t - float(me.used.get(slot, h.t - 60.0))) / 5.0))
	if up.has("sole") and up.size() == 1:
		add += _n(up, "sole")
	return 1.0 + add / 100.0


static func _on_own_land(h: Foes, pid: int, at: Vector2) -> bool:
	var claim := Vector2i((at / Defs.CELL / Defs.CLAIM).floor())
	return int(h.st.get("claims", {}).get("%d,%d" % [claim.x, claim.y], 0)) == h.firm(pid)


# ---- one use ----

static func _run(h: Foes, u: Dictionary) -> void:
	if not h.st.fighters.has(u.pid):
		return
	_effects(h, u)
	_extras(h, u)


static func _effects(h: Foes, u: Dictionary) -> void:
	for d: Array in u.does:
		var x := u.duplicate()
		x.hit = {}
		x.mul = u.mul * d[1]
		_go(h, d[0], x)


## The same use somewhere else or weaker. It never starts another round of extras
static func _again(u: Dictionary, part: float, more := {}) -> Dictionary:
	var x := u.duplicate()
	x.mul = u.mul * part
	x.gen = int(u.gen) + 1
	x.hit = {}
	x.merge(more, true)
	return x


static func _extras(h: Foes, u: Dictionary) -> void:
	var up: Dictionary = u.up
	var pid: int = u.pid
	if up.has("jump"):
		var left := int(_n(up, "jump"))
		for fid: int in _nearest(h, u.at, 9.0, left + 1, [u.fid]):
			var f: Dictionary = h.st.foes[fid]
			var there := Vector2(f.x, f.y)
			if left > 0 and there.distance_to(u.at) > 0.4:
				left -= 1
				h.emit({"kind": "card", "what": "fx", "id": "jump", "cid": pid, "at": u.at, "to": there})
				_wait(h, 0.15, {"do": "effects", "u": _again(u, 1.0, {"at": there, "fid": fid})})
	if up.has("fault"):
		for side: float in [-1.0, 1.0]:
			_wait(h, 0.12, {"do": "effects", "u": _again(u, _n(up, "fault") / 100.0, {"at": u.at + Vector2.from_angle(u.dir + PI * 0.5 * side) * 3.0, "dir": u.dir + 0.6 * side, "fid": 0})})
	if up.has("copy"):
		_wait(h, 0.5, {"do": "effects", "u": _again(u, _n(up, "copy") / 100.0)})
	if up.has("shift") and int(_me(h, pid).uses[u.slot]) % 4 == 0:
		_wait(h, 0.3, {"do": "effects", "u": _again(u, 1.0)})
	if up.has("seed"):
		_zone(h, "seed", u, u.at, 0.6, 4.0)
		_wait(h, 4.0, {"do": "effects", "u": _again(u, 1.0)})
	if up.has("family"):
		var mates: Array = h.Moves.Six.mates(h, pid, u.from, TEAM)
		if not mates.is_empty():
			var p: Dictionary = h.st.fighters[mates[0][1]]
			var there := Vector2(p.x, p.y)
			var on: Array = _nearest(h, there, 5.0, 1, [])
			h.emit({"kind": "card", "what": "fx", "id": "family", "cid": pid, "at": u.from, "to": there})
			_effects(h, _again(u, _n(up, "family") / 100.0, {"from": there, "dir": p.dir, "fid": on[0] if not on.is_empty() else 0,
				"at": Vector2(h.st.foes[on[0]].x, h.st.foes[on[0]].y) if not on.is_empty() else there}))
	if up.has("blast"):
		_wait(h, 0.35, {"do": "blast", "u": _again(u, Deck.PART[int(up.blast) - 1])})
	if up.has("hat"):
		_give(h, u, "hat", [pid], {"less": _n(up, "hat") / 100.0, "t": 2.0})
	if up.has("leave"):
		_give(h, u, "leave", [pid], {"safe": 0.5 * Deck.PART[int(up.leave) - 1]})


static func _wait(h: Foes, time: float, what: Dictionary) -> void:
	what["t"] = h.t + time
	h.deck.later.append(what)


# ---- the effects ----

static func _go(h: Foes, id: String, u: Dictionary) -> void:
	var pid: int = u.pid
	var at: Vector2 = u.at
	var from: Vector2 = u.from
	var d: Dictionary = T[id]
	var r: float = d.get("r", 0.0) * u.reach
	var left: float = d.get("left", 0.0) * u.last
	var ahead := Vector2.from_angle(u.dir)
	var fx := {"kind": "card", "what": "fx", "id": id, "cid": pid, "at": at, "from": from, "dir": u.dir, "r": r, "t": left}
	match id:
		"burn", "crop", "hole", "mud", "moon", "grab", "crow", "actgod", "dust", "cave":
			_zone(h, id, u, at if id != "actgod" else from, r, left * _longer(u, id))
			if id == "crow":
				for fid: int in _near(h, at, r):
					h._mind(fid, h.st.foes[fid]).look = 0.0
		"lunch":
			_zone(h, id, u, at.move_toward(from, 1.5) if at != from else at + ahead * 1.6, r, left)
		"turret":
			_zone(h, id, u, from + ahead * 1.2, r, left)
		"thresh", "magnet", "forge", "golem", "mother":
			_zone(h, id, u, from if id in ["thresh", "magnet", "forge"] else from + ahead * 1.4, r, left * _longer(u, id), {"dir": u.dir})
		"twist":
			_zone(h, id, u, at, r, left, {"dir": u.dir})
		"thorn":
			_zone(h, id, u, from.lerp(at, 0.6) if from.distance_to(at) > 2.0 else from + ahead * 1.8, r, left, {"dir": u.dir})
		"hay", "bulls", "cart":
			_zone(h, id, u, from + ahead * (0.8 if id != "bulls" else -4.0), r, d.left * (u.last if id != "cart" else 1.0), {"dir": u.dir})
		"cold":
			for fid: int in _burst(h, u, at, r, d.n, 14.0):
				_slow(h, fid, d.slow * u.last)
			h.emit(fx)
		"zap":
			var to := []
			for fid: int in _nearest(h, at, r, 2, []):
				to.append(Vector2(h.st.foes[fid].x, h.st.foes[fid].y))
				_hit(h, u, fid, d.n, 10.0)
			if to.is_empty():
				_stone(h, u, at, 2.0, d.n)
			fx["pts"] = to
			h.emit(fx)
		"push":
			for fid: int in _burst(h, u, at, r, d.n, 30.0):
				_throw(h, u, fid, from, d.go * sqrt(u.mul))
			h.emit(fx)
		"heal":
			_give(h, u, id, _team(h, u), {"hp": d.n * u.mul, "at": from})
		"shell":
			_give(h, u, id, _team(h, u), {"shield": d.n * u.mul, "t": left, "at": from})
		"twin":
			_wait(h, 0.3, {"do": "twin", "u": u})
			h.emit(fx)
		"take":
			for fid: int in _nearest(h, at, r, 6, []):
				var f: Dictionary = h.st.foes[fid]
				if Attacks.FOES[f.kind].get("boss", false) or int(f.get("elite", 0)) == 2 or f.has("lead") or f.act in ["held", "dead"] or f.has("rider"):
					continue
				f["hired"] = minf(15.0, left * u.mul)
				f.cid = h.firm(pid)
				f.target = 0
				f.home = Vector2(f.x, f.y)
				f.atk = {}
				h._ai.erase(fid)
				h._act(f, "idle")
				fx.at = Vector2(f.x, f.y)
				fx["fid"] = fid
				h.emit(fx)
				break
		"fork":
			for i in 3:
				_wait(h, 0.25 + i * 0.15, {"do": "fork", "u": u, "i": i})
			h.emit(fx)
		"bee":
			for i in 5:
				_wait(h, 0.1 + i * 0.16, {"do": "bee", "u": u, "i": i})
		"dog", "canary", "slag", "prison", "lance":
			var who := _nearest(h, at, maxf(r, 6.0), 1, [], u.fid)
			if who.is_empty():
				return
			var fid: int = who[0]
			var f: Dictionary = h.st.foes[fid]
			fx.at = Vector2(f.x, f.y)
			fx["fid"] = fid
			match id:
				"dog":
					_stun(h, fid, left)
					_hit(h, u, fid, d.n, 10.0)
				"canary":
					f["canary"] = minf(20.0, left * u.mul)
				"slag":
					h.ignite(fid, d.burn * u.mul, pid)
					_hit(h, u, fid, d.n, 6.0)
				"prison":
					_stun(h, fid, left)
					_wait(h, left, {"do": "shatter", "u": _again(u, 1.0, {"at": fx.at}), "fid": fid})
				"lance":
					for o: int in _burst(h, u, fx.at, r, d.n, 40.0):
						_throw(h, u, o, from, 1.2)
						_stun(h, o, d.stun)
			h.emit(fx)
		"tract", "hook":
			var who := _nearest(h, from, r, 99, []) if id == "tract" else _ahead(h, from, u.dir, r, 0.6)
			if who.is_empty():
				return
			var fid: int = who.back() if id == "tract" else who[0]
			var there := Vector2(h.st.foes[fid].x, h.st.foes[fid].y)
			fx.at = there
			fx["fid"] = fid
			h.emit(fx)
			if id == "tract":
				h.launch(fid, (from - there), pid, from, true)
			else:
				_give(h, u, id, [pid], {"tow": there + (from - there).normalized() * (Attacks.radius_of(h.st.foes[fid]) + 1.0)})
			_hit(h, u, fid, d.n, 24.0)
		"hens":
			for fid: int in _near(h, at, r):
				h.st.foes[fid]["hens"] = left * u.mul
			h.emit(fx)
		"silo", "quake":
			for fid: int in _burst(h, u, at if id == "silo" else from, r, d.n, 24.0):
				_stun(h, fid, d.stun * u.last)
			if id == "quake":
				fx.at = from
			h.emit(fx)
		"reaper":
			for fid: int in _near(h, at, r):
				var f: Dictionary = h.st.foes[fid]
				if f.hp < f.max * d.under and not Attacks.FOES[f.kind].get("boss", false):
					_kill(h, u, fid)
				else:
					_hit(h, u, fid, d.n, 12.0)
			h.emit(fx)
		"rock":
			for i in 4:
				_wait(h, 0.1 + i * 0.12, {"do": "rock", "u": u, "i": i})
			h.emit(fx)
		"pick", "shard":
			for fid: int in (_ahead(h, from, u.dir, r, 0.0, 0.9) if id == "pick" else _ahead(h, from, u.dir, r, 0.5)):
				_hit(h, u, fid, d.n, 10.0)
				if id == "shard" and h.st.foes.has(fid):
					_bleed(h, u, fid, d.bleed * u.mul)
			_stone(h, u, from + ahead * 1.5, 1.6, d.n)
			h.emit(fx)
		"skin":
			_give(h, u, id, [pid], {"guard": 3, "t": d.left * u.last * maxf(1.0, u.mul), "at": from})
		"fist", "wyrm":
			h.emit(fx)
			_wait(h, d.wait, {"do": id, "u": u})


## Effects without damage get their strength as time
static func _longer(u: Dictionary, id: String) -> float:
	return clampf(u.mul, 0.5, 3.0) if id in ["crow", "mud", "grab", "magnet"] else 1.0


## What was put off: a second blow, a rock on its way
static func _due(h: Foes, x: Dictionary) -> void:
	var u: Dictionary = x.u
	var pid: int = u.pid
	if not h.st.fighters.has(pid):
		return
	var ahead := Vector2.from_angle(u.dir)
	match x.do:
		"run":
			_run(h, u)
		"effects":
			_effects(h, u)
		"twin":
			var w: Dictionary = Defs.WEAPONS.get(h.owned(pid, "weapon", "pipe"), Defs.WEAPONS.pipe)
			var n: float = {"attack": w.dmg * 1.5, "parry": 30.0, "roll": 24.0, "spell": 44.0, "ultimate": 90.0}[u.slot] * 0.5
			_burst(h, u, u.at, T.twin.r * u.reach, n, 14.0)
		"fork":
			var who := _nearest(h, u.at, T.fork.r, 3, [])
			if not who.is_empty():
				var fid: int = who[int(x.i) % who.size()]
				h.emit({"kind": "card", "what": "fx", "id": "poke", "cid": pid, "at": Vector2(h.st.foes[fid].x, h.st.foes[fid].y), "from": u.from, "dir": u.dir, "r": 1.0, "t": 0.0})
				_hit(h, u, fid, T.fork.n, 10.0)
		"bee":
			var who := _nearest(h, u.at, T.bee.r, 1, [], u.fid)
			if not who.is_empty():
				var fid: int = who[0]
				h.emit({"kind": "card", "what": "fx", "id": "bee", "cid": pid, "at": Vector2(h.st.foes[fid].x, h.st.foes[fid].y), "from": u.from, "dir": u.dir, "r": 0.8, "t": 0.0})
				_hit(h, u, fid, T.bee.n, 3.0)
		"rock":
			var p: Vector2 = u.from + ahead * (1.6 + 1.7 * int(x.i))
			for fid: int in _burst(h, u, p, T.rock.r * u.reach, T.rock.n, 20.0):
				_stun(h, fid, T.rock.stun)
		"shatter":
			var f: Dictionary = h.st.foes.get(x.fid, {})
			var there: Vector2 = Vector2(f.x, f.y) if not f.is_empty() else u.at
			h.emit({"kind": "card", "what": "fx", "id": "shatter", "cid": pid, "at": there, "from": u.from, "dir": u.dir, "r": T.prison.r * u.reach, "t": 0.0})
			_burst(h, u, there, T.prison.r * u.reach, T.prison.n, 26.0)
		"fist":
			for fid: int in _burst(h, u, u.at, T.fist.r * u.reach, T.fist.n, 70.0):
				_stun(h, fid, T.fist.stun * u.last)
			h.emit({"kind": "card", "what": "fx", "id": "fist_land", "cid": pid, "at": u.at, "from": u.from, "dir": u.dir, "r": T.fist.r * u.reach, "t": 0.0})
		"wyrm":
			for fid: int in _near(h, u.at, T.wyrm.r * u.reach):
				var f: Dictionary = h.st.foes[fid]
				if f.max <= T.wyrm.eats and int(f.get("elite", 0)) == 0:
					_kill(h, u, fid)
				else:
					_hit(h, u, fid, T.wyrm.n, 40.0)
			_stone(h, u, u.at, T.wyrm.r, T.wyrm.n)
		"blast":
			var b: Dictionary = T.blast
			_burst(h, u, u.at, b.r * u.reach, b.n, 14.0)
			h.emit({"kind": "boom", "at": u.at, "r": b.r * u.reach})


# ---- hitting ----

## Hostile creatures round a point. One that sleeps is left alone, or a card would wake a boss
static func _near(h: Foes, at: Vector2, r: float) -> Array:
	return h.near(at, r).filter(func(fid: int) -> bool: return h.st.foes[fid].act != "sleep" and h.st.foes[fid].hp > 0.0)


static func _nearest(h: Foes, at: Vector2, r: float, most: int, without: Array, first := 0) -> Array:
	var all := _near(h, at, r).filter(func(fid: int) -> bool: return not fid in without)
	all.sort_custom(func(a: int, b: int) -> bool:
		if (a == first) != (b == first):
			return a == first
		return at.distance_squared_to(Vector2(h.st.foes[a].x, h.st.foes[a].y)) < at.distance_squared_to(Vector2(h.st.foes[b].x, h.st.foes[b].y)))
	return all.slice(0, most)


## In front of a player, nearest first: inside a fan (half: radians) or a straight band (wide: metres to each side)
static func _ahead(h: Foes, from: Vector2, dir: float, far: float, half: float, wide := 0.0) -> Array:
	return _nearest(h, from, far, 99, []).filter(func(fid: int) -> bool:
		var f: Dictionary = h.st.foes[fid]
		var rel := (Vector2(f.x, f.y) - from).rotated(-dir)
		var rad := Attacks.radius_of(f)
		if wide > 0.0:
			return rel.x > -rad and absf(rel.y) < wide + rad
		return rel.length() < rad + 0.8 or absf(rel.angle()) < half + atan2(rad, rel.length()))


## Everything round a point once. Returns the creatures that are still there
static func _burst(h: Foes, u: Dictionary, at: Vector2, r: float, n: float, posture: float) -> Array:
	var who := _near(h, at, r)
	var alone := who.size() == 1
	for fid: int in who:
		_hit(h, u, fid, n, posture, alone)
	_stone(h, u, at, r, n)
	return who.filter(func(fid: int) -> bool: return h.st.foes.has(fid) and h.st.foes[fid].act != "dead")


## Nests, anchors and the walls of a base
static func _stone(h: Foes, u: Dictionary, at: Vector2, r: float, n: float) -> void:
	for id: Variant in h._nests_near(at, r):
		h._hurt_nest(id, n * u.mul, u.pid, "spell")


## What the boosters add against this one creature, as a share
static func _on_one(u: Dictionary, f: Dictionary, fid: int, alone: bool) -> float:
	var up: Dictionary = u.up
	var add := 0.0
	if up.has("boss") and Attacks.FOES[f.kind].get("boss", false):
		add += _n(up, "boss")
	if up.has("range") and Vector2(f.x, f.y).distance_to(u.from) > FAR:
		add += _n(up, "range")
	if up.has("rust") and (Attacks.FOES[f.kind].has("opens") or f.kind in ["bulwark", "brute", "enforcer"] or Attacks.FOES[f.kind].has("shield")):
		add += _n(up, "rust")
	if up.has("vein") and (f.slow > 0.0 or f.act == "stagger" or f.get("halt", 0.0) > 0.0 or f.get("ice", 0.0) > 0.0):
		add += _n(up, "vein")
	if up.has("middle") and alone:
		add += _n(up, "middle")
	if up.has("down") and (u.hit.is_empty() or u.hit.has(fid) and u.hit.keys()[0] == fid):
		add += _n(up, "down")
	if up.has("bulk"):
		add += minf(_n(up, "bulk", 1), _n(up, "bulk") * u.hit.size())
	return add / 100.0


## One creature takes damage from a card. Returns what it really took
static func _hit(h: Foes, u: Dictionary, fid: int, n: float, posture: float, alone := true) -> float:
	var f: Dictionary = h.st.foes.get(fid, {})
	if f.is_empty() or f.act == "dead" or f.hp <= 0.0 or f.cid != 0:
		return 0.0
	var pid: int = u.pid
	var boss: bool = Attacks.FOES[f.kind].get("boss", false)
	n *= u.mul + u.mul * _on_one(u, f, fid, alone)
	var first: bool = not u.hit.has(fid)
	u.hit[fid] = int(u.hit.get(fid, 0)) + 1
	if boss:
		var mine: Dictionary = f.get_or_add("carded", {})
		if float(f.dealt.get(pid, 0.0)) < float(mine.get(pid, 0.0)):
			mine.erase(pid)               # he healed up and the count began again
		var room: float = BOSS_FREE + BOSS_PART * (float(f.dealt.get(pid, 0.0)) - float(mine.get(pid, 0.0))) - float(mine.get(pid, 0.0))
		n = minf(n, room / (Attacks.CRIT if f.act == "stagger" else 1.0))
		if n < 1.0:
			return 0.0
	var at := Vector2(f.x, f.y)
	h._mind(fid, f)
	var got := h.damage(fid, n, pid, posture * minf(2.0, sqrt(u.mul)) * (0.5 if boss else 1.0), "card")
	if boss and f.has("carded"):
		f.carded[pid] = float(f.carded.get(pid, 0.0)) + got
	var up: Dictionary = u.up
	if up.has("heart") and got > 0.0:
		_give(h, u, "hp", [pid], {"hp": got * _n(up, "heart") / 100.0})
	if first:                             # once for each creature a use touches
		if up.has("kick"):
			_give(h, u, "mana", _team(h, u), {"mana": _n(up, "kick")})
		if up.has("refine"):
			_give(h, u, "ult", [pid], {"ult": 2.0 * Deck.PART[int(up.refine) - 1]})
		if up.has("whet") and got > 0.0:
			_bleed(h, u, fid, got * _n(up, "whet") / 100.0)
		if up.has("gravel"):
			_slow(h, fid, Deck.PART[int(up.gravel) - 1])
		if up.has("toe") and f.act != "dead":
			_throw(h, u, fid, u.from, 2.2 * Deck.PART[int(up.toe) - 1])
	if f.act == "dead" or f.hp <= 0.0:
		_killed(h, u, at)
	return got


## Straight out, whatever it has left
static func _kill(h: Foes, u: Dictionary, fid: int) -> void:
	var f: Dictionary = h.st.foes[fid]
	var at := Vector2(f.x, f.y)
	h.damage(fid, f.hp * 2.0 + 1.0, u.pid, 0.0, "card")
	if not h.st.foes.has(fid) or f.act == "dead" or f.hp <= 0.0:
		_killed(h, u, at)


static func _killed(h: Foes, u: Dictionary, at: Vector2) -> void:
	var up: Dictionary = u.up
	if up.has("harv"):
		_give(h, u, "hp", _team(h, u), {"hp": _n(up, "harv")})
	if up.has("petty"):
		var sim: Object = h._sim.get_ref()
		if sim is Sim:
			sim.pay(h.firm(u.pid), 15.0 * Deck.PART[int(up.petty) - 1], "Petty cash", false, at)
	if int(u.gen) >= GEN:
		return
	if up.has("boom"):
		h.emit({"kind": "boom", "at": at, "r": T.boom.r})
		_burst(h, _again(u, Deck.PART[int(up.boom) - 1] / maxf(1.0, sqrt(u.mul))), at, T.boom.r, T.boom.n, 16.0)
	if up.has("react"):
		_wait(h, 0.2, {"do": "effects", "u": _again(u, 0.4 + 0.2 * int(up.react), {"at": at, "fid": 0})})


static func _slow(h: Foes, fid: int, time: float) -> void:
	var f: Dictionary = h.st.foes.get(fid, {})
	if not f.is_empty():
		f.slow = maxf(f.slow, time * (0.5 if Attacks.FOES[f.kind].get("boss", false) else 1.0))


static func _stun(h: Foes, fid: int, time: float) -> void:
	Arsenal.Spells.hold(h, fid, time)


static func _throw(h: Foes, u: Dictionary, fid: int, from: Vector2, far: float) -> void:
	var f: Dictionary = h.st.foes.get(fid, {})
	if f.is_empty():
		return
	var way := Vector2(f.x, f.y) - from
	h.launch(fid, (way.normalized() if way.length() > 0.1 else Vector2.from_angle(u.dir)) * minf(far, 9.0), u.pid, from, true)


static func _bleed(h: Foes, u: Dictionary, fid: int, n: float) -> void:
	var f: Dictionary = h.st.foes.get(fid, {})
	if f.is_empty() or f.act == "dead":
		return
	f.bleed = minf(80.0, f.get("bleed", 0.0) + (n if not Attacks.FOES[f.kind].get("boss", false) else n * 0.25))
	h._mind(fid, f).bleed_by = u.pid


# ---- players ----

## Who gets the healing, the shield or the mana: the player, with Sharecropper the whole team
static func _team(h: Foes, u: Dictionary) -> Array:
	var out := [u.pid]
	if u.up.has("share"):
		for m: Array in h.Moves.Six.mates(h, u.pid, u.from, 40.0):
			out.append(m[1])
	return out


## How much of this healing the player's cards still have to give in a boss fight. It fills up again with time
static func _spare(h: Foes, pid: int, n: float) -> float:
	var had: Array = h.deck.spare.get(pid, [h.t, BOSS_HEAL_MOST])
	var left := minf(BOSS_HEAL_MOST, float(had[1]) + maxf(0.0, h.t - float(had[0])) * BOSS_HEAL)
	var got := minf(n, left)
	h.deck.spare[pid] = [h.t, left - got]
	return got


## Players look after their own health, so the host only tells them (Fighter.helped)
static func _give(h: Foes, u: Dictionary, id: String, whom: Array, what: Dictionary) -> void:
	if int(h.st.get("boss", 0)) != 0:
		for k: String in ["hp", "shield"]:
			if float(what.get(k, 0.0)) > 0.0:
				what[k] = _spare(h, int(u.pid), float(what[k]))
	what.merge({"kind": "card", "what": "give", "id": id, "cid": u.pid, "for": whom})
	if not what.has("at"):
		what["at"] = u.from
	h.emit(what)


# ---- what stays ----

static func _zone(h: Foes, id: String, u: Dictionary, at: Vector2, r: float, left: float, more := {}) -> void:
	var mine: Array = h.st.zones.filter(func(z: Dictionary) -> bool: return z.kind == "card" and int(z.cid) == int(u.pid) and z.id == id)
	var most := 1 if id in ["thresh", "magnet", "forge", "golem", "mother", "crow"] else 6
	while mine.size() >= most:
		h.st.zones.erase(mine.pop_front())
	h.deck.n += 1
	var z := {"kind": "card", "id": id, "x": at.x, "y": at.y, "r": r, "left": left, "life": left, "cid": u.pid, "u": h.deck.n}
	if u.up.has("lease") and id in ["burn", "crop", "mud", "moon", "grab", "crow", "dust", "cave", "thorn", "turret", "lunch", "hole", "twist", "actgod"]:
		var kept: Array = h.st.zones.filter(func(o: Dictionary) -> bool: return o.kind == "card" and int(o.cid) == int(u.pid) and o.has("lease") and o.left > 0.0)
		if kept.size() < LEASED:
			z.left = FOREVER
			z.life = FOREVER
			z["lease"] = u.slot
	z.merge(more)
	h.st.zones.append(z)
	h.deck.uses[z.u] = {"u": u, "tick": 0.0, "r": r, "hit": {}}


## A zone's own turn, from Arsenal.step_zones
static func step_zone(h: Foes, z: Dictionary, dt: float) -> void:
	var own: Dictionary = h.deck.uses.get(z.get("u", 0), {})
	if own.is_empty():                    # from a save: nobody knows any more how strong it was
		z.left = 0.0
		return
	var u: Dictionary = own.u
	var id: String = z.id
	var d: Dictionary = T.get(id, {})
	var at := Vector2(z.x, z.y)
	var p: Dictionary = h.st.fighters.get(int(z.cid), {})
	if u.up.has("fert") and z.r < own.r * 2.2 and "ground" in Deck.tags(id):
		z.r += own.r * 0.3 * Deck.PART[int(u.up.fert) - 1] * dt
	if id in ["thresh", "magnet", "forge"]:
		if p.is_empty() or p.get("down", false):
			z.left = 0.0
			return
		at = Vector2(p.x, p.y)
		z.x = at.x
		z.y = at.y
		if id == "forge":
			z.dir = p.get("dir", z.dir)
	own.tick -= dt
	var bite: bool = d.has("tick") and own.tick <= 0.0
	if bite:
		own.tick += d.tick
	match id:
		"burn", "crop", "thresh":
			if bite:
				_burst(h, u, at, z.r, d.n, 3.0)
		"hole":
			for fid: int in _near(h, at, z.r):
				h.pull(fid, at, dt * 1.8)
			if bite:
				_burst(h, u, at, z.r, d.n, 3.0)
		"mud":
			for fid: int in _near(h, at, z.r):
				_slow(h, fid, 0.4)
		"moon":
			if bite:
				_burst(h, u, at, z.r, d.n, 2.0)
				var whom := []
				for o: int in h.st.fighters:
					var f: Dictionary = h.st.fighters[o]
					if h.firm(o) == h.firm(u.pid) and not f.get("down", false) and (u.up.has("share") or Vector2(f.x, f.y).distance_to(at) <= z.r):
						whom.append(o)
				if not whom.is_empty():
					_give(h, u, "hp", whom, {"hp": d.heal * minf(2.5, u.mul)})
		"lunch":
			for o: int in h.st.fighters:
				var f: Dictionary = h.st.fighters[o]
				if Vector2(f.x, f.y).distance_to(at) <= z.r + 0.5 and not f.get("down", false) and h.firm(o) == h.firm(u.pid) and float(f.get("hp", 0.0)) < float(f.get("max", 1.0)):
					_give(h, u, "heal", _team(h, u) if u.up.has("share") else [o], {"hp": d.n * u.mul, "at": at})
					z.left = 0.0
					break
		"actgod", "cave":
			if bite:
				var who := _near(h, at, z.r)
				var spot: Vector2 = at + Vector2.from_angle(h.rng.randf() * TAU) * z.r * sqrt(h.rng.randf())
				if not who.is_empty() and h.rng.randf() < 0.75:
					var f: Dictionary = h.st.foes[who[h.rng.randi() % who.size()]]
					spot = Vector2(f.x, f.y)
				h.emit({"kind": "card", "what": "fx", "id": id + "_hit", "cid": u.pid, "at": spot, "from": at, "dir": h.rng.randf() * TAU, "r": 1.5, "t": 0.0})
				for fid: int in _burst(h, u, spot, 1.5, d.n, 14.0):
					if id == "actgod":
						_slow(h, fid, 1.0)
		"thorn":
			var side := Vector2.from_angle(float(z.dir) + PI * 0.5) * float(z.r)
			for fid: int in _near(h, at, z.r + 0.5):
				var f: Dictionary = h.st.foes[fid]
				var there := Vector2(f.x, f.y)
				var by := Geometry2D.get_closest_point_to_segment(there, at - side, at + side)
				if by.distance_to(there) > 0.6 + Attacks.radius_of(f):
					continue
				if bite:
					_hit(h, u, fid, d.n, 6.0)
				if h.st.foes.has(fid) and f.act != "dead" and not Attacks.FOES[f.kind].get("boss", false):
					h.shove(fid, (there - by).normalized() * dt * 6.0, 0)      # it can't get through
		"hay", "bulls", "cart":
			var next: Vector2 = at + Vector2.from_angle(z.dir) * d.spd * dt
			if not h.Moves.open_way(h, at, next) and id != "bulls":
				z.left = 0.0
			else:
				z.x = next.x
				z.y = next.y
				at = next
			for fid: int in _near(h, at, z.r):
				if own.hit.has(fid):
					continue
				own.hit[fid] = true
				if id == "cart":
					z.left = 0.0
					break
				_hit(h, u, fid, d.n, 24.0, false)
				if h.st.foes.has(fid):
					_throw(h, u, fid, at - Vector2.from_angle(z.dir), 2.6)
					if id == "hay":
						_stun(h, fid, d.stun)
			if id == "cart" and z.left <= dt:
				z.left = 0.0
				h.emit({"kind": "boom", "at": at, "r": z.r})
				_burst(h, u, at, z.r, d.n, 30.0)
		"twist":
			var who := _nearest(h, at, 7.0, 1, [])
			if not who.is_empty():
				z.dir = rotate_toward(z.dir, (Vector2(h.st.foes[who[0]].x, h.st.foes[who[0]].y) - at).angle(), 4.0 * dt)
			else:
				z.dir += h.rng.randf_range(-3.0, 3.0) * dt
			var next: Vector2 = at + Vector2.from_angle(z.dir) * d.spd * dt
			if h.Moves.open_way(h, at, next):
				z.x = next.x
				z.y = next.y
			if bite:
				for fid: int in _burst(h, u, next, z.r, d.n, 10.0):
					_throw(h, u, fid, next, 1.6)
		"dust":
			if z.left <= dt and z.get("lit", false):
				z.left = 0.0
				h.emit({"kind": "boom", "at": at, "r": z.r})
				_burst(h, u, at, z.r, d.n, 26.0)
		"turret":
			if bite:
				var who := _nearest(h, at, d.r * u.reach, 1, [])
				if who.is_empty():
					own.tick = 0.1
				else:
					var there := Vector2(h.st.foes[who[0]].x, h.st.foes[who[0]].y)
					z["dir"] = (there - at).angle()
					h.emit({"kind": "card", "what": "fx", "id": "bolt", "cid": u.pid, "at": there, "from": at, "dir": z.dir, "r": 0.5, "t": 0.0})
					_hit(h, u, who[0], d.n, 5.0)
		"golem", "mother":
			_giant(h, z, own, d, at, p, dt)
		"magnet":
			for i in range(h.st.shots.size() - 1, -1, -1):
				var s: Dictionary = h.st.shots[i]
				if s.cid == 0 and at.distance_to(Vector2(s.x, s.y)) <= z.r:
					h.emit({"kind": "card", "what": "fx", "id": "stop", "cid": u.pid, "at": Vector2(s.x, s.y), "from": at, "dir": s.dir, "r": 0.5, "t": 0.0})
					h.shot_info.erase(s.id)
					h.st.shots.remove_at(i)
		"forge":
			if bite:
				for fid: int in _ahead(h, at, z.dir, z.r, 0.55):
					_hit(h, u, fid, d.n, 5.0, false)
				_stone(h, u, at + Vector2.from_angle(z.dir) * 2.0, 1.6, d.n)
	if z.left <= 0.0:
		h.deck.uses.erase(z.u)


## A golem or the root giant: walks up to the nearest enemy and pounds the ground
static func _giant(h: Foes, z: Dictionary, own: Dictionary, d: Dictionary, at: Vector2, p: Dictionary, dt: float) -> void:
	var home := Vector2(p.x, p.y) if not p.is_empty() else at
	var who := _nearest(h, at, 11.0, 1, [])
	var to := home
	var stop := 2.2
	if not who.is_empty() and home.distance_to(at) < 14.0:
		to = Vector2(h.st.foes[who[0]].x, h.st.foes[who[0]].y)
		stop = 1.5 + Attacks.radius_of(h.st.foes[who[0]])
	else:
		who = []
	var gap := at.distance_to(to)
	z.dir = rotate_toward(z.dir, (to - at).angle(), 6.0 * dt) if gap > 0.2 else z.dir
	z["go"] = false
	if gap > stop:
		var next := at.move_toward(to, d.spd * dt)
		if h.Moves.open_way(h, at, next):
			z.x = next.x
			z.y = next.y
			z.go = true
	z["swing"] = maxf(0.0, float(z.get("swing", 0.0)) - dt)
	if who.is_empty() or gap > stop + 0.4:
		own.tick = maxf(own.tick, 0.25)
	elif own.tick < 0.3 and not own.get("up", false):      # it raises its fists first
		own["up"] = true
		z.swing = 0.6
	elif own.get("up", false) and z.swing <= 0.3:
		own.up = false
		own.tick = d.tick
		var spot: Vector2 = at + Vector2.from_angle(float(z.dir)) * 1.4
		h.emit({"kind": "card", "what": "fx", "id": "pound", "cid": int(z.cid), "at": spot, "from": at, "dir": z.dir, "r": z.r, "t": 0.0})
		_burst(h, own.u, spot, z.r, d.n, 34.0)


## Every tick of the fight
static func step(h: Foes, dt: float) -> void:
	for pid: int in h.st.fighters:
		var p: Dictionary = h.st.fighters[pid]
		if Deck.of(_player(h, pid)).is_empty():
			continue
		var me := _me(h, pid)
		var at := Vector2(p.x, p.y)
		me.still = float(me.still) + dt if at.distance_to(me.at) < 0.4 * dt else 0.0
		me.at = at
		var rolls: bool = p.get("act", "") == "roll"
		if rolls and not me.roll:
			used(h, pid, "roll", at, p.get("dir", 0.0))
		me.roll = rolls
		var end: float = h.ult_end.get(pid, -99.0)
		if end > me.ult:
			me.ult = end
			var how: Dictionary = me.get("finish", {})
			me.erase("finish")
			var who := _nearest(h, at, 12.0, 1, [], int(how.get("fid", 0)))
			if not how.get("missed", false):
				used(h, pid, "ultimate", Vector2(h.st.foes[who[0]].x, h.st.foes[who[0]].y) if not who.is_empty() else at + Vector2.from_angle(p.get("dir", 0.0)) * 3.0,
					p.get("dir", 0.0), who[0] if not who.is_empty() else 0, how.get("perfect", false))
	for i in range(h.deck.later.size() - 1, -1, -1):
		var x: Dictionary = h.deck.later[i]
		if h.t >= x.t:
			h.deck.later.remove_at(i)
			_due(h, x)
	for fid: int in h.friendly:           # who was hired for a few seconds goes back
		var f: Dictionary = h.st.foes.get(fid, {})
		if f.has("hired"):
			f.hired -= dt
			if f.hired <= 0.0 and f.act != "dead":
				f.erase("hired")
				f.cid = 0
				f.atk = {}
				h._ai.erase(fid)
				h._act(f, "idle")


## A finished duel (Arsenal.ult): how well it went, for the cards on the ultimate
static func finished(h: Foes, pid: int, fid: int, perfect: bool, missed: bool) -> void:
	_me(h, pid)["finish"] = {"fid": fid, "perfect": perfect, "missed": missed}
