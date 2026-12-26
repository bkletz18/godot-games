class_name ViewTown
extends Node3D
## The town behind the portal: a white marble square on an island over a sea of clouds, the people who wait for customers, and the gate home.
## Everything is made the first time you go in. The land is hidden while you are here, as in the Rift (rift.gd). Who lives where: data/town.gd.
## The ground is town.gdshader, the clouds town_sky.gdshader, everything that stands is a model from town_shapes.gd.

const Body := preload("body.gd")
const NIGHT := {"back": Color("060408"), "fog": Color("0e0a10"), "air": Color("5a6a70"), "light": Color("d8dcea"), "sun": 0.68, "near": 62.0, "far": 330.0}
const GATE := Color(1.0, 0.72, 0.56)
const LAMPS := [Vector2(-9.6, -6.6), Vector2(9.6, -6.6), Vector2(-9.0, 4.4), Vector2(8.2, 4.4), Vector2(-20.4, 11.0), Vector2(14.4, 13.4), Vector2(-24.0, -3.4), Vector2(24.0, -3.4)]
## [place, shape]: what stands in the garden round the square, off the pavement
const HOUSES := [[Vector2(0.0, -23.0), 1], [Vector2(-7.4, -21.0), 4], [Vector2(7.4, -21.0), 4], [Vector2(-14.6, -20.4), 3], [Vector2(14.6, -20.4), 3], [Vector2(-23.4, -17.6), 0], [Vector2(23.4, -17.6), 0],
	[Vector2(-28.4, -11.4), 5], [Vector2(28.4, -11.4), 5], [Vector2(-28.8, -5.4), 2], [Vector2(28.8, -5.4), 2]]
## [kind, shape, place]: the garden, and statues on the square
const GARDEN := [["town_statue", 0, Vector2(-5.6, -13.4)], ["town_statue", 1, Vector2(5.6, -13.4)], ["town_statue", 1, Vector2(-23.6, 8.6)], ["town_statue", 0, Vector2(23.6, 8.6)],
	["town_tree", 0, Vector2(-20.2, -19.2)], ["town_tree", 0, Vector2(20.2, -19.2)], ["town_tree", 0, Vector2(-10.4, -19.6)], ["town_tree", 0, Vector2(10.4, -19.6)],
	["town_tree", 2, Vector2(-26.8, -14.0)], ["town_tree", 2, Vector2(26.8, -14.0)], ["town_tree", 1, Vector2(-27.4, -1.8)], ["town_tree", 1, Vector2(27.4, -1.8)], ["town_tree", 0, Vector2(-25.4, 14.6)], ["town_tree", 0, Vector2(25.4, 14.6)],
	["town_tree", 2, Vector2(-23.0, 15.8)], ["town_tree", 2, Vector2(23.0, 15.8)], ["town_urn", 0, Vector2(-9.6, 17.2)], ["town_urn", 0, Vector2(-1.0, 17.3)], ["town_urn", 0, Vector2(6.0, 17.3)], ["town_urn", 0, Vector2(13.0, 16.6)],
	["town_tree", 1, Vector2(-28.2, 10.6)], ["town_tree", 1, Vector2(28.2, 10.6)],
	["town_wing", 0, Vector2(-20.0, -14.6)], ["town_wing", 0, Vector2(20.0, -14.6)]]
## [shape, place, metres below the square]: the rest of the city, on rocks of its own
const QUARTERS := [[0, Vector2(-17.0, -39.0), 9.0], [1, Vector2(17.0, -40.0), 10.0], [2, Vector2(0.0, -46.0), 13.0], [2, Vector2(-37.0, -36.0), 12.0], [0, Vector2(38.0, -37.0), 12.0], [1, Vector2(-52.0, -19.0), 14.0], [2, Vector2(52.0, -20.0), 14.0],
	[0, Vector2(-58.0, 14.0), 20.0], [1, Vector2(58.0, 14.0), 20.0], [1, Vector2(-22.0, -64.0), 16.0], [0, Vector2(20.0, -66.0), 17.0], [1, Vector2(-62.0, -42.0), 15.0], [1, Vector2(62.0, -44.0), 15.0], [0, Vector2(-66.0, -4.0), 15.0], [2, Vector2(66.0, -2.0), 15.0], [2, Vector2(-2.0, -86.0), 19.0]]
## [shape, place, metres below the square, size]: towers beyond that, standing in the clouds
const SPIRES := [[0, Vector2(-44.0, -84.0), 46.0, 1.0], [2, Vector2(44.0, -88.0), 48.0, 1.05], [0, Vector2(80.0, -74.0), 50.0, 1.1], [2, Vector2(-84.0, -66.0), 50.0, 1.05], [1, Vector2(-62.0, 26.0), 50.0, 0.9], [2, Vector2(24.0, -124.0), 50.0, 1.1], [0, Vector2(-28.0, -126.0), 50.0, 1.1]]

