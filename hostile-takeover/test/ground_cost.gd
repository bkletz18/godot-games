extends SceneTree
## What each part of the land's shader costs on this computer's own graphics card, and whether the long freezes on the lowest quality come from measuring.
## Needs a window: godot --path . --resolution 1920x1080 -s test/ground_cost.gd     Point the user data folder somewhere else first, like for test/hitch.gd.

const FRAGMENT := "void fragment() {"
var main: Node
var last := 0
var frames: Array[float] = []
var freezes := 0


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	process_frame.connect(func() -> void:
		var now := Time.get_ticks_usec()
		if last > 0:
			var ms := (now - last) / 1000.0
			frames.append(ms)
			if ms > 200.0:
				freezes += 1
				print("FREEZE at %.1f s: %.0f ms, frame %d" % [now / 1e6, ms, Engine.get_process_frames()])
		last = now)
	_go()


func _look(what: String, secs := 2.5) -> void:
	await create_timer(0.8, true, false, true).timeout
	frames.clear()
	freezes = 0
	await create_timer(secs, true, false, true).timeout
	var all := frames.duplicate()
	all.sort()
	print("GROUND %-46s middle %6.1f ms, worst %7.1f ms, %d frames, %d freezes" % [what, all[all.size() / 2], all[-1], all.size(), freezes])


func _go() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 30:
		await process_frame
	print("GROUND card %s, %s, window %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method(), root.size])
	Settings.put("quality", "ultra")
	main._on_menu("solo", {"name": "T", "me": "D", "ceo": "mage", "seed": 5, "klass": "blade", "slot": 1})
	await create_timer(6.0).timeout
	var land: MeshInstance3D = main.view.terrain._land
	var mat: ShaderMaterial = main.view.terrain.ground
	var whole: Shader = mat.shader
	var code := whole.code.replace("#include \"", "#include \"res://view/")
	var plain := code.substr(0, code.find(FRAGMENT)) + FRAGMENT + "\n\tALBEDO = vec3(0.05);\n\tROUGHNESS = 0.6;\n}\n"
	var no_holes := code
	for l: String in code.split("\n"):
		if l.contains("peeked(wp") and l.contains("discard"):
			no_holes = code.replace(l, "")
	var one_form := code.replace("return textureLod(noise_tex, at * 0.013", "return 3.4; return textureLod(noise_tex, at * 0.013")
	var ways := {"without holes (discard)": no_holes, "without rises and hollows (form)": one_form, "without sharp far textures (anisotropic)": code.replace("_mipmap_anisotropic", "_mipmap"), "one plain color, no shader": plain}
	for pass_: String in ["ultra", "ultra, no MSAA, no SSAO"]:
		if pass_ != "ultra":
			root.msaa_3d = Viewport.MSAA_DISABLED
			main.view.env.ssao_enabled = false
		mat.shader = whole
		for n: Array in [[20, 8], [10, 5], [5, 2]]:
			mat.set_shader_parameter("steps", n[0])
			mat.set_shader_parameter("moon_steps", n[1])
			await _look("%s: %d and %d steps" % [pass_, n[0], n[1]])
		mat.set_shader_parameter("steps", 10)
		mat.set_shader_parameter("moon_steps", 5)
		mat.set_shader_parameter("deep", 0.0)
		await _look(pass_ + ": no depth at all")
		mat.set_shader_parameter("deep", 0.68)
		for w: String in ways:
			var sh := Shader.new()
			sh.code = ways[w]
			mat.shader = sh
			await _look(pass_ + ": " + w)
		mat.shader = whole
		land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		await _look(pass_ + ": the land throws no shadow")
		land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		main.view.terrain._sheets.visible = false
		await _look(pass_ + ": without the sheets of mist")
		main.view.terrain._sheets.visible = true
		land.visible = false
		await _look(pass_ + ": no land")
		land.visible = true
	Settings.put("quality", "low")
	await _look("low, nothing measured on the card, 25 s", 25.0)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	await _look("low, vertical sync on, 20 s", 20.0)
	Engine.max_fps = 60
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await _look("low, held at 60, 15 s", 15.0)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	await _look("low, measuring on the card, 20 s", 20.0)
	print("GROUND done")
	quit()
