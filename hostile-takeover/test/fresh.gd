extends Node
## "What's new" (ui/fresh.gd): starts every new thing from its button on the title page, plays it a little with the keys a player has, and checks that
## what its card promises is there. Then Start over, Next new thing, the way back, and that nothing at all was written to the player's folder.
##   XDG_DATA_HOME=/tmp/fresh-test godot --headless --path . --fixed-fps 60 res://test/fresh.tscn -- <folder> [things, like depot,flash, - for all]
## With a picture of the page and of every card (slow without a graphics card), and no playing:
##   XDG_DATA_HOME=/tmp/fresh-test xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 --fixed-fps 60 res://test/fresh.tscn -- <folder> [things]
## Lines that begin with FAIL are what to read. Every thing must have a function here with its name, so a new one without a check fails.

const NextUp := preload("res://ui/next_up.gd")
const Fresh := preload("res://ui/fresh.gd")
const Raid := preload("res://sim/raid.gd")
const Body := preload("res://view/body.gd")
const DIR := "user://test-fresh/"
const LINE_MOST := 125                 # letters: a short line

var out := ""
var pics := false
var bad := 0
var main: Node
var ui: UiRoot
var school: Control
var f: Fighter
var _tick := 0
var _was := Vector2.ZERO
var _slow := 0
var _seen := {}                        # every event of the rules since the last look: "kind:what" -> how often


func ok(yes: bool, what: String) -> void:
	print("ok   " if yes else "FAIL ", what)
	bad += 0 if yes else 1


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else "user://"
	pics = DisplayServer.get_name() != "headless"
	if not pics:
		get_window().size = Vector2i(1600, 900)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	Session.folder = DIR
	var keep := FileAccess.open(DIR + Session.SLOT_FILES[0], FileAccess.WRITE)      # a game of the player's own: it must come out as it went in
	keep.store_string('{"seed": 1}')
	keep.close()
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
	main.session.events.connect(func(list: Array) -> void:
		for e: Dictionary in list:
			var k := "%s:%s" % [e.kind, e.get("what", "")]
			_seen[k] = int(_seen.get(k, 0)) + 1)
	var before := _on_disk("user://")
	var all: Array = Fresh.LIST[0].things.map(func(x: Dictionary) -> String: return x.id)
	for v: Dictionary in Fresh.LIST.slice(1, 9 if a.size() > 1 and a[1] != "-" else 1):      # by name, the version before too
		all.append_array(v.things.map(func(x: Dictionary) -> String: return x.id))
	var which: Array = a[1].split(",") if a.size() > 1 and a[1] != "-" else all
	ok(_button(ui._title, "What's new") != null, "the title page has a button for it")
	ui._title.page("fresh")
	await frames(5)
	ok(ui._title._box.scale.x == 1.0, "the page fits %d x %d without being made smaller" % [ui.size.x, ui.size.y])
	if pics:
		await shot("page")
		ui._title.page("main")
		await frames(5)
		await shot("title")
	ui._title._slots[0].merge({"used": true, "ok": true, "name": "Acme", "t": 0.0, "when": 1}, true)      # the longest first page: with a game to go on with
	ui._title.page("main")
	await frames(5)
	var box: Control = ui._title._box
	ok(box.get_global_rect().end.y <= ui.size.y and box.scale.y > 0.9, "the first page with a saved game fits too, at %d%% of its size" % roundi(box.scale.y * 100.0))
	for id: String in which:
		await start(id)
		if not has_method("_" + id):
			ok(false, "%s has no check in this test" % id)
		elif pics:
			await photo(id)
		else:
			await call("_" + id)
		hands_off()
	if not pics:
		await ways(all)
	main._on_menu("menu", {})
	await frames(5)
	var after := _on_disk("user://")
	ok(before == after, "nothing was written to the player's folder%s" % ["" if before == after else "   before %s after %s" % [before, after]])
	print("%d FAILED" % bad if bad > 0 else "ALL GOOD")
	get_tree().quit(1 if bad > 0 else 0)


## Every file and what is in it. Not the engine's own: logs and shaders.
func _on_disk(at: String) -> Dictionary:
	var got := {}
	for n in DirAccess.get_files_at(at):
		got[at + n] = FileAccess.get_md5(at + n)
	for d in DirAccess.get_directories_at(at):
		if not d in ["logs", "shader_cache", "vulkan"]:
			got.merge(_on_disk(at + d + "/"))
	return got


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func wait(s: float) -> void:
	await frames(roundi(s * 60.0))


## Plays until something is true. Returns whether it was.
func until(what: Callable, most: float, each := Callable()) -> bool:
	for i in roundi(most * 60.0):
		if what.call():
			hands_off()
			return true
		_tick += 1
		if each.is_valid():
			each.call()
		await get_tree().physics_frame
	hands_off()
	return what.call()


