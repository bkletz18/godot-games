extends Node
## Pictures of the inside of the ore depot (6.2) from the game's own camera, on one way through it: 0 it from outside the gate, 1 the building from the yard, 2 the entrance hall, 3 the barracks,
## 4 the hatchery, 5 the library, 6 the stores, 7 the boiler room, 8 the treasury, 9 the music room, 10 to 12 the ballroom, the Foreman and his armour, 13 and 14 the core, 15 the doors of the hall, 16 a corner of the ballroom, 17 right in front of the door, 18 the middle of the ballroom.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1600x900 --fixed-fps 60 res://test/rooms_shots.tscn -- <folder> [which, like 1,3] [seed, 7]
const Raid := preload("res://sim/raid.gd")
const Halls := Raid.Halls
var main: Node
var sim: Sim
var me := 0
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
	_draw(false)
	await _frames(20)
	seed(1)
	main._on_menu("solo", {"name": "Test", "ceo": "", "klass": "blade", "rivals": 0, "seed": int(args[2]) if args.size() > 2 else 7})
	await _frames(20)
	var st: Dictionary = main.session.sim.state
	st.guide_done = true
	st["work"] = {"offer": [], "pick": "none"}      # no work order card in the pictures
	var b := Raid.base(st)
	sim = main.session.sim
	me = main.session.my_pid
	st.companies[1].stock["shell"] = 24
	b.hp[14] = 0.0
	b.v += 1
	await _shot("0", Raid.at_of(b, 14) + Raid.out_way(b) * 9.0, 420)
	await _shot("1", Raid.at_of(b, Raid.FRONT) + Raid.out_way(b) * 4.5, 60)
	await _shot("17", Raid.at_of(b, Raid.FRONT) + Raid.out_way(b) * 1.6, 60)
	_open(b, Raid.FRONT)
	await _frames(5)
	main.fighter.pos = Raid.at_of(b, Raid.FRONT)      # and in through the door, as a player goes
	await _frames(20)
	print("inside: ", Halls.has(main.fighter.pos))
	await _shot("2", Halls.door() + Vector2(0, -4), 60)
	for i: int in [12, 26, 29]:
		_open(b, i)
	await _shot("3", Halls.spot(Vector2(17.0, 47.6)), 60)
	await _shot("4", Raid.at_of(b, 18) + Vector2(-3, 4), 60)
	await _shot("5", Halls.spot(Vector2(7.5, 9.8)), 60)
	for i: int in [13, 27, 30]:
		_open(b, i)
	await _shot("6", Halls.spot(Vector2(50.0, 47.2)), 60)
	await _shot("7", Halls.spot(Vector2(55.5, 32.6)), 60)
	await _shot("8", Halls.spot(Vector2(56.5, 12.0)), 60)
	await _shot("15", Halls.spot(Vector2(32.0, 47.5)), 40)
	_open(b, 11)
	main.fighter.pos = Halls.spot(Vector2(32.0, 36.0))
	await _frames(20)
	for k in 2:
		_strike(b, k)
	await _shot("9", Halls.spot(Vector2(32.0, 34.6)), 30)
	for k in 2:
		_strike(b, k + 2)
	print("ballroom open: ", not Raid.alive(b, Raid.VAULT))
	await _shot("10", Halls.spot(Vector2(32.0, 25.0)), 330)
	await _shot("18", Halls.spot(Vector2(32.0, 18.0)), 20)
	var f := Raid.boss_of(st)
	print("boss: ", f.get("kind"), " ", f.get("hp"))
	f.hp = f.max * 0.6
	await _shot("11", Vector2(f.x, f.y) + Vector2(0, 5), 200)
	print("ward ", f.get("ward"), " call: ", sim.command(me, "call", {"at": Vector2(f.x, f.y), "id": int(b.bfid)}))
	await _shot("12", Vector2(f.x, f.y) + Vector2(-9, 5), 292)
	await _frames(90)
	print("ward ", f.get("ward"), " act ", f.act)
	f.phase = 3                           # a burst does not skip a phase
	Raid._h(sim)["phase"] = 3
	sim.foes.damage(int(b.bfid), 99999.0, me, 0.0, "melee")
	await _shot("13", Raid.at_of(b, Raid.CORE) + Vector2(0, 5), 160)
	print("boss ", b.boss)
	await _shot("16", Halls.spot(Vector2(47.0, 6.2)), 60)
	sim.hurt_part(Raid.CORE, 9999.0, me, "melee")
	await _shot("14", Raid.at_of(b, Raid.CORE) + Vector2(0, 5), 30)
	main.fighter.pos = Halls.spot(Halls.DOOR.get_center())
	await _frames(20)
	print("out: ", not Halls.has(main.fighter.pos), " ours: ", Raid.ours(st))
	get_tree().quit()


func _open(b: Dictionary, i: int) -> void:
	Raid._lose(sim, b, i, 9999.0, main.session.my_pid, "melee")


## Nothing is drawn while the game only plays: there is no graphics card where this runs. Needs --fixed-fps.
func _draw(on: bool) -> void:
	RenderingServer.render_loop_enabled = on
	get_viewport().disable_3d = not on


func _frames(n: int) -> void:
	for k in n:
		if main.fighter != null:
			main.fighter.hp = main.fighter.max_hp
		await get_tree().process_frame


func _shot(name_: String, at: Vector2, n: int) -> void:
	main.fighter.pos = at
	await _frames(n)
	if not only.is_empty() and name_ not in only:
		return
	_draw(true)
	await _frames(5)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/rooms_%s.png" % [out, name_])
	var from := Time.get_ticks_usec()      # what a frame costs here, to compare one version with another on the same machine
	await _frames(24)
	print("rooms_%s  %.1f ms a frame, %d draw calls" % [name_, (Time.get_ticks_usec() - from) / 24000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	_draw(false)


func _strike(b: Dictionary, k: int) -> void:
	var i := Raid.BELL + int(b.order[k])
	var f: Dictionary = sim.state.fighters[me]
	var at := Raid.at_of(b, i) + Vector2(0, 2)
	f.x = at.x
	f.y = at.y
	sim.hurt_part(i, 10.0, me, "gun")
