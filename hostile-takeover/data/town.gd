class_name Town
extends RefCounted
## Severance, the town behind the portal: who lives there, what they sell and what they want done. The rules are in sim/town.gd, the drawing in view/town.gd.
## Everything here is the same in every game. Numbers are first guesses.

const TITLE := "Severance"
const ABOUT := "Where everybody who was let go ended up"
const NEAR := 5.0                      # metres from somebody you can talk to
const WAIVED := 1000                   # progress of a quest that a friend finished while this player was away: hand it in as it is (SimCatchup)
const MOST := 3                        # quests a player may carry at once

## Places are metres from the middle of the town. at: where they stand, house: what stands behind them, room: cells of it that can't be walked on.
const PEOPLE := {
	"smith": {"title": "Ingot", "job": "Blacksmith", "at": Vector2(-13.0, -5.5), "house": "town_forge", "house_at": Vector2(-14.0, -11.0), "room": Vector2i(3, 2), "body": "enforcer",
		"line": "Bring me a weapon and I'll teach it manners."},
	"merchant": {"title": "Miss Margin", "job": "Merchant", "at": Vector2(13.0, -5.5), "house": "town_stall", "house_at": Vector2(14.0, -11.0), "room": Vector2i(3, 2), "body": "hero-gun",
		"line": "Everything is for sale. Nothing is returnable."},
	"doctor": {"title": "Dr. Copay", "job": "Apothecary", "at": Vector2(-17.5, 5.5), "house": "town_clinic", "house_at": Vector2(-20.0, 0.0), "room": Vector2i(2, 2), "body": "hero-medic",
		"line": "Side effects may include winning."},
	"pawn": {"title": "Uncle Lien", "job": "Pawnbroker", "at": Vector2(17.5, 5.5), "house": "town_pawn", "house_at": Vector2(20.0, 0.0), "room": Vector2i(2, 2), "body": "thug",
		"line": "I give fair prices. Ask anyone I let speak."},
	"notary": {"title": "Ms. Clause", "job": "Notary", "at": Vector2(0.0, 7.0), "house": "town_desk", "house_at": Vector2(3.0, 7.0), "room": Vector2i(1, 1), "body": "hero-blade",
		"line": "Sign here. And here. Don't read that part."},
	"chef": {"title": "Per Diem", "job": "Caterer", "at": Vector2(9.5, 13.0), "house": "town_canteen", "house_at": Vector2(11.0, 9.0), "room": Vector2i(2, 1), "body": "hero-blast",
		"line": "Eat together, or get eaten apart."}}
const GATE := Vector2(0.0, -14.0)      # the portal home
const DOOR := Vector2(0.0, -8.5)       # where you arrive
const PILLAR := Vector2(0.0, 0.0)      # the monument in the middle
## What else stands on the square and can't be walked through: [kind, shape, cells from the middle]. Two metres a cell
const BLOCKS := [["town_bed", 0, Rect2i(-7, -1, 2, 2)], ["town_bed", 0, Rect2i(5, -1, 2, 2)], ["town_bed", 1, Rect2i(-11, -5, 2, 2)], ["town_bed", 1, Rect2i(9, -5, 2, 2)], ["town_bed", 2, Rect2i(-4, 6, 2, 2)],
	["town_bed", 3, Rect2i(-4, -6, 1, 1)], ["town_bed", 3, Rect2i(3, -6, 1, 1)],
	["town_booth", 0, Rect2i(-7, 4, 2, 1)], ["town_booth", 1, Rect2i(-9, 6, 2, 1)], ["town_booth", 2, Rect2i(8, 5, 2, 1)], ["town_booth", 3, Rect2i(0, 6, 2, 1)]]
const WIDE := Vector2(26.0, 18.0)      # half the size of the ground you can walk on
const FALLS := [Vector2(-10.0, 19.0), Vector2(12.0, 19.0), Vector2(-31.0, 4.0), Vector2(31.0, 4.0)]      # where water leaves the island (looks only)

## One weapon and one spell of each class are made by nobody: only a quest gives them (shared games)
const WEAPON := {"blade": "gavel", "gun": "bar", "blast": "wrecker", "engineer": "tube", "medic": "paddles", "mage": "scythe"}
const SPELL := {"blade": "verdict", "gun": "crash", "blast": "meteor", "engineer": "void", "medic": "quarantine", "mage": "blizzard"}
const ONLY := "Only from a quest in the town"

