extends SceneTree
## Pictures of the view with an invented state. Run: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 -s test/view_shot.gd -- <scene> <out.png> [frames]
## Scenes: business fight boss build down perf | rift choose chest trucks raid repo board boardin elites loot | held swings guns cue cuered cuenow ult finish fence drill field spells foes grave

var view: WorldView
var state := {}
var world: World
var scene := "business"
var out := "/tmp/shot.png"
var frames := 24
var n := 0
var net := {}
var cost := []
var wall := []
var wall_t := 0
var cpu := 0.0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: scene = a[0]
	if a.size() > 1: out = a[1]
	if a.size() > 2: frames = int(a[2])
	var t := Time.get_ticks_msec()
	world = World.new(7)
	view = WorldView.new()
	root.add_child(view)
	await process_frame
	view.setup(world, 1)
	print("setup ms ", Time.get_ticks_msec() - t)
	_make()
	process_frame.connect(_step)


func _build(kind: String, x: int, y: int, cid: int = 1, extra: Dictionary = {}) -> void:
	var b := {"kind": kind, "x": x, "y": y, "cid": cid, "hp": Defs.BUILDS[kind].hp, "on": true, "make": "", "next": "", "n": 0, "t": 0.5, "level": 0, "short": ""}
	b.merge(extra, true)
	state.builds[state.builds.size() + 1] = b


func _foe(kind: String, at: Vector2, act: String, act_t: float, move: String = "", extra: Dictionary = {}) -> void:
	var hp: float = Attacks.FOES.get(kind, Attacks.FOES.brute).hp
	var dir: float = extra.get("dir", (Vector2(net.x, net.y) - at).angle())
	var f := {"kind": kind, "x": at.x, "y": at.y, "dir": dir, "hp": hp, "max": hp, "posture": 0.0, "cid": 0, "act": act, "act_t": act_t, "atk": {}, "stag": 0.0, "slow": 0.0, "phase": 1}
	if move != "":
		var aim := at
		if Attacks.MOVES[move].get("ahead", 0.0) > 0:
			aim = at + Vector2.from_angle(dir) * minf(Attacks.MOVES[move].ahead, at.distance_to(Vector2(net.x, net.y)))
		f.atk = Attacks.make(move, aim, dir, state.foes.size() + 1)
	f.merge(extra, true)
	state.foes[state.foes.size() + 1] = f


