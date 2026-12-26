extends Node3D
## Every shape of flora.gd side by side under the game's moon, to judge them close up. Also prints how many triangles each has.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-method forward_plus --rendering-driver vulkan --resolution 1600x900 res://test/flora_shots.tscn -- <picture.png> [how finely, 0 to 3, see Flora.mesh]
const Flora := preload("res://view/flora.gd")

func _ready() -> void:
	var one := Image.create_empty(1, 1, false, Image.FORMAT_RF)
	RenderingServer.global_shader_parameter_set("height_map", ImageTexture.create_from_image(one))
	RenderingServer.global_shader_parameter_set("height_size", Vector2(400, 400))
	RenderingServer.global_shader_parameter_set("see_player", Vector4.ZERO)
	var n := NoiseTexture2D.new()
	n.seamless = true
	n.width = 256
	n.height = 256
	n.noise = FastNoiseLite.new()
	n.noise.frequency = 0.016
	await n.changed
	var im := n.get_image()
	im.convert(Image.FORMAT_RGB8)
	im.generate_mipmaps()
	var m := ViewTerrain.flora(ImageTexture.create_from_image(im))
	var look := int(OS.get_cmdline_user_args()[1]) if OS.get_cmdline_user_args().size() > 1 else Flora.GOOD
	var x := 0.0
	var row := 0
	for id: String in Flora.SHAPES:
		for nr: int in mini(Flora.SHAPES[id], 3):
			var t := Time.get_ticks_msec()
			var mesh := Flora.mesh(id, nr, look)
			if nr == 0:
				print("%s %d tris, %d ms" % [id, mesh.surface_get_array_index_len(0) / 3, Time.get_ticks_msec() - t])
			var i := MeshInstance3D.new()
			i.mesh = mesh
			i.material_override = m
			i.position = Vector3(100 + x - 8.0, 0, 100 + row * 4.2 - 7.0)
			add_child(i)
			x += 2.0 if mesh.get_aabb().size.x < 1.7 else 3.0
			if x > 17.0:
				x = 0.0
				row += 1
	var floor_ := MeshInstance3D.new()
	floor_.mesh = PlaneMesh.new()
	floor_.mesh.size = Vector2(60, 60)
	floor_.position = Vector3(100, 0, 100)
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.05, 0.05, 0.055)
	floor_.material_override = grey
	add_child(floor_)
	var moon := DirectionalLight3D.new()
	moon.light_color = WorldView.MOON
	moon.light_energy = WorldView.MOON_E * 0.6
	moon.shadow_enabled = true
	add_child(moon)
	moon.look_at_from_position(Vector3(-0.74, 0.62, 0.26), Vector3.ZERO)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.02, 0.02, 0.025)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = WorldView.AIR
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var cam := Camera3D.new()
	cam.fov = 26
	add_child(cam)
	cam.look_at_from_position(Vector3(100, 27, 128), Vector3(100, 0, 101))
	cam.make_current()
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	get_tree().quit()