func start(id: String) -> void:
	if school.on():
		school.leave_for("fresh")
	else:
		ui._title.page("fresh")
	await frames(3)
	if not Fresh.LIST[0].things.any(func(x: Dictionary) -> bool: return x.id == id):      # a version before: its button first
		for b in ui._title.find_children("*", "Button", true, false):
			if b.get_meta("version", "") == Fresh.LIST.filter(func(v: Dictionary) -> bool: return v.things.any(func(x: Dictionary) -> bool: return x.id == id))[0].version:
				b.pressed.emit()
				break
		await frames(3)
	for b in ui._title.find_children("*", "Button", true, false):
		if b.get_meta("fresh", "") == id:
			b.pressed.emit()
			break
	await wait(0.6)
	f = main.fighter
	_seen.clear()
	if id == "storm":                      # the prize comes first and covers the card until one is picked
		ok(Sim.Spoils.offers(ui.state).size() == 3, "three prizes are on offer")
		main.session.command("prize", {"id": "tar"})
		await wait(0.6)
	ok(school.trying() and school.id == Fresh.MARK + id and f != null, "%s starts" % id)
	card(id)


## What every card has.
func card(what: String) -> void:
	var lines: Array = school._step.lines.call() if school._step.lines is Callable else school._step.lines
	ok(lines.size() >= 2 and lines.size() <= 4 and lines.all(func(l: String) -> bool: return l.length() <= LINE_MOST), "%s: %d short lines, the longest %d letters" % [what, lines.size(), lines.map(func(l: String) -> int: return l.length()).max()])
	ok(_button(school, "Start over") != null and _button(school, "Next new thing") != null and _button(school, "Back to What's new") != null and not school._skip.is_visible_in_tree(), "%s: Start over, Next new thing and the way back, no steps to skip" % what)
	var r: Rect2 = school._card.get_global_rect()
	ok(r.end.y < 720.0 - 100.0 or ui.map_open(), "%s: the card ends at %d, so it fits a low window too" % [what, r.end.y])


func photo(id: String) -> void:
	await wait(1.5)
	if id == "depot":
		await shot("depot")
		var b := Raid.base(ui.state)
		f.pos = Raid.at_of(b, 14) + Raid.out_way(b) * 7.0
		await wait(1.2)
		await shot("depot_gate")
		return
	if id == "map":
		await shot("map_open")
		ui.close_map()
		await wait(1.0)
		await shot("map_closed")
		return
	if id == "outfits":
		for k: String in ["gun", "blast", "blade"]:
			school.set_klass(k)
			await wait(0.6)
			await shot("outfits_" + k)
		return
	var picks: Array = school._picks(school._step)
	if picks.is_empty():
		await shot(id)
	for p: Array in picks:
		school.set_pick(p[0])
		await wait(1.6)
		await shot("%s_%s" % [id, p[0]])


func shot(name_: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, name_], 0.9)
	RenderingServer.render_loop_enabled = false
	print("     picture ", name_)


# ---------------------------------------------------------------- hands

func hands_off() -> void:
	for a: String in ["move_left", "move_right", "move_up", "move_down", "guard", "attack", "heavy"]:
		if Input.is_action_pressed(a):
			Input.action_release(a)


func press(a: String) -> void:
	main._pressed[StringName(a)] = true


func key(a: String) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = true
	main._unhandled_input(e)


func every(n: int) -> bool:
	return _tick % n == 0


