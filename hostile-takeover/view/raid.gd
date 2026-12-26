extends RefCounted
## The ore depot as you see it (5.12): thick walls and a gate, guns (the defense tower's model in their red) and the closed building. What stands inside it (6.2: spawners,
## bells, doors, the core as the crystal reactor in red) goes into the rooms of view/halls.gd. Warning lines before a gun fires, and the marks of what was pinged.
## It reads state.bases and the "base" events. The rules are sim/raid.gd.

const Raid := preload("res://sim/raid.gd")
const RED := Color("ff4632")            # everything of theirs
const VIOLET := Color(0.72, 0.28, 1.0)
const GUN := 1.0                       # size of a gun next to a defense tower
const CORE := 0.62                      # and of the core next to a crystal reactor, which is three cells wide
const SPAWNER := 0.72                   # and of a spawner next to a nest
const LOW := 0.16                       # what is left standing of a wall that fell
const NEAR := 70.0                      # metres from which it is drawn

var _view: Node3D
var _rng := RandomNumberGenerator.new()
var _parts := {}                        # part -> {"nodes": [Node3D],"at","hp","flash","alive","top"}
var _key := ""                          # which depot the pieces belong to
var _aims: Array[Dictionary] = []       # {"part","at","to","t","life"}
var _way := {}                          # gun -> where it points
var _glow := 0.0


func _init(view: Node3D) -> void:
	_view = view
	_rng.seed = 9


func clear() -> void:                   # the pieces go with the land they stand on
	_parts.clear()
	_aims.clear()
	_way.clear()
	_key = ""


func _gone() -> void:
	for p: Dictionary in _parts.values():
		for n: Node3D in p.nodes:
			if is_instance_valid(n):
				n.queue_free()
	clear()


## Somebody in a room you can't see into: not drawn
func hides(at: Vector2) -> bool:
	return _view.hall and Raid.Halls.has(at) and not _view.halls.shows(at)


## No grass and loose stones on its yard
func take_cells(state: Dictionary, taken: Dictionary) -> void:
	var b := Raid.base(state)
	if b.is_empty():
		return
	for y in range(-1, Raid.SIZE.y + 1):
		for x in range(-1, Raid.SIZE.x + 1):
			taken[Vector2i(int(b.x) + x, int(b.y) + y)] = true


## Paved: under its walls, guns, spawners and core, and the way from the gate to the core, in their red. Once it is ours the footings of the walls stay,
## in the company's colour, so you see where the camp may stand. The rest of the yard is bare ground, or fighters stand on plain black
func pads(state: Dictionary, cells: Dictionary) -> void:
	var b := Raid.base(state)
	if b.is_empty():
		return
	var col: Color = Color("6b2a22") if b.held == "them" else _view._color(_view.firm)
	var floors: Array[Rect2i] = []
	for i in Raid.PARTS.size():
		if not Raid.inner(i) and (b.held == "them" or Raid.kind(i) in ["wall", "gate", "steel"]):
			floors.append(Raid.cells(b, i))
	if b.held == "them":
		var way := Raid.cells(b, 14)      # the way from the gate to the building
		floors.append(way.merge(Raid.cells(b, Raid.FRONT)))
	for r: Rect2i in floors:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var c := Vector2i(x, y)
				if not cells.has(c) and not _view.world.blocked(x, y):
					cells[c] = col


func pads_key(state: Dictionary) -> int:
	var b := Raid.base(state)
	return 0 if b.is_empty() else (500009 if b.held == "them" else 900007)


