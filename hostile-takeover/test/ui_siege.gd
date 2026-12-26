extends Node
## Pictures of everything the venture and the siege put on screen, staged by writing straight into a solo game's state.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 --fixed-fps 60 res://test/ui_siege.tscn -- <folder>
## The rules stand still meanwhile (main is switched off, the menus are not), so nothing here tests the rules. Lines that begin with FAIL are what to read.

var out := "user://"
var main: Node
var ui: UiRoot
var sim: Sim
var st: Dictionary
var cid := 0
var pid := 0
var bad := 0
var net := {}


func ok(yes: bool, what: String) -> void:
	print("ok   " if yes else "FAIL ", what)
	bad += 0 if yes else 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func shot(name_: String) -> void:
	await frames(14)
	RenderingServer.render_loop_enabled = true
	await frames(4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name_])
	print("shot ", name_)
	RenderingServer.render_loop_enabled = false


## A building that only the menus see: a copy of headquarters with another kind, somewhere else.
func fake(kind: String, at: Vector2i, more := {}) -> int:
	var id: int = 90000 + st.builds.size()
	var b: Dictionary = st.builds[sim.hq_bid(cid)].duplicate(true)
	b.merge({"kind": kind, "x": at.x, "y": at.y, "make": "", "next": "", "level": 0, "hp": float(Defs.BUILDS[kind].hp), "short": "", "load": {}}, true)
	b.merge(more, true)
	st.builds[id] = b
	return id


func siege(more: Dictionary) -> void:
	var fid := int(st.boss)
	var f: Dictionary = st.foes[fid]
	var g := {"region": "hills", "phase": "fight", "t0": st.t - 60.0, "stage": 0, "fid": fid, "hp": f.hp, "max": f.max, "weak": 0.0, "dealt": {}, "hard": "", "warn": {},
		"anchors": [], "camp": int(st.get("test_camp", 0)), "until": 0.0, "empty": 0.0, "down": {}, "stats": {}}
	g.merge(more, true)
	st.siege = g
	f.hp = f.max * float(more.get("hp_part", 0.8))


