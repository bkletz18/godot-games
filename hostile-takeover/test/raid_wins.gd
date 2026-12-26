extends SceneTree
## How long is the raid on the ore depot, and how often does one scripted player win it alone? The real rules (Sim, Sim.Raid, Foes) and a real Fighter,
## driven by the parrying player of test/combat_test.gd, on Normal, with what a class starts with. Without a mortar the player breaks the gate by hand.
## With one, it stands by the mortar first and pings the guns, the wall beside the gate and the spawners as long as there are shells, then goes in.
## With the cannon (5.14) it stands where it sees the front of the depot without waking it and calls shots on the same things, then goes in. "gunner": a friend
## stands at headquarters and answers every call as soon as the cannon is loaded.
## Inside (6.2) it goes through every room: plaques, spawners, guns, the strongbox, then the bells in order, the Foreman and the core. While he is armoured it calls
## the cannon on him as long as there are shells. Falling costs 6 seconds and the walk from headquarters, as in main.gd. What is broken stays broken.
## godot --headless --path . -s test/raid_wins.gd -- [raids each, 12] [only rows whose name holds this, - for all] [first seed, 1]
## It checks nothing: the numbers are for whoever tunes the raid.

const CT := preload("res://test/combat_test.gd")
const Raid := preload("res://sim/raid.gd")
const Halls := Raid.Halls
const DT := 1.0 / 30.0
const EASE := "normal"
const AVERAGE := [0.06, 0.2]          # as in test/sim_wins.gd
const LIMIT := 2700.0                 # seconds: longer than that counts as given up
const WALK := 5.5                     # metres a second where nobody is near
const RESPAWN := 6.0                  # main.gd
const GUN_NEAR := 4.0                 # as the Gunner of test/sim_wins.gd
const GUN_FAR := 7.0
const SHELLS := 40                    # in storage when the raid starts
## What it does inside, in this order: a part to break or [the place of a plaque]
const INSIDE := [12, 20, [0], 26, 18, 29, [1], 13, [2], 27, 17, 19, [3], 30, 34, Raid.CRATE, 11]
const EYES := 34.0                    # metres from the walls: from here it calls, just out of the depot's own sight
## name, class, which guns help, shells in storage
const ROWS := [["Swordsman, no mortar", "blade", "", 0], ["Swordsman, mortar", "blade", "mortar", SHELLS], ["Swordsman, cannon calls", "blade", "cannon", SHELLS], ["Swordsman, cannon gunner", "blade", "gunner", SHELLS],
	["Swordsman, mortar and cannon", "blade", "mortar cannon", 80], ["Gunner, no mortar", "gun", "", 0], ["Explosives, no mortar", "blast", "", 0]]

const STORMS := [["Storm blade", "blade"], ["Storm gun", "gun"], ["Storm blast", "blast"]]

