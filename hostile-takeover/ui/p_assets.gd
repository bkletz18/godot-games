class_name UiAssets
extends UiPanel
## Everything you own in one list: what level it is, whether it works, and upgrades, repairs of habits and switches without walking there.

const GROUPS := [["farm", "Farms", ["farm", "field"]], ["work", "Industry", ["drill", "refinery", "kitchen", "factory", "warehouse", "exchange"]], ["power", "Power", ["generator", "reactor"]], ["guard", "Defense", ["tower", "fence", "barracks", "shield", "armory", "camp", "mortar", "warp_pad"]]]
const MOST := {"fence": true}         # one line for all of them, however many there are

var _open := {}                        # kind -> the list of single buildings is folded out
var _choose := ""                      # whose recipes are folded out: a bid, or a kind for all of them


func opened() -> void:
	tab = "all" if tab == "" else tab


func mine() -> Dictionary:             # kind -> [bid], headquarters left out
	var out := {}
	for bid: int in ui.state["builds"]:
		var b: Dictionary = ui.state["builds"][bid]
		if int(b["cid"]) == ui.cid and b["kind"] != "hq":
			(out.get_or_add(b["kind"], []) as Array).append(bid)
	return out


## Why it needs you, "" when all is well
func trouble(b: Dictionary) -> String:
	if not b.get("on", true):
		return "Switched off"
	if float(b["hp"]) < ui.rules.max_hp(b) * 0.5:
		return "Badly damaged"
	return String(b.get("short", ""))


func sig() -> String:
	var parts := PackedStringArray([tab, str(_open), _choose])
	var own := mine()
	if _choose != "":                     # the list that is folded out greys what storage can't feed
		for bid: int in ui.state["builds"]:
			if str(bid) == _choose or String(ui.state["builds"][bid]["kind"]) == _choose:
				for g: String in goods_at(String(ui.state["builds"][bid]["kind"])):
					parts.append(missing(ui, g))
				break
	for kind: String in own:
		for bid: int in own[kind]:
			var b: Dictionary = ui.state["builds"][bid]
			parts.append("%d%d%s%s%s" % [bid, b["level"], b["on"], b["make"], b["next"]] + (trouble(b) if tab == "help" else ""))
	return "|".join(parts)


func build() -> void:
	head("assets", "Your buildings")
	var own := mine()
	var bad := 0
	for kind: String in own:
		bad += own[kind].filter(func(id: int) -> bool: return trouble(ui.state["builds"][id]) != "").size()
	tabs([["all", "All"], ["farm", "Farms"], ["work", "Industry"], ["power", "Power"], ["guard", "Defense"], ["help", "Trouble"]])
	if own.is_empty():
		empty("build", "Nothing built yet. Press %s to build your first farm." % UiSkin.cap("build"))
		return
	if tab == "help":
		_troubles(own)
		return
	for g: Array in GROUPS:
		if tab not in ["all", g[0]]:
			continue
		var kinds: Array = g[2].filter(func(k: String) -> bool: return own.has(k))
		if kinds.is_empty():
			if tab != "all":
				empty("build", "You have none of these yet.")
			continue
		body.add_child(UiSkin.head(g[1]))
		for kind: String in kinds:
			if kind == "field":
				_fields(own[kind])
			else:
				_kind(kind, own[kind])


func _b(bid: int) -> Dictionary:
	return ui.state["builds"].get(bid, {})


