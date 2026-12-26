extends SceneTree
## What the cards do in a fight (combat/deck_fx.gd): every effect on three moves, every booster against the same stack without it, and the ceiling on a boss.
## godot --headless --path . -s test/deck.gd

const DT := 1.0 / 30.0
var bad := 0


func ok(yes: bool, what: String) -> void:
	print(("ok    " if yes else "FAIL  ") + what)
	bad += 0 if yes else 1


func _init() -> void:
	_effects()
	_boosters()
	_moments()
	_boss()
	_players()
	_saved()
	print("deck: ", "all fine" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)


func _fresh(mates := 1) -> Sim:
	var sim := Sim.new(7)
	sim.set_mode("together")
	var cid := sim.add_company("Acme", false, "")
	for i in mates:
		var pid := sim.add_player(cid, "P%d" % (i + 1), "", "blade")
		var f := Fighter.new(pid, Sim.look(sim.state, pid))
		f.pos = Vector2(60, 60) + Vector2(0, -3.0 * i)
		sim.state.fighters[pid] = f.to_net()
		SimDeck.book(sim.state.players[pid])
	sim.need_foes()
	sim.foes.rng.seed = 5
	for x in range(20, 45):               # open ground, whatever the land is like
		for y in range(20, 45):
			sim.foes._solid[y * Defs.MAP.x + x] = 0
			sim.foes._rock[y * Defs.MAP.x + x] = 0
	return sim


func _on(sim: Sim, slot: String, ids: Array, lv := 1, pid := 1) -> void:
	sim.state.players[pid].deck.on[slot] = ids.map(func(id: String) -> Dictionary: return {"c": sim.new_id(), "id": id, "lv": lv})


## Six of them in a ragged heap in front of the player, that don't fight back
func _heap(sim: Sim, kind := "enforcer", n := 5) -> Array:
	var out := []
	for i in n:
		var fid: int = sim.foes.spawn(kind, Vector2(62.4, 60) + Vector2(1.5 * (i / 2), 1.5 * (i % 2) * (1 if i % 4 < 2 else -1)))
		sim.state.foes[fid].act = "idle"
		sim.state.foes[fid]["still"] = true
		out.append(fid)
	return out


func _run(sim: Sim, time: float) -> void:
	for i in int(time / DT):
		sim.state.t += DT
		sim.foes.step(DT)


func _lost(sim: Sim, all: Array) -> float:
	var n := 0.0
	for fid: int in all:
		n += sim.state.foes[fid].max - sim.state.foes[fid].hp if sim.state.foes.has(fid) else 0.0
	return n


## Uses a stack once on a heap and says what it did: {"dmg","fx","give","moved"}
func _try(ids: Array, slot := "attack", time := 7.5, ready := Callable(), kind := "enforcer", n := 5, lv := 1) -> Dictionary:
	var sim := _fresh(2)
	_on(sim, slot, ids, lv)
	var all := _heap(sim, kind, n)
	if ready.is_valid():
		ready.call(sim)
	var where := {}
	for fid: int in all:
		where[fid] = Vector2(sim.state.foes[fid].x, sim.state.foes[fid].y)
	sim.drain_events()
	DeckFx.used(sim.foes, 1, slot, where[all[0]], 0.0, all[0])
	var out := {"dmg": 0.0, "give": {}, "moved": 0.0, "stun": 0.0, "slow": 0.0, "own": 0, "dead": 0, "fx": 0, "sim": sim}
	for i in int(time / DT):
		sim.state.t += DT
		sim.foes.step(DT)
		for fid: int in all:
			var f: Dictionary = sim.state.foes.get(fid, {})
			if not f.is_empty():
				out.moved = maxf(out.moved, where[fid].distance_to(Vector2(f.x, f.y)))
				out.stun = maxf(out.stun, f.get("halt", 0.0))
				out.slow = maxf(out.slow, f.slow)
				out.own = maxi(out.own, 1 if f.cid != 0 else 0)
		for e: Dictionary in sim.drain_events():
			if e.kind == "foe_hit" and int(e.get("pid", 0)) == 1:
				out.dmg += e.n
			elif e.kind == "foe_dead":
				out.dead += 1
			elif e.kind == "card":
				if e.what == "give":
					for k: String in e:
						if e[k] is float or k == "guard":
							out.give[k] = out.give.get(k, 0.0) + float(e[k])
				else:
					out.fx += 1
	return out


const HARMLESS := ["heal", "shell", "take", "crow", "mud", "lunch", "hens", "grab", "canary", "magnet", "skin"]
const WAITS := ["dust"]                # does nothing until something hits it


