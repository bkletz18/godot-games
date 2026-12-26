extends RefCounted
## The forge: abilities a player puts on a weapon or gun, on top of its own attacks. They never replace an attack.
## A plain weapon's are kept on the company, forged = {weapon id: {ability id: level 1..MOST}}. A found weapon has its own, on the item: it.forged = {ability id: level}.
## Its traits take places too. hand(look) gives what counts for what somebody holds, by weapon id.
## Each level also adds DMG to what the weapon deals: this took the place of honing (sharp() is read by Arsenal.hone and Fighter).
## What the hits do is in combat/forged.gd, the buying in sim/smith.gd, the page in ui/p_forge.gd.
## Everybody can have these on anything. What only one weapon can do is earned by fighting with it: data/signature.gd.
## No class_name on purpose: a new global name needs the project to be imported again. Others reach it as Gear.Forge.

const MOST := 3                        # levels of one ability
const SLOTS := 2                       # abilities on one weapon
const SLOTS_RELIC := 3                 # and on one that costs a relic
const REACH := 9.0                     # metres from the smith, the same as the use key
const BACK := 0.5                      # share of the goods that comes back when an ability is taken off
const DMG := 0.05                      # more damage for each level of each ability
const CASH := [600, 1400, 3000]        # for each level
const SHARE := [0.15, 0.35, 0.8]       # and this share of what the weapon itself costs
## Goods for each level. "main" is the ability's own ("good"); from the second level on it takes machine parts as well
const GOODS := [8, 14, 20]
const PARTS := [0, 3, 6]
## A found weapon takes essence as well, more when a trait has to make room (by tier), and a rare or legendary one voidglass for the last level
const ESSENCE := [2, 4, 6]
const ESSENCE_TRAIT := [4, 8, 12, 16]
const GLASS := 2

## for: "melee", "gun", "magic". lv: the number for each level. say: what the page writes, %s is the number from "show" (or lv).
## best: what the last level adds. good: what it is made of. sign: a UiGlyph. color: its glow
const ABILITIES := {
	"bleed": {"title": "Bleed", "for": ["melee", "gun", "magic"], "good": "steel", "lv": [0.12, 0.18, 0.25], "show": ["12%", "18%", "25%"], "sign": "f_bleed", "color": Color("e0463c"),
		"about": "Hits leave a wound", "say": "The wound takes another %s of the damage over a few seconds",
		"best": "When a bleeding enemy dies, half of its wound goes to everyone within 3 m"},
	"stun": {"title": "Stun", "for": ["melee", "gun", "magic"], "good": "steel", "lv": [6, 5, 4], "show": ["sixth", "fifth", "fourth"], "sign": "f_stun", "color": Color("ffe08a"),
		"about": "Every few hits stop an enemy", "say": "Every %s hit stops it for a second. Bosses lose balance instead",
		"best": "The stun also stops everyone within 2.5 m for half as long"},
	"burn": {"title": "Burn", "for": ["melee", "gun", "magic"], "good": "fuel", "lv": [2.0, 3.0, 4.5], "show": ["2", "3", "4.5"], "sign": "f_burn", "color": Color("ff8a3c"),
		"about": "Hits set fire", "say": "Each hit adds %s fire damage, however small the hit. Best on fast weapons",
		"best": "A burning enemy that dies sets everyone within 3 m on fire"},
	"frost": {"title": "Frost", "for": ["melee", "gun", "magic"], "good": "crystal", "lv": [8, 7, 6], "show": ["eighth", "seventh", "sixth"], "sign": "f_frost", "color": Color("9fdcff"),
		"about": "Hits slow, then freeze", "say": "Hits slow. Every %s hit freezes for a moment, and a heavy blow shatters the ice",
		"best": "A freeze chills everyone within 3 m"},
	"spark": {"title": "Chain spark", "for": ["melee", "gun", "magic"], "good": "crystal", "lv": [0.2, 0.3, 0.4], "show": ["20%", "30%", "40%"], "sign": "power", "color": Color("b9a2ff"),
		"about": "Hits jump to one more enemy", "say": "A spark takes %s of the damage to another enemy within 5 m",
		"best": "The spark jumps once more"},
	"drain": {"title": "Life drain", "for": ["melee", "gun", "magic"], "good": "crystal", "lv": [0.015, 0.025, 0.035], "show": ["1.5%", "2.5%", "3.5%"], "sign": "f_drain", "color": Color("ff6f91"),
		"about": "Hits heal you a little", "say": "You get %s of the damage back as health",
		"best": "Below a third of your health you get double"},
	"reload": {"title": "Fast reload", "for": ["gun", "magic"], "good": "steel", "lv": [0.15, 0.25, 0.35], "show": ["15%", "25%", "35%"], "sign": "f_reload", "color": Color("ffb938"),
		"about": "Reloads faster", "say": "Reloads %s faster",
		"best": "The first shot of a full magazine hits up to 50% harder"},
	"quick": {"title": "Quick hands", "for": ["melee"], "good": "fuel", "lv": [0.08, 0.12, 0.16], "show": ["8%", "12%", "16%"], "sign": "f_quick", "color": Color("cdf25a"),
		"about": "Swings faster", "say": "Swings %s faster",
		"best": "Every kill gives you 12 stamina"},
	# for the magic items
	"echo": {"title": "Echo", "for": ["magic"], "good": "crystal", "lv": [0.15, 0.22, 0.3], "show": ["15%", "22%", "30%"], "sign": "spells", "color": Color("d8b8ff"),
		"about": "What it does happens again", "say": "Half a second later it hurts the same enemy again, for %s",
		"best": "The echo also hurts everyone within 2 m"}}


