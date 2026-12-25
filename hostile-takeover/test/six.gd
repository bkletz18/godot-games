extends SceneTree
## Six players: the seats, the table that is full, and what a siege asks of three, four, five and six that it does not ask of one or two.
## XDG_DATA_HOME=/tmp/six-test godot --headless --path . -s test/six.gd      (add `-- rules` for the part without the network)

const PORT := 24690
const DT := 1.0 / 30.0

var bad := 0


func ok(yes: bool, what: String) -> void:
	bad += 0 if yes else 1
	print("ok     " if yes else "FAILED ", what)


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	_seats()
	_packs()
	_anchors()
	_throws()
	if not "rules" in OS.get_cmdline_user_args():
		await _net()
	print("%d failed" % bad if bad > 0 else "all good")
	quit(1 if bad > 0 else 0)


func _team(n: int, world_seed := 7) -> Sim:
	var sim := Sim.new(world_seed)
	sim.set_mode("together")
	Sim.Raid.take(sim)                    # 5.12: camps wait for the ore depot
	var cid := sim.add_company("Acme", false, "engineer")
	for i in n:
		sim.add_player(cid, "P%d" % (i + 1), "mage", ["blade", "gun", "blast"][i % 3])
	sim.state.companies[cid].cash = 50000.0
	return sim


func _stand(sim: Sim, pid: int, at: Vector2, down := false) -> void:
	sim.state.fighters[pid] = {"x": at.x, "y": at.y, "dir": 0.0, "hp": 100.0, "max": 100.0, "sta": 100.0, "mana": 0.0, "flasks": 3, "act": "down" if down else "idle", "act_t": 0.0,
		"down": down, "weapon": "pipe", "armor": "suit", "gun": ""}


func _run(sim: Sim, seconds: float) -> Array:
	var seen := []
	for i in roundi(seconds / DT):
		sim.step(DT)
		seen.append_array(sim.drain_events())
	return seen


func _of(seen: Array, kind: String, what := "") -> Array:
	return seen.filter(func(e: Dictionary) -> bool: return e.kind == kind and (what == "" or e.get("what", "") == what))


func _build(sim: Sim, kind: String) -> int:
	var best := Vector2i(-1, -1)
	var top := -1.0
	for e: Dictionary in Checks.help_cells(sim.state, sim.world, 1, kind):
		if not e.get("land", false) and e.good > top and sim.can_build(1, kind, e.x, e.y) == "":
			top = e.good
			best = Vector2i(e.x, e.y)
	return sim.build_at(best.x, best.y) if best.x >= 0 and sim.command(1, "build", {"kind": kind, "x": best.x, "y": best.y}) == "" else 0


## A siege with n players round the Warden. Returns the sim
func _siege(n: int, camp := false) -> Sim:
	var sim := _team(n)
	if camp:
		ok(_build(sim, "camp") != 0, "a camp stands")
	_run(sim, 0.2)
	for i in n:
		_stand(sim, i + 1, World.lair("hills") + Vector2(7, 0).rotated(TAU * i / n))
	ok(sim.command(1, "siege", {"do": "start"}) == "", "%d players start the siege" % n)
	_run(sim, 2.5)
	return sim


func _seats() -> void:
	var sim := _team(6)
	var colours := {}
	for pid: int in sim.state.players:
		colours[sim.state.players[pid].color] = true
	ok(sim.state.players.size() == 6 and colours.size() == 6, "six seats, six colours")
	ok(sim.add_player(1, "P7", "mage") == 0, "no seventh")
	sim.drop_player(4)
	ok(sim.add_player(1, "P4", "mage") == 4, "whoever drops gets their seat back")
	var again := Sim.new(1)
	ok(again.from_save(JSON.parse_string(JSON.stringify(sim.to_save()))) and again.state.players.size() == 6, "six players survive saving and loading")


func _packs() -> void:
	for n: int in [2, 3, 6]:
		var sim := _siege(n, true)
		var camp := Checks.camp_at(sim.state, 1)
		sim.state.trucks[901] = {"cid": 1, "x": camp.x + 14.0, "y": camp.y, "state": "go", "load": {}, "to": 0, "hp": 100.0}
		sim.drain_events()
		for id: int in sim.state.foes.keys():      # only what comes now counts
			if id != int(sim.state.siege.fid):
				sim.state.foes.erase(id)
		sim.hid.siege.pack = []
		sim.hid.siege.pack_at = 0.0
		SimSiege._packs(sim, 1)
		var came := _of(sim.drain_events(), "siege", "pack")
		var to := came.map(func(e: Dictionary) -> String: return e.to)
		if n < SimSiege.TWO_WAYS:
			ok(to == ["road"], "%d players: one pack, for the road" % n)
		else:
			ok(to == ["road", "camp"], "%d players: a pack for the road and one for the camp (%s)" % [n, came.map(func(e: Dictionary) -> int: return e.n)])
		for k in 6:
			sim.hid.siege.pack_at = 0.0
			SimSiege._packs(sim, 1)
		var most := SimSiege.PACK_MOST_BIG if n >= SimSiege.BIG_TEAM else SimSiege.PACK_MOST
		ok(sim.hid.siege.pack.size() == most, "%d players: never more than %d at once" % [n, sim.hid.siege.pack.size()])


func _fell(sim: Sim, id: int) -> void:
	sim.hurt_anchor(id, 9999.0, 1, "melee")


