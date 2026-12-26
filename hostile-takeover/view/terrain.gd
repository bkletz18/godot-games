class_name ViewTerrain
extends Node3D
## The land. The ground is one mesh that follows the camera and is lifted by the height map on the graphics card. Rocks, plants and deposits
## exist only in the pieces (one claim each) around the camera: worked out on a side thread, then handed over a few at a time.
##
## focus(rect, mid)         every frame: what the camera sees, in metres
## height_at(p)             metres the ground lies above y = 0, exactly as the shaders lift it
## set_pads / set_claims / set_help / set_left / drive      small pictures and piles that change during a game

const EDGE := 32.0                    # metres of land drawn past the map's edge
const PIECE := 16.0                   # metres, a claim
const STONE := 1.0                    # how far ground, cliffs and rocks are charcoal instead of the blue stone of 5.2, 0..1
const WEAR_PER := 4                   # points a metre in the picture of tyre tracks
const WEAR_TILES := 8                 # tiles of 16 m along each side of the window that is on the graphics card
const COMMIT_MS := 1.0                # script time a frame for handing over finished pieces
const SHEETS := [0.7, 1.7, 2.9, 4.3, 6.0]      # metres above the ground of the sheets of mist
const JOBS := 2                       # pieces worked on at once

const Flora := preload("flora.gd")


class Piece:
	var at := Vector2i.ZERO
	var node: MeshInstance3D
	var items: Array = []              # [art name, cell, x, z, scale, metres of rock under it]
	var ores: Array = []               # [art name, cell, x, z, scale, start amount]
	var bufs := {}                     # shape and number -> the instances it adds
	var crystals: Array[Vector2] = []
	var task := -1
	var mesh: Array = []               # corners, normals, colours, straight from the side thread
	var ready := false


var world: Object
var ground: ShaderMaterial
var cliff: ShaderMaterial
var mist: ShaderMaterial
var veins: Array[Dictionary] = []      # ore that lies together: {"good","mid": metres,"cells":[Vector2i]}
var noise: ImageTexture                # shared with the Rift
var height_tex: ImageTexture
var highest := 0.0                     # metres, of the whole map
const SHADE_LAYER := 1 << 17              # what only throws shadows: the moon asks for it, a lamp does not (it would draw every tree of the land six times)
var _made_as: int = Flora.GOOD
var _dark_nodes: Array[MultiMeshInstance3D] = []      # what throws the plants' shadows
var _main := Rect2i()                 # the pieces whose plants are drawn, and those whose plants throw a shadow you may see
var _dark := Rect2i()
var glows := 0                         # goes up when pieces with glowing crystals came or went
var last_ms := 0.0                     # script time of the last focus()

var _land: MeshInstance3D
var _sheets: MultiMeshInstance3D
var _pieces := {}                      # claim -> Piece
var _groups := {}                      # "tree_0:1", a shape and its number -> MultiMesh
var _shades := {}                      # the same for the rough copies that throw the shadows
var _stale := {}                       # art names whose instances have to be put together again
var _high := PackedFloat32Array()      # metres, one a cell
var _kind := PackedByteArray()         # 0 open, 1 rock, 2 water, per cell
var _soil := PackedFloat32Array()
var _ore := {}                         # cell -> good
var _clear := {}                       # cells around nests and lost crates
var _way := PackedByteArray()          # 1 = a ramp or the ground at either end of it, per cell: trodden, nothing lies on it
var _shut := PackedByteArray()         # per claim: 1 = closed region
var _raw := PackedByteArray()          # the noise picture
var _pads: Image
var _pads_tex: ImageTexture
var _claims: Image
var _calm := PackedByteArray()
var _claims_tex: ImageTexture
var _help: Image
var _help_tex: ImageTexture
var _covered := {}
var _claims_seen := 0
var _left := {}                        # cell -> what remains
var _left_seen := {}                   # the same by the state's keys
var _tiles := {}                       # tile -> Image, only where trucks have driven
var _window: Image
var _window_tex: ImageTexture
var _window_at := Vector2i(-999, -999)
var _wear_new := false
var _wear_t := 0.0


