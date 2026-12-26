class_name Arsenal
extends RefCounted
## The host's side of guns, spells, shots, zones and ultimates. Works on the state of the Foes that calls it.

const LIGHT := 0.1                    # what a light blow or a bullet does to a raised stone shield
const MAGIC_LIGHT := 0.4              # and a bolt
const FAR := 12.0                     # bosses shrug off bullets from further than this, more and more (8 before 5.10)
const FAR_LEAST := 0.12
const BLAST_SKILL := 38.0
const METEOR_MAX := 14.0
const Spells := preload("res://combat/spells.gd")      # 6.2: the classes' own
const Own := preload("res://combat/own.gd")            # 6.3: the attacks of every item
const MAIN_GUN := 0.35                # how much of what armour keeps from a bullet gets through all the same, when guns are your main weapon
const FEED_MOST := 2.0                # blade hits that may load a bullet at once: a guest's messages can bunch up
const REST := 8.0                     # seconds between the end of one ultimate and the start of the next that the host accepts


## What a company's skills give. Works for a company without those fields too
static func stat(h: Foes, cid: int, what: String) -> float:
	var c := h.company(cid)
	var own := Gear.own_part(Gear.klass_of(c), String(h.owned(cid, "weapon", ""))) if what == "melee" else 0.0
	return Gear.stat(c.get("skills", {}), what) + Gear.carried(c, what) + Boons.stat(c, what) + own      # 5.7: the items' numbers and what the class rank adds


## What the forge adds to the damage of this weapon in this player's hand (6.3: it took the place of honing)
static func hone(h: Foes, cid: int, id: String) -> float:
	return Gear.Forge.sharp(h.company(cid), id)


## How hard a player's spells hit
static func spell_power(h: Foes, pid: int) -> float:
	return (1.25 if h.company(pid).get("ceo", "") in Gear.CASTERS else 1.0) * (1.0 + stat(h, pid, "spell"))


# ---- guns ----

## The host's own count of what is in this gun
static func magazine(h: Foes, cid: int, id: String) -> Dictionary:
	var m: Dictionary = h.mags.get(cid, {})
	if m.get("gun", "") != id:
		# every gun remembers what's in it, so swapping doesn't reload
		var c := h.company(cid)
		var kept: Dictionary = m.get("kept", {})
		if m.has("gun"):
			kept[m.gun] = m.n
		m = {"gun": id, "n": kept.get(id, Fighter.mag_of(id, c.get("skills", {}), c.get("kit", []))), "t": -9.0, "kept": kept, "since": m.get("since", {})}
		h.mags[cid] = m
	return m


