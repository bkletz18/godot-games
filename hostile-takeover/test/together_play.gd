extends Node
## Plays one siege through in the real game, alone: camp, mortar, wake the Warden, both hardenings, anchors, the win. The fight is helped along
## so it takes a minute. godot --path . --fixed-fps 60 res://test/together_play.tscn -- <folder for pictures, or nothing> [quality]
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
