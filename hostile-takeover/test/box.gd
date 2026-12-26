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
	_holds()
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


func _boons() -> void:
	var fine := true
	var p := {}
	ok(Boons.give(p, "town", "edge", 1) and not Boons.give(p, "town", "edge", 1) and not Boons.give(p, "town", "nonsense", 0) and p.boons.size() == 1 and Boons.has(p, "edge"), "each lasting thing counts once, and nonsense not at all")
	var all := {"boons": Boons.TOWN.keys().map(func(id: String) -> Dictionary: return {"from": "town", "id": id, "tier": Boons.TOWN[id].tier})}
	for what: String in Boons.MOST:
		fine = fine and absf(Boons.stat(all, what)) <= absf(Boons.MOST[what]) + 0.001
	ok(fine, "with everything at once nothing goes past its ceiling")
	# a fighter
	var a := Fighter.new(1, _look([], {"skills": {"health": 2}}))
	var b := Fighter.new(1, _look([{"from": "town", "id": "marrow", "tier": 1}], {"skills": {"health": 2}}))
	ok(is_equal_approx(b.max_hp - a.max_hp, 20.0), "health from skills and from boons is one sum")
	b.set_gear({"kit": []})
	ok(is_equal_approx(b.max_hp - a.max_hp, 20.0), "and it stays when only the kit changes")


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


## The packs out of boxes. The first pack everybody starts with is a Basic one
func _packs(sim: Sim, pid: int) -> Array:
	return Packs.of(sim.state.players[pid]).filter(func(x: Dictionary) -> bool: return x.kind != "basic").map(func(x: Dictionary) -> Array: return [x.kind, x.world])


func _of(seen: Array, what: String) -> Array:
	return seen.filter(func(e: Dictionary) -> bool: return e.kind == "box" and e.what == what)


## Which boss leaves which pack
func _holds() -> void:
	var sim := _fresh()
	var fine := true
	for x: Array in [["warden", "legend", 3], ["repo", "legend", 3], ["foreman", "legend", 3], ["board", "legend", 3], ["rift3", "rare", 2], ["rift6", "rare", 2], ["rift9", "legend", 3]]:
		var id := Box.drop(sim, sim.hq_pos(1) + Vector2(0, 9), x[0], [1, 2])
		var b: Dictionary = sim.state.boxes[id]
		_stand(sim, 1, Vector2(b.x, b.y))
		fine = fine and b.pack == x[1] and sim.command(1, "box", {"id": id}) == "" and b["for"][1].id == x[1] and b["for"][1].tier == x[2]
		fine = fine and range(200).all(func(_i: int) -> bool: return Packs.tier(x[1], true, randf()) >= x[2])      # the light never promises too much
		var show := Box.prize(x[1])
		fine = fine and show.title != "" and show.about != "" and ResourceLoader.exists("res://assets/art/%s.png" % show.icon)
	ok(fine, "a boss leaves a Legendary pack, the Rift a Rare one down to depth 6, and the last card is never less than the light says")


func _boss() -> void:
	var sim := _fresh()
	var lair := World.lair("hills")
	for pid: int in [1, 2]:
		_stand(sim, pid, lair + Vector2(pid * 2.0, 6.0))
	Sim.Files.open(sim)                   # the lair needs no company files here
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
	ok(_packs(sim, 1).is_empty(), "nothing is theirs while the light climbs")
	seen = _run(sim, Box.SHOW + 0.3)
	ok(_of(seen, "got").size() == 1 and _packs(sim, 1) == [["legend", "hills"]] and _packs(sim, 2).is_empty(), "then a Legendary pack of the hills is, and only for who opened it")
	ok(seen.filter(func(e: Dictionary) -> bool: return e.kind == "pack" and e.what == "got" and e.from == "box" and e.pid == 1).size() == 1, "and the pack's own event says it came out of a box, so it is put into their hands")
	seen = _run(sim, Box.STAYS + 1.0)
	ok(_of(seen, "home").size() == 1 and _of(seen, "home")[0].who == [2] and Vector2(b.x, b.y).distance_to(sim.hq_pos(1)) < 20.0, "what Bo left is brought to headquarters")
	_stand(sim, 2, Vector2(b.x, b.y) + Vector2(1, 1))
	ok(sim.command(2, "box", {"id": id}) == "", "Bo opens it there")
	_run(sim, Box.SHOW + Box.GONE + 1.0)
	ok(_packs(sim, 2) == [["legend", "hills"]] and Box.all(sim.state).is_empty(), "still a pack of the hills, and the empty box goes away")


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
	var again := Sim.new(1)
	ok(again.from_save(sim.to_save()), "a save in the middle of a draw loads")
	_run(again, Box.SHOW + 0.5)
	ok(_packs(again, 1).size() == 1 and Box.waits(again.state.boxes[id], 2), "Ann gets the pack, and Bo's turn is kept")
	sim.drop_player(2)
	_run(sim, Box.STAYS + 1.0)
	ok(b.home and Box.waits(b, 2), "somebody who left still has a pack waiting at headquarters")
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
	ok(heard.said.slice(1) == ["", "You had your pack"], "a second press gives no second draw: %s" % [heard.said])
	await _wait(Box.SHOW + 0.5)
	ok(_packs(host.sim, 2).size() == 1 and _packs(host.sim, 1).is_empty() and Packs.of(guest.state.players[2]).any(func(x: Dictionary) -> bool: return x.kind == "legend"), "the pack is the guest's and nobody else's, on both machines")
	var mine: Dictionary = Packs.of(guest.state.players[2])[0]
	var bag: int = host.state.players[2].deck.bag.size() if host.state.players[2].get("deck", {}).has("bag") else 0
	for i in 160:                         # out of the fight: nobody rips a pack in the middle of one
		if SimPacks.can_open(guest.state, 2) == "":
			break
		guest.fighter(fb.to_net(), [])
		await _wait(0.05)
	guest.command("pack", {"id": int(mine.id)})
	await _wait(0.6)
	ok(_packs(host.sim, 2).is_empty() and mine.kind == "legend", "and the guest rips it: %d cards more" % [(host.state.players[2].deck.bag.size() if host.state.players[2].get("deck", {}).has("bag") else 0) - bag])
	ok(heard.what == ["drop0", "open2", "got2"], "the guest heard all of it once: %s" % [heard.what])
	guest.stop()
	host.stop()
