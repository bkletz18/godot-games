extends SceneTree
## Together: the quiet Lowlands, the lair, the siege camp and its trucks and mortars, the Warden who adapts, losing and winning, the kit.
## godot --headless -s test/sim_siege.gd. The Warden's health is set by hand where a real fight would take too long.

var bad := 0
var lines := {}                       # every line a siege event showed, for the length check at the end
const DT := 1.0 / 30.0


func ok(yes: bool, what: String) -> void:
	if not yes:
		bad += 1
		print("FAILED ", what)


func _init() -> void:
	_goods()
	_lair()
	_old_land()
	_quiet()
	_camp()
	_supply()
	_mortar()
	_adapts()
	_lost()
	_won()
	_kit()
	_revive()
	_save()
	_carry_on()
	_quiet_machines()
	_long()
	_rush()
	_breaker()
	_one_mortar()
	_solo()
	_second()
	_parry()
	_fuzz()
	_texts()
	print("sim_siege: ", "all fine" if bad == 0 else "%d failed" % bad)
	quit(bad)


func _run(sim: Sim, seconds: float) -> Array:
	var seen := []
	for i in int(seconds * 30.0):
		sim.step(DT)
		seen.append_array(sim.drain_events())
	for e: Dictionary in seen:
		if e.get("kind", "") == "siege" and e.get("text") is String:
			lines[e.text] = true
	return seen


## A shared company with two players: [sim, cid, Ann, Bo]
func _fresh(world_seed := 7) -> Array:
	var sim := Sim.new(world_seed)
	sim.set_mode("together")
	Sim.Raid.take(sim)                    # 5.12: the ore depot is theirs already, so camps can be set
	var cid := sim.add_company("Acme", false, "engineer")
	var ann := sim.add_player(cid, "Ann", "engineer")
	var bo := sim.add_player(cid, "Bo", "mage")
	sim.state.companies[cid].cash = 50000.0
	return [sim, cid, ann, bo]


func _stand(sim: Sim, pid: int, at: Vector2, down := false) -> void:
	sim.state.fighters[pid] = {"x": at.x, "y": at.y, "dir": 0.0, "hp": 100.0, "max": 100.0, "sta": 100.0, "mana": 0.0, "flasks": 3, "act": "down" if down else "idle", "act_t": 0.0,
		"down": down, "weapon": "pipe", "armor": "suit", "gun": ""}


func _events(seen: Array, kind: String, what := "") -> Array:
	return seen.filter(func(e: Dictionary) -> bool: return e.kind == kind and (what == "" or e.get("what", "") == what))


## The best spot the rules offer for a building, (-1, -1) when there is none.
func _spot(sim: Sim, cid: int, kind: String) -> Vector2i:
	var best := Vector2i(-1, -1)
	var top := -1.0
	for e: Dictionary in Checks.help_cells(sim.state, sim.world, cid, kind):
		if not e.get("land", false) and e.good > top and sim.can_build(cid, kind, e.x, e.y) == "":
			top = e.good
			best = Vector2i(e.x, e.y)
	return best


func _build(sim: Sim, pid: int, kind: String) -> int:
	var at := _spot(sim, Sim.firm(sim.state, pid), kind)
	if at.x < 0 or sim.command(pid, "build", {"kind": kind, "x": at.x, "y": at.y}) != "":
		return 0
	return sim.build_at(at.x, at.y)


## Ann at the lair, the siege started, the Warden past his first roar. Returns his creature.
func _begin(sim: Sim, ann: int) -> Dictionary:
	_run(sim, 0.2)
	_stand(sim, ann, World.lair("hills") + Vector2(6, 0))
	ok(sim.command(ann, "siege", {"do": "start"}) == "", "the siege starts from the lair: " + sim.command(ann, "siege", {"do": "start"}))
	_run(sim, 2.5)
	return sim.state.foes.get(int(sim.state.siege.get("fid", 0)), {})


func _hit(sim: Sim, fid: int, n: float, pid: int, how: String) -> float:
	var was: float = sim.state.foes[fid].hp
	sim.foes.damage(fid, n, pid, 0.0, how)
	return was - float(sim.state.foes[fid].hp)


func _goods() -> void:
	ok(Defs.GOODS.has("shell") and Defs.GOODS.has("ration") and not Defs.trades("shell") and not Defs.trades("ration"), "shells and rations are goods nobody trades")
	ok(Defs.RECIPES.shell.at == "factory" and Defs.RECIPES.ration.at == "kitchen", "made in the factory and the food plant")
	ok(Gear.KIT.size() == 18, "eighteen kit items")
	for id: String in Gear.KIT:
		var g := Defs.kit_good(id)
		ok(Defs.GOODS.has(g) and Defs.GOODS[g].kind == "kit" and not Defs.trades(g), "kit good " + g)
		ok(Defs.RECIPES.has(g) and Defs.RECIPES[g].at == "factory" and Defs.RECIPES[g]["in"] == Gear.KIT[id]["in"], "its recipe is the combat table's, " + g)
	ok(Defs.BUILDS.has("camp") and Defs.BUILDS.has("mortar"), "camp and mortar can be built")
	# a factory makes shells from what a new shared company is given
	var a := _fresh()
	var sim: Sim = a[0]
	var c: Dictionary = sim.state.companies[a[1]]
	ok(int(c.stock.get("steel", 0)) >= 10 and int(c.stock.get("fuel", 0)) >= 10, "a new venture has steel and fuel for its first shells")
	var bid := _build(sim, a[2], "factory")
	_build(sim, a[2], "generator")
	ok(bid != 0 and sim.command(a[3], "make", {"bid": bid, "good": "shell"}) == "", "anybody sets a factory to shells")
	_run(sim, 30.0)
	ok(int(c.stock.get("shell", 0)) >= 8, "shells in half a minute (%d)" % int(c.stock.get("shell", 0)))
	ok(sim.command(a[2], "make", {"bid": bid, "good": "k_edge"}) == "", "and to a kit item")
	_run(sim, 30.0)
	ok(int(c.stock.get("k_edge", 0)) >= 1, "a first kit item in half a minute (%d)" % int(c.stock.get("k_edge", 0)))
	ok(sim.command(a[2], "sell", {"good": "shell", "n": 1}) != "", "shells can't be sold")
	# versus is as it was: no new factory there starts on shells
	var old := Sim.new(3)
	var cid := old.add_company("Solo", false, "engineer")
	ok(not Defs.for_siege(Checks.first_recipe(old.state, cid, "factory")) and not Defs.for_siege(Checks.first_recipe(old.state, cid, "kitchen")), "plants start on something that sells")
	ok(old.state.regions.is_empty() and old.state.siege.is_empty(), "no regions to take in versus")


func _lair() -> void:
	var lair := World.lair("hills")
	ok(Defs.region_at(Vector2i((lair / Defs.CELL).floor())).id == "hills", "the lair is in the hills")
	for s: int in [1, 2, 3, 5, 7, 8, 12, 33, 900001]:
		var w := World.new(s)
		var lo := INF
		var hi := -INF
		var open := true
		for y in range(int(lair.y / 2.0) - 8, int(lair.y / 2.0) + 8):
			for x in range(int(lair.x / 2.0) - 8, int(lair.x / 2.0) + 8):
				var at := (Vector2(x, y) + Vector2.ONE * 0.5) * Defs.CELL
				if at.distance_to(lair) <= World.LAIR_R:
					open = open and not w.blocked(x, y) and not w.steep(x, y) and w.deposit(x, y) == "" and w.soil(x, y) == 0.0
					lo = minf(lo, w.height(at))
					hi = maxf(hi, w.height(at))
		ok(open, "the arena is open ground, seed %d" % s)
		ok(hi - lo < 0.02, "and flat (%.2f), seed %d" % [hi - lo, s])
		ok(w.nests.all(func(n: Dictionary) -> bool: return n.at.distance_to(lair) > 20.0), "no nest at the lair, seed %d" % s)
		ok(w.caches.all(func(c: Dictionary) -> bool: return c.at.distance_to(lair) > World.LAIR_R), "no crate in it, seed %d" % s)
		ok(w.nests.size() >= 6, "the hills still have their nests (%d), seed %d" % [w.nests.size(), s])
		_ways(w, s)
		# on foot and by truck from the first headquarters
		var sim := Sim.new(s)
		sim.set_mode("together")
		var cid := sim.add_company("Acme", false, "engineer")
		var roads := SimTrucks._roads(sim)
		var from := Vector2i((sim.hq_pos(cid) / Defs.CELL).floor()) + Vector2i(0, 3)
		ok(not roads.get_id_path(from, Vector2i((lair / Defs.CELL).floor())).is_empty(), "a truck can drive from headquarters to the lair, seed %d" % s)
		var c := World.lair_claim("hills")
		ok(Checks.claim_free(sim.state, cid, c.x, c.y) == "Nobody can own the Warden's lair", "nobody buys the lair")
		ok(sim.spot_ok(cid, "tower", int(lair.x / 2.0), int(lair.y / 2.0)) != "", "nothing is built in it")
	ok(World.new(4)._block == World.new(4)._block and World.new(4).height(lair) == World.new(4).height(lair), "the same seed gives the same lair")


## The land has to read at a glance: every way up is broad, and nothing you have to reach in the siege needs a detour.
func _ways(w: World, s: int) -> void:
	var g := AStarGrid2D.new()
	g.region = Rect2i(96, 0, 96, 72)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	for y in 72:
		for x in range(96, 192):
			g.set_point_solid(Vector2i(x, y), w.blocked(x, y))
	var lair := World.lair("hills")
	var mid := Vector2i((lair / Defs.CELL).floor())
	var far := func(to: Vector2i) -> float:
		var path := g.get_id_path(mid, to)
		var long := 0.0 if not path.is_empty() else INF
		for i in range(1, path.size()):
			long += Vector2(path[i] - path[i - 1]).length() * Defs.CELL
		return long
	for at in World.anchor_spots():
		var walk: float = far.call(Vector2i((at / Defs.CELL).floor()))
		ok(walk < at.distance_to(lair) * 1.15, "an anchor is a straight walk from the arena (%.0f m for %.0f), seed %d" % [walk, at.distance_to(lair), s])
		ok(w.height(at) > w.height(lair) + 2.0, "and stands a level up, seed %d" % s)
		var side := lair.direction_to(at).orthogonal()
		var clear := true
		for m in range(15, 31):
			for o in range(-5, 6):
				var c := Vector2i(((lair + lair.direction_to(at).snapped(Vector2.ONE) * m + side * o) / Defs.CELL).floor())
				clear = clear and not w.blocked(c.x, c.y)
		ok(clear, "ten metres wide all the way, seed %d" % s)
	for m in w._hills.passes:
		ok(far.call(Vector2i(97, m)) < 190.0, "from every pass it is a short way to the lair, seed %d" % s)
	ok(w._hills.carved == 0, "no path had to be hacked through the rock, seed %d" % s)


