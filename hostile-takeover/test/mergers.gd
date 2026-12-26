extends SceneTree
## Merger ultimates (6.4): every pair of classes, how strong they are next to the two ultimates apart, who may join and who may not, and what a merger costs.
## XDG_DATA_HOME=/tmp/mergers godot --headless --path . -s test/mergers.gd            everything
## ... -s test/mergers.gd -- rules | warden | brute                              one part, so the three can run side by side

const DT := 1.0 / 60.0
const Mergers := preload("res://combat/mergers.gd")

class FakeWorld:
	extends RefCounted
	func blocked(_x: int, _y: int) -> bool:
		return false

class FakeSim:
	extends RefCounted
	var state := {"t": 0.0, "seed": 5, "foes": {}, "shots": [], "zones": [], "fighters": {}, "builds": {}, "companies": {}, "players": {}, "boss": 0, "mode": "together"}
	var world: RefCounted = FakeWorld.new()
	var boss_hp := 1.0
	var foes: Foes
	var seen := []
	func emit_event(e: Dictionary) -> void:
		seen.append(e)
	func hurt_build(_bid: int, _n: float) -> void:
		pass

var bad := 0


func ok(yes: bool, what: String) -> void:
	print("ok   " if yes else "FAIL ", what)
	bad += 0 if yes else 1


## One company, one fighter for each class named
func game(klasses: Array) -> Dictionary:
	var sim := FakeSim.new()
	var g := {"sim": sim, "f": {}, "t": 0.0, "hurt": 0, "read": 0}
	sim.state.companies[1] = {"stock": {"ammo": 200}, "skills": {}, "hone": {}}
	sim.foes = Foes.new(sim)
	for i in klasses.size():
		var pid := i + 1
		var p := {"cid": 1, "klass": klasses[i], "weapon": "sabre", "armor": "suit", "ceo": "", "gun": "pistol", "kit": []}
		if Gear.STARTERS.has(klasses[i]):
			p.merge({"weapon": Gear.STARTERS[klasses[i]].weapon, "gun": Gear.STARTERS[klasses[i]].gun, "kit": Gear.STARTERS[klasses[i]].kit.duplicate()}, true)
		sim.state.players[pid] = p
		var f := Fighter.new(1, Sim.look(sim.state, pid))
		f.pid = pid
		f.pos = Vector2(50, 48 + i * 4)
		f.ult = 100.0
		g.f[pid] = f
		sim.state.fighters[pid] = f.to_net()
	return g


## Every fighter one step, and the host's words back to them, as main.gd does. deaf: nobody hears the host, as with a bad connection
func tick(g: Dictionary, inputs := {}, deaf := false) -> void:
	var sim: FakeSim = g.sim
	for pid: int in g.f:
		var f: Fighter = g.f[pid]
		var i: Dictionary = inputs.get(pid, {}).duplicate()
		i.state = sim.state
		if not i.has("aim"):
			i.aim = Vector2(58, 50)
		if not i.has("mouse"):
			i.mouse = i.aim
		for e: Dictionary in f.step(DT, i, sim.state.foes, Callable(), sim.state.zones, sim.state.shots):
			if e.kind != "fx":
				g.hurt += 1 if e.kind == "hurt" else 0
				sim.foes.from_fighter(pid, e)
		sim.state.fighters[pid] = f.to_net()
	g.t += DT
	if roundi(g.t * 60) % 2 == 0:
		sim.foes.step(1.0 / 30.0)
	if deaf:
		return
	while g.read < sim.seen.size():
		var e: Dictionary = sim.seen[g.read]
		g.read += 1
		if e.kind == "move" and e.has("for"):
			for f: Fighter in g.f.values():
				f.helped(e)


func run(g: Dictionary, seconds: float) -> void:
	for k in roundi(seconds / DT):
		tick(g)


func still(g: Dictionary, kind: String, at: Vector2, more := {}) -> int:
	var id: int = g.sim.foes.spawn(kind, at, 0)
	var f: Dictionary = g.sim.state.foes[id]
	f.act = "idle"
	f.dir = PI
	f.hp = 99999.0
	f.max = 99999.0
	f.merge(more, true)
	g.sim.foes._mind(id, f).gap = 9999.0
	return id


