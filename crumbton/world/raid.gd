class_name Raid
extends Node2D
## A MegaLoaf store at night. A new floor plan every time: get in, crack the safe, get out.

signal finished(won: bool, text: String)

const T := 16
const ROOM := Vector2i(12, 9)            # one room and its walls, in tiles
const ROOMS: Array[Vector2i] = [Vector2i(3, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(3, 3), Vector2i(4, 3), Vector2i(4, 3), Vector2i(5, 3)]
const GUARDS: Array[int] = [2, 3, 4, 6, 8, 9, 12]
const CAMERAS: Array[int] = [0, 1, 2, 3, 4, 5, 6]
## Furniture layouts: [sprite, tile x, tile y] for things two tiles wide.
const LAYOUTS: Array = [
	[["rack", 2, 2], ["rack", 2, 5], ["rack", 7, 2], ["rack", 7, 5]],
	[["conveyor", 2, 3], ["conveyor", 6, 3], ["crates", 1, 6], ["crates", 8, 1]],
	[["rack", 3, 2], ["rack", 5, 2], ["rack", 7, 2], ["crates", 2, 5], ["crates", 7, 5]],
	[["crates", 3, 1], ["crates", 3, 3], ["rack", 7, 4], ["rack", 7, 6]],
	[["plant", 1, 1], ["plant", 8, 1], ["conveyor", 4, 4], ["crates", 1, 5], ["crates", 8, 5]]]
const FREE_BREAD := 2
const FREE_PIES := 1

var target := ""
var level := 1
var hero: RaidHero
var over := false
var active := false
var loot := 0
var has_page := false
var cracking := 0.0
var breads := 0
var pies := 0
var alarm := 0.0
var shake := 0.0
var cam := Camera2D.new()

var _grid := AStarGrid2D.new()
var _size := Vector2i.ZERO
var _wall := {}                          # Vector2i -> true
var _block := {}                         # furniture, blocks sight too
var _things := Node2D.new()
var _over := Node2D.new()
var _bodies := Node2D.new()
var _guards: Array[Guard] = []
var _cameras: Array = []                 # {"at", "base", "aim", "heat", "room"}
var _cash: Array[Sprite2D] = []
var _thrown: Array = []                  # {"sprite", "from", "to", "t", "pie", "v"}
var _safe_at := Vector2.ZERO
var _exit_at := Vector2.ZERO
var _spare_bread := 0
var _spare_pies := 0


func _ready() -> void:
	visible = false
	add_child(_bodies)
	_things.y_sort_enabled = true
	add_child(_things)
	add_child(_over)
	add_child(cam)
	_over.draw.connect(_draw_over)
	modulate = Color("d3d6ea")


func begin(id: String) -> void:
	target = id
	level = Game.eco.empire.raid_level(id)
	for f: Dictionary in _thrown:
		f.sprite.queue_free()
	_thrown.clear()
	over = false
	loot = 0
	has_page = false
	cracking = 0.0
	alarm = 0.0
	var bag := Game.eco.bag
	_spare_bread = FREE_BREAD
	_spare_pies = FREE_PIES
	breads = FREE_BREAD + mini(6, bag.bread)
	pies = FREE_PIES + mini(5, bag.pie + bag.tart + bag.pizza)
	for tries in 20:                 # draw another floor plan if something can't be reached
		_clear()
		_build()
		if _can_finish():
			break
	cam.limit_left = -T
	cam.limit_top = -T
	cam.limit_right = _size.x * T + T
	cam.limit_bottom = _size.y * T + T * 2
	cam.position = hero.position
	cam.make_current()
	cam.reset_smoothing()
	active = true
	visible = true
	queue_redraw()


func _clear() -> void:
	for box: Node in [_things, _bodies]:
		for c in box.get_children():
			c.free()
	_guards.clear()
	_cameras.clear()
	_cash.clear()
	_wall.clear()
	_block.clear()


func _can_finish() -> bool:
	var spots: Array = _cash.map(func(c: Sprite2D) -> Vector2: return c.position)
	spots.append(_safe_at + Vector2(0, 14))
	for at: Vector2 in spots:
		if route(hero.position, at).is_empty():
			return false
	return _guards.all(func(g: Guard) -> bool: return g.position.distance_to(hero.position) > 110.0)


func close() -> void:
	active = false
	visible = false


# ---------------------------------------------------------------- the floor plan

func _middle(tile: Vector2i) -> Vector2:
	return Vector2(tile) * T + Vector2(T / 2.0, T - 3.0)


func _solid(rect: Rect2) -> void:
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	body.position = rect.get_center()
	body.add_child(shape)
	_bodies.add_child(body)


func _stand(slot: String, at: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Art.picture("raid_" + slot)
	s.centered = false
	s.offset = Vector2(-s.texture.get_width() / 2, -s.texture.get_height() + 1)
	s.position = at
	_things.add_child(s)
	return s


func _build() -> void:
	var rooms := ROOMS[level - 1]
	_size = Vector2i(rooms.x * ROOM.x + 1, rooms.y * ROOM.y + 1)
	for y in _size.y:
		for x in _size.x:
			if x % ROOM.x == 0 or y % ROOM.y == 0:
				_wall[Vector2i(x, y)] = true
	# Doors: a path that reaches every room, plus a few extra ways round
	var start := Vector2i(0, rooms.y - 1)
	var steps := {start: 0}
	var open: Array[Vector2i] = [start]
	var links := {}
	while not open.is_empty():
		var at: Vector2i = open[randi() % open.size()]
		var ways: Array = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT].filter(func(d: Vector2i) -> bool:
			return Rect2i(Vector2i.ZERO, rooms).has_point(at + d) and not steps.has(at + d))
		if ways.is_empty():
			open.erase(at)
			continue
		var to: Vector2i = at + ways.pick_random()
		steps[to] = steps[at] + 1
		links[[at, to]] = true
		open.append(to)
	for y in rooms.y:
		for x in rooms.x:
			for d: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				var a := Vector2i(x, y)
				if Rect2i(Vector2i.ZERO, rooms).has_point(a + d) and randf() < 0.45:
					links[[a, a + d]] = true
	for pair: Array in links:
		var a: Vector2i = pair[0] if pair[0] < pair[1] else pair[1]
		var b: Vector2i = pair[1] if pair[0] < pair[1] else pair[0]
		if a.y == b.y:
			for k in 2:
				_wall.erase(Vector2i(b.x * ROOM.x, a.y * ROOM.y + 4 + k))
		else:
			for k in 2:
				_wall.erase(Vector2i(a.x * ROOM.x + 5 + k, b.y * ROOM.y))
	var far := start
	for r: Vector2i in steps:
		if steps[r] > steps[far]:
			far = r

	_exit_at = _middle(Vector2i(start.x * ROOM.x + 3, _size.y - 2)) + Vector2(0, 2)
	_stand("exit", Vector2(_exit_at.x - 24, (start.y * ROOM.y + 1) * T + 14))
	_exit_at = Vector2(_exit_at.x - 24, (start.y * ROOM.y + 1) * T + 20)
	_safe_at = _middle(Vector2i(far.x * ROOM.x + 8, far.y * ROOM.y + 1)) + Vector2(8, 4)
	_stand("safe", _safe_at)
	_block[Vector2i(far.x * ROOM.x + 8, far.y * ROOM.y + 1)] = true
	_block[Vector2i(far.x * ROOM.x + 9, far.y * ROOM.y + 1)] = true
	_solid(Rect2(_safe_at.x - 13, _safe_at.y - 12, 26, 12))
	for r: Vector2i in steps:
		var corner := r * ROOM
		var layout: Array = LAYOUTS.pick_random() if r != start and r != far else ([["plant", 8, 1], ["crates", 7, 5]] if r == start else [["rack", 1, 4], ["rack", 8, 4]])
		for piece: Array in layout:
			var tile: Vector2i = corner + Vector2i(1 + piece[1], 1 + piece[2])
			var at := Vector2(tile.x * T + T, tile.y * T + T)
			_stand(piece[0], at)
			var wide := 2 if piece[0] != "plant" else 1
			_solid(Rect2(at.x - T * wide / 2.0, at.y - 13, T * wide, 12))
			for k in 2:
				_block[tile + Vector2i(k, 0)] = piece[0] != "conveyor" and piece[0] != "plant"
	# Walls as long bars
	for y in _size.y:
		var from := -1
		for x in _size.x + 1:
			if _wall.has(Vector2i(x, y)):
				if from < 0:
					from = x
			elif from >= 0:
				_solid(Rect2(from * T, y * T, (x - from) * T, T))
				from = -1
	_grid = AStarGrid2D.new()
	_grid.region = Rect2i(Vector2i.ZERO, _size)
	_grid.cell_size = Vector2(T, T)
	_grid.offset = Vector2(T / 2.0, T - 3.0)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for t: Vector2i in _wall:
		_grid.set_point_solid(t)
	for t: Vector2i in _block:
		_grid.set_point_solid(t)

	hero = RaidHero.new(self)
	hero.position = _exit_at + Vector2(0, 14)
	_things.add_child(hero)
	var others: Array = steps.keys().filter(func(r: Vector2i) -> bool: return r != start)
	others.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return steps[a] > steps[b])
	for i in GUARDS[level - 1]:
		var r: Vector2i = others[i % others.size()]
		var g := Guard.new(self, _free_spot(r), i % 4 == 3 or level >= 6 and i % 2 == 0)
		for k in 3:
			g.round_points.append(_free_spot(r if k < 2 or randf() < 0.6 else others.pick_random()))
		_guards.append(g)
		_things.add_child(g)
	if target == "hq":
		var boss := Character.new()
		boss.who = "boss"
		boss.position = _safe_at + Vector2(30, 6)
		boss.collision_layer = 0
		_things.add_child(boss)
	for i in mini(CAMERAS[level - 1], others.size()):
		var r: Vector2i = others[(i * 2 + 1) % others.size()]
		var at := Vector2((r.x * ROOM.x + 2 + (i % 2) * 8) * T + 8, (r.y * ROOM.y + 1) * T)
		_stand("camera", at + Vector2(0, 8)).z_index = 1
		_cameras.append({"at": at, "base": PI / 2.0, "aim": PI / 2.0, "heat": 0.0, "k": randf() * 6.0})
	for r: Vector2i in steps:
		if r == start:
			continue
		for k in 1 + int(randf() < 0.4):
			_cash.append(_stand("cash", _free_spot(r)))


