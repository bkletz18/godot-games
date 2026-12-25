class_name UiGear
extends UiPanel
## Gear: pick a thing on the list; the bottom compares it with what you hold and has the one button that matters.

var pick := {}             # tab -> id
var slot := 0              # which spell key is being filled
var item := 0              # the picked thing with traits
var _sure := 0             # the item you are asked about before it is scrapped
var _swap := -1            # the trait you are asked about before it is changed

const TABS := [["melee", "Melee"], ["guns", "Guns"], ["items", "Loot"], ["armor", "Armor"], ["spells", "Spells"], ["kit", "Kit"]]
## Together your class is the first thing here: it comes from the six items you carry (the tab's id stays "kit")
const TABS_TOGETHER := [["kit", "Class"], ["melee", "Melee"], ["guns", "Guns"], ["items", "Loot"], ["armor", "Armor"], ["spells", "Spells"]]
const FAM_COL := {"blade": Color("d9c0a0"), "gun": Color("ffb938"), "blast": Color("ff8a4a")}
const KINDS := {"melee": "weapon", "guns": "gun", "armor": "armor"}
const ASK_BTN_W := 196.0   # the buttons of the question an old save gets ("Pick Explosives expert" is the longest)


func _table() -> Dictionary:
	return {"melee": Gear.WEAPONS, "guns": Gear.GUNS, "armor": Gear.ARMOR, "spells": Gear.SPELLS}.get(tab, {})


## What is in your hands, or on your back. A thing with traits counts as what it was made from.
func _worn(t := tab) -> String:
	return String(ui.my().get(KINDS.get(t, ""), "")) if t not in ["melee", "guns"] else ui.facts.held(t == "guns")


## The plain one is in use, not a found one of the same kind.
func _plain(id: String) -> bool:
	return String(ui.my().get(KINDS.get(tab, ""), "")) == id and (tab == "armor" or int(ui.my().get("gun_item" if tab == "guns" else "item", 0)) == 0)


func _spells() -> Array:
	return ui.my().get("spells", ["bolt", "frost", "chain", "heal"])


func _known(id: String) -> bool:
	return int(Gear.SPELLS[id]["cost"]) == 0 or ui.me().get("known_spells", []).has(id)


func _own(id: String) -> bool:
	return ui.me().get(KINDS.get(tab, ""), "") == id or int(_table()[id]["cost"]) == 0 or ui.me()["owned_gear"].has(id)


func _hone(id: String) -> int:
	return int(ui.me().get("hone", {}).get(id, 0))


func sig() -> String:
	var m := ui.me()
	var p := ui.my()                    # what I hold is mine, what can be held is the company's
	var armory := false
	if tab in ["melee", "guns"]:
		for b: Dictionary in ui.state["builds"].values():
			armory = armory or (int(b["cid"]) == ui.cid and b["kind"] == "armory")
	if tab == "kit":
		var have := {}
		for g: String in m.get("stock", {}):
			if g.begins_with("k_"):
				have[g] = int(m["stock"][g])
		return "kit|%s|%s|%s|%s|%s" % [p.get("kit", []), have, ui.venture.kit_place()[0], ui.venture.store(), p.get("pick", "?")]
	if tab == "items":
		return "items|%s|%d|%d|%d|%s|%s|%s" % [ui.facts.items(), item, _sure, _swap, p.get("item", 0), p.get("gun_item", 0), [p["weapon"], p.get("gun", ""), m.get("hone", {})]]
	return "%s|%s|%d|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [tab, pick, slot, p["weapon"], p["armor"], p.get("gun", ""), m["owned_gear"], m.get("hone", {}), _spells(), m.get("known_spells", []), armory, [p.get("item", 0), p.get("gun_item", 0), ui.facts.chapter()]]


