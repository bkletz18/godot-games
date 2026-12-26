extends Node
## Version 5.7: your pick is your class. The Class page at each rank for each class, the change question, the practice class pick and the plate by your health.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 --fixed-fps 60 res://test/ui_klass.tscn -- <folder> [sizes]
## sizes: big (1600x900), small (1280x720), comma separated. Default big,small. Set XDG_DATA_HOME: it starts a solo game (saves go to user://test-klass/).
## Like ui_hud it writes straight into a solo game's state while the rules stand still. Lines that begin with FAIL are what to read.

const SIZES := {"big": [1600, 900], "small": [1280, 720]}
const DIR := "user://test-klass/"
const FULL := {"blade": ["edge", "guard", "plate", "edge", "guard", "plate"], "gun": ["sight", "spring", "drum", "sight", "spring", "drum"], "blast": ["fuse", "satchel", "powder", "fuse", "satchel", "powder"],
	"engineer": ["coil", "battery", "apron", "coil", "battery", "apron"], "medic": ["gauze", "salts", "scrubs", "gauze", "salts", "scrubs"], "mage": ["prism", "vial", "rime", "prism", "vial", "rime"]}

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
var sent := []
var home := Vector2i.ZERO
var gear: UiPanel


func ok(yes: bool, what: String) -> void:
	if first or not yes:
		print("ok   " if yes else "FAIL ", what, "" if first else " (%s)" % tag)
	bad += 0 if yes else 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func shot(name_: String) -> void:
	await frames(4)
	RenderingServer.render_loop_enabled = true
	await frames(4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, tag, name_])
	RenderingServer.render_loop_enabled = false


func texts(from: Node) -> String:
	var all: PackedStringArray = []
	for l in from.find_children("*", "Label", true, false):
		if l.is_visible_in_tree():
			all.append(l.text)
	for b in from.find_children("*", "Button", true, false):
		if b.is_visible_in_tree():
			all.append(b.text)
	return "\n".join(all)


## Labels that do not fit their box
func cut_in(from: Node) -> Array:
	var cut := []
	for l in from.find_children("*", "Label", true, false):
		var lab: Label = l
		if lab.is_visible_in_tree() and lab.autowrap_mode == TextServer.AUTOWRAP_OFF and not lab.clip_text and lab.get_minimum_size().x > lab.size.x + 1.0:
			cut.append(lab.text)
	return cut


func with_meta(key: String, from: Node = null) -> Array:
	return (from if from != null else gear).find_children("*", "", true, false).filter(func(n: Node) -> bool: return n.has_meta(key) and n.is_visible_in_tree())


## The wax buttons on the page: there may be one
func wax() -> Array:
	return gear.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return b is UiW.Btn and b.kind == "go" and b._big and b.is_visible_in_tree())


func at_home(far := 0.0) -> void:
	net.x = float(home.x * Defs.CELL) + 3.0 + far
	net.y = float(home.y * Defs.CELL) + 9.0
	st.fighters[pid] = net
	ui.show_fighter(net)


func page() -> void:
	ui.open("gear", "kit")
	gear.redo()
	await frames(5)


