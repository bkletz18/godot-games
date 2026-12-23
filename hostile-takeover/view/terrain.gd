class_name ViewTerrain
extends Node3D
## The ground, cliffs, plants and deposits, built once from the World. Afterwards only small textures and single instances change.

const CHUNK := 16.0
const EDGE := 32.0                    # metres of land drawn past the map's edge

var world: Object
var ground: ShaderMaterial
var cliff: ShaderMaterial
var crystals: Array[Vector2] = []      # where crystal glows
var card := QuadMesh.new()

var _pads: Image
var _pads_tex: ImageTexture
var _claims: Image
var _claims_tex: ImageTexture
var _help: Image
var _help_tex: ImageTexture
var veins: Array[Dictionary] = []      # ore that lies together: {"good","mid": metres,"cells":[Vector2i]}
var _plants := {}                      # cell -> [[multimesh, index, transform, covered]]
var _deposits := {}                    # cell -> [multimesh, index, position, size, start, last left]
var _covered := {}
var _noise: Image
var _claims_seen := 0
var noise: ImageTexture                # shared with the Rift
var _wear: Image                       # where trucks have driven, WEAR_PER points a metre
var _wear_tex: ImageTexture
var _wear_new := false
var _wear_t := 0.0
const WEAR_PER := 4


func build(w: Object, sprite_shader: Shader, mats: Dictionary) -> void:
	world = w
	card.size = Vector2.ONE
	card.center_offset = Vector3(0, 0.5, 0)
	var n := FastNoiseLite.new()
	n.frequency = 0.016
	n.fractal_octaves = 4
	var layers: Array[Image] = []
	for i in 3:
		n.seed = 5 + i * 31
		var im := n.get_seamless_image(256, 256)
		im.convert(Image.FORMAT_L8)
		layers.append(im)
	var bytes := PackedByteArray()
	bytes.resize(256 * 256 * 3)
	var a := layers[0].get_data()
	var b := layers[1].get_data()
	var c := layers[2].get_data()
	for i in 256 * 256:
		bytes[i * 3] = a[i]
		bytes[i * 3 + 1] = b[i]
		bytes[i * 3 + 2] = c[i]
	_noise = Image.create_from_data(256, 256, false, Image.FORMAT_RGB8, bytes)
	var mip := _noise.duplicate() as Image
	mip.generate_mipmaps()

	var cells := Image.create_empty(Defs.LAND.x, Defs.LAND.y, false, Image.FORMAT_RGB8)
	for y in Defs.LAND.y:
		for x in Defs.LAND.x:
			var wet := _wet(x, y)
			cells.set_pixel(x, y, Color(world.soil(x, y), 1.0 if wet else 0.0, 1.0 if _rock(x, y) else 0.0))
	_pads = Image.create_empty(Defs.LAND.x, Defs.LAND.y, false, Image.FORMAT_RGBA8)
	_pads_tex = ImageTexture.create_from_image(_pads)
	_claims = Image.create_empty(Defs.CLAIMS.x, Defs.CLAIMS.y, false, Image.FORMAT_RGBA8)
	_claims_tex = ImageTexture.create_from_image(_claims)
	_help = Image.create_empty(Defs.LAND.x, Defs.LAND.y, false, Image.FORMAT_RGB8)
	_help_tex = ImageTexture.create_from_image(_help)
	noise = ImageTexture.create_from_image(mip)
	_wear = Image.create_empty(int(Defs.LAND.x * Defs.CELL) * WEAR_PER, int(Defs.LAND.y * Defs.CELL) * WEAR_PER, false, Image.FORMAT_L8)
	_wear_tex = ImageTexture.create_from_image(_wear)
	ground = ShaderMaterial.new()
	ground.shader = preload("ground.gdshader")
	for q: Array in [["rock_tex", Art.tex("ground_rock")], ["soil_tex", Art.tex("ground_soil")], ["noise_tex", noise], ["wear", _wear_tex],
			["cells", ImageTexture.create_from_image(cells)], ["pads", _pads_tex], ["claims", _claims_tex], ["help", _help_tex]]:
		ground.set_shader_parameter(q[0], q[1])
	cliff = ShaderMaterial.new()
	cliff.shader = preload("cliff.gdshader")
	cliff.set_shader_parameter("rock_tex", Art.tex("ground_rock"))

	var plane := PlaneMesh.new()
	plane.size = Vector2(CHUNK, CHUNK)
	plane.material = ground
	var size := Vector2(Defs.LAND) * Defs.CELL
	var y0 := -EDGE
	while y0 < size.y + EDGE:
		var x0 := -EDGE
		while x0 < size.x + EDGE:
			var g := MeshInstance3D.new()
			g.mesh = plane
			g.position = Vector3(x0 + CHUNK * 0.5, 0, y0 + CHUNK * 0.5)
			add_child(g)
			var m := _cliffs(int(x0 / 2), int(y0 / 2))
			if m:
				var ci := MeshInstance3D.new()
				ci.mesh = m
				ci.material_override = cliff
				add_child(ci)
			x0 += CHUNK
		y0 += CHUNK
	_scatter(sprite_shader, mats)
	_find_veins()


