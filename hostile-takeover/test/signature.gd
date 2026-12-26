extends "res://test/own.gd"
## 6.3: the signature ability of every weapon (data/signature.gd). A fight with each at rank 0, 1 and 3: does its deed count, does the ability come, how much is it worth.
## Then how ranks are earned in a real game, that they are saved, and who gets the credit.
## XDG_DATA_HOME=/tmp/signature-test godot --headless --path . -s test/signature.gd      (-- only <item>...)

const Signature := preload("res://data/signature.gd")
const ALONE := ["globe", "magnum"]


func _main() -> void:
	var args := OS.get_cmdline_user_args()
	texts()
	if "earning" in args:
		earning()
		quit(1 if bad else 0)
		return
	fights(args.slice(1) if args.size() > 1 else Signature.ALL.keys())
	if args.is_empty():
		earning()
	print("signature: ", "all fine" if bad == 0 else "%d wrong" % bad)
	quit(1 if bad else 0)


func texts() -> void:
	print("-- the table")
	var names := {}
	var missing := items().filter(func(id: String) -> bool: return not Signature.has(id))
	ok(missing.is_empty() and Signature.ALL.size() == items().size(), "every one of %d weapons has one %s" % [items().size(), missing])
	for id: String in Signature.ALL:
		var d: Dictionary = Signature.ALL[id]
		names[d.title] = true
		if d.v.size() != 3 or d.show.size() != 3 or String(d.say).count("%s") != 1 or d.task == "" or d.twist == "" or int(d.deed[1]) <= 0 or Signature.say(id, 1) == Signature.say(id, 3):
			ok(false, "%s is not complete" % id)
	ok(names.size() == Signature.ALL.size(), "no two have the same name")


## The same fight with this rank: [damage done, abilities seen, deeds counted, kills]
func fight(id: String, rank: int) -> Array:
	var rocks := []
	if id == "spiker":
		rocks = [Vector2i(28, 24), Vector2i(28, 25), Vector2i(28, 26)]
	var g := holds(id, {"mastery": {id: [rank, 0]}, "stock": {"ammo": 9999}}, rocks)
	var big := [still(g, "brute", NEAR, 90000.0), still(g, "brute", Vector2(53.6, 51.4), 90000.0), still(g, "brute", Vector2(53.6, 48.6), 90000.0)]
	if id == "spear":
		g.sim.state.foes[big[0]].x = 53.7
	if id == "rail":                     # everybody in line
		for i in 3:
			g.pins[big[i]] = Vector2(53.0 + i * 1.4, 50)
	var small := []
	var kills := 0
	for round_ in 6:
		small = small.filter(func(x: int) -> bool: return g.sim.state.foes.has(x) and g.sim.state.foes[x].hp > 0.0)
		while small.size() < 3:
			var x := still(g, "crawler", Vector2(52.6 + 0.7 * small.size(), 50.0 + [0.9, -0.9, 0.3][small.size()]), 30.0)
			small.append(x)
			kills += 1
		if id == "scales":
			for x: int in big + small:
				g.sim.foes.mv.own.owe.get_or_add(1, {})[x] = 20.0
		if id == "rivet":
			for x: int in big:
				Arsenal.Own.cling(g.sim.foes, x, id, 14.0, 5.0, 10.0)
		var aim: Vector2 = [NEAR, Vector2(53.6, 51.4), Vector2(53.6, 48.6)][round_ % 3] if id in ["scales", "contract", "watch"] else Vector2(53.6, 50.0) if id == "spear" else NEAR
		for i in 30 if id == "sprayer" else 14:
			g.f.pos = Vector2(50, 50)
			g.f.hp = g.f.max_hp
			g.f.stamina = g.f.max_stamina
			if g.f.mag == 0:
				full(g)
				run(g, 0.5, {"aim": aim})
			if id in ["rivet", "cards"]:
				aim = Vector2(53.6, [51.4, 48.6][(i / 7) % 2])
			if id == "heart":                 # in time with it
				while fposmod(g.sim.foes.t, Arsenal.Own.T.beat) > 0.1:
					run(g, 0.03, {"aim": aim})
			run(g, 0.12, {"attack": true, "attack_hit": true, "aim": aim, "mouse": aim})
		run(g, 0.5, {"aim": aim})
		g.f.pos = Vector2(50, 50)
		if id == "ball":
			for x: int in big:
				g.sim.foes.damage(x, 10.0, 1, 0.0, "gun", {"item": "pistol"})
		g.f._own_rest = {}
		g.sim.foes.mv.own.used.clear()
		if id in ["cannon", "rivet"] and round_ % 2 == 1:
			continue
		heavy(g, aim if id != "cannon" else Vector2(56, 50), 1.5, 2.2 if id == "wrecker" else 0.1)
	run(g, 1.0)
	var sum := 0.0
	for e: Dictionary in g.sim.seen:
		if e.kind == "foe_hit" and e.cid == 1:
			sum += e.n
	return [sum, told_of(g, id, "sig").size(), g.sim.seen.filter(func(e: Dictionary) -> bool: return e.kind == "deed" and e.id == id and e.step == rank).size(), kills - 3]


