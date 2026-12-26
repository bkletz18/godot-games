extends UiPanel
## The blacksmith: pick a weapon on top, then an ability. The bottom says what the next level does, what it takes, and has the one button.
## Found weapons stand beside the plain ones. Their traits take places too, and a new ability can push one out.
## ui.open("forge") opens it at the blacksmith, and it closes when you walk away (UiRoot). The rules are Sim.Smith and Gear.Forge.
## No class_name on purpose: a new global name needs the project to be imported again.

const Forge := preload("res://data/forge.gd")

var item := ""             # the weapon on the anvil
var found := 0             # its number when it is a found one, 0 for the plain one
var ability := ""
var _off := false          # you are asked before an ability comes off
var _over := ""            # the trait that would make room


func opened() -> void:
	_pick("", 0)           # the one in your hand comes first again


func _pick(id: String, number: int) -> void:
	item = id
	found = number
	ability = ""
	_off = false
	_over = ""


## What can be forged, as [weapon id, number of the found one or 0]: what you hold, then the rest your class can hold and the company owns
func weapons() -> Array:
	var me := ui.my()
	var held := Gear.held(Sim.look(ui.state, ui.pid))
	var k := Gear.klass_of(me)
	var hands := [[String(held.weapon), int(me.get("item", 0))], [String(held.gun), int(me.get("gun_item", 0))]]
	if k != "" and Gear.main_hand(k) == "gun":
		hands.reverse()
	var out := []
	for one: Array in hands + ui.me().get("owned_gear", []).map(func(id: Variant) -> Array: return [String(id), 0]) \
			+ ui.me().get("items", []).map(func(it: Dictionary) -> Array: return [String(it.get("base", "")), int(it.get("id", 0))]):
		if Forge.kind(one[0]) != "" and Gear.can_hold(k, one[0]) and not one in out:
			out.append(one)
	return out


func it() -> Dictionary:
	return Gear.item_of(ui.me(), found)


func on() -> Dictionary:
	return Forge.of(ui.me(), item, it())


func _held(one: Array) -> bool:
	return one in weapons().slice(0, 2) and one[0] in Gear.held(Sim.look(ui.state, ui.pid)).values() \
		and one[1] == int(ui.my().get("gun_item" if Gear.is_gun(one[0]) else "item", 0))


func sig() -> String:
	return "%s|%d|%s|%s|%s|%s|%s|%d" % [item, found, ability, _off, _over, ui.me().get("forged", {}), weapons(), hash(ui.me().get("items", []))]


func build() -> void:
	head("make", "Blacksmith")
	var all := weapons()
	if all.is_empty():
		empty("melee", "You have no weapon to forge.")
		return
	if not [item, found] in all:
		_pick(all[0][0], all[0][1])
	var choices := Forge.choices(item)
	if not ability in choices:
		ability = String(on().keys()[0]) if not on().is_empty() else String(choices[0])
	_rack(all)
	_anvil()
	body.add_child(UiSkin.head("Abilities"))
	for a: String in choices:
		_line(a)
	_foot()


## Every weapon as a small picture
func _rack(all: Array) -> void:
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for one: Array in all:
		var thing := Gear.item_of(ui.me(), one[1])
		var n := Forge.of(ui.me(), one[0], thing).size()
		var tier := UiFacts.tier(thing) if not thing.is_empty() else -1
		var t := UiW.Tile.new("gear_" + one[0], _title(one[0]), "In hand" if _held(one) else ("%d forged" % n if n > 0 else (UiFacts.TIERS[tier] if tier >= 0 else "")), func() -> void:
			_pick(one[0], one[1])
			_redo_soon(), Vector2(84, 98))
		t.sub_col = UiSkin.BONE if _held(one) else (UiFacts.TIER_COL[tier] if tier >= 0 else UiSkin.DIM)
		t.on = one == [item, found]
		t.set_meta("forge_item", one)
		g.add_child(t)
	pinned.add_child(g)


static func _title(id: String) -> String:
	return String(Gear.WEAPONS.get(id, Gear.GUNS.get(id, {})).get("title", id))


