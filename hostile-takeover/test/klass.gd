extends SceneTree
## The class picked at the start, the game's name and the save folder, and whose character bonus counts.
## godot --headless --path . -s test/klass.gd            rules, a host with two guests over localhost (port 24691), nothing saved
## The save folder after the rename, with files written by version 5.2 under the game's first name (test/klass_old_save.json, klass_old_settings.cfg):
##   X=$(mktemp -d); D="$X/godot/app_userdata/Hostile Takeover"; mkdir -p "$D"
##   cp test/klass_old_save.json "$D/hostile-takeover-5.json"; cp test/klass_old_settings.cfg "$D/settings.cfg"
##   XDG_DATA_HOME=$X godot --headless --path . -s test/klass.gd -- folder

const PORT := 24691
const DT := 1.0 / 30.0
const OLD_FOLDER := "Hostile Takeover"      # the game's first name: its folder holds every save made so far
const OLD_SETTINGS := {"shake": 0.35, "fights": "hard"}      # what klass_old_settings.cfg was written with

var bad := 0


func ok(yes: bool, what: String) -> void:
	print("ok   " if yes else "FAIL ", what)
	bad += 0 if yes else 1


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	if "folder" in OS.get_cmdline_user_args():
		_folder()
	else:
		_data()
		_starts()
		_tricks()
		_swap()
		_stored()
		_ranks()
		_own_tricks()
		_change()
		_drop_and_make()
		_hand()
		_old_save()
		_perks()
		_one_pick()
		_versus()
		await _net()
	print("klass: ", "all fine" if bad == 0 else "%d FAILED" % bad)
	quit(bad)


func _fresh(ceo := "mage", klass := "") -> Sim:
	var sim := Sim.new(7)
	sim.set_mode("together")
	var cid := sim.add_company("Acme", false, ceo)
	sim.add_player(cid, "Ann", ceo, klass)
	return sim


func _run(sim: Sim, seconds: float) -> void:
	for i in int(seconds / DT):
		sim.step(DT)


## A fighter for that player, standing at headquarters, known to the rules.
func _fighter(sim: Sim, pid: int) -> Fighter:
	var f := Fighter.new(pid, Sim.look(sim.state, pid))
	f.pos = sim.hq_pos(Sim.firm(sim.state, pid)) + Vector2(3, 3)
	sim.state.fighters[pid] = f.to_net()
	return f


## Does this player hold exactly what the class starts with?
func _holds(st: Dictionary, pid: int, f: String) -> bool:
	var p: Dictionary = st.get("players", {}).get(pid, {})
	var s: Dictionary = Gear.STARTERS[f]
	var c: Dictionary = st.companies[Sim.firm(st, pid)]
	return not p.is_empty() and p.weapon == (s.weapon if s.weapon != "" else "pipe") and p.get("gun", "") == s.gun and p.kit == s.kit and p.get("pick", "") == f \
		and (s.weapon in c.owned_gear or s.weapon in ["", "pipe"]) and (s.gun == "" or s.gun in c.owned_gear)


func _data() -> void:
	ok(Gear.STARTERS.keys() == Gear.FAMILIES.keys(), "one starting set for each class")
	var fine := true
	for f: String in Gear.STARTERS:
		var s: Dictionary = Gear.STARTERS[f]
		fine = fine and s.kit.size() == 2 and s.kit.all(func(id: String) -> bool: return Gear.KIT[id].family == f) and (Gear.WEAPONS.has(s.weapon) or Gear.GUNS.has(s.gun))
		fine = fine and s.play != "" and s.start != "" and s.four != ""
	ok(fine, "each has a weapon or a gun, two items of its own family and its lines for the card")
	ok(Gear.starter_line("blade") == "Steel sabre, Scales of justice, Whetted edge, Parrying guard" and Gear.starter_line("gun") == "Severance pistol, %s, Long sight, Quick spring" % Gear.WEAPONS.ball.title
		and Gear.starter_line("blast") == "Severance Package, Cursed briefcase, Short fuse, Satchel", "the main weapon first, and ammo only with a gun that needs it")
	ok(Gear.STARTERS.values().all(func(s: Dictionary) -> bool: return Gear.WEAPONS[s.weapon].get("magic", false) or Gear.WEAPONS[s.weapon].dmg * (1.0 + Gear.own_part(Gear.WEAPONS[s.weapon].klass, s.weapon)) * Gear.WEAPONS[s.weapon].speed >= Gear.WEAPONS.sabre.dmg * Gear.WEAPONS.sabre.speed * 0.85), "no class starts with a much weaker blade than the Steel sabre")
	ok(Gear.KIT_MOST == SimSiege.KIT_SLOTS and Gear.KIT_SAME_MOST == SimSiege.KIT_SAME, "the kit limits are the siege's")


func _starts() -> void:
	for f: String in Gear.STARTERS:
		var sim := _fresh("mage", f)
		var st := sim.state
		ok(_holds(st, 1, f), "a new %s holds %s" % [Gear.FAMILIES[f].title, Gear.starter_line(f)])
		var k := Gear.kit_stats(st.players[1].kit)
		ok({"blade": k.mark, "gun": k.pin, "blast": k.charge and k.burst, "engineer": k.turrets == 1, "medic": k.triage, "mage": k.chill}[f], "and two items wake the class's first trick")
		var fighter := _fighter(sim, 1)
		ok(fighter.weapon == (Gear.STARTERS[f].weapon if Gear.STARTERS[f].weapon != "" else "pipe") and fighter.gun == Gear.STARTERS[f].gun, "the fighter carries it")
	var gun := _fresh("mage", "gun")
	ok(int(gun.state.companies[1].stock.get("ammo", 0)) == Gear.START_AMMO and _fighter(gun, 1).mag > 0, "a Gunner brings ammo and a loaded pistol")
	var none := _fresh("mage")
	ok(none.state.players[1].weapon == "pipe" and none.state.players[1].kit.is_empty() and none.state.players[1].pick == Gear.PICK_NONE and not Gear.pick_open(none.state.players[1]),
		"a seat without a class gets the lead pipe and is never asked")
	ok(none.command(1, "klass_pick", {"id": "blade"}) != "" and none.state.players[1].weapon == "pipe", "and cannot pick later")
	var odd := _fresh("mage", "wizard")
	ok(odd.state.players[1].pick == Gear.PICK_NONE and odd.state.players[1].kit.is_empty(), "a class that does not exist is no class")
	var two := _fresh("mage", "blade")
	var p2 := two.add_player(1, "Bob", "mage", "blade")
	ok(_holds(two.state, p2, "blade") and two.state.companies[1].owned_gear.count("sabre") == 1, "two of the same class is allowed")
	var d := two.to_save()
	var back := Sim.new(1)
	ok(back.from_save(JSON.parse_string(JSON.stringify(d))) and _holds(back.state, 1, "blade") and back.state.players[1].has("pick"), "the pick and the set survive a save")


