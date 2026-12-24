extends Node
## Pictures of everything the siege adds to the view, staged by writing straight into the state of a solo game, so they need none of the rules:
## the sleeping Warden in his lair, a camp and a mortar with a shell in the air, the four hardenings and a warning, anchors with roots,
## marked, pinned and cracked creatures, a team mate who is down being revived.
## godot --path . --resolution 1600x900 --fixed-fps 60 res://test/view_siege.tscn -- <folder> [which, like lair,hard_gun]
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
	only = args[1].split(",") if args.size() > 1 else PackedStringArray()
	main = load("res://main.tscn").instantiate()
	add_child(main)
	Settings._all.quality = "high"          # after main has read the settings: a computer without a graphics card starts on low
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
	print("lair at ", lair, "  from the rules: ", main.world.has_method("lair"))
	for id: String in ["build_camp", "build_mortar", "lair_stone_0", "lair_stone_1", "lair_stone_2", "anchor", "anchor_dead"]:
		Art.tex(id).get_image().save_png("%s/art_%s.png" % [out, id])
	var mate: int = main.session.sim.add_player(1, "Dana", "engineer")
	state.foes.clear()
	var open := _clear_spot(main.fighter.pos)      # everything but the lair is staged on open ground, where it can be seen
	print("open ground at ", open)

	# 1 the lair, and him asleep in it
	if _wanted("lair"):
		_warden(lair, "sleep")
		view.zoom = 1.5
		await _settle(lair + Vector2(0, 9))
		await _shot("lair", lair + Vector2(0, -3), Vector2(1500, 860))
		view.zoom = 1.0

	# 2 a camp, a mortar, a shell on its way
	if _wanted("camp"):
		state.foes.clear()
		var camp := Vector2i(((open + Vector2(-10, 0)) / Defs.CELL).floor())
		var mortar := camp + Vector2i(4, 1)
		state.builds[8001] = {"kind": "camp", "x": camp.x, "y": camp.y, "cid": 1, "hp": 300, "on": true, "make": "", "next": "", "n": 0, "t": 0.0, "level": 0, "short": "", "store": {"shell": 34, "ration": 28}}
		state.builds[8002] = {"kind": "mortar", "x": mortar.x, "y": mortar.y, "cid": 1, "hp": 300, "on": true, "make": "", "next": "", "n": 0, "t": 0.0, "level": 0, "short": ""}
		var from := (Vector2(mortar) + Vector2.ONE) * Defs.CELL
		await _settle(from + Vector2(1, 4))
		view.play_event({"kind": "shell", "from": from, "to": from + Vector2(12, -7), "t": 1.6})
		_run(0.9, 0.05)
		view.play_event({"kind": "shell", "from": from, "to": from + Vector2(9, -1), "t": 1.6})
		_run(0.12, 0.02)
		await _shot("camp", from + Vector2(1, -2), Vector2(1400, 820))
		state.builds.erase(8001)
		state.builds.erase(8002)

	# 3 what he has hardened against, four times, and a warning
	state.boss = WARDEN
	lair = open
	for family: String in ["blade", "gun", "blast", "spell"]:
		if not _wanted("hard_" + family):
			continue
		_warden(lair, "idle")
		state.siege = {"region": "hills", "phase": "fight", "t0": 0.0, "stage": 1, "hard": family, "warn": {}, "anchors": [], "camp": 0, "stats": {}}
		await _settle(lair + Vector2(-5, 6))
		if family == "gun":                   # and a bullet that does little
			view.play_event({"kind": "foe_hit", "fid": WARDEN, "n": 4, "how": "gun", "pid": 1, "cid": 1, "blocked": true, "at": lair})
			_run(0.06, 0.02)
		await _shot("hard_" + family, lair + Vector2(0, -4.5), Vector2(760, 760))
	if _wanted("warn"):
		_warden(lair, "idle")
		state.siege = {"region": "hills", "phase": "fight", "t0": 0.0, "stage": 0, "hard": "", "warn": {"family": "blast", "at": float(state.t) + 1.4}, "anchors": [], "camp": 0, "stats": {}}
		await _settle(lair + Vector2(-5, 6))
		await _shot("warn", lair + Vector2(0, -4.5), Vector2(760, 760))

	# 4 the last stage: anchors, and roots running to them
	if _wanted("anchors"):
		_warden(lair, "idle")
		state.siege = {"region": "hills", "phase": "fight", "t0": 0.0, "stage": 2, "hard": "spell", "warn": {}, "camp": 0, "stats": {},
			"anchors": [{"id": 1, "x": lair.x - 12.0, "y": lair.y + 5.0, "hp": 600, "max": 600}, {"id": 2, "x": lair.x + 11.0, "y": lair.y + 7.0, "hp": 210, "max": 600}, {"id": 3, "x": lair.x + 4.0, "y": lair.y - 11.0, "hp": 420, "max": 600}]}
		view.zoom = 1.5
		await _settle(lair + Vector2(-3, 9))
		await _shot("anchors", lair + Vector2(0, -1), Vector2(1500, 860))
		view.zoom = 0.8
		await _settle(lair + Vector2(-7, 6))
		await _shot("roots", lair + Vector2(-6, 2), Vector2(900, 560))
		view.zoom = 1.5
		state.siege.anchors.remove_at(1)      # and one breaks
		_run(0.25, 0.05)
		await _shot("anchor_broken", lair + Vector2(9, 4), Vector2(760, 620))
		view.zoom = 1.0

	# 5 marks that team mates leave on creatures
	state.boss = 0
	state.foes.clear()
	state.siege = {}
	if _wanted("marks"):
		var at := lair + Vector2(0, 2)
		var kinds := ["brute", "crawler", "spitter", "bulwark"]
		var signs := [{"mark": 4.5}, {"pin": 1.4}, {"crack": 3.0}, {"mark": 5.0, "pin": 1.0, "crack": 4.0}]
		for i in 4:
			var f := {"kind": kinds[i], "x": at.x - 6.0 + i * 4.0, "y": at.y - 2.0 - (i % 2), "dir": PI * 0.5, "hp": 60, "max": 90, "posture": 0.0, "cid": 0, "act": "idle", "act_t": 0.0, "atk": {}, "stag": 0.0, "slow": 0.0, "phase": 1}
			f.merge(signs[i])
			state.foes[9100 + i] = f
		await _settle(at + Vector2(0, 3))
		await _shot("marks", at + Vector2(0.5, -2.5), Vector2(1200, 620))
		state.foes.clear()

	# 6 a team mate down, and the three seconds half gone
	if _wanted("revive") and mate > 0:
		var at := lair + Vector2(1, 3)
		state.siege = {"region": "hills", "phase": "fight", "t0": 0.0, "stage": 0, "hard": "", "warn": {}, "anchors": [], "camp": 0, "stats": {}}
		var down := net.duplicate(true)
		down.merge({"x": at.x + 1.3, "y": at.y - 0.5, "hp": 0.0, "down": true, "act": "down", "act_t": 6.0, "dir": PI}, true)
		state.fighters[mate] = down
		await _settle(at + Vector2(-7, 2))    # nobody near: the call for help alone
		await _shot("down", at + Vector2(-2.5, -0.5), Vector2(1000, 620))
		_put(at)
		_run(1.7, 0.05)
		await _shot("revive", at + Vector2(0.6, -1.0), Vector2(760, 620))
		view.play_event({"kind": "revive", "pid": mate, "by": 1})
		down.merge({"down": false, "act": "idle", "hp": 40.0}, true)
		_run(0.12, 0.03)
		await _shot("up", at + Vector2(1.3, -1.5), Vector2(760, 620))
	get_tree().quit()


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
	return only.is_empty() or id in only or (id.begins_with("hard_") and "hard" in only)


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
	var at := Vector2i(view.world_to_screen(mid, 0.0) - size * 0.5)
	var r := Rect2i(at, Vector2i(size)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	img.get_region(r).save_png("%s/%s.png" % [out, id])
	print("shot ", id, "  moon shadow: ", view._moon.shadow_enabled, "  script ms ", snappedf(view.frame_ms, 0.01))
