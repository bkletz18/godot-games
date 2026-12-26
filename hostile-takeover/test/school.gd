extends Node
## Plays the lessons of "Learn to play" step by step with the keys, the mouse and the buttons a player has. Every step must end by itself.
## Without a screen, one lesson takes about half a minute:
##   godot --headless --path . --fixed-fps 60 res://test/school.tscn -- <folder> <lesson[:class]>[,<lesson>...] [first step id] [skip]
## With a picture of every step, played for two seconds and then skipped (slow without a graphics card):
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 --fixed-fps 60 res://test/school.tscn -- <folder> fight
## title in the list of lessons looks at the title page. A number at the end is the menu size.
## skip: every step is passed with its Skip button instead, which must still leave a lesson that can go on. Lines that begin with FAIL are what to read.

const Lessons := preload("res://ui/lessons.gd")
const MOST := 75.0                     # seconds of play one step may take
const DIR := "user://test-school/"

var out := "user://"
var pics := false
var bad := 0
var main: Node
var ui: UiRoot
var school: Control
var f: Fighter
var mouse := Vector2(800, 450)
var _tick := 0
var _down := {}


func ok(yes: bool, what: String) -> void:
	print("ok   " if yes else "FAIL ", what)
	bad += 0 if yes else 1


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else "user://"
	pics = DisplayServer.get_name() != "headless"
	if not pics:
		get_window().size = Vector2i(1600, 900)      # without a screen the window starts very small
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	Session.folder = DIR
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR + "lessons.cfg"))
	Settings.load_all()
	Settings._all.quality = "low"
	Settings._all.ui_scale = 1.0
	Settings.changes += 1
	RenderingServer.render_loop_enabled = not pics
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await frames(10)
	ui = main.ui
	school = ui.school
	var which: Array = a[1].split(",") if a.size() > 1 else Lessons.LIST.map(func(l: Dictionary) -> String: return l.id)
	if a.size() > 3 and a[3].is_valid_float() or a.size() > 2 and a[2].is_valid_float():
		Settings._all.ui_scale = float(a[-1])      # menu size, for the pictures
		ui.apply_scale()
	for w: String in which:
		if w == "title":
			await title()
			continue
		var p := w.split(":")
		await lesson(p[0], p[1] if p.size() > 1 else "blade", a[2] if a.size() > 2 and a[2] != "skip" and not a[2].is_valid_float() else "", "skip" in a)
	main._on_menu("menu", {})
	await frames(5)
	ok(not FileAccess.file_exists(DIR + Session.SLOT_FILES[0]), "a lesson leaves no saved game")
	print("%d FAILED" % bad if bad > 0 else "ALL GOOD")
	get_tree().quit(1 if bad > 0 else 0)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func lesson(id: String, klass: String, from: String, skip: bool) -> void:
	ui.menu_choice.emit("lesson", {"lesson": id, "klass": klass})
	await frames(5)
	f = main.fighter
	ok(school.on() and f != null and f.klass == klass, "%s starts as %s" % [id, klass])
	var name_ := "%s_%s" % [id, klass] if id == "klass" else id
	while school.on() and not school.over:
		var i: int = school.at
		var step: Dictionary = school._step
		if skip or from != "" and step.id != from:
			await frames(20)
			if school.at == i:
				if school._next.visible:
					school._done()
				else:
					school.skip()
			await frames(70)
			if skip:
				ok(school.over or school.at > i, "%s %s can be skipped" % [name_, step.id])
				if not school.over and school.at <= i:
					break
			continue
		from = ""
		var t0 := Time.get_ticks_msec()
		var t := 0.0
		var shown := false
		_down = {}
		while school.on() and not school.over and school.at == i and t < MOST:
			if school._won < 0.0:
				drive(id, String(step.id), t)
			else:
				hands_off()
			await get_tree().physics_frame
			t += 1.0 / 60.0
			if pics and (t > 2.0 or school._won >= 0.0):
				shown = true
				break
		hands_off()
		if pics:
			if shown:
				await shot("%s_%02d_%s" % [name_, i + 1, step.id])
				school.skip()
				await frames(3)
			continue
		var fine: bool = school.over or school.at == i + 1
		ok(fine, "%s %d %s: %.1f s%s" % [name_, i + 1, step.id, t, "" if fine else "   at step %d, n = %s, how = %s, pos %s, act %s" % [school.at + 1, school._n, school.how_line(), f.pos, f.act]])
		if not fine:
			school.skip()
			await frames(5)
	hands_off()
	await frames(10)
	ok(school.over and school._end != null, "%s ends with its last page" % name_)
	ok(id in school.done_list(), "%s is kept as done" % name_)
	if pics:
		await shot("%s_99_end" % name_)


