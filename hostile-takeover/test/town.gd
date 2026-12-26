extends SceneTree
## The town behind the portal (sim/town.gd, data/town.gd): when it opens, who may go, shops, quests and what they give.
## godot --headless --path . -s test/town.gd

const DT := 1.0 / 30.0
var bad := 0


func ok(yes: bool, what: String) -> void:
	print(("ok     " if yes else "FAILED ") + what)
	bad += 0 if yes else 1


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	_ground()
	_tables()
	_way()
	_shops()
	_quests()
	_abilities()
	_saves()
	await _net()
	print("town: ", "all fine" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)


## [sim, cid, Ann the Lawyer, Bo the Banker], the town open, both standing before the portal
func _fresh(open := true) -> Array:
	var sim := Sim.new(7)
	sim.set_mode("together")
	var cid := sim.add_company("Acme", false, "")
	var ann := sim.add_player(cid, "Ann", "", "blade")
	var bo := sim.add_player(cid, "Bo", "", "gun")
	sim.state.companies[cid].cash = 200000.0
	sim.need_foes()
	if open:
		SimTown.unlock(sim)
	for pid: int in [ann, bo]:
		_stand(sim, pid, SimRift.gate() + Vector2(pid, 4))
	return [sim, cid, ann, bo]


func _stand(sim: Sim, pid: int, at: Vector2) -> void:
	var f := Fighter.new(pid, Sim.look(sim.state, pid))
	f.pos = at
	sim.state.fighters[pid] = f.to_net()


func _in(sim: Sim, pid: int, who := "door") -> void:
	_stand(sim, pid, Town.spot(who))


func _run(sim: Sim, seconds: float) -> Array:
	var seen := []
	for i in int(seconds * 30.0):
		sim.step(DT)
		seen.append_array(sim.drain_events())
	return seen


func _ground() -> void:
	var w := World.new(3)
	var free := {}
	for c in Town.ground():
		free[c] = true
	var seen := {}
	var todo: Array[Vector2i] = [Vector2i((Town.spot("door") / Defs.CELL).floor())]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if seen.has(c) or not free.has(c):
			continue
		seen[c] = true
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			todo.append(c + d)
	ok(seen.size() == free.size() and free.size() > 250, "all %d cells of the town can be walked to from the gate" % free.size())
	var blocked := (ViewTown.SIGHTS + ViewTown.TALKS).filter(func(q: Array) -> bool: return not free.has(Vector2i(((Town.mid() + q[0]) / Defs.CELL).floor())))
	ok(blocked.is_empty(), "and so can the places where the townspeople stand: %s" % [blocked])
	var fine := true
	for who: String in Town.PEOPLE.keys() + ["gate", "door"]:
		var c := Vector2i((Town.spot(who) / Defs.CELL).floor())
		fine = fine and free.has(c) and not w.blocked(c.x, c.y) and World.in_town(Town.spot(who))
	ok(fine, "everybody stands on open ground")
	ok(not World.in_town(World.rift_door()) and World.in_rift(Town.spot("door")) and not World.in_town(SimRift.gate()), "the town, the Rift and the land are three places")
	for a: String in Town.PEOPLE:
		for b: String in Town.PEOPLE:
			fine = fine and (a == b or Town.spot(a).distance_to(Town.spot(b)) > Town.NEAR * 2.0)
	ok(fine, "you are never beside two of them at once")


