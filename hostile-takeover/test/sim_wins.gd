extends SceneTree
## How often does one scripted player win the siege of the Iron Hills alone? The real rules (Sim, SimSiege, Foes) and a real Fighter, driven by the
## parrying player of test/combat_test.gd, on Normal. Prints wins of n for: no mortar, one mortar as built, one mortar fully upgraded; with a sabre
## and no kit, and with the swordsman's class kit; standing by, and adapting (orders the emergency delivery when the camp runs low on shells, and
## buys the mortar's next level when the Warden hardens against blades). The camp has a guard post. The player breaks the anchors first.
## godot --headless --path . -s test/sim_wins.gd -- [fights each, 24] [only rows whose name holds this, - for all] [first seed, 1] [rations at the camp, 10]
## It checks nothing: the numbers are for whoever tunes the siege. One fight takes 3 to 8 seconds here.

const CT := preload("res://test/combat_test.gd")
const DT := 1.0 / 30.0
const EASE := "normal"
const AVERAGE := [0.06, 0.2]          # timing error in seconds and the share of attacks not answered: combat_test's "average" player
const LIMIT := 1500.0                 # seconds: a siege that long counts as lost
const CAMP_SHELLS := 40               # what a prepared camp holds when the siege starts
var camp_rations := SimSiege.CAMP_RATIONS      # what the first camp arrives with: twice back on your feet, less what mending takes
const STORE_SHELLS := 20              # and what waits in storage
const CASH := 3000.0
const GUARDS := true                  # a guard post stands at the camp: two guards hold it against the packs
const LOW := 10                       # shells at the camp: the adapting player orders the emergency delivery below this
const WALK := 5.5                     # metres a second between the camp, the lair and the anchors (no fight on the way)
const SWORD_KIT := ["edge", "edge", "guard", "guard", "plate", "plate"]
const ROWS := [
	["sabre, no mortar", -1, [], false],
	["sabre, mortar level 1", 0, [], false],
	["sabre, mortar level 1, adapting", 0, [], true],
	["sabre, mortar level 3", 2, [], false],
	["sabre, mortar level 3, adapting", 2, [], true],
	["class kit, no mortar", -1, SWORD_KIT, false],
	["class kit, mortar level 1", 0, SWORD_KIT, false],
	["class kit, mortar level 1, adapting", 0, SWORD_KIT, true],
	["class kit, mortar level 3", 2, SWORD_KIT, false],
	["class kit, mortar level 3, adapting", 2, SWORD_KIT, true]]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 and int(args[0]) > 0 else 24
	var only: String = args[1] if args.size() > 1 and args[1] != "-" else ""
	var first := int(args[2]) if args.size() > 2 else 1
	camp_rations = int(args[3]) if args.size() > 3 else camp_rations
	print("siege wins of %d, alone on %s, steel sabre and vest, the average player, %d rations at the camp (LONG %.2f, mortar every %.1f / %.1f / %.1f s, shell %d)" % [n, EASE, camp_rations, SimSiege.LONG,
		SimSiege.mortar_every(0), SimSiege.mortar_every(1), SimSiege.mortar_every(2), int(SimSiege.SHELL_DMG)])
	for row: Array in ROWS:
		if only != "" and String(row[0]).find(only) < 0:
			continue
		var wins := 0
		var time := 0.0
		var downs := 0
		var left := 0.0
		var stage := 0
		var hard := {}
		var rushes := 0
		var camps := 0
		var ups := 0
		var gap := 0.0
		var gaps := 0
		for i in n:
			var r := siege(first + i, row[1], row[2], row[3])
			wins += 1 if r.win else 0
			time += r.time
			downs += r.downs
			left += r.left
			stage += r.stage
			rushes += r.rushes
			ups += r.ups
			camps += 1 if r.camp_lost else 0
			for g: float in r.gaps:
				gap += g
				gaps += 1
			hard[r.hard] = int(hard.get(r.hard, 0)) + 1
		print("%-38s %2d/%d  %4.0f s  down %.1f times  he keeps %3.0f%%  stage %.1f  between hardenings %3.0f s  rushes %.1f  upgrades %.1f  camps wrecked %d  %s" % [row[0], wins, n, time / n, float(downs) / n, left / n * 100.0,
			float(stage) / n, gap / maxi(1, gaps), float(rushes) / n, float(ups) / n, camps, hard])
	quit(0)


