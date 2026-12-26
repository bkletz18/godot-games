class_name Art
extends RefCounted
## Every picture in the game by name. Real art in res://assets/art/<name>.png wins; anything missing is drawn here in code.
## Real art can be any pixel size: assets/art/sizes.json gives the height in metres of its whole canvas, feet on the bottom edge.
## The stand-ins are scaled by the metres in BUILD_SIZE and HEIGHT.

const DIR := "res://assets/art/"
## Buildings are scaled by WIDTH in metres (their cells times 2 m); height follows from the picture. Listed as width, usual height.
const BUILD_SIZE := {
	"hq": Vector2(6.0, 8.0), "farm": Vector2(4.0, 4.2), "field": Vector2(4.0, 2.6), "claim": Vector2(4.0, 2.0), "drill": Vector2(4.0, 6.0), "generator": Vector2(4.0, 3.8), "kitchen": Vector2(4.0, 4.0),
	"refinery": Vector2(6.0, 5.6), "factory": Vector2(6.0, 6.0), "tower": Vector2(2.0, 4.6), "barracks": Vector2(4.0, 3.0), "warehouse": Vector2(4.0, 3.2),
	"fence": Vector2(1.1, 2.0), "armory": Vector2(4.0, 4.4), "shield": Vector2(4.0, 5.2), "reactor": Vector2(6.0, 7.0), "exchange": Vector2(6.0, 9.5),
	"camp": Vector2(4.0, 3.6), "mortar": Vector2(4.0, 3.0), "warp_pad": Vector2(4.0, 2.6)}
## Everything else is scaled by HEIGHT in metres.
const HEIGHT := {
	"ceo": 1.9, "foe_crawler": 1.15, "foe_spitter": 2.1, "foe_brute": 3.1, "foe_guard": 1.95, "foe_warden": 6.5, "foe_bulwark": 3.0, "foe_stalker": 1.9, "foe_needler": 2.4, "foe_foreman": 6.8, "grave": 0.9, "nest": 3.6, "nest_dead": 1.9, "cache": 1.25, "cache_open": 1.25,
	"deposit": 1.5, "crop_wheat": 1.3, "crop_tomato": 1.3, "crop_emberroot": 1.2, "tree_0": 4.6, "tree_1": 3.8, "tree_2": 5.4,
	"rock_0": 0.9, "rock_1": 1.3, "rock_2": 1.8, "portal": 8.0,
	"foe_repo": 4.7, "foe_board": 7.4, "foe_thug": 1.9, "foe_enforcer": 2.5, "truck_side": 2.3, "truck_front": 2.4, "truck_back": 2.4, "rift_rock_0": 4.0, "rift_rock_1": 4.0, "rift_rock_2": 3.6, "rift_stone_0": 1.7, "rift_stone_1": 3.4, "rift_stone_2": 2.1, "rift_crystal": 2.6,
	"lair_stone_0": 6.8, "lair_stone_1": 5.6, "lair_stone_2": 2.3, "anchor": 3.3, "anchor_1": 3.3, "anchor_2": 3.3, "anchor_dead": 1.25,
	"gate_door": 4.6, "gate_home": 5.0, "gate_deeper": 5.0, "chest_0": 1.35, "chest_1": 1.35, "vehicle_tractor": 1.9, "vehicle_combine": 2.5, "vehicle_drone": 1.2}
## A copy of assets/art/sizes.json (height in metres of the whole canvas), in case an exported game leaves the json out.
const SIZES := {
	"build_armory": 4.6, "build_barracks": 4.2, "build_drill": 6.4, "build_exchange": 10.5, "build_factory": 6.6, "build_farm": 5.2, "build_fence": 3.0, "build_generator": 4.6,
	"build_hq": 7.6, "build_kitchen": 5.6, "build_reactor": 8.2, "build_refinery": 7.0, "build_shield": 4.6, "build_tower": 5.6, "build_warehouse": 4.4, "ceo": 2.237,
	"crate": 1.3, "crop_emberroot_0": 0.6, "crop_emberroot_1": 1.0, "crop_emberroot_2": 1.45, "crop_tomato_0": 0.7, "crop_tomato_1": 1.1, "crop_tomato_2": 1.4, "crop_wheat_0": 0.7,
	"crop_wheat_1": 1.0, "crop_wheat_2": 1.35, "deposit_coal": 1.5, "deposit_crystal": 2.4, "deposit_iron_ore": 1.6, "deposit_oil": 1.5, "foe_brute": 3.605, "foe_bulwark": 2.751,
	"foe_crawler": 1.377, "foe_foreman": 8.104, "foe_guard": 2.257, "foe_needler": 2.887, "foe_spitter": 2.363, "foe_stalker": 2.133, "foe_warden": 7.314, "grave": 0.9,
	"portal": 8.5, "rock_0": 1.7, "rock_1": 3.6, "rock_2": 2.2, "tractor": 2.6, "tree_0": 4.6, "tree_1": 5.0, "tree_2": 1.7}
## Part of the full height a pose fills when it is cropped tight.
const POSE_H := {"idle": 1.0, "walk": 1.0, "windup": 1.08, "strike": 0.95, "stagger": 0.85, "swing": 0.98, "heavy": 1.08, "guard": 0.96, "roll": 0.6, "down": 0.32}
const CROP_STAGE := [0.35, 0.7, 1.0]
const GROUND_TILE := 8.0              # metres one copy of ground_rock or ground_soil covers

const INK := Color("07090f")
const STEEL := Color("2b3446")
const STEEL_D := Color("171d2a")
const STEEL_L := Color("5a6b88")
const TEAL := Color("2ff3d6")
const VIOLET := Color("b264ff")
const COLD := Color("cfe6ff")
const HOT := Color("ff8a2b")
const RED := Color("ff3448")
const AMBER := Color("ffc24a")

static var _tex: Dictionary = {}
static var _info: Dictionary = {}
static var _real: Dictionary = {}
static var _sizes: Dictionary = {}


## 6.2: a spell without a picture of its own shows the nearest older one, turned to the colour of its class
const SPELL_LIKE := {"injunction": ["ward", 0.10], "blades": ["spikes", 0.10], "verdict": ["lance", 0.10], "coins": ["bolt", 0.13], "smoke": ["void", 0.13], "bull": ["ward", 0.13], "crash": ["meteor", 0.13],
	"mines": ["spikes", 0.04], "shock": ["blink", 0.04], "coil": ["chain", 0.20], "barrier": ["ward", 0.20], "transfuse": ["heal", 0.98], "quarantine": ["void", 0.38], "orb": ["frost", 0.60], "blizzard": ["meteor", 0.56]}


static func _spell_like(k: String) -> Image:
	var like: Array = SPELL_LIKE.get(k, [])
	if like.is_empty() or not ResourceLoader.exists(DIR + "spell_%s.png" % like[0]):
		return _spell(k)
	var img := (load(DIR + "spell_%s.png" % like[0]) as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	if img.get_width() > 128:
		img.resize(128, 128, Image.INTERPOLATE_LANCZOS)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.0:
				img.set_pixel(x, y, Color.from_hsv(like[1], clampf(c.s, 0.0, 0.85), c.v, c.a))
	return img


static func tex(id: String) -> Texture2D:
	if _tex.has(id):
		return _tex[id]
	var img: Image = null
	if ResourceLoader.exists(DIR + id + ".png"):
		var t: Texture2D = load(DIR + id + ".png")
		img = t.get_image() if t else null
	_real[id] = img != null
	if img == null:
		img = _draw(id)
	elif img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	_info[id] = _measure(img)
	img.generate_mipmaps()
	_tex[id] = ImageTexture.create_from_image(img)
	return _tex[id]


static func is_real(id: String) -> bool:
	tex(id)
	return _real[id]


## Height in metres of the whole canvas of a real picture
static func metres(id: String) -> float:
	if _sizes.is_empty():
		_sizes = SIZES.duplicate()
		if ResourceLoader.exists(DIR + "sizes.json"):
			var j: JSON = load(DIR + "sizes.json")
			if j and j.data is Dictionary:
				_sizes.merge(j.data, true)
	var short := id.get_slice("_", 0) if id.begins_with("ceo_") else "_".join(id.split("_").slice(0, 2))
	var spare: float = (BUILD_SIZE[id.substr(6)] as Vector2).y if id.begins_with("build_") and BUILD_SIZE.has(id.substr(6)) else float(HEIGHT.get(short, HEIGHT.get(id, 1.0)))
	return _sizes.get(id, _sizes.get(short, spare))


static func _measure(img: Image) -> Rect2i:
	var r := img.get_used_rect()
	return r if r.size.x > 0 else Rect2i(Vector2i.ZERO, img.get_size())


## How to stand a picture in the world: {"tex", "w", "h" of the whole picture in metres, "drop" empty metres under its feet, "top" metres to its highest solid pixel}
static func info(id: String) -> Dictionary:
	var key := "i:" + id
	if _info.has(key):
		return _info[key]
	var t := tex(id)
	var used: Rect2i = _info[id]
	var size := t.get_size()
	if _real[id]:
		var m := metres(id)
		var wide: float = m * size.x / size.y
		if id.begins_with("build_"):      # never let a building spill far over its neighbours
			m *= minf(1.0, (BUILD_SIZE.get(id.substr(6), Vector2(4, 4)) as Vector2).x * 1.22 / wide)
		_info[key] = {"tex": t, "w": m * size.x / size.y, "h": m, "drop": 0.0, "top": m * used.size.y / size.y, "real": true}
		return _info[key]
	var per := 1.0                    # metres per pixel
	if id.begins_with("build_"):
		per = (BUILD_SIZE.get(id.substr(6), Vector2(4, 4)) as Vector2).x * 1.04 / used.size.x
	else:
		var base := id
		var pose := ""
		if id.begins_with("ceo_") or id.begins_with("foe_"):
			pose = id.get_slice("_", id.get_slice_count("_") - 1)
			base = "ceo" if id.begins_with("ceo_") else id.trim_suffix("_" + pose)
		elif id.begins_with("deposit_"):
			base = "deposit"
		var h: float = HEIGHT.get(base, 1.0)
		if id.begins_with("crop_"):
			h = HEIGHT.get(id.substr(0, id.length() - 2), 1.2) * CROP_STAGE[clampi(int(id.right(1)), 0, 2)]
		per = h * float(POSE_H.get(pose, 1.0)) / used.size.y
		if pose != "" and pose != "idle":
			var idle := id.trim_suffix(pose) + "idle"
			var it := tex(idle)
			if it.get_size() == size and used.size.y < size.y - 2:
				per = h / float((_info[idle] as Rect2i).size.y)
	var out := {"tex": t, "w": size.x * per, "h": size.y * per, "drop": (size.y - used.end.y) * per, "top": used.size.y * per, "real": _real[id]}
	_info[key] = out
	return out


# ---------------------------------------------------------------- stand-ins

## A tiny drawing board: solid shapes with a lit top left, then one pass adds grain and an ink outline.
class Px:
	var im: Image
	var rng := RandomNumberGenerator.new()

	func _init(w: int, h: int, s: int = 7) -> void:
		im = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
		rng.seed = s

	func r(x: float, y: float, w: float, h: float, c: Color) -> void:
		im.fill_rect(Rect2i(roundi(x), roundi(y), maxi(1, roundi(w)), maxi(1, roundi(h))), c)

	func box(x: float, y: float, w: float, h: float, c: Color) -> void:
		r(x, y, w, h, c)
		r(x + w - maxf(1, w * 0.18), y, maxf(1, w * 0.18), h, c.darkened(0.28))
		r(x, y + h - 2, w, 2, c.darkened(0.45))
		r(x, y, w, 1, c.lightened(0.35))
		r(x, y, 1, h, c.lightened(0.2))

	func cyl(x: float, y: float, w: float, h: float, c: Color) -> void:
		for i in int(w):
			var k := absf((i + 0.5) / w - 0.32)
			r(x + i, y + (1 if i == 0 or i == int(w) - 1 else 0), 1, h, c.lightened(0.38).lerp(c.darkened(0.62), clampf(k * 1.55, 0, 1)))

	func ell(cx: float, cy: float, rx: float, ry: float, c: Color, lit: float = 0.3) -> void:
		for j in range(-int(ry), int(ry) + 1):
			var k := j / maxf(ry, 1)
			var half := rx * sqrt(maxf(0.0, 1.0 - k * k))
			if half < 0.5:
				continue
			var cc := c.lightened(-k * lit) if k < 0 else c.darkened(k * lit * 1.6)
			r(cx - half, cy + j, half * 2, 1, cc)
			r(cx + half * 0.55, cy + j, half * 0.45, 1, cc.darkened(lit * 0.7))

	func seg(a: Vector2, b: Vector2, r0: float, r1: float, c: Color) -> void:
		var n := maxi(1, int(a.distance_to(b) / maxf(1.0, minf(r0, r1) * 0.6)))
		for i in n + 1:
			var k := float(i) / n
			var p := a.lerp(b, k)
			var rad := lerpf(r0, r1, k)
			ell(p.x, p.y, rad, rad, c, 0.22)

	func line(a: Vector2, b: Vector2, w: float, c: Color) -> void:
		var n := maxi(1, int(a.distance_to(b)))
		for i in n + 1:
			var p := a.lerp(b, float(i) / n)
			r(p.x - w * 0.5, p.y - w * 0.5, w, w, c)

	func poly(pts: Array, c: Color) -> void:
		var lo := 1e9
		var hi := -1e9
		for p: Vector2 in pts:
			lo = minf(lo, p.y)
			hi = maxf(hi, p.y)
		for y in range(int(lo), int(hi) + 1):
			var xs: Array[float] = []
			for i in pts.size():
				var a: Vector2 = pts[i]
				var b: Vector2 = pts[(i + 1) % pts.size()]
				if (a.y <= y + 0.5) != (b.y <= y + 0.5):
					xs.append(a.x + (y + 0.5 - a.y) / (b.y - a.y) * (b.x - a.x))
			xs.sort()
			for i in range(0, xs.size() - 1, 2):
				r(xs[i], y, maxf(1, xs[i + 1] - xs[i]), 1, c)

	func hazard(x: int, y: int, w: int, h: int) -> void:
		for i in w:
			for j in h:
				im.set_pixel(x + i, y + j, Color("e0a52c") if (i + j) % 10 < 5 else Color("12141b"))

	func rivets(x: int, y: int, w: int, step: int, c: Color) -> void:
		for i in range(0, w, step):
			r(x + i, y, 1, 1, c)

	func done(outline: bool = true, grain: float = 0.12) -> Image:
		var w := im.get_width()
		var h := im.get_height()
		var d := im.get_data()
		var o := d.duplicate()
		for y in h:
			for x in w:
				var i := (y * w + x) * 4
				if d[i + 3] > 127:
					var top := maxi(d[i], maxi(d[i + 1], d[i + 2]))
					if top < 205:
						var k := 1.0 + (float((x * 374761 + y * 668265 + x * y * 31) % 97) / 97.0 - 0.5) * grain * 2.0
						o[i] = clampi(int(d[i] * k), 0, 255)
						o[i + 1] = clampi(int(d[i + 1] * k), 0, 255)
						o[i + 2] = clampi(int(d[i + 2] * k), 0, 255)
				elif outline and ((x > 0 and d[i - 1] > 127) or (x < w - 1 and d[i + 7] > 127) or (y > 0 and d[i - w * 4 + 3] > 127) or (y < h - 1 and d[i + w * 4 + 3] > 127)):
					o[i] = 7
					o[i + 1] = 9
					o[i + 2] = 15
					o[i + 3] = 255
		return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, o)


