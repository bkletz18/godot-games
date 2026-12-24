extends RefCounted
## Creatures with drawn moves: hundreds of small pictures in assets/art/beast_<kind>.png, and in beast_<kind>.json which belong to which move.
## Both are made by tools/anim/film.py. A creature without them keeps its five or six stills, so new ones can arrive one at a time.
## Like Hero, which picture shows is worked out from the seconds an act has run: the rules keep their timing and the drawing follows.
## Moves, each with f_ or b_ in front (seen from the front or the back): idle, walk, stagger, down, hurt, and one for each kind of blow.

const BLOWS := {                        # which move an attack uses
	"brute": {"swipe": "swipe", "slam": "heavy", "haymaker": "haymaker", "stomp": "stomp"},
	"stalker": {"cut1": "swipe", "cut2": "haymaker", "feint": "third", "dash": "dash"},
	"spitter": {"claw": "swipe", "spit": "spit", "volley": "spit"},
	"crawler": {"bite": "bite", "late_bite": "late_bite", "pounce": "pounce"},
	"guard": {"baton": "swipe", "shove": "shove"},
	"needler": {"jab": "swipe", "needle": "shoot"},
	"bulwark": {"bash": "bash", "crush": "crush", "ram": "ram"},
	"warden": {"fist1": "swipe", "fist2": "haymaker", "fist3": "third", "overhead": "heavy", "sweep": "haymaker", "charge": "charge", "quake": "stomp", "grab": "grab", "rocks": "cast", "summon": "cast"},
}
const SNAP := 0.13                      # seconds before a blow lands in which the arm comes down at full speed
const FALL := 0.55                      # seconds a dying creature takes to fall
const DROP := 0.35                      # seconds to go down on a knee when staggered, and to get up again
const RISE := 0.6                      # seconds to get up from sleep
const ROAR := 1.6                      # seconds a roar takes

static var _all := {}


static func has(kind: String) -> bool:
	if not _all.has(kind):
		var path := "res://assets/art/beast_%s" % kind
		if not ResourceLoader.exists(path + ".json"):
			_all[kind] = {}
		else:
			var d: Dictionary = (load(path + ".json") as JSON).data
			d.tex = ImageTexture.create_from_image((load(path + ".png") as Texture2D).get_image())      # a copy, so the editor never squeezes it for use in 3D
			_all[kind] = d
	return not _all[kind].is_empty()


static func material(kind: String) -> ShaderMaterial:
	has(kind)
	var d: Dictionary = _all[kind]
	var im := Image.create_empty(256, 1, false, Image.FORMAT_RGBAF)      # linear light, so no renderer has to convert it
	var plain := RenderingServer.get_current_rendering_method() == "gl_compatibility"      # there the stills are never made linear either
	for i: int in d.pal.size():
		var c := Color(String(d.pal[i]))
		im.set_pixel(i + 1, 0, c if plain else c.srgb_to_linear())
	var m := ShaderMaterial.new()
	m.shader = preload("hero.gdshader")
	m.set_shader_parameter("tex", d.tex)
	m.set_shader_parameter("pal", ImageTexture.create_from_image(im))
	m.set_shader_parameter("frame", Vector2(d.wide, d.tall))
	m.set_shader_parameter("lamp", 1.0)
	m.set_shader_parameter("lift", 0.5)
	m.set_shader_parameter("dip", true)
	return m


static func count(kind: String, clip: String) -> int:
	has(kind)
	var keep: Dictionary = _all[kind].get("keep", {})
	return int(keep[clip][-1]) + 1 if keep.has(clip) else int(_all[kind].clips[clip][1])


## Puts picture number f of a move on a card and gives the card its size
static func show(n: GeometryInstance3D, kind: String, clip: String, f: float) -> void:
	var d: Dictionary = _all[kind]
	var c: Array = d.clips[clip]
	var k := int(f)
	if d.get("keep", {}).has(clip):          # not every picture was kept: the last one before this moment
		k = maxi(0, (d.keep[clip] as Array).bsearch(float(k), false) - 1)
	var i := int(c[0]) + clampi(k, 0, int(c[1]) - 1)
	var b: Array = d.box[i]
	n.set_instance_shader_parameter("i_box", Vector4(b[0], b[1], b[2], b[3]))
	n.set_instance_shader_parameter("i_at", Vector2(d.at[i][0], d.at[i][1]))
	n.scale = Vector3(d.wide * d.per, d.tall * d.per, 1)


