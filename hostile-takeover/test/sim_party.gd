extends "res://test/sim_wins.gd"
## The siege of the Iron Hills with 1 to 6 scripted players (one of each class, the seed says who begins), with what each class starts with.
## godot --headless --path . -s test/sim_party.gd -- players mortar(-1 none, 0 one) fights first_seed [all | split]
## all: everybody stays on the Warden, whatever happens. split: each takes another anchor, and from three players on somebody (two from five on)
## leaves him for a pack at the camp. It checks nothing: the numbers are for whoever tunes the siege.

var plan := "split"
var team := 1


func _main() -> void:
	var a := OS.get_cmdline_user_args()
	plan = a[4] if a.size() > 4 else plan
	var n := int(a[0])
	var wins := 0
	var downs := 0
	var wt := 0.0
	var ms := 0.0
	var camps := 0
	var throws := 0
	var backs := 0
	for i in int(a[2]):
		var r := party(int(a[3]) + i, n, int(a[1]), 1.0)
		wins += 1 if r.win else 0
		wt += r.time if r.win else 0.0
		downs += r.downs
		camps += 1 if r.camp_lost else 0
		throws += r.throws
		backs += r.backs
		ms = maxf(ms, r.step_ms)
	print("%d players, %s, %s: wins %d/%d, a win takes %.0f s, down %.1f times, camp lost %d, thrown at them %.1f, anchors came back %.1f, the step %.2f ms" % [n, "one mortar" if int(a[1]) == 0 else "no mortar", plan,
		wins, int(a[2]), wt / maxi(1, wins), float(downs) / int(a[2]), camps, float(throws) / int(a[2]), float(backs) / int(a[2]), ms])
	quit(0)


func party(world_seed: int, n: int, mortar: int, scale: float) -> Dictionary:
	var sim := Sim.new(world_seed)
	sim.set_mode("together")
	Sim.Raid.take(sim)                    # 5.12: the ore depot is theirs already, so camps can be set
	sim.boss_hp = Fighter.EASE[EASE].boss * scale
	var cid := sim.add_company("Acme", false, "")
	var kl := ["blade", "gun", "blast", "engineer", "medic", "mage"]
	var pids := []
	team = n
	for i in n:
		pids.append(sim.add_player(cid, "P%d" % i, "", kl[(i + world_seed) % kl.size()]))
	assert(not 0 in pids)
	var c: Dictionary = sim.state.companies[cid]
	c.cash = 50000.0
	c.owned_gear.append("vest")
	var pid: int = pids[0]
	for q: int in pids:
		sim.state.players[q].armor = "vest"
	_build(sim, pid, "generator")
	var factory := _build(sim, pid, "factory")
	if factory != 0:
		sim.command(pid, "make", {"bid": factory, "good": "shell"})
	var camp := _build(sim, pid, "camp")
	if mortar >= 0:
		_build(sim, pid, "mortar")
	_build(sim, pid, "barracks")
	var out := {"win": false, "time": 0.0, "downs": 0, "step_ms": 0.0, "camp_lost": false, "throws": 0, "backs": 0}
	if camp == 0:
		return out
	var st0: Dictionary = sim.state.builds[camp].store
	st0["shell"] = CAMP_SHELLS
	st0["ration"] = camp_rations
	st0["ammo"] = CAMP_AMMO
	c.stock["shell"] = STORE_SHELLS
	c.stock["ammo"] = int(c.stock.get("ammo", 0)) + STORE_AMMO
	c.cash = CASH
	var lair := World.lair("hills")
	var camp_at := Sim.build_pos(sim.state.builds[camp])
	var fs := {}
	var bots := {}
	var rest := {}
	var beat := {}
	var was := {}
	for i in n:
		var q: int = pids[i]
		var f := Fighter.new(q, Sim.look(sim.state, q))
		f.set_ease(EASE)
		f.pos = lair + Vector2(8, 0).rotated(TAU * i / n)
		var b: RefCounted = CT.Bot.new()
		b.skill = "good"
		b.err = AVERAGE[0]
		b.miss = AVERAGE[1]
		b.f = f
		b.rng.seed = world_seed * 31 + 1 + i * 977
		fs[q] = f
		bots[q] = b
		rest[q] = 0.0
		beat[q] = 0.0
		was[q] = false
		sim.state.fighters[q] = f.to_net()
		sim.state.fighters[q].help = not f.down      # they hold the key whenever a friend lies beside them
	var top: int = fs[pid].flasks
	for i in 6:
		sim.step(DT)
	sim.drain_events()
	if OS.has_environment("FILES"):       # as in test/sim_wins.gd
		sim.state.files.found = Sim.Files.ALL.keys().slice(0, int(OS.get_environment("FILES")))
	sim.command(pid, "siege", {"do": "start"})
	var free := func(_at: Vector2) -> bool: return false
	var t := 0.0
	var us := 0
	var steps := 0
	while t < LIMIT:
		t += DT
		var u0 := Time.get_ticks_usec()
		sim.step(DT)
		us += Time.get_ticks_usec() - u0
		steps += 1
		for e: Dictionary in sim.drain_events():
			var q := int(e.get("pid", 0))
			if e.kind == "siege" and e.get("what", "") == "won":
				out.win = true
			elif e.kind == "siege" and e.get("what", "") == "throw":
				out.throws += 1
			elif e.kind == "siege" and e.get("what", "") == "anchors_back":
				out.backs += 1
			if not fs.has(q):
				continue
			var f: Fighter = fs[q]
			match e.kind:
				"move":
					if e.get("what", "") == "load":
						f.loaded(String(e.gun))
				"warp":
					f.warp(e.at)
					rest[q] = t + 21.0 if f.pos.distance_to(camp_at) < 8.0 else 0.0
				"revive":
					f.revive(float(e.get("hp", Fighter.REVIVE_HP)))
				"camp":
					if e.get("what", "") == "mend" and not f.down:
						f.heal(float(e.get("heal", 0.0)) * f.max_hp)
						f.flasks = mini(f.flasks + int(e.get("flask", 0)), top)
						rest[q] = 0.0
		var g: Dictionary = sim.state.siege
		if g.is_empty() or g.get("phase", "") != "fight":
			break
		out.camp_lost = out.camp_lost or not sim.state.builds.has(camp)
		for q: int in pids:
			var f: Fighter = fs[q]
			if f.down and not was[q]:
				out.downs += 1
			was[q] = f.down
			for sub in 2:
				var h := DT * 0.5
				beat[q] -= h
				var inp := _mine(sim, f, bots[q], lair, camp_at, t < rest[q], h, Gear.main_hand(Gear.klass_of(sim.state.players[q])) == "gun")
				if inp.has("walk"):
					f.pos = f.pos.move_toward(inp.walk, WALK * h)
				elif inp.has("anchor") and beat[q] <= 0.0 and f.stamina > 30.0:
					inp.attack_hit = true
					beat[q] = 0.3
				inp.state = sim.state
				inp.ammo = _rounds(sim, q)
				for e: Dictionary in f.step(h, inp, sim.state.foes, free, sim.state.get("zones", []), sim.state.get("shots", [])):
					if e.kind != "fx":
						sim.fighter_event(q, e)
			sim.state.fighters[q] = f.to_net()
			sim.state.fighters[q].help = not f.down      # they hold the key whenever a friend lies beside them
	out.time = t
	out.step_ms = us / 1000.0 / maxi(1, steps)
	return out



