extends SceneTree
## The moves of 5.6: drawn attacks (Swordsman, Gunner, Explosives expert), the three class ultimates and the old one for a player without a class,
## Throw it back and what it refuses, slow time only alone, a second player's moves as the host sees them, and what a step of the fighter costs.
## XDG_DATA_HOME=/tmp/ultimates godot --headless --path . -s test/ultimates.gd

const DT := 1.0 / 60.0
const KITS := {"blade": ["edge", "guard"], "gun": ["sight", "spring"], "blast": ["fuse", "satchel"], "": []}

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


## A host with one fighter of that class in it
func game(klass := "", gear := {}) -> Dictionary:
	var sim := FakeSim.new()
	sim.foes = Foes.new(sim)
	var c := {"weapon": "sabre", "armor": "suit", "ceo": "", "gun": "pistol", "stock": {"ammo": 200}, "skills": {}, "hone": {}, "kit": KITS[klass].duplicate()}
	c.merge(gear, true)
	var f := Fighter.new(1, c)
	f.pos = Vector2(50, 50)
	sim.state.companies[1] = c
	sim.state.fighters[1] = f.to_net()
	return {"sim": sim, "f": f, "c": c, "ev": [], "fx": [], "t": 0.0, "hurt": 0}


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
			g.hurt += 1 if e.kind == "hurt" else 0
			sim.foes.from_fighter(1, e)
	sim.state.fighters[1] = f.to_net()
	g.t += DT
	if roundi(g.t * 60) % 2 == 0:
		sim.foes.step(1.0 / 30.0)


func run(g: Dictionary, seconds: float, input := {}) -> void:
	var first := true
	var left := seconds
	while left > 0.0:
		var i := input.duplicate()
		if not first:
			for k: String in i.keys():
				if k.ends_with("_hit"):
					i.erase(k)
		tick(g, i)
		first = false
		left -= DT


## A creature that stands where it is put and does nothing by itself
func still(g: Dictionary, kind: String, at: Vector2, more := {}) -> int:
	var id: int = g.sim.foes.spawn(kind, at, 0)
	var f: Dictionary = g.sim.state.foes[id]
	f.act = "idle"
	f.dir = PI
	f.hp = 9999.0
	f.max = 9999.0
	f.merge(more, true)
	g.sim.foes._mind(id, f).gap = 999.0
	return id


func said(g: Dictionary, kind: String, what := "") -> Array:
	return g.sim.seen.filter(func(e: Dictionary) -> bool: return e.kind == kind and (what == "" or e.get("what", "") == what))


func lost(g: Dictionary, fid: int) -> float:
	return 9999.0 - float(g.sim.state.foes[fid].hp)


## Holds the draw key while the mouse goes through these places, then lets go
func draw(g: Dictionary, spots: Array, more := {}) -> void:
	var first := true
	for p: Vector2 in spots:
		for k in 4:
			var i := {"draw": true, "draw_hit": first, "mouse": p, "aim": p}
			i.merge(more)
			tick(g, i)
			first = false
	tick(g, {"mouse": spots[-1], "aim": spots[-1]})


func _init() -> void:
	drawn()
	ultimates()
	throw_back()
	refusals()
	guest()
	slow_and_keys()
	cost()
	print("ultimates: ", "all fine" if bad == 0 else "%d wrong" % bad)
	quit(1 if bad else 0)


# ---------------------------------------------------------------- D1 drawn attacks

