extends SceneTree
## A whole run by four new players over the network, from the title page's rules to the fallen Warden: the goal card, the free factory, class items, the ore depot,
## its prize and the counterattack, camp, mortar, siege, breaker shell, the victory and the summary, with one player who drops out and comes back.
## Every order comes from the next player in turn, worked out from what that player's own machine knows. Fights are only stood in for (test/raid_wins.gd, test/sim_party.gd
## fight them): the blows come from all four. Time runs FASTER, so it takes a few minutes.
## XDG_DATA_HOME=/tmp/four-test godot --headless --path . -s test/four.gd [-- seed]

const PORT := 24710
const FASTER := 10.0
const LIMIT := 3600.0                  # game seconds for the whole run
const WALK := 7.0

var bad := 0
var all: Array[Session] = []
var at: Array = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var act: Array = ["idle", "idle", "idle", "idle"]
var said: Array = []
var land_: World                       # the same on every machine
var seen: Array = [{}, {}, {}, {}]     # what each machine heard: "kind:what" -> how often
var won := {}


func ok(yes: bool, what: String) -> void:
	bad += 0 if yes else 1
	print("ok     " if yes else "FAILED ", what)


func _init() -> void:
	_go.call_deferred()


## Game seconds. All four stand where they are meanwhile, and creatures of the Land die.
func wait(sec: float) -> void:
	var host := all[0]
	var end: float = host.state.t + sec
	while host.state.t < end:
		for i in 4:
			if all[i].my_pid > 0 and all[i].role != Session.Role.NONE:
				var p: Vector2 = at[i] + Vector2(i * 1.2, 0)
				all[i].fighter({"x": p.x, "y": p.y, "dir": 0.0, "hp": 100.0, "max": 100.0, "sta": 100.0, "mana": 50.0, "act": act[i], "act_t": 0.0, "down": false, "weapon": "pipe", "gun": "", "armor": "", "shield": 0.0}, [])
		for fid: int in host.state.foes.keys():
			if host.state.foes.has(fid) and host.state.foes[fid].kind != "warden" and int(host.state.foes[fid].cid) == 0 and not host.state.foes[fid].get("storm", false):
				host.sim.foes.hurt(fid, 3.0, 0)
		await physics_frame


## One player gives an order and waits for the answer. "" = done
func order(i: int, what: String, args := {}) -> String:
	said.clear()
	all[i].command(what, args)
	await wait(0.7)
	for k in 40:
		if not said.is_empty():
			break
		await wait(0.2)
	return String(said[0]) if not said.is_empty() else "no answer"


func best(cells: Array) -> Dictionary:
	var top := {}
	for h: Dictionary in cells:
		if not h.has("land") and (top.is_empty() or h.good > top.good):
			top = h
	return top


func put(i: int, kind: String, only := Callable()) -> String:
	var cells: Array = Checks.help_cells(all[i].state, land_, 1, kind)
	if only.is_valid():
		cells = cells.filter(only)
	var p := best(cells)
	return "no spot" if p.is_empty() else await order(i, "build", {"kind": kind, "x": p.x, "y": p.y})


func go(to: Vector2) -> void:
	await wait(at[0].distance_to(to) / WALK)
	for i in 4:
		at[i] = to


