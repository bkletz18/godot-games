extends RefCounted
## Building blocks for the 3D buildings (model_shapes.gd uses them): boxes, tanks, pipes, railings, stairs, lamps.
## Sizes are in "picture metres": heights are drawn UP times taller, because the camera looks down 50 degrees and the cards of people are stretched for the same reason.
## The camera never turns, so anything that faces away from it is thrown out at the end and round things carry their shine in the picture.
## Everything lands in two surfaces: solid parts (model.gdshader) and glows (model_glow.gdshader).
## Vertex data: UV = texels on the face, UV2 = the face's size in texels (0 = no edges drawn), COLOR = lamp light baked in, a = how open the spot is,
## CUSTOM0 = the tile's place in the atlas (x, y, w, h), CUSTOM1 = pivot and what moves (MOVE_*, plus speed as the fraction).

const UP := 1.4
const TEXEL := 32.0                   # texels a metre
const DEEP := 0.45                    # walls go this far into the ground, for slopes
const STILL := 0
const TURN := 1                       # turns about the upright axis
const ROLL := 2                       # turns about the axis towards the front (after the building's own turn)
const SCROLL := 3                     # its picture slides along u
const AIM := 4                        # turns with i_aim: a gun
const RISE := 5                       # its picture slides along v: a drill's thread
const FLICK := 6                      # flutters: flames
const BOB := 7                        # goes up and down a little
const WAVE := 8                       # a flag: ripples further out from its pole, and leans over with damage. Pivot = the foot of the pole
const SWING := 9                      # hangs from the pivot and swings in the wind
const SAG := 10                       # sinks and leans once damage passes `speed` / 8: cloth and tents
const KICK := 11                      # slides by i_aim times the pivot, which holds a direction here: a gun that recoils

const CRESTED := ["plateroof", "roofrib"]      # a roof of these gets points along its edges by itself ("bare": it does not)

var tiles := {}
var at := Transform3D()               # where the next pieces go, in picture metres
var move := STILL
var speed := 0.0                      # turns or texture lengths a second, under 8
var pivot := Vector3.ZERO
var seg := 1.3                        # faces longer than this are cut up so the baked light has something to sit on
var lamps: Array[Dictionary] = []     # {"at","color","power","range"}: baked into the vertices
var smoke: Array[Dictionary] = []
var whole := false                    # keep the sides that face away: for somebody who turns round
var turn := 0.0                       # the whole building's own turn, radians

var pos := PackedVector3Array()
var nrm := PackedVector3Array()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var rect := PackedFloat32Array()
var mov := PackedFloat32Array()
var g_pos := PackedVector3Array()
var g_uv := PackedVector2Array()
var g_col := PackedColorArray()
var g_kind := PackedFloat32Array()
var _solid: Array = []                # boxes that take light away: [inverse transform, half size]


func _init(turned: float = 0.0) -> void:
	turn = turned
	at = Transform3D(Basis(Vector3.UP, turned), Vector3.ZERO)


## The same place, moved and turned: k.at = k.on(Vector3(1, 0, 2), 0.3)
func on(p: Vector3, yaw: float = 0.0) -> Transform3D:
	return at * Transform3D(Basis(Vector3.UP, yaw), p)


func stretch(p: Vector3) -> Vector3:
	return Vector3(p.x, p.y * UP, p.z)


# ---------------------------------------------------------------- faces

func _tri(a: Array, b: Array, c: Array, tile: String, size: Vector2) -> void:
	var t: Array = tiles[tile]
	var pv := stretch(at.basis * pivot if move == KICK else at * pivot)
	for v: Array in [a, b, c]:
		pos.append(v[0])
		nrm.append(v[1])
		uv.append(v[2])
		uv2.append(size)
		rect.append_array(PackedFloat32Array([t[0], t[1], t[2], t[3]]))
		mov.append_array(PackedFloat32Array([pv.x, pv.y, pv.z, move + clampf(speed / 8.0, 0.0, 0.99)]))


