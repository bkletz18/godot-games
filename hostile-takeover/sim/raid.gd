extends RefCounted
## No class_name on purpose, like sim/crew.gd: the others load this as Sim.Raid.
## Together, version 5.12: enemy bases that are raided. There is one so far, the ore depot in the Iron Hills: a yard behind walls and a gate, and a building.
## Since 6.2 the building is a place of its own inside, much bigger than it looks (sim/halls.gd): nine rooms, a puzzle, and a boss in the ballroom.
## What the artillery is for: only shells break the front door of the building, and only a cannon shell through the ballroom's glass roof breaks the boss's armour.
## When the core falls the depot is the company's for good:
## the way to a siege camp is open, the mortar moves in until there is one, and the cannon reaches 70 m round it.
## state.bases {} or {"depot": {"held": "them"|"ours","x","y": its corner cell,"flip": the gate looks north,"free": an old save where the camp doesn't need it,
##   "hp": [one number for each of PARTS, -1 = only rock there],"v": goes up when something falls,"marks": [{"i": part or -1,"at","pid","until"}],
##   "t0": when the raid began or 0,"took": seconds it lasted,"plan": PLAN,
##   "order": [the bell that is first, second ..],"rung": how many are right so far,"clues": [places whose plaque was read],
##   "boss": "" | "up" | "dead","bfid": who he is while he is up,"got": the phase he starts in on the next try,"ward": his armour falls by itself then, or 0,"out": once it is yours, when whoever is inside is put out}}
## The plan itself is in PARTS, so the state stays small and a guest can work out everything. hid.raid is the host's own. All numbers are first guesses.

const Halls := preload("res://sim/halls.gd")
const ID := "depot"
const REGION := "hills"
const PLAN := 3                       # goes up when PARTS changes: loaded turns the depots of older saves into this one
const SIZE := Vector2i(18, 14)        # cells
const GATE := Vector2(9, 14)          # the middle of the gate, for spot()
## What stands where: [kind, cells]. Outside (see inner) from the corner, with the gate looking south: a yard with two guns, and the building, all of it "steel" but for the front door.
## Inside from the corner of Halls.AREA. "steel" never breaks. A "door" falls to any blow, and its own people walk through it. The "vault" door is the ballroom's
const PARTS := [
	["wall", Rect2i(0, 13, 2, 1)], ["wall", Rect2i(5, 13, 3, 1)], ["wall", Rect2i(10, 13, 3, 1)], ["wall", Rect2i(16, 13, 2, 1)],
	["wall", Rect2i(0, 10, 1, 3)], ["wall", Rect2i(17, 10, 1, 3)], ["wall", Rect2i(2, 13, 3, 1)], ["wall", Rect2i(13, 13, 3, 1)],
	["steel", Rect2i(0, 0, 18, 9)], ["steel", Rect2i(0, 9, 8, 1)], ["steel", Rect2i(10, 9, 8, 1)],
	["door", Rect2i(31, 44, 2, 1)], ["door", Rect2i(23, 49, 1, 2)], ["door", Rect2i(40, 49, 1, 2)],
	["gate", Rect2i(8, 13, 2, 1)],
	["gun", Rect2i(4, 11, 1, 1)], ["gun", Rect2i(13, 11, 1, 1)], ["gun", Rect2i(55, 35, 1, 1)],
	["spawner", Rect2i(11, 35, 1, 1)], ["spawner", Rect2i(59, 32, 1, 1)], ["spawner", Rect2i(20, 46, 1, 1)],
	["core", Rect2i(31, 4, 2, 2)],
	["bell", Rect2i(25, 34, 1, 1)], ["bell", Rect2i(29, 32, 1, 1)], ["bell", Rect2i(34, 32, 1, 1)], ["bell", Rect2i(38, 34, 1, 1)],
	["door", Rect2i(10, 44, 2, 1)], ["door", Rect2i(51, 44, 2, 1)],
	["blast", Rect2i(8, 9, 2, 1)],
	["door", Rect2i(6, 29, 2, 1)], ["door", Rect2i(56, 29, 2, 1)], ["door", Rect2i(21, 36, 1, 2)], ["door", Rect2i(42, 36, 1, 2)],
	["vault", Rect2i(30, 29, 4, 1)],
	["gun", Rect2i(56, 17, 1, 1)],
	["crate", Rect2i(56, 9, 1, 1)]]
const CORE := 21                      # places in PARTS
const BELL := 22                      # the first of the four
const FRONT := 28                     # the building's front door
const VAULT := 33
const CRATE := 35
const HP := {"wall": 900.0, "gate": 900.0, "gun": 480.0, "spawner": 720.0, "core": 600.0, "door": 260.0, "vault": 1.0, "bell": 1.0, "crate": 200.0, "steel": 1.0, "blast": 480.0}
const NAMES := {"wall": "Wall", "gate": "Gate", "gun": "Gun", "spawner": "Spawner", "core": "Core", "door": "Door", "vault": "Ballroom door", "bell": "Bell", "crate": "Strongbox", "steel": "Building", "blast": "Front door"}
const ROOMS := Halls.ROOMS
const BY_HAND := {"wall": 0.4, "blast": 0.06}      # what a fighter's blow does to what is made for shells. The front door gives in at last, so nobody without shells is stuck
## The ballroom's boss
const BOSS := "foreman"
const BOSS_TOUGH := 0.75              # of the health he has elsewhere
const BOSS_XP := 0.3
const BOSS_AT := Vector2(32.0, 13.0)
const WARD := 30.0                    # seconds his armour lasts when no shell comes
const WARD_STUN := 6.0                # seconds he staggers when a shell breaks it
const WARDS := [2, 3]                 # the phases that begin with it
const RING := 0.7                     # seconds before the same bell rings again
const OUT := 25.0                     # seconds after the core falls until whoever is still inside stands in the yard
const MORE_CORE := 0.5                # the core and the gate take this much more for each fighter past the first
## Where it may stand
const NEAR := 30.0                    # metres from the lair to its middle at least. It likes to be as near as the cannon's reach lets it (5.14)
const CORNER := 18.0                  # and from the lair to its nearest corner
const WEST := 4                       # cells it keeps from the border to the Lowlands
const NORTH := 12.0                   # it likes a gate to the south: walking up to it, the whole of it is on the screen
const ROCKS := 12                     # cells of rock it may lie over (never under a gate, gun, spawner or the core)
const CUT_OFF := 8                    # open cells outside it that may lose their way to the rest of the hills
## Its people
const WAKES := 32.0                   # metres from its walls at which it notices a fighter
const RESTS := 60.0                   # nobody nearer than this for RESTS_AFTER seconds: the living go back in and the core mends
const RESTS_AFTER := 15.0
## [kind, spot, room it waits in or -1 for the yard, a tougher one]. Those in a room are met when it opens
const GARRISON := [["thug", Vector2(6.5, 11.5), -1, false], ["thug", Vector2(11.5, 11.5), -1, false], ["enforcer", Vector2(9.0, 10.8), -1, false],
	["thug", Vector2(29.0, 47.0), 0, false], ["thug", Vector2(35.0, 47.0), 0, false],
	["thug", Vector2(8.0, 49.5), 1, false], ["thug", Vector2(13.0, 49.5), 1, false], ["enforcer", Vector2(11.0, 48.5), 1, false],
	["spitter", Vector2(7.0, 36.0), 2, false], ["stalker", Vector2(13.0, 38.0), 2, false], ["crawler", Vector2(9.0, 33.0), 2, false],
	["thug", Vector2(50.0, 48.0), 3, false], ["enforcer", Vector2(54.0, 49.5), 3, false],
	["spitter", Vector2(50.0, 38.0), 4, false], ["thug", Vector2(56.0, 38.0), 4, false],
	["enforcer", Vector2(28.0, 37.0), 5, false], ["thug", Vector2(36.0, 37.0), 5, false],
	["stalker", Vector2(7.0, 17.0), 6, false], ["spitter", Vector2(8.0, 12.5), 6, false],
	["enforcer", Vector2(56.5, 13.0), 7, true],
	# the crowd (a fifth entry): a blow or two each, and they walk about until they see somebody. The rest come at once
	["thug", Vector2(27.0, 50.3), 0, false, true], ["thug", Vector2(37.0, 50.3), 0, false, true], ["crawler", Vector2(26.5, 47.4), 0, false, true], ["crawler", Vector2(37.5, 47.4), 0, false, true],
	["thug", Vector2(7.5, 50.0), 1, false, true], ["thug", Vector2(10.5, 50.2), 1, false, true], ["thug", Vector2(16.5, 50.6), 1, false, true], ["thug", Vector2(19.5, 48.5), 1, false, true], ["thug", Vector2(5.5, 50.0), 1, false, true], ["thug", Vector2(14.5, 47.4), 1, false, true],
	["crawler", Vector2(5.0, 37.0), 2, false, true], ["crawler", Vector2(11.5, 37.5), 2, false, true], ["crawler", Vector2(15.5, 39.0), 2, false, true], ["crawler", Vector2(8.5, 36.0), 2, false, true], ["crawler", Vector2(18.5, 36.5), 2, false, true], ["crawler", Vector2(7.5, 41.0), 2, false, true], ["needler", Vector2(13.5, 35.5), 2, false, true], ["crawler", Vector2(17.0, 33.0), 2, false, true],
	["thug", Vector2(47.0, 49.0), 3, false, true], ["thug", Vector2(52.0, 48.5), 3, false, true], ["thug", Vector2(56.0, 50.5), 3, false, true], ["crawler", Vector2(44.0, 49.5), 3, false, true], ["crawler", Vector2(52.0, 51.0), 3, false, true],
	["thug", Vector2(45.5, 38.0), 4, false, true], ["thug", Vector2(51.0, 35.5), 4, false, true], ["thug", Vector2(59.0, 36.0), 4, false, true], ["needler", Vector2(53.0, 38.5), 4, false, true], ["crawler", Vector2(49.0, 40.5), 4, false, true], ["crawler", Vector2(58.0, 40.5), 4, false, true], ["thug", Vector2(47.5, 42.5), 4, false, true],
	["thug", Vector2(27.0, 35.5), 5, false, true], ["thug", Vector2(37.0, 34.5), 5, false, true], ["needler", Vector2(25.0, 38.0), 5, false, true], ["needler", Vector2(38.5, 38.3), 5, false, true], ["thug", Vector2(29.5, 38.2), 5, false, true], ["thug", Vector2(34.5, 38.2), 5, false, true],
	["needler", Vector2(10.5, 17.5), 6, false, true], ["crawler", Vector2(4.5, 13.5), 6, false, true], ["crawler", Vector2(10.5, 25.0), 6, false, true], ["needler", Vector2(5.0, 25.0), 6, false, true], ["crawler", Vector2(4.5, 21.3), 6, false, true],
	["thug", Vector2(53.0, 13.5), 7, false, true], ["thug", Vector2(58.5, 21.5), 7, false, true], ["thug", Vector2(56.5, 24.5), 7, false, true], ["needler", Vector2(56.5, 20.0), 7, false, true],
	["thug", Vector2(24.5, 8.3), 8, false, true], ["thug", Vector2(39.5, 8.3), 8, false, true], ["thug", Vector2(24.5, 18.5), 8, false, true], ["thug", Vector2(39.5, 18.5), 8, false, true], ["thug", Vector2(28.0, 25.0), 8, false, true], ["thug", Vector2(36.0, 25.0), 8, false, true], ["thug", Vector2(21.5, 24.0), 8, false, true], ["thug", Vector2(42.5, 24.0), 8, false, true],
	["thug", Vector2(2.6, 11.6), -1, false, true], ["thug", Vector2(15.4, 11.6), -1, false, true], ["thug", Vector2(5.6, 11.9), -1, false, true], ["thug", Vector2(12.6, 11.9), -1, false, true]]
