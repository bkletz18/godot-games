extends SceneTree
## After and during the raid on the ore depot: repair crews (sim/mend.gd), the prize, tar and smoke, the counterattack (sim/spoils.gd).
## godot --headless --path . -s test/spoils.gd

const Raid := preload("res://sim/raid.gd")
const Mend := preload("res://sim/mend.gd")
const Spoils := preload("res://sim/spoils.gd")
const DT := 1.0 / 30.0
var bad := 0


func ok(yes: bool, what: String) -> void:
	print(("ok     " if yes else "FAILED ") + what)
	bad += 0 if yes else 1


func _init() -> void:
	_mending()
	_stopped()
	_prize()
	_clouds()
	_storm_held()
	_storm_lost()
	_saves()
	print("spoils: ", "all fine" if bad == 0 else "%d FAILED" % bad)
	quit(bad)


## [sim, cid, Ann the host, Bo or 0]
func _fresh(two := false) -> Array:
	var sim := Sim.new(7)
	sim.set_mode("together")
	var cid := sim.add_company("Acme", false, "")
	var ann := sim.add_player(cid, "Ann", "", "blade")
	var bo := sim.add_player(cid, "Bo", "", "gun") if two else 0
	sim.state.companies[cid].cash = 50000.0
	_run(sim, 0.2)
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


func _of(seen: Array, what: String, kind := "base") -> Array:
	return seen.filter(func(e: Dictionary) -> bool: return e.kind == kind and e.get("what", "") == what)


func _before(sim: Sim, far: float) -> Vector2:
	var b := Raid.base(sim.state)
	return Raid.spot(b, Raid.GATE) + Raid.out_way(b) * far


## The depot awake, Ann 28 m off, one gun and one wall broken
func _broken() -> Array:
	var a := _fresh()
	var sim: Sim = a[0]
	_stand(sim, a[2], _before(sim, 28.0))
	_run(sim, 1.0)
	var b := Raid.base(sim.state)
	for i: int in [15, 5]:
		Raid._lose(sim, b, i, 9999.0, a[2], "shell")
	return a


func _workers(sim: Sim) -> Array:
	return sim.state.foes.values().filter(func(f: Dictionary) -> bool: return Mend.works(f))


func _mending() -> void:
	var sim: Sim = _broken()[0]
	var b := Raid.base(sim.state)
	ok(_of(_run(sim, 70.0), "mend").is_empty(), "no crew in the first 70 seconds")
	var seen := _run(sim, 6.0)
	ok(_of(seen, "mend").size() == 1 and _workers(sim).size() == 2, "then two workers walk out")
	var v := int(b.v)
	seen = _run(sim, 25.0)
	ok(_of(seen, "mend_on").size() == 1 and _of(seen, "mended").size() == 1 and Raid.alive(b, 15), "they rebuild the gun %s" % [seen.filter(func(e: Dictionary) -> bool: return e.kind == "base").map(func(e: Dictionary) -> String: return e.what)])
	ok(is_equal_approx(b.hp[15], Raid.HP.gun * Mend.BACK) and int(b.v) > v and _workers(sim).is_empty(), "with part of its health, and are done working")
	for fid: int in sim.state.foes.keys():
		sim.state.foes.erase(fid)
	seen = _run(sim, 70.0)
	ok(_of(seen, "mended").size() == 1 and Raid.alive(b, 5), "the wall comes next")
	for i: int in [Raid.FRONT]:
		Raid._lose(sim, b, i, 9999.0, 1, "shell")
	Raid._lose(sim, b, 5, 9999.0, 1, "shell")
	for fid: int in sim.state.foes.keys():
		sim.state.foes.erase(fid)
	ok(_of(_run(sim, 120.0), "mend").is_empty(), "with the front door gone no crew comes out")