## As _drive for one player, but with the team's plan
func _mine(sim: Sim, f: Fighter, bot: RefCounted, lair: Vector2, camp_at: Vector2, resting: bool, dt: float, gunner := false) -> Dictionary:
	if plan == "all" or team < 3 or f.down:
		return _drive(sim, f, bot, lair, camp_at, resting, dt, gunner)
	var st := sim.state
	if f.pid > team - (2 if team >= 5 else 1) and st.builds.has(int(st.siege.get("camp", 0))):      # a keeper: is there a pack at the camp?
		var to := Vector2.INF
		for fid: int in sim.hid.siege.pack:
			if st.foes.has(fid) and st.foes[fid].act != "dead":
				var at := Vector2(st.foes[fid].x, st.foes[fid].y)
				if at.distance_to(camp_at) < 30.0 and at.distance_to(f.pos) < to.distance_to(f.pos):
					to = at
		if to != Vector2.INF:
			if to.distance_to(f.pos) < 8.0:
				return _gunner(sim, f, bot, 5.0, dt) if gunner and (f.mag > 0 or _rounds(sim, f.pid) > 0) else bot.input(st, dt)
			var go := _idle(f, to)
			go.walk = to
			return go
	var up: Array = st.siege.get("anchors", []).filter(func(a: Dictionary) -> bool: return a.hp > 0.0)
	if up.size() < 2:
		return _drive(sim, f, bot, lair, camp_at, resting, dt, gunner)
	var all: Array = st.siege.anchors              # everybody walks to an anchor of their own
	st.siege.anchors = [up[f.pid % up.size()]]
	var inp := _drive(sim, f, bot, lair, camp_at, resting, dt, gunner)
	st.siege.anchors = all
	return inp
