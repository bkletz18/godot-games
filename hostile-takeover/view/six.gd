extends RefCounted
## The Engineer, the Medic and the Mage as you see them (6.1), for every player alike: turrets and what they fire, the live wire, the mech coming
## down; shields and mending; ice on a creature, ice out of the ground and the Storm Dragon. moves.gd calls it.
## It reads zones, creatures ("ice", "mech") and the host's "move" and "kit" events (combat/six.gd). Any of them may be missing.

const LIME := Color(0.80, 1.0, 0.25)
const GREEN := Color(0.35, 1.0, 0.65)
const ICE := Color(0.70, 0.86, 1.0)     # pale silver-blue, so it is neither the frost spell nor the void
const SPARK := Color(1.0, 0.96, 0.62)
const TURRET_SIZE := 0.62              # a siege mortar, this much smaller
const TURRET_TOP := 1.35
const DRAGON_HIGH := 3.4
const DRAGON_LONG := 7.5               # metres from its head to its tail
const DRAGON_BITS := 13
const MECH_SIZE := 0.62                # of the Foreman, whose body it has

var _view: Node3D
var _rng := RandomNumberGenerator.new()
var _turrets := {}                     # the zone's place as text -> {"node","seen"}
var _wires: Array[Dictionary] = []     # {"pts","age","life"}
var _falls: Array[Dictionary] = []     # mechs on their way down: {"at","age","t"}
var _dragons: Array[Dictionary] = []   # {"pts","age","wait","long"}
var _covers := {}                      # pid -> seconds their shield still stands


func _init(view: Node3D) -> void:
	_view = view


## A new game: what stood in the old one is gone (its nodes go with the old land)
func clear() -> void:
	_turrets.clear()
	_wires.clear()
	_falls.clear()
	_dragons.clear()
	_covers.clear()


# ---- zones ----

## A turret stands there. Called for each, every frame
func turret(z: Dictionary, c: Color) -> void:
	var fx: Node3D = _view.fx
	var at := Vector2(z.x, z.y)
	var key := "%d,%.2f,%.2f" % [int(z.get("cid", 0)), z.x, z.y]
	var t: Dictionary = _turrets.get(key, {})
	if t.is_empty():
		t = {"node": null, "seen": 0.0, "dir": float(z.get("dir", 0.0)), "age": 0.0, "kick": 0.0}
		if _view.models:
			t.node = _view.models.make("mortar", 0, c)
			_view._root.add_child(t.node)
		_turrets[key] = t
	t.seen = fx.now
	var left := float(z.get("left", 1.0))
	var up := clampf(minf(float(t.age) * 5.0, left * 4.0), 0.0, 1.0)      # folds out of the ground, and back into it
	t.dir = lerp_angle(t.dir, float(z.get("dir", 0.0)), 0.35)
	if t.node:
		t.node.position = Vector3(at.x, 0.0, at.y)
		t.node.scale = Vector3.ONE * TURRET_SIZE * maxf(0.05, up)
		_view.models.aim(t.node, t.dir)
		_view.models.set_state(t.node, true)
		_view.models.step(t.node, fx.now)
	fx.decal(at, Vector2(1.9, 1.3), Color(0, 0, 0, 0.6 * up), 0)
	fx.mark(at, 1.9, 0.0, 0.05, {"shape": 14, "r": 1.45, "col": Color(c, 0.6), "fade": 0.5, "p": clampf(left / maxf(0.1, float(z.get("life", Gear.KIT_TUNE.turret_left))), 0.0, 1.0)})      # the ring runs down with its time
	fx.glow(2, Vector3(at.x, TURRET_TOP * up, at.y + 0.1), 0.6, 0.6, Color(LIME, 0.6 + 0.3 * sin(fx.now * 8.0)))


