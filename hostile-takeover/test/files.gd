extends SceneTree
## The company files (sim/files.gd): where each one is, the sealed lair, nobody can get stuck, saves old and new, lessons and versus.
## godot --headless --path . -s test/files.gd

const Raid := preload("res://sim/raid.gd")
const Files := preload("res://sim/files.gd")
const Specials := preload("res://combat/specials.gd")
const DT := 1.0 / 30.0
var bad := 0


func ok(yes: bool, what: String) -> void:
	print(("ok     " if yes else "FAILED ") + what)
	bad += 0 if yes else 1


func _init() -> void:
	_found()
	_sealed()
	_edges()
	_big_team()
	_never_stuck()
	_saves()
	_elsewhere()
	print("files: ", "all fine" if bad == 0 else "%d FAILED" % bad)
	quit(bad)


## [sim, cid, Ann the host, Bo]
func _fresh(mode := "together", sd := 7) -> Array:
	var sim := Sim.new(sd)
	sim.set_mode(mode)
	var cid := sim.add_company("Acme", false, "")
	var ann := sim.add_player(cid, "Ann", "", "blade")
	var bo := sim.add_player(cid, "Bo", "", "gun")
	sim.state.companies[cid].cash = 50000.0
	_run(sim, 0.5)
	return [sim, cid, ann, bo]


func _run(sim: Sim, seconds: float) -> Array:
	var seen := sim.drain_events()
	for i in roundi(seconds / DT):
		sim.step(DT)
		seen.append_array(sim.drain_events())
	return seen


func _stand(sim: Sim, pid: int, at: Vector2) -> void:
	sim.state.fighters[pid] = {"x": at.x, "y": at.y, "dir": 0.0, "hp": 100.0, "max": 100.0, "sta": 100.0, "mana": 0.0, "flasks": 3, "act": "idle", "act_t": 0.0,
		"down": false, "weapon": "pipe", "armor": "suit", "gun": ""}


func _again(sim: Sim) -> Sim:
	var data: Dictionary = JSON.parse_string(JSON.stringify(sim.to_save()))
	var back := Sim.new(7)
	back.from_save(data)
	return back


func _of(seen: Array, what: String) -> Array:
	return seen.filter(func(e: Dictionary) -> bool: return e.kind == "file" and e.what == what)


## The counterattack is over, and the depot has handed out everything it owes.
func _settle(sim: Sim) -> Array:
	Raid.base(sim.state).storm = {}
	return _run(sim, Sim.Spoils.APART * (Sim.Spoils.REST.size() + 0.5))


func _part(sim: Sim, kind: String) -> int:
	return range(Raid.PARTS.size()).filter(func(i: int) -> bool: return Raid.kind(i) == kind)[0]


func _burn(sim: Sim, pid: int) -> int:
	for id: int in sim.state.nests:
		if sim.state.nests[id].hp > 0.0:
			SimNests.hurt(sim, id, 99999.0, pid, "melee")
			return id
	return 0


func _leader(sim: Sim, pid: int) -> void:
	var at := sim.hq_pos(1) + Vector2(20, 0)
	var fid: int = sim.foes.spawn("crawler", at, 0)
	sim.foes.make_leader(fid, Specials.LEADERS.keys()[0], 1.0)
	sim.foes.damage(fid, 99999.0, pid, 0.0, "melee")


func _warden(sim: Sim) -> Dictionary:
	return sim.state.foes[int(sim.state.regions.hills.fid)]


