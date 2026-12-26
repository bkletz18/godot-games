extends SceneTree
## Combat checks. Run: godot --headless --path . -s test/combat_test.gd -- [all|units|sweep|cues|arms|ult|foes|fence|duel|table|clicks|kits|soak]

const DT := 1.0 / 30.0

class FakeWorld:
	extends RefCounted
	var rocks := {}
	func blocked(x: int, y: int) -> bool:
		return rocks.has(Vector2i(x, y))

class FakeSim:
	extends RefCounted
	var state := {"t": 0.0, "seed": 5, "foes": {}, "shots": [], "zones": [], "fighters": {}, "builds": {}, "companies": {}, "boss": 0}
	var world: RefCounted = FakeWorld.new()
	var boss_hp := 1.0
	var foes: Foes
	var log := {}
	func emit_event(e: Dictionary) -> void:
		var k: String = e.kind + (":" + e.what if e.has("what") else "")
		log[k] = log.get(k, 0) + 1
	func hurt_build(bid: int, n: float) -> void:
		state.builds[bid].hp -= n
		if state.builds[bid].hp <= 0:
			state.builds.erase(bid)

## skill: "good" parries and rolls, "mash" only swings. err: timing error in seconds, miss: share of attacks it doesn't answer
class Bot:
	extends RefCounted
	var f: Fighter
	var skill := "good"
	var err := 0.0
	var miss := 0.0
	var rng := RandomNumberGenerator.new()
	var plan := {}
	var stats := {"parry": 0, "hurt": 0, "roll": 0, "swing": 0, "flask": 0, "by": {}}
	var beat := 0.0
	var ults := true
	var tap_at := {}
	var heavy := false                # presses the heavy key whenever there's time, and uses the gun on whoever reels
	var hold := 0.0

	func input(st: Dictionary, dt: float) -> Dictionary:
		var i := {"move": Vector2.ZERO, "aim": f.pos + Vector2.RIGHT, "attack": false, "attack_hit": false, "guard": false, "guard_hit": false, "roll_hit": false, "flask_hit": false, "spell": 0}
		beat -= dt
		if not f.stage.is_empty():
			# tap the next note, about as well as it parries
			for k in f.stage.notes.size():
				var note: Dictionary = f.stage.notes[k]
				if note.got == -1:
					if not tap_at.has(k):
						tap_at[k] = note.at + rng.randfn(0.0, err * 1.3) + (9.0 if rng.randf() < miss else 0.0)
					if f.stage.t >= tap_at[k]:
						i.tap = note.p
						tap_at[k] = INF
					break
			return i
		if f.act == "sheathe":
			# Thousand Cuts: the one click that sheathes the sword, about as well as it taps the notes
			if not tap_at.has(-1):
				tap_at[-1] = Fighter.SHEATHE_AT + rng.randfn(0.0, err * 1.3) + (9.0 if rng.randf() < miss else 0.0)
			if f.act_t >= tap_at[-1]:
				i.attack_hit = true
				tap_at[-1] = INF
			return i
		tap_at.clear()
		var who := 0
		var near := INF
		for fid: int in st.foes:
			var o: Dictionary = st.foes[fid]
			var d := f.pos.distance_to(Vector2(o.x, o.y)) - Attacks.radius_of(o)
			if o.cid == 0 and o.act != "dead" and d < near:
				near = d
				who = fid
		if who == 0:
			return i
		var e: Dictionary = st.foes[who]
		var at := Vector2(e.x, e.y)
		i.aim = at
		var to := (at - f.pos).normalized()
		if near > maxf(1.5, Gear.WEAPONS[f.weapon].reach - 1.2):
			i.move = to
		if skill == "mash":
			i.attack_hit = near < 2.6 and beat <= 0.0
			if i.attack_hit:
				beat = 0.15
			return i
		if skill == "gun":
			# keeps away and shoots. With miss < 1 it also rolls out of what's coming
			i.move = -to if near < 9.0 else (to if near > 12.0 else to.orthogonal())
			var home: Vector2 = e.get("home", at)
			if f.pos.distance_to(home) > 22.0:
				i.move = (home - f.pos).normalized() + i.move * 0.5
			i.shoot = true
			i.shoot_hit = f.traits.has("overdrawn") and f.mag <= 0 and f.hp > 45.0      # pays in health as long as it can afford to
			i.ammo = 999
			var c := f.incoming()
			if not c.is_empty() and c.sure and c.left < 0.1 and rng.randf() > miss:
				i.roll_hit = true
				i.shoot = false
			if f.hp < 42.0 and f.flasks > 0 and near > 4.0:
				i.flask_hit = true
			return i
		# find the most urgent attack that threatens us
		var soon := INF
		var by := {}
		var danger := false
		for fid: int in st.foes:
			var o: Dictionary = st.foes[fid]
			if o.act != "attack" or o.cid != 0 or o.atk.is_empty() or o.atk.dmg <= 0:
				continue
			var a: Dictionary = o.atk
			var p := Vector2(o.x, o.y)
			var left: float = a.windup - o.act_t
			var hit := false
			match a.shape:
				"ring":
					left += a.active * f.pos.distance_to(a.at) / a.r
					hit = left > -0.05
				"line":
					left += a.active * maxf(0.0, f.pos.distance_to(a.at) - 1.5) / a.r
					var rel := (f.pos - Vector2(a.at)).rotated(-float(a.dir))
					hit = absf(rel.y) < a.width * 0.5 + 0.8 and rel.x > 0.0 and left > -0.05
				"circle":
					hit = left > -a.active and Attacks.hits(a, o, f.pos, 0.8)
				_:
					hit = left > -a.active and f.pos.distance_to(p) < a.r + 2.0 and absf(angle_difference(a.dir, (f.pos - p).angle())) < a.half + 0.5
			if hit and left < soon:
				soon = left
				by = o
			danger = danger or (hit and left < 0.75)
		if not by.is_empty():
			var seq: int = by.atk.seq
			if not plan.has(seq):
				plan[seq] = {"off": rng.randfn(0.0, err), "skip": rng.randf() < miss, "did": false}
			var pl: Dictionary = plan[seq]
			var p := Vector2(by.x, by.y)
			var lead: float = 0.07 + pl.off
			if not pl.skip:
				if by.atk.red:
					if by.atk.has("spots") and soon > 0.3:
						i.move = (f.pos - Vector2(by.atk.at)).normalized() if f.pos.distance_to(by.atk.at) > 0.1 else to.orthogonal()
					elif soon < lead and not pl.did:
						pl.did = true
						i.roll_hit = true
						stats.roll += 1
						i.move = to if by.atk.shape == "ring" else -to
				elif soon < 0.5:
					i.aim = p
					i.move = Vector2.ZERO
					if soon < lead and not pl.did:
						pl.did = true
						i.guard_hit = true
					i.guard = pl.did
		if danger:
			return i
		if ults and f.ult >= 100.0 and near < 6.0 and e.act != "stagger":
			i.ult_hit = true
			return i
		for z: Dictionary in st.zones:
			if z.kind == "fire" and f.pos.distance_to(Vector2(z.x, z.y)) < z.r + 0.6:
				i.move = (f.pos - Vector2(z.x, z.y)).normalized()
				return i
		if f.hp < 42.0 and f.flasks > 0:
			i.move = -to
			if near > 4.0 or e.act == "stagger":
				i.flask_hit = true
				stats.flask += 1
		elif heavy and hold > 0.0:
			hold -= dt
			i.heavy = true
		elif heavy and near < maxf(2.0, Gear.WEAPONS[f.weapon].reach - 0.7) and f._free() and f.stamina > 35.0 and (e.act == "stagger" and e.stag > 0.9 or e.get("served", 0.0) > 0.0 and e.act != "attack"):
			hold = 0.45
			i.heavy = true            # 5.4: the heavy blow has its own key
			i.heavy_hit = true
		elif heavy and f.gun != "" and near > 3.0 and f.mag > 0 and f._free() and beat <= 0.0:
			i.shoot_hit = true
			i.lock = who
			beat = 0.12
		elif e.kind == "repo" and not open(e) and near < 2.5:
			pass                      # nothing gets through the shield: wait for his next blow
		elif near < maxf(2.0, Gear.WEAPONS[f.weapon].reach - 0.7) and beat <= 0.0 and (f.stamina > 40.0 or e.act == "stagger"):
			i.attack_hit = true
			beat = 0.12
		return i

	func open(e: Dictionary) -> bool:
		return e.get("open", 0.0) > 0.0 or e.act in ["stagger", "held", "roar"] or e.act == "attack" and e.act_t > e.atk.windup or absf(angle_difference(e.dir, (f.pos - Vector2(e.x, e.y)).angle())) > 1.0

var bad := 0

var ease_id := "hard"                 # Fighter.EASE to test with


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "ease":      # -- ease=normal style check: only the boss tables
		ease_id = args[1]
		new_boss("repo", 12, false)
		new_boss("board", 8, false)
		quit()
		return
	var what: String = args[0] if args.size() > 0 else "all"
	if what in ["all", "units"]:
		units()
	if what in ["all", "sweep"]:
		sweep()
		sparse()
	if what in ["all", "arms"]:
		weapons()
		guns()
		spells()
		timing()
	if what in ["all", "ult"]:
		ultimate()
	if what in ["all", "foes"]:
		newcomers()
	if what in ["all", "fence"]:
		fences()
	if what in ["all", "cues"]:
		cues()
	if what in ["all", "duel"]:
		duels()
	if what in ["all", "table"]:
		table(12 if args.size() < 2 else int(args[1]), "" if args.size() < 3 else args[2], args.size() > 3)
	if what in ["all", "traits"]:
		trait_units()
	if what in ["all", "three"]:
		people()
		elites()
		rift()
		feud()
	if what == "pairs":
		pairs(int(args[1]) if args.size() > 1 else 6, args[2] if args.size() > 2 else "")
	if what in ["all", "rings"]:
		rings()
	if what in ["all", "combos"]:
		combos(8 if args.size() < 2 else int(args[1]), "" if args.size() < 3 else args[2], "" if args.size() < 4 else args[3])
	if what in ["all", "clicks"]:
		clicks()
	if what in ["all", "kits"]:
		kits()
	if what in ["all", "soak"]:
		soak()
	print("FAILED %d" % bad if bad else "ALL OK")
	quit(1 if bad else 0)

func ok(good: bool, what: String) -> void:
	if not good:
		bad += 1
	print(("ok   " if good else "FAIL ") + what)

## Runs a fight and returns {"win","time","hp","stats"}. Fighters tick at 60, the host at 30, like the real game.
func fight(bots: Array, seed: int, weapon := "pipe", limit := 480.0, armor := "suit", more := {}) -> Dictionary:
	var sim := FakeSim.new()
	sim.state.seed = seed
	sim.foes = Foes.new(sim)
	var n := 0
	for b: Bot in bots:
		n += 1
		var gear := {"weapon": weapon, "armor": armor, "ceo": ""}
		gear.merge(more, true)
		b.f = Fighter.new(n, gear)
		b.f.set_ease(ease_id)
		b.f.pos = Vector2(88, 72) + Vector2.from_angle(n * 1.4) * 10.0
		b.rng.seed = seed * 31 + n
		sim.state.fighters[n] = b.f.to_net()
		sim.state.companies[n] = gear
	sim.boss_hp = Fighter.EASE[ease_id].boss
	var boss := sim.foes.wake_boss(more.get("boss", "warden"))
	var t := 0.0
	var free := func(_p: Vector2) -> bool: return false
	var stag := 0
	var dealt := {}
	while t < limit:
		t += DT
		sim.foes.step(DT)
		if sim.state.boss == 0:
			break
		dealt = sim.state.foes[boss].dealt
		var up := 0
		for b: Bot in bots:
			for sub in 2:
				var inp := b.input(sim.state, DT * 0.5)
				for e: Dictionary in b.f.step(DT * 0.5, inp, sim.state.foes, free, sim.state.zones, sim.state.shots):
					if e.kind == "parry" or e.kind == "hurt":
						b.stats[e.kind] += 1
						if e.kind == "hurt" and sim.state.foes.has(e.by):
							var nm: String = sim.state.foes[e.by].atk.get("name", "?")
							b.stats.by[nm] = b.stats.by.get(nm, 0) + 1
					if e.kind != "fx":
						sim.foes.from_fighter(b.f.cid, e)
			sim.state.fighters[b.f.cid] = b.f.to_net()
			up += 0 if b.f.down else 1
		if up == 0:
			break
	var hp := 0.0
	if sim.state.foes.has(boss):
		hp = sim.state.foes[boss].hp / sim.state.foes[boss].max
	return {"win": sim.state.boss == 0, "time": t, "boss": hp, "log": sim.log, "dealt": dealt}

func bot(skill: String, err := 0.0, miss := 0.0) -> Bot:
	var b := Bot.new()
	b.skill = skill
	b.err = err
	b.miss = miss
	return b

func duels() -> void:
	for set_: Array in [["perfect", "good", 0.0, 0.0, "pipe"], ["skilled", "good", 0.035, 0.06, "pipe"], ["average", "good", 0.06, 0.2, "pipe"], ["skilled sabre", "good", 0.035, 0.06, "sabre"], ["skilled hammer", "good", 0.035, 0.06, "hammer"],
			["masher", "mash", 0.0, 0.0, "pipe"], ["masher edge", "mash", 0.0, 0.0, "edge"]]:
		var wins := 0
		var total := 0.0
		var best := 1.0
		var line := ""
		for s in 12:
			var b := bot(set_[1], set_[2], set_[3])
			var r := fight([b], s + 1, set_[4])
			wins += 1 if r.win else 0
			total += r.time
			best = minf(best, r.boss)
			line = "%s stag %d %s" % [b.stats, r.log.get("stagger", 0), r.log]
		print("%s: %d/12 wins, mean %.0f s, lowest boss hp %.0f%% | %s" % [set_[0], wins, total / 12, best * 100, line])
		if set_[0] == "perfect":
			ok(wins == 12 and total / 12 > 115 and total / 12 < 250, "a clean solo fight takes 2 to 4 minutes")
		if set_[1] == "mash":
			ok(wins == 0, "mashing never wins")
	var four := [bot("good", 0.035, 0.06), bot("good", 0.035, 0.06), bot("good", 0.035, 0.06), bot("mash")]
	var r := fight(four, 9)
	print("four fighters: %s" % r)
	ok(r.log.get("boss:phase", 0) == 2 and r.dealt.size() == 4, "four fighters, both phases, damage tracked for each")

## Scripted players against the older bosses. Prints how often each wins out of n
const PLAYERS := {"perfect": [0.0, 0.0], "expert": [0.035, 0.06], "skilled": [0.047, 0.12], "average": [0.06, 0.2]}

func table(most := 12, only := "", guns_only := false) -> void:
	for boss: String in ["repo", "board"]:
		if only == "" or only == boss:
			new_boss(boss, most, guns_only)
	var strong := {"forged": forged(2), "skills": {"stamina": 3, "health": 3, "blade": 2, "roll": 1, "riposte": 1}}
	for boss: String in ["warden", "foreman"]:
		if only != "" and boss != only:
			continue
		print("%s%s" % [boss, ", vest, no skills" if boss == "warden" else ", plate, two abilities at level 2, 10 skill points"])
		for weapon: String in Gear.WEAPONS if not guns_only else {}:
			if boss == "foreman" and weapon == "pipe":
				continue
			var line := "  %-8s" % weapon
			for who: String in PLAYERS.keys() + ["masher"]:
				# every kind of player with the sabre, fewer fights with the rest
				var n := most if weapon == "sabre" else most / 2
				if weapon != "sabre" and who in ["expert", "average"]:
					continue
				var more := {"boss": boss}
				if boss == "foreman":
					more.merge(strong)
				var wins := 0
				var time := 0.0
				var low := 1.0
				for s in n:
					var b := bot("mash") if who == "masher" else bot("good", PLAYERS[who][0], PLAYERS[who][1])
					var r := fight([b], s + 101, weapon, 480.0, "vest" if boss == "warden" else "plate", more)
					wins += 1 if r.win else 0
					time += r.time
					low = minf(low, r.boss)
				line += " | %s %d/%d %3.0fs %3.0f%%" % [who, wins, n, time / n, low * 100]
				if weapon == "sabre" or who == "masher":
					match who:
						"perfect": ok(wins == n, "%s: perfect play wins" % boss)
						"skilled": ok(wins * 10 >= n * 4 and wins * 10 <= n * 8, "%s: skilled wins about half, %d of %d" % [boss, wins, n])
						"average": ok(wins * 4 <= n, "%s: average rarely wins, %d of %d" % [boss, wins, n])
						"masher": ok(wins == 0, "%s: a masher with %s never wins" % [boss, weapon])
			print(line)
		for gun: String in Gear.GUNS:
			var line := "  only %-8s" % gun
			var n := most / 3
			for dodge: float in [1.0, 0.4]:
				var more := {"boss": boss, "gun": gun}
				if boss == "foreman":
					more.merge(strong)
				var wins := 0
				var low := 1.0
				var time := 0.0
				for s in n:
					var r := fight([bot("gun", 0.0, dodge)], s + 301, "sabre", 480.0, "vest" if boss == "warden" else "plate", more)
					wins += 1 if r.win else 0
					low = minf(low, r.boss)
					time += r.time
				line += " | %s %d/%d %3.0fs %3.0f%%" % ["keeps away" if dodge == 1.0 else "and rolls", wins, n, time / n, low * 100]
				var main_gun: bool = String(Gear.GUNS[gun].klass) != "" and Gear.main_hand(Gear.GUNS[gun].klass) == "gun"
				if main_gun or dodge < 1.0 and boss == "warden":      # 5.8: a gun-only player may win, up close and slowly. 6.3: quicker with a gun that is somebody's main weapon
					ok(wins == 0 or time / n > (120.0 if main_gun else 200.0), "%s: only shooting the %s and rolling is slow, %.0f s" % [boss, gun, time / n])
				else:
					ok(wins == 0, "%s: only shooting the %s never wins" % [boss, gun])
			print(line)