func point(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = get_viewport().get_screen_transform() * main.view.world_to_screen(at)
	e.global_position = e.position
	Input.parse_input_event(e)


func walk(to: Vector2, near := 1.0) -> bool:
	var cam := get_viewport().get_camera_3d()
	if _tick % 30 == 0:
		_slow = _slow + 1 if f.pos.distance_to(_was) < 0.8 else maxi(0, _slow - 1)
		_was = f.pos
	var way := (to - f.pos).normalized().rotated(1.2 * signf(sin(_tick * 0.02)) if _slow > 1 else 0.0)      # stuck on a rock: round it
	var there := f.pos.distance_to(to) < near
	var right := Vector2(cam.global_basis.x.x, cam.global_basis.x.z).normalized()
	var fwd := -Vector2(cam.global_basis.z.x, cam.global_basis.z.z).normalized()
	for x: Array in [["move_right", way.dot(right)], ["move_left", -way.dot(right)], ["move_up", way.dot(fwd)], ["move_down", -way.dot(fwd)]]:
		if x[1] > 0.35 and not there:
			Input.action_press(x[0])
		elif Input.is_action_pressed(x[0]):
			Input.action_release(x[0])
	return there


func _button(from: Node, label: String) -> Button:
	for b in from.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and String(b.text).strip_edges() == label:
			return b
	return null


func switch(kind: String, to: String) -> void:
	for b in school._switches.find_children("*", "Button", true, false):
		if b.get_meta(kind, "") == to:
			b.pressed.emit()
			await wait(0.4)
			return
	ok(false, "no button on the card for %s" % to)


func foes() -> Array:
	return school._mine().filter(func(x: Dictionary) -> bool: return x.act != "dead")


func spot(x: Dictionary) -> Vector2:
	return Vector2(x.x, x.y)


func near(all: Array) -> Dictionary:
	var best := {}
	for x: Dictionary in all:
		if best.is_empty() or spot(x).distance_to(f.pos) < spot(best).distance_to(f.pos):
			best = x
	return best


func seen(what: String) -> int:
	return int(_seen.get(what, 0))


func hit(x: Dictionary) -> void:
	if x.is_empty():
		return
	point(spot(x))
	if f.hand == "gun" or walk(spot(x), 1.9 + Attacks.radius_of(x)):
		hands_off()
		if every(12):
			press("attack")


# ---------------------------------------------------------------- one for each new thing

func _town() -> void:
	await wait(0.5)
	ok(SimTown.inside(ui.state, ui.pid) and SimTown.open(ui.state), "you stand in the town")
	for who: String in ["smith", "merchant", "doctor", "chef"]:
		await switch("pick", who)
		await wait(0.5)
		ok(SimTown.near(ui.state, ui.pid) == who, "%s is within reach" % who)
	card("town")


func _cards() -> void:
	await wait(0.5)
	var p: Dictionary = ui.state.players[ui.pid]
	ok(p.get("packs", []).size() == 3 and ui._panels["cards"].visible, "three packs and the page of cards")
	ok(SimPacks.can_open(ui.state, ui.pid) == "" and SimDeck.can_change(ui.state, ui.pid) == "", "they can be opened and used here: %s %s" % [SimPacks.can_open(ui.state, ui.pid), SimDeck.can_change(ui.state, ui.pid)])
	for x: Dictionary in p.packs.duplicate():
		main.session.command("pack", {"id": x.id})
		await wait(0.3)
	p = ui.state.players[ui.pid]
	ok(p.get("packs", []).is_empty() and SimDeck.every(p).size() > 5, "%d cards came out" % SimDeck.every(p).size())
	card("cards")


func _box() -> void:
	ok(await until(func() -> bool: return Sim.Box.pending(ui.state, ui.pid), 4.0), "a box lands")
	ok(await until(func() -> bool: return Sim.Box.near(ui.state, ui.pid, f.pos) != 0, 12.0, func() -> void:
		for b: Dictionary in Sim.Box.all(ui.state).values():
			walk(Vector2(b.x, b.y), 1.5)), "you can walk up to it")
	hands_off()
	key("use")
	ok(await until(func() -> bool: return seen("box:open") > 0, 2.0), "and open it")
	ok(await until(func() -> bool: return not ui.state.players[ui.pid].get("packs", []).is_empty(), 15.0), "a pack is in it")
	ok(await until(func() -> bool: return Sim.Box.pending(ui.state, ui.pid), 25.0), "and the next box lands")
	card("box")


func _files() -> void:
	for n: String in ["3", "5"]:
		await switch("pick", n)
		await wait(0.4)
		ok(ui.state.files.found.size() == int(n) and ui._panels["files"].visible, "%s files on the page" % n)
	ok(Sim.Files.whole(ui.state) and Sim.Files.has(ui.state, "anchors"), "with all of them the Warden is weaker")
	card("files")


func _sign() -> void:
	for k: String in Gear.STARTERS:
		if school.klass != k:
			await switch("klass", k)
		await wait(0.3)
		var id: String = school.pick
		ok(Gear.can_hold(k, id) and Gear.Signature.rank(ui.state.players[ui.pid], id) == Gear.Signature.MOST, "%s: %s is mastered" % [k, id])
	ok(await until(func() -> bool: return f.built >= 2.0, 6.0), "the charge fills up")
	card("sign")


func _merger() -> void:
	for sam: String in ["medic", "engineer", "gun"]:
		await switch("pick", sam)
		var was := seen("move:merger")
		ok(await until(func() -> bool: return ui.state.fighters.has(2) and not main.session.sim.foes.mv.offers.is_empty(), 14.0), "Sam the %s fires first" % sam)
		await wait(0.4)
		press("ultimate")
		ok(await until(func() -> bool: return seen("move:merger") > was, 2.0), "and yours joins")
		await wait(2.0)
	card("merger")


func _depot() -> void:
	var st: Dictionary = ui.state
	var b := Raid.base(st)
	ok(Raid.stands(st) and Raid.left(b).core == 1, "the depot stands, whole")
	ok(Raid.off(b, f.pos) > Raid.WAKES and Raid.off(b, f.pos) < 50.0, "you stand outside, %d m from its walls" % Raid.off(b, f.pos))
	var gate := Raid.at_of(b, 14)
	ok(Raid.out_way(b).dot(f.pos - gate) > 0.0, "on the side of the gate")
	var m := Raid.mortar_of(st, ui.cid)
	ok(m != 0, "a mortar stands")
	if m != 0:
		var at := Sim.build_pos(st.builds[m])
		var far := 0.0
		for i in Raid.PARTS.size():
			if Raid.inner(i):
				continue
			far = maxf(far, at.distance_to(Raid.at_of(b, i)))
		ok(far <= SimSiege.MORTAR_RANGE, "every part of the depot is in its range, the furthest %d m" % far)
		ok(at.distance_to(f.pos) < 14.0, "and it is %d m from you" % at.distance_to(f.pos))
	ok(int(school.company().stock.shell) == Fresh.SHELLS and int(school.company().stock.get("bread", 0)) >= 40, "%d shells and bread in storage" % school.company().stock.shell)
	ok(is_equal_approx(f.hp, f.max_hp), "full health")
	await wait(6.0)
	ok(int(school.company().stock.shell) == Fresh.SHELLS and int(school.company().stock.get("bread", 0)) >= 40, "and nothing of it is sold by itself")
	ok(not main.session.sim.hid.get("raid", {}).get("awake", false) and is_equal_approx(f.hp, f.max_hp), "nobody touches you before you go in")
	for k: String in ["gun", "blast", "blade"]:
		await switch("klass", k)
		ok(f.klass == k and school.me().klass == k and Gear.standing(school.me()).rank >= 1, "the card makes you %s, with its two items" % Gear.a_klass(k))
	# up to the gate with the keys, then a ping with the mouse on a part of it with no creature beside it: a ping there means the creature
	await until(func() -> bool: return f.pos.distance_to(gate) < 13.0, 20.0, func() -> void: walk(gate, 12.0))
	ok(f.pos.distance_to(gate) < 14.0, "the way to the gate is open: %d m from it" % f.pos.distance_to(gate))
	await until(func() -> bool: return seen("base:mark") > 0, 12.0, func() -> void:
		f.hp = f.max_hp
		var to := Vector2.INF
		for i: int in [15, 16, 14, 1, 2]:
			if to == Vector2.INF and ui.state.foes.values().all(func(x: Dictionary) -> bool: return spot(x).distance_to(Raid.at_of(b, i)) > 5.0):
				to = Raid.at_of(b, i)
		if to != Vector2.INF:
			point(to)
			if every(40):
				key("ping"))
	ok(seen("base:mark") > 0 and not b.marks.is_empty(), "a ping marks what is under the mouse")
	var hp0: float = b.hp.reduce(func(x: float, y: float) -> float: return x + maxf(0.0, y), 0.0)
	await until(func() -> bool: return f.down, 12.0)
	var hp1: float = b.hp.reduce(func(x: float, y: float) -> float: return x + maxf(0.0, y), 0.0)
	await until(func() -> bool: return false, 12.0)
	hp1 = b.hp.reduce(func(x: float, y: float) -> float: return x + maxf(0.0, y), 0.0)
	ok(hp1 < hp0 and int(school.company().stock.shell) < Fresh.SHELLS, "the mortar answers it: %d damage, %d shells left" % [hp0 - hp1, school.company().stock.shell])
	f.pos = gate + Raid.out_way(b) * 5.0
	f.hp = 0.0
	f.down = true
	await wait(school.rest() + 0.5)
	ok(not f.down and is_equal_approx(f.hp, f.max_hp) and f.pos.distance_to(school._spot) < 2.0, "falling puts you back up outside after %d seconds" % school.rest())
	var core: float = b.hp[Raid.CORE]
	Raid.shell(main.session.sim, Raid.at_of(b, Raid.CORE), 3.0, 500.0, ui.cid)
	ok(b.hp[Raid.CORE] == core, "shells do nothing to the core")
	var gate_hp: float = b.hp[14]
	b.hp[14] = 0.0
	b.hp[Raid.VAULT] = 0.0
	b.v = int(b.v) + 1
	b.boss = "dead"
	f.pos = Raid.at_of(b, Raid.CORE) + Vector2(0, 3.6)
	await until(func() -> bool: return b.hp[Raid.CORE] < core, 10.0, func() -> void:
		f.hp = f.max_hp
		point(Raid.at_of(b, Raid.CORE))
		if every(12):
			press("attack"))
	ok(b.hp[Raid.CORE] < core and gate_hp > 0.0, "your own blows do")
	main.session.sim.hurt_part(Raid.CORE, 1.0e6, ui.pid, "melee")
	await wait(1.0)
	ok(Raid.ours(ui.state) and String(school._step.lines.call()[0]).begins_with("The ore depot is yours"), "it can be taken, and the card says so")


func _flash() -> void:
	for k: String in Gear.STARTERS:
		await switch("klass", k)
		school.Rules.clear(main.session.sim, school._foes.map(func(x: Array) -> int: return x[0]))      # blows have thrown them about: all of them anew
		await wait(0.2)
		await until(func() -> bool: return foes().size() >= 6, 8.0)
		var weak := foes().filter(func(x: Dictionary) -> bool: return x.get("still", false))
		ok(weak.size() == 5 and foes().size() == 6, "%s: five weak ones and one that bites" % k)
		var gaps: Array = weak.map(func(x: Dictionary) -> float:
			var d := 99.0
			for y: Dictionary in weak:
				d = minf(d, spot(x).distance_to(spot(y)) if not is_same(x, y) else 99.0)
			return d)
		ok(gaps.min() > 3.8 and gaps.max() < 11.0, "%s: they stand %.1f to %.1f m apart" % [k, gaps.min(), gaps.max()])
		school._n.clear()
		await until(func() -> bool: return school.n("ev:move:flash") >= 3, 40.0, func() -> void:
			f.hp = f.max_hp
			var x := near(foes().filter(func(o: Dictionary) -> bool: return o.get("still", false)))
			if f.flash_left > 0.0 and f.flash_fid != 0 and ui.state.foes.has(f.flash_fid):
				point(spot(ui.state.foes[f.flash_fid]))
				if every(6):
					press("attack")
			else:
				hit(x))
		ok(school.n("ev:move:flash") >= 3, "%s: %d flash strikes by playing" % [k, school.n("ev:move:flash")])
		if school.n("ev:move:flash") < 3:
			print("     ", school._n, " at ", f.pos, " act ", f.act, " foes ", foes().map(func(o: Dictionary) -> Array: return [roundi(spot(o).distance_to(f.pos)), o.act, o.get("still", false), roundi(o.hp)]))
	await until(func() -> bool: return foes().size() >= 6, 8.0)
	ok(foes().size() == 6, "the fallen ones come back")


func _special() -> void:
	for p: Array in [["slash", "blade", "move:slash"], ["ricochet", "gun", "move:jump"], ["sticky", "blade", "move:stick_burst"], ["slash", "blade", "move:slash"]]:
		if school.pick != p[0]:
			await switch("pick", p[0])
		await wait(1.2)
		ok(["slash", "ricochet", "sticky"].all(func(m: String) -> bool: return m in school.me().moves) and f.special() == p[0] and f.hand == p[1], "%s is on, with the %s in your hand, and all three are yours" % [p[0], p[1]])
		_seen.clear()
		await until(func() -> bool: return seen(p[2]) >= 2, 25.0, func() -> void:
			f.hp = f.max_hp
			var x := near(foes())
			if not x.is_empty():
				point(spot(x))
				if spot(x).distance_to(f.pos) > 7.0:
					walk(spot(x), 6.5)
				else:
					hands_off()
				if f.built >= 2.9 and every(20):
					press("heavy"))
		ok(seen(p[2]) >= 2 and seen("move:refuse") == 0, "%s: the rules played it %d times, %d refused" % [p[0], seen(p[2]), seen("move:refuse")])
		await wait(2.5)
		ok(f.built > Fighter.POWER_MAX - 0.1 and main.session.sim.foes.power_of(ui.pid) == Fighter.POWER_MAX, "power is full again")


func _leaders() -> void:
	for m: String in ["slash", "ricochet", "sticky", "slash"]:
		await until(func() -> bool: return not foes().is_empty() and foes()[0].act != "spawn", 6.0)
		var x: Dictionary = foes()[0] if not foes().is_empty() else {}
		ok(x.get("lead", "") == m and school.pick == m and foes().size() == 1, "%s is there, alone, %d health" % [Fighter.Specials.carrier(m), x.get("hp", 0)])
		if x.is_empty():
			return
		var hp0 := f.hp
		var hp1: float = x.hp
		await until(func() -> bool: return f.hp < hp0 and x.hp < hp1, 25.0, func() -> void: hit(x))
		ok(f.hp < hp0 and x.hp < hp1, "it fights you, and your blows count")
		var fid: int = school._foes[0][0]
		main.session.sim.foes.damage(fid, 99999.0, ui.pid, 0.0, "melee")
		await wait(Fresh.NEXT_LEADER + 0.8)
		ok(m in school.me().moves, "its move is yours")
		f.hp = f.max_hp
	await switch("pick", "sticky")
	await wait(1.0)
	ok(foes().size() == 1 and foes()[0].lead == "sticky", "the card brings the one you pick")


func _both() -> void:
	ok(f.mag == 1 and f.hand == "blade" and f.weapon == "sabre" and f.gun != "" and SimSiege.ammo_for(ui.state, ui.pid) == 0, "one bullet, sabre in hand, none in storage")
	await until(func() -> bool: return seen("move:load") >= 3, 25.0, func() -> void:
		f.hp = f.max_hp
		hit(near(foes())))
	ok(seen("move:load") >= 3 and f.mag > 1, "the sabre put %d bullets in, %d in the gun" % [seen("move:load"), f.mag])
	await until(func() -> bool: return school.n("breath") >= 1, 25.0, func() -> void:
		f.hp = f.max_hp
		hit(near(foes()))
		if f._hit_ago < 0.3 and f._swap_rest <= 0.0 and f.stamina < f.max_stamina * 0.8 and every(3):
			press("swap")
		elif f.hand == "gun" and every(40):
			press("swap"))
	ok(school.n("breath") >= 1, "a swap right after a hit gives stamina")


func awake() -> Array:
	return ui.state.foes.values().filter(func(x: Dictionary) -> bool: return x.act != "dead" and Attacks.FOES[x.kind].get("boss", false))


func _chains() -> void:
	await switch("klass", "engineer")
	await until(func() -> bool: return foes().size() == 6, 8.0, func() -> void: f.hp = f.max_hp)
	ok(foes().size() == 6 and foes().all(func(x: Dictionary) -> bool: return x.max >= 45.0), "six whole crawlers")
	ok(await until(func() -> bool: return school.n("ev:chain") >= 1, 12.0, func() -> void:
		point(spot(near(foes())))
		if every(30):
			press("spell_1")), "Chain lightning jumps")
	ok(await until(func() -> bool: return school.n("me:move:flash") >= 1, 40.0, func() -> void:
		f.hp = f.max_hp
		f.stamina = f.max_stamina
		hit(near(foes()))), "and a kill still opens the flash")
	card("chains")


func _signs() -> void:
	ok(f.ult < 20.0, "the meter starts empty")
	ok(await until(func() -> bool: return f.ult >= 100.0, 20.0, func() -> void: f.hp = f.max_hp), "and fills by itself")
	press("ultimate")
	ok(await until(func() -> bool: return f.ult < 50.0, 3.0), "the ultimate goes off")
	ok(Engine.time_scale == 1.0, "at full speed")
	card("signs")


func _spells() -> void:
	for k: String in Gear.STARTERS:
		if school.klass != k:
			await switch("klass", k)
		await wait(0.3)
		var mine: Array = ui.state.players[ui.pid].spells
		ok(mine.size() == 4 and mine.all(func(id: String) -> bool: return Gear.can_cast(k, id)), "%s casts %s" % [k, mine])
		for i in 4:
			press("spell_%d" % (i + 1))
			await wait(1.0)
			ok(f.mana >= f.max_mana - 1.0, "%s: and the mana is back" % mine[i])
		card("spells")


func _alts() -> void:
	for k: String in Gear.STARTERS:
		if school.klass != k:
			await switch("klass", k)
		ok(await until(func() -> bool: return f.ult >= 100.0, 12.0, func() -> void: f.hp = f.max_hp), "%s: the meter fills" % k)
		press("ultimate")
		ok(await until(func() -> bool: return f.ult < 60.0, 3.0), "%s: the ultimate goes off" % k)
		await wait(1.5)
	card("alts")


func _tree() -> void:
	ok(ui._panels["skills"].visible and int(ui.state.players[ui.pid].points) == 12, "the tree is open, with 12 points")
	card("tree")


func _next() -> void:
	var rows := func() -> Array: return NextUp.list(ui).map(func(x: Dictionary) -> String: return x.id)
	await wait(0.5)
	var page: UiPanel = ui._panels["gear"]
	ok(page.visible and page.tab == "kit" and rows.call().size() == NextUp.MOST and rows.call().slice(0, 2) == ["points", "pack"], "the Class page is open and says what to do: %s" % [rows.call()])
	var links: Array = page.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.has_meta("next_up"))
	ok(links.map(func(b: Button) -> String: return b.get_meta("next_up")).slice(0, 2) == ["points", "pack"], "with a button for each")
	links[0].pressed.emit()
	ok(ui._panels["skills"].visible, "the first opens the skills")
	school.me().points = 0
	for x: Dictionary in school.me().packs.duplicate():
		main.session.command("pack", {"id": x.id})
	await wait(0.5)
	ok(not "points" in rows.call() and not "pack" in rows.call() and not rows.call().is_empty(), "what is done makes room for the next: %s" % [rows.call()])
	ui.open("gear", "kit")
	await wait(0.3)
	card("next")


