class_name UiSkin
extends RefCounted
## One look for the fight and every menu, and it stays out of the way: near black, hairlines, pale words, and gold only on what is chosen or ready.
## No drawn frames and no ornaments. Teal is the player and never a menu colour.

const BG := Color("08080a")            # ink: the base of everything
const PANEL := Color(0.031, 0.031, 0.037, 0.94)      # what a menu stands on
const GOLD := Color("c8ab6e")          # what is chosen, and what is ready
const CELL := Color("131316")
const CELL_HI := Color("1f1f23")
const LINE := Color("3a3a3e")          # dark bronze: frame lines, rules, bar edges
const BRONZE := Color("8d8168")        # the line under a word you can press
const TAN := Color("b9a67c")           # the leaf in each corner
const TEXT := Color("d8d4ca")          # everything you read
const DIM := Color("98948b")           # second line, units, words not chosen
const BONE := Color("f0e9d8")          # names, money, what is chosen, what is good
const TEAL := BONE                     # the old name: nothing in a menu is teal any more
const YOU := Color("2ff3d6")           # the player. Only where something on screen IS you
const VIOLET := Color("b98cff")        # the Land, bosses
const AMBER := Color("d8b066")         # look here: hints and warnings that are not yet a "no"
const RED := Color("d9706c")           # can't, losses. Always with a word
const DEAD := Color("6f6c68")          # text on something you can't use now
const WAX := Color("7a2326")           # the one main button, ribbons
const BLOOD := Color("9c2c2f")         # the chosen slot, the small diamond, bosses
const TITLE_RED := Color("b5383a")     # the game's title only
const PAPER := Color("17171a")         # the company wrote this
const PAPER_INK := Color("e5dfd0")     # words on paper
const PAPER_RED := Color("dc9080")     # the one red line on paper
const HEALTH := Color("a3262b")
const STAMINA := Color("5c8a4c")
const MANA := Color("3f66b0")
## The map is the company's survey, and its colours are inks: each ore close to the ore itself but quiet enough to share one sheet.
## Violet is left to the Land, so oil is a dull plum.
const ORE := {"iron_ore": Color("b0522c"), "coal": Color("17120f"), "crystal": Color("8db4bb"), "oil": Color("5b4a5f")}
## What it is drawn on: the big map on paper, the small one in the corner on ink. tones run from ink to the lightest.
const SHEET := {
	"paper": {"tones": [Color("2a1a14"), Color("5c4030"), Color("93734f"), Color("a68a63"), Color("b99e77"), Color("cbb48d")],
		"c_soil": Color("8e5238"), "c_water": Color("2f4f66"), "c_ramp": Color("e3cfa6"), "c_burn": Color("6b4a35"), "flat_land": 0.8, "own_dark": 0.25},
	"ink": {"tones": [Color("0b0809"), Color("1a1415"), Color("2a2221"), Color("3a302d"), Color("4b3f3a"), Color("64544b")],
		"c_soil": Color("50301f"), "c_water": Color("2b434f"), "c_ramp": Color("d3bb98"), "c_burn": Color("54403a"), "flat_land": 0.6, "own_dark": 0.0}}
const FACE_CELLS := 40.0               # a portrait is this many big pixels across
const FACE_LO := 0.17
const FACE_HI := 0.42
const NAME_PX := 30                    # names are never drawn smaller than this
const ART := "res://assets/ui/"
## The drawn parts, made by test/ui_make.py: [corner, padding left, top, right, bottom, how far it reaches outside its box (thorns)]
const PARTS := {"frame": [48, 24, 18, 24, 24, 0], "box": [12, 14, 11, 14, 12, 0], "note": [12, 14, 9, 14, 9, 0], "slot": [10, 7, 7, 7, 7, 0], "slot_on": [10, 7, 7, 7, 7, 0], "slot_hot": [10, 7, 7, 7, 7, 0], "key": [6, 6, 0, 6, 2, 0],
	"wax": [12, 20, 7, 20, 8, 0], "wax_hi": [12, 20, 7, 20, 8, 0], "wax_off": [12, 20, 7, 20, 8, 0], "btn": [12, 12, 4, 12, 4, 0], "btn_hi": [12, 12, 4, 12, 4, 0], "btn_on": [12, 12, 4, 12, 4, 0], "paper": [32, 26, 20, 26, 22, 0]}
