extends "res://test/new_classes.gd"
## 6.3: the forge. Every ability on every weapon it fits, what it costs, who may do it and where, saves, and two players of one company.
## XDG_DATA_HOME=/tmp/forge-test godot --headless --path . -s test/forge.gd

const Forge := preload("res://data/forge.gd")
const NEAR := Vector2(52, 50)


func _main() -> void:
	table()
	numbers()
	hits()
	strength()
	magic()
	every()
	two()
	buying()
	found()
	honed()
	print("forge: ", "all fine" if bad == 0 else "%d wrong" % bad)
	quit(1 if bad else 0)


func table() -> void:
	print("-- the table")
	for a: String in Forge.ABILITIES:
		var d: Dictionary = Forge.ABILITIES[a]
		ok(d.lv.size() == Forge.MOST and d.show.size() == Forge.MOST and Forge.say(a, 1) != Forge.say(a, 3) and Defs.GOODS.has(d.good) and not Forge.say(a, 1).contains("%s"), "%s: %s" % [d.title, Forge.say(a, 3)])
	ok(not Forge.fits("pierce", "cannon") and Forge.fits("pierce", "rail") and not Forge.fits("reload", "sabre") and not Forge.fits("reach", "pistol") and not "echo" in Forge.choices("sabre"), "what does not fit is not offered")
	ok(Forge.of({"forged": {"sabre": {"bleed": 9, "reload": 2, "junk": 1, "stun": 1, "burn": 1}}}, "sabre") == {"bleed": 3, "stun": 1}, "nonsense in a save is left out")
	ok(Forge.on({}, "sabre") == {} and Forge.on({"forged": 3}, "x") == {}, "and so is nothing at all")


## A game with abilities on both weapons of a class
func forged(f: String, id: String, on: Dictionary, more := {}) -> Dictionary:
	var gun := Gear.GUNS.has(id)
	var gear := {"klass": f, "weapon": Gear.STARTERS[f].weapon if gun else id, "gun": id if gun else "", "forged": {id: on}, "kit": []}
	gear.merge(more, true)
	return game("", gear)


func numbers() -> void:
	print("-- numbers of the weapon")
	var a := forged("gun", "pistol", {})
	var b := forged("gun", "pistol", {"reload": 3, "mag": 3})
	ok(is_equal_approx(b.f.reload_time * 1.35, a.f.reload_time), "Fast reload: %.2f s instead of %.2f" % [b.f.reload_time, a.f.reload_time])
	ok(b.f.mag_max == 12 and forged("gun", "shotgun", {"mag": 1}).f.mag_max == 3 and not Forge.fits("mag", "rail"), "Big magazine: 12 instead of 8, at least one more, and not for a gun of one shot")
	b.f.mag = 0
	b.sim.foes.mags[1] = {"gun": "pistol", "n": 0, "t": 0.0}
	tick(b, {"reload_hit": true})
	run(b, 1.3)
	ok(b.f.mag == 12 and int(b.sim.foes.mags[1].n) == 12, "the host counts the same")
	for on: Dictionary in [{}, {"pierce": 2}]:
		var g := forged("gun", "pistol", on)
		var ids := [still(g, "crawler", Vector2(54, 50)), still(g, "crawler", Vector2(56, 50)), still(g, "crawler", Vector2(58, 50)), still(g, "crawler", Vector2(60, 50))]
		tick(g, {"shoot": true, "shoot_hit": true, "aim": FAR})
		run(g, 1.0, {"aim": FAR})
		var n := ids.filter(func(i: int) -> bool: return lost(g, i) > 0.0).size()
		ok(n == (3 if on.has("pierce") else 1), "one bullet goes through %d" % n)
	var hit := []
	for on: Dictionary in [{}, {"reach": 3}]:
		var g := forged("blade", "sabre", on)
		var x := still(g, "crawler", Vector2(50 + 2.6 + Attacks.FOES.crawler.rad + 0.45, 50))
		g.f.pos = Vector2(50, 50)
		tick(g, {"attack": true, "attack_hit": true, "aim": FAR})
		for i in 40:
			g.f.pos = Vector2(50, 50)
			tick(g, {"aim": FAR})
		hit.append(lost(g, x) > 0.0)
	ok(hit == [false, true], "Long reach hits what the plain one misses, and the host agrees: %s" % [hit])
	var sum := []
	for on: Dictionary in [{}, {"quick": 3}]:
		sum.append(dealt(forged("blade", "sabre", on), 12.0, "sabre"))
	ok(sum[1] > sum[0] * 1.06 * 1.15 and sum[1] < sum[0] * 1.25 * 1.15, "Quick hands: %.0f instead of %.0f" % [sum[1], sum[0]])