func _easier() -> void:
	ok(UiSkin.key("map") == "M" and UiSkin.key("market") == "X", "M is the map, X the market")
	_type(KEY_M)
	ok(await until(func() -> bool: return ui.map_open(), 2.0), "and the map key opens it")
	_type(KEY_M)
	ok(await until(func() -> bool: return not ui.map_open(), 2.0), "and closes it")
	card("easier")


func _type(code: int) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	ui.get_viewport().push_input(e)


func _helpup() -> void:
	ok(ui.state.fighters[2].down, "Sam is down")
	await until(func() -> bool: return f.pos.distance_to(school.friend_at()) < 1.5, 15.0, func() -> void: walk(school.friend_at(), 1.0))
	hands_off()
	await wait(3.5)
	ok(ui.state.fighters[2].down and SimSiege.can_help(ui.state, ui.pid) == 2, "standing there is not enough")
	Input.action_press("use")
	ok(await until(func() -> bool: return not ui.state.fighters[2].down, 5.0), "three seconds with the key held get Sam up")
	Input.action_release("use")
	ok(await until(func() -> bool: return ui.state.fighters[2].down, 8.0), "and a little later Sam falls again")
	card("helpup")


func _pad() -> void:
	await wait(2.3)
	ok(school.has("warp_pad") and Sim.Warp.can(ui.state, ui.pid, "hq") == "", "you stand by a warp pad that works: %s" % Sim.Warp.can(ui.state, ui.pid, "hq"))
	key("ride")
	await wait(0.2)
	ok(not Sim.Warp.going(ui.state, ui.pid).is_empty(), "the key starts the trip: %s" % Sim.Warp.held(ui.state, ui.pid, "hq"))
	ok(await until(func() -> bool: return f.pos.distance_to(school.home()) < 14.0, 8.0), "and you are home")
	card("pad")