## A save from before the hills had three levels: what stood there is paid back, the Lowlands are untouched.
func _old_land() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var spot := World.anchor_spots()[0] / Defs.CELL
	var bid := sim._place(cid, "camp", int(spot.x), int(spot.y), false)
	sim.state.builds[bid].store = {"shell": 7}
	sim._index()
	var low := 0
	for b: Dictionary in sim.state.builds.values():
		low += 1 if b.x < 96 else 0
	var c: Dictionary = sim.state.companies[cid]
	var had: float = c.cash
	var shells := int(c.stock.get("shell", 0))
	sim.state.erase("land")
	var other := Sim.new(1)
	ok(other.from_save(JSON.parse_string(JSON.stringify(sim.to_save()))), "a save from the old land opens")
	var o: Dictionary = other.state.companies[cid]
	ok(not other.state.builds.has(bid) and other.state.builds.size() == low, "what stood in the hills is gone, the rest stands")
	ok(is_equal_approx(o.cash, had + Defs.BUILDS.camp.cost) and int(o.stock.get("shell", 0)) == shells + 7, "and is paid back with its goods")
	ok(other.state.land == World.LAND and other.state.nests.size() == other.world.nests.size(), "the nests are those of the new land")
	var third := Sim.new(1)
	ok(third.from_save(JSON.parse_string(JSON.stringify(other.to_save()))) and third.state.companies[cid].cash == o.cash, "and only once")


## Ten minutes in a shared company: no anger, no waves, no woken boss; the Warden asleep. And the things of versus are refused.
func _quiet() -> void:
	var a := _fresh(11)
	var sim: Sim = a[0]
	var cid: int = a[1]
	_stand(sim, a[2], sim.hq_pos(cid) + Vector2(0, 5))
	for kind: String in ["farm", "generator", "refinery", "factory", "armory"]:
		ok(_build(sim, a[2], kind) != 0, "open from the start: " + kind)
	var most := 0.0
	var waves := 0
	var woke := 0
	for i in 20:
		for e: Dictionary in _run(sim, 30.0):
			waves += 1 if e.kind == "wave" else 0
			woke += 1 if e.kind == "boss" else 0
			ok(e.kind != "chapter", "no chapters")
		most = maxf(most, sim.state.anger)
		_stand(sim, a[2], sim.hq_pos(cid) + Vector2(0, 5))
	ok(most == 0.0, "anger stays at 0 (%.1f)" % most)
	ok(waves == 0 and sim.state.wave.is_empty(), "no waves on the Lowlands (%d)" % waves)
	ok(woke == 0 and sim.state.boss == 0, "nothing wakes by itself")
	ok(sim.state.companies.size() == 1 and sim.state.auctions.is_empty() and sim.state.vote.is_empty(), "no rivals, auctions or votes")
	var w = sim.state.foes.get(int(sim.state.regions.hills.fid))
	ok(w != null and w.kind == "warden" and w.act == "sleep" and Vector2(w.x, w.y).distance_to(World.lair("hills")) < 0.1 and w.hp == w.max, "the Warden sleeps in his lair")
	ok(sim.state.regions.farm.held == "ours" and sim.state.regions.hills.held == "boss" and sim.state.siege.is_empty(), "the regions")
	for what: String in ["shares_buy", "shares_sell", "short", "lend", "propose", "vote", "raid", "bid", "wake"]:
		ok(sim.command(a[2], what, {"of": cid, "on": cid, "n": 1, "effect": "holiday", "boss": "warden"}) == "Not in this venture", what + " is not for a shared company")
	ok(sim.command(a[2], "loan", {"amount": 500}) == "", "the bank still lends")
	ok(sim.command(a[2], "buy", {"good": "fuel", "n": 5}) == "", "the market still sells")
	sim.state.companies[cid].trucks = 2
	ok(sim.command(a[2], "trucks", {"do": "upgrade"}) == "", "better trucks need no chapter")
	# versus still gets angry
	var old := Sim.new(11)
	var me := old.add_company("Solo", false, "engineer")
	old.state.companies[me].cash = 50000.0
	for kind: String in ["drill", "generator", "refinery"]:
		var at := Vector2i(-1, -1)
		for e: Dictionary in Checks.help_cells(old.state, old.world, me, kind):
			if not e.get("land", false) and old.can_build(me, kind, e.x, e.y) == "":
				at = Vector2i(e.x, e.y)
				break
		old.command(me, "build", {"kind": kind, "x": at.x, "y": at.y})
	_run(old, 240.0)
	ok(old.state.anger > 0.0, "versus: the land still gets angry (%.1f)" % old.state.anger)
	ok(old.command(me, "build", {"kind": "camp", "x": 200, "y": 30}) != "" and old.command(me, "siege", {"do": "start"}) != "" and old.command(me, "kit_take", {"id": "edge"}) != "", "versus: no camp, siege or kit")


func _camp() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var lair := World.lair("hills")
	var cells := Checks.help_cells(sim.state, sim.world, cid, "camp")
	ok(cells.size() > 50, "plenty of room for a camp (%d spots)" % cells.size())
	var good := true
	for e: Dictionary in cells:
		var d := (Vector2(e.x + 1, e.y + 1) * Defs.CELL).distance_to(lair)
		good = good and d >= Checks.CAMP_NEAR and d <= Checks.CAMP_FAR and sim.claim_owner(e.x / 8, e.y / 8) == 0
	ok(good, "all of it 22 to 60 m from the lair, on ground nobody owns")
	var near := Vector2i((lair / Defs.CELL).floor()) + Vector2i(8, 0)
	ok(sim.spot_ok(cid, "camp", near.x, near.y).begins_with("Too close"), "not closer than 22 m: " + sim.spot_ok(cid, "camp", near.x, near.y))
	ok(sim.spot_ok(cid, "camp", 20, 30) != "", "not in the Lowlands: " + sim.spot_ok(cid, "camp", 20, 30))
	var gun_at := Checks.help_cells(sim.state, sim.world, cid, "mortar").filter(func(e: Dictionary) -> bool: return not e.get("land", false))
	ok(not gun_at.is_empty() and sim.spot_ok(cid, "mortar", gun_at[0].x, gun_at[0].y) == "", "5.12: a mortar stands on the depot's ground before there is a camp")
	var off_it := Vector2i((lair / Defs.CELL).floor())
	var said := {}
	for x in range(off_it.x - 28, off_it.x + 28):
		for y in range(off_it.y - 28, off_it.y + 28):
			if (Vector2(x + 1, y + 1) * Defs.CELL).distance_to(Sim.Raid.middle(sim.state)) > Sim.Raid.GROUND + 0.1:
				said[sim.spot_ok(cid, "mortar", x, y)] = true
	ok(not said.has("") and said.keys().any(func(t: String) -> bool: return t.begins_with("Mortars stand")), "and nowhere else in the hills without a camp")
	var cash: float = sim.state.companies[cid].cash
	var camp := _build(sim, a[2], "camp")
	ok(camp != 0 and cash - sim.state.companies[cid].cash == 300.0, "the camp stands, for $300")
	ok(sim.state.builds[camp].store == {"shell": SimSiege.CAMP_SHELLS, "ration": SimSiege.CAMP_RATIONS} and SimSiege.CAMP_RATIONS >= 2 * SimSiege.WAKE_COST, "the first camp arrives with a few shells, and rations for getting up twice: %s" % sim.state.builds[camp].store)
	ok(sim.spot_ok(cid, "camp", cells[-1].x, cells[-1].y) == "One siege camp at a time", "one at a time")
	var at := Sim.build_pos(sim.state.builds[camp])
	for kind: String in ["mortar", "tower", "barracks"]:
		var bid := _build(sim, a[3], kind)
		ok(bid != 0 and Sim.build_pos(sim.state.builds[bid]).distance_to(at) <= Checks.CAMP_GROUND + 0.01, kind + " on the camp's ground")
	var fence: String = sim.command(a[2], "build", {"kind": "fence", "cells": [Vector2i((at / Defs.CELL).floor()) + Vector2i(0, 4), Vector2i((at / Defs.CELL).floor()) + Vector2i(-4, 1), Vector2i((at / Defs.CELL).floor()) + Vector2i(3, -3)]})
	ok(fence == "", "a fence there too: " + fence)
	var far := Vector2i((at / Defs.CELL).floor()) + Vector2i(11, 0)
	ok(sim.spot_ok(cid, "tower", far.x, far.y) in ["You don't own this land", "That is the Warden's lair"], "but not further out: " + sim.spot_ok(cid, "tower", far.x, far.y))
	ok(sim.spot_ok(cid, "factory", cells[3].x, cells[3].y) != "", "and no factory on it")
	# knocking the camp down takes what stood on its ground along
	var n: int = sim.state.builds.size()
	ok(sim.command(a[2], "demolish", {"bid": camp}) == "" and sim.state.builds.size() <= n - 4, "the camp goes with what stood round it")


## Trucks carry shells, rations and kit from headquarters to the camp.
func _supply() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var c: Dictionary = sim.state.companies[cid]
	c.stock.merge({"shell": 70, "ration": 25, "k_fuse": 2}, true)
	var camp := _build(sim, a[2], "camp")
	sim.command(a[2], "orders", {"key": "supply", "on": false})
	_run(sim, 20.0)
	ok(int(c.stock.shell) == 70, "supply off: the shells stay")
	ok(sim.command(a[2], "orders", {"key": "supply", "on": true}) == "", "supply on")
	var seen := []
	for i in 12:
		seen.append_array(_run(sim, 20.0))
		if int(sim.state.builds[camp].store.get("shell", 0)) >= SimSiege.STORE_CAP:
			break
	var store: Dictionary = sim.state.builds[camp].store
	print("camp after %d s: %s, trucks %d" % [roundi(sim.state.t), store, sim.state.trucks.size()])
	ok(int(store.get("shell", 0)) > 0 and int(store.get("shell", 0)) <= SimSiege.STORE_CAP, "shells reach the camp, 40 at most (%d)" % int(store.get("shell", 0)))
	ok(int(store.get("ration", 0)) > 0 and int(store.get("k_fuse", 0)) == 2, "rations and kit too")
	ok(int(store.get("shell", 0)) + int(c.stock.get("shell", 0)) + _on_road(sim, "shell") == 70 + SimSiege.CAMP_SHELLS, "none are lost on the way")
	ok(sim.command(a[2], "demolish", {"bid": camp}) == "", "the camp is taken down")
	var second := _build(sim, a[2], "camp")
	ok(second != 0 and int(sim.state.builds[second].store.get("shell", 0)) == 0, "only the first camp comes with shells")
	ok(not _events(seen, "truck", "supply").is_empty(), "the camp says when a load arrives")


func _on_road(sim: Sim, good: String) -> int:
	var n := 0
	for tr: Dictionary in sim.state.trucks.values():
		n += int(tr.load.get(good, 0))
	return n


