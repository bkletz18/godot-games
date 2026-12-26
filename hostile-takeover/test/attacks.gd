extends SceneTree
## The attack controls of 5.4: hold to attack, the blade that follows the mouse, power levels and heavies, guard on F or on right click,
## the swap, Launch, the Takeover (brute only), slow time (solo only) and the cannon's new key.
## XDG_DATA_HOME=/tmp/attacks godot --headless --path . -s test/attacks.gd      (the guard choice writes settings.cfg, so give it its own folder)

const DT := 1.0 / 60.0

class FakeWorld:
	extends RefCounted
	var rocks := {}
	func blocked(x: int, y: int) -> bool:
		return rocks.has(Vector2i(x, y))

class FakeSim:
	extends RefCounted
	var state := {"t": 0.0, "seed": 5, "foes": {}, "shots": [], "zones": [], "fighters": {}, "builds": {}, "companies": {}, "boss": 0}
	var world: RefCounted = FakeWorld.new()
	var boss_hp := 1.0
	var foes: Foes
	var seen := []
	func emit_event(e: Dictionary) -> void:
		seen.append(e)
	func hurt_build(_bid: int, _n: float) -> void:
		pass

var bad := 0


func ok(yes: bool, what: String) -> void:
	print("ok   " if yes else "FAIL ", what)
	bad += 0 if yes else 1


func foe(kind: String, at: Vector2, more := {}) -> Dictionary:
	var f := {"kind": kind, "x": at.x, "y": at.y, "dir": PI, "hp": 9999.0, "max": 9999.0, "cid": 0, "act": "idle", "act_t": 0.0, "atk": {}, "posture": 0.0}
	f.merge(more, true)
	return f


## Steps a lone fighter. plan: [[seconds, input], ...]; keys ending in _hit count on the first step of their part only.
## Returns {"acts": every blow in order, "ev": what it told the host, "fx": [what], "f": the fighter, "dirs": the way it faced as each blow began}
func play(f: Fighter, plan: Array, foes := {}, blocked := Callable()) -> Dictionary:
	var out := {"acts": [], "ev": [], "fx": [], "f": f, "dirs": []}
	var last := ""
	for part: Array in plan:
		var first := true
		var left: float = part[0]
		while left > 0.0:
			f.stamina = f.max_stamina
			var i: Dictionary = {"aim": f.pos + Vector2.RIGHT * 3.0}
			i.merge(part[1], true)
			if not first:
				for k: String in i.keys():
					if k.ends_with("_hit"):
						i.erase(k)
			for e: Dictionary in f.step(DT, i, foes, blocked):
				if e.kind == "fx":
					out.fx.append(e.what)
				else:
					out.ev.append(e)
			first = false
			var now := f.act + str(f.combo) if Fighter.SWINGS.has(f.act) else ""
			if Fighter.SWINGS.has(f.act) and (now != last or f.act_t < DT * 1.5 and f.act_t > 0.0 and left < float(part[0]) - DT and out.acts.is_empty()):
				if now != last:
					out.acts.append(f.act)
					out.dirs.append(f.dir)
			last = now if Fighter.SWINGS.has(f.act) else ""
			left -= DT
	return out


func fresh(gear := {}) -> Fighter:
	var f := Fighter.new(1, gear)
	f.pos = Vector2(50, 50)
	return f


## A host with one fighter in it
func game(gear := {}) -> Dictionary:
	var sim := FakeSim.new()
	sim.foes = Foes.new(sim)
	var c := {"weapon": "sabre", "armor": "suit", "ceo": "", "gun": "pistol", "stock": {"ammo": 200}, "skills": {}, "hone": {}, "kit": []}
	c.merge(gear, true)
	var f := Fighter.new(1, c)
	f.pos = Vector2(50, 50)
	sim.state.companies[1] = c
	sim.state.fighters[1] = f.to_net()
	return {"sim": sim, "f": f, "c": c, "ev": [], "fx": [], "t": 0.0}


func tick(g: Dictionary, input := {}) -> void:
	var sim: FakeSim = g.sim
	var f: Fighter = g.f
	if not input.has("aim"):
		input.aim = f.pos + Vector2(6, 0)
	input.ammo = 200
	for e: Dictionary in f.step(DT, input, sim.state.foes, Callable(), sim.state.zones, sim.state.shots):
		if e.kind == "fx":
			g.fx.append(e.what)
		else:
			g.ev.append(e)
			sim.foes.from_fighter(1, e)
	sim.state.fighters[1] = f.to_net()
	g.t += DT
	if roundi(g.t * 60) % 2 == 0:
		sim.foes.step(1.0 / 30.0)


## A creature that stands where it is put and does nothing by itself
func still(g: Dictionary, kind: String, at: Vector2, more := {}) -> int:
	var id: int = g.sim.foes.spawn(kind, at, 0)
	var f: Dictionary = g.sim.state.foes[id]
	f.act = "idle"
	f.dir = PI
	f.merge(more, true)
	g.sim.foes._mind(id, f).gap = 999.0
	return id


func said(g: Dictionary, kind: String, what := "") -> Array:
	return g.sim.seen.filter(func(e: Dictionary) -> bool: return e.kind == kind and (what == "" or e.get("what", "") == what))


func _init() -> void:
	hold()
	aim()
	power()
	guns()
	guard()
	launch()
	takeover()
	shapes()
	slow_and_keys()
	mana()
	print("attacks: ", "all fine" if bad == 0 else "%d wrong" % bad)
	quit(1 if bad else 0)


# ---------------------------------------------------------------- C1 hold to attack