static func shoot(h: Foes, cid: int, me: Dictionary, at: Vector2, e: Dictionary) -> void:
	var c := h.company(cid)
	var id: String = h.owned(cid, "gun", me.get("gun", ""))
	if not Gear.GUNS.has(id) or e.get("gun", id) != id or me.get("down", false):
		return
	var g: Dictionary = Gear.GUNS[id]
	var m := magazine(h, cid, id)
	# a guest's messages can bunch up, so shots are counted against time rather than spaced exactly
	var wait: float = float(g.get("fast", g.wait)) * (Spells.T.bull_wait if h.t < float(h.mv.bull.get(cid, -9.0)) + 0.3 else 1.0)
	m.t = maxf(m.t, h.t - wait * 1.5)
	var perks: Dictionary = Gear.held(c).traits
	var dir: float = e.get("dir", me.get("dir", 0.0))
	var free: bool = e.get("free", false) and not g.get("magic", false) and perks.has("predatory") and _reeling_ahead(h, cid, at, dir, g.range + 3.0)
	if (m.n <= 0 and not perks.has("overdrawn")) or m.t + wait * 0.9 > h.t + 0.05:
		return
	m.t += wait * 0.9
	var kit := h.kit(cid)
	# the heavy shot: as hard as the power the host has seen built allows. Level 3 is the beam, which bites by itself (see beam)
	var heavy := -1
	var rico := -1                        # 5.9: 0 or 1, the size of a Ricochet
	if e.has("heavy"):
		heavy = clampi(int(e.heavy), 0, h.power_of(cid))
		if e.has("special"):              # the host looks up what is on this gun and never takes the fighter's word for it
			if String(e.special) != "ricochet" or not Foes.Moves.has_special(h, cid, "ricochet", id) or heavy < Foes.Moves.Specials.FROM_POWER:
				Foes.Moves._no(h, cid, "ricochet")
				return
			rico = heavy - Foes.Moves.Specials.FROM_POWER
		h.add_power(cid, -9.0)
		if heavy >= Fighter.POWER_MAX and rico < 0:
			m.n = 0
			h.beams[cid] = [h.t, -9.0]
			h.emit({"kind": "beam", "what": "start", "cid": cid, "gun": id, "at": at, "dir": dir})
			return
		m.t += g.wait * (Fighter.GUN_HEAVY_WAIT - 1.0) * 0.9
	var cost: int = 1 if heavy < 0 else (int(Fighter.RICO_COST[rico]) if rico >= 0 else int(Fighter.GUN_HEAVY[heavy].cost))
	# the burst of the last bullet also needs a whole magazine fired since the one before: blade hits put bullets back one at a time (5.10),
	# and a gun kept nearly empty would burst with every shot. since: {gun: rounds fired since its last burst}, missing = ready
	var since: Dictionary = m.get_or_add("since", {})
	var most := Fighter.mag_of(id, c.get("skills", {}), c.get("kit", []))
	var last: bool = (perks.has("final") or kit.burst) and m.n <= cost and not free and int(since.get(id, most)) + cost >= most
	if not free:
		since[id] = 0 if last else mini(int(since.get(id, most)) + cost, most)
	m.n = maxi(0, m.n - (0 if free else cost))
	at = h.near_me(at, e, 3.0)
	if g.get("magic", false):             # 6.3: no bullet, combat/own.gd knows what it does
		var aimed: Vector2 = e.to if e.get("to") is Vector2 and e.to.is_finite() else at + Vector2.from_angle(dir) * 6.0
		if m.n >= most - cost and Gear.Forge.level(c, id, "reload") >= Gear.Forge.MOST:
			h.mv.own.first[cid] = Gear.Forge.first_shot(most)
		Own._light(h, cid, id, me, at, dir, at + (aimed - at).limit_length(14.0))
		h.mv.own.first.erase(cid)
		Own.tell(h, cid, id, "light", at, {"dir": dir, "to": aimed})
		return
	var info := {"perks": perks, "of": g.shots}
	var extra := 1.0
	if m.get("hot", 0) > 0:
		m.hot -= 1
		extra += Gear.TUNE.jit
	if perks.has("punctual") and h.t - maxf(h.rolled.get(cid, -9.0), h.parried.get(cid, -9.0)) < Gear.TUNE.prompt_time + 0.1:
		extra += Gear.TUNE.prompt
	if perks.has("leveraged"):
		extra *= 1.0 + Gear.TUNE.debt
	if perks.has("desperate") and me.get("hp", 100.0) < me.get("max", 100.0) * Gear.TUNE.low:
		extra *= 1.0 + Gear.TUNE.low_dmg
	if h.t - h.rolled.get(cid, -9.0) < SkillTree.ROLL_HIT:      # 6.3, a skill
		extra *= 1.0 + stat(h, cid, "roll_hit")
	info.extra = extra
	if perks.has("burnout"):
		m.pulls = m.get("pulls", 0) + 1
		info.burn = m.pulls % 3 == 0
	if perks.has("targeted"):
		info.after = int(e.get("lock", 0))
	if m.n >= most - cost and Gear.Forge.level(c, id, "reload") >= Gear.Forge.MOST and not free:      # the forge's Fast reload, mastered: the first shot of a full magazine
		extra += Gear.Forge.first_shot(most)
	var power := (1.0 + stat(h, cid, "gun")) * hone(h, cid, id) * extra
	var pierce: int = g.pierce + int(stat(h, cid, "pierce"))
	if rico >= 0:
		_ricochet(h, cid, id, at, dir, info, power, rico, kit.pin)
		h.emit({"kind": "shot", "cid": cid, "gun": id, "at": at, "dir": dir, "heavy": heavy, "special": "ricochet"})
		return
	if heavy >= 0:
		power *= float(Fighter.GUN_HEAVY[heavy].dmg)
		pierce += int(Fighter.GUN_HEAVY[heavy].pierce)
		info.heavy = heavy
		info.push = float(Fighter.GUN_HEAVY[heavy].push)
	var out_of := Own.muzzle(h, cid, id, at, dir)
	at = out_of[0]
	dir = out_of[1]
	for i: int in g.shots:
		var way: float = dir + (h.rng.randf_range(-0.5, 0.5) + (i - (g.shots - 1) * 0.5)) * g.spread / maxf(1.0, g.shots - 1) if g.shots > 1 else dir + h.rng.randf_range(-1.0, 1.0) * g.spread
		var mine := info.duplicate()
		if kit.pin:
			mine.pin = true
		if last and i == g.shots / 2:
			mine.last = g.dmg * g.shots * power * (Gear.TUNE.last if perks.has("final") else Gear.KIT_TUNE.last)
			mine.last_r = Gear.TUNE.last_r if perks.has("final") else Gear.KIT_TUNE.last_r
			mine.last_earned = not perks.has("final")      # the kit's burst is no trait: a boss feels it without a parry first
		if g.has("burn"):                 # 6.2: what some of the newer guns do by themselves
			mine.fire = g.burn
		if g.has("slow"):
			mine.cold = g.slow
		if g.has("seeks") and not mine.has("after"):
			mine.after = int(e.get("lock", 0))
		if g.has("jumps") and heavy < 0:
			mine.jumps = int(g.jumps)
			mine.jump = Fighter.RICO_JUMP[0]
		mine.merge({"spd": g.speed, "left": g.range / g.speed, "dmg": g.dmg * power, "posture": g.posture * (Fighter.GUN_HEAVY_POSTURE if heavy >= 0 else 1.0),
			"pierce": 0 if g.has("blast") else pierce, "blast": g.get("blast", 0.0) * (Fighter.GUN_HEAVY_BLAST if heavy >= 0 else 1.0), "how": "gun"})
		Own.shot_info(h, cid, id, m, mine, i)
		add_shot(h, Attacks.gun_shot(id), at + Vector2.from_angle(dir) * 0.5, way, cid, 0, mine)
	var said := {"kind": "shot", "cid": cid, "gun": id, "at": at, "dir": dir}
	if heavy >= 0:
		said.heavy = heavy
	h.emit(said)


## The Gunner's special (5.9): one shot with a whole pull of the trigger in it. Whoever it hits, it jumps on to the next one near by
static func _ricochet(h: Foes, cid: int, id: String, at: Vector2, dir: float, info: Dictionary, power: float, size: int, pin: bool) -> void:
	var g: Dictionary = Gear.GUNS[id]
	info.erase("after")
	info.merge({"spd": minf(g.speed, 34.0), "left": g.range / minf(g.speed, 34.0), "dmg": g.dmg * g.shots * power * float(Fighter.RICO_DMG[size]), "posture": g.posture * 2.0,
		"pierce": 99, "blast": 0.0, "how": "gun", "heavy": Foes.Moves.Specials.FROM_POWER + size, "jumps": Fighter.RICO_HITS - 1, "jump": float(Fighter.RICO_JUMP[size])}, true)
	info.of = 1
	if pin:
		info.pin = true
	add_shot(h, "bullet", at + Vector2.from_angle(dir) * 0.5, dir, cid, 0, info)


