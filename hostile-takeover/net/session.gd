class_name Session
extends Node
## Runs one game: alone, as the host, or as a guest. The host owns the rules. Everyone owns their own fighter.

signal started(pid: int, seed_number: int)
signal events(list: Array)
signal reply(text: String)
signal ended(why: String)
signal code_ready(code: String, note: String)

enum Role { NONE, HOST, GUEST }

const PORT := 24650
const MOST_PLAYERS := 4
const STEP := 1.0 / 30.0
const FAST := ["t", "anger", "foes", "shots", "zones", "fighters", "boss", "trucks", "rift"]
const RARE := ["seen", "caches"]          # sent only when they have changed
const SAVE := "user://hostile-takeover-5.json"

var port := PORT                         # tests that run side by side each take their own
var role: Role = Role.NONE
var sim: Sim
var state := {}
var my_pid := 0                           # me as a fighter
var my_cid := 0                           # the company I work for

var _seats := {}                         # peer id -> player
var _told := {}                          # peer id -> what it last got of the rare things
var _left := 0.0
var _fast := 0.0
var _slow := 0.0
var _save := 0.0
var _hello := {}
var _practice := false
var code := ""                           # what friends type to join, "" while it is being worked out
var code_note := ""                      # why friends outside your home may not get in
var _router: Thread
var _opened: UPNP                        # the router whose door we opened, so we can close it again
var _tries: Array[String] = []           # addresses still to try when joining
var _try_port := PORT
var _trying := 0.0


func _ready() -> void:
	multiplayer.peer_disconnected.connect(_on_guest_left)
	multiplayer.connected_to_server.connect(func() -> void: _join.rpc_id(1, String(_hello.get("me", _hello.get("name", ""))), String(_hello.get("ceo", "engineer"))))
	multiplayer.connection_failed.connect(_next_try)
	multiplayer.server_disconnected.connect(func() -> void: stop("The host closed the game"))


# ---------------------------------------------------------------- starting and stopping

func play(info: Dictionary, open_to_friends: bool) -> String:
	## Starts a new game on this machine.
	if open_to_friends:
		var peer := ENetMultiplayerPeer.new()
		if peer.create_server(port, MOST_PLAYERS - 1) != OK:
			return "Couldn't open the game. Is another one running?"
		multiplayer.multiplayer_peer = peer
		_open_door()
	_practice = info.get("practice", false)
	sim = Sim.new(int(info.get("seed", randi() % 1000000)))
	sim.set_mode("together")              # one company for everybody at the table; info.rivals is no longer read
	my_cid = sim.add_company(info.get("name", "Acme"), false, info.get("ceo", "engineer"))
	my_pid = sim.add_player(my_cid, String(info.get("me", "")) if String(info.get("me", "")).strip_edges() != "" else "Boss", info.get("ceo", "engineer"))
	_begin()
	return ""


func resume(open_to_friends := false) -> String:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE)) if FileAccess.file_exists(SAVE) else null
	if not data is Dictionary:
		return "There's no saved game"
	var no := Sim.save_ok(data.get("sim"))
	if no != "":
		return no
	var from := Sim.new(int(data.get("seed", 1)))
	var pid := int(data.get("pid", 0))
	if not from.from_save(data.sim) or not from.state.players.has(pid) or not from.state.companies.has(Sim.firm(from.state, pid)):
		return "The saved game is damaged. Start a new one"
	sim = from
	my_pid = pid
	my_cid = Sim.firm(sim.state, pid)
	sim.state.players[pid].on = true      # friends who come back under the same name get their seat back (Sim.add_player)
	_practice = false
	if open_to_friends:
		var peer := ENetMultiplayerPeer.new()
		if peer.create_server(port, MOST_PLAYERS - 1) != OK:
			return "Couldn't open the game. Is another one running?"
		multiplayer.multiplayer_peer = peer
		_open_door()
	_begin()
	return ""


## Takes a join code or a plain address. A code holds two addresses: the home network's is tried first, because it fails fast.
func join(where: String, info: Dictionary) -> String:
	_hello = info
	where = where.strip_edges()
	var c := JoinCode.read(where)
	_try_port = port
	_tries.clear()
	if not c.is_empty():
		_try_port = c.port
		for a: String in [c.inside, c.outside]:
			if a != "" and not a in _tries:
				_tries.append(a)
	elif where.is_valid_ip_address() or where == "localhost" or (where.contains(".") and not where.contains(" ")):
		_tries.append(where)
	if _tries.is_empty():
		return "That code isn't right. Check it with your host"
	role = Role.GUEST
	_next_try()
	return ""


