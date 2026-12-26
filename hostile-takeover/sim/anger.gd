class_name SimAnger
extends RefCounted
## The land fights back: anger, creature waves, the Warden, and the towers and guards that hold them off.

const WARN := 15.0
const RANGE := 14.0
const ZAP := 7.0                      # what a fence does to a creature that touches it, once a second
const ZAP_SLOW := 1.0
const TOWER_DMG := 9.0                # per shot, a shot a second
const GUARD_COST := 40
const WAKE_COST := 3000
const WAKE_FOREMAN := 8000
const WAKE := {"repo": 1000, "warden": WAKE_COST, "foreman": WAKE_FOREMAN, "board": 20000}
const SIZE := {"crawler": 0.5, "brute": 0.9, "bulwark": 0.9, "warden": 1.5, "foreman": 1.6, "repo": 1.2, "board": 1.6, "thug": 0.5, "enforcer": 0.8, "mech": 1.0, "needler": 0.5, "stalker": 0.5}      # metres, for touching a fence
const BOSSES := {"warden": "The Warden", "foreman": "The Foreman", "repo": "The Repo Man", "board": "The Chairman"}
const BOSS_STAYS := 480.0
const BOUNTY := {"crawler": 10, "spitter": 20, "brute": 55, "bulwark": 60, "stalker": 40, "needler": 40, "thug": 25, "enforcer": 60, "mech": 0}
## What each creature takes out of a wave's strength
const POWER := {"crawler": 1.0, "spitter": 1.6, "stalker": 2.2, "needler": 2.4, "brute": 3.0, "bulwark": 3.2}
const FALL := 0.9                     # anger lost per minute when nothing feeds it


static func step(sim: Sim, dt: float) -> void:
	var s := sim.state
	var t: float = s.t
	if s.companies.is_empty():
		return
	if not sim.hid.get("practice", false) and not Sim.together(s):      # a shared company is in danger where it goes, never by the clock
		_anger(sim, t, dt)
		_waves(sim, t)
	_towers(sim)
	_guards(sim, t)
	for w: Dictionary in sim.hid.get("tamed", []):
		if sim.foes != null and s.companies.has(w.cid):
			sim.foes.tame(sim.foes.spawn(w.kind, w.at, 0), w.cid)
	sim.hid.tamed = []


static func _anger(sim: Sim, t: float, dt: float) -> void:
	var s := sim.state
	var sum := 0.0
	for cid: int in s.companies:
		sum += s.companies[cid].anger
		sim.hid.heat[cid] *= 1.0 - 0.02 * dt
	# more companies anger the land more, but not eight times as much
	var rate: float = 2.6 * sqrt(sum / pow(s.companies.size(), 0.8)) / (1.0 + 0.3 * sim.hid.get("slain", 0)) - FALL
	if t < sim.hid.calm:
		rate -= 35.0
	if s.boss == 0:
		s.anger = clampf(s.anger + rate * dt / 60.0, 0.0, 100.0 if s.rift.is_empty() else 99.0)      # nothing wakes while the portal is in use
		if s.anger >= 100.0:
			_wake(sim)
	elif not s.foes.has(s.boss):
		s.boss = 0
	elif t > sim.hid.get("boss_until", INF):
		s.foes.erase(s.boss)
		s.boss = 0
		s.anger = 55.0
		_rest(sim, 120.0)
		sim.news("%s has sunk back into the portal. Nobody claimed its relic" % BOSSES.get(s.boss_kind, "The Warden"))


# ---------------------------------------------------------------- the Warden

## "" = this company may wake that boss now. Works on a guest's copy of the state too.
static func can_wake(state: Dictionary, cid: int, boss: String) -> String:
	if not BOSSES.has(boss):
		return "Nobody answers to that name"
	if not state.companies.has(cid):
		return "No such company"
	if state.get("boss", 0) != 0:
		return "%s is already awake" % BOSSES.get(state.get("boss_kind", "warden"), "The Warden")
	var c: Dictionary = state.companies[cid]
	if not state.get("rift", {}).is_empty():
		return "Someone is in the Rift. Wait until they are out"
	var no := SimStory.boss_open(state, cid, boss)
	if no != "":
		return no
	if state.t < state.get("wake_at", 0.0):
		return "The portal is quiet. Try again in %d seconds" % ceili(state.wake_at - state.t)
	var cost := wake_cost(boss)
	return "" if c.cash >= cost else "Waking %s costs %s" % [BOSSES[boss].replace("The", "the"), Defs.fmt(cost)]


static func wake_cost(boss: String) -> int:
	return WAKE.get(boss, WAKE_COST)


