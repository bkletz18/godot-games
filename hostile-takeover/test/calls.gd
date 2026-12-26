extends SceneTree
## A held ping calls the headquarters cannon (version 5.14): what can be called, how far it reaches, who has to see it, the gunner's 8 seconds and the
## cannon's own 16, a nest that shells alone never finish, a guest's call over a real connection, and the key: a tap marks, a hold calls.
## XDG_DATA_HOME=/tmp/somewhere godot --headless --path . -s test/calls.gd

const Raid := preload("res://sim/raid.gd")
const DT := 1.0 / 30.0
var bad := 0


func ok(yes: bool, what: String) -> void:
	if not yes:
		bad += 1
		print("FAILED ", what)


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	_versus()
	_hold()
	_tap()
	_reach()
	_eyes()
	_auto()
	_gunner()
	_targets()
	_nest()
	_limits()
	_siege()
	_moved_save()
	_fuzz()
	await _guest()
	await _key()
	print("calls: ", "all fine" if bad == 0 else "%d FAILED" % bad)
	quit(bad)


## One company with some players: [sim, cid, pids]
func _fresh(n := 1, world_seed := 7, shells := 80) -> Array:
	var sim := Sim.new(world_seed)
	sim.set_mode("together")
	var cid := sim.add_company("Acme", false, "engineer")
	var pids := []
	for i in n:
		pids.append(sim.add_player(cid, ["Ann", "Bo", "Cy", "Di", "Ed", "Flo"][i], "engineer"))
	sim.state.companies[cid].cash = 50000.0
	sim.state.companies[cid].stock["shell"] = shells
	sim.state.companies[cid].orders.supply = false
	_run(sim, 0.2)
	return [sim, cid, pids]


func _run(sim: Sim, seconds: float) -> Array:
	var seen := sim.drain_events()
	for i in roundi(seconds / DT):
		sim.step(DT)
		seen.append_array(sim.drain_events())
	return seen


func _stand(sim: Sim, pid: int, at: Vector2, down := false) -> void:
	sim.state.fighters[pid] = {"x": at.x, "y": at.y, "dir": 0.0, "hp": 0.0 if down else 100.0, "max": 100.0, "sta": 100.0, "mana": 0.0, "flasks": 3, "act": "down" if down else "idle", "act_t": 0.0,
		"down": down, "weapon": "pipe", "armor": "suit", "gun": ""}


func _of(seen: Array, what: String, kind := "cannon") -> Array:
	return seen.filter(func(e: Dictionary) -> bool: return e.kind == kind and (what == "" or e.get("what", "") == what))


func _before(sim: Sim, far := 34.0) -> Vector2:
	var b := Raid.base(sim.state)
	return Raid.spot(b, Raid.GATE) + Raid.out_way(b) * far


func _home(sim: Sim, cid: int) -> Vector2:
	return sim.hq_pos(cid) + Vector2(0, 4)


func _shells(sim: Sim) -> int:
	return int(sim.state.companies.values()[0].stock.get("shell", 0))


func _versus() -> void:
	var sim := Sim.new(7)
	var cid := sim.add_company("Acme", false, "engineer")
	_run(sim, 0.5)
	ok(sim.command(cid, "call", {"at": Vector2(50, 50)}) == "Not in this mode" and not sim.state.has("cannon"), "no calls in versus")