func _go() -> void:
	var land := 5
	for a: String in OS.get_cmdline_user_args():
		land = int(a)
	Session.folder = "user://four/"
	DirAccess.make_dir_recursive_absolute(Session.folder)
	for f in DirAccess.get_files_at(Session.folder + Session.RUNS):
		DirAccess.remove_absolute(Session.folder + Session.RUNS + "/" + f)
	for i in 4:
		var box := Node.new()
		box.name = "N%d" % i
		root.add_child(box)
		set_multiplayer(MultiplayerAPI.create_default_interface(), box.get_path())
		var s := Session.new()
		s.name = "Session"
		s.port = PORT
		box.add_child(s)
		all.append(s)
		s.reply.connect(func(t: String) -> void: said.append(t))
		s.events.connect(func(list: Array) -> void:
			for e: Dictionary in list:
				var k := "%s:%s" % [e.kind, e.get("what", "")]
				seen[i][k] = int(seen[i].get(k, 0)) + 1
				if k == "siege:won":
					won[i] = e)
	var host := all[0]
	ok(host.play({"name": "Acme", "me": "Ann", "seed": land, "klass": "blade"}, true) == "", "Ann hosts")
	for i in range(1, 4):
		all[i].join("127.0.0.1", {"me": ["", "Bob", "Cy", "Dee"][i], "klass": ["", "gun", "blast", "blade"][i]})
		await create_timer(1.0).timeout
	ok(host.state.players.size() == 4 and range(4).all(func(i: int) -> bool: return all[i].my_pid == i + 1), "four sit at the table")
	land_ = host.sim.world
	Engine.time_scale = FASTER
	for i in 4:
		at[i] = host.sim.hq_pos(1) + Vector2(0, 6)
	await wait(2.0)

	# the goal card, then the hills line, each step by the next player
	var turn := 0
	var log := []
	var stuck := ""
	var asked := {}                       # what somebody was already told to do for their class
	while host.state.t < LIMIT and stuck == "":
		await wait(3.0)
		turn = (turn + 1) % 4
		var s: Dictionary = all[turn].state
		var pid := all[turn].my_pid
		var what := ""
		var r := ""
		if not s.get("guide_done", false):
			var k := Guide.look(s, land_, 1, pid)
			var g := {}
			for id: String in Guide.steps(s):
				if not Guide.done(k, id):
					g = Guide.todo(k, id)
					break
			if g.is_empty() or g.cost > s.companies[1].cash:
				continue
			what = String(g.get("pick", g.id))
			match what:
				"claim": r = await order(turn, "claim", {"cx": g.plot.x, "cy": g.plot.y})
				"tractor": r = await order(turn, "machine")
				"skill": r = await order(turn, "learn", {"id": ["blade", "gun", "blast", "blade"][turn] + "_v1"})
				"weapon": r = await order(turn, "gear", {"id": "sabre"})
				"hunt":
					await wait(30.0)
					host.state.companies[1]["hunts"] = 1
				_:
					var ore := "iron_ore" if String(g.get("place", "")).contains("iron") else "coal" if String(g.get("place", "")).contains("coal") else ""
					r = await put(turn, what, (func(h: Dictionary) -> bool: return not h.has("land") and Guide.under(k, h.x, h.y) == ore) if what == "drill" and ore != "" else Callable())
		else:
			what = SimSiege.step_id(s, 1)
			if not String(host.state.get("work", {}).get("pick", "-")) in ["-", "night", "none", "short", "thick", "roads"] and not seen[0].has("work:pick"):
				log.append("work orders %s" % clock())
				var offer: String = host.state.work.offer[0]
				var no := await order(0, "work", {"id": offer})
				ok(no == "" and host.state.work.pick == offer, "the host takes a work order: %s %s" % [offer, no])
			match what:
				"factory": r = await put(turn, "factory")
				"depot":
					ok(await _depot(), "the depot is raided, taken and held by four")
				"camp", "mortar":
					if Defs.BUILDS[what].cost > s.companies[1].cash:
						continue
					if what == "camp":
						await go(World.lair("hills") + Vector2(0, 40))
						await wait(1.0)
					r = await put(turn, what)
				"files":                              # what the depot did not give lies in a nest: a guest destroys one
					var spot := Sim.Files.nearest(s, 1, at[turn])
					ok(not spot.is_empty(), "the screen shows where to look: %s" % [spot.get("what", "nowhere")])
					if spot.is_empty():
						break
					await go(spot.at + Vector2(3, 0))
					for id: int in s.nests:
						if spot.at.distance_to(Vector2(s.nests[id].x, s.nests[id].y)) < 1.0:
							SimNests.hurt(host.sim, id, 9999.0, turn + 1, "melee")
					await wait(1.0)
					ok(range(4).all(func(i: int) -> bool: return Sim.Files.found(all[i].state) == Sim.Files.found(s) and seen[i].has("file:found")), "all four have the same files: %s" % [Sim.Files.found(s)])
				"start":
					break
				_:
					stuck = "step " + what
		if r != "":
			if r in ["That spot is taken"] or r.contains("already") or r.contains("have it"):
				continue
			asked[what] = int(asked.get(what, 0)) + 1
			if asked[what] > 6:
				stuck = "%s on %s" % [r, what]
			continue
		asked.erase(what)
		log.append("%s by %d %s" % [what, turn + 1, clock()])
	print("       ", ", ".join(log))
	ok(stuck == "" and SimSiege.step_id(host.state, 1) == "start", "every step the screen asks for can be done, up to the siege%s" % ("" if stuck == "" else ": " + stuck))
	if stuck == "":
		await _siege()
	Engine.time_scale = 1.0
	for s in all:
		s.stop()
	print("four: all fine" if bad == 0 else "%d failed" % bad)
	quit(1 if bad > 0 else 0)