## A supplied mortar shells the Warden: blast damage, counted for whoever built it.
func _mortar() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var camp := _build(sim, a[2], "camp")
	var mortar := _build(sim, a[3], "mortar")
	sim.state.builds[camp].store.shell = 12
	sim.state.companies[cid].orders.supply = false
	var seen := _run(sim, 12.0)
	ok(_events(seen, "shell").is_empty() and int(sim.state.builds[camp].store.shell) == 12, "no shell is wasted on a sleeping Warden")
	var f := _begin(sim, a[2])
	seen = _run(sim, 14.0)
	var fired := _events(seen, "shell")
	ok(fired.size() >= 2 and fired[0].has("from") and fired[0].has("to") and float(fired[0].t) >= 1.0, "the mortar fires every 4 seconds (%d shells)" % fired.size())
	ok(int(sim.state.builds[camp].store.shell) <= 12 - fired.size() and int(sim.state.builds[camp].store.shell) >= 12 - fired.size() - 1, "one shell of the camp's each")
	var blasts := _events(seen, "foe_hit").filter(func(e: Dictionary) -> bool: return e.get("shell", false) and e.how == "blast" and e.fid == sim.state.siege.fid)
	ok(not blasts.is_empty(), "its shells hurt the Warden as blasts (%d)" % blasts.size())
	ok(float(sim.state.siege.dealt.get("blast", 0.0)) > 0.0 and f.hp < f.max, "and are counted for his hardening")
	var st: Dictionary = sim.state.siege.stats
	ok(st.has(a[2]) and st.has(a[3]) and st[a[3]].shells > 0.0 and is_equal_approx(st[a[2]].shells, st[a[3]].shells), "camp builder and mortar builder share the shells (%.1f each)" % st[a[3]].shells)
	ok(st[a[2]].built == 1.0 and st[a[3]].built == 1.0, "what each built is counted")
	sim.state.builds[camp].store.shell = 0
	_run(sim, 5.0)
	ok(sim.state.builds[mortar].short == "Needs shells", "without shells it says so")


## He hardens against what hurt him most, announces it, never twice the same; the anchors.
func _adapts() -> void:
	ok(SimSiege.pick({"gun": 5.0, "blade": 9.0}, "") == "blade" and SimSiege.pick({"gun": 5.0, "blade": 9.0}, "blade") == "gun" and SimSiege.pick({}, "") == "", "the top family, and another one the second time when the team used one")
	ok(SimSiege.pick({"blade": 9.0}, "blade") == "blade" and SimSiege.pick({}, "blade") == "blade" and SimSiege.pick({"blade": 90.0, "gun": 5.0}, "blade") == "blade", "nothing else used, or hardly: he keeps what he resists")
	ok(SimSiege.pick({"gun": 5.0}, "blade") == "gun" and SimSiege.pick({"blade": 60.0, "gun": 20.0, "blast": 30.0}, "blade") == "blast", "he moves to what the team switched to")
	var a := _fresh()
	var sim: Sim = a[0]
	var ann: int = a[2]
	var f := _begin(sim, ann)
	var fid: int = sim.state.siege.fid
	var g: Dictionary = sim.state.siege
	ok(g.phase == "fight" and g.stage == 0 and g.hard == "" and sim.state.boss == fid, "stage 0: as he is")
	var plain := _hit(sim, fid, 20.0, ann, "gun")
	ok(is_equal_approx(plain, 20.0), "nothing is hardened yet (%.1f)" % plain)
	for i in 6:
		_hit(sim, fid, 40.0, ann, "gun")
	_hit(sim, fid, 40.0, ann, "melee")
	_hit(sim, fid, 30.0, ann, "spell")
	_hit(sim, fid, 30.0, 0, "tower")
	ok(g.dealt.gun > g.dealt.blade and g.dealt.blade > g.dealt.spell and not g.dealt.has("tower"), "damage is counted by family")
	f.hp = f.max * 0.66 + 20.0
	_hit(sim, fid, 40.0, ann, "gun")
	var seen := _run(sim, 0.2)
	var warn := _events(seen, "siege", "harden")
	ok(warn.size() == 1 and warn[0].family == "gun" and warn[0].text == "He's hardening against bullets" and warn[0].stage == 1, "at 66% he says what he hardens against")
	ok(g.warn.get("family", "") == "gun" and g.hard == "" and g.stage == 0, "four seconds ahead")
	seen = _run(sim, 4.2)
	ok(_events(seen, "siege", "stage").size() == 1 and g.hard == "gun" and g.stage == 1 and g.warn.is_empty() and g.dealt.is_empty(), "then it takes hold and the count starts again")
	_run(sim, 2.0)
	f.hp = f.max * 0.6
	_run(sim, 0.1)
	var gun := _hit(sim, fid, 20.0, ann, "gun")
	var blade := _hit(sim, fid, 20.0, ann, "melee")
	ok(blade > 0.0 and absf(gun / maxf(blade, 0.001) - SimSiege.HARD) < 0.01, "bullets do a quarter now, blades all (%.1f against %.1f)" % [gun, blade])
	# still mostly bullets in stage 1: he can't pick them again
	for i in 5:
		_hit(sim, fid, 40.0, ann, "gun")
	_hit(sim, fid, 30.0, ann, "heavy")
	f.hp = f.max * 0.33 + 20.0
	_hit(sim, fid, 40.0, ann, "melee")
	seen = _run(sim, 0.2)
	warn = _events(seen, "siege", "harden")
	ok(warn.size() == 1 and warn[0].family == "blade" and warn[0].stage == 2, "at 33%% the second most, never the same twice (%s)" % str(warn.map(func(e: Dictionary) -> String: return e.family)))
	seen = _run(sim, 4.2)
	ok(g.hard == "blade" and g.stage == 2, "stage 2")
	ok(g.anchors.size() == 3 and _events(seen, "siege", "anchor").size() == 3, "three anchors rise")
	var lair := World.lair("hills")
	var apart := INF
	for x: Dictionary in g.anchors:
		var at := Vector2(x.x, x.y)
		ok(at.distance_to(lair) >= SimSiege.ANCHOR_NEAR - 0.01 and at.distance_to(lair) <= SimSiege.ANCHOR_FAR + 0.01 and not sim.world.blocked(int(x.x / 2.0), int(x.y / 2.0)), "an anchor 25 to 35 m out on open ground (%.1f)" % at.distance_to(lair))
		for o: Dictionary in g.anchors:
			if o.id != x.id:
				apart = minf(apart, at.distance_to(Vector2(o.x, o.y)))
	ok(apart > 20.0, "well apart (%.1f m)" % apart)
	f.hp = f.max * 0.2
	_run(sim, 3.0)
	ok(f.hp > f.max * 0.21, "he regrows while they stand (%.3f)" % (f.hp / f.max))
	# struck like nests: a blow on the nest that stands for an anchor
	var first: Dictionary = g.anchors[0]
	sim.hurt_anchor(int(first.id), 100.0, ann, "melee")
	ok(is_equal_approx(first.hp, SimSiege.ANCHOR_HP - 100.0), "anchors can be struck")
	for x: Dictionary in g.anchors.duplicate():
		sim.hurt_anchor(int(x.id), 1000.0, ann, "heavy")
	seen = _run(sim, 0.5)
	var broke := _events(seen, "siege", "anchor").filter(func(e: Dictionary) -> bool: return not e.up)
	ok(g.anchors.is_empty() and broke.size() == 3 and broke[-1].left == 0, "all three broken")
	f.hp = f.max * 0.2
	_run(sim, 2.0)
	ok(f.hp <= f.max * 0.2 + 0.01, "he regrows no more")
	ok(g.stats[ann].dmg > 400.0, "Ann's damage is in the tally (%.0f)" % g.stats[ann].dmg)
	sim.fighter_event(ann, {"kind": "parry", "fid": fid})
	ok(g.stats[ann].parries == 1.0, "and her parry")
	# packs: one within the first minute and a half, bigger later
	var b := _fresh()
	var two: Sim = b[0]
	_stand(two, b[2], lair + Vector2(6, 0))
	var two_camp := _build(two, b[2], "camp")      # round 5: a pack comes for the camp or the trucks, never for the fighters
	ok(two_camp != 0, "a camp for the packs to come for")
	_begin(two, b[2])
	seen = []
	var on_her := 0
	for i in 100:
		seen.append_array(_run(two, 1.0))
		_stand(two, b[2], lair + Vector2(6, 0))
		two.state.foes[two.state.siege.fid].hp = two.state.foes[two.state.siege.fid].max
		if two.state.builds.has(two_camp):
			two.state.builds[two_camp].hp = 1.0e6      # the camp stands: this is about who the pack goes for
		for pf: int in two.hid.siege.pack:
			if two.state.foes.has(pf) and two.state.foes[pf].act != "dead":
				ok(two.state.foes[pf].get("pack", false), "a pack creature is marked") if on_her == 0 else null
				on_her += 1 if two.foes._mind(pf, two.state.foes[pf]).what == "fighter" else 0
	var packs := _events(seen, "siege", "pack")
	ok(packs.size() >= 1 and packs.size() <= 3, "a pack about once a minute (%d in 100 s)" % packs.size())
	ok(packs.all(func(e: Dictionary) -> bool: return e.to in ["camp", "road"]), "they come for the camp or the trucks")
	ok(on_her == 0, "and leave the fighter at the Warden alone (%d)" % on_her)
	var none := _fresh()
	_begin(none[0], none[2])
	none[0].hid.siege.pack_at = 0.0
	ok(_events(_run(none[0], 3.0), "siege", "pack").is_empty(), "no camp and no trucks: no pack")
	ok(SimSiege.PACK_POWER[2] > SimSiege.PACK_POWER[0], "stronger the deeper the siege")


