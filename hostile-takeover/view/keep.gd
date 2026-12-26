extends RefCounted
## The ore depot's building as it stands on the land: a black cathedral with stained glass, two towers and a star on each spire. It is only the shell, nobody can break it.
## The door in the middle is a part of its own (view/raid.gd). Drawn with view/halls.gdshader, like the rooms inside (view/halls.gd).

const TONE := Color("ff2f45")
const WALL := 5.8                      # metres
const YARD := 1.5                      # the wall around the yard
const LOW := 3.4                       # when it stands between you and its yard, so the yard can be seen
const TOWER := 7.4

static var _box := BoxMesh.new()
static var _foot := Vector2.ZERO        # where the ground is measured for all of it
static var _mats: Array[ShaderMaterial] = []


## b: the depot. Put into parent, which is what comes back.
static func build(parent: Node3D, b: Dictionary, size: Vector2i, door: Rect2) -> Node3D:
	var top := Node3D.new()
	parent.add_child(top)
	_mats.clear()
	var flip: bool = b.get("flip", false)
	var r := Rect2(Vector2(b.x, b.y) * 2.0, Vector2(size.x, 10) * 2.0)
	if flip:
		r.position.y = (int(b.y) + size.y - 10) * 2.0
	_foot = door.get_center()
	var mid := door.get_center().x
	var high := LOW if flip else WALL
	var front := r.end.y                   # the side the camera sees
	var wins := PackedFloat32Array()
	if not flip:
		for x: float in [-15.2, -10.6, 10.6, 15.2]:
			wins.append(mid + x)
	var wall := _mat(4, "24232b", "131218", r, wins, 2.0, 1.3)
	var plain := _mat(4, "24232b", "131218", r, PackedFloat32Array(), 2.0, 1.3)
	var stone := _mat(0, "1f1e25", "1f1e25", r, wins, 2.0, 1.3)
	var slate := _mat(10, "1c1b23", "0f0e14", r, wins, 2.0, 1.3)
	var glow := _mat(0, "ff2f45", "ff2f45", r, wins, 2.0, 1.3, 2.2)
	# the long house, open where the door is
	var back := r.position.y + (2.0 if flip else 0.0)
	var till := r.end.y - (0.0 if flip else 2.0)
	_put(top, _box, Vector3(r.get_center().x, high * 0.5, (back + till) * 0.5), Vector3(r.size.x, high, till - back), plain)
	var row := r.position.y + 1.0 if flip else r.end.y - 1.0
	for side: Array in [[r.position.x, door.position.x], [door.end.x, r.end.x]]:
		_put(top, _box, Vector3((side[0] + side[1]) * 0.5, high * 0.5, row), Vector3(side[1] - side[0], high, 2.0), wall)
	var prism := PrismMesh.new()           # its roof, the ridge from side to side
	var roof := _put(top, prism, Vector3(r.get_center().x, high + (0.8 if flip else 1.4), r.get_center().y), Vector3(r.size.y + 0.8, 1.6 if flip else 2.8, r.size.x + 0.8), slate)
	roof.rotation.y = PI * 0.5
	for k in 7:                            # buttresses, each with a point on it
		var x := r.position.x + 0.5 + k * (r.size.x - 1.0) / 6.0
		if absf(x - mid) < 7.0 and not flip:
			continue
		_put(top, _box, Vector3(x, high * 0.5, front + 0.15), Vector3(0.9, high, 0.9), stone)
		_spire(top, Vector3(x, high, front + 0.15), 0.42, 2.2, stone)
	if flip:
		return _merge(top)
	# the middle with the great window over the door
	var gable := _mat(4, "282730", "141319", Rect2(door.position.x - 2.0, r.position.y, 8.0, r.size.y), PackedFloat32Array([mid]), 1.35, 3.7)
	_put(top, _box, Vector3(mid, 5.9, row), Vector3(8.0, 5.0, 2.2), gable)
	for x: float in [-3.0, 3.0]:           # and its feet left and right of the door
		_put(top, _box, Vector3(mid + x, 1.7, row), Vector3(2.0, 3.4, 2.2), stone)
	_put(top, prism, Vector3(mid, 9.4, row), Vector3(8.6, 2.0, 2.4), stone)
	for x: float in [-6.2, 6.2]:
		var at := Vector2(mid + x, r.end.y - 2.2)
		var tower := _mat(4, "282730", "131218", Rect2(at - Vector2.ONE * 2.2, Vector2.ONE * 4.4), PackedFloat32Array([at.x]), 1.0, 2.6)
		_put(top, _box, Vector3(at.x, TOWER * 0.5, at.y), Vector3(4.4, TOWER, 4.4), tower)
		_put(top, _box, Vector3(at.x, 6.3, at.y), Vector3(4.8, 0.3, 4.8), stone)
		_put(top, _box, Vector3(at.x, TOWER, at.y), Vector3(4.9, 0.5, 4.9), stone)
		_spire(top, Vector3(at.x, TOWER, at.y), 1.9, 4.4, slate)
		for c: Vector2 in [Vector2(-2, -2), Vector2(2, -2), Vector2(-2, 2), Vector2(2, 2)]:
			_spire(top, Vector3(at.x + c.x, TOWER, at.y + c.y), 0.34, 2.0, stone)
		_star(top, Vector3(at.x, TOWER + 5.0, at.y), 1.2, glow)
	_star(top, Vector3(mid, 11.2, row), 0.9, glow)
	return _merge(top)


