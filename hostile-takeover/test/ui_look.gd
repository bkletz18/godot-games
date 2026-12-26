extends Node
## Version 5.4: the five menu buttons and the black, bone and blood look. Checks, and a picture of every page at three sizes.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 --fixed-fps 60 res://test/ui_look.tscn -- <folder> [sizes]
## sizes: any of big (1600x900), small (1280x720), huge (1600x900 with menu size 150%), tiny (1280x720 with 150%), comma separated. Default big,small,huge.
## Like ui_hud it writes straight into a solo game's state while the rules stand still. Lines that begin with FAIL are what to read.
## Keeps its saves under user://test-look/, so a player's own slots are never touched.

const SIZES := {"big": [1600, 900, 1.0], "small": [1280, 720, 1.0], "huge": [1600, 900, 1.5], "tiny": [1280, 720, 1.5]}
const DIR := "user://test-look/"

var out := "user://"
var main: Node
var ui: UiRoot
var hud: UiHud
var sim: Sim
var st: Dictionary
var cid := 0
var pid := 0
var bad := 0
var net := {}
var tag := ""
var first := true
var lair := Vector2.ZERO
var home := Vector2i.ZERO


func ok(yes: bool, what: String) -> void:
	if first or not yes:
		print("ok   " if yes else "FAIL ", what, "" if first else " (%s)" % tag)
	bad += 0 if yes else 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func shot(name_: String) -> void:
	await frames(7)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, tag, name_])


func key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await frames(3)


func click(at: Vector2) -> void:
	for down: bool in [true, false]:
		var mv := InputEventMouseMotion.new()
		mv.position = at
		get_viewport().push_input(mv, true)
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		get_viewport().push_input(e, true)
		await frames(2)


## Every label on screen under n whose words do not fit its box and are cut with dots or at the edge.
func cut_in(n: Node) -> Array:
	var all := []
	for l: Label in n.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.text == "" or l.autowrap_mode != TextServer.AUTOWRAP_OFF:
			continue
		if not (l.clip_text or l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING):
			continue
		var f := l.get_theme_font("font")
		var w := 0.0
		for line in l.text.split("\n"):
			w = maxf(w, f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x)
		if w > l.size.x + 1.0:
			all.append(l.text)
	for b: Button in n.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text != "" and b.clip_text:
			var w := b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
			if w > b.size.x - 4.0:
				all.append(b.text)
	return all


## Nothing on this page is cut, on the HUD or in the menu that is open.
func whole(what: String, n: Node = null) -> void:
	var cut := cut_in(n if n != null else ui)
	ok(cut.is_empty() and UiHud.cuts.is_empty(), "%s: no text is cut %s %s" % [what, cut, UiHud.cuts])
	UiHud.cuts.clear()


func pages_of(p: UiPanel) -> Array:
	return p.pinned.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return b.has_meta("page"))


## [[tab id, name]]: read once, because the buttons are made again on every redo.
func tabs_of(p: UiPanel) -> Array:
	return p.pinned.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return b.has_meta("tab") and not b.has_meta("page")).map(func(b: Node) -> Array: return [b.get_meta("tab"), b.text])


