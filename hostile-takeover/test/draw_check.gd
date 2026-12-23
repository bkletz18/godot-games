extends SceneTree
## Checks of the drawing that need no pictures: is the mouse exact on raised ground, does the view keep up when you run across the map, and how much script time that takes.
## godot --headless --path . -s test/draw_check.gd
var view: WorldView
var world: World
var state := {}
var net := {}

func _initialize() -> void:
	Settings.load_all()
	world = World.new(7)
	view = WorldView.new()
	root.add_child(view)
	await process_frame
	root.size = Vector2i(1920, 1080)
	var t := Time.get_ticks_msec()
	view.setup(world, 1)
	print("setup ms ", Time.get_ticks_msec() - t)
	var cos := {}
	for i in 8:
		cos[i + 1] = {"name": "A%d" % i, "color": i, "machine": 1, "robots": false, "pow_made": 20, "pow_used": 8, "items": [], "feud": {}}
	state = {"t": 0.0, "anger": 20.0, "companies": cos, "claims": {}, "left": {}, "builds": {}, "foes": {}, "shots": [], "zones": [], "fighters": {}, "boss": 0, "nests": {}, "caches": {}}
	net = {"x": 27.0, "y": 27.5, "dir": 0.3, "hp": 100.0, "max": 100.0, "act": "walk", "act_t": 0.0, "down": false, "weapon": "sabre"}
	var kinds: Array = Defs.BUILDS.keys()
	for i in 500:                                  # a late game: buildings of eight companies all over
		var x := 4 + (i * 37) % 180
		var y := 4 + (i * 53) % 62
		state.builds[i + 1] = {"kind": kinds[i % kinds.size()], "x": x, "y": y, "cid": 1 + i % 8, "hp": 200, "on": true, "make": "wheat" if kinds[i % kinds.size()] == "field" else "", "n": 0, "t": 0.5, "level": i % 3, "short": ""}
	for i in 60:
		state.foes[i + 1] = {"kind": "crawler", "x": 10.0 + (i * 61) % 370, "y": 10.0 + (i * 47) % 130, "dir": 0.0, "hp": 30, "max": 30, "posture": 0.0, "cid": 0, "act": "idle", "act_t": 0.0, "atk": {}, "phase": 1}
	# the mouse
	var worst := 0.0
	var hidden := 0
	var n := 0
	for at: Vector2 in [Vector2(60, 60), Vector2(250, 60), Vector2(300, 100), Vector2(340, 40), Vector2(220, 110)]:
		_put(at)
		for i in 40:
			view.show_state(state, 0.05)
		for y in range(-10, 11, 2):
			for x in range(-20, 21, 2):
				var p := at + Vector2(x + 0.3, y + 0.7)
				var got := view.mouse_ground(view.world_to_screen(p))
				n += 1
				if got.y > p.y + 0.6:                 # something nearer lies in front of it
					hidden += 1
				else:
					worst = maxf(worst, got.distance_to(p))
					if got.distance_to(p) > 0.1:
						print("  miss at ", p, " ", got - p, " ground ", view.ground_y(p), " ", view.ground_y(got))
		var same := 0.0
		for i in 300:
			var q := at + Vector2(randf_range(-40, 40), randf_range(-40, 40))
			same = maxf(same, absf(view.ground_y(q) - world.height(q)))
		print("at ", at, " ground ", snappedf(view.ground_y(at), 0.01), " same as World.height within ", snappedf(same, 0.0001))
	print("mouse: worst miss %.3f m over %d places, %d behind a hill" % [worst, n, hidden])
	# running east at 10 m a second
	for mode: String in ["play", "build"]:
		view.set_mode(mode)
		_put(Vector2(20, 70))
		for i in 60:
			view.show_state(state, 0.0166)
			await process_frame
		var times := PackedFloat32Array()
		var ground := PackedFloat32Array()
		var late := 0
		for i in 2100:
			_put(Vector2(20 + i * 0.166, 70 + 20.0 * sin(i * 0.004)))
			view.show_state(state, 0.0166)
			times.append(view.frame_ms)
			ground.append(view.terrain.last_ms)
			if view.terrain.waiting() > 6:
				late += 1
			OS.delay_msec(6)
			await process_frame
		var sum := 0.0
		for f in times:
			sum += f
		times.sort()
		ground.sort()
		print("%s: script ms a frame: mean %.2f, 95%% %.2f, 99%% %.2f, most %.2f | land: 99%% %.2f, most %.2f | frames with more than 6 pieces missing %d of 2100" % [mode, sum / times.size(), times[int(times.size() * 0.95)], times[int(times.size() * 0.99)], times[-1], ground[int(ground.size() * 0.99)], ground[-1], late])
	quit()


func _put(at: Vector2) -> void:
	net.x = at.x
	net.y = at.y
	view.set_local_fighter(net)
