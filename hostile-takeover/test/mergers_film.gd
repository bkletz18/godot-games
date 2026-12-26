extends "moves_film.gd"
## Films merger ultimates in the real game: pictures <first>_<partner>_<me>_00.jpg ... A second player stands beside you and is played by the script.
## xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 60 res://test/mergers_film.tscn -- <folder> <blade+mage,gun+blast,...> [first|second|apart]
## first: you fire and the friend joins. second (the default): the friend fires and you press when the sign comes up. EVERY=n keeps one frame in n (6).
## apart: both fire and nothing merges, to compare.
## It also says how long the slowest frame of the merger took the processor, next to the frames before it.
const FOLK := 2                       # the friend's pid
var mate: Fighter
var orders := {}                      # what the friend presses next
var _name := ""
var _shot := 0
var _every := 6
var _worst := 0.0
var _far := Vector2.ZERO


func _process(d: float) -> void:
	tick += 1
	var now := film and tick % _every == 0
	RenderingServer.render_loop_enabled = now
	get_viewport().disable_3d = not now
	_worst = maxf(_worst, main.view.frame_ms) if main and main.view else 0.0
	if now:
		RenderingServer.frame_post_draw.connect(func() -> void:
			get_viewport().get_texture().get_image().save_jpg("%s/%s_%02d.jpg" % [out, _name, _shot], 0.9)
			_shot += 1, CONNECT_ONE_SHOT)
	if mate:
		_folk(d)


## The friend's machine: a fighter of its own, whose events go to the host, and who hears its words
func _folk(d: float) -> void:
	var st: Dictionary = S.state
	var i := {"state": st, "aim": _far, "mouse": _far}
	i.merge(orders, true)
	orders = {}
	for e: Dictionary in mate.step(minf(d, 1.0 / 30.0), i, st.foes, Callable(), st.get("zones", []), st.get("shots", [])):
		if e.kind != "fx":
			S.sim.foes.from_fighter(FOLK, e)
	mate.hp = mate.max_hp
	st.fighters[FOLK] = mate.to_net()


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	Session.folder = out + "/"
	_every = int(OS.get_environment("EVERY")) if OS.has_environment("EVERY") else 6
	var second: bool = a.size() < 3 or a[2] != "first"
	main = load("res://main.tscn").instantiate()
	add_child(main)
	Settings._all.quality = OS.get_environment("QUALITY") if OS.has_environment("QUALITY") else "high"
	Settings.changes += 1
	for i in 24: await get_tree().process_frame
	S = main.session
	main._on_menu("solo", {"name": "Bletz Holdings", "me": "Dana", "ceo": "engineer", "seed": 7, "klass": "blade"})
	for i in 30: await get_tree().process_frame
	P = main.fighter
	S.events.connect(func(list: Array) -> void:
		for e: Dictionary in list:
			if mate and e.kind == "move" and e.has("for"):
				mate.helped(e))
	var st: Dictionary = S.state
	var here: Vector2 = World.lair("hills") + Vector2(-6.0, 11.0)
	P.pos = here
	at = here + Vector2(5, 0)
	await wait(1.0)
	for pair: String in a[1].split(","):
		var ks := pair.split("+")
		var mine: String = ks[1] if second else ks[0]
		var theirs: String = ks[0] if second else ks[1]
		for fid: int in st.foes.keys():
			if st.foes[fid].kind != "warden":
				st.foes.erase(fid)
		st.zones.clear()
		S.sim.foes.mv = S.sim.foes.Moves.fresh()
		S.sim.foes.ult_end.clear()
		_dress(st.players[S.my_pid], mine)
		st.players[FOLK] = st.players[S.my_pid].duplicate(true)
		st.players[FOLK].name = "Sam"
		_dress(st.players[FOLK], theirs)
		mate = Fighter.new(st.players[FOLK].cid, Sim.look(st, FOLK))
		mate.pid = FOLK
		mate.pos = here + Vector2(1.0, 3.0)
		P.pos = here
		for p: Vector2 in [Vector2(4.5, -1.2), Vector2(5.5, 1.4), Vector2(7.5, -0.3), Vector2(3.4, 3.2), Vector2(8.0, 2.4)]:
			var fid := spawn("brute" if p.x > 7.0 else "crawler", here + p)
			st.foes[fid].hp = 1500.0
			st.foes[fid].max = 1500.0
		_far = here + Vector2(5.5, 0.8)
		at = _far
		await wait(0.5)
		_worst = 0.0
		await wait(0.3)
		var calm := _worst
		_name = "%s_%s_%s" % [ks[0], ks[1], "second" if second else "first"]
		_shot = 0
		P.ult = 100.0
		mate.ult = 100.0
		film = true
		await wait(0.2)
		_worst = 0.0
		if second:
			orders = {"ult_hit": true}
			await wait(0.1)
			while mate.act == "call":
				_far += Vector2(0.12, 0.0)
				await wait(1.0 / 60.0)
			await wait(0.5)
		else:
			await tap("ultimate", 0.1)
			while P.act == "call":
				at += Vector2(0.12, 0.0)
				await wait(1.0 / 60.0)
			await wait(0.3)
			orders = {"ult_hit": true}
			await wait(0.1)
		var asked: int = P.can_join() if second else 0
		if a.size() > 2 and a[2] == "apart":
			S.sim.foes.mv.offers.clear()
			P.join_left = 0.0
		if second:
			await tap("ultimate", 0.1)
		var merged: int = S.sim.foes.mv.mergers.size()
		await wait(3.0)
		film = false
		print("%s: sign %s, merged %s, %d pictures, slowest frame %.1f ms of script (%.1f before)" % [_name, asked != 0, merged == 1, _shot, _worst, calm])
		await wait(9.0)
	get_tree().quit()


func _dress(who: Dictionary, k: String) -> void:
	who.klass = k
	who.kit = Gear.STARTERS[k].kit.duplicate()
	who.weapon = Gear.STARTERS[k].weapon
	who.gun = Gear.STARTERS[k].gun
	who.item = 0
	who.gun_item = 0