func sweep() -> void:
	var foe := {"kind": "warden", "x": 2.0, "y": 0.0, "dir": PI, "hp": 100.0, "cid": 0, "act": "attack", "act_t": 0.0, "slow": 0.0}
	for spam in 3:
		var got := ""
		var ms := 0
		for lead in range(0, 260, 10):
			var f := Fighter.new(1, {})
			foe.atk = Attacks.make("fist1", Vector2(2, 0), PI, lead + 1)
			foe.act_t = 0.0
			var t := 0.0
			var res := "hurt"
			var press: float = foe.atk.windup - lead / 1000.0
			var pressed := false
			var extra := []
			for k in spam:
				extra.append(press - 0.21 * (k + 1))
			while t < 0.75:
				t += 0.005
				foe.act_t = t
				var hit := false
				if not pressed and t >= press:
					pressed = true
					hit = true
				for k in extra.size():
					if extra[k] >= 0.0 and t >= extra[k]:
						extra[k] = -1.0
						hit = true
				for e: Dictionary in f.step(0.005, {"aim": Vector2(2, 0), "guard_hit": hit, "guard": pressed}, {1: foe}, Callable()):
					if e.kind == "parry":
						res = "parry"
					elif e.kind == "fx" and e.what == "block":
						res = "block"
			got += {"parry": "P", "block": "b", "hurt": "x"}[res]
			ms = lead if res == "parry" else ms
		print("parry sweep, %d early presses, 0-250 ms before the hit: %s" % [spam, got])
		ok(ms in [[150, 160], [70, 80], [30, 40]][spam], "window about %d ms" % ms)

func setup() -> FakeSim:
	var sim := FakeSim.new()
	sim.foes = Foes.new(sim)
	return sim

func units() -> void:
	var none := Callable()
	var foe := {"kind": "brute", "x": 2.0, "y": 0.0, "dir": PI, "hp": 100.0, "cid": 0, "act": "attack", "act_t": 1.0, "slow": 0.0}
	# red attacks go through guard, attacks from behind too, and rolls dodge both
	for c: Array in [["grab", Vector2(5, 0), "guard", "hurt"], ["swipe", Vector2(-5, 0), "guard", "hurt"], ["swipe", Vector2(5, 0), "guard", "parry"], ["grab", Vector2(5, 0), "roll", ""]]:
		var f := Fighter.new(1, {})
		foe.atk = Attacks.make(c[0], Vector2(2, 0), PI, 1)
		foe.act_t = foe.atk.windup - 0.02
		var res := ""
		for k in 6:
			for e: Dictionary in f.step(0.02, {"aim": c[1], "guard_hit": k == 0 and c[2] == "guard", "guard": c[2] == "guard", "roll_hit": k == 0 and c[2] == "roll"}, {1: foe}, none):
				res = e.kind if e.kind != "fx" else res
			foe.act_t += 0.02
		ok(res == c[3], "%s aimed %s with %s -> '%s'" % [c[0], c[1], c[2], res])
	# guard breaks
	var g := Fighter.new(1, {})
	var broke := 0
	foe.atk = Attacks.make("fist1", Vector2(2, 0), PI, 1)
	while broke < 9 and g.act != "broken":
		broke += 1
		foe.atk = Attacks.make("fist1", Vector2(2, 0), PI, broke)
		foe.act_t = 0.0
		for k in 40:
			g.step(0.02, {"aim": Vector2(5, 0), "guard": true}, {1: foe}, none)
			foe.act_t += 0.02
			if g.act == "broken":
				break
	ok(broke >= 3 and broke <= 5, "guard breaks on blocked fist %d" % broke)
	# hits to down a new player
	var hits := 0
	var h := Fighter.new(1, {})
	while not h.down:
		hits += 1
		foe.atk = Attacks.make("fist1", Vector2(2, 0), PI, 100 + hits)
		foe.act_t = 0.0
		for k in 60:
			h.step(0.02, {}, {1: foe}, none)
			foe.act_t += 0.02
	ok(hits in [3, 4], "%d Warden hits down a new player" % hits)
	h.respawn(Vector2(9, 9))
	ok(not h.down and h.hp == 100.0 and h.pos == Vector2(9, 9), "respawn")
	# click is a swing, hold a heavy, combo runs 1 2 3
	var c := Fighter.new(1, {})
	var acts := []
	for k in 120:
		c.step(1.0 / 60, {"attack": k % 24 < 5, "attack_hit": k % 24 == 0}, {}, none)
		if acts.is_empty() or acts[-1] != c.act:
			acts.append(c.act)
	ok("swing1" in acts and "swing2" in acts and "swing3" in acts and not "heavy" in acts, "clicks: %s" % [acts])
	c = Fighter.new(1, {})
	var dummy := {"kind": "brute", "x": 2.0, "y": 0.0, "dir": PI, "hp": 100.0, "cid": 0, "act": "idle", "act_t": 0.0, "atk": {}}
	var heavy := []
	for k in 80:
		for e: Dictionary in c.step(1.0 / 60, {"aim": Vector2(5, 0), "heavy": true, "heavy_hit": k == 0}, {1: dummy}, none):
			if e.kind == "own":
				heavy.append(e.what == "heavy")
	ok(heavy == [true], "the heavy key gives one heavy: %s" % [heavy])
	# flasks
	c.hp = 10.0
	for k in 300:
		c.step(1.0 / 60, {"flask_hit": true}, {}, none)
	ok(c.flasks == 0 and c.hp == 100.0, "three flasks, hp %d" % c.hp)
	c.hp = 50.0
	for k in 60:
		c.step(1.0 / 60, {}, {}, none)
		c.refill(1.0 / 60)
	c.step(1.0 / 60, {}, {}, none)
	c.refill(1.0 / 60)
	ok(c.flasks == 3 and absf(c.hp - 62.2) < 0.1, "refill: hp %.1f after a second" % c.hp)
	# spells and parried spit
	var sim := setup()
	sim.state.fighters[1] = {"x": 50.0, "y": 50.0, "dir": 0.0, "hp": 100.0, "down": false, "weapon": "pipe"}
	var ids := []
	for k in 6:
		ids.append(sim.foes.spawn("brute", Vector2(54 + k * 2, 50), 0))
	for s: String in ["bolt", "frost", "chain", "heal"]:
		for k in 15:
			sim.foes.step(DT)
		sim.foes.from_fighter(1, {"kind": "cast", "spell": s, "at": Vector2(50, 50), "dir": 0.0})
	var hurt := 0
	for id: int in ids:
		hurt += 1 if sim.state.foes[id].hp < 190.0 else 0
	ok(hurt == 5 and sim.state.zones.size() == 2, "spells: %d hurt, zones %d" % [hurt, sim.state.zones.size()])
	sim.foes.from_fighter(1, {"kind": "strike", "fid": ids[0], "dmg": 99999, "posture": 0, "heavy": true})
	sim.foes.from_fighter(1, {"kind": "strike", "fid": ids[5], "dmg": 20, "posture": 0, "heavy": false})
	ok(sim.state.foes[ids[0]].hp > 50.0 and sim.state.foes[ids[5]].hp == 190.0, "impossible strikes are cut down or refused")
	sim = setup()
	var f := Fighter.new(1, {})
	f.pos = Vector2(50, 50)
	sim.state.fighters[1] = f.to_net()
	var sp := sim.foes.spawn("spitter", Vector2(58, 50), 0)
	var parried := false
	for k in 900:
		sim.foes.step(DT)
		var press := false
		for s: Dictionary in sim.state.shots:
			press = press or (s.cid == 0 and Vector2(s.x, s.y).distance_to(f.pos) < 1.4)
		var o: Dictionary = sim.state.foes.get(sp, {"x": 60.0, "y": 50.0})
		for e: Dictionary in f.step(DT, {"aim": Vector2(o.x, o.y), "guard_hit": press, "guard": press}, sim.state.foes, none, sim.state.zones, sim.state.shots):
			if e.kind == "parry" and e.has("shot"):
				parried = true
			sim.foes.from_fighter(1, e)
		sim.state.fighters[1] = f.to_net()
		if not sim.state.foes.has(sp):
			break
	ok(parried and sim.log.get("foe_dead", 0) == 1, "spit parried back kills the spitter %s" % [sim.log])

## A guest only gets the host's state 15 times a second: a parry must still work, and no hit may be lost or doubled
func sparse() -> void:
	var got := {"parry": 0, "hurt": 0}
	for trial in 60:
		var f := Fighter.new(1, {})
		var real := {"kind": "warden", "x": 2.0, "y": 0.0, "dir": PI, "hp": 100.0, "cid": 0, "act": "attack", "act_t": -0.3, "slow": 0.0, "atk": Attacks.make("sweep", Vector2(2, 0), PI, 1)}
		var seen := real.duplicate(true)
		seen.act = "idle"
		var next := trial / 15.0 / 60.0
		for k in 120:
			real.act_t += 1.0 / 60
			next -= 1.0 / 60
			if next <= 0.0:
				next += 1.0 / 15
				seen = real.duplicate(true)
				if real.act_t < 0.0 or real.act_t > 2.0:
					seen.act = "idle"
			var press: bool = trial % 2 == 0 and absf(real.act_t - (0.82 - 0.08)) < 0.0084
			for e: Dictionary in f.step(1.0 / 60, {"aim": Vector2(2, 0), "guard_hit": press, "guard": press}, {1: seen}, Callable()):
				if e.kind != "fx":
					got[e.kind] += 1
	ok(got == {"parry": 30, "hurt": 30}, "15 updates a second: %s of 30 and 30" % [got])

## Stands in front of one creature and reads incoming(). parry: press guard the moment left <= parry_window() and nothing else.
## Otherwise it just takes the hits, and we compare them with what the cue said. guest: 15 updates a second, 60 to 130 ms late
func stand(kind: String, hz: float, guest: bool, parry: bool, seconds: float, seed: int, slow := false) -> Dictionary:
	var sim := setup()
	sim.foes.rng.seed = seed
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var f := Fighter.new(1, {"weapon": "sabre", "armor": "vest"})
	f.pos = Vector2(88, 72)
	sim.state.fighters[1] = f.to_net()
	var fid := sim.foes.spawn(kind, f.pos + Vector2.from_angle(rng.randf() * TAU) * 5.0, 0)
	var foe: Dictionary = sim.state.foes[fid]
	foe.phase = 3
	foe.home = f.pos
	var dt := 1.0 / hz
	var acc := 0.0
	var seen := {"foes": sim.state.foes, "shots": sim.state.shots}
	var mail := []                    # snapshots on their way to a guest
	var snap := 0.0
	var move_at := 3.0
	var out := {"parry": 0, "bad": [], "hits": 0, "wrong_sure": 0, "wrong_not": 0, "off": 0.0, "calls": 0, "shoved": 0, "busy": 0, "names": {}}
	var said := {}                    # attack -> last cue about it
	var pressed := {}
	var shoved := 9.0
	var landed := {}
	var now := 0.0
	var none := Callable()
	while now < seconds:
		now += dt
		shoved += dt
		f.hp = f.max_hp
		f.stamina = f.max_stamina
		if foe.hp > 0:
			foe.hp = foe.max
			foe.phase = 3
			if slow:
				# frost that lands in the last moment before a blow delays it, so it only starts between attacks here
				foe.slow = 1.0 if fmod(now, 3.0) < 1.5 and (foe.slow > 0.0 or foe.act != "attack") else foe.slow
		if now > move_at and foe.act in ["idle", "walk"]:
			# put it somewhere else, so it uses its long attacks too
			move_at = now + 2.5
			var p: Vector2 = f.pos + Vector2.from_angle(rng.randf() * TAU) * (Attacks.radius_of(foe) + [1.0, 7.0, 1.2, 10.0, 4.0, 13.0][int(now / 2.5) % 6])
			foe.x = p.x
			foe.y = p.y
			if sim.foes._ai.has(fid):
				sim.foes._ai[fid].gap = 0.0
		if guest:
			for m: Array in mail.duplicate():
				if m[0] <= now:
					seen = m[1]
					mail.erase(m)
		var c := f.incoming()
		var input := {"aim": Vector2(foe.x, foe.y)}
		if not c.is_empty():
			out.calls += 1
			input.aim = c.at
			var key := "s%d" % c.shot
			if c.shot == 0:
				var o: Dictionary = seen.foes.get(c.fid, {})
				key = "a%d" % o.atk.seq if not o.is_empty() and not o.atk.is_empty() and o.atk.dmg > 0 else ""
			if key != "":
				said[key] = {"t": now + c.left - dt, "left": c.left, "sure": c.sure, "red": c.red, "name": seen.foes.get(c.fid, {}).get("atk", {}).get("name", "shot") if c.shot == 0 else "shot"}
			if parry and c.red and c.left < 0.1:
				f.iframes = 0.15
			elif parry and c.sure and not c.red and c.left <= f.parry_window() and not pressed.has(key):
				pressed[key] = true
				input.guard_hit = true
				input.guard = true
			elif parry and f.act == "guard" and c.left < 0.3:
				input.guard = true
		var stunned := f.act == "hurt"
		var happened := f.step(dt, input, seen.foes, none, [], seen.shots)
		if f._shove != Vector2.ZERO:
			shoved = 0.0
		for e: Dictionary in happened:
			if e.kind == "parry":
				out.parry += 1
				out.names["shot " + str(seen.foes[e.fid].kind) if e.has("shot") and seen.foes.has(e.fid) else seen.foes.get(e.fid, {}).get("atk", {}).get("name", "")] = true
			elif e.kind == "hurt":
				var key: String = "s%d" % e.shot if e.has("shot") else "a%d" % e.seq
				landed[key] = true
				out.hits += 1
				if parry and shoved < 0.3:
					out.shoved += 1       # another body pushed us away from the blow, or into it
				elif parry and (stunned or not said.has(key) and f.guard_t <= Fighter.PARRY or said.get(key, {}).get("red", false)):
					out.busy += 1         # two at once: a red one, still reeling from it, or guarding the other side
				elif parry and not said.get(key, {}).get("sure", true):
					out.wrong_not += 1    # right on the edge of its arc
				elif parry:
					out.bad.append("%s left %.3f sure %s guard %.3f act %s" % [said.get(key, {}).get("name", "no cue " + str(e)), said.get(key, {}).get("left", -1.0), said.get(key, {}).get("sure", "?"), f.guard_t, f.act])
				elif not said.has(key) or (not said[key].sure and said[key].left < 0.3):
					out.wrong_not += 1
					out.bad.append("hit without a sure cue: %s %s" % [key, said.get(key, {})])
				elif said[key].left < 0.1:
					out.off = maxf(out.off, absf(said[key].t - now))
				f.iframes = 0.0
				f._go("idle")
		if not parry:
			for key: String in said.keys():
				# well past the moment it promised, and nothing came
				if now > said[key].t + 0.35:
					if said[key].sure and said[key].left < 0.25 and not landed.has(key):
						out.wrong_sure += 1
						out.bad.append("sure but nothing came: %s %s" % [key, said[key]])
					said.erase(key)
		sim.state.fighters[1] = f.to_net()
		acc += dt
		while acc >= DT:
			acc -= DT
			sim.foes.step(DT)
		snap += dt
		if guest and snap >= 1.0 / 15:
			snap = 0.0
			mail.append([now + rng.randf_range(0.06, 0.13), {"foes": sim.state.foes.duplicate(true), "shots": sim.state.shots.duplicate(true)}])
	return out

