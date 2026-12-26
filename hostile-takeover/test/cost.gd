extends Node
## What a picture costs the graphics card at four places, and what each part of it costs: every row switches one thing off or draws the world smaller.
## The card's own clock is read, the middle of 60 frames, so vsync and a slow processor do not matter. Other programs on the card still do: "all" is measured first and last. Go by the best time, too: a middle one far above it means that the card ran at a low clock.
## godot --path . --resolution 3440x1440 res://test/cost.tscn -- [quality, medium] [places, like yard,hall]
const Raid := preload("res://sim/raid.gd")
const Halls := Raid.Halls
var main: Node


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var only := args[1].split(",") if args.size() > 1 else PackedStringArray()
	main = load("res://main.tscn").instantiate()
	add_child(main)
	Settings._all.merge({"quality": args[0] if args.size() > 0 else "medium", "vsync": false, "fps_limit": 0, "shadows": "auto", "upscaler": "auto", "render_scale": 1.0}, true)
	Settings.changes += 1
	await _frames(20)
	seed(1)
	main._on_menu("solo", {"name": "Test", "ceo": "", "klass": "blade", "rivals": 0, "seed": 7})
	await _frames(60)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	print("COST window ", get_window().size, " ", RenderingServer.get_video_adapter_name(), " ", Settings.v("quality"))
	var st: Dictionary = main.session.sim.state
	st.guide_done = true
	var b := Raid.base(st)
	b.hp[14] = 0.0
	b.v += 1
	var places := {"land": main.fighter.pos, "yard": Raid.at_of(b, Raid.FRONT) + Raid.out_way(b) * 4.5, "hall": Halls.door() + Vector2(0, -4), "ballroom": Halls.spot(Vector2(32.0, 25.0))}
	for place: String in places:
		if not only.is_empty() and place not in only:
			continue
		if place == "hall":
			for i: int in [Raid.FRONT, 11]:
				Raid._lose(main.session.sim, b, i, 9999.0, main.session.my_pid, "melee")
		main.fighter.pos = places[place]
		await _frames(120)
		await _row(place, "all", {})
		await _row(place, "77% fsr2", {"render_scale": 0.77})
		await _row(place, "67% fsr2", {"render_scale": 0.67})
		await _row(place, "67% fsr1", {"render_scale": 0.67, "upscaler": "fsr1"})
		await _row(place, "50% fsr2", {"render_scale": 0.5})
		await _row(place, "no shadows", {"shadows": "off"})
		await _without(place, "no lamps", func(n: Node) -> bool: return n is OmniLight3D or n is SpotLight3D)
		await _without(place, "no mist, shafts", func(n: Node) -> bool: return _drawn_by(n, ["halls_mist", "halls_air", "halls_life", "halls_petals"]))
		await _without(place, "no halls shader", func(n: Node) -> bool: return _drawn_by(n, ["halls", "halls_solid", "halls_shade"]))
		await _without(place, "no 3D things", func(n: Node) -> bool: return n is GeometryInstance3D)
		await _row(place, "all again", {})
	get_tree().quit()


func _drawn_by(n: Node, names: Array) -> bool:
	if not n is MeshInstance3D and not n is MultiMeshInstance3D:
		return false
	var mats := [n.material_override]
	var mesh: Mesh = n.mesh if n is MeshInstance3D else (n.multimesh.mesh if n.multimesh != null else null)
	if mesh != null:
		for i in mesh.get_surface_count():
			mats.append(mesh.surface_get_material(i))
	return mats.any(func(m: Variant) -> bool: return m is ShaderMaterial and m.shader != null and m.shader.resource_path.get_file().get_basename() in names)


func _frames(n: int) -> void:
	for k in n:
		if main.fighter != null:
			main.fighter.hp = main.fighter.max_hp
		await get_tree().process_frame


func _row(place: String, what: String, set_: Dictionary) -> void:
	var was := Settings._all.duplicate()
	Settings._all.merge(set_, true)
	Settings.changes += 1
	await _frames(20)
	await _time(place, what)
	Settings._all = was
	Settings.changes += 1
	await _frames(5)


## The things found are put on a layer that no camera sees, so the game may go on showing and hiding them as it likes.
func _without(place: String, what: String, which: Callable) -> void:
	var gone := {}
	for n: Node in get_tree().root.find_children("*", "VisualInstance3D", true, false):
		if which.call(n):
			gone[n] = n.layers
			n.layers = 0
			if n is Light3D:
				gone[n] = n.light_cull_mask
				n.layers = 1
				n.light_cull_mask = 0
	await _frames(10)
	await _time(place, "%s (%d)" % [what, gone.size()])
	for n: Variant in gone:
		if is_instance_valid(n):
			if n is Light3D:
				n.light_cull_mask = gone[n]
			else:
				n.layers = gone[n]


func _time(place: String, what: String) -> void:
	await get_tree().create_timer(1.5, true, false, true).timeout      # a change lets the card's clock drop, and frames then take up to three times as long until it is up again
	var vp := get_viewport().get_viewport_rid()
	var gpu := []
	var cpu := []
	for k in 60:
		await _frames(1)
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu())
	gpu.sort()
	cpu.sort()
	print("COST %-9s %-24s gpu %5.1f ms  (best %.1f)  cpu %4.1f ms" % [place, what, gpu[30], gpu[3], cpu[30]])