## After a hit: turns to the nearest one it has not met yet, with open ground between. False when there is nobody left for it
static func _jump(h: Foes, s: Dictionary, info: Dictionary, from: Vector2) -> bool:
	if int(info.jumps) <= 0:
		return false
	var best := 0
	var close: float = info.jump
	for fid: int in h.near(from, info.jump):
		var f: Dictionary = h.st.foes[fid]
		var there := Vector2(f.x, f.y)
		var d := from.distance_to(there) - Attacks.radius_of(f)
		if info.hit.has(fid) or f.hp <= 0.0 or f.act == "sleep" or f.has("back") or Attacks.on_side(f, h.firm(s.cid)) or d >= close or not Foes.Moves.open_way(h, from, there):
			continue
		close = d
		best = fid
	if best == 0:
		return false
	var to := Vector2(h.st.foes[best].x, h.st.foes[best].y)
	info.jumps -= 1
	info.seek = best
	info.turned = true
	s.x = from.x
	s.y = from.y
	s.dir = (to - from).angle()
	s.left = (from.distance_to(to) + 3.0) / float(s.spd)
	h.emit({"kind": "move", "what": "jump", "cid": s.cid, "at": from, "to": to, "fid": best})
	return true


## One bite of the beam (power level 3 of a gun): everything hostile on the line. Only inside the second after the heavy shot that began it
static func beam(h: Foes, cid: int, me: Dictionary, at: Vector2, e: Dictionary) -> void:
	var b: Array = h.beams.get(cid, [])
	var id: String = h.owned(cid, "gun", me.get("gun", ""))
	if b.is_empty() or not Gear.GUNS.has(id) or me.get("down", false) or h.t - b[0] > Fighter.BEAM_TIME + 0.5 or h.t - b[1] < Fighter.BEAM_TICK * 0.5:
		return
	b[1] = h.t
	var g: Dictionary = Gear.GUNS[id]
	var dir: float = e.get("dir", me.get("dir", 0.0))
	at = h.near_me(at, e, 3.0)
	var n: float = g.dmg * g.shots / g.wait * Fighter.BEAM_DPS * Fighter.BEAM_TICK * (1.0 + stat(h, cid, "gun")) * hone(h, cid, id)
	var pin: bool = h.kit(cid).pin
	for fid: int in h.near(at, Fighter.BEAM_LEN):
		var f: Dictionary = h.st.foes[fid]
		var rel := (Vector2(f.x, f.y) - at).rotated(-dir)
		var rad := Attacks.radius_of(f)
		if rel.x < -rad or rel.x > Fighter.BEAM_LEN + rad or absf(rel.y) > Fighter.BEAM_WIDE + rad or f.has("from") and int(f.from) == h.firm(cid):
			continue
		var part := gun_part(h, cid, f, rel.x) * (LIGHT if h.shielded(f, at) else 1.0)
		h.damage(fid, n * part, cid, g.posture * 0.5, "gun", {"beam": true})
		if pin:
			h.brand(fid, "pin", cid)
	h.emit({"kind": "beam", "what": "bite", "cid": cid, "gun": id, "at": at, "dir": dir})


static func _reeling_ahead(h: Foes, cid: int, at: Vector2, dir: float, far: float) -> bool:
	for f: Dictionary in h.st.foes.values():
		var to := Vector2(f.x, f.y) - at
		if f.act == "stagger" and earned(h, cid, f) and not Attacks.on_side(f, h.firm(cid)) and to.length() < far and absf(angle_difference(dir, to.angle())) < 0.35 + atan2(Attacks.radius_of(f), to.length()):
			return true
	return false


## Takes the ammo out of the company's stock
static func take_ammo(h: Foes, cid: int, me: Dictionary, e: Dictionary) -> void:
	var c := h.company(cid)
	var id: String = h.owned(cid, "gun", me.get("gun", ""))
	if not Gear.GUNS.has(id) or e.get("gun", id) != id:
		return
	var most := Fighter.mag_of(id, c.get("skills", {}), c.get("kit", []))
	var m: Dictionary = h.mags.get(cid, {})
	if m.get("gun", "") != id:
		return                        # it hasn't fired yet, so it's still full
	var n := clampi(int(e.get("n", 0)), 0, most - m.n)
	if c.has("stock") and not Gear.free_ammo(c):      # 6.2: a main weapon reloads out of nothing
		n = SimSiege.ammo_take(h.st, cid, n)      # storage first, then the camp's crate in the hills
	m.n += n
	if n > 0:
		m.hot = m.n if e.get("hot", false) and Gear.held(c).traits.has("justintime") else 0


## 5.10, together only: a blade hit the host accepted puts one bullet back in the gun they carry, out of nothing and never above the magazine
static func feed(h: Foes, pid: int) -> void:
	var c := h.company(pid)
	var id: String = h.owned(pid, "gun", h.st.fighters.get(pid, {}).get("gun", ""))
	var m: Dictionary = h.mags.get(pid, {})
	if not Foes.Moves.flash_on(h) or not Gear.GUNS.has(id) or m.is_empty():
		return                        # (no count yet: it hasn't fired, so it's still full)
	var most := Fighter.mag_of(id, c.get("skills", {}), c.get("kit", []))
	if m.gun == id:
		if m.n >= most:
			return
		m.n += 1
	else:                             # they changed guns and this one hasn't fired since
		var kept: Dictionary = m.get("kept", {})
		if int(kept.get(id, most)) >= most:
			return
		kept[id] += 1
	h.emit({"kind": "move", "what": "load", "cid": pid, "gun": id})


## The same for a strike a fighter reports. Its number says which cuts belong to one swing; how fast swings can follow each other is the host's own sum
static func feed_blow(h: Foes, pid: int, weapon: String, blow: Variant) -> void:
	if not blow is int or not Foes.Moves.flash_on(h):
		return
	var f: Array = h.feeds.get(pid, [null, FEED_MOST, h.t])      # [the last swing that gave a bullet, bullets it may still give, when that was counted]
	h.feeds[pid] = f
	if f[0] == blow:
		return
	var gap := INF
	for a: String in ["swing1", "swing2", "swing3"]:
		gap = minf(gap, float(Fighter.swing_of(a, weapon).end))
	gap /= 1.0 + Gear.Forge.num(h.company(pid), weapon, "quick")
	f[1] = minf(FEED_MOST, float(f[1]) + (h.t - float(f[2])) / (gap / Gear.TUNE.fast * 0.8))
	f[2] = h.t
	if f[1] < 1.0:
		return
	f[0] = blow
	f[1] -= 1.0
	feed(h, pid)


