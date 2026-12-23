class_name UiGear
extends UiPanel
## Gear: pick a thing on the list; the bottom compares it with what you hold and has the one button that matters.

var pick := {}             # tab -> id
var slot := 0              # which spell key is being filled

const KINDS := {"melee": "weapon", "guns": "gun", "armor": "armor"}


func _table() -> Dictionary:
	return {"melee": Gear.WEAPONS, "guns": Gear.GUNS, "armor": Gear.ARMOR, "spells": Gear.SPELLS}.get(tab, {})


func _worn(t := tab) -> String:
	return String(ui.me().get(KINDS.get(t, ""), ""))


func _spells() -> Array:
	return ui.me().get("spells", ["bolt", "frost", "chain", "heal"])


func _known(id: String) -> bool:
	return int(Gear.SPELLS[id]["cost"]) == 0 or ui.me().get("known_spells", []).has(id)


func _own(id: String) -> bool:
	return _worn() == id or int(_table()[id]["cost"]) == 0 or ui.me()["owned_gear"].has(id)


func _hone(id: String) -> int:
	return int(ui.me().get("hone", {}).get(id, 0))


func sig() -> String:
	var m := ui.me()
	var armory := false
	if tab in ["melee", "guns"]:
		for b: Dictionary in ui.state["builds"].values():
			armory = armory or (int(b["cid"]) == ui.cid and b["kind"] == "armory")
	return "%s|%s|%d|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [tab, pick, slot, m["weapon"], m["armor"], m.get("gun", ""), m["owned_gear"], m.get("hone", {}), _spells(), m.get("known_spells", []), armory, ui.rules.boss_awake()]


func build() -> void:
	head("gear", "Gear")
	tabs([["melee", "Melee"], ["guns", "Guns"], ["armor", "Armor"], ["spells", "Spells"], ["boss", "Bosses"]])
	if tab == "boss":
		_bosses()
		return
	if tab == "guns":
		body.add_child(UiSkin.para("Shoot with %s while you hold any weapon. Reload with %s." % [UiSkin.key("shoot"), UiSkin.key("reload")]))
	if tab == "spells":
		_slots()
	if not _table().has(pick.get(tab, "")):
		pick[tab] = _worn() if _table().has(_worn()) else (String(_spells()[0]) if tab == "spells" and not _spells().is_empty() else _table().keys()[0])
	for id: String in _table():
		_line(id)
	if tab == "guns":
		_ammo()
	_detail(pick[tab])


func _line(id: String) -> void:
	var d: Dictionary = _table()[id]
	var state_ := UiSkin.lab("", UiSkin.DIM, 14, true)
	var price := false
	if tab == "spells":
		var at := _spells().find(id)
		if at >= 0:
			state_.text = "On key %s" % UiSkin.key("spell_%d" % (at + 1))
			state_.add_theme_color_override("font_color", UiSkin.TEAL)
		elif _known(id):
			state_.text = "Known"
		else:
			price = true
	elif _worn() == id:
		state_.text = "In use"
		state_.add_theme_color_override("font_color", UiSkin.TEAL)
	elif _own(id):
		state_.text = "Yours"
	else:
		price = true
	if price:
		live(func() -> void:
			state_.text = Defs.fmt(d["cost"])
			state_.add_theme_color_override("font_color", UiSkin.DEAD if _why(d) != "" else UiSkin.TEXT))
	var kids: Array = [UiSkin.icon(("spell_" if tab == "spells" else "gear_") + id, 32), UiSkin.grow(d["title"], UiSkin.TEXT, 15, true)]
	if _hone(id) > 0:
		kids.append(UiSkin.lab("+%d" % _hone(id), UiSkin.AMBER, 15, true))
	if price and int(d.get("relic", 0)) > int(ui.me()["relics"]):
		kids.append(UiW.Glyph.new("locked", 16, UiSkin.DEAD))
	kids.append(state_)
	var l := UiW.Line.new(kids, func() -> void:
		pick[tab] = id
		_redo_soon(), 10, 2)
	l.custom_minimum_size.y = 38
	l.on = pick[tab] == id
	body.add_child(l)


func _why(d: Dictionary) -> String:
	var miss := int(d.get("relic", 0)) - int(ui.me()["relics"])
	return first(["Beat a boss to get %s" % ("a relic" if miss == 1 else "%d relics" % miss) if miss > 0 else "", short_goods(d["needs"]), short_of(d["cost"])])


