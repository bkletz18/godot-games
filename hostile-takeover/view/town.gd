class_name ViewTown
extends Node3D
## The town behind the portal: a white marble square on an island over a sea of clouds, the people who wait for customers, and the gate home.
## Everything is made the first time you go in. The land is hidden while you are here, as in the Rift (rift.gd). Who lives where: data/town.gd.
## The ground is town.gdshader, the clouds town_sky.gdshader, everything that stands is a model from town_shapes.gd.

const Body := preload("body.gd")
const DAY := {"back": Color("3f6fc4"), "fog": Color("86a9e0"), "air": Color("7d9be0"), "light": Color("ffe9c4"), "sun": 1.2, "near": 62.0, "far": 330.0}
const GATE := Color(1.0, 0.80, 0.46)
const LAMPS := [Vector2(-7.5, -10.5), Vector2(7.5, -10.5), Vector2(-9.0, 5.0), Vector2(8.0, 3.6), Vector2(-14.0, 12.0), Vector2(17.0, 12.0), Vector2(-23.0, -7.0), Vector2(23.0, -7.0)]
## [place, shape]: where the townspeople live, off the pavement
const HOUSES := [[Vector2(-10.4, -20.6), 2], [Vector2(10.4, -20.6), 2], [Vector2(-17.0, -19.0), 0], [Vector2(17.4, -19.0), 1], [Vector2(-28.0, -8.0), 2], [Vector2(28.0, -8.0), 2]]
## [kind, shape, place]: the garden, and statues on the square
const GARDEN := [["town_statue", 0, Vector2(-5.6, -13.4)], ["town_statue", 1, Vector2(5.6, -13.4)], ["town_statue", 1, Vector2(-23.0, 11.0)], ["town_statue", 0, Vector2(23.0, 11.0)],
	["town_tree", 0, Vector2(-6.4, -20.6)], ["town_tree", 0, Vector2(6.4, -20.6)], ["town_tree", 1, Vector2(-13.4, -20.4)], ["town_tree", 1, Vector2(13.2, -20.6)], ["town_tree", 0, Vector2(-22.4, -17.6)], ["town_tree", 0, Vector2(22.4, -17.6)], ["town_tree", 2, Vector2(-25.4, -13.6)], ["town_tree", 2, Vector2(25.4, -13.6)],
	["town_tree", 2, Vector2(-28.3, -3.0)], ["town_tree", 2, Vector2(28.3, -3.0)], ["town_tree", 1, Vector2(-28.6, 10.2)], ["town_tree", 1, Vector2(28.6, 10.2)], ["town_tree", 0, Vector2(-26.8, 13.0)], ["town_tree", 0, Vector2(26.8, 13.0)],
	["town_urn", 0, Vector2(-3.0, -22.4)], ["town_urn", 0, Vector2(3.0, -22.4)],
	["town_urn", 0, Vector2(-3.6, 17.3)], ["town_urn", 0, Vector2(3.6, 17.3)], ["town_urn", 0, Vector2(-17.0, 16.3)], ["town_urn", 0, Vector2(20.0, 15.2)], ["town_urn", 0, Vector2(-25.6, -2.0)], ["town_urn", 0, Vector2(25.6, -2.0)]]
