class_name UiBuild
extends UiPanel
## Build: pick a group, pick a building, click the ground. The bottom always explains the one you point at.

const GROUPS := [
	["farm", "Farm", "", ["farm"]],
	["mine", "Mine", "Drills dig up ore. Sell it, or make steel and fuel from it.", ["drill"]],
	["make", "Make", "Plants turn cheap goods into expensive ones.", ["kitchen", "refinery", "factory"]],
	["defend", "Defend", "Creatures come for what you build, harder the deeper into their land it stands.", ["tower", "fence", "barracks", "armory", "shield"]],
	["power", "Power", "Power and storage. Short on power, everything slows down.", ["generator", "warehouse", "reactor", "exchange"]],
	["siege", "Siege", "A mortar opens the ore depot. Take the depot, then set a camp near the lair. Trucks keep both fed.", ["camp", "mortar", "warp_pad"]],
	["land", "Land", "You can only build on land you own.", ["claim"]]]
## Where each one goes. Also shown while you place it.
const WHERE := {
	"farm": "Put it beside fertile soil. Its fields go within 3 squares of it.",
	"field": "Fertile soil only, within 3 squares of your farm or another field.",
	"drill": "Ore lies under the pulsing ground. Cover as much of it as you can: a full drill digs fastest.",
	"generator": "Any free ground on your land. Keep it behind your towers.",
	"kitchen": "Any free ground on your land. It needs wheat or tomatoes in storage.",
	"refinery": "Any free ground on your land. It needs iron ore and coal, or oil and emberroot.",
	"factory": "Any free ground on your land. It needs steel and fuel, coal or crystal.",
	"tower": "Close to what it should protect. It shoots 14 m in every direction.",
	"barracks": "Near the edge attacks come from. The guards patrol around it.",
	"warehouse": "Any free ground on your land.",
	"fence": "Hold the button and drag to draw a line. Every 4 pieces use 1 power.",
	"armory": "Any free ground on your land. You only need one.",
	"shield": "In the middle of your buildings. It covers 14 m around it.",
	"reactor": "Any free ground on your land. It burns crystal from your storage.",
	"exchange": "Any free ground on your land. One per company.",
	"camp": "Inside the ring. One at a time.",
	"mortar": "Inside the ring: near the ore depot, or beside your siege camp.",
	"warp_pad": "Inside the ring round your siege camp. It works 20 seconds after you built it.",
	"claim": "Click a plot that touches your land. One in the hills may stand alone: your outpost."}

## One line in place of the rules' own text, where that gives distances: the rings on the ground show them while you place it.
const ABOUT := {
	"camp": "Your base at the front, near the lair. Take the ore depot first",
	"mortar": "Before the camp it fires where you ping, with shells from storage. Beside the camp it fires by itself",
	"warp_pad": "Travel home and back. Not in a fight, and going home recharges. Enemies can destroy it"}

var look := "drill"      # the building the bottom part explains
var _tiles := {}


static func pic(id: String) -> String:
	return {"field": "crop_wheat_2", "claim": "ground_soil"}.get(id, "build_" + id)


static func where(ui_: UiRoot, id: String) -> String:
	if id == "drill" and not ui_.rules.has_ore():
		return "Your land has no ore. The yellow plots do: buy one of those first."
	return WHERE.get(id, "Any free ground on your land.")


static func called(id: String) -> String:
	return "Buy land" if id == "claim" else String(Defs.BUILDS[id]["title"])


func _init(ui_: UiRoot, width: float) -> void:
	super(ui_, width)
	foot_first = false


func opened() -> void:
	var g := ui.goals.want()
	if tab == "" or g.has("tab"):
		tab = g.get("tab", "mine")
		look = _group()[3][0]
	if _group()[0] != tab:                # a tab these rules don't have
		tab = "mine"
		look = "drill"


## The groups these rules have something in: the siege tab only together, and only with what Defs already knows.
func _groups() -> Array:
	var out := []
	for g: Array in GROUPS:
		if g[0] != "siege":
			out.append(g)
			continue
		var ids: Array = g[3].filter(func(id: String) -> bool: return Defs.BUILDS.has(id))
		if ui.together() and not ids.is_empty():
			out.append([g[0], g[1], g[2], ids])
	return out


func _group() -> Array:
	for g: Array in _groups():
		if g[0] == tab:
			return g
	return GROUPS[1]


func sig() -> String:
	var m := ui.me()
	return "%s|%s|%s|%d|%s|%s|%s" % [tab, ui.picked, ui.crop, m["machine"], m["robots"], ui.goals.want().get("pick", ""), ui.rules.has_ore()] + str(ui.rules.has_farm()) + str(ui.facts.chapter()) + (str(ui.rules.outpost()) if tab == "land" else "")


