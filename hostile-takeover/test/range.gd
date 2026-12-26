extends SceneTree
## Making range work (5.10, step C of the combat design): a blade hit puts one bullet back in the gun you carry, a swap right after a hit gives
## stamina, and more of the early packs have somebody who shoots from the back.
## XDG_DATA_HOME=/tmp/range-test godot --headless --path . -s test/range.gd

const DT := 1.0 / 60.0

class FakeWorld:
	extends RefCounted
	func blocked(_x: int, _y: int) -> bool:
		return false

class FakeSim:
	extends RefCounted
	var state := {"t": 0.0, "seed": 5, "mode": "together", "foes": {}, "shots": [], "zones": [], "fighters": {}, "builds": {}, "companies": {}, "boss": 0}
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


## A host with one fighter in it, who has fired: the gun holds that many rounds, for the host too
func game(rounds := 2, mode := "together", weapon := "sabre", more := {}) -> Dictionary:
	var sim := FakeSim.new()
	sim.state.mode = mode
	sim.foes = Foes.new(sim)
	var c := {"weapon": weapon, "armor": "suit", "ceo": "", "gun": "pistol", "stock": {"ammo": 50}, "skills": {}, "hone": {}, "kit": [], "klass": "blade"}
	c.merge(more, true)
	var f := Fighter.new(1, c)
	f.pos = Vector2(50, 50)
	f.mag = rounds
	sim.state.companies[1] = c
	sim.state.fighters[1] = f.to_net()
	sim.foes.mags[1] = {"gun": "pistol", "n": rounds, "t": -9.0, "kept": {}}
	return {"sim": sim, "f": f, "c": c, "ev": [], "fx": [], "t": 0.0, "pins": {}, "told": 0, "ammo": 0}


## One step, and the host's word goes to the fighter as main.gd passes it on
func tick(g: Dictionary, input := {}) -> void:
	var sim: FakeSim = g.sim
	var f: Fighter = g.f
	if not input.has("aim"):
		input.aim = f.pos + Vector2(8, 0)
	input.ammo = g.ammo
	input.state = sim.state
	var happened := f.step(DT, input, sim.state.foes, func(_p: Vector2) -> bool: return false, sim.state.zones, sim.state.shots)
	sim.state.fighters[1] = f.to_net()
	for e: Dictionary in happened:
		if e.kind == "fx":
			g.fx.append(e)
		else:
			g.ev.append(e)
			sim.foes.from_fighter(1, e)
	g.t += DT
	if roundi(g.t * 60) % 2 == 0:
		sim.foes.step(1.0 / 30.0)
		sim.state.t += 1.0 / 30.0
		for id: int in g.pins:
			if sim.state.foes.has(id):
				sim.state.foes[id].x = g.pins[id].x
				sim.state.foes[id].y = g.pins[id].y
	while g.told < sim.seen.size():
		var e: Dictionary = sim.seen[g.told]
		g.told += 1
		if e.kind == "move" and e.get("what", "") == "load":
			f.loaded(String(e.gun))
		if e.kind == "foe_hit" and int(e.get("pid", 0)) == 1 and e.get("how", "") in ["gun", "melee", "heavy"] and float(e.get("n", 0.0)) > 0.0:
			f.hit_landed()


func run(g: Dictionary, seconds: float, input := {}) -> void:
	for i in roundi(seconds / DT):
		tick(g, input.duplicate())


func still(g: Dictionary, kind: String, at: Vector2, hp := 9999.0) -> int:
	var id: int = g.sim.foes.spawn(kind, at, 0)
	var f: Dictionary = g.sim.state.foes[id]
	f.act = "idle"
	f.dir = PI
	f.hp = hp
	f.max = hp
	g.sim.foes._mind(id, f).gap = 999.0
	g.pins[id] = at
	return id


func loads(g: Dictionary) -> int:
	return g.sim.seen.filter(func(e: Dictionary) -> bool: return e.kind == "move" and e.get("what", "") == "load").size()


func hits(g: Dictionary) -> int:
	return g.sim.seen.filter(func(e: Dictionary) -> bool: return e.kind == "foe_hit" and float(e.n) > 0.0).size()


func swing(g: Dictionary, wait := 1.4) -> void:
	tick(g, {"attack": true, "attack_hit": true})
	run(g, wait)


