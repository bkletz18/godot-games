class_name UiCard
extends Control
## A card as you hold it: painting, frame, words, foil and halo (ui/card.gdshader). Follows the mouse, turns over, can be picked.
## The face is printed once for each card and level and kept. `room` is how large the card itself is; the control around it is a little larger.

signal hit
signal over(yes: bool)

const MARGIN := 0.16
const INKS := {"paper": Color("23130e"), "paper_dim": Color("6b1f1f"), "dark": Color("f4e4c4"), "dark_dim": Color("c9ac84")}
const DIR := "res://assets/cards/"

var id := ""
var lv := 1
var flip := 0.0: set = _set_flip      # 1 = lying on its face
var picked := false: set = _set_picked
var dim := false: set = _set_dim
var mark := ""                        # a word in the corner: New, x2
var bound := false
var still := false                    # does not follow the mouse
var held := {}                        # what is dragged along with it, {} = stays where it is
var onto: Control = null              # what a card dropped on this one is meant for
var lean := Vector2.ZERO
var _down := false
var _to := Vector2.ZERO
var _on := 0.0
var _hover := false
var _mat: ShaderMaterial
var _w := 0.0

static var _faces := {}               # "id:level" -> Texture2D
static var _busy := {}


func _init(id_: String, lv_ := 1, width := 150.0) -> void:
	id = id_
	lv = lv_
	mouse_filter = Control.MOUSE_FILTER_STOP
	_mat = ShaderMaterial.new()
	_mat.shader = preload("card.gdshader")
	_mat.set_shader_parameter("tier", Deck.tier(id))
	_mat.set_shader_parameter("col", Deck.COLORS[Deck.tier(id)].lerp(Color("a55cff"), 0.8) if Deck.tier(id) == 2 else Deck.COLORS[Deck.tier(id)])
	_mat.set_shader_parameter("seed", float(hash(id) % 628) / 100.0)
	_mat.set_shader_parameter("back", load(DIR + "frame/back.webp"))
	_mat.set_shader_parameter("dust", load(DIR + "frame/dust.webp"))
	put_width(width)
	mouse_entered.connect(func() -> void:
		_hover = true
		over.emit(true))
	mouse_exited.connect(func() -> void:
		_hover = false
		_to = Vector2.ZERO
		over.emit(false))


func put_width(width: float) -> void:
	_w = width
	custom_minimum_size = Vector2(width, width * 1.4)
	queue_redraw()


func _ready() -> void:
	var pic := ColorRect.new()
	pic.name = "pic"
	pic.material = _mat
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pic)
	var top := Top.new(self)
	add_child(top)
	resized.connect(_fit)
	_fit()
	_mat.set_shader_parameter("face", await face(self, id, lv))


func _fit() -> void:
	var box := card()
	var pic: Control = $pic
	pic.position = box.position - box.size * MARGIN
	pic.size = box.size * (1.0 + 2.0 * MARGIN)


## Where the card lies in the control
func card() -> Rect2:
	var w := minf(size.x, size.y / 1.4) if size.x > 0.0 else _w
	return Rect2((size - Vector2(w, w * 1.4)) * 0.5, Vector2(w, w * 1.4))


func _set_flip(v: float) -> void:
	flip = v
	_push()


func _set_picked(v: bool) -> void:
	picked = v
	_mat.set_shader_parameter("picked", 1.0 if v else 0.0)


func _set_dim(v: bool) -> void:
	dim = v
	_mat.set_shader_parameter("dim", 0.85 if v else 0.0)


func _push() -> void:
	_mat.set_shader_parameter("lean", lean + Vector2(0, flip * PI))


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	var want := 1.0 if _hover and not still else 0.0
	if want == _on and lean.is_equal_approx(_to) and want == 0.0:
		return
	if _hover and not still:
		var box := card()
		var m := ((get_local_mouse_position() - box.position) / box.size).clamp(Vector2.ZERO, Vector2.ONE)
		_to = Vector2(-(m.y - 0.5) * 0.55, (m.x - 0.5) * 0.7)
		_mat.set_shader_parameter("lamp", m)
	_on = move_toward(_on, want, dt * 6.0)
	lean = lean.lerp(_to, 1.0 - exp(-dt * 14.0))
	if lean.distance_to(_to) < 0.002:
		lean = _to
	_mat.set_shader_parameter("on", _on)
	_push()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_down = true
		elif _down:
			_down = false
			hit.emit()
		accept_event()


func _get_drag_data(_at: Vector2) -> Variant:
	if held.is_empty():
		return null
	_down = false
	var c := UiCard.new(id, lv, card().size.x)
	c.size = c.custom_minimum_size
	c.position = -c.size * 0.5
	var box := Control.new()
	box.add_child(c)
	set_drag_preview(box)
	return held


func _can_drop_data(at: Vector2, data: Variant) -> bool:
	return onto != null and onto._can_drop_data(at, data)


func _drop_data(at: Vector2, data: Variant) -> void:
	onto._drop_data(at, data)


