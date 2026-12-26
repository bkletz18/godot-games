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
const PIPES := Color("26272d")         # what is tall and gives way when you stand behind it
const COAL := Color("17171d")          # what stands about
const WOOD := Color("2c211a")
const DARK_WOOD := Color("1c1511")
const IRON := Color("25252d")
const WAX := Color("b9a98c")
## Carpets for the eye alone: room, its cells, the cloth and the thread
const RUGS := [
	[0, Rect2(30.5, 45.2, 3.0, 7.4), "330a13", "5e3c22"], [1, Rect2(14.4, 47.3, 4.2, 2.6), "3a1518", "6a4a2a"], [1, Rect2(6.6, 48.6, 5.8, 1.9), "2c1a20", "6a4a2a"],
	[5, Rect2(30.0, 30.2, 4.0, 13.4), "2e0a18", "8a5a30"], [6, Rect2(3.0, 12.6, 6.0, 2.0), "16302a", "7a6a34"], [6, Rect2(5.0, 16.6, 6.6, 2.0), "16302a", "7a6a34"], [6, Rect2(3.4, 20.5, 6.0, 2.0), "16302a", "7a6a34"],
	[6, Rect2(5.4, 25.0, 5.0, 3.4), "16302a", "7a6a34"], [7, Rect2(55.5, 10.6, 3.0, 17.4), "2b0e17", "b08a34"], [8, Rect2(30.0, 22.4, 4.0, 6.2), "380913", "6e4f28"], [8, Rect2(29.0, 3.2, 6.0, 6.0), "380913", "6e4f28"],
	[8, Rect2(16.4, 11.0, 2.4, 10.4), "2a0914", "6e4f28"], [8, Rect2(45.2, 11.0, 2.4, 10.4), "2a0914", "6e4f28"]]
## Circles drawn on the floor: room -> where, how wide in metres
const SIGILS := {1: [Vector2(12.0, 49.9), 3.4], 2: [Vector2(9.0, 36.5), 5.0], 3: [Vector2(51.5, 48.8), 4.0], 4: [Vector2(51.5, 38.5), 4.6]}
## Chandeliers: room, where, how wide in metres
const RINGS := [[0, Vector2(28.0, 49.6), 2.6], [0, Vector2(36.0, 49.6), 2.6], [5, Vector2(27.5, 37.0), 3.0], [5, Vector2(36.5, 37.0), 3.0], [6, Vector2(7.5, 17.0), 2.4], [6, Vector2(7.5, 25.5), 2.4],
	[7, Vector2(57.0, 15.0), 2.4], [8, Vector2(22.5, 12.0), 4.0], [8, Vector2(41.5, 12.0), 4.0], [8, Vector2(22.5, 21.0), 4.0], [8, Vector2(41.5, 21.0), 4.0]]
const DEEP := -7.0                     # metres down to the stars
## floor pattern and its two colours, the walls' two colours, the colour of the glass and the second one in it, how many petals lie about, how high the walls are
const LOOKS := [
	[3, "3b3a42", "26262d", "35343d", "1f1e26", "f02f48", "3a4fd8", 0.5, 8.4], [2, "33282a", "231c1f", "322d33", "1d1a20", "c9202c", "8a3a20", 0.0, 8.4],
	[3, "332f3d", "211d2a", "302b3a", "1a1722", "a53cf0", "e0409c", 0.0, 8.4], [2, "3a3028", "28211d", "36312f", "1f1c1c", "e8862c", "b03018", 0.0, 8.4],
	[6, "34373e", "23262c", "33333a", "1c1c22", "ff5424", "ffb03c", 0.0, 8.4], [2, "332426", "22191d", "2f2c3a", "1b1924", "ff4f7c", "4a5cf0", 0.35, 8.4],
	[3, "2f3733", "1d2421", "2c3632", "171f1c", "46c878", "c8b45a", 0.0, 8.4], [3, "3a342a", "27231d", "363026", "1f1b16", "ffb63a", "e0522a", 0.0, 8.4],
	[1, "2b2933", "121118", "302c36", "19161e", "ff2f45", "3f55e8", 0.45, 11.6]]
## Rooms with roses in the corners and at the feet of columns, for the eye alone
const ROSES := {0: "b3142c", 2: "d8d2e4", 5: "b3142c", 6: "8f8b90", 8: "c01830"}

const HOLES := preload("halls.gdshader")          # the dear one: only for what fades when you stand behind it, or has cut edges
const SOLID := preload("halls_solid.gdshader")    # the same look without holes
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


## The table of random numbers that noise() in the shaders reads. Once for all of them
static func grain() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var img := Image.create(256, 256, false, Image.FORMAT_RH)
	for y in 256:
		for x in 256:
			img.set_pixel(x, y, Color(rng.randf(), 0, 0))
	var tex := ImageTexture.create_from_image(img)
	for s: Shader in [HOLES, SOLID, preload("halls_mist.gdshader")]:
		s.set_default_texture_parameter("grain", tex)


func build(v: Node3D) -> void:
	view = v
	grain()
	_tube.top_radius = 0.5
	_tube.bottom_radius = 0.5
	_tube.height = 1.0
	_tube.radial_segments = 20
	_ball.radial_segments = 12
	_ball.rings = 8
	_iron.shader = SOLID
	_iron.set_shader_parameter("a", Color("1d181b"))
	for n in Halls.ROOMS.size():
		_rooms.append({"node": Node3D.new(), "lit": 0.0, "mats": [], "lamps": [], "pools": [], "wins": _windows(n)})
		add_child(_rooms[n].node)
		_rooms[n].node.visible = false
		_shell(n)
	for p: Array in Halls.PROPS:
		_prop(p[0], p[1])
	_dress()
	for n: int in ROSES:
		_roses(n, Color(ROSES[n]))
		if LOOKS[n][7] > 0.0:
			_petals(n)
	for k in Halls.PLAQUES.size():
		var at := Halls.spot(Halls.PLAQUES[k][1])
		_put(Halls.PLAQUES[k][0], _box, Vector3(at.x, 1.9, at.y + 0.06), Vector3(2.2, 0.9, 0.12), _mat(Halls.PLAQUES[k][0], 0, GOLD, GOLD, 0.35))
		_put(Halls.PLAQUES[k][0], _box, Vector3(at.x, 1.9, at.y + 0.1), Vector3(1.9, 0.62, 0.12), _mat(Halls.PLAQUES[k][0], 0, Color("2b211a"), GOLD, 0.0))
	var out := Halls.spot(Halls.DOOR.position)      # the mat by the way out, lit from outside
	_put(Halls.FOYER, _box, Vector3(out.x + 2.0, 0.02, out.y + 1.0), Vector3(4.0, 0.06, 2.0), _mat(Halls.FOYER, 0, Color("3a4a58"), GOLD, 0.35))
	_merge()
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


## The same for the walls left and right, clear of the doors in either
func _sides(n: int) -> PackedFloat32Array:
	var r := Halls.room(n)
	var c: Rect2i = Halls.ROOMS[n].in
	var many := clampi(int(r.size.y / 8.0), 1, 6)
	var out := PackedFloat32Array()
	for k in many:
		var z := r.position.y + r.size.y * (k + 0.5) / many
		if Halls.GAPS.all(func(g: Rect2i) -> bool: return (g.end.x != c.position.x and g.position.x != c.end.x) or absf(Halls.spot(Vector2(g.get_center())).y - z) > 4.4):
			out.append(z)
	return out


func _half(n: int) -> float:
	return 3.0 if n == Halls.BALL else 2.0


