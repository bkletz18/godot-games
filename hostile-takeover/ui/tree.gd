class_name UiTree
extends Control
## The skill tree of a class (data/skill_tree.gd), drawn as a fan: Spells to the left, Weapons up, Survival to the right.
## Bone and lit is learned, a chrome ring can be learned, dark comes later. It only draws and reports clicks: ui/p_skills.gd holds the page.

signal picked(id: String)
signal wanted(id: String)             # a double click: learn it

const WAY := {"s": 152.0, "w": 90.0, "v": 28.0}      # where each branch points, in degrees
## slot -> how far out (1 is the rim) and how many degrees off the branch
const SPOT := {"1": [0.28, 0.0], "2a": [0.43, 16.0], "2": [0.55, 0.0], "2b": [0.43, -16.0], "3a": [0.69, 12.5], "3": [0.79, 0.0], "3b": [0.69, -12.5], "4": [1.0, 0.0]}
const FORK := {"2a": 0.43, "2b": 0.43, "3a": 0.69, "3b": 0.69}      # these leave the branch at a fork and follow the ring there
const STEEL := Color("aeb6c0")
const STEEL_DARK := Color("4b5059")
const INK := Color("0b0809")
const FLOW := 0.7                     # seconds the light needs to run to a skill just learned

var klass := ""
var skills := {}
var points := 0
var pick := ""
var learned_at := {}                  # id -> Time.get_ticks_msec() of what was learned while the page is open
var _knobs := {}
var _mid := Vector2.ZERO
var _r := Vector2.ONE


func _init(klass_: String, skills_: Dictionary, points_: int, pick_: String, learned_at_: Dictionary) -> void:
	klass = klass_
	skills = skills_
	points = points_
	pick = pick_
	learned_at = learned_at_
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id: String in SkillTree.nodes(klass):
		var d := SkillTree.node(id)
		var state := 2 if skills.has(id) else (1 if d.from == "" or skills.has(d.from) else 0)
		var k := Knob.new(d, state, SkillTree.can_learn(klass, skills, points, id) == "", id == pick)
		k.hit.connect(func(twice: bool) -> void: (wanted if twice else picked).emit(id))
		_knobs[id] = k
		add_child(k)
	resized.connect(_lay)


func _process(_dt: float) -> void:
	for id: String in learned_at:
		if Time.get_ticks_msec() - int(learned_at[id]) < FLOW * 1000.0 + 60.0:
			queue_redraw()


## A place on the fan: branch, how far out, degrees off the branch
func at(br: String, far: float, off := 0.0) -> Vector2:
	return on_ring(WAY[br] + off, far)


func on_ring(deg: float, far: float) -> Vector2:
	return _mid + Vector2(cos(deg_to_rad(deg)) * _r.x, -sin(deg_to_rad(deg)) * _r.y) * far


func _lay() -> void:
	_r.y = size.y - 16.0 - 76.0
	_r.x = minf(size.x * 0.44, _r.y * 1.42)
	_mid = Vector2(size.x * 0.5, size.y - 16.0)
	var px := clampf(_r.y * 0.118, 34.0, 54.0)
	for id: String in _knobs:
		var k: Knob = _knobs[id]
		var s: Array = SPOT[k.d.slot]
		k.size = Vector2.ONE * (px + 20.0)      # room for the glow, and a wide place to click
		k.r = px * (0.58 if k.d.slot == "4" else 0.5)
		k.position = (at(k.d.branch, s[0], s[1]) - k.size * 0.5).round()
	queue_redraw()


# ---- drawing ----