## Special abilities: not a number but something new you can do. The numbers are read by Fighter and SimTown
const ABILITIES := {
	"account": {"title": "Expense account", "icon": "ward", "about": "Every flask also gives you a shield that soaks up 30 damage within 8 seconds"},
	"counter": {"title": "Counter-offer", "icon": "chain", "about": "Every parry sends a shock through the other enemies within 4 m"},
	"leftovers": {"title": "Leftovers", "icon": "heal", "about": "Meals you order for the party last 5 minutes longer"},
	"tips": {"title": "Tip jar", "icon": "heal", "about": "Every enemy you help beat gives you 4 health and 6 mana"}}
const ACCOUNT := 30.0
const ACCOUNT_TIME := 8.0
const COUNTER_R := 4.0
const COUNTER_DMG := 18.0
const TIPS_HP := 4.0
const TIPS_MANA := 6.0

## What the apothecary mixes: help for the next fight, never for good. One at a time, for DOSE_TIME seconds or until you fall. It costs money and goods.
## add: the stat names of Boons.MOST. They count on top of what the mystery box and quests gave, in the same one sum.
const DOSES := {
	"blood": {"title": "Blood draught", "icon": "skill_health", "cost": 500, "goods": {"essence": 2}, "add": {"hp": 30.0, "leech": 0.02}, "about": "+30 health, and you heal 2% of the melee damage you deal"},
	"breath": {"title": "Second breath", "icon": "skill_stamina", "cost": 400, "goods": {"bread": 6}, "add": {"stamina": 30.0, "regen": 0.15}, "about": "+30 stamina, and it returns 15% faster"},
	"mind": {"title": "Clear head", "icon": "skill_mana", "cost": 500, "goods": {"essence": 2}, "add": {"mana": 30.0, "mana_regen": 0.6}, "about": "+30 mana, +0.6 mana a second"},
	"numb": {"title": "Numbing agent", "icon": "skill_hardhat", "cost": 900, "goods": {"essence": 4}, "add": {"hurt": -0.15}, "about": "You take 15% less damage"},
	"nerve": {"title": "Nerve oil", "icon": "skill_roll", "cost": 600, "goods": {"fuel": 6}, "add": {"speed": 0.08, "roll_cost": -0.2}, "about": "You move 8% faster and rolls cost 20% less"}}
const DOSE_TIME := 600.0

## What the caterer serves: the whole company eats at once, wherever everybody is, and only one meal counts at a time. Made from what kitchens and farms make.
## "revive": seconds beside a fallen friend are multiplied by this
const MEALS := {
	"lunch": {"title": "Working lunch", "icon": "icon_pizza", "cost": 900, "goods": {"pizza": 8}, "add": {"hp": 25.0, "heal": 0.15}, "about": "+25 health, and everybody heals 15% more"},
	"coffee": {"title": "Bottomless coffee", "icon": "icon_oil", "cost": 700, "goods": {"bread": 10}, "add": {"stamina": 20.0, "regen": 0.2}, "about": "+20 stamina, and it returns 20% faster"},
	"soup": {"title": "Emberroot soup", "icon": "icon_emberroot", "cost": 900, "goods": {"emberroot": 12}, "add": {"mana_regen": 0.6, "spell_cost": -0.1}, "about": "+0.6 mana a second, and spells cost 10% less"},
	"cake": {"title": "Farewell cake", "icon": "icon_bread", "cost": 1000, "goods": {"bread": 6, "wheat": 10}, "add": {"hurt": -0.08}, "revive": 0.5, "about": "Everybody takes 8% less damage and gets a fallen friend up in half the time"},
	"toast": {"title": "Victory toast", "icon": "icon_tonic", "cost": 1800, "goods": {"tonic": 3}, "add": {"melee": 0.08, "gun": 0.08, "spell": 0.08}, "about": "+8% melee, gun and spell damage"}}
const MEAL_TIME := 480.0
const LEFTOVERS := 300.0

