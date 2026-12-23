class_name PlacedLayer
extends Node2D
## Shows everything in Economy.placed: homes, shops, trees and decorations, plus the paths.

var town: Town

var _nodes := {}                 # key -> {"at", "slot", "nodes"}
var _homes := {}                 # neighbor number -> position
var _bubbles := {}
var _icons := {}


func _init(for_town: Town) -> void:
	town = for_town
	z_index = -1


func clear() -> void:
	for key: int in _nodes.keys():
		_drop(key)


func sync() -> void:
	## Brings the town in line with the economy after anything changes.
	var seen := {}
	for p: Dictionary in Game.eco.placed:
		seen[p.key] = true
		var state := [p.x, p.y, Art.building(p)]
		if _nodes.has(p.key) and _nodes[p.key].state == state:
			continue
		_drop(p.key)
		_nodes[p.key] = {"state": state, "nodes": _build(p)}
	for key: int in _nodes.keys():
		if not seen.has(key):
			_drop(key)
	queue_redraw()


func _drop(key: int) -> void:
	if not _nodes.has(key):
		return
	for n: Node in _nodes[key].nodes:
		n.remove_from_group(&"interactables")
		n.queue_free()
	_nodes.erase(key)
	for h: int in _bubbles.keys():
		if _bubbles[h].is_queued_for_deletion():
			_bubbles.erase(h)
			_homes.erase(h)


func _build(p: Dictionary) -> Array[Node]:
	var b: BuildingData = Catalog.BUILDINGS[p.id]
	var at := Vector2(p.x, p.y)
	var art := Art.building(p)
	var made: Array[Node] = [town.prop(art, at)]
	if not b.flat:
		var solid := b.footprint * Vector2(0.88, 0.8)
		made.append(town.wall(Rect2(at.x - solid.x / 2.0, at.y - solid.y - 1.0, solid.x, solid.y)))
	if b.people > 0 or (b.category == "shops" and not p.id in ["playground", "foodcart"]):
		for side: float in [-0.27, 0.27]:
			made.append(town.light(at + Vector2(art.get_width() * side, -20), 46))
	if p.id == "lights":
		made.append(town.light(at + Vector2(0, -24), 100, Color("ffc46b")))
	match p.id:
		"home":
			made.append(_home_door(at))
		"field":
			(made[0] as Sprite2D).z_index = -1
		"jamworks", "pizzeria", "popcornworks":
			made.append(_workshop_door(p, at))
			if p.id == "pizzeria":
				var cook := Character.new()
				cook.who = "pizzacook"
				cook.position = at + Vector2(-20, 5)
				cook.collision_layer = 0
				town.add_thing(cook)
				made.append(cook)
		"cafe":
			made.append(_cafe_door(p, at))
	if p.has("h"):
		_homes[int(p.h)] = at
		made.append_array(_order_spot(int(p.h), at, art.get_height()))
	return made


func _workshop_door(p: Dictionary, at: Vector2) -> Interactable:
	var w: Dictionary = Economy.WORKSHOPS[p.id]
	var needs := Catalog.GOODS[w.good].ingredients
	var kinds: Array[String] = []
	kinds.assign(needs.keys())
	var made := Catalog.GOODS[w.good].title.to_lower()
	var s := town.spot(at + Vector2(6, 7), 28, func() -> String:
		if town.carrying(kinds) > 0:
			return "Drop off %d ingredients" % town.carrying(kinds)
		if p.out[w.good] > 0:
			return "Take %d %s" % [p.out[w.good], made]
		return "Making %d %s, %ds left" % [p.n, made, ceili(p.left)] if p.n > 0 else "Needs " + town.recipe_text(w.good) + " for each"
		, func() -> bool:
			if town.carrying(kinds) > 0:
				return town.store_all(kinds, p.supply, at + Vector2(0, -60))
			if p.out[w.good] > 0:
				var one: Array[String] = [w.good]
				return town.take_all(one, p.out, at + Vector2(0, -60))
			return false)
	s.contents = func() -> Dictionary: return {"title": Catalog.BUILDINGS[p.id].title, "store": p.supply}
	s.look = func() -> void: Game.open_window("workshop", {"place": p})
	s.look_text = "Look inside and upgrade"
	return s


func home_at(h: int) -> Vector2:
	return _homes.get(h, Vector2.ZERO)


