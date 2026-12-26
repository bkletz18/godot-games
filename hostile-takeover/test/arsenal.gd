extends "res://test/new_classes.gd"
## 6.2: four main weapons, four for the second hand and four spells for every class; the main weapon that shoots reloads out of nothing;
## and an old save gets the spells of its class.
## XDG_DATA_HOME=/tmp/arsenal-test godot --headless --path . -s test/arsenal.gd

const FAR := Vector2(54, 50)


func _main() -> void:
	guns()
	reloads()
	spells()
	kept()
	print("arsenal: ", "all fine" if bad == 0 else "%d wrong" % bad)
	quit(1 if bad else 0)


func guns() -> void:
	print("-- what the newer guns do by themselves")
	var g := game("blast", {"gun": "flamer"})
	var x := still(g, "brute", FAR)
	run(g, 0.5, {"attack": true, "attack_hit": true, "aim": FAR})
	ok(g.sim.state.foes[x].get("burn", 0.0) > 0.0, "the Fire sale sets fire")
	g = game("medic", {"gun": "sprayer"})
	x = still(g, "brute", FAR)
	run(g, 0.6, {"attack": true, "attack_hit": true, "aim": FAR})
	ok(g.sim.state.foes[x].slow > 0.0, "the Ether sprayer slows")
	g = game("mage", {"gun": "storm"})
	x = still(g, "brute", FAR)
	var y := still(g, "brute", Vector2(56, 53))
	var z := still(g, "brute", Vector2(58, 50))
	tick(g, {"attack": true, "attack_hit": true, "aim": FAR})
	run(g, 0.7, {"aim": FAR})
	ok(lost(g, x) > 0.0 and lost(g, y) > 0.0 and lost(g, z) > 0.0 and g.ev.filter(func(e: Dictionary) -> bool: return e.kind == "shoot").size() == 1, "one bolt of the Storm staff hits three")
	g = game("mage", {"gun": "wand"})
	x = still(g, "crawler", Vector2(58, 52.5))
	tick(g, {"attack": true, "attack_hit": true, "aim": Vector2(58, 51)})
	run(g, 0.8, {"aim": Vector2(58, 51)})
	ok(lost(g, x) > 0.0, "a spark of the wand turns towards a near miss")
	g = game("blast", {"gun": "cluster"})
	x = still(g, "brute", FAR)
	tick(g, {"attack": true, "attack_hit": true, "aim": FAR})
	run(g, 0.7, {"aim": FAR})
	ok(said(g, "boom").size() == 3, "the Mass layoff bursts three times")


func reloads() -> void:
	print("-- the main weapon needs no ammo")
	for f: String in Gear.FAMILIES:
		var shoots := Gear.main_hand(f) == "gun"
		var p := {"klass": f, "stock": {"ammo": 0}, "kit": []}
		ok((SimSiege.ammo_for({"mode": "versus", "companies": {1: p}, "players": {1: p}}, 1) > 0) == shoots, "%s, no ammo in storage: %s" % [Gear.FAMILIES[f].title, "reloads all the same" if shoots else "cannot reload"])
		var g := game(f, {"klass": f, "gun": {"blade": "returner", "engineer": "rivet"}.get(f, Gear.STARTERS[f].gun), "stock": {"ammo": 5}})      # 6.3: a magic item there needs no ammo at all, see test/own.gd
		g.f.mag = 0
		g.sim.foes.mags[1] = {"gun": g.f.gun, "n": 0, "t": 0.0}
		tick(g, {"reload_hit": true})
		run(g, 2.5)
		ok(g.c.stock.ammo == (5 if shoots else 0) and int(g.sim.foes.mags[1].n) == (g.f.mag_max if shoots else 5), "   and the host counts the same: %d in it, %d left" % [g.sim.foes.mags[1].n, g.c.stock.ammo])


## One cast of the first key, straight at that spot
func cast(id: String, f: String, aim := FAR, seconds := 1.0, foes: Array = [FAR]) -> Dictionary:
	var g := game(f, {"klass": f, "spells": [id, "", "", ""], "known_spells": [id], "weapon": Gear.STARTERS[f].weapon, "gun": Gear.STARTERS[f].gun})
	g.ids = foes.map(func(p: Vector2) -> int: return still(g, "brute", p))
	tick(g, {"spell": 1, "aim": aim})
	run(g, seconds, {"aim": aim})
	return g