## Alone: a hold on a gun of the depot, and the cannon at home hits it. The mortar is left out of it.
func _hold() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var ann: int = a[2][0]
	var b := Raid.base(sim.state)
	_stand(sim, ann, _before(sim))
	var gun := Raid.at_of(b, 15)
	var no := sim.command(ann, "call", {"at": gun, "what": "ground", "id": 0})
	ok(no == "", "a hold on a gun: " + no)
	ok(SimSiege.calls(sim.state).size() == 1 and SimSiege.calls(sim.state)[0].of == "part" and int(SimSiege.calls(sim.state)[0].tid) == 15, "is a call on that gun")
	var seen := _run(sim, 0.3)
	ok(_of(seen, "call").size() == 1 and _of(seen, "call")[0].text == "Shot called on the gun. The cannon fires by itself", "said: %s" % [_of(seen, "call").map(func(e: Dictionary) -> String: return e.text)])
	ok(_of(seen, "", "ping").size() == 1 and _of(seen, "", "ping")[0].label == "Gun" and b.marks.is_empty(), "the crew sees a ping, and it is no mark for the mortar")
	var fired := _of(seen, "fire")
	ok(fired.size() == 1 and fired[0].to == gun and int(fired[0].pid) == ann and _shells(sim) == 80 - SimSiege.CANNON_SHELLS and SimSiege.calls(sim.state).is_empty(), "with nobody at the cannon it fires at once by itself, for 4 shells, and the call is answered")
	seen = _run(sim, SimSiege.CANNON_FLIGHT + 0.3)
	ok(_of(seen, "land").size() == 1 and is_equal_approx(b.hp[15], Raid.HP.gun - SimSiege.CANNON_DMG), "five seconds later the gun has %.0f of %.0f" % [b.hp[15], Raid.HP.gun])
	ok(Raid.HP.wall == 900.0 and Raid.HP.gun == 480.0 and Raid.HP.spawner == 720.0 and Raid.BY_HAND.wall == 0.4, "the design's health: 4 shots a wall, 2 a gun, 3 a spawner")
	for k: Array in [["wall", 4], ["gun", 2], ["spawner", 3]]:
		ok(ceili(Raid.HP[k[0]] / SimSiege.CANNON_DMG) == k[1], "%s: %d shots" % k)
	sim.command(ann, "call", {"at": Raid.at_of(b, Raid.CORE)})
	seen = _run(sim, 0.2)
	ok(SimSiege.calls(sim.state).is_empty() and _of(seen, "mark", "base").any(func(e: Dictionary) -> bool: return e.text.begins_with("Shells can't hurt the core")), "a hold on the core says to break it by hand")
	_run(sim, 5.0)
	ok(sim.command(ann, "call", {"at": _before(sim, 25.0)}) == "Hold it on an enemy to call the cannon" and SimSiege.calls(sim.state).is_empty(), "a hold on bare ground calls nothing")
	ok(_of(_run(sim, 0.1), "", "ping").size() == 1, "and is a ping like any other")


## A tap is what it was in 5.12: a mark, and the mortar answers it. The cannon stays silent.
func _tap() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var ann: int = a[2][0]
	var b := Raid.base(sim.state)
	var best := {}
	var near := INF
	for e: Dictionary in Checks.help_cells(sim.state, sim.world, a[1], "mortar"):
		var d := (Vector2(e.x + 1, e.y + 1) * Defs.CELL).distance_to(Raid.middle(sim.state))
		if d < near and not e.get("land", false):
			near = d
			best = e
	ok(sim.command(ann, "build", {"kind": "mortar", "x": best.x, "y": best.y}) == "", "a mortar")
	_stand(sim, ann, _before(sim))
	ok(sim.command(ann, "ping", {"at": Raid.at_of(b, 15)}) == "", "a tap")
	var seen := _run(sim, 22.0)
	ok(b.marks.size() == 1 and int(b.marks[0].i) == 15, "marks the gun")
	ok(seen.filter(func(e: Dictionary) -> bool: return e.kind == "shell").size() == Raid.JOB, "the mortar sends its %d shells" % Raid.JOB)
	ok(not sim.state.has("cannon") and _of(seen, "fire").is_empty(), "and the cannon does nothing")
	_run(sim, 1.0)
	seen = []
	ok(sim.command(ann, "call", {"at": Raid.at_of(b, 16)}) == "", "a hold")
	seen = _run(sim, 6.0)
	ok(_of(seen, "fire").size() == 1 and seen.filter(func(e: Dictionary) -> bool: return e.kind == "shell").is_empty() and b.marks.size() == 1, "is the cannon's alone")


