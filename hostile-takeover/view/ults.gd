extends RefCounted
## The ultimates and the drawn attacks as you see them (6.5), for every player alike, out of the parts of spells.gd: black ink, bone and chrome, and
## one colour for each class. Only a look. moves.gd and six.gd know what is going on and call it: the things called "every frame" draw for this frame,
## the rest is for events and plays by itself.

const Spells := preload("spells.gd")
const K := Spells                      # its kinds and finishes
const BOMB_FALL := 0.32                # seconds a bomb falls from the plane
const BURSTS := 14                     # places Thousand Cuts bursts at, at most

var _view: Node3D
var _rng := RandomNumberGenerator.new()
var _spots := {}                       # pid -> where Thousand Cuts has cut
var _bombs := {}                       # bombs that lie: place as text -> {"at","r","born","seen","row"}
var _pods: Array[Dictionary] = []      # where a mech comes down: {"at","until"}: its blast is drawn by landed()
var _calm: Array[Dictionary] = []      # the same for Nobody Dies
var _since := {}                       # pid -> when their guns came out
var _row_n := 0                         # how many of a row have gone off, and when the last did
var _row_t := -9.0
var _due := {}                         # name -> when it may be drawn again


func _init(view: Node3D) -> void:
	_view = view


func clear() -> void:
	_spots.clear()
	_bombs.clear()
	_pods.clear()
	_calm.clear()
	_since.clear()
	_due.clear()


static func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


## For what has a nose (y) and a back (z): it looks along way, its back up. roll: radians it leans
static func _nose(way: Vector3, size: float, roll := 0.0) -> Basis:
	var y := way.normalized()
	var x := y.cross(Vector3.UP).normalized()
	return Basis(x, y, x.cross(y)) * Basis(Vector3.UP, roll) * Basis.from_scale(Vector3.ONE * size)


## True once in every seconds, for each name
func _now_and_then(id: String, seconds: float) -> bool:
	var now: float = _view.spells.now
	if now < float(_due.get(id, -1.0)) and float(_due[id]) - now < 5.0:
		return false
	_due[id] = now + seconds
	return true


## Places every gap metres along a line, no more than most: [[place, direction], ...]
static func _steps(pts: PackedVector2Array, gap: float, most: int) -> Array:
	var out := []
	var left := gap * 0.5
	for i in range(1, pts.size()):
		var d := pts[i - 1].distance_to(pts[i])
		while left <= d and d > 0.0 and out.size() < most:
			out.append([pts[i - 1].lerp(pts[i], left / d), (pts[i] - pts[i - 1]) / d])
			left += gap
		left -= d
	return out


# ---- the line somebody draws, every frame ----

## What will happen along it lies there already, as a ghost of itself. big: it is an ultimate that is called
func line(klass: String, pts: PackedVector2Array, big: bool) -> void:
	var sp: Spells = _view.spells
	var now: float = sp.now
	var end := pts[pts.size() - 1]
	var c: Color = K.OF_CLASS.get(klass, K.BONE)
	match klass:
		"blade":
			for s: Array in _steps(pts, 1.7, 10):
				sp.solid("sword", Spells._along(-_v3(s[1]), 1.5, 1.57), _v3(s[0] + s[1] * 0.7, 0.18), K.BONE, K.GHOST, 0.35 + 0.25 * sin(now * 10.0 - s[0].x))
		"blast":
			var gap: float = Fighter.CARPET_GAP if big else Fighter.BOMB_GAP
			for s: Array in _steps(pts, gap, 10):
				sp.solid("bomb", Spells._along(Vector3(0.25, 1.0, 0.0), 0.8, s[0].x), _v3(s[0], 0.25 + 0.12 * sin(now * 7.0 + s[0].x)), K.FIRE, K.GHOST, 0.5)
				sp.flat(K.TARGET, s[0], 0.75, Color(K.FIRE, 0.7), fposmod(now * 1.2, 1.0))
		"engineer":
			if big:
				sp.flat(K.TARGET, end, Fighter.MECH_R, K.LIME, fposmod(now * 0.9, 1.0))
				sp.solid("pod", Basis(Vector3.UP, now) * Basis.from_scale(Vector3.ONE * 2.2), _v3(end, 0.4 + 0.15 * sin(now * 5.0)), K.LIME, K.GHOST, 0.4, 0.35)
			else:
				for p: Vector2 in [pts[0], end]:
					sp.solid("coil", Basis.from_scale(Vector3.ONE * 0.6), _v3(p), K.LIME, K.GHOST, 0.5)
				var last := pts[0]
				for s: Array in _steps(pts, 2.4, 8):
					sp.line(K.BOLT_K, _v3(last, 0.6), _v3(s[0], 0.6), 0.5, K.LIME, 0.45, s[0].x)
					last = s[0]
				sp.line(K.BOLT_K, _v3(last, 0.6), _v3(end, 0.6), 0.5, K.LIME, 0.45, 2.0)
		"medic":
			for s: Array in _steps(pts, 1.6, 10):
				sp.solid("cross", Basis(Vector3.UP, now * 2.0 + s[0].x) * Basis.from_scale(Vector3.ONE * 0.42), _v3(s[0], 0.5 + 0.12 * sin(now * 6.0 + s[0].x)), K.GREEN, K.GHOST, 0.5)
		"mage":
			for s: Array in _steps(pts, Fighter.SPINE_GAP if not big else 2.2, 10):
				sp.solid("shard", Spells._along(Vector3(s[1].x * 0.3, 1.0, s[1].y * 0.3), 1.0, s[0].x) * Basis.from_scale(Vector3(0.9, 0.9 + 0.2 * sin(now * 8.0 - s[0].x), 0.9)), _v3(s[0]), K.ICE, K.ICY, 0.5, 0.35)
			if big:
				sp.flat(K.SNOW, end, 1.8, Color(K.ICE, 0.8), 0.4)


# ---- the Lawyer: Thousand Cuts, and the drawn dash ----

func cuts(pid: int, at: Vector2) -> void:
	var sp: Spells = _view.spells
	_spots[pid] = []
	sp.leave(K.SEAL, at, 3.2, 1.1, K.WAX)
	sp.leave(K.TEAR, at, 5.0, 0.5, K.BONE)
	sp.leave(K.SPLASH, at, 1.8, 2.2, K.BONE)
	sp._papers(at, 18, 5.0)
	for i in 6:                            # he goes up in ink
		var a := i * TAU / 6.0
		sp.puff(K.SMOKE_K, _v3(at, 0.9), Vector3(cos(a) * 3.0, 1.2, sin(a) * 2.4), 0.8, 2.0, 0.6, Color(0.15, 0.14, 0.16, 0.95))
		sp.streak(K.BRUSH_K, _v3(at, 1.0), _v3(at + Vector2(cos(a), sin(a)) * 3.4, 1.3), 0.9, 0.35, K.BONE if i % 2 else K.WAX, i * 0.015)
	sp.puff(K.STAR_K, _v3(at, 1.2) + Vector3(0, 0, 0.5), Vector3.ZERO, 5.0, 7.0, 0.26, K.BONE)
	_view.flash(at, 1.6, K.BONE, 7.0, 11.0, 0.35)