static func _draw(id: String) -> Image:
	var parts := id.split("_")
	match parts[0]:
		"build": return _build(id.substr(6))
		"ceo": return _ceo(int(parts[1]), parts[2] == "back", parts[3])
		"foe": return _foe(parts[1], parts[2])
		"held": return _held(id.substr(5))
		"grave": return _grave()
		"skill": return _skill(id.substr(6))
		"deposit": return _deposit(id.substr(8))
		"crop": return _crop(parts[1], int(parts[2]))
		"icon": return _icon(id.substr(5))
		"spell": return _spell_like(id.substr(6))
		"gear": return _gear(id.substr(5))
		"ground": return _ground(parts[1] == "soil")
		"tree": return _tree(int(parts[1]))
		"rock": return _rock(int(parts[1]))
		"vehicle": return _vehicle(parts[1])
		"tractor":
			var t := _vehicle("tractor")
			t.flip_x()                      # the real one faces left
			return t
		"portal": return _portal()
		"truck": return _truck(parts[1])
		"rift": return _rift(id.substr(5))
		"gate": return _img("portal")
		"chest": return _chest(parts[1] == "1")
		"nest": return _nest(parts.size() == 1)
		"cache": return _cache(parts.size() > 1)
		"trait": return _trait(id.substr(6))
		"face": return _face(id.substr(5))
		"title": return _title()
		"lair": return _lair_stone(int(parts[2]))
		"anchor": return _anchor(parts.size() == 1 or parts[1] != "dead", int(parts[1]) if parts.size() > 1 and parts[1] != "dead" else 0)
	var p := Px.new(32, 32)
	p.box(4, 4, 24, 24, VIOLET)
	return p.done()


static func _windows(p: Px, x: int, y: int, cols: int, rows: int, w: int, h: int, gx: int, gy: int, c: Color, lit: float = 0.6) -> void:
	for i in cols:
		for j in rows:
			var on := p.rng.randf() < lit
			p.r(x + i * (w + gx), y + j * (h + gy), w, h, c if on else Color("0c1220"))
			if on:
				p.r(x + i * (w + gx), y + j * (h + gy) + h - 1, w, 1, c.darkened(0.35))


## A slab seen from above and in front: lighter roof, dark ribbed wall.
static func _hall(p: Px, x: int, base: int, w: int, wall: int, roof: int, c: Color) -> void:
	p.box(x, base - wall, w, wall, c)
	for i in range(6, w - 4, 8):
		p.r(x + i, base - wall + 3, 1, wall - 6, c.darkened(0.35))
		p.r(x + i + 1, base - wall + 3, 1, wall - 6, c.lightened(0.08))
	p.r(x, base - wall - roof, w, roof, c.lightened(0.16))
	p.r(x, base - wall - roof, w, 2, c.lightened(0.45))
	p.r(x, base - wall - 2, w, 2, c.darkened(0.55))
	for i in range(14, w - 6, 18):
		p.r(x + i, base - wall - roof + 2, 1, roof - 4, c.darkened(0.12))


static func _build(k: String) -> Image:
	match k:
		"hq":
			var p := Px.new(172, 232, 3)
			_hall(p, 4, 230, 164, 40, 22, Color("1b2232"))
			p.box(38, 34, 96, 170, Color("141a29"))
			p.r(38, 24, 96, 12, Color("33405a"))
			p.poly([Vector2(108, 24), Vector2(134, 36), Vector2(134, 204), Vector2(108, 204)], Color("0d121e"))
			_windows(p, 44, 44, 7, 16, 6, 6, 3, 4, COLD, 0.55)
			_windows(p, 112, 48, 2, 15, 6, 6, 4, 4, Color("7db4ff"), 0.4)
			p.box(56, 10, 60, 18, Color("222c40"))
			p.r(56, 16, 60, 4, TEAL)
			p.line(Vector2(86, 0), Vector2(86, 12), 2, STEEL_L)
			p.r(84, 0, 4, 4, RED)
			p.box(66, 196, 40, 34, Color("0b0f19"))
			p.r(70, 202, 32, 28, Color("9fd8ff"))
			p.r(85, 202, 2, 28, Color("0b0f19"))
			p.r(62, 192, 48, 5, TEAL)
			for x in [10, 146]:
				p.cyl(x, 168, 16, 60, Color("263149"))
				p.r(x + 4, 176, 8, 3, VIOLET)
				p.r(x + 4, 184, 8, 3, VIOLET)
			return p.done()
		"farm":
			var p := Px.new(116, 124, 5)
			_hall(p, 34, 122, 78, 44, 22, Color("232b35"))
			for x in [4, 26]:
				p.cyl(x, 30, 24, 92, Color("46566a"))
				p.ell(x + 12, 30, 12, 7, Color("6c8096"))
				for y in range(46, 118, 14):
					p.r(x, y, 24, 1, Color("1b2430"))
			p.r(56, 62, 50, 9, Color("d05cff"))
			for i in range(56, 106, 7):
				p.r(i, 61, 1, 11, Color("1a1322"))
			p.box(62, 88, 40, 34, Color("10151f"))
			p.hazard(62, 84, 40, 4)
			for y in range(94, 120, 6):
				p.r(64, y, 36, 1, Color("2d384c"))
			p.r(12, 52, 8, 4, TEAL)
			p.r(34, 60, 8, 4, TEAL)
			p.line(Vector2(38, 26), Vector2(70, 54), 5, Color("38465c"))
			return p.done()
		"field":
			var p := Px.new(112, 64, 6)
			p.r(2, 10, 108, 52, Color("1d1620"))
			for y in range(14, 60, 9):
				p.r(4, y, 104, 4, Color("33242f"))
				for x in range(8, 106, 9):
					p.r(x, y - 5, 3, 6, Color("4fd38a") if (x + y) % 2 else Color("2f9f70"))
			for x in [2, 106]:
				p.cyl(x, 0, 4, 62, STEEL_L)
				p.r(x, 2, 4, 3, VIOLET)
			return p.done()
		"drill":
			var p := Px.new(116, 172, 8)
			p.ell(58, 156, 54, 13, Color("1a2130"))
			p.ell(58, 152, 30, 8, Color("0fe3c8"), 0.1)
			p.ell(58, 154, 24, 6, Color("093a3c"), 0.1)
			p.cyl(51, 40, 14, 98, Color("8395b0"))
			for y in range(46, 136, 9):
				p.line(Vector2(51, y + 5), Vector2(64, y), 2, Color("2c374c"))
			p.poly([Vector2(47, 136), Vector2(69, 136), Vector2(58, 156)], Color("a9bfdd"))
			for s: int in [-1, 1]:
				p.line(Vector2(58 + s * 9, 14), Vector2(58 + s * 46, 158), 6, Color("39465f"))
				p.line(Vector2(58 + s * 8, 14), Vector2(58 + s * 45, 156), 2, Color("6d80a2"))
			for j in 4:
				var y := 44 + j * 28
				var half := 9 + (y - 14) * 0.257
				p.line(Vector2(58 - half, y), Vector2(58 + half, y), 3, Color("2a3448"))
			p.box(38, 4, 40, 22, Color("2f3b52"))
			p.r(43, 10, 30, 5, AMBER)
			p.hazard(38, 26, 40, 5)
			p.box(4, 128, 26, 32, Color("212a3b"))
			p.r(9, 134, 14, 7, TEAL)
			return p.done()
		"generator":
			var p := Px.new(116, 112, 9)
			_hall(p, 4, 110, 108, 34, 18, Color("1c2433"))
			p.cyl(80, 4, 20, 60, Color("3a4760"))
			p.r(80, 14, 20, 4, RED)
			p.ell(90, 5, 10, 4, Color("0a0d14"))
			for x in [10, 42]:
				p.cyl(x, 30, 28, 62, Color("44546f"))
				p.ell(x + 14, 30, 14, 7, Color("6d82a3"))
				for y in [44, 54, 64, 74]:
					p.r(x - 1, y, 30, 5, TEAL)
					p.r(x - 1, y + 5, 30, 1, Color("0b5a57"))
			p.line(Vector2(38, 38), Vector2(42, 38), 4, COLD)
			p.box(78, 82, 26, 28, Color("0f1521"))
			p.r(82, 88, 8, 5, AMBER)
			p.r(92, 88, 8, 5, TEAL)
			p.hazard(4, 106, 70, 4)
			return p.done()
		"kitchen":
			var p := Px.new(116, 118, 10)
			_hall(p, 4, 116, 108, 48, 24, Color("2a2f3d"))
			for x in [12, 34, 56]:
				p.cyl(x, 22, 19, 36, Color("8fa3bd"))
				p.ell(x + 9.5, 22, 9.5, 5, Color("c1d2e6"))
				p.r(x + 2, 40, 15, 2, Color("33415a"))
			p.cyl(88, 6, 14, 52, Color("3b465c"))
			p.r(88, 12, 14, 3, HOT)
			_windows(p, 12, 76, 5, 1, 9, 12, 4, 0, AMBER, 1.0)
			p.box(80, 82, 24, 34, Color("10141d"))
			p.r(84, 86, 16, 30, Color("ffb765"))
			p.r(12, 98, 60, 3, STEEL_L)
			return p.done()
		"refinery":
			var p := Px.new(172, 156, 11)
			_hall(p, 4, 154, 164, 26, 16, Color("1a2130"))
			for x in [12, 52]:
				p.cyl(x, 54, 36, 86, Color("3d4c66"))
				p.ell(x + 18, 54, 18, 9, Color("5f7598"))
				p.r(x, 74, 36, 3, Color("18202e"))
				p.r(x, 100, 36, 3, Color("18202e"))
				p.r(x + 6, 82, 5, 12, HOT)
			p.cyl(100, 22, 14, 120, Color("51627f"))
			p.cyl(118, 38, 12, 104, Color("43536e"))
			for y in range(34, 140, 14):
				p.r(97, y, 36, 2, Color("222c3e"))
			p.cyl(146, 24, 8, 118, Color("333f55"))
			p.poly([Vector2(143, 24), Vector2(157, 24), Vector2(153, 10), Vector2(150, 0), Vector2(146, 12)], HOT)
			p.poly([Vector2(147, 24), Vector2(154, 24), Vector2(150, 10)], Color("ffe08a"))
			for y in [118, 126]:
				p.line(Vector2(30, y), Vector2(150, y), 4, Color("6f84a6"))
			p.hazard(4, 149, 164, 4)
			p.r(104, 60, 6, 4, TEAL)
			p.r(104, 90, 6, 4, TEAL)
			return p.done()
		"factory":
			var p := Px.new(172, 168, 12)
			for x in [18, 42]:
				p.cyl(x, 4, 16, 90, Color("39445a"))
				p.r(x, 14, 16, 4, RED)
				p.ell(x + 8, 5, 8, 3, Color("090b11"))
			_hall(p, 4, 166, 164, 62, 20, Color("20283a"))
			for i in 4:
				var x := 6 + i * 40
				p.poly([Vector2(x, 88), Vector2(x, 62), Vector2(x + 38, 84), Vector2(x + 38, 88)], Color("2e3a52"))
				p.poly([Vector2(x + 2, 84), Vector2(x + 2, 67), Vector2(x + 12, 73), Vector2(x + 12, 84)], Color("ffa24a"))
			p.box(56, 118, 60, 48, Color("0d111a"))
			p.r(61, 124, 50, 42, Color("ff7a24"))
			p.r(61, 124, 50, 10, Color("ffc36b"))
			p.poly([Vector2(70, 166), Vector2(76, 142), Vector2(96, 142), Vector2(102, 166)], Color("2a1a18"))
			p.hazard(52, 112, 68, 6)
			_windows(p, 12, 116, 4, 2, 7, 9, 3, 6, AMBER, 0.7)
			_windows(p, 126, 116, 4, 2, 7, 9, 3, 6, AMBER, 0.7)
			return p.done()
		"tower":
			var p := Px.new(60, 134, 13)
			p.box(6, 104, 48, 28, Color("20293b"))
			p.hazard(6, 126, 48, 4)
			p.poly([Vector2(16, 106), Vector2(22, 42), Vector2(38, 42), Vector2(44, 106)], Color("333f56"))
			p.poly([Vector2(32, 42), Vector2(38, 42), Vector2(44, 106), Vector2(34, 106)], Color("1c2432"))
			for y in [56, 72, 88]:
				p.r(20, y, 20, 3, TEAL)
			p.box(10, 18, 40, 26, Color("3b4a66"))
			p.r(20, 25, 20, 10, RED)
			p.r(25, 27, 10, 6, Color("ffd2c4"))
			p.cyl(4, 22, 8, 16, STEEL_L)
			p.cyl(48, 22, 8, 16, STEEL_L)
			p.line(Vector2(30, 2), Vector2(30, 18), 3, STEEL_L)
			p.r(28, 0, 5, 4, RED)
			return p.done()
		"barracks":
			var p := Px.new(116, 88, 14)
			_hall(p, 4, 86, 108, 36, 26, Color("28303d"))
			p.r(12, 56, 34, 5, RED)
			p.r(70, 56, 34, 5, RED)
			p.box(46, 48, 24, 38, Color("0c1018"))
			p.r(50, 54, 16, 32, Color("dff0ff"))
			for x in [6, 74]:
				p.box(x, 70, 36, 16, Color("515c6e"))
				p.hazard(x, 70, 36, 4)
			p.cyl(94, 2, 5, 40, STEEL_L)
			p.box(86, 0, 22, 10, Color("39465c"))
			p.r(88, 3, 12, 5, COLD)
			p.r(16, 30, 30, 8, Color("151b27"))
			return p.done()
		"warehouse":
			var p := Px.new(116, 94, 15)
			_hall(p, 4, 92, 108, 46, 26, Color("252d3c"))
			p.box(16, 56, 54, 36, Color("3a465c"))
			for y in range(60, 92, 5):
				p.r(18, y, 50, 1, Color("1a2230"))
			p.hazard(16, 51, 54, 5)
			p.box(78, 62, 30, 15, Color("6d3b2c"))
			p.box(78, 77, 30, 15, Color("245c63"))
			p.r(28, 32, 60, 3, STEEL_L)
			p.r(78, 52, 26, 4, COLD)
			return p.done()
		"fence":
			var p := Px.new(30, 58, 16)
			p.box(4, 48, 22, 9, Color("39404f"))
			p.cyl(10, 6, 10, 44, Color("56627a"))
			for y in [14, 30]:
				p.box(6, y, 18, 5, Color("d9e4f5"))
			p.r(12, 1, 6, 6, TEAL)
			return p.done()
		"armory":
			var p := Px.new(116, 120, 17)
			_hall(p, 4, 118, 108, 56, 26, Color("33303a"))
			p.box(40, 74, 36, 42, Color("120d10"))
			p.r(44, 80, 28, 36, Color("ff7a24"))
			p.line(Vector2(14, 64), Vector2(32, 104), 4, Color("dcebff"))
			p.line(Vector2(32, 64), Vector2(14, 104), 4, Color("dcebff"))
			p.box(82, 70, 24, 30, Color("4a5570"))
			p.cyl(88, 6, 14, 40, Color("3b465c"))
			p.r(88, 10, 14, 3, HOT)
			return p.done()
		"shield":
			var p := Px.new(116, 150, 18)
			_hall(p, 10, 148, 96, 26, 18, Color("222c40"))
			for s: int in [-1, 1]:
				p.line(Vector2(58 + s * 40, 110), Vector2(58 + s * 22, 40), 7, Color("5a6b88"))
			p.ell(58, 46, 26, 26, Color("2f8cff"))
			p.ell(58, 46, 15, 15, Color("d9f0ff"), 0.05)
			return p.done()
		"reactor":
			var p := Px.new(172, 200, 19)
			_hall(p, 4, 198, 164, 40, 24, Color("241f33"))
			for x in [16, 128]:
				p.cyl(x, 60, 28, 110, Color("454062"))
				p.r(x, 80, 28, 5, VIOLET)
				p.r(x, 110, 28, 5, VIOLET)
			p.poly([Vector2(86, 6), Vector2(112, 60), Vector2(102, 136), Vector2(70, 136), Vector2(60, 60)], Color("8d49e8"))
			p.poly([Vector2(86, 20), Vector2(96, 62), Vector2(90, 128), Vector2(80, 128), Vector2(76, 62)], Color("f0d4ff"))
			return p.done()
		"exchange":
			var p := Px.new(172, 270, 20)
			_hall(p, 4, 268, 164, 46, 22, Color("2a2620"))
			p.box(46, 20, 80, 190, Color("1a1c26"))
			_windows(p, 52, 60, 6, 13, 7, 6, 5, 5, AMBER, 0.7)
			p.box(38, 26, 96, 26, Color("0c0f16"))
			p.line(Vector2(44, 46), Vector2(70, 38), 3, Color("4dffa6"))
			p.line(Vector2(70, 38), Vector2(92, 42), 3, RED)
			p.line(Vector2(92, 42), Vector2(128, 30), 3, Color("4dffa6"))
			p.line(Vector2(86, 0), Vector2(86, 20), 3, AMBER)
			return p.done()
		"camp":
			var p := Px.new(120, 104, 31)
			var cloth := Color("4a4a3c")
			p.line(Vector2(16, 6), Vector2(16, 100), 3, STEEL_L)      # the flag
			p.poly([Vector2(18, 6), Vector2(46, 10), Vector2(44, 26), Vector2(18, 24)], TEAL)
			p.poly([Vector2(26, 100), Vector2(58, 44), Vector2(90, 100)], cloth)      # the big tent
			p.poly([Vector2(58, 44), Vector2(90, 100), Vector2(72, 100)], cloth.darkened(0.45))
			p.poly([Vector2(50, 100), Vector2(58, 68), Vector2(66, 100)], Color("ff9a3a"))
			p.line(Vector2(26, 100), Vector2(58, 44), 2, cloth.lightened(0.3))
			p.poly([Vector2(84, 100), Vector2(100, 66), Vector2(116, 100)], cloth.darkened(0.15))      # the small one
			p.poly([Vector2(100, 66), Vector2(116, 100), Vector2(106, 100)], cloth.darkened(0.5))
			p.box(2, 84, 18, 16, Color("6a5236"))                # crates
			p.box(8, 70, 14, 14, Color("5a4630"))
			p.line(Vector2(78, 100), Vector2(78, 58), 2, STEEL_L)      # the lantern
			p.r(74, 54, 9, 9, AMBER)
			return p.done()
		"mortar":
			var p := Px.new(120, 88, 32)
			for i in 6:                               # bags
				p.ell(14 + i * 18, 76 - (5 if i in [0, 5] else 0), 11, 8, Color("5a5646"), 0.4)
			for i in 5:
				p.ell(23 + i * 18, 64, 10, 7, Color("4c483b"), 0.4)
			p.ell(60, 60, 26, 8, Color("2b3446"), 0.2)
			p.seg(Vector2(52, 58), Vector2(78, 14), 8, 8, Color("3b4a66"))      # the barrel
			p.ell(79, 12, 9, 6, Color("0c0f16"), 0.1)
			p.line(Vector2(68, 30), Vector2(88, 60), 3, STEEL_L)
			p.line(Vector2(68, 30), Vector2(40, 60), 3, STEEL_L)
			p.box(96, 70, 18, 14, Color("6a5236"))
			p.r(100, 62, 4, 9, AMBER)
			p.r(106, 62, 4, 9, AMBER)
			return p.done()
		"warp_pad":
			var p := Px.new(120, 78, 32)
			p.ell(60, 58, 50, 17, Color("2b3446"), 0.3)
			p.ell(60, 54, 44, 14, Color("3b4a66"), 0.3)
			p.ell(60, 53, 32, 10, Color("4aa0ff"), 0.2)
			p.ell(60, 53, 25, 7, Color("16264a"), 0.2)
			for x: float in [12.0, 100.0]:
				p.box(x, 22, 8, 36, STEEL)
				p.r(x, 16, 8, 8, Color("8cc8ff"))
			return p.done()
	var q := Px.new(64, 64)
	q.box(2, 2, 60, 60, STEEL)
	return q.done()


