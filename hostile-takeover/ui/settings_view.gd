class_name UiSettings
extends UiW.Shade
## Settings, from the title and from the pause menu. Every change is used and saved at once.

var ui: UiRoot
var _tab := "play"
var _ask := ""             # the action waiting for a new key
var _note := ""            # what the last key change took away
var _note_bad := false
var _panel: PanelContainer
var _scroll: ScrollContainer
var _main: VBoxContainer

const NAMES := {"move_up": "Walk up", "move_down": "Walk down", "move_left": "Walk left", "move_right": "Walk right", "attack": "Attack or shoot, and place", "heavy": "Heavy attack", "guard": "Guard and parry", "roll": "Roll",
	"swap": "Swap blade and gun", "shoot": "Quick shot, no swap", "reload": "Reload", "ultimate": "Ultimate", "draw": "Drawn attack (hold and draw)", "lock": "Lock on a target", "flask": "Drink a flask", "spell_1": "Spell 1", "spell_2": "Spell 2", "spell_3": "Spell 3", "spell_4": "Spell 4",
	"chapter": "Venture and goals", "mail": "Mail", "map": "Map of the world", "use": "Use, open the portal", "hunt": "Call creatures to hunt", "cannon": "Man the headquarters cannon", "ride": "Travel between the warp pad and headquarters", "orders": "Siege orders (hold)", "ping": "Ping a spot (hold: call the cannon)", "build": "Build", "market": "Market", "bank": "Company, on Bank", "stocks": "Stocks", "assets": "Company, on Buildings", "company": "Company", "gear": "Character, on Gear", "skills": "Character, on Skills", "mute": "Sound on or off", "fullscreen": "Full screen"}
const GUARD_ABOUT := {"key": "Guard is on F. Right click is the heavy attack", "click": "Guard is on right click. F is the heavy attack", "": "You gave guard a key of your own on the Keys page"}
const VERSUS_ONLY: Array[String] = ["stocks"]      # menus that have no button in the shared game
const GROUPS := [["Fight", ["attack", "heavy", "guard", "roll", "swap", "shoot", "reload", "ultimate", "draw", "lock", "flask", "spell_1", "spell_2", "spell_3", "spell_4"]],
	["Move", ["move_up", "move_down", "move_left", "move_right"]],
	["Menus", ["use", "hunt", "cannon", "ride", "orders", "ping", "build", "market", "bank", "stocks", "assets", "company", "gear", "skills", "chapter", "mail", "map"]], ["Other", ["mute", "fullscreen"]]]


func _init(ui_: UiRoot) -> void:
	super()
	ui = ui_
	visible = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	resized.connect(func() -> void:
		if visible:
			_fill())


func open(tab := "") -> void:
	if tab != "":
		_tab = tab
	_ask = ""
	_note = ""
	visible = true
	_fill()


func close() -> void:
	if _ask != "":
		_ask = ""
		_fill()
		return
	visible = false
	if ui._title.visible:
		ui._title.refresh()


func asking() -> bool:
	return visible and _ask != ""


func _fill() -> void:
	var at := _scroll.scroll_vertical if _scroll else 0
	for k in _panel.get_children():
		_panel.remove_child(k)
		k.queue_free()
	_panel.custom_minimum_size = Vector2(minf(760.0, size.x - 24.0), minf(690.0 if _tab == "keys" else 620.0, size.y - 24.0))
	var t := UiSkin.name_lab("Settings")
	var bar := UiSkin.row([], 0)
	for d: Array in [["play", "Game"], ["graphics", "Graphics"], ["sound", "Sound"], ["keys", "Keys"]]:
		var b := UiW.Btn.new(d[1], func() -> void:
			_tab = d[0]
			_ask = ""
			_fill.call_deferred(), "tab_on" if d[0] == _tab else "tab").wide()
		b.custom_minimum_size.y = 38
		bar.add_child(b)
	_main = UiSkin.col([], 4)
	_main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_main)
	var foot := UiSkin.row([], 10)
	match _tab:
		"sound": _sound()
		"graphics": _graphics()
		"keys": _keys(foot)
		_: _play()
	foot.add_child(UiSkin.grow(""))
	if _tab == "keys":
		foot.add_child(UiW.Btn.new("Reset all keys", func() -> void:
			Settings.reset_keys()
			UiRoot.ensure_keys()
			_note = "All keys are back to normal"
			_note_bad = false
			_ask = ""
			_changed(), "bad").big(0, 42, 14))
	foot.add_child(UiW.Btn.new("Done", close, "go").big(140, 42))
	_panel.add_child(UiSkin.col([UiSkin.row([UiW.Glyph.new("settings", 24, UiSkin.TEAL), t, UiSkin.grow(""), UiW.Tool.new("close", close, "Close. Right click or Esc does the same")], 10), bar, UiSkin.rule(), _scroll, foot], 10))
	_back.call_deferred(at)


