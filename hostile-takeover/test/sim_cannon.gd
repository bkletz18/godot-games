extends SceneTree
## Together: the headquarters cannon (four shells a shot, five seconds in the air, a big blast on creatures, nests, the Warden and his anchors)
## and the ride between the siege camp and headquarters. godot --headless -s test/sim_cannon.gd

var bad := 0
const DT := 1.0 / 30.0


func ok(yes: bool, what: String) -> void:
	if not yes:
		bad += 1
		print("FAILED ", what)


func _init() -> void:
	_versus()
	_refused()
	_lands()
	_siege()
	_stones()
	_save()
	_ride()
	_holds()
	_fuzz()
	print("sim_cannon: ", "all fine" if bad == 0 else "%d failed" % bad)
	quit(bad)


func _run(sim: Sim, seconds: float) -> Array:
	var seen := []
	for i in roundi(seconds * 30.0):
		sim.step(DT)
		seen.append_array(sim.drain_events())
	return seen


## A shared company with two players and shells in storage: [sim, cid, Ann (the host), Bo (a guest)]
func _fresh(world_seed := 7, shells := 40) -> Array:
	var sim := Sim.new(world_seed)
	sim.set_mode("together")
	Sim.Raid.take(sim)                    # 5.12: the ore depot is theirs already, so camps can be set
	var cid := sim.add_company("Acme", false, "engineer")
	var ann := sim.add_player(cid, "Ann", "engineer")
	var bo := sim.add_player(cid, "Bo", "mage")
	sim.state.companies[cid].cash = 50000.0
	sim.state.companies[cid].stock["shell"] = shells
	_run(sim, 0.2)
	return [sim, cid, ann, bo]


func _stand(sim: Sim, pid: int, at: Vector2, down := false, hp := 100.0) -> void:
	sim.state.fighters[pid] = {"x": at.x, "y": at.y, "dir": 0.0, "hp": hp, "max": 100.0, "sta": 100.0, "mana": 0.0, "flasks": 3, "act": "down" if down else "idle", "act_t": 0.0,
		"down": down, "weapon": "pipe", "armor": "suit", "gun": ""}


func _events(seen: Array, kind: String, what := "") -> Array:
	return seen.filter(func(e: Dictionary) -> bool: return e.kind == kind and (what == "" or e.get("what", "") == what))


func _spot(sim: Sim, cid: int, kind: String) -> Vector2i:
	var best := Vector2i(-1, -1)
	var top := -1.0
	for e: Dictionary in Checks.help_cells(sim.state, sim.world, cid, kind):
		if not e.get("land", false) and e.good > top and sim.can_build(cid, kind, e.x, e.y) == "":
			top = e.good
			best = Vector2i(e.x, e.y)
	return best


func _build(sim: Sim, pid: int, kind: String) -> int:
	var at := _spot(sim, Sim.firm(sim.state, pid), kind)
	if at.x < 0 or sim.command(pid, "build", {"kind": kind, "x": at.x, "y": at.y}) != "":
		return 0
	return sim.build_at(at.x, at.y)


func _home(sim: Sim, cid: int) -> Vector2:
	return sim.hq_pos(cid) + Vector2(0, 4.0)


## Ann at the lair, the siege started, the Warden past his first roar. Returns his creature.
func _begin(sim: Sim, ann: int) -> Dictionary:
	_stand(sim, ann, World.lair("hills") + Vector2(6, 0))
	ok(sim.command(ann, "siege", {"do": "start"}) == "", "the siege starts")
	_run(sim, 2.5)
	return sim.state.foes.get(int(sim.state.siege.get("fid", 0)), {})