func step(state: Dictionary, delta: float) -> void:
	var b := Raid.base(state)
	var mid := Raid.middle(state)
	_step_storm(b, mid)
	if b.get("held", "") != "them" or _view.inside and not _view.hall or not _view.inside and mid.distance_to(_view.me_at) > NEAR:
		if not _parts.is_empty():
			_gone()
		return
	var key := "%d,%d,%s" % [b.x, b.y, _view.hall]
	if key != _key:
		_gone()
		_key = key
		for i in Raid.PARTS.size():
			if Raid.inner(i) == _view.hall:      # one side at a time: nobody sees both
				_stand(b, i)
	var fx: ViewFx = _view.fx
	var beat := 0.5 + 0.5 * sin(fx.now * 2.4)
	for i: int in _parts:
		var p: Dictionary = _parts[i]
		var kind := Raid.kind(i)
		var hp := float(b.hp[i])
		if hp > 0.0 and not p.alive:           # a repair crew has put it back up
			for n: Node3D in p.nodes:
				n.queue_free()
			_stand(b, i)
			p = _parts[i]
		if hp < p.hp - 0.5:
			p.flash = 1.0
		p.flash = maxf(0.0, p.flash - delta * 5.0)
		if p.alive and hp <= 0.0:
			_fall(p, kind, i, b)
		p.alive = hp > 0.0
		p.hp = hp
		if kind == "steel":
			continue
		var seen: bool = not _view.hall or _view.halls.shows(p.at)      # what stands in a dark room is out of sight and gives no light
		if _view.hall:
			for n: Node3D in p.nodes:
				n.visible = seen
		var hurt := 1.0 - hp / float(Raid.HP[kind])
		var at: Vector2 = p.at
		for n: Node3D in p.nodes:
			if kind == "spawner":
				n.set_instance_shader_parameter("i_fx", Vector4(p.flash, 0.8 + 0.5 * beat if p.alive else 0.0, 0.0, 0.2))
				n.set_instance_shader_parameter("i_edge", Color(1.0, 0.3, 0.45, 0.5 if p.alive else 0.0))
			elif kind == "bell":
				n.get_node("bell").rotation.z = _view.halls.swinging(i, delta / p.nodes.size())
			else:
				BuildModels.set_state(n, p.alive, hurt, p.flash * 0.7)
				if p.alive:
					if kind == "gun":
						BuildModels.aim(n, float(_way.get(i, PI * 0.5)))
					BuildModels.step(n, fx.now)
		if kind == "vault" and not p.alive and p.sink < 1.0:
			p.sink = minf(1.0, p.sink + delta * 0.7)
			for n: Node3D in p.nodes:
				n.position.y = -2.4 * smoothstep(0.0, 1.0, p.sink)
		if not seen:
			continue
		match kind:
			"bell":
				var rung: bool = b.order.find(i - Raid.BELL) < int(b.rung)
				var c := Color(0.45, 1.0, 0.6) if rung else Color(1.0, 0.8, 0.45)
				fx.decal(at + Vector2(0, 0.6), Vector2(5, 4), Color(c, 0.3 if rung else 0.14 + 0.08 * beat), 5, at.x)
				_view._wants.append({"id": "bl%d" % i, "at": at + Vector2(0, 1.2), "h": 2.0, "c": c, "e": 2.2 if rung else 1.2, "r": 6.0, "w": 2.4})
			"blast":
				if p.alive:                # the door only shells break
					_view._wants.append({"id": "bfront", "at": at + Raid.out_way(b) * 1.4, "h": 1.6, "c": Color(1.0, 0.7, 0.3), "e": 1.4 + 1.0 * beat, "r": 7.0, "w": 1.8})
			"vault":
				if p.alive:
					_view._wants.append({"id": "bvault", "at": at + Vector2(0, 1.4), "h": 1.6, "c": RED, "e": 1.2 + 1.0 * beat, "r": 7.0, "w": 1.8})
			"crate":
				if p.alive:
					_view._wants.append({"id": "bbox", "at": at + Vector2(0, 1.0), "h": 1.6, "c": Color(1.0, 0.8, 0.45), "e": 1.0, "r": 5.0, "w": 1.2})
			"spawner":
				fx.decal(at + Vector2(0, 0.4), Vector2(4.6, 3.2), Color(0, 0, 0, 0.85), 0)
				if p.alive:
					fx.decal(at + Vector2(0, 0.7), Vector2(6, 4.6), Color(0.6, 0.15, 1.0, 0.14 + 0.08 * beat), 5, at.x)
					_view._wants.append({"id": "bs%d" % i, "at": at + Vector2(0, 1.2), "h": 1.6, "c": VIOLET, "e": 0.8 + 0.7 * beat, "r": 7.0, "w": 1.6})
			"core":
				fx.decal(at + Vector2(0, 0.3), Vector2(6.4, 4.8), Color(0, 0, 0, 0.85), 0)
				if p.alive:
					fx.decal(at + Vector2(0, 0.8), Vector2(9, 7), Color(RED, 0.2 + 0.12 * beat), 5, at.x)
					fx.mark(at, 3.4, 0.0, 0.07, {"shape": 17, "r": 2.9, "width": 0.24, "p": clampf(1.0 - hurt, 0.0, 1.0), "col": RED.lerp(Color(1.0, 0.75, 0.4), beat * 0.4)})
					_view._wants.append({"id": "bcore", "at": at + Vector2(0, 1.6), "h": 3.0, "c": RED, "e": 1.8 + 1.4 * beat, "r": 12.0, "w": 2.6})
			"gun", "wall", "gate", "door":
				if hurt > 0.4 and p.alive and _rng.randf() < delta * 3.0:
					fx.spark(Vector3(at.x + _rng.randf_range(-0.6, 0.6), 1.6, at.y + 0.5), Vector3(0.3, 1.5, 0), 1.9, 1.0, Color(0.04, 0.04, 0.05, 0.6), 1, -0.2)
				if kind == "gun" and p.alive:
					_view._wants.append({"id": "bg%d" % i, "at": at + Vector2(0, 0.9), "h": 2.4, "c": RED, "e": 0.8, "r": 5.0, "w": 1.0})
	_step_aims(delta)
	_step_ward(b)
	for m: Variant in b.get("marks", []):      # what was pinged: a ring in that player's colour that closes in, for as long as it is asked for
		if m is Dictionary and m.get("at") is Vector2 and _view.here_too(m.at):
			var col := _color(int(m.get("pid", 0)))
			var u := fmod(fx.now * 0.8, 1.0)
			fx.mark(m.at, 3.6, 0.0, 0.08, {"shape": 17, "r": 2.4, "width": 0.22, "p": 1.0, "col": col})
			fx.mark(m.at, 3.6, 0.0, 0.08, {"shape": 17, "r": 2.4 * (1.0 - 0.6 * u), "width": 0.12, "p": 1.0, "col": col.lightened(0.3), "fade": 1.0 - u})


