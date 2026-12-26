extends SceneTree
## The flash of 5.8 (step A of the combat design): what opens it, what a click in the window does, when you can be hurt,
## chains through a pack, bosses, the Gunner's and the Explosives expert's own flash, the mark for the view, and what the host refuses.
## XDG_DATA_HOME=/tmp/flash-test godot --headless --path . -s test/flash.gd

const DT := 1.0 / 60.0
const KITS := {"blade": ["edge", "guard"], "gun": ["sight", "spring"], "blast": ["fuse", "satchel"], "": [], "engineer": ["coil", "battery"], "medic": ["gauze", "salts"], "mage": ["prism", "rime"]}

class FakeWorld:
	extends RefCounted
	var rocks := {}
	func blocked(x: int, y: int) -> bool:
		return rocks.has(Vector2i(x, y))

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


## A host with one fighter of that class in it. rocks: cells that are solid for the host and for the fighter
func game(klass := "", gear := {}, rocks := [], mode := "together") -> Dictionary:
	var sim := FakeSim.new()
	sim.state.mode = mode
	for c: Vector2i in rocks:
		sim.world.rocks[c] = true
	sim.foes = Foes.new(sim)
	var c := {"weapon": "sabre", "armor": "suit", "ceo": "", "gun": "pistol", "stock": {"ammo": 200}, "skills": {}, "hone": {}, "kit": KITS[klass].duplicate()}
	c.merge(gear, true)
	var f := Fighter.new(1, c)
	f.pos = Vector2(50, 50)
	sim.state.companies[1] = c
	sim.state.fighters[1] = f.to_net()
	return {"sim": sim, "f": f, "c": c, "ev": [], "fx": [], "t": 0.0, "hurt": 0, "pins": {}}


## One frame, in the order the real game has it: the fighter steps, its copy reaches the host, then what it did
func tick(g: Dictionary, input := {}) -> void:
	var sim: FakeSim = g.sim
	var f: Fighter = g.f
	if not input.has("aim"):
		input.aim = f.pos + Vector2(6, 0)
	input.ammo = 200
	input.state = sim.state
	var world: FakeWorld = sim.world
	var happened := f.step(DT, input, sim.state.foes, func(p: Vector2) -> bool: return world.blocked(int(floorf(p.x / Defs.CELL)), int(floorf(p.y / Defs.CELL))), sim.state.zones, sim.state.shots)
	sim.state.fighters[1] = f.to_net()
	for e: Dictionary in happened:
		if e.kind == "fx":
			g.fx.append(e.what)
		else:
			g.ev.append(e)
			g.hurt += 1 if e.kind == "hurt" else 0
			sim.foes.from_fighter(1, e)
	g.t += DT
	if roundi(g.t * 60) % 2 == 0:
		hstep(g, 1.0 / 30.0)


## The host's step. The test's creatures stay where they were put
func hstep(g: Dictionary, dt: float) -> void:
	g.sim.foes.step(dt)
	for id: int in g.pins:
		if g.sim.state.foes.has(id):
			g.sim.state.foes[id].x = g.pins[id].x
			g.sim.state.foes[id].y = g.pins[id].y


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
func still(g: Dictionary, kind: String, at: Vector2, hp := 9999.0, more := {}) -> int:
	var id: int = g.sim.foes.spawn(kind, at, 0)
	var f: Dictionary = g.sim.state.foes[id]
	f.act = "idle"
	f.dir = PI
	f.hp = hp
	f.max = hp
	f.merge(more, true)
	g.sim.foes._mind(id, f).gap = 999.0
	g.pins[id] = at
	return id


func said(g: Dictionary, kind: String, what := "") -> Array:
	return g.sim.seen.filter(func(e: Dictionary) -> bool: return e.kind == kind and (what == "" or e.get("what", "") == what))


func sent(g: Dictionary, what: String) -> Array:
	return g.ev.filter(func(e: Dictionary) -> bool: return e.kind == "move" and e.get("what", "") == what)


func lost(g: Dictionary, fid: int, of := 9999.0) -> float:
	return of - float(g.sim.state.foes[fid].hp)


func at(g: Dictionary, fid: int) -> Vector2:
	return Vector2(g.sim.state.foes[fid].x, g.sim.state.foes[fid].y)


## The creature bites now: its blow lands 0.45 s later
func bite(g: Dictionary, fid: int) -> void:
	var f: Dictionary = g.sim.state.foes[fid]
	var h: Foes = g.sim.foes
	h._seq += 1
	f.dir = (g.f.pos - Vector2(f.x, f.y)).angle()
	f.atk = Attacks.make("bite", Vector2(f.x, f.y), f.dir, h._seq)
	f.atk.erase("lunge")
	f.atk.r = maxf(f.atk.r, Attacks.radius_of(f) + 2.6)      # a big one bites as far as it is wide
	f.act = "attack"
	f.act_t = 0.0


## Bites and guards so late that it is a perfect parry (early: only a parry)
func parry(g: Dictionary, fid: int, perfect := true) -> void:
	bite(g, fid)
	run(g, 0.41 if perfect else 0.33, {"aim": at(g, fid)})
	tick(g, {"guard": true, "guard_hit": true, "aim": at(g, fid)})
	for k in 8:
		tick(g, {"guard": true, "aim": at(g, fid)})


## Bites and rolls through it
func roll(g: Dictionary, fid: int, way := Vector2.UP) -> void:
	bite(g, fid)
	run(g, 0.36, {"aim": at(g, fid)})
	tick(g, {"roll_hit": true, "move": way})
	for k in 10:
		tick(g, {"move": way})


