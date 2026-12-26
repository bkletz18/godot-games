extends SceneTree
## The special moves of 5.9 (step B of the combat design): what each does at power 2 and 3, that nothing changes without a won one, who wins a
## leader's move, how often a leader comes, how its own use of the move is parried and rolled, what the host refuses, old saves and the texts.
## XDG_DATA_HOME=/tmp/specials-test godot --headless --path . -s test/specials.gd

const DT := 1.0 / 60.0
const Specials := preload("res://combat/specials.gd")
const KITS := {"blade": ["edge", "guard"], "gun": ["sight", "spring"], "blast": ["fuse", "satchel"], "": []}
const SAY_WIDE := 440.0               # pixels at size 15: a line of news stays on one row
const ALL := ["slash", "ricochet", "sticky"]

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


## A host with one fighter in it. on: {weapon or gun id: move} the player owns and has put on
func game(on := {}, klass := "blade", rocks := [], mode := "together") -> Dictionary:
	var sim := FakeSim.new()
	sim.state.mode = mode
	for c: Vector2i in rocks:
		sim.world.rocks[c] = true
	sim.foes = Foes.new(sim)
	var c := {"weapon": "sabre", "armor": "suit", "ceo": "", "gun": "pistol", "stock": {"ammo": 200}, "skills": {}, "hone": {}, "kit": KITS[klass].duplicate(), "moves": on.values(), "move_on": on.duplicate()}
	var f := Fighter.new(1, c)
	f.hand = "blade"                      # 6.2: some classes start with the gun up
	f.pos = Vector2(50, 50)
	sim.state.companies[1] = c
	sim.state.fighters[1] = f.to_net()
	return {"sim": sim, "f": f, "c": c, "ev": [], "t": 0.0, "hurt": 0, "pins": {}}


func tick(g: Dictionary, input := {}) -> void:
	var sim: FakeSim = g.sim
	var f: Fighter = g.f
	if not input.has("aim"):
		input.aim = f.pos + Vector2(8, 0)
	input.ammo = 200
	input.state = sim.state
	var world: FakeWorld = sim.world
	var happened := f.step(DT, input, sim.state.foes, func(p: Vector2) -> bool: return world.blocked(int(floorf(p.x / Defs.CELL)), int(floorf(p.y / Defs.CELL))), sim.state.zones, sim.state.shots)
	sim.state.fighters[1] = f.to_net()
	for e: Dictionary in happened:
		if e.kind != "fx":
			g.ev.append(e)
			g.hurt += 1 if e.kind == "hurt" else 0
			sim.foes.from_fighter(1, e)
	g.t += DT
	if roundi(g.t * 60) % 2 == 0:
		sim.foes.step(1.0 / 30.0)
		sim.state.t += 1.0 / 30.0
		for id: int in g.pins:
			if sim.state.foes.has(id):
				sim.state.foes[id].x = g.pins[id].x
				sim.state.foes[id].y = g.pins[id].y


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


func lost(g: Dictionary, fid: int, of := 9999.0) -> float:
	var f: Variant = g.sim.state.foes.get(fid)
	return of - float(f.hp) if f is Dictionary else of


func moves(g: Dictionary, what: String) -> Array:
	return g.sim.seen.filter(func(e: Dictionary) -> bool: return e.kind == "move" and e.get("what", "") == what)


## One press of the heavy key with that much power, and the time after it
func heavy(g: Dictionary, lvl: int, seconds := 1.0, input := {}) -> void:
	g.f.built = float(lvl)
	g.f._built_left = Fighter.POWER_HOLD
	g.f.stamina = 100.0
	g.sim.foes.add_power(1, -9.0)
	g.sim.foes.add_power(1, lvl)
	var i := input.duplicate()
	i.heavy = true
	i.heavy_hit = true
	tick(g, i)
	run(g, seconds, input)


func gun_up(g: Dictionary) -> void:
	if g.f.hand != "gun":
		tick(g, {"swap_hit": true})
		run(g, 0.4)


func _init() -> void:
	table()
	unchanged()
	slash()
	ricochet()
	sticky()
	refuse()
	lead_use()
	odds()
	award()
	slots()
	saves()
	words()
	print("specials: ", "all fine" if bad == 0 else "%d wrong" % bad)
	quit(bad)