func _effects() -> void:
	var line := []
	var fine := true
	for id: String in Deck.CARDS:
		if not Deck.is_effect(id):
			continue
		var got := _try([id])
		var up := _try([id], "ultimate")
		line.append("%s %d/%d" % [id, got.dmg, up.dmg])
		if id not in HARMLESS + WAITS and (got.dmg < 12.0 or up.dmg < minf(got.dmg * 1.2, 1000.0)):
			ok(false, "%s deals damage, more on an ultimate: %d / %d" % [id, got.dmg, up.dmg])
			fine = false
		if ("hit" in Deck.tags(id)) != (id not in HARMLESS):
			ok(false, "%s: its tags are right" % id)
	print("      damage on Attack/Ultimate: ", ", ".join(line))
	ok(fine, "every effect that should deal damage does")
	ok(_try(["heal"]).give.hp > 5.0 and _try(["shell"]).give.shield > 10.0 and _try(["skin"]).give.guard == 3.0, "healing, shield and plates reach the player")
	ok(_try(["take"], "attack", 3.0).own == 1, "Hostile takeover: one of them is ours")
	var t := _try(["take"], "attack", 9.0)
	ok(t.own == 1 and t.sim.state.foes.values().all(func(f: Dictionary) -> bool: return f.cid == 0), "and goes back after a while")
	ok(_try(["mud"]).slow > 0.3 and _try(["dog"]).stun > 1.0 and _try(["silo"]).stun > 1.0 and _try(["quake"]).stun > 0.5, "mud slows; hound, grain and tremor hold")
	ok(_try(["push"]).moved < 9.0 and _try(["tract"], "attack", 2.0, Callable(), "crawler").moved > 0.5, "throws and pulls stay in bounds")
	ok(_try(["reaper"], "attack", 1.0, func(sim: Sim) -> void:
		for f: Dictionary in sim.state.foes.values():
			f.hp = f.max * 0.15).dead == 5, "Reaper of accounts takes everything under a fifth")
	ok(_try(["wyrm"], "attack", 2.0, Callable(), "crawler").dead == 5, "Drill wyrm swallows the small ones")
	ok(_try(["dust"], "attack", 2.0, func(sim: Sim) -> void: sim.foes.deck.later.append({"t": sim.foes.t + 1.0, "do": "bee", "i": 0, "u": {"pid": 1, "at": Vector2(62, 60), "from": Vector2(60, 60), "dir": 0.0, "fid": 0, "mul": 1.0, "hit": {}, "up": {}, "gen": 0, "slot": "roll"}})).dmg > 60.0, "Coal dust goes off when something in it is hit")
	var hens := _try(["hens"], "attack", 0.1)
	var f: Dictionary = hens.sim.state.foes.values()[0]
	hens.sim.foes._start(f, hens.sim.foes._mind(1, f), "stock", Vector2(f.x, f.y))
	ok(f.atk.dmg == 0 and not Attacks.hits(f.atk, f, Vector2(f.x, f.y), 1.0), "with hens in its face the next blow hits nothing")
	var sim := _fresh()
	_on(sim, "attack", ["crow"])
	var fid: int = sim.foes.spawn("crawler", Vector2(64, 60))
	_run(sim, 1.0)
	DeckFx.used(sim.foes, 1, "attack", Vector2(66, 66), 0.0)
	_run(sim, 0.8)
	ok(sim.foes._ai[fid].what == "lure", "a creature leaves you for the scarecrow")
	_run(sim, 4.0)
	ok(sim.foes._ai[fid].what == "fighter", "until it is gone")
	sim = _fresh()
	_on(sim, "attack", ["magnet"])
	DeckFx.used(sim.foes, 1, "attack", Vector2(62, 60), 0.0)
	Arsenal.add_shot(sim.foes, "spit", Vector2(66, 60), PI, 0, 9)
	_run(sim, 0.8)
	ok(sim.state.shots.is_empty(), "Lodestone stops a shot")


