class_name Goals
extends RefCounted
## The checklist in the corner. "at" is the spot the arrow points to.

const LIST: Array[Dictionary] = [
	{"id": "harvest", "text": "Harvest 6 wheat", "hint": "Hold E while you walk through the ripe field", "at": "field"},
	{"id": "deliver", "text": "Take wheat to the bakery", "hint": "Go inside and drop it in the flour bin", "at": "hopper"},
	{"id": "bake", "text": "Bake some bread", "hint": "Load the oven, wait, then take the bread out", "at": "oven"},
	{"id": "order", "text": "Fill an order", "hint": "Rosa wants 2 bread. Look for the bubble over her house", "at": "order"},
	{"id": "sell", "text": "Sell 4 things at the market", "hint": "Watch the price dip with each sale", "at": "market"},
	{"id": "upgrade", "text": "Buy an upgrade", "hint": "Press Tab to open your phone", "at": ""},
	{"id": "place", "text": "Add something to the town", "hint": "Press B for the world view. Flowers are cheap, and charm raises every price", "at": ""},
	{"id": "store", "text": "Visit the general store", "hint": "Buy something to wear. The stock changes every day", "at": "store"},
	{"id": "strawberry", "text": "Grow strawberries", "hint": "Reach level 2, then press F to change what you plant", "at": ""},
	{"id": "paint", "text": "Plan your field", "hint": "Press G, pick a crop and paint it onto 6 plots", "at": "field"},
	{"id": "home1", "text": "Repair your cottage", "hint": "On your phone, under Home. A better home fits more furniture", "at": "home"},
	{"id": "sam", "text": "Hire Sam to work the farm", "hint": "On your phone, under Farm. He replants whatever you planted", "at": ""},
	{"id": "cottage", "text": "Build a cottage", "hint": "Press B. New people can only move in when there's a home for them", "at": ""},
	{"id": "truck1", "text": "Send a truck to Pinewood", "hint": "Press T. Buy a truck, pick the town and some cargo", "at": ""},
	{"id": "truck", "text": "Buy the electric truck", "hint": "It hauls crops to the bakery for you", "at": ""},
	{"id": "shop2", "text": "Open another business", "hint": "Press B, then Shops: a jam kitchen, a pizzeria or a popcorn works", "at": ""},
	{"id": "raid", "text": "Steal back a family recipe", "hint": "MegaLoaf took them. Press T and break into one of its stores", "at": ""},
	{"id": "orders8", "text": "Fill 8 orders", "hint": "Orders pay about half again as much as the market", "at": ""},
	{"id": "oven2", "text": "Buy a second oven", "hint": "On your phone, under Bakery. Each oven bakes what you choose", "at": ""},
	{"id": "supply", "text": "Open a supply line", "hint": "Towns share what they have once you have delivered 60 things", "at": ""},
	{"id": "land", "text": "Buy the south meadow", "hint": "Press B and look under Land, or use the sign south of town", "at": ""},
	{"id": "maya", "text": "Hire Maya to run the oven", "hint": "On your phone, under Bakery", "at": ""},
	{"id": "van", "text": "Buy the delivery van", "hint": "Then it all runs itself, and you can shape the town", "at": ""},
	{"id": "tractor", "text": "Drive your own tractor", "hint": "On your phone, under Farm", "at": ""},
	{"id": "cafe", "text": "Open a cafe", "hint": "Press B. It sells baked goods without lowering the price", "at": ""},
	{"id": "free1", "text": "Free a town from MegaLoaf", "hint": "Every delivery and break-in weakens its hold", "at": ""},
	{"id": "people", "text": "Grow the town to 100 people", "hint": "Bread, treats and orders bring families, if they have a home", "at": ""},
	{"id": "charm", "text": "Reach 100 charm", "hint": "Flowers, ponds, statues and shops all add some", "at": ""},
	{"id": "farmhouse", "text": "Turn your cottage into a farmhouse", "hint": "On your phone, under Home", "at": "home"},
	{"id": "robots", "text": "Put a robot crew to work", "hint": "On your phone, under Farm", "at": ""},
	{"id": "level12", "text": "Reach level 12", "hint": "Everything you do earns XP. Orders earn the most", "at": ""},
	{"id": "fountain", "text": "Build the town fountain", "hint": "On your phone, under You", "at": ""},
	{"id": "grand", "text": "Live in the best house in town", "hint": "The last home upgrade, on your phone", "at": "home"},
	{"id": "free5", "text": "Free all five towns", "hint": "Then MegaLoaf Tower is the only thing left", "at": ""},
	{"id": "beaten", "text": "Break into MegaLoaf Tower", "hint": "Take the contract and end this. Press T", "at": ""},
]


static func is_done(i: int, e: Economy) -> bool:
	match LIST[i].id:
		"harvest": return e.stats.harvested >= 6
		"deliver": return e.stats.delivered >= 6
		"bake": return e.stats.baked >= 2
		"order": return e.stats.orders >= 1
		"sell": return e.stats.sold >= 4
		"upgrade": return e.up.values().any(func(n: int) -> bool: return n > 0)
		"place": return not e.built.is_empty()
		"store": return not e.owned.is_empty()
		"strawberry": return "strawberry" in e.plot_crop or e.bag.strawberry > 0
		"home1": return e.up.home >= 1
		"sam": return e.up.farm_auto > 0
		"cottage": return e.built.get("cottage", 0) > 0 or e.housing() > 90
		"truck": return e.up.truck > 0
		"orders8": return e.stats.orders >= 8
		"land": return e.land.size() > 1
		"maya": return e.up.bake_auto > 0
		"van": return e.up.van > 0
		"cafe": return e.how_many("cafe") > 0
		"people": return e.pop >= 100
		"charm": return e.charm() >= 100
		"farmhouse": return e.up.home >= 2
		"level12": return e.rank >= 12
		"fountain": return e.up.fountain > 0
		"paint": return e.plot_plan.filter(func(c: String) -> bool: return c != "").size() >= 6
		"truck1": return e.stats.trips > 0
		"shop2": return Economy.MADE.any(e.is_unlocked)
		"raid": return e.empire.pages() > 0
		"oven2": return e.up.more_ovens > 0
		"supply": return e.empire.supplies() > 0
		"tractor": return e.up.tractor > 0
		"free1": return e.empire.freed() > 0
		"robots": return e.up.farm_auto >= 3
		"free5": return e.empire.freed() >= e.empire.towns.size()
		"beaten": return e.empire.beaten
		"grand": return e.up.home >= 3
	return false