func _free_spot(room: Vector2i) -> Vector2:
	for tries in 40:
		var t := room * ROOM + Vector2i(randi_range(1, ROOM.x - 1), randi_range(2, ROOM.y - 1))
		if not _wall.has(t) and not _block.has(t):
			return _middle(t)
	return _middle(room * ROOM + Vector2i(6, 7))


# ---------------------------------------------------------------- helpers for the guards

func _tile(at: Vector2) -> Vector2i:
	return Vector2i((at / T).floor())


func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	var a := _open_near(_tile(from - Vector2(0, 2)))
	var b := _open_near(_tile(to - Vector2(0, 2)))
	var out := _grid.get_point_path(a, b)
	if out.size() > 1:
		out.remove_at(0)
	return out


func _open_near(t: Vector2i) -> Vector2i:
	t = t.clamp(Vector2i.ONE, _size - Vector2i(2, 2))
	if not _grid.is_point_solid(t):
		return t
	for ring in range(1, 4):
		for y in range(-ring, ring + 1):
			for x in range(-ring, ring + 1):
				var n := (t + Vector2i(x, y)).clamp(Vector2i.ONE, _size - Vector2i(2, 2))
				if not _grid.is_point_solid(n):
					return n
	return t


func clear_line(from: Vector2, to: Vector2) -> bool:
	var a := from - Vector2(0, 4)
	var b := to - Vector2(0, 4)
	var steps := ceili(a.distance_to(b) / 6.0)
	for i in range(1, steps):
		var t := _tile(a.lerp(b, i / float(steps)))
		if _wall.has(t) or _block.get(t, false):
			return false
	return true


