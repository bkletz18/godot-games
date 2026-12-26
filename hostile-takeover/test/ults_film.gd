extends "moves_film.gd"
## Films the six ultimates and the six drawn attacks with real key presses, and saves pictures <id>_000.jpg, <id>_001.jpg ...
## xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 60 res://test/ults_film.tscn -- <folder> <id,id,...|all>
## EVERY=n keeps one frame in n (3).
const OF := {"cuts": "blade", "dash": "blade", "storm": "gun", "marks": "gun", "carpet": "blast", "trail": "blast", "mech": "engineer", "wire": "engineer", "nobody": "medic", "rounds": "medic", "dragon": "mage", "spines": "mage"}
var _name := ""
var _shot := 0
var _every := 3


func _process(_d: float) -> void:
	tick += 1
	var now := film and tick % _every == 0
	RenderingServer.render_loop_enabled = now
	get_viewport().disable_3d = not now
	if now:
		RenderingServer.frame_post_draw.connect(func() -> void:
			get_viewport().get_texture().get_image().save_jpg("%s/%s_%03d.jpg" % [out, _name, _shot], 0.93)
			_shot += 1, CONNECT_ONE_SHOT)


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	Session.folder = out + "/"
	_every = int(OS.get_environment("EVERY")) if OS.has_environment("EVERY") else 3
	main = load("res://main.tscn").instantiate()
	add_child(main)
	Settings._all.quality = "high"
	Settings.changes += 1
	for i in 24: await get_tree().process_frame
	S = main.session
	main._on_menu("solo", {"name": "Bletz Holdings", "me": "Dana", "ceo": "consultant", "seed": 7, "klass": "mage"})
	for i in 30: await get_tree().process_frame
	P = main.fighter
	for c in main.get_children():
		if c is CanvasLayer:
			c.visible = false
	var here: Vector2 = World.lair("hills") + Vector2(-6.0, 11.0)
	P.pos = here
	at = here + Vector2(5, 0)
	await wait(1.0)
	for id: String in (OF.keys() if a[1] == "all" else Array(a[1].split(","))):
		await _one(id, here)
		print("%s: %d pictures" % [id, _shot])
	get_tree().quit()


func _one(id: String, here: Vector2) -> void:
	var st: Dictionary = S.state
	for fid: int in st.foes.keys():
		if st.foes[fid].kind != "warden":
			st.foes.erase(fid)
	st.zones.clear()
	var ids := []
	for p: Vector2 in [Vector2(4.5, -1.2), Vector2(5.5, 1.0), Vector2(7.5, -0.3), Vector2(3.4, 2.6), Vector2(8.5, 2.0)]:
		ids.append(spawn("crawler", here + p))
		st.foes[ids[-1]].hp = 1500.0
	P.pos = here
	var k: String = OF[id]
	var who: Dictionary = st.players[S.my_pid]
	who.klass = k
	who.weapon = Gear.STARTERS[k].weapon
	who.gun = Gear.STARTERS[k].gun
	who.item = 0
	who.gun_item = 0
	S.sim.foes.mv.bars.clear()
	S.sim.foes.ult_end.clear()                # no rest between two ultimates
	S.sim.foes.mv.nobody.clear()
	at = here + Vector2(5.5 if not id in ["carpet", "dragon"] else 2.0, 0)
	await wait(0.7)
	P.ult = 100.0
	_name = id
	_shot = 0
	film = true
	match id:
		"cuts":
			await tap("ultimate", 0.2)
			var n_ := 0
			while P.act == "cuts":
				n_ += 1
				var f: Dictionary = st.foes.get(ids[n_ % ids.size()], {})
				if not f.is_empty():
					at = Vector2(f.x, f.y)
				await wait(0.2)
			while P.act == "sheathe" and P.act_t < Fighter.SHEATHE_AT - 0.03:
				await wait(1.0 / 60.0)
			await tap("attack", 1.5)
		"storm":
			at = here + Vector2(7, -3)
			await tap("ultimate", 0.5)
			await sweep([here + Vector2(8, 3), here + Vector2(8, -2)], 1.0)
			await wait(0.4)
		"nobody":
			await tap("ultimate", 2.6)
		"carpet", "dragon", "mech":
			at = here + Vector2(2.0 if id != "mech" else 5.0, 0)
			await tap("ultimate", 0.1)
			if id != "mech":
				await sweep([here + Vector2(6, 0.5), here + Vector2(11, 0.5)], 0.4)
			var t := 0.0
			while P.act == "call" and t < 3.0:
				await wait(1.0 / 60.0)
				t += 1.0 / 60.0
			await wait(1.4 if id == "carpet" else 2.4)
			if id == "carpet":
				await tap("attack", 1.3)
		"marks":
			press("draw")
			await wait(0.1)
			for fid: int in ids.slice(0, 4):
				await sweep([Vector2(st.foes[fid].x, st.foes[fid].y)], 0.18)
				await wait(0.08)
			press("draw", false)
			await wait(1.4)
		_:
			at = here + Vector2(2.0, 0)
			press("draw")
			await wait(0.1)
			await sweep([here + Vector2(5, 0), here + Vector2(8.5, 0.5), here + Vector2(9, 3)], 0.22)
			press("draw", false)
			await wait(1.9)
	film = false
	await wait(0.6)
