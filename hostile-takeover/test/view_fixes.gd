extends Node
## Pictures of what the 5.2 design check added to the view, staged by writing straight into the state of a solo game:
## the camp band round the lair (a spot inside and one outside), the mortar ring round the camp, the Warden calm, warned, hardened
## against each family and hardened a second time, two players side by side without and with their colours, and a ping of each kind.
## godot --path . --resolution 1600x900 --fixed-fps 60 res://test/view_fixes.tscn -- <folder> [which, like camp_in,ping_foe or all] [quality]
## Software Vulkan needs about 25 s a picture. The game itself stands still meanwhile: this scene feeds the view.
const WARDEN := 9001

var main: Node
var view: WorldView
var state: Dictionary
var net: Dictionary
var out := "user://"
var only: PackedStringArray = []


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://"
	only = args[1].split(",") if args.size() > 1 and args[1] != "all" else PackedStringArray()
	main = load("res://main.tscn").instantiate()
	add_child(main)
	Settings._all.quality = args[2] if args.size() > 2 else "high"      # after main has read the settings: a computer without a graphics card starts on low
	Settings.changes += 1
	for i in 20:
		await get_tree().process_frame
	seed(1)
	main._on_menu("solo", {"name": "Test", "ceo": "engineer", "rivals": 0, "seed": 7})
	for i in 20:
		await get_tree().process_frame
	for c in main.get_children():
		if c is CanvasLayer:
			c.visible = false
	main.set_process(false)                 # from here on nothing moves but what this scene writes
	main.set_physics_process(false)
	main.set_process_input(false)
	main.set_process_unhandled_input(false)
	main.session.set_physics_process(false)
	main.session.set_process(false)
	view = main.view
	state = main.session.sim.state
	net = main.fighter.to_net()
	var lair: Vector2 = view.siege.lair
	var mate: int = main.session.sim.add_player(1, "Dana", "engineer")
	var third: int = main.session.sim.add_player(1, "Sam", "engineer")
	state.foes.clear()
	var open := _clear_spot(main.fighter.pos)      # everything but the lair is staged on open ground, where it can be seen
	print("lair at ", lair, "  open ground at ", open, "  mate ", mate, " ", third)

	# 1 two players side by side: as they were, and with their colours on them
	for id: String in ["players_before", "players_after"]:
		if not _wanted(id):
			continue
		view.set("rim", 0.0 if id == "players_before" else 1.0)
		var at := open
		_mates(at, [mate, third])
		await _settle(at)
		await _shot(id, at + Vector2(0, -1.0), Vector2(900, 560))
		view.zoom = 0.7
		await _settle(at)
		await _shot(id + "_near", at + Vector2(0, -1.0), Vector2(900, 560))
		view.zoom = 1.0
	view.set("rim", 1.0)
	state.fighters.erase(third)
	state.fighters.erase(mate)

	# 2 the Warden: calm, warned, hardened against each family, and hardened a second time
	state.boss = WARDEN
	var calm := {"region": "hills", "phase": "fight", "t0": 0.0, "stage": 0, "hard": "", "warn": {}, "anchors": [], "camp": 0, "stats": {}}
	if _wanted("warden_calm"):
		_warden(open, "idle")
		state.siege = calm.duplicate(true)
		await _settle(open + Vector2(-5, 6))
		await _shot("warden_calm", open + Vector2(0, -4.5), Vector2(760, 760))
	if _wanted("warden_warn"):
		_warden(open, "idle")
		state.siege = calm.duplicate(true)
		await _settle(open + Vector2(-5, 6))
		state.siege.warn = {"family": "blast", "at": float(state.t) + 1.4}
		for i in 2:                           # two moments of the pulse
			_run(0.35 + 0.21 * i, 0.03)
			await _shot("warden_warn_%d" % i, open + Vector2(0, -4.5), Vector2(760, 760))
	for family: String in ["blade", "gun", "blast"]:
		if not _wanted("warden_hard_" + family):
			continue
		_warden(open, "idle")
		state.siege = calm.duplicate(true)
		await _settle(open + Vector2(-5, 6))
		state.siege.merge({"stage": 1, "hard": family}, true)
		_run(2.5, 0.05)
		await _shot("warden_hard_" + family, open + Vector2(0, -4.5), Vector2(760, 760))
	if _wanted("warden_twice"):
		_warden(open, "idle")
		state.siege = calm.duplicate(true)
		await _settle(open + Vector2(-5, 6))
		state.siege.merge({"stage": 1, "hard": "gun"}, true)
		_run(2.0, 0.05)
		state.siege.merge({"stage": 2, "hard": "blade"}, true)
		_run(2.5, 0.05)
		await _shot("warden_twice", open + Vector2(0, -4.5), Vector2(760, 760))
		view.zoom = 1.5                       # and from as far as the camera goes: does it still read?
		await _settle(open + Vector2(-5, 6))
		await _shot("warden_twice_far", open + Vector2(0, -3), Vector2(1100, 760))
		view.zoom = 1.0
	state.boss = 0
	state.foes.clear()
	state.siege = {}

	# 3 a ping of each kind, by a team mate
	if _wanted("ping"):
		var at := open
		_mates(at + Vector2(-4, 1), [mate])
		state.foes[9100] = {"kind": "brute", "x": at.x + 1.0, "y": at.y - 2.0, "dir": PI * 0.5, "hp": 90, "max": 90, "posture": 0.0, "cid": 0, "act": "idle", "act_t": 0.0, "atk": {}, "stag": 0.0, "slow": 0.0, "phase": 1}
		var cell := Vector2i(((at + Vector2(7, -3)) / Defs.CELL).floor())
		state.builds[8003] = {"kind": "generator", "x": cell.x, "y": cell.y, "cid": 1, "hp": 300, "on": true, "make": "", "next": "", "n": 0, "t": 0.0, "level": 0, "short": ""}
		await _settle(at + Vector2(0, 6))
		view.play_event({"kind": "ping", "pid": mate, "at": at + Vector2(-6, -1), "what": "ground", "id": 0, "name": "Dana", "color": int(state.players[mate].color)})
		view.play_event({"kind": "ping", "pid": 1, "at": at + Vector2(1.0, -2.0), "what": "foe", "id": 9100, "label": "Brute", "name": "Test", "color": int(state.players[1].color)})
		view.play_event({"kind": "ping", "pid": third, "at": (Vector2(cell) + Vector2.ONE) * Defs.CELL, "what": "build", "id": 8003, "label": "Generator", "name": "Sam", "color": int(state.players[third].color)})
		_run(0.15, 0.03)
		await _shot("ping_new", at + Vector2(0.5, -2.0), Vector2(1400, 760))
		_run(2.0, 0.05)
		await _shot("ping_all", at + Vector2(0.5, -2.0), Vector2(1400, 760))
		_run(3.4, 0.05)
		await _shot("ping_late", at + Vector2(0.5, -2.0), Vector2(1400, 760))
		state.foes.clear()
		state.builds.erase(8003)
		state.fighters.erase(mate)

	# 4 placing a camp: the band round the lair, from a spot inside it and from one too near
	view.set_mode("build")
	for id: String in ["camp_in", "camp_out", "camp_far"]:
		if not _wanted(id):
			continue
		var far: float = {"camp_in": 34.0, "camp_out": 19.0, "camp_far": 66.0}[id]
		var spot := _open_at(lair, far, "camp", {"camp_in": "", "camp_out": "Too close", "camp_far": "Too far"}[id])
		var cell := Vector2i((spot / Defs.CELL).floor())
		view.zoom = 1.5
		view.set_help("camp")
		await _build_shot(id, "camp", cell, spot + (lair - spot).normalized() * 6.0)
	# 5 placing a mortar: the ring round the camp
	for id: String in ["mortar_in", "mortar_out"]:
		if not _wanted(id):
			continue
		var camp_at := _open_at(lair, 36.0, "camp", "")
		var camp := Vector2i((camp_at / Defs.CELL).floor())
		state.builds[8001] = {"kind": "camp", "x": camp.x, "y": camp.y, "cid": 1, "hp": 300, "on": true, "make": "", "next": "", "n": 0, "t": 0.0, "level": 0, "short": "", "store": {"shell": 34, "ration": 28}}
		var cell := Vector2i((_open_at((Vector2(camp) + Vector2.ONE) * Defs.CELL, 8.0 if id == "mortar_in" else 22.0, "mortar", "" if id == "mortar_in" else "Mortars stand") / Defs.CELL).floor())
		view.zoom = 1.0
		view.set_help("mortar")
		await _build_shot(id, "mortar", cell, (Vector2(camp) + Vector2.ONE) * Defs.CELL)
		state.builds.erase(8001)
	# 6 looking for land with a drill in hand: only the plot under the mouse says what it holds
	if _wanted("plots"):
		view.zoom = 1.5
		view.set_help("drill")
		_put(main._home())
		for i in 50:
			view.set_ghost("drill", Vector2i((main._home() / Defs.CELL).floor()) + Vector2i(6, 6), false, "")
			_run(0.1, 0.1)
			if i % 4 == 0:
				await get_tree().process_frame
		print("plots worth buying: ", view.help.plots.size())
		var n := 0
		for e: Dictionary in view.help.plots:
			var p := view.world_to_screen(e.at, 0.0)
			if get_viewport().get_visible_rect().grow(-80).has_point(p) and n < 2:
				get_viewport().warp_mouse(p)
				await get_tree().process_frame
				await get_tree().process_frame
				print("mouse at ", get_viewport().get_mouse_position(), " wanted ", p)
				_run(0.03, 0.03)
				await get_tree().process_frame
				_run(0.016, 0.016)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/plots_%d.png" % [out, n])
				n += 1
	get_tree().quit()