## 5.14: a nest in the cannon's reach, with this player standing where they see it. Its id.
func _nest(sim: Sim, cid: int, pid: int) -> int:
	for id: int in sim.state.nests:
		var n: Dictionary = sim.state.nests[id]
		if n.hp * (1.0 - SimSiege.NEST_FLOOR) > SimSiege.CANNON_DMG and Vector2(n.x, n.y).distance_to(sim.hq_pos(cid)) < SimSiege.CANNON_FAR - 4.0:
			_stand(sim, pid, Vector2(n.x, n.y) + Vector2(-SimSiege.CANNON_EYES + 5.0, 0))
			return id
	return 0


## An open spot in the Lowlands, well away from everything.
func _field(sim: Sim, cid: int) -> Vector2:
	return sim.hq_pos(cid) + Vector2(40, 0)


func _versus() -> void:
	var old := Sim.new(3)
	var cid := old.add_company("Solo", false, "engineer")
	old.state.companies[cid].stock["shell"] = 40
	_stand(old, cid, old.hq_pos(cid) + Vector2(0, 4))
	ok(old.command(cid, "cannon", {"at": old.hq_pos(cid) + Vector2(30, 0)}) == "Not in this mode", "no cannon in versus")
	ok(old.command(cid, "ride", {"to": "camp"}) == "Not in this mode", "and no ride")
	_run(old, 1.0)
	ok(not old.state.has("cannon") and not old.state.has("rides") and int(old.state.companies[cid].stock.shell) == 40, "versus is as it was")


func _refused() -> void:
	var a := _fresh(7, 6)
	var sim: Sim = a[0]
	var cid: int = a[1]
	var ann: int = a[2]
	var c: Dictionary = sim.state.companies[cid]
	var to := _field(sim, cid)
	ok(sim.command(ann, "cannon", {"at": to}).begins_with("Man the cannon at headquarters"), "nobody there: " + sim.command(ann, "cannon", {"at": to}))
	_stand(sim, ann, sim.hq_pos(cid) + Vector2(SimSiege.CANNON_REACH + 3.0, 0))
	ok(sim.command(ann, "cannon", {"at": to}).begins_with("Man the cannon at headquarters"), "too far from headquarters")
	_stand(sim, ann, _home(sim, cid), true)
	ok(sim.command(ann, "cannon", {"at": to}).begins_with("Man the cannon"), "not while down")
	_stand(sim, ann, _home(sim, cid))
	for junk: Variant in [null, "there", Vector2(NAN, 3), Vector2(-5, 10), [1], [INF, 2.0], Vector2(1.0e7, 5), {}, 7]:
		ok(sim.command(ann, "cannon", {"at": junk}) == "Pick a spot on the map", "a spot that is none: %s" % str(junk))
	ok(sim.command(ann, "cannon", {}) == "Pick a spot on the map", "no spot at all")
	ok(int(c.stock.shell) == 6 and not sim.state.has("cannon"), "nothing was spent on any of that")
	ok(SimSiege.can_fire(sim.state, ann) == "", "the cannon is ready")
	ok(sim.command(ann, "cannon", {"at": [to.x, to.y]}) == "", "a shot, the spot as [x, y]")
	ok(int(c.stock.shell) == 6 - SimSiege.CANNON_SHELLS, "four shells from storage (%d left)" % int(c.stock.shell))
	var no := sim.command(ann, "cannon", {"at": to})
	ok(no.begins_with("The cannon is reloading"), "reloading: " + no)
	_run(sim, SimSiege.CANNON_RELOAD - 0.5)
	ok(sim.command(a[3], "cannon", {"at": to}).begins_with("Man the cannon"), "Bo is not at headquarters")
	ok(sim.command(ann, "cannon", {"at": to}).begins_with("The cannon is reloading"), "still reloading after 7.5 s")
	_run(sim, 0.6)
	no = sim.command(ann, "cannon", {"at": to})
	ok(no.begins_with("The cannon takes 4 shells") and int(c.stock.shell) == 2, "reloaded, but two shells are not enough: " + no)
	c.stock.shell = 4
	ok(sim.command(ann, "cannon", {"at": to}) == "" and int(c.stock.shell) == 0, "the last four go")
	# the reload is the company's: Bo waits as well
	c.stock.shell = 20
	_stand(sim, a[3], _home(sim, cid) + Vector2(2, 0))
	ok(sim.command(a[3], "cannon", {"at": to}).begins_with("The cannon is reloading"), "one cannon, one reload for everybody")


