extends Node
## The fixes of the 5.0 design check that live on the HUD and in the menus: checks, and pictures at three sizes.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 --fixed-fps 60 res://test/ui_hud.tscn -- <folder> [sizes]
## sizes: any of big (1600x900), small (1280x720), huge (1600x900 with menu size 150%), tiny (1280x720 with 150%), comma separated. Default big,small,huge.
## Like ui_siege it writes straight into a solo game's state while the rules stand still. Lines that begin with FAIL are what to read.

const SIZES := {"big": [1600, 900, 1.0], "small": [1280, 720, 1.0], "huge": [1600, 900, 1.5], "tiny": [1280, 720, 1.5]}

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
var first := true                 # the checks run once, the pictures at every size
var sent := []
var lair := Vector2.ZERO
var home := Vector2i.ZERO
var factory := 0
var camp := 0


func ok(yes: bool, what: String) -> void:
	if first or not yes:
		print("ok   " if yes else "FAIL ", what, "" if first else " (%s)" % tag)
	bad += 0 if yes else 1


func frames(n: int) -> void:
	for i in n:
		if hud != null:
			keep_fresh()
		await get_tree().process_frame


## Staged pings and team lines run on the real clock: a slow machine would let them fade before the picture.
func keep_fresh() -> void:
	for p: int in hud._pings.keys():
		hud._pings[p]["born"] = UiHud._now() - 1.0
	for l: Array in hud._feed:
		l[2] = UiHud._now() - 1.0
	for l: Array in hud._pops:
		if l.size() > 3 and l[3]:
			l[2] = UiHud._now() - 0.5


func shot(name_: String) -> void:
	for i in 7:
		keep_fresh()
		await frames(1)
	RenderingServer.render_loop_enabled = true
	await frames(4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, tag, name_])
	RenderingServer.render_loop_enabled = false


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
		"anchors": [], "camp": camp, "until": 0.0, "empty": 0.0, "down": {}, "stats": {}}
	g.merge(more, true)
	st.siege = g
	f.hp = f.max * float(more.get("hp_part", 0.8))


func at_home() -> void:
	net.x = float(home.x * Defs.CELL) + 3.0
	net.y = float(home.y * Defs.CELL) + 9.0
	ui.show_fighter(net)


func at_lair() -> void:
	net.x = lair.x + 6.0
	net.y = lair.y + 9.0
	ui.show_fighter(net)


func labels(from: Node) -> Array:
	var all := []
	for l in from.find_children("*", "Label", true, false):
		if l.is_visible_in_tree():
			all.append(l.text)
	return all


func key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await frames(2)


## No line of the HUD had to be shortened with dots since the last look.
func uncut(what: String) -> void:
	ok(UiHud.cuts.is_empty(), "%s: no HUD line is cut off %s" % [what, UiHud.cuts])
	UiHud.cuts.clear()


func _ready() -> void:
	RenderingServer.render_loop_enabled = false      # needs --fixed-fps: nothing is drawn while the test only waits. Take it out if the game gets GPU particles
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	var sizes: PackedStringArray = (args[1] if args.size() > 1 else "big,small,huge").split(",")
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://main.tscn").instantiate()
	add_child(main)
	Settings._all.quality = "low"
	Settings.changes += 1
	Settings.put("ui_scale", 1.0)
	await frames(20)
	ui = main.ui
	hud = ui._hud
	seed(1)
	main._on_menu("solo", {"name": "Grindstone Global", "me": "Dana", "ceo": "engineer", "rivals": 0, "seed": 7})
	await frames(30)
	sim = main.session.sim
	st = sim.state
	pid = main.session.my_pid
	cid = main.session.my_cid
	net = main.fighter.to_net()
	main.process_mode = Node.PROCESS_MODE_DISABLED
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	ui.show_fighter(net)
	ui.send = func(what: String, a: Dictionary) -> void: sent.append([what, a])
	home = Vector2i(int(st.builds[sim.hq_bid(cid)].x), int(st.builds[sim.hq_bid(cid)].y))
	lair = ui.venture.hills_at()
	hud._ult_known = false
	for id: String in sizes:
		var z: Array = SIZES[id]
		tag = id
		get_window().size = Vector2i(z[0], z[1])
		Settings.put("ui_scale", z[2])
		ui.apply_scale()
		await frames(10)
		await run()
		first = false
	Settings.put("ui_scale", 1.0)
	print("problems: ", bad)
	get_tree().quit(1 if bad > 0 else 0)