# ---------------------------------------------------------------- the data

func table() -> void:
	for m: String in ALL:
		var l: Dictionary = Specials.LEADERS.get(m, {})
		ok(Specials.MOVES.has(m) and Attacks.FOES.has(l.get("foe", "")) and Attacks.MOVES.has(l.get("move", "")) and Gear.TRAITS.has(l.get("trait", "")), "%s has a leader, the %s, with a move and a trait that exist" % [Specials.title(m), Specials.carrier(m)])
		var klass: String = Specials.MOVES[m].klass
		var own: Dictionary = Gear.STARTERS[klass]
		var first: String = own.get("weapon", "") if own.get("weapon", "") != "" else own.get("gun", "")
		ok(Specials.fits(m, first) or Specials.fits(m, String(own.get("gun", ""))), "a new %s can use it with the %s or the %s they start with" % [Gear.FAMILIES[klass].title, first, own.get("gun", "")])
	for w: String in Gear.WEAPONS:
		ok(Specials.on({}, w) == "line" and Specials.fits("slash", w) and Specials.fits("sticky", w) and not Specials.fits("ricochet", w), "%s: the line of light, unless a blade's move is put on" % w) if w in ["pipe", "sabre"] else null
	ok(Specials.on({}, "pistol") == "beam" and Specials.fits("ricochet", "pistol") and Specials.fits("sticky", "pistol") and not Specials.fits("slash", "pistol"), "a gun has the gun beam, Ricochet and Sticky charge fit it")
	ok(Specials.on({"moves": [], "move_on": {"sabre": "slash"}}, "sabre") == "line", "a slot with a move you do not own counts as empty")
	ok(Specials.on({"moves": "junk", "move_on": 7}, "sabre") == "line", "junk in the record is no problem")


# ---------------------------------------------------------------- without a won move all is as it was

func unchanged() -> void:
	for lvl in [0, 1, 2, 3]:
		var a := game()
		var b := game({}, "blade", [], "versus")
		var got := []
		for g: Dictionary in [a, b]:
			var fid := still(g, "brute", Vector2(52.2, 50))
			heavy(g, lvl, 1.6, {"aim": Vector2(52.2, 50)})
			got.append([g.ev.filter(func(e: Dictionary) -> bool: return e.kind != "hurt").map(func(e: Dictionary) -> Array: return [e.kind, e.get("blow", e.get("how", "")), e.get("lvl", -1)]), snappedf(lost(g, fid), 0.01)])
		ok(got[0] == got[1] and float(got[0][1]) > 0.0 and moves(a, "slash").is_empty() and moves(a, "toss").is_empty(), "power %d with no won move: the same blow as before, %.0f damage" % [lvl, got[0][1]])
	for lvl in [1, 2, 3]:
		var g := game({}, "gun")
		gun_up(g)
		var fid := still(g, "brute", Vector2(55, 50))
		heavy(g, lvl, 1.6)
		var shots: Array = g.ev.filter(func(e: Dictionary) -> bool: return e.kind == "shoot")
		var own: Array = g.ev.filter(func(e: Dictionary) -> bool: return e.kind == "own" and e.id == "pistol" and e.what == "heavy")
		ok(shots.is_empty() and own.size() == 1 and int(own[0].lvl) == lvl and moves(g, "jump").is_empty() and lost(g, fid) > 0.0, "a gun at power %d with no won move: its own heavy" % lvl)
	for lvl in [0, 1]:
		var g := game({"sabre": "slash"})
		var fid := still(g, "brute", Vector2(52.2, 50))
		heavy(g, lvl, 1.2, {"aim": Vector2(52.2, 50)})
		ok(moves(g, "slash").is_empty() and lost(g, fid) > 0.0, "with Flying slash on, power %d is still the weapon's own heavy" % lvl)


# ---------------------------------------------------------------- the three moves