func _make() -> void:
	var cos := {}
	for i in 8:
		cos[i + 1] = {"name": ["Acme", "Vantage", "Nocturne", "Goldline", "Rosewater", "Bluechip", "Verdant", "Blank"][i], "color": i, "ceo": "mage", "machine": 1, "robots": false, "hone": {"spear": 5, "edge": 4}, "cash": 9000.0, "pow_made": 20, "pow_used": 8, "research": [], "weapon": "sabre", "armor": "suit", "hq_level": 0, "policy": {}, "insured": false, "stock": {}, "chapter": 4, "feud": {}, "items": [], "item": 0, "gun_item": 0}
	state = {"t": 0.0, "seed": 7, "anger": 35.0, "companies": cos, "claims": {"1,1": 1, "2,1": 1, "1,2": 1, "0,1": 1, "3,1": 2, "2,2": 2}, "left": {}, "builds": {}, "foes": {}, "shots": [], "zones": [], "fighters": {}, "boss": 0}
	net = {"x": 27.0, "y": 27.5, "dir": 0.3, "hp": 100.0, "max": 100.0, "sta": 100.0, "mana": 100.0, "flasks": 3, "act": "idle", "act_t": 0.0, "combo": 0, "down": false, "weapon": "sabre", "armor": "suit"}
	_build("hq", 10, 10)
	if scene in ["business", "build", "down", "perf"]:
		_build("farm", 14, 8)
		for i in 6:
			_build("field", 14 + (i % 3) * 2, 13 + (i / 3) * 2, 1, {"make": ["emberroot", "emberroot", "wheat", "emberroot", "tomato", "wheat"][i], "t": [1.0, 1.0, 1.0, 0.8, 0.9, 0.5][i], "n": 40 if i == 0 else 0})
		_build("generator", 7, 9, 1, {"level": 1})
		_build("factory", 17, 8, 1, {"hp": 150})
		_build("refinery", 7, 13)
		_build("kitchen", 10, 7, 1, {"short": "No wheat"})
		_build("tower", 13, 12)
		_build("drill", 5, 11)
		_build("warehouse", 20, 12)
		_build("barracks", 7, 6)
		state.fighters[2] = net.duplicate()
		state.fighters[2].merge({"x": 31.5, "y": 25.5, "act": "walk", "dir": 2.6}, true)
		_foe("guard", Vector2(23, 25.6), "walk", 0.2, "", {"cid": 1, "dir": 0.0})
	if scene == "fight":
		net.act = "guard"
		net.dir = -0.4
		_foe("brute", Vector2(30.2, 26.0), "attack", 0.62, "swipe", {"hp": 120, "posture": 60.0})
		_foe("crawler", Vector2(24.6, 26.0), "attack", 0.25, "bite")
		_foe("crawler", Vector2(25.0, 30.6), "stagger", 0.3, "", {"hp": 20, "posture": 100.0})
		_foe("spitter", Vector2(32.5, 31.0), "attack", 0.4, "spit")
		_foe("brute", Vector2(21.0, 29.0), "attack", 0.6, "stomp")
		state.shots = [{"id": 1, "kind": "bolt", "x": 28.5, "y": 29.0, "dir": 0.5, "cid": 1}]
		state.fighters[2] = net.duplicate()
		state.fighters[2].merge({"x": 28.0, "y": 31.5, "act": "swing3", "act_t": 0.26, "dir": 3.0, "hp": 60.0}, true)
	if scene == "boss" or scene == "land":
		var p := Vector2(88, 72)
		net.x = 90.5
		net.y = 78.5
		net.act = "roll" if scene == "land" else "swing1"
		net.act_t = 0.12
		net.dir = -1.9
		state.boss = 1
		state.anger = 80.0
		_foe("warden", p + Vector2(-1, 2), "attack", 0.95 if scene == "boss" else 1.05, "overhead" if scene == "boss" else "quake", {"hp": 1200, "posture": 45.0, "phase": 2})
		state.zones = [{"kind": "heal", "x": 96.0, "y": 80.0, "r": 3.2, "left": 4.0}, {"kind": "fire", "x": 80.0, "y": 79.0, "r": 1.5, "left": 2.0}]
	if scene in ["held", "swings", "guns"]:
		_people()
	if scene in ["cue", "cuered", "cuenow"]:
		_foe("brute", Vector2(30.0, 26.2), "attack", 0.5, "swipe", {"hp": 120, "posture": 60.0})
		_foe("crawler", Vector2(24.6, 26.0), "attack", 0.1, "bite")
		_foe("brute", Vector2(24.5, 30.5), "attack", 0.4, "stomp")
	if scene in ["ult", "finish"]:
		net.act = "ult"
		net.act_t = 1.0
		net.x = 28.5
		_foe("brute", Vector2(30.5, 26.8), "held", 0.8, "", {"hp": 90, "posture": 60.0})
		_foe("crawler", Vector2(24.6, 24.0), "idle", 0.1)
	if scene == "foes":
		var i := 0
		for kind: String in ["bulwark", "stalker", "needler", "crawler", "spitter"]:
			_foe(kind, Vector2(19.0 + i * 4.0, 24.8), "idle", 0.2)
			_foe(kind, Vector2(19.0 + i * 4.0, 31.0), "attack", 0.45, ["swipe", "bite", "spit", "bite", "spit"][i], {"bleed": 2.0})
			i += 1
		_foe("foreman", Vector2(28.0, 21.0), "attack", 0.8, "overhead")
	if scene == "fence":
		for x in range(9, 20):
			if x != 14: _build("fence", x, 15, 1 if x < 16 else 2)
		for y in range(16, 19): _build("fence", 9, y)
		_build("fence", 13, 16)
		state.companies[2].pow_used = 50
		_foe("crawler", Vector2(22.0, 32.6), "idle", 0.2, "", {"slow": 0.8})
		_build("shield", 15, 10)
		_build("armory", 18, 10)
		_build("reactor", 6, 9)
		_build("exchange", 21, 9)
	if scene in ["drill", "field", "tower"]:
		for q: Vector2i in [Vector2i(5, 11), Vector2i(4, 13)]: _build("drill", q.x, q.y)
		_build("farm", 14, 11)
		for i in 5: _build("field", 14 + i * 2, 13)
		_build("tower", 12, 14)
	if scene == "grave":
		state.graves = {1: {"x": 30.0, "y": 27.5, "cash": 640.0, "t": 0.0}, 2: {"x": 23.0, "y": 28.5, "cash": 200.0, "t": 0.0}}
		net.shield = 30.0
		net.ult = 100.0
	if scene == "spells":
		state.zones = [{"kind": "void", "x": 23.0, "y": 29.5, "r": 3.5, "left": 2.0}, {"kind": "meteor", "x": 32.0, "y": 29.0, "r": 3.5, "left": 0.35, "life": 1.0}]
		var i := 0
		for k: String in ["bullet", "pellet", "rail", "shell", "needle", "lance", "bolt", "spit"]:
			state.shots.append({"id": 10 + i, "kind": k, "x": 24.0 + (i % 4) * 3.0, "y": 24.3 if i < 4 else 32.5, "dir": 0.4, "cid": 0 if k in ["needle", "spit"] else 1})
			i += 1
	if scene in ["rift", "choose", "chest"]:
		var depth := int(OS.get_environment("DEPTH")) if OS.has_environment("DEPTH") else 1
		var at: Dictionary = WorldView.rift_places()
		state.rift = {"seed": 11, "depth": depth, "phase": "fight" if scene == "rift" else "choose", "left": 5, "party": [1], "bag": {}, "items": {}, "t0": 0.0, "chests": [] if scene == "rift" else [{"x": at.mid.x, "y": at.mid.y, "open": scene == "chest"}]}
		net.x = at.mid.x - 1.0 if scene != "choose" else at.mid.x + 1.5
		net.y = at.mid.y + 3.4
		net.dir = -0.5
		if OS.has_environment("AT"): net.merge({"x": float(OS.get_environment("AT").get_slice(",", 0)), "y": float(OS.get_environment("AT").get_slice(",", 1))}, true)
		if scene == "rift":
			_foe("brute", at.mid + Vector2(3.2, 0.4), "attack", 0.4, "swipe")
			_foe("crawler", at.mid + Vector2(-5, 1), "walk", 0.2)
			_foe("needler", at.mid + Vector2(6, -6), "attack", 0.8, "needle")
			_foe("stalker", at.mid + Vector2(-6, 6), "idle", 0.3)
	if scene == "trucks":
		_build("drill", 5, 13, 1, {"load": {"iron_ore": 40}})
		_build("farm", 17, 12, 1, {"load": {"wheat": 18, "tomato": 9}})
		state.trucks = {1: {"cid": 1, "x": 24.0, "y": 30.5, "dir": 0.0, "load": {"iron_ore": 30}, "state": "back"}, 2: {"cid": 1, "x": 33.5, "y": 24.0, "dir": 1.5, "load": {"wheat": 12}, "state": "go"}, 3: {"cid": 2, "x": 21.0, "y": 32.0, "dir": 3.14, "load": {}, "state": "go"}, 4: {"cid": 3, "x": 17.5, "y": 31.0, "dir": -1.6, "load": {"coal": 9}, "state": "back"}}
		state.crates = [{"x": 28.5, "y": 33.0, "cid": 1, "load": {"steel": 12}}, {"x": 21.5, "y": 35.0, "cid": 2, "load": {"steel": 12}}]
	if scene == "raid":
		state.companies[1].feud = {2: 999.0}
		_build("farm", 15, 10, 2)
		_build("warehouse", 18, 11, 2, {"hp": 200})
		_build("kitchen", 7, 12)
		_foe("thug", Vector2(20.0, 29.5), "attack", 0.2, "baton", {"cid": 1, "from": 2, "dir": 3.6})
		_foe("thug", Vector2(23.5, 31.0), "walk", 0.2, "", {"cid": 1, "from": 2, "dir": 3.3})
		_foe("enforcer", Vector2(30.5, 28.5), "attack", 0.35, "swipe", {"cid": 1, "from": 2})
		_foe("thug", Vector2(31.5, 32.0), "dead", 0.35, "", {"cid": 1, "from": 3})
		_foe("guard", Vector2(25.5, 24.6), "idle", 0.2, "", {"cid": 1, "dir": 0.0})
	if scene in ["repo", "board", "boardin"]:
		net.x = 90.5
		net.y = 78.0
		net.dir = -1.9
		state.boss = 1
		state.boss_kind = "repo" if scene == "repo" else "board"
		if scene == "repo": _foe("repo", Vector2(85.5, 73.0), "attack", 0.95, "charge", {"hp": 1200, "phase": 1})
		elif scene == "board": _foe("board", Vector2(87.0, 72.5), "attack", 0.9, "sweep", {"hp": 1200, "phase": 2})
		else: _foe("board", Vector2(87.0, 72.5), "roar", 0.0, "", {"phase": 1})
	if scene == "elites":
		var i := 0
		for id: String in ["inflammatory", "fasttracked", "coldcalling", "combustible", "echoing", "insured", "leveraged", "weighty", "clawback", "sponsored"]:
			_foe(["brute", "stalker", "crawler", "brute", "bulwark"][i % 5], Vector2(18.0 + (i % 5) * 4.6, 24.4 + (i / 5) * 7.0), "walk" if i in [1, 4] else "idle", 0.2, "", {"elite": 1, "traits": [id], "hp": 60})
			i += 1
	if scene in ["elites", "loot"]:
		state.companies[1].items = [{"id": 1, "base": "sabre", "traits": ["inflammatory", "echoing"], "tier": 3}]
		state.companies[1].item = 1
	if scene == "down":
		net.down = true
		net.act = "down"
		net.hp = 0.0
	if scene == "perf":
		state.builds.clear()
		var kinds := ["farm", "field", "field", "field", "generator", "drill", "warehouse", "kitchen"]
		for i in 300:
			_build(kinds[i % 8], (i % 20) * 3 + 2, (i / 20) * 3 + 2, i % 8 + 1, {"make": "wheat", "t": 0.9})
		for i in 40:
			_foe(["crawler", "spitter", "brute"][i % 3], Vector2(17 + (i % 8) * 3, 18 + (i / 8) * 3), "attack", 0.1, ["bite", "claw", "swipe"][i % 3])
		for i in range(2, 9):
			state.fighters[i] = net.duplicate()
			state.fighters[i].x = 20.0 + i * 2