func spotted() -> void:
	Sfx.play("no")
	shake = 2.5


# ---------------------------------------------------------------- what you do

func prompt() -> String:
	if over:
		return ""
	if hero.position.distance_to(_safe_at + Vector2(0, 8)) < 24.0 and not has_page:
		return "Hold E to crack the safe"
	if hero.position.distance_to(_exit_at) < 20.0:
		return "[E]  Leave with $%d%s" % [loot, " and the recipe" if has_page else ""] if loot > 0 or has_page else "[E]  Leave"
	return ""


func throw_bread(at: Vector2) -> void:
	if over or breads <= 0:
		return
	breads -= 1
	if _spare_bread > 0:
		_spare_bread -= 1
	else:
		Game.eco.bag.bread -= 1
	var to := hero.position + (at - hero.position).limit_length(150.0)
	_throw("icon_bread", to, false)


func throw_pie(at: Vector2) -> void:
	if over or pies <= 0:
		return
	pies -= 1
	if _spare_pies > 0:
		_spare_pies -= 1
	else:
		for g: String in ["tart", "pie", "pizza"]:
			if Game.eco.bag[g] > 0:
				Game.eco.bag[g] -= 1
				break
	var way := (at - hero.position).normalized() if at.distance_to(hero.position) > 2.0 else hero.toward
	_throw("icon_pie", hero.position + way * 190.0, true)


