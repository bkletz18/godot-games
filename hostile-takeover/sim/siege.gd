class_name SimSiege
extends RefCounted
## Together: one shared company takes the Iron Hills from the Warden in a live siege. He sleeps in his lair until somebody starts it, hardens twice
## against whatever hurt him most, and takes ground back when the company gives up. The siege camp, its mortars, the supply trucks and the kit are here too.
## state.regions {"farm": {"held": "ours"}, "hills": {"held": "boss"|"ours", "fails": int, "fid": the Warden's creature or 0}}
## state.siege {} or {"region","phase": "fight"|"lost","t0","stage": 0..2,"fid","hp","max","weak","dealt": {family: n},"hard": family or "","warn": {} or {"family","at"},
##   "anchors": [{"id","x","y","hp","max"}],"camp": bid or 0,"until","empty": seconds nobody has stood at the lair,"down": {pid: {"hold" 0..1,"by","wake"}},"stats": {pid: {...}},
##   "armor": 0,"armor_max": 0 (not used)}
## hid.siege holds the host's own bookkeeping. All numbers are first guesses.

const REGION := "hills"
const START_REACH := 20.0             # metres from the lair from where a player may start it
const STAGES := [0.66, 0.33]          # of his health: where he hardens
const WARN := 4.0                     # seconds between the roar and the hardening
const HARD := 0.25                    # what the family he hardened against still does (0.45 before the breaker shell). The same number as Gear.HARD
const FAMILIES := ["blade", "gun", "blast", "spell"]
const HOW := {"melee": "blade", "heavy": "blade", "gun": "gun", "blast": "blast", "spell": "spell"}      # a blow's "how" -> its family. Anything else isn't counted
const LINES := {"blade": "He's hardening against blades", "gun": "He's hardening against bullets", "blast": "He's hardening against blasts", "spell": "He's hardening against spells", "": "He's shedding his old skin"}
const ANCHORS := 3
const ANCHOR_HP := 420.0
const ANCHOR_NEAR := 25.0             # metres from the lair: the places are World.anchor_spots
const ANCHOR_FAR := 35.0
const REGROW := 0.006                 # of his health a second while an anchor stands
const REGROW_TOP := 0.5               # and no further than this
const STORE_CAP := 40                 # shells and rations a camp holds, each
const KIT_CAP := 4                    # of each kit item
const MORTAR_EVERY := 4.0
const MORTAR_RANGE := 70.0
const SHELL_DMG := 30.0               # 7.5 a second (54 before the breaker shell: a mortar alone carried the siege, so ordering one was never worth it)
const SHELL_R := 3.5                  # metres of blast
const SHELL_SPEED := 22.0             # metres a second through the air, 1 to 3 seconds in all
const SHELL_HOMES := 7.0              # the Warden is still hit when he walked this far from where it was aimed
const PACK_FIRST := 25.0              # seconds into the siege
const PACK_EVERY := [90.0, 90.0, 70.0]      # by stage (60, 60, 45 before the siege got three times longer)
const PACK_POWER := [2.5, 3.5, 5.0]   # by stage, in SimAnger.POWER; half as much again for each more fighter
const PACK_MOST := 10                 # of theirs on their feet at once
## More hands, more to do at once (six players). One or two players: none of this.
const TWO_WAYS := 3                   # from this many players a pack is split: half for the camp, half for the road
const BIG_TEAM := 5                   # from this many: PACK_MOST_BIG, and the anchors must fall together
const PACK_MOST_BIG := 16
const ANCHOR_WITHIN := 15.0           # seconds from the first anchor down to the last, or what fell comes back
const ANCHOR_BACK := 0.5              # with this much of its health
const PACK_FROM := 16.0               # metres from the camp or the truck where a pack gathers
const PACK_CLEAR := 31.0              # and never this near the lair: the arena (Foes.ARENA, 26 m) and a little
const PACK_POOL := [{"crawler": 1.0, "spitter": 0.5}, {"crawler": 1.0, "spitter": 0.6, "stalker": 0.5}, {"crawler": 1.0, "spitter": 0.6, "stalker": 0.6, "brute": 0.4}]
const REVIVE_REACH := 2.0
const REVIVE_HOLD := 3.0              # seconds the use key is held
const FALLEN_WAIT := 20.0             # seconds a friend has to get there, outside a siege
const FALLEN_FAR := 60.0              # metres: a friend further away than this is no help
const REVIVE_HP := 0.4
const WAKE_CAMP := 20.0               # seconds down before waking at the camp
const WAKE_COST := 5                  # rations
const WAKE_HQ := 15.0                 # with nobody left on their feet: sooner than a siege without anybody is lost
const LOST_REACH := 60.0              # nobody on their feet this near the lair
const LOST_AFTER := 20.0              # for this long: the siege is lost
const REGROUP := 120.0
const WEAKER := 0.08                  # each lost siege
const WEAKEST := 0.24
const MEND_REACH := 10.0              # a camp with rations looks after fighters this near
const MEND_EVERY := 20.0              # one ration: a flask and some health
const MEND_HEAL := 0.35               # of full health
const KIT_REACH := 12.0               # from headquarters or the camp
const KIT_SLOTS := 6
const KIT_SAME := 2
const KIT_FAR := "Items are handed out and put back at headquarters and at the siege camp"
const KLASS_FAR := "You can change class at headquarters. Walk there first"
const KIT_ORDER_WAIT := 180.0         # seconds after a class item was made by which its order is closed, wherever the item went
## The headquarters cannon and the ride between the camp and headquarters (version 5.1). All first guesses
const CANNON_SHELLS := 4              # from the company's storage, each shot
const CANNON_RELOAD := 8.0            # seconds, shared by the whole company
const CANNON_FLIGHT := 5.0            # seconds from the shot to the landing: everybody sees where
const CANNON_DMG := 240.0             # four mortar shells in one
const CANNON_R := 7.0                 # metres of blast: twice a mortar's
const CANNON_REACH := 12.0            # from headquarters, to man it
const CANNON_HOLDS := 30.0            # the siege isn't given up for this long after a shot
## 5.14: calls. A fighter points at a target and the cannon at home hits it
const CANNON_AUTO := 16.0             # seconds from any shot until the cannon answers a call by itself, with nobody at it
const CANNON_FAR := 240.0             # metres it reaches from headquarters
const CANNON_CAMP := 70.0             # and round the siege camp or a captured base
const CANNON_EYES := 45.0             # a standing fighter or a building of the company has to be this near the spot
const CALL_TIME := 120.0              # seconds a call waits for its shot
const CALL_EACH := 4                  # calls of one player that wait at once: a wall takes four. One more takes the place of the oldest
const CALL_SNAP := 3.5                # metres from an enemy that still mean it
const NEST_FLOOR := 0.25              # of a nest's health: shells do no more after that, a fighter finishes it
const RIDE_REACH := 10.0              # from the camp, to ride home (headquarters: CANNON_REACH)
const RIDE_TIME := 3.0                # seconds of standing still
const RIDE_SLACK := 0.8               # metres: more than this is walking off
const ROAD_KEPT := 12.0               # a kill this near a truck keeps the road
const KEPT_FOR := 90.0                # and counts for what reaches the camp this long
## Pace: a shared company starts with this, so the first factory (about minute 10) has shells and a kit item out at once and oil can wait
const SUPPLIES := {"steel": 30, "fuel": 24, "bread": 16}
const START_MORE := 600.0             # dollars on top of Defs.START_CASH
const CAMP_SHELLS := 8                # the first camp of a venture arrives with these, so the first mortar has something to fire
const AMMO_CAP := 120                 # rounds a camp holds (three trucks of it would leave no room for shells)
const CAMP_AMMO := 60                 # the first camp arrives with these when somebody in the company carries a gun
const AMMO_HOME := 24                 # rounds the trucks leave in storage, for a fight away from the hills
const BLADE_LETTER := "blade_offer"    # the letter (SimLetters) sent once after a company's first siege
const CAMP_RATIONS := 10              # and with these: twice back on your feet. Without any, one death alone ends the siege
const QUIET_SKIPS := 0.5              # with Quiet machines: this share of the packs that would go for the trucks stay home
const TEXT_MOST := 40                 # letters: every line an event shows fits the screen (test/sim_siege.gd checks them)
## Version 5.3: a longer siege, one mortar with levels, the emergency delivery. All first guesses
const LONG := 3.0                     # his health in a siege, against a boss met any other way: each stage outlasts one factory answer
const KEEP_SHARE := 0.25              # at the second hardening another family counts as used from this share of the stage's damage
const MORTAR_TOP := 2                 # levels above the first, as for other buildings
const MORTAR_FASTER := 0.4            # each level fires this much faster (the same as Sim.LEVEL_SPEED, so the panel's "Works 40% faster" is true)
const MORTAR_UP := [480, 900]         # dollars for level 2 and level 3
const RUSH_COST := 500                # dollars for one emergency delivery
const RUSH_TIME := 15.0               # seconds from the order to the camp
const RUSH_COOL := 75.0               # seconds until the next one may be ordered
const RUSH_LOAD := 30                 # goods it carries: one small truck's worth
## The breaker shell: ordered once he has hardened, for that hardening only. It comes like an emergency delivery (but has no wait of its own) and the mortar fires it
const BREAKER_COST := 500
const BREAKER_TIME := 15.0            # seconds from the order to the camp
const BREAKER_AMMO := 60              # rounds the same truck leaves at the camp: a Gunner lives on them, for the others they are spare
const BREAKER_STAGGER := 4.0          # seconds he stands open after it
const DRY_LONG := 30.0                # a mortar out of shells for this long in a lost siege: that is what would have helped
const CAMP_HOLDS := 16.0              # somebody on their feet this near the camp also holds the siege
const ESCORTS := ["camp", "road", "me"]
const ORDERS := {"supply": true, "escort": "camp", "auto_shells": true}
const STATS := ["dmg", "parries", "shells", "hauled", "revives", "built"]
const SHRUGS := {"blade": "blades", "gun": "bullets", "blast": "blasts", "spell": "spells"}
const KEEPS := {"blade": "He still shrugs off blades", "gun": "He still shrugs off bullets", "blast": "He still shrugs off blasts", "spell": "He still shrugs off spells"}
## What a shared company can't do: rivals, shares, the council and bosses woken for money are for "versus"
const NOT_TOGETHER := ["wake", "propose", "vote", "raid", "truce", "lend", "accept_loan", "gift", "shares_buy", "shares_sell", "short", "cover", "buyout_free", "bid"]


static func regions() -> Dictionary:
	return {"farm": {"held": "ours"}, REGION: {"held": "boss", "fails": 0, "fid": 0}}


## Is a siege being fought right now? Works on a guest's state.
static func on(state: Dictionary) -> bool:
	return state.get("siege", {}).get("phase", "") == "fight"


static func _h(sim: Sim) -> Dictionary:
	return sim.hid.get_or_add("siege", {"pack": [], "pack_at": 0.0, "down": {}, "kept": {}, "auto": {}, "mend": {}, "shells": [], "acc": 0.0})


## The one company of a shared game.
static func _cid(sim: Sim) -> int:
	return sim.state.companies.keys().min() if not sim.state.companies.is_empty() else 0


## Does the fighting code look after the sleeper itself (Foes.sleep_boss: asleep, woken by a blow, walking home, hardening, "tough")?
## Without it everything is done here, more roughly.
static func _theirs(sim: Sim) -> bool:
	return sim.foes != null and sim.foes.has_method("sleep_boss")


static func _warden(sim: Sim) -> Variant:
	return sim.state.foes.get(int(sim.state.regions.get(REGION, {}).get("fid", 0)))


static func weak(state: Dictionary) -> float:
	return minf(WEAKEST, WEAKER * int(state.get("regions", {}).get(REGION, {}).get("fails", 0)))


## How much of a boss's usual health the Warden has in a siege: more, so the factory has time to answer, and less for each siege that was lost.
static func tough(state: Dictionary) -> float:
	return LONG * (1.0 - weak(state))


# ---------------------------------------------------------------- every step

static func step(sim: Sim, dt: float) -> void:
	var s := sim.state
	if sim.hid.get("practice", false) or s.companies.is_empty() or not s.regions.has(REGION):
		return
	var h := _h(sim)
	_sleeper(sim)
	h.acc += dt
	if sim._tick % 3 != 0:
		return
	var part: float = h.acc
	h.acc = 0.0
	var cid := _cid(sim)
	_kit_orders(sim)
	_mortars(sim, part)
	_shells(sim)
	_cannon(sim)
	_rides(sim)
	_fallen(sim, cid, part)
	_rushes(sim)
	Sim.Raid.step(sim, part)
	Sim.Spoils.step(sim, part)
	if sim._tick % 30 == 9:
		_mend(sim, cid)
		_escort(sim, cid)
	if s.siege.is_empty():
		return
	if s.siege.phase == "lost":
		if s.t >= s.siege.until:
			s.siege = {}
			sim.emit_event({"kind": "siege", "what": "ready", "at": World.lair(REGION), "text": "The Warden sleeps. Try the hills again"})
		return
	_fight(sim, cid, part)


## The Warden sleeps in his lair until a siege starts: there from the first step, whole, and harmless.
static func _sleeper(sim: Sim) -> void:
	var s := sim.state
	var r: Dictionary = s.regions[REGION]
	if sim.foes == null or r.held != "boss" or on(s):
		return
	var f = s.foes.get(int(r.get("fid", 0)))
	var lair := World.lair(REGION)
	if f == null or f.act == "dead":
		var fid: int = sim.foes.sleep_boss("warden", lair, tough(s)) if _theirs(sim) else sim.foes.spawn("warden", lair, 0)
		if fid == 0:
			return
		f = s.foes[fid]
		if not _theirs(sim):
			f.max *= sim.boss_hp * LONG
		r.fid = fid
	if _theirs(sim):
		return
	f.act = "sleep"
	f.atk = {}
	f.x = lair.x
	f.y = lair.y
	f.hp = f.max
	f.posture = 0.0
	f.stag = 0.0
	f.home = lair


# ---------------------------------------------------------------- starting

