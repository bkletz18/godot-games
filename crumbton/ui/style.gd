class_name Style
extends RefCounted
## Shared look for the menus.

const PAPER := Color("fff6e3")
const INK := Color("33272e")
const SOFT := Color("7d6a63")
const GREEN := Color("2f6b5b")
const RED := Color("b8432f")
const LINE := Color("eadbbd")


static func panel(color: Color, radius := 14, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s


static func label(text: String, size := 17, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	return l


static func wrapped(text: String, size := 16, color := SOFT) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func button(text: String, color := GREEN, text_color := Color.WHITE) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override(&"font_size", 17)
	b.custom_minimum_size.y = 40
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override(&"normal", panel(color, 10, 9))
	b.add_theme_stylebox_override(&"hover", panel(color.lightened(0.1), 10, 9))
	b.add_theme_stylebox_override(&"pressed", panel(color.darkened(0.12), 10, 9))
	b.add_theme_stylebox_override(&"disabled", panel(LINE, 10, 9))
	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color"]:
		b.add_theme_color_override(state, text_color)
	b.add_theme_color_override(&"font_disabled_color", SOFT)
	return b


static func icon(g: String, size := 34) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Art.good_icon(g, true)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size, size)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if size < 34 else CanvasItem.TEXTURE_FILTER_NEAREST
	return t


static func picture(slot: String, size := 44) -> TextureRect:
	## Any sprite, scaled to fit a square.
	var t := icon("wheat", size)
	t.texture = Art.picture(slot)
	if t.texture.get_height() > size or t.texture.get_width() > size:
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return t


static func arrow(trend: int) -> String:
	return ["▼", "–", "▲"][trend + 1]


static func arrow_color(trend: int) -> Color:
	return [RED, SOFT, GREEN][trend + 1]


static func item_icon(id: String, size := 44) -> TextureRect:
	var t := icon("wheat", size)
	t.texture = Art.item_icon(id)
	return t


static func slot(good: String, amount: int, chosen := false, size := 54) -> PanelContainer:
	## One square of the backpack.
	var p := PanelContainer.new()
	var box := panel(Color("fffdf6") if amount > 0 else Color("efe2c6"), 10, 4)
	box.border_color = GREEN if chosen else LINE.darkened(0.08)
	box.set_border_width_all(3 if chosen else 2)
	p.add_theme_stylebox_override(&"panel", box)
	p.custom_minimum_size = Vector2(size, size)
	if amount > 0:
		p.add_child(icon(good, size - 16))
		var n := label(str(amount), 16)
		n.add_theme_color_override(&"font_outline_color", Color.WHITE)
		n.add_theme_constant_override(&"outline_size", 5)
		n.size_flags_horizontal = Control.SIZE_SHRINK_END
		n.size_flags_vertical = Control.SIZE_SHRINK_END
		p.add_child(n)
	return p


static func ignore_mouse(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in c.get_children():
		if child is Control:
			ignore_mouse(child)


static func stacks(bag: Dictionary) -> Array:
	## Splits the backpack into [good, amount] pairs, one per slot.
	var out := []
	for g in Economy.GOODS:
		var left: int = bag[g]
		while left > 0:
			out.append([g, mini(left, Economy.STACK)])
			left -= Economy.STACK
	return out