## Who is out for a walk. They go from one of these places to another, stop there and look at something: [where they stand, what they look at]
const SIGHTS := [[Vector2(-12.0, 11.2), Vector2(-12.0, 9.0)], [Vector2(-10.6, 11.2), Vector2(-11.0, 9.0)], [Vector2(-16.0, 15.2), Vector2(-16.0, 13.0)], [Vector2(17.4, 13.2), Vector2(18.0, 11.0)], [Vector2(1.2, 15.2), Vector2(1.4, 13.0)], [Vector2(3.0, 15.2), Vector2(2.6, 13.0)],
	[Vector2(-10.6, -6.8), Vector2(-14.0, -11.0)], [Vector2(15.6, -6.6), Vector2(14.0, -11.0)], [Vector2(-15.4, 3.0), Vector2(-20.0, 0.0)], [Vector2(15.4, 3.0), Vector2(20.0, 0.0)], [Vector2(12.6, 11.4), Vector2(11.0, 9.0)],
	[Vector2(-3.4, 3.6), Vector2.ZERO], [Vector2(3.8, 3.2), Vector2.ZERO], [Vector2(-4.4, -2.0), Vector2.ZERO], [Vector2(4.6, -1.8), Vector2.ZERO], [Vector2(-2.6, -12.4), Vector2(0.0, -18.0)], [Vector2(2.8, -12.0), Vector2(0.0, -18.0)],
	[Vector2(-24.0, 5.0), Vector2(-29.0, 4.0)], [Vector2(24.0, 4.4), Vector2(29.0, 4.0)], [Vector2(-9.0, 16.4), Vector2(-9.0, 24.0)], [Vector2(8.6, 16.4), Vector2(9.0, 24.0)], [Vector2(-17.0, -8.2), Vector2(-20.0, -8.0)], [Vector2(17.0, -7.0), Vector2(20.0, -8.0)], [Vector2(-14.8, 1.0), Vector2(-12.0, 0.0)], [Vector2(9.2, 1.0), Vector2(12.0, 0.0)]]
## People who stand together and talk: [place, how many]
const TALKS := [[Vector2(-7.0, -4.4), 3], [Vector2(7.6, -4.0), 2], [Vector2(-20.4, 9.0), 2], [Vector2(21.6, -3.0), 2], [Vector2(8.0, 16.0), 2], [Vector2(-6.4, 9.6), 2]]
## What they say to somebody who walks by
const SMALL_TALK := ["They let me go. Best thing that ever happened to me.", "I still wake up at six. There is no six here.", "My severance came with a view.", "Do you know if this counts as remote work?", "I used to be a vice president. Now I like bread.", "Nobody has scheduled a meeting here in years.",
	"The statue? That's the one who signed my letter.", "Try the soup. Per Diem won't say what's in it.", "I kept the stapler.", "You look employed. I'm sorry.", "Ms. Clause reads the small print for fun.", "Don't lean on the railing. Legal says so.", "Uncle Lien gave me four dollars for my watch.", "Out of office. Forever.", "I came for the exit interview and stayed.", "If the Warden calls, I'm not here."]
## Where the ravens sit: [place, how high]
const PERCH := [[Vector2(-3.0, 11.0), 0.0], [Vector2(-2.3, 11.6), 0.0], [Vector2(-3.6, 11.9), 0.0], [Vector2(16.0, 9.2), 0.0], [Vector2(16.7, 9.8), 0.0], [Vector2(-22.4, -5.0), 0.0], [Vector2(-22.9, -4.3), 0.0], [Vector2(6.8, -9.4), 0.0], [Vector2(20.6, 12.0), 0.0],
	[Vector2(-7.0, 0.7), 0.52], [Vector2(5.0, 0.6), 0.52], [Vector2(1.9, 1.9), 0.42], [Vector2(-1.8, 2.0), 0.42], [Vector2(-15.2, 3.2), 0.0], [Vector2(9.0, -2.6), 0.0]]