## A truck went from a to b: two faint lines where its wheels were, a little deeper every time
func drive(a: Vector2, b: Vector2) -> void:
	var d := a.distance_to(b)
	if d < 0.01 or d > 6.0:
		return
	var side := (b - a).normalized().orthogonal() * 0.62
	var n := int(ceilf(d * WEAR_PER))
	for i in n:
		var p := a.lerp(b, float(i) / n)
		for q: Vector2 in [p + side, p - side]:
			var c := Vector2i((q * WEAR_PER).floor())
			if c.x >= 0 and c.y >= 0 and c.x < _wear.get_width() and c.y < _wear.get_height():
				var was := _wear.get_pixelv(c).r
				if was < 0.9:
					_wear.set_pixelv(c, Color(was + 0.10, 0, 0))
					_wear_new = true


## The picture of the tracks only goes to the graphics card every second and a half.
func step(delta: float) -> void:
	_wear_t -= delta
	if _wear_new and _wear_t <= 0.0:
		_wear_new = false
		_wear_t = 1.5
		_wear_tex.update(_wear)


## Joins neighbouring ore cells (diagonals too), so one label can speak for all of them
func _find_veins() -> void:
	var seen := {}
	for c: Vector2i in _deposits:
		if seen.has(c):
			continue
		var good: String = world.deposit(c.x, c.y)
		var list: Array[Vector2i] = [c]
		seen[c] = true
		var i := 0
		while i < list.size():
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var n: Vector2i = list[i] + Vector2i(dx, dy)
					if not seen.has(n) and _deposits.has(n) and world.deposit(n.x, n.y) == good:
						seen[n] = true
						list.append(n)
			i += 1
		var mid := Vector2.ZERO
		for q in list:
			mid += (Vector2(q) + Vector2(0.5, 0.5)) * Defs.CELL / list.size()
		veins.append({"good": good, "mid": mid, "cells": list})


## spots: cell -> 0..1, ore: cells that should pulse. Empty both to clear.
func set_help(spots: Dictionary, ore: Array) -> void:
	_help.fill(Color(0, 0, 0))
	for c: Vector2i in spots:
		if inside(c.x, c.y):
			_help.set_pixelv(c, Color(spots[c], 0, 0))
	for c: Vector2i in ore:
		var was := _help.get_pixelv(c)
		_help.set_pixelv(c, Color(was.r, 1.0, 0))
	_help_tex.update(_help)
	ground.set_shader_parameter("help_k", 0.0 if spots.is_empty() and ore.is_empty() else 1.0)


## What is left of a deposit cell, 0..1
func ore_left(c: Vector2i) -> float:
	if not _deposits.has(c):
		return 0.0
	return 1.0 if _deposits[c][4] < 0 else clampf(float(_deposits[c][4]) / maxf(_deposits[c][3], 1), 0, 1)