## "" = this player may start the siege now. Works on a guest's state.
static func can_start(state: Dictionary, pid: int) -> String:
	if not Sim.together(state) or not state.get("regions", {}).has(REGION):
		return "Not in this mode"
	if state.regions[REGION].held != "boss":
		return "The Iron Hills are yours already"
	var g: Dictionary = state.get("siege", {})
	if g.get("phase", "") == "fight":
		return "The siege is on"
	if g.get("phase", "") == "lost":
		return "Regroup first: %d seconds" % ceili(g.until - state.t)
	if not state.foes.has(int(state.regions[REGION].get("fid", 0))):
		return "The lair is empty"
	var f = state.fighters.get(pid)
	if not f is Dictionary or f.get("down", false) or Vector2(f.x, f.y).distance_to(World.lair(REGION)) > START_REACH:
		return "Go to the lair first: within %d m of it" % int(START_REACH)
	return ""


## After a load. A siege that was being fought has nobody at the lair and no fighting code yet: instead of losing it 20 s later, the Warden lies down
## again and the siege waits (regions.hills.resume) from the start of the stage it had reached. Nothing is lost and no failure is counted.
static func loaded(sim: Sim) -> void:
	var s := sim.state
	if s.get("cannon") is Dictionary:
		s.cannon.erase("calls")            # nobody is out there any more to see where they go
	if s.regions.has(REGION) and not s.companies.is_empty():
		one_mortar(sim)
		var w = _warden(sim)                  # a sleeper saved before the siege got longer gets the health he has now
		if w != null and w.has("tough") and s.siege.get("phase", "") != "fight" and float(w.tough) > 0.0 and not is_equal_approx(float(w.tough), tough(s)):
			var k: float = tough(s) / float(w.tough)
			w.max *= k
			w.hp *= k
			w.tough = tough(s)
	if not s.regions.has(REGION) or s.companies.is_empty() or not s.siege is Dictionary or s.siege.get("phase", "") != "fight":
		return
	var g: Dictionary = s.siege
	var cid := _cid(sim)
	var h := _h(sim)
	h.down = {}                           # nobody is on the ground in a game that was just opened
	for k: String in ["anchors", "down", "warn", "hard", "fid"]:
		if not g.has(k):
			g[k] = {"anchors": [], "down": {}, "warn": {}, "hard": "", "fid": 0}[k]
	var stage := clampi(int(g.get("stage", 0)), 0, STAGES.size())
	var hard := String(g.hard)
	var keep := {"stage": stage, "hard": hard if hard in FAMILIES else "", "stats": g.get("stats", {}), "fought": maxf(0.0, s.t - float(g.get("t0", s.t))), "t": s.t}
	_clear(sim, cid)
	for fid: int in s.foes.keys():            # he and whatever came with him are gone: _sleeper lays a whole one down
		var f: Dictionary = s.foes[fid]
		if fid == int(g.fid) or fid == int(s.regions[REGION].get("fid", 0)) or (int(f.get("cid", 0)) == 0 and World.lair(REGION).distance_to(Vector2(f.x, f.y)) <= LOST_REACH and f.get("hp", 1.0) <= 0.0):
			s.foes.erase(fid)
	s.regions[REGION].fid = 0
	s.regions[REGION].resume = keep
	s.boss = 0
	s.siege = {}
	sim.emit_event({"kind": "siege", "what": "paused", "stage": stage, "family": keep.hard, "at": World.lair(REGION), "text": "The siege waits for you at stage %d" % (stage + 1)})


## The siege that waits after a load: {} or {"stage","hard","stats","fought","t"}. Works on a guest's state.
static func waiting(state: Dictionary) -> Dictionary:
	var r: Variant = state.get("regions", {}).get(REGION, {}).get("resume", {})
	return r if r is Dictionary else {}


## The same as next_step, as a word: "factory" | "depot" | "camp" | "mortar" | "start" | "fight" | "regroup" | "won" | "". Works on a guest's state.
static func step_id(state: Dictionary, cid: int) -> String:
	if not Sim.together(state) or not state.get("regions", {}).has(REGION) or not state.companies.has(cid):
		return ""
	if state.regions[REGION].held != "boss":
		return "won"
	var phase := String(state.get("siege", {}).get("phase", ""))
	if phase != "":
		return "regroup" if phase == "lost" else "fight"
	if not waiting(state).is_empty():     # a siege that waits after a load comes before everything else
		return "start"
	var has := {}
	for b: Dictionary in state.builds.values():
		if b.cid == cid:
			has[b.kind] = true
	for kind: String in ["factory", "camp", "mortar"]:
		if kind == "camp" and Sim.Raid.needed(state) and not has.has("camp"):
			return "depot"
		if not has.has(kind):
			return kind
	return "start"


## The next sensible thing to do about the hills, in one line, for the venture panel. Works on a guest's state.
static func next_step(state: Dictionary, cid: int) -> String:
	if not Sim.together(state) or not state.get("regions", {}).has(REGION) or not state.companies.has(cid):
		return ""
	if state.regions[REGION].held != "boss":
		return "The Iron Hills are yours"
	var g: Dictionary = state.get("siege", {})
	if g.get("phase", "") == "lost":
		return "Regroup: the Warden can be tried again in %d seconds" % ceili(maxf(0.0, g.until - state.t))
	if g.get("phase", "") == "fight":
		if not g.warn.is_empty():
			return LINES[g.warn.family]
		if not g.anchors.is_empty():
			return "Break his anchors: he regrows while one stands"
		return "He shrugs off %s: bring something else" % SHRUGS[g.hard] if g.hard != "" else "Bring him down to two thirds"
	match step_id(state, cid):            # three steps to the first siege: shells and kit are part of the factory
		"factory": return "Place your free factory. It makes shells and kit" if Sim.Crew.has_free(state, cid, "factory") else "Build a factory. It makes shells and kit"
		"depot":
			if Sim.Raid.base(state).get("t0", 0.0) > 0.0:
				return "Take the ore depot: %s" % Sim.Raid.line(state).to_lower()
			return "Raid the ore depot. Mortar and cannon open its walls"
		"camp":
			return "Set a siege camp in the hills, %d to %d m from the lair" % [int(Checks.CAMP_NEAR), int(Checks.CAMP_FAR)]
		"mortar": return "Put a mortar by the camp"
	if not waiting(state).is_empty():
		return "Go to the lair and carry on the siege"
	return "Go to the lair and start the siege"


static func command(sim: Sim, pid: int, args: Dictionary) -> String:
	var what := Sim.word(args, "do")
	if what == "start" or args.has("start"):
		var no := can_start(sim.state, pid)
		if no == "":
			start(sim, pid)
		return no
	if what == "retreat" or args.has("retreat"):
		if not on(sim.state):
			return "There is no siege to call off"
		_lost(sim, "retreat", pid)
		return ""
	return "Start or retreat?"


static func start(sim: Sim, pid: int) -> void:
	var s := sim.state
	var f = _warden(sim)
	if f == null or not s.siege.is_empty() or s.regions[REGION].held != "boss":
		return
	var cid := Sim.firm(s, pid) if pid > 0 else _cid(sim)
	var lair := World.lair(REGION)
	s.siege = {"region": REGION, "phase": "fight", "t0": s.t, "stage": 0, "fid": int(s.regions[REGION].fid), "hp": f.hp, "max": f.max, "weak": weak(s),
		"dealt": {}, "hard": "", "warn": {}, "anchors": [], "camp": Checks.camp_bid(s, cid), "until": 0.0, "empty": 0.0, "down": {}, "stats": {}, "armor": 0.0, "armor_max": 0.0, "breaker": {}}
	var h := _h(sim)
	h.dry = 0.0
	h.pack = []
	h.pack_at = s.t + PACK_FIRST
	h.down = {}
	h.kept = {}
	h.shells = []
	for p: int in Sim.crew(s, cid):
		_stats(sim, p)
	f.hp = f.max
	f.dealt = {}
	f.phase = 1
	var back: Dictionary = s.regions[REGION].get("resume", {})
	s.regions[REGION].erase("resume")
	var again := int(back.get("stage", 0))
	if not back.is_empty():               # a siege that was saved in the middle carries on from the start of its stage (see loaded)
		var g: Dictionary = s.siege
		g.t0 = s.t - float(back.get("fought", 0.0))
		if back.get("stats") is Dictionary:
			for p: Variant in back.stats:
				if s.players.has(int(p)) and back.stats[p] is Dictionary:
					g.stats[int(p)] = back.stats[p]
		if again >= 1 and again <= STAGES.size():
			g.stage = again
			g.hard = String(back.get("hard", "")) if String(back.get("hard", "")) in FAMILIES else ""
			f.hp = f.max * float(STAGES[again - 1])
			f.phase = again + 1
			g.hp = f.hp
			if again == 2:
				_raise(sim)
	if back.is_empty() and Sim.Work.has(s, "thick"):      # the work order: his hide is hard from the start
		s.siege.hard = String(s.work.family)
	if not _theirs(sim):                  # otherwise he wakes by himself in the fighting's next step
		f.atk = {}
		f.act = "roar"
		f.act_t = 0.0
		s.boss = int(s.siege.fid)
		s.boss_kind = "warden"
	var who: String = sim.who(pid) if pid > 0 else s.companies[cid].name
	sim.news("%s has woken the Warden. The siege of the Iron Hills is on" % who)
	sim.emit_event({"kind": "siege", "what": "start", "stage": int(s.siege.stage), "family": String(s.siege.hard), "at": lair, "pid": pid, "cid": cid, "resumed": not back.is_empty(),
		"text": "The siege of the Iron Hills has begun" if back.is_empty() else "The siege carries on from stage %d" % (int(s.siege.stage) + 1)})


## A player's line in the siege's tally, made when first needed. "built" starts with what they put up round the camp before it began.
static func _stats(sim: Sim, pid: int) -> Dictionary:
	var all: Dictionary = sim.state.siege.stats
	if not all.has(pid):
		var line := {}
		for k: String in STATS:
			line[k] = 0.0
		var cid := Sim.firm(sim.state, pid)
		var camp := Checks.camp_at(sim.state, cid)
		for b: Dictionary in sim.state.builds.values():
			if int(b.get("by", 0)) == pid and b.cid == cid and camp != Vector2.INF and Sim.build_pos(b).distance_to(camp) <= Checks.CAMP_GROUND + 2.0:
				line.built += 1.0
		all[pid] = line
	return all[pid]


## Adds to a player's tally: this siege's, and their own for good.
static func count(sim: Sim, pid: int, key: String, n: float) -> void:
	if pid <= 0 or not sim.state.players.has(pid) or not on(sim.state):
		return
	_stats(sim, pid)[key] += n
	var mine: Dictionary = sim.state.players[pid].stats
	mine[key] = float(mine.get(key, 0.0)) + n


## Sim.command tells us what went up: who built it is remembered for the tally.
static func built(sim: Sim, pid: int, kind: String, bid: int) -> void:
	var s := sim.state
	if not Sim.together(s):
		return
	var b = s.builds.get(bid)
	if on(s):
		_stats(sim, pid)                  # before it is theirs, so it isn't counted twice
	if b != null:
		b.by = pid
	var cid := Sim.firm(s, pid)
	var camp := Checks.camp_at(s, cid)
	if kind == "camp":
		if not s.siege.is_empty():
			s.siege.camp = bid
		if b != null:
			Sim.Raid.mortar_to(sim, cid, Sim.build_pos(b))      # 5.14: the one that stood at the depot comes along
		count(sim, pid, "built", 1.0)
		var r: Dictionary = s.regions[REGION]
		if b != null and int(r.get("camps", 0)) == 0:      # the first one comes with a few shells
			b.store["shell"] = mini(CAMP_SHELLS / 2 if Sim.Work.has(s, "short") else CAMP_SHELLS, cap("shell"))
			b.store["ration"] = mini(CAMP_RATIONS, cap("ration"))
			for q: int in Sim.crew(s, cid):       # and rounds, when somebody carries a gun
				if String(Gear.held(Sim.look(s, q)).gun) != "":
					b.store["ammo"] = mini(CAMP_AMMO, cap("ammo"))
		r.camps = int(r.get("camps", 0)) + 1
	elif kind in Checks.ON_CAMP and camp != Vector2.INF and (b == null or Sim.build_pos(b).distance_to(camp) <= Checks.CAMP_GROUND + 2.0):
		count(sim, pid, "built", 1.0)


# ---------------------------------------------------------------- what the fighting reports

## Every event passes through here (Sim.emit_event), after SimAnger has paid out.
static func saw(sim: Sim, e: Dictionary) -> void:
	var s := sim.state
	if sim.hid.get("practice", false) or not s.regions.has(REGION):
		return
	match e.get("kind", ""):
		"foe_hit":
			var fid := int(e.get("fid", 0))
			var pid := int(e.get("pid", 0)) if e.get("pid", 0) is int else 0
			var n := float(e.get("n", 0.0))
			if fid != 0 and fid == int(s.regions[REGION].get("fid", 0)):
				if s.siege.is_empty() and pid > 0 and n > 0.0 and s.regions[REGION].held == "boss":
					start(sim, pid)           # the first blow wakes him
				if on(s):
					n = _harden(sim, e, n)
			if on(s) and pid > 0 and n > 0.0:
				count(sim, pid, "dmg", n)
		"foe_dead":
			var at: Variant = e.get("at")
			if on(s) and at is Vector2 and int(e.get("cid", 0)) == 0:
				for id: int in s.trucks:
					if Vector2(s.trucks[id].x, s.trucks[id].y).distance_to(at) <= ROAD_KEPT:
						for who: Variant in e.get("dealt", {}):
							if int(who) > 0:
								_h(sim).kept[int(who)] = s.t + KEPT_FOR
						break
		"boss":
			if e.get("what", "") == "dead" and on(s) and int(e.get("fid", 0)) == int(s.siege.fid):
				_won(sim, e)


## He takes less from the family he hardened against and more for each siege he has won. Returns what the blow really did.
static func _harden(sim: Sim, e: Dictionary, n: float) -> float:
	var g: Dictionary = sim.state.siege
	var f = sim.state.foes.get(int(g.fid))
	var family: String = "blast" if e.get("shell", false) else String(e.get("family", HOW.get(e.get("how", ""), "")))
	var k := 1.0 if f == null or f.has("tough") else 1.0 / (1.0 - float(g.weak))      # "tough": he has less health instead
	if family != "" and family == g.hard and not e.has("hard"):
		if not _theirs(sim):
			k *= HARD
		e.hard = family
	if f != null and not is_equal_approx(k, 1.0) and n > 0.0:
		f.hp = minf(f.max, f.hp - n * (k - 1.0))
		n *= k
		e.n = n
	if family != "":
		g.dealt[family] = float(g.dealt.get(family, 0.0)) + n
	return n