## One click, and the time after it with the button up
func click(g: Dictionary, aim: Vector2, seconds := 0.5) -> void:
	tick(g, {"attack": true, "attack_hit": true, "aim": aim})
	run(g, seconds - DT, {"aim": aim})


func _init() -> void:
	_main()


## test/new_classes.gd plays its own checks on this rig
func _main() -> void:
	opens()
	strike()
	safe_and_ways()
	chains()
	bosses()
	gunner()
	blaster()
	shown()
	host()
	real()
	print("flash: ", "all fine" if bad == 0 else "%d wrong" % bad)
	quit(bad)


# ---------------------------------------------------------------- 1: what opens it

func opens() -> void:
	var g := game("blade")
	var x := still(g, "crawler", Vector2(51.6, 50))
	ok(g.f.flash_left == 0.0 and Foes.Moves.flash_left(g.sim.foes, 1) == 0.0, "nothing is open at the start")
	parry(g, x, false)
	ok(g.ev.any(func(e: Dictionary) -> bool: return e.kind == "parry" and not e.perfect) and g.f.flash_left == 0.0, "a parry that is not perfect opens nothing")
	run(g, 1.2)
	parry(g, x)
	ok(g.ev.any(func(e: Dictionary) -> bool: return e.kind == "parry" and e.perfect), "(the test's perfect parry is one)")
	ok(g.f.flash_left > 0.9 and g.f.flash_by == "parry" and "flash_open" in g.fx, "a perfect parry opens the flash: %.2f s left" % g.f.flash_left)
	ok(Foes.Moves.flash_left(g.sim.foes, 1) > 0.9, "and the host has it open too")
	var left: float = g.f.flash_left
	run(g, left - 0.05)
	ok(g.f.flash_left > 0.0, "it is still open just before %.1f s" % Fighter.FLASH_WINDOW)
	run(g, 0.1)
	ok(g.f.flash_left == 0.0, "and shut after it")
	run(g, Foes.Moves.FLASH_TRUST + 0.1)
	ok(Foes.Moves.flash_left(g.sim.foes, 1) == 0.0, "the host's shuts a moment later")
	# a roll through a blow
	g = game("blade")
	x = still(g, "crawler", Vector2(51.6, 50))
	run(g, 0.7, {"roll_hit": true, "move": Vector2.UP})
	ok(g.f.flash_left == 0.0 and sent(g, "slip").is_empty(), "a roll with no blow in it opens nothing")
	g.f.pos = Vector2(50, 50)
	run(g, 0.3)
	roll(g, x)
	ok(g.hurt == 0 and sent(g, "slip").size() == 1, "a roll through a bite: not hurt, and the host is told once")
	ok(g.f.flash_left > 0.8 and g.f.flash_by == "roll", "it opens the flash")
	ok(Foes.Moves.flash_left(g.sim.foes, 1) > 0.8, "and the host believes it, because it saw the roll and the bite")
	# a kill
	g = game("blade")
	x = still(g, "crawler", Vector2(51.6, 50), 5.0)
	var far := still(g, "crawler", Vector2(70, 70))
	click(g, at(g, x), 0.3)
	ok(g.sim.state.foes[x].act == "dead" and int(g.sim.state.foes[x].get("slain", 0)) == 1, "a kill is marked as ours by the host")
	ok(g.f.flash_left > 0.8 and g.f.flash_by == "kill", "and opens the flash")
	# one flash each, never stored
	g = game("blade")
	x = still(g, "crawler", Vector2(51.6, 50))
	var weak := still(g, "crawler", Vector2(50, 51.6), 5.0)
	var third := still(g, "crawler", Vector2(57, 50))
	parry(g, x)
	g.sim.foes.damage(weak, 50.0, 1, 0.0, "melee")
	tick(g)
	ok(g.f.flash_left > 1.1 and g.f.flash_by == "parry", "a kill inside an open window starts its time again and keeps what the parry opened")
	click(g, at(g, third), 0.25)
	ok(said(g, "move", "flash").size() == 1 and g.f.flash_left == 0.0 and Foes.Moves.flash_left(g.sim.foes, 1) == 0.0, "two reasons, one flash: it is used up")
	run(g, 0.5)
	click(g, at(g, third), 0.3)
	ok(said(g, "move", "flash").size() == 1, "and the next click is a plain swing")
	# versus
	g = game("blade", {}, [], "versus")
	x = still(g, "crawler", Vector2(51.6, 50))
	parry(g, x)
	g.sim.foes.damage(x, 99999.0, 1, 0.0, "melee")
	tick(g)
	ok(g.f.flash_left == 0.0 and Foes.Moves.flash_left(g.sim.foes, 1) == 0.0 and not g.sim.state.foes[x].has("slain"), "versus has no flash: a perfect parry and a kill open nothing")
	var old := Fighter.new(1, {})
	ok(not old.flash_can(), "a fighter that was never given a state has none either")


# ---------------------------------------------------------------- 2: the click

