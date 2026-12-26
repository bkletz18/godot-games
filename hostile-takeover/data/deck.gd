class_name Deck
extends RefCounted
## The cards you rip out of packs (data/packs.gd) and stack on your moves. What they do in a fight is in combat/deck_fx.gd, who gets, swaps and
## trades them is in sim/deck.gd, the screens are ui/p_deck.gd and ui/rip.gd.
##
## How a build works: five moves can hold a stack. The move says when, the effect card at the bottom says what, boosters on top say how strong.
## A stack needs an effect first. Merger lets a second effect in. One Legendary in a stack, and no card twice.
## A second copy of a card raises its level, up to 3: half as much again, then twice as much.
## players[pid].deck = {"bag": [card, ...], "on": {move: [card, ...]}, "seen": {id: true}, "ask": the open trade}, a card is {"c": its number, "id", "lv", "bound": true or missing}.
## Shared games only. A new game starts without any.

const TIERS := ["Common", "Uncommon", "Rare", "Legendary"]
const COLORS: Array[Color] = [Color("b9b2a4"), Color("63c07a"), Color("5aa2ff"), Color("ffb02e")]
const LEVELS := 3
const PART := [1.0, 1.5, 2.0]          # what each level does, times what is written on the card
const WORTH := [3, 6, 14, 30]          # essence for a card that is let go, times its level

const SLOTS := ["attack", "parry", "roll", "spell", "ultimate"]
const SLOT := {
	"attack": {"title": "Attack", "when": "Your third hit in a row, or every fifth bullet that lands"},
	"parry": {"title": "Parry", "when": "Your parry"},
	"roll": {"title": "Roll", "when": "Your roll"},
	"spell": {"title": "Spell", "when": "Your spell"},
	"ultimate": {"title": "Ultimate", "when": "Your ultimate"}}
## How far a company is: moves open, cards in a stack, and what brings the next step (sim/deck.gd sets companies[cid].deck_step and never takes it back)
const STEPS := [[2, 2, "Clear a nest"], [3, 2, "Take the ore depot"], [4, 3, "Build the siege camp"], [5, 3, ""]]