# ---- spells ----

static func cast(h: Foes, cid: int, me: Dictionary, at: Vector2, e: Dictionary) -> void:
	var id: String = e.get("spell", "")
	if h.t - h.casts.get(cid, -9.0) < 0.15 or me.get("down", false) or not Gear.SPELLS.has(id):
		return
	var c := h.company(cid)
	if c.has("spells") and not id in c.spells and not Gear.knows(c, id) or not Gear.can_cast(Gear.klass_of(c), id):
		return
	# mana lives with the player. This keeps a rough count that an honest one never runs into
	var most: float = 1.5 * (Fighter.MANA + stat(h, cid, "mana"))
	var pool: Array = h.manas.get(cid, [most, h.t])
	pool = [minf(most, pool[0] + (h.t - pool[1]) * 14.0), h.t]
	var cost: float = Gear.mana_cost(c.get("skills", {}), id)
	h.manas[cid] = pool
	if h.t - h.parried.get(cid, -9.0) < Gear.TUNE.spell_time + 0.3 and h.perk(cid, "spellbound"):
		cost *= Gear.TUNE.spell_part
	if pool[0] < cost:
		return
	pool[0] -= cost
	h.casts[cid] = h.t
	at = h.near_me(at, e, 3.0 if id != "blink" else Fighter.BLINK + 3.0)
	var dir: float = e.get("dir", me.get("dir", 0.0))
	var power := spell_power(h, cid) * (1.0 + stat(h, cid, "sp_" + id))
	var ahead := Vector2.from_angle(dir)
	var to: Vector2 = e.get("to", at + ahead * 6.0) if e.get("to") is Vector2 and e.to.is_finite() else at + ahead * 6.0
	to = at + (to - at).limit_length(METEOR_MAX)
	Spells.cast(h, id, cid, at, dir, to, power)
	match id:
		"bolt":
			var fire := {"power": power, "how": "spell"}
			if Gear.klass_of(c) == "blast":      # 6.2: the Liquidator's bursts
				fire.splash = Spells.T.bolt * power
			add_shot(h, "bolt", at + ahead * 0.6, dir, cid, 0, fire)
		"lance":
			add_shot(h, "lance", at + ahead * 0.6, dir, cid, 0, {"power": power, "how": "spell"})
		"frost":
			h.st.zones.append({"kind": "frost", "x": at.x, "y": at.y, "r": 5.0, "left": 2.0})
			for fid: int in h.near(at, 5.0):
				h.st.foes[fid].slow = 4.0
				h.damage(fid, 8.0 * power, cid, 6.0, "spell")
		"chain":
			_chain(h, cid, at, dir, power)
		"heal":
			h.st.zones.append({"kind": "heal", "x": at.x, "y": at.y, "r": 3.2, "left": Foes.HEAL_LEFT + stat(h, cid, "long_heal"), "power": 1.0 + stat(h, cid, "heal")})
		"spikes":
			h.cast_n += 1
			for i in 6:
				var p := at + ahead * (1.6 + i * 1.5)
				var wait := 0.22 + i * 0.06
				h.st.zones.append({"kind": "spikes", "x": p.x, "y": p.y, "r": 1.15, "left": wait + 0.7, "wait": wait, "dir": dir, "cid": cid, "power": power, "n": h.cast_n})
		"void":
			h.st.zones.append({"kind": "void", "x": to.x, "y": to.y, "r": 4.5, "left": 3.0 + stat(h, cid, "long_void"), "tick": 0.3, "cid": cid, "power": power})
		"meteor":
			h.st.zones.append({"kind": "meteor", "x": to.x, "y": to.y, "r": 3.4, "left": 1.0, "cid": cid, "power": power})
	h.emit({"kind": "cast", "cid": cid, "spell": id, "at": at, "dir": dir, "to": to})
	var aim := DeckFx._nearest(h, to, 7.0, 1, [])
	DeckFx.used(h, cid, "spell", Vector2(h.st.foes[aim[0]].x, h.st.foes[aim[0]].y) if not aim.is_empty() else to, dir, aim[0] if not aim.is_empty() else 0)


const CHAIN_DMG := 20.0               # 5.17: was 30, and 0.85 a jump: two casts emptied a pack
const CHAIN_NEXT := 0.8

static func _chain(h: Foes, cid: int, at: Vector2, dir: float, power: float) -> void:
	var pts := [at]
	var from := at + Vector2.from_angle(dir) * 3.0
	var reach := 8.0
	var n := CHAIN_DMG * power
	var hit := {}
	while hit.size() < 5:
		var best := 0
		var close := reach
		for fid: int in h.near(from, reach):
			var gap := Vector2(h.st.foes[fid].x, h.st.foes[fid].y).distance_to(from) - Attacks.radius_of(h.st.foes[fid])
			if not hit.has(fid) and gap < close:
				close = gap
				best = fid
		if best == 0:
			break
		hit[best] = true
		from = Vector2(h.st.foes[best].x, h.st.foes[best].y)
		pts.append(from)
		h.damage(best, n, cid, 8.0, "spell")
		n *= CHAIN_NEXT
		reach = 6.0
	h.emit({"kind": "chain", "pts": pts})


## What's left of a gun's damage: bosses on their feet shrug most of it off, more the further it flew. The weak spots skill counts while they reel
static func gun_part(h: Foes, cid: int, f: Dictionary, flown: float) -> float:
	if f.act == "stagger" or f.act == "held":
		return 1.0 + stat(h, cid, "gun_stagger")
	var share: float = Attacks.FOES[f.kind].get("gun", 1.0)
	if Gear.main_hand(Gear.klass_of(h.company(cid))) == "gun":
		share = lerpf(share, 1.0, MAIN_GUN)      # 6.3: who shoots for a living gets through more armour
	return share * (clampf(1.0 - (flown - FAR) / FAR, FAR_LEAST, 1.0) if Attacks.FOES[f.kind].get("boss", false) else 1.0)


