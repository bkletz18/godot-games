extends RefCounted
## What the cards on a player's moves look like in the world, for every player alike. It reads zones of the kind "card" and the host's "card" events
## (combat/deck_fx.gd). Everything a player made is drawn in the colour of its school, never in red: red belongs to what hurts you.
## Whoever a card calls (the golem, the hound, the mob, the herd) is the figure of its own painting, cut out: assets/art/spirit_<card>.png.

const SCHOOL := {"Fire": Color(1.0, 0.55, 0.12), "Frost": Color(0.55, 0.85, 1.0), "Storm": Color(0.65, 0.8, 1.0), "Force": Color(1.0, 0.86, 0.55), "Life": Color(0.45, 1.0, 0.55), "Ward": Color(0.5, 0.75, 1.0),
	"Void": Color(0.66, 0.32, 1.0), "Shadow": Color(0.62, 0.55, 0.95), "Contract": Color(1.0, 0.8, 0.3), "Poison": Color(0.7, 0.95, 0.2), "Lure": Color(1.0, 0.8, 0.4), "Crew": Color(0.95, 0.78, 0.5),
	"Earth": Color(0.85, 0.66, 0.42), "Swarm": Color(1.0, 0.82, 0.2), "Blade": Color(0.9, 0.93, 1.0), "Beast": Color(1.0, 0.72, 0.42), "Thorn": Color(0.5, 0.85, 0.35), "Land": Color(0.95, 0.85, 0.35),
	"Death": Color(0.6, 1.0, 0.75), "Growth": Color(0.55, 0.9, 0.35), "Blast": Color(1.0, 0.6, 0.2), "Mark": Color(1.0, 0.9, 0.25), "Crystal": Color(0.75, 0.6, 1.0), "Machine": Color(0.65, 0.9, 0.95)}
## Metres they stand high
const TALL := {"golem": 3.0, "mother": 3.4, "bulls": 2.5, "dog": 1.9, "fork": 2.3, "crow": 2.7, "hay": 1.9, "cart": 1.9, "twist": 4.4, "fist": 6.0, "wyrm": 4.6, "reaper": 4.2, "hens": 1.2, "canary": 1.4, "bee": 1.8, "grab": 4.4, "twin": 2.4, "thorn": 2.9}

var _view: Node3D
var _rng := RandomNumberGenerator.new()
var _bodies := {}                      # key -> {"node","kind","seen"}
var _shows: Array[Dictionary] = []     # bodies that play one move and go: {"key","kind","clip","at","to","age","life","c","size","flip"}
var _walked := {}                      # giant -> metres
var _was := {}
var _tick := 0


func _init(view: Node3D) -> void:
	_view = view


func clear() -> void:
	_bodies.clear()
	_shows.clear()
	_walked.clear()
	_was.clear()


static func color(id: String) -> Color:
	return SCHOOL.get(Deck.CARDS[id][4], Color.WHITE) if Deck.CARDS.has(id) else Color.WHITE


# ---- bodies ----

## One figure this frame. up: metres above the ground (below 0 it is still in it), turn: radians, about its middle
func _body(key: String, id: String, at: Vector2, flip: float, c: Color, fade := 1.0, up := 0.0, turn := 0.0, size := 1.0) -> void:
	if not _view.here_too(at):
		return
	var b: Dictionary = _bodies.get(key, {})
	if b.is_empty() or not is_instance_valid(b.node):
		b = {"node": _view._stand("spirit_" + id, _view._home)}
		b.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bodies[key] = b
	b["seen"] = _tick
	var n: MeshInstance3D = b.node
	var t: Vector2 = Art.tex("spirit_" + id).get_size()
	var h: float = float(TALL[id]) * size
	var mid := Vector3(0, h * 0.5, 0)
	var turned := Basis(Vector3.BACK, turn)
	n.transform = Transform3D(turned * Basis.from_scale(Vector3(h * t.x / t.y, h, 1)), Vector3(at.x, up, at.y + 0.22 * h) + mid - turned * mid)      # a little nearer: the paintings fade out at the feet
	n.set_instance_shader_parameter("i_flip", flip)
	n.set_instance_shader_parameter("i_fx", Vector4(maxf(0.0, 0.7 - fade) * 0.6, 0.12, 1.0 - fade, 0.08))
	n.set_instance_shader_parameter("i_tint", Vector4(0.2, 0.2, 0.2, 1.0))      # a painting has its light in it already: the lamps of the world add a little only
	n.set_instance_shader_parameter("i_edge", Color(c, 0.95))
	if up < 1.5:
		_view.fx.decal(at, Vector2(h * 0.9, h * 0.5), Color(0, 0, 0, 0.7 * fade), 0)


## A figure that comes, does one thing and goes. how: "rush" at the target, "drop" out of the sky, "rise" out of the ground and back, "" stands and swings
func _show(id: String, at: Vector2, to: Vector2, life: float, how: String, wait := 0.0, size := 1.0) -> void:
	if _shows.size() < 14:
		_shows.append({"key": "s%d" % _rng.randi(), "id": id, "at": at, "to": to, "age": -wait, "life": life, "how": how, "size": size, "flip": 1.0 if to.x >= at.x else -1.0})


func _showing(id: String) -> bool:
	return _shows.any(func(s: Dictionary) -> bool: return s.id == id)


