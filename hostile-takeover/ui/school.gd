extends Control
## Runs a lesson (ui/lessons.gd): one step at a time on a sheet of paper at the left, and a page at the end that says where to go next.
## No class_name on purpose: a new global name needs the project to be imported again.
## It also runs the new things of ui/fresh.gd ("What's new"): one step that never ends, with switches on the card. free is true for those.
## main.gd calls begin() when a lesson's game has started and frame() after every step of the fighter. While nothing runs it draws nothing.

const Lessons := preload("res://ui/lessons.gd")
const Fresh := preload("res://ui/fresh.gd")
const Rules := preload("res://sim/school.gd")
const WIDE := 316.0
const LEFT := 8.0
const BESIDE := 356.0                 # where the card stands while a building's page has the left side
const RESPAWN := 2.0                  # seconds on the ground: nobody waits in a lesson
const RESPAWN_FREE := 3.0             # and when you try something new
const CHEER := 0.9                    # seconds the tick stands on a finished step
const AGAIN := 1.0                    # seconds until the next creature comes
const LATELY := 1.8                   # seconds an answer to a mistake stays
const FAR := 34.0                     # a creature left behind this far comes back beside you
const FAR_MANY := 16.0                # one of many ("apart") sooner, so they stay together
const NEXT_TO := 9.0                  # one of many ("apart") stands no further than this from the next: a flash reaches 10
const SKILL := "blade"                # who you are in a lesson that isn't about your class

var ui: UiRoot
var main: Node                         # main.gd: the fighter and the session
var id := ""                           # the lesson that runs, "" for none
var klass := SKILL
var ping_at := Vector2.ZERO
var steps: Array = []
var at := 0
var over := false                      # the last page is up

var free := false                      # something new is being tried: no steps to pass
var pick := ""                         # what the switch on its card stands on
var _news: Fresh
var _list: Lessons
var _step := {}
var _n := {}                           # what happened since the step began: key -> how often
var _when := {}                        # and when it last did, on _clock
var _clock := 0.0
var _since := 0.0                      # seconds in this step
var _won := -1.0                       # seconds since the step was done, -1 while it isn't
var _asked := ""
var _act := ""
var _foes: Array = []                  # [[fid, which line of the step's foes]]
var _spec: Array = []
var _due: Array = []                   # per line: [seconds until the next one, how many have come]
var _red := {}                         # fid -> [hurts, rolls] when its red blow began
var _spot := Vector2.INF               # where you get up again
var _was_lock := 0
var _opened := false
var _stood := 0.0                      # seconds beside the friend
var _hold := 0.0
var _speed := 0.0
var _buzz := 0.0

var _card: PanelContainer
var _marks: Control
var _name: Label
var _words: Words
var _hint: Words
var _count: Label
var _how: Words
var _next: UiW.Btn
var _skip: UiW.Btn
var _row: HBoxContainer
var _switches: VBoxContainer           # the class and the pick, only while something new is tried
var _free_row: VBoxContainer
var _end: PanelContainer


