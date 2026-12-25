class_name UiStage
extends Control
## The ultimate, drawn as a rhythm game: numbered circles in order, a ring closing on each, and a grade at the end.
## Judging happens in Fighter. This only shows what it says.

const HUES: Array[Color] = [Color("e3cba6"), Color("ffb938"), Color("bd86ff")]
const GRADES := [["UNDERPERFORMED", "98a2b6"], ["MEETS EXPECTATIONS", "35d0ba"], ["RECORD PROFITS", "ffb938"], ["FLAWLESS QUARTER", "ffe9a8"]]

var _s := {}
var _c := Vector2.ZERO
var _r := 200.0
var _got: Array = []          # what each note had last frame, to catch the moment it changes
var _hits: Array = []         # [when, where, what, order]
var _show := 0.0              # fades in and out
var _grade := -1
var _grade_at := -99.0
var _end_at := -99.0          # when the fighter finished. The grade stays a moment longer
const STAY := 1.3
var _best := 0
var _pop := 0.0
var _last := -1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func busy() -> bool:
	return not _s.is_empty()


func put(stage: Dictionary, center: Vector2, radius: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var dt := clampf(now - _last, 0.0, 0.1)
	_last = now
	if stage.is_empty() and _show <= 0.0 and now - _end_at > STAY:
		visible = false
		_s = {}
		return
	visible = true
	if not stage.is_empty():
		var notes: Array = stage.get("notes", [])
		if _s.is_empty() or notes.size() != _got.size() or float(stage.get("t", 0.0)) < float(_s.get("t", 0.0)) - 0.2:
			_got.clear()
			_hits.clear()
			_grade = -1
			_best = 0
			for n: Dictionary in notes:
				_got.append(int(n.get("got", -1)))
		_c = center
		_r = radius
		for i in notes.size():
			var g := int(notes[i].get("got", -1))
			if g != _got[i]:
				_got[i] = g
				if g >= 0:
					_hits.append([now, notes[i]["p"], g, i])
					_pop = 1.0 if g > 0 else 0.0
		_best = maxi(_best, int(stage.get("combo", 0)))
		if _grade < 0 and not notes.is_empty() and not _got.has(-1):
			_judge(now)
	elif not _s.is_empty() and _grade < 0 and not _got.is_empty():
		_judge(now)
	if stage.is_empty() and not _s.is_empty():
		_end_at = now
	_s = stage.duplicate() if not stage.is_empty() else {}
	_show = move_toward(_show, 0.0 if stage.is_empty() else 1.0, dt * 5.0)
	_pop = move_toward(_pop, 0.0, dt * 6.0)
	_hits = _hits.filter(func(h: Array) -> bool: return now - float(h[0]) < 0.8)
	queue_redraw()


func _judge(now: float) -> void:
	var sum := 0.0
	for g: int in _got:
		sum += {2: 1.0, 1: 0.6}.get(g, 0.0)
	var k := sum / _got.size()
	_grade = 3 if k >= 0.999 else (2 if k >= 0.75 else (1 if k >= 0.4 else 0))
	_grade_at = now


func _at(p: Vector2) -> Vector2:
	return _c + p * _r


func _word(at: Vector2, s: String, px: int, c: Color, f := "t") -> void:
	var ft := UiSkin.font(f)
	var w := ft.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	at -= Vector2(w * 0.5, -px * 0.36)
	draw_string_outline(ft, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(6, px / 4), Color(0.01, 0.01, 0.03, c.a * 0.9))
	draw_string(ft, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)


func _draw() -> void:
	var now := _last
	if _show > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.012, 0.025, 0.22 * _show))
		draw_circle(_c, _r * 1.36, Color(0.02, 0.025, 0.045, 0.3 * _show), true, -1.0, true)
		draw_arc(_c, _r * 1.36, 0, TAU, 96, Color(UiSkin.BONE, 0.35 * _show), 2.0, true)
	if not _s.is_empty():
		_notes()
	for h: Array in _hits:
		if _grade < 0 or now - _grade_at < 0.12:
			_burst(_at(h[1]), now - float(h[0]), int(h[2]), int(h[3]))
	if not _s.is_empty() and _grade < 0:
		_counters()
	var age := now - _grade_at
	if _grade >= 0 and (not _s.is_empty() or now - _end_at < STAY):
		_finish(age, 1.0 if not _s.is_empty() else clampf((STAY - (now - _end_at)) * 3.0, 0.0, 1.0))


