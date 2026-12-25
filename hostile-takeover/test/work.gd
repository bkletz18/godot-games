extends SceneTree
## The work orders (sim/work.gd): what is offered and when, who picks, what each one does, and the reward.
## godot --headless --path . -s test/work.gd

const DT := 1.0 / 30.0
const Work := preload("res://sim/work.gd")
var bad := 0


func ok(yes: bool, what: String) -> void:
	print(("ok     " if yes else "FAILED ") + what)
	bad += 0 if yes else 1


func _init() -> void:
	_offer()
	_effects()
	_pays()
	print("work: ", "all fine" if bad == 0 else "%d failed" % bad)
	quit(bad)


func _run(sim: Sim, seconds: float) -> Array:
	var seen := []
	for i in int(seconds * 30.0):
		sim.step(DT)
		seen.append_array(sim.drain_events())
	return seen


## [sim, cid, Ann the host, Bo], the tutorial over unless told otherwise
func _fresh(world_seed := 7, over := true) -> Array:
	var sim := Sim.new(world_seed)
	sim.set_mode("together")
	Sim.Raid.take(sim)                    # the camp stands on its ground
	var cid := sim.add_company("Acme", false, "")
	var ann := sim.add_player(cid, "Ann", "", "blade")
	var bo := sim.add_player(cid, "Bo", "", "gun")
	sim.state.companies[cid].cash = 50000.0
	if over:
		sim.command(ann, "guide", {"skip": true})
	return [sim, cid, ann, bo]


## A game in which this work order is in force
func _with(id: String) -> Array:
	var a := _fresh()
	_run(a[0], 1.2)
	a[0].state.work.offer = [id, "short" if id != "short" else "night"]
	ok(a[0].command(a[2], "work", {"id": id}) == "" and Work.has(a[0].state, id), Work.ALL[id].title + " is taken")
	return a


func _build(sim: Sim, pid: int, kind: String) -> int:
	var best := Vector2i(-1, -1)
	var top := -1.0
	var cid := Sim.firm(sim.state, pid)
	for e: Dictionary in Checks.help_cells(sim.state, sim.world, cid, kind):
		if not e.get("land", false) and e.good > top and sim.can_build(cid, kind, e.x, e.y) == "":
			top = e.good
			best = Vector2i(e.x, e.y)
	return sim.build_at(best.x, best.y) if best.x >= 0 and sim.command(pid, "build", {"kind": kind, "x": best.x, "y": best.y}) == "" else 0


func _begin(sim: Sim, pid: int) -> void:
	_run(sim, 0.2)
	var at := World.lair("hills") + Vector2(6, 0)
	sim.state.fighters[pid] = {"x": at.x, "y": at.y, "dir": 0.0, "hp": 100.0, "max": 100.0, "sta": 100.0, "mana": 0.0, "flasks": 3, "act": "idle", "act_t": 0.0, "down": false, "weapon": "pipe", "armor": "suit", "gun": ""}
	ok(sim.command(pid, "siege", {"do": "start"}) == "", "the siege starts")
	_run(sim, 0.3)


func _offer() -> void:
	var a := _fresh(7, false)
	var sim: Sim = a[0]
	_run(sim, 1.5)
	ok(not sim.state.has("work") and sim.command(a[2], "work", {"id": "none"}) != "", "nothing while the first steps run")
	sim.command(a[2], "guide", {"skip": true})
	var seen := _run(sim, 1.5)
	var offer: Array = Work.offers(sim.state)
	ok(offer.size() == 2 and offer[0] != offer[1] and seen.any(func(e: Dictionary) -> bool: return e.kind == "work" and e.what == "offer"), "then two of them: %s" % [offer])
	ok(sim.command(a[3], "work", {"id": offer[0]}) == "The host picks the work order", "a guest can't pick")
	var other: String = Work.ALL.keys().filter(func(id: String) -> bool: return not id in offer)[0]
	ok(sim.command(a[2], "work", {"id": other}) == "That work order is not on offer" and sim.command(a[2], "work", {}) != "", "only what is offered")
	ok(sim.command(a[2], "work", {"id": "none"}) == "" and Work.pick(sim.state) == "none" and sim.command(a[2], "work", {"id": offer[0]}) != "", "neither is an answer too, and answers once")
	var kinds := {}
	for s in 40:
		var b := _fresh(s)
		_run(b[0], 1.2)
		for id: String in Work.offers(b[0].state):
			kinds[id] = int(kinds.get(id, 0)) + 1
	ok(kinds.size() == Work.ALL.size() and kinds.values().min() >= 8, "all of them come up: %s" % kinds)
	a = _fresh()
	sim = a[0]
	_run(sim, 1.2)
	ok(_build(sim, a[2], "camp") != 0, "a camp")
	_run(sim, 1.2)
	ok(Work.pick(sim.state) == "none", "too late once a camp stands")
	var copy := Sim.new(1)
	a = _with("roads")
	ok(copy.from_save(JSON.parse_string(JSON.stringify(a[0].to_save()))) and Work.has(copy.state, "roads"), "it is saved with the game")
	var versus := Sim.new(3)
	var solo := versus.add_company("Solo", false, "engineer")
	_run(versus, 1.5)
	ok(not versus.state.has("work") and versus.command(solo, "work", {"id": "none"}) != "", "not in versus")


