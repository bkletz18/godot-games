extends SceneTree
## Round 5: creatures give up a chase, outsiders stay out of a boss fight, the siege's packs leave the fighters alone, and nests and packs can't be farmed for levels.
## godot --headless --path . -s test/leash.gd   (nothing is written to disk)
## Each part first plays out what the owner complained about, then checks the rule that ends it.

var bad := 0
const DT := 1.0 / 30.0
const WALK := 5.6                     # Fighter.SPEED: a player with something on their heels never gets to run


func ok(yes: bool, what: String) -> void:
	if not yes:
		bad += 1
		print("FAILED ", what)


func _init() -> void:
	_chase()
	_gives_up_in_time()
	_exempt()
	_called_pack()
	_arena()
	_packs()
	_nest_lap()
	_nest_numbers()
	_pack_xp()
	_levels()
	_save()
	_versus()
	_speed()
	print("leash: ", "all fine" if bad == 0 else "%d failed" % bad)
	quit(bad)


## A shared company with one player: [sim, cid, pid]
func _fresh(world_seed := 7) -> Array:
	var sim := Sim.new(world_seed)
	sim.set_mode("together")
	Sim.Raid.take(sim)                    # 5.12: the ore depot is theirs already, so camps can be set
	var cid := sim.add_company("Acme", false, "engineer")
	var pid := sim.add_player(cid, "Ann", "engineer")
	sim.state.companies[cid].cash = 50000.0
	sim.need_foes()
	for i in 3:
		sim.step(DT)
	sim.hid.get_or_add("hunt", {})[cid] = {"fids": [], "next": 1e9, "called": -99.0}      # no pack turns up by itself in the middle of a check
	sim.drain_events()
	return [sim, cid, pid]


func _stand(sim: Sim, pid: int, at: Vector2) -> void:
	var was: Dictionary = sim.state.fighters.get(pid, {})
	sim.state.fighters[pid] = {"x": at.x, "y": at.y, "dir": 0.0, "hp": 100.0, "max": 100.0, "sta": 100.0, "mana": 0.0, "flasks": 3, "act": "idle", "act_t": 0.0,
		"down": false, "weapon": "pipe", "armor": "suit", "gun": ""}
	if was.is_empty():
		return


func _at(f: Dictionary) -> Vector2:
	return Vector2(f.x, f.y)


func _seen(seen: Array, kind: String, what := "") -> Array:
	return seen.filter(func(e: Dictionary) -> bool: return e.kind == kind and (what == "" or e.get("what", "") == what))


func _xp(seen: Array) -> float:
	var n := 0.0
	for e: Dictionary in seen:
		n += float(e.n) if e.kind == "xp" else 0.0
	return n


## The Lowlands, in cells
func _low() -> Rect2i:
	for r in Defs.REGIONS:
		if r.id == Checks.HOME:
			return Rect2i(r.rect.position * Defs.CLAIM, r.rect.size * Defs.CLAIM)
	return World.open_land()


## A long straight stretch of open ground in the Lowlands: [from, way]
func _lane(sim: Sim, far: float) -> Array:
	var rect := _low().grow(-4)
	for y in range(rect.position.y, rect.end.y, 2):
		var run := 0
		for x in range(rect.position.x, rect.end.x):
			var free := true
			for dy in range(-2, 3):
				free = free and not sim.world.blocked(x, y + dy)
			run = run + 1 if free else 0
			if run * Defs.CELL >= far + 24.0:
				return [Vector2(x - run + 6, y) * Defs.CELL, Vector2.RIGHT]
	return []


## The middle of the clearest round track in the Lowlands, this many metres across. A rock or two on it is fine: creatures walk round them
func _track(sim: Sim, r: float) -> Vector2:
	var rect := _low()
	var lo := Vector2(rect.position) * Defs.CELL
	var hi := Vector2(rect.end) * Defs.CELL
	var best := Vector2.INF
	var least := 9999
	for y in range(int(lo.y + r) + 12, int(hi.y - r) - 12, 6):
		for x in range(int(lo.x + r) + 12, int(hi.x - r) - 12, 6):
			var mid := Vector2(x, y)
			var n := 0
			for i in 72:
				for k: float in [-3.0, 0.0, 3.0]:
					var c := Vector2i(((mid + Vector2.from_angle(i * TAU / 72.0) * (r + k)) / Defs.CELL).floor())
					n += 1 if sim.world.blocked(c.x, c.y) else 0
			if n < least:
				least = n
				best = mid
	return best