func _ready() -> void:
	RenderingServer.render_loop_enabled = false      # needs --fixed-fps: nothing is drawn while the test only waits. Take it out if the game gets GPU particles
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://main.tscn").instantiate()
	add_child(main)
	Settings._all.quality = "low"
	Settings.changes += 1
	Settings.put("ui_scale", 1.0)
	await frames(20)
	ui = main.ui
	await shot("00_title")
	ui._title.page("solo")
	await shot("00_new_game")
	ui._title.page("join")
	await shot("00_friends")
	seed(1)
	main._on_menu("solo", {"name": "Grindstone Global", "me": "Dana", "ceo": "engineer", "rivals": 0, "seed": 7})
	await frames(30)
	sim = main.session.sim
	st = sim.state
	pid = main.session.my_pid
	cid = main.session.my_cid
	ok(ui.together(), "a new solo game is together")
	ok(not ui._nav_btns["stocks"].visible, "no Stocks button together")
	# from here on the rules stand still: only the menus run, on a state this script writes
	net = main.fighter.to_net()
	main.process_mode = Node.PROCESS_MODE_DISABLED
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	ui.show_fighter(net)
	var c: Dictionary = st.companies[cid]
	var p: Dictionary = st.players[pid]
	c.cash = 4200.0
	await shot("01_calm")
	ui.goals.hidden = true
	ui.open("chapter")
	await frames(4)
	ok(ui._panels["venture"].visible and not ui._panels["chapter"].visible, "the chapter key opens the Venture panel")
	ok(String(ui.venture.step().id) == "factory", "first step for the hills: a factory, which starts on shells (%s)" % ui.venture.step().line)
	await shot("02_venture_first")
	# everything built and made: the step is to start
	var home := Vector2i(int(st.builds[sim.hq_bid(cid)].x), int(st.builds[sim.hq_bid(cid)].y))
	fake("refinery", home + Vector2i(5, 0), {"make": "steel"})
	var factory := fake("factory", home + Vector2i(5, 3), {"make": "parts"})
	fake("factory", home + Vector2i(8, 3), {"make": "shell" if Defs.RECIPES.has("shell") else "parts"})
	fake("kitchen", home + Vector2i(8, 0), {"make": "bread"})
	ok(String(ui.venture.step().id) == "depot" and String(ui.venture.step().line) == "Raid the ore depot", "with a factory the next step is the ore depot: %s" % ui.venture.step().line)
	Sim.Raid.take(sim)
	ok(String(ui.venture.step().id) == "camp", "with the depot the next step is the camp: %s" % ui.venture.step().line)
	c.stock.merge({"steel": 40, "fuel": 22, "parts": 6, "shell": 12, "ration": 9, "k_edge": 2, "k_guard": 1, "k_drum": 2, "k_fuse": 1, "k_satchel": 1}, true)
	var lair: Vector2 = ui.venture.hills_at()
	var camp := 0
	if Defs.BUILDS.has("camp"):
		var spot := Vector2i(((lair + Vector2(30, 6)) / Defs.CELL).floor())
		camp = fake("camp", spot, {"store": {"shell": 14, "ration": 9, "k_drum": 2}})
		st["test_camp"] = camp
		ok(String(ui.venture.step().id) == "mortar", "with a camp the step is a mortar (%s)" % ui.venture.step().line)
		if Defs.BUILDS.has("mortar"):
			fake("mortar", spot + Vector2i(3, 0))
	else:
		ok(false, "Defs has no camp yet: the camp row shows 'No camp'")
	ok(String(ui.venture.step().id) == "start", "all there: start the siege (%s)" % ui.venture.step().line)
	await shot("03_venture_ready")
	ui.right_click()
	# the Warden awake
	var fid := int(st.get("regions", {}).get("hills", {}).get("fid", 0))
	if not st.foes.has(fid):
		fid = sim.foes.spawn("warden", lair, 0)
	st.foes[fid].act = "idle"
	st.boss = fid
	for i in 3:
		st.trucks[80000 + i] = {"cid": cid, "x": lair.x - 40.0 - 20.0 * i, "y": lair.y + 8.0, "dir": 0.0, "load": {"shell": 12} if i < 2 else {}, "to": camp if i < 2 else 0, "state": "go" if i < 2 else "idle", "hp": 100.0}
	net.x = lair.x + 6.0
	net.y = lair.y + 9.0
	ui.show_fighter(net)
	siege({"dealt": {"blade": 310.0, "gun": 120.0}, "hp_part": 0.83})
	await frames(4)
	ok(ui.venture.fighting() and ui._hud.siege.side.size.y > 0.0, "siege on: camp stock, trucks and orders by the small map")
	ok(ui._hud.siege.orders().map(func(o: Array) -> String: return o[1]) == ["Supply on", "Guards: camp", "Auto shells off"], "the orders in force, small: %s" % [ui._hud.siege.orders().map(func(o: Array) -> String: return o[1])])
	await shot("04_siege")
	siege({"dealt": {"blade": 510.0, "gun": 620.0}, "hp_part": 0.66, "warn": {"family": "gun", "at": float(st.t) + 2.6}})
	await frames(3)
	ok(not ui._hud.loud() and String(ui._hud.siege.hard_now()[1]) == "Hardening against bullets: guns do 25%, in 3", "the warning is one thin line, no banner: %s" % ui._hud.siege.hard_now()[1])
	await shot("05_warning")
	for f: String in ["blade", "gun", "blast", "spell"]:
		siege({"stage": 1, "hard": f, "dealt": {"blade": 90.0, "blast": 40.0}, "hp_part": 0.55})
		ui._hud._banner_at = -99.0
		await shot("06_hard_" + f)
	var ring := []
	for i in 3:
		var at := lair + Vector2.from_angle(i * TAU / 3.0) * 30.0
		ring.append({"id": i + 1, "x": at.x, "y": at.y, "hp": [420.0, 180.0, 0.0][i], "max": 420.0})
	siege({"stage": 2, "hard": "blast", "anchors": ring, "hp_part": 0.29})
	ui._hud._banner_at = -99.0
	await shot("10_anchors")
	# two friends: the team list with classes, and no orders row
	for n: Array in [["Sam", "mage", ["drum", "sight", "spring", "sight"]], ["Ayodele", "banker", ["fuse", "satchel", "edge"]]]:
		var q: int = sim.add_player(cid, n[0], n[1])
		st.players[q].kit = n[2]
		st.fighters[q] = {"x": lair.x + 3.0 * q, "y": lair.y + 12.0, "dir": 0.0, "hp": 64.0 if q == 2 else 0.0, "max": 100.0, "down": q != 2, "weapon": "pipe", "armor": "suit"}
	p.kit = ["edge", "guard", "plate", "edge", "drum", "fuse"]
	p["klass"] = "blade"                  # 5.7: the class is stored on the player
	await frames(3)
	ok(not ui.venture.alone() and ui._hud.klass_line() == "Swordsman  To rank 3: 0 of 2 items", "three at the table, and my class by my health: %s" % ui._hud.klass_line())
	await shot("11_team")
	# 1280 x 720, where everything is tighter
	get_window().size = Vector2i(1280, 720)
	await shot("12_small_siege")
	siege({"stage": 1, "dealt": {"blast": 510.0}, "hp_part": 0.34, "hard": "gun", "warn": {"family": "blast", "at": float(st.t) + 3.2}})
	UiHud.cuts.clear()
	await shot("12_small_warning")
	ok(UiHud.cuts.is_empty(), "1280 x 720: no siege line is cut off %s" % [UiHud.cuts])
	get_window().size = Vector2i(1600, 900)
	# lost: the countdown, and the card
	var stats := {pid: {"dmg": 1840.0, "parries": 9, "shells": 14, "hauled": 36, "revives": 1, "built": 5}, 2: {"dmg": 2310.0, "parries": 3, "shells": 0, "hauled": 0, "revives": 0, "built": 0},
		3: {"dmg": 420.0, "parries": 0, "shells": 0, "hauled": 12, "revives": 2, "built": 1}}
	st.builds.erase(camp)
	st["test_camp"] = 0
	st.boss = 0
	st.regions.hills.fails = 1
	st.siege = {"region": "hills", "phase": "lost", "until": float(st.t) + 92.0, "stage": 1, "stats": stats, "weak": 0.08}
	net.x = float(st.builds[sim.hq_bid(cid)].x * Defs.CELL) + 3.0
	net.y = float(st.builds[sim.hq_bid(cid)].y * Defs.CELL) + 9.0
	ui.show_fighter(net)
	ok(String(ui.venture.step().line).begins_with("Regroup: 1:3"), "lost: the hint counts down (%s)" % ui.venture.step().line)
	UiHud.cuts.clear()
	await shot("13_lost")
	ok(UiHud.cuts.is_empty(), "the lost line fits %s" % [UiHud.cuts])
	ui.show_event({"kind": "siege", "what": "lost", "stats": stats, "fails": 1, "until": st.siege.until})
	await frames(20)
	ok(ui._cards.visible, "the card after a lost siege is up")
	await shot("14_card_lost")
	ui.right_click()
	st.siege = {}
	st.regions.hills.held = "ours"
	ui.show_event({"kind": "siege", "what": "won", "stats": stats})
	await frames(20)
	ok(ui._cards.visible, "the card after a won siege is up")
	await shot("15_card_won")
	ui.right_click()
	ui.open("chapter")
	await shot("16_venture_won")
	st.regions.hills.held = "boss"
	# the kit, at headquarters
	ui.open("gear", "kit")
	await frames(6)
	ok(String(Gear.klass(p.kit).get("title", "")) == "Swordsman", "four blade items make a Swordsman")
	await shot("17_kit")
	p.kit = ["drum", "fuse"]
	net.x += 60.0
	ui.show_fighter(net)
	await shot("18_kit_far")
	# what a plant makes, from the assets panel and from the map
	ui.open("assets", "work")
	await frames(6)
	ui._panels["assets"]._pick("factory")
	await shot("19_assets_recipes")
	var seen := []
	ui.send = func(what: String, a: Dictionary) -> void: seen.append([what, a])
	for l in ui._panels["assets"].find_children("*", "PanelContainer", true, false):
		if l is UiW.Line and l.has_meta("good") and l.get_meta("good") == ("shell" if Defs.RECIPES.has("shell") else "arms"):
			l.hit.emit()
	ok(seen.size() == 2 and seen[0][0] == "make" and int(seen[0][1].bid) == factory, "assets: one click on a recipe sets both factories %s" % str(seen))
	ui.open("build", "siege")
	await shot("20_build_siege")
	ui.open_map()
	await frames(10)
	ui._map.mid = Vector2(home) + Vector2(6, 3)
	ui._map.k = 22.0
	ui._map._view()
	await frames(4)
	ui._map._pick(ui._map.pixel(Vector2(home) + Vector2(6, 4)))
	ok(ui._map._box.visible, "map: a click on your factory asks what it should make")
	await shot("21_map_recipes")
	ui._map._box.visible = false
	ui._map.mid = lair / Defs.CELL
	ui._map.k = 6.0
	ui._map._view()
	st.builds.erase(st.builds.keys()[-1])
	await shot("22_map_lair")
	print("problems: ", bad)
	get_tree().quit(1 if bad > 0 else 0)