## Giving up: he takes ground, 120 seconds to regroup, and is weaker next time.
func _lost() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var ann: int = a[2]
	var lair := World.lair("hills")
	var camp := _build(sim, ann, "camp")
	var tower := _build(sim, a[3], "tower")
	var lc := World.lair_claim("hills")
	sim._take_claim(cid, lc.x - 2, lc.y, 0)        # a plot in the hills, near him
	sim._take_claim(cid, lc.x - 4, lc.y, 0)        # and one further off
	for id: int in sim.state.nests:
		sim.state.nests[id].hp = 0.0               # burned out earlier
		sim.state.nests[id].again = 1.0e9
	var f := _begin(sim, ann)
	var fid: int = sim.state.siege.fid
	_hit(sim, fid, 300.0, ann, "melee")
	_stand(sim, ann, sim.hq_pos(cid) + Vector2(0, 5))      # she walks away
	var seen := _run(sim, 15.0)
	ok(sim.state.siege.phase == "fight" and sim.state.siege.empty > 10.0, "15 seconds away: still on")
	seen = _run(sim, 6.0)
	var lost := _events(seen, "siege", "lost")
	var g: Dictionary = sim.state.siege
	ok(lost.size() == 1 and g.phase == "lost" and is_equal_approx(g.until, sim.state.t + SimSiege.REGROUP) or lost.size() == 1 and absf(g.until - sim.state.t - SimSiege.REGROUP) < 6.1, "nobody near for 20 s: lost, regroup for 120")
	ok(lost.size() == 1 and lost[0].stats.has(ann) and lost[0].stats[ann].dmg >= 300.0, "the end card gets the tally")
	ok(not sim.state.builds.has(camp) and not sim.state.builds.has(tower), "the camp and what stood round it are wrecked")
	ok(sim.claim_owner(lc.x - 2, lc.y) == 0 and sim.claim_owner(lc.x - 4, lc.y) == cid, "the plot nearest the lair is lost, the other stays")
	ok(sim.state.regions.hills.fails == 1 and is_equal_approx(g.weak, 0.08), "one failure: 8% weaker")
	var live := 0
	for n: Dictionary in sim.state.nests.values():
		live += 1 if n.hp > 0.0 else 0
	ok(live == sim.state.nests.size(), "the nests of the hills are back")
	ok(sim.state.boss == 0 and sim.state.builds.has(sim.hq_bid(cid)), "nothing else is lost")
	var w = null
	for i in 80:                              # he walks home and heals
		_run(sim, 1.0)
		w = sim.state.foes.get(int(sim.state.regions.hills.fid))
		if w != null and w.act == "sleep":
			break
	ok(w != null and w.act == "sleep" and w.hp == w.max and Vector2(w.x, w.y).distance_to(lair) < 2.0, "he sleeps again, whole, in his lair")
	_stand(sim, ann, lair + Vector2(6, 0))
	ok(sim.command(ann, "siege", {"do": "start"}).begins_with("Regroup first"), "no new siege while regrouping: " + sim.command(ann, "siege", {"do": "start"}))
	sim.foes.damage(int(sim.state.regions.hills.fid), 50.0, ann, 0.0, "melee")
	_run(sim, 0.2)
	ok(sim.state.siege.phase == "lost", "nor by hitting him")
	_stand(sim, ann, sim.hq_pos(cid) + Vector2(0, 5))
	_run(sim, maxf(0.0, sim.state.siege.until - sim.state.t) + 0.3)
	_stand(sim, ann, lair + Vector2(6, 0))
	ok(sim.state.siege.is_empty() and sim.command(ann, "siege", {"do": "start"}) == "", "after 120 seconds it can be tried again")
	_run(sim, 2.5)
	fid = sim.state.siege.fid
	var took := _hit(sim, fid, 46.0, ann, "melee")
	var whole: float = Attacks.FOES.warden.hp * sim.boss_hp * SimSiege.LONG
	ok(absf(took - 50.0) < 0.1 or absf(sim.state.foes[fid].max - whole * 0.92) < 1.0, "and he is 8%% weaker: 46 does 50, or he has 8%% less health (%.1f, %.0f of %.0f)" % [took, sim.state.foes[fid].max, whole])
	ok(sim.command(a[3], "siege", {"do": "retreat"}) == "" and sim.state.siege.phase == "lost" and sim.state.regions.hills.fails == 2, "anybody may call the retreat")
	sim.state.regions.hills.fails = 7
	ok(is_equal_approx(SimSiege.weak(sim.state), 0.24), "never more than 24% weaker")
	# the first blow on the sleeper starts it too
	var b := _fresh()
	var two: Sim = b[0]
	_run(two, 0.2)
	_stand(two, b[2], lair + Vector2(3, 0))
	two.foes.damage(int(two.state.regions.hills.fid), 30.0, b[2], 0.0, "melee")
	ok(SimSiege.on(two.state), "the first blow on the sleeping Warden starts the siege")
	ok(SimHunt.can_call(two.state, b[1]) != "" and SimRift.can_enter(two.state, b[2]) != "", "hunts and the Rift are closed meanwhile")
	var far := _fresh()
	_run(far[0], 0.2)
	_stand(far[0], far[2], lair + Vector2(40, 0))
	ok(far[0].command(far[2], "siege", {"do": "start"}).begins_with("Go to the lair"), "not from 40 m away")


func _won() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var ann: int = a[2]
	var f := _begin(sim, ann)
	var fid: int = sim.state.siege.fid
	_hit(sim, fid, 200.0, ann, "melee")
	_hit(sim, fid, 100.0, a[3], "gun")
	var relics: int = sim.state.companies[cid].relics
	var cash: float = sim.state.companies[cid].cash
	f.hp = 10.0
	f.phase = 3
	_hit(sim, fid, 50.0, ann, "melee")
	var seen := _run(sim, 0.3)
	var won := _events(seen, "siege", "won")
	ok(won.size() == 1 and won[0].stats.has(ann) and won[0].stats.has(a[3]) and won[0].stats[ann].dmg > won[0].stats[a[3]].dmg, "won, with what each did")
	ok(sim.state.regions.hills.held == "ours" and sim.state.siege.is_empty() and sim.state.boss == 0, "the hills are ours")
	ok(sim.state.companies[cid].relics == relics + 1 and sim.state.companies[cid].cash > cash, "hoard and relic as before")
	ok(sim.state.siege_last.what == "won" and sim.state.players[ann].stats.dmg > 0.0, "the tally stays to be read")
	var dead := true
	for n: Dictionary in sim.state.nests.values():
		dead = dead and (n.hp <= 0.0 or n.x < 192.0)
	_run(sim, 30.0)
	for n: Dictionary in sim.state.nests.values():
		dead = dead and (n.hp <= 0.0 or n.x < 192.0)
	ok(dead, "the nests of the hills are dead for good")
	ok(not sim.state.foes.values().any(func(o: Dictionary) -> bool: return o.kind == "warden" and o.act != "dead"), "he does not come back")
	_stand(sim, ann, World.lair("hills") + Vector2(6, 0))
	ok(sim.command(ann, "siege", {"do": "start"}) == "The Iron Hills are yours already", "nothing left to besiege")
	ok(_spot(sim, cid, "camp").x < 0, "and no more camps")
	ok(sim.state.companies[cid].cash > 0.0 and sim.state.t > 0.0, "the game goes on")


func _kit() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var ann: int = a[2]
	var c: Dictionary = sim.state.companies[cid]
	var p: Dictionary = sim.state.players[ann]
	c.stock.merge({"k_edge": 3, "k_fuse": 2, "k_sight": 2, "k_drum": 1}, true)
	_stand(sim, ann, sim.hq_pos(cid) + Vector2(40, 0))
	ok(sim.command(ann, "kit_take", {"id": "edge"}).find("handed out") >= 0, "not away from headquarters")
	_stand(sim, ann, sim.hq_pos(cid) + Vector2(0, 5))
	ok(sim.command(ann, "kit_take", {"id": "nonsense"}) != "", "only what exists")
	ok(sim.command(ann, "kit_take", {"id": "edge"}) == "" and sim.command(ann, "kit_take", {"id": "edge"}) == "", "two of a kind")
	ok(sim.command(ann, "kit_take", {"id": "edge"}).begins_with("Two of a kind") and int(c.stock.k_edge) == 1, "never three")
	ok(sim.command(ann, "kit_take", {"id": "plate"}).begins_with("There is none"), "none in storage")
	for id: String in ["fuse", "fuse", "sight", "sight"]:
		ok(sim.command(ann, "kit_take", {"id": id}) == "", "takes " + id)
	ok(p.kit == ["edge", "edge", "fuse", "fuse", "sight", "sight"], "six slots, in order")
	ok(sim.command(ann, "kit_take", {"id": "drum"}).begins_with("Your kit is full"), "never seven")
	ok(sim.state.players[a[3]].kit.is_empty(), "what one player carries is theirs")
	ok(sim.command(ann, "kit_drop", {"slot": 9}) != "" and sim.command(ann, "kit_drop", {"slot": -1}) != "", "no such slot")
	ok(sim.command(ann, "kit_drop", {"slot": 0}) == "" and p.kit.size() == 5 and int(c.stock.k_edge) == 2, "a dropped item goes back to storage")
	ok(Gear.klass(p.kit).n.get("blade", 0) == 1, "and the class follows")
	# at the camp: from the camp's own store
	var camp := _build(sim, ann, "camp")
	var store: Dictionary = sim.state.builds[camp].store
	store.k_drum = 1
	_stand(sim, ann, Sim.build_pos(sim.state.builds[camp]) + Vector2(3, 0))
	ok(sim.command(ann, "kit_take", {"id": "edge"}).begins_with("The camp has none"), "the camp hands out what the trucks brought")
	ok(sim.command(ann, "kit_take", {"id": "drum"}) == "" and int(store.k_drum) == 0 and p.kit.size() == 6, "a swap at the camp")
	ok(sim.command(ann, "kit_drop", {"slot": 1}) == "" and int(store.get("k_fuse", 0)) + int(store.get("k_edge", 0)) == 1, "and dropped there it stays there")


func _revive() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var ann: int = a[2]
	var bo: int = a[3]
	var lair := World.lair("hills")
	var camp := _build(sim, ann, "camp")
	sim.state.builds[camp].store.ration = 12
	sim.state.companies[cid].orders.supply = false
	var cash: float = sim.state.companies[cid].cash
	_begin(sim, ann)
	# a team mate holds the use key for 3 seconds. Standing there is not enough
	_stand(sim, bo, lair + Vector2(7, 0), true)
	sim.fighter_event(bo, {"kind": "down"})
	var seen := _run(sim, 4.0)
	ok(_events(seen, "revive").is_empty() and sim.state.siege.down[bo].hold == 0.0 and SimSiege.can_help(sim.state, ann) == bo, "Ann only stands there: nothing, but she could help")
	sim.state.fighters[ann].help = true
	seen = _run(sim, 2.0)
	ok(_events(seen, "revive").is_empty() and sim.state.siege.down.has(bo) and sim.state.siege.down[bo].hold > 0.4, "the ring fills while Ann stands by Bo")
	seen = _run(sim, 1.5)
	var up := _events(seen, "revive")
	ok(up.size() == 1 and up[0].pid == bo and up[0].by == ann and up[0].hp == SimSiege.REVIVE_HP, "after 3 seconds Bo is up at 40%")
	ok(sim.state.siege.stats[ann].revives == 1.0, "and it is counted for Ann")
	ok(sim.state.graves.is_empty() and sim.state.companies[cid].cash >= cash - 1.0, "going down in a siege costs no cash")
	# nobody near: at the camp after 20 seconds, for 5 rations
	_stand(sim, bo, lair + Vector2(-9, 4), true)
	seen = _run(sim, 19.0)
	ok(_events(seen, "warp").is_empty(), "19 seconds: still down")
	seen = _run(sim, 2.0)
	var warp := _events(seen, "warp")
	var rations: int = sim.state.builds[camp].store.ration
	ok(warp.size() == 1 and warp[0].pid == bo and warp[0].at.distance_to(Sim.build_pos(sim.state.builds[camp])) < 5.0 and rations <= 7, "woken at the camp for 5 rations (%d left)" % rations)
	sim.state.fighters[ann].help = false
	# no food: at headquarters after 20 as well
	sim.state.builds[camp].store.ration = 2
	_stand(sim, bo, lair + Vector2(-9, 4))
	_run(sim, 0.3)
	_stand(sim, bo, lair + Vector2(-9, 4), true)
	seen = _run(sim, 19.0)
	ok(_events(seen, "warp").is_empty(), "19 seconds: still down")
	seen = _run(sim, 2.0)
	warp = _events(seen, "warp")
	ok(warp.size() == 1 and warp[0].at.distance_to(sim.hq_pos(cid)) < 6.0, "without rations: at headquarters after 20")
	# the camp mends who stands by it
	sim.state.builds[camp].store.ration = 3
	_stand(sim, bo, Sim.build_pos(sim.state.builds[camp]) + Vector2(4, 0))
	sim.state.fighters[bo].hp = 40.0
	seen = _run(sim, 3.0)
	var mend := _events(seen, "camp", "mend")
	ok(mend.size() == 1 and mend[0].pid == bo and int(sim.state.builds[camp].store.ration) == 2, "a ration at the camp: health and a flask")
	# orders for a player alone
	ok(sim.command(ann, "orders", {"key": "escort", "on": "road"}) == "" and sim.state.companies[cid].orders.escort == "road", "guards to the road")
	ok(sim.command(ann, "orders", {"key": "escort", "on": "moon"}) != "" and sim.command(ann, "orders", {"key": "escort", "on": true}) != "", "only camp, road or me")
	ok(sim.command(ann, "orders", {"key": "auto_shells", "on": false}) == "" and sim.state.companies[cid].orders.auto_shells == false, "auto shells off")
	# outside a siege: the same key, 20 seconds, and only while somebody is near enough to come
	a = _fresh()
	sim = a[0]
	ann = a[2]
	bo = a[3]
	var yard: Vector2 = sim.hq_pos(a[1]) + Vector2(6, 6)
	_stand(sim, ann, yard)
	_stand(sim, bo, yard + Vector2(1, 0), true)
	seen = _run(sim, 1.0)
	ok(sim.state.get("fallen", {}).has(bo) and SimSiege.can_help(sim.state, ann) == bo, "outside a siege Bo waits for Ann too")
	sim.state.fighters[ann].help = true
	seen = _run(sim, 3.5)
	ok(_events(seen, "revive").size() == 1 and _events(seen, "revive")[0].pid == bo, "and she gets him up in 3 seconds")
	_stand(sim, bo, yard)
	_run(sim, 0.3)
	_stand(sim, ann, yard + Vector2(9, 0))
	_stand(sim, bo, yard, true)
	_run(sim, 19.0)
	ok(sim.state.get("fallen", {}).has(bo), "19 seconds: he still waits")
	_run(sim, 1.5)
	ok(not sim.state.has("fallen"), "after 20 nobody waits any more: he gets up at headquarters by himself")
	_stand(sim, bo, yard)
	_run(sim, 0.3)
	_stand(sim, ann, yard + Vector2(9, 0), true)
	_stand(sim, bo, yard, true)
	_run(sim, 1.0)
	ok(not sim.state.has("fallen"), "both down: nobody waits for anybody")