## Nothing is drawn between two pictures: without a graphics card every frame costs a second or more.
func title() -> void:
	ok(ui._title._box.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text == "Learn to play" and b.kind == "go"), "a first start points at the lessons")
	for p: String in ["main", "learn", "learn_klass"]:
		if p == "learn_klass":
			school.keep_done("fight")
			school.keep_done("guns")
		ui._title.page(p)
		await frames(5)
		if pics:
			await shot("title_" + p)
	ui._title.page("learn")
	await frames(5)
	if pics:
		await shot("title_learn_some")
	ok(ui._title._box.scale.y > 0.8 and ui._title._box.get_global_rect().end.y <= ui.size.y, "all %d lessons fit on their page, at %d%% of its size" % [Lessons.LIST.size(), roundi(ui._title._box.scale.y * 100.0)])
	ui._title.page("main")
	await frames(5)
	if pics:
		await shot("title_main_some")
	var need: float = ui._title._box.get_combined_minimum_size().y
	print("     the first page needs %d of %d" % [need, ui.size.y])


func shot(name_: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, name_], 0.88)
	RenderingServer.render_loop_enabled = false


# ---------------------------------------------------------------- hands

func hands_off() -> void:
	for a: String in ["move_left", "move_right", "move_up", "move_down", "guard", "attack", "heavy", "draw", "orders", "ping"]:
		if Input.is_action_pressed(a):
			Input.action_release(a)


func press(a: String) -> void:
	main._pressed[StringName(a)] = true


func key(a: String) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = true
	main._unhandled_input(e)


func hold(a: String, yes: bool) -> void:
	if yes and not Input.is_action_pressed(a):
		Input.action_press(a)
		press(a)
	elif not yes and Input.is_action_pressed(a):
		Input.action_release(a)


func point(at: Vector2, screen := false) -> void:
	mouse = at if screen else main.view.world_to_screen(at)
	if pics:
		get_viewport().warp_mouse(mouse)
		return
	var e := InputEventMouseMotion.new()      # without a screen the mouse only moves this way
	e.position = get_viewport().get_screen_transform() * mouse
	e.global_position = e.position
	Input.parse_input_event(e)


func walk(to: Vector2, near := 1.0) -> bool:
	var d: Vector2 = to - f.pos
	if d.length() < near:
		stop()
		return true
	var cam := get_viewport().get_camera_3d()
	var right := Vector2(cam.global_basis.x.x, cam.global_basis.x.z).normalized()
	var fwd := -Vector2(cam.global_basis.z.x, cam.global_basis.z.z).normalized()
	var way := d.normalized().rotated(0.9 * sin(_tick * 0.02) if _stuck() else 0.0)
	hold("move_right", way.dot(right) > 0.35)
	hold("move_left", way.dot(right) < -0.35)
	hold("move_up", way.dot(fwd) > 0.35)
	hold("move_down", way.dot(fwd) < -0.35)
	return false


var _was := Vector2.ZERO
var _slow := 0


func _stuck() -> bool:
	if _tick % 30 == 0:
		_slow = _slow + 1 if f.pos.distance_to(_was) < 0.8 else maxi(0, _slow - 1)
		_was = f.pos
	return _slow > 1


func stop() -> void:
	for a: String in ["move_left", "move_right", "move_up", "move_down"]:
		hold(a, false)


func near(all := false) -> Dictionary:
	var best := {}
	var least := INF
	for fid: int in ui.state.foes:
		var x: Dictionary = ui.state.foes[fid]
		var d := Vector2(x.x, x.y).distance_to(f.pos)
		if x.act != "dead" and not Attacks.on_side(x, ui.cid) and d < least and (all or d < 60.0) and x.kind != "nest":
			least = d
			best = x
	return best


