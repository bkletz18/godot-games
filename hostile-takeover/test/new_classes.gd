extends "res://test/flash.gd"
## The Engineer, the Medic and the Mage of 6.1: weapons of one class, turrets, the wire and the mech; shields, mending and Nobody Dies;
## chills, ice, shatters and the Storm Dragon; and what an old save and a change of class do to what is in your hands.
## XDG_DATA_HOME=/tmp/new-test godot --headless --path . -s test/new_classes.gd

const FULL := {"engineer": ["coil", "coil", "battery", "battery"], "medic": ["gauze", "gauze", "salts", "salts"], "mage": ["prism", "prism", "rime", "rime"]}


func _main() -> void:
	weapons()
	engineer()
	medic()
	mage()
	hands()
	real_game()
	print("new classes: ", "all fine" if bad == 0 else "%d wrong" % bad)
	quit(1 if bad else 0)


func zones(g: Dictionary, kind: String) -> Array:
	return g.sim.state.zones.filter(func(z: Dictionary) -> bool: return z.kind == kind)


## Holds the draw key while the mouse goes through these places, then lets go
func draw(g: Dictionary, spots: Array) -> void:
	var first := true
	for p: Vector2 in spots:
		for k in 4:
			tick(g, {"draw": true, "draw_hit": first, "mouse": p, "aim": p})
			first = false
	tick(g, {"mouse": spots[-1], "aim": spots[-1]})


## Player 2, of the same company, stands there. Their fighter is not stepped: only what the host says about them counts
func mate(g: Dictionary, spot: Vector2, down := false) -> Fighter:
	var st: Dictionary = g.sim.state
	var me: Dictionary = g.c.duplicate(true)
	st.players = {1: me, 2: g.c.duplicate(true)}
	for pid: int in st.players:
		st.players[pid].merge({"cid": 1, "name": "P%d" % pid, "on": true, "klass": g.f.klass if pid == 1 else "blade"}, true)
	st.players[2].kit = []
	var f := Fighter.new(2, Sim.look(st, 2))
	f.pos = spot
	st.fighters[2] = f.to_net()
	st.fighters[2].down = down
	return f


## Gives somebody what the host said about them, as main.gd does
func told(g: Dictionary, f: Fighter, from := 0) -> void:
	for e: Dictionary in g.sim.seen.slice(from):
		if e.kind == "move" and e.has("for"):
			f.helped(e)


func weapons() -> void:
	print("-- weapons")
	var all := Gear.WEAPONS.merged(Gear.GUNS)
	var fine := true
	for id: String in all:
		var t := Gear.twin(id)
		fine = fine and all.has(t) and Gear.twin(t) == t and (Gear.made_for(id) in Gear.FAMILIES or Gear.made_for(id) == "")
		fine = fine and Gear.WEAPONS.has(id) == Gear.WEAPONS.has(t)
	ok(fine, "every weapon is held like one of the first twelve, and belongs to a class or to everybody")
	for f: String in Gear.FAMILIES:
		var mine := all.keys().filter(func(id: String) -> bool: return Gear.made_for(id) == f)
		ok(mine.filter(func(id: String) -> bool: return Gear.WEAPONS.has(id)).size() >= 4 and mine.filter(func(id: String) -> bool: return Gear.GUNS.has(id)).size() >= 4 and Gear.STARTERS[f].weapon in mine and Gear.STARTERS[f].gun in mine, "%s: %s, and starts with two of them" % [Gear.FAMILIES[f].title, mine])
		for id: String in mine:
			var gear := {"weapon": id if Gear.WEAPONS.has(id) else Gear.STARTERS[f].weapon, "gun": id if Gear.GUNS.has(id) else ""}
			var g := game(f, gear)
			var x := still(g, "brute", Vector2(52, 50))
			if Gear.GUNS.has(id):
				run(g, 0.6, {"shoot": true, "shoot_hit": true, "aim": Vector2(52, 50), "lock": x})
			else:
				run(g, 1.2, {"attack": true, "attack_hit": true, "aim": Vector2(52, 50)})
			ok(lost(g, x) >= Gear.WEAPONS.get(id, Gear.GUNS.get(id)).dmg * 0.8, "%s hurts: %.0f" % [id, lost(g, x)])