## The first trick of each class, played for real against a creature.
func _tricks() -> void:
	# Swordsman: a parry marks
	var sim := _fresh("mage", "blade")
	_fighter(sim, 1)
	_run(sim, 0.5)
	var at: Vector2 = sim.hq_pos(1) + Vector2(5, 3)
	var fid: int = sim.foes.spawn("brute", at, 0)
	var d: Dictionary = sim.state.foes[fid]
	d.act = "attack"
	d.act_t = 0.5
	d.atk = Attacks.make("swipe", at, PI, 7)
	sim.foes.from_fighter(1, {"kind": "parry", "fid": fid, "seq": 7})
	ok(float(d.get("mark", 0.0)) > 5.0, "Swordsman: the first parry marks the creature (%.1f s)" % float(d.get("mark", 0.0)))
	# Gunner: a bullet pins
	sim = _fresh("mage", "gun")
	var f := _fighter(sim, 1)
	_run(sim, 0.5)
	at = f.pos + Vector2(5, 0)
	fid = sim.foes.spawn("brute", at, 0)
	d = sim.state.foes[fid]
	d.act = "roar"
	d.act_t = -999.0
	d.hp = 5000.0
	d.max = 5000.0
	var pinned := 0.0
	for k in 60:
		var input := {"aim": Vector2(d.x, d.y), "ammo": int(sim.state.companies[1].stock.get("ammo", 0)), "state": sim.state}
		if k == 0:
			input["shoot_hit"] = true
		for e: Dictionary in f.step(1.0 / 60.0, input, sim.state.foes, Callable(), sim.state.zones, sim.state.shots):
			if e.kind != "fx":
				sim.foes.from_fighter(1, e)
		sim.state.fighters[1] = f.to_net()
		if k % 2 == 1:
			sim.foes.step(DT)
		pinned = maxf(pinned, float(d.get("pin", 0.0)))
	ok(pinned > 0.5 and d.hp < d.max, "Gunner: the first bullet pins the creature (%.1f s)" % pinned)
	# Explosives expert: a roll leaves a charge
	sim = _fresh("mage", "blast")
	f = _fighter(sim, 1)
	_run(sim, 0.5)
	var net := f.to_net()
	net["act"] = "roll"
	sim.state.fighters[1] = net
	sim.foes.step(DT)
	var charges: Array = sim.state.zones.filter(func(z: Dictionary) -> bool: return z.get("kind", "") == "charge" and int(z.get("cid", 0)) == 1)
	ok(charges.size() == 1, "Explosives expert: the first roll leaves a charge")
	ok(Gear.kit_stats(sim.state.players[1].kit).burst, "and heavy blows burst")


## 5.7: the pick is the class. Swapping every item does not change it.
func _swap() -> void:
	var sim := _fresh("mage", "blast")
	_fighter(sim, 1)
	var c: Dictionary = sim.state.companies[1]
	var p: Dictionary = sim.state.players[1]
	for id: String in ["edge", "guard", "plate"]:
		c.stock["k_" + id] = 2
	ok(sim.command(1, "kit_drop", {"slot": 0}) == "" and sim.command(1, "kit_drop", {"slot": 0}) == "" and p.kit.is_empty() and int(c.stock.get("k_fuse", 0)) == 1, "the starting items can be put back in storage, at headquarters")
	ok(Gear.klass_of(p) == "blast" and Gear.standing(p).rank == 0, "with nothing carried you are still an Explosives expert, at rank 0")
	var said := ""
	for id: String in ["edge", "edge", "guard", "guard"]:
		said += sim.command(1, "kit_take", {"id": id})
	var k := Gear.perks(p)
	ok(said == "" and Gear.klass_of(p) == "blast" and p.klass == "blast" and Gear.klass(p.kit).id == "blade", "four blade items do NOT make an Explosives expert a Swordsman: %s %s" % [p.kit, said])
	ok(not k.mark and not k.sweep and k.rank == 0 and is_equal_approx(k.melee, 0.12) and is_equal_approx(k.parry_sta, 20.0), "another class's items keep their numbers and give no powers: %s" % [k])
	ok(p.pick == "blast", "and the pick is what it was")
	ok(sim.command(1, "equip", {"id": "pipe"}) == "" and p.weapon == "pipe", "weapons swap as before")