func clock() -> String:
	return Sim.Diary.clock(all[0].state.t)


## All four stand on the free ground beside a part, on the side they come from.
func _beside(sim: Sim, b: Dictionary, i: int) -> void:
	var c: Rect2i = Sim.Raid.cells(b, i)
	var from: Vector2 = at[0]
	var best := Vector2.INF
	for q: Vector2i in Checks.rim(c.position.x, c.position.y, c.size):
		var p := (Vector2(q) + Vector2.ONE * 0.5) * Defs.CELL
		if not sim.world.blocked(q.x, q.y) and Sim.Raid.solid(sim.state, q) < 0 and (best == Vector2.INF or p.distance_to(from) < best.distance_to(from)):
			best = p
	for k in 4:
		at[k] = best


func _depot() -> bool:
	var sim := all[0].sim
	var b := Sim.Raid.base(sim.state)
	await go(Sim.Raid.at_of(b, 14) + Sim.Raid.out_way(b) * 12.0)
	await wait(2.0)
	act = ["swing1", "shoot", "idle", "swing1"]
	# 6.2: the yard, then every room, the bells in their order, the Foreman and the core, with all four beside each thing in turn
	var parts := [14, 15, 16, Sim.Raid.FRONT, 12, 20, 26, 18, 29, 13, 27, 17, 19, 30, 34, Sim.Raid.CRATE, 11]
	parts.append_array(b.order.map(func(k: int) -> int: return Sim.Raid.BELL + k))
	for i: int in parts:
		_beside(sim, b, i)
		await wait(0.4)
		var bell := Sim.Raid.kind(i) == "bell"
		var tries := 0
		while (tries < 1 if bell else Sim.Raid.alive(b, i) and tries < 40):
			Sim.Raid.hurt(sim, i, 9000.0 if i == Sim.Raid.FRONT else 400.0, 1 + tries % 4, "melee")
			tries += 1
			await wait(0.3)
	ok(not Sim.Raid.alive(b, Sim.Raid.VAULT) and range(4).all(func(i: int) -> bool: return seen[i].has("base:ring")), "the bells open the ballroom, and all four hear them")
	for i in 4:
		at[i] = Sim.Raid.Halls.spot(Vector2(32, 25))
	await wait(1.0)
	ok(b.boss == "up" and range(4).all(func(i: int) -> bool: return Sim.Raid.boss_of(all[i].state).get("kind", "") == Sim.Raid.BOSS), "the Foreman stands before all four")
	for n in 200:
		if b.boss == "dead":
			break
		var f := Sim.Raid.boss_of(sim.state)
		if f.has("ward"):
			Sim.Raid.shell(sim, Vector2(f.x, f.y), SimSiege.CANNON_R, SimSiege.CANNON_DMG, 1, true)
		sim.foes.damage(int(b.bfid), 400.0, 1 + n % 4, 0.0, "melee")
		await wait(0.2)
	ok(b.boss == "dead", "and falls")
	_beside(sim, b, Sim.Raid.CORE)
	await wait(0.4)
	for n in 200:
		if Sim.Raid.ours(sim.state):
			break
		Sim.Raid.hurt(sim, Sim.Raid.CORE, 500.0, 1 + n % 4, "melee")
		await wait(0.3)
	act = ["idle", "idle", "idle", "idle"]
	ok(Sim.Raid.ours(sim.state) and range(4).all(func(i: int) -> bool: return seen[i].has("base:won")), "the core falls and all four hear of it")
	for i in 4:
		at[i] = Sim.Raid.middle(sim.state)
	await wait(2.0)
	var no := []
	for i in 4:
		no.append(await order(i, "prize", {"id": "tar" if i > 0 else "smoke"}))
	ok(no == ["", "", "", ""] and Sim.Spoils.prize(all[3].state) == "tar", "four vote on the prize, three of them win: %s" % Sim.Spoils.prize(sim.state))
	# one falls off the net before the counterattack and comes back
	all[2].stop()
	await wait(8.0)
	ok(not sim.state.players[3].on, "Cy drops out")
	Engine.time_scale = 1.0
	all[2].join("127.0.0.1", {"me": "Cy", "klass": "blast"})
	await create_timer(2.0).timeout
	Engine.time_scale = FASTER
	ok(all[2].my_pid == 3 and Sim.Raid.ours(all[2].state), "and is back in the same seat, with the depot still ours")
	for n in 60:
		if seen[0].has("base:storm"):
			break
		await wait(2.0)
	var many := int(Sim.Spoils.storm(sim.state).get("n", 0))
	for n in 40:
		for fid: int in sim.state.foes.keys():
			if sim.state.foes.has(fid) and sim.state.foes[fid].get("storm", false):
				sim.foes.damage(fid, 9999.0, 1 + n % 4, 0.0, "melee")
		await wait(1.0)
		if seen[3].has("base:held"):
			break
	ok(many > 0 and seen[3].has("base:held"), "the counterattack of %d comes and the depot holds" % many)
	return Sim.Raid.ours(sim.state)