func lost(g: Dictionary, fid: int) -> float:
	return 99999.0 - float(g.sim.state.foes[fid].hp)


func said(g: Dictionary, what: String) -> Array:
	return g.sim.seen.filter(func(e: Dictionary) -> bool: return e.kind == "move" and e.get("what", "") == what)


## This player fires; the ones that draw a line draw it over the creatures. Gives back once the host has it
func fire(g: Dictionary, pid: int) -> void:
	tick(g, {pid: {"ult_hit": true, "mouse": Vector2(53, 50)}})
	for k in 90:
		if g.f[pid].act != "call":
			break
		tick(g, {pid: {"mouse": Vector2(53 + minf(12.0, k * 0.4), 50), "attack_hit": k > 32}})


## Plays on to the end, with the clicks a good player makes
func play(g: Dictionary) -> void:
	for k in roundi(16.0 / DT):
		if k > 60 and k % 30 == 0 and g.f.values().all(func(f: Fighter) -> bool: return f._free() and f._carpet_left <= 0.0) and _calm(g):
			return
		var i := {}
		for pid: int in g.f:
			var f: Fighter = g.f[pid]
			if f.act == "sheathe" and absf(f.act_t - Fighter.SHEATHE_AT) < DT or f._carpet_left > 0.0 and f._carpet_left < Fighter.CARPET_CLICK - 1.6:
				i[pid] = {"attack_hit": true}
		tick(g, i)


## Nothing of an ultimate or a merger is left running
func _calm(g: Dictionary) -> bool:
	var mv: Dictionary = g.sim.foes.mv
	return mv.mergers.is_empty() and mv.nobody.is_empty() and mv.dragons.is_empty() and mv.drops.is_empty() and mv.carpets.is_empty() and g.sim.state.zones.is_empty() and not g.sim.state.foes.values().any(func(f: Dictionary) -> bool: return f.has("mech"))


func _init() -> void:
	var part: String = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else ""
	for kind: String in ["warden", "brute"]:
		if part in ["", kind]:
			strength(kind)
	if part in ["", "rules"]:
		names()
		joining()
		refusals()
		cost()
	print("mergers: ", "all fine" if bad == 0 else "%d wrong" % bad)
	quit(1 if bad else 0)


func names() -> void:
	var all := {}
	for a: String in Mergers.ORDER:
		for b: String in Mergers.ORDER:
			all[Mergers.title(a, b)] = true
	ok(all.size() == 21 and not all.has("Merger"), "21 pairs have a name of their own")


## The same two players with the same keys, once merged and once not: what one creature loses
func duel(a: String, b: String, kind: String, merged: bool) -> float:
	var g := game([a, b])
	g.sim.state.mode = ""                 # nobody walks home in the middle of it
	var fid := still(g, kind, Vector2(55, 50), {"phase": 99})
	fire(g, 1)
	run(g, 0.4)
	if merged:
		var can: bool = g.f[2].can_join() == 1
		tick(g, {2: {"ult_hit": true}})
		var act: String = g.f[2].act
		play(g)
		if not can or act != "merge" or said(g, "merger").size() != 1 or said(g, "pulse").size() != Mergers.PULSES or not g.sim.foes.mv.mergers.is_empty() or g.f[2].act == "merge" or said(g, "refuse").size() > 0:
			ok(false, "%s + %s: can join %s, act %s, mergers %d, pulses %d" % [a, b, can, act, said(g, "merger").size(), said(g, "pulse").size()])
	else:
		g.sim.foes.mv.offers.clear()
		g.f[2].join_left = 0.0
		fire(g, 2)
		play(g)
		if not said(g, "merger").is_empty():
			ok(false, "%s and %s apart: they merged all the same" % [a, b])
	return lost(g, fid)


