extends RefCounted
## Trucks with their lights and what they carry, crates piling up beside far buildings, crates lost on the road, and the tracks they leave.
## Reads state.trucks {id: {"cid","x","y","dir","load":{good: n},"state"}}, build.load {good: n} and state.crates [{"x","y","cid","goods"}].

const MOST := 220                      # crates drawn at once, in one go
const TYRE := 2.4                      # metres a wheel rolls in one round
const HOP := 0.55                      # seconds a crate is in the air between a truck and a pile
const REACH := 9.0                     # metres from a truck to the building it is loading at
const WHEELS := {                      # where the wheels are in each picture, as parts of its width and height: middle and half size
	"truck_side": [Vector4(0.214, 0.832, 0.104, 0.168), Vector4(0.781, 0.832, 0.104, 0.168)],
	"truck_front": [Vector4(0.530, 0.853, 0.102, 0.135), Vector4(0.916, 0.564, 0.078, 0.128)],
	"truck_back": [Vector4(0.586, 0.858, 0.105, 0.135), Vector4(0.938, 0.601, 0.074, 0.128)]}

class Truck:
	var node: MeshInstance3D
	var move: RefCounted
	var at := Vector2.INF
	var raw := Vector2.INF
	var dir := 0.0
	var dust := 0.0
	var state := ""
	var roll := 0.0                    # rounds its wheels have made
	var pace := 0.0                    # metres a second
	var lean := 0.0                    # radians its card is tilted
	var had := -1                      # goods on it a frame ago, -1 = never looked
	var due := 0                       # crates on their way to it

var _view: Node3D
var _trucks := {}
var _mm: MultiMesh
var _node: MultiMeshInstance3D
var _buf := PackedFloat32Array()
var _n := 0
var _hops: Array[Dictionary] = []      # crates in the air: {"from","to" (x, height, y),"t","truck","bid"}


func _init(view: Node3D) -> void:
	_view = view


func build() -> void:
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = _view._card
	_mm.instance_count = MOST
	_mm.visible_instance_count = 0
	_node = MultiMeshInstance3D.new()
	_node.multimesh = _mm
	_node.material_override = _view._mat("crate")
	ViewFx.wide(_node)
	_view._home.add_child(_node)
	for side: String in ["side", "front", "back"]:
		_view._mat("truck_" + side)


func clear() -> void:
	_trucks.clear()                       # the nodes go with the view's root
	_hops.clear()
	_mm = null


static func total(load: Variant) -> int:
	var n := 0
	if load is Dictionary:
		for good: String in load:
			n += int(load[good])
	return n


static func load_of(c: Dictionary) -> Dictionary:
	if c.get("load") is Dictionary:
		return c.load
	if c.get("goods") is Dictionary:
		return c.goods
	return {String(c.get("good", "")): int(c.get("n", 1))} if c.has("good") else {}


func _crate(p: Vector2, y: float, s: float) -> void:
	if _n >= MOST:
		return
	_n += 1
	var i := Art.info("crate")
	_buf.append_array(PackedFloat32Array([i.w * s, 0, 0, p.x, 0, i.h * s, 0, y - i.drop * s, 0, 0, 1, p.y]))


func step(state: Dictionary, delta: float, real: float) -> void:
	var fx: ViewFx = _view.fx
	_n = 0
	_buf = PackedFloat32Array()
	var all: Dictionary = state.get("trucks", {})
	for id: Variant in all:
		_truck(id, all[id], fx, delta, real)
	for id: Variant in _trucks.keys():
		if not all.has(id):
			_trucks[id].node.queue_free()
			_trucks.erase(id)
	_step_hops(fx, delta)
	for v: Object in _view.near_builds:
		var n := total(v.load)
		if n <= 0:
			continue
		var many := clampi(ceili(n / 8.0), 1, 9)
		var base := _pile(v)
		fx.decal(base + Vector2(-0.9, -0.1), Vector2(3.4, 1.5), Color(0, 0, 0, 0.7), 0)
		for i in many:                    # four on the ground, three on top, then two
			var row := 0 if i < 4 else (1 if i < 7 else 2)
			var col: int = i - [0, 4, 7][row]
			_crate(base + Vector2(-col * 0.74 - row * 0.37 + 0.10 * ViewTerrain.h(v.id, i), row * 0.02 + 0.08 * ViewTerrain.h(i, v.id)), row * 0.50, 0.60)
	for c: Dictionary in state.get("crates", []):
		var p := Vector2(c.x, c.y)
		if not _view._seen.grow(3.0).has_point(p):
			continue
		var mine: bool = int(c.get("cid", 0)) == _view.firm
		var cc: Color = _view.GOLD if mine else _view._color(int(c.get("cid", 1)))
		_crate(p, 0.06 + 0.06 * sin(fx.now * 2.6 + p.x), 0.8)
		_crate(p + Vector2(0.75, -0.2), 0.0, 0.62)
		fx.decal(p + Vector2(0.2, 0), Vector2(2.4, 1.3), Color(0, 0, 0, 0.7), 0)
		fx.decal(p, Vector2(4.6, 3.6), Color(cc, 0.45 if mine else 0.2), 1)
		if mine:
			fx.glow(0, Vector3(p.x + 0.2, 2.4, p.y - 0.05), 0.9, 4.8, Color(cc, 0.7), 0.0, p.x)
	_mm.visible_instance_count = _n
	if _n > 0:
		_buf.resize(MOST * 12)
		_mm.buffer = _buf


