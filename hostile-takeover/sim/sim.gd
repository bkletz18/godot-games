class_name Sim
extends RefCounted
## The host's copy of the rules. Companies, land, buildings and production live here;
## market.gd, finance.gd, council.gd, anger.gd and rival.gd hold the rest as static functions on this object.
## `state` is what everybody sees. `hid` is the host's private bookkeeping (saved, never sent).

const Crew := preload("res://sim/crew.gd")      # SimCrew: shared money, pings, the end of the tutorial
const Smith := preload("res://sim/smith.gd")    # the forge: abilities on weapons
const Work := preload("res://sim/work.gd")      # the work order: a harder siege for a better reward
const Raid := preload("res://sim/raid.gd")      # 5.12: the ore depot, an enemy base to be raided before the siege
const Mend := preload("res://sim/mend.gd")      # its repair crews
const Diary := preload("res://sim/diary.gd")    # when each step of a run was reached, for the summary at its end
const Box := preload("res://sim/box.gd")        # what a beaten boss leaves for everybody
const Spoils := preload("res://sim/spoils.gd")  # the prize for taking it, and the counterattack
const Warp := preload("res://sim/warp.gd")      # the warp pad: fast travel between headquarters and the front
const Files := preload("res://sim/files.gd")    # the company files: three of five open the last siege
const VERSION := 5                    # of saved games. Older ones had no players apart from their companies
const MOST_PLAYERS := 6               # at the table of one shared company
## What belongs to a player. In "versus" a company and its one player are the same Dictionary, so these sit beside the company's own fields
const HELD := ["weapon", "armor", "gun", "item", "gun_item", "spells", "skills", "points"]
const SCRAP := 0.4                       # part of its price a building pays back when you knock it down, SCRAP_MORE with a Liquidator
const SCRAP_MORE := 0.8
const BANKER_CASH := 500.0               # what a Banker who joins a company brings, once (the founder's is in add_company)
## What the company lends every one of its fighters (see look)
const SHARED := ["forged", "items", "research", "stock", "known_spells", "meal"]
const SLOTS := 6                      # buildings take turns: each one is worked out every 6th step
const YIELD := {"wheat": 4, "tomato": 3, "emberroot": 2}
const WORK := 4.0                     # seconds a tractor needs for one ripe field
const HAND := 0.4                     # how fast staff work the fields when the CEO isn't there
const COVER := 0.8                     # and while the CEO is in the Rift: Pam keeps them at it
const NEAR := 20.0
const DIG := 6.5                      # seconds per unit for a drill standing fully on ore
const PACE := {"kitchen": 0.4, "refinery": 1.6, "factory": 1.7}   # recipes run at this speed before upgrades and power
## How fast each ore comes out, against iron
const ORE_SPEED := {"iron_ore": 1.0, "coal": 1.0, "oil": 0.8, "crystal": 0.6}
const NO_UPGRADE := ["fence", "exchange", "warp_pad"]
## The grand buildings have one more step, and it takes things from the Rift as well as money
const RARE := {"armory": {"essence": 25}, "shield": {"voidglass": 8, "heartstone": 1}, "reactor": {"voidglass": 12, "heartstone": 1}}
const DOME := 14.0                    # metres a shield dome covers, 18 after its upgrade
const BURN := 6.0                     # seconds a reactor runs on one crystal
const OVERDRIVE := 1.15               # what a running reactor does for everything else
const STORE := 200
const LEVEL_SPEED := 0.4
const LEVEL_HP := 0.35
const HQ_COST := [2000, 6000, 15000]
const HQ_POWER := 5
const WAGES := 0.017                  # of what the buildings cost, per minute. Big companies pay more per building
const GRAND := ["armory", "shield", "reactor", "exchange"]     # nearly nobody works in these
const BIG := 1000000000
const PING_TIME := 6.0                # seconds a ping stays on screen (SimCrew sends them)
## Money that comes and goes by itself, minute after minute: what "steady income" counts. Everything else is a one-off
const STEADY := ["Sales", "Wages", "Insurance premium", "Interest", "Repairs", "Hired a guard"]
const STEADY_SPAN := 24               # buckets of 5 s the steady income is averaged over: two minutes

var state := {}
var hid := {}
var world: World
var boss_hp := 1.0                    # health of bosses, from the host's difficulty setting
var foes: RefCounted                  # keeps only a weak link back, so nothing leaks

var _events: Array = []
var _occ := PackedInt32Array()        # cell -> bid
var _land := PackedInt32Array()       # claim -> cid
var _mine := {}                       # cid -> its claims, worked out when asked for
var _slots: Array = []                # step slot -> bids
var _slot_dt := PackedFloat32Array()
var _fields := {}                     # cid -> field bids
var _domes := {}                      # cid -> where its working shield domes stand
var _fx := {}                         # cid -> speed multipliers, refreshed every second
var _cver := PackedInt32Array()       # claim -> goes up whenever something changes on or near it
var shocked := {}                     # bid or -fid -> when a fence may shock (it) again
var looks := 1000000                  # how many more plots SimRival may search in this thought
var asking := 0                       # the company SimRival is thinking for
var _tick := 0
var _far := {}                        # cid -> its buildings that need trucks
var _depots := {}                     # cid -> headquarters and warehouses
var _marked := {}                     # the depots b.far was last worked out for
var _roads: AStarGrid2D = null        # where trucks can drive
var _road_new := true                 # buildings have changed since
var _road_builds: Array[Rect2i] = []  # what stands in it now
var paths := 0                        # routes that may still be worked out in this step
var _foes_tried := false
var _mortars: Array = []              # bids, kept by _index
var _camps := {}                      # cid -> its siege camp
var _spent: Variant = null            # while a purchase command runs: [[dollars, why]] it paid (SimCrew)


func _init(world_seed: int = 1) -> void:
	world = World.new(world_seed)
	state = {"mode": "versus", "players": {}, "t": 0.0, "seed": world_seed, "land": World.LAND, "anger": 0.0, "goal": Defs.GOAL, "companies": {}, "claims": {}, "left": {}, "builds": {},
		"market": {}, "news": [], "contracts": [], "vote": {}, "auctions": [], "foes": {}, "shots": [], "zones": [], "fighters": {},
		"boss": 0, "boss_kind": "warden", "wake_at": 0.0, "graves": {}, "policy": {}, "wave": {},
		"rift": {}, "town": {"open": false, "goods": [], "next": 0.0}, "trucks": {}, "crates": [], "raids": [], "hunt": {}, "win": "board",
		"nests": {}, "caches": {}, "seen": {}, "regions": {}, "siege": {}}
	hid = {"next": 1, "rng": 0, "paid": {}, "led": {}, "fair": {}, "mood": {}, "brain": {}, "won": false,
		"shocks": [], "news_at": 100.0, "deal_at": 45.0, "vote_at": 0.0, "wave_at": 170.0, "calm": 0.0, "wake_at": 0.0,
		"boss_dmg": {}, "auct": {}, "gifts": {}, "heat": {}, "avg": {}, "down": {}, "tick": 0}
	for g: String in Defs.GOODS:
		state.market[g] = {"price": float(SimMarket.base(g)), "hist": [float(SimMarket.base(g))]}
	state.players = state.companies       # versus: one player per company, pid == cid, one Dictionary for both
	_rng.seed = hash([world_seed, "luck"])
	SimNests.begin(self)
	_index()


var _rng := RandomNumberGenerator.new()


func rnd(a := 0.0, b := 1.0) -> float:
	return _rng.randf_range(a, b)


func new_id() -> int:
	hid.next += 1
	return hid.next - 1


# ---------------------------------------------------------------- companies

## Sets the rules of this game. Call it before anybody is added.
func set_mode(mode: String) -> void:
	state.mode = "together" if mode == "together" else "versus"
	state.players = {} if state.mode == "together" else state.companies
	state.regions = SimSiege.regions() if state.mode == "together" else {}
	for k: String in ["rules", "asks", "guide_done", "guide_gift", "work", "bases", "files"]:
		state.erase(k)
	if state.mode == "together":
		state.merge({"rules": Crew.rules(), "asks": [], "guide_done": false, "guide_gift": false})
		Raid.begin(self)
		Files.begin(self)


static func together(st: Dictionary) -> bool:
	return st.get("mode", "versus") == "together"


## The company a player works for, 0 if unknown. A negative id is a company itself (its towers, fences and guards in a "dealt" table).
static func firm(st: Dictionary, id: int) -> int:
	if id < 0:
		return -id
	if not st.has("players"):             # a bare test rig: companies only
		return id
	var p = st.get("players", {}).get(id)
	return int(p.get("cid", 0)) if p is Dictionary else 0


## What a fighter is made from: the player, plus what the company lends everybody. Made on each call: don't keep it.
static func look(st: Dictionary, pid: int) -> Dictionary:
	var p = st.get("players", st.get("companies", {})).get(pid)
	if not p is Dictionary:
		return {}
	var c: Dictionary = st.get("companies", {}).get(int(p.get("cid", pid)), {})
	if is_same(p, c):
		return p
	var out: Dictionary = p.duplicate()
	for k: String in SHARED:
		if c.has(k):
			out[k] = c[k]
	return out


## The players of a company who are at the table, in order.
static func crew(st: Dictionary, cid: int) -> Array:
	var out := []
	for pid: int in st.get("players", {}):
		var p: Dictionary = st.players[pid]
		if int(p.get("cid", 0)) == cid and p.get("on", true):
			out.append(pid)
	out.sort()
	return out


