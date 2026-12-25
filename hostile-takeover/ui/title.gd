class_name UiTitle
extends Control
## First screen: one question at a time. What do you want to do, then who are you, then go.
## Pages: main, slots (continue a saved game), solo, join (friends, step 1: host or join), host and who (step 2: who you are),
## klass (the last step of every new seat: your class), replace (the question before a new game takes a used slot), practice,
## learn (the lessons of ui/lessons.gd) and learn_klass (the class to learn, before the lesson about it).

const Hero := preload("res://view/hero.gd")
const Lessons := preload("res://ui/lessons.gd")
const UiSchool := preload("res://ui/school.gd")
const NAMES: Array[String] = ["Grindstone Global", "Synergy & Sons", "Apex Extraction", "Limitless Holdings", "Bright Future Mining", "Good Neighbor Oil"]
const CEO_ICON := {"banker": "bank", "engineer": "make", "mage": "spells"}
## How each character plays, in one line, and the drawn move that stands for it on its card.
const STYLE := {"banker": "Money first. Buy early and grow fast", "engineer": "A builder. The base does the heavy work", "mage": "A fighter. Spells from far away"}
const POSE := {"banker": ["f_idle", 0], "engineer": ["f_guard", 0], "mage": ["f_cast", 23]}
const KLASS_ICON := {"blade": "melee", "gun": "gun", "blast": "blast"}      # the same signs the fight uses (UiSiege.SIGNS)
const KLASS_COL := {"blade": Color("d9c0a0"), "gun": Color("ffb938"), "blast": Color("ff8a4a")}      # UiGear.FAM_COL
const KLASS_FIRST := "blade"           # the card that is lit when the page opens
const NEXT := "Next: your class"       # the button that leads to the class page
const KLASS_W := 198.0                 # a class card: a little wider than a character's, for "Explosives expert"
const KLASS_ART_PX := 84.0
const KLASS_GEAR_PX := 52.0            # the weapon beside the hero
const KLASS_ICON_PX := 22.0
const PRACTICE_ONLY: Array[String] = ["repo", "foreman", "board"]      # bosses that are not in the shared game
const ART_PART := Rect2i(60, 46, 120, 132)      # the part of a hero picture a card shows
const CARD_W := 184.0
const ART_PX := 80.0
const EDIT_W := 340.0
const EDIT_W_PAIR := 276.0            # two text boxes side by side on the host's page

var ui: UiRoot
var _name: LineEdit
var _me: LineEdit                      # the player's own name: it is how a friend who dropped gets their seat back
var _addr: LineEdit
var _hint: Label
var _ceo := "banker"
var _klass := KLASS_FIRST              # a Gear.STARTERS key
var _klass_for := "solo"               # what the class page finishes: "solo", "host" or "join"
var _pklass := KLASS_FIRST             # the class for a practice fight: a Gear.STARTERS key, or "" for none
var _boss := "repo"
var _rivals := 3
var _at := "main"
var _slot := 0                         # where a new game will be kept, 0 = not picked yet
var _slots: Array = []                 # Session.slots(), read again whenever the title comes up
var _pending := ""                     # "solo" or "host": what the replace question is about
var _slots_from := "main"              # the page Back leads to from the slots
var _box: VBoxContainer
var _note: Label
var _note_box: Control
var _figures: Array[TextureRect] = []      # the Foreman, the Warden and you, in ink, blood and bone
var _veil: Control                     # darkens the left side, where the words are
static var _hero_art := {}

## The title picture is made from art the game has: [picture or "hero", height as a part of the screen, middle x as a part of the width,
## how far its feet stand below the bottom edge (part of the height), darker than this is ink, brighter than this is bone]
const FIGURES := [["foe_foreman_idle", 0.86, 0.91, 0.02, 0.2, 0.5], ["foe_warden_idle", 1.14, 0.68, 0.1, 0.17, 0.42], ["hero", 0.46, 0.475, -0.02, 0.05, 0.2]]
const DUSK := Color("3a0c15")          # the red dusk behind the figures
const EDGE := 8.0                      # a page keeps this far from the top and the bottom
const VEIL := [0.3, 0.5]               # the dark over the left: solid up to here, gone by there (parts of the width)
const VEIL_WIDE := [0.62, 0.92]