## Three creatures in one swing's reach (or one), far too tough to die
func pack(n: int) -> Dictionary:
	var foes := {}
	for i in n:
		foes[i + 1] = foe("crawler", Vector2(51.2, 50.0 + (i - (n - 1) * 0.5) * 0.7))
	return foes


## Seconds of holding the attack button that fill an empty mana bar
func fill_time(n: int, mage := false) -> float:
	var f := fresh({"weapon": "sabre", "ceo": "mage" if mage else ""})
	f.mana = 0.0
	var foes := pack(n)
	var t := 0.0
	while f.mana < f.max_mana - 0.01 and t < 200.0:
		f.stamina = f.max_stamina
		f.step(DT, {"aim": Vector2(53, 50), "attack": true, "attack_hit": t == 0.0, "hold": true}, foes, Callable())
		t += DT
	return t


## 5.7: mana comes once a swing, not once for each enemy in it (it filled an empty bar in about 5 s against a pack)
func mana() -> void:
	var got := {}
	for n: int in [1, 3]:
		for what: String in ["attack", "heavy"]:
			var f := fresh({"weapon": "sabre"})
			f.mana = 0.0
			var foes := pack(n)
			var hits := {}
			var t := 0.0
			var first := true
			var plain := 0.0
			while t < 1.2:
				f.stamina = f.max_stamina
				for e: Dictionary in f.step(DT, {"aim": Vector2(53, 50), what + "_hit": first}, foes, Callable()):
					if e.kind == "strike":
						hits[e.fid] = true
					elif e.kind == "own" and e.what == "heavy":      # 6.3: the host says whom it hurt (main.gd passes it on), once for each
						for fid: int in foes:
							hits[fid] = true
							f.own_landed(10.0)
				first = false
				t += DT
			plain = Fighter.MANA_TIME * t
			got["%s%d" % [what, n]] = [f.mana - plain, hits.size()]
	ok(got.attack1[1] == 1 and got.attack3[1] == 3 and got.heavy3[1] == 3, "one swing touches one creature, or all three: %s" % [got])
	ok(absf(got.attack1[0] - Fighter.MANA_HIT) < 0.05 and absf(got.attack3[0] - got.attack1[0]) < 0.001, "a normal hit gives %.1f mana against one enemy and %.1f against three" % [got.attack1[0], got.attack3[0]])
	ok(absf(got.heavy3[0] - got.heavy1[0]) < 0.001 and got.heavy1[0] > 0.0 and got.heavy1[0] <= Fighter.MANA_HEAVY + 0.05, "a heavy blow gives %.1f against one and %.1f against three (%.0f, or a third of it for each hit of a move with several)" % [got.heavy1[0], got.heavy3[0], Fighter.MANA_HEAVY])
	ok(is_equal_approx(Fighter.mana_for(false, 1), 2.0) and is_equal_approx(Fighter.mana_for(true, 1), 4.0) and is_equal_approx(Fighter.mana_for(true, 4), 4.0 / 3.0) and is_equal_approx(Fighter.MANA_PARRY, 8.0), "2 a hit, 4 a heavy one (5.8: 3 and 6 filled the bar too fast), a third for each hit of several, 8 a parry")
	ok(is_equal_approx(Fighter.MANA_TIME, 1.0) and is_equal_approx(Fighter.MANA_TIME_MAGE, 1.5) and is_equal_approx(Gear.SKILLS.flow.add.mana_regen, 0.3) and Gear.SKILLS.flow.about.contains("0.3") and is_equal_approx(Gear.TUNE.mana, 12.0)
		and Gear.TRAITS.renewable.about.contains("12") and is_equal_approx(Fighter.REST_HEAL, 12.0), "1 a second, 1.5 for the Battle Mage, Flow 0.3 a rank, Renewable 12, resting 12 a second, and the texts say so")
	var f := fresh({"weapon": "sabre"})
	f.mana = 0.0
	f.step(1.0 / 20.0, {"aim": Vector2(53, 50)}, {}, Callable())
	var m := fresh({"weapon": "sabre", "ceo": "mage"})
	m.mana = 0.0
	m.step(1.0 / 20.0, {"aim": Vector2(53, 50)}, {}, Callable())
	ok(is_equal_approx(f.mana, 0.05) and is_equal_approx(m.mana, 0.075), "standing still: %.3f in a twentieth of a second, the Battle Mage %.3f" % [f.mana, m.mana])
	var one := fill_time(1)
	var three := fill_time(3)
	ok(absf(one - three) < 0.05 and one > 10.0, "an empty bar takes %.1f s of steady attacks against one enemy and %.1f s against three (the Battle Mage %.1f s)" % [one, three, fill_time(3, true)])


func hold() -> void:
	var held := play(fresh(), [[3.0, {"attack": true, "attack_hit": true}]])
	ok(held.acts.size() >= 6 and held.acts.slice(0, 4) == ["swing1", "swing2", "swing3", "swing1"], "holding the button swings through the combo and round again: %s" % [held.acts])
	ok(not held.acts.any(func(a: String) -> bool: return Fighter.is_heavy(a)), "holding never turns into a heavy blow")
	var taps := []
	var plan := []
	for k in 12:
		plan.append([0.1, {"attack": true, "attack_hit": true}])
		plan.append([0.15, {}])
	taps = play(fresh(), plan).acts
	ok(taps.size() >= held.acts.size() - 1 and taps.slice(0, 3) == ["swing1", "swing2", "swing3"], "taps still work and are as fast: %d by taps, %d held in 3 s" % [taps.size(), held.acts.size()])
	var off := play(fresh(), [[2.0, {"attack": true, "attack_hit": true, "hold": false}]])
	ok(off.acts == ["swing1"], "with the setting off a held button is one swing: %s" % [off.acts])
	var f := fresh()
	play(f, [[0.1, {"attack": true, "attack_hit": true}]])
	var r := play(f, [[0.5, {"attack": true, "roll_hit": true, "move": Vector2.UP}]])
	ok(f.act == "roll" or "roll" in r.fx, "a roll still leaves a held swing in its wind-up")
	f = fresh()
	f.stamina = 0.0
	var dry := 0
	for k in 60:
		f.stamina = 0.0
		f._wait = 1.0
		for e: Dictionary in f.step(DT, {"attack": true, "aim": f.pos + Vector2.RIGHT}, {}, Callable()):
			dry += 1 if e.get("what", "") == "no_stamina" else 0
	ok(dry == 0, "out of breath, a held button waits and says nothing (%d complaints)" % dry)