## A "dealt" table {pid or -cid: damage} added up by company.
static func by_firm(st: Dictionary, dealt: Dictionary) -> Dictionary:
	var out := {}
	for id in dealt:
		var cid := firm(st, int(id))
		if cid != 0 and st.companies.has(cid):
			out[cid] = out.get(cid, 0.0) + dealt[id]
	return out


## Is this event about me? One that names a player ("pid") is theirs alone; the rest belong to the whole company.
static func mine(e: Dictionary, pid: int, cid: int) -> bool:
	return int(e.pid) == pid if e.get("pid", 0) is int and int(e.get("pid", 0)) > 0 else int(e.get("cid", 0)) == cid


## How many fighters are in the game now, at least 1: what fights are sized for.
func present() -> int:
	return maxi(1, state.fighters.size())


## The id a company's own things (towers, fences) put in a "dealt" table.
func credit(cid: int) -> int:
	return -cid if together(state) else cid


## What the news calls a fighter.
func who(pid: int) -> String:
	var p: Dictionary = state.players.get(pid, {})
	return String(p.get("name", "Somebody")) if together(state) else "%s's CEO" % p.get("name", "Somebody")


## Where a player's fighter stands, INF when it isn't there.
func where(pid: int) -> Vector2:
	var f = state.fighters.get(pid)
	if not f is Dictionary or not (f.get("x") is float and f.get("y") is float) or not is_finite(f.x) or not is_finite(f.y):
		return Vector2.INF
	return Vector2(f.x, f.y)


func is_down(pid: int) -> bool:
	var f = state.fighters.get(pid)
	return f is Dictionary and f.get("down") is bool and f.down


## Where the company's fighters stand, without those who are down: {pid: Vector2}
func crew_at(cid: int) -> Dictionary:
	var out := {}
	for pid: int in state.fighters:
		if firm(state, pid) == cid and not is_down(pid) and where(pid) != Vector2.INF:
			out[pid] = where(pid)
	return out


## The company's standing fighter nearest a place, 0 when nobody is within reach.
func nearest(cid: int, at: Vector2, reach := INF) -> int:
	var best := 0
	var all := crew_at(cid)
	for pid: int in all:
		if all[pid].distance_to(at) <= reach:
			reach = all[pid].distance_to(at)
			best = pid
	return best


## Seats a player in a company and returns their pid, 0 when the table is full. Somebody who comes back under their old name gets their old seat.
## klass: the class picked on the title page (a Gear.STARTERS key), "" for a seat without one. The class brings its character: ceo only counts without one.
func add_player(cid: int, name: String, ceo: String, klass := "") -> int:
	if not state.companies.has(cid):
		return 0
	if not together(state):
		return cid
	name = _clean(name, "Player %d" % (state.players.size() + 1))
	if not Defs.CEOS.has(ceo):
		ceo = "engineer"
	var taken := []
	for pid: int in crew(state, cid):
		taken.append(int(state.players[pid].color))
	for pid: int in state.players:
		var p: Dictionary = state.players[pid]
		if p.name == name and int(p.cid) == cid and not p.on:
			if crew(state, cid).size() >= MOST_PLAYERS:
				return 0
			p.on = true
			if Gear.klass_of(p) == "":        # a seat with a class keeps the character it has
				p.ceo = Gear.character(klass, ceo)
			if int(p.color) in taken:
				p.color = _free_color(taken)
			Gear.seat(p, state.companies[cid], klass, false)
			_perks_changed(cid, p.ceo)
			SimCatchup.seat(self, pid, false)
			return pid
	if crew(state, cid).size() >= MOST_PLAYERS:
		return 0
	ceo = Gear.character(klass, ceo)
	while state.players.values().any(func(p: Dictionary) -> bool: return p.name == name):
		name = name.left(21) + " II"
	var pid: int = state.players.size() + 1
	state.players[pid] = {"name": name, "color": _free_color(taken), "ceo": ceo, "cid": cid, "on": true,
		"weapon": "pipe", "armor": "suit", "gun": "", "item": 0, "gun_item": 0, "spells": SimGrowth.SPELLS_FIRST.duplicate(), "kit": [], "stats": {}, "moves": [], "move_on": {},
		"skills": {}, "points": int(state.companies[cid].level) - 1}      # 6.3: whoever joins late has the points of every level so far
	Gear.seat(state.players[pid], state.companies[cid], klass, true)      # the class's weapon and two of its items
	_perks_changed(cid, ceo)
	SimCatchup.seat(self, pid, true)
	return pid


## A character's company bonus (banker, engineer) counts while anybody at the company's table picked that character.
## The founder's always counts. Works on a guest's copy.
static func perk(st: Dictionary, cid: int, ceo: String) -> bool:
	var c: Dictionary = st.get("companies", {}).get(cid, {})
	if c.get("ceo", "") == ceo:
		return true
	if together(st):
		for pid: int in crew(st, cid):
			if st.players[pid].get("ceo", "") == ceo:
				return true
	return false


## Somebody sat down or left: speeds are worked out again, and the first Banker to join brings the Banker's starting money once.
func _perks_changed(cid: int, ceo := "") -> void:
	if _fx.has(cid):
		_fx[cid] = speeds(state, cid, 0, hid.down.get(cid, 0.0) > state.t)
	var c: Dictionary = state.companies[cid]
	if ceo == "banker" and c.ceo != "banker" and not c.get("banker_paid", false):
		c["banker_paid"] = true
		c.cash += BANKER_CASH


## Another class at headquarters: the player becomes that class's character, and leaves the old one's bonus behind.
func change_character(pid: int, klass: String) -> void:
	var p: Dictionary = state.players[pid]
	var c: Dictionary = state.companies[p.cid]
	if pid == 1:                          # the founder's character is the company's
		if c.ceo == "banker":
			c["banker_paid"] = true       # the $500 came at the start: not again with the next Banker
		c.ceo = Gear.character(klass, c.ceo)
	p.ceo = Gear.character(klass, p.ceo)
	_perks_changed(int(p.cid))            # no money: that is for starting as a Banker


static func _free_color(taken: Array) -> int:
	for i in MOST_PLAYERS:
		if i not in taken:
			return i
	return 0


## A player left the table: their fighter goes, their seat and what they hold wait for them.
func drop_player(pid: int) -> void:
	if not together(state) or not state.players.has(pid):
		state.fighters.erase(pid)
		return
	state.players[pid].on = false
	SimCatchup.left(self, pid)
	state.fighters.erase(pid)
	_perks_changed(int(state.players[pid].cid))
	news("%s has left. %s carries on" % [state.players[pid].name, state.companies[state.players[pid].cid].name])


## Returns the new company's id, or 0 when the map is full. Together there is one company, and its players come through add_player.
func add_company(name: String, ai: bool, ceo: String) -> int:
	if together(state) and (ai or not state.companies.is_empty()):
		return 0
	var spot := Vector2i(-1, -1)
	for c in Defs.HQ_CLAIMS:
		if _land[_ci(c.x, c.y)] == 0:
			spot = c
			break
	if spot.x < 0 or state.companies.size() >= Defs.HQ_CLAIMS.size():
		return 0
	var cid: int = state.companies.size() + 1
	if not Defs.CEOS.has(ceo):
		ceo = "engineer"
	var auto := {}
	for g: String in Defs.GOODS:
		auto[g] = floori(SimMarket.base(g) * 0.5)
	state.companies[cid] = {"name": _clean(name, SimRival.pick_name(self) if ai else "Company %d" % cid), "color": cid - 1, "ai": ai, "cash": float(Defs.START_CASH + (500 if ceo == "banker" else 0)),
		"ceo": ceo, "stock": {}, "cap": STORE, "auto": auto, "keep": {} if ai else Defs.KEEP.duplicate(), "machine": 0, "robots": false, "research": [], "loans": [], "insured": false,
		"shares": {cid: 60, 0: 40}, "shorts": [], "price": 0.0, "price_hist": [], "profit": 0.0, "worth": 0.0, "relics": 0,
		"weapon": "pipe", "armor": "suit", "owned_gear": ["pipe", "suit"], "hq_level": 0, "orders": {"sell": true, "repair": true, "guard": true},
		"pow_made": 0, "pow_used": 0, "owner": 0, "anger": 0.0, "offers": [], "weak": false, "debt_limit": 0, "wages": 0.0, "steady": 0.0}
	state.companies[cid].merge(SimGrowth.fields())
	if together(state):
		for k: String in HELD:
			state.companies[cid].erase(k)
		state.companies[cid].orders.merge(SimSiege.ORDERS)
		state.companies[cid].stock = SimSiege.SUPPLIES.duplicate()      # what the expedition landed with: enough for the first shells and a first kit item
		state.companies[cid].keep.merge(SimSiege.SUPPLIES)
		state.companies[cid].cash += SimSiege.START_MORE
	else:
		state.companies[cid].merge({"cid": cid, "on": true, "kit": [], "stats": {}})
	hid.led[cid] = [0.0]
	hid.mood[cid] = 1.0
	hid.gifts[cid] = {}
	hid.heat[cid] = 0.0
	hid.down[cid] = 0.0
	_take_claim(cid, spot.x, spot.y, 400)
	_place(cid, "hq", spot.x * Defs.CLAIM + 2, spot.y * Defs.CLAIM + 2)
	_refresh(cid)
	var c: Dictionary = state.companies[cid]
	c.worth = SimFinance.worth(self, cid)
	hid.fair[cid] = SimFinance.fair_target(self, cid)
	c.price = hid.fair[cid]
	c.price_hist = [c.price]
	SimFinance.set_limit(self, cid)
	return cid


