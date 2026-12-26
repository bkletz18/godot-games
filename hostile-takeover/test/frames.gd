extends SceneTree
## Where the time of a frame goes, on this computer's own graphics card. Needs a window (not --headless):
## godot --path . --resolution 1920x1080 -s test/frames.gd
## Stands at headquarters in a new game, measures each quality, then takes one thing after the other away from the highest.
## Prints milliseconds a frame, the graphics card's part of it, and every frame over 200 ms with its time, standing still and walking.
## Nothing is read back from the card while it measures, so it does not cause a freeze itself. Point the user data folder somewhere else first, like for test/hitch.gd.

var main: Node
var last := 0
var frames: Array[float] = []


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	process_frame.connect(func() -> void:
		var now := Time.get_ticks_usec()
		if last > 0:
			var ms := (now - last) / 1000.0
			frames.append(ms)
			if ms > 200.0:
				print("FREEZE at %.1f s: %.0f ms, frame %d" % [now / 1e6, ms, Engine.get_process_frames()])
		last = now)
	_go()


func _look(what: String, secs := 2.5) -> void:
	await create_timer(0.7, true, false, true).timeout
	frames.clear()
	var rid := root.get_viewport_rid()
	var gpu := 0.0
	var n := 0
	var till := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < till:
		await process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		n += 1
	var all := frames.duplicate()
	all.sort()
	print("FRAMES %-34s middle %6.1f ms, worst %7.1f ms, card %6.1f ms, draws %d, triangles %d, video memory %d MB" % [what, all[all.size() / 2], all[-1], gpu / maxi(n, 1),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])


func _go() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 30:
		await process_frame
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	print("FRAMES card %s, %s, window %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method(), root.size])
	Settings.put("quality", "ultra")
	main._on_menu("solo", {"name": "T", "me": "D", "ceo": "mage", "seed": 5, "klass": "blade", "slot": 1})
	await create_timer(6.0).timeout
	for q: String in ["low", "medium", "high", "ultra"]:
		Settings.put("quality", q)
		await _look(q, 4.0)
	var v: Node3D = main.view
	var env: Environment = v.env
	var vp := root.get_viewport()
	var lamps := v.find_children("*", "OmniLight3D", true, false)
	await _less("without smoothing (MSAA)", func() -> void: vp.msaa_3d = Viewport.MSAA_DISABLED)
	await _less("without dark corners (SSAO)", func() -> void: env.ssao_enabled = false)
	await _less("without mist (volumetric fog)", func() -> void: env.volumetric_fog_enabled = false)
	await _less("without glow", func() -> void: env.glow_enabled = false)
	await _less("without the moon's shadow", func() -> void: v._moon.shadow_enabled = false)
	await _less("without lamp shadows", func() -> void:
		for l: OmniLight3D in lamps:
			l.shadow_enabled = false)
	await _less("without lamps", func() -> void:
		for l: OmniLight3D in lamps:
			l.light_energy = 0.0
			l.shadow_enabled = false)
	await _less("at half the lines", func() -> void: vp.scaling_3d_scale = 0.5)
	await _less("without the ground", func() -> void: v.terrain.visible = false)
	v.terrain.visible = true
	await _less("without the sky sheet", func() -> void: v._haze.visible = false)
	v._haze.visible = true
	await _less("without the screen's own layer", func() -> void: main.ui.visible = false)
	main.ui.visible = true
	await _less("without any world", func() -> void: v.visible = false)
	v.visible = true
	await _less("all of it again", func() -> void: pass)
	for q: String in ["low", "ultra"]:
		Settings.put("quality", q)
		await _look(q + ", standing 15 s", 15.0)
		Input.action_press("move_right")
		await _look(q + ", walking 12 s", 12.0)
		Input.action_release("move_right")
	print("FRAMES done")
	quit()


## Everything as on the highest quality, then one thing less.
func _less(what: String, change: Callable) -> void:
	main.view._dress_up()
	await process_frame
	change.call()
	await _look("ultra " + what)
