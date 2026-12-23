class_name PlanLayer
extends Node2D
## What you see over the town while planning: land you don't own, the ghost of what you're placing, and the selection.

const GOOD := Color(0.45, 1.0, 0.6)
const BAD := Color(1.0, 0.4, 0.35)

var active := false
var ghost: Texture2D
var ghost_at := Vector2.ZERO
var ghost_size := Vector2.ZERO
var ghost_ok := false
var brush := Rect2()                     # the path square under the mouse
var brush_ok := false
var chosen := Rect2()
var farming := false                     # showing which crop goes on each plot
var plots_lit: Array = []                # the plots under the brush
var _crop_icons := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 20


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	for piece in Economy.LAND:
		if piece.id in Game.eco.land:
			continue
		var r: Rect2 = piece.area
		draw_rect(r, Color(0.09, 0.14, 0.16, 0.5))
		var x := 0.0
		while x < r.size.x:
			draw_rect(Rect2(r.position + Vector2(x, 0), Vector2(8, 2)), Color("f7e8c9b0"))
			x += 16.0
		var y := 0.0
		while y < r.size.y:
			draw_rect(Rect2(r.position + Vector2(0, y), Vector2(2, 8)), Color("f7e8c9b0"))
			y += 16.0
	if not active:
		return
	if ghost or brush.has_area():
		for clear in Economy.KEEP_CLEAR:
			draw_rect(clear, Color(0.9, 0.3, 0.25, 0.16))
	if ghost:
		var c := GOOD if ghost_ok else BAD
		var foot := Rect2(ghost_at - Vector2(ghost_size.x / 2.0, ghost_size.y), ghost_size)
		draw_rect(foot, Color(c, 0.35))
		draw_rect(foot, Color(c, 0.9), false, 1.0)
		draw_texture(ghost, (ghost_at - Vector2(ghost.get_width() / 2.0, ghost.get_height() - 1)).round(),
			Color(1, 1, 1, 0.85) if ghost_ok else Color(1.0, 0.6, 0.55, 0.75))
	if brush.has_area():
		draw_rect(brush, Color(GOOD if brush_ok else BAD, 0.45))
		draw_rect(brush, Color.WHITE, false, 1.0)
	if farming:
		for i in Game.eco.my_plots():
			var at := Game.eco.plot_position(i)
			var bed := Rect2(at + Vector2(-8, -20), Vector2(16, 21))
			var crop: String = Game.eco.plot_plan[i]
			if crop != "":
				if not _crop_icons.has(crop):
					_crop_icons[crop] = Art.good_icon(crop)
				draw_rect(bed, Color(Catalog.GOODS[crop].color, 0.45))
				draw_texture(_crop_icons[crop], (at + Vector2(-7, -17)).round())
			draw_rect(bed, Color(1, 1, 1, 0.85) if i in plots_lit else Color(0, 0, 0, 0.25), false, 1.0)
	if chosen.has_area():
		draw_rect(chosen.grow(3), Color("ffd25e"), false, 2.0)