var _way := AStarGrid2D.new()
var _in := AStarGrid2D.new()          # the same for the inside
var _way_v := -1
var eyes := Vector2.ZERO               # where the player stands to call the cannon
var no_crews := false                  # the fourth argument "nocrews"
var by := Vector2.ZERO                 # where the player stands to run the mortar


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 and int(args[0]) > 0 else 12
	var only: String = args[1] if args.size() > 1 and args[1] != "-" else ""
	var first := int(args[2]) if args.size() > 2 else 1
	no_crews = args.size() > 3 and args[3] == "nocrews"
	print("raids of %d on the ore depot, alone on %s, the average player, class start" % [n, EASE])
	for row: Array in STORMS:              # the counterattack on the yard (sim/spoils.gd), one player and nothing built
		if only == "" or String(row[0]).find(only) < 0:
			continue
		var held := 0
		var each := []
		for i in n:
			var r := storm(first + i, row[1])
			held += 1 if r.held else 0
			each.append("%s%d/%d/%d%%" % ["" if r.held else "shut ", roundi(r.time), r.downs, roundi(r.hold * 100.0)])
		print("%-24s held %2d/%d  seconds/downs/least hold %s" % [row[0], held, n, " ".join(each)])
	for row: Array in ROWS:
		if only != "" and String(row[0]).find(only) < 0:
			continue
		var wins := 0
		var time := 0.0
		var downs := 0
		var fired := 0
		var shots := 0
		var lost := 0
		var crews := [0, 0]
		var each := []
		for i in n:
			var r := raid(first + i, row[1], row[2], row[3])
			wins += 1 if r.win else 0
			time += r.time
			downs += r.downs
			fired += r.shells
			shots += r.shots
			crews = [crews[0] + r.mend, crews[1] + r.mended]
			lost += 1 if r.mortar_lost else 0
			each.append("%d:%s%d/%d" % [first + i, "" if r.win else "lost ", roundi(r.time), r.downs])
		print("%-24s won %2d/%d  %4.1f min  down %.1f times  mortar shells %d  cannon shots %.1f  mortars lost %d  crews %s  seed:seconds/downs %s" % [row[0], wins, n, time / n / 60.0, float(downs) / n, fired / n, float(shots) / n, lost, crews, " ".join(each)])
	quit(0)


func _idle(f: Fighter, aim: Vector2) -> Dictionary:
	return {"move": Vector2.ZERO, "aim": aim, "attack": false, "attack_hit": false, "guard": false, "guard_hit": false, "roll_hit": false, "flask_hit": false, "spell": 0}


func _roads(sim: Sim) -> void:
	var b := Raid.base(sim.state)
	if int(b.v) == _way_v:
		return
	_way_v = int(b.v)
	_way = AStarGrid2D.new()
	_way.region = World.open_land()
	_way.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_way.update()
	for y in range(_way.region.position.y, _way.region.end.y):
		for x in range(_way.region.position.x, _way.region.end.x):
			if sim.world.blocked(x, y) or sim.build_at(x, y) != 0 or Raid.solid(sim.state, Vector2i(x, y)) >= 0:
				_way.set_point_solid(Vector2i(x, y))
	_in = AStarGrid2D.new()
	_in.region = Halls.AREA
	_in.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_in.update()
	for y in range(Halls.AREA.position.y, Halls.AREA.end.y):
		for x in range(Halls.AREA.position.x, Halls.AREA.end.x):
			if sim.world.blocked(x, y) or Raid.solid(sim.state, Vector2i(x, y)) >= 0:
				_in.set_point_solid(Vector2i(x, y))


func _grid(at: Vector2) -> AStarGrid2D:
	return _in if Halls.has(at) else _way


## A step on the way to a spot, as far as somebody walks in dt. Round the walls.
func _toward(from: Vector2, to: Vector2, far: float) -> Vector2:
	var a := Vector2i((from / Defs.CELL).floor())
	var z := Vector2i((to / Defs.CELL).floor())
	var g := _grid(from)
	if not g.is_in_boundsv(a) or not g.is_in_boundsv(z):
		return from.move_toward(to, far)
	var path := g.get_id_path(a, z, true)
	if path.size() < 2:
		return from.move_toward(to, far) if a == z else from
	return from.move_toward((Vector2(path[1]) + Vector2.ONE * 0.5) * Defs.CELL, far)