func _mat(n: int, look: int, a: Color, b: Color, glow := 0.0) -> ShaderMaterial:
	var key := "%d,%d%s%s%.2f" % [n, look, a.to_html(), b.to_html(), glow]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		var tall: bool = look in [4, 5, 7] or look == 0 and a == PIPES
		m.shader = HOLES if tall or look in [8, 12, 13, 14] else SOLID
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
		var along := _sides(n)
		m.set_shader_parameter("sides", along.size())
		m.set_shader_parameter("side", along)
		m.set_shader_parameter("tone", Color(LOOKS[n][5]))
		m.set_shader_parameter("tone2", Color(LOOKS[n][6]))
		m.set_shader_parameter("petals", LOOKS[n][7])
		m.set_shader_parameter("brood", 0.6 if n == 2 else 0.0)
		if SIGILS.has(n):
			var q := Halls.spot(SIGILS[n][0])
			m.set_shader_parameter("sigil", Vector3(q.x, q.y, SIGILS[n][1]))
		m.set_shader_parameter("tall", tall)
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
	m.shader = SOLID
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
				_put(n, _box, at.call(0, 2.1, 0.8), Vector3(0.9, 0.1, 0.4), _mat(n, 0, IRON, GOLD))
				for x: float in [-0.32, 0.0, 0.32]:
					_candle(n, at.call(x, 2.15, 0.85), 0.42 if x == 0.0 else 0.28)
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


		"knight":                          # armour that stands there empty, a halberd in its hand
			var iron := _mat(n, 0, Color("3b3c46"), GOLD)
			var dark := _mat(n, 0, COAL, GOLD)
			_put(n, _box, at.call(0, 0.2, 0), Vector3(1.5, 0.4, 1.5), dark)
			_put(n, _box, at.call(0, 0.45, 0), Vector3(1.2, 0.12, 1.2), _mat(n, 0, GOLD.darkened(0.6), GOLD))
			for x: float in [-0.2, 0.2]:
				_put(n, _cone(0.16, 0.12, 1.0), at.call(x, 1.0, 0), Vector3.ONE, iron)
				_put(n, _box, at.call(x, 0.58, 0.1), Vector3(0.2, 0.14, 0.45), iron)
			_put(n, _cone(0.36, 0.3, 0.5), at.call(0, 1.6, 0), Vector3.ONE, dark)
			_put(n, _cone(0.42, 0.28, 0.8), at.call(0, 2.1, 0), Vector3(1, 1, 0.75), iron)
			for x: float in [-1.0, 1.0]:
				_put(n, _ball, at.call(x * 0.48, 2.42, 0), Vector3(0.44, 0.36, 0.44), iron)
				_beam(n, at.call(x * 0.5, 2.35, 0), at.call(x * 0.62, 1.7, 0.25), 0.2, iron)
				_put(n, _ball, at.call(x * 0.62, 1.65, 0.28), Vector3.ONE * 0.26, dark)
			_put(n, _ball, at.call(0, 2.78, 0), Vector3(0.42, 0.52, 0.46), iron)
			_put(n, _box, at.call(0, 2.8, 0.2), Vector3(0.3, 0.05, 0.1), _mat(n, 0, Color(LOOKS[n][5]), GOLD, 1.2))
			_put(n, _cone(0.0, 0.08, 0.6, 5), at.call(0, 3.25, -0.05), Vector3.ONE, _mat(n, 0, Color(LOOKS[n][5]).darkened(0.4), GOLD, 0.2))
			_beam(n, at.call(0.68, 0.5, 0.32), at.call(0.68, 4.0, 0.32), 0.09, _mat(n, 0, WOOD, GOLD))
			_put(n, _cone(0.0, 0.12, 0.7, 4), at.call(0.68, 4.3, 0.32), Vector3.ONE, iron)
			_put(n, _box, at.call(0.92, 3.8, 0.32), Vector3(0.5, 0.55, 0.05), iron)
		"hedge":                           # roses in a trough of carved stone
			_hedge(n, r)
		"hearth":
			var stone := _mat(n, 0, Color("302d33"), GOLD)
			for x: float in [-0.5, 0.5]:
				_put(n, _box, at.call(x * (r.size.x - 0.6), 1.1, -0.2), Vector3(0.6, 2.2, 1.5), stone)
			_put(n, _box, at.call(0, 2.35, -0.15), Vector3(r.size.x + 0.2, 0.4, 1.7), stone)
			_put(n, _box, at.call(0, 3.6, -0.6), Vector3(r.size.x - 0.9, 2.2, 0.8), stone)
			_put(n, _box, at.call(0, 1.1, -0.8), Vector3(r.size.x - 1.0, 2.2, 0.2), _mat(n, 0, Color("0d0a0a"), GOLD))
			for k in 5:
				_beam(n, at.call(-0.9 + k * 0.2, 0.2 + 0.1 * (k % 2), -0.4), at.call(0.2 + k * 0.2, 0.35 + 0.1 * (k % 3), 0.1), 0.24, _mat(n, 0, DARK_WOOD, GOLD))
			for k in 8:
				var x := -0.95 + k * 0.27
				_put(n, _cone(0.0, 0.22, 0.7 + 0.5 * absf(sin(k * 1.9)), 6), at.call(x, 0.75 + 0.2 * absf(sin(k * 1.9)), -0.2 + 0.12 * (k % 2)), Vector3.ONE, _mat(n, 0, LAMP if k % 2 else Color("ff6a22"), GOLD, 1.7))
			for x: float in [-1.4, -1.1, 1.0, 1.35]:
				_candle(n, at.call(x, 2.55, 0.3), 0.25 + 0.1 * absf(x))
			_put(n, _ball, at.call(0, 2.8, 0.3), Vector3(0.4, 0.45, 0.45), _mat(n, 0, Color("8a8272"), GOLD))
			for x: float in [-0.09, 0.09]:
				_put(n, _ball, at.call(x, 2.82, 0.5), Vector3(0.12, 0.13, 0.1), _mat(n, 0, Color("0c0a10"), GOLD))
			_rooms[n].lamps.append(m + Vector2(0, 1.8))
		"dummy":                           # straw on a post, for sword practice
			var straw := _mat(n, 0, Color("6a5832"), GOLD)
			var wood := _mat(n, 0, WOOD, GOLD)
			_put(n, _box, at.call(0, 0.1, 0), Vector3(1.1, 0.2, 0.2), wood)
			_put(n, _box, at.call(0, 0.1, 0), Vector3(0.2, 0.2, 1.1), wood)
			_beam(n, at.call(0, 0, 0), at.call(0, 2.6, 0), 0.16, wood)
			_beam(n, at.call(-0.9, 1.85, 0), at.call(0.9, 1.85, 0), 0.14, wood)
			_put(n, _cone(0.36, 0.28, 1.0), at.call(0, 1.5, 0), Vector3.ONE, straw)
			_put(n, _ball, at.call(0, 2.35, 0), Vector3(0.5, 0.55, 0.5), straw)
			for y: float in [1.2, 1.7]:
				_put(n, _ring(0.33, 0.04), at.call(0, y, 0), Vector3.ONE, wood)
			_put(n, _cone(0.28, 0.28, 0.06, 14), at.call(0, 1.55, 0.34), Vector3.ONE, _mat(n, 0, Color("8c1c24"), GOLD, 0.1)).rotation.x = PI * 0.5
			_beam(n, at.call(0.1, 1.5, 0.3), at.call(0.5, 1.9, 1.2), 0.07, _mat(n, 0, Color("6c6e78"), GOLD))
		"cage":                            # with what is left of somebody
			var iron := _mat(n, 0, IRON, GOLD)
			for y: float in [0.1, 1.5, 2.7]:
				_put(n, _ring(0.8, 0.06), at.call(0, y, 0), Vector3.ONE, iron)
			for k in 12:
				var way := Vector2.from_angle(k * TAU / 12.0) * 0.8
				_beam(n, at.call(way.x, 0.1, way.y), at.call(way.x, 2.7, way.y), 0.06, iron)
				if k % 2:
					_beam(n, at.call(way.x, 2.7, way.y), at.call(0, 3.5, 0), 0.05, iron)
			var bone := _mat(n, 0, Color("7d7568"), GOLD)
			_put(n, _ball, at.call(0.1, 1.15, 0), Vector3(0.36, 0.42, 0.38), bone)
			_beam(n, at.call(0, 0.15, -0.1), at.call(0.08, 1.0, -0.05), 0.12, bone)
			for y in 4:
				_put(n, _ring(0.24 - 0.02 * y, 0.03), at.call(0.05, 0.85 - y * 0.12, 0), Vector3.ONE, bone)
			for x: float in [-0.3, 0.35]:
				_beam(n, at.call(x * 0.3, 0.3, 0), at.call(x, 0.4, 0.45), 0.09, bone)
				_beam(n, at.call(x, 0.4, 0.45), at.call(x * 1.2, 0.08, 0.7), 0.08, bone)
		"stalk":                           # flesh of the brood from the floor to the vault, eyes in it
			var flesh := _mat(n, 7, Color("3a1f50"), Color("150a1f"))
			_put(n, _cone(0.42, 0.95, 1.6, 12), at.call(0, 0.8, 0), Vector3.ONE, flesh)
			_put(n, _cone(0.34, 0.42, 1.8, 12), at.call(0, 2.5, 0), Vector3.ONE, flesh)
			_put(n, _cone(0.8, 0.34, 1.6, 12), at.call(0, 4.2, 0), Vector3.ONE, flesh)
			for k in 9:
				var way := Vector2.from_angle(k * TAU / 9.0 + 0.2)
				_beam(n, at.call(way.x * 0.6, 0.7, way.y * 0.6), at.call(way.x * (1.5 + 0.5 * (k % 3)), 0.02, way.y * (1.4 + 0.4 * (k % 2))), 0.26, flesh)
				_beam(n, at.call(way.x * 0.6, 4.8, way.y * 0.6), at.call(way.x * 1.8, 6.2, way.y * 1.6), 0.16, flesh)
			for k in 8:
				var way := Vector2.from_angle(k * 2.1)
				var y := 0.9 + k * 0.42
				var far := 0.44 if y > 1.6 else 0.72
				_put(n, _ball, at.call(way.x * far, y, way.y * far), Vector3.ONE * (0.24 + 0.08 * (k % 3)), _mat(n, 0, Color("b04cff"), GOLD, 0.9))
		"pool":                            # what they hatch from
			var lip := _mat(n, 0, Color("24132f"), GOLD)
			var many := int(r.size.x + r.size.y) * 2
			for k in many:
				var way := Vector2.from_angle(k * TAU / many)
				_put(n, _ball, at.call(way.x * r.size.x * 0.46, 0.15, way.y * r.size.y * 0.46), Vector3(1.0, 0.6 + 0.25 * (k % 3), 0.9), lip)
			_put(n, _tube, at.call(0, 0.14, 0), Vector3(r.size.x * 0.9, 0.2, r.size.y * 0.9), _mat(n, 15, Color("8a2ee0"), Color("2a0a48")))
			for k in 7:
				var way := Vector2.from_angle(k * 2.4) * 0.13 * k
				_put(n, _ball, at.call(way.x * r.size.x * 0.4, 0.26, way.y * r.size.y * 0.4), Vector3.ONE * (0.2 + 0.1 * (k % 3)), _mat(n, 0, Color("b04cff"), GOLD, 0.8))
			_rooms[n].lamps.append(m)
		"vat":                             # iron on its way to the moulds
			var iron := _mat(n, 6, Color("3a3338"), Color("26222a"))
			_put(n, _tube, at.call(0, 0.6, 0), Vector3(r.size.x - 0.4, 1.2, r.size.y - 0.4), iron)
			_put(n, _ring(r.size.x * 0.5 - 0.3, 0.14), at.call(0, 1.2, 0), Vector3.ONE, _mat(n, 0, IRON, GOLD))
			_put(n, _tube, at.call(0, 1.12, 0), Vector3(r.size.x - 0.7, 0.2, r.size.y - 0.7), _mat(n, 15, Color("ff7a1c"), Color("7a1c06")))
			for k in 8:
				var way := Vector2.from_angle(k * TAU / 8.0) * (r.size.x * 0.5 - 0.15)
				_put(n, _box, at.call(way.x, 0.6, way.y), Vector3(0.22, 1.3, 0.22), _mat(n, 0, IRON, GOLD))
			for x: float in [-1.0, 1.0]:
				_beam(n, at.call(x * r.size.x * 0.5, 0, 0), at.call(x * 0.5, 4.4, 0), 0.16, _mat(n, 0, PIPES, GOLD))
			_beam(n, at.call(0, 4.4, 0), at.call(0, 2.2, 0), 0.08, _mat(n, 0, PIPES, GOLD))
			_put(n, _cone(0.42, 0.28, 0.6), at.call(0, 2.0, 0), Vector3.ONE, iron)
			_rooms[n].lamps.append(m + Vector2(0, 0.4))
		"anvil":
			var iron := _mat(n, 0, Color("3b3c46"), GOLD)
			_put(n, _cone(0.42, 0.5, 0.7), at.call(0, 0.35, 0), Vector3.ONE, _mat(n, 0, WOOD, GOLD))
			_put(n, _box, at.call(0, 0.85, 0), Vector3(0.5, 0.3, 0.4), iron)
			_put(n, _box, at.call(0, 1.1, 0), Vector3(1.0, 0.26, 0.5), iron)
			_put(n, _cone(0.0, 0.18, 0.6, 8), at.call(-0.78, 1.12, 0), Vector3.ONE, iron).rotation.z = PI * 0.5
			_put(n, _box, at.call(0.15, 1.27, 0), Vector3(0.7, 0.07, 0.12), _mat(n, 0, Color("ff7a2a"), GOLD, 1.4))
			_beam(n, at.call(0.3, 1.3, 0.1), at.call(0.8, 1.5, 0.7), 0.07, _mat(n, 0, WOOD, GOLD))
			_put(n, _box, at.call(0.3, 1.36, 0.08), Vector3(0.32, 0.18, 0.18), iron)
		"cart":
			var wood := _mat(n, 0, WOOD, GOLD)
			_put(n, _box, at.call(0, 0.9, 0), Vector3(r.size.x - 1.4, 0.14, 1.5), wood)
			for z: float in [-0.72, 0.72]:
				for y: float in [1.1, 1.4]:
					_put(n, _box, at.call(0, y, z), Vector3(r.size.x - 1.4, 0.18, 0.08), wood)
				for x: float in [-1.2, 1.2]:
					var o := _put(n, _ring(0.6, 0.07), at.call(x, 0.62, z * 1.2), Vector3.ONE, _mat(n, 0, IRON, GOLD))
					o.rotation.x = PI * 0.5
					for k in 4:
						var way := Vector2.from_angle(k * PI * 0.25) * 0.58
						_beam(n, at.call(x - way.x, 0.62 - way.y, z * 1.2), at.call(x + way.x, 0.62 + way.y, z * 1.2), 0.07, wood)
				_beam(n, at.call(r.size.x * 0.5 - 0.8, 0.9, z * 0.7), at.call(r.size.x * 0.5 + 0.3, 0.3, z * 0.5), 0.1, wood)
			for k in 9:
				var o := _put(n, _box, at.call(-1.7 + (k % 5) * 0.8, 1.25 + 0.4 * int(k / 5), 0.3 * (1 if k % 2 else -1)), Vector3.ONE * 0.62, _mat(n, 0, [Color("40342a"), Color("5a4a34"), Color("33333c")][k % 3], GOLD))
				o.rotation = Vector3(k, k * 0.7, k * 0.4)
		"harp":
			var gold := _mat(n, 0, Color("8a6a30"), GOLD, 0.06)
			_put(n, _box, at.call(0, 0.15, 0), Vector3(1.3, 0.3, 0.8), _mat(n, 0, DARK_WOOD, GOLD))
			_beam(n, at.call(-0.6, 0.2, 0), at.call(-0.6, 2.9, 0), 0.16, gold)
			_beam(n, at.call(0.55, 0.3, 0), at.call(0.35, 1.9, 0), 0.26, gold)
			var last := Vector3(0.35, 1.9, 0)
			for k in 6:
				var u := (k + 1) / 6.0
				var p := Vector3(0.35 - 0.95 * u, 1.9 + 1.0 * u + 0.3 * sin(u * TAU), 0)
				_beam(n, at.call(last.x, last.y, 0), at.call(p.x, p.y, 0), 0.14, gold)
				last = p
			for k in 9:
				var u := (k + 0.5) / 9.0
				_beam(n, at.call(0.5 - 1.0 * u, 0.3, 0), at.call(0.35 - 0.95 * u, 1.9 + u + 0.3 * sin(u * TAU), 0), 0.02, _mat(n, 0, Color("c9b98c"), GOLD, 0.3))
			_put(n, _tube, at.call(0.9, 0.35, 0.3), Vector3(0.6, 0.7, 0.6), _mat(n, 0, Color("3a1518"), GOLD))
		"clock":
			var wood := _mat(n, 0, DARK_WOOD, GOLD)
			_put(n, _box, at.call(0, 0.35, 0), Vector3(1.2, 0.7, 0.9), wood)
			_put(n, _box, at.call(0, 1.7, 0), Vector3(0.9, 2.2, 0.7), wood)
			_put(n, _box, at.call(0, 3.1, 0), Vector3(1.2, 1.1, 0.9), wood)
			_put(n, _cone(0.0, 0.8, 1.0, 4), at.call(0, 4.1, 0), Vector3.ONE, wood)
			for x: float in [-0.5, 0.5]:
				_put(n, _cone(0.0, 0.1, 0.7, 4), at.call(x, 3.95, 0.3), Vector3.ONE, wood)
			_put(n, _tube, at.call(0, 3.1, 0.46), Vector3(0.86, 0.06, 0.86), _mat(n, 0, Color("c9b98c"), GOLD, 0.45)).rotation.x = PI * 0.5
			for k in 12:
				var way := Vector2.from_angle(k * TAU / 12.0) * 0.35
				_put(n, _box, at.call(way.x, 3.1 + way.y, 0.5), Vector3(0.05, 0.05, 0.03), wood)
			_beam(n, at.call(0, 3.1, 0.52), at.call(0.05, 3.4, 0.52), 0.04, wood)
			_beam(n, at.call(0, 3.1, 0.52), at.call(-0.2, 3.02, 0.52), 0.05, wood)
			_put(n, _box, at.call(0, 1.7, 0.36), Vector3(0.6, 1.7, 0.03), _mat(n, 0, Color("0d0b10"), GOLD))
			_beam(n, at.call(0, 2.5, 0.4), at.call(0.12, 1.4, 0.4), 0.04, _mat(n, 0, GOLD, GOLD, 0.2))
			_put(n, _ball, at.call(0.12, 1.3, 0.4), Vector3(0.3, 0.3, 0.08), _mat(n, 0, GOLD, GOLD, 0.35))
		"fountain":                        # an angel over three basins, and what runs in them is red
			var stone := _mat(n, 0, Color("2f2d37"), GOLD)
			var water := _mat(n, 15, Color(LOOKS[n][5]), Color(LOOKS[n][5]).darkened(0.8))
			for k in 8:                      # an eight-sided rim
				var a0 := (k + 0.5) * TAU / 8.0
				var o := _put(n, _box, at.call(cos(a0) * 2.55, 0.4, sin(a0) * 2.55), Vector3(0.45, 0.8, 2.3), stone)
				o.rotation.y = -a0
				_put(n, _box, at.call(cos(a0 + PI / 8.0) * 2.75, 0.5, sin(a0 + PI / 8.0) * 2.75), Vector3(0.5, 1.0, 0.5), stone)
				_put(n, _ball, at.call(cos(a0 + PI / 8.0) * 2.75, 1.15, sin(a0 + PI / 8.0) * 2.75), Vector3.ONE * 0.36, stone)
			_put(n, _tube, at.call(0, 0.45, 0), Vector3(4.9, 0.1, 4.9), water)
			_put(n, _cone(0.4, 0.6, 1.4), at.call(0, 0.7, 0), Vector3.ONE, stone)
			_put(n, _cone(1.5, 0.4, 0.5, 16), at.call(0, 1.5, 0), Vector3.ONE, stone)
			_put(n, _tube, at.call(0, 1.74, 0), Vector3(2.7, 0.06, 2.7), water)
			for k in 10:                     # it falls from the upper basin
				var way := Vector2.from_angle(k * TAU / 10.0)
				_beam(n, at.call(way.x * 1.45, 1.7, way.y * 1.45), at.call(way.x * 1.75, 0.45, way.y * 1.75), 0.07, water)
			_put(n, _cone(0.3, 0.45, 0.6), at.call(0, 2.0, 0), Vector3.ONE, stone)
			_put(n, _cone(0.2, 0.42, 1.5), at.call(0, 3.0, 0), Vector3.ONE, stone)
			_put(n, _ball, at.call(0, 4.0, 0), Vector3(0.4, 0.5, 0.4), stone)
			for x: float in [-1.0, 1.0]:     # wings of five feathers
				_beam(n, at.call(x * 0.2, 3.5, 0.1), at.call(x * 0.1, 3.0, 0.5), 0.16, stone)
				for k in 5:
					_beam(n, at.call(x * 0.12, 3.5, -0.15), at.call(x * (0.7 + 0.28 * k), 4.7 - 0.42 * k, -0.3), 0.2 - 0.02 * k, stone)
			_rooms[n].lamps.append(m)
		"fire":                            # a bowl of coals on three legs
			var iron := _mat(n, 0, IRON, GOLD)
			for k in 3:
				var way := Vector2.from_angle(k * TAU / 3.0 + 0.5)
				var leg := _put(n, _box, at.call(way.x * 0.42, 0.7, way.y * 0.42), Vector3(0.1, 1.5, 0.1), iron)
				leg.rotation = Vector3(way.y * 0.28, 0, -way.x * 0.28)
			_put(n, _tube, at.call(0, 0.5, 0), Vector3(0.7, 0.06, 0.7), iron)
			_put(n, _cone(0.75, 0.35, 0.5), at.call(0, 1.5, 0), Vector3.ONE, iron)
			for k in 6:
				var way := Vector2.from_angle(k * 2.4) * 0.2 * sqrt(float(k))
				_put(n, _ball, at.call(way.x, 1.8, way.y), Vector3.ONE * 0.36, _mat(n, 0, Color("ff5a1c"), GOLD, 1.1))
			for k in 4:
				var way := Vector2.from_angle(k * 2.0) * 0.16
				_put(n, _cone(0.0, 0.17, 0.95 - k * 0.14), at.call(way.x, 2.15 - k * 0.05, way.y), Vector3.ONE, _mat(n, 0, LAMP, GOLD, 1.7))
			_rooms[n].lamps.append(m + Vector2(0, 0.6))
		"candles":                         # a tall holder with five arms, and candles about its foot
			var iron := _mat(n, 0, GOLD.darkened(0.45), GOLD)
			_put(n, _tube, at.call(0, 0.08, 0), Vector3(0.9, 0.16, 0.9), iron)
			_put(n, _tube, at.call(0, 1.3, 0), Vector3(0.12, 2.4, 0.12), iron)
			_put(n, _box, at.call(0, 2.05, 0), Vector3(1.5, 0.08, 0.08), iron)
			_put(n, _box, at.call(0, 2.05, 0), Vector3(0.08, 0.08, 1.2), iron)
			for c: Vector2 in [Vector2.ZERO, Vector2(-0.75, 0), Vector2(0.75, 0), Vector2(0, 0.6), Vector2(-0.38, 0)]:
				_candle(n, at.call(c.x, 2.5 if c == Vector2.ZERO else 2.1, c.y), 0.4)
			for k in 7:
				var way := Vector2.from_angle(k * 0.9 + 0.3) * (0.62 + 0.2 * (k % 2))
				_candle(n, at.call(way.x, 0.0, way.y), 0.2 + 0.17 * (k * 3 % 4))
			_rooms[n].lamps.append(m + Vector2(0, 0.8))
		"pew":
			var wood := _mat(n, 0, WOOD, GOLD)
			_put(n, _box, at.call(0, 0.55, 0.1), Vector3(r.size.x - 0.3, 0.14, 0.8), wood)
			_put(n, _box, at.call(0, 0.85, 0.55), Vector3(r.size.x - 0.3, 1.2, 0.12), _mat(n, 0, DARK_WOOD, GOLD))
			for x: float in [-0.5, 0.0, 0.5]:
				_put(n, _box, at.call(x * (r.size.x - 0.4), 0.55, 0.15), Vector3(0.16, 1.1, 0.95), wood)
		"table", "feast", "desk":
			_table(n, r, what)
		"rack":                            # swords and spears against a frame
			var wood := _mat(n, 0, WOOD, GOLD)
			var steel := _mat(n, 0, Color("6c6e78"), GOLD)
			for y: float in [0.5, 1.7]:
				_put(n, _box, at.call(0, y, 0), Vector3(r.size.x - 0.4, 0.14, 0.3), wood)
			for x: float in [-0.5, 0.5]:
				_put(n, _box, at.call(x * (r.size.x - 0.5), 1.0, 0), Vector3(0.18, 2.0, 0.5), wood)
			for k in int(r.size.x * 1.8):
				var x := -r.size.x * 0.5 + 0.55 + k * 0.52
				var long := 2.7 if k % 3 == 0 else 1.7
				var o := _put(n, _box, at.call(x, long * 0.5 + 0.1, 0.22), Vector3(0.09 if k % 3 == 0 else 0.15, long, 0.05), wood if k % 3 == 0 else steel)
				o.rotation.x = -0.12
				if k % 3 == 0:
					_put(n, _cone(0.0, 0.13, 0.5), at.call(x, long + 0.25, 0.06), Vector3.ONE, steel)
				else:
					_put(n, _box, at.call(x, 1.55, 0.1), Vector3(0.45, 0.08, 0.1), _mat(n, 0, GOLD, GOLD))
		"barrels":
			for k in cells.size.x * cells.size.y * 2 + 1:
				var p := Vector2(0.45 * (1 if k % 2 else -1), (k * 0.85 - cells.size.y * 0.85) if cells.size.y > 1 else (0.35 if k % 2 else -0.4))
				if k == 2 and cells.size.y == 1:
					p = Vector2(0.0, -0.05)
				var y := 1.95 if k == 2 and cells.size.y == 1 else 0.62
				_barrel(n, at.call(p.x, y, p.y))
		"sacks":
			for k in 6:
				var way := Vector2.from_angle(k * 1.3) * (0.55 if k < 4 else 0.2)
				var o := _put(n, _ball, at.call(way.x, 0.35 if k < 4 else 0.85, way.y), Vector3(0.95, 0.72, 0.75), _mat(n, 0, Color("4a3f30") if k % 2 else Color("3b3428"), GOLD))
				o.rotation.y = k * 1.1
				_put(n, _cone(0.12, 0.05, 0.2), at.call(way.x, 0.75 if k < 4 else 1.25, way.y), Vector3.ONE, _mat(n, 0, Color("5a4d3a"), GOLD))
		"shelf":                           # jars that glow a little in the colour of the room
			var wood := _mat(n, 0, WOOD, GOLD)
			for x: float in [-0.5, 0.5]:
				_put(n, _box, at.call(x * (r.size.x - 0.4), 1.2, 0), Vector3(0.16, 2.4, 0.9), wood)
			for y in 3:
				_put(n, _box, at.call(0, 0.25 + y * 0.85, 0), Vector3(r.size.x - 0.4, 0.1, 0.9), wood)
				for k in int(r.size.x * 1.5):
					var s := 0.3 + 0.2 * fposmod((k * 5 + y * 3) * 0.37, 1.0)
					var glass := (k * 7 + y) % 4 == 0
					_put(n, _tube, at.call(-r.size.x * 0.5 + 0.6 + k * 0.62, 0.3 + y * 0.85 + s * 0.6, 0.1), Vector3(s, s * 1.2, s), _mat(n, 0, Color(LOOKS[n][5]).darkened(0.35) if glass else Color("2f3138"), GOLD, 0.5 if glass else 0.0))
		"cocoon":                          # somebody the brood keeps for later, spun to the ground
			var silk := _mat(n, 0, Color("5b5468"), GOLD)
			_put(n, _ball, at.call(0, 1.5, 0), Vector3(1.05, 2.7, 0.95), silk)
			_put(n, _ball, at.call(0.05, 2.7, 0), Vector3(0.62, 0.8, 0.62), silk)
			for k in 5:
				_put(n, _tube, at.call(0, 0.6 + k * 0.45, 0), Vector3(0.95 + 0.13 * sin(k * 1.4 + 0.4), 0.06, 0.88 + 0.12 * sin(k * 1.4 + 0.4)), _mat(n, 0, Color("8a829a"), GOLD))
			for k in 6:
				var way := Vector2.from_angle(k * TAU / 6.0 + 0.2)
				_beam(n, at.call(way.x * 0.2, 2.6, way.y * 0.2), at.call(way.x * 1.6, 0.0, way.y * 1.3), 0.05, silk)
			_put(n, _ball, at.call(0, 1.5, 0.12), Vector3(0.6, 1.4, 0.8), _mat(n, 0, Color("7a2fc0"), GOLD, 0.35))
		"ribs":                            # what is left of something big
			var bone := _mat(n, 0, Color("7d7568"), GOLD)
			_put(n, _tube, at.call(0, 0.28, 0), Vector3(0.36, r.size.x - 0.6, 0.36), bone).rotation.z = PI * 0.5
			for k in int(r.size.x * 1.2):
				var x := -r.size.x * 0.5 + 0.7 + k * 0.78
				var s := 0.75 + 0.45 * sin(PI * (k + 0.5) / (r.size.x * 1.2))
				for z: float in [-1.0, 1.0]:
					_beam(n, at.call(x, 0.3, 0), at.call(x, 0.95 * s, z * 0.85 * s), 0.13, bone)
					_beam(n, at.call(x, 0.95 * s, z * 0.85 * s), at.call(x + 0.1, 1.9 * s, z * 0.62 * s), 0.11, bone)
					_beam(n, at.call(x + 0.1, 1.9 * s, z * 0.62 * s), at.call(x + 0.2, 2.35 * s, z * 0.15), 0.08, bone)
			_put(n, _ball, at.call(r.size.x * 0.5 - 0.3, 0.55, 0.1), Vector3(1.1, 0.9, 0.85), bone)
			for z: float in [-0.2, 0.25]:
				_put(n, _ball, at.call(r.size.x * 0.5 + 0.02, 0.65, 0.2 + z), Vector3(0.25, 0.28, 0.22), _mat(n, 0, Color("0c0a10"), GOLD))
		"organ":
			_organ(n, r)
		"piano":
			var wood := _mat(n, 0, Color("120f13"), GOLD)
			_put(n, _box, at.call(0.2, 1.15, -0.3), Vector3(3.0, 0.5, 2.4), wood)
			_put(n, _tube, at.call(-0.4, 1.15, -1.0), Vector3(2.2, 0.5, 1.8), wood)
			_put(n, _box, at.call(0.2, 1.05, 1.1), Vector3(3.0, 0.2, 0.6), wood)
			_put(n, _box, at.call(0.2, 1.18, 1.15), Vector3(2.7, 0.07, 0.42), _mat(n, 0, Color("a39c90"), GOLD))
			for k in 12:
				_put(n, _box, at.call(-1.0 + k * 0.22, 1.24, 1.05), Vector3(0.08, 0.06, 0.24), wood)
			var lid := _put(n, _box, at.call(-0.5, 2.1, -0.4), Vector3(2.4, 0.08, 2.4), wood)
			lid.rotation.z = -0.7
			for p: Vector2 in [Vector2(-1.2, -1.2), Vector2(1.5, -1.2), Vector2(-1.1, 1.1), Vector2(1.5, 1.1)]:
				_put(n, _tube, at.call(p.x, 0.5, p.y), Vector3(0.2, 1.0, 0.2), wood)
			for x: float in [-1.0, 1.4]:
				_candle(n, at.call(x, 1.4, 0.6), 0.35)
		"coal":
			var black := _mat(n, 0, Color("1b1a20"), GOLD)
			for k in int(r.get_area() * 2.6):
				var way := Vector2.from_angle(k * 2.4) * sqrt((k + 0.5) / (r.get_area() * 2.6))
				var high := (1.0 - way.length()) * 1.5 * minf(1.0, r.size.y * 0.35)
				var o := _put(n, _box, at.call(way.x * r.size.x * 0.44, high * 0.7 + 0.2, way.y * r.size.y * 0.42), Vector3.ONE * (0.55 + 0.3 * fposmod(k * 0.41, 1.0)), _mat(n, 0, Color("ff4a14"), GOLD, 0.7) if k % 13 == 5 else black)
				o.rotation = Vector3(k * 1.3, k * 0.7, k * 2.1)
		"pump":                            # tubes, wheels and dials
			var iron := _mat(n, 6, Color("3a3338"), Color("26222a"))
			_put(n, _box, at.call(0, 0.8, 0), Vector3(r.size.x - 0.5, 1.6, r.size.y - 0.5), iron)
			for k in 3:
				var p := (r.size - Vector2.ONE * 0.9) * (k * 0.5 - 0.5) * (Vector2(1, 0) if r.size.x > r.size.y else Vector2(0, 1))
				_put(n, _tube, at.call(p.x, 2.0, p.y), Vector3(0.42, 1.2 + 0.5 * (k % 2), 0.42), _mat(n, 0, Color("5a3a22"), GOLD))
				_put(n, _ball, at.call(p.x, 2.6 + 0.25 * (k % 2), p.y), Vector3.ONE * 0.5, _mat(n, 0, Color("6e4a2a"), GOLD))
				var dial := _put(n, _tube, at.call(p.x, 1.1, r.size.y * 0.5 - 0.22), Vector3(0.44, 0.1, 0.44), _mat(n, 0, Color("ffc070"), GOLD, 0.7))
				dial.rotation.x = PI * 0.5
		"globe":                           # rings about a small sun
			var brass := _mat(n, 0, Color("8a6a30"), GOLD, 0.08)
			var s := r.size.x * 0.5
			_put(n, _cone(0.12, 0.45 * s, 0.9), at.call(0, 0.45, 0), Vector3.ONE, _mat(n, 0, WOOD, GOLD))
			for k in 3:
				var o := _put(n, _ring(0.62 * s + 0.12 * s * k, 0.05 + 0.02 * s), at.call(0, 0.9 + s, 0), Vector3.ONE, brass)
				o.rotation = Vector3(0.5 + k * 0.7, 0, 0.3 + k * 0.9)
			_put(n, _ball, at.call(0, 0.9 + s, 0), Vector3.ONE * 0.5 * s, _mat(n, 0, Color("ffd27a"), GOLD, 1.0))
			for k in 4:
				var way := Vector2.from_angle(k * 1.9) * (0.5 + 0.12 * k) * s
				_put(n, _ball, at.call(way.x, 0.9 + s + 0.3 * s * sin(k * 2.0), way.y), Vector3.ONE * (0.14 + 0.05 * (k % 3)) * s, _mat(n, 0, [Color("7a3cc0"), Color("3c6ac0"), Color("b04a3a"), Color("58a070")][k], GOLD, 0.4))
			_rooms[n].lamps.append(m + Vector2(0, s + 0.4))
		"case":                            # a treasure on a cushion between four thin posts
			_put(n, _box, at.call(0, 0.55, 0), Vector3(1.4, 1.1, 1.4), _mat(n, 0, Color("231d20"), GOLD))
			_put(n, _box, at.call(0, 1.15, 0), Vector3(1.6, 0.12, 1.6), _mat(n, 0, GOLD, GOLD, 0.05))
			_put(n, _ball, at.call(0, 1.3, 0), Vector3(1.0, 0.35, 1.0), _mat(n, 0, Color("5a1024"), GOLD, 0.1))
			for x: float in [-0.68, 0.68]:
				for z: float in [-0.68, 0.68]:
					_put(n, _box, at.call(x, 1.85, z), Vector3(0.06, 1.3, 0.06), _mat(n, 0, GOLD, GOLD, 0.05))
				_put(n, _box, at.call(x, 2.5, 0), Vector3(0.06, 0.06, 1.4), _mat(n, 0, GOLD, GOLD, 0.05))
				_put(n, _box, at.call(0, 2.5, x), Vector3(1.4, 0.06, 0.06), _mat(n, 0, GOLD, GOLD, 0.05))
			if (cells.position.x + cells.position.y) % 2 == 0:      # a crown
				_put(n, _ring(0.3, 0.07), at.call(0, 1.6, 0), Vector3(1, 1.6, 1), _mat(n, 0, Color("d8a030"), GOLD, 0.35))
				for k in 7:
					var way := Vector2.from_angle(k * TAU / 7.0) * 0.3
					_put(n, _cone(0.0, 0.08, 0.34), at.call(way.x, 1.82, way.y), Vector3.ONE, _mat(n, 0, Color("d8a030"), GOLD, 0.35))
			else:                              # or a stone
				_put(n, _cone(0.0, 0.3, 0.42, 6), at.call(0, 1.95, 0), Vector3.ONE, _mat(n, 0, Color("ff3355"), GOLD, 0.8))
				_put(n, _cone(0.3, 0.0, 0.3, 6), at.call(0, 1.59, 0), Vector3.ONE, _mat(n, 0, Color("c01838"), GOLD, 0.6))
		"chest":
			var wood := _mat(n, 0, WOOD, GOLD)
			var band := _mat(n, 0, GOLD, GOLD, 0.05)
			_put(n, _box, at.call(0, 0.45, 0.1), Vector3(1.7, 0.9, 1.1), wood)
			_put(n, _box, at.call(0, 1.3, -0.55), Vector3(1.7, 1.0, 0.25), wood).rotation.x = -0.25
			for x: float in [-0.6, 0.6]:
				_put(n, _box, at.call(x, 0.46, 0.1), Vector3(0.14, 0.94, 1.16), band)
				_put(n, _box, at.call(x, 1.3, -0.53), Vector3(0.14, 1.04, 0.29), band).rotation.x = -0.25
			for k in 11:
				var way := Vector2.from_angle(k * 2.4) * 0.09 * k
				_put(n, _ball, at.call(way.x * 0.75, 0.98 - 0.012 * k, 0.1 + way.y * 0.4), Vector3(0.34, 0.2, 0.34), _mat(n, 0, Color("a87a2c"), GOLD, 0.15))


