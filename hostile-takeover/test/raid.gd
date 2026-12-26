extends SceneTree
## The raid on the ore depot (version 5.12): where it stands, what shells and blows do to it, its people, pings, the camp that waits for it, saves and a guest.
## godot --headless --path . -s test/raid.gd        How long a raid takes is test/raid_wins.gd.

const Raid := preload("res://sim/raid.gd")
const DT := 1.0 / 30.0
const SEEDS := 30
var bad := 0


func ok(yes: bool, what: String) -> void:
	if not yes:
		bad += 1
		print("FAILED ", what)


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	_place()
	_shells()
	_cannon()
	_blows()
	_people()
	_rooms()
	_old_plan()
	_ping_solo()
	_ping_crew()
	_camp()
	_capture()
	_old_saves()
	_versus()
	await _guest()
	print("raid: ", "all fine" if bad == 0 else "%d FAILED" % bad)
	quit(bad)


## One company with one player or two: [sim, cid, Ann, Bo]
func _fresh(world_seed := 7, two := false) -> Array:
	var sim := Sim.new(world_seed)
	sim.set_mode("together")
	var cid := sim.add_company("Acme", false, "engineer")
	var ann := sim.add_player(cid, "Ann", "engineer")
	var bo := sim.add_player(cid, "Bo", "mage") if two else 0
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
	return seen.filter(func(e: Dictionary) -> bool: return e.kind == kind and (what == "" or e.get("what", "") == what))


func _before(sim: Sim, far := 6.0) -> Vector2:
	var b := Raid.base(sim.state)
	return Raid.spot(b, Raid.GATE) + Raid.out_way(b) * far


## The mortar as near the depot as it may stand.
func _mortar(sim: Sim, cid: int, pid: int) -> int:
	var best := {}
	var near := INF
	for e: Dictionary in Checks.help_cells(sim.state, sim.world, cid, "mortar"):
		var d := (Vector2(e.x + 1, e.y + 1) * Defs.CELL).distance_to(Raid.middle(sim.state))
		if d < near and not e.get("land", false):
			near = d
			best = e
	if best.is_empty() or sim.command(pid, "build", {"kind": "mortar", "x": best.x, "y": best.y}) != "":
		return 0
	return sim.build_at(best.x, best.y)


