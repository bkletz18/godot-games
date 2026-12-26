extends "res://test/new_classes.gd"
## 6.3: the attacks of every item. First all of them, light and heavy: they hurt, nothing breaks. Then what each one does that no other does.
## XDG_DATA_HOME=/tmp/own-test godot --headless --path . -s test/own.gd            (-- table: only the damage a second of every item)

const NEAR := Vector2(52, 50)
const MID := Vector2(54, 50)
const QUIET := ["cannon", "tube", "sprayer", "drip", "arc", "heart", "scales", "cards", "contract", "writ", "ledger", "dart", "shard", "rivet", "skull", "flushot", "launcher", "magnet"]      # a heavy that needs something first, or sets something up


func _main() -> void:
	if "table" in OS.get_cmdline_user_args():
		table()
	else:
		every()
		lawyer()
		banker()
		liquidator()
		engineers()
		medics()
		mages()
		stones()
		cheats()
		texts()
	print("own: ", "all fine" if bad == 0 else "%d wrong" % bad)
	quit(1 if bad else 0)


## A fighter with this item in the hand
func holds(id: String, more := {}, rocks := []) -> Dictionary:
	var f: String = Gear.made_for(id)
	var gun := Gear.GUNS.has(id)
	var gear := {"klass": f, "kit": [], "weapon": Gear.STARTERS[f].weapon if gun else id, "gun": id if gun else Gear.STARTERS[f].gun}
	gear.merge(more, true)
	var g := game(f, gear, rocks)
	g.f.hand = "gun" if gun else "blade"
	return g


## Its gun is full again, here and at the host, and the arm is rested
func full(g: Dictionary) -> void:
	var f: Fighter = g.f
	f.mag = f.mag_max
	f.reload_left = 0.0
	f._gun_wait = 0.0
	f.stamina = f.max_stamina
	if g.sim.foes.mags.has(1):
		g.sim.foes.mags[1].n = f.mag_max


func light(g: Dictionary, aim: Vector2, seconds := 0.7) -> void:
	full(g)
	tick(g, {"attack": true, "attack_hit": true, "aim": aim, "mouse": aim})
	run(g, seconds, {"aim": aim, "mouse": aim})


func heavy(g: Dictionary, aim: Vector2, seconds := 1.4, down := 0.1) -> void:
	full(g)
	run(g, down, {"heavy": true, "heavy_hit": true, "aim": aim, "mouse": aim})
	run(g, seconds, {"aim": aim, "mouse": aim})


func told_of(g: Dictionary, id: String, what: String) -> Array:
	return g.sim.seen.filter(func(e: Dictionary) -> bool: return e.kind == "own" and e.id == id and e.what == what)


func laid(g: Dictionary, id: String, what: String) -> Array:
	return g.sim.state.zones.filter(func(z: Dictionary) -> bool: return z.kind == "own" and z.id == id and z.what == what)


func marked(g: Dictionary, x: int, id: String) -> float:
	return float(g.sim.state.foes[x].get("own", {}).get(id, 0.0))


func where(g: Dictionary, x: int) -> Vector2:
	return at(g, x)


func items() -> Array:
	return Gear.WEAPONS.merged(Gear.GUNS).keys()


func every() -> void:
	print("-- every item, light and heavy")
	var shown := {}
	for id: String in items():
		var g := holds(id)
		var x := still(g, "brute", NEAR)
		if id == "scales":
			g.sim.foes.mv.own.owe[1] = {x: 20.0}
		run(g, 1.2, {"attack": true, "attack_hit": true, "aim": NEAR})
		run(g, 0.8)
		var one := lost(g, x)
		ok(one > 8.0, "%s: light %.0f" % [id, one])
		heavy(g, NEAR, 3.0 if id != "bar" else 2.0, 0.1)
		var two := lost(g, x) - one
		var began: Array = g.ev.filter(func(e: Dictionary) -> bool: return e.kind == "own" and e.what == "heavy")
		ok((began.size() >= 1 or id == "rail") and (two > 8.0 or id in QUIET), "%s: heavy %.0f" % [id, two])
		if not g.f.act in ["idle", "walk", "hurt"]:
			ok(false, "%s: never free again (%s)" % [id, g.f.act])
		shown[id] = [one, two]


