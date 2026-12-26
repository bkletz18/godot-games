extends SceneTree
## A friend who missed time is brought level with the others (sim/catchup.gd).
## godot --headless --path . -s test/catchup.gd

var bad := 0


func ok(yes: bool, what: String) -> void:
	print(("ok    " if yes else "FAIL  ") + what)
	bad += 0 if yes else 1


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	_away()
	_late()
	_lent()
	_saves()
	_floor()
	_boss()
	_points()
	_quests()
	print("catchup: ", "all fine" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)


func _table() -> Sim:
	var sim := Sim.new(7)
	sim.set_mode("together")
	var cid := sim.add_company("Acme", false, "engineer")
	sim.add_player(cid, "Ann", "", "blade")
	sim.add_player(cid, "Bob", "", "gun")
	return sim


func _page(sim: Sim, pid: int) -> Dictionary:
	return SimCatchup.of(sim.state.players[pid]).get("page", {})


func _pick(sim: Sim, pid: int) -> String:
	return sim.command(pid, "catchup", {"do": "pick", "id": SimCatchup.owed(sim.state.players[pid])[0].ids[0]})


func _again(sim: Sim) -> Sim:
	var to := Sim.new(1)
	var d: Variant = JSON.parse_string(JSON.stringify(sim.to_save()))      # as it goes through the file
	ok(to.from_save(d), "the save loads")
	return to


func _home(sim: Sim, pid: int) -> void:
	var f := Fighter.new(pid, Sim.look(sim.state, pid))
	f.pos = sim.hq_pos(1) + Vector2(3, 3)
	sim.state.fighters[pid] = f.to_net()


func _away() -> void:
	var sim := _table()
	var s := sim.state
	var c: Dictionary = s.companies[1]
	var bob: Dictionary = s.players[2]
	ok(_page(sim, 1).is_empty() and _page(sim, 2).is_empty(), "a new game: nobody has missed anything")
	SimCatchup.box(sim, 1, "warden", 3)
	ok(SimCatchup.owed(bob).is_empty() and SimCatchup.owed(s.players[1]).is_empty(), "a box with everybody there: nobody is owed one")
	sim.drop_player(2)
	sim.add_player(1, "Bob", "", "gun")
	ok(_page(sim, 2).is_empty() and SimCatchup.owed(bob).is_empty() and bob.kit.size() == 2, "out for a moment: nothing, not even a page")
	sim.drop_player(2)
	SimCatchup.box(sim, 1, "warden", 3)
	SimCatchup.box(sim, 1, "foreman", 0)
	c.level += 3
	c.bosses += 2
	s.t += 1200.0
	ok(sim.add_player(1, "Bob", "", "gun") == 2 and SimCatchup.owed(bob).size() == 2, "two boxes missed, two picks")
	var ids: Array = SimCatchup.owed(bob)[0].ids
	ok(ids.size() == 2 and ids[0] != ids[1] and ids.all(func(id: String) -> bool: return Boons.BOX[id].tier == 2), "a choice of two, one tier below what the team drew: %s" % [ids])
	var page := _page(sim, 2)
	ok(not page.fresh and int(page.now.level) - int(page.was.level) == 3 and page.now.bosses - page.was.bosses == 2 and is_equal_approx(page.gone, 1200.0), "the page knows what happened: %s" % page)
	ok(sim.command(2, "catchup", {"do": "pick", "id": "signet"}) != "" and sim.command(1, "catchup", {"do": "pick", "id": ids[0]}) != "" and Boons.of(bob).is_empty(), "nothing that was not offered, and not for somebody else")
	ok(_pick(sim, 2) == "" and Boons.has(bob, ids[0]) and SimCatchup.owed(bob).size() == 1, "the pick is theirs")
	ids = SimCatchup.owed(bob)[0].ids
	ok(ids.size() == 2 and ids.all(func(id: String) -> bool: return Boons.BOX[id].tier == 0), "the next box is rolled then. A Basic one gives Basic: %s" % [ids])
	ok(_pick(sim, 2) == "" and SimCatchup.owed(bob).is_empty() and Boons.of(bob).size() == 2, "and then there are none left")
	sim.command(2, "catchup", {"do": "seen"})
	ok(_page(sim, 2).is_empty(), "seen once")
	sim.drop_player(2)
	s.t += 1200.0
	sim.add_player(1, "Bob", "", "gun")
	ok(SimCatchup.owed(bob).is_empty() and Boons.of(bob).size() == 2, "leaving and coming back pays nothing twice")


