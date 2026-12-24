class_name UiTitle
extends Control
## First screen: one question at a time. What do you want to do, then who are you, then go.

var ui: UiRoot
var _name: LineEdit
var _me: LineEdit                      # the player's own name: it is how a friend who dropped gets their seat back
var _addr: LineEdit
var _hint: Label
var _ceo := "banker"
var _boss := "repo"
var _rivals := 3
var _at := "main"
var _box: VBoxContainer
var _note: Label
var _note_box: Control
var _art: Texture2D
const NAMES: Array[String] = ["Grindstone Global", "Synergy & Sons", "Apex Extraction", "Limitless Holdings", "Bright Future Mining", "Good Neighbor Oil"]
const CEO_ICON := {"banker": "bank", "engineer": "make", "mage": "spells"}


func _init(ui_: UiRoot) -> void:
	ui = ui_


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists("res://assets/art/title.png"):
		_art = load("res://assets/art/title.png")
	_name = _edit(NAMES.pick_random(), "", 22)
	_me = _edit("", "Your name", 20)
	_addr = _edit("", "Code or address", 80)
	_addr.text_changed.connect(_typed)
	_addr.text_submitted.connect(func(_t: String) -> void: _join())
	_note = UiSkin.lab("", UiSkin.AMBER, 15, true)
	_note_box = UiSkin.row([UiW.Glyph.new("warn", 18, UiSkin.AMBER), _note], 8)
	_box = UiSkin.col([], 10)
	add_child(_box)
	UiRoot._place(_box, 0, 0, 0, 1, 64, 0, 624, 0)
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_fill()


static func _edit(text: String, ghost: String, most: int) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.placeholder_text = ghost
	e.max_length = most
	e.custom_minimum_size = Vector2(340, 42)
	e.add_theme_font_size_override("font_size", 16)
	return e


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiSkin.BG)
	var art := _art      # kept in a variable: a picture freed after drawing shows up white
	if art == null:
		return
	# Whole pixels only: the art fills the screen at 16:9 and is cropped, never squeezed, elsewhere.
	var k := maxf(size.x / art.get_width(), size.y / art.get_height())
	var d := art.get_size() * k
	draw_texture_rect(art, Rect2((size - d) * 0.5, d), false)
	var clear := Color(UiSkin.BG, 0.0)
	var mid := Color(UiSkin.BG, 0.9)
	for r: Array in [[0.0, 0.36, Color(UiSkin.BG, 0.95), mid], [0.36, 0.66, mid, clear]]:
		var a := size.x * float(r[0])
		var b := size.x * float(r[1])
		draw_polygon(PackedVector2Array([Vector2(a, 0), Vector2(b, 0), Vector2(b, size.y), Vector2(a, size.y)]), PackedColorArray([r[2], r[3], r[3], r[2]]))


static func gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Shows one page: main, solo, host, join or practice.
func page(id: String) -> void:
	_at = id
	_fill()


func _fill() -> void:
	for e: LineEdit in [_name, _me, _addr]:
		if e.get_parent():
			e.get_parent().remove_child(e)
	if _note_box.get_parent():
		_note_box.get_parent().remove_child(_note_box)
	for k in _box.get_children():
		_box.remove_child(k)
		k.queue_free()
	match _at:
		"solo", "host": _setup(_at)
		"join": _join_page()
		"practice": _practice()
		_: _main()
	_note_box.visible = _note.text != ""
	_box.add_child(_note_box)


func _main() -> void:
	var t := UiSkin.lab("HOSTILE\nTAKEOVER", UiSkin.TEXT, 64)
	t.add_theme_font_override("font", UiSkin.font("t"))
	t.add_theme_constant_override("line_spacing", -18)
	_box.add_child(t)
	_box.add_child(UiSkin.lab("The land is priceless. We made an offer.", UiSkin.TEAL, 17))
	_box.add_child(gap(10))
	var saved := false                    # only a game that can really be opened again
	if FileAccess.file_exists(UiRoot.SAVE):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(UiRoot.SAVE))
		saved = d is Dictionary and Sim.save_ok(d.get("sim")) == ""
	if saved:
		var open := UiW.Btn.new("With friends", func() -> void: choose("continue", true)).big(150, 62, 16)
		open.tooltip_text = "Opens your saved game, so friends can join it with a code"
		_box.add_child(UiSkin.row([_choice("play", "Continue", "Back to the company you left", func() -> void: choose("continue"), "go"), open], 8))
	_box.add_child(_choice("company", "New game", "You against computer-run companies", func() -> void: page("solo"), "" if saved else "go"))
	_box.add_child(_choice("people", "Play with friends", "Host a game, or join one", func() -> void: page("join")))
	_box.add_child(_choice("boss", "Fight a boss", "Practice for free, straight away", func() -> void: page("practice")))
	_box.add_child(gap(2))
	_box.add_child(UiSkin.row([_small("settings", "Settings", func() -> void: ui.open_settings("play")), _small("gear", "Keys", func() -> void: ui.open_settings("keys")), _small("quit", "Quit", func() -> void: choose("quit"))], 8))