## Every frame, after the zones were drawn
func step(delta: float) -> void:
	for i in range(_shows.size() - 1, -1, -1):
		var s: Dictionary = _shows[i]
		s.age += delta
		if s.age > s.life:
			_shows.remove_at(i)
			continue
		if s.age < 0.0:
			continue
		var k: float = s.age / s.life
		var at: Vector2 = s.to
		var up := 0.0
		var turn := 0.0
		var fade := clampf(minf(s.age * 9.0, (1.0 - k) * 3.5), 0.0, 1.0)
		match s.how:
			"rush":
				at = (s.at as Vector2).lerp(s.to, minf(1.0, k * 2.2))
				up = absf(sin(s.age * 17.0)) * 0.22 * (1.0 if k < 0.46 else 0.3)
				turn = -0.16 * s.flip * sin(clampf((k - 0.3) * 4.0, 0.0, 1.0) * PI)
			"drop":
				up = 8.0 * (1.0 - pow(minf(1.0, k / 0.42), 2.0))
				fade = clampf(minf(1.0, (1.0 - k) * 3.0), 0.0, 1.0)
			"rise":
				up = -float(TALL[s.id]) * (1.0 - sin(minf(1.0, k * 1.15) * PI))
				turn = 0.25 * (k - 0.5) * s.flip
				fade = 1.0
			"hover":
				at = (s.at as Vector2).lerp(s.to, minf(1.0, k * 2.0))
				up = 0.9 + 0.15 * sin(s.age * 9.0)
			_:
				turn = -0.35 * s.flip * sin(clampf(k * 2.4 - 0.2, 0.0, 1.0) * PI)
		_body(s.key, s.id, at, s.flip, color(s.id), fade, up, turn, s.size)
	for key: String in _bodies.keys():
		if _bodies[key].get("seen", 0) != _tick:
			if is_instance_valid(_bodies[key].node):
				_bodies[key].node.queue_free()
			_bodies.erase(key)
	_tick += 1


# ---- what stays ----