## One flat face, corners clockwise from the top left as you look at it. w, h in texels; fit = the tile once over the whole face.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tile: String, fit: bool = false, edges: bool = true, off: Vector2 = Vector2.ZERO) -> void:
	var wide := maxf(a.distance_to(b), d.distance_to(c))
	var high := maxf(a.distance_to(d), b.distance_to(c))
	var t: Array = tiles[tile]
	var w: float = t[2] if fit else wide * TEXEL
	var h: float = t[3] if fit else high * TEXEL
	var nx := maxi(1, roundi(wide / seg)) if move == STILL or move == WAVE else 1
	var ny := maxi(1, roundi(high / seg)) if move == STILL or move == WAVE else 1
	var p := [stretch(at * a), stretch(at * b), stretch(at * c), stretch(at * d)]
	var n: Vector3 = (p[3] - p[0] + p[2] - p[1]).cross(p[1] - p[0] + p[2] - p[3]).normalized()
	var size := Vector2(w, h) if edges else Vector2.ZERO
	for j in ny:
		for i in nx:
			var q := []
			for k: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
				var u := k.x / nx
				var v := k.y / ny
				var at_p: Vector3 = (p[0] as Vector3).lerp(p[1], u).lerp((p[3] as Vector3).lerp(p[2], u), v)
				q.append([at_p, n, Vector2(u * w, v * h) + off])
			_tri(q[0], q[1], q[2], tile, size)
			_tri(q[0], q[2], q[3], tile, size)


## Seen from both sides: railings, ladders, lattice
func both(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tile: String, fit: bool = false) -> void:
	quad(a, b, c, d, tile, fit, false)
	quad(b, a, d, c, tile, fit, false)


func tri(a: Vector3, b: Vector3, c: Vector3, tile: String) -> void:
	var p := [stretch(at * a), stretch(at * b), stretch(at * c)]
	var n: Vector3 = (p[2] - p[0]).cross(p[1] - p[0]).normalized()
	var x := (b - a).normalized() if absf((b - a).normalized().y) < 0.3 else (c - b).normalized()
	var o := []
	for i in 3:
		var v: Vector3 = [a, b, c][i]
		o.append([p[i], n, Vector2((v - a).dot(x), -v.y) * TEXEL])
	_tri(o[0], o[1], o[2], tile, Vector2.ZERO)


# ---------------------------------------------------------------- solids

## A box standing on p. o: "front", "left", "right", "back": other tiles; "fit": the front once over the face, "fits": all sides so; "in": how much each side leans in at the top (x, z);
## "low": show its underside; "noshade": casts no baked shade; "smooth": no light and dark lines along the edges
func box(p: Vector3, s: Vector3, side: String, top: String = "", o: Dictionary = {}) -> void:
	var lean: Vector2 = o.get("in", Vector2.ZERO)
	var h := s * 0.5
	var y0 := p.y
	var y1 := p.y + s.y
	var deep := DEEP if absf((at * p).y) < 0.01 and move == STILL else 0.0
	var b := [Vector3(p.x - h.x, y0, p.z - h.z), Vector3(p.x + h.x, y0, p.z - h.z), Vector3(p.x + h.x, y0, p.z + h.z), Vector3(p.x - h.x, y0, p.z + h.z)]
	var t := [Vector3(p.x - h.x + lean.x, y1, p.z - h.z + lean.y), Vector3(p.x + h.x - lean.x, y1, p.z - h.z + lean.y), Vector3(p.x + h.x - lean.x, y1, p.z + h.z - lean.y), Vector3(p.x - h.x + lean.x, y1, p.z + h.z - lean.y)]
	var fit: bool = o.get("fits", false)
	var sides := {"front": [t[3], t[2], b[2], b[3]], "left": [t[0], t[3], b[3], b[0]], "right": [t[2], t[1], b[1], b[2]], "back": [t[1], t[0], b[0], b[1]]}
	for k: String in sides:
		var q: Array = sides[k]
		var tile: String = o.get(k, side)
		if tile != "":
			quad(q[0], q[1], q[2], q[3], tile, fit or (k == "front" and o.get("fit", false)) or (o.has(k) and k != "front" and o.get("fit", false)), not o.has("smooth"))
		if deep > 0.0:                    # the foot in the ground
			quad(q[3], q[2], q[2] - Vector3(0, deep, 0), q[3] - Vector3(0, deep, 0), "dark", false, false)
	if top != "":
		quad(t[0], t[1], t[2], t[3], top, o.get("fit_top", false))
	if o.get("low", false):
		quad(b[3], b[2], b[1], b[0], "dark", false, false)
	if top in CRESTED and move == STILL and not o.has("bare") and minf(s.x, s.z) - lean.x * 2.0 > 0.7:
		crest(Vector3(p.x, y1, p.z), Vector2(h.x - lean.x, h.z - lean.y))
	if not o.has("noshade") and move == STILL:
		block(Vector3(p.x, y0 + s.y * 0.5, p.z), Vector3(h.x - lean.x * 0.5, h.y, h.z - lean.y * 0.5))


