extends SceneTree
## 6.3: the skill trees. Headless: godot --headless --path . --script res://test/skill_tree.gd
## The shape of all six trees, learning in order, points for everybody, starting over, changing class, old saves, and that every skill does what it says.

const MARKS := ["mark", "pin", "crack", "short", "dose", "cold"]
var bad := 0


func ok(yes: bool, what: String) -> void:
	print("ok   " if yes else "FAIL ", what)
	bad += 0 if yes else 1


func table(klass := "blade") -> Sim:
	var sim := Sim.new(7)
	sim.set_mode("together")
	var cid := sim.add_company("Acme", false, "lawyer")
	sim.add_player(cid, "Ann", "lawyer", klass)
	return sim


func full(f: String) -> Dictionary:
	var out := {}
	for id: String in SkillTree.nodes(f):
		out[id] = 1
	return out


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	shape()
	learning()
	saves()
	numbers()
	fights()
	print("problems: ", bad)
	quit(1 if bad else 0)


func shape() -> void:
	# every number a skill adds must be one that the rules read somewhere
	var known := ["mana", "mana_regen", "spell", "free_cast", "parry_mana", "flask_shield", "slip", "grit", "roll_hit", "parry_heal", "charge_two", "roll_chill", "turret_more", "hp", "stamina", "regen", "heal", "roll_cost", "speed", "wind", "melee", "parry_posture", "riposte", "gun", "leech", "parry_all", "ult",
		"mag", "reload", "gun_stagger", "pierce", "gun_blast", "charge_dmg", "turret_left", "cover", "shatter"] + SkillTree.BY_KIT + SkillTree.COMPANY
	for mark: String in MARKS:
		known.append(mark + "_long")
	for f: String in Gear.FAMILIES:
		var all := SkillTree.nodes(f)
		var cost := 0
		var good := all.size() == 24
		var names := {}
		for id: String in all:
			var d: Dictionary = all[id]
			cost += int(d.cost)
			good = good and UiTree.SIGNS.has(d.icon) and (d.from == "" or all.has(d.from)) and String(d.about).length() < 110
			names[d.title] = true
			for what: String in d.add:
				var spell: String = what.get_slice("_", 1)
				var fits: bool = what in known or (what.get_slice("_", 0) in ["sp", "less", "long"] and Gear.can_cast(f, spell))
				good = good and fits
				if not fits:
					print("     ", id, " ", what)
		var plain := all.values().filter(func(d: Dictionary) -> bool: return d.add.keys().all(func(k: String) -> bool: return k in SkillTree.PLAIN)).size()
		ok(plain <= 9, "%s: %d of 24 are plain numbers" % [f, plain])
		var whole := full(f)
		ok(Gear.stat(whole, "melee") <= 0.28 and Gear.stat(whole, "gun") <= 0.4 and Gear.stat(whole, "spell") <= 0.4, "%s: no more damage than the old skills gave" % f)
		ok(good and cost == 39 and names.size() == 24, "%s: 24 skills with their own names, 39 points, every one has its sign and a number that is read" % f)
		ok(Gear.spells_of(f).all(func(s: String) -> bool: return all.values().any(func(d: Dictionary) -> bool: return d.add.keys().any(func(k: String) -> bool: return k.ends_with("_" + s)))), "%s: each of its four spells has a skill" % f)


func learning() -> void:
	var sim := table()
	var bob := sim.add_player(1, "Bob", "banker", "gun")
	var a: Dictionary = sim.state.players[1]
	var b: Dictionary = sim.state.players[bob]
	ok(not sim.state.companies[1].has("skills") and not sim.state.companies[1].has("points") and a.skills == {} and a.points == 0, "skills and points are the player's")
	ok(sim.command(1, "learn", {"id": "blade_w1"}) == "You need 1 more skill point", "no free skills")
	SimGrowth.add_xp(sim, 1, Gear.xp_for(1) + Gear.xp_for(2), "test")
	ok(a.points == 2 and b.points == 2, "two levels: two points for everybody")
	ok(sim.command(1, "learn", {"id": "blade_w2"}) == "Learn Blade work first", "in order")
	ok(sim.command(1, "learn", {"id": "gun_w1"}) == "That skill belongs to another class" and sim.command(1, "learn", {"id": "stamina"}) == "No such skill", "only your own tree")
	ok(sim.command(1, "learn", {"id": "blade_w1"}) == "" and a.points == 1 and b.points == 2 and b.skills.is_empty(), "Ann learns, Bob keeps his points")
	ok(sim.command(1, "learn", {"id": "blade_w1"}) == "Learned", "once")
	ok(sim.command(1, "learn", {"id": "blade_w2"}) == "" and sim.command(1, "learn", {"id": "blade_w3"}) == "You need 2 more skill points", "a skill further out costs more")
	var cy := sim.add_player(1, "Cy", "intern", "medic")
	ok(sim.state.players[cy].points == 2, "whoever joins late has the points of every level so far")
	sim.state.companies[1].cash = 1e5
	ok(sim.command(1, "respec", {}) == "" and a.points == 2 and a.skills.is_empty() and sim.command(1, "respec", {}) != "", "starting over gives all points back, once")
	ok(is_equal_approx(sim.state.companies[1].cash, 1e5 - 3500.0), "for the price shown")
	# the whole tree
	a.points = 39
	var left := SkillTree.nodes("blade").keys()
	for round_ in 8:
		for id: String in left.duplicate():
			if sim.command(1, "learn", {"id": id}) == "":
				left.erase(id)
	ok(left.is_empty() and a.points == 0, "39 points learn all of it")
	Gear.change(a, sim.state.companies[1], "mage")
	ok(a.skills.size() == 24 and a.skills.has("mage_w4") and SkillTree.spent(a.skills) == 39, "another class: the points stay spent in the same places")
	# the company takes the best one, not the sum
	a.skills = {}
	b.skills = {"gun_v2b": 1, "gun_v3b": 1}
	ok(is_equal_approx(Checks.skill(sim.state, 1, "sell"), 0.05), "for the company the best trader counts")
	a.skills = {"blast_v3b": 1}
	ok(is_equal_approx(Checks.skill(sim.state, 1, "build_cost"), -0.1), "cheaper buildings too")


