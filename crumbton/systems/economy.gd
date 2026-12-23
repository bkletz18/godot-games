class_name Economy
extends RefCounted
## All the rules of the game, with no drawing or input, so it can be tested on its own.
## Prices, upgrades, perks, items and events live in res://data. The pacing numbers are just below.
##
## Stats that perks and items can change:
##   grow, double, reach, multi        farming: speed, double harvests, distance, plots at once
##   bake_speed, batch                 baking: speed, extra items per batch
##   price_hold, tips                  selling: smaller price drops, chance of double pay
##   order_pay, orders                 orders: better pay, more at once
##   slots, speed, day                 backpack slots, walking speed, longer days
##   xp, choices, growth, charms       more XP, more perks to choose from, faster town growth, extra charm slot

signal empire_news(text: String)
signal sold(good: String, coins: int)
signal leveled_up(level: int)
signal order_added(order: Dictionary)
signal cafe_sold(place: Dictionary, coins: int)

const DAY_LENGTH := 240.0        # seconds in one day (6:00 to 22:00)
const CROPS: Array[String] = ["wheat", "strawberry", "tomato", "corn", "pumpkin"]
const BAKED: Array[String] = ["bread", "tart", "cake", "pie"]
const MADE: Array[String] = ["jam", "pizza", "popcorn"]       # from your other businesses
const FOOD: Array[String] = ["bread", "tart", "cake", "pie", "jam", "pizza", "popcorn"]
const GOODS: Array[String] = ["wheat", "strawberry", "tomato", "corn", "pumpkin", "bread", "tart", "cake", "pie", "jam", "pizza", "popcorn"]
## Businesses that make one thing by themselves: what, how long a batch takes, and its size at each level.
const WORKSHOPS := {"jamworks": {"good": "jam", "time": 12.0}, "pizzeria": {"good": "pizza", "time": 14.0}, "popcornworks": {"good": "popcorn", "time": 10.0}}
const WORKSHOP_BATCH: Array[int] = [3, 7, 14]
const FIELD_PLOTS := 36
const MOST_FIELDS := 6
const FIELD_COLUMNS := 9
const FIELD_ORIGIN := Vector2(57, 194)
const PANTRY_FULL := 60
const SLOT_KINDS: Array[String] = ["tool", "shoes", "outfit", "charm"]
const NEIGHBORS: Array[String] = ["Rosa", "Mr. Okafor", "June", "The Lindqvists", "Teddy", "Grandma Pearl", "Priya",
	"Coach Dale", "Mina", "The Garcias", "Walt", "Dr. Yun", "Beatrix", "Sal"]
const START_HOUSES: Array[Vector2] = [Vector2(330, 452), Vector2(420, 452), Vector2(830, 452), Vector2(920, 452),
	Vector2(510, 452), Vector2(150, 452), Vector2(600, 548), Vector2(240, 452), Vector2(420, 548), Vector2(800, 548),
	Vector2(510, 548), Vector2(890, 548), Vector2(330, 548), Vector2(980, 548)]
const START_TREES: Array[Vector2] = [Vector2(24, 110), Vector2(28, 420), Vector2(80, 470), Vector2(60, 540), Vector2(280, 262),
	Vector2(420, 176), Vector2(392, 262), Vector2(350, 290), Vector2(620, 112), Vector2(706, 104), Vector2(420, 84), Vector2(480, 100),
	Vector2(560, 96), Vector2(990, 160), Vector2(1000, 280), Vector2(780, 110), Vector2(850, 96), Vector2(930, 110),
	Vector2(620, 440), Vector2(764, 450), Vector2(720, 545), Vector2(20, 280)]
const HOME_SPOT := Vector2(330, 160)
## Pieces of land. The first is yours from the start.
const LAND: Array[Dictionary] = [
	{"id": "start", "title": "Crumbton", "cost": 0, "level": 1, "area": Rect2(4, 36, 1020, 524)},
	{"id": "south", "title": "South meadow", "cost": 700, "level": 3, "area": Rect2(4, 560, 1020, 336)},
	{"id": "east", "title": "East side", "cost": 1800, "level": 5, "area": Rect2(1024, 36, 508, 524)},
	{"id": "far", "title": "Far fields", "cost": 4000, "level": 7, "area": Rect2(1024, 560, 508, 336)}]
## Ground that always stays clear: the farm, the road, the shops and the pond.
const KEEP_CLEAR: Array[Rect2] = [Rect2(36, 44, 200, 256), Rect2(224, 60, 38, 246), Rect2(0, 304, 1536, 84), Rect2(446, 164, 152, 140),
	Rect2(608, 164, 154, 140), Rect2(760, 172, 212, 134), Rect2(630, 434, 120, 74)]
const PATH_COST := 2
const CELL := 16
const CAFE_FILL := 12             # the van tops a cafe up to this many of each good
const CAFE_EVERY := 5.0          # seconds between cafe sales
const PRICE_DROP := 0.03         # each sale lowers that price by 3% (in a town of 40)
const PRICE_FLOOR := 0.2         # prices never fall below 20% of normal
const RECOVERY := 0.0032         # share of the lost price that comes back each second
const START_POP := 40
const BAKE_TIME := 12.0
const FIELD_SIZE: Array[int] = [12, 18, 24, 36]
const OVEN_SIZE: Array[int] = [4, 8, 12]
const BAG_SLOTS: Array[int] = [3, 4, 5, 6, 8, 10]
const STACK := 8                 # how many of one thing fit in a backpack slot
const ORDER_EVERY := 38.0        # seconds between new orders, while there's room
const FINDS_PER_DAY := 4
const TRUCK_LOAD: Array[int] = [24, 24, 60]
const VAN_LOAD: Array[int] = [16, 16, 45]
const VEHICLE_SPEED := 95.0
const XP_HARVEST := 1
const XP_BAKE := 2
const XP_SELL := 1
const XP_FIND := 5

# Where vehicles stop along the road.
const X_FARM := 248.0
const X_BAKERY := 512.0
const X_MARKET := 866.0