func slash() -> void:
	var dealt := []
	for lvl in [2, 3]:
		var g := game({"sabre": "slash"})
		ok(g.f.special() == "slash" and String(g.f.to_net().special) == "slash", "Flying slash is on the sabre, and the net copy says so") if lvl == 2 else null
		var reach: float = Fighter.SLASH_LEN[lvl - 2]
		var near := still(g, "brute", Vector2(53, 50))
		var far := still(g, "brute", Vector2(50 + reach - 0.5, 50))
		var out := still(g, "crawler", Vector2(50 + reach + 3.0, 50))
		var aside := still(g, "crawler", Vector2(54, 54))
		heavy(g, lvl, 1.4)
		dealt.append(lost(g, far))
		ok(lost(g, near) > 0.0 and lost(g, far) > 0.0 and lost(g, out) == 0.0 and lost(g, aside) == 0.0, "Flying slash at power %d cuts everybody on its %d m and nobody beyond or aside" % [lvl, roundi(reach)])
		ok(g.f.built < 1.0 and g.sim.foes.power_of(1) == 0, "and spends the power, for the host too")
		var hits: Array = g.sim.seen.filter(func(e: Dictionary) -> bool: return e.kind == "foe_hit" and e.get("special", "") == "slash" and e.fid == near)
		ok(hits.size() == 1 and int(hits[0].get("pid", 0)) == 1, "each is cut once, and the event says by whom")
		g.f.mana = 0.0
		g.f.special_landed()
		var once: float = g.f.mana
		g.f.special_landed()
		ok(once > 0.0 and is_equal_approx(once, g.f.mana_for(true, 1)) and is_equal_approx(g.f.mana, once), "it gives mana as one heavy blow does (%.0f), once for the whole move" % once)
	ok(dealt[1] > dealt[0] * 1.2, "full power cuts harder: %.0f, then %.0f" % dealt)
	var g := game({"sabre": "slash"}, "blade", [Vector2i(27, 25)])      # 54 to 56 m
	var hid := still(g, "brute", Vector2(57.5, 51))
	heavy(g, 2, 1.2, {"aim": Vector2(60, 51)})
	ok(lost(g, hid) == 0.0, "a rock stops the wave")
	g = game({"sabre": "slash"})
	g.f.built = 2.0
	g.f._built_left = Fighter.POWER_HOLD
	g.sim.foes.add_power(1, 2)
	tick(g, {"heavy": true, "heavy_hit": true})
	run(g, 0.1)
	tick(g, {"roll_hit": true, "move": Vector2.UP})
	run(g, 0.6)
	ok(moves(g, "slash").is_empty() and g.f.built >= 2.0, "rolling out of the wind-up keeps the power")


func ricochet() -> void:
	var dealt := []
	for lvl in [2, 3]:
		var g := game({"pistol": "ricochet"}, "gun")
		gun_up(g)
		ok(g.f.special() == "ricochet", "with the gun in hand the move is the gun's") if lvl == 2 else null
		var ids := []
		for p: Vector2 in [Vector2(56, 50), Vector2(58, 54), Vector2(62, 52), Vector2(64, 47), Vector2(60, 44)]:
			ids.append(still(g, "brute", p))
		var mag: int = g.f.mag
		heavy(g, lvl, 2.5)
		var hit := ids.filter(func(id: int) -> bool: return lost(g, id) > 0.0)
		ok(hit.size() == 4 and moves(g, "jump").size() == 3, "Ricochet at power %d meets 4 of 5 enemies with 3 jumps" % lvl)
		ok(g.f.mag == mag - int(Fighter.RICO_COST[lvl - 2]), "and costs %d bullets" % Fighter.RICO_COST[lvl - 2])
		dealt.append(lost(g, ids[0]))
	ok(dealt[1] > dealt[0] * 1.2, "full power hits harder: %.0f, then %.0f" % dealt)
	var g := game({"pistol": "ricochet"}, "gun")
	gun_up(g)
	var one := still(g, "brute", Vector2(56, 50))
	var off := still(g, "brute", Vector2(72, 50))
	heavy(g, 2, 2.0)
	ok(lost(g, one) > 0.0 and lost(g, off) == 0.0 and moves(g, "jump").is_empty(), "nobody close enough: it ends with the first")
	ok(g.sim.seen.filter(func(e: Dictionary) -> bool: return e.kind == "foe_hit" and e.fid == one).size() == 1, "and never hits the same one twice")
	g = game({"pistol": "ricochet"}, "gun")
	gun_up(g)
	one = still(g, "brute", Vector2(56, 50))
	heavy(g, 1, 1.5)
	ok(moves(g, "jump").is_empty() and lost(g, one) > 0.0, "at power 1 it is the gun's plain heavy shot")