func lawyer() -> void:
	print("-- the Lawyer")
	var g := holds("sabre")
	var x := still(g, "brute", Vector2(53, 50))
	var y := still(g, "brute", Vector2(54, 50.6))
	heavy(g, MID)
	ok(g.f.pos.x > 53.4 and lost(g, x) > 40.0 and lost(g, y) > 40.0, "the sabre's heavy cuts through a row and comes out behind: x %.1f, %.0f and %.0f" % [g.f.pos.x, lost(g, x), lost(g, y)])
	g = holds("sabre")
	x = still(g, "brute", NEAR)
	for i in 400:
		if g.f.act == "swing3":
			break
		tick(g, {"attack": true, "attack_hit": i % 8 == 0, "aim": NEAR})
	var hurt: int = g.hurt
	g.sim.state.foes[x].atk = {}
	var ev := []
	g.f.act_t = 0.05
	var turned: bool = g.f._struck({"id": 991, "dmg": 10.0, "red": false, "by": x, "kind": "bite", "posture": 5.0}, NEAR, x, ev, 991, {}) if g.f.has_method("_struck") else false
	ok(g.f.act == "swing3" and g.hurt == hurt, "it reaches the third swing")
	g = holds("spear")
	x = still(g, "brute", NEAR)
	heavy(g, NEAR, 0.6)
	ok(laid(g, "spear", "flag").size() == 1, "the spear plants a flag")
	var before := lost(g, x)
	g.sim.foes.damage(x, 100.0, 1, 0.0, "melee")
	ok(absf(lost(g, x) - before - 120.0) < 1.0, "near it everybody hits 20%% harder: %.0f" % (lost(g, x) - before))
	run(g, 7.0)
	ok(laid(g, "spear", "flag").is_empty(), "for 6 seconds")
	g = holds("edge")
	x = still(g, "brute", NEAR)
	light(g, NEAR, 0.6)
	ok(laid(g, "edge", "rift").size() == 1, "a cut of the edge leaves a rift")
	before = lost(g, x)
	run(g, 1.2, {"aim": NEAR})
	ok(lost(g, x) > before + 5.0, "that cuts again a second later: %.0f" % (lost(g, x) - before))
	g.pins.clear()
	g.sim.state.foes[x].y = 52.0
	heavy(g, Vector2(56, 50), 1.2)
	ok(absf(where(g, x).y - 50.0) < 1.6, "its heavy tears a line that pulls them in: y %.1f" % where(g, x).y)
	g = holds("glaive")
	x = still(g, "brute", Vector2(55, 50))
	heavy(g, Vector2(58, 50), 2.0)
	ok(told_of(g, "glaive", "turn").size() == 1 and lost(g, x) > Gear.WEAPONS.glaive.dmg * 1.9, "the glaive flies out and back, and cuts twice: %.0f" % lost(g, x))
	g = holds("scales")
	x = still(g, "brute", MID)
	light(g, MID)
	var plain := lost(g, x)
	g.sim.foes.from_fighter(1, {"kind": "hurt", "n": 30.0, "by": x, "at": g.f.pos})
	light(g, MID)
	ok(lost(g, x) - plain > plain + 25.0, "the scales pay back what it did: %.0f, then %.0f" % [plain, lost(g, x) - plain])
	before = lost(g, x)
	heavy(g, MID)
	ok(lost(g, x) > before and told_of(g, "scales", "knees").size() == 1 and marked(g, x, "scales") == 0.0, "and the heavy brings it to its knees")
	g = holds("contract")
	x = still(g, "brute", MID)
	y = still(g, "brute", Vector2(54, 53))
	light(g, MID)
	ok(laid(g, "contract", "tie").size() == 1, "the contract ties two together")
	before = lost(g, y)
	g.sim.foes.damage(x, 100.0, 1, 0.0, "melee")
	ok(absf(lost(g, y) - before - 40.0) < 2.0, "one feels 40%% of what the other gets: %.0f" % (lost(g, y) - before))
	g.pins.clear()
	heavy(g, MID, 0.45)
	ok(where(g, x).distance_to(where(g, y)) < 2.6 and laid(g, "contract", "tie").is_empty(), "the heavy yanks them together: %.1f apart" % where(g, x).distance_to(where(g, y)))
	g = holds("returner")
	x = still(g, "brute", Vector2(55, 50))
	light(g, Vector2(58, 50), 2.5)
	ok(lost(g, x) > Gear.GUNS.returner.dmg * 1.5, "the boomerang hits going out and coming back: %.0f" % lost(g, x))
	heavy(g, Vector2(55, 50), 0.8)
	ok(laid(g, "returner", "circle").size() == 1, "its heavy circles on the spot")
	g = holds("cards")
	x = still(g, "brute", MID)
	y = still(g, "brute", NEAR)
	g.sim.state.foes[y].y = 56.0
	g.pins[y] = Vector2(52, 56)
	light(g, MID)
	light(g, MID)
	var cards := marked(g, x, "cards")
	g.pins[y] = NEAR
	hstep(g, 0.03)
	before = lost(g, x)
	heavy(g, MID)
	ok(cards >= 2.0 and marked(g, x, "cards") == 0.0 and lost(g, x) - before >= cards * 6.0 and lost(g, y) > 5.0, "%d cards stick, then all fly back: %.0f, and cut who stands between: %.0f" % [cards, lost(g, x) - before, lost(g, y)])
	g = holds("writ")
	x = still(g, "brute", Vector2(57, 50))
	light(g, Vector2(57, 50), 0.9)
	ok(marked(g, x, "writ") > 0.0 and g.sim.state.foes[x].get("halt", 0.0) > 0.0, "the writ nails it to the spot")
	g.pins.clear()
	heavy(g, Vector2(57, 50), 1.0)
	ok(where(g, x).x < 54.5, "the heavy rips it back to you: x %.1f" % where(g, x).x)
	g = holds("gavel")
	x = still(g, "brute", MID)
	heavy(g, MID, 1.6)
	ok(told_of(g, "gavel", "knock").size() == 3, "the gavel knocks three times: %.0f" % lost(g, x))


