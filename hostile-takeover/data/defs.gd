class_name Defs
extends RefCounted
## Every number and name the game shares. Rules, menus and drawing all read from here.

const CELL := 2.0                     # metres
const MAP := Vector2i(288, 280)       # cells: the land, then a strip of rock, then the Rift and the inside of the ore depot (sim/halls.gd)
const LAND := Vector2i(288, 216)      # the part with claims, deposits, buildings and waves
const RIFT := Rect2i(28, 220, 40, 32) # where the Rift is laid out, in cells
const TOWN := Rect2i(180, 220, 40, 32)      # where the town is laid out, in cells: far from the Rift, in the same strip below the land
const CLAIM := 8                      # a claim is 8x8 cells
const CLAIMS := Vector2i(36, 27)
const REGION := Vector2i(12, 9)       # claims in one region
## Three rows of three, west to east. "rect" in claims. A closed region is solid: nobody walks, builds or spawns there
const REGIONS: Array[Dictionary] = [
	{"id": "farm", "title": "The Lowlands", "rect": Rect2i(0, 0, 12, 9), "open": true, "about": "Soft soil and a little of everything. Every company starts here"},
	{"id": "hills", "title": "The Iron Hills", "rect": Rect2i(12, 0, 12, 9), "open": true, "about": "Rich iron, coal and crystal between the cliffs, and nests of what lives off them"},
	{"id": "frost", "title": "The White Reach", "rect": Rect2i(24, 0, 12, 9), "open": false, "about": "Snow, and lights under it"},
	{"id": "marsh", "title": "The Drowned Marsh", "rect": Rect2i(0, 9, 12, 9), "open": false, "about": "Black water. Oil floats on it"},
	{"id": "forest", "title": "The Hollow Forest", "rect": Rect2i(12, 9, 12, 9), "open": false, "about": "The trees have grown over something"},
	{"id": "dead", "title": "The Dead Fields", "rect": Rect2i(24, 9, 12, 9), "open": false, "about": "Somebody farmed here once, too well"},
	{"id": "coast", "title": "The Grey Coast", "rect": Rect2i(0, 18, 12, 9), "open": false, "about": "Wrecks and salt"},
	{"id": "works", "title": "The Old Works", "rect": Rect2i(12, 18, 12, 9), "open": false, "about": "The factory of whoever was here before you"},
	{"id": "ash", "title": "The Ashlands", "rect": Rect2i(24, 18, 12, 9), "open": false, "about": "Still warm"}]
const HQ_CLAIMS: Array[Vector2i] = [Vector2i(1, 1), Vector2i(10, 7), Vector2i(10, 1), Vector2i(1, 7), Vector2i(5, 1), Vector2i(6, 7), Vector2i(1, 4), Vector2i(10, 4)]
const PORTAL_CLAIM := Vector2i(5, 4)  # nobody can buy it. The Warden wakes here
## Players and companies by number. Two and three are white and light green: orange means "parry" and violet is the Land's (they moved to the end, 5.3)
const COLORS: Array[Color] = [Color("35d0ba"), Color("f2f2f2"), Color("9be564"), Color("ffd23f"), Color("ff4f79"), Color("5aa9ff"), Color("ff7a45"), Color("b06bff")]
const START_CASH := 2400
const GOAL := 250000                  # worth that wins a game saved by an older version. New games are won by beating the Chairman

