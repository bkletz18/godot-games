extends SceneTree
## The mystery box after a boss (sim/box.gd) and the things it leaves with a player (data/boons.gd).
## godot --headless --path . -s test/box.gd

const DT := 1.0 / 30.0
const Box := preload("res://sim/box.gd")
var bad := 0


func ok(yes: bool, what: String) -> void:
	print(("ok    " if yes else "FAIL  ") + what)
	bad += 0 if yes else 1


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	_boons()
	_draws()
	_boss()
	_deep()
	_kept()
	await _net()
	print("box: ", "all fine" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)


func _look(boons: Array, more := {}) -> Dictionary:
	var l := {"cid": 1, "weapon": "sabre", "armor": "suit", "gun": "pistol", "spells": ["bolt", "frost", "chain", "heal"], "kit": [], "klass": "blade", "skills": {}, "hone": {}, "boons": boons}
	l.merge(more, true)
	return l


func _all(from: Dictionary) -> Array:
	return from.keys().map(func(id: String) -> Dictionary: return {"from": "box", "id": id, "tier": from[id].tier})


func _boons() -> void:
	var fine := true
	var tiers := {}
	for id: String in Boons.BOX:
		var d: Dictionary = Boons.BOX[id]
		tiers[d.tier] = int(tiers.get(d.tier, 0)) + 1
		fine = fine and d.add.keys().all(func(k: String) -> bool: return Boons.MOST.has(k)) and Art.tex(d.icon) != null and ResourceLoader.exists("res://assets/art/%s.png" % d.icon)
	ok(fine, "every item has a picture and only gives what has a ceiling")
	ok(tiers.size() == Boons.TIERS.size(), "there is something in each of the six tiers: %s" % tiers)
	var p := {}
	ok(Boons.give(p, "box", "mug", 0) and not Boons.give(p, "box", "mug", 0) and not Boons.give(p, "box", "nonsense", 0) and p.boons.size() == 1 and Boons.has(p, "mug"), "each thing counts once, and nonsense not at all")
	var all := {"boons": _all(Boons.BOX)}
	fine = true
	for what: String in Boons.MOST:
		fine = fine and absf(Boons.stat(all, what)) <= absf(Boons.MOST[what]) + 0.001
	ok(fine and is_equal_approx(Boons.stat(all, "melee"), 0.2) and Boons.used(all, "melee") == 1.0 and not Boons.gains(all, {"melee": 0.1}), "with everything at once nothing goes past its ceiling, and a shop can ask")
	# a fighter
	var a := Fighter.new(1, _look([], {"skills": {"health": 2}}))
	var b := Fighter.new(1, _look([{"from": "box", "id": "belt", "tier": 1}, {"from": "box", "id": "vest", "tier": 3}], {"skills": {"health": 2}}))
	ok(is_equal_approx(b.max_hp - a.max_hp, 37.0), "health from skills and from boons is one sum")
	b.set_gear({"kit": []})
	ok(is_equal_approx(b.max_hp - a.max_hp, 37.0), "and it stays when only the kit changes")
	a.hp = 50.0
	b.hp = 50.0
	a._harm(20.0, 0, {}, [])
	b._harm(20.0, 0, {}, [])
	ok(is_equal_approx((50.0 - b.hp) / (50.0 - a.hp), 0.88), "the vest takes 12% off a blow")
	var c := Fighter.new(1, _look([{"from": "box", "id": "parachute", "tier": 5}]))
	c._harm(9999.0, 0, {}, [])
	ok(not c.down and is_equal_approx(c.hp, c.max_hp * Boons.SECOND_HP), "the parachute catches a killing blow")
	c._harm(9999.0, 0, {}, [])
	ok(c.down, "but not the next one")