func _found() -> void:
	var g := _fresh()
	var sim: Sim = g[0]
	var s := sim.state
	ok(Files.ALL.size() == Files.MOST and Files.NEED < Files.MOST, "%d files, %d needed" % [Files.MOST, Files.NEED])
	ok(Files.locked(s) and Files.count(s) == "Company files 0 of 3", "a new shared game begins sealed: %s" % Files.count(s))
	ok(SimSiege._in_region(Files._nests(s).values()[0]) and Files._nests(s).size() >= 2, "at least two nests stand in the hills")
	# the real raid: the strongbox, then the core
	var b := Raid.base(s)
	Raid._lose(sim, b, _part(sim, "crate"), 9999.0, g[2], "melee")
	var one := _of(_run(sim, 0.1), "found")
	ok(one.size() == 1 and one[0].id == "box" and one[0].pid == g[2] and one[0].n == 1, "the strongbox holds one")
	Raid._lose(sim, b, Raid.CORE, 9999.0, g[3], "melee")
	ok(_of(_run(sim, 0.1), "found").is_empty() and Files.where(s, "vault").contains("counterattack") and not Files.moved(s, "vault"), "the vault stays shut until the counterattack is over")
	var two := _of(_settle(sim), "found")
	ok(two.size() == 1 and two[0].id == "vault" and two[0].pid == g[3] and Raid.ours(s), "taking the depot gives the second, to the whole company")
	ok(Files.locked(s) and Files.why(s).ends_with("1 more company file"), "two are not enough: %s" % Files.why(s))
	_burn(sim, g[3])
	var three := _of(_run(sim, 0.1), "found")
	ok(three.size() == 1 and three[0].id == "nest" and three[0].opens and not Files.locked(s), "a nest gives the third, and that opens the lair")
	_burn(sim, g[2])
	_leader(sim, g[2])
	var rest := _of(_run(sim, 0.1), "found")
	ok(rest.size() == 2 and rest.all(func(e: Dictionary) -> bool: return not e.opens) and Files.found(s).size() == 5, "a second nest and a pack leader hold the last two: %s" % Files.count(s))
	_burn(sim, g[2])
	_leader(sim, g[2])
	ok(_of(_run(sim, 0.1), "found").is_empty() and Files.found(s).size() == 5 and Files.spots(s, g[1]).is_empty(), "after that there is nothing left to find and nothing to point at")
	ok(not Files.find(sim, "nonsense", g[2], Vector2.ZERO), "a file that does not exist is refused")
	# the words
	for id: String in Files.ALL:
		var f: Dictionary = Files.ALL[id]
		ok(f.title.length() <= 30 and f.where != "" and f.text.length() < 340, "%s: short enough for its page (%d letters)" % [f.title, f.text.length()])


func _sealed() -> void:
	var g := _fresh()
	var sim: Sim = g[0]
	var s := sim.state
	_run(sim, 1.0)
	var f := _warden(sim)
	var fid := int(s.regions.hills.fid)
	var hp: float = f.hp
	_stand(sim, g[2], Vector2(f.x, f.y) + Vector2(4, 0))
	ok(f.get("shut", false) and f.act == "sleep", "the Warden sleeps under a seal")
	ok(sim.command(g[2], "siege", {"do": "start"}).contains("3 more company files"), "the siege says what is missing: %s" % SimSiege.can_start(s, g[2]))
	sim.drain_events()
	for how: String in ["melee", "gun", "blast", "spell"]:
		sim.foes.damage(fid, 500.0, g[2], 50.0, how)
	sim.foes.hold(fid)
	var seen := _run(sim, 2.0)
	ok(f.hp == hp and f.act == "sleep" and s.siege.is_empty(), "nothing hurts or wakes him")
	ok(_of(seen, "sealed").size() == 1, "and the player is told why, once: %d" % _of(seen, "sealed").size())
	for id: String in ["vault", "leader"]:
		Files.find(sim, id, g[3], Vector2.ZERO)
	sim.foes.damage(fid, 5.0, g[2], 0.0, "melee")
	_run(sim, 0.5)
	ok(s.siege.is_empty() and f.act == "sleep", "two files change nothing")
	Files.find(sim, "nest", g[3], Vector2.ZERO)
	_run(sim, 1.0)
	ok(not _warden(sim).has("shut") and SimSiege.can_start(s, g[2]) == "", "the third takes the seal off: %s" % SimSiege.can_start(s, g[2]))
	ok(sim.command(g[2], "siege", {"do": "start"}) == "" and SimSiege.on(s), "and the siege starts")
	g = _fresh()
	sim = g[0]
	_run(sim, 1.0)
	for id: String in ["vault", "leader", "box"]:
		Files.find(sim, id, g[3], Vector2.ZERO)
	_run(sim, 1.0)
	f = _warden(sim)
	_stand(sim, g[2], Vector2(f.x, f.y) + Vector2(4, 0))
	sim.foes.damage(int(sim.state.regions.hills.fid), 5.0, g[2], 0.0, "melee")
	_run(sim, 0.2)
	ok(SimSiege.on(sim.state), "the first blow starts it too, as before")


