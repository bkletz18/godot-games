extends Node
## Plays one siege through in the real game, alone: camp, mortar, wake the Warden, a trip home over the warp pad to fire the headquarters cannon at him and back,
## both hardenings, anchors, the win. The fight is helped along so it takes a minute. godot --path . --fixed-fps 60 res://test/together_play.tscn -- <folder for pictures, or nothing> [quality]
var main
var S
var P
var out := ""
var bad := 0
var seen := {}


func wait(t: float) -> void:
	for i in roundi(t * 60.0):
		await get_tree().process_frame


func press(a: String, on: bool = true) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = on
	Input.parse_input_event(e)


func check(ok: bool, what: String) -> void:
	print("ok   " if ok else "FAIL ", what)
	bad += 0 if ok else 1


func shot(name: String) -> void:
	if out == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])


func aim(at: Vector2) -> void:
	var q: Vector2 = main.view.world_to_screen(at, 0.5)
	var m := InputEventMouseMotion.new()
	m.position = q
	m.global_position = q
	Input.parse_input_event(m)
	get_viewport().warp_mouse(q)


## A real mouse button on the menus, at a spot of the screen.
func click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	get_viewport().push_input(mv, true)
	get_viewport().warp_mouse(at)
	await wait(0.1)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.position = at
		e.global_position = at
		get_viewport().push_input(e, true)
		await wait(0.05)


## He and his pack are somewhere else for now: a hit would call the trip off
func keep_off(st: Dictionary, at: Vector2) -> void:
	for id: int in st.foes:
		var f: Dictionary = st.foes[id]
		if Vector2(f.x, f.y).distance_to(at) < 30.0:
			var to := at + (Vector2(f.x, f.y) - at).normalized() * 34.0
			f.x = to.x
			f.y = to.y
	P.hp = P.max_hp