func _place() -> void:
	var slow := 0
	var line := []
	var far := 0.0
	var rocky := {}
	for s in range(1, SEEDS + 1):
		var sim := Sim.new(s)
		var t := Time.get_ticks_msec()
		sim.set_mode("together")
		slow = maxi(slow, Time.get_ticks_msec() - t)
		var b := Raid.base(sim.state)
		ok(b.get("held", "") == "them", "a depot on seed %d" % s)
		if b.is_empty():
			continue
		var w := sim.world
		var lair := World.lair("hills")
		var mid := Raid.middle(sim.state)
		line.append(roundi(mid.distance_to(lair)))
		var g := Raid.ground(b)
		ok(mid.distance_to(lair) >= Raid.NEAR and lair.distance_to(lair.clamp(g.position, g.end)) >= Raid.CORNER, "clear of the lair, seed %d" % s)
		for i in Raid.PARTS.size():         # 5.14
			far = maxf(far, Raid.at_of(b, i).distance_to(Raid.home_of(sim.state)))
		var good := true
		for y in range(int(b.y), int(b.y) + Raid.SIZE.y):
			for x in range(int(b.x), int(b.x) + Raid.SIZE.x):
				good = good and not w.way_up(x, y) and not w.water(x, y)
		ok(good, "no ramp and no water under it, seed %d" % s)
		var whole := true
		for i in Raid.PARTS.size():
			whole = whole and (Raid.kind(i) in ["wall", "steel"] or float(b.hp[i]) == Raid.HP[Raid.kind(i)])
		var n := Raid.left(b)
		ok(whole and n.gate == 1 and n.gun == 3 and n.spawner == 3 and n.core == 1 and n.wall >= 16 and n.door == 5 and n.lock == 2 and n.vault == 1 and n.crate == 1 and n.steel >= 7, "gate, guns, spawners and core all stand, seed %d: %s" % [s, n])
		ok(not sim.state.nests.values().any(func(o: Dictionary) -> bool: return not o.get("gone", false) and g.has_point(Vector2(o.x, o.y))), "no nest in it, seed %d" % s)
		# shut in: nobody gets to the core past the walls. Through the open gate they do. And the way to the lair and round it stays open
		var cid := sim.add_company("Acme", false, "engineer")
		var from := Vector2i((sim.hq_pos(cid) / Defs.CELL).floor()) + Vector2i(0, 3)
		var core := Raid.cells(b, Raid.CORE)
		var beside := core.position + Vector2i(-1, 0)
		if w.blocked(beside.x, beside.y):
			beside = core.position + Vector2i(core.size.x, 0)
		var door := Vector2i((_before(sim) / Defs.CELL).floor())
		for o in Raid.ROOMS.size():
			var in_ := Raid.room(b, o)
			for cy in range(int(in_.position.y / Defs.CELL), int(in_.end.y / Defs.CELL)):
				for cx in range(int(in_.position.x / Defs.CELL), int(in_.end.x / Defs.CELL)):
					if w.blocked(cx, cy):
						rocky[s] = int(rocky.get(s, 0)) + 1
		var way := _grid(sim)
		var shut := true                   # rock closes some corners: a gap in the plan would let them in
		if not way.is_point_solid(beside):
			shut = way.get_id_path(from, beside).is_empty()
		ok(shut, "the walls are closed, seed %d" % s)
		ok(not way.get_id_path(from, door).is_empty(), "the gate can be walked to, seed %d" % s)
		ok(not way.get_id_path(from, Vector2i((lair / Defs.CELL).floor())).is_empty(), "and the lair, seed %d" % s)
		b.hp[14] = 0.0
		ok(_grid(sim).get_id_path(from, beside).is_empty(), "the gate alone is not enough, seed %d" % s)
		for i in Raid.PARTS.size():         # 5.17: through the doors into every room, and past the vault door to the core
			if Raid.kind(i) == "door":
				b.hp[i] = 0.0
		way = _grid(sim)
		for r in Raid.ROOMS.size():
			var mid_ := Vector2i((Raid.room(b, r).get_center() / Defs.CELL).floor())
			ok(way.get_id_path(from, mid_).is_empty() == (r == Raid.ROOMS.size() - 1), "through the doors to the %s, seed %d" % [Raid.ROOMS[r].name, s])
			ok(Raid.opened(b, r) == (r != Raid.ROOMS.size() - 1), "which is open then, seed %d" % s)
		b.hp[Raid.VAULT] = 0.0
		ok(not _grid(sim).get_id_path(from, beside).is_empty(), "and through the open vault to the core, seed %d" % s)
		for i in Raid.PARTS.size():
			if Raid.kind(i) in ["door", "gate", "vault"]:
				b.hp[i] = Raid.HP[Raid.kind(i)]
		ok(Checks.help_cells(sim.state, w, cid, "mortar").size() > 100, "room for a mortar in range, seed %d" % s)
		ok(Checks.help_cells(sim.state, w, cid, "camp").filter(func(e: Dictionary) -> bool: return not e.get("land", false)).is_empty(), "no camp yet, seed %d" % s)
		Raid.take(sim)
		ok(not Checks.help_cells(sim.state, w, cid, "camp").is_empty(), "room for the camp on its ground, seed %d" % s)
	ok(line.min() >= 30, "far enough")
	ok(far <= SimSiege.CANNON_FAR, "5.14: every part of every depot is in reach of the headquarters cannon (the farthest %.0f m)" % far)
	print("rocks inside rooms, by seed: ", rocky)
	print("depots on %d seeds, metres from the lair to the middle: %s, longest start of a game %d ms" % [SEEDS, line, slow])
	var one := Sim.new(9)
	one.set_mode("together")
	var again := Sim.new(9)
	again.set_mode("together")
	ok(one.state.bases == again.state.bases, "the same seed gives the same depot")


func _grid(sim: Sim) -> AStarGrid2D:
	var way := AStarGrid2D.new()
	way.region = World.open_land()
	way.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	way.update()
	for y in range(way.region.position.y, way.region.end.y):
		for x in range(way.region.position.x, way.region.end.x):
			if sim.world.blocked(x, y) or Raid.solid(sim.state, Vector2i(x, y)) >= 0:
				way.set_point_solid(Vector2i(x, y))
	return way


## Shells open walls, gate, guns and spawners. Never the core.
func _shells() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var b := Raid.base(sim.state)
	var fresh: Array = b.hp.duplicate()
	for i: int in [1, 14, 15, Raid.FRONT]:
		b.hp = fresh.duplicate()          # the blast takes the neighbours along
		var at := Raid.at_of(b, i)
		var n := 0
		while Raid.alive(b, i) and n < 60:
			ok(Raid.shell(sim, at, SimSiege.SHELL_R, SimSiege.SHELL_DMG, a[1]), "a shell on the %s counts as a hit" % Raid.kind(i))
			n += 1
		ok(n == ceili(Raid.HP[Raid.kind(i)] / SimSiege.SHELL_DMG), "the %s falls to %d shells" % [Raid.kind(i), n])
	var seen := sim.drain_events()
	ok(_of(seen, "broken").size() >= 4 and _of(seen, "broken").all(func(e: Dictionary) -> bool: return (e.text != "" or e.of == "door") and e.how == "shell"), "each is told")
	b.hp[1] = 0.0
	b.hp[14] = 0.0
	ok(Raid.solid(sim.state, Raid.cells(b, 1).position) < 0 and Raid.solid(sim.state, Raid.cells(b, 14).position) < 0, "what is broken can be walked through")
	var under := func() -> Array: return range(Raid.PARTS.size()).filter(func(i: int) -> bool: return Raid.roofed(i)).map(func(i: int) -> float: return b.hp[i])
	var was: Array = under.call()
	for i in 200:
		Raid.shell(sim, Raid.at_of(b, Raid.CORE), SimSiege.CANNON_R, SimSiege.CANNON_DMG, a[1])
		for o: int in [17, 18, 19, 20, 30, 34, 36]:
			Raid.shell(sim, Raid.at_of(b, o), SimSiege.CANNON_R, SimSiege.CANNON_DMG, a[1])
	ok(under.call() == was, "nothing under the roof feels a shell")
	ok(b.hp[Raid.CORE] == Raid.HP.core and Raid.stands(sim.state), "200 cannon shells leave the core whole")
	seen = sim.drain_events()
	ok(_of(seen, "shrug").size() == 1 and _of(seen, "shrug")[0].text == "Shells can't hurt the core", "and that is said once")
	ok(not Raid.shell(sim, Raid.middle(sim.state) + Vector2(60, 0), 3.5, 54.0, a[1]), "a shell far off hits nothing")