func _engineer() -> void:
	await klass_card("engineer", func() -> bool: return ui.state.zones.any(func(z: Dictionary) -> bool: return z.kind == "turret"), func() -> void:
		if every(40):
			press("roll"), "a roll sets a turret")


func _medic() -> void:
	await klass_card("medic", func() -> bool: return school.n("ev:kit:dose") >= 1, func() -> void:
		f.hp = f.max_hp
		hit(near(foes())), "the third blow doses them")


func _mage() -> void:
	await klass_card("mage", func() -> bool: return school.n("ev:kit:freeze") >= 1, func() -> void:
		f.hp = f.max_hp
		hit(near(foes()))
		if every(30):
			press("spell_2"), "two chills freeze")


func klass_card(k: String, done: Callable, play: Callable, what: String) -> void:
	ok(f.klass == k and school.me().klass == k and Gear.standing(school.me()).n == 6, "you are the %s, with six items" % k)
	ok(Gear.made_for(f.weapon) == k and Gear.made_for(f.gun) == k, "with their own %s and %s" % [f.weapon, f.gun])
	await until(func() -> bool: return foes().size() == 5, 8.0, func() -> void: f.hp = f.max_hp)
	ok(foes().size() == 5, "five to try it on")
	await until(func() -> bool: return f.ult >= 100.0, 6.0, func() -> void: f.hp = f.max_hp)
	ok(f.ult >= 100.0, "the round meter is full")
	var did := await until(done, 30.0, play)
	ok(did, what)
	if not did:
		print("     ", school._n, " foes ", foes().map(func(o: Dictionary) -> Array: return [roundi(spot(o).distance_to(f.pos)), o.act, o.get("dose", 0)]))
	f.ult = 0.0
	await until(func() -> bool: return f.ult >= 100.0, 10.0, func() -> void:
		hands_off()
		f.hp = f.max_hp)
	ok(f.ult >= 100.0, "and fills up again")


