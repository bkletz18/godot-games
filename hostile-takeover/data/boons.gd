class_name Boons
extends RefCounted
## What a player keeps for the rest of the game: things from the mystery box (sim/box.gd) and what the town gives.
## players[pid].boons = [{"from": "box" | "town", "id", "tier": 0..5}], saved with the player. A new game starts without any.
##
## How it adds up: skills, class items and boons are ONE sum for each stat, never multiplied with each other.
## Box and town together stop at MOST for each stat. Skills and class items don't count towards that.
## Read in two places only: Fighter.set_gear and Arsenal.stat. The stat names are those of Gear.SKILLS, and two of our own:
##   "hurt" (-0.1 = 10% less damage taken) and "second" (1 = a killing blow leaves you standing, once in SECOND_REST seconds).

const TIERS := ["Basic", "Uncommon", "Rare", "Epic", "Legendary", "Mythic"]
const COLORS: Array[Color] = [Color("a9a39a"), Color("7fc27a"), Color("5aa2ff"), Color("b678ff"), Color("ffb02e"), Color("ff4b3a")]
const SECOND_REST := 240.0
const SECOND_HP := 0.5                 # of full health, when "second" saves you

## The most box and town can add together, for each stat. A stat that is not here can't be given.
const MOST := {"hp": 90.0, "stamina": 50.0, "regen": 0.3, "melee": 0.4, "gun": 0.4, "spell": 0.4, "speed": 0.12, "roll_cost": -0.3, "leech": 0.08,
	"riposte": 0.8, "parry_posture": 0.5, "reload": 0.5, "gun_stagger": 0.6, "pierce": 2.0, "gun_blast": 1.0, "mana": 60.0, "mana_regen": 1.5,
	"spell_cost": -0.3, "heal": 0.6, "ult": 0.5, "hurt": -0.3, "second": 1.0}

## What the box holds. "for": "gun" is only drawn by somebody who carries a gun. icon: a picture the game has (Art.tex).
const BOX := {
	"mug": {"tier": 0, "title": "Cracked mug", "icon": "skill_stamina", "add": {"stamina": 12.0}, "about": "+12 stamina"},
	"lunch": {"tier": 0, "title": "Somebody's lunch", "icon": "icon_bread", "add": {"hp": 12.0}, "about": "+12 health"},
	"stapler": {"tier": 0, "title": "Heavy stapler", "icon": "skill_blade", "add": {"melee": 0.05}, "about": "+5% melee damage"},
	"earplugs": {"tier": 0, "title": "Earplugs", "icon": "skill_aim", "for": "gun", "add": {"gun": 0.05}, "about": "+5% gun damage"},
	"badge": {"tier": 0, "title": "Visitor's badge", "icon": "skill_mana", "add": {"mana": 12.0}, "about": "+12 mana"},
	"boots": {"tier": 1, "title": "Repossessed boots", "icon": "skill_roll", "add": {"speed": 0.04, "roll_cost": -0.1}, "about": "You move 4% faster and rolls cost 10% less"},
	"belt": {"tier": 1, "title": "Back-support belt", "icon": "skill_health", "add": {"hp": 22.0}, "about": "+22 health"},
	"whetstone": {"tier": 1, "title": "Night-shift whetstone", "icon": "icon_k_edge", "add": {"melee": 0.09}, "about": "+9% melee damage"},
	"loupe": {"tier": 1, "title": "Auditor's loupe", "icon": "icon_k_sight", "for": "gun", "add": {"gun": 0.05, "gun_stagger": 0.2}, "about": "+5% gun damage, and +20% to staggered enemies"},
	"inkwell": {"tier": 1, "title": "Bottomless inkwell", "icon": "skill_power", "add": {"spell": 0.09}, "about": "+9% spell damage"},
	"gloves": {"tier": 2, "title": "Pickpocket's gloves", "icon": "skill_reload", "for": "gun", "add": {"reload": 0.2, "gun": 0.08}, "about": "Reload 20% faster, +8% gun damage"},
	"page": {"tier": 2, "title": "Torn ledger page", "icon": "skill_thrift", "add": {"spell_cost": -0.12, "mana_regen": 0.4}, "about": "Spells cost 12% less, +0.4 mana a second"},
	"cufflinks": {"tier": 2, "title": "Bone cufflinks", "icon": "skill_riposte", "add": {"riposte": 0.3, "parry_posture": 0.15}, "about": "Parries break posture 15% faster. Your next hit deals +30%"},
	"hipflask": {"tier": 2, "title": "Family hip flask", "icon": "skill_mend", "add": {"heal": 0.3, "hp": 15.0}, "about": "Flasks and healing circles heal 30% more, +15 health"},
	"tooth": {"tier": 3, "title": "Loan shark's tooth", "icon": "skill_leech", "add": {"leech": 0.04, "melee": 0.1}, "about": "Heal 4% of the melee damage you deal, +10% melee damage"},
	"fuse": {"tier": 3, "title": "Short fuse", "icon": "skill_blast", "for": "gun", "add": {"gun_blast": 1.0, "gun": 0.1}, "about": "Enemies you shoot dead explode, +10% gun damage"},
	"metronome": {"tier": 3, "title": "Overtime metronome", "icon": "skill_finale", "add": {"ult": 0.2, "regen": 0.12}, "about": "Ultimate charges and hits 20% harder. Stamina returns 12% faster"},
	"vest": {"tier": 3, "title": "Liability vest", "icon": "icon_k_plate", "add": {"hurt": -0.12, "hp": 15.0}, "about": "You take 12% less damage, +15 health"},
	"heart": {"tier": 4, "title": "Iron heart", "icon": "icon_heartstone", "add": {"hp": 45.0, "hurt": -0.1, "heal": 0.15}, "about": "+45 health, 10% less damage taken, and you heal 15% more"},
	"eye": {"tier": 4, "title": "The Warden's spare eye", "icon": "skill_weak", "for": "gun", "add": {"gun": 0.18, "pierce": 1.0}, "about": "+18% gun damage, and bullets pass through 1 more enemy"},
	"knuckle": {"tier": 4, "title": "Giant's knuckle", "icon": "trait_weighty", "add": {"melee": 0.18, "parry_posture": 0.2}, "about": "+18% melee damage, and parries break posture 20% faster"},
	"lantern": {"tier": 4, "title": "Lantern of the last shift", "icon": "skill_flow", "add": {"spell": 0.18, "mana_regen": 0.7}, "about": "+18% spell damage, +0.7 mana a second"},
	"parachute": {"tier": 5, "title": "Golden parachute", "icon": "trait_insured", "add": {"second": 1.0, "hp": 30.0}, "about": "A killing blow leaves you at half health instead, once every 4 minutes. +30 health"},
	"signet": {"tier": 5, "title": "The Founder's signet", "icon": "trait_theatrical", "add": {"melee": 0.22, "gun": 0.22, "spell": 0.22, "ult": 0.15}, "about": "+22% melee, gun and spell damage. Ultimate charges and hits 15% harder"}}