## The real cannon at headquarters, all the way through the command.
func _cannon() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var b := Raid.base(sim.state)
	sim.state.companies[a[1]].stock["shell"] = 40
	_stand(sim, a[2], sim.hq_pos(a[1]) + Vector2(0, 4))
	var gun := Raid.at_of(b, 15)
	_stand(sim, sim.add_player(a[1], "Bo", "mage"), _before(sim, 34.0))      # 5.14: somebody has to see it
	var why := sim.command(a[2], "cannon", {"at": gun})
	ok(why == "", "the headquarters cannon can fire at the depot: " + why)
	_run(sim, SimSiege.CANNON_FLIGHT + 0.5)
	ok(b.hp[15] <= Raid.HP.gun - SimSiege.CANNON_DMG + 0.01 and b.hp[Raid.CORE] == Raid.HP.core, "and hurts the gun it lands on (%d left)" % int(b.hp[15]))


## Only fighters break the core, and not through a wall.
func _blows() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var b := Raid.base(sim.state)
	var ann: int = a[2]
	_stand(sim, ann, _before(sim, 2.0))
	Raid.hurt(sim, Raid.CORE, 100.0, ann, "melee")
	Raid.hurt(sim, Raid.CORE, 100.0, ann, "gun")
	ok(b.hp[Raid.CORE] == Raid.HP.core, "nothing gets through the walls to the core")
	Raid.hurt(sim, 1, 100.0, ann, "melee")
	ok(is_equal_approx(b.hp[1], Raid.HP.wall - 100.0 * Raid.WALL_BY_HAND), "a blow does less to a wall")
	Raid.hurt(sim, 14, 100.0, ann, "melee")
	ok(is_equal_approx(b.hp[14], Raid.HP.gate - 100.0), "but the gate gives")
	Raid.hurt(sim, Raid.CORE, 100.0, 0, "blast")
	Raid.hurt(sim, 14, NAN, ann, "melee")
	Raid.hurt(sim, 14, -5.0, ann, "melee")
	Raid.hurt(sim, 99, 5.0, ann, "melee")
	ok(is_equal_approx(b.hp[14], Raid.HP.gate - 100.0) and b.hp[Raid.CORE] == Raid.HP.core, "junk does nothing")
	b.hp[Raid.VAULT] = 0.0
	_stand(sim, ann, Raid.at_of(b, Raid.CORE) + Raid.out_way(b) * 3.0)
	sim.hurt_part(Raid.CORE, 100.0, ann, "melee")
	ok(is_equal_approx(b.hp[Raid.CORE], Raid.HP.core - 100.0), "beside it a blow hurts the core")
	# the fighting code finds the parts by itself
	ok(sim.need_foes(), "foes")
	var stones := Raid.stones(sim.state)
	ok(stones.has("b%d" % Raid.CORE) and stones.size() == Raid.left(b).values().reduce(func(x: int, y: int) -> int: return x + y, 0) - Raid.left(b).steel, "every standing part can be struck")