## The files past the third: the Warden loses a strength for each, and drops a Legendary weapon.
func _edges() -> void:
	for n in [3, 4, 5]:
		var g := _fresh()
		var sim: Sim = g[0]
		var s := sim.state
		Raid.take(sim)
		s.files = {"found": [], "free": false}
		sim.drain_events()
		for id: String in Files.ALL.keys().slice(0, n):
			Files.find(sim, id, g[2], Vector2.ZERO)
		var told := _of(sim.drain_events(), "found").map(func(e: Dictionary) -> String: return e.edge)
		ok(told == ["", "", "", "packs", "anchors"].slice(0, n), "%d files: what each one takes from him: %s" % [n, told])
		for h: Dictionary in Checks.help_cells(s, sim.world, g[1], "camp"):
			if not h.has("land") and sim.command(g[2], "build", {"kind": "camp", "x": h.x, "y": h.y}) == "":
				break
		_run(sim, 1.0)
		var f := _warden(sim)
		_stand(sim, g[2], Vector2(f.x, f.y) + Vector2(8, 0))
		sim.command(g[2], "siege", {"do": "start"})
		for i in 40:                      # nobody falls, and nobody waits a minute for the first pack
			sim.state.fighters[g[2]].hp = 100.0
			SimSiege._h(sim).pack_at = minf(SimSiege._h(sim).pack_at, s.t + 1.0)
			_run(sim, 0.2)
		var packs: int = s.foes.values().filter(func(o: Dictionary) -> bool: return o.has("pack")).size()
		ok(SimSiege.on(s) and (packs > 0) == (n < 4), "%d files: %d creatures come to help him" % [n, packs])
		SimSiege._raise(sim)
		ok(s.siege.anchors.size() == (1 if n == 5 else 3), "%d files: %d anchors rise" % [n, s.siege.anchors.size()])
		if n == 5:
			SimSiege.hurt_anchor(sim, 1, 9999.0, g[2], "melee")
			_run(sim, 0.1)
			ok(s.siege.anchors.is_empty(), "one anchor to break and it is over")
		sim.drain_events()
		var seen := []
		for i in 60:                      # his phases stop a single blow
			if SimSiege.on(s) and s.foes.has(int(s.siege.fid)):
				sim.foes.damage(int(s.siege.fid), 5000.0, g[2], 0.0, "melee")
			s.fighters[g[2]].hp = 100.0
			seen.append_array(_run(sim, 0.5))
		var won := seen.filter(func(e: Dictionary) -> bool: return e.kind == "siege" and e.what == "won")
		var item := seen.filter(func(e: Dictionary) -> bool: return e.kind == "item")
		ok(won.size() == 1 and won[0].files == n and item.size() == 1, "%d files: he falls, and the event says how many files there were" % n)
		if n == 5 and item.size() == 1:
			ok(int(item[0].item.tier) == 3, "all five: his weapon is %s" % Gear.TIERS[int(item[0].item.tier)])
		ok(Files.edge_line(s).begins_with("You have the whole" if n == 5 else "The Warden is gone"), "afterwards the page says: %s" % Files.edge_line(s))


## Five or six players must still split up: two anchors that fall together.
func _big_team() -> void:
	var g := _fresh()
	var sim: Sim = g[0]
	var s := sim.state
	for who: String in ["Cy", "Di", "Ed"]:
		sim.add_player(g[1], who, "", "blast")
	for id: String in Files.ALL:
		Files.find(sim, id, g[2], Vector2.ZERO)
	_run(sim, 1.0)
	var f := _warden(sim)
	for pid: int in s.players:
		_stand(sim, pid, Vector2(f.x, f.y) + Vector2(8, pid))
	sim.command(g[2], "siege", {"do": "start"})
	SimSiege._raise(sim)
	ok(SimSiege.big_team(sim) and s.siege.anchors.size() == 2, "five players with all five files: %d anchors" % s.siege.anchors.size())
	SimSiege.hurt_anchor(sim, 1, 9999.0, g[2], "melee")
	var seen := []
	for i in 34:
		for pid: int in s.players:
			s.fighters[pid].hp = 100.0
		seen.append_array(_run(sim, 0.5))
	var back := seen.filter(func(e: Dictionary) -> bool: return e.kind == "siege" and e.what == "anchors_back")
	ok(back.size() == 1 and back[0].text.contains("both"), "one alone comes back: %s" % (back[0].text if not back.is_empty() else "it did not"))


