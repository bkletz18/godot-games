class_name SkillTree
## The skill tree of each class, in a shared game. Three branches, eight skills each: "s" Spells, "w" Weapons, "v" Survival.
## Skills and points belong to the player: players[pid].skills {node id: 1} and players[pid].points, one point for everybody at every level.
## A node's id is its class and its slot, "blade_w2". Every class has the same slots, so whoever changes class keeps the shape of their tree (swap).
## What a skill adds ("add") is read with Gear.stat, together with everything else that has numbers. A game against other companies keeps Gear.SKILLS.

const BRANCHES := {"s": "Spells", "w": "Weapons", "v": "Survival"}
const FOR := {"s": "Cast more, hit harder with spells", "w": "Get more out of your weapons", "v": "Stay on your feet"}      # under the name until something in it is learned
## slot in a branch -> what opens it, what it costs
const SLOTS := {"1": ["", 1], "2a": ["1", 1], "2": ["1", 1], "2b": ["1", 1], "3a": ["2", 2], "3": ["2", 2], "3b": ["2", 2], "4": ["3", 3]}
## Numbers that only a kit had before: Gear.perks hands them on, together with the kit's own
const BY_KIT := ["blast", "blast_r", "charge_wait", "turret", "turret_wait", "freeze", "parry_sta"]
## Numbers for the whole company: the best at the table counts, not the sum (Checks.skill)
const COMPANY := ["sell", "loan", "build_cost", "build_hp", "output"]

## [title, icon, what it adds, what it says]
const SPELLS := {
	"1": ["Deep reserves", "mana", {"mana": 15.0}, "+15 mana"],
	"2a": ["Buy four, get one free", "flow", {"free_cast": 1.0}, "Every fifth spell costs no mana"],
	"2": ["Spell power", "power", {"spell": 0.1}, "+10% spell damage"],
	"2b": ["Billable hours", "thrift", {"parry_mana": 8.0}, "A parry gives back 8 more mana"]}
const SURVIVAL := {
	"1": ["Health", "health", {"hp": 15.0}, "+15 health"],
	"2a": ["Stamina", "stamina", {"stamina": 15.0, "regen": 0.07}, "+15 stamina, and it returns 7% faster"],
	"2": ["Stiff drink", "mend", {"flask_shield": 20.0}, "A flask also shields you from the next 20 damage, for 6 s"],
	"2b": ["Narrow escape", "slip", {"slip": 15.0}, "Rolling through a blow gives back 15 stamina"],
	"3a": ["Light feet", "roll", {"roll_cost": -0.2, "speed": 0.05}, "Rolls cost 20% less, and you move 5% faster"],
	"3": ["Close to deadline", "plate", {"grit": 0.2}, "Below a third of your health you move 20% faster, and stamina returns twice as fast"],
	"4": ["Walk it off", "wind", {"wind": 1.0}, "Once every 3 minutes, a blow that would put you down leaves you with 30 health"]}

