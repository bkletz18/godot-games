class_name ViewFx
extends Node3D
## Sparks, ground marks, soft shadows and light pools. All pooled, a handful of draws.

const SPARKS := 900
const AIR := 320
const DECALS := 200
static var _around := Vector2i(-999, -999)
const FLOATS := 20                    # per decal: 12 transform, 4 colour, 4 custom

var now := 0.0                        # stops during hitstop
var _mm := MultiMesh.new()
var _next := 0
var _spark_mat := ShaderMaterial.new()
var _marks: Array[MeshInstance3D] = []
var _used := 0
var _timed: Array[Dictionary] = []    # {"born","life","at","dir","set": uniforms, "y"}
var _still := MultiMesh.new()
var _still_mat: ShaderMaterial        # the pools of lamp light lie in this one
var _moving := MultiMesh.new()
var _buf := PackedFloat32Array()
var _n := 0
var _rng := RandomNumberGenerator.new()
var _mark_mesh: Array[PlaneMesh] = []
var _air := MultiMesh.new()            # glows, bullets, cuts and beams of this frame
var _wires := MultiMesh.new()          # fence wires, which stay
var _air_buf := PackedFloat32Array()
var _air_n := 0
var _cuts: Array[Dictionary] = []      # lines that play by themselves
var _air_mats: Array[ShaderMaterial] = []


func _init() -> void:
	var quad := QuadMesh.new()
	_spark_mat.shader = preload("sparks.gdshader")
	_spark_mat.render_priority = 5
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = quad
	_mm.instance_count = SPARKS
	for i in SPARKS:
		_mm.set_instance_transform(i, Transform3D(Basis(Vector3.ZERO, Vector3(-99, 0.01, 0), Vector3.ZERO), Vector3.ZERO))
	_add(_mm, _spark_mat)
	var flat := PlaneMesh.new()
	flat.size = Vector2.ONE
	flat.subdivide_width = 5            # enough corners to follow the land
	flat.subdivide_depth = 5
	for m: MultiMesh in [_still, _moving]:
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_colors = true
		m.use_custom_data = true
		m.mesh = flat
		var mat := ShaderMaterial.new()
		mat.shader = preload("decal.gdshader")
		mat.render_priority = -3 if m == _still else -2
		if m == _still:
			_still_mat = mat
		_add(m, mat)
	_feet.transform_format = MultiMesh.TRANSFORM_3D
	_feet.use_colors = true
	_feet.use_custom_data = true
	_feet.mesh = flat
	_feet.instance_count = 64
	_feet.visible_instance_count = 0
	var under := ShaderMaterial.new()
	under.shader = preload("decal.gdshader")
	under.render_priority = 2                 # over the warnings: feet darken whatever they stand on
	_add(_feet, under)
	_moving.instance_count = DECALS
	_moving.visible_instance_count = 0
	for n: int in [5, 13, 31, 79]:         # small, middle, wide and very wide marks: about a corner a metre, the last one every metre and a half
		var p := PlaneMesh.new()
		p.size = Vector2.ONE * 2
		p.subdivide_width = n
		p.subdivide_depth = n
		_mark_mesh.append(p)
	for m: MultiMesh in [_wires, _air]:
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_colors = true
		m.use_custom_data = true
		m.mesh = quad
		var mat := ShaderMaterial.new()
		mat.shader = preload("air.gdshader")
		mat.render_priority = 4
		_air_mats.append(mat)
		_add(m, mat)
	_air.instance_count = AIR
	_air.visible_instance_count = 0


func _add(m: MultiMesh, mat: Material) -> void:
	var n := MultiMeshInstance3D.new()
	n.multimesh = m
	n.material_override = mat
	wide(n)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)


## One draw for things all around the camera (its corners move on the graphics card): never culled. The box follows the camera instead of
## covering the whole map, because the moon's shadow picture has to reach through all of it.
static func wide(n: GeometryInstance3D) -> void:
	n.add_to_group(&"wide")
	n.custom_aabb = _box()


