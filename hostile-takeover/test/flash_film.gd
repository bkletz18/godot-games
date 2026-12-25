extends Node
## Films a chained flash through a pack (5.8) with real key presses in the real game, 30 pictures a second.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 60 res://test/flash_film.tscn -- <folder> <blade|gun|blast>
## Nothing is saved: Session.folder is set to the picture folder. Then: ffmpeg -framerate 30 -i <folder>/%04d.jpg -vf scale=960:-2 -pix_fmt yuv420p <name>.mp4
var main
var S
var P
var out := ""
var film := false
var tick := 0
var n := 0
var at := Vector2.ZERO                # where the mouse is kept, on the ground
var flashes := 0
var pins := {}                        # creature -> where it is kept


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
		for id: int in pins:
			if S.state.foes.has(id) and S.state.foes[id].act != "dead":
				S.state.foes[id].x = pins[id].x
				S.state.foes[id].y = pins[id].y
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


## The living creature of the pack nearest the hero, or 0
func nearest(ids: Array) -> int:
	var best := 0
	var far := 1e9
	for id: int in ids:
		var f: Dictionary = S.state.foes.get(id, {})
		if f.is_empty() or f.act == "dead":
			continue
		var d: float = P.pos.distance_to(Vector2(f.x, f.y))
		if d < far:
			far = d
			best = id
	return best


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	var klass: String = a[1] if a.size() > 1 else "blade"
	Session.folder = out + "/"
	main = load("res://main.tscn").instantiate()
	add_child(main)
	Settings._all.quality = OS.get_environment("QUALITY") if OS.has_environment("QUALITY") else "high"
	Settings.changes += 1
	for i in 24: await get_tree().process_frame
	S = main.session
	main._on_menu("solo", {"name": "Bletz Holdings", "me": "Dana", "ceo": "engineer", "seed": 7, "klass": klass})
	for i in 30: await get_tree().process_frame
	P = main.fighter
	var st: Dictionary = S.state
	S.events.connect(func(news: Array) -> void:
		for e: Dictionary in news:
			if e.kind == "move" and e.get("what", "") == "flash":
				flashes += 1)
	var here: Vector2 = World.lair("hills") + Vector2(-58.0, 0.0)      # the road up the valley, well outside his arena
	for dy: float in [0.0, 5.0, -5.0, 10.0, -10.0, 15.0, -15.0]:        # a strip of open ground 28 m long
		var free := true
		for x in range(-2, 30, 2):
			for side: float in [-4.0, 0.0, 4.0]:
				free = free and not S.sim.foes.blocked(World.lair("hills") + Vector2(-58.0 + x, dy + side))
		if free:
			here = World.lair("hills") + Vector2(-58.0, dy)
			break
	P.pos = here
	at = here + Vector2(4, 0)
	await wait(1.5)
	var ids := []
	var spots := [Vector2(1.7, 0), Vector2(7, -2.5), Vector2(12, 2), Vector2(17, -1.5), Vector2(22, 2.5), Vector2(27, 0)]
	if klass == "gun":                    # they come at a Gunner, who flashes away from each
		spots = [Vector2(4, 0), Vector2(7, 1.5), Vector2(10, -1.5), Vector2(13, 1), Vector2(16, -1), Vector2(19, 0.5)]
	for p: Vector2 in spots:
		var id: int = S.sim.foes.spawn("crawler", here + p, 0)
		st.foes[id].hp = 5.0
		st.foes[id].max = 5.0
		S.sim.foes._mind(id, st.foes[id]).gap = 999.0      # they do not bite: the film is about the flash
		if klass != "gun":
			pins[id] = here + p           # a Gunner's come at them; the others stand where the chain will run
		ids.append(id)
	await wait(0.4)
	var first: Dictionary = st.foes[ids[0]]
	at = Vector2(first.x, first.y)
	film = true
	await wait(0.5)
	var taps := 0
	while nearest(ids) != 0 and taps < 24:
		var f: Dictionary = st.foes[nearest(ids)]
		at = Vector2(f.x, f.y)
		await wait(0.2)
		if st.foes.has(nearest(ids)):
			f = st.foes[nearest(ids)]
			at = Vector2(f.x, f.y)
		await tap("attack", 0.4)
		taps += 1
	await wait(1.4)
	film = false
	print("flash film %s: %d flashes, %d clicks, %d of %d dead, %d pictures" % [klass, flashes, taps, ids.filter(func(id: int) -> bool: return not st.foes.has(id) or st.foes[id].act == "dead").size(), ids.size(), n])
	await get_tree().process_frame
	get_tree().quit()