func my_home() -> Vector2:
	for p: Dictionary in Game.eco.placed:
		if p.id == "home":
			return Vector2(p.x, p.y)
	return Economy.HOME_SPOT


func _home_door(at: Vector2) -> Interactable:
	var s := town.spot(at + Vector2(0, 7), 24, func() -> String: return "Go inside",
		func() -> bool:
			town.enter_home()
			return false)
	s.look = func() -> void: Game.open_phone(Phone.HOME_TAB)
	s.look_text = "Upgrade your home"
	return s


func _cafe_door(p: Dictionary, at: Vector2) -> Interactable:
	var s := town.spot(at + Vector2(0, 7), 26,
		func() -> String:
			var n := town.carrying(Economy.FOOD)
			return "Stock the cafe with %d baked goods" % n if n > 0 else "",
		func() -> bool: return town.store_all(Economy.FOOD, p.stock, at + Vector2(0, -50)))
	town.storage(s, "Cafe", func() -> Dictionary: return p.stock, Economy.FOOD)
	return s


# ---------------------------------------------------------------- orders

func _order_for(h: int) -> Dictionary:
	for o: Dictionary in Game.eco.orders:
		if int(o.house) == h:
			return o
	return {}


func _order_spot(h: int, at: Vector2, tall: int) -> Array[Node]:
	var bubble := town.prop(Art.bubble(), at + Vector2(0, 1))
	bubble.offset.y -= tall - 2
	bubble.visible = false
	var icon := Sprite2D.new()
	icon.position = bubble.offset + Vector2(12.5, 11.5)
	bubble.add_child(icon)
	_bubbles[h] = bubble
	var s := town.spot(at + Vector2(0, 6), 30, func() -> String:
		var o := _order_for(h)
		if o.is_empty():
			return ""
		var have: int = Game.eco.bag[o.good]
		var who := Economy.NEIGHBORS[h]
		var what := Catalog.GOODS[o.good].title.to_lower()
		if have < o.n:
			return "%s wants %d %s. You have %d" % [who, o.n, what, have]
		return "Give %s %d %s for $%d" % [who, o.n, what, Game.eco.order_pay(o)],
		func() -> bool:
			var got := Game.eco.fill_order(_order_for(h))
			if got.is_empty():
				Sfx.play("no")
				return false
			Game.popup.emit("+$%d  +%d XP" % [got.pay, got.xp], at + Vector2(0, -50), Art.MINT)
			if got.item != "":
				Game.toast.emit("%s gave you a gift: %s! Press I to wear it" % [Economy.NEIGHBORS[h], Catalog.ITEMS[got.item].title])
			Sfx.play("goal")
			return false)
	return [bubble, s]


func _process(_delta: float) -> void:
	for h: int in _bubbles:
		var bubble: Sprite2D = _bubbles[h]
		var o := _order_for(h)
		bubble.visible = not o.is_empty()
		if bubble.visible:
			if not _icons.has(o.good):
				_icons[o.good] = Art.good_icon(o.good)
			(bubble.get_child(0) as Sprite2D).texture = _icons[o.good]
			bubble.modulate = Color.WHITE if Game.eco.bag[o.good] >= o.n else Color(1, 1, 1, 0.8)


# ---------------------------------------------------------------- paths

func _draw() -> void:
	var stone := Art.picture("ground_cobble")
	var wrap := Vector2(stone.get_size())
	var c := float(Economy.CELL)
	var edge := Color("8f7f58")
	for key: String in Game.eco.paths:
		var xy := key.split(",")
		var cell := Vector2i(int(xy[0]), int(xy[1]))
		var at := Vector2(cell) * c
		draw_texture_rect_region(stone, Rect2(at, Vector2(c, c)), Rect2(at.posmodv(wrap), Vector2(c, c)), Color("ece2cb"))
		for side: Array in [[Vector2i.UP, Rect2(0, 0, c, 1)], [Vector2i.DOWN, Rect2(0, c - 1, c, 1)],
				[Vector2i.LEFT, Rect2(0, 0, 1, c)], [Vector2i.RIGHT, Rect2(c - 1, 0, 1, c)]]:
			var next: Vector2i = cell + side[0]
			if not Game.eco.paths.has("%d,%d" % [next.x, next.y]):
				var line: Rect2 = side[1]
				draw_rect(Rect2(at + line.position, line.size), edge)