## Lines of text with the keys drawn in them as keys, a new one after every \n: {attack} becomes the cap of whatever that action is on, {walk} the four walking keys.
class Words extends Control:
	var text := ""
	var px := 15
	var col := UiSkin.PAPER_INK
	var bold := false
	var wide := 280.0
	var _lines: Array = []             # [[x, y, word or key, is it a key]]

	func _init(px_ := 15, col_ := UiSkin.PAPER_INK, bold_ := false, wide_ := 280.0) -> void:
		px = px_
		col = col_
		bold = bold_
		wide = wide_
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func put(t: String) -> void:
		visible = t != ""
		if t == text:
			return
		text = t
		_break()

	func _parts() -> Array:
		var out := []                  # [text, is a key, joined to the one before]
		for w in text.replace("\n", " \n ").split(" ", false):
			var from := w.find("{")
			var to := w.find("}")
			if from < 0 or to < from:
				out.append([w, false, false])
				continue
			if from > 0:
				out.append([w.left(from), false, false])
			var a := w.substr(from + 1, to - from - 1)
			var first := true
			for k: String in ["move_up", "move_left", "move_down", "move_right"] if a == "walk" else [a]:
				out.append([UiSkin.key(k), true, not first or from > 0])
				first = false
			if to < w.length() - 1:
				out.append([w.substr(to + 1), false, true])
		return out

	func _break() -> void:
		var f := UiSkin.font("b" if bold else "t")
		var gap := f.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var high := px + 9.0
		var x := 0.0
		var y := 0.0
		_lines.clear()
		for p: Array in _parts():
			if p[0] == "\n":
				x = 0.0
				y += high + 5.0
				continue
			var w := UiW.Key.cap_width(p[0], px - 2) if p[1] else f.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			var lead: float = (2.0 if p[1] else 1.0) if p[2] else (gap if x > 0.0 else 0.0)
			if x > 0.0 and x + lead + w > wide and not (p[2] and not p[1]):
				x = 0.0
				y += high
				lead = 0.0
			_lines.append([x + lead, y, p[0], p[1]])
			x += lead + w
		custom_minimum_size = Vector2(wide, y + high)
		queue_redraw()

	func _draw() -> void:
		var f := UiSkin.font("b" if bold else "t")
		for l: Array in _lines:
			if l[3]:
				UiW.Key.paint(self, Vector2(l[0], l[1]), l[2], px - 2)
			else:
				draw_string(f, Vector2(l[0], l[1] + px + 2.0), l[2], HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _init(ui_: UiRoot) -> void:
	ui = ui_


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks = Control.new()
	_marks.custom_minimum_size = Vector2(WIDE - 36.0, 8)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	_name = UiSkin.lab("", UiSkin.PAPER_RED, 21, true)
	_name.add_theme_font_override("font", UiSkin.font("b"))
	_words = Words.new()
	_hint = Words.new(15, UiSkin.PAPER_RED, true)
	_how = Words.new(15, UiSkin.PAPER_INK, true)
	_count = UiSkin.lab("", UiSkin.PAPER_INK, 15, true)
	_next = UiW.Btn.new("Next", func() -> void: _done(), "go").big(120, 34, 15)
	_skip = UiW.Btn.new("Skip this step", skip)
	var leave := UiW.Btn.new("Leave", func() -> void: leave_for("learn"))
	_row = UiSkin.row([_next, _skip, leave], 6)
	_switches = UiSkin.col([], 4)
	_free_row = UiSkin.col([UiSkin.row([UiW.Btn.new("Next new thing", func() -> void: leave_for(Fresh.MARK + Fresh.after(Fresh.bare(id))), "go").big(146, 34, 15), UiW.Btn.new("Start over", again)], 6),
		UiW.Btn.new("Back to What's new", func() -> void: leave_for("fresh"))], 6)
	_card = UiSkin.paper([_marks, _name, _words, _switches, _count, _how, _hint, _row, _free_row], 6)
	_card.add_theme_stylebox_override("panel", UiSkin.art("frame", 14, 12))      # it stands over the world, not on a sheet
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.custom_minimum_size.x = WIDE
	_name.add_theme_color_override("font_color", UiSkin.PAPER_RED)
	_count.add_theme_color_override("font_color", UiSkin.DIM)
	add_child(_card)
	visible = false


# ---------------------------------------------------------------- what the rest of the menus ask

func on() -> bool:
	return id != ""


## Something new is being tried ("What's new"): nothing of it is kept, not even what is explained only once.
func trying() -> bool:
	return on() and free


func rest() -> float:
	return RESPAWN_FREE if free else RESPAWN


func shown() -> bool:
	return on() and _card.visible


func over_ui(m: Vector2) -> bool:
	return on() and (_card.visible and _card.get_global_rect().has_point(m) or _end != null and _end.get_global_rect().has_point(m))


## Where the card ends, so the list of friends stands below it.
func bottom() -> float:
	return _card.position.y + _card.size.y + 8.0


## What to light up in the menus, the way Guide.todo gives it.
func goal() -> Dictionary:
	if not on() or over or _won >= 0.0 or _step.is_empty():
		return {}
	var g := {}
	if _step.has("guide"):
		g = Guide.todo(_look(), _step.guide)
	elif _step.has("goal"):
		g = _step.goal.call()
	elif _step.has("look") and _step.look[0] != "target":
		g = {"id": "look", "nav": _step.look[0], "tab": _step.look[1], "in": "Look round, then close it with {close}"}
		if g.tab == "":
			g.erase("tab")
	return g


## A marker in the world: [where, icon, line, second line] or []
func point() -> Array:
	return _step.point.call() if on() and not over and _won < 0.0 and _step.has("point") else []


# ---------------------------------------------------------------- the runner

## A lesson's game has started. main_ is main.gd
func begin(main_: Node, id_: String, klass_ := SKILL, pick_ := "") -> void:
	main = main_
	id = id_
	klass = klass_
	free = Fresh.bare(id) != ""
	pick = pick_
	over = false
	_drop_end()
	_foes.clear()
	_spec = []
	_n.clear()
	_when.clear()
	_red.clear()
	_clock = 0.0
	_act = ""
	Rules.begin(sim(), id)
	fighter().hand = "blade" if id != "klass" else Gear.main_hand(klass)
	if free:
		_begin_free()
		return
	match id:
		"klass":
			Rules.base(sim(), ui.pid, ["power"])
			_factory()
		"money": Rules.base(sim(), ui.pid, ["farm", "fields", "drill", "power", "kitchen"])
		"siege":
			Sim.Raid.take(sim())          # 5.12: the camp stands on the ground of the ore depot, so here it is taken already
			Rules.base(sim(), ui.pid, ["power"])
			_factory()
			arm("pistol")
			have({"steel": 120, "fuel": 60, "bread": 60, "shell": 40, "ration": 40, "ammo": 200})
		"moves":
			var c: Dictionary = company()
			if not "sabre" in c.owned_gear:
				c.owned_gear.append("sabre")
			me().weapon = "sabre"
		"depot":
			have({"shell": 90, "bread": 40, "ammo": 200})
			company().orders["sell"] = false      # the shells stay in storage
	var hq := home()
	_spot = Rules.raid(sim(), ui.pid) if id == "depot" else hq + Vector2(6, 6) if id == "cards" else Rules.open(sim(), hq, 14.0, 26.0) if id != "siege" else Rules.open(sim(), World.lair("hills"), 30.0, 48.0, 9.0)
	fighter().warp(_spot)
	_list = Lessons.new()
	_list.s = self
	steps = _list.steps(id)
	visible = true
	_start(0)


## Something new: the place is made ready, then its one step runs for as long as you like.
func _begin_free() -> void:
	have({"ammo": 200})
	company().orders["sell"] = false      # what is handed out stays in storage
	Rules.cash(sim(), ui.cid)
	if Gear.main_hand(klass) == "gun":
		fighter().hand = "gun"
	_news = Fresh.new()
	_news.s = self
	var step := _news.step(Fresh.bare(id))
	_fit_pick(step)
	_spot = step.start.call() if step.has("start") else Rules.open(sim(), home(), 14.0, 26.0)
	fighter().warp(_spot)
	steps = [step]
	visible = true
	_start(0)
	_fill_switches()


## The things to pick from. They may depend on the class.
func _picks(step: Dictionary) -> Array:
	return step.picks.call() if step.get("picks") is Callable else step.get("picks", [])


func _fit_pick(step: Dictionary) -> void:
	var picks := _picks(step)
	if not picks.any(func(p: Array) -> bool: return p[0] == pick):
		pick = String(picks[0][0]) if not picks.is_empty() else ""


## The class and the pick, as buttons on the card.
func _fill_switches() -> void:
	for k in _switches.get_children():
		_switches.remove_child(k)
		k.queue_free()
	var rows: Array = []
	if _step.get("klass", false):
		rows.append(["Class", Gear.STARTERS.keys().map(func(k: String) -> Array: return [k, "Explosives" if k == "blast" else String(Gear.FAMILIES[k].title)]), klass, set_klass, "klass"])
	if _step.has("picks"):
		rows.append([_step.pick_name, _picks(_step), pick, set_pick, "pick"])
	var many: bool = rows.any(func(r: Array) -> bool: return r[1].size() > 8)      # a long list: smaller buttons, or the card runs into the bars at the bottom
	for r: Array in rows:
		if not many:
			_switches.add_child(UiSkin.lab(r[0], UiSkin.PAPER_INK, 14, true))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 5)
		flow.add_theme_constant_override("v_separation", 5)
		for x: Array in r[1]:
			var b := UiW.Btn.new(x[1], (r[3] as Callable).bind(x[0]), "on" if x[0] == r[2] else "")
			b.set_meta(r[4], x[0])
			if many:
				b.custom_minimum_size.y = 24.0
				b.add_theme_font_size_override("font_size", 12)
			flow.add_child(b)
		_switches.add_child(flow)