## Every frame while he cuts and nobody sees him: the court's seal runs along under him, and blades turn round the place
func cutting(v: RefCounted) -> void:
	var sp: Spells = _view.spells
	sp.flat(K.SEAL, v.at, 2.6, Color(K.BONE, 0.8), 1.0, 0.4)
	for i in 5:
		var a := sp.now * 9.0 + i * TAU / 5.0
		var out := Vector2(cos(a), sin(a))
		sp.solid("sword", Spells._along(_v3(out.orthogonal() * (1.0 if i % 2 else -1.0) + out * 0.2, 0.25 * sin(a)), 1.6, 1.2), _v3(v.at + out * 1.5, 1.0 + 0.35 * sin(i * 2.4)), K.BONE, K.GHOST, 0.5, 0.0, i)


func cut(pid: int, from: Vector2, at: Vector2, n: int) -> void:
	var sp: Spells = _view.spells
	var way := (at - from).normalized() if at.distance_to(from) > 0.1 else Vector2.RIGHT
	var over := at + way * 1.8
	sp.streak(K.BRUSH_K, _v3(from, 1.0), _v3(over, 1.1), 2.2, 0.5, K.BONE)
	sp.streak(K.BRUSH_K, _v3(from, 0.6), _v3(over, 0.7), 1.0, 0.7, K.WAX, 0.02)
	var tilt := _rng.randf_range(-1.0, 1.0)
	var across := Vector3(cos(tilt) * 2.1, sin(tilt) * 1.1, 0.0)
	var mid := _v3(at, 1.2) + Vector3(0, 0, 0.4)
	sp._play({"what": "fly", "id": "sword", "a": mid - across, "b": mid + across, "size": -2.4, "c": K.BONE, "f": K.CHROME, "g": 0.6, "life": 0.11})
	sp.streak(K.STREAK_K, mid - across, mid + across, 0.30, 1.1, K.WAX if n % 2 else K.BONE, 0.05)      # the cut stays open in the air
	sp.puff(K.STAR_K, mid, Vector3.ZERO, 1.8, 2.8, 0.18, K.BONE, 0.04)
	sp.puff(K.CUT_K, mid + Vector3(0, _rng.randf_range(-0.2, 0.3), 0.1), Vector3.ZERO, 2.6, 3.3, 0.40, K.WAX if n % 2 else K.BONE, 0.02)
	sp.puff(K.SPRAY_K, mid, Vector3.ZERO, 1.4, 2.2, 0.35, K.WAX, 0.04)
	sp.leave(K.SPLASH, at + Vector2(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.4, 0.4)), _rng.randf_range(0.7, 1.2), 2.4, K.WAX, 0.05)
	sp._papers(at, 3, 3.0)
	if not _spots.has(pid):
		_spots[pid] = []
	for p: Vector2 in _spots[pid]:
		if p.distance_to(at) < 0.9:
			return
	if _spots[pid].size() < BURSTS:
		_spots[pid].append(at)


## The sword goes back, and everything he cut bursts. grade: 0..3
func sheathe(pid: int, at: Vector2, grade: int) -> void:
	var sp: Spells = _view.spells
	sp.leave(K.TEAR, at, 2.6 + grade * 0.7, 0.4, Color(K.BONE, 0.6))
	sp.leave(K.SEAL, at, 2.0 + grade * 0.4, 1.0, K.WAX)
	sp.puff(K.STAR_K, _v3(at, 1.2) + Vector3(0, 0, 0.6), Vector3.ZERO, 2.0 + grade * 0.4, 3.0 + grade * 0.6, 0.22, K.BONE)
	var i := 0
	for p: Vector2 in _spots.get(pid, []):
		var wait := 0.03 + i * 0.035
		for q: float in [-1.0, 1.0]:
			sp.streak(K.BRUSH_K, _v3(p + Vector2(-2.0 * q, 0.3), 2.3), _v3(p + Vector2(2.0 * q, 0.3), 0.3), 1.1 + grade * 0.2, 0.45, K.BONE if q > 0.0 else K.WAX, wait + (0.0 if q > 0.0 else 0.04))
		sp.puff(K.STAR_K, _v3(p, 1.1) + Vector3(0, 0, 0.6), Vector3.ZERO, 2.4 + grade * 0.6, 3.6 + grade, 0.24, K.BONE, wait)
		sp.puff(K.SPRAY_K, _v3(p, 1.1) + Vector3(0, 0, 0.5), Vector3.ZERO, 2.6, 3.8 + grade * 0.4, 0.5, K.WAX, wait)
		sp.puff(K.CUT_K, _v3(p, 1.3) + Vector3(0, 0, 0.5), Vector3.ZERO, 3.0, 4.0, 0.45, K.BONE, wait + 0.03)
		sp.leave(K.SPLASH, p, 1.5 + grade * 0.2, 2.4, K.WAX, wait)
		sp.leave(K.TEAR, p, 2.4, 0.4, K.BONE, wait)
		if grade == 3 and i < 6:           # the best click: a sword comes down on each of them
			sp._play({"what": "fly", "id": "sword", "a": _v3(p, 8.0), "b": _v3(p, 0.0), "size": -3.0, "c": K.BONE, "f": K.CHROME, "g": 0.5, "life": 0.1}, wait)
			sp._play({"what": "blade", "at": p, "way": Vector3(_rng.randf_range(-0.2, 0.2), 1.0, 0.0), "size": 3.0, "life": 1.1}, wait + 0.1)
		i += 1
	sp._papers(at, 10 + grade * 4, 4.0)
	_spots.erase(pid)


## Every frame while the dash runs: he is the point of a blade
func dashing(v: RefCounted, dir: float) -> void:
	var sp: Spells = _view.spells
	var g := _v3(Vector2.from_angle(dir))
	var p := _v3(v.at, 1.05)
	sp.solid("sword", Spells._along(-g, 3.0, 1.2), p + g * 2.0, K.BONE, K.CHROME, 0.7)
	sp.line(K.STREAK_K, p - g * 4.5, p + g * 1.6, 1.3, K.BONE)


func dash(pts: PackedVector2Array) -> void:
	var sp: Spells = _view.spells
	sp.leave(K.TEAR, pts[0], 3.0, 0.4, K.BONE)
	sp._papers(pts[0], 9, 3.5)
	var gone := 0.0
	for i in range(1, pts.size()):
		var d := pts[i - 1].distance_to(pts[i])
		var wait := gone / Fighter.DASH_SPEED
		var on := (pts[i] - pts[i - 1]).normalized() * 0.5
		if d > 0.2:
			sp.streak(K.BRUSH_K, _v3(pts[i - 1] - on, 0.9), _v3(pts[i] + on, 0.9), 1.8, 0.65, K.BONE, wait)
			sp.streak(K.BRUSH_K, _v3(pts[i - 1], 0.4), _v3(pts[i], 0.4), 0.7, 0.9, K.WAX, wait + 0.03)
		gone += d
	for s: Array in _steps(pts, 2.2, 9):
		sp.leave(K.SPLASH, s[0], _rng.randf_range(0.7, 1.2), 1.8, K.WAX if _rng.randf() < 0.5 else K.BONE, 0.12)
		sp._papers(s[0], 2, 2.0)
		sp.puff(K.CUT_K, _v3(s[0], 1.0) + Vector3(0, 0, 0.3), Vector3.ZERO, 2.0, 2.7, 0.38, K.BONE if _rng.randf() < 0.6 else K.WAX, gone_at(pts, s[0]) + 0.03)


## Seconds until the dash is at p
static func gone_at(pts: PackedVector2Array, p: Vector2) -> float:
	return pts[0].distance_to(p) / Fighter.DASH_SPEED