func _choice(icon: String, name_: String, about: String, cb: Callable, kind := "") -> UiW.Btn:
	var b := UiW.Btn.new(name_, cb, kind).big(400, 62, 19)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	for s: String in ["normal", "hover", "pressed"]:       # room for the icon on the left, and the line below the name
		var box: StyleBoxFlat = b.get_theme_stylebox(s).duplicate()
		box.content_margin_left = 62
		box.content_margin_bottom = 24
		b.add_theme_stylebox_override(s, box)
	var g := UiW.Glyph.new(icon, 28, UiSkin.TEAL)
	g.position = Vector2(18, 17)
	g.size = Vector2(28, 28)
	b.add_child(g)
	var l := UiSkin.lab(about, UiSkin.DIM, 14)
	l.position = Vector2(62, 34)
	b.add_child(l)
	return b


func _small(icon: String, name_: String, cb: Callable) -> UiW.Btn:
	var b := UiW.Btn.new("     " + name_, cb)
	b.custom_minimum_size = Vector2(128, 40)
	b.set_meta("name", name_)
	var g := UiW.Glyph.new(icon, 18, UiSkin.DIM)
	g.position = Vector2(14, 11)
	g.size = Vector2(18, 18)
	b.add_child(g)
	return b


func _title(s: String, about: String) -> void:
	var h := UiSkin.lab(s, UiSkin.TEXT, 34)
	h.add_theme_font_override("font", UiSkin.font("t"))
	_box.add_child(h)
	_box.add_child(UiSkin.lab(about, UiSkin.DIM, 15))
	_box.add_child(gap(8))


func _buttons(go: UiW.Btn, back_to := "main") -> void:
	_box.add_child(gap(8))
	var r := UiSkin.row([UiW.Btn.new("Back", func() -> void: page(back_to)).big(110, 48)], 10)
	if go:
		r.add_child(go)
	_box.add_child(r)


## company: you found one (solo, host). A guest joins the host's company and only says who they are.
func _you(company := true) -> void:
	if company:
		_box.add_child(UiSkin.lab("Name of your company", UiSkin.DIM, 15))
		_name.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_box.add_child(_name)
		_box.add_child(gap(4))
	if not company or _at == "host":
		_box.add_child(UiSkin.lab("Your name. Use the same one to get your seat back later", UiSkin.DIM, 15))
		_me.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_box.add_child(_me)
		_box.add_child(gap(4))
	_box.add_child(UiSkin.lab("Who runs it" if company else "Your look", UiSkin.DIM, 15))
	var r := UiSkin.row([], 8)
	for id: String in Defs.CEOS:
		var on := id == _ceo
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UiSkin.box(Color("0f2526") if on else UiSkin.PANEL, UiSkin.TEAL if on else Color("39435a"), 14, 12, 2 if on else 1))
		p.custom_minimum_size = Vector2(184, 128)
		p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		p.add_child(UiSkin.col([UiSkin.row([UiW.Glyph.new(CEO_ICON.get(id, "people"), 22, UiSkin.TEAL if on else UiSkin.DIM), UiSkin.lab(Defs.CEOS[id]["title"], UiSkin.TEXT, 16, true)], 8), UiSkin.para(Defs.CEOS[id]["about"])], 6))
		p.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_ceo = id
				_fill.call_deferred())
		r.add_child(p)
	_box.add_child(r)


func _setup(what: String) -> void:
	if what == "solo":
		_title("New game", "Build a company and take over the others.")
	else:
		_title("Host a game", "You get a short code. Friends type it to join you.")
	_you()
	_box.add_child(gap(4))
	var c := UiSkin.lab(str(_rivals), UiSkin.TEXT, 22, true)
	c.custom_minimum_size.x = 40
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var set_ := func(d: int) -> void:
		_rivals = clampi(_rivals + d, 1, 7)
		c.text = str(_rivals)
	_box.add_child(UiSkin.row([UiSkin.lab("Computer-run rivals", UiSkin.DIM, 15), UiW.Btn.new("-", func() -> void: set_.call(-1)).big(44, 40, 20), c, UiW.Btn.new("+", func() -> void: set_.call(1)).big(44, 40, 20)], 10))
	_buttons(UiW.Btn.new("Start solo" if what == "solo" else "Start hosting", func() -> void: choose(what), "go").big(220, 48, 18), "main" if what == "solo" else "join")


