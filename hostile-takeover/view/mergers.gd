extends RefCounted
## Merger ultimates as you see them (6.4), for every player alike: the rings and the thread that say "press now", the moment two ultimates become
## one, and each pulse of the partner's part. moves.gd calls it. It reads the host's "move" events "offer", "merger" and "pulse"
## (combat/mergers.gd) and, for yourself, "join" and "join_left" of your own fighter.

const Mergers := preload("res://combat/mergers.gd")
const RING := 1.7                      # metres, where the ring of the offer has closed when the time is up
const RING_FROM := 3.4
const DRAWN := 10                      # creatures one pulse is drawn on at most. The damage reaches all of them

var _view: Node3D
var _rng := RandomNumberGenerator.new()
var _offers := {}                      # pid -> [seconds left, colour]
var _ties: Array[Dictionary] = []      # threads between two who merge: {"a","b","age","life","ca","cb"}
var _joining := 0                      # whom my own key would join, as of the last frame


func _init(view: Node3D) -> void:
	_view = view


func clear() -> void:
	_offers.clear()
	_ties.clear()
	_joining = 0


## The colour of a class (view/moves.gd)
func _col(k: String) -> Color:
	return _view.moves.COL.get(k, _view.moves.COL[""])


## Called for every fighter that is drawn, every frame
func fighter(v: RefCounted, net: Dictionary, act: String, own: bool) -> void:
	var fx: Node3D = _view.fx
	if act == "merge":                     # the partner gives: light goes up from where they stand
		var c := _col(String(net.get("klass", "")))
		fx.glow(0, Vector3(v.at.x, 1.9, v.at.y - 0.05), 1.5, 4.4, Color(c, 0.6), 0.0, float(v.pid))
		fx.decal(v.at, Vector2(3.0, 2.4), Color(c, 0.7), 4, 0.0, 0.06)
	if _offers.has(v.pid) and not v.down:
		var k: float = clampf(_offers[v.pid][0] / Mergers.WINDOW, 0.0, 1.0)
		fx.mark(v.at, RING_FROM + 1.0, fx.now * 2.0, 0.07, {"shape": 11, "r": lerpf(RING, RING_FROM, k), "col": _offers[v.pid][1], "fade": 0.9})
	if not own:
		return
	var to := int(net.get("join", 0))
	if to != 0:
		var k := clampf(float(net.get("join_left", 0.0)) / Mergers.WINDOW, 0.0, 1.0)
		var c := _col(String(net.get("klass", "")))
		var beat := 0.7 + 0.3 * sin(fx.now * 18.0)
		fx.mark(v.at, RING_FROM + 1.0, -fx.now * 2.0, 0.07, {"shape": 11, "r": lerpf(RING, RING_FROM, k), "col": c, "fade": beat})
		fx.mark(v.at, RING + 1.0, 0.0, 0.07, {"shape": 11, "r": RING, "col": Color.WHITE, "fade": 0.6})
		var mate: RefCounted = _view.fighters.get(to)
		if mate:
			fx.line(13, Vector3(v.at.x, 1.1, v.at.y + 0.1), Vector3(mate.at.x, 1.1, mate.at.y + 0.1), 0.25, Color(c, 0.5 * beat), 0.4)
			if _joining == 0:
				Audio.cue("ult_ready", v.at, 0.3)
				_view.overlay.word("%s  JOIN" % UiSkin.cap("ultimate"), c, Mergers.WINDOW * k, Mergers.title(String(mate_net(to).get("klass", "")), String(net.get("klass", ""))))
	_joining = to


func mate_net(pid: int) -> Dictionary:
	return _view._state.get("fighters", {}).get(pid, {})


## True when the event was one of ours
func event(e: Dictionary, at: Vector2, own: bool, near: float) -> bool:
	var fx: Node3D = _view.fx
	match String(e.get("what", "")):
		"offer":
			_offers[_view._who(e)] = [float(e.get("t", Mergers.WINDOW)), _col(String(e.get("klass", "")))]
		"merger":
			var a: int = _view._who(e)
			var b := int(e.get("with", 0))
			var ca := _col(String(e.get("a", "")))
			var cb := _col(String(e.get("b", "")))
			_offers.erase(a)
			_ties.append({"a": a, "b": b, "age": 0.0, "life": 0.8, "ca": ca, "cb": cb})
			fx.ring(at, 5.0, 0.5, ca)
			fx.ring(at, 8.0, 0.7, cb)
			for p: Array in [[at, ca], [e.get("to", at), cb]]:
				fx.burst(p[0], 1.2, 24, 7.0, 0.6, 0.13, p[1], 2)
				fx.spark(Vector3(p[0].x, 1.2, p[0].y + 0.3), Vector3.ZERO, 0.2, 3.0, Color.WHITE, 3)
			_view.flash(at, 2.2, ca.lerp(cb, 0.5), 10.0, 15.0, 0.5)
			Audio.cue("ult_start", at)
			Audio.cue("finisher", at, 0.2)
			_view.shake(0.6 * near)
			if own or b == _view.me:
				_view.overlay.word(Mergers.title(String(e.get("a", "")), String(e.get("b", ""))).to_upper(), ca.lerp(cb, 0.5).lightened(0.25), 1.5, "Merger")
		"pulse":
			_pulse(e, at, near)
		_:
			return false
	return true