func _tables() -> void:
	var fine := true
	for id: String in Boons.TOWN:
		var d: Dictionary = Boons.TOWN[id]
		fine = fine and not Boons.BOX.has(id) and d.add.keys().all(func(k: String) -> bool: return Boons.MOST.has(k)) and ResourceLoader.exists("res://assets/art/%s.png" % d.icon)
	ok(fine, "every boon of the town counts, has a picture and an id of its own")
	fine = (Town.DOSES.values() + Town.MEALS.values()).all(func(d: Dictionary) -> bool: return d.add.keys().all(func(k: String) -> bool: return Boons.MOST.has(k)) and d.goods.keys().all(func(g: String) -> bool: return Defs.GOODS.has(g)) and ResourceLoader.exists("res://assets/art/%s.png" % d.icon))
	for id: String in Town.ABILITIES:
		fine = fine and ResourceLoader.exists("res://assets/art/spell_%s.png" % Town.ABILITIES[id].icon)
	for id: String in Town.QUESTS:
		var q: Dictionary = Town.QUESTS[id]
		fine = fine and Town.PEOPLE.has(q.from) and Town.PEOPLE.has(q.to) and q.get("after", []).all(func(x: String) -> bool: return Town.QUESTS.has(x))
		fine = fine and q.need.get("goods", {}).keys().all(func(g: String) -> bool: return Defs.GOODS.has(g)) and (not q.reward.has("boon") or Boons.TOWN.has(q.reward.boon)) and (not q.reward.has("ability") or Town.ABILITIES.has(q.reward.ability))
		for f: String in Town.WEAPON:
			fine = fine and Town.reward_text(id, f) != "" and Town.progress(id, 0, {}) != ""
	ok(fine, "quests, doses and abilities name things that exist")
	fine = true
	for f: String in Gear.FAMILIES:
		var start: Dictionary = Gear.STARTERS[f]
		fine = fine and Gear.made_for(Town.WEAPON[f]) == f and Gear.can_cast(f, Town.SPELL[f]) and float(Gear.SPELLS[Town.SPELL[f]].cost) > 0.0 and not Town.WEAPON[f] in start.values()
	ok(fine, "each class has one weapon and one spell of its own that only a quest gives, and starts with neither")


func _way() -> void:
	var a := _fresh(false)
	var sim: Sim = a[0]
	var ann: int = a[2]
	ok(sim.command(ann, "town", {"do": "enter"}).begins_with("Take the ore depot"), "shut until the ore depot is taken")
	sim.hurt_nest(sim.state.nests.keys()[0], 1e6, ann, "melee")
	SimTown.step(sim)
	ok(not SimTown.open(sim.state), "a nest is not enough")
	sim.state.bases.depot.held = "ours"
	SimTown.step(sim)
	ok(SimTown.open(sim.state) and sim.drain_events().any(func(e: Dictionary) -> bool: return e.kind == "town" and e.what == "open"), "taking it opens the town")
	var fid: int = sim.foes.spawn("crawler", SimRift.gate() + Vector2(8, 6), 0)
	ok(sim.command(ann, "town", {"do": "enter"}) == "Enemies are too close to travel", "it is no way out of a fight")
	sim.state.foes.erase(fid)
	sim.foes._fought[ann] = sim.state.t
	ok(sim.command(ann, "town", {"do": "enter"}).begins_with("Catch your breath"), "nor right after one")
	sim.foes._fought.erase(ann)
	sim.state.siege = {"phase": "fight"}
	ok(SimTown.can_enter(sim.state, ann) == "Not during a siege", "nor out of a siege")
	sim.state.siege = {}
	_stand(sim, ann, sim.hq_pos(a[1]) + Vector2(0, 5))
	ok(sim.command(ann, "town", {"do": "enter"}) == "Walk up to the portal first", "only from the portal")
	_stand(sim, ann, SimRift.gate() + Vector2(0, 4))
	ok(sim.command(ann, "town", {"do": "enter"}) == "" and SimTown.inside(sim.state, ann) and not SimTown.inside(sim.state, a[3]) and not SimRift.away(sim.state, a[1]), "one goes, the other stays")
	ok(sim.drain_events().any(func(e: Dictionary) -> bool: return e.kind == "warp" and e.pid == ann and World.in_town(e.at)), "their machine is told where to")
	ok(sim.command(a[3], "town", {"do": "enter"}) == "" and SimRift.away(sim.state, a[1]) and Vector2(sim.state.fighters[ann].x, sim.state.fighters[ann].y).distance_to(Vector2(sim.state.fighters[a[3]].x, sim.state.fighters[a[3]].y)) > 1.0, "both away: the base is left alone, and they don't stand in each other")
	_in(sim, ann, "pawn")
	ok(sim.command(ann, "town", {"do": "leave"}) == "Walk to the gate first", "home goes through the gate")
	_in(sim, ann, "gate")
	ok(sim.command(ann, "town", {"do": "leave"}) == "" and sim.where(ann).distance_to(SimRift.gate()) < 6.0, "and ends where it began")
	ok(sim.command(ann, "town", {"do": "buy", "id": 1}) == "You aren't in the town" and sim.command(ann, "town", {}) != "" and sim.command(ann, "town", {"do": 5, "id": []}) != "", "no shopping from afar, no nonsense")


