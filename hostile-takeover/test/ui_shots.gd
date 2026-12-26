extends SceneTree
## Pictures of every menu over a real game state. Run in a copy of the project:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 -s test/ui_shots.gd -- outdir [name name...]

var sim: Sim
var ui: UiRoot
var out := "/tmp/ui_out/"
var only: PackedStringArray


func _initialize() -> void:
	_go()


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0] + "/"
	only = a.slice(1)
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	Settings.reset_keys()
	sim = Sim.new(7)
	sim.add_company("Grindstone Global Mining", false, "banker")
	sim.add_company("Limitless Holdings", true, "engineer")
	sim.add_company("Apex Extraction", true, "mage")
	sim.add_company("Good Neighbor Oil", true, "banker")
	for i in 6000:
		sim.step(1.0 / 20.0)
	_enrich()
	var back := TextureRect.new()       # something busy to read the menus over
	back.texture = load("res://assets/art/title.png")
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(back)
	ui = UiRoot.new()
	ui.send = func(what: String, args: Dictionary) -> void: ui.show_reply(sim.command(1, what, args))
	root.add_child(ui)
	await _shot("title")
	for pg: String in ["solo", "join", "practice"]:
		ui._title.page(pg)
		await _shot("title_" + pg)
	ui._title.page("main")
	for tb: String in ["play", "sound", "keys"]:
		ui.open_settings(tb)
		await _shot("settings_" + tb)
	ui._settings.close()
	ui.setup(1)
	var st: Dictionary = sim.state
	ui.show_state(st)
	var net := {"x": 40.0, "y": 40.0, "dir": 0.0, "hp": 71.0, "max": 120.0, "sta": 64.0, "max_sta": 124.0, "mana": 33.0, "max_mana": 100.0, "flasks": 2, "act": "idle", "act_t": 0.0, "combo": 0, "down": false,
		"weapon": "sabre", "armor": "vest", "gun": "pistol", "mag": 5, "mag_max": 8, "reload": 0.0, "ult": 62.0, "shield": 0.0, "spells": ["bolt", "frost", "chain", "heal"], "lock": 0}
	ui.show_fighter(net)
	var fresh: Dictionary = st.companies[1].duplicate(true)
	for e: Dictionary in sim.drain_events():
		if e.kind == "cash":
			ui.show_event(e)
	ui.goals.done.clear()
	await _shot("hud")
	ui.goals.done = {"drill": true, "power": true, "sell": true, "land": true, "plant": true, "defend": true, "weapon": true, "boss": true}
	net.ult = 100.0
	net.reload = 0.4
	st.graves = {1: {"x": 160.0, "y": 20.0, "cash": 1240.0, "t": st.t}}
	ui.show_event({"kind": "level", "cid": 1, "level": 5})
	ui.show_event({"kind": "xp", "cid": 1, "n": 25, "why": "x"})
	await _shot("hud_ult", 14)
	net.reload = 0.0
	ui._hud._banner_at = -99.0
	# a first-timer: nothing done yet, being led to the drill
	ui.goals.done.clear()
	var goal_tick := ui.goals.list
	ui.toggle("build")
	for tb: String in ["farm", "mine", "make", "defend", "power", "land"]:
		ui.open("build", tb)
		await _shot("build_" + tb)
	ui.open("build", "mine")
	ui.pick_build("drill")
	for tip: Array in [["", true, "place"], ["Digs coal, 83% of full speed, about $62 a minute", true, "place_ok"], ["Drills go on a deposit", false, "place_no"]]:
		ui.set_cursor_tip(tip[0], tip[1])
		await _shot(tip[2])
	ui.stop_building()
	ui.close_panel(ui._panels["build"])
	for k: String in ["hq", "drill", "field", "refinery", "factory", "tower"]:
		for bid: int in st.builds:
			if st.builds[bid].kind == k and st.builds[bid].cid == 1:
				ui.set_target(bid)
		await _shot("target_" + k, 8)
	ui.close_panel(ui._panels["target"])
	for p: Array in [["market", "goods"], ["market", "contracts"], ["market", "news"], ["bank", "loans"], ["bank", "insure"], ["bank", "lend"], ["bank", "auctions"],
			["stocks", ""], ["company", "hq"], ["company", "orders"], ["company", "numbers"], ["company", "council"], ["company", "players"],
			["gear", "melee"], ["gear", "guns"], ["gear", "armor"], ["gear", "spells"], ["chapter", "boss"], ["skills", ""]]:
		if p[0] == "gear":
			ui._panels["gear"].pick = {"melee": "hammer", "guns": "shotgun", "armor": "plate", "spells": "lance"}
		ui.open(p[0], p[1])
		await _shot(p[0] + ("_" + p[1] if p[1] != "" else ""))
	ui._panels["gear"].pick = {"melee": "sabre"}
	ui.open("gear", "melee")
	await _shot("gear_forged")
	ui.open("stocks")
	st.boss = 9999
	st.foes[9999] = {"kind": "warden", "hp": 700.0, "max": 1100.0, "posture": 62.0, "stag": 0.0, "phase": 2, "act": "idle", "cid": 0, "x": 0.0, "y": 0.0}
	ui.show_reply("You need $420 more")
	await _shot("boss_panel", 8)
	ui.close_panel(ui._panels["stocks"])
	net.lock = 9999
	ui.show_event({"kind": "boss", "what": "wake"})
	await _shot("boss", 14)
	st.graves = {1: {"x": 90.0, "y": 20.0, "cash": 1240.0, "t": st.t}}
	net.down = true
	net.hp = 0.0
	await _shot("down")
	net.down = false
	net.hp = 80.0
	ui.open_menu()
	await _shot("menu")
	ui.right_click()
	await _stage_shots()
	st.boss = 0
	st.companies[1].owner = 2
	st.companies[1].shares = {1: 20, 0: 10, 2: 55, 3: 15}
	ui.open("stocks")
	await _shot("owned")
	ui.close_panel(ui._panels["stocks"])
	for k: float in [0.8, 1.5]:
		Settings.put("ui_scale", k)
		ui.apply_scale()
		ui.goals.done.clear()
		for i in 3:
			await process_frame
		for p: String in ["", "build", "market", "gear", "skills"]:
			if p != "":
				ui.open(p)
			await _shot("scale%d_%s" % [roundi(k * 100), p if p != "" else "hud"])
		ui.close_panel(ui._panels["skills"])
	Settings.put("ui_scale", 1.0)
	ui.apply_scale()
	ui.show_menu("The host closed the game")
	await _shot("back")
	quit()