func strength(kind: String) -> void:
	var most := 0.0
	var least := 9.0
	var sum := 0.0
	for a: String in Mergers.ORDER:
		var row := []
		for b: String in Mergers.ORDER:
			var part := duel(a, b, kind, true) / maxf(1.0, duel(a, b, kind, false))
			most = maxf(most, part)
			least = minf(least, part)
			sum += part / 36.0
			row.append("%.2f" % part)
		print("     %s with each: %s" % [a, " ".join(row)])
	# a boss is the fair measure. Whether a brute loses its balance in the middle of it, and takes more then, is luck: there only the middle counts
	ok(sum >= 1.0 and sum <= 1.25 and (kind != "warden" or most <= 1.25 and least >= 1.1), "on a %s a merger does %.2f times what the two do at once without merging (%.2f to %.2f)" % [kind, sum, least, most])


func joining() -> void:
	# both at the same moment, before either has heard of the other
	for b: String in Mergers.ORDER:
		var g := game(["gun", b])
		still(g, "brute", Vector2(56, 50))
		tick(g, {1: {"ult_hit": true}, 2: {"ult_hit": true, "mouse": Vector2(54, 50)}}, true)
		for k in 90:
			if g.f[2].act != "call":
				break
			tick(g, {2: {"mouse": Vector2(54 + minf(10.0, k * 0.4), 50), "attack_hit": k > 20}}, true)
		tick(g)
		ok(said(g, "merger").size() == 1 and g.f[2].act == "merge" and g.f[2].ult == 0.0 and g.f[2]._carpet_left == 0.0 and g.sim.foes.mv.cuts.is_empty() and g.sim.foes.mv.carpets.is_empty(), "gun + %s pressed together: one merger, and no second ultimate" % b)
	# what each part does besides damage
	var g := game(["blade", "gun"])
	var fid := still(g, "brute", Vector2(54, 50))
	fire(g, 1)
	tick(g, {2: {"ult_hit": true}})
	run(g, 0.8)
	var f: Dictionary = g.sim.state.foes[fid]
	ok(float(f.get("pin", 0.0)) > 0.0 and float(f.dealt.get(2, 0.0)) > 0.0 and float(f.dealt.get(1, 0.0)) > 0.0, "both get the credit for their own part, and the Gunner's pins")
	var kinds := {}
	for e: Dictionary in g.sim.seen:
		if e.kind == "foe_hit" and int(e.pid) == 2:
			kinds[e.get("family", "")] = true
	ok(kinds.keys() == ["gun"], "the partner's part counts as the partner's kind of damage: %s" % [kinds.keys()])
	ok(g.f[2].act != "merge" and g.f[1].act == "cuts" and g.f[2].iframes > 0.0, "the partner is free again after %.1f s and safe a little longer" % Mergers.STANCE)
	g = game(["engineer", "medic"])
	g.f[1].hp = 20.0
	g.f[2].hp = 20.0
	fire(g, 1)
	tick(g, {2: {"ult_hit": true, "aim": Vector2(52, 50)}})
	run(g, 0.2)
	ok(g.f[1].shield > 0.0 and g.f[2].shield > 0.0, "a Medic who joins shields both")
	g = game(["medic", "mage"])
	fid = still(g, "brute", Vector2(54, 50))
	fire(g, 1)
	tick(g, {2: {"ult_hit": true}})
	run(g, 3.0)
	ok(g.sim.seen.any(func(e: Dictionary) -> bool: return e.kind == "kit" and e.get("what", "") == "freeze"), "a Mage who joins freezes")
	# a crowd
	g = game(["medic", "mage"])
	var many := []
	for i in 12:
		many.append(still(g, "brute", Vector2(50, 50) + Vector2.from_angle(i * TAU / 12.0) * 5.0))
	fire(g, 1)
	tick(g, {2: {"ult_hit": true}})
	run(g, 0.4)
	var each := 0.0
	for e: Dictionary in g.sim.seen:
		if e.kind == "foe_hit" and e.get("merger", false):
			each = maxf(each, e.n)
	ok(each > 0.0 and each < Mergers.worth(g.sim.foes, 2, "mage") * Mergers.WORTH.medic.mage / Mergers.PULSES * 0.5, "twelve in it share the partner's part: %.0f each" % each)
	# the first one falls: what the friend gave still comes
	g = game(["gun", "blade"])
	still(g, "brute", Vector2(55, 50))
	fire(g, 1)
	tick(g, {2: {"ult_hit": true}})
	g.sim.state.fighters.erase(1)
	g.f.erase(1)
	run(g, 5.0)
	ok(said(g, "pulse").size() == Mergers.PULSES, "the first one leaves the game in the middle: all %d pulses still come" % Mergers.PULSES)


