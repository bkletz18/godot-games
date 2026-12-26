extends RefCounted
## The hero's drawn moves: 740 small pictures in assets/art/hero.png, and in hero.json which belong to which move and where his hand is in each.
## Which picture shows is worked out from the seconds a move has run, so the rules keep their timing and the drawing follows at any frame rate.
## Moves, each with f_ or b_ in front (seen from the front or the back): idle walk run roll guard cast hurt down, w1..w3 wind up, s1..s3 strike and
## f1..f3 follow through of the three blows, wh and sh for the heavy one.

const PER := 0.01511                   # metres a pixel, the same as the older pictures
const FEET := 174.0                    # the row of a picture that stands on the ground
const HAND_ROW := 189.6                # the row the hands were measured from
const WIDE := 240.0
const TALL := 192.0
const LEAD := 0.03                     # seconds the arm is already moving before a blow lands
const LINGER := 0.05
const TRAIL := 0.17                    # seconds the trail of a blade stays
const WALK_LONG := 3.0                 # metres covered by both steps
const RUN_LONG := 4.0
const BLOW := {"swing1": 1, "swing2": 2, "swing3": 3, "rush": 1, "counter": 2, "saw": 2, "thrust": 2}
const KEYED := 60.0                    # 5.11: pictures a second of the moves made by hand (tools/anim/hero_keys.json)
const FINE := {"wave": 3.0, "lunge": 3.0, "plant": 3.0}      # these have more of them, so the trail of the blade is round
const WAVE_AT := 21.6                  # the picture of "wave" in which the Flying slash leaves the blade
const FLASH_CUT := 0.1                 # seconds the blade cuts at the end of a flash
const SHOTS := {"": "shot", "heavy": "shotbig", "ricochet": "rico", "land": "hopshot"}      # how he shoots -> the move
const FLASHES := {"": "lunge", "blast": "plant", "gun": "hop"}
const FLAT := {"wave": ["wh", 24.0], "lunge": ["s2", 5.0], "plant": ["s2", 5.0], "hop": ["s2", 5.0], "hopshot": ["s2", 5.0], "shot": ["s2", 5.0], "shotbig": ["s2", 5.0], "rico": ["s2", 5.0]}      # for the drawn hero, who has none of them
const OVERHEAD: Array[String] = ["heavy", "slam", "crush", "light"]
const INK := ["549b97", "3a6461", "5a5454", "4a4545", "114544", "3c3838", "323133", "2d2d2f", "103332", "2a2728", "212324", "1e1d1f", "192021", "181617", "131415", "101314", "0d0d0f", "0b0709", "070809", "040405",
	"e0dcd4", "b8b2ac", "8a8480", "5e5a58", "d0a080", "a87860", "74503f", "46302a", "1f7f7a", "2aa59c", "145a58", "eef6ff", "b8cce0", "8098b4", "506078", "c8a050", "7a5c28", "040507", "16968e"]
const TEALS := [1, 2, 5, 9, 29, 30, 31, 39]      # places in INK, from 1, that take the company's colour

static var _d := {}
static var _tex: ImageTexture


static func _load() -> void:
	if _d.is_empty():
		_d = (load("res://assets/art/hero.json") as JSON).data
		_tex = ImageTexture.create_from_image((load("res://assets/art/hero.png") as Texture2D).get_image())      # a copy, so the editor never squeezes it for use in 3D


static func material(tone: Color) -> ShaderMaterial:
	_load()
	var im := Image.create_empty(64, 1, false, Image.FORMAT_RGBAF)      # linear light, so no renderer has to convert it
	for i in INK.size():
		var c := Color(INK[i])
		if i + 1 in TEALS:
			c = Color.from_hsv(tone.h, minf(c.s, tone.s * 1.15), c.v * (1.0 if tone.h > 0.4 else 1.12))
		elif i < 20:
			c = c.darkened(0.15) if i < 6 else c.darkened(0.45)                   # the coat, as dark as in the older pictures
		im.set_pixel(i + 1, 0, c.srgb_to_linear())
	var m := ShaderMaterial.new()
	m.shader = preload("hero.gdshader")
	m.set_shader_parameter("tex", _tex)
	m.set_shader_parameter("pal", ImageTexture.create_from_image(im))
	m.set_shader_parameter("lift", 0.26)
	m.set_shader_parameter("dip", true)
	return m