# ---- the Banker: Bullet Storm, and the marks ----

func storm(pid: int, at: Vector2) -> void:
	var sp: Spells = _view.spells
	_since[pid] = sp.now
	sp.leave(K.TEAR, at, 4.5, 0.5, K.GOLD)
	sp._play({"what": "flat", "k": K.CHART, "at": at, "r": 3.0, "life": 1.3, "c": K.GOLD, "s": 1.0, "dir": 0.0})
	sp.puff(K.STAR_K, _v3(at, 1.6) + Vector3(0, 0, 0.5), Vector3.ZERO, 5.0, 7.0, 0.26, K.GOLD)
	for i in 14:
		var a := i * TAU / 14.0
		sp.chunk("coin", _v3(at, 0.6), Vector3(cos(a) * 3.5, _rng.randf_range(5.0, 8.0), sin(a) * 3.0), 0.3, 1.2, K.GOLD, K.GILT, 0.4)
	_view.flash(at, 1.8, K.GOLD, 8.0, 12.0, 0.4)


## Every frame of the storm: a fan of guns over his back, their fire, what they throw out
func storming(v: RefCounted, dir: float, delta: float) -> void:
	var sp: Spells = _view.spells
	var fx: Node3D = _view.fx
	var now := sp.now
	var out := clampf((now - float(_since.get(v.pid, now - 1.0))) * 4.0, 0.05, 1.0)
	var look := Vector2.from_angle(dir)
	var side := look.orthogonal()
	var n := 6
	sp.flat(K.CHART, v.at, 2.3, Color(K.GOLD, 0.7), 0.6, 1.0)
	for i in n:
		var a := (i - (n - 1) * 0.5) / n * 2.7
		var p: Vector2 = v.at - look * (0.9 * cos(a)) + side * sin(a) * 2.2 * out
		var kick := 0.18 * maxf(0.0, sin(now * 38.0 + i * 2.1))
		var way := Vector3(look.x, -0.10, look.y)
		var base := _v3(p, 1.7 + 0.9 * cos(a) + 0.1 * sin(now * 6.0 + i)) - way * kick
		sp.solid("gun", _nose(way, 1.2 * out, 0.0), base, K.GOLD, K.GILT if i % 2 else K.CHROME, 0.1)
		var tip := base + way * 1.3
		if out < 1.0:
			continue
		if kick > 0.09:
			sp.card(K.MUZZLE_K, tip + way * 0.25 + Vector3(0, 0, 0.1), 1.5, 1.5, K.GOLD, 0.25, _rng.randf())
			sp.line(K.TAIL_K, tip + way * 1.5, tip - way * 0.1, 0.6, K.GOLD, 0.1, i)
		if _rng.randf() < delta * 15.0:
			var g := look.rotated(_rng.randf_range(-Fighter.STORM_HALF, Fighter.STORM_HALF))
			var far := _rng.randf_range(Fighter.STORM_LEN * 0.65, Fighter.STORM_LEN)
			var end := _v3(v.at + g * far, 0.3)
			sp.streak(K.STREAK_K, tip, end, 0.42, 0.10, K.GOLD)
			if _rng.randf() < 0.4:
				sp.puff(K.SPRAY_K, end + Vector3(0, 0.3, 0), Vector3.ZERO, 1.0, 1.7, 0.3, K.GOLD, 0.05)
				if _rng.randf() < 0.5:
					sp.puff(K.JET_K, end + Vector3(0, 0.2, 0), Vector3.ZERO, 0.7, 1.1, 0.4, K.GOLD, 0.05)
					sp.leave(K.SPLASH, Vector2(end.x, end.z), 0.45, 1.0, K.GOLD, 0.05)
				fx.burst(Vector2(end.x, end.z), 0.2, 2, 4.0, 0.5, 0.12, K.GOLD, 5, 11.0)
			if _rng.randf() < 0.5:         # an empty case
				sp.chunk("bullet", base, _v3(side * (2.5 if a > 0.0 else -2.5) - look, 3.0), 0.42, 0.7, K.GOLD, K.GILT, 0.2)
	for q: float in [-1.0, 1.0]:               # belts of rounds that run up to the guns
		for i in 9:
			var k := fposmod(i / 9.0 + now * 0.9, 1.0)
			var b := _v3(v.at - look * 0.5 + side * q * (0.35 + 1.5 * k) * out, 0.7 + 1.6 * k + 0.35 * sin(k * PI))
			sp.solid("bullet", _nose(way_up(look, side * q, k), 0.42), b, K.GOLD, K.GILT, 0.2)
	if _now_and_then("smoke%d" % v.pid, 0.12):
		sp.puff(K.SMOKE_K, _v3(v.at + look * 1.2, 2.2), Vector3(look.x, 1.6, look.y), 0.5, 1.5, 0.6, Color(K.SMOKE, 0.45))


static func way_up(look: Vector2, side: Vector2, k: float) -> Vector3:
	return Vector3(look.x + side.x * 0.2, 0.25 - 0.3 * k, look.y + side.y * 0.2)


## Every frame, for each creature that is marked: a coin over its head for each shot it is due
func mark(at: Vector2, top: float, n: int) -> void:
	var sp: Spells = _view.spells
	var now := sp.now
	sp.flat(K.TARGET, at, 0.95 + 0.25 * n, K.GOLD, 0.55 + 0.35 * sin(now * 9.0))
	for i in n:
		var a := now * 3.0 + i * TAU / n
		var p := _v3(at, top + 0.6) + (Vector3(cos(a), 0, sin(a)) * 0.42 if n > 1 else Vector3.ZERO)
		sp.solid("coin", Basis(Vector3.UP, now * 5.0 + i) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3.ONE * 0.55), p, K.GOLD, K.GILT, 0.5)


func bolt(at: Vector2, to: Vector2) -> void:
	var sp: Spells = _view.spells
	var way := (to - at).normalized()
	var a := _v3(at + way * 0.8, 1.3)
	var b := _v3(to, 1.0)
	sp.streak(K.STREAK_K, a, b + _v3(way), 1.3, 0.20, K.GOLD)
	sp.streak(K.BRUSH_K, a, b, 0.6, 0.35, K.BONE, 0.02)
	sp._play({"what": "fly", "id": "bullet", "a": a, "b": b, "size": -1.5, "c": K.GOLD, "f": K.CHROME, "g": 0.5, "life": 0.07})
	sp.puff(K.MUZZLE_K, a + _v3(way) * 0.4, Vector3.ZERO, 1.6, 2.4, 0.16, K.GOLD)
	sp.puff(K.SPRAY_K, b + Vector3(0, 0, 0.4), Vector3.ZERO, 2.2, 3.2, 0.45, K.GOLD, 0.05)
	sp.puff(K.STAR_K, b + Vector3(0, 0, 0.5), Vector3.ZERO, 2.6, 3.8, 0.22, K.GOLD, 0.05)
	sp.leave(K.TEAR, to, 2.0, 0.35, K.GOLD, 0.05)
	for i in 6:
		var g := way.rotated(_rng.randf_range(-1.0, 1.0)) * _rng.randf_range(2.0, 5.0)
		sp.chunk("coin", b, Vector3(g.x, _rng.randf_range(3.0, 6.0), g.y), 0.24, 0.9, K.GOLD, K.GILT, 0.4, 0.05)
	_view.fx.burst(to, 1.0, 8, 6.0, 0.35, 0.1, K.GOLD, 2)
	_view.flash(to, 1.3, K.GOLD, 5.0, 7.0, 0.2)