func refusals() -> void:
	var g := game(["gun", "blade"])
	fire(g, 1)
	run(g, Mergers.WINDOW + 0.1)
	ok(g.f[2].can_join() == 0, "after %.0f s the offer is over" % Mergers.WINDOW)
	run(g, 0.5)
	tick(g, {2: {"ult_hit": true}})
	tick(g)
	ok(g.f[2].act == "cuts" and said(g, "merger").is_empty(), "and the key gives your own ultimate")
	g = game(["gun", "blade"])
	g.f[2].pos = Vector2(50, 80)
	fire(g, 1)
	tick(g)
	ok(g.f[2].can_join() == 0, "too far away: nothing to join")
	tick(g, {2: {"ult_hit": true}})
	tick(g)
	ok(g.f[2].act == "cuts" and said(g, "merger").is_empty(), "and your own ultimate works there")
	# the host does not take a fighter's word
	g = game(["gun", "blade"])
	g.f[2].ult = 0.0
	g.sim.foes.from_fighter(2, {"kind": "move", "what": "merge"})
	tick(g)
	ok(said(g, "merger").is_empty() and said(g, "refuse").size() == 1 and g.f[2].ult == 100.0, "nobody to join: refused, and the meter comes back")
	g = game(["gun", "blade"])
	g.sim.foes.mv.bars[2] = [1.0, 0.0]
	fire(g, 1)
	g.sim.foes.from_fighter(2, {"kind": "move", "what": "merge"})
	ok(said(g, "merger").is_empty() and said(g, "refuse").size() == 1, "a meter the host has not seen fill does not count")
	g = game(["gun", ""])
	fire(g, 1)
	tick(g)
	ok(g.f[2].can_join() == 0 and said(g, "offer").is_empty(), "a player without a class cannot join")
	# three at once: two merge, the third keeps the meter
	g = game(["gun", "blade", "mage"])
	fire(g, 1)
	run(g, 0.2)
	tick(g, {2: {"ult_hit": true}, 3: {"ult_hit": true}})
	run(g, 0.2)
	ok(said(g, "merger").size() == 1 and g.f[3].ult == 100.0 and g.f[3].act != "merge", "three at once: two merge and the third keeps the meter")
	# another company
	g = game(["gun", "blade"])
	g.sim.state.companies[2] = {"stock": {}, "skills": {}, "hone": {}}
	g.sim.state.players[2].cid = 2
	fire(g, 1)
	g.sim.foes.from_fighter(2, {"kind": "move", "what": "merge"})
	ok(said(g, "merger").is_empty(), "a rival cannot join")
	# alone nothing is different
	g = game(["blade"])
	fire(g, 1)
	ok(g.f[1].act == "cuts" and said(g, "offer").is_empty(), "alone there is no offer and no wait")


func cost() -> void:
	var g := game(["gun", "blade"])
	for i in 40:
		still(g, "brute", Vector2(54 + i % 8, 46 + i / 8 * 2))
	fire(g, 1)
	tick(g, {2: {"ult_hit": true}})
	var worst := 0
	var n := 0
	while not g.sim.foes.mv.mergers.is_empty() and n < 2000:
		n += 1
		g.sim.foes.mv.mergers[0].next = 0.0      # every pulse comes here, and none in the tick
		g.sim.foes.mv.mergers[0].gap = 1e6
		var t0 := Time.get_ticks_usec()
		Mergers.step(g.sim.foes)
		worst = maxi(worst, Time.get_ticks_usec() - t0)
		tick(g)
	ok(n == Mergers.PULSES, "%d pulses timed" % n)
	ok(worst < 4000, "forty creatures in it: the dearest pulse takes %.2f ms on the host" % (worst / 1000.0))
