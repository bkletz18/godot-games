extends SceneTree
## One quick picture of an invented moment. Args after --: <out.png> <x> <y> <scene: base fight none boss nest build wire> <quality> [frames] [ambient]
var view: WorldView
var state := {}
var net := {}

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	Settings.load_all()
	Settings._all["quality"] = a[4]
	Settings._all["render_scale"] = float(a[6]) if a.size() > 6 else 1.0
	if a.size() > 7: Settings._all["upscaler"] = a[7]
	var world := World.new(7)
	view = WorldView.new()
	root.add_child(view)
	await process_frame
	view.setup(world, 1)
	var at := Vector2(float(a[1]), float(a[2]))
	var c := Vector2i((at / 2.0).floor())
	var cos := {}
	for i in 8:
		cos[i + 1] = {"name": "A%d" % i, "color": i, "machine": 1, "robots": false, "pow_made": 20, "pow_used": 8, "items": [], "feud": {}}
	state = {"t": 0.0, "anger": 20.0, "companies": cos, "claims": {}, "left": {}, "builds": {}, "foes": {}, "shots": [], "zones": [], "fighters": {}, "boss": 0, "nests": {}, "caches": {}}
	net = {"x": at.x, "y": at.y, "dir": -0.4, "hp": 100.0, "max": 100.0, "act": "idle", "act_t": 0.0, "down": false, "weapon": "sabre"}
	if a[3] == "nest":
		at = world.nests[int(a[2])].at + Vector2(2.5, 2.5)
		net.x = at.x
		net.y = at.y
	match a[3]:
		"base", "build":
			var i := 1
			for q: Array in [["hq", -5, -5], ["generator", -1, -4], ["farm", 2, -3], ["drill", 5, -4], ["refinery", -8, -1], ["tower", 4, 1], ["field", 2, 3], ["field", 4, 3], ["kitchen", -4, 3], ["fence", -7, 4], ["fence", -6, 4], ["fence", -5, 4]]:
				state.builds[i] = {"kind": q[0], "x": c.x + q[1], "y": c.y + q[2], "cid": 1, "hp": Defs.BUILDS[q[0]].hp, "on": true, "make": "wheat" if q[0] == "field" else "", "n": 0, "t": 0.95, "level": 1, "short": ""}
				i += 1
			state.claims = {"%d,%d" % [c.x / 8, c.y / 8]: 1}
		"fight", "boss":
			for q: Array in [["brute", 5, -2, "swipe"], ["crawler", -4, 1, "bite"], ["spitter", 7, 4, "spit"], ["bulwark", -6, -4, ""], ["brute", -3, 6, "stomp"]] if a[3] == "fight" else [["warden", 1, -5, "quake"]]:
				var p := at + Vector2(q[1], q[2])
				var dir := (at - p).angle()
				var hp: float = Attacks.FOES[q[0]].hp
				state.foes[state.foes.size() + 1] = {"kind": q[0], "x": p.x, "y": p.y, "dir": dir, "hp": hp * 0.7, "max": hp, "posture": 30.0, "cid": 0, "act": "attack" if q[3] != "" else "idle", "act_t": 0.5, "atk": Attacks.make(q[3], p, dir, 1) if q[3] != "" else {}, "stag": 0.0, "slow": 0.0, "phase": 1}
			if a[3] == "boss": state.boss = 1
			state.shots = [{"id": 1, "kind": "bolt", "x": at.x + 3, "y": at.y + 2, "dir": 0.5, "cid": 1}]
	for n in world.nests.size():
		state.nests[n + 1] = {"x": world.nests[n].at.x, "y": world.nests[n].at.y, "hp": 200.0, "max": 300.0, "tier": world.nests[n].tier}
	for n in world.caches.size():
		state.caches[n + 1] = {"x": world.caches[n].at.x, "y": world.caches[n].at.y, "kind": "cash", "open": false}
	if a[3] == "build":
		view.set_mode("build")
	if OS.has_environment('DARK'):
		view.env.ambient_light_energy = 0.05
	if OS.has_environment('CAST'):
		view.terrain._land.cast_shadow = 0
	if OS.has_environment('OFF'):
		Settings._all.shadows = 'off'
	if OS.has_environment('BIAS'):
		view._moon.shadow_bias = float(OS.get_environment('BIAS'))
	for i in int(a[5]) if a.size() > 5 else 14:
		view.set_local_fighter(net)
		view.show_state(state, 0.1)
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/w_draw_out/" + a[0] + ".png")
	print("%s draws %d prims %d tex %.0f MB" % [a[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0])
	for m in view.fx._marks:
		if m.visible:
			for q in [Vector3(-1,0,-1),Vector3(1,0,-1),Vector3(1,0,1),Vector3(-1,0,1)]:
				var w: Vector3 = m.global_transform * q
				print("   corner true ", view.world_to_screen(Vector2(w.x, w.z)), " flat ", view.camera.unproject_position(w), " h ", view.ground_y(Vector2(w.x,w.z)))
			print("mark ", m.position, " ", m.scale, " ", m.material_override.get_shader_parameter("shape"), " fade ", m.material_override.get_shader_parameter("fade"))
	print("moon ", view._moon.shadow_enabled, " ", view._moon.global_basis.z, " far ", view._moon.directional_shadow_max_distance)
	quit()
