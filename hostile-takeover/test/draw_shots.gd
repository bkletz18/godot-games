extends Node
## Pictures and drawing costs of the real game in fixed scenes, on the same seed. Runs on version 3.1 too, for comparing.
## Args after --: <prefix> <scene,scene,...>   Scenes: title low build fight rift hills hills2 edge boss
var main: Node
var pre := "x"
var S: Object

func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func shot(id: String) -> void:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.save_png("/tmp/w_draw_out/%s_%s.png" % [pre, id])
	var i := func(k: int) -> float: return RenderingServer.get_rendering_info(k)
	var most := 0.0
	var sum := 0.0
	for k in 20:
		await get_tree().process_frame
		most = maxf(most, main.view.frame_ms)
		sum += main.view.frame_ms
	print("COST %s %s draws %d prims %d objects %d texMB %.1f bufMB %.1f script ms %.2f (most %.2f) size %s" % [pre, id, i.call(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), i.call(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		i.call(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), i.call(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0, i.call(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0, sum / 20.0, most, im.get_size()])


func go(at: Vector2) -> void:
	main.fighter.pos = at
	await wait(1.6)


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	pre = a[0] if a.size() > 0 else "x"
	var list: PackedStringArray = (a[1] if a.size() > 1 else "low").split(",")
	main = load("res://main.tscn").instantiate()
	add_child(main)
	for i in range(2, a.size()):                      # name=value settings
		Settings.put(a[i].get_slice("=", 0), str_to_var(a[i].get_slice("=", 1)))
	await wait(0.5)
	S = main.session
	if "title" in list:
		await shot("title")
	if "settings" in list:
		main.ui._settings.open("graphics")
		await wait(0.6)
		await shot("settings")
		main.ui._settings.close()
	var t := Time.get_ticks_msec()
	main._on_menu("solo", {"name": "Bletz", "ceo": "engineer", "rivals": 2, "seed": 7})
	print("start ms ", Time.get_ticks_msec() - t)
	await wait(1.0)
	var c: Dictionary = S.state.companies[S.my_cid]
	c.cash = 90000.0
	var home := Vector2i((main._home() / 2.0).floor())
	for kind: String in ["generator", "farm", "field", "field", "field", "field", "drill", "refinery", "kitchen", "factory", "tower", "barracks", "warehouse", "fence", "fence", "fence"]:
		var done := false
		for r in range(2, 22):
			for y in range(-r, r + 1):
				for x in range(-r, r + 1):
					if not done and maxi(absi(x), absi(y)) == r and Checks.can_build(S.state, main.world, S.my_cid, kind, home.x + x, home.y + y) == "":
						done = S.sim.command(S.my_cid, "build", {"kind": kind, "x": home.x + x, "y": home.y + y}) == ""
	for i in 600:
		S.sim.step(1.0 / 30.0)
	c.cash = 90000.0
	var home_at: Vector2 = main._home()
	for scene in list:
		main.fighter.hp = 100.0
		match scene:
			"low":
				await go(home_at + Vector2(3, 1))
				await shot("low")
			"build":
				await go(home_at)
				main.ui.open("build")
				main.ui.pick_build("generator")
				await wait(1.8)
				await shot("build")
				main.ui.stop_building()
				main.ui.close_panel(main.ui._panels["build"])
				await wait(1.0)
			"fight":
				await go(main._portal() + Vector2(6, 12))
				await foes(["brute", "crawler", "spitter", "bulwark", "stalker"])
				await shot("fight")
				clear()
			"rift":
				await go(main._portal() + Vector2(0, -8))
				S.state.boss = 0
				S.sim.command(S.my_cid, "rift", {"what": "enter"})
				await wait(2.5)
				await shot("rift")
			"hills":
				await go(spot("hills", 0))
				await shot("hills")
			"hills2":
				await go(spot("hills", 1))
				await shot("hills2")
			"edge":
				await go(spot("edge", 0))
				await shot("edge")
			"hillfight":
				await go(spot("hills", 0))
				await foes(["brute", "crawler", "spitter", "bulwark", "needler"])
				await shot("hillfight")
				clear()
	if "boss" in list:                                # another game after this one, and the quality changed in the middle of it
		main._on_menu("menu", {})
		await wait(0.4)
		for b: String in ["repo", "board"]:
			main._on_menu("practice", {"name": "Bletz", "ceo": "engineer", "boss": b})
			for i in 8:
				await wait(0.5)
				main.fighter.hp = 100.0
			Settings.put("quality", "medium" if b == "repo" else "low")
			await wait(0.6)
			await shot("boss_" + b)
			main._on_menu("menu", {})
			await wait(0.4)
	print("DONE")
	get_tree().quit()


func foes(kinds: Array) -> void:
	var k := 0
	for kind: String in kinds:
		S.sim.foes.spawn(kind, main.fighter.pos + Vector2.from_angle(k * TAU / kinds.size() + 0.4) * 6.0, 0)
		k += 1
	for i in 40:
		main.fighter.hp = 100.0
		await wait(0.05)


func clear() -> void:
	for fid: int in S.state.foes.keys():
		S.state.foes.erase(fid)


## A free place: "hills" the highest open ground on a step, "edge" beside a closed region
func spot(what: String, n: int) -> Vector2:
	var w: Object = main.world
	var best := Vector2(60, 60)
	var top := -1.0
	var c0: Vector2i = Defs.CLAIMS
	var x0 := 100 if c0.x > 12 else 4
	var x1 := (190 if c0.x > 12 else 92)
	for y in range(6, 66, 1):
		for x in range(x0, x1, 1):
			if w.blocked(x, y) or w.blocked(x + 1, y) or w.blocked(x, y + 1):
				continue
			var s := 0.0
			var p := Vector2(x + 0.5, y + 0.5) * 2.0
			if what == "edge":
				s = y if absi(x - 130) < 20 else 0
			elif w.has_method("height"):
				var h0: float = w.height(p)
				s = h0 * (0.3 if n == 0 else 0.0) + absf(w.height(p + Vector2(0, -9)) - h0) + absf(w.height(p + Vector2(8, 0)) - h0) * 0.7 + absf(w.height(p + Vector2(-8, 4)) - h0) * 0.7
			if s > top:
				top = s
				best = p
	return best