## The armour of the ballroom's boss: a shell of light that wears off, until a cannon shell breaks it
func _step_ward(b: Dictionary) -> void:
	var f := Raid.boss_of(_view._state)
	if not f.has("ward"):
		return
	var fx: ViewFx = _view.fx
	var at := Vector2(f.x, f.y)
	var k := clampf((float(b.get("ward", 0.0)) - float(_view._state.get("t", 0.0))) / Raid.WARD, 0.0, 1.0)
	var col := Color(1.0, 0.72, 0.3)
	var beat := 0.5 + 0.5 * sin(fx.now * 5.0)
	fx.mark(at, 4.0, 0.0, 0.08, {"shape": 17, "r": 3.3, "width": 0.34, "p": k, "col": col})
	fx.mark(at, 4.0, 0.0, 0.08, {"shape": 17, "r": 2.6 + 0.2 * beat, "width": 0.16, "p": 1.0, "col": col.lightened(0.4)})
	_view._wants.append({"id": "bward", "at": at + Vector2(0, 1.4), "h": 3.0, "c": col, "e": 3.0 + 1.5 * beat, "r": 9.0, "w": 6.0})
	for i in 2:
		var a := _rng.randf() * TAU
		fx.spark(Vector3(at.x + cos(a) * 2.0, _rng.randf_range(0.3, 3.4), at.y + sin(a) * 1.4), Vector3(0, 1.2, 0), 0.5, 0.35, col, 2)