func _shops() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var ann: int = a[2]
	var c: Dictionary = sim.state.companies[a[1]]
	sim.command(ann, "town", {"do": "enter"})
	var goods: Array = sim.state.town.goods.filter(func(o: Dictionary) -> bool: return o.kind != "pack")      # a pack of cards is there now and then: test/packs.gd
	ok(goods.size() == 5 and goods.all(func(o: Dictionary) -> bool: return o.price > 0), "five things on the table")
	_in(sim, ann, "merchant")
	var o: Dictionary = goods[0]
	var cash: float = c.cash
	ok(sim.command(ann, "town", {"do": "buy", "id": o.id}) == "" and is_equal_approx(c.cash, cash - o.price) and c.items.any(func(it: Dictionary) -> bool: return it.id == o.item.id), "a weapon for %d" % o.price)
	ok(sim.command(ann, "town", {"do": "buy", "id": o.id}) == "Somebody bought it already", "sold is sold")
	ok(goods.all(func(x: Dictionary) -> bool: return x.kind == "item" and x.item.traits.size() > 0 and Town.only_from(x.item.base) == "" or x.kind == "good" and Defs.GOODS[x.good].kind != "kit"), "nothing a workshop makes, and nothing that is a quest's")
	var g: Dictionary = goods[-1]
	var had := int(c.stock.get(g.good, 0))
	ok(sim.command(ann, "town", {"do": "buy", "id": g.id}) == "" and int(c.stock[g.good]) == had + g.n, "%d %s" % [g.n, g.good])
	c.cash = 10.0
	ok(sim.command(ann, "town", {"do": "buy", "id": goods[1].id}) != "" and c.cash == 10.0, "nothing on credit")
	c.cash = 200000.0
	_run(sim, 1.0)
	_in(sim, ann, "merchant")
	sim.state.town.next = sim.state.t
	_run(sim, 1.0)
	ok(sim.state.town.goods.size() >= 5 and sim.state.town.next > sim.state.t, "the table fills again")
	_in(sim, ann, "doctor")
	c.stock.essence = 3
	var before := Fighter.new(ann, Sim.look(sim.state, ann)).max_hp
	cash = c.cash
	ok(sim.command(ann, "town", {"do": "dose", "id": "blood"}) == "" and is_equal_approx(Fighter.new(ann, Sim.look(sim.state, ann)).max_hp, before + 30.0) and c.stock.essence == 1 and is_equal_approx(c.cash, cash - 500.0), "a dose is 30 health, for money and essence")
	ok(sim.command(ann, "town", {"do": "dose", "id": "blood"}) == "You had one just now" and sim.command(ann, "town", {"do": "dose", "id": "mind"}) == "It takes 2 essence" and sim.command(ann, "town", {"do": "dose", "id": "edge"}) != "", "not twice, and not without the goods")
	ok(is_equal_approx(Fighter.new(a[3], Sim.look(sim.state, a[3])).max_hp, Fighter.new(9, {"klass": "gun"}).max_hp), "and only for who drank it")
	sim.state.players[ann].town.till = sim.state.t + 0.2
	_run(sim, 1.5)
	ok(is_equal_approx(Fighter.new(ann, Sim.look(sim.state, ann)).max_hp, before), "it wears off")
	_in(sim, a[3], "chef")
	c.stock.tonic = 3
	c.cash = 200000.0
	var plain := Fighter.new(ann, Sim.look(sim.state, ann))
	ok(sim.command(a[3], "town", {"do": "meal", "id": "toast"}) == "" and c.stock.tonic == 0 and is_equal_approx(c.cash, 200000.0 - 1800.0) and sim.command(a[3], "town", {"do": "meal", "id": "toast"}) == "Everybody just had that", "Bo buys the party a toast")
	ok([ann, a[3]].all(func(o: int) -> bool: return is_equal_approx(Fighter.new(o, Sim.look(sim.state, o))._stats.melee - plain._stats.melee, 0.08) or o == a[3] and is_equal_approx(Boons.stat(Sim.look(sim.state, o), "gun"), 0.08)), "and it strengthens both, also Ann who is somewhere else")
	c.stock.pizza = 8
	sim.command(a[3], "town", {"do": "meal", "id": "lunch"})
	var fed := Fighter.new(ann, Sim.look(sim.state, ann))
	ok(is_equal_approx(fed.max_hp, plain.max_hp + 25.0) and is_equal_approx(fed._stats.melee, plain._stats.melee), "a new meal takes the place of the last")
	var packed := Sim.look(sim.state, ann)
	packed.boons = []
	for id: String in Boons.BOX:
		packed.boons.append({"from": "box", "id": id, "tier": 0})
	packed.meal = {"id": "toast", "till": 1e9}
	ok(is_equal_approx(Boons.stat(packed, "melee"), Boons.MOST.melee), "and nothing goes past the ceiling it shares with the box")
	c.stock.merge({"bread": 6, "wheat": 10}, true)
	sim.command(a[3], "town", {"do": "meal", "id": "cake"})
	ok(is_equal_approx(SimSiege.revive_hold(sim.state, ann), SimSiege.REVIVE_HOLD * 0.5), "cake: friends get up in half the time")
	c.meal.till = sim.state.t + 0.2
	_run(sim, 1.5)
	fed.set_gear(Sim.look(sim.state, ann))
	ok(is_equal_approx(fed.max_hp, plain.max_hp) and is_equal_approx(SimSiege.revive_hold(sim.state, ann), SimSiege.REVIVE_HOLD), "a meal wears off")
	_in(sim, ann, "pawn")
	var it: Dictionary = c.items[0]
	sim.state.players[ann]["gun_item" if Gear.is_gun(it.base) else "item"] = it.id
	ok(sim.command(ann, "town", {"do": "pawn", "id": it.id}).begins_with("Somebody is holding"), "nobody pawns what is in a hand")
	sim.state.players[ann].item = 0
	sim.state.players[ann].gun_item = 0
	cash = c.cash
	ok(sim.command(ann, "town", {"do": "pawn", "id": it.id}) == "" and c.cash > cash and c.cash - cash < o.price and not c.items.has(it), "pawning pays, but less than the shop asks")
	sim.state.rules = {"ask_spend": true, "ask_over": 300}
	_in(sim, a[3], "doctor")
	c.stock.bread = 20
	sim.command(a[3], "town", {"do": "dose", "id": "breath"})
	ok(SimTown.left(sim.state, a[3]) == 0.0 and not sim.state.asks.is_empty(), "big spending asks the host, as everywhere")