## The class is stored on the player, and everything reads that one field.
func _stored() -> void:
	for f: String in Gear.STARTERS:
		var sim := _fresh("mage", f)
		var p: Dictionary = sim.state.players[1]
		var fighter := _fighter(sim, 1)
		_run(sim, 0.1)
		var moves: GDScript = load("res://combat/moves.gd")
		ok(p.klass == f and Gear.klass_of(p) == f and Gear.klass_of(Sim.look(sim.state, 1)) == f and fighter.klass == f and fighter.to_net().klass == f and moves.klass(sim.foes, 1) == f,
			"%s: stored on the player, and the look, the fighter and the host's moves all read it" % Gear.FAMILIES[f].title)
		p.kit = ["plate", "plate", "edge", "edge"] if f != "blade" else ["drum", "drum", "sight", "sight"]      # a kit that used to name another class
		fighter.step(DT, {"state": sim.state}, {}, Callable())
		ok(Gear.klass_of(p) == f and fighter.klass == f and moves.klass(sim.foes, 1) == f and sim.foes.kit(1).klass == f and sim.foes.kit(1).rank == 0, "and a kit full of another class's items changes none of them")
		var back := _again(sim)
		ok(back.state.players[1].klass == f, "it is in the save")
	# a save from before 5.7: no "klass" on the player
	var old := _fresh("mage", "gun")
	old.state.players[1].erase("klass")
	old.state.players[1].kit = ["edge", "edge", "guard", "guard"]
	old = _again(old)
	ok(old.state.players[1].klass == "gun", "a save without the field takes the class from the pick, whatever is carried")
	old = _fresh("mage")
	old.state.players[1].erase("klass")
	old.state.players[1].pick = Gear.PICK_KEEP
	old.state.players[1].kit = ["fuse", "satchel", "edge"]
	old = _again(old)
	ok(old.state.players[1].klass == "blast", "or, with no pick, once from what the kit made them")
	old.state.players[1].kit = ["edge", "edge", "guard", "guard"]
	old = _again(old)
	ok(old.state.players[1].klass == "blast" and Gear.klass_of(old.state.players[1]) == "blast", "and then it is stored: the next load does not derive it again")
	var none := _fresh("mage")
	ok(none.state.players[1].klass == "" and Gear.klass_of(none.state.players[1]) == "", "a seat without a class has none")
	_fighter(none, 1)
	none.state.companies[1].stock["k_sight"] = 2
	none.state.companies[1].stock["k_drum"] = 2
	ok(none.command(1, "kit_take", {"id": "sight"}) == "" and none.state.players[1].klass == "" and none.command(1, "kit_take", {"id": "drum"}) == "" and none.state.players[1].klass == "gun",
		"such a seat becomes the class of its first two items of one kind, once")
	var bare := {"kit": ["edge", "edge", "guard", "guard"]}
	ok(Gear.klass_of(bare) == "blade" and Gear.perks(bare).sweep, "a bare look without the field (versus, old tests) is still named by its kit")


## Rank 1, 2 and 3 switch on what they should, for each class, and nothing else.
func _ranks() -> void:
	ok(Gear.RANK_ITEMS == [2, 4, 6] and Gear.rank_for(0) == 0 and Gear.rank_for(1) == 0 and Gear.rank_for(2) == 1 and Gear.rank_for(3) == 1 and Gear.rank_for(4) == 2 and Gear.rank_for(5) == 2 and Gear.rank_for(6) == 3,
		"rank 1 is two items of your class, rank 2 four, rank 3 all six")
	var all := {"blade": ["edge", "guard", "plate", "edge", "guard", "plate"], "gun": ["sight", "spring", "drum", "sight", "spring", "drum"], "blast": ["fuse", "satchel", "powder", "fuse", "satchel", "powder"]}
	var first := {"blade": ["mark"], "gun": ["pin"], "blast": ["charge", "burst"]}
	var second := {"blade": ["sweep"], "gun": ["quick"], "blast": ["chain"]}
	var powers := ["mark", "sweep", "pin", "quick", "charge", "burst", "chain"]
	for f: String in all:
		for n: int in [0, 1, 2, 3, 4, 5, 6]:
			var p := {"klass": f, "kit": all[f].slice(0, n)}
			var k := Gear.perks(p)
			var want := {}
			for w: String in first[f]:
				want[w] = n >= 2
			for w: String in second[f]:
				want[w] = n >= 4
			if f == "blast":
				want["charge"] = n >= 1      # one blast item already leaves the roll charge
			var fine := int(k.rank) == Gear.rank_for(n) and int(Gear.standing(p).rank) == Gear.rank_for(n)
			for w: String in powers:
				fine = fine and bool(k[w]) == bool(want.get(w, false))
			fine = fine and is_equal_approx(float(k.get("ult", 0.0)), 0.25 if n >= 6 else 0.0) and is_equal_approx(Gear.carried(p, "ult"), 0.25 if n >= 6 else 0.0)
			ok(fine, "%s with %d item%s: rank %d, %s" % [Gear.FAMILIES[f].title, n, "" if n == 1 else "s", int(k.rank), powers.filter(func(w: String) -> bool: return k[w])])
		# rank 3 in the fighter and on the host
		var three := Fighter.new(1, {"klass": f, "kit": all[f], "weapon": "sabre", "gun": "pistol"})
		var two := Fighter.new(1, {"klass": f, "kit": all[f].slice(0, 5), "weapon": "sabre", "gun": "pistol"})
		three.ult = 0.0
		two.ult = 0.0
		three._fill(10.0)
		two._fill(10.0)
		ok(is_equal_approx(three.ult, 12.5) and is_equal_approx(two.ult, 10.0), "%s rank 3: the ultimate fills 25%% faster (%.1f against %.1f)" % [Gear.FAMILIES[f].title, three.ult, two.ult])
		var sim := _fresh("mage", f)
		sim.state.players[1].kit = all[f].duplicate()
		_fighter(sim, 1)
		_run(sim, 0.1)
		var hard := Arsenal.stat(sim.foes, 1, "ult")
		sim.state.players[1].kit = all[f].slice(0, 5)
		ok(is_equal_approx(hard, 0.25) and is_equal_approx(Arsenal.stat(sim.foes, 1, "ult"), 0.0), "and the host makes it hit 25%% harder (the number every ultimate multiplies by: %.2f)" % hard)
	# the other classes' items in a full kit
	var mixed := Gear.perks({"klass": "gun", "kit": ["sight", "spring", "edge", "edge", "guard", "guard"]})
	ok(mixed.pin and not mixed.quick and not mixed.mark and not mixed.sweep and mixed.rank == 1 and is_equal_approx(mixed.melee, 0.12) and is_equal_approx(mixed.gun, 0.08),
		"a Gunner with four blade items: rank 1, the pin, the blade items' numbers, and none of the Swordsman's powers")
	ok(Gear.next_item({"klass": "blade", "kit": ["edge", "guard"]}) == "plate" and Gear.next_item({"klass": "blade", "kit": ["edge", "guard", "plate"]}) == "edge"
		and Gear.next_item({"klass": "gun", "kit": ["sight", "spring"]}) == "drum" and Gear.next_item({"klass": "blast", "kit": all.blast}) == "" and Gear.next_item({"klass": "", "kit": []}) == "",
		"one next item: the one of your class you carry fewest of, none with all six")
	var cost := {}
	for f: String in all:
		var p := {"klass": f, "kit": Gear.STARTERS[f].kit.duplicate()}
		var sums := []
		for r in 2:
			var sum := 0
			for i in 2:
				var id := Gear.next_item(p)
				for g: String in Gear.KIT[id]["in"]:
					sum += int(Gear.KIT[id]["in"][g])
				p.kit.append(id)
			sums.append(sum)
		cost[f] = sums
	ok(cost == {"blade": [14, 14], "gun": [4, 4], "blast": [14, 14]}, "each rank costs what the plan says: 14 steel, 4 machine parts, 14 fuel: %s" % [cost])