## 240 m from headquarters, 70 m round the camp or a captured base.
func _reach() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var ann: int = a[2][0]
	var home := sim.hq_pos(cid)
	var lair := World.lair("hills")
	var way := home.direction_to(lair)
	ok(SimSiege.in_reach(sim.state, cid, home + way * 239.5) and not SimSiege.in_reach(sim.state, cid, home + way * 240.5), "240 m from headquarters")
	ok(lair.distance_to(home) > 300.0 and not SimSiege.in_reach(sim.state, cid, lair), "the lair is out of reach (%.0f m)" % lair.distance_to(home))
	var b := Raid.base(sim.state)
	for i in Raid.PARTS.size():
		ok(SimSiege.in_reach(sim.state, cid, Raid.at_of(b, i)) != Raid.inner(i), "part %d of the depot is in reach" % i)
	var out := home + way * 250.0
	var beast: int = sim.foes.spawn("brute", out, 0) if sim.need_foes() else 0
	_stand(sim, ann, out + Vector2(0, 5))
	var no := sim.command(ann, "call", {"at": out, "what": "foe", "id": beast})
	ok(no.begins_with("Too far for the cannon"), "a call out there is refused: " + no)
	_stand(sim, ann, _home(sim, cid))
	ok(sim.command(ann, "cannon", {"at": out}).begins_with("Too far for the cannon"), "and so is a shot by hand")
	Raid.take(sim)
	var mid := Raid.middle(sim.state)
	ok(SimSiege.in_reach(sim.state, cid, mid + Vector2(69.5, 0)) and not SimSiege.in_reach(sim.state, cid, mid + Vector2(70.5, 0)), "70 m round the depot once it is taken")
	var spot := {}
	for e: Dictionary in Checks.help_cells(sim.state, sim.world, cid, "camp"):
		if not e.get("land", false) and (spot.is_empty() or e.good > spot.good):
			spot = e
	ok(sim.command(ann, "build", {"kind": "camp", "x": spot.x, "y": spot.y}) == "", "a camp")
	var camp := Checks.camp_at(sim.state, cid)
	ok(SimSiege.in_reach(sim.state, cid, lair) and SimSiege.in_reach(sim.state, cid, camp + Vector2(69.5, 0)) and not SimSiege.in_reach(sim.state, cid, camp + Vector2(0, 70.5)), "70 m round the camp, the lair with it")
	# the edge of the ring a camp may stand in still covers the lair
	ok(Checks.CAMP_FAR <= SimSiege.CANNON_CAMP, "wherever the camp stands, the Warden's lair is in reach")


## Somebody on their feet or a building within 45 m.
func _eyes() -> void:
	var a := _fresh(2)
	var sim: Sim = a[0]
	var cid: int = a[1]
	var ann: int = a[2][0]
	var bo: int = a[2][1]
	var b := Raid.base(sim.state)
	var gun := Raid.at_of(b, 15)
	var out := Raid.out_way(b)
	_stand(sim, ann, _home(sim, cid))
	ok(sim.command(ann, "cannon", {"at": gun}).begins_with("Nobody sees that spot"), "nobody there: " + sim.command(ann, "cannon", {"at": gun}))
	ok(sim.command(ann, "call", {"at": gun}).begins_with("Nobody sees that spot"), "nor by a call")
	ok(_shells(sim) == 80, "and nothing was spent")
	_stand(sim, bo, gun + out * 46.0)
	ok(not SimSiege.seen(sim.state, cid, gun), "46 m is too far")
	_stand(sim, bo, gun + out * 44.0)
	ok(SimSiege.seen(sim.state, cid, gun), "44 m is near enough")
	_stand(sim, bo, gun + out * 44.0, true)
	ok(not SimSiege.seen(sim.state, cid, gun), "somebody who is down sees nothing")
	sim.state.fighters.erase(bo)
	var bid := sim._place(cid, "tower", int((gun + out * 40.0).x / 2.0), int((gun + out * 40.0).y / 2.0))
	ok(SimSiege.seen(sim.state, cid, gun), "a building of yours sees too")
	sim._remove(bid)
	ok(not SimSiege.seen(sim.state, cid, gun), "until it is gone")
	# a call waits while nobody sees the target, and goes when somebody does again
	_stand(sim, bo, gun + out * 40.0)
	_stand(sim, ann, _before(sim, 200.0))
	sim.state.cannon = {"ready": 0.0, "held": 0.0, "auto": sim.state.t + 1.0, "shells": [], "n": 0}
	ok(sim.command(bo, "call", {"at": gun}) == "", "Bo calls")
	_stand(sim, bo, gun + out * 40.0, true)
	ok(_of(_run(sim, 3.0), "fire").is_empty() and SimSiege.calls(sim.state).size() == 1, "Bo falls: the call waits")
	_stand(sim, bo, gun + out * 40.0)
	ok(_of(_run(sim, 0.5), "fire").size() == 1, "and is answered when Bo is up")


