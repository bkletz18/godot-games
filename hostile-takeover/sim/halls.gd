extends RefCounted
## The inside of the ore depot (6.2): a place of its own beyond the land, much bigger than the building looks from outside. No class_name and it loads nothing of
## the rules, because World carves it: others use Sim.Raid.Halls. Everything here is fixed, the same for every seed, always with the way out at the bottom of the screen.
## Cells are counted from the corner of AREA. sim/raid.gd holds what happens in here, view/halls.gd draws it.

const AREA := Rect2i(100, 220, 64, 56)      # cells of the map: east of the Rift, beyond the land
const FOYER := 0
const MUSIC := 5
const BALL := 8
## name, the cells inside, the parts of Sim.Raid.PARTS that are its doors, what is said the first time
const ROOMS := [
	{"name": "Entrance hall", "in": Rect2i(24, 45, 16, 9), "doors": [11, 12, 13], "says": "You are inside. The ballroom is at the far end"},
	{"name": "Barracks", "in": Rect2i(4, 45, 19, 9), "doors": [12, 26], "says": "The barracks. Look for a plaque on the wall"},
	{"name": "Hatchery", "in": Rect2i(2, 30, 19, 14), "doors": [26, 29, 31], "says": "The hatchery. Break the spawner"},
	{"name": "Stores", "in": Rect2i(41, 45, 19, 9), "doors": [13, 27], "says": "The stores. Look for a plaque on the wall"},
	{"name": "Boiler room", "in": Rect2i(43, 30, 19, 14), "doors": [27, 30, 32], "says": "The boiler room. Look for a plaque on the wall"},
	{"name": "Music room", "in": Rect2i(22, 30, 20, 14), "doors": [11, 31, 32, 33], "says": "The music room. Ring the four bells in the right order"},
	{"name": "Library", "in": Rect2i(2, 8, 11, 21), "doors": [29], "says": "The library. Look for a plaque on the wall"},
	{"name": "Treasury", "in": Rect2i(51, 8, 11, 21), "doors": [30], "says": "The treasury. Break the strongbox"},
	{"name": "Ballroom", "in": Rect2i(14, 3, 36, 26), "doors": [33], "says": "The ballroom"}]