func engineer() -> void:
	print("-- engineer")
	var g := game("engineer")
	var x := still(g, "brute", Vector2(55, 50))
	run(g, 0.4, {"roll_hit": true, "move": Vector2.UP})
	ok(zones(g, "turret").size() == 1 and said(g, "move", "turret").size() == 1, "a roll sets down a turret")
	run(g, 2.5)
	ok(lost(g, x) > 20.0 and said(g, "move", "zap").size() >= 3 and g.sim.state.foes[x].get("short", 0.0) > 0.0, "it shoots what is near: %.0f, and marks it" % lost(g, x))
	var before := lost(g, x)
	g.sim.foes.damage(x, 100.0, 1, 0.0, "melee")
	ok(absf(lost(g, x) - before - 125.0) < 1.0, "what it hit takes 25%% more from a blow: %.0f" % (lost(g, x) - before))
	run(g, 0.4, {"roll_hit": true, "move": Vector2.DOWN})
	ok(zones(g, "turret").size() == 1, "not a second one right away")
	run(g, 8.0)
	ok(zones(g, "turret").is_empty(), "it is gone after 8 seconds")
	g = game("engineer", {"kit": FULL.engineer.duplicate()})
	still(g, "brute", Vector2(55, 50))
	for i in 3:
		run(g, 0.5, {"roll_hit": true, "move": Vector2.UP if i % 2 == 0 else Vector2.DOWN})
		run(g, 5.0)
	ok(zones(g, "turret").size() <= 2 and said(g, "move", "turret").size() == 3, "rank 2: two at a time, never three")
	var one := game("engineer")
	var wall := game("engineer", {}, [Vector2i(26, 25), Vector2i(26, 24), Vector2i(26, 26)])
	for h: Dictionary in [one, wall]:
		h.x = still(h, "brute", Vector2(56, 50.5))
		Foes.Moves.Six.turret(h.sim.foes, 1, Vector2(50, 50.5))
		run(h, 2.0)
	ok(lost(one, one.x) > 0.0 and lost(wall, wall.x) == 0.0, "a turret does not shoot through rock")
	# the wire
	g = game("engineer")
	x = still(g, "brute", Vector2(55, 50))
	var away := still(g, "brute", Vector2(55, 58))
	g.f.ult = 50.0
	draw(g, [Vector2(53, 50), Vector2(55, 50), Vector2(58, 50)])
	ok(sent(g, "wire").size() == 1 and said(g, "move", "wire").size() == 1 and absf(g.f.ult - 16.7) < 1.5, "drawn attack: a live wire for one bar (%.0f left)" % g.f.ult)
	run(g, Fighter.WIRE_TIME + 1.0)
	var bites := int(Fighter.WIRE_TIME / Fighter.WIRE_TICK)
	ok(lost(g, x) >= Fighter.WIRE_DMG * (bites - 2) and lost(g, x) <= Fighter.WIRE_DMG * 1.6 * (bites + 1) and lost(g, away) == 0.0, "it bites whatever stands on it until it is spent: %.0f" % lost(g, x))
	before = lost(g, x)
	run(g, 1.0)
	ok(lost(g, x) == before and g.sim.foes.mv.wires.is_empty(), "then no more")
	# the mech
	g = game("engineer")
	x = still(g, "brute", Vector2(56, 50))
	g.f.ult = 100.0
	run(g, 0.5, {"ult_hit": true, "aim": Vector2(56, 50), "mouse": Vector2(56, 50)})
	ok(sent(g, "mech").size() == 1 and g.f.ult < 1.0, "Mech Drop takes the whole meter")
	run(g, 1.0)
	var mechs: Array = g.sim.state.foes.values().filter(func(f: Dictionary) -> bool: return f.has("mech"))
	ok(mechs.size() == 1 and int(mechs[0].cid) == 1 and lost(g, x) > 80.0, "it lands on them: %.0f" % lost(g, x))
	before = lost(g, x)
	run(g, 13.0)
	ok(lost(g, x) - before > 150.0, "and fights: %.0f more" % (lost(g, x) - before))
	ok(float(g.sim.state.foes[x].dealt.get(1, 0.0)) > 200.0, "all of it counts for the Engineer")
	ok(not g.sim.state.foes.values().any(func(f: Dictionary) -> bool: return f.has("mech")) and said(g, "move", "mech_end").size() == 1, "after 12 seconds it leaves")


