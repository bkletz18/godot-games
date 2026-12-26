class_name ViewRift
extends Node3D
## The Rift: a plate of broken glass hanging over a storm, somewhere below the land. Everything is made once in build(); a new depth only
## moves cards around, swaps one small picture and recolours (lay()), which takes a few milliseconds.
## Metres are the same as everywhere. The land is hidden while you are in here, and this is hidden while you are at home.

const MARGIN := 8                      # cells of nothing drawn around it
const SKY := 0
const GROUND := 1
const ROCK := 2
const PER := 2                         # points a cell in the plan
## One look per depth, round and round. No reds, oranges or golds on the ground: those belong to warnings. The green of the first one is dull, because bright teal is you.
const LOOKS := [
	{"glow": Color("3f9a5c"), "deep": Color("020a12"), "storm": Color("0d4a5e"), "light": Color("a9d8ea"), "air": Color("4f7f92"), "rock": Color("c8e6ea")},
	{"glow": Color("5b9dff"), "deep": Color("03061a"), "storm": Color("1d2f8c"), "light": Color("a8bcff"), "air": Color("5566a4"), "rock": Color("c4d0ff")},
	{"glow": Color("b06bff"), "deep": Color("0a0318"), "storm": Color("4a1a8a"), "light": Color("cbb0ff"), "air": Color("70559c"), "rock": Color("dcc8ff")},
	{"glow": Color("9dff6a"), "deep": Color("030d06"), "storm": Color("1c5a24"), "light": Color("c6eab4"), "air": Color("5b8660"), "rock": Color("d4eac8")},
	{"glow": Color("ff6fd0"), "deep": Color("12020e"), "storm": Color("741a56"), "light": Color("f2b6dc"), "air": Color("8f5580"), "rock": Color("f4cce4")},
	{"glow": Color("d9f4ff"), "deep": Color("070a0e"), "storm": Color("4c6272"), "light": Color("e6f2fa"), "air": Color("7e929e"), "rock": Color("f0f6fa")},
	{"glow": Color("8fe8ff"), "deep": Color("140206"), "storm": Color("7a1420"), "light": Color("f0b4b0"), "air": Color("8c5458"), "rock": Color("ecc4c0")}]
const RISE := 0.9                      # seconds a gate takes to grow out of the ground

var view: Node3D
var look: Dictionary = LOOKS[0]
var depth := 0
var key := ""
var last_ms := 0.0                     # what the last lay() took
var spots: Array[Dictionary] = []      # lights, for the view
var still: Array = []                  # decals, for the view
var _floor := ShaderMaterial.new()
var _plan_tex: ImageTexture
var _groups := {}                      # art name -> [multimesh, info, material]
var _gates := {}                       # "door" "home" "deeper" -> {"node","at","up"}
var _chests: Array[Dictionary] = []    # {"node","t","open","at"}: state.rift.chests
var _phase := ""
var _kind := PackedByteArray()         # what each cell of the plan is
var _power := 0.0
var _rng := RandomNumberGenerator.new()


## Where the choice is made, in metres: the two gates and the chest between them
static func places() -> Dictionary:
	var mid := (Vector2(Defs.RIFT.position) + Vector2(Defs.RIFT.size) * 0.5) * Defs.CELL
	return {"home": mid + Vector2(-6.0, -0.8), "deeper": mid + Vector2(6.0, -0.8), "chest": mid, "mid": mid, "door": World.rift_door() + Vector2(-4.6, -1.6)}


