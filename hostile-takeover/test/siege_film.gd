extends Node
## Films the first siege with real key presses in the real game, one shot at a time, 30 pictures a second.
## xvfb-run -a godot --path . --resolution 1280x720 --fixed-fps 60 res://test/siege_film.tscn -- <folder> <wake|fight|pack|power> [seconds]
var main
var S
var P
var out := ""
var film := false
var tick := 0
var n := 0
var foe := 0                          # whom he looks at


func _process(_d: float) -> void:
	tick += 1
	RenderingServer.render_loop_enabled = film and tick % 2 == 0
	get_viewport().disable_3d = not RenderingServer.render_loop_enabled
	if film and tick % 2 == 0:
		RenderingServer.frame_post_draw.connect(func() -> void:
			get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [out, n], 0.93)
			n += 1, CONNECT_ONE_SHOT)


func wait(t: float) -> void:
	for i in roundi(t * 60.0):
		await get_tree().process_frame
		P.hp = maxf(P.hp, P.max_hp * 0.6)
		P.stamina = P.max_stamina
		if S.state.foes.has(foe):
			aim(Vector2(S.state.foes[foe].x, S.state.foes[foe].y))


func press(a: String, on: bool = true) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = on
	Input.parse_input_event(e)


func tap(a: String, after: float) -> void:
	press(a)
	await wait(0.08)
	press(a, false)
	await wait(after - 0.08)


func hold(keys: Array, t: float) -> void:
	for k: String in keys: press(k)
	await wait(t)
	for k: String in keys: press(k, false)


func aim(at: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = main.view.world_to_screen(at, 0.5)
	m.global_position = m.position
	Input.parse_input_event(m)
	get_viewport().warp_mouse(m.position)


func _still(after: float) -> void:
	await wait(after)
	film = true
	await wait(0.07)
	film = false


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	main = load("res://main.tscn").instantiate()
	add_child(main)
	Settings._all.quality = OS.get_environment("QUALITY") if OS.has_environment("QUALITY") else "high"
	Settings.changes += 1
	for i in 24: await get_tree().process_frame
	S = main.session
	P = main.fighter
	main._on_menu("solo", {"name": "Bletz Holdings", "me": "Dana", "ceo": "engineer", "seed": 7})
	for i in 30: await get_tree().process_frame
	P = main.fighter
	var st: Dictionary = S.state
	st.players[S.my_pid].weapon = "sabre"
	st.players[S.my_pid].gun = "shotgun"
	var lair := World.lair("hills")
	var warden := int(st.regions.hills.fid)
	P.pos = lair + Vector2(-7.5, 3.5)
	foe = warden
	await wait(1.5)
	match a[1]:
		"wake":
			film = true
			await hold(["move_right"], 0.5)
			await tap("use", 2.4)
			await hold(["move_right"], 0.7)
			for i in 3: await tap("attack", 0.38)
			await tap("heavy", 1.2)
		"fight":
			await tap("use", 3.0)
			P.pos = Vector2(st.foes[warden].x, st.foes[warden].y) + Vector2(-5.0, 2.0)
			film = true
			var rolled := false
			while n < 170:
				var f: Dictionary = st.foes[warden]
				var danger: bool = f.act == "attack" and f.act_t > float(f.atk.get("windup", 1.0)) * 0.7
				if danger and not rolled:
					rolled = true
					press("move_down")
					await tap("roll", 0.5)
					press("move_down", false)
				elif P.pos.distance_to(Vector2(f.x, f.y)) > 3.4:
					rolled = rolled and f.act == "attack"
					var to: Vector2 = Vector2(f.x, f.y) - P.pos
					await hold(["move_right" if to.x > 0.0 else "move_left", "move_down" if to.y > 0.0 else "move_up"], 0.1)
				else:
					rolled = rolled and f.act == "attack"
					await tap("attack", 0.36)
		"pack":
			P.pos = lair + Vector2(-6.0, 9.0)      # in front of him, while he sleeps
			await wait(1.0)
			foe = S.sim.foes.spawn("brute", P.pos + Vector2(5.5, 0.5), 0)
			for i in 3: S.sim.foes.spawn("crawler", P.pos + Vector2([4.0, 8.0, 6.0][i], [3.0, 2.5, 4.5][i]), 0)
			await wait(0.4)
			film = true
			await hold(["move_right"], 0.4)
			for i in 3: await tap("attack", 0.38)
			press("move_down")
			await tap("roll", 0.6)
			press("move_down", false)
			for i in 3: await tap("attack", 0.38)
			await tap("heavy", 1.1)
			for i in 3: await tap("attack", 0.38)
		"power":
			await tap("use", 3.0)
			P.pos = Vector2(st.foes[warden].x, st.foes[warden].y) + Vector2(-5.0, 1.5)
			P.built = 3.0
			film = true
			await wait(0.4)
			await tap("heavy", 1.5)
			await tap("swap", 0.35)
			P.built = 3.0
			await tap("heavy", 1.8)
		"places":                                      # two pictures each: headquarters, planning a farm, the Rift
			var co: Dictionary = st.companies[S.my_cid]
			co.cash = 60000.0
			co.chapter = 3
			st.t = 700.0
			foe = 0
			P.pos = main._home() + Vector2(0, 5)
			await _still(1.0)
			main.ui.open("build")
			main.ui.pick_build("farm")
			await _still(1.5)
			main.ui.stop_building()
			main.ui.close_panel(main.ui._panels["build"])
			P.pos = main._portal() + Vector2(0, -8)
			await wait(1.0)
			print("rift: '", S.sim.command(S.my_pid, "rift", {"what": "enter"}), "'")
			await _still(3.0)
	film = false
	print("pictures ", n)
	get_tree().quit()