const FAR := Vector2(54, 50)


## Holds the attack for a while against one that stands there
func dealt(g: Dictionary, seconds: float, id: String, kind := "crawler") -> float:
	var where := FAR if Gear.GUNS.has(id) else NEAR
	var x := still(g, kind, where, 99999.0)
	g.x = x
	var left := seconds
	while left > 0.0:
		g.f.pos = Vector2(50, 50)
		g.f.hp = g.f.max_hp
		g.f.stamina = g.f.max_stamina
		if Gear.GUNS.has(id):
			run(g, 0.1, {"shoot": true, "shoot_hit": true, "attack": false, "aim": where, "lock": x})
		else:
			run(g, 0.1, {"attack": true, "attack_hit": true, "aim": where, "lock": x})
		left -= 0.1
	return lost(g, x, 99999.0)


func hits() -> void:
	print("-- what hits do")
	for id: String in ["sabre", "ticker"]:
		var f := Gear.made_for(id)
		var g := forged(f, id, {"bleed": 3})
		dealt(g, 1.5, id)
		ok(g.sim.state.foes[g.x].get("bleed", 0.0) > 0.0 and g.sim.state.foes[g.x].bleed <= 50.0, "%s: bleeds" % id)
		g = forged(f, id, {"burn": 3})
		dealt(g, 1.5, id)
		ok(g.sim.state.foes[g.x].get("burn", 0.0) > 0.0, "   burns")
		g = forged(f, id, {"stun": 3})
		dealt(g, 6.0, id)
		var n := said(g, "forge", "stun").size()
		ok(n >= 1 and n <= 2, "   stuns %d times in 6 s, never for good" % n)
		g = forged(f, id, {"frost": 3})
		dealt(g, 4.0, id)
		ok(g.sim.state.foes[g.x].slow > 0.0 and said(g, "kit", "freeze").size() == 1 and g.sim.state.foes[g.x].get("cold", 0.0) <= 0.0, "   slows and freezes, without the Mage's mark")
		g = forged(f, id, {"spark": 3})
		var o := still(g, "crawler", Vector2(53, 53.5) if id == "sabre" else Vector2(55, 53.5))
		dealt(g, 1.5, id)
		ok(lost(g, o) > 0.0 and lost(g, o) < lost(g, g.x, 99999.0), "   sparks to the next: %.0f of %.0f" % [lost(g, o), lost(g, g.x, 99999.0)])
		g = forged(f, id, {"drain": 3})
		dealt(g, 1.5, id)
		g.f.hp = 40.0
		told(g, g.f)
		ok(g.f.hp > 40.0 and g.f.hp < 52.0, "   heals %.1f" % (g.f.hp - 40.0))
		g = forged(f, id, {"knock": 3})
		var x := still(g, "crawler", NEAR if id == "sabre" else FAR)
		g.pins.clear()
		var was := at(g, x).x
		run(g, 0.8, {"attack": id == "sabre", "attack_hit": id == "sabre", "shoot": id != "sabre", "shoot_hit": id != "sabre", "aim": FAR, "lock": x})
		ok(at(g, x).x > was + 0.4, "   pushes %.1f m" % (at(g, x).x - was))
	var g := forged("blade", "sabre", {"stun": 3, "frost": 3})
	dealt(g, 8.0, "sabre", "warden")
	var w: Dictionary = g.sim.state.foes[g.x]
	ok(w.get("halt", 0.0) <= 0.0 and w.get("ice", 0.0) <= 0.0 and not said(g, "forge", "stun").is_empty(), "the Warden is never stopped or frozen, only shaken")
	g = forged("blast", "launcher", {"bleed": 3})
	dealt(g, 2.0, "launcher")
	ok(g.sim.state.foes[g.x].get("bleed", 0.0) > 0.0, "a grenade's blast counts as its gun's hit")
	g = forged("blade", "sabre", {"bleed": 3}, {"gun": "cards"})
	dealt(g, 1.0, "cards")
	ok(g.sim.state.foes[g.x].get("bleed", 0.0) <= 0.0, "what is on the blade does not count for the gun")