## One card for a kind: how many, how they do, the next upgrade for all of them, and the single ones folded away.
func _kind(kind: String, ids: Array) -> void:
	var name_ := String(Defs.BUILDS[kind]["title"])
	var state_ := UiSkin.grow("", UiSkin.DIM)
	live(func() -> void:
		var bad := ids.filter(func(id: int) -> bool: return not _b(id).is_empty() and trouble(_b(id)) != "").size()
		state_.text = "All working" if bad == 0 else ("%d of %d need you" % [bad, ids.size()] if ids.size() > 1 else trouble(_b(ids[0])))
		state_.add_theme_color_override("font_color", UiSkin.BONE if bad == 0 else UiSkin.AMBER))
	var words_ := UiSkin.col([UiSkin.grow("%s%s" % [name_, " x%d" % ids.size() if ids.size() > 1 else ""], UiSkin.TEXT, 16, true), state_], 0)
	words_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var kids: Array = [UiSkin.icon(UiBuild.pic(kind), 44), words_]
	var ups := ids.filter(func(id: int) -> bool: return float(ui.rules.upgrade(_b(id))["cost"]) > 0.0)
	ups.sort_custom(func(a: int, c: int) -> bool: return ui.rules.upgrade(_b(a))["cost"] < ui.rules.upgrade(_b(c))["cost"])
	if ups.is_empty():
		if kind not in Sim.NO_UPGRADE:
			kids.append(UiSkin.lab("Top level", UiSkin.BONE, 14, true))
	elif ids.size() == 1:
		kids.append(_up(ups[0]))
	else:
		var sum := 0.0
		for id: int in ups:
			sum += float(ui.rules.upgrade(_b(id))["cost"])
		var all := UiW.Btn.new("", func() -> void:
			for id: int in ups:
				ui.cmd("upgrade", {"bid": id}), "go")
		var takes: Dictionary = ui.rules.upgrade(_b(ups[0])).get("needs", {})
		live(func() -> void: all.put("Upgrade all  %s" % Defs.fmt(sum), first([short_goods(takes), short_of(sum)])))
		kids.append(all)
	var rows: Array = [UiSkin.row(kids, 10)]
	if ids.size() > 1 and not goods_at(kind).is_empty():
		var same := String(_b(ids[0])["make"])
		for id: int in ids:
			if String(_b(id)["make"]) != same:
				same = ""
		rows.append(UiSkin.row([UiSkin.grow("All %d make" % ids.size(), UiSkin.DIM), _makes(kind, same if same != "" else "?", kind)], 8))
		if _choose == kind:
			rows.append(recipes(ui, kind, ids, func() -> void: _pick("")))
	if ids.size() == 1:
		rows.append(_one(ids[0], false))
	elif not MOST.has(kind):
		var shown: bool = _open.get(kind, false)
		rows.append(UiW.Btn.new("Hide each one" if shown else "Show each one", func() -> void:
			_open[kind] = not _open.get(kind, false)
			_redo_soon()).wide())
		if shown:
			for id: int in ids:
				rows.append(_one(id, true))
	body.add_child(UiSkin.card(rows, 6))


func _up(bid: int) -> Control:
	var up := ui.rules.upgrade(_b(bid))
	var b := UiW.Btn.new("", func() -> void: ui.cmd("upgrade", {"bid": bid}), "go")
	b.tooltip_text = String(up["text"])
	live(func() -> void: b.put("Upgrade  %s" % Defs.fmt(up["cost"]), first([short_goods(up.get("needs", {})), short_of(up["cost"])])))
	return b


## Level, health, what it makes, on or off, and a button that opens the building itself.
func _one(bid: int, full: bool) -> Control:
	var b := _b(bid)
	var hp := UiW.Meter.new(8)
	hp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp.custom_minimum_size.x = 60
	hp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	live(func() -> void:
		var v := float(_b(bid)["hp"]) / ui.rules.max_hp(_b(bid)) if not _b(bid).is_empty() else 0.0
		hp.put(v, UiSkin.BONE if v > 0.5 else (UiSkin.AMBER if v > 0.25 else UiSkin.RED)))
	var kids: Array = [UiSkin.num("Level %d" % (int(b["level"]) + 1), 56, UiSkin.TEXT, true) if b["kind"] not in Sim.NO_UPGRADE else UiSkin.lab("Health", UiSkin.DIM), hp]
	var plant := not goods_at(String(b["kind"])).is_empty()
	if plant:
		kids.append(_makes(String(b["kind"]), String(b["make"]), str(bid)))
	elif String(b["make"]) != "":
		kids.append(UiSkin.icon("icon_" + String(b["make"]), 22))
	if b["kind"] not in ["farm", "fence", "warehouse"]:
		kids.append(UiW.Switch.new(b["on"], func(_yes: bool) -> void: ui.cmd("toggle", {"bid": bid})))
	if full and float(ui.rules.upgrade(b)["cost"]) > 0.0:
		kids.append(_up(bid))
	kids.append(UiW.Btn.new("Open", func() -> void: ui.set_target(bid)))
	if plant and _choose == str(bid):
		return UiSkin.col([UiSkin.row(kids, 8), recipes(ui, String(b["kind"]), [bid], func() -> void: _pick(""))], 6)
	return UiSkin.row(kids, 8)