func zone(z: Dictionary, delta: float) -> void:
	var fx: Node3D = _view.fx
	var id: String = z.id
	var at := Vector2(z.x, z.y)
	var r: float = z.r
	var c := color(id)
	var left: float = z.left
	var age: float = float(z.get("life", left)) - left
	var fade := clampf(minf(age * 4.0, left * 2.5), 0.0, 1.0)
	var dir := Vector2.from_angle(z.get("dir", 0.0))
	var key := "z%d" % int(z.get("u", 0))
	var p := at + Vector2.from_angle(_rng.randf() * TAU) * r * sqrt(_rng.randf())
	match id:
		"burn":
			_floor(at, r, c, fade, 12)
			for i in 3:
				if _rng.randf() < delta * 40.0:
					var q := at + Vector2.from_angle(_rng.randf() * TAU) * r * sqrt(_rng.randf())
					_flame(Vector3(q.x, 0.1, q.y), Vector3(0, 2.2, 0), 0.8)
			_light(key, at, c, 2.6, r)
		"crop":
			_floor(at, r, c, 0.6 * fade, 12)
			if _rng.randf() < delta * 26.0:
				fx.spark(Vector3(p.x, 0.5, p.y), Vector3(_rng.randf_range(-0.5, 0.5), 0.5, 0), 1.4, 1.5, Color(0.55, 0.8, 0.15, 0.30), 1, 0.0, 0.8)
			if _rng.randf() < delta * 14.0:
				fx.spark(Vector3(p.x, 0.3, p.y), Vector3(0, 1.0, 0), 0.8, 0.10, c, 0)
			_light(key, at, c, 1.0, r)
		"hole":
			fx.mark(at, r + 0.4, 0.0, 0.08, {"shape": 13, "r": r, "col": c, "fade": fade})
			fx.glow(2, Vector3(at.x, 1.0, at.y), 1.8, 1.8, c)
			for k in 2:
				var o := Vector2.from_angle(_rng.randf() * TAU) * r
				var inward := -o * 1.6 + o.orthogonal() * 0.9
				fx.spark(Vector3(at.x + o.x, 0.3, at.y + o.y), Vector3(inward.x, 0.6, inward.y), 0.55, 0.16, Color(1.0, 0.85, 0.4) if k == 0 else c.lightened(0.2), 5 if k == 0 else 0)
			_light(key, at, c, 2.6, r)
		"mud":
			fx.decal(at, Vector2(r * 2.3, r * 1.9), Color(0.10, 0.06, 0.03, 0.85 * fade), 0)
			fx.decal(at + Vector2(0.4, 0.3), Vector2(r * 1.5, r * 1.1), Color(0.05, 0.03, 0.02, 0.8 * fade), 0)
			_floor(at, r, c.darkened(0.3), 0.5 * fade, 12)
			if _rng.randf() < delta * 5.0:
				fx.spark(Vector3(p.x, 0.1, p.y), Vector3(0, 0.9, 0), 0.4, 0.22, c.darkened(0.45), 0, 4.0)
		"dust":
			_floor(at, r, Color(0.9, 0.5, 0.2), 0.8 * fade, 12)
			if _rng.randf() < delta * 34.0:
				fx.spark(Vector3(p.x, 0.4, p.y), Vector3(_rng.randf_range(-0.4, 0.4), 0.35, 0), 1.6, 1.7, Color(0.34, 0.25, 0.20, 0.4), 1, 0.0, 0.8)
			if _rng.randf() < delta * 16.0:
				fx.spark(Vector3(p.x, 0.6, p.y), Vector3(0, 0.5, 0), 0.6, 0.08, Color(1.0, 0.6, 0.2), 0)
			_light(key, at, Color(1.0, 0.5, 0.2), 0.9, r)
		"moon":
			_floor(at, r, Color(0.8, 0.95, 0.7), fade, 11)
			fx.glow(0, Vector3(at.x, 4.0, at.y - 0.1), r * 1.7, 8.5, Color(0.9, 1.0, 0.7, 0.28 * fade), 0.0, z.u)
			fx.glow(2, Vector3(at.x, 6.2, at.y - 0.2), 2.4, 2.4, Color(1.0, 0.96, 0.75, 0.9 * fade))
			if _rng.randf() < delta * 14.0:
				fx.spark(Vector3(p.x, 0.2, p.y), Vector3(0, 1.5, 0), 1.1, 0.12, Color(0.9, 1.0, 0.65), 3)
			_light(key, at, Color(0.85, 1.0, 0.7), 2.4, r)
		"grab":
			fx.mark(at, r * 1.2, 0.0, 0.07, {"shape": 9, "r": r, "width": r * 1.6, "col": c, "fade": fade, "p": 1.0})
			_floor(at, r, c, 0.7 * fade, 4)
			for s: Vector2 in [Vector2(-1, -0.8), Vector2(1, -0.8), Vector2(-1, 0.8), Vector2(1, 0.8)]:      # a stake with a flag at every corner
				var q := at + s * r * 0.72
				fx.line(12, Vector3(q.x, 0, q.y), Vector3(q.x, 1.7, q.y), 0.14, Color(0.8, 0.65, 0.4), 0.3)
				fx.line(12, Vector3(q.x, 1.5, q.y + 0.02), Vector3(q.x + 0.7, 1.45 + 0.08 * sin(fx.now * 5.0 + s.x), q.y + 0.02), 0.5, c, 0.3)
			_light(key, at, c, 1.4, r)
		"crow":
			_body(key, "crow", at, 1.0, c, fade, 0.0, 0.05 * sin(fx.now * 9.0) * float(1.0 + 1.5 * sin(fx.now * 2.0)))
			fx.mark(at, 2.0, 0.0, 0.05, {"shape": 14, "r": 1.4, "col": c, "fade": 0.7 * fade, "p": 0.5 + 0.5 * sin(fx.now * 5.0)})
			if _rng.randf() < delta * 10.0:
				fx.spark(Vector3(at.x + _rng.randf_range(-0.9, 0.9), 1.8, at.y), Vector3(_rng.randf_range(-0.4, 0.4), 0.2, 0), 1.0, 0.1, Color(1.0, 0.85, 0.4), 2, 2.0)
			_light(key, at, c, 1.4, 3.0)
		"lunch":
			var y := 0.55 + 0.12 * sin(fx.now * 3.0)
			fx.glow(2, Vector3(at.x, y, at.y), 1.5, 1.5, Color(1.0, 0.75, 0.35, 0.6))
			_thing(key, "icon_bread", at, y - 0.45, 0.95)
			fx.mark(at, 1.2, 0.0, 0.05, {"shape": 11, "r": 0.8, "col": SCHOOL.Life, "fade": 0.8 * fade})
			if _rng.randf() < delta * 4.0:
				fx.spark(Vector3(at.x, y, at.y), Vector3(0, 1.0, 0), 0.9, 0.1, SCHOOL.Life, 3)
		"thresh":
			for i in 3:
				var a: float = fx.now * 9.0 + TAU * i / 3.0
				var o := Vector2.from_angle(a) * r * 0.8
				var tail := Vector2.from_angle(a - 0.6) * r * 0.8
				fx.line(12, Vector3(at.x + tail.x, 0.8, at.y + tail.y), Vector3(at.x + o.x, 0.95, at.y + o.y), 0.36, c, 0.3)
				fx.line(12, Vector3(at.x + o.x * 0.6, 0.9, at.y + o.y * 0.6), Vector3(at.x + o.x * 1.15, 0.9, at.y + o.y * 1.15), 0.24, Color.WHITE, 0.3)
			fx.mark(at, r + 0.3, fx.now * 9.0, 0.08, {"shape": 7, "r": r * 0.9, "half": 2.2, "col": Color(1.0, 0.85, 0.5), "p": 0.5, "fade": fade})
			if _rng.randf() < delta * 20.0:
				fx.spark(Vector3(p.x, 0.6, p.y), Vector3(0, 1.6, 0), 0.6, 0.10, Color(1.0, 0.85, 0.45), 2, 5.0)
		"magnet":
			fx.glow(1, Vector3(at.x, 1.3, at.y + 0.2), r * 2.0, r * 1.5, Color(c, 0.35 * fade), 0.4)
			fx.mark(at, r + 0.3, -fx.now, 0.07, {"shape": 11, "r": r, "col": c, "fade": fade})
		"forge":
			for i in 4:
				var way := dir.rotated(_rng.randf_range(-0.45, 0.45))
				_flame(Vector3(at.x + dir.x * 0.7, 1.0, at.y + dir.y * 0.7), Vector3(way.x, 0.03, way.y) * r * _rng.randf_range(1.6, 2.6), 0.5, 0.0)
			fx.decal(at + dir * r * 0.5, Vector2(r * 1.4, r * 1.2), Color(c, 0.9), 1)
			_light(key, at + dir * 2.0, c, 4.0, r)
		"thorn":
			var side := dir.orthogonal() * r
			_body(key, "thorn", at, 1.0, c, fade, 0.0, 0.04 * sin(fx.now * 2.5))
			for i in 8:                       # briars that loop over each other, with their thorns out
				var a := at + side * (i / 4.0 - 1.0)
				var b := at + side * ((i + 1.7) / 4.0 - 1.0)
				var last := Vector3(a.x, 0, a.y)
				for m in range(1, 7):
					var k := m / 6.0
					var q := a.lerp(b, k) + dir * 0.35 * sin(k * PI) * (1.0 if i % 2 == 0 else -1.0)
					var next := Vector3(q.x, sin(k * PI) * (1.1 + 0.35 * (i % 3)) * fade, q.y)
					fx.line(16, last, next, 0.95, Color(0.36, 0.55, 0.22), 0.6, i)
					if m % 2 == 1:
						fx.line(14, next, next + Vector3(0.18 * (1 if m == 3 else -1), 0.42, 0.05), 0.34, Color(0.85, 0.8, 0.5), 0.5, i)
					last = next
			fx.decal(at, Vector2(absf(side.x) * 2.2 + 1.2, absf(side.y) * 2.2 + 1.2), Color(c, 0.35 * fade), 1)
		"hay":
			_body(key, "hay", at, 1.0, c, 1.0, 0.0, -(1.0 if dir.x >= 0.0 else -1.0) * age * 11.0)
			for i in 2:
				_flame(Vector3(at.x + _rng.randf_range(-0.5, 0.5), 0.8, at.y), Vector3(-dir.x * 3.0, 1.6, -dir.y * 3.0), 0.5)
			_light(key, at, c, 2.4, 3.0)
		"cart":
			_body(key, "cart", at, 1.0 if dir.x < 0.0 else -1.0, c, 1.0, absf(sin(age * 21.0)) * 0.12, 0.07 * sin(age * 25.0))
			fx.spark(Vector3(at.x, 0.1, at.y), Vector3(-dir.x * 3.0, 1.5, -dir.y * 3.0), 0.3, 0.12, Color(1.0, 0.7, 0.3), 2, 9.0)
			fx.spark(Vector3(at.x, 1.5, at.y), Vector3(-dir.x * 2.0, 1.8, -dir.y * 2.0), 0.4, 0.12, Color(1.0, 0.8, 0.3), 3)
			_light(key, at, Color(1.0, 0.7, 0.3), 1.8, 3.0)
		"bulls":
			for i in 3:
				var q := at + dir.orthogonal() * (i - 1) * r * 0.75 - dir * (1.1 * absf(i - 1))
				_body("%s_%d" % [key, i], "bulls", q, 1.0 if i != 1 else -1.0, c, fade, absf(sin(age * 15.0 + i * 1.3)) * 0.4, 0.09 * sin(age * 15.0 + i * 1.3), 1.0 if i == 1 else 0.8)
			if _rng.randf() < delta * 50.0:
				fx.dust(at + dir.orthogonal() * _rng.randf_range(-r, r) - dir, 1, 1.4, Color(0.35, 0.26, 0.16, 0.35))
		"twist":
			_body(key, "twist", at, 1.0 if fposmod(fx.now * 5.0, 2.0) < 1.0 else -1.0, c, fade, 0.1, 0.10 * sin(fx.now * 7.0), 1.0 + 0.05 * sin(fx.now * 13.0))
			fx.mark(at, r + 0.6, fx.now * 7.0, 0.08, {"shape": 13, "r": r, "col": Color(0.6, 0.75, 0.8), "fade": 0.7 * fade})
			for i in 2:
				var o := Vector2.from_angle(_rng.randf() * TAU) * r
				fx.spark(Vector3(at.x + o.x, 0.2, at.y + o.y), Vector3(-o.y * 2.5, 3.5, o.x * 2.5), 0.8, _rng.randf_range(0.8, 1.3) if i == 0 else 0.16, Color(0.6, 0.66, 0.7, 0.22) if i == 0 else Color(0.55, 0.45, 0.32), 1 if i == 0 else 0, -1.0)
			fx.decal(at, Vector2(r * 2.2, r * 1.7), Color(0.05, 0.05, 0.06, 0.6 * fade), 0)
		"actgod":
			_floor(at, r, c, 0.45 * fade, 12)
			fx.glow(1, Vector3(at.x, 5.8, at.y), r * 2.4, 2.2, Color(0.12, 0.13, 0.2, 0.55 * fade), 0.2)
			for i in 2:
				var q := at + Vector2.from_angle(_rng.randf() * TAU) * r * sqrt(_rng.randf())
				fx.spark(Vector3(q.x - 1.2, 5.5, q.y), Vector3(2.6, -11.0, 0), 0.5, 0.12, Color(0.75, 0.88, 1.0), 2)
		"cave":
			_floor(at, r, c, 0.6 * fade, 12)
			if _rng.randf() < delta * 24.0:
				fx.spark(Vector3(p.x, 6.0, p.y), Vector3(0, -9.0, 0), 0.62, _rng.randf_range(0.2, 0.45), Color(0.10, 0.08, 0.065), 0, 6.0)
			if _rng.randf() < delta * 10.0:
				fx.dust(p, 1, 1.6, Color(0.25, 0.20, 0.15, 0.3))
		"turret":
			_view.moves.six.turret(z.merged({"left": minf(left, float(z.life))}), _view._color_of(int(z.cid)))
		"seed":
			var k := clampf(age / 4.0, 0.0, 1.0)
			fx.mark(at, 1.6, 0.0, 0.05, {"shape": 14, "r": 0.9, "col": SCHOOL.Growth, "p": k})
			fx.line(12, Vector3(at.x, 0, at.y), Vector3(at.x, 0.3 + k * 0.9, at.y), 0.14, SCHOOL.Growth, 0.3)
			for s: float in [-1.0, 1.0]:
				fx.line(12, Vector3(at.x, 0.2 + k * 0.6, at.y), Vector3(at.x + s * 0.4 * k, 0.45 + k * 0.8, at.y), 0.22, SCHOOL.Growth, 0.3)
			fx.glow(2, Vector3(at.x, 0.4 + k * 0.9, at.y), 0.5 + k, 0.5 + k, Color(1.0, 0.85, 0.3, 0.8))
		"golem", "mother":
			var was: Vector2 = _was.get(key, at)
			_walked[key] = float(_walked.get(key, 0.0)) + minf(was.distance_to(at), 1.0)
			_was[key] = at
			var side := 1.0 if dir.x >= 0.0 else -1.0
			var step := sin(float(_walked[key]) * 2.6)
			var swing: float = z.get("swing", 0.0)
			var hit := sin(clampf(1.0 - swing / 0.6, 0.0, 1.0) * PI) if swing > 0.0 else 0.0
			var rise := clampf(age * 2.5, 0.0, 1.0)
			_body(key, id, at + dir * hit * 1.1, side, c, minf(1.0, left * 2.5), absf(step) * 0.22 + hit * 0.7 - (1.0 - rise) * float(TALL[id]), 0.05 * step - 0.30 * side * hit, 1.0 + 0.015 * sin(fx.now * 3.0) + 0.1 * hit)
			fx.mark(at, 2.6, 0.0, 0.05, {"shape": 14, "r": 1.5, "col": c, "p": clampf(left / float(z.life), 0.0, 1.0), "fade": 0.6})
			if id == "mother" and _rng.randf() < delta * 16.0:
				fx.spark(Vector3(at.x + _rng.randf_range(-1, 1), 0.1, at.y), Vector3(0, 1.4, 0), 1.0, 0.13, c, 0, -0.3)
			_light(key, at, c, 2.0, 4.0)