const FOLK := [0, 1, 5, 3, 4, 2, 0, 3, 1, 4, 5]      # who they are, in turn: assets/bodies/folk-<n>.res
const STEP := 2.0                     # metres in one round of their walk
const PACE := 1.15                    # metres a second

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
var _crowd: Array[Dictionary] = []     # {"node","at","way","look","wait","face","slow","say"}: only for the eye, every machine has its own
var _ways := AStarGrid2D.new()
var _ravens: Array[Dictionary] = []    # {"sits","up","down","home","at","v","wait","face","beat"}
var said := {}                         # {"at","text"}: what the nearest of them says, for the overlay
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
	for q: Array in QUARTERS:
		var n := _raise("town_quarter", q[0], q[1])
		n.position.y = -q[2]
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	for b: Array in Town.BLOCKS:
		_raise(b[0], b[1], (Vector2(b[2].position) + Vector2(b[2].size) * 0.5) * Defs.CELL)
	_people()
	_flock()
	for at: Vector2 in LAMPS:
		_raise("town_lamp", 0, at)
	for h: Array in HOUSES:
		_raise("town_house", h[1], h[0])
	for who: String in Town.PEOPLE:
		var p: Dictionary = Town.PEOPLE[who]
		if p.house != "":
			_raise(p.house, 0, p.house_at)
		spots.append({"id": "t_" + who, "at": Town.mid() + p.at + Vector2(0.6, 1.5), "h": 2.4, "c": Color(1.0, 0.82, 0.62), "e": 1.5, "r": 4.2, "w": 6.0})      # they are dark, and so is the floor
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
		spots.append({"id": "t%d" % spots.size(), "at": q, "h": l.at.y, "c": l.color, "e": l.energy * 0.95, "r": l.range, "w": 3.0 if kind != "town_house" else 1.0})
	for p: Dictionary in BuildModels.smoke(kind, level):
		_puffs.append([n.position + p.at, p.kind, 0.0])
	return n


func mood() -> Dictionary:
	return NIGHT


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
	_walk(delta)
	_fly(delta)
	if _rng.randf() < delta * 1.6:              # mist close to the floor
		var q: Vector2 = view.me_at + Vector2(_rng.randf_range(-18.0, 14.0), _rng.randf_range(-12.0, 9.0))
		fx.spark(Vector3(q.x, 0.35, q.y), Vector3(_rng.randf_range(0.3, 0.7), 0.02, 0.05), 6.0, 2.6, Color(0.62, 0.62, 0.70, 0.10), 1, 0.0)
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
		fx.spark(Vector3(q.x, _rng.randf_range(0.5, 3.0), q.y), Vector3(_rng.randf_range(3.0, 5.0), _rng.randf_range(-0.2, 0.3), _rng.randf_range(-0.5, 0.5)), 6.0, 0.2, Color(0.72, 0.05, 0.07, 0.95), 0, 0.0)


# ---------------------------------------------------------------- the townspeople. Nobody can bump into them or hit them

func _people() -> void:
	_ways.region = Defs.TOWN
	_ways.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_ways.update()
	_ways.fill_solid_region(Defs.TOWN, true)
	for c in Town.ground():
		_ways.set_point_solid(c, false)
	_rng.seed = 11
	for i in 12 + 5 * Settings.level():
		var s: Array = SIGHTS[(i * 7) % SIGHTS.size()]
		_crowd.append(_somebody(Town.mid() + s[0] + Vector2(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.4, 0.4)), Town.mid() + s[1], _rng.randf_range(0.5, 9.0)))
	for t: Array in TALKS:
		var turn := _rng.randf() * TAU
		for i: int in t[1]:
			_crowd.append(_somebody(Town.mid() + t[0] + Vector2.from_angle(turn + TAU * i / t[1]) * 0.85, Town.mid() + t[0], INF))


func _somebody(at: Vector2, look: Vector2, wait: float) -> Dictionary:
	var i := _crowd.size()
	var kind := "folk-%d" % [FOLK[i % FOLK.size()]]
	var n := MeshInstance3D.new()
	if Body.has(kind):
		n.material_override = view._mat("body_" + kind)
	add_child(n)
	return {"node": n, "kind": kind, "size": Vector3.ONE * _rng.randf_range(0.95, 1.06), "at": at, "way": PackedVector2Array(), "look": look, "wait": wait, "face": (look - at).angle(), "slow": 0.0, "say": i % SMALL_TALK.size(), "beat": _rng.randf() * 100.0, "talks": is_inf(wait), "turn": _rng.randf_range(0.0, 9.0)}


func _go(p: Dictionary) -> void:
	var s: Array = SIGHTS[_rng.randi() % SIGHTS.size()]
	var to: Vector2 = Town.mid() + s[0] + Vector2(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.4, 0.4))
	var way := PackedVector2Array()
	var cells := _ways.get_id_path(Vector2i((p.at / Defs.CELL).floor()), Vector2i((to / Defs.CELL).floor()))
	for i in range(1, cells.size() - 1):   # corners only, each cut by a little of its own
		if cells[i] - cells[i - 1] != cells[i + 1] - cells[i]:
			way.append((Vector2(cells[i]) + Vector2.ONE * 0.5) * Defs.CELL + Vector2(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.6, 0.6)))
	if not cells.is_empty():
		way.append(to)
		p.look = Town.mid() + s[1]
	p.way = way
	p.wait = _rng.randf_range(3.0, 11.0)