## A pointed bit of iron with four sides
func spike(p: Vector3, r: float, h: float, tile: String = "steelflat", lean: Vector3 = Vector3.ZERO) -> void:
	var tip := p + Vector3(0, h, 0) + lean
	var q := [p + Vector3(0, 0, r), p + Vector3(r, 0, 0), p + Vector3(0, 0, -r), p + Vector3(-r, 0, 0)]
	for i in 4:
		tri(tip, q[(i + 1) % 4], q[i], tile)


## What crowns the corner of a roof, a pillar or a tower: a foot, a ball of gold and a long point
func finial(p: Vector3, big: float = 1.0) -> void:
	can(p, 0.075 * big, 0.09 * big, "steelflat", "", 6, 0.045 * big)
	dome(p + Vector3(0, 0.09 * big, 0), 0.075 * big, 0.10 * big, "piperust", 6, 2)
	spike(p + Vector3(0, 0.15 * big, 0), 0.055 * big, 0.42 * big)


## The edge of a flat roof: a moulding, a row of points and a finial at every corner. p = the middle of the roof, h = half its size
func crest(p: Vector3, h: Vector2) -> void:
	for z: float in [-1.0, 1.0]:
		box(Vector3(p.x, p.y - 0.09, p.z + z * h.y), Vector3(h.x * 2.0 + 0.10, 0.13, 0.10), "platefine", "steelflat", {"noshade": 1, "low": true})
	for x: float in [-1.0, 1.0]:
		box(Vector3(p.x + x * h.x, p.y - 0.09, p.z), Vector3(0.10, 0.13, h.y * 2.0), "platefine", "steelflat", {"noshade": 1, "low": true})
	for side in 4:
		var along := Vector3(1, 0, 0) if side < 2 else Vector3(0, 0, 1)
		var half := h.x if side < 2 else h.y
		var edge := Vector3(0, 0.04, (h.y if side == 0 else -h.y)) if side < 2 else Vector3((h.x if side == 2 else -h.x), 0.04, 0)
		var many := maxi(2, roundi(half * 2.0 / 0.21))
		for i in range(1, many):
			spike(p + edge + along * lerpf(-half, half, float(i) / many), 0.032, 0.17 if i % 2 else 0.11)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			finial(p + Vector3(x * h.x, 0.03, z * h.y), 0.8)


