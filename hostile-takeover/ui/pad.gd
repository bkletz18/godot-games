extends Control
## The controller. It turns sticks and buttons into the actions and the mouse the rest of the game already knows, so nothing else has to ask what
## you play with. No class_name: main.gd loads it. Four ways of working, see mode():
## FIGHT: left stick walks, right stick aims (the mouse sits on the ground where you aim). STAGE: the right stick points inside the ultimate's circles.
## BUILD: left stick walks, right stick moves the pointer, A places. MENU: the left stick moves the pointer, the right one scrolls, A clicks, B goes back.
## Touching the mouse or the keyboard switches back at once, and every key shown on the screen follows (UiSkin.pad).

enum {FIGHT, STAGE, BUILD, MENU}
const DEAD := 0.2                     # of a stick's way, all round
const SWITCH := 0.45                  # this much of a stick or trigger counts as taking the controller in hand
const PULL := 0.5                     # a trigger is down from here
const LET_GO := 0.35                  # and up again below here
const TURN := 16.0                    # radians a second the aim turns: quick, never a jump
const SLOW := 0.4                     # times that with an enemy under the aim
const CONE := 0.13                    # radians either side that count as under the aim
const SEES := 18.0                    # metres
const AIM_NEAR := 4.0                 # metres from you to the aim: the stick a little over
const AIM_FAR := 11.0                 # and all the way
const AIM_REST := 6.0                 # with the stick at rest
const KEEPS := 0.7                    # seconds the aim stays after you let go of the stick. Then it follows your steps
const REST := 0.5                     # seconds without a touch until the mouse is left alone
const SPEED := 1000.0                 # of the pointer in pixels a second on a screen 720 high
const OWN := 77                       # the device of the mouse events made here
const PLAIN := {JOY_BUTTON_A: "roll", JOY_BUTTON_B: "flask", JOY_BUTTON_X: "use", JOY_BUTTON_Y: "swap", JOY_BUTTON_LEFT_SHOULDER: "guard", JOY_BUTTON_RIGHT_SHOULDER: "heavy",
	JOY_BUTTON_LEFT_STICK: "reload", JOY_BUTTON_RIGHT_STICK: "lock", JOY_BUTTON_DPAD_UP: "ping", JOY_BUTTON_DPAD_LEFT: "orders", JOY_BUTTON_DPAD_RIGHT: "map", JOY_BUTTON_DPAD_DOWN: "ride",
	JOY_BUTTON_START: "close", JOY_BUTTON_BACK: "build"}
## With the left trigger held
const SHIFTED := {JOY_BUTTON_A: "spell_1", JOY_BUTTON_B: "spell_2", JOY_BUTTON_X: "spell_3", JOY_BUTTON_Y: "spell_4", JOY_BUTTON_RIGHT_SHOULDER: "ultimate",
	JOY_BUTTON_DPAD_UP: "cannon", JOY_BUTTON_DPAD_DOWN: "hunt"}

var on := false                       # the controller was touched last
var move := Vector2.ZERO              # what the feet do, 0..1 long, as on the screen
var main: Node
var ui: UiRoot
var sticks := [Vector2.ZERO, Vector2.ZERO]      # left and right as they stand, without the dead zone
var _raw := [Vector2.ZERO, Vector2.ZERO]
var _shift := false                   # the left trigger
var _pull := false                    # the right trigger
var _held := {}                       # button -> the action it set off: letting go ends that one, whatever the left trigger did meanwhile
var _click := -1                      # the button that holds the mouse button down
var _mode := MENU
var _angle := 0.0                     # where you aim, in radians on the screen
var _far := AIM_REST
var _aimed := -9.0                    # when the right stick was last over
var _flick := false                   # the stick has to come back before it picks the next locked target
var _at := Vector2.ZERO               # the pointer
var _sent: Array[Vector2] = []
var _away := false
var _busy := 0.0                      # when a stick or a button was last in use
var _roll := 0.0
var _clock := 0.0


func _init(main_: Node, ui_: UiRoot) -> void:
	main = main_
	ui = ui_
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 100


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.joy_connection_changed.connect(func(_device: int, there: bool) -> void:
		if not there and on and Input.get_connected_joypads().is_empty():
			_use(false)
			if mode() != MENU and ui._hud.visible:      # the batteries are empty: a solo game waits
				ui.open_menu())


## What the controller works on right now.
func mode() -> int:
	if ui._title.visible or ui._menu.visible or ui._settings.visible or ui._map.visible or ui._cards.visible or main.fighter == null:
		return MENU
	if ui.on_stage():
		return STAGE
	if ui.holding():
		return BUILD
	return MENU if ui.panel_open() else FIGHT


## The mouse is only where you aim: what lies under it on the screen doesn't count.
func aiming() -> bool:
	return on and _mode in [FIGHT, STAGE]


# ---------------------------------------------------------------- what comes in

