extends RefCounted
## What the abilities from the forge (data/forge.gd) do when a hit lands. Host only: Foes.damage calls after() at its end, so every attack
## has them without knowing about them. Which weapon it was: more.item, or else the blade in hand for "melee" and "heavy" and the gun for "gun".
## more.plain: this damage sets nothing off (a spark's own, a wall, a burst that comes later).
## No class_name on purpose: Foes preloads it.

const Forge := preload("res://data/forge.gd")
const Signature := preload("res://combat/signature.gd")
const EVERY := 0.3                     # one creature counts a player's hits this far apart at most: pellets and fast guns are one hit
const BLEED_MOST := [20.0, 35.0, 50.0] # what a wound can still hold
const STUN := 1.0
const STUN_ELITE := 0.5
const STUN_REST := 3.0                 # after it wakes, before hits count again
const STUN_BOSS := 14.0                # posture
const SLOW := [0.8, 1.2, 1.6]
const ICE := 1.2
const ICE_ELITE := 0.6
const SPARK_R := 5.0
const SPARK_BOSS := 0.4
const GUN_BOSS := 0.4                  # share of the fire that a bullet sets a boss on
const ECHO_WAIT := 0.5
const DRAIN_MOST := 2.0                # health at once
const DRAIN_EVERY := 0.5


## The weapon a hit came from, "" for a hit of no weapon
static func item_of(h: Foes, pid: int, how: String, more: Dictionary) -> String:
	if more.has("item"):
		return String(more.item)
	match how:
		"melee", "heavy":
			return String(h.owned(pid, "weapon", ""))
		"gun":
			return String(h.owned(pid, "gun", ""))
	return ""


## A hit is about to land: from now on the creature knows what this player hurt it with last. died() asks, since one blow can be the first and the last
static func before(h: Foes, fid: int, pid: int, how: String, more: Dictionary) -> void:
	if more.has("plain") or how in ["bleed", "burn", "spark"]:
		return
	var id := item_of(h, pid, how, more)
	var with: Dictionary = h._mind(fid, h.st.foes[fid]).get_or_add("with", {})
	if id == "":
		with.erase(pid)                   # what falls to a spell does not count for a weapon
	else:
		with[pid] = id


## n: the damage it dealt. The creature is still alive, or has just died (alive false): then only what does not need it happens
static func after(h: Foes, fid: int, pid: int, how: String, n: float, more: Dictionary, alive: bool) -> void:
	if n <= 0.0 or more.has("plain") or more.has("blocked") or more.has("back") or more.has("shatter"):
		return
	var c := h.company(pid)
	var id := item_of(h, pid, how, more)
	if id != "":
		Signature.hit(h, fid, pid, id, how, n, more, alive)
	var mine := Forge.on(c, id)
	if mine.is_empty():
		return
	var f: Dictionary = h.st.foes[fid]
	var boss: bool = Attacks.FOES[f.kind].get("boss", false)
	var there := Vector2(f.x, f.y)
	var gun := Gear.GUNS.has(id)
	for a: String in ["bleed", "burn"]:      # _die() asks what killed it
		if best(mine, a):
			h._mind(fid, f).get_or_add("best", {})["%s%d" % [a, pid]] = h.t
	# what goes by the damage counts every hit, however small
	if mine.has("drain"):
		var p: Dictionary = h.st.fighters.get(pid, {})
		var low: bool = best(mine, "drain") and float(p.get("hp", 1.0)) < float(p.get("max", 1.0)) / 3.0
		_drain(h, pid, n * _num(mine, "drain") * (2.0 if low else 1.0), there)
	if mine.has("bleed") and alive:
		var most: float = BLEED_MOST[mine.bleed - 1]
		var now := float(f.get("bleed", 0.0))
		f.bleed = maxf(now, minf(most, now + n * _num(mine, "bleed")))
		h._mind(fid, f).bleed_by = pid
	if mine.has("echo") and alive:
		_echo(h, fid, pid, how, n * _num(mine, "echo"), id, best(mine, "echo"))
	if mine.has("spark") and h._now_and_then("spark%d" % pid, EVERY):
		_spark(h, fid, pid, how, n * _num(mine, "spark"), there, 2 if best(mine, "spark") else 1)
	if not alive or not h.st.foes.has(fid) or not h._now_and_then("forge%d_%d" % [pid, fid], EVERY):
		return
	# the rest goes by the hit
	if mine.has("burn"):
		h.ignite(fid, _num(mine, "burn") * (GUN_BOSS if boss and gun else 1.0), pid)
	if mine.has("frost"):
		if not boss:
			f.slow = maxf(f.slow, SLOW[mine.frost - 1])
		if _count(h, fid, f, pid, "frost", int(_num(mine, "frost"))):
			_freeze(h, fid, f, pid, boss)
			if best(mine, "frost"):
				for o: int in _round(h, there, 3.0, pid, fid):
					h.st.foes[o].slow = maxf(h.st.foes[o].slow, 2.0)
	if mine.has("stun") and h.t >= float(h._mind(fid, f).get("stun_rest", -9.0)) and _count(h, fid, f, pid, "stun", int(_num(mine, "stun")), not f.act in ["held", "sleep", "roar", "stagger"]):
		_stun(h, fid, f, pid, boss)
		if best(mine, "stun"):
			for o: int in _round(h, there, 2.5, pid, fid):
				var e: Dictionary = h.st.foes[o]
				var a := h._mind(o, e)
				if h.t >= float(a.get("stun_rest", -9.0)):
					_stun(h, o, e, pid, Attacks.FOES[e.kind].get("boss", false), 0.5)