func _init(ui_: UiRoot) -> void:
	ui = ui_


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for f: Array in FIGURES:
		var t := TextureRect.new()
		t.texture = hero_art("f_idle", 0) if f[0] == "hero" else (load("res://assets/art/%s.png" % f[0]) as Texture2D if ResourceLoader.exists("res://assets/art/%s.png" % f[0]) else null)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.material = UiSkin.tone(f[4], f[5], 0.0, 0.35)
		add_child(t)
		_figures.append(t)
	_veil = Control.new()
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.draw.connect(_draw_veil)
	add_child(_veil)
	resized.connect(_place_art)
	resized.connect(_fit_box)
	_place_art()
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
	_slots = Session.slots()
	_fill()


static func _edit(text: String, ghost: String, most: int) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.placeholder_text = ghost
	e.max_length = most
	e.custom_minimum_size = Vector2(EDIT_W, 42)
	e.add_theme_font_size_override("font_size", 16)
	return e


## Ink, with a red dusk low on the right where the figures stand.
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiSkin.BG)
	var a := size.x * 0.34
	draw_polygon(PackedVector2Array([Vector2(a, 0), Vector2(size.x, 0), size, Vector2(a, size.y)]), PackedColorArray([UiSkin.BG, Color("1c070c"), DUSK, UiSkin.BG]))
	draw_rect(Rect2(0, size.y - 3, size.x, 3), UiSkin.WAX)


func _place_art() -> void:
	for i in _figures.size():
		var f: Array = FIGURES[i]
		var t := _figures[i]
		if t.texture == null:
			continue
		var h := size.y * float(f[1])
		var w := h * t.texture.get_width() / float(t.texture.get_height())
		t.position = Vector2(size.x * float(f[2]) - w * 0.5, size.y * (1.0 + float(f[3])) - h).round()
		t.size = Vector2(w, h).round()
	if _veil:
		_veil.queue_redraw()


## A page taller than the screen (a small window with big menus) is shown smaller, whole, rather than cut.
func _fit_box() -> void:
	var need := _box.get_combined_minimum_size().y
	var k := minf(1.0, (size.y - EDGE * 2.0) / maxf(need, 1.0))
	_box.scale = Vector2(k, k)
	_box.pivot_offset = Vector2.ZERO
	if k < 1.0:
		_box.position.y = EDGE
		_box.size.y = need
	else:
		UiRoot._place(_box, 0, 0, 0, 1, 64, 0, 624, 0)


func _draw_veil() -> void:
	var clear := Color(UiSkin.BG, 0.0)
	var mid := Color(UiSkin.BG, 0.9)
	var wide := _at != "main"            # pages with cards need more of the dark
	for r: Array in [[0.0, VEIL_WIDE[0] if wide else VEIL[0], Color(UiSkin.BG, 0.96), mid], [VEIL_WIDE[0] if wide else VEIL[0], VEIL_WIDE[1] if wide else VEIL[1], mid, clear]]:
		var a := size.x * float(r[0])
		var b := size.x * float(r[1])
		_veil.draw_polygon(PackedVector2Array([Vector2(a, 0), Vector2(b, 0), Vector2(b, size.y), Vector2(a, size.y)]), PackedColorArray([r[2], r[3], r[3], r[2]]))
	_veil.draw_polygon(PackedVector2Array([Vector2(0, size.y * 0.72), Vector2(size.x, size.y * 0.72), size, Vector2(0, size.y)]), PackedColorArray([clear, clear, Color(UiSkin.BG, 0.85), Color(UiSkin.BG, 0.85)]))


static func gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Shows one page, see the list at the top.
func page(id: String) -> void:
	if id in ["solo", "host"] and not _at in ["replace", "solo", "host", "klass"]:
		_slot = _free_slot()
	if id != _at:
		_note.text = ""                   # a warning belongs to the page it was given on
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
		"who": _who_page()
		"klass": _klass_page()
		"slots": _slots_page()
		"replace": _replace_page()
		"practice": _practice()
		"learn": _learn_page()
		"learn_klass": _learn_klass()
		_: _main()
	_note_box.visible = _note.text != ""
	_box.add_child(_note_box)
	if _veil:
		_veil.queue_redraw()
	_fit_box.call_deferred()