## A steep roof over a rectangle, its ridge running along x (or along z), with the walls under its two ends
func gable(p: Vector3, s: Vector3, roof: String, end: String, along_z := false, over := 0.10) -> void:
	var keep := at
	at = on(p, -PI * 0.5 if along_z else 0.0)
	var x := (s.z if along_z else s.x) * 0.5
	var z := (s.x if along_z else s.z) * 0.5
	var drop := Vector3(0, over * s.y / z, over)
	var up := Vector3(0, s.y, 0)
	quad(Vector3(-x - over, 0, 0) + up, Vector3(x + over, 0, 0) + up, Vector3(x + over, 0, z) + Vector3(0, -drop.y, over), Vector3(-x - over, 0, z) + Vector3(0, -drop.y, over), roof)
	quad(Vector3(x + over, 0, 0) + up, Vector3(-x - over, 0, 0) + up, Vector3(-x - over, 0, -z) - drop, Vector3(x + over, 0, -z) - drop, roof)
	for e: float in [-1.0, 1.0]:
		var a := Vector3(e * x, 0, z)
		var b := Vector3(e * x, 0, -z)
		if e > 0.0:
			tri(Vector3(x, s.y, 0), b, a, end)
		else:
			tri(Vector3(-x, s.y, 0), a, b, end)
		var o := Vector3(e * over * 1.05, 0.02, 0)
		bar(a + o + Vector3(0, -drop.y, over), Vector3(e * x, s.y, 0) + o, 0.075, "steelflat")
		bar(b + o - drop, Vector3(e * x, s.y, 0) + o, 0.075, "steelflat")
		finial(Vector3(e * (x + over), s.y - 0.02, 0), 0.9)
	var many := maxi(2, roundi(x * 2.0 / 0.2))
	for i in range(1, many):
		spike(Vector3(lerpf(-x, x, float(i) / many), s.y - 0.01, 0), 0.03, 0.15)
	block(Vector3(0, s.y * 0.3, 0), Vector3(x, s.y * 0.3, z * 0.6))
	at = keep


## A pillar that leans against a wall in steps, with a point on it. p = its foot, dir = away from the wall
func buttress(p: Vector3, dir: Vector3, h: float, wide: float = 0.2) -> void:
	var keep := at
	at = on(p, atan2(dir.x, dir.z))
	box(Vector3(0, 0, 0.16), Vector3(wide * 1.25, h * 0.45, 0.34), "platefine", "steelflat", {"noshade": 1, "back": ""})
	box(Vector3(0, h * 0.45, 0.10), Vector3(wide, h * 0.55, 0.22), "platefine", "steelflat", {"noshade": 1, "back": ""})
	at = keep
	at = on(p + dir * 0.10 + Vector3(0, h, 0))
	finial(Vector3.ZERO, 0.85)
	at = keep


## Something here that keeps light away
func block(mid: Vector3, half: Vector3) -> void:
	if half.x * half.z > 0.004:
		_solid.append([(at * Transform3D(Basis(), mid)).affine_inverse(), half])


## A shipping container: ribs, a frame, corner posts, doors at the front
func container(p: Vector3, s: Vector3, yaw: float, side: String, o: Dictionary = {}) -> void:
	var keep := at
	at = on(p, yaw)
	box(Vector3.ZERO, s, side, o.get("top", "roofrib"), o)
	var e := 0.035
	for x: float in [-1.0, 1.0]:           # posts at the two front corners and the lip of the roof
		box(Vector3(x * (s.x * 0.5 - 0.02), 0, s.z * 0.5 - 0.02), Vector3(0.1, s.y + 0.03, 0.1), "beam", "steelflat", {"noshade": 1, "back": ""})
	quad(Vector3(-s.x * 0.5, s.y + e, s.z * 0.5 + 0.03), Vector3(s.x * 0.5, s.y + e, s.z * 0.5 + 0.03), Vector3(s.x * 0.5, s.y - 0.07, s.z * 0.5 + 0.03), Vector3(-s.x * 0.5, s.y - 0.07, s.z * 0.5 + 0.03), "platefine")
	quad(Vector3(-s.x * 0.5 - 0.03, s.y + e, -s.z * 0.5), Vector3(-s.x * 0.5 - 0.03, s.y + e, s.z * 0.5), Vector3(-s.x * 0.5 - 0.03, s.y - 0.07, s.z * 0.5), Vector3(-s.x * 0.5 - 0.03, s.y - 0.07, -s.z * 0.5), "platefine")
	at = keep