func build(w: Object, mats: Dictionary) -> void:
	world = w
	_make_noise()
	_read_world()
	_pads = Image.create_empty(Defs.LAND.x, Defs.LAND.y, false, Image.FORMAT_RGBA8)
	_pads_tex = ImageTexture.create_from_image(_pads)
	_claims = Image.create_empty(Defs.CLAIMS.x, Defs.CLAIMS.y, false, Image.FORMAT_RGBA8)
	_claims_tex = ImageTexture.create_from_image(_claims)
	_help = Image.create_empty(Defs.LAND.x, Defs.LAND.y, false, Image.FORMAT_RGB8)
	_help_tex = ImageTexture.create_from_image(_help)
	_window = Image.create_empty(WEAR_TILES * 16 * WEAR_PER, WEAR_TILES * 16 * WEAR_PER, false, Image.FORMAT_L8)
	_window_tex = ImageTexture.create_from_image(_window)
	ground = ShaderMaterial.new()
	ground.shader = preload("ground.gdshader")
	var shut := _shut_picture()
	for q: Array in [["rock_tex", Art.tex("ground_rock")], ["soil_tex", Art.tex("ground_soil")], ["noise_tex", noise], ["wear", _window_tex], ["wear_size", WEAR_TILES * 16.0], ["closed", shut],
			["cells", _cells_picture()], ["pads", _pads_tex], ["claims", _claims_tex], ["help", _help_tex], ["map_cells", Vector2(Defs.LAND)]]:
		ground.set_shader_parameter(q[0], q[1])
	for id: String in ["rock_h", "soil_h", "plate_h"]:
		var im: Image = (load("res://assets/art/ground_%s.png" % id) as Texture2D).get_image()
		im.convert(Image.FORMAT_L8)
		im.generate_mipmaps()
		ground.set_shader_parameter(id, ImageTexture.create_from_image(im))
	lay_out(w.call("lair", "hills") if w.has_method("lair") else Vector2.INF)
	cliff = ShaderMaterial.new()
	cliff.set_shader_parameter("pads", _pads_tex)
	cliff.shader = preload("cliff.gdshader")
	cliff.set_shader_parameter("rock_tex", Art.tex("ground_rock"))
	cliff.set_shader_parameter("noise_tex", noise)
	for id: String in ["rock_h", "plate_h"]:
		cliff.set_shader_parameter(id, ground.get_shader_parameter(id))
	cliff.set_shader_parameter("stone", STONE)
	ground.set_shader_parameter("stone", STONE)
	mist = ShaderMaterial.new()
	mist.shader = preload("mist.gdshader")
	mist.render_priority = 2
	for q: Array in [["closed", shut], ["noise_tex", noise], ["map_cells", Vector2(Defs.LAND)]]:
		mist.set_shader_parameter(q[0], q[1])
	_land = MeshInstance3D.new()
	_land.mesh = _land_mesh()
	_land.material_override = ground
	_land.custom_aabb = AABB(Vector3(-150, -5, -150), Vector3(300, 30, 300))
	_land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # its shadow comes from the plain copy below
	add_child(_land)
	var shade := MeshInstance3D.new()
	shade.name = "Shade"
	shade.layers = SHADE_LAYER                # for the moon alone: lamps gain nothing from it
	shade.mesh = _land.mesh
	var plain := ShaderMaterial.new()
	plain.shader = preload("ground_shade.gdshader")
	shade.material_override = plain
	shade.custom_aabb = _land.custom_aabb
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_land.add_child(shade)
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE * 224.0
	sheet.subdivide_width = 55
	sheet.subdivide_depth = 55
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = sheet
	mm.instance_count = SHEETS.size()
	for i in SHEETS.size():
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(0, SHEETS[i], 0)))
	_sheets = MultiMeshInstance3D.new()
	_sheets.multimesh = mm
	_sheets.material_override = mist
	_sheets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sheets.custom_aabb = _land.custom_aabb
	add_child(_sheets)
	var dark := ShaderMaterial.new()
	dark.shader = preload("flora_shade.gdshader")
	for id: String in Flora.SHAPES:
		if id == "grass":                     # grows in world_view.gd
			continue
		var m := flora(noise)
		m.set_shader_parameter("tall", true)
		m.set_shader_parameter("tint", Vector3(0.30, 0.30, 0.315) if id.begins_with("rock") or id in ["deposit_oil", "deposit_iron_ore"] else Vector3(0.45, 0.45, 0.45))      # as black as the ground they stand on (INK_GROUND)
		if id.begins_with("tree"):
			m.set_shader_parameter("sway", 0.004)
		mats[id] = m
		for nr: int in Flora.SHAPES[id]:
			var g := MultiMesh.new()
			g.transform_format = MultiMesh.TRANSFORM_3D
			g.use_colors = true                  # always white: without it the simple renderer paints every copy black
			g.use_custom_data = true
			g.mesh = Flora.mesh(id, nr, Flora.GOOD)
			_groups["%s:%d" % [id, nr]] = g
			var n := MultiMeshInstance3D.new()
			n.multimesh = g
			n.material_override = m
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ViewFx.wide(n)
			add_child(n)
			if id in ["bones", "iron", "deposit_oil"]:
				continue
			var sg := MultiMesh.new()              # its shadow comes from a rough copy
			sg.transform_format = MultiMesh.TRANSFORM_3D
			sg.use_colors = true
			sg.use_custom_data = true
			sg.mesh = Flora.mesh(id, nr, Flora.SHADE)
			_shades["%s:%d" % [id, nr]] = sg
			var sn := MultiMeshInstance3D.new()
			sn.multimesh = sg
			sn.material_override = dark
			sn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			sn.layers = SHADE_LAYER
			_dark_nodes.append(sn)
			ViewFx.wide(sn)
			add_child(sn)


## How much of it the graphics setting allows (0 low to 3 ultra). Up to high: plants and stones without thorns and rubble, and without shadows. Ultra: all of it. Hair cracks in the ground from high up.
func set_level(level: int) -> void:
	ground.set_shader_parameter("crisp", level >= 2 and Settings.plus())
	var look: int = Flora.FULL if level >= 3 else Flora.PLAIN      # careful until it has been timed on a real card: then GOOD and shadows for high
	for n in _dark_nodes:
		n.visible = level >= 3
	if look != _made_as:
		_made_as = look
		for id: String in _groups:
			var q := id.split(":")
			_groups[id].mesh = Flora.mesh(q[0], int(q[1]), look)