## Ice out of the ground: longer and paler than the stone spikes of the spell
func ice(p: Vector2, d: Vector2) -> void:
	var fx: Node3D = _view.fx
	for k: float in [-0.7, -0.3, 0.05, 0.4, 0.75]:
		var b := p + d.orthogonal() * k + d * _rng.randf_range(-0.35, 0.35)
		var tip := Vector3(b.x + k * 0.8 + d.x * 0.3, 2.3 - absf(k) * 1.3 + _rng.randf_range(-0.2, 0.3), b.y)
		fx.cut(13, Vector3(b.x, 0.0, b.y), tip, 0.42, 0.7, Color(ICE.darkened(0.35), 0.6))
		fx.cut(12, Vector3(b.x, 0.1, b.y + 0.05), tip, 0.17, 0.8, Color(ICE, 0.8))
	fx.play(p, 1.6, _rng.randf() * TAU, 0.06, 1.4, {"shape": 16, "r": 1.4, "col": ICE.darkened(0.5)})
	fx.burst(p, 0.3, 8, 5.0, 0.6, 0.12, ICE, 2, 12.0)
	Audio.cue("clang", p, _rng.randf_range(1.5, 1.9))


# ---- creatures ----

## A creature stands in ice: cold light over it, crystals round its feet. Gives back its tint
func frozen(v: RefCounted, delta: float) -> Vector4:
	var fx: Node3D = _view.fx
	var wide: float = clampf(v.top * 0.42, 0.5, 1.8)
	for i in 6:
		var a: float = i * TAU / 6.0 + v.at.x
		var foot: Vector2 = v.at + Vector2(cos(a), sin(a) * 0.75) * wide
		var high: float = v.top * (0.35 + 0.22 * absf(sin(i * 2.7)))
		var tip := Vector3(foot.x + cos(a) * 0.18, high, foot.y + 0.1)
		fx.line(13, Vector3(foot.x, 0.0, foot.y + 0.1), tip, 0.5, Color(ICE, 0.6), 0.4)
		fx.line(12, Vector3(foot.x, 0.0, foot.y + 0.1), tip, 0.2, Color.WHITE, 0.4)
	fx.decal(v.at, Vector2(wide * 3.6, wide * 2.8), Color(ICE, 0.28), 1)
	fx.glow(1, Vector3(v.at.x, v.top * 0.5, v.at.y + 0.3), wide * 2.6, v.top * 1.15, Color(ICE, 0.35), 0.5)
	if _rng.randf() < delta * 10.0:
		fx.spark(Vector3(v.at.x + _rng.randf_range(-wide, wide), v.top * _rng.randf(), v.at.y + 0.3), Vector3(0, -0.4, 0), 0.7, 0.09, Color.WHITE, 2)
	return Vector4(0.80, 0.92, 1.0, 0.78)


## What the mech carries round itself: exhaust and its Engineer's colour
func mech(v: RefCounted, f: Dictionary, delta: float) -> void:
	var fx: Node3D = _view.fx
	var c: Color = _view._color_of(int(f.get("mech", 0)))
	fx.mark(v.at, 2.4, 0.0, 0.07, {"shape": 14, "r": 1.7, "col": c, "p": clampf(float(f.get("mech_left", 0.0)) / Fighter.MECH_TIME, 0.0, 1.0)})
	fx.glow(2, Vector3(v.at.x, v.top * 0.72, v.at.y + 0.4), 1.0, 1.0, Color(LIME, 0.8))
	if _rng.randf() < delta * 14.0:
		fx.spark(Vector3(v.at.x + _rng.randf_range(-0.4, 0.4), v.top, v.at.y - 0.2), Vector3(0, 1.4, 0), 0.9, 0.4, Color(0.3, 0.32, 0.36, 0.4), 1, -0.4, 1.0)
	_view._wants.append({"id": "mech%d" % int(f.get("mech", 0)), "at": v.at, "h": 2.6, "c": LIME, "e": 2.4, "r": 8.0, "w": 1.6})


# ---- fighters ----