func drawn() -> void:
	# the Swordsman: a dash along the line
	var g := game("blade")
	var on := still(g, "brute", Vector2(56, 50))
	var corner := still(g, "crawler", Vector2(60, 55))
	var off := still(g, "crawler", Vector2(50, 58))
	g.f.ult = 100.0
	draw(g, [Vector2(53, 50), Vector2(56, 50), Vector2(60, 50), Vector2(60, 53), Vector2(60, 55.5)])
	ok(g.f.act == "dash" and is_equal_approx(g.f.ult, 100.0 - Fighter.DRAW_COST), "Swordsman: letting go starts the dash and takes one bar of three (%.0f left)" % g.f.ult)
	var safe := true
	var n := 0
	while g.f.act == "dash" and n < 120:
		safe = safe and g.f.iframes > 0.0
		tick(g)
		n += 1
	ok(g.f.pos.distance_to(Vector2(60, 55.5)) < 0.6 and safe, "he ends where the line ends, %.1f m away, in %.2f s, and nothing can hurt him on the way" % [g.f.pos.distance_to(Vector2(50, 50)), n * DT])
	run(g, 0.3)
	ok(lost(g, on) > 0.0 and lost(g, corner) > 0.0 and lost(g, off) == 0.0, "everything the line touches is cut, round the corner too (%.0f and %.0f), what stands aside is not" % [lost(g, on), lost(g, corner)])
	ok(said(g, "foe_hit").all(func(e: Dictionary) -> bool: return e.get("family", "") == "blade"), "it counts as blade damage for the Warden's hardening")
	# a tap, no class, no bar, and rolling out of it
	g = game("blade")
	g.f.ult = 100.0
	tick(g, {"draw": true, "draw_hit": true})
	tick(g, {"draw": true})
	tick(g, {})
	ok(g.f.act != "dash" and g.f.ult == 100.0 and g.ev.is_empty(), "a tap on the key does nothing and costs nothing")
	g.f.ult = 20.0
	tick(g, {"draw": true, "draw_hit": true})
	ok(g.f.act != "draw" and g.fx.has("no_draw"), "with less than one bar it does not start")
	g.f.ult = 100.0
	run(g, 0.3, {"draw": true, "draw_hit": true})
	ok(g.f.act == "draw", "holding the key draws")
	run(g, 0.2, {"draw": true, "roll_hit": true})
	ok(g.f.act == "roll" and g.f.ult == 100.0, "a roll gets you out of it and nothing is spent")
	g = game("blade")
	g.f.ult = 100.0
	run(g, 0.4, {"draw": true, "draw_hit": true, "mouse": Vector2(50.2, 50), "aim": Vector2(58, 50)})
	tick(g, {"mouse": Vector2(50.4, 50), "aim": Vector2(58, 50)})
	run(g, 0.5)
	ok(g.f.pos.distance_to(Vector2(50 + Fighter.DASH_LEAST, 50)) < 0.6, "no line drawn: a straight dash of %.0f m towards the mouse" % Fighter.DASH_LEAST)
	g = game("")
	g.f.ult = 100.0
	run(g, 0.3, {"draw": true, "draw_hit": true})
	ok(g.f.act != "draw" and g.fx.has("no_draw") and g.f.ult == 100.0, "without a class there is no drawn attack")
	# the Gunner: marks, shot in order
	g = game("gun")
	var a := still(g, "crawler", Vector2(56, 48))
	var b := still(g, "crawler", Vector2(58, 52))
	var c := still(g, "brute", Vector2(54, 54))
	g.f.ult = 100.0
	draw(g, [Vector2(58, 52), Vector2(57, 50), Vector2(56, 48), Vector2(55, 51), Vector2(54, 54), Vector2(56, 52), Vector2(58, 52)])
	ok(Array(g.f.marks) == [b, a, c, b] and g.f.act == "volley", "Gunner: the mouse marks what it passes over, in order, and again when it comes back: %s" % [Array(g.f.marks)])
	run(g, 1.0)
	var bolts := said(g, "move", "bolt")
	ok(bolts.size() == 4 and bolts.map(func(e: Dictionary) -> int: return e.fid) == [b, a, c, b], "every mark is shot, in that order")
	ok(is_equal_approx(lost(g, b), lost(g, a) * (2.0 + Gear.KIT_TUNE.bonus)) and lost(g, c) > 0.0 and is_equal_approx(g.f.ult, 100.0 - Fighter.DRAW_COST),
		"each shot does %.0f, and the second on a pinned one a quarter more (5.7: a pin helps your own bullets), for one bar" % lost(g, a))
	g = game("gun")
	g.f.ult = 100.0
	draw(g, [Vector2(53, 50), Vector2(56, 50)])
	ok(g.f.ult == 100.0 and g.f.act != "volley", "no mark, nothing spent")
	# the Explosives expert: bombs along the trail, one after another
	g = game("blast")
	var near := still(g, "crawler", Vector2(55, 46))
	var far := still(g, "crawler", Vector2(63, 46))
	g.f.ult = 100.0
	draw(g, [Vector2(54, 46), Vector2(57, 46), Vector2(60, 46), Vector2(63, 46), Vector2(64, 46)])
	var lying: Array = g.sim.state.zones.filter(func(z: Dictionary) -> bool: return z.kind == "charge")
	ok(lying.size() >= 4 and lying.size() <= Fighter.BOMB_MOST, "Explosives expert: %d bombs lie along the trail" % lying.size())
	var t0: float = g.t
	var first := -1.0
	var last := -1.0
	for k in 240:
		tick(g)
		if lost(g, near) > 0.0 and first < 0.0:
			first = g.t - t0
		if lost(g, far) > 0.0 and last < 0.0:
			last = g.t - t0
	ok(first > 0.0 and last > first + 0.3 and said(g, "boom").size() == lying.size(), "they go off one after another: the first after %.2f s, the last after %.2f s" % [first, last])
	ok(said(g, "foe_hit").all(func(e: Dictionary) -> bool: return e.how == "blast"), "and that is blast damage")


