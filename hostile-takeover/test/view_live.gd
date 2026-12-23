extends SceneTree
## The view fed by the real fighter and the real creatures, played by a simple bot. Saves pictures at chosen moments and measures
## how far ahead of the real hit the parry sound came. Run like view_shot: -s test/view_live.gd -- <scene> <folder> [seconds]
## Scenes: pack boss foreman repo board people elites guns ult <weapon>

const DT := 1.0 / 60.0

class FakeSim:
	extends RefCounted
	var state := {}
	var world: World
	var foes: Foes
	var out: Array = []
	func emit_event(e: Dictionary) -> void:
		out.append(e)
	func hurt_build(_bid: int, _n: float) -> void:
		pass

var view: WorldView
var sim := FakeSim.new()
var f: Fighter
var scene := "pack"
var dir := "/tmp"
var n := 0
var last := 1500
var t := 0.0
var sounds: Array = []                  # [fid, when it said the hit lands, red]
var errors: Array[float] = []
var missed := 0
var pics := {}
var cost: Array[float] = []
var rng := RandomNumberGenerator.new()
var paused_for := false                 # a picture is being taken
var weapon := "sabre"


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: scene = a[0]
	if a.size() > 1: dir = a[1]
	if a.size() > 2: last = int(float(a[2]) * 60.0)
	if a.size() > 3: weapon = a[3]
	rng.seed = 4
	sim.world = World.new(7)
	var c := {"name": "Acme", "color": 0, "ceo": "mage", "machine": 0, "robots": false, "weapon": weapon, "armor": "plate", "gun": "", "stock": {"ammo": 500}, "cash": 900.0,
		"spells": ["bolt", "spikes", "meteor", "void"], "known_spells": ["bolt", "spikes", "meteor", "void"], "hone": {}, "skills": {"mana": 5, "stamina": 5, "health": 5}, "pow_made": 10, "pow_used": 2, "owned_gear": [weapon], "items": [], "item": 0, "gun_item": 0, "feud": {}, "color2": 0}
	if scene == "guns": c.gun = "shotgun"
	sim.state = {"t": 0.0, "seed": 7, "anger": 40.0, "companies": {1: c, 2: {"name": "Vantage", "color": 1, "feud": {}}}, "claims": {}, "left": {}, "builds": {}, "foes": {}, "shots": [], "zones": [], "fighters": {}, "boss": 0, "graves": {}}
	sim.foes = Foes.new(sim)
	view = WorldView.new()
	root.add_child(view)
	await process_frame
	view.setup(sim.world, 1)
	view.signalled.connect(func(fid: int, left: float, red: bool) -> void: sounds.append([fid, t + left, red, left]))
	f = Fighter.new(1, c)
	f.pos = Vector2(88, 78)
	_wave()
	process_frame.connect(_step)


func _wave() -> void:
	if scene in ["boss", "foreman", "repo", "board"]:
		sim.foes.wake_boss("warden" if scene == "boss" else scene)
		return
	if scene in ["people", "elites"]:
		for i in 3:
			if scene == "people": sim.foes.spawn(["thug", "enforcer", "thug"][i], f.pos + Vector2.from_angle(i * 1.9) * 7.0, 0, {"from": 2})
			else: sim.foes.spawn(["brute", "stalker", "crawler"][i], f.pos + Vector2.from_angle(i * 1.9) * 7.0, 0, {"elite": 1 + i % 2, "traits": [["inflammatory", "echoing"], ["sponsored", "fasttracked"], ["combustible"]][i]})
		return
	var kinds: Array = ["crawler", "stalker", "needler", "brute"] if scene != "ult" else ["brute", "crawler"]
	for i in kinds.size():
		sim.foes.spawn(kinds[i], f.pos + Vector2.from_angle(i * 1.7) * 6.0, 0)


func _pic(id: String, wait: int = 0) -> void:
	if not pics.has(id):
		pics[id] = n + wait