func where(x: Dictionary) -> Vector2:
	return Vector2(x.x, x.y)


func every(n: int) -> bool:
	return _tick % n == 0


## Blocks, parries or rolls what comes. how: "parry", "block", "roll", "none"
func defend(how := "parry") -> bool:
	var c: Dictionary = f.incoming()
	if c.is_empty() or f.down:
		hold("guard", false)
		return false
	if c.get("red", false):
		hold("guard", false)
		if float(c.left) < 0.16:
			press("roll")
		return true
	if how == "none":
		return false
	point(c.at)
	if how == "roll":
		if float(c.left) < 0.12:
			press("roll")
	elif how == "block":
		hold("guard", float(c.left) < 1.2)
	else:
		hold("guard", float(c.left) < 0.1)
	return true


func fight(reach := 1.9, heavy := true) -> void:
	var x := near()
	if x.is_empty():
		stop()
		return
	if defend():
		stop()
		return
	hit(x, reach)
	if heavy and f.built >= 2.0 and every(30):
		press("heavy")


func hit(x: Dictionary, reach := 1.9, what := "attack") -> void:
	point(where(x))
	var rad: float = Attacks.radius_of(x)
	if where(x).distance_to(f.pos) > reach + rad:
		walk(where(x), reach + rad)
	else:
		stop()
		if every(12):
			press(what)


func button(from: Node, label: String) -> bool:
	for b in from.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and String(b.text).strip_edges().begins_with(label) and not b.disabled:
			b.pressed.emit()
			return true
	return false


## Does what the card's goal says: opens the menu, takes the building in hand and clicks a green spot.
func build() -> void:
	if not every(20):
		return
	var g: Dictionary = school.goal()
	if g.is_empty():
		return
	if not g.has("pick"):
		if ui._panels[g.nav].visible and (not g.has("tab") or ui._panels[g.nav].tab == g.tab):
			if String(g.id) == "tractor":
				button(ui._panels.build, Defs.fmt(g.cost))
		else:
			ui.open(g.nav, g.get("tab", ""))
		return
	if ui.picked != g.pick:
		if ui.holding():
			ui.stop_building()
		if not ui._panels.build.visible:
			ui.open("build", g.tab)
			return
		ui.pick_build(g.pick)
		return
	var spot := Vector2.INF
	if g.pick == "claim":
		spot = (Vector2(g.plot) + Vector2(0.5, 0.5)) * Defs.CLAIM * Defs.CELL
	else:
		var want := "iron_ore" if String(g.place).contains("iron") else "coal" if String(g.place).contains("coal") else ""
		var top := -INF
		for h: Dictionary in Checks.help_cells(ui.state, main.world, ui.cid, g.pick):
			if h.has("land") or want != "" and Guide.under(school._look(), h.x, h.y) != want:
				continue
			var at := (Vector2(h.x, h.y) + Vector2(Defs.BUILDS[g.pick].size) * 0.5) * Defs.CELL
			if h.good * 100.0 - at.distance_to(f.pos) > top:
				top = h.good * 100.0 - at.distance_to(f.pos)
				spot = at
	if spot != Vector2.INF:
		point(spot)
		main._click()


# ---------------------------------------------------------------- the player