func _lands() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var bo: int = a[3]
	var to := _field(sim, cid)
	_stand(sim, a[2], to + Vector2(1, 0))             # Ann stands in the blast
	_stand(sim, bo, _home(sim, cid))
	var near: int = sim.foes.spawn("brute", to + Vector2(SimSiege.CANNON_R - 1.0, 0), 0)
	var far: int = sim.foes.spawn("brute", to + Vector2(SimSiege.CANNON_R + 6.0, 0), 0)
	var mine: int = sim.foes.spawn("guard", to + Vector2(0, 2), cid)
	for fid: int in [near, far, mine]:
		sim.state.foes[fid].max = 1000.0
		sim.state.foes[fid].hp = 1000.0
	var hq: Dictionary = sim.state.builds[sim.hq_bid(cid)]
	var hq_hp: float = hq.hp
	var said := sim.command(bo, "cannon", {"at": to})
	ok(said == "", "a guest fires: " + said)
	var seen := sim.drain_events()
	var shot := _events(seen, "cannon", "fire")
	ok(shot.size() == 1 and shot[0].pid == bo and shot[0].cid == cid and shot[0].to == to and shot[0].from == sim.hq_pos(cid) and is_equal_approx(shot[0].t, SimSiege.CANNON_FLIGHT) and is_equal_approx(shot[0].r, SimSiege.CANNON_R),
		"everybody is told at once where it will land")
	var k: Dictionary = sim.state.cannon
	ok(k.shells.size() == 1 and k.shells[0].at == to and is_equal_approx(k.shells[0].t, sim.state.t + SimSiege.CANNON_FLIGHT) and k.shells[0].pid == bo, "and the state shows it in flight")
	ok(SimSiege.CANNON_R >= SimSiege.SHELL_R * 2.0 and SimSiege.CANNON_DMG >= SimSiege.SHELL_DMG * 3.9, "twice a mortar's radius, four times its damage")
	seen = _run(sim, SimSiege.CANNON_FLIGHT - 0.4)
	for fid: int in [near, far, mine]:              # they walk about: keep them where they were
		sim.state.foes[fid].x = [to.x + SimSiege.CANNON_R - 1.0, to.x + SimSiege.CANNON_R + 6.0, to.x][[near, far, mine].find(fid)]
		sim.state.foes[fid].y = to.y + (2.0 if fid == mine else 0.0)
	ok(_events(seen, "cannon", "land").is_empty() and _events(seen, "foe_hit").filter(func(e: Dictionary) -> bool: return e.get("shell", false)).is_empty(), "nothing lands before its time")
	var far_hp: float = sim.state.foes[far].hp
	seen = _run(sim, 0.6)
	var land := _events(seen, "cannon", "land")
	ok(land.size() == 1 and land[0].at == to and land[0].hit and land[0].pid == bo, "it lands after five seconds")
	var hits := _events(seen, "foe_hit").filter(func(e: Dictionary) -> bool: return e.get("shell", false))
	ok(hits.size() == 1 and hits[0].fid == near and hits[0].how == "blast" and is_equal_approx(hits[0].n, SimSiege.CANNON_DMG), "a creature in the circle takes the blast (%s)" % str(hits.map(func(e: Dictionary) -> float: return e.n)))
	ok(is_equal_approx(sim.state.foes[far].hp, far_hp), "one outside takes nothing")
	ok(sim.state.foes[mine].hp > 1000.0 - SimSiege.CANNON_DMG * 0.5, "the company's own guard takes no blast (%.0f of 1000: it is fighting the brute)" % sim.state.foes[mine].hp)
	ok(is_equal_approx(sim.state.fighters[a[2]].hp, 100.0) and not sim.is_down(a[2]), "a player in the circle takes nothing")
	ok(is_equal_approx(hq.hp, hq_hp) and sim.state.cannon.shells.is_empty(), "no building is touched, and the shell is gone")
	# on its own doorstep
	_run(sim, SimSiege.CANNON_RELOAD)
	ok(sim.command(bo, "cannon", {"at": sim.hq_pos(cid)}) == "", "onto headquarters itself")
	_run(sim, SimSiege.CANNON_FLIGHT + 0.3)
	ok(is_equal_approx(hq.hp, hq_hp), "headquarters stands as before")


