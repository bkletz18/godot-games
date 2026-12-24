extends SceneTree
## Plays exactly what the on-screen guide says, as someone new would: 10 s of reading and walking a step, then waiting for the money.
## A new game alone, as the title starts it: together, one company, one player. The first steps must end by handing over to the venture.
## godot --headless -s test/guide.gd     The longest wait for money is what to watch: over about 90 s it feels stuck. FAIL lines are what broke.
func best(cells: Array) -> Dictionary:
	var top := {}
	for h: Dictionary in cells:
		if not h.has("land") and (top.is_empty() or h.good > top.good): top = h
	return top
func _init() -> void:
	var worst := 0.0; var fails := 0
	for s in [5, 8, 11, 21, 33, 47]:
		var sim := Sim.new(s); sim.set_mode("together"); var ceo := "banker" if s == 8 else "mage"
		var a := sim.add_company("P", false, ceo); var me := sim.add_player(a, "P", ceo)       # a: the company, me: the player. Orders go by player
		var c: Dictionary = sim.state.companies[a]; var pause := 10.0; var log := []; var since := 0.0; var long := 0.0; var long_on := ""; var bad := []; var at := sim.hq_pos(a); var worth := {}; var last := {}
		while sim.state.t < 1500.0:
			sim.state.fighters[me] = {"x": at.x, "y": at.y, "dir": 0.0, "hp": 100.0, "max": 100.0, "down": false, "weapon": "pipe", "armor": "suit"}
			sim.step(1.0 / 30.0); sim.drain_events(); pause -= 1.0 / 30.0
			for fid: int in sim.state.foes.keys():
				if sim.state.foes[fid].kind != "warden": sim.foes.hurt(fid, 0.5, 0)       # a blow on the sleeping Warden would start the siege
			for m in [5, 10, 15, 20, 30]:
				if sim.state.t >= m * 60 - 1 and not worth.has(m): worth[m] = "%.1fk" % (c.worth / 1000.0)
			if pause > 0.0: continue
			pause = 1.0
			var k := Guide.look(sim.state, sim.world, a); var g := {}
			for id in Guide.STEPS:
				if not Guide.done(k, id): g = Guide.todo(k, id); break
			last = g
			if g.is_empty() or g.id == "boss": break
			if g.cost > c.cash: continue
			var r := ""
			match String(g.get("pick", g.id)):
				"hunt":                       # stands in for a player who needs a while for three crawlers
					c["hunts"] = 1; sim.pay(a, 120.0, "Pack beaten", true, at); pause = 40.0
				"claim": r = sim.command(me, "claim", {"cx": g.plot.x, "cy": g.plot.y})
				"tractor": r = sim.command(me, "machine", {})
				"skill": r = sim.command(me, "learn", {"id": "stamina"})
				"weapon":
					if g.cost == 0: continue
					r = sim.command(me, "gear", {"id": "sabre"})
				_:
					var cells: Array = Checks.help_cells(sim.state, sim.world, a, g.pick)
					if g.pick == "drill" and g.place.contains("iron"): cells = cells.filter(func(h): return not h.has("land") and Guide.under(k, h.x, h.y) == "iron_ore")
					elif g.pick == "drill" and g.place.contains("coal"): cells = cells.filter(func(h): return not h.has("land") and Guide.under(k, h.x, h.y) == "coal")
					var p := best(cells)
					r = "no spot" if p.is_empty() else sim.command(me, "build", {"kind": g.pick, "x": p.x, "y": p.y})
					if r == "" and g.pick == "field": at = (Vector2(p.x, p.y) + Vector2.ONE) * Defs.CELL
			if r != "":
				if not r in bad: bad.append(r + " on " + str(g.get("pick", g.id)))
				if bad.size() > 20: break
				continue
			var w: float = sim.state.t - since
			if w > long: long = w; long_on = str(g.get("pick", g.id))
			since = sim.state.t; log.append("%s %d:%02d" % [g.get("pick", g.id), int(since) / 60, int(since) % 60]); pause = 40.0 if g.id == "hunt" else (10.0 if g.get("pick", "") != "field" else 4.0)
		worst = maxf(worst, long)
		var hand: bool = last.get("venture", false) and String(last.get("text", "")).contains("Iron Hills") and String(last.get("in", "")).contains("Venture")
		if not hand: fails += 1; print("FAIL seed %d: the first steps do not end at the venture but at %s" % [s, last])
		if not bad.is_empty(): fails += 1; print("FAIL seed %d: an order the guide asked for was refused: %s" % [s, bad.slice(0, 3)])
		if sim.state.anger > 0.0 or not sim.state.get("siege", {}).is_empty(): fails += 1; print("FAIL seed %d: anger %s, siege %s" % [s, sim.state.anger, sim.state.get("siege", {}).keys()])
		print("seed %d  %s\n      longest wait %d s (%s), worth %s, end %d:%02d profit %d%s" % [s, ", ".join(log), long, long_on, worth, int(sim.state.t) / 60, int(sim.state.t) % 60, c.profit, "" if bad.is_empty() else "  REFUSED " + str(bad.slice(0, 3))])
	print("worst wait ", int(worst), " s")
	print("guide: ", "flows to the venture on every seed" if fails == 0 else "%d FAIL" % fails)
	quit(1 if fails > 0 else 0)