## The counterattack: the yard to hold, as a ring that empties.
func _step_storm(b: Dictionary, mid: Vector2) -> void:
	var w: Dictionary = b.get("storm", {})
	if not w.get("on", false) or _view.inside or mid.distance_to(_view.me_at) > NEAR:
		return
	var k := clampf(float(w.get("hold", 1.0)), 0.0, 1.0)
	_view.fx.mark(mid, 9.0, 0.0, 0.07, {"shape": 17, "r": 8.4, "width": 0.16, "p": k, "col": RED if b.get("shut", false) else RED.lerp(Color(0.8, 0.6, 0.3), k), "fade": 0.6})


## Tar and smoke of the company's shells.
func cloud(at: Vector2, z: Dictionary) -> void:
	var fx: ViewFx = _view.fx
	var r := float(z.r)
	var on := clampf(float(z.left) * 1.5, 0.0, 1.0)
	if z.kind == "tar":
		fx.decal(at, Vector2.ONE * r * 2.3, Color(0.015, 0.01, 0.02, 0.92 * on), 0)
		fx.mark(at, r + 0.3, 0.0, 0.07, {"shape": 4, "r": r, "col": Color(0.85, 0.55, 0.2), "p": 1.0, "fade": on * 0.6})
		if _rng.randf() < 0.3:
			var p: Vector2 = at + Vector2.from_angle(_rng.randf() * TAU) * r * sqrt(_rng.randf())
			fx.spark(Vector3(p.x, 0.1, p.y), Vector3(0, 0.6, 0), 0.6, 0.35, Color(0.05, 0.04, 0.05, 0.9), 1)
		return
	fx.mark(at, r + 0.3, 0.0, 0.07, {"shape": 4, "r": r, "col": Color(0.75, 0.8, 0.88), "p": 1.0, "fade": on * 0.6})
	for i in 2:
		var p: Vector2 = at + Vector2.from_angle(_rng.randf() * TAU) * r * sqrt(_rng.randf())
		fx.spark(Vector3(p.x, 0.5, p.y), Vector3(_rng.randf_range(-0.3, 0.3), 0.5, 0), 1.4, 2.0, Color(0.62, 0.65, 0.7, 0.3 * on), 1, -0.1)


func _color(pid: int) -> Color:
	var p: Variant = _view._state.get("players", {}).get(pid)
	return Defs.COLORS[posmod(int(p.get("color", 0)), Defs.COLORS.size())] if p is Dictionary else Color.WHITE


func _model(kind: String, at: Vector2, size := 1.0, level := 0) -> Node3D:
	var n := BuildModels.make(kind, level, RED)
	(_view.halls if _view.hall else _view._home).add_child(n)
	n.position = Vector3(at.x, 0, at.y)
	n.scale = Vector3.ONE * size
	return n


## One model in many places, for what never changes. The renderer has room for some 250 models that each have settings of their own, and this counts as one.
func _many(kind: String, level: int, places: Array) -> Node3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = BuildModels.mesh(kind, level)
	mm.instance_count = places.size()
	for k in places.size():
		mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, Vector3(places[k].x, 0, places[k].y)))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	n.extra_cull_margin = 6.0             # the shader lifts it onto the land
	n.set_instance_shader_parameter("i_color", RED)
	_view._home.add_child(n)
	return n