# ---------------------------------------------------------------- D2 the ultimates

func ultimates() -> void:
	# Thousand Cuts
	var worth := {}
	for how: String in ["none", "late", "perfect", "friends"]:
		var g := game("blade")
		var a := still(g, "brute", Vector2(54, 50))
		var b := still(g, "brute", Vector2(54, 55))
		g.f.ult = 100.0
		tick(g, {"ult_hit": true})
		tick(g)
		ok(g.f.act == "cuts" and g.f.ult == 0.0, "Thousand Cuts (%s): it starts at once, with nothing locked" % how) if how == "none" else null
		var held := false
		while g.f.act == "cuts":
			tick(g, {"mouse": Vector2(54, 55) if int(g.t * 4) % 2 == 0 else Vector2(54, 50)})
			held = held or (g.sim.state.foes[a].act == "held" and g.sim.state.foes[b].act == "held")
		var before := lost(g, a) + lost(g, b)
		if how == "none":
			ok(held and lost(g, a) > 0.0 and lost(g, b) > 0.0 and g.f.to_net().cuts >= 10, "he jumps between both, %d cuts, and what is cut is held in place" % g.f.to_net().cuts)
		if how == "friends":
			g.sim.foes.damage(a, 300.0, 2, 0.0, "gun")
			before += 300.0
		var at := Fighter.SHEATHE_AT if how in ["perfect", "friends"] else 0.75
		while g.f.act == "sheathe" and g.f.act_t < at - DT * 0.5:
			tick(g)
		if how != "none":
			tick(g, {"attack_hit": true})
		var n := 0
		while g.f.act == "sheathe" and n < 200:
			tick(g)
			n += 1
		run(g, 0.2)
		worth[how] = lost(g, a) + lost(g, b) - before
		if how == "none":
			ok(g.t <= 6.0 and g.hurt == 0 and g.sim.state.foes[a].act != "held" and g.sim.foes.mv.cuts.is_empty(), "over after %.1f s, never hurt, and they are let go" % g.t)
			ok(worth[how] > 0.0, "with no click at the end the cuts still burst (%.0f)" % worth[how])
	ok(worth.late > worth.none * 1.2 and worth.perfect > worth.late * 1.3, "the last click sheathes the sword: %.0f without, %.0f late, %.0f on the moment" % [worth.none, worth.late, worth.perfect])
	ok(worth.friends > worth.perfect * 1.1, "a friend's hits on what is held make the burst bigger: %.0f" % worth.friends)
	var g := game("blade")
	g.f.ult = 100.0
	run(g, 5.0, {"ult_hit": true})
	ok(g.f.act == "idle" and g.f.ult == Fighter.CUTS_BACK, "nothing to cut: it still runs, and %.0f of the meter stays" % g.f.ult)
	# against one boss: about a tenth of him, as the old one
	g = game("blade")
	var boss := still(g, "warden", Vector2(55, 50), {"hp": 4000.0, "max": 4000.0, "phase": 1})
	g.f.ult = 100.0
	tick(g, {"ult_hit": true})
	while g.f.act == "cuts" or (g.f.act == "sheathe" and g.f.act_t < Fighter.SHEATHE_AT - DT * 0.5):
		tick(g)
	tick(g, {"attack_hit": true})
	run(g, 1.0)
	var part := (4000.0 - float(g.sim.state.foes[boss].hp)) / 4000.0
	ok(part > 0.06 and part < 0.14, "a perfect Thousand Cuts with the steel sabre takes %.1f%% of the Warden (the old ultimate: %.1f%%)" % [part * 100.0, Ult.whole("sabre") * 1.16 / 40.0])
	# Bullet Storm
	g = game("gun")
	var front := still(g, "brute", Vector2(57, 50))
	var side := still(g, "brute", Vector2(50, 57))
	g.f.ult = 100.0
	tick(g, {"ult_hit": true})
	tick(g)
	ok(g.f.act == "storm", "Bullet Storm: it starts at once")
	var mag: int = g.f.mag
	while g.f.act == "storm" and g.t < 2.0:
		tick(g)
	var half := lost(g, front)
	ok(half > 0.0 and lost(g, side) == 0.0, "what you aim at is shredded (%.0f in 2 s), what stands aside is not" % half)
	while g.f.act == "storm":
		tick(g, {"aim": Vector2(50, 57)})
	run(g, 0.3)
	ok(lost(g, side) > 0.0 and lost(g, front) < half * 1.4 and g.f.mag == mag, "sweep the mouse and it follows: the other one lost %.0f. No bullet left the magazine" % lost(g, side))
	ok(g.t <= 6.0 and g.hurt == 0 and g.sim.foes.mv.storms.is_empty(), "over after %.1f s" % g.t)
	var pistol: Dictionary = Gear.GUNS.pistol
	var storm_all: float = pistol.dmg / pistol.wait * Fighter.STORM_WORTH * 1.08
	ok(lost(g, front) + lost(g, side) > storm_all - 60.0 and lost(g, front) + lost(g, side) < storm_all * (1.0 + Gear.KIT_TUNE.bonus) + 60.0,
		"all of it on one target is worth %.0f with the pistol and a long sight: %.0f before the pin, a quarter more on a pinned one" % [lost(g, front) + lost(g, side), storm_all])
	ok(said(g, "foe_hit").all(func(e: Dictionary) -> bool: return e.how == "gun" and e.get("family", "") == "gun"), "it is gun damage")
	# Carpet Bomb
	var got := {}
	for how: String in ["click", "none", "early"]:
		g = game("blast")
		var x := still(g, "brute", Vector2(58, 44))
		var y := still(g, "brute", Vector2(70, 44))
		g.f.ult = 100.0
		tick(g, {"ult_hit": true, "mouse": Vector2(54, 44)})
		ok(g.f.act == "call", "Carpet Bomb: the key starts the path where the mouse is") if how == "click" else null
		for k in 60:
			tick(g, {"mouse": Vector2(54 + k * 0.35, 44)})
			if g.f.act != "call":
				break
		while g.f.act == "call":
			tick(g, {"mouse": Vector2(75, 44)})
		var bomber := said(g, "move", "bomber")
		ok(bomber.size() == 1 and bomber[0].pts.size() >= 6 and g.f.act == "idle", "the bomber gets a path with %d bombs, and you are free again after %.1f s" % [bomber[0].pts.size(), g.t]) if how == "click" else null
		run(g, 0.45 if how == "early" else float(bomber[0].t) + 0.2)
		var down: int = g.sim.state.zones.filter(func(z: Dictionary) -> bool: return z.has("carpet")).size()
		if how != "none":
			tick(g, {"attack_hit": true})
		run(g, 4.0)
		got[how] = [lost(g, x), lost(g, y), down, said(g, "boom").size()]
		ok(g.sim.state.zones.is_empty() and g.sim.foes.mv.carpets.is_empty() and g.t <= 6.0 + 4.0, "%s: nothing is left lying" % how)
	ok(got.click[2] >= 6 and got.click[3] == got.click[2] and got.click[0] > 0.0 and got.click[1] > 0.0, "a click sets off every bomb at once: %d bombs, %.0f and %.0f" % [got.click[3], got.click[0], got.click[1]])
	ok(is_equal_approx(got.none[0], got.click[0] * Fighter.CARPET_NONE), "left alone they go off by themselves and do less: %.0f" % got.none[0])
	ok(got.early[3] < got.click[3] and got.early[0] > 0.0 and got.early[1] == 0.0, "a click before the bomber is through sets off only what has fallen: %d bombs" % got.early[3])
	# no class: today's ultimate
	g = game("")
	still(g, "brute", Vector2(53, 50))
	g.f.ult = 100.0
	run(g, 0.3, {"ult_hit": true})
	ok(g.f.act == "ult" and not g.f.stage.is_empty() and said(g, "ult", "start").size() == 1 and said(g, "move").is_empty(), "a player without a class keeps the old ultimate, circles and all")
	g = game("")
	g.f.ult = 100.0
	run(g, 0.3, {"ult_hit": true})
	ok(g.f.act != "ult" and g.f.ult == 100.0, "and it still needs a target")