func _throw(slot: String, to: Vector2, pie: bool) -> void:
	var s := Sprite2D.new()
	s.texture = Art.picture(slot)
	s.position = hero.position + Vector2(0, -10)
	_over.add_child(s)
	Sfx.play("drop")
	_thrown.append({"sprite": s, "from": hero.position, "to": to, "t": 0.0, "pie": pie, "time": 0.55 if pie else 0.45, "down": 0.0})


func _fly(delta: float) -> void:
	for f: Dictionary in _thrown.duplicate():
		var s: Sprite2D = f.sprite
		if f.down > 0.0:
			f.down -= delta
			if f.down <= 0.0:
				s.queue_free()
				_thrown.erase(f)
			continue
		f.t += delta / f.time
		var at: Vector2 = f.from.lerp(f.to, minf(f.t, 1.0))
		s.position = at + Vector2(0, -10.0 - (0.0 if f.pie else sin(minf(f.t, 1.0) * PI) * 22.0))
		s.rotation += delta * 9.0
		var hit := false
		if f.pie:
			for g in _guards:
				if g.mood != Guard.Mood.OUT and g.position.distance_to(at) < 15.0:
					g.knock_out()
					Sfx.play("goal")
					hit = true
					break
		if _wall.has(_tile(at)) or (f.pie and _block.get(_tile(at), false)):
			f.t = 1.0
			f.to = at
		if hit or (f.pie and f.t >= 1.0):
			s.queue_free()
			_thrown.erase(f)
		elif f.t >= 1.0:
			f.down = 5.0
			s.position = at + Vector2(0, -4)
			for g in _guards:
				if g.position.distance_to(at) < 125.0:
					g.go_look(at, true)


func _process(delta: float) -> void:
	if not active:
		return
	shake = move_toward(shake, 0.0, delta * 14.0)
	cam.position = hero.position + Vector2(0, -10)
	cam.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake)).round()
	_over.queue_redraw()
	if over:
		return
	alarm = maxf(0.0, alarm - delta)
	_fly(delta)
	_watch(delta)
	for s in _cash.duplicate():
		if s.position.distance_to(hero.position) < 15.0:
			var coins := 10 + Game.eco.rank * 7 + level * 12 + randi_range(0, 15)
			loot += coins
			Game.popup.emit("+$%d" % coins, s.position + Vector2(0, -16), Art.MINT)
			Sfx.play("coin")
			_cash.erase(s)
			s.queue_free()
	var at_safe := hero.position.distance_to(_safe_at + Vector2(0, 8)) < 24.0 and not has_page
	if at_safe and Input.is_action_pressed(&"interact"):
		cracking += delta / 2.2
		if cracking >= 1.0:
			has_page = true
			alarm = 6.0
			shake = 4.0
			Sfx.play("goal")
			for g in _guards:
				g.fast += 10.0
				if g.position.distance_to(_safe_at) < 260.0:
					g.go_look(_safe_at + Vector2(0, 10))
	else:
		cracking = maxf(0.0, cracking - delta)
	if hero.position.distance_to(_exit_at) < 20.0 and Input.is_action_just_pressed(&"interact"):
		end(true)


func _watch(delta: float) -> void:
	for c: Dictionary in _cameras:
		c.k += delta * 0.8
		c.aim = c.base + sin(c.k) * 0.85
		var off: Vector2 = hero.position - c.at
		var seen: bool = not hero.safe() and off.length() < 104.0 and absf(angle_difference(c.aim, off.angle())) < 0.42 and clear_line(c.at + Vector2(0, 12), hero.position)
		c.heat = clampf(c.heat + (delta * 1.7 if seen else -delta), 0.0, 1.0)
		if c.heat >= 1.0:
			c.heat = 0.3
			alarm = 5.0
			var near := _guards.duplicate()
			near.sort_custom(func(a: Guard, b: Guard) -> bool: return a.position.distance_squared_to(hero.position) < b.position.distance_squared_to(hero.position))
			for g: Guard in near.slice(0, 2 + level / 3):
				g.go_look(hero.position)
			Sfx.play("no")