## In a siege: blast for his hardening, the firer's tally, a quarter once he is hard to blasts. Out of one the sleeper sleeps on.
func _siege() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var ann: int = a[2]
	var bo: int = a[3]
	var lair := World.lair("hills")
	_stand(sim, bo, _home(sim, cid))
	_stand(sim, ann, lair + Vector2(-30, 0))
	ok(sim.command(bo, "cannon", {"at": lair}).begins_with("Too far for the cannon"), "the lair is out of reach without a camp")
	sim.state.companies[cid].orders.supply = false      # or the trucks take the shells there
	ok(_build(sim, ann, "camp") != 0, "a camp")
	var no := sim.command(bo, "cannon", {"at": lair})
	ok(no == "", "a shot at the sleeping Warden: " + no)
	var seen := _run(sim, SimSiege.CANNON_FLIGHT + 0.5)
	var w: Dictionary = sim.state.foes[int(sim.state.regions.hills.fid)]
	ok(sim.state.siege.is_empty() and w.act == "sleep" and is_equal_approx(w.hp, w.max), "does not wake him: the siege is started at the lair")
	ok(_events(seen, "cannon", "land").size() == 1 and not _events(seen, "cannon", "land")[0].hit, "the shell is wasted")
	var f := _begin(sim, ann)
	var fid: int = sim.state.siege.fid
	_run(sim, SimSiege.CANNON_RELOAD)
	var was: float = f.hp
	ok(sim.command(bo, "cannon", {"at": Vector2(f.x, f.y)}) == "", "Bo fires at the Warden from headquarters")
	seen = _run(sim, SimSiege.CANNON_FLIGHT - 0.3)
	f.x = lair.x                                        # he may have walked: put him under it
	f.y = lair.y
	sim.state.cannon.shells[0].at = lair
	seen = _run(sim, 0.6)
	var hits := _events(seen, "foe_hit").filter(func(e: Dictionary) -> bool: return e.get("shell", false) and e.fid == fid)
	ok(hits.size() == 1 and hits[0].how == "blast" and is_equal_approx(was - f.hp, SimSiege.CANNON_DMG), "the Warden loses %.0f" % (was - f.hp))
	ok(is_equal_approx(float(sim.state.siege.dealt.get("blast", 0.0)), SimSiege.CANNON_DMG), "counted as blast for his hardening (%.0f)" % float(sim.state.siege.dealt.get("blast", 0.0)))
	var st: Dictionary = sim.state.siege.stats
	ok(st.has(bo) and is_equal_approx(st[bo].shells, 1.0) and is_equal_approx(st[ann].shells, 0.0), "the shell is Bo's in the tally")
	ok(is_equal_approx(float(sim.state.players[bo].stats.get("shells", 0.0)), 1.0), "and in his own for good")
	# only blasts hurt him so far: at 66% he hardens against them
	f.hp = f.max * 0.66
	seen = _run(sim, 0.3)
	var warn := _events(seen, "siege", "harden")
	ok(warn.size() == 1 and warn[0].family == "blast", "he hardens against blasts")
	_run(sim, SimSiege.WARN + 0.3)
	ok(sim.state.siege.hard == "blast", "and is hard to them")
	_run(sim, SimSiege.CANNON_RELOAD)
	was = f.hp
	ok(sim.command(bo, "cannon", {"at": lair}) == "", "another shot")
	_run(sim, SimSiege.CANNON_FLIGHT - 0.3)
	f.x = lair.x
	f.y = lair.y
	seen = _run(sim, 0.6)
	hits = _events(seen, "foe_hit").filter(func(e: Dictionary) -> bool: return e.get("shell", false) and e.fid == fid)
	ok(hits.size() == 1 and hits[0].get("blocked", false) and is_equal_approx(was - f.hp, SimSiege.CANNON_DMG * SimSiege.HARD), "hardened, it does a quarter (%.0f)" % (was - f.hp))


