extends SceneTree
## Cards in co-op: a host and a guest over localhost (port 24692). The guest gets packs, rips one, builds, fights with a card, and the two trade.
## Everything is checked on both machines' own copy of the game. godot --headless --path . -s test/deck_net.gd        (nothing is saved)

const PORT := 24692
const DT := 1.0 / 30.0

var bad := 0
var host: Session
var guest: Session
var heard := {"host": [], "guest": []}      # the events each machine was told
var said: Array[String] = []                # answers the guest got to commands


func ok(yes: bool, what: String) -> void:
	print("ok   " if yes else "FAIL ", what)
	bad += 0 if yes else 1


func _init() -> void:
	_go.call_deferred()


func _session(called: String) -> Session:
	var top := Node.new()
	top.name = called
	root.add_child(top)
	set_multiplayer(MultiplayerAPI.create_default_interface(), top.get_path())
	var s := Session.new()
	s.name = "Session"
	s.port = PORT
	s._practice = true
	top.add_child(s)
	s.events.connect(func(list: Array) -> void: heard[called].append_array(list))
	return s


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _told(who: String, kind: String, what: String, pid: int) -> Array:
	return heard[who].filter(func(e: Dictionary) -> bool: return e.kind == kind and e.get("what", "") == what and int(e.get("pid", 0)) == pid)


## One fighter of each, standing still at headquarters
func _stand(s: Session, at: Vector2) -> Fighter:
	var f := Fighter.new(s.my_pid, Sim.look(s.state, s.my_pid))
	f.pos = at
	s.fighter(f.to_net(), [])
	return f


