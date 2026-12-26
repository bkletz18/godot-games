class_name Foes
extends RefCounted
## Creatures, hired guards and bosses: how they think, move, strike and get hurt. Runs on the host and works on sim.state.
## Guns, spells, shots, zones and ultimates are in arsenal.gd.
## Each foe carries two fields beyond the contract: "dealt" {pid: damage, or -cid for a company's towers and fences} for splitting loot, and "target", the company it raids.
## Ids here: a fighter is a pid (dealt, heat, shots a player fired, zones, mags, ults); f.cid, f.from, f.target and b.cid are companies. firm(pid) joins them.

const SMOKED := 3.0                   # metres a creature in smoke still strikes at
const AGGRO := 11.0
const DROP := 18.0
const TOKENS := 2                     # creatures allowed to swing at one fighter at the same time
const TOKENS_BOSS := 1                # fewer while a boss is on them
const ARENA := 34.0
## The siege with four or more players: he lobs a charge at somebody he is NOT fighting. It lies there, then bursts (Attacks.STUCK): walk or roll away
const TEAM_HURT := 0.1                 # and how much harder his blows land in a siege for each fighter past the second: friends help each other up
const TEAM_SIEGE := 0.95               # of his health for each more fighter in a siege, 0.7 for bosses met any other way
const THROW_FROM := 4                 # players
const THROW_EVERY := 7.0              # seconds with four, THROW_LESS fewer for each more
const THROW_LESS := 1.0
const ROAR := 1.7
const TILT := [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9]
const HEAL_LEFT := 6.0
const ROCK := 1                       # kinds of solid cell
const HOUSE := 2
const FENCE := 3
const BASE := 4                       # a wall, gun or core of an enemy base (Sim.Raid). Its own gate lets its creatures through
const DETOUR := 16.0                  # metres further than the straight line that a creature walks round a fence before it breaks through
const ULT_PAST := 0.1                 # an ultimate may carry on this far into a boss's next phase, never through it
const LATE := 4.0                     # metres of slack for a guest whose position is up to 150 ms old
## The Warden in a siege (state.siege, written by the business agent)
const SIEGE_PHASES := [1.0, 0.66, 0.33]      # his phases begin where the siege's stages do
const ROAR_REST := 6.0                # a second reason to roar within this long passes without one
const ROOT_MORE := 3.0                # rooted: how much more often he picks a ring or a rain of rocks
const ROOT_SOON := 0.5                # and how much sooner those are ready again
## Launch: a creature thrown by the last blow of a combo, a heavy blow with power, or a pull
const LAUNCH_TIME := 0.3              # seconds in the air
const LAUNCH_MOST := 8.0              # metres at the very most
const LAUNCH_HEAVY := 0.4             # share of the way for the big ones that never flinch, and only power moves them
const LAUNCH_WALL := 22.0             # damage when the flight ends at a rock or a building
const LAUNCH_HIT := 16.0              # damage to both when it flies into another creature
const LAUNCH_POSTURE := 80.0          # and what that does to the other one's balance
const NUDGE := 0.14                   # metres every blow moves a small creature, so each hit shows
const POWER_TRUST := 0.75             # levels of power the host believes a basic blow can build
## The Takeover
const TAKE_SPEED := 1.6               # the body walks this much faster with a rider
const TAKE_QUICK := 0.55              # and winds its blows up in this share of the time
const TAKE_DMG := 2.6                 # what its blows do to other creatures, times their own number
const TAKE_BOOM := 90.0               # the body bursts when the rider leaps out
const TAKE_R := 3.6
const TAKE_POSTURE := 60.0
## Round 5, a shared company only (versus plays as before): the leash, and who may fight in a boss's arena. All first guesses
const LEASH_FAR := 40.0               # metres from where it woke: further than that it lets go
const LEASH_TIME := 12.0              # seconds in which neither it nor the fighter it is after traded a blow with anything (landed, guarded, parried, taken): the same
const LEASH_REST := 4.0               # seconds at home before it wakes again. A blow wakes it sooner
const LEASH_HEAL := 0.25              # of its health a second on the way home. Nothing bites it on that walk
const LEASH_SPEED := 1.3              # times its usual pace on the way home
const LEASH_HOME := 4.0               # metres from home that count as there
const LEASH_MOST := 30.0              # seconds: by then it is home wherever it stands (something was in the way)
const ARENA_OFF := 8.0                # metres outside a boss's arena where a creature that had its home inside settles instead

var st: Dictionary
var t := 0.0
var _sim: WeakRef                     # the sim owns us, so a plain reference would never be freed
var _world: Object
var _emits := false
var _hurts := false
var rng := RandomNumberGenerator.new()
var _ai := {}                         # fid -> private memory, rebuilt when missing (after loading)
var _next := 1
var _seq := 1
var shot_n := 1
var shot_info := {}                   # shot id -> what only the host needs to know
var spiked := {}
var cast_n := 0
var feeds := {}                       # pid -> see Arsenal.feed_blow: which swing loaded a bullet last
var mags := {}                        # cid -> {"gun","n","t"}: the host's own count of what's loaded
var manas := {}
var ults := {}                        # cid -> its running ultimate
var ult_end := {}
var _fence := {}                      # cell index -> [bid, owner]
var _grid := AStarGrid2D.new()
var _solid := PackedByteArray()       # ROCK (or water), HOUSE or FENCE
var _rock := PackedByteArray()
var _house := {}                      # cell index -> bid
var _rift_key := ""
var later := []                       # blows that land by themselves in a moment: {"t","at","cid","n"}
var rolled := {}                      # cid -> when that fighter last rolled
var parried := {}                     # cid -> when it last parried
var _was := {}                        # cid -> its act a step ago
var _combo := {}                      # cid -> hits towards the next sponsored bolt
var _once := {}                       # trait + cid -> when it last went off
var _trucks := false
var _built := []
var _built_n := -1
var _built_at := 0.0
var _base_v := 0                      # what the enemy base looked like at the last look
var _by_cid := {}                     # cid -> [bid]
var boss_hp: float:                   # the host's difficulty
	get:
		var s: Object = _sim.get_ref()
		return s.boss_hp if s != null and "boss_hp" in s else 1.0
var _tokens := {}                     # target key -> attackers
var _pos := PackedVector2Array()
var _tick := 0
var _paths := 0
var hostile := []
var friendly := []
var _strikes := {}
var casts := {}
var _blow := {}                       # cid -> [act, its time, cuts of it that nests have felt]
var _pow := {}                        # pid -> [levels of power the host believes, when the last heavy blow began, the level that blow was allowed]
var beams := {}                       # pid -> [when the beam began, when it last bit]
const Moves := preload("res://combat/moves.gd")
const Forged := preload("res://combat/forged.gd")      # 6.3: what the abilities from the forge do
var _leashed := false                 # this step: a shared company, where creatures let go and keep out of boss fights
var _fought := {}                     # pid -> when that fighter last traded a blow with any creature: a fight that goes on holds all of them
var _ring := Vector2.INF              # this step: the middle of the arena of a boss that is being fought, INF when there is none
var deck: Dictionary = DeckFx.fresh()      # what the cards on the players' moves are up to (combat/deck_fx.gd)
var mv: Dictionary = Moves.fresh()    # 5.6: drawn attacks, class ultimates and caught shots that are running (see combat/moves.gd)


func _init(sim: Object) -> void:
	_sim = weakref(sim)
	_emits = sim.has_method("emit_event")
	_hurts = sim.has_method("hurt_build")
	_world = sim.get("world")
	st = sim.state
	rng.seed = int(st.get("seed", 1)) + 77
	_rock.resize(Defs.MAP.x * Defs.MAP.y)
	_grid.region = Rect2i(Vector2i.ZERO, Defs.MAP)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	_trucks = sim.has_method("hurt_truck")
	if _world is World:
		_rock.fill(ROCK)              # closed country is solid, so only the open part has to be looked at
		_grid.fill_solid_region(_grid.region)
		_read_rocks(Defs.RIFT)
		_read_rocks(Defs.TOWN)
		_read_rocks(World.Halls.AREA)
		_read_rocks(World.open_land())
	else:
		_read_rocks(_grid.region)


func _read_rocks(part: Rect2i) -> void:
	var can := _world != null and _world.has_method("blocked")
	_rift_key = str(_world.get("rift_key")) if _world != null else ""
	for y in range(part.position.y, part.end.y):
		for x in range(part.position.x, part.end.x):
			var hard: bool = can and _world.blocked(x, y)
			_rock[y * Defs.MAP.x + x] = ROCK if hard else 0
			_grid.set_point_solid(Vector2i(x, y), hard)
	_solid = _rock.duplicate()
	_built_n = -1                     # buildings go back in at the next look
	for a: Dictionary in _ai.values():
		a.path_left = 0.0


static func in_rift(p: Vector2) -> bool:
	return World.in_rift(p)


## Called first by everything public: loading a save may have replaced the whole state
func _fresh() -> void:
	var sim: Object = _sim.get_ref()
	if sim != null:
		st = sim.state
	for k: String in ["foes", "fighters", "builds"]:
		if not st.has(k):
			st[k] = {}
	for k: String in ["shots", "zones"]:
		if not st.has(k):
			st[k] = []
	if _world != null and str(_world.get("rift_key")) != _rift_key:
		_read_rocks(Defs.RIFT)


## Events about what a fighter did carry "pid" (who) and "cid" (their company).
const BY_FIGHTER := ["foe_hit", "shot", "cast", "ult", "trait", "build_hit", "kit", "ride", "launch", "beam", "move", "card"]


func emit(e: Dictionary) -> void:
	if e.get("kind", "") in BY_FIGHTER and e.has("cid") and not e.has("pid"):
		e.pid = maxi(int(e.cid), 0)
		e.cid = firm(int(e.cid))
	if _emits:
		var sim: Object = _sim.get_ref()
		if sim != null:
			sim.emit_event(e)


## For a creature cid is the company it raids (0 = none, it just roams). For a guard it's the owner.
## more: "elite" (true, or 2 for a mini-boss), "traits": [ids from Gear.TRAITS], "hp": multiplier, "from": the company that sent it, which it leaves alone
func spawn(kind: String, at: Vector2, cid: int = 0, more := {}) -> int:
	_fresh()
	var d: Dictionary = Attacks.FOES.get(kind, {})
	if d.is_empty():
		return 0
	for k: int in st.foes:
		_next = maxi(_next, k + 1)
	var fid := _next
	_next += 1
	var own := kind == "guard"
	st.foes[fid] = {"kind": kind, "x": at.x, "y": at.y, "dir": rng.randf_range(-PI, PI), "hp": float(d.hp), "max": float(d.hp), "posture": 0.0, "cid": cid if own else 0,
		"act": "spawn", "act_t": 0.0, "atk": {}, "stag": 0.0, "slow": 0.0, "phase": 1, "dealt": {}, "target": 0 if own else cid, "home": at}
	if int(more.get("from", 0)) != 0:
		st.foes[fid].from = int(more.from)
	if more.get("elite", false):
		make_elite(fid, 2 if more.elite is int and more.elite > 1 else 1, more.get("traits", []))
	if more.has("hp"):
		st.foes[fid].max *= float(more.hp)
		st.foes[fid].hp = st.foes[fid].max
	return fid


## 5.9: this creature leads its pack and carries that move (a Specials.LEADERS id): tougher, named, and it uses the move
func make_leader(fid: int, move: String, more_hp := 1.0) -> void:
	var l: Dictionary = Moves.Specials.LEADERS.get(move, {})
	if l.is_empty() or not st.foes.has(fid):
		return
	make_elite(fid, 1, [l.trait])
	var f: Dictionary = st.foes[fid]
	f.lead = move
	f.max *= float(l.hp) * more_hp
	f.hp = f.max


## rank 1: a tougher one with a trait. 2: a mini-boss with two. Traits an elite can't use, or missing ones, are drawn by lot
func make_elite(fid: int, rank := 1, with: Array = []) -> void:
	_fresh()
	if not st.foes.has(fid):
		return
	var f: Dictionary = st.foes[fid]
	rank = clampi(rank, 1, 2)
	var pool := Gear.elite_traits()
	var got := []
	for id: Variant in with:
		if id in pool and not id in got:
			got.append(id)
	while got.size() < maxi(rank, mini(with.size(), 3)):
		var id: String = pool[rng.randi() % pool.size()]
		if not id in got:
			got.append(id)
	f.elite = rank
	f.traits = got
	f.max *= Attacks.ELITE_HP[rank]
	f.hp = f.max


func has(f: Dictionary, id: String) -> bool:
	return f.has("traits") and id in f.traits


## Does this company's fighter hold an item with that trait?
func perk(cid: int, id: String) -> bool:
	return Gear.held(company(cid)).traits.has(id)


func _tell(id: String, at: Vector2, cid := 0, fid := 0) -> void:
	emit({"kind": "trait", "id": id, "at": at, "cid": cid, "fid": fid})


## True once every so many seconds
func _now_and_then(key: String, every: float) -> bool:
	if t - _once.get(key, -99.0) < every:
		return false
	_once[key] = t
	return true


func wake_boss(kind := "warden") -> int:
	_fresh()
	if st.get("boss", 0) != 0 and st.foes.has(st.boss):
		return st.boss
	var at := (Vector2(Defs.PORTAL_CLAIM) + Vector2.ONE * 0.5) * Defs.CLAIM * Defs.CELL
	if not Attacks.FOES.get(kind, {}).get("boss", false):
		kind = "warden"
	var fid := spawn(kind, at, 0)
	st.foes[fid].max *= boss_hp
	st.foes[fid].hp = st.foes[fid].max
	st.boss = fid
	st.boss_kind = kind
	_act(st.foes[fid], "roar")
	emit({"kind": "boss", "what": "wake", "fid": fid, "boss": kind})
	return fid


## A boss asleep in its lair: harmless and blind until a siege begins (state.siege.phase == "fight") or somebody strikes it.
## tough: share of its normal health (a failed siege makes him weaker). state.boss stays 0 until it wakes.
func sleep_boss(kind: String, at: Vector2, tough := 1.0) -> int:
	_fresh()
	if not Attacks.FOES.get(kind, {}).get("boss", false):
		kind = "warden"
	var fid := spawn(kind, at, 0)
	var f: Dictionary = st.foes[fid]
	f.lair = true
	f.tough = tough
	f.max = _boss_max(f)
	f.hp = f.max
	f.dir = PI * 0.5
	_act(f, "sleep")
	return fid


## A boss's health before more fighters join in
func _boss_max(f: Dictionary) -> float:
	return float(Attacks.FOES[f.kind].hp) * boss_hp * float(f.get("tough", 1.0))


func _wake(fid: int, f: Dictionary) -> void:
	if not Attacks.FOES[f.kind].get("boss", false):
		_act(f, "idle")
		return
	st.boss = fid
	st.boss_kind = f.kind
	_roar(f, _mind(fid, f), true)
	emit({"kind": "boss", "what": "wake", "fid": fid, "boss": f.kind})