## Bosses only feel the traits of a gun while its owner fights them hand to hand: for a few seconds after a parry.
## Without this, a good gun and a lot of running would beat the Warden
static func earned(h: Foes, cid: int, f: Dictionary) -> bool:
	return not Attacks.FOES[f.kind].get("boss", false) or h.t - h.parried.get(cid, -99.0) < Gear.TUNE.earned


## Everything hostile in the circle is hit once, nests and anchors too. flown: how far a gun's shell came
## extra: how much of dmg comes from a gun's traits, as a factor
## how: "gun" = a blast out of a gun (bosses shrug it off like bullets), "blast" = any other explosion, "spell" = a meteor. The first two count as "blast" damage.
## Two blast items in the kit of whoever set it off: it cracks what it hits
static func boom(h: Foes, at: Vector2, r: float, dmg: float, posture: float, cid: int, how: String, flown := 0.0, extra := 1.0, more := {}) -> void:
	h.emit({"kind": "boom", "at": at, "r": r, "by": cid, "how": how})
	var gun := how == "gun"
	var kind := "blast" if how in ["gun", "blast"] else how
	var cracks: bool = kind == "blast" and h.kit(cid).burst
	var said := more.duplicate()
	if gun and cid > 0 and not said.has("item"):
		said["item"] = h.owned(cid, "gun", "")
	for fid: int in h.near(at, r):
		var f: Dictionary = h.st.foes[fid]
		var part: float = gun_part(h, cid, f, flown) if gun else 1.0
		if gun and Attacks.FOES[f.kind].has("opens") and h.shielded(f, at):
			part *= LIGHT
		if gun and not earned(h, cid, f):
			part /= extra
		h.damage(fid, dmg * part, cid, posture * (Attacks.FOES[f.kind].get("gun_sway", 1.0) if gun else 1.0), kind, said.duplicate())
		if more.has("fired"):
			h.add_power(cid, Fighter.POWER_GUN * 2.0 / float(more.fired))
		if cracks:
			h.brand(fid, "crack", cid)
	if kind == "blast":
		h.blast_stones(at, r, dmg, cid)


# ---- shots ----

## cid: 0 = a creature's, the pid for a player's shot (fid 0), the owning company for a guard's or pet's (fid its own). fid: who shot it. info stays on the host: dmg, posture, pierce, blast, how, power
static func add_shot(h: Foes, kind: String, at: Vector2, dir: float, cid: int, fid: int, info := {}) -> void:
	for s: Dictionary in h.st.shots:
		h.shot_n = maxi(h.shot_n, int(s.id) + 1)
	var k: Dictionary = Attacks.SHOTS[kind]
	h.st.shots.append({"id": h.shot_n, "kind": kind, "x": at.x, "y": at.y, "dir": dir, "cid": cid, "fid": fid, "left": info.get("left", k.left), "spd": info.get("spd", k.spd), "rad": k.rad})
	if info.has("spd") and info.has("dmg"):
		info.pull = h.t                # pellets of one pull share this
	if info.has("own"):                # 6.3: whose it is and what it does, for the picture
		h.st.shots[-1]["id_of"] = info.own[0]
		h.st.shots[-1]["what"] = info.own[1]
		if info.has("rad"):
			h.st.shots[-1].rad = info.rad
		if info.has("size"):
			h.st.shots[-1]["size"] = info.size
	info.hit = {}
	info.flown = 0.0
	if info.has("push"):
		h.st.shots[-1].heavy = int(info.heavy)      # so everybody sees it is a big one
	h.shot_info[h.shot_n] = info
	h.shot_n += 1


## A shot turned round by a parry
static func reflect(h: Foes, s: Dictionary, cid: int, at: Vector2, dir: float) -> void:
	s.cid = cid
	s.dir = dir
	s.back = true
	s.left = Attacks.SHOTS[s.kind].left
	s.spd = Attacks.SHOTS[s.kind].spd * 1.5
	s.x = at.x
	s.y = at.y
	h.shot_info[s.id] = {"hit": {}, "flown": 0.0}


static func step_shots(h: Foes, dt: float) -> void:
	var shots: Array = h.st.shots
	for i in range(shots.size() - 1, -1, -1):
		var s: Dictionary = shots[i]
		if not h.shot_info.has(s.id):
			h.shot_info[s.id] = {"hit": {}, "flown": 0.0}
		var info: Dictionary = h.shot_info[s.id]
		var spd: float = s.get("spd", Attacks.SHOTS[s.kind].spd)
		if info.has("seek") and h.st.foes.has(info.seek) and h.st.foes[info.seek].act != "dead":      # a Ricochet follows whoever it jumped at
			s.dir = (Vector2(h.st.foes[info.seek].x, h.st.foes[info.seek].y) - Vector2(s.x, s.y)).angle()
		if info.has("own"):
			Own.shot_step(h, s, info, dt)
		if info.has("after"):
			_bend(h, s, info, dt)
		var way := Vector2.from_angle(s.dir)
		var go := minf(spd * dt, spd * maxf(0.0, s.left))
		var steps := maxi(1, ceili(go / 1.0))
		var gone := false
		var wall := false
		for n in steps:
			var from := Vector2(s.x, s.y)
			var to := from + way * go / steps
			s.x = to.x
			s.y = to.y
			info.flown += go / steps
			if s.cid == 0 and h._trucks:
				gone = _truck(h, s, to)
				if gone:
					break
			gone = _touch(h, s, info, from, to)
			if not gone:
				wall = _wall(h, s, to)
				gone = wall
			if gone:
				break
			if info.get("turned", false):
				info.turned = false
				s.left += dt              # it goes on from there in the next step
				break
		s.left -= dt
		if (gone or s.left <= 0.0) and info.has("own") and Own.shot_over(h, s, info, wall, gone and not wall):
			continue
		if gone or s.left <= 0.0:
			Foes.Moves.lead_shot_ends(h, s, Vector2(s.x, s.y))
			if info.get("blast", 0.0) > 0.0:
				boom(h, Vector2(s.x, s.y), info.blast, info.dmg, info.posture, s.cid, String(info.get("how", "gun")), info.flown, info.get("extra", 1.0), _said(info, false).merged({} if info.has("heavy") or info.has("lvl") or s.cid <= 0 or s.fid != 0 or String(info.get("how", "gun")) != "gun" else {"fired": int(info.get("of", 1))}))
			if info.has("splash"):
				boom(h, Vector2(s.x, s.y), Spells.T.bolt_r, info.splash, 8.0, s.cid, "blast")
			if info.has("last"):
				boom(h, Vector2(s.x, s.y), info.get("last_r", Gear.TUNE.last_r), info.last, 10.0, s.cid, "gun", info.flown, 1.0 if info.get("last_earned", false) else 1e6)
			h.shot_info.erase(s.id)
			shots.remove_at(i)