func _input(e: InputEvent) -> void:
	if _away:
		return
	if e is InputEventJoypadButton:
		if e.pressed:
			_use(true)
		_button(e.button_index, e.pressed)
		get_viewport().set_input_as_handled()
	elif e is InputEventJoypadMotion:
		if absf(e.axis_value) > SWITCH:
			_use(true)
		_axis(e.axis, e.axis_value)
		get_viewport().set_input_as_handled()
	elif on and e.device != OWN and (e is InputEventKey and e.pressed or e is InputEventMouseButton and e.pressed or e is InputEventMouseMotion and _by_hand(e)):
		_use(false)


## A move of the mouse that isn't one of ours coming back.
func _by_hand(e: InputEventMouseMotion) -> bool:
	return e.relative.length() > 2.0 and not _sent.any(func(at: Vector2) -> bool: return at.distance_to(e.position) < 3.0)


## Another window is in front: the pointer belongs to that one, and so do the buttons.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_use(false)
		_away = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_away = false


func _axis(axis: int, v: float) -> void:
	match axis:
		JOY_AXIS_LEFT_X: _raw[0].x = v
		JOY_AXIS_LEFT_Y: _raw[0].y = v
		JOY_AXIS_RIGHT_X: _raw[1].x = v
		JOY_AXIS_RIGHT_Y: _raw[1].y = v
		JOY_AXIS_TRIGGER_LEFT: _shift = v > (LET_GO if _shift else PULL)
		JOY_AXIS_TRIGGER_RIGHT:
			var now := v > (LET_GO if _pull else PULL)
			if now != _pull:
				_pull = now
				_button(-2, now)
	for i in 2:
		sticks[i] = bent(_raw[i])


## A stick without its dead zone: nothing inside it, then from 0 to 1 without a step.
static func bent(v: Vector2) -> Vector2:
	var n := v.length()
	return Vector2.ZERO if n <= DEAD else v / n * minf((n - DEAD) / (1.0 - DEAD), 1.0)


## button: a JOY_BUTTON, or -2 for the right trigger.
func _button(button: int, down: bool) -> void:
	if not down:
		if _click == button:
			_click = -1
			_mouse_button(MOUSE_BUTTON_LEFT, false)
		elif _held.has(button):
			_act(_held[button], false)
			_held.erase(button)
		return
	_mode_now()
	if _mode != FIGHT:
		if button == JOY_BUTTON_A or button == -2:
			if _click == -1:
				_click = button
				_mouse_button(MOUSE_BUTTON_LEFT, true)
		elif button in [JOY_BUTTON_B, JOY_BUTTON_START] and _mode != STAGE:
			_hold(button, "close")
		elif button == JOY_BUTTON_DPAD_RIGHT and ui._map.visible:
			_hold(button, "map")
		return
	if button == -2:
		_hold(button, "draw" if _shift else "attack")
	elif _shift and SHIFTED.has(button):
		_hold(button, SHIFTED[button])
	elif PLAIN.has(button):
		_hold(button, PLAIN[button])


func _hold(button: int, action: String) -> void:
	_held[button] = action
	_act(action, true)


func _act(action: String, down: bool) -> void:
	var e := InputEventAction.new()
	e.device = OWN
	e.action = action
	e.pressed = down
	e.strength = 1.0 if down else 0.0
	Input.parse_input_event(e)


