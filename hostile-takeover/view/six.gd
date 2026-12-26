extends RefCounted
## The Engineer, the Medic and the Mage as you see them (6.1), for every player alike: turrets and what they fire, the live wire, the mech coming
## down; shields and mending; ice on a creature, ice out of the ground and the Storm Dragon. moves.gd calls it.
## It reads zones, creatures ("ice", "mech") and the host's "move" and "kit" events (combat/six.gd). Any of them may be missing.

const Ults := preload("ults.gd")
const LIME := Ults.K.LIME
const GREEN := Ults.K.GREEN
const ICE := Ults.K.ICE
const TURRET_SIZE := 0.62              # a siege mortar, this much smaller
const TURRET_TOP := 1.35
const DRAGON_HIGH := 3.4
const DRAGON_LONG := 9.5               # metres from its head to its tail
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


## Ice out of the ground
func ice(p: Vector2, d: Vector2) -> void:
	_view.moves.ults.spine(p, d)
	Audio.cue("clang", p, _rng.randf_range(1.5, 1.9))


# ---- creatures ----

## A creature stands in ice: cold light over it, crystals round its feet. Gives back its tint
func frozen(v: RefCounted, delta: float) -> Vector4:
	var fx: Node3D = _view.fx
	var wide: float = clampf(v.top * 0.42, 0.5, 1.8)
	_view.moves.ults.frozen(v.at, v.top, wide)
	fx.decal(v.at, Vector2(wide * 3.6, wide * 2.8), Color(ICE, 0.28), 1)
	fx.glow(1, Vector3(v.at.x, v.top * 0.5, v.at.y + 0.3), wide * 2.6, v.top * 1.15, Color(ICE, 0.35), 0.5)
	if _rng.randf() < delta * 10.0:
		fx.spark(Vector3(v.at.x + _rng.randf_range(-wide, wide), v.top * _rng.randf(), v.at.y + 0.3), Vector3(0, -0.4, 0), 0.7, 0.09, Color.WHITE, 2)
	return Vector4(0.80, 0.92, 1.0, 0.78)


## What the mech carries round itself: exhaust and its Engineer's colour
func mech(v: RefCounted, f: Dictionary, _delta: float) -> void:
	var fx: Node3D = _view.fx
	var c: Color = _view._color_of(int(f.get("mech", 0)))
	fx.mark(v.at, 2.4, 0.0, 0.07, {"shape": 14, "r": 1.7, "col": c, "p": clampf(float(f.get("mech_left", 0.0)) / Fighter.MECH_TIME, 0.0, 1.0)})
	_view.moves.ults.round_mech(v.at, v.top, int(f.get("mech", 0)))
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
		if not (own and float(net.get("shield", 0.0)) > 0.0):      # your own is drawn as the ward, with what is left of it
			_view.moves.ults.covered(v, k)
	if float(net.get("saved", 0.0)) > 0.0 and not v.down:      # Nobody Dies
		_view.moves.ults.saved(v)


func _shield(pid: int, seconds: float) -> void:
	_covers[pid] = maxf(float(_covers.get(pid, 0.0)), seconds)


# ---- events ----

