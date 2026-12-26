extends RefCounted
## The forge: abilities a player puts on a weapon or gun, on top of its own attacks. They never replace an attack.
## Kept on the company as forged = {weapon id: {ability id: level 1..MOST}}, by base id like "hone", so a found item of that kind has them too.
## What the hits do is in combat/forged.gd, the buying in sim/smith.gd, the page in ui/p_forge.gd.
## No class_name on purpose: a new global name needs the project to be imported again. Others reach it as Gear.Forge.

const MOST := 3                        # levels of one ability
const SLOTS := 2                       # abilities on one weapon
const SLOTS_RELIC := 3                 # and on one that costs a relic
const REACH := 9.0                     # metres from the smith, the same as the use key
const BACK := 0.5                      # share of the goods that comes back when an ability is taken off
const CASH := [600, 1400, 3000]        # for each level
## Goods for each level. "main" is the ability's own ("good"); from the second level on it takes machine parts as well
const GOODS := [8, 14, 20]
const PARTS := [0, 3, 6]

## for: "melee", "gun", "magic". lv: the number for each level. say: what the page writes, %s is the number from "show" (or lv).
## good: what it is made of. sign: a UiGlyph. color: its glow
const ABILITIES := {
	"bleed": {"title": "Bleed", "for": ["melee", "gun", "magic"], "good": "steel", "lv": [0.12, 0.18, 0.25], "show": ["12%", "18%", "25%"], "sign": "f_bleed", "color": Color("e0463c"),
		"about": "Hits leave a wound", "say": "The wound takes another %s of the damage over a few seconds"},
	"stun": {"title": "Stun", "for": ["melee", "gun", "magic"], "good": "steel", "lv": [6, 5, 4], "show": ["sixth", "fifth", "fourth"], "sign": "f_stun", "color": Color("ffe08a"),
		"about": "Every few hits stop an enemy", "say": "Every %s hit stops it for a second. Bosses lose balance instead"},
	"burn": {"title": "Burn", "for": ["melee", "gun", "magic"], "good": "fuel", "lv": [2.0, 3.0, 4.5], "show": ["2", "3", "4.5"], "sign": "f_burn", "color": Color("ff8a3c"),
		"about": "Hits set fire", "say": "Each hit adds %s fire damage, however small the hit. Best on fast weapons"},
	"frost": {"title": "Frost", "for": ["melee", "gun", "magic"], "good": "crystal", "lv": [8, 7, 6], "show": ["eighth", "seventh", "sixth"], "sign": "f_frost", "color": Color("9fdcff"),
		"about": "Hits slow, then freeze", "say": "Hits slow. Every %s hit freezes for a moment, and a heavy blow shatters the ice"},
	"spark": {"title": "Chain spark", "for": ["melee", "gun", "magic"], "good": "crystal", "lv": [0.2, 0.3, 0.4], "show": ["20%", "30%", "40%"], "sign": "power", "color": Color("b9a2ff"),
		"about": "Hits jump to one more enemy", "say": "A spark takes %s of the damage to another enemy within 5 m"},
	"drain": {"title": "Life drain", "for": ["melee", "gun", "magic"], "good": "crystal", "lv": [0.015, 0.025, 0.035], "show": ["1.5%", "2.5%", "3.5%"], "sign": "f_drain", "color": Color("ff6f91"),
		"about": "Hits heal you a little", "say": "You get %s of the damage back as health"},
	"knock": {"title": "Knockback", "for": ["melee", "gun", "magic"], "good": "steel", "lv": [0.5, 0.8, 1.1], "show": ["0.5", "0.8", "1.1"], "sign": "f_knock", "color": Color("d9c0a0"),
		"about": "Hits push enemies away", "say": "Each hit pushes %s m. Bosses stand firm"},
	"reload": {"title": "Fast reload", "for": ["gun"], "good": "steel", "lv": [0.2, 0.35, 0.5], "show": ["20%", "35%", "50%"], "sign": "f_reload", "color": Color("ffb938"),
		"about": "Reloads faster", "say": "Reloads %s faster"},
	"mag": {"title": "Big magazine", "for": ["gun"], "good": "steel", "lv": [0.2, 0.35, 0.5], "show": ["20%", "35%", "50%"], "sign": "f_mag", "color": Color("e8c27a"),
		"about": "More shots before a reload", "say": "Holds %s more shots, at least one"},
	"pierce": {"title": "Piercing", "for": ["gun"], "good": "crystal", "lv": [1, 2, 3], "show": ["1 more enemy", "2 more enemies", "3 more enemies"], "sign": "f_pierce", "color": Color("8ff0d0"),
		"about": "Shots go through enemies", "say": "Shots go through %s"},
	"reach": {"title": "Long reach", "for": ["melee"], "good": "steel", "lv": [0.3, 0.5, 0.7], "show": ["0.3", "0.5", "0.7"], "sign": "f_reach", "color": Color("c9d6ff"),
		"about": "Hits from further away", "say": "Reaches %s m further"},
	"quick": {"title": "Quick hands", "for": ["melee"], "good": "fuel", "lv": [0.08, 0.12, 0.16], "show": ["8%", "12%", "16%"], "sign": "f_quick", "color": Color("cdf25a"),
		"about": "Swings faster", "say": "Swings %s faster"},
	# for the magic items. "soon": nothing does what they say yet, so no page offers them
	"echo": {"soon": true, "title": "Echo", "for": ["magic"], "good": "crystal", "lv": [0.3, 0.4, 0.5], "show": ["30%", "40%", "50%"], "sign": "spells", "color": Color("d8b8ff"),
		"about": "The spell happens again, weaker", "say": "It happens a second time, at %s"},
	"free": {"soon": true, "title": "Free cast", "for": ["magic"], "good": "crystal", "lv": [6, 5, 4], "show": ["sixth", "fifth", "fourth"], "sign": "spells", "color": Color("a8c8ff"),
		"about": "Some uses cost nothing", "say": "Every %s use costs nothing"}}