# ---- the Liquidator: Carpet Bomb, and the trail of bombs ----

## The plane, this frame. p: where it is over the ground, way: where it goes, turn: how sharply (-1..1)
func bomber(p: Vector2, way: Vector2, turn: float, high: float, delta: float) -> void:
	var sp: Spells = _view.spells
	var g := _v3(way)
	var mid := _v3(p, high)
	var hold := _nose(g, 5.6, turn + 0.05 * sin(sp.now * 5.0))
	sp.solid("plane", hold, mid, K.FIRE, K.CHROME, 0.12)
	for q: float in [-1.0, 1.0]:
		for x: float in [0.225, 0.36]:         # fire out of four engines, with a white heart
			var from := mid + hold * Vector3(x * q, -0.15 - (x - 0.225) * 0.75, -0.02)
			sp.line(K.TAIL_K, from - g * (3.6 - x * 3.0), from + g * 0.25, 0.75, K.FIRE, 0.0, q + x * 9.0)
			sp.line(K.STREAK_K, from - g * 1.3, from + g * 0.1, 0.34, Color(1.0, 0.9, 0.7))
			sp.card(K.GLOW_K, from, 0.9, 0.9, Color(K.FIRE, 0.7))
		var tip := mid + hold * Vector3(0.68 * q, -0.28, 0.15)
		sp.line(K.STREAK_K, tip - g * 4.5, tip, 0.14, Color(K.BONE, 0.7))
		if sin(sp.now * 14.0) > 0.0:
			sp.card(K.STAR_K, tip + Vector3(0, 0.05, 0.1), 0.9, 0.9, K.WAX if q > 0.0 else K.LIME, 0.5)
	if _now_and_then("bomber", 0.05):
		for q: float in [-0.29, 0.29]:
			sp.puff(K.SMOKE_K, mid + hold * Vector3(q, -0.75, 0), Vector3(0, 0.6, 0), 0.6, 1.7, 0.9, Color(K.SMOKE.darkened(0.4), 0.55))
	if _now_and_then("bay", 0.09):             # what holds the bombs lets go in sparks
		sp.puff(K.SPRAY_K, mid - Vector3(0, 0.5, 0), Vector3(0, -2.0, 0), 0.8, 1.6, 0.35, K.FIRE)
	_view.fx.decal(p, Vector2(6.6, 4.4), Color(0, 0, 0, 0.6), 0)
	_view._wants.append({"id": "bomber", "at": p, "h": high, "c": K.FIRE, "e": 4.0, "r": 10.0, "w": 2.4})


## A bomb of a player's that lies there, every frame. falls: it came out of the plane
func bomb(z: Dictionary) -> void:
	var sp: Spells = _view.spells
	var now := sp.now
	var at := Vector2(z.x, z.y)
	var key := "%d,%.1f,%.1f" % [int(z.get("cid", 0)), z.x, z.y]
	var row: bool = z.get("row", false)
	var e: Dictionary = _bombs.get(key, {})
	if e.is_empty():
		e = {"at": at, "r": float(z.r), "born": now, "seen": now, "row": row, "fall": z.has("carpet")}
		_bombs[key] = e
	e.seen = now
	var age: float = now - e.born
	var left := float(z.left)
	var s := fposmod(z.x * 0.37 + z.y * 0.71, 1.0)
	var y := 0.0
	if e.fall and age < BOMB_FALL:
		var k := age / BOMB_FALL
		sp.solid("bomb", Spells._along(Vector3(0.35 * (1.0 - k), 1.0, 0.0), 1.5), _v3(at, 3.0 * (1.0 - k * k)), K.FIRE, K.CHROME, 0.3)
		sp.line(K.STREAK_K, _v3(at, 3.0 * (1.0 - k * k) + 2.6), _v3(at, 3.0 * (1.0 - k * k) + 1.0), 0.5, K.BONE)
		sp.flat(K.TARGET, at, 0.9, Color(K.FIRE, 0.7), k)
		return
	if e.fall and not e.has("hit"):
		e.hit = true
		sp.puff(K.SMOKE_K, _v3(at, 0.2), Vector3(0, 0.8, 0), 0.7, 1.6, 0.5, Color(K.SMOKE, 0.6))
		sp.puff(K.JET_K, _v3(at, 0.5), Vector3.ZERO, 0.9, 1.2, 0.45, K.FIRE)
		_view.fx.dust(at, 4, 0.8)
	var quick := 22.0 if left < 1.0 else 7.0
	var lit := sin(now * quick + s * 6.0) > 0.1
	sp.solid("bomb", Spells._along(Vector3(0.55 * sin(s * 40.0), 1.0, 0.35 * cos(s * 40.0)), 1.35, s * 6.0), _v3(at, y - 0.12), K.FIRE, K.CHROME, 0.35 if lit else 0.0)      # its nose is in the ground
	if lit:
		sp.card(K.STAR_K, _v3(at, 1.25) + Vector3(0, 0, 0.2), 0.8, 0.8, K.FIRE, 0.5)
	sp.flat(K.TARGET, at, e.r if not row else 1.0, Color(K.FIRE, 0.75 if not row else 0.6), clampf(1.0 - left, 0.0, 1.0), s)
	_view.fx.decal(at, Vector2(1.5, 1.0), Color(0, 0, 0, 0.7), 0)
	_view.fx.decal(at, Vector2(2.8, 2.2), Color(K.FIRE, 0.35), 1)


## A charge in the air, or stuck to something. k: how close it is to going off, 0..1
func charge(p: Vector3, c: Color, k: float) -> void:
	var sp: Spells = _view.spells
	sp.solid("bomb", Basis(Vector3(0.4, 1, 0.3).normalized(), sp.now * 7.0) * Basis(Vector3.RIGHT, 0.7) * Basis.from_scale(Vector3.ONE * (0.85 + 0.3 * k)), p - Vector3(0, 0.3, 0), c, K.CHROME, 0.3 + 0.7 * k)
	sp.card(K.GLOW_K, p, 1.7 + k, 1.7 + k, Color(c, 0.6))
	sp.card(K.STAR_K, p + Vector3(0, 0.25, 0.3), 0.9 + k, 0.9 + k, c, 0.5)


## The trail is laid: fire runs along the fuse
func trail(pts: PackedVector2Array) -> void:
	var sp: Spells = _view.spells
	var i := 0
	for s: Array in _steps(pts, 0.8, 22):
		sp.puff(K.ROLL_K, _v3(s[0], 0.25), Vector3(0, 0.8, 0), 0.3, 0.75, 0.3, K.FIRE, i * 0.022)
		i += 1
	sp.puff(K.STAR_K, _v3(pts[0], 0.8), Vector3.ZERO, 1.8, 2.6, 0.2, K.FIRE)


# ---- the Engineer: Mech Drop, and the live wire ----

func mech(at: Vector2, t: float) -> void:
	_pods.append({"at": at, "until": _view.spells.now + t + 0.5})
	_view.spells.leave(K.FIELD, at, 2.4, t, K.LIME)


