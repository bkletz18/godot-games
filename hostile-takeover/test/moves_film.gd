extends Node
## Films the moves of 5.6 with real key presses in the real game, one shot at a time, 30 pictures a second.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 60 res://test/moves_film.tscn -- <folder> <dash|marks|trail|cuts|storm|carpet|throw|oldult>
## It plays alone, so the world slows while a line is drawn. Nothing is saved: Session.folder is set to the picture folder.
var main
var S
var P
var out := ""
var film := false
var tick := 0
var n := 0
var at := Vector2.ZERO                # where the mouse is kept, on the ground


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
		P.hp = maxf(P.hp, P.max_hp * 0.7)
		P.stamina = P.max_stamina
		aim(at)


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


func aim(to: Vector2) -> void:
	at = to
	var m := InputEventMouseMotion.new()
	m.position = main.view.world_to_screen(to, 0.0)
	m.global_position = m.position
	Input.parse_input_event(m)
	get_viewport().warp_mouse(m.position)


## Moves the mouse through these places on the ground, taking seconds for each leg
func sweep(spots: Array, each: float) -> void:
	for p: Vector2 in spots:
		var from := at
		var steps := maxi(1, roundi(each * 60.0))
		for i in steps:
			at = from.lerp(p, float(i + 1) / steps)
			await wait(1.0 / 60.0)


func spawn(kind: String, where: Vector2) -> int:
	return S.sim.foes.spawn(kind, where, 0)


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	Session.folder = out + "/"
	main = load("res://main.tscn").instantiate()
	add_child(main)
	Settings._all.quality = OS.get_environment("QUALITY") if OS.has_environment("QUALITY") else "high"
	Settings.changes += 1
	for i in 24: await get_tree().process_frame
	S = main.session
	var klass: String = {"dash": "blade", "cuts": "blade", "throw": "blade", "marks": "gun", "storm": "gun", "trail": "blast", "carpet": "blast"}.get(a[1], "")
	main._on_menu("solo", {"name": "Bletz Holdings", "me": "Dana", "ceo": "engineer", "seed": 7, "klass": klass})
	for i in 30: await get_tree().process_frame
	P = main.fighter
	var st: Dictionary = S.state
	if klass == "":
		st.players[S.my_pid].weapon = "sabre"
	var here: Vector2 = World.lair("hills") + Vector2(-6.0, 11.0)      # open ground in front of the sleeping Warden
	P.pos = here
	at = here + Vector2(4, 0)
	await wait(1.5)
	P.ult = 100.0
	match a[1]:
		"dash":
			spawn("brute", here + Vector2(5, 0))
			for p: Vector2 in [Vector2(8, 0.5), Vector2(9, 3), Vector2(8.5, 5.5)]:
				spawn("crawler", here + p)
			await wait(0.5)
			film = true
			await wait(0.3)
			press("draw")
			await wait(0.1)
			await sweep([here + Vector2(5, 0), here + Vector2(9, 0.5), here + Vector2(9.5, 3), here + Vector2(8.5, 6)], 0.25)
			await wait(0.15)
			press("draw", false)
			await wait(1.2)
			for i in 3: await tap("attack", 0.38)
		"marks":
			var ids := [spawn("crawler", here + Vector2(6, -2)), spawn("crawler", here + Vector2(8, 1)), spawn("brute", here + Vector2(6, 3.5))]
			await wait(0.4)
			film = true
			await wait(0.3)
			press("draw")
			await wait(0.1)
			for id: int in ids + [ids[1]]:
				await sweep([Vector2(st.foes[id].x, st.foes[id].y)], 0.25)
				await wait(0.1)
			press("draw", false)
			await wait(1.6)
		"trail":
			for p: Vector2 in [Vector2(5, -1), Vector2(7, 0.5), Vector2(9, -0.5), Vector2(11, 1)]:
				spawn("crawler", here + p)
			await wait(0.3)
			aim(here + Vector2(3.5, 0))
			film = true
			await wait(0.3)
			press("draw")
			await wait(0.1)
			await sweep([here + Vector2(6, -0.5), here + Vector2(9, 0.5), here + Vector2(12, 0.5)], 0.3)
			press("draw", false)
			await wait(2.2)
		"cuts":
			var ids := [spawn("brute", here + Vector2(5, 0)), spawn("crawler", here + Vector2(7, 3)), spawn("crawler", here + Vector2(8, -2)), spawn("brute", here + Vector2(10, 1))]
			await wait(0.5)
			film = true
			await wait(0.3)
			await tap("ultimate", 0.2)
			var k := 0
			while P.act == "cuts":
				k += 1
				var id: int = ids[k % ids.size()]
				if st.foes.has(id):
					at = Vector2(st.foes[id].x, st.foes[id].y)
				await wait(0.2)
			while P.act == "sheathe" and P.act_t < Fighter.SHEATHE_AT - 0.03:
				await wait(1.0 / 60.0)
			await tap("attack", 1.6)
		"storm":
			for p: Vector2 in [Vector2(6, -3), Vector2(8, 0), Vector2(7, 3), Vector2(10, -1.5), Vector2(10, 2)]:
				spawn("crawler" if p.x < 9 else "brute", here + p)
			await wait(0.4)
			at = here + Vector2(7, -3)
			film = true
			await wait(0.3)
			await tap("ultimate", 0.5)
			await sweep([here + Vector2(8, 3.5), here + Vector2(8, -3), here + Vector2(8, 2)], 1.1)
			await wait(1.0)
		"carpet":
			for p: Vector2 in [Vector2(5, -1), Vector2(8, 0.5), Vector2(11, -0.5), Vector2(14, 1), Vector2(17, 0)]:
				spawn("crawler" if int(p.x) % 2 else "brute", here + p)
			await wait(0.3)
			aim(here + Vector2(3, 0))
			film = true
			await wait(0.3)
			await tap("ultimate", 0.1)
			await sweep([here + Vector2(10, 0), here + Vector2(19, 0.5)], 0.45)
			while P.act == "call":
				await wait(1.0 / 60.0)
			await wait(1.5)
			await tap("attack", 2.0)
		"throw":
			var far := spawn("spitter", here + Vector2(8, 0))
			spawn("spitter", here + Vector2(8.5, 2.5))
			spawn("needler", here + Vector2(9, -2.5))
			film = true
			var waited := 0.0
			while P.caught < 3 and waited < 25.0:
				var cue: Dictionary = P.incoming()
				if not cue.is_empty() and cue.has("at"):
					at = cue.at
				if not cue.is_empty() and float(cue.get("left", 9.0)) <= P.parry_window() * 0.6 and P.act != "guard":
					await tap("guard", 0.3)
				else:
					await wait(1.0 / 60.0)
				waited += 1.0 / 60.0
				film = P.caught > 0 or waited > 1.0
			await wait(0.5)
			if st.foes.has(far):
				at = Vector2(st.foes[far].x, st.foes[far].y)
			await wait(0.3)
			await tap("attack", 1.5)
		"oldult":
			spawn("brute", here + Vector2(3, 0))
			await wait(0.6)
			film = true
			await tap("ultimate", 2.5)
	film = false
	print("act %s, ult %.0f, caught %d, %d pictures" % [P.act, P.ult, P.caught, n])
	await get_tree().process_frame
	get_tree().quit()