func _main() -> void:
	var t := UiSkin.name_lab(shown_name(), 104, UiSkin.TITLE_RED)      # the one place the title red is used
	t.add_theme_constant_override("line_spacing", -22)
	_box.add_child(t)
	_box.add_child(UiSkin.lab("The land is priceless. We made an offer.", UiSkin.BONE, 18, true))
	_box.add_child(gap(10))
	var last := {}                        # the newest game that can really be opened again
	for d: Dictionary in _slots:
		if d.ok and (last.is_empty() or int(d.when) > int(last.when)):
			last = d
	var saved := not last.is_empty()
	if saved:
		_box.add_child(_choice("play", "Continue", "%s, %s" % [last.name, Session.played(last.t).to_lower()], func() -> void: _open_slots("main"), "go"))
	var done := UiSchool.done_list()
	var fresh := not saved and done.is_empty()      # nobody has played here yet: the lessons are the way in
	var learn := _choice("skills", "Learn to play", "Short lessons, one thing at a time. Start with fighting" if done.is_empty() else "%d of %d lessons done" % [done.size(), Lessons.LIST.size()] if done.size() < Lessons.LIST.size() else "All lessons done. Look something up again", func() -> void: page("learn"), "go" if fresh else "")
	if fresh:
		_box.add_child(learn)
	_box.add_child(_choice("company", "New game", "Alone, against what holds the land", func() -> void: page("solo"), "" if saved or fresh else "go"))
	_box.add_child(_choice("people", "Play with friends", "Host or join: one company, up to 4 of you", func() -> void: page("join")))
	if not fresh:
		_box.add_child(learn)
	_box.add_child(_choice("boss", "Fight a boss", "Practice for free, straight away", func() -> void: page("practice")))
	_box.add_child(gap(2))
	_box.add_child(UiSkin.row([_small("settings", "Settings", func() -> void: ui.open_settings("play")), _small("gear", "Keys", func() -> void: ui.open_settings("keys")), _small("quit", "Quit", func() -> void: choose("quit"))], 8))


## The name as the title page prints it: blackletter capitals can't be read in a row, so only the first letters are.
static func shown_name(name_ := "") -> String:
	var out: Array[String] = []
	for line in name_lines(name_).split("\n"):
		var words: Array[String] = []
		for w in line.split(" ", false):
			words.append(w.left(1) + w.substr(1).to_lower())
		out.append(" ".join(words))
	return "\n".join(out)


## The game's name in capitals on two lines, as the title page shows it. The name itself lives in project.godot (Session.game_name).
static func name_lines(name_ := "") -> String:
	var words := (name_ if name_ != "" else Session.game_name()).to_upper().split(" ", false)
	var all := " ".join(words)
	var top := ""
	var i := 0
	while i < words.size() - 1 and top.length() * 2 < all.length() - 1:
		top += (" " if top != "" else "") + words[i]
		i += 1
	return top + ("\n" if top != "" else "") + " ".join(words.slice(i))


func _choice(icon: String, name_: String, about: String, cb: Callable, kind := "") -> UiW.Btn:
	var b := UiW.Btn.new(name_, cb, kind).big(400, 62, 19)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	for s: String in ["normal", "hover", "pressed"]:       # room for the icon on the left, and the line below the name
		var box: StyleBox = b.get_theme_stylebox(s).duplicate()
		box.content_margin_left = 62
		box.content_margin_bottom = 26
		b.add_theme_stylebox_override(s, box)
	var g := UiW.Glyph.new(icon, 28, UiSkin.BONE)
	g.position = Vector2(18, 15)
	g.size = Vector2(28, 28)
	b.add_child(g)
	var l := UiSkin.lab(about, Color("e6c9a8") if kind == "go" else UiSkin.DIM, 14)
	l.position = Vector2(62, 31)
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
	_box.add_child(UiSkin.name_lab(s, 56))
	_box.add_child(UiSkin.lab(about, UiSkin.DIM, 15))
	_box.add_child(gap(8))


func _buttons(go: UiW.Btn, back_to := "main") -> void:
	_box.add_child(gap(8))
	var r := UiSkin.row([UiW.Btn.new("Back", func() -> void: page(back_to)).big(110, 48)], 10)
	if go:
		r.add_child(go)
	_box.add_child(r)


# ---------------------------------------------------------------- save slots

func _open_slots(from: String) -> void:
	_slots_from = from
	page("slots")


## The first empty slot, or 0 when all three hold a game: then the player has to pick which one goes.
func _free_slot() -> int:
	for d: Dictionary in _slots:
		if not d.used:
			return int(d.slot)
	return 0


static func slot_line(d: Dictionary) -> String:
	if not d.used:
		return "Empty"
	if not d.ok:
		return "A game that can't be opened"
	return "%s\n%s\n%s" % [d.name, Session.played(d.t), d.region]


