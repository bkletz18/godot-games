extends "res://test/own.gd"
## 6.3: films the attacks of single items as the game shows them, with the real rules behind them: one sheet of pictures for each item. Upper rows: the light attack, lower rows: the heavy one.
## xvfb-run -a godot --path . --audio-driver Dummy --resolution 640x480 --fixed-fps 60 -s test/own_film.gd -- <folder> sabre,spear,...
## ZOOM=.6 comes nearer. MATE=1 puts a second player there. RANK=3 with its signature ability (data/signature.gd).

const BOX := Vector2i(390, 260)
const COLS := 5
const SPOT := Vector2(27, 27)
const Own := preload("res://combat/own.gd")
var view: WorldView


func _main() -> void:
	_go()


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	view = WorldView.new()
	root.add_child(view)
	await process_frame
	view.setup(World.new(7), 1)
	view.set_mode("play")
	view.zoom = float(OS.get_environment("ZOOM")) if OS.has_environment("ZOOM") else 0.7
	for id in a[1].split(","):
		await film(id, a[0])
	quit()


## Which moments of an attack are worth a picture: seconds after the key goes down
func moments(id: String, what: String) -> Array:
	var d := Own.timing(id, what)
	var w: float = d.get("w", 0.12)
	var after: Array = [-0.06, 0.04, 0.12, 0.24, 0.42, 0.65, 0.95, 1.4, 2.1, 3.0] if what == "heavy" else [0.02, 0.08, 0.16, 0.28, 0.45]
	return after.map(func(t: float) -> float: return maxf(0.02, w + t))


func film(id: String, folder: String) -> void:
	var sheet := Image.create_empty(BOX.x * COLS, BOX.y * 3, false, Image.FORMAT_RGB8)
	var g := holds(id, {"mastery": {id: [int(OS.get_environment("RANK")), 0]}} if OS.has_environment("RANK") else {})
	g.f.pos = SPOT
	g.sim.state.t = 0.0
	g.sim.state.fighters[1] = g.f.to_net()
	var c: Dictionary = g.sim.state.companies[1]
	c.merge({"name": "Acme", "color": 0, "cash": 0.0, "research": [], "hq_level": 0, "policy": {}, "contracts": [], "cid": 1}, false)
	var xs := [still(g, "crawler", SPOT + Vector2(2.9, 0.1)), still(g, "crawler", SPOT + Vector2(4.4, 1.5)), still(g, "brute", SPOT + Vector2(6.6, -1.2))]
	if id == "scales":
		g.sim.foes.mv.own.owe[1] = {xs[0]: 45.0}
	if id == "case":
		g.sim.state.foes[xs[1]].hp = 100.0
		g.sim.state.foes[xs[1]].max = 125.0
	if OS.has_environment("MATE"):
		mate(g, SPOT + Vector2(1.0, 2.2))
	var aim := SPOT + Vector2(4.6 if id not in ["sabre", "cannon"] else 5.5, 0.0)
	seen_n = g.sim.seen.size()
	for i in 40:
		step(g, {"aim": aim, "mouse": aim})
	# the light attack three times (what it leaves is there when the heavy comes), the last one filmed
	for i in 3:
		full(g)
		await shoot(g, id, "light", aim, sheet, 0 if i == 2 else -1)
	for i in 14:
		step(g, {"aim": aim, "mouse": aim})
	full(g)
	await shoot(g, id, "heavy", aim, sheet, 1)
	sheet.save_png("%s/%s.png" % [folder, id])
	print(id)
	# clear the stage
	g.sim.state.foes.clear()
	g.sim.state.zones.clear()
	g.sim.state.shots.clear()
	for i in 40:
		view.set_local_fighter(g.f.to_net())
		view.show_state(g.sim.state, 0.05)


var seen_n := 0


func shoot(g: Dictionary, id: String, what: String, aim: Vector2, sheet: Image, row: int) -> void:
	var at := moments(id, what)
	var d := Own.timing(id, what)
	var hold := float(d.get("hold", 0.05))
	var n := 0
	var long: float = float(at[-1]) + 0.05 if row >= 0 else 0.8
	var key := "attack" if what == "light" else "heavy"
	var gunny := Gear.GUNS.has(id) and what == "light" and not Own.magic(id)
	for i in int(long * 60.0):
		var t := i / 60.0
		var input := {"aim": aim, "mouse": aim}
		if t < minf(hold, 2.4) + (0.1 if d.has("hold") else 0.0) or gunny and t < 0.4:
			input[key] = true
			if gunny:
				input["shoot"] = true
		if i == 0:
			input[key + "_hit"] = true
			if gunny:
				input["shoot_hit"] = true
		var due: bool = row >= 0 and n < at.size() and t >= float(at[n])
		RenderingServer.render_loop_enabled = due      # only what is kept gets drawn
		step(g, input)
		if due:
			await process_frame
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			var mid := view.world_to_screen(SPOT + Vector2(3.2, 0.0), 1.2) / root.get_visible_rect().size * Vector2(im.get_size())
			sheet.blit_rect(im, Rect2i(Vector2i(mid) - BOX / 2, BOX), Vector2i((n % COLS) * BOX.x, (row + n / COLS) * BOX.y))
			n += 1


## One frame of the rules and of the picture
func step(g: Dictionary, input: Dictionary) -> void:
	var f: Fighter = g.f
	input.merge({"ammo": 200, "state": g.sim.state})
	var mine := []
	for e: Dictionary in f.step(DT, input, g.sim.state.foes, func(_p: Vector2) -> bool: return false, g.sim.state.zones, g.sim.state.shots):
		if e.kind == "fx":
			mine.append(e)
		else:
			g.sim.foes.from_fighter(1, e)
	g.sim.state.fighters[1] = f.to_net()
	for fid: int in g.sim.state.foes:          # nobody hits back: this is about him
		g.sim.foes._mind(fid, g.sim.state.foes[fid]).gap = 999.0
	g.t += DT
	if roundi(g.t * 60) % 2 == 0:
		hstep(g, 1.0 / 30.0)
	g.sim.state.t += DT
	view.set_local_fighter(g.f.to_net())
	view.show_state(g.sim.state, DT)
	for e: Dictionary in mine + g.sim.seen.slice(seen_n):
		view.play_event(e)
	seen_n = g.sim.seen.size()