func _siege() -> void:
	var host := all[0]
	var s: Dictionary = host.state
	await go(World.lair("hills") + Vector2(8, 0))
	await wait(1.0)
	var no := await order(3, "siege", {"do": "start"})
	ok(no == "" and SimSiege.on(s), "the fourth player starts the siege %s" % no)
	act = ["swing1", "shoot", "swing1", "swing1"]
	var stages := {}
	var broke := false
	for n in 1200:
		if won.size() > 0 or not SimSiege.on(s):
			break
		stages[int(s.siege.stage)] = true
		for a: Dictionary in s.siege.get("anchors", []).duplicate():
			SimSiege.hurt_anchor(host.sim, int(a.id), 60.0, 1 + n % 4, "melee")
		if s.siege.hard != "" and not broke:
			s.companies[1].cash = maxf(s.companies[1].cash, 1000.0)
			no = await order(1, "orders", {"key": "breaker"})
			broke = no == ""
			ok(broke, "a guest orders the breaker shell %s" % no)
			for k in 60:
				if seen[1].get("siege:breaker", 0) > 1 and s.siege.get("hard", "") == "":
					break
				await wait(1.0)
			ok(s.siege.get("hard", "") == "", "it breaks him open")
		if s.foes.has(int(s.siege.get("fid", 0))):
			host.sim.foes.damage(int(s.siege.fid), 60.0, 1 + n % 4, 0.0, ["melee", "gun", "blast"][n % 3])
		await wait(0.5)
	await wait(3.0)
	ok(won.size() == 4 and range(4).all(func(i: int) -> bool: return all[i].state.regions.hills.held == "ours"), "the Warden falls through stages %s and all four see the hills are theirs" % [stages.keys()])
	if won.is_empty():
		print("       ", s.get("siege_last", {}), " ", s.siege)
		return
	var run: Dictionary = won[3].get("run", {})
	ok(run.get("steps", []).size() == 5 and run.get("who", []).size() == 4, "the last guest's card has all five steps and four players")
	var dir := Session.folder + Session.RUNS
	var files := DirAccess.get_files_at(dir)
	ok(files.size() == 1, "one file in the host's folder: %s" % [files])
	if files.size() > 0:
		var t := FileAccess.get_file_as_string(dir + "/" + files[0])
		print(t)
		ok(not t.contains("not yet"), "with every step in it")
	host.save()
	var again := Sim.new(1)
	ok(again.from_save(JSON.parse_string(FileAccess.get_file_as_string(Session.slot_path(host.slot))).sim), "and the game can be saved and loaded")