func _effects() -> void:
	var a := _with("short")
	var camp := _build(a[0], a[2], "camp")
	ok(int(a[0].state.builds[camp].store.shell) == SimSiege.CAMP_SHELLS / 2, "short supply: the camp comes with half its shells")
	a[0].state.companies[a[1]].stock["shell"] = 20
	a[0].command(a[2], "rush", {})
	ok(is_equal_approx(a[0].state.rush.ready - a[0].state.t, SimSiege.RUSH_COOL * 0.5), "and an emergency delivery is ready in half the time")
	a = _with("roads")
	ok(int(a[0].state.companies[a[1]].free.factory) == 1, "bad roads: a factory for nothing")
	var far := []
	for id: String in ["roads", "none"]:
		var b := _fresh()
		b[0].state["work"] = {"offer": [], "pick": id, "family": "gun", "paid": false}
		var c: Dictionary = b[0].state.companies[b[1]]
		c.stock["shell"] = 30
		_build(b[0], b[2], "camp")
		_run(b[0], 1.0)
		var gone := 0.0
		var was := {}
		for i in 300:
			b[0].step(DT)
			for t: int in b[0].state.trucks:
				var at := Vector2(b[0].state.trucks[t].x, b[0].state.trucks[t].y)
				gone = maxf(gone, at.distance_to(was.get(t, at)))
				was[t] = at
		far.append(gone)
	ok(far[1] > 0.0 and absf(far[0] / far[1] - Work.SLOW) < 0.03, "its trucks drive at %.2f of the speed" % (far[0] / maxf(far[1], 0.001)))
	var shots := {}
	var leads := {}
	for id: String in ["night", "none"]:
		var b := _fresh(11)
		b[0].state["work"] = {"offer": [], "pick": id, "family": "gun", "paid": false}
		b[0].state.companies[b[1]]["brute_met"] = true
		_run(b[0], 0.3)
		shots[id] = 0
		leads[id] = 0
		for i in 40:
			var h := {}
			if SimHunt._send(b[0], b[1], h, b[0].hq_pos(b[1]), 26.0, 60.0):
				leads[id] += 1 if b[0].state.hunt[b[1]].has("lead") else 0
				for fid: int in h.fids:
					if SimHunt._shoots(b[0].state.foes[fid].kind):
						shots[id] += 1
					b[0].state.foes.erase(fid)
	ok(leads.night == 20 and leads.none == 10, "night shift: leaders twice as often, %s of 40 packs" % leads)
	ok(shots.night >= shots.none + 30, "and more shooters (%s)" % shots)
	a = _with("thick")
	_begin(a[0], a[2])
	ok(a[0].state.siege.hard == a[0].state.work.family and int(a[0].state.siege.stage) == 0 and Work.says(a[0].state, "thick", "bad").contains("against"), "thick hide: hard from the start (%s)" % Work.says(a[0].state, "thick", "bad"))
	_build(a[0], a[2], "camp")
	_build(a[0], a[2], "mortar")
	ok(SimSiege.can_breaker(a[0].state, a[2]) == "", "and a breaker shell cracks that one too: " + SimSiege.can_breaker(a[0].state, a[2]))


func _pays() -> void:
	var a := _with("short")
	var sim: Sim = a[0]
	for move: String in SimHunt.Specials.LEADERS:
		if not SimHunt.Specials.owns(sim.state.players[a[3]], move):
			SimHunt.teach(sim, a[3], move, Vector2.ZERO)
	var had: int = sim.state.players[a[2]].get("moves", []).size()
	_begin(sim, a[2])
	var cash: float = sim.state.companies[a[1]].cash
	sim.foes.damage(int(sim.state.siege.fid), 1.0, a[2], 0.0, "melee")
	sim.state.foes[int(sim.state.siege.fid)].phase = 9
	sim.state.foes[int(sim.state.siege.fid)].hp = 1.0
	sim.foes.damage(int(sim.state.siege.fid), 50.0, a[2], 0.0, "melee")
	var seen := _run(sim, 0.5)
	ok(sim.state.regions.hills.held == "ours" and seen.filter(func(e: Dictionary) -> bool: return e.kind == "work" and e.what == "paid").size() == 1, "the Warden falls: it pays")
	var moves: Array = sim.state.players[a[2]].moves
	ok(moves.size() == had + 1 and SimHunt.Specials.MOVES[moves[-1]].klass == "blade", "Ann, a Swordsman, gets a move of their own class (%s)" % [moves])
	ok(sim.state.companies[a[1]].cash >= cash + Work.CASH, "Bo had them all: cash (%d)" % int(sim.state.companies[a[1]].cash - cash))
	Work.pay(sim, a[1])
	ok(sim.state.players[a[2]].moves.size() == had + 1, "once")