# ---------------------------------------------------------------- D3 Throw it back

## A creature's shot about to hit the fighter from the right
func shot_at(g: Dictionary, kind := "spit") -> void:
	Arsenal.add_shot(g.sim.foes, kind, g.f.pos + Vector2(1.6, 0), PI, 0, 0)


func parry(g: Dictionary, kind := "spit") -> void:
	shot_at(g, kind)
	tick(g, {"guard": true, "guard_hit": true})
	for k in 20:
		tick(g, {"guard": true})
	run(g, 0.3)


func throw_back() -> void:
	var g := game("blade")
	var far := still(g, "spitter", Vector2(58, 50))
	parry(g)
	ok(g.f.caught == 1 and g.sim.state.shots.is_empty() and said(g, "move", "catch").size() == 1, "a parried shot hangs beside you instead of flying on")
	ok(lost(g, far) == 0.0, "nothing is hit until you throw")
	parry(g)
	parry(g, "needle")
	ok(g.f.caught == 3 and g.sim.foes.mv.caught[1] == ["spit", "spit", "needle"], "up to three: %s" % [g.sim.foes.mv.caught[1]])
	parry(g)
	ok(g.f.caught == 3 and g.sim.state.shots.size() <= 1 and g.sim.foes.mv.caught[1].size() == 3, "a fourth turns round at once, as before")
	run(g, 1.5)
	var before := lost(g, far)
	var there := Vector2(g.sim.state.foes[far].x, g.sim.state.foes[far].y)
	tick(g, {"attack_hit": true, "aim": there})
	var back: Array = g.sim.state.shots.filter(func(s: Dictionary) -> bool: return s.cid == 1 and s.get("back", false))
	ok(g.f.caught == 0 and back.size() == 3 and said(g, "move", "throw").size() == 1, "the next click throws all three where you aim")
	run(g, 1.0)
	var want: float = (Attacks.SHOTS.spit.dmg * 2 + Attacks.SHOTS.needle.dmg) * Fighter.CATCH_DMG[2]
	ok(lost(g, far) - before >= want - 0.1 and lost(g, far) - before <= want * Attacks.CRIT, "three together do %.0f: each %.1f times its own damage, and more once they have knocked it off balance" % [lost(g, far) - before, Fighter.CATCH_DMG[2]])
	# refusals
	g.sim.seen.clear()
	g.sim.foes.from_fighter(1, {"kind": "move", "what": "throw", "dir": 0.0})
	ok(g.sim.state.shots.is_empty() and said(g, "move", "refuse").size() == 1, "with nothing caught the host throws nothing")
	g.sim.foes.from_fighter(1, {"kind": "move", "what": "throw", "dir": NAN})
	ok(g.sim.state.shots.is_empty(), "nor for a direction that is no number")
	g = game("gun")
	still(g, "spitter", Vector2(58, 50))
	Arsenal.add_shot(g.sim.foes, "bullet", Vector2(52, 50), 0.0, 1, 0, {"dmg": 5.0, "how": "gun"})
	g.sim.foes.from_fighter(1, {"kind": "parry", "shot": g.sim.state.shots[0].id, "fid": 0})
	ok(not g.sim.foes.mv.caught.has(1), "a player's own bullet cannot be caught")
	shot_at(g)
	g.sim.state.fighters[1].x = 80.0
	g.sim.foes.from_fighter(1, {"kind": "parry", "shot": g.sim.state.shots[-1].id, "fid": 0})
	g.sim.state.fighters[1].x = 50.0
	ok(not g.sim.foes.mv.caught.has(1), "nor a shot that is nowhere near")
	g.sim.state.shots.clear()
	parry(g)
	ok(g.f.caught == 1, "a Gunner catches them too")
	run(g, Fighter.CATCH_HOLD + 0.3)
	ok(g.f.caught == 0 and said(g, "move", "throw").size() == 1, "kept longer than %.0f s it flies back by itself" % Fighter.CATCH_HOLD)
	parry(g)
	g.f.hp = 1.0
	g.f._harm(50.0, 0, {}, [])
	g.sim.state.fighters[1] = g.f.to_net()
	g.sim.foes.step(0.03)
	ok(g.f.caught == 0 and not g.sim.foes.mv.caught.has(1), "going down drops what you had caught")
	# an attack that cannot be parried cannot be caught
	g = game("blade")
	var brute := still(g, "brute", Vector2(52, 50))
	g.sim.foes.from_fighter(1, {"kind": "parry", "fid": brute})
	ok(not g.sim.foes.mv.caught.has(1), "parrying a blow catches nothing")