static func wake(sim: Sim, cid: int, practice := false, boss := "warden") -> String:
	if boss == "":
		boss = "warden"
	if not sim.need_foes():
		return "Nothing answers"
	var s := sim.state
	if practice:
		if s.companies.size() != 1:
			return "Practice is only for a game on your own"
		if not BOSSES.has(boss):
			return "Nobody answers to that name"
		sim.hid.practice = true
		s.foes.clear()
		s.shots.clear()
		s.zones.clear()
		s.wave = {}
		s.boss = 0
		s.anger = 0.0
		_call_boss(sim, boss)
		return ""
	var no := can_wake(s, cid, boss)
	if no != "":
		return no
	sim.pay(cid, -wake_cost(boss), "Woke " + BOSSES[boss].replace("The", "the"), false)
	sim.news("%s has woken %s" % [s.companies[cid].name, BOSSES[boss].replace("The", "the")])
	_wake(sim, boss)
	return ""


static func _rest(sim: Sim, seconds: float) -> void:
	sim.hid.wake_at = sim.state.t + seconds
	sim.state.wake_at = sim.hid.wake_at


static func _wake(sim: Sim, boss := "warden") -> void:
	sim.state.anger = 100.0
	sim.hid.boss_until = sim.state.t + BOSS_STAYS
	if sim.foes == null:
		sim.state.anger = 60.0        # no fighting in this build: the land just calms down
		return
	_call_boss(sim, boss)
	sim.news("%s is awake at the portal" % BOSSES[boss])
	for cid: int in sim.state.companies:
		SimMail.on(sim, cid, "boss_wake", {"what": BOSSES[boss].replace("The", "the")})


static func _call_boss(sim: Sim, boss: String) -> void:
	sim.state.boss_kind = boss
	if Callable(sim.foes, "wake_boss").get_argument_count() > 0:
		sim.foes.wake_boss(boss)
	else:
		sim.foes.wake_boss()


## Sim.emit_event passes everything through here, so rewards don't depend on who struck the last blow.
static func saw(sim: Sim, e: Dictionary) -> void:
	if sim.hid.get("practice", false):
		return
	if e.get("kind") == "boss" and e.get("what") == "dead" and int(e.get("fid", 0)) == int(Sim.Raid.base(sim.state).get("bfid", 0)) and Sim.Raid.stands(sim.state):
		sim.state.boss = 0                # the one at the ore depot: his core pays, see Sim.Raid
	elif e.get("kind") == "boss" and e.get("what") == "dead":
		_loot(sim, e.get("dealt", {}), e.get("at", Vector2.INF))
	elif e.get("kind") == "foe_dead" and e.get("cid", 0) == 0 and BOUNTY.has(e.get("foe", "")):
		var dealt := Sim.by_firm(sim.state, e.get("dealt", {}))      # pay goes to the companies, whoever of theirs struck
		var sum := 0.0
		for n in dealt.values():
			sum += n
		var below: bool = e.get("at") is Vector2 and World.in_rift(e.at)
		var most := 0
		for cid: int in dealt:
			most = cid if dealt[cid] > dealt.get(most, 0.0) else most
		if not below and sim.state.companies.has(most) and int(sim.state.foes.get(e.get("fid", 0), {}).get("elite", 0)) > 0 and not sim.state.foes[e.fid].has("lead") and sim.rnd() < 0.35:      # a leader pays with its move
			SimItems.give(sim, most, SimItems.roll(sim, 2.0))
		for cid: int in dealt:
			if below and sum > 0.0 and sim.state.companies.has(cid):      # down there the haul is the pay
				SimGrowth.add_xp(sim, cid, SimGrowth.KILLS.get(e.foe, 8) * 0.5 * dealt[cid] / sum, e.foe.capitalize())
			elif sum > 0.0 and sim.state.companies.has(cid):
				SimGrowth.add_xp(sim, cid, SimGrowth.kill_xp(sim, e) * dealt[cid] / sum, e.foe.capitalize())
				sim.pay(cid, BOUNTY[e.foe] * SimHunt.paid(sim, e.get("fid", 0)) * dealt[cid] / sum, "Bounty", true, e.at)
				if dealt[cid] >= sum * 0.5 and "tame" in sim.state.companies[cid].research and sim.rnd() < 0.2 and _pets(sim, cid) < 4:
					sim.hid.get_or_add("tamed", []).append({"kind": e.foe, "at": e.at, "cid": cid})


