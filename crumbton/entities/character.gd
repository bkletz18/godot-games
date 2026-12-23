class_name Character
extends CharacterBody2D
## A person: picks the right drawing for the direction and speed they're moving.

var look: Array = Art.PEOPLE[0]
var extra := ""
## Used for sprite file names, like "player" for player.png
var who := ""
var facing := "down"

var _frames := {}
var _step := 0.0
var _sprite := Sprite2D.new()


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	_frames = Art.person(look, extra, who)
	_sprite.centered = false
	var first: Texture2D = _frames["down"][0]
	_sprite.offset = Vector2(-first.get_width() / 2, -first.get_height() + 1)
	add_child(_sprite)
	animate(Vector2.ZERO, 0.0)


func animate(motion: Vector2, delta: float) -> void:
	if motion.length() < 1.0:
		_step = 0.0
		_sprite.texture = _frames[facing][0]
		return
	if absf(motion.x) > absf(motion.y):
		facing = "right" if motion.x > 0.0 else "left"
	else:
		facing = "down" if motion.y > 0.0 else "up"
	_step += delta * motion.length() / 11.0
	_sprite.texture = _frames[facing][1 + int(_step) % 2]