## Anchors and nests.
func _stones() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var ann: int = a[2]
	var bo: int = a[3]
	_stand(sim, bo, _home(sim, cid))
	# a nest, anywhere
	var nid := _nest(sim, cid, ann)
	ok(nid != 0, "there is a nest to shoot at")
	var n: Dictionary = sim.state.nests[nid]
	var was: float = n.hp
	ok(sim.command(bo, "cannon", {"at": Vector2(n.x, n.y) + Vector2(3, 0)}) == "", "a shot at a nest")
	var seen := _run(sim, SimSiege.CANNON_FLIGHT + 0.3)
	ok(is_equal_approx(was - n.hp, SimSiege.CANNON_DMG) and _events(seen, "nest", "hit").size() == 1, "the nest loses %.0f" % (was - n.hp))
	# his anchors
	sim.state.companies[cid].orders.supply = false
	var camp := _build(sim, ann, "camp")
	var f := _begin(sim, ann)
	var g: Dictionary = sim.state.siege
	g.stage = 1
	g.warn = {"family": "", "at": sim.state.t}
	f.hp = f.max * 0.3
	_run(sim, 0.5)
	ok(g.stage == 2 and g.anchors.size() == 3, "anchors are up")
	var x: Dictionary = {}
	for o: Dictionary in g.anchors:
		if x.is_empty() or Vector2(o.x, o.y).distance_to(Sim.build_pos(sim.state.builds[camp])) < Vector2(x.x, x.y).distance_to(Sim.build_pos(sim.state.builds[camp])):
			x = o
	_run(sim, SimSiege.CANNON_RELOAD)
	ok(sim.command(bo, "cannon", {"at": Vector2(x.x, x.y) + Vector2(0, 4)}) == "", "a shot at an anchor")
	seen = _run(sim, SimSiege.CANNON_FLIGHT + 0.3)
	var hit := _events(seen, "anchor_hit")
	ok(hit.size() == 1 and hit[0].id == x.id and hit[0].how == "blast" and is_equal_approx(hit[0].n, SimSiege.CANNON_DMG), "the anchor in the circle loses %s, the others nothing" % str(hit.map(func(e: Dictionary) -> float: return e.n)))
	ok(is_equal_approx(g.stats[bo].shells, 1.0), "and the shell counts for Bo")


