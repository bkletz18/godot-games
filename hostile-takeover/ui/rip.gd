class_name UiRip
extends Control
## A pack in your hands: drag across the top to tear it (or press the button), three cards lie face down, you turn them over, the last is the good one.
## The host rolls what is in it when the wrapper tears, and the cards are in your bag from then on: closing this at any time loses nothing.

const PACK := Vector2(264, 384)
const TEAR := 0.080                    # the part of the wrapper that comes off
const WAIT := 4.0                      # seconds for the host's answer

var ui: UiRoot
var pack := {}                         # the one in your hands
var phase := ""                        # "hold", "wait", "deal"
var torn := 0.0
var _drag := -1.0
var _t := 0.0
var _since := 0.0
var _cards: Array[UiCard] = []
var _open: Array[bool] = []
var _got: Array = []
var _bits: Array[Dictionary] = []      # shreds and sparks: {"p","v","c","r","life","s","spin"}
var _pic: Wrapper
var _strip: Wrapper
var _title := UiSkin.name_lab("", 44)
var _line := UiSkin.lab("", UiSkin.DIM, 16)
var _go: UiW.Btn
var _later: UiW.Btn
var _keys: HBoxContainer
var _rng := RandomNumberGenerator.new()
var _had := {}                         # what you had before: id -> levels in all
var _shake := 0.0
var due := 0.0                         # seconds left in which a pack may still open by itself
var _due_id := 0


func _init(ui_: UiRoot) -> void:
	ui = ui_
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for l: Label in [_title, _line]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
	_pic = Wrapper.new(self, false)
	_strip = Wrapper.new(self, true)
	add_child(_pic)
	add_child(_strip)
	_go = UiW.Btn.new("", _press, "go").big(240)
	_later = UiW.Btn.new("Later", func() -> void: close())
	_later.custom_minimum_size.y = 44
	_keys = UiSkin.row([_go, _later], 12)
	add_child(_keys)


func fresh() -> void:
	due = 0.0
	visible = false
	phase = ""
	_clear()


func _clear() -> void:
	for c in _cards:
		c.queue_free()
	_cards.clear()
	_open.clear()
	_got = []


## id 0: the best pack you have
func open(id := 0) -> void:
	var list := Packs.of(ui.my())
	if list.is_empty():
		return
	pack = list[0]
	for x: Dictionary in list:
		if int(x.id) == id:
			pack = x
	_clear()
	phase = "hold"
	torn = 0.0
	_drag = -1.0
	_since = 0.0
	visible = true
	_had = {}
	for c: Dictionary in SimDeck.every(ui.my()):
		_had[c.id] = int(_had.get(c.id, 0)) + int(c.lv)
	var tex: Texture2D = load("res://assets/cards/pack/%s_%s.webp" % [pack.get("world", "farm") if pack.get("world", "") in Packs.WORLDS else "farm", pack.kind])
	for w: Wrapper in [_pic, _strip]:
		w.tex = tex
		w.mat.set_shader_parameter("glow", _col())
		w.visible = true
		w.modulate.a = 1.0
	_words()
	Audio.cue("card")


func close() -> void:
	visible = false
	phase = ""
	ui._changed()


func _col() -> Color:
	return (Packs.KINDS[pack.kind].color as Color).lightened(0.2) if not pack.is_empty() else UiSkin.BONE


func _words() -> void:
	var k: Dictionary = Packs.KINDS[pack.kind]
	match phase:
		"hold", "wait":
			_title.text = String(k.title)
			_line.text = "Drag across the top to tear it open"
			_go.put("Rip it open")
			_later.visible = true
		"deal":
			var shut := _open.count(false)
			_title.text = "Turn them over" if shut > 0 else ("A Legendary card" if _got.any(func(c: Dictionary) -> bool: return Deck.tier(c.id) == 3) else "Yours to keep")
			_line.text = "The last one is always the better one" if shut > 0 else "They are in your hand now. Put them on your moves at headquarters"
			var more := Packs.of(ui.my()).size()
			_go.put("Turn over the next" if shut > 0 else ("Next pack, %d left" % more if more > 0 else "Build with them"))
			_later.visible = shut == 0
			_later.put("Close")
	if phase == "hold":
		_later.put("Later")


func _press() -> void:
	match phase:
		"hold":
			_tear()
		"deal":
			var i := _open.find(false)
			if i >= 0:
				_turn(i)
			elif not Packs.of(ui.my()).is_empty():
				ui.open_pack()
			else:
				close()
				ui.open("cards", "build")