## id: [title, tier, is it an effect?, world ("" = every world), school, rule, a line for the fun of it, tags]
## {5} in a rule is a number that grows with the level, {1/2/3} says it for each level (see n). Tags of an effect: what it does. Of a booster: what an effect needs so that it helps.
##   hit = deals damage, area = has a reach, stay = lasts, ground = leaves something behind, give = heals, shields or feeds players
const CARDS := {
	"burn": ["Burn notice", 0, true, "", "Fire", "Leaves burning ground.", "You have thirty seconds to clear your desk.", "hit area stay ground"],
	"cold": ["Cold call", 0, true, "", "Frost", "A burst of frost that slows enemies.", "We've been trying to reach you about your land.", "hit area stay"],
	"zap": ["Static memo", 0, true, "", "Storm", "Lightning hits two enemies nearby.", "All staff. Effective immediately.", "hit"],
	"push": ["Pushback", 1, true, "", "Force", "Throws enemies back.", "Let's circle back. You first.", "hit area"],
	"heal": ["Health benefits", 1, true, "", "Life", "Heals you a little.", "Dental not included.", "give"],
	"shell": ["Shell company", 2, true, "", "Ward", "Puts a shield around you.", "It owns itself. Don't ask who owns that.", "give stay"],
	"hole": ["Black hole budget", 2, true, "", "Void", "Drags enemies into one spot.", "Nobody knows where the money went.", "hit area stay ground"],
	"twin": ["Body double", 3, true, "", "Shadow", "A ghost repeats the move at half damage.", "Two salaries. One of you is real.", "hit area"],
	"take": ["Hostile takeover", 3, true, "", "Contract", "One enemy fights for you for 5 seconds. Not bosses.", "Sign here, here and here.", "stay"],
	"wide": ["Expansion", 0, false, "", "Reach", "Reaches {30}% wider.", "We've outgrown the forest.", "area"],
	"long": ["Overtime", 0, false, "", "Time", "Lasts {50}% longer.", "You can sleep when we're profitable.", "stay"],
	"boss": ["Small print", 0, false, "", "Law", "{25}% stronger on bosses.", "Read page 94. He didn't.", "hit"],
	"copy": ["Carbon copy", 1, false, "", "Echo", "Happens again half a second later at {50}% strength.", "Same threat, second notice.", ""],
	"jump": ["Chain of command", 1, false, "", "Spread", "Jumps to {1/2/3} more enemies.", "It's not my problem. It's his.", "hit"],
	"kick": ["Kickback", 1, false, "", "Mana", "Gives you {3} mana for each enemy it hits.", "Call it a consulting fee.", "hit"],
	"time": ["Insider timing", 2, false, "", "Timing", "Perfect timing makes it {100}% stronger.", "I had a feeling you'd swing there.", ""],
	"grow": ["Compound interest", 2, false, "", "Growth", "{10}% stronger each time you use it, until you get hurt.", "Patience is just greed with a calendar.", ""],
	"boom": ["Liquidation", 2, false, "", "Blast", "Enemies it kills explode.", "Everything must go.", "hit"],
	"gold": ["Golden clause", 3, false, "", "Power", "{100}% stronger, but costs 5 health.", "My signature costs blood. Mostly yours.", ""],
	"join": ["Joint venture", 3, false, "", "Fusion", "Put a second effect card on top and both happen.", "Two terrible ideas, one logo.", ""],
	"crop": ["Crop duster", 0, true, "farm", "Poison", "Leaves a cloud that poisons enemies for 4 seconds.", "Organic. Technically.", "hit area stay ground"],
	"crow": ["Scarecrow", 0, true, "farm", "Lure", "Enemies attack the scarecrow first for 3 seconds.", "He was outstanding in his field.", "area stay ground"],
	"fork": ["Pitchfork mob", 0, true, "farm", "Crew", "Three farmhands rush in and hit once each.", "They were promised a pizza party.", "hit"],
	"mud": ["Mud season", 0, true, "farm", "Earth", "Leaves mud that slows enemies by 40%.", "Dress code: boots.", "area stay ground"],
	"hay": ["Hay bale", 0, true, "farm", "Force", "Rolls a bale that knocks enemies down.", "Heads up. Too late.", "hit area"],
	"bee": ["Plan bee", 0, true, "farm", "Swarm", "Bees sting the nearest enemy 5 times.", "Plan A had fewer stingers.", "hit"],
	"lunch": ["Lunch break", 0, true, "farm", "Life", "Drops bread that heals whoever picks it up.", "Thirty minutes. Unpaid.", "give ground stay"],
	"early": ["Early bird", 0, false, "farm", "Timing", "The first use in each fight is {100}% stronger.", "The worm filed a complaint.", ""],
	"harv": ["Harvest bonus", 0, false, "farm", "Life", "Each enemy it kills heals you for {3}.", "You reap what they sow.", "hit"],
	"bulk": ["Bulk order", 0, false, "farm", "Growth", "{15}% stronger for each enemy it hits, up to {60}%.", "Cheaper by the dozen.", "hit"],
	"fresh": ["Fresh start", 0, false, "farm", "Vigor", "{25}% stronger while your health is full.", "New day, same grudge.", ""],
	"fert": ["Fertilizer", 0, false, "farm", "Growth", "Whatever it leaves on the ground keeps spreading.", "Don't ask what it's made of.", "ground"],
	"turf": ["Home turf", 0, false, "farm", "Land", "{30}% stronger on land your company owns.", "You're standing on my balance sheet.", ""],
	"rain": ["Rainy day fund", 0, false, "farm", "Vigor", "{40}% stronger while you are below a third health.", "It's pouring.", ""],
	"thresh": ["Thresher", 1, true, "farm", "Blade", "Blades spin around you for 3 seconds.", "Please keep your arms inside.", "hit area stay"],
	"dog": ["Watchdog", 1, true, "farm", "Beast", "A hound holds one enemy still for 2 seconds.", "He has a good feeling about your leg.", "hit stay"],
	"thorn": ["Thornfence", 1, true, "farm", "Thorn", "Raises a wall of thorns that cuts and blocks.", "Good fences make good corpses.", "hit area stay ground"],
	"tract": ["Tractor pull", 1, true, "farm", "Force", "Pulls the farthest enemy right to you.", "Come see me in my office.", "hit"],
	"hens": ["Hen house", 1, true, "farm", "Lure", "Hens burst out and nearby enemies miss their next attack.", "Management has flown the coop.", "area"],
	"union": ["Union rep", 1, false, "farm", "Crew", "{10}% stronger for each teammate nearby, up to {30}%.", "There's power in numbers. Mostly ours.", ""],
	"shift": ["Second shift", 1, false, "farm", "Echo", "Every fourth use happens twice.", "Nobody asked if you were tired.", ""],
	"rotate": ["Crop rotation", 1, false, "farm", "Flow", "{40}% stronger if your last move was a different one.", "Never plant the same punch twice.", ""],
	"middle": ["Middleman", 1, false, "farm", "Focus", "{35}% stronger if it hits only one enemy.", "He takes a cut. So do you.", "hit"],
	"range": ["Free range", 1, false, "farm", "Reach", "{25}% stronger on enemies far from you.", "They can run. It's encouraged.", "hit"],
	"leave": ["Paid leave", 1, false, "farm", "Ward", "Nothing can hurt you for half a second after it.", "Out of office. Out of reach.", ""],
	"petty": ["Petty cash", 1, false, "farm", "Fortune", "Enemies it kills drop money.", "Check the couch. Check the corpse.", "hit"],
	"bulls": ["Stampede", 2, true, "farm", "Beast", "A herd charges across the whole fight.", "The market is feeling bullish.", "hit area"],
	"twist": ["Twister", 2, true, "farm", "Storm", "A tornado wanders for 4 seconds and lifts enemies.", "A light restructuring.", "hit area stay ground"],
	"silo": ["Grain avalanche", 2, true, "farm", "Earth", "Buries enemies so they can't move for 2 seconds.", "Death by carbs.", "hit area stay"],
	"moon": ["Harvest moon", 2, true, "farm", "Life", "Moonlight heals your team and burns enemies.", "Overtime, but beautiful.", "hit area stay ground give"],
	"grab": ["Land grab", 2, true, "farm", "Land", "Claims a square where your team takes 20% less damage.", "Mine. Also that bit.", "area stay ground"],
	"seed": ["Seed money", 2, false, "farm", "Time", "Plants a seed that does it all again 4 seconds later.", "Give it time. Give them none.", ""],
	"family": ["Family business", 2, false, "farm", "Crew", "A nearby teammate does it too, at {50}% strength.", "You can't quit. You're my nephew.", ""],
	"share": ["Sharecropper", 2, false, "farm", "Life", "Healing, shields and mana from it go to your whole team.", "What's mine is ours. Read the lease.", "give"],
	"bumper": ["Bumper crop", 2, false, "farm", "Power", "Every fifth use is {200}% stronger.", "Four lean years, then this.", ""],
	"squat": ["Squatter's rights", 2, false, "farm", "Focus", "{60}% stronger if you stood still for a second first.", "I live here now.", ""],
	"reaper": ["Reaper of accounts", 3, true, "farm", "Death", "Enemies below 20% health die at once. Not bosses.", "Your balance is overdue.", "hit area"],
	"mother": ["Mother Harvest", 3, true, "farm", "Growth", "A root giant fights beside you for 6 seconds.", "She has outlived better firms.", "hit area stay"],
	"actgod": ["Act of God", 3, true, "farm", "Storm", "Lightning, hail and wind hit everyone for 4 seconds.", "Not covered by your policy.", "hit area stay ground"],
	"lease": ["Eternal lease", 3, false, "farm", "Time", "What it leaves behind stays until you use the move again.", "Term: forever. Deposit: also forever.", "ground"],
	"rock": ["Rockslide", 0, true, "hills", "Earth", "Stones roll down and knock enemies over.", "Gravity is on the payroll.", "hit area"],
	"dust": ["Coal dust", 0, true, "hills", "Blast", "Leaves a black cloud. The next hit on it explodes.", "No smoking. We mean it.", "hit area stay ground"],
	"canary": ["Canary", 0, true, "hills", "Mark", "Marks one enemy to take 20% more damage for 4 seconds.", "When she stops singing, start running.", "stay"],
	"pick": ["Axe to grind", 0, true, "hills", "Blade", "Throws a pickaxe through a whole line of enemies.", "Nothing personal. It's a tool.", "hit"],
	"shard": ["Shard spray", 0, true, "hills", "Crystal", "Crystal splinters fly out in a fan and make enemies bleed.", "Please rate our glasswork.", "hit area"],
	"slag": ["Slag bucket", 0, true, "hills", "Fire", "Molten slag sticks to one enemy and burns.", "One lump or two?", "hit stay"],
	"quake": ["Tremor", 0, true, "hills", "Earth", "Stuns every enemy close to you for a moment.", "The hill cleared its throat.", "hit area stay"],
	"hat": ["Hard hat", 0, false, "hills", "Ward", "You take {15}% less damage for 2 seconds after it.", "Safety third.", ""],
	"heavy": ["Heavy load", 0, false, "hills", "Power", "{35}% stronger, but it lands a moment later.", "Lift with your grudge.", ""],
	"rust": ["Rust clause", 0, false, "hills", "Rust", "{40}% stronger against armoured enemies.", "Warranty void.", "hit"],
	"toe": ["Steel toe", 0, false, "hills", "Force", "Knocks back every enemy it hits.", "Best foot forward.", "hit"],
	"vein": ["Vein finder", 0, false, "hills", "Focus", "{30}% stronger on enemies that are slowed or stunned.", "Follow the crack.", "hit"],
	"down": ["Down payment", 0, false, "hills", "Focus", "The first enemy it hits takes {100}% more damage.", "The rest in monthly instalments.", "hit"],
	"gravel": ["Loose gravel", 0, false, "hills", "Earth", "Slows every enemy it hits for a second.", "Mind your step.", "hit"],
	"hook": ["Grapple hook", 1, true, "hills", "Force", "Pulls you to the enemy in front of you.", "Let's take this closer.", "hit"],
	"cart": ["Runaway cart", 1, true, "hills", "Blast", "A mine cart races ahead and explodes.", "The brakes are a budget item.", "hit area"],
	"turret": ["Turret permit", 1, true, "hills", "Machine", "Builds a small gun that fires for 5 seconds.", "Approved, stamped, loaded.", "hit area stay ground"],
	"lance": ["Crystal lance", 1, true, "hills", "Crystal", "A spike bursts out under an enemy and throws it up.", "A growth opportunity.", "hit area"],
	"magnet": ["Lodestone", 1, true, "hills", "Ward", "Stops every shot fired near you for 3 seconds.", "Return to sender.", "area stay"],
	"fault": ["Fault line", 1, false, "hills", "Spread", "It also goes left and right at {50}% strength.", "Nobody's fault but yours.", ""],
	"valve": ["Pressure valve", 1, false, "hills", "Rage", "Each hit you take makes the next use {10}% stronger, up to {50}%.", "Do not open. Do not close.", ""],
	"whet": ["Whetstone", 1, false, "hills", "Blade", "Enemies bleed for another {30}% over 3 seconds.", "Sharp suit. Sharper everything.", "hit"],
	"double": ["Double shift", 1, false, "hills", "Timing", "{50}% stronger right after a parry.", "Clock in. Clock them.", ""],
	"blast": ["Blasting cap", 1, false, "hills", "Blast", "It ends with a small explosion.", "Fire in the whole department.", ""],
	"refine": ["Refined violence", 1, false, "hills", "Mana", "Enemies it hits charge your ultimate.", "Pain in, power out.", "hit"],
	"hazard": ["Hazard pay", 1, false, "hills", "Rage", "{8}% stronger for each enemy near you, up to {40}%.", "Danger money. Emphasis on danger.", ""],
	"golem": ["Golem on loan", 2, true, "hills", "Machine", "A stone golem fights beside you for 6 seconds.", "Return with a full tank.", "hit area stay"],
	"cave": ["Cave-in", 2, true, "hills", "Earth", "Rocks fall over a wide area for 3 seconds.", "The ceiling has been reached.", "hit area stay ground"],
	"forge": ["Forge breath", 2, true, "hills", "Fire", "You breathe fire in front of you for 2 seconds.", "Somebody had the furnace special.", "hit area stay"],
	"prison": ["Crystal prison", 2, true, "hills", "Crystal", "Locks one enemy in crystal, then shatters onto the rest.", "A transparent process.", "hit area stay"],
	"skin": ["Living armour", 2, true, "hills", "Ward", "The next 3 hits do nothing to you.", "Thick skin. Thicker lawyers.", "stay"],
	"lode": ["Motherlode", 2, false, "hills", "Fortune", "One time in six it is {300}% stronger.", "Dig here. No, here.", ""],
	"react": ["Chain reaction", 2, false, "hills", "Spread", "Each enemy it kills sets it off again on the spot.", "One thing led to another.", "hit"],
	"steam": ["Head of steam", 2, false, "hills", "Time", "{20}% stronger for every 5 seconds you wait, up to {100}%.", "He counts to ten. Slowly.", ""],
	"key": ["Keystone", 2, false, "hills", "Law", "Every card under it counts as one level higher.", "Pull it out and see.", ""],
	"supply": ["Supply line", 2, false, "hills", "Flow", "Your other moves are ready {1/1.5/2} seconds sooner.", "Next day delivery of violence.", ""],
	"fist": ["The mountain moves in", 3, true, "hills", "Earth", "A giant stone fist crushes and stuns everything it hits.", "It has read the zoning laws.", "hit area stay"],
	"wyrm": ["Drill wyrm", 3, true, "hills", "Machine", "A drill serpent bursts up and swallows weaker enemies.", "We dug too deep. It dug back.", "hit area"],
	"heart": ["Heart of the hill", 3, false, "hills", "Life", "You heal for {10}% of the damage it does.", "It beats once a century. Today.", "hit"],
	"sole": ["Sole proprietor", 3, false, "hills", "Power", "{300}% stronger if it is the only booster in the stack.", "No partners. No witnesses.", ""],}