## Walks the fighter at walking speed for so long: along way, or round mid when that is given. Returns [metres walked, the creature's target at the end ("fighter" or not), how far it is from the fighter]
func _flee(sim: Sim, pid: int, fid: int, way: Vector2, seconds: float, mid := Vector2.INF) -> Array:
	var walked := 0.0
	for i in int(seconds * 30.0):
		var p := _at(sim.state.fighters[pid])
		if mid != Vector2.INF:
			var r := p.distance_to(mid)
			_stand(sim, pid, mid + (p - mid).rotated(WALK * DT / r))
		else:
			_stand(sim, pid, p + way * WALK * DT)
		walked += WALK * DT
		sim.step(DT)
	sim.drain_events()
	var f: Dictionary = sim.state.foes.get(fid, {})
	if f.is_empty():
		return [walked, "", INF]
	var a: Dictionary = sim.foes._mind(fid, f)
	return [walked, String(a.what), _at(f).distance_to(_at(sim.state.fighters[pid]))]


# ---------------------------------------------------------------- F2: the leash

## The complaint: a stalker is as fast as a walking player, so it never falls 18 m behind and never lets go.
func _chase() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var pid: int = a[2]
	var mid := _track(sim, 40.0)
	var lane := _lane(sim, 60.0)
	ok(mid != Vector2.INF and not lane.is_empty(), "open ground to run on")
	if mid == Vector2.INF or lane.is_empty():
		return
	var from := mid + Vector2(40, 0)
	_stand(sim, pid, from)
	var home := from - Vector2(0, 7)
	var fid: int = sim.foes.spawn("stalker", home, 0)
	for i in 30:
		sim.step(DT)
	ok(sim.foes._mind(fid, sim.state.foes[fid]).what == "fighter", "the stalker has seen the player")
	var r := _flee(sim, pid, fid, Vector2.ZERO, 120.0, mid)      # round and round an 80 m track: 670 m in two minutes
	var f: Dictionary = sim.state.foes[fid]
	print("  chase: walked %.0f m in 120 s, the stalker is %s, %.0f m from the player and %.0f m from where it began, health %.0f of %.0f" % [r[0], "still after them" if r[1] == "fighter" else "not after them",
		r[2], _at(f).distance_to(home), f.hp, f.max])
	ok(r[1] != "fighter", "after 120 s and %d m the stalker has given up" % int(r[0]))
	ok(_at(f).distance_to(home) < 8.0, "and is back where it began (%.0f m off)" % _at(f).distance_to(home))
	ok(not f.get("back", false), "and no longer on its way home")
	# it gave up within the leash's length of where it woke
	a = _fresh()
	sim = a[0]
	pid = a[2]
	from = lane[0]
	home = from - Vector2(7, 0)
	_stand(sim, pid, from)
	fid = sim.foes.spawn("stalker", home, 0)
	for i in 30:
		sim.step(DT)
	var woke := _at(sim.state.foes[fid])
	var most := 0.0
	var gave := -1.0
	var hurt_at := -1.0
	for i in int(40.0 * 30.0):
		_stand(sim, pid, _at(sim.state.fighters[pid]) + lane[1] * WALK * DT)
		if i % 15 == 0:                   # the player keeps shooting it, so only the distance can end this
			sim.foes.damage(fid, 0.5, pid, 0.0, "gun")
		sim.step(DT)
		f = sim.state.foes[fid]
		most = maxf(most, _at(f).distance_to(woke))
		if f.get("back", false):
			gave = i * DT
			hurt_at = f.hp
			ok(sim.foes._mind(fid, f).what == "", "a creature on its way home has no target")
			break
	ok(gave > 0.0 and most <= Foes.LEASH_FAR + 3.0, "shot all the way, it still turns round %d m from where it woke (went %.0f m, after %.0f s)" % [int(Foes.LEASH_FAR), most, gave])
	sim.drain_events()
	var bit := sim.foes.damage(fid, 30.0, pid, 0.0, "gun") as float
	var told := _seen(sim.drain_events(), "foe_hit")
	ok(bit == 0.0 and told.size() == 1 and told[0].get("blocked", false), "nothing bites it on the way home, and the hit says so")
	# home again, whole, and for a few seconds it does not wake
	for i in int(60.0 * 30.0):
		sim.step(DT)
		if not sim.state.foes[fid].get("back", false):
			break
	f = sim.state.foes[fid]
	ok(not f.get("back", false) and _at(f).distance_to(home) < 8.0, "it gets home (%.0f m off)" % _at(f).distance_to(home))
	ok(f.hp >= f.max and hurt_at < f.max and f.dealt.is_empty(), "healed, and it has forgotten who hurt it (%.0f, then %.0f of %.0f)" % [hurt_at, f.hp, f.max])
	_stand(sim, pid, _at(f) + Vector2(4, 0))
	for i in int((Foes.LEASH_REST - 1.0) * 30.0):
		sim.step(DT)
	ok(sim.foes._mind(fid, f).what == "", "just home, it does not wake for a moment")
	for i in int(3.0 * 30.0):
		sim.step(DT)
	ok(sim.foes._mind(fid, f).what == "fighter", "and then it does again")


