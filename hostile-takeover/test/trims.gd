extends SceneTree
## What each saving on the picture is worth, by the graphics card's own clock, in a still view at headquarters. Needs a window:
## godot --path . --resolution 1920x1080 -s test/trims.gd -- [quality, high]      Point the user data folder somewhere else first, like for test/hitch.gd.
## Close programs that use the graphics card (a screen recorder for one). "as it is" comes first and last of every block, so you see how steady the card was.

const FRAGMENT := "void fragment() {"
var main: Node
var v: Node3D
var vp: Viewport
var mat: ShaderMaterial
var whole: Shader
var tag := ""


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_go()


func _look(what: String, change := func() -> void: pass) -> void:
	v._dress_up()
	mat.shader = whole
	v.terrain._land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mat.set_shader_parameter("steps", 10)
	mat.set_shader_parameter("moon_steps", 5)
	change.call()
	var rid := root.get_viewport_rid()
	for i in 12:
		await process_frame
	var gpu := []
	var t := Time.get_ticks_usec()
	for i in 40:
		await process_frame
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	var ms := (Time.get_ticks_usec() - t) / 40000.0
	gpu.sort()
	print("TRIM %-10s %-44s card %5.1f ms (best %5.1f), frame %5.1f" % [tag, what, gpu[20], gpu[2], ms])


func _smaa() -> void:
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA


func _thin() -> void:
	_smaa()
	v.env.ssao_enabled = false


func _scale(mode: int, k: float) -> void:
	_thin()
	if mode == Viewport.SCALING_3D_MODE_FSR2:
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.scaling_3d_mode = mode
	vp.scaling_3d_scale = k


func _block() -> void:
	var land: MeshInstance3D = v.terrain._land
	var no_ao := func() -> void: v.env.ssao_enabled = false
	await _look("as it is")
	await _look("no SSAO", no_ao)
	await _look("SMAA for MSAA", _smaa)
	await _look("no SSAO, SMAA", _thin)
	await _look("thin, no moon shadow", func() -> void:
		_thin()
		v._moon.shadow_enabled = false)
	await _look("thin, moon shadow 2048", func() -> void:
		_thin()
		RenderingServer.directional_shadow_atlas_set_size(2048, false))
	await _look("thin, softest shadows cheap", func() -> void:
		_thin()
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW))
	await _look("thin, land throws no shadow", func() -> void:
		_thin()
		land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	await _look("thin, no lamp shadows", func() -> void:
		_thin()
		for l: Light3D in v.find_children("*", "OmniLight3D", true, false):
			l.shadow_enabled = false)
	await _look("thin, no glow", func() -> void:
		_thin()
		v.env.glow_enabled = false)
	v.env.glow_enabled = true
	await _look("thin, ground 5 and 2 steps", func() -> void:
		_thin()
		mat.set_shader_parameter("steps", 5)
		mat.set_shader_parameter("moon_steps", 2))
	await _look("thin, ground 20 and 8 steps", func() -> void:
		_thin()
		mat.set_shader_parameter("steps", 20)
		mat.set_shader_parameter("moon_steps", 8))
	var code := whole.code.replace("#include \"", "#include \"res://view/")
	var ways := {"ground without depth": code.replace("if (depth > 0.01) {\n\t\tat -=", "if (depth > 99.0) {\n\t\tat -="),
		"ground without anisotropic": code.replace("_mipmap_anisotropic", "_mipmap"),
		"ground without holes": code.replace("if (peek_n > 0", "if (false && peek_n > 0"),
		"ground one plain color": code.substr(0, code.find(FRAGMENT)) + FRAGMENT + "\n\tALBEDO = vec3(0.05);\n\tROUGHNESS = 0.6;\n}\n",
		"ground plain, unlit": code.substr(0, code.find(FRAGMENT)).replace("render_mode world_vertex_coords;", "render_mode world_vertex_coords, unshaded;") + FRAGMENT + "\n\tALBEDO = vec3(0.05);\n}\n"}
	for w: String in ways:
		var sh := Shader.new()
		sh.code = ways[w]
		await _look("thin, " + w, func() -> void:
			_thin()
			mat.shader = sh)
	await _look("thin, no land", func() -> void:
		_thin()
		land.visible = false)
	land.visible = true
	# the rest of the world, by what draws it
	var kinds := {}
	for n: GeometryInstance3D in v.find_children("*", "GeometryInstance3D", true, false):
		if n == land or not n.is_visible_in_tree():
			continue
		var m: Material = n.material_override
		if m == null and n is MultiMeshInstance3D and n.multimesh != null and n.multimesh.mesh != null:
			m = n.multimesh.mesh.surface_get_material(0)
		if m == null and n is MeshInstance3D and n.mesh != null and n.mesh.get_surface_count() > 0:
			m = n.mesh.surface_get_material(0)
		var id: String = "?" if m == null else (m.shader.resource_path.get_file() if m is ShaderMaterial and m.shader != null else m.get_class())
		kinds.get_or_add(id, []).append(n)
	for id: String in kinds:
		var was := {}
		for n: GeometryInstance3D in kinds[id]:
			was[n] = n.layers
			n.layers = 0
		await _look("thin, without %s (%d)" % [id, was.size()], _thin)
		for n: Variant in was:
			if is_instance_valid(n):
				n.layers = was[n]
	for k: float in [1.0, 0.77, 0.67, 0.59]:
		await _look("thin, scale %.2f plain" % k, _scale.bind(Viewport.SCALING_3D_MODE_BILINEAR, k))
		if k < 1.0:
			await _look("thin, scale %.2f FSR 1" % k, _scale.bind(Viewport.SCALING_3D_MODE_FSR, k))
			await _look("thin, scale %.2f FSR 2" % k, _scale.bind(Viewport.SCALING_3D_MODE_FSR2, k))
	await _look("as it is, again")


func _go() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 30:
		await process_frame
	var q: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "high"
	Settings.put("quality", q)
	main._on_menu("solo", {"name": "T", "me": "D", "ceo": "mage", "seed": 5, "klass": "blade", "slot": 1})
	await create_timer(6.0).timeout
	v = main.view
	vp = root.get_viewport()
	mat = v.terrain.ground
	whole = mat.shader
	main.process_mode = Node.PROCESS_MODE_DISABLED
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	print("TRIM card %s, %s, depth prepass %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_driver_name(), ProjectSettings.get_setting("rendering/driver/depth_prepass/enable")])
	tag = "%s %s" % [q, "%dx%d" % [root.size.x, root.size.y]]
	await _block()
	print("TRIM done")
	quit()
