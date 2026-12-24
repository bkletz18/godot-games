extends SceneTree
## Films the machines and places of the siege, fed straight into the view, so nothing else is needed:
##   camp    a truck brings goods and leaves, the mortar works, the camp is shot to pieces
##   truck   a loaded truck drives a round
##   anchors the roots, an anchor cracks and breaks
##   harden  he hardens, and changes to something else
##   cannon  the headquarters cannon fires
## xvfb-run -a -s "-screen 0 960x540x24" godot --path . --rendering-method forward_plus --rendering-driver vulkan --resolution 960x540 --fixed-fps 60 -s test/camp_film.gd -- <scene> <folder>
## Writes a picture every 1/30 s. START and STOP in the environment film a part of it.
const SIZE := Vector2i(640, 420)
var view: WorldView
var folder := ""
var shot := 0
var tick := 0
var stop := 99999
var start := 0
var state := {}
var spot := Vector2(27, 27)
var me := Vector2(33, 31)


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	folder = a[1]
	stop = int(OS.get_environment("STOP")) if OS.has_environment("STOP") else 99999
	start = int(OS.get_environment("START"))
	view = WorldView.new()
	root.add_child(view)
	await process_frame
	view.setup(World.new(7), 1)
	view.set_mode("play")
	view.zoom = 0.8
	var co := {"name": "Acme", "color": 0, "ceo": "mage", "machine": 1, "robots": false, "hone": {}, "cash": 0.0, "research": [], "weapon": "sabre", "armor": "suit", "hq_level": 0, "policy": {}, "stock": {}, "chapter": 4, "feud": {}, "items": [], "item": 0, "gun_item": 0}
	state = {"t": 0.0, "seed": 7, "anger": 20.0, "mode": "together", "companies": {1: co}, "claims": {}, "left": {}, "builds": {}, "foes": {}, "shots": [], "zones": [], "fighters": {}, "trucks": {}, "crates": [], "siege": {}, "boss": 0}
	await call("_" + a[0])
	print("pictures: ", shot)
	quit()


func _build(kind: String, at: Vector2, more := {}) -> Dictionary:
	var c := Vector2i((at / Defs.CELL).floor())
	var b := {"kind": kind, "x": c.x, "y": c.y, "cid": 1, "hp": 300, "on": true, "make": "", "next": "", "n": 0, "t": 0.0, "level": 0, "short": ""}
	b.merge(more, true)
	return b


func _camp() -> void:
	var camp := _build("camp", Vector2(22, 24), {"store": {"shell": 12}})
	var mortar := _build("mortar", Vector2(29, 26))
	var truck := {"cid": 1, "x": 12.0, "y": 29.5, "dir": 0.0, "load": {"shell": 40, "ration": 20}, "state": "go"}
	state.builds = {8001: camp, 8002: mortar}
	state.trucks = {1: truck}
	view.near_builds.clear()
	await _run(20, false)
	var from := (Vector2(mortar.x, mortar.y) + Vector2.ONE) * Defs.CELL
	for i in 60 * 14:
		if i == 30 or i == 270 or i == 510:
			view.play_event({"kind": "shell", "from": from, "to": from + Vector2(24, -9), "t": 1.8})
		if truck.x < 23.0 and i < 200:
			truck.x += minf(6.0, (23.2 - truck.x) * 3.0 + 0.4) / 60.0
		elif i == 200:
			truck.load = {}
			camp.store = {"shell": 52, "ration": 20}
		elif i > 270:
			truck.x += minf(6.0, (i - 270) * 0.1) / 60.0
			truck.state = "back"
		if i > 420 and i % 30 == 0:
			camp.hp = maxf(20.0, camp.hp - 26.0)
			view.play_event({"kind": "build_hit", "bid": 8001})
		await _tick(true)