## A shell in flight is saved and lands after loading.
func _save() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var bo: int = a[3]
	_stand(sim, bo, _home(sim, cid))
	var nid := _nest(sim, cid, a[2])
	var n: Dictionary = sim.state.nests[nid]
	var at := Vector2(n.x, n.y)
	ok(sim.command(bo, "cannon", {"at": at}) == "", "a shot")
	_run(sim, 2.0)
	var text := JSON.stringify(sim.to_save())
	var again := Sim.new(1)
	ok(again.from_save(JSON.parse_string(text)), "saved with a shell in the air")
	var k: Dictionary = again.state.get("cannon", {})
	ok(k.get("shells", []).size() == 1 and k.shells[0].at is Vector2 and k.shells[0].at.is_equal_approx(at) and int(k.shells[0].pid) == bo, "the shell is still on its way after loading")
	ok(int(again.state.companies[cid].stock.shell) == 40 - SimSiege.CANNON_SHELLS and float(k.ready) > again.state.t, "storage and reload as they were")
	var was: float = again.state.nests[nid].hp
	var seen := _run(again, 2.0)
	ok(_events(seen, "cannon", "land").is_empty(), "not early")
	seen = _run(again, 1.5)
	var land := _events(seen, "cannon", "land")
	ok(land.size() == 1 and land[0].hit and is_equal_approx(was - again.state.nests[nid].hp, SimSiege.CANNON_DMG), "it lands on time and bites (%.0f)" % (was - again.state.nests[nid].hp))
	ok(again.state.cannon.shells.is_empty(), "once")
	# a ride does not outlive a save: nobody is at the table yet
	var camp := _build(sim, a[2], "camp")
	_stand(sim, bo, Sim.build_pos(sim.state.builds[camp]) + Vector2(0, 3))
	ok(sim.command(bo, "ride", {"to": "hq"}) == "", "Bo starts a ride")
	var other := Sim.new(1)
	ok(other.from_save(JSON.parse_string(JSON.stringify(sim.to_save()))), "saved in the middle of a ride")
	seen = _run(other, 4.0)
	ok(other.state.get("rides", {}).is_empty() and _events(seen, "warp").is_empty(), "the ride is dropped, nobody is moved")


