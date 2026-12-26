extends SceneTree
## How fast the game runs while it is played: with the settings a player has (vertical sync on), standing, walking and in a fight, one line for each second.
## godot --path . --resolution 3440x1440 -s test/speed.gd -- [quality, high] [frame limit, 0] [world sharpness, 0 = auto]
## Point the user data folder somewhere else first, like for test/hitch.gd. The clock time in each line lets you put a log of the card's clock beside it.

const Rules := preload("res://sim/school.gd")
var main: Node
var part := ""
var gpu := []
var ms := []
var last := 0
var said := 0
var rid: RID
var rows := {}


func _initialize() -> void:
	_go()


func _count() -> void:
	var now := Time.get_ticks_usec()
	if last > 0:
		ms.append((now - last) / 1000.0)
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	last = now
	if part != "" and now - said > 1000000 and ms.size() > 1:
		said = now
		ms.sort()
		gpu.sort()
		print("PLAY %s %-8s frame %5.1f ms, worst %6.1f, card %5.1f (best %5.1f), rules and drawing calls %4.1f, enemies %d" % [Time.get_time_string_from_system(), part, ms[ms.size() / 2], ms[-1], gpu[gpu.size() / 2], gpu[0], Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, main.session.state.foes.size()])
		rows.get_or_add(part, []).append(ms[ms.size() / 2])
		ms.clear()
		gpu.clear()


func _part(what: String, secs: int, foes: int) -> void:
	part = what
	ms.clear()                             # what came before does not count
	gpu.clear()
	last = 0
	var f: Fighter = main.fighter
	var ways := ["move_right", "move_down", "move_left", "move_up"]
	for i in secs * 2:
		f.hp = f.max_hp
		f.stamina = f.max_stamina if "max_stamina" in f else f.stamina
		for w: String in ways:
			Input.action_release(w)
		if what != "stand":
			Input.action_press(ways[(i / 4) % 4])
		if foes > 0:
			main._pressed[&"attack"] = true
			if i % 16 == 4:
				f.ult = 100.0
				main._pressed[&"ultimate"] = true
			var sim: Sim = main.session.sim
			for k in foes - sim.state.foes.values().filter(func(x: Dictionary) -> bool: return x.act != "dead").size():
				Rules.foe(sim, main.ui.pid, "crawler", f.pos + Vector2.from_angle(k * 1.1) * 7.0, {})
		_also(i)
		await create_timer(0.5).timeout
	for w: String in ways:
		Input.action_release(w)
	part = ""                              # moving to the next place is nobody's number


func _also(_i: int) -> void:
	pass


func _go() -> void:
	await _begin(OS.get_cmdline_user_args())
	for round_ in 2:
		await _part("stand", 8, 0)
		await _part("walk", 8, 0)
		await _part("fight", 12, 6)
	_end()


func _begin(a: PackedStringArray) -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 30:
		await process_frame
	Settings.put("quality", a[0] if a.size() > 0 else "high")
	Settings.put("fps_limit", int(a[1]) if a.size() > 1 else 0)
	Settings.put("render_scale", float(a[2]) if a.size() > 2 else 0.0)
	if OS.has_environment("WINDOW"):
		Settings.put("window", OS.get_environment("WINDOW"))      # full, exclusive or window
	main._on_menu("solo", {"name": "T", "me": "D", "ceo": "mage", "seed": 5, "klass": "blade", "slot": 1})
	await create_timer(6.0).timeout
	rid = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	print("PLAY card %s, %s, queue %d, images %d, %s, limit %d, vsync %d, %dx%d at %.2f" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_driver_name(), ProjectSettings.get_setting("rendering/rendering_device/vsync/frame_queue_size"), ProjectSettings.get_setting("rendering/rendering_device/vsync/swapchain_image_count"), Settings.v("quality"), Engine.max_fps, DisplayServer.window_get_vsync_mode(), root.size.x, root.size.y, root.scaling_3d_scale])
	process_frame.connect(_count)


func _end() -> void:
	process_frame.disconnect(_count)
	for p: String in rows:
		var r: Array = rows[p]
		r.sort()
		print("PLAY sum %-8s middle second %5.1f ms, best %5.1f, slowest %5.1f, seconds more than 1.5 times the best: %d of %d" % [p, r[r.size() / 2], r[0], r[-1], r.filter(func(x: float) -> bool: return x > r[0] * 1.5).size(), r.size()])
	print("PLAY done")
	quit()