## The pod on its way down, every frame. k: 0..1
func pod(at: Vector2, k: float) -> void:
	var sp: Spells = _view.spells
	var high := 11.0 * (1.0 - k * k)
	var p := _v3(at, high)
	sp.flat(K.TARGET, at, Fighter.MECH_R, K.LIME, k)
	sp.solid("pod", Basis(Vector3.UP, k * 2.0) * Basis.from_scale(Vector3.ONE * 3.0), p, K.LIME, K.CHROME, 0.25)
	sp.line(K.TAIL_K, p + Vector3(0, 9.0, 0), p + Vector3(0, 0.2, 0), 3.4, K.LIME, 0.0, 3.0)
	for i in 4:                                # its jets burn against the fall
		var a := i * TAU / 4.0 + PI / 4 + k * 2.0
		var j := p + Vector3(cos(a), 0.0, -sin(a)) * 0.95
		sp.line(K.TAIL_K, j - Vector3(0, 1.6 + 0.4 * sin(sp.now * 40.0 + i), 0), j + Vector3(0, 0.3, 0), 0.6, K.LIME, 0.0, i)
	for q: float in [-0.7, 0.7]:
		sp.line(K.STREAK_K, p + Vector3(q, 12.0, 0), p + Vector3(q, 2.0, 0), 0.5, K.LIME)
	if k > 0.7 and _now_and_then("pod", 0.03):
		var a := _rng.randf() * TAU
		sp.puff(K.SMOKE_K, _v3(at + Vector2(cos(a), sin(a)) * 0.8, 0.2), Vector3(cos(a) * 7.0, 0.5, sin(a) * 5.0), 0.7, 1.9, 0.6, Color(K.SMOKE, 0.6))
	_view.fx.decal(at, Vector2(1.5 + 3.5 * k, 1.0 + 2.6 * k), Color(0, 0, 0, 0.8 * k), 0)
	_view._wants.append({"id": "pod", "at": at, "h": minf(high, 5.0) + 1.0, "c": K.LIME, "e": 5.0 * k, "r": 11.0, "w": 3.0})


func landed(at: Vector2) -> void:
	var sp: Spells = _view.spells
	sp.blast(at, 3.4, K.LIME, true, "crackle")
	for i in 8:
		var a := i * TAU / 8.0
		var g := Vector3(cos(a), 0.06, sin(a) * 0.85)
		sp.puff(K.SMOKE_K, _v3(at, 0.3) + g, g * 9.0, 0.9, 2.4, 1.0, Color(0.42, 0.42, 0.36, 0.7), 0.04)
	sp.leave(K.TEAR, at, 7.0, 0.6, K.BONE, 0.05)
	sp.leave(K.FIELD, at, Fighter.MECH_R, 1.8, K.LIME)
	for i in 6:                            # the shell of the pod is thrown off, and current runs out over the ground
		var a := i * TAU / 6.0 + 0.3
		var g := Vector2(cos(a), sin(a))
		sp.chunk("plate", _v3(at + g * 0.8, 1.4), Vector3(g.x * 6.5, _rng.randf_range(5.0, 8.0), g.y * 5.5), 1.2, 1.7, K.BONE.darkened(0.45), K.CHROME, 0.1)
		sp.streak(K.BOLT_K, _v3(at, 0.5), _v3(at + g * _rng.randf_range(3.5, 5.0), 0.1), 1.5, 0.45, K.LIME, 0.02 * i, 1.0)
	sp.streak(K.BOLT_K, _v3(at + Vector2(0.6, 0), 14.0), _v3(at, 0.5), 2.6, 0.35, K.LIME, 0.0, 1.0)


## Round the mech, every frame
func round_mech(at: Vector2, top: float, pid: int) -> void:
	var sp: Spells = _view.spells
	sp.flat(K.FIELD, at, 2.1, Color(K.LIME, 0.75), 0.5, 0.3)
	if _now_and_then("mech%d" % pid, 0.16):
		var a := _rng.randf() * TAU
		var p := _v3(at, top * 0.75) + Vector3(cos(a) * 0.7, 0, 0.4)
		sp.streak(K.BOLT_K, p, p + Vector3(cos(a) * 1.1, _rng.randf_range(-1.0, 0.6), 0.2), 0.6, 0.18, K.LIME)
	if _now_and_then("mechsmoke%d" % pid, 0.14):
		sp.puff(K.SMOKE_K, _v3(at + Vector2(_rng.randf_range(-0.5, 0.5), -0.2), top), Vector3(0, 1.8, 0), 0.4, 1.1, 0.8, Color(K.SMOKE.darkened(0.3), 0.6))


func mech_ends(at: Vector2) -> void:
	var sp: Spells = _view.spells
	sp.blast(at, 1.8, K.LIME, true, "air")
	for i in 5:
		var a := i * TAU / 5.0
		sp.chunk("plate", _v3(at, 1.4), Vector3(cos(a) * 4.0, _rng.randf_range(4.0, 7.0), sin(a) * 3.5), 0.9, 1.4, K.BONE.darkened(0.45), K.CHROME, 0.1)


## The live wire, every frame. k: how much of it is there
func wire(pts: PackedVector2Array, k: float) -> void:
	var sp: Spells = _view.spells
	var end := pts[pts.size() - 1]
	var knots := [pts[0]]
	for s: Array in _steps(pts, 2.2, 9):
		if s[0].distance_to(end) > 1.2 and s[0].distance_to(pts[0]) > 1.2:
			knots.append(s[0])
	knots.append(end)
	for i in knots.size():
		var tall := 0.85 if i == 0 or i == knots.size() - 1 else 0.0
		if tall > 0.0:
			sp.solid("coil", Basis(Vector3.UP, i) * Basis.from_scale(Vector3.ONE * tall * maxf(k, 0.05)), _v3(knots[i]), K.LIME, K.CHROME, 0.4)
			sp.card(K.GLOW_K, _v3(knots[i], 1.2 * k), 1.6, 1.6, Color(K.LIME, 0.8 * k))
			_view.fx.decal(knots[i], Vector2(1.5, 1.0), Color(0, 0, 0, 0.7), 0)
		else:
			sp.solid("bullet", Basis.from_scale(Vector3(1.1, -1.0 * maxf(k, 0.05), 1.1)), _v3(knots[i], 1.0 * k), K.LIME, K.CHROME, 0.3)
		if i > 0:
			var a := _v3(knots[i - 1], (1.2 if i == 1 else 1.0) * k)
			var b := _v3(knots[i], (1.2 if i == knots.size() - 1 else 1.0) * k)
			sp.line(K.BOLT_K, a, b, 1.3, K.LIME, 1.0 - k, i, 1.0)
			sp.line(K.BOLT_K, a - Vector3(0, 0.5, 0), b - Vector3(0, 0.5, 0), 0.8, K.LIME, 1.0 - 0.8 * k, i + 20.0)
			var run := fposmod(sp.now * 1.7 + i * 0.37, 1.0)      # a ball of it that runs along the wire, and sparks that drip
			sp.card(K.STAR_K, a.lerp(b, run) + Vector3(0, 0, 0.2), 1.3 * k, 1.3 * k, K.LIME, 0.5)
			sp.card(K.GLOW_K, a.lerp(b, run), 1.2, 1.2, Color(K.LIME, 0.8 * k))
			if _now_and_then("wire%d" % i, 0.16):
				sp.puff(K.SPRAY_K, a.lerp(b, _rng.randf()), Vector3(0, -0.8, 0), 0.6, 1.2, 0.4, K.LIME)
			_view.fx.decal((knots[i - 1] + knots[i]) * 0.5, Vector2(3.0, 2.2), Color(K.LIME, 0.45 * k), 1)