## base = normal price. tier: 0 raw, 1 processed, 2 advanced. "traded": false = the market won't touch it (use trades(good)). "rift": true = made from things found in the Rift
## GOODS is this plus the siege goods and one "k_<id>" for every Gear.KIT item (see _goods). Read GOODS, not this
const GOODS_PLAIN := {
	"wheat": {"title": "Wheat", "base": 6, "kind": "crop", "tier": 0}, "tomato": {"title": "Tomatoes", "base": 9, "kind": "crop", "tier": 0},
	"emberroot": {"title": "Emberroot", "base": 16, "kind": "crop", "tier": 0},
	"iron_ore": {"title": "Iron ore", "base": 10, "kind": "ore", "tier": 0}, "coal": {"title": "Coal", "base": 8, "kind": "ore", "tier": 0},
	"crystal": {"title": "Crystal", "base": 26, "kind": "ore", "tier": 0}, "oil": {"title": "Oil", "base": 15, "kind": "ore", "tier": 0},
	"bread": {"title": "Bread", "base": 20, "kind": "food", "tier": 1}, "pizza": {"title": "Pizza", "base": 38, "kind": "food", "tier": 1},
	"steel": {"title": "Steel", "base": 34, "kind": "made", "tier": 1}, "fuel": {"title": "Fuel", "base": 36, "kind": "made", "tier": 1},
	"parts": {"title": "Machine parts", "base": 170, "kind": "made", "tier": 2}, "arms": {"title": "Weapons", "base": 200, "kind": "made", "tier": 2},
	"golem": {"title": "Golem cores", "base": 420, "kind": "made", "tier": 2},
	"ammo": {"title": "Ammo", "base": 5, "kind": "made", "tier": 1},
	"essence": {"title": "Essence", "base": 30, "kind": "rift", "tier": 0, "traded": false}, "voidglass": {"title": "Voidglass", "base": 160, "kind": "rift", "tier": 1, "traded": false},
	"heartstone": {"title": "Heartstone", "base": 900, "kind": "rift", "tier": 2, "traded": false},
	"relicware": {"title": "Relicware", "base": 900, "kind": "made", "tier": 2, "rift": true}, "tonic": {"title": "Tonic", "base": 120, "kind": "food", "tier": 1, "rift": true},
}
## Auto-sell leaves this many of each good in a player's storage until they choose otherwise.
const KEEP := {"steel": 40, "fuel": 25, "crystal": 30, "parts": 20, "arms": 10, "golem": 10, "ammo": 120}
const CROPS := {"wheat": 24.0, "tomato": 32.0, "emberroot": 44.0}      # seconds to grow
## makes n of the good from "in" in "time" seconds. RECIPES is this plus shells, rations and the kit items (see _recipes)
const RECIPES_PLAIN := {
	"bread": {"at": "kitchen", "in": {"wheat": 2}, "n": 2, "time": 8.0}, "pizza": {"at": "kitchen", "in": {"wheat": 1, "tomato": 2}, "n": 2, "time": 10.0},
	"steel": {"at": "refinery", "in": {"iron_ore": 2, "coal": 1}, "n": 2, "time": 10.0}, "fuel": {"at": "refinery", "in": {"oil": 2, "emberroot": 1}, "n": 2, "time": 11.0},
	"parts": {"at": "factory", "in": {"steel": 2, "fuel": 1}, "n": 1, "time": 12.0}, "arms": {"at": "factory", "in": {"steel": 2, "crystal": 1}, "n": 1, "time": 15.0},
	"golem": {"at": "factory", "in": {"parts": 1, "crystal": 3}, "n": 1, "time": 20.0},
	"ammo": {"at": "factory", "in": {"steel": 1, "coal": 1}, "n": 15, "time": 10.0},
	"relicware": {"at": "factory", "in": {"voidglass": 2, "steel": 2}, "n": 1, "time": 16.0}, "tonic": {"at": "kitchen", "in": {"essence": 1, "bread": 2}, "n": 1, "time": 6.0},
}
## Goods of a siege: kind "siege" (shells, rations) and "kit" (what fighters carry). Never traded; trucks take them to the siege camp
const SIEGE_GOODS := {
	"shell": {"title": "Mortar shells", "base": 20, "kind": "siege", "tier": 1, "traded": false},
	"ration": {"title": "Rations", "base": 14, "kind": "siege", "tier": 1, "traded": false}}
const SIEGE_RECIPES := {
	"shell": {"at": "factory", "in": {"steel": 1, "fuel": 1}, "n": 4, "time": 8.0},
	"ration": {"at": "kitchen", "in": {"bread": 2}, "n": 3, "time": 6.0}}