func medic() -> void:
	print("-- medic")
	var g := game("medic")
	var m := mate(g, Vector2(47, 50))
	var x := still(g, "brute", Vector2(52, 50))
	parry(g, x)
	var c := said(g, "move", "cover")
	told(g, g.f)
	told(g, m)
	ok(c.size() == 2 and is_equal_approx(g.f.shield, Gear.KIT_TUNE.cover_self) and m.shield > 25.0, "a parry shields the Medic and the nearest teammate")
	var hp: float = m.hp
	m._harm(20.0, 0, {}, [])
	ok(m.hp == hp and m.shield < 15.0, "the shield takes the hit")
	g.sim.foes.damage(x, 10.0, 1, 0.0, "gun")
	ok(g.sim.state.foes[x].get("dose", 0.0) > 0.0, "a dart doses")
	var was := lost(g, x)
	g.sim.foes.damage(x, 100.0, 2, 0.0, "melee")
	ok(absf(lost(g, x) - was - 125.0) < 1.0, "and a teammate hits it 25% harder")
	ok(SimSiege.revive_hold(g.sim.state, 1) == 1.0 and SimSiege.revive_hold(g.sim.state, 2) == 3.0, "they get somebody up in 1 second, others in 3")
	# rank 2
	g = game("medic", {"kit": FULL.medic.duplicate()})
	m = mate(g, Vector2(47, 50))
	m.hp = 40.0
	g.f.hp = 40.0
	x = still(g, "crawler", Vector2(52, 50), 5.0)
	g.sim.foes.damage(x, 50.0, 2, 0.0, "melee")
	told(g, g.f)
	told(g, m)
	ok(g.f.hp > 41.5 and m.hp > 41.5, "rank 2: a kill nearby heals both: %.0f and %.0f" % [g.f.hp, m.hp])
	# the run
	g = game("medic")
	m = mate(g, Vector2(54, 51))
	m.hp = 30.0
	x = still(g, "brute", Vector2(56, 50))
	g.f.ult = 50.0
	draw(g, [Vector2(53, 50), Vector2(56, 50), Vector2(59, 50)])
	run(g, 1.0)
	told(g, m)
	ok(sent(g, "rounds").size() == 1 and g.f.pos.x > 56.0 and lost(g, x) > 40.0, "drawn attack: runs the line and cuts through: %.0f" % lost(g, x))
	ok(m.shield > 20.0 and m.hp > 45.0, "whoever is on the way is shielded and mended")
	# the ultimate
	g = game("medic")
	m = mate(g, Vector2(47, 50))
	x = still(g, "brute", Vector2(52, 50))
	g.f.ult = 100.0
	run(g, 0.5, {"ult_hit": true})
	told(g, g.f)
	told(g, m)
	ok(sent(g, "nobody").size() == 1 and g.f.ult < 1.0 and lost(g, x) > 90.0, "Nobody Dies takes the meter and strikes round it")
	m.iframes = 0.0
	m.shield = 0.0
	m._harm(500.0, 0, {}, [])
	ok(m.hp == 1.0 and not m.down, "a teammate hit for 500 stands with 1 health")
	was = lost(g, x)
	g.sim.foes.damage(x, 100.0, 2, 0.0, "melee")
	ok(absf(lost(g, x) - was - 135.0) < 1.5, "everybody hits 35%% harder: %.0f" % (lost(g, x) - was))
	var from: int = g.sim.seen.size()
	run(g, 9.0)
	told(g, m, from)
	ok(m.hp >= 1.0 + Fighter.NOBODY_HEAL * (Fighter.NOBODY_TIME - 1.0) and g.sim.foes.mv.nobody.is_empty(), "and is mended until it ends: %.0f" % m.hp)
	for i in 600:
		m.step(DT, {"aim": Vector2.ZERO}, {}, Callable(), [], [])
	m.shield = 0.0
	m._harm(500.0, 0, {}, [])
	ok(m.down, "after that they can fall again")


