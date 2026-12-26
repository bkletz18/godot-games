class_name Ult
extends RefCounted
## The ultimate: the pattern of beats for each weapon, how a tap is judged, and what it's worth. Shared by the fighter (stage) and the host (damage).

const NEAR := 0.28                    # a tap this close to the note counts, in stage units
const PERFECT := 0.07
const GOOD := 0.16
const RUSHED := 0.34                  # a tap on the note this early spoils it, so hammering the button doesn't work
const LEAD := 0.85                    # how long a ring closes in before its beat
const INTRO := 1.0
const OUTRO := 0.75
const REACH := 8.0
const WORTH := 13.0                   # a flawless one deals this many times weapon damage x speed
const NOTES_PART := 0.6               # share of that in the beats, the rest is in the finisher
const FLAWLESS := 1.4                 # finisher bonus when every beat was perfect

## gaps: seconds between beats, repeated as needed. shape: how the notes are laid out
const PATTERNS := {
	"pipe": {"n": 8, "gaps": [0.5], "shape": "square"},
	"sabre": {"n": 10, "gaps": [0.46, 0.46, 0.34], "shape": "sweep"},
	"daggers": {"n": 14, "gaps": [0.26, 0.4], "shape": "cross"},
	"spear": {"n": 8, "gaps": [0.42, 0.62], "shape": "thrust"},
	"hammer": {"n": 7, "gaps": [0.7], "shape": "triangle"},
	"ripper": {"n": 13, "gaps": [0.33], "shape": "spiral"},
	"edge": {"n": 11, "gaps": [0.46, 0.36], "shape": "star"},
	"glaive": {"n": 12, "gaps": [0.36, 0.36, 0.46], "shape": "circle"}}


static func pattern(weapon: String) -> Dictionary:
	return PATTERNS.get(Gear.twin(weapon), PATTERNS.pipe)


## The stage a fighter plays. The same weapon and seed always give the same one
static func make(weapon: String, seed: int, fid: int) -> Dictionary:
	var p := pattern(weapon)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var turn := rng.randf_range(-0.5, 0.5) + (PI if rng.randf() < 0.5 else 0.0)
	var flip := -1.0 if rng.randf() < 0.5 else 1.0
	var notes := []
	var at := INTRO
	for i: int in p.n:
		var q := _spot(p.shape, i, p.n).rotated(turn)
		q.x *= flip
		q += Vector2.from_angle(rng.randf() * TAU) * 0.05
		notes.append({"at": at, "p": q.limit_length(0.9), "n": i + 1, "got": -1})
		at += p.gaps[i % p.gaps.size()]
	return {"t": 0.0, "dur": notes[-1].at + OUTRO, "fid": fid, "notes": notes, "lead": LEAD, "combo": 0, "done": false, "weapon": weapon}


static func _spot(shape: String, i: int, n: int) -> Vector2:
	var k := float(i) / maxf(1.0, n - 1)
	match shape:
		"square":                         # round the corners
			return Vector2.from_angle(PI * 0.25 + PI * 0.5 * i) * (0.75 if i < 4 else 0.45)
		"sweep":                          # wide cuts from side to side, stepping down
			var row := i / 5
			var x := lerpf(-0.75, 0.75, (i % 5) / 4.0) * (1.0 if row % 2 == 0 else -1.0)
			return Vector2(x, (-0.35 if row == 0 else 0.35) - 0.25 * cos(x * 1.8))
		"cross":                          # two quick stabs at each end
			var arm := Vector2.from_angle(PI * 0.25 + PI * 0.5 * [0, 2, 1, 3][(i / 2) % 4])
			return arm * (0.75 if i % 2 == 0 else 0.35)
		"thrust":                         # in, out, in, out along a line that turns
			return Vector2.from_angle((i / 2) * 0.8) * (-0.7 if i % 2 == 0 else 0.7)
		"triangle":
			return Vector2.from_angle(-PI * 0.5 + TAU / 3.0 * i) * (0.75 - 0.06 * i)
		"spiral":
			return Vector2.from_angle(i * 0.85) * lerpf(0.85, 0.3, k)
		"star":
			return Vector2.from_angle(-PI * 0.5 + TAU * 0.4 * i) * (0.8 if i < 5 else 0.5)
	return Vector2.from_angle(TAU * i / n * 1.0) * 0.75


## Judges one tap. Returns the grade 1 or 2, 0 when it spoiled the note, or -1 when it hit nothing
static func tap(stage: Dictionary, p: Vector2) -> int:
	for note: Dictionary in stage.notes:
		if note.got != -1:
			continue
		var off: float = stage.t - note.at
		if p.distance_to(note.p) > NEAR or off < -RUSHED:
			return -1
		note.got = 2 if absf(off) <= PERFECT else (1 if absf(off) <= GOOD else 0)
		return note.got
	return -1


## Damage of one beat, or of the finisher after hits (good and perfect counts) out of all the notes. power: honing and skills together
static func beat(weapon: String, grade: int, power := 1.0) -> float:
	return whole(weapon) * NOTES_PART / pattern(weapon).n * [0.0, 0.6, 1.0][clampi(grade, 0, 2)] * power


static func finisher(weapon: String, good: int, perfect: int, power := 1.0) -> float:
	var n: int = pattern(weapon).n
	var k := clampf((perfect + good * 0.6) / n, 0.0, 1.0)
	return whole(weapon) * (1.0 - NOTES_PART) * k * k * (FLAWLESS if perfect >= n else 1.0) * power


static func whole(weapon: String) -> float:
	var w: Dictionary = Gear.WEAPONS.get(weapon, Gear.WEAPONS.pipe)
	return w.dmg * w.speed * WORTH
