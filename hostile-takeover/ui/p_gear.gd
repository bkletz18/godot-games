class_name UiGear
extends UiPanel
## Gear: pick a thing on the list; the bottom compares it with what you hold and has the one button that matters.

var pick := {}             # tab -> id
var slot := 0              # which spell key is being filled
var item := 0              # the picked thing with traits
var _sure := 0             # the item you are asked about before it is scrapped
var _changing := false     # the Class page shows the question "change class?"
var _to := ""              # the class picked in that question
var _choosing := false     # the bottom shows the special moves for the picked weapon instead of the weapon itself
var _drop := -1            # the slot you are asked about before its item goes back

const NextUp := preload("res://ui/next_up.gd")
const TABS := [["melee", "Melee"], ["guns", "Guns"], ["items", "Loot"], ["armor", "Armor"], ["spells", "Spells"], ["kit", "Kit"]]
## Together your class is the first thing here: it comes from the six items you carry (the tab's id stays "kit")
const TABS_TOGETHER := [["kit", "Class"], ["melee", "Melee"], ["guns", "Guns"], ["items", "Loot"], ["armor", "Armor"], ["spells", "Spells"]]
## The two weapon pages: of a class one is its main weapon and comes first (6.2)
static func weapon_tabs(list: Array, f: String) -> Array:
	var name_ := Gear.hands(f)
	var two := [["melee", name_[0]], ["guns", name_[1]]]
	if Gear.main_hand(f) == "gun" and f != "":
		two.reverse()
	var out: Array = []
	for t: Array in list:
		out.append(two.pop_front() if t[0] in ["melee", "guns"] else t)
	return out


const FAM_COL := {"blade": Color("d9c0a0"), "gun": Color("ffb938"), "blast": Color("ff8a4a"), "engineer": Color("cdf25a"), "medic": Color("6fe8ae"), "mage": Color("b9d8ff")}
const KINDS := {"melee": "weapon", "guns": "gun", "armor": "armor"}
const ASK_BTN_W := 196.0   # the buttons of the question an old save gets ("Pick Explosives expert" is the longest)
const RANK_SAY := ["", "From the first minute", "2 more %s items", "All 6 %s items"]      # under each rank: what it takes
const KIND_WORD := {"blade": "blade", "gun": "gun", "blast": "blast", "engineer": "engineer", "medic": "medic", "mage": "mage"}
const SLOT_H := 32.0       # one of the six slots on the Class page


func _table() -> Dictionary:
	if tab in ["melee", "guns"]:           # 6.1: the weapons of your class, and whatever an old save left in your hand
		var out := {}
		var from: Dictionary = Gear.WEAPONS if tab == "melee" else Gear.GUNS
		for id: String in from:
			if Gear.can_hold(Gear.klass_of(ui.my()), id) and (ui.together() or Gear.twin(id) == id) or id == _worn():
				out[id] = from[id]
		return out
	if tab == "spells":                      # 6.2: every class has its own
		var own := {}
		for id: String in Gear.spells_of(Gear.klass_of(ui.my())):
			own[id] = Gear.SPELLS[id]
		return own
	return {"armor": Gear.ARMOR}.get(tab, {})


## What is in your hands, or on your back. A thing with traits counts as what it was made from.
func _worn(t := tab) -> String:
	return String(ui.my().get(KINDS.get(t, ""), "")) if t not in ["melee", "guns"] else ui.facts.held(t == "guns")


## The plain one is in use, not a found one of the same kind.
func _plain(id: String) -> bool:
	return String(ui.my().get(KINDS.get(tab, ""), "")) == id and (tab == "armor" or int(ui.my().get("gun_item" if tab == "guns" else "item", 0)) == 0)


func _spells() -> Array:
	return ui.my().get("spells", Gear.spell_keys(Gear.klass_of(ui.my()), ui.me()))


func _known(id: String) -> bool:
	return int(Gear.SPELLS[id]["cost"]) == 0 or ui.me().get("known_spells", []).has(id)


func _own(id: String) -> bool:
	return ui.me().get(KINDS.get(tab, ""), "") == id or int(_table()[id]["cost"]) == 0 or ui.me()["owned_gear"].has(id)


## What the blacksmith put on the plain one of these
func _forged(id: String) -> Dictionary:
	return Gear.Forge.of(ui.me(), id)