## Continue: the three slots, each with what it holds.
func _slots_page() -> void:
	_title("Saved games", "Each slot keeps one company. The game saves by itself into the slot you play in.")
	for d: Dictionary in _slots:
		var n := int(d.slot)
		var p := PanelContainer.new()
		p.set_meta("slot", n)
		p.add_theme_stylebox_override("panel", UiSkin.box(UiSkin.PANEL, Color("54403a"), 14, 10))
		p.custom_minimum_size = Vector2(560, 84)
		p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var words := UiSkin.col([UiSkin.lab("Slot %d" % n, UiSkin.DIM, 13)], 1)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var r := UiSkin.row([words], 8)
		if d.ok:
			words.add_child(UiSkin.lab(d.name, UiSkin.TEXT, 18, true))
			words.add_child(UiSkin.lab("%s   %s%s" % [Session.played(d.t), d.region, "   %d players" % int(d.crew) if int(d.crew) > 1 else ""], UiSkin.BONE, 14))
			var go := UiW.Btn.new("Continue", func() -> void: _continue(n, false), "go").big(120, 44)
			var open := UiW.Btn.new("With friends", func() -> void: _continue(n, true)).big(130, 44)
			open.tooltip_text = "Opens this game so friends can join it with a code"
			for b: UiW.Btn in [go, open]:
				b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				b.set_meta("slot", n)
				r.add_child(b)
		elif d.used:
			words.add_child(UiSkin.lab("A game that can't be opened", UiSkin.AMBER, 16, true))
			var why := UiSkin.para(String(d.why), UiSkin.DIM, 13)
			why.custom_minimum_size.x = 500
			words.add_child(why)
		else:
			words.add_child(UiSkin.lab("Empty", UiSkin.DIM, 18, true))
			words.add_child(UiSkin.lab("A new game can start here", UiSkin.DIM, 14))
		p.add_child(r)
		_box.add_child(p)
	_buttons(null, _slots_from)


func _continue(n: int, open: bool) -> void:
	_slot = n
	choose("continue", open)


## On the new game pages: which slot the new game goes into.
func _slot_row() -> void:
	_box.add_child(UiSkin.lab("Save slot" if _slot > 0 else "Save slot. All three are full, so pick the one to replace", UiSkin.DIM if _slot > 0 else UiSkin.AMBER, 15))
	var r := UiSkin.row([], 8)
	for d: Dictionary in _slots:
		var n := int(d.slot)
		var on := n == _slot
		var p := PanelContainer.new()
		p.set_meta("slot", n)
		p.add_theme_stylebox_override("panel", UiSkin.box(Color("2a1016") if on else UiSkin.PANEL, UiSkin.BONE if on else Color("54403a"), 12, 8, 2 if on else 1))
		p.custom_minimum_size = Vector2(CARD_W, 0)
		p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var what := UiSkin.lab(slot_line(d).replace("\n", ", ") if d.used else "Empty", UiSkin.TEXT if d.used else UiSkin.DIM, 13)
		what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		what.custom_minimum_size.x = CARD_W - 26.0
		p.add_child(UiSkin.col([UiSkin.lab("Slot %d%s" % [n, "  will be replaced" if on and d.used else ""], UiSkin.AMBER if on and d.used else UiSkin.BONE if on else UiSkin.DIM, 13, true), what], 2))
		p.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_slot = n
				_fill.call_deferred())
		r.add_child(p)
	_box.add_child(r)


## Start was pressed on a new game page. A used slot is asked about first.
func _start(what: String) -> void:
	if _slot < 1:
		say("Pick a save slot first")
		return
	if _slots[_slot - 1].used:
		_pending = what
		page("replace")
	else:
		choose(what)


func _replace_page() -> void:
	var d: Dictionary = _slots[clampi(_slot, 1, _slots.size()) - 1]
	_title("Replace this saved game?", "A slot keeps one company.")
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiSkin.box(UiSkin.PANEL, UiSkin.AMBER, 14, 12))
	p.custom_minimum_size.x = 560
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var held := UiSkin.lab("Slot %d holds %s" % [_slot, "%s: %s, %s" % [d.name, Session.played(d.t).to_lower(), d.region] if d.ok else "a game that can't be opened"], UiSkin.TEXT, 17, true)
	held.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	held.custom_minimum_size.x = 520
	p.add_child(UiSkin.col([UiSkin.row([UiW.Glyph.new("warn", 22, UiSkin.AMBER), held], 10), UiSkin.para("Your new game takes its place. The old one is gone for good.", UiSkin.AMBER, 15)], 6))
	_box.add_child(p)
	_box.add_child(gap(8))
	var keep := UiW.Btn.new("Keep it", func() -> void: page("klass"), "go").big(220, 48, 18)
	var gone := UiW.Btn.new("Replace it", func() -> void: choose(_pending), "bad").big(150, 48)
	_box.add_child(UiSkin.row([keep, gone], 10))


# ---------------------------------------------------------------- who you are