func set_pick(to: String) -> void:
	if not free or over or to == pick:
		return
	pick = to
	_start(0)
	_fill_switches.call_deferred()        # the button that was pressed is one of them


## Another class on the spot, with its weapon in the hand. In a real game that takes a walk to headquarters.
func set_klass(to: String) -> void:
	if not free or to == klass:
		return
	if Gear.change(me(), company(), to) != "":
		return
	klass = to
	sim().change_character(ui.pid, to)
	fighter().set_gear(Sim.look(sim().state, ui.pid))
	fighter().hand = Gear.main_hand(to)
	if _step.get("picks") is Callable:
		_fit_pick(_step)
		_start(0)
	_fill_switches.call_deferred()


## Start over: the same thing from the beginning, with the class and the pick you have now.
func again() -> void:
	leave_for(id)


func end() -> void:
	id = ""
	free = false
	_news = null
	_step = {}
	steps = []
	_list = null
	_foes.clear()
	_drop_end()
	visible = false


func _factory() -> void:
	have({"steel": 60})
	Rules.put(sim(), ui.pid, "generator")
	Rules.put(sim(), ui.pid, "factory")


func _start(i: int) -> void:
	if _step.has("leave"):
		_step.leave.call()
	at = i
	if i >= steps.size():
		_finish()
		return
	_step = steps[i]
	_n.clear()
	_when.clear()
	_since = 0.0
	_won = -1.0
	_opened = false
	_stood = 0.0
	_speed = 0.0
	ui.stop_building()                    # what the last step had in hand
	var spec: Array = _step.foes.call() if _step.get("foes") is Callable else _step.get("foes", [])
	if spec != _spec:                     # the same list keeps them standing
		Rules.clear(sim(), _foes.map(func(x: Array) -> int: return x[0]))
		_foes.clear()
		_spec = spec
		_due = spec.map(func(_l: Array) -> Array: return [0.3, 0])
	if _step.has("enter"):
		_step.enter.call()
	_show()
	if i > 0:
		Audio.cue("equip")


## After every step of the fighter. happened: what it did
func frame(dt: float, happened: Array) -> void:
	if not on() or fighter() == null:
		return
	_clock += dt
	_since += dt
	for e: Dictionary in happened:
		_own(e)
	_watch()
	_hold -= dt
	if _hold <= 0.0:
		_hold = 0.5
		Rules.hold(sim())
		Rules.cash(sim(), ui.cid, 20000.0)
	if over:
		return
	_keep_foes(dt)
	if _won >= 0.0:
		_won += dt
		if _won >= CHEER:
			_start(at + 1)
		return
	if _step.has("tick"):
		_step.tick.call()
	if _step.has("fast"):                 # the rules run ahead: nobody has to wait for a harvest
		_speed += float(_step.fast) * dt
		while _speed >= Session.STEP:
			_speed -= Session.STEP
			sim().step(Session.STEP)
	if _step.has("look"):
		var open: bool = _is_open(_step.look)
		_opened = _opened or open
		if _opened and not open:
			_done()
			return
	elif _step.has("back") and _since > 1.0 and _step.back.call():
		_start(at - 1)
		return
	elif _ready_now():
		_done()


func _ready_now() -> bool:
	if _since < 0.4:
		return false
	if _step.has("guide"):
		return Guide.done(_look(), _step.guide)
	if _step.has("done"):
		return _step.done.call()
	if _step.has("count"):
		var c: Array = _step.count.call()
		return int(c[0]) >= int(c[1])
	return false


func _done() -> void:
	if over or _won >= 0.0 or not on():
		return
	_won = 0.0
	Audio.cue("reloaded")
	_show()


## The button: what the step asks for is done for you when a later step needs it.
func skip() -> void:
	if over or _won >= 0.0 or not on():
		return
	if _step.has("skip"):
		_step.skip.call()
	elif _step.has("guide"):
		Rules.base(sim(), ui.pid, [_step.guide])
	ui.stop_building()
	_start(at + 1)


func _is_open(look: Array) -> bool:
	if look[0] == "target":
		return ui._panels["target"].visible and String(ui.state.builds.get(ui.target, {}).get("kind", "")) == look[1]
	return ui._panels[look[0]].visible and (look[1] == "" or ui._panels[look[0]].tab == look[1])


# ---------------------------------------------------------------- counting what you do

func note(key: String, n := 1) -> void:
	_n[key] = int(_n.get(key, 0)) + n
	_when[key] = _clock


func n(key: String) -> int:
	return int(_n.get(key, 0))


## Seconds since it last happened.
func ago(key: String) -> float:
	return _clock - float(_when.get(key, -99.0))


func recent(key: String) -> bool:
	return _when.has(key) and _clock - float(_when[key]) < LATELY


## Seconds since the step began.
func t() -> float:
	return _since


func _own(e: Dictionary) -> void:
	var what := String(e.get("what", ""))
	if e.kind != "fx":
		note("me:" + String(e.kind))
		if what != "":
			note("me:%s:%s" % [e.kind, what])
		if e.has("spell") or e.kind == "cast":
			note("cast:" + String(e.get("spell", e.get("id", what))))
		return
	note("fx:" + what)
	match what:
		"shoot", "beam":
			if what == "beam" or int(e.get("heavy", 0)) >= 1:
				note("power_shot")
		"own":                            # 6.3: an item's own attack
			if e.get("own", "") == "heavy":
				note("power_shot" if Gear.GUNS.has(e.get("id", "")) else "act:heavy")
		"power":
			note("power" if int(e.get("lvl", 0)) >= 1 else "weak_heavy")
		"swap":
			if e.has("sta"):
				note("breath")
		"draw_end":
			if not e.get("done", false):
				note("draw_off")
		"reloaded":
			if recent("fx:roll"):
				note("roll_load")