func _hedge(n: int, r: Rect2) -> void:
	var m := r.get_center()
	var stone := _mat(n, 0, Color("2b2a33"), GOLD)
	var size := r.size - Vector2.ONE * 0.5
	_put(n, _box, Vector3(m.x, 0.3, m.y), Vector3(size.x, 0.6, size.y), stone)
	_put(n, _box, Vector3(m.x, 0.62, m.y), Vector3(size.x + 0.2, 0.12, size.y + 0.2), stone)
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			_put(n, _box, Vector3(m.x + x * size.x, 0.45, m.y + z * size.y), Vector3(0.34, 0.9, 0.34), stone)
			_put(n, _ball, Vector3(m.x + x * size.x, 1.0, m.y + z * size.y), Vector3.ONE * 0.3, stone)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(m.x * 3.0 + m.y)
	var leaf := _mat(n, 9, Color("16301f"), GOLD)
	var rose := _mat(n, 9, Color(ROSES.get(n, "b3142c")), GOLD, 0.06)
	for k in int(size.x * size.y * 5.0):
		var p := Vector2(rng.randf_range(-0.48, 0.48), rng.randf_range(-0.46, 0.46)) * size
		var high := 0.75 + 0.55 * rng.randf() * (1.0 - 1.2 * absf(p.y / size.y if size.x > size.y else p.x / size.x))
		var red := k % 3 == 0
		var o := _put(n, _rose(), Vector3(m.x + p.x, high + (0.14 if red else 0.0), m.y + p.y), Vector3.ONE * rng.randf_range(0.5, 0.75) * (1.0 if red else 1.5), rose if red else leaf)
		o.rotation = Vector3(rng.randf_range(-0.3, 0.6), rng.randf() * TAU, 0)


