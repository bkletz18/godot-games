extends RefCounted
## Pings: a player points at a spot, a creature or a building, and everybody sees it there for a few seconds in that player's colour,
## with their name. Three shapes, so it reads without words: a round ring and a beam on the ground, a target that follows a creature,
## a frame round a building. Off the screen it becomes an arrow at the edge. It reads the "ping" event; one ping a player at a time.

const LIFE := 6.0                      # seconds, unless the rules say (Sim.PING_TIME)
const MOST := 8                        # pings kept at once
const FADE := 0.6                      # seconds it takes to go
const BEAM := 5.0                      # metres the beam stands above a spot
const EDGE := 70.0                     # pixels the arrow stays away from the edge of the screen
const SOUND := "pickup"                # two short rising notes
const WORD := {"ground": "HERE", "foe": "THIS ONE", "build": "THIS"}

var life := LIFE
var _view: Node3D
var _list: Array[Dictionary] = []      # {"pid","what","id","at","c","name","t","r","size","top"}


func _init(view: Node3D) -> void:
	_view = view
	var n: Variant = (Sim as Script).get_script_constant_map().get("PING_TIME")
	if n is float or n is int:
		life = float(n)


func clear() -> void:
	_list.clear()


func event(e: Dictionary) -> void:
	if e.get("kind", "") != "ping" or not e.get("at") is Vector2:
		return
	var pid := int(e.get("pid", 0))
	for i in range(_list.size() - 1, -1, -1):      # a new ping takes the place of that player's last one
		if _list[i].pid == pid:
			_list.remove_at(i)
	if _list.size() >= MOST:
		_list.pop_front()
	var what := String(e.get("what", "ground"))
	var c: Color = _view._pcolor(pid)
	var col: Variant = e.get("color")
	if col is Color:
		c = col
	elif col is int or col is float:
		c = Defs.COLORS[int(col) % Defs.COLORS.size()]
	var name := String(e.get("name", ""))
	if name == "":
		name = String(_view._state.get("players", {}).get(pid, {}).get("name", ""))
	if String(e.get("label", "")) != "":          # what it is: "Dana: Brute"
		name = "%s: %s" % [name, e.label] if name != "" else String(e.label)
	_list.append({"pid": pid, "what": what if WORD.has(what) else "ground", "id": int(e.get("id", 0)), "at": e.at, "c": c, "name": name, "t": 0.0, "r": 1.1, "size": Vector2.ONE * 2.0, "top": 0.0})
	Audio.cue(SOUND, null, 1.0 if pid == _view.me else 1.19)      # not from a place: a ping is meant to be heard from far away


## Every frame: follows what was pointed at and lays the marks on the ground
func step(real: float) -> void:
	if _list.is_empty():
		return
	var fx: ViewFx = _view.fx
	for i in range(_list.size() - 1, -1, -1):
		var g := _list[i]
		g.t += real
		if g.what == "foe":
			var v: Object = _view.foes.get(g.id)
			if v == null or v.act == "dead" or v.gone > 0.0:
				g.t = maxf(g.t, life - FADE) if g.t > 0.3 else g.t      # it died: nothing left to point at
			else:
				g.at = v.at
				g.r = _view.w_of(v) + 0.7
				g.top = v.top
		elif g.what == "build":
			var b: Object = _view.builds.get(g.id)
			if b != null:
				g.at = b.mid
				g.size = Vector2(Defs.BUILDS[b.kind].size) * Defs.CELL + Vector2.ONE * 1.2 if Defs.BUILDS.has(b.kind) else g.size
				g.top = b.top
		if g.t >= life:
			_list.remove_at(i)
			continue
		if not _view.here_too(g.at):
			continue
		var fade := clampf((life - g.t) / FADE, 0.0, 1.0)
		var pop := 1.0 + 1.4 * maxf(0.0, 1.0 - g.t * 5.0)      # it closes in on the place
		var beat := fmod(g.t, 1.5) / 1.5
		var c: Color = g.c
		match g.what:
			"foe":
				fx.mark(g.at, g.r * pop + 1.0, g.t * 0.8, 0.09, {"shape": 14, "r": g.r * pop, "p": 0.0, "col": c, "fade": fade})
			"build":
				var s: Vector2 = g.size * pop
				fx.mark(g.at, maxf(s.x, s.y) * 0.5 + 0.5, 0.0, 0.09, {"shape": 9, "r": s.x, "width": s.y, "col": c, "red": false, "fade": fade * 1.5})
				fx.glow(0, Vector3(g.at.x, g.top + BEAM * 0.5, g.at.y - 0.05), 0.9, BEAM, Color(c, 0.55 * fade), 0.0, g.at.x)
			_:
				fx.mark(g.at, g.r * pop + 0.4, 0.0, 0.09, {"shape": 17, "r": g.r * pop, "width": 0.16, "p": 1.0, "col": c, "fade": fade})
				fx.mark(g.at, 4.5, 0.0, 0.08, {"shape": 5, "r": 3.4, "p": beat, "col": c, "fade": fade * 0.7})
				fx.glow(0, Vector3(g.at.x, BEAM * 0.5, g.at.y - 0.05), 1.0, BEAM, Color(c, 0.6 * fade), 0.0, g.at.x)
		if g.t < real * 1.5:                      # the moment it lands
			fx.ring(g.at, 3.0, 0.45, c)


