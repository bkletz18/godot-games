extends RefCounted
## Work orders: once the first steps are over, the company is offered two conditions for the siege of the Iron Hills and takes one or neither.
## Each makes it harder and pays an extra reward when the Warden falls. No class_name, use Sim.Work.
## state.work {} or {"offer": [id, id], "pick": "" (open) | id | "none", "family": what "thick" hardens him against, "paid": bool}

const ALL := {
	"short": {"title": "Short supply", "icon": "truck", "bad": "The siege camp starts with half its shells", "good": "Emergency deliveries are ready twice as often"},
	"night": {"title": "Night shift", "icon": "melee", "bad": "Every group of creatures brings one more shooter", "good": "Leaders with special moves come twice as often"},
	"thick": {"title": "Thick hide", "icon": "boss", "bad": "The Warden starts the siege hardened against %s", "good": "You know it now, so you can plan for it"},
	"roads": {"title": "Bad roads", "icon": "warn", "bad": "Your trucks drive a quarter slower", "good": "You get a second factory for free"}}
const WORDS := {"blade": "blades", "gun": "bullets", "blast": "blasts"}
const SLOW := 0.75                    # a truck's speed on bad roads
const CASH := 5000                    # the reward for a player who already owns every special move


static func pick(state: Dictionary) -> String:
	return String(state.get("work", {}).get("pick", ""))


## Is this work order in force? Works on a guest's state.
static func has(state: Dictionary, id: String) -> bool:
	return pick(state) == id


## The two offers while nobody has chosen, else [].
static func offers(state: Dictionary) -> Array:
	var w: Dictionary = state.get("work", {})
	return w.get("offer", []) if String(w.get("pick", "")) == "" else []


## One side of an offer in words, "bad" or "good".
static func says(state: Dictionary, id: String, side: String) -> String:
	var line := String(ALL.get(id, {}).get(side, ""))
	return line % WORDS.get(String(state.get("work", {}).get("family", "")), "blades") if line.contains("%s") else line


## Twice a second. The offer comes when the first steps are over and goes when a camp stands or the hills are taken: the choice is about what comes first.
static func step(sim: Sim) -> void:
	var s := sim.state
	if not Sim.together(s) or s.has("school") or not s.get("guide_done", false):
		return
	var hills: Dictionary = s.regions.get(SimSiege.REGION, {})
	var late: bool = int(hills.get("camps", 0)) > 0 or not s.siege.is_empty() or hills.get("held", "") != "boss"
	if not s.has("work"):
		if late:
			return
		var luck := RandomNumberGenerator.new()      # its own dice: the offer belongs to the land, and nothing else rolls differently for it
		luck.seed = hash([s.seed, "work"])
		var ids: Array = ALL.keys()
		ids.remove_at(luck.randi() % ids.size())
		ids.remove_at(luck.randi() % ids.size())
		s["work"] = {"offer": ids, "pick": "", "family": WORDS.keys()[luck.randi() % WORDS.size()], "paid": false}
		sim.emit_event({"kind": "work", "what": "offer", "cid": SimSiege._cid(sim)})
	elif late and pick(s) == "":
		s.work.pick = "none"


## "" = this player may answer the offer. Works on a guest's state.
static func can_pick(state: Dictionary, pid: int) -> String:
	if offers(state).is_empty():
		return "No work order is open"
	return "" if pid == Sim.Crew.HOST or not Sim.crew(state, Sim.firm(state, pid)).has(Sim.Crew.HOST) else "The host picks the work order"


## work{"id": one of the two, or "none"}
static func command(sim: Sim, pid: int, args: Dictionary) -> String:
	var s := sim.state
	var no := can_pick(s, pid)
	if no != "":
		return no
	var id := Sim.word(args, "id")
	if id != "none" and not id in offers(s):
		return "That work order is not on offer"
	s.work.pick = id
	var cid := Sim.firm(s, pid)
	if id == "roads":
		var gifts: Dictionary = s.companies[cid].get_or_add("free", {})
		gifts["factory"] = int(gifts.get("factory", 0)) + 1
	if id != "none":
		sim.news("%s took on a work order: %s" % [s.companies[cid].name, ALL[id].title])
	sim.emit_event({"kind": "work", "what": "pick", "id": id, "pid": pid, "cid": cid, "text": "No work order. Business as usual" if id == "none" else "Work order: %s" % ALL[id].title})
	return ""


## The Warden fell with a work order in force: everybody gets a special move they lack, their own class's first, and whoever has them all brings in cash.
## Until the ore depot pays with its own picks. Pays once.
static func pay(sim: Sim, cid: int) -> void:
	var s := sim.state
	if not ALL.has(pick(s)) or s.work.get("paid", false):
		return
	s.work["paid"] = true
	for pid: int in Sim.crew(s, cid):
		var move := SimHunt.lacks(s.players[pid])
		if move != "":
			SimHunt.teach(sim, pid, move, sim.where(pid))
		else:
			sim.pay(cid, float(CASH), "Work order", true, sim.hq_pos(cid))
	sim.emit_event({"kind": "work", "what": "paid", "id": pick(s), "cid": cid, "text": "Work order done: %s" % ALL[pick(s)].title})