func bite(at: Vector2, top: float) -> void:
	var sp: Spells = _view.spells
	for i in 2:
		var a := _rng.randf() * TAU
		sp.streak(K.BOLT_K, _v3(at, 0.1) + Vector3(0, 0, 0.4), _v3(at, top * _rng.randf_range(0.6, 1.1)) + Vector3(cos(a) * 0.8, 0, 0.4), 0.8, 0.22, K.LIME, i * 0.05)
	sp.puff(K.SPRAY_K, _v3(at, top * 0.5) + Vector3(0, 0, 0.6), Vector3.ZERO, 1.3, 2.2, 0.35, K.LIME)


func shot(from: Vector3, to: Vector2) -> void:
	var sp: Spells = _view.spells
	sp.streak(K.BOLT_K, from, _v3(to, 1.0), 0.9, 0.18, K.LIME)
	sp.puff(K.STAR_K, from, Vector3.ZERO, 0.9, 1.4, 0.12, K.LIME)
	sp.puff(K.STAR_K, _v3(to, 1.0) + Vector3(0, 0, 0.4), Vector3.ZERO, 0.9, 1.4, 0.14, K.LIME, 0.02)


# ---- the Medic: Nobody Dies, Emergency rounds, the shield ----

func nobody(at: Vector2) -> void:
	var sp: Spells = _view.spells
	_calm.append({"at": at, "until": sp.now + 0.5})
	sp._play({"what": "cross", "at": at, "size": 3.2, "life": 1.5, "c": K.GREEN})
	sp._play({"what": "ring", "at": at, "r": Fighter.NOBODY_R * 1.5, "life": 0.8, "c": K.GREEN})
	sp.leave(K.PULSE, at, Fighter.NOBODY_R, 1.8, K.GREEN)
	sp._play({"what": "wings", "at": at, "size": 6.4, "life": 1.5, "c": K.GREEN})
	sp.puff(K.SPRAY_K, _v3(at, 1.6) + Vector3(0, 0, 0.5), Vector3.ZERO, 6.0, 8.5, 0.7, K.GREEN)
	sp.leave(K.TEAR, at, Fighter.NOBODY_R * 1.8, 0.6, K.GREEN)
	sp.puff(K.STAR_K, _v3(at, 1.6) + Vector3(0, 0, 0.6), Vector3.ZERO, 7.0, 10.0, 0.32, K.GREEN)
	for i in 18:
		var a := i * TAU / 18.0
		var far := _rng.randf_range(1.5, 5.0)
		sp.puff(K.CROSS_K, _v3(at + Vector2(cos(a), sin(a) * 0.85) * far, 0.3), Vector3(0, _rng.randf_range(4.0, 8.0), 0), 0.25, 0.75, _rng.randf_range(0.8, 1.4), K.GREEN, far * 0.06)
	for i in 5:
		var a := i * TAU / 5.0
		sp.streak(K.HELIX_K, _v3(at, 0.5), _v3(at + Vector2(cos(a), sin(a) * 0.85) * 5.5, 0.6), 0.9, 0.7, K.GREEN, i * 0.03)


## Every frame, for each player who cannot fall
func saved(v: RefCounted) -> void:
	var sp: Spells = _view.spells
	var now := sp.now
	var beat := 0.75 + 0.25 * sin(now * 10.0)
	sp.flat(K.PULSE, v.at, 1.5, Color(K.GREEN, beat), 0.5, 0.2)
	for q: float in [-0.75, 0.75]:             # light rises on either side of them
		sp.line(K.STREAK_K, _v3(v.at + Vector2(q, -0.2), 0.0), _v3(v.at + Vector2(q, -0.2), 2.6 + 0.3 * sin(now * 7.0 + q)), 0.5, Color(K.GREEN, 0.7 * beat))
	sp.card(K.GLOW_K, _v3(v.at, 1.2) - Vector3(0, 0, 0.3), 3.2, 4.0, Color(K.GREEN, 0.45 * beat))
	sp.card(K.WINGS_K, _v3(v.at, 1.45) - Vector3(0, 0, 0.35), 3.2, 3.2, K.GREEN, 0.85 + 0.12 * sin(now * 5.0), 0.0, 0.75 * beat)
	for i in 3:
		var a := now * 2.4 + i * TAU / 3.0
		sp.solid("cross", Basis(Vector3.UP, a * 1.5) * Basis.from_scale(Vector3.ONE * 0.46), _v3(v.at + Vector2(cos(a), sin(a)) * 1.15, 1.25 + 0.2 * sin(now * 4.0 + i * 2.0)), K.GREEN, K.CHROME, 0.4)
	if _now_and_then("saved%d" % v.pid, 0.18):
		sp.puff(K.CROSS_K, _v3(v.at + Vector2(_rng.randf_range(-0.7, 0.7), 0.2), 0.3), Vector3(0, 4.5, 0), 0.18, 0.42, 0.9, K.GREEN)


## Every frame while the Medic runs
func running(v: RefCounted, dir: float) -> void:
	var sp: Spells = _view.spells
	var g := _v3(Vector2.from_angle(dir))
	var p := _v3(v.at, 1.05)
	sp.line(K.STREAK_K, p - g * 4.5, p + g * 1.2, 1.2, K.GREEN)
	sp.solid("cross", Basis(Vector3.UP, sp.now * 14.0) * Basis.from_scale(Vector3.ONE * 0.9), p + g * 1.5, K.GREEN, K.CHROME, 0.6)


func rounds(pts: PackedVector2Array) -> void:
	var sp: Spells = _view.spells
	sp.leave(K.PULSE, pts[0], 2.0, 0.9, K.GREEN)
	sp.leave(K.PULSE, pts[pts.size() - 1], 2.0, 1.2, K.GREEN, 0.2)
	var last := pts[0]
	var i := 0
	for s: Array in _steps(pts, 3.0, 7) + [[pts[pts.size() - 1], Vector2.ZERO]]:
		if s[0].distance_to(last) > 0.4:
			sp.streak(K.HELIX_K, _v3(last, 0.9), _v3(s[0], 0.9), 1.4, 0.9, K.GREEN, i * 0.07)
			last = s[0]
		i += 1
	i = 0
	for s: Array in _steps(pts, 1.1, 16):
		sp.puff(K.CROSS_K, _v3(s[0] + Vector2(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.4, 0.4)), 0.3), Vector3(0, _rng.randf_range(3.0, 6.0), 0), 0.2, 0.55, 1.0, K.GREEN, i * 0.03)
		i += 1


func cover(from: Variant, to: Vector2) -> void:
	var sp: Spells = _view.spells
	if from is Vector2:
		sp.streak(K.HELIX_K, _v3(from, 1.2), _v3(to, 1.2), 1.0, 0.5, K.GREEN)
	sp.leave(K.PULSE, to, 1.5, 0.8, K.GREEN)
	sp.puff(K.STAR_K, _v3(to, 1.3) + Vector3(0, 0, 0.6), Vector3.ZERO, 2.2, 3.2, 0.24, K.GREEN)