## By itself every 16 seconds.
func _auto() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var ann: int = a[2][0]
	var b := Raid.base(sim.state)
	_stand(sim, ann, _before(sim))
	for i in 2:
		ok(sim.command(ann, "call", {"at": Raid.at_of(b, 1)}) == "", "a call on the wall")
	var at := []
	for i in roundi(40.0 / DT):
		for e: Dictionary in _of(_run(sim, DT), "fire"):
			at.append(sim.state.t)
		if i == 200:
			for k in 2:
				sim.command(ann, "call", {"at": Raid.at_of(b, 1)})
	ok(at.size() == 3 and absf(at[1] - at[0] - SimSiege.CANNON_AUTO) < 0.25 and absf(at[2] - at[1] - SimSiege.CANNON_AUTO) < 0.25, "with nobody at it: a shot every 16 s (%s)" % [at.map(func(t: float) -> String: return "%.1f" % t)])
	_run(sim, 16.0)
	ok(not Raid.alive(b, 1), "four shots open a wall")
	ok(SimSiege.calls(sim.state).is_empty(), "nothing waits any more")
	# no shells: it waits for them
	sim.state.companies[a[1]].stock["shell"] = 3
	_run(sim, 1.0)
	ok(sim.command(ann, "call", {"at": Raid.at_of(b, 15)}) == "", "a call without shells")
	var seen := _run(sim, 20.0)
	ok(_of(seen, "call")[0].text == "Shot called, but the cannon needs 4 shells" and _of(seen, "fire").is_empty(), "says so and waits")
	sim.state.companies[a[1]].stock["shell"] = 4
	ok(_of(_run(sim, 0.3), "fire").size() == 1 and _shells(sim) == 0, "until there are four")
	# what falls meanwhile is not shot at
	sim.state.companies[a[1]].stock["shell"] = 40
	_run(sim, 6.0)
	ok(sim.command(ann, "call", {"at": Raid.at_of(b, 16)}) == "", "a call on a gun")
	b.hp[16] = 0.0
	ok(_of(_run(sim, 20.0), "fire").is_empty() and SimSiege.calls(sim.state).is_empty(), "that falls before its turn is dropped")
	_run(sim, 5.0)
	ok(sim.command(ann, "call", {"at": Raid.at_of(b, 1)}) == "", "one more")
	sim.state.fighters.erase(ann)
	_run(sim, SimSiege.CALL_TIME + 1.0)
	ok(SimSiege.calls(sim.state).is_empty(), "a call nobody can answer runs out")


