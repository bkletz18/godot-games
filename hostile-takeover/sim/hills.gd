class_name Hills
extends RefCounted
## Lays out the Iron Hills on three levels, the same plan for every seed so it can be learned: a broad valley runs from the Lowlands straight to the Warden's
## arena, a shelf lies round it like a horseshoe, and heights stand on the shelf. Every ramp is six cells wide. Three of them lead straight out of the arena,
## one to each anchor. The seed bends the edges and moves the heights and the other ramps.
## World calls this once. All cells are counted from the region's own corner; heights are only for drawing.

const W := 96
const H := 72
const CW := 12                        # claims
const CH := 9
const C := 8
const STEP := 3.0                     # metres between two terraces
const TOP := 2                        # 0 the valley, 1 the shelf, 2 the heights
const RAMP_W := 6                     # cells across a ramp
const RAMP_HALF := 3                  # cells of it on either side of the edge
const MOUTH := 3                      # cells kept clear in front of a ramp and behind it
const ROAD := 4                       # cells kept clear on either side of the middle of the valley
const ANCHOR_AT := 15.5               # cells from the middle of the lair: just past the head of a ramp
const ANCHORS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]      # west is the way in
const NESTS := 7
const CACHES := 12
const SIDES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const WALL := 2.6                     # how high the ridge towards the Lowlands stands
const LAIR_CLAIM := Vector2i(8, 4)    # the Warden's lair: the middle of this claim, deep in the valley between the peaks. The same for every seed
const LAIR := Vector2i(68, 36)        # its middle, in cells from the region's corner
const LAIR_R := 7.6                   # cells kept open and flat round it (14 m and a little)

var soil := PackedFloat32Array()
var dep := PackedByteArray()
var rich := PackedInt32Array()
var block := PackedByteArray()
var steep := PackedByteArray()
var way := PackedByteArray()          # 1 = a ramp or the ground at either end of it
var lift := PackedFloat32Array()      # metres on top of the rolling ground
var nests: Array = []
var caches: Array = []
var passes: Array[int] = []           # the rows in the middle of each way in from the Lowlands

var _rng := RandomNumberGenerator.new()
var _level := PackedByteArray()       # of each claim
var _lvl := PackedByteArray()         # of each cell
var carved := 0
var _keep := PackedByteArray()        # cells that have to stay open


## west: the rocks of the Lowlands, so that the passes meet open ground.
func _init(world_seed: int, west: PackedByteArray) -> void:
	_rng.seed = hash([world_seed, "hills"])
	for a: Variant in [soil, dep, rich, block, steep, way, lift, _lvl, _keep]:
		a.resize(W * H)
	_shape()
	var ramps := _join()
	_cliffs(ramps)
	_border(west)
	_clutter()
	_reach()
	_ore()
	_live()


# ---------------------------------------------------------------- terraces

## How high each claim lies, 0..TOP.
func _shape() -> void:
	_level.resize(CW * CH)
	for y in CH:
		for x in CW:
			_level[y * CW + x] = 0 if x < 2 or (y >= LAIR_CLAIM.y - 1 and y <= LAIR_CLAIM.y + 1 and x <= LAIR_CLAIM.x + 1) else 1
	# two heights to the north and two to the south, at the edge of the map, so the shelf below them stays one unbroken way round
	for north: bool in [true, false]:
		var gap := _rng.randi_range(6, 7)     # the claim between them, where the shelf runs up to the edge of the map
		for x in range(_rng.randi_range(3, 4), CW):
			if x != gap:
				for y in ([0, 1] if north else [CH - 2, CH - 1]):
					_level[y * CW + x] = 2