func _fresh() -> Sim:
	var sim := Sim.new(7)
	sim.set_mode("together")
	var cid := sim.add_company("Acme", false, "")
	sim.add_player(cid, "Ann", "", "blade")
	sim.add_player(cid, "Bo", "", "gun")
	for pid: int in [1, 2]:
		_stand(sim, pid, sim.hq_pos(cid) + Vector2(pid * 2.0, 8.0))
	_run(sim, 0.2)
	return sim


func _run(sim: Sim, seconds: float) -> Array:
	var seen := sim.drain_events()
	for i in roundi(seconds / DT):
		sim.step(DT)
		seen.append_array(sim.drain_events())
	return seen


func _stand(sim: Sim, pid: int, at: Vector2) -> void:
	sim.state.fighters[pid] = {"x": at.x, "y": at.y, "dir": 0.0, "hp": 100.0, "max": 100.0, "sta": 100.0, "mana": 0.0, "flasks": 3, "act": "idle", "act_t": 0.0,
		"down": false, "weapon": "pipe", "armor": "suit", "gun": ""}


func _of(seen: Array, what: String) -> Array:
	return seen.filter(func(e: Dictionary) -> bool: return e.kind == "box" and e.what == what)


func _draws() -> void:
	var fine := true
	for of: String in Box.ODDS:
		var sum := 0
		for n: int in Box.ODDS[of]:
			sum += n
		fine = fine and sum == 100 and Box.ODDS[of].size() == Boons.TIERS.size()
	ok(fine, "the odds of every boss add up to 100")
	var n := [0, 0, 0, 0, 0, 0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 10000:
		n[Box.draw(_look([]), "warden", rng.randf(), rng.randf()).tier] += 1
	fine = true
	for t in 6:
		fine = fine and absf(n[t] / 100.0 - Box.ODDS.warden[t]) < 1.5
	ok(fine, "10,000 draws from the Warden's box come out as the odds say: %s" % [n])
	fine = true
	for i in 500:
		fine = fine and Boons.BOX[Box.draw(_look([], {"gun": ""}), "warden", rng.randf(), rng.randf()).id].get("for", "") != "gun"
	ok(fine, "without a gun nobody draws a thing for guns")
	var p := _look([])
	var got := 0
	while true:
		var d := Box.draw(p, "warden", rng.randf(), rng.randf())
		if d.is_empty() or got > 50:
			break
		if not Boons.give(p, "box", d.id, d.tier):
			break
		got += 1
	ok(got > 12 and got <= Boons.BOX.size() and Box.draw(p, "warden", 0.5, 0.5).is_empty(), "nobody draws the same thing twice: %d draws, then nothing is left" % got)


func _boss() -> void:
	var sim := _fresh()
	var lair := World.lair("hills")
	for pid: int in [1, 2]:
		_stand(sim, pid, lair + Vector2(pid * 2.0, 6.0))
	SimSiege.start(sim, 1)
	_run(sim, 0.5)
	var fid := int(sim.state.siege.fid)
	ok(sim.foes.st.foes.has(fid), "the siege is on")
	sim.drain_events()
	for i in 400:
		if sim.state.foes.get(fid, {}).get("hp", 0.0) <= 0.0:
			break
		sim.foes.damage(fid, 900.0, 1, 0.0, "melee")
		sim.step(DT)
	var seen := _run(sim, 0.3)
	ok(sim.state.regions.hills.held == "ours", "the Warden falls")
	ok(Box.all(sim.state).size() == 1, "and leaves one box")
	if Box.all(sim.state).is_empty():
		return
	var id: int = sim.state.boxes.keys()[0]
	var b: Dictionary = sim.state.boxes[id]
	var at := Vector2(b.x, b.y)
	ok(at.distance_to(lair) < 40.0 and b["for"].keys() == [1, 2], "near where he fell, with a turn for each player")
	for f: int in sim.state.foes.keys():
		sim.state.foes.erase(f)
	_stand(sim, 1, at + Vector2(30, 0))
	ok(sim.command(1, "box", {"id": id}) != "", "not from far away")
	_stand(sim, 1, at + Vector2(1.5, 1))
	sim.state.fighters[1].down = true
	ok(sim.command(1, "box", {"id": id}) != "", "not lying down")
	sim.state.fighters[1].down = false
	ok(Box.near(sim.state, 1, at + Vector2(1, 1)) == id and sim.command(1, "box", {"id": id}) == "", "but standing next to it")
	ok(sim.command(1, "box", {"id": id}) != "", "once")
	ok(sim.command(1, "box", {"id": 99999}) != "" and sim.command(1, "box", {}) != "", "nonsense is refused")
	ok(Boons.of(sim.state.players[1]).is_empty(), "nothing is theirs while the light climbs")
	seen = _run(sim, Box.SHOW + 0.3)
	ok(_of(seen, "got").size() == 1 and Boons.of(sim.state.players[1]).size() == 1 and Boons.of(sim.state.players[2]).is_empty(), "then one thing is, and only for who opened it")
	ok(Sim.look(sim.state, 1).get("boons", []).size() == 1, "the fighter is made with it")
	seen = _run(sim, Box.STAYS + 1.0)
	ok(_of(seen, "home").size() == 1 and _of(seen, "home")[0].who == [2] and Vector2(b.x, b.y).distance_to(sim.hq_pos(1)) < 20.0, "what Bo left is brought to headquarters")
	_stand(sim, 2, Vector2(b.x, b.y) + Vector2(1, 1))
	ok(sim.command(2, "box", {"id": id}) == "", "Bo opens it there")
	_run(sim, Box.SHOW + Box.GONE + 1.0)
	ok(Boons.of(sim.state.players[2]).size() == 1 and Box.all(sim.state).is_empty(), "and the empty box goes away")


func _deep() -> void:
	var sim := _fresh()
	sim.state.rift = {"seed": 5, "depth": 3, "phase": "boss", "left": 0, "party": [1], "bag": {1: {}}, "items": {1: []}, "t0": 0.0, "chests": []}
	sim.hid.rift = {"waves": [], "at": 0.0, "fids": [], "since": 0.0, "boss": false, "gone": {1: 0.0}, "big": 0}
	sim.world.follow(sim.state)
	_stand(sim, 1, World.rift_door())
	SimRift._clear(sim)
	ok(Box.all(sim.state).size() == 1, "the elite at depth 3 leaves a box")
	var id: int = sim.state.boxes.keys()[0]
	var b: Dictionary = sim.state.boxes[id]
	ok(World.in_rift(Vector2(b.x, b.y)) and b["for"].keys() == [1], "down there, for those who are down there")
	ok(sim.command(1, "rift", {"do": "deeper"}) == "", "deeper without opening it")
	_run(sim, 0.4)
	ok(b.home and Box.waits(b, 1) and not World.in_rift(Vector2(b.x, b.y)), "it waits at headquarters")
	sim.state.rift.depth = 3
	SimRift._clear(sim)
	ok(Box.all(sim.state).size() == 1, "the same depth gives no second one")


func _kept() -> void:
	var sim := _fresh()
	var id := Box.drop(sim, sim.hq_pos(1) + Vector2(0, 9), "board", [1, 2])
	var b: Dictionary = sim.state.boxes[id]
	_stand(sim, 1, Vector2(b.x, b.y))
	sim.command(1, "box", {"id": id})
	var was: Dictionary = b["for"][1].duplicate()
	var again := Sim.new(1)
	ok(again.from_save(sim.to_save()), "a save in the middle of a draw loads")
	_run(again, Box.SHOW + 0.5)
	ok(was.id != "" and Boons.has(again.state.players[1], was.id) and Box.waits(again.state.boxes[id], 2), "Ann gets what she drew, and Bo's turn is kept")
	var versus := Sim.new(3)
	versus.add_company("A", false, "")
	ok(Box.drop(versus, Vector2(50, 50), "warden", [1]) == 0, "rival companies don't have boxes")


# ---------------------------------------------------------------- a host and a guest over the real network path

func _session(name: String) -> Session:
	var top := Node.new()
	top.name = name
	root.add_child(top)
	set_multiplayer(MultiplayerAPI.create_default_interface(), top.get_path())
	var s := Session.new()
	s.name = "Session"
	s.port = 24677
	top.add_child(s)
	return s


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _net() -> void:
	var host := _session("A")
	host._practice = true                 # nothing of this test is saved
	ok(host.play({"name": "Acme", "me": "Ann", "seed": 5, "ceo": "engineer"}, true) == "", "hosting")
	host._practice = true
	var guest := _session("B")
	guest.join("127.0.0.1", {"me": "Bob", "ceo": "engineer"})
	await _wait(2.0)
	ok(guest.my_pid == 2, "a guest at the table")
	var heard := {"what": [], "said": []}
	guest.events.connect(func(list: Array) -> void: heard.what.append_array(list.filter(func(e: Dictionary) -> bool: return e.kind == "box").map(func(e: Dictionary) -> String: return "%s%d" % [e.what, int(e.get("pid", 0))])))
	guest.reply.connect(func(text: String) -> void: heard.said.append(text))
	var hs := host.sim
	var at := hs.hq_pos(1) + Vector2(0, 9)
	var fb := Fighter.new(2, Sim.look(guest.state, 2))
	fb.pos = at + Vector2(20, 0)
	var hp: float = fb.max_hp
	hs.emit_event({"kind": "boss", "what": "dead", "boss": "warden", "at": at, "cid": 1})
	for i in 14:
		guest.fighter(fb.to_net(), [])
		await _wait(0.05)
	ok(Box.all(guest.state).size() == 1, "the guest sees the box the boss left")
	var id: int = guest.state.boxes.keys()[0]
	var b: Dictionary = guest.state.boxes[id]
	ok(Box.waits(b, 1) and Box.waits(b, 2) and Box.near(guest.state, 2, fb.pos) == 0, "one draw each, but not from over there")
	guest.command("box", {"id": id})
	await _wait(0.5)
	ok(heard.said == ["Walk up to the box first"] and Box.waits(host.state.boxes[id], 2), "the host says no to a guest who is too far away: %s" % [heard.said])
	fb.pos = Vector2(b.x, b.y) + Vector2(1.5, 0)
	for i in 14:
		guest.fighter(fb.to_net(), [])
		await _wait(0.05)
	ok(Box.near(guest.state, 2, fb.pos) == id, "standing at it, the guest can open it")
	guest.command("box", {"id": id})
	guest.command("box", {"id": id})
	await _wait(0.7)
	var g: Dictionary = guest.state.boxes[id]["for"][2]
	ok(not g.is_empty() and not g.got and not Box.waits(guest.state.boxes[id], 2) and Box.waits(guest.state.boxes[id], 1), "the light climbs on the guest's screen, the host's own draw is still there")
	ok(heard.said.slice(1) == ["", "You had your draw"], "a second press gives no second draw: %s" % [heard.said])
	g = host.state.boxes[id]["for"][2]
	g.id = "belt"                         # one that is easy to see on a fighter
	g.tier = Boons.BOX.belt.tier
	await _wait(Box.SHOW + 0.5)
	ok(Boons.has(guest.state.players[2], "belt") and not Boons.has(guest.state.players[1], "belt") and Boons.has(host.state.players[2], "belt"), "it is the guest's and nobody else's, on both machines")
	ok(Fighter.new(2, Sim.look(guest.state, 2)).max_hp > hp, "and the guest's own fighter is stronger for it: %d health, %d before" % [Fighter.new(2, Sim.look(guest.state, 2)).max_hp, hp])
	ok(heard.what == ["drop0", "open2", "got2"], "the guest heard all of it once: %s" % [heard.what])
	guest.stop()
	host.stop()
