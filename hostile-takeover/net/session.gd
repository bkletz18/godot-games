class_name Session
extends Node
## Runs one game: alone, as the host, or as a guest. The host owns the rules. Everyone owns their own fighter.

signal started(cid: int, seed_number: int)
signal events(list: Array)
signal reply(text: String)
signal ended(why: String)

enum Role { NONE, HOST, GUEST }

const PORT := 24650
const MOST_PLAYERS := 8
const STEP := 1.0 / 30.0
const FAST := ["t", "anger", "foes", "shots", "zones", "fighters", "boss"]
const SAVE := "user://hostile-takeover.json"

var role: Role = Role.NONE
var sim: Sim
var state := {}
var my_cid := 0

var _seats := {}                         # peer id -> company
var _names := {}                         # company name -> company, so a dropped player gets theirs back
var _left := 0.0
var _fast := 0.0
var _slow := 0.0
var _save := 0.0
var _hello := {}
var _practice := false


func _ready() -> void:
	multiplayer.peer_disconnected.connect(_on_guest_left)
	multiplayer.connected_to_server.connect(func() -> void: _join.rpc_id(1, _hello.name, _hello.ceo))
	multiplayer.connection_failed.connect(func() -> void: stop("Couldn't reach that game"))
	multiplayer.server_disconnected.connect(func() -> void: stop("The host closed the game"))


# ---------------------------------------------------------------- starting and stopping

func play(info: Dictionary, open_to_friends: bool) -> String:
	## Starts a new game on this machine.
	if open_to_friends:
		var peer := ENetMultiplayerPeer.new()
		if peer.create_server(PORT, MOST_PLAYERS - 1) != OK:
			return "Couldn't open the game. Is another one running?"
		multiplayer.multiplayer_peer = peer
	_practice = info.get("practice", false)
	sim = Sim.new(int(info.get("seed", randi() % 1000000)))
	my_cid = sim.add_company(info.get("name", "Acme"), false, info.get("ceo", "engineer"))
	_names[info.get("name", "Acme")] = my_cid
	for i in int(info.get("rivals", 0)):
		sim.add_company("", true, Defs.CEOS.keys()[i % Defs.CEOS.size()])
	_begin()
	return ""


func resume() -> String:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE)) if FileAccess.file_exists(SAVE) else null
	if not data is Dictionary:
		return "There's no saved game"
	sim = Sim.new(int(data.seed))
	sim.from_save(data.sim)
	my_cid = int(data.cid)
	_practice = false
	_begin()
	return ""


func join(address: String, info: Dictionary) -> String:
	_hello = info
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address.strip_edges(), PORT) != OK:
		return "That address doesn't look right"
	multiplayer.multiplayer_peer = peer
	role = Role.GUEST
	return ""


func _begin() -> void:
	role = Role.HOST
	state = sim.state
	started.emit(my_cid, int(state.seed))


func stop(why := "") -> void:
	if role == Role.HOST:
		save()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	role = Role.NONE
	sim = null
	state = {}
	_seats.clear()
	_names.clear()
	ended.emit(why)


func save() -> void:
	if role != Role.HOST or _practice or sim == null:
		return
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"seed": state.seed, "cid": my_cid, "sim": sim.to_save()}))
		f.close()
		DirAccess.rename_absolute(SAVE + ".tmp", SAVE)


# ---------------------------------------------------------------- what players do

func command(what: String, args := {}) -> void:
	if role == Role.HOST:
		reply.emit(sim.command(my_cid, what, args))
	elif role == Role.GUEST and my_cid > 0:
		_command.rpc_id(1, what, args)


func fighter(net: Dictionary, happened: Array) -> void:
	## Sends your fighter's position and what it just did.
	if role == Role.HOST:
		state.fighters[my_cid] = net
		for e: Dictionary in happened:
			sim.fighter_event(my_cid, e)
	elif role == Role.GUEST and my_cid > 0:
		if state.has("fighters"):
			state.fighters[my_cid] = net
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
			part[k] = state[k]
		_snap_fast.rpc(_pack(part))
	if _slow >= 0.3:
		_slow = 0.0
		for peer: int in _seats:
			_send_slow(peer)


func _send_slow(peer: int) -> void:
	var part := {}
	for k: String in state:
		if not k in FAST:
			part[k] = state[k]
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
		var c: Dictionary = state.companies[_seats[peer]]
		state.fighters.erase(_seats[peer])
		sim.emit_event({"kind": "news", "text": "%s lost its CEO. Standing orders keep it running" % c.name})
		_seats.erase(peer)


# ---------------------------------------------------------------- messages between machines

@rpc("any_peer", "call_remote", "reliable")
func _join(company_name: String, ceo: String) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if role != Role.HOST or _seats.has(peer):
		return
	company_name = company_name.strip_edges().left(20)
	if company_name == "":
		company_name = "Company %d" % peer
	var cid: int = _names.get(company_name, 0)
	if cid == 0 or cid == my_cid or cid in _seats.values():
		if state.companies.size() >= MOST_PLAYERS:
			_full.rpc_id(peer)
			return
		if _names.has(company_name):
			company_name += " II"
		cid = sim.add_company(company_name, false, ceo if Defs.CEOS.has(ceo) else "engineer")
		_names[company_name] = cid
	_seats[peer] = cid
	_welcome.rpc_id(peer, cid, int(state.seed), _pack(state))


@rpc("authority", "call_remote", "reliable")
func _welcome(cid: int, seed_number: int, everything: PackedByteArray) -> void:
	state = _unpack(everything)
	my_cid = cid
	started.emit(cid, seed_number)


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
	if role == Role.HOST and _seats.has(peer):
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
	if my_cid > 0:
		var mine: Variant = state.get("fighters", {}).get(my_cid)
		state.merge(_unpack(b), true)
		if mine != null:
			state.fighters[my_cid] = mine


@rpc("authority", "call_remote", "reliable")
func _snap_slow(b: PackedByteArray) -> void:
	if my_cid > 0:
		state.merge(_unpack(b), true)


@rpc("authority", "call_remote", "reliable")
func _events(list: Array) -> void:
	events.emit(list)