func strike() -> void:
	# what a basic blow is worth, to measure against
	var g := game("blade")
	var x := still(g, "crawler", Vector2(51.6, 50))
	click(g, at(g, x), 0.4)
	var basic := lost(g, x)
	ok(basic > 0.0, "(a basic blow with the sabre takes %.1f)" % basic)
	# a kill, then a click on one 8 m away
	g = game("blade")
	var weak := still(g, "crawler", Vector2(51.6, 50), 5.0)
	var far := still(g, "crawler", Vector2(58, 50))
	click(g, at(g, weak), 0.3)
	ok(g.f.flash_left > 0.0, "(a kill opened it)")
	var from: Vector2 = g.f.pos
	var gone := from.distance_to(at(g, far))
	click(g, at(g, far), 0.05)
	ok(g.f.act == "flash" and sent(g, "flash").size() == 1, "a click on an enemy %.1f m away: the flash" % gone)
	run(g, 0.4)
	var d: float = g.f.pos.distance_to(at(g, far))
	ok(d < 1.6 and g.f.pos.x > at(g, far).x, "you land beside it, just past it (%.2f m from its middle)" % d)
	ok(absf(lost(g, far) / basic - Fighter.FLASH_KILL) < 0.02, "one strike after a kill, %.2f times a basic blow" % (lost(g, far) / basic))
	var hits := said(g, "foe_hit").filter(func(e: Dictionary) -> bool: return e.fid == far)
	ok(hits.size() == 1 and hits[0].get("flash", false) and hits[0].how == "melee", "it is one hit, a blade's, and says it was a flash")
	ok(g.f.built > 0.3 and g.f.chain >= 2, "it builds power and the chain like a blow")
	# out of reach: a plain swing
	g = game("blade")
	weak = still(g, "crawler", Vector2(51.6, 50), 5.0)
	far = still(g, "crawler", Vector2(63, 50))
	click(g, at(g, weak), 0.3)
	click(g, at(g, far), 0.1)
	ok(g.f.flash_left > 0.0 and g.f.act.begins_with("swing") and sent(g, "flash").is_empty(), "nobody within %d m: a normal swing, and the window stays" % int(Fighter.FLASH_REACH))
	# not near the aim: a plain swing
	g = game("blade")
	weak = still(g, "crawler", Vector2(51.6, 50), 5.0)
	far = still(g, "crawler", Vector2(50, 57))
	click(g, at(g, weak), 0.3)
	click(g, Vector2(57, 50), 0.1)
	ok(g.f.act.begins_with("swing") and sent(g, "flash").is_empty(), "an enemy off to the side of the aim is not flashed to")
	# aiming past it or short of it still means it
	g = game("blade")
	weak = still(g, "crawler", Vector2(51.6, 50), 5.0)
	far = still(g, "crawler", Vector2(50, 57))
	click(g, at(g, weak), 0.3)
	click(g, Vector2(50.4, 54), 0.1)
	ok(sent(g, "flash").size() == 1 and int(sent(g, "flash")[0].fid) == far, "the mouse on the way to it counts as aiming at it")
	# a parry with nobody else: the one you parried is flashed past, worth a Counter
	g = game("blade")
	var x2 := still(g, "crawler", Vector2(51.6, 50))
	parry(g, x2)
	var side: Vector2 = g.f.pos
	click(g, at(g, x2), 0.4)
	ok(sent(g, "flash").size() == 1 and g.f.pos.x > at(g, x2).x and side.x < at(g, x2).x, "after a perfect parry the click takes you past the one you parried")
	# a parry leaves it open to a hard blow, so compare with what a Counter would do to it: both get the same help
	var took := lost(g, x2)
	var g2 := game("blade", {}, [], "versus")
	var y := still(g2, "crawler", Vector2(51.6, 50))
	parry(g2, y)
	click(g2, at(g2, y), 0.4)
	ok(g2.f.flash_left == 0.0 and lost(g2, y) > 0.0 and absf(took / lost(g2, y) - 1.0) < 0.05, "that strike is worth the Counter it replaces (%.1f against %.1f)" % [took, lost(g2, y)])
	# a parry that was not perfect: the Counter, as before
	g = game("blade")
	x2 = still(g, "crawler", Vector2(51.6, 50))
	parry(g, x2, false)
	click(g, at(g, x2), 0.05)
	ok(g.f.act == "counter", "a parry that was not perfect still gives the Counter")
	# no stamina is needed, none is taken
	g = game("blade")
	weak = still(g, "crawler", Vector2(51.6, 50), 5.0)
	far = still(g, "crawler", Vector2(58, 50))
	click(g, at(g, weak), 0.3)
	g.f.stamina = 3.0
	click(g, at(g, far), 0.05)
	ok(g.f.act == "flash" and g.f.stamina >= 3.0, "the flash costs no stamina")


# ---------------------------------------------------------------- 3: untouchable only on the way, and where it cannot go