# ---------------------------------------------------------------- what the host does not believe

func refusals() -> void:
	var line := PackedVector2Array([Vector2(50, 50), Vector2(56, 50)])
	var g := game("gun")
	var x := still(g, "brute", Vector2(54, 50))
	g.sim.foes.from_fighter(1, {"kind": "move", "what": "dash", "pts": line})
	g.sim.foes.from_fighter(1, {"kind": "move", "what": "cuts"})
	g.sim.foes.from_fighter(1, {"kind": "move", "what": "carpet", "pts": line})
	g.sim.foes.step(0.2)
	ok(lost(g, x) == 0.0 and said(g, "move", "refuse").size() == 3 and g.sim.foes.mv.cuts.is_empty(), "a Gunner cannot claim the Swordsman's or the Explosives expert's moves")
	g = game("blade")
	x = still(g, "brute", Vector2(54, 50))
	for k in 4:
		g.sim.foes.from_fighter(1, {"kind": "move", "what": "dash", "pts": line})
	ok(said(g, "move", "dash").size() == 3 and said(g, "move", "refuse").size() == 1, "three bars are three drawn attacks: the fourth in a row is refused")
	g.sim.foes.from_fighter(1, {"kind": "move", "what": "cuts"})
	ok(g.sim.foes.mv.cuts.is_empty(), "and no ultimate straight after them")
	g = game("blade")
	x = still(g, "brute", Vector2(54, 50))
	for bad_line: Variant in [PackedVector2Array([Vector2(90, 90), Vector2(96, 90)]), [Vector2(50, 50), Vector2(NAN, 50)], [Vector2(50, 50), "x"], PackedVector2Array([Vector2(50, 50), Vector2(50, 300)]), 7, []]:
		g.sim.foes.from_fighter(1, {"kind": "move", "what": "dash", "pts": bad_line})
	g.sim.foes.step(0.5)
	ok(said(g, "move", "dash").is_empty() and lost(g, x) == 0.0, "lines that start elsewhere, are too long or are no lines are thrown away")
	g.sim.foes.from_fighter(1, {"kind": "move", "what": "cuts"})
	for k in 40:
		g.sim.foes.from_fighter(1, {"kind": "move", "what": "cut", "fid": x})
	ok(int(g.sim.foes.mv.cuts[1].n) <= 2, "cuts cannot come faster than the sword: %d of 40 at once counted" % g.sim.foes.mv.cuts[1].n)
	g.sim.foes.from_fighter(1, {"kind": "move", "what": "sheathe", "grade": 3})
	ok(said(g, "move", "sheathe")[0].grade == 0, "a perfect click claimed before the cutting is over counts as none")
	g.sim.foes.from_fighter(1, {"kind": "move", "what": "cuts"})
	ok(g.sim.foes.mv.cuts.is_empty(), "the next ultimate has to wait")
	g = game("gun")
	x = still(g, "brute", Vector2(54, 50))
	g.sim.foes.from_fighter(1, {"kind": "move", "what": "spray", "dir": 0.0})
	ok(lost(g, x) == 0.0, "no storm, no spray")
	g.sim.foes.from_fighter(1, {"kind": "move", "what": "storm"})
	for k in 30:
		g.sim.foes.from_fighter(1, {"kind": "move", "what": "spray", "dir": 0.0})
	ok(said(g, "move", "spray").size() == 1, "sprays cannot come faster than the storm fires")
	g.sim.foes.from_fighter(1, {"kind": "move", "what": "volley", "fids": [x, x, x, x]})
	g.sim.foes.from_fighter(1, {"kind": "move", "what": "volley", "fids": [x, "x"]})
	g.sim.foes.from_fighter(1, {"kind": "move", "what": "volley", "fids": []})
	ok(said(g, "move", "volley").is_empty(), "more marks on one creature than allowed, or marks that are no numbers, are refused")
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var junk := [0, -1, 1e30, NAN, "x", [], {}, Vector2(NAN, 0), null, PackedVector2Array([Vector2.INF])]
	for k in 3000:
		var e := {"kind": "move", "what": Foes.Moves.FROM[rng.randi() % Foes.Moves.FROM.size()]}
		for key: String in ["pts", "fids", "fid", "dir", "grade", "n", "at"]:
			if rng.randf() < 0.6:
				e[key] = junk[rng.randi() % junk.size()]
		g.sim.foes.from_fighter(1, e)
		if k % 50 == 0:
			g.sim.foes.step(0.05)
	ok(true, "3000 nonsense moves do not break the host")