func raid(world_seed: int, klass: String, guns: String, shells: int) -> Dictionary:
	var mortar := guns.contains("mortar")
	var cannon := guns.contains("cannon") or guns == "gunner"
	_way_v = -1
	var sim := Sim.new(world_seed)
	sim.set_mode("together")
	var out := {"win": false, "time": 0.0, "downs": 0, "shells": 0, "shots": 0, "mend": 0, "mended": 0, "mortar_lost": false}
	var cid := sim.add_company("Acme", false, "")
	var pid := sim.add_player(cid, "Ann", "", klass)
	var c: Dictionary = sim.state.companies[cid]
	c.cash = 50000.0
	c.owned_gear.append("vest")
	sim.state.players[pid].armor = "vest"
	var gun := 0
	var mid := Raid.middle(sim.state)
	var home := sim.hq_pos(cid) + Vector2(0, 5)
	var mate := sim.add_player(cid, "Bo", "", klass) if guns == "gunner" else 0
	if mortar:
		var best := Vector2i(-1, -1)
		var near := INF
		for e: Dictionary in Checks.help_cells(sim.state, sim.world, cid, "mortar"):
			var d := ((Vector2(e.x, e.y) + Vector2.ONE * 0.5) * Defs.CELL).distance_to(mid)
			if d < near and d > 46.0:
				near = d
				best = Vector2i(e.x, e.y)
		if best.x < 0 or sim.command(pid, "build", {"kind": "mortar", "x": best.x, "y": best.y}) != "":
			print("no mortar on seed %d" % world_seed)
			return out
		gun = sim.build_at(best.x, best.y)
	c.stock["shell"] = shells
	c.stock["ammo"] = int(c.stock.get("ammo", 0)) + (600 if klass == "gun" else 0)
	var f := Fighter.new(pid, Sim.look(sim.state, pid))
	f.set_ease(EASE)
	f.pos = home
	var bot: RefCounted = CT.Bot.new()
	bot.skill = "good"
	bot.err = AVERAGE[0]
	bot.miss = AVERAGE[1]
	bot.f = f
	bot.rng.seed = world_seed * 31 + 1
	sim.state.fighters[pid] = f.to_net()
	for i in 6:
		sim.step(DT)
	sim.drain_events()
	if no_crews:
		Raid._h(sim)["fix_at"] = INF
	if mortar:
		_roads(sim)
		by = _by_gun(sim, gun)
		f.pos = by
	else:
		f.pos = _outside(sim)
	if cannon:
		_roads(sim)
		_eyes(sim)
		f.pos = eyes
	var t := 0.0
	var down_for := 0.0
	var beat := 0.0
	var dodge := []                       # when a gun's shot comes and has to be stepped out of
	var ping_at := 0.0
	var walls := func(at: Vector2) -> bool:
		var q := Vector2i((at / Defs.CELL).floor())
		return sim.world.blocked(q.x, q.y) or sim.build_at(q.x, q.y) != 0 or Raid.solid(sim.state, q) >= 0
	while t < LIMIT and not Raid.ours(sim.state):
		t += DT
		sim.step(DT)
		_roads(sim)
		if OS.has_environment("SLOW") and fmod(t, 60.0) < DT:
			print("   ", roundi(t), " at ", f.pos, " ", Raid.line(sim.state), " foes ", sim.state.foes.size(), " hp ", roundi(f.hp))
		for e: Dictionary in sim.drain_events():
			if OS.has_environment("SLOW") and e.kind == "base" and e.what in ["broken", "room", "mended", "clue", "ring", "ward", "unward", "boss", "beaten"]:
				print("   ", roundi(t), " ", e.what, " ", e.get("part", ""), " ", e.get("of", ""), e.get("name", ""))
			if e.kind == "base" and e.what == "aim" and e.to.distance_to(f.pos) < 3.0 and bot.rng.randf() > bot.miss:
				dodge.append(t + float(e.t) + 0.05 + f.pos.distance_to(e.at) / 17.0 - 0.25)
			if e.kind == "base" and e.what == "won":
				out.win = true
			if e.kind == "shell":
				out.shells += 1
			if e.kind == "cannon" and e.what == "fire":
				out.shots += 1
			if e.kind == "base" and e.what in ["mend", "mended"]:
				out[e.what] += 1
			if e.kind == "move" and e.get("what", "") == "load" and int(e.get("pid", 0)) == pid:
				f.loaded(String(e.gun))
			if e.kind == "warp" and int(e.pid) == pid:
				f.pos = e.at
		out.mortar_lost = out.mortar_lost or (gun != 0 and not Raid.ours(sim.state) and not sim.state.builds.has(gun))
		if f.down:
			down_for += DT
			if down_for > RESPAWN:
				down_for = 0.0
				f.respawn(home)
		var b := Raid.base(sim.state)
		var shelling: bool = mortar and not Halls.has(f.pos) and not Raid.ours(sim.state) and sim.state.builds.has(gun) and _next_shell(b) >= 0 and Raid.shells(sim.state, cid) > 0
		if shelling and t >= ping_at and not f.down:
			ping_at = t + 6.0
			sim.command(pid, "ping", {"at": Raid.at_of(b, _next_shell(b))})
		if Raid.boss_of(sim.state).has("ward") and not f.down and Halls.has(f.pos) and SimSiege.calls(sim.state).is_empty() and sim.state.get("cannon", {}).get("shells", []).is_empty() and int(c.stock.get("shell", 0)) >= SimSiege.CANNON_SHELLS:
			sim.command(pid, "call", {"at": f.pos})
		var calling: bool = cannon and not Raid.ours(sim.state) and not f.down and not Halls.has(f.pos) and _calling(sim, cid, pid, f.pos.distance_to(eyes) < 4.0)
		if mate != 0:
			sim.state.fighters[mate] = sim.state.fighters[pid].merged({"x": home.x, "y": home.y, "hp": 100.0, "down": false, "act": "idle"}, true)
			if not SimSiege.calls(sim.state).is_empty() and SimSiege.can_fire(sim.state, mate) == "":
				sim.command(mate, "cannon", {"call": SimSiege.calls(sim.state)[0].id})
		for sub in 2:
			var h := DT * 0.5
			beat -= h
			var inp := _idle(f, f.pos)
			var was := f.pos
			if not f.down and not Raid.ours(sim.state):
				inp = _drive(sim, f, bot, b, shelling, gun, h, calling)
			if inp.has("walk"):
				f.pos = _toward(f.pos, inp.walk, WALK * h)
			elif inp.has("strike") and beat <= 0.0 and f.stamina > 30.0:
				inp.attack_hit = true
				beat = 0.3
			while not dodge.is_empty() and t >= dodge[0]:
				dodge.pop_front()
				inp.roll_hit = true
				inp.move = Vector2.from_angle(bot.rng.randf() * TAU)
			inp.state = sim.state
			inp.ammo = SimSiege.ammo_for(sim.state, pid)
			for e: Dictionary in f.step(h, inp, sim.state.foes, walls, sim.state.get("zones", []), sim.state.get("shots", [])):
				if e.kind != "fx":
					sim.fighter_event(pid, e)
			if inp.has("walk") and f.pos == was:
				pass
		if f.down and down_for <= 0.0:
			out.downs += 1
			down_for = 0.001
		sim.state.fighters[pid] = f.to_net()
	out.time = t
	out.win = out.win or Raid.ours(sim.state)      # won by the very last blow: its event is still waiting
	return out