static func fighter_event(sim: Sim, pid: int, e: Dictionary) -> void:
	if on(sim.state) and e.get("kind") is String and e.kind == "parry":
		count(sim, pid, "parries", 1.0)


# ---------------------------------------------------------------- the fight

static func _fight(sim: Sim, cid: int, dt: float) -> void:
	var s := sim.state
	var g: Dictionary = s.siege
	var f = s.foes.get(int(g.fid))
	if f == null or f.act == "dead":
		if f == null:                     # he is gone without a death anybody saw: nothing to win here
			_lost(sim, "gone", 0)
		return
	g.hp = f.hp
	g.max = f.max
	g.camp = sim._camps.get(cid, 0)
	var t: float = s.t
	if not g.warn.is_empty() and t >= g.warn.at:
		_take_hold(sim, cid, f)
	elif g.warn.is_empty() and g.stage < STAGES.size() and f.hp <= f.max * (STAGES[g.stage] + 0.0002):
		var family := pick(g.dealt, g.hard)
		var keeps: bool = family != "" and family == g.hard
		g.warn = {"family": family, "at": t + WARN}
		if f.act != "held" and not _theirs(sim):
			f.atk = {}
			f.act = "roar"
			f.act_t = 0.0
		sim.emit_event({"kind": "siege", "what": "harden", "stage": g.stage + 1, "family": family, "at": Vector2(f.x, f.y), "in": WARN, "keeps": keeps, "text": KEEPS[family] if keeps else LINES[family]})
	_breaker(sim, cid, f)
	_anchors(sim, f, dt)
	_packs(sim, cid)
	_downs(sim, cid, dt)
	# given up: nobody on their feet anywhere near him
	var lair := World.lair(REGION)
	var near := false
	var camp := Checks.camp_at(s, cid)
	for at: Vector2 in sim.crew_at(cid).values():
		near = near or at.distance_to(lair) <= LOST_REACH or (camp != Vector2.INF and at.distance_to(camp) <= CAMP_HOLDS)
	near = near or _waking(sim, cid)      # somebody is down and the camp will get them up: the siege waits for them
	near = near or s.t < float(s.get("cannon", {}).get("held", 0.0)) or not s.get("rides", {}).is_empty()      # at the cannon, or on the way there or back
	g.empty = 0.0 if near else float(g.empty) + dt
	if g.empty >= LOST_AFTER:
		_lost(sim, "left", 0)


## The family he hardens against next. The first time: what hurt him most. After that he moves to the family that hurt him most since, if it is not the one
## he resists already and it did a real share of the damage (KEEP_SHARE). If the team used nothing else he keeps what he has: he always ends up
## resisting something the team uses. "" only when nothing that counts hurt him at all.
static func pick(dealt: Dictionary, now: String) -> String:
	var best := ""
	var top := 0.0
	var sum := 0.0
	for family: String in FAMILIES:
		var n := float(dealt.get(family, 0.0))
		sum += n
		if family != now and n > top:
			top = n
			best = family
	if now == "" or not now in FAMILIES:
		return best
	if best != "" and (top >= sum * KEEP_SHARE or float(dealt.get(now, 0.0)) <= 0.0):
		return best
	return now


static func _take_hold(sim: Sim, cid: int, f: Dictionary) -> void:
	var g: Dictionary = sim.state.siege
	var keeps: bool = g.hard != "" and g.hard == g.warn.family
	g.hard = g.warn.family
	g.warn = {}
	g.stage += 1
	g.dealt = {}
	var at := Vector2(f.x, f.y)
	sim.emit_event({"kind": "siege", "what": "stage", "stage": g.stage, "family": g.hard, "at": at,
		"keeps": keeps, "text": (("The Warden still shrugs off %s" if keeps else "The Warden shrugs off %s now") % SHRUGS[g.hard]) if g.hard != "" else "The Warden has changed"})
	if g.stage == 2:
		_raise(sim)
	var c: Dictionary = sim.state.companies[cid]
	if g.hard != "" and not c.get("breaker_told", false) and can_breaker(sim.state, _anyone(sim, cid)) == "":
		c["breaker_told"] = true
		sim.emit_event({"kind": "siege", "what": "breaker", "do": "tip", "stage": g.stage, "family": g.hard, "at": at, "cid": cid})
	var h := _h(sim)
	if c.robots and c.orders.get("auto_shells", false) and g.hard != "blast" and g.hard != "" and h.auto.is_empty():
		for bid: int in sim.state.builds:           # the robots switch one factory to shells
			var b: Dictionary = sim.state.builds[bid]
			if b.cid == cid and b.kind == "factory" and b.on and b.make != "shell" and not Defs.for_siege(b.make):
				h.auto = {"bid": bid, "was": b.make}
				sim._make(cid, bid, "shell")
				sim.emit_event({"kind": "siege", "what": "auto_shells", "bid": bid, "at": Sim.build_pos(b), "text": "Robots switched a factory to shells"})
				break


# ---------------------------------------------------------------- anchors

static func _raise(sim: Sim) -> void:
	var s := sim.state
	var g: Dictionary = s.siege
	var spots := World.anchor_spots()     # each at the head of its own ramp out of the arena: seen from below, and a straight walk away
	for i in ANCHORS:
		var at: Vector2 = spots[i]
		if sim.build_at(int(at.x / Defs.CELL), int(at.y / Defs.CELL)) != 0:
			at = SimAnger._free(sim, at)
		g.anchors.append({"id": i + 1, "x": at.x, "y": at.y, "hp": ANCHOR_HP, "max": ANCHOR_HP})
		sim.emit_event({"kind": "siege", "what": "anchor", "id": i + 1, "up": true, "left": i + 1, "stage": 2, "family": g.hard, "at": at,
			"text": ("Split up: break 3 anchors within %d s" % int(ANCHOR_WITHIN) if big_team(sim) else "Break 3 anchors or he regrows") if i == 0 else ""})


## Five or six at the table: they can be in several places at once
static func big_team(sim: Sim) -> bool:
	return sim.present() >= BIG_TEAM


## Anything that would hurt a nest, and every mortar shell, ends here for an anchor (Sim.hurt_anchor). pid: who gets the credit, 0 or less for nobody.
static func hurt_anchor(sim: Sim, id: int, n: float, pid: int, how: String) -> void:
	var s := sim.state
	if not on(s) or not is_finite(n) or n <= 0.0:
		return
	for a: Dictionary in s.siege.anchors:
		if int(a.id) != id or a.hp <= 0.0:
			continue
		n = minf(n, a.hp)
		a.hp -= n                         # taken out of the list in _anchors: somebody may be walking through it right now
		var at := Vector2(a.x, a.y)
		count(sim, pid, "dmg", n)
		sim.emit_event({"kind": "anchor_hit", "id": id, "at": at, "n": n, "pid": maxi(pid, 0), "cid": Sim.firm(s, pid), "how": how, "hp": a.hp, "max": a.max})
		if a.hp <= 0.0:
			var left := 0
			for o: Dictionary in s.siege.anchors:
				left += 1 if o.hp > 0.0 else 0
			if left > 0 and float(s.siege.get("within", 0.0)) <= 0.0 and big_team(sim):
				s.siege["within"] = s.t + ANCHOR_WITHIN      # the clock starts with the first one
			sim.emit_event({"kind": "siege", "what": "anchor", "id": id, "up": false, "left": left, "stage": 2, "family": s.siege.hard, "at": at, "pid": maxi(pid, 0), "within": maxf(0.0, float(s.siege.get("within", 0.0)) - s.t),
				"text": "An anchor is down. %d left" % left if left > 0 else "Last anchor down. He regrows no more"})
		return


static func _anchors(sim: Sim, f: Dictionary, dt: float) -> void:
	var s := sim.state
	var g: Dictionary = s.siege
	var stands: bool = g.anchors.any(func(a: Dictionary) -> bool: return a.hp > 0.0)
	var within := float(g.get("within", 0.0))
	if within > 0.0 and (not stands or not big_team(sim)):      # all down in time, or too few are left to ask it of them
		g.erase("within")
		within = 0.0
	if within > 0.0 and s.t >= within:    # too slow: what fell comes back
		g.erase("within")
		within = 0.0
		var back := 0
		for a: Dictionary in g.anchors:
			if a.hp <= 0.0:
				a.hp = a.max * ANCHOR_BACK
				back += 1
		sim.emit_event({"kind": "siege", "what": "anchors_back", "n": back, "stage": 2, "family": g.hard, "at": Vector2(f.x, f.y),
			"text": "Too slow. %s back. Split up and break all 3 within %d s" % ["One anchor is" if back == 1 else "%d anchors are" % back, int(ANCHOR_WITHIN)]})
	if within <= 0.0:                     # a fallen one stays on the list only while it could still come back
		for a: Dictionary in g.anchors.duplicate():
			if a.hp <= 0.0:
				g.anchors.erase(a)
	if stands and f.hp < f.max * REGROW_TOP:
		f.hp = minf(f.max * REGROW_TOP, f.hp + f.max * REGROW * dt)


# ---------------------------------------------------------------- packs

## About once a minute a pack comes out of the hills: for the trucks and the road at first, for the camp once the anchors are up.
## Round 5: a pack is for the camp and the supply line, never for the fighters. Its creatures carry "pack": the fighting code keeps them off every
## fighter who has not struck them (Foes._retarget), so the Warden is fought alone. With no camp and no truck on the hill road no pack comes at all.
static func _packs(sim: Sim, cid: int) -> void:
	var s := sim.state
	var g: Dictionary = s.siege
	var h := _h(sim)
	if s.t < h.pack_at or sim.foes == null:
		return
	h.pack_at = s.t + PACK_EVERY[g.stage] * sim.rnd(0.85, 1.15)
	h.pack = h.pack.filter(func(fid: int) -> bool: return s.foes.has(fid) and s.foes[fid].act != "dead")
	if h.pack.size() >= _pack_most(sim) or s.foes.size() > 60:
		return
	var aim := Vector2.INF
	var what := "camp"
	var camp := Checks.camp_at(s, cid)
	var many := sim.present() >= TWO_WAYS
	if g.stage < 2 or many:
		for id: int in s.trucks:              # a truck on the hill road
			var tr: Dictionary = s.trucks[id]
			if tr.cid == cid and tr.state != "idle" and Defs.region_at(Vector2i((Vector2(tr.x, tr.y) / Defs.CELL).floor())).get("id", "") == REGION:
				aim = Vector2(tr.x, tr.y)
				what = "road"
				break
	if what == "road" and "quiet" in s.companies[cid].research and sim.rnd() < QUIET_SKIPS:
		if not many:
			return                        # Quiet machines: they did not hear the trucks this time
		aim = Vector2.INF
		what = "camp"
	if aim == Vector2.INF and camp != Vector2.INF:
		aim = camp
	if aim == Vector2.INF:                    # no camp, no trucks: nothing of the company's to come for
		return
	var power: float = PACK_POWER[g.stage] * (1.0 + 0.5 * (sim.present() - 1))
	if many and what == "road" and camp != Vector2.INF:      # three or more: both at once, half each
		var room: int = _pack_most(sim) - h.pack.size()
		_send(sim, cid, aim, "road", power * 0.5, h.pack.size() + ceili(room * 0.5))
		_send(sim, cid, camp, "camp", power * 0.5, _pack_most(sim))
		return
	_send(sim, cid, aim, what, power, _pack_most(sim))


static func _pack_most(sim: Sim) -> int:
	return PACK_MOST_BIG if big_team(sim) else PACK_MOST


## One pack gathers near aim. most: stop when this many of theirs are on their feet.
static func _send(sim: Sim, cid: int, aim: Vector2, what: String, power: float, most: int) -> void:
	var s := sim.state
	var g: Dictionary = s.siege
	var h := _h(sim)
	var lair := World.lair(REGION)
	var from := aim + aim.direction_to(lair).rotated(sim.rnd(-0.9, 0.9)) * PACK_FROM
	if from.distance_to(lair) < PACK_CLEAR:   # never out of the arena itself: they come from the far side instead
		from = aim - aim.direction_to(lair) * (PACK_FROM - 2.0)
	var pool: Dictionary = PACK_POOL[g.stage]
	var n := 0
	while power >= 1.0 and h.pack.size() < most:
		var kind := "crawler"
		var sum := 0.0
		for k: String in pool:
			sum += pool[k] if SimAnger.POWER[k] <= power else 0.0
		var r := sim.rnd(0.0, sum)
		for k: String in pool:
			if SimAnger.POWER[k] <= power:
				r -= pool[k]
				if r <= 0.0:
					kind = k
					break
		power -= SimAnger.POWER[kind]
		var fid: int = sim.foes.spawn(kind, SimAnger._free(sim, from + Vector2.from_angle(sim.rnd(0.0, TAU)) * sim.rnd(0.5, 3.5)), cid)
		if fid != 0:
			h.pack.append(fid)
			s.foes[fid]["pack"] = true
			n += 1
	if n > 0:
		sim.emit_event({"kind": "siege", "what": "pack", "stage": g.stage, "family": g.hard, "at": from, "to": what, "n": n,
			"text": "A pack is coming for the %s" % {"road": "trucks", "camp": "camp"}[what]})
		sim.emit_event({"kind": "wave", "what": "start", "cid": cid, "at": from})


# ---------------------------------------------------------------- down, up again

## Who is helping this player up right now: beside them with the use key held ("help" in their fighter). One of them at a time, and letting go starts over
static func _hold(sim: Sim, d: Dictionary, pid: int, up: Dictionary, dt: float) -> int:
	var at := sim.where(pid)
	var by := 0
	for o: int in up:
		if o != pid and up[o].distance_to(at) <= REVIVE_REACH and sim.state.fighters[o].get("help") is bool and sim.state.fighters[o].help and (by == 0 or o == d.by):
			by = o
	d.hold = d.hold + dt if by != 0 and (by == d.by or d.by == 0) else 0.0
	d.by = by
	return by