func cues() -> void:
	var names := {}
	for guest: bool in [false, true]:
		for hz: float in [60.0, 144.0]:
			var total := 0
			var missed := 0
			var shoved := 0
			var busy := 0
			var hits := 0
			var sure := 0
			var unsure := 0
			var off := 0.0
			var line := ""
			for kind: String in Attacks.FOES:
				if kind == "guard":
					continue
				var long := 150.0 if Attacks.FOES[kind].get("boss", false) else 60.0
				for slow: bool in [false, true]:
					var a := stand(kind, hz, guest, true, long, 3 if slow else 4, slow)
					var b := stand(kind, hz, guest, false, long, 5 if slow else 6, slow)
					total += a.parry
					names.merge(a.names)
					missed += a.bad.size()
					shoved += a.shoved
					busy += a.busy
					unsure += a.wrong_not
					hits += b.hits
					sure += b.wrong_sure
					unsure += b.wrong_not
					off = maxf(off, b.off)
					for w: String in a.bad.slice(0, 3) + b.bad.slice(0, 3):
						print("     %s%s: %s" % [kind, " slowed" if slow else "", w])
				line += kind + " "
			print("cues at %d Hz%s: %d parried on cue, %d got through, %d more while shoved by another body, %d with two landing at once. Taking the hits: %d, sure but no hit %d, hit but not sure %d, timing off by %.0f ms at most" % [hz, " as a guest" if guest else "", total, missed, shoved, busy, hits, sure, unsure, off * 1000])
			ok(missed == 0 and total > 100, "guard at left <= parry_window() always parries")
			ok(sure + unsure <= hits / 100, "\"sure\" is right at least 99 times in 100")

	var want := []
	for kind: String in Attacks.FOES:
		for m: String in Attacks.FOES[kind].moves if kind != "guard" else []:
			while m != "":
				var v: Dictionary = Attacks.MOVES[m]
				if v.has("shots"):
					want.append("shot " + kind)
				elif v.dmg > 0 and not v.get("red", false):
					want.append(m)
				m = v.get("next", v.get("next2", v.get("next3", "")))
	var left := want.filter(func(n: String) -> bool: return not names.has(n))
	ok(left.is_empty(), "every parryable attack was parried at least once (%d kinds), not seen: %s" % [names.size(), left])

## Runs out of the arena, then stays away
func leash() -> void:
	var sim := setup()
	var id := sim.foes.wake_boss()
	var b: Dictionary = sim.state.foes[id]
	sim.state.fighters[1] = {"x": 98.0, "y": 72.0, "dir": 0.0, "hp": 100.0, "down": false, "weapon": "pipe"}
	var far := 0.0
	for k in 1800:
		sim.state.fighters[1].x = minf(98.0 + k * DT * 4.0, 150.0)
		if k == 60:
			sim.foes.hurt(id, 500.0, 1)
		sim.foes.step(DT)
		far = maxf(far, Vector2(b.x, b.y).distance_to(b.home))
	ok(far < 45.0 and Vector2(b.x, b.y).distance_to(b.home) < 2.0 and b.hp == b.max, "leash: went %.0f m out, came home and healed" % far)

func soak() -> void:
	leash()
	# raiders walk round a wall and wreck a base with nobody there
	var sim := setup()
	for y in range(8, 30):
		sim.world.rocks[Vector2i(24, y)] = true
	for x in range(18, 25):
		sim.world.rocks[Vector2i(x, 8)] = true
		sim.world.rocks[Vector2i(x, 29)] = true
	sim.foes = Foes.new(sim)
	sim.state.builds = {1: {"kind": "farm", "x": 34, "y": 20, "cid": 1, "hp": 300.0}, 2: {"kind": "field", "x": 36, "y": 20, "cid": 1, "hp": 80.0}, 3: {"kind": "drill", "x": 34, "y": 24, "cid": 1, "hp": 260.0}}
	for k in ["crawler", "crawler", "brute", "spitter"]:
		sim.foes.spawn(k, Vector2(40 + randf() * 4, 36 + randf() * 4), 1)
	var t := 0.0
	while t < 120.0 and not sim.state.builds.is_empty():
		sim.foes.step(DT)
		t += DT
	ok(sim.state.builds.is_empty(), "raid gets out of a walled pocket and wrecks the base in %.0f s" % t)
	# guards against raiders
	sim = setup()
	for k in 2:
		sim.foes.spawn("guard", Vector2(60 + k, 60), 1)
	for k in 3:
		sim.foes.spawn("crawler", Vector2(68, 58 + k), 1)
	for k in 1800:
		sim.foes.step(DT)
	print("two guards against three crawlers: %s left %s" % [sim.log, sim.state.foes.values().map(func(q: Dictionary) -> String: return q.kind)])
	# 40 foes, five minutes, two fighters who keep coming back
	sim = setup()
	for k in 60:
		sim.world.rocks[Vector2i(randi() % 96, randi() % 72)] = true
	sim.foes = Foes.new(sim)
	for k in 60:
		sim.state.builds[k + 1] = {"kind": ["farm", "drill", "field", "tower"][k % 4], "x": 20 + (k % 10) * 4, "y": 20 + k / 10 * 4, "cid": 1 + k % 2, "hp": 300.0}
	var bots := [bot("good", 0.05, 0.1), bot("good", 0.05, 0.1)]
	for k in 2:
		bots[k].f = Fighter.new(k + 1, {})
		bots[k].f.pos = Vector2(80, 70 + k * 4)
		sim.state.fighters[k + 1] = bots[k].f.to_net()
	var used := 0
	var worst := 0
	var most := 0
	var at_once := 0
	var block := func(p: Vector2) -> bool: return sim.foes.blocked(p)
	var ticks := 9000
	for k in ticks:
		while sim.state.foes.size() < 40:
			sim.foes.spawn(["crawler", "crawler", "spitter", "brute", "guard"][randi() % 5], Vector2(randf_range(30, 130), randf_range(30, 110)), 1 + randi() % 2)
		if k % 3000 == 1500:
			sim.foes.wake_boss()
		var us := Time.get_ticks_usec()
		sim.foes.step(DT)
		us = Time.get_ticks_usec() - us
		used += us
		worst = maxi(worst, us)
		for key: String in sim.foes._tokens:
			if key.begins_with("fighter"):
				most = maxi(most, sim.foes._tokens[key])
		for b: Bot in bots:
			if b.f.down and b.f.act_t < 0.01 + DT:
				b.f.act_t = 0.0
				b.f.respawn(Vector2(80, 70))
				b.f.refill(1.0)
			for e: Dictionary in b.f.step(DT, b.input(sim.state, DT), sim.state.foes, block, sim.state.zones, sim.state.shots):
				sim.foes.from_fighter(b.f.cid, e)
			sim.state.fighters[b.f.cid] = b.f.to_net()
	print("40 foes: mean %.3f ms, worst %.2f ms, most attackers on one fighter %d, %s, builds left %d" % [used / 1000.0 / ticks, worst / 1000.0, most, sim.log, sim.state.builds.size()])
	ok(used / 1000.0 / ticks < 2.0, "step cost")
	for f: Dictionary in sim.state.foes.values():
		if is_nan(f.x) or f.x < 0 or f.x > 192 or f.y < 0 or f.y > 144:
			ok(false, "creature off the map")


# ---- version 2 ----

const COMPANY := {"weapon": "sabre", "armor": "suit", "gun": "", "ceo": "", "skills": {}, "spells": ["bolt", "frost", "chain", "heal"], "known_spells": ["bolt", "frost", "chain", "heal"]}

## A fighter at (50,50) facing right, its company and a host. gear changes the company
func ring(gear := {}, ammo := 100) -> Dictionary:
	var sim := setup()
	var c := COMPANY.duplicate(true)
	c.merge(gear, true)
	c.stock = {"ammo": ammo}
	sim.state.companies[1] = c
	var f := Fighter.new(1, c)
	f.pos = Vector2(50, 50)
	sim.state.fighters[1] = f.to_net()
	return {"sim": sim, "f": f, "c": c, "t": 0.0, "fx": [], "ev": [], "log": []}

## One 60 Hz step of the fighter, with the host at 30
func tick(g: Dictionary, input := {}) -> void:
	var sim: FakeSim = g.sim
	var f: Fighter = g.f
	if not input.has("aim"):
		input.aim = f.pos + Vector2(6, 0)
	if not input.has("ammo"):
		input.ammo = g.c.stock.ammo
	for e: Dictionary in f.step(1.0 / 60, input, sim.state.foes, g.get("blocked", Callable()), sim.state.zones, sim.state.shots):
		if e.kind == "fx":
			g.fx.append(e.what)
			g.last = e
		else:
			g.ev.append(e)
			if not g.get("deaf", false):
				sim.foes.from_fighter(1, e)
	sim.state.fighters[1] = f.to_net()
	g.t += 1.0 / 60
	if roundi(g.t * 60) % 2 == 0:
		sim.foes.step(DT)

## A creature that just stands there
func dummy(g: Dictionary, kind: String, at: Vector2, dir := PI) -> Dictionary:
	var id: int = g.sim.foes.spawn(kind, at, 0)
	var d: Dictionary = g.sim.state.foes[id]
	d.act = "roar"
	d.act_t = -999.0
	d.dir = dir
	return d

func weapons() -> void:
	var same := true
	for id: String in ["pipe", "sabre", "hammer", "edge"]:
		for a: String in ["swing1", "swing2", "swing3"]:
			var s := Fighter.swing_of(a, id)
			var k: Dictionary = Fighter.SWINGS[a]
			var v: float = Gear.WEAPONS[id].speed
			same = same and is_equal_approx(s.w, k.w / v) and is_equal_approx(s.end, k.end / v) and is_equal_approx(s.half, k.half) and s.reach == Gear.WEAPONS[id].reach and s.dmg == k.dmg
	ok(same and [Gear.WEAPONS.pipe.dmg, Gear.WEAPONS.sabre.dmg, Gear.WEAPONS.hammer.dmg, Gear.WEAPONS.edge.dmg] == [16, 24, 44, 41], "the old four swing as they did")
	for id: String in Gear.WEAPONS:
		# holding the button on a big target: which act, how many cuts
		var g := ring({"weapon": id})
		g.deaf = true
		var d := dummy(g, "brute", Vector2(52, 50))
		var acts := {}
		for k in 90:
			tick(g, {"heavy": k < 75, "heavy_hit": k == 0})
			acts[g.f.act] = true
		# 6.3: one attack of its own (test/own.gd looks at what each does)
		var cuts: int = g.ev.filter(func(e: Dictionary) -> bool: return e.kind == "own" and e.what == "heavy" and not e.has("step")).size()
		# damage a second from three combos in a row
		g = ring({"weapon": id})
		g.deaf = true
		dummy(g, "brute", Vector2(51.8, 50))
		for k in 600:
			g.f.stamina = 100.0
			tick(g, {"attack_hit": k % 6 == 0})
		var dps := 0.0
		for e: Dictionary in g.ev:
			dps += e.dmg / 10.0 if e.kind == "strike" else 0.0
		var sta := 0.0
		for a: String in ["swing1", "swing2", "swing3"]:
			sta += Fighter.swing_of(a, id).sta / Gear.WEAPONS[id].speed
		ok(acts.has("own") and cuts == 1, "%s: the heavy key gives its own attack, %d times, clicks %.0f damage a second, combo costs %.0f stamina, ult %.0f" % [id, cuts, dps, sta, Ult.whole(id)])
	# shapes
	for c: Array in [["spear", "swing1", Vector2(4.2, 0), true], ["sabre", "swing1", Vector2(4.2, 0), false], ["spear", "swing1", Vector2(2.0, 1.9), false], ["glaive", "spin", Vector2(-2.5, 0), true], ["hammer", "slam", Vector2(-2.5, 0), false], ["hammer", "slam", Vector2(2.6, 1.2), true]]:
		ok(Fighter.reaches(Fighter.swing_of(c[1], c[0]), Vector2.ZERO, 0.0, c[2], 0.5) == c[3], "%s %s at %s: %s" % [c[0], c[1], c[2], c[3]])
	ok(Fighter.is_heavy("saw") and Fighter.is_heavy("heavy") and not Fighter.is_heavy("swing3"), "is_heavy")
	# honing, skills, host clamp and bleed
	var g := ring({"weapon": "daggers", "forged": {"daggers": {"stun": 3, "drain": 3}}, "skills": {"blade": 2, "stamina": 2, "health": 1, "mana": 1, "roll": 3, "leech": 2}})
	ok(g.f.max_stamina == 124.0 and g.f.max_hp == 112.0 and g.f.max_mana == 112.0, "skills raise stamina, health and mana")
	var d := dummy(g, "warden", Vector2(52.4, 50))
	d.act = "stagger"
	d.stag = 0.05
	g.f.hp = 50.0
	for k in 12:
		d.act = "idle"
		d.act_t = 0.0
		tick(g, {"attack_hit": k == 0})
	var took: float = d.max - d.hp
	ok(absf(took - Gear.WEAPONS.daggers.dmg * 1.3 * 1.14) < 0.2 and g.f.hp > 50.5, "forged and skilled hit: %.1f, leech to %.1f" % [took, g.f.hp])
	ok(d.get("bleed", 0.0) > 3.0, "bleeding %.1f" % d.get("bleed", 0.0))
	d.act = "held"
	g.sim.foes.ults[9] = {"fid": 1, "t": 99.0, "idle": 0.0}
	g.sim.state.fighters[9] = {"x": 0.0, "y": 0.0, "act": "ult", "down": false}
	d.bleed = 40.0
	var before: float = d.hp
	for k in 150:
		tick(g)
	ok(before - d.hp > 14.0 and before - d.hp < 23.0, "bleeds twice in 2.5 s for %.1f" % (before - d.hp))
	g = ring()
	d = dummy(g, "brute", Vector2(52, 50))
	d.act = "idle"
	g.sim.foes.from_fighter(1, {"kind": "strike", "fid": 1, "dmg": 9e9, "posture": 9e9, "heavy": true})
	for k in 30:
		g.sim.foes.from_fighter(1, {"kind": "strike", "fid": 1, "dmg": 9e9, "posture": 0, "heavy": true})
	ok(d.hp > 190.0 - 24 * 2.4 * 4.3 and d.hp < 190.0, "a cheater's 31 strikes in one moment took %.0f" % (190.0 - d.hp))
	# riposte
	g = ring({"skills": {"riposte": 3}})
	g.deaf = true
	dummy(g, "brute", Vector2(52, 50))
	g.f._riposte = 2.0
	for k in 60:
		tick(g, {"attack_hit": k == 0 or k == 30})
	var hits: Array = g.ev.filter(func(e: Dictionary) -> bool: return e.kind == "strike")
	ok(hits.size() == 2 and is_equal_approx(hits[0].dmg, 24 * 1.6) and is_equal_approx(hits[1].dmg, 24.0), "riposte: next hit %.1f, then %.1f" % [hits[0].dmg, hits[1].dmg])

func guns() -> void:
	for id: String in Gear.GUNS:
		var g := ring({"gun": id})
		var d: Dictionary = Gear.GUNS[id]
		var foe := dummy(g, "brute", Vector2(55.5, 50))
		foe.act = "stagger"
		foe.stag = 999.0
		foe.hp = 1e6
		foe.max = 1e6
		var kinds := {}
		var first := 0.0
		for k in 1800:
			tick(g, {"shoot": true, "shoot_hit": k == 0})
			for s: Dictionary in g.sim.state.shots:
				kinds[s.kind] = true
			if k == 60:
				first = foe.max - foe.hp
		var shot: int = g.ev.filter(func(e: Dictionary) -> bool: return e.kind == "shoot").size()
		var loads: int = g.ev.filter(func(e: Dictionary) -> bool: return e.kind == "reload").size()
		ok(loads > 1 and (d.get("magic", false) or shot + g.f.mag == d.mag + (100 - g.c.stock.ammo)) and (d.get("magic", false) or g.sim.log.get("shot", 0) == shot and kinds.has(Attacks.gun_shot(id))) and foe.hp < foe.max, "%s: %d shots in 30 s, %d reloads, ammo %d, %s, %.0f damage a second to something staggered" % [id, shot, loads, g.c.stock.ammo, kinds.keys(), (foe.max - foe.hp) / 30.0])
		ok(g.sim.foes.mags[1].n == g.f.mag, "%s: host and fighter agree on the magazine" % id)
	# no gun, no ammo, old callers
	var g := ring()
	for k in 30:
		tick(g, {"shoot": true, "shoot_hit": true, "reload_hit": true})
	ok(g.ev.is_empty() and g.f.act == "idle", "no gun: nothing happens")
	g = ring({"gun": "rail"}, 0)
	for k in 300:
		tick(g, {"shoot": true, "shoot_hit": k % 30 == 0})
	ok(g.ev.size() == 1 and "dry" in g.fx and g.f.mag == 0 and g.f.reload_left == 0.0, "no ammo: one shot, then dry")
	# reload interrupted by an attack, and by a hit; goes on through a roll
	for c: Array in [["attack_hit", false], ["roll_hit", true], ["", true]]:
		g = ring({"gun": "pistol"})
		g.f.mag = 2
		for k in 120:
			var i := {"reload_hit": k == 0}
			if k == 20 and c[0] != "":
				i[c[0]] = true
			tick(g, i)
		ok((g.f.mag == 8) == c[1], "reload with %s: magazine %d" % [c[0], g.f.mag])
	g = ring({"gun": "pistol"})
	g.f.mag = 2
	tick(g, {"reload_hit": true})
	g.f._incoming(g.f.pos + Vector2(1, 0), {"dmg": 10, "posture": 5, "red": false}, 0, {}, [])
	ok(g.f.reload_left == 0.0 and g.f.act == "hurt", "a hit stops the reload")
	# host checks
	g = ring({"gun": "pistol"})
	for k in 20:
		g.sim.foes.from_fighter(1, {"kind": "shoot", "gun": "pistol", "at": Vector2(50, 50), "dir": 0.0})
	ok(g.sim.state.shots.size() <= 2, "twenty shots at once: %d go off" % g.sim.state.shots.size())
	g.sim.state.shots.clear()
	g.sim.foes.from_fighter(1, {"kind": "shoot", "gun": "cannon", "at": Vector2(50, 50), "dir": 0.0})
	ok(g.sim.state.shots.is_empty(), "a gun they don't hold does nothing")
	for k in 60:
		g.sim.foes.step(DT)
	g.sim.foes.from_fighter(1, {"kind": "shoot", "gun": "pistol", "at": Vector2(90, 90), "dir": 0.0})
	ok(g.sim.state.shots.size() == 1 and g.sim.state.shots[0].x < 52.0, "a shot from far away starts at the fighter instead")
	# pierce and blast, skills
	for c: Array in [["pistol", {}, 1], ["pistol", {"pierce": 2}, 3], ["rail", {}, 4], ["cannon", {}, 2]]:
		g = ring({"gun": c[0], "skills": c[1]})
		var row := []
		for k in 4:
			row.append(dummy(g, "brute", Vector2(53 + k * 2.4, 50)))
			row[k].act = "held"
			g.sim.foes.ults[10 + k] = {"fid": k + 1, "t": 99.0, "idle": 0.0}
			g.sim.state.fighters[10 + k] = {"x": 0.0, "y": 0.0, "act": "ult", "down": false}
		for k in 40:
			tick(g, {"shoot_hit": k == 0})
		var hurt := row.filter(func(q: Dictionary) -> bool: return q.hp < q.max).size()
		ok(hurt == c[2], "%s %s: %d of 4 in a row hit" % [c[0], c[1], hurt])
	g = ring({"gun": "rail", "skills": {"blast": 1, "aim": 5, "mag": 2}})
	ok(g.f.mag_max == 3, "bigger magazines: rail holds %d" % g.f.mag_max)
	for k in 3:
		dummy(g, "crawler", Vector2(54, 48.4 + k * 1.6)).act = "idle"
	tick(g, {"shoot_hit": true})
	for k in 8:
		tick(g)
	ok(g.sim.log.get("boom", 0) >= 1, "explosive exit: %s" % [g.sim.log])