static func _box() -> AABB:
	return AABB(Vector3(_around.x * 32.0 - 110.0, -4.0, _around.y * 32.0 - 110.0), Vector3(220, 34, 220))


static func gather_round(tree: SceneTree, mid: Vector2) -> void:
	var at := Vector2i((mid / 32.0).round())
	if at != _around:
		_around = at
		var box := _box()
		for n: GeometryInstance3D in tree.get_nodes_in_group(&"wide"):
			n.custom_aabb = box


func set_stretch(s: float) -> void:
	_spark_mat.set_shader_parameter("stretch", s)
	for m in _air_mats:
		m.set_shader_parameter("stretch", s)


# ---- things in the air

## An upright glow this frame, y = its middle. kind: 0 beam 1 bubble 2 round glow 3 burning rock 4 hard shell 19 a clock's face (p: its hand)
func glow(kind: int, at: Vector3, w: float, h: float, c: Color, p: float = 0.0, seed_n: float = 0.0) -> void:
	_air_write(kind, at, Vector3(w, 0, 0), Vector3(0, h, 0), c, p, seed_n)


## A line this frame. kind: 10 wire 11 bullet (head at b) 12 cut 13 rail beam 14 stone spike (root at a) 15 chain 16 root (seed_n: metres along it)
## 17 a sheet of paper (p > 0: sealed) 18 a rod (p: how pointed at b)
func line(kind: int, a: Vector3, b: Vector3, w: float, c: Color, p: float = 0.0, seed_n: float = 0.0) -> void:
	_air_write(kind, (a + b) * 0.5, b - a, Vector3(0, w, 0), c, p, seed_n)


## A line that plays by itself, p running from 0 to 1
func cut(kind: int, a: Vector3, b: Vector3, w: float, life: float, c: Color, wait: float = 0.0) -> void:
	_cuts.append({"kind": kind, "a": a, "b": b, "w": w, "life": life, "c": c, "born": now + wait})


func _air_write(kind: int, at: Vector3, x: Vector3, y: Vector3, c: Color, p: float, seed_n: float) -> void:
	if _air_n >= AIR:
		return
	_air_n += 1
	_air_buf.append_array(_air_row(kind, at, x, y, c, p, seed_n))


static func _air_row(kind: int, at: Vector3, x: Vector3, y: Vector3, c: Color, p: float, seed_n: float) -> PackedFloat32Array:
	return PackedFloat32Array([x.x, y.x, 0, at.x, x.y, y.y, 0, at.y, x.z, y.z, 1, at.z, c.r, c.g, c.b, c.a, kind, p, seed_n, 0])


## list: [[from, to, colour, powered 0..1, seed]]
func set_wires(list: Array) -> void:
	var buf := PackedFloat32Array()
	for e: Array in list:
		buf.append_array(_air_row(10, (e[0] + e[1]) * 0.5, e[1] - e[0], Vector3(0, 0.34, 0), e[2], e[3], e[4]))
	_wires.instance_count = list.size()
	if not list.is_empty():
		_wires.buffer = buf


# ---- sparks

## kind: 0 square spark, 1 smoke, 2 streak, 3 star, 4 sheet of paper, 5 coin
func spark(pos: Vector3, vel: Vector3, life: float, size: float, c: Color, kind: int = 0, gravity: float = 0.0, drag: float = 0.0) -> void:
	_mm.set_instance_transform(_next, Transform3D(Basis(vel, Vector3(now, life, size), Vector3(gravity, drag, kind)), pos))
	_mm.set_instance_color(_next, c)
	_next = (_next + 1) % SPARKS


func burst(at: Vector2, height: float, n: int, speed: float, life: float, size: float, c: Color, kind: int = 0, gravity: float = 12.0, dir := Vector2.ZERO) -> void:
	for i in n:
		var v := Vector2.from_angle(_rng.randf() * TAU) * speed * _rng.randf_range(0.2, 1.0)
		if dir != Vector2.ZERO:
			v = v * 0.55 + dir * speed * _rng.randf_range(0.3, 1.0)
		spark(Vector3(at.x, height, at.y), Vector3(v.x, speed * _rng.randf_range(0.0, 0.8), v.y), life * _rng.randf_range(0.5, 1.0), size * _rng.randf_range(0.6, 1.2), c, kind, gravity, 2.0)