## Each class's first trick raises that class's OWN damage (it did nothing for a Swordsman or a Gunner alone).
func _own_tricks() -> void:
	var own := {"blade": ["mark", ["melee", "heavy", "ult"]], "gun": ["pin", ["gun"]], "blast": ["crack", ["melee", "heavy", "blast"]]}
	for f: String in own:
		var sim := _fresh("mage", f)
		_fighter(sim, 1)
		_run(sim, 0.3)
		var fid: int = sim.foes.spawn("brute", sim.hq_pos(1) + Vector2(6, 3), 0)
		var d: Dictionary = sim.state.foes[fid]
		d.hp = 50000.0
		d.max = 50000.0
		var said := []
		var fine := true
		for how: String in own[f][1]:
			d.erase(own[f][0])
			var before: float = d.hp
			sim.foes.hurt(fid, 100.0, 1, 0.0, how)
			var plain: float = before - d.hp
			sim.foes.brand(fid, own[f][0], 1)
			if f == "blast" and how == "blast":      # their own blasts set the crack; the crack is for the blows that follow
				fine = fine and float(d.get("crack", 0.0)) > 0.0
				continue
			before = d.hp
			sim.foes.hurt(fid, 100.0, 1, 0.0, how)
			fine = fine and float(d.get(own[f][0], 0.0)) > 0.0 and plain > 0.0 and is_equal_approx((before - d.hp) / plain, 1.0 + Gear.KIT_TUNE.bonus)
			said.append("%s %.0f -> %.0f" % [how, plain, before - d.hp])
		ok(fine, "%s: the %s raises their own damage by a quarter: %s" % [Gear.FAMILIES[f].title, own[f][0], ", ".join(said)])
	var same := true
	for m: String in Gear.EXPOSES:
		same = same and is_equal_approx(Gear.marked({m: 1.0}), 1.0 + Gear.KIT_TUNE.bonus) and is_equal_approx(Gear.marked({m: 1.0, "pin": 1.0, "cold": 2.0}), 1.0 + Gear.KIT_TUNE.bonus)
	ok(same and Gear.EXPOSES.size() == 6 and Gear.marked({"slow": 3.0}) == 1.0, "exposed is one thing, whichever class did it, and two of them do no more than one")
	# the pin slows a boss too, by a share
	var sim := _fresh("mage", "gun")
	_fighter(sim, 1)
	ok(Gear.KIT_TUNE.pin_boss > 0.0 and Gear.KIT_TUNE.pin_boss < 1.0, "a boss feels %d%% of the pin's slow" % roundi(Gear.KIT_TUNE.pin_boss * 100.0))
	var walked := {}
	for kind: String in ["brute", "warden"]:
		for pin: bool in [false, true]:
			seed(11)
			var g := _fresh("mage", "gun")
			var f := _fighter(g, 1)
			_run(g, 0.3)
			var at: Vector2 = f.pos + Vector2(30 if kind == "brute" else 11, 0)
			var fid: int = g.foes.spawn(kind, at, 0)
			var d: Dictionary = g.state.foes[fid]
			d.hp = 90000.0
			d.max = 90000.0
			var moved := 0.0
			var acts := {}
			g.foes.hurt(fid, 1.0, 1, 0.0, "gun")      # it knows who to come for
			if kind == "warden":
				g.state.boss = fid
			for i in 360:
				if pin:
					d["pin"] = 2.0
				var was := Vector2(d.x, d.y)
				g.state.fighters[1] = f.to_net()
				g.foes.step(DT)
				acts[d.act] = true
				if d.atk.is_empty():
					moved = maxf(moved, was.distance_to(Vector2(d.x, d.y)))
			if moved == 0.0:
				print("     (", kind, " never walked: ", acts.keys(), ")")
			walked["%s%s" % [kind, " pinned" if pin else ""]] = moved / DT
	ok(walked.brute > 0.0 and absf(walked["brute pinned"] / walked.brute - (1.0 - Gear.KIT_TUNE.pin_slow)) < 0.03, "a pinned brute walks 30%% slower (%.2f against %.2f m a second)" % [walked["brute pinned"], walked.brute])
	ok(walked.warden > 0.0 and absf(walked["warden pinned"] / walked.warden - (1.0 - Gear.KIT_TUNE.pin_slow * Gear.KIT_TUNE.pin_boss)) < 0.03, "a pinned boss walks 15%% slower (%.2f against %.2f m a second)" % [walked["warden pinned"], walked.warden])


