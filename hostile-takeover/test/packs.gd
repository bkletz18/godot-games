extends SceneTree
## Packs you rip open and the cards in them (data/packs.gd, data/deck.gd, sim/packs.gd, sim/deck.gd): odds, stacks, levels, trading, saving.
## godot --headless --path . -s test/packs.gd

const MANY := 6000
var bad := 0


func ok(yes: bool, what: String) -> void:
	print(("ok    " if yes else "FAIL  ") + what)
	bad += 0 if yes else 1


func _init() -> void:
	_tables()
	_odds()
	_opening()
	_stacks()
	_levels()
	_trading()
	_finding()
	_town()
	_kept()
	_earned()
	print("packs: ", "all fine" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)


func _fresh(klasses := ["blade", "gun"]) -> Sim:
	var sim := Sim.new(7)
	sim.set_mode("together")
	var cid := sim.add_company("Acme", false, "")
	for i in klasses.size():
		var pid := sim.add_player(cid, "P%d" % (i + 1), "", klasses[i])
		_stand(sim, pid, sim.hq_pos(cid) + Vector2(pid * 1.5, 5.0))
	sim.need_foes()
	return sim


func _stand(sim: Sim, pid: int, at: Vector2) -> void:
	var f := Fighter.new(pid, Sim.look(sim.state, pid))
	f.pos = at
	sim.state.fighters[pid] = f.to_net()


func _cards(sim: Sim, pid: int, ids: Array) -> Array:
	return ids.map(func(id: String) -> int: return SimDeck.add(sim, pid, id).c)


func _do(sim: Sim, pid: int, what: String, args := {}) -> String:
	return sim.command(pid, "deck", {"do": what}.merged(args))


func _tables() -> void:
	ok(Deck.CARDS.size() == 100, "100 cards")
	var fine := true
	for kind: String in Packs.KINDS:
		for odds: Array in [Packs.KINDS[kind].odds, Packs.KINDS[kind].last]:
			fine = fine and odds.size() == Deck.TIERS.size() and odds.reduce(func(a: int, b: int) -> int: return a + b) == 100
	ok(fine, "every pack has odds that add up to 100")
	for where: String in Packs.WORLDS:
		ok(range(4).all(func(t: int) -> bool: return Deck.pool(where, t).size() >= Packs.CARDS), "%s: enough cards of every rarity for a pack without doubles" % where)
	fine = true
	for id: String in Deck.CARDS:
		for lv in [1, 2, 3]:
			fine = fine and not Deck.rule(id, lv).contains("{")
	ok(fine, "every rule reads well at every level")
	ok(Deck.rule("jump", 1) == "Jumps to another enemy." and Deck.rule("jump", 3) == "Jumps to 3 more enemies." and Deck.rule("wide", 2) == "Reaches 45% wider.", "and the numbers grow")


func _odds() -> void:
	var sim := _fresh()
	for kind: String in Packs.KINDS:
		for last in [false, true]:
			var n := [0, 0, 0, 0]
			for i in MANY:
				n[Packs.tier(kind, last, sim.rnd())] += 1
			var off := 0.0
			for t in 4:
				off = maxf(off, absf(100.0 * n[t] / MANY - Packs.KINDS[kind]["last" if last else "odds"][t]))
			ok(off < 2.4, "%s%s: what comes out is what the pack says (%s of %d)" % [kind, ", last card" if last else "", n, MANY])
	var fine := true
	for i in 500:
		var got := SimPacks.roll(sim, sim.state.players[1], "legend", "farm")
		fine = fine and got.size() == 3 and got[0] != got[1] and Deck.tier(got[2]) == 3 and got.all(func(id: String) -> bool: return Deck.world(id) in ["", "farm"])
	ok(fine, "a Legendary pack ends with a Legendary, never holds a double and stays in its world")