## Roots that come out of the ground beside a stone and climb across it. half = half the stone's width at its foot
static func _roots(p: Px, mid: float, base: float, half: float, high: float, sides: Array) -> void:
	var wood := Color("3a2d24")
	for s: float in sides:
		var a := Vector2(mid + s * (half + 17.0), base + 7.0)
		var b := Vector2(mid + s * (half + 3.0), base - 16.0)
		var e := Vector2(mid + s * half * 0.42, base - high * (0.6 + 0.4 * absf(s)))
		var last := a
		for k in range(1, 17):
			var t := k / 16.0
			var q := a.lerp(b, t).lerp(b.lerp(e, t), t) + Vector2(sin(t * 9.0 + s * 4.0) * 2.2, 0)
			p.seg(last, q, lerpf(3.2, 1.0, t), lerpf(3.2, 1.0, t), wood.lightened(0.08).darkened(0.25 * t))
			if k % 5 == 2:                        # a side shoot
				p.line(q, q + Vector2(-s * p.rng.randf_range(5, 9), -p.rng.randf_range(4, 9)), 1, wood.darkened(0.1))
			last = q


## A standing stone of the Warden's lair: 0 whole, 1 its top broken off, 2 a stump. Veins of his light, his roots at the foot
static func _lair_stone(i: int) -> Image:
	var w: int = [96, 100, 108][i]
	var h: int = [292, 242, 104][i]
	var p := Px.new(w, h, 71 + i)
	var c := Color("2b2e3b")
	var mid := w * 0.5
	var base := h - 14.0
	var half: float = [25.0, 27.0, 31.0][i]
	var top: float = [30.0, 34.0, 26.0][i]
	var lean: float = [5.0, -8.0, 2.0][i]
	var left := []
	var right := []
	var n := maxi(2, int((base - top) / 15.0))
	for k in n + 1:
		var t := float(k) / n
		var y := lerpf(base, top, t)
		var wide := half * lerpf(1.0, 0.76, t)
		var cx := mid + lean * t
		left.append(Vector2(cx - wide + p.rng.randf_range(-2.5, 2.0), y))
		right.append(Vector2(cx + wide + p.rng.randf_range(-2.0, 2.5), y))
	var tl: Vector2 = left[n]
	var tr: Vector2 = right[n]
	var crown: Array = [[Vector2(0.3, -24), Vector2(0.72, -13)], [Vector2(0.16, -9), Vector2(0.3, -25), Vector2(0.5, -4), Vector2(0.7, -17), Vector2(0.86, 3)], [Vector2(0.25, -14), Vector2(0.5, 3), Vector2(0.74, -18)]][i]
	var face := left.duplicate()
	for q: Vector2 in crown:
		face.append(Vector2(lerpf(tl.x, tr.x, q.x), top + q.y))
	var back := right.duplicate()
	back.reverse()
	face.append_array(back)
	p.poly(face, c)
	var dark := right.duplicate()               # its side away from the moon
	dark.append(Vector2(lerpf(tl.x, tr.x, crown[crown.size() - 1].x), top + crown[crown.size() - 1].y))
	for k in range(n, -1, -1):
		dark.append(Vector2(lerpf(left[k].x, right[k].x, 0.66) + (3.0 if k % 2 else -2.0), left[k].y))
	p.poly(dark, c.darkened(0.48))
	var lit := left.duplicate()                 # and the edge towards it
	for k in range(n, -1, -1):
		lit.append(Vector2(lerpf(left[k].x, right[k].x, 0.2) + (2.0 if k % 2 else -2.0), left[k].y - 3.0))
	p.poly(lit, c.lightened(0.13))
	for k in 10 + 5 * (2 - i):                  # weathered planes, chips and seams
		var t := p.rng.randf_range(0.06, 0.9)
		var y := lerpf(base, top, t)
		var x := lerpf(left[0].x, right[0].x, p.rng.randf_range(0.24, 0.6)) + lean * t
		var sx := p.rng.randf_range(4, 9)
		var sy := p.rng.randf_range(5, 12)
		p.poly([Vector2(x - sx, y), Vector2(x - sx * 0.3, y - sy), Vector2(x + sx, y - sy * 0.6), Vector2(x + sx * 0.5, y + sy * 0.5)], c.lightened(p.rng.randf_range(-0.16, 0.12)))
		p.line(Vector2(x - sx * 0.3, y - sy), Vector2(x + sx, y - sy * 0.6), 1, c.lightened(0.24))
		if k % 3 == 0:
			p.line(Vector2(x - sx, y + 2), Vector2(x + sx * 1.6, y + p.rng.randf_range(-4, 6)), 1, c.darkened(0.6))
	var at := Vector2(mid - half * 0.2, base - 8.0)           # a vein of his light climbing it
	var vein := Color("8a3cf0")
	for k in int((base - top) / 20.0):
		var to := at + Vector2(p.rng.randf_range(-8, 8), -p.rng.randf_range(14, 22))
		var t := 1.0 - (to.y - top) / (base - top)
		to.x = clampf(to.x, mid + lean * t - half * 0.5, mid + lean * t + half * 0.1)
		if to.y < top + 30.0:
			break
		p.line(at, to, 2, vein)
		p.line(at, to, 1, Color("d7a8ff"))
		if k % 2 == 1:
			p.line(to, to + Vector2(p.rng.randf_range(5, 10) * (1.0 if k % 4 == 1 else -1.0), -5), 1, vein)
		at = to
	if i < 2:                                   # his sign, cut into the face
		var g := Vector2(mid - half * 0.12 + lean * 0.8, top + 46.0)
		for q: Array in [[Vector2(-7, 0), Vector2(0, -11)], [Vector2(0, -11), Vector2(7, 0)], [Vector2(7, 0), Vector2(0, 11)], [Vector2(0, 11), Vector2(-7, 0)], [Vector2(0, -4), Vector2(0, 4)]]:
			p.line(g + q[0], g + q[1], 2, vein)
			p.line(g + q[0], g + q[1], 1, Color("c79aff"))
	for k in 9:                                 # rubble at the foot
		var x := mid + p.rng.randf_range(-half - 12.0, half + 12.0)
		var r := p.rng.randf_range(4, 9)
		p.poly([Vector2(x - r, base + 6), Vector2(x - r * 0.5, base + 5 - r), Vector2(x + r * 0.6, base + 6 - r * 0.8), Vector2(x + r, base + 6)], c.darkened(p.rng.randf_range(0.0, 0.3)))
		p.line(Vector2(x - r * 0.5, base + 5 - r), Vector2(x + r * 0.6, base + 6 - r * 0.8), 1, c.lightened(0.2))
	_roots(p, mid, base, half, 80.0 if i < 2 else 44.0, [-1.0, 1.0, -0.55, 0.7])
	return p.done()