func build() -> void:
	head("build", "Build")
	if _group()[0] != tab:                # a tab these rules don't have
		tab = "mine"
	var list: Array = []
	for g: Array in _groups():
		list.append([g[0], g[1]])
	tabs(list)
	var g := _group()
	if ui.picked != "":
		look = ui.picked
	elif not g[3].has(look):
		look = g[3][0]
	if g[2] != "":
		body.add_child(UiSkin.para(g[2]))
	if g[0] == "farm" and ui.rules.has_farm():
		_seeds()                          # the farm stands, so seeds are what you came for
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tiles.clear()
	for id: String in g[3]:
		if ui.together() and int(Defs.BUILD_CHAPTER.get(id, 1)) > 2:
			continue                      # the grand buildings are never open in a shared company (SimStory.build_open)
		var t := UiW.Tile.new(pic(id), called(id), "", func() -> void: _pick(id))
		t.on = ui.picked == id
		t.hint = ui.goals.want().get("pick", "") == id
		t.over.connect(func(yes: bool) -> void: look = id if yes else (ui.picked if ui.picked != "" else id); _refresh())
		live(func() -> void:
			var c := _price(id)
			var shut := ui.facts.locked(id)
			if shut > 0:
				t.lock = true
				t.put("Chapter %d" % shut, UiSkin.AMBER, true)
				return
			t.put("Pick a plot" if id == "claim" else Defs.fmt(c), UiSkin.RED if short_of(c) != "" else UiSkin.TEXT))
		_tiles[id] = t
		grid.add_child(t)
	if tab == "mine":
		body.add_child(UiSkin.row([grid, _ore_note()], 12))
	elif tab == "land":
		body.add_child(UiSkin.row([grid, _my_plots()], 12))
	else:
		while grid.get_child_count() < 3:
			grid.add_child(UiSkin.grow(""))
		body.add_child(grid)
	match String(g[0]):
		"farm": _farm()
		"mine": _mine()
		"land": _land()
	_explain()


func _refresh() -> void:
	for f in _live:
		f.call()


func _price(id: String) -> float:
	return 0.0 if id == "claim" else float(ui.rules.cost(id))


func _pick(id: String) -> void:
	var no := first([ui.facts.lock_text(id), short_of(_price(id))])
	look = id
	if no != "" and ui.picked != id:
		ui.show_reply(no)
	else:
		ui.pick_build(id)


## The bottom part: what it is, what it needs, what you get, and the button.
func _explain() -> void:
	var name_ := UiSkin.lab("", UiSkin.TEXT, 17, true)
	var about := UiSkin.para("", UiSkin.TEXT)
	var need := UiSkin.para("")
	var gets := UiSkin.para("")
	live(func() -> void:
		name_.text = called(look)
		about.text = "More room, more ore and more soil. Each plot costs more than the last." if look == "claim" else _about(look) + "."
		need.text = _needs(look)
		gets.text = _gets(look))
	var line := func(icon: String, l: Label, c: Color) -> Control:
		var g := UiW.Glyph.new(icon, 16, c)
		var r := UiSkin.row([g, l], 8)
		l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		g.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		return r
	about.custom_minimum_size.y = 40 if _group()[3].size() > 1 else 20      # so nothing jumps as you point at different ones
	foot.add_child(UiSkin.card([name_, about, line.call("power", need, UiSkin.AMBER), line.call("market", gets, UiSkin.BONE),
		act("Stop placing" if ui.picked != "" and ui.picked == look else "Place it", func() -> void: _pick(look),
			func() -> float: return -1.0 if look == "claim" else _price(look), func() -> String: return first([ui.facts.lock_text(look), short_of(_price(look))]), "" if ui.picked == look else "go")], 6))


func _needs(id: String) -> String:
	if id == "claim":
		return "Has to touch your land, but for one outpost"
	if id == "fence":
		return "Every 4 pieces use 1 power"
	var pw := int(Defs.BUILDS[id]["power"])
	var spare := int(ui.me()["pow_made"]) - int(ui.me()["pow_used"])
	if pw > 0:
		return "Makes %d power" % pw + (", burns crystal" if id == "reactor" else "")
	if pw == 0:
		return "Needs no power"
	return "Uses %d power. You have %s" % [-pw, "%d to spare" % spare if spare > 0 else "none to spare"]


func _about(id: String) -> String:
	if id == "camp" and not "depot" in ui.venture.steps():      # 5.12: a game from before the ore depot keeps the old rule
		return "Your base at the front. It goes inside the ring round the lair"
	return String(ABOUT.get(id, Defs.BUILDS[id]["about"]))