## How much more each ability is worth in the damage of 12 s, on one target
func strength() -> void:
	print("-- strength, level 3, against one that stands still")
	for id: String in ["sabre", "daggers", "hammer", "pistol", "ticker", "shotgun", "rail"]:
		var f := Gear.made_for(id)
		var plain := dealt(forged(f, id, {}), 12.0, id)
		var out: PackedStringArray = []
		var fine := true
		for a: String in ["bleed", "burn", "reload", "mag", "quick"]:
			if Forge.fits(a, id):
				var more := dealt(forged(f, id, {a: 3}), 12.0, id) / plain
				out.append("%s %+d%%" % [a, roundi((more - 1.0) * 100)])
				fine = fine and more < 1.5 * Forge.worth({a: 3}) and more > 0.93
		ok(fine, "%s %.0f: %s" % [id, plain, ", ".join(out)])


func every() -> void:
	print("-- every ability on every weapon")
	var n := 0
	var wrong := []
	for id: String in Gear.WEAPONS.keys() + Gear.GUNS.keys():
		for a: String in Forge.choices(id):
			var g := forged(Gear.made_for(id), id, {a: 3})
			n += 1
			if dealt(g, 1.6, id) <= 0.0:
				wrong.append([id, a])
	ok(wrong.is_empty(), "%d pairs all hurt %s" % [n, wrong])


func two() -> void:
	print("-- two players")
	var g := forged("blade", "sabre", {"burn": 2})
	var m := mate(g, Vector2(47, 50))
	g.sim.state.companies[1].forged = {"sabre": {"burn": 2, "drain": 3}}
	m.set_gear(Sim.look(g.sim.state, 2))
	var x := still(g, "crawler", NEAR)
	g.sim.foes.damage(x, 40.0, 2, 0.0, "melee")
	ok(g.sim.state.foes[x].get("burn", 0.0) > 0.0 and int(g.sim.foes._mind(x, g.sim.state.foes[x]).burn_by) == 2, "a friend with the same blade has what is on it, and the credit")
	var mine := said(g, "move", "drain")
	ok(mine.size() == 1 and mine[0]["for"] == [2], "and only they are healed by it")


func buying() -> void:
	print("-- a real game")
	var sim := Sim.new(3)
	sim.set_mode("together")
	var cid := sim.add_company("Acme", false, "")
	var pid := sim.add_player(cid, "Ann", "", "blade")
	var c: Dictionary = sim.state.companies[cid]
	c.cash = 50000.0
	for good: String in ["steel", "parts", "fuel", "crystal"]:
		c.stock[good] = 100
	sim.state.fighters[pid] = {"x": 30.0, "y": 30.0, "down": false}
	var put := func(a: String, id := "sabre") -> String: return sim.command(pid, "forge", {"id": id, "ability": a})
	ok(put.call("bleed") == Sim.Smith.FAR and c.forged.is_empty() and c.cash == 50000.0, "nothing without a smith")
	sim.state.builds[900] = {"cid": cid, "kind": "armory", "x": 15, "y": 14, "level": 0, "short": "", "w": 0.0, "hp": 340.0, "on": true}
	ok(put.call("bleed") == "" and c.forged == {"sabre": {"bleed": 1}} and c.cash == 50000.0 - Forge.cost("bleed", 1, "sabre").cash and c.stock.steel == 92, "beside one: Bleed for $%d and 8 steel" % Forge.cost("bleed", 1, "sabre").cash)
	ok(Forge.cost("bleed", 1, "pipe").cash == 600 and Forge.cost("bleed", 3, "edge").cash > 3000 + 0.7 * Gear.WEAPONS.edge.cost, "a dearer weapon costs more: $%d for the last level on a %s" % [Forge.cost("bleed", 3, "edge").cash, Gear.WEAPONS.edge.title])
	ok(sim.drain_events().any(func(e: Dictionary) -> bool: return e.kind == "forged" and e.pid == pid and e.level == 1), "everybody hears of it")
	ok(put.call("bleed") == "" and put.call("bleed") == "" and put.call("bleed") != "" and c.forged.sabre.bleed == 3 and is_equal_approx(c.cash, 50000.0 - [1, 2, 3].reduce(func(n: int, l: int) -> int: return n + Forge.cost("bleed", l, "sabre").cash, 0)), "three levels at most")
	ok(put.call("stun") == "" and put.call("burn").begins_with("No room"), "two abilities on a sabre")
	ok(is_equal_approx(Forge.sharp(Sim.look(sim.state, pid), "sabre"), 1.2), "four levels: 20% more damage")
	ok(put.call("reload") != "" and put.call("junk") != "" and put.call("bleed", "pistol") != "" and put.call("bleed", "edge") != "" and put.call("bleed", "nothing") != "" and sim.command(pid, "forge", {}) != "" and sim.command(pid, "forge", {"id": 4, "ability": []}) != "", "not what does not fit, is not owned, is another class's, or is nonsense")
	var steel: int = c.stock.steel
	ok(sim.command(pid, "forge_off", {"id": "sabre", "ability": "bleed"}) == "" and c.stock.steel == steel + 21 and c.forged.sabre == {"stun": 1} and sim.command(pid, "forge_off", {"id": "sabre", "ability": "bleed"}) != "", "taken off, half the steel comes back")
	c.stock.steel = 0
	c.owned_gear.append("edge")
	ok(put.call("bleed").contains("steel") and put.call("frost") == "" and put.call("drain", "edge") == "" and put.call("frost", "edge") == "" and put.call("spark", "edge") == "", "goods are needed, and a relic weapon holds three")
	var guest := sim.add_player(cid, "Bo", "", "blade")
	sim.state.fighters[guest] = {"x": 32.0, "y": 31.0, "down": false}
	sim.state.rules.ask_spend = true
	sim.state.rules.ask_over = 500
	c.stock.steel = 50
	ok(sim.command(guest, "forge", {"id": "scales", "ability": "bleed"}).begins_with("The host is asked") and not c.forged.has("scales"), "a guest's forging waits for the host where the host wants that")
	sim.command(1, "spend_answer", {"id": sim.state.asks[0].id, "ok": true})
	ok(c.forged.get("scales") == {"bleed": 1}, "and happens after the yes")
	var again := Sim.new(1)
	ok(again.from_save(JSON.parse_string(JSON.stringify(sim.to_save()))) if sim.to_save() is Dictionary else again.from_save(sim.to_save()), "a save loads")
	ok(Forge.on(again.state.companies[cid], "edge") == Forge.on(c, "edge") and Forge.on(c, "edge").size() == 3, "with everything on it")
	var old: Variant = sim.to_save()
	c.erase("forged")
	var older := Sim.new(1)
	ok(older.from_save(sim.to_save()) and older.state.companies[cid].forged == {}, "a save from before the forge gets an empty one")
	ok(old != null and Sim.look(older.state, pid).forged == {}, "and players see it")