func fights(ids: Array) -> void:
	print("-- the same fight without it, with rank 1, mastered")
	for id: String in ids:
		var a := fight(id, 0)
		var b := fight(id, 1)
		var c := fight(id, 3)
		var more: float = (b[0] / maxf(1.0, a[0]) - 1.0) * 100.0
		var most: float = (c[0] / maxf(1.0, a[0]) - 1.0) * 100.0
		ok((a[2] > 0 or id == "spiker") and a[1] == 0 and b[1] > 0 and c[1] > 0 and most < 130.0, "%-10s %5.0f  rank 1 %+4.0f%%  mastered %+4.0f%%   seen %d and %d, deeds %d of %d, kills %d" % [id, a[0], more, most, b[1], c[1], a[2], Signature.need(id, 0), a[3]])      # nobody is nailed here: they are held where they stand


func earning() -> void:
	print("-- earning it")
	var sim := Sim.new(3)
	sim.set_mode("together")
	var cid := sim.add_company("Acme", false, "")
	var pid := sim.add_player(cid, "Ann", "", "blade")
	var other := sim.add_player(cid, "Bo", "", "blade")
	var p: Dictionary = sim.state.players[pid]
	var say := func(step: int, n := 1, id := "sabre") -> void: sim.emit_event({"kind": "deed", "pid": pid, "id": id, "step": step, "n": n})
	for i in 19:
		say.call(0)
	say.call(1, 500)
	ok(Signature.book(p, "sabre") == [0, 19] and Signature.rank(Sim.look(sim.state, pid), "sabre") == 0, "19 of 20, and a later step does not count yet")
	say.call(0)
	ok(Signature.book(p, "sabre") == [1, 0] and Signature.rank(Sim.look(sim.state, pid), "sabre") == 1, "the 20th: rank 1")
	var ev := sim.drain_events()
	ok(ev.filter(func(e: Dictionary) -> bool: return e.kind == "mastery" and e.pid == pid and e.rank == 1).size() == 1 and not ev.any(func(e: Dictionary) -> bool: return e.kind == "deed"), "everybody hears of the rank, nobody of each deed")
	for i in Signature.KILLS:
		say.call(1)
	say.call(2)
	say.call(2)
	ok(Signature.book(p, "sabre") == [2, 2], "rank 2 after %d kills, and two elites" % Signature.KILLS)
	say.call(2, 3)
	say.call(2, 3)
	ok(Signature.book(p, "sabre") == [3, 0] and not sim.state.players[other].has("mastery"), "a boss: mastered. The friend has to do it alone")
	var again := Sim.new(1)
	ok(again.from_save(JSON.parse_string(JSON.stringify(sim.to_save()))) and Signature.rank(Sim.look(again.state, pid), "sabre") == 3, "and it is saved")
	p["mastery"] = {"sabre": "x", "edge": [9, -4], "pipe": [1]}
	ok(Signature.book(p, "sabre") == [0, 0] and Signature.book(p, "edge") == [3, 0] and Signature.book(p, "pipe") == [0, 0] and Signature.book({"mastery": 4}, "pipe") == [0, 0], "nonsense in a save does no harm")
	sim.hid["practice"] = true
	say.call(0, 50, "spear")
	ok(Signature.book(p, "spear") == [0, 0], "practice does not count")
	print("-- kills, elites and bosses")
	var g := holds("sabre", {"mastery": {"sabre": [2, 0]}})
	var count := func() -> int: return g.sim.seen.filter(func(e: Dictionary) -> bool: return e.kind == "deed" and e.step == 2).reduce(func(n: int, e: Dictionary) -> int: return n + int(e.n), 0)
	var x := still(g, "crawler", NEAR, 50.0)
	g.sim.foes.damage(x, 999.0, 1, 0.0, "melee")
	ok(count.call() == 0, "a crawler is no elite")
	x = still(g, "brute", NEAR, 50.0)
	g.sim.state.foes[x]["elite"] = 1
	g.sim.foes.damage(x, 999.0, 1, 0.0, "melee")
	ok(count.call() == 1, "an elite counts one")
	x = still(g, "warden", NEAR, 9000.0)
	for i in 60:
		if g.sim.state.foes[x].hp <= 0.0:
			break
		run(g, 0.5)
		g.sim.state.foes[x].act = "idle"
		g.sim.foes.damage(x, 2000.0, 1, 0.0, "melee")
	ok(g.sim.state.foes[x].hp <= 0.0 and count.call() == 4, "the Warden counts three: %d (%.0f health left)" % [count.call(), g.sim.state.foes[x].hp])
	g = holds("sabre", {"mastery": {"sabre": [1, 0]}})
	x = still(g, "crawler", NEAR, 60.0)
	g.sim.foes.damage(x, 10.0, 1, 0.0, "melee")
	g.sim.foes.damage(x, 999.0, 1, 0.0, "spell")
	ok(not g.sim.seen.any(func(e: Dictionary) -> bool: return e.kind == "deed"), "what falls to a spell is no kill for the sabre")