func _tear() -> void:
	if phase != "hold":
		return
	var why := SimPacks.can_open(ui.state, ui.pid)
	if why != "":
		torn = 0.0
		ui.show_reply(why)
		return
	phase = "wait"
	_since = 0.0
	Audio.cue("rip")
	ui.cmd("pack", {"id": int(pack.id)})


func event(e: Dictionary) -> void:
	if e.get("kind", "") == "pack" and e.get("what", "") == "got" and e.get("from", "") == "box" and int(e.get("pid", 0)) == ui.pid:
		due = 3.0                          # the one out of a boss's box comes into your hands by itself, as soon as nothing is near
		_due_id = int(e.id)
	if e.get("kind", "") != "pack" or e.get("what", "") != "open" or int(e.get("pid", 0)) != ui.pid or not visible or int(e.get("id", 0)) != int(pack.get("id", -1)):
		return
	_got = e.cards
	phase = "deal"
	_since = 0.0
	torn = 1.0
	_shake = 1.0
	var at := _pack_box()
	for i in 46:
		var c := _col().lerp(Color.WHITE, _rng.randf() * 0.7)
		_bits.append({"p": at.position + Vector2(_rng.randf() * at.size.x, at.size.y * TEAR), "v": Vector2(_rng.randf_range(-260, 260), _rng.randf_range(-420, -60)), "c": c, "r": _rng.randf_range(2.0, 6.0), "life": _rng.randf_range(0.6, 1.4), "s": 700.0, "a": _rng.randf() * TAU})
	for i in _got.size():
		var c := UiCard.new(_got[i].id, 1, _card_w())
		c.flip = 1.0
		c.still = true
		c.modulate.a = 0.0
		c.bound = _got[i].get("bound", false)
		c.hit.connect(func() -> void: _turn(i))
		add_child(c)
		_cards.append(c)
		_open.append(false)
	_words()


func _turn(i: int) -> void:
	if phase != "deal" or i >= _cards.size() or _open[i] or _since < 0.75:
		return
	_open[i] = true
	var c := _cards[i]
	var t := Deck.tier(c.id)
	var tw := create_tween()
	if t >= 2:                             # it trembles first: something good is on the other side
		Audio.cue("ult_beat" if t == 3 else "lock")
		var x := c.pivot_offset
		c.pivot_offset = c.size * 0.5
		for k in (7 if t == 3 else 4):
			tw.tween_property(c, "rotation", 0.035 * (1 if k % 2 == 0 else -1), 0.05)
		tw.tween_property(c, "rotation", 0.0, 0.04)
		tw.tween_callback(func() -> void: c.pivot_offset = x)
	tw.tween_callback(func() -> void: Audio.cue(["card", "card", "card_2", "card_3"][t]))
	tw.tween_property(c, "flip", 0.5, 0.13).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func() -> void: _shine(i, t))
	tw.tween_property(c, "flip", 0.0, 0.30).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_callback(func() -> void:
		c.still = false
		c.mark = _news(i)
		c.get_child(1).queue_redraw()
		queue_redraw())
	_words()


## What this card means for what you have
func _news(i: int) -> String:
	var id: String = _got[i].id
	var had := int(_had.get(id, 0))
	return "New" if had == 0 else ("Raises yours" if had < Deck.LEVELS else "Spare")


func _shine(i: int, t: int) -> void:
	var at := _cards[i].get_rect().get_center()
	_shake = [0.0, 0.0, 0.5, 1.6][t]
	for k in [6, 14, 34, 110][t]:
		var a := _rng.randf() * TAU
		var c: Color = Deck.COLORS[t].lerp(Color.WHITE, _rng.randf() * 0.6) if t < 3 or k % 3 > 0 else Color.from_hsv(_rng.randf(), 0.55, 1.0)
		_bits.append({"p": at + Vector2(cos(a) * 60.0, sin(a) * 90.0), "v": Vector2(cos(a), sin(a)) * _rng.randf_range(80, 260 + 140 * t), "c": c, "r": _rng.randf_range(1.5, 3.0 + t), "life": _rng.randf_range(0.5, 1.0 + 0.35 * t), "s": 160.0, "a": _rng.randf() * TAU})


func _card_w() -> float:
	return clampf(minf(size.x * 0.22, (size.y - 250.0) / 1.4), 120.0, 270.0)


func _pack_box() -> Rect2:
	var k := clampf((size.y - 240.0) / PACK.y, 0.55, 1.3)
	return Rect2((size - PACK * k) * 0.5 + Vector2(0, 4), PACK * k)