func _spot(sim: Sim, cid: int, kind: String) -> Vector2i:
	var best := Vector2i(-1, -1)
	var top := -1.0
	for e: Dictionary in Checks.help_cells(sim.state, sim.world, cid, kind):
		if not e.get("land", false) and e.good > top and sim.can_build(cid, kind, e.x, e.y) == "":
			top = e.good
			best = Vector2i(e.x, e.y)
	return best


func _build(sim: Sim, pid: int, kind: String) -> int:
	var at := _spot(sim, Sim.firm(sim.state, pid), kind)
	if at.x < 0 or sim.command(pid, "build", {"kind": kind, "x": at.x, "y": at.y}) != "":
		return 0
	return sim.build_at(at.x, at.y)


func _idle(f: Fighter, aim: Vector2) -> Dictionary:
	return {"move": Vector2.ZERO, "aim": aim, "attack": false, "attack_hit": false, "guard": false, "guard_hit": false, "roll_hit": false, "flask_hit": false, "spell": 0}


## One siege. mortar: -1 none, else its level. Returns {"win","time","downs","left": his health at the end,"stage","hard": what he resisted at the end,"rushes","gaps": seconds between hardenings}
func siege(world_seed: int, mortar: int, kit: Array, adapt: bool) -> Dictionary:
	var sim := Sim.new(world_seed)
	sim.set_mode("together")
	sim.boss_hp = Fighter.EASE[EASE].boss
	var cid := sim.add_company("Acme", false, "")
	var pid := sim.add_player(cid, "Ann", "")
	var c: Dictionary = sim.state.companies[cid]
	var p: Dictionary = sim.state.players[pid]
	c.cash = 50000.0
	for id: String in ["sabre", "vest"]:
		if id not in c.owned_gear:
			c.owned_gear.append(id)
	p.weapon = "sabre"
	p.armor = "vest"
	p.kit = kit.duplicate()
	_build(sim, pid, "generator")
	var factory := _build(sim, pid, "factory")
	if factory != 0:
		sim.command(pid, "make", {"bid": factory, "good": "shell"})
	var camp := _build(sim, pid, "camp")
	var gun := _build(sim, pid, "mortar") if mortar >= 0 else 0
	if GUARDS:
		_build(sim, pid, "barracks")
	for i in maxi(0, mortar):
		sim.command(pid, "upgrade", {"bid": gun})
	if camp == 0 or (mortar >= 0 and (gun == 0 or int(sim.state.builds[gun].level) != mortar)):
		print("could not set the scene on seed %d" % world_seed)
		return {"win": false, "time": 0.0, "downs": 0, "left": 1.0, "stage": 0, "hard": "?", "rushes": 0, "ups": 0, "gaps": [], "camp_lost": false}
	sim.state.builds[camp].store["shell"] = CAMP_SHELLS
	sim.state.builds[camp].store["ration"] = camp_rations
	c.stock["shell"] = STORE_SHELLS
	c.cash = CASH
	var lair := World.lair("hills")
	var camp_at := Sim.build_pos(sim.state.builds[camp])
	var f := Fighter.new(pid, Sim.look(sim.state, pid))
	f.set_ease(EASE)
	f.pos = lair + Vector2(8, 0)
	var top_flasks := f.flasks
	var bot: RefCounted = CT.Bot.new()
	bot.skill = "good"
	bot.err = AVERAGE[0]
	bot.miss = AVERAGE[1]
	bot.f = f
	bot.rng.seed = world_seed * 31 + 1
	sim.state.fighters[pid] = f.to_net()
	for i in 6:
		sim.step(DT)
	sim.drain_events()
	sim.command(pid, "siege", {"do": "start"})
	var free := func(_at: Vector2) -> bool: return false
	var t := 0.0
	var out := {"win": false, "time": 0.0, "downs": 0, "left": 1.0, "stage": 0, "hard": "", "rushes": 0, "ups": 0, "gaps": [], "camp_lost": false}
	var was_down := false
	var rest_until := 0.0
	var beat := 0.0
	var last_hard := -1.0
	while t < LIMIT:
		t += DT
		sim.step(DT)
		for e: Dictionary in sim.drain_events():
			match e.kind:
				"warp":
					if int(e.get("pid", 0)) == pid:
						f.warp(e.at)
						rest_until = t + 21.0 if f.pos.distance_to(camp_at) < 8.0 else 0.0      # at the camp: wait for one flask
				"revive":
					if int(e.get("pid", 0)) == pid:
						f.revive(float(e.get("hp", Fighter.REVIVE_HP)))
				"camp":
					if e.get("what", "") == "mend" and int(e.get("pid", 0)) == pid and not f.down:
						f.heal(float(e.get("heal", 0.0)) * f.max_hp)
						f.flasks = mini(f.flasks + int(e.get("flask", 0)), top_flasks)
						rest_until = 0.0
				"siege":
					if e.get("what", "") == "stage":
						if adapt and gun != 0 and e.get("family", "") == "blade" and sim.state.builds.has(gun) and sim.command(pid, "upgrade", {"bid": gun}) == "":
							out.ups += 1          # blades glance off: the money goes into the mortar
						if last_hard >= 0.0:
							out.gaps.append(t - last_hard)
						last_hard = t
					elif e.get("what", "") == "won":
						out.win = true
					elif e.get("what", "") == "lost":
						out.win = false
		var g: Dictionary = sim.state.siege
		if g.is_empty() or g.get("phase", "") != "fight":
			break
		out.stage = int(g.stage)
		out.camp_lost = out.camp_lost or not sim.state.builds.has(camp)
		out.hard = String(g.hard)
		out.left = float(g.hp) / maxf(1.0, float(g.max))
		if adapt and sim.state.builds.has(camp) and gun != 0 and int(sim.state.builds[camp].store.get("shell", 0)) < LOW and SimSiege.can_rush(sim.state, pid, "shell") == "":
			if sim.command(pid, "orders", {"key": "rush", "good": "shell"}) == "":
				out.rushes += 1
		if f.down and not was_down:
			out.downs += 1
		was_down = f.down
		for sub in 2:
			var h := DT * 0.5
			beat -= h
			var inp := _drive(sim, f, bot, lair, camp_at, t < rest_until, h)
			if inp.has("walk"):               # nothing to fight on the way: just get there
				f.pos = f.pos.move_toward(inp.walk, WALK * h)
			elif inp.has("anchor") and beat <= 0.0 and f.stamina > 30.0:
				inp.attack_hit = true
				beat = 0.3
			inp.state = sim.state
			inp.ammo = int(c.stock.get("ammo", 0))
			for e: Dictionary in f.step(h, inp, sim.state.foes, free, sim.state.get("zones", []), sim.state.get("shots", [])):
				if e.kind != "fx":
					sim.fighter_event(pid, e)
		sim.state.fighters[pid] = f.to_net()
	out.time = t
	if not out.win:
		var w = sim.state.foes.get(int(sim.state.regions.hills.get("fid", 0)))
		out.left = maxf(out.left, 0.0) if w == null else out.left
	else:
		out.left = 0.0
	return out