func safe_and_ways() -> void:
	var g := game("blade")
	var weak := still(g, "crawler", Vector2(51.6, 50), 5.0)
	var far := still(g, "crawler", Vector2(58, 50))
	click(g, at(g, weak), 0.3)
	run(g, 0.2)
	ok(g.f.iframes == 0.0, "(nothing protects you before it)")
	tick(g, {"attack": true, "attack_hit": true, "aim": at(g, far)})
	var safe := 0.0
	var moved := 0.0
	var was: Vector2 = g.f.pos
	while g.f.iframes > 0.0 and safe < 1.0:
		safe += DT
		tick(g, {"aim": at(g, far)})
		moved += g.f.pos.distance_to(was)
		was = g.f.pos
	ok(absf(safe - Fighter.FLASH_TIME) < 0.04, "untouchable for %.2f s" % safe)
	ok(g.f.pos.distance_to(Vector2(g.f._flash_to)) < 0.05 and moved > 6.0, "which is the time on the way: you have arrived when it ends (%.1f m)" % moved)
	ok(g.f.act == "flash" and g.f.iframes == 0.0, "the strike and the breath after it are not protected")
	# it can be hurt right after landing
	bite(g, far)
	g.sim.state.foes[far].act_t = 0.44
	run(g, 0.2, {"aim": at(g, far)})
	ok(g.hurt == 1, "a bite that lands as you arrive hurts")
	# a rock in between: cells are 2 m, the rock stands at x 54..56
	g = game("blade", {}, [Vector2i(27, 25)])
	weak = still(g, "crawler", Vector2(51.6, 50), 5.0)
	far = still(g, "crawler", Vector2(58, 50))
	click(g, at(g, weak), 0.3)
	ok(g.f.flash_left > 0.0 and g.f.flash_fid == 0, "a rock between you and it: nobody is marked")
	click(g, at(g, far), 0.1)
	ok(sent(g, "flash").is_empty() and g.f.act.begins_with("swing"), "and the click is a normal swing: no flash through rock, buildings or cliffs")
	# the host says the same to somebody who asks anyway
	g.sim.foes.from_fighter(1, {"kind": "move", "what": "flash", "fid": far, "at": g.f.pos, "to": Vector2(59.2, 50)})
	ok(said(g, "move", "flash").is_empty() and said(g, "move", "refuse").size() == 1, "the host refuses that way too")
	# no room behind it: you land in front
	g = game("blade", {}, [Vector2i(29, 25), Vector2i(30, 25)])
	weak = still(g, "crawler", Vector2(51.6, 50), 5.0)
	far = still(g, "crawler", Vector2(57.3, 50))
	click(g, at(g, weak), 0.3)
	click(g, at(g, far), 0.4)
	ok(said(g, "move", "flash").size() == 1 and g.f.pos.x < at(g, far).x and lost(g, far) > 0.0, "a wall behind it: you land in front of it and strike")
	# one that walks home is left alone, and so is a friend
	g = game("blade")
	weak = still(g, "crawler", Vector2(51.6, 50), 5.0)
	far = still(g, "crawler", Vector2(58, 50))
	var friend := still(g, "crawler", Vector2(50, 58))
	g.sim.state.foes[friend].cid = 1
	click(g, at(g, weak), 0.3)
	tick(g, {"aim": at(g, far)})
	var marked: bool = g.f.flash_fid == far
	g.sim.state.foes[far].back = true
	g.f.step(DT, {"aim": at(g, far), "state": g.sim.state}, g.sim.state.foes, Callable())
	var none: bool = g.f.flash_fid == 0
	tick(g, {"aim": at(g, friend)})
	ok(marked and none and g.f.flash_fid == 0, "no flash to a creature that has let go and walks home, or to a friend")


# ---------------------------------------------------------------- 4: chains

func chains() -> void:
	var g := game("blade")
	var pack := []
	for i in 5:
		pack.append(still(g, "crawler", Vector2(51.6 + 6.0 * i, 50.0 + (3.0 if i % 2 == 1 else 0.0)), 5.0))
	var t0: float = g.t
	click(g, at(g, pack[0]), 0.3)
	for i in range(1, 5):
		var guard := 0
		while g.sim.state.foes[pack[i]].act != "dead" and guard < 90:
			guard += 1
			tick(g, {"attack": true, "attack_hit": guard % 6 == 1, "aim": at(g, pack[i])})
	var dead := pack.filter(func(id: int) -> bool: return g.sim.state.foes[id].act == "dead").size()
	ok(dead == 5 and said(g, "move", "flash").size() == 4, "a pack of five, 6 m apart: one blow and four flashes, each kill opens the next (%d dead, %d flashes)" % [dead, said(g, "move", "flash").size()])
	ok(g.t - t0 < 3.0 and g.hurt == 0, "the whole chain takes %.1f s" % (g.t - t0))
	ok(g.f.pos.distance_to(at(g, pack[4])) < 2.0, "and ends beside the last one, %.0f m from where it began" % g.f.pos.distance_to(Vector2(50, 50)))
	# a flash that does not kill opens nothing
	g = game("blade")
	var weak := still(g, "crawler", Vector2(51.6, 50), 5.0)
	var tough := still(g, "crawler", Vector2(58, 50))
	click(g, at(g, weak), 0.3)
	click(g, at(g, tough), 0.5)
	ok(lost(g, tough) > 0.0 and g.f.flash_left == 0.0 and Foes.Moves.flash_left(g.sim.foes, 1) == 0.0, "a flash that does not kill opens no other")
	# somebody else's kill is not yours
	g = game("blade")
	weak = still(g, "crawler", Vector2(51.6, 50), 60.0)
	click(g, at(g, weak), 0.3)
	g.sim.state.companies[2] = g.c.duplicate(true)
	g.sim.state.fighters[2] = Fighter.new(2, g.sim.state.companies[2]).to_net()
	g.sim.foes.damage(weak, 999.0, 2, 0.0, "melee")
	run(g, 0.1)
	ok(g.sim.state.foes[weak].act == "dead" and int(g.sim.state.foes[weak].slain) == 2 and g.f.flash_left == 0.0, "a kill is the flash of whoever struck last, not of everybody who hit it")
	ok(Foes.Moves.flash_left(g.sim.foes, 2) > 0.0, "the team mate has it")
	# Thousand Cuts opens none
	g = game("blade")
	weak = still(g, "crawler", Vector2(52, 50), 5.0)
	g.sim.foes.from_fighter(1, {"kind": "move", "what": "cuts"})
	g.sim.foes.from_fighter(1, {"kind": "move", "what": "cut", "fid": weak})
	tick(g)
	ok(g.sim.state.foes[weak].act == "dead" and not g.sim.state.foes[weak].has("slain") and Foes.Moves.flash_left(g.sim.foes, 1) == 0.0 and g.f.flash_left == 0.0, "a kill inside Thousand Cuts opens no flash")