## What holds the Warden to the land in his last stage: a split stone with his light in it, rooted deep. Broken: what is left of it
## worn: 0 whole, 1 cracked, 2 about to go
static func _anchor(alive: bool, worn := 0) -> Image:
	var p := Px.new(132, 150 if alive else 86, 74)
	var c := Color("2b2836")
	var base := (150.0 if alive else 86.0) - 14.0
	if not alive:
		p.poly([Vector2(34, base), Vector2(38, base - 34), Vector2(47, base - 44), Vector2(55, base - 22), Vector2(62, base)], c.darkened(0.15))
		p.poly([Vector2(38, base - 34), Vector2(47, base - 44), Vector2(50, base - 30), Vector2(44, base)], c.lightened(0.06))
		p.poly([Vector2(72, base), Vector2(76, base - 20), Vector2(86, base - 36), Vector2(96, base - 12), Vector2(100, base)], c.darkened(0.35))
		for k in 11:
			var x := p.rng.randf_range(20, 112)
			var s := p.rng.randf_range(5, 12)
			p.poly([Vector2(x - s, base + 5), Vector2(x - s * 0.5, base + 4 - s), Vector2(x + s * 0.6, base + 5 - s * 0.8), Vector2(x + s, base + 5)], c.darkened(p.rng.randf_range(0.0, 0.35)))
			p.line(Vector2(x - s * 0.5, base + 4 - s), Vector2(x + s * 0.6, base + 5 - s * 0.8), 1, c.lightened(0.2))
		_roots(p, 66.0, base, 30.0, 22.0, [-1.0, 1.0])
		return p.done()
	# two halves of a stone, leaning apart, and what burns between them
	p.poly([Vector2(28, base), Vector2(31, 66), Vector2(38, 40), Vector2(47, 16), Vector2(60, 36), Vector2(62, base)], c)
	p.poly([Vector2(31, 66), Vector2(38, 40), Vector2(47, 16), Vector2(52, 44), Vector2(42, base), Vector2(28, base)], c.lightened(0.13))
	p.poly([Vector2(70, base), Vector2(72, 32), Vector2(88, 6), Vector2(98, 30), Vector2(103, 60), Vector2(106, base)], c)
	p.poly([Vector2(88, 6), Vector2(98, 30), Vector2(103, 60), Vector2(106, base), Vector2(91, base), Vector2(89, 50)], c.darkened(0.5))
	for k in 12:
		var left := k % 2 == 0
		var x := p.rng.randf_range(34, 50) if left else p.rng.randf_range(74, 88)
		var y := p.rng.randf_range(50, base - 12)
		var sx := p.rng.randf_range(3, 7)
		var sy := p.rng.randf_range(5, 10)
		p.poly([Vector2(x - sx, y), Vector2(x - sx * 0.3, y - sy), Vector2(x + sx, y - sy * 0.6), Vector2(x + sx * 0.5, y + sy * 0.5)], c.lightened(p.rng.randf_range(-0.15, 0.1)))
		p.line(Vector2(x - sx * 0.3, y - sy), Vector2(x + sx, y - sy * 0.6), 1, c.lightened(0.22))
	p.poly([Vector2(57, base), Vector2(60, 34), Vector2(66, 22), Vector2(72, 34), Vector2(75, base)], Color("1a0c2a"))
	p.ell(66, 76, 9, 40, Color("6a1fb8"), 0.15)
	p.ell(66, 76, 6, 32, Color("b45cff"), 0.1)
	p.ell(66, 76, 3, 22, Color("f2d6ff"), 0.0)
	for q: Array in [[Vector2(46, 114), Vector2(38, 88), Vector2(44, 64)], [Vector2(87, 116), Vector2(93, 84), Vector2(85, 54)], [Vector2(50, 62), Vector2(44, 42)], [Vector2(83, 46), Vector2(89, 26)]]:      # veins
		for k in q.size() - 1:
			p.line(q[k], q[k + 1], 2, Color("8a3cf0"))
			p.line(q[k], q[k + 1], 1, Color("d7a8ff"))
	for k in 9:
		var x := p.rng.randf_range(14, 118)
		var r := p.rng.randf_range(4, 9)
		p.poly([Vector2(x - r, base + 6), Vector2(x - r * 0.5, base + 5 - r), Vector2(x + r * 0.6, base + 6 - r * 0.8), Vector2(x + r, base + 6)], c.darkened(p.rng.randf_range(0.0, 0.3)))
	var cracks := [[Vector2(35, 58), Vector2(43, 68), Vector2(38, 79), Vector2(49, 90), Vector2(45, 104)], [Vector2(100, 58), Vector2(91, 70), Vector2(98, 82), Vector2(87, 95)]]
	if worn > 1:
		cracks.append_array([[Vector2(43, 68), Vector2(55, 62)], [Vector2(49, 90), Vector2(58, 98), Vector2(54, 118)], [Vector2(91, 70), Vector2(80, 62)], [Vector2(98, 82), Vector2(103, 98), Vector2(95, 116)], [Vector2(40, 46), Vector2(48, 52), Vector2(44, 60)]])
		p.im.fill_rect(Rect2i(70, 0, 40, 27), Color(0, 0, 0, 0))      # a top has come off
		p.poly([Vector2(72, 34), Vector2(76, 27), Vector2(83, 33), Vector2(89, 26), Vector2(97, 33), Vector2(98, 38), Vector2(72, 38)], c.darkened(0.2))
	if worn > 0:
		for q: Array in cracks:
			for k in q.size() - 1:
				p.line(q[k], q[k + 1], 3, Color("0c0716"))
				p.line(q[k], q[k + 1], 1, Color("f2d6ff"))
	_roots(p, 66.0, base, 38.0, 70.0, [-1.0, 1.0, -0.5, 0.62])
	return p.done()


# ---- people. Canvas 112x100, feet at y 94, facing right.
const CEO_LOOKS := [["e7b48f", "1d2129", "1b2436", "2ff3d6"], ["8d5a3b", "0c0c10", "3a2a20", "ff8a2b"], ["f0cbb2", "d9dde8", "2a1b3d", "b264ff"], ["c98d66", "5d2323", "23262d", "ff3448"]]


static func _person(p: Px, pose: String, back: bool, skin: Color, hair: Color, suit: Color, tie: Color, weapon: String) -> void:
	var c := Vector2(52, 94)
	if pose == "down":
		p.seg(c + Vector2(-26, -5), c + Vector2(4, -6), 5, 7, suit)
		p.seg(c + Vector2(4, -6), c + Vector2(16, -4), 4, 3, suit.darkened(0.3))
		p.ell(c.x + 24, c.y - 6, 6, 6, skin)
		p.ell(c.x + 26, c.y - 8, 6, 4, hair)
		p.line(c + Vector2(-6, -1), c + Vector2(30, -1), 2, STEEL_L)
		return
	if pose == "roll":
		p.ell(c.x, c.y - 15, 17, 15, suit)
		p.ell(c.x + 9, c.y - 20, 7, 7, skin)
		p.ell(c.x + 7, c.y - 23, 7, 5, hair)
		p.seg(c + Vector2(-10, -6), c + Vector2(8, -5), 5, 4, suit.darkened(0.35))
		p.line(c + Vector2(-20, -24), c + Vector2(-4, -30), 2, tie)
		return
	var lean := 0.0
	var step := 4.0
	var crouch := 0.0
	var hand := Vector2(13, -26)
	var tip := Vector2(24, -8)
	var off := Vector2(-11, -26)
	match pose:
		"walk": step = 10.0; lean = 2.0
		"windup": lean = -4.0; step = 9.0; crouch = 3.0; hand = Vector2(-12, -44); tip = Vector2(-30, -62); off = Vector2(12, -34)
		"swing": lean = 7.0; step = 14.0; crouch = 4.0; hand = Vector2(25, -34); tip = Vector2(52, -32); off = Vector2(-13, -30)
		"heavy": lean = -6.0; step = 11.0; crouch = 4.0; hand = Vector2(-4, -62); tip = Vector2(-22, -86); off = Vector2(4, -60)
		"guard": lean = -1.0; step = 8.0; crouch = 3.0; hand = Vector2(17, -28); tip = Vector2(20, -64); off = Vector2(16, -38)
	var hip := c + Vector2(lean * 0.3, -26 + crouch)
	var neck := c + Vector2(lean, -50 + crouch)
	var leg := suit.darkened(0.3)
	p.seg(hip + Vector2(-3, 0), c + Vector2(-step, -3), 5, 4, leg.darkened(0.25))
	p.r(c.x - step - 4, c.y - 4, 9, 4, Color("0c0d12"))
	p.seg(hip + Vector2(3, 0), c + Vector2(step, -3), 5, 4, leg)
	p.r(c.x + step - 3, c.y - 4, 10, 4, Color("14161d"))
	if weapon == "stick" and pose in ["windup", "heavy"]:
		_stick(p, c + hand, c + tip)
	p.seg(neck + Vector2(-7, 4), c + off, 4, 3.4, suit.darkened(0.25))
	p.ell(c.x + off.x, c.y + off.y, 3, 3, skin.darkened(0.15))
	p.poly([neck + Vector2(-11, 0), neck + Vector2(10, 0), hip + Vector2(9, 5), hip + Vector2(-9, 5)], suit)
	p.poly([neck + Vector2(-11, 0), neck + Vector2(-7, 0), hip + Vector2(-5, 5), hip + Vector2(-9, 5)], suit.lightened(0.18))
	p.poly([neck + Vector2(5, 0), neck + Vector2(10, 0), hip + Vector2(9, 5), hip + Vector2(5, 5)], suit.darkened(0.35))
	if back:
		p.r(neck.x - 1, neck.y + 4, 1, 22, suit.darkened(0.45))
		p.r(neck.x - 9, neck.y, 18, 2, suit.lightened(0.3))
	else:
		p.poly([neck + Vector2(-3, 0), neck + Vector2(7, 0), neck + Vector2(3, 14)], Color("e9eef8"))
		p.poly([neck + Vector2(1, 1), neck + Vector2(4, 1), neck + Vector2(4, 15), neck + Vector2(1, 13)], tie)
	var head := neck + Vector2(2 + lean * 0.25, -8)
	p.ell(head.x, head.y, 7, 8, skin)
	if back:
		p.ell(head.x - 0.5, head.y - 1, 8, 8, hair)
	else:
		p.ell(head.x - 1, head.y - 5, 8, 5, hair)
		p.r(head.x - 8, head.y - 5, 4, 8, hair.darkened(0.2))
		p.r(head.x + 2, head.y, 2, 2, INK)
		p.r(head.x + 6, head.y, 1, 2, INK)
	p.seg(neck + Vector2(7, 5), c + hand, 4.4, 3.4, suit.lightened(0.06))
	if weapon == "stick" and not pose in ["windup", "heavy"]:
		_stick(p, c + hand, c + tip)
	p.ell(c.x + hand.x, c.y + hand.y, 3.4, 3.4, skin)


static func _stick(p: Px, a: Vector2, b: Vector2) -> void:
	var back := a - (b - a).normalized() * 6
	p.line(back, b, 4, Color("6d7f9c"))
	p.line(a.lerp(b, 0.25), b, 2, Color("e8f4ff"))


static func _ceo(i: int, back: bool, pose: String) -> Image:
	var look: Array = CEO_LOOKS[clampi(i, 0, 3)]
	var p := Px.new(112, 100, i)
	_person(p, pose, back, Color(look[0]), Color(look[1]), Color(look[2]).lightened(0.14), Color(look[3]), "stick")
	return p.done(true, 0.06)


static func _tinted(im: Image, c: Color) -> Image:
	var d := im.get_data()
	for i in range(0, d.size(), 4):
		if d[i + 3] > 0:
			d[i] = mini(255, int(d[i] * c.r))
			d[i + 1] = mini(255, int(d[i + 1] * c.g))
			d[i + 2] = mini(255, int(d[i + 2] * c.b))
	return Image.create_from_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8, d)


## Weapons and guns lying flat, handle left, point right. The grip sits at 12% unless held.json says otherwise.
static func _held(k: String) -> Image:
	var p := Px.new(110, 40, 71)
	var grip := Color("2c2230")
	match k:
		"pipe":
			p.line(Vector2(4, 20), Vector2(98, 20), 5, Color("76859f"))
			p.line(Vector2(6, 18), Vector2(96, 18), 1, Color("c4d2ea"))
			p.box(92, 14, 10, 12, Color("8fa1bd"))
		"daggers":
			p.line(Vector2(4, 20), Vector2(26, 20), 6, grip)
			p.poly([Vector2(26, 13), Vector2(70, 17), Vector2(84, 20), Vector2(26, 24)], Color("cfe0f7"))
			p.r(24, 11, 4, 18, AMBER)
		"spear":
			p.line(Vector2(0, 20), Vector2(84, 20), 3, Color("6d5a48"))
			p.poly([Vector2(82, 13), Vector2(108, 20), Vector2(82, 27)], Color("dcebff"))
			p.poly([Vector2(60, 21), Vector2(82, 21), Vector2(78, 34), Vector2(64, 30)], RED)
		"hammer":
			p.line(Vector2(0, 20), Vector2(82, 20), 5, Color("56627a"))
			p.box(76, 4, 26, 32, Color("8496b4"))
			p.r(86, 6, 4, 28, HOT)
		"ripper":
			p.box(4, 12, 30, 17, Color("c2502c"))
			p.box(34, 15, 66, 10, Color("7d8ba5"))
			for i in range(34, 102, 6):
				p.poly([Vector2(i, 15), Vector2(i + 5, 15), Vector2(i + 5, 10)], Color("e8f0ff"))
				p.poly([Vector2(i, 25), Vector2(i + 5, 25), Vector2(i, 30)], Color("e8f0ff"))
		"edge":
			p.line(Vector2(2, 20), Vector2(20, 20), 6, grip)
			p.poly([Vector2(20, 9), Vector2(90, 13), Vector2(108, 20), Vector2(20, 28)], Color("7d3fd0"))
			p.line(Vector2(22, 19), Vector2(104, 19), 3, Color("f3c6ff"))
		"glaive":
			p.line(Vector2(0, 20), Vector2(78, 20), 4, Color("4d566a"))
			p.ell(88, 20, 17, 17, Color("8b98b0"))
			p.ell(88, 20, 6, 6, HOT)
		"pistol":
			p.box(20, 13, 48, 11, Color("6b7a95"))
			p.box(20, 22, 13, 16, grip)
			p.r(60, 15, 8, 4, AMBER)
		"shotgun":
			p.box(2, 17, 28, 12, Color("6b3d2a"))
			p.box(28, 13, 74, 6, Color("d8a93c"))
			p.box(28, 20, 74, 6, Color("a87d24"))
		"rail":
			p.box(2, 16, 34, 13, Color("2f3a50"))
			p.box(34, 11, 72, 4, Color("93a6c6"))
			p.box(34, 22, 72, 4, Color("93a6c6"))
			p.r(36, 17, 66, 3, TEAL)
		"cannon":
			p.box(6, 14, 30, 16, Color("3a3350"))
			p.box(34, 7, 62, 26, Color("56497c"))
			p.ell(98, 20, 6, 13, VIOLET)
		_:
			p.line(Vector2(2, 20), Vector2(20, 20), 5, grip)
			p.r(19, 12, 4, 16, AMBER)
			p.poly([Vector2(22, 15), Vector2(96, 17), Vector2(106, 20), Vector2(22, 25)], Color("bfe9f5"))
	return p.done(true, 0.05)