## must: a new phase always roars. Anything else waits its turn: never twice in a row, never out of a stagger
func _roar(f: Dictionary, a: Dictionary, must := false) -> void:
	if not must and (t - float(a.roar_t) < ROAR_REST or f.act in ["stagger", "held"]):
		return
	a.roar_t = t
	f.atk = {}
	f.stag = 0.0
	_act(f, "roar")


## state.siege while it is being fought, else {}
func siege() -> Dictionary:
	var s: Dictionary = st.get("siege", {})
	return s if s.get("phase", "") == "fight" else {}


## The family the boss of the siege is hardened against right now, or ""
func hard() -> String:
	return String(siege().get("hard", ""))


## Stage 2 with an anchor standing: he stays where he is
func rooted() -> bool:
	var s := siege()
	if int(s.get("stage", 0)) < 2:
		return false
	for x: Dictionary in s.get("anchors", []):
		if float(x.get("hp", 0.0)) > 0.0:
			return true
	return false


func _phases(f: Dictionary) -> Array:
	return SIEGE_PHASES if f.kind == "warden" and not siege().is_empty() else Attacks.phases_of(f.kind)


## What a player carries: Gear.kit_stats of their kit. Nothing for anything that isn't a player
func kit(pid: int) -> Dictionary:
	return Gear.perks(company(pid)) if pid > 0 else Gear.kit_stats([])      # 5.7: read for the player's stored class


## Sets a mark on a creature and tells the view. what: "mark", "pin", "crack", "short", "dose" or "cold"
func brand(fid: int, what: String, pid: int) -> void:
	var f: Dictionary = st.foes.get(fid, {})
	if f.is_empty() or f.act == "dead" or f.cid != 0:
		return
	if float(f.get(what, 0.0)) <= 0.0:
		emit({"kind": "kit", "what": what, "fid": fid, "at": Vector2(f.x, f.y), "cid": pid})
	f[what] = Gear.KIT_TUNE[what + "_time"] + Arsenal.stat(self, pid, what + "_long")


## A charge on the ground that goes off by itself: a roll's, or a kill's
func charge(at: Vector2, pid: int, fuse: float, dmg: float, r: float, posture: float) -> void:
	var k := kit(pid)
	st.zones.append({"kind": "charge", "x": at.x, "y": at.y, "r": r * (1.0 + float(k.get("blast_r", 0.0))), "left": fuse, "cid": pid,
		"dmg": dmg * (1.0 + float(k.get("blast", 0.0))), "posture": posture})


## The charge an Explosives expert leaves behind, from a roll or a flash. With four blast items it bursts a second time (5.9), which also counts
## against a lone boss, where there is nothing to kill in a chain.
func drop_charge(at: Vector2, pid: int) -> void:
	var k: Dictionary = Gear.KIT_TUNE
	var more := 1.0 + Arsenal.stat(self, pid, "charge_dmg")
	charge(at, pid, k.charge_fuse, k.charge_dmg * more, k.charge_r, k.charge_posture)
	if kit(pid).chain:
		charge(at, pid, k.charge_fuse + k.chain_fuse, k.chain_dmg * more, k.charge_r, k.chain_posture)


## Turns a creature into a friend of that company
func tame(fid: int, cid: int) -> void:
	_fresh()
	if st.foes.has(fid):
		var f: Dictionary = st.foes[fid]
		f.cid = cid
		f.target = 0
		f.home = Vector2(f.x, f.y)
		f.atk = {}
		f.hp = maxf(f.hp, f.max * 0.6)
		_act(f, "idle")
		_ai.erase(fid)


## Damage from anything that isn't a fighter's own strike. cid gets the credit. how: "tower", "fence"... Returns what it really took.
func hurt(fid: int, n: float, cid: int = 0, posture: float = 0.0, how := "tower") -> float:
	_fresh()
	return damage(fid, n, cid, posture, how)


## Hostile creatures pressed against this building, or attacking it. For fences: who gets the shock
func touching(bid: int) -> Array:
	_fresh()
	var out := []
	if not st.builds.has(bid):
		return out
	var box := _rect(st.builds[bid])
	for fid: int in st.foes:
		var f: Dictionary = st.foes[fid]
		if f.cid != 0 or f.act == "dead":
			continue
		var p := Vector2(f.x, f.y)
		var gap := p.distance_to(p.clamp(box.position, box.end))
		if gap <= Attacks.radius_of(f) + 0.35 or (f.act == "attack" and raids(fid) == bid and gap <= Attacks.radius_of(f) + 2.5):
			out.append(fid)
	return out


## The building a creature is after, or 0
func raids(fid: int) -> int:
	return _ai[fid].id if _ai.has(fid) and _ai[fid].what == "build" else 0


## What a player fights with: their own gear and what their company lends (Sim.look). {} for anything that isn't a player.
func company(pid: int) -> Dictionary:
	return Sim.look(st, pid) if pid > 0 else {}


## The company a fighter belongs to. A negative id is a company's own credit (towers, fences).
func firm(pid: int) -> int:
	return Sim.firm(st, pid)


## Holds a creature still for an ultimate
func hold(fid: int) -> void:
	var f: Dictionary = st.foes[fid]
	if f.get("shut", false):
		return
	if f.act == "sleep":
		_wake(fid, f)
	if f.act == "stagger":
		f.posture = 0.0
	f.stag = 0.0
	f.atk = {}
	_act(f, "held")


func release(fid: int) -> void:
	for u: Dictionary in ults.values():
		if u.fid == fid:
			return
	if st.foes.has(fid) and st.foes[fid].act == "held":
		_mind(fid, st.foes[fid]).gap = 0.9
		_act(st.foes[fid], "idle")


## Dragged towards a void well. Bosses don't budge, heavy ones barely
func pull(fid: int, to: Vector2, dt: float) -> void:
	var f: Dictionary = st.foes[fid]
	var d: Dictionary = Attacks.FOES[f.kind]
	if d.get("boss", false) or f.act == "held":
		return
	var here := Vector2(f.x, f.y)
	var p := _slide(here, here.move_toward(to, dt * 3.4 / (d.rad + 0.3)), d.rad, f.cid)
	f.x = p.x
	f.y = p.y


## Is a shield between this creature and the place a hit comes from? The Repo Man's hangs open after a parry, and behind each of his own blows
func shielded(f: Dictionary, from: Vector2) -> bool:
	var d: Dictionary = Attacks.FOES[f.kind]
	if d.has("opens") and (f.get("open", 0.0) > 0.0 or f.act == "roar" or f.act == "attack" and not f.atk.is_empty() and f.act_t > f.atk.windup):
		return false
	return d.has("shield") and not f.act in ["stagger", "held", "flinch"] and absf(angle_difference(f.dir, (from - Vector2(f.x, f.y)).angle())) < d.shield


## The place a fighter says it did something from, if that's believable
func near_me(at: Vector2, e: Dictionary, far: float) -> Vector2:
	return e.at if e.get("at") is Vector2 and e.at.distance_to(at) < far else at


func step(dt: float) -> void:
	_fresh()
	t += dt
	_tick += 1
	_paths = 0
	_refresh_builds()
	hostile = []
	friendly = []
	_tokens = {}
	_pos.clear()
	_leashed = st.get("mode", "versus") == "together"
	_ring = _arena_now() if _leashed else Vector2.INF
	for fid: int in st.foes:
		var f: Dictionary = st.foes[fid]
		_pos.append(Vector2(f.x, f.y))
		if f.act == "dead":
			continue
		if f.cid != 0:
			friendly.append(fid)
		else:
			hostile.append(fid)
		if f.act == "attack" and _ai.has(fid):
			var key: String = _ai[fid].key
			_tokens[key] = _tokens.get(key, 0) + 1
	_watch(dt)
	for fid: int in st.foes.keys():
		if st.foes.has(fid):
			_step_foe(fid, st.foes[fid], dt)
	for fid: int in _ai.keys():
		if not st.foes.has(fid):
			_ai.erase(fid)
	Arsenal.step_ults(self, dt)
	Moves.step(self, dt)
	DeckFx.step(self, dt)
	_nests(dt)
	Arsenal.step_shots(self, dt)
	Arsenal.step_zones(self, dt)


## Traits that answer to what a fighter does with its feet and its heavy blows, and echoes
func _watch(dt: float) -> void:
	for cid: int in st.fighters:
		var p: Dictionary = st.fighters[cid]
		var act: String = p.get("act", "")
		var at := Vector2(p.x, p.y)
		if act == "roll":
			rolled[cid] = t
			if _was.get(cid, "") != "roll":
				var k := kit(cid)
				if k.turrets > 0:
					Moves.Six.turret(self, cid, at)
				if k.charge and _now_and_then("charge%d" % cid, maxf(Gear.KIT_TUNE.charge_least, Gear.KIT_TUNE.charge_wait + float(k.get("charge_wait", 0.0)))):
					drop_charge(at, cid)
					if Arsenal.stat(self, cid, "charge_two") > 0.0:      # 6.3, skills
						drop_charge(at + Vector2.from_angle(p.get("dir", 0.0)) * SkillTree.APART, cid)
				if Arsenal.stat(self, cid, "roll_chill") > 0.0:
					for fid: int in near(at, SkillTree.ROLL_CHILL):
						Moves.Six.chill(self, fid, cid)
			if _was.get(cid, "") != "roll" and perk(cid, "coldcalling"):
				st.zones.append({"kind": "frost", "x": at.x, "y": at.y, "r": Gear.TUNE.frost_r, "left": Gear.TUNE.frost_time, "soft": true})
		elif (Fighter.is_heavy(act) or act == "own" and String(p.get("own_what", "")) == "heavy" and Gear.WEAPONS.has(String(p.get("own", "")))) and perk(cid, "acquisitive"):
			if p.get("act_t", 9.0) < (Arsenal.Own.timing(String(p.own), "heavy").get("w", 0.0) if act == "own" else Fighter.swing_of(act, p.get("weapon", "pipe")).w):
				if _was.get(cid, "") != act:
					_tell("acquisitive", at, cid)
				var spot := at + Vector2.from_angle(p.get("dir", 0.0)) * 1.6
				for fid: int in near(at, Gear.TUNE.pull):
					pull(fid, spot, dt * 2.0)
		_was[cid] = act
	for i in range(later.size() - 1, -1, -1):
		var e: Dictionary = later[i]
		if t >= e.t:
			later.remove_at(i)
			_tell("echoing", e.at, e.cid)
			for fid: int in near(e.at, 1.4):
				damage(fid, e.n, e.cid, 4.0, "melee")


# ---- nests ----

## What fighters do to creature nests. Nests stand still and never strike, so the host works it out from the swings, shots and zones it sees anyway.
func _nests(dt: float) -> void:
	var all := _stones()
	if all.is_empty() or st.fighters.is_empty():
		return
	for cid: int in st.fighters:
		_nest_blow(cid, st.fighters[cid], all)
	for s: Dictionary in st.shots:
		if s.cid == 0 or s.fid != 0 and not s.get("back", false):
			continue
		var info: Dictionary = shot_info.get(s.id, {})
		var from := Vector2(s.x, s.y)
		var to := from + Arsenal.way_of(s) * float(s.get("spd", Attacks.SHOTS[s.kind].spd)) * minf(dt, maxf(0.0, s.left))
		for id: Variant in all:
			var at := Vector2(all[id].x, all[id].y)
			if all[id].has("hx"):          # a part of a base is a box
				at = _on_box(all[id], Geometry2D.get_closest_point_to_segment(at, from, to))
			var by := Geometry2D.get_closest_point_to_segment(at, from, to)
			if all[id].hp <= 0.0 or info.is_empty() or info.hit.has("nest%s" % id) or by.distance_to(at) > (0.2 if all[id].has("hx") else SimNests.SIZE) + Attacks.SHOTS[s.kind].rad:
				continue
			info.hit["nest%s" % id] = true
			var how: String = info.get("how", "spell")
			if info.get("blast", 0.0) <= 0.0 or how == "spell":      # a shell's blast does it instead, a magic one's doesn't reach things
				_hurt_nest(id, info.get("dmg", Attacks.SHOTS[s.kind].dmg * info.get("power", 1.0)), s.cid, how)
			if info.get("blast", 0.0) > 0.0 or info.hit.size() > info.get("pierce", Attacks.SHOTS[s.kind].get("pierce", 0)):
				s.x = by.x                # it ends here, and a shell goes off
				s.y = by.y
				s.left = 0.0
				info.bounces = 0          # nor does it bounce off
				break
	for z: Dictionary in st.zones:
		var n := 0.0
		match z.kind:
			"spikes": n = 26.0 if z.wait > 0.0 and z.wait <= dt else 0.0
			"void": n = 7.0 if z.tick <= dt else 0.0
			"meteor": n = 125.0 if z.left <= dt else 0.0
		if n > 0.0 and int(z.get("cid", 0)) != 0:
			for id: Variant in _nests_near(Vector2(z.x, z.y), z.r):
				var key := "spikes%d/%s" % [z.get("n", 0), id]
				if z.kind != "spikes" or _now_and_then(key, 1.5):
					_hurt_nest(id, n * z.get("power", 1.0), z.cid, "spell")


## Each cut of a fighter's swing that reaches a nest counts once.
func _nest_blow(cid: int, p: Dictionary, all: Dictionary) -> void:
	var act: String = p.get("act", "")
	if not Fighter.SWINGS.has(act) or p.get("down", false):
		_blow.erase(cid)
		return
	var time: float = p.get("act_t", 0.0)
	var was: Array = _blow.get(cid, ["", 0.0, 0])
	if was[0] != act or time < was[1]:
		was = [act, time, 0]
	was[1] = time
	_blow[cid] = was
	var weapon := owned(cid, "weapon", p.get("weapon", "pipe"))
	var s := Fighter.swing_of(act, weapon)
	if time < s.w:
		return
	var due := mini(s.hits, 1 + int((time - s.w) / s.gap)) if s.hits > 1 else 1
	var cuts: int = due - was[2]
	was[2] = due
	if cuts <= 0:
		return
	var at := Vector2(p.x, p.y)
	for id: Variant in all:
		var box: bool = all[id].has("hx")
		if all[id].hp > 0.0 and Fighter.reaches(s, at, p.get("dir", 0.0), _on_box(all[id], at) if box else Vector2(all[id].x, all[id].y), 0.3 if box else SimNests.SIZE):
			_hurt_nest(id, cuts * s.dmg * Defs.WEAPONS.get(weapon, Defs.WEAPONS.pipe).dmg * (1.0 + Arsenal.stat(self, cid, "melee")) * Arsenal.hone(self, cid, weapon), cid, "heavy" if Fighter.is_heavy(act) else "melee")


## The spells that hit at once.
func _nest_spell(cid: int, spell: String, at: Vector2, dir: float) -> void:
	var power := Arsenal.spell_power(self, cid)
	match spell:
		"frost":
			for id: Variant in _nests_near(at, 5.0):
				_hurt_nest(id, 8.0 * power, cid, "spell")
		"chain":
			for id: Variant in _nests_near(at + Vector2.from_angle(dir) * 3.0, 8.0):
				_hurt_nest(id, 30.0 * power, cid, "spell")