func _truck(id: Variant, d: Dictionary, fx: ViewFx, delta: float, real: float) -> void:
	var p := Vector2(d.x, d.y)
	var t: Truck = _trucks.get(id)
	if t == null:
		t = Truck.new()
		t.node = _view._stand("truck_side", _view._home)
		t.move = _view.Mover.new()
		t.dir = d.get("dir", 0.0)
		_trucks[id] = t
	if t.raw != Vector2.INF and p != t.raw:
		_view.terrain.drive(t.raw, p)
	t.raw = p
	if delta > 0.0:
		t.move.feed(p, delta)
	var was := t.at
	t.at = t.move.at if t.move.at != Vector2.INF else p
	if was == Vector2.INF or was.distance_to(t.at) > 7.0:
		was = t.at
	t.node.visible = _view._seen.grow(5.0).has_point(t.at)
	if not t.node.visible:
		return
	var before := t.dir
	t.dir = lerp_angle(t.dir, d.get("dir", t.dir), 1.0 - exp(-real * 9.0))
	var going := was.distance_to(t.at) > 0.002
	var state: String = d.get("state", "go")
	var far := was.distance_to(t.at)
	t.roll = fposmod(t.roll + far / TYRE, 1000.0)
	if state != t.state:
		if t.state == "idle" and state != "idle":
			Audio.cue("truck", t.at)
		t.state = state
	var u := Vector2.from_angle(t.dir)
	var side := "side" if absf(u.x) > 0.5 else ("front" if u.y > 0.0 else "back")
	_view._dress(t.node, "truck_" + side)
	var c: Color = _view._color(int(d.get("cid", 1)))
	t.node.position = Vector3(t.at.x, absf(sin(fx.now * 19.0)) * 0.035 if going else 0.0, t.at.y + 0.35)
	_lean(t, u, side, far, real, wrapf(t.dir - before, -PI, PI))
	t.node.set_instance_shader_parameter("i_roll", t.roll)
	t.node.set_instance_shader_parameter("i_flip", (1.0 if u.x >= 0.0 else -1.0) * (-1.0 if side == "front" else 1.0))      # the front faces down and left, the back up and right
	t.node.set_instance_shader_parameter("i_tint", Vector4(c.r, c.g, c.b, 0.16))
	t.node.set_instance_shader_parameter("i_edge", Color(c, 0.45))
	t.node.set_instance_shader_parameter("i_fx", Vector4(0, 1.2 if state != "idle" else 0.4, 0, 0.3))
	fx.decal(t.at + Vector2(0, 0.25), Vector2(4.2, 2.3) if side == "side" else Vector2(2.6, 3.0), Color(0, 0, 0, 0.8), 0)
	fx.decal(t.at + Vector2(0, 0.2), Vector2(1.9, 1.3), Color(c, 0.4), 4)
	if state != "idle":
		fx.beam(t.at + u * 1.3, t.dir, 8.5, 2.1, Color(1.0, 0.90, 0.66, 0.85))
		fx.decal(t.at - u * 1.9 + Vector2(0, 0.2), Vector2(1.8, 1.2), Color(1.0, 0.08, 0.05, 0.5), 1)
		_view._wants.append({"id": "t%s" % id, "at": t.at + u * 3.4, "h": 1.6, "c": Color(1.0, 0.9, 0.7), "e": 1.7, "r": 6.5, "w": 1.5})
	var n := total(d.get("load", {}))
	var i := Art.info("truck_" + side)
	if t.had >= 0 and n != t.had:
		_shift(id, t, n - t.had, 0.6 * i.h)
	t.had = n
	if n > 0:                             # crates in the open back
		var f: float = signf(u.x) if u.x != 0.0 else 1.0
		var bed: Vector3 = {"side": Vector3(-0.22 * f, 0.60, -0.04), "front": Vector3(-0.22 * f, 0.62, 0.03), "back": Vector3(-0.16 * f, 0.40, 0.04)}[side]
		var many := clampi(ceili(n / 10.0), 1, 3)
		for k in maxi(0, many - t.due):
			_crate(Vector2(t.at.x + bed.x * i.w + (k - (many - 1) * 0.5) * 0.52, t.at.y + 0.35 + bed.z + k * 0.004), bed.y * i.h + t.node.position.y, 0.52)
	t.dust -= delta
	if going and t.dust <= 0.0:
		t.dust = 0.09
		fx.dust(t.at - u * 1.3, 1, 0.9, Color(0.18, 0.17, 0.18, 0.32))