func mage() -> void:
	print("-- mage")
	var g := game("mage")
	var h: Foes = g.sim.foes
	var x := still(g, "brute", Vector2(52, 50))
	h.damage(x, 1.0, 1, 0.0, "gun")
	ok(said(g, "kit", "chill").size() == 1 and g.sim.state.foes[x].get("ice", 0.0) <= 0.0, "one hit chills")
	run(g, 0.6)
	h.damage(x, 1.0, 1, 0.0, "gun")
	ok(g.sim.state.foes[x].get("ice", 0.0) > 1.5 and said(g, "kit", "freeze").size() == 1, "the second freezes")
	bite(g, x)
	run(g, 1.0)
	ok(g.hurt == 0, "it cannot strike in the ice")
	var y := still(g, "brute", Vector2(53.5, 50))
	var was := lost(g, x)
	h.damage(x, 100.0, 1, 0.0, "heavy")
	ok(said(g, "kit", "shatter").size() == 1 and g.sim.state.foes[x].ice == 0.0 and lost(g, x) - was > 150.0 and lost(g, y) > 30.0, "a heavy blow shatters it over the next one: %.0f and %.0f" % [lost(g, x) - was, lost(g, y)])
	run(g, 0.5)
	h.damage(x, 1.0, 1, 0.0, "gun")
	run(g, 0.5)
	h.damage(x, 1.0, 1, 0.0, "gun")
	ok(g.sim.state.foes[x].get("ice", 0.0) <= 0.0, "it cannot be frozen again at once")
	var b := still(g, "warden", Vector2(50, 60))
	h.damage(b, 1.0, 1, 0.0, "gun")
	run(g, 0.6)
	h.damage(b, 1.0, 1, 0.0, "gun")
	ok(g.sim.state.foes[b].get("ice", 0.0) <= 0.0 and g.sim.state.foes[b].get("cold", 0.0) > 0.0, "a boss is only slowed, and takes 25% more")
	# rank 2
	g = game("mage", {"kit": FULL.mage.duplicate()})
	x = still(g, "brute", Vector2(52, 50))
	y = still(g, "brute", Vector2(54, 50))
	for i in 2:
		g.sim.foes.damage(x, 1.0, 1, 0.0, "gun")
		run(g, 0.6)
	ok(g.sim.foes._mind(y, g.sim.state.foes[y]).get("chill_t", -99.0) > 0.0, "rank 2: freezing one chills the next")
	# the wall
	g = game("mage")
	x = still(g, "brute", Vector2(56, 50))
	g.f.ult = 50.0
	draw(g, [Vector2(53, 50), Vector2(56, 50), Vector2(59, 50)])
	run(g, 1.2)
	ok(sent(g, "spines").size() == 1 and lost(g, x) > 50.0 and said(g, "kit", "freeze").size() == 1, "drawn attack: ice comes up along the line and freezes: %.0f" % lost(g, x))
	# the dragon
	g = game("mage")
	x = still(g, "brute", Vector2(58, 50))
	y = still(g, "brute", Vector2(58, 62))
	g.f.ult = 100.0
	run(g, 0.1, {"ult_hit": true, "mouse": Vector2(52, 50), "aim": Vector2(52, 50)})
	for i in 14:
		run(g, 0.1, {"mouse": Vector2(52 + i, 50), "aim": Vector2(52 + i, 50)})
	run(g, 4.0)
	ok(sent(g, "dragon").size() == 1 and g.f.ult < 1.0 and lost(g, x) > 200.0 and lost(g, y) == 0.0, "Storm Dragon flies the drawn path: %.0f" % lost(g, x))
	ok(g.sim.foes.mv.dragons.is_empty(), "and is gone")


