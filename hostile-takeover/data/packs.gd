class_name Packs
extends RefCounted
## Packs you rip open: three cards each (data/deck.gd), the last one better than the rest. The rules are in sim/packs.gd, the screen is ui/rip.gd.
## Found, or now and then bought in the town with what the company earned. Game money only, for ever.
## The odds here are the odds the screen shows. All numbers are first guesses, test/packs.gd plays them through.

const CARDS := 3
## odds: out of 100, for each of Deck.TIERS. last: the same for the third card. price: in the town, 0 = never sold
const KINDS := {
	"basic": {"title": "Basic pack", "about": "Tough enemies, nests and crates hold these", "odds": [62, 28, 8, 2], "last": [0, 74, 21, 5], "price": 0, "color": Color("a07a55")},
	"rare": {"title": "Rare pack", "about": "For the ore depot and the siege camp. The town sells one now and then", "odds": [35, 42, 19, 4], "last": [0, 0, 88, 12], "price": 3200, "color": Color("8052bd")},
	"legend": {"title": "Legendary pack", "about": "Inside the box a boss leaves behind. The last card is always Legendary", "odds": [0, 55, 45, 0], "last": [0, 0, 0, 100], "price": 0, "color": Color("e09a26")}}
const ORDER := ["basic", "rare", "legend"]
const WORLDS := ["farm", "hills"]      # the worlds that have cards of their own so far
const KNOWN := 0.35                    # the chance that a card is drawn from what the player already has at that rarity, so that levels can be reached


static func icon(kind: String) -> String:
	return "pack_" + (kind if KINDS.has(kind) else "basic")


## Which world's pack is found here: a closed one gives the Lowlands' for now
static func world_at(at: Vector2) -> String:
	var id := String(Defs.region_at(Vector2i((at / Defs.CELL).floor())).get("id", "")) if at != Vector2.INF else ""
	return id if id in WORLDS else "hills" if World.off_land(at) and not World.in_town(at) else "farm"


## The rarity a roll of 0..1 gives
static func tier(kind: String, last: bool, r: float) -> int:
	var odds: Array = KINDS[kind]["last" if last else "odds"]
	var sum := 0.0
	var got := 0
	for i in odds.size():
		if int(odds[i]) == 0:
			continue
		got = i
		sum += float(odds[i]) / 100.0
		if r < sum:
			break
	return got


## The packs a player has not opened yet, best first: [{"id","kind","world","bound"}]
static func of(p: Dictionary) -> Array:
	var list: Variant = p.get("packs", [])
	var out: Array = (list as Array).filter(func(x: Dictionary) -> bool: return KINDS.has(x.get("kind", ""))) if list is Array else []
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return [ORDER.find(b.kind), int(a.id)] < [ORDER.find(a.kind), int(b.id)])
	return out