func sticky() -> void:
	var dealt := []
	for lvl in [2, 3]:
		var g := game({"sabre": "sticky"}, "blast")
		var fid := still(g, "brute", Vector2(57, 50))
		var side := still(g, "brute", Vector2(57, 52.0))
		var wide := still(g, "crawler", Vector2(57, 53.9))
		heavy(g, lvl, 0.9, {"aim": Vector2(57, 50)})
		var stuck := moves(g, "stick")
		ok(stuck.size() == 1 and int(stuck[0].fid) == fid and lost(g, fid) == 0.0, "Sticky charge at power %d sticks to the brute 7 m away, and waits" % lvl)
		g.pins[fid] = Vector2(58.0, 50)      # it walks on: the charge rides along
		run(g, 1.2, {"aim": Vector2(57, 50)})
		var burst := moves(g, "stick_burst")
		ok(burst.size() == 1 and burst[0].at.distance_to(Vector2(58, 50)) < 0.1 and int(burst[0].hit) >= 1 and lost(g, fid) > 0.0 and lost(g, side) > 0.0, "then bursts where the brute is now, and hits the one beside it")
		ok((lost(g, wide) > 0.0) == (lvl == 3), "a burst of %.1f m: the one farther off is %s" % [Fighter.STICK_R[lvl - 2], "hit" if lvl == 3 else "safe"])
		dealt.append(lost(g, fid))
	ok(dealt[1] > dealt[0] * 1.2, "full power bursts harder: %.0f, then %.0f" % dealt)
	var g := game({"sabre": "sticky"}, "blast")
	heavy(g, 2, 0.9, {"aim": Vector2(80, 50)})
	ok(moves(g, "stick").size() == 1 and absf(moves(g, "stick")[0].at.x - 50.0 - Fighter.STICK_LEN) < 0.6 and int(moves(g, "stick")[0].fid) == 0, "thrown too far it lies 9 m away, on the ground")
	g = game({"pistol": "sticky"}, "blast")
	gun_up(g)
	g.f.mag = 0
	heavy(g, 2, 0.8, {"aim": Vector2(56, 50)})
	ok(moves(g, "stick").size() == 1, "with a gun in hand it needs no bullet")


# ---------------------------------------------------------------- what the host refuses

func refuse() -> void:
	var g := game()                       # owns nothing
	var fid := still(g, "brute", Vector2(54, 50))
	g.sim.foes.add_power(1, 3)
	g.sim.foes.from_fighter(1, {"kind": "move", "what": "slash", "lvl": 3, "dir": 0.0, "at": g.f.pos})
	g.sim.foes.from_fighter(1, {"kind": "move", "what": "toss", "lvl": 3, "dir": 0.0, "at": g.f.pos, "to": Vector2(54, 50)})
	g.sim.foes.from_fighter(1, {"kind": "shoot", "gun": "pistol", "at": g.f.pos, "dir": 0.0, "heavy": 3, "special": "ricochet"})
	run(g, 1.5)
	ok(lost(g, fid) == 0.0 and moves(g, "slash").is_empty() and moves(g, "toss").is_empty() and moves(g, "refuse").size() == 3, "a guest cannot use a move they do not own: the host refuses all three")
	ok(g.sim.foes.power_of(1) == 3, "and takes no power for it")
	g = game({"sabre": "slash"})
	g.sim.foes.from_fighter(1, {"kind": "move", "what": "slash", "lvl": 3, "dir": 0.0, "at": g.f.pos})
	ok(moves(g, "slash").is_empty(), "nor an owned one without the power, whatever they say")
	g.sim.foes.add_power(1, 2)
	g.sim.foes.from_fighter(1, {"kind": "move", "what": "slash", "lvl": 3, "dir": 0.0, "at": g.f.pos})
	ok(moves(g, "slash").size() == 1 and int(moves(g, "slash")[0].lvl) == 2, "with power 2 a claim of 3 gives the move at 2")
	g = game({"sabre": "slash"})
	g.sim.foes.add_power(1, 2)
	g.sim.foes.from_fighter(1, {"kind": "move", "what": "toss", "lvl": 2, "dir": 0.0, "at": g.f.pos, "to": Vector2(54, 50)})
	ok(moves(g, "toss").is_empty(), "nor a move that is not on this weapon")
	for junk: Dictionary in [{"lvl": "x", "dir": NAN}, {"lvl": 2, "dir": INF, "to": 5}, {}]:
		var e := {"kind": "move", "what": "slash"}
		e.merge(junk)
		g.sim.foes.from_fighter(1, e)
	run(g, 0.5)
	ok(true, "junk does not trip the host")
	g = game({"sabre": "slash"}, "blade", [], "versus")
	g.sim.foes.add_power(1, 2)
	g.sim.foes.from_fighter(1, {"kind": "move", "what": "slash", "lvl": 2, "dir": 0.0, "at": g.f.pos})
	ok(moves(g, "slash").is_empty(), "in versus there are no special moves")