## 5.17: outside a siege too a fallen player waits FALLEN_WAIT seconds for a friend, as long as one is on their feet and not worlds away.
## state.fallen {pid: {"hold" 0..1,"by","until"}}. Whoever is not in it gets up at headquarters by themselves, as before
static func _fallen(sim: Sim, cid: int, dt: float) -> void:
	var s := sim.state
	if not Sim.together(s) or s.siege.get("phase", "") == "fight":      # there _downs looks after them
		s.erase("fallen")
		return
	var h := _h(sim)
	var known: Dictionary = h.get_or_add("fallen", {})
	for pid: int in known.keys():
		if not sim.is_down(pid):
			known.erase(pid)
	var up := sim.crew_at(cid)
	var show := {}
	for pid: int in s.fighters:
		if Sim.firm(s, pid) != cid or not sim.is_down(pid) or SimRift.inside(s, pid):
			continue
		var d: Dictionary = known.get_or_add(pid, {"t": s.t, "hold": 0.0, "by": 0})
		var by := _hold(sim, d, pid, up, dt)
		if s.t >= float(d.t) + FALLEN_WAIT or not up.values().any(func(at: Vector2) -> bool: return at.distance_to(sim.where(pid)) < FALLEN_FAR):
			continue
		var need := revive_hold(s, by)
		if d.hold >= need:
			known.erase(pid)
			sim.emit_event({"kind": "revive", "pid": pid, "cid": cid, "by": by, "hp": REVIVE_HP, "at": sim.where(pid)})
			continue
		show[pid] = {"hold": clampf(d.hold / need, 0.0, 1.0), "by": by, "until": float(d.t) + FALLEN_WAIT}
	if show.is_empty():
		s.erase("fallen")
	else:
		s.fallen = show


## Who this player could help up from where they stand: a pid, 0 for nobody. Works on a guest's state
static func can_help(state: Dictionary, pid: int) -> int:
	var me: Variant = state.get("fighters", {}).get(pid)
	if not me is Dictionary or not Sim.together(state) or me.get("down", false) or not me.get("x") is float or not me.get("y") is float:
		return 0
	var there: Dictionary = state.get("siege", {}).get("down", {}) if state.get("siege", {}).get("phase", "") == "fight" else state.get("fallen", {})
	for o: int in there:
		var f: Variant = state.fighters.get(o)
		if o != pid and f is Dictionary and f.get("down", false) and f.get("x") is float and f.get("y") is float and Vector2(f.x, f.y).distance_to(Vector2(me.x, me.y)) <= REVIVE_REACH:
			return o
	return 0


static func _downs(sim: Sim, cid: int, dt: float) -> void:
	var s := sim.state
	var h := _h(sim)
	var up := sim.crew_at(cid)
	var camp = s.builds.get(sim._camps.get(cid, 0))
	var show := {}
	for pid: int in h.down.keys():
		if not sim.is_down(pid):
			h.down.erase(pid)
	for pid: int in s.fighters:
		if Sim.firm(s, pid) != cid or not sim.is_down(pid) or SimRift.inside(s, pid):
			continue
		var d: Dictionary = h.down.get_or_add(pid, {"t": s.t, "hold": 0.0, "by": 0})
		var by := _hold(sim, d, pid, up, dt)
		var fed: bool = camp != null and int(camp.store.get("ration", 0)) >= WAKE_COST
		var wake: float = d.t + (WAKE_CAMP if fed else (WAKE_HQ if up.is_empty() else FALLEN_WAIT))
		var need := revive_hold(s, by)
		if d.hold >= need:
			lift(sim, pid, by)
		elif s.t >= wake:
			h.down.erase(pid)
			if fed:
				camp.store.ration -= WAKE_COST
			_wake(sim, pid, Sim.build_pos(camp) + Vector2(0, 3.2) if fed else sim.hq_pos(cid) + Vector2(0, 4.0))
		else:
			show[pid] = {"hold": clampf(d.hold / need, 0.0, 1.0), "by": by, "wake": wake}
	s.siege.down = show


## Seconds this player has to hold the use key beside somebody to get them up. 6.1: a Medic needs one
static func revive_hold(state: Dictionary, by: int) -> float:
	var p: Variant = state.get("players", {}).get(by)
	return float(Gear.KIT_TUNE.revive) if p is Dictionary and Gear.perks(p).triage else REVIVE_HOLD


## Gets somebody up where they lie. Their own machine does the standing up. by: who helped
static func lift(sim: Sim, pid: int, by: int) -> void:
	var h := _h(sim)
	if not h.down.has(pid) or not sim.is_down(pid):
		return
	h.down.erase(pid)
	count(sim, by, "revives", 1.0)
	sim.emit_event({"kind": "revive", "pid": pid, "cid": Sim.firm(sim.state, pid), "by": by, "hp": REVIVE_HP, "at": sim.where(pid)})


## Is somebody of the company down who will wake at the camp (it has the rations for it)? Then the siege is not given up while they lie there.
static func _waking(sim: Sim, cid: int) -> bool:
	var camp = sim.state.builds.get(sim._camps.get(cid, 0))
	if camp == null or int(camp.store.get("ration", 0)) < WAKE_COST:
		return false
	for pid: int in _h(sim).down:
		if Sim.firm(sim.state, pid) == cid and sim.is_down(pid):
			return true
	return false


## Puts a downed fighter back on their feet somewhere else. The fighter's own machine does the standing up.
static func _wake(sim: Sim, pid: int, at: Vector2) -> void:
	sim.emit_event({"kind": "warp", "cid": Sim.firm(sim.state, pid), "pid": pid, "at": at, "revive": true, "hp": 1.0})
	var f = sim.state.fighters.get(pid)
	if f is Dictionary and f.has("x"):
		f.x = at.x
		f.y = at.y


# ---------------------------------------------------------------- how it ends

## What both endings clear away.
static func _clear(sim: Sim, cid: int) -> void:
	var s := sim.state
	var h := _h(sim)
	for fid: int in h.pack:               # the fighting code may be in the middle of its creatures: they fall by themselves in its next step
		if s.foes.has(fid):
			s.foes[fid].hp = 0.0
	h.pack = []
	h.shells = []
	h.kept = {}
	_breaker_back(sim, cid)
	for a: Dictionary in s.siege.anchors:
		a.hp = 0.0
	s.siege.anchors = []
	for pid: int in h.down.keys():            # nobody stays on the ground
		_wake(sim, pid, sim.hq_pos(cid) + Vector2(0, 4.0))
	h.down = {}
	s.siege.down = {}
	s.siege.warn = {}
	s.siege.hard = ""
	if not h.auto.is_empty():
		var b = s.builds.get(int(h.auto.bid))
		if b != null and b.make == "shell" or b != null and b.next == "shell":
			sim._make(cid, int(h.auto.bid), String(h.auto.was))
		h.auto = {}
	if s.boss == int(s.siege.fid):
		s.boss = 0


static func _lost(sim: Sim, why: String, pid: int) -> void:
	var s := sim.state
	var g: Dictionary = s.siege
	var cid := _cid(sim)
	_offer_blade(sim, cid)
	var r: Dictionary = s.regions[REGION]
	var lair := World.lair(REGION)
	var help := _help(sim, cid)
	_clear(sim, cid)
	r.fails = int(r.fails) + 1
	g.phase = "lost"
	g.until = s.t + REGROUP
	g.weak = weak(s)
	var f = s.foes.get(int(g.fid))
	if f != null and f.has("tough") and _theirs(sim):      # he walks home, heals and sleeps by himself, with less health than before
		var k: float = tough(s) / maxf(0.01, float(f.tough))
		f.tough = tough(s)
		f.max *= k
		f.hp *= k
	else:
		s.foes.erase(int(g.fid))              # he is home and whole at once: _sleeper puts him back
		r.fid = 0
	# he takes ground: the camp with all that stands round it, and the company's plot nearest his lair
	var camp_bid: int = sim._camps.get(cid, 0)
	var lost := []
	var had_camp: bool = s.builds.has(camp_bid)
	if s.builds.has(camp_bid):
		var b: Dictionary = s.builds[camp_bid]
		lost.append(Sim.build_pos(b))
		sim._remove(camp_bid)
		camp_gone(sim, b, false)
		sim.emit_event({"kind": "wrecked", "bid": camp_bid, "at": lost[0], "cid": cid, "what": "camp"})
	var best := Vector2i(-1, -1)
	var near := INF
	for c: Vector2i in sim.claims_of(cid):
		var d := ((Vector2(c) + Vector2.ONE * 0.5) * Defs.CLAIM * Defs.CELL).distance_to(lair)
		if Defs.region_of(c).id == REGION and d < near:
			near = d
			best = c
	if best.x >= 0:
		sim.move_claim(best.x, best.y, 0, 0)
		lost.append((Vector2(best) + Vector2.ONE * 0.5) * Defs.CLAIM * Defs.CELL)
	else:
		sim._index()
		sim._refresh(cid)
	for id: int in s.nests:                   # the nests of the hills grow back
		var n: Dictionary = s.nests[id]
		if n.hp <= 0.0 and not n.get("gone", false) and _in_region(Vector2(n.x, n.y)):
			SimNests._heal(sim, id, n)
			sim.emit_event({"kind": "nest", "what": "back", "id": id, "at": Vector2(n.x, n.y)})
	var text := lost_line(had_camp, float(g.weak))
	sim.news("%s. He will be %d%% weaker next time" % ["The siege is called off. The Warden takes ground" if why == "retreat" else "The siege is lost. The Warden takes ground", roundi(float(g.weak) * 100.0)])
	if why == "retreat":
		sim.emit_event({"kind": "siege", "what": "retreat", "stage": g.stage, "family": "", "at": lair, "pid": pid, "text": "%s calls the retreat" % sim.who(pid)})
	s.siege_last = {"what": "lost", "t": s.t, "stats": g.stats.duplicate(true), "help": help}
	sim.emit_event({"kind": "siege", "what": "lost", "stage": g.stage, "family": "", "at": lair, "why": why, "ground": lost, "fails": r.fails, "weak": g.weak, "until": g.until, "help": help,
		"stats": g.stats.duplicate(true), "text": text})


## The one line a lost siege is told in. Short on purpose: it has to fit the top of the screen.
static func lost_line(camp: bool, weak_: float) -> String:
	return "%s lost. He is %d%% weaker." % ["Camp" if camp else "Siege", roundi(weak_ * 100.0)]


## After the first siege, won or lost, one letter offers the blade that follows the mouse (it is off by default since 5.8). Once a company.
static func _offer_blade(sim: Sim, cid: int) -> void:
	var c = sim.state.companies.get(cid)
	if c == null or c.get("blade_told", false):
		return
	c["blade_told"] = true
	SimMail.on(sim, cid, BLADE_LETTER)


static func _won(sim: Sim, e: Dictionary) -> void:
	var s := sim.state
	var g: Dictionary = s.siege
	var cid := _cid(sim)
	_offer_blade(sim, cid)
	_clear(sim, cid)
	s.regions[REGION].held = "ours"
	s.regions[REGION].fid = 0
	for id: int in s.nests:                   # the nests of the hills die for good
		var n: Dictionary = s.nests[id]
		if _in_region(Vector2(n.x, n.y)):
			n.hp = 0.0
			n.left = 0
			n.again = 1.0e12
			n.gone = true
			for fid: int in sim.hid.get("nests", {}).get(id, {}).get("fids", []):
				if s.foes.has(fid):
					s.foes[fid].hp = 0.0
			sim.hid.get("nests", {}).erase(id)
	var stats: Dictionary = g.stats.duplicate(true)
	s.siege_last = {"what": "won", "t": s.t, "stats": stats}
	s.siege = {}
	sim.news("The Iron Hills are %s's" % s.companies[cid].name)
	Sim.Work.pay(sim, cid)
	sim.emit_event({"kind": "siege", "what": "won", "stage": int(g.stage), "family": "", "at": e.get("at", World.lair(REGION)), "stats": stats, "time": s.t - float(g.t0),
		"text": "The Warden fell. The hills are yours"})


static func _in_region(at: Vector2) -> bool:
	return Defs.region_at(Vector2i((at / Defs.CELL).floor())).get("id", "") == REGION


# ---------------------------------------------------------------- the camp

## What stood on a camp's ground goes with it. back: knocked down by its owner, so what it held returns to the storage.
static func camp_gone(sim: Sim, camp: Dictionary, back: bool) -> void:
	var s := sim.state
	var cid: int = camp.cid
	var at := Sim.build_pos(camp)
	if back:
		for g: String in camp.get("store", {}):
			sim.add_stock(cid, g, int(camp.store[g]))
	for bid: int in s.builds.keys():
		var b: Dictionary = s.builds[bid]
		if b.cid != cid or b.kind not in Checks.ON_CAMP or Sim.build_pos(b).distance_to(at) > Checks.CAMP_GROUND + 2.0:
			continue
		var c := sim.world.claim_of(b.x, b.y)
		if sim.claim_owner(c.x, c.y) == cid:
			continue                      # on land of its own: it stays
		sim._remove(bid)
		sim.emit_event({"kind": "wrecked", "bid": bid, "at": Sim.build_pos(b), "cid": cid, "what": b.kind})
	if not s.siege.is_empty():
		s.siege.camp = 0


static func cap(good: String) -> int:
	if good == "ammo":
		return AMMO_CAP
	return KIT_CAP if Defs.GOODS[good].kind == "kit" else STORE_CAP


## Shells, rations, kit and (5.8) ammo: what a truck leaves at a camp.
static func camp_takes(good: String) -> bool:
	return Defs.GOODS.has(good) and (Defs.for_siege(good) or good == "ammo")


## What storage can send to the camp of a good: all of it, but AMMO_HOME rounds stay home.
static func spare(stock: Dictionary, good: String) -> int:
	return maxi(0, int(stock.get(good, 0)) - (AMMO_HOME if good == "ammo" else 0))


