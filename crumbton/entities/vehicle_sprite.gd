class_name VehicleSprite
extends Node2D
## Shows a Vehicle on the road.

var kind: String
var headlight := PointGlow.new(Color("ffe2a0"), 90)

var _body := Sprite2D.new()
var _load := Sprite2D.new()
var _icons := {}


func _init(which: String) -> void:
	kind = which
	_body.texture = Art.vehicle(kind)
	_body.offset = Vector2(0, -_body.texture.get_height() / 2 + 2)
	add_child(_body)
	for g in Economy.CROPS:
		_icons[g] = Art.good_icon(g)
	_load.offset = Vector2(0, -20)
	add_child(_load)
	_load.show_behind_parent = true


func _process(_delta: float) -> void:
	var v: Vehicle = Game.eco.truck if kind == "truck" else Game.eco.van
	visible = Game.eco.up[kind] > 0
	headlight.visible = visible and v.is_moving()
	if not visible:
		return
	# Drive on the right: eastbound uses the near lane. Parked vehicles pull in to the kerb.
	position.x = v.x
	var lane := 366.0 if v.facing > 0 else 341.0
	if not v.is_moving():
		lane = 338.0
	position.y = move_toward(position.y, lane, 1.4)
	_body.flip_h = v.facing < 0
	_body.position.y = -1.0 if v.is_moving() and int(Time.get_ticks_msec() / 140.0) % 2 else 0.0
	headlight.position = position + Vector2(v.facing * 48, -8)
	_load.visible = kind == "truck" and v.load_size() > 0
	if _load.visible:
		for g in Economy.CROPS:
			if v.cargo.get(g, 0) + v.for_bakery.get(g, 0) > 0:
				_load.texture = _icons[g]
		_load.position = Vector2(-14 * v.facing, -4)