static func flora(noise_tex: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("flora.gdshader")
	m.set_shader_parameter("noise_tex", noise_tex)
	return m


func _exit_tree() -> void:
	for p: Piece in _pieces.values():
		if p.task >= 0:
			WorkerThreadPool.wait_for_task_completion(p.task)
			p.task = -1


func _make_noise() -> void:
	var n := FastNoiseLite.new()
	n.frequency = 0.016
	n.fractal_octaves = 4
	var layers: Array[PackedByteArray] = []
	for i in 3:
		n.seed = 5 + i * 31
		var im := n.get_seamless_image(256, 256)
		im.convert(Image.FORMAT_L8)
		layers.append(im.get_data())
	_raw.resize(256 * 256 * 3)
	for i in 256 * 256:
		_raw[i * 3] = layers[0][i]
		_raw[i * 3 + 1] = layers[1][i]
		_raw[i * 3 + 2] = layers[2][i]
	var mip := Image.create_from_data(256, 256, false, Image.FORMAT_RGB8, _raw)
	mip.generate_mipmaps()
	noise = ImageTexture.create_from_image(mip)


## Everything the side thread needs, copied out of the world once
func _read_world() -> void:
	var size := Defs.LAND
	_kind.resize(size.x * size.y)
	_soil.resize(size.x * size.y)
	_way.resize(size.x * size.y)
	var ways := world.has_method("way_up")
	for y in size.y:
		for x in size.x:
			var i := y * size.x + x
			_kind[i] = 0 if not world.blocked(x, y) else (2 if world.water(x, y) else 1)
			_soil[i] = world.soil(x, y)
			_way[i] = 1 if ways and world.way_up(x, y) else 0
			var good: String = world.deposit(x, y)
			if good != "":
				_ore[Vector2i(x, y)] = good
	for n: Dictionary in world.nests + world.caches:      # room to see them: nothing grows on them or right in front
		var c := Vector2i((n.at / Defs.CELL).floor())
		for y in range(-1, 3):
			for x in range(-1, 2):
				_clear[c + Vector2i(x, y)] = true
	_shut.resize(Defs.CLAIMS.x * Defs.CLAIMS.y)
	for cy in Defs.CLAIMS.y:
		for cx in Defs.CLAIMS.x:
			_shut[cy * Defs.CLAIMS.x + cx] = 0 if Defs.region_at(Vector2i(cx, cy) * Defs.CLAIM).get("open", false) else 1
	var im: Image = world.height_image()
	_high = im.get_data().to_float32_array()
	height_tex = ImageTexture.create_from_image(im)
	for y in _high:
		highest = maxf(highest, y)
	_find_veins()


## Where the floor is open: 0 next to rock, ore and steps in the land, 1 from about eight metres away. A lair is a trodden arena with a broken rim.
func lay_out(lair: Vector2) -> void:
	var w := Defs.LAND.x
	var d := PackedFloat32Array()
	d.resize(_kind.size())
	for i in d.size():
		var x := i % w
		var y := i / w
		d[i] = 0.0 if _kind[i] != 0 or _ore.has(Vector2i(x, y)) or (world.steep(x, y) and _way[i] == 0) else 99.0
	for i in d.size():
		if i % w > 0 and i >= w:
			d[i] = minf(d[i], minf(minf(d[i - 1], d[i - w]) + 1.0, d[i - w - 1] + 1.4))
			if i % w < w - 1:
				d[i] = minf(d[i], d[i - w + 1] + 1.4)
	for i in range(d.size() - 1, -1, -1):
		if i % w < w - 1 and i < d.size() - w:
			d[i] = minf(d[i], minf(minf(d[i + 1], d[i + w]) + 1.0, d[i + w + 1] + 1.4))
			if i % w > 0:
				d[i] = minf(d[i], d[i + w - 1] + 1.4)
	_calm.resize(d.size())
	for i in d.size():
		var at := (Vector2(i % w, i / w) + Vector2(0.5, 0.5)) * Defs.CELL
		var k := smoothstep(0.8, 3.2, d[i]) * (0.55 + 0.75 * smoothstep(0.35, 0.6, _n(at.x * 0.45, at.y * 0.45)))      # not every open place is swept clean
		if lair != Vector2.INF:
			var far := lair.distance_to(at) + (_n(at.x, at.y) - 0.5) * 6.0
			if far < 23.0:
				k = maxf(k * smoothstep(15.0, 22.0, far), smoothstep(16.0, 11.5, far))
		_calm[i] = int(clampf(k, 0, 1) * 255.0)
	ground.set_shader_parameter("calm_map", ImageTexture.create_from_image(Image.create_from_data(w, Defs.LAND.y, false, Image.FORMAT_L8, _calm)))


func calm_at(c: Vector2i) -> float:
	return _calm[c.y * Defs.LAND.x + c.x] / 255.0 if inside(c.x, c.y) and not _calm.is_empty() else 0.0


func _cells_picture() -> ImageTexture:
	var out := PackedByteArray()
	out.resize(_kind.size() * 4)
	for i in _kind.size():
		out[i * 4] = int(clampf(_soil[i], 0, 1) * 255.0)
		out[i * 4 + 1] = 255 if _kind[i] == 2 else 0
		out[i * 4 + 2] = 255 if _kind[i] == 1 else 0
		out[i * 4 + 3] = 255 if _way[i] == 1 else 0
	return ImageTexture.create_from_image(Image.create_from_data(Defs.LAND.x, Defs.LAND.y, false, Image.FORMAT_RGBA8, out))


## One point a claim and a border of one around the map: white = nobody gets in
func _shut_picture() -> ImageTexture:
	var im := Image.create_empty(Defs.CLAIMS.x + 2, Defs.CLAIMS.y + 2, false, Image.FORMAT_L8)
	im.fill(Color.WHITE)
	for y in Defs.CLAIMS.y:
		for x in Defs.CLAIMS.x:
			if not _shut[y * Defs.CLAIMS.x + x]:
				im.set_pixel(x + 1, y + 1, Color.BLACK)
	return ImageTexture.create_from_image(im)


## Fine around the camera (a point every metre), coarser further out. Its points lie on the middles of cells, so it bends exactly where the height map does.
func _land_mesh() -> ArrayMesh:
	var points := PackedVector3Array()
	var list := PackedInt32Array()
	for ring: Array in [[1, 48, 0], [2, 96, 48], [4, 144, 96]]:
		var step: int = ring[0]
		var half: int = ring[1]
		var hole: int = ring[2]
		var wide := half * 2 / step + 1
		var base := points.size()
		for y in wide:
			for x in wide:
				points.append(Vector3(x * step - half, 0, y * step - half))
		for y in wide - 1:
			for x in wide - 1:
				var px := x * step - half
				var py := y * step - half
				if px >= -hole and py >= -hole and px + step <= hole and py + step <= hole:
					continue
				var i := base + y * wide + x
				if (x + y) % 2 == 0:
					list.append_array([i, i + 1, i + wide + 1, i, i + wide + 1, i + wide])
				else:
					list.append_array([i, i + 1, i + wide, i + 1, i + wide + 1, i + wide])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = points
	a[Mesh.ARRAY_INDEX] = list
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


# ---------------------------------------------------------------- height

func height_at(p: Vector2) -> float:
	var w := Defs.LAND.x
	var x := clampf(p.x / Defs.CELL, 0.0, w) - 0.5
	var y := clampf(p.y / Defs.CELL, 0.0, Defs.LAND.y) - 0.5
	var ix := floori(x)
	var iy := floori(y)
	var fx := x - ix
	var fy := y - iy
	var x0 := maxi(ix, 0)
	var x1 := mini(ix + 1, w - 1)
	var y0 := maxi(iy, 0) * w
	var y1 := mini(iy + 1, Defs.LAND.y - 1) * w
	return lerpf(lerpf(_high[y0 + x0], _high[y0 + x1], fx), lerpf(_high[y1 + x0], _high[y1 + x1], fx), fy)


func _cell_height(x: int, y: int) -> float:
	return _high[clampi(y, 0, Defs.LAND.y - 1) * Defs.LAND.x + clampi(x, 0, Defs.LAND.x - 1)]


# ---------------------------------------------------------------- pieces

## Keeps the pieces around the camera there and lets go of the rest. at_once: wait for all of them (a cut to another place).
func focus(seen: Rect2, mid: Vector2, at_once := false) -> void:
	var t0 := Time.get_ticks_usec()
	var snap := (mid / 4.0).round() * 4.0 + Vector2.ONE
	_land.position = Vector3(snap.x, 0, snap.y)
	_sheets.position = _land.position
	var near := seen.grow(6.0)
	_sheets.visible = _any_shut(near)
	_move_window(mid)
	var want := Rect2i(Vector2i(((seen.position - Vector2(14, 22)) / PIECE).floor()), Vector2i.ZERO)      # further to the north: tall things there throw shadows this way
	want.end = Vector2i(((seen.end + Vector2(14, 12)) / PIECE).floor()) + Vector2i.ONE
	var keep := want.grow(1)
	for c: Vector2i in _pieces.keys():
		if not keep.has_point(c):
			var p: Piece = _pieces[c]
			if p.task >= 0:
				if not WorkerThreadPool.is_task_completed(p.task):
					continue
				WorkerThreadPool.wait_for_task_completion(p.task)
			if p.node:
				p.node.queue_free()
			for id: String in p.bufs:
				_stale[id] = true
			_pieces.erase(c)
			glows += 0 if p.crystals.is_empty() else 1
	var main := _around(seen, 3.0, 4.0, 3.0, 8.0)
	var dark := _around(seen, 13.0, 5.0, 3.0, 13.0)
	if main != _main or dark != _dark:
		_main = main
		_dark = dark
		for id: String in _groups:
			_stale[id] = true
	var busy := 0
	for p: Piece in _pieces.values():
		if p.task >= 0:
			busy += 1
	if busy < JOBS or at_once:
		var todo: Array[Vector2i] = []
		for y in range(want.position.y, want.end.y):
			for x in range(want.position.x, want.end.x):
				if not _pieces.has(Vector2i(x, y)):
					todo.append(Vector2i(x, y))
		if not todo.is_empty():
			var c := mid / PIECE - Vector2(0.5, 0.5)
			todo.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return c.distance_squared_to(a) < c.distance_squared_to(b))
			for at in todo:
				if busy >= JOBS and not at_once:
					break
				var p := Piece.new()
				p.at = at
				_pieces[at] = p
				if _hidden(at):
					p.ready = true
					continue
				p.task = WorkerThreadPool.add_task(_work.bind(p))
				busy += 1
	for p: Piece in _pieces.values():
		if p.task < 0:
			continue
		if at_once or WorkerThreadPool.is_task_completed(p.task):
			WorkerThreadPool.wait_for_task_completion(p.task)
			p.task = -1
			_hand_over(p)
			if not at_once and Time.get_ticks_usec() - t0 > COMMIT_MS * 1000.0:
				break
	if not _stale.is_empty():
		for id: String in _stale.keys():
			_gather(id)
			_stale.erase(id)
			if not at_once and Time.get_ticks_usec() - t0 > COMMIT_MS * 1500.0:
				break
	last_ms = (Time.get_ticks_usec() - t0) / 1000.0