func saves() -> void:
	var sim := table()
	SimGrowth.add_xp(sim, 1, Gear.xp_for(1) + Gear.xp_for(2) + Gear.xp_for(3), "test")
	sim.command(1, "learn", {"id": "blade_v1"})
	var again := Sim.new(1)
	ok(again.from_save(sim.to_save()) and again.state.players[1].skills == {"blade_v1": 1} and again.state.players[1].points == 2, "a saved tree comes back")
	var away := sim.add_player(1, "Bob", "banker", "gun")
	sim.state.players[away].on = false
	SimGrowth.add_xp(sim, 1, Gear.xp_for(4), "test")
	ok(sim.state.players[away].points == 4 and sim.state.players[1].points == 3, "who is away gets the point of a level too")
	sim.state.players[away].points = 1
	var mended := Sim.new(1)
	ok(mended.from_save(sim.to_save()) and mended.state.players[away].points == 4, "a seat with too few points is put right on loading")
	sim.state.players[1].erase("skills")
	sim.state.players[1].erase("points")
	sim.state.companies[1].skills = {"stamina": 2, "aim": 1}
	sim.state.companies[1].points = 0
	var old := Sim.new(1)
	ok(old.from_save(sim.to_save()) and old.state.players[1].skills == {} and old.state.players[1].points == 4 and not old.state.companies[1].has("skills"), "an old save: a point for every level, to spend again")


func numbers() -> void:
	for f: String in Gear.FAMILIES:
		var look := {"cid": 1, "ceo": "", "klass": f, "kit": Gear.STARTERS[f].kit, "weapon": Gear.STARTERS[f].weapon, "gun": Gear.STARTERS[f].gun, "armor": "suit", "spells": Gear.spells_of(f), "items": [], "hone": {}, "skills": {}}
		var plain := Fighter.new(1, look)
		look.skills = full(f)
		var more := Fighter.new(1, look)
		ok(is_equal_approx(more.max_hp - plain.max_hp, 15.0) and is_equal_approx(more.max_mana - plain.max_mana, 15.0) and is_equal_approx(more.max_stamina - plain.max_stamina, 15.0), "%s: health, mana and stamina" % f)
		for id: String in SkillTree.BY_KIT:
			var n := Gear.stat(look.skills, id)
			if n != 0.0:
				ok(is_equal_approx(float(more.perks.get(id, 0.0)) - float(plain.perks.get(id, 0.0)), n), "%s: %s reaches the kit's numbers" % [f, id])
	ok(is_equal_approx(Gear.mana_cost(full("blade"), "blink"), 22.0 * 0.7) and is_equal_approx(Gear.mana_cost(full("blade"), "verdict"), 58.0), "one spell cheaper than the others")
	ok(Fighter.mag_of("pistol", {"mag": 2}) == Gear.GUNS.pistol.mag + maxi(2, roundi(Gear.GUNS.pistol.mag * 0.5)) and Fighter.mag_of("launcher", full("blast")) >= Gear.GUNS.launcher.mag, "magazines: at least one more for each step")
	var f_ := Fighter.new(1, {"cid": 1, "klass": "blade", "kit": [], "weapon": "sabre", "armor": "suit", "skills": full("blade")})
	var ev := []
	f_._harm(9999.0, 1, {}, ev)
	ok(not f_.down and is_equal_approx(f_.hp, 30.0), "Walk it off leaves 30 health")
	f_._harm(9999.0, 1, {}, ev)
	ok(f_.down, "but not twice in a row")
	var m := Fighter.new(1, {"cid": 1, "klass": "medic", "kit": [], "weapon": "drip", "armor": "suit", "skills": full("medic")})
	m.hp = 20.0
	ok(m._grit() and not Fighter.new(1, {"cid": 1, "klass": "medic", "kit": [], "skills": {}})._grit(), "Close to deadline counts below a third of your health")


