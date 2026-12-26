extends UiPanel
## The forge: pick a weapon on top, then an ability. The bottom says what the next level does, what it takes, and has the one button.
## ui.open("forge") opens it at the blacksmith, and it closes when you walk away (UiRoot). The rules are Sim.Smith and Gear.Forge.
## No class_name on purpose: a new global name needs the project to be imported again.

const Forge := preload("res://data/forge.gd")

var item := ""             # the weapon on the anvil
var ability := ""
var _off := false          # you are asked before an ability comes off


func opened() -> void:
	_off = false
	item = ""              # the one in your hand comes first again


## What can be forged: what you hold, then everything else your class can hold and the company owns
func weapons() -> Array:
	var me := ui.my()
	var held := Gear.held(Sim.look(ui.state, ui.pid))
	var k := Gear.klass_of(me)
	var order := [String(held.gun), String(held.weapon)] if Gear.main_hand(k) == "gun" and k != "" else [String(held.weapon), String(held.gun)]
	var out := []
	for id: Variant in order + ui.me().get("owned_gear", []) + ui.me().get("items", []).map(func(it: Dictionary) -> String: return String(it.get("base", ""))):
		if Forge.kind(id) != "" and Gear.can_hold(k, id) and not id in out:
			out.append(id)
	return out


func on() -> Dictionary:
	return Forge.on(ui.me(), item)


func _held(id: String) -> bool:
	return id != "" and id in Gear.held(Sim.look(ui.state, ui.pid)).values()


func sig() -> String:
	return "%s|%s|%s|%s|%s" % [item, ability, _off, ui.me().get("forged", {}), weapons()]


func build() -> void:
	head("make", "Blacksmith")
	var all := weapons()
	if all.is_empty():
		empty("melee", "You have no weapon to forge.")
		return
	if not item in all:
		item = all[0]
		ability = ""
	var choices := Forge.choices(item)
	if not ability in choices:
		ability = String(on().keys()[0]) if not on().is_empty() else String(choices[0])
	_rack(all)
	_anvil()
	body.add_child(UiSkin.head("Abilities"))
	for a: String in choices:
		_line(a)
	_foot()


## Every weapon as a small picture. A dot for each ability on it
func _rack(all: Array) -> void:
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id: String in all:
		var n := Forge.on(ui.me(), id).size()
		var t := UiW.Tile.new("gear_" + id, _title(id), "In hand" if _held(id) else ("%d of %d" % [n, Forge.slots(id)] if n > 0 else ""), func() -> void:
			item = id
			_off = false
			_redo_soon(), Vector2(84, 98))
		t.sub_col = UiSkin.BONE if _held(id) else UiSkin.DIM
		t.on = id == item
		t.set_meta("forge_item", id)
		g.add_child(t)
	pinned.add_child(g)


static func _title(id: String) -> String:
	return String(Gear.WEAPONS.get(id, Gear.GUNS.get(id, {})).get("title", id))


## The picked weapon and its places for abilities
func _anvil() -> void:
	var mine := on()
	var places := UiSkin.row([], 8)
	for i in Forge.slots(item):
		var a := String(mine.keys()[i]) if i < mine.size() else ""
		var kids: Array = [UiW.Glyph.new(String(Forge.ABILITIES[a].sign), 18, Forge.ABILITIES[a].color), UiSkin.lab("%s %d" % [Forge.ABILITIES[a].title, mine[a]], UiSkin.TEXT, 14, true)] if a != "" \
			else [UiW.Glyph.new("plus", 14, UiSkin.DEAD), UiSkin.lab("Free place", UiSkin.DEAD, 14)]
		places.add_child(UiSkin.row(kids, 5))
		places.add_child(UiSkin.grow(""))
	pinned.add_child(UiSkin.card([UiSkin.row([UiSkin.icon("gear_" + item, 44), UiSkin.col([UiSkin.lab(_title(item), UiSkin.TEXT, 16, true), places], 4)], 10)], 6))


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
		_redo_soon(), 10, 2)
	l.on = a == ability
	l.set_meta("ability", a)
	body.add_child(l)


func _foot() -> void:
	var a := ability
	var id := item
	var d: Dictionary = Forge.ABILITIES[a]
	var lv := int(on().get(a, 0))
	var kids: Array = [UiSkin.row([UiW.Glyph.new(String(d.sign), 28, d.color), words(d.title, Forge.say(a, maxi(lv, 1)) + ".")], 10)]
	if a in ["burn", "bleed", "spark", "drain", "stun", "frost"] and Gear.GUNS.has(id):
		kids.append(UiSkin.para("Bosses feel much less of it from a gun."))
	if lv > 0 and lv < Forge.MOST:
		kids.append(note("up", "Level %d: %s" % [lv + 1, Forge.say(a, lv + 1)], UiSkin.BONE))
	if lv < Forge.MOST:
		var c := Forge.cost(a, lv + 1)
		kids.append(needs(c.needs))
		kids.append(act("Forge it on" if lv == 0 else "Make it level %d" % (lv + 1), func() -> void: ui.cmd("forge", {"id": id, "ability": a}), func() -> float: return float(c.cash),
			func() -> String: return first([Sim.Smith.can_forge(ui.state, ui.pid, id, a, ui.practice), short_goods(c.needs), short_of(c.cash)])))
	else:
		kids.append(note("ok", "As good as it gets", UiSkin.BONE))
	if lv > 0:
		var back := Forge.refund(a, lv)
		var parts: PackedStringArray = []
		for g: String in back:
			parts.append("%d %s" % [back[g], UiSkin.good(g).to_lower()])
		if _off:
			kids.append(UiSkin.lab("Take it off? You get %s back." % " and ".join(parts), UiSkin.TEXT, 14, true))
			kids.append(UiSkin.row([UiW.Btn.new("Take it off", func() -> void:
				_off = false
				ui.cmd("forge_off", {"id": id, "ability": a}), "bad").wide(), UiW.Btn.new("Keep it", func() -> void: _ask(false)).wide()], 6))
		else:
			kids.append(UiW.Btn.new("Take it off...", func() -> void: _ask(true)))
	foot.add_child(UiSkin.card(kids, 8))


func _ask(yes: bool) -> void:
	_off = yes
	_redo_soon()
