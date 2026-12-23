extends SceneTree
## The maps in the real game: starts one, walks into the hills and takes pictures. Args after --: outdir
var out := "/tmp/w_map_out/live/"
var main: Node


func _initialize() -> void:
	_go()


func wait(t: float) -> void:
	await create_timer(t).timeout


func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out + n + ".jpg", 0.92)
	print("shot ", n)


func _go() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		out = OS.get_cmdline_user_args()[0] + "/"
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	Settings.reset_keys()
	Settings.put("ui_scale", 1.0)
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await wait(0.8)
	main._on_menu("solo", {"name": "Bletz Holdings", "ceo": "engineer", "rivals": 3})
	await wait(4.0)
	var ui: UiRoot = main.ui
	var s: Dictionary = main.session.state
	await shot("start")
	ui.open_map()
	await wait(1.0)
	await shot("map")
	var t := Time.get_ticks_usec()
	var n := Engine.get_process_frames()
	await wait(3.0)
	print("map open: %.1f frames a second" % ((Engine.get_process_frames() - n) * 1000000.0 / (Time.get_ticks_usec() - t)))
	ui.close_map()
	# the mouse on raised ground: the menus and the game have to agree on the cell
	var c: Dictionary = s.companies[main.session.my_cid]
	c.cash = 90000.0
	for at: Vector2 in [Vector2(230, 70), Vector2(270, 60), Vector2(310, 80), Vector2(340, 40)]:
		var free := at
		for i in 60:
			var q := Vector2i((free / Defs.CELL).floor())
			if not main.world.blocked(q.x, q.y):
				break
			free += Vector2(2, 0)
		main.fighter.warp(free)
		await wait(1.2)
		if at.x == 270:
			await shot("name")
		ui.pick_build("generator")
		var same := 0
		for p: Vector2 in [Vector2(400, 300), Vector2(640, 420), Vector2(900, 350)]:
			root.warp_mouse(p)
			await wait(0.3)
			same += 1 if ui.rules.corner("generator") == main._corner("generator") else 0
		print("at %s height %.1f: %d of 3 corners agree" % [free, UiRules.ground_y(free), same])
		ui.stop_building()
	await wait(1.0)
	await shot("hills")
	print("seen ", ui.facts.seen_plots().count(1), " of ", Defs.CLAIMS.x * Defs.CLAIMS.y, " nests known ", ui.facts.nests().size(), " of ", s.get("nests", {}).size())
	if not s.get("nests", {}).is_empty():      # to a nest, and look at it
		var nest: Dictionary = s.nests.values()[0]
		main.fighter.warp(Vector2(nest.x, nest.y) + Vector2(0, 11))
		await wait(2.0)
		await shot("nest")
		print("nests known ", ui.facts.nests().size())
	ui.set_mark(main.fighter.pos + Vector2(-60, 30))
	await wait(0.4)
	await shot("mark")
	ui.open_map()
	ui._map.k = 7.0
	ui._map._to_me()
	await wait(0.6)
	await shot("map_hills")
	quit()