const CROWD_HP := 0.3
const CROWD_XP := 0.25                # so many of them are no farm
const SENDS := ["crawler", "thug", "crawler", "spitter", "crawler", "stalker"]      # what the spawners send, in turn
const SEND_EVERY := 13.0              # seconds for each spawner
const SEND_FIRST := 3.0               # after it woke
const SENT_MOST := 4                  # sent ones on their feet at once
const SENT_MORE := 2                  # more for each fighter past the first
const WAVE := ["thug", "thug"]         # come with his armour
const XP_FIRST := 24                  # sent creatures that pay whole experience. The rest pay LATER: nobody farms the depot
const LATER := 0.1
const SORTIE_EVERY := 45.0            # shelled while nobody is at the walls: some come out for the mortar
const SORTIE := ["crawler", "crawler", "thug"]
const SORTIE_AFTER := 25.0            # seconds a shell is remembered
## Its guns
const GUN_FAR := 24.0                 # metres
const GUN_EVERY := 5.5
const GUN_AIM := 1.1                  # seconds between the warning line and the shot
const GUN_SHOT := "ball"              # Attacks.SHOTS
## Your guns
const MARK_TIME := 45.0               # seconds a pinged target stays marked
const MARK_MOST := 5
const SNAP := 3.5                     # metres from a part that still mean that part
const ROUND_IT := 10.0                # and pings on open ground this near its walls count too
const JOB := 4                        # shells a ping asks for. Pinging again asks again
const MORTAR_SAFE := 30.0             # metres from its walls: a mortar stands no nearer while the depot is theirs
const MORTAR_REACH := 8.0             # from the mortar, to man it
## What it is worth
const GROUND := 16.0                  # metres from its middle: the mortar's ground once it is yours, until there is a camp
const BOX_PAY := 1200                 # the strongbox in the treasury: this, a weapon with traits for a class that plays, and shells
const BOX_SHELLS := 12
const PAY := 3000
const XP := 150.0
const GOODS := {"steel": 20, "shell": 12, "ration": 6}

static var _found := {}               # seed -> the place in a new game
static var _at := {}                  # cell of the plan -> its part


# ---------------------------------------------------------------- reading it. Everything here works on a guest's state

static func base(state: Dictionary) -> Dictionary:
	var all: Variant = state.get("bases", {})
	return all.get(ID, {}) if all is Dictionary else {}


## It is there and still theirs.
static func stands(state: Dictionary) -> bool:
	return base(state).get("held", "") == "them"


static func ours(state: Dictionary) -> bool:
	return base(state).get("held", "") == "ours"


## The siege camp has to wait for the depot.
static func needed(state: Dictionary) -> bool:
	return stands(state) and not base(state).get("free", false)


## Its middle in metres, INF without one.
static func middle(state: Dictionary) -> Vector2:
	var b := base(state)
	return Vector2.INF if b.is_empty() else (Vector2(b.x, b.y) + Vector2(SIZE) * 0.5) * Defs.CELL


## Its whole ground in metres.
static func ground(b: Dictionary) -> Rect2:
	return Rect2(Vector2(b.x, b.y) * Defs.CELL, Vector2(SIZE) * Defs.CELL)


## Metres from its walls, 0 inside.
static func off(b: Dictionary, at: Vector2) -> float:
	if Halls.has(at):
		return 0.0
	var r := ground(b)
	return at.distance_to(at.clamp(r.position, r.end))


## Is this part inside the building?
static func inner(i: int) -> bool:
	return i >= 11 and i <= 13 or i >= 17 and i != FRONT


## The cells of one part on the land, or in the place that is the inside.
static func cells(b: Dictionary, i: int) -> Rect2i:
	var r: Rect2i = PARTS[i][1]
	if inner(i):
		return Rect2i(Halls.AREA.position + r.position, r.size)
	return Rect2i(int(b.x) + r.position.x, int(b.y) + (SIZE.y - r.end.y if b.get("flip", false) else r.position.y), r.size.x, r.size.y)


static func rect(b: Dictionary, i: int) -> Rect2:
	var r := cells(b, i)
	return Rect2(Vector2(r.position) * Defs.CELL, Vector2(r.size) * Defs.CELL)


static func at_of(b: Dictionary, i: int) -> Vector2:
	return rect(b, i).get_center()


## A spot of the plan (in cells, gate to the south) in metres on the land.
static func spot(b: Dictionary, p: Vector2) -> Vector2:
	return Vector2(int(b.x) + p.x, int(b.y) + (SIZE.y - p.y if b.get("flip", false) else p.y)) * Defs.CELL


## The way out of the gate.
static func out_way(b: Dictionary) -> Vector2:
	return Vector2.UP if b.get("flip", false) else Vector2.DOWN


static func kind(i: int) -> String:
	return PARTS[i][0]


static func alive(b: Dictionary, i: int) -> bool:
	return b.get("held", "") == "them" and i >= 0 and i < b.hp.size() and float(b.hp[i]) > 0.0


## How many of each kind (HP) still stand
static func left(b: Dictionary) -> Dictionary:
	var out := {}
	for k: String in HP:
		out[k] = 0
	for i in PARTS.size():
		if alive(b, i):
			out[PARTS[i][0]] += 1
	return out


