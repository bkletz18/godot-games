class_name PriceChart
extends Control
## A small line chart of recent prices. The dotted line is the normal price.

var good := "wheat"


func _init(g: String) -> void:
	good = g
	custom_minimum_size = Vector2(150, 52)


func _draw() -> void:
	var h: Array = Game.eco.history[good]
	var normal := Game.eco.normal_price(good)
	var top := normal * 1.1
	for v: float in h:
		top = maxf(top, v)
	draw_dashed_line(Vector2(0, _y(normal, top)), Vector2(size.x, _y(normal, top)), Style.LINE.darkened(0.15), 1.5, 4.0)
	if h.size() < 2:
		return
	var points := PackedVector2Array()
	for i in h.size():
		points.append(Vector2(size.x * i / (h.size() - 1.0), _y(h[i], top)))
	draw_polyline(points, Catalog.GOODS[good].color.darkened(0.15), 2.5, true)
	draw_circle(points[-1], 3.5, Catalog.GOODS[good].color.darkened(0.15))


func _y(value: float, top: float) -> float:
	return size.y - 4.0 - (size.y - 8.0) * value / top
