class_name UiTown
extends UiPanel
## Talking to somebody in the town: what they sell and what they want done. Who it is comes from where you stand (SimTown.near).

var who := ""
var pick := {}                         # shop -> the thing picked there
var _sure := 0                         # the weapon that would be pawned by a second press


func opened() -> void:
	who = SimTown.near(ui.state, ui.pid)
	_sure = 0
	var mine := ui.my()
	tab = "quests" if _shop() == "" or not SimTown.due(mine, who).filter(func(id: String) -> bool: return _met(id)).is_empty() else "shop"


## What this one sells, in one word. "" = nothing
func _shop() -> String:
	return {"merchant": "Buy", "doctor": "Doses", "pawn": "Sell", "chef": "Meals"}.get(who, "")


func _met(id: String) -> bool:
	return Town.ready(id, int(SimTown.book(ui.my()).on.get(id, 0)), ui.me()["stock"])


func sig() -> String:
	var b := SimTown.book(ui.my())
	var stock := []
	for id: String in b.on:
		stock.append(_met(id))
	return "%s|%s|%s|%s|%s|%s|%s|%s|%d" % [who, tab, pick, b, stock, ui.state.get("town", {}).get("goods", []) if who == "merchant" else [], ui.facts.items() if who == "pawn" else [],
		[ui.my().get("item", 0), ui.my().get("gun_item", 0)], _sure]


func build() -> void:
	if not Town.PEOPLE.has(who):
		return
	var p: Dictionary = Town.PEOPLE[who]
	head("people", p.title)
	pinned.add_child(UiSkin.para("%s. \"%s\"" % [p.job, p.line], UiSkin.TEXT, 15))
	var for_ := {"doctor": ["skills", "Only for you"], "chef": ["people", "For the whole party"]}
	if for_.has(who):
		pinned.add_child(UiSkin.row([UiW.Glyph.new(for_[who][0], 18, UiSkin.AMBER), UiSkin.lab(for_[who][1], UiSkin.AMBER, 15, true)], 8))
	if who == "smith" and ui._panels.has("forge"):
		var b := UiW.Btn.new("Work on a weapon", func() -> void: ui.open("forge"), "go").big(0)
		b.set_meta("forge", true)
		pinned.add_child(b)
	if _shop() != "":
		tabs([["shop", _shop()], ["quests", "Quests"]])
	if tab == "quests" or _shop() == "":
		_quests()
	else:
		match who:
			"merchant": _goods()
			"doctor": _doses()
			"chef": _meals()
			"pawn": _pawn()


# ---------------------------------------------------------------- quests

func _quests() -> void:
	var mine := ui.my()
	var due := SimTown.due(mine, who)
	var offers := SimTown.offers(mine, who)
	var others: Array = SimTown.book(mine).on.keys().filter(func(id: String) -> bool: return not id in due)
	for id: String in due:
		body.add_child(_card(id, "due"))
	for id: String in offers:
		body.add_child(_card(id, "offer"))
	if due.is_empty() and offers.is_empty():
		var next := ""
		for id: String in Town.QUESTS:       # something of theirs that waits for another quest
			var q: Dictionary = Town.QUESTS[id]
			if next == "" and q.from == who and not id in SimTown.book(mine).done and not SimTown.book(mine).on.has(id):
				for before: String in q.get("after", []):
					if not before in SimTown.book(mine).done:
						next = "Finish \"%s\" for %s first. Then there is more to do here" % [Town.QUESTS[before].title, Town.PEOPLE[Town.QUESTS[before].from].title]
		empty("todo", next if next != "" else "Nothing to do here right now")
	if not others.is_empty():
		body.add_child(UiTitle.gap(4))
		body.add_child(UiSkin.head("You also carry"))
		for id: String in others:
			body.add_child(_card(id, "other"))


func _card(id: String, how: String) -> Control:
	var q: Dictionary = Town.QUESTS[id]
	var kids: Array = [UiSkin.lab(q.title, UiSkin.TEXT, 17, true)]
	if how != "other":
		kids.append(UiSkin.para(q.text, UiSkin.TEXT))
		if q.need.has("goods"):
			kids.append(needs(q.need.goods))
	if how == "offer":
		if q.to != who:
			kids.append(note("point", "Bring it to %s" % Town.PEOPLE[q.to].title))
	else:
		var l := UiSkin.lab("", UiSkin.DIM, 14, true)
		live(func() -> void:
			var ok := _met(id)
			l.text = ("Done. Bring it to %s" % Town.PEOPLE[q.to].title if how == "other" else "Done") if ok else Town.progress(id, int(SimTown.book(ui.my()).on.get(id, 0)), ui.me()["stock"])
			l.add_theme_color_override("font_color", UiSkin.AMBER if ok else UiSkin.DIM))
		kids.append(l)
	if how == "other" and not _met(id):
		kids.append(note("point", "For %s" % Town.PEOPLE[q.to].title))
	kids.append(_reward(id))
	if how == "other":
		var drop := UiW.Btn.new("Drop it", func() -> void: ui.cmd("town", {"do": "drop", "id": id}), "tab")
		drop.size_flags_horizontal = Control.SIZE_SHRINK_END
		kids.append(drop)
	else:
		var label := "Hand it over" if how == "due" else "Accept"
		var send := func() -> void: ui.cmd("town", {"do": "deliver" if how == "due" else "accept", "id": id})
		kids.append(act(label, send, func() -> float: return -1.0, func() -> String:
			if how == "offer":
				return "You carry %d quests already" % Town.MOST if SimTown.book(ui.my()).on.size() >= Town.MOST else ""
			return "" if _met(id) else "Not done yet"))
	var c := UiSkin.card(kids, 7, UiSkin.AMBER.darkened(0.35) if how == "due" and _met(id) else UiSkin.LINE)
	c.set_meta("quest", id)
	return c