## What stands in the rooms and in the way: [look, cells]
const PROPS := [
	["pillar", Rect2i(27, 48, 1, 1)], ["pillar", Rect2i(36, 48, 1, 1)],
	["bunk", Rect2i(6, 46, 1, 2)], ["bunk", Rect2i(9, 46, 1, 2)], ["bunk", Rect2i(12, 46, 1, 2)], ["bunk", Rect2i(6, 51, 1, 2)], ["bunk", Rect2i(12, 51, 1, 2)], ["bunk", Rect2i(15, 51, 1, 2)],
	["egg", Rect2i(4, 32, 2, 1)], ["egg", Rect2i(15, 33, 1, 2)], ["egg", Rect2i(4, 40, 1, 2)], ["egg", Rect2i(14, 40, 2, 1)],
	["crates", Rect2i(44, 47, 2, 2)], ["crates", Rect2i(48, 50, 3, 1)], ["crates", Rect2i(55, 46, 2, 2)], ["crates", Rect2i(56, 51, 2, 1)],
	["boiler", Rect2i(46, 32, 2, 3)], ["boiler", Rect2i(51, 32, 2, 3)], ["boiler", Rect2i(46, 39, 2, 2)], ["boiler", Rect2i(58, 38, 2, 2)],
	["seats", Rect2i(25, 41, 5, 1)], ["seats", Rect2i(34, 41, 5, 1)],
	["books", Rect2i(4, 11, 5, 1)], ["books", Rect2i(6, 15, 5, 1)], ["books", Rect2i(4, 19, 5, 1)], ["books", Rect2i(6, 23, 5, 1)],
	["gold", Rect2i(53, 11, 2, 1)], ["gold", Rect2i(58, 15, 2, 1)], ["gold", Rect2i(53, 19, 1, 2)],
	["statue", Rect2i(25, 45, 1, 1)], ["statue", Rect2i(38, 45, 1, 1)], ["statue", Rect2i(23, 30, 1, 1)], ["statue", Rect2i(40, 30, 1, 1)], ["statue", Rect2i(11, 27, 1, 1)],
	["statue", Rect2i(15, 4, 1, 1)], ["statue", Rect2i(48, 4, 1, 1)], ["statue", Rect2i(15, 27, 1, 1)], ["statue", Rect2i(48, 27, 1, 1)],
	["pillar", Rect2i(19, 9, 1, 1)], ["pillar", Rect2i(26, 9, 1, 1)], ["pillar", Rect2i(37, 9, 1, 1)], ["pillar", Rect2i(44, 9, 1, 1)],
	["pillar", Rect2i(19, 22, 1, 1)], ["pillar", Rect2i(26, 22, 1, 1)], ["pillar", Rect2i(37, 22, 1, 1)], ["pillar", Rect2i(44, 22, 1, 1)],
	["fire", Rect2i(29, 45, 1, 1)], ["fire", Rect2i(34, 45, 1, 1)], ["statue", Rect2i(24, 52, 1, 1)], ["statue", Rect2i(39, 52, 1, 1)], ["pew", Rect2i(26, 53, 3, 1)], ["pew", Rect2i(35, 53, 3, 1)], ["candles", Rect2i(24, 47, 1, 1)], ["candles", Rect2i(39, 47, 1, 1)],
	["rack", Rect2i(15, 45, 2, 1)], ["bunk", Rect2i(9, 51, 1, 2)], ["bunk", Rect2i(18, 51, 1, 2)], ["table", Rect2i(15, 48, 3, 1)], ["barrels", Rect2i(4, 45, 1, 1)], ["barrels", Rect2i(22, 53, 1, 1)], ["barrels", Rect2i(4, 53, 1, 1)], ["fire", Rect2i(4, 49, 1, 1)], ["rack", Rect2i(20, 53, 2, 1)],
	["egg", Rect2i(2, 34, 1, 2)], ["egg", Rect2i(18, 31, 2, 1)], ["egg", Rect2i(17, 41, 2, 2)], ["egg", Rect2i(8, 41, 1, 1)], ["egg", Rect2i(2, 42, 1, 2)], ["cocoon", Rect2i(3, 37, 1, 1)], ["cocoon", Rect2i(19, 39, 1, 1)], ["cocoon", Rect2i(13, 31, 1, 1)], ["cocoon", Rect2i(2, 30, 1, 1)], ["ribs", Rect2i(6, 38, 3, 1)], ["ribs", Rect2i(15, 38, 3, 1)],
	["seats", Rect2i(25, 43, 5, 1)], ["seats", Rect2i(34, 43, 5, 1)], ["seats", Rect2i(26, 39, 4, 1)], ["seats", Rect2i(34, 39, 4, 1)], ["organ", Rect2i(22, 39, 1, 4)], ["piano", Rect2i(40, 39, 2, 2)], ["fire", Rect2i(22, 33, 1, 1)], ["fire", Rect2i(41, 33, 1, 1)], ["candles", Rect2i(27, 30, 1, 1)], ["candles", Rect2i(36, 30, 1, 1)],
	["coal", Rect2i(44, 42, 3, 2)], ["coal", Rect2i(56, 42, 3, 2)], ["pump", Rect2i(61, 35, 1, 2)], ["pump", Rect2i(43, 33, 1, 2)], ["barrels", Rect2i(49, 43, 1, 1)], ["barrels", Rect2i(61, 30, 1, 1)], ["crates", Rect2i(43, 30, 1, 2)], ["coal", Rect2i(49, 31, 1, 1)], ["pump", Rect2i(52, 39, 2, 1)],
	["shelf", Rect2i(46, 45, 3, 1)], ["shelf", Rect2i(57, 45, 3, 1)], ["barrels", Rect2i(41, 45, 1, 2)], ["barrels", Rect2i(59, 49, 1, 2)], ["crates", Rect2i(42, 52, 3, 2)], ["crates", Rect2i(49, 53, 3, 1)], ["barrels", Rect2i(53, 52, 1, 2)], ["sacks", Rect2i(47, 52, 1, 1)], ["sacks", Rect2i(59, 53, 1, 1)], ["sacks", Rect2i(52, 46, 1, 1)], ["sacks", Rect2i(47, 48, 1, 1)],
	["desk", Rect2i(10, 13, 2, 1)], ["desk", Rect2i(2, 17, 2, 1)], ["globe", Rect2i(10, 20, 2, 2)], ["globe", Rect2i(3, 13, 1, 1)], ["books", Rect2i(2, 26, 3, 1)], ["candles", Rect2i(2, 8, 1, 1)], ["candles", Rect2i(12, 8, 1, 1)], ["candles", Rect2i(12, 17, 1, 1)], ["desk", Rect2i(2, 22, 2, 1)], ["books", Rect2i(9, 11, 1, 1)],
	["gold", Rect2i(60, 20, 2, 2)], ["gold", Rect2i(51, 13, 1, 2)], ["gold", Rect2i(58, 25, 2, 1)], ["gold", Rect2i(52, 23, 2, 2)], ["gold", Rect2i(60, 10, 2, 1)], ["case", Rect2i(54, 14, 1, 1)], ["case", Rect2i(54, 22, 1, 1)], ["case", Rect2i(59, 22, 1, 1)], ["case", Rect2i(59, 12, 1, 1)], ["chest", Rect2i(51, 9, 2, 1)], ["chest", Rect2i(51, 17, 1, 1)], ["chest", Rect2i(61, 17, 1, 1)], ["statue", Rect2i(51, 27, 1, 1)], ["statue", Rect2i(61, 27, 1, 1)], ["fire", Rect2i(54, 8, 1, 1)], ["fire", Rect2i(59, 8, 1, 1)],
	["feast", Rect2i(14, 8, 1, 4)], ["feast", Rect2i(14, 14, 1, 4)], ["feast", Rect2i(14, 20, 1, 4)], ["feast", Rect2i(49, 8, 1, 4)], ["feast", Rect2i(49, 14, 1, 4)], ["feast", Rect2i(49, 20, 1, 4)], ["fire", Rect2i(29, 3, 1, 1)], ["fire", Rect2i(34, 3, 1, 1)], ["candles", Rect2i(23, 3, 1, 1)], ["candles", Rect2i(40, 3, 1, 1)], ["candles", Rect2i(19, 3, 1, 1)], ["candles", Rect2i(44, 3, 1, 1)], ["statue", Rect2i(27, 28, 1, 1)], ["statue", Rect2i(36, 28, 1, 1)], ["pew", Rect2i(18, 28, 4, 1)], ["pew", Rect2i(42, 28, 4, 1)], ["fire", Rect2i(14, 6, 1, 1)], ["fire", Rect2i(49, 6, 1, 1)], ["fire", Rect2i(24, 28, 1, 1)], ["fire", Rect2i(39, 28, 1, 1)],
	["pillar", Rect2i(27, 51, 1, 1)], ["pillar", Rect2i(36, 51, 1, 1)], ["knight", Rect2i(28, 45, 1, 1)], ["knight", Rect2i(35, 45, 1, 1)], ["hedge", Rect2i(28, 52, 2, 1)], ["hedge", Rect2i(34, 52, 2, 1)], ["hedge", Rect2i(25, 46, 2, 1)], ["hedge", Rect2i(37, 46, 2, 1)],
	["hearth", Rect2i(7, 45, 2, 1)], ["chest", Rect2i(6, 48, 1, 1)], ["chest", Rect2i(9, 48, 1, 1)], ["chest", Rect2i(12, 48, 1, 1)], ["dummy", Rect2i(18, 48, 1, 1)], ["cage", Rect2i(22, 46, 1, 1)], ["cage", Rect2i(16, 53, 1, 1)], ["sacks", Rect2i(10, 53, 1, 1)], ["dummy", Rect2i(20, 51, 1, 1)],
	["stalk", Rect2i(6, 34, 1, 1)], ["stalk", Rect2i(10, 31, 1, 1)], ["stalk", Rect2i(17, 34, 1, 1)], ["stalk", Rect2i(9, 41, 1, 1)], ["stalk", Rect2i(15, 41, 1, 1)], ["pool", Rect2i(12, 39, 2, 2)], ["pool", Rect2i(3, 39, 2, 1)], ["cocoon", Rect2i(7, 43, 1, 1)], ["cocoon", Rect2i(13, 43, 1, 1)], ["cocoon", Rect2i(20, 38, 1, 1)], ["egg", Rect2i(8, 31, 1, 1)], ["egg", Rect2i(20, 43, 1, 1)], ["egg", Rect2i(12, 33, 1, 1)], ["egg", Rect2i(16, 31, 1, 1)], ["ribs", Rect2i(16, 36, 2, 1)],
	["pillar", Rect2i(29, 35, 1, 1)], ["pillar", Rect2i(34, 35, 1, 1)], ["pillar", Rect2i(24, 37, 1, 1)], ["pillar", Rect2i(39, 36, 1, 1)], ["harp", Rect2i(26, 36, 1, 1)], ["harp", Rect2i(37, 35, 1, 1)], ["clock", Rect2i(28, 30, 1, 1)], ["clock", Rect2i(35, 30, 1, 1)], ["knight", Rect2i(24, 30, 1, 1)], ["knight", Rect2i(39, 30, 1, 1)], ["hedge", Rect2i(22, 31, 1, 2)], ["hedge", Rect2i(41, 31, 1, 2)],
	["vat", Rect2i(48, 36, 2, 2)], ["vat", Rect2i(55, 40, 2, 2)], ["anvil", Rect2i(53, 36, 1, 1)], ["anvil", Rect2i(58, 33, 1, 1)], ["pillar", Rect2i(54, 33, 1, 1)], ["pillar", Rect2i(44, 40, 1, 1)], ["rack", Rect2i(59, 43, 2, 1)], ["sacks", Rect2i(48, 31, 1, 1)], ["coal", Rect2i(60, 36, 1, 1)], ["barrels", Rect2i(50, 33, 1, 1)], ["barrels", Rect2i(45, 31, 1, 1)],
	["shelf", Rect2i(44, 45, 2, 1)], ["knight", Rect2i(53, 46, 1, 1)], ["knight", Rect2i(54, 46, 1, 1)], ["cart", Rect2i(48, 51, 3, 1)], ["sacks", Rect2i(45, 50, 1, 1)], ["barrels", Rect2i(57, 48, 1, 1)], ["cage", Rect2i(54, 51, 1, 1)], ["chest", Rect2i(43, 46, 1, 1)], ["sacks", Rect2i(55, 53, 1, 1)], ["shelf", Rect2i(56, 49, 1, 1)],
	["books", Rect2i(4, 15, 1, 1)], ["clock", Rect2i(2, 28, 1, 1)], ["clock", Rect2i(9, 28, 1, 1)], ["candles", Rect2i(2, 15, 1, 1)], ["candles", Rect2i(12, 25, 1, 1)], ["books", Rect2i(10, 19, 1, 1)], ["knight", Rect2i(4, 8, 1, 1)], ["knight", Rect2i(11, 8, 1, 1)], ["desk", Rect2i(7, 21, 2, 1)], ["books", Rect2i(11, 23, 1, 1)], ["harp", Rect2i(2, 24, 1, 1)],
	["knight", Rect2i(54, 16, 1, 1)], ["knight", Rect2i(59, 19, 1, 1)], ["knight", Rect2i(54, 25, 1, 1)], ["knight", Rect2i(59, 27, 1, 1)], ["case", Rect2i(54, 18, 1, 1)], ["case", Rect2i(60, 14, 1, 1)], ["chest", Rect2i(52, 16, 1, 1)], ["chest", Rect2i(61, 26, 1, 1)], ["chest", Rect2i(51, 21, 1, 1)], ["gold", Rect2i(51, 25, 1, 1)], ["hedge", Rect2i(54, 20, 1, 1)], ["candles", Rect2i(59, 17, 1, 1)], ["candles", Rect2i(54, 27, 1, 1)],
	["pillar", Rect2i(19, 13, 1, 1)], ["pillar", Rect2i(19, 18, 1, 1)], ["pillar", Rect2i(44, 13, 1, 1)], ["pillar", Rect2i(44, 18, 1, 1)], ["pillar", Rect2i(19, 5, 1, 1)], ["pillar", Rect2i(44, 5, 1, 1)], ["pillar", Rect2i(19, 26, 1, 1)], ["pillar", Rect2i(44, 26, 1, 1)], ["fountain", Rect2i(21, 14, 3, 3)], ["fountain", Rect2i(40, 14, 3, 3)], ["hedge", Rect2i(21, 10, 3, 1)], ["hedge", Rect2i(40, 10, 3, 1)], ["hedge", Rect2i(21, 20, 3, 1)], ["hedge", Rect2i(40, 20, 3, 1)], ["knight", Rect2i(26, 3, 1, 1)], ["knight", Rect2i(37, 3, 1, 1)], ["knight", Rect2i(21, 3, 1, 1)], ["knight", Rect2i(42, 3, 1, 1)], ["hedge", Rect2i(27, 3, 2, 1)], ["hedge", Rect2i(35, 3, 2, 1)], ["hedge", Rect2i(22, 26, 2, 1)], ["hedge", Rect2i(40, 26, 2, 1)], ["harp", Rect2i(17, 4, 1, 1)], ["piano", Rect2i(45, 26, 2, 2)], ["clock", Rect2i(17, 28, 1, 1)], ["clock", Rect2i(46, 28, 1, 1)], ["hedge", Rect2i(16, 10, 1, 2)], ["hedge", Rect2i(47, 10, 1, 2)], ["hedge", Rect2i(16, 20, 1, 2)], ["hedge", Rect2i(47, 20, 1, 2)]]