func _back(at: int) -> void:
	await get_tree().process_frame
	if is_instance_valid(_scroll):
		_scroll.scroll_vertical = at


func _line(name_: String, about: String, right: Control) -> void:
	var v := UiSkin.col([UiSkin.lab(name_, UiSkin.TEXT, 15, true)], 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if about != "":
		v.add_child(UiSkin.para(about))
	var l := UiW.Line.new([v, right], Callable(), 12, 6)
	l.custom_minimum_size.y = 48
	_main.add_child(l)


func _switch(id: String, name_: String, about: String) -> void:
	_line(name_, about, UiW.Switch.new(bool(Settings.v(id)), func(on: bool) -> void: Settings.put(id, on)))


func _slide(id: String, name_: String, about: String) -> void:
	var num := UiSkin.num("%d%%" % roundi(float(Settings.v(id)) * 100.0), 50, UiSkin.TEXT, true)
	_line(name_, about, UiSkin.row([UiW.Slide.new(float(Settings.v(id)), func(v: float) -> void:
		Settings.put(id, v)
		num.text = "%d%%" % roundi(v * 100.0)), num], 8))


func _sound() -> void:
	_slide("volume", "Everything", "")
	_slide("music", "Music", "")
	_slide("sounds", "Sounds", "Hits, machines and menus")


## A row of buttons, one of them on: [[value, words]]
func _choice(id: String, name_: String, about: String, list: Array) -> void:
	var row := UiSkin.row([], 4)
	for e: Array in list:
		row.add_child(UiW.Btn.new(e[1], func() -> void:
			Settings.put(id, e[0])
			_fill.call_deferred(), "on" if Settings.v(id) == e[0] else ""))
	_line(name_, about, row)


func _graphics() -> void:
	var plus := Settings.plus()
	var lines := get_window().size.y
	_choice("quality", "Quality", {"low": "No shadows. For small or old graphics cards", "medium": "Moon shadows and more lamps", "high": "Lamps throw shadows too, dark corners, smooth edges", "ultra": "Everything, with mist that catches the light. For strong cards"}.get(Settings.v("quality"), ""),
		[["low", "Low"], ["medium", "Medium"], ["high", "High"], ["ultra", "Ultra"]])
	_choice("window", "Window", "Can stutter with vertical sync on some screens. Full screen runs more evenly" if Settings.v("window") == "exclusive" else "", [["window", "Window"], ["full", "Full screen"], ["exclusive", "Exclusive"]])
	if Settings.v("window") == "window":
		var most := DisplayServer.screen_get_size()
		var sizes := [["", "Free"]]
		for q: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]:
			if q.x <= most.x and q.y <= most.y:
				sizes.append(["%dx%d" % [q.x, q.y], "%d x %d" % [q.x, q.y] if sizes.size() < 2 else str(q.y)])
		_choice("resolution", "Window size", "", sizes)
	var s := Settings.scale_now(lines)
	_choice("render_scale", "World sharpness", "Now %d x %d. Menus and text are always drawn at full size" % [roundi(get_window().size.x * s), roundi(lines * s)],
		[[0.0, "Auto"], [0.5, "50%"], [0.67, "67%"], [0.77, "77%"], [0.9, "90%"], [1.0, "100%"]])
	if plus:
		_choice("upscaler", "Upscaler", "How a smaller picture is brought up to size", [["auto", "Auto"], ["fsr2", "FSR 2"], ["fsr1", "FSR 1"], ["plain", "Plain"]])
	_choice("shadows", "Shadows", "", [["auto", "By quality"], ["off", "Off"], ["low", "Low"], ["high", "High"]])
	_choice("fps_limit", "Frame limit", "", [[0, "None"], [60, "60"], [90, "90"], [120, "120"], [144, "144"], [240, "240"]])
	_switch("vsync", "Vertical sync", "No torn pictures, a little more delay")
	_switch("show_fps", "Show frame rate", "")
	if not plus:
		_line("Simple renderer", "This graphics card can't run the full one, so lamp shadows, dark corners, mist and FSR are missing", Control.new())