# ---------------------------------------------------------------- the leader's own use of its move

func leader(g: Dictionary, move: String, at: Vector2) -> int:
	var id := still(g, Specials.LEADERS[move].foe, at)
	g.sim.foes.make_leader(id, move)
	return id


## The leader starts its move at the fighter
func begin(g: Dictionary, fid: int, move: String) -> void:
	var f: Dictionary = g.sim.state.foes[fid]
	var h: Foes = g.sim.foes
	h._seq += 1
	f.dir = (g.f.pos - Vector2(f.x, f.y)).angle()
	f.atk = Attacks.make(Specials.LEADERS[move].move, Vector2(f.x, f.y), f.dir, h._seq)
	f.act = "attack"
	f.act_t = 0.0
	h._mind(fid, f).at = g.f.pos


## Runs until a leader's shot is this close in time to the fighter. False when none comes
func wait_shot(g: Dictionary, left: float) -> bool:
	for i in 240:
		tick(g)
		for s: Dictionary in g.sim.state.shots:
			if int(s.cid) == 0:
				var k: Dictionary = Attacks.SHOTS[s.kind]
				if (Vector2(s.x, s.y).distance_to(g.f.pos) - Fighter.RADIUS - float(k.rad)) / float(k.spd) <= left:
					return true
	return false


func lead_use() -> void:
	for m: String in ALL:
		var l: Dictionary = Specials.LEADERS[m]
		var who := Specials.carrier(m)
		var a: Dictionary = Attacks.MOVES[l.move]
		ok(a.windup >= 1.0, "the %s winds up for %.2f s" % [who, a.windup])
		var g := game()
		var real: int = g.sim.foes.spawn(l.foe, Vector2(90, 90), 0)
		var plain: float = g.sim.state.foes[real].hp
		g.sim.foes.make_leader(real, m)
		var tough: float = g.sim.state.foes[real].hp
		g.sim.state.foes.erase(real)
		var fid := leader(g, m, Vector2(56, 50))
		var f: Dictionary = g.sim.state.foes[fid]
		ok(int(f.elite) == 1 and f.lead == m and f.traits == [l.trait] and f.hp > 0.0, "the %s is an elite that carries %s. A plain %s has %d health, this one %d" % [who, Specials.title(m), l.foe, roundi(plain), roundi(tough)])
		begin(g, fid, m)
		run(g, a.windup + 2.4)
		ok(g.f.hp < g.f.max_hp and g.hurt >= 1, "standing still you are hit: %.0f of %.0f left" % [g.f.hp, g.f.max_hp])
		# rolled
		g = game()
		fid = leader(g, m, Vector2(56, 50))
		begin(g, fid, m)
		var came := wait_shot(g, 0.06)
		tick(g, {"roll_hit": true, "move": Vector2.RIGHT})
		run(g, 0.45, {"move": Vector2.RIGHT})
		ok(came and is_equal_approx(g.f.hp, g.f.max_hp), "a roll carries you through it")
		# parried
		g = game()
		fid = leader(g, m, Vector2(56, 50))
		begin(g, fid, m)
		came = wait_shot(g, 0.05)
		tick(g, {"guard": true, "guard_hit": true, "aim": Vector2(56, 50)})
		run(g, 0.25, {"guard": true, "aim": Vector2(56, 50)})
		var parried: Array = g.ev.filter(func(e: Dictionary) -> bool: return e.kind == "parry" or e.get("perfect", false))
		ok(came and is_equal_approx(g.f.hp, g.f.max_hp) and not parried.is_empty() and g.f.built >= 1.0, "a perfect parry holds it and gives a level of power")
	# Ricochet: it turns round once
	var g := game()
	var fid := leader(g, "ricochet", Vector2(58, 50))
	begin(g, fid, "ricochet")
	wait_shot(g, 0.06)
	tick(g, {"roll_hit": true, "move": Vector2.UP})
	run(g, 2.6)
	ok(moves(g, "skip").size() == 1, "the Middleman's shot turns round once when it missed, and no more")
	# Sticky: it lies, then bursts. A roll carries you through the burst
	for safe in [false, true]:
		g = game()
		fid = leader(g, "sticky", Vector2(56, 50))
		g.sim.state.zones.append({"kind": "stuck", "n": 1, "x": 50.0, "y": 50.5, "r": Attacks.STUCK.r, "left": 0.5, "dmg": Attacks.STUCK.dmg, "fid": fid, "foe": true})
		run(g, 0.42)
		if safe:
			tick(g, {"roll_hit": true, "move": Vector2.RIGHT})
		run(g, 0.4)
		ok((g.f.hp < g.f.max_hp) != safe, "the charge on the ground: %s" % ("a roll through the burst is safe" if safe else "it bursts and hurts whoever stays"))
	# by itself, with its own mind
	for m: String in ALL:
		g = game()
		var id: int = g.sim.foes.spawn(Specials.LEADERS[m].foe, Vector2(57, 50), 0)
		g.sim.foes.make_leader(id, m)
		var used := false
		for i in 60 * 30:
			g.f.hp = g.f.max_hp
			tick(g)
			used = used or String(g.sim.state.foes[id].get("atk", {}).get("name", "")) == String(Specials.LEADERS[m].move)
			if used:
				break
		ok(used, "left alone with you, the %s uses its move" % Specials.carrier(m))