func _pick(key: String) -> void:
	_choose = "" if key == _choose else key
	_redo_soon()


## The button that says what a plant makes. One click folds its choices out, the second one picks.
func _makes(kind: String, good: String, key: String) -> Control:
	var name_ := "Mixed" if good == "?" else ("Nothing" if good == "" else UiSkin.good(good))
	var b := UiW.Btn.new("%s  %s" % [name_, "-" if _choose == key else "+"], func() -> void: _pick(key), "on" if _choose == key else "")
	b.tooltip_text = "Change what %s" % ("they make" if key == kind else "it makes")
	b.set_meta("makes", key)
	if good not in ["", "?"]:
		return UiSkin.row([UiSkin.icon("icon_" + good, 22), b], 4)
	return b


## What a kind of plant can make, as the rules have it today: sold goods first, then what the siege and the kit take.
static func goods_at(kind: String) -> Array:
	var out := []
	for g: String in Defs.RECIPES:
		if Defs.RECIPES[g].get("at", "") == kind:
			out.append(g)
	var rank := func(g: String) -> int: return {"siege": 1, "kit": 2}.get(String(Defs.GOODS.get(g, {}).get("kind", "")), 0)
	out.sort_custom(func(a: String, c: String) -> bool: return rank.call(a) < rank.call(c) or rank.call(a) == rank.call(c) and Defs.RECIPES.keys().find(a) < Defs.RECIPES.keys().find(c))
	return out


## What a plant can make, in the groups the list shows: [[title, [goods]]]. Sell: goods for the market. Siege: shells and rations.
## Class: the items you carry. A group with nothing in it is left out.
const GROUP_NAMES := ["Sell", "Siege", "Class"]


static func groups_at(kind: String) -> Array:
	var by := [[], [], []]
	for g: String in goods_at(kind):
		by[{"siege": 1, "kit": 2}.get(String(Defs.GOODS.get(g, {}).get("kind", "")), 0)].append(g)
	var out := []
	for i in 3:
		if not by[i].is_empty():
			out.append([GROUP_NAMES[i], by[i]])
	return out


## What storage is short of for one batch of this good: "Needs 2 more parts", or "" when it can be made right now.
static func missing(ui_: UiRoot, good: String) -> String:
	var stock: Dictionary = ui_.me().get("stock", {})
	var short: Array[String] = []
	for g: String in Defs.RECIPES.get(good, {}).get("in", {}):
		var miss := int(Defs.RECIPES[good]["in"][g]) - int(stock.get(g, 0))
		if miss > 0:
			short.append("%d more %s" % [miss, UiSkin.good(g).to_lower()])
	return "" if short.is_empty() else "Needs " + " and ".join(short)


## The line under a good's name: what goes in, and for a class item whose it is.
static func recipe_line(good: String) -> String:
	var r: Dictionary = Defs.RECIPES[good]
	var low := "from " + UiSkin.goods_list(r["in"]) + (", makes %d" % int(r["n"]) if int(r["n"]) != 1 else "")
	var id := good.trim_prefix("k_")
	if String(Defs.GOODS.get(good, {}).get("kind", "")) == "kit" and Gear.KIT.has(id):
		return "%s, %s" % [String(Gear.FAMILIES[Gear.KIT[id]["family"]]["title"]), low]
	return low.left(1).to_upper() + low.substr(1)


## A small heading over a group of the list.
static func group_head(title: String) -> Control:
	var l := UiSkin.lab(title, UiSkin.DIM, 12, true)
	l.set_meta("group", title)
	return l