func _init() -> void:
	bullets()
	claims()
	bursts()
	swaps()
	packs()
	print("range: ", "all fine" if bad == 0 else "%d wrong" % bad)
	quit(bad)


# ---------------------------------------------------------------- the last bullet's burst: once a magazine, also for a gun kept nearly empty

## Fires n times. single: a hit put one bullet back before every shot, else the magazine is emptied and filled again. Returns how many shots burst
func _burst_count(gun: String, n: int, single: bool) -> int:
	var g := game(1, "together", "sabre", {"gun": gun, "kit": ["fuse", "satchel"], "klass": "blast"})
	var h: Foes = g.sim.foes
	var full := Fighter.mag_of(gun, {}, ["fuse", "satchel"])
	h.mags[1] = {"gun": gun, "n": full, "t": -9.0, "kept": {}}
	var found := 0
	for i in n:
		if single:
			h.mags[1].n = 1
		elif h.mags[1].n <= 0:
			h.mags[1].n = full
		h.t += 5.0
		g.sim.state.shots.clear()
		h.from_fighter(1, {"kind": "shoot", "gun": gun, "at": g.f.pos, "dir": 0.0})
		for s: Dictionary in g.sim.state.shots:
			found += 1 if h.shot_info[int(s.id)].has("last") else 0
	return found


func bursts() -> void:
	for gun: String in ["pistol", "rail", "cannon"]:
		var most := Fighter.mag_of(gun, {}, ["fuse", "satchel"])
		var by_mag := _burst_count(gun, most * 2, false)
		var by_hit := _burst_count(gun, most * 2, true)
		ok(by_mag == 2 and by_hit >= 1 and by_hit <= by_mag, "%s: two magazines burst %d times, the same shots fed one hit at a time %d" % [gun, by_mag, by_hit])


# ---------------------------------------------------------------- 1. blade hits load the gun

