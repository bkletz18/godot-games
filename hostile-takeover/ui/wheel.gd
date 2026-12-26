extends Control
## The order wheel: hold the orders key, point at a choice, let go. It opens at the mouse (or in the middle of the free screen),
## never takes a click and never stops you walking. It sends the same commands the old row of buttons sent.
## Loaded with preload by UiRoot (no class name, so nothing has to be registered).

const R := 118.0                  # how far the choices sit from the middle, when there is room
const R_LEAST := 86.0             # and on a low screen, so the wheel stays under the Warden's plate
const GROW := 5.0                 # the choice you point at grows by this much on every side
const DEAD := 36.0                # closer than this to the middle picks nothing
const PLATE := Vector2(132, 46)   # one choice
const NO_ROBOTS := "That takes robots. Build menu, Farm"

var ui: UiRoot
var active := false
var at := Vector2.ZERO            # the middle of the wheel
var hot := -1                     # the choice the mouse points at, -1 for none
var pointer: Variant = null       # a Vector2 here stands in for the mouse (tests)
var rad := R                      # how far the choices sit from the middle right now
var _since := 0.0
var _wide := PLATE.x              # the plates, wide enough for the longest line on them


func _init(ui_: UiRoot) -> void:
	ui = ui_
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## The six choices as they stand now (the breaker shell takes the place of the auto shells while he is hardened): [{"id","title","sub","on": lit as the order in force,"why": "" or why it can't be given,"cmd": [what, args]}]
func choices() -> Array:
	var v := ui.venture
	var supply := bool(v.order("supply", true))
	var escort := String(v.order("escort", "camp"))
	var auto := bool(v.order("auto_shells", true))
	var robots := bool(ui.me().get("robots", false))
	var out := [{"id": "supply", "title": "Supply: %s" % ("on" if supply else "off"), "sub": "Switch it off" if supply else "Switch it on", "on": supply, "why": "",
		"cmd": ["orders", {"key": "supply", "on": not supply}]}]
	for e: Array in [["camp", "Guards: camp", "Hold the camp"], ["road", "Guards: road", "Guard the trucks"], ["me", "Guards: me", "Stay with me"]]:
		out.append({"id": e[0], "title": e[1], "sub": "In force" if escort == e[0] else e[2], "on": escort == e[0], "why": "", "cmd": ["orders", {"key": "escort", "on": e[0], "value": e[0]}]})
	if v.fighting() and (v.hard() != "" or not v.siege().get("breaker", {}).is_empty()):      # there is a hide to break: that matters more now than the robots
		var no := SimSiege.can_breaker(ui.state, ui.pid)
		out.append({"id": "breaker", "title": "Breaker shell: %s" % Defs.fmt(SimSiege.BREAKER_COST), "sub": "Cracks his hide" if no == "" else ("On its way" if not v.siege().get("breaker", {}).is_empty() else "Not now"), "on": false,
			"why": no, "cmd": ["orders", {"key": "breaker"}]})
	else:
		out.append({"id": "auto_shells", "title": "Auto shells: %s" % ("on" if auto and robots else "off"), "sub": "Needs robots" if not robots else ("Switch it off" if auto else "Switch it on"), "on": auto and robots,
			"why": "" if robots else NO_ROBOTS, "cmd": ["orders", {"key": "auto_shells", "on": not auto}]})
	var why := SimSiege.can_rush(ui.state, ui.pid)                    # an emergency load: costly, fast, with a wait after it
	var wait := float(ui.state.get("rush", {}).get("ready", 0.0)) - float(ui.state.get("t", 0.0))
	out.append({"id": "rush", "title": "Rush delivery: %s" % Defs.fmt(SimSiege.RUSH_COST), "sub": "Ready in %d s" % ceili(wait) if wait > 0.0 else "At the camp in %d s" % int(SimSiege.RUSH_TIME), "on": false,
		"why": why, "cmd": ["orders", {"key": "rush"}]})
	return out


## Where choice i sits, from the middle: the first on top, the rest clockwise.
func spot(i: int, n := -1) -> Vector2:
	if n < 0:
		n = choices().size()
	return Vector2.from_angle(-PI * 0.5 + i * TAU / n) * rad


## Where the wheel begins, from the top of the screen.
func top() -> float:
	return at.y - rad - PLATE.y * 0.5 - GROW