## Is it at its last level, which brings something of its own (ABILITIES.best)?
static func best(mine: Dictionary, ability: String) -> bool:
	return int(mine.get(ability, 0)) >= Forge.MOST


## Everybody hostile round a place, but for one
static func _round(h: Foes, at: Vector2, r: float, pid: int, not_this: int) -> Array:
	return h.near(at, r).filter(func(o: int) -> bool: return o != not_this and h.st.foes[o].hp > 0.0 and not h.st.foes[o].act in ["dead", "held", "sleep"] and not Attacks.on_side(h.st.foes[o], h.firm(pid)))


## It fell. by: whoever gets the kill
static func died(h: Foes, fid: int, f: Dictionary, by: int) -> void:
	Signature.died(h, fid, f, by)
	if by <= 0 or f.cid != 0:
		return
	var had: Dictionary = h._mind(fid, f).get("best", {})
	var at := Vector2(f.x, f.y)
	var lately := func(a: String, time: float) -> bool: return h.t - float(had.get("%s%d" % [a, by], -99.0)) < time
	var wound := float(f.get("bleed", 0.0)) * 0.5
	if wound > 1.0 and lately.call("bleed", 6.0):
		for o: int in _round(h, at, 3.0, by, fid):
			h.st.foes[o].bleed = maxf(float(h.st.foes[o].get("bleed", 0.0)), wound)
			h._mind(o, h.st.foes[o]).bleed_by = by
	if f.get("burn", 0.0) > 0.0 and lately.call("burn", 6.0):
		for o: int in _round(h, at, 3.0, by, fid):
			h.ignite(o, 12.0, by)
	var id := String(h._mind(fid, f).get("with", {}).get(by, ""))
	if id != "" and best(Forge.on(h.company(by), id), "quick"):
		h.emit({"kind": "move", "what": "breath", "cid": by, "for": [by], "at": at, "n": 12.0})


static func _num(mine: Dictionary, ability: String) -> float:
	return float(Forge.ABILITIES[ability].lv[mine[ability] - 1])


## True on every so-manieth hit of this player on this creature. now false: it cannot take hold at this moment, so the next hit does it
static func _count(h: Foes, fid: int, f: Dictionary, pid: int, what: String, every: int, now := true) -> bool:
	var book: Dictionary = h._mind(fid, f).get_or_add("forged", {})
	var key := "%s%d" % [what, pid]
	book[key] = int(book.get(key, 0)) + 1
	if book[key] < every or not now:
		return false
	book[key] = 0
	return true


static func _firm_stand(f: Dictionary, boss: bool) -> bool:
	return boss or int(f.get("elite", 0)) == 2