## The part standing on this cell that nobody can walk through, or -1. Spawners can be walked over like nests.
static func solid(state: Dictionary, c: Vector2i) -> int:
	var b := base(state)
	if b.get("held", "") != "them":
		return -1
	var p := c - Vector2i(b.x, b.y)
	if Halls.AREA.has_point(c):
		p = c - Halls.AREA.position + INSIDE
	elif not Rect2i(Vector2i.ZERO, SIZE).has_point(p):
		return -1
	elif b.get("flip", false):
		p.y = SIZE.y - 1 - p.y
	var i: int = _plan().get(p, -1)
	return i if i >= 0 and PARTS[i][0] != "spawner" and alive(b, i) else -1


const INSIDE := Vector2i(1000, 0)      # keeps the cells inside apart from those outside in _at

static func _plan() -> Dictionary:
	if _at.is_empty():
		for i in PARTS.size():
			var r: Rect2i = PARTS[i][1]
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					_at[Vector2i(x, y) + (INSIDE if inner(i) else Vector2i.ZERO)] = i
	return _at


## Does this kind stop its own people too? They walk through their doors and over their spawners.
static func stops(k: String) -> bool:
	return not k in ["gate", "door", "spawner"]


## Under the roof, or never to be broken: shells do nothing to it.
static func roofed(i: int) -> bool:
	return inner(i) or PARTS[i][0] == "steel"


## What the player is told who wants a shell on it.
static func roof_says(i: int) -> String:
	return "Shells can't hurt the core. Break it by hand" if i == CORE else "The roof stops shells. Break in and do it by hand" if inner(i) else "Aim at the front door. The building is too thick"


## May a cannon shell come down on this spot inside? Only through the glass roof of the ballroom, once somebody has opened it.
static func glass(state: Dictionary, at: Vector2) -> bool:
	var b := base(state)
	return b.get("held", "") == "them" and Halls.room_at(at) == Halls.BALL and not alive(b, VAULT)


## A room's floor in metres.
static func room(_b: Dictionary, n: int) -> Rect2:
	return Halls.room(n)


## The room a spot in metres is in, -1 = none.
static func room_at(_b: Dictionary, at: Vector2) -> int:
	return Halls.room_at(at) if Halls.has(at) else -1


## Is one of its doors gone?
static func opened(b: Dictionary, n: int) -> bool:
	return b.get("hp", []).size() > CORE and (n == Halls.FOYER and float(b.hp[FRONT]) == 0.0 or ROOMS[n].doors.any(func(i: int) -> bool: return float(b.hp[i]) == 0.0))


## The step in front of the building's door, where you come out.
static func porch(b: Dictionary) -> Vector2:
	return at_of(b, FRONT) + out_way(b) * 3.2


## The part at or near a spot, or -1. Guns, spawners and the core win over the walls round them.
static func part_at(b: Dictionary, at: Vector2, reach := SNAP) -> int:
	var best := -1
	var near := reach
	for i in PARTS.size():
		if not alive(b, i):
			continue
		var r := rect(b, i)
		var d := at.distance_to(at.clamp(r.position, r.end))
		if d < near or d <= 0.0 or (d <= near and best >= 0 and PARTS[best][0] in ["wall", "steel"]):
			near = d
			best = i
	return best


## What everything that strikes things standing still needs to know: {"b<i>": {"x","y","hp","hx","hy": half its size in metres}}
static func stones(state: Dictionary) -> Dictionary:
	var out := {}
	var b := base(state)
	if b.get("held", "") != "them":
		return out
	for i in PARTS.size():
		if float(b.hp[i]) > 0.0 and PARTS[i][0] != "steel":      # that only stops them
			var r := rect(b, i)
			var c := r.get_center()
			out["b%d" % i] = {"x": c.x, "y": c.y, "hp": b.hp[i], "hx": r.size.x * 0.5, "hy": r.size.y * 0.5}
	return out


## One short line on how it stands and what comes next, for the screen and the venture panel.
static func line(state: Dictionary) -> String:
	var b := base(state)
	if b.is_empty():
		return ""
	if b.held == "ours":
		return "The ore depot is yours"
	if alive(b, FRONT):
		var n := left(b)
		if n.gate > 0 and n.wall >= _walls(b):
			return "Break in through the gate or a wall"
		return "Shell the front door, %d%% left" % ceili(float(b.hp[FRONT]) / HP.blast * 100.0)
	if b.get("boss", "") == "dead":
		return "Break the core, %d%% left" % ceili(float(b.hp[CORE]) / HP.core * 100.0)
	if float(b.get("ward", 0.0)) > 0.0:
		return "Call the cannon on the Foreman"
	if not alive(b, VAULT):
		return "Beat the Foreman in the ballroom"
	return "Bells: " + order_line(b)


## The order of the bells as far as anybody has read it: "Crown, ?, Key, ?"
static func order_line(b: Dictionary) -> String:
	var out := []
	for k in Halls.PLACES.size():
		out.append(String(Halls.SIGNS[int(b.order[k])]).capitalize() if k in b.clues else "?")
	return ", ".join(out)


static func _walls(b: Dictionary) -> int:
	var n := 0
	for i in PARTS.size():
		n += 1 if PARTS[i][0] == "wall" and float(b.hp[i]) >= 0.0 else 0
	return n


## "" = a siege camp with its middle here is fine as far as the depot goes.
static func camp_no(state: Dictionary, _mid: Vector2) -> String:
	var b := base(state)
	if b.is_empty() or b.get("free", false):
		return ""
	return "" if b.held == "ours" else "Take the ore depot first. It guards the way to the lair"


## "" = a mortar without a camp may stand here: in range of the depot while it is theirs, on its ground once it is yours.
static func mortar_no(state: Dictionary, mid: Vector2) -> String:
	var b := base(state)
	if b.is_empty():
		return "Mortars stand within %d m of your siege camp" % int(Checks.CAMP_GROUND)
	if b.held == "ours":
		return "" if mid.distance_to(middle(state)) <= GROUND else "Mortars stand by the camp or on the ground of the ore depot"
	if off(b, mid) < MORTAR_SAFE:
		return "Too close to the ore depot. Stay %d m away" % int(MORTAR_SAFE)
	return "" if mid.distance_to(middle(state)) <= SimSiege.MORTAR_RANGE else "Too far from the ore depot: within %d m of it" % int(SimSiege.MORTAR_RANGE)


## A building's cells against the depot while it stands, one cell of room round it.
static func in_way(state: Dictionary, r: Rect2i) -> bool:
	return stands(state) and r.intersects(Rect2i(Vector2i(base(state).x, base(state).y), SIZE).grow(1))


## Nobody buys this plot: the depot's ground is kept for the mortar until the hills are won.
static func keeps(state: Dictionary, cx: int, cy: int) -> bool:
	var b := base(state)
	return not b.is_empty() and state.get("regions", {}).get(REGION, {}).get("held", "") == "boss" \
		and Rect2i(cx * Defs.CLAIM, cy * Defs.CLAIM, Defs.CLAIM, Defs.CLAIM).intersects(Rect2i(Vector2i(b.x, b.y), SIZE))


## The company's mortar, or 0.
static func mortar_of(state: Dictionary, cid: int) -> int:
	for bid: int in state.builds:
		if state.builds[bid].kind == "mortar" and state.builds[bid].cid == cid:
			return bid
	return 0


static func _reaches(state: Dictionary, pid: int, at: Variant, far: float) -> bool:
	var f = state.get("fighters", {}).get(pid)
	return at is Vector2 and f is Dictionary and not f.get("down", false) and Vector2(f.x, f.y).distance_to(at) <= far


## "" = this player may aim the mortar at the depot from the map now.
static func can_aim(state: Dictionary, pid: int) -> String:
	if not Sim.together(state) or not stands(state):
		return "There is nothing for the mortar to aim at"
	var cid := Sim.firm(state, pid)
	var bid := mortar_of(state, cid)
	if bid == 0:
		return "You have no mortar"
	if not _reaches(state, pid, Sim.build_pos(state.builds[bid]), MORTAR_REACH):
		return "Stand by the mortar to aim it"
	return "" if shells(state, cid) > 0 else "The mortar needs shells. The factory makes them"


## Shells the mortar can fire: the camp's, or storage's as long as there is no camp.
static func shells(state: Dictionary, cid: int) -> int:
	var camp := Checks.camp_bid(state, cid)
	var from: Dictionary = state.builds[camp].store if camp != 0 else state.companies.get(cid, {}).get("stock", {})
	return int(from.get("shell", 0))


# ---------------------------------------------------------------- finding its place