## The camp whose ammo this player can load from: their company's, while they stand in the hills. null anywhere else and in versus.
static func ammo_camp(state: Dictionary, pid: int) -> Variant:
	if not Sim.together(state):
		return null
	var f = state.get("fighters", {}).get(pid)
	if f == null or not _in_region(Vector2(f.get("x", 0.0), f.get("y", 0.0))):
		return null
	return state.get("builds", {}).get(Checks.camp_bid(state, Sim.firm(state, pid)))


## The rounds a player can reload from: the company's storage, and in the hills what the trucks brought to the camp. Works on a guest's state.
const FREE_AMMO := 999                # 6.2: what a class whose main weapon shoots always has
static func ammo_for(state: Dictionary, pid: int) -> int:
	if Gear.free_ammo(Sim.look(state, pid)):
		return FREE_AMMO
	var n := int(Sim.look(state, pid).get("stock", {}).get("ammo", 0))
	var camp = ammo_camp(state, pid)
	return n + (int(camp.get("store", {}).get("ammo", 0)) if camp != null else 0)


## A reload takes n rounds: from storage first, then from the camp. Returns how many it got.
static func ammo_take(state: Dictionary, pid: int, n: int) -> int:
	var stock: Dictionary = Sim.look(state, pid).get("stock", {})
	var home := clampi(int(stock.get("ammo", 0)), 0, n)
	if home > 0:
		stock["ammo"] = int(stock.get("ammo", 0)) - home
	var camp = ammo_camp(state, pid)
	var far := 0
	if camp != null and n > home:
		far = clampi(int(camp.store.get("ammo", 0)), 0, n - home)
		if far > 0:
			camp.store["ammo"] = int(camp.store.get("ammo", 0)) - far
	return home + far


## What a truck should bring a camp from the storage: kit first (it is small), then shells and rations. {} when the order is off or nothing is missing.
## coming: what other trucks already carry there.
static func wants(c: Dictionary, camp: Dictionary, hold: int, coming := {}) -> Dictionary:
	var out := {}
	if not c.orders.get("supply", false):
		return out
	var goods := []
	for g: String in c.stock:
		if Defs.GOODS.has(g) and Defs.GOODS[g].kind == "kit":
			goods.append(g)
	goods.append_array(["shell", "ration", "ammo"])
	var food := mini(mini(int(c.stock.get("ration", 0)), STORE_CAP - int(camp.store.get("ration", 0)) - int(coming.get("ration", 0))), hold / 3)      # shells leave room for it
	var worth := false
	for g: String in goods:
		var has: int = int(camp.store.get(g, 0)) + int(coming.get(g, 0))
		var n := mini(mini(spare(c.stock, g), cap(g) - has), hold - (maxi(0, food) if g == "shell" else 0))
		if n > 0:
			out[g] = n
			hold -= n
			worth = worth or n >= 8 or Defs.GOODS[g].kind == "kit" or has < 8
	return out if worth else {}


## A truck has reached the camp: what it carries for it goes into the store.
static func unload(sim: Sim, camp: Dictionary, tr: Dictionary) -> void:
	var got := {}
	var sum := 0
	for g: String in tr.load.keys():
		if not camp_takes(g):
			continue
		var n := mini(int(tr.load[g]), cap(g) - int(camp.store.get(g, 0)))
		if n > 0:
			camp.store[g] = int(camp.store.get(g, 0)) + n
			tr.load[g] -= n
			got[g] = n
			sum += n
		if tr.load[g] <= 0:
			tr.load.erase(g)
	if sum == 0:
		return
	sim.emit_event({"kind": "truck", "what": "supply", "cid": camp.cid, "at": Sim.build_pos(camp), "goods": got})
	var kept: Dictionary = _h(sim).kept
	for pid: int in kept:                     # whoever kept the road shares in what arrived
		if kept[pid] >= sim.state.t:
			count(sim, pid, "hauled", float(sum))


## A camp with rations looks after the fighters near it: one ration, a flask and some health, every 20 seconds each. The fighter's own machine applies it.
static func _mend(sim: Sim, cid: int) -> void:
	var s := sim.state
	var camp = s.builds.get(sim._camps.get(cid, 0))
	if camp == null:
		return
	var h := _h(sim)
	var at := Sim.build_pos(camp)
	var all := sim.crew_at(cid)
	for pid: int in all:
		if all[pid].distance_to(at) > MEND_REACH or s.t < h.mend.get(pid, 0.0) or int(camp.store.get("ration", 0)) < 1:
			continue
		var f: Dictionary = s.fighters[pid]
		if float(f.get("hp", 0.0)) >= float(f.get("max", 0.0)) and int(f.get("flasks", 0)) >= int(f.get("flasks_max", 3)):
			continue                      # nothing to mend
		camp.store.ration -= 1
		h.mend[pid] = s.t + MEND_EVERY
		sim.emit_event({"kind": "camp", "what": "mend", "pid": pid, "cid": cid, "at": at, "heal": MEND_HEAL, "flask": 1})


## Where the company's guards are to be while a siege is on (orders.escort). Guards posted on the camp's ground stay with the camp at all times.
static func _escort(sim: Sim, cid: int) -> void:
	var s := sim.state
	var c: Dictionary = s.companies[cid]
	var camp := Checks.camp_at(s, cid)
	var to := camp
	if on(s) and c.orders.get("escort", "camp") == "me":
		var me := sim.where(int(c.orders.get("escort_pid", 0)))
		to = me if me != Vector2.INF else camp
	elif on(s) and c.orders.get("escort", "camp") == "road":
		var lair := World.lair(REGION)
		var near := INF
		for id: int in s.trucks:
			var at := Vector2(s.trucks[id].x, s.trucks[id].y)
			if s.trucks[id].cid == cid and s.trucks[id].state != "idle" and at.distance_to(lair) < near:
				near = at.distance_to(lair)
				to = at
	for fid: int in s.foes:
		var f: Dictionary = s.foes[fid]
		if f.kind != "guard" or f.cid != cid or f.act == "dead":
			continue
		var post = s.builds.get(int(f.get("bid", 0)))
		if post == null:
			continue
		var here: bool = camp != Vector2.INF and Sim.build_pos(post).distance_to(camp) <= Checks.CAMP_GROUND + 2.0
		if to != Vector2.INF and (on(s) or here):
			f.home = to + Vector2.from_angle(fid * 2.4) * 2.5
		else:
			f.home = Sim.build_pos(post) + Vector2(0, 3.4)


# ---------------------------------------------------------------- mortars

static func _mortars(sim: Sim, dt: float) -> void:
	var s := sim.state
	if sim._mortars.is_empty():
		return
	var fires := {}                       # cid -> the one mortar of that camp that fires
	for bid: int in sim._mortars:
		var b = s.builds.get(bid)
		if b != null and (not fires.has(b.cid) or _better(b, bid, s.builds[fires[b.cid]], fires[b.cid])):
			fires[b.cid] = bid
	for bid: int in sim._mortars:
		var b = s.builds.get(bid)
		if b == null:
			continue
		var camp = s.builds.get(sim._camps.get(b.cid, 0))
		if fires.get(b.cid, 0) != bid:        # only in a game saved before the limit: loaded() pays the others back
			b.short = "One mortar per camp"
			continue
		if not b.on:
			b.short = "Switched off"
			continue
		if Sim.Spoils.silent(s, Sim.build_pos(b)):
			b.short = "The depot is shut. Repair it"
			continue
		b.t = minf(1.0, b.t + dt / mortar_every(int(b.get("level", 0))))
		var crate: Dictionary = camp.store if camp != null else s.companies[b.cid].stock      # 5.12: without a camp it lives off storage
		if int(crate.get("shell", 0)) < 1:
			b.short = "Needs shells"
			if on(s):
				_h(sim)["dry"] = float(_h(sim).get("dry", 0.0)) + dt
			continue
		b.short = ""
		if b.t < 1.0:
			continue
		var from := Sim.build_pos(b)
		var aim: Dictionary = Sim.Raid.aim(sim, from)      # what was pinged at the ore depot comes first
		if aim.is_empty() and (camp != null or on(s) or Sim.Spoils.storm(s).get("on", false)):
			aim = _target(sim, from)
		if aim.is_empty():
			b.short = "Nothing to shoot at" if camp != null else "Ping a target"
			continue
		crate.shell = int(crate.shell) - 1
		b.t = 0.0
		b.n += 1
		b.dir = from.angle_to_point(aim.at)
		var flight := clampf(from.distance_to(aim.at) / SHELL_SPEED, 1.0, 3.0)
		aim.merge({"t": s.t + flight, "bid": bid, "cid": b.cid, "by": _credit(sim, b, camp if camp != null else {})})
		_h(sim).shells.append(aim)
		sim.emit_event({"kind": "shell", "from": from, "to": aim.at, "t": flight, "bid": bid, "cid": b.cid})


## Seconds between two shells of a mortar of this level (0 = as built).
static func mortar_every(level: int) -> float:
	return MORTAR_EVERY / (1.0 + MORTAR_FASTER * clampi(level, 0, MORTAR_TOP))


## What the next level of a mortar gives, in one line for a panel. "" when it is as good as it gets.
static func mortar_next(level: int) -> String:
	if level >= MORTAR_TOP:
		return ""
	return "A shell every %.1f s instead of %.1f" % [mortar_every(level + 1), mortar_every(level)]


## Of two mortars the one that goes on firing: the higher level, then the older one.
static func _better(a: Dictionary, a_bid: int, b: Dictionary, b_bid: int) -> bool:
	var la := int(a.get("level", 0))
	var lb := int(b.get("level", 0))
	return la > lb or (la == lb and a_bid < b_bid)


## One mortar per camp. A game saved before that rule may hold several: the best one stays, the others are paid back in full, upgrades and all.
static func one_mortar(sim: Sim) -> void:
	var s := sim.state
	var keep := {}
	for bid: int in s.builds:
		var b: Dictionary = s.builds[bid]
		if b.kind == "mortar" and (not keep.has(b.cid) or _better(b, bid, s.builds[keep[b.cid]], keep[b.cid])):
			keep[b.cid] = bid
	var back := {}
	for bid: int in s.builds.keys():
		var b: Dictionary = s.builds[bid]
		if b.kind != "mortar" or keep[b.cid] == bid:
			continue
		back[b.cid] = float(back.get(b.cid, 0.0)) + Sim.invested(b)
		sim._remove(bid)
	for cid: int in back:
		sim._index()
		sim._refresh(cid)
		sim.pay(cid, back[cid], "Spare mortars paid back", false, Sim.build_pos(s.builds[keep[cid]]))
		sim.emit_event({"kind": "siege", "what": "one_mortar", "cid": cid, "at": Sim.build_pos(s.builds[keep[cid]]), "n": roundi(back[cid]), "text": "One mortar per camp. Spares paid back"})


## What a mortar here aims at: his anchors while they stand, else the Warden, else the biggest pack. {} = nothing in reach. Never the sleeping Warden.
static func _target(sim: Sim, from: Vector2) -> Dictionary:
	var s := sim.state
	if on(s):
		var best := {}
		var near := MORTAR_RANGE
		var landing := {}                     # shells already on their way to each anchor
		for x: Dictionary in _h(sim).shells:
			if x.has("anchor"):
				landing[x.anchor] = landing.get(x.anchor, 0.0) + SHELL_DMG
		for a: Dictionary in s.siege.anchors:
			var at := Vector2(a.x, a.y)
			if a.hp - landing.get(int(a.id), 0.0) > 0.0 and at.distance_to(from) <= near:
				near = at.distance_to(from)
				best = {"at": at, "anchor": int(a.id)}
		if not best.is_empty():
			return best
		var f = s.foes.get(int(s.siege.fid))
		if f != null and f.act != "dead" and Vector2(f.x, f.y).distance_to(from) <= MORTAR_RANGE:
			return {"at": Vector2(f.x, f.y), "fid": int(s.siege.fid)}
	var top := 0
	var out := {}
	for fid: int in s.foes:
		var f: Dictionary = s.foes[fid]
		var at := Vector2(f.x, f.y)
		if f.cid != 0 or f.has("base") or f.act in ["dead", "sleep", "spawn"] or fid == int(s.regions[REGION].get("fid", 0)) or at.distance_to(from) > MORTAR_RANGE:
			continue
		var n := 0
		for o: Dictionary in s.foes.values():
			n += 1 if o.cid == 0 and o.act != "dead" and absf(o.x - f.x) + absf(o.y - f.y) < SHELL_R * 2.0 else 0
		if n > top:
			top = n
			out = {"at": at}
	return out


## Whose shell it is: whoever built the mortar and the camp and set a factory to shells. One shell is shared between them.
static func _credit(sim: Sim, mortar: Dictionary, camp: Dictionary) -> Array:
	var out := []
	for pid: int in [int(mortar.get("by", 0)), int(camp.get("by", 0))]:
		if pid > 0 and pid not in out:
			out.append(pid)
	for b: Dictionary in sim.state.builds.values():
		if b.kind == "factory" and b.cid == mortar.cid and b.make == "shell" and int(b.get("set_by", 0)) > 0 and int(b.set_by) not in out:
			out.append(int(b.set_by))
	return out


## Shells in the air come down: a blast that hurts creatures only.
static func _shells(sim: Sim) -> void:
	var s := sim.state
	var h := _h(sim)
	if h.shells.is_empty():
		return
	for x: Dictionary in h.shells.duplicate():
		if s.t < x.t:
			continue
		h.shells.erase(x)
		var at: Vector2 = x.at
		var hit := false
		var who := sim.credit(int(x.cid))
		if x.has("anchor"):
			for a: Dictionary in s.siege.get("anchors", []):
				if int(a.id) == int(x.anchor) and a.hp > 0.0:
					hurt_anchor(sim, int(a.id), SHELL_DMG, 0, "blast")
					hit = true
		var boss := int(x.get("fid", 0))
		var f = s.foes.get(boss)
		if f != null and f.act != "dead" and f.act != "sleep" and Vector2(f.x, f.y).distance_to(at) <= SHELL_HOMES:
			at = Vector2(f.x, f.y)
			_blast(sim, boss, SHELL_DMG, who)
			hit = true
		if sim.foes != null:
			for fid: int in s.foes.keys():
				var o = s.foes.get(fid)
				if o == null or fid == boss or o.cid != 0 or o.act in ["dead", "sleep"] or fid == int(s.regions[REGION].get("fid", 0)) and not on(s):
					continue
				if Vector2(o.x, o.y).distance_to(at) <= SHELL_R + float(SimAnger.SIZE.get(o.kind, 0.5)):
					_blast(sim, fid, SHELL_DMG, who)
					hit = true
		hit = Sim.Raid.shell(sim, at, SHELL_R, SHELL_DMG, int(x.cid)) or hit
		Sim.Spoils.landed(sim, at, SHELL_R, false)
		sim.emit_event({"kind": "shell_hit", "at": at, "r": SHELL_R, "hit": hit, "bid": int(x.bid), "cid": int(x.cid)})
		if hit:
			for pid: int in x.by:
				count(sim, pid, "shells", 1.0 / x.by.size())