func _stopped() -> void:
	var a := _broken()
	var sim: Sim = a[0]
	_run(sim, 77.0)
	var b := Raid.base(sim.state)
	for fid: int in sim.state.foes.keys():
		if Mend.works(sim.state.foes[fid]):
			sim.foes.damage(fid, 5.0, a[2], 0.0, "gun")
	var seen := _run(sim, 20.0)
	ok(_of(seen, "mend_off").size() == 1 and not Raid.alive(b, 15), "hit both and the work stops")
	ok(_of(_run(sim, 40.0), "mend").is_empty(), "no new crew while those two live")


func _prize() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	_stand(sim, a[2], _before(sim, 4.0))
	ok(Spoils.offers(sim.state).is_empty() and sim.command(a[2], "prize", {"id": "tar"}) != "", "no prize before the core breaks")
	_win(a)
	ok(Spoils.offers(sim.state).size() == 3 and Spoils.storm(sim.state).at > sim.state.t + 80.0, "then three prizes, and a counterattack on its way")
	ok(sim.command(a[2], "prize", {"id": "gold"}) != "", "only what is on offer")
	ok(sim.command(a[2], "prize", {"id": "tar"}) == "" and Spoils.prize(sim.state) == "tar", "alone it is settled at once")
	ok(sim.command(a[2], "prize", {"id": "smoke"}) != "", "and stays so")
	a = _fresh(true)
	sim = a[0]
	_stand(sim, a[2], _before(sim, 4.0))
	_stand(sim, a[3], _before(sim, 6.0))
	_win(a)
	sim.command(a[3], "prize", {"id": "move"})
	ok(Spoils.prize(sim.state) == "" and Spoils.vote_of(sim.state, a[3]) == "move", "two players vote")
	sim.command(a[2], "prize", {"id": "smoke"})
	ok(Spoils.prize(sim.state) == "smoke", "the host breaks the tie")
	a = _fresh(true)
	sim = a[0]
	_stand(sim, a[2], _before(sim, 4.0))
	_stand(sim, a[3], _before(sim, 6.0))
	_win(a)
	var n: int = sim.state.players[a[2]].get("moves", []).size()
	sim.command(a[3], "prize", {"id": "move"})
	_run(sim, 31.0)
	ok(Spoils.prize(sim.state) == "move" and sim.state.players[a[2]].moves.size() > n, "nobody waits for ever: 30 seconds after the first vote it counts, and everybody learns a move")


func _win(a: Array) -> void:
	var b := Raid.base(a[0].state)
	Raid._lose(a[0], b, Raid.CORE, 99999.0, a[2], "melee")
	ok(Raid.ours(a[0].state), "the depot is taken")


func _clouds() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	_win(a)
	var at := _before(sim, 10.0)
	_stand(sim, a[2], at + Vector2(80, 0))
	Spoils.landed(sim, at, 4.0, true)
	ok(sim.state.zones.is_empty(), "plain shells before the pick")
	sim.command(a[2], "prize", {"id": "tar"})
	for i in 4:
		Spoils.landed(sim, at, 4.0, false)
	ok(sim.state.zones.size() == 1 and sim.state.zones[0].kind == "tar", "every fourth mortar shell lays tar")
	var way := {}
	for kind: String in ["", "tar"]:
		sim.state.zones.clear()
		sim.state.foes.clear()
		if kind != "":
			Spoils.landed(sim, at, 30.0, true)
		var fid: int = sim.foes.spawn("thug", at)
		sim.state.foes[fid].home = at + Raid.out_way(Raid.base(sim.state)) * 20.0
		sim.foes._mind(fid, sim.state.foes[fid]).roam = sim.state.foes[fid].home
		_run(sim, 0.7)
		var from := Vector2(sim.state.foes[fid].x, sim.state.foes[fid].y)
		_run(sim, 3.0)
		way[kind] = from.distance_to(Vector2(sim.state.foes[fid].x, sim.state.foes[fid].y))
	ok(way.tar < way[""] * 0.7 and way.tar > 0.1, "tar slows a thug: %s" % [way])
	Raid.base(sim.state).prize.pick = "smoke"
	var shots := {}
	for kind: String in ["", "smoke"]:
		sim.state.zones.clear()
		sim.state.foes.clear()
		sim.state.shots.clear()
		_stand(sim, a[2], at + Vector2(7, 0))
		if kind != "":
			Spoils.landed(sim, at, 5.0, true)
		sim.foes.spawn("spitter", at)
		shots[kind] = 0
		for i in 210:
			var was: int = sim.state.shots.size()
			sim.step(DT)
			shots[kind] += maxi(0, sim.state.shots.size() - was)
	ok(shots[""] > 0 and shots.smoke == 0, "a spitter in smoke doesn't shoot: %s" % [shots])


