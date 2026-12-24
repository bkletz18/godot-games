extends Node
## Films real play with real key presses. godot --path . --resolution 1280x720 --write-movie out.avi --fixed-fps 60 res://test/film.tscn
var main


func wait(t: float) -> void:
	for i in roundi(t * 60.0):
		await get_tree().process_frame


func press(a: String, on: bool = true) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = on
	Input.parse_input_event(e)


func tap(a: String, after: float, hold: float = 0.08) -> void:
	press(a)
	await wait(hold)
	press(a, false)
	await wait(maxf(0.0, after - hold))


func aim(at: Vector2) -> void:
	var q: Vector2 = main.view.world_to_screen(at, 0.5)
	var m := InputEventMouseMotion.new()
	m.position = q
	m.global_position = q
	Input.parse_input_event(m)
	get_viewport().warp_mouse(q)


func arm(id: String) -> void:
	main.session.state.companies[main.session.my_cid].weapon = id
	await wait(0.25)


func _ready() -> void:
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await wait(0.4)
	var S = main.session
	main._on_menu("solo", {"name": "Bletz Holdings", "ceo": "engineer", "rivals": 0})
	await wait(0.4)
	print("HELD ", S.state.companies[S.my_cid].weapon)
	main.view.zoom = 0.7
	S.state.companies[S.my_cid].weapon = "sabre"
	var P = main.fighter
	aim(P.pos + Vector2(6, 0))
	await wait(0.8)
	print("START ", Engine.get_process_frames())
	press("move_left")
	await wait(0.9)
	press("move_left", false)
	press("move_right")
	await wait(1.1)
	await tap("roll", 0.62)
	press("move_right", false)
	aim(P.pos + Vector2(6, 0))
	await wait(0.5)
	var fid: int = S.sim.foes.spawn("bulwark", P.pos + Vector2(3.0, 0.2), 0)
	S.state.foes[fid].hp = 900.0
	S.state.foes[fid].max = 900.0
	await wait(0.5)
	var face := func() -> void:                   # at the creature, which is set back a step to the right
		if S.state.foes.has(fid):
			var f: Dictionary = S.state.foes[fid]
			f.hp = 900.0
			f.x = P.pos.x + 2.6
			f.y = P.pos.y + 0.2
			aim(Vector2(f.x, f.y))
	for i in 2:
		face.call()
		await tap("attack", 0.37)
		face.call()
		await tap("attack", 0.37)
		face.call()
		await tap("attack", 0.85)
		P.hp = P.max_hp
		P.stamina = P.max_stamina
	face.call()
	await tap("attack", 1.3, 1.0)                 # held: the heavy blow
	P.hp = P.max_hp
	P.stamina = P.max_stamina
	for id: String in ["hammer", "spear", "glaive"]:
		await arm(id)
		face.call()
		await tap("attack", 0.5)
		face.call()
		await tap("attack", 0.8)
		P.stamina = P.max_stamina
		face.call()
		await tap("attack", 1.5, 1.0)
		P.hp = P.max_hp
		P.stamina = P.max_stamina
	press("guard")
	await wait(0.6)
	press("guard", false)
	print("END ", Engine.get_process_frames())
	get_tree().quit()