## The counterattack against one player who waits on the yard. Falling costs RESPAWN and the walk from headquarters.
func storm(world_seed: int, klass: String) -> Dictionary:
	_way_v = -1
	var sim := Sim.new(world_seed)
	sim.set_mode("together")
	var cid := sim.add_company("Acme", false, "")
	var pid := sim.add_player(cid, "Ann", "", klass)
	var c: Dictionary = sim.state.companies[cid]
	c.owned_gear.append("vest")
	sim.state.players[pid].armor = "vest"
	c.stock["ammo"] = 600 if klass == "gun" else 0
	Raid.take(sim)
	var b := Raid.base(sim.state)
	Sim.Spoils.taken(sim, b)
	b.storm.at = 1.0
	_roads(sim)
	var mid := Raid.middle(sim.state)
	var home := sim.hq_pos(cid) + Vector2(0, 5)
	var f := Fighter.new(pid, Sim.look(sim.state, pid))
	f.set_ease(EASE)
	f.pos = mid
	var bot: RefCounted = CT.Bot.new()
	bot.skill = "good"
	bot.err = AVERAGE[0]
	bot.miss = AVERAGE[1]
	bot.f = f
	bot.rng.seed = world_seed * 31 + 1
	sim.state.fighters[pid] = f.to_net()
	var out := {"held": false, "time": 0.0, "downs": 0, "hold": 1.0}
	var down_for := 0.0
	var walls := func(at: Vector2) -> bool:
		var q := Vector2i((at / Defs.CELL).floor())
		return sim.world.blocked(q.x, q.y) or sim.build_at(q.x, q.y) != 0
	while out.time < 300.0 and not b.shut and not b.storm.is_empty():
		out.time += DT
		sim.step(DT)
		out.hold = minf(out.hold, b.storm.get("hold", 1.0))
		for e: Dictionary in sim.drain_events():
			if e.kind == "move" and e.get("what", "") == "load" and int(e.get("pid", 0)) == pid:
				f.loaded(String(e.gun))
			out.held = out.held or e.kind == "base" and e.what == "held"
		if f.down:
			out.downs += 1 if down_for <= 0.0 else 0
			down_for += DT
			if down_for > RESPAWN:
				down_for = 0.0
				f.respawn(home)
		for half in 2:
			var h := DT * 0.5
			var near := INF
			for o: Dictionary in sim.state.foes.values():
				if o.cid == 0 and not o.act in ["dead", "sleep"]:
					near = minf(near, f.pos.distance_to(Vector2(o.x, o.y)) - Attacks.radius_of(o))
			var inp := _idle(f, f.pos)
			if not f.down:
				if f.gun != "" and near < 13.0 and (f.mag > 0 or SimSiege.ammo_for(sim.state, pid) > 0):
					inp = _gunner(sim, f, bot, near, h)
				elif near < 8.0:
					inp = bot.input(sim.state, h)
				elif f.pos.distance_to(mid) > 1.0:
					f.pos = _toward(f.pos, mid, WALK * h)
				elif f.hp < 50.0 and f.flasks > 0:
					inp.flask_hit = true
			inp.state = sim.state
			inp.ammo = SimSiege.ammo_for(sim.state, pid)
			for e: Dictionary in f.step(h, inp, sim.state.foes, walls, sim.state.get("zones", []), sim.state.get("shots", [])):
				if e.kind != "fx":
					sim.fighter_event(pid, e)
		sim.state.fighters[pid] = f.to_net()
	return out