func _ring(far: float, from: float, to: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := maxi(3, int(absf(to - from) / 2.0))
	for i in n + 1:
		pts.append(on_ring(lerpf(from, to, float(i) / n), far))
	return pts


## The way the light takes to a skill: along the branch, and round the ring for one that stands beside it
func _path(d: Dictionary) -> PackedVector2Array:
	var way: float = WAY[d.branch]
	var s: Array = SPOT[d.slot]
	if d.from == "":
		return PackedVector2Array()
	var start: float = SPOT[SkillTree.node(d.from).slot][0]
	if not FORK.has(d.slot):
		return PackedVector2Array([on_ring(way, start), on_ring(way, s[0])])
	var pts := PackedVector2Array([on_ring(way, start)])
	pts.append_array(_ring(FORK[d.slot], way, way + float(s[1])))
	return pts


func _part(pts: PackedVector2Array, part: float) -> PackedVector2Array:
	if part >= 1.0:
		return pts
	var whole := 0.0
	for i in pts.size() - 1:
		whole += pts[i].distance_to(pts[i + 1])
	var left := whole * part
	var out := PackedVector2Array([pts[0]])
	for i in pts.size() - 1:
		var gap := pts[i].distance_to(pts[i + 1])
		if gap >= left:
			out.append(pts[i].lerp(pts[i + 1], left / maxf(gap, 0.01)))
			break
		out.append(pts[i + 1])
		left -= gap
	return out


func _lit(pts: PackedVector2Array) -> void:
	if pts.size() < 2:
		return
	draw_polyline(pts, Color(UiSkin.BONE, 0.07), 17.0, true)
	draw_polyline(pts, Color(UiSkin.BONE, 0.16), 9.0, true)
	draw_polyline(pts, Color("f6ead2"), 3.5, true)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	_sky()
	# the inner arc that joins the three branches: each half lights up once both of its ends are learned
	for pair: Array in [["s", "w"], ["w", "v"]]:
		var arc := _ring(SPOT["1"][0], WAY[pair[0]], WAY[pair[1]])
		if skills.has("%s_%s1" % [klass, pair[0]]) and skills.has("%s_%s1" % [klass, pair[1]]):
			_lit(arc)
		else:
			draw_polyline(arc, STEEL_DARK, 2.0, true)
	var late := []
	for id: String in _knobs:
		var d: Dictionary = _knobs[id].d
		var pts := _path(d)
		if pts.size() < 2:
			continue
		if skills.has(id):
			late.append([id, pts])
		draw_polyline(pts, STEEL_DARK if _knobs[id].state > 0 else Color(STEEL_DARK, 0.5), 2.0, true)
	for l: Array in late:
		var part := clampf((Time.get_ticks_msec() - int(learned_at.get(l[0], -100000))) / (FLOW * 1000.0), 0.0, 1.0)
		_lit(_part(l[1], part))
	for br: String in WAY:
		for far: float in [0.43, 0.69]:
			draw_circle(on_ring(WAY[br], far), 3.5, STEEL_DARK if not skills.has("%s_%s%s" % [klass, br, "1" if far < 0.5 else "2"]) else UiSkin.BONE, true, -1.0, true)
	_names()


## The faint chart behind it: rings, spokes and empty places, scratched into the black. The same for every class but turned a little
func _sky() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = klass.hash()
	for far: float in [0.16, 0.28, 0.43, 0.55, 0.69, 0.79, 1.0, 1.13]:
		draw_polyline(_ring(far, -8.0, 188.0), Color(STEEL, 0.07), 1.0, true)
	for i in 21:
		var deg := i * 9.0 + rng.randf_range(-2.0, 2.0)
		draw_line(on_ring(deg, rng.randf_range(0.28, 0.5)), on_ring(deg, rng.randf_range(0.8, 1.3)), Color(STEEL, 0.05), 1.0, true)
	for i in 9:                           # long arcs that belong to no ring
		var c := _mid + Vector2(rng.randf_range(-0.9, 0.9) * _r.x, -rng.randf_range(0.1, 0.9) * _r.y)
		var a := rng.randf_range(0.0, TAU)
		draw_arc(c, rng.randf_range(0.25, 0.9) * _r.y, a, a + rng.randf_range(0.6, 1.9), 40, Color(STEEL, 0.06), 1.0, true)
	for i in 26:
		var p := on_ring(rng.randf_range(2.0, 178.0), [0.43, 0.55, 0.69, 0.79, 1.0, 1.13][rng.randi() % 6])
		var free := true
		for k: Knob in _knobs.values():
			free = free and k.position.distance_to(p - k.size * 0.5) > 46.0
		if free:
			if i % 3 == 0:
				draw_circle(p, 6.0, INK, true, -1.0, true)
				draw_arc(p, 6.0, 0.0, TAU, 20, Color(STEEL, 0.22), 1.0, true)
			else:
				draw_circle(p, 1.5, Color(STEEL, 0.25), true, -1.0, true)


func _names() -> void:
	for br: String in WAY:
		var n := 0
		var all := 0
		for id: String in _knobs:
			if _knobs[id].d.branch == br:
				all += 1
				n += 1 if skills.has(id) else 0
		var top := at(br, 1.0) - Vector2(0, _knobs["%s_%s4" % [klass, br]].r + 32.0)
		var f := UiSkin.font("t")
		var s: String = SkillTree.BRANCHES[br]
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		draw_string(f, top - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UiSkin.BONE)
		var t: String = "%d of %d" % [n, all] if n > 0 else SkillTree.FOR[br]
		var fs := UiSkin.font()
		draw_string(fs, top + Vector2(-fs.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x * 0.5, 15), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiSkin.DIM)


## One skill. state: 2 learned, 1 reachable, 0 later. now: there are points for it
class Knob extends Control:
	signal hit(twice: bool)
	var d := {}
	var state := 0
	var now := false
	var on := false
	var r := 22.0
	var _hot := false

	func _init(d_: Dictionary, state_: int, now_: bool, on_: bool) -> void:
		d = d_
		state = state_
		now = now_
		on = on_
		set_meta("skill", d.id)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func() -> void: _hot = true; queue_redraw())
		mouse_exited.connect(func() -> void: _hot = false; queue_redraw())

	func _has_point(p: Vector2) -> bool:
		return p.distance_to(size * 0.5) <= r + 6.0

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			hit.emit(e.double_click)

	func _draw() -> void:
		var c := size * 0.5
		if state == 2:
			for i in 4:
				draw_circle(c, r + 9.0 - i * 2.5, Color(UiSkin.BONE, 0.07), true, -1.0, true)
			draw_circle(c, r, UiSkin.BONE if not _hot else Color("f6ead2"), true, -1.0, true)
			draw_arc(c, r - 2.5, 0.0, TAU, 48, Color(INK, 0.55), 1.0, true)
			UiTree.sign_(self, d.icon, c, r * 1.22, INK)
		else:
			draw_circle(c, r, Color("1d1a1e") if _hot else Color("100d10"), true, -1.0, true)
			if state == 1:
				if now:
					for i in 3:
						draw_circle(c, r + 7.0 - i * 2.5, Color(STEEL, 0.06), false, 2.5, true)
				_chrome(c, r, 3.5 if now else 2.0, 1.0 if now else 0.55)
				if now:
					draw_arc(c, r - 5.0, 0.0, TAU, 48, Color(STEEL, 0.3), 1.0, true)
				UiTree.sign_(self, d.icon, c, r * 1.22, UiSkin.BONE if now else Color("9c8a76"))
			else:
				for i in 12:                  # a broken ring: not yet
					draw_arc(c, r, TAU * i / 12.0, TAU * (i + 0.62) / 12.0, 6, Color("8f7160") if _hot else Color(STEEL_DARK, 0.9), 1.5, true)
				UiTree.sign_(self, d.icon, c, r * 1.22, Color("6d6462"))
		if on:
			draw_arc(c, r + 6.0, 0.0, TAU, 56, Color("f6ead2"), 1.5, true)
			for i in 4:
				var v := Vector2.from_angle(TAU * i / 4.0)
				draw_line(c + v * (r + 4.0), c + v * (r + 9.5), Color("f6ead2"), 2.0, true)

	## Polished metal: bright where the light falls, dark on the turns
	func _chrome(c: Vector2, rad: float, w: float, a: float) -> void:
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		for i in 65:
			var t := TAU * i / 64.0
			pts.append(c + Vector2.from_angle(t) * rad)
			var shine := pow(0.5 + 0.5 * cos(2.0 * (t + 0.9)), 1.6)
			cols.append(Color(STEEL_DARK.lerp(Color("eef1f5"), shine), a))
		draw_polyline_colors(pts, cols, w, true)


