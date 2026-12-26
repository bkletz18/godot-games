extends SceneTree
## Together: the warp pad (sim/warp.gd): it has to be built, warms up, can't be used in or just after a fight, recharges after a trip home
## and can be destroyed. godot --headless -s test/warp.gd

const Warp := Sim.Warp
const DT := 1.0 / 30.0
var bad := 0


func ok(yes: bool, what: String) -> void:
	if not yes:
		bad += 1
		print("FAILED ", what)


func _init() -> void:
	_build_it()
	_both_ways()
	_called_off()
	_no_way_out()
	_gone()
	_saves()
	_anywhere()
	print("warp: ", "all fine" if bad == 0 else "%d failed" % bad)
	quit(bad)


func _run(sim: Sim, seconds: float) -> Array:
	var seen := []
	for i in roundi(seconds * 30.0):
		sim.step(DT)
		seen.append_array(sim.drain_events())
	return seen


## A shared company with a camp: [sim, cid, Ann (the host), Bo (a guest), the camp's bid]
func _fresh() -> Array:
	var sim := Sim.new(7)
	sim.set_mode("together")
	Sim.Raid.take(sim)
	var cid := sim.add_company("Acme", false, "engineer")
	var ann := sim.add_player(cid, "Ann", "engineer")
	var bo := sim.add_player(cid, "Bo", "mage")
	sim.state.companies[cid].cash = 50000.0
	sim.state.companies[cid].orders.supply = false
	_run(sim, 0.2)
	return [sim, cid, ann, bo, _put(sim, ann, "camp")]


## The same with a pad that is warm, and Bo beside it: [sim, cid, Ann, Bo, camp, pad]
func _ready_pad() -> Array:
	var a := _fresh()
	var sim: Sim = a[0]
	a.append(_put(sim, a[2], Warp.KIND))
	ok(a[5] != 0, "the pad stands")
	sim.state.builds[a[5]].warm = 0.0
	_stand(sim, a[3], _pad(a) + Vector2(0, 3))
	_calm(sim)
	_run(sim, 0.2)
	return a


func _pad(a: Array) -> Vector2:
	return Sim.build_pos(a[0].state.builds[a[5]])


## Nothing of the wild wanders into the test
func _calm(sim: Sim) -> void:
	for f: Dictionary in sim.state.foes.values():
		if String(f.act) != "sleep":
			f.x = 5.0
			f.y = 5.0


func _stand(sim: Sim, pid: int, at: Vector2, down := false, hp := 100.0) -> void:
	sim.state.fighters[pid] = {"x": at.x, "y": at.y, "dir": 0.0, "hp": hp, "max": 100.0, "sta": 100.0, "mana": 0.0, "flasks": 3, "act": "down" if down else "idle", "act_t": 0.0,
		"down": down, "weapon": "pipe", "armor": "suit", "gun": ""}


func _events(seen: Array, kind: String, what := "") -> Array:
	return seen.filter(func(e: Dictionary) -> bool: return e.kind == kind and (what == "" or e.get("what", "") == what))


func _put(sim: Sim, pid: int, kind: String) -> int:
	var best := {}
	for e: Dictionary in Checks.help_cells(sim.state, sim.world, Sim.firm(sim.state, pid), kind):
		if best.is_empty() or e.good > best.good:
			best = e
	if best.is_empty() or sim.command(pid, "build", {"kind": kind, "x": best.x, "y": best.y}) != "":
		return 0
	return sim.build_at(best.x, best.y)


func _foe(at: Vector2, more := {}) -> Dictionary:
	var f := {"kind": "thug", "x": at.x, "y": at.y, "dir": 0.0, "hp": 50.0, "max": 50.0, "posture": 0.0, "cid": 0, "act": "idle", "act_t": 0.0, "atk": {}, "stag": 0.0, "slow": 0.0,
		"phase": 1, "dealt": {}, "target": 0, "home": at}
	f.merge(more, true)
	return f


