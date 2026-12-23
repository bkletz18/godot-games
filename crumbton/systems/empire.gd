class_name Empire
extends RefCounted
## Everything beyond Crumbton: the other towns, your road trucks, supply lines and MegaLoaf.

const TRUCK_COST := 450
const TRUCK_GROWTH := 1.8
const MOST_TRUCKS := 6
const SIZE: Array[int] = [20, 40, 75]
const TRUCK_UPKEEP := 14
const TRUST_NEEDED := 60          # things delivered before a town opens its supply line
const SHARE_PER_SALE := 0.11      # how much of MegaLoaf's hold each delivered thing breaks
const SHARE_PER_RAID := 22.0
const DROP := 0.012
const EVENT_CHANCE := 0.3
const EVENT_TIME := 25.0          # seconds before a driver decides alone
const EVENTS := {
	"goons": ["MegaLoaf goons are blocking the bridge", "Pay them off, $%d", "Take the long way round"],
	"breakdown": ["The truck broke down", "Call a mechanic, $%d", "Fix it on the roadside"],
	"festival": ["There's a festival up the road", "Stop and sell there: +40%, but slower", "Drive on"],
}

## town id -> {"share", "trust", "supply", "free", "page", "raid_day", "level"}
var towns := {}
## {"town", "goods", "on", "state", "t", "cargo", "event", "wait", "bonus"}
var fleet: Array = []
var home_share := 0.0             # MegaLoaf's hold on Crumbton itself
var beaten := false
var home_raid_day := 0
var home_page := false

var _bonus := {}


func _init() -> void:
	for id: String in Catalog.TOWNS:
		towns[id] = {"share": float(Catalog.TOWNS[id].share), "trust": 0, "supply": false, "free": false, "page": false, "raid_day": 0, "level": {}}
	refresh()


func refresh() -> void:
	_bonus = {"made_price": 0.06 * pages()}
	for id: String in towns:
		if towns[id].supply:
			var more: Dictionary = Catalog.TOWNS[id].supply
			for k: String in more:
				_bonus[k] = _bonus.get(k, 0.0) + more[k]


func bonus(id: String) -> float:
	return _bonus.get(id, 0.0)


func pages() -> int:
	return towns.values().filter(func(t: Dictionary) -> bool: return t.page).size() + int(home_page)


func freed() -> int:
	return towns.values().filter(func(t: Dictionary) -> bool: return t.free).size()


func supplies() -> int:
	return towns.values().filter(func(t: Dictionary) -> bool: return t.supply).size()


func is_open(id: String, e: Economy) -> bool:
	return e.rank >= Catalog.TOWNS[id].unlock_level


# ---------------------------------------------------------------- trucks

func truck_cost() -> int:
	return roundi(TRUCK_COST * pow(TRUCK_GROWTH, fleet.size()))


func buy_truck(e: Economy) -> bool:
	if fleet.size() >= MOST_TRUCKS or e.money < truck_cost():
		return false
	e.money -= truck_cost()
	e.today.spent += truck_cost()
	fleet.append({"town": "", "goods": [], "on": false, "state": "home", "t": 0.0, "cargo": {}, "event": "", "wait": 0.0, "bonus": 1.0})
	return true


func price(id: String, g: String, e: Economy) -> float:
	var t: Dictionary = towns[id]
	return e.normal_price(g) * Catalog.TOWNS[id].wants.get(g, 1.0) * float(t.level.get(g, 1.0)) * (1.0 - float(t.share) / 200.0)


func size(e: Economy) -> int:
	return SIZE[e.up.fleet]


func needs_you() -> int:
	## The first truck waiting for a decision, or -1.
	for i in fleet.size():
		if fleet[i].event != "":
			return i
	return -1


func toll(e: Economy) -> int:
	return 20 + e.rank * 12


func choose(i: int, option: int, e: Economy) -> void:
	var f: Dictionary = fleet[i]
	var kind: String = f.event
	f.event = ""
	f.wait = 0.0
	if kind == "festival":
		if option == 0:
			f.t += 10.0
			f.bonus = 1.4
	elif option == 0 and e.money >= toll(e):
		e.money -= toll(e)
		e.today.spent += toll(e)
	else:
		f.t += 14.0


func step(e: Economy, dt: float) -> void:
	for id: String in towns:
		var level: Dictionary = towns[id].level
		for g: String in level:
			level[g] += (1.0 - level[g]) * 0.004 * dt
	for i in fleet.size():
		var f: Dictionary = fleet[i]
		if f.event != "":
			f.wait += dt
			if f.wait > EVENT_TIME:
				choose(i, 1, e)
			continue
		match f.state:
			"home":
				if f.on and f.town != "" and e.workers_paid:
					_load(f, e, dt)
			"out":
				var before: float = f.t
				f.t -= dt
				var half: float = Catalog.TOWNS[f.town].trip / 2.0
				if before > half and f.t <= half and randf() < EVENT_CHANCE:
					f.event = EVENTS.keys().pick_random()
					e.empire_news.emit("Truck %d: %s. Press T" % [i + 1, EVENTS[f.event][0].to_lower() if f.event != "goons" else EVENTS[f.event][0]])
				elif f.t <= 0.0:
					_sell(i, f, e)
			"back":
				f.t -= dt
				if f.t <= 0.0:
					f.state = "home"
					f.wait = 0.0