## Called for every fighter that is drawn, every frame
func fighter(v: RefCounted, net: Dictionary, own: bool) -> void:
	var fx: Node3D = _view.fx
	var left := float(_covers.get(v.pid, 0.0))
	if left > 0.0 and not v.down:          # a Medic's shield, for as long as it stands
		var k := clampf(left * 2.0, 0.0, 1.0)
		if own and float(net.get("shield", 1.0)) <= 0.0:
			_covers.erase(v.pid)
		fx.glow(1, Vector3(v.at.x, 1.15, v.at.y + 0.4), 2.3, 2.5, Color(GREEN, 0.55 * k), 0.6)
		fx.mark(v.at, 1.5, fx.now * 1.4, 0.07, {"shape": 11, "r": 0.95, "col": GREEN, "fade": 0.6 * k})
	if float(net.get("saved", 0.0)) > 0.0 and not v.down:      # Nobody Dies
		var beat := 0.7 + 0.3 * sin(fx.now * 10.0)
		fx.glow(0, Vector3(v.at.x, 1.8, v.at.y - 0.05), 1.5, 4.2, Color(GREEN, 0.5 * beat), 0.0, float(v.pid))
		fx.decal(v.at, Vector2(2.8, 2.2), Color(GREEN, 0.7 * beat), 4, 0.0, 0.06)
		if _rng.randf() < 0.25:
			_plus(v.at + Vector2(_rng.randf_range(-0.6, 0.6), 0.2), 0.8, 0.13)


## A small cross that rises
func _plus(at: Vector2, high: float, size: float) -> void:
	var fx: Node3D = _view.fx
	for d: Vector3 in [Vector3(size, 0, 0), Vector3(0, size, 0)]:
		fx.cut(12, Vector3(at.x, high, at.y) - d, Vector3(at.x, high, at.y) + d, size * 0.8, 0.45, GREEN)


func _shield(pid: int, seconds: float) -> void:
	_covers[pid] = maxf(float(_covers.get(pid, 0.0)), seconds)


# ---- events ----