# --- Everything below here is saved ---
var money := 20
var day := 1
var clock := 0.0
var pop := START_POP
var rank := 1                    # your level
var xp := 0
var perks := {}                  # id -> times picked
var picks_waiting := 0           # level-ups you haven't chosen a perk for
var offer: Array = []            # the perks on offer right now
var owned: Array = []            # items you own
var worn := {}                   # slot -> item id
var store_stock: Array = []
var orders: Array = []
var finds: Array = []            # which hidden spots have something today
var up := {}
var placed: Array = []           # {"id", "x", "y", "look", "key"}, plus "h" for homes and "stock" for cafes
var next_key := 1
var built := {}                  # how many of each you've bought
var paths := {}                  # "x,y" cells that are paved
var land: Array = ["start"]
var chest := {}
var bag := {}
var plots := []                  # -1 empty, 0..1 growing, 1 ripe
var plot_crop := []
var plot_plan := []              # the crop you painted on each plot, or "" for whatever you're planting
var seed_choice := "wheat"
var farm_stock := {}
var pantry := {}
var shelf := {}
var market_stock := {}
var level := {}                  # price levels: 1 is normal
var history := {}
## Each oven: {"good", "n", "left", "plan"}. The plan is a baked good, or "best".
var ovens: Array = []
var empire := Empire.new()
## The test game: money never runs out and you can break in any time.
var testing := false
var crops_to_bakery := 0.8       # the truck's split, the rest is sold raw
var hold_below := 0.5            # deliveries wait at market while a price is under this share
var event := {}
var truck := Vehicle.new(X_FARM)
var van := Vehicle.new(X_BAKERY)
var today := {}
var yesterday := {}
var workers_paid := true
var goal := 0
var stats := {"harvested": 0, "delivered": 0, "baked": 0, "sold": 0, "orders": 0, "found": 0, "trips": 0, "raids": 0, "made": 0}
const SAVED: Array[String] = ["money", "day", "clock", "pop", "rank", "xp", "perks", "picks_waiting", "offer", "owned",
	"worn", "store_stock", "orders", "finds", "up", "placed", "next_key", "built", "paths", "land", "chest", "bag", "plots", "plot_crop", "seed_choice", "farm_stock", "pantry",
	"shelf", "market_stock", "level", "history", "ovens", "plot_plan",
	"crops_to_bakery", "hold_below", "event", "today", "yesterday", "workers_paid", "goal", "stats"]

# Not saved
var hand_plot := 0
var hands := {}                  # field -> the plot its robot is at
var _fields: Array = []          # the plots you own, by field
var _plots: PackedInt32Array = []
var _plot_at: PackedVector2Array = []
var _hand_t := 0.0
var _baker_t := 0.0
var _sell_t := 0.0
var _hist_t := 0.0
var _order_t := 20.0
var _cafe_t := 0.0
var _town := {}                  # bonuses from buildings, added up once per change
var _charm := 0
var _room := 0


func _init() -> void:
	for id: String in Catalog.UPGRADES:
		up[id] = 0
	for g in GOODS:
		for store: Dictionary in [bag, market_stock, chest]:
			store[g] = 0
		level[g] = 1.0
		history[g] = []
	for g in CROPS:
		farm_stock[g] = 0
		pantry[g] = 0
	for g in BAKED:
		shelf[g] = 0
	for i in FIELD_PLOTS * (MOST_FIELDS + 1):
		plots.append(1.0 if i < FIELD_SIZE[0] else -1.0)
		plot_crop.append("wheat")
		plot_plan.append("")
	for i in 3:
		ovens.append({"good": "", "n": 0, "left": 0.0, "plan": "bread"})
	today = _blank_day()
	yesterday = _blank_day()
	event = {"id": "school", "day": 3}
	_first_town(3)
	for g in GOODS:
		history[g].append(price(g))
	_scatter_finds()
	_restock_store()
	add_order("bread", 2, 0)


static func count(store: Dictionary) -> int:
	var n := 0
	for g: String in store:
		n += int(store[g])
	return n


func _blank_day() -> Dictionary:
	var d := {"bread_level": 0.0, "costs_farm": 0, "costs_bakery": 0, "moved": 0.0, "spent": 0, "orders": 0, "order_n": 0, "xp": 0, "routes": 0, "route_n": 0, "raids": 0}
	for g in GOODS:
		d[g] = 0
		d[g + "_n"] = 0
	return d


# ---------------------------------------------------------------- your character

func stat(id: String) -> float:
	## Adds up a bonus across your perks and what you're wearing.
	var total := 0.0
	for p: String in perks:
		total += Catalog.PERKS[p].effects.get(id, 0.0) * perks[p]
	for slot: String in worn:
		total += Catalog.ITEMS[worn[slot]].effects.get(id, 0.0)
	for u: String in Catalog.UPGRADES:
		if up[u] > 0 and not Catalog.UPGRADES[u].effects.is_empty():
			total += Catalog.UPGRADES[u].effects.get(id, 0.0) * up[u]
	return total + _town.get(id, 0.0) + empire.bonus(id)


func xp_needed() -> int:
	return 14 + 12 * rank + 5 * rank * rank


func gain_xp(n: int) -> void:
	var extra := n * stat("xp")
	n += int(extra) + int(randf() < fmod(extra, 1.0))
	xp += n
	today.xp += n
	while xp >= xp_needed():
		xp -= xp_needed()
		rank += 1
		picks_waiting += 1
		if rank % 2 == 0:
			_restock_store()
		leveled_up.emit(rank)


func perk_offer() -> Array:
	## Perks to choose from. Stays the same until you choose.
	if offer.is_empty():
		var ids: Array = Catalog.PERKS.keys().filter(func(p: String) -> bool:
			return perks.get(p, 0) < Catalog.PERKS[p].max_picks)
		ids.shuffle()
		offer = ids.slice(0, 3 + int(stat("choices")))
	return offer


func pick_perk(id: String) -> void:
	perks[id] = perks.get(id, 0) + 1
	picks_waiting -= 1
	offer = []


func is_unlocked(g: String) -> bool:
	if g in MADE:                 # you need the business that makes it
		return placed.any(func(p: Dictionary) -> bool: return WORKSHOPS.has(p.id) and WORKSHOPS[p.id].good == g)
	return rank >= Catalog.GOODS[g].unlock_level and (g != "cake" or up.cakes > 0)


func unlocked_goods(from: Array[String]) -> Array[String]:
	return from.filter(is_unlocked)


func wear(id: String) -> void:
	worn[slot_for(id)] = id


