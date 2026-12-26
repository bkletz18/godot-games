class_name ViewOverlay
extends Control
## Bars, damage numbers and small labels drawn flat over the world, so they stay sharp.

var view: WorldView
var font: Font = ThemeDB.fallback_font
var bold: Font = ThemeDB.fallback_font
var _numbers: Array[Dictionary] = []
var _word := {}                        # the one word next to you: PERFECT, PARRY, EARLY, LATE, ROLL
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = UiSkin.font("")                # 5.8: the menus' letters (Alegreya) over the world too, not Inter and Archivo
	bold = UiSkin.font("t")


func number(at: Vector2, height: float, text: String, c: Color, size: int = 20, life: float = 0.8) -> void:
	if _numbers.size() > 40:
		_numbers.pop_front()
	_numbers.append({"at": at, "h": height, "text": text, "c": c, "size": size, "t": 0.0, "life": life, "vx": _rng.randf_range(-22, 22)})


func word(text: String, c: Color, life: float, small: String = "") -> void:
	if not _word.is_empty() and _word.text == "PERFECT" and text == "PARRY" and _word.t < 0.2:
		return                              # the better one stays
	_word = {"text": text, "c": c, "life": life, "t": 0.0, "small": small}


func wipe() -> void:
	_numbers.clear()
	_word = {}
	queue_redraw()


func step(delta: float) -> void:
	for i in range(_numbers.size() - 1, -1, -1):
		_numbers[i].t += delta
		if _numbers[i].t > _numbers[i].life:
			_numbers.remove_at(i)
	if not _word.is_empty():
		_word.t += delta
		if _word.t > _word.life:
			_word = {}
	queue_redraw()