## Is every part of a depot here in reach of the headquarters cannon?
static func reached(b: Dictionary, home: Vector2) -> bool:
	for i in PARTS.size():
		if not inner(i) and at_of(b, i).distance_to(home) > SimSiege.CANNON_FAR:
			return false
	return true


## Where the headquarters stands, or will stand in a new game.
static func home_of(state: Dictionary) -> Vector2:
	for cid: int in state.get("companies", {}):
		var at: Variant = SimSiege.hq_at(state, cid)
		if at != null:
			return at
	return (Vector2(Defs.HQ_CLAIMS[0] * Defs.CLAIM + Vector2i(2, 2)) + Vector2(Defs.BUILDS.hq.size) * 0.5) * Defs.CELL


## {} or {"x","y","flip"}: picked from the land as it is. In reach of the cannon (5.14), clear of the lair, the ramps and the water, and nothing is cut off
## from the rest by it.
static func find(world: World, state := {}) -> Dictionary:
	var home := home_of(state)
	var claims: Dictionary = state.get("claims", {})
	var mine := func(r: Rect2i) -> bool:
		for k: String in claims:
			var p := k.split(",")
			if r.intersects(Rect2i(int(p[0]) * Defs.CLAIM, int(p[1]) * Defs.CLAIM, Defs.CLAIM, Defs.CLAIM)):
				return true
		for b: Dictionary in state.get("builds", {}).values():
			if r.grow(1).intersects(Rect2i(Vector2i(b.x, b.y), Defs.BUILDS[b.kind].size)):
				return true
		return false
	var lair := World.lair(REGION)
	var hills := Rect2i(Defs.REGION.x * Defs.CLAIM, 0, World.OLD.x, World.OLD.y)
	var list := []
	for y in range(hills.position.y + 24, hills.position.y + 48 - SIZE.y + 1):
		for x in range(hills.position.x + WEST, hills.position.x + 60):
			var r := Rect2i(x, y, SIZE.x, SIZE.y)
			var mid := (Vector2(r.position) + Vector2(SIZE) * 0.5) * Defs.CELL
			var d := mid.distance_to(lair)
			if d < NEAR or lair.distance_to(lair.clamp(Vector2(r.position) * Defs.CELL, Vector2(r.end) * Defs.CELL)) < CORNER:
				continue
			var flip := mid.y > lair.y
			if absf(mid.y - lair.y) < 5.0:                 # the middle of the valley is the road
				continue
			if not reached({"x": x, "y": y, "flip": flip}, home):
				continue
			var rocks := _rocks(world, r)
			if rocks < 0 or rocks > ROCKS or mine.call(r):
				continue
			var score := float(rocks) + d * 0.3 + (NORTH if flip else 0.0)
			for n: Dictionary in world.nests:
				score += 8.0 if Rect2(Vector2(r.position), Vector2(SIZE)).grow(3.0).has_point(n.at / Defs.CELL) else 0.0
			score -= absf(mid.y - lair.y) * 0.5             # as near the cliff as it goes, out of the way
			list.append([score, x, y, flip])
	list.sort()
	for e: Array in list:
		var b := {"x": e[1], "y": e[2], "flip": e[3]}
		if _fits(world, b, hills):
			return b
	return {}


## Cells of rock under it, or -1 where a ramp or water is.
static func _rocks(world: World, r: Rect2i) -> int:
	var n := 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if world.way_up(x, y) or world.water(x, y) or (world.steep(x, y) and not world.blocked(x, y)):
				return -1
			n += 1 if world.blocked(x, y) else 0
	return n


static func _fits(world: World, b: Dictionary, hills: Rect2i) -> bool:
	var solids := {}
	for i in PARTS.size():
		if inner(i):
			continue
		var r := cells(b, i)
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				if not PARTS[i][0] in ["wall", "steel"] and world.blocked(x, y):
					return false
				if PARTS[i][0] in ["wall", "gate", "steel", "blast"]:
					solids[Vector2i(x, y)] = true
	# the way from the Lowlands as it is, and with the depot in it
	var from := Vector2i(hills.position.x, World.lair_claim(REGION).y * Defs.CLAIM + 4)
	while from.x < hills.end.x and world.blocked(from.x, from.y):
		from.x += 1
	var was := _walk(world, hills, from, {})
	var now := _walk(world, hills, from, solids)
	var box := Rect2i(Vector2i(b.x, b.y), SIZE)
	var lost := 0
	for c: Vector2i in was:
		if not now.has(c) and not box.has_point(c):
			lost += 1
			if lost > CUT_OFF:
				return false
	var door := Vector2i((spot(b, GATE + Vector2(0.0, 0.5)) / Defs.CELL).floor())      # the ground before the gate is reached
	for k in range(1, 5):                 # and a clear way up to it
		if world.blocked(door.x, door.y + (-k if b.get("flip", false) else k)):
			return false
	if not now.has(door):
		return false
	var steel := {}
	for i in PARTS.size():
		if not inner(i) and PARTS[i][0] in ["wall", "steel"]:
			var r := cells(b, i)
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					steel[Vector2i(x, y)] = true
	var inside := _walk(world, box, Vector2i((spot(b, GATE + Vector2(-0.5, -1.5)) / Defs.CELL).floor()), steel)      # and everything in it from the gate, through the doors alone
	for i in PARTS.size():
		if not inner(i) and not PARTS[i][0] in ["wall", "steel"] and not inside.has(cells(b, i).position):
			return false
	return true


static func _walk(world: World, box: Rect2i, from: Vector2i, solids: Dictionary) -> Dictionary:
	var seen := {}
	if world.blocked(from.x, from.y):
		return seen
	var todo: Array[Vector2i] = [from]
	seen[from] = true
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in Checks.SIDES:
			var q := c + d
			if box.has_point(q) and not seen.has(q) and not world.blocked(q.x, q.y) and not solids.has(q):
				seen[q] = true
				todo.append(q)
	return seen


## Puts the depot into a game. free: the camp of this company doesn't wait for it.
static func begin(sim: Sim, free := false) -> void:
	var s := sim.state
	s.bases = {}
	var place := {}
	if s.claims.is_empty() and s.builds.is_empty():
		if not _found.has(s.seed):
			_found[s.seed] = find(sim.world)
		place = _found[s.seed]
	else:
		place = find(sim.world, s)
	if place.is_empty():                  # no room anywhere: this game goes on without one, and camps as before
		return
	var b := {"held": "them", "x": place.x, "y": place.y, "flip": place.flip, "free": free, "hp": [], "v": 1, "marks": [], "t0": 0.0, "took": 0.0, "plan": PLAN,
		"order": _shuffled(int(s.seed)), "rung": 0, "clues": [], "boss": "", "bfid": 0, "ward": 0.0}
	for i in PARTS.size():
		var r := cells(b, i)
		var open := false
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				open = open or not sim.world.blocked(x, y)
		b.hp.append(float(HP[PARTS[i][0]]) if open else -1.0)
	s.bases[ID] = b
	var box := ground(b).grow(Defs.CELL)
	for id: int in s.nests:                # a nest under it never was
		var n: Dictionary = s.nests[id]
		if box.has_point(Vector2(n.x, n.y)):
			n.merge({"hp": 0.0, "left": 0, "again": 1.0e12, "gone": true}, true)
	sim.hid.erase("raid")
	sim._road_new = true


