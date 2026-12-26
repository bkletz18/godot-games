class_name World
extends RefCounted
## The land. A pure function of the seed, so every player's machine builds the same map.
## All arguments are cells unless a name says metres.

const Halls := preload("res://sim/halls.gd")
const LAND := 2                       # goes up when a seed gives another land than before: Sim._new_hills mends older saves
const OLD := Vector2i(96, 72)         # cells of one region. The Lowlands are laid out on their own
const TILT := 0.33                    # metres the ground may rise across one claim
const ARENA := 9.0                    # cells around the portal without rocks or water
const NEEDED: Array[String] = ["iron_ore", "coal", "soil", "oil"]   # found around every headquarters
const LAIR_R := 14.0                  # metres of open, flat arena round a lair

var seed_value := 0
var rift_key := ""                    # changes whenever the rocks of the Rift do. "" = never opened
var values := {}                      # claim prices worked out so far (see Checks)
var _soil := PackedFloat32Array()
var _dep := PackedByteArray()      # 0 = none, else index into Defs.DEPOSITS + 1
var _rich := PackedInt32Array()
var _block := PackedByteArray()    # 1 rock, 2 water
var _steep := PackedByteArray()    # 1 = a ramp: you walk up it, but nothing can stand on it
var _high := PackedFloat32Array()  # worked out when somebody first asks
var _hills: Hills
var nests: Array = []                 # where creatures nest: {"at" metres,"tier"}
var caches: Array = []                # hidden crates: {"at","kind","tier"}
var _surveys := {}
var _rng := RandomNumberGenerator.new()


func _init(world_seed: int) -> void:
	seed_value = world_seed
	_farm()
	var hills := Hills.new(world_seed, _block)
	_steep.resize(Defs.MAP.x * Defs.MAP.y)
	_soil = _wide(_soil, hills.soil, 0.0)
	_dep = _wide(_dep, hills.dep, 0)
	_rich = _wide(_rich, hills.rich, 0)
	_block = _wide(_block, hills.block, 1)          # what no region has opened yet is solid
	for i in hills.steep.size():
		if hills.steep[i] != 0:
			_steep[(i / OLD.x) * Defs.MAP.x + i % OLD.x + OLD.x] = 1
	_hills = hills
	nests = hills.nests
	caches = hills.caches
	for c: Vector2i in Halls.open_cells():      # the inside of the ore depot is the same for every seed
		_block[c.y * Defs.MAP.x + c.x] = 0
	_hide_caches()
	for c in Town.ground():               # the town is the same in every game
		_block[c.y * Defs.MAP.x + c.x] = 0


## Two regions side by side, laid into the top of an array for the whole map.
static func _wide(west: Variant, east: Variant, rest: Variant) -> Variant:
	var out: Variant = west.duplicate()
	out.clear()
	var blank: Variant = out.duplicate()
	blank.resize(Defs.MAP.x - OLD.x * 2)
	blank.fill(rest)
	for y in OLD.y:
		out.append_array(west.slice(y * OLD.x, (y + 1) * OLD.x))
		out.append_array(east.slice(y * OLD.x, (y + 1) * OLD.x))
		out.append_array(blank)
	blank.resize(Defs.MAP.x * (Defs.MAP.y - OLD.y))
	blank.fill(rest)
	out.append_array(blank)
	return out


## The Lowlands, on arrays of their own size. Nothing here may change: the same seed has to give the same land as before version 4.
func _farm() -> void:
	_rng.seed = hash([seed_value, "land"])
	var size := OLD.x * OLD.y
	_soil.resize(size)
	_dep.resize(size)
	_rich.resize(size)
	_block.resize(size)
	var plan := _plan()
	for cy in Defs.REGION.y:
		for cx in Defs.REGION.x:
			_fill(Vector2i(cx, cy), plan[Vector2i(cx, cy)])
	# room for the Warden fight, and a clear way out of every headquarters
	var mid := Vector2(Defs.PORTAL_CLAIM * Defs.CLAIM) + Vector2.ONE * Defs.CLAIM * 0.5
	for y in range(floori(mid.y - ARENA - 1.0), ceili(mid.y + ARENA + 1.0)):
		for x in range(floori(mid.x - ARENA - 1.0), ceili(mid.x + ARENA + 1.0)):
			if (Vector2(x, y) + Vector2.ONE * 0.5).distance_to(mid) <= ARENA + 0.71:
				_block[y * OLD.x + x] = 0
	for hq in Defs.HQ_CLAIMS:
		for y in range(5, 9):
			for x in range(2, 5):
				_block[(hq.y * Defs.CLAIM + y) * OLD.x + hq.x * Defs.CLAIM + x] = 0
	_open_up()


