extends SceneTree
## Quick checks of the view without a window: settings are respected, a second game starts clean, odd events don't break it,
## and the placement help is only worked out again when something changed. Run: --headless -s test/view_check.gd

var bad := 0


func _ok(what: String, yes: bool) -> void:
	if not yes: bad += 1
	print("ok   " if yes else "FAIL ", what)


func _initialize() -> void:
	var view := WorldView.new()
	root.add_child(view)
	var audio := Audio.new()
	root.add_child(audio)
	await process_frame
	var world := World.new(7)
	var c := {"name": "Acme", "color": 0, "ceo": "mage", "machine": 0, "robots": false, "cash": 9000.0, "research": [], "pow_made": 10, "pow_used": 2, "forged": {"sabre": {"bleed": 3, "reach": 3}}, "hq_level": 0, "policy": {}, "insured": false, "stock": {}, "chapter": 1, "items": [{"id": 1, "base": "sabre", "traits": ["inflammatory", "coldcalling"], "tier": 2}], "item": 1, "gun_item": 0, "feud": {2: 999.0}}
	var net := {"x": 27.0, "y": 27.5, "dir": 0.3, "hp": 100.0, "max": 100.0, "act": "idle", "act_t": 0.0, "down": false, "weapon": "sabre", "armor": "suit", "gun": "pistol"}
	var brute := {"kind": "brute", "x": 30.0, "y": 27.0, "dir": 3.1, "hp": 100.0, "max": 190.0, "posture": 10.0, "cid": 0, "act": "attack", "act_t": 0.1, "atk": Attacks.make("swipe", Vector2(30, 27), 3.1, 1), "stag": 0.0, "slow": 0.0, "phase": 1}
	var state := {"policy": {}, "market": {}, "t": 0.0, "seed": 7, "anger": 30.0, "companies": {1: c}, "claims": {"1,1": 1, "2,1": 1, "0,1": 1}, "left": {}, "builds": {}, "foes": {1: brute}, "shots": [], "zones": [], "fighters": {}, "boss": 0}
	for i in 200:
		state.builds[i + 1] = {"kind": "fence", "x": 9 + i % 14, "y": 8 + i / 14, "cid": 1, "hp": 150, "on": true, "make": "", "next": "", "n": 0, "t": 0.0, "level": 0, "short": ""}
	for good: String in Defs.GOODS:
		state.market[good] = {"price": float(Defs.GOODS[good].base), "hist": []}
	var keep := {}
	for id: String in ["shake", "hitstop", "numbers", "parry_ring", "parry_words", "place_help", "sounds", "music"]:
		keep[id] = Settings.v(id)
	for turn in 2:                            # everything on, then everything off
		var on := turn == 0
		Settings.put("shake", 1.0 if on else 0.0)
		for id: String in ["hitstop", "numbers", "parry_ring", "parry_words", "place_help"]:
			Settings.put(id, on)
		Settings.put("sounds", 1.0 if on else 0.0)
		view.setup(world, 1)
		view.lock = 1
		view.cue = {"fid": 1, "shot": 0, "left": 0.4, "windup": 0.7, "red": false, "at": Vector2(30, 27), "sure": true}
		view.set_local_fighter(net)
		for i in 5: view.show_state(state, 0.03)
		view.play_event({"kind": "fx", "what": "perfect", "at": Vector2(28, 27)})
		_ok("PERFECT word %s" % on, view.overlay._word.is_empty() != on)
		_ok("hitstop %s" % on, (view._stop > 0.0) == on)
		view.play_event({"kind": "foe_hit", "fid": 1, "n": 20.0, "how": "gun", "cid": 1, "crit": false, "at": Vector2(30, 27)})
		_ok("damage number %s" % on, view.overlay._numbers.is_empty() != on)
		view.set_mode("build")
		view.set_help("drill")
		for i in 12: view.show_state(state, 0.05)
		_ok("placement help %s" % on, (view.help.kind == "drill") == on)
		if on:
			var key: int = view.help._key
			view.help.last_ms = -1.0
			for i in 10: view.show_state(state, 0.03)
			_ok("help not worked out again while nothing changes", view.help.last_ms == -1.0 and view.help._key == key)
			state.claims["3,1"] = 1
			view.show_state(state, 0.03)
			_ok("help worked out again after buying land", view.help.last_ms >= 0.0)
		view._shake = 1.0
		view._move_camera(0.001)
		var a := view.camera.position
		view._move_camera(0.0)
		_ok("shake %s" % on, (a.distance_to(view.camera.position) > 0.0001) == on)
		await process_frame
		_ok("sounds muted %s" % (not on), AudioServer.is_bus_mute(AudioServer.get_bus_index("Sfx")) != on)
		var posts := 0
		for set: Dictionary in view._post_sets.values():
			posts += (set.mm as MultiMesh).instance_count
		_ok("one draw a company for %d fence posts, %d wires" % [posts, view.fx._wires.instance_count], posts == 200 and view._post_sets.size() == 1)
		view.clear()
		_ok("clean after the game", view.foes.is_empty() and view.builds.is_empty() and view.fighters.is_empty() and view.lock == 0)
	for id: String in keep:
		Settings.put(id, keep[id])
	# every event once, some with fields missing, as an older host might send them
	view.setup(world, 1)
	view.set_local_fighter(net)
	view.show_state(state, 0.03)
	for what: String in ["clash", "perfect", "early", "late", "block", "broken", "hurt", "flask", "shoot", "dry", "reload", "reloaded", "ult_ready", "blink", "ward", "no_room", "no_target", "no_mana", "no_stamina", "swing", "roll"]:
		view.play_event({"kind": "fx", "what": what, "at": Vector2(27, 27)})
		audio.on_event({"kind": "fx", "what": what, "at": Vector2(27, 27)}, 1)
	for w: String in Defs.WEAPONS:
		for what: String in ["start", "beat", "finish"]:
			for grade in 3:
				view.play_event({"kind": "ult", "cid": 1, "what": what, "fid": 1, "at": Vector2(30, 27), "grade": grade, "n": 2, "weapon": w})
				audio.on_event({"kind": "ult", "cid": 1, "what": what, "fid": 1, "at": Vector2(30, 27), "grade": grade, "n": 2, "weapon": w}, 1)
	for s: String in Defs.SPELLS:
		view.play_event({"kind": "cast", "cid": 2, "spell": s, "at": Vector2(27, 27), "dir": 0.0, "to": Vector2(30, 27)})
		audio.on_event({"kind": "cast", "cid": 2, "spell": s, "at": Vector2(27, 27)}, 1)
	for how: String in ["melee", "heavy", "gun", "spell", "ult", "tower", "fence", "bleed"]:
		view.play_event({"kind": "foe_hit", "fid": 1, "n": 12.0, "how": how, "cid": 1, "crit": how == "heavy"})
	for e: Dictionary in [{"kind": "xp", "cid": 1, "n": 5}, {"kind": "level", "cid": 1, "level": 3}, {"kind": "grave", "cid": 1, "what": "dropped", "n": 50}, {"kind": "grave", "cid": 1, "what": "taken", "n": 50, "at": Vector2(27, 27)},
			{"kind": "grave", "cid": 1, "what": "lost"}, {"kind": "zap", "bid": 1, "fid": 1, "at": Vector2(27, 27)}, {"kind": "zap", "bid": 99, "fid": 99}, {"kind": "shot", "cid": 2, "gun": "rail", "dir": 0.0}, {"kind": "boom", "at": Vector2(27, 27), "r": 3.0},
			{"kind": "level", "cid": 7, "level": 3}, {"kind": "ult", "cid": 7, "what": "beat"}, {"kind": "foe_hit", "fid": 77, "n": 3.0}, {"kind": "built", "what": "fence", "at": Vector2(20, 20)}]:
		view.play_event(e)
		audio.on_event(e, 1)
	for e: Dictionary in [{"kind": "rift", "what": "open", "cid": 1, "at": Vector2(88, 59)}, {"kind": "rift", "what": "closed"}, {"kind": "raid", "what": "warn", "from": 2, "on": 1, "at": Vector2(30, 25)}, {"kind": "raid", "what": "start", "from": 2, "on": 1, "at": Vector2(30, 25)},
			{"kind": "raid", "what": "over", "from": 2, "on": 1}, {"kind": "item", "cid": 1, "item": {"base": "sabre", "tier": 3, "traits": ["echoing"]}}, {"kind": "item", "cid": 1}, {"kind": "chapter", "cid": 1, "chapter": 2}, {"kind": "mail", "cid": 1, "id": 1},
			{"kind": "truck", "what": "lost", "cid": 1, "at": Vector2(30, 27)}, {"kind": "truck", "what": "crate", "cid": 1, "at": Vector2(30, 27)}, {"kind": "build_hit", "cid": 1, "bid": 1, "n": 9}, {"kind": "boss", "what": "wake", "boss": "repo"}, {"kind": "boss", "what": "phase", "boss": "board", "phase": 3}, {"kind": "boss", "what": "dead", "boss": "repo", "at": Vector2(30, 27)}]:
		view.play_event(e)
		audio.on_event(e, 1)
	for i in 20: view.show_state(state, 0.03)
	_ok("all events played", true)
	# through the portal and back
	var bid := 900
	state.builds[bid] = {"kind": "farm", "x": 12, "y": 13, "cid": 2, "hp": 300, "on": true, "make": "", "next": "", "n": 0, "t": 0.0, "level": 0, "short": "", "load": {"wheat": 30}}
	state.trucks = {1: {"cid": 1, "x": 27.0, "y": 24.0, "dir": 0.0, "load": {"wheat": 20}, "state": "go"}}
	state.crates = [{"x": 28.0, "y": 30.0, "cid": 1, "load": {"steel": 5}}]
	for i in 10:
		state.trucks[1].x += 0.4
		view.show_state(state, 0.1)
	_ok("a truck, its load, a pile and a lost crate: %d crates" % view.freight._n, view.freight._n >= 7)
	_ok("a rival's building can be attacked during a feud", view.builds[bid].prey and not view.builds[1].prey)
	_ok("tracks on the ground", not view.terrain._tiles.is_empty())
	state.builds.erase(bid)
	for i in 12:                              # the round through the buildings takes a few frames
		if view.tells._ruins.is_empty():
			view.show_state(state, 0.1)
	_ok("a wrecked building falls down", view.tells._ruins.size() == 1)
	for i in 14: view.show_state(state, 0.1)
	_ok("and is gone", view.tells._ruins.is_empty())
	state.rift = {"seed": 5, "depth": 1, "phase": "fight", "left": 3, "party": [1], "bag": {1: {}}, "items": {1: []}, "t0": 0.0, "chests": []}
	state.foes[50] = brute.duplicate(true)
	state.foes[50].merge({"x": World.rift_door().x, "y": World.rift_door().y - 8.0, "elite": 2, "traits": ["insured", "echoing"]}, true)
	net.x = World.rift_door().x
	net.y = World.rift_door().y
	view.set_local_fighter(net)
	view.play_event({"kind": "warp", "cid": 1, "at": World.rift_door()})
	view.show_state(state, 0.03)
	_ok("inside: land hidden, Rift shown, only its creatures. Laid out in %.1f ms" % view.rift.last_ms, view.inside and not view._home.visible and view.rift.visible and view.foes.keys() == [50] and view.near_builds.is_empty())
	var laid := view.rift.key
	state.rift.merge({"phase": "choose", "chests": [{"x": 96.0, "y": 184.0, "open": false}]}, true)
	for i in 30: view.show_state(state, 0.05)
	_ok("two gates and a chest", view.rift._gates.deeper.up == 1.0 and view.rift._gates.home.up == 1.0 and view.rift._chests.size() == 1)
	state.rift.chests[0].open = true
	view.play_event({"kind": "rift", "what": "loot", "pid": 1, "cid": 1, "at": World.rift_door() + Vector2(0, -3), "goods": {"essence": 6}, "items": [{"base": "sabre", "tier": 2, "traits": ["vampiric"]}]})
	view.show_state(state, 0.05)
	_ok("loot lies there", view.tells._loot.size() >= 2)
	state.rift.merge({"depth": 2, "phase": "fight", "chests": []}, true)
	view.show_state(state, 0.05)
	_ok("a deeper place, %.1f ms" % view.rift.last_ms, view.rift.key != laid and view.rift.depth == 2 and view.tells._loot.is_empty() and view.rift._chests.is_empty())
	net.x = 27.0
	net.y = 27.5
	view.set_local_fighter(net)
	view.show_state(state, 0.05)
	_ok("home again", not view.inside and view._home.visible and not view.rift.visible and view.foes.keys() == [1] and view.near_builds.size() > 0)
	# 5.2: a ping of each kind, the band a camp may stand in, each player's colour on them, the Warden's hardened skin
	state.mode = "together"
	state.players = {1: {"name": "Ann", "color": 0, "cid": 1, "on": true}, 2: {"name": "Dana", "color": 1, "cid": 1, "on": true}}
	var mate := net.duplicate(true)
	mate.x += 3.0
	state.fighters[2] = mate
	for i in 3: view.show_state(state, 0.05)
	var edge: Color = view.fighters[2].node.get_instance_shader_parameter("i_edge")
	_ok("a team mate wears their own colour", edge.a > 0.0 and edge.a <= 0.7 and edge.is_equal_approx(Color(Defs.COLORS[1].lightened(0.15), edge.a)))
	view.rim = 0.0
	view.show_state(state, 0.05)
	_ok("and none with it switched off", (view.fighters[2].node.get_instance_shader_parameter("i_edge") as Color).a == 0.0)
	view.rim = 1.0
	view.play_event({"kind": "ping", "pid": 2, "at": Vector2(300, 90), "what": "ground", "id": 0, "name": "Dana", "color": 1})
	view.play_event({"kind": "ping", "pid": 2, "at": Vector2(30, 30), "what": "ground", "id": 0, "name": "Dana", "color": 1})
	_ok("a ping far away is kept, and a new one replaces that player's last", view.pings._list.size() == 1 and view.pings._list[0].at == Vector2(30, 30) and view.pings._list[0].c == Defs.COLORS[1])
	view.play_event({"kind": "ping", "pid": 1, "at": Vector2(1, 1), "what": "foe", "id": 1, "name": "Ann", "color": 0, "label": "Brute"})
	view.play_event({"kind": "ping", "pid": 3, "at": Vector2(20, 20), "what": "build", "id": 1})
	view.play_event({"kind": "ping", "pid": 4, "what": "ground"})
	state.foes[1].x = 33.0
	for i in 4: view.show_state(state, 0.05)
	_ok("a ping on a creature follows it, one on a building frames it", view.pings._list.size() == 3 and absf(view.pings._list[1].at.x - view.foes[1].at.x) < 0.01 and view.pings._list[1].name == "Ann: Brute" and view.pings._list[2].at == view.builds[1].mid)
	for i in 30: view.show_state(state, 0.2)
	_ok("pings are gone after %d s" % view.pings.life, view.pings._list.is_empty() and view.pings.life == Sim.PING_TIME)
	var lair: Vector2 = view.siege.lair
	view.set_mode("build")
	var hits := []
	for far: float in [30.0, 10.0, 70.0]:
		view.set_ghost("camp", Vector2i(((lair + Vector2(0, far)) / Defs.CELL).floor()) - Vector2i.ONE, true, "")
		view.show_state(state, 0.05)
		hits.append(view.help.ring_ok)
	_ok("the camp band is the rules' own: %d to %d m round the lair" % [view.help.ring_in, view.help.ring_out], hits == [true, false, false] and view.help.ring_at == lair and view.help.ring_in == Checks.CAMP_NEAR and view.help.ring_out == Checks.CAMP_FAR)
	var camp := Vector2i((lair / Defs.CELL).floor()) + Vector2i(0, 15)
	state.builds[901] = {"kind": "camp", "x": camp.x, "y": camp.y, "cid": 1, "hp": 300, "on": true, "make": "", "next": "", "n": 0, "t": 0.0, "level": 0, "short": "", "store": {}}
	hits.clear()
	for step: int in [3, 12]:
		view.set_ghost("mortar", camp + Vector2i(step, 0), true, "")
		view.show_state(state, 0.05)
		hits.append(view.help.ring_ok)
	_ok("the mortar ring: %d m round the camp" % view.help.ring_out, hits == [true, false] and view.help.ring_in == 0.0 and view.help.ring_out == Checks.CAMP_GROUND and view.help.ring_at == Checks.camp_at(state, 1))
	view.set_ghost("", Vector2i.ZERO, true, "")
	view.show_state(state, 0.05)
	_ok("no rings with nothing in hand", view.help.ring_at == Vector2.INF)
	state.builds.erase(901)
	view.set_mode("play")
	state.foes[60] = {"kind": "warden", "x": net.x + 4.0, "y": net.y - 3.0, "dir": 1.5, "hp": 3000.0, "max": 4000.0, "posture": 0.0, "cid": 0, "act": "idle", "act_t": 1.0, "atk": {}, "stag": 0.0, "slow": 0.0, "phase": 1}
	state.siege = {"region": "hills", "phase": "fight", "t0": 0.0, "stage": 0, "hard": "", "warn": {}, "anchors": [], "camp": 0, "stats": {}}
	for i in 3: view.show_state(state, 0.05)
	var skins := [(view.foes[60].node.get_instance_shader_parameter("i_tone") as Color).a]
	state.siege.merge({"stage": 1, "hard": "gun"}, true)
	for i in 3: view.show_state(state, 0.05)
	skins.append(view.foes[60].node.get_instance_shader_parameter("i_tone"))
	state.siege.merge({"stage": 2, "hard": "blade"}, true)
	for i in 3: view.show_state(state, 0.05)
	skins.append(view.foes[60].node.get_instance_shader_parameter("i_tone"))
	_ok("the Warden's skin: his own while calm, brass against bullets, steel after, and what he shed is remembered", skins[0] == 0.0 and skins[1].a > 0.5 and skins[1].r > skins[1].b * 2.0 and skins[2].b > skins[2].r and skins[2].a > skins[1].a and view.siege._shed == "gun")
	state.siege = {}
	state.foes.erase(60)
	for i in 3: view.show_state(state, 0.05)
	# 5.3: a woken boss takes the light away over a second and gives it back, nothing turns violet, a dead creature dissolves once
	state.siege = {}
	state.boss = 0
	state.anger = 0.0
	for i in 60: view.show_state(state, 0.1)
	var air: Color = view.env.ambient_light_color
	_ok("calm: no wake, lamps whole, cold pale moon", view._wake == 0.0 and view._dim == 1.0 and view._moon.light_color.is_equal_approx(WorldView.MOON) and air.g >= air.r and air.b - air.r < 0.16)
	state["boss_kind"] = "warden"
	state.siege = {"region": "hills", "phase": "fight", "stage": 0, "hard": "", "warn": {}, "anchors": []}
	for i in 5: view.show_state(state, 0.1)
	_ok("a siege starts: half way after half a second", view._wake > 0.4 and view._wake < 0.6 and view._dim < 1.0 and view._dim > WorldView.WAKE_LAMPS)
	for i in 6: view.show_state(state, 0.1)
	air = view.env.ambient_light_color
	var moon: Color = view._moon.light_color
	_ok("and whole after one: lamps at %.2f, edges black" % view._dim, view._wake == 1.0 and is_equal_approx(view._dim, WorldView.WAKE_LAMPS) and view._grade.get_shader_parameter("wake") == 1.0
		and air.r <= air.b and air.b - air.g < 0.16 and moon.is_equal_approx(WorldView.MOON) and view._moon.light_energy < WorldView.MOON_E)
	state.siege.phase = "lost"
	state.boss = 1
	state.erase("boss_kind")
	for i in 20: view.show_state(state, 0.1)
	_ok("lost: the light comes back, though he still walks", view._wake == 0.0 and view._dim == 1.0 and is_equal_approx(view._moon.light_energy, WorldView.MOON_E))
	state.siege = {}
	for i in 12: view.show_state(state, 0.1)
	_ok("any other boss awake does the same", view._wake == 1.0)
	state.boss = 0
	for i in 20: view.show_state(state, 0.1)
	_ok("players two and three are white and light green, lamps hold no teal or violet", Defs.COLORS[0] == Color("35d0ba") and Defs.COLORS[1] == Color("f2f2f2") and Defs.COLORS[2] == Color("9be564")
		and WorldView.LAMP.values().all(func(c: Color) -> bool: return not (c.g > c.r * 1.3 and c.b > c.r * 1.3 and c.g > c.b * 0.85) and not (c.b > c.g * 1.2 and c.r > c.g * 1.05)))
	WorldView.Beast.has("thug")
	WorldView.Body.has("thug")
	var kept := [WorldView.Beast._all.thug, WorldView.Body._all.thug]
	WorldView.Beast._all.thug = {}                    # as if it had no body and no moves, only stills
	WorldView.Body._all.thug = {}
	state.foes[70] = {"kind": "thug", "x": 30.0, "y": 28.0, "dir": 0.0, "hp": 0.0, "max": 40.0, "posture": 0.0, "cid": 0, "act": "dead", "act_t": 0.0, "atk": {}, "stag": 0.0, "slow": 0.0, "phase": 1}
	for i in 12:                                      # it lies dead in the rules for more than a second and dissolves there
		state.foes[70].act_t = i * 0.1
		view.show_state(state, 0.1)
	var melt1: float = (view.foes[70].node.get_instance_shader_parameter("i_fx") as Vector4).z
	state.foes.erase(70)
	view.show_state(state, 0.02)
	_ok("a creature that dissolved while it lay dead does not show up to dissolve again", melt1 >= 1.0 and (not view.foes.has(70) or (view.foes[70].node.get_instance_shader_parameter("i_fx") as Vector4).z >= 0.99))
	WorldView.Beast._all.thug = kept[0]
	WorldView.Body._all.thug = kept[1]
	state.foes[71] = {"kind": "crawler", "x": 30.0, "y": 28.0, "dir": 0.0, "hp": 20.0, "max": 40.0, "posture": 0.0, "cid": 0, "act": "idle", "act_t": 0.0, "atk": {}, "stag": 0.0, "slow": 0.0, "phase": 1}
	for i in 3: view.show_state(state, 0.05)
	state.foes.erase(71)
	view.show_state(state, 0.02)
	_ok("one that just vanishes still dissolves from the start", view.foes.has(71) and (view.foes[71].node.get_instance_shader_parameter("i_fx") as Vector4).z < 0.2)
	for i in 20: view.show_state(state, 0.1)
	for kind: String in ["guard", "thug", "enforcer", "repo", "board", "foreman", "bulwark", "needler", "spitter", "stalker"]:      # everybody with a body of their own: every blow they know has a move, and it lands on time
		var good: bool = WorldView.Body.has(kind) and WorldView.Beast.has(kind)
		var moves: Array = Attacks.FOES[kind].moves.duplicate()
		for m: String in moves:                  # a list that grows while it is read: what follows a blow counts too
			for then: String in ["next", "next2", "next3"]:
				var next := String(Attacks.MOVES[m].get(then, ""))
				if next != "" and next not in moves:
					moves.append(next)
		for m: String in moves:
			var a: Dictionary = Attacks.MOVES[m].duplicate()
			a.name = m
			var got: Array = WorldView.Beast.blow(kind, a.windup - 0.0001, a)
			good = good and WorldView.Body._all[kind].clips.has(got[0]) and absf(float(got[1]) - WorldView.Beast._all[kind].hits[got[0]]) < 0.1
		for clip: String in ["idle", "walk", "stagger", "down", "roar" if kind in WorldView.BIG else "hurt" if kind != "bulwark" else "run"]:      # nothing makes the Bulwark flinch
			good = good and WorldView.Beast.count(kind, "f_" + clip) == int(WorldView.Body._all[kind].clips[clip][1])
		_ok("the %s's body has a move for each of %d blows, landing on time" % [kind, moves.size()], good)
	var plain: Mesh = WorldView.Body._all.hero.mesh
	for klass: String in ["blade", "gun", "blast", ""]:      # each class has its own outfit on the same bones
		net.klass = klass
		view.set_local_fighter(net)
		view.show_state(state, 0.05)
		var him: MeshInstance3D = view.fighters[1].node
		var worn := WorldView.Body.hero(klass)
		_ok("outfit of %s" % ("no class" if klass == "" else klass), him.mesh == WorldView.Body._all[worn].mesh and (him.mesh == plain) == (klass == "") and him.material_override == view._mats["body_%s_0" % worn])
	for table: Dictionary in [Gear.WEAPONS, Gear.GUNS]:          # every weapon has its own mesh, and its ribbon takes the player's colour
		for id: String in table:
			var mesh: ArrayMesh = WorldView.Held.solid(id)
			var mine: Color = view._mat("solid_%s_1" % id).get_shader_parameter("company")
			_ok("%s in the hand" % id, mesh.resource_path == "res://assets/bodies/arm-%s.res" % id and mesh.get_aabb().size.x > 0.6 and mine == Color(Defs.COLORS[1], 1.0))
	for table: Dictionary in [Gear.WEAPONS, Gear.GUNS]:          # and every one its own light and heavy attack to look at
		for id: String in table:
			_ok("%s has a look for its attacks" % id, view.owns.LOOK.has(id) or id == "rail")      # the rail keeps its beam
	net.gun = "returner"                         # a thrown blade is seen in the air and gone from the hand
	view.set_local_fighter(net)
	state.shots = [{"id": 9001, "kind": "bullet", "id_of": "returner", "what": "light", "x": net.x + 6.0, "y": net.y, "dir": 0.0, "cid": 1, "fid": 0, "pid": 1, "left": 1.0, "spd": 30.0, "rad": 0.2}]
	view.show_state(state, 0.016)
	var shown := func() -> int: return view.owns._props.filter(func(n: Node3D) -> bool: return n.visible).size()
	var out: int = shown.call()
	state.shots = []
	view.show_state(state, 0.05)
	_ok("Returning Customer is seen in the air, then not", out > 0 and shown.call() == 0)
	var missing: Array = Audio.NAMES.filter(func(id: String) -> bool: return not audio._wav.has(id))
	for i in 200:
		if missing.is_empty(): break
		await create_timer(0.05).timeout
		missing = Audio.NAMES.filter(func(id: String) -> bool: return not audio._wav.has(id))
	_ok("every sound made, missing: %s" % [missing], missing.is_empty())
	view.clear()                                 # another run or another region: the blades went with the old land
	_ok("no thrown blade is kept from the old land", view.owns._props.is_empty())
	print("FAILED %d" % bad if bad else "all good")
	audio.queue_free()
	await process_frame
	quit(bad)