## need: "kill" {foe, n}, "bring" {goods}, "rift" {n: depth to clear}, "nest" {n}, "parry" {n}. from: who asks, to: who gets it. after: quests that come first.
## reward: "boon" (Boons.TOWN), "ability" (ABILITIES), "weapon" or "spell" (your class's own), "cash" on top.
const QUESTS := {
	"bills": {"title": "Overdue bills", "from": "merchant", "to": "pawn", "need": {"kind": "kill", "foe": "crawler", "n": 12},
		"text": "Crawlers ate my unpaid bills. Beat 12 of them and take what's left to Uncle Lien.", "done": "Chewed, but legible. I can work with this.", "reward": {"boon": "edge", "cash": 600}},
	"steel": {"title": "Good steel", "from": "smith", "to": "smith", "need": {"kind": "bring", "goods": {"steel": 40, "coal": 20}},
		"text": "My fire is hungry. 40 steel and 20 coal, and I'll show you how to hold a weapon.", "done": "That's the stuff. Watch my hands.", "reward": {"boon": "grip"}},
	"samples": {"title": "Fresh samples", "from": "doctor", "to": "doctor", "need": {"kind": "bring", "goods": {"essence": 10}},
		"text": "I need 10 essence from the Rift. For science, and for resale.", "done": "Still warm. Hold out your arm.", "reward": {"boon": "marrow"}},
	"brutes": {"title": "Repossession", "from": "pawn", "to": "merchant", "need": {"kind": "kill", "foe": "brute", "n": 4},
		"text": "Four brutes owe me. Beat them and bring the collateral to Miss Margin.", "done": "Collateral. How sweet of him.", "reward": {"ability": "tips"}},
	"nests": {"title": "Eviction notice", "from": "notary", "to": "notary", "need": {"kind": "nest", "n": 2},
		"text": "Two nests have ignored my letters. Evict them.", "done": "Served, sealed and scorched.", "reward": {"boon": "stride", "cash": 1500}, "after": ["bills"]},
	"parries": {"title": "Sharp negotiations", "from": "smith", "to": "notary", "need": {"kind": "parry", "n": 15},
		"text": "Parry 15 blows. Then let Ms. Clause witness your hands.", "done": "Steady. I'll put it in writing.", "reward": {"ability": "counter"}, "after": ["steel"]},
	"depth": {"title": "Deep audit", "from": "doctor", "to": "notary", "need": {"kind": "rift", "n": 3},
		"text": "Clear depth 3 of the Rift and give Ms. Clause my report.", "done": "So that's what's under us. Sign here.", "reward": {"ability": "account"}, "after": ["samples"]},
	"clause": {"title": "The lost clause", "from": "notary", "to": "doctor", "need": {"kind": "bring", "goods": {"essence": 15, "voidglass": 3}},
		"text": "A spell was struck from your contract. Take 15 essence and 3 voidglass to Dr. Copay to read it back in.", "done": "Repeat after me. Not that loud.", "reward": {"spell": true}, "after": ["nests"]},
	"canteen": {"title": "Table for six", "from": "chef", "to": "chef", "need": {"kind": "bring", "goods": {"pizza": 20, "bread": 30}},
		"text": "The fired eat for free, and there are many. 20 pizzas and 30 breads would feed them.", "done": "They asked who paid. I said nobody important.", "reward": {"ability": "leftovers"}},
	"masterwork": {"title": "The masterwork", "from": "smith", "to": "smith", "need": {"kind": "bring", "goods": {"heartstone": 1, "voidglass": 4, "steel": 60}},
		"text": "One heartstone, 4 voidglass, 60 steel. I'll make the one thing I was fired for.", "done": "Never made it twice. Never will.", "reward": {"weapon": true}, "after": ["parries"]}}


## Has this player (a players entry or Sim.look) learned a special ability here?
static func has(p: Dictionary, id: String) -> bool:
	var t: Variant = p.get("town")
	return t is Dictionary and id in t.get("has", [])


## What the running dose and the party's meal add to one stat of this player (Sim.look). SimTown takes them away when their time is up.
## Read by Boons.stat alone, so the ceiling there holds for these too
static func dose(p: Dictionary, what: String) -> float:
	var t: Variant = p.get("town")
	var m: Variant = p.get("meal")
	return (float(DOSES.get(String(t.get("dose", "")), {}).get("add", {}).get(what, 0.0)) if t is Dictionary else 0.0) \
		+ (float(MEALS.get(String(m.get("id", "")), {}).get("add", {}).get(what, 0.0)) if m is Dictionary else 0.0)