func _ready() -> void:
	RenderingServer.render_loop_enabled = false      # needs --fixed-fps: nothing is drawn while the test only waits. Take it out if the game gets GPU particles
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	var sizes: PackedStringArray = (args[1] if args.size() > 1 else "big,small").split(",")
	DirAccess.make_dir_recursive_absolute(out)
	DirAccess.make_dir_recursive_absolute(DIR)
	Session.folder = DIR
	main = load("res://main.tscn").instantiate()
	add_child(main)
	Settings._all.quality = "low"
	Settings.changes += 1
	Settings.put("ui_scale", 1.0)
	await frames(20)
	ui = main.ui
	hud = ui._hud
	# the practice page, before any game
	for id: String in sizes:
		tag = id
		get_window().size = Vector2i(SIZES[id][0], SIZES[id][1])
		ui.apply_scale()
		await frames(8)
		await practice_page()
		first = false
	first = true
	main._on_menu("solo", {"name": "Grindstone Global", "me": "Dana", "ceo": "engineer", "rivals": 0, "seed": 7, "slot": 1, "klass": "gun"})
	await frames(30)
	sim = main.session.sim
	st = sim.state
	pid = main.session.my_pid
	cid = main.session.my_cid
	ok(main.fighter.hand == "gun" and main.fighter.klass == "gun", "a new Gunner starts with the pistol in the hand")
	net = main.fighter.to_net()
	main.process_mode = Node.PROCESS_MODE_DISABLED
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	ui.send = func(what: String, a: Dictionary) -> void: sent.append([what, a])
	home = Vector2i(int(st.builds[sim.hq_bid(cid)].x), int(st.builds[sim.hq_bid(cid)].y))
	gear = ui._panels["gear"]
	st.guide_done = true
	for id: String in sizes:
		tag = id
		get_window().size = Vector2i(SIZES[id][0], SIZES[id][1])
		ui.apply_scale()
		await frames(8)
		await run()
		first = false
	print("problems: ", bad)
	get_tree().quit(1 if bad > 0 else 0)


func practice_page() -> void:
	var t: UiTitle = ui._title
	t.page("practice")
	await frames(5)
	var picks := with_meta("pklass", t)
	ok(picks.size() == 7 and picks.map(func(b: Node) -> String: return b.text) == ["Swordsman", "Gunner", "Explosives expert", "Engineer", "Medic", "Mage", "No class"], "Fight a boss: pick a class, or none: %s" % [picks.map(func(b: Node) -> String: return b.text)])
	ok(t._box.get_global_rect().end.y <= ui.size.y + 1.0, "the page still fits the screen")
	for b: Node in picks:
		if b.get_meta("pklass") == "gun":
			b.pressed.emit()
	await frames(5)
	var seen := []
	var take := func(what: String, info: Dictionary) -> void: seen.append([what, info])
	var real: Array = ui.menu_choice.get_connections()      # main must not start the fight here
	for c: Dictionary in real:
		ui.menu_choice.disconnect(c.callable)
	ui.menu_choice.connect(take)
	var was: bool = ui.practice
	t.choose("practice")
	ui.menu_choice.disconnect(take)
	for c: Dictionary in real:
		ui.menu_choice.connect(c.callable)
	ui.practice = was
	ok(t._pklass == "gun" and seen.size() == 1 and seen[0][0] == "practice" and seen[0][1].get("klass", "") == "gun", "and the fight is started as a Gunner")
	ok(texts(t).contains("Bullets slow an enemy and leave it exposed"), "the page says what the class does")
	await shot("0_practice_pick")
	t.page("main")
	await frames(3)