## Upright and round, on p. The tile goes once across the side you see, "rows" metres high each time it repeats (0 = once).
func can(p: Vector3, r: float, h: float, tile: String, top: String = "", n: int = 10, r2: float = -1.0, rows: float = 0.0) -> void:
	r2 = r if r2 < 0.0 else r2
	var t: Array = tiles[tile]
	var high: float = t[3] if rows <= 0.0 else h / rows * t[3]
	var deep := DEEP if absf((at * p).y) < 0.01 and move == STILL else 0.0
	var ny := maxi(1, roundi(h / 1.6)) if move == STILL else 1
	var ring := []
	for i in n + 1:
		var a := TAU * i / n
		ring.append(Vector3(sin(a), 0, cos(a)))
	for i in n:
		for j in ny:
			var q := []
			for k: Vector2 in [Vector2(i, 1), Vector2(i + 1, 1), Vector2(i + 1, 0), Vector2(i, 0)]:
				var d: Vector3 = ring[int(k.x)]
				var v := (j + k.y) / ny
				var world := at.basis * d
				var rad := lerpf(r, r2, v)
				var low := deep if j == 0 and k.y == 0.0 else 0.0
				q.append([stretch(at * (p + d * rad + Vector3(0, h * v - low, 0))), Vector3(world.x, (r - r2) / maxf(h * UP, 0.01), world.z).normalized(), Vector2(clampf(world.x * 0.5 + 0.5, 0.02, 0.98) * t[2], (1.0 - v) * (high - 0.02))])
			_tri(q[0], q[1], q[2], tile, Vector2.ZERO)
			_tri(q[0], q[2], q[3], tile, Vector2.ZERO)
	if top != "":
		disc(p + Vector3(0, h, 0), r2, top, n)
	if move == STILL:
		block(p + Vector3(0, h * 0.5, 0), Vector3(r * 0.75, h * 0.5, r * 0.75))


func disc(p: Vector3, r: float, tile: String, n: int = 10, fit: bool = false) -> void:
	var t: Array = tiles[tile]
	var c := [stretch(at * p), Vector3.UP, Vector2(t[2], t[3]) * 0.5]
	for i in n:
		var o := []
		for j in 2:
			var a := TAU * (i + j) / n
			var d := Vector3(sin(a), 0, cos(a))
			o.append([stretch(at * (p + d * r)), Vector3.UP, Vector2(t[2], t[3]) * 0.5 + Vector2(d.x, d.z) * (Vector2(t[2], t[3]) * 0.49 if fit else Vector2.ONE * r * TEXEL)])
		_tri(c, o[1], o[0], tile, Vector2.ZERO)


## A rounded lid on a tank
func dome(p: Vector3, r: float, h: float, tile: String, n: int = 10, rings: int = 2) -> void:
	var t: Array = tiles[tile]
	var pt := func(i: int, j: int) -> Array:
		var a := TAU * i / n
		var b := PI * 0.5 * j / rings
		var d := at.basis * Vector3(sin(a), 0, cos(a))
		var nn := Vector3(d.x * cos(b), sin(b), d.z * cos(b))
		return [stretch(at * (p + Vector3(sin(a) * cos(b) * r, sin(b) * h, cos(a) * cos(b) * r))), nn, Vector2(clampf(d.x * cos(b) * 0.5 + 0.5, 0.02, 0.98) * t[2], (1.0 - float(j) / rings) * (t[3] - 0.02))]
	for j in rings:
		for i in n:
			if j < rings - 1:                 # the last ring ends in a point
				_tri(pt.call(i, j + 1), pt.call(i + 1, j + 1), pt.call(i + 1, j), tile, Vector2.ZERO)
			_tri(pt.call(i, j + 1), pt.call(i + 1, j), pt.call(i, j), tile, Vector2.ZERO)


