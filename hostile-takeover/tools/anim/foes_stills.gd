extends SceneTree
## Pictures of the bosses' true bodies for the menus, the title page and the height of each: assets/art/foe_<kind>_<pose>.png.
## Each keeps the canvas of the picture it replaces and the height the idle one had, so nothing that uses them moves.
## xvfb-run -a godot --path . --rendering-driver vulkan --rendering-method forward_plus -s res://tools/anim/foes_stills.gd -- <folder to write to>
const Body := preload("res://view/body.gd")
const FAR := 60.0                       # metres to the camera
const SIDE := 1600                      # points across, before it is made small
const TURN := {"repo": 0.42, "board": 0.5, "foreman": 0.3}
const HEIGHT := {"repo": 277, "board": 412, "foreman": 368}      # points from the lowest to the highest in the idle picture
const POSES := {                        # which picture of which move
	"repo": {"idle": ["idle", 0], "walk": ["walk", 8], "windup": ["roar", 20], "strike": ["chain", 28], "slam": ["heavy", 24], "stagger": ["stagger", 12]},
	"board": {"idle": ["idle", 0], "walk": ["walk", 8], "windup": ["call", 24], "strike": ["lunge", 24], "slam": ["stomp", 16], "stagger": ["stagger", 12]},
	"foreman": {"idle": ["idle", 0], "walk": ["walk", 8], "windup": ["roar", 20], "strike": ["charge", 24], "slam": ["bucket", 17], "stagger": ["stagger", 12]}}


func _initialize() -> void:
	var to: String = OS.get_cmdline_user_args()[0]
	var room := SubViewport.new()
	room.size = Vector2i(SIDE, SIDE)
	room.transparent_bg = true
	room.own_world_3d = true
	room.msaa_3d = Viewport.MSAA_4X
	room.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(room)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color(0.62, 0.66, 0.8)
	air.environment.ambient_light_energy = 0.7
	room.add_child(air)
	for l: Array in [[Vector3(-0.8, 1.4, 1.2), Color(1.0, 0.95, 0.88), 2.2], [Vector3(1.0, 0.8, -1.0), Color(0.55, 0.65, 1.0), 1.4]]:
		var lamp := DirectionalLight3D.new()
		lamp.look_at_from_position(l[0], Vector3.ZERO)
		lamp.light_color = l[1]
		lamp.light_energy = l[2]
		lamp.shadow_enabled = l[2] > 2.0
		lamp.directional_shadow_max_distance = FAR * 1.5
		room.add_child(lamp)
	var eye := Camera3D.new()
	eye.fov = 20.0
	eye.look_at_from_position(Vector3(0, 3.6 + sin(0.2) * FAR, cos(0.2) * FAR), Vector3(0, 3.6, 0))
	room.add_child(eye)
	eye.make_current()
	for kind: String in POSES:
		var n := MeshInstance3D.new()
		n.material_override = Body.material(kind)
		(n.material_override as ShaderMaterial).set_shader_parameter("points", 0.0)
		(n.material_override as ShaderMaterial).set_shader_parameter("shine", 0.5)
		n.transform = Body.frame(Vector3.ZERO, TURN[kind])
		room.add_child(n)
		var per := 0.0
		for pose: String in POSES[kind]:
			var p: Array = POSES[kind][pose]
			for i in 6:                          # until nothing of the last move is left in it
				Body.show(n, kind, p[0], p[1], 1.0)
				await process_frame
			await RenderingServer.frame_post_draw
			var im := room.get_texture().get_image()
			im.convert(Image.FORMAT_RGBA8)
			im = im.get_region(im.get_used_rect())
			var file := "res://assets/art/foe_%s_%s.png" % [kind, pose]
			var canvas := Vector2i((load(file) as Texture2D).get_size())
			if per == 0.0:
				per = float(HEIGHT[kind]) / im.get_height()
			var k := minf(per, minf(float(canvas.x) / im.get_width(), float(canvas.y) / im.get_height()))
			im.resize(maxi(1, floori(im.get_width() * k)), mini(canvas.y, roundi(im.get_height() * k)), Image.INTERPOLATE_LANCZOS)
			for y in im.get_height():            # hard edges, as every picture has
				for x in im.get_width():
					var c := im.get_pixel(x, y)
					im.set_pixel(x, y, Color(c, 1.0) if c.a > 0.5 else Color(0, 0, 0, 0))
			var out := Image.create_empty(canvas.x, canvas.y, false, Image.FORMAT_RGBA8)
			var used := im.get_used_rect()
			out.blit_rect(im, used, Vector2i((canvas.x - used.size.x) / 2, canvas.y - used.size.y))
			out.save_png(to.path_join("foe_%s_%s.png" % [kind, pose]))
		n.free()
	quit()
