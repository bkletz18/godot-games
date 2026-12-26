extends RefCounted
## What the abilities from the forge (data/forge.gd) do when a hit lands. Host only: Foes.damage calls after() at its end, so every attack
## has them without knowing about them. Which weapon it was: more.item, or else the blade in hand for "melee" and "heavy" and the gun for "gun".
## more.plain: this damage sets nothing off (a spark's own, a wall, a burst that comes later).
## No class_name on purpose: Foes preloads it.

const Forge := preload("res://data/forge.gd")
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
const GUN_BOSS := 0.6                  # share of the fire that a bullet sets a boss on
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


## n: the damage it dealt. The creature is still alive, or has just died (alive false): then only what does not need it happens
static func after(h: Foes, fid: int, pid: int, how: String, n: float, more: Dictionary, alive: bool) -> void:
	if n <= 0.0 or more.has("plain") or more.has("blocked") or more.has("back") or more.has("shatter"):
		return
	var c := h.company(pid)
	var id := item_of(h, pid, how, more)
	var mine := Forge.on(c, id)
	if mine.is_empty():
		return
	var f: Dictionary = h.st.foes[fid]
	var boss: bool = Attacks.FOES[f.kind].get("boss", false)
	var there := Vector2(f.x, f.y)
	var gun := Gear.GUNS.has(id)
	# what goes by the damage counts every hit, however small
	if mine.has("drain"):
		_drain(h, pid, n * _num(mine, "drain"), there)
	if mine.has("bleed") and alive:
		var most: float = BLEED_MOST[mine.bleed - 1]
		var now := float(f.get("bleed", 0.0))
		f.bleed = maxf(now, minf(most, now + n * _num(mine, "bleed")))
		h._mind(fid, f).bleed_by = pid
	if mine.has("echo") and alive:
		_echo(h, fid, pid, how, n * _num(mine, "echo"), id)
	if mine.has("spark") and h._now_and_then("spark%d" % pid, EVERY):
		_spark(h, fid, pid, how, n * _num(mine, "spark"), there)
	if not alive or not h.st.foes.has(fid) or not h._now_and_then("forge%d_%d" % [pid, fid], EVERY):
		return
	# the rest goes by the hit
	if mine.has("burn"):
		h.ignite(fid, _num(mine, "burn") * (GUN_BOSS if boss and gun else 1.0), pid)
	if mine.has("knock"):
		var me: Dictionary = h.st.fighters.get(pid, {})
		var way := there - Vector2(me.get("x", f.x), me.get("y", f.y))
		if way.length() > 0.05 and f.act != "sleep":
			h.shove(fid, way.normalized() * _num(mine, "knock"), pid, false)
	if mine.has("frost"):
		if not boss:
			f.slow = maxf(f.slow, SLOW[mine.frost - 1])
		if _count(h, fid, f, pid, "frost", int(_num(mine, "frost"))):
			_freeze(h, fid, f, pid, boss)
	if mine.has("stun") and h.t >= float(h._mind(fid, f).get("stun_rest", -9.0)) and _count(h, fid, f, pid, "stun", int(_num(mine, "stun")), not f.act in ["held", "sleep", "roar", "stagger"]):
		_stun(h, fid, f, pid, boss)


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


static func _stun(h: Foes, fid: int, f: Dictionary, pid: int, boss: bool) -> void:
	var a := h._mind(fid, f)
	var time := STUN * (STUN_ELITE if int(f.get("elite", 0)) == 1 else 1.0)
	a["stun_rest"] = h.t + time + STUN_REST
	h.emit({"kind": "forge", "what": "stun", "fid": fid, "at": Vector2(f.x, f.y), "cid": pid, "t": 0.0 if _firm_stand(f, boss) else time})
	if _firm_stand(f, boss):
		var d: Dictionary = Attacks.FOES[f.kind]
		h._unbalance(fid, f, a, d, STUN_BOSS * d.resist)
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
static func _echo(h: Foes, fid: int, pid: int, how: String, n: float, id: String) -> void:
	Arsenal.Own.later(h, ECHO_WAIT, func() -> void:
		var f: Dictionary = h.st.foes.get(fid, {})
		if f.is_empty() or f.hp <= 0.0 or f.act == "dead":
			return
		h.emit({"kind": "forge", "what": "echo", "fid": fid, "at": Vector2(f.x, f.y), "cid": pid})
		h.damage(fid, n, pid, 0.0, how, {"plain": true, "item": id}))


static func _spark(h: Foes, fid: int, pid: int, how: String, n: float, from: Vector2) -> void:
	var best := 0
	var close := SPARK_R
	for o: int in h.near(from, SPARK_R):
		var e: Dictionary = h.st.foes[o]
		var d := from.distance_to(Vector2(e.x, e.y))
		if o != fid and d < close and e.hp > 0.0 and not e.act in ["dead", "sleep"] and not Attacks.on_side(e, h.firm(pid)):
			close = d
			best = o
	if best == 0:
		return
	var e: Dictionary = h.st.foes[best]
	if Attacks.FOES[e.kind].get("boss", false):
		n *= SPARK_BOSS * (Gear.HARD if Gear.FAMILY_OF.get(how, "-") == h.hard() else 1.0)
	h.emit({"kind": "chain", "pts": [from, Vector2(e.x, e.y)], "small": true})
	h.damage(best, n, pid, 2.0, "spark", {"plain": true})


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