## The picked weapon and its places: the traits it was found with, then the abilities, then what is free
func _anvil() -> void:
	var mine := on()
	var thing := it()
	var places := HFlowContainer.new()
	places.add_theme_constant_override("h_separation", 14)
	places.add_theme_constant_override("v_separation", 4)
	places.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id: String in Forge.traits(thing):
		places.add_child(UiSkin.row([UiSkin.icon("trait_" + id, 18), UiSkin.lab(ui.facts.trait_of(id)["title"], UiSkin.TEXT, 14)], 5))
	for a: String in mine:
		places.add_child(UiSkin.row([UiW.Glyph.new(String(Forge.ABILITIES[a].sign), 18, Forge.ABILITIES[a].color), UiSkin.lab("%s %d" % [Forge.ABILITIES[a].title, mine[a]], UiSkin.TEXT, 14, true)], 5))
	for i in Forge.slots(item, thing) - mine.size() - Forge.traits(thing).size():
		places.add_child(UiSkin.row([UiW.Glyph.new("plus", 14, UiSkin.DEAD), UiSkin.lab("Free place", UiSkin.DEAD, 14)], 5))
	var name := UiSkin.row([UiSkin.lab(_title(item) if thing.is_empty() else ui.facts.title(thing), UiSkin.TEXT if thing.is_empty() else UiFacts.TIER_COL[UiFacts.tier(thing)], 16, true), UiSkin.grow("")], 8)
	var more := roundi((Forge.worth(mine) - 1.0) * 100.0)
	if more > 0:
		name.add_child(UiSkin.lab("+%d%% damage" % more, UiSkin.AMBER, 14, true))
	var v := UiSkin.col([name, places], 4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pinned.add_child(UiSkin.card([UiSkin.row([UiSkin.icon("gear_" + item, 44), v], 10)], 6))


func _line(a: String) -> void:
	var d: Dictionary = Forge.ABILITIES[a]
	var lv := int(on().get(a, 0))
	var v := UiSkin.col([UiSkin.lab(d.title, UiSkin.TEXT, 15, true), UiSkin.lab(d.about, UiSkin.DIM)], 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pips := UiSkin.row([], 4)
	pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for i in Forge.MOST:
		var m := UiW.Meter.new(8, d.color, 20)
		m.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		m.put(1.0 if i < lv else 0.0)
		pips.add_child(m)
	var l := UiW.Line.new([UiW.Glyph.new(String(d.sign), 24, d.color), v, pips], func() -> void:
		ability = a
		_off = false
		_over = ""
		_redo_soon(), 10, 2)
	l.on = a == ability
	l.set_meta("ability", a)
	body.add_child(l)


## What the commands need to know which weapon it is
func _args(more: Dictionary) -> Dictionary:
	var out := {"item": found} if found != 0 else {"id": item}
	out.merge(more)
	return out


func _foot() -> void:
	var a := ability
	var id := item
	var thing := it()
	var mine := on()
	var d: Dictionary = Forge.ABILITIES[a]
	var lv := int(mine.get(a, 0))
	var kids: Array = [UiSkin.row([UiW.Glyph.new(String(d.sign), 28, d.color), words(d.title, Forge.say(a, maxi(lv, 1)) + ".")], 10)]
	if a in ["burn", "bleed", "spark", "drain", "stun", "frost"] and Gear.GUNS.has(id):
		kids.append(UiSkin.para("Bosses feel much less of it from a gun."))
	if lv < Forge.MOST:
		if lv > 0:
			kids.append(note("up", "Level %d: %s" % [lv + 1, Forge.say(a, lv + 1)], UiSkin.BONE))
		var traits := Forge.traits(thing)
		var full: bool = lv == 0 and mine.size() + traits.size() >= Forge.slots(id, thing) and not traits.is_empty()
		if full:                              # a trait has to go: which one?
			kids.append(UiSkin.lab("It takes the place of a trait, for good:", UiSkin.TEXT, 14))
			var row := UiSkin.row([], 6)
			for t: String in traits:
				var b := UiW.Btn.new(ui.facts.trait_of(t)["title"], func() -> void:
					_over = t
					_redo_soon(), "tab_on" if t == _over else "tab").wide()
				b.set_meta("over", t)
				row.add_child(b)
			kids.append(row)
		var c := Forge.cost(a, lv + 1, id, thing, full)
		var over := _over
		kids.append(needs(c.needs))
		kids.append(act("Forge it on" if lv == 0 else "Make it level %d" % (lv + 1), func() -> void: ui.cmd("forge", _args({"ability": a, "over": over})), func() -> float: return float(c.cash),
			func() -> String: return first(["Pick the trait it replaces" if full and over == "" else "", Sim.Smith.can_forge(ui.state, ui.pid, id, a, thing, over, ui.practice), short_goods(c.needs), short_of(c.cash)])))
	else:
		kids.append(note("ok", "As good as it gets", UiSkin.BONE))
	kids.append(UiSkin.lab("Every level also adds %d%% damage" % roundi(Forge.DMG * 100.0), UiSkin.DIM, 13))
	if lv > 0:
		var back := Forge.refund(a, lv, id, thing)
		var parts: PackedStringArray = []
		for g: String in back:
			parts.append("%d %s" % [back[g], UiSkin.good(g).to_lower()])
		if _off:
			kids.append(UiSkin.para("Take it off? You get %s back." % ", ".join(parts), UiSkin.TEXT, 14))
			kids.append(UiSkin.row([UiW.Btn.new("Take it off", func() -> void:
				_off = false
				ui.cmd("forge_off", _args({"ability": a})), "bad").wide(), UiW.Btn.new("Keep it", func() -> void: _ask(false)).wide()], 6))
		else:
			kids.append(UiW.Btn.new("Take it off...", func() -> void: _ask(true)))
	foot.add_child(UiSkin.card(kids, 8))


func _ask(yes: bool) -> void:
	_off = yes
	_redo_soon()