static func _grave() -> Image:
	var p := Px.new(56, 44, 72)
	p.line(Vector2(20, 12), Vector2(20, 5), 3, Color("c99a4a"))
	p.line(Vector2(20, 5), Vector2(36, 5), 3, Color("c99a4a"))
	p.line(Vector2(36, 5), Vector2(36, 12), 3, Color("c99a4a"))
	p.box(4, 11, 48, 31, Color("6a4326"))
	p.r(4, 24, 48, 3, Color("ffd66b"))
	p.box(24, 21, 8, 9, Color("ffe9a8"))
	return p.done()


static func _skill(k: String) -> Image:
	var p := Px.new(40, 40, hash(k) % 99)
	p.ell(20, 20, 18, 18, Color("1a2236"))
	p.ell(20, 20, 9, 9, [HOT, AMBER, VIOLET, TEAL][absi(hash(k)) % 4])
	return p.done()


static func _foe(kind: String, pose: String) -> Image:
	var lean := {"idle": 0.0, "walk": 2.0, "windup": -9.0, "strike": 13.0, "stagger": -5.0, "hurt": -5.0}.get(pose, 0.0) as float
	var up := {"windup": 5.0, "strike": -3.0, "stagger": -9.0, "walk": 2.0}.get(pose, 0.0) as float
	match kind:
		"thug", "enforcer", "repo", "board": return _suited(kind, pose)
		"crawler":
			var p := Px.new(88, 56, 21)
			var c := Vector2(42 + lean, 32 - up)
			for i in 4:
				var x := -18.0 + i * 11.0
				var f := (3.0 if i % 2 else -3.0) if pose == "walk" else 0.0
				var knee := c + Vector2(x * 1.35, -13 - absf(f))
				p.seg(c + Vector2(x * 0.6, 2), knee, 3, 2.4, Color("2a2340"))
				p.seg(knee, Vector2(42 + x * 1.75 + f + lean * 0.3, 53), 2.4, 1.2, Color("43366a"))
			p.ell(c.x - 7, c.y, 18, 11, Color("2b2145"))
			p.ell(c.x + 13, c.y + 3, 10, 8, Color("3b2d60"))
			for i in 3:
				p.poly([c + Vector2(-20 + i * 9, -8), c + Vector2(-14 + i * 9, -9), c + Vector2(-21 + i * 9, -19)], Color("7f5cc9"))
				p.r(c.x - 17 + i * 8, c.y - 1, 4, 2, VIOLET)
			p.r(c.x + 15, c.y, 3, 3, Color("ff5df0"))
			p.r(c.x + 20, c.y + 1, 2, 3, Color("ff5df0"))
			var jaw := 6.0 if pose in ["windup", "strike"] else 2.0
			p.line(c + Vector2(20, 5), c + Vector2(29, 6 - jaw), 2, Color("d9ccff"))
			p.line(c + Vector2(20, 8), c + Vector2(29, 8 + jaw), 2, Color("d9ccff"))
			return p.done()
		"spitter":
			var p := Px.new(76, 84, 22)
			var c := Vector2(34, 80)
			for s: float in [-1.0, 0.0, 1.0]:
				p.seg(c + Vector2(s * 4, -26), c + Vector2(s * 15 + (4 if pose == "walk" else 0) * s, -1), 4, 2, Color("173a45"))
			p.ell(c.x, c.y - 32, 14, 15, Color("164a52"))
			var bulb := 11.0 if pose == "windup" else 8.0
			p.ell(c.x - 2, c.y - 32, bulb, bulb + 1, Color("38ffd8"), 0.35)
			p.r(c.x - 6, c.y - 38, 3, 3, Color("eafffb"))
			var head := c + Vector2(8 + lean, -60 - up * 0.6)
			p.seg(c + Vector2(4, -42), head, 6, 5, Color("1d5560"))
			p.ell(head.x + 2, head.y - 2, 10, 8, Color("226a72"))
			p.poly([head + Vector2(-6, -6), head + Vector2(0, -8), head + Vector2(-14, -18)], Color("5cc4bd"))
			p.r(head.x + 4, head.y - 4, 4, 3, Color("f4ff7a"))
			if pose in ["windup", "strike"]:
				p.ell(head.x + 13, head.y + 1, 5, 5, Color("7dffe6"), 0.1)
			else:
				p.r(head.x + 9, head.y + 1, 5, 3, Color("0b2228"))
			return p.done()
		"brute":
			var p := Px.new(140, 118, 23)
			var c := Vector2(62 + lean * 0.6, 114)
			var st := 6.0 if pose == "walk" else 0.0
			p.seg(c + Vector2(-13, -34), c + Vector2(-17 - st, -6), 12, 10, Color("20242f"))
			p.seg(c + Vector2(13, -34), c + Vector2(17 + st, -6), 12, 10, Color("2a303e"))
			var fist := {"idle": Vector2(34, -24), "walk": Vector2(36, -28), "windup": Vector2(-14, -102), "strike": Vector2(56, -14), "stagger": Vector2(26, -12)}.get(pose, Vector2(34, -24)) as Vector2
			var arm2 := Vector2(-34, -24) if pose != "windup" else Vector2(16, -104)
			p.seg(c + Vector2(-20, -74), c + arm2, 10, 13, Color("1d212c"))
			p.ell(c.x, c.y - 60 - up * 0.5, 30, 32, Color("303747"))
			p.ell(c.x - 4, c.y - 82 - up * 0.5, 26, 13, Color("4a556b"))
			for l: Array in [[-14, -70, -4, -52], [-4, -52, -12, -38], [8, -76, 14, -58], [14, -58, 6, -44]]:
				p.line(c + Vector2(l[0], l[1] - up * 0.5), c + Vector2(l[2], l[3] - up * 0.5), 3, Color("ff4fd8"))
			var head := c + Vector2(20 + lean * 0.4, -80 - up * 0.5)
			p.ell(head.x, head.y, 11, 10, Color("3a4356"))
			p.r(head.x + 2, head.y - 2, 9, 3, Color("ff5a3a"))
			p.poly([head + Vector2(-4, -7), head + Vector2(3, -9), head + Vector2(4, -22)], Color("8291ac"))
			p.seg(c + Vector2(20, -72), c + fist, 11, 15, Color("39435a"))
			p.line(c + Vector2(22, -66), c + fist, 2, Color("ff4fd8"))
			return p.done()
		"guard":
			var p := Px.new(112, 100, 24)
			_person(p, {"idle": "guard", "walk": "walk", "windup": "windup", "strike": "swing", "stagger": "idle"}.get(pose, "idle"), false, Color("20242c"), Color("39445a"), Color("2b3648"), TEAL, "stick")
			var hx := 54.0 + {"windup": -4.0, "strike": 7.0, "walk": 2.0}.get(pose, -1.0) as float
			p.r(hx, 36, 9, 4, TEAL)
			if pose in ["idle", "walk", "stagger"]:
				p.box(62, 44, 15, 40, Color("46566f"))
				p.r(65, 50, 9, 6, Color("9fe8ff"))
			return p.done()
		"bulwark":
			var im := _tinted(_foe("brute", pose), Color(0.75, 0.95, 1.15))
			var p := Px.new(8, 8)
			p.im = im
			var x := {"windup": 74.0, "strike": 104.0, "stagger": 60.0}.get(pose, 88.0) as float
			var y := 62.0 if pose == "stagger" else 34.0
			p.poly([Vector2(x, y), Vector2(x + 20, y + 5), Vector2(x + 24, y + 40), Vector2(x + 18, y + 72), Vector2(x, y + 76), Vector2(x - 4, y + 38)], Color("56627a"))
			p.poly([Vector2(x, y), Vector2(x + 7, y + 2), Vector2(x + 5, y + 74), Vector2(x, y + 76), Vector2(x - 4, y + 38)], Color("8b9ab6"))
			p.line(Vector2(x + 8, y + 16), Vector2(x + 17, y + 34), 3, Color("4fe0ff"))
			p.line(Vector2(x + 17, y + 34), Vector2(x + 9, y + 56), 3, Color("4fe0ff"))
			return p.done()
		"stalker":
			var p := Px.new(112, 100, 27)
			var c := Vector2(48 + lean, 94)
			var st := 8.0 if pose == "walk" else 3.0
			p.seg(c + Vector2(-6, -34), c + Vector2(-16 - st, -20), 4, 3, Color("241a33"))
			p.seg(c + Vector2(-16 - st, -20), c + Vector2(-10 - st, -2), 3, 2, Color("241a33"))
			p.seg(c + Vector2(4, -34), c + Vector2(16 + st, -22), 4, 3, Color("30234a"))
			p.seg(c + Vector2(16 + st, -22), c + Vector2(12 + st, -2), 3, 2, Color("30234a"))
			p.seg(c + Vector2(-2, -36), c + Vector2(12 + lean * 0.4, -62 - up * 0.4), 8, 10, Color("33264e"))
			var h2 := c + Vector2(24 + lean * 0.6, -72 - up * 0.4)
			p.ell(h2.x, h2.y, 9, 7, Color("463568"))
			p.r(h2.x + 2, h2.y - 2, 7, 2, Color("ff4f79"))
			p.poly([h2 + Vector2(-6, -4), h2 + Vector2(-2, -7), h2 + Vector2(-20, -14)], Color("8b6fd0"))
			var tips: Array = {"windup": [Vector2(-34, -84), Vector2(-28, -60)], "strike": [Vector2(58, -36), Vector2(54, -58)], "stagger": [Vector2(30, -8), Vector2(-12, -10)]}.get(pose, [Vector2(44, -30), Vector2(38, -14)])
			for i in 2:
				var elbow: Vector2 = c + Vector2(20, -52).lerp(tips[i], 0.4)
				p.seg(c + Vector2(12, -60), elbow, 4, 3, Color("3b2b5c"))
				p.line(elbow, c + tips[i], 4, Color("d8c8ff"))
			return p.done()
		"needler":
			var p := Px.new(8, 8)
			p.im = _tinted(_foe("spitter", pose), Color(1.35, 0.75, 1.0))
			var c := Vector2(40, 34)
			var pull := {"windup": -12.0, "strike": 6.0}.get(pose, -2.0) as float
			p.line(c + Vector2(4 + pull, 0), c + Vector2(30 + pull, 0), 3, Color("ffe9f4"))
			p.line(c + Vector2(20, -20), c + Vector2(27, 0), 3, Color("b9527e"))
			p.line(c + Vector2(20, 20), c + Vector2(27, 0), 3, Color("b9527e"))
			return p.done()
		"foreman":
			var im := _tinted(_foe("warden", "windup" if pose == "slam" else pose), Color(1.5, 0.95, 0.45))
			return im
		"warden":
			var p := Px.new(250, 236, 25)
			var c := Vector2(112 + lean * 1.2, 232)
			var y0 := -up
			var body := Color("2a2540")
			p.seg(c + Vector2(-26, -76), c + Vector2(-34, -8), 19, 15, body.darkened(0.3))
			p.seg(c + Vector2(26, -76), c + Vector2(36, -8), 19, 15, body.darkened(0.12))
			p.poly([c + Vector2(-46, -12), c + Vector2(-30, -96), c + Vector2(30, -96), c + Vector2(20, -30), c + Vector2(-8, -20)], Color("3c1f5e"))
			var arm2 := {"windup": Vector2(-66, -150), "strike": Vector2(-54, -84)}.get(pose, Vector2(-62, -78)) as Vector2
			p.seg(c + Vector2(-44, -152 + y0), c + arm2, 15, 12, body.darkened(0.2))
			p.ell(c.x, c.y - 122 + y0, 48, 50, body)
			p.ell(c.x - 6, c.y - 158 + y0, 56, 22, Color("4b4470"))
			for s: int in [-1, 1]:
				p.poly([c + Vector2(s * 38, -164 + y0), c + Vector2(s * 58, -160 + y0), c + Vector2(s * 70, -200 + y0)], Color("7a70a8"))
			p.ell(c.x + 4, c.y - 124 + y0, 17, 19, Color("c77bff"), 0.2)
			p.ell(c.x + 4, c.y - 124 + y0, 9, 11, Color("ffe6ff"), 0.05)
			for a in 6:
				var v := Vector2.from_angle(a * TAU / 6 + 0.3)
				p.line(c + Vector2(4, -124 + y0) + v * 20, c + Vector2(4, -124 + y0) + v * 38, 3, VIOLET)
			var head := c + Vector2(16 + lean * 0.5, -184 + y0)
			p.ell(head.x, head.y, 17, 18, Color("38315a"))
			p.poly([head + Vector2(-14, -8), head + Vector2(-4, -14), head + Vector2(-30, -42)], Color("b9aee0"))
			p.poly([head + Vector2(6, -14), head + Vector2(15, -7), head + Vector2(26, -44)], Color("d6cdf5"))
			p.r(head.x + 1, head.y - 4, 6, 5, Color("ff6af5"))
			p.r(head.x + 11, head.y - 4, 5, 5, Color("ff6af5"))
			var hand := {"idle": Vector2(62, -84), "walk": Vector2(64, -88), "windup": Vector2(-20, -206), "strike": Vector2(86, -58), "stagger": Vector2(50, -46)}.get(pose, Vector2(62, -84)) as Vector2
			var tip := {"idle": Vector2(78, -6), "walk": Vector2(92, -10), "windup": Vector2(-92, -226), "strike": Vector2(134, -6), "stagger": Vector2(70, -4)}.get(pose, Vector2(78, -6)) as Vector2
			p.seg(c + Vector2(42, -152 + y0), c + hand, 17, 13, body.lightened(0.1))
			p.line(c + hand - (tip - hand).normalized() * 16, c + tip, 9, Color("51487a"))
			p.line(c + hand.lerp(tip, 0.2), c + tip, 5, Color("e07bff"))
			p.line(c + hand.lerp(tip, 0.3), c + tip, 2, Color("fff0ff"))
			p.ell(c.x + hand.x, c.y + hand.y, 13, 13, Color("4b4470"))
			return p.done()
	return Px.new(8, 8).done()


# ---- made from the real pictures, so they sit well next to them

static func _img(id: String) -> Image:
	var im := tex(id).get_image()
	im.clear_mipmaps()
	return im