func _go() -> void:
	host = _session("host")
	ok(host.play({"name": "Acme", "me": "Ann", "seed": 5, "ceo": "mage", "klass": "blade"}, true) == "", "hosting")
	host._practice = true
	host.state.guide_done = true            # 5.19: the first pack waits for the end of the start guide
	guest = _session("guest")
	guest.join("127.0.0.1", {"me": "Bob", "ceo": "mage", "klass": "blade"})
	guest.reply.connect(func(t: String) -> void: said.append(t))
	await _wait(2.0)
	ok(guest.my_pid == 2, "a guest is in")
	var hq := host.sim.hq_pos(1)
	var a := _stand(host, hq + Vector2(2, 3))
	var b := _stand(guest, hq + Vector2(3.5, 3))
	await _wait(1.5)
	ok(Packs.of(guest.state.players[2]).size() == 1 and Packs.of(guest.state.players[1]).size() == 1, "both get a first pack, and the guest sees both")
	ok(_told("guest", "pack", "got", 2).size() == 1, "the guest is told about theirs")

	# the guest rips it
	guest.command("pack", {"id": Packs.of(guest.state.players[2])[0].id})
	await _wait(0.8)
	var ripped := _told("guest", "pack", "open", 2)
	ok(ripped.size() == 1 and ripped[0].cards.size() == 3, "the guest rips it and sees three cards %s" % [ripped[0].cards.map(func(c: Dictionary) -> String: return c.id) if not ripped.is_empty() else said])
	ok(Packs.of(guest.state.players[2]).is_empty() and SimDeck.every(guest.state.players[2]).size() == 3, "they are in the guest's own copy of their bag")

	# a build: put a known card on the roll, over the wire
	SimDeck.reach(host.sim, 1, 3)
	var burn := SimDeck.add(host.sim, 2, "burn")
	var wide := SimDeck.add(host.sim, 2, "wide")
	await _wait(0.8)
	guest.command("deck", {"do": "put", "c": burn.c, "slot": "roll"})
	guest.command("deck", {"do": "put", "c": wide.c, "slot": "roll"})
	await _wait(0.8)
	ok(Deck.of(guest.state.players[2]).on.get("roll", []).map(func(c: Dictionary) -> String: return c.id) == ["burn", "wide"], "the guest stacks two cards on the roll %s" % [said])

	# the guest rolls next to an enemy
	var spot := b.pos
	var fid: int = host.sim.foes.spawn("enforcer", spot + Vector2(1.5, 0))
	host.state.foes[fid].act = "idle"
	host.state.foes[fid]["still"] = true
	await _wait(0.5)
	var full: float = host.state.foes[fid].hp
	var free := func(_at: Vector2) -> bool: return false
	var seen_zone := false
	var closest := INF
	for i in 75:
		var inp := {"move": Vector2.RIGHT if i < 12 else Vector2.ZERO, "aim": spot + Vector2(3, 0), "attack": false, "attack_hit": false, "guard": false, "guard_hit": false, "roll_hit": i == 3, "flask_hit": false, "spell": 0, "state": guest.state, "ammo": 0}
		guest.fighter(b.to_net(), b.step(DT, inp, guest.state.foes, free, guest.state.get("zones", []), guest.state.get("shots", [])))
		host.fighter(a.to_net(), [])
		await _wait(DT)
		for z: Dictionary in guest.state.get("zones", []):
			if z.kind == "card" and z.id == "burn":
				seen_zone = true
				closest = minf(closest, Vector2(z.x, z.y).distance_to(spot))
	ok(_told("guest", "card", "use", 2).size() >= 1 and _told("host", "card", "use", 2).size() >= 1, "the guest's roll sets the cards off, and both machines hear it")
	ok(seen_zone and closest < 5.0, "the guest sees the burning ground, where they rolled (%.1f m)" % closest)
	ok(not host.state.foes.has(fid) or host.state.foes[fid].hp < full, "and the enemy is hurt by it on the host")
	host.state.foes.erase(fid)

	# too soon after a fight: the guest is told why
	said.clear()
	guest.command("deck", {"do": "off", "c": wide.c})
	await _wait(0.6)
	ok(said.size() == 1 and said[0] != "", "no swapping right after a fight: %s" % [said])
	for f: Fighter in [a, b]:
		f.pos = hq + Vector2(2.0 + f.pid, 3)
	for i in 30:                          # they catch their breath
		if SimDeck.can_change(host.state, 2) == "" and SimDeck.can_change(host.state, 1) == "":
			break
		guest.fighter(b.to_net(), [])
		host.fighter(a.to_net(), [])
		await _wait(0.5)
	await _wait(0.8)
	ok(SimDeck.can_change(host.state, 2) == "" and SimDeck.can_change(guest.state, 2) == "", "then they can again, and both machines agree")

	# a trade: the guest offers, the host says yes
	var gold := SimDeck.add(host.sim, 1, "gold")
	var crow := SimDeck.add(host.sim, 2, "crow")
	await _wait(0.8)
	guest.command("deck", {"do": "ask", "to": 1, "give": [crow.c], "want": [gold.c]})
	await _wait(0.8)
	ok(SimDeck.asked(host.state, 1) == [2] and _told("host", "deck", "ask", 1).size() == 1, "the guest's offer reaches the host")
	host.command("deck", {"do": "yes", "from": 2})
	await _wait(0.8)
	ok(not Deck.find(Deck.bag(guest.state.players[2]), gold.c).is_empty() and not Deck.find(Deck.bag(guest.state.players[1]), crow.c).is_empty(), "both cards change hands, on the guest's copy too")
	ok(_told("guest", "deck", "traded", 2).size() == 1, "and the guest is told")
	# and the other way round, refused
	host.command("deck", {"do": "ask", "to": 2, "give": [crow.c], "want": [gold.c]})
	await _wait(0.8)
	ok(SimDeck.asked(guest.state, 2) == [1], "the host's offer reaches the guest")
	guest.command("deck", {"do": "no", "from": 1})
	await _wait(0.8)
	ok(SimDeck.asked(guest.state, 2) == [] and _told("host", "deck", "refused", 1).size() == 1 and not Deck.find(Deck.bag(host.state.players[2]), gold.c).is_empty(), "and the guest can say no")

	# leaving and coming back keeps it all, and a pack can be put by for somebody who left
	var had := SimDeck.every(host.state.players[2]).size()
	guest.stop()
	await _wait(0.8)
	ok(SimPacks.give(host.sim, 2, "rare", "farm") > 0, "a pack is put by for a player who left")
	heard["back"] = []
	guest = _session("back")
	guest.join("127.0.0.1", {"me": "Bob", "ceo": "mage", "klass": "blade"})
	await _wait(2.0)
	ok(guest.my_pid == 2 and SimDeck.every(guest.state.players[2]).size() == had and Packs.of(guest.state.players[2]).size() == 1, "back again: %d cards, and the pack waits" % had)
	guest.stop()
	host.stop()
	await _wait(0.3)
	print("deck_net: ", "all fine" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)