func dust(at: Vector2, n: int, size: float = 0.9, c := Color(0.075, 0.080, 0.100, 0.26)) -> void:
	for i in n:
		var v := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.6, 2.4)
		var off := v * 0.4 * size if n > 1 else Vector2.ZERO        # a ring of small clouds, not one ball
		spark(Vector3(at.x + off.x, 0.2, at.y + off.y * 0.7), Vector3(v.x, 0.5, v.y), _rng.randf_range(0.4, 0.9), size * _rng.randf_range(0.7, 1.3), c, 1, -0.4, 3.0)


func bolt(a: Vector2, b: Vector2, c: Color) -> void:
	var last := a
	var n := maxi(3, int(a.distance_to(b) / 0.8))
	for i in range(1, n + 1):
		var p := a.lerp(b, float(i) / n)
		if i < n:
			p += Vector2(_rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.4, 0.4))
		for k in 5:
			var q := last.lerp(p, k / 5.0)
			spark(Vector3(q.x, 1.1, q.y), Vector3.ZERO, 0.22, 0.16, c, 0)
		last = p
	burst(b, 1.1, 8, 5.0, 0.3, 0.08, c)


# ---- marks

func begin() -> void:
	_used = 0
	_n = 0
	_foot_n = 0
	_feet.visible_instance_count = 0
	_air_n = 0
	_air_buf = PackedFloat32Array()


## A card on the ground this frame. radius is half the card's size in metres.
func mark(at: Vector2, radius: float, dir: float, y: float, set: Dictionary) -> void:
	if _used == _marks.size():
		var m := MeshInstance3D.new()
		m.custom_aabb = AABB(Vector3(-1, -20, -1), Vector3(2, 60, 2))
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = preload("mark.gdshader")
		m.material_override = mat
		add_child(m)
		_marks.append(m)
	var node := _marks[_used]
	_used += 1
	node.visible = true
	node.mesh = _mark_mesh[0 if radius < 3.0 else (1 if radius < 9.0 else (2 if radius < 30.0 else 3))]
	node.transform = Transform3D(Basis(Vector3.UP, -dir) * Basis.from_scale(Vector3(radius, 1, radius)), Vector3(at.x, y, at.y))
	var mm: ShaderMaterial = node.material_override
	mm.render_priority = 3 if y > 0.5 else 1
	mm.set_shader_parameter("size", radius)
	mm.set_shader_parameter("q", set.get("q", -1.0))
	mm.set_shader_parameter("fade", set.get("fade", 1.0))
	mm.set_shader_parameter("red", set.get("red", false))
	mm.set_shader_parameter("travel", set.get("travel", false))
	mm.set_shader_parameter("style", set.get("style", 0))
	for k: String in set:
		if k != "q" and k != "fade" and k != "red" and k != "travel" and k != "style" and k != "soft":
			mm.set_shader_parameter(k, set[k])


## A mark that plays by itself, p running from 0 to 1. "soft" in set: how strong it is at most
func play(at: Vector2, radius: float, dir: float, y: float, life: float, set: Dictionary, hold: float = 0.0) -> void:
	_timed.append({"born": now, "life": life, "hold": hold, "at": at, "radius": radius, "dir": dir, "y": y, "set": set})


func ring(at: Vector2, r: float, life: float, c: Color) -> void:
	play(at, r + 1.0, 0.0, 0.08, life, {"shape": 5, "r": r, "col": c})


# ---- decals

var _feet := MultiMesh.new()
var _foot_n := 0


## The small dark patch right where something touches the ground
func foot(at: Vector2, size: Vector2, k: float) -> void:
	if _foot_n >= 64 or k <= 0.0:
		return
	_feet.set_instance_transform(_foot_n, Transform3D(Basis(Vector3(size.x, 0, 0), Vector3.UP, Vector3(0, 0, size.y)), Vector3(at.x, 0.05, at.y)))
	_feet.set_instance_color(_foot_n, Color(0, 0, 0, k))
	_feet.set_instance_custom_data(_foot_n, Color(0, 0, 0, 0))
	_foot_n += 1
	_feet.visible_instance_count = _foot_n