## One picture of the hero out of the big sheet, in the first player colour. All three characters wear the same coat: what differs is how they play.
static func hero_art(clip: String, frame: int) -> Texture2D:
	var key := "%s|%d" % [clip, frame]
	if _hero_art.has(key):
		return _hero_art[key]
	var out: Texture2D = null
	if ResourceLoader.exists("res://assets/art/hero.json") and ResourceLoader.exists("res://assets/art/hero.png"):
		var d: Dictionary = (load("res://assets/art/hero.json") as JSON).data
		var sheet := (load("res://assets/art/hero.png") as Texture2D).get_image()
		if sheet.is_compressed():
			sheet.decompress()
		var tone: Color = Defs.COLORS[0]
		var inks: Array[Color] = [Color.TRANSPARENT]
		for i in Hero.INK.size():          # the same colours view/hero.gd gives the fighter in the world
			var c := Color(Hero.INK[i])
			if i + 1 in Hero.TEALS:
				c = Color.from_hsv(tone.h, minf(c.s, tone.s * 1.15), c.v * (1.0 if tone.h > 0.4 else 1.12))
			elif i < 20:
				c = c.darkened(0.2)
			inks.append(c)
		var c0: Array = d.clips.get(clip, [0, 1])
		var i := int(c0[0]) + clampi(frame, 0, int(c0[1]) - 1)
		var b: Array = d.box[i]
		var at: Array = d.at[i]
		var im := Image.create_empty(ART_PART.size.x, ART_PART.size.y, false, Image.FORMAT_RGBA8)
		for y in int(b[3]):
			for x in int(b[2]):
				var q := Vector2i(int(b[0]) + x, int(b[1]) + y) - ART_PART.position
				if q.x >= 0 and q.y >= 0 and q.x < ART_PART.size.x and q.y < ART_PART.size.y:
					var v := sheet.get_pixel(int(at[0]) + x, int(at[1]) + y).r8
					if v > 0 and v < inks.size():
						im.set_pixelv(q, inks[v])
		out = ImageTexture.create_from_image(im)
	_hero_art[key] = out
	return out


## The hero in the outfit of a class, for its card. Without a picture of it: the hero as he fights with that class.
static func class_art(id: String) -> Texture2D:
	var path := "res://assets/art/class_%s.png" % id
	return load(path) as Texture2D if ResourceLoader.exists(path) else hero_art(Gear.STARTERS[id].art[0], Gear.STARTERS[id].art[1])


## One character: the drawn hero, the name, how it plays and what it gives. The weapon comes with the class, on the next page.
func _character(id: String, guest: bool) -> Control:
	var on := id == _ceo
	var p := PanelContainer.new()
	p.set_meta("ceo", id)
	p.add_theme_stylebox_override("panel", UiSkin.box(Color("2a1016") if on else UiSkin.PANEL, UiSkin.BLOOD if on else UiSkin.LINE, 12, 10, 2))
	p.custom_minimum_size = Vector2(CARD_W, 0)
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var art := TextureRect.new()
	art.texture = hero_art(POSE[id][0], POSE[id][1])
	art.custom_minimum_size = Vector2(ART_PX, ART_PX)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.modulate = Color.WHITE if on else Color(0.8, 0.8, 0.8)
	var style := UiSkin.para(STYLE[id], UiSkin.TEXT, 13)
	var perk := UiSkin.para(Defs.CEOS[id]["about"].replace("you start", "the company starts").replace("you build", "the company builds") if guest else Defs.CEOS[id]["about"], UiSkin.DIM, 12)      # a guest's bonus counts for the company too (Sim.perk)
	for l: Label in [style, perk]:
		l.custom_minimum_size.x = CARD_W - 22.0
	p.add_child(UiSkin.col([art, UiSkin.row([UiW.Glyph.new(CEO_ICON.get(id, "people"), 18, UiSkin.BONE if on else UiSkin.DIM), UiSkin.lab(Defs.CEOS[id]["title"], UiSkin.TEXT, 16, true)], 6), style, perk], 3))
	p.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_ceo = id
			_fill.call_deferred())
	return p


## company: you found one (solo, host). A guest joins the host's company and only says who they are.
func _you(company := true) -> void:
	var pair := company and _at == "host"      # the host names the company and themselves: side by side, so the page stays on the screen
	for e: LineEdit in [_name, _me]:
		e.custom_minimum_size.x = EDIT_W_PAIR if pair else EDIT_W
		e.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if pair:
		_me.tooltip_text = "Use the same name next time to get your seat back"
		_box.add_child(UiSkin.row([UiSkin.col([UiSkin.lab("Name of your company", UiSkin.DIM, 15), _name], 6), UiSkin.col([UiSkin.lab("Your name", UiSkin.DIM, 15), _me], 6)], 8))
	elif company:
		_box.add_child(UiSkin.lab("Name of your company", UiSkin.DIM, 15))
		_box.add_child(_name)
	else:
		_box.add_child(UiSkin.lab("Your name. Use the same one to get your seat back later", UiSkin.DIM, 15))
		_box.add_child(_me)
	_box.add_child(UiSkin.lab("Character", UiSkin.DIM, 15))
	var r := UiSkin.row([], 8)
	for id: String in Defs.CEOS:
		r.add_child(_character(id, not company))
	_box.add_child(r)


