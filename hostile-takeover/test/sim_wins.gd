extends SceneTree
## How often does one scripted player win the siege of the Iron Hills alone? The real rules (Sim, SimSiege, Foes) and a real Fighter, driven by the
## parrying player of test/combat_test.gd, on Normal. Prints wins of n for: no mortar, one mortar as built, one mortar fully upgraded; with a sabre
## and no kit, and with the swordsman's class kit; standing by, and adapting (orders the emergency delivery when the camp runs low on shells, and
## buys the mortar's next level when the Warden hardens against blades). The camp has a guard post. The player breaks the anchors first.
## 5.8: also every class with what it starts with (Gear.STARTERS) and with all six of its items, with no mortar and with one. The Gunner keeps
## the gun in hand, parries and rolls like the others, reloads from storage and the camp, and takes the weapon out only when no round is left.
## godot --headless --path . -s test/sim_wins.gd -- [fights each, 24] [only rows whose name holds this, - for all] [first seed, 1] [rations at the camp, 10]
## A fifth word plays the heavy key as well (5.9): "first" = the blow everybody has, at three power marks; "slash", "ricochet" or "sticky" = that
## won move, on every weapon it fits, at two marks. Without it the player only makes normal blows.
## "weave_rail" (or another gun): normal blows, and that gun fired in between whenever a hit has put a bullet back.
## A sixth word gives lasting boosts (data/boons.gd): "boons" = every thing the mystery box holds, so every ceiling is reached; a number = that many draws.
## The row filter "class" plays the 24 class rows only (the table the balance is tuned on).
## It checks nothing: the numbers are for whoever tunes the siege. One fight takes 3 to 8 seconds here.

const CT := preload("res://test/combat_test.gd")
const DT := 1.0 / 30.0
const EASE := "normal"
const AVERAGE := [0.06, 0.2]          # timing error in seconds and the share of attacks not answered: combat_test's "average" player
const LIMIT := 1500.0                 # seconds: a siege that long counts as lost
const CAMP_SHELLS := 40               # what a prepared camp holds when the siege starts
var heavy := ""                        # the fifth word: how the heavy key is played, "" = never
var boons := ""                       # the sixth word
var used := 0                         # how many heavy blows were asked for, all fights of a row
var camp_rations := SimSiege.CAMP_RATIONS      # what the first camp arrives with: twice back on your feet, less what mending takes
const STORE_SHELLS := 20              # and what waits in storage
const CASH := 3000.0
const BREAK_AFTER := 10.0             # seconds it takes this player to order a breaker shell: it lands about 27 s after the hardening
const GUARDS := true                  # a guard post stands at the camp: two guards hold it against the packs
const LOW := 10                       # shells at the camp: the adapting player orders the emergency delivery below this
const WALK := 5.5                     # metres a second between the camp, the lair and the anchors (no fight on the way)
const SWORD_KIT := ["edge", "edge", "guard", "guard", "plate", "plate"]
const STORE_AMMO := 150               # rounds a Gunner has put by on top of the 48 they started with
const CAMP_AMMO := 60                 # and what the trucks have brought to the camp
const CAMP_HOLDS_AMMO := true         # false: a game from before 5.8, where the same rounds all lie in storage
const GUN_NEAR := 4.0                 # the Gunner steps back when the enemy is nearer than this
const GUN_FAR := 7.0                  # and walks up when it is further (the Warden shrugs off bullets from 12 m on)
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
	["class kit, mortar level 3, adapting", 2, SWORD_KIT, true],
	# [name, mortar, "full" or "start", adapting, class]
	["Swordsman class start, no mortar", -1, "start", false, "blade"],
	["Swordsman class start, one mortar", 0, "start", false, "blade"],
	["Swordsman class full, no mortar", -1, "full", false, "blade"],
	["Swordsman class full, one mortar", 0, "full", false, "blade"],
	["Gunner class start, no mortar", -1, "start", false, "gun"],
	["Gunner class start, one mortar", 0, "start", false, "gun"],
	["Gunner class full, no mortar", -1, "full", false, "gun"],
	["Gunner class full, one mortar", 0, "full", false, "gun"],
	["Explosives class start, no mortar", -1, "start", false, "blast"],
	["Explosives class start, one mortar", 0, "start", false, "blast"],
	["Explosives class full, no mortar", -1, "full", false, "blast"],
	["Explosives class full, one mortar", 0, "full", false, "blast"],
	["Engineer class start, no mortar", -1, "start", false, "engineer"],
	["Engineer class start, one mortar", 0, "start", false, "engineer"],
	["Engineer class full, no mortar", -1, "full", false, "engineer"],
	["Engineer class full, one mortar", 0, "full", false, "engineer"],
	["Medic class start, no mortar", -1, "start", false, "medic"],
	["Medic class start, one mortar", 0, "start", false, "medic"],
	["Medic class full, no mortar", -1, "full", false, "medic"],
	["Medic class full, one mortar", 0, "full", false, "medic"],
	["Mage class start, no mortar", -1, "start", false, "mage"],
	["Mage class start, one mortar", 0, "start", false, "mage"],
	["Mage class full, no mortar", -1, "full", false, "mage"],
	["Mage class full, one mortar", 0, "full", false, "mage"],
	# and true at the end: orders a breaker shell BREAK_AFTER seconds after each hardening ("breaker" plays these three only)
	["Swordsman breaker start, one mortar", 0, "start", false, "blade", true],
	["Gunner breaker start, one mortar", 0, "start", false, "gun", true],
	["Explosives breaker start, one mortar", 0, "start", false, "blast", true]]


