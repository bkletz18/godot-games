class_name ViewHalls
extends Node3D
## The inside of the ore depot (6.2): nine rooms and nothing else. Outside the room you are in it is black: a neighbour shows only through a broken door you stand near.
## build() makes everything once, step() decides what shows. The rules are sim/raid.gd and sim/halls.gd. What can be broken is drawn by view/raid.gd, into this node.

const Halls := preload("res://sim/halls.gd")
const Raid := preload("res://sim/raid.gd")
const LOW := 0.45                      # the wall in front of you, so the floor behind it shows. The others are cut away by the shader when you stand behind them
const THROUGH := 7.0                   # metres from a broken door at which you look through it
const GOLD := Color("8d7244")
const LAMP := Color(1.0, 0.74, 0.42)
const COAL := Color("17171d")          # what stands about
const DEEP := -7.0                     # metres down to the stars
## floor pattern and its two colours, the walls' two colours, the colour of the glass and the second one in it, how many petals lie about, how high the walls are
const LOOKS := [
	[3, "3b3a42", "26262d", "35343d", "1f1e26", "f02f48", "3a4fd8", 0.5, 8.4], [2, "33282a", "231c1f", "322d33", "1d1a20", "c9202c", "8a3a20", 0.0, 8.4],
	[3, "332f3d", "211d2a", "302b3a", "1a1722", "a53cf0", "e0409c", 0.0, 8.4], [2, "3a3028", "28211d", "36312f", "1f1c1c", "e8862c", "b03018", 0.0, 8.4],
	[6, "34373e", "23262c", "33333a", "1c1c22", "ff5424", "ffb03c", 0.0, 8.4], [2, "332426", "22191d", "2f2c3a", "1b1924", "ff4f7c", "4a5cf0", 0.35, 8.4],
	[3, "2f3733", "1d2421", "2c3632", "171f1c", "46c878", "c8b45a", 0.0, 8.4], [3, "3a342a", "27231d", "363026", "1f1b16", "ffb63a", "e0522a", 0.0, 8.4],
	[1, "302f37", "0f0e14", "302c36", "19161e", "ff2f45", "3f55e8", 0.45, 11.6]]
## Rooms with roses in the corners and at the feet of columns, for the eye alone
const ROSES := {0: "b3142c", 2: "d8d2e4", 5: "b3142c", 6: "8f8b90", 8: "c01830"}

var view: Node3D
var _rooms: Array[Dictionary] = []     # {"node","lit","mats": [ShaderMaterial],"lamps": [Vector2],"pools": where light falls in,"wins": the windows' middles}
var _mats := {}
var _near: Array[int] = []             # rooms that show now
var _box := BoxMesh.new()
var _tube := CylinderMesh.new()
var _ball := SphereMesh.new()
var _sky := ShaderMaterial.new()       # the stars it hangs in
var _tone := Color("f02f48")
var _iron := ShaderMaterial.new()      # the thick of a door
var _swing := {}                       # bell -> how hard it still swings


func build(v: Node3D) -> void:
	view = v
	_tube.top_radius = 0.5
	_tube.bottom_radius = 0.5
	_tube.height = 1.0
	_tube.radial_segments = 20
	_ball.radial_segments = 16
	_ball.rings = 8
	_iron.shader = preload("halls.gdshader")
	_iron.set_shader_parameter("a", Color("1d181b"))
	for n in Halls.ROOMS.size():
		_rooms.append({"node": Node3D.new(), "lit": 0.0, "mats": [], "lamps": [], "pools": [], "wins": _windows(n)})
		add_child(_rooms[n].node)
		_rooms[n].node.visible = false
		_shell(n)
	for p: Array in Halls.PROPS:
		_prop(p[0], p[1])
	for n: int in ROSES:
		_roses(n, Color(ROSES[n]))
		if LOOKS[n][7] > 0.0:
			_petals(n)
	for k in Halls.PLAQUES.size():
		var at := Halls.spot(Halls.PLAQUES[k][1])
		_put(Halls.PLAQUES[k][0], _box, Vector3(at.x, 1.9, at.y + 0.06), Vector3(2.2, 0.9, 0.12), _mat(Halls.PLAQUES[k][0], 0, GOLD, GOLD, 0.35))
		_put(Halls.PLAQUES[k][0], _box, Vector3(at.x, 1.9, at.y + 0.1), Vector3(1.9, 0.62, 0.12), _mat(Halls.PLAQUES[k][0], 0, Color("2b211a"), GOLD, 0.0))
	var out := Halls.spot(Halls.DOOR.position)      # the mat by the way out, lit from outside
	_put(Halls.FOYER, _box, Vector3(out.x + 2.0, 0.02, out.y + 1.0), Vector3(4.0, 0.06, 2.0), _mat(Halls.FOYER, 0, Color("8fb7d6"), GOLD, 0.35))
	_sky.shader = preload("halls_void.gdshader")
	var under := MeshInstance3D.new()
	under.mesh = PlaneMesh.new()
	under.scale = Vector3(200, 1, 200)
	under.material_override = _sky
	under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mid := Vector2(Halls.AREA.get_center()) * 2.0
	under.position = Vector3(mid.x, DEEP, mid.y)
	add_child(under)
	visible = false