func _load(f: Dictionary, e: Economy, dt: float) -> void:
	f.wait += dt
	var room := size(e) - Economy.count(f.cargo)
	for g: String in f.goods:
		for store: Dictionary in e.stores_of(g):
			var n := mini(room, int(store.get(g, 0)))
			if n > 0:
				store[g] -= n
				f.cargo[g] = f.cargo.get(g, 0) + n
				room -= n
	var have := Economy.count(f.cargo)
	if room == 0 or (have > 0 and f.wait > 20.0) or (have >= size(e) / 2 and f.wait > 8.0):
		f.state = "out"
		f.t = Catalog.TOWNS[f.town].trip
		f.wait = 0.0
		f.bonus = 1.0


func _sell(i: int, f: Dictionary, e: Economy) -> void:
	var t: Dictionary = towns[f.town]
	var info: TownData = Catalog.TOWNS[f.town]
	var coins := 0.0
	var n := 0
	for g: String in f.cargo:
		for k in int(f.cargo[g]):
			coins += price(f.town, g, e) * f.bonus
			t.level[g] = maxf(0.25, float(t.level.get(g, 1.0)) * (1.0 - DROP))
			n += 1
	f.cargo = {}
	f.state = "back"
	f.t = info.trip
	e.money += roundi(coins)
	e.today.routes += roundi(coins)
	e.today.route_n += n
	e.stats.trips += 1
	e.gain_xp(ceili(n * 0.6))
	t.trust += n
	weaken(f.town, n * SHARE_PER_SALE, e)
	if t.trust >= TRUST_NEEDED and not t.supply:
		t.supply = true
		refresh()
		e.empire_news.emit("%s opened a supply line: %s" % [info.title, info.supply_text.to_lower()])
	else:
		e.empire_news.emit("Truck %d sold %d things in %s for $%d" % [i + 1, n, info.title, roundi(coins)])


# ---------------------------------------------------------------- MegaLoaf

func weaken(id: String, by: float, e: Economy) -> void:
	if id == "":
		home_share = maxf(0.0, home_share - by)
		return
	var t: Dictionary = towns[id]
	if t.free:
		return
	t.share = maxf(0.0, float(t.share) - by)
	if t.share <= 0.0:
		t.free = true
		var gift := 400 + 250 * Catalog.TOWNS[id].unlock_level
		e.money += gift
		e.gain_xp(80 + e.rank * 6)
		e.empire_news.emit("MegaLoaf has left %s! The town thanks you with $%d" % [Catalog.TOWNS[id].title, gift])


func new_day(e: Economy) -> void:
	## MegaLoaf wins back a little ground every night, until it's gone.
	if beaten:
		return
	for id: String in towns:
		if not towns[id].free and is_open(id, e):
			towns[id].share = minf(Catalog.TOWNS[id].share, float(towns[id].share) + 1.5)
	if e.day >= 4:
		home_share = minf(50.0, home_share + 3.0)


func can_raid(id: String, e: Economy) -> String:
	## "" when you can break in tonight, or the reason you can't. "home" is Crumbton, "hq" the last one.
	if e.testing:
		return ""
	if beaten:
		return "MegaLoaf is gone"
	match id:
		"home":
			return "MegaLoaf isn't here yet" if home_share <= 0.0 else ("Too many guards today. Try tomorrow" if home_raid_day == e.day else "")
		"hq":
			return "" if freed() == towns.size() else "Free all %d towns first" % towns.size()
	if not is_open(id, e):
		return "Level %d" % Catalog.TOWNS[id].unlock_level
	if towns[id].free:
		return "MegaLoaf has left"
	return "Too many guards today. Try tomorrow" if towns[id].raid_day == e.day else ""


func raid_level(id: String) -> int:
	return 1 if id == "home" else (7 if id == "hq" else 2 + Catalog.TOWNS.keys().find(id))


func start_raid(id: String, e: Economy) -> void:
	if id == "home":
		home_raid_day = e.day
	elif id != "hq":
		towns[id].raid_day = e.day


func finish_raid(id: String, coins: int, got_page: bool, e: Economy) -> void:
	## Called when you make it out.
	e.money += coins
	e.today.raids += coins
	e.stats.raids += 1
	e.gain_xp(20 + 12 * raid_level(id))
	if not got_page:
		return
	if id == "hq":
		beaten = true
		home_share = 0.0
		return
	if id == "home":
		home_page = true
		home_share = maxf(0.0, home_share - 30.0)
	else:
		towns[id].page = true
		weaken(id, SHARE_PER_RAID, e)
	refresh()


func to_dict() -> Dictionary:
	return {"towns": towns, "fleet": fleet, "home_share": home_share, "beaten": beaten, "home_raid_day": home_raid_day, "home_page": home_page}


func from_dict(d: Dictionary) -> void:
	for id: String in d.get("towns", {}):
		if towns.has(id):
			towns[id].merge(d.towns[id], true)
	fleet = d.get("fleet", [])
	home_share = d.get("home_share", 0.0)
	beaten = d.get("beaten", false)
	home_raid_day = int(d.get("home_raid_day", 0))
	home_page = d.get("home_page", false)
	refresh()
