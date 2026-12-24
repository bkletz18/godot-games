class_name UiTarget
extends UiPanel
## The building you clicked: is it working, what does it make, and what can you do with it.

var _sure := false


func _init(ui_: UiRoot, width: float) -> void:
	super(ui_, width)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL


func _squeeze() -> void:
	pass


func b() -> Dictionary:
	return ui.state["builds"].get(ui.target, {})


func opened() -> void:
	_sure = false


func sig() -> String:
	var t := b()
	return "%s|%d|%s|%s|%d|%s|%s" % [UiFacts.count(t.get("load", {})) > 0, ui.target, t.get("make", ""), t.get("next", ""), t.get("level", 0), t.get("on", true), _sure]


func build() -> void:
	var t := b()
	if t.is_empty():
		return
	_fit()
	var kind: String = t["kind"]
	var d: Dictionary = Defs.BUILDS[kind]
	var mine := int(t["cid"]) == ui.cid
	glyph.id = {"farm": "farm", "field": "farm", "drill": "mine", "kitchen": "make", "refinery": "make", "factory": "make", "generator": "power", "reactor": "power", "tower": "defend", "fence": "defend", "barracks": "defend", "armory": "gear", "shield": "defend"}.get(kind, "company")
	title.text = d["title"]
	extra.text = "Level %d" % (int(t["level"]) + 1) if kind not in ["hq", "field", "fence"] else ""
	# is it working?
	var mark := UiW.Glyph.new("ok", 20, UiSkin.TEAL)
	var why := UiSkin.para("", UiSkin.TEXT, 15)
	if mine:
		live(func() -> void:
			var s := String(b().get("short", ""))
			var off: bool = not b().get("on", true)
			why.text = "Switched off" if off else (s if s != "" else ("Open for business" if kind == "hq" else "Working"))
			mark.id = "ok" if s == "" and not off else "warn"
			mark.col = UiSkin.TEAL if s == "" and not off else UiSkin.AMBER
			why.add_theme_color_override("font_color", mark.col))
	else:
		mark.id = "people"
		mark.col = UiSkin.co_color(ui.state, t["cid"])
		why.text = "Belongs to %s" % UiSkin.co_name(ui.state, t["cid"])
	body.add_child(UiSkin.row([UiSkin.icon(UiBuild.pic(kind), 56), mark, why], 10))
	var hp := UiW.Meter.new(8)
	hp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var hl := UiSkin.lab("Health", UiSkin.DIM)
	hl.custom_minimum_size.x = 60
	body.add_child(UiSkin.row([hl, hp], 8))
	live(func() -> void:
		var v := float(b()["hp"]) / ui.rules.max_hp(b()) if not b().is_empty() else 0.0
		hp.put(v, UiSkin.TEAL if v > 0.5 else (UiSkin.AMBER if v > 0.25 else UiSkin.RED)))
	if not mine:
		body.add_child(UiSkin.para("Buy 51 of their shares and it is yours."))
		var go := UiW.Btn.new("Open Stocks", func() -> void:
			ui._panels["stocks"].pick = int(t["cid"])
			ui.open("stocks"), "go").big()
		foot.add_child(go)
		return
	if kind == "hq":
		_hq()
		return
	match kind:
		"field": _crop(t)
		"drill": _ore(t)
		"kitchen", "refinery", "factory": _recipe(t, kind)
		_: body.add_child(UiSkin.para(String(d["about"]) + "."))
	_load()
	var pw := ui.rules.power(t)
	if pw != 0:
		body.add_child(fact("Makes" if pw > 0 else "Uses", func() -> String: return "%d power" % absi(pw)))
	_actions(t, kind)


## Always the same order: the upgrade as the main button, then switch and demolish.
func _actions(t: Dictionary, kind: String) -> void:
	var up := ui.rules.upgrade(t)
	if up["cost"] > 0:
		foot.add_child(UiSkin.rule())
		foot.add_child(note("up", String(up["text"]), UiSkin.TEAL))
		var takes: Dictionary = up.get("needs", {})
		if not takes.is_empty():
			foot.add_child(needs(takes))
		foot.add_child(act("Upgrade", func() -> void: ui.cmd("upgrade", {"bid": ui.target}), func() -> float: return float(up["cost"]), func() -> String: return first([short_goods(takes), short_of(up["cost"])])))
	elif String(up["text"]) != "":
		foot.add_child(note("ok", String(up["text"]), UiSkin.TEAL))
	foot.add_child(UiSkin.rule())
	var back := floorf(ui.rules.refund(t))
	var row := UiSkin.row([], 6)
	if _sure:
		foot.add_child(UiSkin.lab("Knock it down? You get %s back." % Defs.fmt(back), UiSkin.TEXT, 14, true))
		row.add_child(UiW.Btn.new("Knock it down", func() -> void: ui.cmd("demolish", {"bid": ui.target}), "bad").wide())
		row.add_child(UiW.Btn.new("Keep it", func() -> void: _ask(false)).wide())
	else:
		if kind not in ["farm", "fence", "warehouse"]:
			row.add_child(UiW.Btn.new("Switch off" if t["on"] else "Switch on", func() -> void: ui.cmd("toggle", {"bid": ui.target}), "" if t["on"] else "go").wide())
		row.add_child(UiW.Btn.new("Knock down...", func() -> void: _ask(true)).wide())
	foot.add_child(row)


func _ask(v: bool) -> void:
	_sure = v
	_redo_soon()