# ---------------------------------------------------------------- C2 the blade follows the mouse

func aim() -> void:
	var f := fresh()
	var r := play(f, [[0.5, {"attack": true, "attack_hit": true, "aim": f.pos + Vector2(900, 0)}], [1.2, {"attack": true, "aim": f.pos + Vector2(0, 900)}]])
	ok(r.dirs.size() >= 3 and absf(r.dirs[0]) < 0.05, "the first blow goes where the mouse was")
	ok(r.dirs.size() >= 3 and absf(angle_difference(r.dirs[2], PI * 0.5)) < 0.05, "a blow in the middle of the combo starts where the mouse is now (%.2f, wanted 1.57)" % (r.dirs[2] if r.dirs.size() > 2 else -9.0))
	f = fresh()
	f.step(DT, {"attack": true, "attack_hit": true, "aim": f.pos + Vector2(3, 0)}, {}, Callable())
	var s := Fighter.swing_of("swing1", "pipe")
	var t := 0.0
	while f.act == "swing1" and f.act_t < s.w - DT:
		f.step(DT, {"attack": true, "aim": f.pos + Vector2(0, 3)}, {}, Callable())
		t += DT
	ok(f.dir > 1.2, "while the blade is raised it turns after the mouse: %.2f of 1.57 in %.2f s" % [f.dir, t])
	var foes := {7: foe("crawler", f.pos + Vector2(0, 1.6))}
	var hit := false
	for k in 20:
		for e: Dictionary in f.step(DT, {"attack": true, "aim": f.pos + Vector2(0, 3)}, foes, Callable()):
			hit = hit or e.kind == "strike"
	ok(hit, "and it hits what the mouse turned it to")


# ---------------------------------------------------------------- C3 power and heavies

