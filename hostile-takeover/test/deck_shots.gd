extends Node
## The card screens in the real game, with real commands: ripping a pack, the build, every card, and a trade with a friend. Lines that begin with FAIL are what to read.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 60 res://test/deck_shots.tscn -- <folder> [rip|build|trade]
## Nothing is saved: Session.folder is set to the picture folder. Only the pictures are drawn (render_loop_enabled), so it needs --fixed-fps.
var main
var S
var ui: UiRoot
var out := ""
var st: Dictionary
var pid := 0
var bad := 0


func ok(yes: bool, what: String) -> void:
	print("ok   " if yes else "FAIL ", what)
	bad += 0 if yes else 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func shot(name_: String) -> void:
	RenderingServer.render_loop_enabled = true
	await frames(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, name_], 0.92)
	RenderingServer.render_loop_enabled = false


## Lets the cards on screen be printed
func prints() -> void:
	RenderingServer.render_loop_enabled = true
	get_viewport().disable_3d = true
	for i in 240:
		await get_tree().process_frame
		if UiCard._busy.is_empty() and i > 12:
			print("ok   printed after %d pictures" % i)
			break
	get_viewport().disable_3d = OS.get_cmdline_user_args().size() > 1
	RenderingServer.render_loop_enabled = false


func mouse(at: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	Input.parse_input_event(m)
	get_viewport().warp_mouse(at)


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	var part := a[1] if a.size() > 1 else ""
	Session.folder = out + "/save_%s/" % part
	DirAccess.make_dir_recursive_absolute(Session.folder)
	RenderingServer.render_loop_enabled = false
	main = load("res://main.tscn").instantiate()
	add_child(main)
	Settings._all.quality = "low"
	Settings.changes += 1
	await frames(24)
	S = main.session
	main._on_menu("solo", {"name": "Bletz Holdings", "me": "Dana", "ceo": "engineer", "seed": 7, "klass": "blade"})
	await frames(90)
	ui = main.ui
	st = S.state
	pid = ui.pid
	var sim: Sim = S.sim
	st.companies[ui.cid].deck_step = 2
	ok(Packs.of(ui.my()).size() == 1, "a new game starts with a pack: %s" % [Packs.of(ui.my())])
	ok(SimDeck.can_change(st, pid) == "", "cards can change places where the game starts: %s" % SimDeck.can_change(st, pid))
	get_viewport().disable_3d = part != ""      # the land behind the screens takes most of the time
	if part in ["", "rip"]:
		await frames(150)
		if part == "": await shot("0_note")
		SimPacks.give(sim, pid, "legend", "hills")
		SimPacks.give(sim, pid, "rare", "farm")
		await frames(3)
		ui.open_pack()
		await frames(30)
		if part == "": await shot("1_pack")
		mouse(Vector2(600, 180))
		ui._rip._drag = 520.0
		ui._rip.torn = 0.55
		await frames(2)
		await shot("2_tearing")
		ui._rip._tear()
		await frames(14)
		if part == "": await shot("3_torn")
		await prints()
		await frames(40)
		ok(ui._rip.phase == "deal" and ui._rip._got.size() == 3, "three cards lie there")
		await shot("4_dealt")
		ui._rip._turn(0)
		await frames(50)
		ui._rip._turn(1)
		await frames(50)
		ui._rip._turn(2)
		await frames(34)
		await shot("5_legend")
		await frames(70)
		mouse(ui._rip._cards[2].get_global_rect().get_center() + Vector2(50, -60))
		await frames(20)
		await shot("6_open")
		ui._rip.close()
	var d: Dictionary = SimDeck.book(ui.my())
	for id: String in ["golem", "burn", "zap", "wide", "wide", "copy", "boom", "bulls", "moon", "jump", "grow", "gold", "cold", "hay"]:
		SimDeck.add(sim, pid, id, 1)
	var by := func(id: String) -> int:
		for x: Dictionary in d.bag:
			if x.id == id: return x.c
		return 0
	if part in ["", "build"]:
		ui.open("cards", "build")
		await frames(20)
		var P: UiDeck = ui._panels["cards"]
		for x: Array in [["burn", "attack"], ["boom", "attack"], ["wide", "attack"], ["golem", "roll"], ["grow", "roll"], ["zap", "parry"]]:
			P.pick = by.call(x[0])
			P.press_slot(x[1])
			await frames(12)
		ok(Deck.stack(ui.my(), "attack").size() == 3 and Deck.stack(ui.my(), "roll").size() == 2, "the cards are on their moves: %s" % [d.on])
		P.slot = "attack"
		P.pick = by.call("cold")
		P.redo()
		await frames(10)
		await prints()
		await shot("7_build")
		P.pick = 0
		P.redo()
		await frames(4)
		await shot("7b_says")
		var c: Array = P.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is UiCard)
		mouse(c[3].get_global_rect().get_center() + Vector2(20, -30))
		await frames(30)
		await prints()
		await shot("8_hover")
		ui.open("cards", "all")
		P._show = "hills"
		P.redo()
		await frames(10)
		await prints()
		await shot("9_all")
		ui.close_panel(P)
		SimPacks.give(sim, pid, "legend", "farm", false, "box")
		await frames(20)
		ok(ui._rip.visible and ui._rip.pack.kind == "legend", "the pack out of a boss's box comes into the hands by itself")
		ui._rip.close()
		await frames(5)
		get_viewport().disable_3d = false
		DeckFx.used(sim.foes, pid, "roll", main.fighter.pos, 0.0)
		await frames(90)
		await shot("c_pips")
	if part in ["", "trade"]:
		var other := 77
		st.players[other] = ui.my().duplicate(true)
		st.players[other].merge({"name": "Marlo", "on": true}, true)
		st.fighters[other] = st.fighters[pid].duplicate(true)
		st.players[other].erase("packs")
		st.players[other].deck = {"bag": [], "on": {}, "seen": {}}
		for id: String in ["reaper", "mud", "dog", "shell"]:
			SimDeck.add(sim, other, id, 1)
		var P: UiDeck = ui._panels["cards"]
		ui.open("cards", "trade")
		await frames(8)
		P._give = [by.call("golem")]
		P._want = [st.players[other].deck.bag[0].c]
		P.redo()
		await frames(6)
		await prints()
		await shot("a_trade")
		ok(SimDeck.command(sim, other, {"do": "ask", "to": pid, "give": [st.players[other].deck.bag[0].c, st.players[other].deck.bag[1].c], "want": [by.call("golem")]}) == "", "the friend asks")
		await frames(16)
		await prints()
		await shot("b_asked")
		ui.cmd("deck", {"do": "yes", "from": other})
		await frames(10)
		ok(d.bag.any(func(x: Dictionary) -> bool: return x.id == "reaper") and by.call("golem") == 0, "traded")
	print("problems: ", bad)
	RenderingServer.render_loop_enabled = true
	get_tree().quit()