func _storm_held() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	_win(a)
	_stand(sim, a[2], _before(sim, 60.0))
	ok(_of(_run(sim, 88.0), "storm").is_empty(), "88 quiet seconds")
	ok(_of(_run(sim, 4.0), "storm").size() == 1 and int(Spoils.storm(sim.state).n) >= 4, "then they come: %s" % [sim.state.foes.values().filter(func(f: Dictionary) -> bool: return f.has("storm")).map(func(f: Dictionary) -> String: return f.kind)])
	var cash: float = sim.state.companies[a[1]].cash
	for fid: int in sim.state.foes.keys():
		if sim.state.foes[fid].has("storm"):
			sim.foes.damage(fid, 9999.0, a[2], 0.0, "blade")
	ok(_of(_run(sim, 1.0), "held").size() == 1 and sim.state.companies[a[1]].cash >= cash + Spoils.PAY and Spoils.storm(sim.state).is_empty(), "all beaten: it holds and pays")
	ok(_of(_run(sim, 120.0), "storm").is_empty(), "and nobody comes again")


func _storm_lost() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	_win(a)
	var b := Raid.base(sim.state)
	_stand(sim, a[2], _before(sim, 70.0))
	var seen := _run(sim, 165.0)
	ok(_of(seen, "shut").size() == 1 and Raid.ours(sim.state), "left alone they shut it down, but it stays ours (hold %s)" % Spoils.storm(sim.state).get("hold", "-"))
	ok(Spoils.silent(sim.state, Raid.middle(sim.state)) and sim.command(a[2], "depot_fix", {}) != "", "its mortar is silent, and can't be repaired while they stand there")
	var far := Raid.middle(sim.state) + (Raid.middle(sim.state) - sim.hq_pos(a[1])).normalized() * 65.0
	b.shut = false
	var open := SimSiege.in_reach(sim.state, a[1], far)
	b.shut = true
	ok(open and not SimSiege.in_reach(sim.state, a[1], far), "and the cannon loses its reach beyond it")
	for fid: int in sim.state.foes.keys():
		if sim.state.foes[fid].has("storm"):
			sim.foes.damage(fid, 9999.0, a[2], 0.0, "blade")
	seen = _run(sim, 1.0)
	var cash: float = sim.state.companies[a[1]].cash
	ok(_of(seen, "held").is_empty() and sim.command(a[2], "depot_fix", {}) == "" and not b.shut and sim.state.companies[a[1]].cash == cash - Spoils.FIX, "driven off, the repair opens it again")


func _saves() -> void:
	var a := _fresh(true)
	var sim: Sim = a[0]
	_stand(sim, a[2], _before(sim, 4.0))
	_stand(sim, a[3], _before(sim, 60.0))
	_win(a)
	sim.command(a[3], "prize", {"id": "tar"})
	_run(sim, 1.0)
	var half := Sim.new(1)
	ok(half.from_save(JSON.parse_string(JSON.stringify(sim.to_save()))), "saved before the storm")
	ok(Spoils.vote_of(half.state, a[3]) == "tar" and not Spoils.storm(half.state).is_empty(), "votes and the countdown are kept")
	_run(sim, 92.0)
	half = Sim.new(1)
	ok(half.from_save(JSON.parse_string(JSON.stringify(sim.to_save()))), "saved in the middle of it")
	ok(not Spoils.storm(half.state).on and not half.state.foes.values().any(func(f: Dictionary) -> bool: return f.has("storm")), "they come again after a load")
	_stand(half, a[2], _before(half, 4.0))
	ok(_of(_run(half, 32.0), "storm").size() == 1, "half a minute later")