func _walk(delta: float) -> void:
	var fx: ViewFx = view.fx
	said = {}
	var best := 3.2
	for p: Dictionary in _crowd:
		var off: Vector2 = view.me_at - p.at
		var near := off.length()
		var goes: bool = not p.way.is_empty() and near > 1.5      # they stop for somebody in their way
		p.slow = move_toward(p.slow, 1.0 if goes else 0.0, delta * 3.0)
		var to: float = (p.look - p.at).angle()
		if not p.way.is_empty():
			to = (p.way[0] - p.at).angle()
			p.at = p.at.move_toward(p.way[0], PACE * p.slow * delta)
			if p.at.distance_to(p.way[0]) < 0.12:
				p.way.remove_at(0)
		else:
			p.wait -= delta
			if p.wait <= 0.0:
				_go(p)
		if near < 2.4 and p.slow < 0.5 and near > 0.05:
			to = off.angle()
		if near < best:
			best = near
			said = {"at": p.at, "text": SMALL_TALK[p.say]}
		p.face = lerp_angle(p.face, to, 1.0 - exp(-delta * 5.0))
		p.beat += delta
		p.turn -= delta
		if p.turn < -4.0:                    # those who stand together speak in turns
			p.turn = _rng.randf_range(4.0, 11.0)
		if not Body.has(p.kind):
			continue
		var clip := "walk" if p.slow > 0.15 else "talk" if (p.talks and p.turn < 0.0) or near < 2.4 else "idle"
		var n: MeshInstance3D = p.node
		var speed: float = {"walk": PACE * p.slow / STEP, "talk": 0.25, "idle": 0.19}[clip]
		p.f = fposmod(p.get("f", p.beat * 0.1) + delta * speed, 1.0)
		Body.show(n, p.kind, clip, p.f * Body.count(p.kind, clip), delta)
		n.extra_cull_margin = 1.5              # the ground is flat here, so those out of sight are not drawn
		n.transform = Body.frame(Vector3(p.at.x, 0, p.at.y), Body.yaw(p.face), p.size)
		fx.foot(p.at + Vector2(0.05, 0.02), Vector2(1.4, 0.7), 0.85)


# ---------------------------------------------------------------- the ravens. They fly up when somebody comes close, and settle somewhere else

func _flock() -> void:
	for i in PERCH.size() - 3:
		var b := {"home": i, "at": _perch(i), "v": Vector3.ZERO, "wait": _rng.randf_range(1.0, 6.0), "face": _rng.randf() * TAU, "beat": _rng.randf(), "gone": -1.0}
		for k: String in ["sits", "up", "down"]:
			var n := BuildModels.make("town_raven", ["sits", "up", "down"].find(k), GATE)
			n.scale = Vector3.ONE * 1.15
			n.visible = k == "sits"
			add_child(n)
			b[k] = n
		_ravens.append(b)


func _perch(i: int) -> Vector3:
	var p: Vector2 = Town.mid() + PERCH[i][0]
	return Vector3(p.x, PERCH[i][1], p.y)


func _fly(delta: float) -> void:
	for b: Dictionary in _ravens:
		var off := Vector2(b.at.x, b.at.z) - Vector2(view.me_at)
		b.beat += delta * 7.0
		if b.gone < 0.0:
			b.wait -= delta
			if b.wait <= 0.0:                # looks somewhere else, a small hop
				b.wait = _rng.randf_range(0.8, 5.0)
				b.face += _rng.randf_range(-1.2, 1.2)
			if off.length() < 2.7:
				b.gone = 0.0
				var away := off.normalized().rotated(_rng.randf_range(-0.6, 0.6)) * _rng.randf_range(4.0, 6.0)
				b.v = Vector3(away.x, _rng.randf_range(3.0, 4.2), away.y)
		else:
			b.gone += delta
			if b.gone < 6.0:
				b.at += b.v * delta
			else:                            # back to a free place, from above
				if b.gone - delta < 6.0:
					var free: Array = range(PERCH.size()).filter(func(i: int) -> bool: return _ravens.all(func(o: Dictionary) -> bool: return o.home != i) and _perch(i).distance_to(Vector3(view.me_at.x, 0.0, view.me_at.y)) > 6.0)
					if not free.is_empty():
						b.home = free[_rng.randi() % free.size()]
				var to: Vector3 = _perch(b.home)
				b.v = (to - b.at).limit_length(1.0) * 5.5
				b.at = b.at.move_toward(to, 5.5 * delta)
				if b.at.distance_to(to) < 0.05:
					b.gone = -1.0
			if Vector2(b.v.x, b.v.z).length() > 0.2:
				b.face = atan2(b.v.x, b.v.z)
		var pose := "sits" if b.gone < 0.0 else "up" if fposmod(b.beat, 1.0) < 0.5 else "down"
		for k: String in ["sits", "up", "down"]:
			var n: Node3D = b[k]
			n.visible = k == pose
			n.position = b.at
			n.rotation.y = b.face