## Home for the cannon and back: the trip from the warp pad, the map for aiming, a shot at the Warden, the warning circle, the landing, the trip back.
func cannon_trip(st: Dictionary, pid: int, cid: int, cb: int, fid: int) -> void:
	var camp_at: Vector2 = Sim.build_pos(st.builds[cb])
	var home: Vector2 = S.sim.hq_pos(cid)
	var full: float = st.builds[cb].hp
	st.builds[cb].hp = 1.0e6              # alone, nobody holds the camp meanwhile: the Warden would have it down before she is back
	st.companies[cid].stock["shell"] = 12
	var boss: Dictionary = st.foes[fid]
	var landed := []
	S.events.connect(func(list: Array) -> void:
		for e: Dictionary in list:
			if e.kind == "cannon" and e.what == "land":
				landed.append(e))
	var pad: int = Sim.Warp.pad_of(st, cid)
	var pad_at: Vector2 = Sim.build_pos(st.builds[pad])
	st.builds[pad].hp = 1.0e6
	st.builds[pad].warm = 0.0
	P.pos = pad_at + Vector2(0, 3.4)
	await wait(0.4)
	check(main._travel_to() == "hq" and not main._at_cannon(), "at the pad the trip home is offered")
	var wait_for := 0.0
	while Sim.Warp.held(st, pid, "hq") != "" and wait_for < 20.0:
		keep_off(st, pad_at)
		await wait(0.2)
		wait_for += 0.2
	check(Sim.Warp.held(st, pid, "hq") == "", "nothing holds her (%s)" % Sim.Warp.held(st, pid, "hq"))
	await shot("2b_camp_prompt")
	press("ride")
	await wait(0.1)
	press("ride", false)
	await wait(0.6)
	check(not Sim.Warp.going(st, pid).is_empty(), "the travel key starts the seconds")
	await shot("2c_riding")
	for i in roundi((Sim.Warp.TIME.hq + 0.2) / 0.1):
		keep_off(st, pad_at)
		await wait(0.1)
	check(P.pos.distance_to(home) <= SimSiege.CANNON_REACH and Sim.Warp.going(st, pid).is_empty(), "and she stands at headquarters (%.0f m from it)" % P.pos.distance_to(home))
	check(main._at_cannon() and main._travel_to() == "camp", "where the cannon and the trip back are offered")
	await wait(0.5)
	await shot("2d_hq_prompt")
	press("cannon")
	await wait(0.1)
	press("cannon", false)
	await wait(0.6)
	var map: UiMap = main.ui._map
	check(main.ui.map_open() and map.aim, "the cannon key opens the map for aiming")
	var to := Vector2(boss.x, boss.y)
	var spot: Vector2 = map.get_global_transform_with_canvas() * map.pixel(to / Defs.CELL)
	get_viewport().warp_mouse(spot)
	var mv := InputEventMouseMotion.new()
	mv.position = spot
	mv.global_position = spot
	get_viewport().push_input(mv, true)
	await wait(0.4)
	await shot("2e_aiming")
	var was: float = boss.hp
	await click(spot)
	await wait(0.3)
	var gun: Dictionary = st.get("cannon", {})
	check(gun.get("shells", []).size() == 1 and int(st.companies[cid].stock.shell) == 12 - SimSiege.CANNON_SHELLS, "a click fires: four shells gone, one in the air")
	check(gun.get("shells", []).size() == 1 and gun.shells[0].at.distance_to(to) < 3.0, "where the mouse pointed (%.1f m off)" % (gun.shells[0].at.distance_to(to) if gun.get("shells", []).size() == 1 else -1.0))
	await shot("2f_fired")
	await click(spot, MOUSE_BUTTON_RIGHT)
	await wait(0.3)
	check(not main.ui.map_open(), "right click leaves the aiming")
	# the test looks at the landing from close by: nobody walks 300 m in five seconds
	P.pos = to + Vector2(-10, 5)
	await wait(1.0)
	check(not gun.shells.is_empty() and gun.shells[0].t - st.t > 1.5, "the warning stands for seconds before it lands")
	await shot("2g_warning_circle")
	var t := 0.0
	while landed.is_empty() and t < 8.0:
		boss.x = to.x                     # he stands where she aimed: this is about the shell, not about leading a shot
		boss.y = to.y
		P.hp = P.max_hp
		await wait(0.05)
		t += 0.05
	await wait(0.15)
	await shot("2h_landing")
	check(landed.size() == 1 and landed[0].hit, "it lands and hits")
	check(was - boss.hp >= SimSiege.CANNON_DMG * 0.4, "the Warden lost %.0f to it" % (was - boss.hp))
	check(float(st.siege.dealt.get("blast", 0.0)) > 0.0 and float(st.siege.stats.get(pid, {}).get("shells", 0.0)) >= 1.0, "counted as blast, and as her shell")
	check(is_equal_approx(P.hp, P.max_hp) or P.hp > P.max_hp * 0.5, "it did not hurt her")
	# back at headquarters, the trip to the camp
	P.pos = home + Vector2(0, 4.0)
	P.hp = P.max_hp
	await wait(0.5)
	press("ride")
	await wait(0.1)
	press("ride", false)
	await wait(Sim.Warp.TIME.camp + 0.6)
	check(P.pos.distance_to(pad_at) <= Sim.Warp.REACH, "the pad takes her back to the camp (%.0f m from it)" % P.pos.distance_to(pad_at))
	check(SimSiege.on(st), "and the siege is still on")
	if st.builds.has(cb):
		st.builds[cb].hp = full


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else ""
	main = load("res://main.tscn").instantiate()
	add_child(main)
	if args.size() > 1:
		Settings._all.quality = args[1]
		Settings.changes += 1
	await wait(0.4)
	S = main.session
	S.events.connect(func(list: Array) -> void:
		for e: Dictionary in list:
			if e.kind == "siege":
				seen[e.what] = int(seen.get(e.what, 0)) + 1
				print("     siege ", e.what, " ", e.get("family", ""), " ", e.get("text", ""))
			elif e.kind == "shell":
				seen["shell"] = int(seen.get("shell", 0)) + 1)
	main._on_menu("solo", {"name": "Test & Sons", "me": "Dana", "ceo": "engineer", "seed": 7})
	await wait(0.5)
	P = main.fighter
	var st: Dictionary = S.state
	var pid: int = S.my_pid
	var cid: int = S.my_cid
	check(Sim.together(st) and st.players.has(pid), "a new game is one shared company")
	check(st.regions.hills.held == "boss" and st.foes.has(int(st.regions.hills.fid)), "the Warden sleeps in the hills")
	var lair := World.lair("hills")
	st.companies[cid].cash += 20000.0
	Sim.Raid.take(S.sim)                  # 5.12: the ore depot is theirs already, so a camp can be set
	# a camp and a mortar as near the lair as the rules allow
	var camp := Vector2i(-1, -1)
	for r in range(12, 30):
		for k in 48:
			var c := Vector2i(((lair + Vector2.from_angle(k * TAU / 48.0) * r * Defs.CELL) / Defs.CELL).floor())
			if camp.x < 0 and S.sim.can_build(cid, "camp", c.x, c.y) == "":
				camp = c
	check(camp.x >= 0, "there is room for a camp")
	P.pos = (Vector2(camp) + Vector2(1, 3.5)) * Defs.CELL
	await wait(0.3)
	check(S.sim.command(pid, "build", {"kind": "camp", "x": camp.x, "y": camp.y}) == "", "the camp stands")
	var gun := Vector2i(-1, -1)
	for dy in range(-6, 7):
		for dx in range(-6, 7):
			if gun.x < 0 and S.sim.can_build(cid, "mortar", camp.x + dx, camp.y + dy) == "":
				gun = camp + Vector2i(dx, dy)
	check(gun.x >= 0 and S.sim.command(pid, "build", {"kind": "mortar", "x": gun.x, "y": gun.y}) == "", "a mortar beside it")
	var pad := Vector2i(-1, -1)
	for dy in range(-6, 7):
		for dx in range(-6, 7):
			if pad.x < 0 and S.sim.can_build(cid, "warp_pad", camp.x + dx, camp.y + dy) == "":
				pad = camp + Vector2i(dx, dy)
	check(pad.x >= 0 and S.sim.command(pid, "build", {"kind": "warp_pad", "x": pad.x, "y": pad.y}) == "", "and a warp pad")
	var cb: int = S.sim.build_at(camp.x, camp.y)
	st.builds[cb].store = {"shell": 40, "ration": 20, "k_edge": 2, "k_guard": 2}
	await wait(0.5)
	for id: String in ["edge", "edge", "guard", "guard"]:
		S.command("kit_take", {"id": id})
		await wait(0.1)
	check(Gear.klass(st.players[pid].kit).id == "blade", "four blade items from the camp make a swordsman: %s" % [st.players[pid].kit])
	await shot("1_camp")
	# to the lair
	P.pos = lair + Vector2(-9, 3)
	await wait(0.8)
	await shot("2_lair")
	check(SimSiege.can_start(st, pid) == "", "the siege can start here: " + SimSiege.can_start(st, pid))
	press("use")
	await wait(0.1)
	press("use", false)
	await wait(1.0)
	check(st.get("siege", {}).get("phase", "") == "fight", "E starts it")
	var fid: int = st.siege.fid
	await cannon_trip(st, pid, cid, cb, fid)
	# fight: real swings, plus help so that it takes a minute. Bullets first, so that he hardens against them
	var how := "gun"
	var t := 0.0
	var shots := {}
	while st.get("siege", {}).get("phase", "") == "fight" and t < 150.0:
		var f: Dictionary = st.foes.get(fid, {})
		if f.is_empty():
			break
		P.hp = P.max_hp
		P.stamina = P.max_stamina
		aim(Vector2(f.x, f.y))
		if Vector2(f.x, f.y).distance_to(P.pos) > 3.0:
			P.pos = Vector2(f.x, f.y) + Vector2(-2.4, 0.4)
		press("attack")
		await wait(0.08)
		press("attack", false)
		await wait(0.3)
		t += 0.38
		var g: Dictionary = st.siege
		if not g.get("warn", {}).is_empty() and not shots.has("warn"):
			shots.warn = true
			await shot("3_warning")
		if g.stage == 1 and not shots.has("hard"):
			shots.hard = true
			check(g.hard == "gun", "he hardened against what hurt him most: " + str(g.hard))
			how = "spell"
			await shot("4_hardened")
		if g.stage == 2 and not g.anchors.is_empty() and not shots.has("roots"):
			shots.roots = true
			check(g.hard != "" and g.hard != "gun", "the second hardening is another one: " + str(g.hard))
			check(g.anchors.size() == 3, "three anchors")
			await shot("5_roots")
			P.pos = Vector2(g.anchors[0].x, g.anchors[0].y) + Vector2(-1.6, 0.3)
			await wait(0.3)
			await shot("6_anchor")
			for a: Dictionary in g.anchors.duplicate():
				S.sim.hurt_anchor(int(a.id), 9999.0, pid, "melee")
			how = "gun" if g.hard != "gun" else "blast"
		S.sim.foes.damage(fid, f.max * 0.035, pid, 0.0, how)
	await wait(0.6)
	check(seen.get("harden", 0) == 2 and seen.get("stage", 0) == 2, "two warnings, two changes: %s" % [seen])
	check(seen.get("shell", 0) > 0, "the mortar fired: %d shells" % seen.get("shell", 0))
	check(seen.get("won", 0) == 1 and st.regions.hills.held == "ours", "won, and the hills are ours")
	await wait(1.5)
	await shot("7_won")
	var mine: Dictionary = st.get("siege_last", {}).get("stats", {}).get(pid, {})
	check(float(mine.get("dmg", 0.0)) > 0.0 and float(mine.get("shells", 0.0)) > 0.0, "the card knows who did what: %s" % [mine])
	print("together_play: all fine" if bad == 0 else "together_play: %d FAILED" % bad)
	get_tree().quit(1 if bad > 0 else 0)