## A few crates in the Lowlands too, away from every headquarters.
func _hide_caches() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "crates"])
	var n := 0
	for i in 200:
		var p := Vector2i(rng.randi_range(2, OLD.x - 3), rng.randi_range(2, OLD.y - 3))
		var c := claim_of(p.x, p.y)
		if blocked(p.x, p.y) or maxi(absi(c.x - Defs.PORTAL_CLAIM.x), absi(c.y - Defs.PORTAL_CLAIM.y)) < 2 or Defs.HQ_CLAIMS.any(func(h: Vector2i) -> bool: return absi(h.x - c.x) + absi(h.y - c.y) < 2):
			continue
		caches.append({"at": (Vector2(p) + Vector2.ONE * 0.5) * Defs.CELL, "kind": ["cash", "goods"][n % 2], "tier": 0})
		n += 1
		if n == 4:
			return


# ---------------------------------------------------------------- height. Only for drawing: the rules are flat

## Metres above the plain at a place in metres, smooth between the middles of the cells.
func height(at: Vector2) -> float:
	if at.y >= Defs.LAND.y * Defs.CELL:
		return 0.0                        # the Rift is flat
	if _high.is_empty():
		_raise()
	var p := (at / Defs.CELL - Vector2.ONE * 0.5).clamp(Vector2.ZERO, Vector2(Defs.LAND - Vector2i.ONE))
	var x := mini(int(p.x), Defs.LAND.x - 2)
	var y := mini(int(p.y), Defs.LAND.y - 2)
	var i := y * Defs.LAND.x + x
	var k := p.x - x
	return lerpf(lerpf(_high[i], _high[i + 1], k), lerpf(_high[i + Defs.LAND.x], _high[i + Defs.LAND.x + 1], k), p.y - y)


## The same as a picture for the graphics card: one texel for the middle of each cell of the land.
func height_image() -> Image:
	if _high.is_empty():
		_raise()
	return Image.create_from_data(Defs.LAND.x, Defs.LAND.y, false, Image.FORMAT_RF, _high.to_byte_array())


func _raise() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "height"])
	var a := rng.randf() * TAU
	var b := rng.randf() * TAU
	var c := rng.randf() * TAU
	var w := OLD.x * 2
	var roll := PackedFloat32Array()          # long, low swells under everything
	roll.resize(w * OLD.y)
	var flats: Array[Vector3] = [Vector3(Defs.PORTAL_CLAIM.x * 8 + 4, Defs.PORTAL_CLAIM.y * 8 + 4, ARENA + 1.0)]
	for hq in Defs.HQ_CLAIMS:
		flats.append(Vector3(hq.x * 8 + 4, hq.y * 8 + 4, 5.7))
	flats.append(Vector3(OLD.x + Hills.LAIR.x, Hills.LAIR.y, Hills.LAIR_R + 1.0))      # the Warden's arena
	for y in OLD.y:
		for x in w:
			roll[y * w + x] = 0.5 + 0.34 * sin(x * 0.052 + y * 0.021 + a) + 0.24 * sin(y * 0.071 - x * 0.02 + b) + 0.1 * sin(x * 0.11 + y * 0.09 + c)
	var was := roll.duplicate()
	for f in flats:
		var level := was[int(f.y) * w + int(f.x)]
		var out := f.z + 9.0
		for y in range(maxi(0, floori(f.y - out)), mini(OLD.y, ceili(f.y + out))):
			for x in range(maxi(0, floori(f.x - out)), ceili(f.x + out)):
				var k := smoothstep(f.z, out, Vector2(x + 0.5 - f.x, y + 0.5 - f.y).length())
				var i := y * w + x
				roll[i] = lerpf(level, roll[i], k)
	# no claim may tilt so much that a building would hang in the air
	var most := 0.0
	for cy in Defs.REGION.y:
		for cx in Defs.REGION.x * 2:
			var lo := INF
			var hi := -INF
			for y in range(cy * 8, cy * 8 + 8):
				for x in range(cx * 8, cx * 8 + 8):
					lo = minf(lo, roll[y * w + x])
					hi = maxf(hi, roll[y * w + x])
			most = maxf(most, hi - lo)
	var part := minf(1.0, TILT / most)
	for i in roll.size():
		roll[i] = 0.55 + (roll[i] - 0.55) * part
	_high.resize(Defs.LAND.x * Defs.LAND.y)
	for y in OLD.y:
		for x in w:
			_high[y * Defs.LAND.x + x] = maxf(0.0, roll[y * w + x] + (_hills.lift[y * OLD.x + x - OLD.x] if x >= OLD.x else 0.0))
	# closed country goes on from the edge of the open one and sinks into the mist
	for y in Defs.LAND.y:
		var from := mini(y, OLD.y - 1) * Defs.LAND.x
		var south := maxi(0, y - OLD.y + 1)
		for x in range(0 if south > 0 else w, Defs.LAND.x):
			var off := maxi(south, x - w + 1)
			_high[y * Defs.LAND.x + x] = lerpf(_high[from + mini(x, w - 1)], 1.0, smoothstep(0.0, 26.0, off)) if off < 26 else 1.0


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