func banker() -> void:
	print("-- the Banker")
	var g := holds("pistol")
	var x := still(g, "brute", MID)
	var each := []
	for i in 4:
		var b := lost(g, x)
		light(g, MID, 0.5)
		each.append(lost(g, x) - b)
	ok(each[3] > each[0] * 1.8, "every fourth pistol shot hits twice as hard: %s" % [each])
	var n: int = g.f.mag
	g.ev.clear()
	heavy(g, MID, 0.9)
	ok(g.f.mag == 0 or g.f.reload_left > 0.0, "its heavy empties it from the hip (%d rounds)" % n)
	g = holds("ticker")
	x = still(g, "brute", MID)
	var pace := []
	for i in 5:
		var shots: int = said(g, "shot").size()
		run(g, 0.4, {"attack": true, "attack_hit": i == 0, "aim": MID})
		pace.append(said(g, "shot").size() - shots)
	ok(pace[3] >= pace[0] * 1.6, "the money counter gets faster: %s shots each 0.4 seconds" % [pace])
	g = holds("ticker")
	x = still(g, "brute", MID)
	heavy(g, MID, 0.5, 2.0)
	ok(g.ev.filter(func(e: Dictionary) -> bool: return e.kind == "own" and e.get("step", "") == "tick").size() > 10 and lost(g, x) > 60.0, "its heavy is a stream while you hold: %.0f" % lost(g, x))
	g = holds("shotgun")
	x = still(g, "crawler", NEAR)
	var from: Vector2 = g.f.pos
	light(g, NEAR, 0.4)
	ok(g.f.pos.x < from.x - 0.2, "the shotgun knocks you back a step: %.1f" % (from.x - g.f.pos.x))
	g.pins.clear()
	heavy(g, NEAR, 1.0)
	ok(where(g, x).x > 54.0, "both barrels throw them: x %.1f" % where(g, x).x)
	g = holds("magnum")
	x = still(g, "brute", MID, 40.0)
	g.c.cash = 100.0
	g.sim.state.companies[1] = g.c
	heavy(g, MID)
	ok(g.c.cash > 100.0, "a golden bullet that kills pays: %.0f" % g.c.cash)
	g = holds("ball")
	x = still(g, "brute", MID)
	light(g, MID)
	var before := lost(g, x)
	ok(marked(g, x, "ball") > 0.0, "the crystal ball marks one")
	g.f.hand = "gun"
	light(g, MID, 0.5)
	var hard := lost(g, x) - before
	before = lost(g, x)
	light(g, MID, 0.5)
	ok(hard > (lost(g, x) - before) * 1.9, "the next shot is a critical: %.0f, then %.0f" % [hard, lost(g, x) - before])
	g = holds("ledger")
	x = still(g, "brute", NEAR)
	light(g, NEAR)
	run(g, 2.0, {"aim": NEAR})
	var debts := marked(g, x, "ledger")
	before = lost(g, x)
	heavy(g, NEAR)
	ok(debts >= 2.0 and lost(g, x) - before > debts * 9.0 and marked(g, x, "ledger") == 0.0, "%d debts collected at once: %.0f" % [debts, lost(g, x) - before])
	g = holds("daggers")
	x = still(g, "brute", Vector2(53, 50))
	heavy(g, Vector2(55.5, 50))
	ok(g.f.pos.x > 55.0 and lost(g, x) > 20.0, "the daggers take you through: x %.1f, %.0f" % [g.f.pos.x, lost(g, x)])
	g = holds("bayonet")
	x = still(g, "crawler", Vector2(55, 50))
	light(g, Vector2(55, 50))
	ok(lost(g, x) > 0.0, "the umbrella fires along with the stab: %.0f at 5 metres" % lost(g, x))
	g = holds("bayonet")
	x = still(g, "crawler", Vector2(53, 50))
	g.pins.clear()
	heavy(g, Vector2(58, 50))
	ok(where(g, x).x > 55.5 and g.f.pos.x > 54.0, "its charge carries one along: you x %.1f, it x %.1f" % [g.f.pos.x, where(g, x).x])
	g = holds("knuckles")
	x = still(g, "brute", NEAR)
	var blows := []
	for i in 6:
		g.f.stamina = g.f.max_stamina
		run(g, 1.0, {"attack": true, "attack_hit": true, "aim": NEAR})
		blows.append(g.ev.filter(func(e: Dictionary) -> bool: return e.kind == "strike").size() - blows.reduce(func(s: int, n_: int) -> int: return s + n_, 0))
	ok(blows[4] > blows[0], "the fists get faster: %s blows a second" % [blows])
	g = holds("bar")
	x = still(g, "brute", Vector2(55, 50))
	heavy(g, Vector2(55, 50), 0.6)
	before = lost(g, x)
	run(g, 1.0)
	ok(told_of(g, "bar", "land").size() == 1 and lost(g, x) > before + 60.0, "a stack of gold falls on them: %.0f" % (lost(g, x) - before))