func _opening() -> void:
	var sim := _fresh()
	var p: Dictionary = sim.state.players[1]
	SimDeck.step(sim)
	ok(Packs.of(p).is_empty(), "no pack while the first steps are still to do")
	sim.state["guide_done"] = true
	SimDeck.step(sim)
	ok(Packs.of(p).size() == 1 and p.packs[0].kind == "basic", "everybody starts with one Basic pack")
	SimDeck.step(sim)
	ok(Packs.of(p).size() == 1, "and gets it once")
	var id: int = p.packs[0].id
	ok(sim.command(2, "pack", {"id": id}) != "" and Packs.of(p).size() == 1, "nobody opens a friend's")
	var fid: int = sim.foes.spawn("crawler", sim.where(1) + Vector2(5, 0), 0)
	sim.state.foes[fid].act = "idle"
	ok(sim.command(1, "pack", {"id": id}).begins_with("Not with enemies"), "not with an enemy close by")
	sim.state.foes.erase(fid)
	sim.state.fighters[1].down = true
	ok(sim.command(1, "pack", {"id": id}) != "", "nor lying down")
	sim.state.fighters[1].down = false
	sim.drain_events()
	ok(sim.command(1, "pack", {"id": id}) == "" and Deck.bag(p).size() == 3 and Packs.of(p).is_empty(), "then it opens: three cards")
	ok(sim.command(1, "pack", {"id": id}) != "" and Deck.bag(p).size() == 3, "once")
	var e: Dictionary = sim.drain_events().filter(func(x: Dictionary) -> bool: return x.kind == "pack")[0]
	ok(e.cards.size() == 3 and e.cards[2].c == Deck.bag(p)[2].c, "and the event says which")
	ok(SimPacks.give(sim, 99, "basic") == 0 and SimPacks.give(sim, 1, "gold") == 0, "nothing for nobody")
	sim.hid["practice"] = true
	ok(SimPacks.give(sim, 1, "basic") == 0, "none in a practice fight")


func _stacks() -> void:
	var sim := _fresh()
	var p: Dictionary = sim.state.players[1]
	var co: Dictionary = sim.state.companies[1]
	var c := _cards(sim, 1, ["burn", "wide", "cold", "gold", "lease", "join", "long"])
	ok(_do(sim, 1, "put", {"c": c[1], "slot": "attack"}).begins_with("Start with an effect"), "a booster needs an effect under it")
	ok(_do(sim, 1, "put", {"c": c[0], "slot": "roll"}).contains("clear a nest"), "Roll is locked at first, and says why")
	ok(_do(sim, 1, "put", {"c": c[0], "slot": "attack"}) == "" and _do(sim, 1, "put", {"c": c[1], "slot": "attack"}) == "", "an effect and a booster go on Attack")
	ok(_do(sim, 1, "put", {"c": c[6], "slot": "attack"}) == "This stack is full", "two cards at first")
	SimDeck.reach(sim, 1, 3)
	ok(Deck.is_open(co, "ultimate") and Deck.step_of(co)[1] == 3, "with the siege camp all five are open, three high")
	SimDeck.reach(sim, 1, 1)
	ok(int(co.deck_step) == 3, "and nothing closes again")
	ok(_do(sim, 1, "put", {"c": c[2], "slot": "attack"}).begins_with("Only one effect"), "one effect in a stack")
	ok(_do(sim, 1, "put", {"c": c[3], "slot": "attack"}) == "", "a Legendary on top")
	ok(_do(sim, 1, "off", {"c": c[0]}) == "" and Deck.stack(p, "attack").is_empty() and Deck.bag(p).size() == 7, "without its effect the whole stack comes off")
	_do(sim, 1, "put", {"c": c[0], "slot": "spell"})
	_do(sim, 1, "put", {"c": c[5], "slot": "spell"})
	ok(_do(sim, 1, "put", {"c": c[2], "slot": "spell"}) == "", "Merger lets a second effect in")
	ok(_do(sim, 1, "off", {"c": c[5]}) == "" and Deck.stack(p, "spell").size() == 1, "and takes it along")
	_do(sim, 1, "put", {"c": c[3], "slot": "spell"})
	ok(_do(sim, 1, "put", {"c": c[4], "slot": "spell"}).begins_with("Only one Legendary"), "one Legendary in a stack")
	ok(Deck.idle([{"id": "heal"}], "wide") != "" and Deck.idle([{"id": "burn"}], "wide") == "", "a booster says when it has nothing to do")
	_stand(sim, 1, sim.hq_pos(1) + Vector2(40, 0))
	ok(_do(sim, 1, "off", {"c": c[0]}) == SimDeck.FAR, "cards don't change places in the field")


