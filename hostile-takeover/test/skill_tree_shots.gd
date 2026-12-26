extends Node
## 6.3: pictures and clicks of the skill tree page.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 --fixed-fps 60 res://test/skill_tree_shots.tscn -- <folder>

const DIR := "user://test-tree/"
var bad := 0
var out := "user://"
var ui: UiRoot


func ok(yes: bool, what: String) -> void:
	print("ok   " if yes else "FAIL ", what)
	bad += 0 if yes else 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func shot(name_: String) -> void:
	ui._panels["skills"]._lit.clear()     # no light still on its way
	ui._panels["skills"].redo()
	await frames(3)
	RenderingServer.render_loop_enabled = true      # drawing is off between pictures: a computer without a graphics card is slow. Needs --fixed-fps
	await frames(5)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name_])
	RenderingServer.render_loop_enabled = false


func click(at: Vector2, twice := false) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.double_click = twice and down
		e.position = at
		get_viewport().push_input(e, true)
		await frames(2)
	await frames(4)


func knob(id: String) -> Control:
	for n: Node in ui._panels["skills"].find_children("*", "Control", true, false):
		if n.get_meta("skill", "") == id:
			return n
	return null


func btn(text: String) -> Button:
	for b: Button in ui._panels["skills"].find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			return b
	return null


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	Session.folder = DIR
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + f)
	var main: Node = load("res://main.tscn").instantiate()
	add_child(main)
	Settings._all.quality = "low"
	Settings.changes += 1
	Settings.put("ui_scale", 1.0)
	await frames(20)
	ui = main.ui
	main._on_menu("solo", {"name": "Grindstone Global", "me": "Dana", "ceo": "lawyer", "rivals": 0, "seed": 7, "slot": 1, "klass": "blade"})
	await frames(30)
	var sim: Sim = main.session.sim
	var c: Dictionary = sim.state.companies[main.session.my_cid]
	var p: Dictionary = sim.state.players[main.session.my_pid]
	sim.state.guide_done = true
	ui.goals.hidden = true
	main.process_mode = Node.PROCESS_MODE_DISABLED
	main._prompt.visible = false          # it would hide by itself, but the game stands still
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	ui.send = func(what: String, a: Dictionary) -> void:
		ui.show_reply(sim.command(main.session.my_pid, what, a))
		ui.show_state(sim.state)
	c.level = 12
	c.xp = 210.0
	c.cash = 24000.0
	p.points = 12
	ui.show_state(sim.state)
	ui.open("skills")
	await frames(8)
	await shot("1_fresh")
	await click(knob("blade_w1").get_global_rect().get_center())
	ok(btn("Learn") != null, "a click picks a skill")
	await click(btn("Learn").get_global_rect().get_center())
	ok(p.skills.has("blade_w1") and p.points == 11, "Learn learns it")
	await click(knob("blade_w2").get_global_rect().get_center(), true)
	ok(p.skills.has("blade_w2"), "a double click learns too")
	await click(knob("blade_s4").get_global_rect().get_center(), true)
	ok(not p.skills.has("blade_s4") and p.points == 10, "but not what is locked")
	await shot("2_locked")
	for id: String in ["blade_s1", "blade_v1", "blade_w2a", "blade_w3", "blade_s2b", "blade_v2"]:
		await click(knob(id).get_global_rect().get_center(), true)
	ok(p.skills.size() == 8 and p.points == 3, "eight learned (%s)" % [p.points])
	await click(knob("blade_w4").get_global_rect().get_center())
	await shot("3_some")
	ok(btn("Start over...") != null, "starting over is there")
	await click(btn("Start over...").get_global_rect().get_center())
	await shot("4_start_over")
	await click(btn("Yes, start over").get_global_rect().get_center())
	ok(p.skills.is_empty() and p.points == 12, "and gives the points back")
	for f: String in ["gun", "blast", "engineer", "medic", "mage"]:
		Gear.change(p, c, f)
		p.skills = {}
		for id: String in SkillTree.nodes(f):
			if id.right(2) != "v4":
				p.skills[id] = 1
		p.points = 3
		ui.show_state(sim.state)
		ui._panels["skills"].redo()
		await shot("5_" + f)
	for z: Array in [["small", 1280, 720, 1.0], ["tiny", 1280, 720, 1.5]]:
		get_window().size = Vector2i(z[1], z[2])
		Settings.put("ui_scale", z[3])
		ui.apply_scale()
		await frames(12)
		ui._panels["skills"].redo()
		await shot("6_" + z[0])
	Settings.put("ui_scale", 1.0)
	print("problems: ", bad)
	get_tree().quit(1 if bad else 0)