## Bright, colourful parts become accent; the rest is multiplied by body
static func _dye(im: Image, body: Color, accent: Color, from: float = 0.28) -> Image:
	var d := im.get_data()
	for i in range(0, d.size(), 4):
		if d[i + 3] < 128:
			continue
		var hi := maxi(d[i], maxi(d[i + 1], d[i + 2]))
		var lo := mini(d[i], mini(d[i + 1], d[i + 2]))
		if hi - lo > from * 255.0:
			d[i] = int(hi * accent.r)
			d[i + 1] = int(hi * accent.g)
			d[i + 2] = int(hi * accent.b)
		else:
			d[i] = mini(255, int(d[i] * body.r))
			d[i + 1] = mini(255, int(d[i + 1] * body.g))
			d[i + 2] = mini(255, int(d[i + 2] * body.b))
	return Image.create_from_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8, d)


## A bat, a baton or a shield painted into a real picture: soft shading, ink around it
static func _slab(p: Px, a: Vector2, b: Vector2, w0: float, w1: float, c: Color) -> void:
	var n := maxi(1, int(a.distance_to(b)))
	var side := (b - a).normalized().orthogonal()
	for q: float in [1.5, 0.0]:
		for i in n + 1:
			var k := float(i) / n
			var w := lerpf(w0, w1, k) + q
			var m := a.lerp(b, k)
			for j in range(-int(w), int(w) + 1):
				var at := m + side * j
				p.r(at.x, at.y, 1, 1, INK if q > 0.0 else c.lightened(0.25 * maxf(0.0, -j / w)).darkened(0.55 * maxf(0.0, j / w)))


static func _suited(kind: String, pose: String) -> Image:
	var p := Px.new(8, 8, 5)
	match kind:
		"thug":                               # a man in a coat, his face covered, with a bat
			var real: String = {"strike": "swing", "hurt": "guard", "stagger": "roll", "slam": "heavy"}.get(pose, pose)
			p.im = _dye(_img("ceo_1_front_" + real), Color(1.9, 1.62, 1.35), Color(0.42, 0.36, 0.34), 0.20)
			var h: Dictionary = preload("held.gd").hand("front", real)
			if not h.is_empty() and pose != "stagger":
				var at := Vector2(p.im.get_width() * 0.5 + float(h.x), p.im.get_height() - float(h.y))
				_slab(p, at, at + Vector2.from_angle(deg_to_rad(float(h.a))) * 46.0, 1.5, 3.5, Color("9a6a40"))
			return p.im
		"enforcer":
			p.im = _dye(_img("foe_guard_" + ("windup" if pose == "slam" else pose)), Color(1.7, 1.75, 2.0), Color(1.0, 0.42, 0.16))
			return p.im
		"repo":
			p.im = _dye(_img("foe_guard_" + ("windup" if pose == "slam" else pose)), Color(2.1, 1.75, 1.3), Color(1.0, 0.72, 0.18))
			p.im.resize(p.im.get_width() * 2, p.im.get_height() * 2, Image.INTERPOLATE_NEAREST)
			var x: float = {"windup": 160.0, "slam": 160.0, "strike": 128.0, "hurt": 166.0, "stagger": 196.0}.get(pose, 172.0)
			var top := 150.0 if pose == "stagger" else 74.0
			for i in 34:                      # the shield, standing in front of him
				var bend := absf(i - 13.0) / 20.0
				var c := Color("59616f").darkened(0.5 * maxf(0.0, (i - 13.0) / 20.0)).lightened(0.16 * maxf(0.0, 1.0 - absf(i - 9.0) / 5.0))
				p.r(x + i, top - 1.0 + bend * 8.0, 1, 244.0 - top - bend * 6.0, INK)
				p.r(x + i, top + 2.0 + bend * 8.0, 1, 238.0 - top - bend * 6.0, c if i > 1 and i < 32 else INK)
				p.r(x + i, top + 16.0 + bend * 6.0, 1, 7, Color("0d1016") if i > 5 and i < 27 else c)
				for y in range(int(top + 92.0 + bend * 5.0), int(top + 108.0 + bend * 5.0)):
					if y < 240 and i > 1 and i < 32:
						p.r(x + i, y, 1, 1, (Color("ffb92e") if (i + y) % 14 < 7 else Color("14151a")).darkened(0.35 * maxf(0.0, (i - 16.0) / 18.0)))
			return p.im
		"board":
			var real: String = {"strike": "swing", "slam": "heavy", "stagger": "roll", "hurt": "guard"}.get(pose, pose)
			p.im = _dye(_img("ceo_2_front_" + real), Color(1.25, 1.12, 1.0), Color(1.0, 0.80, 0.36), 0.16)
			p.im.resize(p.im.get_width() * 2, p.im.get_height() * 2, Image.INTERPOLATE_NEAREST)
			return p.im
	return p.done()


static func _truck(side: String) -> Image:
	if side != "side":
		var f := side == "front"
		var p := Px.new(70, 80, 33)
		for x in [6, 50]:
			p.box(x, 58, 14, 20, Color("0e1016"))
		p.box(8, 10, 54, 58, Color("323c50"))
		p.r(8, 10, 54, 8, Color("55637f"))
		if f:
			p.box(13, 20, 44, 18, Color("0f1826"))
			p.poly([Vector2(15, 22), Vector2(34, 22), Vector2(26, 36), Vector2(15, 36)], Color("5c8fb0"))
			for y in range(43, 56, 3):
				p.r(22, y, 26, 1, Color("0f131c"))
			for x in [11, 50]:
				p.r(x, 46, 9, 7, Color("fff3c8"))
			p.hazard(8, 60, 54, 6)
			p.r(20, 4, 30, 5, AMBER)
		else:
			p.box(12, 22, 46, 34, Color("1b2230"))
			for x in range(16, 56, 8):
				p.r(x, 24, 2, 30, Color("3a465e"))
			for x in [10, 53]:
				p.r(x, 58, 7, 5, Color("ff2a22"))
			p.r(24, 60, 22, 5, AMBER)
		return p.done()
	var p := Px.new(146, 74, 34)
	p.box(4, 42, 134, 12, Color("1d2432"))                 # frame
	p.box(4, 26, 84, 17, Color("323c50"))                  # bed with stakes
	for x in range(8, 86, 11):
		p.box(x, 18, 4, 25, Color("485670"))
	p.r(4, 24, 84, 3, Color("6d7fa0"))
	p.hazard(4, 44, 84, 4)
	p.box(94, 8, 34, 38, Color("3c4963"))                  # cab
	p.box(126, 26, 14, 24, Color("3c4963"))
	p.poly([Vector2(104, 12), Vector2(124, 12), Vector2(128, 27), Vector2(104, 27)], Color("16263a"))
	p.poly([Vector2(106, 14), Vector2(117, 14), Vector2(111, 25), Vector2(106, 25)], Color("6fa6c8"))
	p.r(97, 5, 26, 3, AMBER)
	p.cyl(89, 0, 5, 40, Color("6a7891"))
	p.r(136, 34, 6, 6, Color("fff3c8"))
	p.r(4, 36, 3, 6, Color("ff2a22"))
	for x in [20, 44, 116]:
		p.ell(x, 59, 13, 13, Color("0d0f15"))
		p.ell(x, 59, 6, 6, Color("55637f"))
		p.ell(x, 59, 2, 2, AMBER)
	return p.done()


static func _rift(k: String) -> Image:
	match k:
		"ground":                             # plates of dark glass: real rock in the plates, light in some of the cracks
			var n := 256
			var a := FastNoiseLite.new()
			a.seed = 21
			a.noise_type = FastNoiseLite.TYPE_CELLULAR
			a.frequency = 0.020
			a.cellular_jitter = 0.95
			a.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
			var b := a.duplicate() as FastNoiseLite
			b.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
			var edge := a.get_seamless_image(n, n)
			var cell := b.get_seamless_image(n, n)
			var rock := _img("ground_rock")
			rock.resize(n, n, Image.INTERPOLATE_BILINEAR)
			edge.convert(Image.FORMAT_L8)
			cell.convert(Image.FORMAT_L8)
			var de := edge.get_data()
			var dc := cell.get_data()
			var d := rock.get_data()
			for i in n * n:
				var v := maxi(d[i * 4], maxi(d[i * 4 + 1], d[i * 4 + 2])) / 255.0
				var e := de[i] / 255.0
				var tone := 0.10 + 0.14 * dc[i] / 255.0 + v * 0.42
				tone += 0.10 if e > 0.16 and e < 0.21 else 0.0       # a cut rim catches the light
				if e < 0.07:
					d[i * 4] = 20
					d[i * 4 + 1] = int(255 * (0.95 - e * 3.0))
					d[i * 4 + 2] = int(255 * (0.86 - e * 3.0))
				elif e < 0.15:
					d[i * 4] = 6
					d[i * 4 + 1] = 8
					d[i * 4 + 2] = 12
				else:
					d[i * 4] = int(255 * tone * 0.86)
					d[i * 4 + 1] = int(255 * tone * 0.94)
					d[i * 4 + 2] = int(255 * tone * 1.05)
			return Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, d)
		"crystal":
			return _img("deposit_crystal")
		"rock_0", "rock_1", "rock_2":                          # a lump with its roots hanging in the air
			var top := _img("rift_stone_0")
			var root := _img("rift_stone_1")
			root.flip_y()
			var w := maxi(top.get_width(), root.get_width())
			var im := Image.create_empty(w, int(top.get_height() * 0.55) + root.get_height(), false, Image.FORMAT_RGBA8)
			im.blend_rect(root, Rect2i(Vector2i.ZERO, root.get_size()), Vector2i((w - root.get_width()) / 2, int(top.get_height() * 0.55)))
			im.blend_rect(top, Rect2i(Vector2i.ZERO, top.get_size()), Vector2i((w - top.get_width()) / 2, 0))
			return im
	return _dye(_img("rock_" + k.right(1)), Color(1.5, 1.6, 1.75), Color(0.5, 0.6, 0.62), 0.12)


static func _chest(open: bool) -> Image:
	var im := _dye(_img("crate"), Color(1.25, 1.15, 1.1), Color(1.9, 1.35, 0.5), 0.12)
	if open:                                  # the lid is gone and it shines out of the top
		var w := im.get_width()
		var h := im.get_height()
		var p := Px.new(w, h, 6)
		var from := int(h * 0.34)
		p.im.blit_rect(im, Rect2i(0, from, w, h - from), Vector2i(0, from))
		p.poly([Vector2(w * 0.10, h * 0.38), Vector2(w * 0.45, h * 0.26), Vector2(w * 0.92, h * 0.36), Vector2(w * 0.55, h * 0.52)], Color("8a4a12"))
		p.poly([Vector2(w * 0.17, h * 0.385), Vector2(w * 0.45, h * 0.29), Vector2(w * 0.85, h * 0.37), Vector2(w * 0.55, h * 0.49)], Color("ffd66b"))
		p.poly([Vector2(w * 0.32, h * 0.385), Vector2(w * 0.47, h * 0.33), Vector2(w * 0.70, h * 0.38), Vector2(w * 0.54, h * 0.44)], Color("fff6d6"))
		return p.im
	return im


## Where creatures come from: a mound of slag and bone with glowing sacs, ribs bent over its mouth. Dead: the mound, torn open and cold.
static func _nest(alive: bool) -> Image:
	var p := Px.new(150, 118, 23)
	var earth := Color("2a2230")
	var bone := Color("6f6660")
	for i in 26:                               # the mound, big lumps low and small ones high
		var k := i / 25.0
		var y := lerpf(100.0, 46.0 if alive else 70.0, k)
		var x := 75.0 + (p.rng.randf() * 2.0 - 1.0) * lerpf(58.0, 18.0, k)
		var s := lerpf(17.0, 9.0, k)
		p.ell(x, y, s * 1.2, s * 0.85, earth.lerp(Color("3b3244"), p.rng.randf()), 0.45)
	for i in 16:                               # plates of slag stuck in it
		var x := p.rng.randf_range(20, 128)
		var y := p.rng.randf_range(70, 104)
		var w := p.rng.randf_range(5, 13)
		p.poly([Vector2(x - w, y + 4), Vector2(x - w * 0.4, y - 7), Vector2(x + w * 0.7, y - 5), Vector2(x + w, y + 4)], Color("1b1b27"))
		p.line(Vector2(x - w * 0.4, y - 7), Vector2(x + w * 0.7, y - 5), 1, Color("56506a"))
	if not alive:
		p.ell(75, 88, 24, 11, Color("0b0810"), 0.1)
		for a: float in [-0.9, -0.5, 0.55, 0.95]:
			p.seg(Vector2(75 + a * 30, 92), Vector2(75 + a * 52, 74), 3.0, 1.4, bone.darkened(0.35))
		for i in 7:
			p.ell(p.rng.randf_range(30, 120), p.rng.randf_range(84, 104), 4, 2.5, Color("3a2348"), 0.3)
		return p.done()
	p.ell(75, 84, 25, 20, Color("0c0612"), 0.1)
	p.ell(75, 87, 18, 14, Color("4a1470"), 0.2)
	p.ell(75, 90, 11, 9, Color("b03cff"), 0.2)
	p.ell(75, 92, 5, 5, Color("f0c8ff"), 0.1)
	for q: Array in [[-1.0, 58.0], [-0.62, 74.0], [0.62, 74.0], [1.0, 58.0]]:      # ribs
		var a := Vector2(75 + q[0] * 36, 98)
		var b := Vector2(75 + q[0] * 44, 98 - q[1] * 0.55)
		var c := Vector2(75 + q[0] * 15, 98 - q[1])
		var last := a
		for i in range(1, 15):
			var k := i / 14.0
			var at := a.lerp(b, k).lerp(b.lerp(c, k), k)
			p.seg(last, at, lerpf(4.4, 1.3, k), lerpf(4.4, 1.3, k), bone.darkened(0.12 * k))
			last = at
	for q: Array in [[28, 86, 9, 11], [44, 66, 7, 9], [112, 70, 8, 10], [126, 90, 9, 10], [60, 50, 6, 7], [92, 48, 7, 8]]:      # sacs with something in them
		p.ell(q[0], q[1], q[2], q[3], Color("5a2a86"), 0.4)
		p.ell(q[0], q[1] + 1, q[2] * 0.62, q[3] * 0.62, Color("a63cff"), 0.35)
		p.ell(q[0] - q[2] * 0.25, q[1] - q[3] * 0.35, q[2] * 0.25, q[3] * 0.2, Color("ecc2ff"), 0.0)
	for i in 9:
		p.line(Vector2(p.rng.randf_range(34, 116), p.rng.randf_range(56, 80)), Vector2(p.rng.randf_range(34, 116), p.rng.randf_range(84, 100)), 1, Color("7a35b0"))
	return p.done()