func _notes() -> void:
	var t := float(_s.get("t", 0.0))
	var lead := maxf(float(_s.get("lead", 0.8)), 0.1)
	var notes: Array = _s.get("notes", [])
	var rad := clampf(_r * 0.175, 24.0, 56.0)
	# next = the only one that can be hit
	var next := -1
	for i in notes.size():
		if int(notes[i].get("got", -1)) < 0:
			next = i
			break
	if next < 0:
		return
	# the way ahead, drawn first so circles sit on top
	for i in range(next + 1, notes.size()):
		var k := _seen(t, float(notes[i]["at"]), lead)
		if k <= 0.0:
			break
		var a := _at(notes[i - 1]["p"])
		var b := _at(notes[i]["p"])
		var u := (b - a).normalized()
		if a.distance_to(b) > rad * 2.2:
			var from := a + u * (rad + 6.0)
			var to := b - u * (rad + 6.0)
			draw_line(from, from.lerp(to, minf(k * 2.0, 1.0)), Color(1, 1, 1, 0.42 * minf(k * 3.0, 1.0)), 4.0, true)
	for i in range(notes.size() - 1, next - 1, -1):
		var n: Dictionary = notes[i]
		var k := _seen(t, float(n["at"]), lead)
		if k <= 0.0:
			continue
		var at := _at(n["p"])
		var c := HUES[(i / 4) % HUES.size()]
		var al := minf(k * 4.0, 1.0)
		var first := i == next
		draw_circle(at, rad + 5.0, Color(0.01, 0.01, 0.03, 0.8 * al), true, -1.0, true)
		draw_circle(at, rad, Color(c.darkened(0.45 if first else 0.7), 0.95 * al), true, -1.0, true)
		draw_arc(at, rad, 0, TAU, 48, Color(Color.WHITE if first else c.lightened(0.2), al), 5.0 if first else 3.0, true)
		_word(at, str(int(n.get("n", i + 1))), int(rad * 0.95), Color(1, 1, 1, al if first else al * 0.75))
		# the closing ring meets the circle on the beat
		var gap := float(n["at"]) - t
		if gap > -0.02:
			var close := rad * (1.0 + 1.9 * clampf(gap / lead, 0.0, 1.0))
			var hot := first and gap < 0.16
			draw_arc(at, close, 0, TAU, 64, Color(0.01, 0.01, 0.03, 0.6 * al), 8.0 if first else 5.0, true)
			draw_arc(at, close, 0, TAU, 64, Color(Color.WHITE if hot else c.lightened(0.35 if first else 0.0), al * (1.0 if first else 0.6)), 5.0 if first else 2.5, true)
		else:
			draw_arc(at, rad + 3.0, 0, TAU, 48, Color(UiSkin.RED, 0.8), 4.0, true)


static func _seen(t: float, at: float, lead: float) -> float:
	return clampf((t - (at - lead)) / lead, 0.0, 1.0)


func _burst(at: Vector2, age: float, what: int, order: int) -> void:
	var k := age / 0.8
	var fade := clampf((1.0 - k) * 1.8, 0.0, 1.0)
	var rad := clampf(_r * 0.175, 24.0, 56.0)
	var c: Color = [UiSkin.RED, UiSkin.BONE, UiSkin.AMBER][clampi(what, 0, 2)]
	if what > 0:
		var out := 1.0 - pow(1.0 - minf(k * 1.6, 1.0), 3.0)
		draw_circle(at, rad * (1.0 + 0.5 * out), Color(c, 0.35 * fade * (1.0 - out)), true, -1.0, true)
		draw_arc(at, rad * (1.0 + 1.5 * out), 0, TAU, 48, Color(c, fade), 6.0 * (1.0 - out) + 1.0, true)
		var n := 12 if what == 2 else 7
		for i in n:
			var u := Vector2.from_angle(i * TAU / n + order * 0.7)
			draw_line(at + u * rad * (0.9 + 1.2 * out), at + u * rad * (1.2 + 1.7 * out), Color(c.lightened(0.4), fade), 4.0 if what == 2 else 2.5, true)
	else:
		var s := rad * 0.55
		for d: Vector2 in [Vector2(1, 1), Vector2(1, -1)]:
			draw_line(at - d * s, at + d * s, Color(c, fade), 6.0, true)
	var px := int((30 if what == 2 else 24) * (1.0 + 0.35 * maxf(0.0, 1.0 - age * 9.0)))
	_word(at + Vector2(0, -rad - 20.0 - 26.0 * k), ["MISS", "GOOD", "PERFECT"][clampi(what, 0, 2)], px, Color(c.lightened(0.25), fade))


func _counters() -> void:
	var notes: Array = _s.get("notes", [])
	var combo := int(_s.get("combo", 0))
	var y := minf(_c.y + _r * 1.36 + 34.0, size.y - 60.0)
	if combo > 1:
		_word(Vector2(_c.x, y), "%d IN A ROW" % combo, int(28 * (1.0 + 0.3 * _pop)), UiSkin.TEXT.lerp(UiSkin.AMBER, clampf(combo / 8.0, 0, 1)))
	elif float(_s.get("t", 0.0)) < 1.6 and not _got.any(func(g: int) -> bool: return g >= 0):
		_word(Vector2(_c.x, y), "Click each circle when its ring closes", 20, UiSkin.TEXT, "b")
	# one mark a note
	var w := 16.0
	var x := _c.x - (notes.size() - 1) * w * 0.5
	for i in notes.size():
		var g := int(notes[i].get("got", -1))
		var c: Color = {-1: Color("60514a"), 0: UiSkin.RED, 1: UiSkin.BONE, 2: UiSkin.AMBER}[g]
		var at := Vector2(x + i * w, y + 30.0)
		draw_circle(at, 7.0, Color(0.01, 0.01, 0.03, 0.85), true, -1.0, true)
		draw_circle(at, 5.0, c, true, -1.0, true)


## Above the target, so the last blow stays in view.
func _finish(age: float, fade: float) -> void:
	var al := minf(age * 8.0, 1.0) * fade
	var c := Color(GRADES[_grade][1])
	var big := int(46 * (1.0 + 0.6 * maxf(0.0, 1.0 - age * 6.0)))
	var y := maxf(_c.y - _r * 0.95, 190.0)      # clear of the boss bar
	draw_rect(Rect2(0, y - 52, size.x, 104), Color(0.01, 0.012, 0.025, 0.82 * al))
	for s: float in [-52.0, 50.0]:
		draw_rect(Rect2(0, y + s, size.x * minf(age * 5.0, 1.0), 2), Color(c, al))
	_word(Vector2(_c.x, y - 10), GRADES[_grade][0], big, Color(c, al))
	var full := _got.count(2)
	var good := _got.count(1)
	var line := "%d perfect   %d good   %d missed   best run %d" % [full, good, _got.size() - full - good, _best]
	_word(Vector2(_c.x, y + 30), line, 18, Color(UiSkin.TEXT, al), "b")