## One pulse: a ring round the place, and what the partner's class does on each creature
func _pulse(e: Dictionary, at: Vector2, near: float) -> void:
	var fx: Node3D = _view.fx
	var k := String(e.get("b", ""))
	var c := _col(k)
	var last := int(e.get("n", 0)) == Mergers.PULSES - 1
	if String(e.get("a", "")) != "gun":        # the storm is a fan, not a circle
		fx.ring(at, float(e.get("r", 5.0)) * (1.0 if last else 0.7), 0.35, Color(c, 0.8))
	var high := Vector3(at.x, 1.4, at.y + 0.1)
	var i := 0
	for fid: Variant in e.get("fids", []):
		var f: RefCounted = _view.foes.get(fid)
		if f == null or i >= DRAWN:
			continue
		var mid := Vector3(f.at.x, f.top * 0.5, f.at.y + 0.2)
		var wait := i * 0.02
		i += 1
		match k:
			"blade":                           # two cuts across
				for s: float in [-1.0, 1.0]:
					var way := Vector3(1.3, 0.8 * s, 0.0).rotated(Vector3.BACK, _rng.randf_range(-0.5, 0.5))
					fx.cut(12, mid - way, mid + way, 0.3, 0.2, Color.WHITE if s > 0.0 else c, wait)
			"gun":                             # rounds out of the middle
				for n in 3:
					var off := Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.4, 0.4), 0.0)
					fx.cut(11, high + off, mid + off, 0.14, 0.1, c, wait + n * 0.04)
				fx.burst(f.at, f.top * 0.5, 4, 4.0, 0.25, 0.08, c, 2)
			"blast":
				fx.burst(f.at, f.top * 0.4, 14, 7.0, 0.6, 0.18, c, 0, 9.0)
				fx.spark(mid, Vector3.ZERO, 0.16, 2.2, Color(1.0, 0.8, 0.5), 3)
				fx.dust(f.at, 4, 1.2)
			"engineer":                        # a bolt with a bend in it
				var knee := high.lerp(mid, 0.5) + Vector3(_rng.randf_range(-0.7, 0.7), _rng.randf_range(0.2, 0.9), 0.0)
				for seg: Array in [[high, knee], [knee, mid]]:
					fx.cut(13, seg[0], seg[1], 0.3, 0.16, c, wait)
					fx.cut(12, seg[0], seg[1], 0.09, 0.14, Color.WHITE, wait)
				fx.burst(f.at, f.top * 0.5, 5, 4.0, 0.3, 0.09, c, 2)
			"medic":
				for d: Vector3 in [Vector3(0.45, 0, 0), Vector3(0, 0.45, 0)]:
					fx.cut(12, mid - d, mid + d, 0.3, 0.3, c, wait)
			_:                                 # ice out of the ground
				for q: float in [-0.4, 0.0, 0.4]:
					var foot := Vector3(f.at.x + q, 0.0, f.at.y + 0.1)
					fx.cut(12, foot, foot + Vector3(q * 0.6, f.top * (0.9 - absf(q)), 0.0), 0.22, 0.4, c, wait)
				fx.burst(f.at, 0.4, 6, 4.5, 0.5, 0.11, c, 2, 8.0)
	if i > 0:
		Audio.cue({"blade": "thrust", "gun": "gun_pistol", "blast": "boom", "engineer": "tower", "medic": "heal"}.get(k, "frost"), at)
		_view.shake((0.45 if last else 0.15) * near)
	_view._wants.append({"id": "merger%d" % int(e.get("with", 0)), "at": at, "h": 2.0, "c": c, "e": 4.0, "r": 9.0, "w": 2.0})


func step(delta: float) -> void:
	var fx: Node3D = _view.fx
	for pid: int in _offers.keys():
		_offers[pid][0] -= delta
		if _offers[pid][0] <= 0.0:
			_offers.erase(pid)
	for i in range(_ties.size() - 1, -1, -1):
		var t: Dictionary = _ties[i]
		t.age += delta
		var a: RefCounted = _view.fighters.get(t.a)
		var b: RefCounted = _view.fighters.get(t.b)
		if t.age >= t.life or a == null or b == null:
			_ties.remove_at(i)
			continue
		var k: float = 1.0 - t.age / t.life
		var from := Vector3(b.at.x, 1.2, b.at.y + 0.1)
		var to := Vector3(a.at.x, 1.2, a.at.y + 0.1)
		fx.line(13, from, to, 1.0 * k, Color(t.cb, 0.8 * k), 0.4)
		fx.line(12, from, to, 0.3 * k, Color(Color.WHITE, k), 0.4)
		fx.glow(2, from.lerp(to, clampf(t.age / 0.3, 0.0, 1.0)), 1.2, 1.2, t.cb)      # what the partner gives, on its way