func _around(seen: Rect2, left: float, up: float, right: float, down: float) -> Rect2i:
	var a := Vector2i(((seen.position - Vector2(left, up)) / PIECE).floor())
	return Rect2i(a, Vector2i(((seen.end + Vector2(right, down)) / PIECE).floor()) + Vector2i.ONE - a)


## How many pieces are still being worked on
func waiting() -> int:
	var n := 0
	for p: Piece in _pieces.values():
		n += 0 if p.ready else 1
	return n


## Places of the crystals that glow near the camera
func crystals() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p: Piece in _pieces.values():
		if p.ready:
			out.append_array(p.crystals)
	return out


func _closed_claim(c: Vector2i) -> bool:
	return c.x < 0 or c.y < 0 or c.x >= Defs.CLAIMS.x or c.y >= Defs.CLAIMS.y or _shut[c.y * Defs.CLAIMS.x + c.x] == 1


## So deep in a closed region that the mist swallows it whole
func _hidden(c: Vector2i) -> bool:
	for y in range(-1, 2):
		for x in range(-1, 2):
			if not _closed_claim(c + Vector2i(x, y)):
				return false
	return true


func _any_shut(r: Rect2) -> bool:
	var a := Vector2i((r.position / PIECE).floor())
	var b := Vector2i((r.end / PIECE).floor())
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			if _closed_claim(Vector2i(x, y)):
				return true
	return false


func _hand_over(p: Piece) -> void:
	p.ready = true
	glows += 0 if p.crystals.is_empty() else 1
	if not p.mesh.is_empty():
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = p.mesh[0]
		a[Mesh.ARRAY_NORMAL] = p.mesh[1]
		a[Mesh.ARRAY_COLOR] = p.mesh[2]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		p.node = MeshInstance3D.new()
		p.node.mesh = m
		p.node.material_override = cliff
		p.node.custom_aabb = AABB(Vector3(p.at.x * PIECE - 2, -1, p.at.y * PIECE - 2), Vector3(PIECE + 4, 18, PIECE + 4))
		add_child(p.node)
		p.mesh = []
	for o: Array in p.ores:
		o[5] = world.rich(o[1].x, o[1].y)
	_fill(p)


## The instances a piece adds, without what lies under buildings
func _fill(p: Piece) -> void:
	for id: String in p.bufs:
		_stale[id] = true
	p.bufs = {}
	for e: Array in p.items:
		if not _covered.has(e[1]):
			_put(p, e[0], e[2], e[3], e[4], e[5])
	for o: Array in p.ores:
		if _covered.has(o[1]):
			continue
		var left := 1.0 if not _left.has(o[1]) else clampf(float(_left[o[1]]) / maxf(o[5], 1), 0, 1)
		if left > 0.0:
			_put(p, o[0], o[2], o[3], o[4] * lerpf(0.35, 1.0, sqrt(left)), 0.0)