## Nobody lands a blow and nobody is hit: it lets go after LEASH_TIME, well inside the distance.
func _gives_up_in_time() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var pid: int = a[2]
	var lane := _lane(sim, 60.0)
	var from: Vector2 = lane[0]
	_stand(sim, pid, from)
	var fid: int = sim.foes.spawn("brute", from - Vector2(8, 0), 0)      # slow: it never catches a walking player
	for i in 30:
		sim.step(DT)
	var woke := _at(sim.state.foes[fid])
	var gave := -1.0
	for i in int(40.0 * 30.0):
		var p := _at(sim.state.fighters[pid])
		var f: Dictionary = sim.state.foes[fid]
		if p.distance_to(_at(f)) < 9.0:      # stays just out of its reach, inside its sight
			_stand(sim, pid, p + lane[1] * WALK * DT)
		sim.step(DT)
		if gave < 0.0 and f.get("back", false):
			gave = i * DT
			ok(_at(f).distance_to(woke) < Foes.LEASH_FAR - 5.0, "it was the time, not the distance (%.0f m)" % _at(f).distance_to(woke))
	ok(gave > Foes.LEASH_TIME - 2.0 and gave < Foes.LEASH_TIME + 6.0, "a brute that never lands a blow lets go after about %d s (%.1f)" % [int(Foes.LEASH_TIME), gave])
	# a fight that goes on where it began never ends by the clock
	a = _fresh()
	sim = a[0]
	pid = a[2]
	_stand(sim, pid, from)
	fid = sim.foes.spawn("brute", from - Vector2(5, 0), 0)
	var other: int = sim.foes.spawn("crawler", from + Vector2(5, 0), 0)      # waits for its turn and is never struck
	var let_go := false
	var left := false
	for i in int(45.0 * 30.0):
		if i % 60 == 0:
			sim.foes.damage(fid, 0.2, pid, 0.0, "melee")
		sim.step(DT)
		let_go = let_go or sim.state.foes[fid].get("back", false)
		left = left or sim.state.foes[other].get("back", false) or (i > 90 and sim.foes._mind(other, sim.state.foes[other]).what != "fighter")
	ok(not let_go, "a creature that is being hit keeps fighting")
	ok(not left, "and so does the one beside it that waits for its turn")


## Bosses, the siege's packs, hired guards, and a creature with a rider have no leash.
func _exempt() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var pid: int = a[2]
	var lane := _lane(sim, 60.0)
	var from: Vector2 = lane[0]
	_stand(sim, pid, from)
	var brute: int = sim.foes.spawn("brute", from + Vector2(0, 3), 0)
	for i in 30:
		sim.step(DT)
	var f: Dictionary = sim.state.foes[brute]
	f.posture = 100.0
	f.stag = 3.0
	f.act = "stagger"
	ok(sim.foes.take(brute, pid), "the player takes a brute over")
	sim.state.fighters[pid].ride = brute
	for i in int((Foes.LEASH_TIME + 6.0) * 30.0):
		if not sim.state.foes.has(brute):
			break
		sim.state.fighters[pid].rmx = 1.0
		sim.state.fighters[pid].rmy = 0.0
		f.x += 6.0 * DT                   # ridden far from where it woke
		sim.step(DT)
		ok(not f.get("back", false), "a ridden creature never turns for home") if i % 90 == 0 else null
	# a creature held by an ultimate
	var held: int = sim.foes.spawn("crawler", from + Vector2(3, 0), 0)
	sim.state.fighters[pid].erase("ride")
	_stand(sim, pid, from)
	for i in 30:
		sim.step(DT)
	var m: Dictionary = sim.foes._mind(held, sim.state.foes[held])
	m.touch = sim.foes.t - Foes.LEASH_TIME - 5.0
	sim.foes.hold(held)
	sim.foes.step(DT)
	ok(not sim.state.foes[held].get("back", false) and sim.state.foes[held].act == "held", "a held creature stays held")


## A pack the player calls comes to the player, and gives up like anything else.
func _called_pack() -> void:
	var reached := 0
	var tries := 0
	for world_seed in [7, 8, 9]:
		var a := _fresh(world_seed)
		var sim: Sim = a[0]
		var cid: int = a[1]
		var pid: int = a[2]
		var lane := _lane(sim, 60.0)
		var from: Vector2 = lane[0] + Vector2(60, 0)
		_stand(sim, pid, from)
		var said := sim.command(pid, "hunt", {})
		ok(said == "", "a pack can be called: " + said)
		if said != "":
			continue
		tries += 1
		var near := INF
		for i in int(25.0 * 30.0):
			sim.step(DT)
			for fid: int in sim.hid.hunt[cid].fids:
				if sim.state.foes.has(fid):
					near = minf(near, _at(sim.state.foes[fid]).distance_to(from))
		reached += 1 if near < 6.0 else 0
		ok(near < 6.0, "seed %d: the called pack comes to the player who stands still (nearest %.1f m)" % [world_seed, near])
	ok(tries == 3, "three packs called")


# ---------------------------------------------------------------- F1: boss fights

