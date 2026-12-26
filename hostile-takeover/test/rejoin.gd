extends SceneTree
## A friend whose game crashes and who is back before the host noticed gets the same seat, a namesake does not, and two versions of the game are told so.
## XDG_DATA_HOME=/tmp/rejoin-test godot --headless --path . -s test/rejoin.gd

const PORT := 24730

var bad := 0
var why := {}
var said := {}


func ok(yes: bool, what: String) -> void:
	bad += 0 if yes else 1
	print("ok     " if yes else "FAILED ", what)


func _init() -> void:
	_go.call_deferred()


func _session(name: String, ticket := "", version := "") -> Session:
	var top := Node.new()
	top.name = name
	root.add_child(top)
	set_multiplayer(MultiplayerAPI.create_default_interface(), top.get_path())
	var s := Session.new()
	s.name = "Session"
	s.port = PORT
	s.ticket = ticket
	if version != "":
		s.version = version
	why[name] = []
	said[name] = []
	s.ended.connect(func(t: String) -> void: why[name].append(t))
	s.reply.connect(func(t: String) -> void: said[name].append(t))
	top.add_child(s)
	return s


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _go() -> void:
	Session.folder = "user://rejoin/"
	DirAccess.make_dir_recursive_absolute(Session.folder)
	var host := _session("host")
	ok(host.play({"name": "Acme", "me": "Ann", "seed": 5, "klass": "blade"}, true) == "", "Ann hosts")
	var bob := _session("bob", "ticket-bob")
	bob.join("127.0.0.1", {"me": "Bob", "klass": "gun"})
	await _wait(2.0)
	ok(bob.my_pid == 2, "Bob sits down")
	SimDeck.add(host.sim, 2, "gold")
	SimPacks.give(host.sim, 2, "rare", "farm")
	var packs := Packs.of(host.state.players[2]).size()

	# the host still thinks he is there
	ok(host.state.players[2].on, "his game is gone, and the host has not noticed")
	var back := _session("back", "ticket-bob")
	back.join("127.0.0.1", {"me": " Bob ", "klass": "gun"})
	await _wait(2.0)
	ok(back.my_pid == 2 and host.state.players.size() == 2 and host.state.players[2].on, "back at once, he gets his own seat")
	ok(SimDeck.every(back.state.players[2]).size() == 1 and Packs.of(back.state.players[2]).size() == packs, "with his cards and packs")
	ok(host._seats.values() == [2] and bob.role == Session.Role.NONE and why.bob == [Session.LOST], "and the old connection is closed: %s" % [why.bob])

	# somebody else called Bob
	var other := _session("other", "ticket-other")
	other.join("127.0.0.1", {"me": "Bob", "klass": "gun"})
	await _wait(2.0)
	ok(other.my_pid == 3 and host.state.players[3].name == "Bob II" and host.state.players[2].on and back.my_pid == 2, "another Bob gets a seat of his own")
	ok(not var_to_str(other.state).contains("ticket-bob"), "nobody is shown a ticket")
	other.stop()

	# two versions
	var newer := _session("newer", "ticket-new", "99.1")
	newer.join("127.0.0.1", {"me": "Cy", "klass": "blast"})
	await _wait(2.0)
	ok(newer.role == Session.Role.NONE and why.newer.size() == 1 and why.newer[0].contains("99.1") and why.newer[0].contains(host.version), "another version is told why: %s" % [why.newer])
	ok(said.host.size() == 1 and said.host[0].contains("99.1") and host.state.players.size() == 3, "so is the host, and no seat is made: %s" % [said.host])

	# the ticket of this machine stays the same
	var mine := _session("mine")
	var first := mine._my_ticket()
	ok(first.length() == 32 and _session("mine2")._my_ticket() == first, "a machine keeps its ticket")
	for s: Session in [back, host]:
		s.stop()
	await _wait(0.3)
	print("rejoin: ", "all fine" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)