func _setup(what: String) -> void:
	if what == "solo":
		_title("New game", "One company in a land that is already taken. Take it back, region by region.")
	else:
		_title("Host a game", "Step 2 of 3: who you are. You get a short code, and up to 3 friends join your company with it.")
	_you()
	_slot_row()
	_buttons(UiW.Btn.new(NEXT, func() -> void: _to_klass(what), "go").big(220, 48, 18), "main" if what == "solo" else "join")


## Friends, step 1: host or join. Joining asks for the code here, who you are comes on the next page.
func _join_page() -> void:
	_title("Play with friends", "Step 1 of 3: host or join. One company, up to 4 of you.")
	_box.add_child(_choice("people", "Host a game", "You get a code to read out to your friends", func() -> void: page("host")))
	if _slots.any(func(d: Dictionary) -> bool: return d.ok):
		_box.add_child(_choice("play", "Host a saved game", "Open a company you already have to friends", func() -> void: _open_slots("join")))
	_box.add_child(gap(8))
	_box.add_child(UiSkin.lab("Or join a game. Type the code your host reads out", UiSkin.DIM, 15))
	_box.add_child(UiSkin.row([_addr, UiW.Btn.new("Paste", _paste).big(90, 42), UiW.Btn.new("Join", _join, "go").big(110, 42)], 8))
	_hint = UiSkin.lab("", UiSkin.DIM)
	_box.add_child(_hint)
	_typed(_addr.text)
	_buttons(null)


## Friends, step 2 for a guest: name and character.
func _who_page() -> void:
	_title("Join a game", "Step 2 of 3: who you are. You join your host's company.")
	_you(false)
	_buttons(UiW.Btn.new(NEXT, func() -> void: _to_klass("join"), "go").big(220, 48, 18), "join")


# ---------------------------------------------------------------- your class

## From the page about who you are to the class page. A new game needs its save slot first.
func _to_klass(what: String) -> void:
	if what != "join" and _slot < 1:
		say("Pick a save slot first")
		return
	_klass_for = what
	page("klass")


## One thing you start with: its picture and its name.
static func _starts_with(icon: String, name_: String, lit: bool) -> Control:
	var l := UiSkin.lab(name_, UiSkin.TEXT if lit else UiSkin.DIM, 13)
	l.clip_text = true
	l.custom_minimum_size.x = KLASS_W - 22.0 - KLASS_ICON_PX - 6.0
	var r := UiSkin.row([UiSkin.icon(icon, KLASS_ICON_PX), l], 6)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## One class: a still of the hero, the name, how it plays, what you start with, what works at once and what four items add.
func _klass_card(id: String) -> Control:
	var on := id == _klass
	var s: Dictionary = Gear.STARTERS[id]
	var col: Color = KLASS_COL.get(id, UiSkin.BONE)
	var p := PanelContainer.new()
	p.set_meta("klass", id)
	p.add_theme_stylebox_override("panel", UiSkin.box(Color("2a1016") if on else UiSkin.PANEL, UiSkin.BLOOD if on else UiSkin.LINE, 12, 10, 2))
	p.custom_minimum_size = Vector2(KLASS_W, 0)
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var art := TextureRect.new()
	art.texture = class_art(id)
	art.custom_minimum_size = Vector2(KLASS_ART_PX, KLASS_ART_PX)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.modulate = Color.WHITE if on else Color(0.8, 0.8, 0.8)
	var tool := UiSkin.icon("gear_" + String(s.gun if s.gun != "" else s.weapon), KLASS_GEAR_PX)      # the weapon, big, beside the hero
	tool.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tool.modulate = art.modulate
	var top := UiSkin.row([art, tool], 10)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var kids: Array = [top, UiSkin.row([UiW.Glyph.new(KLASS_ICON.get(id, "people"), 18, col if on else UiSkin.DIM), UiSkin.lab(Gear.FAMILIES[id].title, UiSkin.TEXT, 16, true)], 6)]
	var play := UiSkin.para(s.play, UiSkin.TEXT, 13)
	kids.append(play)
	kids.append(UiSkin.lab("You start with", UiSkin.BONE if on else UiSkin.DIM, 12, true))
	if Gear.WEAPONS.has(s.weapon):
		kids.append(_starts_with("gear_" + s.weapon, Gear.WEAPONS[s.weapon].title, on))
	if Gear.GUNS.has(s.gun):
		kids.append(_starts_with("gear_" + s.gun, Gear.GUNS[s.gun].title, on))
	for k: String in s.kit:
		kids.append(_starts_with("icon_k_" + k, Gear.KIT[k].title, on))
	for g: String in s.goods:
		kids.append(_starts_with("icon_" + g, "%d %s" % [int(s.goods[g]), String(Defs.GOODS[g].title).to_lower()], on))
	var first := UiSkin.para("From the start: %s" % s.start, UiSkin.TEXT if on else UiSkin.DIM, 12)
	var later := UiSkin.para("Later, with four items: %s" % s.four, UiSkin.DIM, 12)
	kids.append(first)
	kids.append(later)
	for l: Label in [play, first, later]:
		l.custom_minimum_size.x = KLASS_W - 22.0
	p.add_child(UiSkin.col(kids, 3))
	p.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_klass = id
			_fill.call_deferred())
	return p