## Changing class: only at headquarters, free, the old items go into storage, the starting set of a class comes once.
func _change() -> void:
	var sim := _fresh("mage", "gun")
	var f := _fighter(sim, 1)
	var p: Dictionary = sim.state.players[1]
	var c: Dictionary = sim.state.companies[1]
	var cash: float = c.cash
	f.pos = sim.hq_pos(1) + Vector2(40, 0)
	sim.state.fighters[1] = f.to_net()
	ok(sim.command(1, "klass_change", {"id": "blade"}) == SimSiege.KLASS_FAR and p.klass == "gun" and SimSiege.can_change(sim.state, 1) != "", "away from headquarters: %s" % SimSiege.KLASS_FAR)
	f.pos = sim.hq_pos(1) + Vector2(3, 3)
	sim.state.fighters[1] = f.to_net()
	ok(sim.command(1, "klass_change", {"id": "wizard"}) != "" and sim.command(1, "klass_change", {"id": "gun"}) != "" and p.klass == "gun", "no such class, and not the one you are")
	sim.drain_events()
	ok(SimSiege.can_change(sim.state, 1) == "" and sim.command(1, "klass_change", {"id": "blade"}) == "" and p.klass == "blade" and p.kit == ["edge", "guard"] and int(c.stock.get("k_sight", 0)) == 1 and int(c.stock.get("k_spring", 0)) == 1,
		"at headquarters a Gunner becomes a Swordsman: the gun items go into storage, the two blade items come: %s" % [p.kit])
	ok(c.cash == cash and "sabre" in c.owned_gear and p.weapon == "sabre" and p.gun == "scales" and p.pick == "gun", "it is free, and the weapons of the new class come into their hands")
	ok(sim.drain_events().any(func(e: Dictionary) -> bool: return e.kind == "klass" and e.what == "change" and e.id == "blade" and e.was == "gun" and int(e.pid) == 1), "and everybody is told")
	ok(sim.command(1, "klass_change", {"id": "gun"}) == "" and p.klass == "gun" and p.kit == ["sight", "spring"] and int(c.stock.get("k_edge", 0)) == 1 and int(c.stock.get("k_guard", 0)) == 1,
		"changing back picks the old items up from storage: %s" % [p.kit])
	var made := 0
	for i in 3:
		sim.command(1, "klass_change", {"id": "blade"})
		sim.command(1, "klass_change", {"id": "gun"})
	for id: String in Gear.KIT:
		made += int(c.stock.get("k_" + id, 0)) + p.kit.count(id)
	ok(made == 4, "back and forth makes nothing new: %d items in all" % made)
	ok(_again(sim).state.players[1].had.size() == 2, "what was handed out is in the save")
	var vs := Sim.new(3)
	var a := vs.add_company("A", false, "mage")
	ok(vs.command(a, "klass_change", {"id": "blade"}) == "Not in this mode" and vs.command(a, "klass_make", {}) == "Not in this mode", "versus: no class to change or to make for")
	# practice: no headquarters to walk to
	var pr := _fresh("mage")
	pr.hid["practice"] = true
	ok(pr.command(1, "klass_change", {"id": "blast"}) == "" and pr.state.players[1].klass == "blast" and pr.state.players[1].kit == ["fuse", "satchel"], "a practice fight gives the class picked on its page, with the two starting items")


## An item goes back only where one can be taken, and "Make this" sets a factory to ONE of the next item.
func _drop_and_make() -> void:
	var sim := _fresh("mage", "blade")
	var f := _fighter(sim, 1)
	var p: Dictionary = sim.state.players[1]
	var c: Dictionary = sim.state.companies[1]
	f.pos = sim.hq_pos(1) + Vector2(40, 0)
	sim.state.fighters[1] = f.to_net()
	ok(sim.command(1, "kit_drop", {"slot": 0}) == SimSiege.KIT_FAR and p.kit.size() == 2, "in the field an item cannot be put down: %s" % SimSiege.KIT_FAR)
	f.pos = sim.hq_pos(1) + Vector2(3, 3)
	sim.state.fighters[1] = f.to_net()
	var plan := SimSiege.make_plan(sim.state, 1)
	ok(plan.id == "plate" and plan.fix == "build" and sim.command(1, "klass_make", {}) == plan.why and plan.why.contains("factory"), "no factory: %s" % plan.why)
	var at: Dictionary = {}
	for h: Dictionary in Checks.help_cells(sim.state, sim.world, 1, "factory"):
		if not h.has("land"):
			at = h
			break
	c.cash = 99999.0
	c["free"] = {"factory": 1}
	ok(not at.is_empty() and sim.command(1, "build", {"kind": "factory", "x": at.x, "y": at.y}) == "", "(a factory is built)")
	var bid: int = sim.build_at(at.x, at.y)
	var b: Dictionary = sim.state.builds[bid]
	var was := String(b.make)
	c.stock.steel = 0
	plan = SimSiege.make_plan(sim.state, 1)
	ok(plan.fix == "goods" and plan.why == "Storage has 0 steel. It takes 8" and sim.command(1, "klass_make", {}) == plan.why, "short of goods: %s" % plan.why)
	c.stock.steel = 20
	sim.drain_events()
	ok(SimSiege.make_plan(sim.state, 1).why == "" and sim.command(1, "klass_make", {}) == "" and (b.make == "k_plate" or b.next == "k_plate"), "Make this sets the factory to the Braced plate")
	ok(SimSiege.make_plan(sim.state, 1).fix == "wait" and sim.command(1, "klass_make", {}) != "", "and a second press says it is being made")
	c.pow_made = 99
	var ready := []
	var t := 0.0
	while ready.is_empty() and t < 60.0:
		sim.state.fighters[1] = f.to_net()
		sim.step(DT)
		t += DT
		ready = sim.drain_events().filter(func(e: Dictionary) -> bool: return e.kind == "kit" and e.what == "ready")
	ok(ready.size() == 1 and int(ready[0].pid) == 1 and ready[0].text == "Braced plate ready. Take it at headquarters or the siege camp" and int(c.stock.get("k_plate", 0)) == 1,
		"after %.0f s: %s" % [t, ready[0].text if not ready.is_empty() else "nothing"])
	_run(sim, 1.0)
	ok(String(b.next if b.next != "" else b.make) == was and not b.has("kit_for"), "the factory made one and went back to %s" % was)
	plan = SimSiege.make_plan(sim.state, 1)
	ok(plan.fix == "take" and Guide.klass_step(sim.state, 1).get("fix", "") == "take", "the page and the guide now say: take it")
	sim.drain_events()
	ok(sim.command(1, "kit_take", {"id": "plate"}) == "" and Guide.klass_step(sim.state, 1).is_empty() and Gear.standing(p).n == 3, "taken: the guide's class step is done")
	sim.state.fighters[1] = f.to_net()
	c.stock["k_edge"] = 1
	sim.drain_events()
	ok(sim.command(1, "kit_take", {"id": "edge"}) == "" and Gear.standing(p).rank == 2, "(a fourth item)")
	var took: Array = sim.drain_events().filter(func(e: Dictionary) -> bool: return e.kind == "kit" and e.what == "take")
	ok(took.size() == 1 and int(took[0].get("rank", 0)) == 2 and String(took[0].get("text", "")) == "Rank 2. A parry strikes everything within 4 m. Try it once", "the fourth item says: %s" % took[0].get("text", ""))
	# a Gunner without machine parts: the factory makes them first
	sim = _fresh("mage", "gun")
	f = _fighter(sim, 1)
	c = sim.state.companies[1]
	c.cash = 99999.0
	c["free"] = {"factory": 1}
	for h: Dictionary in Checks.help_cells(sim.state, sim.world, 1, "factory"):
		if not h.has("land"):
			at = h
			break
	sim.command(1, "build", {"kind": "factory", "x": at.x, "y": at.y})
	c.pow_made = 99
	plan = SimSiege.make_plan(sim.state, 1)
	ok(plan.id == "drum" and plan.why == "" and plan.get("pre", "") == "parts" and int(plan.get("pre_n", 0)) == 2, "a Gunner has no machine parts, but steel and fuel: the factory can make 2 first")
	ok(sim.command(1, "klass_make", {}) == "", "Make this is accepted")
	ready = []
	t = 0.0
	while ready.is_empty() and t < 120.0:
		sim.state.fighters[1] = f.to_net()
		sim.step(DT)
		t += DT
		ready = sim.drain_events().filter(func(e: Dictionary) -> bool: return e.kind == "kit" and e.what == "ready")
	ok(ready.size() == 1 and int(c.stock.get("k_drum", 0)) == 1 and t < 60.0, "and the Drum magazine is ready %.0f s later" % t)