## Turns towards the locked enemy, or whoever is nearest to its way
static func _bend(h: Foes, s: Dictionary, info: Dictionary, dt: float) -> void:
	var at := Vector2(s.x, s.y)
	if info.after == 0:
		var best := 0.5
		for fid: int in h.near(at, 14.0):
			var off := absf(angle_difference(s.dir, (Vector2(h.st.foes[fid].x, h.st.foes[fid].y) - at).angle()))
			if off < best:
				best = off
				info.after = fid
		if info.after == 0:
			return
	var f: Dictionary = h.st.foes.get(info.after, {})
	if f.is_empty() or info.hit.has(info.after) or absf(angle_difference(s.dir, (Vector2(f.x, f.y) - at).angle())) > 1.6:
		return
	s.dir = rotate_toward(s.dir, (Vector2(f.x, f.y) - at).angle(), Gear.TUNE.bend * dt)


## A creature's shot meets the truck it was meant for
static func _truck(h: Foes, s: Dictionary, at: Vector2) -> bool:
	var a: Dictionary = h._ai.get(s.fid, {})
	if a.is_empty() or a.what != "truck":
		return false
	var c: Dictionary = h.st.get("trucks", {}).get(a.id, {})
	if c.is_empty() or at.distance_to(Vector2(c.x, c.y)) > 1.2:
		return false
	h.hurt_truck(a.id, Attacks.SHOTS[s.kind].dmg)
	return true


## What a gun's traits do to whoever it hit. n: the damage dealt
static func _gun_traits(h: Foes, s: Dictionary, info: Dictionary, fid: int, f: Dictionary, n: float) -> void:
	var perks: Dictionary = info.get("perks", {})
	if perks.is_empty() or not earned(h, s.cid, f):
		return
	var p := Vector2(f.x, f.y)
	var tune: Dictionary = Gear.TUNE
	var part := gun_part(h, s.cid, f, info.flown) if Attacks.FOES[f.kind].get("boss", false) else 1.0      # bosses shrug these off like the bullets themselves
	if perks.has("frozen"):
		var a := h._mind(fid, f)
		a.poise = maxf(a.poise, h.t + tune.cold - 1.5)
		if not Attacks.FOES[f.kind].get("boss", false):
			f.slow = maxf(f.slow, tune.cold)
	if info.get("burn", false):
		h.ignite(fid, (tune.burn + tune.burn_part * minf(40.0, info.dmg * info.of)) / info.of * part, s.cid)
	if perks.has("weighty") and info.has("of"):
		h.shove(fid, way_of(s) * tune.push / info.of, s.cid)
	if perks.has("networking") and not info.has("jumped"):
		info.jumped = true
		var best := 0
		var close: float = tune.jump
		for o: int in h.near(p, tune.jump):
			var d := p.distance_to(Vector2(h.st.foes[o].x, h.st.foes[o].y))
			if o != fid and d < close:
				close = d
				best = o
		if best != 0:
			if h._now_and_then("jump%d" % s.cid, 0.08):
				h.emit({"kind": "chain", "pts": [p, Vector2(h.st.foes[best].x, h.st.foes[best].y)]})
			h.damage(best, n * tune.jump_part, s.cid, 3.0, "gun")
	var me: Dictionary = h.st.fighters.get(s.cid, {})
	if perks.has("sponsored") and not me.is_empty():
		h.sponsor(s.cid, Vector2(me.x, me.y), p, perks, minf(1.0, part))


