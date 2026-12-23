class_name PointGlow
extends Sprite2D
## A soft light that only shows after dark.

static var _texture: Texture2D

var strength := 1.0


func _init(color := Color("ffcf7d"), size := 80, at := Vector2.ZERO) -> void:
	if _texture == null:
		_texture = Art.glow(64)
	texture = _texture
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	modulate = color
	position = at
	scale = Vector2.ONE * size / 64.0
