extends RefCounted
## Where hands are and what they hold: assets/art/hands.json, held.json and held_<id>.png. Without hands.json nothing is drawn
## in the hand, because the old character pictures have their sword painted in.

const DIR := "res://assets/art/"
## Used when a picture is missing its line in held.json: grip as a share of the picture, length in metres
const SPARE := {"pipe": 1.35, "sabre": 1.4, "daggers": 0.8, "spear": 2.7, "hammer": 1.7, "ripper": 1.6, "edge": 1.75, "glaive": 2.5, "pistol": 0.55, "shotgun": 1.0, "rail": 1.35, "cannon": 1.2}
const POLES := ["spear", "glaive"]      # carried upright, or the tip would drag through the ground

## Copies of both files, in case an exported game leaves them out
const HANDS := {
	"front_idle": {"x": -22.3, "y": 55.4, "a": 59.2, "behind": false},
	"front_walk": {"x": -26.1, "y": 53.2, "a": 81.0, "behind": false},
	"front_windup": {"x": 8.0, "y": 119.3, "a": -158.1, "behind": false},
	"front_swing": {"x": 62.4, "y": 76.9, "a": 12.8, "behind": false},
	"front_heavy": {"x": -9.3, "y": 137.7, "a": 146.9, "behind": false},
	"front_guard": {"x": -4.8, "y": 94.2, "a": -130.7, "behind": false},
	"front_roll": {"x": -28.6, "y": 68.9, "a": 140.9, "behind": false},
	"front_down": {"x": 25.5, "y": 9.5, "a": 4.9, "behind": false},
	"back_idle": {"x": 30.8, "y": 49.4, "a": 51.5, "behind": false},
	"back_walk": {"x": 40.9, "y": 58.6, "a": 63.4, "behind": false},
	"back_windup": {"x": 1.5, "y": 122.8, "a": -15.5, "behind": true},
	"back_swing": {"x": 71.7, "y": 102.8, "a": -14.3, "behind": true},
	"back_heavy": {"x": 16.0, "y": 128.3, "a": 33.4, "behind": true},
	"back_guard": {"x": 19.0, "y": 91.9, "a": -48.5, "behind": true},
	"back_roll": {"x": 36.2, "y": 61.8, "a": 38.5, "behind": false},
	"back_down": {"x": 33.4, "y": 10.3, "a": -8.8, "behind": false}}
const HELD := {
	"pipe": {"x": 0.2, "y": 0.55, "m": 1.05},
	"sabre": {"x": 0.13, "y": 0.62, "m": 1.25},
	"daggers": {"x": 0.13, "y": 0.5, "m": 0.75},
	"spear": {"x": 0.35, "y": 0.5, "m": 2.1},
	"hammer": {"x": 0.2, "y": 0.5, "m": 1.35},
	"edge": {"x": 0.1, "y": 0.5, "m": 1.6},
	"ripper": {"x": 0.1, "y": 0.55, "m": 1.4},
	"glaive": {"x": 0.35, "y": 0.5, "m": 2.0},
	"pistol": {"x": 0.22, "y": 0.75, "m": 0.55},
	"shotgun": {"x": 0.18, "y": 0.7, "m": 1.0},
	"rail": {"x": 0.38, "y": 0.75, "m": 1.35},
	"cannon": {"x": 0.18, "y": 0.8, "m": 1.2}}

static var _hands := {}
static var _held := {}
static var _read := false


static func _load() -> void:
	_read = true
	for q: Array in [["hands.json", _hands], ["held.json", _held]]:
		if ResourceLoader.exists(DIR + q[0]):
			var j: JSON = load(DIR + q[0])
			if j and j.data is Dictionary:
				q[1].merge(j.data, true)
	if _hands.is_empty() and ResourceLoader.exists(DIR + "held_pipe.png"):
		_hands = HANDS.duplicate()
		_held = HELD.duplicate()


static func ready() -> bool:
	if not _read:
		_load()
	return not _hands.is_empty()


## side "front" or "back". {"x","y" pixels from the middle of the bottom edge, y up,"a" degrees, positive points down,"behind"}
static func hand(side: String, pose: String) -> Dictionary:
	var h: Dictionary = _hands.get(side + "_" + pose, _hands.get(side + "_idle", {}))
	return h


## {"x","y" grip as a share of the picture, from its top left,"m" metres long}
static func item(id: String) -> Dictionary:
	var d := {"x": 0.12, "y": 0.5, "m": SPARE.get(id, 1.3)}
	d.merge(_held.get(id, {}), true)
	return d