## A steel crate somebody left behind, half sunk into the ground. Open: the lid lies beside it.
static func _cache(open: bool) -> Image:
	var p := Px.new(72, 50, 31)
	var c := Color("46506a")
	if open:
		p.poly([Vector2(50, 47), Vector2(56, 22), Vector2(69, 26), Vector2(68, 47)], c.darkened(0.2))
		p.line(Vector2(56, 22), Vector2(69, 26), 1, c.lightened(0.3))
	p.box(8, 20 if not open else 24, 44, 26 if not open else 22, c)
	if open:
		p.poly([Vector2(9, 27), Vector2(14, 20), Vector2(48, 20), Vector2(51, 27)], Color("0a0b12"))
		p.line(Vector2(9, 27), Vector2(51, 27), 2, c.lightened(0.25))
	else:
		p.poly([Vector2(8, 21), Vector2(14, 11), Vector2(48, 11), Vector2(52, 21)], c.lightened(0.14))
		p.line(Vector2(14, 11), Vector2(48, 11), 1, c.lightened(0.45))
		p.box(26, 24, 8, 8, AMBER)
		p.r(29, 27, 2, 3, INK)
	p.r(13, 30, 3, 16, c.darkened(0.4))
	p.r(44, 30, 3, 16, c.darkened(0.4))
	p.hazard(17, 38, 26, 4)
	for i in 9:
		p.ell(p.rng.randf_range(3, 68), 47, p.rng.randf_range(3, 7), 2.4, Color("2b2733"), 0.3)
	return p.done()


## A rune in the trait's own colour, always the same for the same trait
static func _trait(k: String) -> Image:
	var p := Px.new(40, 40, absi(hash(k)) % 9999)
	var c: Color = Gear.TRAITS.get(k, {}).get("color", AMBER)
	p.poly([Vector2(20, 1), Vector2(38, 20), Vector2(20, 39), Vector2(2, 20)], c.darkened(0.45))
	p.poly([Vector2(20, 5), Vector2(34, 20), Vector2(20, 35), Vector2(6, 20)], Color("10141f"))
	var pts := [Vector2(20, 9), Vector2(27, 15), Vector2(27, 25), Vector2(20, 31), Vector2(13, 25), Vector2(13, 15), Vector2(20, 20)]
	var at := p.rng.randi() % 6
	for i in 4:
		var to := (at + 1 + p.rng.randi() % 5) % 7
		p.line(pts[at], pts[to], 2.6, c.lightened(0.25))
		at = to
	return p.done(true, 0.0)


static func _face(k: String) -> Image:
	var p := Px.new(96, 96, 8)
	if k.begins_with("rival") or k == "board":
		var i := int(k.right(1)) if k != "board" else 2
		var body := _img("ceo_%d_front_idle" % i)
		var used := body.get_used_rect()
		var part := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
		part.blit_rect(body, Rect2i(used.position.x + used.size.x / 2 - 12, used.position.y - 2, 32, 32), Vector2i.ZERO)
		if k == "board":
			part = _dye(part, Color(0.8, 0.75, 0.7), Color(1.0, 0.8, 0.36), 0.16)
		part.resize(96, 96, Image.INTERPOLATE_NEAREST)
		p.im.fill([Color("12302f"), Color("35190f"), Color("22143a"), Color("352b0e")][i] if k != "board" else Color("2a2008"))
		p.im.blend_rect(part, Rect2i(0, 0, 96, 96), Vector2i.ZERO)
		return p.im
	match k:
		"assistant":                          # Pam
			p.im.fill(Color("1b2a33"))
			p.ell(48, 20, 13, 11, Color("6b3520"))
			p.ell(48, 42, 26, 27, Color("7c4026"))
			p.ell(48, 98, 38, 24, Color("2f8f86"))
			p.box(41, 62, 14, 16, Color("d59a76"))
			p.ell(48, 48, 19, 22, Color("efbd98"), 0.12)
			p.poly([Vector2(28, 44), Vector2(33, 26), Vector2(50, 22), Vector2(68, 30), Vector2(68, 42), Vector2(52, 32)], Color("7c4026"))
			for x in [32, 51]:
				p.box(x, 44, 14, 11, Color("20242e"))
				p.r(x + 2, 46, 10, 7, Color("cfeaf2"))
				p.r(x + 6, 48, 3, 4, INK)
			p.line(Vector2(42, 63), Vector2(53, 62), 2, Color("b04a44"))
		"bank":
			p.im.fill(Color("14231a"))
			p.ell(48, 48, 38, 38, Color("6f7f92"))
			p.ell(48, 48, 30, 30, Color("414e60"))
			for i in 8:
				var v := Vector2.from_angle(i * TAU / 8)
				p.ell(48 + v.x * 34, 48 + v.y * 34, 3, 3, Color("c6d2e2"))
				p.line(Vector2(48, 48), Vector2(48, 48) + v * (20 if i % 2 == 0 else 0), 4, Color("ffd66b"))
			p.ell(48, 48, 8, 8, Color("ffd66b"))
		_:
			p.im.fill(Color("120a1e"))
			var t := _img("tree_1")
			t.resize(90, 90, Image.INTERPOLATE_NEAREST)
			p.im.blend_rect(t, Rect2i(0, 0, 90, 90), Vector2i(3, 6))
			for x in [36, 54]:
				p.ell(x, 50, 5, 3, Color("d9a3ff"), 0.05)
	return p.im


static func _vehicle(k: String) -> Image:
	var big := k == "combine"
	if k == "drone":
		var d := Px.new(48, 32, 4)
		d.ell(24, 16, 14, 8, STEEL)
		d.r(28, 13, 8, 4, TEAL)
		d.line(Vector2(4, 6), Vector2(44, 6), 2, STEEL_L)
		return d.done()
	var p := Px.new(120 if big else 88, 76 if big else 60, 31)
	var w := p.im.get_width()
	var b := p.im.get_height() - 2
	p.box(14, b - (44 if big else 32), w - 34, 28 if big else 20, Color("39455c"))
	p.r(14, b - (26 if big else 18), w - 34, 3, AMBER)
	p.box(22, b - (68 if big else 54), 28, 28, Color("1d2534"))
	p.r(34, b - (64 if big else 50), 13, 12, Color("9fe2ff"))
	p.cyl(w - 38, b - (60 if big else 46), 5, 18, STEEL_L)
	for q: Array in [[26, 15 if big else 13], [w - 34, 13 if big else 9]]:
		p.ell(q[0], b - q[1], q[1], q[1], Color("10131b"))
		p.ell(q[0], b - q[1], q[1] * 0.45, q[1] * 0.45, STEEL_L)
	if big:
		p.box(w - 22, b - 22, 18, 20, Color("a33327"))
		for y in range(b - 20, b - 2, 4):
			p.r(w - 24, y, 22, 1, Color("ffd9c9"))
	p.r(w - 24, b - (38 if big else 28), 5, 5, Color("fff6d0"))
	return p.done()


static func _deposit(k: String) -> Image:
	var p := Px.new(68, 52, k.hash() % 1000)
	var base: Color = {"iron_ore": Color("5b4a4a"), "coal": Color("1b1e27"), "crystal": Color("3a2a5c"), "oil": Color("12131c")}.get(k, STEEL)
	if k == "oil":
		p.ell(34, 40, 31, 10, Color("0a0b12"))
		p.ell(30, 38, 20, 5, Color("3b2d63"), 0.1)
		p.ell(26, 37, 9, 2, Color("7c5cff"), 0.1)
		p.cyl(40, 12, 9, 28, Color("4e5c76"))
		p.r(38, 10, 13, 4, AMBER)
		return p.done()
	for q: Array in [[18, 38, 15, 12], [48, 39, 16, 11], [33, 30, 17, 16]]:
		p.ell(q[0], q[1], q[2], q[3], base, 0.4)
		p.poly([Vector2(q[0] - 8, q[1] - 4), Vector2(q[0], q[1] - q[3]), Vector2(q[0] + 5, q[1] - 2)], base.lightened(0.18))
	match k:
		"crystal":
			for q: Array in [[20, 40, 4, 26, -7], [32, 34, 6, 32, 0], [44, 40, 5, 25, 6], [54, 44, 3, 14, 5], [11, 45, 3, 13, -5]]:
				var a := Vector2(q[0], q[1])
				var t := a + Vector2(q[4], -q[3])
				p.poly([a + Vector2(-q[2], 0), t + Vector2(-q[2], q[2] * 2), t, t + Vector2(q[2], q[2] * 2), a + Vector2(q[2], 0)], Color("a04dff"))
				p.poly([a + Vector2(-q[2], 0), t + Vector2(-q[2], q[2] * 2), t, a + Vector2(-1, 0)], Color("e3a8ff"))
		"iron_ore":
			for i in 13:
				p.box(p.rng.randi_range(9, 56), p.rng.randi_range(20, 44), 5, 4, Color("d9793f") if i % 3 else Color("ffc79a"))
		"coal":
			for i in 12:
				p.r(p.rng.randi_range(9, 56), p.rng.randi_range(20, 44), 4, 2, Color("6c7a99"))
			for i in 4:
				p.r(p.rng.randi_range(14, 50), p.rng.randi_range(30, 44), 3, 2, HOT)
	return p.done()


static func _crop(k: String, s: int) -> Image:
	var p := Px.new(40, 14 + s * 15, 40 + s)
	var b := p.im.get_height() - 1
	var h := b - 3
	for i in 5:
		var x := 5.0 + i * 7.5
		var hh := h * (0.75 + 0.25 * float((i * 37) % 10) / 10.0)
		match k:
			"wheat":
				p.line(Vector2(x, b), Vector2(x + 2, b - hh), 1.6, Color("4c7f77") if s < 2 else Color("9b8b4a"))
				if s > 0:
					p.box(x, b - hh, 4, hh * 0.42, Color("77c9b0") if s == 1 else Color("ffd45e"))
			"tomato":
				p.line(Vector2(x, b), Vector2(x, b - hh), 2, Color("245c4b"))
				p.ell(x, b - hh * 0.55, 4 + s, hh * 0.32, Color("1f7a5a"))
				if s == 2:
					p.ell(x - 2, b - hh * 0.4, 3, 3, Color("ff4a3d"))
					p.ell(x + 3, b - hh * 0.7, 3, 3, Color("ff6a4a"))
			_:
				p.line(Vector2(x, b), Vector2(x + (i - 2) * 1.2, b - hh), 2, Color("4a2436"))
				p.poly([Vector2(x - 5, b - hh * 0.4), Vector2(x, b - hh), Vector2(x + 5, b - hh * 0.4), Vector2(x, b - hh * 0.55)], Color("7c2f4a"))
				if s > 0:
					p.ell(x, b - hh * 0.25, 2.0 + s, 2.0 + s, HOT if s == 2 else Color("a8452b"), 0.15)
	return p.done()


static func _tree(i: int) -> Image:
	var p := Px.new(104, [128, 108, 148][i], 50 + i)
	var b := p.im.get_height() - 2
	var bark := Color("1c1a2b")
	p.seg(Vector2(52, b), Vector2(49, b - 40), 8, 5, bark)
	p.seg(Vector2(52, b - 2), Vector2(36, b), 4, 2, bark)
	p.seg(Vector2(52, b - 2), Vector2(70, b), 4, 2, bark)
	var glow: Color = [TEAL, VIOLET, TEAL][i]
	var tips: Array = []
	for a in 7:
		var v := Vector2.from_angle(-PI * (0.12 + 0.76 * a / 6.0))
		var len := (b - 48) * p.rng.randf_range(0.55, 0.95)
		var m := Vector2(49, b - 38) + v * len * 0.55 + Vector2(p.rng.randf_range(-5, 5), -4)
		var t := Vector2(49, b - 38) + Vector2(v.x * 0.72, v.y) * len
		p.seg(Vector2(49, b - 38), m, 4, 2.4, bark.lightened(0.05))
		p.seg(m, t, 2.2, 1, bark.lightened(0.12))
		tips.append(t)
		tips.append(m)
	if i != 1:
		for t: Vector2 in tips:
			p.ell(t.x, t.y, p.rng.randi_range(8, 13), p.rng.randi_range(5, 8), Color("10333c") if i == 0 else Color("251b45"), 0.45)
	for t: Vector2 in tips:
		for n in 3:
			p.r(t.x + p.rng.randi_range(-8, 8), t.y + p.rng.randi_range(-4, 6), 2, 2, glow if n else glow.lightened(0.5))
	p.line(Vector2(50, b - 6), Vector2(48, b - 30), 1, glow)
	return p.done()


static func _rock(i: int) -> Image:
	var w: int = [44, 60, 64][i]
	var h: int = [28, 40, 58][i]
	var p := Px.new(w, h, 60 + i)
	var c := Color("2a3040")
	p.poly([Vector2(2, h - 2), Vector2(w * 0.12, h * 0.5), Vector2(w * 0.38, 2), Vector2(w * 0.68, h * 0.16), Vector2(w * 0.93, h * 0.6), Vector2(w - 2, h - 2)], c)
	p.poly([Vector2(w * 0.12, h * 0.5), Vector2(w * 0.38, 2), Vector2(w * 0.68, h * 0.16), Vector2(w * 0.45, h * 0.45)], Color("5b6a86"))
	p.poly([Vector2(w * 0.68, h * 0.16), Vector2(w * 0.93, h * 0.6), Vector2(w - 2, h - 2), Vector2(w * 0.55, h - 2), Vector2(w * 0.45, h * 0.45)], Color("171b27"))
	if i:
		p.line(Vector2(w * 0.3, h * 0.55), Vector2(w * 0.42, h * 0.82), 2, VIOLET if i == 2 else TEAL)
	return p.done()


static func _portal() -> Image:
	var p := Px.new(200, 240, 70)
	p.poly([Vector2(20, 238), Vector2(34, 214), Vector2(166, 214), Vector2(180, 238)], Color("272338"))
	p.r(34, 214, 132, 3, Color("6a5f94"))
	for a in 60:
		var v := Vector2.from_angle(a * TAU / 60)
		var q := Vector2(100, 122) + Vector2(v.x * 74, v.y * 100)
		p.box(q.x - 9, q.y - 8, 18 + p.rng.randi_range(-3, 3), 15, Color("332d4b").lightened(p.rng.randf() * 0.12))
	p.ell(100, 122, 62, 88, Color("2b0f4f"), 0.1)
	for k in 5:
		p.ell(100 + k * 2, 122 - k * 2, 56 - k * 11, 80 - k * 16, [Color("5a1fa8"), Color("8b35e8"), Color("b264ff"), Color("e0a3ff"), Color("fff2ff")][k], 0.08)
	for a in 10:
		var v := Vector2.from_angle(a * TAU / 10 + 0.2)
		p.box(100 + v.x * 74 - 3, 122 + v.y * 100 - 4, 6, 8, TEAL)
	return p.done()