## A "move" event of one of the three. True when it was one
func event(e: Dictionary, at: Vector2, c: Color, own: bool, near: float) -> bool:
	var fx: Node3D = _view.fx
	match String(e.get("what", "")):
		"turret":
			fx.ring(at, 1.6, 0.25, LIME)
			fx.dust(at, 6, 0.9)
			fx.burst(at, 0.4, 8, 3.5, 0.35, 0.09, LIME, 2)
			Audio.cue("equip", at)
		"zap":
			var to: Vector2 = e.get("to", at)
			if _view.spells.zap(at, to):       # 6.2: a Tesla coil's
				return true
			var way := (to - at).normalized()
			var from := Vector3(at.x + way.x * 0.6, TURRET_TOP, at.y + way.y * 0.6 + 0.1)
			fx.cut(13, from, Vector3(to.x, 1.0, to.y + 0.1), 0.26, 0.12, LIME)
			fx.cut(12, from, Vector3(to.x, 1.0, to.y + 0.1), 0.09, 0.1, Color.WHITE)
			fx.spark(from, Vector3.ZERO, 0.08, 0.9, SPARK, 3)
			fx.burst(to, 1.0, 4, 4.0, 0.25, 0.08, LIME, 2)
			for t: Dictionary in _turrets.values():
				if t.node and Vector2(t.node.position.x, t.node.position.z).distance_to(at) < 0.1:
					_view.models.fire(t.node, way.angle())
			Audio.cue("tower", at)
		"wire":
			if e.get("pts") is PackedVector2Array and e.pts.size() > 1:
				_wires.append({"pts": e.pts, "age": 0.0, "life": float(e.get("t", Fighter.WIRE_TIME))})
			_view.flash(at, 1.2, LIME, 4.0, 8.0, 0.25)
			Audio.cue("fence", at)
			if own:
				_view.shake(0.2)
		"bite":
			for fid: Variant in e.get("fids", []):
				var f: RefCounted = _view.foes.get(fid)
				if f:
					for i in 3:
						var a := _rng.randf() * TAU
						fx.cut(12, Vector3(f.at.x, 0.1, f.at.y + 0.2), Vector3(f.at.x + cos(a) * 0.7, f.top * _rng.randf_range(0.3, 0.9), f.at.y + 0.2), 0.1, 0.14, SPARK, i * 0.03)
					fx.burst(f.at, f.top * 0.4, 6, 4.5, 0.3, 0.09, LIME, 2)
			Audio.cue("fence", at)
		"mech":
			_falls.append({"at": at, "age": 0.0, "t": maxf(0.1, float(e.get("t", Fighter.MECH_IN))), "c": c})
			Audio.cue("alarm", at)
			if own:
				_view.overlay.word("MECH DROP", LIME, 1.0)
		"mech_land":                           # the blast itself comes with the host's "boom"
			fx.ring(at, Fighter.MECH_R * 1.4, 0.5, LIME)
			fx.dust(at, 16, 2.0)
			fx.play(at, 3.4, _rng.randf() * TAU, 0.06, 3.0, {"shape": 16, "r": 2.8, "col": LIME})
			_view.flash(at, 2.0, LIME, 8.0, 13.0, 0.4)
			_view.shake(0.8 * near)
			Audio.cue("slam", at)
		"mech_end":
			fx.burst(at, 1.2, 26, 6.0, 0.8, 0.14, LIME, 2, 6.0)
			fx.dust(at, 12, 1.6)
			Audio.cue("stagger", at)
		"cover":
			var v: RefCounted = _view.fighters.get(int(e.get("for", 0)))
			_shield(int(e.get("for", 0)), float(e.get("t", 6.0)))
			var to: Vector2 = v.at if v else at
			fx.ring(to, 1.8, 0.35, GREEN)
			fx.burst(to, 1.0, 8, 3.0, 0.4, 0.1, GREEN, 2)
			var giver: RefCounted = _view.fighters.get(_view._who(e))
			if giver and giver != v:           # a line from whoever gave it
				fx.cut(13, Vector3(giver.at.x, 1.2, giver.at.y + 0.1), Vector3(to.x, 1.2, to.y + 0.1), 0.3, 0.3, GREEN)
			Audio.cue("heal", to, 1.2)
		"mend":
			for pid: Variant in e.get("for", []):
				var v: RefCounted = _view.fighters.get(pid)
				if v and not v.down:
					for i in 3:
						_plus(v.at + Vector2(_rng.randf_range(-0.6, 0.6), 0.2), 0.9 + i * 0.45, 0.16)
			if float(e.get("r", 0.0)) > 2.0 and float(e.get("r", 0.0)) < 30.0:
				fx.ring(at, float(e.r), 0.5, Color(GREEN, 0.6))
		"rounds":
			fx.ring(at, 2.0, 0.25, GREEN)
			_view.moves._keep(e.get("pts"), GREEN, 0.7, 0.6)
			Audio.cue("thrust", at)
			if own:
				_view.shake(0.3)
		"nobody":
			fx.ring(at, Fighter.NOBODY_R, 0.5, GREEN)
			fx.ring(at, Fighter.NOBODY_R * 2.0, 0.8, Color(GREEN, 0.5))
			fx.burst(at, 1.0, 30, 7.0, 0.7, 0.13, GREEN, 2)
			_view.flash(at, 2.0, GREEN, 9.0, 14.0, 0.6)
			Audio.cue("ult_start", at)
			if own or _view.me in e.get("for", []):
				_view.overlay.word("NOBODY DIES", GREEN, 1.2, "" if own else "You cannot fall")
				_view.shake(0.4)
		"spines":
			Audio.cue("charge", at)
			if own:
				_view.shake(0.3)
		"dragon":
			if e.get("pts") is PackedVector2Array and e.pts.size() > 1:
				var long := 0.0
				for i in range(1, e.pts.size()):
					long += e.pts[i - 1].distance_to(e.pts[i])
				_dragons.append({"pts": e.pts, "age": 0.0, "wait": float(e.get("wait", Fighter.DRAGON_IN)), "long": long, "puff": 0.0})
				_view.moves._keep(e.pts, ICE, long / Fighter.DRAGON_SPEED + 0.8, 1.2)
			Audio.cue("roar", at, 1.5)
			if own:
				_view.overlay.word("STORM DRAGON", ICE, 1.0)
		_:
			return false
	return true


