class_name SimCouncil
extends RefCounted
## Votes. One company, one vote. A law holds for a few minutes and is listed in state.policy as {effect: end time}.

const EFFECTS := {
	"drill_cap": {"title": "Drilling cap", "about": "Every drill digs at half speed", "time": 180.0},
	"anger_tax": {"title": "Anger tax", "about": "Companies that anger the land more than average pay the others", "time": 180.0},
	"holiday": {"title": "Market holiday", "about": "Nobody can buy or sell goods", "time": 60.0}}
const COST := 250
const TIME := 30.0
const REST := 120.0
const TAX := 30.0                     # dollars a minute for each point of anger over the average


static func command(sim: Sim, cid: int, what: String, args: Dictionary) -> String:
	var v: Dictionary = sim.state.vote
	if what == "vote":
		if v.is_empty() or v.id != Sim.num(args, "id"):
			return "That vote is over"
		if not args.get("yes") is bool:
			return "Yes or no?"
		v.yes[cid] = args.yes
		return ""
	var effect := Sim.word(args, "effect")
	if not EFFECTS.has(effect):
		return "Nobody can vote on that"
	if not v.is_empty():
		return "Another vote is still open"
	if sim.state.policy.has(effect):
		return "That is already the law"
	if sim.state.t < sim.hid.vote_at:
		return "The council meets again in %d seconds" % ceili(sim.hid.vote_at - sim.state.t)
	var c: Dictionary = sim.state.companies[cid]
	if c.cash < COST:
		return "A proposal costs %s" % Defs.fmt(COST)
	sim.pay(cid, -COST, "Council fee", false)
	sim.state.vote = {"id": sim.new_id(), "text": "%s: %s" % [EFFECTS[effect].title, EFFECTS[effect].about], "ends": sim.state.t + TIME, "yes": {cid: true}, "effect": effect}
	sim.news("%s calls a vote. %s" % [c.name, sim.state.vote.text])
	return ""


static func step(sim: Sim, dt: float) -> void:
	var t: float = sim.state.t
	var v: Dictionary = sim.state.vote
	if not v.is_empty() and (t >= v.ends or v.yes.size() >= sim.state.companies.size()):
		var yes: int = v.yes.values().count(true)
		var no: int = v.yes.size() - yes
		if yes > no:
			sim.state.policy[v.effect] = t + EFFECTS[v.effect].time
		sim.news("%s: %d for, %d against. %s" % [EFFECTS[v.effect].title, yes, no, "It is now law" if yes > no else "Rejected"])
		sim.state.vote = {}
		sim.hid.vote_at = t + REST
		for cid: int in sim.hid.gifts:
			sim.hid.gifts[cid] = {}       # favours are used up
	for e: String in sim.state.policy.keys():
		if t >= sim.state.policy[e]:
			sim.state.policy.erase(e)
			sim.news("%s has ended" % EFFECTS[e].title)
	if sim.state.policy.has("anger_tax") and int(t / 10.0) != int((t - dt) / 10.0):
		_tax(sim)


static func _tax(sim: Sim) -> void:
	var all: Dictionary = sim.state.companies
	var mean := 0.0
	for c: Dictionary in all.values():
		mean += c.anger / all.size()
	var pot := 0.0
	var good := []
	for cid: int in all:
		var over: float = all[cid].anger - mean
		if over > 0.0:
			var due := minf(all[cid].cash, over * TAX / 6.0)
			sim.pay(cid, -due, "Anger tax")
			pot += due
		else:
			good.append(cid)
	for cid: int in good:
		if pot > 0.0:
			sim.pay(cid, pot / good.size(), "Anger tax share")
