extends SceneTree
## Who takes the time of a frame: the game's own code, the engine's drawing code, or the graphics card. Needs a window:
## godot --path . --resolution 1920x1080 -s test/split.gd      Add --rendering-driver d3d12 or opengl3 to compare. Point the user data folder somewhere else first, like for test/hitch.gd.
## script: _process of everything. physics: the fixed steps. engine: getting the picture ready on the processor. card: the graphics card's own clock.
## If the frame is much longer than all of them together, it waits: for the screen, the driver or another program.

var main: Node
var last := 0
var frames: Array[float] = []


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	process_frame.connect(func() -> void:
		var now := Time.get_ticks_usec()
		if last > 0:
			frames.append((now - last) / 1000.0)
			if frames[-1] > 500.0:
				print("FREEZE at %.1f s: %.0f ms, frame %d, focus %s" % [now / 1e6, frames[-1], Engine.get_process_frames(), root.has_focus()])
		last = now)
	_go()


func _mid(a: Array) -> float:
	a.sort()
	return a[a.size() / 2]


func _look(what: String, secs := 2.5) -> void:
	await create_timer(1.2, true, false, true).timeout      # the engine's own counters are the worst of the last second
	frames.clear()
	var rid := root.get_viewport_rid()
	var gpu := []
	var cpu := []
	var script := []
	var physics := []
	var steps := Engine.get_physics_frames()
	var till := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < till:
		await process_frame
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu())
		script.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		physics.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	var n := frames.size()
	print("SPLIT %-34s frame %6.1f ms (%3d), script %5.1f, physics %5.1f x %.1f, engine %5.1f, card %5.1f, draws %d, triangles %dk" % [what, _mid(frames), n, _mid(script), _mid(physics),
		float(Engine.get_physics_frames() - steps) / maxi(n, 1), _mid(cpu), _mid(gpu), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])


func _go() -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() < t + 1500:
		await process_frame
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	print("SPLIT card %s, %s, window %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_driver_name(), root.size])
	await _look("an empty window")
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _look("the title page", 4.0)
	main._on_menu("solo", {"name": "T", "me": "D", "ceo": "mage", "seed": 5, "klass": "blade", "slot": 1})
	await create_timer(6.0).timeout
	for q: String in ["low", "medium", "high", "ultra"]:
		Settings.put("quality", q)
		await _look(q, 4.0)
		main.process_mode = Node.PROCESS_MODE_DISABLED
		await _look(q + ", the game stands still")
		main.ui.visible = false
		await _look(q + ", still, no menus")
		main.view.terrain._land.visible = false
		await _look(q + ", still, no menus, no land")
		main.view.terrain._land.visible = true
		main.view.visible = false
		await _look(q + ", still, no menus, no world")
		main.view.visible = true
		main.ui.visible = true
		main.process_mode = Node.PROCESS_MODE_INHERIT
	print("SPLIT done")
	quit()