func spells() -> void:
	var g := ring({"spells": ["lance", "spikes", "void", "meteor"]})
	for n in 4:
		g = ring({"spells": ["lance", "spikes", "void", "meteor"]})
		var foes := []
		for k in 3:
			foes.append(dummy(g, "crawler", Vector2(54 + k * 1.8, 50)))
			foes[k].hp = 900.0
			foes[k].max = 900.0
			foes[k].act = "idle"
		var zones := {}
		for k in 260:
			tick(g, {"spell": n + 1 if k == 0 else 0, "aim": Vector2(56, 50)})
			if n == 0 and k < 40:
				for j in 3:
					foes[j].x = 54 + j * 1.8
					foes[j].y = 50.0
			g.f.iframes = 1.0
			for z: Dictionary in g.sim.state.zones:
				zones[z.kind] = true
		var lost := foes.map(func(q: Dictionary) -> int: return roundi(q.max - q.hp))
		ok(lost.min() > 15 and g.f.mana < 100.0, "%s: damage %s, zones %s, posture and slow work: %s" % [g.c.spells[n], lost, zones.keys(), g.sim.log])
	# only spells the company knows
	g = ring()
	g.sim.foes.from_fighter(1, {"kind": "cast", "spell": "meteor", "at": Vector2(50, 50), "dir": 0.0, "to": Vector2(55, 50)})
	ok(g.sim.state.zones.is_empty(), "a spell they never learned does nothing")
	g = ring({"spells": ["meteor"]})
	g.sim.foes.from_fighter(1, {"kind": "cast", "spell": "meteor", "at": Vector2(50, 50), "dir": 0.0, "to": Vector2(90, 50)})
	ok(g.sim.state.zones.size() == 1 and absf(g.sim.state.zones[0].x - 64.0) < 0.1, "a meteor lands 14 m away at most")
	for k in 40:
		g.sim.foes.step(DT)
		g.sim.foes.from_fighter(1, {"kind": "cast", "spell": "meteor", "at": Vector2(50, 50), "dir": 0.0})
	ok(g.sim.state.zones.size() <= 2, "mana limits a cheater to %d more" % g.sim.state.zones.size())
	# blink
	for c: Array in [[func(_p: Vector2) -> bool: return false, 55.0], [func(p: Vector2) -> bool: return p.x > 52.0 and p.x < 54.0, 55.0], [func(p: Vector2) -> bool: return p.x > 53.0, 52.5], [func(p: Vector2) -> bool: return p.x > 50.4, 50.0]]:
		g = ring({"spells": ["blink", "ward"]})
		g.blocked = c[0]
		for k in 20:
			tick(g, {"spell": 1 if k == 0 else 0, "move": Vector2.ZERO})
		ok(absf(g.f.pos.x - c[1]) < 0.3 and (g.f.mana > 99.0 if c[1] == 50.0 else g.f.mana < 80.0), "blink lands at %.1f" % g.f.pos.x)
	# ward
	g = ring({"spells": ["blink", "ward"]})
	for k in 40:
		tick(g, {"spell": 2 if k == 0 else 0})
	ok(g.f.shield == 40.0, "ward is up")
	g.f._incoming(g.f.pos + Vector2(1, 0), {"dmg": 30, "posture": 5, "red": true}, 0, {}, [])
	ok(g.f.hp == 100.0 and g.f.shield == 10.0 and g.f.act != "hurt", "ward soaks 30")
	g.f._incoming(g.f.pos + Vector2(1, 0), {"dmg": 30, "posture": 5, "red": true}, 0, {}, [])
	ok(g.f.hp == 80.0 and g.f.shield == 0.0 and g.f.act == "hurt", "the rest gets through")
	g = ring({"skills": {"mend": 2, "flow": 3, "thrift": 3}})
	g.f.hp = 10.0
	g.f.mana = 40.0
	for k in 60:
		tick(g, {"flask_hit": k == 0})
	ok(absf(g.f.hp - 68.5) < 0.1 and absf(g.f.mana - 40.0 - Fighter.MANA_TIME - 0.9) < 0.1, "better flasks and mana: %.1f hp, %.1f mana" % [g.f.hp, g.f.mana])

## Guard pressed at different moments around one blow: which words come back
func timing() -> void:
	var line := ""
	for lead: int in [600, 380, 250, 180, 140, 100, 60, 40, 10, -40, -150, -240, -300]:
		var f := Fighter.new(1, {})
		var foe := {"kind": "warden", "x": 2.0, "y": 0.0, "dir": PI, "hp": 100.0, "cid": 0, "act": "attack", "act_t": 0.0, "slow": 0.0, "atk": Attacks.make("sweep", Vector2(2, 0), PI, 1)}
		var got := []
		var by := 0.0
		var press: float = foe.atk.windup - lead / 1000.0
		for k in 300:
			foe.act_t += 0.005
			var hit: bool = foe.act_t >= press and foe.act_t < press + 0.005
			for e: Dictionary in f.step(0.005, {"aim": Vector2(2, 0), "guard_hit": hit, "guard": foe.act_t >= press}, {1: foe}, Callable()):
				if e.kind == "fx" and e.what in ["perfect", "early", "late", "clash"]:
					got.append(e.what)
					by = e.get("by", by)
		line += "%d:%s%s  " % [lead, "+".join(got), " %.2f" % by if by > 0.0 else ""]
		var want: Array = ["early"] if lead > 160 and lead < 405 else (["clash"] if lead > 53 and lead <= 160 else (["clash", "perfect"] if lead >= 0 and lead <= 53 else (["late"] if lead < 0 and lead > -250 else [])))
		ok(got == want, "press %d ms before the blow: %s" % [lead, got])
	print("     " + line)

func ultimate() -> void:
	for id: String in Gear.WEAPONS:
		var a := Ult.make(id, 5, 1)
		var good := a == Ult.make(id, 5, 1) and a != Ult.make(id, 6, 1)
		var close := 9.0
		for k in a.notes.size():
			good = good and a.notes[k].p.length() <= 1.0 and a.notes[k].n == k + 1 and a.notes[k].got == -1
			if k > 0:
				close = minf(close, a.notes[k].at - a.notes[k - 1].at)
		ok(good and a.notes.size() >= 7 and a.notes.size() <= 14 and a.dur >= 4.0 and a.dur <= 6.05 and a.notes[0].at >= a.lead and close >= 0.25, "%s: %d notes in %.1f s, closest %.2f s, flawless %.0f damage" % [id, a.notes.size(), a.dur, close, Ult.whole(id) * (Ult.NOTES_PART + (1.0 - Ult.NOTES_PART) * Ult.FLAWLESS)])
	# off: how late each tap is. "mash" taps the right place all the time. guest: everything reaches the other side 100 ms late
	var worth := {}
	for how: String in ["perfect", "good", "miss", "mash", "wrong place", "guest"]:
		var g := ring()
		var foe := dummy(g, "warden", Vector2(56, 50))
		foe.act = "idle"
		var mob := []
		for k in 5:
			mob.append(g.sim.foes.spawn("crawler", Vector2(47, 47 + k), 0))
		g.f.ult = 100.0
		g.deaf = how == "guest"
		var mail := []
		var world := []
		var real: Dictionary = g.sim.state.foes
		var hurt := false
		var free := 0
		var near := 99.0
		for k in 420:
			var i := {"ult_hit": k == 5, "lock": 1}
			if not g.f.stage.is_empty():
				for note: Dictionary in g.f.stage.notes:
					if note.got == -1:
						var due: float = note.at + {"good": 0.11, "miss": 9.0}.get(how, 0.0)
						if how == "mash" or g.f.stage.t >= due:
							i.tap = note.p + (Vector2(0.4, 0) if how == "wrong place" else Vector2(0.1, 0.1))
						break
			var hp: float = g.f.hp
			if how == "guest":
				world.append(real.duplicate(true))
				var n: int = g.ev.size()
				# the guest's own copy of the world is 6 steps old, and so is its mail when the host gets it
				for e: Dictionary in g.f.step(1.0 / 60, i.merged({"aim": Vector2(56, 50)}), world[maxi(0, world.size() - 7)], Callable()):
					if e.kind != "fx":
						mail.append([k + 6, e])
				while not mail.is_empty() and mail[0][0] <= k:
					g.sim.foes.from_fighter(1, mail.pop_front()[1])
				g.sim.state.fighters[1] = g.f.to_net()
				if k % 2 == 0:
					g.sim.foes.step(DT)
			else:
				tick(g, i)
			if g.f.act == "ult":
				hurt = hurt or g.f.hp < hp
				if g.f.stage.t > 1.5 and not g.f.stage.done:
					for id: int in mob:
						if real.has(id):
							near = minf(near, g.f.pos.distance_to(Vector2(real[id].x, real[id].y)))
							free += 1 if real[id].act == "attack" else 0
			if k == 200:
				ok(foe.act == "held" and g.f.act == "ult", "%s: held in place while the ultimate runs" % how)
		worth[how] = foe.max - foe.hp
		ok(g.f.act != "ult" and g.f.stage.is_empty() and foe.act != "held" and g.sim.foes.ults.is_empty() and not hurt, "%s: %.0f damage, over after it, never hurt, others attacked %d times and stayed %.1f m off" % [how, worth[how], free, near])
	var want: float = Ult.whole("sabre") * (Ult.NOTES_PART + (1.0 - Ult.NOTES_PART) * Ult.FLAWLESS)
	ok(absf(worth.perfect - want) < 1.0 and absf(worth.guest - want) < 1.0, "a flawless one deals %.0f, as host and as guest" % want)
	ok(worth.good < want * 0.6 and worth.good > want * 0.3 and worth.mash == 0.0 and worth.miss == 0.0 and worth["wrong place"] == 0.0, "good beats are worth less, mashing and missing nothing")
	# phases and death
	var g := ring({"weapon": "edge", "forged": {"edge": {"knock": 3, "drain": 3, "reach": 3}}, "skills": {"finale": 3, "blade": 4}})
	var b := dummy(g, "warden", Vector2(54, 50))
	b.act = "idle"
	b.hp = b.max * 0.66
	_perform(g, 420)
	ok(b.phase == 2 and b.hp <= b.max * 0.65 and b.hp >= b.max * 0.549, "an ultimate stops 10%% into the next phase at most: %.1f%%, phase %d" % [b.hp / b.max * 100, b.phase])
	g = ring()
	b = dummy(g, "crawler", Vector2(54, 50))
	b.act = "idle"
	var long := _perform(g, 420)
	ok(g.f.act != "ult" and g.f.stage.is_empty() and g.sim.foes.ults.is_empty() and g.f.ult > 20.0 and g.f.iframes < 0.7, "the target died: over after %.1f s, %.0f of the charge kept" % [long, g.f.ult])
	g = ring()
	b = dummy(g, "brute", Vector2(54, 50))
	b.act = "idle"
	g.f.ult = 100.0
	for k in 100:
		tick(g, {"ult_hit": k == 0})
	g.sim.state.foes.erase(1)
	tick(g)
	tick(g)
	ok(g.f.act != "ult" and g.f.stage.is_empty(), "the target vanished: over")
	# the performer disconnects
	g = ring()
	b = dummy(g, "brute", Vector2(54, 50))
	b.act = "idle"
	g.f.ult = 100.0
	for k in 60:
		tick(g, {"ult_hit": k == 0})
	var held: bool = b.act == "held"
	g.sim.state.fighters.erase(1)
	for k in 10:
		g.sim.foes.step(DT)
	ok(held and b.act != "held", "a player who leaves lets go of the target")
	# cheats
	g = ring()
	b = dummy(g, "warden", Vector2(54, 50))
	b.act = "idle"
	for k in 30:
		g.sim.foes.from_fighter(1, {"kind": "ult", "what": "beat", "fid": 1, "grade": 2, "n": k})
	ok(b.hp == b.max, "beats without a start do nothing")
	g.sim.foes.from_fighter(1, {"kind": "ult", "what": "start", "fid": 1})
	for k in 30:
		g.sim.foes.from_fighter(1, {"kind": "ult", "what": "beat", "fid": 1, "grade": 2, "n": k})
	g.sim.foes.from_fighter(1, {"kind": "ult", "what": "finish", "fid": 1, "grade": 2, "n": 99})
	g.sim.foes.from_fighter(1, {"kind": "ult", "what": "start", "fid": 1})
	ok(b.max - b.hp < 30.0 and b.act != "held", "thirty beats at once and a second start: %.0f damage" % (b.max - b.hp))
	# filling it
	g = ring()
	for k in 3:
		g.f._go("guard")
		g.f.guard_t = 0.1 if k < 2 else 0.02
		g.f._incoming(g.f.pos + Vector2(1, 0), {"dmg": 1, "posture": 5, "red": false}, 0, {}, [])
	ok(is_equal_approx(g.f.ult, 17.5), "two parries and a perfect one fill it to %.1f" % g.f.ult)

## Plays it flawlessly. Returns how long it ran
func _perform(g: Dictionary, ticks: int) -> float:
	g.f.ult = 100.0
	var ran := 0.0
	for k in ticks:
		var i := {"ult_hit": k == 0}
		if not g.f.stage.is_empty():
			ran = g.f.stage.t
			for note: Dictionary in g.f.stage.notes:
				if note.got == -1:
					if g.f.stage.t >= note.at:
						i.tap = note.p
					break
		tick(g, i)
	return ran