## What the player does this instant: breaks the anchors while one stands (he regrows), fights whatever is near, else walks back to the Warden.
func _drive(sim: Sim, f: Fighter, bot: RefCounted, lair: Vector2, camp_at: Vector2, resting: bool, dt: float) -> Dictionary:
	var st := sim.state
	if f.down:
		return _idle(f, f.pos)
	var boss := int(st.siege.get("fid", 0))
	var near := INF                       # the nearest creature
	var small := INF                      # the nearest that isn't the Warden
	for fid: int in st.foes:
		var o: Dictionary = st.foes[fid]
		if o.cid == 0 and o.act != "dead" and o.act != "sleep":
			var d := f.pos.distance_to(Vector2(o.x, o.y)) - Attacks.radius_of(o)
			near = minf(near, d)
			if fid != boss:
				small = minf(small, d)
	var best := Vector2.INF
	for a: Dictionary in st.siege.get("anchors", []):
		var at := Vector2(a.x, a.y)
		if a.hp > 0.0 and (best == Vector2.INF or at.distance_to(f.pos) < best.distance_to(f.pos)):
			best = at
	if best != Vector2.INF and small > 6.0:   # the anchors come first: he is rooted and can wait
		var i := _idle(f, best)
		if f.pos.distance_to(best) > 2.6:
			i.walk = best + best.direction_to(f.pos) * 2.2
			return i
		var guard: Dictionary = bot.input(st, dt)      # still answers what he throws from where he stands
		if guard.get("roll_hit", false) or guard.get("guard_hit", false) or guard.get("guard", false) or guard.get("flask_hit", false):
			return guard
		i.anchor = true
		return i
	if near < 9.0:
		return bot.input(st, dt)
	if resting and f.flasks < 1:
		var wait := _idle(f, camp_at)
		if f.pos.distance_to(camp_at) > 4.0:
			wait.walk = camp_at + Vector2(0, 3.2)
		return wait
	var w = st.foes.get(boss)
	var to: Vector2 = Vector2(w.x, w.y) if w != null else lair
	var back := _idle(f, to)
	back.walk = to
	return back
