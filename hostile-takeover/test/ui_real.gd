extends Node
## Plays the start of a real game and takes pictures of the menus over the real world. Run test/ui_real.tscn; args after --: outdir
var main: Node
var out := "/tmp/ui_out/real/"


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + n + ".png")
	print("shot ", n)


func point(at: Vector2) -> void:
	var w := get_viewport()
	var mm := InputEventMouseMotion.new()
	mm.position = w.get_screen_transform() * at
	mm.global_position = mm.position
	Input.parse_input_event(mm)
	w.warp_mouse(at)


func _ready() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		out = OS.get_cmdline_user_args()[0] + "/"
	DirAccess.make_dir_recursive_absolute(out)
	Settings.reset_keys()
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await wait(0.6)
	main.ui._title.choose("solo")
	await wait(3.0)
	var ui: UiRoot = main.ui
	await shot("start")
	ui.toggle("build")
	await wait(0.4)
	await shot("build")
	ui.pick_build("drill")
	var home: Vector2 = main._home()
	var w: World = main.world
	var best := Vector2i(-1, -1)
	for y in Defs.MAP.y:
		for x in Defs.MAP.x:
			if best.x < 0 and Checks.can_build(main.session.state, w, main.session.my_cid, "drill", x, y) == "":
				best = Vector2i(x, y)
	print("drill spot ", best, " home ", home)
	var cam := get_viewport().get_camera_3d()
	point(cam.unproject_position(Vector3((best.x + 1) * 2.0, 0, (best.y + 1) * 2.0)))
	await wait(0.6)
	print("ui corner ", ui.rules.corner("drill"), " main corner ", main._corner("drill"), " spot ", ui.rules.spot("drill", ui.rules.corner("drill")))
	await shot("place_drill")
	point(Vector2(430, 420))
	await wait(0.5)
	print("ui corner ", ui.rules.corner("drill"), " main corner ", main._corner("drill"))
	await shot("place_bad")
	ui.open("build", "land")
	ui.pick_build("claim")
	for k: int in 2:          # over the plot with ore left of home, then buy it and look for a drill spot
		await wait(0.5)
		await shot("place_claim%d" % k)
		if k == 0:
			point(cam.unproject_position(Vector3(home.x - 14.0, 0, home.y - 2.0)))
	print("claim ", ui.rules.spot("claim", ui.rules.corner("claim")))
	var cl: Vector2i = ui.rules.corner("claim")
	main.session.command("claim", {"cx": cl.x, "cy": cl.y})
	await wait(0.6)
	ui.right_click()
	ui.open("build", "mine")
	await wait(0.5)
	await shot("build_ore")
	ui.pick_build("drill")
	for y in Defs.MAP.y:
		for x in Defs.MAP.x:
			if Checks.can_build(main.session.state, w, main.session.my_cid, "drill", x, y) == "":
				if true:
					best = Vector2i(x, y)
	print("drill spot ", best)
	for i in 6:            # the camera leans towards the mouse, so aim again
		point(cam.unproject_position(Vector3((best.x + 1) * 2.0, 0, (best.y + 1) * 2.0)))
		await wait(0.25)
	print("on it ", ui.rules.corner("drill"), main._corner("drill"), ui.rules.spot("drill", ui.rules.corner("drill")))
	await shot("place_good")
	ui.right_click()
	ui.right_click()
	print("closed: ", not ui.panel_open())
	main.fighter.ult = 100.0
	await wait(0.5)
	await shot("ult_ready")
	main._on_menu("menu", {})
	await wait(0.4)
	main.ui._title._boss = "warden"
	main.ui._title.choose("practice")
	await wait(3.0)
	await shot("practice")
	main.fighter.ult = 100.0
	var b: Dictionary = main.session.state.foes.get(int(main.session.state.boss), {})
	if not b.is_empty():
		main.fighter.pos = Vector2(b.x, b.y) + Vector2(0, 4)
		await wait(0.2)
		var ev := InputEventAction.new()
		ev.action = "ultimate"
		ev.pressed = true
		Input.parse_input_event(ev)
		await wait(1.0)
		main.view.lock = 0
		print("stage ", main.fighter.stage.size(), " notes ", main.fighter.stage.get("notes", []).size())
		await shot("stage1")
		for i in 240:        # tap every circle on its beat
			await get_tree().process_frame
			var st: Dictionary = main.fighter.stage
			if st.is_empty():
				break
			for n: Dictionary in st.notes:
				if int(n.got) < 0:
					if st.t >= float(n.at) - 0.02:
						var spot: Array = main._stage_spot()
						point(spot[0] + Vector2(n.p) * float(spot[1]))
						var ck := InputEventAction.new()
						ck.action = "attack"
						ck.pressed = true
						Input.parse_input_event(ck)
					break
			if st.combo == 5:
				await shot("stage2")
		while not main.fighter.stage.is_empty():
			await get_tree().process_frame
		await wait(0.2)
		await shot("stage_end")
	get_tree().quit()