func _put(p: Piece, id: String, x: float, z: float, s: float, raise: float) -> void:
	var a := h(int(x * 64.0), int(z * 64.0), 77) * TAU            # each turned its own way, so no two next to each other look the same
	var wide := s * (0.90 + 0.25 * h(int(x * 64.0), int(z * 64.0), 78))
	id += ":%d" % int(h(int(x * 64.0), int(z * 64.0), 79) * 0.999 * Flora.SHAPES[id])
	if id.begins_with("grave") or id.begins_with("bones"):       # these look at you
		a = sin(a) * 0.55
	if not p.bufs.has(id):
		p.bufs[id] = PackedFloat32Array()
		_stale[id] = true
	var buf: PackedFloat32Array = p.bufs[id]
	buf.append_array([cos(a) * wide, 0, sin(a) * wide, x, 0, s, 0, 0, -sin(a) * wide, 0, cos(a) * wide, z, 1, 1, 1, 1, raise, 0, 0, 0])


## One draw per shape: all pieces' instances behind each other
func _gather(id: String) -> void:
	for q: Array in [[_groups[id], _main], [_shades.get(id), _dark]]:
		var g: MultiMesh = q[0]
		if g == null:
			continue
		var all := PackedFloat32Array()
		for p: Piece in _pieces.values():
			if p.bufs.has(id) and (q[1] as Rect2i).has_point(p.at):
				all.append_array(p.bufs[id])
		var n := all.size() / 20
		if g.instance_count < n:
			g.instance_count = n + 48
		g.visible_instance_count = n
		if n > 0:
			all.resize(g.instance_count * 20)
			g.buffer = all


# ---- on the side thread: only reads, and writes only into its own piece

static func h(a: int, b: int, s: int = 0) -> float:
	var n := (a * 374761393 + b * 668265263 + s * 982451653) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float((n ^ (n >> 16)) & 0xffff) / 65535.0


func _n(x: float, y: float) -> float:
	return _raw[(posmod(int(y * 5.0), 256) * 256 + posmod(int(x * 5.0), 256)) * 3] / 255.0


