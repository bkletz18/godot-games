class_name UiW
extends RefCounted
## Small drawn pieces the menus share.


## Never swallows a click without an answer: when blocked it looks off, and pressing it says why.
class Btn extends Button:
	var why := ""
	var kind := ""
	var _cb: Callable
	var _big := false
	static var complain := Callable()

	func _init(label: String, cb: Callable, kind_ := "", why_ := "") -> void:
		kind = kind_
		_cb = cb
		text = label
		focus_mode = Control.FOCUS_NONE
		clip_text = false
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(34, 34)
		add_theme_font_size_override("font_size", UiSkin.SIZE)
		pressed.connect(_go)
		why = why_
		_paint()

	func _go() -> void:
		if why != "":
			if complain.is_valid():
				complain.call(why)
		elif _cb.is_valid():
			_cb.call()

	## The main thing to do on a panel: taller and bolder than the rest.
	func big(w := 0.0, h := 44.0, px := 16) -> Btn:
		custom_minimum_size = Vector2(w, h)
		add_theme_font_size_override("font_size", px)
		_big = true
		_paint()
		return self

	func wide() -> Btn:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return self

	func put(label: String, why_ := "") -> void:
		if text != label:
			text = label
		if why != why_:
			why = why_
			_paint()

	func set_kind(k: String) -> void:
		if k != kind:
			kind = k
			_paint()

	## One wax red button for the main thing (kind "go", made big). Everything else is a plain word with a bronze line under it.
	## Chosen ("on") has the blood red outline. Pages and tabs are words: the chosen page has the red diamond, the chosen tab a red line.
	func _paint() -> void:
		var c: Color = {"": UiSkin.TEXT, "go": UiSkin.BONE, "bad": UiSkin.RED, "warn": UiSkin.AMBER, "magic": UiSkin.VIOLET, "on": UiSkin.BONE, "tab": UiSkin.DIM, "tab_on": UiSkin.BONE, "page": UiSkin.DIM, "page_on": UiSkin.BONE}[kind]
		var flat := kind.begins_with("tab") or kind.begins_with("page")
		tooltip_text = why
		var n: StyleBox
		var h: StyleBox
		if kind == "go" and _big:
			n = UiSkin.art("wax_off" if why != "" else "wax")
			h = UiSkin.art("wax_off" if why != "" else "wax_hi")
			c = UiSkin.DEAD if why != "" else Color("f3dfbd")
		else:
			var under := UiSkin.BRONZE
			if kind == "on" or kind == "tab_on":
				under = UiSkin.BLOOD
			elif kind in ["bad", "warn", "magic"]:
				under = c.darkened(0.35)
			elif kind == "tab" or flat:
				under = Color.TRANSPARENT
			if why != "":
				c = UiSkin.DEAD
				under = Color("3a2c28") if not flat else Color.TRANSPARENT
			var f := UiSkin.box(Color(UiSkin.CELL, 0.0 if flat else 0.9), under, 10 if flat else 12, 4, 2)
			if kind == "on":
				f.bg_color = Color("2a1016")
			else:
				f.border_width_left = 0
				f.border_width_right = 0
				f.border_width_top = 0
			var g: StyleBoxFlat = f.duplicate()
			if why == "":
				g.bg_color = UiSkin.CELL_HI
				if not flat and kind != "on":
					g.border_color = c
			n = f
			h = g
		add_theme_stylebox_override("normal", n)
		add_theme_stylebox_override("hover", h)
		add_theme_stylebox_override("pressed", h)
		add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		add_theme_font_override("font", UiSkin.font("b"))
		for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			add_theme_color_override(k, Color.WHITE.lerp(c, 0.55) if k != "font_color" and why == "" and (flat or kind == "") else c)
		queue_redraw()

	func _draw() -> void:
		if kind == "page_on":             # the red diamond before the chosen page
			var w := get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size("font_size")).x
			UiSkin.diamond(self, Vector2(maxf(6.0, (size.x - w) * 0.5 - 9.0), size.y * 0.5 + 1.0), 4.5)