## The picture and the words of what you get
func _reward(id: String) -> Control:
	var r: Dictionary = Town.QUESTS[id].reward
	var k := Gear.klass_of(ui.my())
	var pic := "skill_blade"
	if r.has("ability"):
		pic = "spell_" + String(Town.ABILITIES[r.ability].icon)
	elif r.has("boon"):
		pic = Boons.TOWN[r.boon].icon
	elif r.has("weapon"):
		pic = "gear_" + String(Town.WEAPON.get(k, "gavel"))
	elif r.has("spell"):
		pic = "spell_" + String(Town.SPELL.get(k, "verdict"))
	var about := UiSkin.para(Town.ABILITIES[r.ability].about if r.has("ability") else "", UiSkin.DIM)
	about.visible = r.has("ability")
	var v := UiSkin.col([UiSkin.para(Town.reward_text(id, k), UiSkin.BONE, 15), about], 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return UiSkin.row([UiSkin.icon(pic, 36), v], 10)


# ---------------------------------------------------------------- shops

func _row(shop: String, id: Variant, pic: String, name_: String, price: float, col := UiSkin.TEXT) -> void:
	var cost := UiSkin.lab(Defs.fmt(price), UiSkin.TEXT, 14, true)
	live(func() -> void: cost.add_theme_color_override("font_color", UiSkin.DEAD if shop != "pawn" and price > float(ui.me()["cash"]) else UiSkin.TEXT))
	var l := UiW.Line.new([UiSkin.icon(pic, 32), UiSkin.grow(name_, col, 15, true), cost], func() -> void:
		pick[shop] = id
		_sure = 0
		_redo_soon(), 10, 2)
	l.on = pick.get(shop) == id
	l.set_meta("pick", id)
	body.add_child(l)


func _goods() -> void:
	var goods: Array = ui.state.get("town", {}).get("goods", [])
	if goods.is_empty():
		empty("bag", "Sold out. New goods come every %d minutes" % int(SimTown.RESTOCK / 60.0))
		return
	if not goods.any(func(o: Dictionary) -> bool: return o.id == pick.get("merchant")):
		pick["merchant"] = goods[0].id
	for o: Dictionary in goods:
		if o.kind == "item":
			_row("merchant", o.id, "gear_" + String(o.item.base), ui.facts.title(o.item), o.price, UiFacts.TIER_COL[UiFacts.tier(o.item)])
		elif o.kind == "pack":
			_row("merchant", o.id, Packs.icon(o.pack), Packs.KINDS[o.pack].title, o.price)
		else:
			_row("merchant", o.id, "icon_" + String(o.good), "%d %s" % [o.n, UiSkin.good(o.good).to_lower()], o.price)
	var when := UiSkin.lab("", UiSkin.DIM)
	live(func() -> void: when.text = "New goods in %s" % UiSkin.clock(maxf(0.0, float(ui.state["town"].get("next", 0.0)) - float(ui.state["t"]))))
	body.add_child(when)
	var o := SimTown.offer(ui.state, int(pick["merchant"]))
	var kids: Array = []
	if o.kind == "item":
		kids.append(UiSkin.row([UiSkin.icon("gear_" + String(o.item.base), 48), words(ui.facts.title(o.item), "%s with traits. One of a kind" % UiFacts.base_title(o.item.base))], 10))
		for t: String in o.item.traits:
			var d := ui.facts.trait_of(t)
			kids.append(UiSkin.row([UiSkin.icon("trait_" + t, 24), words(String(d.get("title", t)), String(d.get("about", "")))], 8))
		if not Gear.can_hold(Gear.klass_of(ui.my()), o.item.base) and ui.together():
			kids.append(note("warn", "Your class can't hold this one", UiSkin.AMBER))
	elif o.kind == "pack":
		kids.append(UiSkin.row([UiSkin.icon(Packs.icon(o.pack), 48), words(Packs.KINDS[o.pack].title, "Three cards for your build. Whoever buys it opens it")], 10))
	else:
		kids.append(UiSkin.row([UiSkin.icon("icon_" + String(o.good), 48), words(UiSkin.good(o.good), {"essence": "For doses, quests and changing traits", "voidglass": "For relicware, the best weapons and quests", "heartstone": "For the masterwork and the best gear"}.get(o.good, "")),
			UiSkin.lab("%d in storage" % int(ui.me()["stock"].get(o.good, 0)), UiSkin.DIM)], 10))
	kids.append(act("Buy it", func() -> void: ui.cmd("town", {"do": "buy", "id": int(o.id)}), func() -> float: return float(o.price), func() -> String: return short_of(o.price)))
	foot.add_child(UiSkin.card(kids, 8))


func _doses() -> void:
	if not Town.DOSES.has(pick.get("doctor", "")):
		pick["doctor"] = Town.DOSES.keys()[0]
	for id: String in Town.DOSES:
		_row("doctor", id, Town.DOSES[id].icon, Town.DOSES[id].title, Town.DOSES[id].cost)
	body.add_child(UiSkin.para("One at a time. It lasts %d minutes, or until you fall." % int(Town.DOSE_TIME / 60.0)))
	var now := UiSkin.lab("", UiSkin.AMBER, 14, true)
	live(func() -> void:
		var left := SimTown.left(ui.state, ui.pid)
		now.text = "%s: %s left" % [Town.DOSES[SimTown.book(ui.my()).dose].title, UiSkin.clock(left)] if left > 0.0 else "")
	body.add_child(now)
	var id: String = pick["doctor"]
	var d: Dictionary = Town.DOSES[id]
	foot.add_child(UiSkin.card([UiSkin.row([UiSkin.icon(d.icon, 48), words(d.title, d.about)], 10), needs(d.goods),
		act("Drink it", func() -> void: ui.cmd("town", {"do": "dose", "id": id}), func() -> float: return float(d.cost), func() -> String: return first([SimTown.can_dose(ui.state, ui.pid, id), short_of(d.cost)]))], 8))


func _meals() -> void:
	if not Town.MEALS.has(pick.get("chef", "")):
		pick["chef"] = Town.MEALS.keys()[0]
	for id: String in Town.MEALS:
		_row("chef", id, Town.MEALS[id].icon, Town.MEALS[id].title, Town.MEALS[id].cost)
	body.add_child(UiSkin.para("The whole party eats, wherever everybody is. One meal at a time. It lasts %d minutes." % int((Town.MEAL_TIME + (Town.LEFTOVERS if Town.has(ui.my(), "leftovers") else 0.0)) / 60.0)))
	var now := UiSkin.lab("", UiSkin.AMBER, 14, true)
	live(func() -> void:
		var left := SimTown.full(ui.state, ui.cid)
		now.text = "%s: %s left" % [Town.MEALS[ui.me()["meal"].id].title, UiSkin.clock(left)] if left > 0.0 else "")
	body.add_child(now)
	var id: String = pick["chef"]
	var d: Dictionary = Town.MEALS[id]
	foot.add_child(UiSkin.card([UiSkin.row([UiSkin.icon(d.icon, 48), words(d.title, d.about)], 10), needs(d.goods),
		act("Serve everybody", func() -> void: ui.cmd("town", {"do": "meal", "id": id}), func() -> float: return float(d.cost), func() -> String: return first([SimTown.can_meal(ui.state, ui.pid, id), short_of(d.cost)]))], 8))


func _pawn() -> void:
	var items := ui.facts.items()
	if items.is_empty():
		empty("bag", "He buys weapons with traits. You have none lying about")
		return
	if ui.facts.item(int(pick.get("pawn", 0))).is_empty():
		pick["pawn"] = int(items[0].id)
	for it: Dictionary in items:
		_row("pawn", int(it.id), "gear_" + String(it.base), ui.facts.title(it), SimTown.pawn_price(it), UiFacts.TIER_COL[UiFacts.tier(it)])
	var it := ui.facts.item(int(pick["pawn"]))
	var id := int(it.id)
	var pays := SimTown.pawn_price(it)
	foot.add_child(UiSkin.card([UiSkin.row([UiSkin.icon("gear_" + String(it.base), 48), words(ui.facts.title(it), "He pays %s, and you won't see it again%s" % [Defs.fmt(pays), "" if Gear.Forge.of({}, it.base, it).is_empty() else ". What is forged on it is lost: Ingot gives half of that back if you break it up"])], 10),
		act("Sell it" if _sure != id else "Yes, sell it", func() -> void:
			if _sure == id:
				_sure = 0
				ui.cmd("town", {"do": "pawn", "id": id})
			else:
				_sure = id
				_redo_soon(), func() -> float: return -1.0,
			func() -> String: return "Somebody is holding it. Put it away first" if SimItems.holder(ui.state, ui.cid, id) != 0 else "")], 8))