static func inside(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < Defs.LAND.x and y < Defs.LAND.y


func _open(x: int, y: int) -> bool:
	return inside(x, y) and _shut[(y / Defs.CLAIM) * Defs.CLAIMS.x + x / Defs.CLAIM] == 0


func _rock(x: int, y: int) -> bool:
	if _open(x, y):
		return _kind[y * Defs.LAND.x + x] == 1
	# closed land is only scenery: a broken rim of rock along the border, then lumps
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if _open(x + d.x, y + d.y):
			return h(x, y, 20) < 0.86
		if _open(x + d.x * 2, y + d.y * 2):
			return h(x, y, 21) < 0.5
	return _n(x * 0.9, y * 0.9) > 0.60


func _work(p: Piece) -> void:
	var o := p.at * Defs.CLAIM
	var tops := {}
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	for y in range(o.y, o.y + Defs.CLAIM):
		for x in range(o.x, o.x + Defs.CLAIM):
			if _rock(x, y):
				_boulder(x, y, tops, v, n, c)
			_things(p, x, y, tops)
			_litter(x, y, v, n, c)
	if not v.is_empty():
		p.mesh = [v, n, c]


## Loose stones and roots on open ground. Only scenery: nothing bumps into them. They share the mesh of the boulders; green 0.5 marks a stone, 0 a root, and both vanish under a floor.
func _litter(x: int, y: int, v: PackedVector3Array, n: PackedVector3Array, col: PackedColorArray) -> void:
	if not _open(x, y) or _rock(x, y) or _ore.has(Vector2i(x, y)) or _kind[y * Defs.LAND.x + x] != 0 or _way[y * Defs.LAND.x + x] == 1:
		return
	var soil := _soil[y * Defs.LAND.x + x] >= 0.2
	var near := _rock(x + 1, y) or _rock(x - 1, y) or _rock(x, y + 1) or _rock(x, y - 1)
	var calm := calm_at(Vector2i(x, y))
	var heap := _n(x * 2.3 + 40.0, y * 2.3) + 0.12      # stones that fell off a rock lie at its foot
	if calm < 0.45 and near and not soil:             # broken slabs lie along the rim, the biggest where the floor ends
		for i in 2:
			if h(x, y, 120 + i) < 0.30:
				_stone(Vector2(x + h(x, y, 122 + i), y + h(x, y, 124 + i)) * Defs.CELL, 0.28 + 0.5 * pow(h(x, y, 126 + i), 2.0), x * 17 + i, y, v, n, col)
	var many := int(clampf((heap - 0.44) * 26.0, 0.0, 6.0)) if near and not soil else 0
	for i in many:
		var at := Vector2(x + h(x, y, 50 + i), y + h(x, y, 70 + i)) * Defs.CELL
		var big := pow(h(x, y, 90 + i), 3.0)
		_stone(at, 0.07 + big * (0.36 if near else 0.24), x * 31 + i, y, v, n, col)
	if calm >= 0.45 and not soil and not near:                 # and a few lie about on the open floor, in loose handfuls: knee-high at most, so nothing hides behind them
		var few := int(clampf((heap - 0.66) * 26.0, 0.0, 3.0)) + (1 if h(x, y, 130) < 0.08 else 0)
		var mid := Vector2(x + h(x, y, 131), y + h(x, y, 132))
		for i in few:
			var off := Vector2.from_angle(h(x, y, 140 + i) * TAU) * (0.08 + 0.55 * h(x, y, 150 + i)) if i > 0 else Vector2.ZERO
			_stone((mid + off) * Defs.CELL, 0.07 + 0.27 * pow(h(x, y, 160 + i), 2.0), x * 13 + i, y, v, n, col)
	if calm < 0.6 and h(x, y, 41) < (0.03 if not near else 0.09):
		_root(Vector2(x + 0.5, y + 0.5) * Defs.CELL, x, y, v, n, col)


func _face(core: Vector3, a: Vector3, b: Vector3, c: Vector3, v: PackedVector3Array, n: PackedVector3Array, col: PackedColorArray, tint: Color) -> void:
	var nn := (c - a).cross(b - a).normalized()
	nn = nn if nn.dot(a + b + c - core * 3.0) > 0.0 else -nn
	for q: Vector3 in [a, b, c]:
		v.append(q)
		n.append(nn)
		col.append(tint)


func _stone(at: Vector2, r: float, sx: int, sy: int, v: PackedVector3Array, n: PackedVector3Array, col: PackedColorArray) -> void:
	var sides := 5 + int(h(sx, sy, 1) * 2.99)
	var low: Array[Vector3] = []
	var top: Array[Vector3] = []
	var turn := h(sx, sy, 2) * TAU
	var long := 0.65 + 0.5 * h(sx, sy, 3)
	var tall := r * (0.55 + 0.6 * h(sx, sy, 4))
	var lean := Vector2.from_angle(turn * 3.0) * r * 0.25
	for i in sides:
		var a := TAU * (i + 0.6 * h(sx, sy, 10 + i)) / sides
		var d := Vector2(cos(a), sin(a) * long).rotated(turn) * r
		low.append(Vector3(at.x + d.x, -0.05, at.y + d.y))
		var k := 0.45 + 0.35 * h(sx, sy, 20 + i)
		top.append(Vector3(at.x + d.x * k + lean.x, tall * (0.75 + 0.4 * h(sx, sy, 30 + i)), at.y + d.y * k + lean.y))
	var mid := Vector3(at.x + lean.x, tall * 1.12, at.y + lean.y)
	var tint := Color(0.75 + 0.25 * h(sx, sy, 5), 0.5, 0)
	for i in sides:
		var j := (i + 1) % sides
		_face(Vector3(at.x, 0, at.y), low[i], top[i], top[j], v, n, col, tint)
		_face(Vector3(at.x, 0, at.y), low[i], top[j], low[j], v, n, col, tint)
		_face(Vector3(at.x, 0, at.y), top[i], mid, top[j], v, n, col, tint)


## A root that dips in and out of the ground
func _root(from: Vector2, x: int, y: int, v: PackedVector3Array, n: PackedVector3Array, col: PackedColorArray) -> void:
	for arm in 1 + int(h(x, y, 60) * 2.5):
		var at := from
		var dir := h(x, y, 61 + arm) * TAU
		var thick := 0.05 + 0.06 * h(x, y, 65 + arm)
		var count := 22 + int(h(x, y, 68) * 16.0)
		var ring: Array[Vector3] = []
		for i in count:
			var k := float(i) / (count - 1)
			var r := thick * (1.0 - k * 0.8) * minf(1.0, 0.25 + i * 0.25) * (0.85 + 0.3 * h(x * 5 + i, y, 69))
			var side := Vector2.from_angle(dir + PI * 0.5)
			var up := r * (0.1 + 0.8 * sin(i * 0.7 + arm * 2.0))
			var now: Array[Vector3] = []
			for s in 6:
				var a := TAU * s / 6.0
				var o := side * cos(a) * r
				now.append(Vector3(at.x + o.x, up + sin(a) * r, at.y + o.y))
			if i > 0 and not _rock(floori(at.x / Defs.CELL), floori(at.y / Defs.CELL)):
				var core := (ring[0] + ring[3] + now[0] + now[3]) * 0.25
				for s in 6:
					var t := (s + 1) % 6
					_face(core, ring[s], now[s], now[t], v, n, col, Color(1.0 - 0.3 * k, 0, 0))
					_face(core, ring[s], now[t], ring[t], v, n, col, Color(1.0 - 0.3 * k, 0, 0))
			ring = now
			dir += (h(x * 17 + i, y, 62 + arm) - 0.5) * 1.1
			at += Vector2.from_angle(dir) * 0.2


## A rock cell: four squares on top, and walls where it borders open ground
func _boulder(x: int, y: int, tops: Dictionary, v: PackedVector3Array, n: PackedVector3Array, col: PackedColorArray) -> void:
	for q in 4:
		var ix := x * 2 + q % 2
		var iy := y * 2 + q / 2
		var a := _top(ix, iy, tops)
		var b := _top(ix + 1, iy, tops)
		var c := _top(ix + 1, iy + 1, tops)
		var d := _top(ix, iy + 1, tops)
		var mid := (a + b + c + d) * 0.25          # four faces that meet in a broken point: a crag, not a roof
		mid += Vector3((h(ix, iy, 21) - 0.5) * 0.5, -0.10 + 0.62 * pow(h(ix, iy, 22), 2.0) * (0.35 if _by_way(x, y) else 1.0), (h(ix, iy, 23) - 0.5) * 0.5)
		_tri(a, b, mid, v, n, col)
		_tri(b, c, mid, v, n, col)
		_tri(c, d, mid, v, n, col)
		_tri(d, a, mid, v, n, col)
		if q >= 2 and not _rock(x, y + 1):
			_wall(ix, iy + 1, ix + 1, iy + 1, Vector3(0, 0, 1), tops, v, n, col)
		if q < 2 and not _rock(x, y - 1):
			_wall(ix + 1, iy, ix, iy, Vector3(0, 0, -1), tops, v, n, col)
		if q % 2 == 1 and not _rock(x + 1, y):
			_wall(ix + 1, iy + 1, ix + 1, iy, Vector3(1, 0, 0), tops, v, n, col)
		if q % 2 == 0 and not _rock(x - 1, y):
			_wall(ix, iy, ix, iy + 1, Vector3(-1, 0, 0), tops, v, n, col)


## The top of the rock at a point (metres), as metres above the ground there. Beside a step in the land it reaches up to the higher side, so the step gets a real face.
func _top(ix: int, iy: int, tops: Dictionary) -> Vector3:
	var key := Vector2i(ix, iy)
	if tops.has(key):
		return tops[key]
	var open := 0
	var high := -99.0
	for dy in 2:
		for dx in 2:
			var cx := floori((ix - dx) / 2.0)
			var cy := floori((iy - dy) / 2.0)
			if not _rock(cx, cy):
				open += 1
			high = maxf(high, _cell_height(cx, cy))
	var k := _n(ix * 1.7, iy * 1.7)
	var at := Vector2(ix + (h(ix, iy, 1) - 0.5) * 0.55, iy + (h(ix, iy, 2) - 0.5) * 0.55)
	var up := 0.4 + k * 0.6 + h(ix, iy) * 0.35 if open else 0.75 + k * 1.2 + h(ix, iy) * 0.6
	var step := high - height_at(at)
	if step > 0.8:                             # the brow of a terrace: flatter, level with the ground above
		up = step + 0.15 + k * 0.45 + h(ix, iy) * 0.25
	var out := Vector3(at.x, up, at.y)
	tops[key] = out
	return out


func _tri(a: Vector3, b: Vector3, c: Vector3, v: PackedVector3Array, n: PackedVector3Array, col: PackedColorArray) -> void:
	var ga := Vector3(a.x, a.y + height_at(Vector2(a.x, a.z)), a.z)
	var gb := Vector3(b.x, b.y + height_at(Vector2(b.x, b.z)), b.z)
	var gc := Vector3(c.x, c.y + height_at(Vector2(c.x, c.z)), c.z)
	var nn := (gc - ga).cross(gb - ga).normalized()
	for p: Vector3 in [a, b, c]:
		v.append(p)
		n.append(nn)
		col.append(Color(clampf(0.35 + p.y * 0.5, 0.3, 1.0), 1, clampf((p.y - 1.2) * 0.8, 0, 1)))


## From the edge of the top down into the ground, in as many ledges as it is tall. a and b are corners of the grid, so walls that meet share their points.
func _wall(ax: int, ay: int, bx: int, by: int, out: Vector3, tops: Dictionary, v: PackedVector3Array, n: PackedVector3Array, col: PackedColorArray) -> void:
	var pa := _side(ax, ay, tops)
	var pb := _side(bx, by, tops)
	var rows := maxi(pa.size(), pb.size())
	var full := maxf(pa[0].y, pb[0].y)
	for i in rows - 1:
		var a0 := pa[mini(i, pa.size() - 1)]
		var b0 := pb[mini(i, pb.size() - 1)]
		var a1 := pa[mini(i + 1, pa.size() - 1)]
		var b1 := pb[mini(i + 1, pb.size() - 1)]
		for t: Array in [[a0, b0, b1], [a0, b1, a1]]:
			var nn: Vector3 = ((t[2] as Vector3) - t[0]).cross((t[1] as Vector3) - t[0])
			if nn.length_squared() < 0.000001:
				continue
			nn = nn.normalized()
			if nn.dot(out) < 0.0:
				nn = -nn
			for p: Vector3 in t:
				v.append(p)
				n.append(nn)
				col.append(Color(clampf(0.42 + p.y * 0.6 / maxf(1.0, full * 0.8), 0.3, 1.0), 1, 0))


## The points down the side of the rock at one corner of the grid, from its top into the ground, leaning out towards the open cells
func _side(ix: int, iy: int, tops: Dictionary) -> PackedVector3Array:
	var key := Vector3i(ix, iy, 1)
	if tops.has(key):
		return tops[key]
	var top := _top(ix, iy, tops)
	var out := Vector3.ZERO
	for dy in 2:
		for dx in 2:
			if not _rock(floori((ix - dx) / 2.0), floori((iy - dy) / 2.0)):
				out += Vector3(0.5 - dx, 0, 0.5 - dy)
	out = out.normalized()
	var rows := clampi(int(top.y / 0.85), 1, 6)
	var list := PackedVector3Array([top])
	for i in range(1, rows + 1):
		var k := float(i) / rows
		var p := Vector3(top.x, lerpf(top.y, -0.15, k), top.z) + out * (0.12 + 0.18 * k + 0.30 * h(ix, iy, i + 30))
		if i < rows:
			p.y += (h(ix, iy, i + 40) - 0.5) * 0.3
		list.append(p)
	tops[key] = list
	return list


func _by_way(x: int, y: int) -> bool:
	for dy in range(-2, 2):                # what stands south of a ramp leans over it on the screen
		for dx in range(-1, 2):
			if inside(x + dx, y + dy) and _way[(y + dy) * Defs.LAND.x + x + dx] == 1:
				return true
	return false


## Plants, loose rocks and ore of one cell
func _things(p: Piece, x: int, y: int, tops: Dictionary) -> void:
	var r := h(x, y, 9)
	var at := Vector2(x + 0.2 + 0.6 * h(x, y, 10), y + 0.2 + 0.6 * h(x, y, 11)) * Defs.CELL
	var cell := Vector2i(x, y)
	var open := _open(x, y)
	var id := ""
	var s := 1.0
	var raise := 0.0
	var kind := _kind[y * Defs.LAND.x + x] if open else 0
	if _rock(x, y):
		if open and _by_way(x, y):         # nothing stands up beside a ramp, or it would hide whoever walks there
			pass
		elif r < (0.45 if open else 0.3):
			id = "rock_%d" % int(h(x, y, 12) * 2.99)
			s = 0.7 + 0.5 * h(x, y, 13)
		elif r < (0.62 if open else 0.7):
			id = "tree_%d" % int(h(x, y, 12) * 2.99)
			s = 1.0 + 0.45 * h(x, y, 13)
		if id != "":
			raise = maxf(0.0, _top(roundi(at.x), roundi(at.y), tops).y - 0.55)
	elif not open:
		if r < 0.10:
			id = "tree_%d" % int(h(x, y, 12) * 2.99)
		elif r < 0.16:
			id = "rock_%d" % int(h(x, y, 12) * 2.99)
			s = 0.5 + 0.4 * h(x, y, 13)
	elif kind != 0 or _ore.has(cell) or _way[y * Defs.LAND.x + x] == 1:
		pass
	elif _soil[y * Defs.LAND.x + x] >= 0.2:
		if r < 0.05:
			id = "tree_2"
			s = 0.5
	elif Vector2i(x / Defs.CLAIM, y / Defs.CLAIM) == Defs.PORTAL_CLAIM:
		if r < 0.10 and Vector2(x - Defs.PORTAL_CLAIM.x * Defs.CLAIM - 3.5, y - Defs.PORTAL_CLAIM.y * Defs.CLAIM - 3.5).length() > 3.4:
			id = "rock_%d" % int(h(x, y, 12) * 2.99)
			s = 0.3 + 0.2 * h(x, y, 13)
	elif not (_rock(x + 1, y) or _rock(x - 1, y) or _rock(x, y + 1) or _rock(x, y - 1)):
		if r > 0.985 and not _by_way(x, y):    # and the bones of someone who was let go
			id = "bones"
			s = 0.8 + 0.3 * h(x, y, 13)
		elif r < 0.012:                      # out in the open only a low stone here and there: whatever stands up lines the cliffs
			id = "rock_%d" % int(h(x, y, 12) * 2.99)
			s = 0.25 + 0.15 * h(x, y, 13)
	elif r < 0.012:
		id = "tree_%d" % int(h(x, y, 12) * 2.99)
	elif r < 0.05:
		id = "rock_%d" % int(h(x, y, 12) * 2.99)
		s = 0.3 + 0.3 * h(x, y, 13)
	elif r < 0.17 and _soil[y * Defs.LAND.x + x] < 0.05 and not _by_way(x, y):      # at the foot of the cliffs lie those who came before
		id = ["grave", "grave", "bones", "iron"][int(h(x, y, 12) * 3.99)]
		s = 0.85 + 0.3 * h(x, y, 13)
	if id != "" and not _clear.has(cell):
		p.items.append([id, cell, at.x, at.y, s, raise])
	if open and _ore.has(cell):
		var good: String = _ore[cell]
		var q := (Vector2(x + 0.5, y + 0.85) + Vector2(h(x, y, 5) - 0.5, (h(x, y, 6) - 0.5) * 0.3) * 0.6) * Defs.CELL
		p.ores.append(["deposit_" + good, cell, q.x, q.y, (0.8 + 0.45 * h(x, y, 7)) * (0.5 if _clear.has(cell) else 1.0), 1])
		if good == "crystal" and (x + y * 2) % 3 == 0:
			p.crystals.append(Vector2(x + 0.5, y + 0.5) * Defs.CELL)


# ---------------------------------------------------------------- tyre tracks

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
			var t := Vector2i((q / PIECE).floor())
			var im: Image = _tiles.get(t)
			if im == null:
				im = Image.create_empty(16 * WEAR_PER, 16 * WEAR_PER, false, Image.FORMAT_L8)
				_tiles[t] = im
			var c := Vector2i(((q - Vector2(t) * PIECE) * WEAR_PER).floor()).clampi(0, 16 * WEAR_PER - 1)
			var was := im.get_pixelv(c).r
			if was < 0.9:
				var now := Color(was + 0.10, 0, 0)
				im.set_pixelv(c, now)
				if Rect2i(_window_at, Vector2i.ONE * WEAR_TILES).has_point(t):
					_window.set_pixelv(c + _slot(t), now)
					_wear_new = true


static func _slot(t: Vector2i) -> Vector2i:
	return Vector2i(posmod(t.x, WEAR_TILES), posmod(t.y, WEAR_TILES)) * 16 * WEAR_PER


## The window of tracks moves with the camera, a tile at a time
func _move_window(mid: Vector2) -> void:
	var at := Vector2i((mid / PIECE).round()) - Vector2i.ONE * (WEAR_TILES / 2)
	if at == _window_at:
		return
	var old := Rect2i(_window_at, Vector2i.ONE * WEAR_TILES)
	_window_at = at
	for y in WEAR_TILES:
		for x in WEAR_TILES:
			var t := at + Vector2i(x, y)
			if old.has_point(t):
				continue
			var r := Rect2i(_slot(t), Vector2i.ONE * 16 * WEAR_PER)
			if _tiles.has(t):
				_window.blit_rect(_tiles[t], Rect2i(Vector2i.ZERO, r.size), r.position)
			else:
				_window.fill_rect(r, Color.BLACK)
	ground.set_shader_parameter("wear_mid", (Vector2(at) + Vector2.ONE * WEAR_TILES * 0.5) * PIECE)
	if not _tiles.is_empty():
		_window_tex.update(_window)
		_wear_new = false


## The picture of the tracks only goes to the graphics card every second and a half.
func step(delta: float) -> void:
	_wear_t -= delta
	if _wear_new and _wear_t <= 0.0:
		_wear_new = false
		_wear_t = 1.5
		_window_tex.update(_window)


# ---------------------------------------------------------------- what changes during a game

## Joins neighbouring ore cells (diagonals too), so one label can speak for all of them
func _find_veins() -> void:
	var seen := {}
	for c: Vector2i in _ore:
		if seen.has(c):
			continue
		var good: String = _ore[c]
		var list: Array[Vector2i] = [c]
		seen[c] = true
		var i := 0
		while i < list.size():
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var n: Vector2i = list[i] + Vector2i(dx, dy)
					if not seen.has(n) and _ore.get(n, "") == good:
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
	if not _ore.has(c):
		return 0.0
	return 1.0 if not _left.has(c) else clampf(float(_left[c]) / maxf(world.rich(c.x, c.y), 1), 0, 1)


func _touch(cells: Array) -> void:
	var done := {}
	for c: Vector2i in cells:
		var at := Vector2i(floori(c.x / float(Defs.CLAIM)), floori(c.y / float(Defs.CLAIM)))
		if not done.has(at):
			done[at] = true
			if _pieces.has(at) and _pieces[at].ready:
				_fill(_pieces[at])


## cells -> company colour with alpha 0.5 for fields and 1 for paved ground. Plants and deposits under them disappear.
func set_pads(cells: Dictionary) -> void:
	_pads.fill(Color(0, 0, 0, 0))
	for c: Vector2i in cells:
		if inside(c.x, c.y):
			_pads.set_pixelv(c, cells[c])
	_pads_tex.update(_pads)
	var changed := []
	for c: Vector2i in _covered:
		if not cells.has(c):
			changed.append(c)
	for c: Vector2i in cells:
		if not _covered.has(c):
			changed.append(c)
	_covered = cells
	_touch(changed)


## left: "x,y" -> what remains
func set_left(left: Dictionary) -> void:
	var changed := []
	for k: String in left:
		var n := int(left[k])
		if _left_seen.get(k, -1) != n:
			_left_seen[k] = n
			var c := Vector2i(int(k.get_slice(",", 0)), int(k.get_slice(",", 1)))
			_left[c] = n
			changed.append(c)
	_touch(changed)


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