func _own() -> void:
	for k: String in Gear.STARTERS:
		if school.klass != k:
			await switch("klass", k)
		var mine: Array = school._picks(school._step)
		ok(mine.size() >= 3 and mine.all(func(p: Array) -> bool: return Gear.can_hold(k, p[0])), "%s: %s" % [k, mine.map(func(p: Array) -> String: return p[0])])
		for p: Array in mine:
			if school.pick != p[0]:
				await switch("pick", p[0])
			await wait(0.2)
			var net: Dictionary = ui.state.fighters[ui.pid]
			ok(net.get("gun" if Gear.GUNS.has(p[0]) else "weapon", "") == p[0] and ResourceLoader.exists("res://assets/bodies/arm-%s.res" % p[0]), "%s in the hand" % p[0])
		card("own")


func _bosses() -> void:
	for k: String in ["repo", "board", "foreman", "warden"]:
		if school.pick != k:
			await switch("pick", k)
		await until(func() -> bool: return not awake().is_empty(), 4.0)
		ok(awake().size() == 1 and awake()[0].kind == k and main.view.BOSS_AIR.has(k), "the %s is awake, with an air of its own" % k)
		var hurt := await until(func() -> bool: return f.hp < f.max_hp, 30.0)
		ok(hurt, "and comes for you")
		f.hp = f.max_hp * 0.3
		await wait(0.3)
		ok(f.hp > f.max_hp * 0.6 and not f.down, "and your health fills up again")
		if k == "repo":
			for fid: int in ui.state.foes.keys():
				main.session.sim.foes.damage(fid, 999999.0, ui.pid, 0.0, "melee")
			await wait(1.0)
			ok(await until(func() -> bool: return awake().any(func(x: Dictionary) -> bool: return x.kind == k and x.hp > 1.0), 12.0, func() -> void: f.hp = f.max_hp), "beaten, it wakes again")
			f.hp = 0.0
			f.down = true
			await wait(school.rest() + 0.7)
			ok(not f.down, "fallen, you get up")