func slot_for(id: String) -> String:
	## A wardrobe gives you a second charm slot.
	var slot: String = Catalog.ITEMS[id].slot
	if slot == "charm" and stat("charms") > 0 and worn.has("charm") and worn.charm != id and not worn.has("charm2"):
		return "charm2"
	return slot


func take_off(slot: String) -> bool:
	## You can't take off a belt that is holding things.
	var id: String = worn[slot]
	worn.erase(slot)
	if slots_used() > bag_slots():
		worn[slot] = id
		return false
	return true


func can_wear(id: String) -> bool:
	var slot := slot_for(id)
	var old: Variant = worn.get(slot)
	worn[slot] = id
	var fits := slots_used() <= bag_slots()
	if old == null:
		worn.erase(slot)
	else:
		worn[slot] = old
	return fits


# ---------------------------------------------------------------- backpack

func bag_slots() -> int:
	return BAG_SLOTS[up.bag] + int(stat("slots"))


func slots_used() -> int:
	var n := 0
	for g in GOODS:
		n += ceili(bag[g] / float(STACK))
	return n


func bag_room(g: String) -> int:
	## How many more of this will fit.
	var part: int = ceili(bag[g] / float(STACK)) * STACK - bag[g]
	return maxi(0, (bag_slots() - slots_used()) * STACK) + part


func move(g: String, from: Dictionary, to: Dictionary, most := 9999) -> int:
	## Moves things between your backpack and a store, as far as they fit.
	var n := mini(most, int(from.get(g, 0)))
	if is_same(to, bag):
		n = mini(n, bag_room(g))
	if n <= 0:
		return 0
	from[g] -= n
	to[g] = to.get(g, 0) + n
	if is_same(to, pantry) and n > 0:
		stats.delivered += n
		today.moved += n * price(g)
	return n


# ---------------------------------------------------------------- prices

func active_event() -> TownEventData:
	return Catalog.EVENTS[event.id] if int(event.day) == day else null


func quality(g: String) -> float:
	var q: float = 1.0 + 0.12 * up.soil
	if g in BAKED:
		q *= 1.0 + 0.15 * up.shop
	if g in FOOD:
		q *= 1.0 + stat("made_price")
	return q * (1.0 + charm_bonus())


func normal_price(g: String) -> float:
	return Catalog.GOODS[g].base_price * quality(g)


func price(g: String) -> float:
	var ev := active_event()
	var m: float = ev.price_multiplier if ev and ev.good == g else 1.0
	return normal_price(g) * level[g] * m * (1.0 - empire.home_share / 200.0)


func coins_for(g: String) -> int:
	return maxi(1, roundi(price(g)))


func price_drop() -> float:
	return PRICE_DROP * START_POP / float(pop) * maxf(0.3, 1.0 - stat("price_hold"))


func coins_for_many(g: String, n: int) -> int:
	## What selling this many right now would bring in, with the price falling as you go.
	var total := 0
	var p := price(g)
	for i in n:
		total += maxi(1, roundi(p))
		p *= 1.0 - price_drop()
	return total


func trend(g: String) -> int:
	var h: Array = history[g]
	if h.size() < 2:
		return 0
	var d: float = price(g) / maxf(0.01, h[maxi(0, h.size() - 4)]) - 1.0
	return 1 if d > 0.02 else (-1 if d < -0.02 else 0)


func sell_one(g: String) -> int:
	var coins := coins_for(g)
	if randf() < stat("tips"):
		coins *= 2
	today[g + "_n"] += 1
	today[g] += coins
	if g == "bread":
		today.bread_level += level.bread
	level[g] = maxf(PRICE_FLOOR, level[g] * (1.0 - price_drop()))
	money += coins
	stats.sold += 1
	gain_xp(XP_SELL)
	return coins


# ---------------------------------------------------------------- orders

func order_limit() -> int:
	return 2 + int(rank >= 3) + int(stat("orders"))


func homes() -> Array:
	## The numbers of the homes that have a neighbor in them.
	return placed.filter(func(p: Dictionary) -> bool: return p.has("h")).map(func(p: Dictionary) -> int: return int(p.h))


func add_order(good := "", amount := 0, house := -1) -> void:
	var taken: Array = orders.map(func(o: Dictionary) -> int: return int(o.house))
	var free: Array = homes().filter(func(h: int) -> bool: return h not in taken)
	if free.is_empty():
		return
	if house < 0:
		house = free.pick_random()
	if good == "":
		var goods := unlocked_goods(GOODS)
		# lean towards baked goods and the newest things you can make
		good = goods.pick_random() if randf() < 0.35 else goods[-1 - randi() % mini(3, goods.size())]
	if amount == 0:
		amount = randi_range(2, 4) + mini(6, rank / 3)
		if good in CROPS:
			amount += 3
	var pay := roundi(amount * normal_price(good) * randf_range(1.45, 1.75)) + 6
	var o := {"good": good, "n": amount, "house": house, "pay": pay, "xp": 8 + amount * 2 + rank * 2,
		"gift": rank >= 2 and randf() < 0.18, "due": day + 1}
	orders.append(o)
	order_added.emit(o)


func order_pay(o: Dictionary) -> int:
	return roundi(o.pay * (1.0 + stat("order_pay")))


func fill_order(o: Dictionary) -> Dictionary:
	## Hands over the goods. Returns what you got, or nothing if you're short.
	if bag[o.good] < o.n:
		return {}
	bag[o.good] -= int(o.n)
	var pay := order_pay(o)
	money += pay
	today.orders += pay
	today.order_n += 1
	stats.orders += 1
	empire.weaken("", 1.5, self)
	orders.erase(o)
	_order_t = maxf(_order_t, ORDER_EVERY * 0.6)
	var got := {"pay": pay, "xp": int(o.xp), "item": ""}
	if o.gift:
		var new := _items_you_lack()
		if not new.is_empty():
			got.item = new.pick_random()
			owned.append(got.item)
	gain_xp(int(o.xp))
	return got


func _items_you_lack() -> Array:
	return Catalog.ITEMS.keys().filter(func(i: String) -> bool:
		return i not in owned and Catalog.ITEMS[i].unlock_level <= rank + 1)


# ---------------------------------------------------------------- general store and finds

func _restock_store() -> void:
	var ids := _items_you_lack()
	ids.shuffle()
	store_stock = ids.slice(0, 4)