## The sign, the name, and an arrow at the edge when it is out of sight
func paint(o: Control) -> void:
	if _list.is_empty():
		return
	var area := o.get_viewport_rect().grow(-EDGE)
	for g in _list:
		if not _view.here_too(g.at):
			continue
		var fade := clampf((life - g.t) / FADE, 0.0, 1.0)
		var c: Color = Color(g.c.lightened(0.25), fade)
		var dark := Color(0.02, 0.02, 0.05, 0.9 * fade)
		var high: float = (g.top + 0.5) if g.what != "ground" else 2.6
		var p: Vector2 = _view.world_to_screen(g.at, high) - Vector2(0, 18.0 + 4.0 * absf(sin(g.t * 4.0)))
		if area.has_point(p) or area.has_point(_view.world_to_screen(g.at, 0.0)):
			p = p.clamp(area.position - Vector2.ONE * (EDGE - 40.0), area.end + Vector2.ONE * (EDGE - 40.0))
			_sign(o, g.what, p, 13.0 * (1.0 + 0.8 * maxf(0.0, 1.0 - g.t * 6.0)), c, dark)
			if g.name != "":
				o._text(p - Vector2(0, 22), g.name, 14, c)
			continue
		var flat: Vector2 = (g.at - _view.me_at) * Vector2(1.0, WorldView.SEEN_FLAT)
		var u := flat.normalized()
		var q := area.get_center() + u * minf(area.size.x * 0.5 / maxf(absf(u.x), 0.001), area.size.y * 0.5 / maxf(absf(u.y), 0.001))
		var s := Vector2(-u.y, u.x)
		o.draw_colored_polygon(PackedVector2Array([q + u * 19.0, q - u * 5.0 + s * 13.0, q - u * 5.0 - s * 13.0]), dark)
		o.draw_colored_polygon(PackedVector2Array([q + u * 15.0, q - u * 3.0 + s * 9.0, q - u * 3.0 - s * 9.0]), c)
		_sign(o, g.what, q - u * 24.0, 10.0, c, dark)
		o._text(q - u * 24.0 + Vector2(0, 28), "%s  %d m" % [g.name, roundi(g.at.distance_to(_view.me_at))], 13, c)


## ground: a pin. foe: a warning triangle. build: a small house. s = half its size in pixels
static func _sign(o: CanvasItem, what: String, at: Vector2, s: float, c: Color, dark: Color) -> void:
	match what:
		"foe":
			var out := PackedVector2Array([at + Vector2(0, -1.25) * s, at + Vector2(1.3, 1.0) * s, at + Vector2(-1.3, 1.0) * s])
			o.draw_colored_polygon(out, dark)
			out.append(out[0])
			o.draw_polyline(out, c, maxf(2.5, s * 0.2))
			o.draw_line(at + Vector2(0, -0.45) * s, at + Vector2(0, 0.25) * s, c, maxf(2.5, s * 0.24))
			o.draw_circle(at + Vector2(0, 0.62) * s, maxf(1.6, s * 0.14), c)
		"build":
			var out := PackedVector2Array([at + Vector2(0, -1.25) * s, at + Vector2(1.2, -0.25) * s, at + Vector2(0.9, -0.25) * s, at + Vector2(0.9, 1.0) * s, at + Vector2(-0.9, 1.0) * s, at + Vector2(-0.9, -0.25) * s, at + Vector2(-1.2, -0.25) * s])
			o.draw_colored_polygon(out, dark)
			out.append(out[0])
			o.draw_polyline(out, c, maxf(2.5, s * 0.2))
			o.draw_rect(Rect2(at + Vector2(-0.25, 0.25) * s, Vector2(0.5, 0.75) * s), c)
		_:
			o.draw_circle(at - Vector2(0, 0.3) * s, s * 0.95, dark)
			o.draw_colored_polygon(PackedVector2Array([at + Vector2(-0.8, 0.2) * s, at + Vector2(0.8, 0.2) * s, at + Vector2(0, 1.5) * s]), dark)
			o.draw_arc(at - Vector2(0, 0.3) * s, s * 0.8, 0, TAU, 20, c, maxf(2.5, s * 0.2))
			o.draw_colored_polygon(PackedVector2Array([at + Vector2(-0.5, 0.42) * s, at + Vector2(0.5, 0.42) * s, at + Vector2(0, 1.3) * s]), c)
			o.draw_circle(at - Vector2(0, 0.3) * s, s * 0.3, c)
