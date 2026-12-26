extends Node
## Pictures of the rooms of the ore depot (5.17) from the game's own camera: 1 the building from the yard, 2 the hall with the vault shut, 3 the hatchery,
## 4 the stores, 5 the power room and 6 the vault.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1600x900 --fixed-fps 60 res://test/rooms_shots.tscn -- <folder> [which, like 1,3] [seed, 7]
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
	_draw(false)
	await _frames(20)
	seed(1)
	main._on_menu("solo", {"name": "Test", "ceo": "", "klass": "blade", "rivals": 0, "seed": int(args[2]) if args.size() > 2 else 7})
	await _frames(20)
	var st: Dictionary = main.session.sim.state
	st.guide_done = true
	st["work"] = {"offer": [], "pick": "none"}      # no work order card in the pictures
	var b := Raid.base(st)
	var way := Raid.out_way(b)
	b.hp[14] = 0.0
	b.v += 1
	await _shot("1", Raid.at_of(b, Raid.FRONT) + way * 4.5, 70)
	await _open(b, Raid.FRONT)
	await _shot("2", Raid.at_of(b, Raid.VAULT) + way * 4.5, 60)
	await _open(b, 29)
	await _open(b, 31)
	await _shot("3", Raid.room(b, 2).get_center() + way * 2.0, 60)
	await _open(b, 30)
	await _shot("4", Raid.room(b, 3).get_center(), 60)
	await _open(b, 32)
	await _shot("5", Raid.room(b, 4).get_center() + way * 2.0, 60)
	for i: int in [34, 35]:
		Raid._lose(main.session.sim, b, i, 9999.0, main.session.my_pid, "melee")
	await _shot("6", Raid.at_of(b, Raid.CORE) + way * 4.0, 90)
	get_tree().quit()


func _open(b: Dictionary, i: int) -> void:
	Raid._lose(main.session.sim, b, i, 9999.0, main.session.my_pid, "melee")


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
	print("rooms_", name_, " at ", main.fighter.pos)
	_draw(false)