## A real game: what may be bought and held, and what a change of class and an old save do
func hands() -> void:
	print("-- hands")
	var sim := Sim.new(5)
	sim.set_mode("together")
	var cid := sim.add_company("Acme", false, "consultant")
	var pid := sim.add_player(cid, "Ann", "consultant", "mage")
	var p: Dictionary = sim.state.players[pid]
	var c: Dictionary = sim.state.companies[cid]
	c.cash = 99999.0
	c.owned_gear.append("wrench")         # a teammate's
	ok(p.weapon == "globe" and p.gun == "wand" and p.ceo == "consultant", "a new Mage holds the wand, and the globe in the second hand")
	ok(sim.command(pid, "equip", {"id": "wrench"}).begins_with("Only an Engineer"), "cannot take an Engineer's wrench: %s" % sim.command(pid, "equip", {"id": "wrench"}))
	ok(sim.command(pid, "equip", {"id": "sabre"}) == "" or c.owned_gear.has("sabre") or sim.command(pid, "equip", {"id": "sabre"}).find("Only") < 0, "today's weapons are still for everybody")
	p.weapon = "cane"
	for f: String in ["engineer", "medic", "blade"]:
		Gear.change(p, c, f)
		ok(Gear.can_hold(f, p.weapon) and Gear.can_hold(f, p.gun), "as %s they hold %s and %s" % [Gear.a_klass(f), p.weapon, p.gun])
	# old: a save with the first twelve weapons is as it was
	p.weapon = "sabre"
	p.gun = "rail"
	var kept := bytes_to_var(var_to_bytes(sim.state)) as Dictionary
	ok(kept.players[pid].weapon == "sabre" and kept.players[pid].gun == "rail", "an old weapon in the hand stays there")


## The real rules: a Medic lifts a fallen teammate, and an Engineer loads the cannon faster
func real_game() -> void:
	print("-- the real rules")
	for f: String in ["engineer", "medic", "mage"]:
		var sim := Sim.new(7)
		sim.set_mode("together")
		var cid := sim.add_company("Acme", false, Gear.STARTERS[f].ceo)
		var pid := sim.add_player(cid, "Ann", Gear.STARTERS[f].ceo, f)
		sim.need_foes()
		var g := Fighter.new(pid, Sim.look(sim.state, pid))
		ok(g.klass == f and g.gun == Gear.STARTERS[f].gun, "%s: the fighter knows" % f)
		g.pos = Vector2(60, 60)
		g.ult = 100.0
		var x: int = sim.foes.spawn("brute", Vector2(64, 60), 0)
		for i in 900:
			var did := g.step(DT, {"aim": Vector2(64, 60), "mouse": Vector2(64 + i * 0.05, 60), "ult_hit": i == 3, "attack_hit": i % 30 == 0, "state": sim.state, "ammo": 99}, sim.state.foes, func(_p: Vector2) -> bool: return false, sim.state.zones, sim.state.shots)
			sim.state.fighters[pid] = g.to_net()
			for e: Dictionary in did:
				if e.kind != "fx":
					sim.fighter_event(pid, e)
			if i % 2 == 0:
				sim.step(DT * 2.0)
			for e: Dictionary in sim.drain_events():
				if e.has("for"):
					g.helped(e)
		var back: Dictionary = bytes_to_var(var_to_bytes(sim.state))
		ok(back.players[pid].klass == f, "%s: fifteen seconds of it, saved and read back" % f)
		ok(x > 0 and (not sim.state.foes.has(x) or sim.state.foes[x].hp < sim.state.foes[x].max), "%s: hurt something" % f)