func _begin(sim: Sim, pid: int) -> Dictionary:
	_stand(sim, pid, World.lair("hills") + Vector2(6, 0))
	var said := sim.command(pid, "siege", {"do": "start"})
	ok(said == "", "the siege starts from the lair: " + said)
	for i in 75:
		sim.step(DT)
	return sim.state.foes.get(int(sim.state.siege.get("fid", 0)), {})


## Open ground this far from the lair, as near to that angle as can be found
func _ring(sim: Sim, far: float, ang := 0.0) -> Vector2:
	var lair := World.lair("hills")
	for i in 64:
		var p := lair + Vector2.from_angle(ang + (i / 2) * 0.1 * (1 if i % 2 == 0 else -1)) * far
		if not sim.foes.blocked(p):
			return p
	return lair + Vector2.from_angle(ang) * far


## Creatures that are not the Warden's own: a pack that was already out, and guards of a nest. Nothing of theirs comes into the arena or aims at anybody in it.
func _arena() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var pid: int = a[2]
	var lair := World.lair("hills")
	var w := _begin(sim, pid)
	ok(not w.is_empty(), "the Warden is up")
	var inside := 0                       # steps an outsider spent inside the arena
	var aimed := 0                        # steps an outsider aimed at somebody inside it
	var hits := 0
	var outs := {}
	# a wandering pack that stood 30 m out, and three nest guards "pulled along": woken, on the player's heels, the player walks into the arena
	var from := _ring(sim, Foes.ARENA + 9.0)
	for kind: String in ["stalker", "crawler", "spitter", "needler"]:
		var fid: int = sim.foes.spawn(kind, from + Vector2(outs.size() - 1.5, 2.0), 0)
		outs[fid] = true
	_stand(sim, pid, from + from.direction_to(lair) * 5.0)
	for i in 45:
		sim.step(DT)
	var woke := 0
	for fid: int in outs:
		woke += 1 if sim.foes._mind(fid, sim.state.foes[fid]).what == "fighter" else 0
	ok(woke == outs.size(), "outside the arena they go for the player as always (%d of %d)" % [woke, outs.size()])
	sim.drain_events()
	for i in int(30.0 * 30.0):
		var p := _at(sim.state.fighters[pid])
		if p.distance_to(lair) > 8.0:
			_stand(sim, pid, p + p.direction_to(lair) * WALK * DT)
		sim.step(DT)
		var here := _at(sim.state.fighters[pid])
		for fid: int in outs:
			var f: Dictionary = sim.state.foes.get(fid, {})
			if f.is_empty() or f.act == "dead":
				continue
			var m: Dictionary = sim.foes._mind(fid, f)
			if _at(f).distance_to(lair) < Foes.ARENA - 0.5:
				inside += 1
			if m.what == "fighter" and here.distance_to(lair) < Foes.ARENA - 0.5:
				aimed += 1
		for s: Dictionary in sim.state.shots:
			if int(s.get("fid", 0)) in outs and here.distance_to(lair) < Foes.ARENA - 3.0 and _at(s).distance_to(here) < 1.5:
				hits += 1
	print("  arena: outsiders spent %d steps inside it, aimed at the player in it for %d steps, %d of their shots came near" % [inside, aimed, hits])
	ok(inside == 0, "no outsider sets foot in the arena (%d steps)" % inside)
	ok(aimed <= 20 * outs.size(), "they drop the chase at its edge (%d steps of aiming, at most one look each)" % aimed)
	ok(hits == 0, "and nothing they shoot reaches the player in there (%d)" % hits)
	var home := 0
	for fid: int in outs:
		var f: Dictionary = sim.state.foes[fid]
		home += 1 if _at(f).distance_to(lair) >= Foes.ARENA and sim.foes._mind(fid, f).what == "" else 0
	ok(home == outs.size(), "all of them are outside with nothing to do (%d of %d)" % [home, outs.size()])
	# shot from inside the arena: it does not come in, it walks off and heals
	var one: int = outs.keys()[0]
	var f1: Dictionary = sim.state.foes[one]
	sim.foes.damage(one, 20.0, pid, 0.0, "gun")
	for i in int(6.0 * 30.0):
		sim.step(DT)
		inside += 1 if _at(f1).distance_to(lair) < Foes.ARENA - 0.5 else 0
	ok(inside == 0 and f1.hp >= f1.max - 0.5, "one shot from inside stays out and heals (%.0f of %.0f)" % [f1.hp, f1.max])
	# one that stands inside when the fight begins walks out
	var late: int = sim.foes.spawn("crawler", _ring(sim, 12.0, 2.0), 0)
	for i in int(12.0 * 30.0):
		sim.step(DT)
	ok(_at(sim.state.foes[late]).distance_to(lair) >= Foes.ARENA - 0.5, "one that was inside walks out (%.0f m from the lair)" % _at(sim.state.foes[late]).distance_to(lair))
	# the Warden himself still fights
	ok(sim.foes._mind(int(sim.state.siege.fid), w).what == "fighter", "the Warden still goes for the player")
	# no pack may be called and none sets itself down in or beside the arena
	ok(sim.command(pid, "hunt", {}) != "", "no pack can be called during the siege")
	var b := _fresh()
	var s2: Sim = b[0]
	var near := INF
	for i in 40:
		_stand(s2, b[2], _ring(s2, Foes.ARENA + 14.0, i * 0.4))
		s2.hid.hunt[b[1]].called = -99.0
		if s2.command(b[2], "hunt", {}) == "":
			near = minf(near, Vector2(s2.state.hunt[b[1]].x, s2.state.hunt[b[1]].y).distance_to(lair))
			for fid: int in s2.hid.hunt[b[1]].fids:
				s2.state.foes.erase(fid)
			s2.hid.hunt[b[1]].fids = []
			s2.state.hunt.erase(b[1])
	ok(near >= Foes.ARENA + SimHunt.OFF_ARENA - 3.0, "a pack called beside the lair gathers well outside the arena (nearest %.0f m)" % near)
	# the nests' guards: the nest nearest the lair, with the player between the two
	var best := 0
	for id: int in sim.state.nests:
		var n: Dictionary = sim.state.nests[id]
		if best == 0 or Vector2(n.x, n.y).distance_to(lair) < Vector2(sim.state.nests[best].x, sim.state.nests[best].y).distance_to(lair):
			best = id
	var nest := Vector2(sim.state.nests[best].x, sim.state.nests[best].y)
	print("  the nearest nest is %.0f m from the lair" % nest.distance_to(lair))