func _stand(b: Dictionary, i: int) -> void:
	var kind := Raid.kind(i)
	if float(b.hp[i]) < 0.0:
		return
	var at := Raid.at_of(b, i)
	var alive := float(b.hp[i]) > 0.0
	var nodes: Array[Node3D] = []
	match kind:
		"steel":                           # the building: walls round it, a roof over it
			var r := Raid.cells(b, i)
			var g := Rect2i(Vector2i(b.x, b.y), Raid.SIZE)
			var tiles := {}                # [model, level] -> [Vector2]
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					if _view.world.blocked(x, y):
						continue
					var rim: bool = x == g.position.x or x == g.end.x - 1 or y == (g.end.y - 1 if b.get("flip", false) else g.position.y)
					var top := 1 if (x + y * 2) % 5 == 1 else 2 if (x * 2 + y) % 7 == 3 else 0
					tiles.get_or_add(["rampart" if rim else "base_roof" if r.size.y > 1 else "base_steel", 0 if rim or r.size.y == 1 else top], []).append((Vector2(x, y) + Vector2.ONE * 0.5) * Defs.CELL)
			for k: Array in tiles:
				nodes.append(_many(k[0], k[1], tiles[k]))
		"wall":
			var r := Raid.cells(b, i)
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					if not _view.world.blocked(x, y):
						nodes.append(_model("rampart", (Vector2(x, y) + Vector2.ONE * 0.5) * Defs.CELL))
		"gate": nodes.append(_model("rampart_gate", at))
		"door":
			nodes.append(_model("base_door", at, 1.0, 1 if Raid.cells(b, i).size.y > 1 else 0))
			nodes[0].scale.y = 1.7
		"vault":
			nodes.append(_model("base_vault", at))
			nodes[0].scale = Vector3(2.0, 1.9, 1.0)
		"blast": nodes.append(_model("base_vault", at))
		"bell":
			nodes.append(_view.halls.bell(at))
			_view.halls.add_child(nodes[0])
		"crate": nodes.append(_model("base_box", at))
		"gun": nodes.append(_model("tower", at, GUN))
		"core": nodes.append(_model("reactor", at, CORE))
		"spawner":
			var n: MeshInstance3D = _view._stand("nest", _view.halls if _view.hall else _view._home)
			n.scale *= SPAWNER
			n.position = Vector3(at.x, 0, at.y + 0.6)
			nodes.append(n)
	_parts[i] = {"nodes": nodes, "at": at, "hp": float(b.hp[i]), "flash": 0.0, "alive": alive, "sink": 0.0}
	if not alive:
		_lie(_parts[i], kind)


## What is left of it lies low
func _lie(p: Dictionary, kind: String) -> void:
	if kind in ["vault", "bell"]:         # that one goes down into the floor, see step
		return
	for n: Node3D in p.nodes:
		if kind == "spawner":
			_view._dress(n, "nest_dead")
			n.scale *= SPAWNER
		else:
			n.scale.y = LOW * (1.0 if kind != "gun" else 1.6)
			n.rotation.y = _rng.randf_range(-0.12, 0.12)


func _fall(p: Dictionary, kind: String, i: int, b: Dictionary) -> void:
	_lie(p, kind)
	var fx: ViewFx = _view.fx
	var r := Raid.rect(b, i)
	for k in maxi(1, int(maxf(r.size.x, r.size.y) / Defs.CELL)):
		var at := r.position + Vector2(_rng.randf(), _rng.randf()) * r.size
		fx.dust(at, 14, 2.4)
		fx.burst(at, 1.0, 16, 7.0, 1.0, 0.28, Color(0.24, 0.23, 0.24), 0, 15.0)
		fx.burst(at, 1.0, 10, 8.0, 0.6, 0.16, Color(1.0, 0.6, 0.25), 2)
	fx.ring(p.at, 5.0, 0.6, VIOLET if kind == "spawner" else Color(1.0, 0.6, 0.3))
	_view.flash(p.at, 1.8, VIOLET if kind == "spawner" else Color(1.0, 0.6, 0.3), 7.0, 12.0, 0.4)
	_view.shake(0.6 * clampf(1.0 - p.at.distance_to(_view.me_at) / 30.0, 0.0, 1.0))


## A gun has picked a spot: a line that fills until it fires
func _step_aims(delta: float) -> void:
	var fx: ViewFx = _view.fx
	for k in range(_aims.size() - 1, -1, -1):
		var a := _aims[k]
		a.t += delta
		if a.t >= a.life or not _parts.has(a.part) or not _parts[a.part].alive:
			_aims.remove_at(k)
			continue
		var u: float = a.t / a.life
		var far: float = maxf(4.0, a.at.distance_to(a.to) + 2.0)
		fx.mark(a.at, far + 0.6, a.at.angle_to_point(a.to), 0.09, {"shape": 2, "r": far, "width": 0.9, "p": u, "col": RED, "fade": 0.5 + 0.5 * u})
		fx.mark(a.to, 2.0, 0.0, 0.09, {"shape": 14, "r": 1.3, "p": u, "col": RED})