static func _claim_in(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < CW and y < CH


## The ramps. Each: {"a": claim, "b": the claim beyond, "way": RIGHT or DOWN, "off": middle along the edge, "half": length on either side}
func _join() -> Array:
	var out := []
	var l := LAIR_CLAIM
	# out of the arena: north, south and east, dead ahead
	out.append(_ramp(Vector2i(l.x, l.y - 2), Vector2i.DOWN, C / 2))
	out.append(_ramp(Vector2i(l.x, l.y + 1), Vector2i.DOWN, C / 2))
	out.append(_ramp(Vector2i(l.x + 1, l.y), Vector2i.RIGHT, C / 2))
	# from the valley road up to the shelf, north and south
	out.append(_ramp(Vector2i(_rng.randi_range(3, 5), l.y - 2), Vector2i.DOWN, C / 2))
	out.append(_ramp(Vector2i(_rng.randi_range(3, 5), l.y + 1), Vector2i.DOWN, C / 2))
	# one up to each of the four heights, never right behind an anchor
	for y in [1, CH - 3]:
		var row := 1 if y == 1 else CH - 2
		var west := []
		var east := []
		for x in CW:
			if _level[row * CW + x] == 2 and x != l.x:
				(west if x < 7 and (west.is_empty() or _level[row * CW + x - 1] == 2) and east.is_empty() else east).append(x)
		for part: Array in [west, east]:
			if not part.is_empty():
				out.append(_ramp(Vector2i(part[_rng.randi() % part.size()], y), Vector2i.DOWN, C / 2))
	return out


static func _ramp(a: Vector2i, way: Vector2i, off: int) -> Dictionary:
	return {"a": a.y * CW + a.x, "b": (a.y + way.y) * CW + a.x + way.x, "way": way, "off": off, "half": RAMP_HALF}


## The cells of a ramp.
static func _box(r: Dictionary) -> Rect2i:
	var side := Vector2i(r.way.y, r.way.x)
	return Rect2i(Vector2i(r.a % CW, r.a / CW) * C + r.way * (C - r.half) + side * (r.off - RAMP_W / 2), r.way * r.half * 2 + side * RAMP_W)


## Gives every cell its terrace, with edges that wander instead of following the claims, lays the ramps and puts rock where the ground breaks off.
func _cliffs(ramps: Array) -> void:
	var p := []
	for i in 6:
		p.append(_rng.randf() * TAU)
	var ways: Array[Vector2] = []         # the middle of each ramp
	for r: Dictionary in ramps:
		var o := Vector2(r.a % CW, r.a / CW) * C
		ways.append(o + (Vector2(C, r.off) if r.way.x == 1 else Vector2(r.off, C)))
	for y in H:
		for x in W:
			var here := Vector2(x + 0.5, y + 0.5)
			var free := 1.0
			for m in ways:
				free = minf(free, (m.distance_to(here) - 6.5) / 3.0)
			free = minf(free, (Vector2(LAIR).distance_to(here) - LAIR_R - 1.5) / 3.0)      # the edge of the arena doesn't wander
			var q := here
			if free > 0.0:
				q += Vector2(1.5 * sin(y * 0.55 + p[0]) + 0.9 * sin(y * 0.21 + x * 0.33 + p[1]), 1.5 * sin(x * 0.5 + p[2]) + 0.9 * sin(x * 0.24 - y * 0.3 + p[3])) * free
			_lvl[y * W + x] = _level[clampi(int(q.y) / C, 0, CH - 1) * CW + clampi(int(q.x) / C, 0, CW - 1)]
			lift[y * W + x] = _lvl[y * W + x] * STEP
	for r: Dictionary in ramps:
		var side := Vector2i(r.way.y, r.way.x)
		var o := _box(r).position
		for i in r.half * 2:
			for j in RAMP_W:
				var c: Vector2i = o + r.way * i + side * j
				steep[c.y * W + c.x] = 1
				lift[c.y * W + c.x] = STEP * lerpf(_level[r.a], _level[r.b], (i + 0.5) / (r.half * 2))
	for r: Dictionary in ramps:               # nothing may lie in front of a ramp or behind it
		var box := _box(r)
		var on: Vector2i = r.way
		var mouth := Rect2i(box.position - on * MOUTH, box.size + on * MOUTH * 2)
		for y in range(mouth.position.y, mouth.end.y):
			for x in range(mouth.position.x, mouth.end.x):
				_keep[y * W + x] = 1
				way[y * W + x] = 1
	for y in range(LAIR.y - ROAD, LAIR.y + ROAD):      # and the road up the valley to the arena stays open
		for x in LAIR.x:
			_keep[y * W + x] = 1
	for d in ANCHORS:
		var c := anchor_cell(d)
		for y in range(c.y - 2, c.y + 3):
			for x in range(c.x - 2, c.x + 3):
				_keep[y * W + x] = 1
	var foot := []
	for y in H:
		for x in W:
			var i := y * W + x
			if steep[i] == 1:
				continue
			var own := _level[(y / C) * CW + x / C]
			var hard := _lvl[i] != own
			var under := false
			for dy in range(maxi(0, y - 1), mini(H, y + 2)):
				for dx in range(maxi(0, x - 1), mini(W, x + 2)):
					var j := dy * W + dx
					if steep[j] == 1:
						hard = hard or ((dx == x or dy == y) and absf(lift[j] - _lvl[i] * STEP) > 0.5)
					elif _lvl[j] > _lvl[i]:
						hard = true
						under = true
			if hard:
				block[i] = 1
			if under:
				foot.append(i)
	for i: int in foot:                   # the foot of a cliff leans against it
		lift[i] += STEP * 0.4
	# the arena itself: open, level, and nothing may grow or lie in it
	for y in range(LAIR.y - 9, LAIR.y + 9):
		for x in range(LAIR.x - 9, LAIR.x + 9):
			if in_lair(x, y):
				var i := y * W + x
				block[i] = 0
				steep[i] = 0
				_keep[i] = 1
				lift[i] = _level[LAIR_CLAIM.y * CW + LAIR_CLAIM.x] * STEP


## The cell an anchor stands on, on the shelf just past the head of the ramp in this direction. The same for every seed.
static func anchor_cell(way: Vector2i) -> Vector2i:
	return Vector2i((Vector2(LAIR) + Vector2(way) * ANCHOR_AT).floor())


## Is this cell (counted from the region's corner) part of the Warden's arena?
static func in_lair(x: int, y: int) -> bool:
	return Vector2(x + 0.5, y + 0.5).distance_to(Vector2(LAIR)) <= LAIR_R


# ---------------------------------------------------------------- the way in

## A ridge along the border, with three broad passes where the Lowlands are open.
func _border(west: PackedByteArray) -> void:
	var a := _rng.randf() * TAU
	for band: Vector2i in [Vector2i(5, 20), Vector2i(27, 44), Vector2i(51, 66)]:
		var best := band.x
		var top := -1.0
		for y in range(band.x, band.y + 1):
			var s := _rng.randf()
			for j in range(-3, 4):
				for i in range(1, 4):
					s += 1.0 + (2.0 if i == 1 else 0.0) if west[(y + j) * W + W - i] == 0 else 0.0
				s -= 6.0 * steep[(y + j) * W + 5]
			if s > top:
				top = s
				best = y
		passes.append(best)
	for y in H:
		var way := 99
		for m in passes:
			way = mini(way, absi(y - m))
		var wide := 2 + roundi(0.9 + 0.6 * sin(y * 0.7 + a) + 0.5 * sin(y * 0.31))
		for x in (6 if way <= 3 else wide):
			var i := y * W + x
			if way <= 3:
				block[i] = 0
				_keep[i] = 1
			elif steep[i] == 0:
				block[i] = 1
				lift[i] = maxf(lift[i], WALL * (1.0 + 0.3 * sin(y * 0.9 + a)) * (1.0 if x < wide - 1 else 0.55) * clampf((way - 3) / 2.0, 0.4, 1.0))


## Boulders and one tarn. They lean on the cliffs: the open ground stays open, so you can always see and walk across it.
func _clutter() -> void:
	var low := []
	for i in CW * CH:
		if _level[i] == 0 and i % CW > 0 and i / CW != LAIR_CLAIM.y and i % CW < LAIR_CLAIM.x - 1:
			low.append(i)
	var c: int = low[_rng.randi() % low.size()]
	_patch(Vector2i(c % CW, c / CW), _rng.randi_range(8, 13), "water", true)
	for y in CH:
		for x in CW:
			if _rng.randf() < 0.4:
				_patch(Vector2i(x, y), _rng.randi_range(1, 3), "rock", true)


## Everything open has to be reachable from the passes. Small pockets fill with rock, big ones get a path.
func _reach() -> void:
	var seen := PackedByteArray()
	seen.resize(W * H)
	var todo: Array[int] = []
	for m in passes:
		todo.append(m * W)
	for i in todo:
		seen[i] = 1
	_flood(todo, seen)
	for from in W * H:
		if seen[from] == 1 or block[from] > 0:
			continue
		var pocket: Array[int] = [from]
		var part := PackedByteArray()
		part.resize(W * H)
		part[from] = 1
		var all := _flood(pocket, part)
		if all.size() < 100:
			for i in all:
				block[i] = 1
				steep[i] = 0
			continue
		carved += 1
		# outwards through the rock until it meets ground we can reach
		var back := {}
		for i in all:
			back[i] = -1
		var line := all
		var at := 0
		while at < line.size():
			var i := line[at]
			at += 1
			if seen[i] == 1:
				var path: Array[int] = []
				while i >= 0:
					path.append(i)
					i = back[i]
				# a short cut between two terraces far apart would be a wall: the ramp runs on into the level ground at both ends
				var need := ceili(absf(lift[path[0]] - lift[path[-1]]) / 0.9) + 1
				for go in 12:
					if path.size() >= need or path.size() < 2:
						break
					for front: bool in [true, false]:
						var end: int = path[0] if front else path[-1]
						var next: int = end * 2 - (path[1] if front else path[-2])
						if next >= 0 and next < W * H and (absi(next - end) == W or next / W == end / W) and block[next] == 0 and steep[next] == 0 and _keep[next] == 0 and absf(lift[next] - lift[end]) < 0.1:
							if front:
								path.insert(0, next)
							else:
								path.append(next)
				for k in range(1, path.size() - 1):
					if block[path[k]] > 0 or path.size() > 3:
						block[path[k]] = 0
						steep[path[k]] = 1
						_keep[path[k]] = 1
						lift[path[k]] = lerpf(lift[path[0]], lift[path[-1]], k / maxf(1.0, path.size() - 1.0))
				break
			for j in _round(i):
				if not back.has(j):
					back[j] = i
					line.append(j)
		var again: Array[int] = [from]
		seen[from] = 1
		_flood(again, seen)


## Marks everything that can be walked to from the cells in todo, and returns it.
func _flood(todo: Array[int], seen: PackedByteArray) -> Array[int]:
	var all: Array[int] = todo.duplicate()
	while not todo.is_empty():
		for j in _round(todo.pop_back()):
			if seen[j] == 0 and block[j] == 0:
				seen[j] = 1
				todo.append(j)
				all.append(j)
	return all


static func _round(i: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if i % W > 0:
		out.append(i - 1)
	if i % W < W - 1:
		out.append(i + 1)
	if i >= W:
		out.append(i - W)
	if i < W * (H - 1):
		out.append(i + W)
	return out


# ---------------------------------------------------------------- what is in the ground

## Coal lies low, iron in the slopes, crystal at the top. Neighbours tend to hold the same, so seams run through several claims.
func _ore() -> void:
	var had := {}
	for y in CH:
		for x in CW:
			if absi(x - LAIR_CLAIM.x) + absi(y - LAIR_CLAIM.y) <= 2 and x <= LAIR_CLAIM.x + 2:
				continue                  # the arena and the ways out of it: nothing lies there that hides a fighter
			var l := _level[y * CW + x]
			var kind := ""
			for d: Vector2i in [Vector2i.LEFT, Vector2i.UP]:
				var o: String = had.get(Vector2i(x, y) + d, "")
				if kind == "" and o != "" and _rng.randf() < 0.22 and (o != "crystal" or l >= 2):
					kind = o
			if kind == "":
				var r := _rng.randf()
				if l >= 2:
					kind = "crystal" if r < 0.5 else "iron_ore" if r < 0.66 else "coal" if r < 0.74 else ""
				elif l >= 1:
					kind = "iron_ore" if r < 0.26 else "coal" if r < 0.36 else "crystal" if r < 0.56 else ""
				else:
					kind = "coal" if r < 0.2 else "iron_ore" if r < 0.32 else "oil" if r < 0.42 else ""
			had[Vector2i(x, y)] = kind
			if kind != "":
				_patch(Vector2i(x, y), _rng.randi_range(11, 16) if kind == "crystal" else _rng.randi_range(12, 18), kind, true)
			if _rng.randf() < 0.2:
				_patch(Vector2i(x, y), _rng.randi_range(5, 9), ["iron_ore", "coal", "crystal"][_rng.randi() % 3], true)
			if l <= 0 and _rng.randf() < 0.35:
				_patch(Vector2i(x, y), _rng.randi_range(9, 18), "soil", false)


## Grows one patch of n cells inside a claim over plain, level ground. wall: it starts against a cliff if there is one, where the seam shows.
func _patch(claim: Vector2i, n: int, kind: String, wall: bool) -> void:
	var o := claim * C
	var start := -1
	for i in 24:
		var c := (o.y + _rng.randi_range(0, C - 1)) * W + o.x + _rng.randi_range(0, C - 1)
		if not _plain(c):
			continue
		start = c
		if not wall:
			break
		var near := false
		for j in _round(c):
			near = near or block[j] == 1
		if near:
			break
	if start < 0:
		return
	var edge: Array[int] = [start]
	var strength := _rng.randf_range(0.85, 1.25)
	while n > 0 and not edge.is_empty():
		var i: int = edge.pop_at(_rng.randi() % mini(edge.size(), 4))
		if not _plain(i):
			continue
		n -= 1
		match kind:
			"soil":
				soil[i] = _rng.randf_range(0.35, 0.6) * strength
			"rock":
				block[i] = 1
				lift[i] += 0.4
			"water":
				block[i] = 2
			_:
				dep[i] = Defs.DEPOSITS.find(kind) + 1
				rich[i] = roundi(_rng.randf_range(155, 250) * strength * (0.77 if kind == "crystal" else 0.8 if kind == "oil" else 1.0))
		for j in _round(i):
			if j / W / C == claim.y and j % W / C == claim.x and _plain(j):
				edge.append(j)


func _plain(i: int) -> bool:
	return block[i] == 0 and steep[i] == 0 and _keep[i] == 0 and dep[i] == 0 and soil[i] == 0.0


# ---------------------------------------------------------------- who lives here and what they hide

func _live() -> void:
	# nests sit on the richest ground, well apart and never by the passes
	var best := []
	for y in CH:
		for x in range(2, CW):
			if maxi(absi(x - LAIR_CLAIM.x), absi(y - LAIR_CLAIM.y)) <= 1:
				continue                  # nothing nests on the Warden's doorstep
			var worth := 0.0
			for j in range(y * C, y * C + C):
				for i in range(x * C, x * C + C):
					var d := dep[j * W + i]
					if d > 0:
						worth += rich[j * W + i] * float(Defs.GOODS[Defs.DEPOSITS[d - 1]].base)
			var spot := _clear_spot(Vector2i(x, y))
			if spot.x >= 0:
				best.append([worth * _rng.randf_range(0.6, 1.4), Vector2i(x, y), spot])
	best.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0])
	var taken: Array[Vector2i] = []
	for apart in [3, 2]:
		for b: Array in best:
			if nests.size() < NESTS and taken.all(func(o: Vector2i) -> bool: return maxi(absi(o.x - b[1].x), absi(o.y - b[1].y)) >= apart):
				taken.append(b[1])
				var l := _level[b[1].y * CW + b[1].x]
				nests.append({"at": _metres(b[2]), "tier": l + 1})
	# crates lie in corners: rock on two sides at least
	var corners: Array[Vector2i] = []
	for y in range(1, H - 1):
		for x in range(8, W - 1):
			if block[y * W + x] == 0 and steep[y * W + x] == 0 and Vector2(x, y).distance_to(Vector2(LAIR)) > LAIR_R + 4.0 and block[y * W + x - 1] + block[y * W + x + 1] + block[(y - 1) * W + x] + block[(y + 1) * W + x] >= 2:
				corners.append(Vector2i(x, y))
	var put: Array[Vector2i] = []
	for i in 400:
		if corners.is_empty() or put.size() >= CACHES:
			break
		var c: Vector2i = corners.pop_at(_rng.randi() % corners.size())
		if put.all(func(o: Vector2i) -> bool: return Vector2(o - c).length() > 11.0) and nests.all(func(n: Dictionary) -> bool: return n.at.distance_to(_metres(c)) > 10.0):
			caches.append({"at": _metres(c), "kind": ["goods", "cash", "item"][put.size() % 3], "tier": 1 + _level[(c.y / C) * CW + c.x / C]})
			put.append(c)


static func _metres(c: Vector2i) -> Vector2:
	return (Vector2(c.x + W, c.y) + Vector2.ONE * 0.5) * Defs.CELL


## A cell of this claim with open, level ground all round it, or (-1, -1).
func _clear_spot(claim: Vector2i) -> Vector2i:
	var mid := claim * C + Vector2i(3, 3)
	for d: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(2, 2)]:
		var c := mid + d
		var free := true
		for y in range(c.y - 1, c.y + 2):
			for x in range(c.x - 1, c.x + 2):
				free = free and block[y * W + x] == 0 and steep[y * W + x] == 0
		if free:
			return c
	return Vector2i(-1, -1)