func bullets() -> void:
	var g := game()
	still(g, "brute", Vector2(51.8, 50))
	swing(g)
	ok(g.f.mag == 3 and g.sim.foes.mags[1].n == 3 and loads(g) == 1, "one blow that lands: from 2 bullets to %d, the host counts %d" % [g.f.mag, g.sim.foes.mags[1].n])
	ok(int(g.c.stock.ammo) == 50, "and storage keeps its 50 rounds")
	g = game()
	for y: float in [48.9, 50.0, 51.1]:
		still(g, "crawler", Vector2(51.6, y))
	swing(g)
	ok(hits(g) == 3 and g.f.mag == 3 and g.sim.foes.mags[1].n == 3, "one swing through %d creatures is still one bullet" % hits(g))
	g = game()
	swing(g)
	ok(g.f.mag == 2 and loads(g) == 0, "a swing at nothing gives none")
	g = game()
	still(g, "brute", Vector2(51.8, 50))
	for i in 3:
		tick(g, {"attack": true, "attack_hit": true})
		run(g, 0.45)
	run(g, 1.0)
	var blows: Array = g.ev.filter(func(e: Dictionary) -> bool: return e.kind == "strike").map(func(e: Dictionary) -> int: return e.blow)
	ok(blows.size() == 3 and g.f.mag == 5 and g.sim.foes.mags[1].n == 5, "a combo of three gives three (%d bullets, blows %s)" % [g.f.mag, blows])
	for w: String in Defs.WEAPONS:        # quick ones and those that cut several times in one swing
		g = game(0, "together", w)
		still(g, "brute", Vector2(51.7, 50))
		for i in 4:
			tick(g, {"attack": true, "attack_hit": true, "hold": true, "aim": Vector2(51.7, 50)})
			run(g, 0.7, {"attack": true, "hold": true, "aim": Vector2(51.7, 50)})
		run(g, 1.0)
		var seen := {}
		for e: Dictionary in g.ev:
			if e.kind == "strike":
				seen[e.blow] = true
		if Fighter.Own.LIGHT.has(w):      # 6.3: magic items and saws don't swing. Each use that hits gives one, a saw as often as a quick blade would
			var uses: int = g.ev.filter(func(e: Dictionary) -> bool: return e.kind == "own" and e.what == "light").size()
			ok(g.f.mag >= 2 and g.f.mag <= mini(uses, g.f.mag_max) and g.sim.foes.mags[1].n == g.f.mag, "%s: used %d times, %d bullets" % [w, uses, g.f.mag])
			continue
		ok(seen.size() >= 2 and g.f.mag == mini(seen.size(), g.f.mag_max) and g.sim.foes.mags[1].n == g.f.mag, "%s: %d swings that landed, %d bullets" % [w, seen.size(), g.f.mag])
	g = game()
	var full: int = g.f.mag_max
	g.f.mag = full
	g.sim.foes.mags[1].n = full
	still(g, "brute", Vector2(51.8, 50))
	swing(g)
	swing(g)
	ok(g.f.mag == full and g.sim.foes.mags[1].n == full and loads(g) == 0, "never above the magazine of %d" % full)
	g = game()
	g.sim.foes.mags.clear()
	still(g, "brute", Vector2(51.8, 50))
	swing(g)
	ok(loads(g) == 0 and g.sim.foes.mags.get(1, {}).is_empty(), "a gun that never fired is full for the host")
	# the heavy blow, and a bullet that can really be fired afterwards
	g = game(0)
	still(g, "brute", Vector2(51.8, 50))
	tick(g, {"heavy": true, "heavy_hit": true})
	run(g, 1.4)
	ok(g.f.mag == 1, "a heavy blow gives one too")
	tick(g, {"swap_hit": true})
	tick(g, {"attack": true, "attack_hit": true})
	run(g, 0.5)
	ok(g.f.mag == 0 and g.sim.foes.mags[1].n == 0 and g.sim.seen.any(func(e: Dictionary) -> bool: return e.kind == "shot"), "and that bullet can be fired: the host lets it go")
	# another gun in the hand since
	g = game(2, "together", "sabre", {"gun": "shotgun"})
	g.f._mags["pistol"] = 1
	g.f.mag = g.f.mag_max
	still(g, "brute", Vector2(51.8, 50))
	swing(g)
	ok(g.sim.foes.mags[1].n == 2 and g.f._mags.pistol == 1 and loads(g) == 0, "only the gun you carry is loaded, not the one you left")
	g = game(2, "together", "sabre", {"gun": "shotgun"})
	g.sim.foes.mags[1] = {"gun": "pistol", "n": 2, "t": -9.0, "kept": {"shotgun": 1}}
	g.f.mag = 1
	still(g, "brute", Vector2(51.8, 50))
	swing(g)
	ok(g.sim.foes.mags[1].kept.shotgun == 2 and g.f.mag == 2, "a gun taken out again is loaded before its first shot")
	# reloading at the same time
	g = game(1)
	g.ammo = 50
	still(g, "brute", Vector2(51.8, 50))
	swing(g, 0.8)
	tick(g, {"reload_hit": true})
	run(g, 3.0)
	ok(g.f.mag == g.f.mag_max and g.sim.foes.mags[1].n == g.f.mag_max and int(g.c.stock.ammo) == 50 - (g.f.mag_max - 2), "a reload after it takes one round less out of storage")
	# the flash strike and the Flying slash
	g = game()
	var fid := still(g, "brute", Vector2(56, 50))
	tick(g)
	g.sim.foes.Moves.flash_open(g.sim.foes, 1, "roll")
	g.f._flash_open("roll", [])
	tick(g, {"attack": true, "attack_hit": true, "aim": Vector2(56, 50)})
	run(g, 0.6, {"aim": Vector2(56, 50)})
	ok(hits(g) == 1 and g.f.mag == 3, "the strike of a flash loads one")
	g = game(2, "together", "sabre", {"moves": ["slash"], "move_on": {"sabre": "slash"}})
	for x: float in [53.0, 55.0, 57.0]:
		still(g, "brute", Vector2(x, 50))
	g.f.built = 2.0
	g.f._built_left = 3.0
	g.sim.foes.add_power(1, 2)
	tick(g, {"heavy": true, "heavy_hit": true})
	run(g, 1.2)
	ok(hits(g) == 3 and g.f.mag == 3, "a Flying slash through three loads one")
	fid = still(g, "brute", Vector2(51.8, 50))
	g.sim.state.foes[fid]["back"] = true
	var had: int = g.f.mag
	g.sim.foes.from_fighter(1, {"kind": "strike", "fid": fid, "dmg": 10.0, "posture": 0.0, "heavy": false, "act": "swing1", "blow": 900})
	ok(g.sim.foes.mags[1].n == had, "a creature that walks home takes no harm, so it loads nothing")
	g = game(2, "versus")
	still(g, "brute", Vector2(51.8, 50))
	swing(g)
	ok(hits(g) == 1 and g.f.mag == 2 and g.sim.foes.mags[1].n == 2 and loads(g) == 0, "in versus a hit loads nothing")


