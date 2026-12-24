class_name UiRules
extends RefCounted
## Figures the menus show before you click. They come from the rules' own code, run on the state everybody has,
## so a price here is the price you pay.

var ui: UiRoot
var _copy: Sim
var _checks: GDScript = load("res://sim/checks.gd")
var _has := {}              # functions the rules offer
var _spot_key := ""
var _spot := {}
var _land_key := -1
var _land := {}


func _init(ui_: UiRoot) -> void:
	ui = ui_


## A guest copy of the rules that only does sums.
func sim() -> Sim:
	if _copy == null or _copy.world.seed_value != int(ui.state["seed"]):
		_copy = Sim.new(int(ui.state["seed"]))
	_copy.state = ui.state
	return _copy


## A number from the rules by name, so a menu never breaks when a constant moves.
static func num(script: String, name_: String, other: Variant) -> Variant:
	var s: GDScript = load("res://sim/%s.gd" % script)
	return s.get_script_constant_map().get(name_, other)


func _can(name_: String) -> bool:
	if _has.is_empty():
		_has[""] = true
		for m: Dictionary in _checks.get_script_method_list():
			_has[m["name"]] = true
	return _has.has(name_)


# ---- building and land ----

func cost(kind: String) -> int:
	return int(_checks.call("build_cost", ui.state, ui.cid, kind)) if _can("build_cost") else int(Defs.BUILDS[kind]["cost"])


## The picture of the world while a game runs, or null. It knows how high the ground is.
static func view() -> Node:
	var v: Variant = (load("res://view/world_view.gd") as GDScript).get("now")
	return v if is_instance_valid(v) and v is Node else null


static func ground_y(at: Vector2) -> float:
	var v := view()
	return v.call("ground_y", at) if v != null and v.has_method("ground_y") else 0.0


## The cell a building's top left corner would go to if you clicked now.
func corner(kind: String) -> Vector2i:
	var cam := ui.get_viewport().get_camera_3d()
	if cam == null:
		return Vector2i(-1, -1)
	var m := ui.get_viewport().get_mouse_position()
	var from := cam.project_ray_origin(m)
	var dir := cam.project_ray_normal(m)
	if dir.y > -0.01:
		return Vector2i(-1, -1)
	var at := from + dir * (-from.y / dir.y)
	var p := Vector2(at.x, at.z) / Defs.CELL
	var v := view()
	if v != null and v.has_method("mouse_ground"):      # the ground has hills: only the view can say what the mouse is on
		p = (v.call("mouse_ground", m) as Vector2) / Defs.CELL
	if kind == "claim":
		return Vector2i((p / Defs.CLAIM).floor())
	return Vector2i((p - Vector2(Defs.BUILDS[kind]["size"] - Vector2i.ONE) / 2.0).floor())


## What placing here would mean: {"ok","why","line","good"}. Asked again only when the mouse moves to another cell or something changed.
func spot(kind: String, at: Vector2i) -> Dictionary:
	var key := "%s %s %d %d %d" % [kind, at, ui.state["builds"].size(), ui.state["claims"].size(), int(float(ui.me()["cash"]) / 20.0)]
	if key == _spot_key:
		return _spot
	_spot_key = key
	var w := sim().world
	if kind == "claim":
		var why := Checks.can_claim(ui.state, w, ui.cid, at.x, at.y)
		var price := Checks.claim_cost(ui.state, w, ui.cid, at.x, at.y)
		var p := plot("%d,%d" % [at.x, at.y]) if Checks.claim_ok(at.x, at.y) and at != Defs.PORTAL_CLAIM else {"has": ""}
		_spot = {"ok": why == "", "why": why, "line": "%s%s. Has %s" % ["" if touches(at) else "An outpost for ", Defs.fmt(price), p["has"]] if price >= 0 else "", "good": 0.4 if p["has"] == "no deposits" else 1.0}
	elif _can("spot_info"):
		_spot = _checks.call("spot_info", ui.state, w, ui.cid, kind, at.x, at.y)
	else:
		var no := Checks.can_build(ui.state, w, ui.cid, kind, at.x, at.y)
		_spot = {"ok": no == "", "why": no, "line": "Fits here", "good": 1.0}
	if kind != "claim" and not _spot["ok"] and not _camp_ground(kind, at):
		# someone else's land and land you could simply buy are different problems
		var c := at / Defs.CLAIM
		var price := Checks.claim_cost(ui.state, w, ui.cid, c.x, c.y) if at.x >= 0 and at.y >= 0 else -1
		if price >= 0:
			_spot = _spot.duplicate()
			_spot["why"] = "Not your land yet. Buy this plot first, for %s" % Defs.fmt(price)
			_spot["buy"] = true
	return _spot