static func _pets(sim: Sim, cid: int) -> int:
	var n := 0
	for f: Dictionary in sim.state.foes.values():
		n += 1 if f.cid == cid and not f.kind in ["guard", "mech"] else 0
	return n


static func _loot(sim: Sim, struck: Dictionary, at: Vector2) -> void:
	var dealt := Sim.by_firm(sim.state, struck)
	var boss: String = sim.state.boss_kind if BOSSES.has(sim.state.boss_kind) else "warden"
	sim.state.boss = 0
	sim.hid.calm = sim.state.t + 120.0
	_rest(sim, 240.0)
	sim.hid.slain = sim.hid.get("slain", 0) + 1     # each time it takes longer to come back
	var sum := 0.0
	for n in dealt.values():
		sum += n
	# later kills find a richer hoard, and the Foreman kept the payroll
	var pot: float = 14000.0 + minf(12000.0, sim.state.t * 1.6)
	match boss:
		"repo": pot = 1500.0 + minf(2500.0, sim.state.t * 0.6)
		"warden": pot = 2500.0 + minf(9000.0, sim.state.t * 1.1)
		"board": pot = 45000.0
	var names := []
	for cid: int in dealt:
		if sum <= 0.0 or not sim.state.companies.has(cid):
			continue
		var c: Dictionary = sim.state.companies[cid]
		sim.pay(cid, pot * dealt[cid] / sum, BOSSES[boss] + "'s hoard", false, at)
		SimGrowth.add_xp(sim, cid, SimGrowth.KILLS[boss] * dealt[cid] / sum, BOSSES[boss])
		if dealt[cid] >= sum * 0.1:
			if boss != "repo":             # he only had the pipe's paperwork
				c.relics += 1
			c.bosses += 1
			names.append(c.name)
			SimItems.give(sim, cid, SimItems.roll(sim, 4.0, Sim.Files.BEST if boss == "warden" and Sim.Files.whole(sim.state) else SimStory.BOSSES.find(boss)))
			SimStory.beat(sim, cid, boss)
			SimMail.on(sim, cid, "boss_dead", {"what": BOSSES[boss].replace("The", "the")})
	sim.news(BOSSES[boss] + " has fallen. " + ("%s took the spoils" % ", ".join(names) if not names.is_empty() else "Its relic crumbled to dust"))


static func fighter_event(sim: Sim, pid: int, e: Dictionary) -> void:
	if e.get("kind") is String and e.kind == "hit_build":
		SimFeud.hit_build(sim, pid, e)
		return
	if sim.foes != null:
		sim.foes.from_fighter(pid, e)
	if sim.hid.get("practice", false):
		return
	if e.get("kind") is String and e.kind == "down" and sim.state.t > sim.hid.get_or_add("billed", {}).get(pid, -99.0):
		sim.hid.billed[pid] = sim.state.t + 5.0
		SimGrowth.died(sim, pid)


# ---------------------------------------------------------------- waves

static func _waves(sim: Sim, t: float) -> void:
	var s := sim.state
	if s.wave.is_empty():
		if t >= sim.hid.wave_at - WARN:
			_plan(sim, t)
		return
	if t < s.wave.at_t:
		return
	if SimRift.away(s, s.wave.cid):                # they only come when somebody is home
		s.wave = {}
		sim.hid.wave_at = t + WARN + 25.0
		return
	var w: Dictionary = s.wave
	s.wave = {}
	sim.hid.wave_at = t + sim.rnd(70, 150) * lerpf(1.7, 1.0, minf(1.0, t / 1500.0))      # a small company needs time to get back on its feet
	if sim.foes == null or not s.companies.has(w.cid) or s.foes.size() > 60:
		return
	var elites := 0
	for kind: String in w.foes:
		for i: int in w.foes[kind]:
			var p: Vector2 = Vector2(w.x, w.y) + Vector2.from_angle(sim.rnd(0, TAU)) * sim.rnd(0.5, 5.0)
			var fid: int = sim.foes.spawn(kind, _free(sim, p), w.cid)
			if fid == 0:
				fid = sim.foes.spawn("crawler", _free(sim, p), w.cid)      # this build doesn't know that creature
			if elites == 0 and t > 1000.0 and not s.companies[w.cid].ai and kind != "crawler" and sim.rnd() < 0.12:
				elites += 1
				SimItems.elite(sim, fid, 1)
	sim.emit_event({"kind": "wave", "what": "start", "cid": w.cid, "at": Vector2(w.x, w.y)})


