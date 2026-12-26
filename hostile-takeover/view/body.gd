extends RefCounted
## True 3D bodies. assets/bodies/<kind>.res is one mesh that carries its bones' places at every picture of every move (tools/anim/bodies.py makes it), <kind>.webp is its skin.
## Hero and Beast still decide which picture of which move shows, so the rules' timing is the same; between two pictures the body moves on smoothly, and one move melts into the next.
## A creature without a body here is drawn as a card, as before.
## "hero-<class>" is the hero in the outfit of a class: hero-<class>.res holds only what he wears, and his own body, bones and moves come from hero.res.

const WIDE := 1.18                     # how much bigger than life bodies are drawn, as the cards are
const HIGH := 0.93                     # and how much higher, on top of the stretch everything in the world gets
const BLEND := 0.09                    # seconds one move takes to melt into the next
const SNAP := {"lunge": 0.035, "plant": 0.035, "hop": 0.035, "hopshot": 0.0, "shot": 0.0, "shotbig": 0.0, "rico": 0.0}      # the quick ones, or half of them would be gone before they show. A shot is there at once: its light comes with the click

const PULL := (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)      # which bones pull a point, and how much

static var _all := {}


static func has(kind: String) -> bool:
	if not _all.has(kind):
		var path := "res://assets/bodies/%s.res" % kind
		_all[kind] = {}
		if kind.begins_with("hero-"):
			if has("hero") and ResourceLoader.exists(path):
				_all[kind] = _dressed(load(path))
		elif ResourceLoader.exists(path):
			var m: ArrayMesh = load(path)
			var info: Dictionary = m.get_meta("info")
			info.raw = m
			info.mesh = _for_opengl(m)
			info.poses_im = m.get_meta("poses")
			info.poses = ImageTexture.create_from_image(m.get_meta("poses"))
			_all[kind] = info
	return not _all[kind].is_empty()


## OpenGL (a computer without Vulkan, and most screen tests) hands the shader only the first of the four bones and weights when they are packed as bytes,
## and every body looks crushed. As plain numbers they arrive whole.
static func _for_opengl(m: ArrayMesh) -> ArrayMesh:
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		return m
	var a := m.surface_get_arrays(0)
	for i: int in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1]:
		var from: PackedByteArray = a[i]
		var to := PackedFloat32Array()
		to.resize(from.size())
		for k in from.size():
			to[k] = from[k] / 255.0
		a[i] = to
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	for k: StringName in m.get_meta_list():
		out.set_meta(k, m.get_meta(k))
	return out


## The hero with an outfit on: one mesh, and his skin with the strip of metals and cloths under it
static func _dressed(outfit: ArrayMesh) -> Dictionary:
	var out: Dictionary = _all.hero.duplicate()
	var skin := _picture("hero")
	var strip := _picture("outfits")
	var high := skin.get_height()
	var whole := Image.create_empty(skin.get_width(), high + strip.get_height(), false, Image.FORMAT_RGBA8)
	whole.blit_rect(skin, Rect2i(Vector2i.ZERO, skin.get_size()), Vector2i.ZERO)
	whole.blit_rect(strip, Rect2i(Vector2i.ZERO, strip.get_size()), Vector2i(0, high))
	whole.generate_mipmaps()
	out.skin = ImageTexture.create_from_image(whole)
	var share := float(high) / whole.get_height()
	var a: Array = (out.raw as ArrayMesh).surface_get_arrays(0)
	var b: Array = outfit.surface_get_arrays(0)
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	for i in uv.size():
		uv[i].y *= share
	var uv2: PackedVector2Array = b[Mesh.ARRAY_TEX_UV]
	for i in uv2.size():
		uv2[i].y = share + uv2[i].y * (1.0 - share)
	uv.append_array(uv2)
	var from: int = a[Mesh.ARRAY_VERTEX].size()
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i: int in b[Mesh.ARRAY_INDEX]:
		ix.append(from + i)
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1]:
		all[k] = a[k] + b[k]
	all[Mesh.ARRAY_TEX_UV] = uv
	all[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all, [], {}, PULL)
	out.raw = m
	out.mesh = _for_opengl(m)
	out.size = outfit.get_meta("size")
	return out


static var _strip: ImageTexture


## The metals, cloths and papers of tools/anim/outfits/kit.js by themselves: the skin of every weapon
static func strip() -> ImageTexture:
	if _strip == null:
		var im := _picture("outfits")
		im.generate_mipmaps()
		_strip = ImageTexture.create_from_image(im)
	return _strip


static func _picture(kind: String) -> Image:
	var im: Image = (load("res://assets/bodies/%s.%s" % [kind, "png" if kind == "outfits" else "webp"]) as Texture2D).get_image()      # a copy, so the editor never squeezes it
	if im.is_compressed():
		im.decompress()
	im.clear_mipmaps()
	im.convert(Image.FORMAT_RGBA8)
	return im


## The hero as his class dresses him, "hero" for one without a class or an outfit
static func hero(klass: String) -> String:
	return "hero-" + klass if klass != "" and has("hero-" + klass) else "hero"


## How much wider and taller than the plain body this one is drawn
static func size(kind: String) -> Vector3:
	return _all[kind].get("size", Vector3.ONE) if has(kind) else Vector3.ONE


static func clip(kind: String, name: String) -> bool:
	return has(kind) and _all[kind].clips.has(name)