## The host's side: the same cast, parry or roll without the skills and with all of them. Returns what came out as numbers
func _try(f: String, with: bool) -> Dictionary:
	var sim := table(f)
	if with:
		sim.state.players[1].skills = full(f)
	var h := Foes.new(sim)
	var at := Vector2(100, 100)
	sim.state.fighters[1] = {"x": at.x, "y": at.y, "dir": 0.0, "hp": 100.0, "max": 100.0, "down": false, "act": "idle"}
	var fids := [h.spawn("brute", at + Vector2(2, 0)), h.spawn("brute", at + Vector2(0, 2.5))]
	var out := {}
	for id: String in Gear.spells_of(f):
		if int(Gear.SPELLS[id].cost) > 0:
			sim.state.companies[1].known_spells.append(id)
	for id: String in Gear.spells_of(f):
		h.t += 60.0
		sim.state.zones.clear()
		sim.state.shots.clear()
		Arsenal.cast(h, 1, sim.state.fighters[1], at, {"spell": id, "dir": 0.0, "to": at + Vector2(2, 0)})
		for z: Dictionary in sim.state.zones:
			out[id] = [float(z.left), float(z.get("power", 1.0))]
			break
	for what: String in MARKS:
		h.brand(fids[0], what, 1)
		out[what] = float(sim.state.foes[fids[0]][what])
	sim.state.zones.clear()
	h.drop_charge(at, 1)
	out.charge = float(sim.state.zones[0].dmg)
	out.charge_r = float(sim.state.zones[0].r)
	h.t += 60.0
	if f == "engineer":
		for i in 4:
			h.t += 60.0
			h.Moves.Six.turret(h, 1, at)
		out.turret = float(sim.state.zones[-1].left)
		out.turrets = sim.state.zones.filter(func(z: Dictionary) -> bool: return z.kind == "turret").size()
	h.t += 60.0                           # a real roll, seen by the host
	sim.state.zones.clear()
	sim.state.fighters[1].act = "roll"
	h._watch(0.03)
	out.rolled = sim.state.zones.filter(func(z: Dictionary) -> bool: return z.kind == "charge").size()
	out.chill = h._mind(fids[0], sim.state.foes[fids[0]]).get("chill_t", -99.0) == h.t
	return out


func fights() -> void:
	var a := {}
	var b := {}
	for f: String in Gear.FAMILIES:
		a[f] = _try(f, false)
		b[f] = _try(f, true)
	ok(is_equal_approx(b.blade.mark - a.blade.mark, 3.0) and is_equal_approx(b.gun.pin - a.gun.pin, 1.0) and is_equal_approx(b.blast.crack - a.blast.crack, 2.0) and is_equal_approx(b.engineer.short - a.engineer.short, 2.0)
		and is_equal_approx(b.medic.dose - a.medic.dose, 2.0) and is_equal_approx(b.mage.cold - a.mage.cold, 3.0), "each class's weak spot stays longer")
	ok(is_equal_approx(b.blast.charge / a.blast.charge, 1.6 * 1.1) and b.blast.charge_r > a.blast.charge_r, "a roll's charge hits harder and reaches further")
	ok(is_equal_approx(b.engineer.turret - a.engineer.turret, 5.0), "turrets stay longer")
	ok(b.engineer.turrets == a.engineer.turrets + 1, "one more turret (%d, %d)" % [a.engineer.turrets, b.engineer.turrets])
	ok(a.blast.rolled == 1 and b.blast.rolled == 2, "a roll leaves two charges")
	ok(not a.mage.chill and b.mage.chill, "a Mage's roll chills")
	for w: Array in [["gun", "smoke", 2.0], ["engineer", "coil", 4.0], ["engineer", "barrier", 4.0], ["engineer", "void", 1.5], ["medic", "heal", 3.0], ["medic", "quarantine", 2.5], ["mage", "orb", 2.0], ["mage", "blizzard", 2.0]]:
		ok(a[w[0]].has(w[1]) and is_equal_approx(b[w[0]][w[1]][0] - a[w[0]][w[1]][0], w[2]), "%s lasts %s s longer" % [Gear.SPELLS[w[1]].title, w[2]])
	for w: Array in [["blade", "blades"], ["blade", "verdict"], ["gun", "crash"], ["blast", "mines"], ["blast", "meteor"]]:
		ok(a[w[0]].has(w[1]) and is_equal_approx(b[w[0]][w[1]][1] / a[w[0]][w[1]][1], 1.1 * 1.3), "%s hits harder" % Gear.SPELLS[w[1]].title)