func build(v: Node3D, noise: ImageTexture) -> void:
	view = v
	var r := Rect2(Vector2(Defs.RIFT.position - Vector2i.ONE * MARGIN), Vector2(Defs.RIFT.size + Vector2i.ONE * MARGIN * 2))
	_floor.shader = preload("rift.gdshader")
	_floor.set_shader_parameter("ground_tex", Art.tex("ground_rock"))      # the same stone as up in the lands
	for h: Array in [["ground_h", "rock_h"], ["plate_h", "plate_h"]]:
		_floor.set_shader_parameter(h[0], v.terrain.ground.get_shader_parameter(h[1]))
	_floor.set_shader_parameter("noise_tex", noise)
	_floor.set_shader_parameter("area", Vector4(r.position.x, r.position.y, r.size.x, r.size.y) * Defs.CELL)
	_floor.set_shader_parameter("mid", places().mid)
	var im := Image.create_empty(int(r.size.x) * PER, int(r.size.y) * PER, false, Image.FORMAT_RGB8)
	_plan_tex = ImageTexture.create_from_image(im)
	_floor.set_shader_parameter("plan", _plan_tex)
	var plane := PlaneMesh.new()
	plane.size = (r.size + Vector2(50, 50)) * Defs.CELL
	var f := MeshInstance3D.new()
	f.mesh = plane
	f.material_override = _floor
	f.position = Vector3(r.get_center().x * Defs.CELL, 0, r.get_center().y * Defs.CELL)
	add_child(f)
	for id: String in ["rift_stone_0", "rift_stone_1", "rift_stone_2", "rift_crystal", "~rift_rock_0", "~rift_rock_1", "~rift_rock_2", "~rift_crystal"]:      # ~ = these float
		var what := id.trim_prefix("~")
		var m: ShaderMaterial = WorldView.Relic.material(what, noise)
		if id.begins_with("~"):
			m.set_shader_parameter("bob", 0.35)
			m.set_shader_parameter("tall", false)
		view._mats["r:" + id] = m
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true               # the simple renderer paints a mesh with colours black without this
		mm.mesh = WorldView.Relic.shape(what)
		mm.instance_count = 260
		mm.visible_instance_count = 0
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = m
		ViewFx.wide(n)
		add_child(n)
		if id.begins_with("~"):
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # there is nothing below them
		_groups[id] = [mm, m]
	var at := places()
	for id: String in ["door", "home", "deeper"]:
		var n: MeshInstance3D = view._stand("gate_" + id, self)
		_gates[id] = {"node": n, "at": at[id], "up": 1.0 if id == "door" else 0.0}
		n.position = Vector3(at[id].x, 0, at[id].y)
	visible = false


func _h(c: Vector2i, n: int) -> float:
	return ViewTerrain.h(c.x, c.y, n + depth * 7)


## Reads the rocks from the world and dresses the place for this depth.
func lay(world: Object, state: Dictionary) -> void:
	var t0 := Time.get_ticks_usec()
	key = world.rift_key
	depth = int(state.get("rift", {}).get("depth", 1))
	look = LOOKS[(maxi(depth, 1) - 1) % LOOKS.size()]
	_rng.seed = hash(key)
	var o := Defs.RIFT.position - Vector2i.ONE * MARGIN
	var size := Defs.RIFT.size + Vector2i.ONE * MARGIN * 2
	# rock that reaches the border is empty sky; rock with ground all round is a rock
	var wide := size.x
	_kind.resize(wide * size.y)
	_kind.fill(ROCK)
	for y in Defs.RIFT.size.y:
		for x in Defs.RIFT.size.x:
			if not world.blocked(Defs.RIFT.position.x + x, Defs.RIFT.position.y + y):
				_kind[(y + MARGIN) * wide + x + MARGIN] = GROUND
	var todo := PackedInt32Array([0])          # the margin is all rock, so one corner reaches the whole border
	_kind[0] = SKY
	while not todo.is_empty():
		var i := todo[todo.size() - 1]
		todo.resize(todo.size() - 1)
		var x := i % wide
		if x > 0 and _kind[i - 1] == ROCK:
			_kind[i - 1] = SKY
			todo.append(i - 1)
		if x < wide - 1 and _kind[i + 1] == ROCK:
			_kind[i + 1] = SKY
			todo.append(i + 1)
		if i >= wide and _kind[i - wide] == ROCK:
			_kind[i - wide] = SKY
			todo.append(i - wide)
		if i + wide < _kind.size() and _kind[i + wide] == ROCK:
			_kind[i + wide] = SKY
			todo.append(i + wide)
	var raw := PackedByteArray()
	raw.resize(_kind.size() * 3)
	for i in _kind.size():
		raw[i * 3] = 0 if _kind[i] == SKY else 255
		raw[i * 3 + 2] = 255 if _kind[i] == ROCK else 0
	var rough := Image.create_from_data(wide, size.y, false, Image.FORMAT_RGB8, raw)
	rough.resize(size.x * PER, size.y * PER, Image.INTERPOLATE_BILINEAR)
	var data := rough.get_data()
	var w := size.x * PER
	for x in w:                            # how far below the last solid ground each point lies on the screen
		var far := 8.0
		for y in size.y * PER:
			var i := (y * w + x) * 3
			far = 0.0 if data[i] > 44 else minf(8.0, far + Defs.CELL / PER)
			data[i + 1] = int(far / 8.0 * 255.0)
	_plan_tex.update(Image.create_from_data(w, size.y * PER, false, Image.FORMAT_RGB8, data))
	_dress(o, size)
	for id: String in ["glow", "deep", "storm"]:
		_floor.set_shader_parameter(id, look[id])
	_floor.set_shader_parameter("plate", look.rock)
	for id: String in _gates:
		var c := _gate_color(id)
		view._mats["gate_" + id].set_shader_parameter("violet", Vector4(c.r, c.g, c.b, 1.0))
	view.tells.leave()
	for c in _chests:
		c.node.queue_free()
	_chests.clear()
	_phase = ""
	_power = 0.0
	last_ms = (Time.get_ticks_usec() - t0) / 1000.0