func magic() -> void:
	print("-- magic items")
	ok(Forge.fits("free", "globe") and Forge.fits("reload", "scales") and not Forge.fits("reload", "globe") and not Forge.fits("echo", "sabre") and Forge.fits("bleed", "globe"), "what fits a magic item")
	for id: String in ["ledger", "globe", "scales", "magnet"]:
		var f := Gear.made_for(id)
		var g := forged(f, id, {"echo": 3})
		var x := still(g, "crawler", FAR, 99999.0)
		g.sim.foes.damage(x, 100.0, 1, 0.0, "spell", {"item": id})
		var once := lost(g, x, 99999.0)
		run(g, 0.9)
		var twice := lost(g, x, 99999.0)
		ok(is_equal_approx(twice, once * 1.3), "%s: Echo hurts it once more, %.0f and then %.0f" % [id, once, twice - once])
	# a gun-slot one: every fourth use leaves the charge in, and the host agrees
	var g := forged("blade", "scales", {"free": 3})
	still(g, "crawler", FAR, 99999.0)
	for i in 4:
		run(g, 0.05, {"shoot": true, "shoot_hit": true, "aim": FAR})
		run(g, 0.8, {"aim": FAR})
	ok(g.f.mag == g.f.mag_max - 3 and int(g.sim.foes.mags[1].n) == g.f.mag, "Free cast: four uses, three charges (%d of %d left, the host says %d)" % [g.f.mag, g.f.mag_max, g.sim.foes.mags[1].n])
	# a second-hand one: no stamina
	g = forged("gun", "ledger", {"free": 3})
	still(g, "crawler", FAR, 99999.0)
	var spent := []
	for i in 5:
		run(g, 1.5, {"aim": FAR})
		g.f.stamina = g.f.max_stamina
		tick(g, {"attack": true, "attack_hit": true, "aim": FAR})
		spent.append(g.f.stamina < g.f.max_stamina)
		run(g, 0.6, {"aim": FAR})
	ok(spent == [true, true, true, false, true], "and four uses of the ledger, three times stamina: %s" % [spent])