## What the tags are called when a booster has nothing to work on
const NEEDS := {"hit": "deals damage", "area": "has a reach", "stay": "lasts a while", "ground": "leaves something on the ground", "give": "heals, shields or gives mana"}


static func title(id: String) -> String:
	return CARDS[id][0]


static func tier(id: String) -> int:
	return CARDS[id][1]


static func is_effect(id: String) -> bool:
	return CARDS[id][2]


static func world(id: String) -> String:
	return CARDS[id][3]


static func tags(id: String) -> PackedStringArray:
	return String(CARDS[id][7]).split(" ", false)


## Everything a pack of this world can hold at one rarity
static func pool(where: String, t: int) -> Array:
	return CARDS.keys().filter(func(id: String) -> bool: return CARDS[id][1] == t and CARDS[id][3] in ["", where])


## The i-th number in the rule of a card at this level. The fight reads its numbers here, so a card never says something else than it does
static func n(id: String, lv: int, i := 0) -> float:
	var found := _numbers().search_all(CARDS[id][5])
	if i >= found.size():
		return 0.0
	var each := found[i].get_string(1).split("/")      # {5} grows by PART, {1/2/3} says every level itself
	lv = clampi(lv, 1, LEVELS)
	return float(each[lv - 1]) if each.size() == LEVELS else roundf(float(each[0]) * PART[lv - 1])