## Where the wall behind has room for a window, clear of its doors, its plaque and the corners.
func _windows(n: int) -> PackedFloat32Array:
	var r := Halls.room(n)
	var half := _half(n)
	var out := PackedFloat32Array()
	var shut: Array[Vector2] = []
	for g: Rect2i in Halls.GAPS:
		if g.end.y == Halls.ROOMS[n].in.position.y:
			shut.append(Vector2(Halls.spot(g.position).x - 0.3, Halls.spot(g.end).x + 0.3))
	for p: Array in Halls.PLAQUES:
		if p[0] == n:
			shut.append(Vector2(Halls.spot(p[1]).x - 1.3, Halls.spot(p[1]).x + 1.3))
	var many := mini(6, int((r.size.x - 1.0) / (half * 2.0 + 1.2)))
	var gap := r.size.x / many
	for k in many:                         # each looks for free wall near its even place
		var want := r.position.x + gap * (k + 0.5)
		var best := INF
		for t in range(-12, 13):
			var x := want + t * 0.5
			var free := x - half > r.position.x + 0.4 and x + half < r.end.x - 0.4
			free = free and shut.all(func(q: Vector2) -> bool: return x + half < q.x or x - half > q.y)
			free = free and (out.is_empty() or x - out[-1] > half * 2.0 + 0.6)
			if free and absf(x - want) < absf(best - want):
				best = x
		if best != INF:
			out.append(best)
	return out


