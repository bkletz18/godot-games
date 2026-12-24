class_name UiSkin
extends RefCounted
## One look for every menu: dark steel plates with cut corners, thin lines, teal for "go", amber for "look here".

const BG := Color("0a0c11")
const PANEL := Color(0.052, 0.064, 0.086, 0.975)
const CELL := Color("171b25")
const CELL_HI := Color("212735")
const LINE := Color("2b3242")
const TEXT := Color("e8ecf4")
const DIM := Color("98a2b6")
const TEAL := Color("35d0ba")
const VIOLET := Color("bd86ff")
const AMBER := Color("ffb938")
const RED := Color("ff5d73")
const DEAD := Color("7f889b")        # text on something you can't use now
## The map: ground and signs. What each ore looks like on it, close to the ore itself but bright enough to find.
const MAP := {"void": Color("08090d"), "land": Color("34322b"), "soil": Color("472f1c"), "rock": Color("596070"), "water": Color("1d4a63"), "fog": Color("11141c"), "mist": Color("1f2130")}
const ORE := {"iron_ore": Color("bd6237"), "coal": Color("0c0e13"), "crystal": Color("2fb4c0"), "oil": Color("7a4fb0")}
const SIZE := 14                       # normal text

static var _fonts := {}
static var _icons := {}
static var _theme: Theme
static var _art: Variant = null


static func font(which := "") -> Font:
	if _fonts.has(which):
		return _fonts[which]
	var path: String = {"": "Inter-Regular.otf", "b": "Inter-SemiBold.otf", "t": "ArchivoBlack-Regular.ttf"}[which]
	path = "res://ui/fonts/" + path
	var f: Font = ThemeDB.fallback_font
	if ResourceLoader.exists(path):
		var v := FontVariation.new()
		v.base_font = load(path)
		v.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}
		f = v
	_fonts[which] = f
	return f


static func box(bg: Color, line := Color.TRANSPARENT, pad_x := 8, pad_y := 4, w := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = line
	s.set_border_width_all(w if line.a > 0.0 else 0)
	cut(s, 5)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


## Cut corners, top left and bottom right.
static func cut(s: StyleBoxFlat, n: int) -> StyleBoxFlat:
	s.corner_detail = 1
	s.corner_radius_top_left = n
	s.corner_radius_bottom_right = n
	s.corner_radius_top_right = 0
	s.corner_radius_bottom_left = 0
	return s


## The same shape for code that draws by hand.
static func plate(c: CanvasItem, r: Rect2, bg: Color, line := Color.TRANSPARENT, n := 6.0, w := 1.0) -> void:
	n = minf(n, minf(r.size.x, r.size.y) * 0.5)
	var p := PackedVector2Array([r.position + Vector2(n, 0), Vector2(r.end.x, r.position.y), r.end - Vector2(0, n), r.end - Vector2(n, 0), Vector2(r.position.x, r.end.y), r.position + Vector2(0, n)])
	if bg.a > 0.0:
		c.draw_colored_polygon(p, bg)
	if line.a > 0.0:
		p.append(p[0])
		c.draw_polyline(p, line, w, true)


## Round corners, for the small map only.
static func rounded(c: CanvasItem, r: Rect2, bg: Color, line: Color, n := 12, w := 2) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.draw_center = bg.a > 0.0
	s.border_color = line
	s.set_border_width_all(w)
	s.set_corner_radius_all(n)
	c.draw_style_box(s, r)


## Words that have to be read on top of a picture.
static func on_map(c: CanvasItem, at: Vector2, s: String, col := TEXT, px := 14, f := "b", mid := true) -> void:
	var fo := font(f)
	if mid:
		at.x -= fo.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5
	c.draw_string_outline(fo, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(BG, col.a * 0.85))
	c.draw_string(fo, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = SIZE
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("panel", "PanelContainer", cut(box(PANEL, Color("39435a"), 14, 12), 12))
	t.set_constant("separation", "VBoxContainer", 6)
	t.set_constant("separation", "HBoxContainer", 6)
	t.set_stylebox("panel", "TooltipPanel", box(Color("1c2230"), Color("56627d"), 10, 8))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font_size("font_size", "TooltipLabel", SIZE)
	t.set_stylebox("normal", "LineEdit", box(BG, LINE, 10, 6))
	t.set_stylebox("focus", "LineEdit", box(Color.TRANSPARENT, TEAL, 10, 6))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", DIM)
	t.set_color("caret_color", "LineEdit", TEAL)
	var bar := box(Color("12161f"), Color.TRANSPARENT, 4, 0)
	t.set_stylebox("scroll", "VScrollBar", bar)
	for k: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(k, "VScrollBar", box(Color("3b4458") if k == "grabber" else Color("5a667f"), Color.TRANSPARENT, 4, 0))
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
	p.add_theme_stylebox_override("panel", box(CELL, line, 12, 10))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(col(kids, sep))
	return p


static func head(text: String) -> Control:
	var l := lab(text, DIM, SIZE, true)
	var r := ColorRect.new()
	r.color = LINE
	r.custom_minimum_size.y = 1
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return row([l, r], 8)


static func rule() -> ColorRect:
	var r := ColorRect.new()
	r.color = LINE
	r.custom_minimum_size.y = 1
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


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
		return icon(id, px)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(px, px)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", box(CELL_HI, LINE, 0, 0))
	var what: String = "boss" if id.begins_with("foe_") else {"face_bank": "bank", "face_board": "company", "face_land": "anger", "face_assistant": "mail"}.get(id, "people")
	var g := UiW.Glyph.new(what, px * 0.55, VIOLET if what == "boss" else TEAL)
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
	return DIM if absf(n) < 0.0001 else (TEAL if n > 0.0 else RED)


static func clock(sec: float) -> String:
	var s := maxi(0, ceili(sec))
	return "%d:%02d" % [s / 60, s % 60]


static func co_color(state: Dictionary, cid: int) -> Color:
	if cid == 0 or not state.get("companies", {}).has(cid):
		return Color("515b70")
	return Defs.COLORS[int(state["companies"][cid].get("color", 0)) % Defs.COLORS.size()]


## A player's own colour and name (the ring and the tag over their head).
static func pl_color(state: Dictionary, pid: int) -> Color:
	var p: Dictionary = state.get("players", state.get("companies", {})).get(pid, {})
	return Defs.COLORS[int(p.get("color", 0)) % Defs.COLORS.size()] if not p.is_empty() else Color("515b70")


static func pl_name(state: Dictionary, pid: int) -> String:
	return String(state.get("players", state.get("companies", {})).get(pid, {}).get("name", "Nobody"))


static func co_name(state: Dictionary, cid: int) -> String:
	if not state.get("companies", {}).has(cid):
		return "Nobody"
	return state["companies"][cid]["name"]


## The key or mouse button for an input action, from the bindings in use right now. "none" when it has lost its key.
static func key(action: String) -> String:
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
	var s := key(action)
	return {"Left click": "LMB", "Right click": "RMB", "Middle click": "MMB", "Wheel up": "Wh+", "Wheel down": "Wh-", "Mouse 4": "M4", "Mouse 5": "M5", "Backspace": "Bksp", "Space": "Space", "none": "-"}.get(s, s.left(5))