func net_worth(cid: int) -> float:
	if not state.companies.has(cid):
		return 0.0
	return SimFinance.worth(self, cid)


## Every change of cash goes through here. op = part of the business's profit (not buying, borrowing or trading shares).
func pay(cid: int, n: float, why: String, op := true, at := Vector2.INF, quiet := false) -> void:
	var c: Dictionary = state.companies[cid]
	n = maxf(n, -c.cash)
	c.cash += n
	var steady := op and (why in STEADY or why.begins_with("Interest from"))
	if op:
		var led: Array = hid.led[cid]
		led[-1] += n
	if steady:
		var even: Array = hid.get_or_add("steady", {}).get_or_add(cid, [0.0])
		even[-1] += n
	if n < 0.0 and _spent != null:
		_spent.append([-n, why])
	if not quiet and absf(n) >= 1.0:
		var e := {"kind": "cash", "cid": cid, "n": roundi(n), "why": why, "at": hq_pos(cid) if at == Vector2.INF else at}
		if op and not steady and n > 0.0:
			e.once = true                 # a one-off: a manual sale, a bounty, a contract. Not part of the steady income
		_events.append(e)


func hq_pos(cid: int) -> Vector2:
	var b = state.builds.get(hid.get("hq", {}).get(cid, 0))
	return build_pos(b) if b != null else SimRift.gate()


func hq_bid(cid: int) -> int:
	return hid.get("hq", {}).get(cid, 0)


# ---------------------------------------------------------------- land

func _ci(cx: int, cy: int) -> int:
	return cy * Defs.CLAIMS.x + cx


## 0 = free
func claim_owner(cx: int, cy: int) -> int:
	return _land[_ci(cx, cy)] if Checks.claim_ok(cx, cy) else 0


func claims_of(cid: int) -> Array[Vector2i]:
	if _mine.is_empty():
		for i in _land.size():
			if _land[i] != 0:
				var list: Array[Vector2i] = _mine.get(_land[i], [] as Array[Vector2i])
				list.append(Vector2i(i % Defs.CLAIMS.x, i / Defs.CLAIMS.x))
				_mine[_land[i]] = list
	return _mine.get(cid, [] as Array[Vector2i])


func claim_value(cx: int, cy: int) -> int:
	return Checks.claim_value(world, cx, cy)


## -1 when this company can't buy it.
func claim_cost(cid: int, cx: int, cy: int) -> int:
	return Checks.claim_cost(state, world, cid, cx, cy)


func _claim(cid: int, cx: int, cy: int) -> String:
	var no := Checks.can_claim(state, world, cid, cx, cy)
	if no != "":
		return no
	var cost := claim_cost(cid, cx, cy)
	if Checks.is_outpost(state, cid, cx, cy):
		state.companies[cid].outpost = "%d,%d" % [cx, cy]
		news("%s has opened an outpost in %s" % [state.companies[cid].name, Defs.region_of(Vector2i(cx, cy)).title.replace("The ", "the ")])
	pay(cid, -cost, "Land", false)
	_take_claim(cid, cx, cy, cost)
	return ""


func _take_claim(cid: int, cx: int, cy: int, paid: int) -> void:
	state.claims["%d,%d" % [cx, cy]] = cid
	hid.paid["%d,%d" % [cx, cy]] = paid
	_land[_ci(cx, cy)] = cid
	_mine = {}
	_changed(cx * Defs.CLAIM, cy * Defs.CLAIM, Vector2i(8, 8))
	SimNests.look(self, cid, Vector2i(cx, cy))


## The bank sells land: buildings fully on it go with it, ones that straddle the border are lost.
func move_claim(cx: int, cy: int, to: int, paid: int) -> void:
	var from := claim_owner(cx, cy)
	var area := Rect2i(cx * Defs.CLAIM, cy * Defs.CLAIM, Defs.CLAIM, Defs.CLAIM)
	for bid: int in state.builds.keys():
		var b: Dictionary = state.builds[bid]
		var r := Rect2i(Vector2i(b.x, b.y), Defs.BUILDS[b.kind].size)
		if not area.intersects(r):
			continue
		if to != 0 and area.encloses(r):
			b.cid = to
			b.erase("far")
		else:
			_remove(bid)
	var key := "%d,%d" % [cx, cy]
	if to == 0:
		state.claims.erase(key)
		hid.paid.erase(key)
		_land[_ci(cx, cy)] = 0
		_mine = {}
	else:
		_take_claim(to, cx, cy, paid)
	_changed(cx * Defs.CLAIM, cy * Defs.CLAIM, Vector2i(8, 8))
	_index()
	for cid: int in [from, to]:
		if cid != 0:
			_join_fields(cid)
			_refresh(cid)


# ---------------------------------------------------------------- buildings

static func build_pos(b: Dictionary) -> Vector2:
	return (Vector2(b.x, b.y) + Vector2(Defs.BUILDS[b.kind].size) * 0.5) * Defs.CELL


static func max_hp(b: Dictionary) -> float:
	return Defs.BUILDS[b.kind].hp * (1.0 + LEVEL_HP * b.level)


static func upgrade_cost(b: Dictionary) -> int:
	return level_cost(b.kind, b.level)


## What the step up from this level costs for a building of this kind. A siege mortar has its own prices.
static func level_cost(kind: String, level: int) -> int:
	if kind == "mortar":
		return int(SimSiege.MORTAR_UP[clampi(level, 0, SimSiege.MORTAR_UP.size() - 1)])
	return maxi(120, roundi(Defs.BUILDS[kind].cost * [0.8, 1.5][mini(level, 1)]))


func build_at(x: int, y: int) -> int:
	return _occ[y * Defs.MAP.x + x] if World.inside(x, y) else 0


func can_build(cid: int, kind: String, x: int, y: int) -> String:
	if not state.companies.has(cid):
		return "No such company"
	if not Defs.BUILDS.has(kind) or kind == "hq":
		return "You can't build that"
	var no := spot_ok(cid, kind, x, y)
	return no if no != "" else _afford(cid, Checks.build_cost(state, cid, kind))


func spot_ok(cid: int, kind: String, x: int, y: int) -> String:
	return Checks.spot(state, world, cid, kind, x, y, _occ, _land)


func ore_left(x: int, y: int) -> int:
	return Checks.ore_left(state, world, x, y)


func _place(cid: int, kind: String, x: int, y: int, index := true) -> int:
	var bid := new_id()
	var b := {"kind": kind, "x": x, "y": y, "cid": cid, "hp": float(Defs.BUILDS[kind].hp), "on": true, "make": "", "next": "", "n": 0, "t": 0.0,
		"level": 0, "short": "", "w": 0.0}
	match kind:
		"field":
			b.make = "wheat"
			b.farm = true
			for p in Checks.rim(x, y, Vector2i(2, 2)):     # copy the neighbour's crop
				var o = state.builds.get(build_at(p.x, p.y))
				if o != null and o.cid == cid and o.kind == "field":
					b.make = o.next if o.next != "" else o.make
		"drill":
			b.make = _ores_under(x, y)[0]
		"kitchen", "refinery", "factory":
			b.make = Checks.first_recipe(state, cid, kind)
		"hq":
			if not hid.has("hq"):
				hid.hq = {}
			hid.hq[cid] = bid
	if kind in SimTrucks.PRODUCERS or kind == "camp":
		b.load = {}
	if kind == "camp":
		b.store = {}
	if kind in ["kitchen", "refinery", "factory"]:
		b.feed = {}
	state.builds[bid] = b
	_changed(x, y, Defs.BUILDS[kind].size)
	if index:
		_index()
	return bid


## Goods a drill here could dig, the biggest first.
func _ores_under(x: int, y: int) -> Array:
	var sums := {}
	for j in range(y, y + 2):
		for i in range(x, x + 2):
			var g := world.deposit(i, j)
			if g != "" and ore_left(i, j) > 0:
				sums[g] = sums.get(g, 0) + ore_left(i, j)
	var out := sums.keys()
	out.sort_custom(func(a, b): return sums[a] > sums[b])
	return out


func _ores_left(b: Dictionary) -> int:
	var n := 0
	for i in 4:
		n += ore_left(b.x + i % 2, b.y + i / 2)
	return n


func _build(cid: int, kind: String, x: int, y: int) -> String:
	var no := can_build(cid, kind, x, y)
	if no != "":
		return no
	var gift := Crew.has_free(state, cid, kind)
	pay(cid, -Checks.build_cost(state, cid, kind), Defs.BUILDS[kind].title, false, (Vector2(x, y) + Vector2(Defs.BUILDS[kind].size) * 0.5) * Defs.CELL)
	var bid := _place(cid, kind, x, y)
	if gift:                              # the tutorial's reward: placed for nothing, and a factory starts on shells for the first mortar
		state.companies[cid].free[kind] = int(state.companies[cid].free[kind]) - 1
		state.builds[bid].gift = true
		if kind == "factory" and Defs.RECIPES.has("shell"):
			state.builds[bid].make = "shell"
	if kind == "farm" or kind == "field":
		_join_fields(cid)
	_refresh(cid)
	_events.append({"kind": "built", "bid": bid, "at": build_pos(state.builds[bid]), "cid": cid, "what": kind})
	SimGrowth.first(self, cid, kind)
	return ""


