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
const MOST_PLAYERS := Sim.MOST_PLAYERS
const SPARE_DOORS := 2                    # connections beyond the seats, so that somebody too many is told "That game is full"
const STEP := 1.0 / 30.0
const FAST := ["t", "anger", "foes", "shots", "zones", "fighters", "boss", "trucks", "rift"]
const RARE := ["seen", "caches"]          # sent only when they have changed
const SAVE := "user://hostile-takeover-5.json"      # slot 1: the one save older versions wrote
const SLOTS := 3
const SLOT_FILES := ["hostile-takeover-5.json", "hostile-takeover-5-slot2.json", "hostile-takeover-5-slot3.json"]
const RUNS := "runs"                     # folder of the run summaries
const PATIENCE := 30000                  # ms the other side may be silent before it counts as gone. ENet's own 5 s threw out friends whose computer froze while the world loads
const ANSWER := 45.0                     # seconds a guest waits for a seat once connected
const TICKET := "seat-ticket.txt"        # who this machine is, so a friend whose game crashed gets the seat back while the host still thinks they are there
const LOST := "The host closed the game, or the connection was lost"
const SAVE_EVERY := 30.0                 # seconds between autosaves, into the slot in use only

static var folder := "user://"           # tests keep their saves somewhere else


## The game's name. It is written in ONE place, project.godot (application/config/name): the window, the title page and the built game read it from there.
## The save folder does not follow it (application/config/custom_user_dir_name keeps the first name's folder), so old saves stay.
static func game_name() -> String:
	return String(ProjectSettings.get_setting("application/config/name", "Siege & Desist"))

var port := PORT                         # tests that run side by side each take their own
var role: Role = Role.NONE
var sim: Sim
var state := {}
var my_pid := 0                           # me as a fighter
var my_cid := 0                           # the company I work for

var _seats := {}                         # peer id -> player
var _tickets := {}                       # player -> the ticket of the machine that sits there. Never part of the state: guests don't see it
var _told := {}                          # peer id -> what it last got of the rare things
var _left := 0.0
var _fast := 0.0
var _slow := 0.0
var _save := 0.0
var _hello := {}
var _practice := false                   # a practice fight or a lesson: never saved
var slot := 1                            # the save slot this game lives in, 1..SLOTS
var paused := false                      # solo only: the Esc menu is open and the world waits
var _open := false                       # friends can join, so nothing ever pauses
var code := ""                           # what friends type to join, "" while it is being worked out
var code_note := ""                      # why friends outside your home may not get in
var _router: Thread
var _opened: UPNP                        # the router whose door we opened, so we can close it again
var _tries: Array[String] = []           # addresses still to try when joining
var _try_port := PORT
var _trying := 0.0
var _asking := 0.0                       # connected, and still no seat
var version := String(ProjectSettings.get_setting("application/config/version", ""))      # tests change it
var ticket := ""                         # read from the disk at the first join. Tests give each session its own


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS      # it stops its own clock while paused, see set_paused
	multiplayer.peer_disconnected.connect(_on_guest_left)
	multiplayer.peer_connected.connect(_be_patient)
	multiplayer.connected_to_server.connect(func() -> void:
		_asking = ANSWER
		_join.rpc_id(1, String(_hello.get("me", _hello.get("name", ""))), String(_hello.get("ceo", "engineer")), String(_hello.get("klass", "")), version, _my_ticket()))
	multiplayer.connection_failed.connect(_next_try)
	multiplayer.server_disconnected.connect(func() -> void: stop(LOST))


# ---------------------------------------------------------------- starting and stopping

func play(info: Dictionary, open_to_friends: bool) -> String:
	## Starts a new game on this machine.
	if open_to_friends:
		var peer := ENetMultiplayerPeer.new()
		if peer.create_server(port, MOST_PLAYERS - 1 + SPARE_DOORS) != OK:
			return "Couldn't open the game. Is another one running?"
		multiplayer.multiplayer_peer = peer
		_open_door()
	_practice = info.get("practice", false) or info.has("lesson")
	_open = open_to_friends
	slot = clampi(int(info.get("slot", 1)), 1, SLOTS)
	sim = Sim.new(int(info.get("seed", randi() % 1000000)))
	sim.set_mode("together")              # one company for everybody at the table; info.rivals is no longer read
	var ceo := Gear.character("" if info.get("practice", false) else String(info.get("klass", "")), String(info.get("ceo", "engineer")))      # one pick: the class brings its character
	my_cid = sim.add_company(info.get("name", "Acme"), false, ceo)
	my_pid = sim.add_player(my_cid, String(info.get("me", "")) if String(info.get("me", "")).strip_edges() != "" else "Boss", ceo,
		"" if info.get("practice", false) else String(info.get("klass", "")))      # the class picked on the title page: its weapon and two of its items
	_begin()
	return ""