## The robots switch a factory to shells when he hardens against anything but blasts. And a siege survives saving.
func _save() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var ann: int = a[2]
	var factory := _build(sim, ann, "factory")
	sim.command(ann, "make", {"bid": factory, "good": "parts"})
	sim.state.companies[cid].robots = true
	var f := _begin(sim, ann)
	var fid: int = sim.state.siege.fid
	_hit(sim, fid, 100.0, ann, "melee")
	f.hp = f.max * 0.66
	_run(sim, 4.5)
	ok(sim.state.siege.hard == "blade" and (sim.state.builds[factory].make == "shell" or sim.state.builds[factory].next == "shell"), "robots switch a factory to shells")
	var saved := sim.to_save()
	var text := JSON.stringify(saved)
	var again := Sim.new(1)
	ok(again.from_save(JSON.parse_string(text)), "a siege can be saved")
	ok(not SimSiege.on(again.state) and SimSiege.waiting(again.state).get("stage", -1) == 1 and SimSiege.waiting(again.state).get("hard", "") == "blade" and again.state.regions.hills.held == "boss", "and loaded: it waits at the stage it had reached")
	ok(sim.command(ann, "siege", {"do": "retreat"}) == "", "retreat")
	ok(sim.state.builds[factory].make == "parts" or sim.state.builds[factory].next == "parts", "afterwards the factory goes back to what it made")


## A game loaded in the middle of a siege carries on from the start of the stage it had reached, instead of losing it 20 s later.
func _carry_on() -> void:
	for stage in [0, 1, 2]:
		var a := _fresh()
		var sim: Sim = a[0]
		var cid: int = a[1]
		var ann: int = a[2]
		var camp := _build(sim, ann, "camp")
		var f := _begin(sim, ann)
		var fid: int = sim.state.siege.fid
		_hit(sim, fid, 100.0, ann, "melee")
		if stage >= 1:
			f.hp = f.max * 0.66
			_run(sim, 4.5)
			_hit(sim, fid, 80.0, ann, "gun")
		if stage >= 2:
			f.hp = f.max * 0.33
			_run(sim, 4.5)
		f.hp -= f.max * 0.1                # some way into the stage
		_stand(sim, ann, World.lair("hills") + Vector2(6, 0))
		_run(sim, 1.0)
		ok(int(sim.state.siege.stage) == stage, "stage %d reached before saving" % stage)
		var hard: String = sim.state.siege.hard
		var dmg: float = sim.state.siege.stats[ann].dmg
		var again := Sim.new(1)
		ok(again.from_save(JSON.parse_string(JSON.stringify(sim.to_save()))), "saved in stage %d and loaded" % stage)
		var first := again.drain_events()
		var w := SimSiege.waiting(again.state)
		ok(again.state.siege.is_empty() and int(w.get("stage", -1)) == stage and w.get("hard", "?") == hard, "stage %d: the siege waits, with his hardening (%s)" % [stage, w])
		ok(_events(first, "siege", "paused").size() == 1 and _events(first, "siege", "lost").is_empty(), "the player is told it waits")
		ok(again.state.boss == 0 and again.state.regions.hills.fails == 0 and again.state.builds.has(camp), "no failure counted, the camp stands")
		ok(SimSiege.next_step(again.state, cid).contains("carry on"), "the next step says so: " + SimSiege.next_step(again.state, cid))
		var seen := _run(again, 40.0)         # nobody near the lair for twice the old 20 s
		ok(_events(seen, "siege", "lost").is_empty() and again.state.regions.hills.fails == 0 and again.state.builds.has(camp) and not SimSiege.waiting(again.state).is_empty(), "stage %d: 40 s with nobody there and nothing is lost" % stage)
		var sleeper = again.state.foes.get(int(again.state.regions.hills.fid))
		ok(sleeper != null and sleeper.act == "sleep" and sleeper.hp == sleeper.max, "the Warden sleeps in his lair meanwhile")
		# a save made while it waits keeps it waiting
		var third := Sim.new(1)
		ok(third.from_save(JSON.parse_string(JSON.stringify(again.to_save()))) and int(SimSiege.waiting(third.state).get("stage", -1)) == stage, "saved again while waiting: still waits")
		again.state.players[ann].on = true
		_stand(again, ann, World.lair("hills") + Vector2(6, 0))
		ok(again.command(ann, "siege", {"do": "start"}) == "", "back at the lair it starts again")
		seen = again.drain_events()
		var g: Dictionary = again.state.siege
		var boss: Dictionary = again.state.foes[int(g.fid)]
		var share: float = [1.0, 0.66, 0.33][stage]
		ok(SimSiege.on(again.state) and int(g.stage) == stage and g.hard == hard and absf(boss.hp / boss.max - share) < 0.001, "stage %d: it carries on from the start of that stage (%.2f of his health, hard '%s')" % [stage, boss.hp / boss.max, g.hard])
		ok(g.anchors.size() == (3 if stage == 2 else 0), "anchors as that stage has them (%d)" % g.anchors.size())
		ok(g.stats.has(ann) and is_equal_approx(g.stats[ann].dmg, dmg), "the tally is kept (%.0f)" % g.stats.get(ann, {}).get("dmg", -1.0))
		var began := _events(seen, "siege", "start")
		ok(began.size() == 1 and began[0].get("resumed", false) == (true) and SimSiege.waiting(again.state).is_empty(), "told as carrying on, and it waits no longer")
		for i in 30:
			_stand(again, ann, World.lair("hills") + Vector2(6, 0))
			seen.append_array(_run(again, 1.0))
		ok(SimSiege.on(again.state) and _events(seen, "siege", "lost").is_empty() and again.state.boss == int(g.fid), "30 s later it is still being fought")
		if stage == 1:                        # and from there the next stage comes as usual
			again.foes.damage(int(g.fid), 60.0, ann, 0.0, "gun")
			boss.hp = boss.max * 0.33
			_run(again, 4.5)
			ok(int(again.state.siege.stage) == 2 and again.state.siege.anchors.size() == 3, "stage 2 follows as usual after carrying on")
	# a lost siege in a save stays lost, and an old save without the new fields opens
	var b := _fresh()
	var two: Sim = b[0]
	_begin(two, b[2])
	two.command(b[2], "siege", {"do": "retreat"})
	var d: Dictionary = JSON.parse_string(JSON.stringify(two.to_save()))
	var late := Sim.new(1)
	ok(late.from_save(d) and late.state.siege.get("phase", "") == "lost" and SimSiege.waiting(late.state).is_empty(), "a lost siege loads as lost")


## Quiet machines, together: half of the packs that would come for the trucks stay home. Versus keeps the old meaning.
func _quiet_machines() -> void:
	var came := {}
	for quiet in [false, true]:
		var a := _fresh(9)
		var sim: Sim = a[0]
		var cid: int = a[1]
		if quiet:
			ok(sim.command(a[2], "research", {"id": "quiet"}) == "", "Quiet machines can be bought together")
		_begin(sim, a[2])
		var road := World.lair("hills") + Vector2(40, 0)
		var n := 0
		for i in 200:
			sim.state.trucks[9000] = {"cid": cid, "state": "out", "x": road.x, "y": road.y, "hp": 100.0, "load": {}}
			SimSiege._h(sim).pack_at = 0.0
			SimSiege._packs(sim, cid)
			sim.state.trucks.erase(9000)
			for e: Dictionary in sim.drain_events():
				if e.get("kind", "") == "siege" and e.get("what", "") == "pack" and e.get("to", "") == "road":
					n += 1
			for fid: int in SimSiege._h(sim).pack:
				sim.state.foes.erase(fid)
			SimSiege._h(sim).pack = []
		came[quiet] = n
	print("packs for the trucks in 200 turns: %d without Quiet machines, %d with" % [came[false], came[true]])
	ok(came[false] == 200, "without it every pack that can goes for the trucks (%d)" % came[false])
	ok(came[true] >= 70 and came[true] <= 130, "with it about half as many (%d)" % came[true])
	ok(Defs.research_about("quiet", true).contains("trucks") and Defs.research_about("quiet", false).contains("anger"), "the text says so together, and versus keeps its own")
	ok(not Defs.insure_note(true).contains("anger") and Defs.insure_note(false).contains("anger") and not Defs.mail_note(true).contains("rivals") and Defs.mail_note(false).contains("rivals"), "insurance and mail texts: together without anger and rivals")


## One player, one company: [sim, cid, Ann]
func _alone(world_seed := 7) -> Array:
	var sim := Sim.new(world_seed)
	sim.set_mode("together")
	Sim.Raid.take(sim)                    # 5.12: the ore depot is theirs already, so camps can be set
	var cid := sim.add_company("Acme", false, "engineer")
	var ann := sim.add_player(cid, "Ann", "engineer")
	sim.state.companies[cid].cash = 50000.0
	return [sim, cid, ann]


## Brings the Warden to the next threshold with one blow of this kind and lets the hardening take hold. Returns the "harden" event.
func _cross(sim: Sim, f: Dictionary, share: float, pid: int, how: String) -> Dictionary:
	f.hp = f.max * (share + 0.004)
	_hit(sim, int(sim.state.siege.fid), 200.0, pid, how)
	var warn := _events(_run(sim, 0.3), "siege", "harden")
	_run(sim, SimSiege.WARN + 0.3)
	return warn[0] if warn.size() == 1 else {}