## name, value, best there is, unit text, lower is better
func _stats(id: String) -> Array:
	var d: Dictionary = _table()[id]
	var up := 1.0 + Gear.HONE_DMG * _hone(id)
	match tab:
		"melee": return [["Damage", float(d["dmg"]) * up, 60.0, "%d"], ["Speed", float(d["speed"]) * 100.0, 170.0, "%d%%"], ["Reach", d["reach"], 4.2, "%.1f m"], ["Breaks guard", d["posture"], 32.0, "%d"]]
		"guns": return [["Damage", float(d["dmg"]) * int(d["shots"]) * up, 90.0, "%d"], ["Rate of fire", 1.0 / float(d["wait"]), 3.2, "%.1f"], ["Range", d["range"], 28.0, "%d m"], ["Magazine", d["mag"], 9.0, "%d"], ["Breaks guard", int(d["posture"]) * int(d["shots"]), 52.0, "%d"]]
	return [["Damage blocked", float(d["guard"]) * 100.0, 40.0, "%d%%"], ["Extra health", d["hp"], 60.0, "+%d"]]


func _compare(id: String) -> Control:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 22)
	g.add_theme_constant_override("v_separation", 7)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var worn := _worn()
	var old := _stats(worn) if _table().has(worn) and worn != id else []
	var mine := _stats(id)
	for i in mine.size():
		var s: Array = mine[i]
		var diff := 0.0 if old.is_empty() else float(s[1]) - float(old[i][1])
		var same := absf(diff) < 0.001
		var c := Color("aab4c8") if same else UiSkin.updown(diff)
		var m := UiW.Meter.new(7, c)
		m.put(float(s[1]) / float(s[2]), c)
		m.mark = clampf(float(old[i][1]) / float(s[2]), 0, 1) if not old.is_empty() else -1.0
		var top: Array = [UiSkin.grow(s[0], UiSkin.DIM)]
		if not same:
			top.append(UiW.Glyph.new("up" if diff > 0.0 else "down", 14, c))
		top.append(UiSkin.lab(String(s[3]) % s[1], UiSkin.TEXT if same else c, 15, true))
		var cell := UiSkin.col([UiSkin.row(top, 5), m], 2)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(cell)
	return g


func _detail(id: String) -> void:
	var d: Dictionary = _table()[id]
	var kids: Array = [UiSkin.row([UiSkin.icon(("spell_" if tab == "spells" else "gear_") + id, 48), words(d["title"], d["about"])], 10)]
	if tab == "spells":
		kids.append(UiSkin.lab("Costs %d mana" % roundi(float(d["mana"]) * (1.0 + Gear.stat(ui.me().get("skills", {}), "spell_cost"))), Color("9aa3ff"), 14, true))
		if not _known(id):
			if not d["needs"].is_empty():
				kids.append(needs(d["needs"]))
			kids.append(act("Learn it", func() -> void: ui.cmd("spell_learn", {"id": id}), func() -> float: return float(d["cost"]), func() -> String: return _why(d)))
		else:
			var at := _spells().find(id)
			var key := UiSkin.key("spell_%d" % (slot + 1))
			kids.append(act("Put on key %s" % key, func() -> void: ui.cmd("spell_set", {"slot": slot, "id": id}), func() -> float: return -1.0,
				func() -> String: return "Already on key %s" % key if at == slot else ""))
		foot.add_child(UiSkin.card(kids, 8))
		return
	kids.append(_compare(id))
	if not _own(id):
		if not d["needs"].is_empty():
			kids.append(needs(d["needs"]))
		kids.append(act("Make it", func() -> void: ui.cmd("gear", {"id": id}), func() -> float: return float(d["cost"]), func() -> String: return _why(d)))
	elif _worn() != id:
		if _table().has(_worn()):
			kids.append(UiSkin.lab("White marks show your %s" % String(_table()[_worn()]["title"]).to_lower(), UiSkin.DIM))
		kids.append(act("Use it", func() -> void: ui.cmd("equip", {"id": id}), func() -> float: return -1.0, func() -> String: return ""))
	elif tab != "armor":
		_hone_row(kids, id)
	if tab == "guns" and _worn() == id:
		kids.append(UiW.Btn.new("Put the gun away", func() -> void: ui.cmd("equip", {"id": id}), "tab"))
	foot.add_child(UiSkin.card(kids, 8))


