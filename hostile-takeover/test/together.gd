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
	_crew()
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
	ok(not c.has("weapon") and not c.has("spells") and not c.has("item") and c.has("owned_gear") and c.has("forged") and c.has("known_spells"), "what is held left the company, what can be held stayed")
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
	ok(look.weapon == "sabre" and look.cid == cid and look.has("forged") and look.has("skills") and look.has("items") and look.has("stock") and not s.players[bob].has("forged"), "Sim.look is the player plus what the company lends")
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
	ok(sim.add_player(cid, "Di", "banker") == 4 and sim.add_player(cid, "Eve", "banker") == 5 and sim.add_player(cid, "Flo", "banker") == 6, "six fit at the table")
	ok(sim.add_player(cid, "Gus", "banker") == 0 and sim.add_player(cid, "Ann", "banker") == 0, "and no more than six")
	var colors := {}
	for p: Dictionary in s.players.values():
		colors[int(p.color)] = true
	ok(colors.size() == 6 and colors.keys().max() <= 5, "six colours for six players")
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


func _seen(sim: Sim, seconds := 0.0) -> Array:
	var out := sim.drain_events()
	for i in int(seconds * 30.0):
		sim.step(1.0 / 30.0)
		out.append_array(sim.drain_events())
	return out


func _of(list: Array, kind: String) -> Array:
	return list.filter(func(e: Dictionary) -> bool: return e.kind == kind)