## A pipe through all these points. Shine as on every round thing.
func pipe(points: Array, r: float, tile: String = "pipe", n: int = 5) -> void:
	var t: Array = tiles[tile]
	var look := Vector3(0, 0.64, 0.77)
	for i in points.size() - 1:
		var a: Vector3 = at * (points[i] as Vector3)
		var b: Vector3 = at * (points[i + 1] as Vector3)
		var d := (b - a).normalized()
		if i > 0:
			a -= d * r * 0.7
		if i < points.size() - 2:
			b += d * r * 0.7
		var across := d.cross(look)
		across = across.normalized() if across.length() > 0.05 else Vector3.RIGHT
		if across.x < 0.0 or (absf(across.x) < 0.01 and across.y > 0.0):
			across = -across
		var out := across.cross(d).normalized()
		if out.dot(look) < 0.0:
			out = -out
		var long := a.distance_to(b) * TEXEL
		for k in n:
			var q := []
			for e: Vector2 in [Vector2(k, 1), Vector2(k + 1, 1), Vector2(k + 1, 0), Vector2(k, 0)]:
				var g := TAU * (e.x + 0.5) / n
				var dir := across * sin(g) + out * cos(g)
				q.append([stretch((b if e.y > 0.5 else a) + dir * r), dir, Vector2(clampf(sin(g) * 0.5 + 0.5, 0.02, 0.98) * t[2], (1.0 - e.y) * long)])
			var face: Vector3 = (q[3][0] - q[0][0]).cross(q[1][0] - q[0][0])
			if face.dot(q[0][1] + q[1][1]) < 0.0:
				q.reverse()
			_tri(q[0], q[1], q[2], tile, Vector2.ZERO)
			_tri(q[0], q[2], q[3], tile, Vector2.ZERO)


## A square bar between two points
func bar(a: Vector3, b: Vector3, w: float, tile: String = "beam") -> void:
	pipe([a, b], w * 0.7, tile, 4)


# ---------------------------------------------------------------- ironwork

func rail(points: Array, tile: String = "rail", h: float = 0.5) -> void:
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var u := Vector3(0, h, 0)
		both(a + u, b + u, b, a, tile)


## Four-sided lattice mast on p, w0 wide at the foot and w1 at the top
func mast(p: Vector3, w0: float, w1: float, h: float, tile: String = "truss", bays: int = 0) -> void:
	bays = maxi(1, roundi(h / ((w0 + w1) * 0.5))) if bays == 0 else bays
	var keep := seg
	seg = 99.0
	for j in bays:
		var a := lerpf(w0, w1, float(j) / bays) * 0.5
		var b := lerpf(w0, w1, float(j + 1) / bays) * 0.5
		var y0 := p + Vector3(0, h * j / bays, 0)
		var y1 := p + Vector3(0, h * (j + 1) / bays, 0)
		for i in 4:
			var g := Basis(Vector3.UP, PI * 0.5 * i)
			both(y1 + g * Vector3(-b, 0, b), y1 + g * Vector3(b, 0, b), y0 + g * Vector3(a, 0, a), y0 + g * Vector3(-a, 0, a), tile, true)
	seg = keep


func ladder(a: Vector3, h: float, dir: Vector3) -> void:
	var x := dir.cross(Vector3.UP).normalized() * 0.2
	var o := dir * 0.09
	quad(a - x + o + Vector3(0, h, 0), a + x + o + Vector3(0, h, 0), a + x + o, a - x + o, "ladder", false, false)


## Steps from a (the foot, middle of the lowest edge) up to b
func stairs(a: Vector3, b: Vector3, w: float, n: int = 7) -> void:
	var run := Vector3(b.x - a.x, 0, b.z - a.z)
	var x := Vector3.UP.cross(-run.normalized()) * w * 0.5
	var keep := seg
	seg = 99.0
	for i in n:
		var p := a + run * (float(i) / n)
		var q := a + run * (float(i + 1) / n)
		var y := a.y + (b.y - a.y) * (i + 1) / n
		p.y = y
		q.y = y
		var d := Vector3(0, (b.y - a.y) / n * 0.55, 0)
		quad(q - x, q + x, p + x, p - x, "platefine", false, false)
		quad(p - x, p + x, p + x - d, p - x - d, "steelflat", false, false)
	for s: float in [-1.0, 1.0]:
		var o := x * s
		both(a + o + Vector3(0, 0.62, 0), b + o + Vector3(0, 0.62, 0), b + o - Vector3(0, 0.1, 0), a + o - Vector3(0, 0.1, 0), "rail")
	seg = keep


# ---------------------------------------------------------------- light

