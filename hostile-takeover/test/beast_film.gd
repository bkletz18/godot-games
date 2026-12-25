extends SceneTree
## Films one creature through its whole life with the rules' own timing: walks, every blow, staggered, killed.
## xvfb-run -a -s "-screen 0 960x540x24" godot --path . --rendering-method forward_plus --rendering-driver vulkan --resolution 960x540 --fixed-fps 60 -s test/beast_film.gd -- <kind> <folder> [--stills]
## Writes a small picture every 1/30 s. --stills shows the older five or six stills instead, to compare.
const Beast := preload("res://view/beast.gd")
const SIZE := Vector2i(480, 360)
var view: WorldView
var folder := ""
var shot := 0
var tick := 0
var stop := 99999
var start := 0
var every := 1
var state := {}
var f := {}
var spot := Vector2(27, 27)


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var kind := a[0]
	folder = a[1]
	var only := int(OS.get_environment("STOP")) if OS.has_environment("STOP") else 99999      # stop after this many pictures
	stop = only
	start = int(OS.get_environment("START"))      # and draw nothing before this one
	every = maxi(1, int(OS.get_environment("EVERY")))      # and only one in so many
	if "--stills" in a:
		Beast._all[kind] = {}
	view = WorldView.new()
	root.add_child(view)
	await process_frame
	view.setup(World.new(7), 1)
	view.set_mode("play")
	view.zoom = 0.7
	var d: Dictionary = Attacks.FOES[kind]
	f = {"kind": kind, "x": 22.5, "y": 27.0, "dir": 0.0, "hp": float(d.hp), "max": float(d.hp), "posture": 0.0, "cid": 0, "act": "idle", "act_t": 0.0, "atk": {}, "stag": 0.0, "slow": 0.0, "phase": 1, "elite": 0, "traits": []}
	var co := {"name": "Acme", "color": 0, "ceo": "mage", "machine": 1, "robots": false, "hone": {}, "cash": 0.0, "research": [], "weapon": "sabre", "armor": "suit", "hq_level": 0, "policy": {}, "stock": {}, "chapter": 4, "feud": {}, "items": [], "item": 0, "gun_item": 0}
	state = {"t": 0.0, "seed": 7, "anger": 20.0, "companies": {1: co}, "claims": {}, "left": {}, "builds": {}, "foes": {1: f}, "shots": [], "zones": [], "fighters": {}, "boss": 0}
	for i in 20:
		await _tick(false)
	if kind == "warden":                         # woken first
		view.zoom = 1.25
		await _do("sleep", 1.2)
		await _do("roar", 1.7)
	await _do("idle", 0.7)
	await _walk(0.35, 1.9, d.speed)
	for first: String in d.moves:
		var move := first
		await _blow(move)
		while Attacks.MOVES[move].has("next"):
			move = String(Attacks.MOVES[move].next)
			await _blow(move)
	await _walk(-2.5, 1.0, d.speed)              # away, seen from behind
	await _blow(d.moves[0])
	await _walk(1.0, 1.0, d.speed)
	f.stag = 1.6
	await _do("stagger", 1.6)
	await _do("idle", 0.4)
	await _do("dead", 1.0)
	state.foes = {}
	for i in 40:
		await _tick(true)
	print("pictures: ", shot)
	quit()


func _walk(dir: float, long: float, pace: float) -> void:
	f.dir = dir
	f.act = "walk"
	f.act_t = 0.0
	for i in int(long * minf(1.0, 2.5 / pace) * 60):      # the quick ones stay in the picture
		var v := Vector2.from_angle(dir) * pace / 60.0
		f.x += v.x
		f.y += v.y
		f.act_t += 1.0 / 60.0
		await _tick(true)


func _blow(move: String) -> void:
	f.atk = Attacks.make(move, Vector2(f.x, f.y), f.dir, tick)
	if f.atk.get("travel", false):              # it covers the ground while it lands
		await _do("attack", f.atk.windup)
		var from := Vector2(f.x, f.y)
		for i in int(f.atk.active * 60):
			var to: Vector2 = from + Vector2.from_angle(f.dir) * f.atk.r * 0.5 * (i / 60.0) / f.atk.active
			f.x = to.x
			f.y = to.y
			f.act_t = f.atk.windup + i / 60.0
			await _tick(true)
		for i in int(f.atk.recover * 60):
			f.act_t = f.atk.windup + f.atk.active + i / 60.0
			await _tick(true)
		f.x = from.x
		f.y = from.y
	else:
		await _do("attack", f.atk.windup + f.atk.active + f.atk.recover)
	f.atk = {}
	await _do("idle", 0.25)


func _do(act: String, long: float) -> void:
	f.act = act
	for i in int(long * 60):
		f.act_t = i / 60.0
		f.stag = maxf(0.0, f.stag - 1.0 / 60.0)
		await _tick(true)


func _tick(film: bool) -> void:
	tick += 1
	state.t += 1.0 / 60.0
	view.set_local_fighter({"x": spot.x + 3.6, "y": spot.y + 0.8, "dir": 3.1, "hp": 100.0, "max": 100.0, "sta": 100.0, "mana": 100.0, "flasks": 3, "act": "idle", "act_t": 0.2, "combo": 0, "down": false, "weapon": "sabre", "armor": "suit"})
	view.show_state(state, 1.0 / 60.0)
	var skip := shot < start or shot % every != 0
	RenderingServer.render_loop_enabled = film and tick % 2 == 0 and not skip      # only what is filmed gets drawn
	await process_frame
	if film and tick % 2 == 0 and skip:
		shot += 1
	elif film and tick % 2 == 0:
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		var p := Vector2i(view.world_to_screen(spot, 1.0) * (float(im.get_width()) / view.get_viewport().get_visible_rect().size.x))
		im.get_region(Rect2i((p - Vector2i(SIZE.x * 6 / 10, SIZE.y * 6 / 10)).clamp(Vector2i.ZERO, im.get_size() - SIZE), SIZE)).save_png("%s/%04d.png" % [folder, shot])
		shot += 1
		if shot >= stop:
			quit()