func _next_try() -> void:
	if role != Role.GUEST or my_pid > 0:
		return
	while not _tries.is_empty():
		var peer := ENetMultiplayerPeer.new()
		if peer.create_client(_tries.pop_front(), _try_port) == OK:
			multiplayer.multiplayer_peer = peer
			_trying = 5.0
			return
	_trying = 0.0
	stop("Couldn't reach that game. The host's firewall or router may be blocking it")


func _process(delta: float) -> void:
	if _trying > 0.0 and role == Role.GUEST:
		if multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			_trying = 0.0
		else:
			_trying -= delta
			if _trying <= 0.0:
				_next_try()


# ---------------------------------------------------------------- the code

## Asks the router to let friends in and to tell us our internet address. That takes a few seconds, so it runs on the side.
func _open_door() -> void:
	code = ""
	code_note = ""
	_close_door()
	_router = Thread.new()
	_router.start(_ask_router)


func _ask_router() -> void:
	var upnp := UPNP.new()
	var outside := ""
	var open := false
	if upnp.discover(2000, 2) == UPNP.UPNP_RESULT_SUCCESS and upnp.get_gateway() and upnp.get_gateway().is_valid_gateway():
		outside = upnp.query_external_address()
		open = upnp.add_port_mapping(PORT, PORT, "Hostile Takeover", "UDP", 14400) == UPNP.UPNP_RESULT_SUCCESS \
			or upnp.add_port_mapping(PORT, PORT, "Hostile Takeover", "UDP", 0) == UPNP.UPNP_RESULT_SUCCESS
	_door_done.call_deferred(upnp if open else null, outside if open else "")


func _door_done(router: UPNP, outside: String) -> void:
	if _router:
		_router.wait_to_finish()
		_router = null
	if role != Role.HOST:                 # the game was closed while the router was thinking
		if router:
			router.delete_port_mapping(PORT, "UDP")
		return
	_opened = router
	var private := outside.begins_with("10.") or outside.begins_with("192.168.") or outside.begins_with("100.") or outside.begins_with("172.")
	if outside == "":
		code_note = "This code works on your home network. Your router didn't open the way for friends elsewhere"
	elif private:
		code_note = "This code works on your home network. Your internet provider may block friends elsewhere"
	code = JoinCode.make("" if private else outside, JoinCode.home_address(), PORT)
	code_ready.emit(code, code_note)


func _close_door() -> void:
	if _opened:
		_opened.delete_port_mapping(PORT, "UDP")
		_opened = null


func _exit_tree() -> void:
	if _router:
		_router.wait_to_finish()
	_close_door()


func _begin() -> void:
	role = Role.HOST
	state = sim.state
	started.emit(my_pid, int(state.seed))


func stop(why := "") -> void:
	if role == Role.HOST:
		save()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	role = Role.NONE
	sim = null
	state = {}
	_seats.clear()
	_told.clear()
	_tries.clear()
	my_pid = 0
	my_cid = 0
	code = ""
	_close_door()
	ended.emit(why)


func save() -> void:
	if role != Role.HOST or _practice or sim == null:
		return
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"seed": state.seed, "pid": my_pid, "sim": sim.to_save()}))
		f.close()
		DirAccess.rename_absolute(SAVE + ".tmp", SAVE)


# ---------------------------------------------------------------- what players do

func command(what: String, args := {}) -> void:
	if role == Role.HOST:
		reply.emit(sim.command(my_pid, what, args))
	elif role == Role.GUEST and my_pid > 0:
		_command.rpc_id(1, what, args)


func fighter(net: Dictionary, happened: Array) -> void:
	## Sends your fighter's position and what it just did.
	if role == Role.HOST:
		state.fighters[my_pid] = net
		for e: Dictionary in happened:
			sim.fighter_event(my_pid, e)
	elif role == Role.GUEST and my_pid > 0:
		if state.has("fighters"):
			state.fighters[my_pid] = net
		_fighter.rpc_id(1, net)
		if not happened.is_empty():
			_fighter_did.rpc_id(1, happened)


func _physics_process(delta: float) -> void:
	if role != Role.HOST or sim == null:
		return
	_left += delta
	while _left >= STEP:
		_left -= STEP
		sim.step(STEP)
	var news := sim.drain_events()
	if not news.is_empty():
		events.emit(news)
		if not _seats.is_empty():
			_events.rpc(news)
	_save += delta
	if _save > 30.0:
		_save = 0.0
		save()
	if _seats.is_empty():
		return
	_fast += delta
	_slow += delta
	if _fast >= 1.0 / 15.0:
		_fast = 0.0
		var part := {}
		for k: String in FAST:
			part[k] = state.get(k, {})
		_snap_fast.rpc(_pack(part))
	if _slow >= 0.3:
		_slow = 0.0
		for peer: int in _seats:
			_send_slow(peer)


