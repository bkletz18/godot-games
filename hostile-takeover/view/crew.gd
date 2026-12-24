extends RefCounted
## The guard who works a mortar. He ducks as it fires, takes a shell from the ground, drops it down the barrel and ducks again.
## He is only drawn: the rules fire the mortar, and he keeps their time by how long the last two shots lay apart.

const Beast := preload("beast.gd")
const KIND := "crew"
const LOAD := 2.2                      # seconds his pictures take at their own speed
const BLINK := 0.12                    # to get down when nobody warned him
const OFF := Vector2(1.05, 0.62)       # where he stands: beside the barrel, a step towards the camera

class Mate:
	var node: MeshInstance3D
	var side := 1.0                    # 1: he stands left of the mortar and looks right
	var fired := -99.0
	var gap := 4.0                     # seconds between two shots
	var up := true                     # he was standing when it fired

var _view: Node3D
var _all := {}                         # building's id -> Mate


func _init(view: Node3D) -> void:
	_view = view


func clear() -> void:
	_all.clear()                       # the nodes go with the view's root


## A mortar fired
func fire(bid: int) -> void:
	var m: Mate = _all.get(bid)
	if m == null:
		return
	var now: float = _view.fx.now
	var since := now - m.fired
	m.up = since > m.gap + 0.6
	if since < 7.0:
		m.gap = clampf(since, 1.6, 4.5)
	m.fired = now


## Which of his pictures shows: [move, number]
static func pick(since: float, gap: float, up: bool, now: float) -> Array:
	var rise := Beast.count(KIND, "f_rise")
	if since < BLINK and up:
		return ["rise", (1.0 - since / BLINK) * (rise - 1)]
	var n := Beast.count(KIND, "f_load")
	if since < gap + 0.6:
		return ["load", minf(since * n / LOAD * maxf(1.0, LOAD / (gap - 0.25)), n - 1)]
	var t := (since - gap - 0.6) / 0.45
	if t < 1.0:
		return ["rise", t * (rise - 1)]
	return ["idle", fposmod(now / 1.9, 1.0) * Beast.count(KIND, "f_idle")]


## Every frame, for the mortars near the camera
func step(near: Array) -> void:
	if not Beast.has(KIND):
		return
	var here := {}
	for b: Object in near:
		if b.kind != "mortar" or not b.solid or b.node == null or not is_instance_valid(b.node):
			continue
		here[b.id] = true
		var m: Mate = _all.get(b.id)
		if m == null:
			m = Mate.new()
			m.node = _view._stand("foe_guard_idle", _view._home)
			m.node.material_override = _view._mat("beast_" + KIND)
			_all[b.id] = m
		_draw(b, m)
	for id: int in _all.keys():
		if not here.has(id):
			_all[id].node.queue_free()
			_all.erase(id)


func _draw(b: Object, m: Mate) -> void:
	var fx: ViewFx = _view.fx
	var since: float = fx.now - m.fired
	var way := cos(float(b.node.get_meta("aim")))
	if absf(way) > 0.25 and since > m.gap:            # he only walks round it when he has nothing to do
		m.side = signf(way)
	var at: Vector2 = b.mid + Vector2(-OFF.x * m.side, OFF.y)
	var got := pick(since, m.gap, m.up, fx.now + b.id * 0.37)
	Beast.show(m.node, KIND, "f_" + String(got[0]), got[1])
	m.node.position = Vector3(at.x, -Beast.sole(KIND), at.y)
	m.node.set_instance_shader_parameter("i_flip", m.side)
	m.node.set_instance_shader_parameter("i_fx", Vector4(maxf(0.0, 0.5 - since * 5.0), 1.0, 0.0, 0.35))      # the flash lights him up
	m.node.set_instance_shader_parameter("i_edge", Color(_view._color(b.cid), 0.35))
	fx.decal(at, Vector2(1.7, 1.0), Color(0, 0, 0, 0.8), 0)