## A clickable table line that holds other controls.
class Line extends PanelContainer:
	signal hit
	var on := false: set = _set_on
	var _over := false

	func _init(kids: Array, cb := Callable(), sep := 8, pad_y := 4) -> void:
		custom_minimum_size.y = 36
		mouse_filter = Control.MOUSE_FILTER_STOP if cb.is_valid() else Control.MOUSE_FILTER_IGNORE
		if cb.is_valid():
			hit.connect(cb)
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		set_meta("pad", pad_y)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_child(UiSkin.row(kids, sep))
		mouse_entered.connect(func() -> void: _over = true; _paint())
		mouse_exited.connect(func() -> void: _over = false; _paint())
		_paint()

	func _set_on(v: bool) -> void:
		on = v
		_paint()

	func _paint() -> void:
		var s := UiSkin.box(Color("2a1016") if on else (UiSkin.CELL_HI if _over else Color.TRANSPARENT), Color.TRANSPARENT, 8, get_meta("pad", 3))
		if on:
			s.border_color = UiSkin.BLOOD
			s.border_width_left = 3
		add_theme_stylebox_override("panel", s)

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			hit.emit()


class Meter extends Control:
	var v := 0.0
	var col := UiSkin.BONE
	var mark := -1.0

	func _init(h := 6.0, c := UiSkin.BONE, w := 0.0) -> void:
		custom_minimum_size = Vector2(w, h)
		col = c
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func put(value: float, c := col) -> void:
		value = clampf(value, 0.0, 1.0)
		if not is_equal_approx(value, v) or c != col:
			v = value
			col = c
			queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), UiSkin.LINE)
		draw_rect(Rect2(1, 1, size.x - 2, size.y - 2), Color("120b0d"))
		draw_rect(Rect2(1, 1, (size.x - 2) * v, size.y - 2), col)
		if mark >= 0.0:
			draw_rect(Rect2(size.x * mark - 1, -2, 2, size.y + 4), UiSkin.TEXT)


class Chart extends Control:
	var pts: Array = []
	var base := -1.0       # dashed reference line
	var floor_at := 0.0    # amber line
	var big := false
	var col := Color.TRANSPARENT

	func _init(w: float, h: float, big_ := false) -> void:
		custom_minimum_size = Vector2(w, h)
		big = big_
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if big:
			size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func put(p: Array) -> void:
		pts = p.duplicate()
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(0, 3, size.x, size.y - 6)
		if big:
			draw_rect(Rect2(Vector2.ZERO, size), UiSkin.BG)
			r = Rect2(8, 12, size.x - 62, size.y - 24)
		if pts.size() < 2:
			if big:
				draw_string(UiSkin.font(), Vector2(10, size.y * 0.5 + 5), "No trades yet", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiSkin.DIM)
			return
		var lo := INF
		var hi := -INF
		for p: float in pts:
			lo = minf(lo, p)
			hi = maxf(hi, p)
		if big and base > 0.0 and base < hi * 1.6 and base > lo * 0.6:
			lo = minf(lo, base)
			hi = maxf(hi, base)
		if hi - lo < hi * 0.04 + 0.01:
			var m := hi * 0.02 + 0.01
			lo -= m
			hi += m
		var y := func(p: float) -> float: return r.end.y - (p - lo) / (hi - lo) * r.size.y
		var last: float = pts[-1]
		var c := col if col.a > 0.0 else (UiSkin.BONE if last >= float(pts[0]) else UiSkin.RED)
		var line := PackedVector2Array()
		for i in pts.size():
			line.append(Vector2(r.position.x + r.size.x * i / (pts.size() - 1), y.call(pts[i])))
		if big:
			var f := UiSkin.font()
			for p: float in [lo, hi]:
				draw_line(Vector2(r.position.x, y.call(p)), Vector2(r.end.x, y.call(p)), Color("2d2421"))
			if base >= lo and base <= hi:
				draw_dashed_line(Vector2(r.position.x, y.call(base)), Vector2(r.end.x, y.call(base)), Color("705e56"), 1.0, 5.0)
			if floor_at >= lo and floor_at <= hi:
				draw_line(Vector2(r.position.x, y.call(floor_at)), Vector2(r.end.x, y.call(floor_at)), UiSkin.AMBER, 1.0)
			var ly: float = y.call(last)
			for p: float in [lo, hi]:
				var py: float = y.call(p)
				if absf(py - ly) > 15.0:
					draw_string(f, Vector2(r.end.x + 6, py + 5), UiSkin.price(p), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiSkin.DIM)
			draw_string(UiSkin.font("b"), Vector2(r.end.x + 6, ly + 5), UiSkin.price(last), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, c)
			draw_circle(line[-1], 2.5, c)
		draw_polyline(line, c, 1.5, true)


