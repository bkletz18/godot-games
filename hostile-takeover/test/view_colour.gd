extends Node
## Pictures for the colour direction of 5.3, staged by writing straight into the state of a solo game, so they can be taken before and after a change:
## the lowlands at headquarters (hq), lit buildings (lamps), the Iron Hills (hills), crystal (crystal), the lair asleep (lair),
## the siege calm (siege_calm) and with the Warden awake and striking (siege_awake, with warning shapes), the half second after a siege starts (siege_fade), four players side by side (players).
## godot --path . --resolution 1600x900 --fixed-fps 60 res://test/view_colour.tscn -- <folder> [which, like hq,lair or all] [quality]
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
	var home: Vector2 = main._home()
	var lair: Vector2 = view.siege.lair
	state.foes.clear()
	print("home ", home, "  lair ", lair)

	if _wanted("hq"):
		await _settle(home + Vector2(3, 7))
		await _shot("hq")
	if _wanted("lamps"):                      # one of each building that carries a lamp, in a row by the headquarters
		var open := _clear_spot(home)
		var c := Vector2i((open / Defs.CELL).floor()) + Vector2i(-7, -5)
		var id := 8100
		var x := 0
		for kind: String in ["reactor", "generator", "shield", "tower", "refinery", "factory", "exchange", "warehouse"]:
			var s: Vector2i = Defs.BUILDS[kind].size
			state.builds[id] = {"kind": kind, "x": c.x + x, "y": c.y + (0 if id % 2 == 0 else 5), "cid": 1, "hp": 300, "on": true, "make": "", "next": "", "n": 0, "t": 0.0, "level": 1 if kind in ["tower", "generator"] else 0, "short": ""}
			x += s.x + 1 if id % 2 == 1 else 0
			id += 1
		view.zoom = 1.3
		await _settle(open + Vector2(1, 6))
		await _shot("lamps")
		view.zoom = 1.0
		for b in range(8100, id):
			state.builds.erase(b)
	if _wanted("players"):
		var open := _clear_spot(home)
		var who: Array = []
		for n: String in ["Dana", "Sam", "Kit"]:
			who.append(main.session.sim.add_player(1, n, "engineer"))
		var i := 0
		for pid: int in who:
			i += 1
			var n := net.duplicate(true)
			n.merge({"x": open.x + 2.2 * i, "y": open.y + 0.2 * (i % 2), "act": "idle", "dir": PI * 0.5}, true)
			state.fighters[pid] = n
		view.zoom = 0.7
		await _settle(open)
		await _shot("players", open + Vector2(3.3, -1.0), Vector2(1100, 560))
		view.zoom = 1.0
		for pid: int in who:
			state.fighters.erase(pid)
	if _wanted("hills"):
		var open := _clear_spot(Vector2(250, 60))
		print("hills at ", open)
		await _settle(open)
		await _shot("hills")
	if _wanted("crystal"):
		var at := _deposit("crystal", lair)
		print("crystal at ", at)
		await _settle(at + Vector2(0, 5))
		await _shot("crystal")
	if _wanted("lair"):
		_warden(lair, "sleep")
		view.zoom = 1.5
		await _settle(lair + Vector2(0, 9))
		await _shot("lair")
		view.zoom = 1.0
	if _wanted("things"):                     # every single thing of the far lands in one picture (view/relic.gd)
		var at := lair + Vector2(0, 2)
		var kept: Dictionary = {"nests": state.nests, "caches": state.caches, "graves": state.graves}
		state.siege = {"region": "hills", "phase": "fight", "t0": 0.0, "stage": 1, "hard": "", "warn": {}, "camp": 0, "stats": {}, "anchors": []}
		for i in 4:
			state.siege.anchors.append({"id": i, "x": at.x - 10.5 + 5.0 * i, "y": at.y - 6.0, "hp": [90.0, 50.0, 20.0, 0.0][i], "max": 90.0})
		state.nests = {1: {"x": at.x - 7.0, "y": at.y + 1.5, "hp": 50.0, "max": 50.0, "tier": 2}, 2: {"x": at.x + 7.0, "y": at.y + 1.5, "hp": 0.0, "max": 50.0, "tier": 2}}
		state.caches = {1: {"x": at.x - 3.0, "y": at.y + 6.0, "open": false}, 2: {"x": at.x + 3.0, "y": at.y + 6.0, "open": true}}
		state.graves = {1: {"x": at.x + 6.0, "y": at.y + 7.0, "cash": 10}}
		await _settle(at + Vector2(0, 2))
		await _shot("things")
		state.merge(kept, true)
		state.siege = {}
	if _wanted("portal"):
		await _settle(view._gate_at + Vector2(0, 6))
		await _shot("portal")
	# the siege: a camp with its lamp in sight, a few creatures, the Warden
	var siege := {"region": "hills", "phase": "fight", "t0": 0.0, "stage": 0, "hard": "", "warn": {}, "anchors": [], "camp": 0, "stats": {}}
	var camp := Vector2i(((lair + Vector2(-13, 9)) / Defs.CELL).floor())
	if _wanted("siege_fade"):                 # just before it starts, and half a second and two seconds in
		state.foes.clear()
		_warden(lair, "sleep")
		state.builds[8001] = {"kind": "camp", "x": camp.x, "y": camp.y, "cid": 1, "hp": 300, "on": true, "make": "", "next": "", "n": 0, "t": 0.0, "level": 0, "short": "", "store": {"shell": 34, "ration": 28}}
		await _settle(lair + Vector2(-3, 8))
		await _shot("siege_fade_0")
		state.boss = WARDEN
		state.siege = siege.duplicate(true)
		_warden(lair, "idle")
		_run(0.5, 0.05)
		await _shot("siege_fade_1")
		_run(1.5, 0.05)
		await _shot("siege_fade_2")
		state.siege = {}
		state.boss = 0
		_warden(lair, "sleep")
		_run(2.5, 0.05)
		await _shot("siege_fade_3")
	for id: String in ["siege_calm", "siege_awake"]:
		if not _wanted(id):
			continue
		state.foes.clear()
		state.boss = WARDEN
		state.siege = siege.duplicate(true)
		state.builds[8001] = {"kind": "camp", "x": camp.x, "y": camp.y, "cid": 1, "hp": 300, "on": true, "make": "", "next": "", "n": 0, "t": 0.0, "level": 0, "short": "", "store": {"shell": 34, "ration": 28}}
		_warden(lair, "idle")
		state.foes[9100] = {"kind": "crawler", "x": lair.x + 7.0, "y": lair.y + 5.0, "dir": PI * 0.8, "hp": 40, "max": 40, "posture": 0.0, "cid": 0, "act": "idle", "act_t": 0.0, "atk": {}, "stag": 0.0, "slow": 0.0, "phase": 1}
		state.foes[9101] = {"kind": "brute", "x": lair.x - 8.0, "y": lair.y + 3.0, "dir": 0.3, "hp": 90, "max": 90, "posture": 0.0, "cid": 0, "act": "idle", "act_t": 0.0, "atk": {}, "stag": 0.0, "slow": 0.0, "phase": 1}
		if id == "siege_awake":
			var me := lair + Vector2(-3, 8)
			state.foes[WARDEN].merge({"act": "attack", "act_t": 0.5, "dir": (me - lair).angle(), "atk": Attacks.make("quake", lair, (me - lair).angle(), 1)}, true)
			state.foes[9101].merge({"act": "attack", "act_t": 0.25, "atk": Attacks.make("swipe", Vector2(lair.x - 8.0, lair.y + 3.0), 0.3, 1)}, true)
		await _settle(lair + Vector2(-3, 8))
		await _shot(id)
	get_tree().quit()