func _gets(id: String) -> String:
	match id:
		"farm": return "Nothing by itself. Add fields to it"
		"field":
			var y: Dictionary = UiRules.num("sim", "YIELD", {"wheat": 4})
			return "%d wheat a harvest, worth %s" % [y.get("wheat", 4), Defs.fmt(float(y.get("wheat", 4)) * float(ui.state["market"]["wheat"]["price"]))]
		"drill":
			var land := ui.rules.my_land()
			var best := ""
			for g: String in Defs.DEPOSITS:
				if land.has(g) and (best == "" or ui.rules.dig_minute(g) > ui.rules.dig_minute(best)):
					best = g
			return "No free deposit on your land. Buy a plot with one" if best == "" else "About %s a minute on %s" % [Defs.fmt(ui.rules.dig_minute(best)), UiSkin.good(best).to_lower()]
		"kitchen", "refinery", "factory":
			var top := ""
			for g: String in Defs.RECIPES:
				if Defs.RECIPES[g]["at"] == id and Defs.trades(g) and (top == "" or ui.rules.per_minute(g) > ui.rules.per_minute(top)):
					top = g
			if top == "":
				return "Nothing it makes is for sale"
			var v := ui.rules.per_minute(top)
			return "%s pays best today: about %s a minute" % [UiSkin.good(top), Defs.fmt(v)] if v > 0.0 else "Nothing it makes pays today"
		"tower": return "Protects what stands near it"
		"fence": return "Shocks and slows what touches it"
		"barracks": return "Two guards. New ones cost $40 each"
		"warehouse": return "Room for 200 more of every good"
		"generator", "reactor": return "Keeps everything else running" if ui.together() else "%s the land" % ["Angers" if float(Defs.BUILDS[id]["anger"]) < 1.0 else "Badly angers"]
		"armory": return "Better weapons, tougher guards"
		"shield": return "Half damage to everything near it"
		"exchange": return "12% more for everything you sell"
		"camp": return "Holds shells, rations and ammo. You get up there, and change items"
		"mortar": return "A shell every 4 s: where you ping at the ore depot, later at the Warden and his packs"
		"warp_pad": return "The only quick way between the front and headquarters"
		"claim":
			var p := ui.rules.plot_prices()
			return "Nothing next to your land is free" if p.is_empty() else ("%s now" % Defs.fmt(p[0]) if p[0] == p[1] else "%s to %s right now" % [Defs.fmt(p[0]), Defs.fmt(p[1])])
	return ""