## A Gunner starts with the gun in the hand, and a saved game gives the hand back.
func _hand() -> void:
	var sim := _fresh("mage", "gun")
	var f := _fighter(sim, 1)
	ok(f.hand == "gun" and f.to_net().hand == "gun", "a new Gunner has the pistol up, not the pipe")
	for k: String in Gear.FAMILIES:
		ok(_fighter(_fresh("mage", k), 1).hand == Gear.main_hand(k), "%s: the %s" % [Gear.FAMILIES[k].title, Gear.main_hand(k)])
	f.hand = "blade"
	sim.state.fighters[1] = f.to_net()
	var back := _again(sim)
	ok(back.state.players[1].get("hand", "") == "blade" and _fighter(back, 1).hand == "blade", "a Gunner who saved with the pipe up loads with the pipe up")
	var sw := _fresh("mage", "blade")
	sw.state.players[1].gun = "pistol"
	var g := _fighter(sw, 1)
	g.hand = "gun"
	sw.state.fighters[1] = g.to_net()
	back = _again(sw)
	ok(_fighter(back, 1).hand == "gun", "and a Swordsman who saved with a gun up loads with the gun up")
	back.state.players[1].gun = ""
	ok(_fighter(back, 1).hand == "blade", "no gun, no gun hand")


## A game saved before the class pick: the player has no "pick" at all.
func _old(weapon := "pipe", kit: Array = []) -> Sim:
	var sim := _fresh("mage")
	sim.state.players[1].erase("pick")
	sim.state.players[1].weapon = weapon
	sim.state.players[1].kit = kit
	if weapon != "pipe":
		sim.state.companies[1].owned_gear.append(weapon)
	var back := Sim.new(1)
	back.from_save(JSON.parse_string(JSON.stringify(sim.to_save())))
	return back


func _again(sim: Sim) -> Sim:
	var back := Sim.new(1)
	back.from_save(JSON.parse_string(JSON.stringify(sim.to_save())))
	return back


func _old_save() -> void:
	var sim := _old()
	var p: Dictionary = sim.state.players[1]
	ok(not p.has("pick") and Gear.pick_open(p) and p.weapon == "pipe", "an old save loads, and its player has not picked")
	ok(sim.command(1, "klass_pick", {"id": "later"}) == "" and p.has("pick") and Gear.pick_open(p), "shown once: the question is marked as asked and stays open")
	sim = _again(sim)
	p = sim.state.players[1]
	ok(p.has("pick") and Gear.pick_open(p), "after the next load it is not brought up again, but can still be answered")
	ok(sim.command(1, "klass_pick", {"id": "wizard"}) != "" and Gear.pick_open(p), "a class that does not exist is refused")
	ok(sim.command(1, "klass_pick", {"id": "gun"}) == "" and _holds(sim.state, 1, "gun") and int(sim.state.companies[1].stock.get("ammo", 0)) >= Gear.START_AMMO, "picking gives the same set a new player gets")
	ok(sim.command(1, "klass_pick", {"id": "blade"}) != "" and sim.state.players[1].weapon == "ball" and sim.state.players[1].kit.size() == 2, "only once")
	sim = _again(sim)
	ok(not Gear.pick_open(sim.state.players[1]) and sim.command(1, "klass_pick", {"id": "blade"}) != "", "and never again after a load")
	# keep what I have
	sim = _old("hammer", ["plate", "plate", "drum", "drum", "powder", "powder"])
	p = sim.state.players[1]
	ok(sim.command(1, "klass_pick", {"id": "keep"}) == "" and p.pick == Gear.PICK_KEEP and p.weapon == "hammer" and p.kit.size() == 6, "keep what I have changes nothing")
	ok(sim.command(1, "klass_pick", {"id": "blade"}) != "", "and is an answer too")
	# nothing in hand is taken away
	sim = _old("hammer", ["plate", "plate", "drum", "drum", "powder", "powder"])
	p = sim.state.players[1]
	var c: Dictionary = sim.state.companies[1]
	ok(sim.command(1, "klass_pick", {"id": "blade"}) == "" and p.weapon == "hammer" and "sabre" in c.owned_gear and p.kit.size() == 6 and int(c.stock.get("k_edge", 0)) == 1 and int(c.stock.get("k_guard", 0)) == 1,
		"a player with a better weapon and a full kit keeps both: the sabre is owned and the items wait in storage")
	# a friend who comes back to an old save picks on the join page
	sim = _old()
	var bob := sim.add_player(1, "Bob", "mage", "blade")
	sim.state.players[bob].erase("pick")
	sim.state.players[bob].kit = []
	sim.state.players[bob].weapon = "pipe"
	sim.state.players[bob].gun = ""
	sim = _again(sim)
	ok(not sim.state.players[bob].on and sim.add_player(1, "Bob", "mage", "blast") == bob and _holds(sim.state, bob, "blast"), "a friend's old seat takes the class from the join page")
	sim.drop_player(bob)
	ok(sim.add_player(1, "Bob", "mage", "gun") == bob and _holds(sim.state, bob, "blast"), "and coming back again changes nothing")