func _init() -> void:
	_main()


## test/sim_party.gd, the same for several players, starts something else here
func _main() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 and int(args[0]) > 0 else 24
	var only: String = args[1] if args.size() > 1 and args[1] != "-" else ""
	var first := int(args[2]) if args.size() > 2 else 1
	camp_rations = int(args[3]) if args.size() > 3 and args[3] != "-" else camp_rations
	heavy = args[4] if args.size() > 4 and args[4] != "none" else ""
	boons = args[5] if args.size() > 5 else ""
	print("siege wins of %d, alone on %s, steel sabre and vest, the average player, %d rations at the camp (LONG %.2f, mortar every %.1f / %.1f / %.1f s, shell %d)" % [n, EASE, camp_rations, SimSiege.LONG,
		SimSiege.mortar_every(0), SimSiege.mortar_every(1), SimSiege.mortar_every(2), int(SimSiege.SHELL_DMG)])
	for row: Array in ROWS:
		if only != "" and String(row[0]).find(only) < 0:
			continue
		var wins := 0
		used = 0
		var time := 0.0
		var downs := 0
		var left := 0.0
		var stage := 0
		var hard := {}
		var rushes := 0
		var camps := 0
		var ups := 0
		var broke := 0
		var gap := 0.0
		var gaps := 0
		var ammo := 0
		for i in n:
			var r := siege(first + i, row[1], row[2], row[3], row[4] if row.size() > 4 else "", row.size() > 5 and row[5])
			ammo += r.ammo
			wins += 1 if r.win else 0
			time += r.time
			downs += r.downs
			left += r.left
			stage += r.stage
			rushes += r.rushes
			ups += r.ups
			broke += r.get("broke", 0)
			camps += 1 if r.camp_lost else 0
			for g: float in r.gaps:
				gap += g
				gaps += 1
			hard[r.hard] = int(hard.get(r.hard, 0)) + 1
		print("%-38s %2d/%d  %4.0f s  down %.1f times  he keeps %3.0f%%  stage %.1f  between hardenings %3.0f s  rushes %.1f  upgrades %.1f  camps wrecked %d  rounds %d  heavy %.0f  breakers %.1f  %s" % [row[0], wins, n, time / n, float(downs) / n, left / n * 100.0,
			float(stage) / n, gap / maxi(1, gaps), float(rushes) / n, float(ups) / n, camps, ammo / n, float(used) / n, float(broke) / n, hard])
	quit(0)


