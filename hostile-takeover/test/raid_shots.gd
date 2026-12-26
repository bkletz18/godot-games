extends Node
## Pictures of the ore depot (5.12) from the game's own camera, with the screen's texts: the gate, a gun aiming and a pinged target, a wall shot open, the core,
## the map with the mortar being aimed, called shots of the cannon (8), the card at the end and the ground afterwards.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1600x900 --fixed-fps 60 res://test/raid_shots.tscn -- <folder> [which, like 1,3] [seed, 7]
const Raid := preload("res://sim/raid.gd")
var main: Node
var out := ""
var only := PackedStringArray()


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://"
	only = args[1].split(",") if args.size() > 1 and args[1] != "-" else PackedStringArray()
	main = load("res://main.tscn").instantiate()
	add_child(main)
	Settings._all.quality = "medium"
	Settings.changes += 1
	get_viewport().disable_3d = true
	for i in 20:
		await get_tree().process_frame
	seed(1)
	main._on_menu("solo", {"name": "Test", "ceo": "", "klass": "blade", "rivals": 0, "seed": int(args[2]) if args.size() > 2 else 7})
	for i in 20:
		await get_tree().process_frame
	var sim: Sim = main.session.sim
	var st := sim.state
	var cid: int = main.session.my_cid
	st.guide_done = true
	st["work"] = {"offer": [], "pick": "none"}      # no work order card in the pictures
	st.companies[cid].cash = 60000.0
	st.companies[cid].stock["shell"] = 40
	sim._place(cid, "factory", 14, 3)
	var b := Raid.base(st)
	var out_ := Raid.out_way(b)
	var gate := Raid.at_of(b, 14)
	var spots := Checks.help_cells(st, sim.world, cid, "mortar")
	var near := INF
	var best := {}
	for e: Dictionary in spots:
		var d := (Vector2(e.x, e.y) * Defs.CELL).distance_to(Raid.middle(st))
		if d < near:
			near = d
			best = e
	sim._place(cid, "mortar", best.x, best.y)
	sim._index()
	sim._refresh(cid)
	await _shot("1", gate + out_ * 9.0, 90)
	sim.command(main.session.my_pid, "ping", {"at": Raid.at_of(b, 15)})
	await _shot("2", gate + out_ * 7.0 + Vector2(-5, 0), 150)
	await _wait(200)                      # 5.14: shots called on a wall (two) and on a gun, and the first shell on its way
	st["cannon"] = {"ready": 0.0, "held": 0.0, "auto": 0.0, "shells": [], "n": 0}
	b.marks = []
	for i: int in [16, 1, 1]:
		print("call: ", sim.command(main.session.my_pid, "call", {"at": Raid.at_of(b, i)}))
	sim.state.cannon.calls.append(sim.state.cannon.calls[0].duplicate())
	await _shot("8", gate + out_ * 7.0, 60)
	st.erase("cannon")
	for i: int in [1, 14, 15, Raid.FRONT, Raid.VAULT]:
		b.hp[i] = 0.0
		b.v += 1
	b.boss = "dead"
	b.hp[2] = 90.0
	await _shot("3", gate - out_ * 3.0, 100)
	await _shot("4", Raid.at_of(b, 21) + Vector2(0, 5), 60)
	Sim.Mend.fell(sim, Raid._h(sim), 15)
	Raid._h(sim).fell[15] = -999.0
	await _shot("9", gate - out_ * 5.0, 60)
	main.fighter.pos = Sim.build_pos(st.builds[Raid.mortar_of(st, cid)]) + Vector2(3, 0)
	await _wait(20)
	main.ui.open_cannon("mortar")
	await _shot("5", main.fighter.pos, 30)
	main.ui.close_map()
	main.fighter.pos = Raid.at_of(b, 21) + Vector2(0, 5)
	await _wait(20)
	sim.hurt_part(Raid.CORE, 1.0e6, main.session.my_pid, "melee")
	await _shot("6", main.fighter.pos, 90)
	main.ui._cards._hide()
	await _shot("8", main.fighter.pos, 60)
	main.ui._cards._hide()
	await _shot("7", main.fighter.pos, 60)
	sim.command(main.session.my_pid, "prize", {"id": "tar"})
	main.ui._cards._hide()
	b.storm.at = st.t + 0.5
	await _wait(60)
	var mid := Raid.middle(st)
	Sim.Spoils.landed(sim, mid + Vector2(-5, 0), 5.0, true)
	b.prize.pick = "smoke"
	Sim.Spoils.landed(sim, mid + Vector2(7, -1), 5.0, true)
	await _shot("10", mid + Vector2(0, 5), 80)
	get_tree().quit()


func _wait(n: int) -> void:
	get_viewport().disable_3d = true
	for k in n:
		main.fighter.hp = main.fighter.max_hp
		await get_tree().process_frame


func _shot(name_: String, at: Vector2, n: int) -> void:
	main.fighter.pos = at
	await _wait(n)
	if not only.is_empty() and name_ not in only:
		return
	get_viewport().disable_3d = false
	for k in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/depot_%s.png" % [out, name_])
	print("depot_", name_, " at ", main.fighter.pos)
