class_name UiAssets
extends UiPanel
## Everything you own in one list: what level it is, whether it works, and upgrades, repairs of habits and switches without walking there.

const GROUPS := [["farm", "Farms", ["farm", "field"]], ["work", "Industry", ["drill", "refinery", "kitchen", "factory", "warehouse", "exchange"]], ["power", "Power", ["generator", "reactor"]], ["guard", "Defense", ["tower", "fence", "barracks", "shield", "armory", "camp", "mortar"]]]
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
		state_.add_theme_color_override("font_color", UiSkin.TEAL if bad == 0 else UiSkin.AMBER))
	var words_ := UiSkin.col([UiSkin.grow("%s%s" % [name_, " x%d" % ids.size() if ids.size() > 1 else ""], UiSkin.TEXT, 16, true), state_], 0)
	words_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var kids: Array = [UiSkin.icon(UiBuild.pic(kind), 44), words_]
	var ups := ids.filter(func(id: int) -> bool: return float(ui.rules.upgrade(_b(id))["cost"]) > 0.0)
	ups.sort_custom(func(a: int, c: int) -> bool: return ui.rules.upgrade(_b(a))["cost"] < ui.rules.upgrade(_b(c))["cost"])
	if ups.is_empty():
		if kind not in Sim.NO_UPGRADE:
			kids.append(UiSkin.lab("Top level", UiSkin.TEAL, 14, true))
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
		hp.put(v, UiSkin.TEAL if v > 0.5 else (UiSkin.AMBER if v > 0.25 else UiSkin.RED)))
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


## One choice for each good these plants can make. A click sets all of them and calls done. Also used on the map.
static func recipes(ui_: UiRoot, kind: String, ids: Array, done: Callable) -> Control:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var now := ""
	for id: int in ids:
		var m := String(ui_.state["builds"].get(id, {}).get("make", ""))
		now = m if now in ["", m] else "?"
	for g: String in goods_at(kind):
		var r: Dictionary = Defs.RECIPES[g]
		var sort := String(Defs.GOODS.get(g, {}).get("kind", ""))
		var tag := {"siege": "Siege", "kit": "Kit"}.get(sort, "") as String
		if sort == "kit" and Gear.KIT.has(g.trim_prefix("k_")):
			tag = "%s kit" % String(Gear.KIT[g.trim_prefix("k_")]["family"]).capitalize()
		var low := UiSkin.goods_list(r["in"]) + (" for %d" % int(r["n"]) if int(r["n"]) != 1 else "")
		var name_ := UiSkin.grow(UiSkin.good(g), UiSkin.TEXT, 14, true)
		name_.clip_text = true
		var sub := UiSkin.grow(low if tag == "" else "%s. %s" % [tag, low], UiSkin.AMBER if tag != "" else UiSkin.DIM, 12)
		sub.clip_text = true
		var v := UiSkin.col([name_, sub], 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var l := UiW.Line.new([UiSkin.icon("icon_" + g, 26), v], func() -> void:
			for id: int in ids:
				ui_.cmd("make", {"bid": id, "good": g})
			done.call(), 7, 3)
		l.on = g == now
		l.set_meta("good", g)
		l.tooltip_text = "%s: %s make %d in %d s" % [UiSkin.good(g), UiSkin.goods_list(r["in"]), int(r["n"]), roundi(float(r["time"]))]
		grid.add_child(l)
	return grid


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
			how.add_theme_color_override("font_color", UiSkin.TEAL if bad.is_empty() else UiSkin.AMBER))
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