## Garrison, spawners, waves, the core mending, and resting.
func _people() -> void:
	var a := _fresh(3)
	var sim: Sim = a[0]
	var b := Raid.base(sim.state)
	var ann: int = a[2]
	var mine := func() -> int: return sim.state.foes.values().filter(func(f: Dictionary) -> bool: return f.has("base") and f.act != "dead").size()
	_run(sim, 1.0)
	ok(mine.call() == 0 and b.t0 == 0.0, "asleep while nobody is near")
	_stand(sim, ann, _before(sim, 14.0))
	var seen := _run(sim, 1.0)
	ok(_of(seen, "wake").size() == 1 and mine.call() == _yard() and b.t0 > 0.0, "it wakes with its garrison of %d" % mine.call())
	for i in 40:
		_stand(sim, ann, _before(sim, 14.0))
		seen.append_array(_run(sim, 1.0))
	ok(_of(seen, "send").size() >= Raid.SENT_MOST and mine.call() <= _yard() + Raid.SENT_MOST, "the spawners send more, never too many at once (%d sent, %d there)" % [_of(seen, "send").size(), mine.call()])
	ok(_of(seen, "aim").size() > 0 and _of(seen, "shot").size() > 0, "its guns aim first, then fire (%d and %d)" % [_of(seen, "aim").size(), _of(seen, "shot").size()])
	for i: int in [18, 19, 20]:
		b.hp[i] = 0.0
	for fid: int in sim.state.foes.keys():
		if sim.state.foes[fid].has("base"):
			sim.foes.damage(fid, 9999.0, ann, 0.0, "melee")
	for i: int in [15, 16, 17]:
		b.hp[i] = 0.0
	seen = _run(sim, 1.0)
	seen.clear()
	for i in 40:
		_stand(sim, ann, _before(sim, 14.0))
		seen.append_array(_run(sim, 1.0))
	ok(_of(seen, "send").is_empty() and mine.call() == 0 and _of(seen, "aim").is_empty(), "with spawners and guns gone nothing more comes")
	# waves at the core
	b.hp[Raid.VAULT] = 0.0
	_stand(sim, ann, Raid.at_of(b, Raid.CORE) + Raid.out_way(b) * 3.0)
	sim.hurt_part(Raid.CORE, Raid.HP.core * 0.4, ann, "melee")
	seen = _run(sim, 0.2)
	ok(_of(seen, "wave").size() == 1 and mine.call() == Raid.WAVE.size() + 1, "the core calls its last guards")
	# far away for a while: the core mends, what is broken stays broken, the dead stay dead
	_stand(sim, ann, sim.hq_pos(a[1]))
	_run(sim, Raid.RESTS_AFTER + 1.0)
	ok(b.hp[Raid.CORE] == Raid.HP.core and not Raid.alive(b, 18) and mine.call() == 0, "left alone the core mends, the rest stays broken")
	_stand(sim, ann, _before(sim, 14.0))
	_run(sim, 1.0)
	ok(mine.call() == 0, "and the garrison that fell is not there again (%d)" % mine.call())


## 5.17: each room's people are met when it opens, the vault opens with the second lock, and the strongbox pays.
func _rooms() -> void:
	var a := _fresh(3)
	var sim: Sim = a[0]
	var b := Raid.base(sim.state)
	var ann: int = a[2]
	var mine := func() -> int: return sim.state.foes.values().filter(func(f: Dictionary) -> bool: return f.has("base") and f.act != "dead").size()
	var clear := func() -> void:
		for fid: int in sim.state.foes.keys():
			if sim.state.foes[fid].has("base"):
				sim.foes.damage(fid, 9999.0, ann, 0.0, "melee")
		_run(sim, 0.3)
	for i: int in [15, 16, 17, 18, 19, 20]:      # who comes from a spawner is not what this is about
		b.hp[i] = 0.0
	_stand(sim, ann, _before(sim, 14.0))
	_run(sim, 1.0)
	clear.call()
	b.hp[14] = 0.0
	_stand(sim, ann, Raid.at_of(b, Raid.FRONT) + Raid.out_way(b) * 3.0)
	ok(_of(_run(sim, 1.0), "room").is_empty() and mine.call() == 0, "a closed room gives nobody away")
	var doors := [Raid.FRONT, 29, 31, 30, 32]
	var order := [0, 1, 2, 3, 4]
	for k in doors.size():
		_stand(sim, ann, Raid.room(b, 0).get_center())
		Raid._lose(sim, b, doors[k], 9999.0, ann, "melee")
		var seen := _run(sim, 0.3)
		var want: int = Raid.GARRISON.filter(func(g: Array) -> bool: return g[2] == order[k]).size()
		ok(_of(seen, "room").size() == 1 and int(_of(seen, "room")[0].room) == order[k] and mine.call() == want, "the %s opens with its %d people (%d there)" % [Raid.ROOMS[order[k]].name, want, mine.call()])
		clear.call()
	# the vault holds until both locks are gone
	ok(range(6, 12).all(func(x: int) -> bool: return Raid.solid(sim.state, Vector2i((Raid.spot(b, Vector2(x + 0.5, 3.5)) / Defs.CELL).floor())) >= 0), "nobody gets into the shut vault by a leap")
	_stand(sim, ann, Raid.at_of(b, Raid.VAULT) + Raid.out_way(b) * 2.0)
	Raid.hurt(sim, Raid.VAULT, 9999.0, ann, "melee")
	ok(Raid.alive(b, Raid.VAULT) and _of(sim.drain_events(), "shrug").size() == 1, "the vault door can't be broken, and says so")
	Raid.hurt(sim, 34, 100.0, ann, "spell")
	ok(b.hp[34] == Raid.HP.lock, "nor a lock from another room")
	_stand(sim, ann, Raid.at_of(b, 34) + Raid.out_way(b) * 2.0)
	Raid.hurt(sim, 34, 9999.0, ann, "melee")
	ok(not Raid.alive(b, 34) and Raid.alive(b, Raid.VAULT), "one lock is not enough")
	_stand(sim, ann, Raid.at_of(b, 35) + Raid.out_way(b) * 2.0)
	Raid.hurt(sim, 35, 9999.0, ann, "gun")
	ok(not Raid.alive(b, Raid.VAULT), "with the second the vault opens")
	_stand(sim, ann, Raid.at_of(b, Raid.VAULT) + Raid.out_way(b) * 2.0)
	_run(sim, 0.3)
	ok(sim.state.foes.values().filter(func(f: Dictionary) -> bool: return f.has("base") and f.act != "dead" and int(f.get("elite", 0)) == 1).size() == 1, "a tougher one keeps it")
	# the strongbox
	var c: Dictionary = sim.state.companies[a[1]]
	var had: int = c.items.size()
	var cash: float = c.cash
	_stand(sim, ann, Raid.at_of(b, 36) + Raid.out_way(b) * 2.0)
	Raid.hurt(sim, 36, 9999.0, ann, "melee")
	ok(c.items.size() == had + 1 and c.cash >= cash + Raid.BOX_PAY - 1.0 and Gear.can_hold(Gear.klass_of(sim.state.players[ann]), c.items[-1].base), "the strongbox holds money and a weapon for somebody who plays")
	# a hole in the outer wall opens a room as well
	a = _fresh(3)
	sim = a[0]
	b = Raid.base(sim.state)
	b.hp[6] = 0.0
	ok(Raid.opened(b, 2) and not Raid.opened(b, 1) and not Raid.opened(b, 5), "a hole in the hatchery's wall opens the hatchery alone")
	# in the yard nobody is shot at by the hall's gun, and under the roof nobody by the yard's
	_stand(sim, a[2], Raid.room(b, 3).get_center())
	var aims := _of(_run(sim, 6.0), "aim")
	ok(aims.is_empty(), "no gun aims through a roof or a wall: %s" % [aims.map(func(e: Dictionary) -> int: return e.part)])