## Beside the drill: is there anything to dig, and what to do if not.
func _ore_note() -> Control:
	var v := UiSkin.col([], 8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if ui.rules.has_ore():
		v.add_child(note("ok", "There is ore on your land. Pick the drill, then click the pulsing ground.", UiSkin.BONE))
	else:
		v.add_child(note("warn", "No ore on your land. Buy a plot next to yours that has some.", UiSkin.AMBER))
		v.add_child(UiW.Btn.new("Buy land", func() -> void:
			tab = "land"
			look = "claim"
			ui.stop_building()
			ui.pick_build("claim")
			_redo_soon(), "warn").big(0, 38, 14))
	return v


func _mine() -> void:
	body.add_child(UiSkin.head("Deposits"))
	for g: String in Defs.DEPOSITS:
		var st := UiSkin.lab("", UiSkin.DIM)
		live(func() -> void:
			var has := ui.rules.my_land().has(g)
			st.text = "On your land" if has else "None free on your land"
			st.add_theme_color_override("font_color", UiSkin.BONE if has else UiSkin.DEAD))
		var pr := UiSkin.num("", 84, UiSkin.TEXT, true)
		live(func() -> void: pr.text = "%s each" % UiSkin.price(ui.state["market"][g]["price"]).trim_suffix(".0"))
		body.add_child(UiW.Line.new([UiSkin.icon("icon_" + g, 26), UiSkin.grow(UiSkin.good(g), UiSkin.TEXT, 14, true), st, pr], Callable(), 8, 1))
		body.get_child(-1).custom_minimum_size.y = 30


## Beside the plot to buy: how many you have, and where to look for the next.
func _my_plots() -> Control:
	var n := UiSkin.lab("", UiSkin.TEXT, 15, true)
	live(func() -> void:
		var have: int = ui.rules.my_land()["plots"]
		n.text = "You own %d plot%s" % [have, "" if have == 1 else "s"])
	var v := UiSkin.col([n, UiSkin.para("The map shows what a plot holds, once you have been near it."),
		UiW.Btn.new("Open the map  (%s)" % UiSkin.key("map"), func() -> void: ui.open_map()).big(0, 38, 14)], 6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v


func _land() -> void:
	_outpost()
	body.add_child(note("info", "To knock a building down or upgrade it, click it."))


## The one plot that may stand alone: what it is for, when you may have it and what it costs.
func _outpost() -> void:
	var o := ui.rules.outpost()
	if o.is_empty():
		return
	body.add_child(UiSkin.head("Outpost"))
	if o["at"] is Vector2i:
		body.add_child(note("ok", "Your outpost stands. Plots that touch it are yours to buy at the usual price. A warehouse there takes in what you dig, and trucks can use it.", UiSkin.BONE))
		body.add_child(UiW.Btn.new("Mark it on the map", func() -> void:
			ui.set_mark((Vector2(o["at"]) + Vector2(0.5, 0.5)) * Defs.CLAIM * Defs.CELL, "Your outpost")
			ui.open_map()).big(0, 38, 14))
		return
	body.add_child(UiSkin.para("One plot in the hills that touches none of your land. From there you buy the plots around it as usual. Build a warehouse on it, so goods don't have to travel home."))
	var gate := UiSkin.lab("", UiSkin.TEXT, 14, true)
	gate.text = "%d of %d" % [mini(o["have"], o["need"]), o["need"]]
	gate.add_theme_color_override("font_color", UiSkin.BONE if o["have"] >= o["need"] else UiSkin.AMBER)
	body.add_child(UiSkin.row([UiSkin.grow("Plots you need first", UiSkin.DIM), gate]))
	body.add_child(UiSkin.row([UiSkin.grow("Price", UiSkin.DIM), UiSkin.lab("From %s" % Defs.fmt(o["from"]) if o["from"] > 0 else "%.1f times the usual price" % o["times"], UiSkin.TEXT, 14, true)]))
	if o["have"] >= o["need"]:
		body.add_child(note("land", "You may claim one now. Walk there, choose Buy land and click the plot.", UiSkin.BONE))
	body.add_child(note("nest", "Plots beside a creature nest are not for sale until the nest is gone.", UiSkin.RED))


func _farm() -> void:
	if not ui.rules.has_farm():
		_seeds()
	_machines()


func _seeds() -> void:
	body.add_child(UiSkin.head("Plant a crop, %s a field" % Defs.fmt(_price("field"))))
	body.add_child(UiSkin.para("Pick a seed, then click or drag over brown soil. Over an old field, it changes the crop."))
	var r := UiSkin.row([], 8)
	for g: String in Defs.CROPS:
		var t := UiW.Tile.new("crop_%s_2" % g, UiSkin.good(g), "", func() -> void: _sow(g), Vector2(100, 112))
		t.on = ui.crop == g
		t.hint = g == "wheat" and ui.goals.want().get("pick", "") == "field"
		t.over.connect(func(yes: bool) -> void: look = "field" if yes or ui.crop != "" else "farm"; _refresh())
		t.tooltip_text = "%d a harvest, %d seconds to grow" % [_yield(g), roundi(Defs.CROPS[g])]
		live(func() -> void: t.put("%s a minute" % Defs.fmt(_yield(g) * float(ui.state["market"][g]["price"]) * 60.0 / Defs.CROPS[g]), UiSkin.BONE))
		r.add_child(t)
	body.add_child(r)


func _machines() -> void:
	var m := ui.me()
	var lv := int(m["machine"])
	var now: Dictionary = Defs.MACHINES[lv]
	body.add_child(UiSkin.head("Farm work"))
	if lv + 1 < Defs.MACHINES.size():
		var next: Dictionary = Defs.MACHINES[lv + 1]
		_buy(next["title"], "Work fields %.1f times as fast" % (float(next["speed"]) / float(now["speed"])), int(next["cost"]), "machine")
	if m["robots"]:
		body.add_child(note("ok", "Robots work every field for you", UiSkin.BONE))
	else:
		_buy("Robots", "They work every field, so you don't have to", Defs.ROBOTS_COST, "robots")


func _yield(g: String) -> int:
	return int(UiRules.num("sim", "YIELD", {}).get(g, 4))


func _sow(g: String) -> void:
	if ui.crop == g:
		ui.pick_crop(g)
		return
	if not ui.rules.has_farm():
		ui.show_reply("Build a farm first. Fields go near it")
		return
	look = "field"
	ui.pick_crop(g)


func _buy(name_: String, about: String, cost: int, what: String) -> void:
	var b := UiW.Btn.new(Defs.fmt(cost), func() -> void: ui.cmd(what), "go")
	b.custom_minimum_size.x = 84
	live(func() -> void: b.put(Defs.fmt(cost), short_of(cost)))
	body.add_child(UiW.Line.new([words(name_, about), b], Callable(), 8, 4))