func liquidator() -> void:
	print("-- the Liquidator")
	var g := holds("launcher")
	var x := still(g, "brute", Vector2(56, 50))
	heavy(g, Vector2(56, 50), 0.6)
	ok(laid(g, "launcher", "parcel").size() == 1 and lost(g, x) == 0.0, "the launcher leaves a parcel")
	heavy(g, Vector2(56, 50), 0.8)
	ok(laid(g, "launcher", "parcel").is_empty() and lost(g, x) > 50.0, "the second heavy sets it off: %.0f" % lost(g, x))
	g = holds("launcher", {}, [Vector2i(27, 25), Vector2i(27, 24)])
	light(g, Vector2(58, 50), 1.2)
	ok(told_of(g, "launcher", "bounce").size() >= 1, "its shells bounce once")
	g = holds("flamer")
	x = still(g, "brute", MID)
	run(g, 1.0, {"attack": true, "attack_hit": true, "aim": MID})
	ok(laid(g, "flamer", "patch").size() >= 1, "the flamer leaves the ground burning")
	var before := lost(g, x)
	heavy(g, MID, 1.0)
	ok(lost(g, x) - before > 70.0, "its fire ball sets the patches off too: %.0f" % (lost(g, x) - before))
	g = holds("cluster")
	heavy(g, MID, 2.4)
	ok(told_of(g, "cluster", "land").size() == 6, "six come down around you")
	g = holds("cannon")
	x = still(g, "brute", Vector2(60, 51.5))
	heavy(g, Vector2(60, 50), 0.6)
	ok(laid(g, "cannon", "gate").size() == 1, "the cannon opens a gate")
	light(g, Vector2(50, 40), 1.5)
	ok(lost(g, x) > 20.0, "shots come out of it, whichever way you aim: %.0f" % lost(g, x))
	g = holds("case")
	x = still(g, "brute", MID)
	g.pins.clear()
	var was := where(g, x).x
	light(g, MID, 0.4)
	ok(where(g, x).x < was - 0.7, "the thing in the case drags one closer: %.1f" % (was - where(g, x).x))
	g = holds("case")
	var small := []
	for i in 4:
		small.append(still(g, "crawler", Vector2(53, 49.1 + i * 0.6), 40.0))
	var big_one := still(g, "brute", Vector2(54, 50))
	heavy(g, MID)
	ok(told_of(g, "case", "swallow").size() in [3, 4] and lost(g, big_one) > 20.0, "it swallows %d small ones, bites the big one: %.0f" % [told_of(g, "case", "swallow").size(), lost(g, big_one)])
	g = holds("skull")
	x = still(g, "brute", Vector2(56, 51))
	light(g, Vector2(56, 50), 0.9)
	ok(g.sim.state.foes[x].get("burn", 0.0) > 0.0, "a fire ghost finds it and burns it")
	before = lost(g, x)
	heavy(g, Vector2(56, 50), 0.6)
	ok(lost(g, x) - before > 40.0, "the scream blows up what burns: %.0f" % (lost(g, x) - before))
	g = holds("pipe")
	Arsenal.add_shot(g.sim.foes, "spit", Vector2(54, 50), PI, 0, 0)
	run(g, 0.05)
	light(g, MID, 0.4)
	ok(said(g, "reflect").size() >= 1 or told_of(g, "pipe", "back").size() >= 1, "the pipe bats a shot back")
	x = still(g, "crawler", NEAR)
	heavy(g, NEAR, 1.0)
	ok(said(g, "launch", "go").size() > 0 and said(g, "launch", "go")[-1].to.x > 54.5, "and its heavy hits one out of the park: %d metres" % (said(g, "launch", "go")[-1].to.x - 52.0 if not said(g, "launch", "go").is_empty() else 0.0))
	g = holds("hammer")
	x = still(g, "brute", MID)
	heavy(g, Vector2(53.5, 50))
	ok(g.f.pos.x > 52.5 and told_of(g, "hammer", "crater").size() == 1 and lost(g, x) > 60.0, "the hammer leaps and lands: x %.1f, %.0f, %d" % [g.f.pos.x, lost(g, x), told_of(g, "hammer", "crater").size()])
	g = holds("ripper")
	x = still(g, "brute", NEAR)
	run(g, 1.5, {"attack": true, "attack_hit": true, "aim": NEAR})
	var bites := g.ev.filter(func(e: Dictionary) -> bool: return e.kind == "own" and e.get("step", "") == "tick").size() as int
	ok(bites >= 6 and lost(g, x) > 50.0, "the chainsaw runs while you hold: %d bites, %.0f" % [bites, lost(g, x)])
	from_there(g)
	x = still(g, "brute", Vector2(53, 50))
	heavy(g, Vector2(58, 50))
	ok(g.f.pos.x > 54.5 and lost(g, x) > 40.0, "its heavy drags you through them: x %.1f, %.0f" % [g.f.pos.x, lost(g, x)])
	g = holds("wrecker")
	x = still(g, "brute", Vector2(50, 53))
	heavy(g, Vector2(58, 50), 1.2, 1.8)
	ok(lost(g, x) > 60.0 and said(g, "shot").filter(func(e: Dictionary) -> bool: return true).size() >= 0, "the wrecking ball swings all round: %.0f" % lost(g, x))