func buy_item(id: String) -> bool:
	var cost: int = Catalog.ITEMS[id].price
	if money < cost or id in owned:
		return false
	money -= cost
	today.spent += cost
	owned.append(id)
	store_stock.erase(id)
	if not worn.has(Catalog.ITEMS[id].slot):
		wear(id)
	return true


func _scatter_finds() -> void:
	var spots := range(12)
	spots.shuffle()
	finds = spots.slice(0, FINDS_PER_DAY)


func take_find(spot: int) -> int:
	finds.erase(spot)
	stats.found += 1
	var coins := randi_range(4, 9) + rank * 2
	money += coins
	gain_xp(XP_FIND)
	return coins


# ---------------------------------------------------------------- upgrades

func has_room_for(id: String) -> bool:
	## Furniture needs a big enough home.
	return up.home >= Catalog.UPGRADES[id].home_level


func next_cost(id: String) -> int:
	var c: Array[int] = Catalog.UPGRADES[id].costs
	return c[up[id]] if up[id] < c.size() else -1


func buy(id: String) -> bool:
	var c := next_cost(id)
	if c < 0 or money < c or not has_room_for(id):
		return false
	money -= c
	today.spent += c
	up[id] += 1
	_find_plots()
	return true


func upkeep(id: String) -> int:
	var u: Array[int] = Catalog.UPGRADES[id].upkeep
	if u.is_empty() or up[id] == 0:
		return 0
	var cost: int = u[up[id] - 1]
	var is_wage: bool = Catalog.UPGRADES[id].first_level_is_wage and up[id] == 1
	if up.solar > 0 and not is_wage:
		cost = ceili(cost * 0.5)
	return cost


func daily_costs(group := "") -> int:
	var total := 0
	for id: String in Catalog.UPGRADES:
		if group == "" or Catalog.UPGRADES[id].group == group:
			total += upkeep(id)
	if group == "":
		total += empire.fleet.size() * Empire.TRUCK_UPKEEP
	return total


func profit(group: String, d: Dictionary) -> int:
	var total := 0.0
	for g: String in (CROPS if group == "farm" else FOOD):
		total += d[g]
	if group == "farm":
		return roundi(total + d.moved - d.costs_farm)
	return roundi(total - d.moved - d.costs_bakery)


# ---------------------------------------------------------------- building the town

func _first_town(houses: int) -> void:
	_put("home", HOME_SPOT, 0)
	for i in houses:
		var p := _put("cottage", START_HOUSES[i], i % 7)
		p.h = i
	for i in START_TREES.size():
		_put("tree", START_TREES[i], (i * 7 / 3) % 4)
	for x in range(272, 336, CELL):       # a path from the farm to your door
		paths["%d,%d" % [x / CELL, 10]] = 1
	town_changed()


func _put(id: String, at: Vector2, look: int) -> Dictionary:
	var p := {"id": id, "x": at.x, "y": at.y, "look": look, "key": next_key}
	next_key += 1
	placed.append(p)
	return p


func town_changed() -> void:
	_find_plots()
	_town = {}
	_charm = 0
	_room = 0
	for p: Dictionary in placed:
		var b: BuildingData = Catalog.BUILDINGS[p.id]
		_charm += b.charm
		_room += b.people
		for e: String in b.effects:
			_town[e] = _town.get(e, 0.0) + b.effects[e]


func charm() -> int:
	return _charm + (15 if up.fountain > 0 else 0)


func charm_bonus() -> float:
	## Every price goes up by this share. The first bits of charm count the most.
	return 0.35 * charm() / (charm() + 120.0)


func housing() -> int:
	return _room


static func footprint(id: String, at: Vector2) -> Rect2:
	var size: Vector2 = Catalog.BUILDINGS[id].footprint
	return Rect2(at.x - size.x / 2.0, at.y - size.y, size.x, size.y)


func on_land(r: Rect2) -> bool:
	## True when all of it is on land you own.
	for corner: Vector2 in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
		if not land_at(corner):
			return false
	return true


func land_at(p: Vector2) -> bool:
	for piece in LAND:
		if piece.id in land and (piece.area as Rect2).grow(0.5).has_point(p):
			return true
	return false


func can_place(id: String, at: Vector2, ignore := -1) -> String:
	## Returns "" when it fits, or the reason it doesn't.
	var r := footprint(id, at)
	if not on_land(r):
		return "You don't own that land"
	for clear in KEEP_CLEAR:
		if clear.intersects(r):
			return "That ground has to stay clear"
	for p: Dictionary in placed:
		if p.key != ignore and footprint(p.id, Vector2(p.x, p.y)).grow(1).intersects(r):
			return "Something is already there"
	return ""


func building_cost(id: String) -> int:
	var b: BuildingData = Catalog.BUILDINGS[id]
	return roundi(b.cost * pow(b.cost_growth, built.get(id, 0)))


func how_many(id: String) -> int:
	return placed.filter(func(p: Dictionary) -> bool: return p.id == id).size()


func why_not_build(id: String) -> String:
	var b: BuildingData = Catalog.BUILDINGS[id]
	if rank < b.unlock_level:
		return "Level %d" % b.unlock_level
	if b.most > 0 and how_many(id) >= b.most:
		return "Built"
	if money < building_cost(id):
		return "$%d" % building_cost(id)
	return ""


func build(id: String, at: Vector2, look := 0) -> Dictionary:
	if why_not_build(id) != "" or can_place(id, at) != "":
		return {}
	money -= building_cost(id)
	today.spent += building_cost(id)
	built[id] = built.get(id, 0) + 1
	var p := _put(id, at, look)
	if Catalog.BUILDINGS[id].people > 0:
		# The first 14 homes have a neighbor you know by name, who sends you orders.
		var used := homes()
		for h in NEIGHBORS.size():
			if not h in used:
				p.h = h
				break
	if id == "cafe":
		p.stock = {}
		for g in FOOD:
			p.stock[g] = 0
	if WORKSHOPS.has(id):
		p.merge({"supply": {}, "out": {WORKSHOPS[id].good: 0}, "left": 0.0, "n": 0, "lv": 0})
		for g: String in Catalog.GOODS[WORKSHOPS[id].good].ingredients:
			p.supply[g] = 0
	if id == "field":
		p.field = 1
		while placed.any(func(o: Dictionary) -> bool: return not is_same(o, p) and o.get("field", 0) == p.field):
			p.field += 1
	town_changed()
	return p