# ---------------------------------------------------------------- 4b: bosses

func bosses() -> void:
	var g := game("blade")
	var weak := still(g, "crawler", Vector2(51.6, 50), 5.0, {"summoned": true})      # one of his own: others keep out of his arena
	var boss := still(g, "warden", Vector2(58, 50))
	g.sim.state.boss = boss
	click(g, at(g, weak), 0.3)
	ok(g.f.flash_left > 0.0 and g.f.flash_fid == 0, "a kill beside a boss: the boss is not marked")
	click(g, at(g, boss), 0.1)
	ok(sent(g, "flash").is_empty(), "and a click at him is a normal swing")
	g.sim.foes.from_fighter(1, {"kind": "move", "what": "flash", "fid": boss, "at": g.f.pos, "to": Vector2(55.5, 50)})
	ok(said(g, "move", "flash").is_empty() and said(g, "move", "refuse").size() == 1, "the host refuses a flash to a boss that a kill opened")
	# a roll through his blow does open it on him
	g = game("blade")
	boss = still(g, "warden", Vector2(53.5, 50))
	g.sim.state.boss = boss
	roll(g, boss)
	ok(g.hurt == 0 and g.f.flash_by == "roll" and g.f.flash_left > 0.0, "(rolled through the Warden's blow)")
	var before: float = g.sim.state.foes[boss].hp
	run(g, 0.5, {"attack": true, "attack_hit": true, "aim": at(g, boss)})
	ok(said(g, "move", "flash").size() == 1 and g.sim.state.foes[boss].hp < before, "a roll through a boss's blow opens the flash on him, and it bites")
	# and so does a perfect parry
	g = game("blade")
	boss = still(g, "warden", Vector2(53.0, 50))
	g.sim.state.boss = boss
	parry(g, boss)
	before = g.sim.state.foes[boss].hp
	run(g, 0.5, {"attack": true, "attack_hit": true, "aim": at(g, boss)})
	ok(said(g, "move", "flash").size() == 1 and g.sim.state.foes[boss].hp < before, "and so does a perfect parry")
	ok(g.f.flash_left == 0.0, "hurting a boss opens no other")
	# asleep: left alone
	g = game("blade")
	boss = still(g, "warden", Vector2(58, 50), 9999.0, {"act": "sleep"})
	g.f.flash_by = "parry"
	g.f.flash_left = 1.0
	tick(g, {"aim": at(g, boss)})
	ok(g.f.flash_fid == 0, "nobody flashes to a sleeping Warden")


# ---------------------------------------------------------------- 5: the Gunner and the Explosives expert

func gunner() -> void:
	var g := game("gun", {"weapon": "sabre"})
	g.f.hand = "gun"
	var x := still(g, "crawler", Vector2(51.6, 50))
	roll(g, x, Vector2.LEFT)
	ok(g.f.flash_left > 0.0 and g.f.klass == "gun", "(a Gunner rolled through a bite)")
	var from: Vector2 = g.f.pos
	var mag: int = g.f.mag
	run(g, 0.5, {"attack": true, "attack_hit": true, "aim": at(g, x)})
	var e: Array = said(g, "move", "flash")
	ok(e.size() == 1 and e[0].gun, "a Gunner's click in the window is the flash with the gun")
	ok(g.f.pos.distance_to(at(g, x)) > from.distance_to(at(g, x)) + Fighter.FLASH_BACK_LEAST - 0.1 and g.f.pos.distance_to(at(g, x)) <= Fighter.FLASH_BACK_FAR + 0.1,
		"it takes you away from the enemy: from %.1f to %.1f m" % [from.distance_to(at(g, x)), g.f.pos.distance_to(at(g, x))])
	var shots := said(g, "shot").filter(func(s: Dictionary) -> bool: return s.get("flash", false))
	ok(shots.size() == 1 and g.f.mag == mag, "and fires once, without taking a bullet from the magazine")
	run(g, 0.5)
	var hit := said(g, "foe_hit").filter(func(h: Dictionary) -> bool: return h.fid == x and h.how == "gun")
	ok(hit.size() == 1 and absf(float(hit[0].n) / (Gear.GUNS.pistol.dmg * (1.0 + Gear.kit_stat(KITS.gun, "gun"))) - Fighter.FLASH_DMG) < 0.03, "the shot lands, %.2f times a bullet" % (float(hit[0].n) / (Gear.GUNS.pistol.dmg * (1.0 + Gear.kit_stat(KITS.gun, "gun")))) if hit.size() == 1 else "the shot lands (%d hits)" % hit.size())
	# with the blade in the hand a Gunner flashes like anybody
	g = game("gun", {"weapon": "sabre"})
	g.f.hand = "blade"
	x = still(g, "crawler", Vector2(51.6, 50), 5.0)
	var far := still(g, "crawler", Vector2(58, 50))
	click(g, at(g, x), 0.3)
	click(g, at(g, far), 0.4)
	ok(said(g, "move", "flash").size() == 1 and not said(g, "move", "flash")[0].gun and lost(g, far) > 0.0, "with the blade in the hand a Gunner flashes to the enemy and strikes")
	# a wall behind: a plain shot
	g = game("gun", {}, [Vector2i(24, 24), Vector2i(24, 25), Vector2i(24, 26), Vector2i(23, 24), Vector2i(23, 25), Vector2i(23, 26)])
	g.f.hand = "gun"
	x = still(g, "crawler", Vector2(51.6, 50))
	g.f.flash_by = "roll"
	g.f.flash_left = 1.0
	Foes.Moves.flash_open(g.sim.foes, 1, "roll")
	mag = g.f.mag
	run(g, 0.3, {"attack": true, "attack_hit": true, "aim": at(g, x)})
	ok(said(g, "move", "flash").is_empty() and g.f.mag == mag - 1, "no room behind a Gunner: a plain shot")
	# a Swordsman holding a gun has no gun flash
	g = game("blade")
	g.f.hand = "gun"
	x = still(g, "crawler", Vector2(51.6, 50))
	g.f.flash_by = "roll"
	g.f.flash_left = 1.0
	Foes.Moves.flash_open(g.sim.foes, 1, "roll")
	run(g, 0.3, {"attack": true, "attack_hit": true, "aim": at(g, x)})
	ok(said(g, "move", "flash").is_empty() and said(g, "shot").size() == 1, "the flash with the gun is the Gunner's: anybody else just shoots")