## What differs: "w" the whole branch, "s" the last four spells, "v" the skill that helps the business
const CLASSES := {
	"blade": {
		"w": {"1": ["Blade work", "blade", {"melee": 0.08}, "+8% melee damage"],
			"2a": ["Riposte", "riposte", {"parry_posture": 0.15, "riposte": 0.25}, "Parries break posture 15% faster. Your next hit within 2 s deals 25% more"],
			"2": ["Open case", "mark", {"mark_long": 3.0}, "Enemies you expose with a parry stay exposed 3 s longer"],
			"2b": ["Sidearm", "aim", {"gun": 0.12}, "+12% gun damage"],
			"3a": ["Bloodthirst", "leech", {"leech": 0.05}, "Heal 5% of the melee damage you deal"],
			"3": ["Closing argument", "blade", {"roll_hit": 0.2}, "For 1.5 s after a roll your blows and shots hit 20% harder"],
			"3b": ["Precedent", "parry", {"parry_sta": 12.0}, "A parry gives back 12 more stamina"],
			"4": ["Class action", "sweep", {"parry_all": 1.0}, "A parry exposes every enemy within 4 m, not only the one you parried"]},
		"s": {"3a": ["Sustained", "sp_blink", {"less_blink": 0.3}, "Objection costs 30% less mana"],
			"3": ["Small letters", "sp_blades", {"sp_blades": 0.3}, "Fine print cuts 30% deeper"],
			"3b": ["Contempt of court", "sp_injunction", {"long_injunction": 1.0}, "Injunction holds an enemy 1 s longer"],
			"4": ["Highest court", "sp_verdict", {"ult": 0.15, "sp_verdict": 0.3}, "Your ultimate charges and hits 15% harder. Final verdict hits 30% harder"]},
		"v": ["Good terms", "terms", {"loan": 0.25}, "The company's loans cost 25% less interest"]},
	"gun": {
		"w": {"1": ["Marksman", "aim", {"gun": 0.09}, "+9% gun damage"],
			"2a": ["Bigger magazines", "mag", {"mag": 0.3}, "+30% shots before a reload, at least one"],
			"2": ["Frozen assets", "pin", {"pin_long": 1.0}, "Enemies you expose with bullets stay exposed 1 s longer"],
			"2b": ["Fast hands", "reload", {"reload": 0.2}, "Reload 20% faster"],
			"3a": ["Weak spots", "weak", {"gun_stagger": 0.6}, "+60% gun damage to staggered enemies"],
			"3": ["Moving market", "aim", {"roll_hit": 0.2}, "For 1.5 s after a roll your blows and shots hit 20% harder"],
			"3b": ["Hard points", "pierce", {"pierce": 2.0}, "Bullets pass through 2 more enemies"],
			"4": ["Explosive exit", "burst", {"gun_blast": 1.0}, "Enemies you shoot dead explode"]},
		"s": {"3a": ["Loose change", "sp_coins", {"sp_coins": 0.3}, "Coin toss hits 30% harder"],
			"3": ["Long rally", "sp_bull", {"long_bull": 3.0}, "Bull market lasts 3 s longer"],
			"3b": ["Offshore", "sp_smoke", {"long_smoke": 2.0}, "Shell company lasts 2 s longer"],
			"4": ["Black Monday", "sp_crash", {"ult": 0.15, "sp_crash": 0.3}, "Your ultimate charges and hits 15% harder. Market crash hits 30% harder"]},
		"v": ["Insider tips", "deals", {"sell": 0.05}, "The company sells goods for 5% more"]},
	"blast": {
		"w": {"1": ["Black powder", "burst", {"blast": 0.1}, "+10% damage from your charges"],
			"2a": ["Wide berth", "radius", {"blast_r": 0.15}, "Your charges reach 15% further"],
			"2": ["Structural damage", "crack", {"crack_long": 2.0}, "Enemies you expose with blasts and heavy blows stay exposed 2 s longer"],
			"2b": ["Launcher drill", "aim", {"gun": 0.09}, "+9% gun damage, the launcher too"],
			"3a": ["Quick fuse", "charge", {"charge_wait": -1.0}, "A new roll charge is ready 1 s sooner"],
			"3": ["Double notice", "sweep", {"charge_two": 1.0}, "A roll leaves a second charge, 1.5 m further on"],
			"3b": ["Exit strategy", "aim", {"roll_hit": 0.2}, "For 1.5 s after a roll your blows and shots hit 20% harder"],
			"4": ["Severance package", "charge", {"charge_dmg": 0.6}, "The charge a roll leaves hits 60% harder"]},
		"s": {"3a": ["Hot desk", "sp_bolt", {"sp_bolt": 0.3}, "Fire bolt hits 30% harder"],
			"3": ["Immediate effect", "sp_mines", {"sp_mines": 0.3}, "Notice period's mines hit 30% harder"],
			"3b": ["Hard landing", "sp_shock", {"sp_shock": 0.4}, "Golden parachute hits 40% harder"],
			"4": ["Act of God", "sp_meteor", {"ult": 0.15, "sp_meteor": 0.3}, "Your ultimate charges and hits 15% harder. Meteor hits 30% harder"]},
		"v": ["Procurement", "frugal", {"build_cost": -0.1}, "The company's buildings cost 10% less"]},
	"engineer": {
		"w": {"1": ["Firm grip", "wrench", {"melee": 0.08}, "+8% melee damage"],
			"2a": ["Copper wiring", "turret", {"turret": 0.18}, "Your turrets hit 18% harder"],
			"2": ["Short circuit", "short", {"short_long": 2.0}, "What your turrets hit stays exposed 2 s longer"],
			"2b": ["Rivet drill", "aim", {"gun": 0.1}, "+10% gun damage"],
			"3a": ["Spare parts", "gears", {"turret_wait": -1.5}, "A new turret is ready 1.5 s sooner"],
			"3": ["Second shift", "turret", {"turret_more": 1.0}, "You can have one more turret at a time"],
			"3b": ["Rush job", "aim", {"roll_hit": 0.2}, "For 1.5 s after a roll your blows and shots hit 20% harder"],
			"4": ["Overtime", "turret", {"turret_left": 5.0, "turret": 0.2}, "Your turrets stay 5 s longer and hit 20% harder"]},
		"s": {"3a": ["High voltage", "sp_chain", {"sp_chain": 0.3}, "Chain lightning hits 30% harder"],
			"3": ["Spare battery", "sp_coil", {"long_coil": 4.0}, "Tesla coil lasts 4 s longer"],
			"3b": ["Packet loss", "sp_barrier", {"long_barrier": 4.0}, "Firewall lasts 4 s longer"],
			"4": ["Critical load", "sp_void", {"ult": 0.15, "long_void": 1.5}, "Your ultimate charges and hits 15% harder. Magnet well pulls 1.5 s longer"]},
		"v": ["Efficiency", "output", {"output": 0.1}, "Everything the company owns works 10% faster"]},
	"medic": {
		"w": {"1": ["Steady hand", "aim", {"gun": 0.09}, "+9% gun damage"],
			"2a": ["Bigger magazines", "mag", {"mag": 0.3}, "+30% shots before a reload, at least one"],
			"2": ["Strong dose", "dose", {"dose_long": 2.0}, "Enemies you expose with bullets and third blows stay exposed 2 s longer"],
			"2b": ["Scalpel", "blade", {"melee": 0.1}, "+10% melee damage"],
			"3a": ["On the rounds", "aim", {"roll_hit": 0.2}, "For 1.5 s after a roll your blows and shots hit 20% harder"],
			"3": ["Bedside manner", "health", {"parry_heal": 6.0}, "A parry heals you for 6"],
			"3b": ["Blood bank", "leech", {"leech": 0.05}, "Heal 5% of the melee damage you deal"],
			"4": ["Full coverage", "shield", {"cover": 0.6}, "The shields your parries give soak up 60% more"]},
		"s": {"3a": ["Long visit", "sp_heal", {"long_heal": 3.0}, "Healing circle lasts 3 s longer"],
			"3": ["Rich blood", "sp_transfuse", {"sp_transfuse": 0.35}, "Transfusion hits 35% harder"],
			"3b": ["In network", "sp_ward", {"less_ward": 0.3}, "Ward costs 30% less mana"],
			"4": ["Long isolation", "sp_quarantine", {"ult": 0.15, "long_quarantine": 2.5}, "Your ultimate charges and hits 15% harder. Quarantine lasts 2.5 s longer"]},
		"v": ["Safety standards", "hardhat", {"build_hp": 0.25}, "The company's buildings take 25% less damage"]},
	"mage": {
		"w": {"1": ["Channeling", "power", {"gun": 0.09}, "+9% damage with wands and staffs"],
			"2a": ["Quick wrist", "reload", {"reload": 0.2}, "Reload 20% faster"],
			"2": ["Deep cold", "cold", {"freeze": 0.3}, "What you freeze stays frozen 0.3 s longer"],
			"2b": ["Walking stick", "blade", {"melee": 0.1}, "+10% melee damage"],
			"3a": ["Walk and talk", "aim", {"roll_hit": 0.2}, "For 1.5 s after a roll your blows and shots hit 20% harder"],
			"3": ["Cold shoulder", "sp_frost", {"roll_chill": 1.0}, "A roll chills every enemy within 2.5 m"],
			"3b": ["Cold case", "cold", {"cold_long": 3.0}, "Enemies you froze stay exposed 3 s longer"],
			"4": ["Break room", "shatter", {"shatter": 0.5}, "Frozen enemies shatter 50% harder"]},
		"s": {"3a": ["Cool head", "sp_frost", {"less_frost": 0.3}, "Frost burst costs 30% less mana"],
			"3": ["Sharp point", "sp_lance", {"sp_lance": 0.3}, "Ice lance hits 30% harder"],
			"3b": ["Slow roll", "sp_orb", {"long_orb": 2.0}, "Frozen orb rolls 2 s longer"],
			"4": ["Hiring freeze", "sp_blizzard", {"ult": 0.15, "long_blizzard": 2.0}, "Your ultimate charges and hits 15% harder. Blizzard lasts 2 s longer"]},
		"v": ["Efficiency", "output", {"output": 0.1}, "Everything the company owns works 10% faster"]}}