## The "kit" events of the Mage
func kit(e: Dictionary, at: Vector2, near: float) -> void:
	var fx: Node3D = _view.fx
	var f: RefCounted = _view.foes.get(int(e.get("fid", 0)))
	var top: float = f.top if f else 1.6
	match String(e.get("what", "")):
		"chill":
			fx.burst(at, top * 0.6, 7, 2.5, 0.5, 0.1, ICE, 2, 2.0)
			fx.ring(at, 1.3, 0.25, Color(ICE, 0.7))
		"freeze":
			fx.ring(at, 2.4, 0.35, ICE)
			fx.burst(at, top * 0.5, 18, 5.0, 0.5, 0.13, ICE, 2, 6.0)
			fx.spark(Vector3(at.x, top * 0.6, at.y + 0.3), Vector3.ZERO, 0.16, 2.4, Color.WHITE, 3)
			_view.flash(at, 1.4, ICE, 4.0, 8.0, 0.25)
			Audio.cue("frost", at, 1.25)
		"shatter":
			fx.ring(at, float(e.get("r", 3.0)), 0.3, Color.WHITE)
			fx.ring(at, float(e.get("r", 3.0)) * 0.7, 0.45, ICE)
			for i in 12:
				var a := i * TAU / 12.0 + _rng.randf() * 0.4
				var way := Vector3(cos(a), _rng.randf_range(0.1, 0.8), sin(a))
				var from := Vector3(at.x, top * 0.5, at.y + 0.2)
				fx.cut(12, from + way * 0.5, from + way * _rng.randf_range(1.4, 2.8), 0.34, 0.3, ICE)
			fx.burst(at, top * 0.5, 30, 9.0, 0.6, 0.15, ICE, 2, 14.0)
			_view.flash(at, 1.4, ICE, 7.0, 10.0, 0.3)
			_view.shake(0.35 * near)
			Audio.cue("clang", at, 1.6)
			Audio.cue("frost", at)


# ---- the frame ----

func step(delta: float) -> void:
	var fx: Node3D = _view.fx
	for key: String in _turrets.keys():
		var t: Dictionary = _turrets[key]
		t.age += delta
		if fx.now - float(t.seen) > 0.15:
			if t.node and is_instance_valid(t.node):
				t.node.queue_free()
			_turrets.erase(key)
	for pid: int in _covers.keys():
		_covers[pid] -= delta
		if _covers[pid] <= 0.0:
			_covers.erase(pid)
	for i in range(_wires.size() - 1, -1, -1):
		var w: Dictionary = _wires[i]
		w.age += delta
		if w.age >= w.life:
			_wires.remove_at(i)
			continue
		_wire(w)
	for i in range(_falls.size() - 1, -1, -1):
		var d: Dictionary = _falls[i]
		d.age += delta
		if d.age >= d.t:
			_falls.remove_at(i)
			continue
		var k: float = d.age / d.t
		var high := (1.0 - k) * 22.0
		var p := Vector3(d.at.x, high + 1.2, d.at.y)
		fx.mark(d.at, Fighter.MECH_R + 0.5, 0.0, 0.08, {"shape": 14, "r": Fighter.MECH_R, "col": LIME, "p": k})
		fx.decal(d.at, Vector2(1.5 + 3.0 * k, 1.0 + 2.2 * k), Color(0, 0, 0, 0.7 * k), 0)
		fx.line(12, p + Vector3(0, 1.6, 0), p - Vector3(0, 1.0, 0), 1.7, Color(0.62, 0.66, 0.72), 0.5)      # a crate of steel
		fx.line(11, p + Vector3(0, 9.0, 0), p + Vector3(0, 1.4, 0), 1.5, Color(LIME, 0.8))
		fx.glow(2, p - Vector3(0, 1.0, 0), 2.6, 2.6, SPARK)
	for i in range(_dragons.size() - 1, -1, -1):
		var d: Dictionary = _dragons[i]
		d.age += delta
		var gone: float = (d.age - d.wait) * Fighter.DRAGON_SPEED
		if gone - DRAGON_LONG > d.long + 9.0:
			if is_instance_valid(d.get("node")):
				d.node.queue_free()
			_dragons.remove_at(i)
			continue
		_dragon(d, gone, delta)