func power() -> void:
	var f := fresh({"weapon": "sabre"})
	var foes := {1: foe("brute", f.pos + Vector2(1.8, 0))}
	var said_own := func(ev: Array) -> Array: return ev.filter(func(e: Dictionary) -> bool: return e.kind == "own" and e.what == "heavy")
	var r := play(f, [[0.1, {"heavy": true, "heavy_hit": true}], [1.4, {}]], foes)
	# 6.3: the heavy key gives each weapon's own attack, at every level and in the middle of a combo too. What each does: test/own.gd
	ok(said_own.call(r.ev).size() == 1 and int(said_own.call(r.ev)[0].lvl) == 0 and not r.ev.any(func(e: Dictionary) -> bool: return e.kind == "strike"), "the heavy key with no power: the weapon's own heavy attack")
	r = play(fresh(), [[0.1, {"attack": true, "attack_hit": true}], [0.36, {}], [0.1, {"heavy_hit": true}], [1.2, {}]])
	ok(r.acts == ["swing1"] and said_own.call(r.ev).size() == 1, "click, heavy: the same %s" % [r.acts])
	r = play(fresh(), [[0.1, {"attack": true, "attack_hit": true}], [0.36, {}], [0.1, {"attack": true, "attack_hit": true}], [0.36, {}], [0.1, {"heavy_hit": true}], [1.2, {}]])
	ok(r.acts == ["swing1", "swing2"] and said_own.call(r.ev).size() == 1, "click, click, heavy: the same %s" % [r.acts])
	# building it
	f = fresh({"weapon": "sabre"})
	play(f, [[1.0, {"attack": true, "attack_hit": true}]], foes)
	ok(f.built > 0.6 and f.built < 1.5, "two or three blows that land build about a level: %.2f" % f.built)
	var miss := fresh({"weapon": "sabre"})
	play(miss, [[1.0, {"attack": true, "attack_hit": true}]], {})
	ok(miss.built == 0.0, "blows that hit nothing build nothing")
	f.built = 2.0
	f._built_left = Fighter.POWER_HOLD
	play(f, [[Fighter.POWER_HOLD - 0.2, {}]])
	ok(f.level() == 2, "power holds for %.1f s after the last hit" % Fighter.POWER_HOLD)
	play(f, [[1.3, {}]])
	ok(f.level() == 0 or f.built < 1.0, "then it fades: %.2f" % f.built)
	var fast := fresh({"weapon": "daggers"})
	var slow := fresh({"weapon": "hammer"})
	fast._gain(1.0)
	slow._gain(1.0)
	ok(fast.built > 1.0 and slow.built < 1.0 and fast._built_left < slow._built_left, "daggers build faster and lose it sooner, the hammer builds slowly (%.2f and %.2f)" % [fast.built, slow.built])
	# a perfect parry and a hit
	f = fresh()
	f.built = 1.0
	f._built_left = 9.0
	var atk := Attacks.make("swipe", f.pos + Vector2(2, 0), PI, 1)
	var brute := foe("brute", f.pos + Vector2(2, 0), {"act": "attack", "act_t": atk.windup - 0.02, "atk": atk})
	var got := []
	for k in 6:
		brute.act_t += DT
		got.append_array(f.step(DT, {"aim": f.pos + Vector2(2, 0), "guard": true, "guard_hit": k == 0}, {1: brute}, Callable()))
	ok(got.any(func(e: Dictionary) -> bool: return e.kind == "parry" and e.perfect) and is_equal_approx(f.built, 2.0), "a perfect parry jumps one level: %.2f" % f.built)
	f = fresh()
	f.built = 2.4
	f._built_left = 9.0
	brute = foe("brute", f.pos + Vector2(2, 0), {"act": "attack", "act_t": atk.windup - 0.02, "atk": atk})
	for k in 6:
		brute.act_t += DT
		f.step(DT, {"aim": f.pos + Vector2(2, 0)}, {1: brute}, Callable())
	ok(f.hp < f.max_hp and is_equal_approx(f.built, 1.4), "getting hit drops one level: %.2f" % f.built)
	# each level
	for lvl in [1, 2, 3]:
		f = fresh({"weapon": "sabre"})
		f.built = float(lvl)
		f._built_left = 9.0
		foes = {1: foe("brute", f.pos + Vector2(1.8, 0)), 2: foe("crawler", f.pos + Vector2(7.5, 0.3))}
		r = play(f, [[0.1, {"heavy": true, "heavy_hit": true}], [1.4, {}]], foes)
		var own: Array = said_own.call(r.ev)
		ok(own.size() == 1 and int(own[0].lvl) == lvl and f.built == 0.0 and "power" in r.fx, "level %d: it goes out with that much power and spends all of it" % lvl)
	var hits := []
	for lvl in [0, 1, 2, 3]:
		var h := game({"weapon": "sabre"})
		var b1 := still(h, "brute", Vector2(52, 50), {"hp": 5000.0, "max": 5000.0})
		h.sim.foes.add_power(1, float(lvl))
		h.f.built = float(lvl)
		h.f._built_left = 9.0
		for k in 60:
			tick(h, {"heavy_hit": k == 0, "aim": Vector2(52, 50)})
		hits.append(5000.0 - h.sim.state.foes[b1].hp)
	ok(hits[0] > 0.0 and hits[1] > hits[0] and hits[2] > hits[1] and hits[3] > hits[2] * 1.1, "each level hits harder: %s" % [hits.map(func(n: float) -> int: return roundi(n))])
	ok(Fighter.swing_of("slam", "hammer", "p1").r > Fighter.swing_of("slam", "hammer").r, "the hammer's heavy covers more ground once it has power")
	# the host believes power only as far as it saw it built
	var g := game()
	var a := still(g, "brute", Vector2(52, 50), {"hp": 5000.0, "max": 5000.0})
	g.sim.foes.from_fighter(1, {"kind": "strike", "fid": a, "dmg": 9999.0, "posture": 0.0, "heavy": true, "act": "light", "lvl": 3})
	var first: float = 5000.0 - g.sim.state.foes[a].hp
	var w: Dictionary = Defs.WEAPONS.sabre
	ok(first <= w.dmg * Fighter.SWINGS.heavy.dmg * 1.05 * Attacks.CRIT, "the host does not believe a level nobody built (%d taken)" % roundi(first))
	g = game()
	a = still(g, "brute", Vector2(52, 50), {"hp": 5000.0, "max": 5000.0})
	g.f.built = 3.0
	g.f._built_left = 9.0
	for k in 5:
		g.sim.foes.from_fighter(1, {"kind": "strike", "fid": a, "dmg": 1.0, "posture": 0.0, "heavy": false, "act": "swing1"})
		g.sim.foes.t += 0.4
	var was: float = g.sim.state.foes[a].hp
	for k in 90:
		tick(g, {"heavy_hit": k == 0, "heavy": k < 5, "aim": Vector2(52, 50)})
	var took: float = was - g.sim.state.foes[a].hp
	ok(took > w.dmg * 2.0 * Fighter.Own.POWER[3] * 0.95 and said(g, "foe_hit").any(func(e: Dictionary) -> bool: return e.get("lvl", 0) == 3), "built honestly, full power lands in full on the host: %d (without power %d)" % [roundi(took), roundi(w.dmg * 2.0)])


# ---------------------------------------------------------------- C5 the swap, and the gun's heavies