const WIND_WAIT := 180.0              # Walk it off: seconds until it works again
const WIND_HP := 30.0
const PARRY_ALL := 4.0                # Class action: metres
const FREE_EVERY := 5                 # Buy four, get one free
const ROLL_HIT := 1.5                 # seconds after a roll in which "roll_hit" counts
const ROLL_CHILL := 2.5               # Cold shoulder: metres
const GRIT := 0.34                    # Close to deadline: below this share of your health
const SHIELD_TIME := 6.0
const APART := 1.5                    # Double notice: metres between the two charges
## Skills that only make a number bigger. At most nine in a tree: the rest should change how you play, because the mystery box gives plain numbers too
const PLAIN := ["mana", "spell", "hp", "stamina", "regen", "melee", "gun", "mag", "reload", "blast", "blast_r", "turret", "sell", "loan", "build_cost", "build_hp", "output"]

static var _nodes := {}               # class -> {id: node}


## The tree of a class (a Gear.FAMILIES key): {id: {"id","branch","slot","from": the id that opens it or "","cost","title","icon","add","about"}}. {} without a class
static func nodes(f: String) -> Dictionary:
	if not CLASSES.has(f):
		return {}
	if not _nodes.has(f):
		var own: Dictionary = CLASSES[f]
		var rows := {"s": SPELLS.merged(own.s), "w": own.w, "v": SURVIVAL.merged({"3b": own.v})}
		var out := {}
		for br: String in BRANCHES:
			for slot: String in SLOTS:
				var d: Array = rows[br][slot]
				var after := String(SLOTS[slot][0])
				var id := "%s_%s%s" % [f, br, slot]
				out[id] = {"id": id, "branch": br, "slot": slot, "from": "" if after == "" else "%s_%s%s" % [f, br, after], "cost": int(SLOTS[slot][1]),
					"title": d[0], "icon": d[1], "add": d[2], "about": d[3]}
		_nodes[f] = out
	return _nodes[f]


## One skill, {} if there is none of that id
static func node(id: String) -> Dictionary:
	return nodes(id.get_slice("_", 0)).get(id, {})


## Points spent
static func spent(skills: Dictionary) -> int:
	var n := 0
	for id: String in skills:
		n += int(node(id).get("cost", 0))
	return n


## "" = this player (class f) can learn it now, otherwise why not
static func can_learn(f: String, skills: Dictionary, points: int, id: String) -> String:
	if f == "":
		return "Pick a class first"
	var d := node(id)
	if d.is_empty():
		return "No such skill"
	if not nodes(f).has(id):
		return "That skill belongs to another class"
	if skills.has(id):
		return "Learned"
	if d.from != "" and not skills.has(d.from):
		return "Learn %s first" % node(d.from).title
	var miss := int(d.cost) - points
	return "You need %d more skill point%s" % [miss, "" if miss == 1 else "s"] if miss > 0 else ""


## The same places in another class's tree, for whoever changes class
static func swap(skills: Dictionary, f: String) -> Dictionary:
	var out := {}
	for id: String in skills:
		if not node(id).is_empty() and CLASSES.has(f):
			out[f + "_" + id.get_slice("_", 1)] = 1
	return out
