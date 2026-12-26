class_name ViewTown
extends Node3D
## The town behind the portal: a paved square on an island over a sunset, five people who wait for customers, and the gate home.
## Everything is made the first time you go in. The land is hidden while you are here, as in the Rift (rift.gd). Who lives where: data/town.gd.

const Body := preload("body.gd")
const DUSK := {"back": Color("1c0f1e"), "fog": Color("3a1c30"), "air": Color("8d7a92"), "light": Color("ffd2a8")}
const GATE := Color(1.0, 0.80, 0.52)
const LAMPS := [Vector2(-7.5, -10.5), Vector2(7.5, -10.5), Vector2(-9.0, 5.0), Vector2(9.0, 5.0), Vector2(-14.0, 12.0), Vector2(17.0, 12.0), Vector2(0.0, 14.5), Vector2(-23.0, -7.0), Vector2(23.0, -7.0)]
## [place, shape]: where the townspeople sleep, off the pavement
const HOUSES := [[Vector2(-7.0, -21.5), 2], [Vector2(-20.5, -20.0), 0], [Vector2(-13.0, -23.0), 1], [Vector2(7.5, -22.0), 0], [Vector2(13.5, -23.5), 2], [Vector2(20.5, -20.5), 1], [Vector2(-28.5, -10.0), 1], [Vector2(28.5, -10.5), 0], [Vector2(-31.0, 1.0), 2], [Vector2(31.0, 1.5), 1]]
const TREES := [Vector2(-2.6, -20.6), Vector2(3.4, -21.2), Vector2(-26.0, -15.8), Vector2(26.0, -16.2), Vector2(-29.6, 8.0), Vector2(29.2, 8.8), Vector2(-24.5, 15.2), Vector2(24.0, 15.8), Vector2(-10.0, 19.4), Vector2(11.0, 19.5), Vector2(-17.5, 17.6), Vector2(18.5, 17.4)]

var view: Node3D
var spots: Array[Dictionary] = []      # lights, for the view
var still: Array = []                  # decals, for the view
var made := false
var _floor := ShaderMaterial.new()
var _noise: ImageTexture
var _things: Array[Node3D] = []        # buildings
var _puffs: Array = []                 # [place, kind, seconds to the next]
var _folk := {}                        # who -> {"node","body","face"}
var _gate: MeshInstance3D
var _rng := RandomNumberGenerator.new()


func build(v: Node3D, noise: ImageTexture) -> void:
	view = v
	_noise = noise
	visible = false


## The first visit builds it: about as long as the flash that covers it
func lay() -> void:
	view._mat("gate_home").set_shader_parameter("violet", Vector4(GATE.r, GATE.g, GATE.b, 1.0))
	if made:
		return
	made = true
	var mid := Town.mid()
	_floor.shader = preload("town.gdshader")
	_floor.set_shader_parameter("ground_tex", Art.tex("ground_rock"))
	_floor.set_shader_parameter("noise_tex", _noise)
	_floor.set_shader_parameter("mid", mid)
	_floor.set_shader_parameter("wide", Town.WIDE)
	var ways := PackedVector2Array([Town.GATE])
	for who: String in Town.PEOPLE:
		ways.append(Town.PEOPLE[who].at)
	_floor.set_shader_parameter("spots", ways)
	var plane := PlaneMesh.new()
	plane.size = Vector2(190, 150)
	var f := MeshInstance3D.new()
	f.mesh = plane
	f.material_override = _floor
	f.position = Vector3(mid.x, 0, mid.y)
	add_child(f)
	_raise("town_stamp", 0, Town.PILLAR)
	for at: Vector2 in LAMPS:
		_raise("town_lamp", 0, at)
	for h: Array in HOUSES:
		_raise("town_house", h[1], h[0])
	for who: String in Town.PEOPLE:
		var p: Dictionary = Town.PEOPLE[who]
		if p.house != "":
			_raise(p.house, 0, p.house_at)
		if Body.has(p.body):
			var n := MeshInstance3D.new()
			n.material_override = view._mat("body_%s_%d" % [p.body, 5] if String(p.body).begins_with("hero") else "body_" + p.body)
			add_child(n)
			_folk[who] = {"node": n, "body": p.body, "face": PI * 0.5}
	for i in TREES.size():
		var t: MeshInstance3D = view._stand("tree_%d" % (i % 3), self)
		var at: Vector2 = mid + TREES[i]
		t.position = Vector3(at.x, 0, at.y)
		still.append([at, Vector2(3.4, 2.0), Color(0, 0, 0, 0.7), 0.0, 0.0])
	_gate = view._stand("gate_home", self)
	var g := Town.spot("gate")
	_gate.position = Vector3(g.x, 0, g.y - 1.6)
	still.append([g + Vector2(0, 0.6), Vector2(11, 9), Color(GATE, 0.45), 5.0, 0.0])
	spots.append({"id": "t_gate", "at": g + Vector2(0, 1.0), "h": 3.0, "c": GATE, "e": 2.8, "r": 12.0, "w": 5.0})