func _step() -> void:
	if paused_for: return
	n += 1
	t += DT
	var st: Dictionary = sim.state
	var cue := f.incoming()
	var target := 0
	var best := INF
	for fid: int in st.foes:
		var d := Vector2(st.foes[fid].x, st.foes[fid].y).distance_to(f.pos)
		if st.foes[fid].act != "dead" and d < best:
			best = d
			target = fid
	if target == 0 and n % 60 == 0:
		_wave()
	var at := Vector2(st.foes[target].x, st.foes[target].y) if target else f.pos + Vector2.RIGHT
	var i := {"move": Vector2.ZERO, "aim": at, "attack": false, "attack_hit": false, "guard": false, "guard_hit": false, "roll_hit": false, "flask_hit": f.hp < 45.0, "spell": 0,
		"shoot": false, "shoot_hit": false, "reload_hit": false, "ult_hit": false, "tap": null, "lock": target, "ammo": 500}
	if best > 2.4: i.move = (at - f.pos).normalized()
	if cue and cue.sure and cue.left < 0.7:
		if cue.red:
			i.move = (f.pos - Vector2(cue.at)).normalized()
			i.roll_hit = cue.left < 0.12
			_pic("cue_red", 4)
			if OS.has_environment("DBG"): print("%.3f " % t, cue, " ", f.act)
		else:
			i.aim = cue.at
			i.move = Vector2.ZERO
			i.guard = cue.left <= 0.08
			i.guard_hit = i.guard and not f.act in ["guard", "parry"]
			if cue.left < 0.45: _pic("cue_gold")
			if cue.left < 0.10: _pic("cue_now")
	elif scene == "guns" and best > 2.0:
		i.shoot = true
		i.shoot_hit = n % 40 == 0
		i.reload_hit = f.mag == 0 and n % 30 == 0
	elif best < 2.8 and n % 22 == 0:
		i.attack = true
		i.attack_hit = true
	elif n % 200 == 0 and scene != "ult":
		i.spell = 1 + (n / 200) % 4
	if scene == "ult" and f.stage.is_empty() and n > 60 and best < 6.0:
		f.ult = 100.0
		i.ult_hit = n % 20 == 0
	if not f.stage.is_empty():
		_pic("ult_early", 80)
		_pic("ult_mid", 150)
		for q: Dictionary in f.stage.notes:
			if q.got == -1:
				if absf(q.at - f.stage.t) < 0.03: i.tap = q.p
				break
	var ev: Array = f.step(DT, i, st.foes, func(_p: Vector2) -> bool: return false, st.zones, st.shots)
	for e: Dictionary in ev:
		if e.kind == "fx":
			view.play_event(e)
			if e.what in ["clash", "hurt", "block"]:
				_landed(e.what)
			if e.what in ["clash", "perfect", "broken", "shoot", "blink", "ward"]: _pic(e.what, 3)
			if e.what == "hurt" and n < 0: print(f.act)
		else:
			sim.foes.from_fighter(1, e)
	if f.down: f.respawn(f.pos)
	st.fighters[1] = f.to_net()
	st.t += DT
	if n % 2 == 0: sim.foes.step(DT * 2.0)
	for e: Dictionary in sim.out:
		view.play_event(e)
		if e.kind == "ult": _pic("ult_" + e.what, 4)
		if e.kind == "ult" and e.what == "finish": _pic("ult_after", 22)
		if e.kind == "cast": _pic("cast_" + e.spell, 28)
		if e.kind == "boom": _pic("boom", 3)
	sim.out.clear()
	view.lock = target
	view.cue = f.incoming()
	if not view.cue.is_empty(): view.cue.window = f.parry_window()
	RenderingServer.render_loop_enabled = n < 4 or n in pics.values()      # only draw what will be looked at
	view.set_local_fighter(st.fighters[1])
	view.show_state(st, DT)
	cost.append(view.frame_ms)
	var due := pics.keys().filter(func(id: String) -> bool: return pics[id] == n)
	if not due.is_empty() and DisplayServer.get_name() != "headless":
		if OS.has_environment("DBG"): print(due, " ", view.ring)
		paused_for = true
		await RenderingServer.frame_post_draw
		for id: String in due:
			root.get_texture().get_image().save_png("%s/%s_%s.png" % [dir, scene, id])
		paused_for = false
	if n == last:
		cost.sort()
		errors.sort()
		print("sounds ", sounds.size(), " hits with a sound ", errors.size(), " without ", missed, " worst off by ms ", [roundi(errors[0] * 1000), roundi(errors[-1] * 1000)] if errors.size() else [])
		var lefts := sounds.map(func(s: Array) -> float: return s[3])
		lefts.sort()
		print("sound came this long before (s): least %.3f median %.3f most %.3f" % [lefts[0], lefts[lefts.size() / 2], lefts[-1]] if lefts.size() else "")
		print("script ms median %.2f p95 %.2f max %.2f" % [cost[cost.size() / 2], cost[cost.size() * 95 / 100], cost[-1]], "  pictures ", pics.keys())
		quit()


## Something just landed on us: how well did the last sound call it?
func _landed(_what: String) -> void:
	var close := 9.0
	for s: Array in sounds:
		if absf(s[1] - t) < absf(close): close = s[1] - t
	if absf(close) > 0.09: print("  %.2f %s off %.3f foes %s" % [t, _what, close, sim.state.foes.values().map(func(o: Dictionary) -> String: return "%s:%s" % [o.kind, o.atk.get("name", "")])])
	if absf(close) < 0.3: errors.append(close)
	else: missed += 1
