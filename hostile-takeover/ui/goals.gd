class_name UiGoals
extends RefCounted
## The first hour, one step at a time. Each step knows what to press next, and which button to light up for it.
## Steps tick themselves off from the state and stay ticked.

var ui: UiRoot
var done := {}
var hidden := false
var list: Array[Dictionary]


func _init(ui_: UiRoot) -> void:
	ui = ui_
	# nav: the menu it is in. tab and pick: where in the Build menu, and what to choose there. place: said while placing it
	list = [
		{"id": "drill", "text": "Dig up something to sell", "nav": "build", "tab": "mine", "pick": "drill", "name": "Drill", "place": "Click a pulsing deposit on your land"},
		{"id": "power", "text": "Give the drill power", "nav": "build", "tab": "power", "pick": "generator", "name": "Generator", "place": "Click any free ground on your land"},
		{"id": "sell", "text": "Sell what you dug", "nav": "market", "in": "Pick a good, then press Sell"},
		{"id": "land", "text": "Get more room", "nav": "build", "tab": "land", "pick": "claim", "name": "Buy land", "place": "Click a plot that touches yours"},
		{"id": "defend", "text": "Protect it all", "nav": "build", "tab": "defend", "pick": "tower", "name": "Defense tower", "place": "Put it close to your machines"},
		{"id": "plant", "text": "Make goods worth more", "nav": "build", "tab": "make", "pick": "", "name": "a plant that uses what you dig or grow", "place": "Click free ground on your land"},
		{"id": "weapon", "text": "Arm yourself", "nav": "gear", "in": "Pick the Steel sabre. It takes 10 steel"},
		{"id": "boss", "text": "Beat the Warden", "nav": "", "in": ""},
	]


func reset() -> void:
	done.clear()
	hidden = false


## Kept for the settings screen: the words are built when they are drawn, so new keys show at once.
func words() -> void:
	ui._dirty = true


func left() -> Array[Dictionary]:
	return list.filter(func(g: Dictionary) -> bool: return not done.has(g["id"]))


func active() -> bool:
	return not hidden and not ui.practice and not left().is_empty()


## The step to do now, or {}.
func now() -> Dictionary:
	if not active():
		return {}
	var g := left()[0]
	if g["id"] == "drill" and not ui.rules.has_ore():      # a drill is no use yet: first the plot next door that has ore
		return {"id": "drill", "text": "Your land has no ore yet", "nav": "build", "tab": "land", "pick": "claim", "name": "Buy land", "place": "Click a plot with ore that touches yours"}
	return g


## What to light up: {"nav","tab","pick"}. Nothing while you are already placing it.
func want() -> Dictionary:
	var g := now()
	return {} if g.is_empty() or (g.has("pick") and ui.picked == g["pick"] and g["pick"] != "") else g


## [text, key action or ""]: exactly what to press or click now.
func how() -> Array:
	var g := now()
	if g.is_empty():
		return ["", ""]
	if g["id"] == "boss":
		return ["Walk to the portal in the middle of the map and wake it. Guard with %s just before it hits" % UiSkin.key("guard"), "use"]
	var nav: String = g["nav"]
	if not ui._panels[nav].visible:
		return ["Open %s" % nav.capitalize(), nav]
	if not g.has("pick"):
		return [g["in"], ""]
	if ui.picked != "" and (g["pick"] == ui.picked or g["pick"] == ""):
		return [g["place"], "attack"]
	return ["Choose %s" % g["name"], ""]


func sent(what: String, _args: Dictionary) -> void:
	if what == "sell":
		done["sell"] = true


func event(e: Dictionary) -> void:
	if e.get("kind", "") == "boss" and e.get("what", "") == "dead":
		done["boss"] = true


func tick() -> void:
	var m := ui.me()
	var have := {}
	for b: Dictionary in ui.state["builds"].values():
		if int(b["cid"]) == ui.cid:
			have[b["kind"]] = true
	var plots := 0
	for c: String in ui.state["claims"]:
		if int(ui.state["claims"][c]) == ui.cid:
			plots += 1
	var sold := false
	for l: Array in ui.ledger:
		sold = sold or String(l[1]) == "Sales"
	var is_now := {
		"drill": have.has("drill"), "power": have.has("generator") or have.has("reactor"), "sell": sold, "land": plots >= 2,
		"plant": have.has("kitchen") or have.has("refinery") or have.has("factory"),
		"defend": have.has("tower") or have.has("barracks") or have.has("fence"), "weapon": String(m["weapon"]) != "pipe" or m["owned_gear"].size() > 2,
		"boss": int(m["relics"]) > 0 or int(m.get("bosses", 0)) > 0}
	for id: String in is_now:
		if is_now[id]:
			done[id] = true
