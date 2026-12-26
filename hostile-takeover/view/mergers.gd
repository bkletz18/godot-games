extends RefCounted
## Merger ultimates as you see them (6.4), for every player alike: the rings and the thread that say "press now", the moment two ultimates become
## one, and each pulse of the partner's part. moves.gd calls it. It reads the host's "move" events "offer", "merger" and "pulse"
## (combat/mergers.gd) and, for yourself, "join" and "join_left" of your own fighter.

const Mergers := preload("res://combat/mergers.gd")
const Spells := preload("spells.gd")
const RING := 1.7                      # metres, where the ring of the offer has closed when the time is up
const RING_FROM := 3.4
const SEEN := "user://seen.cfg"        # small things explained once, as in ui/hud.gd
const TOLD_ENOUGH := 2                 # after so many mergers of your own the hint stays away
const HINT_AGAIN := 45.0               # seconds between two hints
const DRAWN := 10                      # creatures one pulse is drawn on at most. The damage reaches all of them

var _view: Node3D
var _rng := RandomNumberGenerator.new()
var _offers := {}                      # pid -> [seconds left, colour]
var _ties: Array[Dictionary] = []      # threads between two who merge: {"a","b","age","life","ca","cb"}
var _done := -1                        # mergers I have been part of, on this computer. -1: not read yet
var _hint_wait := 0.0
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
			if _view.overlay._word.is_empty() or _joining == 0:      # a PARRY in between does not take the sign away for good
				_view.overlay.word("%s  JOIN" % UiSkin.cap("ultimate"), c, Mergers.WINDOW * k, Mergers.title(String(mate_net(to).get("klass", "")), String(net.get("klass", ""))))
	_joining = to
	if to == 0 and _hint_wait <= 0.0 and act in ["idle", "walk"] and _both_full(v, net):
		_hint_wait = HINT_AGAIN
		if _merged_before() < TOLD_ENOUGH:
			_view.overlay.word("BOTH FULL", _col(String(net.get("klass", ""))), 4.0, "One fires with %s, the other presses it too: a merger" % UiSkin.cap("ultimate"))


## A friend near me has a full meter, and so have I
func _both_full(v: RefCounted, net: Dictionary) -> bool:
	if float(net.get("ult", 0.0)) < 100.0 or String(net.get("klass", "")) == "":
		return false
	for pid: int in _view.fighters:
		var p := mate_net(pid)
		if pid != v.pid and float(p.get("ult", 0.0)) >= 100.0 and String(p.get("klass", "")) != "" and not p.get("down", false) and Sim.firm(_view._state, pid) == Sim.firm(_view._state, v.pid) and _view.fighters[pid].at.distance_to(v.at) <= Mergers.FAR:
			return true
	return false


func _merged_before(more := 0) -> int:
	if _done < 0 or more > 0:
		var seen := ConfigFile.new()
		seen.load(SEEN)
		_done = int(seen.get_value("hud", "merged", 0)) + more
		if more > 0:
			seen.set_value("hud", "merged", _done)
			seen.save(SEEN)
	return _done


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
				if not _view.lesson and _merged_before() < TOLD_ENOUGH:
					_merged_before(1)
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
	var sp: Spells = _view.spells
	var high := Vector3(at.x, 1.4, at.y + 0.1)
	var i := 0
	for fid: Variant in e.get("fids", []):
		var f: RefCounted = _view.foes.get(fid)
		if f == null or i >= DRAWN:
			continue
		var mid := Vector3(f.at.x, f.top * 0.5, f.at.y + 0.3)
		var big: float = clampf(f.top * 0.45, 0.6, 1.8)
		var wait := i * 0.02
		i += 1
		match k:
			"blade":                           # two strokes of the brush across it
				for s: float in [-1.0, 1.0]:
					var way := Vector3(1.5 * big, 0.9 * big * s, 0.0).rotated(Vector3.BACK, _rng.randf_range(-0.4, 0.4))
					sp.streak(Spells.BRUSH_K, mid - way, mid + way, 0.7 * big, 0.24, c, wait + (0.05 if s > 0.0 else 0.0))
			"gun":                             # rounds out of the middle, and gold that falls
				for n in 3:
					var off := Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.4, 0.4), 0.0)
					sp.streak(Spells.STREAK_K, high + off, mid + off, 0.3, 0.14, c, wait + n * 0.04)
				sp.puff(Spells.STAR_K, mid, Vector3.ZERO, 0.5, 1.3 * big, 0.14, c, wait)
				if i <= 4:
					sp.chunk("coin", mid, Vector3(_rng.randf_range(-2.5, 2.5), 5.0, _rng.randf_range(-1.5, 1.5)), 0.22, 0.8, c, Spells.GILT, 0.4)
			"blast":                           # the big one comes last
				if last and i <= 3:
					sp.blast(f.at, 1.6 * big, c)
				elif not last:
					sp.puff(Spells.BLAST_K, mid, Vector3(0, 1.5, 0), 0.7 * big, 1.9 * big, 0.36, c, wait)
					sp.puff(Spells.SMOKE_K, mid, Vector3(0, 1.8, 0), 0.6 * big, 1.6 * big, 0.7, Color(Spells.SMOKE.darkened(0.35), 0.6), wait + 0.06)
			"engineer":
				sp.streak(Spells.BOLT_K, high, mid, 1.0, 0.2, c, wait)
				sp.puff(Spells.STAR_K, mid, Vector3.ZERO, 0.4, 1.4 * big, 0.14, c, wait)
			"medic":                           # a cross of light on it
				sp.puff(Spells.CROSS_K, mid, Vector3(0, 1.2, 0), 0.6 * big, 1.5 * big, 0.4, c, wait)
			_:                                 # ice out of the ground
				for q: float in [-0.5, 0.0, 0.5]:
					sp.grow(f.at + Vector2(q * big, 0.15), Vector2(q * 0.7, 0.1), f.top * (0.95 - absf(q) * 0.6), 0.34 * big, 0.7, c, wait)
				sp.leave(Spells.FROST, f.at, 1.2 * big, 1.2, c, wait)
	if i > 0:
		Audio.cue({"blade": "thrust", "gun": "gun_pistol", "blast": "boom", "engineer": "tower", "medic": "heal"}.get(k, "frost"), at)
		_view.shake((0.45 if last else 0.15) * near)
	_view._wants.append({"id": "merger%d" % int(e.get("with", 0)), "at": at, "h": 2.0, "c": c, "e": 4.0, "r": 9.0, "w": 2.0})


func step(delta: float) -> void:
	var fx: Node3D = _view.fx
	_hint_wait = maxf(0.0, _hint_wait - delta)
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