func _cone(top: float, foot: float, high: float, sides := 9) -> Mesh:
	var o := CylinderMesh.new()
	o.top_radius = top
	o.bottom_radius = foot
	o.height = high
	o.radial_segments = sides
	o.rings = 1
	return o


func _ring(wide: float, thick: float) -> Mesh:
	var o := TorusMesh.new()
	o.inner_radius = wide - thick
	o.outer_radius = wide + thick
	o.rings = 28
	o.ring_segments = 6
	return o


## A thin stick from one place to another
func _beam(n: int, from: Vector3, to: Vector3, thick: float, mat: Material) -> void:
	var o := _put(n, _cone(thick * 0.5, thick * 0.5, 1.0, 5), Vector3.ZERO, Vector3.ONE, mat)
	var up := (to - from).normalized()
	var over := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	o.transform = Transform3D(Basis(over, up * from.distance_to(to), over.cross(up)), (from + to) * 0.5)


func _candle(n: int, foot: Vector3, high: float) -> void:
	_put(n, _cone(0.07, 0.085, high, 6), foot + Vector3(0, high * 0.5, 0), Vector3.ONE, _mat(n, 0, WAX, GOLD, 0.12))
	_put(n, _cone(0.0, 0.06, 0.24, 5), foot + Vector3(0, high + 0.12, 0), Vector3.ONE, _mat(n, 0, LAMP, GOLD, 1.7))