static func _free(sim: Sim, p: Vector2) -> Vector2:
	for r in 12:
		for i in 8:
			var q := p + Vector2.from_angle(i * TAU / 8.0) * r * 1.5
			var c := Vector2i((q / Defs.CELL).floor())
			if not sim.world.blocked(c.x, c.y) and sim.build_at(c.x, c.y) == 0 and Sim.Raid.solid(sim.state, c) < 0:
				return q
	return p


## Picks who gets hit and from where, and tells everyone.
static func _plan(sim: Sim, t: float) -> void:
	var s := sim.state
	var total := 0.0
	var home: Array = s.companies.keys().filter(func(o: int) -> bool: return not SimRift.away(s, o))
	if home.is_empty():
		sim.hid.wave_at = t + WARN + 25.0
		return
	for cid: int in home:
		total += s.companies[cid].anger + 0.3
	var target := 0
	var middle := (Vector2(Defs.PORTAL_CLAIM) + Vector2.ONE * 0.5) * Defs.CLAIM * Defs.CELL
	if sim.rnd() < 0.7:
		var r := sim.rnd(0, total)
		for cid: int in home:
			target = cid
			r -= s.companies[cid].anger + 0.3
			if r <= 0.0:
				break
	else:
		var near := INF
		for b: Dictionary in s.builds.values():
			var d := Sim.build_pos(b).distance_to(middle) * sim.rnd(0.7, 1.3)
			if d < near and b.cid in home:
				near = d
				target = b.cid
	# they come out of the wild on the portal's side of the company's land
	var from := middle
	var best := INF
	for b: Dictionary in s.builds.values():
		if b.cid == target and Sim.build_pos(b).distance_to(middle) < best:
			best = Sim.build_pos(b).distance_to(middle)
			from = Sim.build_pos(b)
	from = from.move_toward(middle, minf(22.0, best)).clamp(Vector2(3, 3), Vector2(Defs.LAND) * Defs.CELL - Vector2(3, 3))
	var c: Dictionary = s.companies[target]
	var power: float = 1.5 + s.anger * 0.05 * minf(1.0, 0.5 + t / 2400.0) + minf(11.0, t / 480.0) + minf(3.0, c.worth / 25000.0)
	var foes := {}
	while power >= 1.0:
		var kind := _pick(sim, power, t, foes)
		power -= POWER[kind]
		foes[kind] = foes.get(kind, 0) + 1
	s.wave = {"cid": target, "x": from.x, "y": from.y, "at_t": t + WARN, "foes": foes}
	sim.news("Creatures are gathering near %s. They attack in 15 seconds" % c.name)
	sim.emit_event({"kind": "wave", "what": "warn", "cid": target, "at": from, "in": WARN, "foes": foes})


## Which creature comes next. New kinds join as the land gets angrier and the game gets older, and never make up a whole wave.
static func _pick(sim: Sim, power: float, t: float, have: Dictionary) -> String:
	var a: float = sim.state.anger
	var pool := {"crawler": 1.0}
	if a > 22.0 or t > 900.0:
		pool.spitter = 0.7
	if a > 32.0 and t > 480.0 or t > 1500.0:
		pool.stalker = 0.55
	if a > 45.0 or t > 1500.0:
		pool.brute = 0.45
	if a > 45.0 and t > 900.0 or t > 2100.0:
		pool.needler = 0.45
	if a > 55.0 and t > 1200.0 or t > 2700.0:
		pool.bulwark = 0.4
	for kind: String in pool.keys():
		if POWER[kind] > power or (kind in ["needler", "bulwark", "brute"] and have.get(kind, 0) >= 2 + int(t / 2400.0)):
			pool.erase(kind)
	var sum := 0.0
	for w: float in pool.values():
		sum += w
	var r := sim.rnd(0, sum)
	for kind: String in pool:
		r -= pool[kind]
		if r <= 0.0:
			return kind
	return "crawler"


# ---------------------------------------------------------------- towers and guards

## Damage to a creature, saying what dealt it when the fighting code wants to know.
static func _hurt(sim: Sim, fid: int, n: float, cid: int, posture: float, how: String) -> void:
	if Callable(sim.foes, "hurt").get_argument_count() > 4:
		sim.foes.hurt(fid, n, cid, posture, how)
	else:
		sim.foes.hurt(fid, n, cid, posture)