static func count(clip: String) -> int:
	_load()
	return int(_d.clips[clip][1])


## Puts picture number f of a move on a card
static func show(n: GeometryInstance3D, clip: String, f: float) -> void:
	var i := _index(clip, f)
	var b: Array = _d.box[i]
	n.set_instance_shader_parameter("i_box", Vector4(b[0], b[1], b[2], b[3]))
	n.set_instance_shader_parameter("i_at", Vector2(_d.at[i][0], _d.at[i][1]))


static func _index(clip: String, f: float) -> int:
	if FLAT.has(clip.substr(2)):
		f = FLAT[clip.substr(2)][1]
		clip = clip.left(2) + String(FLAT[clip.substr(2)][0])
	var c: Array = _d.clips[clip]
	return int(c[0]) + clampi(int(f), 0, int(c[1]) - 1)


## Hand and blade, also between two pictures: {"at": metres from the feet, y up, "a": radians, positive points down, "long": how much of the blade's length shows, "behind"}
static func hand(clip: String, f: float) -> Dictionary:
	_load()
	var p: Array = _d.hand[_index(clip, f)]
	var q: Array = _d.hand[_index(clip, f + 1.0)]
	var k := clampf(f - floorf(f), 0, 1)
	return {"at": Vector2(lerpf(p[0], q[0], k), lerpf(p[1], q[1], k) - (HAND_ROW - FEET)) * PER, "a": lerp_angle(p[2], q[2], k), "long": lerpf(p[3], q[3], k), "behind": int(p[4]) == 1}


## 0..1 along a move to a picture number, never the one after the last
static func _at(k: float, n: int) -> float:
	return clampf(k, 0, 1) * (n - 1)


## Where a blow is t seconds in: [move without f_ or b_, picture number, whether the blade is cutting]. s: the blow's seconds from Fighter.swing_of
static func blow(act: String, t: float, s: Dictionary) -> Array:
	var w: float = s.w - LEAD
	var a: float = s.a + LEAD
	var past := t - w
	if act in OVERHEAD:
		if past < 0.0:
			return ["wh", _at(t / w, 24), false]
		if past < a:
			return ["sh", minf(past / a, 1.0) * 7.0, true]
		var rest: float = maxf(float(s.end) - s.w - s.a, 0.1)
		var k: float = (past - a) / rest
		if k < 0.5:                                   # he stays down with it for a moment, then lifts it again
			return ["sh", 7.0 + minf(k * 12.0, 3.0), past < a + LINGER]
		return ["sh", lerpf(10.0, 2.0, smoothstep(0.5, 1.0, k)), false]
	if act == "rise":                                 # the first blow backwards: from low behind him up over his head
		if past < 0.0:
			return ["f1", 13.0 * (1.0 - smoothstep(0.0, 0.7, t / w)), false]
		if past < a + LINGER:
			return ["s1", 13.0 * (1.0 - past / (a + LINGER)), true]
		return ["w1", lerpf(11.0, 5.0, clampf((past - a - LINGER) / 0.2, 0, 1)), false]
	if act == "spin":                                 # one whole turn: out of the second blow into the third
		if past < 0.0:
			return ["w2", _at(t / w, 12), false]
		var f := past / (a + LINGER) * 40.0
		if f < 14.0:
			return ["s2", f, true]
		if f < 26.0:
			return ["w3", f - 14.0, true]
		if f < 40.0:
			return ["s3", f - 26.0, true]
		return ["f3", _at((past - a - LINGER) / 0.35, 14), false]
	if act == "flurry":
		if past < 0.0:
			return ["w1", _at(t / w, 12), false]
		var hits := int(s.get("hits", 3))
		var gap: float = maxf(s.get("gap", s.a / hits), 0.04)
		var n := mini(hits - 1, int(past / gap))
		var k := (past - n * gap) / gap
		return ["s2" if n % 2 else "s1", _at(k, 14), k < 1.0]
	var n: int = BLOW.get(act, 1)
	if past < 0.0:
		return ["w%d" % n, _at(t / w, 12), false]
	if act in ["thrust", "saw"]:                      # the arm shoots out and stays
		return ["s2", minf(2.0 + past / 0.05 * 3.0, 5.0), false]
	if past < a + LINGER:
		return ["s%d" % n, _at(past / (a + LINGER), 14), true]
	return ["f%d" % n, _at((past - a - LINGER) / maxf(0.12, float(s.end) - s.w - s.a - LINGER), 14), false]


