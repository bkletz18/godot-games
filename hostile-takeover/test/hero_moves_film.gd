extends SceneTree
## Films the hero's own moves of 5.11 one after another, with the acts, times and events the rules give, but without playing: quick to make again after a change.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-method forward_plus --rendering-driver vulkan --resolution 480x360 --fixed-fps 60 -s test/hero_moves_film.gd -- <folder> [moves, by commas]
## ZOOM=0.3 is close up, 1 is how you play. Writes <folder>/<move>_%03d.png, 60 a second.
const MOVES := "slash,flash,blast,gun,light,heavy,ricochet"
var view: WorldView
var net := {}
var state := {}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	view = WorldView.new()
	root.add_child(view)
	await process_frame
	view.setup(World.new(7), 1)
	view.set_mode("play")
	view.zoom = float(OS.get_environment("ZOOM")) if OS.has_environment("ZOOM") else 0.3
	view.overlay.visible = false
	var co := {"name": "Acme", "color": 0, "ceo": "mage", "machine": 1, "robots": false, "hone": {}, "cash": 0.0, "research": [], "weapon": "sabre", "armor": "suit", "hq_level": 0, "policy": {}, "stock": {}, "chapter": 4, "feud": {}, "items": [], "item": 0, "gun_item": 0}
	for move: String in (a[1] if a.size() > 1 else MOVES).split(","):
		var gun: bool = move in ["gun", "light", "heavy", "ricochet"]
		var home := Vector2(float(OS.get_environment("X")) if OS.has_environment("X") else 60.0, float(OS.get_environment("Y")) if OS.has_environment("Y") else 60.0)
		net = {"x": home.x, "y": home.y, "dir": 0.12, "act": "idle", "act_t": 0.0, "hp": 100.0, "max": 100.0, "down": false, "weapon": "sabre", "gun": "shotgun" if move == "heavy" else "pistol", "reload": 0.0,
			"hand": "gun" if gun else "blade", "klass": "gun" if gun else ("blast" if move == "blast" else "blade"), "special": "ricochet" if move == "ricochet" else ("slash" if move == "slash" else ""), "lvl": 0}
		state = {"t": 0.0, "seed": 7, "anger": 0.0, "companies": {1: co}, "claims": {}, "left": {}, "builds": {}, "foes": {}, "shots": [], "zones": [], "fighters": {}, "boss": 0}
		if move in ["flash", "blast", "gun"]:
			var f := home + Vector2.from_angle(0.12) * (2.6 if gun else 4.4)
			state.foes[1] = {"kind": "crawler", "x": f.x, "y": f.y, "dir": PI, "hp": 30.0, "max": 30.0, "posture": 0.0, "cid": 0, "act": "idle", "act_t": 0.0, "atk": {}, "stag": 0.0, "slow": 0.0, "phase": 1}
		for i in 60:
			_step(0.05)
		var plan := _plan(move)
		var n := 0
		var at := Vector2(net.x, net.y)
		for part: Array in plan:               # [act, seconds, [events at its start], how far he goes, turn at its start]
			net.act = part[0]
			net.dir += float(part[4])
			for e: Dictionary in part[2]:
				e = e.duplicate()
				e.at = Vector2(net.x, net.y)
				e.dir = net.dir
				if e.has("to"):
					e.to = at + Vector2.from_angle(net.dir) * float(part[3])
				view.play_event(e)
			var long := roundi(float(part[1]) * 60.0)
			at = Vector2(net.x, net.y)
			for i in long:
				net.act_t = (i + 1) / 60.0 + float(part[5] if part.size() > 5 else 0.0)
				var p := at + Vector2.from_angle(net.dir) * float(part[3]) * (i + 1) / long
				net.x = p.x
				net.y = p.y
				_step(1.0 / 60.0)
				await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/%s_%03d.png" % [a[0], move, n])
				n += 1
		print(move, " ", n, " pictures")
	quit()


func _step(dt: float) -> void:
	state.t += dt
	view.set_local_fighter(net)
	view.show_state(state, dt)


func _plan(move: String) -> Array:
	var shot := {"kind": "fx", "what": "shoot", "gun": net.gun}
	match move:
		"slash":
			return [["idle", 0.2, [], 0.0, 0.0], ["slash", Fighter.SP_ACTS.slash.w, [], 0.0, 0.0],
				["slash", Fighter.SP_ACTS.slash.end - Fighter.SP_ACTS.slash.w, [{"kind": "move", "what": "slash", "pid": 1, "cid": 1, "len": 8.0, "wide": 1.1, "lvl": 2}], 0.0, 0.0, Fighter.SP_ACTS.slash.w], ["idle", 0.5, [], 0.0, 0.0]]
		"flash", "blast":
			return [["idle", 0.2, [], 0.0, 0.0], ["flash", Fighter.FLASH_TIME, [{"kind": "fx", "what": "flash", "to": 0, "fid": 1, "gun": false}], 6.0, 0.0],
				["flash", Fighter.FLASH_END - Fighter.FLASH_TIME, [{"kind": "fx", "what": "flash_cut", "fid": 1, "hit": true}], 0.0, PI, Fighter.FLASH_TIME], ["idle", 0.6, [], 0.0, 0.0]]
		"gun":
			return [["idle", 0.2, [], 0.0, 0.0], ["flash", Fighter.FLASH_TIME, [{"kind": "fx", "what": "flash", "to": 0, "fid": 1, "gun": true}], -5.0, 0.0], ["shoot", 0.18, [shot], 0.0, 0.0], ["idle", 0.6, [], 0.0, 0.0]]
		"light":
			return [["idle", 0.2, [], 0.0, 0.0], ["shoot", 0.18, [shot], 0.0, 0.0], ["idle", 0.12, [], 0.0, 0.0], ["shoot", 0.18, [shot], 0.0, 0.0], ["idle", 0.5, [], 0.0, 0.0]]
	if move == "ricochet":
		shot.heavy = 2
	return [["idle", 0.2, [], 0.0, 0.0], ["shoot", 0.18, [shot], 0.0, 0.0], ["idle", 0.75, [], 0.0, 0.0]]