# ---------------------------------------------------------------- the real game: packs, prizes, slots, saves

func world(klasses := ["blade"]) -> Dictionary:
	var sim := Sim.new(7)
	sim.set_mode("together")
	var cid := sim.add_company("Acme", false, "engineer")
	var pids := []
	for k: String in klasses:
		var pid := sim.add_player(cid, "P%d" % pids.size(), "engineer", k)
		pids.append(pid)
		var f := Fighter.new(pid, Sim.look(sim.state, pid))
		f.pos = sim.hq_pos(cid) + Vector2(pids.size() * 2.0, 60.0)
		sim.state.fighters[pid] = f.to_net()
	sim.need_foes()
	for i in 3:
		sim.step(1.0 / 30.0)
	sim.state.guide_done = true
	sim.state.companies[cid].brute_met = true
	sim.drain_events()
	return {"sim": sim, "cid": cid, "pids": pids}


## Calls a pack and gives its hunt record. The pack is taken away again
func pack(w: Dictionary) -> Dictionary:
	var sim: Sim = w.sim
	var h: Dictionary = sim.hid.get_or_add("hunt", {}).get_or_add(w.cid, {"fids": [], "next": 1e9, "called": -99.0})
	h.called = -99.0
	var why := SimHunt.call_pack(sim, w.cid, w.pids[0])
	if why != "":
		return {"why": why}
	var got: Dictionary = sim.state.hunt[w.cid].duplicate()
	got.fids = h.fids.duplicate()
	return got


func clear(w: Dictionary) -> void:
	w.sim.state.hunt.erase(w.cid)
	w.sim.state.foes.clear()
	w.sim.foes._ai.clear()


