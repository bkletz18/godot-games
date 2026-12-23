class_name RaidHero
extends Character
## You, during a break-in: quick, with a dash and three hearts.

const SPEED := 98.0
const DASH := 260.0

var raid: Raid
var hearts := 3
var toward := Vector2.UP

var _dash := 0.0
var _dash_wait := 0.0
var _safe := 0.0
var _push := Vector2.ZERO


func _init(of: Raid) -> void:
	raid = of
	who = "player"
	facing = "up"


func _ready() -> void:
	super()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(10, 6)
	shape.shape = rect
	shape.position = Vector2(0, -3)
	add_child(shape)


func safe() -> bool:
	return _safe > 0.0


func dash_ready() -> float:
	return 1.0 - clampf(_dash_wait / 1.1, 0.0, 1.0)


func hurt(from: Vector2) -> void:
	if _safe > 0.0 or raid.over:
		return
	hearts -= 1
	_safe = 1.8
	_push = (position - from).normalized() * 230.0
	Sfx.play("no")
	raid.shake = 6.0
	if hearts <= 0:
		raid.end(false)


func _physics_process(delta: float) -> void:
	_safe -= delta
	_dash -= delta
	_dash_wait -= delta
	_push = _push.move_toward(Vector2.ZERO, 700.0 * delta)
	if raid.over:
		animate(Vector2.ZERO, delta)
		return
	var dir := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	if dir != Vector2.ZERO:
		toward = dir.normalized()
	if Input.is_action_just_pressed(&"dash") and _dash_wait <= 0.0:
		_dash = 0.15
		_dash_wait = 1.1
	velocity = (toward * DASH if _dash > 0.0 else dir * SPEED * (1.0 + Game.eco.stat("speed") * 0.5)) + _push
	move_and_slide()
	animate(velocity, delta)
	_sprite.modulate.a = 0.45 if _safe > 0.0 and int(Time.get_ticks_msec() / 90.0) % 2 else 1.0