func _send_slow(peer: int) -> void:
	var part := {}
	for k: String in state:
		if not k in FAST and not k in RARE and not (k == "players" and not Sim.together(state)):      # versus: the players are the companies
			part[k] = state[k]
	var told: Dictionary = _told.get_or_add(peer, {})
	for k: String in RARE:
		var now := hash(state.get(k, {}))
		if told.get(k, 0) != now:
			told[k] = now
			part[k] = state.get(k, {})
	_snap_slow.rpc_id(peer, _pack(part))


static func _pack(d: Dictionary) -> PackedByteArray:
	var raw := var_to_bytes(d)
	var out := raw.compress(FileAccess.COMPRESSION_ZSTD)
	out.resize(out.size() + 4)
	out.encode_u32(out.size() - 4, raw.size())
	return out


static func _unpack(b: PackedByteArray) -> Dictionary:
	if b.size() < 5:
		return {}
	var full := b.decode_u32(b.size() - 4)
	if full > 8000000:
		return {}
	var d: Variant = bytes_to_var(b.slice(0, b.size() - 4).decompress(full, FileAccess.COMPRESSION_ZSTD))
	return d if d is Dictionary else {}


func _on_guest_left(peer: int) -> void:
	if role == Role.HOST and _seats.has(peer):
		sim.drop_player(_seats[peer])     # their seat and gear wait for them
		_seats.erase(peer)


# ---------------------------------------------------------------- messages between machines

@rpc("any_peer", "call_remote", "reliable")
func _join(player_name: String, look: String) -> void:
	## A guest sits down in the host's company. The same name as before gets the same seat back.
	var peer := multiplayer.get_remote_sender_id()
	if role != Role.HOST or _seats.has(peer):
		return
	player_name = player_name.strip_edges().left(20)
	if player_name == "":
		player_name = "Guest %d" % (state.players.size() + 1)
	var pid := sim.add_player(my_cid, player_name, look)
	if pid == 0:
		_full.rpc_id(peer)
		return
	_seats[peer] = pid
	_told.erase(peer)
	sim.news("%s has joined %s" % [state.players[pid].name, state.companies[my_cid].name])
	_welcome.rpc_id(peer, pid, int(state.seed), _pack(state))


@rpc("authority", "call_remote", "reliable")
func _welcome(pid: int, seed_number: int, everything: PackedByteArray) -> void:
	state = _unpack(everything)
	_own_players()
	my_pid = pid
	my_cid = Sim.firm(state, pid)
	started.emit(pid, seed_number)


## On a guest's copy of a versus game the players are the companies, as on the host.
func _own_players() -> void:
	if not Sim.together(state) and state.has("companies"):
		state.players = state.companies


@rpc("authority", "call_remote", "reliable")
func _full() -> void:
	stop("That game is full")


@rpc("any_peer", "call_remote", "reliable")
func _command(what: String, args: Dictionary) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if role == Role.HOST and _seats.has(peer):
		_reply.rpc_id(peer, sim.command(_seats[peer], what, args))
		_send_slow(peer)


@rpc("authority", "call_remote", "reliable")
func _reply(text: String) -> void:
	reply.emit(text)


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _fighter(net: Dictionary) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if role == Role.HOST and _seats.has(peer) and state.players[_seats[peer]].on:
		state.fighters[_seats[peer]] = net


@rpc("any_peer", "call_remote", "reliable")
func _fighter_did(happened: Array) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if role == Role.HOST and _seats.has(peer):
		for e: Variant in happened.slice(0, 20):
			if e is Dictionary:
				sim.fighter_event(_seats[peer], e)


@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _snap_fast(b: PackedByteArray) -> void:
	if my_pid > 0:
		var mine: Variant = state.get("fighters", {}).get(my_pid)
		state.merge(_unpack(b), true)
		if mine != null:
			state.fighters[my_pid] = mine


@rpc("authority", "call_remote", "reliable")
func _snap_slow(b: PackedByteArray) -> void:
	if my_pid > 0:
		state.merge(_unpack(b), true)
		_own_players()


@rpc("authority", "call_remote", "reliable")
func _events(list: Array) -> void:
	events.emit(list)