## An act that began since the last frame, a red blow that passed you by, a lock.
func _watch() -> void:
	var f := fighter()
	if f.act != _act:
		_act = f.act
		note("act:" + _act)
		if (_act == "heavy" or _act == "own" and f.own_what == "heavy") and f._lvl == 0:
			note("weak_heavy")
	if int(main._lock) != _was_lock:
		_was_lock = int(main._lock)
		if _was_lock != 0:
			note("locked")
	for x: Array in _foes:
		var foe: Dictionary = ui.state.foes.get(x[0], {})
		var red: bool = foe.get("act", "") == "attack" and foe.get("atk", {}).get("red", false)
		if red and not _red.has(x[0]):
			_red[x[0]] = [n("fx:hurt"), n("fx:roll")]
		elif not red and _red.has(x[0]):
			var was: Array = _red[x[0]]
			_red.erase(x[0])
			if foe.get("act", "") != "dead" and n("fx:hurt") <= int(was[0]) and n("fx:roll") > int(was[1]):
				note("dodged")


## What the rules say happened. ui_root passes every event on
func event(e: Dictionary) -> void:
	if not on():
		return
	var kind := String(e.get("kind", ""))
	if kind == "foe_hit":
		if int(e.get("pid", e.get("cid", 0))) == ui.pid and float(e.get("n", 0.0)) > 0.0:
			note("hit:" + String(e.get("how", "")))
			if e.get("how", "") == "blast" and (n("crack_roll") == 0 or _clock - float(_when.crack_roll) > 0.6):
				note("crack_roll")            # one charge, however many it hit
			if e.get("boost", false):
				note("boost")
		return
	if kind == "cash":
		if Sim.mine(e, ui.pid, ui.cid) and float(e.get("n", 0.0)) > 0.0:
			note("ev:cash")
		return
	if kind == "ping" and int(e.get("pid", 0)) == ui.pid:
		note("ping")
	if e.has("pid") and int(e.pid) != ui.pid and kind in ["kit", "special", "move", "ride"]:
		return
	note("ev:" + kind)
	if e.has("what"):
		note("ev:%s:%s" % [kind, e.what])


## A command left for the rules; the answer comes back at once, because a lesson is played on this machine.
func sent(what: String, _args: Dictionary) -> void:
	_asked = what if on() else ""


func answer(text: String) -> void:
	if _asked != "" and text == "":
		note("cmd:" + _asked)
	_asked = ""


# ---------------------------------------------------------------- creatures

func _keep_foes(dt: float) -> void:
	var up := []
	up.resize(_spec.size())
	up.fill(0)
	for x: Array in _foes.duplicate():
		var f: Dictionary = ui.state.foes.get(x[0], {})
		var line: Array = _spec[x[1]]
		var once: bool = line.size() > 4
		if f.is_empty() or f.act == "dead":
			_foes.erase(x)
			_due[x[1]][0] = AGAIN
			continue
		if UiFacts.spot(f).distance_to(pos()) > (FAR if not line[1].has("apart") else FAR_MANY) and not fighter().down:
			Rules.clear(sim(), [x[0]])
			_foes.erase(x)
			_due[x[1]] = [0.2, int(_due[x[1]][1]) - 1]
			continue
		up[x[1]] += 1
		if line[1].get("eager", false):   # the lesson is about one move: it does not keep you waiting for the next
			var mind: Dictionary = sim().foes._mind(x[0], f)
			mind.cd.clear()
			if not once:
				mind.gap = minf(float(mind.gap), 0.9)
	if fighter().down:
		return
	for i in _spec.size():
		var line: Array = _spec[i]
		_due[i][0] -= dt
		if up[i] >= int(line[2]) or _due[i][0] > 0.0 or line.size() > 4 and int(_due[i][1]) >= int(line[2]):
			continue
		var turn := fighter().dir + (_foes.size() - 0.5 * (int(line[2]) - 1)) * 0.75
		var spot := _in_view(turn, float(line[3])) if not line[1].has("apart") else _apart(float(line[3]), float(line[1].apart))
		var fid := Rules.foe(sim(), ui.pid, String(line[0]), spot, line[1])
		if fid != 0:
			_foes.append([fid, i])
			_due[i] = [0.15, int(_due[i][1]) + 1]


## The same for one of many: about that far away, at least so many metres from the others, at most NEXT_TO, and near where it all began:
## that ground is open, and it leads you back when you have wandered off.
func _apart(far: float, least: float) -> Vector2:
	var best := Vector2.INF
	var most := -INF
	for i in 60:
		var p := _in_view(randf_range(-PI, PI), far * randf_range(0.6, 1.6))
		var near := 99.0
		for f: Dictionary in _mine():
			if f.act != "dead" and f.get("still", false):
				near = minf(near, UiFacts.spot(f).distance_to(p))
		var score := minf(near, least) * 2.0 - maxf(0.0, p.distance_to(_spot) - Rules.ROOM) * 0.5 - (maxf(0.0, near - NEXT_TO) if near < 99.0 else 0.0) - (6.0 if p.distance_to(pos()) < 3.5 else 0.0)
		if score > most:
			most = score
			best = p
		if score >= least * 2.0:
			break
	return best


## Open ground about that far away, on the part of the screen that no sheet covers.
func _in_view(turn: float, far: float) -> Vector2:
	var free := Rect2(LEFT + WIDE + 60.0, UiHud.BAR + 80.0, 0, 0)
	free.end = Vector2(ui.free_right() - 60.0, size.y - 150.0).max(free.position)      # an open page can cover all of it
	for i in 16:
		var a := turn + (0.4 * ceilf(i / 2.0) * (1.0 if i % 2 == 0 else -1.0))
		var to := Rules.beside(sim(), pos(), a, far)
		if absf(to.distance_to(pos()) - far) < 1.0 and free.has_point(main.view.world_to_screen(to)):
			return to
	return Rules.beside(sim(), pos(), turn, far)


