class_name Boons
extends RefCounted
## What a player keeps for the rest of the game: what the town gives. A boss's box holds cards instead (sim/box.gd).
## players[pid].boons = [{"from": "town", "id", "tier": 0..5}], saved with the player. A new game starts without any.
##
## How it adds up: skills, class items and boons are ONE sum for each stat, never multiplied with each other.
## They stop at MOST for each stat. Skills and class items don't count towards that.
## Read in two places only: Fighter.set_gear and Arsenal.stat. The stat names are those of Gear.SKILLS, and one of our own:
##   "hurt" (-0.1 = 10% less damage taken).

const TIERS := ["Basic", "Uncommon", "Rare", "Epic", "Legendary", "Mythic"]
const COLORS: Array[Color] = [Color("a9a39a"), Color("7fc27a"), Color("5aa2ff"), Color("b678ff"), Color("ffb02e"), Color("ff4b3a")]

## Damage stops at +20%: skills, items and honing already double it, and the Warden has to last (test/sim_wins.gd, word "boons").
## The most they can add together, for each stat. A stat that is not here can't be given.
const MOST := {"hp": 90.0, "stamina": 50.0, "regen": 0.3, "melee": 0.2, "gun": 0.2, "spell": 0.2, "speed": 0.12, "roll_cost": -0.3, "leech": 0.08,
	"riposte": 0.8, "parry_posture": 0.5, "reload": 0.5, "gun_stagger": 0.6, "pierce": 2.0, "gun_blast": 1.0, "mana": 60.0, "mana_regen": 1.5,
	"spell_cost": -0.3, "heal": 0.6, "ult": 0.5, "hurt": -0.3}

## What the town's quests give. icon: a picture the game has (Art.tex).
const TOWN := {
	"edge": {"tier": 1, "title": "Collector's edge", "icon": "skill_blade", "add": {"melee": 0.04, "gun": 0.04, "spell": 0.04}, "about": "+4% melee, gun and spell damage"},
	"grip": {"tier": 1, "title": "Smith's grip", "icon": "skill_riposte", "add": {"parry_posture": 0.2}, "about": "Parries break posture 20% faster"},
	"marrow": {"tier": 1, "title": "Marrow graft", "icon": "skill_health", "add": {"hp": 20.0, "heal": 0.1}, "about": "+20 health, and you heal 10% more"},
	"stride": {"tier": 2, "title": "Process server's stride", "icon": "skill_roll", "add": {"speed": 0.04, "roll_cost": -0.1, "regen": 0.08}, "about": "You move 4% faster, rolls cost 10% less and stamina returns 8% faster"}}


static func table(from: String) -> Dictionary:
	return {"town": TOWN}.get(from, {})


## The row of one boon, {} when no such thing exists (an old save)
static func row(b: Dictionary) -> Dictionary:
	return table(String(b.get("from", ""))).get(String(b.get("id", "")), {})


static func of(p: Dictionary) -> Array:
	var list: Variant = p.get("boons", [])
	return list if list is Array else []


static func has(p: Dictionary, id: String) -> bool:
	return of(p).any(func(b: Dictionary) -> bool: return b.id == id)


## Adds one. False when there is no such boon or this player has it already: each counts once.
static func give(p: Dictionary, from: String, id: String, tier: int) -> bool:
	if not table(from).has(id) or has(p, id):
		return false
	var list := of(p).duplicate()          # a new list, so whoever compares with the old one sees the change
	list.append({"from": from, "id": id, "tier": clampi(tier, 0, TIERS.size() - 1)})
	p["boons"] = list
	return true


static func _sum(p: Dictionary, what: String) -> float:
	var n := 0.0
	for b: Dictionary in of(p):
		n += float(row(b).get("add", {}).get(what, 0.0))
	return n


## What all of a player's boons give for one stat, with the dose and the meal from the town (Town.dose), never past the ceiling
static func stat(p: Dictionary, what: String) -> float:
	return _capped(_sum(p, what) + Town.dose(p, what), what)


static func _capped(n: float, what: String) -> float:
	var most := float(MOST.get(what, 0.0))
	return maxf(n, most) if most < 0.0 else minf(n, most)


## How much of the ceiling lasting things use, 0..1. A dose or a meal passes, so it doesn't count here
static func used(p: Dictionary, what: String) -> float:
	var most := float(MOST.get(what, 0.0))
	return 1.0 if most == 0.0 else clampf(_sum(p, what) / most, 0.0, 1.0)


## Would this "add" still give this player anything?
static func gains(p: Dictionary, add: Dictionary) -> bool:
	return add.keys().any(func(what: String) -> bool: return used(p, what) < 0.999)