func _ride() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var ann: int = a[2]
	var bo: int = a[3]
	_stand(sim, ann, _home(sim, cid))
	ok(sim.command(ann, "ride", {"to": "camp"}).contains("Set a camp"), "no camp, no ride: " + sim.command(ann, "ride", {"to": "camp"}))
	ok(sim.command(ann, "ride", {"to": "moon"}) == "Ride where?" and sim.command(ann, "ride", {}) == "Ride where?", "only to the camp or home")
	sim.state.companies[cid].orders.supply = false      # the trucks would take the shells to the camp
	var camp := _build(sim, ann, "camp")
	var at_camp := Sim.build_pos(sim.state.builds[camp])
	ok(sim.command(ann, "ride", {"to": "hq"}).begins_with("The ride home leaves from the siege camp"), "home only from the camp")
	_stand(sim, bo, at_camp + Vector2(SimSiege.RIDE_REACH + 4.0, 0))
	ok(sim.command(bo, "ride", {"to": "hq"}).begins_with("The ride home leaves"), "Bo is too far from the camp")
	ok(sim.command(bo, "ride", {"to": "camp"}).begins_with("The ride to the camp leaves from headquarters"), "and far from headquarters")
	_stand(sim, bo, at_camp + Vector2(0, 3), true)
	ok(sim.command(bo, "ride", {"to": "hq"}) == "You can't ride while you are down", "not while down")
	# Bo (a guest) rides home
	_stand(sim, bo, at_camp + Vector2(0, 3))
	ok(SimSiege.can_ride(sim.state, bo, "hq") == "" and sim.command(bo, "ride", {"to": "hq"}) == "", "Bo rides home from the camp")
	var seen := sim.drain_events()
	ok(_events(seen, "ride", "start").size() == 1 and sim.state.rides.has(bo) and is_equal_approx(sim.state.rides[bo].at, sim.state.t + SimSiege.RIDE_TIME), "the three seconds begin")
	seen = _run(sim, SimSiege.RIDE_TIME - 0.3)
	ok(_events(seen, "warp").is_empty() and sim.where(bo).distance_to(at_camp) < 4.0, "still at the camp")
	seen = _run(sim, 0.5)
	var warp := _events(seen, "warp")
	ok(warp.size() == 1 and warp[0].pid == bo and warp[0].cid == cid and warp[0].at.distance_to(sim.hq_pos(cid)) <= SimSiege.CANNON_REACH, "then Bo's own machine is told to put him at headquarters")
	ok(sim.where(bo).distance_to(sim.hq_pos(cid)) <= SimSiege.CANNON_REACH and not sim.state.rides.has(bo) and _events(seen, "ride", "done").size() == 1, "and the rules have him there")
	ok(SimSiege.can_fire(sim.state, bo) == "", "within reach of the cannon: " + SimSiege.can_fire(sim.state, bo))
	# and back
	ok(sim.command(bo, "ride", {"to": "camp"}) == "", "back to the camp")
	seen = _run(sim, SimSiege.RIDE_TIME + 0.2)
	ok(_events(seen, "warp").size() == 1 and sim.where(bo).distance_to(at_camp) <= SimSiege.RIDE_REACH, "he is beside the camp again")
	ok(SimSiege.can_ride(sim.state, bo, "hq") == "", "from where he can ride home again")
	# walking off calls it off
	ok(sim.command(bo, "ride", {"to": "hq"}) == "", "again")
	_run(sim, 1.0)
	_stand(sim, bo, sim.where(bo) + Vector2(SimSiege.RIDE_SLACK + 0.5, 0))
	seen = _run(sim, SimSiege.RIDE_TIME)
	var off := _events(seen, "ride", "cancel")
	ok(off.size() == 1 and off[0].why == "moved" and off[0].pid == bo and _events(seen, "warp").is_empty() and not sim.state.rides.has(bo), "a step aside calls the ride off")
	# so does a blow
	ok(sim.command(bo, "ride", {"to": "hq"}) == "", "once more")
	_run(sim, 1.0)
	sim.state.fighters[bo].hp = 80.0
	seen = _run(sim, SimSiege.RIDE_TIME)
	off = _events(seen, "ride", "cancel")
	ok(off.size() == 1 and off[0].why == "hurt" and _events(seen, "warp").is_empty(), "a blow calls the ride off")
	# healing does not
	ok(sim.command(bo, "ride", {"to": "hq"}) == "", "and once more")
	_run(sim, 1.0)
	sim.state.fighters[bo].hp = 95.0
	seen = _run(sim, SimSiege.RIDE_TIME)
	ok(_events(seen, "warp").size() == 1, "getting better does not")
	# the camp goes while somebody rides to it
	ok(sim.command(bo, "ride", {"to": "camp"}) == "", "to the camp")
	_run(sim, 1.0)
	ok(sim.command(ann, "demolish", {"bid": camp}) == "", "Ann knocks the camp down")
	seen = _run(sim, SimSiege.RIDE_TIME)
	off = _events(seen, "ride", "cancel")
	ok(off.size() == 1 and off[0].why == "gone" and _events(seen, "warp").is_empty() and sim.where(bo).distance_to(sim.hq_pos(cid)) <= SimSiege.CANNON_REACH, "no camp to arrive at: he stays")