## Version 5.3: three times the health, so a stage outlasts the time a factory needs to answer (52 to 59 s by truck, 15 s by emergency delivery).
func _long() -> void:
	var a := _alone()
	var sim: Sim = a[0]
	var ann: int = a[2]
	var camp := _build(sim, ann, "camp")
	var mortar := _build(sim, ann, "mortar")
	sim.command(ann, "upgrade", {"bid": mortar})
	sim.command(ann, "upgrade", {"bid": mortar})
	sim.state.companies[a[1]].orders.supply = false
	var f := _begin(sim, ann)
	ok(is_equal_approx(SimSiege.LONG, 3.0) and is_equal_approx(f.max, Attacks.FOES.warden.hp * sim.boss_hp * SimSiege.LONG), "in a siege the Warden has three times a boss's health (%.0f)" % f.max)
	ok(is_equal_approx(SimSiege.tough(sim.state), SimSiege.LONG) and is_equal_approx(float(f.tough), SimSiege.LONG), "and the fighting code knows it as his toughness")
	# a fighter's sword (50 a second) and a fully upgraded mortar: how long from one hardening to the next?
	var lair := World.lair("hills")
	var fid: int = sim.state.siege.fid
	var at := {}
	var t := 0.0
	while t < 400.0 and at.size() < 2:
		sim.state.builds[camp].hp = Sim.max_hp(sim.state.builds[camp])      # how long he lasts is measured here, not how long a camp without a guard does
		sim.state.builds[camp].store.shell = 30
		_stand(sim, ann, lair + Vector2(6, 0))
		_hit(sim, fid, 25.0, ann, "melee")
		for e: Dictionary in _run(sim, 0.5):
			if e.kind == "siege" and e.get("what", "") == "stage":
				at[int(e.stage)] = t
		t += 0.5
	var gap: float = at.get(2, 999.0) - at.get(1, 0.0)
	ok(at.size() == 2 and gap >= 60.0 and gap <= 180.0, "sword and top mortar: %.0f s between his two hardenings, longer than a truck needs (first after %.0f s)" % [gap, at.get(1, -1.0)])
	ok(SimSiege.PACK_EVERY[0] >= 90.0 and SimSiege.PACK_EVERY[2] >= 70.0, "packs come less often, so a longer siege doesn't mean three times the packs")
	# a sleeper saved before the change wakes with the health he has now
	var b := _alone()
	var old: Sim = b[0]
	_run(old, 0.3)
	var w: Dictionary = old.state.foes[int(old.state.regions.hills.fid)]
	w.tough = 1.0
	w.max = Attacks.FOES.warden.hp * old.boss_hp
	w.hp = w.max
	var again := Sim.new(1)
	ok(again.from_save(JSON.parse_string(JSON.stringify(old.to_save()))), "a save with the old Warden loads")
	var w2: Dictionary = again.state.foes[int(again.state.regions.hills.fid)]
	ok(is_equal_approx(w2.max, Attacks.FOES.warden.hp * again.boss_hp * SimSiege.LONG) and is_equal_approx(w2.hp, w2.max), "and he has the longer siege's health (%.0f)" % w2.max)


## The emergency delivery: $500, one load from storage at the camp 15 s later, then a cooldown.
func _rush() -> void:
	var a := _fresh()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var ann: int = a[2]
	var bo: int = a[3]
	var c: Dictionary = sim.state.companies[cid]
	c.orders.supply = false
	c.stock["shell"] = 50
	c.stock["ration"] = 20
	c.stock["k_edge"] = 2
	ok(sim.command(ann, "orders", {"key": "rush"}) == "Set a siege camp first" and SimSiege.can_rush(sim.state, ann) != "", "no camp, no emergency delivery")
	var camp := _build(sim, ann, "camp")
	sim.state.builds[camp].store = {}
	_run(sim, 0.2)
	sim.drain_events()
	c.cash = 100.0
	ok(sim.command(ann, "orders", {"key": "rush"}).contains("costs") and int(c.stock.shell) == 50, "it costs money: " + sim.command(ann, "orders", {"key": "rush"}))
	c.cash = 5000.0
	ok(SimSiege.rush_load(sim.state, cid) == {"k_edge": 2, "shell": 18, "ration": 10}, "one load: kit first, then shells, a third for rations (%s)" % SimSiege.rush_load(sim.state, cid))
	ok(sim.command(bo, "orders", {"key": "rush"}) == "", "anybody orders it, like any order")
	ok(is_equal_approx(c.cash, 5000.0 - SimSiege.RUSH_COST) and int(c.stock.shell) == 32 and int(c.stock.ration) == 10 and int(c.stock.get("k_edge", 0)) == 0, "paid, and the goods left storage (%s)" % c.cash)
	var seen := _run(sim, 0.1)
	var sent := _events(seen, "rush", "sent")
	ok(sent.size() == 1 and is_equal_approx(float(sent[0].t), SimSiege.RUSH_TIME) and sent[0].pid == bo and sent[0].has("from") and sent[0].has("to") and String(sent[0].text).length() <= SimSiege.TEXT_MOST, "everybody is told: %s" % sent.map(func(e: Dictionary) -> String: return e.text))
	var spent := _events(seen, "spend")
	ok(spent.size() == 1 and spent[0].text == "Bo spent $500 on an emergency delivery", "and who paid: %s" % spent.map(func(e: Dictionary) -> String: return e.text))
	ok(sim.command(ann, "rush", {}).begins_with("The next emergency delivery is ready in") and is_equal_approx(c.cash, 5000.0 - SimSiege.RUSH_COST), "not again at once: " + sim.command(ann, "rush", {}))
	seen = _run(sim, SimSiege.RUSH_TIME - 1.0)
	ok(_events(seen, "rush", "landed").is_empty() and sim.state.builds[camp].store.is_empty(), "14 seconds: not there yet")
	seen = _run(sim, 1.5)
	var store: Dictionary = sim.state.builds[camp].store
	ok(_events(seen, "rush", "landed").size() == 1 and int(store.get("shell", 0)) == 18 and int(store.get("ration", 0)) == 10 and int(store.get("k_edge", 0)) == 2, "15 seconds: at the camp (%s)" % store)
	ok(SimSiege.RUSH_TIME <= 20.0 and SimSiege.RUSH_COST >= 300 and SimSiege.RUSH_COOL >= 45.0, "fast, costly, and not all the time")
	_run(sim, SimSiege.RUSH_COOL - SimSiege.RUSH_TIME - 2.0)
	ok(sim.command(ann, "rush", {"good": "shell"}) != "", "the cooldown is %d s" % int(SimSiege.RUSH_COOL))
	_run(sim, 2.5)
	ok(sim.command(ann, "rush", {"good": "wheat"}) == "The camp has no use for that", "only siege goods")
	ok(sim.command(ann, "rush", {"good": "shell"}) == "" and int(c.stock.shell) == 32 - 22, "then again, shells only: what the camp has room for (%d left in storage)" % int(c.stock.shell))
	# the camp is gone when it arrives: nothing is lost but the money
	sim.command(ann, "demolish", {"bid": camp})
	var had := int(c.stock.shell)
	seen = _run(sim, SimSiege.RUSH_TIME + 0.5)
	var landed := _events(seen, "rush", "landed")
	ok(landed.size() == 1 and landed[0].lost and int(c.stock.shell) == had + 22, "no camp when it lands: the load goes back to storage (%d)" % int(c.stock.shell))
	# nothing to bring
	camp = _build(sim, ann, "camp")
	c.stock["shell"] = 0
	c.stock["ration"] = 0
	c.stock["k_edge"] = 0
	_run(sim, SimSiege.RUSH_COOL)
	ok(sim.command(ann, "rush", {}) == "Storage holds nothing the camp is missing", "nothing in storage: " + sim.command(ann, "rush", {}))
	var versus := Sim.new(3)
	var solo := versus.add_company("Solo", false, "engineer")
	ok(versus.command(solo, "orders", {"key": "rush"}) == "Not in this mode" and versus.command(solo, "rush", {}) == "Not in this mode", "not in versus")


## The breaker shell: only for a hardening that holds, fifteen seconds by road, fired by the mortar. It cracks him, whatever he resists, and is paid back if it never flew.
func _breaker() -> void:
	var a := _alone()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var ann: int = a[2]
	var c: Dictionary = sim.state.companies[cid]
	c.orders.supply = false
	ok(sim.command(ann, "orders", {"key": "breaker"}) == "A breaker shell is for the siege", "not before the siege")
	var camp := _build(sim, ann, "camp")
	var f := _begin(sim, ann)
	var g: Dictionary = sim.state.siege
	var fid := int(g.fid)
	ok(sim.command(ann, "breaker", {}).begins_with("Nothing to break"), "not to stockpile: he has to harden first")
	_cross(sim, f, 0.66, ann, "blast")
	ok(g.hard == "blast" and sim.command(ann, "breaker", {}) == "A breaker shell needs a mortar at the camp", "without a mortar it says so")
	var mortar := _build(sim, ann, "mortar")
	sim.state.builds[camp].store["shell"] = 0
	sim.state.builds[camp].store["ammo"] = 0
	c.cash = 100.0
	ok(sim.command(ann, "breaker", {}).contains("costs"), "it costs money")
	c.cash = 5000.0
	sim.drain_events()
	ok(sim.command(ann, "orders", {"key": "breaker"}) == "" and is_equal_approx(c.cash, 5000.0 - SimSiege.BREAKER_COST), "ordered from the wheel")
	ok(sim.command(ann, "breaker", {}) == "A breaker shell is on its way", "one at a time")
	var seen := _run(sim, SimSiege.BREAKER_TIME - 1.0)
	ok(_events(seen, "spend").size() == 1 and _events(seen, "spend")[0].text == "Ann spent $500 on a breaker shell", "everybody hears who paid")
	ok(_events(seen, "shell").is_empty() and g.hard == "blast", "14 seconds: not there yet")
	_stand(sim, ann, World.lair("hills") + Vector2(6, 0))
	seen = _run(sim, 5.0)
	var shot := _events(seen, "shell")
	ok(shot.size() == 1 and shot[0].get("breaker", false), "the mortar fires it, with no shell of its own at the camp")
	ok(int(sim.state.builds[camp].store.ammo) >= SimSiege.BREAKER_AMMO, "the truck left rounds as well (%d)" % int(sim.state.builds[camp].store.ammo))
	var broke := _events(seen, "siege", "breaker").filter(func(e: Dictionary) -> bool: return e.do == "broke")
	ok(broke.size() == 1 and broke[0].family == "blast" and g.hard == "" and g.breaker.is_empty(), "his hide is gone, also the one against blasts")
	ok(_events(seen, "stagger").size() >= 1, "and he staggers")
	ok(sim.command(ann, "breaker", {}).begins_with("Nothing to break"), "one for each hardening")
	f.act = "idle"
	f.posture = 0.0
	ok(is_equal_approx(_hit(sim, fid, 20.0, ann, "blast"), 20.0), "blasts do all their damage again")
	f.hp = f.max * 0.6
	for i in 4:
		_hit(sim, fid, 40.0, ann, "melee")
	_cross(sim, f, 0.33, ann, "melee")
	ok(g.hard == "blade" and g.stage == 2 and sim.command(ann, "breaker", {}) == "", "the next hardening takes the next breaker")
	# the mortar falls: it lies at the camp until there is one again
	sim.command(ann, "demolish", {"bid": mortar})
	_stand(sim, ann, World.lair("hills") + Vector2(6, 0))
	_run(sim, SimSiege.BREAKER_TIME + 2.0)
	ok(g.breaker.get("at", "") == "camp" and g.hard == "blade", "no mortar: it waits at the camp")
	# saved here and opened again: the money is back
	var cash: float = c.cash
	SimSiege.loaded(sim)
	ok(is_equal_approx(c.cash, cash + SimSiege.BREAKER_COST) and SimSiege.waiting(sim.state).get("hard", "") == "blade", "never fired: paid back")
	# the defeat card is told what would have helped
	for want: String in ["camp", "mortar", "breaker"]:
		var b := _alone()
		var lost: Sim = b[0]
		if want != "camp":
			_build(lost, b[2], "camp")
		if want == "breaker":
			_build(lost, b[2], "mortar")
		var w := _begin(lost, b[2])
		_cross(lost, w, 0.66, b[2], "melee")
		var end := _events(_lose(lost, b[2]), "siege", "lost")
		ok(end.size() == 1 and end[0].help == want and UiVenture.help_line(want) != "", "lost: what would have helped is %s (%s)" % [want, end.map(func(e: Dictionary) -> String: return e.help)])