func _hq() -> void:
	body.add_child(UiSkin.para("Stand here to heal and refill your flasks."))
	body.add_child(fact("Room for", func() -> String: return "%d of every good" % int(ui.me()["cap"])))
	foot.add_child(UiW.Btn.new("Upgrade it", func() -> void: ui.open("company", "hq"), "go").big())
	foot.add_child(UiSkin.row([UiW.Btn.new("Gear", func() -> void: ui.open("gear")).wide(), UiW.Btn.new("Market", func() -> void: ui.open("market")).wide()], 6))


## Too far from headquarters: what it made stands beside it until a truck comes.
func _load() -> void:
	if UiFacts.count(b().get("load", {})) == 0:
		return
	var goods := UiSkin.row([], 10)
	var when := UiSkin.lab("", UiSkin.AMBER)
	live(func() -> void:
		UiMarket._fill_load(goods, b().get("load", {}))
		var yes := ui.facts.truck_to(ui.target)
		when.text = "A truck is coming" if yes else "Waiting for a truck"
		when.add_theme_color_override("font_color", UiSkin.TEAL if yes else UiSkin.AMBER))
	body.add_child(UiSkin.card([UiSkin.row([UiW.Glyph.new("truck", 20, UiSkin.AMBER), when], 8), goods, UiW.Btn.new("Trucks", func() -> void: ui.open("market", "trucks"))], 8))


func _progress() -> Control:
	var p := UiW.Meter.new(8, UiSkin.VIOLET)
	live(func() -> void: p.put(float(b().get("t", 0.0))))
	return p


func _stock(g: String) -> Label:
	var l := UiSkin.lab("", UiSkin.DIM)
	live(func() -> void:
		var n := int(ui.me()["stock"].get(g, 0))
		l.text = "%d stored%s" % [n, ", full!" if n >= int(ui.me()["cap"]) else ""]
		l.add_theme_color_override("font_color", UiSkin.AMBER if n >= int(ui.me()["cap"]) else UiSkin.DIM))
	return l


func _ore(t: Dictionary) -> void:
	var g: String = t["make"]
	body.add_child(UiSkin.row([UiSkin.icon("icon_" + g, 26), UiSkin.grow(UiSkin.good(g), UiSkin.TEXT, 15, true), _stock(g)], 8))
	body.add_child(_progress())
	body.add_child(fact("Left in the ground", func() -> String: return str(ui.rules.ore_left(b())) if not b().is_empty() else ""))


func _crop(t: Dictionary) -> void:
	body.add_child(_progress())
	body.add_child(UiSkin.head("What to grow"))
	for g: String in Defs.CROPS:
		var pr := UiSkin.num("", 60, UiSkin.TEXT, true)
		live(func() -> void: pr.text = UiSkin.price(ui.state["market"][g]["price"]))
		var l := UiW.Line.new([UiSkin.icon("icon_" + g, 24), UiSkin.grow(UiSkin.good(g), UiSkin.TEXT, 14, true), UiSkin.lab("%d s" % Defs.CROPS[g], UiSkin.DIM), pr], func() -> void: ui.cmd("make", {"bid": ui.target, "good": g}))
		l.on = (t["next"] if t["next"] != "" else t["make"]) == g
		body.add_child(l)
	if t["next"] != "" and t["next"] != t["make"]:
		body.add_child(note("time", "%s goes in after this harvest" % UiSkin.good(t["next"])))


func _recipe(t: Dictionary, kind: String) -> void:
	var made: String = t["make"]
	if made != "" and Defs.RECIPES.has(made):
		body.add_child(_progress())
		body.add_child(needs(Defs.RECIPES[made]["in"]))
		body.add_child(UiSkin.row([UiSkin.lab("%s, %d a batch" % [UiSkin.good(made), Defs.RECIPES[made]["n"]], UiSkin.TEXT, 14, true), UiSkin.grow(""), _stock(made)], 8))
	body.add_child(UiSkin.head("What to make, and profit a minute"))
	for g: String in UiAssets.goods_at(kind):
		var gain := UiSkin.num("", 64, UiSkin.TEXT, true)
		var ours := not Defs.trades(g)          # shells, rations, kit: made to be used
		live(func() -> void:
			var v := ui.rules.per_minute(g)
			gain.text = "For us" if ours else UiSkin.signed(v)
			gain.add_theme_color_override("font_color", UiSkin.AMBER if ours else UiSkin.updown(v)))
		var l := UiW.Line.new([UiSkin.icon("icon_" + g, 26), _pair(UiSkin.good(g), "from " + UiSkin.goods_list(Defs.RECIPES[g]["in"])), gain],
			func() -> void: ui.cmd("make", {"bid": ui.target, "good": g}), 8, 2)
		l.on = made == g
		body.add_child(l)


static func _pair(a: String, b_: String) -> Control:
	var v := UiSkin.col([UiSkin.grow(a, UiSkin.TEXT, 14, true), UiSkin.grow(b_, UiSkin.DIM)], 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v


## Wrapped text only knows its height once it has a width, so shrink again after layout. Too tall for the screen: scroll.
func _fit() -> void:
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	for i in 3:
		await get_tree().process_frame
		size = Vector2(custom_minimum_size.x, 0)
	var room := ui.size.y - UiRoot.TOP - 128.0
	if size.y > room:
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		await get_tree().process_frame
		size = Vector2(custom_minimum_size.x, room)