func from_there(g: Dictionary) -> void:
	g.f.pos = Vector2(50, 50)
	g.f.stamina = g.f.max_stamina
	g.sim.state.foes.clear()
	g.pins.clear()
	run(g, 0.5)


func engineers() -> void:
	print("-- the Engineer")
	var g := holds("wrench")
	var x := still(g, "brute", NEAR)
	heavy(g, NEAR)
	var before := lost(g, x)
	g.sim.foes.damage(x, 100.0, 1, 0.0, "melee")
	var after := lost(g, x) - before
	ok(marked(g, x, "wrench") > 0.0 and after >= 119.0, "the wrench rips armour off: 100 is now %.0f" % after)
	g.sim.foes.st.zones.append({"kind": "turret", "x": 51.0, "y": 50.5, "r": 6.0, "left": 3.0, "life": 8.0, "tick": 9.0, "dir": 0.0, "cid": 1})
	light(g, NEAR, 0.3)
	ok(told_of(g, "wrench", "mend").size() >= 1, "and a swing keeps a turret going")
	g = holds("breaker")
	x = still(g, "brute", NEAR)
	var y := still(g, "brute", Vector2(57, 50))
	heavy(g, Vector2(57, 50))
	ok(lost(g, y) > 30.0 and told_of(g, "breaker", "split").size() == 1, "the breaker splits the ground: %.0f at 7 metres" % lost(g, y))
	g = holds("grinder", {}, [Vector2i(28, 24), Vector2i(28, 25), Vector2i(28, 26)])
	x = still(g, "brute", NEAR)
	run(g, 1.0, {"attack": true, "attack_hit": true, "aim": NEAR})
	ok(g.sim.state.foes[x].get("burn", 0.0) > 0.0, "sparks of the grinder set fire")
	heavy(g, Vector2(58, 50.5), 1.6)
	ok(told_of(g, "grinder", "bounce").size() >= 1, "its disc bounces off walls")
	g = holds("cable")
	x = still(g, "crawler", Vector2(53.8, 50))
	light(g, Vector2(53.8, 50))
	ok(told_of(g, "cable", "crack").size() >= 1, "the tip of the cable cracks: %.0f" % lost(g, x))
	y = still(g, "brute", Vector2(54, 52))
	heavy(g, Vector2(53.8, 50))
	ok(lost(g, y) > 15.0 and g.sim.state.foes[y].get("short", 0.0) > 0.0, "it wraps one and shocks the others: %.0f" % lost(g, y))
	g = holds("magnet")
	x = still(g, "brute", Vector2(56, 50))
	light(g, Vector2(56, 50), 0.9)
	ok(lost(g, x) > 15.0, "the magnet throws scrap: %.0f" % lost(g, x))
	tick(g, {"heavy": true, "heavy_hit": true, "aim": Vector2(56, 50)})
	run(g, 0.4)
	Arsenal.add_shot(g.sim.foes, "spit", Vector2(55, 50), PI, 0, 0)
	run(g, 1.0)
	ok(g.hurt == 0 and told_of(g, "magnet", "back").size() == 1, "turned round, it sends a shot back")
	g = holds("watch")
	x = still(g, "brute", MID)
	light(g, MID, 0.4)
	var a := lost(g, x)
	g.sim.foes.damage(x, 100.0, 1, 0.0, "melee")
	g.sim.foes.damage(x, 100.0, 1, 0.0, "melee")
	ok(lost(g, x) == a and marked(g, x, "watch") >= 200.0, "the watch stops one: nothing hurts it yet")
	run(g, 2.5)
	ok(lost(g, x) - a >= 249.0, "then everything lands at once: %.0f" % (lost(g, x) - a))
	g.f.hp = 80.0
	run(g, 1.0, {"move": Vector2.UP})
	g.f.hp = 20.0
	var y0: float = g.f.pos.y
	run(g, 1.0, {"move": Vector2.UP})
	heavy(g, MID, 0.6)
	ok(g.f.pos.y > y0 + 1.0 and g.f.hp >= 75.0, "wound back, you stand where you stood, as healthy as then: %.0f" % g.f.hp)
	g = holds("rivet")
	x = still(g, "brute", MID)
	run(g, 1.5, {"attack": true, "attack_hit": true, "aim": MID})
	var rivets := marked(g, x, "rivet")
	before = lost(g, x)
	heavy(g, MID, 0.8)
	ok(rivets >= 3.0 and lost(g, x) - before >= rivets * 7.0, "current through %d rivets: %.0f" % [rivets, lost(g, x) - before])
	g = holds("arc")
	x = still(g, "brute", MID)
	heavy(g, Vector2(57, 50), 2.0)
	ok(laid(g, "arc", "fence").size() == 1 and lost(g, x) > 30.0, "a fence of current: %.0f" % lost(g, x))
	g = holds("spiker", {}, [Vector2i(28, 25), Vector2i(28, 24)])
	x = still(g, "crawler", Vector2(54.5, 50))
	g.pins.clear()
	light(g, Vector2(55, 50), 0.8)
	ok(told_of(g, "spiker", "nail").size() == 1, "a spike nails it to the wall")
	heavy(g, Vector2(50, 57), 1.0)
	ok(laid(g, "spiker", "row").size() == 1, "and a row of spikes stands there")
	g = holds("tube")
	x = still(g, "brute", Vector2(58, 50))
	heavy(g, Vector2(58, 50), 5.0)
	ok(told_of(g, "tube", "lob").size() >= 4 and lost(g, x) > 40.0, "the tube stands and shoots by itself: %.0f" % lost(g, x))


