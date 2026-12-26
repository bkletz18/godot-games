extends SceneTree
## How evenly the pictures come, for each way of putting them on the screen. Needs a window:
## godot --path . --resolution 1920x1080 -s test/pace.gd -- [quality, high]      Point the user data folder somewhere else first, like for test/hitch.gd.

func _initialize() -> void:
	_go()


func _go() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 30:
		await process_frame
	var q: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "high"
	Settings.put("quality", q)
	main._on_menu("solo", {"name": "T", "me": "D", "ceo": "mage", "seed": 5, "klass": "blade", "slot": 1})
	await create_timer(6.0).timeout
	var rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	print("PACE card %s, %s, screen %.0f Hz" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_driver_name(), DisplayServer.screen_get_refresh_rate()])
	var ways := {"vsync off": DisplayServer.VSYNC_DISABLED, "vsync on": DisplayServer.VSYNC_ENABLED, "mailbox": DisplayServer.VSYNC_MAILBOX}
	for mode: Array in [["window", DisplayServer.WINDOW_MODE_WINDOWED], ["full", DisplayServer.WINDOW_MODE_FULLSCREEN], ["exclusive", DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]]:
		DisplayServer.window_set_mode(mode[1])
		await create_timer(1.5).timeout
		for w: String in ways:
			for fps: int in [0, 120, 60]:
				DisplayServer.window_set_vsync_mode(ways[w])
				Engine.max_fps = fps
				await create_timer(0.8).timeout
				var gpu := []
				var ms := []
				var last := Time.get_ticks_usec()
				var till := last + 2000000
				while last < till:
					await process_frame
					var now := Time.get_ticks_usec()
					ms.append((now - last) / 1000.0)
					last = now
					gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
				gpu.sort()
				ms.sort()
				var n := ms.size()
				print("PACE %s %dx%d %-9s %-9s limit %3d: frame middle %5.1f ms, slowest tenth %5.1f, worst %6.1f, card %5.1f (best %4.1f)" % [q, root.size.x, root.size.y, mode[0], w, fps, ms[n / 2], ms[n * 9 / 10], ms[-1], gpu[n / 2], gpu[n / 20]])
	print("PACE done")
	quit()
