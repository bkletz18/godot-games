class_name Player
extends Character
## You.

signal focus_changed(target: Interactable)
signal worked_field
signal got_off

@export var walk_speed: float = 105.0
@export var bike_speed: float = 158.0
@export var tractor_speed: float = 122.0
@export var repeat_every: float = 0.13

var focus: Interactable
var indoors := false
var driving := false

var cam := Camera2D.new()

var _cooldown := 0.0
var _bike := Sprite2D.new()
var _machine := Sprite2D.new()


func _init() -> void:
	look = ["6b3c26", "d9604a", "3a4a66", "f0c49a"]
	extra = "pack"
	who = "player"


func _ready() -> void:
	super()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(10, 6)
	shape.shape = rect
	shape.position = Vector2(0, -3)
	add_child(shape)
	_machine.visible = false
	add_child(_machine)
	_bike.texture = Art.bike()
	_bike.position = Vector2(0, -7)
	_bike.visible = false
	add_child(_bike)
	cam.position = Vector2(0, -12)
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = Town.SIZE.x
	cam.limit_bottom = Town.SIZE.y
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 9.0
	add_child(cam)
	Game.game_loaded.connect(cam.reset_smoothing, CONNECT_DEFERRED)


func drive(on: bool) -> void:
	if on == driving:
		return
	driving = on
	_machine.visible = on
	_sprite.visible = not on
	Game.resumed_at = Time.get_ticks_msec()
	if on:
		_machine.texture = Art.picture("combine" if Game.eco.up.tractor > 1 else "tractor")
		_machine.offset = Vector2(0, -_machine.texture.get_height() / 2.0 + 3)
		_bike.visible = false
	else:
		got_off.emit()


func _physics_process(delta: float) -> void:
	if driving:
		velocity = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down") * tractor_speed
		move_and_slide()
		if absf(velocity.x) > 5.0:
			_machine.flip_h = velocity.x < 0.0
		_machine.position.y = -1.0 if velocity.length() > 5.0 and int(Time.get_ticks_msec() / 90.0) % 2 else 0.0
		focus = null
		worked_field.emit()
		if Input.is_action_just_pressed(&"interact") and Time.get_ticks_msec() - Game.resumed_at > 200:
			drive(false)
		return
	var dir := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	var riding: bool = Game.eco.up.bike > 0
	var pace := 1.0 + Game.eco.stat("speed")
	if Game.eco.paths.has("%d,%d" % [floori(position.x / Economy.CELL), floori(position.y / Economy.CELL)]):
		pace += 0.15                  # paths are easier to walk on
	if indoors:
		riding = false
	velocity = dir * (bike_speed if riding else walk_speed) * pace
	move_and_slide()
	animate(velocity, delta)
	_bike.visible = riding and absf(velocity.x) > absf(velocity.y)
	_bike.flip_h = velocity.x < 0.0
	_find_focus()
	_use(delta)


func _find_focus() -> void:
	var best: Interactable = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group(&"interactables"):
		var spot := node as Interactable
		var d := position.distance_to(spot.position)
		if spot.steps_aside and spot.radius > 0.0:
			d += 10.0
		if d < spot.radius and d < best_d and (spot.prompt.call() != "" or not spot.contents.call().is_empty()):
			best = spot
			best_d = d
	if not is_instance_valid(focus) or best != focus:
		focus = best
		focus_changed.emit(focus)


func _use(delta: float) -> void:
	_cooldown -= delta
	if Time.get_ticks_msec() - Game.resumed_at < 150:
		return
	if focus and focus.look.is_valid() and Input.is_action_just_pressed(&"look"):
		focus.look.call()
		return
	if focus == null or _cooldown > 0.0:
		return
	var pressed := Input.is_action_just_pressed(&"interact")
	if pressed or (focus.repeats and Input.is_action_pressed(&"interact")):
		if focus.action.call():
			_cooldown = repeat_every
		elif not pressed:
			_cooldown = 0.5