## 5.17: saves with the depot from before the rooms.
func _old_plan() -> void:
	var a := _fresh(5)
	var sim: Sim = a[0]
	var b := Raid.base(sim.state)
	b.erase("plan")
	b.hp = b.hp.slice(0, 22)
	b.t0 = 3.0
	var one := _old(sim, false)
	b = Raid.base(one.state)
	ok(Raid.stands(one.state) and b.hp.size() == Raid.PARTS.size() and int(b.plan) == Raid.PLAN, "a depot that stood gets the rooms")
	Raid.take(sim)
	b = Raid.base(sim.state)
	var mid := (Vector2(int(b.x), int(b.y)) + Vector2(12, 9) * 0.5) * Defs.CELL
	b.erase("plan")
	var two := _old(sim, false)
	ok(Raid.ours(two.state) and Raid.middle(two.state).distance_to(mid) <= Defs.CELL, "one that was taken stays theirs, where it was")
	ok(Raid.middle(_old(two, false).state) == Raid.middle(two.state), "and does not wander with every load")


## Who waits in the yard, outside the rooms.
func _yard() -> int:
	return Raid.GARRISON.filter(func(g: Array) -> bool: return g[2] < 0).size()


## Alone your own ping fires the mortar.
func _ping_solo() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var b := Raid.base(sim.state)
	var ann: int = a[2]
	var bid := _mortar(sim, a[1], ann)
	ok(bid != 0, "a mortar goes up in range before there is a camp")
	if bid == 0:
		return
	ok(Raid.off(b, Sim.build_pos(sim.state.builds[bid])) >= Raid.MORTAR_SAFE, "not under its walls")
	sim.state.builds[bid].hp = 1.0e7      # the sortie that comes for it is not what this is about
	sim.state.companies[a[1]].stock["shell"] = 3
	_stand(sim, ann, sim.hq_pos(a[1]))
	var seen := _run(sim, 8.0)
	ok(seen.filter(func(e: Dictionary) -> bool: return e.kind == "shell").is_empty(), "it wastes nothing before a ping")
	ok(sim.command(ann, "ping", {"at": Raid.at_of(b, 15)}) == "", "a ping")
	seen = _run(sim, 1.0)
	ok(_of(seen, "mark").size() == 1 and _of(seen, "mark")[0].fires and b.marks.size() == 1 and int(b.marks[0].i) == 15, "marks the gun, and the mortar answers: %s" % [_of(seen, "mark").map(func(e: Dictionary) -> String: return e.text)])
	seen.append_array(_run(sim, 16.0))
	var fired := seen.filter(func(e: Dictionary) -> bool: return e.kind == "shell")
	ok(fired.size() == 3 and int(sim.state.companies[a[1]].stock.shell) == 0 and b.hp[15] < Raid.HP.gun, "it fires storage's 3 shells at it (%d, gun at %d)" % [fired.size(), int(b.hp[15])])
	sim.command(ann, "ping", {"at": Raid.at_of(b, 16)})
	seen = _run(sim, 0.2)
	ok(_of(seen, "mark").size() == 1 and _of(seen, "mark")[0].text == "Marked, but the mortar has no shells", "without shells it says so")
	sim.state.companies[a[1]].stock["shell"] = 40
	_run(sim, 1.0)
	sim.command(ann, "ping", {"at": Raid.at_of(b, Raid.CORE)})
	seen = _run(sim, 8.0)
	ok(_of(seen, "mark").any(func(e: Dictionary) -> bool: return e.text.begins_with("Shells can't hurt the core")) and b.hp[Raid.CORE] == Raid.HP.core, "a ping on the core says what to do instead")
	b.hp[25] = 1.0
	_run(sim, 1.0)
	sim.command(ann, "ping", {"at": Raid.at_of(b, 25)})
	seen = _run(sim, 24.0)
	ok(not Raid.alive(b, 25) and seen.filter(func(e: Dictionary) -> bool: return e.kind == "shell").size() <= 2, "no more shells go after what is broken")
	ok(not b.marks.any(func(m: Dictionary) -> bool: return int(m.i) == 25), "and its mark goes")
	_run(sim, 1.0)
	sim.command(ann, "ping", {"at": sim.hq_pos(a[1]) + Vector2(5, 5)})
	ok(_of(_run(sim, 0.2), "").is_empty(), "a ping elsewhere has nothing to do with it")


