extends Node
## Pictures of the company files (sim/files.gd) in a solo game: 1 the Venture panel, 2 the files page at the start, 3 the marker on the way, 4 a file is
## found, 5 its page, 6 the third opens the lair, 7 the map,
## 8 the lair while it is sealed, 9 the fourth, 10 the page with four.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 --fixed-fps 60 res://test/files_shots.tscn -- <folder>
const Raid := preload("res://sim/raid.gd")
var main: Node
var out := ""


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://"
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://main.tscn").instantiate()
	add_child(main)
	Settings._all.quality = "low"
	Settings.changes += 1
	_draw(false)
	await _frames(20)
	seed(1)
	main._on_menu("solo", {"name": "Grindstone Global", "me": "Dana", "ceo": "", "klass": "blade", "rivals": 0, "seed": 7})
	await _frames(20)
	var sim: Sim = main.session.sim
	var st := sim.state
	var ui: UiRoot = main.ui
	var pid: int = main.session.my_pid
	var cid: int = main.session.my_cid
	st.guide_done = true
	st["work"] = {"offer": [], "pick": "none"}
	st.companies[cid].cash = 9000.0
	# everything up to the camp and the mortar stands, and the files are the next step
	var hq: Dictionary = st.builds[sim.hq_bid(cid)]
	Raid.take(sim)
	st.files.free = false
	for kind: String in ["factory", "camp", "mortar"]:
		var id: int = 90000 + st.builds.size()
		var b: Dictionary = hq.duplicate(true)
		var spot := Vector2i(((World.lair("hills") + Vector2(34, 6 + 8 * int(kind == "mortar"))) / Defs.CELL).floor()) if kind != "factory" else Vector2i(int(hq.x) + 5, int(hq.y))
		b.merge({"kind": kind, "x": spot.x, "y": spot.y, "make": "", "next": "", "level": 0, "hp": float(Defs.BUILDS[kind].hp), "short": "", "load": {}, "store": {}}, true)
		st.builds[id] = b
	Sim.Files.find(sim, "box", pid, main.fighter.pos)
	await _frames(400)
	await _shot("0", true)
	ui.open("chapter")
	await _shot("1")
	ui.toggle("venture")
	ui.open("files")
	await _shot("2")
	ui.toggle("files")
	var way: Vector2 = Sim.Files.nearest(st, cid, Raid.middle(st)).at
	main.fighter.pos = Raid.middle(st) + Vector2(0, 4)
	await _frames(60)
	await _shot("3")
	Sim.Files.find(sim, "nest", pid, way)
	await _frames(20)
	await _shot("4", true)
	await _frames(300)
	ui.open("files")
	await _shot("5")
	ui.toggle("files")
	ui.toggle("map")
	await _shot("7")
	ui.toggle("map")
	main.fighter.pos = World.lair("hills") + Vector2(2, 6)
	await _frames(120)
	sim.foes.damage(int(st.regions.hills.fid), 50.0, pid, 0.0, "melee")
	await _frames(20)
	await _shot("8")
	Sim.Files.find(sim, "leader", pid, way)
	await _frames(20)
	await _shot("6", true)
	Sim.Files.find(sim, "nest2", pid, way)      # the fourth and the page after it
	await _frames(20)
	await _shot("9", true)
	ui.open("files")
	await _shot("10")
	get_tree().quit()


## Nothing is drawn while the game only plays: there is no graphics card where this runs.
func _draw(on: bool) -> void:
	RenderingServer.render_loop_enabled = on
	get_viewport().disable_3d = not on


func _frames(n: int) -> void:
	for k in n:
		if main.fighter != null:
			main.fighter.hp = main.fighter.max_hp
		await get_tree().process_frame


func _shot(name_: String, banner := false) -> void:
	_draw(true)
	for k in 12:                          # words fade by the real clock, and a frame takes long here
		if main.ui._hud._banner_at > 0.0:
			main.ui._hud._banner_at = maxf(main.ui._hud._banner_at, UiHud._now() - 1.0) if banner else -99.0
		await _frames(1)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name_])
	print("shot ", name_)
	_draw(false)