func _half(n: int) -> float:
	return 3.0 if n == Halls.BALL else 2.0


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
		var r := Halls.room(n)
		var wins: PackedFloat32Array = _rooms[n].wins
		m.set_shader_parameter("room", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
		m.set_shader_parameter("wins", wins.size())
		m.set_shader_parameter("win", wins)
		m.set_shader_parameter("half_w", _half(n))
		m.set_shader_parameter("tone", Color(LOOKS[n][5]))
		m.set_shader_parameter("tone2", Color(LOOKS[n][6]))
		m.set_shader_parameter("petals", LOOKS[n][7])
		m.set_shader_parameter("tall", look in [4, 5, 7])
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
	var high: float = LOOKS[n][8]
	var floor_ := _mat(n, look[0], Color(look[1]), Color(look[2]))
	_put(n, _box, Vector3(r.get_center().x, -0.1, r.get_center().y), Vector3(r.size.x, 0.2, r.size.y), floor_)
	var wall := _mat(n, 4, Color(look[3]), Color(look[4]))
	for side: Array in [[true, c.position.y - 1, high], [true, c.end.y, LOW], [false, c.position.x - 1, high], [false, c.end.x, high]]:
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
				_put(n, _box, Vector3(a.x + 1.0, -0.1, a.y + 1.0), Vector3(2.0, 0.2, 2.0), _mat(n, 0, Color("2b2a31"), GOLD))
				if side[2] == high and flat:
					var over := 6.0 if Halls.GAPS[-1].has_point(cell) else 3.4
					_put(n, _box, Vector3(a.x + 1.0, (high + over) * 0.5, a.y + 1.0), Vector3(2.0, high - over, 2.0), wall)
	var rock := _mat(n, 8, Color("2c2a33"), Color("17161c"))      # the rock it stands on, hanging over the stars
	_put(n, _box, Vector3(r.get_center().x, -3.3, r.end.y + 1.0), Vector3(r.size.x + 4.0, 6.4, 2.0), rock)
	var air := ShaderMaterial.new()
	air.shader = preload("halls_air.gdshader")
	air.set_shader_parameter("tone", Color(look[5]))
	_rooms[n].mats.append(air)
	var half := _half(n)
	for x: float in _rooms[n].wins:
		_shaft(n, x, r.position.y, half, air)
		_rooms[n].pools.append(Vector2(x + 1.6, r.position.y + 5.0))
	var last := r.position.x + 0.7         # candles between the windows
	for x: float in _rooms[n].wins:
		var spot := (x - half + last) * 0.5
		var free := Halls.GAPS.all(func(g: Rect2i) -> bool: return g.end.y != c.position.y or absf(spot - Halls.spot(Vector2(g.get_center())).x) > g.size.x + 0.6)
		free = free and Halls.PLAQUES.all(func(p: Array) -> bool: return p[0] != n or absf(spot - Halls.spot(p[1]).x) > 1.5)
		if x - half - last > 1.0 and free:
			_sconce(n, Vector2(spot, r.position.y + 0.25))
		last = x + half


## What you see of the light on its way from a window to the floor
func _shaft(n: int, x: float, z: float, half: float, mat: Material) -> void:
	var top := 1.3 + half * 2.6
	var far := 2.2 + (top - 1.3) * 1.75
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for k in 2:
		for e in 2:
			mesh.surface_set_uv(Vector2(k, e))
			mesh.surface_add_vertex(Vector3(x + (k * 2 - 1) * half * 0.9 + e * far * 0.34, 0.1 if e == 1 else top, z + 0.2 + e * far))
	mesh.surface_end()
	var o := _put(n, mesh, Vector3.ZERO, Vector3.ONE, mat)
	o.sorting_offset = 2.0


## Roses along the walls and round the feet of the columns: one mesh in many places
func _roses(n: int, col: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = n + 40
	var r := Halls.room(n)
	var places: Array[Vector2] = []
	for p: Array in Halls.PROPS:
		if p[0] in ["pillar", "statue"] and Halls.ROOMS[n].in.encloses(p[1]):
			for k in 9:
				var way := Vector2.from_angle(k * 0.7 + rng.randf() * 0.4)
				places.append(Halls.spot(Vector2(p[1].position) + Vector2.ONE * 0.5) + way * rng.randf_range(1.05, 1.5))
	for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var corner := r.position + r.size * c
		for k in 22:
			var q := corner + (Vector2.ONE - c * 2.0) * Vector2(absf(rng.randfn(0.0, 1.7)) + 0.3, absf(rng.randfn(0.0, 1.0)) + 0.3)
			if Halls.room_at(q) == n:
				places.append(q)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _rose()
	mm.instance_count = places.size()
	for k in places.size():
		var b := Basis(Vector3.RIGHT, rng.randf_range(0.0, 0.5)).rotated(Vector3.UP, rng.randf() * TAU)
		mm.set_instance_transform(k, Transform3D(b.scaled(Vector3.ONE * rng.randf_range(0.55, 0.95)), Vector3(places[k].x, 0.1, places[k].y)))
	var o := MultiMeshInstance3D.new()
	o.multimesh = mm
	o.material_override = _mat(n, 9, col, GOLD, 0.06)
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rooms[n].node.add_child(o)


func _petals(n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = n + 90
	var r := Halls.room(n)
	var mat := ShaderMaterial.new()
	mat.shader = preload("halls_petals.gdshader")
	mat.set_shader_parameter("tone", Color(LOOKS[n][5]))
	_rooms[n].mats.append(mat)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true              # where in its fall each one is
	mm.mesh = QuadMesh.new()
	mm.instance_count = int(r.get_area() / 14.0)
	for k in mm.instance_count:
		mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, Vector3(rng.randf_range(r.position.x + 1.0, r.end.x - 1.0), 0.0, rng.randf_range(r.position.y + 1.0, r.end.y - 1.0))))
		mm.set_instance_custom_data(k, Color(rng.randf(), 0, 0))
	var o := MultiMeshInstance3D.new()
	o.multimesh = mm
	o.material_override = mat
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.extra_cull_margin = 8.0
	_rooms[n].node.add_child(o)


## A door of black oak with a star of glass in it, for view/raid.gd. size: metres along x and z. Its material is in the meta "mat"
func gate(at: Vector2, size: Vector2, high: float, tone: Color) -> Node3D:
	var m := ShaderMaterial.new()          # one for each, so that it can flash by itself
	m.shader = preload("halls.gdshader")
	m.set_shader_parameter("look", 11)
	m.set_shader_parameter("a", Color("3a2d29"))
	m.set_shader_parameter("b", Color("261c1a"))
	m.set_shader_parameter("tone", tone)
	var o := Node3D.new()
	o.position = Vector3(at.x, 0, at.y)
	var flat := size.x > size.y
	var wide := maxf(size.x, size.y)
	var quad := QuadMesh.new()
	quad.size = Vector2(wide, high)
	for way: float in ([1.0] if flat else [1.0, -1.0]):      # one across the room is only seen from the front
		var leaf := MeshInstance3D.new()
		leaf.mesh = quad
		leaf.material_override = m
		leaf.position = Vector3(0, high * 0.5, 0.36) if flat else Vector3(0.36 * way, high * 0.5, 0)
		leaf.rotation.y = 0.0 if flat else PI * 0.5 * way
		o.add_child(leaf)
	var core := MeshInstance3D.new()
	core.mesh = _box
	core.material_override = _iron
	core.scale = Vector3(wide, high, 0.7) if flat else Vector3(0.7, high, wide)
	core.position.y = high * 0.5
	o.add_child(core)
	o.set_meta("mat", m)
	return o


## The colour of the glass in the room behind a door
func tone_of(i: int) -> Color:
	var both := range(Halls.ROOMS.size()).filter(func(n: int) -> bool: return i in Halls.ROOMS[n].doors)
	return Color(LOOKS[both.back()][5])


## Three rings of round petals, one metre across. UV.y: 0 at the foot of a petal, 1 at its rim
static func _rose() -> ArrayMesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in 4:
		for k in 5:
			var way := (k + ring * 0.5) / 5.0 * TAU
			var wide := 0.72 - ring * 0.05
			var to := 0.52 - ring * 0.13
			var up := 0.10 + ring * 0.13
			var foot := Vector3(0.0, ring * 0.05, 0.0)
			var rim: Array[Vector3] = []
			for e in 6:
				var u := e / 5.0 * 2.0 - 1.0
				var far := to * (1.0 - 0.28 * u * u)
				rim.append(Vector3(cos(way + u * wide) * far, up * (1.0 - 0.3 * u * u) - 0.04 * (1.0 - absf(u)), sin(way + u * wide) * far))
			for e in 5:
				for v: Array in [[foot, 0.0], [rim[e], 1.0], [rim[e + 1], 1.0]]:
					t.set_uv(Vector2(0.0, v[1]))
					t.set_normal((Vector3(cos(way), 0.9, sin(way))).normalized())
					t.add_vertex(v[0])
	return t.commit()


func _sconce(n: int, at: Vector2) -> void:
	_put(n, _box, Vector3(at.x, 2.2, at.y), Vector3(0.3, 0.7, 0.3), _mat(n, 0, GOLD, GOLD, 0.1))
	_put(n, _ball, Vector3(at.x, 2.75, at.y + 0.1), Vector3(0.2, 0.42, 0.2), _mat(n, 0, LAMP, GOLD, 1.6))
	_rooms[n].lamps.append(at + Vector2(0, 1.4))


func _prop(what: String, cells: Rect2i) -> void:
	var r := Rect2(Halls.spot(cells.position), Vector2(cells.size) * 2.0)
	var m := r.get_center()
	var n := Halls.room_at(m)
	var at := func(x: float, y: float, z: float) -> Vector3: return Vector3(m.x + x, y, m.y + z)
	match what:
		"pillar":
			var stone := _mat(n, 7, Color("4b4954"), Color("1c1b22"))
			var foot := _mat(n, 0, Color("2b2a32"), GOLD)
			_put(n, _box, at.call(0, 0.2, 0), Vector3(1.9, 0.4, 1.9), foot)
			_put(n, _box, at.call(0, 0.5, 0), Vector3(1.6, 0.25, 1.6), foot)
			_put(n, _tube, at.call(0, 2.5, 0), Vector3(1.25, 3.9, 1.25), stone)
			for k in 4:
				var way := Vector2.from_angle(k * PI * 0.5 + PI * 0.25) * 0.6
				_put(n, _tube, at.call(way.x, 2.5, way.y), Vector3(0.34, 3.9, 0.34), stone)
			_put(n, _box, at.call(0, 4.5, 0), Vector3(1.6, 0.3, 1.6), foot)
			_put(n, _box, at.call(0, 4.8, 0), Vector3(1.9, 0.3, 1.9), foot)
			if n == Halls.BALL:
				_rooms[n].lamps.append(m + Vector2(0, 1.6))
				_put(n, _ball, at.call(0, 2.3, 0.85), Vector3(0.24, 0.46, 0.24), _mat(n, 0, LAMP, GOLD, 1.6))
		"statue":
			_statue(n, m, cells.position.x % 2 == 0)
		"books":
			_put(n, _box, at.call(0, 1.25, 0), Vector3(r.size.x - 0.2, 2.5, 1.2), _mat(n, 5, Color("2c211a"), Color("17110e")))
		"bunk":
			_put(n, _box, at.call(0, 0.3, 0), Vector3(1.6, 0.6, r.size.y - 0.4), _mat(n, 0, Color("241c19"), GOLD))
			_put(n, _box, at.call(0, 0.66, 0.35), Vector3(1.5, 0.2, r.size.y - 1.2), _mat(n, 0, Color("38101a"), GOLD))
			_put(n, _box, at.call(0, 0.7, -r.size.y * 0.5 + 0.7), Vector3(1.2, 0.24, 0.7), _mat(n, 0, Color("4a464c"), GOLD))
		"egg":
			for k in 5:
				var a := k * 1.7
				var s := 0.9 + 0.5 * fposmod(k * 0.37, 1.0)
				_put(n, _ball, at.call(cos(a) * r.size.x * 0.3, s * 0.45, sin(a) * r.size.y * 0.3), Vector3(s, s * 1.4, s), _mat(n, 0, Color("2c1645"), GOLD, 0.3))
		"crates":
			for y in cells.size.y:
				for x in cells.size.x:
					var p := Vector2(x + 0.5, y + 0.5) * 2.0 - r.size * 0.5
					var s := 1.5 + 0.35 * fposmod((x * 3 + y * 5 + cells.position.x) * 0.31, 1.0)
					var o := _put(n, _box, at.call(p.x, s * 0.5, p.y), Vector3.ONE * s, _mat(n, 2, Color("40342a"), Color("2a211b")))
					o.rotation.y = 0.12 * sin(x * 5.0 + y * 3.0)
		"boiler":
			_put(n, _box, at.call(0, 0.2, 0), Vector3(r.size.x - 0.2, 0.4, r.size.y - 0.2), _mat(n, 0, Color("2a2c30"), GOLD))
			_put(n, _tube, at.call(0, 1.5, 0), Vector3(r.size.x - 0.8, 2.4, r.size.y - 0.8), _mat(n, 6, Color("3a3338"), Color("26222a")))
			_put(n, _box, at.call(0, 1.0, r.size.y * 0.5 - 0.35), Vector3(1.2, 0.7, 0.2), _mat(n, 0, Color(1.0, 0.45, 0.12), GOLD, 2.0))
			_rooms[n].lamps.append(m + Vector2(0, r.size.y * 0.5 + 0.8))
		"seats":
			for x in cells.size.x:
				_put(n, _box, at.call((x + 0.5) * 2.0 - r.size.x * 0.5, 0.3, 0.2), Vector3(1.5, 0.6, 1.2), _mat(n, 0, Color("2a1c1e"), GOLD))
				_put(n, _box, at.call((x + 0.5) * 2.0 - r.size.x * 0.5, 0.7, 0.8), Vector3(1.5, 1.4, 0.25), _mat(n, 0, Color("211619"), GOLD))
		"gold":
			_put(n, _box, at.call(0, 0.35, 0), Vector3(r.size.x - 0.3, 0.7, r.size.y - 0.3), _mat(n, 0, Color("2a2018"), GOLD))
			for k in 34:                   # stacks of coins, the highest in the middle
				var a := k * 2.4
				var far := sqrt(k / 34.0)
				var high := 0.18 + (1.0 - far) * 0.7 + 0.22 * fposmod(k * 0.37, 1.0)
				_put(n, _tube, at.call(cos(a) * far * r.size.x * 0.4, 0.7 + high * 0.5, sin(a) * far * r.size.y * 0.36), Vector3(0.42, high, 0.42), _mat(n, 0, Color("8a6220") if k % 3 else Color("a87a2c"), GOLD, 0.12))


## Somebody in a long robe on a pedestal, black against the glass: with a sword held up before them, or with their hands together
func _statue(n: int, m: Vector2, armed: bool) -> void:
	var coal := _mat(n, 0, COAL, GOLD)
	var at := func(x: float, y: float, z: float) -> Vector3: return Vector3(m.x + x, y, m.y + z)
	for k in 3:
		_put(n, _box, at.call(0, 0.15 + k * 0.3, 0), Vector3(1.95 - k * 0.3, 0.3, 1.95 - k * 0.3), coal)
	_put(n, _box, at.call(0, 1.4, 0), Vector3(1.0, 1.0, 1.0), coal)
	_put(n, _box, at.call(0, 1.95, 0), Vector3(1.35, 0.16, 1.35), coal)
	var robe := CylinderMesh.new()
	robe.top_radius = 0.24
	robe.bottom_radius = 0.52
	robe.height = 1.9
	robe.radial_segments = 9               # few sides read as folds
	_put(n, robe, at.call(0, 2.95, 0), Vector3.ONE, coal)
	_put(n, _ball, at.call(0, 3.75, 0), Vector3(0.95, 0.6, 0.55), coal)
	_put(n, _ball, at.call(0, 4.22, 0.02), Vector3(0.42, 0.52, 0.42), coal)
	var hood := CylinderMesh.new()
	hood.top_radius = 0.02
	hood.bottom_radius = 0.3
	hood.height = 0.62
	hood.radial_segments = 9
	_put(n, hood, at.call(0, 4.38, -0.04), Vector3.ONE, coal)
	for x: float in [-1.0, 1.0]:
		var arm := _put(n, _tube, at.call(x * 0.28, 3.45, 0.3), Vector3(0.22, 0.75, 0.22), coal)
		arm.rotation = Vector3(-0.9, 0, x * 0.5)
	if armed:
		_put(n, _box, at.call(0, 3.1, 0.62), Vector3(0.13, 1.9, 0.06), coal)
		_put(n, _box, at.call(0, 3.75, 0.62), Vector3(0.7, 0.1, 0.1), coal)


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
	var wood := _mat(n, 0, Color("2a2018"), GOLD)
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
	var here := Halls.room_at(view.me_at)
	if here >= 0:
		_tone = _tone.lerp(Color(LOOKS[here][5]), 1.0 - exp(-delta * 2.0))
		_sky.set_shader_parameter("tone", _tone)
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
		for m: ShaderMaterial in o.mats:
			m.set_shader_parameter("me", view.me_at)
		var c := LAMP
		var glass := Color(LOOKS[n][5])
		for k in o.pools.size():
			view._wants.append({"id": "w%d_%d" % [n, k], "at": o.pools[k], "h": 3.4, "c": glass, "e": 2.6 * o.lit, "r": 13.0, "w": 2.8})
		for k in o.lamps.size():
			var at: Vector2 = o.lamps[k]
			fx.decal(at + Vector2(0, 0.8), Vector2(6.5, 5.0), Color(c, 0.08 * o.lit), 5, at.x)
			view._wants.append({"id": "h%d_%d" % [n, k], "at": at, "h": 2.7, "c": c, "e": 1.3 * o.lit, "r": 7.0, "w": 1.4})
	var d := Halls.spot(Halls.DOOR.get_center())
	if Halls.FOYER in _near:
		view._wants.append({"id": "h_out", "at": d, "h": 2.0, "c": Color("8fb7d6"), "e": 1.6, "r": 7.0, "w": 1.5})


func mood() -> Dictionary:
	return {"air": Color("787c94").lerp(_tone, 0.14), "light": Color("aeb8e0"), "fog": Color.BLACK, "back": Color.BLACK}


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
