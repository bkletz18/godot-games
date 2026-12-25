extends Node
## Plays the real game with a controller made of events (ui/pad.gd): title, walking, aiming, fighting, the order wheel, menus, building, and back to the mouse.
## xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1280x720 --fixed-fps 60 res://test/pad.tscn -- <folder>

var main: Node
var ui: UiRoot
var pad: Control
var out := ""
var bad := 0


func ok(yes: bool, what: String) -> void:
	print(("ok   " if yes else "FAIL ") + what)
	bad += 0 if yes else 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func press(b: int, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b as JoyButton
	e.pressed = down
	Input.parse_input_event(e)


func tap(b: int, hold := 3) -> void:
	press(b, true)
	await frames(hold)
	press(b, false)
	await frames(3)


func axis(a: int, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = a as JoyAxis
	e.axis_value = v
	Input.parse_input_event(e)


func stick(right: bool, v: Vector2) -> void:
	axis(JOY_AXIS_RIGHT_X if right else JOY_AXIS_LEFT_X, v.x)
	axis(JOY_AXIS_RIGHT_Y if right else JOY_AXIS_LEFT_Y, v.y)


## Moves the pointer with the left stick until it is on this spot.
func point(at: Vector2) -> void:
	for i in 400:
		var d: Vector2 = at - pad._at
		if d.length() < 5.0:
			break
		stick(false, d.normalized() * clampf(d.length() / 160.0, 0.4, 1.0))
		await frames(1)
	stick(false, Vector2.ZERO)
	await frames(3)


func shot(name_: String) -> void:
	if out != "":
		get_viewport().disable_3d = false
		await frames(3)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join(name_ + ".png"))
		get_viewport().disable_3d = true


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else ""
	get_tree().create_timer(100.0).timeout.connect(func() -> void:
		print("FAIL ran out of time")
		get_tree().quit(2))
	main = load("res://main.tscn").instantiate()
	add_child(main)
	get_viewport().disable_3d = true      # only the pictures need the world drawn
	await frames(10)
	ui = main.ui
	pad = main.pad
	ok(not pad.on and UiSkin.key("attack") == "Left click", "it starts with the mouse")
	stick(false, Vector2(0.1, 0.05))
	await frames(3)
	ok(not pad.on, "a stick that drifts a little doesn't take over")
	stick(false, Vector2(0, 1))
	await frames(3)
	stick(false, Vector2.ZERO)
	ok(pad.on and UiSkin.key("attack") == "RT" and pad._mode == pad.MENU, "a moved stick does, and the title is a menu")
	await point(Vector2(300, 400))
	ok(get_viewport().get_mouse_position().distance_to(Vector2(300, 400)) < 8.0, "the pointer goes where the stick sends it (%s)" % get_viewport().get_mouse_position())
	main._on_menu("solo", {"name": "Pad Ltd", "ceo": "engineer", "klass": "blade", "seed": 7})
	await frames(60)
	var sim: Sim = main.session.sim
	sim.command(main.session.my_pid, "guide", {"skip": true})
	sim.state["work"] = {"offer": [], "pick": "none", "family": "gun", "paid": false}
	ui._cards._hide()
	ui._cards._queue.clear()
	await frames(20)
	ok(pad.mode() == pad.FIGHT, "in the game it fights (%d)" % pad.mode())
	await _walk()
	await _fight(sim)
	await _wheel(sim)
	await _menus()
	await _build(sim)
	# back to the mouse
	await frames(45)
	var m := InputEventMouseMotion.new()
	m.position = Vector2(200, 660)
	m.relative = Vector2(20, 0)
	Input.parse_input_event(m)
	await frames(4)
	ok(not pad.on and UiSkin.key("attack") == "Left click" and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "a moved mouse takes over again %s" % [[pad.on, pad._away, UiSkin.key("attack"), Input.mouse_mode, pad._sent, get_viewport().get_mouse_position()]])
	print("problems: %d" % bad)
	main.session.sim = null
	get_tree().quit(1 if bad > 0 else 0)


func _walk() -> void:
	var f: Fighter = main.fighter
	for way: Vector2 in [Vector2.DOWN, Vector2.UP, Vector2.RIGHT, Vector2.LEFT]:
		var was: Vector2 = main.view.world_to_screen(f.pos)
		var from := f.pos
		stick(false, way)
		await frames(14)
		var gone: Vector2 = main.view.world_to_screen(f.pos) - main.view.world_to_screen(from)
		stick(false, Vector2.ZERO)
		await frames(12)
		ok(gone.length() > 4.0 and gone.normalized().dot(way) > 0.85, "the left stick walks %s (%s px)" % [way, gone.round()])
	stick(false, Vector2(0.45, 0))
	await frames(3)
	ok(pad.move.length() > 0.2 and pad.move.length() < 0.5, "half a stick is half a step (%.2f)" % pad.move.length())
	stick(false, Vector2.ZERO)


func _fight(sim: Sim) -> void:
	var f: Fighter = main.fighter
	stick(true, Vector2(1, 0))
	await frames(30)
	var me: Vector2 = main.view.world_to_screen(f.pos)
	var to: Vector2 = get_viewport().get_mouse_position() - me
	ok(to.normalized().dot(Vector2.RIGHT) > 0.98, "the right stick aims (%s)" % to.round())
	stick(true, Vector2(-1, 0))
	await frames(1)
	var turned := absf(angle_difference(0.0, pad._angle))
	ok(turned < 1.2, "the aim turns, it doesn't jump (%.2f after a frame)" % turned)
	await frames(30)
	ok(absf(angle_difference(PI, pad._angle)) < 0.05, "and gets there")
	await shot("pad_1_aim")
	stick(true, Vector2.ZERO)
	var seen := {}
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	for i in 12:
		await frames(1)
		seen[f.act] = true
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	ok(seen.keys().any(func(a: String) -> bool: return a.begins_with("swing") or a == "windup" or a == "light"), "the right trigger strikes %s" % [seen.keys()])
	await frames(50)
	press(JOY_BUTTON_LEFT_SHOULDER, true)
	await frames(8)
	ok(f.act == "guard" or f.act == "parry", "LB guards (%s)" % f.act)
	press(JOY_BUTTON_LEFT_SHOULDER, false)
	await frames(20)
	stick(false, Vector2(1, 0))
	await frames(2)
	press(JOY_BUTTON_A, true)
	await frames(4)
	ok(f.act == "roll", "A rolls (%s)" % f.act)
	press(JOY_BUTTON_A, false)
	stick(false, Vector2.ZERO)
	await frames(50)
	# held through the left trigger: letting go ends what it began
	axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await frames(3)
	ok(Input.is_action_pressed("draw") and not Input.is_action_pressed("attack"), "both triggers draw")
	axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await frames(2)
	ok(Input.is_action_pressed("draw"), "and go on when the left one is let go")
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await frames(2)
	ok(not Input.is_action_pressed("draw"), "until the right one is")
	await frames(40)
	# the lock
	sim.need_foes()
	var left: int = sim.foes.spawn("bulwark", f.pos + Vector2(-6, 0), 0)
	var right: int = sim.foes.spawn("bulwark", f.pos + Vector2(6, 0), 0)
	for fid: int in [left, right]:
		sim.state.foes[fid]["still"] = true
	await frames(5)
	stick(true, Vector2(1, 0))
	await frames(30)
	stick(true, Vector2.ZERO)
	await frames(2)
	await tap(JOY_BUTTON_RIGHT_STICK)
	ok(main._lock in [left, right], "R3 locks on")
	var was: int = main._lock
	await frames(5)
	stick(true, Vector2(0, 1))
	await frames(4)
	stick(true, Vector2.ZERO)
	await frames(4)
	ok(main._lock != was and main._lock != 0, "a flick picks the next one")
	await tap(JOY_BUTTON_RIGHT_STICK)
	ok(main._lock == 0, "R3 lets go")
	for fid: int in [left, right]:
		sim.state.foes.erase(fid)
	var pings: Array = []
	var hear := func(list: Array) -> void: pings.append_array(list.filter(func(e: Dictionary) -> bool: return e.get("kind", "") == "ping"))
	main.session.events.connect(hear)
	await tap(JOY_BUTTON_DPAD_UP)
	await frames(5)
	main.session.events.disconnect(hear)
	ok(pings.size() == 1 and Vector2(pings[0].at).distance_to(f.pos) < 14.0, "D-pad up pings where you aim")


func _wheel(sim: Sim) -> void:
	var c: Dictionary = sim.state.companies[main.session.my_cid]
	c.orders.supply = true
	press(JOY_BUTTON_DPAD_LEFT, true)
	await frames(8)
	ok(ui.wheel_open(), "D-pad left opens the orders")
	stick(true, Vector2(0, -1))
	await frames(5)
	ok(ui._wheel.hot == 0, "the right stick picks one (%d)" % ui._wheel.hot)
	await shot("pad_2_wheel")
	press(JOY_BUTTON_DPAD_LEFT, false)
	await frames(6)
	stick(true, Vector2.ZERO)
	ok(not ui.wheel_open() and c.orders.supply == false, "letting go gives the order")


func _menus() -> void:
	await tap(JOY_BUTTON_START)
	ok(ui._menu.visible and pad.mode() == pad.MENU, "Start opens the menu")
	await shot("pad_3_menu")
	await tap(JOY_BUTTON_B)
	ok(not ui._menu.visible, "B goes back")
	await frames(10)
	ok(main.fighter.flasks == 3 or not Input.is_action_pressed("flask"), "and doesn't drink")
	await tap(JOY_BUTTON_DPAD_RIGHT)
	ok(ui._map.visible, "D-pad right opens the map")
	await tap(JOY_BUTTON_DPAD_RIGHT)
	ok(not ui._map.visible, "and shuts it")


func _build(sim: Sim) -> void:
	sim.state.companies[main.session.my_cid].cash = 50000.0
	await tap(JOY_BUTTON_BACK)
	await frames(10)
	ok(ui.is_building() and pad.mode() == pad.MENU, "Back opens the build menu")
	ui.pick_build("generator") if ui.has_method("pick_build") else ui.build_picked.emit("generator")
	ui.picked = "generator"
	await frames(10)
	ok(pad.mode() == pad.BUILD, "with a building in hand the right stick places it")
	var from: Vector2 = main.fighter.pos
	stick(false, Vector2(0, 1))
	await frames(15)
	stick(false, Vector2.ZERO)
	ok(main.fighter.pos.distance_to(from) > 0.5, "and you can walk")
	var was: Vector2 = pad._at
	stick(true, Vector2(0, 1))
	await frames(12)
	stick(true, Vector2.ZERO)
	await frames(2)
	ok(pad._at.distance_to(was) > 20.0, "the pointer moves")
	await shot("pad_4_build")
	# somewhere it fits: the test knows the spot, the stick goes there
	var n: int = sim.state.builds.size()
	var home := Vector2i((main._home() / Defs.CELL).floor())
	for r in range(2, 16):
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				if sim.state.builds.size() == n and Checks.can_build(sim.state, main.world, main.session.my_cid, "generator", home.x + x, home.y + y) == "":
					var px: Vector2 = main.view.world_to_screen(Vector2(home.x + x + 1, home.y + y + 1) * Defs.CELL)
					if not Rect2(100, 120, 700, 420).has_point(px):
						continue
					for i in 200:
						px = main.view.world_to_screen(Vector2(home.x + x + 1, home.y + y + 1) * Defs.CELL)
						var d: Vector2 = px - pad._at
						if d.length() < 6.0:
							break
						stick(true, d.normalized() * clampf(d.length() / 160.0, 0.4, 1.0))
						await frames(1)
					stick(true, Vector2.ZERO)
					await frames(20)
					await tap(JOY_BUTTON_A)
					await frames(6)
	ok(sim.state.builds.size() == n + 1, "A builds it")
	await tap(JOY_BUTTON_B)
	await tap(JOY_BUTTON_B)
	await frames(5)
	ok(not ui.is_building() and pad.mode() == pad.FIGHT, "B puts it away")