## K3: the Banker's and the Engineer's bonus count for whoever at the table picked them.
func _perks() -> void:
	var sim := _fresh("mage", "blade")
	var st := sim.state
	var c: Dictionary = st.companies[1]
	_run(sim, 1.0)
	var slow: float = Sim.speeds(st, 1).factory
	var work: float = Sim.speeds(st, 1).work
	var rate := SimFinance.rate(sim, 1)
	ok(not Sim.perk(st, 1, "engineer") and not Sim.perk(st, 1, "banker") and Sim.perk(st, 1, "mage"), "a mage alone has neither bonus")
	var cash: float = c.cash
	var eng := sim.add_player(1, "Eve", "engineer")
	ok(Sim.perk(st, 1, "engineer") and is_equal_approx(Sim.speeds(st, 1).factory, slow * 1.15) and is_equal_approx(Sim.speeds(st, 1).work, work * 1.15) and is_equal_approx(sim.fx(1, "factory"), slow * 1.15),
		"a guest Engineer makes the company work 15% faster")
	ok(is_equal_approx(c.cash, cash), "and brings no money")
	sim.drop_player(eng)
	ok(not Sim.perk(st, 1, "engineer") and is_equal_approx(sim.fx(1, "factory"), slow), "only while they are at the table")
	var bank := sim.add_player(1, "Bo", "banker")
	ok(Sim.perk(st, 1, "banker") and is_equal_approx(SimFinance.rate(sim, 1), snappedf(rate * 0.7, 0.0001)) and is_equal_approx(c.cash, cash + Sim.BANKER_CASH), "a guest Banker makes loans 30% cheaper and brings $500")
	sim.drop_player(bank)
	sim.add_player(1, "Bo", "banker")
	sim.add_player(1, "Bea", "banker", "gun")
	ok(is_equal_approx(c.cash, cash + Sim.BANKER_CASH), "the $500 comes once, however many Bankers join or come back")
	var host := _fresh("banker", "blade")
	var had: float = host.state.companies[1].cash
	host.add_player(1, "Bo", "banker", "gun")
	ok(is_equal_approx(host.state.companies[1].cash, had) and Sim.perk(host.state, 1, "banker"), "a Banker's own company already has it")
	var e1 := _fresh("engineer", "blade")
	var one: float = Sim.speeds(e1.state, 1).factory
	e1.add_player(1, "Eve", "engineer")
	ok(is_equal_approx(Sim.speeds(e1.state, 1).factory, one), "two Engineers count once")


## One pick: the class brings its character, and changing one changes the other.
func _one_pick() -> void:
	for f: String in Gear.STARTERS:
		ok(Defs.CEOS.has(Gear.character(f)), "%s has a character: %s" % [f, Gear.character(f)])
	var sim := _fresh("engineer", "blade")
	var st := sim.state
	var c: Dictionary = st.companies[1]
	ok(st.players[1].ceo == "lawyer", "the Swordsman is the Lawyer, whatever character was sent")
	c.ceo = "lawyer"                      # as Session.play founds it
	var cash: float = c.cash
	var bo := sim.add_player(1, "Bo", "mage", "gun")
	ok(st.players[bo].ceo == "banker" and is_equal_approx(c.cash, cash + Sim.BANKER_CASH), "a Gunner who joins is the Banker and brings $500")
	sim.drop_player(bo)
	ok(sim.add_player(1, "Bo", "", "blast") == bo and st.players[bo].ceo == "banker" and Gear.klass_of(st.players[bo]) == "gun" and is_equal_approx(c.cash, cash + Sim.BANKER_CASH), "back in the old seat: still the Banker, whatever was picked this time")
	# what the two new characters give
	var full := SimFinance.premium(sim, 1)
	sim.change_character(1, "blast")
	ok(st.players[1].ceo == "liquidator" and c.ceo == "liquidator" and is_equal_approx(SimFinance.premium(sim, 1), full * 2.0), "without a Lawyer insurance costs twice as much")
	ok(Sim.perk(st, 1, "liquidator") and not Sim.perk(st, 1, "lawyer") and Sim.SCRAP_MORE < 1.0, "the founder's old bonus is gone, and scrap never pays more than the price")
	# starting money comes once, not with every change
	cash = c.cash
	for f: String in ["gun", "blade", "gun", "blast"]:
		sim.change_character(1, f)
		sim.change_character(bo, f)
	sim.add_player(1, "Bea", "", "gun")
	ok(is_equal_approx(c.cash, cash), "changing back and forth makes no money")
	var rich := _fresh("banker", "gun")
	var had: float = rich.state.companies[1].cash
	rich.change_character(1, "blade")
	rich.add_player(1, "Bo", "", "gun")
	ok(is_equal_approx(rich.state.companies[1].cash, had), "nor does a founding Banker who changes before another one joins")
	# a game from before this: the character stays until the class is changed
	var old := _fresh("engineer")
	Gear.start_with(old.state.players[1], old.state.companies[1], "blade")
	ok(old.state.players[1].ceo == "engineer" and Sim.perk(old.state, 1, "engineer"), "an old game's Engineer with a sabre stays the Engineer")
	old.change_character(1, "gun")
	ok(old.state.players[1].ceo == "banker" and not Sim.perk(old.state, 1, "engineer"), "until they change class")