func _never_stuck() -> void:
	# the depot is taken without its strongbox: that file turns up at a nest
	var g := _fresh()
	var sim: Sim = g[0]
	var s := sim.state
	var b := Raid.base(s)
	Raid._lose(sim, b, Raid.CORE, 9999.0, g[2], "melee")
	_settle(sim)
	ok(Files.found(s) == ["vault"] and Files.moved(s, "box") and Files.where(s, "box").contains("moved"), "a missed strongbox: %s" % Files.where(s, "box"))
	for i in 3:
		_burn(sim, g[2])
	_run(sim, 0.1)
	ok("box" in Files.found(s) and not Files.locked(s), "three nests give both of theirs and the missed one: %s" % [Files.found(s)])
	# no nest left anywhere and no strongbox: leaders are enough
	g = _fresh()
	sim = g[0]
	s = sim.state
	Raid._lose(sim, Raid.base(s), Raid.CORE, 9999.0, g[2], "melee")
	_settle(sim)
	for id: int in s.nests:
		s.nests[id].merge({"hp": 0.0, "gone": true}, true)
	var n := 0
	while Files.locked(s) and n < 5:
		_leader(sim, g[2])
		_run(sim, 0.1)
		n += 1
	ok(n == 2 and not Files.locked(s), "with every nest gone for good two pack leaders open it: %d" % n)
	# every order in which three can be found
	var ids := Files.ALL.keys()
	var fine := true
	for a: String in ids:
		for c: String in ids:
			for d: String in ids:
				if a == c or c == d or a == d:
					continue
				var st := {"files": {"found": [a, c, d], "free": false}, "siege": {}, "regions": {"hills": {"held": "boss"}}}
				fine = fine and not Files.locked(st)
				st.files.found = [a, c]
				fine = fine and Files.locked(st)
	ok(fine, "any three open it, no two do")
	# there is always somewhere to go while it is sealed
	for sd in [1, 2, 3, 5, 8, 13]:
		g = _fresh("together", sd)
		if Files.spots(g[0].state, g[1]).size() < 3 or Files.nearest(g[0].state, g[1], g[0].hq_pos(g[1])).is_empty():
			fine = false
	ok(fine, "six lands all show places to look from the first minute")


func _saves() -> void:
	var g := _fresh()
	var sim: Sim = g[0]
	Files.find(sim, "nest", g[2], Vector2.ZERO)
	Files.find(sim, "box", g[2], Vector2.ZERO)
	var back := _again(sim)
	ok(Files.found(back.state) == ["nest", "box"] and Files.locked(back.state), "a save keeps the files and the seal")
	_run(back, 1.0)
	ok(_warden(back).get("shut", false), "and he is still sealed")
	# saves from before the files
	var old := func(change: Callable) -> Dictionary:
		var q := _fresh()
		change.call(q[0])
		q[0].state.erase("files")
		return _again(q[0]).state
	var s: Dictionary = old.call(func(_x: Sim) -> void: pass)
	ok(Files.locked(s) and Files.found(s).is_empty(), "an old save that never saw the depot has to find them")
	s = old.call(func(x: Sim) -> void: Raid._lose(x, Raid.base(x.state), Raid.CORE, 9999.0, 1, "melee"))
	ok(Files.found(s) == ["vault"] and Files.locked(s), "an old save with the depot taken has the file from it")
	s = old.call(func(x: Sim) -> void: x.state.regions.hills["fails"] = 1)
	ok(not Files.locked(s) and Files.on(s), "an old save that had fought him is never locked out again")
	s = old.call(func(x: Sim) -> void: x.state.regions.hills["camps"] = 1)
	ok(not Files.locked(s), "nor one that had a camp")
	s = old.call(func(x: Sim) -> void: x.state.regions.hills["held"] = "ours")
	ok(not Files.locked(s) and SimSiege.step_id(s, 1) == "won", "nor one that has won")


func _elsewhere() -> void:
	var g := _fresh("versus")
	ok(not Files.on(g[0].state) and not Files.locked(g[0].state) and Files.why(g[0].state) == "", "versus has no files and no seal")
	ok(not Files.find(g[0], "vault", g[2], Vector2.ZERO), "and none can be found there")
	var sim := Sim.new(7)
	ok(not Files.locked(sim.state) and Files.spots(sim.state, 1).is_empty(), "a bare game has none either")
	ok(not Files.locked({}) and Files.count({}) == "Company files 0 of 5", "a guest's empty copy does not break")
	# the net and the sizes: what a guest needs is small
	g = _fresh()
	for id: String in Files.ALL:
		Files.find(g[0], id, g[2], Vector2.ZERO)
	ok(var_to_bytes(g[0].state.files).size() < 200, "a guest is sent %d bytes for them" % var_to_bytes(g[0].state.files).size())