## With the booster it has to be this much of the same stack without it
func _boosters() -> void:
	var plain: float = _try(["cold"]).dmg
	for x: Array in [["gold", 1.9, 2.1], ["copy", 1.4, 1.6], ["blast", 1.1, 2.6], ["fault", 1.2, 2.1], ["jump", 1.3, 2.4], ["bulk", 1.1, 1.65], ["down", 1.05, 2.0], ["whet", 1.2, 1.4],
			["early", 1.9, 2.1], ["fresh", 1.2, 1.3], ["heavy", 1.3, 1.4], ["hazard", 1.3, 1.45], ["steam", 1.9, 2.1], ["sole", 3.9, 4.1], ["seed", 1.9, 2.1], ["union", 1.05, 1.15], ["family", 1.3, 1.6], ["rust", 1.35, 1.45], ["wide", 0.99, 1.7]]:
		var n: float = _try(["cold", x[0]]).dmg / plain
		ok(n >= x[1] and n <= x[2], "%s: %.2f times as much" % [Deck.title(x[0]), n])
	ok(_try(["burn", "long"]).dmg / _try(["burn"]).dmg > 1.35, "Overtime: burns longer")
	ok(_try(["burn", "lease"], "attack", 14.0).dmg / _try(["burn"], "attack", 14.0).dmg > 2.5, "Eternal lease: keeps burning")
	ok(_try(["cold", "kick"]).give.get("mana", 0.0) >= 6.0 and _try(["cold", "refine"]).give.get("ult", 0.0) >= 4.0, "Kickback gives mana, Refinery charges the ultimate")
	ok(_try(["cold", "heart"]).give.hp > 3.0 and _try(["cold", "hat"]).give.less > 0.1 and _try(["cold", "leave"]).give.safe == 0.5, "Heart heals, Hard hat and Paid leave protect")
	ok(_try(["cold", "toe"], "attack", 1.0, Callable(), "crawler").moved > 1.0 and _try(["zap", "gravel"], "attack", 0.3).slow > 0.5, "Steel toe knocks back, Loose gravel slows")
	var low := func(sim: Sim) -> void:
		for f: Dictionary in sim.state.foes.values():
			f.hp = 5.0 if int(f.x * 10) % 2 == 0 else f.hp
	ok(_try(["cold", "boom"], "attack", 2.0, low).dmg > _try(["cold"], "attack", 2.0, low).dmg + 10.0, "Liquidation: the dead explode")
	ok(_try(["cold", "react"], "attack", 2.0, low).dmg > _try(["cold"], "attack", 2.0, low).dmg + 5.0, "Chain reaction: and set it off again")
	ok(_try(["cold", "harv"], "attack", 2.0, low).give.get("hp", 0.0) >= 3.0, "Harvest bonus heals")
	var pay := func(sim: Sim) -> void:
		low.call(sim)
		sim.state.companies[1].cash = 0.0
	ok(_try(["cold", "petty"], "attack", 2.0, pay).sim.state.companies[1].cash >= 15.0, "Petty cash pays")
	ok(_try(["cold", "rain"], "attack", 1.0, func(sim: Sim) -> void: sim.state.fighters[1].hp = 10.0).dmg / _try(["cold"], "attack", 1.0).dmg > 1.35, "Rainy day fund: when it pours")
	ok(_try(["cold", "vein"], "attack", 1.0, func(sim: Sim) -> void:
		for f: Dictionary in sim.state.foes.values():
			f.slow = 2.0).dmg / _try(["cold"], "attack", 1.0).dmg > 1.25, "Vein finder: on slowed ones")
	ok(_try(["cold", "turf"], "attack", 1.0, func(sim: Sim) -> void: sim.state.claims["%d,%d" % [int(60 / Defs.CELL / Defs.CLAIM), int(60 / Defs.CELL / Defs.CLAIM)]] = 1).dmg / _try(["cold"], "attack", 1.0).dmg > 1.25, "Home turf: on your own land")
	ok(_try(["cold"], "attack", 7.5, Callable(), "enforcer", 5, 3).dmg / plain > 1.9, "level 3 is twice as strong")
	ok(_try(["cold", "join", "zap"]).dmg > plain + 30.0, "Merger: both happen")
	for id: String in Deck.CARDS:         # none of them stumbles, at any level
		if not Deck.is_effect(id):
			for x: String in ["thorn", "shell", "cart"]:
				_try([x, id], "roll", 1.5, Callable(), "crawler", 3, 3)
	ok(true, "every booster on a wall, a shield and a cart")


