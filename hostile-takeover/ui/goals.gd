class_name UiGoals
extends RefCounted
## Shows the step that Guide picked: what to do, exactly what to press, and how long until you can afford it.

var ui: UiRoot
var done := {}
## Closed by the player. Together that ends the tutorial for the whole company (the hills line takes over)
var hidden := false:
	set(v):
		if v and not hidden and ui != null and Sim.together(ui.state) and not ui.state.get("guide_done", false):
			ui.cmd("guide", {"skip": true})
		hidden = v
var list: Array[Dictionary]
var _now := {}
var _wait := 0
var seen_class := false            # the Class page has been open: the wait for the steel asks for it once
var seen_venture := false          # the Venture panel has been open: the first steps are over


func _init(ui_: UiRoot) -> void:
	ui = ui_
	_list(Guide.STEPS)


func _list(ids: Array[String]) -> void:
	if list.size() == ids.size() and (list.is_empty() or list[-1]["id"] == ids[-1]):
		return
	list.clear()
	for id in ids:
		list.append({"id": id})


func reset() -> void:
	done.clear()
	hidden = false
	_now = {}
	_wait = 0
	seen_venture = false
	seen_class = false


## Kept for the settings screen: the words are built when they are drawn, so new keys show at once.
func words() -> void:
	ui._dirty = true


func left() -> Array[Dictionary]:
	return list.filter(func(g: Dictionary) -> bool: return not done.has(g["id"]))


func active() -> bool:
	return not ui.school.on() and not hidden and not ui.practice and ui.facts.chapter() == 1 and not _now.is_empty() and not left().is_empty() and not over()


## Together the rules say when the tutorial is over (state.guide_done): from then on the hills line is the one goal.
func over() -> bool:
	return Sim.together(ui.state) and bool(ui.state.get("guide_done", false))


## The step to do now, or {}.
func now() -> Dictionary:
	if ui.school.on():                    # a lesson runs: its step is the one to light up
		return ui.school.goal()
	return _now if active() else {}


## What to light up: {"nav","tab","pick"}. Nothing while you are already placing it, or can't pay for it yet.
func want() -> Dictionary:
	var g := now()
	return {} if g.is_empty() or short() > 0.0 or (g.has("pick") and ui.picked == g["pick"]) else g


func short() -> float:
	return maxf(0.0, float(now().get("cost", 0)) - float(ui.me().get("cash", 0.0)))


## [text, key action or ""]: exactly what to press or click now.
func how() -> Array:
	var g := now()
	if g.is_empty():
		return ["", ""]
	if g.has("venture"):
		return ["It names the next step for the hills. Follow it, one line at a time", ""] if ui._panels["venture"].visible else ["Open the Venture panel", "chapter"]
	var miss := short()
	if miss > 0.0:
		var name_: String = "land" if g.get("pick", "") == "claim" else String(g.get("name", "this")).to_lower()
		if g["id"] == "boss" and not g.has("goal"):
			return ["Save %s to wake the Repo Man. You have %s" % [Defs.fmt(g["cost"]), Defs.fmt(ui.me().get("cash", 0.0))], ""]
		var rate := float(ui.me().get("profit", 0.0))
		if rate < 15.0 and float(ui.state.get("t", 0.0)) < 240.0:
			return ["Your first harvest is growing. Stay near your fields: they get worked faster", ""]
		if rate < 15.0:
			return ["Need %s more for %s. Take a loan at the bank" % [Defs.fmt(ceilf(miss)), name_], "bank"]
		var secs := miss / rate * 60.0
		return ["Saving for %s: %s to go, about %s" % [name_, Defs.fmt(ceilf(miss)), "%d seconds" % (ceili(secs / 10.0) * 10) if secs < 90.0 else "%d minutes. Beaten creatures pay too, and so do contracts in the Market" % roundi(secs / 60.0)], ""]
	if g["id"] == "boss" and not g.has("goal"):
		if ui._panels["portal"].visible:
			return ["Choose the Bosses tab" if ui._panels["portal"].tab != "boss" else "Press Wake the Repo Man", ""]
		if ui.facts.at_portal():
			return ["Open the portal", "use"]
		return ["Walk to the portal in the middle of the Lowlands. The violet marker shows the way", ""]
	var nav: String = g["nav"]
	if nav == "":
		return [g["in"], ""]
	if g.has("pick") and ui.picked == g["pick"]:
		return [g["place"], "attack"]
	if not ui._panels[nav].visible:
		return ["Open %s" % nav.capitalize(), nav]
	if g.has("tab") and ui._panels[nav].tab != g["tab"]:
		return ["Choose the %s tab" % String(g["tab"]).capitalize(), ""]
	return [g["in"] if g.has("in") else "Choose %s" % g["name"], ""]


func hint(goal: String) -> String:
	return Guide.hint(goal)


## The guide is sending you to the portal, so the screen should point there.
func to_portal() -> bool:
	var g := now()
	return not g.is_empty() and g["id"] == "boss" and not g.has("goal") and not g.has("venture") and short() <= 0.0 and not ui.facts.at_portal()


## The guide has handed over to the venture: the screen points at the hills.
func to_hills() -> bool:
	return now().has("venture")


## The plot to mark on the map, or (-1, -1).
func plot() -> Vector2i:
	return now().get("plot", Vector2i(-1, -1)) if ui.picked == "claim" or now().get("pick", "") == "claim" else Vector2i(-1, -1)


func sent(what: String, args: Dictionary) -> void:
	ui.school.sent(what, args)
	_wait = 0


func event(e: Dictionary) -> void:
	if e.get("kind", "") in ["built", "wrecked"]:
		_wait = 0


## About five times a second. Working out the step looks at the whole of your land, so that happens once a second or after you do something.
func tick() -> void:
	_wait -= 1
	if _wait > 0 or hidden or ui.school.on() or ui.practice or ui.me().is_empty():
		return
	_wait = 5
	var k := Guide.look(ui.state, ui.rules.sim().world, ui.cid, ui.pid)
	if ui._panels["venture"].visible:
		seen_venture = true
	k["seen"] = seen_venture
	if ui._panels["gear"].visible and String(ui._panels["gear"].tab) == "kit":
		seen_class = true
	k["seen_class"] = seen_class
	var ids := Guide.steps(ui.state)
	_list(ids)
	for id in ids:
		if Guide.done(k, id):
			done[id] = true
		elif id != "skill":
			done.erase(id)                # a wrecked farm has to be built again
	_now = {}
	for g in left():
		_now = Guide.todo(k, g["id"])
		var also := Guide.meanwhile(k, _now) if not _now.is_empty() else {}
		if not also.is_empty():
			_now = also
		break
	done = Guide.lit(done, ids)           # the row of marks fills from the left only