func _barrel(n: int, at: Vector3) -> void:
	var wood := _mat(n, 0, Color("3a2a1e"), GOLD)
	_put(n, _cone(0.4, 0.5, 0.65, 10), at + Vector3(0, 0.32, 0), Vector3.ONE, wood)
	_put(n, _cone(0.5, 0.4, 0.6, 10), at - Vector3(0, 0.3, 0), Vector3.ONE, wood)
	for y: float in [-0.42, 0.0, 0.42]:
		_put(n, _tube, at + Vector3(0, y, 0), Vector3(1.02 - 0.12 * absf(y) * 2.0, 0.09, 1.02 - 0.12 * absf(y) * 2.0), _mat(n, 0, IRON, GOLD))


## A table with what lies on it. "feast": along a wall with cloth, plates and goblets, "table": dice and mugs, "desk": an open book
func _table(n: int, r: Rect2, what: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(r.position.x * 7.0 + r.position.y)
	var m := r.get_center()
	var wood := _mat(n, 0, WOOD, GOLD)
	var long := r.size.x > r.size.y
	var size := r.size - (Vector2(0.5, 0.7) if long else Vector2(0.7, 0.5))
	_put(n, _box, Vector3(m.x, 0.98, m.y), Vector3(size.x, 0.14, size.y), wood)
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			_put(n, _box, Vector3(m.x + x * (size.x - 0.3), 0.46, m.y + z * (size.y - 0.3)), Vector3(0.2, 0.92, 0.2), wood)
	if what == "desk":
		for x: float in [-1.0, 1.0]:
			var page := _put(n, _box, Vector3(m.x + x * 0.36, 1.12, m.y), Vector3(0.7, 0.05, 0.9), _mat(n, 0, Color("8f8468"), GOLD, 0.08))
			page.rotation.z = x * 0.16
		for k in 5:
			var pile := Vector2(-1.35, -0.1) if k < 3 else Vector2(1.3, 0.2)
			var o := _put(n, _box, Vector3(m.x + pile.x, 1.12 + 0.16 * (k % 3), m.y + pile.y), Vector3(0.75, 0.15, 0.55), _mat(n, 0, [Color("4a1620"), Color("1c3a30"), Color("3a2c18")][k % 3], GOLD))
			o.rotation.y = rng.randf_range(-0.4, 0.4)
		_candle(n, Vector3(m.x + 0.85, 1.05, m.y - 0.3), 0.4)
		_candle(n, Vector3(m.x - 0.75, 1.05, m.y - 0.4), 0.26)
		_put(n, _box, Vector3(m.x, 0.55, m.y + 1.0), Vector3(0.8, 0.12, 0.7), wood)      # its chair
		_put(n, _box, Vector3(m.x, 0.95, m.y + 1.32), Vector3(0.8, 1.5, 0.1), _mat(n, 0, DARK_WOOD, GOLD))
		_rooms[n].lamps.append(m + Vector2(0.6, 0.7))
		return
	if what == "feast":
		_put(n, _box, Vector3(m.x, 1.06, m.y), Vector3(size.x * 0.62, 0.04, size.y + 0.1) if not long else Vector3(size.x + 0.1, 0.04, size.y * 0.62), _mat(n, 0, Color("520d1a"), GOLD, 0.08))
	var many := int((size.x if long else size.y) / 0.95)
	for k in many:
		var u := (k + 0.5) / many - 0.5
		for s: float in [-1.0, 1.0]:
			var p := m + (Vector2(u * size.x, s * size.y * 0.32) if long else Vector2(s * size.x * 0.32, u * size.y))
			_put(n, _tube, Vector3(p.x, 1.09, p.y), Vector3(0.42, 0.04, 0.42), _mat(n, 0, Color("6d6a72"), GOLD))
			if rng.randf() < 0.7:
				var cup := p + Vector2(rng.randf_range(-0.1, 0.1), rng.randf_range(0.2, 0.3))
				_put(n, _cone(0.1, 0.04, 0.26, 7), Vector3(cup.x, 1.2, cup.y), Vector3.ONE, _mat(n, 0, GOLD, GOLD, 0.1))
			if rng.randf() < 0.45:
				_put(n, _ball, Vector3(p.x, 1.18, p.y), Vector3(0.3, 0.2, 0.24), _mat(n, 0, Color("6a3a20"), GOLD))
		if k % 2 == 1:
			var p := m + (Vector2(u * size.x, 0) if long else Vector2(0, u * size.y))
			for t in 3:
				_candle(n, Vector3(p.x + (t - 1) * 0.16, 1.08, p.y + 0.1 * (t % 2)), 0.25 + 0.14 * (t % 2))
	for k in many:                         # stools or chairs on the open side
		var u := (k + 0.5) / many - 0.5
		if long:
			_put(n, _tube, Vector3(m.x + u * size.x, 0.35, m.y + r.size.y * 0.5 + 0.15), Vector3(0.6, 0.7, 0.6), wood)
	_rooms[n].lamps.append(m + (Vector2(0, 1.0) if long else Vector2(1.2 if m.x < Halls.room(n).get_center().x else -1.2, 0)))


## Pipes from floor to vault along the wall on the left, the longest in the middle
func _organ(n: int, r: Rect2) -> void:
	var m := r.get_center()
	var wood := _mat(n, 0, DARK_WOOD, GOLD)
	_put(n, _box, Vector3(r.position.x + 0.8, 1.0, m.y), Vector3(1.6, 2.0, r.size.y - 0.2), wood)
	_put(n, _box, Vector3(r.position.x + 1.65, 1.0, m.y), Vector3(0.6, 0.16, 2.6), _mat(n, 0, Color("a39c90"), GOLD))
	_put(n, _box, Vector3(r.position.x + 1.55, 1.3, m.y), Vector3(0.4, 0.14, 2.6), _mat(n, 0, Color("a39c90"), GOLD))
	var many := 17
	for k in many:
		var u := (k + 0.5) / many - 0.5
		var high := 2.2 + 3.6 * pow(absf(cos(u * TAU)), 1.5)
		var z := m.y + u * (r.size.y - 0.8)
		_put(n, _cone(0.18, 0.18, high, 8), Vector3(r.position.x + 0.7 + 0.25 * (k % 2), 2.0 + high * 0.5, z), Vector3.ONE, _mat(n, 0, Color("8d8064") if k % 2 else Color("6c6250"), GOLD, 0.05))
		_put(n, _box, Vector3(r.position.x + 0.9 + 0.25 * (k % 2), 2.6, z), Vector3(0.12, 0.3, 0.2), _mat(n, 0, Color("0c0a0e"), GOLD))
	for z: float in [-0.5, 0.0, 0.5]:
		_put(n, _box, Vector3(r.position.x + 0.7, 3.4 if z else 2.6, m.y + z * (r.size.y - 0.4)), Vector3(1.0, 3.4 if z else 1.2, 0.3), wood)
		_put(n, _cone(0.0, 0.32, 1.6, 6), Vector3(r.position.x + 0.7, 5.9 if z else 8.4, m.y + z * (r.size.y - 0.4)), Vector3.ONE, wood)
	for z: float in [-1.6, 1.6]:
		_candle(n, Vector3(r.position.x + 1.7, 1.1, m.y + z), 0.35)
	_rooms[n].lamps.append(m + Vector2(1.6, 0))


## What nobody bumps into: carpets, chandeliers, banners and ribs on the walls, webs in the corners, candles and rubble along the edges
func _dress() -> void:
	for k in RUGS.size():
		var g: Array = RUGS[k]
		var n: int = g[0]
		var r := Rect2(Halls.spot(g[1].position), g[1].size * 2.0)
		var mat: ShaderMaterial = _mat(n, 12, Color(g[2]), Color(g[3])).duplicate()
		mat.set_shader_parameter("rug", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
		_rooms[n].mats.append(mat)
		_put(n, _box, Vector3(r.get_center().x, 0.015, r.get_center().y), Vector3(r.size.x, 0.03, r.size.y), mat)
	for g: Array in RINGS:
		_chandelier(g[0], Halls.spot(g[1]), g[2])
	var cloth := QuadMesh.new()
	cloth.size = Vector2(1.5, 4.4)
	for n in Halls.ROOMS.size():
		var rng := RandomNumberGenerator.new()
		rng.seed = n + 7
		var r := Halls.room(n)
		var c: Rect2i = Halls.ROOMS[n].in
		var stone := _mat(n, 0, Color(LOOKS[n][3]).darkened(0.2), GOLD)
		var high: float = LOOKS[n][8]
		var banner := _mat(n, 13, Color(LOOKS[n][5]).darkened(0.62), GOLD)
		for x: float in [r.position.x, r.end.x]:      # stone ribs between the windows of the side walls, a banner on every other
			var way := 1.0 if x == r.position.x else -1.0
			var many := clampi(int(r.size.y / 8.0), 1, 6)
			for k in many + 1:
				var z := clampf(r.position.y + r.size.y * k / many, r.position.y + 0.4, r.end.y - 0.4)
				if Halls.GAPS.any(func(g: Rect2i) -> bool: return (g.end.x == c.position.x or g.position.x == c.end.x) and absf(Halls.spot(Vector2(g.get_center())).y - z) < 3.2):
					continue
				_put(n, _box, Vector3(x + way * 0.2, high * 0.5, z), Vector3(0.5, high, 0.7), stone)
				_put(n, _box, Vector3(x + way * 0.35, 0.3, z), Vector3(0.8, 0.6, 1.0), stone)
				_put(n, _box, Vector3(x + way * 0.3, high - 1.0, z), Vector3(0.8, 0.4, 1.0), stone)
				if k > 0 and k < many and n not in [2, 4]:
					var o := _put(n, cloth, Vector3(x + way * 0.5, 4.6, z), Vector3.ONE, banner)
					o.rotation.y = PI * 0.5 * way
		for z: float in [r.position.y + 0.12]:
			for x: float in [r.position.x + 0.05, r.end.x - 0.05]:      # a web where two walls meet
				var way := 1.0 if x < r.get_center().x else -1.0
				_web(n, Vector3(x, high - 0.6, z), Vector3(way, 0, 0), Vector3.DOWN, rng.randf_range(1.6, 2.6) * (1.5 if n == 2 else 1.0))
				_web(n, Vector3(x, high - 0.6, z), Vector3(0, 0, 1), Vector3.DOWN, rng.randf_range(1.6, 2.6) * (1.5 if n == 2 else 1.0))
		if n == 2:                             # the brood has spun over the floor too
			for q: Array in [[r.position, Vector2(1, 1)], [r.end, Vector2(-1, -1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 1)], [Vector2(r.position.x, r.end.y), Vector2(1, -1)]]:
				for k in 2:
					_web(n, Vector3(q[0].x, 0.12 + k * 0.5, q[0].y), Vector3(q[1].x, 0.12 * k, 0), Vector3(0, 0.12 * k, q[1].y), 6.5 - k * 2.0)
		if n == 4:
			_pipes(n, r)
		_scatter(n, r, rng)
		_walls(n, r)
		_life(n, r)
		if n not in [2, 4]:                    # groups of candles in the corners and at the feet of statues
			var groups: Array[Vector2] = [Vector2(r.position.x + 1.0, r.end.y - 1.0), Vector2(r.end.x - 1.0, r.end.y - 1.0)]
			for p: Array in Halls.PROPS:
				if p[0] == "statue" and c.encloses(p[1]):
					groups.append(Halls.spot(Vector2(p[1].position) + Vector2(0.5, 0.5)) + Vector2(0.9, 1.0))
			for q: Vector2 in groups:
				for k in 6:
					var at := q + Vector2(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.35, 0.35))
					_candle(n, Vector3(at.x, 0.0, at.y), rng.randf_range(0.12, 0.6))


## Carved shafts beside every window with a spire on each, a frieze over them, arches from column to column, and spikes on the low wall in front
func _walls(n: int, r: Rect2) -> void:
	var stone := _mat(n, 0, Color(LOOKS[n][3]).darkened(0.1), GOLD)
	var dark := _mat(n, 0, Color(LOOKS[n][4]), GOLD)
	var z := r.position.y + 0.18
	var half := _half(n)
	for x: float in _rooms[n].wins:
		for way: float in [-1.0, 1.0]:
			var at := x + way * (half + 0.42)
			_put(n, _tube, Vector3(at, 2.9, z), Vector3(0.24, 5.4, 0.3), stone)
			for y: float in [0.5, 1.25, 4.2, 5.5]:
				_put(n, _box, Vector3(at, y, z), Vector3(0.42, 0.16, 0.45), stone)
			_put(n, _cone(0.0, 0.26, 1.7, 4), Vector3(at, 6.4, z), Vector3.ONE, stone)
			for k in 3:
				_put(n, _ball, Vector3(at, 6.0 + k * 0.45, z + 0.1), Vector3.ONE * (0.24 - k * 0.05), dark)
		_put(n, _box, Vector3(x, 1.2, z), Vector3(half * 2.0 + 0.6, 0.2, 0.5), stone)
	var gate := func(x: float, wide: float) -> bool: return Halls.GAPS.any(func(g: Rect2i) -> bool: return Halls.spot(g.end).y == r.position.y and absf(x - Halls.spot(Vector2(g.get_center())).x) < g.size.x + wide)
	var last := r.position.x
	for x: float in Array(_rooms[n].wins) + [r.end.x + half]:      # wide bare wall between two windows gets a stone saint, or a shield where it is narrow
		var gap := x - half - last
		var mid := last + gap * 0.5
		if gap > 1.8 and not gate.call(mid, 1.0) and Halls.PLAQUES.all(func(p: Array) -> bool: return p[0] != n or absf(mid - Halls.spot(p[1]).x) > 1.8):
			_put(n, _box, Vector3(mid, 3.4, z), Vector3(1.0, 0.2, 0.8), stone)
			_put(n, _cone(0.0, 0.4, 0.6, 5), Vector3(mid, 3.0, z), Vector3(1, -1, 1), stone)
			_put(n, _cone(0.2, 0.36, 1.3), Vector3(mid, 4.1, z + 0.1), Vector3.ONE, dark)
			_put(n, _ball, Vector3(mid, 4.95, z + 0.12), Vector3(0.34, 0.42, 0.34), dark)
			_put(n, _ring(0.34, 0.03), Vector3(mid, 4.98, z), Vector3.ONE, _mat(n, 0, GOLD, GOLD, 0.25)).rotation.x = PI * 0.5
			_put(n, _cone(0.0, 0.5, 1.2, 5), Vector3(mid, 6.0, z), Vector3.ONE, stone)
		last = x + half
	var columns: Array = Halls.PROPS.filter(func(p: Array) -> bool: return p[0] == "pillar" and Halls.ROOMS[n].in.encloses(p[1])).map(func(p: Array) -> Vector2: return Halls.spot(Vector2(p[1].position) + Vector2.ONE * 0.5))
	for a: Vector2 in columns:                 # to the next column on the right and the next one in front
		for down: bool in [false, true]:
			var best := INF
			var to := a
			for c: Vector2 in columns:
				var on: float = c.y - a.y if down else c.x - a.x
				if on > 3.0 and on < minf(best, 24.0) and absf(c.x - a.x if down else c.y - a.y) < 0.1:
					best = on
					to = c
			if best < INF:
				_arch(n, a, to)
	var spike := _mat(n, 0, IRON, GOLD)
	var x := r.position.x + 0.3
	while x < r.end.x:                         # the low wall in front
		if absf(x - Halls.spot(Halls.DOOR.get_center()).x) > 2.6 and not Halls.GAPS.any(func(g: Rect2i) -> bool: return Halls.spot(g.position).y == r.end.y and absf(x - Halls.spot(Vector2(g.get_center())).x) < g.size.x + 0.2):
			_put(n, _box, Vector3(x, 0.75, r.end.y + 0.3), Vector3(0.06, 0.7, 0.06), spike)
			_put(n, _cone(0.0, 0.08, 0.28, 4), Vector3(x, 1.2, r.end.y + 0.3), Vector3.ONE, spike)
			if int(x * 2.0) % 9 == 0:
				_candle(n, Vector3(x + 0.25, LOW, r.end.y + 0.5), 0.3)
		x += 0.5


## A pointed arch of stone overhead, drawn see-through where it hangs in front of you
func _arch(n: int, a: Vector2, b: Vector2) -> void:
	var stone := _hanging(n, Color("33313c"), 0.0)
	var top := 7.6 if n == Halls.BALL else 6.6
	for way in 2:
		var from := a if way == 0 else b
		var to := a.lerp(b, 0.5)
		var last := Vector3(from.x, 4.8, from.y)
		for k in 6:
			var u := (k + 1) / 6.0
			var p := from.lerp(to, u)
			var next := Vector3(p.x, 4.8 + (top - 4.8) * sqrt(1.0 - (1.0 - u) * (1.0 - u) * 0.98), p.y)
			_beam(n, last, next, 0.42, stone)
			_beam(n, last + Vector3(0, 0.45, 0), next + Vector3(0, 0.45, 0), 0.2, stone)
			last = next
	var mid := a.lerp(b, 0.5)
	_put(n, _cone(0.0, 0.3, 1.2, 4), Vector3(mid.x, top + 0.9, mid.y), Vector3.ONE, stone)
	_beam(n, Vector3(mid.x, top, mid.y), Vector3(mid.x, top - 1.2, mid.y), 0.05, _hanging(n, IRON, 0.0))      # a lantern in the colour of the glass
	_put(n, _cone(0.24, 0.16, 0.6, 6), Vector3(mid.x, top - 1.5, mid.y), Vector3.ONE, _hanging(n, Color(LOOKS[n][5]), 1.5))
	_put(n, _cone(0.0, 0.32, 0.35, 6), Vector3(mid.x, top - 1.05, mid.y), Vector3.ONE, _hanging(n, IRON, 0.0))


func _hanging(n: int, col: Color, glow: float) -> ShaderMaterial:
	var key := "over%d%s%.1f" % [n, col.to_html(), glow]
	if not _mats.has(key):
		var o: ShaderMaterial = _mat(n, 0, col, GOLD, glow).duplicate()
		o.shader = HOLES
		o.set_shader_parameter("hang", true)
		_rooms[n].mats.append(o)
		_mats[key] = o
	return _mats[key]


## Rats along the walls, bats under the vault, embers over what burns, and mist on the floor. All of it moves in the shader
func _life(n: int, r: Rect2) -> void:
	var tone := Color(LOOKS[n][5])
	var mist := ShaderMaterial.new()
	mist.shader = preload("halls_mist.gdshader")
	mist.set_shader_parameter("tone", tone)
	_rooms[n].mats.append(mist)
	var plane := PlaneMesh.new()
	var fog := _put(n, plane, Vector3(r.get_center().x, 0.55, r.get_center().y), Vector3(r.size.x * 0.5, 1, r.size.y * 0.5), mist)
	fog.sorting_offset = 1.0                 # and _merge leaves it alone
	var fires: Array[Vector3] = []
	for p: Array in Halls.PROPS:
		if Halls.ROOMS[n].in.encloses(p[1]) and p[0] in ["fire", "hearth", "vat", "boiler", "pool", "anvil"]:
			var m := Halls.spot(Vector2(p[1].position) + Vector2(p[1].size) * 0.5)
			for k in 9:
				fires.append(Vector3(m.x, {"fire": 2.0, "vat": 1.3, "hearth": 0.8, "boiler": 4.6, "anvil": 1.3}.get(p[0], 0.3), m.y))
	for g: Array in [["rat", 0, int(r.size.length() / 3.0) if n != Halls.BALL else 10], ["bat", 1, 5 if n != Halls.BALL else 14], ["ember", 2, fires.size()]]:
		if g[2] == 0:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = preload("halls_life.gdshader")
		mat.set_shader_parameter("what", g[1])
		mat.set_shader_parameter("room", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
		mat.set_shader_parameter("tone", tone if g[1] != 2 else (Color("ff8a3a") if n != 2 else tone))
		_rooms[n].mats.append(mat)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _critter(g[1])
		mm.instance_count = g[2]
		for k in g[2]:
			var foot: Vector3 = fires[k] if g[1] == 2 else Vector3.ZERO
			mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, foot))
			mm.set_instance_custom_data(k, Color(fposmod(k * 0.6180 + n * 0.31, 1.0), fposmod(k * 0.377 + 0.2, 1.0), fposmod(k * 0.731, 1.0)))
		mm.custom_aabb = AABB(Vector3(r.position.x, 0, r.position.y), Vector3(r.size.x, 12.0, r.size.y))
		var o := MultiMeshInstance3D.new()
		o.multimesh = mm
		o.material_override = mat
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rooms[n].node.add_child(o)


