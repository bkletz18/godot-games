class_name Settings
extends RefCounted
## This computer's own choices, kept in user://settings.cfg. Read them anywhere: Settings.v("shake").
## The settings screen (ui) changes them with put(). Whoever uses one just reads it each time.

const PATH := "user://settings.cfg"
const DEFAULTS := {"volume": 0.8, "music": 0.7, "sounds": 1.0, "shake": 1.0, "hitstop": true, "numbers": true, "ui_scale": 1.0, "fullscreen": false,
	"parry_ring": true, "parry_words": true, "place_help": true, "fights": "normal"}
const KEYS: Array[String] = ["move_up", "move_down", "move_left", "move_right", "attack", "guard", "roll", "shoot", "reload", "ultimate", "lock", "flask", "spell_1", "spell_2", "spell_3", "spell_4",
	"use", "hunt", "build", "market", "bank", "stocks", "company", "gear", "skills", "chapter", "mail", "mute", "fullscreen"]
static var _all := {}
static var _keys := {}               # action -> ["key", physical keycode] or ["mouse", button]


static func v(id: String) -> Variant:
	if _all.is_empty():
		load_all()
	return _all[id]


static func put(id: String, value: Variant) -> void:
	v(id)
	_all[id] = value
	save_all()
	_apply()


static func load_all() -> void:
	_all = DEFAULTS.duplicate()
	var f := ConfigFile.new()
	if f.load(PATH) == OK:
		for id: String in DEFAULTS:
			var got: Variant = f.get_value("settings", id, DEFAULTS[id])
			if typeof(got) == typeof(DEFAULTS[id]):
				_all[id] = got
		for a: String in KEYS:
			if not f.has_section_key("keys", a):
				continue
			var k: Variant = f.get_value("keys", a)
			if k is Array and k.size() == 2:
				_keys[a] = k
				_bind(a, _event(k))
	_apply()


static func save_all() -> void:
	var f := ConfigFile.new()
	for id: String in _all:
		f.set_value("settings", id, _all[id])
	for a: String in _keys:
		f.set_value("keys", a, _keys[a])
	f.save(PATH)


## Gives an action a new key or mouse button. Returns the action that lost it, or "".
static func rebind(action: String, e: InputEvent) -> String:
	var k: Array = []
	if e is InputEventKey:
		k = ["key", e.physical_keycode if e.physical_keycode != 0 else e.keycode]
	elif e is InputEventMouseButton:
		k = ["mouse", e.button_index]
	else:
		return ""
	var lost := ""
	for a: String in KEYS:
		if a != action:
			for old: InputEvent in InputMap.action_get_events(a):
				if old.is_match(e):
					InputMap.action_erase_event(a, old)
					lost = a
	_keys[action] = k
	_bind(action, _event(k))
	save_all()
	return lost


static func reset_keys() -> void:
	_keys.clear()
	InputMap.load_from_project_settings()
	save_all()


static func _event(k: Array) -> InputEvent:
	if k[0] == "mouse":
		var m := InputEventMouseButton.new()
		m.button_index = k[1]
		return m
	var e := InputEventKey.new()
	e.physical_keycode = k[1]
	return e


static func _bind(action: String, e: InputEvent) -> void:
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, e)


static func _apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, float(_all.volume))))
	if DisplayServer.get_name() != "headless":
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		if full != bool(_all.fullscreen):
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if _all.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