## Somebody at the cannon: it waits for them, and they answer with one press every 8 seconds.
func _gunner() -> void:
	var a := _fresh(2)
	var sim: Sim = a[0]
	var cid: int = a[1]
	var ann: int = a[2][0]
	var bo: int = a[2][1]
	var b := Raid.base(sim.state)
	_stand(sim, ann, _home(sim, cid))
	_stand(sim, bo, _before(sim))
	for i: int in [15, 1]:
		ok(sim.command(bo, "call", {"at": Raid.at_of(b, i)}) == "", "Bo calls a shot")
	var seen := _run(sim, 14.0)
	ok(_of(seen, "fire").is_empty() and SimSiege.calls(sim.state).size() == 2, "with Ann at the cannon it waits for her")
	ok(int(_of(seen, "call")[0].gunner) == ann and _of(seen, "call")[0].text == "Shot called on the gun. Ann is at the cannon", "and Bo knows: " + _of(seen, "call")[0].text)
	var wall: Dictionary = SimSiege.calls(sim.state)[1]
	ok(sim.command(ann, "cannon", {"call": wall.id}) == "" and SimSiege.calls(sim.state).size() == 1 and sim.state.cannon.shells[0].at == Raid.at_of(b, 1), "Ann answers the one she likes")
	var first: int = SimSiege.calls(sim.state)[0].id
	ok(sim.command(ann, "cannon", {"call": first}).begins_with("The cannon is reloading"), "then it reloads")
	_run(sim, SimSiege.CANNON_RELOAD - 0.3)
	ok(sim.command(ann, "cannon", {"call": first}).begins_with("The cannon is reloading"), "for eight seconds")
	_run(sim, 0.4)
	ok(sim.command(ann, "cannon", {"call": first}) == "" and SimSiege.calls(sim.state).is_empty(), "and answers the next")
	ok(sim.command(ann, "cannon", {"call": first}) != "" , "a call is answered once")
	_run(sim, 8.1)
	ok(sim.command(ann, "cannon", {"call": first}) == "That call is gone" and sim.command(ann, "cannon", {"call": "x"}) == "That call is gone", "one that is gone is not fired at")
	ok(sim.command(ann, "cannon", {"at": Raid.at_of(b, 16)}) == "", "she can still aim by hand")
	ok(sim.command(bo, "cannon", {"call": first}).begins_with("Man the cannon"), "Bo can't from out there")
	# she leaves: the cannon takes over, 16 s after the last shot
	sim.drain_events()                    # her last shot
	sim.command(bo, "call", {"at": Raid.at_of(b, 2)})
	_stand(sim, ann, _home(sim, cid) + Vector2(0, 60))
	ok(_of(_run(sim, 15.0), "fire").is_empty() and _of(_run(sim, 1.5), "fire").size() == 1, "when Ann walks off the cannon answers by itself, 16 s after the last shot")
	# she stands there and does nothing: after 16 s it fires all the same
	_stand(sim, ann, _home(sim, cid))
	_run(sim, 20.0)
	ok(sim.command(bo, "call", {"at": Raid.at_of(b, 2)}) == "", "Bo calls another")
	_run(sim, 12.0)
	sim.drain_events()
	ok(_of(_run(sim, 5.0), "fire").size() == 1, "a call she leaves alone for 16 s is fired by itself")


## Creatures, wherever they have gone by then, and what can't be called.
func _targets() -> void:
	var a := _fresh(2)
	var sim: Sim = a[0]
	var cid: int = a[1]
	var ann: int = a[2][0]
	sim.need_foes()
	var at := sim.hq_pos(cid) + Vector2(60, 0)
	_stand(sim, ann, at + Vector2(-25, 0))
	var fid: int = sim.foes.spawn("brute", at, 0)
	var mine: int = sim.foes.spawn("guard", at + Vector2(0, 3), cid)
	ok(sim.command(ann, "call", {"at": at, "what": "foe", "id": mine}) == "Hold it on an enemy to call the cannon", "not on your own guard")
	sim.state.cannon = {"ready": 0.0, "held": 0.0, "auto": sim.state.t + 2.0, "shells": [], "n": 0}
	ok(sim.command(ann, "call", {"at": at, "what": "foe", "id": fid}) == "", "a creature")
	_run(sim, 1.0)
	sim.state.foes[fid].x = at.x + 12.0
	var seen := _run(sim, 1.5)
	ok(_of(seen, "fire").size() == 1 and _of(seen, "fire")[0].to.distance_to(Vector2(at.x + 12.0, at.y)) < 6.0, "the shot goes where it is by then")
	_run(sim, 6.0)
	for junk: Variant in [null, "x", [1], Vector2(NAN, 2), Vector2(-4, 5), {}, [INF, 1.0]]:
		ok(sim.command(ann, "call", {"at": junk}) == "Point at a spot on the land", "a call at %s" % [junk])
	ok(sim.command(ann, "call", {}) == "Point at a spot on the land", "or at nothing")