## How each box looks: [colour at its top, at its bottom, its hairline]. Gold means chosen.
const LOOKS := {"frame": [Color(0.043, 0.043, 0.05, 0.95), Color(0.024, 0.024, 0.028, 0.95), Color(1, 1, 1, 0.09)],
	"box": [Color(1, 1, 1, 0.035), Color(1, 1, 1, 0.02), Color(1, 1, 1, 0.075)],
	"note": [Color(0.03, 0.03, 0.035, 0.9), Color(0.03, 0.03, 0.035, 0.9), Color.TRANSPARENT],
	"paper": [Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.025), Color(0.78, 0.67, 0.43, 0.3)],
	"slot": [Color(0, 0, 0, 0.5), Color(0, 0, 0, 0.5), Color(1, 1, 1, 0.15)],
	"slot_hot": [Color(0.16, 0.15, 0.13, 0.7), Color(0.06, 0.06, 0.06, 0.7), Color(1, 1, 1, 0.4)],
	"slot_on": [Color(0.1, 0.09, 0.07, 0.8), Color(0.27, 0.225, 0.14, 0.8), Color(0.78, 0.67, 0.43, 0.9)],
	"key": [Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.2)],
	"btn": [Color(1, 1, 1, 0.055), Color(1, 1, 1, 0.035), Color(1, 1, 1, 0.12)],
	"btn_hi": [Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.4)],
	"btn_on": [Color(0.78, 0.67, 0.43, 0.16), Color(0.78, 0.67, 0.43, 0.26), Color(0.78, 0.67, 0.43, 0.8)],
	"wax": [Color("d9c491"), Color("bfa367"), Color.TRANSPARENT],
	"wax_hi": [Color("f0dfb4"), Color("d8bd82"), Color.TRANSPARENT],
	"wax_off": [Color(1, 1, 1, 0.02), Color(1, 1, 1, 0.02), Color(1, 1, 1, 0.07)]}
const SIZE := 14                       # normal text

static var _fonts := {}
static var _icons := {}
static var _theme: Theme
static var _art: Variant = null
static var _parts := {}
static var _ui_tex := {}


## "" is for sentences, "b" for buttons, prices and names of things, "t" for big figures, "n" is the tall serif for names (never small, never a sentence).
static func font(which := "") -> Font:
	if _fonts.has(which):
		return _fonts[which]
	var f: Font = ThemeDB.fallback_font
	if which == "n":
		if ResourceLoader.exists("res://ui/fonts/CormorantGaramond.ttf"):
			var nv := FontVariation.new()
			nv.base_font = load("res://ui/fonts/CormorantGaramond.ttf")
			nv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600}
			f = nv
	elif ResourceLoader.exists("res://ui/fonts/SourceSans3.ttf"):
		var ts := TextServerManager.get_primary_interface()
		var v := FontVariation.new()
		v.base_font = load("res://ui/fonts/SourceSans3.ttf")
		v.variation_opentype = {ts.name_to_tag("wght"): {"": 400, "b": 600, "t": 600}[which]}
		v.opentype_features = {ts.name_to_tag("lnum"): 1, ts.name_to_tag("tnum"): 1}
		f = v
	_fonts[which] = f
	return f


## A picture from assets/ui, kept loaded.
static func part(file: String) -> Texture2D:
	if not _ui_tex.has(file):
		_ui_tex[file] = load(ART + file + ".png") if ResourceLoader.exists(ART + file + ".png") else null
	return _ui_tex[file]


## A flat box with a hairline round it.
class Plain extends StyleBox:
	@export var kind := ""                # exported, so that duplicate() takes them along
	@export var tint := Color.WHITE
	@export var open := false             # only its edge
	@export var edge := Color.TRANSPARENT # a note: a line in its own colour down the left side

	func _draw(to: RID, r: Rect2) -> void:
		if not r.has_area():
			return
		var k: Array = LOOKS[kind]
		var a := r.position
		var b := r.end
		if not open:
			var top: Color = k[0] * tint
			var low: Color = k[1] * tint
			RenderingServer.canvas_item_add_polygon(to, PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]), PackedColorArray([top, top, low, low]))
		var line: Color = k[2] * tint
		if line.a > 0.0:
			for q: Rect2 in [Rect2(a, Vector2(r.size.x, 1)), Rect2(a.x, b.y - 1, r.size.x, 1), Rect2(a.x, a.y + 1, 1, r.size.y - 2), Rect2(b.x - 1, a.y + 1, 1, r.size.y - 2)]:
				RenderingServer.canvas_item_add_rect(to, q, line)
		if edge.a > 0.0:
			RenderingServer.canvas_item_add_rect(to, Rect2(a, Vector2(2, r.size.y)), edge)