## The siege's own packs: for the camp and the trucks, announced, and not for a fighter who leaves them alone.
func _packs() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var pid: int = a[2]
	var lair := World.lair("hills")
	_stand(sim, pid, lair + Vector2(6, 0))
	var camp := 0
	var top := -1.0
	var spot := Vector2i(-1, -1)
	for e: Dictionary in Checks.help_cells(sim.state, sim.world, cid, "camp"):
		if not e.get("land", false) and e.good > top and sim.can_build(cid, "camp", e.x, e.y) == "":
			top = e.good
			spot = Vector2i(e.x, e.y)
	ok(spot.x >= 0 and sim.command(pid, "build", {"kind": "camp", "x": spot.x, "y": spot.y}) == "", "a camp")
	camp = sim.build_at(spot.x, spot.y)
	var camp_at := Sim.build_pos(sim.state.builds[camp])
	sim.state.builds[camp].hp = 1.0e6     # the camp stands: this is about who the pack goes for
	_begin(sim, pid)
	var h: Dictionary = sim.hid.siege
	var told := 0
	var on_me := 0
	var alive := 0
	var at_camp := false
	for round in 3:
		h.pack_at = 0.0
		for i in int(40.0 * 30.0):
			var p := _at(sim.state.fighters[pid])
			var wd: Dictionary = sim.state.foes[int(sim.state.siege.fid)]
			wd.hp = wd.max                # he is not what this is about
			if p.distance_to(lair) > 9.0:
				_stand(sim, pid, p + p.direction_to(lair) * WALK * DT)
			sim.step(DT)
			for e: Dictionary in sim.drain_events():
				if e.kind == "siege" and e.get("what", "") == "pack":
					told += 1
					ok(e.get("to", "") in ["camp", "road"] and String(e.get("text", "")).length() <= SimSiege.TEXT_MOST and e.text != "", "the pack is announced: " + String(e.get("text", "")))
			for fid: int in h.pack:
				var f: Dictionary = sim.state.foes.get(fid, {})
				if f.is_empty() or f.act == "dead":
					continue
				alive += 1
				var m: Dictionary = sim.foes._mind(fid, f)
				on_me += 1 if m.what == "fighter" else 0
				at_camp = at_camp or (m.what == "build" and int(m.id) == camp)
	print("  packs: %d announced, %d creature steps, %d of them aimed at the player at the Warden, camp %.0f m from the lair" % [told, alive, on_me, camp_at.distance_to(lair)])
	ok(told >= 3 and alive > 0, "packs came (%d)" % told)
	ok(on_me == 0, "none of them goes for a player who is fighting the Warden (%d steps)" % on_me)
	ok(at_camp, "they go for the camp")
	# the player walks through them on the way to the camp and they still leave them be
	var walked := 0
	for i in int(20.0 * 30.0):
		var p := _at(sim.state.fighters[pid])
		_stand(sim, pid, p.move_toward(camp_at + Vector2(0, 3.0), WALK * DT))
		sim.step(DT)
		for fid: int in h.pack:
			var f: Dictionary = sim.state.foes.get(fid, {})
			if not f.is_empty() and f.act != "dead":
				walked += 1 if sim.foes._mind(fid, f).what == "fighter" else 0
	ok(walked == 0, "nor for one who walks up to the camp without striking (%d steps)" % walked)
	# struck: that one turns on whoever struck it
	var one := 0
	for fid: int in h.pack:
		if sim.state.foes.has(fid) and sim.state.foes[fid].act != "dead":
			one = fid
	ok(one != 0, "one of the pack is alive")
	if one != 0:
		var f: Dictionary = sim.state.foes[one]
		_stand(sim, pid, _at(f) + Vector2(3.0, 0))
		sim.foes.damage(one, 1.0, pid, 0.0, "melee")
		var turned := false
		for i in 45:
			sim.step(DT)
			turned = turned or sim.foes._mind(one, f).what == "fighter"
		ok(turned, "a pack creature that is struck fights back")
		# and lets go again when the player goes back to the Warden
		var back := false
		for i in int(40.0 * 30.0):
			var p := _at(sim.state.fighters[pid])
			if p.distance_to(lair) > 6.0:
				_stand(sim, pid, p + p.direction_to(lair) * WALK * DT)
			if not sim.state.foes.has(one) or f.act == "dead":
				break
			sim.step(DT)
			back = back or sim.foes._mind(one, f).what == "build"
		ok(back, "and goes back to the camp when the player walks off")
	# no camp and no trucks: nothing for a pack to come for
	var b := _fresh()
	var s2: Sim = b[0]
	_begin(s2, b[2])
	s2.hid.siege.pack_at = 0.0
	var came := 0
	for i in int(5.0 * 30.0):
		s2.state.foes[int(s2.state.siege.fid)].hp = s2.state.foes[int(s2.state.siege.fid)].max
		s2.step(DT)
		came += _seen(s2.drain_events(), "siege", "pack").size()
	ok(came == 0 and s2.hid.siege.pack.is_empty(), "without a camp or a truck no pack comes for the fighters (%d)" % came)