## Every weapon in a row, or every pose
func _people() -> void:
	state.builds.clear()
	net.x = 27.0
	net.y = 40.0
	var ids: Array = Defs.WEAPONS.keys()
	if scene == "guns": ids = Defs.GUNS.keys() + Defs.GUNS.keys()
	for i in ids.size():
		var id: String = ids[i]
		var acts: Array = ["idle", "walk", "guard", "roll"] if scene == "held" else (["swing1", "swing2", "heavy", Defs.WEAPONS.get(id, Defs.WEAPONS.pipe).heavy] if scene == "swings" else ["shoot", "shoot", "idle", "shoot"])
		for j in 4:
			var cid := 10 + i * 4 + j
			var f := net.duplicate()
			var act: String = acts[j] if acts[j] != "swing" else "heavy"
			f.merge({"x": 17.0 + i * 2.9, "y": 34.5 + j * 3.2, "act": act, "act_t": 0.05, "dir": [0.3, 2.6, -1.0, 1.2][(i + j) % 4], "weapon": id if scene != "guns" else "sabre", "gun": id if scene == "guns" else "", "reload": 0.5 if scene == "guns" else 0.0}, true)
			state.fighters[cid] = f
			state.companies[cid] = state.companies[1 + (i + j) % 4].duplicate()