func _mine(kind := "") -> Array:
	return _foes.map(func(x: Array) -> Dictionary: return ui.state.foes.get(x[0], {})).filter(func(f: Dictionary) -> bool: return not f.is_empty() and (kind == "" or f.kind == kind))


# ---------------------------------------------------------------- what the lessons ask for (ui/lessons.gd)

func sim() -> Sim:
	return main.session.sim


func fighter() -> Fighter:
	return main.fighter


func pos() -> Vector2:
	return fighter().pos


func company() -> Dictionary:
	return sim().state.companies[ui.cid]


func me() -> Dictionary:
	return sim().state.players[ui.pid]


func _look() -> Dictionary:
	return Guide.look(ui.state, sim().world, ui.cid, ui.pid)


func home() -> Vector2:
	return sim().hq_pos(ui.cid)


func far_from_home(d: float) -> bool:
	return pos().distance_to(home()) > d


func locked() -> bool:
	return int(main._lock) != 0


func go(to: Vector2) -> void:
	_spot = Rules.open(sim(), to, 0.0, 8.0, 2.0)
	fighter().warp(_spot)


## Down in a lesson: up again on the spot, or where the step began.
func up_again() -> void:
	var f := fighter()
	if f.stays_down():
		f.revive(1.0)
	else:
		f.respawn(_spot if not ui.facts.inside() and pos().distance_to(_spot) < 60.0 else pos())
	f.hp = f.max_hp
	f.flasks = maxi(f.flasks, 2)


func beside(d: float) -> Vector2:
	return Rules.beside(sim(), pos(), fighter().dir, d)


func have(goods: Dictionary) -> void:
	Rules.stock(sim(), ui.cid, goods)


## A gun if you have none, and what is in your hand.
## gun: the pistol of the first classes. Another class gets the gun it starts with (6.1)
func arm(gun: String, hand := "") -> void:
	if not Gear.can_hold(Gear.klass_of(me()), gun):
		gun = String(Gear.STARTERS[Gear.klass_of(me())].gun)
		if Gear.GUNS[gun].get("magic", false):      # 6.3: a lesson about guns needs one that fires bullets
			gun = {"blade": "returner", "engineer": "rivet"}.get(Gear.klass_of(me()), gun)
	var held := String(me().get("gun", ""))
	if held == "" or Gear.GUNS.get(held, {}).get("magic", false):
		if not gun in company().owned_gear:
			company().owned_gear.append(gun)
		me()["gun"] = gun
	have({"ammo": 60})
	if hand != "":
		fighter().set_gear(Sim.look(sim().state, ui.pid))
		fighter().hand = hand


## Any weapon or gun, owned and in the hand at once.
func hold(id_: String) -> void:
	if not id_ in company().owned_gear:
		company().owned_gear.append(id_)
	var gun := Gear.GUNS.has(id_)
	me()["gun" if gun else "weapon"] = id_
	have({"ammo": 60})
	fighter().set_gear(Sim.look(sim().state, ui.pid))
	fighter().hand = "gun" if gun else "blade"


## Puts on what was just handed out.
func wear() -> void:
	fighter().set_gear(Sim.look(sim().state, ui.pid))


func any_act(kind: String, act: String) -> bool:
	return _mine(kind).any(func(f: Dictionary) -> bool: return f.act == act)


## Keeps its balance shaken: the next good blow or parry brings it down.
func shake(kind: String, least: float) -> void:
	for f: Dictionary in _mine(kind):
		if f.act != "stagger":
			f.posture = maxf(float(f.posture), least)


func marked(what: String) -> bool:
	return _mine().any(func(f: Dictionary) -> bool: return float(f.get(what, 0.0)) > 0.0)


func crack_all() -> void:
	for x: Array in _foes:
		if ui.state.foes.has(x[0]) and float(ui.state.foes[x[0]].get("crack", 0.0)) < 1.0:
			sim().foes.brand(x[0], "crack", 2)


func marker(place: Variant, icon: String, title: String) -> Array:
	if place is Dictionary and place.is_empty():
		return []
	var to: Vector2 = place if place is Vector2 else place.at
	return [to, icon, title, "%d m" % roundi(to.distance_to(pos()))]


func home_sign() -> Array:
	return marker(home(), "home", "Headquarters")


func _own_build(kind: String) -> Dictionary:
	var best := {}
	for b: Dictionary in ui.state.builds.values():
		if b.kind == kind and int(b.cid) == ui.cid and (best.is_empty() or Sim.build_pos(b).distance_to(pos()) < Sim.build_pos(best).distance_to(pos())):
			best = b
	return best


func build_sign(kind: String, title: String, low: String) -> Array:
	var b := _own_build(kind)
	return [] if b.is_empty() else [Sim.build_pos(b), "make" if kind != "camp" else "camp", title, low]


## In a lesson nobody waits for a new warp pad.
func warm_pad() -> void:
	var b := _own_build("warp_pad")
	if not b.is_empty():
		b["warm"] = minf(float(b.get("warm", 0.0)), float(ui.state.t) + 2.0)


func has(kind: String) -> bool:
	return not _own_build(kind).is_empty()


func built(kind: String) -> bool:
	return n("ev:built:" + kind) > 0


func far_from(kind: String, d: float) -> bool:
	var b := _own_build(kind)
	return b.is_empty() or Sim.build_pos(b).distance_to(pos()) > d


## A building as a goal: power or land comes first when it is short, as in the start guide.
func build_goal(kind: String, tab: String, place: String) -> Dictionary:
	return Guide._build(_look(), kind, "", tab, kind, place)


func put(kind: String) -> void:
	Rules.cash(sim(), ui.cid)
	have({"steel": 60, "parts": 20})
	var g := build_goal(kind, "", "")
	for i in 6:
		if g.get("pick", kind) == kind:
			break
		if g.pick == "claim":
			sim().command(ui.pid, "claim", {"cx": g.plot.x, "cy": g.plot.y})
		else:
			Rules.put(sim(), ui.pid, g.pick)
		sim()._refresh(ui.cid)
		g = build_goal(kind, "", "")
	Rules.put(sim(), ui.pid, kind)


