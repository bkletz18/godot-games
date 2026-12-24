extends SceneTree
## The big map, the small one and the pointers, with what they should do checked with a real mouse. Needs a window:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 -s test/ui_map.gd -- outdir [pics]
var sim: Sim
var ui: UiRoot
var out := "/tmp/w_map_out/"
var bad := 0


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":       # no pointer to move and no clipboard there: it used to hang half way instead of saying so
		print("FAIL this test needs a window. Run it under xvfb-run, as the first lines of the file say")
		quit(2)
		return
	create_timer(170.0).timeout.connect(func() -> void:       # a broken step must end the run, not hang it
		print("FAIL ran out of time: a step above never came back")
		quit(3))
	_go()


func ok(yes: bool, what: String) -> void:
	print("ok   " if yes else "FAIL ", what)
	bad += 0 if yes else 1


func shot(name_: String) -> void:
	for i in 4:
		await process_frame
	await create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out + name_ + ".jpg", 0.92)


func click(at: Vector2, button := MOUSE_BUTTON_LEFT, to := Vector2.INF) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = at
	root.push_input(mv, true)
	for down: bool in [true, false]:
		if not down and to != Vector2.INF:      # a drag, in a few steps like a hand
			for i in 5:
				var m := InputEventMouseMotion.new()
				m.position = at.lerp(to, (i + 1) / 5.0)
				m.relative = (to - at) / 5.0
				m.button_mask = MOUSE_BUTTON_MASK_LEFT
				root.push_input(m, true)
			at = to
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.position = at
		root.push_input(e, true)
		await process_frame


func press(action: String) -> void:
	for down: bool in [true, false]:
		var e: InputEventKey = InputMap.action_get_events(action)[0].duplicate()
		e.pressed = down
		root.push_input(e, true)
		await process_frame


