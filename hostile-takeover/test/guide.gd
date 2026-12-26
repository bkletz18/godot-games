extends SceneTree
## Plays exactly what the screen says, as someone new would: 10 s of reading and walking a step, then waiting for the money.
## A new game alone, as the title starts it: together, one company, one player. First the goal card (ui/guide.gd) to the end of the tutorial,
## then the hills line (factory, the ore depot, camp, mortar) until the first siege can be started from the lair.
## godot --headless -s test/guide.gd        (add  -- old  to play the rules from before 5.2: factory paid for, shells and kit as steps of their own)
## What to watch: the longest wait between two steps (MOST_WAIT: under 2 minutes), and power made against power used at the end.
## Before 5.2, with -- old on the commit before: the same script waited 330 to 390 s for the $2,900 factory and ended with 18 power used of 16 made.
const MOST_WAIT := 120.0
const WALK := 7.0                     # metres a second from headquarters to the hills (5.6 walking, 9.2 running when nothing is near)
const SEEDS := [5, 8, 11, 21, 33, 47]


func best(cells: Array) -> Dictionary:
	var top := {}
	for h: Dictionary in cells:
		if not h.has("land") and (top.is_empty() or h.good > top.good): top = h
	return top


## The next step for the hills, worked out here from what stands (so the test does not lean on the code it checks).
func hill_step(sim: Sim, cid: int, old: bool) -> String:
	var has := {}
	for b: Dictionary in sim.state.builds.values():
		if b.cid == cid: has[b.kind] = b
	var c: Dictionary = sim.state.companies[cid]
	if not has.has("factory"): return "factory"
	if old:
		var kits := 0
		for g: String in c.stock:
			kits += int(c.stock[g]) if g.begins_with("k_") else 0
		if int(c.stock.get("shell", 0)) < 4 and not has.has("camp"): return "shells"
		if kits == 0 and not has.has("camp"): return "kit"
	if not has.has("camp"): return "depot" if sim.state.bases.get("depot", {}).get("held", "") == "them" else "camp"      # 5.12: the camp waits for the ore depot
	if not has.has("mortar"): return "mortar"
	var files: Dictionary = sim.state.get("files", {})      # three company files open the lair
	return "files" if not files.is_empty() and not files.free and files.found.size() < 3 else "start"