func sig() -> String:
	var m := ui.me()
	var p := ui.my()                    # what I hold is mine, what can be held is the company's
	if tab == "kit":
		var have := {}
		for g: String in m.get("stock", {}):
			if g.begins_with("k_"):
				have[g] = int(m["stock"][g])
		var plan: Dictionary = SimSiege.make_plan(ui.state, ui.pid) if ui.together() else {}
		return str(Boons.of(p)) + "kit|%s|%s|%s|%s|%s|%s|%s|%s|%d|%s|%s" % [p.get("kit", []), have, ui.venture.kit_place()[0], ui.venture.store(), p.get("pick", "?"),
			p.get(Gear.KLASS, "?"), _changing, _to, _drop, [plan.get("fix", ""), plan.get("why", ""), plan.get("pre", "")], _change_why() == ""] + str(NextUp.list(ui).map(func(x: Dictionary) -> String: return x.text))
	if tab == "items":
		return "items|%s|%d|%d|%s|%s|%s" % [ui.facts.items(), item, _sure, p.get("item", 0), p.get("gun_item", 0), [p["weapon"], p.get("gun", ""), p.get("mastery", {})]]
	return "%s|%s|%d|%s|%s|%s|%s|%s|%s|%s|%s" % [tab, pick, slot, p["weapon"], p["armor"], p.get("gun", ""), m["owned_gear"], [m.get("forged", {}), p.get("mastery", {})], _spells(), m.get("known_spells", []), [p.get("item", 0), p.get("gun_item", 0), ui.facts.chapter(), p.get("moves", []), p.get("move_on", {}), _move_why() == "", _choosing]]


func build() -> void:
	head("gear", "Gear")
	if tab == "":
		tab = "kit" if ui.together() else "melee"
	if tab != "kit":                      # Class is a page of its own beside this one: the rest are this page's tabs
		tabs(weapon_tabs(TABS.filter(func(t: Array) -> bool: return t[0] != "kit"), Gear.klass_of(ui.my())))
	if tab == "items":
		_items()
		return
	if tab == "kit":
		_kit()
		return
	if tab == "spells":
		_slots()
	if not _table().has(pick.get(tab, "")):
		pick[tab] = _worn() if _table().has(_worn()) else (String(_spells()[0]) if tab == "spells" and not _spells().is_empty() and _table().has(_spells()[0]) else _table().keys()[0])
	for id: String in _table():
		_line(id)
	if tab == "guns":                      # the guns come first: the part under them is tall, and little of this list shows at once
		if Gear.free_ammo(ui.my()):
			body.add_child(UiSkin.para("Your main weapon needs no ammo. Reload with %s. Change hands with %s." % [UiSkin.key("reload"), UiSkin.key("swap")]))
		else:
			body.add_child(UiSkin.para("Swap to your gun with %s, then shoot with %s. Reload with %s." % [UiSkin.key("swap"), UiSkin.key("attack"), UiSkin.key("reload")]))
			_ammo()
	if _choosing and ui.together() and tab in ["melee", "guns"] and _own(pick[tab]):
		_specials(pick[tab])
	else:
		_detail(pick[tab])
	if tab == "melee":
		_combos()


## Why no move can be put on from here, "" at headquarters and at the siege camp
func _move_why() -> String:
	return SimHunt.can_slot(ui.state, ui.pid, ui.practice)