## Hits whatever the shot passes. True once it's spent
static func _touch(h: Foes, s: Dictionary, info: Dictionary, from: Vector2, to: Vector2) -> bool:
	var k: Dictionary = Attacks.SHOTS[s.kind]
	var back: bool = s.get("back", false)
	for fid: int in (h.friendly if s.cid == 0 else h.hostile):
		if not h.st.foes.has(fid) or info.hit.has(fid) or (fid == s.fid and not back):
			continue
		var f: Dictionary = h.st.foes[fid]
		var p := Vector2(f.x, f.y)
		if f.act == "dead" or f.hp <= 0.0 or (s.cid != 0 and f.has("from") and int(f.from) == (h.firm(s.cid) if s.fid == 0 else int(s.cid))) or (s.cid == 0 and int(s.get("from", 0)) == f.cid and f.cid != 0) or Geometry2D.get_closest_point_to_segment(p, from, to).distance_to(p) > k.rad + Attacks.radius_of(f):
			continue
		info.hit[fid] = true
		if info.get("blast", 0.0) > 0.0:
			return true
		if back:
			h.damage(fid, k.dmg * float(info.get("back_dmg", 2.0)), s.cid, Fighter.CATCH_POSTURE, "melee", {"back": true})
			return true
		var how: String = info.get("how", "spell")
		var n: float = info.get("dmg", k.dmg * info.get("power", 1.0))
		var posture: float = info.get("posture", k.posture)
		if info.has("push") and Attacks.FOES[f.kind].get("boss", false):
			posture /= Fighter.GUN_HEAVY_POSTURE
		var blocked: bool = s.cid != 0 and h.shielded(f, from - way_of(s) * 0.5)
		if blocked:
			var part := LIGHT if how == "gun" else MAGIC_LIGHT
			n *= part
			posture *= part
		if how == "gun" and info.get("perks", {}).has("facetoface"):
			if info.flown < Gear.TUNE.close and earned(h, s.cid, f):
				n *= 1.0 + Gear.TUNE.close_part
				posture *= 2.0
			elif info.flown > Gear.TUNE.far:
				n *= 0.5
		if how == "gun" and not earned(h, s.cid, f):
			n /= info.get("extra", 1.0)
		if how == "gun":
			n *= gun_part(h, s.cid, f, info.flown)
		h.damage(fid, n, s.cid if s.fid == 0 else 0, posture, how if s.cid != 0 and s.fid == 0 else "melee", _said(info, blocked))
		if how == "gun" and s.fid == 0 and s.cid > 0 and not blocked and not info.has("heavy") and not info.has("lvl"):
			h.add_power(s.cid, Fighter.POWER_GUN * 2.0 / maxf(1.0, float(info.get("of", 1))))
		if how == "gun" and info.has("heavy") and s.fid == 0 and s.cid > 0 and h.kit(s.cid).burst and h._now_and_then("burst%d" % s.cid, Gear.KIT_TUNE.burst_wait):      # 6.2: heavy shots burst like heavy blows
			boom(h, p, Gear.KIT_TUNE.burst_r, n * Gear.KIT_TUNE.burst, Gear.KIT_TUNE.burst_posture, s.cid, "blast")
		if info.has("push") and not blocked and h.st.foes.has(fid) and f.hp > 0.0 and not f.has("fly"):
			h.launch(fid, way_of(s) * float(info.push), s.cid, from, int(info.heavy) >= 2)
		if k.has("slow") and h.st.foes.has(fid):
			f.slow = maxf(f.slow, k.slow)
		if info.has("hold") and h.st.foes.has(fid):
			Spells.hold(h, fid, info.hold)
		if info.has("mark") and h.st.foes.has(fid):
			h.brand(fid, info.mark, s.cid)
		if how == "gun" and not blocked:
			if info.has("fire"):
				h.ignite(fid, float(info.fire), s.cid)
			if info.has("cold") and h.st.foes.has(fid):
				f.slow = maxf(f.slow, float(info.cold))
			if info.get("pin", false):
				h.brand(fid, "pin", s.cid)
			_gun_traits(h, s, info, fid, f, n)
		if info.has("own") and not blocked and s.fid == 0:
			Own.shot_hit(h, s, info, fid, n)
		if how == "gun" and f.hp <= 0.0 and stat(h, s.cid, "gun_blast") > 0.0:
			boom(h, p, 2.6, BLAST_SKILL, 20.0, s.cid, "gun")
		if info.has("jumps"):
			return not _jump(h, s, info, p)
		if blocked or info.has("last") or info.hit.size() > info.get("pierce", k.get("pierce", 0)):
			return true
	return false


## What Foes.damage hears about a shot
static func _said(info: Dictionary, blocked: bool) -> Dictionary:
	var out := {"blocked": true} if blocked else {}
	if info.has("own"):
		out["item"] = info.own[0]
	for key: String in ["fourth", "sig"]:      # what the signature abilities ask about
		if info.has(key):
			out[key] = true
	if info.has("gold"):
		out["gold"] = true
	if not blocked and (info.has("heavy") or info.has("lvl")):
		out["lvl"] = int(info.get("heavy", info.get("lvl", 0)))
	return out


static func way_of(s: Dictionary) -> Vector2:
	return Vector2.from_angle(s.dir)


## Rocks and buildings stop shots. They pass over fences
static func _wall(h: Foes, s: Dictionary, to: Vector2) -> bool:
	var cell := h.solid_at(to)
	if cell == Foes.HOUSE and s.cid == 0:
		var bid := h.raids(s.fid)
		if bid != 0:
			h.hurt_build(bid, Attacks.SHOTS[s.kind].dmg * Attacks.FOES[h.st.foes[s.fid].kind].vs_build if h.st.foes.has(s.fid) else 6.0)
	elif cell == Foes.HOUSE and h.shot_info.get(s.id, {}).get("how", "") == "gun":
		var bid := h.rival_build(s.cid, to)
		if bid != 0:
			var info: Dictionary = h.shot_info[s.id]
			var n: float = info.dmg * Gear.WRECK.get(Gear.twin(h.owned(s.cid, "gun", "")), 0.4)
			h.raze(s.cid, bid, n)
	if cell == Foes.BASE and s.cid == 0 and h.shot_info.get(s.id, {}).get("over", false):
		return false                      # the guns of a base shoot over its own walls
	return cell != 0 and cell != Foes.FENCE


# ---- zones ----