func move_building(p: Dictionary, at: Vector2) -> bool:
	if can_place(p.id, at, p.key) != "":
		return false
	p.x = at.x
	p.y = at.y
	_find_plots()
	return true


func refund(p: Dictionary) -> int:
	## Half of what the last one cost. Things that came with the town are free to clear.
	if built.get(p.id, 0) <= 0:
		return 0
	var b: BuildingData = Catalog.BUILDINGS[p.id]
	return roundi(b.cost * pow(b.cost_growth, built[p.id] - 1) * 0.5)


func remove(p: Dictionary) -> void:
	money += refund(p)
	if built.get(p.id, 0) > 0:
		built[p.id] -= 1
	if p.has("h"):
		orders = orders.filter(func(o: Dictionary) -> bool: return int(o.house) != int(p.h))
	for part: String in ["stock", "supply", "out"]:
		for g: String in p.get(part, {}):
			var home: Dictionary = pantry if g in CROPS else shelf
			home[g] = home.get(g, 0) + int(p[part][g])
	if p.has("field"):
		for i in range(p.field * FIELD_PLOTS, (p.field + 1) * FIELD_PLOTS):
			plots[i] = -1.0
			plot_plan[i] = ""
	placed.erase(p)
	town_changed()


func set_path(cell: Vector2i, paved: bool) -> bool:
	var key := "%d,%d" % [cell.x, cell.y]
	if paved == paths.has(key):
		return false
	if not paved:
		paths.erase(key)
		return true
	var r := Rect2(Vector2(cell * CELL), Vector2(CELL, CELL))
	if money < PATH_COST or not on_land(r.grow(-1)):
		return false
	for clear in KEEP_CLEAR:
		if clear.intersects(r.grow(-1)):
			return false
	money -= PATH_COST
	paths[key] = 1
	return true


func buy_land(id: String) -> bool:
	for piece in LAND:
		if piece.id == id and id not in land and money >= piece.cost and rank >= piece.level:
			money -= piece.cost
			today.spent += piece.cost
			land.append(id)
			return true
	return false


func advice() -> String:
	## A suggestion for what to build next.
	if pop >= housing() - 4:
		return "Your homes are full, so nobody new can move in. Build another cottage"
	if rank >= 5 and how_many("cafe") == 0:
		return "A cafe pays more than the market and never lowers the price"
	if up.home == 0 and money >= 250:
		return "You can afford to repair your own cottage. Walk inside to do it"
	if charm() < rank * 6:
		return "The town could use some charm. Flowers and trees raise every price"
	if rank >= 3 and empire.fleet.is_empty() and money > 500:
		return "Other towns are hungry too. Press T to buy a road truck"
	if rank >= 3 and how_many("jamworks") + how_many("pizzeria") + how_many("popcornworks") == 0:
		return "Why stop at bread? A jam kitchen or pizzeria makes a whole new thing to sell"
	if rank >= 4 and how_many("field") == 0:
		return "Three businesses need a lot of crops. Place another field, under Farm"
	if rank >= 4 and how_many("greenhouse") == 0:
		return "A greenhouse would make all your crops grow faster"
	if rank >= 3 and how_many("playground") == 0:
		return "Families move in faster when there's a playground"
	if land.size() == 1 and rank >= 3:
		return "Running out of room? The south meadow is for sale under Land"
	if rank >= 5 and how_many("busstop") == 0:
		return "A bus stop brings in one more order at a time"
	if housing() - pop > 40:
		return "Plenty of empty homes. Bread, treats and orders bring people in"
	return "Looking good. Try lining a path with flowers and benches"


func _cafe_work() -> void:
	_cafe_t += 0.5
	if _cafe_t < CAFE_EVERY:
		return
	_cafe_t = 0.0
	for p: Dictionary in placed:
		if not p.has("stock"):
			continue
		var best := ""
		for g in FOOD:
			if p.stock.get(g, 0) > 0 and (best == "" or normal_price(g) > normal_price(best)):
				best = g
		if best == "":
			continue
		var coins := roundi(normal_price(best) * 1.2)
		p.stock[best] -= 1
		money += coins
		today[best] += coins
		today[best + "_n"] += 1
		stats.sold += 1
		gain_xp(XP_SELL)
		cafe_sold.emit(p, coins)


# ---------------------------------------------------------------- farming

func _find_plots() -> void:
	## Works out which plots you own and where they are. Call after buying, placing or moving fields.
	_fields = [range(FIELD_SIZE[up.fields])]
	_plot_at.resize(plots.size())
	for i in FIELD_PLOTS:
		_plot_at[i] = FIELD_ORIGIN + Vector2((i % FIELD_COLUMNS) * 18, (i / FIELD_COLUMNS) * 24)
	for p: Dictionary in placed:
		if not p.has("field"):
			continue
		var first: int = p.field * FIELD_PLOTS
		_fields.append(range(first, first + FIELD_PLOTS))
		for i in FIELD_PLOTS:
			_plot_at[first + i] = Vector2(p.x - 72, p.y - 75) + Vector2((i % FIELD_COLUMNS) * 18, (i / FIELD_COLUMNS) * 24)
	_plots = []
	for f: Array in _fields:
		_plots.append_array(PackedInt32Array(f))


func my_plots() -> PackedInt32Array:
	return _plots


func plot_position(i: int) -> Vector2:
	return _plot_at[i]


func plot_under(at: Vector2) -> int:
	for i in _plots:
		if Rect2(_plot_at[i] + Vector2(-9, -21), Vector2(18, 24)).has_point(at):
			return i
	return -1


func paint(i: int, good: String) -> bool:
	## Assigns a crop to a plot. Bare and freshly planted plots switch straight away, the rest after harvest.
	if plot_plan[i] == good:
		return false
	plot_plan[i] = good
	if good != "" and good != plot_crop[i] and plots[i] < 0.35:
		plot_crop[i] = good
		plots[i] = 0.0
	return true


func same_group(i: int, brush: int) -> Array:
	## The plots a brush covers: 0 one plot, 1 a row, 2 the whole field.
	if brush == 0:
		return [i]
	var field := i / FIELD_PLOTS
	return Array(_plots).filter(func(k: int) -> bool:
		return k / FIELD_PLOTS == field and (brush == 2 or k / FIELD_COLUMNS == i / FIELD_COLUMNS))