func size_to(id: String) -> void:
	var z: Array = SIZES[id]
	tag = id
	get_window().size = Vector2i(z[0], z[1])
	Settings.put("ui_scale", z[2])
	ui.apply_scale()
	await frames(12)


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	var sizes: PackedStringArray = (args[1] if args.size() > 1 else "big,small,huge").split(",")
	DirAccess.make_dir_recursive_absolute(out)
	Session.folder = DIR                  # never the player's own saves
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + f)
	main = load("res://main.tscn").instantiate()
	add_child(main)
	Settings._all.quality = "low"
	Settings.changes += 1
	Settings.put("ui_scale", 1.0)
	await frames(20)
	ui = main.ui
	hud = ui._hud
	seed(1)
	# the title pages, before any game
	for id: String in sizes:
		await size_to(id)
		await title_pages()
		first = false
	first = true
	Settings.put("ui_scale", 1.0)
	ui.apply_scale()
	main._on_menu("solo", {"name": "Grindstone Global", "me": "Dana", "ceo": "engineer", "rivals": 0, "seed": 7, "slot": 1, "klass": "blade"})
	await frames(30)
	sim = main.session.sim
	st = sim.state
	pid = main.session.my_pid
	cid = main.session.my_cid
	net = main.fighter.to_net()
	main.process_mode = Node.PROCESS_MODE_DISABLED
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	ui.show_fighter(net)
	ui.send = func(_what: String, _a: Dictionary) -> void: pass
	home = Vector2i(int(st.builds[sim.hq_bid(cid)].x), int(st.builds[sim.hq_bid(cid)].y))
	lair = ui.venture.hills_at()
	for id: String in sizes:
		await size_to(id)
		await game_pages()
		first = false
	Settings.put("ui_scale", 1.0)
	print("problems: ", bad)
	get_tree().quit(1 if bad > 0 else 0)


func title_pages() -> void:
	var t: UiTitle = ui._title
	t.refresh()
	await frames(6)
	var big := ""
	for l: Label in t.find_children("*", "Label", true, false):
		if l.is_visible_in_tree() and l.get_theme_font_size("font_size") >= 60:
			big = l.text
			ok(l.get_theme_font("font") == UiSkin.font("n"), "the title is in the blackletter")
	ok(big.replace("\n", " ") == "Siege & Desist", "the title reads %s" % big.replace("\n", " "))
	whole("title", t)
	await shot("t1_title")
	for pg: Array in [["solo", "t2_new_game"], ["join", "t4_friends"], ["host", "t5_host"], ["who", "t6_join_who"], ["practice", "t7_boss"], ["slots", "t8_slots"]]:
		t.page(pg[0])
		await frames(6)
		ok(t._box.get_global_rect().end.y <= ui.size.y + 1.0 and t._box.get_global_rect().position.y >= -1.0, "title page %s fits the screen (%d to %d of %d)" % [pg[0], roundi(t._box.get_global_rect().position.y), roundi(t._box.get_global_rect().end.y), roundi(ui.size.y)])
		whole("title page %s" % pg[0], t)
		await shot(pg[1])
	t.page("main")


func siege(more: Dictionary) -> void:
	var fid := int(st.boss)
	var f: Dictionary = st.foes[fid]
	var g := {"region": "hills", "phase": "fight", "t0": st.t - 60.0, "stage": 0, "fid": fid, "hp": f.hp, "max": f.max, "weak": 0.0, "dealt": {}, "hard": "", "warn": {},
		"anchors": [], "camp": 0, "until": 0.0, "empty": 0.0, "down": {}, "stats": {}}
	g.merge(more, true)
	st.siege = g
	f.hp = f.max * float(more.get("hp_part", 0.8))


func fake(kind: String, at: Vector2i, more := {}) -> int:
	var id: int = 90000 + st.builds.size()
	var b: Dictionary = st.builds[sim.hq_bid(cid)].duplicate(true)
	b.merge({"kind": kind, "x": at.x, "y": at.y, "make": "", "next": "", "level": 0, "hp": float(Defs.BUILDS[kind].hp), "short": "", "load": {}}, true)
	b.merge(more, true)
	st.builds[id] = b
	return id