## With somebody at the guns the ping is a mark for them, and they aim.
func _ping_crew() -> void:
	var a := _fresh(7, true)
	var sim: Sim = a[0]
	var b := Raid.base(sim.state)
	var ann: int = a[2]
	var bo: int = a[3]
	var bid := _mortar(sim, a[1], ann)
	sim.state.companies[a[1]].stock["shell"] = 20
	_stand(sim, ann, Sim.build_pos(sim.state.builds[bid]) + Vector2(3, 0))
	_stand(sim, bo, _before(sim, 40.0))
	ok(sim.command(bo, "ping", {"at": Raid.at_of(b, 16)}) == "", "Bo pings a gun")
	var seen := _run(sim, 6.0)
	ok(b.marks.size() == 1 and int(b.marks[0].pid) == bo and _of(seen, "mark")[0].text == "Marked for Ann" and seen.filter(func(e: Dictionary) -> bool: return e.kind == "shell").is_empty(), "it is marked for Ann, who runs the mortar, and nothing fires by itself")
	ok(_of(seen, "", "ping").size() == 1 and _of(seen, "", "ping")[0].label == "Gun", "the ping names it")
	ok(sim.command(bo, "mortar", {"at": Raid.at_of(b, 16)}) == "Stand by the mortar to aim it", "Bo is not at the mortar")
	ok(sim.command(ann, "mortar", {"at": Raid.at_of(b, Raid.CORE)}).begins_with("Shells can't hurt the core"), "not at the core")
	ok(sim.command(ann, "mortar", {"at": Vector2(5, 5)}) == "Pick a target at the ore depot" and sim.command(ann, "mortar", {}) != "" and sim.command(ann, "mortar", {"at": "x"}) != "", "only at the depot")
	ok(sim.command(ann, "mortar", {"at": Raid.at_of(b, 16)}) == "", "Ann aims it")
	seen = _run(sim, 6.0)
	ok(seen.any(func(e: Dictionary) -> bool: return e.kind == "shell") and b.hp[16] < Raid.HP.gun, "and it fires there")
	# at the cannon counts too
	_stand(sim, ann, sim.hq_pos(a[1]) + Vector2(0, 4))
	ok(Raid.gunner(sim, bo) == ann and Raid.gunner(sim, ann) == 0, "whoever stands at the headquarters cannon runs a gun too")


func _camp() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var b := Raid.base(sim.state)
	var lair := World.lair("hills")
	sim.state.companies[cid].free = {"factory": 1}
	var far := Vector2i((lair / Defs.CELL).floor()) + Vector2i(0, 0)
	var said := {}
	for y in range(far.y - 28, far.y + 28):
		for x in range(far.x - 28, far.x + 28):
			var no := sim.spot_ok(cid, "camp", x, y)
			said[no] = int(said.get(no, 0)) + 1
	ok(not said.has("") and said.has("Take the ore depot first. It guards the way to the lair"), "no camp anywhere before the depot is taken: %s" % [said.keys()])
	Raid.take(sim)
	var open := Checks.help_cells(sim.state, sim.world, cid, "camp")
	var near := true
	for e: Dictionary in open:
		near = near and (Vector2(e.x + 1, e.y + 1) * Defs.CELL).distance_to(lair) <= Checks.CAMP_FAR + 0.01
	ok(open.size() > 20 and near, "afterwards round the lair (%d spots)" % open.size())
	var plot := Vector2i(int(b.x) / Defs.CLAIM, int(b.y) / Defs.CLAIM)
	ok(sim.command(a[2], "claim", {"cx": plot.x, "cy": plot.y}) != "", "nobody buys that ground from under the camp")
	ok(sim.command(a[2], "build", {"kind": "camp", "x": open[0].x, "y": open[0].y}) == "", "the camp stands")
	ok(SimSiege.step_id(sim.state, cid) == "factory", "steps go on")


