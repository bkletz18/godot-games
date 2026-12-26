extends Node
## Pictures of the goal card in a real game alone: the first second (no mark lit), the last step ("Build a second generator", eight marks lit),
## and the moment after it (the tutorial is over, the hills line says to place the free factory). Money is handed over so it takes a minute.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1600x900 --fixed-fps 60 res://test/guide_card.tscn -- <folder for pictures>
var main
var out := ""
var bad := 0


func wait(t: float) -> void:
	for i in roundi(t * 60.0):
		await get_tree().process_frame


func check(ok: bool, what: String) -> void:
	print("ok   " if ok else "FAIL ", what)
	bad += 0 if ok else 1


func shot(name: String) -> void:
	if out == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])


func best(cells: Array) -> Dictionary:
	var top := {}
	for h: Dictionary in cells:
		if not h.has("land") and (top.is_empty() or h.good > top.good):
			top = h
	return top


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else ""
	Session.folder = "user://test-sim/"       # never the player's own save
	DirAccess.make_dir_recursive_absolute(Session.folder)
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await wait(0.4)
	var S: Session = main.session
	main._on_menu("solo", {"name": "Test & Sons", "me": "Dana", "ceo": "mage", "klass": "blade", "seed": 5})
	await wait(2.5)
	var sim: Sim = S.sim
	var st: Dictionary = S.state
	var pid: int = S.my_pid
	var cid: int = S.my_cid
	var goals: UiGoals = main.ui.goals
	check(goals.active() and goals.now().get("id", "") == "farm" and goals.done.is_empty() and goals.list.size() == 9, "the first second: the farm step, no mark lit (%s)" % [goals.done.keys()])
	await shot("1_start")
	var c: Dictionary = st.companies[cid]
	var seen := []
	S.events.connect(func(list: Array) -> void: seen.append_array(list.filter(func(e: Dictionary) -> bool: return e.kind == "guide")))
	for turn in 60:                           # what the card says, done at once with borrowed money
		c.cash = maxf(c.cash, 6000.0)
		var k := Guide.look(st, sim.world, cid)
		var g := {}
		for id in Guide.steps(st):
			if not Guide.done(k, id):
				g = Guide.todo(k, id)
				break
		if g.is_empty() or g.id == "power":
			break
		match String(g.get("pick", g.id)):
			"hunt": c["hunts"] = 1
			"claim": sim.command(pid, "claim", {"cx": g.plot.x, "cy": g.plot.y})
			"tractor": sim.command(pid, "machine", {})
			"skill":
				var p: Dictionary = sim.state.players[pid]
				p.points = maxi(1, int(p.points))
				sim.command(pid, "learn", {"id": Gear.klass_of(p) + "_v1"})
			"weapon":
				c.stock["steel"] = 20
				sim.command(pid, "gear", {"id": "sabre"})
			_:
				var cells: Array = Checks.help_cells(st, sim.world, cid, g.pick)
				if g.pick == "drill" and g.place.contains("iron"):
					cells = cells.filter(func(h: Dictionary) -> bool: return not h.has("land") and Guide.under(k, h.x, h.y) == "iron_ore")
				elif g.pick == "drill" and g.place.contains("coal"):
					cells = cells.filter(func(h: Dictionary) -> bool: return not h.has("land") and Guide.under(k, h.x, h.y) == "coal")
				var p := best(cells)
				if not p.is_empty():
					sim.command(pid, "build", {"kind": g.pick, "x": p.x, "y": p.y})
		await wait(0.1)
	await wait(1.5)
	if int(c.pow_made) - int(c.pow_used) >= Guide.spare_power():      # this seed has power to spare: use it up so the last step shows
		var p := best(Checks.help_cells(st, sim.world, cid, "kitchen"))
		sim.command(pid, "build", {"kind": "kitchen", "x": p.x, "y": p.y})
		await wait(1.5)
	check(goals.active() and goals.now().get("id", "") == "power" and goals.done.size() == 8 and not st.guide_done, "the last step is the generator, eight marks lit: %s, %s" % [goals.now().get("text", ""), goals.done.keys()])
	await shot("2_generator_step")
	var p2 := best(Checks.help_cells(st, sim.world, cid, "generator"))
	var built := 0
	while not st.guide_done and built < 3:
		p2 = best(Checks.help_cells(st, sim.world, cid, "generator"))
		sim.command(pid, "build", {"kind": "generator", "x": p2.x, "y": p2.y})
		built += 1
		await wait(1.6)
	check(st.guide_done and Sim.Crew.has_free(st, cid, "factory") and not goals.active(), "then the tutorial is over and a factory is free (%d generator%s built)" % [built, "" if built == 1 else "s"])
	check(seen.size() == 1 and seen[0].gift, "told once: %s" % [seen.map(func(e: Dictionary) -> String: return e.text)])
	await wait(0.6)
	await shot("3_tutorial_done")
	main.ui.open("build")
	await wait(0.5)
	main.ui._panels["build"].tab = "make"
	main.ui._dirty = true
	await wait(0.8)
	check(Checks.build_cost(st, cid, "factory") == 0, "the factory costs nothing now")
	await shot("4_build_menu_free_factory")
	print("guide_card: ", "all fine" if bad == 0 else "%d FAIL" % bad)
	S._practice = true                        # and leave nothing behind
	get_tree().quit(bad)