func shop() -> Array:
	var sim := Sim.new(4)
	sim.set_mode("together")
	var cid := sim.add_company("Acme", false, "")
	var pid := sim.add_player(cid, "Ann", "", "blade")
	var c: Dictionary = sim.state.companies[cid]
	c.cash = 100000.0
	for good: String in ["steel", "parts", "fuel", "crystal", "essence", "voidglass"]:
		c.stock[good] = 200
	sim.state.fighters[pid] = {"x": 30.0, "y": 30.0, "down": false}
	sim.state.builds[900] = {"cid": cid, "kind": "armory", "x": 15, "y": 14, "level": 0, "short": "", "w": 0.0, "hp": 340.0, "on": true}
	return [sim, cid, pid, c]


func found() -> void:
	print("-- found weapons")
	var s := shop()
	var sim: Sim = s[0]
	var pid: int = s[2]
	var c: Dictionary = s[3]
	c.items = [{"id": 50, "base": "edge", "tier": 3, "traits": ["vampiric", "litigious", "catered"]}, {"id": 51, "base": "sabre", "tier": 0, "traits": ["catered"]}]
	c.forged = {"sabre": {"stun": 3}}
	var put := func(item: int, a: String, over := "") -> String: return sim.command(pid, "forge", {"item": item, "ability": a, "over": over})
	ok(put.call(51, "bleed") == "" and c.items[1].forged == {"bleed": 1} and c.items[1].traits == ["catered"] and c.forged == {"sabre": {"stun": 3}}, "one trait and one free place: the ability goes there, the plain sabre keeps its own")
	ok(put.call(51, "burn").begins_with("No room") and put.call(99, "burn") != "" and put.call(50, "bleed").begins_with("No room") and put.call(50, "bleed", "junk").begins_with("No room"), "three traits leave no room")
	var essence: int = c.stock.essence
	ok(put.call(50, "bleed", "litigious") == "" and c.items[0].traits == ["vampiric", "catered"] and c.items[0].forged == {"bleed": 1} and c.stock.essence == essence - 18, "unless one goes, for essence")
	ok(put.call(50, "bleed", "vampiric") == "" and c.items[0].traits.size() == 2 and c.items[0].forged.bleed == 2, "the next level takes no trait")
	var glass: int = c.stock.voidglass
	ok(put.call(50, "bleed") == "" and c.stock.voidglass == glass - 2, "the last level of a legendary one takes voidglass")
	var p: Dictionary = sim.state.players[pid]
	ok(Forge.on(Sim.look(sim.state, pid), "sabre") == {"stun": 3}, "the plain one in hand")
	p.item = 51
	var look := Sim.look(sim.state, pid)
	var f := Fighter.new(pid, look)
	ok(Forge.on(look, "sabre") == {"bleed": 1} and is_equal_approx(Forge.sharp(look, "sabre"), 1.05) and f.forged.sabre == {"bleed": 1}, "the found one in hand: its own counts")
	var steel: int = c.stock.steel
	p.item = 0
	ok(sim.command(pid, "item_scrap", {"id": 51}) == "" and c.stock.steel == steel + 4, "broken up: half of what was forged on it comes back")
	var again := Sim.new(1)
	ok(again.from_save(JSON.parse_string(JSON.stringify(sim.to_save()))) and Forge.of(again.state.companies[s[1]], "edge", again.state.companies[s[1]].items[0]) == {"bleed": 3}, "and it is saved")


func honed() -> void:
	print("-- an old save with honing")
	var s := shop()
	var c: Dictionary = s[3]
	c["hone"] = {"sabre": 2, "edge": 5, "gone": 1}
	var cash: float = c.cash
	var had: Dictionary = c.stock.duplicate()
	var again := Sim.new(1)
	ok(again.from_save(JSON.parse_string(JSON.stringify(s[0].to_save()))), "loads")
	var now: Dictionary = again.state.companies[s[1]]
	var want := 0.0
	for one: Array in [["sabre", 2], ["edge", 5], ["gone", 1]]:
		for i: int in one[1]:
			want += roundi((600.0 + float(Gear.WEAPONS.get(one[0], {}).get("cost", 0)) * 0.6) * pow(1.9, i) / 50.0) * 50
	ok(is_equal_approx(now.cash - cash, want) and not now.has("hone") and now.stock.steel == had.steel + 8 + 16 + 8 + 16 + 8 and now.stock.parts == had.parts + 27 and now.stock.crystal == had.crystal + 54, "$%d and the materials come back" % roundi(want))
	var third := Sim.new(1)
	ok(third.from_save(JSON.parse_string(JSON.stringify(again.to_save()))) and is_equal_approx(third.state.companies[s[1]].cash, now.cash), "once")