func build() -> void:
	head("gear", "Gear")
	if tab == "":
		tab = "kit" if ui.together() else "melee"
	if tab != "kit":                      # Class is a page of its own beside this one: the rest are this page's tabs
		tabs(TABS.filter(func(t: Array) -> bool: return t[0] != "kit"))
	if tab == "items":
		_items()
		return
	if tab == "kit":
		_kit()
		return
	if tab == "guns":
		body.add_child(UiSkin.para("Swap to your gun with %s, then shoot with %s. Reload with %s." % [UiSkin.key("swap"), UiSkin.key("attack"), UiSkin.key("reload")]))
	if tab == "spells":
		_slots()
	if not _table().has(pick.get(tab, "")):
		pick[tab] = _worn() if _table().has(_worn()) else (String(_spells()[0]) if tab == "spells" and not _spells().is_empty() else _table().keys()[0])
	for id: String in _table():
		_line(id)
	if tab == "guns":
		_ammo()
	_detail(pick[tab])

	if tab == "melee":
		_combos()


## How to press every combo, in the words of your own keys.
func _combos() -> void:
	var hit := UiSkin.key("attack")
	var big := UiSkin.key("heavy")
	body.add_child(UiSkin.head("Combos, with any weapon"))
	for m: Array in [["Combo", "%s, three times" % hit, "The third blow is the hard one"], ["Heavy", big, "Your weapon's own big attack"],
			["Uppercut", "Click, then %s" % big, "Shakes them hard, good for a stagger"], ["Finisher", "Click, click, then %s" % big, "Hits everything in front of you"],
			["Rush", "%s right after a roll, or while running" % hit, "Closes the distance"], ["Counter", "%s right after a parry" % hit, "Fast, and costs almost no stamina"]]:
		body.add_child(UiW.Line.new([UiSkin.num(m[0], 74, UiSkin.BONE, true), UiTarget._pair(m[1], m[2])], Callable(), 12, 3))
	body.add_child(UiSkin.para("Hits build power, up to three levels. A heavy attack spends it all, and each level is a bigger blow."))
	body.add_child(UiSkin.para("The last blow of a combo sends a creature flying the way you aim."))
	body.add_child(UiSkin.para("Landing hits without being hurt builds a chain. A long chain fills your ultimate faster."))


func _line(id: String) -> void:
	var d: Dictionary = _table()[id]
	var state_ := UiSkin.lab("", UiSkin.DIM, 14, true)
	var price := false
	if tab == "spells":
		var at := _spells().find(id)
		if at >= 0:
			state_.text = "On key %s" % UiSkin.key("spell_%d" % (at + 1))
			state_.add_theme_color_override("font_color", UiSkin.BONE)
		elif _known(id):
			state_.text = "Known"
		else:
			price = true
	elif _plain(id):
		state_.text = "In use"
		state_.add_theme_color_override("font_color", UiSkin.BONE)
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
func _stats(id: String, kind := tab) -> Array:
	var d: Dictionary = {"melee": Gear.WEAPONS, "guns": Gear.GUNS, "armor": Gear.ARMOR}[kind][id]
	var up := 1.0 + Gear.HONE_DMG * _hone(id)
	match kind:
		"melee": return [["Damage", float(d["dmg"]) * up, 60.0, "%d"], ["Speed", float(d["speed"]) * 100.0, 170.0, "%d%%"], ["Reach", d["reach"], 4.2, "%.1f m"], ["Breaks guard", d["posture"], 32.0, "%d"]]
		"guns": return [["Damage", float(d["dmg"]) * int(d["shots"]) * up, 90.0, "%d"], ["Rate of fire", 1.0 / float(d["wait"]), 3.2, "%.1f"], ["Range", d["range"], 28.0, "%d m"], ["Magazine", d["mag"], 9.0, "%d"], ["Breaks guard", int(d["posture"]) * int(d["shots"]), 52.0, "%d"]]
	return [["Damage blocked", float(d["guard"]) * 100.0, 40.0, "%d%%"], ["Extra health", d["hp"], 60.0, "+%d"]]


