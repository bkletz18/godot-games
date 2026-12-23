class_name BuildModels
extends RefCounted
## The 3D buildings. Shapes come from model_shapes.gd (built once, then baked by test/models_bake.gd into assets/models/<kind>_<level>.res).
## Every copy of a building shares its mesh and one of two materials, so a building costs two draws: the solid part and the glow of its lamps.
##
## has(kind)                                  is there a model?
## make(kind, level, color) -> Node3D         origin = middle of the footprint on the ground, +z towards the camera
## set_state(n, on, hurt, flash)              lamps and machines run or not, damage 0..1, white flash 0..1
## step(n, now)                               every frame while it is on screen: moves its machines
## aim(n, dir)                                a tower's guns: direction on the map in radians (without it they look around)
## set_ghost(n, color, much)                  the preview while placing, much 0 = a real building again
## set_edge(n, color, much)                   glowing edges: marked as prey
## lamps(kind, level) -> [{"at","color","energy","range"}]     places for real lights, best first
## smoke(kind, level) -> [{"at": Vector3, "kind": "smoke" | "steam" | "fire" | "sparks" | "dig"}]
## top(kind, level) -> float                  height in real metres of the highest solid point
## mesh(kind, level)                          for many at once (fences in a MultiMesh). Its materials are already on it: don't set material_override

const KINDS: Array[String] = ["hq", "farm", "drill", "generator", "refinery", "kitchen", "tower", "factory", "warehouse", "barracks", "armory", "shield", "reactor", "exchange", "fence"]
const MOST := {"hq": 3, "armory": 1, "shield": 1, "reactor": 1, "exchange": 0, "fence": 0}      # how often it can be upgraded; every other kind 2
const DIR := "res://assets/models/"
## Heights in real metres where a fence post holds its wires
const WIRES := [1.4, 2.4]
const RUNS := ["hq", "warehouse", "barracks", "armory", "exchange", "tower"]      # lit even when they have nothing to do
const Shapes := preload("model_shapes.gd")

static var _mesh: Dictionary = {}
static var _solid: ShaderMaterial
static var _air: ShaderMaterial


static func has(kind: String) -> bool:
	return kind in KINDS


static func _level(kind: String, level: int) -> int:
	return clampi(level, 0, MOST.get(kind, 2))


static func mesh(kind: String, level: int = 0) -> ArrayMesh:
	var id := "%s_%d" % [kind, _level(kind, level)]
	if not _mesh.has(id):
		var m: ArrayMesh = null
		if ResourceLoader.exists(DIR + id + ".res"):
			m = load(DIR + id + ".res")
		if m == null:                      # nobody baked it: takes a moment
			m = Shapes.build(kind, _level(kind, level))
		m.surface_set_material(0, material())
		if m.get_surface_count() > 1:
			m.surface_set_material(1, glow_material())
		_mesh[id] = m
	return _mesh[id]


static func _picture(name: String) -> Texture2D:
	var t: Texture2D = load(DIR + name + ".png")
	var img := t.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	img.clear_mipmaps()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func material() -> ShaderMaterial:
	if _solid == null:
		_solid = ShaderMaterial.new()
		_solid.shader = preload("model.gdshader")
		var a := _picture("atlas")
		_solid.set_shader_parameter("atlas", a)
		_solid.set_shader_parameter("atlas_size", a.get_size())
		_solid.set_shader_parameter("glow", _picture("glow"))
	return _solid


static func glow_material() -> ShaderMaterial:
	if _air == null:
		_air = ShaderMaterial.new()
		_air.shader = preload("model_glow.gdshader")
	return _air


## Lets go of meshes and pictures, for a clean exit
static func forget() -> void:
	_mesh.clear()
	_solid = null
	_air = null


static func make(kind: String, level: int = 0, color: Color = Color("2ff3d6")) -> Node3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh(kind, level)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED      # the sides you never see are not there
	n.extra_cull_margin = 1.0
	n.set_instance_shader_parameter("i_color", color)
	n.set_meta("kind", kind)
	n.set_meta("fx", Vector4(0.0, 1.0, 0.0, 0.0))
	n.set_meta("on", 1.0)
	n.set_meta("seen", -1.0)
	n.set_meta("way", INF)
	return n


static func set_state(n: Node3D, on: bool, hurt: float = 0.0, flash: float = 0.0) -> void:
	var fx: Vector4 = n.get_meta("fx")
	n.set_meta("on", 1.0 if on else 0.0)
	if n.get_meta("seen") < 0.0:           # never drawn yet: no fading in
		fx.y = _lit(n)
	fx.x = flash
	fx.z = clampf(hurt, 0.0, 1.0)
	if fx != n.get_meta("fx"):
		n.set_meta("fx", fx)
		(n as MeshInstance3D).set_instance_shader_parameter("i_fx", fx)


static func _lit(n: Node3D) -> float:
	return 1.0 if n.get_meta("on") > 0.5 else (0.8 if n.get_meta("kind") in RUNS else 0.12)


static func step(n: Node3D, now: float) -> void:
	var fx: Vector4 = n.get_meta("fx")
	var gone: float = clampf(now - n.get_meta("seen"), 0.0, 0.2) if n.get_meta("seen") >= 0.0 else 0.0
	n.set_meta("seen", now)
	var want := _lit(n)
	var was := fx
	fx.y = lerpf(fx.y, want, 1.0 - exp(-gone * 5.0)) if absf(fx.y - want) > 0.004 else want
	if n.get_meta("on") > 0.5 and fx.z < 0.98:
		fx.w = fmod(fx.w + gone, 4000.0)
	if fx != was:
		n.set_meta("fx", fx)
		(n as MeshInstance3D).set_instance_shader_parameter("i_fx", fx)
	if n.get_meta("kind") == "tower" and n.get_meta("way") == INF:
		(n as MeshInstance3D).set_instance_shader_parameter("i_aim", PI * 0.5 + 0.9 * sin(now * 0.45 + n.position.x))


## INF = look around again
static func aim(n: Node3D, dir: float) -> void:
	n.set_meta("way", dir)
	if dir != INF:
		(n as MeshInstance3D).set_instance_shader_parameter("i_aim", dir)


static func set_ghost(n: Node3D, color: Color, much: float) -> void:
	(n as MeshInstance3D).set_instance_shader_parameter("i_tint", Vector4(color.r, color.g, color.b, much))
	set_edge(n, color, 0.9 if much > 0.0 else 0.0)


static func set_edge(n: Node3D, color: Color, much: float) -> void:
	(n as MeshInstance3D).set_instance_shader_parameter("i_edge", Vector4(color.r, color.g, color.b, much))


static func lamps(kind: String, level: int = 0) -> Array:
	return mesh(kind, level).get_meta("lamps", [])


static func smoke(kind: String, level: int = 0) -> Array:
	return mesh(kind, level).get_meta("smoke", [])


static func top(kind: String, level: int = 0) -> float:
	return mesh(kind, level).get_meta("top", 3.0)