func _floor(at: Vector2, r: float, c: Color, fade: float, shape: int) -> void:
	_view.fx.mark(at, r + 0.3, 0.0, 0.07, {"shape": shape, "r": r, "col": c, "p": 1.0, "fade": fade})


func _light(key: String, at: Vector2, c: Color, e: float, r: float) -> void:
	_view._wants.append({"id": "deck" + key, "at": at, "h": 1.5, "c": c, "e": e, "r": r + 4.0, "w": 1.6})


## A lick of fire: a soft glowing puff with a few hard embers in it
func _flame(at: Vector3, go: Vector3, life: float, lift := -1.5) -> void:
	var hot := _rng.randf()
	_view.fx.spark(at, go, life, _rng.randf_range(0.5, 0.9), Color(1.0, 0.25 + 0.4 * hot, 0.06, 0.55), 1, lift, 0.6)
	if _rng.randf() < 0.6:
		_view.fx.spark(at, go * 1.15, life, _rng.randf_range(0.07, 0.15), Color(1.0, 0.6 + 0.3 * hot, 0.2), 0, lift, 0.4)


## Any other picture of the game, standing there
func _thing(key: String, pic: String, at: Vector2, up: float, h: float) -> void:
	var b: Dictionary = _bodies.get(key, {})
	if b.is_empty() or not is_instance_valid(b.node):
		b = {"node": _view._stand(pic, _view._home)}
		_bodies[key] = b
	b["seen"] = _tick
	var t: Vector2 = Art.tex(pic).get_size()
	b.node.scale = Vector3(h * t.x / t.y, h, 1)
	b.node.position = Vector3(at.x, up, at.y)