func _play() -> void:
	var sizes := UiSkin.row([], 4)
	for k: float in [0.8, 0.9, 1.0, 1.15, 1.3, 1.5]:
		sizes.add_child(UiW.Btn.new("%d%%" % roundi(k * 100.0), func() -> void:
			Settings.put("ui_scale", k)
			ui.apply_scale()
			_fill.call_deferred(), "on" if is_equal_approx(k, float(Settings.v("ui_scale"))) else ""))
	_line("Menu size", "", sizes)
	var fights := UiSkin.row([], 4)
	for id: String in ["easy", "normal", "hard"]:
		fights.add_child(UiW.Btn.new(id.capitalize(), func() -> void:
			Settings.put("fights", id)
			_fill.call_deferred(), "on" if Settings.v("fights") == id else ""))
	_line("Fights", {"easy": "Half damage, long parries, bosses with half health, 5 flasks", "normal": "Less damage, longer parries, weaker bosses, 4 flasks", "hard": "The original numbers. No mercy, 3 flasks"}.get(Settings.v("fights"), ""), fights)
	var way := Settings.guard_way()
	var guard := UiSkin.row([], 4)
	for e: Array in [["key", "F key"], ["click", "Right click"]]:
		var b := UiW.Btn.new(e[1], func() -> void:
			Settings.put("guard_on", e[0])
			ui.goals.words()
			_fill.call_deferred(), "on" if way == e[0] else "")
		b.set_meta("guard_on", e[0])
		guard.add_child(b)
	_line("Guard and parry", GUARD_ABOUT.get(way, GUARD_ABOUT[""]), guard)
	_switch("place_help", "Show where to build", "Marks the good spots on the ground while you place something")
	_switch("parry_ring", "Parry ring", "A ring closes on you. Guard when it meets the edge")
	_switch("parry_words", "Parry words", "Says early, late or perfect after you guard")
	_switch("numbers", "Damage numbers", "")
	_switch("minimap", "Small map", "In the top right corner, while no menu is open there")
	_switch("menu_motion", "Moving menus", "Menus slide in and answer the mouse. Off, they are simply there")
	_switch("hitstop", "Freeze on hit", "Hard hits stop the action for a blink")
	_switch("hold_attack", "Hold to attack", "Hold the button down and the combo goes on by itself")
	_switch("pad_slow", "Controller: aim slows over enemies", "With the right stick the aim turns slower while an enemy is under it")
	_switch("blade_moves", "Blade follows the mouse", "Sweep, push, pull or circle the mouse as you attack and the blow changes")
	_slide("shake", "Screen shake", "")


func _keys(foot: HBoxContainer) -> void:
	if _note != "":
		foot.add_child(UiW.Glyph.new("warn" if _note_bad else "ok", 18, UiSkin.AMBER if _note_bad else UiSkin.TEAL))
		foot.add_child(UiSkin.lab(_note, UiSkin.AMBER if _note_bad else UiSkin.TEXT, 14, true))
	else:
		foot.add_child(UiSkin.lab("Press a key or mouse button. Esc cancels." if _ask != "" else "Click an action to change its key.", UiSkin.AMBER if _ask != "" else UiSkin.DIM))
	var left := UiSkin.col([], 1)
	var right := UiSkin.col([], 1)
	for g: Array in GROUPS:
		var into := right if g[0] in ["Move", "Menus"] else left
		into.add_child(UiSkin.head(g[0]))
		for a: String in g[1]:
			if a not in Settings.KEYS or not InputMap.has_action(a):
				continue                 # not one that is kept
			if a in VERSUS_ONLY and not _versus():
				continue                 # nothing opens with it here
			var k := UiSkin.key(a)
			var b := UiW.Btn.new("Press a key" if _ask == a else ("No key" if k == "none" else k), func() -> void:
				_ask = a
				_note = ""
				_fill.call_deferred(), "warn" if _ask == a or k == "none" else "")
			b.custom_minimum_size = Vector2(124, 32)
			b.set_meta("action", a)
			into.add_child(UiSkin.row([UiSkin.grow(NAMES.get(a, a.capitalize()), UiSkin.AMBER if k == "none" else UiSkin.TEXT), b], 8))
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var gap := Control.new()
	gap.custom_minimum_size.x = 8
	var both := UiSkin.row([left, right, gap], 24)
	left.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	right.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_main.add_child(both)


## An old versus game is running. From the title and in a shared game the answer is no.
func _versus() -> bool:
	return not ui.state.is_empty() and not ui.together()


## Caught before anything else sees it, so the new key does nothing but become the new key.
func _input(e: InputEvent) -> void:
	if not asking() or not (e is InputEventKey or e is InputEventMouseButton) or not e.is_pressed() or e.is_echo():
		return
	get_viewport().set_input_as_handled()
	if e is InputEventKey and (e.physical_keycode == KEY_ESCAPE or e.keycode == KEY_ESCAPE):
		close()
		return
	if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
		return
	var a := _ask
	_ask = ""
	var lost := Settings.rebind(a, e)
	_note_bad = lost != ""
	_note = "%s is now %s" % [NAMES.get(a, a), UiSkin.key(a)]
	if lost != "":
		_note = "%s was \"%s\". %s" % [UiSkin.key(a), NAMES.get(lost, lost), "It still has %s" % UiSkin.key(lost) if UiSkin.key(lost) != "none" else "Give that a new key"]
	_changed()


func _changed() -> void:
	_fill.call_deferred()
	ui.goals.words()
	for b: UiW.Nav in ui._nav_btns.values():
		b.queue_redraw()