## Alone, going home for the cannon must not lose the siege: a ride and a fresh shot keep it alive.
func _holds() -> void:
	var sim := Sim.new(7)
	sim.set_mode("together")
	Sim.Raid.take(sim)                    # 5.12: the ore depot is theirs already, so camps can be set
	var cid := sim.add_company("Acme", false, "engineer")
	var ann := sim.add_player(cid, "Ann", "engineer")
	sim.state.companies[cid].cash = 50000.0
	sim.state.companies[cid].stock["shell"] = 40
	_run(sim, 0.2)
	sim.state.companies[cid].orders.supply = false
	var camp := _build(sim, ann, "camp")
	var at_camp := Sim.build_pos(sim.state.builds[camp])
	_begin(sim, ann)
	sim.hid.siege.pack_at = 1.0e9                       # nobody guards the camp while she is away: no pack,
	sim.state.builds[camp].hp = 1.0e7                   # and the Warden, who walks over and breaks it within 20 s, gets nowhere
	_stand(sim, ann, _home(sim, cid))
	_run(sim, SimSiege.LOST_AFTER - 3.0)
	ok(SimSiege.on(sim.state), "17 s away: the siege still stands")
	ok(sim.command(ann, "cannon", {"at": World.lair("hills")}) == "", "she fires: " + SimSiege.can_fire(sim.state, ann))
	_run(sim, SimSiege.CANNON_HOLDS - 1.0)
	ok(SimSiege.on(sim.state), "a shot holds the siege for half a minute")
	var back := sim.command(ann, "ride", {"to": "camp"})
	ok(back == "", "she rides back: " + back)
	_run(sim, SimSiege.RIDE_TIME + 0.3)
	ok(SimSiege.on(sim.state) and sim.where(ann).distance_to(at_camp) < SimSiege.RIDE_REACH and at_camp.distance_to(World.lair("hills")) <= SimSiege.LOST_REACH, "and is back at the camp with the siege on")
	_stand(sim, ann, _home(sim, cid))
	var seen := _run(sim, SimSiege.LOST_AFTER + 2.0)
	ok(not SimSiege.on(sim.state) and _events(seen, "siege", "lost").size() == 1, "staying away without firing still loses it")


## Nonsense never breaks it, and shells are never made from nothing.
func _fuzz() -> void:
	var a := _fresh(3, 400)
	var sim: Sim = a[0]
	var cid: int = a[1]
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var lair := World.lair("hills")
	_build(sim, a[2], "camp")
	sim.state.companies[cid].orders.supply = false      # or the trucks take shells to the camp
	var junk := [null, -1, 0, 1, 99999, 1.5, NAN, INF, "", "hq", "camp", true, [], [1, 2], [NAN, 1.0], ["a", "b"], {}, Vector2(1, 2), Vector2(INF, 0), lair, Vector2(-1.0e9, 4)]
	var keys := ["at", "to", "do", "id", "x", "y"]
	var fired := 0
	var rode := 0
	for i in 3000:
		var pid: int = [a[2], a[3], 0, 5, -1][rng.randi() % 5]
		var args := {}
		for k in rng.randi() % 3:
			args[keys[rng.randi() % keys.size()]] = junk[rng.randi() % junk.size()]
		var what: String = ["cannon", "ride", "siege"][rng.randi() % 3]
		if what == "cannon" and rng.randf() < 0.6:
			args = {"at": lair + Vector2(rng.randf_range(-40, 40), rng.randf_range(-40, 40))}
		if what == "ride" and rng.randf() < 0.6:
			args = {"to": ["hq", "camp"][rng.randi() % 2]}
		var said := sim.command(pid, what, args)
		fired += 1 if what == "cannon" and said == "" else 0
		rode += 1 if what == "ride" and said == "" else 0
		if i % 5 == 0:
			var camp := Checks.camp_at(sim.state, cid)
			_stand(sim, a[2], sim.hq_pos(cid) + Vector2(rng.randf_range(-9, 9), rng.randf_range(-9, 9)), rng.randf() < 0.15)
			_stand(sim, a[3], (camp if camp != Vector2.INF and rng.randf() < 0.6 else lair) + Vector2(rng.randf_range(-9, 9), rng.randf_range(-9, 9)), rng.randf() < 0.2)
		if i % 2 == 0:
			_run(sim, 0.3)
	_run(sim, SimSiege.CANNON_FLIGHT + 1.0)
	var left := int(sim.state.companies[cid].stock.get("shell", 0))
	print("fuzz: 3000 commands, %d shots, %d rides, %d shells left" % [fired, rode, left])
	ok(fired > 10 and rode > 10, "shots were fired and rides taken")
	ok(left == 400 - fired * SimSiege.CANNON_SHELLS and left >= 0, "four shells a shot, never more, never fewer")
	ok(sim.state.cannon.shells.is_empty(), "nothing hangs in the air for ever")