func resume(open_to_friends := false, from_slot := 1) -> String:
	from_slot = clampi(from_slot, 1, SLOTS)
	var file := slot_path(from_slot)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null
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
	_open = open_to_friends
	slot = from_slot
	if open_to_friends:
		var peer := ENetMultiplayerPeer.new()
		if peer.create_server(port, MOST_PLAYERS - 1 + SPARE_DOORS) != OK:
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


## Both sides: a computer that stands still for a few seconds is not gone
func _be_patient(peer: int) -> void:
	var net := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if net == null or role == Role.GUEST and peer != 1:
		return
	var to := net.get_peer(peer)
	if to:
		to.set_timeout(0, PATIENCE, PATIENCE)


func _my_ticket() -> String:
	if ticket == "":
		var file := folder + TICKET
		ticket = FileAccess.get_file_as_string(file).strip_edges() if FileAccess.file_exists(file) else ""
		if ticket == "":
			ticket = Crypto.new().generate_random_bytes(16).hex_encode()
			var f := FileAccess.open(file, FileAccess.WRITE)
			if f:
				f.store_string(ticket)
	return ticket


func _process(delta: float) -> void:
	if _asking > 0.0 and role == Role.GUEST and my_pid == 0:
		_asking -= delta
		if _asking <= 0.0:
			stop("The host didn't answer. Check that you both have version %s" % version)
			return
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
		open = upnp.add_port_mapping(PORT, PORT, game_name(), "UDP", 14400) == UPNP.UPNP_RESULT_SUCCESS \
			or upnp.add_port_mapping(PORT, PORT, game_name(), "UDP", 0) == UPNP.UPNP_RESULT_SUCCESS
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
	set_paused(false)
	if role == Role.HOST:
		save()
	_open = false
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	role = Role.NONE
	sim = null
	state = {}
	_seats.clear()
	_tickets.clear()
	_asking = 0.0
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
	var file := slot_path(slot)
	var f := FileAccess.open(file + ".tmp", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"seed": state.seed, "pid": my_pid, "head": head(state, my_pid), "sim": sim.to_save()}))
		f.close()
		DirAccess.rename_absolute(file + ".tmp", file)
	_write_run()


## The run so far as a text file on the host's machine, also for a run nobody finishes
func _write_run() -> void:
	if not Sim.together(state):
		return
	DirAccess.make_dir_recursive_absolute(folder + RUNS)
	var f := FileAccess.open("%s%s/run %s.txt" % [folder, RUNS, Sim.Diary.of(sim).stamp], FileAccess.WRITE)
	if f:
		f.store_string(Sim.Diary.text(sim))


# ---------------------------------------------------------------- save slots

static func slot_path(n: int) -> String:
	return folder + SLOT_FILES[clampi(n, 1, SLOTS) - 1]


## The few lines the title page shows for a save: {"name","t": seconds played,"region","crew": how many players,"when": unix time}
static func head(st: Dictionary, pid: int) -> Dictionary:
	var c: Dictionary = st.get("companies", {}).get(Sim.firm(st, pid), {})
	var hills: bool = st.get("regions", {}).get("hills", {}).get("held", "") == "ours" or not st.get("siege", {}).is_empty()
	return {"name": String(c.get("name", "")), "t": float(st.get("t", 0.0)), "region": String(Defs.REGIONS[1 if hills else 0].title),
		"crew": st.get("players", {}).size(), "when": int(Time.get_unix_time_from_system())}


## What is in a slot: {"slot","used","ok","why": why it can't be opened,"name","t","region","crew","when"}.
## Saves from before the slots have no head, so theirs is read out of the game itself.
static func slot_info(n: int) -> Dictionary:
	var out := {"slot": n, "used": false, "ok": false, "why": "", "name": "", "t": 0.0, "region": "", "crew": 1, "when": 0}
	var file := slot_path(n)
	if not FileAccess.file_exists(file):
		return out
	out.used = true
	out.when = int(FileAccess.get_modified_time(file))
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	out.why = Sim.save_ok(data.get("sim")) if data is Dictionary else "The saved game is damaged. Start a new one"
	if out.why != "":
		return out
	var h: Variant = data.get("head")
	if not h is Dictionary:
		var st: Variant = JSON.to_native(data.sim.get("state")) if data.sim.get("state") is Dictionary and data.sim.state.has("type") else null
		if not st is Dictionary or not st.get("companies") is Dictionary:
			out.why = "The saved game is damaged. Start a new one"
			return out
		if not st.get("players") is Dictionary:
			st.players = st.companies
		h = head(st, int(data.get("pid", 0)))
		h.erase("when")
	out.ok = true
	for k: String in ["name", "t", "region", "crew", "when"]:
		if h.has(k) and typeof(h[k]) in [TYPE_STRING, TYPE_FLOAT, TYPE_INT]:
			out[k] = String(h[k]) if out[k] is String else float(h[k]) if out[k] is float else int(h[k])
	return out