func _step() -> void:
	n += 1
	if n == 10: cpu = _cpu()
	if n > 10: wall.append((Time.get_ticks_usec() - wall_t) / 1000.0)
	wall_t = Time.get_ticks_usec()
	var dt := 1.0 / 30.0
	if n == 2:
		view._dist = 74.0 if scene == "build" else 33.0
		view.build_k = 1.0 if scene == "build" else 0.0
	view.set_mode("build" if scene == "build" else "play")
	if scene == "build":
		view.set_ghost("factory", Vector2i(20, 8), true, "")
	var frozen := scene in ["fight", "boss"]
	if frozen and n > frames - 9:                 # the last frames run in real time so effects are caught in motion
		for f: Dictionary in state.foes.values(): f.act_t += dt
	if scene == "land" and n > 2 or scene == "perf":
		for f: Dictionary in state.foes.values(): f.act_t = fmod(f.act_t + dt, 1.6)
	if scene == "fight" and n == frames - 3:
		view.play_event({"kind": "fx", "what": "clash", "at": Vector2(28.0, 27.2)})
		view.play_event({"kind": "foe_hit", "fid": 1, "n": 36.0, "at": Vector2(30, 26)})
	if scene == "boss" and n == frames - 4:
		view.play_event({"kind": "foe_hit", "fid": 1, "n": 24.0, "at": Vector2(87, 74)})
	if scene in ["swings", "guns"] and n > 3:
		for f: Dictionary in state.fighters.values(): f.act_t += dt * 0.5
	if scene == "guns" and n == frames - 2:
		for cid: int in state.fighters:
			if state.fighters[cid].act == "shoot": view.play_event({"kind": "shot", "cid": cid, "gun": state.fighters[cid].gun, "at": Vector2.ZERO, "dir": state.fighters[cid].dir})
	if scene == "cue":
		view.cue = {"fid": 1, "shot": 0, "left": 0.55, "windup": 0.7, "red": false, "at": Vector2(30.0, 26.2), "sure": true}
		view.lock = 1
	if scene == "cuenow":
		view.cue = {"fid": 1, "shot": 0, "left": 0.09, "windup": 0.7, "red": false, "at": Vector2(30.0, 26.2), "sure": true}
		if n == frames - 5: view.play_event({"kind": "fx", "what": "early", "at": Vector2(27, 27.5), "by": 0.12})
	if scene == "cuered":
		view.cue = {"fid": 3, "shot": 0, "left": 0.45, "windup": 0.9, "red": true, "at": Vector2(24.5, 30.5), "sure": true}
	if scene in ["ult", "finish"]:
		view.lock = 1
		if n == 4: view.play_event({"kind": "ult", "cid": 1, "what": "start", "fid": 1, "at": Vector2(30.5, 26.8), "grade": 0, "n": 0, "weapon": "sabre"})
		if n in [frames - 9, frames - 3]:
			view.play_event({"kind": "ult", "cid": 1, "what": "beat" if scene == "ult" else "finish", "fid": 1, "at": Vector2(30.5, 26.8), "grade": 2, "n": 3, "weapon": "edge"})
			view.play_event({"kind": "foe_hit", "cid": 1, "fid": 1, "n": 88.0, "how": "ult", "at": Vector2(30.5, 26.8)})
	if scene == "fence" and n == frames - 2:
		view.play_event({"kind": "zap", "bid": 4, "fid": 1, "at": Vector2(22.0, 31.8)})
	if scene in ["drill", "field", "tower"]:
		if n == 2:
			view._dist = 74.0
			view.build_k = 1.0
		view.set_mode("build")
		view.set_help(scene)
		view.set_ghost(scene, {"drill": Vector2i(3, 14), "field": Vector2i(16, 15), "tower": Vector2i(9, 15)}[scene], true, "")
	if scene == "trucks" and n == 3:
		for i in 14:
			for k in 9: view.terrain.drive(Vector2(14.0 + k * 2.0, 34.0 + 0.7 * sin(k * 0.8)), Vector2(16.0 + k * 2.0, 34.0 + 0.7 * sin(k * 0.8 + 0.8)))
	if scene in ["trucks"]:
		for d: Dictionary in state.trucks.values():
			d.x += cos(d.dir) * 7.0 * dt * 0.5
			d.y += sin(d.dir) * 7.0 * dt * 0.5
	if scene == "raid":
		if n == 5: view.play_event({"kind": "raid", "what": "warn", "from": 2, "on": 1, "at": Vector2(16.0, 26.0)})
		if n == 6: view.play_event({"kind": "raid", "what": "warn", "from": 3, "on": 1, "at": Vector2(60.0, 60.0)})
		if n == frames - 2: view.play_event({"kind": "build_hit", "bid": 3, "cid": 1, "n": 22, "at": Vector2(38, 25)})
	if scene in ["repo", "board", "boardin"]:
		if n == 3: view.play_event({"kind": "boss", "what": "wake", "boss": state.boss_kind})
		if n > frames - 10 or scene == "boardin":
			for f: Dictionary in state.foes.values(): f.act_t += dt
		if OS.has_environment("DIE"):
			if n == 5: view.play_event({"kind": "boss", "what": "dead", "boss": state.boss_kind, "at": Vector2(87, 73)})
			if n == 6: state.foes.clear()
	if scene == "chest" and n == frames - 24: view.play_event({"kind": "rift", "what": "loot", "cid": 1, "at": WorldView.rift_places().mid, "goods": {"essence": 9, "voidglass": 3, "heartstone": 1}, "items": [{"base": "sabre", "tier": 2, "traits": ["vampiric"]}, {"base": "glaive", "tier": 3, "traits": ["echoing"]}]})
	if scene == "loot" and n == frames - 26:
		for i in 4:
			view.tells.throw_loot(Vector2(27 + (i - 1.5) * 4.0, 29.0), {"essence": 3} if i == 0 else {}, [{"base": ["pipe", "spear", "hammer", "edge"][i], "tier": i, "traits": ["vampiric"]}])
	if scene == "grave":
		if n == frames - 12: view.play_event({"kind": "level", "cid": 1, "level": 4})
	if scene == "spells":
		if n == frames - 9: view.play_event({"kind": "cast", "cid": 1, "spell": "spikes", "at": Vector2(27, 27.5), "dir": 0.0})
	if scene == "fight" and n == frames - 3: view.play_event({"kind": "fx", "what": "perfect", "at": Vector2(28.0, 27.2)})
	if scene == "rift":
		for f: Dictionary in state.foes.values(): f.act_t = fmod(f.act_t + dt * 0.3, 0.68)
		if n > frames - 6: view.cue = {"fid": 1, "shot": 0, "left": 0.30, "windup": 0.7, "red": false, "at": Vector2(state.foes[1].x, state.foes[1].y), "sure": true}
	view.set_local_fighter(net)
	view.show_state(state, dt)
	if n > 5: cost.append(view.frame_ms)
	if n == frames:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out)
		cost.sort()
		wall.sort()
		print("processor ms a frame, drawing in software: %.0f" % ((_cpu() - cpu) / maxf(1.0, n - 10)))
		print("whole frame ms median %.1f" % wall[wall.size() / 2])
		print(scene, " script ms median ", cost[cost.size() / 2], " max ", cost[-1], " help ms ", view.help.last_ms, " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		quit()


## Processor time of this program so far in ms, every thread together (Linux). Fair even when other programs are busy
func _cpu() -> float:
	var f := FileAccess.open("/proc/self/stat", FileAccess.READ)
	if f == null: return 0.0
	var a := f.get_buffer(1000).get_string_from_ascii().get_slice(") ", 1).split(" ")
	return (float(a[11]) + float(a[12])) * 10.0