func _raise(kind: String, level: int, off: Vector2) -> void:
	var at := Town.mid() + off
	var n := BuildModels.make(kind, level, GATE)
	n.position = Vector3(at.x, 0, at.y)
	add_child(n)
	_things.append(n)
	for l: Dictionary in BuildModels.lamps(kind, level):
		var q := at + Vector2(l.at.x, l.at.z)
		spots.append({"id": "t%d" % spots.size(), "at": q, "h": l.at.y, "c": l.color, "e": l.energy, "r": l.range, "w": 3.0 if kind != "town_house" else 1.0})
		still.append([q + Vector2(0, 0.6), Vector2(7.5, 5.5), Color(l.color, 0.30), 5.0, q.x])
	for p: Dictionary in BuildModels.smoke(kind, level):
		_puffs.append([n.position + p.at, p.kind, 0.0])
	if kind not in ["town_lamp", "town_house"]:
		still.append([at + Vector2(0, 0.4), Vector2(7.0, 5.0) if kind != "town_desk" else Vector2(3.4, 2.4), Color(0, 0, 0, 0.6), 0.0, 0.0])


func mood() -> Dictionary:
	return DUSK


## Metres above the ground for a name over somebody's head
static func tall(who: String) -> float:
	return 3.1 if who == "gate" else 2.05


# ---------------------------------------------------------------- every frame while you are in here

func step(state: Dictionary, delta: float) -> void:
	var fx: ViewFx = view.fx
	for n in _things:
		BuildModels.step(n, fx.now)
	var fighters: Dictionary = state.get("fighters", {})
	for who: String in _folk:
		var p: Dictionary = _folk[who]
		var at := Town.spot(who)
		var to := PI * 0.5                      # to the camera, until somebody comes near: they turn to the nearest
		var best := 9.0
		for pid: int in fighters:
			var f: Dictionary = fighters[pid]
			if f.has("x"):
				var here := Vector2(f.x, f.y) if pid != view.me else Vector2(view.me_at)
				if here.distance_to(at) < best and here.distance_to(at) > 0.3:
					best = here.distance_to(at)
					to = (here - at).angle()
		p.face = lerp_angle(p.face, to, 1.0 - exp(-delta * 4.0))
		var n: MeshInstance3D = p.node
		Body.show(n, p.body, "idle", fposmod(fx.now / 2.1 + at.x * 0.13, 1.0) * Body.count(p.body, "idle"), delta)
		n.transform = Body.frame(Vector3(at.x, 0, at.y), Body.yaw(p.face), Body.size(p.body))
		fx.foot(at + Vector2(0.05, 0.02), Vector2(1.5, 0.7), 0.85)
	for q: Array in _puffs:
		q[2] -= delta
		if q[2] <= 0.0:
			q[2] = _rng.randf_range(0.25, 0.6)
			if q[1] == "sparks":
				fx.spark(q[0] + Vector3(_rng.randf_range(-0.6, 0.6), 0, 0), Vector3(_rng.randf_range(-0.8, 0.8), _rng.randf_range(1.5, 3.2), 0.4), 0.9, 0.09, Color(1.0, 0.6, 0.2), 0, 4.0)
			else:
				fx.spark(q[0], Vector3(_rng.randf_range(0.1, 0.5), 0.9, 0), 2.4, 0.9, Color(0.42, 0.34, 0.42, 0.35) if q[1] == "smoke" else Color(0.75, 0.9, 0.85, 0.3), 1, 0.0)
	var g := Town.spot("gate")
	_gate.set_instance_shader_parameter("i_fx", Vector4(0, 1.0 + 0.35 * sin(fx.now * 2.2), 0, 0.3))
	if _rng.randf() < delta * 12.0:
		var q := g + Vector2(_rng.randf_range(-2.4, 2.4), _rng.randf_range(-1.4, 0.6))
		fx.spark(Vector3(q.x, 0.1, q.y), Vector3((g.x - q.x) * 0.8, 2.2, 0), 1.3, 0.11, GATE, 0, 0.0)
	if _rng.randf() < delta * 2.5:              # pink slips blow across the square
		var q: Vector2 = view.me_at + Vector2(-16.0, _rng.randf_range(-10.0, 9.0))
		fx.spark(Vector3(q.x, _rng.randf_range(0.5, 3.0), q.y), Vector3(_rng.randf_range(3.0, 5.0), _rng.randf_range(-0.2, 0.3), _rng.randf_range(-0.5, 0.5)), 6.0, 0.2, Color(1.0, 0.66, 0.70, 0.9), 0, 0.0)