func _versus() -> void:
	var sim := Sim.new(7)
	var a := sim.add_company("A", false, "engineer")
	var b := sim.add_company("B", true, "banker")
	var c: Dictionary = sim.state.companies[a]
	ok(c.weapon == "pipe" and c.kit.is_empty() and not c.has("pick") and sim.add_player(a, "x", "mage", "blade") == a and c.weapon == "pipe", "versus: no class pick, the lead pipe as before")
	ok(sim.command(a, "klass_pick", {"id": "blade"}) == "Not in this mode" and c.weapon == "pipe", "versus: the pick command is refused")
	ok(Sim.perk(sim.state, a, "engineer") and not Sim.perk(sim.state, a, "banker") and Sim.perk(sim.state, b, "banker") and not Sim.perk(sim.state, b, "engineer"), "versus: every company has its own character's bonus, as before")


func _session(name: String) -> Session:
	var top := Node.new()
	top.name = name
	root.add_child(top)
	set_multiplayer(MultiplayerAPI.create_default_interface(), top.get_path())
	var s := Session.new()
	s.name = "Session"
	s.port = PORT
	top.add_child(s)
	return s


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _net() -> void:
	var solo := _session("S")
	solo._practice = true                 # nothing of this test is saved
	ok(solo.play({"name": "Alone", "me": "Sol", "seed": 5, "ceo": "mage", "klass": "blast"}, false) == "", "a solo game starts")
	ok(_holds(solo.state, solo.my_pid, "blast"), "solo: the player starts as the class picked")
	solo.stop()
	var host := _session("A")
	host._practice = true
	ok(host.play({"name": "Acme", "me": "Ann", "seed": 5, "ceo": "mage", "klass": "blade"}, true) == "", "hosting")
	host._practice = true
	ok(_holds(host.state, 1, "blade"), "host: starts as the class picked")
	var guest := _session("B")
	guest.join("127.0.0.1", {"me": "Bob", "ceo": "engineer", "klass": "gun"})
	await _wait(2.0)
	ok(guest.my_pid == 2 and _holds(host.state, 2, "gun"), "guest: starts as the class picked, on the host")
	await _wait(0.8)
	ok(_holds(guest.state, 2, "gun") and _holds(guest.state, 1, "blade") and int(guest.state.companies[1].stock.get("ammo", 0)) == 2 * Gear.START_AMMO, "and on the guest's own copy, with the host's pick beside it")
	ok(guest.state.players[2].ceo == "banker" and Sim.perk(guest.state, 1, "banker") and Sim.perk(host.state, 1, "banker") and not Sim.perk(host.state, 1, "engineer"), "a Gunner is the Banker, whatever else was sent, and the bonus counts on both machines")
	var third := _session("C")
	third.join("127.0.0.1", {"me": "Cy", "ceo": "mage", "klass": "blast"})
	await _wait(2.0)
	ok(third.my_pid == 3 and _holds(host.state, 3, "blast"), "a second guest picks the third class")
	# a guest's fighter is built from what they hold
	var f := Fighter.new(2, Sim.look(guest.state, 2))
	ok(f.gun == "pistol" and f.kit == ["sight", "spring"], "the guest's fighter carries the pistol and the two items")
	# the old-save question over the wire
	host.state.players[2].erase("pick")
	await _wait(0.8)
	ok(not guest.state.players[2].has("pick"), "(the guest sees an old seat without a pick)")
	guest.command("klass_pick", {"id": "later"})
	await _wait(0.8)
	ok(guest.state.players[2].has("pick") and Gear.pick_open(guest.state.players[2]), "a guest's question is marked as asked on the host")
	guest.command("klass_pick", {"id": "keep"})
	await _wait(0.8)
	ok(guest.state.players[2].pick == Gear.PICK_KEEP and guest.state.players[2].kit == ["sight", "spring"], "and a guest can answer it")
	# coming back keeps what you held
	guest.stop()
	await _wait(1.0)
	ok(not host.state.players[2].on and not Sim.perk(host.state, 1, "banker"), "the guest left, and the Banker's bonus with them")
	var again := _session("D")
	again.join("127.0.0.1", {"me": "Bob", "ceo": "engineer", "klass": "blast"})
	await _wait(2.0)
	ok(again.my_pid == 2 and host.state.players[2].kit == ["sight", "spring"] and host.state.players[2].gun == "pistol", "the same name gets the same seat and gear back, whatever the join page said")
	for s: Session in [third, again, host]:
		s.stop()
	await _wait(0.3)


## Run under the game's new name with XDG_DATA_HOME holding files version 5.2 wrote under the old one (see the top of this file).
func _folder() -> void:
	var dir := OS.get_user_data_dir()
	ok(Session.game_name() == "Siege & Desist" and ProjectSettings.get_setting("application/config/name") == "Siege & Desist", "the game is called Siege & Desist")
	ok(dir.ends_with("/app_userdata/" + OLD_FOLDER), "the save folder is still the first name's: %s" % dir)
	ok(Session.slot_path(1) == "user://hostile-takeover-5.json" and FileAccess.file_exists(Session.slot_path(1)), "the old save file is found there")
	var one := Session.slot_info(1)
	ok(one.used and one.ok and one.name == "Old Guard & Sons", "the title page can show it: %s" % [one])
	var s := Session.new()
	s.name = "Session"
	root.add_child(s)
	s._practice = true                    # opened, never written back
	var said := s.resume(false, 1)
	s._practice = true
	ok(said == "" and s.role == Session.Role.HOST and s.state.companies[s.my_cid].name == "Old Guard & Sons", "and it opens: %s" % said)
	if said == "":
		var p: Dictionary = s.state.players[s.my_pid]
		ok(not p.has("pick") and Gear.pick_open(p) and p.name == "Dana", "its player has no class pick yet, so the question comes once")
		s.sim.step(DT)
		ok(s.sim.command(s.my_pid, "klass_pick", {"id": "blade"}) == "" and p.weapon == "sabre" and p.kit == ["edge", "guard"], "and answering it gives the set")
	s._practice = true
	s.stop()
	ok(FileAccess.file_exists(Settings.PATH), "the old settings file is found")
	Settings.load_all()
	var same := true
	for k: String in OLD_SETTINGS:
		same = same and str(Settings.v(k)) == str(OLD_SETTINGS[k])
	ok(same, "and its choices are read: shake %s, fights %s" % [Settings.v("shake"), Settings.v("fights")])