func newcomers() -> void:
	for kind: String in ["bulwark", "stalker", "needler", "foreman"]:
		var d: Dictionary = Attacks.FOES[kind]
		var least := 9.0
		var after := 9.0
		var red := 0
		var queue: Array = d.moves.duplicate()
		var all := {}
		while not queue.is_empty():
			var m: String = queue.pop_back()
			if all.has(m):
				continue
			var v: Dictionary = Attacks.MOVES[m]
			all[m] = true
			red += 1 if v.get("red", false) else 0
			if m in d.moves:
				least = minf(least, v.windup)
			else:
				after = minf(after, v.windup)
			for k: String in ["next", "next2", "next3"]:
				if v.has(k):
					queue.append(v[k])
		ok(least >= 0.42 and after >= 0.38, "%s: %d attacks, %d red, shortest wind-up %.2f, follow-up %.2f" % [kind, all.size(), red, least, after])
	# the stone shield. Each hit on a fresh one: from the front, behind, heavy, staggered
	for c: Array in [["light, front", PI, false, 0.1], ["light, behind", 0.0, false, 1.0], ["heavy, front", PI, true, 2.3]]:
		var g := ring()
		var b := dummy(g, "bulwark", Vector2(52, 50), c[1])
		b.act = "idle"
		g.sim.foes.from_fighter(1, {"kind": "strike", "fid": 1, "dmg": 24.0 * (2.3 if c[2] else 1.0), "posture": 12, "heavy": c[2]})
		ok(absf(b.max - b.hp - 24 * c[3]) < 0.1, "bulwark, %s: %.1f damage" % [c[0], b.max - b.hp])
	for c: Array in [[PI, 0.1], [0.0, 1.0]]:
		var g := ring({"gun": "pistol"})
		var b := dummy(g, "bulwark", Vector2(54, 50), c[0])
		g.sim.foes.from_fighter(1, {"kind": "shoot", "gun": "pistol", "at": Vector2(50, 50), "dir": 0.0})
		for k in 8:
			b.act = "idle"
			b.dir = c[0]
			g.sim.foes.step(DT)
		ok(absf(b.max - b.hp - Gear.GUNS.pistol.dmg * c[1]) < 0.2, "bulwark, bullet: %.1f damage" % (b.max - b.hp))
	# a needler's shot goes back: caught by the parry, thrown by the next attack
	var g := ring()
	g.sim.foes.spawn("needler", Vector2(60, 50), 0)
	var back := 0
	for k in 900:
		var c: Dictionary = g.f.incoming()
		var foe: Dictionary = g.sim.state.foes.get(1, {})
		if foe.is_empty():
			break
		var now: bool = not c.is_empty() and c.sure and c.left <= g.f.parry_window()
		tick(g, {"guard_hit": now and g.f.act != "guard", "guard": now, "aim": Vector2(foe.x, foe.y), "attack_hit": g.f.caught > 0 and not now})      # 5.6: a parried shot is caught, the next attack throws it
	back = g.ev.filter(func(e: Dictionary) -> bool: return e.kind == "parry" and e.has("shot")).size()
	ok(back >= 1 and g.sim.log.get("foe_dead", 0) == 1, "needler killed with its own needles after %d parries" % back)
	# bosses
	for kind: String in ["warden", "foreman", "nonsense"]:
		var sim := setup()
		var id := sim.foes.wake_boss(kind)
		ok(sim.state.boss == id and sim.state.boss_kind == ("foreman" if kind == "foreman" else "warden") and sim.state.foes[id].kind == sim.state.boss_kind, "wake %s" % kind)
	var sim := setup()
	var id := sim.foes.wake_boss("foreman")
	sim.state.fighters[1] = {"x": 98.0, "y": 72.0, "dir": 0.0, "hp": 100.0, "down": false, "weapon": "pipe"}
	var phases := []
	for k in 400:
		sim.foes.step(DT)
		if not sim.state.foes.has(id):
			break
		sim.foes.hurt(id, 400.0, 1)
		var p: int = sim.state.foes[id].phase
		if not p in phases:
			phases.append(p)
	ok(phases == [1, 2, 3] and sim.log.get("boss:dead", 0) == 1 and sim.state.boss == 0, "the foreman goes through all three phases and dies")
	sim = setup()
	print("     warden %s, foreman %s" % [Attacks.FOES.warden.moves.size(), Attacks.FOES.foreman.moves.size()])

func fences() -> void:
	# a short line across the way: they walk round it. A closed ring: they break in
	for c: Array in [["short line", 7, false], ["ring", 0, true]]:
		var sim := setup()
		var n := 1
		sim.state.builds[1] = {"kind": "farm", "x": 34, "y": 30, "cid": 1, "hp": 300.0}
		if c[2]:
			for x in range(31, 39):
				for y in range(27, 35):
					if x in [31, 38] or y in [27, 34]:
						n += 1
						sim.state.builds[n] = {"kind": "fence", "x": x, "y": y, "cid": 1, "hp": 150.0}
		else:
			for y in c[1]:
				n += 1
				sim.state.builds[n] = {"kind": "fence", "x": 40, "y": 27 + y, "cid": 1, "hp": 150.0}
		for k in 3:
			sim.foes.spawn(["crawler", "stalker", "bulwark"][k], Vector2(92, 60 + k), 1)
		var inside := false
		var most := 0
		var t := 0.0
		var fences_ := n - 1
		while t < 90.0 and sim.state.builds.has(1):
			t += DT
			sim.foes.step(DT)
			for id: int in sim.state.builds:
				if sim.state.builds[id].kind == "fence":
					most = maxi(most, sim.foes.touching(id).size())
			for f: Dictionary in sim.state.foes.values():
				inside = inside or sim.foes.solid_at(Vector2(f.x, f.y)) == Foes.FENCE
		var left := 0
		for q: Dictionary in sim.state.builds.values():
			left += 1 if q.kind == "fence" else 0
		if sim.state.builds.has(1):
			for id: int in sim.state.foes:
				var a: Dictionary = sim.foes._ai[id]
				print("     stuck: ", sim.state.foes[id].kind, " ", Vector2(sim.state.foes[id].x, sim.state.foes[id].y), " ", sim.state.foes[id].act, " ", a.what, a.id, " fence ", a.fence, " wall ", a.wall, " path ", a.pi, "/", a.path.size(), " ", a.path_left)
		ok(not sim.state.builds.has(1) and not inside and (left < fences_ if c[2] else left == fences_), "%s: farm wrecked after %.0f s, %d of %d fences left, nobody stood in one, up to %d touching" % [c[0], t, left, fences_, most])
	# a fighter behind a long line gets reached, the owner's guards walk through, shots pass over
	var sim := setup()
	for y in 60:
		sim.state.builds[y + 1] = {"kind": "fence", "x": 40, "y": 6 + y, "cid": 1, "hp": 150.0}
	sim.state.fighters[1] = {"x": 76.0, "y": 72.0, "dir": 0.0, "hp": 100.0, "down": false, "weapon": "pipe"}
	var crawler := sim.foes.spawn("crawler", Vector2(88, 72), 0)
	var t := 0.0
	while t < 40.0 and sim.state.foes[crawler].x > 79.0:
		t += DT
		sim.foes.step(DT)
	ok(sim.state.foes[crawler].x <= 79.0 and sim.state.builds.size() == 59, "a crawler bites through a long line to reach a fighter in %.0f s" % t)
	sim = setup()
	for y in 60:
		sim.state.builds[y + 1] = {"kind": "fence", "x": 40, "y": 6 + y, "cid": 1, "hp": 150.0}
	var mine := sim.foes.spawn("guard", Vector2(77, 72), 1)
	var other := sim.foes.spawn("guard", Vector2(77, 60), 2)
	sim.foes.spawn("spitter", Vector2(88, 72), 0)
	for k in 90:
		sim.foes.step(DT)
	ok(sim.state.foes[mine].x > 82.0, "the owner's guard walked through to %.0f" % sim.state.foes[mine].x)
	ok(sim.state.foes[other].x < 80.5, "another company's guard did not: %.0f" % sim.state.foes[other].x)
	sim = setup()
	sim.state.builds[1] = {"kind": "fence", "x": 40, "y": 36, "cid": 1, "hp": 150.0}
	sim.foes.step(DT)
	Arsenal.add_shot(sim.foes, "bolt", Vector2(78, 73), 0.0, 1, 0)
	for k in 12:
		sim.foes.step(DT)
	ok(sim.state.shots.size() == 1 and sim.state.shots[0].x > 82.0, "shots pass over")
	# a boss tramples them
	sim = setup()
	for y in 20:
		sim.state.builds[y + 1] = {"kind": "fence", "x": 46, "y": 26 + y, "cid": 1, "hp": 150.0}
	sim.state.fighters[1] = {"x": 84.0, "y": 72.0, "dir": 0.0, "hp": 100.0, "down": false, "weapon": "pipe"}
	sim.foes.wake_boss()
	var boss: Dictionary = sim.state.foes[sim.state.boss]
	for k in 600:
		sim.foes.step(DT)
	ok(sim.state.builds.size() < 20 and boss.x < 92.0, "the Warden broke through: %d of 20 fences left" % sim.state.builds.size())


# ---- version 3 ----

const LATE_SKILLS := {"stamina": 4, "health": 4, "blade": 3, "roll": 2, "riposte": 2, "aim": 3}

## Two abilities of this level on everything, as somebody has them who went to the blacksmith
func forged(n: int) -> Dictionary:
	var out := {}
	for id: String in Gear.WEAPONS.keys() + Gear.GUNS.keys():
		out[id] = {"bleed": n, "burn": n}
	return out

## A company with these items in hand
func with(weapon: String, traits: Array, gun := "", gun_traits: Array = []) -> Dictionary:
	return {"weapon": weapon, "gun": gun, "items": [{"id": 1, "base": weapon, "traits": traits, "tier": 3}, {"id": 2, "base": gun, "traits": gun_traits, "tier": 3}], "item": 1, "gun_item": 2 if gun != "" else 0}

## The gear a player has when they get to this boss
func kit(boss: String) -> Dictionary:
	match boss:
		"repo": return {"boss": boss, "armor": "suit"}
		"warden": return {"boss": boss, "armor": "vest"}
		"foreman": return {"boss": boss, "armor": "plate", "forged": forged(2), "skills": {"stamina": 3, "health": 3, "blade": 2, "roll": 1, "riposte": 1}}
	return {"boss": boss, "armor": "plate", "forged": forged(3), "skills": LATE_SKILLS}

func many(who: String, boss: String, n: int, more: Dictionary, heavy := false) -> Dictionary:
	var wins := 0
	var time := 0.0
	var low := 0.0
	var by := {}
	var gear := kit(boss)
	gear.merge(more, true)
	for s in n:
		var b: Bot
		match who:
			"masher": b = bot("mash")
			"shooter": b = bot("gun", 0.0, 0.4)
			_: b = bot("good", PLAYERS[who][0], PLAYERS[who][1])
		b.heavy = heavy
		var r := fight([b], s + 101, gear.get("weapon", "sabre"), 480.0, gear.armor, gear)
		wins += 1 if r.win else 0
		time += r.time
		low += r.boss
		for k: String in b.stats.by:
			by[k] = by.get(k, 0) + b.stats.by[k]
	return {"by": by, "wins": wins, "n": n, "time": time / n, "left": low / n, "text": "%s %d/%d %3.0fs %3.0f%%" % [who, wins, n, time / n, low / n * 100]}

## Prints wins, mean length and the boss health left on average
func new_boss(boss: String, most: int, guns_only: bool) -> void:
	print("%s, %s" % [boss, "suit, no skills" if boss == "repo" else "plate, two abilities at level 3, 18 skill points"])
	var both := {}
	for weapon: String in ([] if guns_only else ["pipe", "sabre"] if boss == "repo" else ["edge", "glaive", "hammer", "ripper"]):
		var line := "  %-8s" % weapon
		var main: bool = weapon in ["pipe", "sabre", "edge", "glaive"]
		for who: String in ["perfect", "expert", "skilled", "average", "masher"]:
			if not main and who in ["expert", "average"]:
				continue
			var n := most if main and who != "perfect" else maxi(3, most / 2)
			var r := many(who, boss, n, {"weapon": weapon})
			line += " | " + r.text
			if guns_only or who == "perfect" and r.wins < n:
				print("     hurt by: ", r.by)
			var part: float = float(r.wins) / n
			match who:
				"perfect": ok(r.wins == n if main else r.wins * 2 >= n, "%s, %s: perfect play wins" % [boss, weapon])
				"masher": ok(r.wins == 0, "%s, %s: a masher never wins" % [boss, weapon])
				"skilled", "average":
					if main:
						both[who] = both.get(who, 0.0) + part * 0.5
		print(line)
	if not both.is_empty():
		# over the two main weapons together
		var want: Array = [0.8, 1.0, 0.35, 0.75] if boss == "repo" else [0.25, 0.75, 0.0, 0.3]
		ok(both.skilled >= want[0] and both.skilled <= want[1], "%s: skilled wins %.0f%%" % [boss, both.skilled * 100])
		ok(both.average >= want[2] and both.average <= want[3], "%s: average wins %.0f%%" % [boss, both.average * 100])
	for gun: String in (["pistol"] if boss == "repo" else Gear.GUNS.keys()):
		var r := many("shooter", boss, maxi(3, most / 3), {"weapon": "sabre", "gun": gun})
		print("  only %-8s | %s" % [gun, r.text])
		ok(r.wins == 0, "%s: only shooting the %s never wins" % [boss, gun])

## A ring with these traits in hand and one still enemy in front
func bout(traits: Array, kind := "brute", weapon := "sabre", gun := "", gun_traits: Array = [], x := 52.0) -> Dictionary:
	var g := ring(with(weapon, traits, gun, gun_traits))
	g.d = dummy(g, kind, Vector2(x, 50))
	g.d.act = "idle"
	g.d.hp = 5000.0
	g.d.max = 5000.0
	return g

## Keeps the enemy standing still and lets time pass
func pass_time(g: Dictionary, ticks: int, first := {}) -> void:
	for k in ticks:
		if g.d.act in ["idle", "walk"]:
			g.d.act_t = 0.0
			g.d.act = "idle"
			if g.sim.foes._ai.has(1):
				g.sim.foes._ai[1].gap = 9.0
		var spot := Vector2(g.d.x, g.d.y)
		tick(g, first.duplicate() if k == 0 else {})
		if g.d.act == "idle" or g.d.act == "walk":
			g.d.x = spot.x
			g.d.y = spot.y

func hit_for(g: Dictionary, heavy := false, act := "swing1") -> float:
	var was: float = g.d.hp
	g.f._go("heavy" if heavy else act)
	g.f._struck = {}
	var ev := []
	g.f._cut(Fighter.swing_of(g.f.act, g.f.weapon), g.sim.state.foes, ev)
	g.sim.foes.t += 1.0
	for e: Dictionary in ev:
		g.ev.append(e)
		g.sim.foes.from_fighter(1, e)
	g.f._go("idle")
	return was - g.d.hp

## One attack comes in and is parried. perfect: at the last moment
func turn(g: Dictionary, perfect := true) -> void:
	g.d.act = "attack"
	g.d.act_t = 0.1
	g.sim.foes._seq += 1
	g.d.atk = Attacks.make("swipe", Vector2(g.d.x, g.d.y), PI, g.sim.foes._seq)
	g.f._go("guard")
	g.f.guard_t = 0.02 if perfect else 0.12
	var ev := []
	g.f._incoming(Vector2(g.d.x, g.d.y), g.d.atk, 1, {"seq": g.d.atk.seq}, ev)
	for e: Dictionary in ev:
		if e.kind != "fx":
			g.sim.foes.from_fighter(1, e)
	g.d.act = "idle"
	g.d.atk = {}
	g.d.posture = 0.0

