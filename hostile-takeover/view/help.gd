extends RefCounted
## What the ground tells you while you place a building. Everything heavy is worked out once, and again only when buildings, land or the
## kind change; drawing is a small ground texture and a few labels.

const RANGE := {"tower": 14.0, "shield": 14.0}
const GOOD := Color(0.2, 1.0, 0.75)
const BAD := Color(1.0, 0.22, 0.2)

var want := ""                         # set by WorldView.set_help
var kind := ""
var last_ms := 0.0                     # what the last rebuild cost
var plots: Array[Dictionary] = []      # {"at","good","text"} land next door worth buying
var ores: Array[Dictionary] = []       # {"at","good"} labels over ore
var reach: Array[Dictionary] = []      # {"at","r"} what already covers
var links: Array[PackedVector2Array] = []    # field -> farm
var _view: Node3D
var _key := 0
var _checks: Script
var _ghost_cell := Vector2i(-99, -99)
var _ghost_link := PackedVector2Array()
var _icons := {}
var camp_near := 22.0                  # the rules' own numbers (Checks.CAMP_NEAR, CAMP_FAR, CAMP_GROUND), read in _init
var camp_far := 60.0
var camp_ground := 16.0
var ring_at := Vector2.INF             # the middle of the rings shown this frame while a camp or mortar is placed, INF = none
var ring_in := 0.0                     # metres: the band runs from here
var ring_out := 0.0                    # to here
var ring_ok := false                   # the spot under the mouse lies inside it
var ring_far := 0.0                    # how far that spot is from the middle
var _plot := Vector2i(-1, -1)          # the plot of land under the mouse


func _init(view: Node3D) -> void:
	_view = view
	for c: Dictionary in ProjectSettings.get_global_class_list():
		if c["class"] == "Checks":
			_checks = load(c.path)
	if _checks:
		var rules := _checks.get_script_constant_map()
		camp_near = float(rules.get("CAMP_NEAR", camp_near))
		camp_far = float(rules.get("CAMP_FAR", camp_far))
		camp_ground = float(rules.get("CAMP_GROUND", camp_ground))


func clear() -> void:
	want = ""
	kind = ""
	_key = 0
	for a: Array in [plots, ores, reach, links]:
		a.clear()


## Every frame while something is being placed, before step: a siege camp shows the band round the lair it may stand in, a mortar the
## ground round the camp. Green when the spot under the mouse is inside, red when it is not.
func rings(kind_now: String, spot: Vector2) -> void:
	ring_at = Vector2.INF
	if kind_now == "camp":
		ring_at = _view.siege.lair
		ring_in = camp_near
		ring_out = camp_far
		if not Sim.Raid.base(_view._state).get("free", true):      # 5.12: on the ground of the ore depot
			ring_at = Sim.Raid.middle(_view._state)
			ring_in = 0.0
			ring_out = Sim.Raid.GROUND
	elif kind_now == "mortar" and _checks:
		ring_at = _checks.camp_at(_view._state, _view.firm)
		ring_in = 0.0
		ring_out = camp_ground
		if ring_at == Vector2.INF and not Sim.Raid.base(_view._state).is_empty():      # in range of the depot, or on its ground once it is ours
			ring_at = Sim.Raid.middle(_view._state)
			ring_in = 0.0 if Sim.Raid.ours(_view._state) else Sim.Raid.MORTAR_SAFE + Sim.Raid.SIZE.y
			ring_out = Sim.Raid.GROUND if Sim.Raid.ours(_view._state) else SimSiege.MORTAR_RANGE
	if ring_at == Vector2.INF:
		return
	ring_far = spot.distance_to(ring_at)
	ring_ok = ring_far >= ring_in and ring_far <= ring_out
	_view.fx.mark(ring_at, ring_out + 1.0, 0.0, 0.07, {"shape": 18, "r": ring_in, "width": ring_out, "col": GOOD, "p": 0.0 if ring_ok else (1.0 if ring_far < ring_in else 2.0)})


## Every frame
func step(_delta: float) -> void:
	var k: String = want if Settings.v("place_help") else ""
	if k == "" and kind == "":
		return
	var state: Dictionary = _view._state
	var key := hash([k, state.get("builds", {}).keys(), state.get("claims", {})])
	if key != _key:
		_key = key
		kind = k
		var t := Time.get_ticks_usec()
		_work_out(state)
		last_ms = (Time.get_ticks_usec() - t) / 1000.0
	if kind == "":
		return
	for p in plots:
		_view.fx.mark(p.at, 8.6, 0.0, 0.07, {"shape": 9, "r": 15.4, "width": 15.4, "col": Color(1.0, 0.82, 0.35), "fade": (0.35 + 0.45 * p.good) * (0.8 + 0.2 * sin(_view.fx.now * 3.0))})
	if _view.here.x >= 0:
		var mid: Vector2 = (Vector2(_view.here) + Vector2(0.5, 0.5)) * Defs.CLAIM * Defs.CELL
		_view.fx.mark(mid, 9.0, 0.0, 0.08, {"shape": 9, "r": 15.8, "width": 15.8, "col": Color(0.3, 1.0, 0.8), "fade": 0.75 + 0.25 * sin(_view.fx.now * 5.0)})
	for r in reach:
		_view.fx.mark(r.at, r.r + 0.5, 0.0, 0.07, {"shape": 12, "r": r.r, "col": Color(0.4, 0.75, 1.0), "fade": 0.75})


