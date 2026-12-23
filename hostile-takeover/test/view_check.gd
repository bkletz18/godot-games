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
	var c := {"name": "Acme", "color": 0, "ceo": "mage", "machine": 0, "robots": false, "cash": 9000.0, "research": [], "pow_made": 10, "pow_used": 2, "hone": {"sabre": 4}, "hq_level": 0, "policy": {}, "insured": false, "stock": {}, "chapter": 1, "items": [{"id": 1, "base": "sabre", "traits": ["inflammatory", "coldcalling"], "tier": 2}], "item": 1, "gun_item": 0, "feud": {2: 999.0}}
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
		_ok("one draw for %d fence posts, %d wires" % [view._posts.instance_count, view.fx._wires.instance_count], view._posts.instance_count == 200)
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
	_ok("tracks on the ground", view.terrain._wear.get_pixelv(Vector2i(28 * 4, int((24.0 + 0.62) * 4))).r > 0.0)
	state.builds.erase(bid)
	for i in 3: view.show_state(state, 0.1)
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
	view.play_event({"kind": "rift", "what": "loot", "cid": 1, "at": Vector2(96, 184), "goods": {"essence": 6}, "items": [{"base": "sabre", "tier": 2, "traits": ["vampiric"]}]})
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
	var missing: Array = Audio.NAMES.filter(func(id: String) -> bool: return not audio._wav.has(id))
	for i in 200:
		if missing.is_empty(): break
		await create_timer(0.05).timeout
		missing = Audio.NAMES.filter(func(id: String) -> bool: return not audio._wav.has(id))
	_ok("every sound made, missing: %s" % [missing], missing.is_empty())
	print("FAILED %d" % bad if bad else "all good")
	audio.queue_free()
	await process_frame
	quit(bad)