# ---- signs ----

## The signs are strokes on a field of 24 by 24. L: a line through points. P: a filled shape. C: a ring (x y r). O: a dot (x y r). A: part of a ring (x y r from to, degrees).
const SIGNS := {
	"mana": "L 12 3 17 11 18 15 16 19 12 21 8 19 6 15 7 11 12 3;A 12 15 3 20 90",
	"flow": "A 12 12 8 200 340;A 12 12 8 20 160;P 20 5 21 11 16 9;P 4 19 3 13 8 15;L 13 7 10 12 14 12 11 17",
	"power": "O 12 12 2.6;L 12 3 12 7;L 12 17 12 21;L 3 12 7 12;L 17 12 21 12;L 6 6 8.5 8.5;L 18 6 15.5 8.5;L 6 18 8.5 15.5;L 18 18 15.5 15.5",
	"thrift": "L 6 3 18 3;L 6 21 18 21;L 7 3 7 7 12 12 17 7 17 3;L 7 21 7 17 12 12 17 17 17 21;P 9 20 15 20 12 16",
	"health": "L 12 20 4 12 3.5 8 6 5 9 5 12 8 15 5 18 5 20.5 8 20 12 12 20",
	"stamina": "O 14 4.5 2;L 13 8 10 14 14 16 12 21;L 10 14 7 18 3 18;L 13 9 17 12 20 10;L 12 9 8 9 6 12",
	"mend": "C 12 12 8.5;L 12 7.5 12 16.5;L 7.5 12 16.5 12",
	"deals": "A 9 7 5 0 360;L 4 7 4 12;A 9 12 5 0 180;L 14 7 14 12;A 15 17 5 0 360;L 9 5 9 9",
	"roll": "A 12 12 7 -60 200;P 12 2 18 6 12 9;O 12 12 2;L 2 20 9 20",
	"plate": "L 7 3 4 6 5 13 7 21 17 21 19 13 20 6 17 3 14 6 10 6 7 3;L 12 6 12 21;L 6 14 18 14",
	"slip": "O 12 13 2.4;L 3 20 7 20 9 8 14 4 18 4;P 22 4 17.5 1 17.5 7",
	"wind": "O 12 5 2.2;L 12 9 12 15 8 21;L 12 15 16 21;L 6 7 12 10 18 7;A 12 12 10 200 340",
	"terms": "L 5 3 15 3 19 7 19 21 5 21 5 3;L 8 9 16 9;L 8 13 16 13;L 9 18 11 16 12 18 15 16",
	"frugal": "L 4 21 4 11 12 5 20 11 20 21 4 21;L 9 18 15 12;C 9.5 13 1.2;C 14.5 17.5 1.2",
	"output": "L 3 21 21 21;L 5 18 5 14;L 10 18 10 11;L 15 18 15 8;L 4 10 10 6 14 6 20 2;P 21 1 20.5 6 16 3",
	"hardhat": "A 12 15 8 180 360;L 2 15 22 15;L 4 18 20 18;L 10 7 10 12;L 14 7 14 12",
	"blade": "L 19 3 9 13;L 21 5 11 15;L 19 3 21.5 2.5 21 5;L 6 12 12 18;L 8 16 4 20",
	"riposte": "L 4 3 17 16;L 20 3 7 16;L 14 19 20 13;L 10 19 4 13;L 17 16 20 20;L 7 16 4 20",
	"mark": "L 5 3 19 3 19 14 12 21 5 14 5 3;L 9 7 15 13;L 15 7 9 13",
	"aim": "C 12 12 7;O 12 12 1.6;L 12 2 12 7;L 12 17 12 22;L 2 12 7 12;L 17 12 22 12",
	"leech": "L 20 2 9 13;L 7 11 12 16;L 8 14 4 18;L 17 12 19 16 17.5 18.5 15.5 18 15 16 17 12;P 17 13 18.5 16 17 18 15.5 16.5",
	"parry": "L 5 4 12 2 19 4 18 14 12 21 6 14 5 4;L 2 21 22 5",
	"sweep": "A 12 13 9 190 350;A 12 13 6 200 340;P 21 8 22 14 17 11;O 6 19 1.5;O 12 20 1.5;O 18 19 1.5",
	"mag": "L 7 8 17 8 18 21 6 21 7 8;L 8 12 16 12;L 8 16 16 16;L 9 8 9 5 10.5 2.5 12 5 12 8;L 12 5 13.5 2.5 15 5 15 8",
	"pin": "L 8 3 16 3;L 10 3 10 10 7 13 17 13 14 10 14 3;L 12 13 12 21",
	"reload": "A 12 12 8.5 -50 130;A 12 12 8.5 140 300;P 13 1 19 4 14 8;L 10 16 10 10 12 7 14 10 14 16 10 16",
	"weak": "A 12 11 7 150 390;L 6 15 8 17 8 21 16 21 16 17 18 15;O 9.5 11 1.6;O 14.5 11 1.6;L 13 2 11 5 13 6 12 8",
	"pierce": "L 2 12 18 12;P 23 12 17 9 17 15;L 7 4 7 9;L 7 15 7 20;L 12 4 12 9;L 12 15 12 20",
	"burst": "L 12 2 14 8 20 5 17 11 22 13 16 15 18 21 12 17 6 21 8 15 2 13 7 11 4 5 10 8 12 2",
	"radius": "O 12 12 2.5;C 12 12 6;A 12 12 10 -30 30;A 12 12 10 60 120;A 12 12 10 150 210;A 12 12 10 240 300",
	"crack": "L 4 4 20 4 20 20 4 20 4 4;L 13 4 10 9 14 12 9 16 12 20;L 14 12 20 10;L 10 9 4 11",
	"charge": "C 11 15 6.5;L 15 10 18 7;L 18 7 17 4 20 3;L 21 7 23 8;L 20 4.5 22 2",
	"wrench": "L 5 21 3 19 12 10;L 5 21 14 12;A 16.5 7.5 5 -20 290;L 18 3 16 7 18 8.5 21 6",
	"turret": "L 6 21 10 15 14 15 18 21;L 8 15 8 9 16 9 16 15 8 15;L 16 11 22 9;L 16 13 22 11;L 10 9 10 6 14 6 14 9",
	"short": "L 13 2 7 12 12 12 9 22 18 9 13 9 15 2 13 2",
	"gears": "C 9 9 4.5;C 9 9 1.2;L 9 2 9 4.5;L 9 13.5 9 16;L 2 9 4.5 9;L 13.5 9 16 9;L 4 4 6 6;L 14 4 12 6;L 4 14 6 12;C 17 17 3;L 17 12.5 17 14;L 17 20 17 21.5;L 12.5 17 14 17;L 20 17 21.5 17",
	"dose": "L 20 4 14 10;L 18 2 22 6;L 11 7 17 13;L 12 8 5 15 9 19 16 12;L 7 17 3 21;L 10 10 13 13",
	"shield": "L 12 2 20 5 19 14 12 21 5 14 4 5 12 2;L 12 8 12 15;L 8.5 11.5 15.5 11.5",
	"cold": "L 12 2 12 22;L 3.5 7 20.5 17;L 20.5 7 3.5 17;L 9 3.5 12 6.5 15 3.5;L 9 20.5 12 17.5 15 20.5",
	"shatter": "P 11 3 14 9 9 11;P 16 9 22 11 16 14;P 12 14 15 21 9 19;P 7 10 7 15 2 14;L 4 4 8 8;L 20 3 17 7;L 20 21 17 17;L 3 21 7 18",
	"sp_blink": "O 16 5 2;L 15 8 13 14 17 17 16 21;L 13 14 10 18;L 14 9 19 11;L 2 8 10 8;L 4 12 10 12;L 2 16 8 16",
	"sp_blades": "O 12 12 1.8;P 12 1 14 7 10 7;P 12 23 10 17 14 17;P 21.5 6.5 17.5 11 15.5 7.5;P 2.5 17.5 6.5 13 8.5 16.5;P 2.5 6.5 8.5 7.5 6.5 11;P 21.5 17.5 15.5 16.5 17.5 13",
	"sp_injunction": "L 9 3 15 3 15 8 13 11 13 14 19 14 19 18 5 18 5 14 11 14 11 11 9 8 9 3;L 4 21.5 20 21.5",
	"sp_verdict": "L 10 2 10 15 12 19 14 15 14 2 10 2;L 6 5 18 5;L 3 22 8 20;L 21 22 16 20;L 12 21 12 23",
	"sp_coins": "C 6 15 3.5;C 12 8 3.5;C 18 15 3.5;L 6 13.5 6 16.5;L 12 6.5 12 9.5;L 18 13.5 18 16.5;L 12 21 12 15",
	"sp_bull": "L 3 3 4 8 8 10 16 10 20 8 21 3;L 8 10 8 15 10 21 14 21 16 15 16 10;O 10.5 14 1;O 13.5 14 1;L 11 18.5 13 18.5",
	"sp_smoke": "A 8 13 4.5 90 290;A 12 8.5 4.5 180 350;A 17 13 4 270 450;L 8 17.5 17 17;L 5 21 19 21",
	"sp_crash": "L 3 4 9 10 13 7 20 17;P 21.5 20 15.5 17.5 21 13;L 3 21 15 21;L 5 14 5 18;L 9 14 9 18",
	"sp_bolt": "L 12 21 7 17 7 12 10 8 10 3 15 7 17 12 17 17 12 21;L 12 19 10 16 12 12 14 16 12 19",
	"sp_mines": "A 12 16 7 180 360;L 3 16 21 16 19 20 5 20 3 16;L 12 9 12 5;O 12 4 1.6;L 5 8 7 10;L 19 8 17 10",
	"sp_shock": "A 12 11 9 180 360;L 3 11 7 9 12 11 17 9 21 11;L 3 11 11 20;L 12 11 12 20;L 21 11 13 20;O 12 21 1.6",
	"sp_meteor": "C 8 16 5.5;O 7 15 1.2;L 12 11 21 2;L 9 8 14 3;L 16 15 21 10",
	"sp_chain": "L 2 5 8 9 6 12 13 13 11 17 20 20;O 2.5 5 2;O 13 13 2;O 21 20 2;L 14 4 17 7 15 8 19 11",
	"sp_coil": "L 6 21 18 21;L 9 21 10 9 14 9 15 21;L 9.5 13 14.5 13;L 9.5 17 14.5 17;A 12 6 3.5 0 360;L 17 5 20 3 19 7 22 6;L 7 5 4 3 5 7 2 6",
	"sp_barrier": "L 3 5 21 5 21 20 3 20 3 5;L 3 10 21 10;L 3 15 21 15;L 9 5 9 10;L 15 5 15 10;L 12 10 12 15;L 6 10 6 15;L 18 10 18 15;L 9 15 9 20;L 15 15 15 20",
	"sp_void": "L 5 3 5 12;L 9 3 9 12;L 5 3 9 3;L 15 3 19 3;L 15 3 15 12;L 19 3 19 12;A 12 12 7 0 180;A 12 12 3 0 180;L 5 7 9 7;L 15 7 19 7;L 12 22 12 20.5",
	"sp_heal": "A 12 17 9 180 360;L 2 17 22 17;L 12 1 12 6;L 9.5 3.5 14.5 3.5;L 12 10 12 15;L 9.5 12.5 14.5 12.5;L 5 21 19 21",
	"sp_transfuse": "L 8 2 16 2 16 11 14 14 10 14 8 11 8 2;L 8 7 16 7;L 12 14 12 18;P 12 17 14 21 12 23 10 21",
	"sp_ward": "C 12 12 9.5;L 12 6 17 8 16 14 12 18 8 14 7 8 12 6",
	"sp_quarantine": "O 12 12 1.6;A 12 7 4 130 410;A 7.5 15.5 4 10 290;A 16.5 15.5 4 -110 170;C 12 12 10.5",
	"sp_frost": "L 12 5 12 19;L 6 8.5 18 15.5;L 18 8.5 6 15.5;C 12 12 10",
	"sp_lance": "P 22 2 17 10 14 7;L 15.5 8.5 4 20;L 8 12 8 16 12 16;L 2 14 4 12;L 10 22 12 20",
	"sp_orb": "C 14 10 6.5;L 14 5.5 14 14.5;L 10 7.8 18 12.2;L 18 7.8 10 12.2;L 2 20 9 20;L 4 16 7 16;L 12 20 22 20",
	"sp_blizzard": "L 2 7 14 7 16 5 14.5 3 12.5 4;L 2 12 19 12 21 14 19 16.5 17 15;O 5 17 1.4;O 10 20 1.4;O 13 16 1.4;O 20 7 1.4;L 2 21 6 21"}


static func sign_(on: CanvasItem, id: String, mid: Vector2, px: float, col: Color) -> void:
	var u := px / 24.0
	var w := maxf(1.4, 1.9 * u)
	var o := mid - Vector2.ONE * px * 0.5
	for part: String in String(SIGNS.get(id, SIGNS.power)).split(";"):
		var n := part.substr(2).split_floats(" ")
		var pts := PackedVector2Array()
		match part[0]:
			"L", "P":
				for i in range(0, n.size() - 1, 2):
					pts.append(o + Vector2(n[i], n[i + 1]) * u)
				if part[0] == "P":
					on.draw_colored_polygon(pts, col)
					pts.append(pts[0])
				on.draw_polyline(pts, col, w if part[0] == "L" else 1.0, true)
			"C":
				on.draw_arc(o + Vector2(n[0], n[1]) * u, n[2] * u, 0.0, TAU, 32, col, w, true)
			"O":
				on.draw_circle(o + Vector2(n[0], n[1]) * u, n[2] * u, col, true, -1.0, true)
			"A":
				on.draw_arc(o + Vector2(n[0], n[1]) * u, n[2] * u, deg_to_rad(n[3]), deg_to_rad(n[4]), 24, col, w, true)