func _work_out(state: Dictionary) -> void:
	for a: Array in [plots, ores, reach, links]:
		a.clear()
	_ghost_cell = Vector2i(-99, -99)
	_ghost_link = PackedVector2Array()
	var terrain: Node3D = _view.terrain
	if kind == "" or not Defs.BUILDS.has(kind):
		terrain.set_help({}, [])
		return
	var size: Vector2i = Defs.BUILDS[kind].size
	var spots := {}
	if _view._has(_checks, "help_cells"):
		for e: Dictionary in _checks.call("help_cells", state, _view.world, _view.firm, kind):
			if e.get("land", false):
				plots.append({"at": (Vector2(e.cx, e.cy) + Vector2(0.5, 0.5)) * Defs.CLAIM * Defs.CELL, "good": e.get("good", 0.5), "text": e.get("text", "")})
				continue
			var good := maxf(0.05, float(e.get("good", 0.5)))
			for y in size.y:
				for x in size.x:
					var c := Vector2i(int(e.x) + x, int(e.y) + y)
					if good > float(spots.get(c, 0.0)):
						spots[c] = good
	var ore: Array[Vector2i] = []
	if kind == "drill":
		var taken := {}
		for v: Object in _view.builds.values():
			if v.kind == "drill":
				for y in 2:
					for x in 2:
						taken[v.cell + Vector2i(x, y)] = true
		for vein: Dictionary in terrain.veins:
			var left := 0
			for c: Vector2i in vein.cells:
				if not taken.has(c) and terrain.ore_left(c) > 0.0:
					ore.append(c)
					left += 1
			if left > 0:
				ores.append({"at": vein.mid, "good": vein.good})
	terrain.set_help(spots, ore)
	if RANGE.has(kind):
		for v: Object in _view.builds.values():
			if v.kind == kind and v.cid == _view.firm:
				reach.append({"at": v.mid, "r": RANGE[kind]})
	if kind in ["field", "farm"]:
		for path in _paths(state, Vector2i(-99, -99)):
			links.append(path)


## Lines from every field of yours back to the farm that works it, following the fields it is joined through.
## With a cell given, only the line for a new field there.
func _paths(_state: Dictionary, ghost: Vector2i) -> Array[PackedVector2Array]:
	var at := {}                            # cell -> building view, mine only
	for v: Object in _view.builds.values():
		if v.cid == _view.firm and v.kind in ["farm", "field"]:
			for y in 2:
				for x in 2:
					at[v.cell + Vector2i(x, y)] = v
	var out: Array[PackedVector2Array] = []
	if ghost.x > -50:
		for v: Object in _near(at, ghost):
			var p := _walk(at, v)
			if not p.is_empty():
				var line := PackedVector2Array([(Vector2(ghost) + Vector2.ONE) * Defs.CELL])
				line.append_array(p)
				if out.is_empty() or line.size() < out[0].size():
					out = [line]
		return out
	# from the farms outwards, so each field is visited once
	var seen := {}
	var next: Array = []
	for v: Object in at.values():
		if v.kind == "farm" and not seen.has(v):
			seen[v] = true
			next.append(v)
	while not next.is_empty():
		var v: Object = next.pop_front()
		for n: Object in _near(at, v.cell):
			if not seen.has(n) and n.kind == "field":
				seen[n] = true
				next.append(n)
				out.append(PackedVector2Array([n.mid, v.mid]))
	return out