## A shield that stands, every frame. k: how much of it is left
func covered(v: RefCounted, k: float) -> void:
	var sp: Spells = _view.spells
	sp.card(K.SHELL_K, Vector3(v.at.x, 1.2, v.at.y + 0.5), 2.6, 2.6, Color(0.42, 1.0, 0.78, 0.7 * k), k, float(v.pid))
	sp.flat(K.PULSE, v.at, 1.3, Color(K.GREEN, 0.7 * k), 0.5, 0.6)
	for i in 3:
		var a := sp.now * 1.8 + i * TAU / 3.0
		sp.solid("cross", Basis(Vector3.UP, PI / 2 - a) * Basis.from_scale(Vector3.ONE * 0.5), _v3(v.at + Vector2(cos(a), sin(a)) * 1.45, 1.0), K.GREEN, K.CHROME, 0.25, 1.0 - k)


# ---- the Mage: Storm Dragon, the ice wall, ice on creatures ----

func dragon_comes(pts: PackedVector2Array) -> void:
	var sp: Spells = _view.spells
	sp.leave(K.SNOW, pts[0], 4.5, 1.2, K.ICE)
	sp.leave(K.TEAR, pts[0], 6.0, 0.6, K.ICE)
	for i in 4:
		var a := i * TAU / 4.0 + 0.5
		sp.streak(K.BOLT_K, _v3(pts[0] + Vector2(cos(a), sin(a)) * 1.5, 12.0), _v3(pts[0] + Vector2(cos(a), sin(a)) * 2.4, 0.1), 2.0, 0.35, K.ICE, i * 0.09, 1.0)


## Its body this frame. spots: the head first, ahead: where it looks, over: it is above its line, so its breath falls on what is under it
func dragon(spots: Array[Vector3], ahead: Vector3, over: bool) -> void:
	var sp: Spells = _view.spells
	var now := sp.now
	var head := spots[0]
	var n := spots.size()
	var bits := (n - 1) * 2                    # twice as many pieces as places, on a soft line through them
	var size := 1.75
	var last := head
	for i in range(1, bits + 1):
		var j := i / 2
		var p := spots[j]
		if i % 2:
			p = (spots[j] + spots[j + 1]) * 0.5625 - (spots[maxi(j - 1, 0)] + spots[mini(j + 2, n - 1)]) * 0.0625
		var on := last - p
		var k := float(i) / bits
		var fat := size * (0.62 + 0.50 * smoothstep(0.0, 0.26, k) - 0.98 * smoothstep(0.24, 1.0, k)) + 0.10
		var b := _nose(on, 1.0, 0.18 * sin(now * 5.0 - i * 0.35)) * Basis.from_scale(Vector3(fat, on.length() * 1.05, fat))
		sp.solid("rib", b, p, K.ICE, K.ICY, 0.20, 0.0, i)
		if i == bits:
			sp.solid("fluke", _nose(on, 1.0, 0.5 * sin(now * 4.0)), p, K.ICE, K.ICY, 0.3)
		if i == 6 or i == 15:                  # legs, held close, that paddle a little
			for q: float in [-1.0, 1.0]:
				sp.solid("leg", _nose(on + Vector3(0, 0.22 * sin(now * 4.0 + i + q), 0), 1.0) * Basis.from_scale(Vector3(q * 1.25, 1.25, 1.25)), p + _nose(on, 1.0) * Vector3(q * fat * 0.42, 0, -fat * 0.18), K.ICE, K.ICY, 0.2, 0.0, i)
		last = p
	var look := _nose(ahead + Vector3(0, -0.16, 0), size)
	var bite_ := 0.22 + (0.34 if over else 0.10) + 0.08 * sin(now * 9.0)
	sp.solid("head", look, head, K.ICE, K.ICY, 0.30)
	sp.solid("jaw", look * Basis(Vector3.RIGHT, -bite_), head + look * Vector3(0, -0.05, -0.16), K.ICE, K.ICY, 0.30)
	var beat := now * 6.5
	for q: float in [1.0, -1.0]:               # a wing beats from the shoulder, and its outer half follows
		var arm := _nose(ahead, 1.0) * Basis(Vector3.UP, -q * (0.16 + 0.58 * sin(beat))) * Basis.from_scale(Vector3(q, 1.0, 1.0) * 1.28)
		var root := spots[2] + _nose(ahead, 1.0) * Vector3(q * 0.45, 0.0, 0.42)
		sp.solid("wing", arm, root, K.ICE, K.ICY, 0.25)
		sp.solid("wingtip", arm * Basis(Vector3.UP, 0.30 - 0.62 * sin(beat - 1.1)), root + arm * Vector3(1.9, 0.55, 0.0), K.ICE, K.ICY, 0.25)
	for q: float in [-1.0, 1.0]:               # its eyes burn and leave light behind
		var eye := head + look * Vector3(0.33 * q, 0.24, 0.22)
		sp.card(K.STAR_K, eye + Vector3(0, 0, 0.05), 0.9, 0.9, K.ICE, 0.5)
		sp.line(K.STREAK_K, eye - ahead * 1.8, eye, 0.22, K.ICE)
	if _now_and_then("snowfall", 0.05):        # frost comes off it
		var c: Vector3 = spots[_rng.randi() % n]
		sp.chunk("splinter", c, Vector3(_rng.randf_range(-1, 1), 0.5, _rng.randf_range(-1, 1)), _rng.randf_range(0.10, 0.22), 0.8, K.ICE, K.ICY, 0.6, 0.0, 6.0)
		sp.puff(K.SMOKE_K, c, Vector3(0, -0.6, 0), 0.6, 1.5, 0.8, Color(0.62, 0.74, 0.86, 0.22))
	for i in 3:                            # lightning runs along its back
		var j := int(floorf(now * 14.0 + i * 4.3)) % (n - 3)
		sp.line(K.BOLT_K, spots[j] + Vector3(0, 0.6, 0.3), spots[j + 3] + Vector3(0, 0.6, 0.3), 1.1, K.ICE, 0.2, i + floorf(now * 14.0))
	sp.card(K.GLOW_K, head + ahead * 1.5, 2.6, 2.2, Color(K.ICE, 0.45))
	var under := Vector2(head.x, head.z)
	_view.fx.decal(under, Vector2(6.0, 3.8), Color(0, 0, 0, 0.55), 0)
	if not over:
		return
	sp.flat(K.SNOW, under, Fighter.DRAGON_R, K.ICE, 0.5, 0.3)
	var mouth := head + ahead * 1.9 - Vector3(0, 0.2, 0)
	for i in 3:
		var a := now * 9.0 + i * TAU / 3.0
		sp.line(K.STREAK_K, mouth, _v3(under + Vector2(ahead.x, ahead.z) * 2.2 + Vector2(cos(a), sin(a)) * 1.1, 0.0), 1.2, K.ICE)
	if _now_and_then("dragon", 0.11):
		var a := _rng.randf() * TAU
		var p := under + Vector2(cos(a), sin(a)) * _rng.randf_range(0.6, 3.0)
		sp.streak(K.BOLT_K, mouth, _v3(p, 0.1), 1.5, 0.22, K.ICE, 0.0, 1.0)
		sp.puff(K.STAR_K, _v3(p, 0.4), Vector3.ZERO, 1.4, 2.2, 0.18, K.ICE)
		sp.puff(K.SPRAY_K, _v3(p, 0.5), Vector3.ZERO, 1.6, 2.6, 0.45, K.ICE)
		for i in 3:
			var q := p + Vector2(_rng.randf_range(-1.2, 1.2), _rng.randf_range(-1.0, 1.0))
			sp.grow(q, (q - under) * 0.25, _rng.randf_range(0.9, 1.9), 1.3, _rng.randf_range(1.2, 1.8), K.ICE, 0.02 * i)
		sp.puff(K.SMOKE_K, _v3(p, 0.4), Vector3(cos(a) * 3.0, 0.8, sin(a) * 2.0), 0.9, 2.3, 0.8, Color(0.62, 0.74, 0.86, 0.4))
	if _now_and_then("dragonice", 0.25):
		sp.leave(K.FROST, under, 2.8, 2.2, K.ICE)


