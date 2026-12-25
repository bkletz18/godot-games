extends SceneTree
## The gunner's big map with called shots: the signs, the reach, and one click on a call that fires (5.14). Draws only the menus, so it is quick. Needs a window:
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1600x900 -s test/calls_map.gd -- outdir

const Raid := preload("res://sim/raid.gd")
var out := "/tmp/calls_map/"
var bad := 0
var sim: Sim
var ui: UiRoot


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		print("FAIL this test needs a window")
		quit(2)
		return
	create_timer(170.0).timeout.connect(func() -> void:
		print("FAIL ran out of time")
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
	root.get_texture().get_image().save_png(out + name_ + ".png")


func point(at: Vector2) -> void:
	Input.warp_mouse(at)
	await process_frame
	await process_frame
	var is_at := root.get_mouse_position()      # the menu size stretches the window: warp in its own pixels
	if is_at.distance_to(at) > 2.0 and is_at.x > 1.0:
		Input.warp_mouse(at * (at.x / is_at.x))
		await process_frame
	var mv := InputEventMouseMotion.new()
	mv.position = at
	root.push_input(mv, true)
	await process_frame


func click(at: Vector2) -> void:
	await point(at)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		root.push_input(e, true)
		await process_frame


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0] + "/"
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	Settings.put("ui_scale", 1.0)
	sim = Sim.new(7)
	sim.set_mode("together")
	var cid := sim.add_company("Acme", false, "")
	var ann := sim.add_player(cid, "Ann", "", "blade")
	var bo := sim.add_player(cid, "Bo", "", "gun")
	var cy := sim.add_player(cid, "Cy", "", "blast")
	sim.state.companies[cid].stock["shell"] = 40
	sim.state["guide_done"] = true
	for i in 9:
		sim.step(1.0 / 30.0)
	var b := Raid.base(sim.state)
	var before := Raid.spot(b, Vector2(6, 9)) + Raid.out_way(b) * 34.0
	var home := sim.hq_pos(cid) + Vector2(0, 4)
	for e: Array in [[ann, home], [bo, before], [cy, before + Vector2(5, 0)]]:
		sim.state.fighters[e[0]] = {"x": e[1].x, "y": e[1].y, "dir": 0.0, "hp": 100.0, "max": 100.0, "sta": 100.0, "max_sta": 100.0, "mana": 0.0, "max_mana": 100.0, "flasks": 3, "act": "idle", "act_t": 0.0, "combo": 0, "down": false,
			"weapon": "sabre", "armor": "vest", "gun": "", "mag": 0, "mag_max": 0, "reload": 0.0, "ult": 0.0, "shield": 0.0, "spells": [], "lock": 0}
	for i in 90:
		sim.step(1.0 / 30.0)
	ui = UiRoot.new()
	ui.send = func(what: String, args: Dictionary) -> void: ui.show_reply(sim.command(ann, what, args))
	root.add_child(ui)
	ui.setup(ann, cid)
	ui.show_state(sim.state)
	ui.show_fighter(sim.state.fighters[ann])
	while not ui.land.done:
		ui.land.follow(ui)
	sim.drain_events()
	ok(sim.command(bo, "call", {"at": Raid.at_of(b, 1)}) == "" and sim.command(bo, "call", {"at": Raid.at_of(b, 1)}) == "" and sim.command(cy, "call", {"at": Raid.at_of(b, 17)}) == "", "Bo and Cy call shots")
	for e: Dictionary in sim.drain_events():
		ui.show_event(e)
	await create_timer(1.0).timeout
	ui.open_cannon()
	await process_frame
	var map: UiMap = ui._map
	ok(map.visible and map.aim, "the map opens for aiming")
	ui.show_state(sim.state)
	await point(map.global_position + map.pixel(Raid.at_of(b, 17) / Defs.CELL))
	await shot("1_calls_under_the_mouse")
	await point(map.global_position + map.pixel((Raid.at_of(b, 17) + Vector2(70, 5)) / Defs.CELL))
	await shot("2_out_of_reach")
	await click(map.global_position + map.pixel(Raid.at_of(b, 17) / Defs.CELL) + Vector2(9, 6))
	ok(sim.state.cannon.shells.size() == 1 and sim.state.cannon.shells[0].at == Raid.at_of(b, 17) and SimSiege.calls(sim.state).size() == 2, "one click beside the sign answers that call")
	ui.show_state(sim.state)
	await point(map.global_position + map.pixel(before / Defs.CELL))
	await shot("3_fired")
	map.k = 3.0
	map._view()
	await shot("4_from_afar")
	ui.close_map()
	await shot("5_small_map")
	print("calls_map: ", "all fine" if bad == 0 else "%d FAILED" % bad)
	quit(bad)