func _near(at: Dictionary, cell: Vector2i) -> Array:
	var out := []
	for d: Vector2i in [Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(2, 0), Vector2i(2, 1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(0, 2), Vector2i(1, 2)]:
		var v: Object = at.get(cell + d)
		if v and v not in out:
			out.append(v)
	return out


func _walk(at: Dictionary, from: Object) -> PackedVector2Array:
	var back := {from: null}
	var next: Array = [from]
	while not next.is_empty():
		var v: Object = next.pop_front()
		if v.kind == "farm":
			var line := PackedVector2Array()
			while v:
				line.insert(0, v.mid)
				v = back[v]
			return line
		for n: Object in _near(at, v.cell):
			if not back.has(n):
				back[n] = v
				next.append(n)
	return PackedVector2Array()


## The numbers on the rings, and how far the spot under the mouse is
func _paint_rings(o: Control) -> void:
	var c := GOOD if ring_ok else BAD
	var spot: Vector2 = _view.ghost_rect.get_center()
	var way := (spot - ring_at).normalized() if ring_far > 0.5 else Vector2.DOWN
	var area := o.get_viewport_rect().grow(-30)
	for r: float in [ring_in, ring_out]:
		if r < 0.5:
			continue
		var p: Vector2 = _view.world_to_screen(ring_at + way * r, 0.0)      # where the ring passes nearest the spot
		if area.has_point(p) and absf(ring_far - r) > 4.0:
			o._text(p + Vector2(0, 5), "%d m" % roundi(r), 15, (BAD if (ring_far < r) == (r == ring_in) else GOOD).lightened(0.3))
	var what := "the lair" if _view.ghost_kind == "camp" else "your camp"
	if not Sim.Raid.base(_view._state).is_empty() and ring_at == Sim.Raid.middle(_view._state):
		what = "the ore depot"
	var text := "%d m from %s" % [roundi(ring_far), what]
	if ring_far < ring_in:
		text += ". Too close: stay %d m away" % roundi(ring_in)
	elif ring_far > ring_out:
		text += ". Too far: within %d m" % roundi(ring_out)
	var g: Rect2 = _view.ghost_rect
	o._text(_view.world_to_screen(Vector2(g.get_center().x, g.end.y), 0.0) + Vector2(0, 26), text, 16, c.lightened(0.3))


## Labels and thin lines, drawn by the overlay
func paint(o: Control) -> void:
	if ring_at != Vector2.INF and _view.ghost_kind in ["camp", "mortar"] and _view.build_k > 0.3:
		_paint_rings(o)
	if kind == "" or _view.build_k < 0.3:
		return
	var screen := o.get_viewport_rect().grow(40)
	_plot = Vector2i((_view.mouse_ground(o.get_viewport().get_mouse_position()) / (Defs.CLAIM * Defs.CELL)).floor())
	if _view.ghost_kind == "field":
		var cell := Vector2i((_view.ghost_rect.position / Defs.CELL).round())
		if cell != _ghost_cell:
			_ghost_cell = cell
			var p := _paths({}, cell)
			_ghost_link = p[0] if not p.is_empty() else PackedVector2Array()
	else:
		_ghost_link = PackedVector2Array()
	for l in links:
		_line(o, l, Color(0.35, 1.0, 0.75, 0.55), 1.5)
	if not _ghost_link.is_empty():
		_line(o, _ghost_link, Color(0.6, 1.0, 0.85, 1.0), 3.0)
	for e in ores:
		if not _view._seen.has_point(e.at):
			continue
		var p: Vector2 = _view.world_to_screen(e.at, 1.6)
		if not screen.has_point(p):
			continue
		p.y += 3.0 * sin(_view.fx.now * 3.0 + e.at.x)
		var box := Rect2(p - Vector2(17, 40), Vector2(34, 34))
		o.draw_circle(box.get_center(), 20, Color(0.02, 0.02, 0.05, 0.85))
		o.draw_arc(box.get_center(), 20, 0, TAU, 24, Color(1.0, 0.78, 0.3), 2.0)
		if not _icons.has(e.good):
			_icons[e.good] = Art.tex("icon_" + e.good)
		o.draw_texture_rect(_icons[e.good], box.grow(-3), false)
		o._text(p + Vector2(0, 14), Defs.GOODS[e.good].title, 14, Color(1.0, 0.88, 0.6))
	for e in plots:                           # only the plot under the mouse says what it holds and costs: side by side they ran into each other
		if Vector2i((e.at / (Defs.CLAIM * Defs.CELL)).floor()) != _plot:
			continue
		var p: Vector2 = _view.world_to_screen(e.at, 0.0)
		if screen.has_point(p) and e.text != "":
			o._text(p, e.text, 15, Color(1.0, 0.86, 0.45))
			o._text(p + Vector2(0, 18), "Buy this land first", 12, Color(0.85, 0.85, 0.9, 0.85))
	if _view.here.x >= 0:
		var p: Vector2 = _view.world_to_screen((Vector2(_view.here) + Vector2(0.5, 0.5)) * Defs.CLAIM * Defs.CELL, 0.0) - Vector2(0, 44.0 + 5.0 * sin(_view.fx.now * 5.0))
		if screen.has_point(p):
			o._text(p, "HERE", 26, Color(0.4, 1.0, 0.85))
			o.draw_colored_polygon(PackedVector2Array([p + Vector2(-9, 8), p + Vector2(9, 8), p + Vector2(0, 20)]), Color(0.4, 1.0, 0.85))


func _line(o: Control, pts: PackedVector2Array, c: Color, w: float) -> void:
	for i in pts.size() - 1:
		var a: Vector2 = _view.world_to_screen(pts[i], 0.3)
		var b: Vector2 = _view.world_to_screen(pts[i + 1], 0.3)
		o.draw_dashed_line(a, b, Color(0, 0, 0.02, c.a * 0.7), w + 2.5, 10.0)
		o.draw_dashed_line(a, b, c, w, 10.0)
	if pts.size() > 1:
		o.draw_circle(_view.world_to_screen(pts[0], 0.3), w + 2.0, c)