func _nests_near(at: Vector2, r: float) -> Array:
	var all := _stones()
	return all.keys().filter(func(id: Variant) -> bool: return all[id].hp > 0.0 and at.distance_to(_on_box(all[id], at)) <= r + (0.0 if all[id].has("hx") else SimNests.SIZE))


## The point of a thing that stands still nearest to p: its middle, or for a part of a base the edge of its box
static func _on_box(x: Dictionary, p: Vector2) -> Vector2:
	var at := Vector2(x.x, x.y)
	if not x.has("hx"):
		return at
	var half := Vector2(x.hx, x.hy)
	return p.clamp(at - half, at + half)


## Everything that stands still and can be struck: nests by their id, a siege's anchors as "a<id>", the parts of an enemy base as "b<i>"
func _stones() -> Dictionary:
	var anchors: Array = siege().get("anchors", [])
	var parts: Dictionary = _parts()
	if anchors.is_empty() and parts.is_empty():
		return st.get("nests", {})
	var all: Dictionary = st.get("nests", {}).duplicate()
	all.merge(parts)
	for x: Dictionary in anchors:
		all["a%d" % int(x.get("id", 0))] = x
	return all


## The parts of an enemy base, while a fighter is near enough to strike one
func _parts() -> Dictionary:
	var base: Dictionary = Sim.Raid.base(st)
	if base.get("held", "") != "them":
		return {}
	for p: Dictionary in st.fighters.values():
		if Sim.Raid.off(base, Vector2(p.x, p.y)) < 45.0:
			return Sim.Raid.stones(st)
	return {}


## Blasts reach nests and anchors too
func blast_stones(at: Vector2, r: float, n: float, cid: int) -> void:
	for id: Variant in _nests_near(at, r):
		_hurt_nest(id, n, cid, "blast")


## id: a nest's id, or "a<id>" for an anchor. The sim decides what it loses: hurt_nest, hurt_anchor(id, n, pid, how)
func _hurt_nest(id: Variant, n: float, cid: int, how: String) -> void:
	var sim: Object = _sim.get_ref()
	if id is String:
		var aid := int(String(id).substr(1))
		if String(id).begins_with("b"):
			if sim != null and sim.has_method("hurt_part"):
				sim.hurt_part(aid, n, cid, how)
			return
		if sim != null and sim.has_method("hurt_anchor"):
			sim.hurt_anchor(aid, n, cid, how)
		else:
			for x: Dictionary in siege().get("anchors", []):
				if int(x.get("id", 0)) == aid:
					x.hp = maxf(0.0, float(x.hp) - n)
	elif sim != null and sim.has_method("hurt_nest"):
		sim.hurt_nest(id, n, cid, how)


# ---- one creature ----

func _mind(fid: int, f: Dictionary) -> Dictionary:
	if not _ai.has(fid):
		if not f.has("home"):
			f.home = Vector2(f.x, f.y)
		if not f.has("dealt"):
			f.dealt = {}
		_ai[fid] = {"what": "", "id": 0, "key": "", "look": rng.randf() * 0.4, "gap": rng.randf_range(0.3, 1.2), "cd": {}, "side": 1.0 if rng.randf() < 0.5 else -1.0, "tilt": 0,
			"push": Vector2.ZERO, "path": PackedVector2Array(), "pi": 0, "path_left": 0.0, "mark": Vector2(f.x, f.y), "mark_t": 0.0, "landed": false, "done": {}, "heat": {}, "last": "",
			"poise": -9.0, "flinch": -9.0, "alone": 0.0, "roar_t": -99.0, "warned": -1.0, "shot": 0, "parried": {}, "met": {}, "at": Vector2.ZERO, "trad": 0.0, "swap": 0.0, "roam": Vector2(f.x, f.y), "summoned": false, "strafe": 0.0, "bleed_t": 0.0, "bleed_by": 0, "fence": 0, "wall": 0, "wall_until": 0.0, "tries": 0, "held": 0.0, "hop": 0.0, "hop_at": -9.0, "hop_way": Vector2.ZERO, "burn_t": 0.0, "burn_by": 0, "hit_by": 0, "echo": false,
			"woke": Vector2(f.x, f.y), "touch": t, "calm": 0.0, "back_t": 0.0, "mad": {}}
	return _ai[fid]


func _act(f: Dictionary, a: String) -> void:
	f.act = a
	f.act_t = 0.0


func _step_foe(fid: int, f: Dictionary, dt: float) -> void:
	var a := _mind(fid, f)
	var d: Dictionary = Attacks.FOES[f.kind]
	for k: String in ["mark", "pin", "crack", "short", "dose", "cold", "served", "open", "tar", "smoke", "canary", "hens"]:
		if f.get(k, 0.0) > 0.0:
			f[k] = maxf(0.0, f[k] - dt)
	if f.act == "sleep":
		f.act_t += dt
		if d.get("boss", false) and not siege().is_empty():
			_wake(fid, f)
		return
	if f.get("burst", false) and f.act == "attack":
		# already beaten, about to blow up
		f.act_t += dt
		if f.act_t > f.atk.windup + f.atk.active:
			emit({"kind": "boom", "at": Vector2(f.x, f.y), "r": f.atk.r})
			_die(fid, f)
		return
	if f.hp <= 0.0 and f.act != "dead":
		_die(fid, f)
	var k := 1.0
	if f.slow > 0.0:
		f.slow = maxf(0.0, f.slow - dt)
		k = Attacks.SLOW
	var sd := dt * k
	f.act_t += sd
	if f.act == "dead":
		if f.act_t > 1.0:
			st.foes.erase(fid)
		return
	if f.get("bleed", 0.0) > 0.0:
		_bleed(fid, f, a, dt)
		if f.act == "dead" or f.hp <= 0.0:
			return
	if f.get("burn", 0.0) > 0.0:
		a.burn_t += dt
		if a.burn_t >= 0.5:
			a.burn_t = 0.0
			var n := minf(f.burn, maxf(2.0, f.burn * 0.25))
			f.burn -= n
			damage(fid, n, a.burn_by, 0.0, "burn")
			if f.act == "dead" or f.hp <= 0.0:
				return
	if d.get("boss", false):
		_boss_sense(fid, f, a, dt)
		_boss_throw(fid, f, a, dt)
	if f.act != "stagger" and f.posture > 0.0 and t - a.poise > 1.5:
		f.posture = maxf(0.0, f.posture - d.calm * dt)
	if f.has("fly"):
		_fly(fid, f, d, dt)
		return
	if f.get("halt", 0.0) > 0.0 and f.act != "stagger":      # 6.2: the Lawyer's Injunction
		f.halt = maxf(0.0, f.halt - dt)
		f.act_t -= sd
		return
	if f.get("ice", 0.0) > 0.0 and f.act != "stagger":      # 6.1: frozen by a Mage. It stands there until the ice is gone
		f.ice = maxf(0.0, f.ice - dt)
		f.act_t -= sd
		return
	if int(f.get("rider", 0)) != 0:
		_ridden(fid, f, a, d, sd)
		return
	match f.act:
		"spawn":
			if f.act_t > 0.6:
				_act(f, "idle")
		"roar":
			if f.act_t > ROAR:
				_act(f, "idle")
				a.gap = 0.4
		"flinch":
			if f.act_t > 0.32:
				_act(f, "idle")
		"stagger":
			f.stag = maxf(0.0, f.stag - dt)
			if f.stag <= 0.0:
				f.posture = 0.0
				a.gap = 0.35
				_act(f, "idle")
		"held":
			# only a save made in the middle of an ultimate can leave one hanging
			a.held = 0.0 if ults.values().any(func(u: Dictionary) -> bool: return u.fid == fid) else a.held + dt
			if a.held > 0.5:
				_act(f, "idle")
		"attack":
			_swing(fid, f, a, d, sd)
		_:
			_think(fid, f, a, d, sd, dt)


func _think(fid: int, f: Dictionary, a: Dictionary, d: Dictionary, sd: float, dt: float) -> void:
	if f.get("still", false):             # a lesson's target: it stands there and does nothing (sim/school.gd)
		if f.act != "idle":
			_act(f, "idle")
		return
	var here := Vector2(f.x, f.y)
	var tied := _tied(f, d)
	if tied and f.has("back"):
		_go_home(f, a, d, here, sd, dt)
		return
	if tied and _ring != Vector2.INF and not f.has("pack") and here.distance_squared_to(_ring) < ARENA * ARENA:
		_give_up(f, a)                # a boss is being fought here and this one is not his: out
		return
	a.look -= dt
	if a.look <= 0.0 or not _aim_at(a, here):
		a.look = 0.4 + rng.randf() * 0.15
		_retarget(fid, f, a, here)
		if a.what != "":
			_aim_at(a, here)
			_mind_fences(f, a, d, here)
	if tied and a.what == "fighter" and (here.distance_squared_to(a.woke) > LEASH_FAR * LEASH_FAR or t - maxf(a.touch, _fought.get(a.id, -99.0)) > LEASH_TIME
			or (_ring != Vector2.INF and not f.has("pack") and a.at.distance_squared_to(_ring) < ARENA * ARENA)):
		_give_up(f, a)                # too far, too long, or its prey stepped into a boss's arena
		if f.has("back"):
			return
	if (_tick + fid) % 3 == 0:
		a.push = _crowd(here, d.rad)
	var speed: float = d.speed * (1.2 if f.phase == 3 else 1.0) * (1.25 if has(f, "fasttracked") else 1.0)
	if f.get("pin", 0.0) > 0.0:           # 5.7: a boss feels a share of it
		speed *= 1.0 - Gear.KIT_TUNE.pin_slow * (Gear.KIT_TUNE.pin_boss if d.get("boss", false) else 1.0)
	if f.get("tar", 0.0) > 0.0:           # from a shell of ours: a boss feels half of it
		speed *= 0.75 if d.get("boss", false) else 0.5
	if f.get("ward", 0.0) > 0.0:
		speed *= 0.12                 # heavy as it is, he hardly walks
	if f.get("rooted", false):
		speed = 0.0
		a.push = Vector2.ZERO         # nothing shoves him either
	if d.has("hop") and a.what == "fighter" and _hops(f, a, d, here):
		a.hop -= dt
		_move(f, a, here, a.hop_way * 11.0, sd, d.rad)
		return
	var go := Vector2.ZERO
	a.gap -= sd
	if a.what == "":
		# nobody to fight: walk home, then wander round it
		if Sim.Mend.works(f):             # one of a repair crew stays at its spot
			a.roam = f.home
		elif here.distance_to(a.roam) < 1.0 or a.mark_t < -4.0:
			a.roam = f.home + (Vector2.ZERO if d.get("boss", false) else Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.0, 6.0))
		if here.distance_to(a.roam) > 0.8:
			go = _way(a, here, a.roam, dt) * speed * 0.6
		elif f.get("lair", false) and f.hp >= f.max and siege().is_empty():
			if st.get("boss", 0) == fid:
				st.boss = 0
			f.posture = 0.0
			_act(f, "sleep")
			return
	else:
		var to: Vector2 = a.at - here
		var dist: float = maxf(0.0, to.length() - a.trad - d.rad)
		var ang := to.angle()
		if a.gap <= 0.0:
			var pick := _pick(fid, f, a, d, dist)
			if pick != "":
				_start(f, a, pick, here)
				return
		if a.what == "build":
			if dist > 0.4:
				go = _way(a, here, a.at, dt) * speed
		else:
			var keep: float = d.keep
			var ready: bool = a.gap <= 0.0 and _token_free(f, a)
			var ranged: bool = d.get("ranged", false)
			if a.what == "fighter" and ults.has(a.id):
				keep = maxf(keep, 6.0)    # give an ultimate room
			elif ready and not ranged:
				keep = 0.6
			if dist > keep + 1.0 or a.fence != 0 and not ranged:
				go = _way(a, here, a.at, dt) * speed
			elif dist < keep - 1.0 and not ready:
				go = -to.normalized() * speed * 0.7
			elif not ready or ranged:
				# circle while waiting for a turn
				a.strafe -= dt
				if a.strafe <= 0.0:
					a.strafe = rng.randf_range(1.2, 3.0)
					a.side = -a.side
				go = to.normalized().rotated(PI * 0.5 * a.side) * speed * d.get("circle", 0.45)
			elif dist > 0.6:
				go = to.normalized() * speed
		f.dir = rotate_toward(f.dir, ang if a.what != "build" or go == Vector2.ZERO else go.angle(), d.turn * sd)
	if go != Vector2.ZERO and a.what == "":
		f.dir = rotate_toward(f.dir, go.angle(), d.turn * sd)
	var moved := _move(f, a, here, go, sd, d.rad)
	var act := "walk" if moved > 0.4 * sd else "idle"
	if f.act != act:
		_act(f, act)


## Quick ones jump back from a blow that has just begun
func _hops(f: Dictionary, a: Dictionary, d: Dictionary, here: Vector2) -> bool:
	if a.hop > 0.0:
		return true
	var p: Dictionary = st.fighters.get(a.id, {})
	if t - a.hop_at < d.hop or p.is_empty() or here.distance_to(a.at) > 3.4 or f.slow > 0.0:
		return false
	if not Fighter.SWINGS.has(p.get("act", "")) or p.get("act_t", 9.0) > 0.12:
		return false
	a.hop_at = t
	if rng.randf() > 0.6:
		return false
	a.hop = 0.24
	a.hop_way = (here - a.at).normalized().rotated(rng.randf_range(-0.5, 0.5))
	a.gap = maxf(a.gap, 0.25)
	_act(f, "walk")
	return true


## Where the target is now. False when it's gone.
func _aim_at(a: Dictionary, here: Vector2) -> bool:
	match a.what:
		"fighter":
			var p: Dictionary = st.fighters.get(a.id, {})
			if p.is_empty() or p.get("down", false) or int(p.get("ride", 0)) != 0 or World.side(Vector2(p.x, p.y)) != World.side(here):
				return false
			a.at = Vector2(p.x, p.y)
			a.trad = Fighter.RADIUS
			return true
		"foe":
			var o: Dictionary = st.foes.get(a.id, {})
			if o.is_empty() or o.act == "dead":
				return false
			a.at = Vector2(o.x, o.y)
			a.trad = Attacks.radius_of(o)
			return true
		"lure":                       # a card's scarecrow
			var z := DeckFx.lure(self, here)
			if z.is_empty():
				return false
			a.at = Vector2(z.x, z.y)
			a.trad = 0.4
			return true
		"truck":
			var c: Dictionary = st.get("trucks", {}).get(a.id, {})
			if c.is_empty():
				return false
			a.at = Vector2(c.x, c.y)
			a.trad = 0.9
			return true
		"build":
			var b: Dictionary = st.builds.get(a.id, {})
			if b.is_empty() or b.hp <= 0:
				return false
			var r := _rect(b)
			a.at = here.clamp(r.position, r.end)
			a.trad = 0.0
			return true
	return false


func _set_target(a: Dictionary, what: String, id: int) -> void:
	if a.what != what or a.id != id:
		a.path_left = 0.0
		a.mark_t = 0.0
	a.what = what
	a.id = id
	a.key = what + str(id)


