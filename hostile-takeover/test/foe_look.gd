extends SceneTree
## Several creatures close up beside each other, standing, walking and striking, from both sides. ZOOM=0.5 is how near.
## xvfb-run -a -s "-screen 0 1400x800x24" godot --path . --rendering-method forward_plus --rendering-driver vulkan --resolution 1280x720 --fixed-fps 60 -s test/foe_look.gd -- <picture.png> bulwark,needler,spitter,stalker
var view: WorldView
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	view = WorldView.new(); root.add_child(view)
	await process_frame
	view.setup(World.new(7), 1); view.set_mode("play")
	view.zoom = float(OS.get_environment("ZOOM")) if OS.has_environment("ZOOM") else 0.5
	var kinds := a[1].split(",")
	var foes := {}
	var sheet: Image
	for step in 2:
		foes.clear()
		var id := 1
		for i in kinds.size():
			for j in 3:
				var k: String = kinds[i]
				var d: Dictionary = Attacks.FOES[k]
				var at := Vector2(22.0 + i * 3.6, 24.4 + j * 3.4)
				var f := {"kind": k, "x": at.x, "y": at.y, "dir": [0.6, 2.4, 0.1][j] + step * PI, "hp": float(d.hp), "max": float(d.hp), "posture": 0.0, "cid": 0, "act": ["idle", "walk", "attack"][j], "act_t": 0.3, "atk": {}, "stag": 0.0, "slow": 0.0, "phase": 1, "elite": 0, "traits": []}
				if j == 2:
					f.atk = Attacks.make(d.moves[-1], at, f.dir, 1); f.act_t = f.atk.windup * 0.9
				foes[id] = f; id += 1
		var co := {"name": "Acme", "color": 0, "ceo": "mage", "machine": 1, "robots": false, "cash": 0.0, "research": [], "weapon": "sabre", "armor": "suit", "hq_level": 0, "policy": {}, "stock": {}, "chapter": 4, "feud": {}, "items": [], "item": 0, "gun_item": 0}
		var state := {"t": 1.0, "seed": 7, "anger": 20.0, "companies": {1: co}, "claims": {}, "left": {}, "builds": {}, "foes": foes, "shots": [], "zones": [], "fighters": {}, "boss": 0}
		RenderingServer.render_loop_enabled = false
		for i in 30:
			for f: Dictionary in foes.values():
				if f.act == "walk": f.x += cos(f.dir) * 0.02; f.y += sin(f.dir) * 0.02
			state.t += 1.0 / 60.0
			view.set_local_fighter({"x": 27.4, "y": 28.0, "dir": 0.0, "hp": 100.0, "max": 100.0, "sta": 100.0, "mana": 100.0, "flasks": 3, "act": "idle", "act_t": 0.2, "combo": 0, "down": false, "weapon": "sabre", "armor": "suit"})
			view.show_state(state, 1.0 / 60.0)
			if i > 26: RenderingServer.render_loop_enabled = true
			await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
		if sheet == null: sheet = Image.create_empty(im.get_width(), im.get_height() * 2, false, Image.FORMAT_RGB8)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(0, step * im.get_height()))
	sheet.save_png(a[0])
	quit()