## A line of fence: as much of it as is allowed and affordable. "" if any of it stands.
func _fence(cid: int, cells: Array) -> String:
	var cost := Checks.build_cost(state, cid, "fence")
	var why := "Drag over your own land"
	var n := 0
	var last := 0
	for p in cells.slice(0, 40):
		if not (p is Vector2i or (p is Vector2 and p.is_finite())):
			continue
		if absf(p.x) > Defs.MAP.x or absf(p.y) > Defs.MAP.y:
			continue
		var at := Vector2i(p)
		var no := spot_ok(cid, "fence", at.x, at.y)
		if no == "":
			no = _afford(cid, cost * (n + 1))
			if no != "":
				why = no
				break
			last = _place(cid, "fence", at.x, at.y, false)
			_occ[at.y * Defs.MAP.x + at.x] = last
			n += 1
		elif n == 0:
			why = no
	if n == 0:
		return why
	_index()
	pay(cid, -cost * n, "Electric fence", false, build_pos(state.builds[last]))
	_refresh(cid)
	_events.append({"kind": "built", "bid": last, "at": build_pos(state.builds[last]), "cid": cid, "what": "fence", "n": n})
	SimGrowth.first(self, cid, "fence")
	return ""


func _remove(bid: int) -> void:
	var b: Dictionary = state.builds[bid]
	state.builds.erase(bid)
	_changed(b.x, b.y, Defs.BUILDS[b.kind].size)


## Tells the rivals' memory of good building spots which claims to look at again.
func _changed(x: int, y: int, size: Vector2i) -> void:
	for cy in range(maxi(0, (y - 3) / Defs.CLAIM), mini(Defs.CLAIMS.y, (y + size.y + 2) / Defs.CLAIM + 1)):
		for cx in range(maxi(0, (x - 3) / Defs.CLAIM), mini(Defs.CLAIMS.x, (x + size.x + 2) / Defs.CLAIM + 1)):
			_cver[_ci(cx, cy)] += 1


func _demolish(cid: int, bid: int) -> String:
	var b: Dictionary = state.builds[bid]
	if b.kind == "hq":
		return "You can't knock down your headquarters"
	var back: float = invested(b) * (SCRAP_MORE if perk(state, cid, "liquidator") else SCRAP) * b.hp / max_hp(b)
	var at := build_pos(b)
	_remove(bid)
	if b.kind == "camp":
		SimSiege.camp_gone(self, b, true)
	_index()
	_join_fields(cid)
	_refresh(cid)
	pay(cid, back, "Sold for scrap", false, at)
	return ""


## A save from before the Iron Hills were laid out on three levels. The Lowlands are the same, but what stood in the hills may lie in rock now, so every
## building there is paid back in full, its goods go home, and the nests and crates are those of the new land. Plots stay with whoever owns them.
func _new_hills() -> void:
	state.land = World.LAND
	var west := Defs.REGION.x * Defs.CLAIM
	for bid: int in state.builds.keys():
		var b: Dictionary = state.builds[bid]
		if b.x < west or b.kind == "hq" or not state.companies.has(b.cid):
			continue
		var c: Dictionary = state.companies[b.cid]
		c.cash += invested(b)
		for held: String in ["store", "load", "feed"]:
			if b.get(held) is Dictionary:
				for g: String in b[held]:
					c.stock[g] = int(c.stock.get(g, 0)) + int(b[held][g])
		state.builds.erase(bid)
	for id: int in state.trucks:
		var tr: Dictionary = state.trucks[id]
		if tr.x < west * Defs.CELL or not state.companies.has(tr.cid):
			continue
		var c: Dictionary = state.companies[tr.cid]
		for g: String in tr.load:
			c.stock[g] = int(c.stock.get(g, 0)) + int(tr.load[g])
		var at := hq_pos(tr.cid) + Vector2(0, 4.0)
		tr.merge({"x": at.x, "y": at.y, "load": {}, "to": 0, "state": "idle"}, true)
	for k: String in state.left.keys():
		if int(k.get_slice(",", 0)) >= west:
			state.left.erase(k)
	SimNests.again(self)
	Raid.moved(self)
	_index()


## Money put into a building so far.
static func invested(b: Dictionary) -> float:
	var cost := float(Defs.BUILDS[b.kind].cost)
	for i in b.level:
		cost += level_cost(b.kind, i)
	return cost


func _upgrade(cid: int, bid: int) -> String:
	var b: Dictionary = state.builds[bid]
	if b.kind == "hq":
		return _hq_up(cid)
	if b.kind in NO_UPGRADE:
		return "That can't be upgraded"
	if b.level >= (1 if RARE.has(b.kind) else 2):
		return "Already as good as it gets"
	var cost := upgrade_cost(b)
	var no := SimGrowth._buy(self, cid, "Upgrade", cost, RARE.get(b.kind, {}))
	if no != "":
		return no
	var old := max_hp(b)
	b.level += 1
	b.hp += max_hp(b) - old
	_refresh(cid)
	_events.append({"kind": "built", "bid": bid, "at": build_pos(b), "cid": cid, "what": "upgrade"})
	return ""


func _hq_up(cid: int) -> String:
	var c: Dictionary = state.companies[cid]
	if c.hq_level >= 3:
		return "Your headquarters can't get any grander"
	if c.hq_level == 2 and c.relics < 1:
		return "Level 3 needs a boss's relic"
	var no := _afford(cid, HQ_COST[c.hq_level])
	if no != "":
		return no
	pay(cid, -HQ_COST[c.hq_level], "Headquarters", false)
	if c.hq_level == 2:
		c.relics -= 1
	c.hq_level += 1
	var b: Dictionary = state.builds[hq_bid(cid)]
	var old := max_hp(b)
	b.level = c.hq_level
	b.hp += max_hp(b) - old
	_refresh(cid)
	_events.append({"kind": "built", "bid": hq_bid(cid), "at": hq_pos(cid), "cid": cid, "what": "upgrade"})
	return ""


func _make(cid: int, bid: int, good: String) -> String:
	var b: Dictionary = state.builds[bid]
	match b.kind:
		"field":
			if not Defs.CROPS.has(good):
				return "That isn't a crop"
			if b.t < 0.15 or (b.t < 1.0 and not state.companies[cid].ai):      # you see the new crop at once
				if b.make != good:
					b.t = 0.0
				b.make = good
				b.next = ""
			else:
				b.next = good if good != b.make else ""
		"drill":
			if good not in _ores_under(b.x, b.y):
				return "There is none under this drill"
			b.make = good
		"kitchen", "refinery", "factory":
			if not Defs.RECIPES.has(good) or Defs.RECIPES[good].at != b.kind:
				return "It can't make that"
			if Checks.needs_rift(good) and not Checks.needs_rift(b.make):
				b.usual = b.make               # what it goes back to when the haul is used up
			if b.t <= 0.0:
				b.make = good
				b.next = ""
			else:
				b.next = good if good != b.make else ""
		_:
			return "It doesn't make anything"
	return ""


## Anyone wrecking a building calls this. n = damage before the owner's protection.
func hurt_build(bid: int, n: float) -> void:
	var b = state.builds.get(bid)
	if b == null or not is_finite(n) or n <= 0.0:
		return
	var cid: int = b.cid
	if SimRift.away(state, cid):
		return
	if "ward" in state.companies[cid].research:
		n *= 0.7
	n *= 1.0 - Checks.skill(state, cid, "build_hp")
	if domed(b):
		n *= 0.5
	b.hp -= n
	b.hurt = state.t
	hid.heat[cid] = hid.heat.get(cid, 0.0) + n
	if b.hp > 0.0:
		return
	var at := build_pos(b)
	var c: Dictionary = state.companies[cid]
	if b.kind == "hq":
		# headquarters never disappear, but losing one hurts
		b.hp = max_hp(b) * 0.4
		b.t = 0.0
		hid.down[cid] = state.t + 45.0
		var loss := minf(c.cash * 0.12, 4000.0)
		pay(cid, -loss, "Headquarters ransacked")
		for g: String in c.stock:
			c.stock[g] = int(c.stock[g] * 0.7)
		SimMail.on(self, cid, "ransacked")
		news("%s's headquarters was ransacked. Work stops for 45 seconds" % c.name)
		_events.append({"kind": "hq_down", "cid": cid, "at": at})
		_refresh(cid)
		SimFinance.set_limit(self, cid)
		return
	var value := invested(b)
	var kind: String = b.kind
	_remove(bid)
	if kind == "camp":
		SimSiege.camp_gone(self, b, false)
	_index()
	if kind == "farm" or kind == "field":
		_join_fields(cid)
	_refresh(cid)
	_events.append({"kind": "wrecked", "bid": bid, "at": at, "cid": cid, "what": kind})
	SimFeud.wrecked(self, bid, b)
	if kind != "fence" and kind != "field":
		SimMail.on(self, cid, "wrecked", {"what": Defs.BUILDS[kind].title.to_lower()})
	if c.insured:
		pay(cid, value * SimFinance.INSURED, "Insurance", false, at)


## A fighter's shots call this for a rival's building.
func hurt_rival(cid: int, bid: int, n: float) -> void:
	SimFeud.shot(self, cid, bid, n)


## A fighter's blow, shot or spell on a nest. The combat side has worked out n.
func hurt_nest(id: int, n: float, cid: int, how: String) -> void:
	SimNests.hurt(self, id, n, cid, how)