func contract() -> void:
	have({"bread": 30})
	for c: Dictionary in ui.state.contracts:
		if c.good == "bread" and int(c.n) <= 30:
			return
	sim().state.contracts.push_front({"id": sim().new_id(), "good": "bread", "n": 24, "pay": 800, "ends": float(ui.state.t) + 900.0, "done": {}})


func points(least: int) -> void:
	me().points = maxi(int(me().get("points", 0)), least)


func letter() -> void:
	if not company().mail.any(func(m: Dictionary) -> bool: return not m.read):
		SimMail._write(sim(), ui.cid, SimMail._box(sim(), ui.cid), "any", {})


## Takes you near the closest crate or nest. A nest for a lesson falls quickly.
func near_place(what: String, d: float) -> Dictionary:
	var x := Rules.nearest(sim(), what, pos(), 1 if what == "nest" else 0)
	if x.is_empty():                      # the depot can stand where the only easy nest would be
		x = Rules.nearest(sim(), what, pos())
	if x.is_empty():
		return {}
	go(Rules.open(sim(), x.at, d, d + 8.0, 3.0))
	if what == "nest":
		sim().state.nests[x.id].hp = minf(float(sim().state.nests[x.id].hp), 160.0)
	return x


func find_item() -> void:
	if company().items.is_empty():
		SimItems.give(sim(), ui.cid, SimItems.roll(sim(), 1.0, 1))


## Full power, here and in the host's own count.
func power_up() -> void:
	fighter().built = float(Fighter.POWER_MAX)
	sim().need_foes()
	sim().foes.add_power(ui.pid, Fighter.POWER_MAX)


## One bullet left, in the host's own count too: it takes a gun that never fired for a full one.
func last_bullet() -> void:
	var f := fighter()
	f.mag = 1
	sim().need_foes()
	sim().foes.mags[ui.pid] = {"gun": f.gun, "n": 1, "t": sim().state.t}


## Everything the siege of the Warden asks for: the depot taken, a full camp and a mortar on its ground, a factory at home that makes more shells.
func siege_ready() -> void:
	Sim.Raid.take(sim())
	Rules.base(sim(), ui.pid, ["power"])
	_factory()
	arm("pistol")
	have({"steel": 200, "fuel": 100, "bread": 100, "shell": 100, "ration": 80, "ammo": 300})
	Rules.put(sim(), ui.pid, "camp")
	sim()._index()
	Rules.put(sim(), ui.pid, "mortar")
	var b := _own_build("camp")
	if not b.is_empty():
		for g: String in ["shell", "ration", "ammo"]:
			b.store[g] = SimSiege.cap(g)


# ---- cards, the ore depot, the company files

func give_pack() -> void:
	if Packs.of(me()).is_empty():
		SimPacks.give(sim(), ui.pid, "basic", "farm")


func rip() -> void:
	for x: Dictionary in Packs.of(me()).duplicate():
		sim().command(ui.pid, "pack", {"id": x.id})


## These cards are in the hand, unless they are on a move already.
func deal(ids: Array) -> void:
	for id_: String in ids:
		if SimDeck.every(me()).all(func(x: Dictionary) -> bool: return x.id != id_):
			SimDeck.add(sim(), ui.pid, id_)


func stacked() -> Array:
	return Deck.stack(me(), "attack")


## Puts them on the attack in this order, whatever stood there. In a fight or far from home too: only a lesson does this.
func stack(ids: Array) -> void:
	deal(ids)
	var d := SimDeck.book(me())
	d.bag.append_array(d.on.get("attack", []))
	d.on["attack"] = []
	for id_: String in ids:
		var x: Dictionary = d.bag.filter(func(k: Dictionary) -> bool: return k.id == id_)[0]
		d.bag.erase(x)
		d.on.attack.append(x)


func depot() -> Dictionary:
	return Sim.Raid.base(ui.state)


func broken(i: int) -> bool:
	return Sim.Raid.ours(ui.state) or not Sim.Raid.alive(depot(), i)


func break_part(i: int) -> void:
	if not broken(i):
		sim().hurt_part(i, 1.0e6, ui.pid, "melee")


## The room of the depot you are in, -1 outside.
func room() -> int:
	return Sim.Raid.room_at(depot(), pos())


func to_room(i: int) -> void:
	fighter().warp(Sim.Raid.Halls.door() if i == 0 else Sim.Raid.room(depot(), i).get_center())


func read_plaques(ids: Array) -> void:
	var b := depot()
	for k: int in ids:
		if not k in b.clues:
			b.clues.append(k)
	b.v = int(b.v) + 1


## The bell that comes next, or the door on the way to it.
func next_bell() -> Array:
	var b := depot()
	if broken(Sim.Raid.VAULT):
		return []
	if room() != 5:
		return marker(Sim.Raid.at_of(b, 11), "mark", "Break this door" if not broken(11) else "The music room")
	return marker(Sim.Raid.at_of(b, Sim.Raid.BELL + int(b.order[mini(int(b.rung), 3)])), "mark", "Hit this bell")


func open_ballroom() -> void:
	var b := depot()
	for k: int in b.order:
		sim().hurt_part(Sim.Raid.BELL + k, 1.0, ui.pid, "melee")
	b.hp[Sim.Raid.VAULT] = minf(0.0, float(b.hp[Sim.Raid.VAULT]))
	b.v = int(b.v) + 1


func beat_foreman() -> void:
	var b := depot()
	sim().state.foes.erase(int(b.get("bfid", 0)))
	b.boss = "dead"
	b.ward = 0.0
	b.v = int(b.v) + 1
	fighter().warp(Sim.Raid.at_of(b, Sim.Raid.CORE) + Vector2(0, 5))


## Its people and its walls are weak here, and you can't fall.
func ease_depot() -> void:
	var f := fighter()
	var b := depot()
	if not b.has("eased") and not b.is_empty():
		b["eased"] = true
		for i in b.hp.size():
			if Sim.Raid.kind(i) in ["gate", "gun", "spawner", "door", "blast", "core"]:
				b.hp[i] = float(b.hp[i]) * 0.3 if float(b.hp[i]) > 0.0 else b.hp[i]
		b.v = int(b.v) + 1
	f.hp = maxf(f.hp, f.max_hp * 0.35)
	for x: Dictionary in sim().state.foes.values():
		if not x.has("eased") and int(x.cid) == 0:
			var k := 0.2 if Attacks.FOES[x.kind].get("boss", false) else 0.4
			x["eased"] = true
			x.max *= k
			x.hp *= k