## It looks along +x. UV.x: how far out on a wing or a tail
func _critter(what: int) -> Mesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := func(p: Array) -> void:
		for v: Array in p:
			t.set_uv(Vector2(v[1], 0))
			t.set_normal(Vector3.UP)
			t.add_vertex(v[0])
	if what == 0:
		var ring: Array[Vector3] = []
		for k in 7:
			ring.append(Vector3(cos(k * TAU / 6.0) * 0.26, 0.0, sin(k * TAU / 6.0) * 0.12))
		for k in 6:
			tri.call([[ring[k], 0.0], [ring[k + 1], 0.0], [Vector3(-0.05, 0.2, 0), 0.0]])
		tri.call([[Vector3(0.2, 0.1, 0.09), 0.0], [Vector3(0.2, 0.1, -0.09), 0.0], [Vector3(0.45, 0.04, 0), 0.0]])
		tri.call([[Vector3(-0.24, 0.05, 0.03), 0.0], [Vector3(-0.24, 0.05, -0.03), 0.0], [Vector3(-0.7, 0.03, 0), 1.0]])
	elif what == 1:
		tri.call([[Vector3(0.22, 0, 0), 0.0], [Vector3(-0.2, 0, 0.07), 0.0], [Vector3(-0.2, 0, -0.07), 0.0]])
		for z: float in [-1.0, 1.0]:
			tri.call([[Vector3(0.12, 0, 0), 0.0], [Vector3(-0.15, 0, 0), 0.0], [Vector3(0.1, 0, 0.42 * z), 0.6]])
			tri.call([[Vector3(0.1, 0, 0.42 * z), 0.6], [Vector3(-0.12, 0, 0.3 * z), 0.45], [Vector3(-0.2, 0, 0.8 * z), 1.0]])
	else:
		tri.call([[Vector3(-0.05, -0.05, 0), 0.0], [Vector3(0.05, -0.05, 0), 0.0], [Vector3(0, 0.07, 0), 0.0]])
	return t.commit()