## The middle of a region's lair in metres, where its boss sleeps. INF for a region without one. The same for every seed.
static func lair(region: String) -> Vector2:
	return Vector2(Hills.LAIR + Vector2i(OLD.x, 0)) * Defs.CELL if region == "hills" else Vector2.INF


## Where the anchors rise, in metres: each on the shelf at the head of its own ramp out of the arena. The same for every seed.
static func anchor_spots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for way in Hills.ANCHORS:
		out.append((Vector2(Hills.anchor_cell(way) + Vector2i(OLD.x, 0)) + Vector2.ONE * 0.5) * Defs.CELL)
	return out


## Is this place (metres) where an anchor rises? Nothing is built there, or the way to it would be shut.
static func by_anchor(at: Vector2, more := 0.0) -> bool:
	return anchor_spots().any(func(p: Vector2) -> bool: return p.distance_to(at) <= 5.0 + more)


## A ramp, and the few cells in front of it and behind it, in the hills. Nothing is built there, so no way up is ever shut.
func way_up(x: int, y: int) -> bool:
	return x >= OLD.x and x < OLD.x * 2 and y >= 0 and y < OLD.y and _hills.way[y * OLD.x + x - OLD.x] > 0


## The claim a lair lies in. Nobody can buy it.
static func lair_claim(region: String) -> Vector2i:
	return Hills.LAIR_CLAIM + Vector2i(Defs.REGION.x, 0) if region == "hills" else Vector2i(-1, -1)


## Is this place (metres) inside a lair's arena? Nothing is built and nothing else spawns there.
static func in_lair(at: Vector2, more := 0.0) -> bool:
	return at.distance_to(lair("hills")) <= LAIR_R + more


## The smallest rectangle of cells that holds every open region. Whoever has to look at all the land looks only here.
static func open_land() -> Rect2i:
	var out := Rect2i()
	for r in Defs.REGIONS:
		if r.open:
			out = r.rect if out.size == Vector2i.ZERO else out.merge(r.rect)
	return Rect2i(out.position * Defs.CLAIM, out.size * Defs.CLAIM)


## Is this place (metres) off the land: in the Rift, or in the town?
static func in_rift(at: Vector2) -> bool:
	return at.y > Defs.LAND.y * Defs.CELL and not Halls.has(at)


## Is it on neither the land nor the map: in the Rift, or inside the ore depot?
static func off_land(at: Vector2) -> bool:
	return at.y > Defs.LAND.y * Defs.CELL


## Is this place (metres) in the town? in_rift is true there as well.
static func in_town(at: Vector2) -> bool:
	return in_rift(at) and at.x > (Defs.TOWN.position.x - 20) * Defs.CELL


## Which of the places that never see each other: 0 the land, 1 the Rift, 2 the inside of the ore depot, 3 the town.
static func side(at: Vector2) -> int:
	return 0 if not off_land(at) else 2 if Halls.has(at) else 3 if in_town(at) else 1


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


## A ramp between two terraces: open to walk on, but no place for a building.
func steep(x: int, y: int) -> bool:
	return inside(x, y) and _steep[y * Defs.MAP.x + x] > 0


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
	if not Defs.region_of(Vector2i(cx, cy)).get("open", false):
		out.blocked = Defs.CLAIM * Defs.CLAIM
		return out
	for y in range(cy * Defs.CLAIM, (cy + 1) * Defs.CLAIM):
		for x in range(cx * Defs.CLAIM, (cx + 1) * Defs.CLAIM):
			if blocked(x, y) or steep(x, y):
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
	for cy in Defs.REGION.y:
		for cx in Defs.REGION.x:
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
					_soil[p.y * OLD.x + p.x] = _rng.randf_range(0.55, 0.85)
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
		var i := p.y * OLD.x + p.x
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
	var i := p.y * OLD.x + p.x
	return _soil[i] == 0.0 and _dep[i] == 0 and _block[i] == 0


## Walks the whole map from the portal and knocks out rocks wherever something can't be reached.
func _open_up() -> void:
	var w := OLD.x
	var seen := PackedByteArray()
	seen.resize(OLD.x * OLD.y)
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