## Two posts, and light that jumps along between them
func _wire(w: Dictionary) -> void:
	var fx: Node3D = _view.fx
	var pts: PackedVector2Array = w.pts
	var k := clampf(minf(w.age * 6.0, (w.life - w.age) * 3.0), 0.0, 1.0)
	_view.moves.ground(pts, Color(LIME, 0.35 * k), 0.8)
	for i in range(1, pts.size()):
		var a := Vector3(pts[i - 1].x, 0.35, pts[i - 1].y)
		var b := Vector3(pts[i].x, 0.35, pts[i].y)
		fx.line(13, a, b, 0.4, Color(LIME, 0.75 * k), 0.4)
		fx.line(12, a, b, 0.1, Color(SPARK, k), 0.4)
		if _rng.randf() < 0.18:
			var p := a.lerp(b, _rng.randf())
			fx.cut(12, p, p + Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(0.3, 0.8), 0.1), 0.08, 0.1, SPARK)
			fx.spark(p, Vector3(_rng.randf_range(-1, 1), 2.0, 0), 0.3, 0.07, LIME, 2, 8.0)
	for p: Vector2 in [pts[0], pts[pts.size() - 1]]:
		fx.line(12, Vector3(p.x, 0.0, p.y), Vector3(p.x, 1.1 * k, p.y), 0.2, Color(0.55, 0.58, 0.62), 0.5)
		fx.glow(2, Vector3(p.x, 1.15 * k, p.y + 0.05), 0.5, 0.5, LIME)
	_view._wants.append({"id": "wire%.1f" % pts[0].x, "at": pts[pts.size() / 2], "h": 1.2, "c": LIME, "e": 2.0 * k, "r": 7.0, "w": 1.6})


## Where the dragon's body is, gone metres past the start of its line. Before and after it, it goes straight on
func _on(d: Dictionary, gone: float) -> Vector2:
	var pts: PackedVector2Array = d.pts
	var n := pts.size()
	if gone < 0.0:
		return pts[0] + (pts[1] - pts[0]).normalized() * gone
	if gone > d.long:
		return pts[n - 1] + (pts[n - 1] - pts[n - 2]).normalized() * (gone - d.long)
	return Fighter.Six.along(pts, gone)


static var _ice_mat: StandardMaterial3D
static var _shapes := {}


static func _ice_shape(id: String) -> Mesh:
	if _shapes.is_empty():
		_ice_mat = StandardMaterial3D.new()
		_ice_mat.albedo_color = Color(0.36, 0.41, 0.47)
		_ice_mat.metallic = 0.35
		_ice_mat.roughness = 0.4
		_ice_mat.emission_enabled = true
		_ice_mat.emission = Color(0.09, 0.13, 0.18)
		_ice_mat.emission_energy_multiplier = 0.7
		_ice_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var ball := SphereMesh.new()
		ball.radius = 0.62
		ball.height = 1.24
		ball.radial_segments = 8               # few sides: it is cut from ice
		ball.rings = 4
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.2
		cone.height = 1.0
		cone.radial_segments = 5
		cone.rings = 1
		var snout := PrismMesh.new()
		snout.size = Vector3(0.8, 1.5, 0.42)
		_shapes = {"ball": ball, "cone": cone, "snout": snout, "wing": _wing()}
	return _shapes[id]


## One wing, out along +x, its fingers pointing back (+z)
static func _wing() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge: Array[Vector3] = [Vector3(0.2, 0, -0.5), Vector3(1.6, 0.5, -0.9), Vector3(3.6, 0.3, 0.2), Vector3(2.5, 0.2, 0.7), Vector3(2.4, 0.1, 1.6), Vector3(1.5, 0.05, 1.0), Vector3(1.1, 0, 1.8), Vector3(0.2, 0, 0.8)]
	for i in range(1, edge.size() - 1):
		for p: Vector3 in [edge[0], edge[i], edge[i + 1]]:
			st.add_vertex(p)
	st.generate_normals()
	return st.commit()