func run() -> void:
	var c: Dictionary = st.companies[cid]
	var p: Dictionary = st.players[pid]
	# back to the very start for every size
	for b: int in st.builds.keys():
		if b >= 90000:
			st.builds.erase(b)
	for q: int in st.players.keys():
		if q != pid:
			st.players.erase(q)
			st.fighters.erase(q)
	st.siege = {}
	st.boss = 0
	st.trucks.clear()
	st.guide_done = false
	st.rules = {"ask_spend": false, "ask_over": 2000}
	st.asks = []
	c.cash = 4200.0
	c.steady = 310.0
	c.profit = 2400.0
	c.level = 1
	p.points = 0
	p.skills = {}
	p.kit = []
	hud.fresh()
	ui.goals.reset()
	while ui.right_click():
		pass
	at_home()
	UiHud.cuts.clear()
	await frames(8)

	# E4: one goal at the start, the hills line only when the first steps are done
	ok(not hud._chap.visible and hud._goal_x.visible, "start: the first-steps card is the one goal, the hills line waits")
	ok(hud._goals_end < UiHud.BAR + 200.0, "the card sits right under the top bar")
	await shot("01_start")
	st.guide_done = true
	for i in 40:
		if hud._hills_at < 0.0:
			await frames(1)
	await frames(3)
	ok(hud._chap.visible and UiHud._now() - hud._hills_at < 5.0 and hud._place == "The Iron Hills", "first steps done: the hills goal arrives with its name on screen")
	ok(String(ui.venture.step().id) == "factory", "and its first step is the factory (%s)" % ui.venture.step().line)
	await shot("02_hills_moment")
	hud._place_at = -99.0
	hud._hills_at = -99.0
	ui.goals.hidden = true

	# M1: the steady figure, and a one-off as its own note
	ui.show_event({"kind": "cash", "cid": cid, "n": 2102, "why": "Sold 40 steel", "once": true})
	await frames(3)
	ok(not hud._pops.is_empty() and hud._pops[0][3] == true, "a one-off sale is its own note")
	ok(hud._tips[0].tooltip_text.contains("steady income"), "the top bar shows steady income (%s a minute, profit says %s)" % [c.steady, c.profit])
	await shot("03_income_once")
	hud._pops.clear()

	# M2: level up without a banner
	var banner_was := hud._banner_at
	c.level = 5
	p.points = 1
	ui.show_event({"kind": "level", "cid": cid, "level": 5})
	await frames(3)
	ok(hud._banner_at == banner_was and UiHud._now() - hud._lv_at < 2.0, "a level gained shows no banner, only the note by the level number")
	await shot("04_level_up")
	hud._lv_at = -99.0

	# U1, B1: Build keeps the same right margin, and the camp is explained in one line
	ui.open("build", "siege")
	await frames(8)
	var build: UiPanel = ui._panels["build"]
	ok(build.get_global_rect().end.x <= ui.size.x - 7.5 and is_equal_approx(build.get_global_rect().end.x, ui._panels["market"].offset_right + ui.size.x), "Build ends %d px from the right edge, like the other menus" % roundi(ui.size.x - build.get_global_rect().end.x))
	ok(build.size.x <= build.custom_minimum_size.x + 1.0, "Build is as wide as planned (%d)" % roundi(build.size.x))
	var about := ""
	for s: String in labels(build.foot):
		if s.contains("ore depot") and s.begins_with("Your base"):
			about = s
	ok(about != "" and not about.contains(" m ") and UiSkin.font().get_string_size(about, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x < 2.0 * (build.size.x - 40.0), "the camp's text is short and has no distances: %s" % about)
	await shot("05_build_siege")
	ui.open("build", "make")
	await shot("06_build_make")
	ui.pick_build("factory")
	await shot("07_placing")
	ui.right_click()
	ui.right_click()

	# U6: Class is the first Gear tab, and the HUD says what you are
	ui._panels["gear"].tab = ""
	p.kit = ["edge", "guard"]
	p["klass"] = "blade"                  # 5.7: the class is stored, the kit only gives its rank
	c.stock.merge({"steel": 40, "fuel": 3, "parts": 0, "shell": 12, "ration": 9, "k_edge": 2, "k_guard": 1, "k_drum": 2, "k_fuse": 1, "k_satchel": 1}, true)
	ui.open("gear")
	await frames(8)
	var gear: UiPanel = ui._panels["gear"]
	var tabs := gear.pinned.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return b.has_meta("tab"))
	ok(gear.tab == "kit" and tabs[0].text == "Class" and tabs[0].get_meta("tab") == "kit", "Gear opens on Class, its first tab")
	ok(hud.klass_line() == "Swordsman  To rank 2: 0 of 2 items", "the HUD says: %s" % hud.klass_line())      # 5.7: the class you picked, and the way to the next rank
	p.kit = ["edge"]
	ok(hud.klass_line() == "Swordsman  To rank 1: 1 of 2 items", "with one item you keep your class: %s" % hud.klass_line())
	p.kit = ["edge", "guard"]
	await shot("08_gear_class")
	p.kit = ["edge", "guard", "plate", "edge", "drum", "fuse"]
	await frames(8)
	ok(hud.klass_line() == "Swordsman  To rank 3: 0 of 2 items", "with four blade items: %s" % hud.klass_line())
	ui.right_click()
	await shot("09_hud_class")

	# U4: the skill tree
	ui.open("skills")
	await frames(8)
	var heads := labels(ui._panels["skills"])      # with big menus the picked skill stands above the tree
	ok(heads.has("Blade work") and heads.has("1 skill point to spend"), "the tree of your class, with a skill picked and your points")      # 6.3
	ok(UiSkills.plain("Spend 2 more in Fighter first") == "Spend 2 more in Body first", "and the reasons use the same names")
	await shot("10_skills")
	ui.right_click()

	# U3: the factory list in three groups, with what is missing
	fake("refinery", home + Vector2i(5, 0), {"make": "steel"})
	factory = fake("factory", home + Vector2i(5, 3), {"make": "shell"})
	fake("factory", home + Vector2i(8, 3), {"make": "parts"})
	fake("kitchen", home + Vector2i(8, 0), {"make": "bread"})
	ui.set_target(factory)
	await frames(10)
	var target: UiPanel = ui._panels["target"]
	var picks := target.body.get_children().filter(func(n: Node) -> bool: return n.has_meta("groups"))
	var groups: Array = picks[0].get_meta("groups") if not picks.is_empty() else []
	ok(groups == ["Sell", "Siege", "Class"], "the factory's list has the groups %s" % [groups])
	var rows := func() -> Array: return target.body.get_children().filter(func(n: Node) -> bool: return n.has_meta("good")).map(func(n: Node) -> String: return n.get_meta("good"))
	ok(target._group == "Siege" and rows.call() == ["shell"], "it opens on the group of what it makes now: %s %s" % [target._group, rows.call()])
	await shot("11_factory_siege")
	target._group = "Class"
	target.redo()
	await frames(8)
	ok(rows.call().size() == Gear.KIT.size(), "Class lists the %d items, and nothing else" % rows.call().size())
	ok(UiAssets.missing(ui, "k_sight") == "Needs 2 more machine parts" and UiAssets.missing(ui, "k_edge") == "", "what can't be made says why: %s" % UiAssets.missing(ui, "k_sight"))
	ok(labels(target.body).has(UiAssets.missing(ui, "k_sight")), "and the list shows it")
	await shot("11_factory_list")
	ui.set_target(0)
	ui.open("assets", "work")
	await frames(6)
	ui._panels["assets"]._pick("factory")
	await frames(8)
	var assets: UiPanel = ui._panels["assets"]
	groups = assets.find_children("*", "Label", true, false).filter(func(n: Node) -> bool: return n.has_meta("group")).map(func(n: Node) -> String: return n.get_meta("group"))
	ok(groups == ["Sell", "Siege", "Class"], "Assets folds the same three groups out %s" % [groups])
	for n: Node in assets.find_children("*", "Label", true, false):
		if n.has_meta("group"):
			assets.scroll.ensure_control_visible(n)
			break
	await shot("12_assets_groups")
	sent.clear()
	var grey := 0
	for l in assets.find_children("*", "PanelContainer", true, false):
		if l is UiW.Line and l.has_meta("good"):
			grey += 1 if l.get_meta("missing") != "" else 0
			if l.get_meta("good") == "k_sight":
				l.hit.emit()
	ok(grey >= 3 and sent.size() == 2 and sent[0] == ["make", {"bid": factory, "good": "k_sight"}], "%d choices are grey, and a grey one can still be set %s" % [grey, sent])
	ui.right_click()

	# the siege on the HUD: calm, warning, hardened. Nothing may be cut off
	var spot := Vector2i(((lair + Vector2(30, 6)) / Defs.CELL).floor())
	camp = fake("camp", spot, {"store": {"shell": 14, "ration": 9, "k_drum": 2}})
	fake("mortar", spot + Vector2i(3, 0))
	var fid := int(st.get("regions", {}).get("hills", {}).get("fid", 0))
	if not st.foes.has(fid):
		fid = sim.foes.spawn("warden", lair, 0)
	st.foes[fid].act = "idle"
	st.boss = fid
	for i in 3:
		st.trucks[80000 + i] = {"cid": cid, "x": lair.x - 40.0 - 20.0 * i, "y": lair.y + 8.0, "dir": 0.0, "load": {"shell": 12} if i < 2 else {}, "to": camp if i < 2 else 0, "state": "go" if i < 2 else "idle", "hp": 100.0}
	at_lair()
	UiHud.cuts.clear()
	siege({"dealt": {"blade": 310.0, "gun": 120.0}, "hp_part": 0.83})
	await frames(6)
	ok(not hud.loud() and hud.siege.side.size.y > 0.0, "siege: camp stock, trucks and orders sit by the small map")
	ok(hud.siege.side.position.x >= ui._mini.position.x - 1.0 and hud.siege.side.position.y >= ui._mini.position.y + ui._mini.size.y, "under it, not in the top middle")
	ok(hud.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return b is UiW.Btn and b.is_visible_in_tree()).is_empty(), "no order buttons on the HUD")
	await shot("13_siege_calm")
	uncut("calm")
	siege({"dealt": {"blade": 510.0, "gun": 620.0}, "hp_part": 0.66, "warn": {"family": "gun", "at": float(st.t) + 3.6}})
	await frames(4)
	ok(String(hud.siege.hard_now()[1]) == "Hardening against bullets: guns do 25%, in 4", "the warning line: %s" % hud.siege.hard_now()[1])
	ok(String(hud.siege.hard_now()[3]) != "" and not hud.loud(), "it says what to use instead (%s) and is no banner %s" % [hud.siege.hard_now()[3], hud._banner])
	ok(hud.siege.low < ui.size.y * 0.4, "the plate ends at %d of %d: the middle of the fight is free" % [roundi(hud.siege.low), roundi(ui.size.y)])
	await shot("14_siege_warning")
	uncut("warning")
	for f: String in ["blade", "gun", "blast", "spell"]:
		siege({"stage": 1, "hard": f, "dealt": {"blade": 90.0, "blast": 40.0}, "hp_part": 0.55})
		await frames(4)
		if f in ["gun", "blast"]:
			await shot("15_siege_hard_" + f)
		uncut("hardened " + f)
	var ring := []
	for i in 3:
		var at := lair + Vector2.from_angle(i * TAU / 3.0) * 30.0
		ring.append({"id": i + 1, "x": at.x, "y": at.y, "hp": [420.0, 180.0, 0.0][i], "max": 420.0})
	siege({"stage": 2, "hard": "blast", "anchors": ring, "hp_part": 0.29})
	await shot("16_siege_anchors")
	uncut("anchors")

	# C4: the order wheel gives the same orders the buttons gave
	var wheel: Control = ui._wheel
	siege({"stage": 2, "anchors": ring, "hp_part": 0.29})      # nothing hardened: the robots have their place on it
	var old := [["orders", {"key": "supply", "on": false}], ["orders", {"key": "escort", "on": "road", "value": "road"}], ["orders", {"key": "escort", "on": "me", "value": "me"}], ["orders", {"key": "auto_shells", "on": false}]]
	c.robots = true
	sent.clear()
	for i: int in [0, 2, 3, 4]:
		ui.hold_orders(true)
		wheel.point(wheel.at + wheel.spot(i))
		ui.hold_orders(false)
	ok(sent == old, "the wheel sends what the buttons sent %s" % [sent])
	sent.clear()
	ui.hold_orders(true)
	wheel.point(wheel.at + wheel.spot(1))          # guards at the camp: in force already
	ui.hold_orders(false)
	ui.hold_orders(true)
	wheel.point(wheel.at)
	ui.hold_orders(false)
	ok(sent.is_empty() and not ui.wheel_open(), "letting go in the middle, or on the order in force, sends nothing")
	c.robots = false
	ui.hold_orders(true)
	wheel.point(wheel.at + wheel.spot(4))
	ui.hold_orders(false)
	ok(sent.is_empty() and ui._toast.get_child_count() > 0, "auto shells without robots says why")
	for k in ui._toast.get_children():
		k.queue_free()
	# while he is hardened the breaker shell is in the robots' place
	siege({"stage": 1, "hard": "blade", "hp_part": 0.55})
	await frames(4)
	c.cash = maxf(float(c.cash), 5000.0)
	var crack: Dictionary = wheel.choices()[4]
	ok(wheel.choices().size() == 6 and crack.id == "breaker" and crack.why == SimSiege.can_breaker(ui.state, ui.pid), "hardened: the wheel offers the breaker shell (%s)" % crack.why)
	ok(ui.venture.breaker_line()[0] != "", "and the plate says so: %s" % ui.venture.breaker_line()[0])
	Input.action_press("orders")
	await frames(3)
	ok(ui.wheel_open() and not ui.mouse_over_ui(), "holding %s opens it, and it takes no click" % UiSkin.key("orders"))
	wheel.at = Vector2(ui.free_right() * 0.5, ui.size.y * 0.52)
	wheel.pointer = wheel.at + wheel.spot(2)
	await shot("17_order_wheel")
	wheel.pointer = null
	Input.action_release("orders")
	await frames(3)
	ok(not ui.wheel_open(), "letting the key go closes it")
	sent.clear()
	uncut("wheel")

	# friends: the team, a ping, who spent what, and the host's card
	for n: Array in [["Sam", "mage", ["drum", "sight", "spring", "sight"]], ["Ayodele", "banker", ["fuse", "satchel", "edge"]]]:
		var q: int = sim.add_player(cid, n[0], n[1])
		st.players[q].kit = n[2]
		st.fighters[q] = {"x": lair.x + 3.0 * q, "y": lair.y + 12.0, "dir": 0.0, "hp": 64.0 if q == 2 else 0.0, "max": 100.0, "down": q != 2, "weapon": "pipe", "armor": "suit"}
	ui.show_event({"kind": "ping", "pid": 2, "cid": cid, "at": lair + Vector2(22, -14), "what": "foe", "id": fid, "name": "Sam", "color": int(st.players[2].color), "label": "Warden"})
	ui.show_event({"kind": "ping", "pid": 3, "cid": cid, "at": lair + Vector2(-160, 40), "what": "ground", "id": 0, "name": "Ayodele", "color": int(st.players[3].color), "label": ""})
	await frames(4)
	var pings := hud.pings()
	ok(pings.size() == 2 and pings[0].name == "Sam" and pings[0].color == UiSkin.pl_color(st, 2), "two pings, each in its player's colour with the name")
	ok(hud._feed.size() == 2 and String(hud._feed[0][0]).begins_with("Sam pinged the warden"), "and a short line: %s" % [hud._feed.map(func(l: Array) -> String: return l[0])])
	await shot("18_ping_minimap")
	ui.open_map()
	await frames(10)
	ui._map.mid = lair / Defs.CELL
	ui._map.k = 6.0
	ui._map._view()
	await shot("19_ping_map")
	ui.close_map()
	hud._pings.clear()
	hud._feed.clear()
	for e: Array in [[2, 2900, "a factory"], [3, 600, "a camp"], [3, 900, "a mortar"], [3, 520, "a tower"]]:
		ui.show_event({"kind": "spend", "pid": e[0], "cid": cid, "cost": e[1], "what": e[2], "text": "%s spent %s on %s" % [st.players[e[0]].name, Defs.fmt(e[1]), e[2]]})
	await frames(3)
	var lines: Array = hud._feed.map(func(l: Array) -> String: return l[0])
	ok(lines == ["Sam spent $2,900 on a factory", "Ayodele spent $2,020 on 3 things"], "spending is told, and three at once become one line %s" % [lines])
	# the host's card
	st.rules.ask_spend = true
	sent.clear()
	var ask := {"kind": "ask_spend", "id": 77, "pid": 2, "cid": cid, "cost": 2900, "what": "a factory", "text": "Sam wants to spend $2,900 on a factory", "until": float(st.t) + 30.0}
	st.asks = [ask.duplicate()]
	ui.show_event(ask)
	await frames(8)
	ok(int(hud.asked().get("id", 0)) == 77 and not ui.mouse_over_ui(), "the host gets a card, and it does not take the mouse")
	await shot("20_spend_card")
	await key(UiHud.KEY_YES)
	ok(sent == [["spend_answer", {"id": 77, "ok": true}]], "%s answers yes %s" % [OS.get_keycode_string(UiHud.KEY_YES), sent])
	st.asks = []
	ui.show_event({"kind": "ask_spend_done", "id": 77, "ok": true, "pid": 2, "cid": cid, "why": "yes", "text": "The host said yes. Sam bought a factory"})
	sent.clear()
	ask.id = 78
	st.asks = [ask.duplicate()]
	ui.show_event(ask)
	await frames(8)
	await key(UiHud.KEY_NO)
	ok(sent == [["spend_answer", {"id": 78, "ok": false}]] and hud.asked().is_empty(), "%s answers no %s" % [OS.get_keycode_string(UiHud.KEY_NO), sent])
	ok(not ui._panels["bank"].visible, "and the key did not open a menu behind the card")
	st.asks = []
	# the one who asked, on a guest's screen
	hud._feed.clear()
	ui.pid = 2
	ask.id = 79
	st.asks = [ask.duplicate()]
	ui.show_event(ask)
	await frames(8)
	ok(hud.asked().is_empty() and String(hud._waiting.get("text", "")) == "Waiting for the host: $2,900 on a factory", "whoever asked sees: %s" % hud._waiting.get("text", ""))
	await shot("21_spend_waiting")
	st.asks = []
	ui.show_event({"kind": "ask_spend_done", "id": 79, "ok": false, "pid": 2, "cid": cid, "why": "no", "text": "The host said no. Sam did not buy a factory"})
	await frames(4)
	ok(hud._waiting.is_empty() and String(hud._feed[-1][0]) == "The host said no", "and then the answer: %s" % hud._feed[-1][0])
	await shot("22_spend_answer")
	ui.pid = pid
	hud._feed.clear()
	# the rule itself, in Company
	ui.open("company", "crew")
	await frames(8)
	var rule: Array = ui._panels["company"].body.get_children().filter(func(n: Node) -> bool: return n.has_meta("rule"))
	ok(rule.size() == 1, "the host finds the rule under Company, Crew")
	await shot("23_crew_rule")
	ui.right_click()
	uncut("friends")

	# six players: the whole team in the list, and the anchors' shared clock
	UiHud.cuts.clear()
	for n: Array in [["Maximilian", "engineer"], ["Priya", "mage"], ["Tom", "banker"]]:
		var q: int = sim.add_player(cid, n[0], n[1])
		st.fighters[q] = {"x": lair.x - 3.0 * q, "y": lair.y + 9.0, "dir": 0.0, "hp": 80.0, "max": 100.0, "down": false, "weapon": "pipe", "armor": "suit"}
	siege({"stage": 2, "hard": "blast", "anchors": ring, "hp_part": 0.29, "within": float(st.t) + 9.0})
	await frames(6)
	ok(ui.facts.team().size() == 6 and hud._team_end > 0.0 and hud._team_end < ui.size.y * 0.7, "six in the team list, which ends at %d of %d" % [roundi(hud._team_end), roundi(ui.size.y)])
	await shot("23b_six_anchors")
	uncut("six")
	for q in [4, 5, 6]:
		st.players.erase(q)
		st.fighters.erase(q)

	# B2: an edge marker with a side menu open stays off your character
	st.siege = {}
	st.boss = 0
	st.foes[fid].act = "sleep"
	at_home()
	ui.open("market")
	await frames(10)
	var me_px: Vector2 = hud._screen(Vector2(net.x, net.y), Vector2(net.x, net.y))[0]
	var over := false
	for r: Rect2 in hud._flags:
		over = over or r.has_point(me_px - Vector2(0, 30))
	ok(not over, "with a menu open no edge marker covers you (%d markers)" % hud._flags.size())
	await shot("24_marker_menu")
	ui.right_click()
	# lost: the short line
	st.regions.hills.fails = 1
	st.siege = {"region": "hills", "phase": "lost", "until": float(st.t) + 92.0, "stage": 1, "stats": {}, "weak": 0.08}
	UiHud.cuts.clear()
	await shot("25_lost")
	uncut("lost")
	st.regions.hills.fails = 0
	st.siege = {}
	# the work orders, and the card of a lost siege that says what would have helped
	while ui.right_click():
		pass
	st.foes.clear()
	ui._cards._offered = false
	st["work"] = {"offer": ["thick", "roads"], "pick": "", "family": "gun", "paid": false}
	ui._cards.tick()
	await frames(4)
	ok(ui._cards.now.get("kind", "") == "work" and ui._cards.visible, "the work orders are laid out %s" % [[ui._cards.now, ui._cards._queue, ui.panel_open(), ui.facts.calm(), Sim.Work.can_pick(ui.state, ui.pid)]])
	await shot("26_work_orders")
	st.work.pick = "thick"
	ui._cards.tick()
	ok(ui._cards.now.get("kind", "") != "work", "answered: the card is gone")
	ui._cards.event({"kind": "siege", "what": "lost", "help": "breaker", "stats": {}})
	ui._cards.tick()
	await frames(4)
	await shot("27_lost_card")
	ui._cards.close()
	st.erase("work")