func _quests() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var ann: int = a[2]
	var bo: int = a[3]
	var c: Dictionary = sim.state.companies[a[1]]
	_in(sim, ann, "smith")
	_in(sim, bo, "merchant")
	ok(sim.command(ann, "town", {"do": "accept", "id": "bills"}).begins_with("Talk to") and sim.command(ann, "town", {"do": "accept", "id": "masterwork"}) == "Nobody asks for that", "you accept where it is asked, and the big ones come later")
	ok(sim.command(ann, "town", {"do": "accept", "id": "steel"}) == "" and sim.command(bo, "town", {"do": "accept", "id": "bills"}) == "", "two quests for two people")
	c.stock.steel = 5
	ok(sim.command(ann, "town", {"do": "deliver", "id": "steel"}).begins_with("Not done yet"), "empty hands don't count")
	c.stock.steel = 50
	c.stock.coal = 25
	sim.drain_events()
	ok(sim.command(ann, "town", {"do": "deliver", "id": "steel"}) == "" and c.stock.steel == 10 and c.stock.coal == 5 and Boons.has(sim.state.players[ann], "grip") and not Boons.has(sim.state.players[bo], "grip"), "steel for the smith, and the reward is Ann's")
	ok(sim.drain_events().any(func(e: Dictionary) -> bool: return e.kind == "quest" and e.what == "done" and e.got.boon == "grip"), "she is told what she got")
	ok(sim.command(ann, "town", {"do": "deliver", "id": "steel"}) != "" and not "steel" in SimTown.offers(sim.state.players[ann], "smith") and "parries" in SimTown.offers(sim.state.players[ann], "smith"), "once only, and the next one opens")
	for i in 11:
		sim.emit_event({"kind": "foe_dead", "fid": 0, "at": Vector2(10, 10), "foe": "crawler", "cid": 0, "dealt": {ann: 5.0}})
	sim.emit_event({"kind": "foe_dead", "fid": 0, "at": Vector2(10, 10), "foe": "brute", "cid": 0, "dealt": {bo: 5.0}})
	ok(int(sim.state.players[bo].town.on.bills) == 11, "a friend's kills count, other creatures don't")
	_in(sim, bo, "pawn")
	ok(sim.command(bo, "town", {"do": "deliver", "id": "bills"}) != "", "11 is not 12")
	sim.emit_event({"kind": "foe_dead", "fid": 0, "at": Vector2(10, 10), "foe": "crawler", "cid": 0, "dealt": {bo: 5.0}})
	var cash: float = c.cash
	ok(sim.command(bo, "town", {"do": "deliver", "id": "bills"}) == "" and is_equal_approx(c.cash, cash + 600.0), "delivered to somebody else than who asked, and paid")
	var p: Dictionary = sim.state.players[ann]
	_in(sim, ann, "smith")
	sim.command(ann, "town", {"do": "accept", "id": "parries"})
	for i in 15:
		SimTown.parried(sim, ann)
	_in(sim, ann, "notary")
	ok(sim.command(ann, "town", {"do": "deliver", "id": "parries"}) == "" and Town.has(p, "counter"), "an ability")
	ok(sim.command(ann, "gear", {"id": Town.WEAPON.blade}) == Town.ONLY and sim.command(ann, "spell_learn", {"id": Town.SPELL.blade}) == Town.ONLY, "the special weapon and spell can't be made or bought")
	for g: String in ["heartstone", "voidglass", "steel", "essence"]:
		c.stock[g] = 100
	_in(sim, ann, "smith")
	ok(sim.command(ann, "town", {"do": "accept", "id": "masterwork"}) == "" and sim.command(ann, "town", {"do": "deliver", "id": "masterwork"}) == "", "the masterwork")
	var it: Dictionary = c.items[-1]
	ok(it.base == Town.WEAPON.blade and it.tier == 3 and it.traits.size() == 3 and sim.command(ann, "item_equip", {"id": it.id}) == "", "a legendary %s she can hold" % it.base)
	p.town.done.append_array(["bills", "nests"])
	_in(sim, ann, "notary")
	sim.command(ann, "town", {"do": "accept", "id": "clause"})
	_in(sim, ann, "doctor")
	ok(sim.command(ann, "town", {"do": "deliver", "id": "clause"}) == "" and Gear.knows(c, Town.SPELL.blade) and sim.command(ann, "spell_set", {"slot": 0, "id": Town.SPELL.blade}) == "", "the spell of her class, ready to cast")
	for id: String in ["samples"]:
		sim.command(ann, "town", {"do": "accept", "id": id})
	ok(sim.command(ann, "town", {"do": "drop", "id": "samples"}) == "" and SimTown.offers(p, "doctor") == ["samples"], "dropped, it can be taken again")
	sim.state.rift = {"party": [ann], "depth": 2, "seed": 1, "phase": "fight"}
	p.town.on = {"depth": 0, "nests": 0}
	sim.emit_event({"kind": "rift", "what": "clear", "cid": 0, "at": Vector2.ZERO})
	var shallow: int = p.town.on.depth
	sim.state.rift.depth = 3
	sim.emit_event({"kind": "rift", "what": "clear", "cid": 0, "at": Vector2.ZERO})
	sim.hurt_nest(sim.state.nests.keys()[0], 1e6, bo, "melee")
	ok(shallow == 0 and p.town.on.depth == 1 and p.town.on.nests == 1, "Rift depths and nests count")


