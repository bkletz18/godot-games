extends Node
## Pictures of the land from fixed places, to compare it before and after a change.
## godot --path . --resolution 1600x900 --fixed-fps 60 res://test/land_shots.tscn -- <folder> [quality] [which, like 1,3]
const PLACES := [Vector2(4, 1), Vector2(16, 3), Vector2(30, 14), Vector2(60, 40), Vector2(230, 40), Vector2(328, 78), Vector2(316, 66)]      # the first two from where he starts, the others on the map; the last two are the Warden's floor

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://"
	var main = load("res://main.tscn").instantiate()
	add_child(main)
	Settings._all.quality = args[1] if args.size() > 1 else "high"      # after main has read the settings: a computer without a graphics card starts on low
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
	var from: Vector2 = main.fighter.pos
	for i in PLACES.size():
		if args.size() > 2 and str(i) not in args[2].split(","):
			continue
		main.fighter.pos = PLACES[i] + (from if i < 2 else Vector2.ZERO)
		get_viewport().disable_3d = true                 # the camera and the pieces settle without being drawn
		for k in 50:
			await get_tree().process_frame
		get_viewport().disable_3d = false
		for k in 2:
			await get_tree().process_frame
		var t0 := Time.get_ticks_usec()
		for k in 8:
			await get_tree().process_frame
		print("%.0f ms a picture on this computer" % ((Time.get_ticks_usec() - t0) / 8000.0))
		await RenderingServer.frame_post_draw
		print("%d thousand triangles, %d draws" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		get_viewport().get_texture().get_image().save_png("%s/%d.png" % [out, i])
		print("moon shadow " if main.view._moon.shadow_enabled else "no moon shadow ", "shot ", i, " at ", main.fighter.pos)
	get_tree().quit()