## The cannon alone wears a nest down to a quarter and no further.
func _nest() -> void:
	var paid := 0
	for world_seed: int in [7, 11, 23]:
		var a := _fresh(2, world_seed, 4000)
		var sim: Sim = a[0]
		var cid: int = a[1]
		var ann: int = a[2][0]
		var bo: int = a[2][1]
		sim.state.companies[cid].cap = 100000
		_stand(sim, ann, _home(sim, cid))
		var tried := 0
		for id: int in sim.state.nests:
			var n: Dictionary = sim.state.nests[id]
			var at := Vector2(n.x, n.y)
			if n.hp <= 0.0 or not SimSiege.in_reach(sim.state, cid, at):
				continue
			tried += 1
			_stand(sim, bo, at + Vector2(-SimSiege.CANNON_EYES + 5.0, 0))
			_run(sim, SimSiege.CANNON_RELOAD)
			for k in 12:
				ok(sim.command(ann, "cannon", {"at": at}) == "", "a shot at a nest")
				_stand(sim, bo, at + Vector2(-SimSiege.CANNON_EYES + 5.0, 0))
				_run(sim, SimSiege.CANNON_RELOAD + 0.1)
			ok(absf(n.hp - n.max * SimSiege.NEST_FLOOR) < 1.0, "twelve shots leave a quarter of a nest (%.0f of %.0f)" % [n.hp, n.max])
			ok(sim.command(bo, "call", {"at": at}) == "Shells can do no more to this nest. Finish it by hand", "a call on it says what to do")
			sim.hurt_nest(id, n.hp + 1.0, bo, "melee")
			var seen := sim.drain_events()
			ok(n.hp <= 0.0 and _of(seen, "dead", "nest").size() == 1, "a fighter finishes it")
			paid += 1
		if tried == 0:
			print("no nest in the cannon's reach on seed %d" % world_seed)
	ok(paid > 0, "there was a nest to try it on")
	print("nests shelled to a quarter: %d" % paid)


## A player's calls that wait are few, the oldest makes room, and they count as pings.
func _limits() -> void:
	var a := _fresh(6)
	var sim: Sim = a[0]
	var b := Raid.base(sim.state)
	sim.state.cannon = {"ready": 0.0, "held": 0.0, "auto": 1.0e9, "shells": [], "n": 0}
	for i in 6:
		_stand(sim, a[2][i], _before(sim, 34.0) + Vector2(i, 0))
	for k in 6:
		_run(sim, 2.0)
		for pid: int in a[2]:
			ok(sim.command(pid, "call", {"at": Raid.at_of(b, 15 if k > 0 else 1)}) == "", "a call")
	var list := SimSiege.calls(sim.state)
	ok(list.size() == 6 * SimSiege.CALL_EACH and list.all(func(c: Dictionary) -> bool: return int(c.tid) == 15), "six players, four calls each, the oldest gone (%d)" % list.size())
	ok(var_to_bytes(sim.state.cannon).size() < 6000, "in %d bytes" % var_to_bytes(sim.state.cannon).size())
	_run(sim, 6.0)
	for k in 3:
		ok(sim.command(a[2][0], ["ping", "call", "ping"][k], {"at": Raid.at_of(b, 15)}) == "", "three pings or calls")
	ok(sim.command(a[2][0], "call", {"at": Raid.at_of(b, 15)}) == "Too many pings. Wait a moment", "the fourth in 5 s is refused")
	var again := Sim.new(1)
	ok(again.from_save(JSON.parse_string(JSON.stringify(sim.to_save()))) and SimSiege.calls(again.state).is_empty(), "calls end with a save")
	_run(again, 1.0)