func _retarget(fid: int, f: Dictionary, a: Dictionary, here: Vector2) -> void:
	if a.wall != 0:
		# breaking through a fence, unless someone gets close on this side of it
		var on: bool = t < a.wall_until and st.builds.has(a.wall)
		for cid: int in st.fighters:
			var p: Dictionary = st.fighters[cid]
			var q := Vector2(p.x, p.y)
			if on and f.cid == 0 and not p.get("down", false) and here.distance_to(q) < 5.0 + Attacks.radius_of(f) and _fence_between(here, q, f.cid) == 0:
				on = false
		if on:
			_set_target(a, "build", a.wall)
			return
		a.wall = 0
	if Attacks.FOES[f.kind].get("boss", false):
		_boss_target(f, a, here)
		return
	if f.cid != 0:
		var best := 0
		var near := 13.0
		for o: int in hostile:
			var e: Dictionary = st.foes.get(o, {})
			if e.is_empty() or e.act == "dead" or e.cid != 0 or int(e.get("from", 0)) == f.cid:
				continue
			var q := Vector2(e.x, e.y)
			if here.distance_to(q) < near and q.distance_to(f.home) < 20.0:
				near = here.distance_to(q)
				best = o
		_set_target(a, "foe" if best != 0 else "", best)
		return
	if not DeckFx.lure(self, here).is_empty():
		_set_target(a, "lure", 0)
		return
	if Sim.Mend.works(f):                 # it has work to do until somebody hits it
		_set_target(a, "", 0)
		return
	var who := 0
	var deep := in_rift(here)
	var far := 99.0 if deep else AGGRO      # in the Rift there is nothing else to hunt
	var score := far
	var tied := _tied(f, Attacks.FOES[f.kind])
	var pack: bool = tied and f.has("pack")
	for cid: int in st.fighters:
		var p: Dictionary = st.fighters[cid]
		if p.get("down", false) or int(p.get("ride", 0)) != 0 or (f.has("from") and int(f.from) == firm(cid)) or World.side(Vector2(p.x, p.y)) != World.side(here):
			continue
		if tied and (t < a.calm or (pack and not a.mad.has(cid)) or (not pack and _ring != Vector2.INF and _ring.distance_squared_to(Vector2(p.x, p.y)) < ARENA * ARENA)):
			continue                  # just home; a siege pack that this one never struck; or somebody in a boss fight that is not its business
		var dist := here.distance_to(Vector2(p.x, p.y))
		if dist > maxf(far, DROP) or (dist > far and not f.dealt.has(cid) and not (a.what == "fighter" and a.id == cid)):
			continue
		dist -= 3.0 if a.what == "fighter" and a.id == cid else 0.0
		if who == 0 or dist < score:
			score = dist
			who = cid
	if who != 0:
		if a.what != "fighter":       # it wakes here: the leash is counted from this spot and this moment
			a.woke = here
			a.touch = t
		_set_target(a, "fighter", who)
		return
	if deep:
		_set_target(a, "", 0)
		return
	var pal := 0
	var by := 7.0
	for o: int in friendly:
		var e: Dictionary = st.foes.get(o, {})
		if not e.is_empty() and e.act != "dead" and e.cid != int(f.get("from", 0)) and here.distance_to(Vector2(e.x, e.y)) < by:
			by = here.distance_to(Vector2(e.x, e.y))
			pal = o
	if pal != 0:
		_set_target(a, "foe", pal)
		return
	if _trucks:
		var truck := 0
		var close := 16.0 if a.what == "truck" else 10.0
		for id: Variant in st.get("trucks", {}):
			var c: Dictionary = st.trucks[id]
			var gap := here.distance_to(Vector2(c.x, c.y))
			if gap < close and (f.target == 0 or int(c.cid) == f.target) and int(c.cid) != int(f.get("from", 0)):
				close = gap
				truck = id
		if truck != 0:
			_set_target(a, "truck", truck)
			return
	if a.what == "build" and _aim_at(a, here):
		return
	var bid := _near_build(f.get("target", 0), here, 9999.0)
	_set_target(a, "build" if bid != 0 else "", bid)


func _near_build(cid: int, here: Vector2, within: float) -> int:
	var best := 0
	var near := within
	for bid: int in _by_cid.get(cid, []):
		var b: Dictionary = st.builds.get(bid, {})
		if b.is_empty() or b.hp <= 0 or b.kind == "fence":
			continue
		var r := _rect(b)
		var d := here.distance_to(here.clamp(r.position, r.end)) + (8.0 if b.kind == "field" else 0.0)
		if d < near:
			near = d
			best = bid
	return best


## Walks round fences when there's a short way, otherwise picks the one in the way to break
func _mind_fences(f: Dictionary, a: Dictionary, d: Dictionary, here: Vector2) -> void:
	a.fence = 0
	if _fence.is_empty() or a.wall != 0:
		return
	if d.get("ranged", false) and here.distance_to(a.at) < d.keep + 2.0:
		return                        # it can shoot over
	a.fence = _fence_between(here, a.at, f.cid)
	if a.fence == 0:
		a.tries = 0
		return
	if (a.path_left > 0.0 and a.pi < a.path.size()) or _paths >= 1:
		return
	_paths += 1
	a.tries += 1
	var path := _find(here, a.at)
	var far := 0.0
	var last := here
	for p in path:
		far += last.distance_to(p)
		last = p
	var goal: Vector2 = (a.at / Defs.CELL).floor()
	var end := (last / Defs.CELL).floor()
	var there := maxf(absf(goal.x - end.x), absf(goal.y - end.y)) <= 1.0 and _fence_between(last, a.at, f.cid) == 0
	if not path.is_empty() and there and a.tries < 4 and far <= here.distance_to(a.at) + DETOUR:
		_follow(a, path, here)
	else:
		a.tries = 0
		a.wall = a.fence
		a.wall_until = t + 12.0
		_set_target(a, "build", a.wall)
		_aim_at(a, here)


## The first fence on the straight line that this side's creatures can't pass, or 0
func _fence_between(from: Vector2, to: Vector2, own: int) -> int:
	if _fence.is_empty():
		return 0
	var n := mini(16, ceili(from.distance_to(to)))
	var way := from.direction_to(to)
	for i in range(1, n + 1):
		var p := from + way * minf(i, from.distance_to(to))
		if solid_at(p) == FENCE:
			var e: Array = _fence[_index(p)]
			if (own == 0 or e[1] != own) and st.builds.has(e[0]):
				return e[0]
	return 0


# ---- the leash and the arena (a shared company only) ----

## Has this creature a leash? Not a boss or what he called, not a guard or a tamed or ridden one, nothing in the Rift.
## A siege's own pack ("pack") is tied in its own way: it only turns on a fighter who struck it, and goes back to the camp instead of home.
func _tied(f: Dictionary, d: Dictionary) -> bool:
	return _leashed and f.cid == 0 and not d.get("boss", false) and not f.get("summoned", false) and f.y <= Defs.LAND.y * Defs.CELL


## The middle of the arena while a boss is awake or a siege is fought (his home, ARENA metres round it). INF when nothing is.
func _arena_now() -> Vector2:
	var fid := int(st.get("boss", 0))
	if fid == 0:
		fid = int(siege().get("fid", 0))
	var b: Dictionary = st.foes.get(fid, {})
	if b.is_empty() or b.act == "dead" or b.act == "sleep" or not b.get("home") is Vector2 or World.off_land(b.home):
		return Vector2.INF
	return b.home


## Is a boss being fought round this place right now? For the sim's own rules (packs, hunts).
func in_arena(at: Vector2, more := 0.0) -> bool:
	_fresh()
	var mid := _arena_now() if st.get("mode", "versus") == "together" else Vector2.INF
	return mid != Vector2.INF and at.distance_to(mid) < ARENA + more


## A fighter struck it: the chase is a fight again, a rest ends, a siege pack turns on that fighter.
## Struck from inside a boss's arena, where it may not follow, it walks off instead.
func _struck(f: Dictionary, a: Dictionary, pid: int) -> void:
	if f.cid != 0:
		return
	a.touch = t
	a.calm = 0.0
	_fought[pid] = t
	if f.has("pack"):
		a.mad[pid] = true
		a.look = 0.0
	elif _ring != Vector2.INF and f.hp > 0.0 and _tied(f, Attacks.FOES[f.kind]):
		var p: Dictionary = st.fighters.get(pid, {})
		if not p.is_empty() and _ring.distance_squared_to(Vector2(p.x, p.y)) < ARENA * ARENA:
			_give_up(f, a)


## It lets go. A siege pack goes back to what it came for; everything else walks home, healing, and nothing wakes it on the way.
func _give_up(f: Dictionary, a: Dictionary) -> void:
	_set_target(a, "", 0)
	a.mad.clear()
	a.look = 0.0
	a.wall = 0
	if f.has("pack"):
		return
	if _ring != Vector2.INF and f.home.distance_squared_to(_ring) < (ARENA + ARENA_OFF - 1.0) * (ARENA + ARENA_OFF - 1.0):
		var way: Vector2 = _ring.direction_to(Vector2(f.x, f.y)) if _ring.distance_squared_to(Vector2(f.x, f.y)) > 0.01 else Vector2.RIGHT
		f.home = _ring + way * (ARENA + ARENA_OFF)      # its home is in the arena: it settles outside until the fight is over
	f["back"] = true
	a.back_t = 0.0
	if f.act == "attack" and not f.get("burst", false):
		f.atk = {}                    # a blow it had begun is dropped
		_act(f, "idle")
	a.roam = f.home


## On its way home: quicker than usual, healing, blind to everybody. There it rests a moment and forgets who hurt it.
func _go_home(f: Dictionary, a: Dictionary, d: Dictionary, here: Vector2, sd: float, dt: float) -> void:
	a.back_t += dt
	f.hp = minf(f.max, f.hp + f.max * LEASH_HEAL * dt)
	f.posture = 0.0
	if f.get("bleed", 0.0) > 0.0:
		f.bleed = 0.0
	if f.get("burn", 0.0) > 0.0:
		f.burn = 0.0
	var home: Vector2 = f.home
	if here.distance_squared_to(home) < LEASH_HOME * LEASH_HOME or a.back_t > LEASH_MOST:
		f.erase("back")
		f.hp = f.max
		f.dealt = {}
		a.heat = {}
		a.hit_by = 0
		a.calm = t + LEASH_REST
		a.roam = here
		a.mark_t = 0.0
		if f.act != "idle":
			_act(f, "idle")
		return
	var go := _way(a, here, home, dt) * float(d.speed) * LEASH_SPEED
	if go != Vector2.ZERO:
		f.dir = rotate_toward(f.dir, go.angle(), d.turn * sd)
	if _tick % 3 == 0:
		a.push = _crowd(here, d.rad)
	var moved := _move(f, a, here, go, sd, d.rad)
	var act := "walk" if moved > 0.4 * sd else "idle"
	if f.act != act:
		_act(f, act)


# ---- bosses ----

func _boss_sense(fid: int, f: Dictionary, a: Dictionary, dt: float) -> void:
	for cid: int in a.heat:
		a.heat[cid] *= 1.0 - 0.08 * dt
	# health grows as each more fighter joins in, and never shrinks again
	for cid: int in st.fighters:
		if a.met.has(cid):
			continue
		var p: Dictionary = st.fighters[cid]
		if not p.get("down", false) and Vector2(p.x, p.y).distance_to(f.home) < ARENA:
			a.met[cid] = true
			# counted from max, so loading a save mid-fight doesn't add the same people twice
			var want: float = _boss_max(f) * (1.0 + (TEAM_SIEGE if not siege().is_empty() else 0.7) * (a.met.size() - 1))
			if want > f.max:
				f.hp *= want / f.max
				f.max = want
	var sg := siege()
	var warn: Dictionary = sg.get("warn", {})
	if not warn.is_empty() and float(warn.get("at", 0.0)) != float(a.warned):
		a.warned = float(warn.get("at", 0.0))      # he is about to harden against something
		_roar(f, a)
	var root := rooted()
	if root != f.get("rooted", false):
		f.rooted = root
	if a.what == "" and sg.is_empty():
		a.alone += dt
		if a.alone > 9.0 and f.hp < f.max:
			f.hp = minf(f.max, f.hp + f.max * 0.03 * dt)
			f.posture = 0.0
			if f.hp >= f.max:
				# everyone gave up: the next attempt starts from scratch
				f.max = _boss_max(f)
				f.hp = f.max
				a.met = {}
				a.heat = {}
				f.phase = 1
				f.dealt = {}
	else:
		a.alone = 0.0
	var phases := _phases(f)
	if f.phase < phases.size() and f.act != "held" and f.hp / f.max <= phases[f.phase] + 0.0001 and f.act != "dead":
		f.phase += 1
		f.stag = 0.0
		f.posture = 0.0
		f.atk = {}
		a.cd = {"quake": t + 4.0, "whirl": t + 4.0, "clause": t + 4.0, "chain": t + 3.0}
		_roar(f, a, true)
		emit({"kind": "boss", "what": "phase", "fid": fid, "phase": f.phase, "boss": f.kind})


## See THROW_FROM. Not while he roars, sleeps, staggers or is held, and never at whoever he is fighting: they have enough to do.
func _boss_throw(fid: int, f: Dictionary, a: Dictionary, dt: float) -> void:
	if f.kind != "warden" or String(siege().get("phase", "")) != "fight" or st.fighters.size() < THROW_FROM:
		return
	if a.what != "fighter" or f.act in ["roar", "stagger", "held", "dead", "sleep", "spawn"]:
		return
	a["throw"] = float(a.get("throw", THROW_EVERY)) - dt
	if a.throw > 0.0:
		return
	var here := Vector2(f.x, f.y)
	var others := []
	for pid: int in st.fighters:
		var p: Dictionary = st.fighters[pid]
		var at := Vector2(p.x, p.y)
		if pid != a.id and not p.get("down", false) and int(p.get("ride", 0)) == 0 and at.distance_to(f.home) < ARENA and at.distance_to(here) > 1.0:
			others.append(pid)
	if others.is_empty():
		a.throw = 1.0
		return
	a.throw = maxf(3.0, THROW_EVERY - THROW_LESS * (st.fighters.size() - THROW_FROM)) * rng.randf_range(0.8, 1.2)
	var who: int = others[rng.randi() % others.size()]
	var to := Vector2(st.fighters[who].x, st.fighters[who].y)
	var out := minf(1.7, here.distance_to(to) * 0.5)      # from his fist, not from inside him
	Arsenal.add_shot(self, "stick", here + here.direction_to(to) * out, (to - here).angle(), 0, fid)
	st.shots[-1].left = maxf(0.1, (here.distance_to(to) - out) / float(Attacks.SHOTS.stick.spd))
	emit({"kind": "siege", "what": "throw", "fid": fid, "at": here, "to": to, "pid": who})


