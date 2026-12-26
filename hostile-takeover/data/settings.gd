class_name Settings
extends RefCounted
## This computer's own choices, kept in user://settings.cfg. Read them anywhere: Settings.v("shake").
## The settings screen (ui) changes them with put(). Whoever uses one just reads it each time.

const PATH := "user://settings.cfg"
const DEFAULTS := {"volume": 0.8, "music": 0.7, "sounds": 1.0, "shake": 1.0, "hitstop": true, "numbers": true, "ui_scale": 1.0, "fullscreen": false,
	"parry_ring": true, "parry_words": true, "place_help": true, "minimap": true, "menu_motion": true, "fights": "normal", "guard_on": "key", "guard_asked": true, "hold_attack": true, "blade_moves": false, "pad_slow": true,
	"quality": "", "render_scale": 0.0, "upscaler": "auto", "shadows": "auto", "fps_limit": 0, "vsync": true, "window": "window", "resolution": "", "show_fps": false}
## quality "" = not chosen yet: the first start picks one for this computer. render_scale 0 = auto, else 0.5..1. upscaler auto | plain | fsr1 | fsr2.
## shadows auto | off | low | high. fps_limit 0 = none. window: window | full | exclusive. resolution "" = as it comes, else "1920x1080", for a window.
const QUALITY: Array[String] = ["low", "medium", "high", "ultra"]
## What each quality means. lines: the most screen lines the 3D picture is drawn at with render scale on auto. cast: lamps that throw shadows. moon: size of the moon's shadow picture.
## aa: 0 none, 1 smoothed afterwards (SMAA), 2 and 4 = samples a pixel. ao: soft darkening in corners. fog: ground mist that catches light.
const LEVELS := [
	{"lines": 900, "lamps": 5, "cast": 0, "moon": 0, "aa": 0, "ao": 0, "fog": false, "motes": 60},
	{"lines": 1440, "lamps": 8, "cast": 0, "moon": 2048, "aa": 1, "ao": 0, "fog": false, "motes": 120},
	{"lines": 1620, "lamps": 12, "cast": 2, "moon": 4096, "aa": 2, "ao": 1, "fog": false, "motes": 170},
	{"lines": 4320, "lamps": 16, "cast": 4, "moon": 4096, "aa": 4, "ao": 2, "fog": true, "motes": 170}]
## guard_on: "key" = guard on F and the heavy attack on right click, "click" = guard on right click and the heavy attack on F (see guard_on()).
## guard_asked: false from the very first start until the title page got an answer to what right click should do (ui/title.gd).
## pad_slow: with a controller the aim turns slower while an enemy is under it (ui/pad.gd).
## hold_attack: holding the attack button keeps swinging. blade_moves: a moving mouse shapes a basic blow
## (5.8: off until the player switches it on; a letter offers it after the first siege, SimSiege.BLADE_LETTER).
const GUARD_KEY := KEY_F
const KEYS: Array[String] = ["move_up", "move_down", "move_left", "move_right", "attack", "heavy", "guard", "roll", "swap", "shoot", "reload", "ultimate", "draw", "lock", "flask", "spell_1", "spell_2", "spell_3", "spell_4",
	"use", "hunt", "cannon", "ride", "ping", "orders", "build", "market", "bank", "stocks", "assets", "company", "gear", "skills", "chapter", "mail", "map", "mute", "fullscreen"]
static var _all := {}
static var changes := 0              # goes up with every change, so whoever sets things up from these knows to do it again
static var _keys := {}               # action -> ["key", physical keycode] or ["mouse", button]


static func v(id: String) -> Variant:
	if _all.is_empty():
		load_all()
	return _all[id]