# ---- what happens at once ----

func event(e: Dictionary, own: bool, near: float) -> void:
	var fx: Node3D = _view.fx
	var at: Vector2 = e.get("at", Vector2.ZERO)
	if not _view.here_too(at):
		return
	var id: String = e.get("id", "")
	var c := color(id)
	if e.get("what", "") == "use":
		if id == "grab":
			_show("grab", at, at + Vector2(0.01, -0.5), 1.4, "rise")
		if id != "":
			fx.ring(at, 1.4, 0.22, c)
			_view.flash(at, 1.2, c, 2.5, 5.0, 0.2)
		return
	if e.get("what", "") == "give":
		_gift(e, id, own)
		return
	if e.get("what", "") != "fx":
		return
	var from: Vector2 = e.get("from", at)
	var r: float = e.get("r", 1.5)
	var dir := Vector2.from_angle(e.get("dir", 0.0))
	match id:
		"cold":
			fx.ring(at, r * 1.15, 0.45, c)
			fx.play(at, r, _rng.randf() * TAU, 0.06, 1.8, {"shape": 16, "r": r * 0.9, "col": c})
			for i in 9:
				var a := TAU * i / 9.0 + _rng.randf() * 0.3
				var o := Vector2.from_angle(a) * r * _rng.randf_range(0.45, 0.85)
				fx.cut(13, Vector3(at.x + o.x * 0.8, 0, at.y + o.y * 0.8), Vector3(at.x + o.x, _rng.randf_range(0.7, 1.5), at.y + o.y), 0.36, 0.7, c)
			fx.burst(at, 0.6, 18, 5.0, 0.7, 0.13, Color.WHITE, 2, 5.0)
			_hit_light(at, c, near, 0.15)
			Audio.cue("frost", at)
		"zap", "bolt", "jump", "family":
			for to: Vector2 in e.get("pts", [e.get("to", at)]):
				var a := from if id != "jump" and id != "zap" else at
				if id == "zap":
					fx.cut(13, Vector3(to.x + _rng.randf_range(-1, 1), 8.0, to.y), Vector3(to.x, 0.2, to.y), 0.8, 0.22, c)
					fx.cut(12, Vector3(to.x + _rng.randf_range(-1, 1), 8.0, to.y), Vector3(to.x, 0.2, to.y), 0.24, 0.16, Color.WHITE)
					fx.burst(to, 0.6, 10, 5.0, 0.35, 0.10, Color.WHITE, 2)
				elif id == "bolt":
					fx.cut(12, Vector3(a.x, 0.8, a.y), Vector3(to.x, 1.0, to.y), 0.16, 0.12, Color(1.0, 0.9, 0.6))
					fx.burst(to, 1.0, 4, 4.0, 0.25, 0.08, Color(1.0, 0.8, 0.4), 2)
				else:
					fx.cut(13, Vector3(a.x, 1.0, a.y), Vector3(to.x, 1.0, to.y), 0.3, 0.3, Color(1.0, 0.85, 0.4))
			_hit_light(at, c, near, 0.1 if id != "bolt" else 0.0)
			Audio.cue("tower" if id == "bolt" else "chain", at)
		"push", "quake":
			fx.ring(at if id == "quake" else from, r * 1.3, 0.35, c)
			fx.ring(at if id == "quake" else from, r * 0.8, 0.25, Color.WHITE)
			fx.play(at, r, _rng.randf() * TAU, 0.06, 1.6, {"shape": 16, "r": r, "col": c.darkened(0.3)})
			fx.dust(at, 14, 1.6)
			_hit_light(at, c, near, 0.45)
			Audio.cue("slam", at)
		"twin":
			_show("twin", from, from.lerp(at, 0.6), 0.8, "rush")
			fx.play(at, 2.2, dir.angle(), 0.5, 0.35, {"shape": 6, "r": 2.0, "half_a": 1.3, "col": c}, 0.0)
			Audio.cue("swing", at)
		"take":
			fx.ring(at, 2.4, 0.5, c)
			fx.glow(0, Vector3(at.x, 2.5, at.y), 1.4, 5.0, c)
			for i in 12:
				fx.spark(Vector3(at.x, 1.6, at.y), Vector3(_rng.randf_range(-2, 2), _rng.randf_range(1, 4), _rng.randf_range(-1, 1)), 1.2, 0.26, Color(1.0, 0.98, 0.9), 4, 4.0, 1.0)
			if own:
				_view.overlay.word("HOSTILE TAKEOVER", c, 1.0)
			Audio.cue("ult_ready", at)
		"fork":
			_show("fork", at - dir * 4.5, at - dir * 1.3, 1.1, "rush")
			fx.dust(at, 8, 1.2)
		"poke":
			for i in 3:
				var q := Vector3(at.x - dir.x * 1.5, 1.0 + i * 0.15, at.y - dir.y * 1.5 + 0.1)
				fx.cut(12, q, q + Vector3(dir.x * 1.8, 0, dir.y * 1.8), 0.12, 0.2, Color(0.95, 0.95, 1.0))
			fx.burst(at, 1.0, 6, 4.0, 0.3, 0.1, c, 2)
			Audio.cue("hit", at)
		"bee":
			for i in 7:
				var a := _rng.randf() * TAU
				fx.spark(Vector3(at.x + cos(a), 1.0 + _rng.randf(), at.y + sin(a)), Vector3(-cos(a) * 4.0, 0, -sin(a) * 4.0), 0.35, 0.17, Color(1.0, 0.8, 0.1) if i % 2 == 0 else Color(0.08, 0.06, 0.02), 0)
			fx.burst(at, 1.1, 3, 3.0, 0.2, 0.07, c, 2)
			if not _showing("bee"):
				_show("bee", from, from.lerp(at, 0.45), 1.6, "hover")
		"dog":
			_show("dog", at + (from - at).normalized() * 3.0, at + (from - at).normalized() * 0.9, 1.3, "rush")
			fx.ring(at, 1.2, 0.3, c)
			Audio.cue("foe_swing", at)
		"canary":
			for i in 6:
				var a := TAU * i / 6.0
				fx.spark(Vector3(at.x + cos(a) * 0.8, 2.2, at.y + sin(a) * 0.4), Vector3(0, 0.7, 0), 1.0, 0.16, c, 3)
			_show("canary", at, at, 1.6, "hover", 0.0, 1.0)
			fx.ring(at, 1.5, 0.4, c)
			Audio.cue("lock", at)
		"slag":
			fx.burst(at, 1.6, 22, 3.5, 0.9, 0.26, Color(1.0, 0.5, 0.08), 0, 12.0)
			fx.cut(13, Vector3(at.x, 4.0, at.y), Vector3(at.x, 0.8, at.y), 0.9, 0.35, Color(1.0, 0.55, 0.12))
			_hit_light(at, c, near, 0.1)
			Audio.cue("spit", at)
		"prison":
			for i in 8:
				var a := TAU * i / 8.0
				var o := Vector2.from_angle(a) * 1.05
				fx.cut(13, Vector3(at.x + o.x, 0, at.y + o.y * 0.8), Vector3(at.x + o.x * 0.35, 2.7, at.y + o.y * 0.3), 0.55, e.get("t", 1.6), Color(c, 0.75))
				fx.cut(12, Vector3(at.x + o.x, 0, at.y + o.y * 0.8), Vector3(at.x + o.x * 0.35, 2.7, at.y + o.y * 0.3), 0.18, e.get("t", 1.6), Color.WHITE)
			_hit_light(at, c, near, 0.15)
			Audio.cue("frost", at)
		"shatter", "shard":
			var mid := at if id == "shatter" else from
			for i in 18:
				var way := Vector2.from_angle(_rng.randf() * TAU) if id == "shatter" else dir.rotated(_rng.randf_range(-0.5, 0.5))
				var a := Vector3(mid.x + way.x * 0.6, 1.0, mid.y + way.y * 0.6)
				fx.cut(12, a, a + Vector3(way.x, _rng.randf_range(-0.1, 0.25), way.y) * r * _rng.randf_range(0.5, 0.95), 0.2, 0.26, c.lerp(Color.WHITE, _rng.randf()), _rng.randf() * 0.06)
			fx.burst(mid, 1.0, 22, 8.0, 0.5, 0.14, c, 2, 8.0, Vector2.ZERO if id == "shatter" else dir)
			_hit_light(mid, c, near, 0.2)
			Audio.cue("clang", mid, 1.7)
		"lance":
			fx.cut(13, Vector3(at.x, 0, at.y), Vector3(at.x + 0.2, 4.2, at.y), 1.5, 0.7, Color(c, 0.8))
			fx.cut(12, Vector3(at.x, 0, at.y + 0.05), Vector3(at.x + 0.2, 4.2, at.y + 0.05), 0.6, 0.8, Color.WHITE)
			for s: float in [-0.8, 0.8]:
				fx.cut(13, Vector3(at.x + s * 0.4, 0, at.y), Vector3(at.x + s * 1.3, 1.9, at.y), 0.6, 0.6, c)
			fx.burst(at, 0.3, 14, 6.0, 0.6, 0.13, c, 2, 12.0)
			_hit_light(at, c, near, 0.35)
			Audio.cue("lance", at)
		"tract", "hook":
			fx.cut(15, Vector3(from.x, 1.0, from.y), Vector3(at.x, 1.0, at.y), 0.4, 0.4, Color(0.8, 0.8, 0.85))
			fx.burst(at, 1.0, 8, 4.0, 0.3, 0.1, c, 2)
			Audio.cue("chain", at)
		"hens":
			for i in 26:
				var a := _rng.randf() * TAU
				fx.spark(Vector3(at.x, 0.6, at.y), Vector3(cos(a) * r * 1.3, _rng.randf_range(2.0, 5.0), sin(a) * r * 1.3), _rng.randf_range(0.8, 1.5), _rng.randf_range(0.16, 0.34), [Color.WHITE, Color(0.95, 0.85, 0.7), Color(0.85, 0.4, 0.2)][i % 3], 4 if i % 2 == 0 else 0, 5.0, 1.5)
			fx.ring(at, r, 0.35, c)
			for i in 4:
				_show("hens", at, at + Vector2.from_angle(TAU * i / 4.0 + 0.5) * r * 0.8, 1.6, "rush", i * 0.05)
			Audio.cue("roll", at)
		"miss":
			fx.burst(at, 1.4, 8, 2.5, 0.8, 0.2, Color.WHITE, 4, 3.0)
		"silo":
			for i in 40:
				var q := at + Vector2.from_angle(_rng.randf() * TAU) * r * sqrt(_rng.randf())
				fx.spark(Vector3(q.x, 5.0 + _rng.randf() * 2.0, q.y), Vector3(0, -8.0, 0), 0.75, _rng.randf_range(0.14, 0.26), Color(1.0, _rng.randf_range(0.7, 0.85), 0.3), 0, 4.0)
			fx.decal(at, Vector2(r * 2.0, r * 1.6), Color(1.0, 0.75, 0.3, 0.6), 1)
			fx.play(at, r, 0.0, 0.06, 2.2, {"shape": 12, "r": r * 0.9, "col": c})
			fx.dust(at, 16, 2.0, Color(0.5, 0.38, 0.18, 0.35))
			_hit_light(at, c, near, 0.35)
			Audio.cue("slam", at)
		"reaper":
			fx.play(at, r, _rng.randf() * TAU, 0.6, 0.5, {"shape": 6, "r": r * 0.9, "half_a": 2.6, "col": c, "style": 1})
			fx.play(at, r, _rng.randf() * TAU, 0.6, 0.4, {"shape": 6, "r": r * 0.6, "half_a": 2.2, "col": Color.WHITE, "style": 1})
			_show("reaper", at, at + Vector2(0, -0.4), 1.1, "")
			for i in 14:
				var a := _rng.randf() * TAU
				fx.spark(Vector3(at.x + cos(a) * r * 0.6, 0.2, at.y + sin(a) * r * 0.6), Vector3(0, 3.0, 0), 1.0, 0.9, Color(0.05, 0.09, 0.07, 0.6), 1)
			_hit_light(at, c, near, 0.4)
			Audio.cue("finisher", at)
		"rock":
			for i in 4:
				var q := from + dir * (1.6 + 1.7 * i)
				for m in 3:
					var o := Vector2(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.3, 0.3))
					fx.cut(14, Vector3(q.x + o.x * 0.6, -0.1, q.y + o.y), Vector3(q.x + o.x * 1.4, _rng.randf_range(0.7, 1.5), q.y + o.y), 0.7, 0.7, Color(0.42, 0.35, 0.28), i * 0.07)
				fx.dust(q, 5, 1.4)
				fx.burst(q, 0.4, 7, 5.0, 0.7, 0.3, Color(0.5, 0.42, 0.33), 0, 13.0, dir)
			_view.shake(0.3 * near)
			Audio.cue("stomp", at)
		"pick":
			var q := Vector3(from.x + dir.x * 0.6, 1.1, from.y + dir.y * 0.6)
			fx.cut(11, q, q + Vector3(dir.x, 0, dir.y) * r, 0.7, 0.35, c)
			fx.cut(12, q, q + Vector3(dir.x, 0, dir.y) * r, 0.22, 0.3, Color.WHITE)
			fx.burst(from + dir * r, 1.0, 8, 4.0, 0.4, 0.12, c, 2)
			Audio.cue("swing", from)
		"fist":
			fx.play(at, r, 0.0, 0.07, DeckFx.T.fist.wait, {"shape": 14, "r": r, "col": c})
			_show("fist", at, at + Vector2(0, 0.2), DeckFx.T.fist.wait / 0.42, "drop")
			Audio.cue("harden_warn", at)
		"fist_land", "pound", "cave_hit":
			var big := r if id != "cave_hit" else 1.0
			c = SCHOOL.Earth
			fx.ring(at, big * 1.4, 0.45, c)
			fx.play(at, big + 0.6, _rng.randf() * TAU, 0.06, 2.4, {"shape": 16, "r": big, "col": c.darkened(0.2)})
			fx.burst(at, 0.4, int(6 + big * 7), 4.0 + big, 0.8, 0.28, Color(0.5, 0.42, 0.33), 0, 13.0)
			fx.dust(at, int(3 + big * 5), 1.6)
			_view.shake((0.9 if id == "fist_land" else 0.35 if id == "pound" else 0.08) * near)
			if id == "fist_land":
				_view.hitstop(0.05 * near)
			if id != "cave_hit":
				_hit_light(at, c, near, 0.0)
			Audio.cue("stomp" if id == "cave_hit" else "slam", at)
		"actgod_hit":
			fx.cut(13, Vector3(at.x + _rng.randf_range(-2, 2), 8.0, at.y), Vector3(at.x, 0.1, at.y), 0.9, 0.2, SCHOOL.Storm)
			fx.cut(12, Vector3(at.x + _rng.randf_range(-2, 2), 8.0, at.y), Vector3(at.x, 0.1, at.y), 0.28, 0.14, Color.WHITE)
			fx.ring(at, 1.8, 0.25, SCHOOL.Storm)
			fx.burst(at, 0.4, 9, 5.0, 0.4, 0.12, Color.WHITE, 2)
			_hit_light(at, SCHOOL.Storm, near, 0.12)
			Audio.cue("zap", at)
		"wyrm":
			fx.play(at, r, 0.0, 0.07, DeckFx.T.wyrm.wait, {"shape": 14, "r": r, "col": c})
			_show("wyrm", at, at + Vector2(0.01, 0.0), 1.3, "rise", DeckFx.T.wyrm.wait * 0.5)
			fx.dust(at, 18, 2.0)
			fx.burst(at, 0.2, 24, 8.0, 0.9, 0.26, Color(0.45, 0.38, 0.3), 0, 14.0)
			_view.shake(0.7 * near)
			_hit_light(at, c, near, 0.0)
			Audio.cue("roar", at, 1.4)
		"stop":
			fx.burst(at, 1.0, 8, 3.0, 0.4, 0.1, SCHOOL.Ward, 2)
			fx.ring(at, 0.7, 0.2, SCHOOL.Ward)
			Audio.cue("clang", at, 1.4)