func _boss_target(f: Dictionary, a: Dictionary, here: Vector2) -> void:
	if st.get("siege", {}).get("phase", "") == "lost" and f.get("lair", false):
		_set_target(a, "", 0)         # the siege is lost: he walks home
		return
	var who := 0
	var best := -INF
	var now_ok := false
	for cid: int in st.fighters:
		var p: Dictionary = st.fighters[cid]
		var at := Vector2(p.x, p.y)
		if p.get("down", false) or at.distance_to(f.home) > ARENA:
			continue
		var score: float = a.heat.get(cid, 0.0) * 0.04 - at.distance_to(here)
		if a.what == "fighter" and a.id == cid:
			now_ok = true
			score += 3.0
		if score > best:
			best = score
			who = cid
	if who != 0:
		if not now_ok or t > a.swap:
			a.swap = t + rng.randf_range(3.0, 6.0)
			_set_target(a, "fighter", who)
		return
	var bid := 0
	if f.get("lair", false) and not siege().get("down", {}).is_empty():
		_set_target(a, "", 0)         # somebody lies in his lair and will be back: he waits, and leaves their camp alone
		return
	for cid: int in _by_cid:
		if bid == 0:
			bid = _near_build(cid, f.home, ARENA - 4.0)
	_set_target(a, "build" if bid != 0 else "", bid)


# ---- attacks ----

func _token_free(f: Dictionary, a: Dictionary) -> bool:
	if a.what == "fighter" and ults.has(a.id):
		return false                  # keep off while they perform
	if Attacks.FOES[f.kind].get("boss", false) or a.what == "build":
		return true
	var most := TOKENS
	var boss: int = st.get("boss", 0)
	if boss != 0 and f.cid == 0 and _ai.has(boss) and _ai[boss].key == a.key:
		most = TOKENS_BOSS
	return _tokens.get(a.key, 0) < most


func _pick(fid: int, f: Dictionary, a: Dictionary, d: Dictionary, dist: float) -> String:
	if not _token_free(f, a):
		return ""
	var total := 0.0
	var can := []
	var moves: Array = d.moves + ["spark"] if has(f, "sponsored") else d.moves
	if f.has("lead") and a.what == "fighter":      # 5.9: a leader uses the move it carries
		moves = moves + [String(Moves.Specials.LEADERS[f.lead].move)]
	if f.has("only"):                     # a lesson's creature uses only the move the lesson is about (sim/school.gd)
		moves = f.only
	for m: String in moves:
		var v: Dictionary = Attacks.MOVES[m]
		var near: float = v.near
		if a.what == "build" and not v.get("ranged", false):
			near = 0.0
		if dist < near or dist > v.far or t < a.cd.get(m, 0.0) or f.phase < d.get("phase_of", {}).get(m, v.get("phase", 1)):
			continue
		if f.get("smoke", 0.0) > 0.0 and (_far_move(v) or not d.get("boss", false) and dist > SMOKED):
			continue                  # it sees no further than its own arms
		if a.what == "build" and (v.has("brings") or v.get("red", false) and v.shape != "arc"):
			continue
		if v.has("brings") and _adds() >= mini(4, v.most):
			continue
		var w: float = v.w * (0.35 if a.last == m else 1.0)
		if f.get("rooted", false):
			if v.get("travel", false):
				continue              # no charging off while his roots hold
			w *= ROOT_MORE if _far_move(v) else 1.0
		total += w
		can.append([m, w])
	var r := rng.randf() * total
	for c: Array in can:
		r -= c[1]
		if r <= 0.0:
			return c[0]
	return ""


## A ring or a rain of rocks: what reaches people he can't walk to
func _far_move(v: Dictionary) -> bool:
	return v.shape == "ring" or v.get("spots", false) or v.get("ranged", false)


func _adds() -> int:
	var n := 0
	for o: int in hostile:
		if st.foes.has(o) and st.foes[o].get("summoned", false):
			n += 1
	return n


func _start(f: Dictionary, a: Dictionary, m: String, here: Vector2) -> void:
	var v: Dictionary = Attacks.MOVES[m]
	_seq += 1
	f.atk = Attacks.make(m, here, f.dir, _seq)
	if f.kind == "warden" and not siege().is_empty():
		f.atk.dmg *= 1.0 + TEAM_HURT * maxi(0, a.met.size() - 2)
	f.atk.who = a.id if a.what == "fighter" else 0
	if v.has("every") and f.phase == 3:
		f.atk.shots += 1
	if v.has("every"):
		f.atk.active = v.every * (f.atk.shots - 1) + 0.05
	if has(f, "leveraged"):
		f.atk.dmg *= 1.3
	if f.get("rooted", false):
		f.atk.erase("lunge")          # his feet stay where they are
	if f.get("hens", 0.0) > 0.0:          # a card's: hens in its face, so this one hits nothing
		f.hens = 0.0
		f.atk.dmg = 0
		f.atk.shots = 0
		emit({"kind": "card", "what": "fx", "id": "miss", "at": here, "from": here, "dir": f.dir, "r": 1.0, "t": 0.0})
	a.echo = false
	a.last = m
	a.landed = false
	a.done = {}
	a.cd[m] = t + v.cd * (ROOT_SOON if f.get("rooted", false) and _far_move(v) else 1.0) + v.windup
	_tokens[a.key] = _tokens.get(a.key, 0) + 1
	if v.get("spots", false):
		var spots := []
		for cid: int in st.fighters:
			var p: Dictionary = st.fighters[cid]
			if not p.get("down", false) and Vector2(p.x, p.y).distance_to(f.home) < ARENA:
				spots.append(Vector2(p.x, p.y))
		if spots.is_empty():
			spots.append(a.at)
		var first: Array = spots.duplicate()
		for i in (3 if f.phase == 2 else 5) * first.size():
			spots.append(first[i % first.size()] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(3.4, 7.5))
		f.atk.spots = spots
		f.atk.at = spots[0]
	_act(f, "attack")


func _swing(fid: int, f: Dictionary, a: Dictionary, d: Dictionary, sd: float) -> void:
	var atk: Dictionary = f.atk
	if atk.is_empty():
		_act(f, "idle")
		return
	var v: Dictionary = Attacks.MOVES[atk.name]
	var here := Vector2(f.x, f.y)
	var there := _aim_at(a, here)
	var left: float = atk.windup - f.act_t
	var to: Vector2 = a.at - here
	if left > 0.0:
		if left > Attacks.LOCK and there:
			f.dir = rotate_toward(f.dir, to.angle(), d.turn * sd)
		if atk.has("lunge") and left < Attacks.LOCK and to.length() > d.rad + a.trad + 0.3:
			here = _slide(here, here + Vector2.from_angle(f.dir) * v.lunge * minf(sd, left) / Attacks.LOCK, d.rad, f.cid)
			f.x = here.x
			f.y = here.y
		atk.dir = f.dir
		if not atk.has("spots"):
			if v.get("ahead", 0.0) > 0.0:
				if left > Attacks.LOCK:
					atk.at = here + Vector2.from_angle(f.dir) * clampf(to.length(), d.rad + 0.6, v.ahead)
			else:
				atk.at = here
		return
	if not a.landed:
		a.landed = true
		_land(fid, f, a, v, here)
	elif v.has("every"):
		if there:
			f.dir = rotate_toward(f.dir, to.angle(), d.turn * sd)
			atk.dir = f.dir
		if a.shot < atk.shots and f.act_t >= atk.windup + a.shot * v.every:
			_fire(fid, f, a, here)
	if Attacks.landing(atk, f.act_t) or a.done.is_empty() and f.act_t - sd < atk.windup:
		if atk.get("travel", false):
			var want: Vector2 = atk.at + Vector2.from_angle(atk.dir) * atk.r * Attacks.progress(atk, f.act_t)
			var got := _slide(here, want, d.rad, f.cid)
			if got.distance_to(want) > 0.7:
				# ran into a rock or a building: the charge ends there, off balance
				atk.r = maxf(0.1, atk.at.distance_to(got))
				atk.active = maxf(0.01, f.act_t - atk.windup)
				f.posture = minf(99.0, f.posture + 8.0)
			f.x = got.x
			f.y = got.y
		_hit_others(fid, f, a, atk)
	if f.act_t < atk.windup + atk.active + atk.recover * (0.8 if f.phase == 3 else 1.0):
		return
	var follow: String = v.get("next", v.get("next2", "") if f.phase >= 2 else "")
	if follow == "" and f.phase == 3:
		follow = v.get("next3", "")
	if a.what == "fighter" and ults.has(a.id):
		follow = ""
	if follow == "" and has(f, "echoing") and not a.echo and atk.dmg > 0 and not atk.get("travel", false) and there and here.distance_to(a.at) < atk.r + 2.5:
		var again: String = atk.name
		_tell("echoing", here, 0, fid)
		_start(f, a, again, here)
		f.atk.windup = maxf(0.6, f.atk.windup * 0.7)
		a.echo = true
		return
	if follow != "" and there and here.distance_to(a.at) < Attacks.MOVES[follow].r + 2.5:
		_start(f, a, follow, here)
		return
	f.atk = {}
	var g: Vector2 = d.gap
	a.gap = rng.randf_range(g.x, g.y) * (1.0 - 0.25 * (f.phase - 1)) * (2.0 if f.kind == "enforcer" and f.get("summoned", false) else 1.0) * (0.5 if has(f, "fasttracked") else 1.0)
	_act(f, "idle")


## The moment it lands: shots and helpers appear
func _land(fid: int, f: Dictionary, a: Dictionary, v: Dictionary, here: Vector2) -> void:
	if v.has("shots"):
		a.shot = 0
		_fire(fid, f, a, here)
	elif v.has("brings"):
		for i in (f.phase if v.most > 2 else f.phase - 1) + (st.fighters.size() - 1) / 2:
			if _adds() + (i if v.most > 2 else 0) >= v.most + (0 if v.most > 2 else (st.fighters.size() - 1) / 2):
				break
			var p := here + Vector2.from_angle(f.dir + PI + (i - 1) * 0.9) * 3.0
			var c := spawn(v.brings, _slide(here, p, 0.5, 0), 0)
			st.foes[c].summoned = true
			st.foes[c].home = f.home
			hostile.append(c)
	elif v.get("spots", false) and f.phase == 3:
		for s: Vector2 in f.atk.spots:
			st.zones.append({"kind": "fire", "x": s.x, "y": s.y, "r": 1.5, "left": 2.5})
	if f.has("traits") and f.atk.dmg > 0:
		var spot: Vector2 = f.atk.at if f.atk.shape == "circle" else here + Vector2.from_angle(f.dir) * minf(2.0, f.atk.r * 0.7)
		if has(f, "inflammatory"):
			st.zones.append({"kind": "fire", "x": spot.x, "y": spot.y, "r": 1.4, "left": 2.2})
		if has(f, "coldcalling"):
			st.zones.append({"kind": "frost", "x": spot.x, "y": spot.y, "r": 2.2, "left": 3.0, "foe": true})


## All its shots in a fan, or the next one of a row
func _fire(fid: int, f: Dictionary, a: Dictionary, here: Vector2) -> void:
	var atk: Dictionary = f.atk
	var kind: String = atk.get("shot", "spit")
	var n: int = 1 if atk.has("every") else atk.shots
	if atk.shots == 0:
		return
	a.shot += 1
	for i in n:
		var dir: float = f.dir + (i - (n - 1) * 0.5) * Attacks.FAN
		Arsenal.add_shot(self, kind, here + Vector2.from_angle(dir) * 0.6, dir, f.cid, fid)
		if f.has("from"):
			st.shots[-1].from = f.from
		if kind == "skip":
			shot_info[st.shots[-1].id].turns = Attacks.SKIP_TURNS
		elif kind == "stick" and _ai.has(fid):      # lobbed at where you stand
			st.shots[-1].left = clampf(here.distance_to(a.at) - 0.6, 1.0, 9.0) / float(Attacks.SHOTS.stick.spd)


## Fighters judge hits on themselves. Everything else that can be hit is judged here.
func _hit_others(fid: int, f: Dictionary, a: Dictionary, atk: Dictionary) -> void:
	if atk.dmg <= 0:
		return
	for o: int in (hostile if f.cid != 0 else friendly):
		if a.done.has(o) or not st.foes.has(o):
			continue
		var e: Dictionary = st.foes[o]
		if e.act != "dead" and e.cid != int(f.get("from", -1)) and int(e.get("from", -1)) != f.cid and Attacks.hits(atk, f, Vector2(e.x, e.y), Attacks.radius_of(e)):
			a.done[o] = true
			var rider := int(f.get("rider", 0))
			if f.has("mech"):             # 6.1: what it does counts for the Engineer who called it
				Moves.Six.zap(self, o, atk.dmg * Fighter.MECH_PART, int(f.mech), atk.posture * 0.5)
				continue
			damage(o, atk.dmg * (TAKE_DMG if rider != 0 else 1.0), rider, atk.posture * (1.5 if rider != 0 else 0.6), "melee")
	if Attacks.FOES[f.kind].get("boss", false):
		# fences don't slow a boss for long: whatever its blows cover breaks
		for e: Array in _fence.values():
			if not a.done.has("f%d" % e[0]) and st.builds.has(e[0]) and Attacks.hits(atk, f, _rect(st.builds[e[0]]).get_center(), 1.0):
				a.done["f%d" % e[0]] = true
				if e[0] != a.id or a.what != "build":
					hurt_build(e[0], atk.dmg * Attacks.FOES[f.kind].vs_build)
	if a.what == "truck" and not a.done.has("b") and Attacks.hits(atk, f, a.at, 0.9):
		a.done.b = true
		hurt_truck(a.id, atk.dmg * Attacks.FOES[f.kind].vs_build)
	if a.what == "build" and not a.done.has("b") and st.builds.has(a.id):
		if Attacks.hits(atk, f, a.at, 0.6):
			a.done.b = true
			hurt_build(a.id, atk.dmg * Attacks.FOES[f.kind].vs_build)


func hurt_build(bid: int, n: float) -> void:
	if _hurts and n > 0.0 and st.builds.has(bid):
		var sim: Object = _sim.get_ref()
		if sim != null:
			sim.hurt_build(bid, n)


func hurt_truck(id: int, n: float) -> void:
	var sim: Object = _sim.get_ref()
	if _trucks and sim != null and n > 0.0 and st.get("trucks", {}).has(id):
		sim.hurt_truck(id, n)


## The building on this spot if that company has a feud with its owner, or 0
func rival_build(cid: int, p: Vector2) -> int:
	var bid: int = _house.get(_index(p), 0)
	if bid == 0 or not st.builds.has(bid) or st.builds[bid].kind == "hq":
		return 0
	return bid if st.get("companies", {}).get(firm(cid), {}).get("feud", {}).get(int(st.builds[bid].cid), 0.0) > st.get("t", 0.0) else 0