func _abilities() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var ann: int = a[2]
	sim.state.players[ann]["town"] = {"on": {}, "done": [], "has": ["counter", "tips", "account"], "first": false}
	var f := Fighter.new(ann, Sim.look(sim.state, ann))
	f.hp = 50.0
	f.mana = 10.0
	sim.drain_events()
	sim.emit_event({"kind": "foe_dead", "fid": 0, "at": Vector2(10, 10), "foe": "crawler", "cid": 0, "dealt": {ann: 5.0}})
	for e: Dictionary in sim.drain_events():
		if e.kind == "move" and e.has("for"):
			f.helped(e)
	ok(f.hp > 53.0 and is_equal_approx(f.mana, 16.0), "Tip jar: health and mana for a kill")
	var input := {"state": sim.state, "move": Vector2.ZERO, "aim": f.pos + Vector2.RIGHT, "flask_hit": true}
	var top := 0.0
	for i in 60:
		f.step(DT, input, {}, func(_p: Vector2) -> bool: return false)
		input.flask_hit = false
		top = maxf(top, f.shield)
	ok(is_equal_approx(top, Town.ACCOUNT), "Expense account: a shield with the flask")
	var at := SimRift.gate() + Vector2(0, 14)
	_stand(sim, ann, at)
	var one: int = sim.foes.spawn("brute", at + Vector2(1.5, 0), 0)
	var two: int = sim.foes.spawn("brute", at + Vector2(-2.5, 0), 0)
	var x: Dictionary = sim.state.foes[one]
	x.act = "attack"
	x.atk = {"name": "slam", "windup": 1.0, "active": 0.1, "recover": 0.5, "shape": "arc", "r": 3.0, "half": 1.0, "width": 0.0, "at": at, "dir": PI, "dmg": 20.0, "posture": 20.0, "red": false, "seq": 5}
	var hp: float = sim.state.foes[two].hp
	sim.fighter_event(ann, {"kind": "parry", "fid": one, "seq": 5, "perfect": false})
	ok(sim.state.foes[two].hp < hp, "Counter-offer: the one behind you feels the parry")