func guns() -> void:
	var f := fresh({"weapon": "pipe"})
	var r := play(f, [[0.1, {"swap_hit": true}]])
	ok(f.hand == "blade" and "no_gun" in r.fx, "no gun: the swap stays on the blade and says so")
	f = fresh({"weapon": "pipe", "gun": "pistol"})
	r = play(f, [[0.1, {"swap_hit": true}]])
	ok(f.hand == "gun" and "swap" in r.fx and f.to_net().hand == "gun", "the swap puts the gun in the hand, and the others are told")
	r = play(f, [[1.0, {"attack": true, "attack_hit": true, "ammo": 50}]])
	var shots: Array = r.ev.filter(func(e: Dictionary) -> bool: return e.kind == "shoot")
	ok(shots.size() >= 2 and r.acts.is_empty(), "now a held click fires and swings nothing: %d shots in a second" % shots.size())
	f.mag = f.mag_max
	f._gun_wait = 0.0
	r = play(f, [[0.4, {"heavy_hit": true, "ammo": 50}]])
	ok(r.ev.filter(func(e: Dictionary) -> bool: return e.kind == "own" and e.id == "pistol" and e.what == "heavy").size() == 1 and f.mag == 0, "the heavy key with a gun: its own heavy, the pistol empties itself")
	play(f, [[1.0, {}]])
	f.mag = f.mag_max
	play(f, [[0.1, {"swap_hit": true}]])
	r = play(f, [[0.5, {"attack": true, "attack_hit": true}]])
	ok(f.hand == "blade" and r.acts.size() >= 1, "swapped back, a click swings again")
	r = play(f, [[0.5, {"shoot_hit": true, "ammo": 50}]])
	ok(r.ev.any(func(e: Dictionary) -> bool: return e.kind == "shoot"), "the quick shot key still fires with the blade in the hand")
	# on the host: each level
	var most := []
	for lvl in [0, 1, 2, 3]:
		var g := game()
		var id := still(g, "brute", Vector2(53, 50), {"hp": 5000.0, "max": 5000.0})
		g.sim.foes.add_power(1, float(lvl))
		g.f.built = float(lvl)
		g.f._built_left = 9.0
		g.f.hand = "gun"
		for k in 60:
			tick(g, {"heavy_hit": k == 0})
		most.append(5000.0 - g.sim.state.foes[id].hp)
	ok(most[0] > Gear.GUNS.pistol.dmg * 4.0 and most[1] > most[0] and most[2] > most[1] and most[3] > most[2], "the whole magazine from the hip, harder with each level: %s" % [most.map(func(n: float) -> int: return roundi(n))])
	var b := game({"gun": "rail"})
	var near := still(b, "brute", Vector2(55, 50), {"hp": 5000.0, "max": 5000.0})
	var far := still(b, "brute", Vector2(61, 50.4), {"hp": 5000.0, "max": 5000.0})
	var off := still(b, "brute", Vector2(55, 56), {"hp": 5000.0, "max": 5000.0})
	b.sim.foes.add_power(1, 3.0)
	b.f.built = 3.0
	b.f._built_left = 9.0
	b.f.hand = "gun"
	var from: Vector2 = b.f.pos
	for k in 80:
		tick(b, {"heavy_hit": k == 0})
	var st: Dictionary = b.sim.state.foes
	ok("beam" in b.fx and 5000.0 - st[near].hp > 60.0 and 5000.0 - st[far].hp > 60.0 and st[off].hp == 5000.0 and b.f.mag == 0,
		"the Rail rifle's beam bites everything on its line for %.1f s (%d and %d, nothing beside it) and empties the gun" % [Fighter.BEAM_TIME, roundi(5000.0 - st[near].hp), roundi(5000.0 - st[far].hp)])
	ok(b.f.pos.x < from.x - 2.0, "and its recoil slides you back: %.1f m" % (from.x - b.f.pos.x))
	b = game({"gun": "rail"})
	near = still(b, "brute", Vector2(55, 50), {"hp": 5000.0, "max": 5000.0})
	for k in 12:
		b.sim.foes.from_fighter(1, {"kind": "beam", "gun": "rail", "at": Vector2(50, 50), "dir": 0.0})
		b.sim.foes.t += 0.1
	ok(b.sim.state.foes[near].hp == 5000.0, "the host ignores a beam nobody earned")


# ---------------------------------------------------------------- C4 guard on F, or on right click

func _has_right(action: String) -> bool:
	return InputMap.action_get_events(action).any(func(e: InputEvent) -> bool: return e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT)


func _has_key(action: String, code: int) -> bool:
	return InputMap.action_get_events(action).any(func(e: InputEvent) -> bool: return e is InputEventKey and e.physical_keycode == code)


func guard() -> void:
	Settings.load_all()
	ok(_has_key("guard", KEY_F) and _has_right("heavy") and Settings.guard_way() == "key", "as it comes: guard on F, the heavy attack on right click")
	Settings.put("guard_on", "click")
	ok(_has_right("guard") and _has_key("heavy", KEY_F) and not _has_right("heavy") and Settings.guard_way() == "click", "the setting puts guard on right click and the heavy attack on F")
	Settings.load_all()
	ok(_has_right("guard") and Settings.v("guard_on") == "click", "and it is still so after the settings are read again")
	Settings.put("guard_on", "key")
	ok(_has_key("guard", KEY_F) and _has_right("heavy") and not _has_right("guard"), "and back")
	Settings.put("guard_on", "click")
	Settings.reset_keys()
	ok(_has_key("guard", KEY_F) and Settings.v("guard_on") == "key", "Reset all keys returns to guard on F")
	# the map moved to M and the market to X, except for somebody who has another action on one of those keys
	ok(_has_key("map", KEY_M) and _has_key("market", KEY_X), "as it comes: M opens the map, X the market")
	for c: Array in [[{"hunt": KEY_M}, KEY_X, KEY_M], [{"hunt": KEY_M, "market": KEY_K}, KEY_X, KEY_K], [{"hunt": KEY_K}, KEY_M, KEY_X], [{"map": KEY_L}, KEY_L, KEY_X]]:
		Settings.reset_keys()
		for a: String in c[0]:
			Settings._keys[a] = ["key", c[0][a]]
		Settings.save_all()
		Settings._keys.clear()
		InputMap.load_from_project_settings()
		Settings.load_all()
		ok(_has_key("map", c[1]) and (_has_key("market", c[2]) or c[2] == KEY_M), "own keys %s: the map is on %s" % [c[0].keys(), OS.get_keycode_string(c[1])])
	Settings.reset_keys()
	var kept := ConfigFile.new()          # settings from before there was such a question
	kept.load(Settings.PATH)
	if kept.has_section_key("settings", "guard_asked"):
		kept.erase_section_key("settings", "guard_asked")
	kept.save(Settings.PATH)
	Settings.load_all()
	ok(bool(Settings.v("guard_asked")), "somebody who has settings is not asked about right click")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.PATH))
	Settings.load_all()
	ok(not Settings.v("guard_asked"), "the very first start asks what right click should do")
	Settings.put("volume", 0.5)
	Settings.load_all()
	ok(not Settings.v("guard_asked"), "and still does after another setting was changed")
	Settings.put("guard_asked", true)
	Settings.load_all()
	ok(bool(Settings.v("guard_asked")), "until it got an answer")
	for a: String in ["heavy", "swap", "guard"]:
		ok(a in Settings.KEYS and UiSettings.NAMES.has(a), "the keys page has a row for %s" % a)
	# whichever button it is on, the fighter guards and parries the same
	var f := fresh()
	var atk := Attacks.make("swipe", f.pos + Vector2(2, 0), PI, 1)
	var brute := foe("brute", f.pos + Vector2(2, 0), {"act": "attack", "act_t": atk.windup - 0.05, "atk": atk})
	var got := []
	for k in 8:
		brute.act_t += DT
		got.append_array(f.step(DT, {"aim": f.pos + Vector2(2, 0), "guard": true, "guard_hit": k == 0}, {1: brute}, Callable()))
	ok(got.any(func(e: Dictionary) -> bool: return e.kind == "parry"), "a guard press still parries")
	f = fresh()
	f.step(DT, {"attack": true, "attack_hit": true}, {}, Callable())
	f.step(DT, {"guard": true, "guard_hit": true}, {}, Callable())
	ok(f.act == "guard", "and still leaves a swing in its wind-up")