## u and v: the two edges it is spun between
func _web(n: int, at: Vector3, u: Vector3, v: Vector3, size: float) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		mesh.set_uv(c)
		mesh.set_normal(Vector3.UP)
		mesh.add_vertex((u * c.x + v * c.y) * size)
	_put(n, mesh.commit(), at, Vector3.ONE, _mat(n, 14, WAX, GOLD))


func _chandelier(n: int, at: Vector2, wide: float) -> void:
	var y: float = 6.4 if n != Halls.BALL else 8.0
	var iron: ShaderMaterial = _mat(n, 0, Color("3a2f22"), GOLD)
	var key := "hang%d" % n
	if not _mats.has(key):
		for k: Array in [["", iron], ["wax", _mat(n, 0, WAX, GOLD, 0.12)], ["fire", _mat(n, 0, LAMP, GOLD, 1.7)]]:
			var o: ShaderMaterial = k[1].duplicate()
			o.shader = HOLES
			o.set_shader_parameter("hang", true)
			_rooms[n].mats.append(o)
			_mats[key + k[0]] = o
	iron = _mats[key]
	for k in 2:
		var r := wide * (0.5 - 0.2 * k)
		_put(n, _ring(r, 0.07), Vector3(at.x, y + k * 0.8, at.y), Vector3.ONE, iron)
		var many := roundi(r * 6.0)
		for t in many:
			var p := at + Vector2.from_angle(t * TAU / many) * r
			_put(n, _cone(0.07, 0.08, 0.36, 5), Vector3(p.x, y + k * 0.8 + 0.22, p.y), Vector3.ONE, _mats[key + "wax"])
			_put(n, _cone(0.0, 0.09, 0.34, 5), Vector3(p.x, y + k * 0.8 + 0.56, p.y), Vector3.ONE, _mats[key + "fire"])
	for t in 4:
		var way := Vector2.from_angle(t * PI * 0.5) * wide * 0.5
		_beam(n, Vector3(at.x + way.x, y, at.y + way.y), Vector3(at.x, y + 2.0, at.y), 0.05, iron)
	_put(n, _cone(0.0, 0.3, 0.7, 6), Vector3(at.x, y - 0.1, at.y), Vector3(1, -1, 1), iron)
	_beam(n, Vector3(at.x, y - 0.2, at.y), Vector3(at.x, y + 7.0, at.y), 0.06, iron)
	_rooms[n].lamps.append(at)