## A small amber lamp: a bulb, a halo, and warm light on whatever is near
func amber(p: Vector3, big: float = 1.0, color: Color = Color(1.0, 0.44, 0.08), tile: String = "amber") -> void:
	var s := 0.09 * big
	box(p - Vector3(0, s * 0.5, 0), Vector3(s, s, s), tile, tile, {"noshade": 1})
	halo(p, 0.4 * big, Color(color, 0.8))
	lamp(p + at.basis.inverse() * Vector3(0, 0.05, 0.12), color, 0.75 * big, 1.7 * big)


## A white floodlight on a wall that faces dir, and its cone down the wall
func flood(p: Vector3, dir: Vector3, long: float = 1.5, wide: float = 0.9, color: Color = Color(0.72, 0.84, 1.0)) -> void:
	var yaw := atan2(dir.x, dir.z)
	var keep := at
	at = on(p, yaw)
	box(Vector3(0, -0.04, 0.05), Vector3(0.34, 0.12, 0.12), "beam", "steelflat", {"noshade": 1})
	quad(Vector3(-0.15, 0.03, 0.118), Vector3(0.15, 0.03, 0.118), Vector3(0.15, -0.06, 0.118), Vector3(-0.15, -0.06, 0.118), "white", true, false)
	cone(Vector3(0, 0.05, 0.05), wide, long, Color(color, 0.62))
	halo(Vector3(0, 0, 0.14), 0.4, Color(color, 0.6))
	lamp(Vector3(0, -0.2, 0.45), color, 0.9, 2.3)
	at = keep


## Light running down a wall: a flat glow in front of it, p = the lamp
func cone(p: Vector3, wide: float, long: float, color: Color) -> void:
	_glow([p + Vector3(-wide * 0.5, 0, 0), p + Vector3(wide * 0.5, 0, 0), p + Vector3(wide * 0.5, -long, 0.03), p + Vector3(-wide * 0.5, -long, 0.03)], color, 1.0)


func halo(p: Vector3, r: float, color: Color) -> void:
	_glow([p, p, p, p], color, 2.0 + r / 10.0)


## The bright outline of a dome of light standing on p: r.x wide, r.y high
func rim(p: Vector3, r: Vector2, color: Color) -> void:
	_glow([p, p, p, p], color, 4.0 + r.x / 10.0)
	for i in 6:                           # its height travels in the whole part of v
		g_uv[g_uv.size() - 6 + i] += Vector2(0, 2.0 * roundf(r.y * 20.0))


## A soft patch of light lying on something flat
func pool(p: Vector3, size: Vector2, color: Color) -> void:
	var x := Vector3(size.x * 0.5, 0, 0)
	var z := Vector3(0, 0, size.y * 0.5)
	_glow([p - x - z, p + x - z, p + x + z, p - x + z], color, 0.0)


func _glow(q: Array, color: Color, kind: float) -> void:
	var t := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for i: int in [0, 1, 2, 0, 2, 3]:
		g_pos.append(stretch(at * (q[i] as Vector3)))
		g_uv.append(t[i])
		g_col.append(color)
		g_kind.append(kind)


func lamp(p: Vector3, color: Color, power: float, reach: float) -> void:
	lamps.append({"at": at * p, "color": color, "power": power, "range": reach})


func puff(p: Vector3, kind: String) -> void:
	smoke.append({"at": stretch(at * p), "kind": kind})


# ---------------------------------------------------------------- baking

func _open(p: Vector3, d: Vector3, far: float) -> float:
	var best := far
	if d.y < -0.01:
		best = minf(best, -p.y / d.y) if p.y > 0.0 else 0.0
	for s: Array in _solid:
		var o: Vector3 = s[0] * p
		var v: Vector3 = (s[0] as Transform3D).basis * d
		var h: Vector3 = s[1]
		if absf(o.x) < h.x and absf(o.y) < h.y and absf(o.z) < h.z:
			continue                      # the point sits inside this one: parts overlap on purpose
		var lo := 0.0
		var hi := best
		for i in 3:
			if absf(v[i]) < 0.0001:
				if absf(o[i]) > h[i]:
					hi = -1.0
					break
				continue
			var a := (-h[i] - o[i]) / v[i]
			var b := (h[i] - o[i]) / v[i]
			lo = maxf(lo, minf(a, b))
			hi = minf(hi, maxf(a, b))
		if hi > lo:
			best = lo
	return best