# ---------------------------------------------------------------- C6 Launch

func launch() -> void:
	var g := game()
	var c := still(g, "crawler", Vector2(51.5, 50), {"hp": 400.0, "max": 400.0})
	for k in 150:
		tick(g, {"attack": true, "attack_hit": k == 0, "aim": Vector2(60, 50)})
		if not said(g, "launch", "go").is_empty():
			break
	var cr: Dictionary = g.sim.state.foes[c]
	var from := Vector2(cr.x, cr.y)
	ok(not said(g, "launch", "go").is_empty() and cr.has("fly"), "the last blow of a combo launches a small creature")
	for k in 30:
		g.sim.foes.step(1.0 / 30.0)
	ok(Vector2(cr.x, cr.y).distance_to(from) > Fighter.LAUNCH - 1.2 and cr.x > from.x + 3.0 and not cr.has("fly"), "it flies %.1f m the way you aim (%.1f)" % [Fighter.LAUNCH, Vector2(cr.x, cr.y).distance_to(from)])
	# where you aim: up
	g = game()
	c = still(g, "crawler", Vector2(50, 51.5), {"hp": 400.0, "max": 400.0})
	g.sim.foes.launch(c, Vector2(0, 5), 1, Vector2(50, 50))
	for k in 30:
		g.sim.foes.step(1.0 / 30.0)
	ok(g.sim.state.foes[c].y > 55.5, "the throw goes where the blow pointed")
	# into another creature
	g = game()
	c = still(g, "crawler", Vector2(52, 50), {"hp": 400.0, "max": 400.0})
	var b := still(g, "brute", Vector2(55, 50))
	g.sim.foes.launch(c, Vector2(5, 0), 1, Vector2(50, 50))
	for k in 30:
		g.sim.foes.step(1.0 / 30.0)
	var br: Dictionary = g.sim.state.foes[b]
	ok(not said(g, "launch", "crash").is_empty() and br.hp < br.max and br.posture >= 60.0 and g.sim.state.foes[c].hp < 400.0, "thrown into a brute, both are hurt and the brute is close to losing its balance (posture %d)" % roundi(br.posture))
	# into a wall
	g = game()
	for y in range(20, 30):
		g.sim.world.rocks[Vector2i(27, y)] = true
	g.sim.foes._read_rocks(Rect2i(0, 0, Defs.MAP.x, Defs.MAP.y))
	var at := Vector2(26.0 * Defs.CELL, 25.0 * Defs.CELL)
	c = still(g, "crawler", at, {"hp": 400.0, "max": 400.0})
	g.sim.foes.launch(c, Vector2(6, 0), 1, at - Vector2(2, 0))
	for k in 30:
		g.sim.foes.step(1.0 / 30.0)
	ok(not said(g, "launch", "wall").is_empty() and is_equal_approx(400.0 - g.sim.state.foes[c].hp, Foes.LAUNCH_WALL), "thrown into a rock it takes %d" % int(Foes.LAUNCH_WALL))
	# who stays put
	g = game()
	b = still(g, "brute", Vector2(52, 50))
	var boss: int = g.sim.foes.spawn("warden", Vector2(60, 60), 0)
	g.sim.state.foes[boss].act = "idle"
	g.sim.foes.launch(b, Vector2(5, 0), 1, Vector2(50, 50))
	g.sim.foes.launch(boss, Vector2(5, 0), 1, Vector2(58, 60), true)
	ok(not g.sim.state.foes[b].has("fly") and not g.sim.state.foes[boss].has("fly"), "a combo does not launch a brute, and nothing launches a boss")
	g.sim.foes.launch(b, Vector2(7, 0), 1, Vector2(50, 50), true)
	for k in 30:
		g.sim.foes.step(1.0 / 30.0)
	var moved: float = g.sim.state.foes[b].x - 52.0
	ok(moved > 1.0 and moved < 7.0 * Foes.LAUNCH_HEAVY + 0.6, "a heavy blow with power throws a brute back a little: %.1f m" % moved)
	# a pull stops in front of you
	g = game()
	c = still(g, "crawler", Vector2(53, 50), {"hp": 400.0, "max": 400.0})
	g.sim.foes.launch(c, Vector2(-9, 0), 1, Vector2(50, 50))
	for k in 10:
		g.sim.foes.step(1.0 / 30.0)
	ok(g.sim.state.foes[c].x > 50.9 and g.sim.state.foes[c].x < 52.6, "a pull brings it in front of you, not through you (%.1f m away)" % (g.sim.state.foes[c].x - 50.0))