## What a real game brings after the capture stays away.
func no_storm() -> void:
	var b := depot()
	b["storm"] = {}
	b["rest"] = {"left": [], "next": 0.0, "pid": 0}
	b.erase("prize")


func files() -> Array:
	return Sim.Files.found(ui.state)


func find_file(id_: String) -> void:
	Sim.Files.find(sim(), id_, ui.pid, pos())


## Beside the nest in the hills that is nearest to the Warden's lair, and it breaks soon. Returns {"id", "at"}
func near_hills_nest() -> Dictionary:
	var x := Rules.nearest(sim(), "nest", World.lair("hills"))
	if x.is_empty():
		return {}
	go(Rules.open(sim(), x.at, 12.0, 20.0, 3.0))
	sim().state.nests[x.id].hp = minf(float(sim().state.nests[x.id].hp), 160.0)
	return x


func lost_siege() -> bool:
	return n("ev:siege:lost") > 0 or ui.venture.siege().get("phase", "") == "lost"


## Creatures in the Rift, for somebody who has just learned to fight.
func weaken(k: float) -> void:
	for f: Dictionary in sim().state.foes.values():
		if not f.has("eased") and World.in_rift(UiFacts.spot(f)) and int(f.cid) == 0:
			f["eased"] = true
			f.max *= k
			f.hp *= k


func soften() -> void:
	Rules.soften(sim(), 2600.0, 130.0)


func hard_line() -> String:
	var fam := ui.venture.hard()
	if fam == "":
		fam = String(ui.venture.warn().get("family", "blade"))
	return "He shrugs off %s now. %s" % [SimSiege.SHRUGS.get(fam, "blades"), {"blade": "Swap to the gun with {swap}, or cast your spells.", "gun": "Swap to your blade with {swap}, or cast your spells.",
		"blast": "The mortar does little, so go in with your blade, or shoot: {swap} swaps.", "spell": "Leave the spells and use your blade or gun: {swap} swaps."}[fam]]


## You are at the wrong building: E takes the nearest one.
func wrong_build(kind: String) -> String:
	var b: Dictionary = ui.state.builds.get(ui.target, {})
	return "" if b.is_empty() or b.kind == kind else "This is another building. Close it with {close} and stand closer to the marker"


# ---- done for you, when a step is skipped

func win_move(move: String) -> void:
	if not move in me().moves:
		me().moves.append(move)


func put_move(on_: String, move: String) -> void:
	win_move(move)
	me().move_on[on_] = move


func kit_up(least: int) -> void:
	for i in 6:
		var next := Gear.next_item(me())
		if Gear.standing(me()).n >= least or next == "":
			return
		me().kit.append(next)


func camp_at() -> Vector2:
	var b := _own_build("camp")
	return Sim.build_pos(b) if not b.is_empty() else World.lair("hills")


func enter_rift() -> void:
	go(UiFacts.portal() + Vector2(0, 4))
	sim().state.fighters[ui.pid] = fighter().to_net()
	sim().command(ui.pid, "rift", {"do": "enter"})


func leave_rift() -> void:
	sim().command(ui.pid, "rift", {"do": "leave"})


func wake_warden() -> void:
	go(World.lair("hills") + Vector2(0, 14))
	sim().state.fighters[ui.pid] = fighter().to_net()
	sim().command(ui.pid, "siege", {"do": "start"})


## Brings him down to that part of his health, and with it the turns he takes on the way.
func warden_to(part: float) -> void:
	var f := ui.venture.warden()
	if not f.is_empty():
		f.hp = minf(float(f.hp), float(f.max) * part)


func drop_anchors() -> void:
	for a: Dictionary in ui.venture.anchors():
		SimSiege.hurt_anchor(sim(), int(a.id), 9999.0, ui.pid, "melee")


# ---- the friend

func friend() -> void:
	if sim().state.players.has(2):
		return
	sim().add_player(ui.cid, "Sam", "engineer", "blast")
	var f := Fighter.new(2, Sim.look(sim().state, 2))
	f.pos = Rules.beside(sim(), pos(), 0.4, 13.0)
	sim().state.fighters[2] = f.to_net()


func friend_at() -> Vector2:
	return UiFacts.spot(sim().state.fighters.get(2, {"x": pos().x, "y": pos().y}))


func friend_down(yes: bool) -> void:
	friend()
	var f: Dictionary = sim().state.fighters[2]
	f.down = yes
	f.hp = 0.0 if yes else float(f.max)


## Sam lies there for as long as you need to learn it
func friend_waits() -> void:
	var known: Dictionary = sim().hid.get("siege", {}).get("fallen", {})
	if known.has(2):
		known[2].t = sim().state.t
		known[2].hold = minf(known[2].hold, SimSiege.REVIVE_HOLD - 0.1)


func friend_ping(again := false) -> void:
	friend()
	if again and _clock - _buzz < 5.0:
		return
	if not again:
		ping_at = Rules.beside(sim(), pos(), 2.4, 15.0)
	_buzz = _clock
	sim().command(2, "ping", {"at": [ping_at.x, ping_at.y], "what": "ground", "id": 0})


func friend_buys() -> void:
	friend()
	if n("ev:ask_spend_done") > 0 or not ui.state.get("asks", []).is_empty() or company().robots:
		return
	if not ui.state.get("rules", {}).get("ask_spend", false):
		sim().command(ui.pid, "rule", {"ask_spend": true})
	sim().command(2, "robots", {})


## Whole seconds you have stood that near to your friend, without walking off.
func held(d: float) -> float:
	_stood = _stood + get_physics_process_delta_time() if pos().distance_to(friend_at()) < d and fighter().helping else 0.0
	return _stood


# ---------------------------------------------------------------- the card