## The siege works through the camp: the Warden and his anchors can be called.
func _siege() -> void:
	var a := _fresh(1)
	var sim: Sim = a[0]
	var cid: int = a[1]
	var ann: int = a[2][0]
	Raid.take(sim)
	var spot := {}
	for e: Dictionary in Checks.help_cells(sim.state, sim.world, cid, "camp"):
		if not e.get("land", false) and (spot.is_empty() or e.good > spot.good):
			spot = e
	ok(sim.command(ann, "build", {"kind": "camp", "x": spot.x, "y": spot.y}) == "", "a camp")
	_stand(sim, ann, World.lair("hills") + Vector2(6, 0))
	var fid: int = sim.state.regions.hills.fid
	ok(sim.command(ann, "call", {"at": World.lair("hills"), "what": "foe", "id": fid}) == "Hold it on an enemy to call the cannon", "not on a sleeping Warden")
	ok(sim.command(ann, "siege", {"do": "start"}) == "", "the siege starts")
	_run(sim, 4.0)
	fid = sim.state.siege.fid
	var f: Dictionary = sim.state.foes[fid]
	var no := sim.command(ann, "call", {"at": Vector2(f.x, f.y), "what": "foe", "id": fid})
	ok(no == "", "the Warden is called: " + no)
	var seen := _run(sim, 0.5)
	ok(_of(seen, "fire").size() == 1 and sim.state.cannon.held == 0.0, "and shot at, without holding a siege that everybody left")
	sim.state.siege.anchors = [{"id": 1, "x": f.x + 8.0, "y": f.y, "hp": 420.0, "max": 420.0}]
	ok(SimSiege.call_target(sim.state, Vector2(f.x + 9.0, f.y)).get("of", "") == "anchor", "his anchors too")


## A 5.12 save with the depot out of the cannon's reach.
func _moved_save() -> void:
	for touched: bool in [false, true]:
		var a := _fresh()
		var sim: Sim = a[0]
		var b := Raid.base(sim.state)
		b.x = 139
		b.y = 27
		b.t0 = 5.0 if touched else 0.0
		ok(not Raid.reached(b, Raid.home_of(sim.state)), "out of reach where 5.12 put it")
		var again := Sim.new(1)
		ok(again.from_save(JSON.parse_string(JSON.stringify(sim.to_save()))), "the save opens")
		b = Raid.base(again.state)
		if touched:
			ok(int(b.x) == 139 and b.hp == Raid.base(sim.state).hp, "a raid that has begun stays where it is")
		else:
			ok(b.held == "them" and Raid.reached(b, Raid.home_of(again.state)), "one that nobody has touched comes into reach")


func _fuzz() -> void:
	var a := _fresh(3, 5, 400)
	var sim: Sim = a[0]
	var b := Raid.base(sim.state)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var junk := [null, -1, 0, 1, 99999, 1.5, NAN, INF, "", "foe", true, [], [1, 2], [NAN, 1.0], {}, Vector2(1, 2), Vector2(INF, 0), Vector2(-1.0e9, 4)]
	var fired := 0
	var called := 0
	for i in 2500:
		var pid: int = [a[2][0], a[2][1], a[2][2], 0, 9, -1][rng.randi() % 6]
		var args := {}
		for k in rng.randi() % 4:
			args[["at", "what", "id", "call"][rng.randi() % 4]] = junk[rng.randi() % junk.size()]
		var what: String = ["call", "cannon", "ping"][rng.randi() % 3]
		if rng.randf() < 0.5:
			args = {"at": Raid.ground(b).get_center() + Vector2(rng.randf_range(-20, 20), rng.randf_range(-16, 16)), "what": ["ground", "foe"][rng.randi() % 2], "id": rng.randi() % 40}
		var no := sim.command(pid, what, args)
		called += 1 if what == "call" and no == "" else 0
		if i % 5 == 0:
			_stand(sim, a[2][0], _home(sim, a[1]), rng.randf() < 0.5)
			_stand(sim, a[2][1], _before(sim, rng.randf_range(5, 60)), rng.randf() < 0.2)
			_stand(sim, a[2][2], _before(sim, rng.randf_range(5, 60)), rng.randf() < 0.2)
			fired += _of(_run(sim, 0.4), "fire").size()
	fired += _of(_run(sim, 1.0), "fire").size()
	print("fuzz: 2500 commands, %d calls, %d shots, %d shells left" % [called, fired, _shells(sim)])
	ok(called > 20 and fired > 10 and _shells(sim) == 400 - fired * SimSiege.CANNON_SHELLS, "four shells a shot, never more, never fewer")
	ok(b.hp[Raid.CORE] == Raid.HP.core and Raid.stands(sim.state), "and shells alone never took the depot")


func _session(name_: String) -> Session:
	var top := Node.new()
	top.name = name_
	root.add_child(top)
	set_multiplayer(MultiplayerAPI.create_default_interface(), top.get_path())
	var s := Session.new()
	s.name = "Session"
	top.add_child(s)
	return s