## One creature takes a shell: blast damage, marked as a shell so the tally and the hardening know it.
static func _blast(sim: Sim, fid: int, n: float, who: int) -> void:
	if sim.foes == null:
		return
	if sim.foes.has_method("damage"):
		sim.foes.damage(fid, n, who, 6.0, "blast", {"shell": true})
	else:
		sim.foes.hurt(fid, n, who, 6.0)


# ---------------------------------------------------------------- kit

## One item from the storage (at headquarters) or from the camp's store (at the camp) into the player's first free slot.
static func kit_take(sim: Sim, pid: int, id: String) -> String:
	var s := sim.state
	if not Sim.together(s):
		return "Not in this mode"
	if not Gear.KIT.has(id):
		return "Nobody makes that"
	var p: Dictionary = s.players[pid]
	var cid := Sim.firm(s, pid)
	if p.kit.size() >= KIT_SLOTS:
		return "Your kit is full: %d items" % KIT_SLOTS
	if p.kit.count(id) >= KIT_SAME:
		return "Two of a kind is the most you can carry"
	var place := _kit_place(sim, pid, cid)
	if place == "":
		return "Kit is handed out at headquarters and at the siege camp"
	var from: Dictionary = s.builds[sim._camps[cid]].store if place == "camp" else s.companies[cid].stock
	var good := Defs.kit_good(id)
	if int(from.get(good, 0)) < 1:
		return "The camp has none. Trucks bring what the factory makes" if place == "camp" else "There is none in storage. The factory makes it"
	from[good] -= 1
	p.kit.append(id)
	if String(p.get(Gear.KLASS, "")) == "" and p.has(Gear.KLASS):      # a seat without a class: what the kit now makes them is stored, once
		p[Gear.KLASS] = String(Gear.playing(p.kit).id)
	var now := Gear.standing(p)           # "rank" is set when this item brought a new rank of the player's class
	var e := {"kind": "kit", "what": "take", "pid": pid, "cid": cid, "id": id, "at": sim.where(pid)}
	if Gear.KIT[id].family == now.id and int(now.rank) > Gear.rank_for(int(now.n) - 1):
		e["rank"] = int(now.rank)
		e["text"] = "Rank %d. %s. Try it once" % [int(now.rank), Gear.rank_text(now.id, int(now.rank))]
	sim.emit_event(e)
	return ""


## Puts an item back: into the camp's store when standing at the camp, into the storage at headquarters.
## 5.7: only where an item can be taken, so nobody is left without it in the field.
static func kit_drop(sim: Sim, pid: int, slot: int) -> String:
	var s := sim.state
	if not Sim.together(s):
		return "Not in this mode"
	var p: Dictionary = s.players[pid]
	var cid := Sim.firm(s, pid)
	if slot < 0 or slot >= p.kit.size():
		return "That slot is empty"
	var place := _kit_place(sim, pid, cid)
	if place == "":
		return KIT_FAR
	var id := String(p.kit[slot])
	p.kit.remove_at(slot)
	var good := Defs.kit_good(id)
	var to: Dictionary = s.companies[cid].stock
	if place == "camp" and int(s.builds[sim._camps[cid]].store.get(good, 0)) < KIT_CAP:
		to = s.builds[sim._camps[cid]].store
	if Defs.GOODS.has(good):
		to[good] = int(to.get(good, 0)) + 1
	sim.emit_event({"kind": "kit", "what": "drop", "pid": pid, "cid": cid, "id": id, "at": sim.where(pid)})
	return ""


## The pile a player can reach: "camp" (its store), "hq" (the company's storage) or "" when they stand at neither.
static func _kit_place(sim: Sim, pid: int, cid: int) -> String:
	var at := sim.where(pid)
	if at == Vector2.INF or sim.is_down(pid):
		return ""
	var camp = sim.state.builds.get(sim._camps.get(cid, 0))
	if camp != null and at.distance_to(Sim.build_pos(camp)) <= KIT_REACH:
		return "camp"
	return "hq" if at.distance_to(sim.hq_pos(cid)) <= KIT_REACH else ""


# ---------------------------------------------------------------- class (version 5.7): the pick is the class, items only raise its rank

## The command klass_change {id}: another class. Only at headquarters (a practice fight has none: anywhere there), free.
## The old class's items go into storage, the new one's starting items come once, and what storage holds of it is picked up (Gear.change).
static func klass_change(sim: Sim, pid: int, id: String) -> String:
	var s := sim.state
	if not Sim.together(s):
		return "Not in this mode"
	if not Gear.STARTERS.has(id):
		return "There is no such class"
	var p: Dictionary = s.players[pid]
	var cid := Sim.firm(s, pid)
	var why := can_change(s, pid, sim.hid.get("practice", false))
	if why != "":
		return why
	var was := Gear.klass_of(p)
	var no := Gear.change(p, s.companies[cid], id)
	if no != "":
		return no
	sim.change_character(pid, id)
	sim.emit_event({"kind": "klass", "what": "change", "pid": pid, "cid": cid, "id": id, "was": was, "at": sim.where(pid),
		"text": "%s is now %s" % [sim.who(pid), Gear.a_klass(id)]})
	return ""


## "" when this player may change class here. Works on a guest's copy.
static func can_change(state: Dictionary, pid: int, practice := false) -> String:
	if practice:
		return ""
	var f: Variant = state.get("fighters", {}).get(pid)
	if not f is Dictionary or f.get("down", false):
		return KLASS_FAR
	var cid := Sim.firm(state, pid)
	for b: Dictionary in state.get("builds", {}).values():
		if b.kind == "hq" and int(b.cid) == cid:
			return "" if Vector2(f.x, f.y).distance_to(Sim.build_pos(b)) <= KIT_REACH else KLASS_FAR
	return KLASS_FAR


## What stands between a player and the next item of their class. Works on a guest's copy.
## {"id": the item or "", "why": "" when a factory can be set to it now, "fix": "" | "take" | "build" | "goods" | "wait" | "class", "bid": the factory to set, "have": {good: n in storage}}
static func make_plan(state: Dictionary, pid: int) -> Dictionary:
	var p: Dictionary = state.get("players", {}).get(pid, {})
	var cid := Sim.firm(state, pid)
	var c: Dictionary = state.get("companies", {}).get(cid, {})
	var id := Gear.next_item(p)
	var out := {"id": id, "why": "", "fix": "", "bid": 0, "have": {}}
	if id == "":
		out.why = "Pick a class first" if Gear.klass_of(p) == "" else "You carry all six. Nothing left to make"
		out.fix = "class"
		return out
	var good := Defs.kit_good(id)
	var need: Dictionary = Gear.KIT[id]["in"]
	for g: String in need:
		out.have[g] = int(c.get("stock", {}).get(g, 0))
	var stored := int(c.get("stock", {}).get(good, 0))
	var best := 0
	var busy := false
	var road := false                     # made, and a truck is bringing it
	for bid: int in state.get("builds", {}):
		var b: Dictionary = state.builds[bid]
		if int(b.cid) == cid and b.kind == "camp":
			stored += int(b.get("store", {}).get(good, 0))
		if int(b.cid) != cid or b.kind != "factory":
			continue
		busy = busy or b.make == good or b.get("next", "") == good or (b.get("kit_for") is Dictionary and String(b.kit_for.get("id", "")) == id)
		road = road or (b.get("kit_for") is Dictionary and String(b.kit_for.get("id", "")) == id and b.kit_for.get("made", false))
		if best == 0 or (b.get("kit_for") == null and state.builds[best].get("kit_for") != null):
			best = bid
	out.bid = best
	if stored > 0:
		out.why = "%s is ready. Take it at headquarters or the siege camp" % Gear.KIT[id].title
		out.fix = "take"
	elif busy:
		out.why = "It is made. A truck is bringing it to storage" if road else "A factory is making it now"
		out.fix = "wait"
	elif best == 0:
		out.why = "You have no factory yet. Build one first"
		out.fix = "build"
	else:
		var fb: Dictionary = state.builds[best]
		for g: String in need:
			if int(out.have[g]) + (int(fb.get("feed", {}).get(g, 0)) if fb.get("far", false) else 0) >= int(need[g]):
				continue
			var miss := int(need[g]) - int(out.have[g])
			var rec: Dictionary = Defs.RECIPES.get(g, {})      # what is missing can often be made in the same factory first (machine parts from steel and fuel)
			var can: bool = not rec.is_empty() and rec.at == "factory"
			for r: String in rec.get("in", {}):
				can = can and int(c.get("stock", {}).get(r, 0)) >= int(rec["in"][r]) * ceili(float(miss) / float(rec.n))
			if can:
				out["pre"] = g
				out["pre_n"] = miss
			else:
				out.why = "Storage has %d %s. It takes %d" % [int(out.have[g]), String(Defs.GOODS[g].title).to_lower(), int(need[g])]
				out.fix = "goods"
			break
	return out


## The command klass_make: one factory makes ONE of the next item of my class, then goes back to what it made before.
static func klass_make(sim: Sim, pid: int) -> String:
	var s := sim.state
	if not Sim.together(s):
		return "Not in this mode"
	var plan := make_plan(s, pid)
	if plan.why != "":
		return plan.why
	var b: Dictionary = s.builds[plan.bid]
	var cid := Sim.firm(s, pid)
	var good := Defs.kit_good(plan.id)
	var back := String(b.next if b.next != "" else b.make)
	if b.get("kit_for") is Dictionary:    # an order was running: go back to what that one came from
		back = String(b.kit_for.get("back", back))
	var pre := String(plan.get("pre", ""))
	var no := sim._make(cid, plan.bid, pre if pre != "" else good)
	if no != "":
		return no
	b.set_by = pid
	b["kit_for"] = {"pid": pid, "id": plan.id, "back": back, "n": -1, "pre": pre, "piled": _kit_piled(s, cid, good)}
	var text := "A factory is making your %s" % Gear.KIT[plan.id].title
	if pre != "":
		text = "A factory makes %d %s first, then your %s" % [int(plan.pre_n), String(Defs.GOODS[pre].title).to_lower(), Gear.KIT[plan.id].title]
	sim.emit_event({"kind": "kit", "what": "order", "pid": pid, "cid": cid, "id": plan.id, "bid": plan.bid, "text": text})
	return ""


## How many of a kit good lie where a player can take them: storage and the camp's store
static func _kit_piled(state: Dictionary, cid: int, good: String) -> int:
	var n := int(state.companies[cid].get("stock", {}).get(good, 0))
	for b: Dictionary in state.builds.values():
		if int(b.cid) == cid and b.kind == "camp":
			n += int(b.get("store", {}).get(good, 0))
	return n


## Factories with an order for one class item: when it is made they go back to their old work, and when it lies in a pile they say so.
## A factory far from headquarters keeps its goods on its own pile until a truck comes: what it made for the item it uses itself.
static func _kit_orders(sim: Sim) -> void:
	var s := sim.state
	for bid: int in s.builds:
		var b: Dictionary = s.builds[bid]
		if not b.get("kit_for") is Dictionary:
			continue
		var o: Dictionary = b.kit_for
		var id := String(o.get("id", ""))
		var cid := int(b.cid)
		if not Gear.KIT.has(id) or not s.companies.has(cid):
			b.erase("kit_for")
			continue
		var good := Defs.kit_good(id)
		var pre := String(o.get("pre", ""))
		if o.get("made", false):              # made and on its way: told when somebody can take it
			if _kit_piled(s, cid, good) > int(o.get("piled", 0)) or s.t - float(o.get("at", s.t)) > KIT_ORDER_WAIT:
				b.erase("kit_for")
				sim.emit_event({"kind": "kit", "what": "ready", "pid": int(o.get("pid", 0)), "cid": cid, "id": id, "bid": bid,
					"text": "%s ready. Take it at headquarters or the siege camp" % Gear.KIT[id].title})
			continue
		if pre != "":                         # first what the item is made of
			if b.make != pre and b.get("next", "") != pre:
				b.erase("kit_for")            # somebody set it to something else
				continue
			var far: bool = b.get("far", false)
			var from: Dictionary = b.feed if far else s.companies[cid].stock
			var need: Dictionary = Gear.KIT[id]["in"]
			if far and b.get("load") is Dictionary:      # what it just made stays here for the item
				for g: String in need:
					var move := mini(int(b.load.get(g, 0)), maxi(0, int(need[g]) - int(from.get(g, 0))))
					if move > 0:
						b.load[g] -= move
						from[g] = int(from.get(g, 0)) + move
			var enough := true
			for g: String in need:
				enough = enough and int(from.get(g, 0)) >= int(need[g])
			if enough:
				o.pre = ""
				sim._make(cid, bid, good)
			continue
		if b.make != good and b.get("next", "") != good:      # somebody set it to something else
			b.erase("kit_for")
			continue
		if b.make != good:
			continue
		if int(o.get("n", -1)) < 0:
			o.n = int(b.n)
		if int(b.n) <= int(o.n):
			continue
		var back := String(o.get("back", ""))
		if back != "" and back != good and Defs.RECIPES.has(back):
			sim._make(cid, bid, back)
		o["made"] = true
		o["at"] = s.t


# ---------------------------------------------------------------- the headquarters cannon

## Where a shot is to land, from whatever was sent: a Vector2 or [x, y] in metres. INF when it is nothing we can use.
static func _spot(v: Variant) -> Vector2:
	var at := Vector2.INF
	if v is Vector2:
		at = v
	elif v is Array and v.size() == 2 and (v[0] is float or v[0] is int) and (v[1] is float or v[1] is int):
		at = Vector2(float(v[0]), float(v[1]))
	var land := Vector2(Defs.LAND) * Defs.CELL
	if not is_finite(at.x) or not is_finite(at.y) or at.x < 0.0 or at.y < 0.0 or at.x > land.x or at.y > land.y:
		return Vector2.INF
	return at