# ---------------------------------------------------------------- a second player

func guest() -> void:
	var g := game("blade")
	var x := still(g, "brute", Vector2(54, 52))
	for pid: int in [2, 3, 4]:
		g.sim.state.companies[pid] = g.c.duplicate(true)
		g.sim.state.companies[pid].kit = KITS[["", "", "blade", "gun", "blast"][pid]].duplicate()
		g.sim.state.fighters[pid] = Fighter.new(pid, g.sim.state.companies[pid]).to_net()
		g.sim.state.fighters[pid].x = 52.0
		g.sim.state.fighters[pid].y = 52.0
	var line := PackedVector2Array([Vector2(52, 52), Vector2(58, 52)])
	g.sim.foes.from_fighter(2, {"kind": "move", "what": "dash", "pts": line})
	g.sim.foes.step(0.3)
	var e: Dictionary = said(g, "move", "dash")[0]
	ok(e.pid == 2 and e.pts == line and lost(g, x) > 0.0, "a guest's dash: the host cuts along the line and tells everybody whose it is and where it runs")
	g.sim.foes.from_fighter(3, {"kind": "move", "what": "volley", "fids": [x]})
	g.sim.foes.step(0.1)
	ok(said(g, "move", "bolt")[0].pid == 3 and said(g, "move", "bolt")[0].to.distance_to(Vector2(54, 52)) < 1.0, "a guest's marked shot is seen with where it goes")
	g.sim.foes.from_fighter(4, {"kind": "move", "what": "trail", "pts": line})
	ok(said(g, "move", "trail")[0].pid == 4 and g.sim.state.zones.filter(func(z: Dictionary) -> bool: return z.kind == "charge" and z.cid == 4).size() == 4, "a guest's bombs lie in the state, so everybody sees them")
	for k in 80:
		g.sim.foes.step(0.25)             # long enough for the host to believe a full meter again
	g.sim.foes.from_fighter(2, {"kind": "move", "what": "cuts"})
	g.sim.foes.from_fighter(2, {"kind": "move", "what": "cut", "fid": x})
	ok(g.sim.state.foes[x].act == "held" and said(g, "move", "cut")[0].pid == 2 and said(g, "move", "cut")[0].at is Vector2, "a guest's Thousand Cuts holds what it cut, for everybody")
	for k in 100:
		g.sim.foes.step(1.0 / 30.0)
	g.sim.foes.from_fighter(2, {"kind": "move", "what": "sheathe", "grade": 3})
	ok(said(g, "move", "sheathe")[0].pid == 2 and said(g, "move", "sheathe")[0].grade == 3 and g.sim.state.foes[x].act != "held", "and their click bursts it")
	g.sim.foes.from_fighter(3, {"kind": "move", "what": "storm"})
	g.sim.foes.from_fighter(3, {"kind": "move", "what": "spray", "dir": 0.0, "at": Vector2(52, 52)})
	ok(said(g, "move", "storm")[0].pid == 3 and said(g, "move", "spray")[0].pid == 3, "a guest's Bullet Storm is seen")
	g.sim.foes.from_fighter(4, {"kind": "move", "what": "carpet", "pts": line})
	ok(said(g, "move", "bomber")[0].pid == 4, "and a guest's bomber")
	for k in 30:
		g.sim.foes.step(1.0 / 30.0)
	g.sim.foes.from_fighter(4, {"kind": "move", "what": "blow"})
	ok(said(g, "move", "blow")[0].click and said(g, "move", "blow")[0].n == 3, "their click sets the bombs off")
	Arsenal.add_shot(g.sim.foes, "spit", Vector2(53, 52), PI, 0, 0)
	g.sim.foes.from_fighter(2, {"kind": "parry", "shot": g.sim.state.shots[-1].id, "fid": 0})
	g.sim.foes.from_fighter(3, {"kind": "move", "what": "throw", "dir": 0.0})
	ok(g.sim.foes.mv.caught.get(2, []) == ["spit"] and said(g, "move", "throw").is_empty(), "a guest's caught shot is theirs: nobody else can throw it")
	g.sim.foes.from_fighter(2, {"kind": "move", "what": "throw", "dir": 0.0})
	ok(said(g, "move", "throw")[0].pid == 2 and g.sim.state.shots.any(func(s: Dictionary) -> bool: return s.cid == 2 and s.get("back", false)), "they throw it themselves")
	# what the view needs of another player comes with their fighter
	var f := Fighter.new(2, {"kit": KITS.gun, "gun": "pistol"})
	var net := f.to_net()
	ok(net.klass == "gun" and net.has("caught") and net.has("pts") and net.has("marks") and net.has("cuts") and net.has("armed"), "a fighter's net copy carries the class, the line, the marks and what was caught")
	ok(var_to_bytes(net).size() < 1400, "and stays small: %d bytes" % var_to_bytes(net).size())


