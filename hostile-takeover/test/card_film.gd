extends Node
## A film of the cards for showing around: a pack ripped open and a build put together ("screens"), or cards going off in a fight ("fight").
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 60 res://test/card_film.tscn -- <folder> screens | fight <card,card>
## Writes numbered pictures: 30 a second for the screens, 20 a second for the fights. Nothing is saved: Session.folder is set to the picture folder.
var main
var S
var ui: UiRoot
var out := ""
var every := 2
var _n := 0
var _i := 0
var _at := Vector2(900, 500)


## Runs the game on for that long and films it
func roll(time: float, each := Callable()) -> void:
	for i in roundi(time * 60.0):
		if each.is_valid():
			each.call((i + 1) / (time * 60.0))
		_i += 1
		var take := _i % every == 0
		RenderingServer.render_loop_enabled = take
		if take:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%05d.jpg" % [out, _n], 0.92)
			_n += 1
		await get_tree().process_frame


func mouse(at: Vector2) -> void:
	_at = at
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	Input.parse_input_event(m)


func glide(to: Vector2, time := 0.4) -> void:
	var from := _at
	await roll(time, func(t: float) -> void: mouse(from.lerp(to, smoothstep(0.0, 1.0, t))))


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	Session.folder = out + "/save/"
	DirAccess.make_dir_recursive_absolute(Session.folder)
	RenderingServer.render_loop_enabled = false      # needs --fixed-fps: only the pictures are drawn, the game runs on
	main = load("res://main.tscn").instantiate()
	add_child(main)
	Settings._all.quality = "medium"
	Settings.changes += 1
	for i in 24: await get_tree().process_frame
	S = main.session
	main._on_menu("solo", {"name": "Bletz Holdings", "me": "Dana", "ceo": "engineer", "seed": 7, "klass": "blade"})
	for i in 150: await get_tree().process_frame
	ui = main.ui
	if a[1] == "screens":
		await _screens()
	else:
		await _fight(a[2].split(","))
	RenderingServer.render_loop_enabled = true
	get_tree().quit()


func _screens() -> void:
	var st: Dictionary = S.state
	var sim: Sim = S.sim
	var pid := ui.pid
	st.companies[ui.cid].deck_step = 2
	for id: String in ["fist", "boss", "copy", "bulls", "burn", "long", "zap", "jump"]:
		SimDeck.add(sim, pid, id, 1)
	SimPacks.give(sim, pid, "legend", "hills")
	# the land behind the screens is one picture, or every frame of this would draw it again
	RenderingServer.render_loop_enabled = true
	ui.visible = false
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var land := TextureRect.new()
	land.texture = ImageTexture.create_from_image(get_viewport().get_texture().get_image())
	var under := CanvasLayer.new()
	under.layer = -100
	under.add_child(land)
	add_child(under)
	ui.visible = true
	get_viewport().disable_3d = true

	ui.open_pack()
	mouse(Vector2(700, 300))
	await glide(Vector2(560, 260), 0.8)
	await glide(Vector2(520, 178), 0.4)
	ui._rip._drag = 520.0
	await roll(0.7, func(t: float) -> void:
		ui._rip.torn = 0.92 * t * t
		mouse(Vector2(520.0 + 240.0 * t * t, 178)))
	ui._rip._tear()
	await roll(1.6)
	for i in 3:
		await glide(ui._rip._cards[i].get_global_rect().get_center(), 0.25)
		ui._rip._turn(i)
		await roll(0.9 if i < 2 else 1.6)
	var c := ui._rip._cards[2].get_global_rect().get_center()
	await roll(3.0, func(t: float) -> void: mouse(c + Vector2(90.0 * sin(t * TAU), 130.0 * sin(t * TAU * 2.0))))
	ui._rip.close()

	ui.open("cards", "build")
	var P: UiDeck = ui._panels["cards"]
	await roll(0.8)
	var d: Dictionary = SimDeck.book(ui.my())
	for x: Array in [["fist", "attack"], ["boss", "attack"], ["copy", "attack"], ["bulls", "roll"], ["zap", "parry"], ["jump", "parry"]]:
		for k: Dictionary in d.bag:
			if k.id == x[0]:
				P.pick = k.c
		P.redo()
		await roll(0.25)
		P.press_slot(x[1])
		await roll(0.45)
	P.slot = "attack"
	P.pick = 0
	P.redo()
	await roll(2.0)


func _fight(ids: PackedStringArray) -> void:
	every = 3
	var st: Dictionary = S.state
	var P = main.fighter
	var here := Vector2.ZERO
	for dy: float in [0.0, 5.0, -5.0, 10.0, -10.0, 15.0, -15.0]:
		here = World.lair("hills") + Vector2(-58.0, dy)
		var free := true
		for x in range(-6, 14, 2):
			for side: float in [-4.0, 0.0, 4.0]:
				free = free and not S.sim.foes.blocked(here + Vector2(x, side))
		if free:
			break
	var stay := func(_t: float) -> void:
		P.hp = P.max_hp * 0.7
		P.pos = here
		mouse(main.view.world_to_screen(here + Vector2(4, 0), 0.0))
	for i in 90:
		stay.call(0.0)
		await get_tree().process_frame
	var pid := ui.pid
	for id in ids:
		for old: int in st.foes.keys():
			st.foes.erase(old)
		st.zones.clear()
		S.sim.foes.deck = DeckFx.fresh()
		var first := 0
		for s: Vector2 in [Vector2(2.6, 0), Vector2(4.5, -2.0), Vector2(5.0, 1.8), Vector2(7.5, -0.4), Vector2(1.5, 2.8)]:
			var fid: int = S.sim.foes.spawn("crawler", here + s, 0)
			st.foes[fid].hp = 60.0
			st.foes[fid].max = 60.0
			S.sim.foes._mind(fid, st.foes[fid]).gap = 999.0
			first = fid if first == 0 else first
		for i in 20:
			stay.call(0.0)
			await get_tree().process_frame
		SimDeck.book(st.players[pid]).on = {"attack": [{"c": 1, "id": id, "lv": 1}]}
		await roll(0.4, stay)
		DeckFx.used(S.sim.foes, pid, "attack", here + Vector2(2.6, 0), 0.0, first)
		await roll(2.6, stay)