func trait_units() -> void:
	var rng := RandomNumberGenerator.new()
	var fine := true
	for k in 800:
		var it := Gear.roll_item(rng, k % 4, "" if k % 3 else ["rail", "sabre"][k % 2])
		var seen := {}
		for id: String in it.traits:
			fine = fine and Gear.fits(id, it.base, it.tier) and not seen.has(id)
			seen[id] = true
		fine = fine and it.traits.size() == Gear.SLOTS[k % 4] and Gear.item_title(it) != "" and Gear.item_value(it) > 0
	ok(fine and Gear.TRAITS.size() >= 24, "%d traits, 800 rolled items are sound" % Gear.TRAITS.size())
	ok(Gear.item_title({"base": "sabre", "traits": ["litigious", "compounding"]}) == "Litigious Steel Sabre of Compound Interest", "names")
	var base := 24.0
	var g := bout([])
	var plain := hit_for(g)
	var big := hit_for(g, true)
	ok(absf(plain - base * 0.6) < 0.1 and absf(big - base * 2.3) < 0.2, "without traits: %.1f and %.1f" % [plain, big])
	var said := {}
	g = bout(["litigious"])
	turn(g)
	said.litigious = [hit_for(g, true), big * 1.6]
	g = bout(["inflammatory"])
	turn(g)
	pass_time(g, 240)
	said.inflammatory = [5000.0 - g.d.hp, 17.6]
	g = bout(["vampiric"])
	g.f.hp = 50.0
	turn(g)
	turn(g, false)
	said.vampiric = [g.f.hp, 55.0]
	g = bout(["fasttracked"])
	turn(g)
	g.f._go("swing1")
	g.f.step(0.1, {}, {}, Callable())
	said.fasttracked = [g.f.act_t, 0.125]
	g = bout(["rearming"], "brute", "sabre", "pistol")
	tick(g, {"shoot_hit": true})
	tick(g)
	turn(g)
	said.rearming = [g.f.mag + 10.0 * g.sim.foes.mags[1].n, 88.0]
	g = bout(["spellbound"])
	turn(g)
	g.f._go("idle")
	tick(g, {"spell": 2})
	said.spellbound = [g.f.mana, 85.0]
	g = bout(["coldcalling"], "crawler")
	g.d.hp = 900.0
	pass_time(g, 4, {"roll_hit": true, "move": Vector2.LEFT})
	said.coldcalling = [g.sim.state.zones.size() + (10.0 if g.d.slow > 0.0 else 0.0), 11.0]
	g = bout(["reciprocal"])
	g.f._go("roll")
	g.f.iframes = 0.2
	g.f._incoming(Vector2(52, 50), {"dmg": 9, "posture": 1, "red": false}, 1, {}, [])
	g.f.iframes = 0.0
	said.reciprocal = [hit_for(g) + hit_for(g), plain * 2.7]
	g = bout(["backdated"])
	var front := hit_for(g)
	g.d.dir = 0.0
	said.backdated = [front * 100 + hit_for(g), plain * 90 + base * 1.45]
	g = bout(["acquisitive"], "crawler", "sabre", "", [], 55.0)
	g.d.hp = 9000.0
	for k in 42:
		tick(g, {"heavy": true, "heavy_hit": k == 0})
	said.acquisitive = [1.0 if g.d.x < 53.6 else g.d.x, 1.0]
	g = bout(["disruptive"])
	var posture := []
	for k in 2:
		g.d.posture = 0.0
		if k == 1:
			g.d.act = "attack"
			g.d.atk = Attacks.make("swipe", Vector2(52, 50), PI, 99)
			g.d.act_t = 0.1
		hit_for(g, true)
		posture.append(g.d.posture)
	said.disruptive = [posture[1] / posture[0], 2.0]
	g = bout(["terminating"])
	g.d.hp = 1400.0
	hit_for(g, true)
	said.terminating = [g.d.hp, 0.0]
	g = bout(["combustible", "inflammatory"])
	turn(g)
	said.combustible = [hit_for(g, true), big + 17.6 * 3]
	g = bout(["compounding"])
	for k in 20:
		hit_for(g)
	var tall := hit_for(g)
	g.f._harm(5, 0, {}, [])
	said.compounding = [tall / hit_for(g), 1.25]
	g = bout(["shocking"])
	var other := dummy(g, "brute", Vector2(52, 53.5))
	other.hp = 5000.0
	other.act = "idle"
	said.shocking = [hit_for(g, false, "swing3") * 0.6, 5000.0 - other.hp]
	g = bout(["echoing"])
	var once := hit_for(g, false, "swing3")
	pass_time(g, 36)
	said.echoing = [5000.0 - g.d.hp, once * 1.5]
	g = bout(["overworked"])
	g.f.stamina = 10.0
	said.overworked = [hit_for(g), plain * 1.35]
	g = bout(["theatrical"], "warden", "sabre", "", [], 54.0)
	g.f.hp = 40.0
	_perform(g, 320)
	said.theatrical = [g.f.hp, 52.0]
	g = bout(["insured"])
	g.f._harm(500, 0, {}, [])
	var saved: bool = not g.f.down and g.f.hp == 1.0
	g.f._harm(500, 0, {}, [])
	said.insured = [1.0 if saved and g.f.down else 0.0, 1.0]
	g = bout(["catered"])
	g.f.hp = 20.0
	pass_time(g, 70, {"flask_hit": true})
	said.catered = [hit_for(g) + hit_for(g), plain * 2.5]
	g = bout(["renewable"], "crawler")
	g.d.hp = 40.0
	g.f.mana = 10.0
	pass_time(g, 2)
	hit_for(g)
	pass_time(g, 1)
	hit_for(g, true)
	pass_time(g, 2)
	said.renewable = [g.f.mana, 10.0 + Fighter.MANA_HIT + Fighter.MANA_HEAVY + Gear.TUNE.mana]
	g = bout(["leveraged"])
	g.f._harm(20, 0, {}, [])
	said.leveraged = [hit_for(g) + g.f.hp, plain * 1.35 + 73.0]
	g = bout(["clawback"])
	g.f._harm(50, 0, {}, [])
	pass_time(g, 1)
	for k in 6:
		hit_for(g)
		pass_time(g, 1)
	said.clawback = [g.f.hp, 60.0]
	g = bout(["desperate"])
	g.f.hp = 20.0
	said.desperate = [hit_for(g), plain * 1.3]
	g = bout(["sponsored"])
	for k in 5:
		hit_for(g)
	said.sponsored = [g.sim.state.shots.size(), 1.0]
	g = bout(["contagious"], "crawler")
	other = dummy(g, "crawler", Vector2(54, 50))
	g.d.hp = 1.0
	g.d.burn = 20.0
	hit_for(g)
	said.contagious = [other.get("burn", 0.0), 20.0]
	# guns: one pull at a staggered brute 6 m away, then what's left in the magazine
	var one := float(Gear.GUNS.pistol.dmg)
	for c: Array in [["", "pistol", 0], ["final", "rail", 0], ["frozen", "pistol", 0], ["burnout", "pistol", 0], ["networking", "pistol", 0], ["punctual", "pistol", 0], ["facetoface", "shotgun", 0], ["predatory", "pistol", 0], ["weighty", "rail", 0], ["overdrawn", "pistol", 0], ["targeted", "pistol", 0], ["justintime", "pistol", 0]]:
		var id: String = c[0]
		g = bout([], "brute", "sabre", c[1], [id] if id != "" else [], 53.2 if id == "facetoface" else 56.0)
		other = dummy(g, "brute", Vector2(59, 52.5))
		other.hp = 5000.0
		other.act = "idle"
		match id:
			"weighty":
				g.d.act = "stagger"
				g.d.stag = 5.0
			"predatory":
				g.d.act = "stagger"
				g.d.stag = 5.0
			"overdrawn":
				tick(g, {"shoot_hit": true})
				g.sim.foes.mags[1].n = 0
				g.f.mag = 0
				g.sim.foes.t += 1.0
				g.f._gun_wait = 0.0
				g.d.hp = 5000.0
				g.sim.state.shots.clear()
				g.f._go("idle")
			"punctual":
				g.sim.foes.rolled[1] = g.sim.foes.t
			"justintime":
				g.f.mag = 3
				tick(g, {"reload_hit": true})
				g.sim.foes.mags[1] = {"gun": "pistol", "n": 3, "t": -9.0, "kept": {}}
				pass_time(g, 47)
				tick(g, {"reload_hit": true})
				tick(g)
		var hp: float = g.f.hp
		for pull in (3 if id == "burnout" else 1):
			pass_time(g, 24, {"shoot_hit": true, "aim": g.f.pos + Vector2(6, 2.4 if id == "targeted" else 0.0), "lock": 1})
		var lost: float = 5000.0 - g.d.hp
		match id:
			"": said.plain_gun = [lost, one]
			"final": said.final = [lost, 78 * 1.6]
			"frozen": said.frozen = [1.0 if g.d.slow > 1.0 else 0.0, 1.0]
			"burnout": said.burnout = [1.0 if g.d.get("burn", 0.0) > 5.0 else 0.0, 1.0]
			"networking": said.networking = [5000.0 - other.hp, one * 0.6]
			"punctual": said.punctual = [lost, one * 1.6]
			"facetoface": said.facetoface = [lost, 63 * 1.3]
			"predatory": said.predatory = [g.f.mag + g.sim.foes.mags[1].n * 10.0, 88.0]
			"weighty": said.weighty = [g.d.x, 57.2]
			"overdrawn": said.overdrawn = [lost * 100 + hp - g.f.hp, one * 100 + Fighter.blood_price("pistol")]
			"targeted": said.targeted = [lost, one]
			"justintime": said.justintime = [lost + g.f.mag, one * 1.3 + 7]
	for id: String in said:
		ok(absf(said[id][0] - said[id][1]) < maxf(0.35, absf(said[id][1]) * 0.012), "%s: %.2f, expected %.2f" % [id, said[id][0], said[id][1]])
	ok(Gear.TRAITS.keys().all(func(id: String) -> bool: return said.has(id)), "every trait has a check")

## Stands a creature or a person before a scripted player
func scrap(kind: String, who: String, n: int, more := {}, company_ := {}) -> Dictionary:
	var out := {"wins": 0, "time": 0.0}
	for s in n:
		var sim := setup()
		sim.foes.rng.seed = s + 9
		var c := COMPANY.duplicate(true)
		c.armor = "vest"
		c.merge(company_, true)
		sim.state.companies[1] = c
		var b := bot("mash") if who == "masher" else bot("good", PLAYERS[who][0], PLAYERS[who][1])
		b.rng.seed = s
		b.f = Fighter.new(1, c)
		b.f.set_ease(ease_id)
		b.f.pos = Vector2(88, 72)
		sim.state.fighters[1] = b.f.to_net()
		sim.foes.spawn(kind, Vector2(95, 72), 0, more)
		var t := 0.0
		while t < 120.0 and not b.f.down and not sim.state.foes.is_empty():
			t += DT
			sim.foes.step(DT)
			for sub in 2:
				for e: Dictionary in b.f.step(DT * 0.5, b.input(sim.state, DT * 0.5), sim.state.foes, Callable(), sim.state.zones, sim.state.shots):
					if e.kind != "fx":
						sim.foes.from_fighter(1, e)
			sim.state.fighters[1] = b.f.to_net()
		out.wins += 1 if sim.state.foes.is_empty() and not b.f.down else 0
		out.time += t / n
	return out

func people() -> void:
	for kind: String in ["repo", "board", "thug", "enforcer"]:
		var queue: Array = Attacks.FOES[kind].moves.duplicate()
		var all := {}
		var least := 9.0
		var after := 9.0
		while not queue.is_empty():
			var m: String = queue.pop_back()
			if all.has(m):
				continue
			var v: Dictionary = Attacks.MOVES[m]
			all[m] = true
			if m in Attacks.FOES[kind].moves:
				least = minf(least, v.windup)
			else:
				after = minf(after, v.windup)
			for k: String in ["next", "next2", "next3"]:
				if v.has(k):
					queue.append(v[k])
		ok(least >= 0.42 and after >= 0.38, "%s: %d attacks, shortest wind-up %.2f, follow-up %.2f" % [kind, all.size(), least, after])
	for kind: String in ["repo", "board"]:
		var sim := setup()
		var id := sim.foes.wake_boss(kind)
		sim.state.fighters[1] = {"x": 98.0, "y": 72.0, "dir": 0.0, "hp": 100.0, "down": false, "weapon": "pipe"}
		var phases := []
		for k in 900:
			sim.foes.step(DT)
			if not sim.state.foes.has(id):
				break
			sim.foes.hurt(id, 300.0, 1)
			if not sim.state.foes[id].phase in phases:
				phases.append(sim.state.foes[id].phase)
		ok(phases == range(1, Attacks.phases_of(kind).size() + 1) and sim.log.get("boss:dead", 0) == 1 and sim.state.boss == 0 and sim.state.boss_kind == kind, "%s goes through phases %s and dies" % [kind, phases])
	# the riot shield
	var said := []
	for c: String in ["front", "behind", "parried", "heavy", "swinging"]:
		var g := bout([], "repo", "sabre", "", [], 53.0)
		if c == "behind":
			g.d.dir = 0.0
		elif c == "parried":
			turn(g)
		elif c == "swinging":
			g.d.act = "attack"
			g.d.atk = Attacks.make("baton1", Vector2(53, 50), PI, 77)
			g.d.act_t = 1.0
		said.append(snappedf(hit_for(g, c == "heavy"), 0.1))
	ok(str(said) == "[2.4, 24.0, 24.0, 19.3, 24.0]", "riot shield, front, behind, parried, heavy, in mid-swing: %s" % [said])
	# the chain drags you in, a roll goes through
	for roll: bool in [false, true]:
		var g := bout([], "repo", "sabre", "", [], 57.0)
		g.d.act = "attack"
		g.d.atk = Attacks.make("chain", Vector2(57, 50), PI, 77)
		g.d.act_t = 0.9
		for k in 60:
			tick(g, {"roll_hit": roll and k == 6, "move": Vector2(0, 1) if roll and k == 6 else Vector2.ZERO})
		ok(g.f.hp == 100.0 if roll else g.f.hp < 80.0 and g.f.pos.x > 53.5, "chain%s: health %.0f, at %.1f" % [" rolled through" if roll else "", g.f.hp, g.f.pos.x])
	# hired hands leave whoever sent them alone, and wreck what they came for
	var sim := setup()
	sim.state.builds[1] = {"kind": "farm", "x": 34, "y": 30, "cid": 1, "hp": 300.0}
	sim.state.builds[2] = {"kind": "farm", "x": 44, "y": 30, "cid": 2, "hp": 300.0}
	sim.state.fighters[2] = {"x": 88.0, "y": 64.0, "dir": 0.0, "hp": 100.0, "down": false, "weapon": "pipe"}
	for k in 3:
		sim.foes.spawn(["thug", "thug", "enforcer"][k], Vector2(86 + k, 62), 1, {"from": 2})
	var struck := false
	var time := 0.0
	while time < 90.0 and sim.state.builds.has(1):
		time += DT
		sim.foes.step(DT)
		for id: int in sim.foes._ai:
			struck = struck or sim.foes._ai[id].what == "fighter"
	ok(not sim.state.builds.has(1) and sim.state.builds.has(2) and not struck and sim.state.foes[1].from == 2, "a raid of three wrecks the farm in %.0f s and never turns on its sender" % time)
	var f := Fighter.new(2, {})
	f.pos = Vector2(50, 50)
	var thug := {"kind": "thug", "x": 51.0, "y": 50.0, "dir": PI, "hp": 80.0, "cid": 0, "from": 2, "act": "attack", "act_t": 0.44, "slow": 0.0, "atk": Attacks.make("club1", Vector2(51, 50), PI, 1)}
	f.step(0.02, {}, {1: thug}, Callable())
	ok(f.hp == 100.0, "their blows pass their sender")
	# buckshot goes back
	var g := ring()
	g.sim.foes.spawn("enforcer", Vector2(56, 50), 0)
	for k in 5400:
		var c: Dictionary = g.f.incoming()
		var foe: Dictionary = g.sim.state.foes.get(1, {})
		if foe.is_empty():
			break
		var now: bool = not c.is_empty() and c.sure and c.left <= g.f.parry_window()
		tick(g, {"guard_hit": now and g.f.act != "guard", "guard": now, "aim": Vector2(foe.x, foe.y)})
	ok(g.sim.log.get("foe_dead", 0) == 1 and g.ev.filter(func(e: Dictionary) -> bool: return e.kind == "parry" and e.has("shot")).size() > 0, "an enforcer beaten with parries alone")
	for kind: String in ["thug", "enforcer", "stalker", "bulwark"]:
		print("     %s: average %s, masher %s" % [kind, scrap(kind, "average", 12), scrap(kind, "masher", 12)])

func elites() -> void:
	var line := ""
	for id: String in Gear.elite_traits():
		var r := scrap("stalker", "skilled", 6, {"elite": 2, "traits": [id]})
		line += "%s %d/6 %.0fs  " % [id, r.wins, r.time]
	print("     skilled against a mini-boss stalker: " + line)
	var sim := setup()
	var a := sim.foes.spawn("brute", Vector2(50, 50), 0, {"elite": true, "traits": ["insured"]})
	var b := sim.foes.spawn("crawler", Vector2(60, 50), 0, {"elite": true, "traits": ["combustible"]})
	var c := sim.foes.spawn("brute", Vector2(70, 50), 0, {"elite": 2, "traits": ["nonsense"]})
	var fa: Dictionary = sim.state.foes[a]
	ok(is_equal_approx(fa.max, 190 * 2.2) and fa.elite == 1 and sim.state.foes[c].traits.size() == 2 and sim.state.foes[c].max == 950.0, "elites: health, field and drawn traits %s" % [sim.state.foes[c].traits])
	sim.foes.hurt(a, 9999.0, 1)
	var up: bool = fa.hp > 0.0 and fa.act == "roar"
	sim.foes.hurt(a, 9999.0, 1)
	sim.foes.hurt(a, 9999.0, 1)
	ok(up and fa.act == "dead", "insured: gets up once, not twice")
	sim.foes.hurt(b, 9999.0, 1)
	var fb: Dictionary = sim.state.foes[b]
	ok(fb.act == "attack" and fb.atk.name == "burst" and sim.log.get("foe_dead", 0) == 1, "combustible: winds up a last blast")
	for k in 45:
		sim.foes.step(DT)
	ok(sim.log.get("foe_dead", 0) == 2 and sim.log.get("boom", 0) == 1, "and is gone after it")

func rift() -> void:
	var land := World.new(4)
	var host := RiftSim.new()
	host.world = land
	host.foes = Foes.new(host)
	ok(host.foes.blocked(World.rift_door()), "before it opens the Rift is solid")
	var open := true
	for depth in range(1, 5):
		land.set_rift(11, depth)
		host.foes.step(DT)
		for y in range(Defs.RIFT.position.y, Defs.RIFT.end.y):
			for x in range(Defs.RIFT.position.x, Defs.RIFT.end.x):
				open = open and host.foes.blocked((Vector2(x, y) + Vector2.ONE * 0.5) * 2.0) == land.blocked(x, y)
	ok(open, "rock grids follow four depths")
	# eight creatures hunt a fighter from the far side, one outside stays out
	var door := World.rift_door()
	host.state.fighters[1] = {"x": door.x, "y": door.y, "dir": 0.0, "hp": 100.0, "down": false, "weapon": "pipe"}
	host.state.builds[1] = {"kind": "farm", "x": 40, "y": 66, "cid": 1, "hp": 9e9}
	var far := door
	for y in range(Defs.RIFT.position.y, Defs.RIFT.end.y):
		for x in range(Defs.RIFT.position.x, Defs.RIFT.end.x):
			var p := (Vector2(x, y) + Vector2.ONE * 0.5) * 2.0
			if not land.blocked(x, y) and p.distance_to(door) > far.distance_to(door):
				far = p
	for k in 8:
		host.foes.spawn(["crawler", "stalker", "brute", "spitter"][k % 4], far, 1)
	var out := host.foes.spawn("crawler", Vector2(door.x, 141), 0)
	var stayed := true
	var came := {}
	for k in 1200:
		host.foes.step(DT)
		for id: int in host.state.foes:
			var f: Dictionary = host.state.foes[id]
			var p := Vector2(f.x, f.y)
			stayed = stayed and Foes.in_rift(p) == (id != out) and (not host.foes.blocked(p) or f.act == "spawn")
			stayed = stayed and host.foes._ai[id].what in (["", "build"] if id == out else ["", "fighter"])
			if p.distance_to(door) < 11.0:
				came[id] = true
	ok(stayed and came.size() == 8, "%d of 8 reached the fighter %.0f m away, nobody crossed over" % [came.size(), far.distance_to(door)])
	host.state.fighters[1].y = 100.0
	for k in 60:
		host.foes.step(DT)
	ok(host.foes._ai.values().all(func(a: Dictionary) -> bool: return a.what != "fighter"), "nobody hunts a fighter who left")
	Arsenal.add_shot(host.foes, "bolt", door, -PI * 0.5, 1, 0)
	host.foes.from_fighter(1, {"kind": "cast", "spell": "frost", "at": Vector2.ZERO, "dir": 0.0})
	ok(host.state.shots.size() == 1, "shots fly there")