## Who owns a company, as one bar.
class Split extends Control:
	var parts: Array = []   # [[share 0..100, Color]]
	var mark := 51.0

	func _init(h := 14.0) -> void:
		custom_minimum_size = Vector2(0, h)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func put(p: Array) -> void:
		if p != parts:
			parts = p
			queue_redraw()

	func _draw() -> void:
		var x := 0.0
		for p: Array in parts:
			var w := size.x * float(p[0]) / 100.0
			draw_rect(Rect2(x, 0, maxf(w - 1.0, 0.0), size.y), p[1])
			x += w
		if mark > 0.0:
			draw_rect(Rect2(size.x * mark / 100.0 - 1, -3, 2, size.y + 6), UiSkin.TEXT)


## A small line icon.
class Glyph extends Control:
	var id := "": set = _set_id
	var col := UiSkin.TEXT: set = _set_col

	func _init(id_: String, px := 18.0, c := UiSkin.TEXT) -> void:
		id = id_
		col = c
		custom_minimum_size = Vector2(px, px)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _set_id(v: String) -> void:
		if v != id:
			id = v
			queue_redraw()

	func _set_col(v: Color) -> void:
		if v != col:
			col = v
			queue_redraw()

	func _draw() -> void:
		UiGlyph.draw(self, id, Rect2(Vector2.ZERO, size), col)


## A key cap with the key bound to an action right now.
class Key extends Control:
	var action := ""
	var px := 14

	func _init(action_: String, px_ := 14) -> void:
		action = action_
		px = px_
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(cap_width(UiSkin.key(action), px), px + 10)

	static func cap_width(s: String, px_: int) -> float:
		return maxf(px_ + 10.0, UiSkin.font("b").get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px_).x + 14.0)

	static func paint(c: CanvasItem, at: Vector2, s: String, px_ := 14, col := UiSkin.BONE, bg := Color("3d322d")) -> float:
		var w := cap_width(s, px_)
		var r := Rect2(at, Vector2(w, px_ + 10))
		if r.size.x >= 16.0 and r.size.y >= 16.0 and UiSkin.part("key") != null:
			UiSkin.draw_art(c, r, "key", Color(1, 1, 1, col.a))
		else:
			UiSkin.plate(c, r, bg.darkened(0.45), Color(col, 0.55))
		c.draw_string(UiSkin.font("b"), at + Vector2(0, px_ + 2), s, HORIZONTAL_ALIGNMENT_CENTER, w, px_, col)
		return w

	func _draw() -> void:
		paint(self, Vector2(0, (size.y - px - 10) * 0.5), UiSkin.key(action), px)


## An icon-only button, such as the X on every panel.
class Tool extends Button:
	var id := ""
	var badge := 0: set = _set_badge

	func _init(id_: String, cb: Callable, tip := "", px := 34.0) -> void:
		id = id_
		custom_minimum_size = Vector2(px, px)
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = tip
		var n := UiSkin.box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 0)
		var h := UiSkin.box(UiSkin.CELL_HI, UiSkin.BRONZE, 0, 0)
		for k: String in ["normal", "focus"]:
			add_theme_stylebox_override(k, n)
		for k: String in ["hover", "pressed"]:
			add_theme_stylebox_override(k, h)
		pressed.connect(cb)

	func _set_badge(n: int) -> void:
		if n != badge:
			badge = n
			queue_redraw()

	func _draw() -> void:
		UiGlyph.draw(self, id, Rect2(size * 0.5 - Vector2(9, 9), Vector2(18, 18)), UiSkin.AMBER if badge > 0 else (UiSkin.TEXT if is_hovered() else UiSkin.DIM))
		if badge > 0:
			var at := Vector2(size.x - 4, 6)
			draw_circle(at, 9, UiSkin.AMBER, true, -1.0, true)
			draw_string(UiSkin.font("b"), at + Vector2(-9, 5), str(mini(badge, 99)), HORIZONTAL_ALIGNMENT_CENTER, 18, 13, UiSkin.BG)