## The same for one of the Warden's anchors in a siege (state.siege.anchors[].id).
func hurt_anchor(id: int, n: float, pid: int, how: String) -> void:
	SimSiege.hurt_anchor(self, id, n, pid, how)


## And for a part of an enemy base (Raid.PARTS).
func hurt_part(i: int, n: float, pid: int, how: String) -> void:
	Raid.hurt(self, i, n, pid, how)


## Anything that hits a truck calls this.
func hurt_truck(id: int, n: float) -> void:
	SimTrucks.hurt(self, id, n)


## Is this building under one of its owner's working shield domes?
func domed(b: Dictionary) -> bool:
	for d: Array in _domes.get(b.cid, []):
		if d[0].distance_squared_to(build_pos(b)) <= d[1] * d[1]:
			return true
	return false


## Which fields can still reach a farm through their neighbours.
func _join_fields(cid: int) -> void:
	var todo: Array = []
	var fields: Array = []
	for bid: int in state.builds:
		var b: Dictionary = state.builds[bid]
		if b.cid != cid:
			continue
		if b.kind == "farm":
			b.hub = bid
			todo.append(bid)
		elif b.kind == "field":
			b.farm = false
			fields.append(bid)
	while not todo.is_empty():
		var b: Dictionary = state.builds[todo.pop_back()]
		var near := Rect2i(Vector2i(b.x, b.y), Defs.BUILDS[b.kind].size).grow(Checks.FARM_REACH)
		for o_id: int in fields:
			var o: Dictionary = state.builds[o_id]
			if not o.farm and near.intersects(Rect2i(o.x, o.y, 2, 2)):
				o.farm = true
				o.hub = b.hub
				todo.append(o_id)


## Rebuilds the lookup tables from the state.
func _index() -> void:
	_occ = Checks.occupied(state)
	_land = Checks.owners(state)
	_mine = {}
	_cver.resize(_land.size())
	_slots = []
	for i in SLOTS:
		_slots.append([])
	_slot_dt.resize(SLOTS)
	_fields = {}
	_depots = {}
	_mortars = []
	_camps = {}
	for cid: int in state.companies:
		_fields[cid] = []
	for bid: int in state.builds:
		var b: Dictionary = state.builds[bid]
		if b.kind == "field":
			_fields[b.cid].append(bid)
		if b.kind in ["field", "drill", "kitchen", "refinery", "factory", "reactor"]:
			_slots[bid % SLOTS].append(bid)
		if b.kind in ["hq", "warehouse"]:
			_depots.get_or_add(b.cid, []).append(bid)
		elif b.kind == "mortar":
			_mortars.append(bid)
		elif b.kind == "camp":
			_camps[b.cid] = bid
	SimTrucks.mark(self)


# ---------------------------------------------------------------- the clock

func step(dt: float) -> void:
	if not is_finite(dt) or dt <= 0.0:
		return
	dt = minf(dt, 0.25)
	state.t += dt
	_tick += 1
	var slot := _tick % SLOTS
	for i in SLOTS:
		_slot_dt[i] += dt
	var part := _slot_dt[slot]
	_slot_dt[slot] = 0.0
	paths = 1
	for bid: int in _slots[slot]:
		var b: Dictionary = state.builds[bid]
		match b.kind:
			"field":
				_grow(b, part)
			"drill":
				_dig(b, part)
			"reactor":
				_burn(b, part)
			_:
				_run(b, part)
	for cid: int in state.companies:
		if cid % SLOTS == slot:
			_work_fields(cid, part)
		if (_tick + cid * 3) % 30 == 0:
			_second(cid)
			SimTrucks.plan(self, cid)
	if not state.trucks.is_empty():
		SimTrucks.step(self, dt)
	if _tick % 15 == 4:
		SimTrucks.danger(self)
		SimNests.crates(self)
		SimRift.step(self, 15.0 * dt)
		SimTown.step(self)
	if _tick % 30 == 12:
		SimFeud.step(self, 30.0 * dt)
	if _tick % 15 == 0:
		SimMarket.step(self, 15.0 * dt)
	if _tick % 5 == 0:
		SimAnger.fences(self)
		if not state.graves.is_empty():
			SimGrowth.graves(self)
	if _tick % 30 == 7:
		SimFinance.step(self, 30.0 * dt)
		SimCouncil.step(self, 30.0 * dt)
	if _tick % 30 == 22:
		SimAnger.step(self, 30.0 * dt)
		SimHunt.step(self)
		SimNests.step(self)
	SimRival.step(self)
	need_foes()
	if together(state):
		SimSiege.step(self, dt)
		if _tick % 3 == 1:
			Box.step(self, 3.0 * dt)
		if _tick % 15 == 9:
			Crew.step(self)
			Diary.step(self)
			SimPacks.step(self)
	for pid in state.fighters.keys():
		if not _sane(state.fighters[pid]) or not state.players.has(pid) or not state.players[pid].get("on", true):
			state.fighters.erase(pid)
	if foes != null:
		foes.step(dt)


## A guest sends its fighter as it likes: anything that isn't one is dropped before the rules look at it.
static func _sane(f: Variant) -> bool:
	if not f is Dictionary:
		return false
	for k: String in ["x", "y", "dir", "hp", "max", "sta", "mana", "act_t", "shield"]:
		var v = f.get(k, 0.0)
		if not (v is float or v is int) or not is_finite(v):
			return false
	for k: String in ["act", "weapon", "gun", "armor"]:
		if not (f.get(k, "") is String or f.get(k, "") is StringName):
			return false
	return f.has("x") and f.has("y") and absf(f.x) < 1000.0 and absf(f.y) < 1000.0 and f.get("down", false) is bool


## The fighting is optional: everything here also runs without combat/.
func need_foes() -> bool:
	if not _foes_tried:
		_foes_tried = true
		if ResourceLoader.exists("res://combat/foes.gd"):
			var made = load("res://combat/foes.gd")
			if made != null and made.can_instantiate():
				foes = made.new(self)
	return foes != null


## Once a second per company: power, speeds, repairs, sales.
func _second(cid: int) -> void:
	_refresh(cid)
	var c: Dictionary = state.companies[cid]
	c.worth = SimFinance.worth(self, cid)
	SimGrowth.milestones(self, cid)
	if not together(state):               # no chapters in a shared company
		SimStory.step(self, cid)
	if c.cash < 40.0 and state.t > 90.0 and c.profit < 80.0:
		SimMail.on(self, cid, "broke", {"n": Defs.fmt(c.cash)})
	SimMail.step(self, cid)
	if state.win == "worth" and not together(state) and not hid.won and c.worth >= state.goal:
		hid.won = true
		_events.append({"kind": "won", "cid": cid})
		news("%s is worth %s and has won. Business goes on" % [c.name, Defs.fmt(state.goal)])
	if not _domes.get(cid, []).is_empty():
		for b: Dictionary in state.builds.values():
			if b.cid == cid and b.hp < max_hp(b) and domed(b):
				b.hp = minf(max_hp(b), b.hp + max_hp(b) * 0.005)
	if c.orders.repair:
		_repair(cid)
	if c.orders.sell and int(state.t) % 3 == cid % 3:
		SimMarket.auto_sell(self, cid)


func _repair(cid: int) -> void:
	var c: Dictionary = state.companies[cid]
	var bill := 0.0
	for bid: int in state.builds:
		var b: Dictionary = state.builds[bid]
		if b.cid != cid:
			continue
		var top := max_hp(b)
		if b.hp >= top or state.t - b.get("hurt", -99.0) < 6.0:
			continue
		var add := minf(top - b.hp, top * 0.02)
		var cost := add / top * (invested(b) if b.kind == "fence" else maxf(200.0, invested(b))) * 0.3
		if bill + cost > c.cash:
			break
		bill += cost
		b.hp += add
	if bill > 0.0:
		pay(cid, -bill, "Repairs", true, Vector2.INF, true)


## Power, storage and speed for one company.
func _refresh(cid: int) -> void:
	var c: Dictionary = state.companies[cid]
	var made: float = HQ_POWER * c.hq_level
	var used := 0
	var cap: int = STORE + 150 * c.hq_level
	var heat := 0.0
	var value := 0.0
	var n := 0
	var fences := 0
	var domes := []
	var tower := false
	var burning := false
	for bid: int in state.builds:
		var b: Dictionary = state.builds[bid]
		if b.cid != cid:
			continue
		var def: Dictionary = Defs.BUILDS[b.kind]
		value += invested(b) * (0.1 if b.kind in GRAND else 1.0)
		if b.kind == "fence":
			fences += 1 if b.on else 0
			continue
		n += 0 if b.kind == "field" else 1
		if b.kind == "warehouse":
			cap += 200 + 100 * b.level
		elif b.kind == "exchange":
			tower = b.on
		elif b.kind == "reactor" and b.on and b.short == "":
			burning = true
		if not b.on:
			continue
		if b.kind == "shield":
			domes.append([build_pos(b), DOME + 4.0 * b.level])
		if def.power > 0:
			made += power_of(b)
		else:
			used -= def.power
		if b.short == "" or b.kind == "field" or b.kind == "generator":
			heat += def.anger * (1.0 + 0.25 * b.level)
	used += ceili(fences / 4.0)
	c.pow_made = roundi(made)
	c.pow_used = used
	c.overdrive = burning
	c.sell_rate = (1.0 + Checks.skill(state, cid, "sell")) * (1.0 + (SimMarket.EXCHANGE if tower else 0.0))
	c.cap = cap
	if "quiet" in c.research:
		heat *= 0.7
	c.anger = heat
	c.wages = value * WAGES * (0.2 + n / 34.0) * committee(c)
	_domes[cid] = domes if powered(c) else []
	_fx[cid] = speeds(state, cid, 0, hid.down.get(cid, 0.0) > state.t)


