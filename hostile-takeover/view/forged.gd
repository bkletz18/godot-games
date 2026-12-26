extends RefCounted
## 6.3: what the forge put on an item, as you see it on the item in the hand, and the hammer blow when something is forged.
## company.forged = {weapon id: {ability id: level 1..3}}. Only a look: it reads, and changes nothing.

## Each ability's colour, and how many sparks a second level 1 lets go of. More with every level
const LOOK := {
	"bleed": [Color(0.55, 0.02, 0.05), 9.0], "stun": [Color(1.0, 0.88, 0.45), 6.0], "burn": [Color(0.95, 0.36, 0.06), 9.0], "frost": [Color(0.82, 0.92, 1.0), 6.0],
	"spark": [Color(1.0, 0.97, 0.85), 5.0], "drain": [Color(0.6, 0.03, 0.08), 0.0], "knock": [Color(0.95, 0.88, 0.75), 0.0], "reload": [Color(0.93, 0.70, 0.34), 0.0],
	"mag": [Color(0.93, 0.70, 0.34), 0.0], "pierce": [Color(1.0, 0.95, 0.82), 0.0], "reach": [Color(0.92, 0.94, 1.0), 0.0], "quick": [Color(0.95, 0.95, 0.9), 7.0],
	"echo": [Color(0.86, 0.86, 0.95), 0.0], "free": [Color(1.0, 0.85, 0.5), 0.0]}
const HAMMER := 0.34                   # seconds from the event until the hammer lands

var _view: Node3D
var _rng := RandomNumberGenerator.new()
var _stars: Array[Dictionary] = []     # creatures that are stunned: {"at","fid","t"}
var _blows: Array[Dictionary] = []     # hammers on their way down: {"at","c","t","n"}


func _init(view: Node3D) -> void:
	_view = view


func clear() -> void:
	_blows.clear()
	_stars.clear()


static func on(company: Dictionary, id: String) -> Dictionary:
	var all: Variant = company.get("forged", {})
	var mine: Variant = all.get(id, {}) if all is Dictionary else {}
	return mine if mine is Dictionary else {}


## The item in a hand this frame. grip and tip in the world, chest = the middle of who holds it, reload = seconds left of reloading
func draw(has: Dictionary, grip: Vector3, tip: Vector3, chest: Vector3, reload: float, delta: float) -> void:
	var fx: Node3D = _view.fx
	var now: float = fx.now
	var way := tip - grip
	var long := maxf(way.length(), 0.01)
	var side := Vector3(-way.y, way.x, 0).normalized()
	for id: String in has:
		if not LOOK.has(id):
			continue
		var c: Color = LOOK[id][0]
		var lv := clampi(int(has[id]), 1, 3)
		var k := 0.6 + 0.2 * lv
		var p := grip.lerp(tip, _rng.randf_range(0.25, 1.0))
		var now_and_then := _rng.randf() < float(LOOK[id][1]) * k * delta
		match id:
			"bleed":                      # drops that fall from the edge
				if now_and_then:
					fx.spark(p, Vector3(0, -0.2, 0), 0.55, 0.075 * k, c, 0, 7.0)
			"stun":                       # little stars that gather at the tip
				if now_and_then:
					fx.spark(tip + Vector3(_rng.randf_range(-0.25, 0.25), _rng.randf_range(-0.2, 0.3), 0.05), Vector3.ZERO, 0.22, 0.28 * k, c, 3)
			"burn":
				fx.glow(2, grip.lerp(tip, 0.75), 0.75 * k, 0.75 * k, Color(c, 0.35 + 0.1 * sin(now * 11.0)))
				if now_and_then:
					fx.spark(p, Vector3(_rng.randf_range(-0.2, 0.2), 1.3, 0), 0.5, 0.1 * k, c, 0, -1.5)
			"frost":                      # its breath sinks
				if now_and_then:
					fx.spark(p, Vector3(_rng.randf_range(-0.15, 0.15), -0.35, 0.05), 0.8, 0.26 * k, Color(c, 0.3), 1, 0.0, 1.0)
					fx.spark(p, Vector3.ZERO, 0.3, 0.07, Color.WHITE, 3)
			"spark":                      # lightning crawls along it in jumps
				if fmod(now, 0.5) < 0.12 + 0.06 * lv:
					var was := grip
					for i in 4:
						var next := grip.lerp(tip, (i + 1) / 4.0) + (side * _rng.randf_range(-0.12, 0.12) if i < 3 else Vector3.ZERO) + Vector3(0, 0, 0.06)
						fx.line(10, was, next, 0.11 * k, c, 1.0)
						was = next
			"drain":                      # a red thread back to him
				var bow := (tip + chest) * 0.5 + Vector3(0, 0.25 + 0.1 * sin(now * 4.0), 0.1)
				fx.line(10, tip, bow, 0.07 * k, Color(c, 0.75), 1.0)
				fx.line(10, bow, chest, 0.07 * k, Color(c, 0.75), 1.0)
				fx.glow(2, tip.lerp(chest, fmod(now * 1.3, 1.0)), 0.22 * k, 0.22 * k, c)
			"knock":                      # a ring that opens at the tip
				var open := fmod(now * 0.9, 1.0)
				fx.glow(1, tip, (0.25 + 0.45 * open) * k, (0.25 + 0.45 * open) * k, Color(c, 0.35 * (1.0 - open)))
			"reload":                     # sparks that run round, faster while he reloads
				for i in 1 + lv:
					var a := now * (18.0 if reload > 0.0 else 4.0) + TAU * i / (1 + lv)
					fx.glow(2, grip.lerp(tip, 0.35) + Vector3(cos(a) * 0.17, sin(a) * 0.17, 0.08), 0.12, 0.12, c)
			"mag":                        # rounds in a row under the barrel
				for i in 2 + lv:
					fx.line(11, grip.lerp(tip, 0.25 + 0.09 * i) - Vector3(0, 0.24, -0.06), grip.lerp(tip, 0.25 + 0.09 * i) - Vector3(0, 0.1, -0.06), 0.07, Color(c, 0.9))
			"pierce":                     # a point of light before the muzzle
				fx.line(11, tip - way / long * 0.3, tip + way / long * (0.25 + 0.1 * lv), 0.16, c)
			"reach":                      # the ghost of a longer blade
				fx.line(11, tip - way / long * 0.6, tip + way / long * (0.3 + 0.15 * lv), 0.24, Color(c, 0.4 + 0.1 * sin(now * 5.0)))
			"quick":
				if now_and_then:
					fx.spark(p, -way / long * 1.6, 0.18, 0.16 * k, Color(c, 0.6), 2)
			"echo":                       # a pale double beside it
				var off := side * (0.12 + 0.03 * sin(now * 3.0)) + Vector3(0, 0, -0.05)
				fx.line(10, grip + off, tip + off, 0.1 * k, Color(c, 0.6), 1.0)
			"free":                       # runes that go round the tip
				for i in lv + 1:
					var a := now * 1.7 + TAU * i / (lv + 1)
					fx.glow(2, tip + Vector3(cos(a) * 0.32, 0.1 * sin(a * 2.0), sin(a) * 0.2), 0.13, 0.2, c)