func event(e: Dictionary) -> void:
	if e.get("kind", "") != "base" or not e.get("at") is Vector2:
		return
	var at: Vector2 = e.at
	var i := int(e.get("part", -1))
	if not _view.here_too(at):
		return
	var fx: ViewFx = _view.fx
	match e.get("what", ""):
		"aim":
			if e.get("to") is Vector2:
				_aims.append({"part": i, "at": at, "to": e.to, "t": 0.0, "life": maxf(0.2, float(e.get("t", 1.0)))})
				_way[i] = at.angle_to_point(e.to)
		"shot":
			var d := at.direction_to(e.get("to", at + Vector2.DOWN))
			fx.spark(Vector3(at.x + d.x, 2.2, at.y + d.y), Vector3.ZERO, 0.16, 2.6, Color(1.0, 0.7, 0.4), 3)
			fx.burst(at + d, 2.0, 8, 6.0, 0.3, 0.12, Color(1.0, 0.6, 0.3), 2, 4.0, d)
			_view.flash(at, 2.0, Color(1.0, 0.55, 0.3), 5.0, 9.0, 0.15)
		"send", "wave", "mend", "storm":
			fx.ring(at, 3.0, 0.5, VIOLET)
			fx.burst(at, 0.8, 14, 4.0, 0.8, 0.13, Color(0.7, 0.3, 1.0), 0, 6.0)
			_view.flash(at, 1.2, VIOLET, 4.0, 8.0, 0.4)
		"hit":
			var how := String(e.get("how", "melee"))
			if Settings.v("numbers") and (how == "shell" or int(e.get("pid", 0)) == _view.me):
				_view.overlay.number(at, 2.6, str(maxi(1, roundi(float(e.get("n", 0.0))))), Color(1.0, 0.75, 0.4), 18, 0.7)
			if int(e.get("pid", 0)) == _view.me and how in ["melee", "heavy"]:
				_view.hitstop(0.03)
				fx.burst(at.lerp(_view.me_at, 0.4), 1.2, 6, 6.0, 0.4, 0.1, Color(1.0, 0.75, 0.4), 2)
		"shrug":
			fx.ring(at, 4.5, 0.6, Color(0.7, 0.75, 0.85))
			_view.overlay.number(at, 3.4, "NO EFFECT", Color(0.8, 0.85, 0.95), 20, 1.2)
		"broken":
			if e.get("of", "") != "wall":
				_view.overlay.number(at, 3.4, {"gate": "GATE OPEN", "vault": "THE BALLROOM IS OPEN", "blast": "THE WAY IN IS OPEN", "crate": "STRONGBOX OPEN", "gun": "GUN DESTROYED", "spawner": "SPAWNER DESTROYED"}.get(e.get("of", ""), ""), Color(1.0, 0.8, 0.45), 22, 1.6)
		"room":
			_view.overlay.number(at, 3.0, String(e.get("name", "")).to_upper(), Color(1.0, 0.86, 0.6), 26, 2.2)
		"clue":
			fx.ring(at + Vector2(0, 1.0), 4.0, 0.6, Color(1.0, 0.86, 0.55))
			_view.flash(at + Vector2(0, 1.0), 2.0, Color(1.0, 0.86, 0.55), 5.0, 8.0, 0.5)
			Audio.cue("lock")
		"ring":
			_view.halls.swing(i)
			var c := Color(0.45, 1.0, 0.6) if e.get("right", false) else RED
			fx.ring(at, 5.0, 0.7, c)
			fx.ring(at, 8.0, 1.0, c)
			_view.flash(at, 2.0, c, 6.0, 9.0, 0.5)
			_view.overlay.number(at, 3.8, "RIGHT" if e.get("right", false) else "WRONG BELL", c, 24, 1.4)
			Audio.cue("gate" if e.get("right", false) else "blocked", at)
		"ward":
			fx.ring(at, 7.0, 0.8, Color(1.0, 0.72, 0.3))
			_view.overlay.number(at, 4.6, "ARMORED: CALL THE CANNON", Color(1.0, 0.8, 0.4), 26, 3.0)
			_view.shake(0.6)
		"unward":
			fx.ring(at, 9.0, 0.8, Color(1.0, 0.85, 0.5))
			fx.burst(at, 1.6, 50, 11.0, 1.0, 0.22, Color(1.0, 0.75, 0.35), 0, 11.0)
			if e.get("shelled", false):    # and the glass of the roof with it
				fx.burst(at, 6.0, 70, 9.0, 1.4, 0.16, Color(0.75, 0.9, 1.0), 2, 9.0)
				_view.overlay.number(at, 4.6, "ARMOR BROKEN", Color(1.0, 0.9, 0.6), 28, 2.0)
				_view.shake(1.0)
		"beaten":
			fx.ring(at, 9.0, 1.0, RED)
		"mended":
			fx.dust(at, 14, 2.4)
			fx.ring(at, 3.5, 0.6, RED)
			_view.overlay.number(at, 3.0, "REBUILT", Color(1.0, 0.6, 0.5), 20, 1.4)
		"won":
			for k in 4:
				fx.ring(at, 7.0 + k * 6.0, 0.8 + k * 0.45, Color(1.0, 0.85, 0.5))
			for k in 6:
				var q := at + Vector2.from_angle(TAU * k / 6.0) * 7.0
				fx.dust(q, 16, 3.0)
				fx.burst(q, 1.0, 26, 9.0, 1.2, 0.24, Color(1.0, 0.7, 0.3), 5, 11.0)
			_view.flash(at, 5.0, Color(1.0, 0.75, 0.4), 16.0, 26.0, 1.2)
			_view.shake(1.0 * clampf(1.0 - at.distance_to(_view.me_at) / 50.0, 0.0, 1.0))