## The last step of every new seat, alone, hosting or joining: three cards, then go.
func _klass_page() -> void:
	var what := _klass_for
	if what == "solo":
		_title("Pick your class", "It decides the weapon and the two items you start with.")
	elif what == "host":
		_title("Host a game", "Step 3 of 3: your class. It decides the weapon and the two items you start with.")
	else:
		_title("Join a game", "Step 3 of 3: your class. It decides the weapon and the two items you start with.")
	var r := UiSkin.row([], 8)
	for id: String in Gear.STARTERS:
		r.add_child(_klass_card(id))
	_box.add_child(r)
	var free := UiSkin.para("Your class is yours from the first minute. Items you make in your factory unlock its stronger powers. You can change class at headquarters."
		+ ("" if what == "solo" else " Two of the same class is fine, but a mix is stronger."), UiSkin.DIM, 13)
	free.custom_minimum_size.x = KLASS_W * 3.0 + 16.0
	free.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_box.add_child(free)
	var go := UiW.Btn.new({"solo": "Start solo", "host": "Start hosting"}.get(what, "Join the game"), (func() -> void: _start(what)) if what != "join" else _join, "go").big(220, 48, 18)
	_buttons(go, {"solo": "solo", "host": "host"}.get(what, "who"))


# ---------------------------------------------------------------- learning

const LESSON_W := 330.0


## The lessons, in the order that builds up. Any of them can be played on its own, and again.
func _learn_page() -> void:
	var done := UiSchool.done_list()
	_title("Learn to play", "A few minutes each. You do everything yourself, nothing is saved and nothing can go wrong.")
	var next := ""
	for l: Dictionary in Lessons.LIST:
		if next == "" and not l.id in done:
			next = l.id
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 8)
	for i in Lessons.LIST.size():
		var l: Dictionary = Lessons.LIST[i]
		var b := _choice(l.icon, "%d  %s" % [i + 1, l.title], l.about, func() -> void: learn(l.id), "go" if l.id == next else "")
		b.custom_minimum_size.x = LESSON_W
		b.set_meta("lesson", l.id)
		if l.id in done:
			var ok := UiW.Glyph.new("ok", 20, UiSkin.BONE)
			ok.position = Vector2(LESSON_W - 34.0, 8)
			ok.size = Vector2(20, 20)
			b.add_child(ok)
		g.add_child(b)
	_box.add_child(g)
	_buttons(null)


## Starts a lesson. The one about your class asks first which class.
func learn(id: String) -> void:
	if id == "klass" and _at != "learn_klass":
		page("learn_klass")
		return
	get_viewport().gui_release_focus()
	ui.practice = false
	ui.hosting = false
	ui.menu_choice.emit("lesson", {"lesson": id, "klass": _klass if id == "klass" else UiSchool.SKILL})


func _learn_klass() -> void:
	_title("Which class?", "The lesson shows what this class does and how it grows. Try the others too.")
	var r := UiSkin.row([], 8)
	for id: String in Gear.STARTERS:
		r.add_child(_klass_card(id))
	_box.add_child(r)
	_buttons(UiW.Btn.new("Start the lesson", func() -> void: learn("klass"), "go").big(220, 48, 18), "learn")