## Every line on a plate is read whole: the plates are as wide as the longest one needs.
func _measure() -> void:
	_wide = PLATE.x
	for c: Dictionary in choices():
		_wide = maxf(_wide, UiSkin.font("b").get_string_size(c["title"], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 36.0)
		_wide = maxf(_wide, UiSkin.font().get_string_size(c["sub"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 22.0)
	_wide = ceilf(_wide)


## Opens round `where`, moved so that all of it is on screen and none of it is over the Warden's plate at the top.
func open(where: Vector2) -> void:
	_measure()
	var roof := maxf(UiHud.BAR, ui._hud.siege.low) + 6.0
	var floor_ := size.y - 8.0
	rad = clampf((floor_ - roof - PLATE.y - GROW * 2.0 - 8.0) * 0.5, R_LEAST, R)
	var edge := Vector2(rad + _wide * 0.5 + 8.0, rad + PLATE.y * 0.5 + GROW + 4.0)
	var lo := edge + Vector2(0, roof)
	var hi := Vector2(size.x - edge.x, floor_ - edge.y)
	at = Vector2(clampf(where.x, lo.x, maxf(lo.x, hi.x)), clampf(where.y, lo.y, maxf(lo.y, hi.y)))
	active = true
	visible = true
	hot = -1
	_since = Time.get_ticks_msec() / 1000.0
	queue_redraw()


## Which choice a point on the screen means, -1 inside the middle.
func choice_at(p: Vector2) -> int:
	var d := p - at
	if d.length() < DEAD:
		return -1
	var n := choices().size()
	return posmod(roundi((d.angle() + PI * 0.5) / (TAU / n)), n)


func point(p: Vector2) -> void:
	var i := choice_at(p)
	if i != hot:
		hot = i
		queue_redraw()


## Letting go: the choice the mouse is on is given as an order. cancel: close without one.
func release(cancel := false) -> void:
	if not active:
		return
	active = false
	visible = false
	if cancel or hot < 0:
		return
	var c: Dictionary = choices()[hot]
	if c["why"] != "":
		ui.show_reply(c["why"])
	elif not (c["id"] in ["camp", "road", "me"] and c["on"]):       # the order already in force needs no second telling
		ui.cmd(c["cmd"][0], c["cmd"][1])


func _process(_dt: float) -> void:
	if active:
		point(pointer if pointer is Vector2 else get_local_mouse_position())
		queue_redraw()


func _draw() -> void:
	if not active:
		return
	var grow := minf((Time.get_ticks_msec() / 1000.0 - _since) * 9.0, 1.0)
	draw_circle(at, (rad + 34.0) * grow, Color(UiSkin.BG, 0.66), true, -1.0, true)
	draw_arc(at, DEAD, 0, TAU, 40, UiSkin.BRONZE, 1.0, true)
	var list := choices()
	if hot >= 0:
		draw_line(at + spot(hot, list.size()).normalized() * DEAD, at + spot(hot, list.size()) * 0.72 * grow, UiSkin.GOLD, 2.0, true)
	var f := UiSkin.font("b")
	draw_string(f, at + Vector2(-DEAD, -2), "Orders", HORIZONTAL_ALIGNMENT_CENTER, DEAD * 2.0, 13, UiSkin.BONE)
	draw_string(UiSkin.font(), at + Vector2(-DEAD, 13), "let go", HORIZONTAL_ALIGNMENT_CENTER, DEAD * 2.0, 12, UiSkin.DIM)
	var plate := Vector2(_wide, PLATE.y)
	for i in list.size():
		var c: Dictionary = list[i]
		var lit := i == hot
		var r := Rect2(at + spot(i, list.size()) * grow - plate * 0.5, plate)
		var blocked: bool = c["why"] != ""
		if lit:                           # the one you point at grows, and has the gold edge that means chosen in every menu
			r = r.grow(GROW)
		var line := UiSkin.GOLD if lit and not blocked else (UiSkin.AMBER if lit else (UiSkin.BRONZE if c["on"] else UiSkin.LINE))
		UiSkin.plate(self, r, Color("29231a") if lit and not blocked else (UiSkin.CELL_HI if lit else Color(UiSkin.BG, 0.9)), line, 8, 2.0)
		var tx := r.position + (Vector2(10 + GROW, GROW) if lit else Vector2(10, 0))
		if c["on"]:
			draw_circle(Vector2(r.end.x - 13, r.position.y + 13), 3.0, UiSkin.GOLD, true, -1.0, true)
		draw_string(f, tx + Vector2(0, 19), c["title"], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiSkin.DEAD if blocked else (UiSkin.BONE if c["on"] or lit else UiSkin.TEXT))
		draw_string(UiSkin.font(), tx + Vector2(0, 37), c["sub"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiSkin.AMBER if blocked else UiSkin.DIM)