func _anchors() -> void:
	for n: int in [4, 6]:
		var sim := _siege(n)
		var g: Dictionary = sim.state.siege
		g.stage = 2
		SimSiege._raise(sim)
		sim.drain_events()
		_fell(sim, 1)
		var seen := _run(sim, SimSiege.ANCHOR_WITHIN - 1.0)
		if n < SimSiege.BIG_TEAM:
			_run(sim, 3.0)
			ok(g.anchors.size() == 2 and not g.has("within"), "%d players: a broken anchor stays broken" % n)
			continue
		ok(_of(seen, "siege", "anchor")[0].within > 14.0 and g.anchors.size() == 3 and g.has("within"), "%d players: the clock runs from the first" % n)
		_fell(sim, 2)
		seen = _run(sim, 2.0)
		var up: Array = g.anchors.filter(func(a: Dictionary) -> bool: return a.hp > 0.0)
		ok(_of(seen, "siege", "anchors_back").size() == 1 and up.size() == 3 and is_equal_approx(g.anchors[0].hp, SimSiege.ANCHOR_HP * SimSiege.ANCHOR_BACK), "too slow: both come back with half their health")
		ok(sim.foes.rooted(), "and he stays rooted")
		for id: int in [1, 2, 3]:
			_fell(sim, id)
			_run(sim, 4.0)
		ok(g.anchors.is_empty() and not g.has("within") and not sim.foes.rooted(), "all three in time: gone for good")
		SimSiege._raise(sim)
		_fell(sim, 1)
		_run(sim, 1.0)
		sim.state.fighters.erase(6)
		sim.state.fighters.erase(5)
		_run(sim, SimSiege.ANCHOR_WITHIN)
		ok(g.anchors.size() == 2, "two leave: the rule leaves with them")


func _throws() -> void:
	for n: int in [1, 3, 4, 6]:
		var sim := _siege(n)
		var f: Dictionary = sim.state.foes[int(sim.state.siege.fid)]
		var seen := []
		var wrong := 0
		for i in 900:
			f.hp = f.max
			sim.step(DT)
			for e: Dictionary in sim.drain_events():
				if e.kind == "siege" and e.get("what", "") == "throw":
					seen.append(e)
					wrong += 1 if int(e.pid) == sim.foes._mind(int(sim.state.siege.fid), f).id else 0
		if n < Foes.THROW_FROM:
			ok(seen.is_empty(), "%d players: he throws nothing" % n)
		else:
			ok(seen.size() >= 2 and seen.size() <= 10 and wrong == 0, "%d players: %d throws in 30 s, none at the one he fights (%d)" % [n, seen.size(), wrong])
	# where it lands it lies, then bursts; one who stays is hurt, one who walks off is not
	var sim := _siege(4)
	var fid := int(sim.state.siege.fid)
	sim.foes._mind(fid, sim.state.foes[fid])["throw"] = 0.0
	var lay := 0.0
	for i in 150:
		sim.step(DT)
		for z: Dictionary in sim.state.zones:
			lay = maxf(lay, float(z.left)) if z.kind == "stuck" else lay
	ok(lay > 0.8 or sim.state.fighters.size() == 0, "the charge lies on the ground before it bursts (%.2f s)" % lay)


# ---------------------------------------------------------------- over the network

func _wait(s: float) -> void:
	await create_timer(s).timeout


func _net() -> void:
	var all: Array[Session] = []
	for i in 7:
		var box := Node.new()
		box.name = "N%d" % i
		root.add_child(box)
		set_multiplayer(MultiplayerAPI.create_default_interface(), box.get_path())
		var s := Session.new()
		s.name = "Session"
		s.port = PORT
		box.add_child(s)
		all.append(s)
	var host := all[0]
	host._practice = true                 # nothing of this test is saved
	ok(host.play({"name": "Acme", "me": "P0", "seed": 5, "ceo": "engineer", "klass": "blade"}, true) == "", "hosting")
	host._practice = true
	for i in range(1, 6):
		all[i].join("127.0.0.1", {"me": "P%d" % i, "ceo": "mage", "klass": ["blade", "gun", "blast"][i % 3]})
		await _wait(0.6)
	await _wait(1.0)
	ok(host.state.players.size() == 6 and range(1, 6).all(func(i: int) -> bool: return all[i].my_pid == i + 1), "five guests sit down with the host")
	var why := []
	all[6].ended.connect(func(w: String) -> void: why.append(w))
	all[6].join("127.0.0.1", {"me": "P6", "ceo": "mage", "klass": "gun"})
	await _wait(1.5)
	ok(host.state.players.size() == 6 and why == ["That game is full"], "one too many is told so: %s" % [why])
	var fs := []
	for i in 6:
		var f := Fighter.new(all[i].my_pid, Sim.look(all[i].state, all[i].my_pid))
		f.pos = host.sim.hq_pos(1) + Vector2(3.0 * i, 6)
		fs.append(f)
	for k in 20:
		for i in 6:
			all[i].fighter(fs[i].to_net(), [])
		await _wait(0.05)
	ok(all.slice(0, 6).all(func(s: Session) -> bool: return s.state.fighters.size() == 6), "everybody sees six fighters")
	all[3].stop()
	await _wait(1.5)
	ok(not host.state.players[4].on and all[6].my_pid == 0, "one drops")
	why.clear()
	all[6].join("127.0.0.1", {"me": "P3", "ceo": "mage"})
	await _wait(1.5)
	ok(all[6].my_pid == 4 and host.state.players[4].on, "and comes back to their seat from another machine")
	for s in all:
		s._practice = true
		s.stop()