## The dragon's parts: the head, DRAGON_BITS bits of its back and two wings. _dragon moves them. Everything looks along -z
static func _body_of_ice() -> Node3D:
	var all := Node3D.new()
	var put := func(to: Node3D, id: String, at: Vector3, turn: Vector3, size: Vector3) -> void:
		var n := MeshInstance3D.new()
		n.mesh = _ice_shape(id)
		n.material_override = _ice_mat
		n.position = at
		n.rotation = turn
		n.scale = size
		n.extra_cull_margin = 14.0
		to.add_child(n)
	for i in DRAGON_BITS + 1:
		var bit := Node3D.new()
		all.add_child(bit)
		if i == 0:
			put.call(bit, "ball", Vector3.ZERO, Vector3.ZERO, Vector3(0.95, 0.8, 1.1))
			put.call(bit, "snout", Vector3(0, 0.08, -1.0), Vector3(-PI * 0.5, 0, 0), Vector3.ONE)
			put.call(bit, "snout", Vector3(0, -0.34, -0.85), Vector3(-PI * 0.5 - 0.35, 0, 0), Vector3(0.8, 0.85, 0.6))
			for q: float in [-1.0, 1.0]:
				put.call(bit, "cone", Vector3(0.38 * q, 0.62, 0.65), Vector3(1.05, 0, -0.35 * q), Vector3(0.9, 1.5, 0.9))
				put.call(bit, "cone", Vector3(0.62 * q, 0.1, 0.5), Vector3(1.4, 0, -0.9 * q), Vector3(0.6, 0.9, 0.6))
		else:
			put.call(bit, "ball", Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.95, 1.15))
			put.call(bit, "cone", Vector3(0, 0.8, 0.15), Vector3(0.5, 0, 0), Vector3(0.9, 0.95, 0.9))
	for k in 2:
		var wing := Node3D.new()
		all.add_child(wing)
		put.call(wing, "wing", Vector3.ZERO, Vector3.ZERO, Vector3.ONE)
	return all


## A long body of ice and light that winds after its head
func _dragon(d: Dictionary, gone: float, delta: float) -> void:
	var fx: Node3D = _view.fx
	var spots: Array[Vector3] = []
	for i in DRAGON_BITS + 1:
		var s := gone - i * DRAGON_LONG / DRAGON_BITS
		var p := _on(d, s)
		var way := (_on(d, s + 0.3) - p).normalized()
		var wave := sin(fx.now * 7.0 - i * 0.75)
		var side := p + way.orthogonal() * wave * 0.55 * minf(1.0, i * 0.3)
		spots.append(Vector3(side.x, DRAGON_HIGH + 0.35 * cos(fx.now * 5.0 - i * 0.6) + maxf(0.0, -s) * 0.5, side.y))
	var head := spots[0]
	var ahead := (spots[0] - spots[1]).normalized()
	if d.get("node") == null:
		d.node = _body_of_ice()
		_view._root.add_child(d.node)
	var bits: Array = d.node.get_children()
	for i in DRAGON_BITS + 1:                  # bit 0 is the head, the rest its back
		var on := (spots[i - 1] - spots[i]) if i > 0 else ahead
		var fat := 1.0 if i == 0 else 0.95 * (1.0 - 0.82 * pow(float(i) / DRAGON_BITS, 1.4)) + 0.1
		bits[i].transform = Transform3D(Basis.looking_at(on.normalized(), Vector3.UP) * Basis.from_scale(Vector3(fat, fat, maxf(fat, 0.75))), spots[i])
	var flap := sin(fx.now * 9.0) * 0.55
	for k in 2:                                # its wings hang on the third bit
		var q := 1.0 if k == 0 else -1.0
		bits[DRAGON_BITS + 1 + k].transform = Transform3D(Basis.looking_at(ahead, Vector3.UP) * Basis(Vector3.BACK, q * (0.25 + flap)) * Basis.from_scale(Vector3(q, 1, 1)), spots[3] + Vector3(0, 0.25, 0))
	fx.glow(2, head + ahead * 0.5 + Vector3(0, 0.1, 0.4), 1.6, 1.4, Color(ICE, 0.5))
	var under := Vector2(head.x, head.z)
	fx.decal(under, Vector2(5.0, 3.2), Color(0, 0, 0, 0.5), 0)
	d.puff -= delta
	if d.puff <= 0.0 and gone > 0.0 and gone < d.long + 1.0:
		d.puff = 0.12                          # its breath falls on what is under it
		fx.cut(13, head + ahead * 1.2, Vector3(under.x + _rng.randf_range(-1.4, 1.4), 0.1, under.y + _rng.randf_range(-0.8, 0.8)), 1.1, 0.25, Color(ICE, 0.8))
		fx.burst(under, 0.3, 8, 5.0, 0.5, 0.13, ICE, 2, 5.0)
		fx.ring(under, Fighter.DRAGON_R, 0.3, Color(ICE, 0.5))
	_view._wants.append({"id": "dragon", "at": under, "h": 2.4, "c": ICE, "e": 5.0, "r": 12.0, "w": 5.0})
