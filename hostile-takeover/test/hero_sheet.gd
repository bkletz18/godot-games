extends SceneTree
## The hero in every move in the real view, a strip of moments per move. Run like view_shot.gd: -s test/hero_sheet.gd -- <out.png> <weapon> <dir> <act>[,act...]
var view: WorldView
var a: PackedStringArray


func _initialize() -> void:
	a = OS.get_cmdline_user_args()
	view = WorldView.new()
	root.add_child(view)
	await process_frame
	view.setup(World.new(7), 1)
	view.terrain.hide() if "--bare" in a else null
	var acts := a[3].split(",")
	var cols := 10
	var out := Image.create_empty(cols * 190, acts.size() * 200, false, Image.FORMAT_RGB8)
	var co := {"name": "Acme", "color": int(OS.get_environment("LOOK")), "ceo": "mage", "machine": 1, "robots": false, "hone": {}, "cash": 0.0, "research": [], "weapon": a[1], "armor": "suit", "hq_level": 0, "policy": {}, "stock": {}, "chapter": 4, "feud": {}, "items": [], "item": 0, "gun_item": 0}
	var state := {"t": 0.0, "seed": 7, "anger": 20.0, "companies": {1: co}, "claims": {}, "left": {}, "builds": {}, "foes": {}, "shots": [], "zones": [], "fighters": {}, "boss": 0}
	var net := {"x": 27.0, "y": 27.5, "dir": float(a[2]), "hp": 100.0, "max": 100.0, "sta": 100.0, "mana": 100.0, "flasks": 3, "act": "idle", "act_t": 0.0, "combo": 0, "down": false, "weapon": a[1], "armor": "suit"}
	view.set_mode("play")
	for r in acts.size():
		var act := acts[r]
		var run := act == "run"
		var s: Dictionary = Fighter.swing_of(act, a[1]) if Fighter.SWINGS.has(act) else {}
		var end: float = minf(s.end, 1.6) if s else {"roll": 0.55, "cast": 0.42, "hurt": 0.42, "broken": 1.3, "down": 1.6, "flask": 1.0, "run": 0.5, "walk": 0.6}.get(act, 1.0)
		for i in 12:                                # settle
			net.merge({"act": "idle", "act_t": 0.2, "down": false, "x": 27.0, "y": 27.5}, true)
			await _tick(state, net)
		var steps := ceili(end * 60.0)
		var shot := 0
		for i in steps + 1:
			net.act = "walk" if run else act
			net.act_t = i / 60.0
			net.down = act == "down"
			if run or act == "walk":
				net.x += (9.2 if run else 5.6) / 60.0
			await _tick(state, net)
			# more pictures around the strike
			var due: float = (s.w - 0.08 + (shot - 1) * (s.a + 0.2) / 7.0 if shot > 0 and shot < 9 else (0.05 if shot == 0 else end - 0.02)) if s else shot * end / 9.6
			if shot < cols and i / 60.0 >= due:
				await RenderingServer.frame_post_draw
				var im := root.get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				if OS.has_environment("FULL") and shot == int(OS.get_environment("FULL")): im.save_png(a[0].get_basename() + "_full%d.png" % r)
				var p := view.world_to_screen(view.me_at, 0.95) * (float(im.get_width()) / view.get_viewport().get_visible_rect().size.x)
				out.blit_rect(im, Rect2i(Vector2i(p) - Vector2i(95, 110), Vector2i(188, 198)), Vector2i(shot * 190, r * 200))
				shot += 1
	out.save_png(a[0])
	quit()


func _tick(state: Dictionary, net: Dictionary) -> void:
	view.set_local_fighter(net)
	view.show_state(state, 1.0 / 60.0)
	await process_frame