func _late() -> void:
	var sim := _table()
	var s := sim.state
	SimCatchup.box(sim, 1, "warden", 5)
	SimCatchup.box(sim, 1, "warden", 2)
	s.t += 2000.0
	s.players[1]["town"] = {"on": {}, "done": ["bills"], "has": [], "first": false}
	var cy := sim.add_player(1, "Cy", "", "blade")
	var p: Dictionary = s.players[cy]
	ok(SimCatchup.owed(p).size() == 2 and _page(sim, cy).fresh, "a new friend gets a pick for every box the company ever opened")
	ok(SimCatchup.owed(p)[0].ids.all(func(id: String) -> bool: return Boons.BOX[id].tier == SimCatchup.TOP), "never above Epic: %s" % [SimCatchup.owed(p)[0].ids])
	ok(p.gun != "" or SimCatchup.owed(p)[0].ids.all(func(id: String) -> bool: return Boons.BOX[id].get("for", "") != "gun"), "no gun things without a gun")
	ok(SimCatchup.waived(p, "bills") and not SimCatchup.waived(p, "steel"), "and need not redo the quest a friend finished")
	for id: String in Boons.BOX:
		Boons.give(p, "box", id, 0)
	SimCatchup._choices(sim, p, 3)
	p.catch.owed[0].ids = []
	SimCatchup._roll(sim, p)
	ok(SimCatchup.owed(p).is_empty(), "who has everything is owed nothing")
	# quests while away
	sim.drop_player(2)
	SimCatchup.quest(sim, 1, "steel")
	ok(SimCatchup.waived(s.players[2], "steel") and not SimCatchup.waived(p, "steel"), "a quest finished meanwhile counts for who is away, not for who is here")
	# special moves everybody else has
	SimHunt.teach(sim, 1, "slash", Vector2.ZERO)
	SimHunt.teach(sim, 1, "ricochet", Vector2.ZERO)
	SimHunt.teach(sim, cy, "slash", Vector2.ZERO)
	s.t += 1000.0
	sim.add_player(1, "Bob", "", "gun")
	ok("slash" in s.players[2].moves and not "ricochet" in s.players[2].moves, "a special move everybody else owns comes along, one that only some own does not")


func _lent() -> void:
	var sim := _table()
	var s := sim.state
	var c: Dictionary = s.companies[1]
	var ann: Dictionary = s.players[1]
	var bob: Dictionary = s.players[2]
	ann.kit = ["edge", "guard", "plate", "edge", "guard"]
	sim.drop_player(2)
	s.t += 1000.0
	sim.add_player(1, "Bob", "", "gun")
	ok(Gear.standing(bob).n == 5 and SimCatchup.lent(bob).size() == 3, "lent up to what the other carries: %s, lent %s" % [bob.kit, bob.lent])
	ok(_page(sim, 2).lent.size() == 3, "and the page says so")
	_home(sim, 2)
	var pile := func() -> int:
		return Gear.KIT.keys().reduce(func(n: int, id: String) -> int: return n + int(c.stock.get("k_" + id, 0)), 0)
	var had: int = pile.call()
	var id := String(bob.lent[0])
	ok(sim.command(2, "kit_drop", {"slot": bob.kit.find(id)}) == "" and pile.call() == had and bob.lent.size() == 2, "a lent item put back is gone: it can't fill the storage")
	var full: int = bob.kit.size()
	id = String(bob.lent[0])
	c.stock["k_" + id] = int(c.stock.get("k_" + id, 0)) + 1
	ok(sim.command(2, "kit_take", {"id": id}) == "" and bob.kit.size() == full and bob.lent.size() == 1, "a real one takes the place of the lent one like it")
	c.stock["k_drum"] = 0
	c.stock["k_spring"] = 1
	ok(sim.command(2, "kit_take", {"id": "spring"}) == "" and bob.kit.size() == full + 1 and bob.lent.size() == 1, "and one that is not lent goes into a free slot")
	full = bob.kit.size()
	had = pile.call()
	var real: int = bob.kit.size() - bob.lent.size()
	ok(sim.command(2, "klass_change", {"id": "blast"}) == "" and pile.call() == had + real and Gear.standing(bob).n == full, "another class: only the real items reach the storage, and the loan follows: %s, lent %s" % [bob.kit, bob.lent])
	ok(sim.command(2, "klass_change", {"id": "blast"}) != "" and Gear.standing(bob).n == full, "the class you are: refused, nothing lost")