func run() -> void:
	var c: Dictionary = st.companies[cid]
	var p: Dictionary = st.players[pid]
	for b: int in st.builds.keys():
		if b >= 90000:
			st.builds.erase(b)
	c.stock.merge({"steel": 40, "fuel": 30, "parts": 2}, true)
	for id: String in Gear.KIT:
		c.stock.erase("k_" + id)
	while ui.right_click():
		pass
	at_home()
	sent.clear()
	# every class at every rank
	for f: String in FULL:
		for r in [1, 2, 3]:
			p["klass"] = f
			p.weapon = Gear.STARTERS[f].weapon
			p.gun = Gear.STARTERS[f].gun
			p.kit = FULL[f].slice(0, Gear.RANK_ITEMS[r - 1])
			await page()
			var all := texts(gear)
			var st_ := Gear.standing(p)
			ok(all.contains("You are %s" % Gear.a_klass(f)) and (all.contains("2 more items unlock your next power") if r < 3 else all.contains("All three ranks are yours")), "%s rank %d: who you are and what is missing" % [Gear.FAMILIES[f].title, r])
			ok(with_meta("rank").size() == 3 and all.contains(Gear.rank_text(f, 1)) and all.contains(Gear.rank_text(f, 2)) and all.contains(Gear.rank_text(f, 3)), "three ranks, each with what it gives")
			var others := Gear.FAMILIES.keys().filter(func(k: String) -> bool: return k != f)
			ok(not others.any(func(k: String) -> bool: return all.contains(Gear.FAMILIES[k].title)), "only your own class is on the page")
			var next := with_meta("next")
			var go := wax()
			if r < 3:
				var id := Gear.next_item(p)
				ok(next.size() == 1 and next[0].get_meta("next") == id and all.contains("Next: make") and all.contains(Gear.KIT[id].title) and all.contains("Costs") and all.contains("You have"), "ONE next item with what it gives and costs: %s" % Gear.KIT[id].title)
				ok(go.size() == 1 and go[0].text == "Make this" and go[0].why == "", "and one wax button: Make this")
			else:
				ok(next.is_empty() and go.is_empty() and all.contains("nothing left to make"), "with all six there is no next item and no button")
			ok(int(st_.rank) == r and with_meta("slot").size() == p.kit.size(), "six slots show the %d carried" % p.kit.size())
			ok(cut_in(gear).is_empty() and UiHud.cuts.is_empty(), "nothing is cut off: %s %s" % [cut_in(gear), UiHud.cuts])
			UiHud.cuts.clear()
			var want := "%s  %s" % [Gear.FAMILIES[f].title, ["", "To rank 2: 0 of 2 items", "To rank 3: 0 of 2 items", "Rank 3"][r]]
			ok(hud.klass_line() == want, "the plate by your health: %s" % hud.klass_line())
			await shot("%s_rank%d" % [f, r])
			if r == 1:                        # 6.1: the Gear page has the weapons of this class and nobody else's
				for part: Array in [["melee", Gear.WEAPONS], ["guns", Gear.GUNS]]:
					ui.open("gear", part[0])
					gear.redo()
					await frames(5)
					var text := texts(gear)
					var own: Array = part[1].keys().filter(func(id: String) -> bool: return Gear.made_for(id) == f)
					var rest: Array = part[1].keys().filter(func(id: String) -> bool: return Gear.made_for(id) != f)
					ok(not own.is_empty() and own.all(func(id: String) -> bool: return text.contains(part[1][id].title)) and not rest.any(func(id: String) -> bool: return text.contains(part[1][id].title)), "%s, %s: only their own: %s" % [f, part[0], own])
					ok(cut_in(gear).is_empty(), "no text is cut there")
					await shot("%s_%s" % [f, part[0]])
				await page()
	# Make this, with nothing in the way: the rules get the order
	p["klass"] = "gun"
	p.kit = ["sight", "spring"]
	st.builds[90001] = st.builds[sim.hq_bid(cid)].duplicate(true)
	st.builds[90001].merge({"kind": "factory", "x": home.x + 6, "y": home.y, "make": "shell", "next": "", "level": 0, "short": "", "load": {}, "t": 0.0, "n": 0}, true)
	await page()
	sent.clear()
	wax()[0].pressed.emit()
	await frames(3)
	ok(sent.size() == 1 and sent[0][0] == "klass_make", "Make this sends the order to the rules: %s" % [sent])
	# the same press without a factory says what is missing and opens Build
	st.builds.erase(90001)
	await page()
	sent.clear()
	wax()[0].pressed.emit()
	await frames(5)
	ok(sent.is_empty() and ui._panels["build"].visible and texts(ui).contains("You have no factory yet"), "without a factory it says so and opens Build")
	await shot("make_no_factory")
	ui.right_click()
	# being made, then ready to take
	st.builds[90001] = st.builds[sim.hq_bid(cid)].duplicate(true)
	st.builds[90001].merge({"kind": "factory", "x": home.x + 6, "y": home.y, "make": "k_drum", "next": "", "level": 0, "short": "", "load": {}, "t": 0.4, "n": 0}, true)
	await page()
	ok(wax().size() == 1 and wax()[0].text == "Being made" and wax()[0].why != "", "while a factory makes it the button says Being made")
	ok(hud.klass_step().get("text", "") == "Your Drum magazine is being made", "and the goal line says: %s" % hud.klass_step().get("text", ""))
	st.builds[90001].make = "shell"
	c.stock["k_drum"] = 1
	await page()
	ok(wax().size() == 1 and wax()[0].text == "Take it" and wax()[0].why == "" and texts(gear).contains("Drum magazine is ready"), "made: the one button is Take it")
	ok(hud.klass_step().get("text", "") == "Take your Drum magazine", "and the goal line says: %s" % hud.klass_step().get("text", ""))
	sent.clear()
	wax()[0].pressed.emit()
	await frames(3)
	ok(sent.size() == 1 and sent[0][0] == "kit_take" and sent[0][1].get("id", "") == "drum", "Take it takes it: %s" % [sent])
	await shot("gun_ready_to_take")
	c.stock.erase("k_drum")
	ok(hud.klass_step().get("text", "") == "Make your next class item", "before that the goal line says: Make your next class item")
	ui.right_click()
	await shot("goal_line")
	# an item goes back only after a question, and only where one can be taken
	p.kit = ["sight", "spring", "drum", "edge"]
	await page()
	sent.clear()
	with_meta("slot")[3].pressed.emit()
	await frames(5)
	ok(sent.is_empty() and texts(gear).contains("Put your Whetted edge back into storage?") and with_meta("drop_yes").size() == 1, "a click on an item asks first")
	await shot("drop_question")
	with_meta("drop_yes")[0].pressed.emit()
	await frames(5)
	ok(sent.size() == 1 and sent[0][0] == "kit_drop" and int(sent[0][1].get("slot", -1)) == 3, "Put it back sends it: %s" % [sent])
	at_home(60.0)
	await page()
	sent.clear()
	var slot: UiW.Btn = with_meta("slot")[0]
	slot.pressed.emit()
	await frames(5)
	ok(sent.is_empty() and slot.why != "" and with_meta("drop_yes").is_empty(), "in the field an item stays where it is: %s" % slot.why)
	# changing class: only at headquarters, and it asks
	var swap: UiW.Btn = with_meta("change")[0]
	ok(swap.why == SimSiege.KLASS_FAR, "Change class away from headquarters: %s" % swap.why)
	await shot("far_from_headquarters")
	at_home()
	await page()
	swap = with_meta("change")[0]
	ok(swap.why == "", "at headquarters it can be pressed")
	swap.pressed.emit()
	await frames(6)
	var all := texts(gear)
	ok(all.contains("Change class?") and all.contains("Swordsman") and all.contains("Explosives expert") and all.contains("Your gun items go into storage"), "it asks first, and says what happens to your items")
	ok(wax().size() == 1 and wax()[0].text == "Become a Swordsman" and with_meta("change_no").size() == 1 and with_meta("change_no")[0].text == "Stay a Gunner", "one wax button, and a way back: %s" % [wax().map(func(b: Node) -> String: return b.text)])
	ok(sent.is_empty(), "nothing is sent before the answer")
	ok(cut_in(gear).is_empty(), "nothing is cut off: %s" % [cut_in(gear)])
	await shot("change_question")
	for l: Node in with_meta("klass"):
		if l.get_meta("klass") == "blast":
			l.hit.emit()
	await frames(6)
	ok(wax()[0].text == "Become an Explosives expert", "picking the other class changes the button")
	wax()[0].pressed.emit()
	await frames(6)
	ok(sent.size() == 1 and sent[0][0] == "klass_change" and sent[0][1].get("id", "") == "blast" and not texts(gear).contains("Change class?"), "the answer sends the change: %s" % [sent])
	swap = with_meta("change")[0]
	swap.pressed.emit()
	await frames(6)
	sent.clear()
	with_meta("change_no")[0].pressed.emit()
	await frames(6)
	ok(sent.is_empty() and texts(gear).contains("You are a Gunner"), "Stay a Gunner changes nothing")
	# the plate by your health, alone on the screen
	p.kit = ["sight", "spring", "drum"]
	ui.right_click()
	await frames(4)
	ok(hud.klass_line() == "Gunner  To rank 2: 1 of 2 items", "the plate: %s" % hud.klass_line())
	await shot("hud_plate")
	p.kit = ["sight"]
	ok(hud.klass_line() == "Gunner  To rank 1: 1 of 2 items", "with one item you are still a Gunner: %s" % hud.klass_line())
	p.kit = ["sight", "spring"]