func _text(p: Vector2, s: String, size: int, c: Color, f: Font = font) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string_outline(f, p - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(4, size / 4), Color(0.01, 0.01, 0.03, c.a * 0.85))
	draw_string(f, p - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


## Names over the people of the town, and whether they have something for you: ! a quest, ? they wait for what you carry
func _folk(screen: Rect2) -> void:
	var state: Dictionary = view._state
	var me: Dictionary = state.get("players", state.get("companies", {})).get(view.me, {})
	var stock: Dictionary = state.get("companies", {}).get(view.firm, {}).get("stock", {})
	var known: bool = not SimTown.book(me).on.is_empty() or not SimTown.book(me).done.is_empty()      # on a first visit only one of them waves
	for who: String in Town.PEOPLE:
		var p := view.world_to_screen(Town.spot(who), ViewTown.tall(who))
		if not screen.has_point(p):
			continue
		_plate(p, Town.PEOPLE[who].title, 17, 41.0)
		_text(p, Town.PEOPLE[who].title, 17, Color("ffe2b8"), bold)
		_text(p + Vector2(0, 17), Town.PEOPLE[who].job, 13, Color("e2c8a8"))
		var due := SimTown.due(me, who).filter(func(id: String) -> bool: return Town.ready(id, int(SimTown.book(me).on[id]), stock))
		var sign_ := "?" if not due.is_empty() else "!" if not SimTown.offers(me, who).is_empty() and (known or who == SimTown.FIRST) else ""
		if sign_ != "":
			_text(p - Vector2(0, 24 + 3.0 * sin(view.fx.now * 3.0)), sign_, 34, Color("ffc04a"), bold)
	if not view.town.said.is_empty():
		var p := view.world_to_screen(view.town.said.at, 2.3)
		_plate(p, view.town.said.text, 15, 23.0)
		_text(p, view.town.said.text, 15, Color("f2e6d2"))
	var g := view.world_to_screen(Town.spot("gate"), 0.2)
	if screen.has_point(g):
		_plate(g + Vector2(0, 26), "Home", 15, 23.0)
		_text(g + Vector2(0, 26), "Home", 15, Color("ffe2b8"), bold)


## A dark ground for a name: letters alone get lost on white marble
func _plate(p: Vector2, t: String, px: int, high: float) -> void:
	var w := maxf((font if high < 40.0 and t.length() > 6 else bold).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, 50.0) + 22.0
	draw_rect(Rect2(p.x - w * 0.5, p.y - px - 1.0, w, high), Color(0.05, 0.045, 0.06, 0.74))


const CROP_COL := {"wheat": Color(1.0, 0.84, 0.3), "tomato": Color(1.0, 0.33, 0.27), "emberroot": Color(0.74, 0.45, 1.0)}

## What grows here: an outline in the crop's color, its picture, and how far along it is.
func _field(b: WorldView.BuildView) -> void:
	var near := clampf((8.0 - b.mid.distance_to(view.me_at)) / 2.0, 0.0, 1.0)
	var k := maxf(view.build_k, near * 0.85)
	if k < 0.05:
		return
	var c: Color = CROP_COL.get(b.crop, Color.WHITE)
	if view.build_k > 0.05:
		var pts := PackedVector2Array()
		for o: Vector2 in [Vector2(-1.9, -1.9), Vector2(1.9, -1.9), Vector2(1.9, 1.9), Vector2(-1.9, 1.9), Vector2(-1.9, -1.9)]:
			pts.append(view.world_to_screen(b.mid + o, 0.05))
		draw_colored_polygon(pts.slice(0, 4), Color(c, 0.16 * view.build_k))
		draw_polyline(pts, Color(c, 0.9 * view.build_k), 2.0)
	var p := view.world_to_screen(b.mid, 0.9)
	var grown := clampf(b.grown, 0.0, 1.0)
	draw_circle(p, 17, Color(0.02, 0.02, 0.04, 0.85 * k))
	draw_arc(p, 17, -PI / 2, -PI / 2 + TAU * maxf(grown, 0.001), 28, Color(c, k), 3.0)
	var t := UiSkin.tex("icon_" + b.crop)
	if t:
		draw_texture_rect(t, Rect2(p - Vector2(12, 12), Vector2(24, 24)), false, Color(1, 1, 1, k))


func _bar(p: Vector2, w: float, hh: float, k: float, c: Color, ghost: float = 0.0) -> void:
	draw_rect(Rect2(p - Vector2(w * 0.5 + 1, 1), Vector2(w + 2, hh + 2)), Color(0.01, 0.01, 0.03, 0.85))
	if ghost > k:
		draw_rect(Rect2(p - Vector2(w * 0.5, 0), Vector2(w * clampf(ghost, 0, 1), hh)), Color(1, 0.9, 0.7, 0.8))
	draw_rect(Rect2(p - Vector2(w * 0.5, 0), Vector2(w * clampf(k, 0, 1), hh)), c)


func _draw() -> void:
	if view == null or not view.live:
		return
	var screen := get_viewport_rect().grow(80)
	for b: WorldView.BuildView in view.near_builds:
		if b.kind == "field":
			if b.mine and b.crop != "":
				_field(b)
			if b.short != "" and view.build_k > 0.5:
				var pf := view.world_to_screen(b.mid, 0.6)
				_text(pf, b.short, 12, Color(1, 0.76, 0.3))
			continue
		var p := view.world_to_screen(Vector2(b.mid.x, b.front), b.top + 0.25)
		if not screen.has_point(p):
			continue
		if b.hp < b.full * 0.995:
			_bar(p, 54, 5, b.hp / b.full, Color(1, 0.35, 0.25) if b.hp < b.full * 0.4 else Color(0.95, 0.75, 0.3))
			p.y -= 10
		if b.short != "" and b.mine:
			var y := sin(view.fx.now * 3.0 + b.mid.x) * 2.0 - 4
			draw_circle(p + Vector2(0, y - 7), 10, Color(0.02, 0.02, 0.04, 0.9))
			draw_arc(p + Vector2(0, y - 7), 10, 0, TAU, 20, Color(1, 0.72, 0.2), 2)
			_text(p + Vector2(0, y - 1), "!", 15, Color(1, 0.8, 0.3), bold)
			if view.build_k > 0.5 or b.mid.distance_to(view.me_at) < 9.0:
				_text(p + Vector2(0, y - 24), b.short, 14, Color(1, 0.84, 0.5))
	for f: WorldView.FoeView in view.foes.values():
		if f.act == "dead" or f.kind == "":
			continue
		var at := view.world_to_screen(f.at, f.top + 0.2)
		if not screen.has_point(at):
			continue
		var boss: bool = f.kind in WorldView.BIG
		var hurt: bool = f.hp < f.full or f.posture > 1.0 or f.seen > 0.0
		if hurt and not boss:
			var w := 78.0 if f.kind in WorldView.BULKY else 46.0
			_bar(at, w, 5, f.hp / maxf(f.full, 1), Color(0.35, 0.95, 0.75) if f.friend else Color(0.93, 0.2, 0.24), f.ghost / maxf(f.full, 1))
			if not f.friend and f.posture > 1.0:
				var k: float = f.posture / 100.0
				var pc := Color(1, 0.78, 0.25).lerp(Color(1, 0.35, 0.1), k)
				var hw := w * 0.5 * k
				draw_rect(Rect2(at + Vector2(-w * 0.5 - 1, 7), Vector2(w + 2, 5)), Color(0.01, 0.01, 0.03, 0.85))
				draw_rect(Rect2(at + Vector2(-hw, 8), Vector2(hw * 2, 3)), pc)
		if f.seen > 0.0:
			_brackets(f, boss)
		if f.act == "stagger":
			var m := view.world_to_screen(f.at, f.top * 0.55)
			var s := (26.0 if boss else 15.0) * (1.0 + 0.12 * sin(view.fx.now * 14.0))
			for i in 4:
				var a := view.fx.now * 2.0 + i * PI * 0.5
				var u := Vector2.from_angle(a)
				draw_colored_polygon(PackedVector2Array([m + u * s * 0.75, m + u.rotated(0.28) * s * 1.7, m + u.rotated(-0.28) * s * 1.7]), Color(1, 0.86, 0.35))
			draw_circle(m, s * 0.32, Color(1, 0.25, 0.2))
	for n: Dictionary in view._nests.values():
		if n.alive and n.hp < n.full:
			_bar(view.world_to_screen(n.at, n.top + 0.3), 92, 6, n.hp / n.full, Color(0.82, 0.3, 1.0), n.ghost / n.full)
	for v: WorldView.FighterView in view.fighters.values():
		if v.pid == view.me or v.down or v.away:
			continue
		var at := view.world_to_screen(v.at, 2.15)
		if screen.has_point(at):
			_text(at - Vector2(0, 5), v.title, 13, v.color.lightened(0.3))
			if v.hp < v.full:
				_bar(at, 46, 4, v.hp / maxf(v.full, 1), v.color)
	if view.in_town:
		_folk(screen)
	view.help.paint(self)
	view.freight.paint(self)
	view.tells.paint(self)
	view.siege.paint(self)
	view.raid.paint(self)
	view.boxes.paint(self)
	view.pings.paint(self)
	if not view.inside:
		_graves()
	if not view.ring.is_empty() and Settings.v("parry_ring"):
		_parry_ring(view.ring)
	for n: Dictionary in _numbers:
		var k: float = n.t / n.life
		var pop := 1.0 + 0.5 * maxf(0.0, 1.0 - n.t * 9.0)
		var p := view.world_to_screen(n.at, n.h) + Vector2(n.vx * k, -46.0 * (1.0 - pow(1.0 - k, 2.5)))
		var c: Color = n.c
		c.a = clampf((1.0 - k) * 2.5, 0, 1)
		_text(p, n.text, int(n.size * pop), c, bold)
	_power()
	if not _word.is_empty():
		var k: float = _word.t / _word.life
		var pop := 1.0 + 0.6 * maxf(0.0, 1.0 - _word.t * 11.0)
		var p := view.world_to_screen(view.me_at, 2.35) + Vector2(0, -14.0 - 16.0 * k)
		if _word.text == "ROLL":              # the cross is over your head, so this goes under your feet
			p = view.world_to_screen(view.me_at, 0.0) + Vector2(0, 58.0)
		var c: Color = _word.c
		c.a = clampf((1.0 - k) * 3.0, 0, 1)
		var size := 34 if _word.text == "PERFECT" else (28 if _word.text in ["PARRY", "ROLL"] else 21)
		_text(p, _word.text, int(size * pop), c, bold)
		if _word.small != "":
			_text(p + Vector2(0, 17), _word.small, 13, Color(c, c.a * 0.85))
	if view.ghost_kind != "":
		var g: Rect2 = view.ghost_rect
		var p := view.world_to_screen(Vector2(g.get_center().x, g.end.y), 0) + Vector2(0, 24)
		_text(p, view.ghost_text, 16, Color(0.55, 1, 0.85) if view.ghost_ok else Color(1, 0.45, 0.4))


## Corners that snap shut around the locked target, and a pointer above it
## 5.8: the three power marks under your own feet, where the eyes are in a fight (the HUD keeps its own after the stamina bar).
## Nothing is drawn without power. A full set turns blood red: the heavy key now gives the big blow.
const PIP := 5.0                       # half the width of one mark, in pixels
const PIP_GAP := 15.0                  # from one mark to the next
const PIP_DOWN := 30.0                 # pixels under the feet
func _power() -> void:
	var f: Dictionary = view._state.get("fighters", {}).get(view.me, {})
	var power := float(f.get("power", 0.0))
	if power <= 0.02 or f.get("down", false) or int(f.get("ride", 0)) != 0:
		return
	var mid := view.world_to_screen(view.me_at, 0.0) + Vector2(0, PIP_DOWN)
	var full := power >= 3.0 - 0.001
	for i in 3:
		var p := mid + Vector2((i - 1) * PIP_GAP, 0)
		var k := clampf(power - i, 0.0, 1.0)
		var pts := PackedVector2Array([p + Vector2(0, -PIP - 1), p + Vector2(PIP + 1, 0), p + Vector2(0, PIP + 1), p + Vector2(-PIP - 1, 0)])
		draw_colored_polygon(pts, Color(UiSkin.BG, 0.8))
		if k > 0.0:
			var r := PIP * (0.45 + 0.55 * k) if k < 1.0 else PIP
			var col := UiSkin.BLOOD.lightened(0.15) if full else (UiSkin.BONE if k >= 1.0 else Color(UiSkin.BONE, 0.6))
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)]), col)