func _points() -> void:
	var sim := _table()
	var s := sim.state
	var c: Dictionary = s.companies[1]
	var full := func(at: Sim, pid: int) -> bool:
		var p: Dictionary = at.state.players[pid]
		return int(p.points) + SkillTree.spent(p.skills) == int(at.state.companies[1].level) - 1
	sim.drop_player(2)
	while c.level < 6:
		SimGrowth.add_xp(sim, 1, 50.0, "test")
	s.t += 900.0
	sim.add_player(1, "Bob", "", "gun")
	var cy := sim.add_player(1, "Cy", "", "mage")
	ok(c.level >= 6 and [1, 2, cy].all(func(pid: int) -> bool: return full.call(sim, pid)), "level %d: who was away and who is new have as many skill points as who played: %s" % [c.level, [1, 2, cy].map(func(pid: int) -> int: return s.players[pid].points)])
	var two := _again(sim)
	ok([1, 2, cy].all(func(pid: int) -> bool: return full.call(two, pid)), "and after a save as well, not twice")


func _quests() -> void:
	var sim := _table()
	var s := sim.state
	var c: Dictionary = s.companies[1]
	s.town.open = true
	var stand := func(pid: int, who: String) -> void:
		var f := Fighter.new(pid, Sim.look(s, pid))
		f.pos = Town.spot(who) + Vector2(0, 1.5)
		s.fighters[pid] = f.to_net()
	stand.call(2, "merchant")
	ok(sim.command(2, "town", {"do": "accept", "id": "bills"}) == "", "Bob takes on the crawlers, then goes home")
	sim.drop_player(2)
	c.stock.merge({"steel": 40, "coal": 20}, true)
	stand.call(1, "smith")
	ok(sim.command(1, "town", {"do": "accept", "id": "steel"}) == "" and sim.command(1, "town", {"do": "deliver", "id": "steel"}) == "", "Ann brings the steel")
	stand.call(1, "merchant")
	sim.command(1, "town", {"do": "accept", "id": "bills"})
	s.players[1].town.on.bills = 12
	stand.call(1, "pawn")
	ok(sim.command(1, "town", {"do": "deliver", "id": "bills"}) == "", "and beats the crawlers")
	sim.add_player(1, "Bob", "", "gun")
	var bob: Dictionary = s.players[2]
	var stock: Dictionary = c.stock.duplicate()
	var cash: float = c.cash
	stand.call(2, "pawn")
	ok(sim.command(2, "town", {"do": "deliver", "id": "bills"}) == "" and Boons.has(bob, Town.QUESTS.bills.reward.boon) and c.cash == cash, "Bob hands in the crawlers as they are. The reward comes, the company isn't paid twice")
	stand.call(2, "smith")
	ok(sim.command(2, "town", {"do": "accept", "id": "steel"}) == "" and sim.command(2, "town", {"do": "deliver", "id": "steel"}) == "" and Boons.has(bob, Town.QUESTS.steel.reward.boon) and c.stock == stock, "and the steel, without bringing any")
	ok(SimCatchup.of(bob).quests.is_empty(), "then the list is empty")
	ok(sim.command(2, "town", {"do": "accept", "id": "parries"}) == "" and int(bob.town.on.parries) == 0 and sim.command(2, "town", {"do": "deliver", "id": "parries"}) != "", "a quest nobody has done is a quest like any other")