# ---------------------------------------------------------------- what a guest may claim

func claims() -> void:
	var g := game(0)
	var fid := still(g, "brute", Vector2(51.8, 50))
	var h: Foes = g.sim.foes
	h.from_fighter(1, {"kind": "move", "what": "load", "gun": "pistol", "n": 6})
	g.f.mag = 6
	g.sim.state.fighters[1] = g.f.to_net()
	h.from_fighter(1, {"kind": "shoot", "gun": "pistol", "at": g.f.pos, "dir": 0.0})
	ok(h.mags[1].n == 0 and g.sim.state.shots.is_empty(), "saying \"I have six bullets\" gives none, and nothing is fired")
	var far := still(g, "brute", Vector2(70, 50))
	h.from_fighter(1, {"kind": "strike", "fid": far, "dmg": 20.0, "posture": 5.0, "heavy": false, "act": "swing1", "blow": 1})
	h.from_fighter(1, {"kind": "strike", "fid": 9999, "dmg": 20.0, "posture": 5.0, "heavy": false, "act": "swing1", "blow": 2})
	ok(h.mags[1].n == 0, "a blow the host does not believe loads nothing")
	for i in 40:                          # forty swings in one moment
		h.from_fighter(1, {"kind": "strike", "fid": fid, "dmg": 1.0, "posture": 0.0, "heavy": false, "act": "swing1", "blow": 10 + i})
	ok(h.mags[1].n <= int(Arsenal.FEED_MOST), "forty swings in one moment give %d" % h.mags[1].n)
	g = game(0)
	fid = still(g, "brute", Vector2(51.8, 50))
	h = g.sim.foes
	h.mags[1].n = -1000                   # so the magazine is not what stops it
	for i in 100:
		for j in 6:
			h.from_fighter(1, {"kind": "strike", "fid": fid, "dmg": 1.0, "posture": 0.0, "heavy": false, "act": "swing1", "blow": 10 + i * 6 + j})
		h.step(0.1)
	var got: int = h.mags[1].n + 1000
	var honest: float = 10.0 / float(Fighter.swing_of("swing1", "sabre").end)
	ok(got <= honest * 1.6 + 2.0, "nor do sixty a second: %d in ten seconds, where swinging without a pause gives %d" % [got, roundi(honest)])
	g = game(0)
	fid = still(g, "brute", Vector2(51.8, 50))
	h = g.sim.foes
	for junk: Variant in ["x", null, NAN, [], {}, 1.5]:
		h.from_fighter(1, {"kind": "strike", "fid": fid, "dmg": 5.0, "posture": 0.0, "heavy": false, "act": "swing1", "blow": junk})
	h.from_fighter(1, {"kind": "strike", "fid": fid, "dmg": 5.0, "posture": 0.0, "heavy": false, "act": "swing1"})
	ok(h.mags[1].n == 0, "a blow without a proper number loads nothing, and junk does not trip the host")


# ---------------------------------------------------------------- 2. the swap