func _brackets(f: WorldView.FoeView, boss: bool) -> void:
	var a := view.world_to_screen(f.at, 0.0)
	var b := view.world_to_screen(f.at, f.top)
	var half := Vector2(maxf(20.0, (a.y - b.y) * (0.42 if f.kind != "crawler" else 0.95)), (a.y - b.y) * 0.5 + 8.0)
	half *= 1.0 + 0.9 * maxf(0.0, 1.0 - f.seen * 6.0)
	var mid := (a + b) * 0.5
	var c := Color(0.62, 1.0, 1.0)
	var arm := minf(half.x, half.y) * 0.42
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var q := mid + half * Vector2(sx, sy)
			var pts := PackedVector2Array([q - Vector2(sx * arm, 0), q, q - Vector2(0, sy * arm)])
			draw_polyline(pts, Color(0.0, 0.02, 0.04, 0.8), 6.0)
			draw_polyline(pts, c, 2.5)
	if not boss:
		var t := mid - Vector2(0, half.y + 20.0 + 3.0 * sin(view.fx.now * 5.0))
		draw_colored_polygon(PackedVector2Array([t + Vector2(-9, -8), t + Vector2(9, -8), t + Vector2(0, 5)]), Color(0.0, 0.02, 0.04, 0.8))
		draw_colored_polygon(PackedVector2Array([t + Vector2(-6, -6), t + Vector2(6, -6), t + Vector2(0, 2)]), c)


