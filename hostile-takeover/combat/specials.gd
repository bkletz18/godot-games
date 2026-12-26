extends RefCounted
## The special moves of 5.9: what comes out on the heavy key once there is enough power, and the leaders who carry them.
## Every weapon and every gun holds one move. "line" (blades) and "beam" (guns) belong to everybody and mean the item's own heavy attack (6.3, combat/own.gd):
## nothing at power 2, the big blow at power 3. The others are won from a leader, once for each player, and work from power 2 on.
## A move fits by what is in the hand, whatever your class: "blade", "gun" or both.
## On a player: "moves" [ids won], "move_on" {weapon or gun id: move id}. The host owns both. Missing (versus, old saves) = the first moves.
## No class_name on purpose: a new global name needs the project to be imported again.

const FROM_POWER := 2                 # levels of power from which a won move comes out. At Fighter.POWER_MAX it is at full size
## klass: the class whose own move it is (a leader rather carries what somebody's class can use). sign: UiGlyph id. first: owned by everybody
const MOVES := {
	"line": {"title": "The weapon's own", "fits": ["blade"], "klass": "blade", "sign": "melee", "first": true, "about": "The big attack only this weapon has"},
	"beam": {"title": "The gun's own", "fits": ["gun"], "klass": "gun", "sign": "gun", "first": true, "about": "The big attack only this gun has"},
	"slash": {"title": "Flying slash", "fits": ["blade"], "klass": "blade", "sign": "wave", "about": "A cutting wave flies 8 m. At full charge 12 m, and wider"},
	"ricochet": {"title": "Ricochet", "fits": ["gun"], "klass": "gun", "sign": "skip", "about": "One shot jumps between up to 4 enemies"},
	"sticky": {"title": "Sticky charge", "fits": ["blade", "gun"], "klass": "blast", "sign": "blast", "about": "Thrown up to 9 m, it sticks, then bursts"}}
## One leader for each move that is won. foe: what it is, move: its own use of the move (Attacks.MOVES), trait: its elite trait, hp: times an elite's health
const LEADERS := {
	"slash": {"name": "Cost Cutter", "foe": "stalker", "move": "lead_slash", "trait": "weighty", "hp": 1.2},
	"ricochet": {"name": "Middleman", "foe": "needler", "move": "lead_skip", "trait": "weighty", "hp": 2.0},
	"sticky": {"name": "Deal Breaker", "foe": "brute", "move": "lead_stick", "trait": "clawback", "hp": 0.7}}
const COL := {"blade": Color(0.82, 0.93, 1.0), "gun": Color(1.0, 0.80, 0.28), "blast": Color(1.0, 0.45, 0.12)}


static func is_first(move: String) -> bool:
	return MOVES.get(move, {}).get("first", false)


static func first_of(id: String) -> String:
	return "beam" if Gear.GUNS.has(id) else "line"


## Does this move go on that weapon or gun?
static func fits(move: String, id: String) -> bool:
	return MOVES.has(move) and (Gear.WEAPONS.has(id) or Gear.GUNS.has(id)) and ("gun" if Gear.GUNS.has(id) else "blade") in MOVES[move].fits


## p: a player's record or Sim.look
static func owns(p: Dictionary, move: String) -> bool:
	if is_first(move):
		return true
	var got: Variant = p.get("moves")
	return MOVES.has(move) and got is Array and move in got


## The move on this weapon or gun of this player: always one they own and that fits
static func on(p: Dictionary, id: String) -> String:
	var got: Variant = p.get("move_on")
	if got is Dictionary:
		var move := String(got.get(id, ""))
		if fits(move, id) and owns(p, move):
			return move
	return first_of(id)


static func title(move: String) -> String:
	return String(MOVES.get(move, {}).get("title", ""))


## Who carries it, "" for the first moves
static func carrier(move: String) -> String:
	return String(LEADERS.get(move, {}).get("name", ""))


static func color(move: String) -> Color:
	return COL.get(MOVES.get(move, {}).get("klass", ""), Color.WHITE)


## Gives a player's record its two fields, and throws out whatever does not belong there
static func settle(p: Dictionary) -> void:
	var had: Variant = p.get("moves")
	var clean := []
	if had is Array:
		for m: Variant in had:
			if m is String and MOVES.has(m) and not is_first(m) and not m in clean:
				clean.append(m)
	p["moves"] = clean
	var was: Variant = p.get("move_on")
	var slots := {}
	if was is Dictionary:
		for id: Variant in was:
			if id is String and was[id] is String and fits(was[id], id) and owns(p, was[id]) and not is_first(was[id]):
				slots[id] = was[id]
	p["move_on"] = slots