func _hit_light(at: Vector2, c: Color, near: float, shake: float) -> void:
	_view.flash(at, 1.6, c, 6.0, 9.0, 0.3)
	if shake > 0.0:
		_view.shake(shake * near)


## Health, a shield, mana or plates reach their players
func _gift(e: Dictionary, id: String, _own: bool) -> void:
	var fx: Node3D = _view.fx
	for pid: int in e.get("for", []):
		var v: RefCounted = _view.fighters.get(pid)
		if v == null or v.down:
			continue
		if float(e.get("hp", 0.0)) >= 5.0:
			fx.ring(v.at, 1.5, 0.5, SCHOOL.Life)
			fx.cut(13, Vector3(v.at.x, 0.0, v.at.y), Vector3(v.at.x, 4.5, v.at.y), 1.1, 0.45, Color(SCHOOL.Life, 0.7))
			for i in 14:
				fx.spark(Vector3(v.at.x + _rng.randf_range(-0.6, 0.6), 0.3, v.at.y + _rng.randf_range(-0.3, 0.3)), Vector3(0, _rng.randf_range(1.0, 2.2), 0), 0.9, 0.16, SCHOOL.Life, 3)
			Audio.cue("heal", v.at)
		if e.has("shield") or e.has("guard"):
			var c: Color = SCHOOL.Ward if e.has("shield") else SCHOOL.Earth
			fx.ring(v.at, 1.6, 0.4, c)
			fx.burst(v.at, 1.0, 12, 3.0, 0.5, 0.12, c, 2, 2.0)
			if e.has("shield"):
				_view.moves.six._shield(pid, float(e.get("t", 4.0)))
			Audio.cue("ward", v.at)
		if float(e.get("mana", 0.0)) >= 3.0:
			fx.spark(Vector3(v.at.x, 1.4, v.at.y), Vector3(0, 1.4, 0), 0.7, 0.2, Color(0.45, 0.65, 1.0), 3)
		if float(e.get("safe", 0.0)) > 0.0:
			fx.ring(v.at, 1.2, 0.3, Color.WHITE)


## Plates of Living armour turn round whoever wears them. Called for every fighter, every frame
func fighter(v: RefCounted, net: Dictionary) -> void:
	var fx: Node3D = _view.fx
	var n := int(net.get("plates", 0))
	for i in n:
		var a: float = fx.now * 2.4 + TAU * i / maxi(1, n)
		var p := Vector3(v.at.x + cos(a) * 0.95, 1.1, v.at.y + sin(a) * 0.6)
		fx.line(12, p + Vector3(0, -0.4, 0), p + Vector3(0, 0.45, 0), 0.55, SCHOOL.Earth, 0.25)
		fx.line(12, p + Vector3(0, -0.3, 0.02), p + Vector3(0, 0.35, 0.02), 0.2, Color(1.0, 0.92, 0.7), 0.25)