## What fills the yard and the way to its gate: a paved path, lanterns, graves behind iron rails and dead trees. Nothing here stops anybody, so the big things stand against walls.
## spot: cells of the depot -> metres (Raid.spot). Comes back as one piece
static func yard(spot: Callable) -> Node3D:
	var top := Node3D.new()
	var mid: Vector2 = spot.call(Vector2(9, 12))
	var tools := {}
	var add := func(mat: Array, mesh: Mesh, at: Vector2, y: float, size: Vector3, turn := Vector3.ZERO) -> void:
		if not tools.has(mat):
			tools[mat] = SurfaceTool.new()
			tools[mat].begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[mat].append_from(mesh, 0, Transform3D(Basis.from_euler(turn) * Basis.from_scale(size), Vector3(at.x - mid.x, y, at.y - mid.y)))
	var stone := [0, "2b2a33", 0.0]
	var dark := [0, "17161c", 0.0]
	var glass := [0, "ff2f45", 2.0]
	var wood := [0, "1d1719", 0.0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var slab := BoxMesh.new()
	for y in 11:                           # flagstones from in front of the gate to the door
		for x in 4:
			var at: Vector2 = spot.call(Vector2(8.25 + x * 0.5, 10.25 + y * 0.6)) + Vector2(rng.randf_range(-0.06, 0.06), rng.randf_range(-0.06, 0.06))
			if absf(10.25 + y * 0.6 - 13.5) > 0.6 and rng.randf() < 0.9:
				add.call([0, ["24232b", "2b2a33", "1d1c23"][rng.randi() % 3], 0.0], slab, at, 0.03, Vector3(0.93, 0.12, 1.1), Vector3(0, rng.randf_range(-0.05, 0.05), 0))
	for c: Vector2 in [Vector2(7.6, 10.4), Vector2(10.4, 10.4), Vector2(7.6, 12.6), Vector2(10.4, 12.6), Vector2(7.6, 14.5), Vector2(10.4, 14.5), Vector2(7.6, 16.2), Vector2(10.4, 16.2)]:
		var at: Vector2 = spot.call(c)     # lanterns
		add.call(dark, slab, at, 0.15, Vector3(0.6, 0.3, 0.6))
		add.call(dark, slab, at, 1.2, Vector3(0.14, 2.2, 0.14))
		add.call(glass, slab, at, 2.5, Vector3(0.3, 0.46, 0.3))
		for q: Vector2 in [Vector2(-0.2, -0.2), Vector2(0.2, -0.2), Vector2(-0.2, 0.2), Vector2(0.2, 0.2)]:
			add.call(dark, slab, at + q, 2.5, Vector3(0.07, 0.56, 0.07))
		add.call(dark, _point(0.42, 0.6, 4), at, 3.05, Vector3.ONE)
	for g: Array in [[1.4, 7.2, 10.45], [10.8, 16.8, 10.45], [1.4, 6.6, 12.5], [11.4, 16.8, 12.5], [0.6, 6.8, 14.6], [11.2, 17.4, 14.6]]:
		var x: float = g[0]
		while x < g[1]:                    # rows of graves, no two alike
			var at: Vector2 = spot.call(Vector2(x, g[2] + rng.randf_range(-0.1, 0.1)))
			var tilt := Vector3(rng.randf_range(-0.12, 0.05), rng.randf_range(-0.25, 0.25), rng.randf_range(-0.14, 0.14))
			var high := rng.randf_range(0.8, 1.25)
			match rng.randi() % 4:
				0:                         # a cross
					add.call(stone, slab, at, high * 0.7, Vector3(0.2, high * 1.4, 0.18), tilt)
					add.call(stone, slab, at, high * 0.95, Vector3(0.75, 0.2, 0.18), tilt)
				1:                         # a needle
					add.call(stone, slab, at, 0.2, Vector3(0.7, 0.4, 0.7), Vector3(0, tilt.y, 0))
					add.call(stone, _point(0.3, 1.7, 4), at, 1.2, Vector3.ONE, Vector3(0, tilt.y, tilt.z * 0.4))
				_:                         # a round-headed stone
					add.call(stone, slab, at, high * 0.4, Vector3(0.8, high * 0.8, 0.22), tilt)
					var head := CylinderMesh.new()
					head.top_radius = 0.4
					head.bottom_radius = 0.4
					head.height = 0.22
					head.radial_segments = 14
					add.call(stone, head, at + Vector2(-sin(tilt.z), 0) * high * 0.4, high * 0.8, Vector3.ONE, tilt + Vector3(PI * 0.5, 0, 0))
			add.call(dark, slab, at + Vector2(0, 0.8), 0.04, Vector3(0.9, 0.16, 1.3), Vector3(0, tilt.y, 0))
			if rng.randf() < 0.45:         # a light somebody left
				add.call([0, "ff9a4a", 1.6], _point(0.07, 0.26, 5), at + Vector2(rng.randf_range(-0.3, 0.3), 0.5), 0.34, Vector3.ONE)
				add.call([0, "6b2026", 0.4], slab, at + Vector2(rng.randf_range(-0.3, 0.3), 0.5), 0.14, Vector3(0.16, 0.22, 0.16))
			x += rng.randf_range(0.75, 1.15)
	for side: Array in [[1.2, 7.0], [11.0, 16.8]]:      # rails between the path and the graves
		for k in int((side[1] - side[0]) / 0.22):
			var at: Vector2 = spot.call(Vector2(side[0] + k * 0.22, 15.35))
			add.call(dark, slab, at, 0.6, Vector3(0.06, 1.2, 0.06))
			add.call(dark, _point(0.07, 0.25, 4), at, 1.3, Vector3.ONE)
		var half: Vector2 = spot.call(Vector2((side[0] + side[1]) * 0.5, 15.35))
		for y: float in [0.35, 1.0]:
			add.call(dark, slab, half, y, Vector3((side[1] - side[0]) * 2.0, 0.06, 0.05))
	for c: Vector2 in [Vector2(1.6, 11.6), Vector2(16.4, 11.6), Vector2(0.4, 15.2), Vector2(17.6, 15.2)]:
		_tree(add, wood, spot.call(c), rng)
	for mat: Array in tools:
		var m := _solid(mat[0], mat[1], mat[1], mid, true)
		m.set_shader_parameter("glow", mat[2])
		top.add_child(_loose(tools[mat].commit(), mid, m))
	return top


static func _point(wide: float, high: float, sides: int) -> Mesh:
	var o := CylinderMesh.new()
	o.top_radius = 0.0
	o.bottom_radius = wide
	o.height = high
	o.radial_segments = sides
	o.rings = 1
	return o


## A dead tree: limbs that fork three times
static func _tree(add: Callable, mat: Array, at: Vector2, rng: RandomNumberGenerator) -> void:
	var limb := CylinderMesh.new()
	limb.top_radius = 0.6
	limb.bottom_radius = 1.0
	limb.height = 1.0
	limb.radial_segments = 6
	limb.rings = 1
	var todo: Array = [[Vector3(0, -0.1, 0), Vector3(rng.randf_range(-0.2, 0.2), 1.0, 0.0), 1.7, 0.24, 0]]
	while not todo.is_empty():
		var t: Array = todo.pop_back()
		var way: Vector3 = t[1].normalized()
		var q := Quaternion(Vector3.UP, way)
		var mid: Vector3 = t[0] + way * t[2] * 0.5
		add.call(mat, limb, at + Vector2(mid.x, mid.z), mid.y, Vector3(t[3], t[2], t[3]), q.get_euler())
		if t[4] < 4:
			for k in (3 if t[4] == 1 else 2):
				var bend := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.1, 0.5), rng.randf_range(-0.7, 0.7))
				todo.append([t[0] + way * t[2] * 0.96, way + bend, t[2] * rng.randf_range(0.6, 0.8), t[3] * 0.6, t[4] + 1])