func blaster() -> void:
	var g := game("blast", {"weapon": "pipe"})
	var weak := still(g, "crawler", Vector2(51.6, 50), 5.0)
	var far := still(g, "crawler", Vector2(58, 50))
	click(g, at(g, weak), 0.3)
	var from: Vector2 = g.f.pos
	var before: int = g.sim.state.zones.size()
	click(g, at(g, far), 0.1)
	var zones: Array = g.sim.state.zones.filter(func(z: Dictionary) -> bool: return z.kind == "charge" and z.cid == 1)
	ok(said(g, "move", "flash").size() == 1 and said(g, "move", "flash")[0].get("charge", false), "an Explosives expert flashes to the enemy")
	ok(g.sim.state.zones.size() == before + 1 and zones.size() >= 1 and Vector2(zones[-1].x, zones[-1].y).distance_to(from) < 0.3, "and leaves a charge where they stood")
	run(g, 1.3)
	ok(said(g, "boom").size() >= 1 or g.sim.state.zones.filter(func(z: Dictionary) -> bool: return z.kind == "charge").is_empty(), "which goes off a second later")
	ok(lost(g, far) > 0.0, "the strike lands as well")
	g = game("blade")
	weak = still(g, "crawler", Vector2(51.6, 50), 5.0)
	far = still(g, "crawler", Vector2(58, 50))
	click(g, at(g, weak), 0.3)
	click(g, at(g, far), 0.1)
	ok(g.sim.state.zones.is_empty(), "a Swordsman leaves none")


# ---------------------------------------------------------------- 6: what the view is told

func shown() -> void:
	var g := game("blade")
	var weak := still(g, "crawler", Vector2(51.6, 50), 5.0)
	var a := still(g, "crawler", Vector2(58, 50))
	var b := still(g, "crawler", Vector2(50, 57))
	tick(g, {"aim": at(g, a)})
	ok(g.f.flash_fid == 0 and g.f.to_net().flash == 0.0, "with no window nobody is marked")
	click(g, at(g, weak), 0.3)
	tick(g, {"aim": at(g, a)})
	ok(g.f.flash_fid == a and int(g.f.to_net().flash_fid) == a and float(g.f.to_net().flash) > 0.0, "while it is open the enemy you would flash to is marked, and the net copy says so")
	tick(g, {"aim": at(g, b)})
	ok(g.f.flash_fid == b, "the mark follows the mouse to another one")
	tick(g, {"aim": Vector2(40, 40)})
	ok(g.f.flash_fid == 0, "and goes when you aim at nobody")
	run(g, 1.3, {"aim": at(g, a)})
	ok(g.f.flash_fid == 0, "it goes when the window shuts")
	ok(var_to_bytes(g.f.to_net()).size() < 1400, "the net copy stays small: %d bytes" % var_to_bytes(g.f.to_net()).size())
	ok(load("res://view/hero.gd").move("flash", 0.05, 0.0, 0.0, 0.0)[0] != "idle", "the hero has a pose for it")


# ---------------------------------------------------------------- 7: the host checks