## Throws out what the camera can't see and works out every corner's light. Returns the finished mesh; its two surfaces share nothing but the place.
func bake() -> ArrayMesh:
	var keep := PackedInt32Array()
	for i in range(0, pos.size(), 3):
		var n := (pos[i + 2] - pos[i]).cross(pos[i + 1] - pos[i])
		if n.length_squared() < 1e-9:
			continue
		n = n.normalized()
		var m := int(mov[i * 4 + 3])
		if whole or m == TURN or m == AIM or m == ROLL or n.dot(Vector3(0, 0.72, 0.6)) + absf(n.x) * 0.52 > -0.02:
			keep.append(i)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	var p := PackedVector3Array()
	var no := PackedVector3Array()
	var u := PackedVector2Array()
	var u2 := PackedVector2Array()
	var col := PackedColorArray()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	var dirs: Array[Vector3] = []
	for i in 18:
		var y := 1.0 - (i + 0.5) / 9.0
		var g := i * 2.39996
		dirs.append(Vector3(cos(g) * sqrt(1.0 - y * y), y, sin(g) * sqrt(1.0 - y * y)))
	var cache := {}
	for i: int in keep:
		var mid := (pos[i] + pos[i + 1] + pos[i + 2]) / 3.0
		for j: int in [i, i + 1, i + 2]:
			p.append(pos[j])
			no.append(nrm[j])
			u.append(uv[j])
			u2.append(uv2[j])
			c0.append_array(rect.slice(j * 4, j * 4 + 4))
			c1.append_array(mov.slice(j * 4, j * 4 + 4))
			var key := [pos[j].snapped(Vector3.ONE * 0.02), nrm[j].snapped(Vector3.ONE * 0.1)]
			if not cache.has(key):
				var q := pos[j].lerp(mid, 0.12)
				q.y /= UP
				q += nrm[j] * 0.03
				q.y = maxf(q.y, 0.02)
				cache[key] = _light(q, nrm[j], dirs)
			col.append(cache[key])
	arr[Mesh.ARRAY_VERTEX] = p
	arr[Mesh.ARRAY_NORMAL] = no
	arr[Mesh.ARRAY_TEX_UV] = u
	arr[Mesh.ARRAY_TEX_UV2] = u2
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_CUSTOM0] = c0
	arr[Mesh.ARRAY_CUSTOM1] = c1
	var st := SurfaceTool.new()
	var mesh := ArrayMesh.new()
	var fmt := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fmt)
	st.create_from(mesh, 0)               # corners that are the same become one
	st.index()
	mesh = st.commit(null, fmt)
	if not g_pos.is_empty():
		arr = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = g_pos
		arr[Mesh.ARRAY_TEX_UV] = g_uv
		arr[Mesh.ARRAY_COLOR] = g_col
		arr[Mesh.ARRAY_CUSTOM0] = g_kind
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_R_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh


func _light(q: Vector3, n: Vector3, dirs: Array[Vector3]) -> Color:
	var free := 0.0
	var all := 0.0
	for d in dirs:
		var k := d.dot(n)
		if k > 0.05:
			all += k
			free += k * smoothstep(0.0, 1.0, _open(q, d, 1.8) / 1.8)
	var c := Vector3.ZERO
	for l: Dictionary in lamps:
		var to: Vector3 = l.at - q
		var far := to.length()
		if far >= l.range:
			continue
		var k: float = clampf(to.normalized().dot(n) * 0.75 + 0.25, 0.0, 1.0) * pow(1.0 - far / l.range, 2.0) * l.power
		if far > 0.25 and _open(q, to.normalized(), far) < far * 0.8:
			k *= 0.15
		c += Vector3(l.color.r, l.color.g, l.color.b) * k
	return Color(minf(c.x * 0.5, 1.0), minf(c.y * 0.5, 1.0), minf(c.z * 0.5, 1.0), free / maxf(all, 0.001))
