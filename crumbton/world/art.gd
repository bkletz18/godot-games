class_name Art
extends RefCounted
## Placeholder pixel art, painted in code. Any PNG in assets/sprites with the right name
## replaces its placeholder: see assets/sprites/README.md for the names and sizes.

const SPRITE_FOLDER := "res://assets/sprites/"

const INK := Color("33272e")
const CREAM := Color("f7e8c9")
const BRICK := Color("b5533c")
const HONEY := Color("e6a83c")
const MINT := Color("8fd0b5")
const WOOD := Color("9a6a43")
const WOOD_DARK := Color("74492f")
const GLASS := Color("8cc6d6")
const LIT := Color("ffd98a")

const PEOPLE: Array[Array] = [
	# hair, shirt, trousers, skin
	["5b3426", "3f8f86", "3a4660", "f0c49a"], ["2c2430", "d9694f", "4a4f5c", "a86f4b"],
	["d99a3d", "6d7fc0", "5a4334", "f5d0ab"], ["7a3b2c", "e3b448", "38485a", "e0a878"],
	["1f1c22", "8c5fa8", "6b6f7a", "7b4e36"], ["a9a29a", "5f9460", "4b3b33", "efc7a2"],
]


static func canvas(w: int, h: int) -> Image:
	return Image.create_empty(w, h, false, Image.FORMAT_RGBA8)