const KIT_TIME := 9.0                 # seconds for one kit item in the factory. What it takes is Gear.KIT[id].in
static var GOODS: Dictionary = _goods()
static var RECIPES: Dictionary = _recipes()
## size in cells. power: made (+) or used (-). anger: added per minute. on: "soil", "deposit" or "" for any dry ground
const BUILDS := {
	"hq": {"title": "Headquarters", "size": Vector2i(3, 3), "cost": 0, "hp": 1200, "power": 6, "anger": 0.0, "on": "", "about": "Store goods, change gear and recover here"},
	"farm": {"title": "Farm", "size": Vector2i(2, 2), "cost": 400, "hp": 300, "power": -1, "anger": 0.1, "on": "", "about": "Plant its fields on brown soil, within 3 squares of it"},
	"field": {"title": "Field", "size": Vector2i(2, 2), "cost": 75, "hp": 80, "power": 0, "anger": 0.05, "on": "soil", "about": "Grows whatever you paint on it. Fertile soil only"},
	"drill": {"title": "Drill", "size": Vector2i(2, 2), "cost": 400, "hp": 260, "power": -2, "anger": 0.6, "on": "deposit", "about": "Digs up the deposit it stands on until it runs out"},
	"generator": {"title": "Generator", "size": Vector2i(2, 2), "cost": 300, "hp": 260, "power": 10, "anger": 0.4, "on": "", "about": "Makes power. Without enough, everything slows down"},
	"kitchen": {"title": "Food plant", "size": Vector2i(2, 2), "cost": 650, "hp": 280, "power": -2, "anger": 0.15, "on": "", "about": "Turns crops into food"},
	"refinery": {"title": "Refinery", "size": Vector2i(3, 2), "cost": 1030, "hp": 360, "power": -4, "anger": 0.8, "on": "", "about": "Makes steel or fuel"},
	"factory": {"title": "Factory", "size": Vector2i(3, 3), "cost": 2900, "hp": 420, "power": -6, "anger": 1.0, "on": "", "about": "Makes machine parts, weapons, ammo or golem cores"},
	"tower": {"title": "Defense tower", "size": Vector2i(1, 1), "cost": 400, "hp": 340, "power": -1, "anger": 0.05, "on": "", "about": "Shoots creatures within 14 m"},
	"barracks": {"title": "Guard post", "size": Vector2i(2, 2), "cost": 700, "hp": 320, "power": -1, "anger": 0.0, "on": "", "about": "Keeps two hired guards on patrol"},
	"warehouse": {"title": "Warehouse", "size": Vector2i(2, 2), "cost": 500, "hp": 400, "power": 0, "anger": 0.0, "on": "", "about": "Room for 200 more of each good"},
	"fence": {"title": "Electric fence", "size": Vector2i(1, 1), "cost": 40, "hp": 150, "power": 0, "anger": 0.0, "on": "", "about": "Shocks and slows creatures that touch it. Drag to build a line. You walk through your own. Four use 1 power"},
	"armory": {"title": "Armory", "size": Vector2i(2, 2), "cost": 1500, "hp": 340, "power": -2, "anger": 0.2, "on": "", "about": "Your guards get 40% tougher"},
	"shield": {"title": "Shield dome", "size": Vector2i(2, 2), "cost": 9000, "hp": 500, "power": -10, "anger": 0.3, "on": "", "about": "Buildings within 14 m take half damage and slowly repair"},
	"reactor": {"title": "Crystal reactor", "size": Vector2i(3, 3), "cost": 12000, "hp": 700, "power": 70, "anger": 2.0, "on": "", "about": "Enormous power, and everything you own works 15% faster. Burns 10 crystal a minute from your storage and nearly stops without it. The land hates it"},
	"camp": {"title": "Siege camp", "size": Vector2i(2, 2), "cost": 300, "hp": 520, "power": 0, "anger": 0.0, "on": "", "about": "One at a time, 22 to 60 m from the Warden's lair, once you have taken the ore depot. Trucks bring it shells, rations and kit; towers, fences, guard posts and one mortar may stand within 16 m of it"},
	"mortar": {"title": "Siege mortar", "size": Vector2i(2, 2), "cost": 600, "hp": 300, "power": 0, "anger": 0.0, "on": "", "about": "One at a time. In range of the ore depot it fires where you ping, with shells from storage. Beside your siege camp it fires the camp's shells by itself, at the Warden, his anchors or the nearest pack. Upgrades make it fire faster"},
	"warp_pad": {"title": "Warp pad", "size": Vector2i(2, 2), "cost": 450, "hp": 260, "power": 0, "anger": 0.0, "on": "", "about": "One at a time, within 16 m of your siege camp. Takes you home and back. It doesn't work in a fight, and enemies can destroy it"},
	"exchange": {"title": "Trading tower", "size": Vector2i(3, 3), "cost": 25000, "hp": 900, "power": -14, "anger": 0.4, "on": "", "about": "All your goods sell for 12% more. One per company"},
}
## The story. "need" is how much of each goal. "boss" may be woken when all goals are met (SimStory.progress says how far a company is), and beating it opens the next chapter.
const CHAPTERS := [
	{"title": "Startup", "text": "You have a desk, a pipe and a dream of quarterly growth. The land has noticed.",
		"goals": [{"id": "refinery", "text": "Build a refinery", "need": 1}, {"id": "weapon", "text": "Own something better than a lead pipe", "need": 1}, {"id": "worth", "text": "Be worth $8,000", "need": 8000}],
		"boss": "repo", "unlock": ["Everything up to the refinery and the factory", "The Rift down to depth 3"]},
	{"title": "Expansion", "text": "The Repo Man has been written off. Investors are returning your calls.",
		"goals": [{"id": "factory", "text": "Build a factory", "need": 1}, {"id": "jobs", "text": "Finish 3 jobs: contracts, or depths of the Rift", "need": 3}, {"id": "worth", "text": "Be worth $25,000", "need": 25000}],
		"boss": "warden", "unlock": ["The Rift below depth 3", "Armory", "Faster, bigger trucks"]},
	{"title": "Monopoly", "text": "The Warden is a line item now. Competitors have started locking their doors.",
		"goals": [{"id": "armory", "text": "Build an armory", "need": 1}, {"id": "jobs", "text": "Finish 6 jobs: contracts, or depths of the Rift", "need": 6}, {"id": "worth", "text": "Be worth $50,000", "need": 50000}],
		"boss": "foreman", "unlock": ["Shield dome", "Crystal reactor"]},
	{"title": "Takeover", "text": "Only the Board is left above you. The Chairman would like a word.",
		"goals": [{"id": "exchange", "text": "Build a trading tower", "need": 1}, {"id": "worth", "text": "Be worth $200,000", "need": 200000}],
		"boss": "board", "unlock": ["Trading tower"]}]