func swaps() -> void:
	var g := game()
	still(g, "brute", Vector2(51.8, 50))
	swing(g, 0.35)
	ok(hits(g) == 1 and g.f._hit_ago < Fighter.SWAP_HIT, "the blow has just landed")
	g.f.stamina = 40.0
	g.f._wait = 9.0                       # no getting back by itself while we look
	tick(g, {"swap_hit": true})
	var said: Array = g.fx.filter(func(e: Dictionary) -> bool: return e.what == "swap")
	ok(is_equal_approx(g.f.stamina, 40.0 + Fighter.SWAP_STA) and g.f.hand == "gun" and is_equal_approx(said[-1].get("sta", 0.0), 30.0), "a swap right after it gives 30 stamina, and says so")
	ok(float(g.f.to_net().swap_glow) > 0.9, "and the bar lights up")
	run(g, Fighter.GLOW + 0.1)
	ok(is_zero_approx(g.f.to_net().swap_glow), "for a moment")
	# the other way: a bullet that lands
	var h: Foes = g.sim.foes
	for at: float in [3.0, 6.2]:
		run(g, at - (g.t - 0.35))
		tick(g, {"swap_hit": true} if g.f.hand == "blade" else {})
		g.f.mag = 3
		h.mags[1].n = 3
		tick(g, {"attack": true, "attack_hit": true})
		run(g, 0.25)
		g.f.stamina = 40.0
		g.f._wait = 9.0
		tick(g, {"swap_hit": true})
		var gave: float = g.f.stamina - 40.0
		ok(is_equal_approx(gave, 0.0 if at < 6.0 else 30.0), "after a bullet that landed, %.1f s after the last bonus: %d stamina" % [at + 0.25, roundi(gave)])
	g = game()
	still(g, "brute", Vector2(51.8, 50))
	swing(g, 0.35)
	run(g, Fighter.SWAP_HIT + 0.05)
	g.f.stamina = 40.0
	g.f._wait = 9.0
	tick(g, {"swap_hit": true})
	ok(is_equal_approx(g.f.stamina, 40.0), "too long after the hit it gives nothing")
	g = game()
	still(g, "brute", Vector2(51.8, 50))
	swing(g, 0.35)
	g.f.stamina = g.f.max_stamina - 10.0
	g.f._wait = 9.0
	tick(g, {"swap_hit": true})
	ok(is_equal_approx(g.f.stamina, g.f.max_stamina), "never above a full bar")
	g = game()
	still(g, "brute", Vector2(51.8, 50))
	swing(g, 0.35)
	g.f.stamina = g.f.max_stamina
	tick(g, {"swap_hit": true})
	ok(g.f._swap_rest <= 0.0, "with a full bar the bonus is not used up")
	g = game(2, "versus")
	still(g, "brute", Vector2(51.8, 50))
	swing(g, 0.35)
	g.f.stamina = 40.0
	g.f._wait = 9.0
	tick(g, {"swap_hit": true})
	ok(is_equal_approx(g.f.stamina, 40.0) and g.f.hand == "gun", "in versus a swap is only a swap")


# ---------------------------------------------------------------- 3. the packs

func world(seed_: int, guide_done: bool, klass := "blade") -> Dictionary:
	var sim := Sim.new(seed_)
	sim.set_mode("together")
	var cid := sim.add_company("Acme", false, "engineer")
	var pid := sim.add_player(cid, "Ann", "engineer", klass)
	var f := Fighter.new(pid, Sim.look(sim.state, pid))
	f.pos = sim.hq_pos(cid) + Vector2(0.0, 40.0)
	sim.state.fighters[pid] = f.to_net()
	sim.need_foes()
	for i in 3:
		sim.step(1.0 / 30.0)
	sim.state.guide_done = guide_done
	sim.drain_events()
	return {"sim": sim, "cid": cid, "pid": pid}


func shoots(kind: String) -> bool:
	return Attacks.FOES[kind].get("ranged", false)


## Sends a pack as the clock would (own) or as a call would. {"kinds", "depth": how much further from the player its nearest shooter is than its farthest other one}
func pack(w: Dictionary, own: bool) -> Dictionary:
	var sim: Sim = w.sim
	var h: Dictionary = sim.hid.get_or_add("hunt", {}).get_or_add(w.cid, {"fids": [], "next": 1e9, "called": -99.0})
	h.called = -99.0
	var me := sim.where(w.pid)
	if own:
		if not SimHunt._send(sim, w.cid, h, sim.hq_pos(w.cid), 20.0, 34.0):
			return {}
	elif SimHunt.call_pack(sim, w.cid, w.pid) != "":
		return {}
	var out := {"kinds": {}, "lead": sim.state.hunt[w.cid].has("lead"), "tier": h.tier}
	var mid := Vector2(sim.state.hunt[w.cid].x, sim.state.hunt[w.cid].y)
	var goal := me if not own or me.distance_to(mid) < 60.0 else sim.hq_pos(w.cid)
	var way := mid.direction_to(goal)
	var back := INF
	var front := -INF
	for fid: int in h.fids:
		var f: Dictionary = sim.state.foes[fid]
		out.kinds[f.kind] = int(out.kinds.get(f.kind, 0)) + 1
		var d := (mid - Vector2(f.x, f.y)).dot(way)      # metres behind the middle
		if shoots(f.kind):
			back = minf(back, d)
		else:
			front = maxf(front, d)
	out.ranged = back < INF
	out.depth = back - front
	out.back = back
	sim.state.hunt.erase(w.cid)
	sim.state.foes.clear()
	sim.foes._ai.clear()
	return out