func _mouse_button(button: int, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.device = OWN
	e.button_index = button
	e.pressed = down
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down and button == MOUSE_BUTTON_LEFT else 0
	e.position = _screen(_at)
	e.global_position = e.position
	Input.parse_input_event(e)


func _mouse_to(at: Vector2) -> void:
	at = at.clamp(Vector2.ZERO, size - Vector2.ONE)
	if at.distance_to(_at) < 0.05:
		return
	_at = at
	_sent.append(at)                      # the system tells us about this move as if a hand had made it: see _input
	if _sent.size() > 12:
		_sent.pop_front()
	Input.warp_mouse(_screen(at))         # the real pointer, because half the game asks the system where it is


## Events carry the window's pixels, everything here is in the canvas's.
func _screen(at: Vector2) -> Vector2:
	return get_viewport().get_screen_transform() * at


# ---------------------------------------------------------------- which one is in hand

func _use(yes: bool) -> void:
	if yes == on:
		return
	on = yes
	UiSkin.pad = yes
	_let_go()
	if yes:
		_at = get_viewport().get_mouse_position()
	else:
		sticks = [Vector2.ZERO, Vector2.ZERO]
		_raw = [Vector2.ZERO, Vector2.ZERO]
		ui._wheel.pointer = null
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if yes else Input.MOUSE_MODE_VISIBLE
	for c: Node in ui.find_children("*", "Control", true, false):      # every key on the screen has another name now
		if c is UiW.Key:
			c.custom_minimum_size.x = UiW.Key.cap_width(UiSkin.key(c.action), c.px)
		(c as Control).queue_redraw()
	queue_redraw()


func _let_go() -> void:
	move = Vector2.ZERO
	for b: int in _held:
		_act(_held[b], false)
	_held.clear()
	if _click != -1:
		_click = -1
		_mouse_button(MOUSE_BUTTON_LEFT, false)


func _mode_now() -> void:
	var now := mode()
	if now == _mode:
		return
	if now != FIGHT or _mode != FIGHT:    # a button held through the change must not go on doing what it did
		_let_go()
	_mode = now
	queue_redraw()


# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	if not on:
		return
	dt = dt / maxf(Engine.time_scale, 0.01)      # the hands don't slow down with the world
	_clock += dt
	_mode_now()
	var left: Vector2 = sticks[0]
	var right: Vector2 = sticks[1]
	move = left if _mode in [FIGHT, BUILD] else Vector2.ZERO
	if left != Vector2.ZERO or right != Vector2.ZERO or not _held.is_empty() or _click != -1:
		_busy = _clock
	elif _clock - _busy > REST and main._lock == 0:      # nobody touches it: leave the mouse alone, so a hand on it is noticed at once
		return
	match _mode:
		FIGHT:
			if ui.wheel_open():
				ui._wheel.pointer = ui._wheel.at + (right.normalized() * ui._wheel.rad if right.length() > 0.5 else Vector2.ZERO)
			else:
				ui._wheel.pointer = null
				_aim(left, right, dt)
		STAGE:
			var spot: Array = main._stage_spot()
			_mouse_to(spot[0] + (right if right.length() > left.length() else left) * float(spot[1]))
		BUILD:
			_mouse_to(_at + _glide(right) * dt)
		MENU:
			_mouse_to(_at + _glide(left) * dt)
			_scroll(right.y, dt)
	queue_redraw()


func _glide(stick: Vector2) -> Vector2:
	return stick.normalized() * pow(stick.length(), 1.8) * SPEED * size.y / 720.0


func _scroll(y: float, dt: float) -> void:
	_roll = _roll + absf(y) * dt * 16.0 if absf(y) > 0.2 else 0.0
	while _roll >= 1.0:
		_roll -= 1.0
		for down: bool in [true, false]:
			_mouse_button(MOUSE_BUTTON_WHEEL_DOWN if y > 0.0 else MOUSE_BUTTON_WHEEL_UP, down)


func _aim(left: Vector2, right: Vector2, dt: float) -> void:
	var me: Vector2 = main.view.world_to_screen(main.fighter.pos, 0.0)
	if main._lock != 0:                   # locked on: a flick picks the next one on that side
		var f: Dictionary = main.session.state.foes.get(main._lock, {})
		if not f.is_empty():
			var to: Vector2 = main.view.world_to_screen(Vector2(f.x, f.y), 0.0)
			_angle = (to - me).angle()
			if right.length() < 0.3:
				_flick = true
			elif right.length() > 0.7 and _flick:
				_flick = false
				main._next_lock(1 if angle_difference(_angle, right.angle()) > 0.0 else -1)
			_mouse_to(to)
			return
	_flick = false
	var want := _angle
	if right != Vector2.ZERO:
		_aimed = _clock
		want = right.angle()
		_far = lerpf(AIM_NEAR, AIM_FAR, right.length())
	elif _clock - _aimed > KEEPS:
		_far = AIM_REST
		if left.length() > 0.25:
			want = left.angle()
	var turn := TURN * dt
	if right != Vector2.ZERO and bool(Settings.v("pad_slow")) and _over_foe(me):
		turn *= SLOW
	_angle = rotate_toward(_angle, want, turn)
	_mouse_to(spot_at(me, Vector2.from_angle(_angle), _far))


## The place on the screen this many metres from the fighter in a direction of the screen. The ground is seen at a slant, so metres are measured on it.
func spot_at(me: Vector2, way: Vector2, metres: float) -> Vector2:
	var from: Vector2 = main.fighter.pos
	var to: Vector2 = main.view.mouse_ground(me + way * 60.0) - from
	return main.view.world_to_screen(from + to.normalized() * metres, 0.0) if to.length() > 0.01 else me + way * 60.0


func _over_foe(me: Vector2) -> bool:
	for fid: int in main.session.state.get("foes", {}):
		if main._can_lock(fid, SEES):
			var f: Dictionary = main.session.state.foes[fid]
			if absf(angle_difference(_angle, (main.view.world_to_screen(Vector2(f.x, f.y), 0.0) - me).angle())) < CONE:
				return true
	return false


func _draw() -> void:
	if not on:
		return
	if _mode in [MENU, BUILD, STAGE]:
		draw_colored_polygon(PackedVector2Array([_at, _at + Vector2(0, 22), _at + Vector2(6, 17), _at + Vector2(15, 16)]), Color.BLACK)
		draw_colored_polygon(PackedVector2Array([_at + Vector2(1.5, 4), _at + Vector2(1.5, 18), _at + Vector2(5.5, 14.5), _at + Vector2(11.5, 14)]), UiSkin.BONE)
	elif main._lock == 0:
		draw_arc(_at, 7.0, 0, TAU, 20, Color(0, 0, 0, 0.6), 4.0, true)
		draw_arc(_at, 7.0, 0, TAU, 20, Color(UiSkin.BONE, 0.9), 2.0, true)