func _saves() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	sim.command(a[2], "town", {"do": "enter"})
	_in(sim, a[2], "smith")
	sim.command(a[2], "town", {"do": "accept", "id": "steel"})
	var two := Sim.new(1)
	var kept: Dictionary = JSON.parse_string(JSON.stringify(sim.to_save()))
	ok(two.from_save(kept) and two.state.town.open and two.state.town.goods.size() == sim.state.town.goods.size() and two.state.players[a[2]].town.on.has("steel"), "saved and loaded")
	sim.state.erase("town")
	sim.state.players[a[2]].erase("town")
	kept = JSON.parse_string(JSON.stringify(sim.to_save()))
	two = Sim.new(1)
	ok(two.from_save(kept) and not two.state.town.open and SimTown.book(two.state.players[a[2]]).on.is_empty(), "a save from before the town loads")
	_run(two, 1.0)
	var vs := Sim.new(5)
	var one := vs.add_company("One", false, "banker")
	vs.state.companies[one].cash = 90000.0
	vs.state.companies[one].chapter = 2
	_run(vs, 1.5)
	ok(vs.state.town.open and vs.command(one, "gear", {"id": "glaive"}) != Town.ONLY, "against other companies it opens with chapter 2, and nothing leaves the workshop")


func _session(name_: String) -> Session:
	var top := Node.new()
	top.name = name_
	root.add_child(top)
	set_multiplayer(MultiplayerAPI.create_default_interface(), top.get_path())
	var s := Session.new()
	s.name = "Session"
	s.port = 24693
	top.add_child(s)
	s._practice = true                    # nothing of this test is saved
	return s


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