func _ink() -> void:
	var was := f.pos
	for k: String in ["hills", "lair", "home"]:
		await switch("pick", k)
		ok(f.pos.distance_to(was) > 20.0 and not main.world.blocked(int(f.pos.x / Defs.CELL), int(f.pos.y / Defs.CELL)), "%s: another place, on open ground" % k)
		was = f.pos


func _arms() -> void:
	for id: String in (Gear.WEAPONS.keys() + Gear.GUNS.keys()).filter(func(w: String) -> bool: return Gear.twin(w) == w):
		if school.pick != id:
			await switch("pick", id)
		var net: Dictionary = ui.state.fighters[ui.pid]
		var gun := Gear.GUNS.has(id)
		ok(net.get("gun" if gun else "weapon", "") == id and net.hand == ("gun" if gun else "blade") and ResourceLoader.exists("res://assets/bodies/arm-%s.res" % id), "%s in the hand, with its new look" % id)
	ok(foes().size() == 3, "three to try it on")


func _people() -> void:
	for k: String in ["guard", "thug", "enforcer"]:
		if school.pick != k:
			await switch("pick", k)
		await until(func() -> bool: return not foes().is_empty(), 4.0)
		ok(foes().size() == 1 and foes()[0].kind == k, "the %s is there" % k)
		f.hp = f.max_hp
		var hurt := await until(func() -> bool: return f.hp < f.max_hp, 20.0)
		ok(hurt, "the %s hits you while you stand there" % k)
		var x: Dictionary = foes()[0]
		var hp0: float = x.hp
		await until(func() -> bool: return x.hp < hp0, 15.0, func() -> void:
			f.hp = f.max_hp
			hit(x))
		ok(x.hp < hp0, "and can be hit")
		main.session.sim.foes.damage(school._foes[0][0], 99999.0, ui.pid, 0.0, "melee")
		await wait(3.0)
		ok(foes().size() == 1 and foes()[0].kind == k, "another one comes")


func _outfits() -> void:
	ok(foes().is_empty(), "nobody is in the way")
	for k: String in ["gun", "blast", "blade"]:
		await switch("klass", k)
		ok(ui.state.fighters[ui.pid].get("klass", "") == k and Body.hero(k) == "hero-" + k and f.hand == ("gun" if k == "gun" else "blade"), "the body of %s is drawn" % Gear.a_klass(k))
	var s: Vector2 = f.pos
	await until(func() -> bool: return f.pos.distance_to(s) > 8.0, 6.0, func() -> void: walk(s + Vector2(9, 0)))
	ok(f.pos.distance_to(s) > 6.0, "there is room to run")