func _levels() -> void:
	var sim := _fresh()
	var p: Dictionary = sim.state.players[1]
	var c := _cards(sim, 1, ["burn", "burn", "burn", "burn", "key"])
	_do(sim, 1, "put", {"c": c[0], "slot": "attack"})
	ok(_do(sim, 1, "merge", {"c": c[0]}) == "" and Deck.stack(p, "attack")[0].lv == 2 and Deck.bag(p).size() == 3, "a second copy raises it, on the move too")
	_do(sim, 1, "merge", {"c": c[0]})
	ok(_do(sim, 1, "merge", {"c": c[0]}).contains("highest"), "three is the most")
	var had := int(sim.state.companies[1].stock.get("essence", 0))
	ok(_do(sim, 1, "scrap", {"c": c[3]}) == "" and int(sim.state.companies[1].stock.essence) == had + 3, "a copy too many becomes essence")
	ok(Deck.level_in([{"id": "burn", "lv": 1}, {"id": "key", "lv": 1}], 0) == 2, "Keystone lifts what lies under it")


func _trading() -> void:
	var sim := _fresh()
	var a: Dictionary = sim.state.players[1]
	var b: Dictionary = sim.state.players[2]
	var mine := _cards(sim, 1, ["burn", "gold"])
	var theirs := _cards(sim, 2, ["cold"])
	a.deck.bag[1].lv = 2
	ok(_do(sim, 1, "ask", {"to": 2, "give": [mine[1]], "want": theirs}) == "" and SimDeck.asked(sim.state, 2) == [1], "an offer waits for the other")
	ok(_do(sim, 1, "yes", {"from": 1}) != "" and Deck.bag(b).size() == 1, "nobody says yes to their own")
	_stand(sim, 1, sim.hq_pos(1) + Vector2(60, 0))
	ok(_do(sim, 2, "yes", {"from": 1}) != "", "both have to be at the table")
	_stand(sim, 1, sim.hq_pos(1) + Vector2(1.5, 5))
	ok(_do(sim, 2, "yes", {"from": 1}) == "" and Deck.bag(b)[0].id == "gold" and Deck.bag(b)[0].lv == 2 and Deck.bag(a).size() == 2, "yes: they change hands and keep their level")
	ok(_do(sim, 2, "yes", {"from": 1}) != "", "once")
	_do(sim, 1, "ask", {"to": 2, "give": [mine[0]], "want": []})
	ok(_do(sim, 2, "no", {"from": 1}) == "" and SimDeck.asked(sim.state, 2).is_empty(), "no is no")
	_do(sim, 1, "ask", {"to": 2, "give": [mine[0]], "want": []})
	_do(sim, 1, "scrap", {"c": mine[0]})
	ok(_do(sim, 2, "yes", {"from": 1}) != "", "what is gone can't be traded")
	var x := SimDeck.add(sim, 1, "zap", 1, true)
	ok(_do(sim, 1, "ask", {"to": 2, "give": [x.c], "want": []}) != "", "a bound card stays")
	_do(sim, 1, "merge", {"c": _cards(sim, 1, ["zap"])[0]})
	ok(Deck.bag(a).filter(func(o: Dictionary) -> bool: return o.id == "zap" and o.get("bound", false) and o.lv == 2).size() == 1, "and binds what it is merged into")
	for wrong: Variant in [null, "x", {"a": 1}, [NAN], [1, 2, 3, 4, 5, 6], [mine[0], mine[0]]]:
		if _do(sim, 1, "ask", {"to": 2, "give": wrong, "want": []}) == "":
			ok(false, "nonsense is turned away: %s" % [wrong])