## Shared money in the open, the host's "ask me first" rule, pings, the end of the tutorial and the steady income (version 5.2).
func _crew() -> void:
	var sim := _fresh()
	var s := sim.state
	var cid := sim.add_company("Acme", false, "engineer")
	var ann := sim.add_player(cid, "Ann", "engineer")
	var bob := sim.add_player(cid, "Bob", "mage")
	var c: Dictionary = s.companies[cid]
	c.cash = 60000.0
	ok(s.rules == {"ask_spend": false, "ask_over": 2000} and s.asks == [] and s.guide_done == false, "a shared game starts with nobody asked and the tutorial open")
	# who spent what
	sim.drain_events()
	var at := _spot(sim, cid, "generator")
	ok(sim.command(bob, "build", {"kind": "generator", "x": at.x, "y": at.y}) == "" and _of(_seen(sim), "spend").is_empty(), "a small purchase ($300) is not announced")
	at = _spot(sim, cid, "factory")
	ok(sim.command(ann, "build", {"kind": "factory", "x": at.x, "y": at.y}) == "", "Ann builds a factory")
	var told := _of(_seen(sim), "spend")
	ok(told.size() == 1 and told[0].pid == ann and told[0].cid == cid and told[0].cost == 2900 and told[0].what == "a factory" and told[0].text == "Ann spent $2,900 on a factory", "everybody is told: %s" % [told.map(func(e: Dictionary) -> String: return e.text)])
	ok(sim.command(bob, "robots", {}) == "", "Bob buys robots")
	told = _of(_seen(sim), "spend")
	ok(told.size() == 1 and told[0].pid == bob and told[0].text == "Bob spent $3,000 on robots", "and Bob's too: %s" % [told.map(func(e: Dictionary) -> String: return e.text)])
	ok(sim.command(bob, "robots", {}) != "" and _of(_seen(sim), "spend").is_empty(), "a refused purchase is not announced")
	ok(sim.command(ann, "loan", {"amount": 1000}) == "" and sim.command(ann, "repay", {"index": 0, "amount": 1000}) != "x" and _of(_seen(sim), "spend").is_empty(), "paying a loan back is not a purchase")
	# the host's rule
	ok(sim.command(bob, "rule", {"ask_spend": true}) == "Only the host can change that" and not s.rules.ask_spend, "only the host sets the rule")
	ok(sim.command(ann, "rule", {"ask_spend": true}) == "" and s.rules.ask_spend and _of(_seen(sim), "rule").size() == 1, "the host switches it on")
	ok(sim.command(ann, "rule", {}) != "" and sim.command(ann, "rule", {"ask_over": 10}) != "" and s.rules.ask_over == 2000, "nonsense rules are refused")
	var cash: float = c.cash
	ok(sim.command(bob, "machine", {}) == "" and c.machine == 1 and s.asks.is_empty(), "under the limit Bob just buys ($800 tractor)")
	_seen(sim)
	cash = c.cash
	var said := sim.command(bob, "research", {"id": "line"})
	var asked := _of(_seen(sim), "ask_spend")
	ok(said != "" and c.cash == cash and not "line" in c.research and s.asks.size() == 1, "over it the purchase waits: " + said)
	ok(asked.size() == 1 and asked[0].pid == bob and asked[0].cost == 4000 and asked[0].text == "Bob wants to spend $4,000 on assembly lines" and asked[0].id == s.asks[0].id, "the host is asked: %s" % [asked.map(func(e: Dictionary) -> String: return e.text)])
	ok(sim.command(bob, "research", {"id": "deep"}).contains("last request") and s.asks.size() == 1, "one request at a time from each player")
	ok(sim.command(ann, "research", {"id": "deep"}) == "" and "deep" in c.research, "the host is never asked about their own spending")
	ok(sim.command(bob, "spend_answer", {"id": asked[0].id, "ok": true}) == "Only the host answers that" and s.asks.size() == 1, "a guest can't answer for the host")
	_seen(sim)
	cash = c.cash
	ok(sim.command(ann, "spend_answer", {"id": asked[0].id, "ok": true}) == "" and "line" in c.research and c.cash == cash - 4000.0 and s.asks.is_empty(), "yes: it is bought there and then")
	var after := _seen(sim)
	ok(_of(after, "ask_spend_done").size() == 1 and _of(after, "ask_spend_done")[0].ok and _of(after, "ask_spend_done")[0].pid == bob and _of(after, "spend").size() == 1 and _of(after, "spend")[0].text == "Bob spent $4,000 on assembly lines", "and everybody hears the yes: " + String(_of(after, "ask_spend_done")[0].text))
	ok(sim.command(ann, "spend_answer", {"id": asked[0].id, "ok": true}) != "", "an answer to a request that is gone is refused")
	cash = c.cash
	sim.command(bob, "research", {"id": "ward"})
	var id: int = s.asks[0].id
	ok(sim.command(ann, "spend_answer", {"id": id, "ok": false}) == "" and not "ward" in c.research and c.cash == cash and s.asks.is_empty(), "no: nothing is bought")
	after = _seen(sim)
	ok(_of(after, "ask_spend_done").size() == 1 and not _of(after, "ask_spend_done")[0].ok and _of(after, "spend").is_empty(), "and everybody hears the no: " + String(_of(after, "ask_spend_done")[0].text))
	sim.command(bob, "research", {"id": "ward"})
	after = _seen(sim, Sim.Crew.ASK_WAIT - 2.0)
	ok(s.asks.size() == 1 and _of(after, "ask_spend_done").is_empty(), "it waits 30 s for the host")
	after = _seen(sim, 3.0)
	ok(s.asks.is_empty() and _of(after, "ask_spend_done").size() == 1 and not _of(after, "ask_spend_done")[0].ok and _of(after, "ask_spend_done")[0].why == "late" and not "ward" in c.research and c.cash == cash, "no answer is a no: " + String(_of(after, "ask_spend_done")[0].text))
	sim.command(bob, "research", {"id": "ward"})
	c.cash = 10.0
	ok(sim.command(ann, "spend_answer", {"id": s.asks[0].id, "ok": true}) == "" and not "ward" in c.research, "a yes that can't be paid any more buys nothing")
	after = _seen(sim)
	ok(not _of(after, "ask_spend_done")[0].ok and String(_of(after, "ask_spend_done")[0].text).contains("failed"), "and says why: " + String(_of(after, "ask_spend_done")[0].text))
	c.cash = 60000.0
	ok(sim.command(bob, "research", {"id": "zzz"}) == "Nobody can research that" and s.asks.is_empty(), "what would be refused anyway is refused at once, not asked")
	sim.command(bob, "research", {"id": "ward"})
	sim.drop_player(bob)
	after = _seen(sim, 1.0)
	ok(s.asks.is_empty() and _of(after, "ask_spend_done").size() == 1 and _of(after, "ask_spend_done")[0].why == "gone", "a request ends when whoever asked leaves")
	bob = sim.add_player(cid, "Bob", "mage")
	ok(sim.command(ann, "rule", {"ask_over": 500}) == "" and s.rules.ask_over == 500 and sim.command(bob, "machine", {}) != "" and s.asks.size() == 1 and s.asks[0].cost == 2600, "the host may lower the limit")
	var kept: Dictionary = JSON.parse_string(JSON.stringify(sim.to_save()))
	var other := Sim.new(1)
	ok(other.from_save(kept) and other.state.rules.ask_spend and other.state.rules.ask_over == 500 and other.state.asks.is_empty(), "the rule is saved, open requests are not")
	ok(sim.command(ann, "rule", {"ask_spend": false}) == "" and sim.command(ann, "spend_answer", {"id": s.asks[0].id, "ok": false}) == "", "the host switches it off")
	ok(sim.command(bob, "research", {"id": "ward"}) == "" and "ward" in c.research, "and Bob spends freely again")
	# pings
	_seen(sim)
	ok(Sim.PING_TIME == 6.0, "a ping lasts 6 s")
	ok(sim.command(bob, "ping", {"at": [100.0, 90.0], "what": "ground", "id": 0}) == "", "Bob pings the ground")
	var pings := _of(_seen(sim), "ping")
	ok(pings.size() == 1 and pings[0].pid == bob and pings[0].at == Vector2(100, 90) and pings[0].what == "ground" and pings[0].id == 0 and pings[0].name == "Bob" and pings[0].color == s.players[bob].color, "everybody gets it: %s" % [pings])
	var hq := sim.hq_bid(cid)
	ok(sim.command(bob, "ping", {"at": Vector2(5, 5), "what": "build", "id": hq}) == "", "a building")
	pings = _of(_seen(sim), "ping")
	ok(pings.size() == 1 and pings[0].what == "build" and pings[0].id == hq and pings[0].at == Sim.build_pos(s.builds[hq]) and pings[0].label == "Headquarters", "the mark sits on the building itself")
	ok(sim.command(bob, "ping", {"at": [100.0, 90.0], "what": "foe", "id": 424242}) == "" and _of(_seen(sim), "ping")[0].what == "ground", "a creature that is gone becomes a ping on the ground")
	ok(sim.command(bob, "ping", {"at": [100.0, 90.0]}) == "Too many pings. Wait a moment" and _of(_seen(sim), "ping").is_empty(), "the fourth in 5 s is refused")
	ok(sim.command(ann, "ping", {"at": [10.0, 10.0]}) == "", "each player has a count of their own")
	_seen(sim, 5.1)
	ok(sim.command(bob, "ping", {"at": [100.0, 90.0]}) == "", "5 s later Bob may ping again")
	_seen(sim, 5.1)
	for junk: Variant in [null, "x", [1], [NAN, 2.0], Vector2(-5, 3), Vector2(1.0e9, 3), {}]:
		ok(sim.command(bob, "ping", {"at": junk}) == "Point at a spot on the land", "a ping at %s is refused" % [junk])
	if sim.need_foes():
		_seen(sim, 0.3)
		var fid: int = s.regions.hills.fid
		ok(fid != 0 and sim.command(ann, "ping", {"at": [1.0, 1.0], "what": "foe", "id": fid}) == "", "a creature")
		pings = _of(_seen(sim), "ping")
		ok(pings.size() == 1 and pings[0].what == "foe" and pings[0].id == fid and pings[0].at.distance_to(World.lair("hills")) < 1.0 and s.siege.is_empty(), "the mark sits on the sleeping Warden, and does not wake him")
	# the tutorial's end
	ok(s.guide_done and s.guide_gift and not Sim.Crew.has_free(s, cid, "factory"), "a company that bought its own factory is past the tutorial, with no gift")
	var two := _fresh()
	var c2 := two.add_company("Acme", false, "engineer")
	var p1 := two.add_player(c2, "Ann", "engineer")
	var p2 := two.add_player(c2, "Bob", "mage")
	_seen(two, 3.0)
	ok(not two.state.guide_done and not two.state.guide_gift, "a new company is still in the tutorial")
	ok(two.command(p2, "guide", {"skip": true}) == "" and two.state.guide_done and not two.state.guide_gift and not Sim.Crew.has_free(two.state, c2, "factory"), "closing the goal card ends it for the company, without the gift")
	var done := _of(_seen(two), "guide")
	ok(done.size() == 1 and done[0].what == "done" and done[0].why == "skip" and not done[0].gift, "and says so once")
	two.command(p1, "guide", {"skip": true})
	ok(_of(_seen(two, 2.0), "guide").is_empty(), "not twice")
	var raw: Dictionary = two.to_save()
	var old_state: Dictionary = JSON.to_native(raw.state)
	for k: String in ["guide_done", "guide_gift", "rules", "asks"]:
		old_state.erase(k)
	raw.state = JSON.from_native(old_state)
	var old := Sim.new(1)
	ok(old.from_save(JSON.parse_string(JSON.stringify(raw))) and old.state.guide_done == false and old.state.rules == {"ask_spend": false, "ask_over": 2000} and old.state.asks == [], "a save from before these rules opens, tutorial still open")
	raw = sim.to_save()
	old_state = JSON.to_native(raw.state)
	for k: String in ["guide_done", "guide_gift", "rules", "asks"]:
		old_state.erase(k)
	raw.state = JSON.from_native(old_state)
	ok(old.from_save(JSON.parse_string(JSON.stringify(raw))) and old.state.guide_done == true and old.state.guide_gift == true, "and one with a factory is past it")
	# steady income leaves one-off money out
	var three := _fresh()
	var c3 := three.add_company("Acme", false, "engineer")
	three.add_player(c3, "Ann", "engineer")
	var co: Dictionary = three.state.companies[c3]
	for i in 36:
		three.pay(c3, 25.0, "Sales")
		_seen(three, 5.0)
	var steady: float = co.steady
	var profit: float = co.profit
	three.drain_events()
	three.pay(c3, 2102.0, "Sold 40 steel")
	var one := _of(three.drain_events(), "cash")
	three.pay(c3, 25.0, "Sales")
	var usual := _of(three.drain_events(), "cash")
	var top := 0.0
	var top_steady := 0.0
	for i in 12:
		three.pay(c3, 25.0, "Sales")
		_seen(three, 5.0)
		top = maxf(top, co.profit)
		top_steady = maxf(top_steady, co.steady)
	print("       steady income %d a minute, profit %d; after one sale of $2,102: steady at most %d, profit up to %d" % [steady, profit, top_steady, top])
	ok(steady > 200.0 and steady < 320.0, "steady income is what comes in by itself ($300 a minute of sales, less wages): %d" % steady)
	ok(top > profit + 1000.0, "the old number jumps with one big sale (%d -> %d)" % [profit, top])
	ok(absf(top_steady - steady) < 30.0, "the steady one does not (%d -> %d)" % [steady, top_steady])
	ok(one.size() == 1 and one[0].get("once", false) == true and one[0].n == 2102 and not usual[0].has("once"), "the sale comes as a one-off event of its own")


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
	# none of the shared-company rules leak into versus
	sim.drain_events()
	var at := _spot(sim, a, "generator")
	s.companies[a].cash = 9000.0
	ok(sim.command(a, "robots", {}) == "" and sim.drain_events().all(func(e: Dictionary) -> bool: return not e.kind in ["spend", "ask_spend", "guide"]), "versus: purchases are not announced")
	ok(sim.command(a, "ping", {"at": [50.0, 50.0]}) == "Not in this mode" and sim.command(a, "rule", {"ask_spend": true}) == "Not in this mode" and sim.command(a, "spend_answer", {"id": 1, "ok": true}) == "Not in this mode" and sim.command(a, "guide", {"skip": true}) == "Not in this mode", "versus: no pings, rules or tutorial skip")
	for i in 90:
		sim.step(1.0 / 30.0)
	ok(not s.has("rules") and not s.has("asks") and not s.has("guide_done") and not s.companies[a].has("free") and at.x >= 0 and Checks.build_cost(s, a, "factory") == 2900, "versus: no new state, no free factory")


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
	guest.command("travel", {"to": "camp"})
	await _wait(SimSiege.CANNON_FLIGHT)
	ok(heard.host.size() == 2 and heard.guest.size() == 2 and heard.guest[1].what == "land", "and both see it land")
	ok(guest.state.cannon.shells.is_empty() and host.state.cannon.shells.is_empty(), "the shell is gone on both")
	# and travels: the pad, the trip and what holds them back are on the guest's machine too
	var pad: int = hs._place(1, Sim.Warp.KIND, int(hs.hq_pos(1).x / Defs.CELL) + 12, int(hs.hq_pos(1).y / Defs.CELL))
	var went := []
	guest.events.connect(func(list: Array) -> void: went.append_array(list.filter(func(e: Dictionary) -> bool: return e.kind == "warp" and int(e.pid) == 2)))
	for f: Dictionary in hs.state.foes.values():
		f.hp = 0.0
	await _wait(Sim.Warp.QUIET + 0.5)
	ok(Sim.Warp.pad_of(guest.state, 1) == pad and Sim.Warp.way(guest.state, 2) == "camp" and Sim.Warp.held(guest.state, 2, "camp") == "", "the guest is offered the trip: %s" % Sim.Warp.can(guest.state, 2, "camp"))
	guest.command("travel", {"to": "camp"})
	await _wait(1.0)
	ok(not Sim.Warp.going(guest.state, 2).is_empty(), "and sees it charge")
	await _wait(Sim.Warp.TIME.camp)
	ok(went.size() == 1 and went[0].at.distance_to(Sim.build_pos(hs.state.builds[pad])) <= Sim.Warp.REACH, "then the guest's own machine moves them")
	# the guest's class ultimate: the host answers it and both machines are told (version 5.6)
	var moved := {"host": [], "guest": []}
	host.events.connect(func(list: Array) -> void: moved.host.append_array(list.filter(func(e: Dictionary) -> bool: return e.kind == "move")))
	guest.events.connect(func(list: Array) -> void: moved.guest.append_array(list.filter(func(e: Dictionary) -> bool: return e.kind == "move")))
	host.state.players[2]["kit"] = ["sight", "spring"]
	fb.act = "storm"
	guest.fighter(fb.to_net(), [{"kind": "move", "what": "storm"}])
	await _wait(0.6)
	ok(moved.host.size() >= 1 and moved.guest.size() >= 1 and moved.host[0].what == "storm" and moved.guest[0].what == "storm" and int(moved.guest[0].pid) == 2, "the guest's Bullet Storm starts on the host and both machines see it")
	fb.act = "idle"
	guest.fighter(fb.to_net(), [])
	await _wait(0.8)
	ok(moved.guest.any(func(e: Dictionary) -> bool: return e.what == "storm_end"), "and both see it end")
	# the host fires, the guest joins: one merger, and the guest hears the offer (version 6.4)
	moved.guest.clear()
	host.state.players[1]["kit"] = ["edge", "guard"]
	host.sim.foes.mv.bars.clear()
	host.sim.foes.ult_end.clear()
	host.sim.foes.mv.offers.clear()      # of the storm above
	var beside: Vector2 = fb.pos
	host.state.fighters[1].x = beside.x + 3.0
	host.state.fighters[1].y = beside.y
	host.sim.foes.from_fighter(1, {"kind": "move", "what": "cuts"})
	await _wait(0.5)
	guest.fighter(fb.to_net(), [{"kind": "move", "what": "merge"}])
	await _wait(0.8)
	ok(moved.guest.any(func(e: Dictionary) -> bool: return e.what == "offer" and 2 in e["for"]) and moved.guest.any(func(e: Dictionary) -> bool: return e.what == "merger" and int(e.pid) == 1 and int(e.with) == 2), "the host fires, the guest joins, and the guest is told of both")
	await _wait(3.5)
	# a blade hit of the guest loads their gun: the host says so, and the guest's own word for it counts for nothing (version 5.10)
	host.sim.foes.mags[2] = {"gun": "pistol", "n": 2, "t": -9.0, "kept": {}}
	host.state.players[2]["gun"] = "pistol"
	var hog: int = host.sim.foes.spawn("brute", fb.pos + Vector2(1.6, 0), 0)
	moved.guest.clear()
	guest.fighter(fb.to_net(), [{"kind": "move", "what": "load", "gun": "pistol"}, {"kind": "strike", "fid": hog, "dmg": 5.0, "posture": 1.0, "heavy": false, "act": "swing1", "blow": 1}])
	await _wait(0.6)
	var fed: Array = moved.guest.filter(func(e: Dictionary) -> bool: return e.what == "load")
	ok(host.sim.foes.mags[2].n == 3 and fed.size() == 1 and int(fed[0].pid) == 2 and fed[0].gun == "pistol", "the guest's blade hit loads one bullet on the host, and the guest hears of it: %d in the gun, %d word" % [host.sim.foes.mags[2].n, fed.size()])
	host.state.foes.erase(hog)
	ok(heard.said.any(func(t: String) -> bool: return t.begins_with("The cannon is reloading")) and heard.said.any(func(t: String) -> bool: return t == Sim.Warp.NO_PAD), "refusals reach the guest in words: %s" % [heard.said.filter(func(t: String) -> bool: return t != "")])
	# shared money over the wire: the rule, the request, the answer and a ping reach both machines
	var crew := {"host": [], "guest": []}
	host.events.connect(func(list: Array) -> void: crew.host.append_array(list.filter(func(e: Dictionary) -> bool: return e.kind in ["spend", "ask_spend", "ask_spend_done", "ping", "rule"])))
	guest.events.connect(func(list: Array) -> void: crew.guest.append_array(list.filter(func(e: Dictionary) -> bool: return e.kind in ["spend", "ask_spend", "ask_spend_done", "ping", "rule"])))
	c.cash = 20000.0
	guest.command("rule", {"ask_spend": true})
	host.command("rule", {"ask_spend": true})
	await _wait(0.6)
	ok(host.state.rules.ask_spend and guest.state.get("rules", {}).get("ask_spend", false) and crew.guest.size() == 1 and crew.guest[0].kind == "rule", "the host's rule reaches the guest, and the guest can't set it")
	guest.command("research", {"id": "deep"})
	await _wait(0.8)
	ok(host.state.asks.size() == 1 and guest.state.get("asks", []).size() == 1 and not "deep" in c.research and crew.host.any(func(e: Dictionary) -> bool: return e.kind == "ask_spend" and e.pid == 2), "the guest's big purchase waits and the host is asked")
	host.command("spend_answer", {"id": host.state.asks[0].id, "ok": true})
	await _wait(0.8)
	ok("deep" in c.research and host.state.asks.is_empty() and guest.state.asks.is_empty(), "the host says yes and it is bought")
	ok(crew.guest.any(func(e: Dictionary) -> bool: return e.kind == "ask_spend_done" and e.ok) and crew.guest.any(func(e: Dictionary) -> bool: return e.kind == "spend" and e.text == "Bob spent $2,500 on deep drilling"), "the guest hears the yes and the purchase")
	host.command("rule", {"ask_spend": false})
	guest.command("ping", {"at": [mark.x, mark.y], "what": "ground", "id": 0})
	await _wait(0.6)
	var hp: Array = crew.host.filter(func(e: Dictionary) -> bool: return e.kind == "ping")
	var gp: Array = crew.guest.filter(func(e: Dictionary) -> bool: return e.kind == "ping")
	ok(hp.size() == 1 and gp.size() == 1 and gp[0].pid == 2 and gp[0].name == "Bob" and gp[0].at.is_equal_approx(mark), "the guest's ping shows on both machines")
	# dropping and coming back
	guest.stop()
	await _wait(1.5)
	ok(not host.state.players[2].on and not host.state.fighters.has(2) and host.state.players.size() == 2 and host.state.companies.size() == 1, "the guest drops: the seat waits, the fighter is gone, the company carries on")
	var again := _session("C")
	again.join("127.0.0.1", {"me": "Bob", "ceo": "mage"})
	await _wait(2.0)
	ok(again.my_pid == 2 and host.state.players[2].on and host.state.players[2].weapon == "sabre" and again.state.players[2].weapon == "sabre", "the same name comes back as the same player, sabre and all")
	var third := _session("D")
	third.ticket = "another machine"
	third.join("127.0.0.1", {"me": "Bob", "ceo": "banker"})
	await _wait(2.0)
	ok(third.my_pid == 3 and host.state.players[3].name != "Bob" and host.state.players[2].on, "a second Bob gets a seat and a name of his own: " + String(host.state.players.get(3, {}).get("name", "")))
	for s: Session in [again, third, host]:
		s._practice = true
		s.stop()