func spells() -> void:
	print("-- spells")
	for f: String in Gear.FAMILIES:
		var own := Gear.spells_of(f)
		ok(own.size() == 4 and own.filter(func(id: String) -> bool: return int(Gear.SPELLS[id].cost) == 0).size() == 3 and int(Gear.SPELLS[own[3]].cost) > 0, "%s: %s, the last one to learn" % [Gear.FAMILIES[f].title, own.map(func(id: String) -> String: return Gear.SPELLS[id].title)])
	var g := cast("injunction", "blade")
	ok(g.sim.state.foes[g.ids[0]].get("halt", 0.0) > 1.0, "the Injunction holds it")
	bite(g, g.ids[0])
	var hurt: int = g.hurt
	run(g, 0.7)
	ok(g.hurt == hurt, "and it cannot strike meanwhile")
	run(g, 1.5)
	ok(g.sim.state.foes[g.ids[0]].halt <= 0.0, "for 2 seconds")
	g = cast("blades", "blade", FAR, 5.5, [Vector2(52, 50)])
	ok(lost(g, g.ids[0]) > 90.0 and zones(g, "blades").is_empty(), "Fine print cuts for 5 seconds: %.0f" % lost(g, g.ids[0]))
	g = cast("verdict", "blade", FAR, 0.6)
	ok(lost(g, g.ids[0]) == 0.0, "the Final verdict hangs in the air")
	run(g, 0.8)
	ok(lost(g, g.ids[0]) >= 100.0, "then falls: %.0f" % lost(g, g.ids[0]))
	g = cast("coins", "gun", FAR, 0.9, [Vector2(52.5, 50)])
	ok(lost(g, g.ids[0]) > 25.0 and g.sim.state.foes[g.ids[0]].get("pin", 0.0) > 0.0, "coins hurt and pin: %.0f" % lost(g, g.ids[0]))
	g = cast("smoke", "gun")
	ok(g.sim.state.foes[g.ids[0]].get("smoke", 0.0) > 0.0, "smoke lies on it")
	var shots := []
	for id: String in ["bull", "coins"]:
		g = cast(id, "gun", FAR, 0.5, [])
		g.ev.clear()
		still(g, "brute", FAR)
		run(g, 2.0, {"attack": true, "attack_hit": true, "aim": FAR})
		shots.append(said(g, "shot").size())
	ok(shots[0] >= shots[1] + 2, "in the Bull market the host lets through %d shots, otherwise %d" % shots)
	g = cast("crash", "gun", FAR, 3.6)
	ok(lost(g, g.ids[0]) > 70.0, "the Market crash: %.0f" % lost(g, g.ids[0]))
	g = cast("bolt", "blast", FAR, 1.0, [FAR, Vector2(54, 51.5)])
	ok(lost(g, g.ids[0]) > 30.0 and lost(g, g.ids[1]) > 5.0, "the Liquidator's fire bolt bursts")
	g = cast("mines", "blast", FAR, 0.4, [])
	ok(zones(g, "mines").size() == 3, "three mines")
	var x := still(g, "brute", FAR)
	run(g, 0.6)
	ok(lost(g, x) > 30.0 and zones(g, "mines").size() < 3, "go off when something comes near: %.0f" % lost(g, x))
	g = cast("shock", "blast", FAR, 0.0, [Vector2(52, 50)])
	g.pins.clear()
	run(g, 0.5)
	ok(at(g, g.ids[0]).x > 54.0, "the Golden parachute throws it back to %.1f" % at(g, g.ids[0]).x)
	g = cast("coil", "engineer", FAR, 4.0)
	ok(lost(g, g.ids[0]) > 30.0 and g.sim.state.foes[g.ids[0]].get("short", 0.0) > 0.0, "the coil zaps and shorts: %.0f" % lost(g, g.ids[0]))
	g = cast("barrier", "engineer", FAR, 0.5, [])
	Arsenal.add_shot(g.sim.foes, "spit", Vector2(57, 50), PI, 0, 0)
	run(g, 1.2)
	ok(g.sim.state.shots.is_empty() and g.hurt == 0, "the Firewall stops a shot")
	Arsenal.add_shot(g.sim.foes, "spit", Vector2(57, 50), PI, 0, 0)
	run(g, 5.0)
	Arsenal.add_shot(g.sim.foes, "spit", Vector2(57, 50), PI, 0, 0)
	run(g, 1.2)
	ok(g.hurt == 1, "until it is gone")
	g = cast("transfuse", "medic", FAR, 0.0)
	g.f.hp = 40.0
	run(g, 0.5)
	told(g, g.f)
	ok(lost(g, g.ids[0]) >= 30.0 and g.f.hp > 45.0, "the Transfusion hurts for %.0f and heals to %.0f" % [lost(g, g.ids[0]), g.f.hp])
	g = cast("ward", "medic", FAR, 0.0, [])
	var m := mate(g, Vector2(47, 50))
	run(g, 0.5)
	told(g, m)
	ok(g.f.shield >= 39.0 and m.shield >= 29.0, "a Medic's Ward covers a friend")
	g = cast("quarantine", "medic", FAR, 2.0)
	ok(lost(g, g.ids[0]) > 20.0 and g.sim.state.foes[g.ids[0]].get("dose", 0.0) > 0.0, "Quarantine hurts and doses")
	g = cast("orb", "mage", Vector2(60, 50), 3.0)
	ok(lost(g, g.ids[0]) > 30.0 and zones(g, "orb")[0].x > 56.0 and not said(g, "kit", "freeze").is_empty(), "the orb rolls on, hurts and freezes: %.0f" % lost(g, g.ids[0]))
	g = cast("blizzard", "mage", FAR, 3.0)
	ok(lost(g, g.ids[0]) > 35.0 and g.sim.state.foes[g.ids[0]].slow > 0.0, "the Blizzard hurts and slows: %.0f" % lost(g, g.ids[0]))
	g = cast("meteor", "medic", FAR, 1.6)
	ok(lost(g, g.ids[0]) == 0.0 and zones(g, "meteor").is_empty(), "a Medic can't cast the Liquidator's Meteor")