## The chapter a company needs before it may build these. Everything else is open from the start.
const BUILD_CHAPTER := {"armory": 2, "shield": 3, "reactor": 3, "exchange": 4}
const DEPOSITS: Array[String] = ["iron_ore", "coal", "crystal", "oil"]
## How a field is worked, bought once per company. Better machines make the robots that drive them faster.
const MACHINES := [
	{"title": "By hand", "cost": 0, "speed": 0.6}, {"title": "Tractor", "cost": 800, "speed": 1.0}, {"title": "Combine", "cost": 2600, "speed": 2.2}]
## Raids on a rival by size: 1, 2 or 3 squads
const RAID_COST := [1500, 3500, 7000]
const ITEMS_MOST := 24
const ROBOTS_COST := 3000             # robots drive the best machine you own, so you don't have to
const CEOS := {
	"banker": {"title": "The Banker", "about": "Loans cost 30% less interest, and you start with $500 more"},
	"engineer": {"title": "The Engineer", "about": "Everything you build works 15% faster"},
	"mage": {"title": "The Battle Mage", "about": "Spells hit 25% harder and mana returns faster"},
	"lawyer": {"title": "The Lawyer", "about": "Insurance costs half as much"},
	"liquidator": {"title": "The Liquidator", "about": "Knocking down your own building pays back twice as much"},
	"intern": {"title": "The Intern", "about": "Flasks heal you 15% more. Unpaid, like everything else"},
	"consultant": {"title": "The Consultant", "about": "Spells hit 25% harder and mana returns faster"}}
