extends Node
## The Warden's third stage as the player sees it, with the HUD: from the arena, at the foot of a ramp, at an anchor, and the big map.
## godot --path . --resolution 1600x900 --fixed-fps 60 res://test/anchor_shots.tscn -- <folder> [which, like 0,3]
var main: Node


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://"
	main = load("res://main.tscn").instantiate()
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
	var sim: Sim = main.session.sim
	var lair := World.lair("hills")
	sim.command(1, "guide", {"skip": true})
	main.fighter.pos = lair + Vector2(0, 9)
	for i in 40:
		await get_tree().process_frame
	Sim.Files.open(sim)
	print("start: ", sim.command(1, "siege", {"do": "start"}))
	sim.state.siege.stage = 2
	sim.state.siege.hard = "blade"
	SimSiege._raise(sim)
	var top: Vector2 = World.anchor_spots()[0]
	var places := [lair + Vector2(3, 8), lair + Vector2(0, -16), top + Vector2(-1, 6), lair + Vector2(18, 1), lair + Vector2(2, 18), lair + Vector2(3, 8)]
	for i in places.size():
		if args.size() > 1 and str(i) not in args[1].split(","):
			continue
		main.fighter.pos = places[i]
		main.fighter.hp = main.fighter.max_hp
		get_viewport().disable_3d = true
		for k in 60:
			main.fighter.pos = places[i]
			main.fighter.hp = main.fighter.max_hp
			await get_tree().process_frame
		if i == 5:
			main.ui.open("map")
			for k in 30:
				await get_tree().process_frame
		get_viewport().disable_3d = false
		for k in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/stage3_%d.png" % [out, i])
		print("shot ", i)
	get_tree().quit()