func _lose(sim: Sim, pid: int) -> Array:
	var no := sim.command(pid, "siege", {"do": "retreat"})
	ok(no == "", "the retreat " + no)
	return _run(sim, 0.3)


## One mortar per camp, with three levels. A game saved with several keeps the best and gets the others paid back.
func _one_mortar() -> void:
	var a := _alone()
	var sim: Sim = a[0]
	var cid: int = a[1]
	var ann: int = a[2]
	var c: Dictionary = sim.state.companies[cid]
	c.orders.supply = false
	var camp := _build(sim, ann, "camp")
	var mortar := _build(sim, ann, "mortar")
	var spot := _spot(sim, cid, "mortar")
	ok(mortar != 0 and spot.x < 0, "after the first mortar the rules offer no spot for a second")
	var at := Vector2i(int(sim.state.builds[mortar].x) + 3, int(sim.state.builds[mortar].y))
	var free := Vector2i(-1, -1)
	for dy in range(-6, 7):
		for dx in range(-6, 7):
			var p := Vector2i(int(sim.state.builds[camp].x) + dx, int(sim.state.builds[camp].y) + dy)
			if free.x < 0 and sim.spot_ok(cid, "mortar", p.x, p.y) == "One mortar per camp. Upgrade the one you have":
				free = p
	ok(free.x >= 0 and sim.command(ann, "build", {"kind": "mortar", "x": free.x, "y": free.y}) == "One mortar per camp. Upgrade the one you have", "a second one is refused with the reason (near %s)" % at)
	# levels
	ok(is_equal_approx(SimSiege.mortar_every(0), 4.0) and SimSiege.mortar_every(1) < 3.0 and SimSiege.mortar_every(2) < 2.3 and SimSiege.mortar_every(9) == SimSiege.mortar_every(2), "a shell every 4.0, %.1f and %.1f s by level" % [SimSiege.mortar_every(1), SimSiege.mortar_every(2)])
	ok(SimSiege.mortar_next(0) != "" and SimSiege.mortar_next(2) == "", "the next level in one line: " + SimSiege.mortar_next(0))
	var f := _begin(sim, ann)
	var fired := []
	for level in 3:
		if level > 0:
			var cash: float = c.cash
			ok(Sim.upgrade_cost(sim.state.builds[mortar]) == SimSiege.MORTAR_UP[level - 1] and sim.command(ann, "upgrade", {"bid": mortar}) == "" and is_equal_approx(c.cash, cash - SimSiege.MORTAR_UP[level - 1]),
				"level %d costs $%d, through the upgrade every building has" % [level + 1, SimSiege.MORTAR_UP[level - 1]])
		sim.state.builds[camp].store.shell = 40
		sim.state.builds[mortar].t = 0.0
		f.hp = f.max
		var n := 0
		for i in 40:
			_stand(sim, ann, World.lair("hills") + Vector2(6, 0))
			n += _events(_run(sim, 1.0), "shell").size()
			f.hp = f.max
			for own: int in [camp, mortar]:      # creatures that reach the camp must not end the count
				if sim.state.builds.has(own):
					sim.state.builds[own].hp = Sim.max_hp(sim.state.builds[own])
		fired.append(n)
	ok(fired[0] >= 9 and fired[0] <= 10 and fired[1] >= 13 and fired[1] <= 14 and fired[2] >= 17 and fired[2] <= 18, "shells in 40 s by level: %s" % str(fired))
	ok(sim.command(ann, "upgrade", {"bid": mortar}) == "Already as good as it gets" and int(sim.state.builds[mortar].level) == SimSiege.MORTAR_TOP, "level 3 is the top")
	ok(is_equal_approx(Sim.invested(sim.state.builds[mortar]), 600.0 + SimSiege.MORTAR_UP[0] + SimSiege.MORTAR_UP[1]), "what went into it is remembered for the scrap price")
	sim.command(ann, "siege", {"do": "retreat"})
	# a game from before the limit: three mortars, one of them upgraded
	var b := _alone()
	var old: Sim = b[0]
	var ocid: int = b[1]
	var oc: Dictionary = old.state.companies[ocid]
	oc.orders.supply = false
	var ocamp := _build(old, b[2], "camp")
	var first := _build(old, b[2], "mortar")
	var more := []
	for dy in range(-7, 8, 2):
		for dx in range(-7, 8, 2):
			var p := Vector2i(int(old.state.builds[ocamp].x) + dx, int(old.state.builds[ocamp].y) + dy)
			var open := true                  # all four squares free: a tower may stand on each
			for q: Vector2i in [p, p + Vector2i(1, 0), p + Vector2i(0, 1), p + Vector2i(1, 1)]:
				open = open and old.spot_ok(ocid, "tower", q.x, q.y) == ""
			if more.size() < 2 and open and old.spot_ok(ocid, "mortar", p.x, p.y) == "One mortar per camp. Upgrade the one you have":
				more.append(old._place(ocid, "mortar", p.x, p.y))
				old._index()
	ok(more.size() == 2, "the old game has three mortars")
	if more.size() < 2:
		return
	old.state.builds[more[1]].level = 1
	var cash: float = oc.cash
	var again := Sim.new(1)
	ok(again.from_save(JSON.parse_string(JSON.stringify(old.to_save()))), "a save with three mortars loads")
	var left := []
	for bid: int in again.state.builds:
		if again.state.builds[bid].kind == "mortar":
			left.append(bid)
	ok(left == [more[1]] and int(again.state.builds[more[1]].level) == 1, "one is left: the upgraded one (%s)" % str(left))
	ok(is_equal_approx(again.state.companies[ocid].cash, cash + 1200.0), "the other two are paid back in full ($%d)" % roundi(again.state.companies[ocid].cash - cash))
	var told := _events(again.drain_events(), "siege", "one_mortar")
	ok(told.size() == 1 and String(told[0].text).length() <= SimSiege.TEXT_MOST, "and the player is told: %s" % told.map(func(e: Dictionary) -> String: return e.text))
	lines["One mortar per camp. Spares paid back"] = true
	again.add_player(ocid, "Ann", "engineer")
	again.state.builds[again._camps[ocid]].store.shell = 12
	var wf2 := _begin(again, b[2])
	ok(not wf2.is_empty() and not _events(_run(again, 9.0), "shell").is_empty(), "and it fires in the loaded game")
	var twice := Sim.new(1)
	ok(twice.from_save(JSON.parse_string(JSON.stringify(again.to_save()))) and is_equal_approx(twice.state.companies[ocid].cash, again.state.companies[ocid].cash), "loading again pays nothing more")
	# the same three in a game that is running (nothing was loaded): only the best one fires
	old.state.builds[ocamp].store.shell = 40
	var wf := _begin(old, b[2])
	var shells := 0
	for i in 13:
		_stand(old, b[2], World.lair("hills") + Vector2(6, 0))
		shells += _events(_run(old, 1.0), "shell").size()
		wf.hp = wf.max
	ok(shells >= 3 and shells <= 6 and old.state.builds[first].short == "One mortar per camp" and old.state.builds[more[1]].short == "", "while it runs only the best of them fires (%d shells in 13 s)" % shells)


## Alone: one death must not end the siege while the camp has rations for getting up.
func _solo() -> void:
	var lair := World.lair("hills")
	for fed: bool in [true, false]:
		var a := _alone()
		var sim: Sim = a[0]
		var cid: int = a[1]
		var ann: int = a[2]
		sim.state.companies[cid].orders.supply = false
		var camp := _build(sim, ann, "camp")
		sim.state.builds[camp].store.ration = 12 if fed else 4
		_begin(sim, ann)
		sim.hid.siege.pack_at = 1.0e9     # no pack comes for the camp in this one
		_stand(sim, ann, lair + Vector2(5, 0), true)
		sim.fighter_event(ann, {"kind": "down"})
		var seen := _run(sim, 14.0)
		ok(_events(seen, "warp").is_empty() and SimSiege.on(sim.state), "alone and down for 14 s: the siege is still on")
		ok(sim.state.builds.has(camp) and is_equal_approx(sim.state.builds[camp].hp, Defs.BUILDS.camp.hp), "and the Warden leaves the camp alone while she lies there")
		if fed:
			ok(is_zero_approx(float(sim.state.siege.empty)), "with rations at the camp the 20 seconds don't run while she lies there (%.1f)" % float(sim.state.siege.empty))
			seen = _run(sim, 5.0)
			ok(_events(seen, "warp").is_empty() and SimSiege.on(sim.state), "19 s: still down, still on")
			seen = _run(sim, 2.0)
			var warp := _events(seen, "warp")
			ok(warp.size() == 1 and warp[0].pid == ann and warp[0].at.distance_to(Sim.build_pos(sim.state.builds[camp])) < 5.0 and int(sim.state.builds[camp].store.ration) == 12 - SimSiege.WAKE_COST, "after 20 s she wakes at the camp for 5 rations")
			ok(SimSiege.on(sim.state) and _events(seen, "siege", "lost").is_empty(), "and the siege goes on")
			_stand(sim, ann, warp[0].at if warp.size() == 1 else lair)
			seen = _run(sim, 30.0)
			ok(SimSiege.on(sim.state) and is_zero_approx(float(sim.state.siege.empty)), "catching her breath at the camp for 30 s does not give it up")
			# twice more: the rations run out, and then it is lost as before
			_stand(sim, ann, lair + Vector2(5, 0))
			_run(sim, 0.3)
			_stand(sim, ann, lair + Vector2(5, 0), true)
			sim.fighter_event(ann, {"kind": "down"})
			seen = _run(sim, 21.0)
			ok(_events(seen, "warp").size() == 1 and SimSiege.on(sim.state) and int(sim.state.builds[camp].store.ration) == 2, "a second time, for the next 5 rations (%d left)" % int(sim.state.builds[camp].store.ration))
			_stand(sim, ann, lair + Vector2(5, 0))
			_run(sim, 0.3)
			_stand(sim, ann, lair + Vector2(5, 0), true)
			sim.fighter_event(ann, {"kind": "down"})
			seen = _run(sim, 22.0)
			ok(_events(seen, "siege", "lost").size() == 1 and sim.state.siege.phase == "lost", "the third time 2 rations are not enough: lost")
		else:
			seen = _run(sim, 2.0)
			var warp := _events(seen, "warp")
			ok(warp.size() == 1 and warp[0].at.distance_to(sim.hq_pos(cid)) < 6.0 and SimSiege.on(sim.state), "too few rations: she wakes at headquarters after 15 s")
			_stand(sim, ann, warp[0].at if warp.size() == 1 else sim.hq_pos(cid))
			seen = _run(sim, 5.0)
			var lost := _events(seen, "siege", "lost")
			ok(lost.size() == 1 and lost[0].why == "left" and sim.state.siege.phase == "lost", "and 20 s after she fell the siege is lost, as before")
	# with a friend standing in the lair nothing changes
	var b := _fresh()
	var two: Sim = b[0]
	var camp2 := _build(two, b[2], "camp")
	two.state.builds[camp2].store.ration = 0
	_begin(two, b[2])
	_stand(two, b[3], lair + Vector2(-9, 4), true)
	two.fighter_event(b[3], {"kind": "down"})
	for i in 25:
		_stand(two, b[2], lair + Vector2(6, 0))
		_run(two, 1.0)
	ok(SimSiege.on(two.state), "one of two down and no rations: the one standing holds the siege")