func odds() -> void:
	var w := world()
	var with := 0
	var gap := 0
	var most := 0
	var first := {}
	for i in 200:
		var p := pack(w)
		if p.has("why"):
			ok(false, "pack %d came: %s" % [i, p.why])
			return
		gap += 1
		if p.has("lead"):
			with += 1
			first = p if first.is_empty() else first
			first.f = w.sim.state.foes[p.lead_fid].duplicate(true) if not first.has("f") else first.f
			most = maxi(most, gap)
			gap = 0
			if with == 1:
				ok(p.lead == "slash", "alone as a Swordsman the first leader carries your own move")
		clear(w)
	ok(with == 50, "200 packs, %d of them with a leader: one in four" % with)
	ok(most <= 7, "and never more than %d packs from one to the next" % most)
	ok(first.f.lead == first.lead and int(first.f.elite) == 1 and first.f.kind == Specials.LEADERS[first.lead].foe, "the leader stands in its pack as an elite")
	w.sim.drain_events()
	for i in 4:
		var p := pack(w)
		var said: Array = w.sim.drain_events().filter(func(e: Dictionary) -> bool: return e.kind == "hunt" and e.what == "start")
		if p.has("lead"):
			ok(said.size() == 1 and said[0].lead == p.lead and said[0].text.contains(Specials.carrier(p.lead)) and said[0].text.contains(Specials.title(p.lead)), "the news names the leader and its move: %s" % said[0].text)
		clear(w)
	w = world(["blade", "gun"])
	w.sim.state.players[w.pids[0]].moves = ["slash", "sticky"]
	w.sim.state.players[w.pids[1]].moves = ["slash", "sticky"]
	var all := true
	for i in 40:
		var p := pack(w)
		all = all and (not p.has("lead") or p.lead == "ricochet")
		clear(w)
	ok(all, "while one of you lacks a move, leaders carry that one")
	for k in ["guide_done", "brute_met"]:
		w = world()
		if k == "guide_done":
			w.sim.state.guide_done = false
		else:
			w.sim.state.companies[w.cid].erase("brute_met")
		var none := true
		for i in (8 if k == "guide_done" else 1):
			none = none and not pack(w).has("lead")
			clear(w)
		ok(none, "no leader %s" % ("while the guide runs" if k == "guide_done" else "in the first pack after it, the one with the brute"))


func fight(w: Dictionary, move: String, dealt: Dictionary) -> Array:
	var sim: Sim = w.sim
	var id: int = sim.foes.spawn(Specials.LEADERS[move].foe, sim.hq_pos(w.cid) + Vector2(0, 70), 0)
	sim.foes.make_leader(id, move)
	sim.drain_events()
	var hp: float = sim.state.foes[id].hp
	var last := 0
	for pid: int in dealt:
		last = pid
	for pid: int in dealt:
		sim.foes.damage(id, hp * float(dealt[pid]) + (1.0 if pid == last else 0.0), pid, 0.0, "melee")
	return sim.drain_events()


func award() -> void:
	var w := world(["blade", "gun", "blast"])
	var p: Dictionary = w.sim.state.players
	var ev := fight(w, "slash", {w.pids[1]: 0.12, w.pids[2]: 0.06, w.pids[0]: 0.82})
	ok(p[w.pids[0]].moves == ["slash"] and p[w.pids[1]].moves == ["slash"], "whoever did a tenth of the damage gets the move, whatever their class")
	ok(p[w.pids[2]].moves == [], "whoever did less does not")
	var won := ev.filter(func(e: Dictionary) -> bool: return e.kind == "special" and e.what == "won")
	ok(won.size() == 2 and won.all(func(e: Dictionary) -> bool: return e.id == "slash" and e.text.contains("Flying slash")), "each of the two is told")
	ok(p[w.pids[0]].move_on == {}, "it is not put on by itself")
	var cash: float = w.sim.state.companies[w.cid].cash
	ev = fight(w, "slash", {w.pids[0]: 1.0})
	ok(p[w.pids[0]].moves == ["slash"] and ev.filter(func(e: Dictionary) -> bool: return e.kind == "special").is_empty(), "a second win gives no move")
	ok(w.sim.state.companies[w.cid].cash > cash, "it still pays cash")
	ok(ev.filter(func(e: Dictionary) -> bool: return e.kind == "item").is_empty(), "and no found weapon either")
	fight(w, "slash", {w.pids[2]: 1.0})
	ok(p[w.pids[2]].moves == ["slash"], "the one who missed out gets it from the next one they beat")