## Seen: everything within a few plots of a spot.
func see(at: Vector2i, r: int) -> void:
	var s: PackedByteArray = sim.state.seen[1]
	for y in range(maxi(0, at.y - r), mini(Defs.CLAIMS.y, at.y + r + 1)):
		for x in range(maxi(0, at.x - r), mini(Defs.CLAIMS.x, at.x + r + 1)):
			if Vector2(x - at.x, y - at.y).length() < r + 0.5:
				s[y * Defs.CLAIMS.x + x] = 1
	sim.state.seen[1] = s


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0] + "/"
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	Settings.reset_keys()
	Settings.put("ui_scale", 1.0)
	Settings.put("minimap", true)
	sim = Sim.new(7)
	sim.add_company("Grindstone Global Mining", false, "banker")
	for n: String in ["Limitless Holdings", "Apex Extraction", "Good Neighbor Oil"]:
		sim.add_company(n, true, "engineer")
	sim.add_company("Friendly Fire Ltd", false, "mage")
	for i in 900:
		sim.step(1.0 / 30.0)
	sim.drain_events()
	var s := sim.state
	var c: Dictionary = s.companies[1]
	var home := Defs.HQ_CLAIMS[0]
	for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 1), Vector2i(2, 0)]:
		c.cash = 90000.0
		sim.command(1, "claim", {"cx": home.x + d.x, "cy": home.y + d.y})
	for kind: String in ["generator", "farm", "field", "field", "drill", "drill", "refinery", "tower", "warehouse", "kitchen", "fence"]:
		c.cash = 60000.0
		var best := {}
		for h: Dictionary in Checks.help_cells(s, sim.world, 1, kind):
			if not h.has("land") and (best.is_empty() or h.good > best.good):
				best = h
		if not best.is_empty():
			sim.command(1, "build", {"kind": kind, "x": best.x, "y": best.y, "good": "wheat"})
	c.cash = 5160.0
	# made up: what the walk to the hills showed, and what lives there
	var all := PackedByteArray()
	all.resize(Defs.CLAIMS.x * Defs.CLAIMS.y)
	s["seen"] = {1: all}
	see(home, 3)
	for x in range(2, 20):
		see(Vector2i(x, 4), 2)
	see(Vector2i(17, 4), 4)
	s["nests"] = {1: {"x": 300.0, "y": 60.0, "hp": 400.0, "max": 400.0, "tier": 1, "left": 5}, 2: {"x": 268.0, "y": 92.0, "hp": 300.0, "max": 400.0, "tier": 2, "left": 3}, 3: {"x": 350.0, "y": 20.0, "hp": 400.0, "max": 400.0, "tier": 2, "left": 3}, 4: {"x": 240.0, "y": 60.0, "hp": 0.0, "max": 400.0, "tier": 1, "left": 0, "again": 900.0}}
	s.hunt[1] = {"x": 62.0, "y": 50.0, "left": 3, "all": 3, "pay": 90.0, "ends": s.t + 200.0}
	s.graves[1] = {"x": 118.0, "y": 60.0, "cash": 420.0, "t": s.t}
	var net := {"x": 40.0, "y": 44.0, "dir": 0.4, "hp": 71.0, "max": 120.0, "sta": 64.0, "max_sta": 124.0, "mana": 33.0, "max_mana": 100.0, "flasks": 2, "act": "idle", "act_t": 0.0, "combo": 0, "down": false,
		"weapon": "sabre", "armor": "vest", "gun": "pistol", "mag": 5, "mag_max": 8, "reload": 0.0, "ult": 62.0, "shield": 0.0, "spells": ["bolt", "frost", "chain", "heal"], "lock": 0}
	s.fighters[1] = net
	s.fighters[5] = {"x": 140.0, "y": 40.0, "dir": 2.0, "hp": 90.0, "max": 100.0, "down": false}
	var back := TextureRect.new()
	back.texture = load("res://assets/art/title.png")
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(back)
	ui = UiRoot.new()
	ui.send = func(what: String, args: Dictionary) -> void: ui.show_reply(sim.command(1, what, args))
	root.add_child(ui)
	ui.setup(1)
	ui.show_state(s)
	ui.show_fighter(net)
	var worst := 0.0                      # how long the land takes to read, a few rows a frame
	var sum := 0.0
	while not ui.land.done:
		var t := Time.get_ticks_usec()
		ui.land.follow(ui)
		var ms := (Time.get_ticks_usec() - t) / 1000.0
		worst = maxf(worst, ms)
		sum += ms
	print("reading the land: %.0f ms in all, %.1f ms at most in one go" % [sum, worst])
	await shot("mini")
	var f1 := Engine.get_process_frames()
	await create_timer(2.0).timeout
	print("map closed: %.0f frames a second" % ((Engine.get_process_frames() - f1) / 2.0))
	await press("map")
	ok(ui.map_open() and ui.panel_open() and ui.mouse_over_ui(), "%s opens the map" % UiSkin.key("map"))
	ok(not ui._mini.visible, "the small map leaves")
	await shot("map_open")
	var f0 := Engine.get_process_frames()
	await create_timer(2.0).timeout
	print("map open: %.0f frames a second" % ((Engine.get_process_frames() - f0) / 2.0))
	var m := ui._map
	var k0 := m.k
	var under := m.cell(Vector2(500, 300))
	m.zoom_by(1.2, Vector2(500, 300))
	ok(m.k > k0 and m.cell(Vector2(500, 300)).distance_to(under) < 0.01, "zoom keeps the spot under the mouse")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	wheel.position = Vector2(500, 300)
	k0 = m.k
	root.push_input(wheel, true)
	await process_frame
	ok(m.k < k0, "the wheel zooms")
	m.k = 12.0
	m._to_me()
	var mid := m.mid
	await click(m.size * 0.5, MOUSE_BUTTON_LEFT, m.size * 0.5 + Vector2(-120, 0))
	ok(absf(m.mid.x - mid.x - 10.0) < 0.2 and ui.mark == null, "drag moves the map and sets no marker (%.2f cells)" % (m.mid.x - mid.x))
	await shot("map_near")
	m._to_me()
	m.k = 26.0
	m._to_me()
	await shot("map_most")
	m._whole()
	await shot("map_all")
	var spot := m.pixel(Vector2(130, 30)) + m.position
	await click(spot)
	ok(ui.mark is Vector2 and (ui.mark as Vector2).distance_to(Vector2(260, 60)) < 4.0, "a click sets the marker %s" % [ui.mark])
	await click(m.pixel(Vector2(ui.mark) / Defs.CELL) + m.position - Vector2(0, 12))
	ok(ui.mark == null, "a click on the marker takes it away")
	await click(m.pixel(Vector2(150, 30)) + m.position)
	ok(ui.mark_name == "Creature nest", "a click near a nest marks the nest: '%s'" % ui.mark_name)
	ui.set_mark(null)
	if not ui.facts.regions().is_empty():
		await click(m.pixel(Vector2(48, 108)) + m.position)
		ok(ui.mark == null and ui._toast.get_child_count() > 0, "a closed region can't be marked, and it says so")
	for z: Array in [["free", Vector2(36, 12)], ["mine", Vector2(12, 20)], ["fog", Vector2(180, 68)], ["closed", Vector2(240, 30)], ["portal", Vector2(44, 34)]]:
		var mv := InputEventMouseMotion.new()
		mv.position = m.pixel(z[1]) + m.position
		root.push_input(mv, true)
		root.warp_mouse(mv.position)
		await create_timer(0.3).timeout
		print("     %s: %s | %s | %s" % [z[0], m._info_t.text, m._info_a.text, m._info_b.text.replace("\n", " / ")])
	ui.set_mark(Vector2(260, 60))
	m.k = 5.0
	m.mid = Vector2(110, 40)
	m._view()
	net.hp = 60.0
	await shot("map_mark")
	await click(Vector2(600, 300), MOUSE_BUTTON_RIGHT)
	ok(not ui.map_open(), "right click closes it")
	ok(not m.is_processing(), "closed, it does nothing")
	await shot("mark_mini")
	await press("map")
	await press("market")
	ok(not ui.map_open() and ui._panels["market"].visible, "another menu takes its place")
	await press("map")
	ok(ui.map_open() and not ui._panels["market"].visible, "and the other way round")
	await press("close")
	ok(not ui.map_open() and not ui._menu.visible, "Esc closes it, not the game")
	# walking east
	net.x = 150.0
	net.y = 60.0
	await create_timer(0.5).timeout
	net.x = 262.0
	net.y = 61.0
	await create_timer(2.2).timeout
	ok(ui.mark == null, "you reached the marker, so it goes")
	ok(ui._hud._place != "", "the new region says its name: %s" % ui._hud._place)
	await shot("place")
	ui.open("build", "land")
	await shot("land_tab")
	print("     ", ui.rules.plot_prices())
	while ui.panel_open():
		ui.right_click()
	ui.pick_build("claim")
	await shot("place_claim")
	print("     outpost ", ui.rules.outpost())
	ui.stop_building()
	Settings.put("minimap", false)
	await create_timer(0.3).timeout
	ok(not ui._mini.visible, "the small map can be switched off")
	Settings.put("minimap", true)
	Settings.put("ui_scale", 1.5)
	ui.apply_scale()
	await create_timer(0.4).timeout
	await shot("big_mini")
	ui.open_map()
	await shot("big_map")
	ui.close_map()
	Settings.put("ui_scale", 1.0)
	ui.apply_scale()
	_times()
	print("problems: ", bad)
	quit(bad)


## What each thing costs, in milliseconds.
func _times() -> void:
	var r := ui.rules
	var list := {"my_land, something changed": func() -> void:
			r._land_key = -1
			r.my_land(),
		"my_land, nothing changed": func() -> void: r.my_land(),
		"plot_prices, a plot changed": func() -> void:
			r._prices_key = -1
			r.plot_prices(),
		"plot_prices, nothing changed": func() -> void: r.plot_prices(),
		"the guide's step": func() -> void:
			ui.goals._wait = 0
			ui.goals.tick(),
		"plots of the map": func() -> void:
			ui.land._plots_key = -1
			ui.land._plots(ui),
		"small map, 5 a second": func() -> void: ui._mini.slow(),
		"map: closed": func() -> void: ui.land.follow(ui)}
	for n: String in list:
		var t := Time.get_ticks_usec()
		for i in 10:
			list[n].call()
		print("%7.3f ms  %s" % [(Time.get_ticks_usec() - t) / 10000.0, n])