static func box(im: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	im.fill_rect(Rect2i(x, y, w, h), c)


static func blob(im: Image, cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	for y in range(maxi(0, int(cy - ry)), mini(im.get_height(), int(cy + ry) + 1)):
		for x in range(maxi(0, int(cx - rx)), mini(im.get_width(), int(cx + rx) + 1)):
			if pow((x + 0.5 - cx) / rx, 2) + pow((y + 0.5 - cy) / ry, 2) <= 1.0:
				im.set_pixel(x, y, c)


static func outline(im: Image, c: Color = INK) -> void:
	var src := im.duplicate() as Image
	var w := im.get_width()
	var h := im.get_height()
	for y in h:
		for x in w:
			if src.get_pixel(x, y).a > 0.0:
				continue
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var p := Vector2i(x, y) + d
				if p.x >= 0 and p.y >= 0 and p.x < w and p.y < h and src.get_pixelv(p).a > 0.0:
					im.set_pixel(x, y, c)
					break


static func tex(im: Image, slot := "") -> ImageTexture:
	## Turns a drawing into a texture. If assets/sprites/<slot>.png exists, that is used instead,
	## at its own size unless it is far bigger than the drawing it replaces.
	var file := SPRITE_FOLDER + slot + ".png"
	if slot != "" and ResourceLoader.exists(file):
		var real := (load(file) as Texture2D).get_image()
		if real.is_compressed():
			real.decompress()
		real.convert(Image.FORMAT_RGBA8)
		im = _fit(real, im.get_size()) if real.get_height() > maxi(64, im.get_height() * 2) else real
	return ImageTexture.create_from_image(im)


static var _pictures := {}


static func picture(slot: String) -> Texture2D:
	## A finished sprite from assets/sprites. Shows a plain box if the file is missing.
	if not _pictures.has(slot):
		var im := canvas(32, 32)
		box(im, 2, 2, 28, 28, HONEY)
		outline(im)
		var file := SPRITE_FOLDER + slot + ".png"
		_pictures[slot] = load(file) if ResourceLoader.exists(file) else ImageTexture.create_from_image(im)
	return _pictures[slot]


static func building(p: Dictionary) -> Texture2D:
	## The picture for something placed in the town.
	var b: BuildingData = Catalog.BUILDINGS[p.id]
	var slot: String = b.sprite if b.sprite != "" else "b_" + str(p.id)
	if p.id == "home":
		slot += str(Game.eco.up.home)
	elif b.looks > 1:
		slot += str(int(p.look) % b.looks)
	return picture(slot)


static func _fit(real: Image, size: Vector2i) -> Image:
	var used := real.get_used_rect()
	if used.size.x == 0:
		return real
	real = real.get_region(used)
	var ratio := minf(float(size.x) / used.size.x, float(size.y) / used.size.y)
	var fitted := Vector2i(maxi(1, roundi(used.size.x * ratio)), maxi(1, roundi(used.size.y * ratio)))
	real.resize(fitted.x, fitted.y, Image.INTERPOLATE_NEAREST)
	var out := canvas(size.x, size.y)
	# centred, standing on the bottom edge
	out.blit_rect(real, Rect2i(Vector2i.ZERO, fitted), Vector2i((size.x - fitted.x) / 2, size.y - fitted.y))
	return out


# ---------------------------------------------------------------- people

static func person(look: Array, extra := "", who := "") -> Dictionary:
	## Returns {"down": [idle, step, step], "up": ..., "left": ..., "right": ...}
	var out := {}
	var file := SPRITE_FOLDER + who + ".png"
	if who != "" and ResourceLoader.exists(file):
		return _cut_person(load(file))
	for dir: String in ["down", "up", "right", "left"]:
		var frames: Array[ImageTexture] = []
		for f in 3:
			var im := _person_frame(dir, f, look, extra)
			if dir == "left":
				im.flip_x()
			frames.append(tex(im))
		out[dir] = frames
	return out


static func _cut_person(sheet: Texture2D) -> Dictionary:
	## Three frames across (standing, step, step), four directions down.
	var size := Vector2(sheet.get_width() / 3, sheet.get_height() / 4)
	var out := {}
	for row in 4:
		var frames: Array[Texture2D] = []
		for col in 3:
			var part := AtlasTexture.new()
			part.atlas = sheet
			part.region = Rect2(Vector2(col, row) * size, size)
			frames.append(part)
		out[["down", "up", "right", "left"][row]] = frames
	return out


static func _person_frame(dir: String, f: int, look: Array, extra: String) -> Image:
	var hair := Color(look[0])
	var shirt := Color(look[1])
	var legs := Color(look[2])
	var skin := Color(look[3])
	var im := canvas(18, 25)
	var side := dir == "right" or dir == "left"
	var b := 1 if f > 0 else 0               # bob while walking
	# legs
	var l := 1 if f == 1 else 0
	var r := 1 if f == 2 else 0
	if side:
		box(im, 7 - l * 2 + r, 19, 3, 4, legs.darkened(0.15))
		box(im, 9 + l - r * 2, 19, 3, 4, legs)
	else:
		box(im, 6, 19, 3, 4 - l, legs)
		box(im, 10, 19, 3, 4 - r, legs.darkened(0.1))
	# body
	box(im, 5, 13 + b, 8 if side else 9, 7, shirt)
	box(im, 5, 18 + b, 8 if side else 9, 1, shirt.darkened(0.2))
	if side:
		box(im, 8, 14 + b, 3, 4, shirt.darkened(0.18))
		box(im, 8, 18 + b, 3, 1, skin)
	else:
		box(im, 4, 14 + b, 2, 4, shirt.darkened(0.18))
		box(im, 13, 14 + b, 2, 4, shirt.darkened(0.18))
		box(im, 4, 18 + b, 2, 1, skin)
		box(im, 13, 18 + b, 2, 1, skin)
	# head
	box(im, 4, 4 + b, 11, 9, skin)
	box(im, 5, 3 + b, 9, 11, skin)
	match dir:
		"down":
			box(im, 4, 2 + b, 11, 4, hair)
			box(im, 5, 1 + b, 9, 2, hair)
			box(im, 3, 4 + b, 2, 5, hair)
			box(im, 14, 4 + b, 2, 5, hair)
			box(im, 7, 8 + b, 1, 2, INK)
			box(im, 11, 8 + b, 1, 2, INK)
			box(im, 6, 11 + b, 1, 1, skin.darkened(0.12))
			box(im, 12, 11 + b, 1, 1, skin.darkened(0.12))
		"up":
			box(im, 4, 2 + b, 11, 9, hair)
			box(im, 5, 1 + b, 9, 11, hair)
		_:
			box(im, 4, 2 + b, 10, 4, hair)
			box(im, 5, 1 + b, 8, 2, hair)
			box(im, 3, 4 + b, 5, 7, hair)
			box(im, 12, 8 + b, 1, 2, INK)
	match extra:
		"straw":
			box(im, 2, 4 + b, 15, 2, HONEY)
			box(im, 5, 1 + b, 9, 3, HONEY.lightened(0.15))
			box(im, 5, 3 + b, 9, 1, BRICK)
		"chef":
			box(im, 5, 0, 9, 4 + b, Color.WHITE)
			if dir == "down":
				box(im, 6, 14 + b, 7, 6, CREAM)
		"pack":
			if dir == "up":
				box(im, 5, 13 + b, 9, 7, HONEY.darkened(0.12))
				box(im, 6, 16 + b, 7, 1, WOOD_DARK)
			elif side:
				box(im, 3, 13 + b, 3, 6, HONEY.darkened(0.12))
			else:
				box(im, 6, 13 + b, 1, 5, WOOD)
				box(im, 12, 13 + b, 1, 5, WOOD)
	outline(im)
	return im


# ---------------------------------------------------------------- plants and props

static func wheat(stage: int, sway: int) -> ImageTexture:
	var im := canvas(18, 24)
	var green := Color("7fae45")
	var gold := Color("edbd4a")
	for i in 4:
		var x := 3 + i * 4
		var h: int = [3, 8, 13, 15][stage] - (i % 2) * 2
		var c: Color = green if stage < 2 else (green.lerp(gold, 0.5) if stage == 2 else gold.darkened(0.12))
		var lean := sway if stage > 1 else 0
		box(im, x, 23 - h / 2, 1, h / 2, c.darkened(0.2))
		box(im, x + lean, 23 - h, 1, h - h / 2, c)
		if stage >= 2:
			box(im, x - 1 + lean, 22 - h, 3, 5, gold if stage == 3 else c)
			box(im, x + lean, 20 - h, 1, 2, gold.lightened(0.3) if stage == 3 else c)
			box(im, x + 1 + lean, 23 - h, 1, 4, c.darkened(0.22))
		elif stage == 1:
			box(im, x - 1, 20 - h / 2, 1, 2, c.lightened(0.15))
			box(im, x + 1, 18 - h / 2, 1, 2, c.lightened(0.15))
	return tex(im, "wheat_%d" % stage)


static func crop(good: String, stage: int, sway: int) -> ImageTexture:
	if good == "wheat":
		return wheat(stage, sway)
	var im := canvas(18, 18)
	var ripe: Color = Catalog.GOODS[good].color
	blob(im, 9, 12, 3.0 + stage * 1.8, 2.5 + stage, Color("4d7f3c"))
	if stage == 3:
		blob(im, 9, 12, 4, 3.5, ripe)
	return tex(im, "%s_%d" % [good, stage])


static func soil() -> ImageTexture:
	var im := canvas(18, 22)
	box(im, 1, 1, 16, 20, Color("77503a"))
	box(im, 2, 0, 14, 22, Color("77503a"))
	for x in [3, 8, 13]:
		box(im, x, 2, 2, 18, Color("8a6046"))
		box(im, x + 2, 2, 1, 18, Color("64412f"))
	for p: Vector2i in [Vector2i(4, 5), Vector2i(9, 12), Vector2i(14, 7), Vector2i(3, 16), Vector2i(12, 17)]:
		box(im, p.x, p.y, 2, 1, Color("a0745a"))
	return tex(im, "soil")


static func tree(kind: int) -> ImageTexture:
	var base: Color = [Color("c9632f"), Color("dc9632"), Color("5f8b45"), Color("a8452f")][kind % 4]
	var im := canvas(42, 54)
	box(im, 18, 36, 6, 16, WOOD_DARK)
	box(im, 19, 36, 2, 16, WOOD)
	blob(im, 21, 24, 18, 16, base.darkened(0.25))
	blob(im, 13, 22, 11, 11, base)
	blob(im, 29, 22, 11, 11, base)
	blob(im, 21, 14, 14, 12, base)
	blob(im, 16, 11, 8, 6, base.lightened(0.18))
	blob(im, 30, 18, 5, 4, base.lightened(0.12))
	var rng := RandomNumberGenerator.new()
	rng.seed = kind + 5
	for i in 40:
		var p := Vector2i(rng.randi_range(4, 37), rng.randi_range(4, 36))
		if im.get_pixelv(p).a > 0.0:
			box(im, p.x, p.y, 2, 1, base.lightened(0.28) if i % 2 else base.darkened(0.2))
	outline(im)
	return tex(im, "tree_%d" % (kind % 4))


static func lamp() -> ImageTexture:
	var im := canvas(12, 38)
	box(im, 5, 8, 2, 28, Color("4a5560"))
	box(im, 3, 34, 6, 3, Color("4a5560"))
	box(im, 2, 3, 8, 5, CREAM)
	box(im, 2, 1, 8, 2, Color("4a5560"))
	outline(im)
	return tex(im, "lamp")


static func good_icon(g: String, big := false) -> ImageTexture:
	## "big" is the sharper version used in the menus.
	var im := canvas(14, 14)
	match g:
		"wheat":
			for i in 3:
				box(im, 3 + i * 3, 3 + (i % 2) * -1, 2, 6, HONEY.lightened(0.15))
				box(im, 4 + i * 2, 8, 1, 4, HONEY.darkened(0.25))
			box(im, 4, 9, 6, 1, BRICK)
		"bread":
			blob(im, 7, 8, 6, 4.2, Color("cf8339"))
			blob(im, 7, 7, 5, 3, Color("e6a457"))
			for x in [4, 7, 10]:
				box(im, x, 5, 1, 3, CREAM)
		"cake":
			box(im, 2, 6, 10, 6, Color("f3d9a6"))
			box(im, 2, 9, 10, 1, Color("d9607a"))
			box(im, 2, 5, 10, 2, Color("ef8fa4"))
			box(im, 4, 7, 1, 1, Color("ef8fa4"))
			box(im, 9, 7, 1, 1, Color("ef8fa4"))
			box(im, 6, 3, 2, 2, Color("c9303f"))
	if not g in ["wheat", "bread", "cake"]:
		blob(im, 7, 7, 5, 5, Catalog.GOODS[g].color)
	outline(im)
	return tex(im, ("icon_big_" if big else "icon_") + g)


static func item_icon(id: String) -> ImageTexture:
	var im := canvas(34, 34)
	blob(im, 17, 17, 14, 14, HONEY)
	outline(im)
	return tex(im, "item_" + id)


static func sparkle() -> ImageTexture:
	var im := canvas(13, 13)
	box(im, 6, 0, 1, 13, CREAM)
	box(im, 0, 6, 13, 1, CREAM)
	box(im, 5, 4, 3, 5, LIT)
	box(im, 4, 5, 5, 3, LIT)
	box(im, 6, 6, 1, 1, Color.WHITE)
	return tex(im, "sparkle")


static func bubble() -> ImageTexture:
	var im := canvas(25, 28)
	box(im, 3, 1, 19, 21, CREAM)
	box(im, 1, 3, 23, 17, CREAM)
	box(im, 10, 21, 5, 2, CREAM)
	box(im, 11, 23, 3, 2, CREAM)
	outline(im)
	return tex(im, "bubble")


static func store_front() -> ImageTexture:
	return tex(bakery_front(1, false).get_image(), "store")


static func crate(slot := "crate") -> ImageTexture:
	var im := canvas(26, 22)
	box(im, 1, 7, 24, 14, WOOD)
	for y in [10, 14, 18]:
		box(im, 1, y, 24, 1, WOOD_DARK)
	box(im, 1, 7, 3, 14, WOOD.lightened(0.15))
	box(im, 22, 7, 3, 14, WOOD.lightened(0.15))
	box(im, 3, 4, 20, 4, WOOD_DARK)
	outline(im)
	return tex(im, slot)


# ---------------------------------------------------------------- buildings

static func _roof(im: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	box(im, x, y, w, h, c)
	for row in range(0, h, 5):
		box(im, x, y + row + 4, w, 1, c.darkened(0.2))
		for col in range((row / 5 % 2) * 4, w, 8):
			box(im, x + col, y + row, 1, 4, c.darkened(0.12))
	box(im, x, y, w, 2, c.lightened(0.2))


static func _window(im: Image, x: int, y: int, w: int, h: int) -> void:
	box(im, x - 1, y - 1, w + 2, h + 2, CREAM)
	box(im, x, y, w, h, GLASS)
	box(im, x, y, w, 2, GLASS.darkened(0.2))
	box(im, x + 1, y + 2, 2, h - 3, GLASS.lightened(0.4))
	box(im, x + w / 2, y, 1, h, CREAM)


static func house(kind: int) -> ImageTexture:
	var wall: Color = [Color("e9d3a7"), Color("a9c9bd"), Color("d99a7c"), Color("c8cfd8"), Color("e6c06b")][kind % 5]
	var roof: Color = [BRICK, Color("54616e"), Color("6f4a3a"), Color("3f7a70")][kind % 4]
	var im := canvas(66, 70)
	box(im, 5, 34, 56, 34, wall)
	for y in range(38, 68, 5):
		box(im, 5, y, 56, 1, wall.darkened(0.08))
	_roof(im, 1, 8, 64, 28, roof)
	box(im, 46, 1, 7, 12, BRICK.darkened(0.15))
	box(im, 27, 46, 12, 22, WOOD_DARK)
	box(im, 28, 47, 10, 21, [MINT, HONEY, BRICK][kind % 3])
	box(im, 36, 57, 1, 2, INK)
	_window(im, 10, 44, 11, 11)
	_window(im, 45, 44, 11, 11)
	box(im, 9, 56, 13, 3, Color("5f8b45"))
	box(im, 44, 56, 13, 3, Color("5f8b45"))
	for x in [11, 15, 19, 46, 50, 54]:
		box(im, x, 56, 1, 1, Color("ef8fa4"))
	outline(im)
	return tex(im, "house_%d" % kind)


static func barn(auto_level: int, solar: bool) -> ImageTexture:
	var im := canvas(98, 92)
	var red := Color("a8432f")
	box(im, 5, 44, 88, 46, red)
	for x in range(5, 93, 6):
		box(im, x, 44, 1, 46, red.darkened(0.18))
	_roof(im, 1, 8, 96, 38, Color("6b4a3d") if auto_level == 0 else Color("4d5b66"))
	box(im, 32, 56, 34, 34, CREAM)
	box(im, 34, 58, 30, 32, red.darkened(0.25))
	for i in 30:
		box(im, 34 + i, 58 + i, 2, 2, CREAM)
		box(im, 62 - i, 58 + i, 2, 2, CREAM)
	box(im, 42, 47, 14, 7, CREAM)
	box(im, 44, 48, 10, 5, INK)
	if auto_level == 0:            # patches, for the run-down look
		box(im, 12, 22, 12, 7, WOOD)
		box(im, 70, 14, 10, 6, WOOD)
	if solar:
		for i in 3:
			box(im, 10 + i * 27, 16, 23, 18, Color("24476b"))
			box(im, 10 + i * 27, 24, 23, 1, Color("6fa3c9"))
			box(im, 21 + i * 27, 16, 1, 18, Color("6fa3c9"))
			box(im, 11 + i * 27, 17, 5, 1, Color("bcdcec"))
	outline(im)
	return tex(im, "barn_%d" % auto_level + ("_solar" if solar else ""))


static func bakery_front(level: int, solar: bool) -> ImageTexture:
	## 168x138. Ground line at the bottom, door gap in the middle.
	var im := canvas(170, 140)
	var wall: Color = [Color("cdb48b"), Color("b9614a"), Color("a84f3e")][level]
	_roof(im, 2, 14, 166, 78, [Color("7d6a5a"), Color("54616e"), Color("3c4a57")][level])
	box(im, 5, 92, 160, 46, wall)
	if level == 0:
		for x in range(5, 165, 8):
			box(im, x, 92, 1, 46, wall.darkened(0.12))
		box(im, 30, 34, 22, 12, WOOD)
		box(im, 110, 56, 18, 10, WOOD)
	else:
		for y in range(92, 138, 4):
			box(im, 5, y, 160, 1, wall.darkened(0.14))
			for x in range(5 + (y / 4 % 2) * 4, 165, 8):
				box(im, x, y, 1, 4, wall.darkened(0.14))
	# chimney
	box(im, 126, 2, 14, 24, BRICK.darkened(0.1))
	box(im, 124, 2, 18, 4, BRICK.lightened(0.15))
	# door
	box(im, 73, 106, 24, 32, WOOD_DARK)
	box(im, 75, 108, 20, 30, [WOOD, Color("3f7a70"), Color("2f5d50")][level])
	box(im, 78, 111, 14, 13, GLASS)
	box(im, 91, 126, 2, 3, HONEY)
	# windows
	if level == 2:
		_window(im, 14, 108, 48, 22)
		_window(im, 108, 108, 48, 22)
		for i in 4:
			blob(im, 21 + i * 11, 127, 4, 3, Color("cf8339"))
			box(im, 112 + i * 11, 124, 6, 5, Color("ef8fa4"))
	else:
		_window(im, 24, 110, 28, 16)
		_window(im, 118, 110, 28, 16)
	if level > 0:                  # striped awnings
		for side in [10, 104]:
			for i in 7:
				box(im, side + i * 8, 97, 8, 9, CREAM if i % 2 else [MINT, MINT, Color("d9604a")][level])
				box(im, side + i * 8, 105, 8, 2, (CREAM if i % 2 else MINT).darkened(0.2))
	# sign with a loaf on it
	var sx := 60
	box(im, sx, 76, 50, 20, WOOD if level == 0 else CREAM)
	box(im, sx + 2, 78, 46, 16, WOOD_DARK if level == 0 else (INK if level == 2 else Color("3f7a70")))
	blob(im, 85, 86, 13, 6, Color("cf8339") if level < 2 else Color("ffb04d"))
	blob(im, 85, 84, 11, 4, Color("e6a457") if level < 2 else Color("ffd98a"))
	for x in [79, 85, 91]:
		box(im, x, 81, 1, 5, CREAM)
	if solar:
		for i in 2:
			box(im, 14 + i * 34, 30, 30, 26, Color("24476b"))
			box(im, 14 + i * 34, 42, 30, 1, Color("6fa3c9"))
			box(im, 28 + i * 34, 30, 1, 26, Color("6fa3c9"))
			box(im, 16 + i * 34, 32, 6, 1, Color("bcdcec"))
	outline(im)
	return tex(im, "bakery_%d" % level + ("_solar" if solar else ""))


static func bakery_room() -> ImageTexture:
	## The floor and walls you see when you step inside.
	var im := canvas(126, 120)
	for y in range(32, 120, 11):
		for x in range(6, 120, 11):
			box(im, x, y, mini(11, 120 - x), mini(11, 120 - y), Color("e8d8b4") if (x / 11 + y / 11) % 2 else Color("d5bd92"))
	box(im, 6, 2, 114, 34, Color("efe3c6"))
	box(im, 6, 26, 114, 10, Color("8fbfae"))
	box(im, 6, 25, 114, 1, Color("6d9d8d"))
	box(im, 0, 0, 6, 120, BRICK)
	box(im, 120, 0, 6, 120, BRICK)
	return tex(im, "bakery_room")


static func low_wall(w: int) -> ImageTexture:
	var im := canvas(w, 10)
	box(im, 0, 0, w, 4, CREAM)
	box(im, 0, 4, w, 6, BRICK)
	box(im, 0, 7, w, 1, BRICK.darkened(0.2))
	return tex(im)


static func oven(level: int, auto_level: int) -> ImageTexture:
	var im := canvas(50, 46)
	var c := BRICK if auto_level < 2 else Color("9fb0ba")
	var w := 32 + level * 6
	var x := 25 - w / 2
	box(im, x, 12, w, 33, c)
	if auto_level < 2:
		for y in range(12, 45, 4):
			box(im, x, y, w, 1, c.darkened(0.16))
	else:
		box(im, x + 3, 15, w - 6, 5, INK)
		box(im, x + 5, 16, 3, 3, MINT)
		box(im, x + 10, 17, 8, 1, MINT)
	box(im, x - 1, 9, w + 2, 4, c.lightened(0.2))
	box(im, 19, 1, 12, 9, c.darkened(0.12))
	blob(im, 25, 35, 11 + level * 2, 10, INK)
	box(im, x, 41, w, 4, c.darkened(0.25))
	outline(im)
	return tex(im, "oven_%d" % level + ("_smart" if auto_level >= 2 else ""))


static func oven_mouth(done: bool, level: int, smart: bool) -> ImageTexture:
	## The glow in the oven, or the finished bread. Drawn on top of the oven.
	var im := canvas(22, 14)
	blob(im, 11, 9, 10, 7, Color("f08a2c") if not done else Color("6b3a22"))
	blob(im, 11, 11, 7, 4, Color("ffd15c") if not done else Color("e6a457"))
	return tex(im, "%s_%d%s" % ["done" if done else "fire", level, "_smart" if smart else ""])


static func stall() -> ImageTexture:
	var im := canvas(98, 70)
	box(im, 7, 24, 4, 44, WOOD_DARK)
	box(im, 87, 24, 4, 44, WOOD_DARK)
	box(im, 5, 44, 88, 24, WOOD)
	box(im, 5, 44, 88, 4, WOOD.lightened(0.25))
	for x in range(5, 93, 11):
		box(im, x, 48, 1, 20, WOOD_DARK)
	for i in 12:
		var c := CREAM if i % 2 else Color("d9604a")
		box(im, 1 + i * 8, 6, 8, 18, c)
		blob(im, 5 + i * 8, 24, 4, 4, c)
		box(im, 1 + i * 8, 6, 8, 2, c.lightened(0.3))
	outline(im)
	return tex(im, "stall")


static func vehicle(kind: String) -> ImageTexture:
	## Faces right.
	var im := canvas(50, 32)
	var c := Color("3f8f86") if kind == "truck" else Color("f0ead9")
	if kind == "truck":
		box(im, 2, 13, 29, 12, WOOD)
		box(im, 2, 16, 29, 1, WOOD_DARK)
		box(im, 2, 20, 29, 1, WOOD_DARK)
		box(im, 31, 5, 13, 20, c)
		box(im, 44, 14, 4, 11, c)
		box(im, 35, 8, 9, 8, GLASS)
	else:
		box(im, 2, 3, 40, 22, c)
		box(im, 42, 12, 6, 13, c)
		box(im, 34, 7, 9, 8, GLASS)
		box(im, 2, 18, 46, 3, Color("d9604a"))
		blob(im, 17, 11, 9, 4.5, Color("cf8339"))
		blob(im, 17, 10, 7, 3, Color("e6a457"))
	box(im, 45, 18, 3, 3, LIT)
	box(im, 2, 24, 46, 2, c.darkened(0.35))
	for x in [11, 38]:
		blob(im, x, 26, 5, 5, INK)
		blob(im, x, 26, 2, 2, Color("aab4bb"))
	outline(im)
	return tex(im, kind)


static func drone() -> ImageTexture:
	var im := canvas(22, 14)
	box(im, 6, 5, 10, 5, CREAM)
	box(im, 9, 9, 4, 3, INK)
	box(im, 1, 3, 7, 1, Color("5b6a75"))
	box(im, 14, 3, 7, 1, Color("5b6a75"))
	box(im, 4, 4, 1, 2, INK)
	box(im, 17, 4, 1, 2, INK)
	outline(im)
	return tex(im, "drone")


static func bike() -> ImageTexture:
	var im := canvas(30, 20)
	for x in [6, 23]:
		blob(im, x, 14, 5, 5, INK)
		blob(im, x, 14, 3.4, 3.4, Color("c9d2d6"))
	box(im, 7, 10, 15, 2, Color("d9604a"))
	box(im, 10, 5, 2, 6, Color("d9604a"))
	box(im, 20, 3, 2, 9, Color("d9604a"))
	box(im, 8, 4, 6, 2, INK)
	box(im, 19, 2, 5, 2, INK)
	return tex(im, "bike")


static func fountain() -> ImageTexture:
	var im := canvas(60, 50)
	var stone := Color("b9b3a6")
	blob(im, 30, 36, 28, 12, stone.darkened(0.25))
	blob(im, 30, 33, 28, 12, stone)
	blob(im, 30, 32, 24, 9, Color("5fb0c4"))
	box(im, 27, 14, 6, 19, stone)
	blob(im, 30, 15, 11, 4, stone.lightened(0.15))
	blob(im, 30, 14, 9, 3, Color("8fd3e0"))
	outline(im)
	return tex(im, "fountain")


static func glow(size: int) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color.WHITE)
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.4, Color(1, 1, 1, 0.35))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = size
	t.height = size
	return t


# ---------------------------------------------------------------- the ground

static func ground(w: int, h: int) -> ImageTexture:
	var im := canvas(w, h)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var noise := FastNoiseLite.new()
	noise.seed = 3
	noise.frequency = 0.02
	# Patches of darker and lighter grass, drawn over the grass texture
	var greens: Array[Color] = [Color("4f7434", 0.2), Color(0, 0, 0, 0), Color("a3b95a", 0.16)]
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			var n := noise.get_noise_2d(x, y) + rng.randf_range(-0.09, 0.09)
			box(im, x, y, 2, 2, greens[0 if n < -0.12 else (1 if n < 0.16 else 2)])
	for i in 3200:
		var p := Vector2i(rng.randi_range(0, w - 3), rng.randi_range(0, h - 3))
		box(im, p.x, p.y, 1, 2, Color("66863f"))
		box(im, p.x + 2, p.y, 1, 2, Color("66863f"))
	for i in 900:                   # fallen leaves
		box(im, rng.randi_range(0, w - 3), rng.randi_range(0, h - 3), 2, 1,
			[Color("d98b35"), Color("c25a30"), Color("e3b448")][i % 3])
	# farmyard and driveway
	_dirt(im, rng, Rect2i(40, 128, 216, 168))
	_dirt(im, rng, Rect2i(224, 60, 40, 246))
	for i in 260:                   # wildflowers in the open land
		var p := Vector2i(rng.randi_range(8, w - 8), rng.randi_range(580, h - 10) if i % 3 else rng.randi_range(400, h - 10))
		if p.y < 580 and p.x < 1030:
			continue
		box(im, p.x, p.y, 2, 2, [Color("f3e6b8"), Color("e58a9a"), Color("e9c04c"), Color("b79ad6")][i % 4])
		box(im, p.x, p.y + 2, 1, 2, Color("4d7036"))
	# paving: market square and bakery path
	_cobbles(im, Rect2i(760, 176, 212, 130))
	_paving(im, rng, Rect2i(494, 286, 36, 20))
	_paving(im, rng, Rect2i(658, 286, 36, 20))
	# road
	_paving(im, rng, Rect2i(0, 306, w, 14))
	_paving(im, rng, Rect2i(0, 372, w, 14))
	box(im, 0, 320, w, 52, Color("565b66"))
	box(im, 0, 319, w, 2, Color("d8cdb5"))
	box(im, 0, 371, w, 2, Color("d8cdb5"))
	for i in 900:
		box(im, rng.randi_range(0, w - 2), rng.randi_range(322, 369), 2, 1,
			Color("5f6470") if i % 2 else Color("4e535d"))
	for x in range(4, w, 30):
		box(im, x, 345, 16, 2, Color("e3b448"))
	for y in range(324, 370, 8):    # crossings
		box(im, 548, y, 22, 4, Color("e9e2cf"))
		box(im, 796, y, 22, 4, Color("e9e2cf"))
	# pond
	blob(im, 690, 470, 58, 34, Color("c8b07a"))
	blob(im, 690, 470, 53, 30, Color("4f93a8"))
	blob(im, 684, 465, 40, 20, Color("5fa6b9"))
	for i in 9:
		box(im, 650 + i * 9, 455 + (i * 7) % 26, 7, 1, Color("a8d8e0"))
	return tex(im)


static func _dirt(im: Image, rng: RandomNumberGenerator, r: Rect2i) -> void:
	for y in range(r.position.y, r.end.y, 2):
		var a := rng.randi_range(0, 4)
		var b := rng.randi_range(0, 4)
		box(im, r.position.x + a, y, r.size.x - a - b, 2, Color("b98d5c"))
	for i in r.get_area() / 60:
		box(im, rng.randi_range(r.position.x + 5, r.end.x - 6), rng.randi_range(r.position.y, r.end.y - 2), 2, 1,
			Color("a87c4e") if i % 2 else Color("c79c6b"))


static func _cobbles(im: Image, r: Rect2i) -> void:
	var stone := picture("ground_cobble").get_image()
	if stone.is_compressed():
		stone.decompress()
	stone.convert(Image.FORMAT_RGBA8)
	stone.adjust_bcs(0.93, 1.0, 0.85)
	for y in range(r.position.y, r.end.y, stone.get_height()):
		for x in range(r.position.x, r.end.x, stone.get_width()):
			im.blit_rect(stone, Rect2i(0, 0, mini(stone.get_width(), r.end.x - x), mini(stone.get_height(), r.end.y - y)), Vector2i(x, y))


static func _paving(im: Image, rng: RandomNumberGenerator, r: Rect2i) -> void:
	box(im, r.position.x, r.position.y, r.size.x, r.size.y, Color("cdbf9f"))
	for y in range(r.position.y, r.end.y, 7):
		box(im, r.position.x, y, r.size.x, 1, Color("b5a685"))
		for x in range(r.position.x + ((y / 7) % 2) * 7, r.end.x - 1, 14):
			box(im, x, y, 1, mini(7, r.end.y - y), Color("b5a685"))
			if rng.randf() < 0.2 and x + 12 < r.end.x:
				box(im, x + 1, y + 1, 12, mini(6, r.end.y - y - 1), Color("d8ccb0"))