func kept() -> void:
	print("-- a real game")
	var sim := Sim.new(3)
	sim.set_mode("together")
	var cid := sim.add_company("Acme", false, "")
	var pid := sim.add_player(cid, "Ann", "", "mage")
	var c: Dictionary = sim.state.companies[cid]
	var p: Dictionary = sim.state.players[pid]
	ok(p.spells == ["frost", "lance", "orb", ""] and p.gun == "wand" and p.weapon == "globe", "a new Mage: %s, %s and %s" % [p.spells, p.gun, p.weapon])
	c.cash = 20000.0
	c.stock["crystal"] = 100
	ok(sim.command(pid, "spell_learn", {"id": "meteor"}) != "" and sim.command(pid, "spell_learn", {"id": "blizzard"}) == Town.ONLY, "learns neither the Meteor nor the Blizzard: that one comes from a quest in the town")
	c.known_spells.append("blizzard")      # as that quest does
	p.spells[3] = "blizzard"
	ok(sim.command(pid, "spell_set", {"slot": 0, "id": "bolt"}) != "" and sim.command(pid, "spell_set", {"slot": 0, "id": "blizzard"}) == "" and p.spells == ["blizzard", "lance", "orb", "frost"], "keys can be changed among its own")
	ok(Gear.change(p, c, "medic") == "" and p.spells == ["heal", "ward", "transfuse", ""] and p.gun == "dart", "a change of class changes them: %s" % [p.spells])
	p.spells = ["bolt", "frost", "chain", "heal"]
	c.known_spells = ["bolt", "frost", "chain", "heal", "lance", "ward"]
	var cash: float = c.cash
	var again := Sim.new(1)
	ok(again.from_save(sim.to_save()), "an older save loads")
	p = again.state.players[pid]
	ok(p.spells == ["heal", "ward", "transfuse", ""] and is_equal_approx(again.state.companies[cid].cash, cash + 3400.0), "with the spells of its class, and what it paid for two of them")
