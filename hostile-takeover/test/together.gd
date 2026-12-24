extends SceneTree
## Friends share ONE company: players are not companies any more.
## First the rules alone, then a host and a guest in one process over the real network path (its own port, nothing written to disk).

const PORT := 24671

var bad := 0


func ok(yes: bool, what: String) -> void:
	bad += 0 if yes else 1
	print("ok     " if yes else "FAILED ", what)


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	_rules()
	_versus()
	await _net()
	print("together: ", "all fine" if bad == 0 else "%d failed" % bad)
	quit(bad)


func _run(sim: Sim, seconds: float) -> void:
	for i in int(seconds * 30.0):
		sim.step(1.0 / 30.0)


func _fresh() -> Sim:
	var sim := Sim.new(7)
	sim.set_mode("together")
	return sim


## A place for that building on the company's land.
func _spot(sim: Sim, cid: int, kind: String) -> Vector2i:
	for e: Dictionary in Checks.help_cells(sim.state, sim.world, cid, kind):
		if not e.get("land", false) and sim.can_build(cid, kind, e.x, e.y) == "":
			return Vector2i(e.x, e.y)
	return Vector2i(-1, -1)


func _rules() -> void:
	var sim := _fresh()
	var s := sim.state
	var cid := sim.add_company("Acme", false, "engineer")
	var ann := sim.add_player(cid, "Ann", "engineer")
	var bob := sim.add_player(cid, "Bob", "mage")
	ok(cid == 1 and ann == 1 and bob == 2 and s.companies.size() == 1 and s.players.size() == 2, "one company, the host is player 1, the friend player 2")
	ok(sim.add_company("Rival", true, "banker") == 0 and sim.add_company("Second", false, "banker") == 0 and s.companies.size() == 1, "no rival companies together")
	ok(Sim.firm(s, ann) == cid and Sim.firm(s, bob) == cid and Sim.firm(s, 9) == 0 and Sim.firm(s, -cid) == cid, "Sim.firm finds the company")
	ok(s.players[ann].color != s.players[bob].color and s.players[bob].ceo == "mage" and s.players[bob].kit == [] and s.players[bob].stats == {}, "each has a colour and a look of their own")
	var c: Dictionary = s.companies[cid]
	ok(not c.has("weapon") and not c.has("spells") and not c.has("item") and c.has("owned_gear") and c.has("hone") and c.has("known_spells"), "what is held left the company, what can be held stayed")
	# cash, land and buildings are shared, and either may build
	var at := _spot(sim, cid, "farm")
	var cash: float = c.cash
	ok(at.x >= 0 and sim.command(bob, "build", {"kind": "farm", "x": at.x, "y": at.y}) == "", "player 2 builds a farm")
	var farm := sim.build_at(at.x, at.y)
	ok(farm != 0 and int(s.builds[farm].cid) == cid and c.cash < cash, "it is the company's, paid from the shared cash")
	at = _spot(sim, cid, "tower")
	cash = c.cash
	ok(at.x >= 0 and sim.command(ann, "build", {"kind": "tower", "x": at.x, "y": at.y}) == "" and c.cash < cash, "player 1 builds from the same cash")
	ok(sim.command(ann, "toggle", {"bid": farm}) == "" and not s.builds[farm].on and sim.command(bob, "toggle", {"bid": farm}) == "" and s.builds[farm].on, "either may switch the other's building")
	c.cash = 50000.0
	var plot := Vector2i(-1, -1)
	for y in Defs.CLAIMS.y:
		for x in Defs.CLAIMS.x:
			if plot.x < 0 and Checks.can_claim(s, sim.world, cid, x, y) == "":
				plot = Vector2i(x, y)
	ok(plot.x >= 0 and sim.command(bob, "claim", {"cx": plot.x, "cy": plot.y}) == "" and s.claims.get("%d,%d" % [plot.x, plot.y], 0) == cid, "land bought by player 2 is the company's")
	ok(sim.command(9, "build", {"kind": "farm", "x": 1, "y": 1}) != "" and sim.command(0, "hq", {}) != "" and sim.command(-1, "hq", {}) != "", "a stranger commands nothing")
	# gear: owned by the company, held by the player
	c.stock["steel"] = 30
	ok(sim.command(bob, "gear", {"id": "sabre"}) == "" and "sabre" in c.owned_gear, "player 2 buys a sabre for the company")
	ok(s.players[bob].weapon == "sabre" and s.players[ann].weapon == "pipe", "and holds it alone")
	ok(sim.command(bob, "spell_set", {"slot": 0, "id": "heal"}) == "" and s.players[bob].spells[0] == "heal" and s.players[ann].spells[0] == "bolt", "spell slots are each player's own")
	ok(sim.command(ann, "equip", {"id": "sabre"}) == "" and s.players[ann].weapon == "sabre" and sim.command(ann, "equip", {"id": "pipe"}) == "" and s.players[ann].weapon == "pipe", "anybody may take what the company owns")
	var it := Gear.roll_item(sim._rng, 1)
	it.id = sim.new_id()
	SimItems.give(sim, cid, it)
	var key := "gun_item" if Gear.is_gun(it.base) else "item"
	ok(sim.command(ann, "item_equip", {"id": it.id}) == "" and s.players[ann][key] == it.id, "a found weapon goes into one hand")
	ok(sim.command(bob, "item_equip", {"id": it.id}).contains("Ann") and s.players[bob][key] == 0 and SimItems.holder(s, cid, it.id) == ann, "and not into a second one")
	ok(sim.command(ann, "item_equip", {"id": it.id}) == "" and s.players[ann][key] == 0, "until it is put back")
	var look := Sim.look(s, bob)
	ok(look.weapon == "sabre" and look.cid == cid and look.has("hone") and look.has("skills") and look.has("items") and look.has("stock") and not s.players[bob].has("hone"), "Sim.look is the player plus what the company lends")
	# a fighter each
	var fa := Fighter.new(ann, Sim.look(s, ann))
	var fb := Fighter.new(bob, look)
	ok(fa.pid == ann and fb.pid == bob and fa.cid == cid and fb.cid == cid and fa.weapon == "pipe" and fb.weapon == "sabre", "each fighter has its own id and weapon, and both fight for the company")
	fa.pos = sim.hq_pos(cid) + Vector2(0, 6)
	fb.pos = sim.hq_pos(cid) + Vector2(3, 6)
	s.fighters[ann] = fa.to_net()
	s.fighters[bob] = fb.to_net()
	_run(sim, 1.0)
	ok(s.fighters.size() == 2 and sim.present() == 2 and sim.crew_at(cid).size() == 2 and sim.nearest(cid, fb.pos) == bob, "both stand in the world")
	# a kill by player 2 pays the shared company
	ok(sim.need_foes(), "the fighting code is there")
	var fid: int = sim.foes.spawn("crawler", fb.pos + Vector2(2, 0), 0)
	sim.drain_events()
	cash = c.cash
	var xp: float = c.xp + c.level * 1000.0
	sim.foes.damage(fid, 9999.0, bob, 0.0, "melee")
	_run(sim, 0.2)
	var hit := {}
	var paid := 0.0
	for e: Dictionary in sim.drain_events():
		if e.kind == "foe_hit" and int(e.get("fid", 0)) == fid:
			hit = e
		if e.kind == "cash" and e.why == "Bounty":
			paid += e.n if int(e.cid) == cid else -1000.0
	ok(int(hit.get("pid", 0)) == bob and int(hit.get("cid", 0)) == cid, "the blow is player 2's, for the company")
	ok(paid >= SimAnger.BOUNTY.crawler and c.cash >= cash + SimAnger.BOUNTY.crawler and c.xp + c.level * 1000.0 > xp, "the bounty and the experience go to the shared company")
	ok(sim.credit(cid) == -cid and Sim.by_firm(s, {ann: 3.0, bob: 4.0, -cid: 5.0, 77: 9.0}) == {cid: 12.0}, "towers and players add up to one company")
	# death: a grave each, from the shared cash
	cash = c.cash
	s.fighters[bob].down = true
	sim.fighter_event(bob, {"kind": "down"})
	ok(s.graves.has(bob) and not s.graves.has(ann) and c.cash < cash, "a fall leaves that player's grave, paid by the company")
	s.fighters[bob].down = false
	# more people, bigger fights
	ok(_pack(1) < _pack(3), "a pack is bigger for three than for one: %d against %d" % [_pack(3), _pack(1)])
	# the Rift goes by player
	c.cash = 50000.0
	s.fighters[ann].x = SimRift.gate().x
	s.fighters[ann].y = SimRift.gate().y + 3.0
	ok(sim.command(ann, "rift", {"enter": true}) == "" and SimRift.inside(s, ann) and not SimRift.inside(s, bob) and s.rift.bag.has(ann) and not SimRift.away(s, cid), "one goes into the Rift, the other keeps the base")
	SimRift.close(sim)
	# save and load keep both
	sim.command(bob, "equip", {"id": "sabre"})
	var saved: Dictionary = JSON.parse_string(JSON.stringify(sim.to_save()))
	var other := Sim.new(1)
	ok(Sim.save_ok(saved) == "" and other.from_save(saved), "a shared game saves and loads")
	var o := other.state
	ok(o.mode == "together" and o.players.size() == 2 and o.players[bob].weapon == "sabre" and o.players[bob].name == "Bob" and o.players[ann].weapon == "pipe" and Sim.firm(o, bob) == cid and not o.companies[cid].has("weapon"), "both players are still there with what they held")
	ok(o.players[ann].on and not o.players[bob].on and o.companies[cid].cash == c.cash, "the host is at the table, the friend is expected back")
	ok(other.add_player(cid, "Bob", "mage") == bob and o.players[bob].on and o.players.size() == 2, "and gets the same seat back by name")
	_run(other, 1.0)
	# leaving and coming back
	sim.drop_player(bob)
	_run(sim, 0.1)
	ok(not s.players[bob].on and not s.fighters.has(bob) and s.fighters.has(ann) and s.players[bob].weapon == "sabre", "who leaves keeps the seat and the gear, the fighter goes")
	ok(s.news[-1].text.contains("Bob"), "and the news says so: " + s.news[-1].text)
	s.fighters[bob] = fb.to_net()
	_run(sim, 0.1)
	ok(not s.fighters.has(bob), "a fighter of somebody who left is not let in")
	ok(sim.add_player(cid, "Cy", "banker") == 3 and sim.add_player(cid, "Bob", "mage") == bob and s.players[bob].on, "the same name returns to the same seat")
	ok(sim.add_player(cid, "Di", "banker") == 4 and sim.add_player(cid, "Eve", "banker") == 0 and sim.add_player(cid, "Ann", "banker") == 0, "four at the table at most")
	var colors := {}
	for p: Dictionary in s.players.values():
		colors[int(p.color)] = true
	ok(colors.size() == 4 and colors.keys().max() <= 3, "four colours for four players")
	ok(Sim.save_ok({"version": 4}).contains("Start a new one") and not Sim.new(1).from_save({"version": 4, "state": {}, "hid": {}}), "an older save is refused with a sentence")