func _compare(id: String, kind := tab) -> Control:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 22)
	g.add_theme_constant_override("v_separation", 7)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var worn := _worn(kind)
	var old := _stats(worn, kind) if worn != "" and worn != id else []
	var mine := _stats(id, kind)
	for i in mine.size():
		var s: Array = mine[i]
		var diff := 0.0 if old.is_empty() else float(s[1]) - float(old[i][1])
		var same := absf(diff) < 0.001
		var c := Color("b89f84") if same else UiSkin.updown(diff)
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
	elif not _plain(id):
		if _worn() == id:
			kids.append(UiSkin.lab("You hold a found one of these", UiSkin.DIM))
		elif _table().has(_worn()):
			kids.append(UiSkin.lab("White marks show your %s" % String(_table()[_worn()]["title"]).to_lower(), UiSkin.DIM))
		kids.append(act("Use the plain one" if _worn() == id else "Use it", func() -> void: ui.cmd("equip", {"id": id}), func() -> float: return -1.0, func() -> String: return ""))
	elif tab != "armor":
		_hone_row(kids, id)
	if tab == "guns" and _plain(id):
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
			return first([("" if has else ("This step takes an armory, and that opens in chapter %d" % ui.facts.locked("armory") if ui.facts.locked("armory") > 0 else "Build an armory to go further")), short_goods(c["needs"]), short_of(c["cash"])]), "warn"))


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


# ---- things with traits ----

func _items() -> void:
	var list := ui.facts.items()
	if list.is_empty():
		empty("bag", "Nothing here yet. Bosses, elites and chests in the Rift drop weapons with traits, and each trait changes how you fight.")
		return
	list = list.duplicate()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return [ui.facts.in_hand(b), UiFacts.tier(b), int(b["id"])] < [ui.facts.in_hand(a), UiFacts.tier(a), int(a["id"])])
	if ui.facts.item(item).is_empty():
		item = int(list[0]["id"])
		_sure = 0
		_swap = -1
	body.add_child(UiSkin.row([UiSkin.grow("Better ones have more traits", UiSkin.DIM), UiSkin.lab("%d of %d" % [list.size(), ui.facts.items_most()], UiSkin.AMBER if list.size() >= ui.facts.items_most() - 2 else UiSkin.DIM, 14, true)]))
	for i: Dictionary in list:
		_item_line(i)
	_item(ui.facts.item(item))