func work_plot(i: int, by_you: bool) -> int:
	## Harvests or plants a plot. Returns how many you got, 0 for planting, -1 if nothing happened.
	var crop: String = plot_crop[i]
	if plots[i] >= 1.0:
		var n := 2 if randf() < stat("double") else 1
		if by_you:
			if bag_room(crop) <= 0:
				return -1
			n = mini(n, bag_room(crop))
			bag[crop] += n
		else:
			farm_stock[crop] += n
		stats.harvested += n
		gain_xp(XP_HARVEST)
		_plant(i, by_you)        # harvesting replants the plot too
		return n
	if plots[i] < 0.0:
		_plant(i, by_you)
		return 0
	return -1


func _plant(i: int, by_you: bool) -> void:
	if plot_plan[i] != "" and is_unlocked(plot_plan[i]):
		plot_crop[i] = plot_plan[i]
	elif by_you:                 # helpers replant whatever was there
		plot_crop[i] = seed_choice
	plots[i] = 0.0


# ---------------------------------------------------------------- baking

func batch_size(g: String) -> int:
	return batch_with(g, pantry)


func batch_with(g: String, have: Dictionary) -> int:
	var n := OVEN_SIZE[up.oven] + int(stat("batch"))
	var needs := Catalog.GOODS[g].ingredients
	for i: String in needs:
		n = mini(n, int(have.get(i, 0)) / needs[i])
	return n


func oven_total() -> int:
	return 1 + up.more_ovens


func recipe_for(k: int) -> String:
	## What oven k should bake next.
	if ovens[k].plan != "best":
		return ovens[k].plan
	var g := planned_good()
	return g if g != "" else "bread"


func next_recipe(k: int, with_best := false) -> void:
	var can: Array = unlocked_goods(BAKED)
	if with_best:
		can.append("best")
	ovens[k].plan = can[(can.find(ovens[k].plan) + 1) % can.size()]


func start_oven(k: int, g: String) -> int:
	var n := batch_size(g)
	if ovens[k].good != "" or n <= 0:
		return 0
	var needs := Catalog.GOODS[g].ingredients
	for i: String in needs:
		pantry[i] -= n * needs[i]
	ovens[k].good = g
	ovens[k].n = n
	ovens[k].left = BAKE_TIME * (0.5 if up.bake_auto >= 2 else 1.0) / (1.0 + stat("bake_speed"))
	return n


func empty_oven(k: int, to_bag: bool) -> int:
	var o: Dictionary = ovens[k]
	if o.good == "" or o.left > 0.0:
		return 0
	var n: int = o.n
	var hand := mini(bag_room(o.good), n) if to_bag else 0
	bag[o.good] += hand
	shelf[o.good] += n - hand
	stats.baked += n
	o.good = ""
	o.n = 0
	gain_xp(n * XP_BAKE)
	return n


func planned_good() -> String:
	var can := unlocked_goods(BAKED)
	# "best": most value added, counting what is already waiting to be sold
	var best := ""
	var best_score := -INF
	for g in can:
		if batch_size(g) <= 0:
			continue
		var waiting: int = shelf[g] + market_stock[g] + int(van.cargo.get(g, 0))
		var cost := 0.0
		var needs := Catalog.GOODS[g].ingredients
		for i: String in needs:
			cost += needs[i] * normal_price(i)
		var score := price(g) * pow(1.0 - price_drop(), waiting) - cost * 0.5
		if score > best_score:
			best = g
			best_score = score
	return best


# ---------------------------------------------------------------- time passing

func step(dt: float) -> bool:
	## Moves the world on. Returns true when the day is over.
	clock += dt / (1.0 + stat("day"))
	var ev := active_event()
	var grow := dt * (1.0 + stat("grow")) * (ev.growth_multiplier if ev else 1.0)
	for i in _plots:
		if plots[i] >= 0.0 and plots[i] < 1.0:
			plots[i] = minf(1.0, plots[i] + grow / Catalog.GOODS[plot_crop[i]].grow_time)
	for g in GOODS:
		level[g] += (1.0 - level[g]) * RECOVERY * dt
	for o: Dictionary in ovens:
		if o.left > 0.0:
			o.left = maxf(0.0, o.left - dt)
	_workshops(dt)
	if orders.size() < order_limit():
		_order_t -= dt
		if _order_t <= 0.0:
			_order_t = ORDER_EVERY
			add_order()
	if workers_paid:
		_farm_work(dt)
		_kitchen_work(dt)
		if up.truck > 0:
			_truck_step(dt)
		if up.van > 0:
			_van_step(dt)
	empire.step(self, dt)
	_market_work(dt)
	_hist_t += dt
	if _hist_t >= 6.0:
		_hist_t = 0.0
		for g in GOODS:
			history[g].append(price(g))
			if history[g].size() > 120:
				history[g].pop_front()
	return clock >= DAY_LENGTH


func _farm_work(dt: float) -> void:
	if up.farm_auto == 0:
		return
	_hand_t += dt
	if _hand_t < [0.0, 1.3, 0.26, 0.32][up.farm_auto]:
		return
	_hand_t = 0.0
	if up.farm_auto == 3:            # one robot for each field
		for f in _fields.size():
			var i := _next_job(_fields[f], hands.get(f, _fields[f][0]))
			if i >= 0:
				hands[f] = i
				work_plot(i, false)
		return
	var k := _next_job(_fields[0] if up.farm_auto == 1 else Array(_plots), hand_plot)
	if k >= 0:
		hand_plot = k
		work_plot(k, false)


func _next_job(from: Array, after: int) -> int:
	## The next plot to harvest or plant, going round from the last one.
	var start := maxi(0, from.find(after))
	for k in from.size():
		var i: int = from[(start + k) % from.size()]
		if plots[i] >= 1.0 or plots[i] < 0.0:
			return i
	return -1


func workshop_batch(p: Dictionary) -> int:
	return WORKSHOP_BATCH[p.lv] + int(stat("batch"))


func workshop_cost(p: Dictionary) -> int:
	return -1 if p.lv >= WORKSHOP_BATCH.size() - 1 else roundi(Catalog.BUILDINGS[p.id].cost * [0.9, 2.6][p.lv])


func upgrade_workshop(p: Dictionary) -> bool:
	var cost := workshop_cost(p)
	if cost < 0 or money < cost:
		return false
	money -= cost
	today.spent += cost
	p.lv += 1
	return true