## Creatures that touch or bite a live fence get a shock. Runs six times a second; each fence and each creature at most once a second.
static func fences(sim: Sim) -> void:
	if sim.foes == null or sim.state.foes.is_empty():
		return
	var t: float = sim.state.t
	var knows: bool = sim.foes.has_method("raids")
	for fid: int in sim.state.foes.keys():
		var f = sim.state.foes.get(fid)
		if f == null or f.cid != 0 or f.act in ["dead", "spawn", "held", "sleep"] or t < sim.shocked.get(-fid, 0.0):
			continue
		var bid := 0
		if knows and f.act == "attack":       # long arms bite from further off
			bid = sim.foes.raids(fid)
		if not _live(sim, bid):
			bid = _touches(sim, Vector2(f.x, f.y), float(SIZE.get(f.kind, 0.6)) + 0.45)
		if bid == 0:
			continue
		sim.shocked[bid] = t + 1.0
		sim.shocked[-fid] = t + 0.95
		if not BOSSES.has(f.kind):
			f.slow = maxf(f.slow, ZAP_SLOW)
		sim.emit_event({"kind": "zap", "bid": bid, "fid": fid, "at": Vector2(f.x, f.y)})
		_hurt(sim, fid, ZAP, sim.credit(sim.state.builds[bid].cid), 3.0, "fence")
	if sim.shocked.size() > 400:
		sim.shocked = {}


## A fence with power that hasn't fired in the last second.
static func _live(sim: Sim, bid: int) -> bool:
	var b = sim.state.builds.get(bid)
	return b != null and b.kind == "fence" and b.on and sim.state.t >= sim.shocked.get(bid, 0.0) and Sim.powered(sim.state.companies[b.cid])


static func _touches(sim: Sim, at: Vector2, reach: float) -> int:
	var lo := Vector2i(((at - Vector2.ONE * reach) / Defs.CELL).floor())
	var hi := Vector2i(((at + Vector2.ONE * reach) / Defs.CELL).floor())
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var bid := sim.build_at(x, y)
			if bid != 0 and _live(sim, bid):
				var from := Vector2(x, y) * Defs.CELL
				if at.distance_to(at.clamp(from, from + Vector2.ONE * Defs.CELL)) <= reach:
					return bid
	return 0


static func _towers(sim: Sim) -> void:
	if sim.foes == null or sim.state.foes.is_empty():
		return
	for bid: int in sim.state.builds.keys():
		var b = sim.state.builds.get(bid)
		if b == null or b.kind != "tower" or not b.on:
			continue
		var c: Dictionary = sim.state.companies[b.cid]
		var at := Sim.build_pos(b)
		var best := 0
		var near: float = RANGE + 2.0 * b.level
		for fid: int in sim.state.foes:
			var f: Dictionary = sim.state.foes[fid]
			if f.cid == 0 and f.act != "dead" and f.act != "spawn" and f.act != "sleep" and Vector2(f.x, f.y).distance_to(at) < near:
				near = Vector2(f.x, f.y).distance_to(at)
				best = fid
		if best == 0:
			continue
		var f: Dictionary = sim.state.foes[best]
		var power := minf(1.0, c.pow_made / maxf(1.0, c.pow_used))
		sim.emit_event({"kind": "tower", "bid": bid, "from": at, "at": Vector2(f.x, f.y)})
		_hurt(sim, best, TOWER_DMG * (1.0 + 0.5 * b.level) * power, sim.credit(b.cid), 2.0, "tower")


static func _guards(sim: Sim, t: float) -> void:
	if sim.foes == null:
		return
	var have := {}
	for f: Dictionary in sim.state.foes.values():
		if f.kind == "guard" and f.act != "dead":
			have[f.get("bid", 0)] = have.get(f.get("bid", 0), 0) + 1
	for bid: int in sim.state.builds:
		var b: Dictionary = sim.state.builds[bid]
		if b.kind != "barracks":
			continue
		b.n = have.get(bid, 0)
		b.short = "" if b.on else "Switched off"
		if not b.on or b.n >= 2 or t < b.get("hire", 0.0):
			continue
		var c: Dictionary = sim.state.companies[b.cid]
		if not c.orders.guard or c.cash < GUARD_COST:
			b.short = "Guards are off duty" if not c.orders.guard else "Can't afford guards"
			continue
		b.hire = t + 20.0 / (1.0 + Sim.LEVEL_SPEED * b.level)
		var fid: int = sim.foes.spawn("guard", _free(sim, Sim.build_pos(b) + Vector2(0, 3.4)), b.cid)
		if fid != 0:
			var f: Dictionary = sim.state.foes[fid]
			f.bid = bid
			f.max *= (1.0 + 0.4 * b.level) * (1.4 if SimGrowth.has_build(sim.state, b.cid, "armory") else 1.0)
			f.hp = f.max
			sim.pay(b.cid, -GUARD_COST, "Hired a guard", true, Sim.build_pos(b), true)
