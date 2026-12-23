class_name World
extends RefCounted
## The land. A pure function of the seed, so every player's machine builds the same map.
## All arguments are cells unless a name says metres.

const ARENA := 9.0                    # cells around the portal without rocks or water
const NEEDED: Array[String] = ["iron_ore", "coal", "soil", "oil"]   # found around every headquarters

var seed_value := 0
var rift_key := ""                    # changes whenever the rocks of the Rift do. "" = never opened
var values := {}                      # claim prices worked out so far (see Checks)
var _soil := PackedFloat32Array()
var _dep := PackedByteArray()      # 0 = none, else index into Defs.DEPOSITS + 1
var _rich := PackedInt32Array()
var _block := PackedByteArray()    # 1 rock, 2 water
var _surveys := {}
var _rng := RandomNumberGenerator.new()


func _init(world_seed: int) -> void:
	seed_value = world_seed
	_rng.seed = hash([world_seed, "land"])
	var size := Defs.MAP.x * Defs.MAP.y
	_soil.resize(size)
	_dep.resize(size)
	_rich.resize(size)
	_block.resize(size)
	var plan := _plan()
	for cy in Defs.CLAIMS.y:
		for cx in Defs.CLAIMS.x:
			_fill(Vector2i(cx, cy), plan[Vector2i(cx, cy)])
	# room for the Warden fight, and a clear way out of every headquarters
	var mid := Vector2(Defs.PORTAL_CLAIM * Defs.CLAIM) + Vector2.ONE * Defs.CLAIM * 0.5
	for y in Defs.LAND.y:
		for x in Defs.LAND.x:
			if (Vector2(x, y) + Vector2.ONE * 0.5).distance_to(mid) <= ARENA + 0.71:
				_block[y * Defs.MAP.x + x] = 0
	for hq in Defs.HQ_CLAIMS:
		for y in range(5, 9):
			for x in range(2, 5):
				_block[(hq.y * Defs.CLAIM + y) * Defs.MAP.x + hq.x * Defs.CLAIM + x] = 0
	_open_up()
	for i in range(Defs.LAND.x * Defs.LAND.y, _block.size()):
		_block[i] = 1


# ---------------------------------------------------------------- the Rift

## Where everybody arrives, in metres. The way out stays clear around it.
static func rift_door() -> Vector2:
	return Vector2(Defs.RIFT.position.x + Defs.RIFT.size.x * 0.5, Defs.RIFT.end.y - 4.0) * Defs.CELL


## Lays out the rocks of one depth. The same seed and depth give the same place on every machine.
func set_rift(rift_seed: int, depth: int) -> void:
	var key := "%d:%d" % [rift_seed, depth]
	if key == rift_key:
		return
	rift_key = key
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([rift_seed, depth, "rift"])
	var r := Defs.RIFT
	var mid := Vector2(r.position) + Vector2(r.size) * 0.5
	var door := rift_door() / Defs.CELL
	# a ragged oval: a few waves around its edge
	var waves := []
	for i in range(2, 7):
		waves.append([i, rng.randf_range(0.02, 0.2) / sqrt(i), rng.randf() * TAU])
	var wide := Vector2(r.size) * 0.5 * Vector2(rng.randf_range(0.8, 0.95), rng.randf_range(0.86, 0.98))
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var p := Vector2(x + 0.5, y + 0.5)
			var d := (p - mid) / wide
			var edge := 0.9
			for w: Array in waves:
				edge += w[1] * sin(d.angle() * w[0] + w[2])
			var rim := x == r.position.x or y == r.position.y or x == r.end.x - 1 or y == r.end.y - 1
			_block[y * Defs.MAP.x + x] = 1 if rim or d.length() > edge else 0
	# rocks to hide behind, never in the middle and never at the door
	for i in rng.randi_range(7, 11) + mini(depth, 5):
		var at := mid + Vector2.from_angle(rng.randf() * TAU) * Vector2(wide.x, wide.y) * rng.randf_range(0.34, 0.85)
		var c := Vector2i(at)
		for k in rng.randi_range(1, 5):
			if c.x > r.position.x and c.y > r.position.y and c.x < r.end.x - 1 and c.y < r.end.y - 1:
				_block[c.y * Defs.MAP.x + c.x] = 1
			c += [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN][rng.randi() % 4]
	for y in range(r.position.y + 1, r.end.y - 1):
		for x in range(r.position.x + 1, r.end.x - 1):
			var p := Vector2(x + 0.5, y + 0.5)
			var way := clampf((door.y - p.y) / (door.y - mid.y), 0.0, 1.0)      # a broad lane from the door to the middle
			if p.distance_to(door) < 3.6 or p.distance_to(mid) < 4.5 or (p.y < door.y and p.y > mid.y and absf(p.x - lerpf(door.x, mid.x, way)) < 2.0):
				_block[y * Defs.MAP.x + x] = 0
	# whatever can't be walked to from the door is rock
	var seen := {}
	var todo: Array[Vector2i] = [Vector2i(door)]
	seen[todo[0]] = true
	while not todo.is_empty():
		var p: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not seen.has(p + d) and _block[(p.y + d.y) * Defs.MAP.x + p.x + d.x] == 0:
				seen[p + d] = true
				todo.append(p + d)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if not seen.has(Vector2i(x, y)):
				_block[y * Defs.MAP.x + x] = 1