## A fighter's bullet hits a rival's building. The sim may have its own rules for that: hurt_rival(cid, bid, n)
func raze(cid: int, bid: int, n: float) -> void:
	var sim: Object = _sim.get_ref()
	if st.builds.has(bid):
		emit({"kind": "build_hit", "bid": bid, "cid": cid, "n": n, "at": _rect(st.builds[bid]).get_center()})
	if sim != null and sim.has_method("hurt_rival"):
		sim.hurt_rival(cid, bid, n)
	else:
		if sim != null and sim.get("hid") is Dictionary and sim.hid.get("feud", {}).has("blows"):
			sim.hid.feud.blows[bid] = [cid, st.get("t", 0.0)]      # so SimFeud knows who brought it down
		hurt_build(bid, n)


## how: "burn" (fire, treated like bleeding) "melee" "heavy" "gun" "blast" "spell" "ult" "tower" "fence" "bleed"
## cid: who gets the credit: a pid, -cid for a company's towers, fences and mortars, 0 for nobody.
## Marks (Gear.marked) and the Warden's hardening (Gear.HARD) are applied here, whoever deals the damage.
func damage(fid: int, n: float, cid: int, posture: float, how := "melee", more := {}) -> float:
	if not st.foes.has(fid):
		return 0.0
	var f: Dictionary = st.foes[fid]
	if f.act == "dead" or f.hp <= 0.0 or n < 0.0:
		return 0.0
	var a := _mind(fid, f)
	var d: Dictionary = Attacks.FOES[f.kind]
	var boss: bool = d.get("boss", false)
	if f.get("lair", false) and st.get("siege", {}).get("phase", "") == "lost":
		emit({"kind": "foe_hit", "fid": fid, "n": 0.0, "at": Vector2(f.x, f.y), "how": how, "cid": cid, "crit": false, "blocked": true})
		return 0.0                    # nothing bites until the siege can be tried again
	if f.get("shut", false) and f.act == "sleep":
		emit({"kind": "foe_hit", "fid": fid, "n": 0.0, "at": Vector2(f.x, f.y), "how": how, "cid": cid, "crit": false, "blocked": true})
		return 0.0                    # sealed until the company files are found (Sim.Files)
	if f.has("back") and _leashed:
		emit({"kind": "foe_hit", "fid": fid, "n": 0.0, "at": Vector2(f.x, f.y), "how": how, "cid": cid, "crit": false, "blocked": true})
		return 0.0                    # it has let go and walks home: no free blows on the way
	if f.get("ward", 0.0) > 0.0 and how != "burn" and how != "bleed":      # 6.2: the Foreman's armour at the ore depot. Only a shell breaks it (Sim.Raid)
		emit({"kind": "foe_hit", "fid": fid, "n": 0.0, "at": Vector2(f.x, f.y), "how": how, "cid": cid, "crit": false, "blocked": true})
		return 0.0
	if f.act == "sleep":
		_wake(fid, f)
	if how == "gun":
		posture *= d.get("gun_sway", 1.0)
	if cid > 0:
		if f.get("ice", 0.0) > 0.0 and (how in ["heavy", "blast", "ult"] or how in ["gun", "spell"] and more.has("lvl")):      # 6.2: a heavy shot counts as a heavy blow
			Moves.Six.shatter(self, fid, f, cid)      # 6.1: the ice around it bursts first
			if not st.foes.has(fid) or f.act == "dead" or f.hp <= 0.0:
				return 0.0
		if t < float(mv.saved.get(firm(cid), -9.0)) and how != "bleed" and how != "burn":
			n *= 1.0 + Fighter.NOBODY_MORE
		Forged.before(self, fid, cid, how, more)
	if f.get("canary", 0.0) > 0.0 and cid > 0:      # a card's mark
		n *= DeckFx.CANARY
	n = Arsenal.Own.before(self, fid, f, n, cid, how, more)      # 6.3: what other items left on it
	if n < 0.0:
		return 0.0                        # it stands still in time: this lands later
	var boost := Gear.marked(f)
	if boost > 1.0:
		n *= boost
		more = _with(more, "boost", true)
	var family: String = "gun" if more.has("fired") else Gear.FAMILY_OF.get(how, "")      # fired: a shell out of somebody's own gun
	if boss and family != "" and family == hard():
		n *= Gear.HARD
		posture *= Gear.HARD
		more = _with(_with(more, "blocked", true), "hard", family)
	var crit: bool = f.act == "stagger" and how != "bleed" and how != "burn"
	if crit:
		n *= Attacks.CRIT
	elif f.act == "roar":
		n *= 0.4
	if has(f, "leveraged"):
		n *= 1.25
	var phases := _phases(f)
	if boss and f.phase < phases.size():
		# a big burst can't skip a phase
		n = minf(n, maxf(0.0, f.hp - f.max * (phases[f.phase] - (ULT_PAST if how == "ult" else 0.0))))
	n = minf(n, f.hp)
	f.hp -= n
	if cid != 0:
		f.dealt[cid] = f.dealt.get(cid, 0.0) + n
		a.heat[cid] = a.heat.get(cid, 0.0) + n
		a.hit_by = cid
		if cid > 0 and _leashed:
			_struck(f, a, cid)
	var e := {"kind": "foe_hit", "fid": fid, "n": n, "at": Vector2(f.x, f.y), "how": how, "cid": cid, "crit": crit}
	if family != "":
		e.family = family
	e.merge(more)
	emit(e)
	if cid > 0 and how != "bleed" and how != "burn":
		DeckFx.struck(self, Vector2(f.x, f.y))
		if how == "gun":
			DeckFx.shot(self, cid, fid, Vector2(f.x, f.y))
	if f.hp <= 0.0:
		_die(fid, f)
	elif f.act == "held":
		f.posture = minf(95.0, f.posture + posture * d.resist)
	elif f.act != "stagger" and f.act != "roar" and how != "bleed" and how != "burn":
		_unbalance(fid, f, a, d, posture * d.resist)
		if d.flinch and not has(f, "weighty") and f.act != "stagger" and t - a.flinch > 1.4 and not (f.act == "attack" and f.act_t > f.atk.windup * 0.6):
			a.flinch = t
			f.atk = {}
			_act(f, "flinch")
	if cid > 0:
		Forged.after(self, fid, cid, how, n, more, f.hp > 0.0)
	if cid > 0 and f.hp > 0.0:
		Moves.Six.after(self, fid, cid, how, more)      # 6.1: chills and doses
	Arsenal.Own.after(self, fid, f, n, cid, more)
	return n


## A copy of d with one more key, so the caller's dictionary stays as it was
func _with(d: Dictionary, key: String, value: Variant) -> Dictionary:
	var out := d.duplicate()
	out[key] = value
	return out


## Once a second it loses part of what its cuts still hold
func _bleed(fid: int, f: Dictionary, a: Dictionary, dt: float) -> void:
	a.bleed_t += dt
	if a.bleed_t < 1.0:
		return
	a.bleed_t -= 1.0
	var n := minf(f.bleed, maxf(3.0, f.bleed * 0.3))
	f.bleed -= n
	damage(fid, n, a.bleed_by, 0.0, "bleed")


func _unbalance(fid: int, f: Dictionary, a: Dictionary, d: Dictionary, n: float) -> void:
	a.poise = maxf(a.poise, t)
	f.posture = minf(100.0, f.posture + n * ([1.0, 0.75, 0.5][f.get("elite", 0)]) * (0.5 if has(f, "weighty") else 1.0))
	if f.posture >= 100.0:
		f.stag = d.stagger
		f.atk = {}
		_act(f, "stagger")
		emit({"kind": "stagger", "fid": fid})


## Knocks a creature off its feet for so many seconds, whatever its posture. Not one that an ultimate holds.
func stagger(fid: int, seconds: float) -> void:
	var f: Dictionary = st.foes.get(fid, {})
	if f.is_empty() or f.act in ["dead", "held", "sleep"] or f.hp <= 0.0:
		return
	f.stag = maxf(seconds, f.stag if f.act == "stagger" else 0.0)
	f.atk = {}
	_act(f, "stagger")
	emit({"kind": "stagger", "fid": fid})


func ignite(fid: int, n: float, cid: int) -> void:
	var f: Dictionary = st.foes.get(fid, {})
	if not f.is_empty() and f.act != "dead" and f.hp > 0.0:
		f.burn = minf(Gear.TUNE.burn_most, f.get("burn", 0.0) + n)
		_mind(fid, f).burn_by = cid


## Creatures get shoved, bosses don't. Into a wall it hurts
func shove(fid: int, way: Vector2, cid: int, hurts := true) -> void:
	var f: Dictionary = st.foes[fid]
	var d: Dictionary = Attacks.FOES[f.kind]
	if d.get("boss", false) or f.act in ["held", "dead"] or f.get("elite", 0) == 2:
		return
	var here := Vector2(f.x, f.y)
	var to := here + way
	var p := _slide(here, to, d.rad, f.cid)
	f.x = p.x
	f.y = p.y
	if hurts and p.distance_to(to) > way.length() * 0.5 and way.length() > 0.1 and _now_and_then("wall%d" % fid, 0.5):
		damage(fid, Gear.TUNE.slam, cid, 25.0, "melee", {"plain": true})


## What the traits of whoever struck do to the enemy it struck. n: the damage it dealt
func _answer(cid: int, fid: int, f: Dictionary, e: Dictionary, heavy: bool, n: float, perks: Dictionary, at: Vector2) -> void:
	var there := Vector2(f.x, f.y)
	if heavy and perks.has("combustible") and f.get("burn", 0.0) > 0.0:
		var fire: float = f.burn * Gear.TUNE.blow_up
		f.burn = 0.0
		_tell("combustible", there, cid, fid)
		Arsenal.boom(self, there, 3.0, fire, 8.0, cid, "blast")
	if e.get("act", "") == "swing3":
		if perks.has("shocking") and _now_and_then("shock%d" % cid, 0.5):
			var pts := [there]
			for o: int in near(there, 6.0):
				if o != fid and pts.size() < 3:
					pts.append(Vector2(st.foes[o].x, st.foes[o].y))
					damage(o, n * Gear.TUNE.shock, cid, 8.0, "spell")
			if pts.size() > 1:
				emit({"kind": "chain", "pts": pts})
		if perks.has("echoing") and _now_and_then("echo%d" % cid, 0.5):
			later.append({"t": t + Gear.TUNE.echo_wait, "at": there, "cid": cid, "n": n * Gear.TUNE.echo})
	sponsor(cid, at, there, perks)
	if heavy and perks.has("terminating") and st.foes.has(fid) and f.hp > 0.0 and f.hp < f.max * Gear.TUNE.finish and not f.get("elite", 0) and not Attacks.FOES[f.kind].get("boss", false):
		_tell("terminating", there, cid, fid)
		damage(fid, f.hp, cid, 0.0, "heavy")


## Every fifth hit of any kind throws a bolt as well
func sponsor(cid: int, at: Vector2, there: Vector2, perks: Dictionary, part := 1.0) -> void:
	if perks.has("sponsored") and _now_and_then("hit%d" % cid, 0.1):
		_combo[cid] = _combo.get(cid, 0) + 1
		if _combo[cid] >= Gear.TUNE.every:
			_combo[cid] = 0
			var way := (there - at).angle()
			Arsenal.add_shot(self, "bolt", at + Vector2.from_angle(way) * 0.4, way, cid, 0, {"power": Gear.TUNE.bolt * part, "how": "spell", "gift": true})


## What it carried when it fell goes on to its neighbours
func _infect(f: Dictionary, cid: int) -> void:
	var there := Vector2(f.x, f.y)
	if not perk(cid, "contagious") or (f.get("burn", 0.0) <= 0.0 and f.get("bleed", 0.0) <= 0.0 and f.slow <= 0.0):
		return
	_tell("contagious", there, cid)
	for o: int in near(there, Gear.TUNE.spread_r):
		var e: Dictionary = st.foes[o]
		if e.hp <= 0.0:
			continue
		if f.get("burn", 0.0) > 0.0:
			ignite(o, maxf(15.0, f.burn), cid)
		if f.get("bleed", 0.0) > 0.0:
			e.bleed = maxf(e.get("bleed", 0.0), maxf(15.0, f.bleed))
			_mind(o, e).bleed_by = cid
		if f.slow > 0.0 and not Attacks.FOES[e.kind].get("boss", false):
			e.slow = maxf(e.slow, 2.5)


func _die(fid: int, f: Dictionary) -> void:
	if f.has("rider"):                # nobody sits in a dead body
		f.erase("rider")
		f.cid = 0
	f.erase("fly")
	if has(f, "insured"):
		# once only: up again
		f.traits = f.traits.filter(func(id: String) -> bool: return id != "insured")
		f.hp = f.max * 0.25
		f.posture = 0.0
		f.stag = 0.0
		f.atk = {}
		_act(f, "roar")
		_tell("insured", Vector2(f.x, f.y), 0, fid)
		return
	if has(f, "combustible") and not f.get("burst", false):
		f.burst = true
		f.hp = 0.0
		f.stag = 0.0
		_seq += 1
		f.atk = Attacks.make("burst", Vector2(f.x, f.y), f.dir, _seq)
		_act(f, "attack")
		_tell("combustible", Vector2(f.x, f.y), 0, fid)
		return
	if f.cid == 0 and _ai.has(fid) and _ai[fid].hit_by != 0:
		_infect(f, _ai[fid].hit_by)
	f.hp = 0.0
	f.atk = {}
	f.stag = 0.0
	_act(f, "dead")
	if _ai.has(fid):
		Forged.died(self, fid, f, int(_ai[fid].hit_by))      # 6.3: what the weapon that did it leaves behind
		Moves.killed(self, f, int(_ai[fid].hit_by))      # 5.8: a kill opens the killer's flash
	if f.cid == 0 and _ai.has(fid) and _ai[fid].hit_by > 0 and kit(_ai[fid].hit_by).chain:
		# four blast items: what you kill goes off a moment later, and whatever that kills does too
		charge(Vector2(f.x, f.y), _ai[fid].hit_by, Gear.KIT_TUNE.chain_fuse, Gear.KIT_TUNE.chain_dmg, Gear.KIT_TUNE.chain_r, Gear.KIT_TUNE.chain_posture)
	if f.cid == 0:
		Moves.Six.killed(self, Vector2(f.x, f.y))
	emit({"kind": "foe_dead", "fid": fid, "at": Vector2(f.x, f.y), "foe": f.kind, "cid": f.cid, "dealt": f.get("dealt", {}).duplicate()})
	if Attacks.FOES[f.kind].get("boss", false):
		if st.get("boss", 0) == fid:
			st.boss = 0
		emit({"kind": "boss", "what": "dead", "boss": f.kind, "fid": fid, "at": Vector2(f.x, f.y), "dealt": f.get("dealt", {}).duplicate()})
		for o: int in st.foes.keys():
			if st.foes[o].get("summoned", false) and st.foes[o].act != "dead":
				_die(o, st.foes[o])


# ---- what fighters report ----