func medics() -> void:
	print("-- the Medic")
	var g := holds("dart")
	var x := still(g, "brute", MID)
	for i in 3:
		light(g, MID, 0.4)
	var much := marked(g, x, "dart")
	var before := lost(g, x)
	run(g, 1.0)
	ok(much >= 3.0 and lost(g, x) > before + 8.0, "%d doses of poison work on: %.0f in a second" % [much, lost(g, x) - before])
	before = lost(g, x)
	heavy(g, MID, 0.6)
	ok(lost(g, x) - before > 30.0 and marked(g, x, "dart") == 0.0, "the overdose: %.0f" % (lost(g, x) - before))
	g = holds("flushot")
	x = still(g, "brute", NEAR)
	var y := still(g, "brute", Vector2(52, 52.5))
	light(g, NEAR, 0.6)
	before = lost(g, y)
	heavy(g, NEAR)
	ok(marked(g, y, "flushot") > 0.0 and lost(g, y) > before, "the sick one sneezes on the next: %.0f" % (lost(g, y) - before))
	g = holds("sprayer")
	x = still(g, "crawler", MID)
	heavy(g, MID, 1.0)
	ok(laid(g, "sprayer", "cloud").size() == 1 and g.sim.state.foes[x].get("halt", 0.0) > 0.0, "a cloud that puts them to sleep")
	g = holds("needle")
	x = still(g, "crawler", Vector2(53, 50))
	y = still(g, "crawler", Vector2(59, 50))
	g.pins.clear()
	g.f.hp = 40.0
	heavy(g, Vector2(60, 50), 0.6)
	ok(where(g, x).distance_to(where(g, y)) < 3.0, "a thread pulls them together: %.1f apart" % where(g, x).distance_to(where(g, y)))
	light(g, where(g, x), 0.6)
	told(g, g.f)
	ok(g.f.hp > 40.0, "the needle draws blood for you: %.0f" % g.f.hp)
	g = holds("vials")
	x = still(g, "brute", MID)
	for i in 3:
		light(g, MID, 0.6)
	ok(told_of(g, "vials", "acid").size() == 1 and told_of(g, "vials", "ice").size() == 1 and told_of(g, "vials", "fire").size() == 1 and g.sim.state.foes[x].get("burn", 0.0) > 0.0 and marked(g, x, "vials") > 0.0, "acid, ice, fire")
	before = lost(g, x)
	run(g, 1.0)
	heavy(g, MID)
	ok(told_of(g, "vials", "bang").size() == 1 and lost(g, x) - before > 40.0, "all at once: %.0f" % (lost(g, x) - before))
	g = holds("heart")
	x = still(g, "brute", Vector2(50, 53))
	var m := mate(g, Vector2(47, 50))
	light(g, MID)
	light(g, MID)
	ok(lost(g, x) > 20.0 and told_of(g, "heart", "beat").size() + told_of(g, "heart", "pulse").size() == 2, "the heart beats all round: %.0f" % lost(g, x))
	g.f.hp = 100.0
	m.hp = 30.0
	g.sim.state.fighters[2] = m.to_net()
	var from: int = g.sim.seen.size()
	heavy(g, MID, 2.0)
	told(g, m, from)
	told(g, g.f, from)
	ok(m.hp > 38.0 and g.f.hp < 100.0, "it ties you to a friend: they have %.0f now, you %.0f" % [m.hp, g.f.hp])
	g = holds("drip")
	x = still(g, "brute", NEAR)
	g.f.hp = 30.0
	heavy(g, NEAR, 4.0)
	told(g, g.f)
	ok(laid(g, "drip", "stand").size() == 1 and g.f.hp > 33.0, "the drip stands there and heals: %.0f" % g.f.hp)
	g = holds("bonesaw")
	x = still(g, "brute", NEAR)
	run(g, 1.2, {"attack": true, "attack_hit": true, "aim": NEAR})
	ok(marked(g, x, "bonesaw") >= 2.0, "every cut of the saw goes deeper: %d" % marked(g, x, "bonesaw"))
	heavy(g, NEAR)
	ok(marked(g, x, "bonesaw") > 50.0, "then it takes a limb")
	var gone := game("medic")
	var whole := still(gone, "brute", NEAR)
	var hp := [0.0, 0.0]
	for i in 2:
		var h: Dictionary = [g, gone][i]
		h.f.hp = 100.0
		h.f.iframes = 0.0
		bite(h, [x, whole][i])
		run(h, 0.8)
		hp[i] = 100.0 - h.f.hp
	ok(hp[0] > 0.0 and hp[0] < hp[1] * 0.6, "and it hits half as hard: %.0f, not %.0f" % hp)
	g = holds("crutch")
	x = still(g, "crawler", Vector2(53, 50))
	heavy(g, Vector2(55, 50))
	ok(g.f.pos.x > 52.8 and lost(g, x) > 30.0, "you vault with the crutch: x %.1f, %.0f" % [g.f.pos.x, lost(g, x)])
	g = holds("paddles")
	x = still(g, "brute", NEAR)
	m = mate(g, Vector2(48, 50), true)
	heavy(g, NEAR)
	ok(told_of(g, "paddles", "up").size() == 1 and lost(g, x) > 40.0, "clear! A friend is back up: %.0f" % lost(g, x))