func _finding() -> void:
	var sim := _fresh(["blade", "gun", "mage"])
	for i in 7:
		SimPacks.find(sim, 1, "basic", sim.where(1))
	ok([1, 2, 3].map(func(pid: int) -> int: return Packs.of(sim.state.players[pid]).size()) == [3, 2, 2], "small finds go round the table")
	sim.emit_event({"kind": "nest", "what": "dead", "id": 1, "at": Vector2(1000, 100), "cid": 1, "tier": 1, "dealt": {1: 9.0}})
	ok([1, 2, 3].all(func(pid: int) -> bool: return Packs.of(sim.state.players[pid]).any(func(x: Dictionary) -> bool: return x.world == Packs.world_at(Vector2(1000, 100)))) and Deck.is_open(sim.state.companies[1], "roll"), "a nest gives everybody one, and opens Roll")
	sim.emit_event({"kind": "base", "what": "rest", "part": "pack", "at": Vector2(1000, 100), "cid": 1, "pid": 1})
	ok(Packs.of(sim.state.players[3])[0].kind == "rare" and Deck.is_open(sim.state.companies[1], "spell"), "the depot a Rare one, and Spell")
	ok(Packs.world_at(Vector2(100, 100)) == "farm" and Packs.world_at(Vector2(12.5, 1) * Defs.CLAIM * Defs.CELL) == "hills", "a pack belongs to the land it was found on")


func _town() -> void:
	var sim := _fresh()
	SimTown.unlock(sim)
	var o := {}
	var seen := 0
	for i in 40:
		SimTown._restock(sim)
		for x: Dictionary in sim.state.town.goods:
			if x.kind == "pack":
				o = x
				seen += 1
	ok(seen > 8 and seen < 32, "Miss Margin has a pack now and then: %d of 40" % seen)
	while not sim.state.town.goods.has(o):
		sim.state.town.goods.append(o)
	_stand(sim, 2, Town.spot("merchant"))
	sim.state.companies[1].cash = 10.0
	ok(sim.command(2, "town", {"do": "buy", "id": o.id}) != "", "without the money there is none")
	sim.state.companies[1].cash = 9000.0
	ok(sim.command(2, "town", {"do": "buy", "id": o.id}) == "" and Packs.of(sim.state.players[2]).size() == 1 and sim.state.companies[1].cash < 9000.0, "whoever buys it has it, and the company paid")


func _kept() -> void:
	var sim := _fresh()
	SimPacks.give(sim, 1, "legend", "hills", true)
	var c := _cards(sim, 1, ["burn", "wide"])
	_do(sim, 1, "put", {"c": c[0], "slot": "parry"})
	SimDeck.reach(sim, 1, 2)
	var other := Sim.new(1)
	other.from_save(bytes_to_var(var_to_bytes(sim.to_save())))
	var p: Dictionary = other.state.players[1]
	ok(Packs.of(p).size() == 1 and p.packs[0].world == "hills" and p.packs[0].bound and Deck.stack(p, "parry")[0].id == "burn" and Deck.bag(p).size() == 1 and Deck.is_open(other.state.companies[1], "spell"), "a saved game keeps packs, stacks and what is open")
	ok(Packs.of({}).is_empty() and Deck.bag({}).is_empty() and Deck.stack({}, "roll").is_empty(), "an old save simply has none")


## What one player rips before the first siege: the first pack, six nests, the depot, the camp, and their share of elites and crates
func _earned() -> void:
	var sim := _fresh(["blade"])
	var two := 0
	var legend := 0
	var kinds := 0
	for i in 300:
		var p := {"deck": {"bag": [], "on": {}, "seen": {}}}
		var packs := []
		for k in 9:
			packs.append(["basic", "farm" if k < 3 else "hills"])
		packs.append_array([["rare", "hills"], ["rare", "hills"]])
		for x: Array in packs:
			for id: String in SimPacks.roll(sim, p, x[0], x[1]):
				p.deck.bag.append({"c": 0, "id": id, "lv": 1})
				p.deck.seen[id] = true
				legend += 1 if Deck.tier(id) == 3 else 0
		kinds += p.deck.seen.size()
		for id: String in p.deck.seen:
			two += 1 if p.deck.bag.filter(func(c: Dictionary) -> bool: return c.id == id).size() > 1 else 0
	print("      before the first siege: %.1f cards, %.1f of them can be raised, %.1f Legendary" % [kinds / 300.0, two / 300.0, legend / 300.0])
	ok(two / 300.0 >= 3.0, "at least three cards reach level 2 on the way")