## A "move" event of one of the three. True when it was one
func event(e: Dictionary, at: Vector2, c: Color, own: bool, near: float) -> bool:
	var fx: Node3D = _view.fx
	var ults: Ults = _view.moves.ults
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
			ults.shot(from, to)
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
					ults.bite(f.at, f.top)
					fx.burst(f.at, f.top * 0.4, 6, 4.5, 0.3, 0.09, LIME, 2)
			Audio.cue("fence", at)
		"mech":
			_falls.append({"at": at, "age": 0.0, "t": maxf(0.1, float(e.get("t", Fighter.MECH_IN))), "c": c})
			ults.mech(at, maxf(0.1, float(e.get("t", Fighter.MECH_IN))))
			Audio.cue("alarm", at)
			if own:
				_view.overlay.word("MECH DROP", LIME, 1.0)
		"mech_land":                           # the host's "boom" of it is not drawn a second time (Ults.boom)
			_falls = _falls.filter(func(d: Dictionary) -> bool: return d.at.distance_to(at) > 1.0)
			ults.landed(at)
			_view.shake(0.8 * near)
			Audio.cue("slam", at)
		"mech_end":
			ults.mech_ends(at)
			Audio.cue("stagger", at)
		"cover":
			var v: RefCounted = _view.fighters.get(int(e.get("for", 0)))
			_shield(int(e.get("for", 0)), float(e.get("t", 6.0)))
			var to: Vector2 = v.at if v else at
			var giver: RefCounted = _view.fighters.get(_view._who(e))
			ults.cover(giver.at if giver and giver != v else null, to)
			Audio.cue("heal", to, 1.2)
		"mend":
			for pid: Variant in e.get("for", []):
				var v: RefCounted = _view.fighters.get(pid)
				if v and not v.down:
					for i in 3:
						_view.spells.puff(Ults.K.CROSS_K, Vector3(v.at.x + _rng.randf_range(-0.6, 0.6), 0.5 + i * 0.3, v.at.y + 0.2), Vector3(0, 4.0, 0), 0.2, 0.5, 0.8, GREEN, i * 0.06)
			if float(e.get("r", 0.0)) > 2.0 and float(e.get("r", 0.0)) < 30.0:
				fx.ring(at, float(e.r), 0.5, Color(GREEN, 0.6))
		"rounds":
			if e.get("pts") is PackedVector2Array and e.pts.size() > 1:
				ults.rounds(e.pts)
			Audio.cue("thrust", at)
			if own:
				_view.shake(0.3)
		"nobody":
			ults.nobody(at)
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
				_dragons.append({"pts": e.pts, "age": 0.0, "wait": float(e.get("wait", Fighter.DRAGON_IN)), "long": long})
				_view.moves._keep(e.pts, ICE, long / Fighter.DRAGON_SPEED + 0.8, 0.8)
				ults.dragon_comes(e.pts)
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
			_view.moves.ults.freezes(at, top)
			_view.flash(at, 1.4, ICE, 4.0, 8.0, 0.25)
			Audio.cue("frost", at, 1.25)
		"shatter":
			_view.moves.ults.shatters(at, top, float(e.get("r", 3.0)))
			fx.burst(at, top * 0.5, 14, 9.0, 0.6, 0.15, ICE, 2, 14.0)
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
		if d.age >= d.t + 0.5:                 # it stands there until the host says it has landed
			_falls.remove_at(i)
			continue
		var k := minf(1.0, d.age / d.t)
		_view.moves.ults.pod(d.at, k)
	for i in range(_dragons.size() - 1, -1, -1):
		var d: Dictionary = _dragons[i]
		d.age += delta
		var gone: float = (d.age - d.wait) * Fighter.DRAGON_SPEED
		if gone - DRAGON_LONG > d.long + 9.0:
			_dragons.remove_at(i)
			continue
		_dragon(d, gone)


func _wire(w: Dictionary) -> void:
	var pts: PackedVector2Array = w.pts
	var k := clampf(minf(w.age * 6.0, (w.life - w.age) * 3.0), 0.0, 1.0)
	_view.moves.ults.wire(pts, k)
	_view._wants.append({"id": "wire%.1f" % pts[0].x, "at": pts[pts.size() / 2], "h": 1.2, "c": LIME, "e": 3.0 * k, "r": 8.0, "w": 1.6})


## Where the dragon's body is, gone metres past the start of its line. Before and after it, it goes straight on
func _on(d: Dictionary, gone: float) -> Vector2:
	var pts: PackedVector2Array = d.pts
	var n := pts.size()
	if gone < 0.0:
		return pts[0] + (pts[1] - pts[0]).normalized() * gone
	if gone > d.long:
		return pts[n - 1] + (pts[n - 1] - pts[n - 2]).normalized() * (gone - d.long)
	return Fighter.Six.along(pts, gone)


## A long body of ice and light that winds after its head
func _dragon(d: Dictionary, gone: float) -> void:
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
	_view.moves.ults.dragon(spots, ahead, gone > 0.0 and gone < d.long + 1.0)
	_view._wants.append({"id": "dragon", "at": Vector2(head.x, head.z), "h": 2.4, "c": ICE, "e": 6.0, "r": 13.0, "w": 5.0})