static func rule(id: String, lv := 1) -> String:
	var text: String = CARDS[id][5]
	var found := _numbers().search_all(text)
	for i in found.size():
		text = text.replace(found[i].get_string(0), String.num(n(id, lv, i), 1).trim_suffix(".0"))
	return text.replace(" 1 more enemies", " another enemy").replace(" 1 seconds", " 1 second")


static var _find: RegEx


static func _numbers() -> RegEx:
	if _find == null:
		_find = RegEx.create_from_string("\\{([\\d./]+)\\}")
	return _find


# ---- a player's cards ----

static func of(p: Dictionary) -> Dictionary:
	var d: Variant = p.get("deck")
	return d if d is Dictionary else {}


static func bag(p: Dictionary) -> Array:
	return of(p).get("bag", [])


static func stack(p: Dictionary, slot: String) -> Array:
	return of(p).get("on", {}).get(slot, [])


static func find(list: Array, c: int) -> Dictionary:
	for x: Dictionary in list:
		if int(x.c) == c:
			return x
	return {}


static func step_of(company: Dictionary) -> Array:
	return STEPS[clampi(int(company.get("deck_step", 0)), 0, STEPS.size() - 1)]


static func is_open(company: Dictionary, slot: String) -> bool:
	return SLOTS.find(slot) < int(step_of(company)[0])