func _item_line(i: Dictionary) -> void:
	var id := int(i["id"])
	var col := UiFacts.TIER_COL[UiFacts.tier(i)]
	var names: Array[String] = []
	for t: String in i.get("traits", []):
		names.append(String(ui.facts.trait_of(t)["title"]))
	var v := UiSkin.col([UiSkin.grow(ui.facts.title(i), col, 15, true), UiSkin.grow(", ".join(names), UiSkin.DIM)], 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var kids: Array = [UiSkin.icon("gear_" + String(i["base"]), 34), v]
	if ui.facts.in_hand(i):
		kids.append(UiSkin.lab("In use", UiSkin.BONE, 14, true))
	else:
		kids.append(UiSkin.lab(UiFacts.TIERS[UiFacts.tier(i)], col))
	var l := UiW.Line.new(kids, func() -> void:
		item = id
		_sure = 0
		_swap = -1
		_redo_soon(), 10, 2)
	l.on = item == id
	body.add_child(l)


func _item(i: Dictionary) -> void:
	var id := int(i["id"])
	var base := String(i["base"])
	var gun := UiFacts.is_gun(i)
	var kind := "guns" if gun else "melee"
	var col := UiFacts.TIER_COL[UiFacts.tier(i)]
	var held := _worn(kind)
	var kids: Array = [UiSkin.row([UiSkin.icon("gear_" + base, 48), words(ui.facts.title(i), "%s %s" % [UiFacts.TIERS[UiFacts.tier(i)], "gun" if gun else "weapon"] + ("" if _hone(base) == 0 else ", honed +%d" % _hone(base)), col)], 10)]
	var slots: Array = i.get("traits", [])
	for n in slots.size():
		kids.append(_trait_row(i, n))
	if gun and not slots.is_empty():
		kids.append(UiSkin.lab(Gear.GUN_NOTE, UiSkin.DIM, 13))
	if _swap >= 0 and _swap < slots.size():
		var cost: Dictionary = ui.facts.reroll_cost(i)
		kids.append(UiSkin.rule())
		kids.append(UiSkin.para("Swap \"%s\" for a random other trait? You can't get it back." % ui.facts.trait_of(slots[_swap])["title"], UiSkin.TEXT, 15))
		kids.append(needs(cost))
		var yes := UiW.Btn.new("Swap it", func() -> void:
			ui.cmd("item_reroll", {"id": id, "slot": _swap})
			_swap = -1
			_redo_soon(), "magic").big(0, 42, 15).wide()
		live(func() -> void: yes.put("Swap it", short_goods(cost)))
		kids.append(UiSkin.row([yes, UiW.Btn.new("Keep it", func() -> void:
			_swap = -1
			_redo_soon()).big(0, 42, 15).wide()], 8))
		foot.add_child(UiSkin.card(kids, 8, col.darkened(0.5)))
		return
	if held != "" and held != base:
		kids.append(_compare(base, kind))          # the white marks are what you hold, as on the other tabs
	elif held == "":
		kids.append(_compare(base, kind))
	else:
		kids.append(UiSkin.lab("You are holding this one" if ui.facts.in_hand(i) else "Hits as hard as the one you hold. The traits are the difference", UiSkin.DIM))
	if _sure == id:
		kids.append(UiSkin.rule())
		kids.append(UiSkin.para("Break it up for %d essence? It is gone for good." % ui.facts.scrap_gives(i), UiSkin.TEXT, 15))
		kids.append(UiSkin.row([UiW.Btn.new("Break it up", func() -> void:
			_sure = 0
			ui.cmd("item_scrap", {"id": id}), "bad").big(0, 42, 15).wide(), UiW.Btn.new("Keep it", func() -> void:
			_sure = 0
			_redo_soon()).big(0, 42, 15).wide()], 8))
	else:
		var on := ui.facts.in_hand(i)
		var use := UiW.Btn.new("Put it away" if on else "Use it", func() -> void: ui.cmd("item_equip", {"id": id}), "" if on else "go").big(200)
		kids.append(UiSkin.row([UiW.Btn.new("Scrap...", func() -> void:
			_sure = id
			_redo_soon(), "", "Use something else first" if on else "").big(110, 44, 14), UiSkin.grow(""), use], 8))
	foot.add_child(UiSkin.card(kids, 8, col.darkened(0.5)))


func _trait_row(i: Dictionary, n: int) -> Control:
	var t := ui.facts.trait_of(i["traits"][n])
	var v := UiSkin.col([UiSkin.lab(t["title"], UiSkin.TEXT, 14, true), UiSkin.para(t["about"])], 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return UiSkin.row([UiSkin.icon("trait_" + String(i["traits"][n]), 28), v, UiW.Btn.new("Swap...", func() -> void:
		_swap = n
		_sure = 0
		_redo_soon())], 10)


# ---- the kit: six carried items that make your class ----

func _carried() -> Array:
	var k: Variant = ui.my().get("kit", [])
	return k if k is Array else []


## Why nothing can be taken here, "" when you stand where a pile is.
func _kit_far() -> String:
	return "" if ui.venture.kit_place()[0] != "" else "Items are handed out at headquarters and at the siege camp"


## "2 more blade items make you a Swordsman"
func _kit_next(n: Dictionary) -> String:
	var best := ""
	for f: String in Gear.FAMILIES:
		if int(n.get(f, 0)) > int(n.get(best, 0)):
			best = f
	if best == "":
		return "Four items of one family make you a class. Two already wake its first trick."
	var have := int(n[best])
	var name_ := String(Gear.FAMILIES[best]["title"])
	var kind := {"blade": "blade", "gun": "gun", "blast": "blast"}.get(best, best) as String
	if have >= 4:
		return "Both %s tricks are yours." % kind
	var miss := 4 - have
	var s := "%d more %s item%s make%s you %s %s." % [miss, kind, "" if miss == 1 else "s", "s" if miss == 1 else "", "an" if name_.left(1) in ["A", "E", "I", "O", "U"] else "a", name_]
	return s if have >= 2 else "%d more for its first trick. %s" % [2 - have, s]


## A game saved before classes were picked at the start: opens Gear on the question, once. main.gd calls it when the game has loaded.
## After that the question waits on the Class tab until it is answered, and never comes up by itself again.
static func ask_once(ui_: UiRoot) -> bool:
	var p := ui_.my()
	if not ui_.together() or ui_.practice or p.is_empty() or p.has("pick"):
		return false
	ui_.open("gear", "kit")
	ui_.cmd("klass_pick", {"id": "later"})
	return true


## The question itself: three classes with what each gives, or keep what you have. Short enough to fit without scrolling.
func _ask() -> void:
	pinned.add_child(UiSkin.row([UiW.Glyph.new("people", 22, UiSkin.BONE), words("Pick your class", "New since your last game. Each class gives a weapon and two of its items for free, and you keep what you hold. You are asked once.", UiSkin.BONE)], 10))
	for f: String in Gear.STARTERS:
		var s: Dictionary = Gear.STARTERS[f]
		var col: Color = FAM_COL.get(f, UiSkin.TEXT)
		var go := UiW.Btn.new("Pick %s" % Gear.FAMILIES[f].title, func() -> void: ui.cmd("klass_pick", {"id": f}), "go").big(ASK_BTN_W, 36, 14)
		go.set_meta("klass", f)
		body.add_child(UiSkin.card([
			UiSkin.row([UiW.Glyph.new(UiSiege.SIGNS.get(f, "gear"), 18, col), UiSkin.grow(String(Gear.FAMILIES[f].title), col, 16, true), go], 8),
			UiSkin.para(Gear.starter_line(f) + ".", UiSkin.TEXT),
			UiSkin.para("From the start: %s." % s.start)], 4, col.darkened(0.6)))
	var keep := UiW.Btn.new("Keep what I have", func() -> void: ui.cmd("klass_pick", {"id": Gear.PICK_KEEP}))
	keep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var later := UiSkin.para("Either way, swapping items changes your class later.")
	later.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(UiSkin.row([keep, later], 10))


func _kit() -> void:
	if ui.together() and not ui.practice and Gear.pick_open(ui.my()):      # an old save: the question comes first
		_ask()
		return
	var kit := _carried()
	var k := Gear.klass(kit)
	var n: Dictionary = k.get("n", {})
	var far := _kit_far()
	var is_ := String(k.get("title", ""))
	var part := Gear.playing(kit)        # on the way to a class: named from two items on
	pinned.add_child(UiSkin.row([UiW.Glyph.new("people", 22, UiSkin.BONE if is_ != "" else UiSkin.DIM),
		words("You are %s %s" % ["an" if is_.left(1) in ["A", "E", "I", "O", "U"] else "a", is_] if is_ != "" else ("%s, %d of 4 items" % [part.title, part.n] if part.id != "" else "No class yet"), _kit_next(n), UiSkin.BONE if is_ != "" else UiSkin.TEXT)], 10))
	# six slots
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 6:
		var id := String(kit[i]) if i < kit.size() else ""
		var d: Dictionary = Gear.KIT.get(id, {})
		var l: UiW.Btn
		if d.is_empty():
			l = UiW.Btn.new("%d   Empty" % (i + 1), Callable())
			l.add_theme_color_override("font_color", UiSkin.DEAD)
			l.add_theme_color_override("font_hover_color", UiSkin.DEAD)
			l.mouse_default_cursor_shape = Control.CURSOR_ARROW
		else:
			l = UiW.Btn.new("%d   %s" % [i + 1, d["title"]], func() -> void: ui.cmd("kit_drop", {"slot": i}))
			l.add_theme_color_override("font_color", FAM_COL.get(d["family"], UiSkin.TEXT))
			l.tooltip_text = "Click to put it back in storage"
		l.alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.clip_text = true
		l.custom_minimum_size = Vector2(0, 32)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(l)
	pinned.add_child(grid)
	var place := String(ui.venture.kit_place()[0])
	if far != "":
		pinned.add_child(note("warn", "%s. Walk there to take more. Putting one back works anywhere." % far, UiSkin.AMBER))
	else:
		pinned.add_child(note("ok", "You are at %s: take what its pile holds." % ("the camp" if place == "camp" else "headquarters"), UiSkin.BONE))
	for f: String in Gear.FAMILIES:
		_family(f, int(n.get(f, 0)), kit, far)
	body.add_child(UiTitle.gap(2))
	var go := UiW.Btn.new("Set a factory to a class item", func() -> void: ui.open("assets", "work"))
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	body.add_child(go)


## One family: how many you carry, its two tricks, and its three items with what is in stock and what the factory needs.
func _family(f: String, have: int, kit: Array, far: String) -> void:
	var fam: Dictionary = Gear.FAMILIES[f]
	var col: Color = FAM_COL.get(f, UiSkin.TEXT)
	var kids: Array = [UiSkin.row([UiW.Glyph.new(UiSiege.SIGNS.get(f, "gear"), 18, col), UiSkin.grow(String(fam["title"]), col, 16, true), UiSkin.lab("%d of 4 carried" % mini(have, 4), UiSkin.BONE if have >= 4 else UiSkin.DIM, 14, true)], 8)]
	for t: Array in [[1, "one"], [2, "two"], [4, "four"]]:
		var text := String(fam.get(t[1], ""))
		if text != "":
			var on: bool = have >= int(t[0])
			var mark := UiSkin.num("%d item%s" % [t[0], "" if t[0] == 1 else "s"], 58, UiSkin.BONE if on else UiSkin.DEAD, true)
			mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			kids.append(UiSkin.row([mark, UiSkin.para(text + ".", UiSkin.TEXT if on else UiSkin.DIM)], 8))
	for id: String in Gear.KIT:
		var d: Dictionary = Gear.KIT[id]
		if d.get("family", "") != f:
			continue
		var good := "k_" + id
		var cost: Dictionary = d.get("in", {})
		var about := String(d.get("about", ""))
		var text := UiSkin.col([UiSkin.grow(String(d["title"]), UiSkin.TEXT, 14, true)], 0)
		if about != "":
			text.add_child(UiSkin.para(about))
		text.add_child(UiSkin.para("Factory: %s" % UiSkin.goods_list(cost), UiSkin.DEAD))
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var stock := UiSkin.num("", 64, UiSkin.TEXT, true)
		var take := UiW.Btn.new("Take", func() -> void: ui.cmd("kit_take", {"id": id}), "go")
		take.custom_minimum_size.x = 64
		var held := kit.count(id)
		live(func() -> void:
			var at: Array = ui.venture.kit_place()
			var home := int(ui.me().get("stock", {}).get(good, 0))
			var got := int(at[1].get(good, 0)) if at[0] == "camp" else home
			stock.text = ("%d here" if at[0] == "camp" else "%d stored") % got if got > 0 else "None"
			stock.add_theme_color_override("font_color", UiSkin.TEXT if got > 0 else UiSkin.DEAD)
			var none := "The camp has none. Trucks bring what the factory makes" if at[0] == "camp" else "None in storage. A factory makes it from %s" % UiSkin.goods_list(cost)
			take.put("Take", first([far, none if got <= 0 else "", "Your six slots are full. Put one back first" if kit.size() >= 6 else "", "Two of one item is the most you can carry" if held >= 2 else ""])))
		var mine := UiSkin.lab("x%d" % held if held > 0 else "", col, 14, true)
		mine.custom_minimum_size.x = 22
		kids.append(UiW.Line.new([UiSkin.icon("icon_" + good, 30), text, mine, stock, take], Callable(), 8, 3))
	body.add_child(UiSkin.card(kids, 5, col.darkened(0.6)))