## Computer companies are run by committees: the bigger they get, the more people they pay. Keeps the leader from running away.
static func committee(c: Dictionary) -> float:
	return 1.5 + clampf(c.worth / 45000.0, 0.0, 4.5) if c.ai else 1.0


## What one building adds to the grid right now.
static func power_of(b: Dictionary) -> float:
	var p: float = Defs.BUILDS[b.kind].power
	if b.kind == "reactor":
		return (p + 25.0 * b.level) if b.short == "" else p * 0.1
	return p * (1.0 + LEVEL_SPEED * b.level) if b.kind == "generator" else p


## Fences and domes need at least half the power they ask for.
static func powered(c: Dictionary) -> bool:
	return c.pow_made > 0 and c.pow_made * 2 >= c.pow_used


## How fast everything a company owns works. A guest can ask too. more = power something new would use.
static func speeds(st: Dictionary, cid: int, more := 0, down := false) -> Dictionary:
	var c: Dictionary = st.companies[cid]
	var speed := minf(1.0, c.pow_made / maxf(1.0, c.pow_used + more))
	if perk(st, cid, "engineer"):
		speed *= 1.15
	speed *= (1.0 + 0.05 * c.hq_level) * (1.0 + Checks.skill(st, cid, "output"))
	if c.get("overdrive", false):
		speed *= OVERDRIVE
	if c.get("boost", {}).get("until", 0.0) > st.t:
		speed *= c.boost.mult
	if down:
		speed = 0.0
	var plants := speed * (1.25 if "line" in c.research else 1.0)
	return {
		"kitchen": plants * PACE.kitchen, "refinery": plants * PACE.refinery, "factory": plants * PACE.factory,
		"field": speed * (1.25 if "yield" in c.research else 1.0),
		"drill": speed * (1.3 if "deep" in c.research else 1.0) * (0.5 if st.policy.has("drill_cap") else 1.0),
		"work": Defs.MACHINES[c.machine].speed * (1.15 if perk(st, cid, "engineer") else 1.0) * (1.0 + Checks.skill(st, cid, "output"))}


func fx(cid: int, what: String) -> float:
	if not _fx.has(cid):
		_refresh(cid)
	return _fx[cid][what]


func room(cid: int, good: String) -> int:
	return maxi(0, state.companies[cid].cap - int(state.companies[cid].stock.get(good, 0)))


func add_stock(cid: int, good: String, n: int) -> void:
	var stock: Dictionary = state.companies[cid].stock
	stock[good] = maxi(0, int(stock.get(good, 0)) + n)


func field_speed(b: Dictionary) -> float:
	if not b.has("soil"):
		b.soil = soil_under(world, b.x, b.y)
	return soil_speed(b.soil) * (1.0 + LEVEL_SPEED * b.level)


static func soil_under(w: World, x: int, y: int) -> float:
	return (w.soil(x, y) + w.soil(x + 1, y) + w.soil(x, y + 1) + w.soil(x + 1, y + 1)) * 0.25


static func soil_speed(soil: float) -> float:
	return 0.75 + 0.35 * soil


## Units a second for a level 1 drill with that many of its four cells on ore, before the company's own speed.
static func dig_speed(good: String, cells: int) -> float:
	return (0.4 + 0.15 * cells) * ORE_SPEED[good] / DIG


func _grow(b: Dictionary, dt: float) -> void:
	if not b.on:
		b.short = "Switched off"
	elif not b.farm:
		b.short = "No farm nearby"
	elif b.t < 1.0:
		b.short = ""
		b.t = minf(1.0, b.t + dt * _fx[b.cid].field * field_speed(b) / Defs.CROPS[b.make])


func _work_fields(cid: int, dt: float) -> void:
	var list: Array = _fields.get(cid, [])
	if list.is_empty() or hid.down.get(cid, 0.0) > state.t:
		return
	var c: Dictionary = state.companies[cid]
	var full: float = dt * _fx[cid].work
	var people: Array = [ceo_pos(cid)] if c.ai else crew_at(cid).values()
	var close := full
	var hand := COVER if SimRift.away(state, cid) else HAND
	var far := full * hand
	for bid: int in list:
		var b: Dictionary = state.builds[bid]
		if b.t < 1.0 or not b.on or not b.farm:
			continue
		if SimTrucks.room(self, b, b.make) < 1:
			b.short = "Waiting for a truck" if b.far else "Storage is full"
			continue
		var spot := build_pos(b)
		var here: bool = c.robots or people.any(func(at: Vector2) -> bool: return at.distance_squared_to(spot) < NEAR * NEAR)
		b.short = ""
		if close <= 0.0 or (not here and far <= 0.0):
			b.short = "Ripe, waiting to be worked"
			continue
		# one machine per company: time spent on this field is gone for the next
		var have := close if here else minf(far, close)
		var use := minf(have, WORK - b.w)
		b.w += use
		if here:
			close -= use
			far -= use * hand
		else:
			far -= use
			close -= use / hand
		b.n = roundi(b.w / WORK * 100.0)
		if b.w >= WORK - 0.0001:
			SimTrucks.put(self, b, b.make, mini(YIELD[b.make], SimTrucks.room(self, b, b.make)))
			b.w = 0.0
			b.n = 0
			b.t = 0.0
			if b.next != "":
				b.make = b.next
				b.next = ""


## Where the company's first fighter stands, or INF when nobody is there to work. A computer CEO stays at the farm.
func ceo_pos(cid: int) -> Vector2:
	if state.companies[cid].ai:
		for bid: int in _fields.get(cid, []):
			if state.builds.has(bid):
				return build_pos(state.builds[bid])
		return hq_pos(cid)
	var all := crew_at(cid)
	return all[all.keys().min()] if not all.is_empty() else Vector2.INF


func _dig(b: Dictionary, dt: float) -> void:
	if not b.on:
		b.short = "Switched off"
		return
	if SimTrucks.room(self, b, b.make) < 1:
		b.short = "Waiting for a truck" if b.far else "Storage is full"
		return
	if not b.has("cells") or b.cells < 0:
		b.cells = 0
		for j in 2:
			for i in 2:
				if world.deposit(b.x + i, b.y + j) == b.make and ore_left(b.x + i, b.y + j) > 0:
					b.cells += 1
		if b.cells == 0:
			var other := _ores_under(b.x, b.y)
			if other.is_empty():
				b.short = "Dug out"
				b.cells = -1
				if not b.get("spent", false):
					b.spent = true
					_changed(b.x, b.y, Vector2i(2, 2))
				return
			b.make = other[0]
			b.cells = -1
			return
	b.short = ""
	b.t += dt * _fx[b.cid].drill * dig_speed(b.make, b.cells) * (1.0 + LEVEL_SPEED * b.level)
	while b.t >= 1.0:
		b.t -= 1.0
		b.n += 1
		SimTrucks.put(self, b, b.make, 1)
		var best := Vector2i(-1, -1)
		var most := 0
		for j in 2:
			for i in 2:
				var p := Vector2i(b.x + i, b.y + j)
				if world.deposit(p.x, p.y) == b.make and ore_left(p.x, p.y) > most:
					most = ore_left(p.x, p.y)
					best = p
		if most > 0:
			state.left["%d,%d" % [best.x, best.y]] = most - 1
		if most <= 1:
			b.cells = -1
			return


## A reactor eats crystal from the storage. Without it, it only smoulders.
func _burn(b: Dictionary, dt: float) -> void:
	if not b.on:
		b.short = "Switched off"
		return
	if b.t > 0.0:
		b.t = maxf(0.0, b.t - dt / BURN)
	if b.t <= 0.0:
		if int(state.companies[b.cid].stock.get("crystal", 0)) < 1:
			b.short = "Needs crystal"
			return
		add_stock(b.cid, "crystal", -1)
		b.t = 1.0
	b.short = ""


func _run(b: Dictionary, dt: float) -> void:
	if not b.on:
		b.short = "Switched off"
		return
	var rec: Dictionary = Defs.RECIPES[b.make]
	var c: Dictionary = state.companies[b.cid]
	var from: Dictionary = b.feed if b.far else c.stock
	if b.t <= 0.0:
		if b.next != "":
			b.make = b.next
			b.next = ""
			rec = Defs.RECIPES[b.make]
		if SimTrucks.room(self, b, b.make) < rec.n:
			b.short = "Waiting for a truck" if b.far else "Storage is full"
			return
		for g: String in rec["in"]:
			if int(from.get(g, 0)) < rec["in"][g]:
				b.short = "Needs " + Defs.GOODS[g].title.to_lower()
				if b.has("usual") and not Defs.trades(g) and int(c.stock.get(g, 0)) < rec["in"][g]:
					b.make = b.usual
					b.erase("usual")
				return
		for g: String in rec["in"]:
			from[g] -= rec["in"][g]
		b.t = 0.0001
	b.short = ""
	b.t += dt * _fx[b.cid][b.kind] * (1.0 + LEVEL_SPEED * b.level) / rec.time
	if b.t >= 1.0:
		if SimTrucks.room(self, b, b.make) < rec.n:
			b.t = 1.0
			b.short = "Waiting for a truck" if b.far else "Storage is full"
			return
		SimTrucks.put(self, b, b.make, rec.n)
		b.n += rec.n
		b.t = 0.0