## "melee", "gun", "magic", or "" for something that cannot be forged
static func kind(id: String) -> String:
	var d: Dictionary = Gear.WEAPONS.get(id, Gear.GUNS.get(id, {}))
	return "" if d.is_empty() else "magic" if d.get("magic", false) else "gun" if Gear.GUNS.has(id) else "melee"


static func fits(ability: String, id: String) -> bool:
	if not ABILITIES.has(ability) or not kind(id) in ABILITIES[ability].for:
		return false
	match ability:
		"pierce":
			return not Gear.GUNS[id].has("blast")      # a shell goes off at the first thing it meets
		"mag":
			return int(Gear.GUNS[id].mag) > 1          # a second shot in a gun of one would be worth far more than anything else here
	return true


## Every ability that can go on it, in the order of the table
static func choices(id: String) -> Array:
	return ABILITIES.keys().filter(func(a: String) -> bool: return fits(a, id) and not ABILITIES[a].get("soon", false))


static func slots(id: String) -> int:
	return SLOTS_RELIC if int(Gear.WEAPONS.get(id, Gear.GUNS.get(id, {})).get("relic", 0)) > 0 else SLOTS


## What is on a weapon: {ability: level}. c: a company, or Sim.look. Whatever does not belong there is left out
static func on(c: Dictionary, id: String) -> Dictionary:
	var all: Variant = c.get("forged")
	var mine: Variant = all.get(id) if all is Dictionary else null
	var out := {}
	if mine is Dictionary:
		for a: Variant in mine:
			if a is String and fits(a, id) and int(mine[a]) > 0 and out.size() < slots(id):
				out[a] = clampi(int(mine[a]), 1, MOST)
	return out


## The number of an ability on a weapon, 0 without it
static func num(c: Dictionary, id: String, ability: String) -> float:
	var lv := int(on(c, id).get(ability, 0))
	return float(ABILITIES[ability].lv[lv - 1]) if lv > 0 else 0.0


## {"cash", "needs"} for that level (1..MOST)
static func cost(ability: String, level: int) -> Dictionary:
	var i := clampi(level, 1, MOST) - 1
	var needs := {ABILITIES[ability].good: GOODS[i]}
	if PARTS[i] > 0:
		needs["parts"] = PARTS[i]
	return {"cash": CASH[i], "needs": needs}


## The goods that come back for an ability of this level
static func refund(ability: String, level: int) -> Dictionary:
	var sum := {}
	for i in range(1, level + 1):
		var needs: Dictionary = cost(ability, i).needs
		for g: String in needs:
			sum[g] = int(sum.get(g, 0)) + int(needs[g])
	for g: String in sum:
		sum[g] = floori(sum[g] * BACK)
	return sum


static func say(ability: String, level: int) -> String:
	var d: Dictionary = ABILITIES[ability]
	return String(d.say) % d.show[clampi(level, 1, MOST) - 1]


## "Bleed 2, Stun 1", "" without any
static func line(c: Dictionary, id: String) -> String:
	var out: PackedStringArray = []
	var mine := on(c, id)
	for a: String in mine:
		out.append("%s %d" % [ABILITIES[a].title, mine[a]])
	return ", ".join(out)