func _dress(o: Vector2i, size: Vector2i) -> void:
	var put := {}
	for id: String in _groups:
		put[id] = []
	spots = [{"id": "r_mid", "at": places().mid + Vector2(0, 2), "h": 8.0, "c": look.light, "e": 2.4, "r": 21.0, "w": 2.0}]
	still = []
	for y in size.y:
		for x in size.x:
			var c := o + Vector2i(x, y)
			var p := (Vector2(c) + Vector2(0.5, 0.5)) * Defs.CELL
			var rnd: float = _h(c, 1)
			var what := _kind[y * size.x + x]
			if what != SKY:
				if what == ROCK:      # a rock standing in the arena
					if rnd < 0.24:
						put["rift_crystal"].append([p + Vector2(0, 0.7), 1.1 + 0.4 * _h(c, 2)])
						_light(p, "k%d_%d" % [x, y])
					else:
						put["rift_stone_%d" % int(_h(c, 3) * 2.99)].append([p + Vector2(_h(c, 4) - 0.5, 0.8), 1.15 + 0.45 * _h(c, 2)])
						put["rift_stone_%d" % int(_h(c, 5) * 2.99)].append([p + Vector2((_h(c, 6) - 0.5) * 1.6, -0.3), 0.8 + 0.3 * _h(c, 7)])
					still.append([p + Vector2(0, 0.5), Vector2(4.2, 3.2), Color(0, 0, 0, 0.85), 0.0, 0.0])
				elif rnd < 0.035:
					put["rift_stone_0"].append([p, 0.35 + 0.2 * _h(c, 2)])
				continue
			var way := Vector2.ZERO                # towards the ground, for teeth along the broken edge
			if x > 0 and y > 0 and x < size.x - 1 and y < size.y - 1:
				var i := y * size.x + x
				way = Vector2((1 if _kind[i + 1] == GROUND else 0) - (1 if _kind[i - 1] == GROUND else 0), (1 if _kind[i + size.x] == GROUND else 0) - (1 if _kind[i - size.x] == GROUND else 0))
			if way != Vector2.ZERO:
				var q := p + way * 0.62
				if way.y < 0.0 and way.x == 0.0:       # nothing tall between you and the arena
					if rnd < 0.4:
						put["rift_stone_0"].append([q, 0.35 + 0.25 * _h(c, 2)])
				elif rnd < 0.13:
					put["rift_crystal"].append([q, 0.8 + 0.5 * _h(c, 2)])
					_light(q, "k%d_%d" % [x, y])
				elif rnd < 0.7:
					put["rift_stone_%d" % int(_h(c, 3) * 2.99)].append([q, 0.6 + 0.5 * _h(c, 2)])
			elif rnd < 0.10:                        # pieces that have come loose
				put["~rift_rock_%d" % int(_h(c, 3) * 2.99)].append([p, 0.55 + 1.5 * _h(c, 2) * _h(c, 8), 0.4 + 1.8 * _h(c, 4)])
			elif rnd < 0.15:
				put["~rift_crystal"].append([p, 0.3 + 0.4 * _h(c, 2), 0.4 + 2.4 * _h(c, 4)])
	for id: String in put:
		var g: Array = _groups[id]
		var list: Array = put[id]
		list.sort_custom(func(a: Array, b: Array) -> bool: return a[0].y > b[0].y)
		var n := mini(list.size(), 260)
		g[0].visible_instance_count = n
		for i in n:
			var e: Array = list[i]
			var s: float = e[1]
			var turn: float = e[0].x * 1.7 + e[0].y * 0.9
			g[0].set_instance_transform(i, Transform3D(Basis(Vector3.UP, sin(turn) * 0.9).scaled(Vector3.ONE * s), Vector3(e[0].x, e[2] if e.size() > 2 else 0.0, e[0].y)))
			g[0].set_instance_color(i, Color.WHITE)
		var lit: Color = look.glow.darkened(0.35)      # the crystals burn lower than any player
		g[1].set_shader_parameter("violet", Vector4(lit.r, lit.g, lit.b, 1.0))
		g[1].set_shader_parameter("tint", Vector3.ONE.lerp(Vector3(look.rock.r, look.rock.g, look.rock.b), 0.7) * 0.46)