## The second hardening always lands on something the team uses.
func _second() -> void:
	# [what they fight with in stage 0, in stage 1 as [how, damage] pairs, what he resists after the first and after the second hardening, does he keep it]
	var cases := [
		["sword only", [["melee", 300.0]], [["melee", 200.0], ["heavy", 100.0]], "blade", "blade", true],
		["gun only", [["gun", 300.0]], [["gun", 300.0]], "gun", "gun", true],
		["sword, and a few stray bullets", [["melee", 300.0]], [["melee", 400.0], ["gun", 30.0]], "blade", "blade", true],
		["sword and gun", [["melee", 300.0], ["gun", 200.0]], [["melee", 300.0], ["gun", 200.0]], "blade", "gun", false],
		["sword and mortar", [["melee", 300.0], ["blast", 100.0]], [["melee", 300.0], ["blast", 150.0]], "blade", "blast", false],
		["a team that swaps swords for guns", [["melee", 300.0]], [["gun", 300.0]], "blade", "gun", false]]
	for c: Array in cases:
		var a := _alone()
		var sim: Sim = a[0]
		var ann: int = a[2]
		var f := _begin(sim, ann)
		var fid: int = sim.state.siege.fid
		var g: Dictionary = sim.state.siege
		for hit: Array in c[1]:
			_hit(sim, fid, hit[1], ann, hit[0])
		var how1: String = c[1][0][0]
		var warn := _cross(sim, f, 0.66, ann, how1)
		ok(warn.get("family", "") == c[3] and g.hard == c[3] and g.stage == 1 and not warn.get("keeps", true), "%s: first he hardens against %s" % [c[0], c[3]])
		_stand(sim, ann, World.lair("hills") + Vector2(6, 0))
		var used := {}
		for hit: Array in c[2]:
			_hit(sim, fid, hit[1], ann, hit[0])
			used[SimSiege.HOW[hit[0]]] = true
		var how2: String = c[2][0][0]
		warn = _cross(sim, f, 0.33, ann, how2)
		ok(warn.get("family", "") == c[4] and g.hard == c[4] and g.stage == 2, "%s: the second time %s (%s)" % [c[0], c[4], g.hard])
		ok(g.hard != "" and used.has(g.hard), "%s: he ends up resisting something the team uses" % c[0])
		ok(warn.get("keeps", not c[5]) == c[5] and warn.get("text", "") == (SimSiege.KEEPS[c[4]] if c[5] else SimSiege.LINES[c[4]]), "%s: and says so: %s" % [c[0], warn.get("text", "")])
		_stand(sim, ann, World.lair("hills") + Vector2(6, 0))
		_run(sim, 1.0)
		var hard_how: String = {"blade": "melee", "gun": "gun", "blast": "blast"}[g.hard]
		var soft_how: String = "spell"
		f.hp = f.max * 0.3
		var soft := _hit(sim, fid, 20.0, ann, soft_how)
		var dull := _hit(sim, fid, 20.0, ann, hard_how)
		ok(soft > 0.0 and absf(dull / maxf(soft, 0.001) - SimSiege.HARD) < 0.01, "%s: in stage 2 that does a quarter (%.1f against %.1f)" % [c[0], dull, soft])
	for family: String in SimSiege.KEEPS:
		lines[SimSiege.KEEPS[family]] = true
		lines["The Warden still shrugs off %s" % SimSiege.SHRUGS[family]] = true


## Four blade items: the parry's own sweep may stagger the creature. The parry still counts and nothing fails (5.2 read the attack after the sweep cleared it).
func _parry() -> void:
	var a := _alone()
	var sim: Sim = a[0]
	var ann: int = a[2]
	sim.state.players[ann].kit = ["edge", "edge", "guard", "guard"]
	_run(sim, 0.2)
	var at: Vector2 = sim.hq_pos(a[1]) + Vector2(0, 8)
	_stand(sim, ann, at)
	ok(Gear.kit_stats(sim.state.players[ann].kit).sweep, "four blade items make a parry sweep")
	for start: float in [0.0, 99.0]:
		var fid: int = sim.foes.spawn("brute", at + Vector2(2, 0), 0)
		var f: Dictionary = sim.state.foes[fid]
		f.hp = 5000.0
		f.max = 5000.0
		f.posture = start
		f.act = "attack"
		f.act_t = 0.5
		f.atk = Attacks.make("swipe", Vector2(f.x, f.y), PI, 7)
		sim.fighter_event(ann, {"kind": "parry", "fid": fid, "seq": 7})
		var seen := sim.drain_events()
		ok(_events(seen, "kit", "sweep").size() == 1 and f.hp < 5000.0, "a parry at %d posture sweeps" % int(start))
		ok(f.act == "stagger" or f.posture >= minf(99.0, start + Attacks.FOES.brute.parry), "and throws the creature off balance (%s, posture %.0f)" % [f.act, f.posture])
		sim.state.foes.erase(fid)


## Every line a siege event shows fits the top of the screen.
func _texts() -> void:
	for family: String in SimSiege.LINES:
		lines[SimSiege.LINES[family]] = true
	lines[SimSiege.lost_line(true, SimSiege.WEAKEST)] = true
	lines[SimSiege.lost_line(false, SimSiege.WEAKEST)] = true
	var longest := ""
	for t: String in lines:
		ok(t.length() <= SimSiege.TEXT_MOST, "too long for the screen (%d letters): %s" % [t.length(), t])
		if t.length() > longest.length():
			longest = t
	ok(SimSiege.lost_line(true, 0.08) == "Camp lost. He is 8% weaker.", "the lost line: " + SimSiege.lost_line(true, 0.08))
	ok(lines.size() >= 12, "enough lines were seen to judge (%d)" % lines.size())
	print("siege lines: %d, longest %d letters: %s" % [lines.size(), longest.length(), longest])


## Nonsense from a guest never breaks a siege.
func _fuzz() -> void:
	var a := _fresh(3)
	var sim: Sim = a[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var lair := World.lair("hills")
	var junk := [null, -1, 0, 1, 2, 7, 99999, 1.5, NAN, INF, "", "start", "retreat", "camp", "me", "road", "edge", "fuse", "shell", "k_edge", true, false, [], {}, Vector2(1, 2), "supply", "escort", "auto_shells"]
	var keys := ["do", "id", "slot", "key", "on", "kind", "x", "y", "bid", "good", "start", "retreat", "n"]
	var said := {}
	_build(sim, a[2], "factory")
	sim.state.companies[a[1]].stock.merge({"shell": 60, "ration": 30, "k_edge": 4, "k_fuse": 4}, true)
	for i in 6000:
		var pid: int = [a[2], a[3], 0, 5, -1][rng.randi() % 5]
		var args := {}
		for k in rng.randi() % 4:
			args[keys[rng.randi() % keys.size()]] = junk[rng.randi() % junk.size()]
		var what: String = ["siege", "kit_take", "kit_drop", "orders", "build", "make", "demolish", "toggle"][rng.randi() % 8]
		if what == "build" and rng.randf() < 0.7:
			var at := Vector2i((lair / Defs.CELL).floor()) + Vector2i(rng.randi_range(-28, 28), rng.randi_range(-28, 28))
			args = {"kind": ["camp", "mortar", "tower", "barracks"][rng.randi() % 4], "x": at.x, "y": at.y}
		if what == "kit_take" and rng.randf() < 0.6:
			args = {"id": ["edge", "fuse", "sight"][rng.randi() % 3]}
		if what == "kit_drop" and rng.randf() < 0.6:
			args = {"slot": rng.randi() % 7}
		if what == "orders" and rng.randf() < 0.5:
			args = {"key": ["supply", "escort", "auto_shells"][rng.randi() % 3], "on": [true, false, "camp", "road", "me"][rng.randi() % 5]}
		if what == "demolish" and rng.randf() < 0.5 and not sim.state.builds.is_empty():
			args = {"bid": sim.state.builds.keys()[rng.randi() % sim.state.builds.size()]}
		said[what] = int(said.get(what, 0)) + (1 if sim.command(pid, what, args) == "" else 0)
		if i % 7 == 0:
			_stand(sim, a[2], (lair if rng.randf() < 0.6 else sim.hq_pos(a[1])) + Vector2(rng.randf_range(-9, 9), rng.randf_range(-9, 9)), rng.randf() < 0.2)
			_stand(sim, a[3], lair + Vector2(rng.randf_range(-30, 30), rng.randf_range(-30, 30)), rng.randf() < 0.3)
		if i % 3 == 0:
			_run(sim, 0.2)
		if SimSiege.on(sim.state) and rng.randf() < 0.05:
			sim.foes.damage(int(sim.state.siege.fid), rng.randf_range(10, 400), a[2], 0.0, ["melee", "gun", "blast", "spell", "heavy"][rng.randi() % 5])
	print("fuzz: 6000 commands, done ", said, ", fails ", sim.state.regions.hills.fails, ", held ", sim.state.regions.hills.held)
	var kits := 0
	for p: Dictionary in sim.state.players.values():
		kits += p.kit.size()
		ok(p.kit.size() <= SimSiege.KIT_SLOTS, "never more than six items")
	var camp: Dictionary = sim.state.builds.get(Checks.camp_bid(sim.state, a[1]), {})
	var c: Dictionary = sim.state.companies[a[1]]
	var left := 0
	for g: String in ["k_edge", "k_fuse"]:
		left += int(c.stock.get(g, 0)) + int(camp.get("store", {}).get(g, 0)) + _on_road(sim, g)
		for x: Dictionary in sim.state.crates:
			left += int(x.goods.get(g, 0))
	ok(kits + left <= 8 and said.siege > 0 and said.kit_take > 0, "kit is never made from nothing (%d carried, %d lying about)" % [kits, left])
	ok(sim.state.regions.hills.fails > 0 or sim.state.regions.hills.held == "ours" or SimSiege.on(sim.state), "sieges were fought")
	ok(SimSiege.next_step(sim.state, a[1]) != "", "there is always a next step: " + SimSiege.next_step(sim.state, a[1]))