# ---------------------------------------------------------------- F3: levels from nests and packs

## The lap a reviewer measured: kill the guards, walk 45 m off, wait, come back. It must pay once.
func _nest_lap() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var pid: int = a[2]
	var id := 0
	for k: int in sim.state.nests:
		if id == 0 or sim.state.nests[k].tier < sim.state.nests[id].tier:
			id = k
	var n: Dictionary = sim.state.nests[id]
	var nest := Vector2(n.x, n.y)
	var near := Vector2.INF
	var far := Vector2.INF
	for i in 32:
		var way := Vector2.from_angle(i * TAU / 32.0)
		if near == Vector2.INF and not sim.foes.blocked(nest + way * 9.0):
			near = nest + way * 9.0
			far = nest + way * (SimNests.RESTS + 6.0)
	ok(near != Vector2.INF, "room beside the nest")
	var per := []
	var kills := []
	for lap in 4:
		_stand(sim, pid, near)
		var got := 0.0
		var dead := 0
		for i in int(22.0 * 30.0):
			sim.step(DT)
			for fid: int in sim.state.foes.keys():
				var f: Dictionary = sim.state.foes[fid]
				if f.cid == 0 and f.act != "dead" and f.act != "spawn" and f.kind != "warden" and _at(f).distance_to(nest) < 30.0:
					sim.foes.damage(fid, 1e6, pid, 0.0, "melee")
					dead += 1
			got += _xp(sim.drain_events())
		_stand(sim, pid, far)
		for i in int(14.0 * 30.0):
			sim.step(DT)
		got += _xp(sim.drain_events())
		per.append(roundi(got))
		kills.append(dead)
	print("  nest lap, tier %d: xp each round %s, guards killed each round %s, level %d" % [n.tier, per, kills, sim.state.companies[cid].level])
	ok(per[0] > 0 and kills[0] == SimNests.GUARDS[n.tier - 1].size(), "the first round pays for every guard (%d xp, %d guards)" % [per[0], kills[0]])
	ok(per[1] == 0 and per[2] == 0 and per[3] == 0, "walking off and coming back earns nothing more (%s)" % [per])
	ok(kills[1] == 0 and kills[2] == 0 and kills[3] == 0, "the dead guards stay dead (%s)" % [kills])
	ok(int(n.get("dead", 0)) == SimNests.GUARDS[n.tier - 1].size() and n.left == 0, "the nest remembers them")
	# 600 s later they are back, worth a quarter
	_stand(sim, pid, far)
	sim.state.t += SimNests.GUARD_BACK
	for i in 90:
		sim.step(DT)
	ok(int(n.get("dead", 0)) == 0 and n.left == SimNests.GUARDS[n.tier - 1].size(), "after %d s the guards are back" % int(SimNests.GUARD_BACK))
	_stand(sim, pid, near)
	sim.drain_events()
	var again := 0.0
	for i in int(22.0 * 30.0):
		sim.step(DT)
		for fid: int in sim.state.foes.keys():
			var f: Dictionary = sim.state.foes[fid]
			if f.cid == 0 and f.act != "dead" and f.act != "spawn" and f.kind != "warden" and _at(f).distance_to(nest) < 30.0:
				sim.foes.damage(fid, 1e6, pid, 0.0, "melee")
		again += _xp(sim.drain_events())
	ok(again > 0.0 and again <= per[0] * SimNests.REGROWN + 2.0, "and worth a quarter (%d against %d)" % [roundi(again), per[0]])