## The gaps in the walls that a door stands in, the same cells as those parts of Sim.Raid.PARTS
const GAPS := [Rect2i(31, 44, 2, 1), Rect2i(23, 49, 1, 2), Rect2i(40, 49, 1, 2), Rect2i(10, 44, 2, 1), Rect2i(51, 44, 2, 1), Rect2i(6, 29, 2, 1), Rect2i(56, 29, 2, 1), Rect2i(21, 36, 1, 2),
	Rect2i(42, 36, 1, 2), Rect2i(30, 29, 4, 1)]
## The puzzle: what hangs over each bell, and the plaques that say in which order: [room, where it hangs]
const SIGNS := ["CROWN", "MOON", "KEY", "SWORD"]
const PLACES := ["First", "Second", "Third", "Fourth"]
const PLAQUES := [[1, Vector2(17.5, 45.0)], [6, Vector2(7.5, 8.0)], [3, Vector2(50.0, 45.0)], [4, Vector2(55.5, 30.0)]]
const READS := 6.0                    # metres from which a plaque is read
const DOOR := Rect2(31.0, 53.0, 2.0, 1.0)      # step on it and you are outside

## What you can see and fire over
const LOW := ["egg", "seats", "gold", "pew", "table", "feast", "desk", "sacks", "chest", "hedge", "pool", "anvil", "coal", "piano", "cart", "bunk", "ribs", "case", "candles", "vat"]