## It leans out of a bend, and dips its nose when it brakes
func _lean(t: Truck, u: Vector2, side: String, far: float, real: float, turned: float) -> void:
	if real <= 0.0:
		return
	var pace := far / real
	var push := clampf((pace - t.pace) / real * 0.010, -0.07, 0.07)       # speeding up lifts the nose
	t.pace = lerpf(t.pace, pace, 1.0 - exp(-real * 8.0))
	var bend := clampf(turned / real * t.pace * 0.006, -0.10, 0.10)
	var want := push * signf(u.x) if side == "side" else (bend if side == "back" else -bend)
	t.lean = lerpf(t.lean, want, 1.0 - exp(-real * 7.0))
	t.node.transform.basis = Basis(Vector3.BACK, t.lean) * Basis.from_scale(t.node.scale)


## Where a building's goods wait for a truck
static func _pile(v: Object) -> Vector2:
	return Vector2(v.mid.x + v.size.x * 0.5 - 0.45, v.front + 0.75)


## Goods went on a truck or off it: crates fly between it and the building it stands at
func _shift(id: Variant, t: Truck, much: int, high: float) -> void:
	var best: Object = null
	var near := REACH
	for v: Object in _view.near_builds:
		if v.kind != "fence" and v.kind != "field" and v.mid.distance_to(t.at) < near:
			near = v.mid.distance_to(t.at)
			best = v
	if best == null:
		return
	var place: Vector2 = _pile(best)
	var top := 0.4
	if best.kind == "camp":
		var p: Vector3 = BuildModels.store_at()
		place = best.mid + Vector2(p.x, p.z)
		top = 0.8
	elif much < 0:
		place = Vector2(best.mid.x, best.front + 0.2)
	var ground := Vector3(place.x, top, place.y)
	var bed := Vector3(t.at.x, high, t.at.y + 0.4)
	for k in clampi(ceili(absi(much) / 10.0), 1, 4):
		_hops.append({"from": bed if much < 0 else ground, "to": ground if much < 0 else bed, "t": -0.16 * k, "truck": id if much > 0 else null, "bid": best.id if much < 0 else 0})
		if much > 0:
			t.due += 1


func _step_hops(fx: ViewFx, delta: float) -> void:
	var i := 0
	while i < _hops.size():
		var h := _hops[i]
		h.t += delta
		var u: float = h.t / HOP
		if u >= 1.0:
			if h.truck != null and _trucks.has(h.truck):
				_trucks[h.truck].due = maxi(0, _trucks[h.truck].due - 1)
			elif h.truck == null:
				fx.dust(Vector2(h.to.x, h.to.z), 2, 0.7)
			_hops.remove_at(i)
			continue
		i += 1
		if u < 0.0:                       # still lying where it was
			continue
		var p: Vector3 = (h.from as Vector3).lerp(h.to, u)
		_crate(Vector2(p.x, p.z + 0.1), p.y + 4.4 * u * (1.0 - u), 0.52)
		fx.decal(Vector2(p.x, p.z), Vector2(0.9, 0.55), Color(0, 0, 0, 0.5), 0)


## Crates still flying to this building
func coming(bid: int) -> int:
	var n := 0
	for h: Dictionary in _hops:
		n += 1 if h.bid == bid else 0
	return n


## Labels: what lies waiting next to you, and what is in it
func paint(o: Control) -> void:
	if _view.inside:
		return
	var shown := 0
	for v: Object in _view.near_builds:
		if shown >= 6 or total(v.load) <= 0 or not v.mine or (_view.build_k < 0.5 and v.mid.distance_to(_view.me_at) > 11.0):
			continue
		shown += 1
		_label(o, _view.world_to_screen(Vector2(v.mid.x + v.size.x * 0.5 - 1.5, v.front + 0.7), 1.5), v.load, Color(0.92, 0.95, 1.0))
	for c: Dictionary in _view._state.get("crates", []):
		var p := Vector2(c.x, c.y)
		if int(c.get("cid", 0)) == _view.firm and p.distance_to(_view.me_at) < 16.0:
			_label(o, _view.world_to_screen(p, 1.5), load_of(c), _view.GOLD)


func _label(o: Control, p: Vector2, load: Dictionary, c: Color) -> void:
	var goods := load.keys().filter(func(g: String) -> bool: return int(load[g]) > 0)
	var x := p.x - (goods.size() - 1) * 23.0
	for g: String in goods.slice(0, 4):
		o.draw_texture_rect(Art.tex("icon_" + g), Rect2(x - 20.0, p.y - 19.0, 20, 20), false)
		o._text(Vector2(x + 11.0, p.y - 3.0), str(int(load[g])), 14, c, o.bold)
		x += 46.0
