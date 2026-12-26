extends SceneTree
## Films the hero's true body in its moves, one row of pictures each, to look for a weapon in the wrong place or a move that points the wrong way.
## xvfb-run -a godot --path . --resolution 480x360 --fixed-fps 60 -s test/bodies_film.gd -- <folder> [weapon] [moves, by commas]
## KLASS=blade (or gun, blast, engineer, mage, medic) puts on the outfit of that class.
## FORGED=bleed,burn shows abilities of the forge on what he holds.
## Every move is filmed facing right, towards the camera and away from it.
var view: WorldView


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var weapon := a[1] if a.size() > 1 else "sabre"
	var moves := (a[2] if a.size() > 2 else "idle,walk,run,swing1,swing2,swing3,heavy,spin,thrust,shoot,roll,guard,hurt,down").split(",")
	view = WorldView.new()
	root.add_child(view)
	await process_frame
	view.setup(World.new(7), 1)
	view.set_mode("play")
	view.zoom = float(OS.get_environment("ZOOM")) if OS.has_environment("ZOOM") else 0.7      # 0.25 to look at his hands
	var co := {"name": "Acme", "color": 0, "ceo": "mage", "machine": 1, "robots": false, "hone": {}, "cash": 0.0, "research": [], "weapon": weapon, "armor": "suit", "hq_level": 0, "policy": {}, "stock": {}, "chapter": 4, "feud": {}, "items": [], "item": 0, "gun_item": 0}
	for id in OS.get_environment("FORGED").split(",", false):      # as company.forged has it
		co.get_or_add("forged", {}).get_or_add(weapon, {})[id] = 3
		co.forged.get_or_add(OS.get_environment("GUN"), {})[id] = 3
	var net := {"x": 27.0, "y": 27.0, "dir": 0.0, "act": "idle", "act_t": 0.0, "hp": 100.0, "max": 100.0, "down": false, "weapon": weapon, "gun": OS.get_environment("GUN") if OS.has_environment("GUN") else "shotgun", "reload": 0.0, "klass": OS.get_environment("KLASS")}
	var state := {"t": 0.0, "seed": 7, "anger": 0.0, "companies": {1: co}, "claims": {}, "left": {}, "builds": {}, "foes": {}, "shots": [], "zones": [], "fighters": {}, "boss": 0}
	var step := func(dt: float) -> void:
		view.set_local_fighter(net)
		view.show_state(state, dt)
	for i in 60:
		step.call(0.05)
	for move in moves:
		var sheet := Image.create_empty(240 * 8, 220 * 3, false, Image.FORMAT_RGB8)
		var long: float = {"idle": 1.7, "walk": 0.9, "run": 0.6, "shoot": 0.3, "roll": Fighter.ROLL, "guard": 0.6, "hurt": Fighter.HURT_TIME, "down": 1.6, "beam": 0.9, "gun": 0.9}.get(move, 0.0)
		if long == 0.0:
			long = view._swing(move, weapon).end
		for row in 3:
			net.dir = [0.0, PI * 0.45, -PI * 0.45][row]
			net.act = "idle"
			net.hand = "blade"
			net.act_t = 0.0
			net.x = 27.0
			net.y = 27.0
			for i in 20:
				step.call(0.05)
			net.act = "walk" if move in ["run", "gun"] else move
			net.hand = "gun" if move in ["gun", "beam"] else "blade"
			var was := -1
			var n := int(long * 60.0)
			for i in n:
				net.act_t = i / 60.0
				var go: Vector2 = Vector2.from_angle(net.dir) * {"walk": 4.0, "gun": 3.0, "run": 9.0, "roll": 6.0}.get(move, 0.0) / 60.0
				net.x += go.x
				net.y += go.y
				step.call(1.0 / 60.0)
				if i * 8 / n != was:
					was = i * 8 / n
					await process_frame
					await RenderingServer.frame_post_draw
					var im := root.get_texture().get_image()
					im.convert(Image.FORMAT_RGB8)
					var at := view.world_to_screen(Vector2(net.x, net.y), 1.0) / root.get_visible_rect().size * Vector2(im.get_size())
					sheet.blit_rect(im, Rect2i(int(at.x) - 120, int(at.y) - 110, 240, 220), Vector2i(was * 240, row * 220))
		sheet.save_png("%s/%s.png" % [a[0], move])
		print(move)
	quit()
