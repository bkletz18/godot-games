extends Node
## Six players side by side, each class twice, to see that every player's own colour shows and nothing else is dyed.
## xvfb-run -a godot --path . --resolution 1600x900 --fixed-fps 60 res://test/six_shots.tscn -- <folder>

func _ready() -> void:
	var main = load("res://main.tscn").instantiate()
	add_child(main)
	for i in 20:
		await get_tree().process_frame
	main._on_menu("solo", {"name": "Test", "me": "P1", "rivals": 0, "seed": 7, "klass": "blade", "practice": false, "slot": 3})
	for i in 20:
		await get_tree().process_frame
	for c in main.get_children():
		if c is CanvasLayer:
			c.visible = false
	var sim: Sim = main.session.sim
	var at := Vector2(328, 78)
	main.fighter.pos = at
	for i in 5:
		var pid := sim.add_player(1, "P%d" % (i + 2), "", ["gun", "blast", "blade", "gun", "blast"][i])
		var f := Fighter.new(pid, Sim.look(sim.state, pid))
		f.pos = at + Vector2([-4.0, -2.0, 2.0, 4.0, 6.0][i], 0.0)
		sim.state.fighters[pid] = f.to_net()
	for i in 60:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/six.png" % OS.get_cmdline_user_args()[0])
	get_tree().quit()