static func mid() -> Vector2:
	return (Vector2(Defs.TOWN.position) + Vector2(Defs.TOWN.size) * 0.5) * Defs.CELL


## Metres on the map: somebody of PEOPLE, "gate" or "door"
static func spot(who: String) -> Vector2:
	return mid() + (GATE if who == "gate" else DOOR if who == "door" else PEOPLE[who].at)


## Which cells can be walked on: a round square without the houses
static func ground() -> Array[Vector2i]:
	var solid := {}
	for who: String in PEOPLE:
		var p: Dictionary = PEOPLE[who]
		var from := Vector2i(((mid() + p.house_at) / Defs.CELL - Vector2(p.room) * 0.5).round())
		for y in p.room.y:
			for x in p.room.x:
				solid[from + Vector2i(x, y)] = true
	var middle := Vector2i((mid() / Defs.CELL).round())
	for x in [-1, 0]:
		for y in [-1, 0]:
			solid[middle + Vector2i(x, y)] = true
	for b: Array in BLOCKS:
		for y in b[2].size.y:
			for x in b[2].size.x:
				solid[middle + b[2].position + Vector2i(x, y)] = true
	for x in range(-3, 3):                 # the steps of the gate
		for y in [-10, -9]:
			solid[middle + Vector2i(x, y)] = true
	var out: Array[Vector2i] = []
	for y in range(Defs.TOWN.position.y + 1, Defs.TOWN.end.y - 1):
		for x in range(Defs.TOWN.position.x + 1, Defs.TOWN.end.x - 1):
			var c := Vector2i(x, y)
			var d := ((Vector2(c) + Vector2.ONE * 0.5) * Defs.CELL - mid()) / WIDE
			if pow(absf(d.x), 3.0) + pow(absf(d.y), 3.0) <= 1.0 and not solid.has(c):
				out.append(c)
	return out


## The class whose own quest item this is, "" for everything a workshop or a page can still make
static func only_from(id: String) -> String:
	for f: String in WEAPON:
		if WEAPON[f] == id or SPELL[f] == id:
			return f
	return ""


## "8 of 12 crawlers beaten": one line for a list. have: progress, or what lies in storage for "bring"
static func progress(id: String, n: int, stock: Dictionary) -> String:
	var need: Dictionary = QUESTS[id].need
	match need.kind:
		"kill": return "%d of %d %ss beaten" % [mini(n, need.n), need.n, need.foe]
		"nest": return "%d of %d nests destroyed" % [mini(n, need.n), need.n]
		"parry": return "%d of %d blows parried" % [mini(n, need.n), need.n]
		"rift": return "Depth %d of the Rift cleared" % need.n if n > 0 else "Clear depth %d of the Rift" % need.n
	var out := PackedStringArray()
	for g: String in need.goods:
		out.append("%d of %d %s" % [mini(int(stock.get(g, 0)), need.goods[g]), need.goods[g], String(Defs.GOODS[g].title).to_lower()])
	return ", ".join(out)


static func ready(id: String, n: int, stock: Dictionary) -> bool:
	if n >= WAIVED:
		return true
	var need: Dictionary = QUESTS[id].need
	if need.kind == "bring":
		return need.goods.keys().all(func(g: String) -> bool: return int(stock.get(g, 0)) >= int(need.goods[g]))
	return n >= (1 if need.kind == "rift" else int(need.n))


## What a quest gives, in words, for a player of this class
static func reward_text(id: String, klass: String) -> String:
	var r: Dictionary = QUESTS[id].reward
	var out := PackedStringArray()
	if r.has("ability"):
		out.append("Ability: %s" % ABILITIES[r.ability].title)
	if r.has("boon"):
		out.append("%s, for good" % Boons.TOWN[r.boon].about)
	if r.has("weapon"):
		var w := String(WEAPON.get(klass, "gavel"))
		out.append("Weapon: %s, legendary" % Gear.WEAPONS.get(w, Gear.GUNS.get(w, {})).get("title", w))
	if r.has("spell"):
		out.append("Spell: %s" % Gear.SPELLS[SPELL.get(klass, "verdict")].title)
	if r.has("cash"):
		out.append(Defs.fmt(r.cash))
	return ". ".join(out)