## How many creatures a called pack has with that many fighters about.
func _pack(people: int) -> int:
	var sim := _fresh()
	var cid := sim.add_company("Acme", false, "engineer")
	for i in people:
		var pid := sim.add_player(cid, "P%d" % i, "engineer")
		var f := Fighter.new(pid, Sim.look(sim.state, pid))
		f.pos = sim.hq_pos(cid) + Vector2(i * 2.0, 8.0)
		sim.state.fighters[pid] = f.to_net()
	sim.need_foes()
	_run(sim, 0.2)
	sim.command(1, "hunt", {})
	return sim.state.foes.size()


## A bare Sim.new() is the old game: every company is its own player.
func _versus() -> void:
	var sim := Sim.new(3)
	var a := sim.add_company("A", false, "mage")
	var b := sim.add_company("B", true, "banker")
	var s := sim.state
	ok(s.mode == "versus" and a == 1 and b == 2 and Sim.firm(s, a) == a and Sim.firm(s, b) == b and sim.add_player(a, "x", "mage") == a, "versus: pid == cid")
	ok(s.players.has(a) and s.players[a].weapon == "pipe" and s.companies[a].weapon == "pipe" and Sim.look(s, a).weapon == "pipe" and Sim.crew(s, a) == [a], "versus: the company is its own player")
	s.companies[a].cash = 9000.0
	s.companies[a].stock["steel"] = 20
	ok(sim.command(a, "gear", {"id": "sabre"}) == "" and s.companies[a].weapon == "sabre" and Sim.look(s, a).weapon == "sabre" and Fighter.new(a, Sim.look(s, a)).weapon == "sabre", "versus: gear is where it always was")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(sim.to_save()))
	var other := Sim.new(1)
	ok(other.from_save(saved) and other.state.mode == "versus" and other.state.companies.size() == 2 and Sim.firm(other.state, b) == b and other.state.players[a].weapon == "sabre", "versus: saves and loads")
	ok(other.command(a, "equip", {"id": "pipe"}) == "" and other.state.companies[a].weapon == "pipe", "versus: and still one truth after loading")