func _stage_shots() -> void:
	var pts := [Vector2(-0.8, -0.3), Vector2(-0.3, -0.75), Vector2(0.35, -0.6), Vector2(0.8, 0.0), Vector2(0.4, 0.6), Vector2(-0.2, 0.75), Vector2(-0.7, 0.4), Vector2(0.0, 0.0), Vector2(0.0, -0.2)]
	var notes: Array = []
	for i in pts.size():
		notes.append({"at": 1.0 + i * 0.4, "p": pts[i], "n": i + 1, "got": -1})
	var s := {"t": 0.3, "dur": 5.0, "fid": 1, "lead": 0.9, "combo": 0, "done": false, "notes": notes}
	var mid := Vector2(640, 330)
	for i in 4:
		ui.show_stage(s, mid, 200.0)
		await process_frame
		OS.delay_msec(60)
	await _put_stage(s, mid, "stage_start", 0.75)
	for i in 4:
		notes[i].got = [2, 1, 2, 2][i]
		s.combo = i + 1
		await _put_stage(s, mid, "", 1.0 + i * 0.4)
	await _put_stage(s, mid, "stage_mid", 2.44)
	notes[4].got = 0
	s.combo = 0
	await _put_stage(s, mid, "stage_miss", 2.95)
	for i in range(5, 9):
		notes[i].got = 2
	await _put_stage(s, mid, "", 4.4)
	OS.delay_msec(250)
	ui.show_stage({}, mid, 200.0)
	await process_frame
	OS.delay_msec(150)
	ui.show_stage({}, mid, 200.0)
	await _shot("stage_grade", 1)
	OS.delay_msec(1900)
	for i in 8:
		ui.show_stage({}, mid, 200.0)
		OS.delay_msec(40)
		await process_frame
	print("stage hides: ", not ui._stage.visible)