func _build_it() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var ann: int = a[2]
	var bo: int = a[3]
	var camp := Sim.build_pos(sim.state.builds[a[4]])
	_stand(sim, bo, camp + Vector2(0, 3))
	ok(sim.command(bo, "travel", {"to": "hq"}) == Warp.NO_PAD, "a camp alone takes nobody home")
	ok(Warp.way(sim.state, bo) == "", "and nothing is offered")
	ok(sim.command(ann, "travel", {"to": "moon"}) == "Travel where?" and sim.command(ann, "travel", {}) == "Travel where?", "only to the camp or home")
	var home: Vector2 = sim.hq_pos(cid)
	ok(Checks.spot(sim.state, sim.world, cid, Warp.KIND, int(home.x / Defs.CELL) + 4, int(home.y / Defs.CELL), Checks.occupied(sim.state), Checks.owners(sim.state)).begins_with("A warp pad stands within"), "not at home")
	var cash: float = sim.state.companies[cid].cash
	var pad := _put(sim, ann, Warp.KIND)
	ok(pad != 0 and cash - sim.state.companies[cid].cash >= 440.0, "Ann builds a pad and pays for it")
	ok(Sim.build_pos(sim.state.builds[pad]).distance_to(camp) <= Checks.CAMP_GROUND, "by the camp")
	ok(Checks.help_cells(sim.state, sim.world, cid, Warp.KIND).is_empty(), "one is enough")
	ok(sim.command(ann, "upgrade", {"bid": pad}) != "", "it has no levels")
	_stand(sim, bo, Sim.build_pos(sim.state.builds[pad]) + Vector2(0, 3))
	_calm(sim)
	ok(sim.command(bo, "travel", {"to": "hq"}).begins_with("The warp pad warms up"), "a new pad has to warm up")
	sim.state.t += Warp.WARMS
	ok(sim.command(bo, "travel", {"to": "hq"}) == "", "then it works: " + Warp.can(sim.state, bo, "hq"))
	# a new camp somewhere else: its pad takes the place of the old one
	sim.state.builds[pad].x = 4
	sim.state.builds[pad].y = 4
	sim._index()
	var other := _put(sim, ann, Warp.KIND)
	ok(other != 0 and other != pad and not sim.state.builds.has(pad) and Warp.pad_of(sim.state, cid) == other, "a pad by a new camp replaces the old one")


func _both_ways() -> void:
	var a := _ready_pad()
	var sim: Sim = a[0]
	var bo: int = a[3]
	_stand(sim, bo, _pad(a) + Vector2(Warp.REACH + 1.0, 0))
	ok(sim.command(bo, "travel", {"to": "hq"}).begins_with("The way home starts at the warp pad"), "too far from the pad")
	_stand(sim, bo, _pad(a) + Vector2(0, 3))
	ok(Warp.way(sim.state, bo) == "hq" and sim.command(bo, "travel", {"to": "hq"}) == "", "Bo goes home")
	ok(sim.command(bo, "travel", {"to": "hq"}) == "You are on your way", "pressing again changes nothing")
	var seen := sim.drain_events()
	ok(_events(seen, "travel", "start").size() == 1, "everybody is told")
	ok(_events(seen, "ride").is_empty(), "and not as a Takeover: the view draws every ride event as one")
	seen = _run(sim, Warp.TIME.hq - 0.4)
	ok(_events(seen, "warp").is_empty(), "it takes its time")
	seen += _run(sim, 0.7)
	var warp := _events(seen, "warp")
	ok(warp.size() == 1 and warp[0].pid == bo and warp[0].at.distance_to(sim.hq_pos(a[1])) <= SimSiege.CANNON_REACH and _events(seen, "ride").is_empty(), "then he is at headquarters")
	ok(SimSiege.can_fire(sim.state, bo) != "Man the cannon at headquarters: within 12 m of it", "beside the cannon")
	_calm(sim)
	ok(sim.command(bo, "travel", {"to": "camp"}) == "", "the way back never waits: " + Warp.can(sim.state, bo, "camp"))
	seen = _run(sim, Warp.TIME.camp + 0.3)
	ok(_events(seen, "warp").size() == 1 and sim.where(bo).distance_to(_pad(a)) <= Warp.REACH, "he is beside the pad")
	_calm(sim)
	ok(sim.command(bo, "travel", {"to": "hq"}).begins_with("Your trip home recharges"), "but not home again at once")
	_stand(sim, a[2], _pad(a) + Vector2(3, 0))
	ok(Warp.can(sim.state, a[2], "hq") == "", "Ann has a trip of her own: " + Warp.can(sim.state, a[2], "hq"))
	sim.state.t += Warp.AGAIN
	ok(Warp.can(sim.state, bo, "hq") == "", "later he may")
	# six arrive in six places, all of them free
	var at := []
	for pid in range(1, 7):
		at.append(Warp._beside(sim, _pad(a), 3.4, pid))
	for i in 6:
		for j in i:
			ok(at[i].distance_to(at[j]) > 1.0, "players %d and %d don't land on each other" % [i + 1, j + 1])
		ok(sim.build_at(int(at[i].x / Defs.CELL), int(at[i].y / Defs.CELL)) == 0, "player %d lands on free ground" % (i + 1))