## Taken by a fighter: pay, the mortar moves in, and it stays yours through a save and the Warden's win.
func _capture() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var b := Raid.base(sim.state)
	var ann: int = a[2]
	var bid := _mortar(sim, cid, ann)
	ok(bid != 0, "a mortar")
	_stand(sim, ann, _before(sim, 20.0))
	_run(sim, 5.0)
	b.hp[14] = 0.0
	var cash: float = sim.state.companies[cid].cash
	# a save in the middle of a raid: what is broken stays broken
	var half := Sim.new(1)
	ok(half.from_save(JSON.parse_string(JSON.stringify(sim.to_save()))), "saved in the middle of a raid")
	ok(not Raid.alive(Raid.base(half.state), 14) and Raid.base(half.state).hp == b.hp and Raid.stands(half.state) and not half.state.foes.values().any(func(f: Dictionary) -> bool: return f.has("base")), "and loaded: the same hole in it, its people back inside")
	_stand(half, ann, _before(half, 20.0))
	_run(half, 1.0)
	ok(half.state.foes.values().filter(func(f: Dictionary) -> bool: return f.has("base")).size() >= _yard(), "who come out again")
	b.hp[Raid.VAULT] = 0.0
	_stand(sim, ann, Raid.at_of(b, Raid.CORE) + Raid.out_way(b) * 3.0)
	for i in 100:
		sim.hurt_part(Raid.CORE, 100.0, ann, "melee")
	var seen := sim.drain_events()
	var won := _of(seen, "won")
	ok(Raid.ours(sim.state) and won.size() == 1 and int(won[0].pid) == ann and won[0].took > 0.0 and float(won[0].by.get(ann, 0.0)) >= Raid.HP.core - 0.01, "the core falls to a fighter and the depot is theirs")
	ok(sim.state.companies[cid].cash >= cash + Raid.PAY and int(sim.state.companies[cid].stock.get("shell", 0)) >= Raid.GOODS.shell, "with its pay and goods")
	_run(sim, 1.0)
	ok(not sim.state.foes.values().any(func(f: Dictionary) -> bool: return f.has("base") and f.act != "dead"), "its people fall with it")
	var gun := Raid.mortar_of(sim.state, cid)
	ok(gun != 0 and Sim.build_pos(sim.state.builds[gun]).distance_to(Raid.middle(sim.state)) <= Raid.GROUND, "the mortar has moved in")
	ok(b.hp.is_empty() and Raid.solid(sim.state, Vector2i(b.x, b.y) + Vector2i(0, 8)) < 0, "the walls are gone")
	var again := Sim.new(1)
	ok(again.from_save(JSON.parse_string(JSON.stringify(sim.to_save()))) and Raid.ours(again.state) and Raid.middle(again.state) == Raid.middle(sim.state), "kept across a save")
	var open := Checks.help_cells(again.state, again.world, cid, "camp")
	ok(not open.is_empty(), "with room for the camp")
	var moved_in := Sim.new(1)
	moved_in.from_save(JSON.parse_string(JSON.stringify(sim.to_save())))
	var e: Dictionary = open[open.size() / 2]
	var builds: int = moved_in.state.builds.size()
	ok(moved_in.command(ann, "build", {"kind": "camp", "x": e.x, "y": e.y}) == "" and moved_in.state.builds.size() == builds + 1, "the camp goes up")
	gun = Raid.mortar_of(moved_in.state, cid)
	ok(gun != 0 and Sim.build_pos(moved_in.state.builds[gun]).distance_to(Checks.camp_at(moved_in.state, cid)) <= Checks.CAMP_GROUND, "5.14: and the mortar comes along to it")
	again.state.regions.hills.fails = 2
	var third := Sim.new(1)
	ok(third.from_save(JSON.parse_string(JSON.stringify(again.to_save()))) and Raid.ours(third.state) and not Raid.needed(third.state), "and after lost sieges")
	# an old land under a taken depot: it finds a new place and stays theirs
	var moved: Dictionary = JSON.parse_string(JSON.stringify(sim.to_save()))
	var st: Dictionary = JSON.to_native(moved.state)
	st.land = 1
	moved.state = JSON.from_native(st)
	var fourth := Sim.new(1)
	ok(fourth.from_save(moved) and Raid.ours(fourth.state), "still theirs when the hills are made anew")


## Saves from before 5.12 have no depot.
func _old_saves() -> void:
	# nothing in the hills yet: the depot comes, and the camp waits for it
	var a := _fresh(11)
	var one := _old(a[0])
	ok(Raid.stands(one.state) and Raid.needed(one.state), "an old save without a camp gets the depot to raid")
	# a camp stands: it stays, and the next one needs no depot either
	a = _fresh(11)
	var sim: Sim = a[0]
	var cid: int = a[1]
	sim.state.bases = {}                  # the old rules
	var spot := {}
	for e: Dictionary in Checks.help_cells(sim.state, sim.world, cid, "camp"):
		if spot.is_empty() or e.good > spot.good:
			spot = e
	ok(sim.command(a[2], "build", {"kind": "camp", "x": spot.x, "y": spot.y}) == "", "a camp by the old rules")
	var bid := sim.build_at(spot.x, spot.y)
	var two := _old(sim)
	ok(two.state.builds.has(bid) and two.state.builds[bid].kind == "camp" and int(two.state.builds[bid].x) == int(spot.x), "an old save with a camp keeps it where it is")
	ok(not Raid.needed(two.state) and SimSiege.step_id(two.state, cid) == "factory", "and is not sent to the depot")
	var b := Raid.base(two.state)
	ok(b.is_empty() or not Rect2i(Vector2i(b.x, b.y), Raid.SIZE).grow(1).intersects(Rect2i(int(spot.x), int(spot.y), 2, 2)), "nor does the depot stand on it")
	ok(two.command(a[2], "demolish", {"bid": bid}) == "" and not Checks.help_cells(two.state, two.world, cid, "camp").is_empty(), "a new camp goes up by the old rules too")
	two = _old(two, false)
	ok(not Raid.needed(two.state), "also after the next save")
	# a siege was lost once
	a = _fresh(11)
	a[0].state.regions.hills.fails = 1
	ok(not Raid.needed(_old(a[0]).state), "a save with a lost siege may camp at once")
	# past the hills
	a = _fresh(11)
	a[0].state.regions.hills.held = "ours"
	var past := _old(a[0])
	ok(Raid.base(past.state).is_empty() and SimSiege.step_id(past.state, a[1]) == "won", "a save past the hills is as it was")