## The camp, and what may stand round it, go on ground nobody owns: "buy this plot first" would be the wrong advice there.
func _camp_ground(kind: String, at: Vector2i) -> bool:
	if kind == "camp":
		return true
	var consts := _checks.get_script_constant_map()
	if kind not in consts.get("ON_CAMP", ["mortar"]):
		return false
	var camp := ui.venture.camp()
	if camp.is_empty():
		return kind == "mortar"
	var mid := (Vector2(at) + Vector2(Defs.BUILDS[kind]["size"]) * 0.5) * Defs.CELL
	return mid.distance_to(Sim.build_pos(camp)) <= float(consts.get("CAMP_GROUND", 16.0)) + 8.0


func has_farm() -> bool:
	for b: Dictionary in ui.state["builds"].values():
		if b["kind"] == "farm" and int(b["cid"]) == ui.cid:
			return true
	return false


## The crop on your own field under the mouse, "" if there is none.
func crop_here(cell: Vector2i) -> String:
	for b: Dictionary in ui.state["builds"].values():
		if b["kind"] == "field" and int(b["cid"]) == ui.cid and Rect2i(int(b["x"]), int(b["y"]), 2, 2).has_point(cell):
			return b["next"] if b["next"] != "" else b["make"]
	return ""


## The ground you own: {good: free deposit cells}, "soil": fertile cells left, "plots": how many.
func my_land() -> Dictionary:
	var key: int = hash([ui.state["builds"].size(), ui.state["claims"].size(), ui.cid, ui.state["seed"]])
	if key == _land_key:
		return _land
	_land_key = key
	_land = {"soil": 0, "plots": 0}
	var w := sim().world
	var occ := Checks.occupied(ui.state)
	for c: String in ui.state["claims"]:
		if int(ui.state["claims"][c]) != ui.cid:
			continue
		_land["plots"] += 1
		var p := c.split(",")
		for y in range(int(p[1]) * Defs.CLAIM, (int(p[1]) + 1) * Defs.CLAIM):
			for x in range(int(p[0]) * Defs.CLAIM, (int(p[0]) + 1) * Defs.CLAIM):
				if occ[y * Defs.MAP.x + x] != 0 or w.blocked(x, y) or w.steep(x, y):
					continue
				var g := w.deposit(x, y)
				if g != "" and Checks.ore_left(ui.state, w, x, y) > 0:
					_land[g] = int(_land.get(g, 0)) + 1
				elif w.soil(x, y) >= 0.25:
					_land["soil"] += 1
	return _land


func has_ore() -> bool:
	for g: String in Defs.DEPOSITS:
		if my_land().has(g):
			return true
	return false


## Dollars a minute at today's prices for a plant running this recipe without a break.
func per_minute(good: String) -> float:
	if not Defs.trades(good):
		return 0.0                        # shells, rations and kit are for us, not for the market
	var r: Dictionary = Defs.RECIPES[good]
	var pace: Dictionary = num("sim", "PACE", {})
	return margin(good) * 60.0 / float(r["time"]) * float(pace.get(r["at"], 1.0))