# ---------------------------------------------------------------- commands

func _afford(cid: int, cost: float) -> String:
	return Checks.afford(state, cid, cost)


## A whole number from anything, or -1 when it isn't one we can use.
static func num(args: Dictionary, key: String) -> int:
	var v = args.get(key)
	if v is int:
		return v if v >= 0 and v <= BIG else -1
	if v is float:
		return int(v) if is_finite(v) and v >= 0.0 and v <= BIG else -1
	return -1


static func word(args: Dictionary, key: String) -> String:
	var v = args.get(key)
	return String(v) if v is String or v is StringName else ""


static func _clean(s: String, other: String) -> String:
	s = s.strip_edges().strip_escapes().replace("[", "").replace("]", "").left(24)
	return s if s != "" else other


## pid: the player who asks. What they hold changes on the player; everything else is done for their company.
func command(pid: int, what: String, args: Dictionary) -> String:
	var cid := firm(state, pid) if pid > 0 else 0
	if not state.companies.has(cid):
		return "No such company"
	if together(state):                   # shared money: SimCrew shows purchases, asks the host when the rule is on, and takes pings
		var said: String = Crew.command(self, pid, what, args)
		if said == "":
			Diary.did(self, pid, what)
		return said
	if what in ["rule", "spend_answer", "ping", "call", "guide"]:
		return "Not in this mode"
	return _command(pid, what, args)


func _command(pid: int, what: String, args: Dictionary) -> String:
	var cid := firm(state, pid) if pid > 0 else 0
	if not state.companies.has(cid):
		return "No such company"
	var c: Dictionary = state.companies[cid]
	var p: Dictionary = state.players[pid]
	if together(state) and what in SimSiege.NOT_TOGETHER and not (what == "wake" and args.get("practice") is bool and args.practice):
		return "Not in this venture"
	match what:
		"claim":
			return _claim(cid, num(args, "cx"), num(args, "cy"))
		"kit_take":
			return SimSiege.kit_take(self, pid, word(args, "id"))
		"kit_drop":
			return SimSiege.kit_drop(self, pid, num(args, "slot"))
		"klass_pick":                        # an old save's player picks a class once: Gear.pick_command
			return Gear.pick_command(p, c, word(args, "id"), together(state))
		"klass_change":                      # 5.7: another class, only at headquarters (or anywhere in a practice fight)
			return SimSiege.klass_change(self, pid, word(args, "id"))
		"catchup":                           # the page "While you were away" has been seen
			return SimCatchup.command(self, pid, args)
		"special_set":                       # 5.9: which special move is on a weapon or gun
			return SimHunt.slot(self, pid, word(args, "on"), word(args, "id"))
		"klass_make":                        # 5.7: set a factory to the next item of my class
			return SimSiege.klass_make(self, pid)
		"siege":
			return SimSiege.command(self, pid, args)
		"cannon":
			return SimSiege.fire(self, pid, args)
		"mortar":                            # 5.12: aimed at the ore depot by whoever stands beside it
			return Raid.order(self, pid, args)
		"prize":
			return Spoils.command(self, pid, args)
		"depot_fix":
			return Spoils.fix(self, pid)
		"travel":
			return Warp.command(self, pid, word(args, "to"))
		"rush":
			return SimSiege.rush(self, pid, args)
		"breaker":
			return SimSiege.breaker(self, pid)
		"work":
			return Work.command(self, pid, args)
		"build":
			if word(args, "kind") == "fence" and args.get("cells") is Array:
				var done := _fence(cid, args.cells)
				if done == "":
					SimSiege.built(self, pid, "fence", 0)
				return done
			var said := _build(cid, word(args, "kind"), num(args, "x"), num(args, "y"))
			if said == "":
				SimSiege.built(self, pid, word(args, "kind"), build_at(num(args, "x"), num(args, "y")))
			if said == "" and word(args, "kind") == "field" and Defs.CROPS.has(word(args, "good")):
				var made := build_at(num(args, "x"), num(args, "y"))      # planted with the crop you were holding
				if made != 0:
					state.builds[made].make = word(args, "good")
			return said
		"hunt":
			return SimHunt.call_pack(self, cid, pid)
		"demolish", "upgrade", "make", "toggle":
			var bid := num(args, "bid")
			if not state.builds.has(bid):
				return "That building is gone"
			if state.builds[bid].cid != cid:
				return "That isn't your building"
			match what:
				"demolish":
					return _demolish(cid, bid)
				"upgrade":
					return _upgrade(cid, bid)
				"make":
					var made := _make(cid, bid, word(args, "good"))
					if made == "":
						state.builds[bid].set_by = pid
					return made
			if state.builds[bid].kind == "hq":
				return "Headquarters never close"
			state.builds[bid].on = not state.builds[bid].on
			_refresh(cid)
			return ""
		"hq":
			return _hq_up(cid)
		"machine":
			if c.machine >= Defs.MACHINES.size() - 1:
				return "You own the best machine"
			var cost: int = Defs.MACHINES[c.machine + 1].cost
			var no := _afford(cid, cost)
			if no == "":
				pay(cid, -cost, Defs.MACHINES[c.machine + 1].title, false)
				c.machine += 1
				_refresh(cid)
			return no
		"robots":
			if c.robots:
				return "You already have robots"
			var no := _afford(cid, Defs.ROBOTS_COST)
			if no == "":
				pay(cid, -Defs.ROBOTS_COST, "Robots", false)
				c.robots = true
				SimMail.on(self, cid, "robots")
			return no
		"research":
			var id := word(args, "id")
			if not Defs.RESEARCH.has(id):
				return "Nobody can research that"
			if id in c.research:
				return "Already done"
			var no := _afford(cid, Defs.RESEARCH[id].cost)
			if no == "":
				pay(cid, -Defs.RESEARCH[id].cost, Defs.RESEARCH[id].title, false)
				c.research.append(id)
				_refresh(cid)
			return no
		"gear":
			return _gear(pid, word(args, "id"))
		"equip":
			var id := word(args, "id")
			if id not in c.owned_gear:
				return "You don't own that"
			if not Gear.can_hold(Gear.klass_of(p), id):
				return _not_yours(id)
			_hold_gear(p, id)
			return ""
		"learn", "respec", "spell_learn", "spell_set":
			return SimGrowth.command(self, pid, what, args)
		"forge", "forge_off":
			return Smith.command(self, pid, what, args)
		"item_equip", "item_scrap":
			return SimItems.command(self, pid, what, args)
		"mail_read", "mail_choose":
			return SimMail.command(self, cid, what, args)
		"rift":
			return SimRift.command(self, pid, args)
		"town":
			return SimTown.command(self, pid, args)
		"raid", "truce":
			return SimFeud.command(self, cid, what, args)
		"trucks":
			return SimTrucks.command(self, cid, args)
		"box":
			return Box.command(self, pid, args)
		"pack":
			return SimPacks.command(self, pid, args)
		"deck":
			return SimDeck.command(self, pid, args)
		"orders":
			var key := word(args, "key")
			if key == "rush":                 # the emergency delivery is given like an order (the wheel), and is the "rush" command
				return SimSiege.rush(self, pid, args)
			if key == "breaker":
				return SimSiege.breaker(self, pid)
			if key == "escort" and c.orders.has(key):       # where the guards are to be: "camp", "road" or "me" (whoever says so)
				if not word(args, "on") in SimSiege.ESCORTS:
					return "Camp, road or me?"
				c.orders.escort = word(args, "on")
				c.orders.escort_pid = pid
				return ""
			if not c.orders.has(key) or not args.get("on") is bool or not c.orders[key] is bool:
				return "No such order"
			c.orders[key] = args.on
			return ""
		"name":
			c.name = _clean(word(args, "text"), c.name)
			return ""
		"wake":
			return SimAnger.wake(self, cid, args.get("practice") is bool and args.practice, word(args, "boss"))
		"sell", "buy", "auto", "keep", "deliver":
			return SimMarket.command(self, cid, what, args)
		"propose", "vote":
			return SimCouncil.command(self, cid, what, args)
	return SimFinance.command(self, cid, what, args)


func _gear(pid: int, id: String) -> String:
	var cid := firm(state, pid)
	var c: Dictionary = state.companies[cid]
	var p: Dictionary = state.players[pid]
	var def: Dictionary = Defs.WEAPONS.get(id, Defs.GUNS.get(id, Defs.ARMOR.get(id, {})))
	if def.is_empty():
		return "Nobody makes that"
	if id in c.owned_gear:
		return "You already own it"
	if not Gear.can_hold(Gear.klass_of(p), id):
		return _not_yours(id)
	if together(state) and Town.only_from(id) != "":
		return Town.ONLY
	if c.relics < def.relic:
		return "It needs %d more boss relic%s" % [def.relic - c.relics, "" if def.relic - c.relics == 1 else "s"]
	var no := SimGrowth._buy(self, cid, def.title, def.cost, def.needs)
	if no != "":
		return no
	c.relics -= def.relic
	c.owned_gear.append(id)
	if p.gun != id:
		_hold_gear(p, id)
	return ""


## 6.1: what somebody of another class is told
static func _not_yours(id: String) -> String:
	var f := Gear.made_for(id)
	return "Only %s can use that" % Gear.a_klass(f)


