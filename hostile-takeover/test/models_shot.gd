extends SceneTree
## Photographs the 3D buildings the way the game sees them: on dark ground, a moon, a lamp or two, next to the old picture.
## xvfb-run ... godot --path . --rendering-method forward_plus --rendering-driver vulkan --resolution 1280x720 -s res://test/models_shot.gd -- <what> [out folder]
##   row              all of them, as far away as in the game
##   <kind> [...]     one by one: old card, level 0, highest level
##   state            off, damaged, wrecked, struck, ghost, marked
##   levels           every level of every kind, small
##   land             on a slope, guns aimed left, right and down, the player behind a building
##   count            draws and triangles of each kind as the renderer counts them, and how long loading takes

var out := "/tmp/w_shots"
var cam := Camera3D.new()
var holder: Node3D
var clock := 0.0


func _init() -> void:
	_go()


func _go() -> void:
	await process_frame
	var img := Image.create_empty(4, 4, false, Image.FORMAT_RF)
	RenderingServer.global_shader_parameter_set("height_map", ImageTexture.create_from_image(img))
	RenderingServer.global_shader_parameter_set("see_player", Vector4(0, 0, 0, -1))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("04050a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("6a7490")
	env.ambient_light_energy = 1.25
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.15
	env.tonemap_white = 1.6
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	cam.environment = env
	cam.fov = 26.0
	cam.near = 1.0
	cam.far = 260.0
	root.add_child(cam)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color("aab8d8")
	moon.light_energy = 0.55
	moon.rotation_degrees = Vector3(-52, 168, 0)
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 90.0
	root.add_child(moon)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(200, 200)
	ground.mesh = plane
	ground.name = "Ground"
	var gm := StandardMaterial3D.new()
	gm.albedo_texture = Art.tex("ground_rock")
	gm.albedo_color = Color(0.8, 0.82, 0.9)
	gm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	gm.uv1_scale = Vector3(25, 25, 1)
	gm.roughness = 0.6
	ground.material_override = gm
	root.add_child(ground)
	var args := OS.get_cmdline_user_args()
	var what := Array(args) if not args.is_empty() else ["row"]
	for a: String in what:
		if a.begins_with("/"):
			out = a
	for a: String in what:
		if a.begins_with("/"):
			continue
		if holder:
			holder.free()
		holder = Node3D.new()
		root.add_child(holder)
		match a:
			"row": await _row()
			"state": await _state()
			"levels": await _levels()
			"land": await _land()
			"count": await _count()
			_: await _one(a)
	BuildModels.forget()
	quit()


func _look(at: Vector3, far: float) -> void:
	var p := deg_to_rad(50.0)
	cam.rotation_degrees = Vector3(-50, 0, 0)
	cam.position = at + Vector3(0, 0.9 + sin(p) * far, cos(p) * far)


func _put(kind: String, level: int, at: Vector3, lit: bool = true, color: Color = Color("2ff3d6")) -> Node3D:
	var n := BuildModels.make(kind, level, color)
	n.position = at
	holder.add_child(n)
	if lit:
		for l: Dictionary in BuildModels.lamps(kind, level):
			var o := OmniLight3D.new()
			o.position = at + l.at
			o.light_color = l.color
			o.light_energy = l.energy
			o.omni_range = l.range
			o.omni_attenuation = 1.2
			o.light_specular = 0.3
			holder.add_child(o)
	return n


func _card(id: String, at: Vector3) -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://view/sprite.gdshader")
	m.set_shader_parameter("tex", Art.tex(id))
	var q := QuadMesh.new()
	q.center_offset = Vector3(0, 0.5, 0)
	var n := MeshInstance3D.new()
	n.mesh = q
	n.material_override = m
	var i := Art.info(id)
	n.scale = Vector3(i.w, i.h, 1)
	n.position = at
	holder.add_child(n)


func _snap(name: String, wait: int = 14) -> void:
	for i in wait:
		await process_frame
		clock += 0.05
		for n: Node in holder.get_children():
			if n.has_meta("kind"):
				BuildModels.step(n, clock)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("saved ", name)


func _depth(kind: String) -> float:
	return Defs.BUILDS[kind].size.y * 2.0


func _one(kind: String) -> void:
	var w: float = Defs.BUILDS[kind].size.x * 2.0
	var gap := w + 1.6
	_card("build_" + kind, Vector3(-gap, 0, _depth(kind) * 0.5 - 0.1))
	_put(kind, 0, Vector3.ZERO)
	_put(kind, BuildModels.MOST.get(kind, 2), Vector3(gap, 0, 0), true, Color("ff8a2b"))
	_card("ceo_0_front_idle", Vector3(-gap * 0.5, 0, _depth(kind) * 0.5 + 0.6))
	_look(Vector3(0, 0.8 if w < 3.0 else 1.6, 0), maxf(gap * 3.0 / 1.777 / (2.0 * tan(deg_to_rad(13.0))) * 1.02, 13.0))
	await _snap("m_" + kind)


func _row() -> void:
	var x := -17.0
	var z := -9.0
	for kind in BuildModels.KINDS:
		var w: float = Defs.BUILDS[kind].size.x * 2.0
		if x + w > 18.0:
			x = -17.0
			z += 9.5
		_put(kind, 0, Vector3(x + w * 0.5, 0, z))
		x += w + 1.4
	_card("ceo_0_front_idle", Vector3(0, 0, 4.0))
	_look(Vector3(0, 0, 0), 48.0)
	await _snap("m_row")


func _state() -> void:
	var x := -8.0
	for i in 6:
		var n := _put(["hq", "farm", "drill", "refinery", "generator", "tower"][i], 0, Vector3(x + (i % 3) * 8.0, 0, -4.0 if i < 3 else 5.0), false)
		match i:
			0: BuildModels.set_state(n, true, 0.5, 0.0)
			1: BuildModels.set_state(n, false, 0.0, 0.0)
			2: BuildModels.set_state(n, true, 0.95, 0.0)
			3: BuildModels.set_state(n, true, 0.0, 0.6)
			4: BuildModels.set_ghost(n, Color(0.3, 1.0, 0.6), 0.35)
			5: BuildModels.set_edge(n, Color(1.0, 0.2, 0.16), 0.9)
	_look(Vector3(0, 0.8, 0), 40.0)
	await _snap("m_state")


func _levels() -> void:
	var i := 0
	for kind in BuildModels.KINDS:
		for level in BuildModels.MOST.get(kind, 2) + 1:
			_put(kind, level, Vector3(-26.0 + (i % 8) * 7.4, 0, -20.0 + (i / 8) * 9.0), false, Color("ff8a2b"))
			i += 1
	_look(Vector3(0, 0, 2.0), 76.0)
	await _snap("m_levels")


func _land() -> void:
	var img := Image.create_empty(32, 32, false, Image.FORMAT_RF)
	for y in 32:
		for x in 32:
			img.set_pixel(x, y, Color(clampf((x - 12) * 0.35, 0.0, 4.0), 0, 0))
	RenderingServer.global_shader_parameter_set("height_map", ImageTexture.create_from_image(img))
	RenderingServer.global_shader_parameter_set("height_size", Vector2(64, 64))
	(root.get_node("Ground") as Node3D).visible = false
	var plane := PlaneMesh.new()
	plane.size = Vector2(64, 64)
	plane.subdivide_width = 63
	plane.subdivide_depth = 63
	var sh := Shader.new()
	sh.code = "shader_type spatial;\n#include \"res://view/height.gdshaderinc\"\nvoid vertex() { VERTEX.y += land_h((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz); }\nvoid fragment() { ALBEDO = vec3(0.10, 0.11, 0.14) * (0.8 + 0.4 * step(0.5, fract(UV.x * 16.0)) ); }"
	var m := ShaderMaterial.new()
	m.shader = sh
	var g := MeshInstance3D.new()
	g.mesh = plane
	g.material_override = m
	g.position = Vector3(32, 0, 32)
	holder.add_child(g)
	for i in 3:
		var t := _put("tower", 0, Vector3(20.0 + i * 5.0, 0, 27), false)
		BuildModels.aim(t, [0.0, PI * 0.5, PI][i])
	_put("hq", 0, Vector3(29, 0, 35), false)
	_put("farm", 0, Vector3(38, 0, 34), false)
	_put("drill", 0, Vector3(21, 0, 35), false)
	_card("ceo_0_front_idle", Vector3(29, 0, 31.0))
	_look(Vector3(29, 1.0, 32), 36.0)
	await process_frame
	var you := cam.unproject_position(Vector3(29, img.get_pixel(14, 15).r + 1.3, 31.0)) / root.get_visible_rect().size
	RenderingServer.global_shader_parameter_set("see_player", Vector4(you.x, you.y, 31.0, 0.11))
	await _snap("m_land")


func _count() -> void:
	_look(Vector3.ZERO, 36.0)
	for kind in BuildModels.KINDS:
		var t := Time.get_ticks_usec()
		var n := _put(kind, 0, Vector3.ZERO, false)
		var ms := (Time.get_ticks_usec() - t) / 1000.0
		for i in 3:
			await process_frame
		var with := [0, 0]
		for i in 2:
			with[i] = root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			with.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
			n.visible = false
			for j in 3:
				await process_frame
		print("%s %d draws, %d tris, %.1f ms to make" % [kind.rpad(11), with[0] - with[1], with[2] - with[3], ms])
		n.free()