func from_fighter(cid: int, e: Dictionary) -> void:
	_fresh()
	var me: Dictionary = st.fighters.get(cid, {})
	if me.is_empty():
		return
	for k: String in ["dmg", "posture", "dir"]:
		if e.has(k) and not ((e[k] is float or e[k] is int) and is_finite(e[k])):
			return
	var at := Vector2(me.x, me.y)
	match e.get("kind", ""):
		"strike":
			var fid: int = e.get("fid", 0)
			if not st.foes.has(fid) or Attacks.on_side(st.foes[fid], firm(cid)):
				return
			var f: Dictionary = st.foes[fid]
			var perks: Dictionary = Gear.held(company(cid)).traits
			var w: Dictionary = Defs.WEAPONS.get(owned(cid, "weapon", me.get("weapon", "pipe")), Defs.WEAPONS.pipe)
			var weapon := owned(cid, "weapon", me.get("weapon", "pipe"))
			var heavy: bool = e.get("heavy", false)
			var act := String(e.get("act", ""))
			var shape := String(e.get("shape", ""))
			var blow := Fighter.swing_of(Fighter.HEAVY_ACT[w.heavy] if heavy else "swing3", weapon, shape if not heavy and Fighter.SHAPES.has(shape) else "")
			if act in Fighter.MOVES and Fighter.is_heavy(act) == heavy:
				blow = Fighter.swing_of(act, weapon)
			# power: the host keeps its own count of what the blows before this one can have built
			var pw: Array = _pow.get(cid, [0.0, -9.0, 0])
			_pow[cid] = pw
			var lvl := 0
			if heavy:
				if t - pw[1] > 1.2:           # a new heavy blow: it takes what is there. Its other cuts ride on the same level
					pw[2] = mini(int(pw[0] + 0.001), Fighter.POWER_MAX)
					pw[0] = 0.0
				pw[1] = t
				lvl = clampi(int(e.get("lvl", 0)), 0, int(pw[2]))
				if lvl >= Fighter.POWER_MAX and act == "light":
					blow = Fighter.swing_of("light", weapon)
				elif lvl > 0:
					blow = Fighter.swing_of(act if act in Fighter.MOVES else Fighter.HEAVY_ACT[w.heavy], weapon, "p%d" % mini(lvl, 2))
			else:
				pw[0] = minf(Fighter.POWER_MAX, pw[0] + POWER_TRUST)
			if at.distance_to(Vector2(f.x, f.y)) > maxf(w.reach, blow.reach) + Attacks.radius_of(f) + LATE:
				return
			# what they claim is cut down to what this weapon could do in that time
			var mult := (1.0 + Arsenal.stat(self, cid, "melee")) * Arsenal.hone(self, cid, weapon) * (1.0 + Arsenal.stat(self, cid, "riposte")) * (1.0 + Arsenal.stat(self, cid, "roll_hit")) * Fighter.power_most(perks)
			var part := clampf(float(e.get("dmg", 0)) / (w.dmg * mult), 0.0, maxf(blow.dmg, 1.05) * 1.02 * Fighter.POWER_DMG[lvl])
			var key := Vector2i(cid, fid)
			var due: Array = _strikes.get(key, [t, 4.2])
			due = [t, minf(4.2, due[1] + (t - due[0]) * w.speed * (1.0 + Gear.Forge.num(company(cid), weapon, "quick")) * 4.5)]
			if lvl > 0:
				due[1] = maxf(due[1], part)   # power that was really built is believed
			_strikes[key] = due
			part = minf(part, due[1])
			if part <= 0.02:
				return
			due[1] -= part
			manas[cid] = [manas.get(cid, [150.0, t])[0] + 10.0 * part, manas.get(cid, [150.0, t])[1]]
			var n: float = part * w.dmg * mult
			var posture := clampf(float(e.get("posture", 0)), 0.0, w.posture * maxf(blow.posture, 1.0) * 1.02)
			var more := {"item": weapon}
			if lvl > 0:
				more["lvl"] = lvl
			if act == "swing3" and not heavy:
				more.third = true
			posture *= Attacks.power_posture(f.kind, lvl)      # 5.8 (tune, T5): a full-power blow shakes the Warden more. lvl is the host's own count
			var from_front := absf(angle_difference(f.dir, (at - Vector2(f.x, f.y)).angle())) < 1.2
			if perks.has("backdated"):
				var side := absf(angle_difference(f.dir, (at - Vector2(f.x, f.y)).angle()))
				n *= 1.0 + (Gear.TUNE.behind if side > 1.9 else Gear.TUNE.front if side < 1.2 else 0.0)
			if heavy and perks.has("litigious") and f.get("served", 0.0) > 0.0:
				n *= 1.0 + Gear.TUNE.mark
				f.served = minf(f.served, 0.6)      # all the cuts of one blow count
				_tell("litigious", Vector2(f.x, f.y), cid, fid)
			if heavy and perks.has("disruptive") and f.act == "attack" and not f.atk.is_empty() and f.act_t < f.atk.windup:
				posture *= Gear.TUNE.disrupt
				_tell("disruptive", Vector2(f.x, f.y), cid, fid)
			if heavy and shielded(f, at) and Attacks.FOES[f.kind].has("opens"):
				n *= 0.35             # it knocks the riot shield aside, but the shield takes most of it
				f.open = maxf(f.get("open", 0.0), 1.0)
				more = _with(more, "blocked", true)
			elif not heavy and shielded(f, at):
				n *= Arsenal.LIGHT
				posture *= Arsenal.LIGHT
				more = _with(more, "blocked", true)
			elif not heavy and f.kind == "brute" and f.act != "stagger" and from_front:
				n *= 0.6              # a brute's hide turns light blows from the front. Heavies break through it
			if w.bleed > 0 and not more.has("blocked"):
				f.bleed = maxf(f.get("bleed", 0.0), minf(w.bleed * 14.0, f.get("bleed", 0.0) + w.bleed * part))
				_mind(fid, f).bleed_by = cid
			if damage(fid, n, cid, posture, "heavy" if heavy else "melee", more) > 0.0 and not more.has("blocked"):
				Arsenal.feed_blow(self, cid, weapon, e.get("blow"))      # 5.10: blade hits load the gun
				Arsenal.Own.struck(self, cid, weapon, fid, n, act == "swing3", heavy, at)
			if more.has("third"):
				DeckFx.used(self, cid, "attack", Vector2(f.x, f.y), me.get("dir", 0.0), fid)
			if st.foes.has(fid) and f.act != "dead" and not more.has("blocked"):
				var push: Variant = e.get("push")
				if push is Vector2 and push.is_finite() and (heavy and lvl > 0 or act in Fighter.LAUNCHERS or Fighter.SHAPES.get(shape, {}).has("pull")):
					launch(fid, push, cid, at, lvl > 0)
				elif not f.has("fly"):
					_nudge(f, at)
			if heavy and kit(cid).burst and _now_and_then("burst%d" % cid, Gear.KIT_TUNE.burst_wait):
				Arsenal.boom(self, Vector2(f.x, f.y), Gear.KIT_TUNE.burst_r, n * Gear.KIT_TUNE.burst, Gear.KIT_TUNE.burst_posture, cid, "blast")
			if not perks.is_empty() and st.foes.has(fid):
				_answer(cid, fid, f, e, heavy, n, perks, at)
		"parry":
			var perks: Dictionary = Gear.held(company(cid)).traits
			if t - parried.get(cid, -9.0) > 0.12 and perks.has("rearming") and mags.has(cid):
				mags[cid].n = mini(mags[cid].n + 1, Fighter.mag_of(mags[cid].gun, company(cid).get("skills", {}), company(cid).get("kit", [])))
			var again: bool = t - parried.get(cid, -9.0) > 0.12
			parried[cid] = t
			if again and e.get("perfect", false):
				var pw: Array = _pow.get(cid, [0.0, -9.0, 0])
				pw[0] = minf(Fighter.POWER_MAX, pw[0] + Fighter.POWER_PARRY)
				_pow[cid] = pw
			if again:
				var by: Dictionary = st.foes.get(int(e.get("fid", 0)), {})
				DeckFx.used(self, cid, "parry", Vector2(by.x, by.y) if not by.is_empty() and at.distance_to(Vector2(by.x, by.y)) < 6.0 else at, me.get("dir", 0.0), int(e.get("fid", 0)), e.get("perfect", false))
				if st.foes.has(int(e.get("fid", 0))) and not e.has("shot") and st.foes[int(e.fid)].act == "dead":
					return
			if e.has("shot"):
				for s: Dictionary in st.shots:
					if s.id == e.shot and s.cid == 0 and at.distance_to(Vector2(s.x, s.y)) < 5.0:
						if e.get("perfect", false):
							Moves.flash_open(self, cid, "parry")
						if not Moves.catch(self, cid, s, at):      # a fourth one turns round at once, as every shot did before
							Arsenal.reflect(self, s, cid, at, float(e.get("dir", s.dir + PI)))
						if again:
							_sweep(cid, at)
						return
				return
			var fid: int = e.get("fid", 0)
			if not st.foes.has(fid):
				return
			var f: Dictionary = st.foes[fid]
			if Attacks.on_side(f, firm(cid)) or f.act != "attack" or f.atk.is_empty() or f.atk.red or at.distance_to(Vector2(f.x, f.y)) > f.atk.r + 5.0:
				return
			var a := _mind(fid, f)
			var seq: int = e.get("seq", f.atk.seq)
			if a.parried.get(cid, -1) >= seq or seq > f.atk.seq:
				return
			a.parried[cid] = seq
			var town: Object = _sim.get_ref()
			if town is Sim:
				SimTown.parried(town, cid)
			if Town.has(company(cid), "counter"):      # the town's Counter-offer
				for other: int in near(at, Town.COUNTER_R):
					if other != fid:                  # the one that struck is paid back below
						damage(other, Town.COUNTER_DMG, cid, 10.0, "spell")
				emit({"kind": "move", "what": "counter", "at": at, "r": Town.COUNTER_R, "pid": cid, "cid": firm(cid)})
			a.touch = t
			_fought[cid] = t
			if e.get("perfect", false):
				Moves.flash_open(self, cid, "parry")      # 5.8: a perfect parry opens the flash
			var d: Dictionary = Attacks.FOES[f.kind]
			if d.has("opens"):
				f.open = d.opens
			if perks.has("litigious"):
				f.served = Gear.TUNE.mark_time
			if kit(cid).mark:
				brand(fid, "mark", cid)
			if Arsenal.stat(self, cid, "parry_all") > 0.0:      # 6.3, the skill Class action
				for o: int in near(at, SkillTree.PARRY_ALL):
					brand(o, "mark", cid)
			# the slow, heavy blows cost it more when they're turned. Read now: the sweep below may stagger it, and then its attack is gone
			var turned: float = d.parry * (Attacks.BIG if f.atk.windup >= 0.95 else 1.0) * (1.0 + Arsenal.stat(self, cid, "parry_posture"))
			_sweep(cid, at)
			if not st.foes.has(fid) or f.act == "dead" or f.hp <= 0.0:
				return                    # the sweep finished it
			if perks.has("inflammatory"):
				ignite(fid, Gear.TUNE.burn + Gear.TUNE.burn_part * Gear.WEAPONS.get(owned(cid, "weapon", "pipe"), Gear.WEAPONS.pipe).dmg, cid)
			if f.act != "stagger" and f.act != "roar":
				_unbalance(fid, f, a, d, turned)
		"hurt", "block":
			var who: Dictionary = st.foes.get(int(e.get("by", 0)), {})
			_fought[cid] = t
			if e.kind == "hurt":
				DeckFx.hurt(self, cid)
			if e.kind == "hurt" and not who.is_empty():
				Arsenal.Own.owed(self, cid, int(e.by), float(e.get("n", 0.0)))
			if _ai.has(int(e.get("by", 0))):
				_ai[int(e.by)].touch = t      # it landed a blow, or had one guarded: the chase is still a fight
			if not who.is_empty() and has(who, "clawback") and who.act != "dead" and who.hp > 0.0 and _now_and_then("claw%d" % int(e.by), 0.3):
				who.hp = minf(who.max, who.hp + clampf(float(e.get("n", 0.0)), 0.0, 60.0) * 3.0)
				_tell("clawback", Vector2(who.x, who.y), cid, int(e.by))
			if e.has("shot"):
				for i in st.shots.size():
					if st.shots[i].id == e.shot and st.shots[i].cid == 0:
						if _ai.has(int(st.shots[i].get("fid", 0))):
							_ai[int(st.shots[i].fid)].touch = t
						Moves.lead_shot_ends(self, st.shots[i], at, cid)
						st.shots.remove_at(i)
						return
		"cast":
			var last: float = casts.get(cid, -9.0)
			Arsenal.cast(self, cid, me, at, e)
			if casts.get(cid, -9.0) != last:
				_nest_spell(cid, e.get("spell", ""), near_me(at, e, 3.0), e.get("dir", me.get("dir", 0.0)))
		"shoot":
			Arsenal.shoot(self, cid, me, at, e)
		"beam":
			Arsenal.beam(self, cid, me, at, e)
		"ride":
			var fid: int = e.get("fid", 0)
			match e.get("what", ""):
				"start":
					take(fid, cid)
				"attack":
					_ride_attack(fid, cid, String(e.get("move", "")), float(e.get("dir", 0.0)))
				"end":
					if st.foes.has(fid) and int(st.foes[fid].get("rider", 0)) == cid:
						eject(fid)
		"reload":
			Arsenal.take_ammo(self, cid, me, e)
		"ult":
			Arsenal.ult(self, cid, me, at, e)
		"move":
			Moves.from_fighter(self, cid, me, at, e)
		"own":                            # 6.3: an item's own attack
			Arsenal.Own.use(self, cid, me, at, e)
		"down":
			for a: Dictionary in _ai.values():
				a.heat.erase(cid)


# ---- launch ----

## What the host believes a fighter has built, in whole levels. Bullets that land add to it too (Arsenal)
func power_of(pid: int) -> int:
	return mini(int(float(_pow.get(pid, [0.0])[0]) + 0.001), Fighter.POWER_MAX)


func add_power(pid: int, n: float) -> void:
	var pw: Array = _pow.get(pid, [0.0, -9.0, 0])
	pw[0] = clampf(pw[0] + n, 0.0, Fighter.POWER_MAX)
	_pow[pid] = pw


## Throws a creature: push is the way and the metres (towards the fighter for a pull). Bosses and mini-bosses stay where they are,
## the big ones that never flinch only move for a blow with power (strong). What it flies into is hurt, and so is it
func launch(fid: int, push: Vector2, pid: int, from: Vector2, strong := false) -> void:
	var f: Dictionary = st.foes.get(fid, {})
	if f.is_empty():
		return
	var d: Dictionary = Attacks.FOES[f.kind]
	if d.get("boss", false) or f.act in ["held", "dead", "sleep"] or f.get("elite", 0) == 2 or f.get("rooted", false) or int(f.get("rider", 0)) != 0 or f.cid != 0:
		return
	if not d.flinch and not strong:
		return
	var here := Vector2(f.x, f.y)
	var most: float = LAUNCH_MOST * (1.0 if d.flinch else LAUNCH_HEAVY)
	if push.dot(here - from) < 0.0:       # a pull stops in front of whoever pulled
		most = minf(most, maxf(0.0, here.distance_to(from) - d.rad - Fighter.RADIUS - 0.6))
	push = push.limit_length(most)
	if push.length() < 0.3:
		return
	f.fly = [push.x / LAUNCH_TIME, push.y / LAUNCH_TIME, LAUNCH_TIME, pid]
	if d.flinch and f.act != "stagger":
		f.atk = {}
		_act(f, "flinch")
	emit({"kind": "launch", "what": "go", "fid": fid, "at": here, "to": here + push, "cid": pid})