func end(won: bool) -> void:
	if over:
		return
	over = true
	var e := Game.eco
	if won:
		e.empire.finish_raid(target, loot, has_page, e)
		var text := "You got away with $%d" % loot if loot > 0 or not has_page else "You made it out with something better than money:"
		if has_page:
			text += {"hq": "\nThe contract that keeps every shop in the region under MegaLoaf's thumb. Without it, the company has nothing left here.",
				"home": "\nA page from your family's recipe book. Everything you bake sells for 6% more."}.get(target,
				"\nA page from your family's recipe book. Everything you bake sells for 6%% more, and MegaLoaf loses its grip on %s." % (Catalog.TOWNS[target].title if Catalog.TOWNS.has(target) else ""))
		finished.emit(true, text)
	else:
		for g in Economy.GOODS:
			e.bag[g] = 0
		finished.emit(false, "The guards took the loot and emptied your backpack, then threw you out the back door. Your farm and your money are safe. Try again tomorrow.")


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	draw_rect(Rect2(Vector2(-600, -600), Vector2(_size * T) + Vector2(1200, 1200)), Color("15161f"))
	for y in _size.y:
		for x in _size.x:
			var at := Vector2(x, y) * T
			if _wall.has(Vector2i(x, y)):
				draw_rect(Rect2(at, Vector2(T, T)), Color("2c3040"))
				continue
			var c := Color("a9a7ad") if (x + y) % 2 else Color("9d9ba3")
			draw_rect(Rect2(at, Vector2(T, T)), c)
			draw_rect(Rect2(at, Vector2(T, 1)), c.darkened(0.08))
			if _wall.has(Vector2i(x, y - 1)):          # the front of the wall above
				draw_rect(Rect2(at, Vector2(T, 12)), Color("5d6274"))
				draw_rect(Rect2(at + Vector2(0, 5), Vector2(T, 3)), Color("e0702a"))
				draw_rect(Rect2(at + Vector2(0, 12), Vector2(T, 3)), Color(0, 0, 0, 0.22))


func _cone(at: Vector2, aim: float, half: float, far: float, color: Color) -> void:
	var points: PackedVector2Array = [at]
	for i in 13:
		var dir := Vector2.from_angle(aim - half + half * 2.0 * i / 12.0)
		var d := 8.0
		while d < far:
			var t := _tile(at + dir * d)
			if _wall.has(t) or _block.get(t, false):
				break
			d += 6.0
		points.append(at + dir * minf(d, far))
	_over.draw_colored_polygon(points, color)


func _draw_over() -> void:
	if not active:
		return
	var font := ThemeDB.fallback_font
	for g in _guards:
		if g.mood in [Guard.Mood.OUT, Guard.Mood.STUNNED]:
			for i in 3:
				var a := Time.get_ticks_msec() / 260.0 + i * 2.1
				_over.draw_circle(g.position + Vector2(cos(a) * 9.0, -16 if g.mood == Guard.Mood.OUT else -38) + Vector2(0, sin(a) * 3.0), 1.5, Color("ffe08a"))
			continue
		var hot := g.mood == Guard.Mood.CHASE
		var c := Color(1.0, 0.25, 0.2, 0.36) if hot else Color(1.0, 0.92, 0.5, 0.27).lerp(Color(1.0, 0.45, 0.2, 0.32), g.suspicion)
		_cone(g.position + Vector2(0, -5), g.aim.angle(), Guard.HALF_ANGLE, Guard.SIGHT, c)
		var mark := "!" if hot else ("yum" if g.eating and g._path.is_empty() else ("?" if g.suspicion > 0.12 or g.mood == Guard.Mood.LOOK else ""))
		if mark != "":
			var spot := g.position + Vector2(-3 * mark.length(), -38)
			_over.draw_string_outline(font, spot, mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color("2a1c22"))
			_over.draw_string(font, spot, mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("ff6a4d") if hot else Color("ffe08a"))
	for c: Dictionary in _cameras:
		_cone(c.at + Vector2(0, 12), c.aim, 0.42, 100.0, Color(0.4, 0.8, 1.0, 0.2).lerp(Color(1.0, 0.3, 0.2, 0.4), c.heat))
	if cracking > 0.0 and not has_page:
		_over.draw_rect(Rect2(_safe_at + Vector2(-16, -36), Vector2(32, 5)), Color("2a1c22"))
		_over.draw_rect(Rect2(_safe_at + Vector2(-15, -35), Vector2(30 * cracking, 3)), Color("ffd25e"))
	# An arrow at your feet: to the safe, then back to the exit
	var way := ((_exit_at if has_page else _safe_at) - hero.position)
	if way.length() > 50.0:
		var n := way.normalized()
		var tip := hero.position + Vector2(0, -8) + n * 26.0
		_over.draw_colored_polygon(PackedVector2Array([tip, tip - n * 7.0 + n.orthogonal() * 4.0, tip - n * 7.0 - n.orthogonal() * 4.0]), Color("ffd25ecc"))