## Picks something up. Picking up the gun you already hold puts it away. A plain weapon takes the place of an item in hand. c: the player
static func _hold_gear(c: Dictionary, id: String) -> void:
	if Defs.GUNS.has(id):
		c.gun = "" if c.gun == id and c.gun_item == 0 else id
		c.gun_item = 0
	else:
		if Defs.WEAPONS.has(id):
			c.item = 0
		c["weapon" if Defs.WEAPONS.has(id) else "armor"] = id


# ---------------------------------------------------------------- fights and events

func fighter_event(pid: int, event: Dictionary) -> void:
	if state.fighters.has(pid) and not _sane(state.fighters[pid]):
		state.fighters.erase(pid)
	if state.companies.has(firm(state, pid)) and pid > 0:
		if together(state):
			SimSiege.fighter_event(self, pid, event)
		SimAnger.fighter_event(self, pid, event)


func emit_event(e: Dictionary) -> void:
	if e.get("kind", "") == "deed":      # 6.3: only for the book, nobody needs to hear every one
		Smith.deed(self, e)
		return
	_events.append(e)
	SimAnger.saw(self, e)
	SimTown.saw(self, e)
	if together(state):
		SimHunt.saw(self, e)
		Files.saw(self, e)
		SimSiege.saw(self, e)
		Warp.saw(self, e)
		Box.saw(self, e)
		Diary.saw(self, e)
		SimPacks.saw(self, e)


func news(text: String) -> void:
	state.news.append({"t": state.t, "text": text})
	if state.news.size() > 30:
		state.news.pop_front()
	_events.append({"kind": "news", "text": text})


func drain_events() -> Array:
	var out := _events
	_events = []
	return out


# ---------------------------------------------------------------- saving

func to_save() -> Dictionary:
	hid.rng = _rng.state
	hid.tick = _tick
	var s := state
	if together(state):                   # which hand each fighter had up, so a load gives it back (Fighter reads look.hand)
		for pid: int in state.fighters:
			if state.players.has(pid) and state.fighters[pid].get("hand") is String:
				state.players[pid]["hand"] = state.fighters[pid].hand
	if not together(state):               # there the players are the companies: no need to write them twice
		s = state.duplicate()
		s.erase("players")
	return {"version": VERSION, "state": JSON.from_native(s), "hid": JSON.from_native(hid)}


## "" = this save can be played, otherwise the sentence to show.
static func save_ok(d: Variant) -> String:
	if not d is Dictionary or not d.get("version", 0) is float and not d.get("version", 0) is int:
		return "The saved game is damaged. Start a new one"
	if int(d.get("version", 0)) < VERSION:
		return "This game was saved before friends could share one company, and can't be carried over. Start a new one"
	if int(d.version) > VERSION:
		return "This game was saved by a newer version of the game. Update the game to play it"
	return ""


func from_save(d: Dictionary) -> bool:
	if save_ok(d) != "":
		return false
	var s = JSON.to_native(d.get("state")) if d.get("state") is Dictionary and d.state.has("type") else null
	var h = JSON.to_native(d.get("hid")) if d.get("hid") is Dictionary and d.hid.has("type") else null
	if not s is Dictionary or not h is Dictionary or not s.has("companies") or not h.has("led"):
		return false
	state = s
	hid = h
	if together(state) and not state.get("players") is Dictionary:
		return false
	if together(state):
		for pid: int in state.players:        # the host sits down first, the others as they come back
			state.players[pid].on = pid == 1
	else:
		state.mode = "versus"
		state.players = state.companies
	state.fighters = {}
	state.hunt = {}                       # a new pack turns up soon enough
	hid.erase("hunt")
	world = World.new(state.seed)
	_fx = {}
	_events = []
	_rng.state = hid.rng
	_tick = hid.tick
	_foes_tried = false
	foes = null
	_roads = null
	_road_builds = []
	_marked = {}
	_catch_up()
	_index()
	if int(state.get("land", 1)) < World.LAND:
		_new_hills()
	_spent = null
	for cid: int in state.companies:
		_join_fields(cid)
		var wages: float = state.companies[cid].wages
		_refresh(cid)
		state.companies[cid].wages = wages      # worked out from a slightly newer worth than the saved one
	SimRift.rescue(self)
	if together(state):
		Crew.loaded(self)
		Raid.loaded(self)
		SimSiege.loaded(self)
		Warp.loaded(self)
		SimCatchup.loaded(self)
		Files.loaded(self)
	return true


## 6.2: spells belong to a class. What an older save paid for a spell that every class now has or nobody has comes back as cash, once
func _own_spells() -> void:
	const PAID := {"lance": 1200, "blink": 1500, "ward": 2200, "spikes": 2600}
	for c: Dictionary in state.companies.values():
		for id: String in PAID:
			if id in c.get("known_spells", []):
				c.known_spells.erase(id)
				c.cash += PAID[id]
	for p: Variant in state.players.values():
		if p is Dictionary and p.has(Gear.KLASS) and state.companies.has(p.get("cid")):
			Gear.own_spells(p, state.companies[p.cid], String(p[Gear.KLASS]))


## Fills in whatever a save from an older version doesn't have.
func _catch_up() -> void:
	var fresh := {"boss_kind": "warden", "wake_at": float(hid.get("wake_at", 0.0)), "graves": {}, "policy": {}, "wave": {}, "goal": 100000, "rift": {}, "town": {"open": false, "goods": [], "next": 0.0}, "trucks": {}, "crates": [], "raids": [], "hunt": {}, "win": "worth", "regions": {}, "siege": {}}
	state.merge(fresh)
	if together(state) and state.regions.is_empty():
		state.regions = SimSiege.regions()
	if together(state):                   # 5.7: the class is stored. A save from before gets it once, from the pick or else from the kit
		for pid: int in state.players:
			if state.players[pid] is Dictionary and not state.players[pid].has(Gear.KLASS):
				Gear.settle(state.players[pid])
			if state.players[pid] is Dictionary:      # 5.9: old saves have the first moves only
				SimHunt.Specials.settle(state.players[pid])
		_own_spells()
	if together(state):
		if not state.has("guide_done"):       # a save from before the tutorial had an end: a company with a factory or a camp is past it
			var past: bool = not state.siege.is_empty() or state.regions.get(SimSiege.REGION, {}).get("held", "boss") != "boss"
			var made := false
			for b: Dictionary in state.builds.values():
				made = made or b.kind == "factory"
				past = past or b.kind == "camp"
			state.guide_done = past or made
			state.guide_gift = made
		state.merge({"rules": Crew.rules(), "asks": [], "guide_gift": false})
		state.rules.merge(Crew.rules())
	for b: Dictionary in state.builds.values():
		if (b.kind in SimTrucks.PRODUCERS or b.kind == "camp") and not b.has("load"):
			b.load = {}
		if b.kind in ["kitchen", "refinery", "factory"] and not b.has("feed"):
			b.feed = {}
	for g: String in Defs.GOODS:
		if not state.market.has(g):
			state.market[g] = {"price": float(SimMarket.base(g)), "hist": [float(SimMarket.base(g))]}
	for cid: int in state.companies:
		var c: Dictionary = state.companies[cid]
		if not c.has("keep"):
			c.keep = {} if c.ai else Defs.KEEP.duplicate()
		var bosses := int(c.relics)
		if not c.has("bosses"):
			for id: String in c.owned_gear:       # relics already spent also came from a boss
				bosses += int(Defs.WEAPONS.get(id, Defs.ARMOR.get(id, {})).get("relic", 0))
			c.bosses = bosses + (1 if c.hq_level >= 3 else 0)
		var old: bool = not c.has("chapter")
		c.merge(SimGrowth.fields())
		var paid := Smith.unhone(c)           # 6.3: the forge took the place of honing
		if paid > 0 and not c.ai:
			news("The blacksmith now does all weapon work. %s got everything it spent on honing back: %s and the materials" % [c.name, Defs.fmt(paid)])
		var back := Smith.retired(c)          # and lost some of its abilities to the weapons' own ones
		if back > 0 and not c.ai:
			news("Some of the blacksmith's abilities are gone: weapons earn their own now. %s got %s and the materials back" % [c.name, Defs.fmt(back)])
		if together(state):
			for k: String in HELD:
				c.erase(k)
			c.orders.merge(SimSiege.ORDERS)
		else:
			c.merge({"cid": cid, "on": true, "kit": [], "stats": {}})
		if old:
			SimStory.catch_up(state, cid)
		for g: String in Defs.GOODS:
			if not c.auto.has(g):
				c.auto[g] = floori(SimMarket.base(g) * 0.5)
			if not c.ai and Defs.KEEP.has(g) and not c.keep.has(g):
				c.keep[g] = Defs.KEEP[g]
		if not hid.get("growth", {}).has(cid):      # what it already has is no longer a first
			var b := SimGrowth.book(self, cid)
			for x: Dictionary in state.builds.values():
				if x.cid == cid and x.kind not in b.firsts:
					b.firsts.append(x.kind)
	if together(state):                   # 6.3: skills were the company's once. Everybody gets a point for every level back, to spend in their own class's tree
		for p: Variant in state.players.values():
			if p is Dictionary:           # nobody has fewer than one point a level, spent or not
				if not p.get("skills") is Dictionary:
					p.skills = {}
				p.points = maxi(int(p.get("points", 0)), int(state.companies.get(int(p.get("cid", 0)), {}).get("level", 1)) - 1 - SkillTree.spent(p.skills))