## Closes in at a steady speed and touches the inner circle exactly when the hit lands.
## Parry: one whole gold ring. Roll: a broken red ring with arrows pushing outwards and a cross over your head.
const RING_IN := 38.0
const RING_SPEED := 125.0              # pixels a second

func _parry_ring(g: Dictionary) -> void:
	var left := maxf(0.0, g.left)
	if left > 1.2:
		return
	var mid := view.world_to_screen(view.me_at, 0.9)
	var zoomed := clampf(36.0 / maxf(view._dist, 1.0), 0.6, 1.4)
	var inner := RING_IN * zoomed
	var r := inner + left * RING_SPEED * zoomed
	var show := clampf((1.2 - left) * 5.0, 0, 1) * (1.0 if g.sure else 0.35)
	var now: bool = left <= g.window
	var dark := Color(0.01, 0.01, 0.03, 0.6 * show)
	if g.red:
		var c := Color(1.0, 0.16, 0.18, show)
		var wide := 5.0 if left > 0.3 else 8.0
		for i in 4:
			var a := i * PI * 0.5 + PI * 0.25
			draw_arc(mid, r, a - 0.42, a + 0.42, 10, dark, wide + 4.0)
			draw_arc(mid, r, a - 0.42, a + 0.42, 10, c, wide)
			var u := Vector2.from_angle(i * PI * 0.5)
			var s := Vector2(-u.y, u.x)
			var tip := mid + u * (r + 9.0)
			draw_colored_polygon(PackedVector2Array([tip + u * 7.0, tip - u * 5.0 + s * 10.0, tip - u * 5.0 - s * 10.0]), c)
		var x := mid - Vector2(0, inner + 34.0)
		var h := 11.0 + 3.0 * sin(view.fx.now * 22.0)
		for k: float in [-1.0, 1.0]:
			draw_line(x + Vector2(-h, -h * k), x + Vector2(h, h * k), dark, 9.0)
			draw_line(x + Vector2(-h, -h * k), x + Vector2(h, h * k), c, 5.0)
	else:
		var c := Color(1.0, 0.80, 0.28, show)
		draw_arc(mid, inner, 0, TAU, 40, dark, 6.0)
		draw_arc(mid, inner, 0, TAU, 40, Color(1.0, 0.92, 0.7, 0.55 * show if not now else show), 2.0 if not now else 3.5)
		if now:                               # press now
			draw_circle(mid, inner + 3.0, Color(1.0, 0.9, 0.55, 0.22 * show))
			draw_arc(mid, r, 0, TAU, 48, Color(1.0, 0.75, 0.25, 0.45 * show), 17.0)
			draw_arc(mid, r, 0, TAU, 48, Color(1.0, 0.99, 0.88, show), 9.0)
		else:
			draw_arc(mid, r, 0, TAU, 48, dark, 8.0)
			draw_arc(mid, r, 0, TAU, 48, c, 4.0)
	if g.way != Vector2.ZERO:                  # where it comes from
		var to := view.world_to_screen(view.me_at + g.way.normalized(), 0.9) - mid
		var u := to.normalized()
		var s := Vector2(-u.y, u.x)
		var turned: bool = not g.front and not g.red      # behind you: a guard won't help until you turn
		var q := mid + u * (inner - 8.0 + (10.0 * absf(sin(view.fx.now * 12.0)) if turned else 0.0))
		if turned:
			for i in 2:
				var t := q + u * (16.0 + i * 11.0)
				draw_polyline(PackedVector2Array([t - u * 7.0 + s * 10.0, t, t - u * 7.0 - s * 10.0]), Color(1.0, 0.95, 0.75, show), 3.0)
		var c := (Color(1.0, 0.25, 0.25, show) if g.red else Color(1.0, 0.95, 0.75, show))
		draw_colored_polygon(PackedVector2Array([q + u * 17.0, q + s * 11.0, q - s * 11.0]), dark)
		draw_colored_polygon(PackedVector2Array([q + u * 13.0, q + u * 2.0 + s * 7.0, q + u * 2.0 - s * 7.0]), c)


