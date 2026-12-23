class_name HomeRoom
extends Node2D
## The inside of your home. It sits far off the map and grows as you upgrade it.

const AT := Vector2(4000, 300)           # middle of the back wall, where it meets the floor
const WALL := 46
const FLOOR: Array[Vector2] = [Vector2(156, 96), Vector2(204, 104), Vector2(264, 114), Vector2(344, 124)]
## Where each piece goes: its standing point from AT, and how deep it is (0 means you can walk over it).
const PLACES := {
	"rug": [Vector2(0, 92), 0.0], "bed": [Vector2(-52, 42), 32.0], "chest": [Vector2(52, 10), 9.0], "plant": [Vector2(26, 9), 7.0],
	"bookshelf": [Vector2(-86, 8), 7.0], "stove": [Vector2(84, 9), 8.0], "sofa": [Vector2(-62, 88), 12.0],
	"record": [Vector2(-114, 8), 7.0], "desk": [Vector2(0, 14), 12.0], "wardrobe": [Vector2(116, 8), 7.0],
	"trophy": [Vector2(-150, 8), 7.0], "aquarium": [Vector2(150, 10), 9.0]}

var town: Town
var cam := Camera2D.new()

var _made: Array[Node] = []


func _init(for_town: Town) -> void:
	town = for_town
	z_index = -1
	cam.enabled = true
	add_child(cam)


func area() -> Rect2:
	var size := FLOOR[Game.eco.up.home]
	return Rect2(AT.x - size.x / 2.0, AT.y, size.x, size.y)


func door() -> Vector2:
	return Vector2(AT.x, area().end.y - 5)


func bedside() -> Vector2:
	return AT + Vector2(-22, 44)


func furnish() -> void:
	for n in _made:
		n.remove_from_group(&"interactables")
		n.queue_free()
	_made.clear()
	var r := area()
	cam.position = r.get_center() - Vector2(0, WALL / 2.0 - 9.0)
	for side: Rect2 in [Rect2(r.position.x - 20, r.position.y - 20, r.size.x + 40, 22), Rect2(r.position.x - 20, r.end.y, r.size.x + 40, 20),
			Rect2(r.position.x - 20, r.position.y, 21, r.size.y), Rect2(r.end.x - 1, r.position.y, 20, r.size.y)]:
		_made.append(town.wall(side))
	var up := Game.eco.up
	for id: String in PLACES:
		var slot := "f_" + id
		if up[id] == 0:
			if id != "bed":
				continue
			slot = "f_bed_plain"
		_stand(slot, AT + PLACES[id][0], PLACES[id][1])
	# A few things come with the bigger homes
	if up.home >= 1:
		_stand("f_floorlamp", Vector2(r.position.x + 12, AT.y + 74), 5.0)
	if up.home >= 2:
		_stand("f_table", AT + Vector2(74, 88), 14.0)
	var bed := town.spot(AT + Vector2(-46, 44), 32, func() -> String: return "Sleep until tomorrow",
		func() -> bool:
			Game.finish_day()
			return false)
	_made.append(bed)
	var out := town.spot(door() + Vector2(0, 2), 18, func() -> String: return "Go outside",
		func() -> bool:
			town.leave_home()
			return false)
	out.look = func() -> void: Game.open_phone(Phone.HOME_TAB)
	out.look_text = "Upgrade your home"
	_made.append(out)
	if up.chest > 0:
		var s := town.spot(AT + Vector2(52, 14), 24,
			func() -> String: return "Put everything in" if town.carrying(Economy.GOODS) > 0 else "",
			func() -> bool: return town.store_all(Economy.GOODS, Game.eco.chest, AT + Vector2(52, -16)))
		town.storage(s, "Your chest", func() -> Dictionary: return Game.eco.chest, Economy.GOODS)
		_made.append(s)
	queue_redraw()


func _stand(slot: String, at: Vector2, deep: float) -> void:
	var art := Art.picture(slot)
	var s := town.prop(art, at)
	_made.append(s)
	if deep == 0.0:
		s.z_index = -1
		return
	var w := art.get_width() * 0.9
	_made.append(town.wall(Rect2(at.x - w / 2.0, at.y - deep, w, deep)))


func _draw() -> void:
	var r := area()
	draw_rect(Rect2(AT - Vector2(1600, 1000), Vector2(3200, 2000)), Color("241d26"))
	var planks := Art.picture("ground_planks")
	var tile := Vector2(planks.get_size())
	var y := 0.0
	while y < r.size.y:
		var x := 0.0
		while x < r.size.x:
			var part := Vector2(minf(tile.x, r.size.x - x), minf(tile.y, r.size.y - y))
			draw_texture_rect_region(planks, Rect2(r.position + Vector2(x, y), part), Rect2(Vector2.ZERO, part), Color("d9c0a8"))
			x += tile.x
		y += tile.y
	# back wall: paper above, panels below
	var shabby: bool = Game.eco.up.home == 0
	var paper := Color("c9b898") if shabby else Color("f0e3c6")
	var panel := Color("8b7a62") if shabby else Color("7fae9d")
	var top := r.position - Vector2(0, WALL)
	draw_rect(Rect2(top, Vector2(r.size.x, WALL)), paper)
	var stripe := 5.0
	while stripe < r.size.x:
		draw_rect(Rect2(top + Vector2(stripe, 0), Vector2(3, WALL - 14)), paper.darkened(0.05))
		stripe += 10.0
	draw_rect(Rect2(top + Vector2(0, WALL - 14), Vector2(r.size.x, 14)), panel)
	draw_rect(Rect2(top + Vector2(0, WALL - 15), Vector2(r.size.x, 1)), panel.darkened(0.3))
	for i in range(12, int(r.size.x), 16):
		draw_rect(Rect2(top + Vector2(i, WALL - 13), Vector2(1, 12)), panel.darkened(0.15))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 4)), Color(0.15, 0.08, 0.1, 0.28))
	if shabby:                         # cracks and a patch
		for i in 5:
			draw_rect(Rect2(top + Vector2(118 + i * 2 + (i % 2) * 3, 5 + i * 4), Vector2(2, 4)), paper.darkened(0.35))
		draw_rect(Rect2(top + Vector2(12, 8), Vector2(18, 10)), Color("9a6a43"))
	var window := Art.picture("f_window")
	for x: float in [0.0] if Game.eco.up.home < 2 else [-r.size.x * 0.0, -r.size.x / 2.0 + 72, r.size.x / 2.0 - 72]:
		if absf(x) < 1.0 and Game.eco.up.desk > 0 and Game.eco.up.home >= 2:
			continue
		draw_texture(window, Vector2(AT.x + x - window.get_width() / 2.0, top.y + 1).round())
	# frame and door mat
	var frame := Color("6b4532")
	draw_rect(Rect2(top - Vector2(6, 6), Vector2(r.size.x + 12, 6)), frame)
	draw_rect(Rect2(top - Vector2(6, 0), Vector2(6, r.size.y + WALL + 6)), frame)
	draw_rect(Rect2(Vector2(r.end.x, top.y), Vector2(6, r.size.y + WALL + 6)), frame)
	draw_rect(Rect2(Vector2(r.position.x, r.end.y), Vector2(r.size.x, 6)), frame)
	draw_rect(Rect2(door().x - 15, r.end.y - 9, 30, 9), Color("3f7a70"))
	draw_rect(Rect2(door().x - 13, r.end.y - 7, 26, 5), Color("8fd0b5"))
	draw_rect(Rect2(door().x - 14, r.end.y, 28, 6), Color("d9b98a"))