## test/deck_siege.gd puts cards on the player here
func _ready_player(_sim: Sim, _pid: int) -> void:
	pass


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
## kit: the items carried, or with a class "start" (what Gear.STARTERS hands out) or "full" (two of each of its three items).
func siege(world_seed: int, mortar: int, kit: Variant, adapt: bool, klass := "", breaks := false) -> Dictionary:
	var sim := Sim.new(world_seed)
	sim.set_mode("together")
	Sim.Raid.take(sim)                    # 5.12: the ore depot is theirs already, so camps can be set
	sim.boss_hp = Fighter.EASE[EASE].boss
	var cid := sim.add_company("Acme", false, "")
	var pid := sim.add_player(cid, "Ann", "", klass)
	var c: Dictionary = sim.state.companies[cid]
	var p: Dictionary = sim.state.players[pid]
	c.cash = 50000.0
	for id: String in (["vest"] if klass != "" else ["sabre", "vest"]):
		if id not in c.owned_gear:
			c.owned_gear.append(id)
	p.armor = "vest"
	if klass == "":
		p.weapon = "sabre"
		p.kit = kit.duplicate()
	elif kit is String and kit == "full":
		p.kit = []
		for id: String in Gear.KIT:
			if Gear.KIT[id].family == klass:
				p.kit.append_array([id, id])
	if boons == "boons":
		for id: String in Boons.BOX:
			Boons.give(p, "box", id, Boons.BOX[id].tier)
	else:
		var luck := RandomNumberGenerator.new()
		luck.seed = world_seed * 7 + 3
		for i in int(boons):
			var d: Dictionary = Sim.Box.draw(Sim.look(sim.state, pid), "warden", luck.randf(), luck.randf())
			Boons.give(p, "box", d.id, d.tier)
	_ready_player(sim, pid)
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
		return {"win": false, "time": 0.0, "downs": 0, "left": 1.0, "stage": 0, "hard": "?", "rushes": 0, "ups": 0, "gaps": [], "camp_lost": false, "ammo": 0}
	sim.state.builds[camp].store["shell"] = CAMP_SHELLS
	sim.state.builds[camp].store["ration"] = camp_rations
	c.stock["shell"] = STORE_SHELLS
	if klass != "" and Gear.main_hand(klass) == "gun":
		c.stock["ammo"] = int(c.stock.get("ammo", 0)) + STORE_AMMO + (0 if CAMP_HOLDS_AMMO else CAMP_AMMO)
		if CAMP_HOLDS_AMMO:
			sim.state.builds[camp].store["ammo"] = CAMP_AMMO
	c.cash = CASH
	if heavy.begins_with("weave"):        # "weave_rail": the blade in hand, and the gun fired between blows whenever a hit has loaded it
		p["gun"] = heavy.trim_prefix("weave_")
		if p.gun not in c.owned_gear:
			c.owned_gear.append(p.gun)
	elif heavy != "" and heavy != "first":
		p["moves"] = [heavy]
		p["move_on"] = {}
		for id: String in [String(p.weapon), String(p.gun)]:
			if Fighter.Specials.fits(heavy, id):
				p.move_on[id] = heavy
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
	var out := {"win": false, "broke": 0, "time": 0.0, "downs": 0, "left": 1.0, "stage": 0, "hard": "", "rushes": 0, "ups": 0, "gaps": [], "camp_lost": false, "ammo": 0}
	var ammo0 := _rounds(sim, pid)
	var was_down := false
	var rest_until := 0.0
	var beat := 0.0
	var last_hard := -1.0
	while t < LIMIT:
		t += DT
		sim.step(DT)
		for e: Dictionary in sim.drain_events():
			if heavy != "" and int(e.get("pid", 0)) == pid:      # as main.gd passes them on
				if e.kind == "foe_hit" and (e.get("how", "") == "gun" or e.has("fired")) and not e.has("lvl") and not e.has("beam"):
					f.shot_landed()
				elif e.kind == "foe_hit" and e.has("special") or e.kind == "move" and e.get("what", "") == "stick_burst" and int(e.get("hit", 0)) > 0:
					f.special_landed()
			if e.kind == "foe_hit" and f.own_id != "" and e.get("item", "") == f.own_id and int(e.get("pid", 0)) == pid and not e.has("plain"):
				f.own_landed()               # 6.3
			if e.kind == "move" and e.get("what", "") == "load" and int(e.get("pid", 0)) == pid:
				f.loaded(String(e.gun))      # 5.10
			elif e.kind in ["move", "card"] and e.has("for"):
				f.helped(e)                  # 6.1, and what a card gives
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
		if breaks and g.hard != "" and t - last_hard >= BREAK_AFTER and SimSiege.can_breaker(sim.state, pid) == "" and sim.command(pid, "orders", {"key": "breaker"}) == "":
			out.broke += 1
		if f.down and not was_down:
			out.downs += 1
		was_down = f.down
		for sub in 2:
			var h := DT * 0.5
			beat -= h
			var inp := _drive(sim, f, bot, lair, camp_at, t < rest_until, h, klass != "" and Gear.main_hand(klass) == "gun")
			if inp.has("walk"):               # nothing to fight on the way: just get there
				f.pos = f.pos.move_toward(inp.walk, WALK * h)
			elif inp.has("anchor") and beat <= 0.0 and f.stamina > 30.0:
				inp.attack_hit = true
				beat = 0.3
			if heavy.begins_with("weave"):
				if f.mag > 0 and not inp.has("walk") and not inp.has("anchor") and (inp.get("attack_hit", false) or inp.get("attack", false)):
					inp.attack = false
					inp.attack_hit = false
					inp.shoot = true
					inp.shoot_hit = true
					used += 1
			elif heavy != "" and f.level() >= (Fighter.POWER_MAX if heavy == "first" else 2) and not inp.has("walk") and not inp.has("anchor") and (inp.get("attack_hit", false) or inp.get("attack", false)):
				inp.attack = false
				inp.attack_hit = false
				inp.heavy = true
				inp.heavy_hit = true
				used += 1
			inp.state = sim.state
			inp.ammo = _rounds(sim, pid)
			for e: Dictionary in f.step(h, inp, sim.state.foes, free, sim.state.get("zones", []), sim.state.get("shots", [])):
				if e.kind != "fx":
					sim.fighter_event(pid, e)
		sim.state.fighters[pid] = f.to_net()
	out.time = t
	out.ammo = ammo0 - _rounds(sim, pid)
	if not out.win:
		var w = sim.state.foes.get(int(sim.state.regions.hills.get("fid", 0)))
		out.left = maxf(out.left, 0.0) if w == null else out.left
	else:
		out.left = 0.0
	return out