## One of the buttons at the bottom right: icon, name and key, with a badge when something waits there.
class Nav extends Button:
	var id := ""
	var on := false
	var badge := 0
	var hint := false        # the next first step is behind this button
	var small := false: set = _set_small

	var action := ""         # whose key the corner shows

	func _init(id_: String, label: String, cb: Callable, action_ := "") -> void:
		id = id_
		action = action_ if action_ != "" else id_
		text = ""
		set_meta("label", label)
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(wide_for(label, action), 56)
		for k: String in ["normal", "hover", "pressed", "focus"]:
			add_theme_stylebox_override(k, StyleBoxEmpty.new())
		pressed.connect(cb)

	## Room for the name, the key cap and the diamond.
	static func wide_for(label: String, action_: String) -> float:
		return ceilf(maxf(UiSkin.font("b").get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 18.0, Key.cap_width(UiSkin.cap(action_), 12) + 34.0))

	func glyph_id() -> String:
		return "gear" if id == "character" else id

	func _set_small(v: bool) -> void:
		if v != small:
			small = v
			custom_minimum_size = Vector2(40, 44) if v else Vector2(wide_for(get_meta("label"), action), 56)
			queue_redraw()

	func _process(_dt: float) -> void:
		if hint:
			queue_redraw()

	## A word and its key on ink. The open one is bone with the red diamond, a hint glows.
	func _draw() -> void:
		var lit := on or is_hovered()
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(UiSkin.BG, 0.9 if lit else 0.78))
		draw_rect(Rect2(0, size.y - 2, size.x, 2), UiSkin.BLOOD if on else (UiSkin.AMBER.lerp(Color.WHITE, pulse * 0.4) if hint else (UiSkin.BRONZE if lit else UiSkin.LINE)))
		if hint:
			draw_rect(r.grow(2 + pulse * 3), Color(UiSkin.AMBER, 0.65 * (1.0 - pulse)), false, 2.0)
		var c := UiSkin.BONE if lit else (UiSkin.AMBER if hint else UiSkin.TEXT)
		var k := UiSkin.cap(action)
		var f := UiSkin.font("b")
		if small:
			UiGlyph.draw(self, glyph_id(), Rect2(11, 4, 18, 18), c)
			draw_string(f, Vector2(0, 38), k, HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, UiSkin.DIM)
		else:
			var kw := Key.cap_width(k, 12)
			draw_string(f, Vector2(0, 20), get_meta("label"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, c)
			Key.paint(self, Vector2((size.x - kw) * 0.5, 27), k, 12, UiSkin.BONE if lit else UiSkin.TEXT)
			if on:
				UiSkin.diamond(self, Vector2((size.x - kw) * 0.5 - 10.0, 38), 4.5)
		if badge > 0:
			var at := Vector2(size.x - 9, 5) if small else Vector2(size.x - 12, 39)      # beside the key, so the name stays whole
			draw_circle(at, 10, UiSkin.BG, true, -1.0, true)
			draw_circle(at, 9, UiSkin.WAX, true, -1.0, true)
			draw_string(f, at + Vector2(-9, 5), str(mini(badge, 99)), HORIZONTAL_ALIGNMENT_CENTER, 18, 13, UiSkin.BONE)


## A large square to pick: picture, name, and one line under it (a price, a state).
class Tile extends Control:
	signal hit
	signal over(yes: bool)
	var pic := ""
	var name_ := ""
	var sub := ""
	var sub_col := UiSkin.TEXT
	var on := false
	var dim := false
	var hint := false
	var lock := false: set = _set_lock
	var _hot := false

	func _init(pic_: String, title: String, sub_: String, cb: Callable, sz := Vector2(118, 112)) -> void:
		pic = pic_
		name_ = title
		sub = sub_
		custom_minimum_size = sz
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		hit.connect(cb)
		mouse_entered.connect(func() -> void: _hot = true; over.emit(true); queue_redraw())
		mouse_exited.connect(func() -> void: _hot = false; over.emit(false); queue_redraw())

	func _set_lock(v: bool) -> void:
		if v != lock:
			lock = v
			queue_redraw()

	func put(s: String, c: Color, dim_ := false) -> void:
		if s != sub or c != sub_col or dim_ != dim:
			sub = s
			sub_col = c
			dim = dim_
			queue_redraw()

	func _process(_dt: float) -> void:
		if hint:
			queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			hit.emit()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
		UiSkin.draw_art(self, r, "slot_on" if on else "slot")
		if _hot and not on:
			draw_rect(r.grow(-2), Color(UiSkin.BRONZE, 0.9), false, 2.0)
		if hint and not on:
			UiSkin.plate(self, r.grow(-3 - pulse * 2), Color.TRANSPARENT, Color(UiSkin.AMBER, 0.6 * pulse), 7, 2.0)
		var px := size.y - 54.0
		draw_texture_rect(UiSkin.tex(pic), Rect2((size.x - px) * 0.5, 7, px, px), false, Color(0.6, 0.56, 0.54) if dim else Color.WHITE)
		if lock:
			UiGlyph.draw(self, "locked", Rect2(size.x * 0.5 - 12, 7 + px * 0.5 - 12, 24, 24), UiSkin.AMBER)
		var f := UiSkin.font("b")
		var s := name_
		while s.length() > 3 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > size.x - 8.0:
			s = s.left(-1)
		draw_string(f, Vector2(0, size.y - 29), s, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, Color("fff1d6") if on else (UiSkin.DIM if dim else UiSkin.TEXT))
		draw_string(UiSkin.font(), Vector2(0, size.y - 10), sub, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, sub_col)


## On or off.
class Switch extends Button:
	func _init(on: bool, cb: Callable) -> void:
		toggle_mode = true
		button_pressed = on
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(66, 34)
		for k: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			add_theme_stylebox_override(k, StyleBoxEmpty.new())
		toggled.connect(func(v: bool) -> void:
			queue_redraw()
			cb.call(v))

	func _draw() -> void:
		var c := UiSkin.BONE if button_pressed else UiSkin.DEAD
		UiSkin.plate(self, Rect2(1, 3, size.x - 2, size.y - 6), Color("2a1016") if button_pressed else Color("120b0d"), UiSkin.BLOOD if button_pressed else (UiSkin.BRONZE if is_hovered() else UiSkin.LINE), 6, 2.0)
		UiSkin.plate(self, Rect2(size.x - 28.0 if button_pressed else 5.0, 8, 23, size.y - 16), c, Color.TRANSPARENT, 4)
		draw_string(UiSkin.font("b"), Vector2(8 if button_pressed else 32, size.y * 0.5 + 5), "On" if button_pressed else "Off", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiSkin.BONE if button_pressed else UiSkin.DIM)


## Drag, or click anywhere on it. cb.call(value 0..1) runs while dragging.
class Slide extends Control:
	var v := 0.0
	var _cb: Callable
	var _hold := false

	func _init(value: float, cb: Callable, w := 220.0) -> void:
		v = value
		_cb = cb
		custom_minimum_size = Vector2(w, 34)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			_hold = e.pressed
			if e.pressed:
				_to(e.position.x)
		elif e is InputEventMouseMotion and _hold:
			_to(e.position.x)

	func _to(x: float) -> void:
		var n := snappedf(clampf((x - 10.0) / (size.x - 20.0), 0.0, 1.0), 0.05)
		if n != v:
			v = n
			queue_redraw()
			_cb.call(v)

	func _draw() -> void:
		var y := size.y * 0.5
		draw_rect(Rect2(8, y - 5, size.x - 16, 10), UiSkin.LINE)
		draw_rect(Rect2(10, y - 3, size.x - 20, 6), Color("120b0d"))
		draw_rect(Rect2(10, y - 3, (size.x - 20) * v, 6), UiSkin.BONE)
		var x := 10.0 + (size.x - 20) * v
		UiSkin.plate(self, Rect2(x - 7, y - 11, 14, 22), UiSkin.TEXT, UiSkin.BG, 4)


## Darkens the game behind a menu in the middle of the screen, and keeps that menu centred.
class Shade extends CenterContainer:
	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(UiSkin.BG, 0.72))