## A free cell beside the mortar.
func _by_gun(sim: Sim, gun: int) -> Vector2:
	var b: Dictionary = sim.state.builds[gun]
	for q: Vector2i in Checks.rim(b.x, b.y, Defs.BUILDS.mortar.size):
		if _way.is_in_boundsv(q) and not _way.is_point_solid(q):
			return (Vector2(q) + Vector2.ONE * 0.5) * Defs.CELL
	return Sim.build_pos(b)


func _outside(sim: Sim) -> Vector2:
	var b := Raid.base(sim.state)
	return Raid.spot(b, Raid.GATE) + Raid.out_way(b) * 6.0


## The open ground EYES metres before the gate, as near to straight ahead as the land allows.
func _eyes(sim: Sim) -> void:
	var b := Raid.base(sim.state)
	var from := Raid.spot(b, Raid.GATE)
	var best := INF
	for deg in range(-85, 86, 5):
		for far in range(int(EYES), int(EYES) + 8):
			var at := from + Raid.out_way(b).rotated(deg_to_rad(deg)) * far
			var q := Vector2i((at / Defs.CELL).floor())
			if not _way.is_in_boundsv(q) or _way.is_point_solid(q) or Raid.off(b, at) <= Raid.WAKES + 1.0:
				continue
			var worst := absf(deg) * 0.1 + at.distance_to(Raid.at_of(b, Raid.FRONT))
			if worst < best:
				best = worst
				eyes = at