# ---------------------------------------------------------------- slow time, and the key

func slow_and_keys() -> void:
	for what: String in ["draw"]:
		var solo: Array = Fighter.slow_time(what, true)
		var friends: Array = Fighter.slow_time(what, false)
		ok(float(solo[0]) < 1.0 and float(solo[1]) > 0.0 and float(friends[0]) == 1.0 and float(friends[1]) == 0.0, "%s: the world slows alone and never with friends" % what)
	# 5.17: an ultimate runs at full speed, and there is as long to draw its path alone as with friends
	ok(float(Fighter.slow_time("call", true)[0]) == 1.0, "call: nothing slows")
	for solo: bool in [true, false]:
		var c := game("blast")
		c.f.ult = 100.0
		tick(c, {"ult_hit": true, "solo": solo, "mouse": Vector2(55, 50)})
		var there := 0.0
		while c.f.act == "call" and there < 9.0:
			c.f.step(DT, {"solo": solo, "mouse": Vector2(55, 50)}, {}, Callable())
			there += DT
		ok(absf(there - Fighter.CARPET_DRAW) < 0.1, "%.1f s for the bomber's path %s" % [there, "alone" if solo else "with friends"])
	# the same real seconds to draw in, alone and with friends
	var t := {}
	for solo: bool in [true, false]:
		var g := game("blade")
		g.f.ult = 100.0
		var k: float = Fighter.SLOW.draw[0] if solo else 1.0
		var real := 0.0
		tick(g, {"draw": true, "draw_hit": true, "solo": solo})
		while g.f.act == "draw" and real < 9.0:
			g.f.step(DT * k, {"draw": true, "solo": solo, "mouse": Vector2(55, 50)}, {}, Callable())
			real += DT
		t[solo] = real
	ok(absf(t[true] - Fighter.DRAW_TIME) < 0.1 and absf(t[false] - Fighter.DRAW_TIME) < 0.1, "you get %.1f real seconds to draw alone and %.1f with friends" % [t[true], t[false]])
	# harder to hurt while drawing, with friends only
	var took := {}
	for solo: bool in [true, false]:
		var g := game("blade")
		g.f.ult = 100.0
		run(g, 0.2, {"draw": true, "draw_hit": true, "solo": solo})
		g.f._last_input = {"solo": solo}
		took[solo] = g.f._harm(20.0, 0, {}, [])
	ok(is_equal_approx(took[false], took[true] * Fighter.DRAW_GUARD), "with friends a hit while you draw does %.0f instead of %.0f" % [took[false], took[true]])
	ok(InputMap.has_action("draw") and "draw" in Settings.KEYS and load("res://ui/settings_view.gd").NAMES.has("draw"), "the drawn attack has a key of its own on the keys page: %s" % UiSkin.key("draw"))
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
	for a: String in ["attack", "heavy", "guard", "swap", "roll", "ultimate", "use"]:
		for e: InputEvent in InputMap.action_get_events(a):
			if e is InputEventKey and e.physical_keycode == KEY_SHIFT:
				ok(false, "%s is a tap and must not be on Shift" % a)
	ok(true, "nothing you tap is on Shift: it is only held, to draw")