func _workshops(dt: float) -> void:
	for p: Dictionary in placed:
		if not p.has("supply"):
			continue
		var w: Dictionary = WORKSHOPS[p.id]
		if p.n > 0:
			p.left -= dt * (1.0 + stat("bake_speed"))
			if p.left <= 0.0:
				p.out[w.good] += p.n
				stats.made += p.n
				gain_xp(p.n * XP_BAKE)
				p.n = 0
		if p.n == 0 and p.out[w.good] < 60:
			var n := mini(workshop_batch(p), batch_with(w.good, p.supply))
			if n > 0:
				var needs := Catalog.GOODS[w.good].ingredients
				for g: String in needs:
					p.supply[g] -= n * needs[g]
				p.n = n
				p.left = w.time


func stores_of(g: String) -> Array:
	## Everywhere a road truck can load this from.
	var out := [farm_stock if g in CROPS else shelf, market_stock]
	for p: Dictionary in placed:
		if p.has("out") and p.out.has(g):
			out.append(p.out)
	return out


func _promised_to_trucks(g: String) -> bool:
	## True while a road truck is at home waiting to load this.
	return empire.fleet.any(func(f: Dictionary) -> bool: return f.on and f.state == "home" and f.town != "" and g in f.goods)


func _kitchen_work(dt: float) -> void:
	if up.bake_auto == 0:
		return
	_baker_t += dt
	if _baker_t < (2.0 if up.bake_auto == 1 else 0.4):
		return
	for k in oven_total():
		if ovens[k].good != "" and ovens[k].left <= 0.0:
			empty_oven(k, false)
			_baker_t = 0.0
			return
	if count(shelf) >= 90:
		return
	for k in oven_total():
		if ovens[k].good != "":
			continue
		var g: String = ovens[k].plan if ovens[k].plan != "best" else planned_good()
		# wait for a decent batch rather than baking one thing at a time
		if g != "" and is_unlocked(g) and (batch_size(g) >= 4 or (batch_size(g) > 0 and _baker_t > 12.0)):
			start_oven(k, g)
			_baker_t = 0.0
			return


func _truck_step(dt: float) -> void:
	match truck.state:
		Vehicle.State.LOADING:
			truck.wait += dt
			if _worth_leaving(count(farm_stock), TRUCK_LOAD[up.truck] / 3, truck.wait):
				var room: int = TRUCK_LOAD[up.truck]
				var kinds := CROPS.filter(func(g: String) -> bool: return farm_stock[g] > 0)
				for k in kinds.size():       # share the space between the crops
					var g: String = kinds[k]
					var n := mini(ceili(room / float(kinds.size() - k)), farm_stock[g])
					farm_stock[g] -= n
					room -= n
					# Your kitchens only get what they have room for
					truck.for_bakery[g] = mini(roundi(n * crops_to_bakery), _kitchen_room(g))
					truck.cargo[g] = n - truck.for_bakery[g]
				truck.state = Vehicle.State.TO_BAKERY if count(truck.for_bakery) > 0 else Vehicle.State.TO_MARKET
		Vehicle.State.TO_BAKERY:
			if truck.drive_to(X_BAKERY, VEHICLE_SPEED * dt):
				for p: Dictionary in placed:
					for g: String in p.get("supply", {}):
						move(g, truck.for_bakery, p.supply, maxi(0, _supply_full(p, g) - p.supply[g]))
				for g: String in truck.for_bakery:
					move(g, truck.for_bakery, pantry)
				truck.state = Vehicle.State.TO_MARKET if count(truck.cargo) > 0 else Vehicle.State.GOING_HOME
		Vehicle.State.TO_MARKET:
			if truck.drive_to(X_MARKET, VEHICLE_SPEED * dt):
				_unload_at_market(truck)
		Vehicle.State.GOING_HOME:
			if truck.drive_to(X_FARM, VEHICLE_SPEED * dt):
				truck.park()


func _supply_full(p: Dictionary, g: String) -> int:
	return Catalog.GOODS[WORKSHOPS[p.id].good].ingredients[g] * workshop_batch(p) * 2


func _kitchen_room(g: String) -> int:
	var n := maxi(0, PANTRY_FULL - int(pantry[g])) if unlocked_goods(BAKED).any(func(b: String) -> bool:
		return Catalog.GOODS[b].ingredients.has(g)) else 0
	for p: Dictionary in placed:
		if p.has("supply") and p.supply.has(g):
			n += maxi(0, _supply_full(p, g) - p.supply[g])
	return n


func _for_the_van() -> int:
	var n := 0
	for g in FOOD:
		if not _promised_to_trucks(g):
			for store: Dictionary in stores_of(g):
				if not is_same(store, market_stock):
					n += int(store.get(g, 0))
	return n


func _van_step(dt: float) -> void:
	match van.state:
		Vehicle.State.LOADING:
			van.wait += dt
			if _worth_leaving(_for_the_van(), 6, van.wait):
				var room: int = VAN_LOAD[up.van]
				for g in FOOD:
					if not _promised_to_trucks(g):
						for store: Dictionary in stores_of(g):
							if not is_same(store, market_stock):
								room -= move(g, store, van.cargo, room)
				van.state = Vehicle.State.TO_MARKET
		Vehicle.State.TO_MARKET:
			if van.drive_to(X_MARKET, VEHICLE_SPEED * dt):
				_unload_at_market(van)
		Vehicle.State.GOING_HOME:
			if van.drive_to(X_BAKERY, VEHICLE_SPEED * dt):
				van.park()


func _worth_leaving(ready: int, good_load: int, waited: float) -> bool:
	return ready > 0 and ((ready >= good_load and waited > 2.0) or waited > 10.0)


func _unload_at_market(v: Vehicle) -> void:
	for p: Dictionary in placed:      # the van stocks your cafes on the way
		if p.has("stock"):
			for g in FOOD:
				if v.cargo.get(g, 0) > 0:
					move(g, v.cargo, p.stock, maxi(0, CAFE_FILL - int(p.stock.get(g, 0))))
	for g: String in v.cargo:
		move(g, v.cargo, market_stock)
	v.state = Vehicle.State.GOING_HOME