func mages() -> void:
	print("-- the Mage")
	var g := holds("wand")
	var x := still(g, "brute", Vector2(57, 50))
	heavy(g, Vector2(57, 50), 4.0)
	ok(laid(g, "wand", "rune").size() == 1 and lost(g, x) > 40.0, "a rune shoots by itself: %.0f" % lost(g, x))
	g = holds("shard")
	x = still(g, "brute", NEAR)
	light(g, NEAR)
	light(g, NEAR)
	var many := marked(g, x, "shard")
	var before := lost(g, x)
	heavy(g, NEAR)
	ok(many >= 2.0 and lost(g, x) - before >= many * 8.0, "%d splinters break at once: %.0f" % [many, lost(g, x) - before])
	g = holds("storm")
	x = still(g, "brute", Vector2(59, 50))
	heavy(g, Vector2(59, 50), 1.6)
	ok(told_of(g, "storm", "bolt").size() == 5 and lost(g, x) > 30.0, "five bolts walk away from you: %.0f" % lost(g, x))
	g = holds("icicle")
	x = still(g, "brute", Vector2(56, 50))
	heavy(g, Vector2(56, 50), 1.2, 0.35)
	var little := lost(g, x)
	run(g, 3.0)
	before = lost(g, x)
	heavy(g, Vector2(56, 50), 1.2, 1.9)
	ok(little > 0.0 and lost(g, x) - before > little * 1.4, "a longer hold makes a bigger icicle: %.0f, then %.0f" % [little, lost(g, x) - before])
	g = holds("icicle", {}, [Vector2i(28, 25), Vector2i(28, 24)])
	light(g, Vector2(58, 50.5), 1.0)
	ok(laid(g, "icicle", "wall").size() == 1, "where it ends stands a wall of ice")
	g = holds("globe")
	x = still(g, "brute", Vector2(50, 52))
	light(g, NEAR, 0.4)
	before = lost(g, x)
	run(g, 1.5, {"move": Vector2.RIGHT * 0.2})
	ok(lost(g, x) > before + 5.0 and laid(g, "globe", "storm").size() == 1 and absf(laid(g, "globe", "storm")[0].x - g.f.pos.x) < 0.5, "a snowstorm travels with you: %.0f" % (lost(g, x) - before))
	heavy(g, Vector2(50, 52), 0.5)
	ok(told_of(g, "globe", "trap").size() == 1 and g.sim.state.foes[x].get("halt", 0.0) > 1.5, "one is caught in the globe")
	g = holds("stormorb")
	x = still(g, "brute", Vector2(56, 50))
	light(g, Vector2(54, 50), 3.0)
	ok(lost(g, x) > 30.0 and laid(g, "stormorb", "orb").size() == 1, "the orb floats there and zaps: %.0f" % lost(g, x))
	heavy(g, Vector2(54, 50), 0.6)
	ok(g.f.pos.x > 53.5 and laid(g, "stormorb", "orb")[0].x < 50.6, "you and the orb change places: you x %.1f, it x %.1f" % [g.f.pos.x, laid(g, "stormorb", "orb")[0].x])
	g = holds("cane")
	x = still(g, "crawler", Vector2(50, 52))
	heavy(g, NEAR)
	ok(not said(g, "kit", "freeze").is_empty() and lost(g, x) > 20.0, "a ring of ice: %.0f" % lost(g, x))
	g = holds("fan")
	x = still(g, "crawler", Vector2(54.5, 50))
	light(g, MID)
	ok(lost(g, x) > 3.0, "every stroke of the fan sends a cutting wind: %.0f" % lost(g, x))
	g.pins.clear()
	heavy(g, MID, 1.0)
	ok(where(g, x).x > 57.0, "a gust blows them away: x %.1f" % where(g, x).x)
	g = holds("mace")
	x = still(g, "brute", NEAR)
	run(g, 2.0, {"attack": true, "attack_hit": true, "aim": NEAR})
	ok(said(g, "move", "mana").size() + laid(g, "mace", "crystal").size() >= 1, "the mace breaks crystals off")
	run(g, 1.5)
	before = lost(g, x)
	Foes.Moves.Six.freeze(g.sim.foes, x, 1)
	heavy(g, NEAR)
	ok(lost(g, x) - before > 60.0, "and shatters what is frozen: %.0f" % (lost(g, x) - before))
	g = holds("scythe")
	x = still(g, "brute", MID)
	heavy(g, Vector2(58, 50), 1.6)
	ok(g.f.pos.x > 54.5 and laid(g, "scythe", "trail").size() == 1 and lost(g, x) > 40.0, "you ride the scythe through them on ice: x %.1f, %.0f" % [g.f.pos.x, lost(g, x)])