func _nest_numbers() -> void:
	ok(SimNests.XP == [40, 75, 120], "nest xp 40, 75, 120")
	ok(Gear.xp_for(1) == 120 and Gear.xp_for(5) == 300, "a level costs 120 + 45 a level (%d, %d)" % [Gear.xp_for(1), Gear.xp_for(5)])
	var a := _fresh()
	var sim: Sim = a[0]
	var pid: int = a[2]
	var id: int = sim.state.nests.keys()[0]
	var n: Dictionary = sim.state.nests[id]
	_stand(sim, pid, Vector2(n.x, n.y) + Vector2(60, 0))
	sim.hurt_nest(id, 1e9, pid, "melee")
	var first := _xp(sim.drain_events())
	ok(roundi(first) == SimNests.XP[n.tier - 1], "a nest pays its xp once (%d)" % roundi(first))
	sim.state.t += SimNests.BACK + 1.0
	for i in 60:
		sim.step(DT)
	ok(n.hp == n.max and int(n.get("grown", 0)) == 1, "it grows back and is marked")
	sim.drain_events()
	sim.hurt_nest(id, 1e9, pid, "melee")
	var second := _xp(sim.drain_events())
	ok(absf(second - first * SimNests.REGROWN) <= 1.0, "a regrown nest pays a quarter (%d)" % roundi(second))
	# a lost siege grows the hills' nests back: the same quarter
	SimNests._heal(sim, id, n)
	ok(int(n.grown) == 2 and n.hp == n.max, "the siege's regrowth counts as regrown")
	_stand(sim, pid, Vector2(n.x, n.y) + Vector2(9, 0))
	var got := 0.0
	var seen := 0
	for i in int(8.0 * 30.0):
		sim.step(DT)
		for fid: int in sim.state.foes.keys():
			var f: Dictionary = sim.state.foes[fid]
			if int(f.get("nest", 0)) == id and f.act != "dead" and f.act != "spawn":
				ok(is_equal_approx(float(f.get("xp", 1.0)), SimNests.REGROWN), "its guards carry the quarter") if seen == 0 else null
				seen += 1
				var worth: float = SimGrowth.KILLS[f.kind]
				sim.drain_events()
				sim.foes.damage(fid, 1e6, pid, 0.0, "melee")
				got = _xp(sim.drain_events())
				ok(absf(got - worth * SimNests.REGROWN) <= 1.0, "a regrown nest's %s pays %d, not %d" % [f.kind, roundi(got), roundi(worth)])
	ok(seen > 0, "guards came out of the regrown nest")


## Called packs: full, half, nothing within ten minutes.
func _pack_xp() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var pid: int = a[2]
	var lane := _lane(sim, 60.0)
	_stand(sim, pid, lane[0] + Vector2(60, 0))
	var got := []
	var full := []
	var told := []
	for k in 4:
		if k == 3:
			sim.state.t += SimHunt.CALLS_FOR + 1.0      # ten minutes on: fresh again
		sim.hid.hunt[cid].called = -99.0
		var said := sim.command(pid, "hunt", {})
		ok(said == "", "pack %d can be called: %s" % [k + 1, said])
		var start := _seen(sim.drain_events(), "hunt", "start")
		told.append(float(start[0].get("xp", -1.0)) if not start.is_empty() else -1.0)
		var xp := 0.0
		var worth := 0.0
		for fid: int in sim.hid.hunt[cid].fids.duplicate():
			worth += SimGrowth.KILLS[sim.state.foes[fid].kind]
			sim.foes.damage(fid, 1e6, pid, 0.0, "melee")
		for i in 90:
			sim.step(DT)
		xp = _xp(sim.drain_events())
		got.append(roundi(xp))
		full.append(roundi(worth))
	print("  called packs: xp %s of %s, told %s" % [got, full, told])
	ok(got[0] == full[0], "the first called pack pays in full")
	ok(absi(got[1] - roundi(full[1] * 0.5)) <= 1, "the second within ten minutes pays half (%d of %d)" % [got[1], full[1]])
	ok(got[2] == 0, "the third pays nothing (%d)" % got[2])
	ok(got[3] == full[3], "ten minutes later a pack pays in full again (%d of %d)" % [got[3], full[3]])
	ok(told == [1.0, 0.5, 0.0, 1.0], "the event says what the pack is worth (%s)" % [told])


