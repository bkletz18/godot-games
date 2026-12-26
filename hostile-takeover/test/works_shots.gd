extends Node
## Every ordinary building on the land beside the hero, in the game's own light, to judge them against each other.
## godot --path . --resolution 1600x900 --fixed-fps 60 res://test/works_shots.tscn -- <folder> <pages: hq,make,fight,late,trees,foes> [quality] [level]
const ROWS := {"hq": [], "make": ["farm", "drill", "generator", "refinery", "kitchen", "factory"], "fight": ["tower", "warehouse", "barracks", "armory", "camp", "mortar"], "late": ["forge", "shield", "reactor", "exchange", "warp_pad"], "trees": [], "foes": []}
const FOES := ["crawler", "brute", "spitter", "stalker", "bulwark", "guard", "thug", "enforcer", "needler"]
var view: WorldView
var state: Dictionary
var net: Dictionary


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var main = load("res://main.tscn").instantiate()
	add_child(main)
	Settings._all.quality = a[2] if a.size() > 2 else "high"
	Settings.changes += 1
	RenderingServer.render_loop_enabled = false      # only the last frames before a picture are drawn. Needs --fixed-fps
	for i in 20: await get_tree().process_frame
	seed(1)
	main._on_menu("solo", {"name": "Test", "ceo": "", "klass": "blade", "rivals": 0, "seed": 7})
	for i in 20: await get_tree().process_frame
	for c in main.get_children():
		if c is CanvasLayer: c.visible = false
	view = main.view
	state = main.session.sim.state
	main.set_process(false)
	main.set_physics_process(false)
	main.set_process_input(false)
	main.session.set_physics_process(false)
	main.session.set_process(false)
	net = main.fighter.to_net()
	var home := Vector2(net.x, net.y)
	var hq: Dictionary = state.builds.values()[0]
	var level := int(a[3]) if a.size() > 3 else 0
	for page: String in a[1].split(","):
		for b: int in state.builds.keys():
			if b >= 700: state.builds.erase(b)
		var at := home + (Vector2(2.6, -0.5) if page == "hq" else Vector2.ZERO)
		if page == "trees": at = _wood(home)
		if page == "hq": hq.level = level
		var n := 0
		for kind: String in ROWS[page].filter(func(k: String) -> bool: return Defs.BUILDS.has(k)):
			var b := hq.duplicate(true)
			b.merge({"kind": kind, "x": hq.x - 1 + (n % 3) * 5, "y": hq.y + 5 + (n / 3) * 5, "level": level, "hp": float(Defs.BUILDS[kind].hp), "on": true}, true)
			state.builds[700 + n] = b
			n += 1
		if n > 0: at = Vector2(hq.x + 6, hq.y + 11.2) * Defs.CELL
		if page == "foes":                  # every ordinary creature in a row beside the hero
			at = home + Vector2(4, 6)
			var k := 0
			for kind: String in FOES:
				main.session.sim.foes.spawn(kind, at + Vector2(-10.0 + (k % 5) * 4.4 + (2.2 if k > 4 else 0.0), -2.5 + (k / 5) * 5.0), 0)
				k += 1
			for f: Dictionary in main.session.sim.state.foes.values():      # past their arrival
				f.act = "idle"
				f.act_t = 1.0
			state = main.session.sim.state
		net.x = at.x
		net.y = at.y
		net.act = "idle"
		net.dir = -0.5 if page != "hq" else 0.6
		_run(4.0, 0.1)
		var calm := 0
		for i in 900:                    # the side thread needs real time to build the land
			OS.delay_msec(4)
			_run(0.05, 0.05)
			await get_tree().process_frame
			calm = calm + 1 if view.terrain.waiting() == 0 else 0
			if calm > 20: break
		RenderingServer.render_loop_enabled = true
		for i in 3:
			_run(0.02, 0.02)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [a[0], page])
		print("shot %s, %d triangles, %d draws" % [page, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		await _weigh()
		RenderingServer.render_loop_enabled = false
	get_tree().quit()


## How many triangles each kind of thing on the land adds to this picture
func _weigh() -> void:
	var land = view.terrain
	var sets := {"plants": [], "plant shadows": [], "grass": [], "cliffs": [], "ground": [land._land]}
	for one in land.get_children():
		if one is MultiMeshInstance3D and one != land._sheets:
			sets["plant shadows" if one.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY else "plants"].append(one)
	for one in view.get_children():
		if one is MultiMeshInstance3D and view._grass.has(one.multimesh): sets.grass.append(one)
	for piece in land._pieces.values():
		if piece.node: sets.cliffs.append(piece.node)
	var all := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var line := ""
	for what: String in sets:
		sets[what] = sets[what].filter(func(one: Node3D) -> bool: return one.visible)
		for one in sets[what]: one.visible = false
		for i in 2: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		line += "  %s %d" % [what, all - RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]
		for one in sets[what]: one.visible = true
	print("shot of which:", line)


## The place near home with the most trees and stones around it
func _wood(home: Vector2) -> Vector2:
	var best := home
	var most := -1
	var w: Object = view.world
	for i in 400:
		var p := home + Vector2.from_angle(i * 2.399) * sqrt(i) * 3.0
		var c := Vector2i((p / Defs.CELL).floor())
		if w.blocked(c.x, c.y) or not Defs.region_at(c).get("open", false): continue
		var n := 0
		for y in range(-5, 4):
			for x in range(-7, 8):
				n += 1 if w.blocked(c.x + x, c.y + y) and not w.water(c.x + x, c.y + y) else 0
		if n > most and n < 60:
			most = n
			best = p
	return best


func _run(seconds: float, step: float) -> void:
	for i in maxi(1, roundi(seconds / step)):
		view.set_local_fighter(net)
		view.show_state(state, step)