## 5.11: the moves made by hand: [move, picture, whether the blade is cutting], or [] when this is none of them. how: a key of SHOTS or FLASHES.
## Past the end of the act they go on: the way back to standing, shown while he stands still
static func keyed(act: String, t: float, how: String) -> Array:
	match act:
		"slash":
			var w: float = Fighter.SP_ACTS.slash.w
			return ["wave", (t / w * WAVE_AT if t < w else WAVE_AT + (t - w) * KEYED) * FINE.wave, t > w - 0.04 and t < w + 0.12]
		"flash":
			var clip: String = FLASHES.get(how, "lunge")
			return [clip, (t / Fighter.FLASH_TIME * 9.0 if t < Fighter.FLASH_TIME else 9.0 + (t - Fighter.FLASH_TIME) * KEYED) * float(FINE.get(clip, 1.0)),
				how != "gun" and t > Fighter.FLASH_TIME - 0.02 and t < Fighter.FLASH_TIME + FLASH_CUT]
		"shoot":
			return [SHOTS.get(how, "shot"), t * KEYED, false]
	return []


## Everything that isn't a blow. steps: 1 for each step taken, pace: metres a second, now: a clock that never stops
static func move(act: String, t: float, steps: float, pace: float, now: float) -> Array:
	var made := keyed(act, t, "")
	if not made.is_empty():
		return [made[0], made[1]]
	match act:
		"walk":
			var long := fposmod(steps * 0.5, 1.0)
			return ["run", long * 28.0] if pace > 7.0 else ["walk", long * 40.0]
		"guard", "parry":
			return ["guard", fposmod(now / 1.8, 1.0) * 16.0]
		"roll":
			return ["roll", _at(t / Fighter.ROLL, 24)]
		"beam", "storm", "volley", "dash":       # 5.6: the arm out, as in a shot or a thrust
			return ["s2", 5.0]
		"draw", "call", "merge":                               # a hand raised while the line is drawn
			return ["cast", lerpf(4.0, 10.0, smoothstep(0.0, 0.2, t))]
		"lob":
			return ["cast", lerpf(8.0, 21.0, clampf(t / Fighter.LOB_TIME, 0, 1))]
		"toss":                                       # 5.9: the Sticky charge leaves the hand
			return ["cast", lerpf(8.0, 21.0, clampf(t / Fighter.SP_ACTS.toss.end, 0, 1))]
		"sheathe":                                    # the sword goes up, and comes down with the click
			return ["wh", _at(t / Fighter.SHEATHE_AT, 24)]
		"flask":                                      # hand to the mouth and back
			return ["cast", lerpf(4.0, 14.0, smoothstep(0.0, 0.3, t)) if t < Fighter.FLASK_TIME - 0.2 else lerpf(14.0, 23.0, clampf((t - Fighter.FLASK_TIME + 0.2) / 0.2, 0, 1))]
		"cast":
			return ["cast", lerpf(5.0, 11.0, clampf(t / Fighter.CAST_AT, 0, 1)) if t < Fighter.CAST_AT else lerpf(11.0, 21.0, clampf((t - Fighter.CAST_AT) / (Fighter.CAST_TIME - Fighter.CAST_AT), 0, 1))]
		"hurt":
			return ["hurt", lerpf(1.0, 14.0, clampf(t / Fighter.HURT_TIME, 0, 1))]
		"broken":
			return ["hurt", lerpf(2.0, 17.0, clampf(t / Fighter.BROKEN_TIME, 0, 1))]
		"down":
			return ["down", _at(t / 1.5, 35)]
	return ["idle", fposmod(now / 1.7, 1.0) * 30.0]