func _called_off() -> void:
	for how: String in ["moved", "hurt", "fought", "down", "healed"]:
		var a := _ready_pad()
		var sim: Sim = a[0]
		var bo: int = a[3]
		ok(sim.command(bo, "travel", {"to": "hq"}) == "", "%s: Bo sets off (%s)" % [how, Warp.can(sim.state, bo, "hq")])
		_run(sim, 1.0)
		match how:
			"moved": sim.state.fighters[bo].x += Warp.SLACK + 0.5
			"hurt": sim.state.fighters[bo].hp = 80.0
			"fought": sim.emit_event({"kind": "foe_hit", "fid": 999, "n": 5.0, "at": Vector2.ZERO, "how": "gun", "pid": bo, "cid": a[1]})
			"down": _stand(sim, bo, sim.where(bo), true, 0.0)
			"healed":
				sim.emit_event({"kind": "foe_hit", "fid": 999, "n": 5.0, "at": Vector2.ZERO, "how": "burn", "pid": bo, "cid": a[1]})
				sim.state.fighters[bo].hp = 120.0
		var seen := _run(sim, Warp.TIME.hq)
		var off := _events(seen, "travel", "cancel")
		if how == "healed":
			ok(off.is_empty() and _events(seen, "warp").size() == 1, "healing, and a fire that burns on, stop nobody")
		else:
			ok(off.size() == 1 and off[0].why == ("hurt" if how == "down" else how) and _events(seen, "warp").is_empty() and Warp.going(sim.state, bo).is_empty(), "%s: called off" % how)
			ok(float(Warp.book(sim.state).get("next", {}).get(bo, 0.0)) == 0.0, "%s: and nothing to recharge" % how)


func _no_way_out() -> void:
	var a := _ready_pad()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var bo: int = a[3]
	var say := "Enemies are too close to travel"
	sim.state.foes[9001] = _foe(_pad(a) + Vector2(Warp.NEAR - 1.0, 0))
	ok(Warp.can(sim.state, bo, "hq") == say, "an enemy close by keeps him here")
	for calm: Dictionary in [{"act": "sleep"}, {"act": "dead"}, {"hp": 0.0}, {"cid": cid, "kind": "guard"}, {"from": cid}, {"rider": bo}, {"x": 5.0, "y": 5.0}]:
		sim.state.foes[9001] = _foe(_pad(a) + Vector2(4, 0), calm)
		ok(Warp.can(sim.state, bo, "hq") == "", "but not one with %s" % calm)
	sim.state.foes.erase(9001)
	sim.state.fighters[bo].hp = 70.0
	_run(sim, 0.2)
	ok(sim.command(bo, "travel", {"to": "hq"}).begins_with("You are in a fight"), "nor right after a hit")
	_run(sim, Warp.QUIET)
	_calm(sim)
	ok(Warp.can(sim.state, bo, "hq") == "", "a quiet moment later he may: " + Warp.can(sim.state, bo, "hq"))
	sim.emit_event({"kind": "foe_hit", "fid": 999, "n": 5.0, "at": Vector2.ZERO, "how": "gun", "pid": bo, "cid": cid})
	ok(Warp.can(sim.state, bo, "hq").begins_with("You are in a fight"), "hitting somebody counts as well")
	_stand(sim, a[2], _pad(a) + Vector2(3, 0))
	ok(Warp.can(sim.state, a[2], "hq") == "", "for him alone")


func _gone() -> void:
	var a := _ready_pad()
	var sim: Sim = a[0]
	var bo: int = a[3]
	_stand(sim, bo, sim.hq_pos(a[1]) + Vector2(0, 4))
	ok(sim.command(bo, "travel", {"to": "camp"}) == "", "off to the camp")
	_run(sim, 1.0)
	sim.hurt_build(a[5], 9999.0)
	var seen := _run(sim, Warp.TIME.camp)
	var off := _events(seen, "travel", "cancel")
	ok(off.size() == 1 and off[0].why == "gone" and _events(seen, "warp").is_empty(), "the pad is destroyed meanwhile: he stays")
	ok(sim.command(bo, "travel", {"to": "camp"}) == Warp.NO_PAD, "and somebody has to build a new one")


func _saves() -> void:
	var a := _ready_pad()
	var sim: Sim = a[0]
	var bo: int = a[3]
	Warp._part(sim.state, "next")[a[2]] = sim.state.t + 50.0
	ok(sim.command(bo, "travel", {"to": "hq"}) == "", "a trip begins")
	_run(sim, 0.5)
	var other := Sim.new(1)
	ok(other.from_save(JSON.parse_string(JSON.stringify(sim.to_save()))), "saved in the middle of it")
	ok(Warp.pad_of(other.state, a[1]) == a[5], "the pad is there after loading")
	var seen := _run(other, Warp.TIME.hq + 1.0)
	ok(_events(seen, "warp").is_empty() and Warp.going_nobody(other.state), "the trip is dropped, nobody is moved")
	ok(float(Warp.book(other.state).get("next", {}).get(a[2], 0.0)) > other.state.t, "but loading doesn't recharge anything")


## Not only beside a pad: other ways out of the land ask the same question
func _anywhere() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var bo: int = a[3]
	_stand(sim, bo, sim.hq_pos(a[1]) + Vector2(0, 4))
	_calm(sim)
	_run(sim, 0.2)
	_calm(sim)
	ok(Warp.fighting(sim.state, bo) == "", "no pad, no fight: " + Warp.fighting(sim.state, bo))
	sim.state.fighters[bo].hp = 60.0
	_run(sim, 0.2)
	_calm(sim)
	ok(Warp.fighting(sim.state, bo).begins_with("You are in a fight"), "a hit counts without a pad as well")