func _init() -> void:
	var old := "old" in OS.get_cmdline_user_args()
	var worst := 0.0; var fails := 0; var table := []
	# the row of marks: nothing is lit at the start, although "you have no skill point to spend" counts as done
	var first := Sim.new(5); first.set_mode("together"); var fc := first.add_company("P", false, "mage"); first.add_player(fc, "P", "mage")
	if not old:
		var k0 := Guide.look(first.state, first.world, fc); var raw := {}
		for id in Guide.steps(first.state):
			if Guide.done(k0, id): raw[id] = true
		var lit := Guide.lit(raw, Guide.steps(first.state))
		print("marks at the start: done by the rules %s, lit on the row %s" % [raw.keys(), lit.keys()])
		if lit.size() != 0 or not raw.has("skill"): fails += 1; print("FAIL the row of marks does not start empty: %s" % [lit.keys()])
		if Guide.lit({"farm": true, "fields": true, "drill": true, "skill": true}, Guide.steps(first.state)).keys() != ["farm", "fields"]: fails += 1; print("FAIL the row of marks does not fill from the left only")
		if Guide.steps(first.state).size() != 9 or Guide.steps(first.state)[-1] != "power" or Guide.STEPS[-1] != "boss": fails += 1; print("FAIL the steps: together ends with the generator, versus with the boss")
	if not old:                       # while the refinery waits for cash: the skill point, then the class page, then nothing more
		var km := Guide.look(first.state, first.world, fc, 1); var saving := {"id": "refinery", "cost": 9e9, "nav": "build"}
		first.state.players[1]["points"] = 1; first.state.players[1]["skills"] = {}; var m1 := Guide.meanwhile(km, saving)
		first.state.players[1]["points"] = 0; first.state.players[1]["klass"] = "gun"; var m2 := Guide.meanwhile(km, saving)
		km["seen_class"] = true
		if m1.get("id") != "skill" or m2.get("id") != "look" or not Guide.meanwhile(km, saving).is_empty() or not Guide.meanwhile(km, {"id": "refinery", "cost": 0, "nav": "build"}).is_empty(): fails += 1; print("FAIL what to do while the refinery waits: %s, %s" % [m1, m2])
	for s in SEEDS:
		var sim := Sim.new(s); sim.set_mode("together"); var ceo := "banker" if s == 8 else "mage"
		var klass: String = "" if old else ["blade", "gun", "blast"][SEEDS.find(s) % 3]      # 5.7: the class picked on the title page
		var a := sim.add_company("P", false, ceo); var me := sim.add_player(a, "P", ceo, klass)       # a: the company, me: the player. Orders go by player
		var laters := []; var klass_steps := []; var klass_t := -1.0
		var c: Dictionary = sim.state.companies[a]; var pause := 10.0; var log := []; var since := 0.0; var long := 0.0; var long_on := ""; var bad := []; var at := sim.hq_pos(a); var worth := {}
		var waits := []; var taught := -1.0; var ready := -1.0; var free_ok := false; var events := []; var done_early := false; var hills := false; var kit_set := false; var depots := 0
		while sim.state.t < 1800.0:
			sim.state.fighters[me] = {"x": at.x, "y": at.y, "dir": 0.0, "hp": 100.0, "max": 100.0, "down": false, "weapon": "pipe", "armor": "suit"}
			sim.step(1.0 / 30.0); events.append_array(sim.drain_events().filter(func(e): return e.kind in ["guide", "spend", "siege"])); pause -= 1.0 / 30.0
			for fid: int in sim.state.foes.keys():
				if sim.state.foes[fid].kind != "warden": sim.foes.hurt(fid, 0.5, 0)       # a blow on the sleeping Warden would start the siege
			for m in [5, 10, 15, 20, 30]:
				if sim.state.t >= m * 60 - 1 and not worth.has(m): worth[m] = "%.1fk" % (c.worth / 1000.0)
			if pause > 0.0: continue
			pause = 1.0
			var k := Guide.look(sim.state, sim.world, a); var g := {}
			if not hills:
				for id in (Guide.STEPS if old else Guide.steps(sim.state)):
					if not Guide.done(k, id): g = Guide.todo(k, id); break
				if not old and sim.state.guide_done and not g.is_empty(): done_early = true
				if g.is_empty() or g.id == "boss":
					if not old and not sim.state.get("guide_done", false): continue      # the rules look once a second
					hills = true; taught = sim.state.t
					log.append("TUTORIAL DONE %d:%02d ($%d in the bank)" % [int(taught) / 60, int(taught) % 60, c.cash])
			var r := ""; var what := ""
			if hills:
				what = hill_step(sim, a, old)
				if not old and what != SimSiege.step_id(sim.state, a): bad.append("the rules name another step: %s, not %s" % [SimSiege.step_id(sim.state, a), what])
				var ks := Guide.klass_step(sim.state, me) if what != "factory" else {}      # 5.7: after the free factory, one class item is made and taken
				var later := Guide.later_step(sim.state, sim.world, a) if what != "factory" and not old and at.distance_to(sim.hq_pos(a)) < 40.0 else {}      # the tower and the tractor, once there is cash
				if not later.is_empty() and (ks.is_empty() or ks.fix == "wait"):
					var lw := String(later.get("pick", later.id))
					if lw == "tractor": r = sim.command(me, "machine", {})
					else:
						var lp := best(Checks.help_cells(sim.state, sim.world, a, lw))
						r = "no spot" if lp.is_empty() else sim.command(me, "build", {"kind": lw, "x": lp.x, "y": lp.y})
					if r != "": bad.append(r + " on " + lw); continue
					laters.append(lw); waits.append(roundi(sim.state.t - since)); long_on = lw if sim.state.t - since > long else long_on; long = maxf(long, sim.state.t - since)
					since = sim.state.t; log.append("%s %d:%02d" % [lw, int(since) / 60, int(since) % 60]); pause = 5.0
					continue
				if not ks.is_empty():
					if klass_t < 0.0: klass_t = sim.state.t
					if not ks.text in klass_steps: klass_steps.append(ks.text)
					match String(ks.fix):
						"wait": continue
						"take":
							if at.distance_to(sim.hq_pos(a)) > 8.0:
								pause = at.distance_to(sim.hq_pos(a)) / WALK; at = sim.hq_pos(a) + Vector2(3, 3); continue
							r = sim.command(me, "kit_take", {"id": ks.item}); what = "class item taken"
						_:
							r = sim.command(me, "klass_make", {}); what = "class item ordered"
					if r != "": bad.append(r + " on " + what); continue
					var w0: float = sim.state.t - since
					waits.append(roundi(w0))
					if w0 > long: long = w0; long_on = what
					since = sim.state.t; log.append("%s %d:%02d" % [what, int(since) / 60, int(since) % 60]); pause = 5.0
					continue
				match what:
					"factory":
						var cost := Checks.build_cost(sim.state, a, "factory")
						if not old and cost != 0: bad.append("the factory is not free: $%d" % cost)
						if cost > c.cash: continue
						var cash: float = c.cash
						var p := best(Checks.help_cells(sim.state, sim.world, a, "factory"))
						r = "no spot" if p.is_empty() else sim.command(me, "build", {"kind": "factory", "x": p.x, "y": p.y})
						if r == "" and not old:
							var b: Dictionary = sim.state.builds[sim.build_at(p.x, p.y)]
							free_ok = c.cash >= cash and b.make == "shell" and Checks.build_cost(sim.state, a, "factory") == 2900
					"shells", "kit":              # old rules only: set the factory, then wait for the goods
						if what == "kit" and kit_set or what == "shells" and c.stock.get("shell", 0) > 0: continue
						for bid: int in sim.state.builds:
							if sim.state.builds[bid].kind == "factory": r = sim.command(me, "make", {"bid": bid, "good": "shell" if what == "shells" else "k_edge"})
						kit_set = what == "kit"
						if what == "shells" and c.stock.get("shell", 0) < 4 or what == "kit": continue
					"depot":                      # 5.12: walk there and take it. The raid itself is test/raid_wins.gd: here it counts as won on arrival
						var mid := Sim.Raid.middle(sim.state); var gate := Sim.Raid.spot(Sim.Raid.base(sim.state), Sim.Raid.GATE) + Sim.Raid.out_way(Sim.Raid.base(sim.state)) * 6.0
						if not SimSiege.next_step(sim.state, a).contains("ore depot"): bad.append("the hills line does not name the depot: " + SimSiege.next_step(sim.state, a))
						if best(Checks.help_cells(sim.state, sim.world, a, "camp")).size() != 0: bad.append("a camp could be set before the depot is taken")
						if at.distance_to(gate) > 4.0:
							pause = at.distance_to(gate) / WALK; at = gate; continue
						Sim.Raid.take(sim); depots += 1
						sim.state.files.free = false; Sim.Files.find(sim, "vault", me, at); Sim.Files.find(sim, "box", me, at)      # what a raid by hand brings home
						if best(Checks.help_cells(sim.state, sim.world, a, "camp")).is_empty(): bad.append("no room for a camp at the depot, %s" % mid)
					"camp", "mortar":
						if Defs.BUILDS[what].cost > c.cash: continue
						var p := best(Checks.help_cells(sim.state, sim.world, a, what))
						if what == "camp" and not p.is_empty() and at.distance_to(Vector2(p.x + 1, p.y + 1) * Defs.CELL) > 30.0:
							var to := Vector2(p.x + 1, p.y + 1) * Defs.CELL       # the walk from headquarters into the hills
							pause = at.distance_to(to) / WALK; at = to; continue
						r = "no spot" if p.is_empty() else sim.command(me, "build", {"kind": what, "x": p.x, "y": p.y})
					"files":                      # the third file: the walk to the nearest nest, and 45 s for the fight (test/files_time.gd)
						if not SimSiege.next_step(sim.state, a).contains("company file"): bad.append("the hills line does not name the files: " + SimSiege.next_step(sim.state, a))
						var spot := Sim.Files.nearest(sim.state, a, at)
						if spot.is_empty(): bad.append("no place to look for a file"); continue
						if at.distance_to(spot.at) > 3.0:
							pause = at.distance_to(spot.at) / WALK + 45.0; at = spot.at; continue
						for id: int in sim.state.nests:
							if at.distance_to(Vector2(sim.state.nests[id].x, sim.state.nests[id].y)) < 3.0: SimNests.hurt(sim, id, 9999.0, me, "melee")
					"start":
						at = World.lair("hills") + Vector2(8, 0)
						sim.state.fighters[me].x = at.x; sim.state.fighters[me].y = at.y
						r = SimSiege.can_start(sim.state, me)
						if r == "": ready = sim.state.t
			else:
				if g.cost > c.cash: continue
				what = String(g.get("pick", g.id))
				match what:
					"hunt":                       # stands in for a player who needs a while for three crawlers
						c["hunts"] = 1; sim.pay(a, 120.0, "Pack beaten", true, at); pause = 40.0
					"claim": r = sim.command(me, "claim", {"cx": g.plot.x, "cy": g.plot.y})
					"tractor": r = sim.command(me, "machine", {})
					"skill": r = sim.command(me, "learn", {"id": Gear.klass_of(sim.state.players[me]) + "_v1"})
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
				if not r in bad: bad.append(r + " on " + what)
				if bad.size() > 20: break
				continue
			var w: float = sim.state.t - since
			waits.append(roundi(w))
			if w > long: long = w; long_on = what
			since = sim.state.t; log.append("%s %d:%02d" % [what, int(since) / 60, int(since) % 60]); pause = 40.0 if what == "hunt" else (10.0 if what != "field" else 4.0)
			if what == "start": break
		worst = maxf(worst, long)
		var gifts: Array = events.filter(func(e): return e.kind == "guide")
		if ready < 0.0: fails += 1; print("FAIL seed %d: the first siege never became possible (last step %s)" % [s, log[-1] if not log.is_empty() else "none"])
		if not bad.is_empty(): fails += 1; print("FAIL seed %d: an order the screen asked for was refused: %s" % [s, bad.slice(0, 3)])
		if sim.state.anger > 0.0 or not sim.state.get("siege", {}).is_empty(): fails += 1; print("FAIL seed %d: anger %s, siege %s" % [s, sim.state.anger, sim.state.get("siege", {}).keys()])
		if not old:
			if long >= MOST_WAIT: fails += 1; print("FAIL seed %d: a wait of %d s (%s), over %d" % [s, long, long_on, MOST_WAIT])
			if not free_ok: fails += 1; print("FAIL seed %d: the free factory was not free, not on shells, or the next one is not $2,900" % s)
			if done_early: fails += 1; print("FAIL seed %d: guide_done was set while steps were still open" % s)
			if gifts.size() != 1 or not gifts[0].gift or not String(gifts[0].text).contains("free factory"): fails += 1; print("FAIL seed %d: the end of the tutorial was not told once, with the gift: %s" % [s, gifts])
			if int(c.pow_made) < int(c.pow_used): fails += 1; print("FAIL seed %d: power made %d does not cover power used %d" % [s, c.pow_made, c.pow_used])
			if not "tower" in laters or not "tractor" in laters: fails += 1; print("FAIL seed %d: the tower and the tractor were not asked for after the factory: %s" % [s, laters])
			if depots != 1: fails += 1; print("FAIL seed %d: the way to the first siege did not lead over the ore depot (%d)" % [s, depots])
			var camp: Dictionary = sim.state.builds.get(Checks.camp_bid(sim.state, a), {})
			if camp.is_empty() or int(camp.store.get("shell", 0)) < 1: fails += 1; print("FAIL seed %d: the first camp has no shells for the mortar: %s" % [s, camp.get("store", {})])
			if not events.any(func(e): return e.kind == "spend"): fails += 1; print("FAIL seed %d: no purchase was ever announced" % s)
			var mine := Gear.standing(sim.state.players[me])
			if klass_steps.size() < 2 or int(mine.n) < Guide.KLASS_STEP_ITEMS or not Guide.klass_step(sim.state, me).is_empty():
				fails += 1; print("FAIL seed %d (%s): the class step was not shown, made and taken: %s, %d items" % [s, klass, klass_steps, int(mine.n)])
			else: print("      class step (%s): %s, carried %s" % [mine.title, klass_steps, sim.state.players[me].kit])
		table.append("seed %2d  tutorial done %d:%02d, siege possible %d:%02d, longest wait %3d s (%s), power %d made / %d used" % [s, int(taught) / 60, int(taught) % 60, int(ready) / 60, int(ready) % 60, long, long_on, c.pow_made, c.pow_used])
		print("seed %d  %s\n      waits between steps (s): %s\n      longest wait %d s (%s), worth %s, end %d:%02d steady income %d a minute, power %d made / %d used%s" % [s, ", ".join(log), waits, long, long_on, worth, int(sim.state.t) / 60, int(sim.state.t) % 60, c.get("steady", c.profit), c.pow_made, c.pow_used, "" if bad.is_empty() else "  REFUSED " + str(bad.slice(0, 3))])
	print("\n".join(table))
	print("worst wait ", int(worst), " s", "" if old else " (must stay under %d)" % MOST_WAIT)
	print("guide: ", ("flows from the first farm to the first siege on every seed" if fails == 0 else "%d FAIL" % fails) if not old else "old rules, nothing checked")
	quit(1 if fails > 0 else 0)