## The special move on the picked weapon or gun (5.9): every move that fits it, and who carries the ones you do not have yet
func _specials(id: String) -> void:
	var me := ui.my()
	var now := Fighter.Specials.on(me, id)
	var back := UiW.Btn.new("Back", func() -> void:
		_choosing = false
		_redo_soon(), "tab")
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var rows: Array = [UiSkin.row([UiSkin.icon("gear_" + id, 40), words("Special move", "%s at two or three marks of charge. For your %s." % [UiSkin.key("heavy"), String(_table()[id]["title"]).to_lower()]), back], 10)]
	for m: String in Fighter.Specials.MOVES:
		if not Fighter.Specials.fits(m, id):
			continue
		var mine := Fighter.Specials.owns(me, m)
		var d: Dictionary = Fighter.Specials.MOVES[m]
		var about := UiSkin.para(String(d["about"]) if mine else "Beat the %s to win it" % Fighter.Specials.carrier(m))
		var v := UiSkin.col([UiSkin.lab(d["title"], UiSkin.TEXT if mine else UiSkin.DIM, 15, true), about], 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var kids: Array = [UiW.Glyph.new(String(d["sign"]) if mine else "locked", 24, Fighter.Specials.color(m) if mine else UiSkin.DEAD), v]
		if m == now:
			kids.append(UiSkin.lab("In use", UiSkin.BONE, 14, true))
		elif mine:
			var b := UiW.Btn.new("Put on", func() -> void: ui.cmd("special_set", {"on": id, "id": m}), "go")
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b.set_meta("special", m)
			live(func() -> void: b.put("Put on", _move_why()))
			kids.append(b)
		rows.append(UiSkin.rule())
		rows.append(UiSkin.row(kids, 10))
	foot.add_child(UiSkin.card(rows, 8))


## How to press every combo, in the words of your own keys.
func _combos() -> void:
	var hit := UiSkin.key("attack")
	var big := UiSkin.key("heavy")
	body.add_child(UiSkin.head("Combos, with any weapon"))
	var rows: Array = [["Combo", "%s, three times" % hit, "The third blow is the hard one"], ["Heavy", big, "A different big attack for every weapon"],
			["Rush", "%s right after a roll, or while running" % hit, "Closes the distance"], ["Counter", "%s right after a parry" % hit, "Fast, and costs almost no stamina"],
			["Flash", "%s right after a kill or perfect parry" % hit, "Takes you to an enemy up to 10 m away"]]
	if ui.together():
		rows.append(["Load", "Hit with your blade", "Each hit puts a bullet back in your gun"])
		rows.append(["Swap", "%s right after a hit" % UiSkin.key("swap"), "Gives %d stamina, once every %d seconds" % [int(Fighter.SWAP_STA), int(Fighter.SWAP_WAIT)]])
	for m: Array in rows:
		body.add_child(UiW.Line.new([UiSkin.num(m[0], 74, UiSkin.BONE, true), UiTarget._pair(m[1], m[2])], Callable(), 12, 3))
	body.add_child(UiSkin.para("Hits build charge, up to three marks. A heavy attack spends it all, and each mark makes the blow bigger."))
	if ui.together():
		body.add_child(UiSkin.para("With a won special move on your weapon, level two and three give that move."))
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
		elif _quest(id):
			state_.text = "Quest"
		else:
			price = true
	elif _plain(id):
		state_.text = "In use"
		state_.add_theme_color_override("font_color", UiSkin.BONE)
	elif _own(id):
		state_.text = "Yours"
	elif _quest(id):
		state_.text = "Quest"
	else:
		price = true
	if price:
		live(func() -> void:
			state_.text = Defs.fmt(d["cost"])
			state_.add_theme_color_override("font_color", UiSkin.DEAD if _why(d) != "" else UiSkin.TEXT))
	var kids: Array = [UiSkin.icon(("spell_" if tab == "spells" else "gear_") + id, 32), UiSkin.grow(d["title"], UiSkin.TEXT, 15, true)]
	if tab in ["melee", "guns"]:
		for a: String in _forged(id):
			kids.append(UiW.Glyph.new(String(Gear.Forge.ABILITIES[a].sign), 18, Gear.Forge.ABILITIES[a].color))
	if price and int(d.get("relic", 0)) > int(ui.me()["relics"]):
		kids.append(UiW.Glyph.new("locked", 16, UiSkin.DEAD))
	kids.append(state_)
	var l := UiW.Line.new(kids, func() -> void:
		pick[tab] = id
		_redo_soon(), 10, 2)
	l.custom_minimum_size.y = 38
	l.on = pick[tab] == id
	body.add_child(l)


## Nobody can make this one or teach it: it is what a quest in the town pays
func _quest(id: String) -> bool:
	return ui.together() and Town.only_from(id) != ""


func _why(d: Dictionary) -> String:
	var miss := int(d.get("relic", 0)) - int(ui.me()["relics"])
	return first(["Beat a boss to get %s" % ("a relic" if miss == 1 else "%d relics" % miss) if miss > 0 else "", short_goods(d["needs"]), short_of(d["cost"])])


## name, value, best there is, unit text, lower is better
## it: the found one of this kind, {} for the plain one
func _stats(id: String, kind := tab, it := {}) -> Array:
	var d: Dictionary = {"melee": Gear.WEAPONS, "guns": Gear.GUNS, "armor": Gear.ARMOR}[kind][id]
	var up := Gear.Forge.worth(Gear.Forge.of(ui.me(), id, it)) + Gear.own_part(Gear.klass_of(ui.my()), id)
	match kind:
		"melee": return [["Damage", float(d["dmg"]) * up, 60.0, "%d"], ["Speed", float(d["speed"]) * 100.0, 170.0, "%d%%"], ["Reach", d["reach"], 4.2, "%.1f m"], ["Breaks guard", d["posture"], 32.0, "%d"]]
		"guns": return [["Damage", float(d["dmg"]) * int(d["shots"]) * up, 90.0, "%d"], ["Rate of fire", 1.0 / float(d["wait"]), 3.2, "%.1f"], ["Range", d["range"], 28.0, "%d m"], ["Magazine", d["mag"], 9.0, "%d"], ["Breaks guard", int(d["posture"]) * int(d["shots"]), 52.0, "%d"]]
	return [["Damage blocked", float(d["guard"]) * 100.0, 40.0, "%d%%"], ["Extra health", d["hp"], 60.0, "+%d"]]


func _compare(id: String, kind := tab, it := {}) -> Control:
	var g := GridContainer.new()
	g.columns = 3 if kind == "guns" else 2
	g.add_theme_constant_override("h_separation", 22)
	g.add_theme_constant_override("v_separation", 7)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var worn := _worn(kind)
	var old := _stats(worn, kind, Gear.item_of(ui.me(), int(ui.my().get("gun_item" if kind == "guns" else "item", 0))) if kind != "armor" else {}) if worn != "" and worn != id else []
	var mine := _stats(id, kind, it)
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
	if tab == "guns" and _plain(id):
		var away := UiW.Btn.new("Put away", func() -> void: ui.cmd("equip", {"id": id}), "tab")
		away.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		kids[0].add_child(away)
	if tab == "spells":
		kids.append(UiSkin.lab("Costs %d mana" % roundi(Gear.mana_cost(ui.my().get("skills", {}), id)), Color("9aa3ff"), 14, true))
		if not _known(id) and _quest(id):
			kids.append(note("todo", Town.ONLY, UiSkin.AMBER))
		elif not _known(id):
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
	if Gear.ATTACKS.has(id):
		for i in 2:                       # 6.3: every item has its own two attacks
			kids.append(UiSkin.row([UiSkin.lab(UiSkin.key(["attack", "heavy"][i]), UiSkin.AMBER, 14, true), UiSkin.grow(Gear.ATTACKS[id][i], UiSkin.TEXT, 14)], 8))
	kids.append(_compare(id))
	if tab in ["melee", "guns"] and _own(id):
		kids.append(_forged_row(_forged(id)))
		_signature_row(kids, id)
	if ui.together() and tab in ["melee", "guns"] and _own(id):      # 5.9: which special move it holds; "Change" shows the choice
		var m := Fighter.Specials.on(ui.my(), id)
		kids.append(UiSkin.row([UiW.Glyph.new(String(Fighter.Specials.MOVES[m].sign), 18, Fighter.Specials.color(m)), UiSkin.grow("Special move: %s" % Fighter.Specials.title(m), UiSkin.TEXT, 14, true),
			UiW.Btn.new("Change", func() -> void:
				_choosing = true
				_redo_soon(), "tab")], 8))
	if not _own(id) and _quest(id):
		kids.append(note("todo", Town.ONLY, UiSkin.AMBER))
	elif not _own(id):
		if not d["needs"].is_empty():
			kids.append(needs(d["needs"]))
		kids.append(act("Make it", func() -> void: ui.cmd("gear", {"id": id}), func() -> float: return float(d["cost"]), func() -> String: return _why(d)))
	elif not _plain(id):
		if _worn() == id:
			kids.append(UiSkin.lab("You hold a found one of these", UiSkin.DIM))
		elif _table().has(_worn()):
			kids.append(UiSkin.lab("White marks show your %s" % String(_table()[_worn()]["title"]).to_lower(), UiSkin.DIM))
		kids.append(act("Use the plain one" if _worn() == id else "Use it", func() -> void: ui.cmd("equip", {"id": id}), func() -> float: return -1.0, func() -> String: return ""))
	foot.add_child(UiSkin.card(kids, 8))


## What the blacksmith put on it, or where he is found
func _forged_row(mine: Dictionary) -> Control:
	var none := mine.is_empty()
	return UiSkin.row([UiW.Glyph.new("make", 18, UiSkin.DIM if none else UiSkin.AMBER), UiSkin.grow(("The blacksmith in the town adds abilities to it" if SimTown.open(ui.state) else "Abilities for it come with the town's blacksmith") if none else "Forged: %s" % Gear.Forge.line(mine), UiSkin.DIM if none else UiSkin.TEXT, 14, not none)], 8)


## The ability only this weapon has, or how far you are with earning it
func _signature_row(kids: Array, id: String) -> void:
	if not Gear.Signature.has(id):
		return
	var b := Gear.Signature.book(ui.my(), id)
	var at: int = b[0]
	var line := "%s, %s" % [Gear.Signature.ALL[id].title, String(Gear.Signature.NAMES[at]).to_lower()]
	if at < Gear.Signature.MOST:
		line += ". %s: %d of %d" % [Gear.Signature.task(id, at), mini(b[1], Gear.Signature.need(id, at)), Gear.Signature.need(id, at)]
	kids.append(UiSkin.row([UiW.Glyph.new("star" if at > 0 else "star_off", 18, UiSkin.AMBER if at > 0 else UiSkin.DIM), UiSkin.para(line, UiSkin.TEXT if at > 0 else UiSkin.DIM, 14)], 8))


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
	var kids: Array = [UiSkin.row([UiSkin.icon("gear_" + base, 48), words(ui.facts.title(i), "%s %s" % [UiFacts.TIERS[UiFacts.tier(i)], "gun" if gun else "weapon"], col)], 10)]
	var slots: Array = i.get("traits", [])
	for n in slots.size():
		kids.append(_trait_row(i, n))
	if gun and not slots.is_empty():
		kids.append(UiSkin.lab(Gear.GUN_NOTE, UiSkin.DIM, 13))
	kids.append(_forged_row(Gear.Forge.of(ui.me(), base, i)))
	_signature_row(kids, base)
	if held != "" and held != base:
		kids.append(_compare(base, kind, i))          # the white marks are what you hold, as on the other tabs
	elif held == "":
		kids.append(_compare(base, kind, i))
	else:
		kids.append(UiSkin.lab("You are holding this one" if ui.facts.in_hand(i) else "The same kind as the one you hold. Traits and forging are the difference", UiSkin.DIM))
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
		if not on and not Gear.can_hold(Gear.klass_of(ui.my()), base):      # 6.1
			use.put("Use it", "Only %s can use this" % Gear.a_klass(Gear.made_for(base)))
		kids.append(UiSkin.row([UiW.Btn.new("Scrap...", func() -> void:
			_sure = id
			_redo_soon(), "", "Use something else first" if on else "").big(110, 44, 14), UiSkin.grow(""), use], 8))
	foot.add_child(UiSkin.card(kids, 8, col.darkened(0.5)))


func _trait_row(i: Dictionary, n: int) -> Control:
	var t := ui.facts.trait_of(i["traits"][n])
	var v := UiSkin.col([UiSkin.lab(t["title"], UiSkin.TEXT, 14, true), UiSkin.para(t["about"])], 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return UiSkin.row([UiSkin.icon("trait_" + String(i["traits"][n]), 28), v], 10)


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
	var later := UiSkin.para("Either way, you can change class later at headquarters.")
	later.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(UiSkin.row([keep, later], 10))


# ---- the Class page (5.7): your class, its three ranks, ONE next item ----

func opened() -> void:
	_changing = false
	_choosing = false
	_drop = -1


## Why the class can't be changed from here, "" at headquarters (and anywhere in a practice fight).
func _change_why() -> String:
	return SimSiege.can_change(ui.state, ui.pid, ui.practice)


func _kit() -> void:
	if not ui.together():
		_kit_versus()
		return
	if not ui.practice and Gear.pick_open(ui.my()):      # an old save: the question comes first
		_ask()
		return
	var me := ui.my()
	var st := Gear.standing(me)
	var f := String(st.id)
	if _changing or f == "":
		_change(f)
		return
	var col: Color = FAM_COL.get(f, UiSkin.TEXT)
	var kit := _carried()
	var word := String(KIND_WORD.get(f, f))
	# who you are, and the way to another class
	var line := "All three ranks are yours" if int(st.next) == 0 else "%d more item%s unlock%s %s" % [int(st.miss), "" if int(st.miss) == 1 else "s", "s" if int(st.miss) == 1 else "",
		"your next power" if int(st.rank) > 0 else "your first power"]
	var swap := UiW.Btn.new("Change class", func() -> void:
		_changing = true
		_to = ""
		_redo_soon())
	swap.set_meta("change", true)
	swap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	live(func() -> void: swap.put("Change class", _change_why()))
	pinned.add_child(UiSkin.row([UiW.Glyph.new(UiSiege.SIGNS.get(f, "people"), 24, col), words("You are %s" % Gear.a_klass(f), line + "." + _who(String(ui.my().get("ceo", ""))), UiSkin.BONE), swap], 10))
	_drop_ask(st, kit)
	_stronger()
	# the three ranks, on one card
	var rows: Array = []
	for r in [1, 2, 3]:
		var mine: bool = int(st.rank) >= r
		var next: bool = int(st.next) == r
		var tag := "yours" if mine else ("next" if next else "later")
		var takes := String(RANK_SAY[r]) % word if r > 1 else String(RANK_SAY[r])
		if next:
			takes = "%d more %s item%s" % [int(st.miss), word, "" if int(st.miss) == 1 else "s"]
		elif mine and r > 1:
			takes = "Unlocked"
		var head_ := UiSkin.row([UiSkin.lab("Rank %d" % r, UiSkin.BONE if mine or next else UiSkin.DIM, 15, true), UiSkin.lab(tag, UiSkin.BONE if mine else (UiSkin.AMBER if next else UiSkin.DEAD), 13, true),
			UiSkin.grow(""), UiSkin.lab(takes, UiSkin.AMBER if next else (UiSkin.DIM if mine else UiSkin.DEAD), 13)], 8)
		var one := UiSkin.col([head_, UiSkin.para(Gear.rank_text(f, r) + ".", UiSkin.TEXT if mine or next else UiSkin.DIM, 13)], 0)
		one.set_meta("rank", r)
		if r > 1:
			rows.append(UiSkin.rule())
		rows.append(one)
	body.add_child(UiSkin.card(rows, 4))
	_next_item(me, st, kit)
	_slots6(me, st, kit)
	_lasting()
	_others(kit)


## The short answer to "how do I get stronger?" (ui/next_up.gd): at most three things that can be done now
func _stronger() -> void:
	var list: Array = NextUp.list(ui)
	if list.is_empty():
		return
	var rows: Array = [UiSkin.head("Get stronger next")]
	for x: Dictionary in list:
		var text := UiSkin.col([UiSkin.grow(String(x.text), UiSkin.TEXT, 15, true), UiSkin.para(String(x.why), UiSkin.DIM, 13)], 0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var kids: Array = [UiW.Glyph.new(String(x.icon), 22, UiSkin.AMBER), text]
		if (x.go as Callable).is_valid():
			var b := UiW.Btn.new("Show me", x.go)
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b.set_meta("next_up", x.id)
			kids.append(b)
		rows.append(UiSkin.row(kids, 10))
	body.add_child(UiSkin.card(rows, 6))


## What I keep for the rest of the game: from the town (data/boons.gd). Best first.
func _lasting() -> void:
	var list := Boons.of(ui.my()).duplicate()
	if list.is_empty():
		return
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.tier) > int(b.tier))
	body.add_child(UiSkin.head("Yours for the rest of the game"))
	for b: Dictionary in list:
		var d := Boons.row(b)
		if d.is_empty():
			continue
		var text := UiSkin.col([UiSkin.grow(String(d["title"]), Boons.COLORS[int(b.tier)].lightened(0.15), 15, true), UiSkin.para(String(d["about"]))], 0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var l := UiW.Line.new([UiSkin.icon(String(d["icon"]), 32), text, UiSkin.lab(Boons.TIERS[int(b.tier)], Boons.COLORS[int(b.tier)], 13, true)], Callable(), 8, 3)
		l.set_meta("boon", b.id)
		body.add_child(l)


## The one next item: what it gives, what it costs, and the one button.
func _next_item(me: Dictionary, st: Dictionary, kit: Array) -> void:
	var plan: Dictionary = SimSiege.make_plan(ui.state, ui.pid)
	var id := String(plan.id)
	if id == "":
		body.add_child(note("ok", "You carry all six items of your class. There is nothing left to make.", UiSkin.BONE))
		return
	var d: Dictionary = Gear.KIT[id]
	var good := "k_" + id
	var cost: Dictionary = d.get("in", {})
	var parts: Array[String] = []
	for g: String in cost:
		parts.append("%d %s. You have %d" % [int(cost[g]), UiSkin.good(g).to_lower(), int(plan.have.get(g, 0))])
	var price := "Costs %s. Takes %d s in a factory" % [". ".join(parts), roundi(Defs.KIT_TIME)]
	var text := UiSkin.col([UiSkin.lab("Next: make %s %s" % ["an" if String(d.title).left(1) in ["A", "E", "I", "O", "U"] else "a", d.title], UiSkin.BONE, 16, true),
		UiSkin.para(("It gives you %s" % d.about) if String(d.about).begins_with("+") else String(d.about), UiSkin.TEXT, 13)], 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pay := UiSkin.para(price, UiSkin.DIM, 13)
	pay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fix := String(plan.fix)
	var go: UiW.Btn
	if fix == "take":                     # it is made: the button takes it, or says where
		go = UiW.Btn.new("Take it", func() -> void: ui.cmd("kit_take", {"id": id}), "go").big(132, 40, 16)
		live(func() -> void:
			var at: Array = ui.venture.kit_place()
			var here := int(at[1].get(good, 0)) if at[0] != "" else 0
			go.put("Take it", first([_kit_far(), "It is in the other pile. Trucks bring it to the camp" if at[0] == "camp" and here <= 0 else ("It is at the siege camp" if here <= 0 else ""),
				"Your six slots are full. Put one back first" if kit.size() >= 6 else ""])))
	else:
		go = UiW.Btn.new("Make this", func() -> void: _make_this(), "go").big(132, 40, 16)
		if fix == "wait":
			go.put("Being made", String(plan.why))
	go.set_meta("make", id)
	var kids: Array = [UiSkin.row([UiSkin.icon("icon_" + good, 30), text], 10), UiSkin.row([pay, go], 10)]
	var why := String(plan.why)
	if plan.has("pre"):
		why = "The factory makes %d %s first. That takes a little longer" % [int(plan.pre_n), UiSkin.good(String(plan.pre)).to_lower()]
	if why != "":
		kids.append(note("ok" if fix == "take" else "info", why + ".", UiSkin.BONE if fix == "take" else UiSkin.AMBER))
	var card := UiSkin.card(kids, 4, UiSkin.BLOOD.darkened(0.2))
	card.set_meta("next", id)
	body.add_child(card)


## "Make this": sets a factory to the item, or says what is missing and opens the place that fixes it.
func _make_this() -> void:
	var plan: Dictionary = SimSiege.make_plan(ui.state, ui.pid)
	match String(plan.fix):
		"build":
			ui.show_reply(String(plan.why))
			ui.open("build", "make")
		"goods":
			ui.show_reply(String(plan.why) + ". Buy it on the Market, or make it")
			ui.open("market")
		_:
			ui.cmd("klass_make", {})


## Six slots: what you carry, where the next item goes, and what is still empty. A click on an item asks before it goes back.
func _slots6(me: Dictionary, st: Dictionary, kit: Array) -> void:
	var f := String(st.id)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var next_at := kit.size() if Gear.next_item(me) != "" else -1
	for i in 6:
		var id := String(kit[i]) if i < kit.size() else ""
		var d: Dictionary = Gear.KIT.get(id, {})
		var l: UiW.Btn
		if d.is_empty():
			l = UiW.Btn.new("Next item" if i == next_at else "Empty", Callable(), "on" if i == next_at else "")
			for k: String in ["font_color", "font_hover_color", "font_pressed_color"]:
				l.add_theme_color_override(k, UiSkin.BONE if i == next_at else UiSkin.DEAD)
			l.mouse_default_cursor_shape = Control.CURSOR_ARROW
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			l = UiW.Btn.new(String(d["title"]), func() -> void:
				_drop = i
				scroll.scroll_vertical = 0      # the question is at the top
				_redo_soon(), "on" if _drop == i else "")
			var own: bool = d["family"] == f
			for k: String in ["font_color", "font_hover_color", "font_pressed_color"]:
				l.add_theme_color_override(k, FAM_COL.get(d["family"], UiSkin.TEXT) if own else UiSkin.DIM)
			l.tooltip_text = String(d["about"]) + ("" if own else ". Another class's item: its bonus counts, its powers do not")
			live(func() -> void: l.put(String(d["title"]), _kit_far()))
			l.set_meta("slot", i)
		l.clip_text = true
		l.custom_minimum_size = Vector2(0, SLOT_H)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(l)
	body.add_child(grid)


## The question before an item goes back, on top of the page where it is seen. Asked first: one click never loses an item.
func _drop_ask(st: Dictionary, kit: Array) -> void:
	var f := String(st.id)
	if not (_drop >= 0 and _drop < kit.size() and Gear.KIT.has(kit[_drop]) and _kit_far() == ""):
		_drop = -1
		return
	var d: Dictionary = Gear.KIT[kit[_drop]]
	var own: bool = d["family"] == f
	var after := Gear.rank_for(int(st.n) - 1) if own else int(st.rank)
	var what := "Put your %s back into storage?" % d["title"]
	var cost := "You drop from rank %d to rank %d until you take one again" % [int(st.rank), after] if after < int(st.rank) else "Your rank stays the same"
	var slot := _drop
	var yes := UiW.Btn.new("Put it back", func() -> void:
		ui.cmd("kit_drop", {"slot": slot})
		_drop = -1
		_redo_soon(), "warn")
	yes.set_meta("drop_yes", true)
	var no := UiW.Btn.new("Keep it", func() -> void:
		_drop = -1
		_redo_soon())
	body.add_child(UiSkin.card([UiSkin.para(what, UiSkin.AMBER, 15), UiSkin.para(cost + "."), UiSkin.row([UiSkin.grow(""), yes, no], 8)], 4, UiSkin.AMBER.darkened(0.5)))


## Under the page: what else the pile here holds, for a second copy or another class's bonus. Plain buttons: the one that matters is above.
func _others(kit: Array) -> void:
	var far := _kit_far()
	var at: Array = ui.venture.kit_place()
	var next_ := Gear.next_item(ui.my())
	var rows := 0
	var mine := Gear.klass_of(ui.my())
	for id: String in Gear.KIT:
		var good := "k_" + id
		var got := int(at[1].get(good, 0)) if at[0] != "" else int(ui.me().get("stock", {}).get(good, 0))
		if got <= 0 or id == next_:
			continue
		var d: Dictionary = Gear.KIT[id]
		if rows == 0:
			body.add_child(UiSkin.head("Also in %s" % ("the camp's pile" if at[0] == "camp" else "storage")))
		rows += 1
		var own: bool = d["family"] == mine
		var text := UiSkin.col([UiSkin.grow(String(d["title"]), FAM_COL.get(d["family"], UiSkin.TEXT) if own else UiSkin.TEXT, 14, true),
			UiSkin.para(String(d["about"]) + ("" if own else ". %s item: the bonus counts, its powers do not" % Gear.FAMILIES[d["family"]].title))], 0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var take := UiW.Btn.new("Take", func() -> void: ui.cmd("kit_take", {"id": id}))
		take.custom_minimum_size.x = 64
		take.put("Take", first([far, "Your six slots are full. Put one back first" if kit.size() >= 6 else "", "Two of one item is the most you can carry" if kit.count(id) >= 2 else ""]))
		body.add_child(UiW.Line.new([UiSkin.icon("icon_" + good, 28), text, UiSkin.num("%d" % got, 28, UiSkin.TEXT, true), take], Callable(), 8, 3))
	if far != "":
		body.add_child(note("info", "%s." % far))


## " The Lawyer: Insurance costs half as much." The character behind a class and what it gives the company.
static func _who(ceo: String) -> String:
	return " %s: %s." % [Defs.CEOS[ceo].title, Defs.CEOS[ceo].about.get_slice(", and you start", 0)] if Defs.CEOS.has(ceo) else ""


## The question before a class is changed (and the pick for a seat that has no class yet). One wax button: the change itself.
func _change(now: String) -> void:
	var why := _change_why()
	var others: Array = Gear.STARTERS.keys().filter(func(k: String) -> bool: return k != now)
	if _to == "" or _to == now or not Gear.STARTERS.has(_to):
		_to = String(others[0])
	var head_ := "Change class?" if now != "" else "Pick your class"
	var about := "It is free. Your %s items go into storage and stay there for you. You keep your weapons, your level and your skill points, spent in the same places of the new class's tree. Your character changes with it." % String(KIND_WORD.get(now, now)) if now != "" \
		else "Your class is yours for good. Items you make in your factory unlock its stronger powers."
	pinned.add_child(UiSkin.row([UiW.Glyph.new("people", 24, UiSkin.BONE), words(head_, about, UiSkin.BONE)], 10))
	for k: String in others:
		var s: Dictionary = Gear.STARTERS[k]
		var col: Color = FAM_COL.get(k, UiSkin.TEXT)
		var on: bool = k == _to
		var had: bool = k in ui.my().get("had", [])
		var gets := "Its starting items wait in storage for you" if had else "You get: %s" % Gear.starter_line(k)
		var text := UiSkin.col([UiSkin.grow(String(Gear.FAMILIES[k].title), col, 16, true), UiSkin.para(String(s.play) + ". " + Gear.rank_text(k, 1) + ".", UiSkin.TEXT), UiSkin.para(gets + "." + _who(Gear.character(k)))], 1)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var c := UiW.Line.new([UiW.Glyph.new(UiSiege.SIGNS.get(k, "gear"), 22, col), text], func() -> void:
			_to = k
			_redo_soon(), 10, 6)
		c.on = on
		c.set_meta("klass", k)
		body.add_child(c)
	var to := _to
	var go := UiW.Btn.new("Become %s" % Gear.a_klass(to), func() -> void:
		ui.cmd("klass_change", {"id": to})
		_changing = false
		_redo_soon(), "go").big(0, 44, 16).wide()
	go.set_meta("change_yes", to)
	live(func() -> void: go.put("Become %s" % Gear.a_klass(to), _change_why()))
	var kids: Array = [go]
	if now != "":
		var stay := UiW.Btn.new("Stay %s" % Gear.a_klass(now), func() -> void:
			_changing = false
			_redo_soon())
		stay.custom_minimum_size.y = 44
		stay.set_meta("change_no", true)
		kids.append(stay)
	foot.add_child(UiSkin.row(kids, 10))
	if why != "":
		foot.add_child(note("warn", why + ".", UiSkin.AMBER))


## Versus keeps the page it had: six slots and every family.
func _kit_versus() -> void:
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
