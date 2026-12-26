extends "res://test/raid_wins.gd"
## How much longer does the seal on the Warden's lair (sim/files.gd) make a game? One scripted player alone, as in test/raid_wins.gd, starts where the raid
## on the depot ends, with the two files a raid by hand brings home, walks to the nearest place that holds another, fights for it and walks back.
## All of that is time the seal adds. Falling costs 6 seconds and the walk from headquarters.
## godot --headless --path . -s test/files_time.gd -- [lands each, 6]
## It checks nothing.


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 and int(args[0]) > 0 else 6
	for klass: String in ["blade", "gun", "blast"]:
		var each := []
		var sum := 0.0
		for i in n:
			var r := look(1 + i, klass)
			sum += r.time
			each.append("%s%d/%d" % ["" if r.found else "lost ", roundi(r.time), r.downs])
		print("%-6s %4.1f min on average, seconds/downs %s" % [klass, sum / n / 60.0, " ".join(each)])
	quit(0)


func look(world_seed: int, klass: String) -> Dictionary:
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
	Raid.base(sim.state).erase("storm")
	sim.state.files = {"found": ["vault", "box"], "free": false}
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
	var goal: Vector2 = Sim.Files.nearest(sim.state, cid, mid).at
	var out := {"found": false, "time": 0.0, "downs": 0}
	var down_for := 0.0
	var beat := 0.0
	var walls := func(at: Vector2) -> bool:
		var q := Vector2i((at / Defs.CELL).floor())
		return sim.world.blocked(q.x, q.y) or sim.build_at(q.x, q.y) != 0
	while out.time < LIMIT and not (out.found and f.pos.distance_to(mid) < 6.0):
		out.time += DT
		sim.step(DT)
		out.found = out.found or not Sim.Files.locked(sim.state)
		for e: Dictionary in sim.drain_events():
			if e.kind == "move" and e.get("what", "") == "load" and int(e.get("pid", 0)) == pid:
				f.loaded(String(e.gun))
		if f.down:
			out.downs += 1 if down_for <= 0.0 else 0
			down_for += DT
			if down_for > RESPAWN:
				down_for = 0.0
				f.respawn(home)
		for half in 2:
			var h := DT * 0.5
			beat -= h
			var near := INF
			for o: Dictionary in sim.state.foes.values():
				if o.cid == 0 and not o.act in ["dead", "sleep"]:
					near = minf(near, f.pos.distance_to(Vector2(o.x, o.y)) - Attacks.radius_of(o))
			var inp := _idle(f, goal)
			if not f.down:
				if f.gun != "" and near < 13.0 and (f.mag > 0 or SimSiege.ammo_for(sim.state, pid) > 0):
					inp = _gunner(sim, f, bot, near, h)
				elif near < 8.0:
					inp = bot.input(sim.state, h)
					inp.swap_hit = f.hand == "gun"
				elif f.hp < 50.0 and f.flasks > 0:
					inp.flask_hit = true
				elif out.found:
					f.pos = _toward(f.pos, mid, WALK * h)
				elif f.pos.distance_to(goal) > 1.8:
					f.pos = _toward(f.pos, goal, WALK * h)
				elif f.hand == "gun":
					inp.swap_hit = true
				elif beat <= 0.0 and f.stamina > 30.0:
					inp.attack_hit = true
					beat = 0.3
			inp.state = sim.state
			inp.ammo = SimSiege.ammo_for(sim.state, pid)
			for e: Dictionary in f.step(h, inp, sim.state.foes, walls, sim.state.get("zones", []), sim.state.get("shots", [])):
				if e.kind != "fx":
					sim.fighter_event(pid, e)
		sim.state.fighters[pid] = f.to_net()
	return out
