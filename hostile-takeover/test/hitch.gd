extends SceneTree
## How long the picture stands still when a move is used, on this computer's own graphics card. Needs a window (not --headless):
## godot --path . -s test/hitch.gd -- [classes, as blade,mage]
## For each class: the page "New ultimate looks", 3 seconds of doing nothing, then the ultimate and the drawn attack, three times each.
## Prints the longest frame and the frames over 33 ms of each. The first use shows what is only made ready when it is first drawn.
## Point the user data folder somewhere else first (APPDATA on Windows, XDG_DATA_HOME on Linux), so nobody's saves are touched.

var main: Node
var last := 0
var worst := 0.0
var over := 0
var total := 0.0
var n := 0


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	process_frame.connect(_count)
	_go()


func _count() -> void:
	var now := Time.get_ticks_usec()
	if last > 0:
		var ms := (now - last) / 1000.0
		worst = maxf(worst, ms)
		over += 1 if ms > 33.0 else 0
		total += ms
		n += 1
	last = now


func _look(what: String, secs: float) -> void:
	worst = 0.0
	over = 0
	total = 0.0
	n = 0
	await create_timer(secs, true, false, true).timeout
	print("HITCH %-28s longest %6.1f ms, over 33 ms: %2d, average %5.1f ms (%d frames)" % [what, worst, over, total / maxi(n, 1), n])


func _go() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await create_timer(2.0).timeout
	print("HITCH card: %s, %s, quality %s, window %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method(), Settings.v("quality"), root.size])
	var args := OS.get_cmdline_user_args()
	for k: String in (args[0].split(",") if not args.is_empty() else PackedStringArray(Gear.STARTERS.keys())):
		main._on_menu("lesson", {"lesson": "new_alts", "klass": k})
		await create_timer(4.0).timeout
		await _look(k + ": standing", 3.0)
		for i in 3:
			for a: String in ["ultimate", "draw"]:
				var f: Fighter = main.fighter
				f.hp = f.max_hp
				f.ult = 100.0
				main._pressed[StringName(a)] = true
				await _look("%s: %s, use %d" % [k, a, i + 1], 5.0)
	print("HITCH done")
	quit()
