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


## The sealed packs somebody holds, as "kind world"
func _packs(sim: Sim, pid: int) -> Array:
	return sim.state.players[pid].get("packs", []).map(func(x: Dictionary) -> String: return "%s %s" % [x.kind, x.world])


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
	SimPacks.all(sim, 1, "basic", sim.hq_pos(1), "nest")
	ok(_packs(sim, 2) == ["basic farm"] and _packs(sim, 1) == ["basic farm"] and SimCatchup.of(bob).get("packs", []).is_empty(), "a nest with everybody there: a pack each, nothing kept")
	sim.drop_player(2)
	sim.add_player(1, "Bob", "", "gun")
	ok(_page(sim, 2).is_empty() and _packs(sim, 2).size() == 1 and bob.kit.size() == 2, "out for a moment: nothing, not even a page")
	sim.drop_player(2)
	bob.packs = []
	SimPacks.all(sim, 1, "basic", sim.hq_pos(1), "nest")
	SimPacks.all(sim, 1, "rare", sim.hq_pos(1), "depot")
	SimCatchup.missed(sim, 1, "legend", "hills")
	SimCatchup.missed(sim, 1, "legend", "farm")
	SimPacks.find(sim, 1, "basic", sim.hq_pos(1), "crate")
	c.level += 3
	c.bosses += 2
	s.t += 1200.0
	ok(_packs(sim, 2) == ["basic farm", "rare farm", "legend hills", "legend farm"], "kept while away: the nest's, the depot's and a Legendary one for each boss, not what comes by turn: %s" % [_packs(sim, 2)])
	ok(bob.packs.all(func(x: Dictionary) -> bool: return x.get("bound", false)) and not s.players[1].packs.any(func(x: Dictionary) -> bool: return x.get("bound", false)), "what is kept is bound, what was found is not")
	sim.add_player(1, "Bob", "", "gun")
	var page := _page(sim, 2)
	ok(not page.fresh and int(page.now.level) - int(page.was.level) == 3 and page.now.bosses - page.was.bosses == 2 and is_equal_approx(page.gone, 1200.0) and page.packs == bob.packs.map(func(x: Dictionary) -> int: return x.id), "the page knows what happened: %s" % page)
	sim.command(2, "catchup", {"do": "seen"})
	ok(_page(sim, 2).is_empty(), "seen once")
	_home(sim, 2)
	var id := int(bob.packs[0].id)
	ok(sim.command(2, "pack", {"id": id}) == "" and bob.packs.size() == 3, "one is ripped like any other pack")
	ok(_cards(bob).size() > 0 and _cards(bob).all(func(x: Dictionary) -> bool: return x.get("bound", false)), "and its cards are bound: they can't be traded")
	sim.drop_player(2)
	s.t += 1200.0
	sim.add_player(1, "Bob", "", "gun")
	ok(bob.packs.size() == 3 and _page(sim, 2).packs.is_empty(), "leaving and coming back pays nothing twice")


func _cards(p: Dictionary) -> Array:
	return Deck.of(p).get("bag", [])


func _late() -> void:
	var sim := _table()
	var s := sim.state
	SimPacks.all(sim, 1, "rare", sim.hq_pos(1), "camp")
	SimCatchup.missed(sim, 1, "legend", "hills")
	s.t += 2000.0
	s.players[1]["town"] = {"on": {}, "done": ["bills"], "has": [], "first": false}
	var cy := sim.add_player(1, "Cy", "", "blade")
	var p: Dictionary = s.players[cy]
	ok(_packs(sim, cy) == ["rare farm", "legend hills"] and _page(sim, cy).fresh and _page(sim, cy).packs.size() == 2, "a new friend gets a pack for each one the table was ever handed: %s" % [_packs(sim, cy)])
	ok(SimCatchup.waived(p, "bills") and not SimCatchup.waived(p, "steel"), "and need not redo the quest a friend finished")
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
	ok(s.boxes.size() == 1 and s.boxes.values()[0]["for"].keys() == [1] and _packs(sim, 2) == ["legend farm"], "a boss falls: the box is for who is there, a pack is kept for who is not")
	sim.emit_event({"kind": "nest", "what": "dead", "cid": 1, "at": sim.hq_pos(1)})
	sim.emit_event({"kind": "base", "what": "rest", "part": "pack", "cid": 1, "at": sim.hq_pos(1)})
	ok(_packs(sim, 2) == ["legend farm", "basic farm", "rare farm"] and _packs(sim, 1) == ["basic farm", "rare farm"], "a nest and the depot: one each, there or not")


func _saves() -> void:
	var sim := _table()
	SimCatchup.missed(sim, 1, "legend", "hills")
	sim.state.players[1].kit = ["edge", "guard", "plate", "edge"]
	# Bob sits there when the host saves. The next evening he is missing
	var two := _again(sim)
	ok(SimCatchup.of(two.state.players[2]).has("away"), "an empty chair after loading counts as away")
	two.state.t += 900.0
	SimCatchup.missed(two, 1, "legend", "hills")
	var three := _again(two)
	three.state.t += 60.0
	three.add_player(1, "Bob", "", "gun")
	var bob: Dictionary = three.state.players[2]
	ok(_packs(three, 2) == ["legend hills"] and is_equal_approx(_page(three, 2).gone, 960.0) and SimCatchup.lent(bob).size() == 2, "a whole evening missed, across two saves: one pack, two items lent")
	var four := _again(three)
	four.add_player(1, "Bob", "", "gun")
	ok(_packs(four, 2).size() == 1 and SimCatchup.lent(four.state.players[2]).size() == 2, "loading again gives nothing new")
	# a game saved before any of this
	var old := _table()
	for pid: int in old.state.players:
		old.state.players[pid].erase("catch")
	var was := _again(old)
	was.state.t += 900.0
	ok(was.add_player(1, "Bob", "", "gun") == 2 and _packs(was, 2).is_empty(), "an old save: the friend sits down as before")


func _floor() -> void:
	var sim := _table()
	var s := sim.state
	s.players[1].kit = ["edge", "guard", "plate", "edge", "guard", "plate"]
	s.t += 1000.0
	var cy := sim.add_player(1, "Cy", "", "mage")
	ok(Gear.standing(s.players[cy]).n == 2 and SimCatchup.lent(s.players[cy]).is_empty(), "never above the one who has least")
	var vs := Sim.new(3)
	var a := vs.add_company("A", false, "mage")
	SimCatchup.missed(vs, a, "legend", "hills")
	ok(not vs.state.companies[a].has("finds") and vs.command(a, "catchup", {"do": "seen"}) == "Not in this mode", "versus: nothing of this")