func _process(dt: float) -> void:
	if due > 0.0:
		due -= dt
		if not visible and Packs.of(ui.my()).any(func(x: Dictionary) -> bool: return int(x.id) == _due_id) and SimPacks.can_open(ui.state, ui.pid) == "":
			due = 0.0
			ui.open_pack(_due_id)
	if not visible:
		return
	_t += dt
	_since += dt
	_shake = maxf(0.0, _shake - dt * 3.0)
	if phase == "wait":
		torn = minf(1.0, torn + dt * 5.0)
		if _since > WAIT:                  # no answer: it is still whole
			phase = "hold"
			torn = 0.0
	elif phase == "hold" and _drag < 0.0:
		torn = move_toward(torn, 0.0, dt * 3.0)
	for b in _bits:
		b.life -= dt
		b.v = (b.v as Vector2) * exp(-dt * 1.6) + Vector2(0, b.s * dt)
		b.p += b.v * dt
		b.a += dt * 6.0
	_bits = _bits.filter(func(b: Dictionary) -> bool: return b.life > 0.0)
	_place(dt)
	queue_redraw()


func _place(dt: float) -> void:
	var box := _pack_box()
	var jolt := Vector2(sin(_t * 71.0), cos(_t * 83.0)) * 7.0 * _shake
	var m := get_local_mouse_position()
	var lamp := ((m - box.position) / box.size).clamp(Vector2(-0.3, -0.3), Vector2(1.3, 1.3))
	var bob := Vector2(0, sin(_t * 1.6) * 5.0) if phase == "hold" else Vector2.ZERO
	var gone := clampf(_since / 0.45, 0.0, 1.0) if phase == "deal" else 0.0
	var turn := clampf((m.x - size.x * 0.5) / size.x, -0.5, 0.5) * 0.10
	for w: Wrapper in [_pic, _strip]:
		w.size = box.size
		w.position = box.position + bob + jolt
		w.pivot_offset = box.size * 0.5
		w.rotation = turn
		w.mat.set_shader_parameter("lamp", lamp)
		w.mat.set_shader_parameter("hot", torn)
		w.visible = phase != "" and gone < 1.0
	_pic.position.y += gone * gone * 260.0
	_pic.modulate.a = 1.0 - gone
	_strip.pivot_offset = Vector2(box.size.x, box.size.y * TEAR)
	_strip.rotation = turn + torn * 0.16 + gone * 1.4
	_strip.position += Vector2(torn * 6.0 + gone * 260.0, -torn * 10.0 - gone * 180.0)
	_strip.modulate.a = 1.0 - gone
	var w := _card_w()
	var gap := w * 1.28
	for i in _cards.size():
		var c := _cards[i]
		if not is_equal_approx(c._w, w):
			c.put_width(w)
		c.size = c.custom_minimum_size
		var k := clampf((_since - 0.15 - i * 0.12) / 0.45, 0.0, 1.0)
		k = 1.0 - pow(1.0 - k, 3.0)
		var from := size * 0.5 - c.size * 0.5
		var to := Vector2(size.x * 0.5 + (i - (_cards.size() - 1) * 0.5) * gap - w * 0.5, size.y * 0.5 - w * 0.7 + 4.0)
		c.position = from.lerp(to, k) + jolt * 0.5
		c.modulate.a = minf(1.0, k * 3.0)
	_title.size.x = size.x
	_title.position = Vector2(0, maxf(18.0, box.position.y - 104.0) if phase != "deal" else maxf(18.0, size.y * 0.5 - w * 0.7 - 112.0))
	_line.size.x = size.x
	_line.position = _title.position + Vector2(0, 50)
	var foot := (box.end.y if phase != "deal" else size.y * 0.5 + w * 0.7) + (56.0 if phase != "deal" else 52.0)
	_keys.size = _keys.get_combined_minimum_size()
	_keys.position = Vector2((size.x - _keys.size.x) * 0.5, minf(foot, size.y - 58.0))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(UiSkin.BG, 0.90))
	var mid := size * 0.5
	var c := _col()
	# the light behind what you hold: the pack's colour, then the colour of the best card that is turned over
	if phase == "deal":
		c = Color("6d4a3d")
		for i in _cards.size():
			if _open[i] and _cards[i].flip < 0.5:
				var t := Deck.tier(_cards[i].id)
				_rays(_cards[i].get_rect().get_center(), Deck.COLORS[t], [0.0, 0.10, 0.26, 0.55][t], _cards[i].size.y)
	else:
		_rays(mid, c, 0.22 + 0.5 * torn, size.y * 0.55)
		_odds()
	if phase in ["hold", "wait"]:
		var b := _pack_box()
		var y := b.position.y + b.size.y * TEAR
		if torn > 0.02:                    # what shines through the tear
			var x := b.position.x + b.size.x * torn
			for i in 4:
				draw_line(Vector2(b.position.x, y - i * 2.0), Vector2(x, y - i * 2.0), Color(c.lightened(0.5), 0.5 - i * 0.1), 5.0 + i * 6.0)
	if phase == "deal":
		for i in _cards.size():
			var r := _cards[i].get_rect()
			if _open[i] and _cards[i].flip < 0.2:
				var t := Deck.tier(_cards[i].id)
				draw_string(UiSkin.font("b"), Vector2(r.position.x, r.end.y + 30.0), Deck.TIERS[t], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, Deck.COLORS[t].lightened(0.15))
	for b in _bits:
		var s: float = b.r * minf(1.0, float(b.life) * 2.5)
		draw_set_transform(b.p, b.a, Vector2.ONE)
		draw_rect(Rect2(-s, -s * 0.6, s * 2.0, s * 1.2), Color(b.c, minf(1.0, b.life * 2.0)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _rays(at: Vector2, c: Color, much: float, r: float) -> void:
	if much <= 0.0:
		return
	for i in 14:
		var a := TAU * i / 14.0 + _t * 0.12
		var wide := 0.10 + 0.05 * sin(_t * 0.9 + i * 2.1)
		draw_polygon([at, at + Vector2.from_angle(a - wide) * r, at + Vector2.from_angle(a + wide) * r], [Color(c, much * 0.55), Color(c, 0.0), Color(c, 0.0)])
	for i in 6:
		draw_circle(at, r * (0.25 + 0.11 * i), Color(c, much * 0.05), true, -1.0, true)


## The chances, written out: two lines under each other beside the pack
func _odds() -> void:
	var k: Dictionary = Packs.KINDS[pack.kind]
	var box := _pack_box()
	var x := box.end.x + 44.0
	if x + 250.0 > size.x:
		return
	var f := UiSkin.font("b")
	var y := box.position.y + 96.0
	for row: Array in [["First two cards", k.odds], ["Last card", k.last]]:
		draw_string(f, Vector2(x, y), row[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiSkin.BONE)
		y += 24.0
		for t in Deck.TIERS.size():
			if int(row[1][t]) > 0:
				draw_circle(Vector2(x + 6, y - 5), 5.0, Deck.COLORS[t], true, -1.0, true)
				draw_string(UiSkin.font(""), Vector2(x + 20, y), Deck.TIERS[t], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiSkin.TEXT)
				draw_string(f, Vector2(x + 110, y), "%d%%" % int(row[1][t]), HORIZONTAL_ALIGNMENT_RIGHT, 44, 15, UiSkin.TEXT)
				y += 21.0
		y += 18.0


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		var b := _pack_box()
		if e.pressed and phase == "hold" and b.grow(40.0).has_point(e.position):
			_drag = e.position.x
		elif not e.pressed:
			_drag = -1.0
		accept_event()
	elif e is InputEventMouseMotion and _drag >= 0.0 and phase == "hold":
		var was := torn
		torn = clampf(absf(e.position.x - _drag) / (_pack_box().size.x * 0.75), 0.0, 1.0)
		if torn > was + 0.02:
			var b := _pack_box()
			_bits.append({"p": Vector2(b.position.x + b.size.x * torn, b.position.y + b.size.y * TEAR), "v": Vector2(_rng.randf_range(-90, 90), _rng.randf_range(-160, -30)), "c": _col().lightened(0.4), "r": 2.5, "life": 0.6, "s": 500.0, "a": 0.0})
		if torn >= 1.0:
			_drag = -1.0
			_tear()
		accept_event()


## One half of the wrapper: the strip that tears off, or the rest
class Wrapper extends Control:
	var tex: Texture2D
	var of_: UiRip
	var strip := false
	var mat := ShaderMaterial.new()

	func _init(r: UiRip, s: bool) -> void:
		of_ = r
		strip = s
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		mat.shader = preload("pack.gdshader")
		material = mat

	func _process(_d: float) -> void:
		if visible:
			queue_redraw()

	func _draw() -> void:
		if tex == null:
			return
		var t := tex.get_size()
		var cut := UiRip.TEAR
		if strip:
			draw_texture_rect_region(tex, Rect2(0, 0, size.x, size.y * cut), Rect2(0, 0, t.x, t.y * cut))
		else:
			draw_texture_rect_region(tex, Rect2(0, size.y * cut, size.x, size.y * (1.0 - cut)), Rect2(0, t.y * cut, t.x, t.y * (1.0 - cut)))