## One of the boxes: "frame" for a window, "box" for a small one, "paper" for a letter, "wax" for the main button, "slot" for a picture.
## Each call gives a fresh copy, so one caller's padding never moves another's.
static func art(kind: String, pad_x := -1, pad_y := -1) -> StyleBox:
	var k: Array = PARTS[kind]
	var f := Plain.new()
	f.kind = kind
	f.content_margin_left = k[1] if pad_x < 0 else pad_x
	f.content_margin_right = k[3] if pad_x < 0 else pad_x
	f.content_margin_top = k[2] if pad_y < 0 else pad_y
	f.content_margin_bottom = k[4] if pad_y < 0 else pad_y
	return f


## The same boxes for code that draws by hand.
static func draw_art(c: CanvasItem, r: Rect2, kind: String, tint := Color.WHITE) -> void:
	if not _parts.has(kind):
		_parts[kind] = art(kind)
	var f: Plain = _parts[kind]
	f.tint = tint
	c.draw_style_box(f, r)
	f.tint = Color.WHITE


## The same box with a line in a colour of its own: a warning, a note, a player's card.
static func note(col: Color, pad_x := -1, pad_y := -1) -> StyleBox:
	var f: Plain = art("note", pad_x, pad_y)
	f.edge = col
	return f


const FINE := 3.0                     # the fine parts have 3 px for every pixel of the 1280 x 720 screen
static var _fine_tex := {}


## A picture rendered by test/ui_forge.py, drawn smooth whatever draws it.
static func fine(file: String) -> Texture2D:
	if not _fine_tex.has(file):
		var path := ART + "fine/" + file + ".png"
		var out: CanvasTexture = null
		if ResourceLoader.exists(path):
			var img: Image = (load(path) as Texture2D).get_image()
			if img.is_compressed():
				img.decompress()
			img.generate_mipmaps()
			out = CanvasTexture.new()
			out.diffuse_texture = ImageTexture.create_from_image(img)
			out.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_fine_tex[file] = out
	return _fine_tex[file]


## A bar: a thin dark line with what is in it, and a hairline round it. v and ghost are 0 to 1; ghost is what was there a moment ago.
static func tube(c: CanvasItem, r: Rect2, v: float, col: Color, ghost := -1.0, alpha := 1.0) -> void:
	r = Rect2(r.position.round(), r.size.round())
	c.draw_rect(r.grow(1), Color(0, 0, 0, 0.62 * alpha))
	if ghost > v:
		c.draw_rect(Rect2(r.position, Vector2(roundf(r.size.x * clampf(ghost, 0.0, 1.0)), r.size.y)), Color(Color("c9a45c"), alpha))
	pour(c, r, v, col, alpha)
	c.draw_rect(r.grow(1.5), Color(Color("d6cdb8"), 0.34 * alpha), false, 1.0)


## What fills a bar: its colour, a little lighter at the top.
static func pour(c: CanvasItem, r: Rect2, v: float, col: Color, alpha := 1.0) -> void:
	var w := roundf(r.size.x * clampf(v, 0.0, 1.0))
	if w <= 0.0:
		return
	var a := Color(col.lightened(0.14), alpha)
	var b := Color(col.darkened(0.14), alpha)
	var p := r.position
	c.draw_polygon(PackedVector2Array([p, p + Vector2(w, 0), p + Vector2(w, r.size.y), p + Vector2(0, r.size.y)]), PackedColorArray([a, a, b, b]))


## A bar by name, for older callers: kind is "health", "stamina", "mana" or "bone".
static func bar(c: CanvasItem, r: Rect2, part_: float, kind: String, alpha := 1.0) -> void:
	tube(c, r, part_, {"health": HEALTH, "stamina": STAMINA, "mana": MANA}.get(kind, BONE), -1.0, alpha)