class RiftSim:
	extends FakeSim
	var hurt_trucks := {}
	func hurt_truck(id: int, n: float) -> void:
		hurt_trucks[id] = hurt_trucks.get(id, 0.0) + n

func feud() -> void:
	# blows on a rival's building only count while the feud lasts
	for on: bool in [true, false]:
		var g := ring({"feud": {2: 10.0 if on else 0.0}, "gun": "cannon"})
		g.sim.state.t = 5.0
		g.sim.state.builds = {7: {"kind": "farm", "x": 26, "y": 24, "cid": 2, "hp": 300.0}, 8: {"kind": "farm", "x": 26, "y": 26, "cid": 1, "hp": 300.0}}
		g.f.pos = Vector2(50.8, 50)
		g.sim.foes.step(DT)
		for k in 60:
			tick(g, {"state": g.sim.state, "attack_hit": k == 0})
		var got: Array = g.ev.filter(func(e: Dictionary) -> bool: return e.kind == "hit_build")
		ok(got.size() == (1 if on else 0) and (not on or got[0].bid == 7 and absf(got[0].dmg - 9.6) < 0.01), "feud %s: %s" % [on, got])
		tick(g, {"state": g.sim.state, "shoot_hit": true})
		for k in 20:
			tick(g)
		ok((g.sim.state.builds[7].hp < 300.0) == on and g.sim.state.builds[8].hp == 300.0, "and a shell leaves it at %.0f" % g.sim.state.builds[7].hp)
	# warp
	var f := Fighter.new(1, {})
	f.pos = Vector2(50, 50)
	f.stage = Ult.make("pipe", 1, 1)
	f._go("ult")
	f.warp(World.rift_door())
	f.step(DT, {}, {}, Callable())
	ok(f.pos == World.rift_door() and f.act == "idle" and f.stage.is_empty() and f.iframes > 1.0 and f.pos.y > 144.0, "warp")
	# trucks
	for kind: String in ["crawler", "spitter", "thug"]:
		var sim := RiftSim.new()
		sim.foes = Foes.new(sim)
		sim.state.trucks = {3: {"cid": 1, "x": 60.0, "y": 50.0, "dir": 0.0, "load": {}, "to": 1, "state": "go"}, 4: {"cid": 2, "x": 56.0, "y": 50.0, "dir": 0.0, "load": {}, "to": 1, "state": "go"}}
		sim.foes.spawn(kind, Vector2(54, 50), 1, {"from": 2} if kind == "thug" else {})
		for k in 300:
			sim.foes.step(DT)
			sim.state.trucks[3].x += 0.02
		ok(sim.hurt_trucks.get(3, 0.0) > 0.0 and not sim.hurt_trucks.has(4), "a %s after company 1 hurts its truck for %.0f and no other" % [kind, sim.hurt_trucks.get(3, 0.0)])

## An average player with the Chairman and every trait or pair of traits from a list. Slow, so it isn't part of "all":
## -- pairs 8            every trait alone, 8 fights each
## -- pairs 6 a,b,c,d    every pair of these
func pairs(n: int, names: String) -> void:
	var sets := []
	if names == "":
		for id: String in Gear.TRAITS:
			if Gear.TRAITS[id].for != "gun":
				sets.append([id])
	else:
		var ids := names.split(",")
		for i in ids.size():
			for k in range(i + 1, ids.size()):
				sets.append([ids[i], ids[k]])
	var out := []
	for traits: Array in sets:
		var more := with("edge", traits, "rail")
		var r := many("average", "board", n, more, true)
		out.append([r.wins, "%s %d/%d, %.0f%% left" % ["+".join(traits), r.wins, n, r.left * 100]])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for o: Array in out:
		print("  ", o[1])

## A ring lands when the cue says, once, and a roll through it in any direction is a roll through it
func rings() -> void:
	for m: String in ["quake", "clause", "clause2"]:
		var off := 0.0
		var hits := 0
		var caught := {}
		var rolls := 0
		for far: float in [2.5, 4.0, 6.0, 8.0, 10.0]:
			for way in range(-1, 8):
				var f := Fighter.new(1, {})
				f.pos = Vector2(50 + far, 50)
				var foe := {"kind": "board", "x": 50.0, "y": 50.0, "dir": 0.0, "hp": 100.0, "cid": 0, "act": "attack", "act_t": 0.0, "slow": 0.0, "atk": Attacks.make(m, Vector2(50, 50), 0.0, 1)}
				var due := -1.0
				var hurt := 0
				var rolled := false
				for k in 170:
					foe.act_t += 1.0 / 60
					var c := f.incoming()
					var go: bool = way >= 0 and not rolled and not c.is_empty() and c.left < 0.1
					rolled = rolled or go
					if not c.is_empty() and c.sure:
						due = foe.act_t - 1.0 / 60 + c.left
					for e: Dictionary in f.step(1.0 / 60, {"aim": Vector2(50, 50), "roll_hit": go, "move": Vector2.from_angle(way * PI / 4) if go else Vector2.ZERO}, {1: foe}, Callable()):
						if e.kind == "hurt":
							hurt += 1
							if way < 0:
								off = maxf(off, absf(foe.act_t - due))
				if way < 0:
					hits += hurt
				else:
					rolls += 1
					if hurt > 0:
						caught[way * 45] = caught.get(way * 45, 0) + 1
		ok(hits == 5 and off < 0.035, "%s: five who stood still were hit %d times, %.0f ms off the cue" % [m, hits, off * 1000])
		# running straight ahead of it only puts it off: the ring is faster, and gets there after the safe part of the roll
		ok(caught.keys().all(func(a: int) -> bool: return a in [0, 45, 315]) and caught.get(45, 0) + caught.get(315, 0) <= 2, "%s: %d rolls on the cue, caught by angle (0 = outward) %s" % [m, rolls, caught])
		print("     %s: rolls caught, by angle (0 = straight away from it): %s" % [m, caught])

## Strong traits against the bosses: do they help, and does any mix make them trivial?
const MIXES := [
	["parry fire", ["inflammatory", "combustible", "litigious"], []], ["parry leech", ["vampiric", "fasttracked", "litigious"], []],
	["debt", ["leveraged", "clawback", "desperate"], []], ["debt, insured", ["leveraged", "insured", "compounding"], []],
	["echo", ["echoing", "sponsored", "shocking"], []], ["snowball", ["compounding", "fasttracked", "vampiric"], []],
	["safety", ["insured", "theatrical", "clawback"], []], ["duellist and rail", ["rearming", "leveraged", "vampiric"], ["final", "predatory", "punctual"]],
	["blood cannon", ["rearming", "clawback", "leveraged"], ["overdrawn", "predatory", "justintime"]]]
const GUN_MIXES := [["final", "justintime", "punctual"], ["overdrawn", "clawback", "targeted"], ["facetoface", "predatory", "burnout"], ["final", "burnout", "sponsored"]]

func combos(most: int, only := "", mix := "") -> void:
	for boss: String in ["repo", "warden", "foreman", "board"]:
		if only != "" and only != boss:
			continue
		var weapon: String = {"repo": "pipe", "board": "edge"}.get(boss, "sabre")
		print("%s with the %s, and strong traits" % [boss, weapon])
		for m: Array in [["none", [], []]] + (MIXES if boss == "board" else [["found early", ["inflammatory", "catered"], []], MIXES[1]] if boss == "repo" else [MIXES[0], MIXES[1], MIXES[2]]):
			if mix != "" and not m[0] in mix.split(","):
				continue
			var more := with(weapon, m[1], "" if m[2].is_empty() else "cannon" if "overdrawn" in m[2] else "rail", m[2])
			var line := "  %-18s" % m[0]
			for who: String in ["skilled", "average", "masher"]:
				var r := many(who, boss, most, more, who != "masher")
				line += " | " + r.text
				if who == "masher":
					ok(r.wins == 0, "%s, %s: a masher still loses" % [boss, m[0]])
				elif who == "average" and boss == "board":
					ok(r.wins * 10 <= most * 7, "%s, %s: average doesn't walk through, %d of %d" % [boss, m[0], r.wins, most])
			print(line)
		for traits: Array in (GUN_MIXES if mix in ["", "guns"] else []):
			var line := "  only shooting, %-30s" % ", ".join(traits)
			for gun: String in (["pistol"] if boss == "repo" else ["rail", "cannon", "shotgun"]):
				var r := many("shooter", boss, 2, with(weapon, [], gun, traits))
				line += " | %s %d/2 %3.0f%% %3.0fs" % [gun, r.wins, r.left * 100, r.time]
				ok(r.wins == 0, "%s: only shooting the %s with %s never wins" % [boss, gun, traits])
			print(line)


# ---------------------------------------------------------------- version 5: clicks, kits, the siege

## Starts a blow (hold: the weapon's heavy), presses `what` at `at` seconds into it, and says whether it ever happened and how long it took.
func press(weapon: String, hold: bool, what: String, at: float) -> Dictionary:
	var f := Fighter.new(1, {"weapon": weapon, "armor": "suit"})
	var first := ""
	var t := 0.0
	var into := -1.0
	var done := false
	var pressed := false
	var wait := -1.0
	var n := 0
	while t < 5.0 and not done and wait < 2.5:
		f.stamina = 100.0
		var i := {"move": Vector2.ZERO, "aim": f.pos + Vector2(3, 0), "attack": false, "attack_hit": false, "guard": false, "guard_hit": false, "roll_hit": false}
		if first == "":
			i.attack = n < 2 and not hold
			i.attack_hit = n == 0 and not hold
			i["heavy"] = hold
			i["heavy_hit"] = n == 0 and hold
		elif not pressed and into >= at:
			pressed = true
			wait = 0.0
			i.attack = what == "attack"
			i.attack_hit = what == "attack"
			i.roll_hit = what == "roll"
			i.guard_hit = what == "guard"
		f.step(1.0 / 60.0, i, {}, Callable())
		n += 1
		t += 1.0 / 60.0
		if first == "" and Fighter.SWINGS.has(f.act) and (not hold or Fighter.is_heavy(f.act)):
			first = f.act
			into = f.act_t
		elif first != "":
			into += 1.0 / 60.0
			if pressed:
				wait += 1.0 / 60.0
				match what:
					"attack": done = Fighter.SWINGS.has(f.act) and f.act_t < 0.05 and wait > 0.03
					"roll": done = f.act == "roll"
					"guard": done = f.act == "guard"
	return {"done": done, "wait": wait}


## Clicks at a steady pace for a while: how many blows were light, how many heavy
func rattle(weapon: String, down: float, up: float) -> Dictionary:
	var f := Fighter.new(1, {"weapon": weapon, "armor": "suit"})
	var n := {"light": 0, "heavy": 0}
	var was := false
	var act := ""
	var t := 0.0
	while t < 4.0:
		var on := fmod(t, down + up) < down
		f.stamina = 100.0
		f.step(1.0 / 60.0, {"move": Vector2.ZERO, "aim": f.pos + Vector2(3, 0), "attack": on, "attack_hit": on and not was}, {}, Callable())
		was = on
		t += 1.0 / 60.0
		if f.act != act:
			act = f.act
			n["heavy" if Fighter.is_heavy(act) else "light"] += 1 if Fighter.SWINGS.has(act) else 0
	return n


## Nothing pressed in the middle of a swing may be lost, on any weapon, and a roll or guard in the wind-up comes at once
func clicks() -> void:
	ok(Fighter.BUFFER >= 0.6, "a press is remembered for %.2f s" % Fighter.BUFFER)
	var lost := {"attack": 0, "roll": 0, "guard": 0}
	var slow := {"roll": 0.0, "guard": 0.0}
	var late := {"roll": 0.0, "guard": 0.0}
	var all := 0
	for w: String in Gear.WEAPONS:
		for hold: bool in [false, true]:
			if hold and Gear.WEAPONS[w].heavy == "saw":
				continue              # the saw runs for as long as the button is down: there is no second click
			var s := Fighter.swing_of(Fighter.HEAVY_ACT[Gear.WEAPONS[w].heavy] if hold else "swing1", w)
			for what: String in lost:
				var at := 0.0
				while at < s.end:
					var r := press(w, hold, what, at)
					all += 1
					lost[what] += 0 if r.done else 1
					if r.done and what != "attack":
						if at < s.w - 0.04:
							slow[what] = maxf(slow[what], r.wait)
						else:
							late[what] = maxf(late[what], r.wait)
					at += 1.0 / 60.0
	print("clicks: %d presses in the middle of a swing, lost %s. In the wind-up a roll takes %.2f s and a guard %.2f s at most, after it %.2f s and %.2f s" % [all, lost, slow.roll, slow.guard, late.roll, late.guard])
	ok(lost.attack == 0, "no click in the middle of a swing is lost on any weapon (%d lost)" % lost.attack)
	ok(lost.roll == 0 and lost.guard == 0, "no roll or guard in the middle of a swing is lost (%d and %d lost)" % [lost.roll, lost.guard])
	ok(slow.roll <= 0.05 and slow.guard <= 0.05, "a roll or a guard leaves a swing's wind-up at once")
	var heavies := 0
	var least := 99
	for w: String in Gear.WEAPONS:
		for down: float in [0.03, 0.1, 0.18, 0.25]:
			for up: float in [0.03, 0.1, 0.2]:
				var n := rattle(w, down, up)
				heavies += n.heavy
				least = mini(least, n.light)
	ok(heavies == 0, "fast clicking never charges a heavy blow (%d did), fewest blows in 4 s: %d" % [heavies, least])
	var held := rattle("pipe", 9.0, 0.1)
	ok(held.heavy == 0 and held.light >= 6, "holding the click keeps swinging and never charges either: %d blows in 4 s" % held.light)
	var f := Fighter.new(1, {"weapon": "hammer"})
	f.step(1.0 / 60.0, {"attack": true, "attack_hit": true, "aim": Vector2(3, 0)}, {}, Callable())
	var sta := f.stamina
	f.step(1.0 / 60.0, {"guard_hit": true, "guard": true, "aim": Vector2(3, 0)}, {}, Callable())
	ok(f.act == "guard" and f.guard_t <= 0.02 and f.stamina <= sta + 1.0, "a guard out of a wind-up is a fresh guard, and the swing's stamina is gone")


func two(kit1: Array, kit2: Array, gear := {}) -> Dictionary:
	var with_kit := gear.duplicate()
	with_kit.kit = kit1
	var g := ring(with_kit)
	var c := COMPANY.duplicate(true)
	c.kit = kit2
	g.sim.state.companies[2] = c
	var mate := Fighter.new(2, c)
	mate.pos = Vector2(50, 53)
	g.sim.state.fighters[2] = mate.to_net()
	g.mate = mate
	return g


## What a hit of 100 really takes off
func took(g: Dictionary, fid: int, how: String, by: int) -> float:
	var f: Dictionary = g.sim.state.foes[fid]
	f.hp = f.max
	return g.sim.foes.damage(fid, 100.0, by, 0.0, how)


func sieged(hardened := "", stage := 0, anchors: Array = []) -> Dictionary:
	return {"region": "hills", "phase": "fight", "t0": 0.0, "stage": stage, "hard": hardened, "anchors": anchors, "stats": {}}