func dig_minute(good: String) -> float:
	return 60.0 / float(num("sim", "DIG", 6.5)) * float(Sim.ORE_SPEED.get(good, 1.0)) * float(ui.state["market"][good]["price"])


func sell_total(good: String, n: int) -> float:
	var p := float(ui.state["market"][good]["price"])
	var k := 1.0 - 1.0 / SimMarket.depth(sim(), good)
	var low := SimMarket.base(good) * 0.15
	var sum := 0.0
	for i in n:
		sum += p
		p = maxf(low, p * k)
	return sum * SimMarket.sell_rate(ui.state, ui.cid)


func buy_total(good: String, n: int) -> float:
	return SimMarket.quote(sim(), good, n)


## The most you can pay for and store right now.
func most_buy(good: String) -> int:
	var lo := 0
	var hi := maxi(0, int(ui.me()["cap"]) - int(ui.me()["stock"].get(good, 0)))
	while lo < hi:
		var m := (lo + hi + 1) / 2
		if buy_total(good, m) <= float(ui.me()["cash"]):
			lo = m
		else:
			hi = m - 1
	return lo


func market_shut() -> bool:
	return ui.state.get("policy", {}).has("holiday")


## Money made by one batch at today's prices, after its ingredients.
func margin(good: String) -> float:
	var r: Dictionary = Defs.RECIPES[good]
	var v := float(ui.state["market"].get(good, {"price": Defs.GOODS[good]["base"]})["price"]) * float(r["n"])
	for g: String in r["in"]:
		v -= float(ui.state["market"].get(g, {"price": Defs.GOODS[g]["base"]})["price"]) * float(r["in"][g])
	return v


# ---- bank ----

func loan_rate(amount: float) -> float:
	return SimFinance.rate(sim(), ui.cid, amount)


func loan_limit() -> float:
	return float(ui.me().get("debt_limit", 0))


## What one payday costs for a debt of this size: [interest, part of the debt].
func payday(owe: float, rate: float) -> Array:
	return [owe * rate, minf(owe, maxf(25.0, owe * 0.05))]


func next_payday() -> float:
	return 60.0 - fposmod(float(ui.state["t"]) + ui.cid * 7.0, 60.0)


func offers() -> Array:
	return ui.me().get("offers", [])


func premium() -> float:
	return SimFinance.premium(sim(), ui.cid)


func next_bid(a: Dictionary) -> int:
	return int(a["bid"]) if int(a["by"]) == 0 else maxi(int(a["bid"]) + 10, roundi(float(a["bid"]) * 1.1 / 10.0) * 10)


func plot(key: String) -> Dictionary:
	var p := key.split(",")
	var w := sim().world
	var s: Dictionary = w.survey(int(p[0]), int(p[1]))
	var has: Array[String] = []
	for g: String in Defs.DEPOSITS:
		if float(s.get(g, 0)) > 0.0:
			has.append(UiSkin.good(g).to_lower())
	return {"owner": int(ui.state["claims"].get(key, 0)), "value": Checks.claim_value(w, int(p[0]), int(p[1])), "has": ", ".join(has) if not has.is_empty() else "no deposits"}


## Your plots.
func my_plots() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c: String in ui.state["claims"]:
		if int(ui.state["claims"][c]) == ui.cid:
			var p := c.split(",")
			out.append(Vector2i(int(p[0]), int(p[1])))
	return out


func touches(c: Vector2i) -> bool:
	return Checks.SIDES.any(func(d: Vector2i) -> bool: return int(ui.state["claims"].get("%d,%d" % [c.x + d.x, c.y + d.y], 0)) == ui.cid)


var _prices_key := -1
var _prices: Array = []