func host() -> void:
	var g := game("blade")
	var x := still(g, "crawler", Vector2(58, 52))
	var h: Foes = g.sim.foes
	for pid: int in [2, 3, 4]:
		g.sim.state.companies[pid] = g.c.duplicate(true)
		g.sim.state.companies[pid].kit = KITS[["", "", "blade", "gun", "blast"][pid]].duplicate()
		g.sim.state.fighters[pid] = Fighter.new(pid, g.sim.state.companies[pid]).to_net()
		g.sim.state.fighters[pid].x = 52.0
		g.sim.state.fighters[pid].y = 52.0
	var ask := {"kind": "move", "what": "flash", "fid": x, "at": Vector2(52, 52), "to": Vector2(59.2, 52)}
	h.from_fighter(2, ask)
	hstep(g, 0.3)
	ok(said(g, "move", "flash").is_empty() and lost(g, x) == 0.0, "a guest who asks for a flash with no window gets none")
	ok(said(g, "move", "refuse").size() == 1 and said(g, "move", "refuse")[0].pid == 2 and said(g, "move", "refuse")[0].of == "flash", "and is told so")
	# a made-up roll: the host saw no roll and no blow
	h.from_fighter(2, {"kind": "move", "what": "slip", "fid": x, "seq": 1})
	ok(Foes.Moves.flash_left(h, 2) == 0.0, "a guest who says they rolled through a blow that never came opens nothing")
	bite(g, x)
	h.from_fighter(2, {"kind": "move", "what": "slip", "fid": x, "seq": g.sim.state.foes[x].atk.seq})
	ok(Foes.Moves.flash_left(h, 2) == 0.0, "nor does one who never rolled")
	g.sim.state.foes[x].act = "idle"
	g.sim.state.foes[x].atk = {}
	# a made-up parry
	h.from_fighter(2, {"kind": "parry", "fid": x, "perfect": true})
	ok(Foes.Moves.flash_left(h, 2) == 0.0, "nor a perfect parry of a creature that is not attacking")
	# a real window: the kill is theirs
	var weak := still(g, "crawler", Vector2(53, 52), 5.0)
	h.damage(weak, 50.0, 2, 0.0, "melee")
	ok(Foes.Moves.flash_left(h, 2) > 1.0 and Foes.Moves.flash_left(h, 3) == 0.0, "a guest's kill opens their flash and nobody else's")
	h.from_fighter(3, ask)
	ok(said(g, "move", "flash").is_empty(), "another guest cannot use it")
	# too far
	var away := still(g, "crawler", Vector2(66, 52))
	h.from_fighter(2, {"kind": "move", "what": "flash", "fid": away, "at": Vector2(52, 52), "to": Vector2(67.2, 52)})
	ok(said(g, "move", "flash").is_empty() and Foes.Moves.flash_left(h, 2) > 0.0, "an enemy 14 m away is refused, and the window is kept for a real one")
	# lying about where they stand
	h.from_fighter(2, {"kind": "move", "what": "flash", "fid": away, "at": Vector2(60, 52), "to": Vector2(67.2, 52)})
	ok(said(g, "move", "flash").is_empty(), "saying you stand somewhere else does not bring it into reach")
	# landing far from the enemy
	h.from_fighter(2, {"kind": "move", "what": "flash", "fid": x, "at": Vector2(52, 52), "to": Vector2(52, 60)})
	ok(said(g, "move", "flash").is_empty(), "a landing that is not beside the enemy is refused")
	# junk
	h.from_fighter(2, {"kind": "move", "what": "flash", "fid": "x", "at": Vector2(52, 52), "to": Vector2(NAN, 52)})
	h.from_fighter(2, {"kind": "move", "what": "flash", "fid": x, "to": 7})
	h.from_fighter(2, {"kind": "move", "what": "flash"})
	ok(said(g, "move", "flash").is_empty(), "junk is refused")
	# the gun's flash is the Gunner's
	h.from_fighter(2, {"kind": "move", "what": "flash", "fid": x, "at": Vector2(52, 52), "to": Vector2(48, 52), "gun": true})
	ok(said(g, "move", "flash").is_empty(), "a Swordsman cannot ask for the Gunner's flash")
	# the real one
	h.from_fighter(2, ask)
	hstep(g, 0.1)
	hstep(g, 0.1)
	var e: Array = said(g, "move", "flash")
	ok(e.size() == 1 and e[0].pid == 2 and e[0].at == Vector2(52, 52) and e[0].to == Vector2(59.2, 52) and int(e[0].fid) == x and e[0].by == "kill", "a real one goes through: everybody is told who, from where, to where and at whom")
	ok(lost(g, x) > 0.0 and said(g, "foe_hit").filter(func(s: Dictionary) -> bool: return s.fid == x)[0].pid == 2, "and the host deals the strike in their name")
	h.from_fighter(2, ask)
	hstep(g, 0.3)
	ok(said(g, "move", "flash").size() == 1, "the same window does not give a second flash")
	# a rock in the way, as the host knows it
	var g2 := game("blade", {}, [Vector2i(27, 26)])
	var h2: Foes = g2.sim.foes
	x = still(g2, "crawler", Vector2(58, 52))
	g2.sim.state.companies[2] = g2.c.duplicate(true)
	g2.sim.state.fighters[2] = Fighter.new(2, g2.sim.state.companies[2]).to_net()
	g2.sim.state.fighters[2].x = 52.0
	g2.sim.state.fighters[2].y = 52.0
	Foes.Moves.flash_open(h2, 2, "roll")
	h2.from_fighter(2, ask.merged({"fid": x}))
	ok(said(g2, "move", "flash").is_empty() and said(g2, "move", "refuse").size() == 1, "a guest's flash through a rock is refused by the host")
	ok(Foes.Moves.walkable(h2, Vector2(52, 50), Vector2(59, 50), 1) and not Foes.Moves.walkable(h2, Vector2(52, 52), Vector2(59, 52), 1), "the host's walk check: open ground yes, through the rock no")
	# the Gunner and the Explosives expert as guests
	Foes.Moves.flash_open(h, 3, "roll")
	h.from_fighter(3, {"kind": "move", "what": "flash", "fid": x, "at": Vector2(52, 52), "to": Vector2(47.5, 52), "gun": true})
	hstep(g, 0.1)
	hstep(g, 0.1)
	ok(said(g, "move", "flash").size() == 2 and said(g, "move", "flash")[1].gun and said(g, "shot").filter(func(s: Dictionary) -> bool: return s.pid == 3 and s.get("flash", false)).size() == 1, "a guest Gunner's flash fires their shot from where they land")
	Foes.Moves.flash_open(h, 3, "roll")
	h.from_fighter(3, {"kind": "move", "what": "flash", "fid": x, "at": Vector2(52, 52), "to": Vector2(57, 52), "gun": true})
	ok(said(g, "move", "flash").size() == 2, "a Gunner's flash towards the enemy is refused")
	Foes.Moves.flash_open(h, 4, "roll")
	h.from_fighter(4, ask)
	ok(said(g, "move", "flash").size() == 3 and g.sim.state.zones.any(func(z: Dictionary) -> bool: return z.kind == "charge" and z.cid == 4 and Vector2(z.x, z.y) == Vector2(52, 52)), "a guest Explosives expert's charge lies in the state for everybody")
	# down: nothing
	g.sim.state.fighters[2].down = true
	ok(not Foes.Moves.flash_open(h, 2, "kill"), "somebody who is down gets no flash")