## {kind: "forged", ability, level, at}: a hammer comes down on the anvil, once for every level
func event(e: Dictionary) -> void:
	if e.get("kind", "") == "forge" and e.get("what", "") == "stun" and e.get("at") is Vector2:      # stars go round whoever is stunned
		_stars.append({"at": e.at, "fid": int(e.get("fid", 0)), "t": maxf(0.35, float(e.get("t", 0.0)))})
	if e.get("kind", "") != "forged" or not e.get("at") is Vector2:
		return
	var c: Color = LOOK.get(String(e.get("ability", "")), [Color(1.0, 0.6, 0.2)])[0]
	for i in clampi(int(e.get("level", 1)), 1, 3):
		_blows.append({"at": e.at, "c": c, "t": HAMMER * (1.0 + i * 1.3), "last": i == clampi(int(e.get("level", 1)), 1, 3) - 1})


func step(delta: float) -> void:
	var fx: Node3D = _view.fx
	for s: Dictionary in _stars.duplicate():
		s.t -= delta
		if s.t <= 0.0:
			_stars.erase(s)
			continue
		if _view.foes.has(s.fid):
			s.at = _view.foes[s.fid].at
		for i in 4:
			var a: float = fx.now * 5.0 + TAU * i / 4.0
			fx.glow(2, Vector3(s.at.x + cos(a) * 0.7, 2.5 + 0.12 * sin(a * 2.0), s.at.y + sin(a) * 0.35), 0.3, 0.3, LOOK.stun[0])
	for b: Dictionary in _blows.duplicate():
		b.t -= delta
		var at: Vector2 = b.at
		var foot := Vector3(at.x, 1.3, at.y + 0.1)
		if b.t > 0.0:
			if b.t < HAMMER:              # the hammer: a shaft and a bright head, falling faster and faster
				var up := sin(b.t / HAMMER * PI * 0.5)
				var head := foot + Vector3(0.9 * up, 2.4 * up, 0)
				fx.line(12, foot + Vector3(1.7, 0.4 + 1.2 * up, 0), head, 0.16, Color(0.9, 0.8, 0.65))
				fx.glow(4, head, 0.75, 0.55, Color(1.0, 0.75, 0.45))
			continue
		_blows.erase(b)
		fx.burst(at, 1.3, 34 if b.last else 20, 9.0, 0.7, 0.1, Color(1.0, 0.72, 0.3), 2, 12.0)
		fx.burst(at, 1.3, 14, 5.0, 0.8, 0.12, b.c, 0, 5.0)
		fx.ring(at, 3.2 if b.last else 2.0, 0.3, b.c)
		_view.flash(at, 1.6, b.c, 7.0 if b.last else 4.0, 9.0, 0.3)
		_view.shake(0.3 if b.last and at.distance_to(_view.me_at) < 6.0 else 0.0)
		Audio.cue("clang", at, 0.0 if b.last else 0.2)
		if b.last:
			Audio.cue("reloaded", at)