static func _stun(h: Foes, fid: int, f: Dictionary, pid: int, boss: bool, part := 1.0) -> void:
	var a := h._mind(fid, f)
	var time := part * STUN * (STUN_ELITE if int(f.get("elite", 0)) == 1 else 1.0)
	a["stun_rest"] = h.t + time + STUN_REST
	h.emit({"kind": "forge", "what": "stun", "fid": fid, "at": Vector2(f.x, f.y), "cid": pid, "t": 0.0 if _firm_stand(f, boss) else time})
	if _firm_stand(f, boss):
		var d: Dictionary = Attacks.FOES[f.kind]
		h._unbalance(fid, f, a, d, part * STUN_BOSS * d.resist)
		return
	f["halt"] = maxf(float(f.get("halt", 0.0)), time)
	f.atk = {}
	h._act(f, "flinch")


## Ice like a Mage's, but without the Mage's mark: it does not make the creature take more
static func _freeze(h: Foes, fid: int, f: Dictionary, pid: int, boss: bool) -> void:
	var a := h._mind(fid, f)
	if f.act in ["held", "sleep"] or f.cid != 0 or f.get("ice", 0.0) > 0.0 or h.t < float(a.get("thaw", -9.0)):
		return
	var rest: float = Gear.KIT_TUNE.thaw
	if _firm_stand(f, boss):
		a["thaw"] = h.t + rest
		f.slow = maxf(f.slow, 0.8)
		return
	f["ice"] = ICE_ELITE if int(f.get("elite", 0)) == 1 else ICE
	a["thaw"] = h.t + float(f.ice) + rest
	if f.act != "stagger":
		f.atk = {}
		h._act(f, "flinch")
	h.emit({"kind": "kit", "what": "freeze", "fid": fid, "at": Vector2(f.x, f.y), "cid": pid, "t": f.ice})


## Hits it again a little later
static func _echo(h: Foes, fid: int, pid: int, how: String, n: float, id: String, wide := false) -> void:
	Arsenal.Own.later(h, ECHO_WAIT, func() -> void:
		var f: Dictionary = h.st.foes.get(fid, {})
		if f.is_empty() or f.hp <= 0.0 or f.act == "dead":
			return
		h.emit({"kind": "forge", "what": "echo", "fid": fid, "at": Vector2(f.x, f.y), "cid": pid})
		var at := Vector2(f.x, f.y)
		h.damage(fid, n, pid, 0.0, how, {"plain": true, "item": id})
		if wide:
			for o: int in _round(h, at, 2.0, pid, fid):
				h.damage(o, n, pid, 0.0, how, {"plain": true, "item": id}))


static func _spark(h: Foes, fid: int, pid: int, how: String, n: float, from: Vector2, jumps := 1, was := 0) -> void:
	var first := 0
	var close := SPARK_R
	for o: int in h.near(from, SPARK_R):
		var e: Dictionary = h.st.foes[o]
		var d := from.distance_to(Vector2(e.x, e.y))
		if o != fid and o != was and d < close and e.hp > 0.0 and not e.act in ["dead", "sleep"] and not Attacks.on_side(e, h.firm(pid)):
			close = d
			first = o
	if first == 0:
		return
	var e: Dictionary = h.st.foes[first]
	if Attacks.FOES[e.kind].get("boss", false):
		n *= SPARK_BOSS * (Gear.HARD if Gear.FAMILY_OF.get(how, "-") == h.hard() else 1.0)
	h.emit({"kind": "chain", "pts": [from, Vector2(e.x, e.y)], "small": true})
	h.damage(first, n, pid, 2.0, "spark", {"plain": true})
	if jumps > 1:
		_spark(h, first, pid, how, n * 0.7, Vector2(e.x, e.y), jumps - 1, fid)


## Saved up, so a fast gun does not send a message for every bullet
static func _drain(h: Foes, pid: int, n: float, at: Vector2) -> void:
	var d: Dictionary = h.mv.get_or_add("drain", {})
	var had: Array = d.get(pid, [0.0, -9.0])
	had[0] = minf(DRAIN_MOST, float(had[0]) + n)
	d[pid] = had
	if had[0] < 0.5 or h.t - float(had[1]) < DRAIN_EVERY:
		return
	h.emit({"kind": "move", "what": "drain", "cid": pid, "for": [pid], "at": at, "n": had[0]})
	d[pid] = [0.0, h.t]