func drive(lesson_id: String, id: String, t: float) -> void:
	_tick += 1
	var x := near()
	if school._next.visible:
		if t > 1.0:
			school._next.pressed.emit()
		return
	if school._step.has("look"):
		look()
		return
	match id:
		"walk": walk(school._step.point.call()[0])
		"combo": hit(x) if not x.is_empty() else stop()
		"heavy":
			if lesson_id == "guns":
				shoot(x)
				if f.built >= 1.3 and every(25):
					press("heavy")
			elif not x.is_empty():
				hit(x)
				if f.built >= 1.2 and every(25):
					press("heavy")
		"roll":
			if every(60):
				press("roll")
		"red", "guard", "parry", "counter":
			if x.is_empty():
				return
			point(where(x))
			if defend("block" if id == "guard" else "parry"):
				stop()
			elif where(x).distance_to(f.pos) > 2.2:
				walk(where(x), 2.0)
			elif id == "counter" and f._parried < 0.4 and every(4):
				press("attack")
		"flask":
			if t > 1.0 and every(30):
				press("flask")
		"lock":
			if t > 1.0 and every(40) and not x.is_empty():
				point(where(x))
				key("lock")
		"swap":
			if t > 0.5 and every(30):
				press("swap")
		"shoot": shoot(x)
		"reload":
			if every(30):
				press("reload")
		"feed":
			if f.hand != "blade":
				if every(20):
					press("swap")
			elif not x.is_empty():
				hit(x)
		"breath":
			if not x.is_empty():
				hit(x, 1.9, "attack")
				if f._hit_ago < 0.3 and f._swap_rest <= 0.0 and every(3):
					press("swap")
				elif f.hand == "gun" and every(40):
					press("swap")
		"spells":
			if not x.is_empty():
				point(where(x))
			if every(50):
				press("spell_%d" % (1 + (_tick / 50) % 4))
		"flash":
			if f.flash_left > 0.0 and not x.is_empty():
				point(where(x))
				if every(6):
					press("attack")
			elif not x.is_empty():
				hit(x)
		"back":
			if x.is_empty():
				return
			point(where(x))
			if f.caught > 0:
				hold("guard", false)
				if every(10):
					press("attack")
			else:
				defend()
		"over", "ride": ride(id)
		"leader", "pack", "depth": fight()
		"hunt":
			if ui.state.get("hunt", {}).is_empty():
				if every(60):
					key("hunt")
			elif x.is_empty() or where(x).distance_to(f.pos) > 25.0:
				var w: Dictionary = ui.state.hunt[ui.cid]
				walk(Vector2(w.x, w.y))
			else:
				fight()
		"put_on":
			if school.far_from_home(8.0):
				walk(main._home(), 0.5)
			elif every(20):
				stop()
				if not ui._panels.gear.visible or ui._panels.gear.tab != "melee":
					ui.open("gear", "melee")
				elif not button(ui._panels.gear, "Put on"):
					button(ui._panels.gear, "Change")
		"slash":
			if ui.panel_open():
				ui.right_click()
			elif not x.is_empty():
				point(where(x))
				if where(x).distance_to(f.pos) > 5.0:
					walk(where(x), 5.0)
				else:
					stop()
					if every(40):
						press("heavy")
		"trick", "use", "burst", "rank2": klass_step(id, x)
		"drawn": drawn(x)
		"ult": ult(x)
		"make":
			if every(20):
				if not ui._panels.gear.visible:
					ui.open("gear", "kit")
				else:
					button(ui._panels.gear, "Make this")
		"take", "fourth":
			if ui.panel_open() and school.far_from_home(8.0):
				ui.right_click()
			elif school.far_from_home(8.0):
				walk(main._home(), 0.5)
			elif every(20):
				stop()
				if not ui._panels.gear.visible:
					ui.open("gear", "kit")
				else:
					button(ui._panels.gear, "Take it")
		"farm", "fields", "drill", "power", "kitchen", "refinery", "tractor", "factory", "tower", "camp", "mortar", "warp_pad": build()
		"harvest":
			if ui.panel_open() or ui.holding():
				ui.right_click()
		"switch":
			use_building("kitchen")
			if ui.target != 0 and every(20):
				ui.cmd("make", {"bid": ui.target, "good": "ration"})
		"upgrade":
			use_building("factory")
			if ui.target != 0 and every(20):
				button(ui._panels.target, "Upgrade")
		"sell", "keep", "contracts":
			if every(20):
				var tab: String = school.goal().get("tab", "")
				if not ui._panels.market.visible or ui._panels.market.tab != tab:
					ui.open("market", tab)
				elif id == "sell":
					button(ui._panels.market, "Sell")
				elif id == "contracts":
					button(ui._panels.market, "Deliver")
				elif not button(ui._panels.market, "+"):
					button(ui._panels.market, "-")
		"skill":
			if every(20):
				if not ui._panels.skills.visible:
					ui.open("skills")
				else:
					button(ui._panels.skills, "Learn")
		"gear":
			if every(20):
				if not ui._panels.gear.visible or ui._panels.gear.tab != "armor":
					ui.open("gear", "armor")
				elif ui._panels.gear.pick.get("armor", "") != "vest":
					ui._panels.gear.pick["armor"] = "vest"
					ui._panels.gear.redo()
				else:
					button(ui._panels.gear, "Make it")
		"map":
			if every(20):
				if not ui.map_open():
					ui.toggle("map")
				else:
					ui._map._pick(ui._map.size * 0.5 + Vector2(90, 40))
		"crate":
			if not school._step.point.call().is_empty():
				walk(school._step.point.call()[0], 0.3)
		"item":
			if every(20):
				if not ui._panels.gear.visible or ui._panels.gear.tab != "items":
					ui.open("gear", "items")
				else:
					button(ui._panels.gear, "Use it")
		"nest":
			if ui.panel_open():
				ui.right_click()
				return
			var p: Array = school._step.point.call()
			if not x.is_empty() and where(x).distance_to(f.pos) < 6.0:
				fight()
			elif not p.is_empty():
				point(p[0])
				if walk(p[0], 2.6) or _stuck():
					if every(12):
						press("attack")
		"portal":
			if walk(UiFacts.portal() + Vector2(0, 5), 1.5) and every(30):
				if not ui._panels.portal.visible:
					use()
				elif not button(ui._panels.portal, "Go in"):
					button(ui._panels.portal, "Enter")
		"chest":
			var c: Variant = ui.facts.chest()
			if ui._cards.visible and every(20):
				if not button(ui._cards, "Take the bag home"):
					button(ui._cards, "Leave")
			elif c is Vector2:
				walk(c, 0.5)
			elif c is Dictionary:
				walk(where(c), 0.5)
		"orders":
			if ui.panel_open():
				ui.right_click()
			elif not ui.wheel_open():
				if every(30):
					ui.hold_orders(true)
			elif t > 1.0 and every(20):
				ui._wheel.pointer = ui._wheel.at + ui._wheel.spot(2)
				ui._wheel.hot = 2
				await get_tree().process_frame
				await get_tree().process_frame
				ui.hold_orders(false)
				ui._wheel.pointer = null
		"return":
			if ui.map_open():
				ui.close_map()
			ride_home()
		"cannon":
			if every(20):
				if not ui.map_open():
					key("cannon")
				else:
					ui._map.mid = World.lair("hills") / Defs.CELL      # a click only counts on what the window shows
					ui._map._view()
					point(ui._map.get_global_transform() * ui._map.pixel(World.lair("hills") / Defs.CELL), true)
					ui._map._pick(ui._map.pixel(World.lair("hills") / Defs.CELL))
		"wake":
			if walk(World.lair("hills"), 12.0) and every(30):
				key("use")
		"harden", "win":
			var w := ui.venture.warden()
			if not w.is_empty():
				boss(w)
		"change":
			var w := ui.venture.warden()
			if not w.is_empty():
				if f.hand == "blade" and f.gun != "" and every(20):
					press("swap")
				shoot(w)
				defend()
				if every(70):
					press("spell_%d" % (1 if every(140) else 3))
		"anchors":
			var to := {}
			for a: Dictionary in ui.venture.anchors():
				if to.is_empty() or where(a).distance_to(f.pos) < where(to).distance_to(f.pos):
					to = a
			if to.is_empty():
				return
			if defend():
				return
			point(where(to))
			if f.hand == "gun" and every(20):
				press("swap")
			if walk(where(to), 2.4) and every(12):
				press("attack")
		"rip":
			if ui._rip.visible:
				if every(20):
					ui._rip._press()
			elif every(20):
				if not ui._panels.cards.visible:
					ui.open("cards")
				else:
					button(ui._panels.cards, "Rip a pack")
		"effect", "boost":
			if ui._rip.visible:
				if every(20):
					ui._rip._press()
			elif every(40):
				var want := "burn" if id == "effect" else "wide"
				for k: Dictionary in Deck.bag(school.me()):
					if k.id == want:
						ui.cmd("deck", {"do": "put", "c": k.c, "slot": "attack"})
						break
		"try":
			if ui.panel_open():
				ui.right_click()
			elif not x.is_empty():
				hit(x)
		"gate", "front":      # the way through the rooms is not walked here: this is about the steps
			var part: Vector2 = Sim.Raid.at_of(school.depot(), 14 if id == "gate" else Sim.Raid.FRONT)
			if f.pos.distance_to(part) > 16.0 or id == "front" and f.pos.distance_to(part) > 8.0:
				f.pos = part + Sim.Raid.out_way(school.depot()) * (13.0 if id == "gate" else 5.0)
			point(part)
			if every(120):
				key("ping")
		"in":
			if every(90):
				f.pos = Sim.Raid.at_of(school.depot(), Sim.Raid.FRONT)
		"plaque": f.pos = Sim.Raid.Halls.spot(Sim.Raid.Halls.PLAQUES[2][1]) + Vector2(0, 4)
		"bells":
			var bell: Array = [Sim.Raid.at_of(school.depot(), Sim.Raid.BELL + int(school.depot().order[mini(int(school.depot().rung), 3)]))]
			if f.pos.distance_to(bell[0]) > 4.0:
				f.pos = bell[0] + Vector2(0, 2.4)
			point(bell[0])
			if every(50):
				press("attack")
		"foreman":
			var o: Dictionary = Sim.Raid.boss_of(ui.state)
			if o.is_empty():
				f.pos = Sim.Raid.Halls.spot(Vector2(32, 20))
			elif o.has("ward"):
				point(where(o))
				if t > 1.0 and every(90):
					Input.action_press("ping")
					key("ping")
				elif every(75):
					Input.action_release("ping")
			elif not defend():
				hit(o)
		"core":
			var core: Vector2 = Sim.Raid.at_of(school.depot(), Sim.Raid.CORE)
			if f.pos.distance_to(core) > 5.0:
				f.pos = core + Vector2(0, 3.6)
			point(core)
			if every(12):
				press("attack")
		"leader":
			if not x.is_empty():
				fight()
		"lair": walk(World.lair("hills"), 18.0)
		"sam", "look": walk(school._step.point.call()[0] if not school._step.point.call().is_empty() else f.pos, 1.0)
		"revive":
			walk(school._step.point.call()[0] if not school._step.point.call().is_empty() else f.pos, 1.0)
			Input.action_press("use")
		"ping":
			if not x.is_empty() and every(40):
				point(where(x))
				key("ping")
		"crack": hit(x) if not x.is_empty() else stop()
		"ask":
			if t > 1.5 and every(30) and not ui._hud.asked().is_empty():
				ui._hud.answer(true)