func _process(_dt: float) -> void:
	if not on():
		return
	var clear: bool = not over and ui._hud.visible and not ui.on_stage() and not ui._menu.visible and not ui._settings.visible and not ui._cards.visible and not ui._hud._intro_box.visible
	_card.visible = clear
	if clear:
		_show()
		_card.reset_size()
		_card.position = Vector2(BESIDE if ui._panels["target"].visible else LEFT, UiHud.BAR + 8.0 + (154.0 if ui.facts.inside() and not ui.left_taken() else 0.0))
		if ui.map_open():                 # your base is at the left of the map, so the card waits at the right, clear of the cannon's plate
			_card.position = Vector2(size.x - _card.size.x - 12.0, UiHud.BAR + UiMap.HEAD + (82.0 if ui._map.aim else 10.0))
	if _end != null:
		_end.reset_size()
		_end.position = ((size - _end.size) * 0.5).round()


func _show() -> void:
	if not on() or over or _step.is_empty():
		return
	var ok := _won >= 0.0
	_name.text = String(_step.title)
	for part: Control in [_marks, _row]:
		part.visible = not free
	for part: Control in [_switches, _free_row]:
		part.visible = free
	if free:
		_words.put("\n".join(_step.lines.call() if _step.lines is Callable else _step.lines))
		_count.visible = false
		_how.put("")
		_hint.put(_step.hint.call() if _step.has("hint") else "")
		return
	_words.put(_step.text.call() if _step.text is Callable else String(_step.text))
	var reads: bool = not (_step.has("done") or _step.has("count") or _step.has("guide") or _step.has("look"))
	_next.visible = reads and not ok
	_skip.visible = not reads and not ok
	var count := ""
	if ok:
		count = "Done"
	elif _step.has("count"):
		var c: Array = _step.count.call()
		count = "%d of %d" % [mini(int(c[0]), int(c[1])), int(c[1])] if int(c[1]) > 1 else ""
	_count.text = count
	_count.visible = count != ""
	var how := how_line()
	_how.put("" if ok else how)
	_hint.put(_step.hint.call() if _step.has("hint") and not ok else "")
	_marks.queue_redraw()


## Exactly what to press now, for a step that is done in the menus.
func how_line() -> String:
	var g := goal()
	if g.is_empty():
		return ""
	var nav := String(g.get("nav", ""))
	if nav == "map":
		return "{map} opens the map"
	var group := ui.group_of(nav)
	if group == "" or nav == "":
		var h := ui.goals.how()
		return ("{%s} " % h[1] if h[1] != "" else "") + String(h[0])
	var want := nav if nav != "gear" else ("kit" if g.get("tab", "") == "kit" else "gear")
	var now := ui.page_open(group)
	if now == "":
		return "{%s} opens %s" % [{"kit": "gear"}.get(want, want), {"kit": "Character", "gear": "Character", "assets": "Buildings", "bank": "the bank", "company": "Company", "skills": "Skills", "cards": "Cards"}[want]]
	if now != want:
		return "Choose %s at the top" % ui._page(group, want)[1]
	if g.has("tab") and want == "gear" and ui._panels["gear"].tab != g.tab:
		for x: Array in UiGear.weapon_tabs(UiGear.TABS_TOGETHER, Gear.klass_of(ui.my())):
			if x[0] == g.tab:
				return "Choose the %s tab" % x[1]
	return String(g.get("in", ""))


func _draw_marks() -> void:
	var w := minf(24.0, (_marks.size.x - 4.0) / maxf(steps.size(), 1.0))
	for i in steps.size():
		_marks.draw_rect(Rect2(i * w, 1, w - 4.0, 5), UiSkin.PAPER_INK if i < at or i == at and _won >= 0.0 else UiSkin.PAPER_RED if i == at else Color("b39a78"))


# ---------------------------------------------------------------- the end of a lesson

func _finish() -> void:
	over = true
	_step = {}
	Rules.clear(sim(), _foes.map(func(x: Array) -> int: return x[0]))
	_foes.clear()
	_spec = []
	ui.stop_building()
	while not ui._stack.is_empty():
		ui.close_panel(ui._stack[-1])
	ui.close_map()
	keep_done(id)
	Audio.cue("level")
	var next := Lessons.after(id)
	var lines: Array = []
	for l: String in _list.recap(id):
		var w := Words.new(16, UiSkin.PAPER_INK, false, 452.0)
		w.put(l)
		lines.append(w)
	var head := UiSkin.name_lab(String(Lessons.info(id).title), 44)
	var row := UiSkin.row([], 8)
	if next != "":
		row.add_child(UiW.Btn.new("Next: %s" % Lessons.info(next).title, func() -> void: leave_for(next), "go").big(230, 44))
	row.add_child(UiW.Btn.new("All lessons", func() -> void: leave_for("learn")).big(120, 44))
	row.add_child(UiW.Btn.new("New game", func() -> void: leave_for("solo"), "" if next != "" else "go").big(110, 44))
	_end = UiSkin.paper([UiSkin.lab("Lesson done", UiSkin.DIM, 15), head] + lines + [UiSkin.lab("", UiSkin.DIM, 6), row], 8)
	_end.add_theme_stylebox_override("panel", UiSkin.art("frame"))
	_end.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_end)


func _drop_end() -> void:
	if _end != null:
		_end.queue_free()
		_end = null


## Out of this lesson: "learn" the list, "fresh" the list of new things, "solo" a new game, or the id of another lesson or new thing.
func leave_for(where: String) -> void:
	var k := klass
	var p := pick if where == id else ""
	ui.menu_choice.emit("menu", {})
	if where in ["learn", "solo", "fresh"] or where == "klass":
		ui._title.page("learn_klass" if where == "klass" else where)
	else:
		ui.menu_choice.emit("lesson", {"lesson": where, "klass": k, "pick": p})


# ---------------------------------------------------------------- which lessons are done

static func _file() -> String:
	return Session.folder + "lessons.cfg"


static func done_list() -> Array:
	var c := ConfigFile.new()
	return c.get_value("lessons", "done", []) if c.load(_file()) == OK else []


static func keep_done(which: String) -> void:
	var list := done_list()
	if which in list:
		return
	var c := ConfigFile.new()
	c.set_value("lessons", "done", list + [which])
	c.save(_file())