func _truck() -> void:
	var truck := {"cid": 1, "x": 20.0, "y": 24.0, "dir": 0.0, "load": {"shell": 30}, "state": "go"}
	state.trucks = {1: truck}
	await _run(20, false)
	var way := [Vector2(31, 24), Vector2(31, 31), Vector2(21, 31), Vector2(21, 24.5)]
	for to: Vector2 in way:
		while Vector2(truck.x, truck.y).distance_to(to) > 0.06:
			var at := Vector2(truck.x, truck.y).move_toward(to, 5.5 / 60.0)
			truck.dir = Vector2(truck.x, truck.y).angle_to_point(to)
			truck.x = at.x
			truck.y = at.y
			await _tick(true)
	await _run(30, true)


func _lord(at: Vector2) -> Dictionary:
	return {"kind": "warden", "x": at.x, "y": at.y, "dir": 0.4, "hp": 4000.0, "max": 5000.0, "posture": 0.0, "cid": 0, "act": "idle", "act_t": 0.0, "atk": {}, "stag": 0.0, "slow": 0.0, "phase": 1, "elite": 0, "traits": []}


func _anchors() -> void:
	view.zoom = 1.1
	state.foes = {1: _lord(Vector2(24, 25))}
	state.boss = 1
	var a := {"id": 1, "x": 30.5, "y": 28.0, "hp": 600.0, "max": 600.0}
	state.siege = {"region": "hills", "phase": "fight", "t0": 0.0, "stage": 2, "hard": "", "warn": {}, "camp": 0, "stats": {}, "anchors": [a, {"id": 2, "x": 18.0, "y": 29.5, "hp": 600.0, "max": 600.0}]}
	await _run(20, false)
	for i in 60 * 7:
		if i > 130 and i % 24 == 0:
			a.hp -= 65.0
		if a.hp <= 0.0 and state.siege.anchors.size() > 1:
			state.siege.anchors = [state.siege.anchors[1]]
		state.foes[1].act_t += 1.0 / 60.0
		await _tick(true)


func _harden() -> void:
	view.zoom = 1.1
	state.foes = {1: _lord(Vector2(26, 27))}
	state.boss = 1
	state.siege = {"region": "hills", "phase": "fight", "t0": 0.0, "stage": 1, "hard": "", "warn": {}, "camp": 0, "stats": {}, "anchors": []}
	await _run(20, false)
	for f: String in ["gun", "blast"]:
		state.siege.warn = {"family": f, "at": float(state.t) + 2.0}
		await _run(120, true)
		state.siege.warn = {}
		state.siege.hard = f
		await _run(100, true)


func _cannon() -> void:
	view.zoom = 1.0
	spot = Vector2(27, 22)
	me = Vector2(33, 21)
	state.builds = {8001: _build("hq", Vector2(24, 24), {"hp": 900})}
	await _run(30, false)
	await _run(20, true)
	view.play_event({"kind": "cannon", "what": "fire", "id": 1, "from": Vector2(27, 27), "to": Vector2(80, 20), "t": 5.0, "r": 7.0, "pid": 1, "cid": 1})
	await _run(130, true)


func _run(n: int, film: bool) -> void:
	for i in n:
		for f: Dictionary in state.foes.values():
			f.act_t += 1.0 / 60.0
		await _tick(film)


func _tick(film: bool) -> void:
	tick += 1
	state.t += 1.0 / 60.0
	view.set_local_fighter({"x": me.x, "y": me.y, "dir": 3.6, "hp": 100.0, "max": 100.0, "sta": 100.0, "mana": 100.0, "flasks": 3, "act": "idle", "act_t": 0.2, "combo": 0, "down": false, "weapon": "sabre", "armor": "suit"})
	view.show_state(state, 1.0 / 60.0)
	RenderingServer.render_loop_enabled = film and tick % 2 == 0 and shot >= start      # only what is filmed gets drawn
	await process_frame
	if film and tick % 2 == 0:
		if shot >= start:
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			var p := Vector2i(view.world_to_screen(spot, 1.0) * (float(im.get_width()) / view.get_viewport().get_visible_rect().size.x))
			im.get_region(Rect2i((p - SIZE / 2).clamp(Vector2i.ZERO, im.get_size() - SIZE), SIZE)).save_png("%s/%04d.png" % [folder, shot])
		shot += 1
		if shot >= stop:
			quit()