func _light(p: Vector2, id: String) -> void:
	still.append([p + Vector2(0, 0.9), Vector2(8.0, 6.5), Color(look.glow, 0.36), 5.0, p.x])
	still.append([p + Vector2(0, 3.0), Vector2(1.6, 4.0), Color(look.glow, 0.26), 6.0, 0.0])
	if spots.size() < 14:
		spots.append({"id": id, "at": p + Vector2(0, 1.2), "h": 1.8, "c": look.glow, "e": 1.5, "r": 8.0, "w": 0.8})


## The light of this place. home: what the view would use at home
func mood() -> Dictionary:
	return {"air": look.air, "light": look.light, "fog": (look.deep as Color).lerp(look.storm, 0.25), "back": look.deep}


# ---------------------------------------------------------------- every frame while you are in here

func step(state: Dictionary, delta: float) -> void:
	var fx: ViewFx = view.fx
	var r: Dictionary = state.get("rift", {})
	var phase: String = r.get("phase", "")
	_phase = phase
	var open := phase == "choose"
	_power = move_toward(_power, 1.0 if open else 0.0, delta * 0.8)
	_floor.set_shader_parameter("power", _power)
	for id: String in _gates:
		var g: Dictionary = _gates[id]
		var was: float = g.up
		if id != "door":
			g.up = move_toward(g.up, 1.0 if open else 0.0, delta / RISE)
			if was == 0.0 and g.up > 0.0:
				fx.ring(g.at, 6.0, 0.7, _gate_color(id))
				fx.dust(g.at, 14, 2.0)
				view.shake(0.45)
				Audio.cue("gate", g.at)
		var n: MeshInstance3D = g.node
		n.visible = g.up > 0.01
		if not n.visible:
			continue
		var c := _gate_color(id)
		var k := 1.0 - pow(1.0 - float(g.up), 3.0)
		n.position.y = -(1.0 - k) * 3.0
		n.set_instance_shader_parameter("i_edge", Color(0, 0, 0, 0) if k >= 1.0 else Color(c, 1.0))
		n.set_instance_shader_parameter("i_fx", Vector4(0, (1.0 + 0.35 * sin(fx.now * 2.2)) * (0.3 if id == "door" and not open else 1.0), (1.0 - k) * 0.9, 0.3))
		var dim := 0.3 if id == "door" else k
		fx.decal(g.at + Vector2(0, 1.6), Vector2(11, 9), Color(c, 0.6 * dim), 5)
		fx.decal(g.at + Vector2(0, 4.2), Vector2(3.4, 6.5), Color(c, 0.6 * dim), 6)
		if id != "door":
			fx.glow(0, Vector3(g.at.x, 6.0 * k, g.at.y - 0.2), 3.2, 12.0 * k, Color(c, 0.35), 0.0, g.at.x)
			fx.mark(g.at + Vector2(0, 2.4), 2.6, 0.0, 0.07, {"shape": 11, "r": 2.0, "col": c, "fade": 0.8 * k})
			view._wants.append({"id": "gate_" + id, "at": g.at + Vector2(0, 2.4), "h": 3.0, "c": c, "e": 3.4 * k, "r": 13.0, "w": 6.0})
			if _rng.randf() < delta * 22.0:       # one pulls down, the other lifts up
				var a := _rng.randf() * TAU
				var q: Vector2 = g.at + Vector2(0, 0.6) + Vector2.from_angle(a) * Vector2(2.6, 1.2)
				var up := id == "home"
				fx.spark(Vector3(q.x, 0.1 if up else 4.2, q.y), Vector3((g.at.x - q.x) * 0.8, 2.4 if up else -2.6, 0), 1.3, 0.11, c, 0, 0.0)
	_step_chests(r.get("chests", []), delta)


