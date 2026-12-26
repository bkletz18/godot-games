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
## set_store(n, full)                         a camp: how full its store is, 0..1 (the pile of crates grows)
## fire(n, dir)                               a mortar: turns that way and recoils. aim(n, dir) only turns it, slowly. Headquarters: its cannon recoils
## lamps(kind, level) -> [{"at","color","energy","range"}]     places for real lights, best first
## smoke(kind, level) -> [{"at": Vector3, "kind": "smoke" | "steam" | "fire" | "sparks" | "dig"}]
## top(kind, level) -> float                  height in real metres of the highest solid point
## mesh(kind, level)                          for many at once (fences in a MultiMesh). Its materials are already on it: don't set material_override

const KINDS: Array[String] = ["hq", "farm", "drill", "generator", "refinery", "kitchen", "tower", "factory", "warehouse", "barracks", "armory", "forge", "shield", "reactor", "exchange", "fence", "camp", "mortar", "warp_pad",
	"rampart", "rampart_gate",           # 5.12: an enemy base's wall, a cell at a time, and its gate, two cells wide
	"town_forge", "town_stall", "town_clinic", "town_pawn", "town_canteen", "town_stamp", "town_lamp", "town_desk", "town_house",
	"town_statue", "town_gate", "town_isle", "town_spire", "town_bridge", "town_tree", "town_urn",
	"town_booth", "town_bed", "town_quarter", "town_wing", "town_raven",      # nobody builds these: they stand in the town (town_shapes.gd)
	"package",                           # what a beaten boss leaves: shut and open (view/box.gd)
	"base_steel", "base_roof", "base_door", "base_vault", "base_lock", "base_box",      # 5.17: its rooms. A roof is one cell (0 plain, 1 a skylight, 2 a vent), a door runs left to right (0) or away from you (1)
	"camp_store", "mortar_tube"]      # the last two are parts: what a camp holds, and the half of a mortar that turns
const PARTS := {"camp": "camp_store", "mortar": "mortar_tube"}
const MOST := {"hq": 3, "armory": 1, "forge": 1, "shield": 1, "reactor": 1, "exchange": 0, "fence": 0, "camp": 0, "mortar": 0, "warp_pad": 0, "camp_store": 3, "mortar_tube": 0, "rampart": 0, "rampart_gate": 0, "package": 1, "town_stall": 0, "town_clinic": 0, "town_pawn": 0, "town_canteen": 0, "town_stamp": 0, "town_lamp": 0, "town_desk": 0,
	"town_house": 5, "town_booth": 3, "town_bed": 3, "town_wing": 0, "town_forge": 0, "town_statue": 1, "town_gate": 0, "town_isle": 0, "town_bridge": 0, "town_urn": 0,
	"base_steel": 0, "base_roof": 2, "base_door": 1, "base_vault": 0, "base_lock": 0, "base_box": 0}      # how often it can be upgraded; every other kind 2
const DIR := "res://assets/models/"
## Heights in real metres where a fence post holds its wires
const WIRES := [1.4, 2.4]
const RUNS := ["hq", "warehouse", "barracks", "armory", "forge", "exchange", "tower", "camp", "mortar", "warp_pad", "rampart_gate", "base_door", "base_roof", "base_vault", "town_stall", "town_clinic", "town_pawn", "town_canteen", "town_stamp", "town_lamp", "town_desk", "town_house", "town_forge", "town_gate"]      # lit even when they have nothing to do
const Shapes := preload("model_shapes.gd")

static var _mesh: Dictionary = {}
static var _solid: ShaderMaterial
static var _air: ShaderMaterial
static var _marble: ShaderMaterial      # the town has an atlas of its own


static func has(kind: String) -> bool:
	return kind in KINDS and kind not in PARTS.values()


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
		m.surface_set_material(0, marble() if kind.begins_with("town_") else material())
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
		var a := _picture("works")             # four points for each texel the tiles are measured in (tools/works_tiles.py)
		_solid.set_shader_parameter("fine", true)
		_solid.set_shader_parameter("fine_atlas", a)
		_solid.set_shader_parameter("atlas_size", a.get_size() / 4.0)
		_solid.set_shader_parameter("fine_glow", _picture("works_glow"))
		_solid.set_shader_parameter("cut", _picture("works_cut"))
	return _solid


static func marble() -> ShaderMaterial:
	if _marble == null:
		_marble = ShaderMaterial.new()
		_marble.shader = preload("model.gdshader")
		var a := _picture("town_atlas")
		_marble.set_shader_parameter("atlas", a)
		_marble.set_shader_parameter("atlas_size", a.get_size())
		_marble.set_shader_parameter("glow", _picture("town_glow"))
		_marble.set_shader_parameter("lift", 0.04)
	return _marble


static func glow_material() -> ShaderMaterial:
	if _air == null:
		_air = ShaderMaterial.new()
		_air.shader = preload("model_glow.gdshader")
	return _air