## What opens this move, "" when it is open
static func locked(company: Dictionary, slot: String) -> String:
	if is_open(company, slot):
		return ""
	return STEPS[clampi(SLOTS.find(slot) - 2, 0, STEPS.size() - 1)][2]


## "" = this card may go on top of that stack, otherwise why not
static func why_not(company: Dictionary, on: Array, slot: String, id: String) -> String:
	if not SLOT.has(slot) or not CARDS.has(id):
		return "There is no such move"
	if not is_open(company, slot):
		return "%s opens later: %s" % [SLOT[slot].title, locked(company, slot).to_lower()]
	if on.any(func(x: Dictionary) -> bool: return x.id == id):
		return "%s is in this stack already" % title(id)
	if on.size() >= int(step_of(company)[1]):
		return "This stack is full"
	var effects := on.filter(func(x: Dictionary) -> bool: return is_effect(x.id)).size()
	if not is_effect(id) and on.is_empty():
		return "Start with an effect card. Boosters go on top of it"
	if is_effect(id) and effects > 0 and (effects > 1 or not on.any(func(x: Dictionary) -> bool: return x.id == "join")):
		return "Only one effect in a stack. Joint venture lets a second one in"
	if tier(id) == TIERS.size() - 1 and on.any(func(x: Dictionary) -> bool: return tier(x.id) == TIERS.size() - 1):
		return "Only one Legendary in a stack"
	return ""


## Does this booster help any effect of the stack? "" = yes, otherwise what is missing
static func idle(on: Array, id: String) -> String:
	if is_effect(id):
		return ""
	var needs := tags(id)
	if needs.is_empty() or on.any(func(x: Dictionary) -> bool: return is_effect(x.id) and needs[0] in tags(x.id)):
		return ""
	return "Does nothing here: it needs an effect that %s" % NEEDS[needs[0]]


## The level a card has inside its stack: Keystone lifts what lies under it
static func level_in(on: Array, i: int) -> int:
	var lv := int(on[i].lv)
	for k in range(i + 1, on.size()):
		if on[k].id == "key":
			lv += int(on[k].lv)
	return mini(lv, LEVELS)


## The whole stack in words, one line a card
static func says(on: Array, slot: String) -> Array:
	var out := []
	for i in on.size():
		var id: String = on[i].id
		var lv := level_in(on, i)
		var text := rule(id, lv)
		if is_effect(id):
			text = "%s: %s" % [SLOT[slot].when, text.left(1).to_lower() + text.substr(1)]
			if lv > 1:
				text += " Level %d: %s." % [lv, "half as strong again" if lv == 2 else "twice as strong"]
		var no := idle(on, id)
		out.append(no if no != "" else text)
	return out