## What lies over the card: a word, and the lock of a card that can't be traded
class Top extends Control:
	var of_: UiCard

	func _init(c: UiCard) -> void:
		of_ = c
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var box := of_.card()
		if of_.mark != "":
			var f := UiSkin.font("b")
			var w := f.get_string_size(of_.mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 14.0
			var r := Rect2(box.position + Vector2(box.size.x - w + 5.0, -7.0), Vector2(w, 22))
			UiSkin.plate(self, r, UiSkin.WAX, UiSkin.BONE)
			draw_string(f, r.position + Vector2(0, 16), of_.mark, HORIZONTAL_ALIGNMENT_CENTER, w, 14, Color("f3dfbd"))
		if of_.bound:
			UiGlyph.draw(self, "locked", Rect2(box.position + Vector2(4, 4), Vector2(16, 16)), UiSkin.BONE)


# ---- printing ----

## The printed face. Waits until it is drawn, and draws each one only once
static func face(on: Node, what: String, level: int) -> Texture2D:
	var key := "%s:%d" % [what, level]
	if _faces.has(key):
		return _faces[key]
	if DisplayServer.get_name() == "headless":
		return null
	var tree := on.get_tree()
	if _busy.has(key):
		while _busy.has(key):
			await tree.process_frame
		return _faces.get(key)
	_busy[key] = true
	while _busy.size() > 8 and _busy.keys().find(key) >= 8:      # a full collection prints a few at a time
		await tree.process_frame
	var press := SubViewport.new()
	press.size = Vector2i(500, 700)
	press.disable_3d = true
	press.add_child(Print.new(what, level))
	tree.root.add_child.call_deferred(press)
	await tree.process_frame
	press.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await tree.process_frame
	var img := press.get_texture().get_image()
	press.queue_free()
	if img != null and not img.is_empty():
		img.generate_mipmaps()
		_faces[key] = ImageTexture.create_from_image(img)
	_busy.erase(key)
	return _faces.get(key)


## The layout, in 500 x 700
class Print extends Control:
	const WIDE := 384.0
	var id := ""
	var lv := 1
	var art: Texture2D                 # held on to until it is printed
	var frame: Texture2D

	func _init(what: String, level: int) -> void:
		id = what
		lv = level
		art = load(DIR + "art/%s.webp" % id)
		frame = load(DIR + "frame/%d%s.webp" % [Deck.tier(id), "e" if Deck.is_effect(id) else "b"])
		size = Vector2(500, 700)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	func _fit(f: Font, s: String, wide: float, px: int, least: int) -> int:
		while px > least and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide:
			px -= 1
		return px

	func _word(f: Font, at: Vector2, s: String, how: HorizontalAlignment, wide: float, px: int, c: Color) -> void:
		draw_string_outline(f, at, s, how, wide, px, 9, Color(0, 0, 0, 0.75))
		draw_string(f, at, s, how, wide, px, c)

	func _draw() -> void:
		var t := Deck.tier(id)
		var fx := Deck.is_effect(id)
		var all := Rect2(0, 0, 500, 700)
		draw_rect(all, Color("0a0709"))
		draw_texture_rect(art, all, false)
		draw_texture_rect(frame, all, false)
		var b := UiSkin.font("b")
		var name_ := Deck.title(id)
		var px := _fit(b, name_, 420.0, 39, 26)
		_word(b, Vector2(35, 49 + px * 0.33), name_, HORIZONTAL_ALIGNMENT_CENTER, 430, px, Color("fff1d2"))
		var tint := Deck.COLORS[t].lerp(Color.WHITE, 0.45)
		_word(b, Vector2(38, 475), "%s  %s" % [Deck.CARDS[id][4], "effect" if fx else "booster"], HORIZONTAL_ALIGNMENT_LEFT, 300, 25, tint)
		for i in Deck.LEVELS:              # its level, in stars
			_star(Vector2(456 - (Deck.LEVELS - 1 - i) * 27, 466), 12.0, Color("ffcf5e") if i < lv else Color(1, 1, 1, 0.20))
		var ink: Color = INKS.paper if fx else INKS.dark
		var soft: Color = INKS.paper_dim if fx else INKS.dark_dim
		var rule := Deck.rule(id, lv)
		var line := String(Deck.CARDS[id][6])
		var f := UiSkin.font("")
		var big := 33
		var gap := 12.0
		var h := 999.0
		while big > 20:
			h = _tall(b, rule, big) + gap + _tall(f, line, big - 6)
			if h <= 152.0:
				break
			big -= 1
		var y := 494.0 + (166.0 - h) * 0.5
		var w := _even(b, rule, big)
		draw_multiline_string(b, Vector2(250 - w * 0.5, y + b.get_ascent(big)), rule, HORIZONTAL_ALIGNMENT_CENTER, w, big, -1, ink)
		y += _tall(b, rule, big) + gap
		w = _even(f, line, big - 6)
		draw_multiline_string(f, Vector2(250 - w * 0.5, y + f.get_ascent(big - 6)), line, HORIZONTAL_ALIGNMENT_CENTER, w, big - 6, -1, soft)

	func _tall(f: Font, s: String, px: int) -> float:
		return f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_CENTER, WIDE, px).y

	## The narrowest these words can stand without another line, so that no word is left alone on the last one
	func _even(f: Font, s: String, px: int) -> float:
		var w := WIDE
		while w > 150.0 and f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_CENTER, w - 10.0, px).y <= _tall(f, s, px) + 0.5:
			w -= 10.0
		return w

	func _star(at: Vector2, r: float, c: Color) -> void:
		var p := PackedVector2Array()
		for i in 10:
			p.append(at + Vector2.UP.rotated(TAU * i / 10.0) * (r if i % 2 == 0 else r * 0.44))
		var q := p.duplicate()
		q.append(p[0])
		draw_polyline(q, Color(0, 0, 0, 0.7 * c.a), 5.0)
		draw_colored_polygon(p, c)