## Dark behind words that stand over the world: solid in the middle, gone at both ends, with a thin line above and below.
static func band(c: CanvasItem, r: Rect2, alpha := 0.8, line := BRONZE) -> void:
	var no := Color(BG, 0.0)
	var yes := Color(BG, alpha)
	var x := [r.position.x, r.position.x + r.size.x * 0.28, r.position.x + r.size.x * 0.72, r.end.x]
	for i in 3:
		var a: Color = no if i == 0 else yes
		var b: Color = no if i == 2 else yes
		c.draw_polygon(PackedVector2Array([Vector2(x[i], r.position.y), Vector2(x[i + 1], r.position.y), Vector2(x[i + 1], r.end.y), Vector2(x[i], r.end.y)]), PackedColorArray([a, b, b, a]))
	if line.a > 0.0:
		for y: float in [r.position.y, r.end.y]:
			fade_line(c, Vector2(r.position.x, y), r.size.x, line, false)


## A line that thins out to both sides, thickest in its middle or where at says (0..1).
static func fade_line(c: CanvasItem, from: Vector2, w: float, col := BRONZE, _gem := true, at := 0.5) -> void:
	var m := from + Vector2(w * at, 0)
	var no := Color(col, 0.0)
	c.draw_polygon(PackedVector2Array([from, m + Vector2(0, -1), m + Vector2(0, 1)]), PackedColorArray([no, col, col]))
	c.draw_polygon(PackedVector2Array([from + Vector2(w, 0), m + Vector2(0, 1), m + Vector2(0, -1)]), PackedColorArray([no, col, col]))


## Ink, blood and bone only (ui/tone.gdshader). cells above 0 also cuts the picture into that many big pixels across.
## A fresh material on every call: each picture has its own thresholds.
static func tone(lo := 0.2, hi := 0.46, cells := 0.0, dots := 0.5) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://ui/tone.gdshader")
	m.set_shader_parameter("lo", lo)
	m.set_shader_parameter("hi", hi)
	m.set_shader_parameter("cells", cells)
	m.set_shader_parameter("dots", dots)
	return m


## The small red diamond that says "this one is chosen".
static func diamond(c: CanvasItem, at: Vector2, r := 5.0, col := BLOOD) -> void:
	c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)]), col)


## The box of the prompt over the world ("E   Headquarters", "5   Man the cannon"): the blood red plate, with room round the words.
static func prompt_box() -> StyleBox:
	return art("btn_on", 20, 8)