## What a guest could send that it should not
func cheats() -> void:
	print("-- what the host refuses")
	var g := holds("sabre")
	var x := still(g, "brute", NEAR)
	for i in 30:
		g.sim.foes.from_fighter(1, {"kind": "own", "id": "sabre", "what": "heavy", "at": g.f.pos, "dir": 0.0, "to": NEAR, "lvl": 3})
	ok(lost(g, x) < 80.0, "thirty heavies at once count as one, with the power the host knows of: %.0f" % lost(g, x))
	var once := lost(g, x)
	g.sim.foes.from_fighter(1, {"kind": "own", "id": "wrecker", "what": "heavy", "at": g.f.pos, "dir": 0.0, "to": NEAR})
	for e: Dictionary in [{"id": 5}, {"id": "sabre", "what": 7}, {"id": "sabre", "what": "heavy", "step": "tick"}, {"id": "sabre", "what": "heavy", "dir": "x"}, {"id": "sabre", "what": "heavy", "to": "x", "held": "y"}]:
		e.kind = "own"
		g.sim.foes.from_fighter(1, e)
	ok(lost(g, x) == once, "an item it does not hold, and nonsense: nothing (%.0f)" % (lost(g, x) - once))
	g = holds("stormorb")
	x = still(g, "brute", Vector2(56, 50))
	for i in 20:
		g.sim.foes.from_fighter(1, {"kind": "own", "id": "stormorb", "what": "light", "at": g.f.pos, "dir": 0.0, "to": MID})
	ok(lost(g, x) < Gear.WEAPONS.stormorb.dmg * 1.6, "twenty lights at once are one: %.0f" % lost(g, x))


## Whatever you carry: it can break a siege anchor (nests and gates of a base go the same way), and a melee item a rival's building in a feud
func stones() -> void:
	print("-- things that stand still")
	for id: String in items():
		var g := holds(id)
		var there := Vector2(51.9 if Gear.WEAPONS.has(id) else 54.0, 50)
		g.sim.state.siege = {"phase": "fight", "anchors": [{"id": 3, "x": there.x, "y": there.y, "hp": 9000.0, "max": 9000.0}]}
		run(g, 2.0, {"attack": true, "attack_hit": true, "aim": there, "mouse": there})
		var gone: float = 9000.0 - g.sim.state.siege.anchors[0].hp
		ok(gone > 5.0, "%s takes %.0f off an anchor" % [id, gone])
		if Gear.WEAPONS.has(id):
			g = holds(id)
			g.sim.state.companies = {1: {"feud": {2: 99.0}}}
			g.sim.state.builds = {7: {"kind": "farm", "x": 26, "y": 24, "cid": 2, "hp": 300.0}}
			g.f.pos = Vector2(50.8, 50)
			for what: String in ["attack", "heavy"]:
				g.ev.clear()
				run(g, 1.4, {"state": g.sim.state, what: true, what + "_hit": true, "aim": Vector2(53, 50)})
				ok(g.ev.any(func(e: Dictionary) -> bool: return e.kind == "hit_build" and e.bid == 7), "%s, %s: strikes a rival's building" % [id, what])
				if id == "daggers":
					break                 # their heavy goes through walls and comes out behind somebody


func texts() -> void:
	print("-- the list")
	for id: String in items():
		var d: Dictionary = Gear.WEAPONS.get(id, Gear.GUNS.get(id, {}))
		var about := String(d.about)
		for line: String in Gear.ATTACKS.get(id, ["", ""]):
			if line.length() < 10 or line.length() > 62 or line.contains("—"):
				ok(false, "%s: what its attacks do, in one short line: %s" % [id, line])
		ok(about.length() > 10 and about.length() < 100 and (Fighter.Own.HEAVY.has(id) or id == "rail"), "%s: %s" % [id, about])


## Damage a second against one that stands still at two distances, holding the light key, and with a heavy whenever it can
func table() -> void:
	for f: String in Gear.FAMILIES:
		for id: String in items().filter(func(i: String) -> bool: return Gear.made_for(i) == f):
			var out := []
			for hv: bool in [false, true]:
				var g := holds(id)
				var far := 2.0 if Gear.WEAPONS.has(id) and not Gear.WEAPONS[id].get("magic", false) else 4.0
				var x := still(g, "brute", Vector2(50 + far, 50), 99999.0)
				var aim := Vector2(50 + far, 50)
				for i in 600:
					var h: bool = hv and i % 240 < 3
					g.f.pos = Vector2(50, 50) if not g.f.act == "own" else g.f.pos
					tick(g, {"attack": not h, "attack_hit": not h and i % 6 == 0, "heavy": h, "heavy_hit": h and i % 240 == 0, "aim": aim, "reload_hit": g.f.mag == 0})
				out.append(lost(g, x, 99999.0) / 10.0)
			print("%-9s %-9s %5.0f light  %5.0f with heavies" % [f, id, out[0], out[1]])