## Cheapest and dearest plot this company could buy now, or [] when none touches its land. Only looks at the plots next door,
## and only when somebody bought or lost one.
func plot_prices() -> Array:
	var key := hash([ui.state["claims"], ui.cid, ui.state["seed"], ui.me().get("skills", {})])
	if key == _prices_key:
		return _prices
	_prices_key = key
	var lo := 0
	var hi := 0
	var looked := {}
	for own in my_plots():
		for d in Checks.SIDES:
			var c := own + d
			if looked.has(c):
				continue
			looked[c] = true
			var n := Checks.claim_cost(ui.state, sim().world, ui.cid, c.x, c.y)
			if n >= 0:
				lo = n if lo == 0 else mini(lo, n)
				hi = maxi(hi, n)
	_prices = [lo, hi] if hi > 0 else []
	return _prices


var _out_key := -1
var _out := {}


## The one plot that may stand away from your land: {"at": the claim or null,"have","need": plots,"times": the usual price,"from": the cheapest you have seen, 0 = none for sale to you yet}.
## {} when these rules have none.
func outpost() -> Dictionary:
	var need := int(num("checks", "OUTPOST_FROM", 0))
	if need == 0:
		return {}
	var key := hash([ui.state["claims"], ui.cid, ui.state["seed"], ui.facts.seen_plots(), ui.facts.nests().size()])
	if key == _out_key:
		return _out
	_out_key = key
	var mine := String(ui.me().get("outpost", ""))
	var have := my_plots().size()
	_out = {"at": null, "have": have, "need": need, "times": float(num("checks", "OUTPOST_COST", 1.0)), "from": 0}
	if mine != "" and int(ui.state["claims"].get(mine, 0)) == ui.cid:
		_out["at"] = Vector2i(int(mine.get_slice(",", 0)), int(mine.get_slice(",", 1)))
	elif have >= need:
		for r: Dictionary in ui.facts.regions():
			if not r["open"] or r["id"] == num("checks", "HOME", "farm"):
				continue
			var q: Rect2i = r["rect"]
			for y in range(q.position.y, q.end.y):
				for x in range(q.position.x, q.end.x):
					if ui.facts.seen((Vector2(x, y) + Vector2(0.5, 0.5)) * Defs.CLAIM * Defs.CELL) and not touches(Vector2i(x, y)):
						var n := Checks.claim_cost(ui.state, sim().world, ui.cid, x, y)
						if n > 0 and (_out["from"] == 0 or n < int(_out["from"])):
							_out["from"] = n
	return _out


## What a free plot means for you: {"ok": you could buy it, "text"}
func land_offer(c: Vector2i) -> Dictionary:
	var price := Checks.claim_cost(ui.state, sim().world, ui.cid, c.x, c.y)
	if price < 0:
		return {"ok": false, "text": Checks.claim_free(ui.state, ui.cid, c.x, c.y)}
	var miss := Checks.afford(ui.state, ui.cid, price)
	return {"ok": miss == "", "text": "%s to buy%s%s" % [Defs.fmt(price), "" if touches(c) else " as an outpost", "" if miss == "" else ". " + miss]}


# ---- shares ----

func shares_total(of: int, n: int, what: String) -> float:
	var p := float(ui.state["companies"][of]["price"])
	if what == "shares_buy":
		return SimFinance.share_cost(sim(), of, n)
	if what == "force":
		return SimFinance.share_cost(sim(), of, n) * 1.6
	var sum := 0.0
	for i in n:
		sum += p
		p /= SimFinance.STEP
	return sum * SimFinance.FEE if what == "short" else sum


func short_gain(h: Dictionary) -> float:
	return maxf(0.0, float(h["n"]) * 2.0 * float(h["at"]) - SimFinance.share_cost(sim(), h["on"], h["n"])) - float(h["n"]) * float(h["at"])


func free_cost() -> float:
	return SimFinance.free_cost(sim(), ui.cid)


# ---- buildings ----

func max_hp(b: Dictionary) -> float:
	return Sim.max_hp(b)


func refund(b: Dictionary) -> float:
	return Sim.invested(b) * 0.4 * float(b["hp"]) / Sim.max_hp(b)


func power(b: Dictionary) -> int:
	return roundi(Sim.power_of(b))


