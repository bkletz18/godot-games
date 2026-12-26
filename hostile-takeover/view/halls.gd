class_name ViewHalls
extends Node3D
## The inside of the ore depot (6.2): nine rooms and nothing else. Outside the room you are in it is black: a neighbour shows only through a broken door you stand near.
## build() makes everything once, step() decides what shows. The rules are sim/raid.gd and sim/halls.gd. What can be broken is drawn by view/raid.gd, into this node.

const Halls := preload("res://sim/halls.gd")
const Raid := preload("res://sim/raid.gd")
const HIGH := 3.4                      # walls behind and beside you
const LOW := 0.5                       # and in front of you, so the floor behind them shows
const THROUGH := 7.0                   # metres from a broken door at which you look through it
const GOLD := Color("d9a441")
const LAMP := Color(1.0, 0.74, 0.42)
## floor pattern and its two colours, the walls' two colours, the light
const LOOKS := [
	[3, "5b5148", "463d36", "4a2f2a", "2c1d1a", "ffc27a"], [2, "5a4330", "453222", "3e4238", "272b24", "ffb870"], [3, "43364f", "2f2639", "33283f", "211a2a", "b98cff"],
	[2, "66503a", "4c3a29", "4d4334", "302a20", "ffc27a"], [6, "4a5560", "38414b", "39434d", "252c33", "ff9a5a"], [2, "6a3f2c", "52301f", "3a2440", "251729", "ffc98a"],
	[2, "50382a", "3c291e", "26392f", "18251e", "ffcf90"], [3, "6b5a36", "4d4026", "50401f", "332813", "ffd98a"], [1, "e4ded2", "1d1a1f", "5a1c22", "2a1215", "ffd9a0"]]

var view: Node3D
var _rooms: Array[Dictionary] = []     # {"node","lit","mats": [ShaderMaterial],"lamps": [Vector2]}
var _mats := {}
var _near: Array[int] = []             # rooms that show now
var _box := BoxMesh.new()
var _tube := CylinderMesh.new()
var _ball := SphereMesh.new()
var _swing := {}                       # bell -> how hard it still swings


func build(v: Node3D) -> void:
	view = v
	_tube.top_radius = 0.5
	_tube.bottom_radius = 0.5
	_tube.height = 1.0
	_tube.radial_segments = 20
	_ball.radial_segments = 16
	_ball.rings = 8
	for n in Halls.ROOMS.size():
		_rooms.append({"node": Node3D.new(), "lit": 0.0, "mats": [], "lamps": []})
		add_child(_rooms[n].node)
		_rooms[n].node.visible = false
		_shell(n)
	for p: Array in Halls.PROPS:
		_prop(p[0], p[1])
	for k in Halls.PLAQUES.size():
		var at := Halls.spot(Halls.PLAQUES[k][1])
		_put(Halls.PLAQUES[k][0], _box, Vector3(at.x, 1.9, at.y + 0.06), Vector3(2.2, 0.9, 0.12), _mat(Halls.PLAQUES[k][0], 0, GOLD, GOLD, 0.25))
		_put(Halls.PLAQUES[k][0], _box, Vector3(at.x, 1.9, at.y + 0.1), Vector3(1.9, 0.62, 0.12), _mat(Halls.PLAQUES[k][0], 0, Color("2b211a"), GOLD, 0.0))
	var out := Halls.spot(Halls.DOOR.position)      # the mat by the way out, lit from outside
	_put(Halls.FOYER, _box, Vector3(out.x + 2.0, 0.02, out.y + 1.0), Vector3(4.0, 0.06, 2.0), _mat(Halls.FOYER, 0, Color("8fb7d6"), GOLD, 0.5))
	visible = false


func _mat(n: int, look: int, a: Color, b: Color, glow := 0.0) -> ShaderMaterial:
	var key := "%d,%d%s%s%.2f" % [n, look, a.to_html(), b.to_html(), glow]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("halls.gdshader")
		m.set_shader_parameter("look", look)
		m.set_shader_parameter("a", a)
		m.set_shader_parameter("b", b)
		m.set_shader_parameter("trim", GOLD)
		m.set_shader_parameter("glow", glow)
		if look == 1:
			var r := Halls.room(Halls.BALL)
			m.set_shader_parameter("mid", Vector4(r.get_center().x, r.get_center().y, r.size.x * 0.5, r.size.y * 0.5))
		m.set_shader_parameter("lit", 0.0)
		_rooms[n].mats.append(m)
		_mats[key] = m
	return _mats[key]