## What the player does this instant: breaks the anchors while one stands (he regrows), fights whatever is near, else walks back to the Warden.
func _drive(sim: Sim, f: Fighter, bot: RefCounted, lair: Vector2, camp_at: Vector2, resting: bool, dt: float, gunner := false) -> Dictionary:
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
	if gunner and near < 13.0 and (f.mag > 0 or _rounds(sim, f.pid) > 0):
		return _gunner(sim, f, bot, near, dt)
	if gunner and f.hand == "gun" and near < 9.0:      # not a round left: the weapon comes out
		var swap: Dictionary = bot.input(st, dt)
		swap.swap_hit = true
		return swap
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


## The rounds this player can still load: storage, and the camp's crate while they are in the hills
func _rounds(sim: Sim, pid: int) -> int:
	return SimSiege.ammo_for(sim.state, pid)


## The Gunner: answers blows as the others do (the parrying player), and in between keeps the gun up, holds the trigger from 4 to 7 m and reloads.
func _gunner(sim: Sim, f: Fighter, bot: RefCounted, near: float, dt: float) -> Dictionary:
	var i: Dictionary = bot.input(sim.state, dt)
	if i.get("guard", false) or i.get("guard_hit", false) or i.get("roll_hit", false) or i.get("flask_hit", false) or i.get("ult_hit", false) or i.get("tap") != null or not f.stage.is_empty() or f.act == "sheathe":
		return i
	i.attack_hit = false
	i.heavy = false
	i.heavy_hit = false
	if f.hand != "gun":
		i.swap_hit = true
		return i
	var to: Vector2 = (Vector2(i.aim) - f.pos).normalized()
	if f.hp >= 42.0 or f.flasks <= 0:      # (hurt, the parrying player already backs off to drink)
		i.move = to if near > GUN_FAR else (-to if near < GUN_NEAR else Vector2.ZERO)
	if f.mag > 0:
		i.attack = true
	elif f.reload_left <= 0.0:
		i.reload_hit = true
	return i