## Saved and loaded, without the depot's key first when strip is set.
func _old(sim: Sim, strip := true) -> Sim:
	if strip:
		sim.state.erase("bases")
		sim.hid.erase("raid")
	var text := JSON.stringify(sim.to_save())
	var out := Sim.new(1)
	ok(out.from_save(JSON.parse_string(text)), "an old save opens")
	_run(out, 1.0)
	return out


func _versus() -> void:
	var sim := Sim.new(7)
	var cid := sim.add_company("Acme", false, "engineer")
	_run(sim, 1.0)
	ok(not sim.state.has("bases") and Raid.base(sim.state).is_empty() and Raid.stones(sim.state).is_empty() and Raid.middle(sim.state) == Vector2.INF, "versus has no depot")
	ok(sim.command(cid, "mortar", {"at": Vector2(5, 5)}) != "", "and no mortar to aim")


func _session(name_: String) -> Session:
	var top := Node.new()
	top.name = name_
	root.add_child(top)
	set_multiplayer(MultiplayerAPI.create_default_interface(), top.get_path())
	var s := Session.new()
	s.name = "Session"
	top.add_child(s)
	return s


## What a guest sees and does, over a real connection.
func _guest() -> void:
	Session.folder = "user://raid-test"
	DirAccess.make_dir_recursive_absolute("user://raid-test")
	var host := _session("A")
	ok(host.play({"name": "Ann", "seed": 7}, true) == "", "hosting")
	var guest := _session("B")
	guest.join("127.0.0.1", {"name": "Bo", "ceo": "mage"})
	await create_timer(2.0).timeout
	var b := Raid.base(host.state)
	ok(guest.my_pid == 2 and Raid.base(guest.state) == b, "the guest has the depot as the host has it")
	var small := var_to_bytes(host.state.bases).size()
	ok(small < 1000, "in %d bytes" % small)
	var heard := []
	guest.events.connect(func(list: Array) -> void: heard.append_array(list.filter(func(e: Dictionary) -> bool: return e.kind == "base")))
	var f := Fighter.new(2, Sim.look(guest.state, 2))
	f.pos = Raid.spot(b, Raid.GATE) + Raid.out_way(b) * 3.0
	guest.fighter(f.to_net(), [])
	guest.command("ping", {"at": Raid.at_of(b, 15)})
	await create_timer(1.0).timeout
	ok(Raid.base(guest.state).marks.size() == 1 and int(Raid.base(guest.state).marks[0].pid) == 2 and heard.any(func(e: Dictionary) -> bool: return e.what == "mark"), "the guest's ping is a mark on both")
	ok(guest.state.foes.values().any(func(o: Dictionary) -> bool: return o.has("base") or o.kind == "enforcer"), "the guest sees its people")
	# a blow of the guest on the gate, reported to the host as the game does
	var was: float = b.hp[14]
	var gate := Raid.rect(b, 14)
	f.pos = gate.get_center() + Raid.out_way(b) * 1.6
	f.dir = (-Raid.out_way(b)).angle()
	f.act = "swing1"
	for i in 12:
		f.act_t = i * 0.05
		guest.fighter(f.to_net(), [])
		await create_timer(0.05).timeout
	f.act = "idle"
	guest.fighter(f.to_net(), [])
	await create_timer(0.8).timeout
	ok(b.hp[14] < was and is_equal_approx(Raid.base(guest.state).hp[14], b.hp[14]), "a guest's blow on the gate counts on the host, and the guest sees it (%.0f of %.0f)" % [b.hp[14], was])
	Raid.shell(host.sim, Raid.at_of(b, 1), 3.5, 9999.0, 1)
	await create_timer(0.8).timeout
	ok(Raid.solid(guest.state, Raid.cells(b, 1).position) < 0 and Raid.left(Raid.base(guest.state)) == Raid.left(b), "a wall that falls falls for the guest")
	Raid.take(host.sim)
	await create_timer(0.8).timeout
	ok(Raid.ours(guest.state) and Raid.line(guest.state) == "The ore depot is yours", "and the guest sees it taken")
	guest.stop()
	host.stop()