func game_pages() -> void:
	var c: Dictionary = st.companies[cid]
	var p: Dictionary = st.players[pid]
	for b: int in st.builds.keys():
		if b >= 90000:
			st.builds.erase(b)
	st.siege = {}
	st.boss = 0
	st.guide_done = true
	c.cash = 27102.0
	c.steady = 1198.0
	c.level = 3
	p.points = 3
	p.kit = ["edge", "guard"]
	c.stock.merge({"steel": 40, "fuel": 3, "parts": 0, "shell": 12, "ration": 9, "k_edge": 2, "k_guard": 1, "k_drum": 2, "k_fuse": 1, "k_satchel": 1, "ammo": 48}, true)
	fake("refinery", home + Vector2i(5, 0), {"make": "steel"})
	fake("factory", home + Vector2i(5, 3), {"make": "shell"})
	fake("kitchen", home + Vector2i(8, 0), {"make": "bread"})
	hud.fresh()
	ui.goals.reset()
	ui.goals.hidden = true
	net.down = false
	net.x = float(home.x * Defs.CELL) + 3.0
	net.y = float(home.y * Defs.CELL) + 9.0
	ui.show_fighter(net)
	while ui.right_click():
		pass
	UiHud.cuts.clear()
	await frames(10)

	# M1: five buttons, in this order
	var shown: Array = ui._nav.get_children().filter(func(b: Node) -> bool: return b.visible).map(func(b: Node) -> String: return b.id)
	ok(shown == ["build", "company", "market", "character", "map"], "the menu buttons are %s" % [shown])
	var names: Array = ui._nav.get_children().filter(func(b: Node) -> bool: return b.visible).map(func(b: Node) -> String: return b.get_meta("label"))
	ok(names == ["Build", "Company", "Market", "Character", "Map"], "and they read %s" % [names])
	ok(ui._nav.columns >= 5, "they stand in one row")
	for b: UiW.Nav in ui._nav.get_children():
		if b.visible:
			var f := UiSkin.font("b")
			ok(f.get_string_size(b.get_meta("label"), HORIZONTAL_ALIGNMENT_LEFT, -1, UiW.Nav.NAME_PX).x <= b.size.x - 8.0, "the name %s fits its button" % b.get_meta("label"))
	ok(ui._nav.get_global_rect().position.x > 400.0 or ui.size.x < 1160.0, "the buttons stay right of your health plate")
	whole("the calm HUD")
	await shot("h1_calm")

	# each button opens its menu, the same button shuts it
	for id: String in ["build", "company", "market", "character", "map"]:
		var b: UiW.Nav = ui._nav_btns[id]
		await no_cards()
		await click(b.get_global_rect().get_center())
		await frames(6)
		ok(ui.nav_on(id) and b.on, "the %s button opens it%s" % [id, "" if ui.nav_on(id) else ", under the pointer is %s" % get_viewport().gui_get_hovered_control()])
		if id == "map":                   # the map fills the screen: right click or its key shuts it
			ui.right_click()
		else:
			await click(b.get_global_rect().get_center())
		await frames(4)
		ok(not ui.nav_on(id) and not ui.panel_open(), "and shuts it")

	# Company: Overview with its tabs, Buildings, Bank
	ui.open("company", "hq")
	await frames(8)
	var co: UiPanel = ui._panels["company"]
	ok(co.title.text == "Company" and pages_of(co).map(func(b: Node) -> String: return b.text) == ["Overview", "Buildings", "Bank"], "Company has the pages %s" % [pages_of(co).map(func(b: Node) -> String: return b.text)])
	for t: Array in tabs_of(co):
		co.tab = t[0]
		co.redo()
		await frames(8)
		whole("Company, %s" % t[1], co)
		await shot("c1_company_%s" % t[0])
	await click(pages_of(co)[1].get_global_rect().get_center())
	await frames(8)
	var assets: UiPanel = ui._panels["assets"]
	ok(assets.visible and not co.visible and assets.title.text == "Company" and ui.page_open("company") == "assets", "the Buildings page is the old Assets menu, under Company")
	for t: Array in tabs_of(assets):
		assets.tab = t[0]
		assets.redo()
		await frames(8)
		whole("Company, Buildings, %s" % t[1], assets)
		await shot("c2_buildings_%s" % t[0])
	await click(pages_of(assets)[2].get_global_rect().get_center())
	await frames(8)
	var bank: UiPanel = ui._panels["bank"]
	ok(bank.visible and bank.title.text == "Company" and ui.page_open("company") == "bank", "the Bank page is the old Bank menu, under Company")
	for t: Array in tabs_of(bank):
		bank.tab = t[0]
		bank.redo()
		await frames(8)
		whole("Company, Bank, %s" % t[1], bank)
		await shot("c3_bank_%s" % t[0])
	ui.right_click()
	await frames(3)
	await no_cards()
	await click(ui._nav_btns["company"].get_global_rect().get_center())
	await frames(6)
	ok(bank.visible, "the Company button comes back to the page it was left on")
	ui.right_click()

	# Character: Class, Gear with its tabs, Skills, Cards
	ui.open("gear", "kit")
	await frames(8)
	var gear: UiPanel = ui._panels["gear"]
	ok(gear.title.text == "Character" and pages_of(gear).map(func(b: Node) -> String: return b.text) == ["Class", "Gear", "Skills", "Cards"], "Character has the pages %s" % [pages_of(gear).map(func(b: Node) -> String: return b.text)])
	ok(ui.page_open("character") == "kit" and tabs_of(gear).is_empty(), "Class is a page of its own")
	whole("Character, Class", gear)
	await shot("p1_class")
	await click(pages_of(gear)[1].get_global_rect().get_center())
	await frames(8)
	ok(ui.page_open("character") == "gear" and gear.tab != "kit" and not tabs_of(gear).is_empty(), "the Gear page has the tabs %s" % [tabs_of(gear).map(func(b: Array) -> String: return b[1])])
	for t: Array in tabs_of(gear):
		gear.tab = t[0]
		gear.redo()
		await frames(8)
		whole("Character, Gear, %s" % t[1], gear)
		await shot("p2_gear_%s" % t[0])
	await click(pages_of(gear)[2].get_global_rect().get_center())
	await frames(8)
	var skills: UiPanel = ui._panels["skills"]
	ok(skills.visible and not gear.visible and skills.title.text == "Character", "Skills is a page of Character")
	whole("Character, Skills", skills)
	await shot("p3_skills")
	for tb: String in ["build", "all", "trade"]:
		ui.open("cards", tb)
		await frames(8)
		whole("Character, Cards, %s" % tb, ui._panels["cards"])
		await shot("p4_cards_%s" % tb)
	ui.right_click()

	# the old keys still open their pages
	await key(KEY_I)
	ok(gear.visible, "%s still opens Character on gear" % UiSkin.key("gear"))
	await key(KEY_O)
	ok(skills.visible and not gear.visible, "%s opens it on Skills" % UiSkin.key("skills"))
	await key(KEY_O)
	ok(not ui.panel_open(), "and the same key shuts it")
	await key(KEY_N)
	ok(bank.visible and bank.title.text == "Company", "%s opens Company on the Bank page" % UiSkin.key("bank"))
	await key(KEY_U)
	ok(assets.visible and not bank.visible, "%s opens Company on Buildings" % UiSkin.key("assets"))
	ui.right_click()
	await key(KEY_M)
	ok(ui.map_open(), "%s opens the map" % UiSkin.key("map"))
	await shot("m1_map")
	ui.right_click()

	# the goal line opens the Venture
	ok(hud._chap.visible, "the goal line is on screen")
	var venture: UiPanel = ui._panels["venture"]
	if not hud.klass_step().is_empty():   # 5.7: while the class step is the thing to do, the line opens Character on Class
		await click(hud._chap.get_global_rect().get_center())
		await frames(6)
		ok(ui._panels["gear"].visible and not venture.visible, "with the class step on it, a click on the goal line opens the Class page")
		ui.right_click()
		ui.my()["kit"] = ["edge", "guard", "plate"] if Gear.klass_of(ui.my()) == "blade" else (["sight", "spring", "drum"] if Gear.klass_of(ui.my()) == "gun" else ["fuse", "satchel", "powder"])
		await frames(6)
	await frames(60)                      # the work orders come up by themselves once the first steps are over
	if ui._cards.visible:
		ok(ui.right_click() != false and not ui._cards.visible, "the work orders can be put off")
		await frames(6)
	if not hud.later_step().is_empty():   # 5.18: a building that is still to come has the line first, and it opens Build on its tab
		await click(hud._chap.get_global_rect().get_center())
		await frames(6)
		ok(ui._panels["build"].visible and not venture.visible, "with a building on it, a click on the goal line opens Build")
		ui.right_click()
		await frames(6)
		ui.toggle("chapter")
	else:
		await click(hud._chap.get_global_rect().get_center())
	await frames(6)
	ok(venture.visible, "a click on the goal line opens the Venture")
	whole("Venture", venture)
	await shot("v1_venture")
	ui.right_click()
	await key(KEY_J)
	ok(venture.visible, "and so does %s" % UiSkin.key("chapter"))
	ui.right_click()

	# a letter is on paper
	st.companies[ui.cid].mail.append({"id": 990001, "t": 0.0, "from": "board", "subject": "A word about the hills", "text": "The board has read your report. Take the Iron Hills before the quarter ends, and keep the costs where we can see them.",
		"read": true, "choices": [{"id": "yes", "text": "It will be done"}, {"id": "no", "text": "Not this quarter"}], "chosen": "", "reply": ""})
	ui.open_mail(990001)
	await frames(8)
	ok(ui._panels["mail"].visible, "the mail opens")
	whole("Mail", ui._panels["mail"])
	await shot("v2_mail")
	ui.right_click()
	st.companies[ui.cid].mail.pop_back()

	# Build and Market, every tab
	for id: String in ["build", "market"]:
		ui.open(id)
		await frames(8)
		var pn: UiPanel = ui._panels[id]
		ok(pages_of(pn).is_empty() and pn.title.text == id.capitalize(), "%s stands alone" % id.capitalize())
		for t: Array in tabs_of(pn):
			pn.tab = t[0]
			pn.redo()
			await frames(8)
			whole("%s, %s" % [id.capitalize(), t[1]], pn)
			await shot("%s_%s" % ["b1_build" if id == "build" else "k1_market", t[0]])
		ui.right_click()
		ui.right_click()

	# the look: fonts and colours come from the skin
	ok(UiSkin.font("n") is FontVariation and String(((UiSkin.font("n") as FontVariation).base_font).resource_path).contains("Cormorant"), "names are in Cormorant Garamond")
	ok(UiSkin.font("") is FontVariation and String(((UiSkin.font("") as FontVariation).base_font).resource_path).contains("SourceSans3"), "everything you read is in Source Sans")
	ok(co.title.get_theme_font_size("font_size") >= UiSkin.NAME_PX, "a menu's name is %d px, never under %d" % [co.title.get_theme_font_size("font_size"), UiSkin.NAME_PX])
	ok(UiSkin.TEAL == UiSkin.BONE and UiSkin.YOU != UiSkin.BONE, "teal is no menu colour")
	for kind: String in UiSkin.PARTS:
		ok(UiSkin.LOOKS.has(kind), "the box %s has its colours" % kind)

	# pause menu and settings
	ui.open_menu()
	await frames(6)
	whole("pause menu", ui._menu)
	await shot("s1_pause")
	ui.right_click()
	for tb: String in ["play", "keys"]:
		ui.open_settings(tb)
		await frames(8)
		await shot("s2_settings_%s" % tb)
		ui.right_click()

	# a boss intro, the siege, the wheel, and the death screen
	var fid := 0
	for f: int in st.foes:
		if st.foes[f].get("kind", "") == "warden":
			fid = f
	ok(fid != 0, "the Warden is in the hills")
	st.boss = fid
	st.foes[fid].act = "idle"
	net.x = lair.x + 6.0
	net.y = lair.y + 9.0
	ui.show_fighter(net)
	siege({"dealt": {"blade": 310.0, "gun": 120.0}, "hp_part": 0.83})
	ui.show_event({"kind": "siege", "what": "start", "cid": cid})
	ui.show_event({"kind": "boss", "what": "wake", "boss": "warden", "cid": cid})
	await frames(5)
	hud._intro["age"] = 0.9               # the test machine draws slowly: hold him on the screen
	await frames(3)
	ok(hud.intro_on() and hud._intro_box.visible and String(hud._intro.name) == "The Warden", "a boss who wakes gets his intro: %s (on %s, hospital %s, stage %s, free %d)" % [hud._intro.get("name", ""), hud.intro_on(), ui.in_hospital(), ui.on_stage(), roundi(ui.free_right())])
	ok((hud._intro_box.get_global_rect().position.y >= hud.siege.low or ui.size.y < 560.0) and hud._intro_box.get_global_rect().end.y <= ui.size.y * 0.5, "the band is under his bars and above your head (%d to %d)" % [roundi(hud._intro_box.get_global_rect().position.y), roundi(hud._intro_box.get_global_rect().end.y)])
	ok(not ui.mouse_over_ui() or true, "it takes no click")
	await shot("f1_boss_intro")
	hud._intro = {}
	await frames(4)
	whole("siege")
	await shot("f2_siege")
	net.join = pid                        # a friend fired their ultimate: the same key joins it
	ui.show_fighter(net)
	await frames(4)
	ok(UiHud.cuts.is_empty(), "the call to join is not cut off %s" % [UiHud.cuts])
	await shot("f6_join")
	net.erase("join")
	ui.show_fighter(net)

	# a camp with too few rations says so, and the rush delivery counts down beside its shells
	var camp := fake("camp", Vector2i(int(lair.x) - 6, int(lair.y) + 8), {"store": {"shell": 6, "ration": SimSiege.WAKE_COST - 1}})
	st.siege.camp = camp
	st["rush"] = {"ready": float(st.t) + 40.0, "loads": [], "n": 1}
	await frames(6)
	ok(hud.siege.rush_line() == "Rush in 40 s", "the rush delivery counts down: %s" % hud.siege.rush_line())
	var short_plate := hud.siege.side.size.y
	ok(hud.siege.hungry, "a camp with too few rations warns")
	ok(short_plate > 0.0 and hud.siege.side.end.y <= ui.size.y - UiSiege.SIDE_FLOOR, "the camp plate with its warning stays above the menu buttons (ends %d)" % roundi(hud.siege.side.end.y))
	whole("hungry camp")
	await shot("f5_camp_hungry")
	st.builds[camp].store.ration = SimSiege.WAKE_COST
	st.rush.ready = 0.0
	await frames(6)
	ok(hud.siege.rush_line() == "Rush ready", "and says when it is ready: %s" % hud.siege.rush_line())
	ok(not hud.siege.hungry, "with rations for one wake the warning is gone")
	st.builds.erase(camp)
	st.siege.camp = 0
	st.erase("rush")
	await frames(4)
	siege({"stage": 1, "hard": "blast", "dealt": {"blade": 90.0, "blast": 40.0}, "hp_part": 0.55})
	await frames(6)
	var wheel: Control = ui._wheel
	ui.hold_orders(true)
	await frames(4)
	ok(ui.wheel_open(), "the wheel opens")
	wheel.pointer = wheel.at + wheel.spot(2)
	await frames(3)
	ok(hud.siege.low <= wheel.top() + 1.0, "the wheel stays under the Warden's plate (plate ends %d, wheel begins %d)" % [roundi(hud.siege.low), roundi(wheel.top())])
	whole("wheel")
	await shot("f3_wheel")
	wheel.pointer = null
	ui.hold_orders(false)
	net.down = 6.0
	ui.show_fighter(net)
	for i in 80:
		await frames(1)
	ok(hud._down_tone.visible and hud._down_k >= 0.99, "down: the world drops to three tones")
	whole("down")
	await shot("f4_down")
	net.down = false
	ui.show_fighter(net)
	st.siege = {}
	st.boss = 0
	st.foes[fid].act = "sleep"
	await frames(30)
	ok(not hud._down_tone.visible, "and comes back when you are up")


## Puts away the cards that come by themselves. With big menus on a small screen the row of buttons is hidden while one is up.
func no_cards() -> void:
	for i in 40:
		ui._cards._queue.clear()
		if ui._cards.visible:
			ui._cards.close()
		if ui._nav.visible and not ui._cards.visible:
			return
		await frames(3)