## The middle of the nearest cell of this ore, counted from a place
func _deposit(good: String, from: Vector2) -> Vector2:
	var world: World = main.world
	var c := Vector2i((from / Defs.CELL).floor())
	for ring in range(1, 120):
		for y in range(-ring, ring + 1):
			for x in range(-ring, ring + 1):
				if maxi(absi(x), absi(y)) == ring and world.deposit(c.x + x, c.y + y) == good and world.deposit(c.x + x + 1, c.y + y) == good:
					return (Vector2(c + Vector2i(x, y)) + Vector2(1.0, 0.5)) * Defs.CELL
	return from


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
	return only.is_empty() or id in only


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


## One picture: the whole screen, or cut out around a place on the map
func _shot(id: String, mid: Vector2 = Vector2.INF, size: Vector2 = Vector2.ZERO) -> void:
	_run(0.03, 0.03)
	await get_tree().process_frame
	_run(0.016, 0.016)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if mid != Vector2.INF:
		var k := Vector2(img.get_size()) / get_viewport().get_visible_rect().size      # the picture may be drawn at another size than the window counts in
		var at := Vector2i(view.world_to_screen(mid, 0.0) * k - size * k * 0.5)
		img = img.get_region(Rect2i(at, Vector2i(size * k)).intersection(Rect2i(Vector2i.ZERO, img.get_size())))
	img.save_png("%s/%s.png" % [out, id])
	print("shot ", id, "  script ms ", snappedf(view.frame_ms, 0.01))