## Their own machine says where a guest is
func _walk(guest: Session, to: Vector2) -> void:
	var f := Fighter.new(2, Sim.look(guest.state, 2))
	f.pos = to
	guest.fighter(f.to_net(), [])


## A friend's machine: it sees the town open, goes there, buys, takes a quest and gets what the party eats
func _net() -> void:
	var host := _session("A")
	ok(host.play({"name": "Acme", "me": "Ann", "seed": 5, "klass": "blade"}, true) == "", "hosting")
	host._practice = true
	var guest := _session("B")
	guest.join("127.0.0.1", {"me": "Bo", "klass": "gun"})
	await _wait(2.0)
	var sim := host.sim
	var c: Dictionary = sim.state.companies[1]
	c.cash = 50000.0
	_walk(guest, SimRift.gate() + Vector2(0, 4))
	await _wait(0.8)
	await _wait(0.3)
	guest.command("town", {"do": "enter"})
	await _wait(0.6)
	ok(not SimTown.inside(sim.state, 2) and SimTown.can_enter(guest.state, 2).begins_with("Take the ore depot"), "guest: the town is shut, and their page says why")
	sim.state.bases.depot.held = "ours"
	await _wait(1.6)
	ok(SimTown.open(guest.state), "guest: sees it open")
	_walk(guest, SimRift.gate() + Vector2(0, 4))
	await _wait(0.3)
	guest.command("town", {"do": "enter"})
	await _wait(0.8)
	ok(SimTown.inside(sim.state, 2), "guest: goes there alone")
	_walk(guest, Town.spot("merchant"))
	await _wait(0.8)
	var table := func() -> int: return guest.state.town.goods.filter(func(o: Dictionary) -> bool: return o.kind != "pack").size()      # a pack of cards is there now and then
	ok(SimTown.near(guest.state, 2) == "merchant" and table.call() == 5, "guest: stands before Miss Margin and sees her table")
	guest.command("town", {"do": "accept", "id": "bills"})
	guest.command("town", {"do": "buy", "id": int(guest.state.town.goods[2].id)})
	await _wait(0.8)
	ok(guest.state.players[2].town.on.has("bills") and table.call() == 4 and float(guest.state.companies[1].cash) < 50000.0, "guest: takes a quest and buys something")
	_walk(guest, Town.spot("chef"))
	await _wait(0.4)
	c.stock.pizza = 8
	guest.command("town", {"do": "meal", "id": "lunch"})
	await _wait(0.8)
	ok(Boons.stat(Sim.look(guest.state, 2), "hp") == 25.0 and Boons.stat(Sim.look(host.state, 1), "hp") == 25.0, "the meal a guest buys counts for both, on both machines")
	for s: Session in [guest, host]:
		s.stop()
	await _wait(0.3)
