extends "res://test/own_film.gd"
## A film with sound of the attacks of a class: every item, the light attack a few times, then the heavy one, with the name on the picture.
## xvfb-run -a godot --path . --write-movie out.avi --fixed-fps 30 --resolution 960x540 -s test/own_movie.gd -- Lawyer sabre,spear,...
## Only what `show` waits for gets into the film: the setting up in between takes no picture. MATE=1 puts a second player there.

var audio: Audio
var title := Label.new()
var about := Label.new()
var key := Label.new()


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	audio = Audio.new()
	root.add_child(audio)
	view = WorldView.new()
	root.add_child(view)
	var layer := CanvasLayer.new()
	layer.layer = 50
	root.add_child(layer)
	for l: Array in [[title, 40, Vector2(48, 32), Color(0.95, 0.86, 0.68)], [about, 22, Vector2(50, 84), Color(0.8, 0.78, 0.74)], [key, 34, Vector2(48, 640), Color(1, 1, 1)]]:
		l[0].position = l[2]
		l[0].add_theme_font_size_override("font_size", l[1])
		l[0].add_theme_color_override("font_color", l[3])
		l[0].add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		l[0].add_theme_constant_override("outline_size", 10)
		layer.add_child(l[0])
	await process_frame
	view.setup(World.new(7), 1)
	view.set_mode("play")
	view.zoom = 0.58
	RenderingServer.render_loop_enabled = false
	while audio._wav.size() < Audio.NAMES.size() or audio._music == null:
		OS.delay_msec(40)
		await process_frame
	audio._music.volume_db = -80.0
	audio._music.stop()
	audio._music.stream = null
	RenderingServer.render_loop_enabled = true
	print("starts at %d" % Engine.get_process_frames())      # everything before this is cut off
	title.text = a[0]
	about.text = "Every weapon and magic item: light attack, then heavy"
	for id in a[1].split(","):
		await film(id, "")
	print("ends at %d" % Engine.get_process_frames())
	quit()


func film(id: String, _folder: String) -> void:
	var g := holds(id)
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
	var row: Dictionary = Gear.WEAPONS.get(id, Gear.GUNS.get(id, {}))
	title.text = row.title + ("   (magic item)" if row.get("magic", false) else "")
	about.text = row.about
	key.text = ""
	await show(g, "", aim, 0.5)
	key.text = "Light"
	for i in 2:
		full(g)
		await show(g, "light", aim, maxf(0.75, float(Own.timing(id, "light").get("end", 0.6)) + 0.12), id)
	await show(g, "", aim, 0.3)
	key.text = "Heavy"
	full(g)
	var d := Own.timing(id, "heavy")
	await show(g, "heavy", aim, float(d.get("w", 0.3)) + maxf(2.0, float(d.get("hold", 0.0)) + 0.9), id)
	g.sim.state.foes.clear()
	g.sim.state.zones.clear()
	g.sim.state.shots.clear()
	for i in 40:
		view.set_local_fighter(g.f.to_net())
		view.show_state(g.sim.state, 0.05)
	print(id)


func show(g: Dictionary, what: String, aim: Vector2, long: float, id := "") -> void:
	var press := "attack" if what == "light" else "heavy"
	var gunny := Gear.GUNS.has(id) and what == "light" and not Own.magic(id)
	var hold := float(Own.timing(id, what).get("hold", 0.05)) if what != "" else 0.0
	for i in int(long * 60.0):
		var t := i / 60.0
		var input := {"aim": aim, "mouse": aim}
		if what != "" and (t < minf(hold, 2.4) + (0.1 if hold > 0.06 else 0.0) or gunny and t < 0.4):
			input[press] = true
			if gunny:
				input["shoot"] = true
		if what != "" and i == 0:
			input[press + "_hit"] = true
			if gunny:
				input["shoot_hit"] = true
		var was: int = seen_n
		step(g, input)
		for e: Dictionary in g.sim.seen.slice(was):
			audio.on_event(e, 1, 1)
		if i % 2:
			await process_frame