func decal(at: Vector2, size: Vector2, c: Color, kind: float, extra: float = 0.0, y: float = 0.05) -> void:
	if _n >= DECALS:
		return
	_n += 1
	_write(at, size, c, kind, extra, y)


## A cone of light on the ground from a point outwards, dir in radians
func beam(at: Vector2, dir: float, long: float, wide: float, c: Color) -> void:
	if _n >= DECALS:
		return
	_n += 1
	var u := Vector2.from_angle(dir)
	var mid := at + u * long * 0.5
	_buf.append_array(PackedFloat32Array([u.x * long, 0, -u.y * wide, mid.x, 0, 1, 0, 0.055, u.y * long, 0, u.x * wide, mid.y, c.r, c.g, c.b, c.a, 7, 0, 0, 0]))


func _write(at: Vector2, size: Vector2, c: Color, kind: float, extra: float, y: float) -> void:
	_buf.append_array(PackedFloat32Array([size.x, 0, 0, at.x, 0, 1, 0, y, 0, 0, size.y, at.y, c.r, c.g, c.b, c.a, kind, 0, 0, extra]))


## list: [[at, size, colour, kind, extra]] for things that stay put
func set_still(list: Array) -> void:
	var keep := _buf
	_buf = PackedFloat32Array()
	for e: Array in list:
		_write(e[0], e[1], e[2], e[3], e[4], 0.03)
	_still.instance_count = list.size()
	if not list.is_empty():
		_still.buffer = _buf
	_buf = keep


## How much of their light the pools of lamp light keep (a woken boss takes it away). Shadows stay as they are.
func dim_still(k: float) -> void:
	_still_mat.set_shader_parameter("dim", k)


## Call last each frame, after everything has been added.
func finish(delta: float) -> void:
	now += delta
	_spark_mat.set_shader_parameter("now", now)
	var i := 0
	while i < _timed.size():
		var e := _timed[i]
		var age: float = now - e.born
		if age > e.life + e.hold:
			_timed[i] = _timed[_timed.size() - 1]
			_timed.pop_back()
			continue
		if age >= 0.0:
			e.set.p = minf(1.0, age / e.life)
			e.set.fade = (1.0 - maxf(0.0, age - e.life) / maxf(e.hold, 0.001)) * e.set.get("soft", 1.0)
			mark(e.at, e.radius, e.dir, e.y, e.set)
		i += 1
	i = 0
	while i < _cuts.size():
		var e := _cuts[i]
		var age: float = now - e.born
		if age > e.life:
			_cuts[i] = _cuts[_cuts.size() - 1]
			_cuts.pop_back()
			continue
		if age >= 0.0:
			line(e.kind, e.a, e.b, e.w, e.c, age / e.life)
		i += 1
	_air.visible_instance_count = _air_n
	if _air_n > 0:
		_air_buf.resize(AIR * FLOATS)
		_air.buffer = _air_buf
	for j in range(_used, _marks.size()):
		_marks[j].visible = false
	_moving.visible_instance_count = _n
	if _n > 0:
		_buf.resize(DECALS * FLOATS)
		_moving.buffer = _buf
	_buf = PackedFloat32Array()


## Everything that is still flying stops being seen: for a cut to another place
func calm() -> void:
	_timed.clear()
	_cuts.clear()
	for i in SPARKS:
		_mm.set_instance_transform(i, Transform3D(Basis(Vector3.ZERO, Vector3(-99, 0.01, 0), Vector3.ZERO), Vector3.ZERO))


func wipe() -> void:
	_timed.clear()
	_cuts.clear()
	set_wires([])
	set_still([])
	begin()
	finish(0.0)
	for i in SPARKS:
		_mm.set_instance_transform(i, Transform3D(Basis(Vector3.ZERO, Vector3(-99, 0.01, 0), Vector3.ZERO), Vector3.ZERO))