## The four bells in the order they have to ring, another one for every seed.
static func _shuffled(from: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([from, "bells"])
	var left_ := range(Halls.SIGNS.size())
	var out := []
	while not left_.is_empty():
		out.append(left_.pop_at(rng.randi_range(0, left_.size() - 1)))
	return out if out != range(Halls.SIGNS.size()) else [2, 0, 3, 1]      # never simply from left to right


## After a load, before SimSiege.loaded. A game from before the depot gets one: a company that ever had a siege camp keeps the old rule for it
## (the depot is there to be raided, no more), and hills that are won stay as they are.
static func loaded(sim: Sim) -> void:
	var s := sim.state
	if not s.get("bases") is Dictionary or s.bases.has("old"):
		var held := String(s.get("bases", {}).get("old", "")) if s.get("bases") is Dictionary else ""      # the land under it is new, see moved
		var was_free: bool = s.get("bases") is Dictionary and s.bases.get("free", false)
		s.bases = {}
		var r: Dictionary = s.regions.get(REGION, {})
		if r.get("held", "") != "boss":
			return
		var past: bool = int(r.get("camps", 0)) > 0 or int(r.get("fails", 0)) > 0 or not SimSiege.waiting(s).is_empty() or not s.siege.is_empty()
		for b: Dictionary in s.builds.values():
			past = past or b.kind in ["camp", "mortar"]
		begin(sim, was_free or (past and held == ""))
		if held == "ours" and s.bases.has(ID):
			s.bases[ID].held = "ours"
	var old := base(s)
	if not old.is_empty() and int(old.get("plan", 1)) != PLAN:      # one from before the rooms (5.17), or before the inside was a place of its own (6.2)
		if old.held == "them":            # the new one is bigger, so it looks for a place of its own, and a raid that had begun starts over
			begin(sim, old.get("free", false))
		else:                             # its middle stays where it was
			if int(old.get("plan", 1)) < 2:
				old.x = int(old.x) - (SIZE.x - 12) / 2
				old.y = int(old.y) - (SIZE.y - 9) / 2
			old["plan"] = PLAN
	if stands(s) and s.bases[ID].t0 <= 0.0 and not reached(s.bases[ID], home_of(s)) and not s.companies.keys().any(func(cid: int) -> bool: return mortar_of(s, cid) != 0):
		var was: Dictionary = s.bases      # 5.14: one from before that nobody has touched yet comes into the cannon's reach
		begin(sim, was[ID].get("free", false))
		if not s.bases.has(ID):
			s.bases = was
	if s.bases.has(ID):
		s.bases[ID].marks = []
		s.bases[ID].erase("out")
		s.bases[ID]["ward"] = 0.0
		s.bases[ID]["bfid"] = 0
		if s.bases[ID].get("boss", "") == "up":      # nobody is in there in a game that was just opened: he waits again
			s.bases[ID].boss = ""
	Sim.Spoils.loaded(sim)
	for k: String in ["jobs", "fix", "fell"]:
		sim.hid.get("raid", {}).erase(k)
	for fid: int in s.foes.keys():         # its people go back in: nobody is near in a game that was just opened
		if s.foes[fid].has("base"):
			s.foes.erase(fid)
	for k: String in ["fids", "awake", "alone", "open", "met"]:      # so they come out again for whoever walks up next
		sim.hid.get("raid", {}).erase(k)


## The land has changed under a save (Sim._new_hills): loaded finds the depot a new place, and it stays with whoever has it.
static func moved(sim: Sim) -> void:
	var b := base(sim.state)
	if not b.is_empty():
		sim.state.bases = {"old": b.held, "free": b.get("free", false)}


# ---------------------------------------------------------------- the host's part

static func _h(sim: Sim) -> Dictionary:
	var h: Dictionary = sim.hid.get_or_add("raid", {})
	h.merge({"fids": [], "dead": [], "send": {}, "guns": {}, "n": 0, "alone": 0.0, "awake": false, "shelled": -999.0, "sortie": 0.0, "warp": {}, "rang": {}, "jobs": [], "by": {}, "shells": 0, "told": -99.0, "open": {}, "met": {}, "said": {}})
	return h


## Players at work who stand: {pid: Vector2}
static func _people(sim: Sim) -> Dictionary:
	return SimNests._people(sim, true)


static func _more(sim: Sim, b: Dictionary) -> int:
	var n := 0
	for at: Vector2 in _people(sim).values():
		n += 1 if off(b, at) < RESTS else 0
	return maxi(0, n - 1)


## From SimSiege.step, ten times a second.
static func step(sim: Sim, dt: float) -> void:
	var s := sim.state
	var b := base(s)
	_doorway(sim, b)
	if b.get("held", "") != "them" or sim.foes == null:
		return
	if s.regions.get(REGION, {}).get("held", "") != "boss":      # the Warden fell first: nobody is left to hold it
		_yours(sim, b)
		return
	var h := _h(sim)
	var t: float = s.t
	if not b.marks.is_empty():
		b.marks = b.marks.filter(func(m: Dictionary) -> bool: return t < float(m.until) and (int(m.i) < 0 or alive(b, int(m.i))))
	h.jobs = h.jobs.filter(func(j: Dictionary) -> bool: return int(j.left) > 0 and t < float(j.until) and (int(j.i) < 0 or alive(b, int(j.i))))
	var people := _people(sim)
	var near := INF
	var who := 0
	for pid: int in people:
		var d := off(b, people[pid])
		if d < near:
			near = d
			who = pid
	h.fids = h.fids.filter(func(x: Array) -> bool: return _living(sim, h, x))
	if SimSiege.on(s):                    # while the Warden is fought the depot keeps its head down
		return
	if near > RESTS:
		h.alone += dt
		if h.alone >= RESTS_AFTER and (h.awake or b.hp[CORE] < HP.core):
			h.awake = false
			b.hp[CORE] = HP.core          # what else is broken stays broken
			b.bfid = 0
			b.ward = 0.0
			if b.boss == "up":
				b.boss = ""          # he waits for the next try
			h.open = {}
			h.met = {}
			for x: Array in h.fids:
				if x[1] != "out":
					s.foes.erase(x[0])
			h.fids = h.fids.filter(func(x: Array) -> bool: return x[1] == "out")
	else:
		h.alone = 0.0
	if near <= WAKES and not h.awake:
		h.awake = true
		if b.t0 <= 0.0:
			b.t0 = t
			sim.emit_event({"kind": "base", "what": "wake", "at": middle(s), "text": "The ore depot has seen you"})
		_meet(sim, b, h, -1, 0)
		var k := 0
		for i in PARTS.size():
			if PARTS[i][0] == "spawner":
				h.send[i] = t + SEND_FIRST + k * SEND_EVERY / 3.0
				k += 1
			elif PARTS[i][0] == "gun":
				h.guns[i] = {"next": t + 1.5 + k * 1.2, "fire": 0.0, "to": Vector2.ZERO}
				k += 1
	if h.awake:
		_rooms(sim, b, h, people)
		_clues(sim, b, people)
		_boss(sim, b, h)
	if h.awake and near <= RESTS:
		Sim.Mend.step(sim, b, h, dt)
		if near <= WAKES:
			_spawners(sim, b, h, who)
	if h.awake:
		_guns(sim, b, h, people)
	if near > WAKES and t - h.shelled < SORTIE_AFTER and t >= h.sortie:
		_sortie(sim, b, h)


## Whoever stands in the broken front door is inside, and whoever steps on the way out is in the yard. Their own machine moves them when it hears "warp".
static func _doorway(sim: Sim, b: Dictionary) -> void:
	var s := sim.state
	if b.is_empty() or not Sim.together(s):
		return
	var theirs: bool = b.held == "them"
	var late: bool = not theirs and s.t >= float(b.get("out", INF))
	if not theirs and not b.has("out"):
		return
	var warp: Dictionary = _h(sim).warp if theirs else sim.hid.get_or_add("raid_out", {})
	for pid: int in s.players:
		var at := sim.where(pid)
		if at == Vector2.INF or s.t < float(warp.get(pid, -9.0)):
			continue
		var to := Vector2.INF
		if Halls.has(at):
			if late or Rect2(Halls.spot(Halls.DOOR.position), Halls.DOOR.size * 2.0).has_point(at):
				to = porch(b) + Vector2(posmod(pid, 3) - 1, 0) * 1.4
		elif theirs and not alive(b, FRONT) and not sim.is_down(pid) and rect(b, FRONT).has_point(at):
			to = Halls.door() + Vector2(posmod(pid, 3) - 1, 0) * 1.6
		if to == Vector2.INF:
			continue
		warp[pid] = s.t + 1.5
		SimRift._warp(sim, pid, to)
	if late and s.t > float(b.out) + 6.0:
		b.erase("out")
		sim.hid.erase("raid_out")


## A room that somebody has walked into, or broken a door of while they stand near: whoever waits in it comes at them.
static func _rooms(sim: Sim, b: Dictionary, h: Dictionary, people: Dictionary) -> void:
	for n in ROOMS.size():
		if h.open.has(n) or not opened(b, n):
			continue
		var r := room(b, n)
		var who := 0
		var least := INF
		var inside := false
		for pid: int in people:
			var at: Vector2 = people[pid]
			if not Halls.has(at):
				continue
			var d := at.distance_to(at.clamp(r.position, r.end))
			inside = inside or d <= 0.0
			if d < least:
				least = d
				who = pid
		if who == 0 or not inside and (n == Halls.BALL or least > 7.0):
			continue
		h.open[n] = true
		_meet(sim, b, h, n, who)
		if n == Halls.BALL:
			_boss_up(sim, b, h, who)
		if not h.said.has(n):
			h.said[n] = true
			sim.emit_event({"kind": "base", "what": "room", "room": n, "at": r.get_center(), "pid": who, "name": ROOMS[n].name, "text": ROOMS[n].says})


# ---- the puzzle: plaques in four rooms say which bell of the music room is first, second, third and fourth

static func _clues(sim: Sim, b: Dictionary, people: Dictionary) -> void:
	for k in Halls.PLAQUES.size():
		if k in b.clues:
			continue
		var at := Halls.spot(Halls.PLAQUES[k][1])
		for pid: int in people:
			if people[pid].distance_to(at) <= Halls.READS and Halls.room_at(people[pid]) == Halls.PLAQUES[k][0]:
				b.clues.append(k)
				sim.emit_event({"kind": "base", "what": "clue", "at": at, "pid": pid, "place": k, "sign": int(b.order[k]), "left": Halls.PLAQUES.size() - b.clues.size(),
					"text": "%s: the %s. %s" % [Halls.PLACES[k], String(Halls.SIGNS[int(b.order[k])]).to_lower(), "%d plaque%s left" % [Halls.PLAQUES.size() - b.clues.size(), "" if b.clues.size() == Halls.PLAQUES.size() - 1 else "s"] if b.clues.size() < Halls.PLAQUES.size() else "Ring the bells"]})
				break


## Somebody strikes a bell.
static func _ring(sim: Sim, b: Dictionary, h: Dictionary, i: int, pid: int) -> void:
	var t: float = sim.state.t
	if t < float(h.rang.get(i, -9.0)) + RING or not alive(b, VAULT):
		return
	h.rang[i] = t
	var sign_ := i - BELL
	var right: bool = int(b.order[int(b.rung)]) == sign_
	var at := at_of(b, i)
	if right:
		b.rung = int(b.rung) + 1
	elif int(b.order[0]) == sign_:       # a wrong one starts over, and may be the first of the next try
		b.rung = 1
	else:
		b.rung = 0
	b.v = int(b.v) + 1
	sim.emit_event({"kind": "base", "what": "ring", "part": i, "at": at, "pid": pid, "sign": sign_, "right": right, "n": int(b.rung), "text": "" if right else "Wrong bell. Start again"})
	if not right:
		return                            # nothing worse: whoever has read no plaque may try them out
	if int(b.rung) >= Halls.SIGNS.size():
		b.hp[VAULT] = 0.0
		b.v = int(b.v) + 1
		sim.emit_event({"kind": "base", "what": "broken", "part": VAULT, "of": "vault", "at": at_of(b, VAULT), "pid": pid, "how": "bell", "left": 0, "text": "The ballroom is open"})


# ---- the ballroom

static func _boss_up(sim: Sim, b: Dictionary, h: Dictionary, who: int) -> void:
	if b.get("boss", "") != "":
		return
	var fid: int = sim.foes.sleep_boss(BOSS, Halls.spot(BOSS_AT), BOSS_TOUGH)
	var f: Dictionary = sim.state.foes[fid]
	f.lair = false                        # that word belongs to the Warden's
	f["base"] = true
	f["xp"] = BOSS_XP
	h.fids.append([fid, "boss"])
	var got := int(b.get("got", 1))       # the phase somebody has fought him down to stays his first, so nobody is stuck on him
	if got > 1:
		f.phase = got
		f.hp = f.max * float(sim.foes._phases(f)[got - 1])
	h["phase"] = got
	b.boss = "up"
	b.bfid = fid
	sim.foes._wake(fid, f)
	sim.emit_event({"kind": "base", "what": "boss", "at": Vector2(f.x, f.y), "pid": who, "fid": fid})


## His armour comes with his second and third phase. A cannon shell through the glass roof breaks it (shell), or it falls by itself after a while.
static func _boss(sim: Sim, b: Dictionary, h: Dictionary) -> void:
	if b.get("boss", "") != "up":
		return
	var s := sim.state
	var f = s.foes.get(int(b.bfid))
	if f == null or f.act == "dead":
		b.boss = "dead"
		b.ward = 0.0
		b.v = int(b.v) + 1
		sim.emit_event({"kind": "base", "what": "beaten", "at": at_of(b, CORE), "text": "The Foreman is down. Break the core"})
		return
	h["phase"] = mini(int(h.get("phase", 1)), int(f.phase))      # everybody fell and he is whole again: his armour comes back too
	if int(f.phase) > int(h.phase):
		h["phase"] = int(f.phase)
		b["got"] = maxi(int(b.get("got", 1)), int(f.phase))
		if int(f.phase) in WARDS:
			f["ward"] = 1.0
			b.ward = s.t + WARD
			for k in WAVE.size():
				_send(sim, h, WAVE[k], Halls.spot(Vector2(24.0 + k * 16.0, 7.0)), "w", 0)
			sim.emit_event({"kind": "base", "what": "ward", "at": Vector2(f.x, f.y), "fid": int(b.bfid), "t": WARD, "text": "Only shells break his armor. Hold the ping key on him: the cannon fires through the glass roof"})
	elif float(b.ward) > 0.0 and s.t >= float(b.ward):
		_unward(sim, b, f, false)


static func _unward(sim: Sim, b: Dictionary, f: Dictionary, shelled: bool) -> void:
	f.erase("ward")
	b.ward = 0.0
	if shelled:
		sim.foes.stagger(int(b.bfid), WARD_STUN)
	sim.emit_event({"kind": "base", "what": "unward", "at": Vector2(f.x, f.y), "fid": int(b.bfid), "shelled": shelled, "text": "His armor is broken. Hit him now" if shelled else "His armor has worn off"})


## The boss of the ballroom while he is up, else {}.
static func boss_of(state: Dictionary) -> Dictionary:
	var b := base(state)
	return state.get("foes", {}).get(int(b.get("bfid", 0)), {}) if b.get("boss", "") == "up" else {}


static func _meet(sim: Sim, b: Dictionary, h: Dictionary, n: int, who: int) -> void:
	for i in GARRISON.size():
		var g: Array = GARRISON[i]
		if g[2] != n or i in h.dead or h.met.has(i):
			continue
		h.met[i] = true
		var fid := _send(sim, h, g[0], spot(b, g[1]) if n < 0 else Halls.spot(g[1]), "g%d" % i, 0 if g.size() > 4 else who)
		if fid != 0 and g.size() > 4:
			var f: Dictionary = sim.state.foes[fid]
			f.max *= CROWD_HP
			f.hp = f.max
			f["xp"] = CROWD_XP
		if fid != 0 and g[3]:
			sim.foes.make_elite(fid, 1)


## Forgets a creature that is gone. One of the garrison that was killed stays dead.
static func _living(sim: Sim, h: Dictionary, x: Array) -> bool:
	var f = sim.state.foes.get(x[0])
	if f != null and f.act != "dead":
		return true
	if String(x[1]).begins_with("g"):
		h.dead.append(int(String(x[1]).substr(1)))
	return false


static func _send(sim: Sim, h: Dictionary, what: String, at: Vector2, from: String, who: int, target := 0) -> int:
	var spot_ := SimAnger._free(sim, at)
	var fid: int = sim.foes.spawn(what, spot_, target)
	if fid == 0:
		return 0
	var f: Dictionary = sim.state.foes[fid]
	f["base"] = true
	f.home = spot_
	if who != 0:
		f.dealt[who] = 0.0                 # it goes after whoever is nearest
	h.fids.append([fid, from])
	return fid


static func _spawners(sim: Sim, b: Dictionary, h: Dictionary, who: int) -> void:
	var s := sim.state
	var more := _more(sim, b)
	var there := sim.where(who)
	if there == Vector2.INF:
		return
	var inside := Halls.has(there)
	for i in PARTS.size():
		if PARTS[i][0] != "spawner" or not alive(b, i) or s.t < float(h.send.get(i, 0.0)):
			continue
		if not h.open.has(room_at(b, at_of(b, i))) if inside else i != 18 or not alive(b, FRONT):      # outside only one of them sends, and only out of the front door
			continue
		h.send[i] = s.t + SEND_EVERY / (1.0 + 0.35 * more)
		var on := 0
		for x: Array in h.fids:
			on += 1 if x[1] == "s" and Halls.has(Vector2(s.foes[x[0]].x, s.foes[x[0]].y)) == inside else 0
		if on >= (SENT_MOST if inside else 2) + SENT_MORE * more or s.foes.size() > 60:
			continue
		var at := at_of(b, i) if inside else porch(b)
		var fid := _send(sim, h, SENDS[int(h.n) % SENDS.size()], beside(b, i) if inside else at, "s", who)
		h.n = int(h.n) + 1
		if fid != 0:
			if int(h.n) > XP_FIRST:
				s.foes[fid]["xp"] = LATER
			sim.emit_event({"kind": "base", "what": "send", "part": i, "at": at, "fid": fid})


## The ground beside a spawner, on the side of its room's middle.
static func beside(b: Dictionary, i: int) -> Vector2:
	var at := at_of(b, i)
	var n := room_at(b, at)
	return at.move_toward(room(b, n).get_center() if n >= 0 else spot(b, GATE), 2.2)


static func _guns(sim: Sim, b: Dictionary, h: Dictionary, people: Dictionary) -> void:
	var t: float = sim.state.t
	for i in PARTS.size():
		if PARTS[i][0] != "gun" or not alive(b, i):
			continue
		var g: Dictionary = h.guns.get_or_add(i, {"next": t + 1.0, "fire": 0.0, "to": Vector2.ZERO})
		var at := at_of(b, i)
		if inner(i) and not _h(sim).open.has(room_at(b, at)):
			continue
		if g.fire > 0.0:
			if t >= g.fire:
				g.fire = 0.0
				g.next = t + GUN_EVERY * sim.rnd(0.85, 1.15)
				var way := at.direction_to(g.to)
				Arsenal.add_shot(sim.foes, GUN_SHOT, at + way * 1.4, way.angle(), 0, 0, {} if inner(i) else {"over": true})
				sim.emit_event({"kind": "base", "what": "shot", "part": i, "at": at, "to": g.to})
			continue
		if t < g.next:
			continue
		var best := INF
		for p: Vector2 in people.values():
			# one in the yard fires over the walls, one inside only at what it sees
			if Halls.has(p) != inner(i) or inner(i) and not _clear(sim.state, at, p, i):
				continue
			if p.distance_to(at) < minf(best, GUN_FAR):
				best = p.distance_to(at)
				g.to = p
		if best < INF:
			g.fire = t + GUN_AIM
			sim.emit_event({"kind": "base", "what": "aim", "part": i, "at": at, "to": g.to, "t": GUN_AIM})


## Shelled with nobody at the walls: a few come out and go for the mortar.
static func _sortie(sim: Sim, b: Dictionary, h: Dictionary) -> void:
	var s := sim.state
	var bid := mortar_of(s, SimSiege._cid(sim))
	if bid == 0 or left(b).spawner == 0 or Sim.build_pos(s.builds[bid]).distance_to(middle(s)) > SimSiege.MORTAR_RANGE + 10.0:
		return
	h.sortie = s.t + SORTIE_EVERY
	var out := 0
	for x: Array in h.fids:
		out += 1 if x[1] == "out" else 0
	if out > 0:
		return
	var at := spot(b, GATE) + out_way(b) * 3.0
	for i in SORTIE.size():
		var fid := _send(sim, h, SORTIE[i], at + Vector2(i * 1.6 - 1.6, 0), "out", 0, int(s.builds[bid].cid))
		if fid != 0:
			s.foes[fid]["xp"] = LATER
			s.foes[fid].home = Sim.build_pos(s.builds[bid])
	sim.emit_event({"kind": "base", "what": "sortie", "at": at, "text": "They come out for your mortar"})


## A fighter's blow, shot or spell on one of its parts, worked out by the fighting code. pid: whose.
static func hurt(sim: Sim, i: int, n: float, pid: int, how: String) -> void:
	var s := sim.state
	var b := base(s)
	if pid <= 0 or not s.players.has(pid) or not alive(b, i) or not is_finite(n) or n <= 0.0 or sim.hid.get("practice", false):
		return
	var k := kind(i)
	if k == "steel":
		return
	if k != "wall" and (inner(i) or how in ["melee", "heavy"]) and not _open_way(sim, b, i, pid):
		return                            # nobody strikes through a wall
	if k == "vault":                      # it opens by itself, see _ring
		_shrug(sim, i, "Locked. Ring the four bells in the right order")
		return
	if k == "bell":
		_ring(sim, b, _h(sim), i, pid)
		return
	if k == "core" and b.get("boss", "") != "dead":
		_shrug(sim, i, "The Foreman guards the core. Beat him first")
		return
	if k == "blast":
		_shrug(sim, i, "Only shells break this. Hold the ping key on it to call the cannon")
	if BY_HAND.has(k):
		n *= BY_HAND[k]
	elif k in ["core", "gate"]:
		n /= 1.0 + MORE_CORE * _more(sim, b)
	var h := _h(sim)
	n = minf(n, b.hp[i])
	h.by[pid] = float(h.by.get(pid, 0.0)) + n
	_lose(sim, b, i, n, pid, how)


## Is there no wall or other solid part between this player and the edge of that one?
static func _open_way(sim: Sim, b: Dictionary, i: int, pid: int) -> bool:
	var from := sim.where(pid)
	if from == Vector2.INF:
		return false
	var r := rect(b, i)
	return _clear(sim.state, from, from.clamp(r.position, r.end), i)


## Nothing solid of the depot's between two spots, apart from this part.
static func _clear(state: Dictionary, from: Vector2, to: Vector2, but: int) -> bool:
	if Halls.has(from) != Halls.has(to) or Halls.has(from) and Halls.between(from, to):
		return false
	var n := ceili(from.distance_to(to) / 0.5)
	for j in range(1, n):
		var hit := solid(state, Vector2i((from.lerp(to, float(j) / n) / Defs.CELL).floor()))
		if hit >= 0 and hit != but:
			return false
	return true


## Said now and then: this does nothing to it.
static func _shrug(sim: Sim, i: int, text: String) -> void:
	var h := _h(sim)
	if sim.state.t - float(h.told) > 6.0:
		h.told = sim.state.t
		sim.emit_event({"kind": "base", "what": "shrug", "part": i, "at": at_of(base(sim.state), i), "text": text})


## A shell came down here. Returns whether it hit anything of the depot's. What is under the roof shrugs it off.
## big: it came from the cannon, so it goes through the armour of the ballroom's boss.
static func shell(sim: Sim, at: Vector2, r: float, n: float, _cid: int, big := false) -> bool:
	var b := base(sim.state)
	if b.get("held", "") != "them":
		return false
	if Halls.has(at):
		var f := boss_of(sim.state)
		if big and f.has("ward") and Vector2(f.x, f.y).distance_to(at) <= r + 2.0:
			_unward(sim, b, f, true)
			_h(sim).shells = int(_h(sim).shells) + 1
			return true
		return false
	if off(b, at) > r:
		return false
	var h := _h(sim)
	h.shelled = sim.state.t
	var hit := false
	var under := -1
	for i in PARTS.size():
		if inner(i) or not alive(b, i):
			continue
		var box := rect(b, i)
		if at.distance_to(at.clamp(box.position, box.end)) > r:
			continue
		if roofed(i):
			under = i
			continue
		hit = true
		_lose(sim, b, i, minf(n, b.hp[i]), 0, "shell")
	if hit:
		h.shells = int(h.shells) + 1
	elif under >= 0:
		_shrug(sim, under, roof_says(under))
	return hit


static func _lose(sim: Sim, b: Dictionary, i: int, n: float, pid: int, how: String) -> void:
	var s := sim.state
	var h := _h(sim)
	var at := at_of(b, i)
	var k := kind(i)
	b.hp[i] = maxf(0.0, b.hp[i] - n)
	sim.emit_event({"kind": "base", "what": "hit", "part": i, "at": at, "n": n, "pid": pid, "cid": Sim.firm(s, pid), "how": how, "hp": b.hp[i], "max": HP[k]})
	if b.hp[i] > 0.0:
		return
	b.v = int(b.v) + 1
	sim._road_new = true
	if k == "core":
		_taken(sim, b, pid)
		return
	if k in ["wall", "gun"] and not inner(i):
		Sim.Mend.fell(sim, h, i)
	var n_left := left(b)
	var text: String = {"wall": "A wall is down", "gate": "The gate is open", "gun": "A gun is gone. %d left" % n_left.gun if n_left.gun > 0 else "All the guns are gone",
		"spawner": "A spawner is gone. %d left" % n_left.spawner if n_left.spawner > 0 else "The last spawner is gone",
		"door": "", "blast": "The front door is down. Go in", "crate": "The strongbox is open"}[k]
	sim.emit_event({"kind": "base", "what": "broken", "part": i, "of": k, "at": at, "pid": pid, "how": how, "left": n_left[k], "text": text})
	if k == "crate":
		_box(sim, pid, at)


## What was in the strongbox.
static func _box(sim: Sim, pid: int, at: Vector2) -> void:
	var cid := Sim.firm(sim.state, pid)
	if not sim.state.companies.has(cid):
		return
	sim.pay(cid, BOX_PAY, "Strongbox", true, at)
	sim.add_stock(cid, "shell", mini(BOX_SHELLS, sim.room(cid, "shell")) if Defs.trades("shell") else BOX_SHELLS)
	SimItems.give(sim, cid, SimItems.roll(sim, 3.0, 1))


static func _taken(sim: Sim, b: Dictionary, pid: int) -> void:
	var s := sim.state
	var h := _h(sim)
	var cid := Sim.firm(s, pid)
	var at := middle(s)
	b.took = s.t - float(b.t0)
	var by: Dictionary = h.by.duplicate()
	var fired: int = h.shells
	for x: Array in h.fids:                # its people fall with it
		if s.foes.has(x[0]):
			sim.foes.damage(x[0], 9999.0, 0, 0.0, "blast")
	_yours(sim, b)
	b["out"] = s.t + OUT                  # whoever is inside has that long to walk out
	Sim.Spoils.taken(sim, b, pid)
	sim.pay(cid, PAY, "Ore depot taken", true, at)
	SimGrowth.add_xp(sim, cid, XP, "Ore depot taken")
	for g: String in GOODS:
		sim.add_stock(cid, g, mini(GOODS[g], sim.room(cid, g)) if Defs.trades(g) else GOODS[g])
	sim.news("%s has taken the ore depot in the Iron Hills" % s.companies[cid].name)
	sim.emit_event({"kind": "base", "what": "won", "at": at, "pid": pid, "cid": cid, "took": b.took, "by": by, "shells": fired, "n": PAY, "goods": GOODS.duplicate(), "text": "The ore depot is yours. The way out is open"})


## Everything that stood there is cleared away: the ground is free for the camp, and the mortar moves in.
static func _yours(sim: Sim, b: Dictionary) -> void:
	var s := sim.state
	b.held = "ours"
	b.hp = []
	b.marks = []
	b.v = int(b.v) + 1
	sim.hid.erase("raid")
	sim._road_new = true
	var cid := SimSiege._cid(sim)
	if Checks.camp_bid(s, cid) == 0 and s.regions[REGION].held == "boss":
		mortar_to(sim, cid, middle(s))


## The company's one mortar moves to the ground round this spot: the depot once it is taken, then the siege camp. Paid back when there is no room.
static func mortar_to(sim: Sim, cid: int, mid: Vector2) -> void:
	var s := sim.state
	var bid := mortar_of(s, cid)
	if bid == 0 or Sim.build_pos(s.builds[bid]).distance_to(mid) <= GROUND:
		return
	var old: Dictionary = s.builds[bid]
	sim._remove(bid)
	sim._index()
	var best := Vector2i(-1, -1)
	var far := INF
	var c := Vector2i((mid / Defs.CELL).floor())
	for y in range(c.y - 9, c.y + 9):
		for x in range(c.x - 9, c.x + 9):
			var d := absf(Vector2(x + 1, y + 1).distance_to(mid / Defs.CELL) - 4.0)      # a few steps to the side
			if d < far and sim.spot_ok(cid, "mortar", x, y) == "":
				far = d
				best = Vector2i(x, y)
	if best.x < 0:
		sim.pay(cid, Sim.invested(old), "Mortar paid back", false, Sim.build_pos(old))
	else:
		var made := sim._place(cid, "mortar", best.x, best.y)
		for k: String in ["level", "hp", "on", "by", "n"]:
			if old.has(k):
				s.builds[made][k] = old[k]
	sim._index()
	sim._refresh(cid)


## For tests and tools: the depot is the company's at once, without a fight or its pay.
static func take(sim: Sim) -> void:
	Sim.Files.open(sim)
	if stands(sim.state):
		_yours(sim, base(sim.state))


# ---------------------------------------------------------------- pings and the guns

## A tapped ping near the depot (Sim.Crew._ping; a held one calls the cannon, see SimSiege.add_call). Marks the target for whoever runs the guns. Alone, or with nobody at the guns, the mortar fires at it.
## Returns the name of what was meant, "" when the ping has nothing to do with the depot.
static func pinged(sim: Sim, pid: int, at: Vector2) -> String:
	var s := sim.state
	var b := base(s)
	if b.get("held", "") != "them" or off(b, at) > ROUND_IT:
		return ""
	var i := part_at(b, at)
	if i >= 0 and roofed(i):
		_say(sim, pid, i, at_of(b, i), roof_says(i), false)
		return NAMES[kind(i)]
	if i >= 0:
		at = at_of(b, i)
	for m: Dictionary in b.marks.duplicate():
		if int(m.i) == i and (i >= 0 or m.at.distance_to(at) < 4.0):
			b.marks.erase(m)
	b.marks.append({"i": i, "at": at, "pid": pid, "until": s.t + MARK_TIME})
	while b.marks.size() > MARK_MOST:
		b.marks.pop_front()
	var mate := gunner(sim, pid)
	if mate != 0:
		_say(sim, pid, i, at, "Marked for %s" % sim.who(mate), false)
	else:
		var no := _job(sim, pid, i, at)
		_say(sim, pid, i, at, no if no != "" else ("The mortar fires at the %s" % kind(i) if i >= 0 else "The mortar fires there"), no == "")
	return NAMES[kind(i)] if i >= 0 else ""


static func _say(sim: Sim, pid: int, i: int, at: Vector2, text: String, fires: bool) -> void:
	sim.emit_event({"kind": "base", "what": "mark", "part": i, "at": at, "pid": pid, "cid": Sim.firm(sim.state, pid), "fires": fires, "text": text})


## Somebody else of the crew who stands at the cannon or the mortar, 0 = nobody.
static func gunner(sim: Sim, pid: int) -> int:
	var s := sim.state
	var cid := Sim.firm(s, pid)
	var bid := mortar_of(s, cid)
	for q: int in _people(sim):
		if q != pid and Sim.firm(s, q) == cid and (_reaches(s, q, SimSiege.hq_at(s, cid), SimSiege.CANNON_REACH) or bid != 0 and _reaches(s, q, Sim.build_pos(s.builds[bid]), MORTAR_REACH)):
			return q
	return 0


## Orders some shells from the mortar. "" = it will fire.
static func _job(sim: Sim, pid: int, i: int, at: Vector2) -> String:
	var s := sim.state
	var cid := Sim.firm(s, pid)
	var bid := mortar_of(s, cid)
	if bid == 0:
		return "Marked. Hold the ping key to call the cannon"
	if Sim.build_pos(s.builds[bid]).distance_to(at) > SimSiege.MORTAR_RANGE:
		return "Marked, but out of the mortar's range"
	if not s.builds[bid].on:
		return "Marked, but the mortar is switched off"
	if shells(s, cid) < 1:
		return "Marked, but the mortar has no shells"
	var h := _h(sim)
	for j: Dictionary in h.jobs.duplicate():
		if int(j.i) == i and (i >= 0 or j.at.distance_to(at) < 4.0):
			h.jobs.erase(j)
	h.jobs.append({"i": i, "at": at, "left": JOB, "pid": pid, "until": s.t + MARK_TIME})
	while h.jobs.size() > MARK_MOST:
		h.jobs.pop_front()
	return ""


## Command "mortar" {"at"}: whoever stands by the mortar aims it from the map.
static func order(sim: Sim, pid: int, args: Dictionary) -> String:
	var no := can_aim(sim.state, pid)
	if no != "":
		return no
	var b := base(sim.state)
	var at := SimSiege._spot(args.get("at"))
	if at == Vector2.INF or off(b, at) > ROUND_IT:
		return "Pick a target at the ore depot"
	var i := part_at(b, at)
	if i >= 0 and roofed(i):
		return roof_says(i)
	return _job(sim, pid, i, at_of(b, i) if i >= 0 else at)


## The mortar's next target from what was asked for: {} or {"at","base": part}. Called when it is loaded.
static func aim(sim: Sim, from: Vector2) -> Dictionary:
	var b := base(sim.state)
	if b.get("held", "") != "them" or SimSiege.on(sim.state):
		return {}
	var h := _h(sim)
	for j: Dictionary in h.jobs:
		if int(j.left) <= 0 or j.at.distance_to(from) > SimSiege.MORTAR_RANGE or (int(j.i) >= 0 and not alive(b, int(j.i))):
			continue
		if int(j.i) >= 0:                  # enough of them are in the air already
			var flying := 0.0
			for x: Dictionary in SimSiege._h(sim).shells:
				flying += SimSiege.SHELL_DMG if int(x.get("base", -1)) == int(j.i) else 0.0
			if flying >= b.hp[int(j.i)]:
				continue
		j.left = int(j.left) - 1
		return {"at": j.at, "base": int(j.i)}
	return {}