## "" = this player may fire the cannon now. Works on a guest's state.
static func can_fire(state: Dictionary, pid: int) -> String:
	if not Sim.together(state) or not state.get("players", {}).has(pid):
		return "Not in this mode"
	var cid := Sim.firm(state, pid)
	var f = state.get("fighters", {}).get(pid)
	var home: Variant = hq_at(state, cid)
	if home == null:
		return "There is no headquarters to fire from"
	if not f is Dictionary or f.get("down", false) or not f.get("x") is float or not f.get("y") is float or Vector2(f.x, f.y).distance_to(home) > CANNON_REACH:
		return "Man the cannon at headquarters: within %d m of it" % int(CANNON_REACH)
	var left := float(state.get("cannon", {}).get("ready", 0.0)) - float(state.t)
	if left > 0.0:
		return "The cannon is reloading: %d seconds" % ceili(left)
	var has := int(state.companies[cid].stock.get("shell", 0))
	if has < CANNON_SHELLS:
		return "The cannon takes %d shells a shot and storage holds %d. The factory makes them" % [CANNON_SHELLS, has]
	return ""


## The middle of a company's headquarters, or null. Works on a guest's state.
static func hq_at(state: Dictionary, cid: int) -> Variant:
	for b: Dictionary in state.get("builds", {}).values():
		if b.kind == "hq" and int(b.cid) == cid:
			return Sim.build_pos(b)
	return null


## Does the cannon reach this spot: near enough to headquarters, or to the siege camp or a captured base? Works on a guest's state.
static func in_reach(state: Dictionary, cid: int, at: Vector2) -> bool:
	var home: Variant = hq_at(state, cid)
	var camp := Checks.camp_at(state, cid)
	return home != null and at.distance_to(home) <= CANNON_FAR or camp != Vector2.INF and at.distance_to(camp) <= CANNON_CAMP \
		or Sim.Raid.ours(state) and not Sim.Spoils.shut(state) and at.distance_to(Sim.Raid.middle(state)) <= CANNON_CAMP


## Can the company see this spot: somebody on their feet or a building of theirs near it? Works on a guest's state.
static func seen(state: Dictionary, cid: int, at: Vector2) -> bool:
	for pid: int in state.get("fighters", {}):
		var f = state.fighters[pid]
		if f is Dictionary and not f.get("down", false) and f.get("x") is float and f.get("y") is float and Vector2(f.x, f.y).distance_to(at) <= CANNON_EYES \
				and Sim.firm(state, pid) == cid and not SimRift.inside(state, pid):
			return true
	for b: Dictionary in state.get("builds", {}).values():
		if int(b.cid) == cid and Sim.build_pos(b).distance_to(at) <= CANNON_EYES:
			return true
	return false


## "" = the cannon may fire at this spot. Works on a guest's state.
static func can_hit(state: Dictionary, cid: int, at: Vector2) -> String:
	if not in_reach(state, cid, at):
		return "Too far for the cannon. It reaches %d m from headquarters and %d m round your camp" % [int(CANNON_FAR), int(CANNON_CAMP)]
	return "" if seen(state, cid, at) else "Nobody sees that spot. Somebody has to stand within %d m of it" % int(CANNON_EYES)


## cannon{at} or cannon{call: the id of a call}: four shells from storage go up from headquarters and come down there five seconds later.
static func fire(sim: Sim, pid: int, args: Dictionary) -> String:
	var s := sim.state
	var no := can_fire(s, pid)
	if no != "":
		return no
	var cid := Sim.firm(s, pid)
	var at := _spot(args.get("at"))
	var wanted := {}
	if args.has("call"):
		var id := Sim.num(args, "call")
		for c: Dictionary in calls(s):
			if int(c.id) == id:
				wanted = c
		if wanted.is_empty():
			return "That call is gone"
		at = call_at(s, wanted)
	if at == Vector2.INF:
		return "Pick a spot on the map"
	no = can_hit(s, cid, at)
	if no != "":
		return no
	if not wanted.is_empty():
		s.cannon.calls.erase(wanted)
	_shoot(sim, cid, pid, at)
	s.cannon.held = s.t + CANNON_HOLDS
	return ""


static func _gun(s: Dictionary) -> Dictionary:
	return s.get_or_add("cannon", {"ready": 0.0, "held": 0.0, "shells": [], "n": 0})


static func _shoot(sim: Sim, cid: int, pid: int, at: Vector2) -> void:
	var s := sim.state
	var from: Vector2 = hq_at(s, cid)
	var k := _gun(s)
	s.companies[cid].stock.shell -= CANNON_SHELLS
	k.ready = s.t + CANNON_RELOAD * (float(Gear.KIT_TUNE.cannon) if s.players.has(pid) and int(Gear.perks(s.players[pid]).turrets) > 0 else 1.0)      # 6.1: an Engineer loads faster
	k["auto"] = s.t + CANNON_AUTO
	k.n = int(k.get("n", 0)) + 1
	k.shells.append({"id": k.n, "at": at, "from": from, "t": s.t + CANNON_FLIGHT, "r": CANNON_R, "pid": pid, "cid": cid})
	sim.emit_event({"kind": "cannon", "what": "fire", "id": k.n, "from": from, "to": at, "t": CANNON_FLIGHT, "r": CANNON_R, "pid": pid, "cid": cid})


# ---- calls (5.14). state.cannon.calls [{"id","of": "part"|"foe"|"nest"|"anchor","tid","at": Vector2,"pid","cid","name","until"}], oldest first

## The calls that wait for a shot. Works on a guest's state.
static func calls(state: Dictionary) -> Array:
	var k: Variant = state.get("cannon", {})
	return k.get("calls", []) if k is Dictionary else []


## Where a call's target is now, INF once it is gone or the cannon can do no more to it.
static func call_at(state: Dictionary, c: Dictionary) -> Vector2:
	var id := int(c.get("tid", 0))
	match c.get("of", ""):
		"part":
			var b := Sim.Raid.base(state)
			return Sim.Raid.at_of(b, id) if id != Sim.Raid.CORE and Sim.Raid.alive(b, id) else Vector2.INF
		"foe":
			var f = state.get("foes", {}).get(id)
			return Vector2(f.x, f.y) if f is Dictionary and int(f.get("cid", 0)) == 0 and not f.get("act", "") in ["dead", "sleep"] else Vector2.INF
		"nest":
			var n = state.get("nests", {}).get(id)
			return Vector2(n.x, n.y) if n is Dictionary and n.hp > n.max * NEST_FLOOR + 0.01 else Vector2.INF
		"anchor":
			for a: Dictionary in state.get("siege", {}).get("anchors", []):
				if int(a.id) == id and a.hp > 0.0:
					return Vector2(a.x, a.y)
	return Vector2.INF


## What somebody means who points here: {} or {"of","tid","at","name"}. The creature that was pointed at comes first.
static func call_target(state: Dictionary, at: Vector2, fid := 0) -> Dictionary:
	var out := {}
	if fid != 0 and call_at(state, {"of": "foe", "tid": fid}) != Vector2.INF:
		out = {"of": "foe", "tid": fid, "name": "Warden" if state.foes[fid].kind == "warden" else String(state.foes[fid].kind).capitalize()}
	elif at != Vector2.INF:
		for a: Dictionary in state.get("siege", {}).get("anchors", []):
			if a.hp > 0.0 and Vector2(a.x, a.y).distance_to(at) <= CALL_SNAP:
				out = {"of": "anchor", "tid": int(a.id), "name": "Anchor"}
		var b := Sim.Raid.base(state)
		var i := Sim.Raid.part_at(b, at) if out.is_empty() and Sim.Raid.stands(state) else -1
		if i >= 0:
			out = {"of": "part", "tid": i, "name": Sim.Raid.NAMES[Sim.Raid.kind(i)]}
		elif out.is_empty():
			for id: int in state.get("nests", {}):
				var n: Dictionary = state.nests[id]
				if n.hp > 0.0 and Vector2(n.x, n.y).distance_to(at) <= CALL_SNAP:
					out = {"of": "nest", "tid": id, "name": "Nest"}
	if not out.is_empty():
		out["at"] = call_at(state, out)
	return out


## Somebody else of the crew who stands at the cannon, 0 = nobody. Works on a guest's state.
static func gunner(state: Dictionary, cid: int, pid: int) -> int:
	var home: Variant = hq_at(state, cid)
	for q: int in state.get("fighters", {}):
		var f = state.fighters[q]
		if q != pid and home != null and f is Dictionary and not f.get("down", false) and f.get("x") is float and f.get("y") is float and Sim.firm(state, q) == cid \
				and not SimRift.inside(state, q) and Vector2(f.x, f.y).distance_to(home) <= CANNON_REACH:
			return q
	return 0


## A player calls a shot on what call_target found (Sim.Crew._call). "" = it waits for the cannon.
static func add_call(sim: Sim, pid: int, x: Dictionary) -> String:
	var s := sim.state
	var cid := Sim.firm(s, pid)
	if hq_at(s, cid) == null:
		return "There is no headquarters to fire from"
	if x.at == Vector2.INF:
		return "Shells can do no more to this nest. Finish it by hand" if x.of == "nest" else "The cannon can't hit that"
	var no := can_hit(s, cid, x.at)
	if no != "":
		return no
	var k := _gun(s)
	var list: Array = k.get_or_add("calls", [])
	var mine := list.filter(func(c: Dictionary) -> bool: return int(c.pid) == pid)
	if mine.size() >= CALL_EACH:
		list.erase(mine[0])
	k["called"] = int(k.get("called", 0)) + 1
	list.append({"id": k.called, "of": x.of, "tid": x.tid, "at": x.at, "pid": pid, "cid": cid, "name": x.name, "until": s.t + CALL_TIME})
	var mate := gunner(s, cid, pid)
	var what := String(x.name).to_lower()
	var text := "Shot called on the %s. The cannon fires by itself" % what
	if int(s.companies[cid].stock.get("shell", 0)) < CANNON_SHELLS:
		text = "Shot called, but the cannon needs %d shells" % CANNON_SHELLS
	elif mate != 0:
		text = "Shot called on the %s. %s is at the cannon" % [what, sim.who(mate)]
	sim.emit_event({"kind": "cannon", "what": "call", "id": k.called, "at": x.at, "of": x.of, "pid": pid, "cid": cid, "gunner": mate, "name": x.name, "text": text})
	return ""


## Calls whose target is gone are dropped. With nobody at the cannon, or somebody there who lets a call wait for CANNON_AUTO, it answers the oldest one it can, at half speed.
static func _calls(sim: Sim) -> void:
	var s := sim.state
	var list := calls(s)
	if list.is_empty():
		return
	for c: Dictionary in list.duplicate():
		var at := call_at(s, c)
		if at == Vector2.INF or s.t >= float(c.until) or not s.companies.has(int(c.cid)):
			list.erase(c)
		else:
			c.at = at
	var k: Dictionary = s.cannon
	if s.t < float(k.ready) or s.t < float(k.get("auto", 0.0)):
		return
	for c: Dictionary in list:
		var cid := int(c.cid)
		if int(s.companies[cid].stock.get("shell", 0)) >= CANNON_SHELLS and hq_at(s, cid) != null and (gunner(s, cid, int(c.pid)) == 0 or s.t > float(c.until) - CALL_TIME + CANNON_AUTO) and can_hit(s, cid, c.at) == "":
			list.erase(c)
			_shoot(sim, cid, int(c.pid), c.at)      # it doesn't hold a siege that everybody has left
			return


## Cannon shells come down: a big blast on creatures, nests, the Warden and his anchors. Never on players or buildings.
static func _cannon(sim: Sim) -> void:
	var s := sim.state
	_calls(sim)
	var k: Dictionary = s.get("cannon", {})
	if k.get("shells", []).is_empty():
		return
	for x: Dictionary in k.shells.duplicate():
		if s.t < x.t:
			continue
		k.shells.erase(x)
		var at: Vector2 = x.at
		var r := float(x.r)
		var pid := int(x.pid)
		var cid := int(x.cid)
		var who := sim.credit(cid)
		var hit := false
		for a: Dictionary in s.siege.get("anchors", []):
			if a.hp > 0.0 and Vector2(a.x, a.y).distance_to(at) <= r + 1.3:
				hurt_anchor(sim, int(a.id), CANNON_DMG, 0, "blast")
				hit = true
		for id: int in s.nests.keys():
			var n: Dictionary = s.nests[id]
			if n.hp > 0.0 and Vector2(n.x, n.y).distance_to(at) <= r + 1.3:
				hit = true
				var bite := minf(CANNON_DMG, n.hp - n.max * NEST_FLOOR)      # shells alone never finish a nest
				if bite > 0.01:
					sim.hurt_nest(id, bite, pid, "blast")
				else:
					sim.emit_event({"kind": "cannon", "what": "shrug", "at": Vector2(n.x, n.y), "pid": pid, "cid": cid, "text": "Shells can do no more to this nest. Finish it by hand"})
		if sim.foes != null:
			for fid: int in s.foes.keys():
				var o = s.foes.get(fid)
				if o == null or o.cid != 0 or o.act in ["dead", "sleep"] or fid == int(s.regions[REGION].get("fid", 0)) and not on(s):
					continue
				if Vector2(o.x, o.y).distance_to(at) <= r + float(SimAnger.SIZE.get(o.kind, 0.5)):
					_blast(sim, fid, CANNON_DMG, who)
					hit = true
		hit = Sim.Raid.shell(sim, at, r, CANNON_DMG, cid) or hit
		Sim.Spoils.landed(sim, at, r, true)
		sim.emit_event({"kind": "cannon", "what": "land", "id": int(x.get("id", 0)), "at": at, "r": r, "hit": hit, "pid": pid, "cid": cid})
		if hit:
			count(sim, pid, "shells", 1.0)


# ---------------------------------------------------------------- the emergency delivery