## The real way in: a boss dies while Bob is away
func _boss() -> void:
	var sim := _table()
	var s := sim.state
	sim.drop_player(2)
	sim.emit_event({"kind": "boss", "what": "dead", "boss": "warden", "at": sim.hq_pos(1) + Vector2(30, 0)})
	ok(s.boxes.size() == 1 and s.boxes.values()[0]["for"].keys() == [1] and SimCatchup.owed(s.players[2]).size() == 1, "a boss falls: the box is for who is there, a pick is kept for who is not")
	sim.add_player(1, "Bob", "", "gun")
	var cy := sim.add_player(1, "Cy", "", "mage")
	ok(SimCatchup.owed(s.players[2])[0].ids.size() == 2 and SimCatchup.owed(s.players[cy]).size() == 1 and _pick(sim, cy) == "", "both the one who comes back and the new one pick")
	var n := [0, 0, 0, 0, 0, 0]
	for i in 2000:
		n[SimCatchup._drawn(Sim.Box.ODDS.warden, sim.rnd(0.0, 100.0))] += 1
	ok(absf(n[0] / 20.0 - 14.0) < 4.0 and absf(n[2] / 20.0 - 28.0) < 4.0 and n[5] > 0, "the odds are the box's own: %s" % [n])
	for i in 6000:
		sim.step(1.0 / 30.0)
		if s.boxes.is_empty():
			break
	ok(SimCatchup.owed(s.players[2]).size() == 1, "and it waits as long as it takes")


func _saves() -> void:
	var sim := _table()
	SimCatchup.box(sim, 1, "warden", 2)
	sim.state.players[1].kit = ["edge", "guard", "plate", "edge"]
	# Bob sits there when the host saves. The next evening he is missing
	var two := _again(sim)
	ok(SimCatchup.of(two.state.players[2]).has("away"), "an empty chair after loading counts as away")
	two.state.t += 900.0
	SimCatchup.box(two, 1, "warden", 2)
	var three := _again(two)
	three.state.t += 60.0
	three.add_player(1, "Bob", "", "gun")
	var bob: Dictionary = three.state.players[2]
	ok(SimCatchup.owed(bob).size() == 1 and is_equal_approx(_page(three, 2).gone, 960.0) and SimCatchup.lent(bob).size() == 2, "a whole evening missed, across two saves: one box, two items lent")
	var ids: Array = SimCatchup.owed(bob)[0].ids.duplicate()
	var four := _again(three)
	four.add_player(1, "Bob", "", "gun")
	ok(SimCatchup.owed(four.state.players[2])[0].ids == ids and SimCatchup.lent(four.state.players[2]).size() == 2, "loading again rolls nothing new")
	# a game saved before any of this
	var old := _table()
	for pid: int in old.state.players:
		old.state.players[pid].erase("catch")
	var was := _again(old)
	was.state.t += 900.0
	ok(was.add_player(1, "Bob", "", "gun") == 2 and SimCatchup.owed(was.state.players[2]).is_empty(), "an old save: the friend sits down as before")


func _floor() -> void:
	var sim := _table()
	var s := sim.state
	s.players[1].kit = ["edge", "guard", "plate", "edge", "guard", "plate"]
	s.t += 1000.0
	var cy := sim.add_player(1, "Cy", "", "mage")
	ok(Gear.standing(s.players[cy]).n == 2 and SimCatchup.lent(s.players[cy]).is_empty(), "never above the one who has least")
	var vs := Sim.new(3)
	var a := vs.add_company("A", false, "mage")
	SimCatchup.box(vs, a, "warden", 3)
	ok(not vs.state.companies[a].has("boxes") and vs.command(a, "catchup", {"do": "seen"}) == "Not in this mode", "versus: nothing of this")
