extends Node
## Close stills of the true bodies on the Warden's floor, as the game draws them, to compare their surface before and after a change.
## xvfb-run -a godot --path . --resolution 2560x1440 --fixed-fps 60 res://test/body_shots.tscn -- <folder> [points a metre, 0 smooth]
## Writes one picture; four more of the hero in steps of a third of a point, to see whether the squares swim.

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var main = load("res://main.tscn").instantiate()
	add_child(main)
	Settings._all.quality = "high"
	Settings.changes += 1
	get_viewport().disable_3d = true
	for i in 20:
		await get_tree().process_frame
	seed(1)
	main._on_menu("solo", {"name": "Test", "ceo": "engineer", "rivals": 0, "seed": 7})
	for i in 20:
		await get_tree().process_frame
	for c in main.get_children():
		if c is CanvasLayer:
			c.visible = false
	main.fighter.pos = Vector2(328, 78)
	var S = main.session
	S.sim.foes.spawn("brute", main.fighter.pos + Vector2(4.5, -1.0), 0)
	S.sim.foes.spawn("crawler", main.fighter.pos + Vector2(-4.0, 0.5), 0)
	for i in 50:
		await get_tree().process_frame
	if a.size() > 1:
		for m in main.view.find_children("*", "MeshInstance3D", true, false):
			var mat = m.material_override
			if mat is ShaderMaterial and mat.shader and mat.shader.resource_path.ends_with("body.gdshader"):
				mat.set_shader_parameter("points", float(a[1]))
	get_viewport().disable_3d = false
	for i in 5:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%d.png" % [a[0], i])
		main.fighter.pos.x += 0.01
	get_tree().quit()