## A piece of the wall around the yard. cells: the middles of its cells, in metres. Its material is in the meta "mat", so that it can flash
static func wall(cells: PackedVector2Array) -> Node3D:
	var mid := (cells[0] + cells[-1]) * 0.5
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cap := CylinderMesh.new()
	cap.top_radius = 0.02
	cap.bottom_radius = 0.42
	cap.height = 1.1
	cap.radial_segments = 4
	cap.rings = 1
	for c in cells:
		var at := Vector3(c.x - mid.x, 0, c.y - mid.y)
		t.append_from(_box, 0, Transform3D(Basis.from_scale(Vector3(2.02, YARD, 1.5 if cells[0].y == cells[-1].y else 2.02)), at + Vector3(0, YARD * 0.5, 0)))
		t.append_from(_box, 0, Transform3D(Basis.from_scale(Vector3(0.62, YARD + 0.3, 1.9)), at + Vector3(0, YARD * 0.5 + 0.15, 0)))
		t.append_from(cap, 0, Transform3D(Basis.IDENTITY, at + Vector3(0, YARD + 0.8, 0)))
	return _loose(t.commit(), mid, _solid(4, "24232b", "131218", mid, true))


## A door of black oak between two posts, for the way into the yard and the way in. It stands across, like all of them out here
static func gate(at: Vector2, wide: float, high: float) -> Node3D:
	var m := _solid(11, "3a2d29", "261c1a", at, false)
	var quad := QuadMesh.new()
	quad.size = Vector2(wide, high)
	var top := _loose(null, at, m)
	_put(top, quad, Vector3(0, high * 0.5, 0.5), Vector3.ONE, m)
	var stone := _solid(0, "1f1e25", "1f1e25", at, false)
	_put(top, _box, Vector3(0, high * 0.5, 0), Vector3(wide, high, 0.9), stone)
	for x: float in [-0.5, 0.5]:
		_put(top, _box, Vector3(x * wide, high * 0.5 + 0.2, 0), Vector3(0.5, high + 0.4, 1.5), stone)
		_spire(top, Vector3(x * wide, high + 0.4, 0), 0.34, 1.2, stone)
	return top


