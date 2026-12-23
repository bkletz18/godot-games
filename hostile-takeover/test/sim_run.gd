extends SceneTree
## Plays whole games without a window. godot --headless -s test/sim_run.gd -- rivals=3 minutes=90 seed=5 [quiet]
## Company 1 is a scripted good player: it thinks every 2.5 seconds, stands by its farm and fights the Warden when it wakes.

const PLAYER := {"title": "Player", "think": 2.5, "debt": 0.5, "shares": 0.1, "guard": 1.3, "short": 0.0, "plot": 0.0}


func _init() -> void:
	var opt := {"rivals": "1", "minutes": "90", "seed": "5"}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var sim := Sim.new(int(opt.seed))
	var me := sim.add_company("Player", false, "engineer")
	for i in int(opt.rivals):
		sim.add_company("", true, Defs.CEOS.keys()[i % 3])
	var c: Dictionary = sim.state.companies[me]
	var b := {"style": 0, "next": 0.0, "turn": 0, "spots": {}, "short_t": 0.0, "wants": ""}
	var first := {}
	var buys := []
	var log := []
	var wins := {}
	var boss_dps := 14.0
	var wrecks := {}
	var spent := 0
	var money := {}
	var worst := 0
	var slow := 0
	var steps := int(opt.minutes) * 60 * 30
	var next := 0.0
	for i in steps:
		var t: float = sim.state.t
		var fighting: bool = sim.state.boss != 0 and t > 60.0
		var at := sim.hq_pos(me)
		for bid in sim._fields[me]:
			at = Sim.build_pos(sim.state.builds[bid])
			break
		if fighting:
			at = Vector2(88, 72)
			sim.foes.hurt(sim.state.boss, boss_dps / 30.0, me)
		elif sim.foes != null and i % 30 == 0:
			for fid: int in sim.state.foes.keys():     # a decent fighter deals with what comes near
				var f = sim.state.foes.get(fid)
				if f != null and f.cid == 0 and Vector2(f.x, f.y).distance_to(at) < 25.0:
					sim.foes.hurt(fid, 14.0, me)
					break
		sim.state.fighters[me] = {"x": at.x, "y": at.y, "dir": 0.0, "hp": 100.0, "max": 100.0, "down": false, "weapon": "pipe", "armor": "suit"}
		var t0 := Time.get_ticks_usec()
		sim.step(1.0 / 30.0)
		var dt := Time.get_ticks_usec() - t0
		spent += dt
		worst = maxi(worst, dt)
		slow += 1 if dt > 16000 else 0
		if t >= next:
			next = t + 2.5
			var before := [c.machine, c.robots, c.research.size(), c.hq_level]
			SimRival.think(sim, me, b, PLAYER)
			if before[0] != c.machine: first["machine%d" % c.machine] = t
			if before[1] != c.robots: first["robots"] = t
			if before[2] != c.research.size(): first["research " + c.research[-1]] = t
			if before[3] != c.hq_level: first["hq%d" % c.hq_level] = t
		for e: Dictionary in sim.drain_events():
			match e.kind:
				"cash":
					if e.cid == int(opt.get("who", "1")):
						var w: String = e.why.split(" ")[0] if e.why.begins_with("Bought") or e.why.begins_with("Sold") else e.why
						money[w] = money.get(w, 0) + e.n
					if e.cid == me and e.n > 0 and not first.has("income"): first["income"] = t
					if e.cid == me and e.n < 0 and e.why in ["Land", "Upgrade"] or e.cid == me and e.why in Defs.BUILDS.values().map(func(d): return d.title): buys.append(t)
				"built":
					if e.cid == me and not first.has(e.what): first[e.what] = t
				"wrecked":
					wrecks[e.cid] = wrecks.get(e.cid, 0) + 1
				"boss":
					log.append("%s boss %s" % [_mmss(t), e.what])
				"won":
					log.append("%s WON by %s" % [_mmss(t), sim.state.companies[e.cid].name])
				"takeover":
					log.append("%s takeover of %d by %d" % [_mmss(t), e.of, e.by])
				"news":
					if opt.has("news"): log.append("%s %s" % [_mmss(t), e.text])
		for cid: int in sim.state.companies:
			if not wins.has(cid) and sim.state.companies[cid].worth >= sim.state.goal: wins[cid] = _mmss(t)
		if i % (30 * 60 * int(opt.get("every", "5"))) == 0 and not opt.has("quiet"):
			var row := "%s anger %2d" % [_mmss(t), sim.state.anger]
			for cid: int in sim.state.companies:
				var o: Dictionary = sim.state.companies[cid]
				var k := {}
				for x: Dictionary in sim.state.builds.values():
					if x.cid == cid: k[x.kind.left(3)] = k.get(x.kind.left(3), 0) + 1
				row += " | %d: %.1fk +%d/min $%d land%d %s" % [cid, o.worth / 1000.0, o.profit, o.cash, sim.claims_of(cid).size(), str(k).replace('"', "").replace(" ", "")]
			print(row)
			if opt.has("money"): print("   ", money)
			money = {}
			if opt.has("wants"): print("   wants ", (b if opt.get("who", "1") == "1" else sim.hid.brain[int(opt.who)]).wants)
	print("--- seed %s rivals %s" % [opt.seed, opt.rivals])
	var keys := first.keys()
	keys.sort_custom(func(x, y): return first[x] < first[y])
	print("firsts: ", ", ".join(keys.map(func(k): return "%s %s" % [k, _mmss(first[k])])))
	var gaps := [0, 0, 0]
	for x in buys:
		if x < 300: gaps[0] += 1
		elif x < 600: gaps[1] += 1
		elif x < 1200: gaps[2] += 1
	print("purchases 0-5min %d, 5-10 %d, 10-20 %d" % gaps)
	print("log: ", " / ".join(log))
	print("goal reached: ", wins, "  wrecked: ", wrecks, "  builds ", sim.state.builds.size())
	print("prices: ", ", ".join(Defs.GOODS.keys().map(func(g): return "%s %d/%d" % [g, sim.state.market[g].price, SimMarket.base(g)])))
	print("step avg %.3f ms, worst %.2f ms, over 16 ms: %d of %d" % [spent / 1000.0 / steps, worst / 1000.0, slow, steps])
	quit()


func _mmss(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]