## Copper along the walls of the boiler room and down to the boilers
func _pipes(n: int, r: Rect2) -> void:
	var copper := _mat(n, 0, Color("5a3a22"), GOLD)
	var iron := _mat(n, 0, PIPES, GOLD)
	for k in 3:
		var y := 6.6 + k * 0.42
		_beam(n, Vector3(r.position.x + 0.4, y, r.position.y + 0.45), Vector3(r.end.x - 0.4, y, r.position.y + 0.45), 0.3, copper if k != 1 else iron)
		for x: float in [r.position.x + 0.45, r.end.x - 0.45]:
			_beam(n, Vector3(x, y, r.position.y + 0.4), Vector3(x, y, r.end.y - 0.4), 0.3, copper if k != 1 else iron)
	for x: float in [r.position.x + 0.6, r.end.x - 0.6]:
		for z in 4:
			_beam(n, Vector3(x, 0.0, r.position.y + 1.0 + z * r.size.y * 0.09), Vector3(x, 7.0, r.position.y + 1.0 + z * r.size.y * 0.09), 0.34, copper if z % 2 else iron)
			_put(n, _ball, Vector3(x, 2.6 + z * 0.4, r.position.y + 1.0 + z * r.size.y * 0.09), Vector3.ONE * 0.55, copper)
	for p: Array in Halls.PROPS:
		if p[0] == "boiler":
			var m := Halls.spot(Vector2(p[1].position) + Vector2(p[1].size) * 0.5)
			_beam(n, Vector3(m.x, 2.6, m.y - 0.6), Vector3(m.x, 4.4, m.y - 0.6), 0.6, iron)
			_put(n, _cone(0.45, 0.32, 0.3), Vector3(m.x, 4.5, m.y - 0.6), Vector3.ONE, copper)


## What lies about along the edges of a room: coins, paper, straw, bones, coal or broken stone
func _scatter(n: int, r: Rect2, rng: RandomNumberGenerator) -> void:
	var cells: Dictionary = Halls.open_cells()
	var stone := _mat(n, 0, Color(LOOKS[n][3]).darkened(0.35), GOLD)
	for k in int(r.get_area() / 4.5):
		var at := Vector2(rng.randf_range(r.position.x + 0.4, r.end.x - 0.4), rng.randf_range(r.position.y + 0.4, r.end.y - 0.4))
		var rim := minf(minf(at.x - r.position.x, r.end.x - at.x), minf(at.y - r.position.y, r.end.y - at.y))
		if not cells.has(Vector2i((at / 2.0).floor())) or rng.randf() < minf(0.6, rim / 9.0):
			continue
		var turn := rng.randf() * TAU
		var kind := k % 3
		if kind == 0 or n in [0, 5, 8]:        # rubble
			for t in 3:
				var s := rng.randf_range(0.12, 0.42) * (0.6 if n in [0, 5, 8] else 1.0)
				var o := _put(n, _box, Vector3(at.x + rng.randf_range(-0.5, 0.5), s * 0.3, at.y + rng.randf_range(-0.5, 0.5)), Vector3(s, s * 0.7, s * 0.8), stone)
				o.rotation = Vector3(rng.randf(), turn + t, rng.randf())
		elif n == 1 or n == 3:                 # straw
			for t in 7:
				var way := Vector2.from_angle(turn + rng.randf() * 1.6) * 0.6
				var p := at + Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.4, 0.4))
				_beam(n, Vector3(p.x, 0.05, p.y), Vector3(p.x + way.x, 0.1, p.y + way.y), 0.05, _mat(n, 0, Color("6a5832"), GOLD))
		elif n == 2:                           # bones
			for t in 3:
				var p := at + Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.4, 0.4))
				var way := Vector2.from_angle(turn + t * 1.1) * 0.35
				_beam(n, Vector3(p.x - way.x, 0.1, p.y - way.y), Vector3(p.x + way.x, 0.1, p.y + way.y), 0.12, _mat(n, 0, Color("7d7568"), GOLD))
		elif n == 4:
			for t in 5:
				var o := _put(n, _box, Vector3(at.x + rng.randf_range(-0.7, 0.7), 0.1, at.y + rng.randf_range(-0.5, 0.5)), Vector3.ONE * rng.randf_range(0.14, 0.34), _mat(n, 0, Color("1b1a20"), GOLD))
				o.rotation = Vector3(t, turn, t * 2.0)
		elif n == 6:                           # pages and fallen books
			for t in 3:
				var o := _put(n, _box, Vector3(at.x + rng.randf_range(-0.8, 0.8), 0.05, at.y + rng.randf_range(-0.6, 0.6)), Vector3(0.42, 0.03, 0.56) if t else Vector3(0.6, 0.16, 0.45), _mat(n, 0, Color("8f8468") if t else Color("4a1620"), GOLD))
				o.rotation.y = turn + t * 1.3
		else:
			for t in 9:
				var p := at + Vector2.from_angle(t * 2.4) * 0.16 * t * rng.randf_range(0.6, 1.0)
				_put(n, _cone(0.15, 0.15, 0.05, 8), Vector3(p.x, 0.05, p.y), Vector3.ONE, _mat(n, 0, Color("a87a2c"), GOLD, 0.15))


## All the pieces of a room that share a material become one: hundreds of small things, a few draws
func _merge() -> void:
	for o: Dictionary in _rooms:
		var by := {}
		for x: Node in o.node.get_children():
			if x is MeshInstance3D and x.sorting_offset == 0.0:
				by.get_or_add(x.material_override, []).append(x)
		for mat: Material in by:
			var t := SurfaceTool.new()
			t.begin(Mesh.PRIMITIVE_TRIANGLES)
			for x: MeshInstance3D in by[mat]:
				t.append_from(x.mesh, 0, x.transform)
				x.free()
			var one := MeshInstance3D.new()
			one.mesh = t.commit()
			one.material_override = mat
			one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			o.node.add_child(one)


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