## The Rift shares the rules' map with the land but is not drawn here.
static func inside(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < Defs.LAND.x and y < Defs.LAND.y


func _wet(x: int, y: int) -> bool:
	return inside(x, y) and world.water(x, y) if world.has_method("water") else false


func _rock(x: int, y: int) -> bool:
	return not inside(x, y) or (world.blocked(x, y) and not _wet(x, y))


static func h(a: int, b: int, s: int = 0) -> float:
	var n := (a * 374761393 + b * 668265263 + s * 982451653) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float((n ^ (n >> 16)) & 0xffff) / 65535.0


func _n(x: float, y: float) -> float:
	return _noise.get_pixel(posmod(int(x * 5.0), 256), posmod(int(y * 5.0), 256)).r


## Rock cells become boulders and walls: a rough mesh with a point every metre.
func _cliffs(cx: int, cy: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for y in range(cy, cy + 8):
		for x in range(cx, cx + 8):
			if not _rock(x, y):
				continue
			any = true
			for q in 4:
				var ix := x * 2 + q % 2
				var iy := y * 2 + q / 2
				var a := _top(ix, iy)
				var b := _top(ix + 1, iy)
				var c := _top(ix + 1, iy + 1)
				var d := _top(ix, iy + 1)
				if h(ix, iy, 3) < 0.5:
					_tri(st, a, b, c)
					_tri(st, a, c, d)
				else:
					_tri(st, a, b, d)
					_tri(st, b, c, d)
				if q >= 2 and not _rock(x, y + 1):
					_wall(st, d, c, Vector3(0, 0, 1))
				if q % 2 == 1 and not _rock(x + 1, y):
					_wall(st, c, b, Vector3(1, 0, 0))
				if q % 2 == 0 and not _rock(x - 1, y):
					_wall(st, a, d, Vector3(-1, 0, 0))
	return st.commit() if any else null


func _top(ix: int, iy: int) -> Vector3:
	var open := 0
	var out := 0
	for dy in 2:
		for dx in 2:
			var c := Vector2i(floori((ix - dx) / 2.0), floori((iy - dy) / 2.0))
			if not _rock(c.x, c.y):
				open += 1
			if not inside(c.x, c.y):
				out += 1
	var k := _n(ix * 1.7, iy * 1.7)
	var hh := 0.5 + k * 0.7 + h(ix, iy) * 0.35 if open else 0.9 + k * 1.3 + h(ix, iy) * 0.7
	if out == 4:
		var far := maxf(maxf(-ix, ix - Defs.LAND.x * 2.0), maxf(-iy, iy - Defs.LAND.y * 2.0))
		hh += clampf(far * 0.16, 0, 2.6)
	return Vector3(ix + (h(ix, iy, 1) - 0.5) * 0.55, hh, iy + (h(ix, iy, 2) - 0.5) * 0.55)


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, foot: float = 1.0) -> void:
	var nn := (c - a).cross(b - a).normalized()
	for v: Vector3 in [a, b, c]:
		st.set_normal(nn)
		st.set_color(Color(clampf(0.35 + v.y * 0.5, 0.3, 1.1) * foot, 1, clampf((v.y - 1.2) * 0.8, 0, 1)))
		st.add_vertex(v)


func _wall(st: SurfaceTool, a: Vector3, b: Vector3, out: Vector3) -> void:
	var a2 := Vector3(a.x, -0.05, a.z) + out * (0.15 + 0.3 * h(int(a.x * 7), int(a.z * 7)))
	var b2 := Vector3(b.x, -0.05, b.z) + out * (0.15 + 0.3 * h(int(b.x * 7), int(b.z * 7)))
	var nn := (out + Vector3(0, 0.35, 0)).normalized()
	for v: Vector3 in [a, b, b2, a, b2, a2]:
		st.set_normal(nn)
		st.set_color(Color(clampf(0.25 + v.y * 0.6, 0.2, 1.0), 1, 0))
		st.add_vertex(v)


func _scatter(sprite_shader: Shader, mats: Dictionary) -> void:
	var put := {}                       # art name -> [[cell, position, scale]]
	for y in range(-4, Defs.LAND.y + 4):
		for x in range(-4, Defs.LAND.x + 4):
			var r := h(x, y, 9)
			var at := Vector2(x + 0.2 + 0.6 * h(x, y, 10), y + 0.2 + 0.6 * h(x, y, 11)) * Defs.CELL
			var cell := Vector2i(x, y)
			var id := ""
			var s := 1.0
			if _rock(x, y):
				if r < (0.6 if inside(x, y) else 0.3):
					id = "rock_%d" % int(h(x, y, 12) * 3)
					s = 0.8 + 0.6 * h(x, y, 13)
				elif r < 0.75:
					id = "tree_%d" % int(h(x, y, 12) * 2.99)
					s = 0.8 + 0.4 * h(x, y, 13)
			elif world.blocked(x, y) or world.deposit(x, y) != "":
				pass
			elif world.soil(x, y) >= 0.2:
				if r < 0.05:
					id = "tree_2"
					s = 0.5
			elif world.claim_of(x, y) == Defs.PORTAL_CLAIM:
				if r < 0.10 and Vector2(x - 43.5, y - 35.5).length() > 3.4:
					id = "rock_%d" % int(h(x, y, 12) * 3)
					s = 0.3 + 0.2 * h(x, y, 13)
			elif r < 0.012:
				id = "tree_%d" % int(h(x, y, 12) * 2.99)
			elif r < 0.05:
				id = "rock_%d" % int(h(x, y, 12) * 3)
				s = 0.3 + 0.3 * h(x, y, 13)
			if id != "":
				if not put.has(id):
					put[id] = []
				put[id].append([cell, at, s])
			var good: String = world.deposit(x, y) if inside(x, y) else ""
			if good != "":
				var k := "deposit_" + good
				if not put.has(k):
					put[k] = []
				put[k].append([cell, (Vector2(x + 0.5, y + 0.85) + Vector2(h(x, y, 5) - 0.5, (h(x, y, 6) - 0.5) * 0.3) * 0.6) * Defs.CELL, 0.8 + 0.45 * h(x, y, 7)])
				if good == "crystal" and (x + y * 2) % 3 == 0:
					crystals.append(Vector2(x + 0.5, y + 0.5) * Defs.CELL)
	for id: String in put:
		var list: Array = put[id]
		list.sort_custom(func(p: Array, q: Array) -> bool: return p[1].y > q[1].y)
		var info := Art.info(id)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = card
		mm.instance_count = list.size()
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		var m := ShaderMaterial.new()
		m.shader = sprite_shader
		m.set_shader_parameter("tex", info.tex)
		mats[id] = m
		node.material_override = m
		node.custom_aabb = AABB(Vector3(-40, -1, -40), Vector3(Defs.LAND.x * 2 + 80, 20, Defs.LAND.y * 2 + 80))
		add_child(node)
		for i in list.size():
			var e: Array = list[i]
			var s: float = e[2]
			var tr := Transform3D(Basis.from_scale(Vector3(info.w * s, info.h * s, 1)), Vector3(e[1].x, -info.drop * s, e[1].y))
			mm.set_instance_transform(i, tr)
			if id.begins_with("deposit_"):
				_deposits[e[0]] = [mm, i, tr, world.rich(e[0].x, e[0].y), -1]
			else:
				if not _plants.has(e[0]):
					_plants[e[0]] = []
				_plants[e[0]].append([mm, i, tr])


## cells -> company colour with alpha 0.5 for fields and 1 for paved ground. Plants and deposits under them disappear.
func set_pads(cells: Dictionary) -> void:
	_pads.fill(Color(0, 0, 0, 0))
	for c: Vector2i in cells:
		if inside(c.x, c.y):
			_pads.set_pixelv(c, cells[c])
	_pads_tex.update(_pads)
	for c: Vector2i in _covered:
		if not cells.has(c):
			_show(c, true)
	for c: Vector2i in cells:
		if not _covered.has(c):
			_show(c, false)
	_covered = cells.duplicate()


func _show(c: Vector2i, on: bool) -> void:
	for e: Array in _plants.get(c, []):
		e[0].set_instance_transform(e[1], e[2] if on else Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	if _deposits.has(c):
		var d: Array = _deposits[c]
		_size_deposit(d, on)


func _size_deposit(d: Array, on: bool) -> void:
	var tr: Transform3D = d[2]
	var left: float = 1.0 if d[4] < 0 else float(d[4]) / maxf(d[3], 1)
	var s := 0.0 if left <= 0.0 or not on else lerpf(0.35, 1.0, sqrt(minf(left, 1.0)))
	d[0].set_instance_transform(d[1], Transform3D(tr.basis * Basis.from_scale(Vector3.ONE * s), tr.origin))


## left: "x,y" -> what remains
func set_left(left: Dictionary) -> void:
	for k: String in left:
		var c := Vector2i(int(k.get_slice(",", 0)), int(k.get_slice(",", 1)))
		if _deposits.has(c) and _deposits[c][4] != int(left[k]):
			_deposits[c][4] = int(left[k])
			_size_deposit(_deposits[c], not _covered.has(c))


func set_claims(claims: Dictionary, companies: Dictionary) -> void:
	var key := hash(claims)
	if key == _claims_seen:
		return
	_claims_seen = key
	_claims.fill(Color(0, 0, 0, 0))
	for k: String in claims:
		var c := Vector2i(int(k.get_slice(",", 0)), int(k.get_slice(",", 1)))
		var co: Dictionary = companies.get(int(claims[k]), {})
		if c.x >= 0 and c.y >= 0 and c.x < Defs.CLAIMS.x and c.y < Defs.CLAIMS.y and not co.is_empty():
			_claims.set_pixelv(c, Defs.COLORS[int(co.color) % Defs.COLORS.size()])
	_claims_tex.update(_claims)
