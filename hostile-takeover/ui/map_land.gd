class_name UiMapLand
extends RefCounted
## The land as four small textures, one texel a cell or a plot. The shader makes the picture out of them, so it is sharp at any zoom
## and the big map and the small one share the same work. The land itself is read once, a few rows a frame. After that only plots change.

const ROWS := 12                      # read in one go. The whole land takes under 20 frames

var done := false
var fields: Array = []                # [middle in cells, good, cells] of every field of ore
var turn := 0                         # goes up whenever a texture changed, so a picture of the land knows it is old
var _world: World
var _row := 0
var _ground: PackedByteArray
var _ore: PackedByteArray
var _mats: Array[ShaderMaterial] = []
var _tex := {}
var _plots_key := -1
var _look := 0.0
var _shader: Shader = load("res://ui/map.gdshader")


## A material to draw the land with. Each has its own window on it, the big map's ("paper") or the small one's ("ink"), see UiSkin.SHEET.
func material(sheet := "paper") -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader
	var cols := PackedColorArray(Defs.COLORS)
	cols.resize(8)
	m.set_shader_parameter("owners", cols)
	m.set_shader_parameter("land", Vector2(Defs.LAND))
	m.set_shader_parameter("claim", float(Defs.CLAIM))
	var look: Dictionary = UiSkin.SHEET[sheet]
	for id: String in look:
		m.set_shader_parameter(id, PackedColorArray(look[id]) if look[id] is Array else look[id])
	m.set_shader_parameter("ores", PackedColorArray(Defs.DEPOSITS.map(func(g: String) -> Color: return UiSkin.ORE[g])))
	for id: String in _tex:
		m.set_shader_parameter(id, _tex[id])
	_mats.append(m)
	return m


func _put(id: String, im: Image) -> void:
	turn += 1
	if _tex.has(id) and (_tex[id] as ImageTexture).get_size() == Vector2(im.get_size()):
		(_tex[id] as ImageTexture).update(im)
		return
	_tex[id] = ImageTexture.create_from_image(im)
	for m in _mats:
		m.set_shader_parameter(id, _tex[id])


## Call it while a map shows. True once the land is there.
func follow(ui: UiRoot) -> bool:
	if _world == null or _world.seed_value != int(ui.state["seed"]):
		_world = ui.rules.sim().world
		_row = 0
		_plots_key = -1
		done = false
		fields.clear()
		var n := Defs.LAND.x * Defs.LAND.y * 4
		_ground.resize(n)
		_ore.resize(n)
		_ore.fill(0)
	if not done:
		_read()
	elif fields.is_empty():               # a frame of its own
		_find_fields()
	var now := Time.get_ticks_msec() / 1000.0
	if now > _look or _plots_key == -1:
		_look = now + 0.4
		_plots(ui)
	return done


func _read() -> void:
	var w := _world
	var wide := Defs.LAND.x
	for y in range(_row, mini(_row + ROWS, Defs.LAND.y)):
		var i := y * wide * 4
		for x in wide:
			_ground[i] = roundi(clampf(w.soil(x, y), 0.0, 1.0) * 255.0)
			var wet := w.water(x, y)
			_ground[i + 1] = 255 if not wet and w.blocked(x, y) else 0
			_ground[i + 2] = 255 if wet else 0
			var g := w.deposit(x, y)
			_ground[i + 3] = 255 if g != "" else 0
			if w.steep(x, y):             # the map draws ramps pale, so the ways up stand out
				_ore[i + 3] = 255
			if g != "":
				_ore[i] = Defs.DEPOSITS.find(g) + 1
			i += 4
	_row += ROWS
	if _row < Defs.LAND.y:
		return
	done = true
	_put("ground", Image.create_from_data(wide, Defs.LAND.y, false, Image.FORMAT_RGBA8, _ground))
	var high: Image = w.call("height_image") if w.has_method("height_image") else Image.create_empty(wide, Defs.LAND.y, false, Image.FORMAT_RF)
	_ramps(high)
	_put("ore", Image.create_from_data(wide, Defs.LAND.y, false, Image.FORMAT_RGBA8, _ore))
	high = high.duplicate()
	high.convert(Image.FORMAT_RH)         # every card can smooth between half floats
	_put("high", high)


