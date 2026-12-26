extends "res://test/specials_shots.gd"
## Pictures of the severance package in the real game: the Warden falls, the box lands, E opens it, the light climbs, the thing is yours.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 --fixed-fps 60 res://test/box_shots.tscn -- <folder> [tier 0..5, 5] [film]


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	var args := OS.get_cmdline_user_args().slice(1)
	var tier := int(args[0]) if args.size() > 0 else 5
	var film := "film" in args
	Session.folder = out + "/"
	main = load("res://main.tscn").instantiate()
	add_child(main)
	for i in 24: await get_tree().process_frame
	S = main.session
	main._on_menu("solo", {"name": "Bletz Holdings", "me": "Dana", "ceo": "engineer", "seed": 7, "klass": "blade"})
	for i in 30: await get_tree().process_frame
	P = main.fighter
	draw(false)
	S.state.guide_done = true
	S.sim.state.regions.hills.held = "ours"
	here = World.lair("hills") + Vector2(-1.0, 6.0)
	P.pos = here
	at = here + Vector2(3, -3)
	await empty()
	await wait(0.6)
	Sim.Box.drop(S.sim, here + Vector2(1.6, -2.2), "warden", [S.my_pid])
	if film:
		for i in 26:
			await frame(i)
	else:
		await wait(1.2)
		await shot("waits")
	press("use")
	await wait(0.07)
	press("use", false)
	var b: Dictionary = S.state.boxes.values()[0]
	var g: Dictionary = b["for"][S.my_pid]
	print("opened with the key: ", g)
	g.tier = tier                          # the picture's tier, whatever was drawn
	g.id = Boons.BOX.keys().filter(func(id: String) -> bool: return Boons.BOX[id].tier == tier)[0]
	if film:
		for i in range(26, 26 + 150):
			await frame(i)
		get_tree().quit()
		return
	for t: Array in [[0.9, "climb_1"], [1.3, "climb_2"], [1.1, "got"]]:
		await wait(t[0])
		await shot(t[1])
	print("mine: ", S.state.players[S.my_pid].get("boons"))
	for id: String in ["belt", "tooth", "eye"]:
		Boons.give(S.state.players[S.my_pid], "box", id, Boons.BOX[id].tier)
	main.ui.open("gear", "kit")
	await wait(0.8)
	await shot("page")
	for n: Node in main.ui.find_children("*", "ScrollContainer", true, false):
		n.scroll_vertical = 9999
	await wait(0.3)
	await shot("page_list")
	get_tree().quit()


func frame(i: int) -> void:
	await wait(1.0 / 30.0)
	draw(true)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/f%04d.jpg" % [out, i], 0.9)
	RenderingServer.render_loop_enabled = false