func _put_stage(s: Dictionary, mid: Vector2, name_: String, t: float) -> void:
	s.t = t
	ui.show_stage(s, mid, 200.0)
	await process_frame
	OS.delay_msec(90)
	ui.show_stage(s, mid, 200.0)
	if name_ != "":
		await _shot(name_, 1)


func _enrich() -> void:
	var s := sim.state
	var c: Dictionary = s.companies[1]
	c.cash = 9000.0
	for p: Vector2i in [Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 0), Vector2i(1, 2), Vector2i(2, 2), Vector2i(0, 2)]:
		c.cash = 90000.0
		sim.command(1, "claim", {"cx": p.x, "cy": p.y})
		c.cash = 9000.0
	for k: String in ["generator", "drill", "farm", "field", "field", "refinery", "kitchen", "tower", "factory"]:
		_put(k)
		c.cash = 9000.0
	sim.command(1, "loan", {"amount": 2500})
	if c.loans.is_empty():
		c.loans.append({"id": 899, "from": 0, "left": 2500.0, "rate": 0.03, "missed": 0})
	c.loans[-1].missed = 1
	sim.command(2, "lend", {"to": 1, "amount": 1500, "rate": 0.05})
	for g: String in ["wheat", "iron_ore", "coal", "steel", "crystal", "arms"]:
		c.stock[g] = {"wheat": 143, "iron_ore": 200, "coal": 61, "steel": 24, "crystal": 13, "arms": 3}[g]
	c.owned_gear.append("sabre")
	c.weapon = "sabre"
	s.companies[3].shares = {3: 40, 1: 34, 0: 11, 4: 15}
	s.companies[2].shares = {2: 60, 1: 5, 4: 35}
	s.companies[2].weak = true
	sim.command(1, "short", {"on": 4, "n": 10})
	c.cash = 5160.0
	# version 2 fields, in case the rules in this copy are older
	for k: String in ["gun", "spells", "known_spells", "forged", "skills", "points", "xp", "level", "bosses"]:
		c[k] = {"gun": "pistol", "spells": ["bolt", "frost", "chain", "heal"], "known_spells": ["bolt", "frost", "chain", "heal", "blink"], "forged": {"sabre": {"bleed": 2}}, "skills": {"stamina": 2, "health": 1, "blade": 1, "aim": 1, "deals": 1}, "points": 2, "xp": 140.0, "level": 5, "bosses": 0}[k]
	c.owned_gear.append("pistol")
	c.stock.ammo = 36
	if not s.market.has("ammo"):
		s.market.ammo = {"price": 5.2, "hist": [5.0, 5.1, 5.2]}
	s.news.append({"t": s.t - 1.0, "text": "Limitless Holdings has taken over Apex Extraction"})
	s.contracts = [{"id": 900, "good": "steel", "n": 40, "pay": 2380, "ends": s.t + 143.0, "done": {1: 12, 3: 18}}, {"id": 901, "good": "tomato", "n": 60, "pay": 910, "ends": s.t + 71.0, "done": {}}]
	s.auctions = [{"id": 902, "claim": s.claims.keys()[-1], "bid": 340, "by": 3, "ends": s.t + 31.0}]
	s.vote = {"id": 903, "text": "Drilling cap: Every drill digs at half speed", "ends": s.t + 22.0, "yes": {2: true, 3: false}, "effect": "drill_cap"}
	s.policy = {"anger_tax": s.t + 90.0}
	s.wave = {"cid": 1, "x": 0.0, "y": 0.0, "at_t": s.t + 11.0, "foes": {"crawler": 4, "brute": 1}}
	s.anger = 62.0


func _put(kind: String) -> void:
	for y in range(0, 24):
		for x in range(0, 24):
			if Checks.can_build(sim.state, sim.world, 1, kind, x, y) == "":
				sim.command(1, "build", {"kind": kind, "x": x, "y": y})
				return
	print("no place for ", kind)


func _shot(name_: String, frames := 5) -> void:
	if only.size() > 0 and not only.has(name_):
		for i in 2:
			await process_frame
		return
	for i in frames:
		ui._dirty = true
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + name_ + ".png")