## Abilities there used to be, and what they were made of. An old save gets everything back that it paid for them (Sim.Smith.retired)
const GONE := {"knock": "steel", "mag": "steel", "pierce": "crystal", "reach": "steel", "free": "crystal"}


## "melee", "gun", "magic", or "" for something that cannot be forged
static func kind(id: String) -> String:
	var d: Dictionary = Gear.WEAPONS.get(id, Gear.GUNS.get(id, {}))
	return "" if d.is_empty() else "magic" if d.get("magic", false) else "gun" if Gear.GUNS.has(id) else "melee"


static func fits(ability: String, id: String) -> bool:
	if not ABILITIES.has(ability) or not kind(id) in ABILITIES[ability].for:
		return false
	return ability != "reload" or Gear.GUNS.has(id)      # half of the magic items have no charges


## Every ability that can go on it, in the order of the table
static func choices(id: String) -> Array:
	return ABILITIES.keys().filter(func(a: String) -> bool: return fits(a, id))


## it: the found item, {} for a plain weapon
static func slots(id: String, it := {}) -> int:
	var own := SLOTS_RELIC if int(Gear.WEAPONS.get(id, Gear.GUNS.get(id, {})).get("relic", 0)) > 0 else SLOTS
	return maxi(own, traits(it).size())


static func traits(it: Dictionary) -> Array:
	var all: Variant = it.get("traits")
	return all.filter(func(t: Variant) -> bool: return Gear.TRAITS.has(t)) if all is Array else []


## {weapon id: abilities} for whoever this is (Sim.look): the found weapon in their hand goes in front of the plain one of its kind
static func hand(c: Dictionary) -> Dictionary:
	var all: Dictionary = c.forged if c.get("forged") is Dictionary else {}
	for key: String in ["item", "gun_item"]:
		var it := Gear.item_of(c, int(c.get(key, 0)))
		if it.has("base"):
			all = all.duplicate()
			all[it.base] = of(c, it.base, it)
	return all


## What is on a weapon in somebody's hand: {ability: level}. c: Sim.look
static func on(c: Dictionary, id: String) -> Dictionary:
	return _clean(hand(c).get(id), id, SLOTS_RELIC)


## What is on one weapon of the company, held or not. it: the found item, {} for the plain one
static func of(c: Dictionary, id: String, it := {}) -> Dictionary:
	if not it.is_empty():
		return _clean(it.get("forged"), id, slots(id, it) - traits(it).size())
	return _clean(c.forged.get(id) if c.get("forged") is Dictionary else null, id, slots(id))


## Whatever does not belong there is left out
static func _clean(mine: Variant, id: String, most: int) -> Dictionary:
	var out := {}
	if mine is Dictionary:
		for a: Variant in mine:
			if a is String and fits(a, id) and int(mine[a]) > 0 and out.size() < most:
				out[a] = clampi(int(mine[a]), 1, MOST)
	return out


## The number of an ability on a weapon in somebody's hand, 0 without it
static func num(c: Dictionary, id: String, ability: String) -> float:
	var lv := int(on(c, id).get(ability, 0))
	return float(ABILITIES[ability].lv[lv - 1]) if lv > 0 else 0.0


static func level(c: Dictionary, id: String, ability: String) -> int:
	return int(on(c, id).get(ability, 0))


## Fast reload at its best: how much harder the first shot of a magazine of so many hits. A gun of one shot would have it every time, so it gets least
static func first_shot(shots: int) -> float:
	return clampf(0.08 * shots, 0.08, 0.5)


## What all of these levels do to the damage: 1 without any
static func worth(mine: Dictionary) -> float:
	var n := 0
	for lv: int in mine.values():
		n += lv
	return 1.0 + DMG * n


static func sharp(c: Dictionary, id: String) -> float:
	return worth(on(c, id))


## {"cash", "needs"} for that level (1..MOST) on this weapon. over: a trait makes room for it
static func cost(ability: String, level: int, id: String, it := {}, over := false) -> Dictionary:
	var i := clampi(level, 1, MOST) - 1
	var needs := {(GONE[ability] if GONE.has(ability) else ABILITIES[ability].good): GOODS[i]}
	if PARTS[i] > 0:
		needs["parts"] = PARTS[i]
	if not it.is_empty():
		var tier := clampi(int(it.get("tier", 0)), 0, 3)
		needs["essence"] = ESSENCE[i] + (ESSENCE_TRAIT[tier] if over else 0)
		if tier >= 2 and level == MOST:
			needs["voidglass"] = GLASS
	var own := float(Gear.WEAPONS.get(id, Gear.GUNS.get(id, {})).get("cost", 0))
	return {"cash": CASH[i] + roundi(own * SHARE[i] / 50.0) * 50, "needs": needs}


## The goods that come back for an ability of this level
static func refund(ability: String, level: int, id: String, it := {}) -> Dictionary:
	var sum := {}
	for i in range(1, level + 1):
		var needs: Dictionary = cost(ability, i, id, it).needs
		for g: String in needs:
			sum[g] = int(sum.get(g, 0)) + int(needs[g])
	for g: String in sum:
		sum[g] = floori(sum[g] * BACK)
	return sum


static func say(ability: String, level: int) -> String:
	var d: Dictionary = ABILITIES[ability]
	return String(d.say) % d.show[clampi(level, 1, MOST) - 1]


## "Bleed 2, Stun 1", "" without any
static func line(mine: Dictionary) -> String:
	var out: PackedStringArray = []
	for a: String in mine:
		out.append("%s %d" % [ABILITIES[a].title, mine[a]])
	return ", ".join(out)