static func put(id: String, value: Variant) -> void:
	v(id)
	_all[id] = value
	if id == "fullscreen":                # the F11 key
		_all["window"] = "full" if value else "window"
	elif id == "window":
		_all["fullscreen"] = value != "window"
	elif id == "guard_on":
		guard_on(String(value))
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
		_old_places()
	else:
		_all["guard_asked"] = false
	if _all.quality not in QUALITY:
		_all.quality = pick_quality(RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_type(), _screen_lines(), plus())
		print("Graphics: %s for %s" % [_all.quality, RenderingServer.get_video_adapter_name()])
	if _all.window not in ["window", "full", "exclusive"]:
		_all.window = "window"
	if _all.fullscreen and _all.window == "window":      # set by an older version
		_all.window = "full"
	_apply()


## The map moved to M and the market to X. Somebody who put another action on one of those keys keeps both where they were.
static func _old_places() -> void:
	var used := {}
	for a: String in _keys:
		if _keys[a][0] == "key":
			used[int(_keys[a][1])] = true
	var was := {"map": KEY_X, "market": KEY_M}
	var now := {"map": KEY_M, "market": KEY_X}
	var free: Array = was.keys().filter(func(a: String) -> bool: return not _keys.has(a))
	if free.any(func(a: String) -> bool: return used.has(now[a])):
		for a: String in free:
			_bind(a, _event(["key", was[a]]))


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
	v("guard_on")
	_all["guard_on"] = "key"
	save_all()


## Guard and the heavy attack trade places. Kept like any other key change, so the keys page shows it and can still change either
static func guard_on(way: String) -> void:
	if not InputMap.has_action("guard") or not InputMap.has_action("heavy"):
		return
	var key := ["key", GUARD_KEY]
	var click := ["mouse", MOUSE_BUTTON_RIGHT]
	_keys["guard"] = click if way == "click" else key
	_keys["heavy"] = key if way == "click" else click
	_bind("guard", _event(_keys["guard"]))
	_bind("heavy", _event(_keys["heavy"]))


## Where guard really is right now: "click" on the right mouse button, "key" when the heavy attack has that button, "" for anything else
static func guard_way() -> String:
	for a: String in ["guard", "heavy"]:
		if InputMap.has_action(a):
			for e: InputEvent in InputMap.action_get_events(a):
				if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT:
					return "click" if a == "guard" else "key"
	return ""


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
	changes += 1
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.window_get_mode()
	var want: int = {"full": DisplayServer.WINDOW_MODE_FULLSCREEN, "exclusive": DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN}.get(_all.window, DisplayServer.WINDOW_MODE_WINDOWED)
	if mode != want and not (want == DisplayServer.WINDOW_MODE_WINDOWED and mode == DisplayServer.WINDOW_MODE_MAXIMIZED):
		DisplayServer.window_set_mode(want)
		_sized = ""
	if want == DisplayServer.WINDOW_MODE_WINDOWED and _all.resolution != _sized:
		_sized = _all.resolution
		if _sized.get_slice_count("x") == 2:
			var room := DisplayServer.screen_get_usable_rect()
			var size := Vector2i(int(_sized.get_slice("x", 0)), int(_sized.get_slice("x", 1))).min(room.size)
			DisplayServer.window_set_size(size)
			DisplayServer.window_set_position(room.position + (room.size - size) / 2)
	var sync := DisplayServer.VSYNC_ENABLED if _all.vsync else DisplayServer.VSYNC_DISABLED
	if sync != _synced:
		_synced = sync
		DisplayServer.window_set_vsync_mode(sync)
	Engine.max_fps = int(_all.fps_limit)


# ---------------------------------------------------------------- graphics

static var _sized := ""
static var _synced := -1


## The full renderer (Forward+)? The spare one for old cards has no FSR, no corner shading and no mist.
static func plus() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"


## 0 low .. 3 ultra
static func level() -> int:
	return maxi(0, QUALITY.find(v("quality")))


static func look(id: String) -> Variant:
	return LEVELS[level()][id]


## Size of the moon's shadow picture, 0 = no shadows
static func moon() -> int:
	return {"off": 0, "low": 2048, "high": 4096}.get(v("shadows"), LEVELS[level()].moon)


## How many lamps throw shadows
static func casters() -> int:
	return {"off": 0, "low": 0, "high": maxi(2, LEVELS[level()].cast)}.get(v("shadows"), LEVELS[level()].cast) if plus() else 0