## The moves themselves set the cards off, through what a fighter really reports
func _moments() -> void:
	var sim := _fresh()
	var all := _heap(sim, "enforcer", 1)
	for slot: String in Deck.SLOTS:
		_on(sim, slot, ["zap"])
	sim.drain_events()
	_run(sim, 1.0)
	var uses := func() -> Array:
		return sim.drain_events().filter(func(e: Dictionary) -> bool: return e.kind == "card" and e.what == "use").map(func(e: Dictionary) -> String: return e.slot)
	sim.foes.from_fighter(1, {"kind": "strike", "fid": all[0], "dmg": 12.0, "posture": 5.0, "heavy": false, "act": "swing1"})
	ok(uses.call().is_empty(), "a first hit is only a hit")
	sim.foes.from_fighter(1, {"kind": "strike", "fid": all[0], "dmg": 12.0, "posture": 5.0, "heavy": false, "act": "swing3"})
	ok(uses.call() == ["attack"], "the third hit plays Attack")
	sim.foes.from_fighter(1, {"kind": "strike", "fid": all[0], "dmg": 12.0, "posture": 5.0, "heavy": false, "act": "swing3"})
	ok(uses.call().is_empty(), "and rests a moment")
	sim.state.fighters[1].act = "roll"
	_run(sim, 0.2)
	ok(uses.call() == ["roll"], "a roll plays Roll once")
	sim.state.fighters[1].act = "idle"
	sim.foes.from_fighter(1, {"kind": "cast", "spell": String(sim.state.players[1].spells.filter(func(id: String) -> bool: return Gear.can_cast("blade", id))[0]), "at": Vector2(60, 60), "dir": 0.0})
	ok(uses.call() == ["spell"], "a spell plays Spell")
	sim.state.foes[all[0]].erase("still")
	sim.foes._start(sim.state.foes[all[0]], sim.foes._mind(all[0], sim.state.foes[all[0]]), "boot", Vector2(62.4, 60))
	sim.foes.from_fighter(1, {"kind": "parry", "fid": all[0], "perfect": true, "seq": sim.state.foes[all[0]].atk.seq})
	ok(uses.call() == ["parry"], "a parry plays Parry")
	sim.foes.ult_end[1] = sim.foes.t + 0.01
	_run(sim, 0.1)
	ok(uses.call() == ["ultimate"], "an ultimate plays Ultimate")
	_run(sim, 4.0)
	uses.call()
	all = _heap(sim, "enforcer", 1)
	for i in 5:
		sim.foes.damage(all[0], 1.0, 1, 0.0, "gun")
	ok(uses.call() == ["attack"], "so does every fifth bullet that lands")


## However much is stacked, cards add less than a third to what a player deals to a boss
func _boss() -> void:
	var sim := _fresh()
	SimDeck.reach(sim, 1, 3)
	for slot: String in Deck.SLOTS:
		_on(sim, slot, {"attack": ["fist", "gold", "copy"], "parry": ["burn", "lease", "bulk"], "roll": ["actgod", "gold", "long"], "spell": ["hole", "sole"], "ultimate": ["fist", "sole"]}[slot], 3)
	var fid: int = sim.foes.wake_boss("warden")
	var f: Dictionary = sim.state.foes[fid]
	f.x = 63.0
	f.y = 60.0
	f.home = Vector2(63, 60)
	var own := 0.0
	for i in 60:
		own += sim.foes.damage(fid, 15.0, 1, 0.0, "melee")
		for slot: String in Deck.SLOTS:
			DeckFx.used(sim.foes, 1, slot, Vector2(f.x, f.y), 0.0, fid)
		_run(sim, 1.0)
	var cards: float = f.get("carded", {}).get(1, 0.0)
	ok(cards > 0.15 * own and cards <= DeckFx.BOSS_FREE + 0.32 * own, "a full build at level 3 adds %d to %d against the Warden" % [cards, own])


func _players() -> void:
	var f := Fighter.new(1, {})
	f.hp = 40.0
	f.helped({"kind": "card", "what": "give", "for": [1], "hp": 10.0})
	f.helped({"kind": "card", "what": "give", "for": [2], "hp": 10.0})
	ok(is_equal_approx(f.hp, 50.0), "healing reaches who it is for")
	f.helped({"what": "give", "for": [1], "hp": -500.0})
	ok(f.hp == 1.0, "a price never kills")
	f.hp = 50.0
	f.helped({"what": "give", "for": [1], "guard": 3, "t": 5.0})
	var ev := []
	for i in 4:
		f._harm(10.0, 0, {}, ev)
	ok(is_equal_approx(f.hp, 50.0 - 10.0 * f.easing.hurt), "three hits bounce off, the fourth doesn't")
	f.hp = 50.0
	f.helped({"what": "give", "for": [1], "less": 0.5, "t": 1.0})
	f._harm(10.0, 0, {}, ev)
	ok(is_equal_approx(f.hp, 50.0 - 5.0 * f.easing.hurt), "less damage is less damage")


func _saved() -> void:
	var sim := _fresh()
	_on(sim, "attack", ["burn", "lease"])
	_heap(sim)
	DeckFx.used(sim.foes, 1, "attack", Vector2(63, 60), 0.0)
	_run(sim, 0.5)
	var other := Sim.new(1)
	other.from_save(bytes_to_var(var_to_bytes(sim.to_save())))
	other.need_foes()
	for i in 10:
		other.foes.step(DT)
	ok(other.state.zones.filter(func(z: Dictionary) -> bool: return z.kind == "card").is_empty(), "what lay on the ground is gone after loading, without an error")