static func _ground(soil: bool) -> Image:
	var n := 256
	var im := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	var a := FastNoiseLite.new()
	a.seed = 11 if soil else 4
	a.noise_type = FastNoiseLite.TYPE_CELLULAR
	a.frequency = 0.055 if soil else 0.032
	a.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	var b := FastNoiseLite.new()
	b.seed = 9
	b.frequency = 0.05
	var ia := a.get_seamless_image(n, n)
	var ib := b.get_seamless_image(n, n)
	ia.convert(Image.FORMAT_L8)
	ib.convert(Image.FORMAT_L8)
	var da := ia.get_data()
	var db := ib.get_data()
	var o := PackedByteArray()
	o.resize(n * n * 4)
	var lo := Color("1a1218") if soil else Color("10131b")
	var hi := Color("4a3240") if soil else Color("424c60")
	for i in n * n:
		var e := da[i] / 255.0
		var k := db[i] / 255.0 * 0.62 + 0.1
		k *= 0.35 if e < 0.12 else 1.0
		k += 0.16 if e > 0.12 and e < 0.17 and not soil else 0.0
		k += float((i * 7919 + (i / n) * 104729) % 101) / 101.0 * 0.12
		k = floorf(k * 9.0) / 9.0
		o[i * 4] = int(lerpf(lo.r, hi.r, k) * 255)
		o[i * 4 + 1] = int(lerpf(lo.g, hi.g, k) * 255)
		o[i * 4 + 2] = int(lerpf(lo.b, hi.b, k) * 255)
		o[i * 4 + 3] = 255
	im.set_data(n, n, false, Image.FORMAT_RGBA8, o)
	return im


static func _icon(k: String) -> Image:
	var p := Px.new(36, 36, 80)
	match k:
		"wheat":
			for x in [10, 18, 26]:
				p.line(Vector2(x, 34), Vector2(x, 16), 2, Color("8a7a3c"))
				p.ell(x, 11, 4, 9, Color("ffd45e"))
		"tomato":
			p.ell(18, 21, 13, 12, Color("ff4a3d"))
			p.r(12, 8, 12, 3, Color("36b07e"))
			p.r(17, 4, 3, 6, Color("36b07e"))
		"emberroot":
			p.poly([Vector2(6, 12), Vector2(30, 12), Vector2(18, 34)], HOT)
			p.r(12, 16, 9, 3, Color("ffe08a"))
			p.poly([Vector2(10, 12), Vector2(18, 1), Vector2(26, 12)], Color("7c2f4a"))
		"iron_ore", "coal", "crystal", "oil":
			var d := _deposit(k)
			d.resize(34, 26, Image.INTERPOLATE_NEAREST)
			p.im.blit_rect(d, Rect2i(0, 0, 34, 26), Vector2i(1, 6))
			return p.im
		"bread":
			p.ell(18, 21, 15, 9, Color("c9803c"))
			for x in [10, 17, 24]:
				p.line(Vector2(x, 24), Vector2(x + 3, 15), 2, Color("ffdf9e"))
		"pizza":
			p.poly([Vector2(3, 8), Vector2(33, 8), Vector2(18, 34)], Color("ffc24a"))
			p.r(3, 5, 30, 5, Color("b8702f"))
			for q: Array in [[12, 15], [22, 14], [18, 23]]:
				p.ell(q[0], q[1], 3, 3, Color("e23a30"))
		"steel":
			p.poly([Vector2(3, 28), Vector2(9, 14), Vector2(27, 14), Vector2(33, 28)], Color("8ba3c4"))
			p.poly([Vector2(9, 14), Vector2(27, 14), Vector2(24, 8), Vector2(12, 8)], Color("dcebff"))
		"fuel":
			p.box(8, 6, 20, 28, Color("d8453a"))
			p.r(12, 2, 8, 5, STEEL_L)
			p.poly([Vector2(18, 12), Vector2(24, 24), Vector2(12, 24)], AMBER)
		"parts":
			for a in 8:
				var v := Vector2.from_angle(a * TAU / 8)
				p.r(18 + v.x * 13 - 3, 18 + v.y * 13 - 3, 6, 6, Color("8ba3c4"))
			p.ell(18, 18, 11, 11, Color("9db4d4"))
			p.ell(18, 18, 4, 4, INK)
		"arms":
			p.line(Vector2(6, 30), Vector2(28, 7), 5, Color("dcebff"))
			p.line(Vector2(5, 20), Vector2(16, 31), 4, AMBER)
		"ammo":
			for x in [7, 15, 23]:
				p.cyl(x, 12, 6, 20, Color("d8a93c"))
				p.poly([Vector2(x, 12), Vector2(x + 3, 4), Vector2(x + 6, 12)], Color("b8693a"))
		"essence":
			p.poly([Vector2(18, 2), Vector2(28, 20), Vector2(8, 20)], Color("7dffe2"))
			p.ell(18, 23, 10, 10, Color("35d9bd"))
			p.r(13, 19, 4, 6, Color("eafffa"))
		"voidglass":
			p.poly([Vector2(8, 32), Vector2(4, 14), Vector2(15, 2), Vector2(20, 30)], Color("8f5cf0"))
			p.poly([Vector2(18, 33), Vector2(16, 12), Vector2(26, 5), Vector2(32, 24)], Color("5a2fb0"))
			p.line(Vector2(9, 14), Vector2(15, 5), 2, Color("ecdcff"))
			p.line(Vector2(21, 13), Vector2(26, 8), 2, Color("ecdcff"))
		"heartstone":
			p.poly([Vector2(18, 34), Vector2(3, 16), Vector2(8, 5), Vector2(18, 10), Vector2(28, 5), Vector2(33, 16)], Color("d8304a"))
			p.poly([Vector2(18, 30), Vector2(12, 15), Vector2(18, 11), Vector2(24, 15)], Color("ff8ba0"))
			p.r(10, 9, 5, 3, Color("ffe6ea"))
		"relicware":
			p.ell(18, 21, 12, 12, Color("c89432"))
			p.ell(18, 21, 7, 7, Color("5a2fb0"))
			p.r(16, 17, 4, 5, Color("ecdcff"))
			p.line(Vector2(9, 11), Vector2(18, 2), 2, Color("f0cf7a"))
			p.line(Vector2(27, 11), Vector2(18, 2), 2, Color("f0cf7a"))
		"tonic":
			p.box(11, 13, 14, 20, Color("2f9f86"))
			p.box(15, 5, 6, 9, Color("8fb8b8"))
			p.r(14, 2, 8, 4, Color("8a5a34"))
			p.r(13, 19, 10, 6, Color("e8f4e0"))
		"k_coil":                                # 6.1: the items of the Engineer, the Medic and the Mage
			for y in [8, 14, 20, 26]:
				p.line(Vector2(7, y + 3), Vector2(29, y - 1), 4, Color("d07a3a"))
			p.line(Vector2(18, 2), Vector2(18, 34), 3, Color("8b9098"))
		"k_battery":
			p.box(9, 8, 18, 25, Color("3c4a2a"))
			p.r(14, 3, 8, 6, Color("aab2bd"))
			p.poly([Vector2(20, 11), Vector2(12, 21), Vector2(17, 21), Vector2(15, 30), Vector2(24, 19), Vector2(19, 19)], Color("cdf25a"))
		"k_apron":
			p.poly([Vector2(12, 4), Vector2(24, 4), Vector2(26, 13), Vector2(31, 15), Vector2(29, 33), Vector2(7, 33), Vector2(5, 15), Vector2(10, 13)], Color("8a5a34"))
			p.box(12, 19, 12, 8, Color("a8743f"))
		"k_gauze":
			p.cyl(7, 9, 20, 20, Color("e8e4da"))
			p.r(15, 13, 5, 13, Color("d8304a"))
			p.r(11, 17, 13, 5, Color("d8304a"))
			p.poly([Vector2(26, 22), Vector2(34, 26), Vector2(33, 32), Vector2(24, 29)], Color("cfcabd"))
		"k_salts":
			p.box(11, 14, 14, 19, Color("3f9a74"))
			p.box(14, 6, 8, 9, Color("8fd8b8"))
			p.r(13, 3, 10, 4, Color("e8e4da"))
			p.r(13, 20, 10, 7, Color("e8e4da"))
		"k_scrubs":
			p.poly([Vector2(11, 5), Vector2(18, 12), Vector2(25, 5), Vector2(34, 12), Vector2(30, 19), Vector2(27, 17), Vector2(27, 33), Vector2(9, 33), Vector2(9, 17), Vector2(6, 19), Vector2(2, 12)], Color("4fae88"))
		"k_prism":
			p.poly([Vector2(18, 3), Vector2(33, 30), Vector2(3, 30)], Color("b9d8ff"))
			p.poly([Vector2(18, 3), Vector2(20, 30), Vector2(3, 30)], Color("e8f3ff"))
			p.line(Vector2(18, 14), Vector2(31, 28), 2, Color("ffffff"))
		"k_vial":
			p.ell(18, 24, 9, 10, Color("7f9dff"))
			p.box(15, 5, 6, 13, Color("c3cedd"))
			p.r(13, 2, 10, 4, Color("8a5a34"))
			p.r(13, 21, 3, 6, Color("e8f3ff"))
		"k_rime":
			p.poly([Vector2(6, 24), Vector2(12, 8), Vector2(25, 5), Vector2(32, 18), Vector2(27, 32), Vector2(11, 33)], Color("8fb2d6"))
			p.poly([Vector2(12, 8), Vector2(25, 5), Vector2(21, 19)], Color("e8f3ff"))
			p.poly([Vector2(6, 24), Vector2(12, 8), Vector2(21, 19), Vector2(11, 33)], Color("b9d8ff"))
		"golem":
			p.ell(18, 18, 14, 14, Color("3a4356"))
			p.ell(18, 18, 8, 8, VIOLET)
			p.ell(18, 18, 3, 3, Color("ffe6ff"))
		_:
			p.box(6, 6, 24, 24, VIOLET)
	return p.done()


static func _spell(k: String) -> Image:
	var p := Px.new(40, 40, 90)
	p.box(1, 1, 38, 38, Color("121827"))
	match k:
		"bolt":
			p.poly([Vector2(5, 32), Vector2(16, 12), Vector2(34, 6), Vector2(28, 24)], HOT)
			p.ell(27, 13, 7, 7, Color("ffe08a"))
		"frost":
			for a in 6:
				var v := Vector2.from_angle(a * TAU / 6)
				p.line(Vector2(20, 20), Vector2(20, 20) + v * 15, 3, Color("9fe8ff"))
				p.line(Vector2(20, 20) + v * 9, Vector2(20, 20) + v.rotated(0.5) * 14, 2, Color("e9fbff"))
		"chain":
			p.poly([Vector2(23, 4), Vector2(9, 22), Vector2(19, 22), Vector2(14, 36), Vector2(31, 16), Vector2(21, 16)], Color("c9a2ff"))
		_:
			p.r(16, 7, 8, 26, Color("4dffa6"))
			p.r(7, 16, 26, 8, Color("4dffa6"))
	return p.done()


static func _gear(k: String) -> Image:
	var p := Px.new(48, 48, 95)
	match k:
		"pipe":
			p.line(Vector2(9, 40), Vector2(37, 11), 6, Color("7a8aa6"))
			p.line(Vector2(33, 8), Vector2(41, 16), 7, Color("9aacc9"))
		"sabre":
			p.line(Vector2(12, 37), Vector2(40, 7), 5, Color("dcebff"))
			p.line(Vector2(9, 29), Vector2(20, 40), 4, AMBER)
			p.line(Vector2(6, 43), Vector2(12, 37), 5, Color("4a2436"))
		"hammer":
			p.line(Vector2(8, 42), Vector2(30, 18), 5, Color("5a6b88"))
			p.poly([Vector2(20, 12), Vector2(32, 2), Vector2(46, 18), Vector2(34, 28)], Color("8ba3c4"))
			p.line(Vector2(24, 13), Vector2(35, 25), 3, HOT)
		"edge":
			p.poly([Vector2(12, 40), Vector2(18, 20), Vector2(43, 3), Vector2(30, 28)], Color("7d3fd0"))
			p.line(Vector2(15, 36), Vector2(40, 6), 3, Color("f3c6ff"))
			p.line(Vector2(5, 44), Vector2(13, 37), 5, Color("2b2145"))
		_:
			var c: Color = {"suit": Color("2a3650"), "vest": Color("39465c"), "plate": Color("5c4b8a")}.get(k, STEEL)
			p.poly([Vector2(8, 10), Vector2(18, 5), Vector2(30, 5), Vector2(40, 10), Vector2(38, 44), Vector2(10, 44)], c)
			p.poly([Vector2(18, 5), Vector2(30, 5), Vector2(24, 24)], Color("e9eef8"))
			p.poly([Vector2(23, 8), Vector2(26, 8), Vector2(27, 26), Vector2(24, 30), Vector2(21, 26)], RED)
			if k != "suit":
				p.r(11, 26, 9, 7, c.lightened(0.3))
				p.r(29, 26, 8, 7, c.lightened(0.2))
			if k == "plate":
				p.ell(24, 34, 5, 5, VIOLET)
	return p.done()


const GLYPHS := {"H": "101101111101101", "O": "111101101101111", "S": "111100111001111", "T": "111010010010010", "I": "111010010010111", "L": "100100100100111",
	"E": "111100110100111", "A": "111101111101101", "K": "101110100110101", "V": "101101101101010", "R": "110101110101101"}


static func _title() -> Image:
	var p := Px.new(400, 128, 99)
	var rows := [["HOSTILE", 6, 8, 9, Color("dfe9fb")], ["TAKEOVER", 6, 68, 10, RED]]
	for r: Array in rows:
		var x: int = r[1]
		for ch: String in r[0]:
			var g: String = GLYPHS[ch]
			for i in 15:
				if g[i] == "1":
					var q := Vector2(x + (i % 3) * 14 - (i / 3) * 1.5 + 8, r[2] + (i / 3) * r[3])
					p.r(q.x, q.y, 14, r[3], (r[4] as Color).darkened(0.09 * (i / 3)))
			x += 48
	return p.done()