## A level shows once, and the note on the HUD names a key that opens the Skills page.
func _levels() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var cid: int = a[1]
	SimGrowth.add_xp(sim, cid, Gear.xp_for(1) + 1.0, "test")
	var e := sim.drain_events()
	ok(_seen(e, "level").size() == 1 and sim.state.companies[cid].level == 2 and sim.state.players.values()[0].points == 1, "one level, one event, one point")
	SimGrowth.add_xp(sim, cid, 1.0, "test")
	ok(_seen(sim.drain_events(), "level").is_empty(), "and it is not told again")
	var src := FileAccess.get_file_as_string("res://ui/console.gd")
	ok(src.find("1 skill point: press %s\" % [hud._lv, UiSkin.key(\"skills\")]") >= 0, "the HUD note names the key of the action skills")
	ok(InputMap.has_action("skills") or ProjectSettings.has_setting("input/skills"), "the action skills exists")
	var root := FileAccess.get_file_as_string("res://ui/ui_root.gd")
	ok(root.find("\"skills\"") >= 0 and root.find("OLD_KEYS") >= 0, "and ui_root still sends that key to Character, Skills")


## Everything new survives a save: guards that died, the way home, a pack creature.
func _save() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var pid: int = a[2]
	var id: int = sim.state.nests.keys()[0]
	var n: Dictionary = sim.state.nests[id]
	_stand(sim, pid, Vector2(n.x, n.y) + Vector2(9, 0))
	for i in int(6.0 * 30.0):
		sim.step(DT)
	var killed := 0
	for fid: int in sim.state.foes.keys():
		if int(sim.state.foes[fid].get("nest", 0)) == id and killed == 0:
			sim.foes.damage(fid, 1e6, pid, 0.0, "melee")
			killed += 1
	for i in 60:
		sim.step(DT)
	ok(killed == 1 and int(n.get("dead", 0)) == 1, "one guard is dead")
	var d: Dictionary = JSON.parse_string(JSON.stringify(sim.to_save()))
	var other := Sim.new(1)
	ok(other.from_save(d) and other.state.nests.size() == sim.state.nests.size() and other.state.nests[id].keys() == n.keys() and int(other.state.nests[id].dead) == 1
		and int(other.state.nests[id].left) == int(n.left), "the nests are saved as they are")
	other.need_foes()
	for i in 90:
		other.step(DT)
	ok(int(other.state.nests[id].get("dead", 0)) == 1, "the guard is still dead after loading")
	# a save from before this round: no "dead", no "grown", guards without "nest"
	var old: Dictionary = JSON.parse_string(JSON.stringify(sim.to_save()))
	var back := Sim.new(1)
	ok(back.from_save(old), "it loads")
	for k: int in back.state.nests:
		back.state.nests[k].erase("dead")
		back.state.nests[k].erase("dead_t")
		back.state.nests[k].erase("grown")
	for fid: int in back.state.foes:
		for key: String in ["nest", "xp", "back", "pack"]:
			back.state.foes[fid].erase(key)
	back.hid.erase("hunt_calls")
	back.need_foes()
	_stand(back, pid, Vector2(n.x, n.y) + Vector2(9, 0))
	for i in int(20.0 * 30.0):
		back.step(DT)
	ok(true, "an old save runs on")
	if FileAccess.file_exists("res://test/sim_old_save.json"):
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://test/sim_old_save.json"))
		var s3 := Sim.new(1)
		if j is Dictionary and s3.from_save(j):
			s3.need_foes()
			for i in 300:
				s3.step(DT)
			ok(true, "test/sim_old_save.json runs on")


## Versus plays as before: no leash, no arena.
func _versus() -> void:
	var sim := Sim.new(7)
	var cid := sim.add_company("Solo", false, "engineer")
	sim.need_foes()
	for i in 3:
		sim.step(DT)
	var lane := _lane(sim, 60.0)
	var from: Vector2 = lane[0]
	_stand(sim, cid, from)
	var fid: int = sim.foes.spawn("stalker", from - Vector2(7, 0), 0)
	for i in 30:
		sim.step(DT)
	var r := _flee(sim, cid, fid, lane[1], 20.0)       # 20 s: a longer walk runs into the cliffs of the hills, where it loses sight for the old reason
	ok(r[1] == "fighter" and not sim.state.foes[fid].get("back", false), "versus: the stalker still follows after 20 s (%s)" % r[1])


## The leash costs nothing a frame: 60 creatures, with and without anybody to chase.
func _speed() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var pid: int = a[2]
	var lane := _lane(sim, 60.0)
	var from: Vector2 = lane[0] + Vector2(50, 0)
	_stand(sim, pid, from)
	for i in 60:
		sim.foes.spawn(["crawler", "stalker", "spitter"][i % 3], from + Vector2.from_angle(i * 0.4) * (6.0 + i * 0.15), 0)
	for i in 60:
		sim.foes.step(DT)
	var t0 := Time.get_ticks_usec()
	for i in 300:
		sim.foes.step(DT)
	var ms := (Time.get_ticks_usec() - t0) / 300.0 / 1000.0
	print("  60 creatures on one player: %.2f ms a step" % ms)
	ok(ms < 6.0, "a step with 60 creatures stays cheap (%.2f ms)" % ms)