static func box(bg: Color, line := Color.TRANSPARENT, pad_x := 8, pad_y := 4, w := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = line
	s.set_border_width_all(w if line.a > 0.0 else 0)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


## Nothing is rounded or cut any more: frames are straight. Kept so old callers still work.
static func cut(s: StyleBoxFlat, _n: int) -> StyleBoxFlat:
	return s


## A plate for code that draws by hand: corners cut off, a line round it, a brighter tick in each corner. n is not used.
static func plate(c: CanvasItem, r: Rect2, bg: Color, line := Color.TRANSPARENT, _n := 6.0, w := 1.0) -> void:
	r = Rect2(r.position.round(), r.size.round())
	if bg.a > 0.0 and r.has_area():
		c.draw_rect(r, bg)
	if line.a > 0.0 and line != LINE:     # a plain plate needs no edge: only one that says something has it
		c.draw_rect(r.grow(-0.5), line, false, maxf(minf(w, 1.5), 1.0))


## Only the edge of a drawn box, over whatever is there already: its corners, and between them the outer px of its sides.
static func draw_frame(c: CanvasItem, r: Rect2, kind := "frame", px := 2.0) -> void:
	var f: Plain = art(kind)
	f.open = true
	c.draw_style_box(f, r)


## A name on a map: a small ink tag with a line in the colour of whatever it names, at is the middle of its lower edge.
## within keeps it whole inside a rectangle.
static func tag(c: CanvasItem, at: Vector2, s: String, col := BONE, px := 14, within := Rect2()) -> Rect2:
	var fo := font("b")
	var z := Vector2(ceilf(fo.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) + 12.0, px + 8.0)
	var r := Rect2((at - Vector2(z.x * 0.5, z.y)).round(), z)
	if within.has_area():
		r.position = r.position.clamp(within.position, (within.end - z).max(within.position))
	c.draw_rect(r, Color(BG, 0.92))
	c.draw_rect(Rect2(r.position.x, r.end.y - 2.0, r.size.x, 2.0), col)
	c.draw_string(fo, r.position + Vector2(6.0, px + 1.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, TEXT)
	return r


## Words that have to be read on top of a picture.
static func on_map(c: CanvasItem, at: Vector2, s: String, col := TEXT, px := 14, f := "b", mid := true) -> void:
	var fo := font(f)
	if mid:
		at.x -= fo.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5
	c.draw_string_outline(fo, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(BG, col.a * 0.85))
	c.draw_string(fo, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


## Do menus move? A player can switch it off (Settings "menu_motion"): everything is then where it ends up at once.
static func motion() -> bool:
	return bool(Settings.v("menu_motion"))


## A menu comes in: from a little to one side (from), fading, and settling. Only what is drawn moves: clicks land where the menu ends up.
static func enter(c: Control, from := Vector2(28, 0), t := 0.2, wait := 0.0) -> void:
	if not motion() or not c.is_inside_tree():
		return
	_stop(c)
	c.offset_transform_enabled = true
	c.offset_transform_visual_only = true
	c.offset_transform_position = from
	c.modulate.a = 0.0
	var tw := c.create_tween().set_parallel()
	tw.tween_property(c, "offset_transform_position", Vector2.ZERO, t).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(wait)
	tw.tween_property(c, "modulate:a", 1.0, t * 0.7).set_delay(wait)
	c.set_meta("tw", tw)


## Something was pressed or picked: it gives a little and springs back.
static func press(c: Control, k := 0.95) -> void:
	if not motion() or not c.is_inside_tree():
		return
	_stop(c)
	c.modulate.a = 1.0
	c.offset_transform_enabled = true
	c.offset_transform_visual_only = true
	c.offset_transform_position = Vector2.ZERO
	c.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	c.offset_transform_scale = Vector2.ONE * k
	var tw := c.create_tween()
	tw.tween_property(c, "offset_transform_scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	c.set_meta("tw", tw)


static func _stop(c: Control) -> void:
	if not c.has_meta("tw"):
		return
	var old: Variant = c.get_meta("tw")
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = SIZE
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("panel", "PanelContainer", art("frame"))
	t.set_constant("separation", "VBoxContainer", 6)
	t.set_constant("separation", "HBoxContainer", 6)
	t.set_stylebox("panel", "TooltipPanel", art("frame", 12, 8))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font_size("font_size", "TooltipLabel", SIZE)
	t.set_stylebox("normal", "LineEdit", box(BG, LINE, 10, 6))
	t.set_stylebox("focus", "LineEdit", box(Color.TRANSPARENT, BONE, 10, 6))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", DIM)
	t.set_color("caret_color", "LineEdit", BONE)
	var bar := box(Color(1, 1, 1, 0.05), Color.TRANSPARENT, 2, 0)
	t.set_stylebox("scroll", "VScrollBar", bar)
	for k: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(k, "VScrollBar", box(Color(1, 1, 1, 0.22) if k == "grabber" else Color(1, 1, 1, 0.5), Color.TRANSPARENT, 2, 0))
	_theme = t
	return t


static func lab(text: String, col := TEXT, size := SIZE, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", size)
	if bold:
		l.add_theme_font_override("font", font("b"))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


## A label that takes the free width and shortens with dots rather than pushing its neighbours out.
static func grow(text: String, col := TEXT, size := SIZE, bold := false) -> Label:
	var l := lab(text, col, size, bold)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	return l


## A right-aligned number column of a fixed width.
static func num(text: String, w: float, col := TEXT, bold := false) -> Label:
	var l := lab(text, col, SIZE, bold)
	l.custom_minimum_size.x = w
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.clip_text = true
	return l


static func para(text: String, col := DIM, size := SIZE) -> Label:
	var l := lab(text, col, size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func row(kids: Array, sep := 6) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k: Control in kids:
		k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(k)
	return h


static func col(kids: Array, sep := 4) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k: Control in kids:
		v.add_child(k)
	return v


static func card(kids: Array, sep := 5, line := LINE) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", art("box") if line == LINE else note(line, 14, 11))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(col(kids, sep))
	return p


## A sheet of paper: for what the company wrote (goals, mail, contracts, class rules). One sheet on a screen.
## Labels made with lab() and para() inside it turn to ink by themselves (see ink()).
static func paper(kids: Array, sep := 5) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", art("paper"))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := col(kids, sep)
	p.add_child(v)
	ink(v)
	return p


## Turns the words under n to ink: bright text becomes dark, the good and bad colours become the one red that paper has.
static func ink(n: Node) -> void:
	if n is Label:
		var l: Label = n
		var c: Color = l.get_theme_color("font_color")
		l.add_theme_color_override("font_color", PAPER_RED if c in [RED, AMBER, BLOOD] else (PAPER_INK if c.get_luminance() > 0.62 or c == TEXT else DIM))
	elif n is UiW.Glyph:
		(n as UiW.Glyph).col = PAPER_INK
	for k in n.get_children():
		ink(k)


## A name in the tall serif. Never small and never a sentence.
static func name_lab(text: String, px := NAME_PX, col_ := BONE) -> Label:
	var l := lab(text, col_, maxi(px, NAME_PX))
	l.add_theme_font_override("font", font("n"))
	return l


static func head(text: String) -> Control:
	var l := lab(text, BONE, SIZE + 1, true)
	var r := UiW.Rule.new(true)
	return row([l, r], 8)


static func rule() -> Control:
	return UiW.Rule.new()


static func icon(id: String, px := 20.0) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex(id)
	r.custom_minimum_size = Vector2(px, px)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## A face or a creature. While its picture is missing: a plain sign in its place, never a hole.
static func face(id: String, px := 48.0) -> Control:
	if ResourceLoader.exists("res://assets/art/%s.png" % id):
		var pic := icon(id, px)
		if id.begins_with("face_"):       # the painted portraits become pixel portraits in the three tones
			pic.material = tone(FACE_LO, FACE_HI, FACE_CELLS, 0.6)
			pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		return pic
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(px, px)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", box(CELL_HI, LINE, 0, 0))
	var what: String = "boss" if id.begins_with("foe_") else {"face_bank": "bank", "face_board": "company", "face_land": "anger", "face_assistant": "mail"}.get(id, "people")
	var g := UiW.Glyph.new(what, px * 0.55, VIOLET if what == "boss" else BONE)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(g)
	return p


static func tex(id: String) -> Texture2D:
	if _icons.has(id):
		return _icons[id]
	if _art == null:
		_art = load("res://view/art.gd") if ResourceLoader.exists("res://view/art.gd") else false
	var t: Texture2D = null
	if _art is Script:
		t = _art.call("tex", id) as Texture2D
	if t == null:
		t = _plain(id)
	_icons[id] = t
	return t


static func _plain(id: String) -> Texture2D:
	var c := Color.from_hsv(float(absi(id.hash()) % 360) / 360.0, 0.55, 0.85)
	var im := Image.create_empty(24, 24, false, Image.FORMAT_RGBA8)
	im.fill_rect(Rect2i(3, 3, 18, 18), c.darkened(0.55))
	im.fill_rect(Rect2i(5, 5, 14, 14), c)
	im.fill_rect(Rect2i(5, 5, 14, 5), c.lightened(0.3))
	return ImageTexture.create_from_image(im)


static func good(g: String) -> String:
	return Defs.GOODS[g]["title"] if Defs.GOODS.has(g) else g.capitalize()


## "10 Steel, 2 Weapons"
static func goods_list(needs: Dictionary) -> String:
	var out: Array[String] = []
	for g: String in needs:
		out.append("%d %s" % [needs[g], good(g).to_lower()])
	return ", ".join(out)


## Short money for tight columns: $1,240  $24.1k  $1.32m
static func money(n: float) -> String:
	var a := absf(n)
	var s := "-" if n < 0.0 else ""
	if a >= 1000000.0:
		return "%s$%.2fm" % [s, a / 1000000.0]
	if a >= 20000.0:
		return "%s$%sk" % [s, ("%.1f" % (a / 1000.0)).trim_suffix(".0")]
	return Defs.fmt(n)


static func price(n: float) -> String:
	return "$%.1f" % n if absf(n) < 100.0 else Defs.fmt(n)


static func signed(n: float) -> String:
	return "$0" if absf(n) < 0.5 else ("+" if n > 0.0 else "") + money(n)


static func pct(n: float) -> String:
	return "%+d%%" % roundi(n * 100.0)


static func updown(n: float) -> Color:
	return DIM if absf(n) < 0.0001 else (BONE if n > 0.0 else RED)


static func clock(sec: float) -> String:
	var s := maxi(0, ceili(sec))
	return "%d:%02d" % [s / 60, s % 60]


static func co_color(state: Dictionary, cid: int) -> Color:
	if cid == 0 or not state.get("companies", {}).has(cid):
		return Color("6b5a52")
	return Defs.COLORS[int(state["companies"][cid].get("color", 0)) % Defs.COLORS.size()]


## A player's own colour and name (the ring and the tag over their head).
static func pl_color(state: Dictionary, pid: int) -> Color:
	var p: Dictionary = state.get("players", state.get("companies", {})).get(pid, {})
	return Defs.COLORS[int(p.get("color", 0)) % Defs.COLORS.size()] if not p.is_empty() else Color("6b5a52")


static func pl_name(state: Dictionary, pid: int) -> String:
	return String(state.get("players", state.get("companies", {})).get(pid, {}).get("name", "Nobody"))


static func co_name(state: Dictionary, cid: int) -> String:
	if not state.get("companies", {}).has(cid):
		return "Nobody"
	return state["companies"][cid]["name"]


static var pad := false              # a controller is in hand (ui/pad.gd): keys are shown as its buttons
const PAD := {"attack": "RT", "heavy": "RB", "guard": "LB", "roll": "A", "flask": "B", "use": "X", "swap": "Y", "reload": "L3", "lock": "R3", "ping": "D-pad up", "orders": "D-pad left",
	"map": "D-pad right", "ride": "D-pad down", "close": "Start", "build": "Back", "spell_1": "LT+A", "spell_2": "LT+B", "spell_3": "LT+X", "spell_4": "LT+Y", "draw": "LT+RT", "ultimate": "LT+RB",
	"cannon": "LT+up", "hunt": "LT+down"}


## The key or mouse button for an input action, from the bindings in use right now. "none" when it has lost its key.
static func key(action: String) -> String:
	if pad and PAD.has(action):
		return PAD[action]
	if not InputMap.has_action(action):
		return "?"
	for e: InputEvent in InputMap.action_get_events(action):
		var s := key_name(e)
		if s != "":
			return s
	return "none"


static func key_name(e: InputEvent) -> String:
	if e is InputEventKey:
		var k: InputEventKey = e
		var code := k.physical_keycode if k.physical_keycode != 0 else k.keycode
		var s := OS.get_keycode_string(code)
		return {"Escape": "Esc", "BackSpace": "Backspace", "PageUp": "Page up", "PageDown": "Page down", "CapsLock": "Caps", "QuoteLeft": "`", "Minus": "-", "Equal": "=", "BracketLeft": "[", "BracketRight": "]",
			"Semicolon": ";", "Apostrophe": "'", "Comma": ",", "Period": ".", "Slash": "/", "BackSlash": "\\"}.get(s, s)
	if e is InputEventMouseButton:
		var b := (e as InputEventMouseButton).button_index
		return {1: "Left click", 2: "Right click", 3: "Middle click", 4: "Wheel up", 5: "Wheel down", 8: "Mouse 4", 9: "Mouse 5"}.get(b, "Mouse %d" % b)
	return ""


## The same, short enough for a key cap in the corner of an icon.
static func cap(action: String) -> String:
	if pad and PAD.has(action):
		return PAD[action].replace("D-pad ", "D-")
	var s := key(action)
	return {"Left click": "LMB", "Right click": "RMB", "Middle click": "MMB", "Wheel up": "Wh+", "Wheel down": "Wh-", "Mouse 4": "M4", "Mouse 5": "M5", "Backspace": "Bksp", "Space": "Space", "none": "-"}.get(s, s.left(5))