func _gate_color(id: String) -> Color:
	if id == "home":
		return Color(1.0, 0.80, 0.52)             # lamplight
	return LOOKS[maxi(depth, 0) % LOOKS.size()].glow if id == "deeper" else look.glow      # the colour of where it leads


# ---------------------------------------------------------------- chests

## Is a chest still on its way down?
func falling() -> bool:
	return _chests.any(func(c: Dictionary) -> bool: return c.t < 0.5)


func _step_chests(list: Array, delta: float) -> void:
	var fx: ViewFx = view.fx
	while _chests.size() > list.size():
		_chests.pop_back().node.queue_free()
	for i in list.size():
		var now: Dictionary = list[i]
		if i >= _chests.size():               # drops out of the dark. If the choice is old, it's been here a while
			_chests.append({"node": view._stand("chest_0", self), "t": 0.0, "open": false, "t2": 9.0})
		var c := _chests[i]
		var at := Vector2(now.x, now.y)
		var was: float = c.t
		c.t += delta
		c.t2 += delta
		var fall := clampf(c.t / 0.45, 0, 1)
		if bool(now.get("open", false)) and not c.open and c.t > 0.5:
			c.open = true
			c.t2 = 0.0
			fx.burst(at, 1.0, 40, 6.0, 1.2, 0.14, view.GOLD, 0, 9.0)
			fx.spark(Vector3(at.x, 1.2, at.y + 0.3), Vector3.ZERO, 0.5, 7.0, Color(1, 0.93, 0.7), 3)
			Audio.cue("chest", at)
		var n: MeshInstance3D = c.node
		view._dress(n, "chest_1" if c.open else "chest_0")
		var pop := maxf(0.0, 1.0 - float(c.t2) * 5.0)
		n.scale *= Vector3(1.0 + 0.14 * pop, 1.0 + 0.10 * pop, 1.0 + 0.14 * pop)
		n.position = Vector3(at.x, (1.0 - fall * fall) * 14.0, at.y)
		n.set_instance_shader_parameter("i_fx", Vector4(pop * 0.7, 0.8 if c.open else 1.3, 0, 0.4))
		n.set_instance_shader_parameter("i_edge", Color(view.GOLD, 0.25 if c.open else 0.7 + 0.3 * sin(fx.now * 4.0)))
		fx.decal(at, Vector2(2.8, 1.7) * (0.4 + 0.6 * fall), Color(0, 0, 0, 0.8), 0)
		if was < 0.45 and c.t >= 0.45:
			fx.ring(at, 5.0, 0.4, view.GOLD)
			fx.dust(at, 14, 2.0)
			view.shake(0.4)
			Audio.cue("slam", at)
		if not c.open:
			fx.decal(at + Vector2(0, 0.5), Vector2(6, 4.5), Color(view.GOLD, 0.5), 5)
			fx.glow(0, Vector3(at.x, 3.0, at.y - 0.1), 1.6, 6.0, Color(view.GOLD, 0.5 * fall), 0.0, at.x)
			view._wants.append({"id": "chest%d" % i, "at": at + Vector2(0, 0.8), "h": 1.8, "c": view.GOLD, "e": 2.0, "r": 8.0, "w": 3.0})