func _put(n: int, mesh: Mesh, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var o := MeshInstance3D.new()
	o.mesh = mesh
	o.material_override = mat
	o.position = at
	o.scale = size
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rooms[n].node.add_child(o)
	return o


## Floor, four walls with gaps for the doors, and lamps on the wall behind.
func _shell(n: int) -> void:
	var look: Array = LOOKS[n]
	var c: Rect2i = Halls.ROOMS[n].in
	var r := Halls.room(n)
	var floor_ := _mat(n, look[0], Color(look[1]), Color(look[2]))
	_put(n, _box, Vector3(r.get_center().x, -0.1, r.get_center().y), Vector3(r.size.x, 0.2, r.size.y), floor_)
	var wall := _mat(n, 4, Color(look[3]), Color(look[4]))
	for side: Array in [[true, c.position.y - 1, HIGH], [true, c.end.y, LOW], [false, c.position.x - 1, HIGH], [false, c.end.x, HIGH]]:
		var flat: bool = side[0]
		var from: int = (c.position.x if flat else c.position.y) - 1
		var to: int = (c.end.x if flat else c.end.y) + 1
		var run := from
		for i in range(from, to + 1):
			var cell := Vector2i(i, side[1]) if flat else Vector2i(side[1], i)
			var gap := Halls.GAPS.any(func(g: Rect2i) -> bool: return g.has_point(cell))
			if gap or i == to:
				if i > run:
					var a := Halls.spot(Vector2(run, side[1]) if flat else Vector2(side[1], run))
					var size := Vector2(i - run, 1) * 2.0 if flat else Vector2(1, i - run) * 2.0
					_put(n, _box, Vector3(a.x + size.x * 0.5, side[2] * 0.5, a.y + size.y * 0.5), Vector3(size.x, side[2], size.y), wall)
				run = i + 1
			if gap:                        # the sill, and a beam over a door in the wall behind
				var a := Halls.spot(Vector2(cell))
				_put(n, _box, Vector3(a.x + 1.0, -0.1, a.y + 1.0), Vector3(2.0, 0.2, 2.0), _mat(n, 3, Color("5b5148"), Color("463d36")))
				if side[2] == HIGH and flat:
					_put(n, _box, Vector3(a.x + 1.0, HIGH - 0.4, a.y + 1.0), Vector3(2.0, 0.8, 2.0), wall)
	var x := r.position.x + 5.0
	while x < r.end.x - 3.0:
		_sconce(n, Vector2(x, r.position.y + 0.25))
		x += 12.0 if n == Halls.BALL else 9.0


func _sconce(n: int, at: Vector2) -> void:
	_put(n, _box, Vector3(at.x, 2.2, at.y), Vector3(0.3, 0.7, 0.3), _mat(n, 0, GOLD, GOLD, 0.1))
	_put(n, _ball, Vector3(at.x, 2.75, at.y + 0.1), Vector3(0.42, 0.6, 0.42), _mat(n, 0, Color(LOOKS[n][5]), GOLD, 2.2))
	_rooms[n].lamps.append(at + Vector2(0, 1.4))


func _prop(what: String, cells: Rect2i) -> void:
	var r := Rect2(Halls.spot(cells.position), Vector2(cells.size) * 2.0)
	var m := r.get_center()
	var n := Halls.room_at(m)
	var at := func(x: float, y: float, z: float) -> Vector3: return Vector3(m.x + x, y, m.y + z)
	match what:
		"pillar":
			var marble := _mat(n, 7, Color("cfc6b8"), Color("8d8172"))
			_put(n, _box, at.call(0, 0.2, 0), Vector3(1.9, 0.4, 1.9), _mat(n, 0, Color("3a3230"), GOLD))
			_put(n, _tube, at.call(0, 0.5, 0), Vector3(1.75, 0.22, 1.75), _mat(n, 0, GOLD, GOLD, 0.12))
			_put(n, _tube, at.call(0, 1.95, 0), Vector3(1.4, 2.8, 1.4), marble)
			_put(n, _tube, at.call(0, 3.4, 0), Vector3(1.75, 0.25, 1.75), _mat(n, 0, GOLD, GOLD, 0.12))
			if n == Halls.BALL:
				_rooms[n].lamps.append(m + Vector2(0, 1.6))
				_put(n, _ball, at.call(0, 2.3, 0.85), Vector3(0.45, 0.6, 0.45), _mat(n, 0, LAMP, GOLD, 2.2))
		"books":
			_put(n, _box, at.call(0, 1.25, 0), Vector3(r.size.x - 0.2, 2.5, 1.2), _mat(n, 5, Color("6b482c"), Color("3a2617")))
		"bunk":
			_put(n, _box, at.call(0, 0.3, 0), Vector3(1.6, 0.6, r.size.y - 0.4), _mat(n, 0, Color("4a3524"), GOLD))
			_put(n, _box, at.call(0, 0.66, 0.35), Vector3(1.5, 0.2, r.size.y - 1.2), _mat(n, 0, Color("7a2c2c"), GOLD))
			_put(n, _box, at.call(0, 0.7, -r.size.y * 0.5 + 0.7), Vector3(1.2, 0.24, 0.7), _mat(n, 0, Color("cfc6b8"), GOLD))
		"egg":
			for k in 5:
				var a := k * 1.7
				var s := 0.9 + 0.5 * fposmod(k * 0.37, 1.0)
				_put(n, _ball, at.call(cos(a) * r.size.x * 0.3, s * 0.45, sin(a) * r.size.y * 0.3), Vector3(s, s * 1.4, s), _mat(n, 0, Color("7d4bb0"), GOLD, 0.35))
		"crates":
			for y in cells.size.y:
				for x in cells.size.x:
					var p := Vector2(x + 0.5, y + 0.5) * 2.0 - r.size * 0.5
					var s := 1.5 + 0.35 * fposmod((x * 3 + y * 5 + cells.position.x) * 0.31, 1.0)
					var o := _put(n, _box, at.call(p.x, s * 0.5, p.y), Vector3.ONE * s, _mat(n, 2, Color("8a6238"), Color("6a4826")))
					o.rotation.y = 0.12 * sin(x * 5.0 + y * 3.0)
		"boiler":
			_put(n, _box, at.call(0, 0.2, 0), Vector3(r.size.x - 0.2, 0.4, r.size.y - 0.2), _mat(n, 0, Color("2a2c30"), GOLD))
			_put(n, _tube, at.call(0, 1.5, 0), Vector3(r.size.x - 0.8, 2.4, r.size.y - 0.8), _mat(n, 6, Color("8a5a3c"), Color("6e452e")))
			_put(n, _box, at.call(0, 1.0, r.size.y * 0.5 - 0.35), Vector3(1.2, 0.7, 0.2), _mat(n, 0, Color(1.0, 0.45, 0.12), GOLD, 2.0))
			_rooms[n].lamps.append(m + Vector2(0, r.size.y * 0.5 + 0.8))
		"seats":
			for x in cells.size.x:
				_put(n, _box, at.call((x + 0.5) * 2.0 - r.size.x * 0.5, 0.3, 0.2), Vector3(1.5, 0.6, 1.2), _mat(n, 0, Color("8c2430"), GOLD))
				_put(n, _box, at.call((x + 0.5) * 2.0 - r.size.x * 0.5, 0.7, 0.8), Vector3(1.5, 1.4, 0.25), _mat(n, 0, Color("701c26"), GOLD))
		"gold":
			_put(n, _box, at.call(0, 0.35, 0), Vector3(r.size.x - 0.3, 0.7, r.size.y - 0.3), _mat(n, 0, Color("5a3a22"), GOLD))
			for k in 7:
				var a := k * 2.4
				_put(n, _ball, at.call(cos(a) * r.size.x * 0.28, 0.72, sin(a) * r.size.y * 0.24), Vector3(0.9, 0.55, 0.9), _mat(n, 0, GOLD, GOLD, 0.35))


## A bell in its frame, for view/raid.gd. "bell" is what swings.
func bell(at: Vector2) -> Node3D:
	var n := Halls.MUSIC
	var o := Node3D.new()
	o.position = Vector3(at.x, 0, at.y)
	var add := func(parent: Node3D, mesh: Mesh, p: Vector3, size: Vector3, mat: Material) -> void:
		var x := MeshInstance3D.new()
		x.mesh = mesh
		x.material_override = mat
		x.position = p
		x.scale = size
		parent.add_child(x)
	var wood := _mat(n, 0, Color("4a3322"), GOLD)
	for x: float in [-0.95, 0.95]:
		add.call(o, _box, Vector3(x, 1.2, 0), Vector3(0.2, 2.4, 0.3), wood)
	add.call(o, _box, Vector3(0, 2.4, 0), Vector3(2.3, 0.22, 0.4), wood)
	var hang := Node3D.new()
	hang.name = "bell"
	hang.position.y = 2.3
	o.add_child(hang)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.28
	cone.bottom_radius = 0.72
	cone.height = 1.1
	add.call(hang, cone, Vector3(0, -0.75, 0), Vector3.ONE, _mat(n, 0, GOLD, GOLD, 0.3))
	add.call(hang, _tube, Vector3(0, -1.3, 0), Vector3(1.55, 0.12, 1.55), _mat(n, 0, Color("f0c469"), GOLD, 0.3))
	add.call(hang, _ball, Vector3(0, -1.42, 0), Vector3.ONE * 0.32, _mat(n, 0, Color("3a2a18"), GOLD))
	return o


func swing(i: int) -> void:
	_swing[i] = 1.0


func swinging(i: int, delta: float) -> float:
	_swing[i] = maxf(0.0, float(_swing.get(i, 0.0)) - delta * 0.7)
	return sin(_swing[i] * 26.0) * 0.5 * _swing[i]


# ---------------------------------------------------------------- what you can see

## Is this place in a room that shows? A doorway shows with either of its rooms.
func shows(at: Vector2) -> bool:
	var n := Halls.room_at(at)
	if n >= 0:
		return n in _near
	return _near.any(func(o: int) -> bool: return Halls.room(o).grow(2.0).has_point(at))


func _look(b: Dictionary) -> void:
	var me: Vector2 = view.me_at
	_near.clear()
	for n in Halls.ROOMS.size():
		if Halls.room(n).has_point(me):
			_near.append(n)
	for i in Raid.PARTS.size():            # through a broken door, or standing in one
		if not Raid.inner(i) or not Raid.kind(i) in ["door", "vault"] or Raid.alive(b, i):
			continue
		var r := Rect2(Raid.cells(b, i)).grow(0.0)
		r = Rect2(r.position * 2.0, r.size * 2.0)
		if me.distance_to(me.clamp(r.position, r.end)) > THROUGH:
			continue
		var both := range(Halls.ROOMS.size()).filter(func(n: int) -> bool: return i in Halls.ROOMS[n].doors)
		if r.has_point(me) or both.any(func(n: int) -> bool: return Halls.room(n).has_point(me)):
			for n: int in both:
				if n not in _near:
					_near.append(n)


func step(b: Dictionary, delta: float) -> void:
	_look(b)
	var fx: ViewFx = view.fx
	for n in _rooms.size():
		var o: Dictionary = _rooms[n]
		var was: float = o.lit
		o.lit = move_toward(was, 1.0 if n in _near else 0.0, delta * 2.6)
		o.node.visible = o.lit > 0.01
		if o.lit != was:
			for m: ShaderMaterial in o.mats:
				m.set_shader_parameter("lit", o.lit)
		if o.lit <= 0.01:
			continue
		var c := Color(LOOKS[n][5])
		for k in o.lamps.size():
			var at: Vector2 = o.lamps[k]
			fx.decal(at + Vector2(0, 0.8), Vector2(6.5, 5.0), Color(c, 0.16 * o.lit), 5, at.x)
			view._wants.append({"id": "h%d_%d" % [n, k], "at": at, "h": 2.7, "c": c, "e": 2.3 * o.lit, "r": 11.0, "w": 2.2})
	var d := Halls.spot(Halls.DOOR.get_center())
	if Halls.FOYER in _near:
		view._wants.append({"id": "h_out", "at": d, "h": 2.0, "c": Color("8fb7d6"), "e": 1.6, "r": 7.0, "w": 1.5})


func mood() -> Dictionary:
	return {"air": Color("6a5f5c"), "light": Color("ffe2c0"), "fog": Color.BLACK, "back": Color.BLACK}


## Flat over the world: what the plaques and the bells say.
func paint(o: Control, b: Dictionary) -> void:
	if Halls.FOYER in _near:
		o._text(view.world_to_screen(Halls.spot(Halls.DOOR.get_center()), 0.6), "WAY OUT", 14, Color("a8cbe6"))
	if b.get("held", "") != "them" or not b.has("order"):
		return
	for k in Halls.PLAQUES.size():
		if Halls.PLAQUES[k][0] in _near:
			var read: bool = k in b.clues
			o._text(view.world_to_screen(Halls.spot(Halls.PLAQUES[k][1]), 2.9), "%s: %s" % [Halls.PLACES[k].to_upper(), Halls.SIGNS[int(b.order[k])]] if read else "A PLAQUE", 17 if read else 14, Color(1.0, 0.86, 0.55))
	if Halls.MUSIC in _near and Raid.alive(b, Raid.VAULT):
		for i in Halls.SIGNS.size():
			var place: int = b.order.find(i)
			var rung: bool = place < int(b.rung)
			o._text(view.world_to_screen(Raid.at_of(b, Raid.BELL + i), 3.0), Halls.SIGNS[i] + (" %d" % (place + 1) if rung else ""), 17, Color(0.6, 1.0, 0.7) if rung else Color(1.0, 0.86, 0.55))