func _join_page() -> void:
	_title("Play with friends", "One of you hosts and reads out a code. The others type it here.")
	_box.add_child(_choice("people", "Host a game", "Your friends join you", func() -> void: page("host")))
	_box.add_child(gap(8))
	_box.add_child(UiSkin.lab("Or join a game", UiSkin.DIM, 15))
	_box.add_child(UiSkin.row([_addr, UiW.Btn.new("Paste", _paste).big(90, 42), UiW.Btn.new("Join", _join, "go").big(110, 42)], 8))
	_hint = UiSkin.lab("", UiSkin.DIM)
	_box.add_child(_hint)
	_typed(_addr.text)
	_box.add_child(gap(4))
	_you(false)
	_buttons(null)


func _practice() -> void:
	_title("Fight a boss", "Nothing to lose here. It gets up again every time you do.")
	var won := UiFacts.beaten_here()
	var r := UiSkin.row([], 12)
	for id: String in UiFacts.BOSSES:
		var on: bool = _boss == id
		var p := PanelContainer.new()
		p.set_meta("boss", id)
		p.add_theme_stylebox_override("panel", UiSkin.box(Color("1b1430") if on else UiSkin.PANEL, UiSkin.VIOLET if on else Color("39435a"), 12, 12, 2 if on else 1))
		p.custom_minimum_size = Vector2(minf(196.0, (size.x - 100.0) / 4.0 - 12.0), 0)
		p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var state_ := UiSkin.row([UiW.Glyph.new("ok" if id in won else "todo", 16, UiSkin.TEAL if id in won else UiSkin.DIM), UiSkin.lab("Beaten" if id in won else "Not beaten yet", UiSkin.TEAL if id in won else UiSkin.DIM)], 6)
		p.add_child(UiSkin.col([UiSkin.face("foe_%s_idle" % id, 120), UiSkin.lab(UiFacts.boss_title(id), UiSkin.TEXT, 18, true), UiSkin.para(UiFacts.BOSSES[id]["short"]), state_], 6))
		p.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_boss = id
				_fill.call_deferred())
		r.add_child(p)
	_box.add_child(r)
	_box.add_child(gap(4))
	var tip := UiSkin.para("Guard with %s just before a hit lands: that is a parry. Red attacks can't be parried, so roll with %s." % [UiSkin.key("guard"), UiSkin.key("roll")], UiSkin.TEXT, 15)
	tip.custom_minimum_size.x = 520
	tip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_box.add_child(tip)
	_buttons(UiW.Btn.new("Fight %s" % UiFacts.boss_title(_boss).replace("The ", "the "), func() -> void: choose("practice"), "magic").big(260, 48, 18))


## Esc and right click go one page back.
func back() -> bool:
	if _at == "main":
		return false
	page("join" if _at == "host" else "main")
	return true


func say(why: String) -> void:
	_note.text = why
	_note_box.visible = why != ""


func refresh() -> void:
	_at = "main"
	_fill()


func _join() -> void:
	if _addr.text.strip_edges() == "":
		say("Type the code your friend reads out first")
	elif not good(_addr.text):
		say("That code isn't right. Check it letter by letter with your friend")
	else:
		choose("join")


## One click: what you copied goes in the box.
func _paste() -> void:
	var t := DisplayServer.clipboard_get().strip_edges()
	if t == "" or t.contains("\n") or t.length() > 80:
		say("There is no code to paste. Copy the one your friend sent you first")
		return
	say("")
	_addr.text = t
	_typed(t)


## A code that adds up, or something that looks like an address: a dot or a colon in it, or this computer's own name.
static func good(t: String) -> bool:
	t = t.strip_edges()
	return not JoinCode.read(t).is_empty() or t.contains(".") or t.contains(":") or t.to_lower() == "localhost"


## Says while you type whether the code is complete.
func _typed(t: String) -> void:
	if not is_instance_valid(_hint):
		return
	var yes := good(t)
	_hint.text = "That works. Press Join" if yes else ("A code looks like A6X42C-FCXH3B-W3EBYE" if t.strip_edges().length() < 18 else "Something in that code is wrong")
	_hint.add_theme_color_override("font_color", UiSkin.TEAL if yes else (UiSkin.DIM if t.strip_edges().length() < 18 else UiSkin.AMBER))


func choose(what: String, open := false) -> void:
	var n := _name.text.strip_edges()
	say("")
	if what != "menu":
		ui.practice = what == "practice"
	get_viewport().gui_release_focus()
	ui.hosting = what == "host" or open
	var info := {"name": n if n != "" else NAMES[0], "me": _me.text.strip_edges(), "ceo": _ceo, "rivals": _rivals, "boss": _boss}
	if open:
		info["open"] = true
	if what == "join":
		var t := _addr.text.strip_edges()
		info["code" if not JoinCode.read(t).is_empty() else "address"] = t
	ui.menu_choice.emit(what, info)


## The text boxes are only in the tree on pages that show them.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for e: LineEdit in [_name, _me, _addr]:
			if is_instance_valid(e) and e.get_parent() == null:
				e.free()