func look() -> void:
	if not every(25):
		return
	var l: Array = school._step.look
	if school._opened:
		if every(75):
			ui.close_panel(ui._panels[l[0]])
	elif l[0] == "target":
		use_building(l[1])
	else:
		ui.open(l[0], l[1])


func use() -> void:
	var e := InputEventAction.new()
	e.action = "use"
	e.pressed = true
	ui._unhandled_input(e)
	if not get_viewport().is_input_handled():
		main._unhandled_input(e)


func use_building(kind: String) -> void:
	if ui.target != 0:
		stop()
		return
	if ui.holding() or ui.panel_open():
		ui.right_click()
		return
	var b: Dictionary = school._own_build(kind)
	if not b.is_empty() and walk(Sim.build_pos(b), 4.2) and every(5):
		key("use")


func ride_home() -> void:
	if ui.panel_open():
		ui.right_click()
		return
	var b: Dictionary = school._own_build("warp_pad")
	var to: Vector2 = Sim.build_pos(b) if school._step.id == "ride" else school.home()
	if f.pos.distance_to(to) > 5.0:
		walk(to, 4.5)
	else:
		stop()
		if every(60) and main._travelling().is_empty():
			key("ride")


func boss(w: Dictionary) -> void:
	if f.hand == "gun" and every(20):
		press("swap")
	if defend():
		stop()
		return
	hit(w)


