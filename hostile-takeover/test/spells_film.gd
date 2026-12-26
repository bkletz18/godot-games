extends "moves_film.gd"
## Films spells: every id given is cast once at a small group, by the real rules, and saved as pictures <id>_00.jpg, <id>_01.jpg ...
## xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 60 res://test/spells_film.tscn -- <folder> <id,id,...|all>
## EVERY=n keeps one frame in n (4), LONG=seconds each is filmed (1.6), BARE=1 leaves out the enemies.
var _name := ""
var _shot := 0
var _every := 4


func _process(_d: float) -> void:
	tick += 1
	var now := film and tick % _every == 0
	RenderingServer.render_loop_enabled = now
	get_viewport().disable_3d = not now
	if now:
		RenderingServer.frame_post_draw.connect(func() -> void:
			get_viewport().get_texture().get_image().save_jpg("%s/%s_%02d.jpg" % [out, _name, _shot], 0.93)
			_shot += 1, CONNECT_ONE_SHOT)


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	Session.folder = out + "/"
	_every = int(OS.get_environment("EVERY")) if OS.has_environment("EVERY") else 4
	var long := float(OS.get_environment("LONG")) if OS.has_environment("LONG") else 1.6
	main = load("res://main.tscn").instantiate()
	add_child(main)
	Settings._all.quality = OS.get_environment("QUALITY") if OS.has_environment("QUALITY") else "high"
	Settings.changes += 1
	for i in 24: await get_tree().process_frame
	S = main.session
	main._on_menu("solo", {"name": "Bletz Holdings", "me": "Dana", "ceo": "consultant", "seed": 7, "klass": "mage"})
	for i in 30: await get_tree().process_frame
	P = main.fighter
	for c in main.get_children():
		if c is CanvasLayer:
			c.visible = false
	var st: Dictionary = S.state
	var here: Vector2 = World.lair("hills") + Vector2(-6.0, 11.0)
	P.pos = here
	at = here + Vector2(5, 0)
	await wait(1.0)
	var ids: Array = Gear.SPELLS.keys() if a[1] == "all" else Array(a[1].split(","))
	for id: String in ids:
		for fid: int in st.foes.keys():
			if st.foes[fid].kind != "warden":
				st.foes.erase(fid)
		st.zones.clear()
		if not OS.has_environment("BARE"):
			for p: Vector2 in [Vector2(4.5, -1.2), Vector2(5.5, 1.0), Vector2(7.5, -0.3), Vector2(3.0, 2.6)]:
				var fid := spawn("crawler", here + p)
				st.foes[fid].hp = 400.0
		P.pos = here
		P.mana = P.max_mana
		var who: Dictionary = st.players[S.my_pid]
		var k: String = Gear.SPELLS[id].klass
		if k in Gear.STARTERS:
			who.klass = k
			who.weapon = Gear.STARTERS[k].weapon
			who.gun = Gear.STARTERS[k].gun
			who.item = 0
			who.gun_item = 0
		who.spells = [id, "", "", ""]
		if not id in st.companies[who.cid].known_spells:
			st.companies[who.cid].known_spells.append(id)
		S.sim.foes.manas.erase(S.my_pid)
		at = here + Vector2(5.5, 0)
		await wait(0.4)
		P.mana = P.max_mana
		_name = id
		_shot = 0
		film = true
		await tap("spell_1", long)
		film = false
		print("%s: %d pictures" % [id, _shot])
	get_tree().quit()