## What the town's quests and shops give, in the same shape. The last seven are the apothecary's (Town.TONICS).
const TOWN := {
	"edge": {"tier": 1, "title": "Collector's edge", "icon": "skill_blade", "add": {"melee": 0.08, "gun": 0.08, "spell": 0.08}, "about": "+8% melee, gun and spell damage"},
	"grip": {"tier": 1, "title": "Smith's grip", "icon": "skill_riposte", "add": {"parry_posture": 0.15, "melee": 0.05}, "about": "Parries break posture 15% faster, +5% melee damage"},
	"marrow": {"tier": 1, "title": "Marrow graft", "icon": "skill_health", "add": {"hp": 20.0, "heal": 0.1}, "about": "+20 health, and you heal 10% more"},
	"stride": {"tier": 2, "title": "Process server's stride", "icon": "skill_roll", "add": {"speed": 0.04, "roll_cost": -0.1, "regen": 0.08}, "about": "You move 4% faster, rolls cost 10% less and stamina returns 8% faster"},
	"blood_1": {"tier": 0, "title": "Blood tonic", "icon": "skill_health", "add": {"hp": 8.0}, "about": "+8 health"},
	"blood_2": {"tier": 1, "title": "Strong blood tonic", "icon": "skill_health", "add": {"hp": 12.0}, "about": "+12 health"},
	"blood_3": {"tier": 2, "title": "Unlicensed blood tonic", "icon": "skill_leech", "add": {"hp": 16.0, "leech": 0.01}, "about": "+16 health. Heal 1% of the melee damage you deal"},
	"breath_1": {"tier": 0, "title": "Breath tonic", "icon": "skill_stamina", "add": {"stamina": 10.0}, "about": "+10 stamina"},
	"breath_2": {"tier": 1, "title": "Strong breath tonic", "icon": "skill_stamina", "add": {"stamina": 14.0, "regen": 0.05}, "about": "+14 stamina, and it returns 5% faster"},
	"mind_1": {"tier": 0, "title": "Mind tonic", "icon": "skill_mana", "add": {"mana": 10.0}, "about": "+10 mana"},
	"mind_2": {"tier": 1, "title": "Strong mind tonic", "icon": "skill_flow", "add": {"mana": 14.0, "mana_regen": 0.2}, "about": "+14 mana, +0.2 mana a second"}}


static func table(from: String) -> Dictionary:
	return {"box": BOX, "town": TOWN}.get(from, {})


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


## What all of a player's boons give for one stat, never past the ceiling
static func stat(p: Dictionary, what: String) -> float:
	var most := float(MOST.get(what, 0.0))
	var n := _sum(p, what)
	return maxf(n, most) if most < 0.0 else minf(n, most)


## How much of the ceiling is used, 0..1
static func used(p: Dictionary, what: String) -> float:
	var most := float(MOST.get(what, 0.0))
	return 1.0 if most == 0.0 else clampf(stat(p, what) / most, 0.0, 1.0)


## Would this "add" still give this player anything?
static func gains(p: Dictionary, add: Dictionary) -> bool:
	return add.keys().any(func(what: String) -> bool: return used(p, what) < 0.999)