## One piece for each material, and one more that only throws the shadow
static func _merge(top: Node3D) -> Node3D:
	var by := {}
	for x: MeshInstance3D in top.get_children():
		by.get_or_add(x.material_override, []).append(x)
	var shade := SurfaceTool.new()
	shade.begin(Mesh.PRIMITIVE_TRIANGLES)
	for mat: ShaderMaterial in by:
		var t := SurfaceTool.new()
		t.begin(Mesh.PRIMITIVE_TRIANGLES)
		for x: MeshInstance3D in by[mat]:
			t.append_from(x.mesh, 0, x.transform)
			shade.append_from(x.mesh, 0, x.transform)
			x.free()
		_put(top, t.commit(), Vector3.ZERO, Vector3.ONE, mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plain := ShaderMaterial.new()
	plain.shader = preload("halls_shade.gdshader")
	plain.set_shader_parameter("foot", _foot)
	_put(top, shade.commit(), Vector3.ZERO, Vector3.ONE, plain).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return top


static func _loose(mesh: Mesh, at: Vector2, m: ShaderMaterial) -> MeshInstance3D:
	var o := MeshInstance3D.new()
	o.mesh = mesh
	o.material_override = m
	o.position = Vector3(at.x, 0, at.y)
	o.extra_cull_margin = 8.0
	o.set_meta("mat", m)
	return o


static func _solid(look: int, a: String, b: String, at: Vector2, drape: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("halls_solid.gdshader")
	for k: Array in [["look", look], ["a", Color(a)], ["b", Color(b)], ["tone", TONE], ["outside", true], ["foot", at], ["drape", drape], ["sill", 1.05], ["me", Vector2(1e6, 1e6)]]:
		m.set_shader_parameter(k[0], k[1])
	return m


## Each frame: whoever stands behind it is seen through it
static func step(me: Vector2) -> void:
	for m in _mats:
		m.set_shader_parameter("me", me)


static func _mat(look: int, a: String, b: String, r: Rect2, wins: PackedFloat32Array, half: float, sill: float, glow := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("halls.gdshader")
	for k: Array in [["look", look], ["a", Color(a)], ["b", Color(b)], ["tone", TONE], ["tone2", Color("3f55e8")], ["glow", glow], ["room", Vector4(r.position.x, r.position.y, r.size.x, r.size.y)],
			["win", wins], ["wins", wins.size()], ["half_w", half], ["sill", sill], ["outside", true], ["foot", _foot]]:
		m.set_shader_parameter(k[0], k[1])
	_mats.append(m)
	return m


static func _put(top: Node3D, mesh: Mesh, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var o := MeshInstance3D.new()
	o.mesh = mesh
	o.material_override = mat
	o.position = at
	o.scale = size
	o.extra_cull_margin = 8.0              # the shader lifts it onto the land
	top.add_child(o)
	return o


static func _spire(top: Node3D, at: Vector3, wide: float, high: float, mat: Material) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.02
	cone.bottom_radius = wide * 1.3
	cone.height = high
	cone.radial_segments = 6
	_put(top, cone, at + Vector3(0, high * 0.5, 0), Vector3.ONE, mat)


## A star with four long points, upright
static func _star(top: Node3D, at: Vector3, size: float, mat: Material) -> void:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 8:
		for v: float in [-1.0, float(k), float(k + 1)]:
			var far := 0.0 if v < 0.0 else (0.13 if int(v) % 2 == 1 else (1.5 if int(v) % 4 == 2 else 0.9))
			t.set_normal(Vector3(0, 0, 1))
			t.add_vertex(Vector3(cos(v * PI * 0.25), sin(v * PI * 0.25), 0.0) * far)
	_put(top, t.commit(), at, Vector3.ONE * size, mat)