func _map() -> void:
	await wait(0.6)
	ok(ui.map_open(), "the map opens by itself")
	ok(ui.facts.seen(World.lair("hills")) and ui.facts.seen(UiFacts.portal()), "and shows the whole land")
	card("map")
	var first: String = school._words.text
	ui.toggle("map")
	await wait(1.0)
	ok(not ui.map_open() and school._words.text != first, "closed, the card says what to look for")
	var w: World = main.world
	var least := INF
	for y in World.OLD.y:
		for x in range(World.OLD.x, World.OLD.x * 2):
			if w.way_up(x, y):
				least = minf(least, ((Vector2(x, y) + Vector2.ONE * 0.5) * Defs.CELL).distance_to(f.pos))
	ok(least < 12.0, "you stand %d m from a ramp" % least)
	await wait(5.0)
	ok(is_equal_approx(f.hp, f.max_hp), "and nothing bites you there")
	ok(not school.point().is_empty(), "a marker shows the ramp")
	card("map closed")


func _storm() -> void:
	var st: Dictionary = ui.state
	ok(Raid.ours(st) and Raid.middle(st).distance_to(f.pos) < 14.0, "the depot is yours and you stand on it")
	ok(Sim.Spoils.prize(st) == "tar", "and one can be picked")
	await until(func() -> bool: return seen("base:storm") > 0, 40.0, func() -> void: f.hp = f.max_hp)
	ok(Sim.Spoils.storm(st).get("n", 0) > 0, "they come for it: %d" % Sim.Spoils.storm(st).get("n", 0))
	for fid: int in st.foes.keys():
		if st.foes[fid].get("storm", false):
			main.session.sim.foes.damage(fid, 99999.0, ui.pid, 0.0, "melee")
	await until(func() -> bool: return seen("base:held") > 0, 15.0, func() -> void: f.hp = f.max_hp)
	ok(seen("base:held") > 0, "with all of them down it is held")


func _warden() -> void:
	var st: Dictionary = ui.state
	ok(Raid.ours(st), "the depot is taken")
	var camp: Dictionary = school._own_build("camp")
	var mortar: Dictionary = school._own_build("mortar")
	ok(not camp.is_empty() and not mortar.is_empty(), "camp and mortar stand")
	if camp.is_empty() or mortar.is_empty():
		return
	ok(int(camp.store.shell) >= 30 and int(camp.store.ration) >= 30, "the camp holds %d shells and %d rations" % [camp.store.shell, camp.store.ration])
	ok(Sim.build_pos(mortar).distance_to(World.lair("hills")) <= SimSiege.MORTAR_RANGE, "the mortar reaches the lair")
	ok(f.hp == f.max_hp and foes().is_empty(), "nobody bothers you at the start")
	await until(func() -> bool: return ui.venture.fighting(), 40.0, func() -> void:
		if walk(World.lair("hills"), 11.0) and every(30):
			key("use"))
	ok(ui.venture.fighting(), "you can walk up and wake him")
	var w: Dictionary = ui.venture.warden()
	ok(not w.is_empty() and float(w.get("max", 0.0)) > 3000.0, "he has his full health: %d" % w.get("max", 0))
	var hp0: float = w.get("hp", 0.0)
	await until(func() -> bool: return seen("shell:") >= 2, 40.0, func() -> void: f.hp = f.max_hp)
	await until(func() -> bool: return ui.venture.warden().get("hp", hp0) < hp0, 10.0, func() -> void: f.hp = f.max_hp)
	ok(seen("shell:") >= 2 and ui.venture.warden().get("hp", hp0) < hp0, "the mortar fires at him: %d shells, %d damage" % [seen("shell:"), hp0 - ui.venture.warden().get("hp", hp0)])
	f.hp = 0.0
	f.down = true
	await wait(school.rest() + 0.7)
	ok(not f.down and ui.venture.fighting(), "fallen, you get up and the siege goes on")


# ---------------------------------------------------------------- from one to the next

func ways(all: Array) -> void:
	await start("both")
	await switch_away()
	_button(school, "Next new thing").pressed.emit()
	await wait(0.6)
	ok(school.trying() and school.id == Fresh.MARK + Fresh.after("both"), "Next new thing goes to the next one")
	await switch("klass", "gun")
	await switch("pick", "enforcer")
	var x: Dictionary = foes()[0] if not foes().is_empty() else {}
	x["hp"] = 1.0
	_button(school, "Start over").pressed.emit()
	await wait(1.2)
	ok(school.id == Fresh.MARK + "people" and school.klass == "gun" and school.pick == "enforcer" and foes().size() == 1 and float(foes()[0].hp) > 100.0 and main.fighter.klass == "gun", "Start over keeps the class and the pick, and begins anew")
	_button(school, "Next new thing").pressed.emit()
	await wait(0.6)
	ok(school.klass == "gun" and main.fighter.klass == "gun", "the class goes along to the next")
	ok(Fresh.after(Fresh.LIST[0].things[-1].id) == Fresh.LIST[0].things[0].id, "after the last comes the first")
	_button(school, "Back to What's new").pressed.emit()
	await wait(0.3)
	ok(ui._title.visible and ui._title._at == "fresh" and not school.on() and main.fighter == null, "the way back leads to the list")
	ui.right_click()
	ok(ui._title._at == "main", "and a right click to the title page")
	ui.menu_choice.emit("lesson", {"lesson": "fight", "klass": "blade"})
	await wait(0.6)
	ok(school.on() and not school.trying() and school._skip.visible and not school._free_row.visible and main.fighter.easing == Fighter.EASE.easy, "a lesson afterwards is a lesson again")


## Uses the thing a little, so the next one has something to clear away.
func switch_away() -> void:
	ui.toggle("map")
	await wait(0.3)
	ui.toggle("map")
	await wait(0.3)