func _fly(fid: int, f: Dictionary, d: Dictionary, dt: float) -> void:
	var fly: Array = f.fly
	var here := Vector2(f.x, f.y)
	var v := Vector2(fly[0], fly[1])
	var step := minf(dt, float(fly[2]))
	var to := here + v * step
	var p := _slide(here, to, d.rad, f.cid)
	f.x = p.x
	f.y = p.y
	fly[2] = float(fly[2]) - dt
	var pid := int(fly[3])
	if p.distance_to(to) > v.length() * step * 0.5:
		f.erase("fly")                # a rock or a building ends it
		emit({"kind": "launch", "what": "wall", "fid": fid, "at": p, "cid": pid})
		damage(fid, LAUNCH_WALL, pid, 40.0, "melee", {"plain": true})
		return
	for o: int in hostile:
		if o == fid or not st.foes.has(o):
			continue
		var e: Dictionary = st.foes[o]
		if e.act == "dead" or e.cid != 0 or e.has("fly") or p.distance_to(Vector2(e.x, e.y)) > d.rad + Attacks.radius_of(e):
			continue
		f.erase("fly")                # into another one: both feel it, the one that stood there more
		emit({"kind": "launch", "what": "crash", "fid": fid, "into": o, "at": p, "cid": pid})
		damage(o, LAUNCH_HIT, pid, LAUNCH_POSTURE, "melee", {"plain": true})
		damage(fid, LAUNCH_HIT, pid, 20.0, "melee", {"plain": true})
		return
	if fly[2] <= 0.0:
		f.erase("fly")


## Every blow moves a small creature a little, away from whoever struck
func _nudge(f: Dictionary, from: Vector2) -> void:
	var d: Dictionary = Attacks.FOES[f.kind]
	if not d.flinch or f.act in ["held", "dead"] or f.cid != 0:
		return
	var here := Vector2(f.x, f.y)
	var p := _slide(here, here + (here - from).normalized() * NUDGE, d.rad, f.cid)
	f.x = p.x
	f.y = p.y


# ---- the Takeover ----

## A fighter jumps into a creature that has lost its balance. Only Fighter.TAKE_KINDS, never an elite of rank 2. False = refused
func take(fid: int, pid: int) -> bool:
	_fresh()
	var f: Dictionary = st.foes.get(fid, {})
	var me: Dictionary = st.fighters.get(pid, {})
	if f.is_empty() or me.is_empty() or me.get("down", false) or not f.kind in Fighter.TAKE_KINDS or f.act != "stagger" or f.cid != 0 or int(f.get("elite", 0)) >= 2 or f.hp <= 0.0:
		return false
	if Attacks.on_side(f, firm(pid)) or Vector2(me.x, me.y).distance_to(Vector2(f.x, f.y)) > Fighter.TAKE_REACH + Attacks.radius_of(f) + LATE:
		return false
	for o: Dictionary in st.foes.values():
		if int(o.get("rider", 0)) == pid:
			return false              # one body at a time
	f.rider = pid
	f.ride_until = t + Fighter.TAKE_TIME + 1.0
	f.cid = firm(pid)
	f.target = 0
	f.atk = {}
	f.stag = 0.0
	f.posture = 0.0
	f.erase("fly")
	_act(f, "idle")
	_ai.erase(fid)
	emit({"kind": "ride", "what": "start", "fid": fid, "at": Vector2(f.x, f.y), "cid": pid})
	return true


## The rider's order: one of the body's own blows, the way the rider looks
func _ride_attack(fid: int, pid: int, m: String, dir: float) -> void:
	var f: Dictionary = st.foes.get(fid, {})
	if f.is_empty() or int(f.get("rider", 0)) != pid or f.act == "attack" or f.act == "dead" or not m in Fighter.TAKE_MOVES.values() or not is_finite(dir):
		return
	var a := _mind(fid, f)
	var here := Vector2(f.x, f.y)
	f.dir = dir
	_set_target(a, "", 0)
	a.at = here + Vector2.from_angle(dir) * 3.0
	a.trad = 0.0
	_start(f, a, m, here)
	f.atk.windup *= TAKE_QUICK
	f.atk.recover *= TAKE_QUICK


## A body with a rider does what the rider's feet and hands say (the fighter's "rmx", "rmy", "dir")
func _ridden(fid: int, f: Dictionary, a: Dictionary, d: Dictionary, sd: float) -> void:
	var pid := int(f.rider)
	var p: Dictionary = st.fighters.get(pid, {})
	if p.is_empty() or p.get("down", false) or t > float(f.get("ride_until", 0.0)) or (int(p.get("ride", 0)) != fid and t > float(f.ride_until) - Fighter.TAKE_TIME + 1.0):
		eject(fid)
		return
	var here := Vector2(f.x, f.y)
	var look: float = p.get("dir", f.dir)
	if f.act == "attack":
		a.at = here + Vector2.from_angle(f.dir) * 3.0
		_swing(fid, f, a, d, sd)
		return
	if f.act == "stagger" or f.act == "flinch":
		_act(f, "idle")
	f.dir = look if is_finite(look) else f.dir
	var go := Vector2(float(p.get("rmx", 0.0)), float(p.get("rmy", 0.0)))
	if not go.is_finite():
		go = Vector2.ZERO
	a.push = Vector2.ZERO
	var moved := _move(f, a, here, go.limit_length(1.0) * d.speed * TAKE_SPEED, sd, d.rad)
	var act := "walk" if moved > 0.4 * sd else "idle"
	if f.act != act:
		_act(f, act)


## The rider leaps out and the body bursts
func eject(fid: int) -> void:
	var f: Dictionary = st.foes.get(fid, {})
	if f.is_empty() or not f.has("rider"):
		return
	var pid := int(f.rider)
	var at := Vector2(f.x, f.y)
	emit({"kind": "ride", "what": "end", "fid": fid, "at": at, "cid": pid})
	Arsenal.boom(self, at, TAKE_R, TAKE_BOOM, TAKE_POSTURE, pid, "blast")
	f.erase("rider")
	f.cid = 0
	f.dealt[pid] = f.dealt.get(pid, 0.0) + f.hp
	_mind(fid, f).hit_by = pid
	if f.act != "dead":
		f.hp = 0.0
		_die(fid, f)


## Four blade items: a parry strikes everything around the one who parried
func _sweep(pid: int, at: Vector2) -> void:
	Moves.Six.parried(self, pid, at)
	if not kit(pid).sweep:
		return
	var weapon := owned(pid, "weapon", "pipe")
	var n: float = Defs.WEAPONS.get(weapon, Defs.WEAPONS.pipe).dmg * (1.0 + Arsenal.stat(self, pid, "melee")) * Arsenal.hone(self, pid, weapon) * Gear.KIT_TUNE.sweep
	emit({"kind": "kit", "what": "sweep", "at": at, "r": Gear.KIT_TUNE.sweep_r, "cid": pid})
	for o: int in near(at, Gear.KIT_TUNE.sweep_r):
		damage(o, n, pid, Gear.KIT_TUNE.sweep_posture, "melee")


func owned(cid: int, key: String, fallback: String) -> String:
	var c := company(cid)
	return Gear.held(c)[key] if c.has(key) and key in ["weapon", "gun"] else c.get(key, fallback)


## Living hostile creatures touching the circle
func near(at: Vector2, r: float) -> Array:
	var out := []
	for fid: int in st.foes:
		var f: Dictionary = st.foes[fid]
		if f.cid == 0 and f.act != "dead" and at.distance_to(Vector2(f.x, f.y)) <= r + Attacks.radius_of(f):
			out.append(fid)
	return out


# ---- getting about ----

func _rect(b: Dictionary) -> Rect2:
	return Rect2(Vector2(b.x, b.y) * Defs.CELL, Vector2(Defs.BUILDS[b.kind].size) * Defs.CELL)


func _refresh_builds() -> void:
	var base: Dictionary = Sim.Raid.base(st)
	if st.builds.size() == _built_n and t < _built_at and int(base.get("v", 0)) == _base_v:
		return
	_base_v = int(base.get("v", 0))
	_built_n = st.builds.size()
	_built_at = t + 2.0
	for c: Vector2i in _built:
		var i := c.y * Defs.MAP.x + c.x
		_solid[i] = _rock[i]
		_grid.set_point_solid(c, _rock[i] != 0)
	_built.clear()
	_fence.clear()
	_house.clear()
	_by_cid = {}
	for bid: int in st.builds:
		var b: Dictionary = st.builds[bid]
		if not _by_cid.has(b.cid):
			_by_cid[b.cid] = []
		_by_cid[b.cid].append(bid)
		if b.kind == "field":
			continue                  # fields can be walked over
		var size: Vector2i = Defs.BUILDS[b.kind].size
		for y in size.y:
			for x in size.x:
				var c := Vector2i(int(b.x) + x, int(b.y) + y)
				if _grid.is_in_boundsv(c):
					_solid[c.y * Defs.MAP.x + c.x] = FENCE if b.kind == "fence" else HOUSE
					_house[c.y * Defs.MAP.x + c.x] = bid
					if b.kind == "fence":
						_fence[c.y * Defs.MAP.x + c.x] = [bid, int(b.cid)]
					_grid.set_point_solid(c)
					_built.append(c)
	if base.get("held", "") == "them":
		for i in Sim.Raid.PARTS.size():
			if not Sim.Raid.stops(Sim.Raid.kind(i)) or not Sim.Raid.alive(base, i):
				continue
			var r: Rect2i = Sim.Raid.cells(base, i)
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					if _rock[y * Defs.MAP.x + x] == 0:
						_solid[y * Defs.MAP.x + x] = BASE
						_grid.set_point_solid(Vector2i(x, y))
						_built.append(Vector2i(x, y))


## Can't a creature walk here? own: the company it belongs to, whose fences let it pass
func blocked(p: Vector2, own := 0) -> bool:
	var cell := solid_at(p)
	return cell != 0 and not (cell == FENCE and own != 0 and _fence[_index(p)][1] == own)


## 0 when open, otherwise ROCK, HOUSE or FENCE
func solid_at(p: Vector2) -> int:
	var x := int(floorf(p.x / Defs.CELL))
	var y := int(floorf(p.y / Defs.CELL))
	return ROCK if x < 0 or y < 0 or x >= Defs.MAP.x or y >= Defs.MAP.y else _solid[y * Defs.MAP.x + x]


func _index(p: Vector2) -> int:
	return int(floorf(p.y / Defs.CELL)) * Defs.MAP.x + int(floorf(p.x / Defs.CELL))


## Push away from neighbours
func _crowd(here: Vector2, rad: float) -> Vector2:
	var push := Vector2.ZERO
	var r := rad + 0.9
	for q in _pos:
		var dx := here.x - q.x
		if dx > r or dx < -r:
			continue
		var dy := here.y - q.y
		if dy > r or dy < -r or (dx == 0.0 and dy == 0.0):
			continue
		var d := sqrt(dx * dx + dy * dy)
		if d < r:
			push += Vector2(dx, dy) / d * (r - d) * 3.0
	return push.limit_length(3.0)


## Which way to walk: straight there, or along a path once it has been stuck for a moment
func _way(a: Dictionary, here: Vector2, to: Vector2, dt: float) -> Vector2:
	a.mark_t += dt
	a.path_left -= dt
	if a.path_left > 0.0 and a.pi < a.path.size():
		if here.distance_to(a.path[a.pi]) < 0.7:
			a.pi += 1
			a.mark = here
			a.mark_t = 0.0
		if a.pi < a.path.size() and a.mark_t < 2.0:
			return here.direction_to(a.path[a.pi])
		a.path_left = 0.0
	if a.mark_t > 0.7:
		var stuck: bool = here.distance_to(a.mark) < 0.7
		a.mark = here
		a.mark_t = 0.0
		if stuck and _paths < 1:
			_paths += 1
			_follow(a, _find(here, to), here)
	return here.direction_to(to)


## Middles of the cells on the way there, or as near as it gets
func _find(here: Vector2, to: Vector2) -> PackedVector2Array:
	var size := Vector2(Defs.MAP) * Defs.CELL - Vector2.ONE * 0.1
	var from := Vector2i((here.clamp(Vector2.ZERO, size) / Defs.CELL).floor())
	var goal := Vector2i((to.clamp(Vector2.ZERO, size) / Defs.CELL).floor())
	var out := PackedVector2Array()
	for c in _grid.get_id_path(from, goal, true).slice(1):
		out.append((Vector2(c) + Vector2.ONE * 0.5) * Defs.CELL)
	return out


func _follow(a: Dictionary, path: PackedVector2Array, here: Vector2) -> void:
	a.path = path
	a.pi = 0
	a.path_left = 8.0
	a.mark = here
	a.mark_t = 0.0


func _move(f: Dictionary, a: Dictionary, here: Vector2, go: Vector2, sd: float, rad: float) -> float:
	if go != Vector2.ZERO and a.path_left <= 0.0:
		# feel ahead and lean to the first open side, trying the side that worked last time first
		var ahead := go.normalized() * (rad + 0.7)
		for i in TILT.size():
			var turn: float = TILT[(int(a.tilt) if i == 0 else i)]
			if i == 0 and a.tilt != 0 and not blocked(here + ahead, f.cid):
				a.tilt = 0
				break
			if not blocked(here + ahead.rotated(turn), f.cid):
				if i != 0:
					a.tilt = i
				go = go.rotated(turn)
				break
	var v: Vector2 = go + a.push
	if v == Vector2.ZERO:
		return 0.0
	var to := _slide(here, here + v * sd, minf(rad, 0.6), f.cid)
	f.x = to.x
	f.y = to.y
	return go.length() * sd if to != here else 0.0


## Moves in small steps, sliding along walls. A body that starts inside one may leave
func _slide(from: Vector2, to: Vector2, rad: float, own := 0) -> Vector2:
	if blocked(from, own):
		var side: Rect2i = [Rect2i(Vector2i.ZERO, Defs.LAND), Defs.RIFT, World.Halls.AREA, Defs.TOWN][World.side(from)]
		return to.clamp(Vector2(side.position) * Defs.CELL + Vector2.ONE, Vector2(side.end) * Defs.CELL - Vector2.ONE)
	rad = minf(rad, 0.8)
	var n := maxi(1, ceili(from.distance_to(to) / 0.8))
	var d := (to - from) / n
	var p := from
	for i in n:
		var x := Vector2(p.x + d.x, p.y)
		if d.x != 0.0 and not blocked(x + Vector2(signf(d.x) * rad, 0), own) and not blocked(x, own):
			p = x
		var y := Vector2(p.x, p.y + d.y)
		if d.y != 0.0 and not blocked(y + Vector2(0, signf(d.y) * rad), own) and not blocked(y, own):
			p = y
	return p