## Calls the next shot when one is needed. Is there still something to wait for?
func _calling(sim: Sim, cid: int, pid: int, there: bool) -> bool:
	var b := Raid.base(sim.state)
	var calls := SimSiege.calls(sim.state)
	var flying: Array = sim.state.get("cannon", {}).get("shells", [])
	var left := int(sim.state.companies[cid].stock.get("shell", 0)) / SimSiege.CANNON_SHELLS - calls.size()
	if left > 0 and calls.size() < 2:
		for i: int in [15, 16, 1, Raid.FRONT]:
			if not Raid.alive(b, i) or Raid.at_of(b, i).distance_to(eyes) > SimSiege.CANNON_EYES:
				continue
			var coming := calls.filter(func(c: Dictionary) -> bool: return int(c.tid) == i).size() + flying.filter(func(x: Dictionary) -> bool: return x.at.distance_to(Raid.at_of(b, i)) < 1.0).size()
			if coming * SimSiege.CANNON_DMG >= b.hp[i]:
				continue
			if there:
				sim.command(pid, "call", {"at": Raid.at_of(b, i)})
			return true
	return not calls.is_empty() or not flying.is_empty()


## What the shells are for: the guns in the yard, a wall beside the gate, the front door. The roof stops the rest. -1 = that is done.
func _next_shell(b: Dictionary) -> int:
	for i: int in [15, 16, 1, Raid.FRONT]:
		if Raid.alive(b, i):
			return i
	return -1


## The free cell beside a part from where it can be struck and that is the shortest walk away.
func _beside(sim: Sim, f: Fighter, b: Dictionary, goal: int) -> Vector2:
	var c := Raid.cells(b, goal)
	var from := Vector2i((f.pos / Defs.CELL).floor())
	var best := f.pos
	var least := 999999
	for q: Vector2i in Checks.rim(c.position.x, c.position.y, c.size):
		var g := _grid(f.pos)
		if not g.is_in_boundsv(q) or g.is_point_solid(q):
			continue
		var n := g.get_id_path(from, q).size()
		if n > 0 and n < least:
			least = n
			var r := Raid.rect(b, goal)
			var at := (Vector2(q) + Vector2.ONE * 0.5) * Defs.CELL
			best = at.move_toward(at.clamp(r.position, r.end), 0.3)
	return best


## Is there a wall between? Whoever is behind one is no reason to stop.
func _walled(sim: Sim, from: Vector2, to: Vector2) -> bool:
	if Halls.has(from) and (not Halls.has(to) or Halls.between(from, to)):
		return true
	if from.distance_to(to) > 12.0:
		return false
	for j in 12:
		var hit := Raid.solid(sim.state, Vector2i((from.lerp(to, j / 12.0) / Defs.CELL).floor()))
		if hit >= 0 and Raid.kind(hit) in ["wall", "steel", "door", "vault", "gate", "blast"]:
			return true
	return false