## Which way each ramp climbs, one answer for the whole of it: green is 255 where its rungs stand side by side from west to east.
func _ramps(high: Image) -> void:
	var wide := Defs.LAND.x
	var done_ := {}
	for y in Defs.LAND.y:
		for x in wide:
			if _ore[(y * wide + x) * 4 + 3] == 0 or done_.has(Vector2i(x, y)):
				continue
			var all: Array[Vector2i] = [Vector2i(x, y)]
			done_[all[0]] = true
			var i := 0
			var climb := Vector2.ZERO
			while i < all.size():
				var p := all[i]
				i += 1
				for u: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
					var o := p + u
					if o.x < 0 or o.y < 0 or o.x >= wide or o.y >= Defs.LAND.y or _ore[(o.y * wide + o.x) * 4 + 3] == 0:
						continue
					climb += Vector2(u.abs()) * absf(high.get_pixelv(o).r - high.get_pixelv(p).r)
					if not done_.has(o):
						done_[o] = true
						all.append(o)
			if climb.x > climb.y:
				for p in all:
					_ore[(p.y * wide + p.x) * 4 + 1] = 255


## Cells of the same ore that touch are one field. The map puts one picture on each.
func _find_fields() -> void:
	var wide := Defs.LAND.x
	var many := wide * Defs.LAND.y
	var left := PackedByteArray()
	left.resize(many)
	for i in many:
		left[i] = _ore[i * 4]
	for i in many:
		var g := left[i]
		if g == 0:
			continue
		var todo := PackedInt32Array([i])
		left[i] = 0
		var sum := Vector2.ZERO
		var n := 0
		while not todo.is_empty():
			var j := todo[todo.size() - 1]
			todo.remove_at(todo.size() - 1)
			var x := j % wide
			sum += Vector2(x + 0.5, j / wide + 0.5)
			n += 1
			for o: int in [j - 1 if x > 0 else j, j + 1 if x < wide - 1 else j, j - wide if j >= wide else j, j + wide if j + wide < many else j]:
				if left[o] == g:
					left[o] = 0
					todo.append(o)
		fields.append([sum / n, Defs.DEPOSITS[g - 1], n])


## Whose each plot is, whether you have seen it, and whether its region is closed.
func _plots(ui: UiRoot) -> void:
	var seen := ui.facts.seen_plots()
	var key := hash([seen, ui.state["claims"], ui.cid, ui.state["companies"].size()])
	if key == _plots_key:
		return
	_plots_key = key
	var b := PackedByteArray()
	b.resize(Defs.CLAIMS.x * Defs.CLAIMS.y * 4)
	for i in Defs.CLAIMS.x * Defs.CLAIMS.y:
		b[i * 4 + 1] = 255 if seen.is_empty() or seen[i] != 0 else 0
		b[i * 4 + 3] = 255
	for r: Dictionary in ui.facts.regions():
		if not r["open"]:
			var q: Rect2i = r["rect"]
			for y in range(q.position.y, q.end.y):
				for x in range(q.position.x, q.end.x):
					b[(y * Defs.CLAIMS.x + x) * 4 + 2] = 255
	for c: String in ui.state["claims"]:
		var p := c.split(",")
		var i := (int(p[1]) * Defs.CLAIMS.x + int(p[0])) * 4
		var who := int(ui.state["claims"][c])
		if who != 0 and ui.state["companies"].has(who):
			b[i] = int(ui.state["companies"][who].get("color", 0)) % Defs.COLORS.size() + 1
		if who == ui.cid:
			b[i + 1] = 255
	var im := Image.create_from_data(Defs.CLAIMS.x, Defs.CLAIMS.y, false, Image.FORMAT_RGBA8, b)
	_put("plots", im)
	_put("fog", im)