static func material(kind: String) -> ShaderMaterial:
	has(kind)
	var m := ShaderMaterial.new()
	m.shader = preload("body.gdshader")
	if not _all[kind].has("skin"):
		_all[kind].skin = _folk_skin() if kind.begins_with("folk-") else _with_mipmaps(_picture(kind))
	m.set_shader_parameter("skin", _all[kind].skin)
	m.set_shader_parameter("poses", _all[kind].poses)
	var line := ShaderMaterial.new()
	line.shader = preload("body_line.gdshader")
	line.set_shader_parameter("poses", _all[kind].poses)
	m.next_pass = line
	return m


## 5.11: a body of nothing but light, for the pictures a flash leaves behind. Its colour and strength are i_tint
static func ghost_material(kind: String) -> ShaderMaterial:
	has(kind)
	var m := ShaderMaterial.new()
	m.shader = preload("body_ghost.gdshader")
	m.set_shader_parameter("poses", _all[kind].poses)
	return m


static func _with_mipmaps(im: Image) -> ImageTexture:
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


static var _folk: ImageTexture


## The people of the town (tools/anim/folk.py) share one skin
static func _folk_skin() -> ImageTexture:
	if _folk == null:
		_folk = _with_mipmaps(_picture("folk"))
	return _folk


static func set_stretch(m: ShaderMaterial, s: float) -> void:
	m.set_shader_parameter("stretch", s)
	if m.next_pass:
		(m.next_pass as ShaderMaterial).set_shader_parameter("stretch", s)


## Puts picture f of a move on a body. seconds: since the last time, for melting from one move into the next
static func show(n: MeshInstance3D, kind: String, clip: String, f: float, seconds: float) -> void:
	var d: Dictionary = _all[kind]
	if n.mesh != d.mesh:
		n.mesh = d.mesh
		n.extra_cull_margin = 14.0
		n.remove_meta("clip")
	var now := row(kind, clip, f)
	var left := 0.0
	if n.has_meta("clip"):
		left = maxf(0.0, float(n.get_meta("left")) - seconds)
		var last: Vector4 = n.get_meta("pose")
		if n.get_meta("clip") != clip:
			n.set_meta("melt", float(SNAP.get(clip, BLEND)))
			left = float(n.get_meta("melt")) if _ahead(d, last).dot(_ahead(d, now)) > -0.2 else 0.0      # hips that turn right round would melt to nothing half way
			n.set_instance_shader_parameter("i_was", last)
			n.set_meta("was", last)
	n.set_meta("clip", clip)
	n.set_meta("left", left)
	n.set_meta("pose", now)
	now.w = smoothstep(0.0, 1.0, left / maxf(float(n.get_meta("melt", BLEND)), 0.001))
	n.set_instance_shader_parameter("i_pose", now)


## Where the hips face in a picture
static func _ahead(d: Dictionary, r: Vector4) -> Vector2:
	var im: Image = d.poses_im
	return Vector2(im.get_pixel(0, int(r.x)).b, im.get_pixel(2, int(r.x)).b)


static func count(kind: String, clip: String) -> int:
	return int(_all[kind].clips[clip][1])


static func row(kind: String, clip: String, f: float) -> Vector4:
	var c: Array = _all[kind].clips[clip]
	var n := int(c[1])
	var k := fposmod(f, n) if int(c[2]) else clampf(f, 0.0, n - 1)
	var i := mini(int(k), n - 1)
	var j := (i + 1) % n if int(c[2]) else mini(i + 1, n - 1)
	return Vector4(int(c[0]) + i, int(c[0]) + j, k - i, 0.0)


## Which way a body turns to face a direction on the map
static func yaw(dir: float) -> float:
	return PI * 0.5 - dir


## From the body's own metres to picture metres in the world, for things in its hands. at: the place of its feet
static func frame(at: Vector3, turn: float, size: Variant = 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(WIDE, HIGH, WIDE) * size), at)


## The hero's hand and the blade in it: [middle of the fist, the way the blade points, the way across it], in his own metres
static func hand(clip: String, f: float) -> Array:
	has("hero")
	return _hand(row("hero", clip, f))


## The same for the body as it is drawn right now, half way between two moves too, so what it holds never runs ahead of the hand
static func hand_of(n: Node, kind: String) -> Array:
	has(kind)
	var now: Vector4 = n.get_meta("pose")
	var out := _hand(now)
	var k := smoothstep(0.0, 1.0, float(n.get_meta("left")) / maxf(float(n.get_meta("melt", BLEND)), 0.001))
	if k > 0.0:
		var was := _hand(n.get_meta("was"))
		out[0] = (out[0] as Vector3).lerp(was[0], k)
		for i in [1, 2]:
			var v: Vector3 = (out[i] as Vector3).lerp(was[i], k)
			if v.length() > 0.2:
				out[i] = v.normalized()
	return out


static func _hand(r: Vector4) -> Array:
	var a: Array = _all.hero.hand[int(r.x)]
	var b: Array = _all.hero.hand[int(r.y)]
	var out := []
	for i in 3:
		var v := Vector3(a[i * 3], a[i * 3 + 1], a[i * 3 + 2]).lerp(Vector3(b[i * 3], b[i * 3 + 1], b[i * 3 + 2]), r.z)
		out.append(v if i == 0 else v.normalized())
	return out


## Where a body touches the ground right now: [aside, ahead, how wide] in its own metres for each foot, fist or claw that does
static func touches(kind: String, n: Node) -> Array:
	return _all[kind].touch[int((n.get_meta("pose") as Vector4).x)] if n.has_meta("pose") else []