# ---------------------------------------------------------------- C7 the Takeover

func takeover() -> void:
	var g := game()
	var b := still(g, "brute", Vector2(52, 50))
	var cr := still(g, "crawler", Vector2(50, 51.2))
	var f: Fighter = g.f
	var st: Dictionary = g.sim.state.foes
	tick(g)
	ok(f.take_target() == 0 and not g.sim.foes.take(b, 1), "a brute on its feet cannot be taken over")
	st[cr].act = "stagger"
	st[cr].stag = 9.0
	tick(g)
	ok(f.take_target() == 0 and not g.sim.foes.take(cr, 1), "other creatures are refused, by the fighter and by the host")
	for kind: String in Attacks.FOES:
		if kind not in Fighter.TAKE_KINDS:
			var o := still(g, kind, Vector2(50.5, 49.2), {"act": "stagger", "stag": 9.0})
			if g.sim.foes.take(o, 1):
				ok(false, "the host let a %s be taken over" % kind)
			st.erase(o)
	st[b].act = "stagger"
	st[b].stag = 9.0
	st[b].elite = 2
	tick(g)
	ok(f.take_target() == 0 and not g.sim.foes.take(b, 1), "nor a mini-boss, even a brute")
	st[b].erase("elite")
	f.pos = Vector2(40, 50)
	tick(g)
	ok(f.take_target() == 0, "nor from %d m away" % 12)
	f.pos = Vector2(50, 50)
	st[cr].act = "idle"
	g.sim.foes._mind(cr, st[cr]).gap = 999.0
	tick(g)
	ok(f.take_target() == b, "a brute that has lost its balance, close by: E takes it")
	tick(g, {"use_hit": true})
	ok(f.act == "ride" and int(st[b].get("rider", 0)) == 1 and st[b].cid != 0 and not said(g, "ride", "start").is_empty() and "takeover" in g.fx, "E: you are inside, and the host says so to everybody")
	ok(f.to_net().ride == b and f.incoming().is_empty(), "the others see who rides it")
	var hp := f.hp
	var from := Vector2(st[b].x, st[b].y)
	for k in 60:
		tick(g, {"move": Vector2.RIGHT, "aim": Vector2(70, 50)})
	ok(st[b].x > from.x + 2.0 and f.pos.distance_to(Vector2(st[b].x, st[b].y)) < 0.3, "it walks where you walk and you go with it: %.1f m in a second" % (st[b].x - from.x))
	# its own blows, on its old friends
	var victim := still(g, "crawler", Vector2(st[b].x + 2.2, 50), {"hp": 300.0, "max": 300.0})
	g.sim.foes._ai.erase(cr)
	for k in 90:
		tick(g, {"attack": k < 3, "attack_hit": k == 0, "aim": Vector2(70, 50)})
	ok(st[victim].hp < 300.0 and st[victim].get("dealt", {}).get(1, 0.0) > 0.0, "a click is its own swipe, and the hit counts as yours: %d" % roundi(300.0 - st[victim].hp))
	st[victim].hp = 300.0
	for k in 120:
		tick(g, {"heavy": k < 3, "heavy_hit": k == 0, "aim": Vector2(70, 50)})
	ok(st[victim].hp < 300.0, "right click is its slam: %d" % roundi(300.0 - st[victim].hp))
	ok(g.sim.foes._ai.get(cr, {}).get("what", "") != "fighter" and f.hp == hp, "its friends cannot reach you in there (they go for %s)" % [g.sim.foes._ai.get(cr, {}).get("what", "nothing")])
	# out again
	st[victim].hp = 300.0
	st[victim].x = st[b].x + 1.5
	st[victim].y = st[b].y
	tick(g, {"use_hit": true})
	ok(f.act != "ride" and f.ride == 0 and (not st.has(b) or st[b].act == "dead") and not said(g, "ride", "end").is_empty() and not said(g, "boom").is_empty(), "E again: you leap out and the body bursts")
	ok(st[victim].hp < 300.0 and f.iframes > 0.3, "the blast hurts what stood by (%d) and you land safe" % roundi(300.0 - st[victim].hp))
	# it ends by itself
	g = game()
	b = still(g, "brute", Vector2(52, 50), {"act": "stagger", "stag": 9.0})
	tick(g)
	tick(g, {"use_hit": true})
	var n := 0
	while g.f.act == "ride" and n < 800:
		tick(g)
		n += 1
	ok(absf(n / 60.0 - Fighter.TAKE_TIME) < 0.3 and not said(g, "ride", "end").is_empty(), "left alone it ends after %.0f s (%.1f)" % [Fighter.TAKE_TIME, n / 60.0])
	# the host says no
	g = game()
	b = still(g, "brute", Vector2(52, 50), {"act": "stagger", "stag": 9.0})
	tick(g)
	g.sim.state.foes[b].act = "idle"      # it got up between the key and the host
	var e := []
	g.f._use(e)
	g.f._foes = g.sim.state.foes
	n = 0
	while g.f.act == "ride" and n < 200:
		tick(g)
		n += 1
	ok(g.f.act != "ride" and n / 60.0 <= Fighter.TAKE_WAIT + 0.1 and said(g, "boom").is_empty(), "when the host refuses you are back on your feet in %.1f s, and nothing bursts" % (n / 60.0))
	# a guest does it too
	g = game()
	g.sim.state.companies[2] = g.c.duplicate(true)
	g.sim.state.fighters[2] = Fighter.new(2, g.c).to_net()
	g.sim.state.fighters[2].x = 52.0
	g.sim.state.fighters[2].y = 51.5
	b = still(g, "brute", Vector2(52, 50), {"act": "stagger", "stag": 9.0})
	g.sim.foes.from_fighter(2, {"kind": "ride", "what": "start", "fid": b})
	ok(int(g.sim.state.foes[b].get("rider", 0)) == 2 and said(g, "ride", "start")[0].get("pid", 0) == 2, "a second player's Takeover works the same and carries their number")
	g.sim.foes.from_fighter(1, {"kind": "ride", "what": "end", "fid": b})
	ok(int(g.sim.state.foes[b].get("rider", 0)) == 2, "nobody else can throw them out")