## How much of the window's width and height the 3D picture is drawn at. Menus and text are not touched by it.
static func scale_now(lines: float) -> float:
	var s: float = v("render_scale")
	return clampf(s, 0.5, 1.0) if s > 0.0 else clampf(snappedf(float(LEVELS[level()].lines) / maxf(lines, 1.0), 0.01), 0.5, 1.0)


## Sets up a viewport that shows the 3D world
static func dress(vp: Viewport) -> void:
	var lines := float(vp.get_visible_rect().size.y)
	if vp is Window:
		lines = (vp as Window).size.y
	var s := scale_now(lines)
	var way: String = v("upscaler")
	if way == "auto":
		way = "fsr1" if level() == 0 else "fsr2"
	if s >= 0.995 or not plus():
		way = "plain"
	vp.scaling_3d_mode = {"fsr1": Viewport.SCALING_3D_MODE_FSR, "fsr2": Viewport.SCALING_3D_MODE_FSR2}.get(way, Viewport.SCALING_3D_MODE_BILINEAR)
	vp.scaling_3d_scale = s
	vp.fsr_sharpness = 0.4
	var aa: int = look("aa") if way != "fsr2" else 0          # FSR 2 smooths edges itself
	vp.msaa_3d = Viewport.MSAA_4X if aa == 4 else (Viewport.MSAA_2X if aa == 2 else Viewport.MSAA_DISABLED)
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if aa == 1 and plus() else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.positional_shadow_atlas_size = 4096 if casters() > 2 else (2048 if casters() > 0 else 0)
	vp.positional_shadow_atlas_16_bits = true


static func _screen_lines() -> int:
	return DisplayServer.screen_get_size().y if DisplayServer.get_name() != "headless" else 1080


## A sensible start for a graphics card, from its name and the lines of the screen. Unknown cards get a careful guess.
static func pick_quality(card: String, type: int, lines: int, full: bool = true) -> String:
	var p := power_of(card, type)
	if not full:
		p = mini(p, 50)
	if lines > 1600:                      # 4K
		p -= 25
	elif lines > 1200:                    # 1440p
		p -= 10
	return "ultra" if p >= 80 else ("high" if p >= 55 else ("medium" if p >= 32 else "low"))


## Roughly how strong a card is: 60 = a GeForce RTX 2060
static func power_of(card: String, type: int) -> int:
	var name := card.to_upper()
	if type == RenderingDevice.DEVICE_TYPE_CPU:
		return 0
	var find := RegEx.create_from_string("(\\d{3,4})\\s*(TI|SUPER|XTX|XT|GRE|M\\b|S\\b)?")
	var got := find.search(name.get_slice("(", 0) if not name.contains("ARC") else name)
	var n := int(got.get_string(1)) if got else 0
	var more := 0 if got == null or got.get_string(2) in ["", "M", "S"] else 5
	var small := name.contains("LAPTOP") or name.contains("MOBILE") or name.contains("MAX-Q")
	var p := 45
	if type == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
		p = 35 if name.contains("780M") or name.contains("880M") or name.contains("890M") or name.contains("ARC") else 18
		return p
	if name.contains("ARC"):
		p = 65 if name.contains("B5") or name.contains("B7") else (55 if n >= 700 or name.contains("A7") else 35)
	elif name.contains("GEFORCE") or name.contains("NVIDIA") or name.contains("RTX") or name.contains("GTX"):
		if n >= 2000:
			p = n % 100 + (n / 1000 - 2) * 10 + more
		elif n >= 1600:
			p = 45 + more
		elif n >= 1000:
			p = n % 100 - 10 + more
		else:
			p = 25
	elif name.contains("RADEON") or name.contains("AMD"):
		if n >= 9000:
			p = n % 100 + 35 + more
		elif n >= 5000:
			p = (n % 1000) / 10 + (n / 1000 - 6) * 10 + more
		else:
			p = 35 if n >= 400 else 20
	return p - (10 if small else 0)