# ---------------------------------------------------------------- what a step costs

func cost() -> void:
	var g := game("blade")
	for k in 12:
		still(g, "crawler", Vector2(54 + k % 4 * 2, 46 + k / 4 * 3))
	var foes: Dictionary = g.sim.state.foes
	var f: Fighter = g.f
	var quiet := {"aim": Vector2(56, 50), "mouse": Vector2(56, 50)}
	var none := Callable()
	var t0 := Time.get_ticks_usec()
	for k in 20000:
		f.step(DT, quiet, foes, none)
	var plain := (Time.get_ticks_usec() - t0) / 20000.0
	var busy := {"aim": Vector2(56, 50), "mouse": Vector2(56, 50), "draw": true}
	var worst := 0.0
	t0 = Time.get_ticks_usec()
	for k in 20000:
		if k % 400 == 0:
			f.ult = 100.0
			f.klass = ["blade", "gun", "blast"][k / 400 % 3]
			f.step(DT, {"aim": Vector2(56, 50), "mouse": Vector2(56, 50), "ult_hit": k % 800 == 0, "draw_hit": k % 800 != 0, "draw": true}, foes, none)
		busy.mouse = Vector2(56.0 + sin(k * 0.05) * 5.0, 50.0 + cos(k * 0.031) * 4.0)
		var one := Time.get_ticks_usec()
		f.step(DT, busy, foes, none)
		worst = maxf(worst, Time.get_ticks_usec() - one)
	var moves := (Time.get_ticks_usec() - t0) / 20000.0
	ok(moves < 150.0 and moves < plain * 3.0 + 20.0, "a step of the fighter with 12 creatures round it: %.1f millionths of a second standing, %.1f in the new moves (a frame has 16,667)" % [plain, moves])
	f.klass = "blade"
	f._go("draw")
	f.path.clear()
	f.path.append(f.pos)
	var net := f.to_net()
	ok(net.pts.size() == f.path.size(), "the line goes to the others as it is, not copied point by point")