## Fights whoever is near, else breaks the next thing: a way in, the guns, the spawners, the core.
func _drive(sim: Sim, f: Fighter, bot: RefCounted, b: Dictionary, shelling: bool, gun: int, dt: float, calling := false) -> Dictionary:
	var near := INF
	for fid: int in sim.state.foes:
		var o: Dictionary = sim.state.foes[fid]
		if o.cid == 0 and not o.act in ["dead", "sleep"] and not _walled(sim, f.pos, Vector2(o.x, o.y)):
			near = minf(near, f.pos.distance_to(Vector2(o.x, o.y)) - Attacks.radius_of(o))
	var gunner := f.gun != "" and not (Fighter.Own.magic(f.gun) and Gear.main_hand(f.klass) != "gun")      # 6.3: who holds a blade and a magic item goes in with the blade
	if gunner and near < 13.0 and (f.mag > 0 or SimSiege.ammo_for(sim.state, f.pid) > 0):
		return _gunner(sim, f, bot, near, dt)
	if near < 8.0:
		var sees := sim.state
		if Halls.has(f.pos):              # nobody behind a wall is worth a look
			sees = sim.state.duplicate()
			sees.foes = {}
			for fid: int in sim.state.foes:
				if not _walled(sim, f.pos, Vector2(sim.state.foes[fid].x, sim.state.foes[fid].y)):
					sees.foes[fid] = sim.state.foes[fid]
		var hit: Dictionary = bot.input(sees, dt)
		if f.hand == "gun":               # not a round left: the weapon comes out
			hit.swap_hit = true
		return hit
	if f.hp < 50.0 and f.flasks > 0:
		var drink := _idle(f, f.pos + Vector2.RIGHT)
		drink.flask_hit = true
		return drink
	if shelling:                          # by the mortar until the shells or the targets run out
		var wait := _idle(f, f.pos)
		if f.pos.distance_to(by) > 2.0:
			wait.walk = by
		return wait
	if calling:
		var stay := _idle(f, f.pos)
		if f.pos.distance_to(eyes) > 2.0:
			stay.walk = eyes
		return stay
	var goal := -1
	var spot := Vector2.INF
	if Halls.has(f.pos):
		for x: Variant in INSIDE:
			if x is Array and not int(x[0]) in b.clues:
				spot = Halls.spot(Halls.PLAQUES[x[0]][1]) + Vector2(0, 3)
				break
			if x is int and Raid.alive(b, x):
				goal = x
				break
		if goal < 0 and spot == Vector2.INF:
			if Raid.alive(b, Raid.VAULT):
				goal = Raid.BELL + int(b.order[int(b.rung)])
			elif b.boss == "dead":
				goal = Raid.CORE
			else:
				var boss := Raid.boss_of(sim.state)
				spot = Halls.spot(Raid.BOSS_AT) if boss.is_empty() else Vector2(boss.x, boss.y)
	else:
		for i: int in ([15, 16, Raid.FRONT] if not Raid.alive(b, 14) or not Raid.alive(b, 1) else [14]):
			if Raid.alive(b, i):
				goal = i
				break
		if goal < 0:
			spot = Raid.at_of(b, Raid.FRONT)
	if spot != Vector2.INF:
		var go := _idle(f, spot)
		go.walk = spot
		return go
	var r := Raid.rect(b, goal)
	var at := f.pos.clamp(r.position, r.end)
	var i := _idle(f, r.get_center())
	if f.pos.distance_to(at) > 1.5 or not Raid._open_way(sim, b, goal, f.pid):
		i.walk = _beside(sim, f, b, goal)
		return i
	if f.hand == "gun":
		i.swap_hit = true                 # rounds are for the creatures: gates and cores are broken with the weapon
		return i
	i.strike = true
	return i


## The Gunner: answers blows as the others do, and in between keeps the gun up, holds the trigger from 4 to 7 m and reloads. From test/sim_wins.gd.
func _gunner(sim: Sim, f: Fighter, bot: RefCounted, near: float, dt: float) -> Dictionary:
	var i: Dictionary = bot.input(sim.state, dt)
	if i.get("guard", false) or i.get("guard_hit", false) or i.get("roll_hit", false) or i.get("flask_hit", false) or i.get("ult_hit", false) or i.get("tap") != null or not f.stage.is_empty() or f.act == "sheathe":
		return i
	i.attack_hit = false
	i.heavy = false
	i.heavy_hit = false
	if f.hand != "gun":
		i.swap_hit = true
		return i
	var to: Vector2 = (Vector2(i.aim) - f.pos).normalized()
	if f.hp >= 42.0 or f.flasks <= 0:
		i.move = to if near > GUN_FAR else (-to if near < GUN_NEAR else Vector2.ZERO)
	if f.mag > 0:
		i.attack = true
	elif f.reload_left <= 0.0:
		i.reload_hit = true
	return i