## A guest calls, the host's cannon answers, and both see it.
func _guest() -> void:
	Session.folder = "user://calls-test"
	DirAccess.make_dir_recursive_absolute("user://calls-test")
	var host := _session("A")
	ok(host.play({"name": "Ann", "seed": 7}, true) == "", "hosting")
	var guest := _session("B")
	guest.join("127.0.0.1", {"name": "Bo", "ceo": "mage"})
	await create_timer(2.0).timeout
	ok(guest.my_pid == 2, "a guest is in")
	host.state.companies[1].stock["shell"] = 40
	host.state["cannon"] = {"ready": 0.0, "held": 0.0, "auto": host.state.t + 3.0, "shells": [], "n": 0}
	var b := Raid.base(host.state)
	var f := Fighter.new(2, Sim.look(guest.state, 2))
	f.pos = _before(host.sim)
	guest.fighter(f.to_net(), [])
	var heard := []
	guest.events.connect(func(list: Array) -> void: heard.append_array(list.filter(func(e: Dictionary) -> bool: return e.kind == "cannon")))
	await create_timer(0.3).timeout
	guest.command("call", {"at": [Raid.at_of(b, 15).x, Raid.at_of(b, 15).y], "what": "ground", "id": 0})
	await create_timer(1.2).timeout
	ok(SimSiege.calls(guest.state).size() == 1 and int(SimSiege.calls(guest.state)[0].pid) == 2 and heard.any(func(e: Dictionary) -> bool: return e.what == "call"), "the guest's call waits, on both machines")
	ok(SimSiege.can_hit(guest.state, 1, Raid.at_of(b, 15)) == "" and SimSiege.call_at(guest.state, SimSiege.calls(guest.state)[0]) == Raid.at_of(b, 15), "and the guest's copy knows where")
	await create_timer(2.5).timeout
	ok(heard.any(func(e: Dictionary) -> bool: return e.what == "fire" and int(e.pid) == 2) and SimSiege.calls(guest.state).is_empty(), "the host's cannon answers it as Bo's")
	guest.stop()
	host.stop()


## The key itself, in the real main.gd: shorter than PING_HOLD is a ping, longer a call, and never both.
func _key() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	main.session.play({"name": "Ann", "seed": 7}, false)
	await create_timer(1.0).timeout
	var sent := []
	ok(main.fighter != null and main.view != null, "a game runs")
	if main.fighter == null:
		return
	main.session.events.connect(func(list: Array) -> void: sent.append_array(list.filter(func(e: Dictionary) -> bool: return e.kind in ["ping", "cannon"])))
	main.session.state.companies[1].stock["shell"] = 40
	var fid: int = 0
	for wait: float in [0.1, 0.7]:
		sent.clear()
		if fid == 0:
			main.session.sim.need_foes()
			fid = main.session.sim.foes.spawn("brute", main.aim_point(), 0)
		var o: Dictionary = main.session.state.foes[fid]
		o.hp = 1.0e6
		o.max = 1.0e6
		o.x = main.aim_point().x
		o.y = main.aim_point().y
		await _press(true)
		await create_timer(wait).timeout
		if wait > 0.5:
			ok(sent.any(func(e: Dictionary) -> bool: return e.kind == "cannon" and e.what == "call"), "a hold calls while the key is still down: %s" % [sent.map(func(e: Dictionary) -> String: return e.kind + String(e.get("what", "")))])
		else:
			ok(sent.is_empty(), "nothing before the key is up")
		await _press(false)
		await create_timer(0.3).timeout
		var pings := sent.filter(func(e: Dictionary) -> bool: return e.kind == "ping").size()
		var calls := sent.filter(func(e: Dictionary) -> bool: return e.kind == "cannon" and e.what == "call").size()
		ok(pings == 1 and calls == (0 if wait < 0.3 else 1), "%.1f s: %d ping, %d call" % [wait, pings, calls])
		await create_timer(0.5).timeout
	main.session.stop()
	main.queue_free()


func _press(down: bool) -> void:
	var e := InputEventAction.new()
	e.action = &"ping"
	e.pressed = down
	Input.parse_input_event(e)
	await process_frame
	await process_frame