## Lets go of meshes and pictures, for a clean exit
static func forget() -> void:
	_mesh.clear()
	_solid = null
	_marble = null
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
	n.set_meta("hurt", 0.0)
	if kind == "hq":
		n.set_meta("kick", -9.0)
		n.set_instance_shader_parameter("i_aim", 0.0)      # how far its cannon has slid back
	if PARTS.has(kind):
		var part := MeshInstance3D.new()
		part.name = "part"
		part.mesh = mesh(PARTS[kind], 0)
		part.cast_shadow = n.cast_shadow
		part.extra_cull_margin = 1.0
		part.set_instance_shader_parameter("i_color", color)
		n.add_child(part)
		n.set_meta("part", part)
		n.set_meta("store", 0)
		n.set_meta("kick", -9.0)
		n.set_meta("aim", PI * 0.5)
	return n


## How full a camp's store is, 0..1
static func set_store(n: Node3D, full: float) -> void:
	var level := 0 if full <= 0.0 else clampi(1 + int(full * 2.999), 1, 3)
	if n.get_meta("kind") == "camp" and n.get_meta("store") != level:
		n.set_meta("store", level)
		(n.get_meta("part") as MeshInstance3D).mesh = mesh("camp_store", level)


## Where a camp's pile lies, from the middle of the camp, in metres on the map
static func store_at() -> Vector3:
	return Vector3(1.0, 0.0, 0.55).rotated(Vector3.UP, deg_to_rad(Shapes.TURNED.get("camp_store", 35.0)))


## A mortar lobs a shell that way
static func fire(n: Node3D, dir: float) -> void:
	if n.get_meta("kind") == "hq":
		n.set_meta("kick", n.get_meta("seen"))
	if n.get_meta("kind") != "mortar":
		return
	n.set_meta("way", dir)
	n.set_meta("aim", dir)
	n.set_meta("kick", n.get_meta("seen"))


static func set_state(n: Node3D, on: bool, hurt: float = 0.0, flash: float = 0.0) -> void:
	var fx: Vector4 = n.get_meta("fx")
	n.set_meta("on", 1.0 if on else 0.0)
	if n.get_meta("seen") < 0.0:           # never drawn yet: no fading in
		fx.y = _lit(n)
	fx.x = flash
	n.set_meta("hurt", clampf(hurt, 0.0, 1.0))
	if n.get_meta("kind") != "camp" or n.get_meta("seen") < 0.0:      # a camp caves in, it does not jump there
		fx.z = n.get_meta("hurt")
	if fx != n.get_meta("fx"):
		n.set_meta("fx", fx)
		_all(n, "i_fx", fx)


static func _all(n: Node3D, param: StringName, value: Variant) -> void:
	(n as MeshInstance3D).set_instance_shader_parameter(param, value)
	if n.has_meta("part"):
		(n.get_meta("part") as MeshInstance3D).set_instance_shader_parameter(param, value)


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
	if n.get_meta("kind") == "camp" and fx.z != n.get_meta("hurt"):
		fx.z = move_toward(lerpf(fx.z, n.get_meta("hurt"), 1.0 - exp(-gone * 5.0)), n.get_meta("hurt"), gone * 0.05)
	if fx != was:
		n.set_meta("fx", fx)
		_all(n, "i_fx", fx)
	if n.get_meta("kind") == "mortar":
		var part: MeshInstance3D = n.get_meta("part")
		var way: float = n.get_meta("way")
		var aim: float = lerp_angle(n.get_meta("aim"), way, 1.0 - exp(-gone * 4.0)) if way != INF else n.get_meta("aim")
		n.set_meta("aim", aim)
		part.set_instance_shader_parameter("i_aim", aim)
		var t: float = now - n.get_meta("kick")
		var back := (exp(-t * 7.0) * minf(1.0, t * 40.0) if t >= 0.0 and t < 1.2 else 0.0) * 0.34      # down its own barrel and back up
		part.position = Vector3(-cos(aim) * 0.55, -0.83 * Shapes.Kit.UP, -sin(aim) * 0.55) * back
	if n.get_meta("kind") == "hq":
		var t: float = now - n.get_meta("kick")
		(n as MeshInstance3D).set_instance_shader_parameter("i_aim", exp(-t * 2.6) * minf(1.0, t * 30.0) * 0.8 if t >= 0.0 and t < 2.5 else 0.0)
	if n.get_meta("kind") == "tower" and n.get_meta("way") == INF:
		(n as MeshInstance3D).set_instance_shader_parameter("i_aim", PI * 0.5 + 0.9 * sin(now * 0.45 + n.position.x))


## INF = look around again
static func aim(n: Node3D, dir: float) -> void:
	n.set_meta("way", dir)
	if dir != INF:
		(n as MeshInstance3D).set_instance_shader_parameter("i_aim", dir)


static func set_ghost(n: Node3D, color: Color, much: float) -> void:
	_all(n, "i_tint", Vector4(color.r, color.g, color.b, much))
	set_edge(n, color, 0.9 if much > 0.0 else 0.0)


static func set_edge(n: Node3D, color: Color, much: float) -> void:
	_all(n, "i_edge", Vector4(color.r, color.g, color.b, much))


static func lamps(kind: String, level: int = 0) -> Array:
	return mesh(kind, level).get_meta("lamps", [])


static func smoke(kind: String, level: int = 0) -> Array:
	return mesh(kind, level).get_meta("smoke", [])


static func top(kind: String, level: int = 0) -> float:
	return mesh(kind, level).get_meta("top", 3.0)