## Your own dropped money: how much, and an arrow at the edge of the screen when it's out of sight
func _graves() -> void:
	var g: Dictionary = view._state.get("graves", {}).get(view.me, {})
	if g.is_empty() or view.build_k > 0.5:
		return
	var at := Vector2(g.x, g.y)
	var p := view.world_to_screen(at, 1.7)
	var area := get_viewport_rect().grow(-70.0)
	var c := WorldView.GOLD
	if area.has_point(p):
		_text(p, Defs.fmt(g.cash), 17, c, bold)
		return
	var mid := area.get_center()
	var flat := (at - view.me_at) * Vector2(1.0, WorldView.SEEN_FLAT)
	var u := flat.normalized()
	var k := minf(area.size.x * 0.5 / maxf(absf(u.x), 0.001), area.size.y * 0.5 / maxf(absf(u.y), 0.001))
	var q := mid + u * k
	var s := Vector2(-u.y, u.x)
	draw_colored_polygon(PackedVector2Array([q + u * 16.0, q - u * 4.0 + s * 11.0, q - u * 4.0 - s * 11.0]), c)
	_text(q - u * 22.0 + Vector2(0, 6), "%s  %d m" % [Defs.fmt(g.cash), roundi(at.distance_to(view.me_at))], 14, c)