# ---------------------------------------------------------------- flat over the world

func paint(o: Control) -> void:
	var b := Raid.base(_view._state)
	if _view.hall:
		_view.halls.paint(o, b)
	if b.get("held", "") != "them" or _view.inside and not _view.hall or _parts.is_empty():
		return
	if not _view.hall:
		if Raid.alive(b, Raid.FRONT) and Raid.at_of(b, Raid.FRONT).distance_to(_view.me_at) < 24.0:
			o._text(_view.world_to_screen(Raid.at_of(b, Raid.FRONT), 3.0), "ONLY SHELLS BREAK THIS", 15, Color(1.0, 0.78, 0.45))
	else:
		if Raid.alive(b, Raid.CRATE) and _view.halls.shows(Raid.at_of(b, Raid.CRATE)):
			o._text(_view.world_to_screen(Raid.at_of(b, Raid.CRATE), 2.6), "STRONGBOX", 15, Color(1.0, 0.82, 0.5))
		if Raid.alive(b, Raid.VAULT) and _view.halls.shows(Raid.at_of(b, Raid.VAULT)):
			o._text(_view.world_to_screen(Raid.at_of(b, Raid.VAULT), 3.4), "LOCKED: RING THE BELLS IN ORDER", 15, Color(1.0, 0.5, 0.4))
		var core := Raid.at_of(b, Raid.CORE)
		if _view.halls.shows(core) and b.get("boss", "") == "dead":
			o._text(_view.world_to_screen(core, 1.4), "CORE %d%%" % ceili(float(b.hp[Raid.CORE]) / Raid.HP.core * 100.0), 16, Color(1.0, 0.72, 0.6))
	for f: Dictionary in _view._state.get("foes", {}).values():
		if Sim.Mend.works(f):
			o._text(_view.world_to_screen(Vector2(f.x, f.y), 2.2), "REPAIR CREW", 14, Color(1.0, 0.8, 0.45))
			break                         # one label for the two of them
	for m: Variant in b.get("marks", []):
		if m is Dictionary and m.get("at") is Vector2 and _view.here_too(m.at):
			var i := int(m.get("i", -1))
			o._text(_view.world_to_screen(m.at, 0.0) + Vector2(0, 26), "FIRE HERE" if i < 0 else "FIRE AT THE %s" % Raid.kind(i).to_upper(), 14, _color(int(m.get("pid", 0))).lightened(0.35))