static func step_zones(h: Foes, dt: float) -> void:
	var zones: Array = h.st.zones
	var spiky := false
	for i in range(zones.size() - 1, -1, -1):
		var z: Dictionary = zones[i]
		var at := Vector2(z.x, z.y)
		z.left -= dt
		match z.kind:
			"frost":
				for fid: int in (h.near(at, z.r) if not z.get("foe", false) else []):
					if z.get("soft", false):
						h._mind(fid, h.st.foes[fid]).poise = h.t
					if not z.get("soft", false) or not Attacks.FOES[h.st.foes[fid].kind].get("boss", false):
						h.st.foes[fid].slow = maxf(h.st.foes[fid].slow, 1.0)
			"tar", "smoke":               # from the shells of a company that took the depot (sim/spoils.gd)
				for fid: int in h.near(at, z.r):
					h.st.foes[fid][z.kind] = 0.3
			"spikes":
				spiky = true
				if z.wait > 0.0:
					z.wait -= dt
					if z.wait <= 0.0:
						z.wait = 0.0
						var hit: Dictionary = h.spiked.get_or_add(z.n, {})
						for fid: int in h.near(at, z.r):
							if not hit.has(fid):
								hit[fid] = true
								h.damage(fid, 26.0 * z.power, z.cid, 62.0, "spell")
								if z.get("ice", false):      # 6.1: the Mage's Ice wall
									h.Moves.Six.freeze(h, fid, z.cid)
			"void":
				z.tick -= dt
				var bite: bool = z.tick <= 0.0
				if bite:
					z.tick += 0.5
				for fid: int in h.near(at, z.r):
					h.pull(fid, at, dt)
					if bite:
						h.damage(fid, 7.0 * z.power, z.cid, 3.0, "spell")
			"blades", "verdict", "crash", "mines", "coil", "barrier", "quarantine", "orb", "blizzard":
				Spells.step(h, z, dt)
			"card":
				DeckFx.step_zone(h, z, dt)
			"own":
				Own.step_zone(h, z, dt)
			"turret":                     # 6.1: the Engineer's
				h.Moves.Six.step_turret(h, z, dt)
			"meteor":
				if z.left <= 0.0:
					boom(h, at, z.r, 125.0 * z.power, 70.0, z.cid, "spell")
			"stuck":                      # 5.9: a leader's charge. Fighters judge the burst on themselves
				if z.left <= 0.0:
					h.emit({"kind": "boom", "at": at, "r": z.r})
			"charge":
				var on: Dictionary = h.st.foes.get(int(z.get("stick", 0)), {})
				if not on.is_empty() and on.act != "dead":      # a Sticky charge rides on whoever it stuck to
					at = Vector2(on.x, on.y)
					z.x = at.x
					z.y = at.y
				if z.left <= 0.0:
					if z.has("special"):
						h.emit({"kind": "move", "what": "stick_burst", "cid": z.cid, "at": at, "hit": h.near(at, z.r).size()})
					boom(h, at, z.r, z.dmg, z.get("posture", 0.0), z.cid, "blast")
		if z.left <= 0.0:
			zones.remove_at(i)
	if not spiky:
		h.spiked.clear()


# ---- ultimates ----

static func ult(h: Foes, cid: int, me: Dictionary, at: Vector2, e: Dictionary) -> void:
	var fid := int(e.get("fid", 0))
	var u: Dictionary = h.ults.get(cid, {})
	var what: String = e.get("what", "")
	if what == "start":
		if not u.is_empty() or not h.st.foes.has(fid) or me.get("down", false) or h.t - h.ult_end.get(cid, -99.0) < REST:
			return
		var f: Dictionary = h.st.foes[fid]
		if f.cid != 0 or f.act == "dead" or f.hp <= 0.0 or at.distance_to(Vector2(f.x, f.y)) > Ult.REACH + 4.0 + Attacks.radius_of(f) + Foes.LATE:
			return
		var weapon := h.owned(cid, "weapon", me.get("weapon", "pipe"))
		h.ults[cid] = {"fid": fid, "t": h.t, "beats": 0, "good": 0, "perfect": 0, "weapon": weapon, "idle": 0.0,
			"power": hone(h, cid, weapon) * (1.0 + stat(h, cid, "melee")) * (1.0 + stat(h, cid, "ult")) * (1.25 if f.act == "stagger" else 1.0)}
		h.hold(fid)
		h.emit({"kind": "ult", "cid": cid, "what": "start", "fid": fid, "at": Vector2(f.x, f.y), "grade": 0, "n": 0, "weapon": weapon})
		return
	if u.is_empty() or u.fid != fid:
		return
	var there := Vector2(h.st.foes[fid].x, h.st.foes[fid].y) if h.st.foes.has(fid) else at
	var grade := clampi(int(e.get("grade", 0)), 0, 2)
	match what:
		"beat":
			if u.beats >= Ult.pattern(u.weapon).n or u.beats >= (h.t - u.t) / 0.25:
				return
			u.beats += 1
			u.good += 1 if grade == 1 else 0
			u.perfect += 1 if grade == 2 else 0
			h.emit({"kind": "ult", "cid": cid, "what": "beat", "fid": fid, "at": there, "grade": grade, "n": clampi(int(e.get("n", 0)), 0, u.beats), "weapon": u.weapon})
			if grade > 0:
				h.damage(fid, Ult.beat(u.weapon, grade, u.power), cid, 5.0, "ult")
		"finish":
			h.ults.erase(cid)
			h.ult_end[cid] = h.t
			h.release(fid)
			var hits: int = u.good + u.perfect
			DeckFx.finished(h, cid, fid, u.perfect >= Ult.pattern(u.weapon).n, hits == 0 or e.get("cut", false))
			h.emit({"kind": "ult", "cid": cid, "what": "finish", "fid": fid, "at": there, "grade": 2 if u.perfect >= Ult.pattern(u.weapon).n else (1 if hits * 2 >= u.beats and hits > 0 else 0), "n": hits, "weapon": u.weapon})
			if hits > 0 and not e.get("cut", false):
				h.damage(fid, Ult.finisher(u.weapon, u.good, u.perfect, u.power), cid, 30.0, "ult")


## Lets go of anyone whose ultimate stopped without a word: target gone, player down or disconnected
static func step_ults(h: Foes, dt: float) -> void:
	for cid: int in h.ults.keys():
		var u: Dictionary = h.ults[cid]
		var p: Dictionary = h.st.fighters.get(cid, {})
		u.idle = 0.0 if p.get("act", "") == "ult" else u.idle + dt
		if p.is_empty() or p.get("down", false) or u.idle > 0.8 or h.t - u.t > 9.0 or not h.st.foes.has(u.fid) or h.st.foes[u.fid].act == "dead":
			h.ults.erase(cid)
			h.ult_end[cid] = h.t
			h.release(u.fid)
			h.emit({"kind": "ult", "cid": cid, "what": "finish", "fid": u.fid, "at": Vector2(p.get("x", 0.0), p.get("y", 0.0)), "grade": 0, "n": u.good + u.perfect, "weapon": u.weapon})