func _practice() -> void:
	_title("Fight a boss", "Nothing to lose here. It gets up again every time you do.")
	var won := UiFacts.beaten_here()
	var r := UiSkin.row([], 12)
	for id: String in UiFacts.BOSSES:
		var on: bool = _boss == id
		var p := PanelContainer.new()
		p.set_meta("boss", id)
		p.add_theme_stylebox_override("panel", UiSkin.box(Color("2a1016") if on else UiSkin.PANEL, UiSkin.BLOOD if on else UiSkin.LINE, 12, 12, 2))
		p.custom_minimum_size = Vector2(minf(196.0, (size.x - 100.0) / 4.0 - 12.0), 0)
		p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var state_ := UiSkin.row([UiW.Glyph.new("ok" if id in won else "todo", 16, UiSkin.BONE if id in won else UiSkin.DIM), UiSkin.lab("Beaten" if id in won else "Not beaten yet", UiSkin.BONE if id in won else UiSkin.DIM)], 6)
		var tag := UiSkin.lab("Practice only" if id in PRACTICE_ONLY else "In the game", UiSkin.AMBER if id in PRACTICE_ONLY else UiSkin.BONE, 13, true)
		tag.tooltip_text = "You meet this one only here, not in the shared game" if id in PRACTICE_ONLY else "The one who holds the Iron Hills"
		tag.mouse_filter = Control.MOUSE_FILTER_PASS
		tag.set_meta("tag", id)
		p.add_child(UiSkin.col([UiSkin.face("foe_%s_idle" % id, 120), UiSkin.lab(UiFacts.boss_title(id), UiSkin.TEXT, 18, true), tag, UiSkin.para(UiFacts.BOSSES[id]["short"]), state_], 6))
		p.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_boss = id
				_fill.call_deferred())
		r.add_child(p)
	_box.add_child(r)
	_box.add_child(gap(4))
	# 5.7: the class you fight as, with its two starting items
	var pick := UiSkin.row([UiSkin.lab("Fight as", UiSkin.DIM, 15, true)], 8)
	for id: String in Gear.STARTERS.keys() + [""]:
		var b := UiW.Btn.new(String(Gear.FAMILIES[id].title) if id != "" else "No class", func() -> void:
			_pklass = id
			_fill.call_deferred(), "on" if _pklass == id else "")
		b.set_meta("pklass", id)
		pick.add_child(b)
	_box.add_child(pick)
	var what_ := UiSkin.para(("%s. %s." % [Gear.STARTERS[_pklass].play, Gear.rank_text(_pklass, 1)]) if Gear.STARTERS.has(_pklass) else "No class powers. Sabre and pistol only.", UiSkin.DIM, 14)
	what_.custom_minimum_size.x = 520
	what_.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_box.add_child(what_)
	var tip := UiSkin.para("Guard with %s just before a hit lands: that is a parry. Red attacks can't be parried, so roll with %s." % [UiSkin.key("guard"), UiSkin.key("roll")], UiSkin.TEXT, 15)
	tip.custom_minimum_size.x = 520
	tip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_box.add_child(tip)
	_buttons(UiW.Btn.new("Fight %s" % UiFacts.boss_title(_boss).replace("The ", "the "), func() -> void: choose("practice"), "go").big(260, 48, 18))


## Esc and right click go one page back.
func back() -> bool:
	if _at == "main":
		return false
	page({"host": "join", "who": "join", "slots": _slots_from, "learn_klass": "learn", "replace": "klass", "klass": "who" if _klass_for == "join" else _klass_for}.get(_at, "main"))
	return true


func say(why: String) -> void:
	_note.text = why
	_note_box.visible = why != ""


func refresh() -> void:
	_at = "main"
	_slots = Session.slots()
	_fill()


func _join() -> void:
	if _addr.text.strip_edges() == "":
		say("Type the code your friend reads out first")
	elif not good(_addr.text):
		say("That code isn't right. Check it letter by letter with your friend")
	elif _at == "join":
		say("")
		page("who")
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
	_hint.add_theme_color_override("font_color", UiSkin.BONE if yes else (UiSkin.DIM if t.strip_edges().length() < 18 else UiSkin.AMBER))


func choose(what: String, open := false) -> void:
	var n := _name.text.strip_edges()
	say("")
	if what != "menu":
		ui.practice = what == "practice"
	get_viewport().gui_release_focus()
	ui.hosting = what == "host" or open
	var info := {"name": n if n != "" else NAMES[0], "me": _me.text.strip_edges(), "ceo": _ceo, "klass": _pklass if what == "practice" else _klass, "rivals": _rivals, "boss": _boss}
	if what in ["solo", "host", "continue"]:
		info["slot"] = clampi(_slot, 1, Session.SLOTS)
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