const RESEARCH := {
	"yield": {"title": "Better seeds", "cost": 1500, "about": "Fields grow 25% faster"}, "deep": {"title": "Deep drilling", "cost": 2500, "about": "Drills dig 30% faster"},
	"line": {"title": "Assembly lines", "cost": 4000, "about": "Plants work 25% faster"}, "quiet": {"title": "Quiet machines", "cost": 3500, "about": "You anger the land 30% less"},
	"ward": {"title": "Ward stones", "cost": 3000, "about": "Your buildings take 30% less damage"}, "tame": {"title": "Taming", "cost": 5000, "about": "Beaten creatures sometimes join your guards"}}
## Words that differ in a shared game: the old ones talk about anger and rivals, which are not there. The menus ask these three.
const RESEARCH_TOGETHER := {"quiet": "In a siege, half as many creatures come for your trucks"}


## What a piece of research does, in this kind of game.
static func research_about(id: String, together: bool) -> String:
	return String(RESEARCH_TOGETHER[id]) if together and RESEARCH_TOGETHER.has(id) else String(RESEARCH.get(id, {}).get("about", ""))


## The note under the insurance price.
static func insure_note(together: bool) -> String:
	if together:
		return "The price jumps while a siege is on. Buy it while things are calm."
	return "The price rises with the land's anger, and jumps once an attack is on its way. Buy it while things are calm."


## What the empty inbox says.
static func mail_note(together: bool) -> String:
	if together:
		return "No mail yet. The bank and Pam, your assistant, write to your company here."
	return "No mail yet. The board, the bank, your rivals and Pam, your assistant, all write to you here."


## Fighting gear lives in data/gear.gd
const WEAPONS := Gear.WEAPONS
const GUNS := Gear.GUNS
const ARMOR := Gear.ARMOR
const SPELLS := Gear.SPELLS


static func _goods() -> Dictionary:
	var out: Dictionary = GOODS_PLAIN.duplicate(true)
	out.merge(SIEGE_GOODS.duplicate(true))
	for id: String in Gear.KIT:
		out[kit_good(id)] = {"title": Gear.KIT[id].title, "base": 60, "kind": "kit", "tier": 2, "traded": false, "kit": id}
	return out


static func _recipes() -> Dictionary:
	var out: Dictionary = RECIPES_PLAIN.duplicate(true)
	out.merge(SIEGE_RECIPES.duplicate(true))
	for id: String in Gear.KIT:
		out[kit_good(id)] = {"at": "factory", "in": Gear.KIT[id]["in"].duplicate(), "n": 1, "time": KIT_TIME}
	return out


## The good a kit item is while it lies in storage.
static func kit_good(id: String) -> String:
	return "k_" + id


## Shells, rations and kit: what a siege camp stores.
static func for_siege(good: String) -> bool:
	return GOODS.has(good) and GOODS[good].kind in ["siege", "kit"]


## Can this good be bought and sold on the market?
static func trades(good: String) -> bool:
	return GOODS.has(good) and GOODS[good].get("traded", true)


## The region a cell lies in, {} outside the land
static func region_at(cell: Vector2i) -> Dictionary:
	if cell.x < 0 or cell.y < 0 or cell.x >= LAND.x or cell.y >= LAND.y:
		return {}
	return REGIONS[cell.y / (REGION.y * CLAIM) * 3 + cell.x / (REGION.x * CLAIM)]


## The same for a claim
static func region_of(claim: Vector2i) -> Dictionary:
	return region_at(claim * CLAIM)


static func fmt(n: float) -> String:
	var s := str(absi(roundi(n)))
	for i in range(s.length() - 3, 0, -3):
		s = s.insert(i, ",")
	return ("-$" if n < 0 else "$") + s
