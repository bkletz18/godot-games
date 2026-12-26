extends SceneTree
## What a frame costs the graphics card in a few places of the world, by its own clock, to hold two versions of the game beside each other. Needs a window:
## godot --path . --resolution 1920x1080 -s test/places.gd -- [quality, high] [folder for pictures]
## Point the user data folder somewhere else first, like for test/hitch.gd, and close what else uses the card. Run the versions in turn, twice each, and compare "best".

const PLACES := {"home": Vector2.INF, "hills": Vector2(230, 40), "lair": Vector2(328, 78), "rift": Vector2.INF}


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_go()


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var q: String = a[0] if a.size() > 0 else "high"
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 30:
		await process_frame
	Settings.put("quality", q)
	main._on_menu("solo", {"name": "T", "me": "D", "ceo": "mage", "seed": 5, "klass": "blade", "slot": 1})
	await create_timer(6.0).timeout
	var rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	print("PLACE card %s, %s, %s, %dx%d" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_driver_name(), q, root.size.x, root.size.y])
	for id: String in PLACES:
		main.process_mode = Node.PROCESS_MODE_INHERIT
		var to: Vector2 = PLACES[id]
		var sim: Sim = main.session.sim
		if id == "rift":
			main.fighter.warp(SimRift.gate())
			await create_timer(1.5).timeout
			sim.state.companies[Sim.firm(sim.state, main.ui.pid)].cash = 99999.0
			var no: String = sim.command(main.ui.pid, "rift", {"do": "enter"})
			if no != "":
				print("PLACE rift: ", no)
				continue
			sim.state.rift.seed = 7           # the same rooms every time
			SimRift._begin(sim)
		elif to != Vector2.INF:
			main.fighter.warp(to)
		for i in 8:                          # the place builds itself up and the camera arrives. No creatures: they would never stand the same way twice
			main.fighter.hp = main.fighter.max_hp
			sim.state.foes.clear()
			await create_timer(0.5).timeout
		main.process_mode = Node.PROCESS_MODE_DISABLED      # from here on it is one still picture
		for i in 20:
			await process_frame
		var gpu := []
		for i in 120:
			await process_frame
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		gpu.sort()
		print("PLACE %-6s at %s  card %6.2f ms (best %6.2f)  draws %d  triangles %d" % [id, main.fighter.pos.round(), gpu[60], gpu[6],
			RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
		if a.size() > 1:
			root.get_texture().get_image().save_jpg("%s/%s.jpg" % [a[1], id], 0.9)
	print("PLACE done")
	quit()