## Brings the rocks in line with state.rift. True when they changed, so whoever keeps a copy knows to rebuild it.
func follow(state: Dictionary) -> bool:
	var r: Dictionary = state.get("rift", {})
	var was := rift_key
	if not r.is_empty():
		set_rift(int(r.seed), int(r.depth))
	return rift_key != was


## Is this place (metres) in the Rift?
static func in_rift(at: Vector2) -> bool:
	return at.y > Defs.LAND.y * Defs.CELL


static func inside(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < Defs.MAP.x and y < Defs.MAP.y


func soil(x: int, y: int) -> float:
	return _soil[y * Defs.MAP.x + x] if inside(x, y) else 0.0


func deposit(x: int, y: int) -> String:
	if not inside(x, y):
		return ""
	var d := _dep[y * Defs.MAP.x + x]
	return Defs.DEPOSITS[d - 1] if d > 0 else ""


func rich(x: int, y: int) -> int:
	return _rich[y * Defs.MAP.x + x] if inside(x, y) else 0


func blocked(x: int, y: int) -> bool:
	return not inside(x, y) or _block[y * Defs.MAP.x + x] > 0


func water(x: int, y: int) -> bool:
	return inside(x, y) and _block[y * Defs.MAP.x + x] == 2


func claim_of(x: int, y: int) -> Vector2i:
	return Vector2i(floori(x / float(Defs.CLAIM)), floori(y / float(Defs.CLAIM)))


## What stands out about a claim: {"soil": cells, "blocked": cells, "iron_ore": total amount, ...}
func survey(cx: int, cy: int) -> Dictionary:
	var at := Vector2i(cx, cy)
	if not _surveys.has(at):
		_surveys[at] = _survey(cx, cy)
	return _surveys[at]


func _survey(cx: int, cy: int) -> Dictionary:
	var out := {"soil": 0, "blocked": 0, "iron_ore": 0, "coal": 0, "crystal": 0, "oil": 0}
	for y in range(cy * Defs.CLAIM, (cy + 1) * Defs.CLAIM):
		for x in range(cx * Defs.CLAIM, (cx + 1) * Defs.CLAIM):
			if blocked(x, y):
				out.blocked += 1
			elif soil(x, y) >= 0.25:
				out.soil += 1
			elif deposit(x, y) != "":
				out[deposit(x, y)] += rich(x, y)
	return out


func _plan() -> Dictionary:
	var plan := {}
	for hq in Defs.HQ_CLAIMS:
		plan[hq] = "hq"
	plan[Defs.PORTAL_CLAIM] = "portal"
	for hq in Defs.HQ_CLAIMS:
		var kinds := NEEDED.duplicate()
		_shuffle(kinds)
		for dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			plan[hq + dir] = kinds.pop_back()
	for cy in Defs.CLAIMS.y:
		for cx in Defs.CLAIMS.x:
			var c := Vector2i(cx, cy)
			if plan.has(c):
				continue
			var near := clampf(1.0 - Vector2(c - Defs.PORTAL_CLAIM).length() / 5.0, 0.0, 1.0)
			var r := _rng.randf()
			if r < 0.12 + near * 0.5:
				plan[c] = "crystal"
			else:
				plan[c] = ["iron_ore", "coal", "oil", "soil", "soil", "mixed", "lake", "plain"][_rng.randi() % 8]
	return plan


func _fill(c: Vector2i, kind: String) -> void:
	var o := c * Defs.CLAIM
	var near := clampf(1.0 - Vector2(c - Defs.PORTAL_CLAIM).length() / 6.0, 0.0, 1.0)
	match kind:
		"portal":
			return
		"hq":
			# a strip of soil along one side; the office stands at cells 2..4
			var tall := _rng.randf() < 0.5
			for a in 8:
				for b in range(5, 8):
					if b == 7 and _rng.randf() < 0.2:
						continue
					var p := o + (Vector2i(b, a) if tall else Vector2i(a, b))
					_soil[p.y * Defs.MAP.x + p.x] = _rng.randf_range(0.55, 0.85)
			return
		"soil":
			_blob(o, _rng.randi_range(30, 46), "soil", near)
		"crystal":
			_blob(o, _rng.randi_range(9, 14), "crystal", near)
			if _rng.randf() < 0.4:
				_blob(o, _rng.randi_range(8, 14), "soil", near)
		"mixed":
			_blob(o, _rng.randi_range(14, 22), "soil", near)
			_blob(o, _rng.randi_range(6, 10), Defs.DEPOSITS[_rng.randi() % 4], near)
		"lake":
			_blob(o, _rng.randi_range(12, 22), "water", near)
			_blob(o, _rng.randi_range(12, 22), "soil", near)
		"plain":
			pass
		_:
			_blob(o, _rng.randi_range(10, 18), kind, near)
			if _rng.randf() < 0.35:
				_blob(o, _rng.randi_range(8, 14), "soil", near)
	for i in _rng.randi_range(0, 2):
		_blob(o, _rng.randi_range(1, 3), "rock", near)


## Grows one patch of n cells inside a claim, only over plain ground.
func _blob(o: Vector2i, n: int, kind: String, near: float) -> void:
	var start := Vector2i(-1, -1)
	for i in 20:
		var p := o + Vector2i(_rng.randi_range(1, 6), _rng.randi_range(1, 6))
		if _plain(p):
			start = p
			break
	if start.x < 0:
		return
	var edge: Array[Vector2i] = [start]
	var strength := _rng.randf_range(0.8, 1.25)
	while n > 0 and not edge.is_empty():
		# favour old edge cells: patches come out round enough for 2x2 buildings
		var p: Vector2i = edge.pop_at(_rng.randi() % mini(edge.size(), 4))
		if not _plain(p):
			continue
		n -= 1
		var i := p.y * Defs.MAP.x + p.x
		match kind:
			"soil":
				_soil[i] = clampf(_rng.randf_range(0.5, 0.95) * strength, 0.35, 1.0)
			"rock":
				_block[i] = 1
			"water":
				_block[i] = 2
			_:
				_dep[i] = Defs.DEPOSITS.find(kind) + 1
				var amount := _rng.randf_range(100, 170) * strength
				if kind == "crystal":
					amount *= 0.45 + near
				_rich[i] = roundi(amount)
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var q := p + d
			if q.x >= o.x and q.y >= o.y and q.x < o.x + Defs.CLAIM and q.y < o.y + Defs.CLAIM and _plain(q):
				edge.append(q)


func _plain(p: Vector2i) -> bool:
	var i := p.y * Defs.MAP.x + p.x
	return _soil[i] == 0.0 and _dep[i] == 0 and _block[i] == 0


## Walks the whole map from the portal and knocks out rocks wherever something can't be reached.
func _open_up() -> void:
	var w := Defs.MAP.x
	var seen := PackedByteArray()
	seen.resize(Defs.LAND.x * Defs.LAND.y)
	var todo: Array[int] = [(Defs.PORTAL_CLAIM.y * Defs.CLAIM + 4) * w + Defs.PORTAL_CLAIM.x * Defs.CLAIM + 4]
	seen[todo[0]] = 1
	var from := 0
	while true:
		while not todo.is_empty():
			var i: int = todo.pop_back()
			var x := i % w
			for j: int in [i - 1 if x > 0 else -1, i + 1 if x < w - 1 else -1, i - w, i + w]:
				if j >= 0 and j < seen.size() and seen[j] == 0 and _block[j] == 0:
					seen[j] = 1
					todo.append(j)
		while from < seen.size() and (seen[from] == 1 or _block[from] > 0):
			from += 1
		if from >= seen.size():
			return
		# clear a path left (or right, on the edge) until it meets ground we can reach
		var x := from % w
		var step := -1 if x > 0 else 1
		var i := from
		while seen[i] == 0:
			_block[i] = 0
			seen[i] = 1
			todo.append(i)
			if i % w == 0 and step < 0:
				i += w if i + w < seen.size() else -w
			else:
				i += step


func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := _rng.randi() % (i + 1)
		var tmp = a[i]
		a[i] = a[j]
		a[j] = tmp