## Ice breaks out of the ground at one place of the wall
func spine(p: Vector2, d: Vector2) -> void:
	var sp: Spells = _view.spells
	sp.leave(K.FROST, p, 1.9, 2.4, K.ICE)
	for k: float in [-0.75, -0.35, 0.05, 0.4, 0.8]:
		var b := p + d.orthogonal() * k + d * _rng.randf_range(-0.4, 0.4)
		sp.grow(b, d.orthogonal() * k * 0.55 + d * 0.25, (2.7 - absf(k) * 1.5) * _rng.randf_range(0.85, 1.1), 2.2 - absf(k) * 0.6, _rng.randf_range(1.3, 1.7), K.ICE, absf(k) * 0.05)
	sp._shatter(p, 0.5, 4, 5.0, 0.4)
	sp.puff(K.SMOKE_K, _v3(p, 0.5), Vector3(0, 1.4, 0), 1.0, 2.3, 0.7, Color(0.62, 0.74, 0.86, 0.45))


## A creature in ice, every frame
func frozen(at: Vector2, top: float, wide: float) -> void:
	var sp: Spells = _view.spells
	for i in 6:
		var a := i * TAU / 6.0 + 0.4
		var out := Vector2(cos(a), sin(a) * 0.75)
		var high := top * (0.45 + 0.35 * absf(sin(i * 2.7)))
		sp.solid("shard", Spells._along(Vector3(out.x * 0.35, 1.0, out.y * 0.35), 1.0, i) * Basis.from_scale(Vector3(1.5, high, 1.5)), _v3(at + out * wide, -0.05), K.ICE, K.ICY, 0.15, 0.0, i)


func freezes(at: Vector2, top: float) -> void:
	var sp: Spells = _view.spells
	sp.leave(K.FROST, at, 2.0, 1.4, K.ICE)
	sp.puff(K.STAR_K, _v3(at, top * 0.6) + Vector3(0, 0, 0.6), Vector3.ZERO, 2.4, 3.6, 0.24, K.ICE)
	sp._shatter(at, top * 0.5, 4, 3.0, 0.3)


func shatters(at: Vector2, top: float, r: float) -> void:
	var sp: Spells = _view.spells
	sp._shatter(at, top * 0.5, 14, 8.0, 0.55)
	sp.leave(K.TEAR, at, r * 1.3, 0.4, K.ICE)
	sp.leave(K.FROST, at, r * 0.8, 1.6, K.ICE)
	sp.puff(K.STAR_K, _v3(at, top * 0.6) + Vector3(0, 0, 0.6), Vector3.ZERO, 3.4, 5.0, 0.24, K.ICE)
	sp.puff(K.SMOKE_K, _v3(at, 0.8), Vector3(0, 1.0, 0), 1.2, 2.6, 0.6, Color(0.62, 0.74, 0.86, 0.5))


# ---- for all ----

## A blade that flies along dir, this frame
func crescent(at: Vector2, dir: float, wide: float, c: Color, k: float) -> void:
	var sp: Spells = _view.spells
	var g := _v3(Vector2.from_angle(dir))
	var p := _v3(at, 0.95)
	sp.solid("crescent", _nose(g, wide * 1.05), p, c, K.GHOST, 0.5 + 0.5 * k, clampf(0.7 - k, 0.0, 1.0))
	var side := _v3(Vector2.from_angle(dir).orthogonal()) * wide
	for q: float in [-0.75, -0.25, 0.25, 0.75]:
		sp.line(K.STREAK_K, p + side * q - g * (2.4 - absf(q)), p + side * q + g * 0.2, 0.4, Color(c, 0.6 * k))
	_view.fx.decal(at, Vector2(wide * 2.6, wide * 2.2), Color(c, 0.5 * k), 1)


## A flash: where somebody was, where they are
func flash(from: Vector2, to: Vector2, c: Color) -> void:
	var sp: Spells = _view.spells
	var way := (to - from).normalized() * minf(0.8, from.distance_to(to) * 0.3)      # it stops short of him, and lies low
	sp.streak(K.BRUSH_K, _v3(from, 0.5), _v3(to - way, 0.5), 0.8, 0.32, c)
	sp.streak(K.STREAK_K, _v3(from, 0.6), _v3(to - way, 0.6), 0.3, 0.2, K.BONE)
	sp.leave(K.TEAR, from, 1.5, 0.3, c)


## The host's "boom": true when it was one of ours and is drawn
func boom(at: Vector2, r: float, near: float) -> bool:
	var sp: Spells = _view.spells
	for list: Array in [_pods, _calm]:
		for i in range(list.size() - 1, -1, -1):
			if sp.now > list[i].until:
				list.remove_at(i)
			elif list[i].at.distance_to(at) < 0.6:
				list.remove_at(i)
				return true
	for key: String in _bombs:
		var e: Dictionary = _bombs[key]
		if e.at.distance_to(at) < 0.8 and sp.now - e.seen < 0.3:
			_bombs.erase(key)
			_row_blast(at, r, bool(e.fall))
			_view.shake(minf(0.6, 0.2 + r * 0.1) * near)
			_view.hitstop(0.02 * near)
			return true
	return false


## One of many. They go off one after the other along the row, no two neighbours alike, and the last of a carpet is the big one
func _row_blast(at: Vector2, r: float, carpet: bool) -> void:
	var sp: Spells = _view.spells
	if sp.now - _row_t > 0.8:
		_row_n = 0
	_row_t = sp.now
	var last := true
	for key: String in _bombs:
		if sp.now - float(_bombs[key].seen) < 0.3:
			last = false
			break
	var wait := minf(_row_n * 0.045, 0.36)
	if carpet:
		var how: String = ["tower", "burn", "air", "tower", "ball", "burn", "crackle", "air"][_row_n % 8]
		sp.blast(at, r * (0.95 if last and _row_n > 2 else 0.85), K.FIRE, not last, "cap" if last and _row_n > 2 else how, wait)
	else:                                      # the trail: strings of small charges, white, gold and red by turns
		var c: Color = [K.GOLD, K.FIRE, K.WAX.lerp(K.FIRE, 0.3)][_row_n % 3]
		sp.blast(at, r * (0.85 if _row_n % 2 else 0.95), c, false, "crackle" if _row_n % 2 == 0 else "ball", wait)
		for i in 7:                            # nails out of the charge
			var a := i * TAU / 7.0 + _row_n
			sp.streak(K.STREAK_K, _v3(at, 0.7), _v3(at + Vector2(cos(a), sin(a) * 0.85) * r * 1.5, _rng.randf_range(0.2, 2.2)), 0.22, 0.16, K.BONE, wait)
			sp.chunk("splinter", _v3(at, 0.6), Vector3(cos(a) * 7.0, _rng.randf_range(2.0, 6.0), sin(a) * 6.0), 0.30, 0.9, K.BONE, K.CHROME, 0.2, wait)
	_row_n += 1


func step() -> void:
	var now: float = _view.spells.now
	for key: String in _bombs.keys():
		if now - float(_bombs[key].seen) > 0.5:
			_bombs.erase(key)