## All of them, slot 1 first.
static func slots() -> Array:
	var out := []
	for n in SLOTS:
		out.append(slot_info(n + 1))
	return out


## "2 hours 10 minutes", for the slot cards
static func played(t: float) -> String:
	var m := int(t / 60.0)
	if m < 1:
		return "Just started"
	if m < 60:
		return "%d minute%s played" % [m, "" if m == 1 else "s"]
	return "%.1f hours played" % (m / 60.0)


# ---------------------------------------------------------------- pause

## Only a game nobody else can be in may stop: alone, or a practice fight.
func can_pause() -> bool:
	return role == Role.HOST and sim != null and not _open and _seats.is_empty()


## The Esc menu calls this when it opens and closes. Solo: the rules stop here, and everything else through the tree's own pause.
func set_paused(on: bool) -> void:
	on = on and can_pause()
	if on == paused:
		return
	paused = on
	if is_inside_tree():
		get_tree().paused = on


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
	if role != Role.HOST or sim == null or paused:
		return
	_left += delta
	while _left >= STEP:
		_left -= STEP
		sim.step(STEP)
	var news := sim.drain_events()
	for e: Dictionary in news:
		if e.get("kind", "") == "siege" and e.get("what", "") == "won" and not _practice:
			_write_run()
	if not news.is_empty():
		events.emit(news)
		if not _seats.is_empty():
			_events.rpc(news)
	_save += delta
	if _save > SAVE_EVERY:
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
func _join(player_name: String, look: String, klass := "", their_version := "", their_ticket := "") -> void:
	## A guest sits down in the host's company. The same name as before gets the same seat back.
	## Don't add or rename an @rpc function without need: they are numbered by name, and two versions would call the wrong ones instead of getting this answer.
	var peer := multiplayer.get_remote_sender_id()
	if role != Role.HOST or _seats.has(peer):
		return
	if their_version != version:
		_refuse(peer, their_version)
		return
	player_name = player_name.strip_edges().left(20)
	if player_name == "":
		player_name = "Guest %d" % (state.players.size() + 1)
	_leave_old_seat(player_name, their_ticket)
	var pid := sim.add_player(my_cid, player_name, look, klass)
	if pid == 0:
		_full.rpc_id(peer)
		return
	_seats[peer] = pid
	_tickets[pid] = their_ticket
	_told.erase(peer)
	sim.news("%s has joined %s" % [state.players[pid].name, state.companies[my_cid].name])
	_welcome.rpc_id(peer, pid, int(state.seed), _pack(state))


## Their game crashed or their internet went, and they are back before we noticed: the same machine under the same name takes its own seat back.
func _leave_old_seat(player_name: String, their_ticket: String) -> void:
	if their_ticket == "":
		return
	for old: int in _seats.keys():
		var pid: int = _seats[old]
		if _tickets.get(pid, "") == their_ticket and state.players[pid].name == Sim._clean(player_name, ""):
			_seats.erase(old)
			_told.erase(old)
			sim.drop_player(pid)
			(multiplayer as SceneMultiplayer).disconnect_peer(old)      # not the peer's own call: that leaves it on the list, and every message to it fails


## Another version of the game: say so on both screens. Up to 5.18 a guest sends no version and knows no reason but "full", so it gets the words as an answer first.
func _refuse(peer: int, theirs: String) -> void:
	var why := "The host has version %s and you have %s. Everybody needs the same version" % [version, theirs if theirs != "" else "an older one"]
	reply.emit("A friend tried to join with %s. You have version %s, and everybody needs the same" % ["version " + theirs if theirs != "" else "an older version", version])
	if theirs != "":
		_full.rpc_id(peer, why)
		return
	_reply.rpc_id(peer, why)
	await get_tree().create_timer(8.0, true, false, true).timeout
	if role == Role.HOST and peer in multiplayer.get_peers() and not _seats.has(peer):
		(multiplayer as SceneMultiplayer).disconnect_peer(peer)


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
func _full(why := "That game is full") -> void:
	stop(why)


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
