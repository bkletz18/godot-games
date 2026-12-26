extends SceneTree
## The land drawn by two versions of its shader, on the same frozen view: pictures to compare, and the time of a frame with nothing else in sight.
## godot --path . -s test/ground_ab.gd -- <folder> <res:// path of the other shader, in the folder view/>
func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var a := OS.get_cmdline_user_args()
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 20: await process_frame
	main._on_menu("solo", {"name": "T", "me": "D", "ceo": "mage", "seed": 5, "klass": "blade", "slot": 1})
	for i in 60: await process_frame
	var v = main.view
	var ground: ShaderMaterial = v.terrain.ground
	var now: Shader = ground.shader
	var other: Shader = load(a[1])
	main.process_mode = Node.PROCESS_MODE_DISABLED
	main.ui.visible = false
	for n in v.terrain.get_children():
		n.visible = n == v.terrain._land
	for what: Array in [["other", other], ["now", now], ["other", other], ["now", now]]:
		ground.shader = what[1]
		for i in 4: await process_frame
		var t := Time.get_ticks_usec()
		for i in 10: await process_frame
		print("GROUND %s %.0f ms" % [what[0], (Time.get_ticks_usec() - t) / 10000.0])
		root.get_texture().get_image().save_png("%s/%s.png" % [a[0], what[0]])
	quit()