func upgrade(b: Dictionary) -> Dictionary:
	var rare: Dictionary = num("sim", "RARE", {}).get(b["kind"], {})      # late buildings go one step up, and take finds from the Rift
	if int(b["level"]) >= (1 if not rare.is_empty() else 2):
		return {"cost": 0, "text": "Fully upgraded"}
	if b["kind"] in Sim.NO_UPGRADE:
		return {"cost": 0, "text": "Can't be upgraded"}
	var gain: String = {"generator": "+40% power", "warehouse": "Room for 100 more of each good", "tower": "+50% damage, 2 m more range",
		"barracks": "Guards 40% tougher and hired faster", "farm": "Sturdier"}.get(b["kind"], "Works 40% faster")
	return {"cost": Sim.upgrade_cost(b), "needs": rare, "text": "%s, +35%% health%s" % [gain, ", +25% anger" if not ui.together() and float(Defs.BUILDS[b["kind"]]["anger"]) > 0.0 else ""]}


func ore_left(b: Dictionary) -> int:
	var n := 0
	var w := sim().world
	for j in 2:
		for i in 2:
			if w.deposit(int(b["x"]) + i, int(b["y"]) + j) == b["make"]:
				n += Checks.ore_left(ui.state, w, int(b["x"]) + i, int(b["y"]) + j)
	return n


# ---- company ----

func hq_next(level: int) -> Dictionary:
	if level >= Sim.HQ_COST.size():
		return {"cost": 0, "text": "", "relic": false}
	return {"cost": Sim.HQ_COST[level], "relic": level == 2,
		"text": "+150 storage, +%d power, everything 5%% faster" % Sim.HQ_POWER}


## {} when all is quiet, otherwise {"title","detail","mine","left","at": Vector2 or null}
func wave() -> Dictionary:
	var st := ui.state
	var w: Dictionary = st.get("wave", {})
	if w.is_empty():
		return {}
	var list: Array[String] = []
	for k: String in w.get("foes", {}):
		var n := int(w["foes"][k])
		if n > 0:
			list.append("%d %s%s" % [n, foe(k).to_lower(), "" if n == 1 else "s"])
	var mine := int(w["cid"]) == ui.cid
	return {"title": "Attack on you" if mine else "Attack on %s" % UiSkin.co_name(st, w["cid"]), "detail": ", ".join(list), "mine": mine, "left": float(w["at_t"]) - float(st["t"]), "at": Vector2(w["x"], w["y"]) if w.has("x") else null}


static func foe(kind: String) -> String:
	return UiFacts.boss_title(kind)


func boss_awake() -> bool:
	var id := int(ui.state.get("boss", 0))
	return id != 0 and ui.state.get("foes", {}).get(id, {}).get("act", "") != "sleep"      # the Warden asleep in his lair is no fight yet


func wake_cost(boss: String) -> float:
	var v: Variant = ui.facts.ask("anger", "wake_cost", [boss], null)
	if v == null:
		v = ui.facts.ask("anger", "wake_cost", [ui.state, ui.cid, boss], null)
	if v != null:
		return float(v)
	return float(num("anger", "WAKE_COST" if boss == "warden" else "WAKE_FOREMAN", 3000 if boss == "warden" else 8000))


## "" when this company may wake that boss now.
func can_wake(boss: String) -> String:
	var a: GDScript = load("res://sim/anger.gd")
	for m: Dictionary in a.get_script_method_list():
		if m["name"] == "can_wake":
			return a.call("can_wake", ui.state, ui.cid, boss)
	if boss_awake():
		return "%s is already awake" % foe(ui.state.get("boss_kind", "warden"))
	if boss == "foreman" and int(ui.me().get("bosses", 0)) < 1:
		return "Beat the boss before it first"
	var miss := wake_cost(boss) - float(ui.me()["cash"])
	return "You need %s more" % Defs.fmt(ceilf(miss)) if miss > 0.0 else ""