## What an emergency delivery would carry now: kit first, then shells, with a third kept for rations. only: just that good ("" = whatever the camp misses).
static func rush_load(state: Dictionary, cid: int, only := "") -> Dictionary:
	var out := {}
	var camp = state.get("builds", {}).get(Checks.camp_bid(state, cid))
	if camp == null or not state.companies.has(cid):
		return out
	var stock: Dictionary = state.companies[cid].stock
	var goods := []
	for g: String in stock:
		if Defs.GOODS.has(g) and Defs.GOODS[g].kind == "kit":
			goods.append(g)
	goods.sort()
	goods.append_array(["shell", "ration", "ammo"])
	var hold := RUSH_LOAD
	var food := 0 if only != "" else mini(mini(int(stock.get("ration", 0)), STORE_CAP - int(camp.store.get("ration", 0))), RUSH_LOAD / 3)
	for g: String in goods:
		if only != "" and g != only:
			continue
		var n := mini(mini(spare(stock, g), cap(g) - int(camp.store.get(g, 0))), hold - (maxi(0, food) if g == "shell" else 0))
		if n > 0:
			out[g] = n
			hold -= n
	return out


## "" = this player may order an emergency delivery now. Works on a guest's state.
static func can_rush(state: Dictionary, pid: int, only := "") -> String:
	if not Sim.together(state) or not state.get("players", {}).has(pid):
		return "Not in this mode"
	var cid := Sim.firm(state, pid)
	if Checks.camp_bid(state, cid) == 0:
		return "Set a siege camp first"
	if only != "" and not camp_takes(only):
		return "The camp has no use for that"
	var left := float(state.get("rush", {}).get("ready", 0.0)) - float(state.t)
	if left > 0.0:
		return "The next emergency delivery is ready in %d seconds" % ceili(left)
	if rush_load(state, cid, only).is_empty():
		return "Storage holds nothing the camp is missing"
	if float(state.companies[cid].cash) < RUSH_COST:
		return "An emergency delivery costs %s" % Defs.fmt(float(RUSH_COST))
	return ""


## orders{key: "rush"} or rush{}: for a price one load leaves storage and is at the camp fifteen seconds later, whatever the road looks like.
static func rush(sim: Sim, pid: int, args: Dictionary) -> String:
	var s := sim.state
	var only := Sim.word(args, "good")
	var no := can_rush(s, pid, only)
	if no != "":
		return no
	var cid := Sim.firm(s, pid)
	var c: Dictionary = s.companies[cid]
	var goods := rush_load(s, cid, only)
	for g: String in goods:
		c.stock[g] = int(c.stock[g]) - int(goods[g])
	var to := Checks.camp_at(s, cid)
	var from: Vector2 = sim.hq_pos(cid)
	sim.pay(cid, -float(RUSH_COST), "Emergency delivery", false, from)
	var r: Dictionary = s.get_or_add("rush", {"ready": 0.0, "loads": [], "n": 0})
	r.ready = s.t + (RUSH_COOL * 0.5 if Sim.Work.has(s, "short") else RUSH_COOL)
	r.n = int(r.get("n", 0)) + 1
	r.loads.append({"id": r.n, "t": s.t + RUSH_TIME, "goods": goods, "cid": cid, "pid": pid, "from": from, "to": to})
	sim.emit_event({"kind": "rush", "what": "sent", "id": r.n, "pid": pid, "cid": cid, "from": from, "to": to, "t": RUSH_TIME, "goods": goods.duplicate(), "cost": RUSH_COST, "ready": r.ready,
		"text": "Emergency delivery: %d seconds" % int(RUSH_TIME)})
	return ""


## Emergency loads arrive: into the camp's store, and whatever does not fit (or finds no camp) goes back to storage.
static func _rushes(sim: Sim) -> void:
	var s := sim.state
	var r: Dictionary = s.get("rush", {})
	if r.get("loads", []).is_empty():
		return
	for x: Dictionary in r.loads.duplicate():
		if s.t < float(x.t):
			continue
		r.loads.erase(x)
		var cid := int(x.cid)
		var camp = s.builds.get(sim._camps.get(cid, 0))
		var got := {}
		var sum := 0
		for g: String in x.goods:
			var n := int(x.goods[g])
			var fits := mini(n, cap(g) - int(camp.store.get(g, 0))) if camp != null else 0
			if fits > 0:
				camp.store[g] = int(camp.store.get(g, 0)) + fits
				got[g] = fits
				sum += fits
			if n - fits > 0 and s.companies.has(cid):
				sim.add_stock(cid, g, n - fits)
		var at: Vector2 = Sim.build_pos(camp) if camp != null else x.to
		sim.emit_event({"kind": "rush", "what": "landed", "id": int(x.get("id", 0)), "pid": int(x.pid), "cid": cid, "at": at, "goods": got, "lost": camp == null,
			"text": "The emergency delivery is here" if camp != null else "No camp: the delivery went back"})
		if sum > 0:
			sim.emit_event({"kind": "truck", "what": "supply", "cid": cid, "at": at, "goods": got, "rush": true})
			count(sim, int(x.pid), "hauled", float(sum))


# ---------------------------------------------------------------- the breaker shell

## Somebody of this company, to ask a question that needs a player. 0 = nobody.
static func _anyone(sim: Sim, cid: int) -> int:
	var crew := Sim.crew(sim.state, cid)
	return int(crew[0]) if not crew.is_empty() else 0


## "" = this player may order a breaker shell now. Works on a guest's state.
static func can_breaker(state: Dictionary, pid: int) -> String:
	if not Sim.together(state) or not state.get("players", {}).has(pid):
		return "Not in this mode"
	if not on(state):
		return "A breaker shell is for the siege"
	var g: Dictionary = state.siege
	if not g.get("breaker", {}).is_empty():
		return "A breaker shell is on its way"
	if String(g.get("hard", "")) == "":
		return "Nothing to break: he has not hardened"
	var cid := Sim.firm(state, pid)
	if Checks.camp_bid(state, cid) == 0:
		return "Set a siege camp first"
	if Sim.Raid.mortar_of(state, cid) == 0:
		return "A breaker shell needs a mortar at the camp"
	if float(state.companies[cid].cash) < BREAKER_COST:
		return "A breaker shell costs %s" % Defs.fmt(float(BREAKER_COST))
	return ""


## orders{key: "breaker"} or breaker{}: siege.breaker {} or {"at": "road"|"camp"|"air","t": when that ends,"pid"}.
static func breaker(sim: Sim, pid: int) -> String:
	var s := sim.state
	var no := can_breaker(s, pid)
	if no != "":
		return no
	var cid := Sim.firm(s, pid)
	var from: Vector2 = sim.hq_pos(cid)
	sim.pay(cid, -float(BREAKER_COST), "Breaker shell", false, from)
	s.siege.breaker = {"at": "road", "t": s.t + BREAKER_TIME, "pid": pid}
	sim.emit_event({"kind": "siege", "what": "breaker", "do": "sent", "stage": s.siege.stage, "family": s.siege.hard, "at": Checks.camp_at(s, cid), "from": from, "pid": pid, "cid": cid, "t": BREAKER_TIME,
		"text": "Breaker shell: at the camp in %d seconds" % int(BREAKER_TIME)})
	return ""


## Brings the breaker shell to the camp, has the mortar fire it and cracks him. While he is about to harden again it waits, so that it is never wasted on a hide he sheds.
static func _breaker(sim: Sim, cid: int, f: Dictionary) -> void:
	var s := sim.state
	var g: Dictionary = s.siege
	var b: Dictionary = g.get("breaker", {})
	if b.is_empty():
		return
	if b.at == "road" and s.t >= float(b.t):
		if Checks.camp_bid(s, cid) == 0:
			_breaker_back(sim, cid)
			return
		b.at = "camp"
		var store: Dictionary = s.builds[Checks.camp_bid(s, cid)].store
		var had := int(store.get("ammo", 0))
		store["ammo"] = maxi(had, mini(had + BREAKER_AMMO, cap("ammo")))
	if not g.warn.is_empty():
		return
	if b.at == "camp":
		var bid := Sim.Raid.mortar_of(s, cid)
		if bid == 0:                      # it lies at the camp until somebody builds a mortar again
			if Checks.camp_bid(s, cid) == 0:
				_breaker_back(sim, cid)
			return
		var gun: Dictionary = s.builds[bid]
		var from := Sim.build_pos(gun)
		var to := Vector2(f.x, f.y)
		var flight := clampf(from.distance_to(to) / SHELL_SPEED, 1.0, 3.0)
		gun.dir = from.angle_to_point(to)
		b.at = "air"
		b.t = s.t + flight
		sim.emit_event({"kind": "shell", "from": from, "to": to, "t": flight, "bid": bid, "cid": cid, "breaker": true})
	elif b.at == "air" and s.t >= float(b.t):
		var family := String(g.hard)
		var at := Vector2(f.x, f.y)
		g.breaker = {}
		g.hard = ""
		_blast(sim, int(g.fid), SHELL_DMG, sim.credit(cid))
		if sim.foes != null and sim.foes.has_method("stagger"):
			sim.foes.stagger(int(g.fid), BREAKER_STAGGER)
		sim.emit_event({"kind": "siege", "what": "breaker", "do": "broke", "stage": g.stage, "family": family, "at": at, "pid": int(b.pid), "cid": cid, "text": "The breaker shell cracked his hide"})


## A breaker shell that was paid for and never fired is paid back: the siege ended, or the camp fell.
static func _breaker_back(sim: Sim, cid: int) -> void:
	var g: Dictionary = sim.state.siege
	var b: Dictionary = g.get("breaker", {})
	g["breaker"] = {}
	if b.is_empty() or b.at == "air" or not sim.state.companies.has(cid):
		return
	sim.pay(cid, float(BREAKER_COST), "Breaker shell sent back", false, sim.hq_pos(cid))
	sim.emit_event({"kind": "siege", "what": "breaker", "do": "back", "stage": g.stage, "family": "", "at": sim.hq_pos(cid), "pid": int(b.pid), "cid": cid, "text": "The breaker shell went back. You have your %s again" % Defs.fmt(float(BREAKER_COST))})


## What would have helped most in a siege that is being lost, for the defeat card: "camp" | "mortar" | "shells" | "breaker" | "".
static func _help(sim: Sim, cid: int) -> String:
	if Checks.camp_bid(sim.state, cid) == 0:
		return "camp"
	if Sim.Raid.mortar_of(sim.state, cid) == 0:
		return "mortar"
	if float(_h(sim).get("dry", 0.0)) >= DRY_LONG:
		return "shells"
	return "breaker" if String(sim.state.siege.hard) != "" else ""


# ---------------------------------------------------------------- the ride

## "" = this player may ride there now ("hq" from the camp, "camp" from headquarters). Works on a guest's state.
static func can_ride(state: Dictionary, pid: int, to: String) -> String:
	if not Sim.together(state) or not state.get("players", {}).has(pid):
		return "Not in this mode"
	if to != "hq" and to != "camp":
		return "Ride where?"
	var cid := Sim.firm(state, pid)
	var f = state.get("fighters", {}).get(pid)
	if not f is Dictionary or not f.get("x") is float or not f.get("y") is float:
		return "You are not there"
	if f.get("down", false):
		return "You can't ride while you are down"
	var at := Vector2(f.x, f.y)
	var camp := Checks.camp_at(state, cid)
	var home: Variant = hq_at(state, cid)
	if camp == Vector2.INF or home == null:
		return "The ride runs between headquarters and a siege camp. Set a camp in the hills first"
	if to == "hq" and at.distance_to(camp) > RIDE_REACH:
		return "The ride home leaves from the siege camp: within %d m of it" % int(RIDE_REACH)
	if to == "camp" and at.distance_to(home) > CANNON_REACH:
		return "The ride to the camp leaves from headquarters: within %d m of it" % int(CANNON_REACH)
	return ""


## ride{to}: stand still for three seconds, unhurt, and you are at the other end.
static func ride(sim: Sim, pid: int, to: String) -> String:
	var s := sim.state
	var no := can_ride(s, pid, to)
	if no != "":
		return no
	var f: Dictionary = s.fighters[pid]
	var rides: Dictionary = s.get_or_add("rides", {})
	rides[pid] = {"to": to, "at": s.t + RIDE_TIME, "x": float(f.x), "y": float(f.y), "hp": float(f.get("hp", 0.0))}
	sim.emit_event({"kind": "ride", "what": "start", "pid": pid, "cid": Sim.firm(s, pid), "to": to, "at": Vector2(f.x, f.y), "t": RIDE_TIME})
	return ""


static func _rides(sim: Sim) -> void:
	var s := sim.state
	var rides: Dictionary = s.get("rides", {})
	if rides.is_empty():
		return
	for pid: int in rides.keys():
		var r: Dictionary = rides[pid]
		var at := sim.where(pid)
		if at == Vector2.INF or not s.players.has(pid):          # they left the table
			rides.erase(pid)
			continue
		var cid := Sim.firm(s, pid)
		var hp := float(s.fighters[pid].get("hp", 0.0)) if s.fighters[pid].get("hp") is float else float(r.hp)
		var why := ""
		if sim.is_down(pid) or hp < float(r.hp) - 0.5:
			why = "hurt"
		elif at.distance_to(Vector2(r.x, r.y)) > RIDE_SLACK:
			why = "moved"
		elif s.t >= float(r.at) and can_ride(s, pid, String(r.to)) != "":
			why = "gone"                  # the camp fell meanwhile
		if why != "":
			rides.erase(pid)
			sim.emit_event({"kind": "ride", "what": "cancel", "pid": pid, "cid": cid, "to": r.to, "at": at, "why": why})
			continue
		r.hp = hp
		if s.t < float(r.at):
			continue
		rides.erase(pid)
		var to: Vector2 = (sim.hq_pos(cid) + Vector2(0, 4.0) if r.to == "hq" else Checks.camp_at(s, cid) + Vector2(0, 3.2)) + Vector2((pid - 1) * 1.1, 0)
		sim.emit_event({"kind": "ride", "what": "done", "pid": pid, "cid": cid, "to": r.to, "from": at, "at": to})
		sim.emit_event({"kind": "warp", "cid": cid, "pid": pid, "at": to})
		s.fighters[pid].x = to.x
		s.fighters[pid].y = to.y