## [shape, place, metres below the square, size]: the rest of the city, standing in the clouds
const SPIRES := [[0, Vector2(-22.0, -58.0), 46.0, 1.0], [2, Vector2(14.0, -66.0), 48.0, 1.05], [1, Vector2(-4.0, -50.0), 42.0, 0.9], [0, Vector2(40.0, -74.0), 52.0, 1.1], [1, Vector2(34.0, -46.0), 44.0, 0.9], [2, Vector2(-46.0, -72.0), 50.0, 1.05], [1, Vector2(-50.0, -34.0), 46.0, 1.0],
	[0, Vector2(62.0, -40.0), 52.0, 0.9], [0, Vector2(-66.0, -14.0), 52.0, 0.9], [1, Vector2(52.0, 14.0), 48.0, 0.9], [2, Vector2(-50.0, 24.0), 56.0, 0.8], [2, Vector2(2.0, -104.0), 50.0, 1.1], [0, Vector2(-30.0, -112.0), 50.0, 1.1], [1, Vector2(30.0, -108.0), 46.0, 1.2]]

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
	if made:
		return
	made = true
	var mid := Town.mid()
	_floor.shader = preload("town.gdshader")
	_floor.set_shader_parameter("noise_tex", _noise)
	_floor.set_shader_parameter("mid", mid)
	_floor.set_shader_parameter("wide", Town.WIDE)
	var ways := PackedVector2Array([Town.GATE])
	for who: String in Town.PEOPLE:
		ways.append(Town.PEOPLE[who].at)
	_floor.set_shader_parameter("spots", ways)
	var plane := PlaneMesh.new()
	plane.size = Vector2(70, 64)
	var f := MeshInstance3D.new()
	f.mesh = plane
	f.material_override = _floor
	f.position = Vector3(mid.x, 0, mid.y)
	add_child(f)
	for deep: float in [40.0, 17.0]:       # two layers of cloud, so they slide past each other as you walk
		var sky := ShaderMaterial.new()
		sky.shader = preload("town_sky.gdshader")
		sky.set_shader_parameter("cloud_tex", Art.tex("town_clouds"))
		sky.set_shader_parameter("mid", mid)
		sky.set_shader_parameter("whole", deep > 20.0)
		var p2 := PlaneMesh.new()
		p2.size = Vector2(620, 520)
		var c := MeshInstance3D.new()
		c.mesh = p2
		c.material_override = sky
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.position = Vector3(mid.x, -deep, mid.y - 120.0)
		add_child(c)
	_raise("town_isle", 0, Vector2.ZERO)
	for q: Array in SPIRES:
		var n := _raise("town_spire", q[0], q[1])
		n.position.y = -q[2]
		n.scale = Vector3.ONE * q[3]
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for s: float in [-1.0, 1.0]:           # a viaduct to either side
		for i in 5:
			_raise("town_bridge", 0, Vector2((37.0 + 12.0 * i) * s, -2.0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for q: Array in GARDEN:
		_raise(q[0], q[1], q[2])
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
	var g := Town.spot("gate")
	_raise("town_gate", 0, Town.GATE + Vector2(0.0, -2.8))
	var card := QuadMesh.new()             # the light in the innermost arch
	card.size = Vector2(3.8, 4.9)
	_gate = MeshInstance3D.new()
	_gate.mesh = card
	var glow := ShaderMaterial.new()
	glow.shader = preload("town_light.gdshader")
	glow.set_shader_parameter("color", GATE)
	_gate.material_override = glow
	_gate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gate.position = Vector3(g.x, 0.7 + 2.45, g.y - 4.9)
	add_child(_gate)
	still.append([g + Vector2(0, 0.2), Vector2(9, 5), Color(GATE, 0.35), 5.0, 0.0])
	spots.append({"id": "t_gate", "at": g + Vector2(0, 1.0), "h": 3.0, "c": GATE, "e": 1.0, "r": 12.0, "w": 5.0})


func _raise(kind: String, level: int, off: Vector2) -> Node3D:
	var at := Town.mid() + off
	var n := BuildModels.make(kind, level, GATE)
	n.position = Vector3(at.x, 0, at.y)
	add_child(n)
	_things.append(n)
	for l: Dictionary in BuildModels.lamps(kind, level):
		var q := at + Vector2(l.at.x, l.at.z)
		spots.append({"id": "t%d" % spots.size(), "at": q, "h": l.at.y, "c": l.color, "e": l.energy * 0.45, "r": l.range, "w": 3.0 if kind != "town_house" else 1.0})
	for p: Dictionary in BuildModels.smoke(kind, level):
		_puffs.append([n.position + p.at, p.kind, 0.0])
	return n


func mood() -> Dictionary:
	return DAY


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
				fx.spark(q[0], Vector3(_rng.randf_range(0.1, 0.5), 0.9, 0), 2.4, 0.9, Color(0.8, 0.84, 0.95, 0.35) if q[1] == "smoke" else Color(0.75, 0.9, 0.85, 0.3), 1, 0.0)
	var g := Town.spot("gate")
	if _rng.randf() < delta * 12.0:
		var q := g + Vector2(_rng.randf_range(-2.4, 2.4), _rng.randf_range(-1.4, 0.6))
		fx.spark(Vector3(q.x, 0.1, q.y), Vector3((g.x - q.x) * 0.8, 2.2, 0), 1.3, 0.11, GATE, 0, 0.0)
	if _rng.randf() < delta * 2.5:              # petals blow across the square
		var q: Vector2 = view.me_at + Vector2(-16.0, _rng.randf_range(-10.0, 9.0))
		fx.spark(Vector3(q.x, _rng.randf_range(0.5, 3.0), q.y), Vector3(_rng.randf_range(3.0, 5.0), _rng.randf_range(-0.2, 0.3), _rng.randf_range(-0.5, 0.5)), 6.0, 0.2, Color(1.0, 0.66, 0.70, 0.9), 0, 0.0)
