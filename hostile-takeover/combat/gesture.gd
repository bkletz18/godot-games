extends RefCounted
## Reads what the mouse is doing round the fighter, so a basic blow can take its shape (Fighter.SHAPES):
## sweep sideways = "wide", push away = "stab", pull back = "yank", circle = "spin", hold still = "" (the plain combo).
## main.gd feeds it once a step with where the mouse is on the ground, seen from the fighter.

const N := 32                         # steps remembered
const SPAN := 0.18                    # seconds a sweep, push or pull is read over
const SPIN_SPAN := 0.5                # a circle takes longer
const SWEEP := 2.2                    # metres sideways inside SPAN
const PUSH := 1.8                     # metres away from you, or towards you
const SPIN := 4.2                     # radians round you inside SPIN_SPAN
const NEAR := 0.6                     # closer to your feet than this the mouse says nothing

var _at := PackedVector2Array()
var _dt := PackedFloat32Array()
var _i := 0


func _init() -> void:
	_at.resize(N)
	_dt.resize(N)
	clear()


func clear() -> void:
	for k in N:
		_at[k] = Vector2.ZERO
		_dt[k] = 0.0


## rel: the mouse on the ground minus the fighter's place. Returns the shape it draws right now
func feed(rel: Vector2, dt: float) -> String:
	_i = (_i + 1) % N
	_at[_i] = rel
	_dt[_i] = dt
	if rel.length() < NEAR:
		return ""
	var back := 0.0
	var turned := 0.0
	var side := 0.0
	var out := 0.0
	var read := false
	var last := rel
	for k in range(1, N):
		var j := (_i - k + N) % N
		back += _dt[(j + 1) % N]
		var p := _at[j]
		if _dt[j] <= 0.0 or p.length() < NEAR or back > SPIN_SPAN:
			break
		turned += angle_difference(p.angle(), last.angle())
		last = p
		if back <= SPAN:
			side = angle_difference(p.angle(), rel.angle()) * (p.length() + rel.length()) * 0.5
			out = rel.length() - p.length()
			read = true
	if absf(turned) >= SPIN:
		return "spin"
	if not read:
		return ""
	if absf(side) >= SWEEP and absf(side) > absf(out):
		return "wide"
	if out >= PUSH:
		return "stab"
	if out <= -PUSH:
		return "yank"
	return ""