## One choice for each good these plants can make, in the groups Sell, Siege and Class. What storage can't feed right now is grey
## and says what is missing (it can still be picked: the plant waits). A click sets all of them and calls done. Also used on the map.
static func recipes(ui_: UiRoot, kind: String, ids: Array, done: Callable) -> Control:
	var all := UiSkin.col([], 4)
	var now := ""
	for id: int in ids:
		var m := String(ui_.state["builds"].get(id, {}).get("make", ""))
		now = m if now in ["", m] else "?"
	var groups := groups_at(kind)
	for gr: Array in groups:
		if groups.size() > 1:
			all.add_child(group_head(gr[0]))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 4)
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for g: String in gr[1]:
			var r: Dictionary = Defs.RECIPES[g]
			var miss := missing(ui_, g)
			var name_ := UiSkin.grow(UiSkin.good(g), UiSkin.TEXT if miss == "" else UiSkin.DEAD, 14, true)
			name_.clip_text = true
			var sub := UiSkin.para(recipe_line(g) if miss == "" else miss, UiSkin.DIM if miss == "" else UiSkin.AMBER.darkened(0.15), 12)
			var v := UiSkin.col([name_, sub], 0)
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var pic := UiSkin.icon("icon_" + g, 26)
			pic.modulate = Color.WHITE if miss == "" else Color(0.5, 0.52, 0.58)
			var l := UiW.Line.new([pic, v], func() -> void:
				for id: int in ids:
					ui_.cmd("make", {"bid": id, "good": g})
				done.call(), 7, 3)
			l.on = g == now
			l.set_meta("good", g)
			l.set_meta("missing", miss)
			l.tooltip_text = "%s: %s make %d in %d s%s" % [UiSkin.good(g), UiSkin.goods_list(r["in"]), int(r["n"]), roundi(float(r["time"])), "" if miss == "" else ". %s. It waits until that is in storage" % miss]
			grid.add_child(l)
		if grid.get_child_count() % 2 == 1:
			grid.add_child(UiSkin.grow(""))
		all.add_child(grid)
	return all


## Fields by crop, and one press to replant a whole crop.
func _fields(ids: Array) -> void:
	var by := {}
	for id: int in ids:
		var b := _b(id)
		(by.get_or_add(String(b["next"] if b["next"] != "" else b["make"]), []) as Array).append(id)
	for crop: String in by:
		var some: Array = by[crop]
		var how := UiSkin.lab("", UiSkin.DIM)
		live(func() -> void:
			var bad := some.filter(func(id: int) -> bool: return not _b(id).is_empty() and trouble(_b(id)) != "")
			how.text = "Growing" if bad.is_empty() else trouble(_b(bad[0])) + (" (%d)" % bad.size() if some.size() > 1 else "")
			how.add_theme_color_override("font_color", UiSkin.BONE if bad.is_empty() else UiSkin.AMBER))
		var rows: Array = [UiSkin.row([UiSkin.icon("icon_" + crop, 34), UiSkin.grow("%s x%d" % [UiSkin.good(crop), some.size()], UiSkin.TEXT, 16, true), how], 10)]
		var to := UiSkin.row([UiSkin.lab("Replant with", UiSkin.DIM)], 6)
		for g: String in Defs.CROPS:
			if g != crop:
				to.add_child(UiW.Btn.new(UiSkin.good(g), func() -> void:
					for id: int in some:
						ui.cmd("make", {"bid": id, "good": g})).wide())
		rows.append(to)
		body.add_child(UiSkin.card(rows, 6))


func _troubles(own: Dictionary) -> void:
	var any := false
	for kind: String in own:
		for bid: int in own[kind]:
			var why := trouble(_b(bid))
			if why == "":
				continue
			any = true
			var kids: Array = [UiSkin.icon(UiBuild.pic(kind), 36), UiTarget._pair(String(Defs.BUILDS[kind]["title"]), why)]
			if not _b(bid).get("on", true):
				kids.append(UiW.Btn.new("Switch on", func() -> void: ui.cmd("toggle", {"bid": bid}), "go"))
			kids.append(UiW.Btn.new("Open", func() -> void: ui.set_target(bid)))
			body.add_child(UiW.Line.new(kids, Callable(), 10, 4))
	if not any:
		empty("ok", "Everything is working.")