## One picture of the building camera with a ghost at a cell, said to be right or wrong by the real rules
func _build_shot(id: String, kind: String, cell: Vector2i, stand: Vector2) -> void:
	var why: String = Checks.can_build(state, main.world, 1, kind, cell.x, cell.y)
	print(id, ": ", kind, " at ", cell, " -> '", why, "'")
	_put(stand)
	for i in 60:
		view.set_ghost(kind, cell, why == "", why)
		_run(0.1, 0.1)
		if i % 4 == 0:
			await get_tree().process_frame
		if i > 44 and view.terrain.waiting() == 0:
			break
	view.set_ghost(kind, cell, why == "", why)
	_run(0.03, 0.03)
	await get_tree().process_frame
	view.set_ghost(kind, cell, why == "", why)
	_run(0.016, 0.016)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, id])
	print("shot ", id, "  script ms ", snappedf(view.frame_ms, 0.01))


## A cell about this far from a place where the rules answer with this (their answer begins with it; "" = it may be built)
func _open_at(from: Vector2, far: float, kind: String, answer: String) -> Vector2:
	for ring in 6:
		for i in 48:
			var at := from + Vector2.from_angle(PI * 0.5 + i * 0.13 * (1 if i % 2 else -1)) * (far + ring * 1.5)
			var c := Vector2i((at / Defs.CELL).floor())
			var why: String = Checks.can_build(state, main.world, 1, kind, c.x, c.y)
			if why == answer or (answer != "" and why.begins_with(answer)):
				return at
	return from + Vector2(0, far)


