extends "res://test/ui_look.gd"
## Films the HUD and the menus moving: a boss fight, then menus being opened, hovered and picked. 20 pictures a second.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1280x720 --fixed-fps 60 res://test/ui_clip.tscn -- <folder> clip <fight|bars|menu>
## then ffmpeg -framerate 20 -i <folder>/%04d.jpg clip.mp4

var n := 0
var mouse := Vector2(640, 420)
var hand: Control


func _ready() -> void:
	RenderingServer.render_loop_enabled = false      # needs --fixed-fps. Take it out if the game gets GPU particles
	super()


func title_pages() -> void:
	pass


func size_to(_id: String) -> void:
	tag = "clip"
	get_window().size = Vector2i(1280, 720)
	Settings.put("ui_scale", 1.0)
	ui.apply_scale()
	await frames(12)


## Three frames of play, one of them drawn and kept.
func roll(times := 1) -> void:
	for i in times:
		for k in 3:
			UiHud.film += 1.0 / 60.0
			if k == 2:
				RenderingServer.render_loop_enabled = true
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		n += 1
		get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [out, n], 0.93)


func glide(to: Vector2, steps := 7) -> void:
	var from := mouse
	for i in steps:
		mouse = from.lerp(to, smoothstep(0.0, 1.0, float(i + 1) / steps))
		var mv := InputEventMouseMotion.new()
		mv.position = mouse
		mv.global_position = mouse
		get_viewport().push_input(mv, true)
		hand.position = mouse
		await roll()


func tap() -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = mouse
		e.global_position = mouse
		e.pressed = down
		get_viewport().push_input(e, true)
		await roll()


func tab_buttons(p: UiPanel) -> Array:
	return p.pinned.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return b.has_meta("tab") and not b.has_meta("page"))


func on(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


func game_pages() -> void:
	RenderingServer.render_loop_enabled = false
	UiHud.film = Time.get_ticks_msec() / 1000.0
	var c: Dictionary = st.companies[cid]
	var p: Dictionary = st.players[pid]
	st.guide_done = true
	c.cash = 27102.0
	c.steady = 1198.0
	c.level = 3
	c.points = 3
	p.kit = ["edge", "guard"]
	c.stock.merge({"steel": 40, "fuel": 3, "shell": 12, "ration": 9, "ammo": 48}, true)
	fake("refinery", home + Vector2i(5, 0), {"make": "steel"})
	fake("factory", home + Vector2i(5, 3), {"make": "shell"})
	hud.fresh()
	ui.goals.hidden = true
	net.down = false
	net.x = float(home.x * Defs.CELL) + 3.0
	net.y = float(home.y * Defs.CELL) + 9.0
	ui.show_fighter(net)
	main._prompt.visible = false
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	hand = Control.new()
	hand.draw.connect(func() -> void:
		var a := PackedVector2Array([Vector2(0, 0), Vector2(0, 19), Vector2(5, 15), Vector2(9, 23), Vector2(12, 21), Vector2(9, 14), Vector2(15, 14)])
		hand.draw_colored_polygon(a, Color("fff1d6"))
		a.append(a[0])
		hand.draw_polyline(a, Color.BLACK, 1.5))
	hand.position = mouse
	layer.add_child(hand)
	await frames(20)
	ui._cards.visible = false
	while ui.right_click():
		pass
	await frames(40)
	ui._cards.visible = false
	var what := OS.get_cmdline_user_args()[2]
	if what == "bars":                    # the other HUD: spiked bars at the left
		Settings.put("hud_orbs", false)
	n = int(OS.get_cmdline_user_args()[3]) if OS.get_cmdline_user_args().size() > 3 else 0      # the number of the first picture
	if what in ["fight", "bars"]:
		await fight()
	else:
		await menus()


func fight() -> void:
	hand.visible = false
	var fid := 0
	for f: int in st.foes:
		if st.foes[f].get("kind", "") == "warden":
			fid = f
	st.boss = fid
	st.foes[fid].act = "idle"
	siege({"dealt": {"blade": 310.0, "gun": 120.0}, "hp_part": 0.83})
	net.x = lair.x + 6.0
	net.y = lair.y + 9.0
	net.ult = 72.0
	ui.show_fighter(net)
	await frames(30)
	hud._intro = {}
	await roll(8)
	var f: Dictionary = st.foes[fid]
	for i in 72:
		if i in [6, 14, 22, 40, 48, 56]:
			f.hp = float(f.hp) - float(f.max) * 0.045
		if i in [18, 52]:
			net.hp = float(net.hp) - 34.0
		if i in [10, 30]:
			net.mana = float(net.mana) - 38.0
		if i == 44:
			st.siege.stage = 1
			st.siege.hard = "blade"
		net.sta = 55.0 + 40.0 * cos(i * 0.22)
		net.mana = minf(float(net.mana) + 0.4, 100.0)
		net.ult = minf(72.0 + i * 0.6, 100.0)
		ui.show_fighter(net)
		await roll()


func menus() -> void:
	await roll(4)
	await glide(on(ui._nav_btns["build"]), 9)
	await glide(on(ui._nav_btns["company"]), 5)
	await tap()
	await roll(8)
	var co: UiPanel = ui._panels["company"]
	await glide(on(tab_buttons(co)[1]))
	await tap()
	await roll(5)
	await glide(on(pages_of(co)[1]))
	await tap()
	await roll(9)
	if OS.get_cmdline_user_args()[2] == "menu":
		return
	await glide(on(ui._nav_btns["market"]), 8)
	await tap()
	await roll(9)
	await glide(on(ui._nav_btns["character"]), 5)
	await tap()
	await roll(6)
	var gear: UiPanel = ui._panels["gear"]
	await glide(on(pages_of(gear)[1]))
	await tap()
	await roll(5)
	await glide(on(tab_buttons(gear)[1]))
	await tap()
	await roll(5)
	await glide(on(pages_of(gear)[2]))
	await tap()
	await roll(12)
	ui.right_click()
	await roll(8)