# ---------------------------------------------------------------- over the network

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
	var host := _session("A")
	host._practice = true                 # nothing of this test is saved
	ok(host.play({"name": "Acme", "me": "Ann", "seed": 5, "rivals": 3, "ceo": "engineer"}, true) == "", "hosting")
	host._practice = true
	ok(host.my_pid == 1 and host.my_cid == 1 and host.state.mode == "together" and host.state.companies.size() == 1 and host.state.players[1].name == "Ann", "the host founds the one company; rivals are not asked for")
	var guest := _session("B")
	guest.join("127.0.0.1", {"me": "Bob", "ceo": "mage"})
	await _wait(2.0)
	ok(guest.my_pid == 2 and guest.my_cid == host.my_cid and host.state.companies.size() == 1, "the guest joins the host's company as player 2")
	ok(guest.state.get("players", {}).get(2, {}).get("name", "") == "Bob" and guest.state.players[2].ceo == "mage" and guest.state.players[1].name == "Ann", "and knows who is at the table")
	# the guest builds with the shared money
	var hs := host.sim
	var c: Dictionary = host.state.companies[1]
	var at := _spot(hs, 1, "farm")
	var cash: float = c.cash
	guest.command("build", {"kind": "farm", "x": at.x, "y": at.y})
	await _wait(1.0)
	var farm := hs.build_at(at.x, at.y)
	ok(farm != 0 and int(host.state.builds[farm].cid) == 1 and c.cash < cash, "the guest's farm stands on the host, paid from the shared cash")
	ok(guest.state.builds.has(farm) and absf(guest.state.companies[1].cash - c.cash) < 5.0, "and the guest sees the same company")
	# each sends a fighter of their own
	var fa := Fighter.new(host.my_pid, Sim.look(host.state, host.my_pid))
	var fb := Fighter.new(guest.my_pid, Sim.look(guest.state, guest.my_pid))
	fa.pos = hs.hq_pos(1) + Vector2(0, 6)
	fb.pos = hs.hq_pos(1) + Vector2(4, 6)
	for i in 20:
		host.fighter(fa.to_net(), [])
		guest.fighter(fb.to_net(), [])
		await _wait(0.05)
	ok(host.state.fighters.has(1) and host.state.fighters.has(2) and absf(host.state.fighters[2].x - fb.pos.x) < 0.1, "the host has both fighters")
	ok(guest.state.fighters.has(1) and absf(guest.state.fighters[1].x - fa.pos.x) < 0.1, "the guest sees the host's fighter")
	# the guest's own gear
	c.cash = 9000.0
	c.stock["steel"] = 20
	guest.command("gear", {"id": "sabre"})
	await _wait(1.0)
	ok(host.state.players[2].weapon == "sabre" and host.state.players[1].weapon == "pipe" and guest.state.players[2].weapon == "sabre" and Sim.look(guest.state, 2).weapon == "sabre", "the guest's sabre is the guest's, on both machines")
	# a kill by the guest pays the company
	var fid: int = hs.foes.spawn("crawler", fb.pos + Vector2(2, 0), 0) if hs.need_foes() else 0
	cash = c.cash
	hs.foes.damage(fid, 9999.0, 2, 0.0, "melee")
	await _wait(0.5)
	ok(c.cash >= cash + SimAnger.BOUNTY.crawler, "the guest's kill pays the shared company")
	# the guest mans the headquarters cannon: the command, the shell in the state and both events cross the wire
	var heard := {"host": [], "guest": [], "said": []}
	host.events.connect(func(list: Array) -> void: heard.host.append_array(list.filter(func(e: Dictionary) -> bool: return e.kind == "cannon")))
	guest.events.connect(func(list: Array) -> void: heard.guest.append_array(list.filter(func(e: Dictionary) -> bool: return e.kind == "cannon")))
	guest.reply.connect(func(text: String) -> void: heard.said.append(text))
	c.stock["shell"] = 6
	var mark := hs.hq_pos(1) + Vector2(30, 0)
	guest.command("cannon", {"at": mark})
	await _wait(1.0)
	var gun: Dictionary = host.state.get("cannon", {})
	ok(gun.get("shells", []).size() == 1 and int(gun.shells[0].pid) == 2 and int(c.stock.shell) == 2, "the guest fires the headquarters cannon on the host")
	ok(guest.state.get("cannon", {}).get("shells", []).size() == 1 and guest.state.cannon.shells[0].at.is_equal_approx(mark), "the guest's copy shows the shell in flight")
	ok(heard.host.size() == 1 and heard.guest.size() == 1 and heard.guest[0].what == "fire" and heard.guest[0].to.is_equal_approx(mark) and int(heard.guest[0].pid) == 2, "both machines are told where it will land")
	guest.command("cannon", {"at": mark})
	guest.command("ride", {"to": "camp"})
	await _wait(SimSiege.CANNON_FLIGHT)
	ok(heard.host.size() == 2 and heard.guest.size() == 2 and heard.guest[1].what == "land", "and both see it land")
	ok(guest.state.cannon.shells.is_empty() and host.state.cannon.shells.is_empty(), "the shell is gone on both")
	ok(heard.said.any(func(t: String) -> bool: return t.begins_with("The cannon is reloading")) and heard.said.any(func(t: String) -> bool: return t.contains("Set a camp")), "refusals reach the guest in words: %s" % [heard.said.filter(func(t: String) -> bool: return t != "")])
	# dropping and coming back
	guest.stop()
	await _wait(1.5)
	ok(not host.state.players[2].on and not host.state.fighters.has(2) and host.state.players.size() == 2 and host.state.companies.size() == 1, "the guest drops: the seat waits, the fighter is gone, the company carries on")
	var again := _session("C")
	again.join("127.0.0.1", {"me": "Bob", "ceo": "mage"})
	await _wait(2.0)
	ok(again.my_pid == 2 and host.state.players[2].on and host.state.players[2].weapon == "sabre" and again.state.players[2].weapon == "sabre", "the same name comes back as the same player, sabre and all")
	var third := _session("D")
	third.join("127.0.0.1", {"me": "Bob", "ceo": "banker"})
	await _wait(2.0)
	ok(third.my_pid == 3 and host.state.players[3].name != "Bob" and host.state.players[2].on, "a second Bob gets a seat and a name of his own: " + String(host.state.players.get(3, {}).get("name", "")))
	for s: Session in [again, third, host]:
		s._practice = true
		s.stop()