func kits() -> void:
	var BLADE := ["edge", "guard"]
	var GUN := ["sight", "drum"]
	var BLAST := ["fuse", "powder"]
	var told := true
	for id: String in Gear.KIT:
		told = told and Gear.KIT[id].about != "" and not Gear.KIT[id].stat.is_empty() and not Gear.KIT[id].in.is_empty()
	for id: String in Gear.FAMILIES:
		told = told and Gear.FAMILIES[id].two != "" and Gear.FAMILIES[id].four != ""
	ok(told and Gear.KIT.size() == 18, "eighteen kit items, each with a text, a cost and something it does alone")
	var ks := Gear.kit_stats(["edge", "edge", "guard", "plate", "fuse"])
	ok(ks.klass == "blade" and ks.sweep and ks.mark and ks.charge and not ks.burst and is_equal_approx(ks.melee, 0.12) and Gear.klass(["edge"]).id == "", "kit_stats: four of a family names you, numbers add up")
	var plain := Fighter.new(1, {"gun": "pistol"})
	var kitted := Fighter.new(1, {"gun": "pistol", "kit": ["plate", "drum", "spring", "edge"]})
	ok(kitted.max_hp == plain.max_hp + 12.0 and kitted.mag_max == plain.mag_max + 2 and kitted.reload_time < plain.reload_time and kitted._stats.melee > plain._stats.melee, "single items: health, magazine, reload, melee")

	# blade: player 2 parries and marks, player 1's bullets and blasts bite harder
	var g := two([], BLADE, {"gun": "pistol"})
	var d := dummy(g, "brute", Vector2(54, 50))
	d.hp = 5000.0
	d.max = 5000.0
	var fid: int = g.sim.state.foes.keys()[0]
	var base := took(g, fid, "gun", 1)
	d.act = "attack"
	d.act_t = 0.5
	d.atk = Attacks.make("swipe", Vector2(d.x, d.y), PI, 7)
	g.sim.foes.from_fighter(2, {"kind": "parry", "fid": fid, "seq": 7})
	d.act = "roar"
	d.atk = {}
	ok(d.get("mark", 0.0) > 5.0 and g.sim.log.get("kit:mark", 0) == 1, "two blade items: a parry marks the creature for 6 s")
	ok(is_equal_approx(took(g, fid, "gun", 1), base * 1.25) and is_equal_approx(took(g, fid, "blast", 1), base * 1.25) and is_equal_approx(took(g, fid, "melee", 1), base * 1.25), "player 2's mark: +25% for player 1's bullets, blasts and blades (5.7: the Swordsman's own blows count too)")
	d.hp = d.max
	var before: float = d.hp
	tick(g, {"shoot_hit": true, "aim": Vector2(d.x, d.y)})
	for k in 20:
		tick(g, {"aim": Vector2(d.x, d.y)})
	var shot: float = before - d.hp
	d.mark = 0.0
	d.hp = d.max
	g.f._gun_wait = 0.0
	tick(g, {"shoot_hit": true, "aim": Vector2(d.x, d.y)})
	for k in 20:
		tick(g, {"aim": Vector2(d.x, d.y)})
	ok(shot > 0.0 and is_equal_approx(shot, (d.max - d.hp) * 1.25), "a real bullet from player 1 into player 2's mark: %.1f against %.1f" % [shot, d.max - d.hp])
	g.sim.foes.step(DT)
	d.mark = 0.2
	for k in 10:
		g.sim.foes.step(DT)
	ok(d.mark == 0.0, "marks run out")

	# four blade items: a parry strikes everything near
	g = two(["edge", "edge", "guard", "guard"], [])
	g.d = dummy(g, "brute", Vector2(52, 50))
	var other := dummy(g, "crawler", Vector2(50, 53))
	var far := dummy(g, "crawler", Vector2(50, 58))
	other.hp = 500.0
	far.hp = 500.0
	turn(g)
	ok(other.hp < 500.0 and far.hp == 500.0 and g.sim.log.get("kit:sweep", 0) == 1, "four blade items: a parry strikes all within 4 m (%.0f taken)" % (500.0 - other.hp))
	# the sweep's own blow may stagger the one who was parried: the parry must still count, and nothing may fail (it read the attack after the sweep had cleared it)
	for kind: String in ["brute", "crawler", "warden"]:
		for start: float in [0.0, 60.0, 99.0]:
			g = two(["edge", "edge", "guard", "guard"], [])
			var hit := dummy(g, kind, Vector2(52, 50))
			hit.hp = 5000.0
			hit.max = 5000.0
			hit.posture = start
			hit.act = "attack"
			hit.act_t = 0.5
			hit.atk = Attacks.make("swipe" if kind != "warden" else "overhead", Vector2(hit.x, hit.y), PI, 7)
			var id: int = g.sim.state.foes.keys()[0]
			g.sim.foes.from_fighter(1, {"kind": "parry", "fid": id, "seq": 7})
			var want: float = Attacks.FOES[kind].parry * (Attacks.BIG if kind == "warden" else 1.0)
			ok(g.sim.log.get("kit:sweep", 0) == 1 and hit.hp < 5000.0 and (hit.act == "stagger" or hit.posture >= minf(99.0, start + want)), "four blade items, a parried %s at %d posture: swept and thrown off balance (%s, %.0f)" % [kind, int(start), hit.act, hit.posture])

	# gun: bullets pin, the pinned are slow and soft for blasts and heavies
	g = two(GUN, [], {"gun": "pistol"})
	d = dummy(g, "brute", Vector2(54, 50))
	d.hp = 5000.0
	fid = g.sim.state.foes.keys()[0]
	tick(g, {"shoot_hit": true, "aim": Vector2(d.x, d.y)})
	for k in 12:
		tick(g, {"aim": Vector2(d.x, d.y)})
	ok(d.get("pin", 0.0) > 1.0, "two gun items: a bullet pins for 2 s")
	d.pin = 0.0
	base = took(g, fid, "heavy", 2)
	d.pin = 2.0
	ok(is_equal_approx(took(g, fid, "heavy", 2), base * 1.25) and is_equal_approx(took(g, fid, "blast", 2), base * 1.25) and is_equal_approx(took(g, fid, "gun", 2), base * 1.25), "pinned: +25% from another player's heavy blows, blasts and bullets (5.7: the Gunner's own shots count too)")
	var walked := []
	for pinned: bool in [false, true]:
		var s := setup()
		s.state.fighters[1] = {"x": 60.0, "y": 50.0, "dir": 0.0, "hp": 100.0, "max": 100.0, "act": "idle", "act_t": 0.0, "down": false}
		var c := s.foes.spawn("brute", Vector2(50, 50), 0)
		for k in 45:
			if pinned:
				s.state.foes[c].pin = 1.0
			s.foes.step(DT)
		walked.append(s.state.foes[c].x - 50.0)
	ok(walked[1] > 0.5 and walked[1] < walked[0] * 0.8 and walked[1] > walked[0] * 0.6, "pinned: 30%% slower (%.1f m against %.1f m)" % [walked[1], walked[0]])

	# four gun items: a roll or a parry reloads
	g = two(["sight", "drum", "spring", "spring"], [], {"gun": "pistol"})
	for k in 3:
		g.f._gun_wait = 0.0
		tick(g, {"shoot_hit": true})
		for j in 30:
			tick(g)
	var left: int = g.c.stock.ammo
	var fired: int = g.f.mag_max - g.f.mag
	tick(g, {"roll_hit": true, "move": Vector2.UP})
	ok(fired == 3 and g.f.mag == g.f.mag_max and g.c.stock.ammo == left - (0 if Gear.free_ammo(g.c) else 3), "four gun items: a roll reloads, and a main gun does it for nothing")
	for j in 60:
		tick(g)
	g.f._gun_wait = 0.0
	tick(g, {"shoot_hit": true})
	for j in 30:
		tick(g)
	g.d = dummy(g, "brute", Vector2(52, 50))
	turn(g)
	ok(g.f.mag == g.f.mag_max, "and so does a parry")

	# blast
	g = two(["fuse"], [])
	d = dummy(g, "brute", Vector2(51.5, 50))
	d.hp = 5000.0
	tick(g, {"roll_hit": true, "move": Vector2.LEFT})
	tick(g)
	tick(g)
	var charges: Array = g.sim.state.zones.filter(func(z: Dictionary) -> bool: return z.kind == "charge")
	for k in 80:
		tick(g)
	ok(charges.size() == 1 and d.hp < 5000.0 and g.sim.log.get("boom", 0) == 1 and d.get("crack", 0.0) == 0.0, "one blast item: a roll leaves a charge that goes off a second later (%.0f)" % (5000.0 - d.hp))
	g = two(BLAST, [], {"gun": "pistol"})
	g.d = dummy(g, "brute", Vector2(52, 50))
	g.d.hp = 5000.0
	g.d.act = "idle"
	fid = g.sim.state.foes.keys()[0]
	var light := hit_for(g)
	var booms: int = g.sim.log.get("boom", 0)
	var heavy := hit_for(g, true)
	ok(booms == 0 and g.sim.log.get("boom", 0) == 1 and g.d.get("crack", 0.0) > 4.0 and heavy > light * 2.3, "two blast items: a heavy blow bursts and cracks")
	g.d.act = "roar"
	g.d.crack = 0.0
	base = took(g, fid, "melee", 2)
	g.d.crack = 5.0
	ok(is_equal_approx(took(g, fid, "melee", 2), base * 1.25) and is_equal_approx(took(g, fid, "heavy", 2), base * 1.25) and is_equal_approx(took(g, fid, "gun", 2), base * 1.25), "cracked: +25% from everything another player does")
	booms = g.sim.log.get("boom", 0)
	for k in g.f.mag_max:
		g.f._gun_wait = 0.0
		tick(g, {"shoot_hit": true, "aim": Vector2(g.d.x, g.d.y)})
		for j in 24:
			tick(g, {"aim": Vector2(g.d.x, g.d.y)})
	ok(g.f.mag == 0 and g.sim.log.get("boom", 0) == booms + 1, "the last bullet of the magazine bursts")
	g = two(["fuse", "fuse", "powder", "powder"], [])
	var pack := []
	for k in 4:
		var c: Dictionary = dummy(g, "crawler", Vector2(54 + k * 2.2, 50))
		c.hp = 10.0
		pack.append(c)
	var lone := dummy(g, "crawler", Vector2(54, 62))
	g.sim.foes.damage(g.sim.state.foes.keys()[0], 99.0, 1, 0.0, "melee")
	for k in 90:
		tick(g, {"aim": Vector2(40, 50)})
	ok(pack.all(func(c: Dictionary) -> bool: return c.act == "dead" or c.hp <= 0.0) and lone.hp > 0.0 and g.sim.log.get("boom", 0) == 4, "four blast items: a kill explodes, and the chain runs through the pack")

	# the Warden asleep
	var s := setup()
	s.state.fighters[1] = {"x": 53.0, "y": 50.0, "dir": PI, "hp": 100.0, "max": 100.0, "act": "idle", "act_t": 0.0, "down": false, "weapon": "sabre"}
	s.state.companies[1] = COMPANY.duplicate(true)
	var w := s.foes.sleep_boss("warden", Vector2(50, 50))
	var boss: Dictionary = s.state.foes[w]
	for k in 120:
		s.foes.step(DT)
	ok(boss.act == "sleep" and s.state.boss == 0 and boss.x == 50.0 and s.foes._ai[w].what == "", "a sleeping Warden notices nobody and does nothing")
	var runner := Fighter.new(1, {})
	runner.pos = Vector2(53, 50)
	ok(runner._calm(s.state.foes), "and nobody slows to a walk for him")
	s.foes.from_fighter(1, {"kind": "strike", "fid": w, "dmg": 24.0, "posture": 12.0, "heavy": false, "act": "swing1"})
	ok(boss.act == "roar" and s.state.boss == w and s.log.get("boss:wake", 0) == 1 and boss.hp < boss.max, "struck, he wakes")
	s = setup()
	w = s.foes.sleep_boss("warden", Vector2(50, 50), 0.84)
	boss = s.state.foes[w]
	ok(is_equal_approx(boss.max, 4000.0 * 0.84), "after two failed sieges he has 84% of his health")
	s.foes.step(DT)
	s.state.siege = sieged()
	s.foes.step(DT)
	ok(boss.act == "roar" and s.state.boss == w, "he wakes when the siege starts")

	# hardening
	for k in 80:
		s.foes.step(DT)
	boss.act = "idle"
	var by_how := {}
	for hardened: String in ["", "blade", "gun", "blast", "spell"]:
		s.state.siege.hard = hardened
		for how: String in ["melee", "heavy", "gun", "blast", "spell"]:
			boss.hp = boss.max
			boss.posture = 0.0
			boss.act = "idle"
			by_how[hardened + "/" + how] = s.foes.damage(w, 100.0, 1 if how != "blast" else -1, 0.0, how)
	var right := true
	for key: String in by_how:
		var parts := key.split("/")
		var want := 100.0 * Gear.HARD if Gear.FAMILY_OF[parts[1]] == parts[0] else 100.0
		right = right and is_equal_approx(by_how[key], want)
	ok(right and Gear.HARD == SimSiege.HARD, "hardened: a quarter for that family, also a mortar's blast, and 100%% for every other (%s)" % [by_how.values().slice(5, 10)])
	s.state.siege.hard = "gun"
	var crawler := s.foes.spawn("brute", Vector2(70, 50), 0)
	ok(is_equal_approx(s.foes.damage(crawler, 100.0, 1, 0.0, "gun"), 100.0), "only he is hardened, not his creatures")
	s.state.siege.hard = ""
	var roars: int = 0
	boss.act = "idle"
	s.foes._ai[w].roar_t = -99.0
	s.state.siege.warn = {"family": "blade", "at": s.foes.t + 4.0}
	s.foes.step(DT)
	roars += 1 if boss.act == "roar" else 0
	boss.act = "idle"
	s.foes.step(DT)
	ok(roars == 1 and boss.act != "roar", "he roars once when the hardening is announced")
	boss.act = "idle"
	boss.hp = boss.max
	var dealt: float = s.foes.damage(w, 3000.0, 1, 0.0, "melee")
	ok(is_equal_approx(boss.hp / boss.max, 0.66), "in a siege his second phase begins at 66%%, with the stage (%.0f dealt)" % dealt)

	# rooted: stage 2 while an anchor stands
	s = setup()
	s.state.companies[1] = COMPANY.duplicate(true)
	var me := Fighter.new(1, COMPANY)
	me.pos = Vector2(62, 50)
	s.state.fighters[1] = me.to_net()
	w = s.foes.sleep_boss("warden", Vector2(50, 50))
	boss = s.state.foes[w]
	s.state.siege = sieged("", 2, [{"id": 1, "x": 63.5, "y": 50.0, "hp": 300.0, "max": 300.0}, {"id": 2, "x": 20.0, "y": 20.0, "hp": 0.0, "max": 300.0}])
	boss.hp = boss.max * 0.3
	var used := {}
	var strayed := 0.0
	for k in 900:
		s.foes.step(DT)
		strayed = maxf(strayed, Vector2(boss.x, boss.y).distance_to(Vector2(50, 50)))
		if boss.act == "attack":
			used[boss.atk.name] = true
	ok(boss.get("rooted", false) and strayed < 0.5 and (used.has("rocks") or used.has("quake")) and not used.has("charge") and is_equal_approx(boss.hp, boss.max * 0.3), "rooted: he stays put, rains rocks and rings on those out of reach, and doesn't heal by himself (%s, strayed %.2f m, health %.3f)" % [used.keys(), strayed, boss.hp / boss.max])
	for k in 40:
		me.step(1.0 / 60.0, {"attack_hit": k == 0, "aim": Vector2(63.5, 50)}, s.state.foes, Callable())
		s.state.fighters[1] = me.to_net()
		if k % 2 == 0:
			s.foes.step(DT)
	ok(s.state.siege.anchors[0].hp < 300.0, "an anchor is struck like a nest (%.0f left)" % s.state.siege.anchors[0].hp)
	var anchor_hp: float = s.state.siege.anchors[0].hp
	Arsenal.boom(s.foes, Vector2(63.5, 51), 2.5, 50.0, 0.0, -1, "blast")
	ok(is_equal_approx(s.state.siege.anchors[0].hp, anchor_hp - 50.0), "and by a mortar's blast")
	s.state.siege.anchors[0].hp = 0.0
	for k in 300:
		s.foes.step(DT)
		strayed = maxf(strayed, Vector2(boss.x, boss.y).distance_to(Vector2(50, 50)))
	ok(not boss.get("rooted", true) and strayed > 2.0, "the last anchor broken, he walks again")

	# down in a siege
	g = two([], [])
	var cr := dummy(g, "crawler", Vector2(53, 50))
	cr.act = "idle"
	cr.act_t = 0.0
	g.sim.state.fighters.erase(2)
	g.sim.state.siege = sieged()
	var state: Dictionary = g.sim.state
	var ev := []
	g.f._state = state
	g.f._harm(999.0, 0, {}, ev)
	g.sim.state.fighters[1] = g.f.to_net()
	g.f.respawn(Vector2(10, 10))
	var hurt := 0
	for k in 240:
		for e: Dictionary in g.f.step(1.0 / 60.0, {"state": state}, state.foes, Callable(), state.zones, state.shots):
			hurt += 1 if e.kind == "hurt" else 0
		state.fighters[1] = g.f.to_net()
		if k % 2 == 0:
			g.sim.foes.step(DT)
	var cid_: int = state.foes.keys()[0]
	ok(g.f.down and g.f.act == "down" and g.f.stays_down() and g.f.pos == Vector2(50, 50), "down in a siege: nobody gets up by themselves")
	ok(hurt == 0 and g.sim.foes._ai[cid_].what != "fighter" and cr.act != "attack", "creatures leave a downed fighter alone")
	g.f.revive()
	ok(not g.f.down and is_equal_approx(g.f.hp, g.f.max_hp * 0.4) and g.f.pos == Vector2(50, 50) and g.f.act == "idle" and g.f.iframes > 0.0, "a revive gets them up where they lie, at 40% health")
	g.f._harm(999.0, 0, {}, ev)
	g.f.warp(Vector2(20, 20))
	ok(not g.f.down and g.f.pos == Vector2(20, 20) and g.f.hp == g.f.max_hp, "the host's warp wakes them at the camp, whole")
	state.siege = {}
	g.f._harm(999.0, 0, {}, ev)
	g.f.step(1.0 / 60.0, {"state": state}, state.foes, Callable())
	g.f.warp(Vector2(30, 30))
	ok(g.f.down and not g.f.stays_down() and g.f.pos == Vector2(30, 30), "outside a siege a warp only moves the body, as before")
	g.f.respawn(Vector2(10, 10))
	ok(not g.f.down and g.f.pos == Vector2(10, 10), "and death works as before")