## Five marks, and what the next step costs.
func _hone_row(kids: Array, id: String) -> void:
	var lv := _hone(id)
	var marks := UiSkin.row([UiSkin.lab("Honed", UiSkin.DIM)], 4)
	for i in Gear.HONE_MOST:
		var m := UiW.Meter.new(8, UiSkin.AMBER, 24)
		m.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		m.put(1.0 if i < lv else 0.0)
		marks.add_child(m)
	if lv >= Gear.HONE_MOST:
		marks.add_child(UiSkin.lab("as sharp as it gets", UiSkin.AMBER))
		kids.append(marks)
		return
	kids.append(UiSkin.rule())
	kids.append(marks)
	var c := Gear.hone_cost(id, lv)
	kids.append(needs(c["needs"]))
	kids.append(act("Hone, +%d%% damage" % roundi(Gear.HONE_DMG * 100.0), func() -> void: ui.cmd("hone", {"id": id}), func() -> float: return float(c["cash"]),
		func() -> String:
			var has := lv < 2
			for b: Dictionary in ui.state["builds"].values():
				has = has or (int(b["cid"]) == ui.cid and b["kind"] == "armory")
			return first(["Build an armory to go further" if not has else "", short_goods(c["needs"]), short_of(c["cash"])]), "warn"))


func _ammo() -> void:
	var have := UiSkin.lab("", UiSkin.TEXT, 17, true)
	live(func() -> void:
		var n := int(ui.me()["stock"].get("ammo", 0))
		have.text = str(n)
		have.add_theme_color_override("font_color", UiSkin.RED if n < 10 else UiSkin.TEXT))
	var r := UiSkin.row([UiSkin.icon("icon_ammo", 28), UiSkin.lab("Ammo", UiSkin.TEXT, 15, true), have, UiSkin.grow("")], 10)
	for n: int in [20, 100]:
		var b := UiW.Btn.new("", func() -> void: ui.cmd("buy", {"good": "ammo", "n": n}), "go")
		live(func() -> void:
			if not ui.state["market"].has("ammo"):
				b.put("+%d" % n, "Nobody sells ammo yet")
				return
			var cost := ui.rules.buy_total("ammo", n)
			b.put("+%d for %s" % [n, UiSkin.money(cost)], first(["Closed for the market holiday" if ui.rules.market_shut() else "", "No room. Build a warehouse" if int(ui.me()["stock"].get("ammo", 0)) + n > int(ui.me()["cap"]) else "", short_of(cost)])))
		r.add_child(b)
	body.add_child(UiTitle.gap(2))
	body.add_child(UiSkin.card([r]))


func _slots() -> void:
	body.add_child(UiSkin.para("Pick a key, then pick the spell you want on it."))
	var r := UiSkin.row([], 8)
	for i in 4:
		var id := String(_spells()[i]) if i < _spells().size() else ""
		var t := UiW.Tile.new("spell_" + id, UiSkin.key("spell_%d" % (i + 1)), Gear.SPELLS[id]["title"] if Gear.SPELLS.has(id) else "Empty", func() -> void:
			slot = i
			if Gear.SPELLS.has(id):
				pick[tab] = id
			_redo_soon(), Vector2(96, 100))
		t.sub_col = UiSkin.DIM
		t.on = i == slot
		r.add_child(t)
	pinned.add_child(r)


func _bosses() -> void:
	body.add_child(UiSkin.para("Bosses sleep in the portal in the middle of the map. Beat one for a relic: relics make the best gear."))
	for b: Array in [["warden", "The Warden", "Stone and roots. Slow, heavy blows. Learn to guard on it.", "foe_warden_idle"], ["foreman", "The Foreman", "Faster, and it brought a saw. Its relic makes the glaive.", "foe_foreman_idle"]]:
		var id: String = b[0]
		var beaten := id == "warden" and int(ui.me().get("bosses", 0)) > 0
		var kids: Array = [UiSkin.row([UiSkin.icon(b[3], 76), words(b[1], b[2], UiSkin.VIOLET)], 12)]
		if beaten:
			kids.append(note("ok", "You have beaten a boss before", UiSkin.TEAL))
		kids.append(act("Wake it", func() -> void: ui.cmd("wake", {"boss": id}), func() -> float: return ui.rules.wake_cost(id), func() -> String: return ui.rules.can_wake(id), "magic"))
		body.add_child(UiSkin.card(kids, 8))
	body.add_child(note("grave", "If it kills you, you drop some of your cash where you fall. Go back for it."))