func shoot(x: Dictionary) -> void:
	if x.is_empty():
		return
	if f.hand != "gun":
		if every(25):
			press("swap")
		return
	point(where(x))
	if where(x).distance_to(f.pos) > 8.0:
		walk(where(x), 7.0)
	else:
		stop()
	if every(14):
		press("attack")


func ride(id: String) -> void:
	if school._step.id == "ride" and lesson_is("siege"):
		ride_home()
		return
	if f.act == "ride":
		hold("guard", false)
		var c := {}
		for x: Dictionary in ui.state.foes.values():
			if x.kind == "crawler" and x.act != "dead":
				c = x
		if not c.is_empty():
			point(where(c))
			walk(where(c), 2.0)
			if every(30):
				press("attack")
		return
	if f.take_target() != 0:
		if every(8):
			key("use")
		return
	for x: Dictionary in ui.state.foes.values():
		if x.kind == "brute" and x.act != "dead":
			if x.act == "stagger":
				point(where(x))
				walk(where(x), 1.2)
			elif defend():
				stop()
			else:
				hit(x)
				if f.built >= 1.0 and every(30):
					press("heavy")
			return


func lesson_is(id: String) -> bool:
	return school.id == id


func klass_step(id: String, x: Dictionary) -> void:
	if x.is_empty():
		return
	if ui.panel_open():
		ui.right_click()
		return
	match school.klass:
		"blade":
			point(where(x))
			if defend():
				stop()
			elif id == "use" and school.marked("mark"):
				hit(x)
			elif where(x).distance_to(f.pos) > 2.2:
				walk(where(x), 2.0)
			else:
				stop()
		"gun":
			shoot(x)
			if id == "rank2" and f.mag <= 3 and every(30):
				press("roll")
			if id == "use" and f.built >= 2.0 and every(25):
				press("heavy")
		"engineer":
			if id == "use" and school.marked("short"):
				hit(x)
			elif where(x).distance_to(f.pos) > 4.0:
				point(where(x))
				walk(where(x), 3.8)
			else:
				stop()
				if every(70):
					press("roll")
		"medic":
			point(where(x))
			if id == "use":
				hit(x)
			elif defend():
				stop()
			elif id == "rank2":
				hit(x)
			elif where(x).distance_to(f.pos) > 2.2:
				walk(where(x), 2.0)
			else:
				stop()
		"mage":
			var cold := near_frozen()
			if id == "use" and not cold.is_empty():
				hit(cold, 1.9, "heavy")
			else:
				hit(x)
				if every(90) and where(x).distance_to(f.pos) < 3.5:
					press("spell_1")
		_:
			if f.hand == "gun" and every(20):
				press("swap")
			elif id == "burst" or id == "use" and school.marked("crack"):
				hit(x)
				if id == "burst" and every(50):
					press("heavy")
			elif where(x).distance_to(f.pos) > 1.8:
				point(where(x))
				walk(where(x), 1.6)
			elif every(70):
				press("roll")
			elif id == "rank2" and every(15):
				press("attack")


func near_frozen() -> Dictionary:
	for x: Dictionary in ui.state.foes.values():
		if x.act != "dead" and x.get("ice", 0.0) > 0.0:
			return x
	return {}


func drawn(x: Dictionary) -> void:
	if x.is_empty():
		return
	var k := _tick % 110
	if k < 8:
		point(where(x))
		return
	if k < 60:
		hold("draw", true)
		var all: Array = ui.state.foes.values().filter(func(o: Dictionary) -> bool: return o.act != "dead")
		if school.klass == "gun":
			point(where(all[(k / 8) % all.size()]) if k % 8 > 2 else f.pos)
		else:
			point(f.pos.lerp(where(x) + (where(x) - f.pos).normalized() * 2.0, (k - 8) / 50.0))
	else:
		hold("draw", false)


func ult(x: Dictionary) -> void:
	if x.is_empty():
		return
	if f._free() and f.ult >= 100.0 and every(30):
		press("ultimate")
		return
	var k := _tick % 60
	point(where(x) + Vector2.from_angle(k * 0.3) * 2.0)
	if f.act != "idle" and every(35):
		press("attack")
