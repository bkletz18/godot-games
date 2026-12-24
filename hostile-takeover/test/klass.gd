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
		_old_save()
		_perks()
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
	ok(Gear.starter_line("blade") == "Steel sabre, Whetted edge, Parrying guard" and Gear.starter_line("gun") == "Severance pistol and ammo, Long sight, Quick spring"
		and Gear.starter_line("blast") == "Lead pipe, Short fuse, Satchel", "the sets are the ones in the design")
	ok(Gear.KIT_MOST == SimSiege.KIT_SLOTS and Gear.KIT_SAME_MOST == SimSiege.KIT_SAME, "the kit limits are the siege's")


func _starts() -> void:
	for f: String in Gear.STARTERS:
		var sim := _fresh("mage", f)
		var st := sim.state
		ok(_holds(st, 1, f), "a new %s holds %s" % [Gear.FAMILIES[f].title, Gear.starter_line(f)])
		var k := Gear.kit_stats(st.players[1].kit)
		ok({"blade": k.mark, "gun": k.pin, "blast": k.charge and k.burst}[f], "and two items wake the class's first trick")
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


## The class is still what you carry: swap the items and it changes.
func _swap() -> void:
	var sim := _fresh("mage", "blast")
	_fighter(sim, 1)
	var c: Dictionary = sim.state.companies[1]
	var p: Dictionary = sim.state.players[1]
	for id: String in ["edge", "guard", "plate"]:
		c.stock["k_" + id] = 2
	ok(sim.command(1, "kit_drop", {"slot": 0}) == "" and sim.command(1, "kit_drop", {"slot": 0}) == "" and p.kit.is_empty() and int(c.stock.get("k_fuse", 0)) == 1, "the starting items can be put back in storage")
	var said := ""
	for id: String in ["edge", "edge", "guard", "guard"]:
		said += sim.command(1, "kit_take", {"id": id})
	var k := Gear.klass(p.kit)
	ok(said == "" and k.id == "blade" and k.title == "Swordsman", "four blade items make an Explosives expert a Swordsman: %s %s" % [p.kit, said])
	ok(p.pick == "blast", "the pick only remembers how you started")
	ok(sim.command(1, "equip", {"id": "pipe"}) == "" and p.weapon == "pipe", "weapons swap as before")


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
	ok(sim.command(1, "klass_pick", {"id": "blade"}) != "" and sim.state.players[1].weapon == "pipe" and sim.state.players[1].kit.size() == 2, "only once")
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
	var eng := sim.add_player(1, "Eve", "engineer", "gun")
	ok(Sim.perk(st, 1, "engineer") and is_equal_approx(Sim.speeds(st, 1).factory, slow * 1.15) and is_equal_approx(Sim.speeds(st, 1).work, work * 1.15) and is_equal_approx(sim.fx(1, "factory"), slow * 1.15),
		"a guest Engineer makes the company work 15% faster")
	ok(is_equal_approx(c.cash, cash), "and brings no money")
	sim.drop_player(eng)
	ok(not Sim.perk(st, 1, "engineer") and is_equal_approx(sim.fx(1, "factory"), slow), "only while they are at the table")
	var bank := sim.add_player(1, "Bo", "banker", "blast")
	ok(Sim.perk(st, 1, "banker") and is_equal_approx(SimFinance.rate(sim, 1), snappedf(rate * 0.7, 0.0001)) and is_equal_approx(c.cash, cash + Sim.BANKER_CASH), "a guest Banker makes loans 30% cheaper and brings $500")
	sim.drop_player(bank)
	sim.add_player(1, "Bo", "banker", "blast")
	sim.add_player(1, "Bea", "banker", "blast")
	ok(is_equal_approx(c.cash, cash + Sim.BANKER_CASH), "the $500 comes once, however many Bankers join or come back")
	var host := _fresh("banker", "blade")
	var had: float = host.state.companies[1].cash
	host.add_player(1, "Bo", "banker", "gun")
	ok(is_equal_approx(host.state.companies[1].cash, had) and Sim.perk(host.state, 1, "banker"), "a Banker's own company already has it")
	var e1 := _fresh("engineer", "blade")
	var one: float = Sim.speeds(e1.state, 1).factory
	e1.add_player(1, "Eve", "engineer", "gun")
	ok(is_equal_approx(Sim.speeds(e1.state, 1).factory, one), "two Engineers count once")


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
	ok(_holds(guest.state, 2, "gun") and _holds(guest.state, 1, "blade") and int(guest.state.companies[1].stock.get("ammo", 0)) == Gear.START_AMMO, "and on the guest's own copy, with the host's pick beside it")
	ok(Sim.perk(guest.state, 1, "engineer") and Sim.perk(host.state, 1, "engineer"), "the guest's Engineer counts on both machines")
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
	ok(not host.state.players[2].on and not Sim.perk(host.state, 1, "engineer"), "the guest left, and the Engineer's bonus with them")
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