# ---------------------------------------------------------------- the shapes a moving mouse gives a blow

func shapes() -> void:
	var G: Script = load("res://combat/gesture.gd")
	var cases := {
		"": func(k: int) -> Vector2: return Vector2(4, 0),
		"wide": func(k: int) -> Vector2: return Vector2(4, 0).rotated(k * 0.08),
		"stab": func(k: int) -> Vector2: return Vector2(2.0 + k * 0.25, 0),
		"yank": func(k: int) -> Vector2: return Vector2(6.0 - k * 0.25, 0),
		"spin": func(k: int) -> Vector2: return Vector2(3, 0).rotated(k * 0.2)}
	for want: String in cases:
		var g: RefCounted = G.new()
		var got := ""
		for k in (30 if want == "spin" else 12):
			got = g.feed(cases[want].call(k), DT)
		ok(got == want, "the mouse %s: \"%s\"" % [{"": "held still", "wide": "swept sideways", "stab": "pushed away", "yank": "pulled back", "spin": "circled"}[want], got])
	var plain := Fighter.swing_of("swing1", "sabre")
	ok(Fighter.swing_of("swing1", "sabre", "wide").half > plain.half and Fighter.swing_of("swing1", "sabre", "stab").reach > plain.reach and Fighter.swing_of("swing1", "sabre", "spin").half >= PI - 0.01,
		"wide covers more of a circle, a stab reaches further, a spin goes all round")
	var f := fresh({"weapon": "sabre"})
	var foes := {1: foe("crawler", f.pos + Vector2(-1.5, 0))}
	var r := play(f, [[0.6, {"attack": true, "attack_hit": true, "shape": "spin"}]], foes)
	ok(r.ev.any(func(e: Dictionary) -> bool: return e.kind == "strike" and e.get("shape", "") == "spin"), "a spin cuts what stands behind you")
	f = fresh({"weapon": "sabre"})
	foes = {1: foe("crawler", f.pos + Vector2(2.0, 0))}
	r = play(f, [[0.6, {"attack": true, "attack_hit": true, "shape": "yank"}]], foes)
	var st: Array = r.ev.filter(func(e: Dictionary) -> bool: return e.kind == "strike")
	ok(st.size() >= 1 and st[0].get("push") is Vector2 and st[0].push.x < 0.0, "a pull drags what it cuts towards you")
	r = play(fresh(), [[0.6, {"attack": true, "attack_hit": true}]], {1: foe("crawler", Vector2(51.5, 50))})
	ok(r.ev.any(func(e: Dictionary) -> bool: return e.kind == "strike" and not e.has("shape")), "a still mouse is the plain blow")


# ---------------------------------------------------------------- slow time, and the keys

func slow_and_keys() -> void:
	var some := false
	var none := true
	for what: String in Fighter.SLOW:
		var solo: Array = Fighter.slow_time(what, true)
		var friends: Array = Fighter.slow_time(what, false)
		some = some or (float(solo[0]) < 1.0 and float(solo[1]) > 0.0)
		none = none and float(friends[0]) == 1.0 and float(friends[1]) == 0.0
	ok(some, "alone, the big moments slow the world for a blink")
	ok(none, "with friends nothing ever slows")
	var s := Session.new()
	ok(s.has_method("can_pause"), "main asks the session whether the game is solo before it slows anything")
	s.free()
	ok(_has_key("swap", KEY_C), "C swaps blade and gun")
	ok(InputMap.has_action("cannon") and not _has_key("cannon", KEY_C) and InputMap.action_get_events("cannon").size() == 1, "the cannon has a key of its own that is not C: %s" % UiSkin.key("cannon"))
	var taken := {}
	var clash := []
	for a: String in Settings.KEYS:
		if not InputMap.has_action(a):
			continue
		for e: InputEvent in InputMap.action_get_events(a):
			var k := UiSkin.key_name(e)
			if taken.has(k):
				clash.append("%s: %s and %s" % [k, taken[k], a])
			taken[k] = a
	ok(clash.is_empty(), "no two actions share a key %s" % [clash])
	ok(InputMap.action_get_events("shoot").is_empty() or not _has_key("shoot", KEY_F), "F is no longer the shoot key")
	for a: String in ["attack", "heavy", "guard", "swap", "roll"]:
		for e: InputEvent in InputMap.action_get_events(a):
			ok(not (e is InputEventKey and e.physical_keycode == KEY_SHIFT), "%s is not on Shift" % a)