## Metres between the lower edge of the card and the ground its feet stand on
static func sole(kind: String) -> float:
	return (_all[kind].tall - _all[kind].feet) * _all[kind].per


## Metres one round of the walk covers, for a creature of normal size
static func stride(kind: String, clip := "walk") -> float:
	return _all[kind].walks[clip]


## Where a creature is in its move: [move without f_ or b_, picture number]. act, t: what it does and for how long. a: its attack.
## left: seconds until a stagger ends. walked: metres walked. now: a clock that never stops. woke: seconds since it slept
static func pick(kind: String, act: String, t: float, a: Dictionary, left: float, walked: float, now: float, woke := 99.0) -> Array:
	if act == "sleep" or woke < RISE:           # down on a knee, and up from it
		return ["stagger", _at(1.0 - woke / RISE if act != "sleep" else 1.0, count(kind, "f_stagger"))]
	match act:
		"walk":
			return ["walk", fposmod(walked / stride(kind), 1.0) * count(kind, "f_walk")]
		"attack":
			if not a.is_empty():
				return blow(kind, t, a, walked)
		"roar":
			if _all[kind].clips.has("f_roar"):
				var from := RISE if absf(woke - t) < 0.1 else 0.0      # it had to get up first
				return ["roar", _at((t - from) / (ROAR - from), count(kind, "f_roar"))]
		"flinch":
			if not _all[kind].clips.has("f_hurt"):          # too heavy to flinch
				return ["idle", 0.0]
			return ["hurt", _at(t / 0.32, count(kind, "f_hurt"))]
		"stagger", "held":
			var n := count(kind, "f_stagger")
			if act == "stagger" and left < DROP:            # back on its feet
				return ["stagger", _at(left / DROP, n)]
			return ["stagger", _at(1.0 - pow(1.0 - clampf(t / DROP, 0, 1), 2.0), n)]
		"dead":
			return ["down", _at(t / FALL, count(kind, "f_down"))]
	return ["idle", fposmod(now / 1.7, 1.0) * count(kind, "f_idle")]


## A blow: slowly up while it winds up, down at full speed just before it lands, then through and back
static func blow(kind: String, t: float, a: Dictionary, walked := 0.0) -> Array:
	var clip: String = BLOWS.get(kind, {}).get(a.name, "heavy")
	var n := count(kind, "f_" + clip)
	var hit: float = _all[kind].hits[clip]                  # the picture in which it lands
	var snap := minf(SNAP * 30.0, hit * 0.5)                # pictures in those last moments
	var wind: float = a.windup
	if t < wind - SNAP:
		var k := clampf(t / (wind - SNAP), 0, 1)
		return [clip, (hit - snap) * (1.0 - pow(1.0 - k, 1.6))]
	if t < wind:
		return [clip, hit - snap * (wind - t) / SNAP]
	var from := wind
	if a.get("travel", false) and _all[kind].clips.has("f_leap"):   # through the air, from the crouch and back into it
		if t < wind + a.active:
			return ["leap", _at((t - wind) / a.active, count(kind, "f_leap"))]
		from += a.active
	elif a.get("travel", false) and _all[kind].walks.has("run"):    # it runs until it has covered the distance
		if t < wind + a.active:
			return ["run", fposmod(walked / stride(kind, "run"), 1.0) * count(kind, "f_run")]
		from += a.active
	return [clip, lerpf(hit, n - 1, 1.0 - pow(1.0 - clampf((t - from) / maxf(wind + a.active + a.recover - from, 0.1), 0, 1), 1.5))]


static func _at(k: float, n: int) -> float:
	return clampf(k, 0, 1) * (n - 1)
