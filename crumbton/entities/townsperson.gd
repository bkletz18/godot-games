class_name Townsperson
extends Character
## Strolls along a pavement and stops at the market now and then.

const KINDS := 8

var _dir := 1.0
var _speed := 26.0
var _wait := 0.0


func _init(i: int) -> void:
	look = Art.PEOPLE[1 + i % (Art.PEOPLE.size() - 1)]
	who = "townsperson_%d" % (i % KINDS)
	position = Vector2(randf_range(300, 1000), [313.0, 381.0][i % 2] + randf_range(-2, 2))
	_dir = 1.0 if randf() < 0.5 else -1.0
	_speed = randf_range(20.0, 36.0)
	collision_layer = 0
	collision_mask = 0


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		animate(Vector2.ZERO, delta)
		return
	var motion := Vector2(_dir * _speed, 0.0)
	position += motion * delta
	animate(motion, delta)
	if position.x < 20.0 or position.x > _east_edge():
		_dir = 1.0 if position.x < 20.0 else -1.0
	elif randf() < delta * 0.12:
		_wait = randf_range(1.0, 5.0)
		_dir *= [1.0, -1.0].pick_random()


static func _east_edge() -> float:
	return (Town.SIZE.x if "east" in Game.eco.land else 1024) - 20.0
