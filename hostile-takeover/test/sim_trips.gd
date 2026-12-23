extends SceneTree
## Is the Rift worth it? The same company once stays home and once takes a trip, then both work on until the haul is used up.
## godot --headless -s test/sim_trips.gd -- seeds=5 at=20,45,70       "1.5" = the trip's minutes brought in half as much again as staying home did

const PLAYER := {"title": "Player", "think": 2.5, "debt": 0.5, "shares": 0.1, "guard": 1.3, "short": 0.0, "plot": 0.0, "climb": 1.6}
const DT := 1.0 / 30.0
const DEPTH_TIME := 125.0              # seconds a depth takes, with looting and choosing
const AFTER := 600.0


func _init() -> void:
	var opt := {"seeds": "5", "at": "20,45,70"}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		opt[kv[0]] = kv[1]
	for s in opt.seeds.split(","):
		var sim := Sim.new(int(s))
		sim.add_company("P", false, "engineer")
		sim.add_company("", true, "mage")
		var brain := _brain()
		for m in opt.at.split(","):
			while sim.state.t < int(m) * 60.0:
				_live(sim, brain, true)
				if int(sim.state.t * 30.0) % 900 == 0 and SimStory.ready(sim.state, 1):
					SimStory.beat(sim, 1, SimStory.BOSSES[sim.state.companies[1].chapter - 1])
				if sim.state.companies[1].chapter < 4 and sim.state.companies[1].worth > [9000, 35000, 80000][sim.state.companies[1].chapter - 1]:
					sim.state.companies[1].chapter += 1
			var c: Dictionary = sim.state.companies[1]
			var save := JSON.stringify(sim.to_save())
			for trip in [1]:          # which trip of this kind it is: how deep it has been before
				var best: int = SimRift.FIRST[c.chapter - 1] + trip
				var got := []
				for go in 2:
					got.append(_try(save, go == 1, best))
				var mins: float = 3 * DEPTH_TIME / 60.0
				print("seed %s, %s min, chapter %d, worth %.0fk, earns %d/min: depths %s  home %+.0f, trip %+.0f  = %.2f (%s)" % [s, m, c.chapter, c.worth / 1000.0, c.profit, got[1][1], got[0][0], got[1][0],
					1.0 + (got[1][0] - got[0][0]) / maxf(1.0, got[0][0] * mins * 60.0 / (mins * 60.0 + AFTER)), got[1][2]])
	quit()


func _brain() -> Dictionary:
	return {"style": 0, "next": 0.0, "turn": 0, "spots": {}, "short_t": 0.0, "wants": ""}


## What cash comes in over the trip and the ten minutes after it.
func _try(save: String, go: bool, best: int) -> Array:
	var sim := Sim.new(1)
	sim.from_save(JSON.parse_string(save))
	var c: Dictionary = sim.state.companies[1]
	c.depth = best
	c.rift_trips = 3
	sim._rng.seed = 7
	var brain := _brain()
	sim.state.foes.clear()
	sim.state.boss = 0
	sim.state.wave = {}
	var from: float = c.cash
	var depths := []
	var haul := {}
	var fee := 0
	if go:
		fee = SimRift.fee(sim.state, 1)
		sim.pay(1, -fee, "Rift", false)
		var d := SimRift.start_depth(sim.state, 1)
		if c.chapter < 2: d = 1
		for i in 3:
			depths.append(d + i)
			for list: Dictionary in [SimRift.loot(d + i), {"essence": 1 + d + i}]:
				for g: String in list:
					haul[g] = haul.get(g, 0) + list[g]
	for i in int((3 * DEPTH_TIME + AFTER) * 30):
		_live(sim, brain, not go or sim.state.t > 0.0 and i > 3 * DEPTH_TIME * 30, true)
		if go and i == int(3 * DEPTH_TIME * 30):
			for g: String in haul:
				sim.add_stock(1, g, haul[g])
		if go and i > 3 * DEPTH_TIME * 30 and i % 150 == 0:
			for good in ["tonic", "relicware"]:
				if not Checks.has_rift_goods(sim.state, 1, good):
					continue
				for g: String in ["bread", "steel"]:
					if Defs.RECIPES[good]["in"].has(g) and int(c.stock.get(g, 0)) < 12:
						sim.command(1, "buy", {"good": g, "n": 12})
				var on := 0
				for bid: int in sim.state.builds:
					var b: Dictionary = sim.state.builds[bid]
					if b.cid == 1 and b.kind == Defs.RECIPES[good].at and on < 2:
						on += 1
						if b.make != good and b.next != good:
							sim.command(1, "make", {"bid": bid, "good": good})
	var left := {}
	for g in ["essence", "voidglass", "heartstone", "tonic", "relicware"]:
		if c.stock.get(g, 0) > 0:
			left[g] = c.stock[g]
			c.stock[g] = 0                 # only what was turned into money counts
	return [c.cash - from, depths, "haul %s, left %s, fee %d" % [haul, left, fee]]


func _live(sim: Sim, brain: Dictionary, home: bool, calm := false) -> void:
	if home:
		var at := sim.hq_pos(1)
		for bid in sim._fields.get(1, []):
			at = Sim.build_pos(sim.state.builds[bid])
			break
		sim.state.fighters[1] = {"x": at.x, "y": at.y, "down": false}
	else:
		sim.state.fighters.erase(1)
	sim.state.rift = {} if home else {"seed": 1, "depth": 1, "phase": "choose", "ends": INF, "left": 0, "party": [1], "bag": {}, "items": {}, "chests": []}
	sim.hid.rift = {"gone": {1: -INF}}
	sim.step(DT)
	sim.drain_events()
	if calm:                               # nobody attacks and nobody invests, so the trip is the only difference
		sim.state.anger = 0.0
		sim.hid.wave_at = INF
		sim.hid.feud.next = INF
		return
	if sim._tick % 75 == 0:
		SimRival.think(sim, 1, brain, PLAYER)
	if sim.foes != null and sim._tick % 15 == 0:
		if sim.state.boss != 0:
			sim.foes.hurt(sim.state.boss, 25.0, 0)
		for fid: int in sim.state.foes.keys():
			if sim.state.foes.has(fid) and sim.state.foes[fid].cid == 0 and fid != sim.state.boss:
				sim.foes.hurt(fid, 10.0, 0)