func slots() -> void:
	var w := world(["blast"])
	var sim: Sim = w.sim
	var pid: int = w.pids[0]
	var p: Dictionary = sim.state.players[pid]
	var home := sim.hq_pos(w.cid)
	var stand := func(at: Vector2) -> void:
		sim.state.fighters[pid].x = at.x
		sim.state.fighters[pid].y = at.y
	stand.call(home + Vector2(0, 3))
	ok(sim.command(pid, "special_set", {"on": "sabre", "id": "sticky"}) != "" and p.move_on == {}, "an unowned move cannot be put on: %s" % sim.command(pid, "special_set", {"on": "sabre", "id": "sticky"}))
	fight(w, "sticky", {pid: 1.0})
	stand.call(home + Vector2(0, 90))
	ok(sim.command(pid, "special_set", {"on": "sabre", "id": "sticky"}) == SimHunt.SLOT_FAR, "nor far from headquarters")
	stand.call(home + Vector2(0, 3))
	ok(sim.command(pid, "special_set", {"on": "sabre", "id": "sticky"}) == "" and p.move_on == {"sabre": "sticky"} and Specials.on(p, "sabre") == "sticky", "at headquarters it goes on, for free")
	ok(sim.command(pid, "special_set", {"on": "nothing", "id": "sticky"}) != "" and sim.command(pid, "special_set", {"on": "sabre", "id": "junk"}) != "" and sim.command(pid, "special_set", {}) != "" and sim.command(pid, "special_set", {"on": 5, "id": []}) != "", "junk is refused")
	ok(sim.command(pid, "special_set", {"on": "pistol", "id": "sticky"}) == "" and p.move_on.size() == 2, "each weapon and each gun has a slot of its own")
	ok(sim.command(pid, "special_set", {"on": "sabre", "id": "line"}) == "" and p.move_on == {"pistol": "sticky"}, "the line of light goes back on")


func saves() -> void:
	var w := world(["gun"])
	var pid: int = w.pids[0]
	fight(w, "ricochet", {pid: 1.0})
	w.sim.state.players[pid].move_on["pistol"] = "ricochet"
	for i in 5:
		pack(w)
		clear(w)
	var raw: Dictionary = JSON.parse_string(JSON.stringify(w.sim.to_save()))
	var back := Sim.new(1)
	ok(back.from_save(raw) and back.state.players[pid].moves == ["ricochet"] and Specials.on(back.state.players[pid], "pistol") == "ricochet", "the moves and the slots are saved")
	ok(back.hid.get("hunt_lead", {}) == w.sim.hid.hunt_lead, "and so is where the leaders' turn is")
	var plain := Sim.new(1)
	plain.from_save(raw)
	for q: int in plain.state.players:      # as a game of 5.8 would have written it
		plain.state.players[q].erase("moves")
		plain.state.players[q].erase("move_on")
	plain.hid.erase("hunt_lead")
	var before: Dictionary = JSON.parse_string(JSON.stringify(plain.to_save()))
	var opened := Sim.new(1)
	ok(opened.from_save(before) and opened.state.players[pid].moves == [] and opened.state.players[pid].move_on == {} and Specials.on(opened.state.players[pid], "pistol") == "beam", "a save from before opens with the first moves only")
	var f := Fighter.new(pid, Sim.look(opened.state, pid))
	ok(f.special() in ["line", "beam"], "and so does its fighter")


# ---------------------------------------------------------------- texts and signs

func words() -> void:
	var font := UiSkin.font()
	var lines := []
	for m: String in ALL:
		lines.append("%s leads a pack. It carries %s" % [Specials.carrier(m), Specials.title(m)])
		lines.append("%s is yours. Put it on at headquarters" % Specials.title(m))
	for m: String in Specials.MOVES:
		lines.append(String(Specials.MOVES[m].about))
	lines.append(SimHunt.SLOT_FAR)
	for s: String in lines:
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		ok(w <= SAY_WIDE and not s.contains(" - ") and not s.contains("\u2014"), "%d px: %s" % [roundi(w), s])
	ok(UiHud.pack_lines({"lead": "slash", "pay": 120.0, "left": 3}, 34.4)[1] == "Carries Flying slash, 34 m", "the marker says what the leader carries: %s" % [UiHud.pack_lines({"lead": "slash", "pay": 120.0, "left": 3}, 34.4)])
	ok(UiHud.pack_lines({"pay": 120.0, "left": 3}, 34.4)[1] == "3 left, 34 m", "a plain pack's marker is as before")
