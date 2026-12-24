extends SceneTree
## A host and a guest in one process: does the guest get the nests, the crates and the map, and are the rare things sent rarely?
## Also: an old saved game is refused. Writes to user://, so run it with its own XDG_DATA_HOME.

var bad := 0


func ok(yes: bool, what: String) -> void:
	bad += 0 if yes else 1
	print("ok     " if yes else "FAILED ", what)


func _init() -> void:
	_go.call_deferred()


func _session(name: String) -> Session:
	var top := Node.new()
	top.name = name
	root.add_child(top)
	set_multiplayer(MultiplayerAPI.create_default_interface(), top.get_path())
	var s := Session.new()
	s.name = "Session"
	top.add_child(s)
	return s


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _go() -> void:
	var host := _session("A")
	for path in ["res://test/sim_old_save.json", "res://test/sim_v2_save.json"]:
		var f := FileAccess.open(Session.SAVE, FileAccess.WRITE)
		f.store_string(JSON.stringify({"seed": 3, "cid": 1, "sim": JSON.parse_string(FileAccess.get_file_as_string(path))}))
		f.close()
		var no := host.resume()
		ok(no.contains("Start a new one") and host.role == Session.Role.NONE and host.sim == null, "refused: " + no)
	for text in ["{}", "[1]", "{\"sim\": 5}", "rubbish"]:
		var f := FileAccess.open(Session.SAVE, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		ok(host.resume() != "" and host.sim == null, "no crash on " + text)
	ok(host.play({"name": "Host", "seed": 5, "rivals": 2}, true) == "", "hosting")
	host.save()
	var guest := _session("B")
	guest.join("127.0.0.1", {"name": "Guest", "ceo": "mage"})
	await _wait(2.0)
	ok(guest.my_pid == 2 and guest.my_cid == host.my_cid and host.state.companies.size() == 1, "the guest sits in the host's company as player 2")
	ok(guest.my_cid > 0 and guest.state.get("nests", {}).size() == host.state.nests.size() and guest.state.caches == host.state.caches and guest.state.seen == host.state.seen, "the guest knows the nests, crates and map")
	var peer: int = host._seats.keys()[0] if not host._seats.is_empty() else 0
	var was: Dictionary = host._told[peer].duplicate()
	host.sim.hurt_nest(1, 5.0, 1, "melee")
	host.state.caches[1].open = true
	SimNests.look(host.sim, guest.my_cid, Vector2i(18, 4))
	await _wait(1.0)
	ok(guest.state.nests[1].hp == host.state.nests[1].hp and guest.state.nests[1].hp < guest.state.nests[1].max, "a hit nest arrives")
	ok(guest.state.caches[1].open and guest.state.seen[guest.my_cid] == host.state.seen[guest.my_cid] and host._told[peer] != was, "and so does what changes rarely")
	was = host._told[peer].duplicate()
	await _wait(1.0)
	ok(host._told[peer] == was, "which is not sent again")
	var part := {}
	for k: String in host.state:
		if not k in Session.FAST and not k in Session.RARE:
			part[k] = host.state[k]
	print("slow snapshot %d bytes, crates and map %d bytes" % [Session._pack(part).size(), Session._pack({"seen": host.state.seen, "caches": host.state.caches}).size()])
	guest.stop()
	host.stop()
	ok(host.resume() == "" and host.state.nests.size() > 0, "a new save loads")
	host.stop()
	print("world_net: ", "all fine" if bad == 0 else "%d failed" % bad)
	quit(bad)