func _market_work(dt: float) -> void:
	_sell_t += dt
	if _sell_t < 0.5:
		return
	_sell_t = 0.0
	_cafe_work()
	for g in GOODS:
		if market_stock[g] > 0 and price(g) >= normal_price(g) * hold_below:
			market_stock[g] -= 1
			sold.emit(g, sell_one(g))


func end_day() -> Dictionary:
	## Closes the books, grows the town and starts the next morning.
	var report := {"day": day, "today": today, "new_people": 0}
	var bread_sold: int = today.bread_n
	var people := 0
	if bread_sold > 0:
		people += roundi(bread_sold * 0.2 * (1.6 - today.bread_level / bread_sold))
	people += roundi((today.cake_n + today.tart_n + today.pie_n + today.jam_n + today.pizza_n + today.popcorn_n) * 0.15) + int(today.order_n)
	people = mini(roundi(people * (1.0 + stat("growth"))), roundi(pop * 0.25))
	report.full = people > 0 and pop + people > housing()
	people = clampi(people, 0, maxi(0, housing() - pop))
	pop += people
	report.new_people = people

	day += 1
	clock = 0.0
	for i in _plots:
		if plots[i] >= 0.0:
			plots[i] = 1.0       # planted crops ripen overnight
	for o: Dictionary in ovens:
		o.left = 0.0
	empire.new_day(self)
	for g in GOODS:
		level[g] += (1.0 - level[g]) * 0.15
	report.missed = orders.filter(func(o: Dictionary) -> bool: return int(o.due) < day).size()
	orders = orders.filter(func(o: Dictionary) -> bool: return int(o.due) >= day)
	_order_t = 4.0
	_scatter_finds()
	_restock_store()
	shelf.bread += int(stat("breakfast"))

	yesterday = today
	today = _blank_day()
	var cost := daily_costs()
	report.wages = cost
	workers_paid = money >= cost
	if workers_paid:
		money -= cost
		today.costs_farm = daily_costs("farm")
		today.costs_bakery = daily_costs("bakery")
	report.paid = workers_paid

	if int(event.day) < day:
		var ids: Array = Catalog.EVENTS.keys().filter(func(id: String) -> bool:
			var good: String = Catalog.EVENTS[id].good
			return id != event.id and (good == "" or is_unlocked(good)))
		event = {"id": ids.pick_random(), "day": day + randi_range(1, 2)}
	return report


# ---------------------------------------------------------------- saving

func to_dict() -> Dictionary:
	var d := {"version": 4, "empire": empire.to_dict(), "truck": truck.to_dict(), "van": van.to_dict()}
	for k in SAVED:
		d[k] = get(k)
	return d


func from_dict(d: Dictionary) -> void:
	if int(d.get("version", 1)) < 2:
		d = _from_version_1(d)
	if int(d.get("version", 1)) < 3:
		d = _from_version_2(d)
	if int(d.get("version", 1)) < 4:
		d = _from_version_3(d)
	empire.from_dict(_whole(d.get("empire", {})))
	for k in SAVED:
		if d.has(k):
			set(k, _match(get(k), d[k]))
	while plots.size() < FIELD_PLOTS * (MOST_FIELDS + 1):
		plots.append(-1.0)
	while plot_crop.size() < plots.size():
		plot_crop.append("wheat")
	while plot_plan.size() < plots.size():
		plot_plan.append("")
	for o: Dictionary in orders:
		for k: String in ["n", "house", "pay", "xp", "due"]:
			o[k] = int(o[k])
	for i in finds.size():
		finds[i] = int(finds[i])
	for p: String in perks:
		perks[p] = int(perks[p])
	placed = _whole(placed)
	ovens = _whole(ovens)
	for id: String in built:
		built[id] = int(built[id])
	for key: String in paths:
		paths[key] = 1
	town_changed()
	event.day = int(event.day)
	truck.from_dict(d.get("truck", {}))
	van.from_dict(d.get("van", {}))


func _from_version_1(old: Dictionary) -> Dictionary:
	## Version 1 only had wheat, and counted it with plain numbers.
	var d := old.duplicate(true)
	d.farm_stock = {"wheat": old.get("farm_stock", 0)}
	d.pantry = {"wheat": old.get("bakery_wheat", 0)}
	d.crops_to_bakery = old.get("wheat_to_bakery", 0.8)
	d.goal = 0
	d.erase("offer")
	# Credit the work already done with a few levels, and their perks.
	var done: float = old.stats.harvested + old.stats.baked * 2 + old.stats.sold
	rank = clampi(1 + int(sqrt(done / 22.0)), 1, 7)
	d.rank = rank
	d.picks_waiting = rank - 1
	return d


func _from_version_2(old: Dictionary) -> Dictionary:
	## Before version 3 houses appeared on their own. Keep every one that had people in it.
	var d := old.duplicate(true)
	placed.clear()
	_first_town(clampi(3 + (int(old.get("pop", START_POP)) - START_POP) / 9, 3, START_HOUSES.size()))
	for k: String in ["placed", "next_key", "built", "paths", "land", "chest"]:
		d.erase(k)
	d.goal = 0
	return d


func _from_version_3(old: Dictionary) -> Dictionary:
	## Version 3 had one oven and one field.
	var d := old.duplicate(true)
	var first: String = old.get("recipe", "bread")
	if old.get("up", {}).get("bake_auto", 0) > 0:
		first = old.get("baker_plan", "best")
	d.ovens = [{"good": old.get("oven_good", ""), "n": old.get("oven_count", 0), "left": old.get("oven_left", 0.0), "plan": first},
		{"good": "", "n": 0, "left": 0.0, "plan": "best"}, {"good": "", "n": 0, "left": 0.0, "plan": "best"}]
	d.goal = 0
	return d


static func _whole(x: Variant) -> Variant:
	## JSON turns whole numbers into decimals. This turns them back, however deep they are.
	if x is float and x == floorf(x):
		return int(x)
	if x is Dictionary:
		for k: Variant in x:
			x[k] = _whole(x[k])
	elif x is Array:
		for i in x.size():
			x[i] = _whole(x[i])
	return x


func _match(old, new):
	# JSON turns whole numbers into decimals, so convert them back.
	if old is int and new is float:
		return int(new)
	if old is Dictionary and new is Dictionary:
		var out: Dictionary = old.duplicate()
		for k in new:
			out[k] = _match(old[k], new[k]) if old.has(k) else new[k]
		return out
	return new