func packs() -> void:
	var crawlers := true
	for i in 12:
		var p := pack(world(100 + i, false), i % 2 == 0)
		crawlers = crawlers and (p.is_empty() or p.kinds.keys() == ["crawler"])
	ok(crawlers, "the very first pack is all crawlers, on 12 worlds")
	var brutes := true
	for i in 12:
		var w := world(200 + i, true)
		var p := pack(w, true)
		brutes = brutes and (p.is_empty() or p.kinds == {"brute": 1, "crawler": 2})
	ok(brutes, "the first one after the guide is the brute pack")
	for klass: String in ["blade", "gun"]:
		var w := world(7, true, klass)
		w.sim.state.companies[w.cid].brute_met = true
		var n := 0
		var with := 0
		var behind := 0
		var plain := 0
		var least := INF
		var kinds := {}
		for i in 400:
			var p := pack(w, i % 2 == 0)
			if p.is_empty():
				continue
			n += 1
			if p.ranged:
				with += 1
				behind += 1 if p.depth > 0.0 else 0
				least = minf(least, p.depth)
			elif not p.lead:
				plain += 1
			for k: String in p.kinds:
				kinds[k] = int(kinds.get(k, 0)) + 1
		var part := float(with) / n
		ok(n > 380 and part >= 0.65 and plain > 0, "early packs with somebody who shoots: %d of %d, %d%% (a third of them before 5.10). Kinds seen: %s" % [with, n, roundi(part * 100), kinds])
		ok(behind >= with * 0.95, "and it stands behind the others, seen from the player: in %d of %d (nearest case %.1f m)" % [behind, with, least])
	# they start from the back and stay there: the others reach you first
	var w := world(9, true)
	w.sim.state.companies[w.cid].brute_met = true
	w.sim.state.companies[w.cid]["hunts"] = 5
	var h: Dictionary = w.sim.hid.get_or_add("hunt", {}).get_or_add(w.cid, {"fids": [], "next": 1e9, "called": -99.0})
	var tries := 0
	while tries < 40:
		tries += 1
		h.called = -99.0
		if SimHunt.call_pack(w.sim, w.cid, w.pid) == "" and not w.sim.state.hunt[w.cid].has("lead") and h.fids.any(func(id: int) -> bool: return shoots(w.sim.state.foes[id].kind)):
			break
		w.sim.state.hunt.erase(w.cid)
		w.sim.state.foes.clear()
		w.sim.foes._ai.clear()
	var me: Vector2 = w.sim.where(w.pid)
	var first := {}
	for i in 30 * 12:
		w.sim.step(1.0 / 30.0)
		for id: int in h.fids:
			var f: Dictionary = w.sim.state.foes.get(id, {})
			if not f.is_empty() and Vector2(f.x, f.y).distance_to(me) < 4.0 and not first.has(id):
				first[id] = shoots(f.kind)
	ok(not first.is_empty() and first.values().count(true) == 0, "a called pack comes for you: %d of the others reach you, the shooters keep their distance" % first.size())
	# versus keeps its packs
	var v := Sim.new(3)
	var a := v.add_company("Acme", false, "")
	v.need_foes()
	v.step(1.0 / 30.0)
	var seen := {}
	for i in 60:
		var hv := {"fids": [], "next": 0.0, "called": -99.0, "sent": 1}
		if SimHunt._send(v, a, hv, v.hq_pos(a), 11.0, 17.0):
			var kinds := {}
			for id: int in hv.fids:
				kinds[v.state.foes[id].kind] = int(kinds.get(v.state.foes[id].kind, 0)) + 1
			seen[kinds.hash()] = kinds
		v.state.hunt.erase(a)
		v.state.foes.clear()
		v.foes._ai.clear()
	ok(seen.values().all(func(k: Dictionary) -> bool: return k in SimHunt.PACKS[0]) and seen.size() == 3, "versus still draws from the old packs: %s" % [seen.values()])