# ---------------------------------------------------------------- the real rules and the real land

## A shared company on the real map: the kill, the flash and the strike go through Sim, and a cliff of the Iron Hills stops it
func real() -> void:
	var sim := Sim.new(7)
	sim.set_mode("together")
	var cid := sim.add_company("Acme", false, "engineer")
	var pid := sim.add_player(cid, "Ann", "engineer")
	sim.need_foes()
	for i in 3:
		sim.step(1.0 / 30.0)
	sim.hid.get_or_add("hunt", {})[cid] = {"fids": [], "next": 1e9, "called": -99.0}
	var h: Foes = sim.foes
	# open ground in the hills with a cliff or a rock 1 to 3 cells thick in it
	var land := World.open_land()
	var spot := Vector2i(-1, -1)
	var run_n := 0
	for y in range(land.position.y + 2, land.end.y - 2):
		for x in range(land.position.x + 150, land.end.x - 8):
			if spot.x < 0 and not sim.world.blocked(x, y) and not sim.world.blocked(x - 1, y) and sim.world.blocked(x + 1, y):
				for n in [1, 2, 3]:
					if not sim.world.blocked(x + 1 + n, y) and not sim.world.blocked(x + 2 + n, y):
						var free := true
						for k in range(1, n + 1):
							free = free and sim.world.blocked(x + k, y)
						if free:
							spot = Vector2i(x, y)
							run_n = n
							break
	ok(spot.x >= 0, "(the real land has a rock or cliff with open ground on both sides: cell %s, %d thick)" % [spot, run_n])
	if spot.x < 0:
		return
	var me := (Vector2(spot) + Vector2(0.5, 0.5)) * Defs.CELL
	var over := (Vector2(spot.x + run_n + 1, spot.y) + Vector2(0.5, 0.5)) * Defs.CELL
	var f := Fighter.new(pid, Sim.look(sim.state, pid))
	f.pos = me
	sim.state.fighters[pid] = f.to_net()
	var beyond := h.spawn("crawler", over, 0)
	var seen := []
	var blocked := func(p: Vector2) -> bool: return h.blocked(p, cid)
	var step := func(input: Dictionary) -> void:
		input.state = sim.state
		var did := f.step(DT, input, sim.state.foes, blocked, sim.state.zones, sim.state.shots)
		sim.state.fighters[pid] = f.to_net()
		for e: Dictionary in did:
			if e.kind != "fx":
				sim.fighter_event(pid, e)
		sim.step(DT)
		sim.state.foes[beyond].x = over.x      # it stays behind its rock
		sim.state.foes[beyond].y = over.y
		seen.append_array(sim.drain_events())
	var weak := h.spawn("crawler", me + Vector2(-1.6, 0), 0)
	sim.state.foes[weak].hp = 1.0
	h.damage(weak, 50.0, pid, 0.0, "melee")
	step.call({"aim": over})
	ok(int(sim.state.foes[weak].get("slain", 0)) == pid and f.flash_left > 0.0, "in the real game a kill opens the flash")
	ok(f.flash_fid == 0, "a creature %.0f m away behind a cliff of the hills is not marked" % me.distance_to(over))
	step.call({"aim": over, "attack": true, "attack_hit": true})
	ok(f.act != "flash", "and a click does not flash through the cliff")
	sim.fighter_event(pid, {"kind": "move", "what": "flash", "fid": beyond, "at": f.pos, "to": over - Vector2(1.2, 0)})
	seen.append_array(sim.drain_events())
	ok(seen.filter(func(e: Dictionary) -> bool: return e.kind == "move" and e.get("what", "") == "flash").is_empty() and
		seen.filter(func(e: Dictionary) -> bool: return e.kind == "move" and e.get("what", "") == "refuse").size() == 1, "the host refuses it as well, with the real map")
	# the same distance over open ground goes through
	for k in 30:
		step.call({"aim": over})
	var open := h.spawn("crawler", me + Vector2(-6.0, 0), 0)
	sim.state.foes[open].hp = 9999.0
	sim.state.foes[open].max = 9999.0
	var weak2 := h.spawn("crawler", me + Vector2(0, 0.9), 0)
	h.damage(weak2, 500.0, pid, 0.0, "melee")
	var aim := Vector2(sim.state.foes[open].x, sim.state.foes[open].y)
	step.call({"aim": aim})
	var way_open: bool = Foes.Moves.walkable(h, f.pos, aim, cid)
	step.call({"aim": aim, "attack": true, "attack_hit": true})
	for k in 20:
		step.call({"aim": Vector2(sim.state.foes[open].x, sim.state.foes[open].y)})
	var told: Array = seen.filter(func(e: Dictionary) -> bool: return e.kind == "move" and e.get("what", "") == "flash")
	ok(not way_open or (told.size() == 1 and told[0].pid == pid and told[0].cid == cid and sim.state.foes[open].hp < 9999.0), "over open ground it goes through Sim: everybody is told, and the strike lands" if way_open else "(no open ground west of the spot on this seed)")
	ok(way_open, "(there was open ground to try it on)")
	ok(not sim.to_save().is_empty() and JSON.stringify(sim.to_save()).length() > 100, "a game with a flash in it still saves")
