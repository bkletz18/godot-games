extends Node
## The page "While you were away" in a running game, at two sizes.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 --fixed-fps 60 res://test/ui_catchup.tscn -- <folder>
## Set XDG_DATA_HOME: it starts a solo game (saves go to user://test-catchup/).

const DIR := "user://test-catchup/"
var bad := 0


func ok(yes: bool, what: String) -> void:
	print("ok   " if yes else "FAIL ", what)
	bad += 0 if yes else 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func texts(from: Node) -> String:
	var all: PackedStringArray = []
	for l in from.find_children("*", "", true, false):
		if (l is Label or l is Button) and l.is_visible_in_tree():
			all.append(l.text)
	return "\n".join(all)


func picks(p: Node) -> Array:
	return p.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return b.has_meta("pick") and b.is_visible_in_tree())


func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://"
	DirAccess.make_dir_recursive_absolute(out)
	DirAccess.make_dir_recursive_absolute(DIR)
	Session.folder = DIR
	var main: Node = load("res://main.tscn").instantiate()
	add_child(main)
	Settings._all.quality = "low"
	Settings.changes += 1
	Settings.put("ui_scale", 1.0)
	await frames(20)
	var ui: UiRoot = main.ui
	main._on_menu("solo", {"name": "Grindstone Global", "me": "Dana", "ceo": "engineer", "rivals": 0, "seed": 7, "slot": 1, "klass": "gun"})
	await frames(30)
	var sim: Sim = main.session.sim
	var st := sim.state
	var pid: int = main.session.my_pid
	var page: UiPanel = ui._panels["catchup"]
	st.guide_done = true
	ok(not page.visible and not ui._hud._missed_x.visible, "a new game shows no page and no button")
	# the others play on without Dana. Ann carries five class items and knows a special move
	var ann := sim.add_player(1, "Ann", "", "blade")
	st.players[ann].kit = ["edge", "guard", "plate", "edge", "guard"]
	SimHunt.teach(sim, ann, "slash", Vector2.ZERO)
	sim.drop_player(pid)
	SimCatchup.box(sim, 1, "warden", 3)
	SimCatchup.box(sim, 1, "warden", 4)
	SimCatchup.quest(sim, ann, "bills")
	while st.companies[1].level < 5:
		SimGrowth.add_xp(sim, 1, 50.0, "test")
	st.companies[1].bosses += 2
	st.t += 2700.0
	sim.add_player(1, "Dana", "", "gun")
	for i in 200:
		await get_tree().process_frame
		if page.visible:
			break
	await frames(10)
	ok(page.visible, "it opens by itself")
	for size: Array in [["big", 1600, 900], ["small", 1280, 720]]:
		get_window().size = Vector2i(size[1], size[2])
		ui.apply_scale()
		await frames(20)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/catchup_%s.png" % [out, size[0]])
		ok(page.scroll.get_v_scroll_bar().max_value <= page.scroll.size.y + 1.0, "%s: everything fits without scrolling" % size[0])
	var t := texts(page)
	print(t)
	ok("While you were away" in t and "45 minutes" in t and "level 1 to 5" in t and "beat 2 bosses" in t, "it tells what the team did")
	ok("4 skill points" in t and "on loan" in t and "town quest" in t and SimHunt.Specials.title("slash") in t, "and what you got")
	ok(picks(page).size() == 2 and ui._hud._missed_x.visible and ui._hud._missed_x.badge == 2, "two things to pick from, and the button counts two boxes")
	var id: String = picks(page)[0].get_meta("pick")
	picks(page)[0].pressed.emit()
	await frames(30)
	ok(Boons.has(st.players[pid], id) and picks(page).size() == 2 and ui._hud._missed_x.badge == 1, "a click takes it, and the next box comes")
	ui.close_panel(page)
	await frames(60)
	ok(not page.visible, "closed, it stays closed")
	ui._hud._missed_x.pressed.emit()
	await frames(20)
	ok(page.visible and "Missed packages" in texts(page), "the button brings the last box back")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/catchup_last.png" % out)
	picks(page)[0].pressed.emit()
	await frames(30)
	ok(picks(page).is_empty() and not ui._hud._missed_x.visible, "then the button is gone")
	print("ui_catchup: ", "all fine" if bad == 0 else "%d FAILED" % bad)
	get_tree().quit(1 if bad else 0)