func _mates(at: Vector2, who: Array) -> void:
	var i := 0
	for pid: int in who:
		i += 1
		var n := net.duplicate(true)
		n.merge({"x": at.x + 2.2 * i, "y": at.y + 0.2 * (i % 2), "act": "idle", "dir": PI * 0.5}, true)
		state.fighters[pid] = n


## The nearest place with nothing on it for a dozen metres around
func _clear_spot(from: Vector2) -> Vector2:
	var c := Vector2i((from / Defs.CELL).floor())
	var world: World = main.world
	var taken := {}
	for b: Dictionary in state.builds.values():
		for y in range(-8, 10):
			for x in range(-8, 10):
				taken[Vector2i(b.x + x, b.y + y)] = true
	for ring in range(8, 60, 2):
		for i in ring * 2:
			var at := c + Vector2i(Vector2.from_angle(TAU * i / (ring * 2.0)) * ring)
			var good := not taken.has(at)
			for y in range(-7, 8):
				for x in range(-7, 8):
					if good and (world.blocked(at.x + x, at.y + y) or world.steep(at.x + x, at.y + y) or world.deposit(at.x + x, at.y + y) != ""):
						good = false
			if good:
				return (Vector2(at) + Vector2(0.5, 0.5)) * Defs.CELL
	return from + Vector2(30, 0)


func _wanted(id: String) -> bool:
	if only.is_empty() or id in only:
		return true
	for o in only:
		if id.begins_with(o + "_"):
			return true
	return false


func _warden(at: Vector2, act: String) -> void:
	state.foes[WARDEN] = {"kind": "warden", "x": at.x, "y": at.y, "dir": PI * 0.5, "hp": 3000.0, "max": 4000.0, "posture": 0.0, "cid": 0, "act": act, "act_t": 1.0, "atk": {}, "stag": 0.0, "slow": 0.0, "phase": 1}


func _put(at: Vector2) -> void:
	net.x = at.x
	net.y = at.y
	net.act = "idle"
	view.set_local_fighter(net)


## Seconds of the view without a picture drawn
func _run(seconds: float, step: float) -> void:
	for i in maxi(1, roundi(seconds / step)):
		view.set_local_fighter(net)
		view.show_state(state, step)


## Stand there until the camera has arrived and the land around it has been laid out
func _settle(at: Vector2) -> void:
	_put(at)
	_run(4.0, 0.1)
	for i in 40:
		_run(0.05, 0.05)
		await get_tree().process_frame
		if i > 2 and view.terrain.waiting() == 0:
			break


## One picture, cut out around a place on the map
func _shot(id: String, mid: Vector2, size: Vector2) -> void:
	_run(0.03, 0.03)
	await get_tree().process_frame
	_run(0.016, 0.016)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var k := Vector2(img.get_size()) / get_viewport().get_visible_rect().size      # the picture may be drawn at another size than the window counts in
	var at := Vector2i(view.world_to_screen(mid, 0.0) * k - size * k * 0.5)
	var r := Rect2i(at, Vector2i(size * k)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	img.get_region(r).save_png("%s/%s.png" % [out, id])
	print("shot ", id, "  script ms ", snappedf(view.frame_ms, 0.01))