static var _low := {}                 # their cells
static var _open := {}                # cells you can walk on


## The cells you can walk on, doors shut or not.
static func open_cells() -> Dictionary:
	if _open.is_empty():
		var list: Array = ROOMS.map(func(o: Dictionary) -> Rect2i: return o.in)
		list.append_array(GAPS)
		for r: Rect2i in list:
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					_open[AREA.position + Vector2i(x, y)] = true
		for p: Array in PROPS:
			for y in range(p[1].position.y, p[1].end.y):
				for x in range(p[1].position.x, p[1].end.x):
					_open.erase(AREA.position + Vector2i(x, y))
					if p[0] in LOW:
						_low[AREA.position + Vector2i(x, y)] = true
	return _open


## Cells counted from the corner -> metres of the map.
static func spot(p: Vector2) -> Vector2:
	return (Vector2(AREA.position) + p) * 2.0


static func room(n: int) -> Rect2:
	var r: Rect2i = ROOMS[n].in
	return Rect2(spot(r.position), Vector2(r.size) * 2.0)


static func room_at(at: Vector2) -> int:
	for n in ROOMS.size():
		if room(n).has_point(at):
			return n
	return -1


## Is this place in metres in here?
static func has(at: Vector2) -> bool:
	return at.y > float(AREA.position.y - 4) * 2.0 and at.x > float(AREA.position.x - 8) * 2.0 and at.x < float(AREA.end.x + 8) * 2.0      # the town lies further east


## Where whoever comes in stands.
static func door() -> Vector2:
	return spot(Vector2(32.0, 51.0))


## A wall, a pillar or the like between two spots in here?
static func between(from: Vector2, to: Vector2) -> bool:
	var n := ceili(from.distance_to(to) / 0.5)
	var free := open_cells()
	for j in range(1, n):
		var c := Vector2i((from.lerp(to, float(j) / n) / 2.0).floor())
		if not free.has(c) and not _low.has(c):
			return true
	return false
