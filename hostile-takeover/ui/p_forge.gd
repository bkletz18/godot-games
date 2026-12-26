extends UiPanel
## The blacksmith: pick a weapon on top. "Its own ability" says what only that weapon can do and how you earn it (data/signature.gd).
## "Forge onto it" is what money buys: pick an ability. The bottom says what the next level does, what it takes, and has the one button.
## Found weapons stand beside the plain ones. Their traits take places too, and a new ability can push one out.
## ui.open("forge") opens it at the blacksmith, and it closes when you walk away (UiRoot). The rules are Sim.Smith and Gear.Forge.
## No class_name on purpose: a new global name needs the project to be imported again.

const Forge := preload("res://data/forge.gd")
const Signature := preload("res://data/signature.gd")

var item := ""             # the weapon on the anvil
var found := 0             # its number when it is a found one, 0 for the plain one
var ability := ""
var _off := false          # you are asked before an ability comes off
var _over := ""            # the trait that would make room


func opened() -> void:
	tab = "own"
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
	return tab + "%s|%s|%d|%s|%s|%s|%s|%s|%d" % [ui.my().get("mastery", {}), item, found, ability, _off, _over, ui.me().get("forged", {}), weapons(), hash(ui.me().get("items", []))]


func build() -> void:
	pinned.add_theme_constant_override("separation", 4)      # the list below needs the room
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
	tabs([["own", "Its own ability"], ["forge", "Forge onto it"]])
	if tab == "own":
		_own()
		return
	var g := GridContainer.new()
	g.columns = 3
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 2)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for a: String in choices:
		g.add_child(_line(a))
	body.add_child(g)
	_foot()


## A weapon in the row on top: its picture, a frame in the colour of its tier if it was found, a dot for each ability, a line under what you hold
class Thing extends Control:
	signal hit
	var pic := ""
	var frame := Color.TRANSPARENT
	var dots: Array = []
	var held := false
	var on := false
	var _hot := false

	func _init(cb: Callable) -> void:
		custom_minimum_size = Vector2(38, 38)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		hit.connect(cb)
		mouse_entered.connect(func() -> void: _hot = true; queue_redraw())
		mouse_exited.connect(func() -> void: _hot = false; queue_redraw())

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			hit.emit()

	func _draw() -> void:
		UiSkin.draw_art(self, Rect2(Vector2.ZERO, size), "slot_on" if on else "slot")
		if _hot and not on:
			draw_rect(Rect2(Vector2.ZERO, size).grow(-2), Color(UiSkin.BRONZE, 0.9), false, 2.0)
		if frame.a > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size).grow(-4), Color(frame, 0.8), false, 1.0)
		draw_texture_rect(UiSkin.tex(pic), Rect2(size * 0.5 - Vector2(18, 20), Vector2(36, 36)), false)
		for i in dots.size():
			draw_rect(Rect2(8 + i * 9, size.y - 12, 6, 5), dots[i])
		if held:
			draw_string(UiSkin.font("b"), Vector2(size.x - 17, 17), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiSkin.BONE)


## Every weapon there is. The name of the picked one is on the card below
func _rack(all: Array) -> void:
	var g := GridContainer.new()
	g.columns = 10
	g.add_theme_constant_override("h_separation", 5)
	g.add_theme_constant_override("v_separation", 5)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for one: Array in all:
		var thing := Gear.item_of(ui.me(), one[1])
		var t := Thing.new(func() -> void:
			_pick(one[0], one[1])
			_redo_soon())
		t.pic = "gear_" + one[0]
		t.held = _held(one)
		t.on = one == [item, found]
		t.dots = Forge.of(ui.me(), one[0], thing).keys().map(func(a: String) -> Color: return Forge.ABILITIES[a].color)
		if not thing.is_empty():
			t.frame = UiFacts.TIER_COL[UiFacts.tier(thing)]
		t.tooltip_text = _title(one[0]) if thing.is_empty() else ui.facts.title(thing)
		t.set_meta("forge_item", one)
		g.add_child(t)
	if all.size() <= 20:
		pinned.add_child(g)
		return
	var s := ScrollContainer.new()            # two rows show, the wheel brings the rest
	s.custom_minimum_size.y = 118
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.add_child(g)
	pinned.add_child(s)


static func _title(id: String) -> String:
	return String(Gear.WEAPONS.get(id, Gear.GUNS.get(id, {})).get("title", id))


## The picked ability is new here, and only a trait can make room for it
func _full() -> bool:
	var n := Forge.traits(it()).size()
	return n > 0 and not on().has(ability) and on().size() + n >= Forge.slots(item, it())


## The picked weapon and its places: the traits it was found with, then the abilities, then what is free
func _anvil() -> void:
	var mine := on()
	var thing := it()
	var places := HFlowContainer.new()
	places.add_theme_constant_override("h_separation", 14)
	places.add_theme_constant_override("v_separation", 0)
	places.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var full := _full()
	for id: String in Forge.traits(thing):
		if full:                              # a trait has to go: a click says which
			var b := UiW.Btn.new(ui.facts.trait_of(id)["title"], func() -> void:
				_over = id
				_redo_soon(), "bad" if id == _over else "")
			b.set_meta("over", id)
			places.add_child(b)
			continue
		places.add_child(UiSkin.row([UiSkin.icon("trait_" + id, 18), UiSkin.lab(ui.facts.trait_of(id)["title"], UiSkin.TEXT, 14)], 5))
	if Signature.rank(ui.my(), item) > 0 and not full:
		places.add_child(UiSkin.row([UiW.Glyph.new("star", 16, UiSkin.AMBER), UiSkin.lab("%s %d" % [Signature.ALL[item].title, Signature.rank(ui.my(), item)], UiSkin.AMBER, 14, true)], 5))
	for a: String in mine:
		places.add_child(UiSkin.row([UiW.Glyph.new(String(Forge.ABILITIES[a].sign), 18, Forge.ABILITIES[a].color), UiSkin.lab("%s %d" % [Forge.ABILITIES[a].title, mine[a]], UiSkin.TEXT, 14, true)], 5))
	for i in Forge.slots(item, thing) - mine.size() - Forge.traits(thing).size():
		places.add_child(UiSkin.row([UiW.Glyph.new("plus", 14, UiSkin.DEAD), UiSkin.lab("Free place", UiSkin.DEAD, 14)], 5))
	var name := UiSkin.row([UiSkin.lab(_title(item) if thing.is_empty() else ui.facts.title(thing), UiSkin.TEXT if thing.is_empty() else UiFacts.TIER_COL[UiFacts.tier(thing)], 16, true), UiSkin.grow("")], 8)
	var more := roundi((Forge.worth(mine) - 1.0) * 100.0)
	if more > 0 or thing.is_empty():          # a found one's name takes the whole line
		name.add_child(UiSkin.lab("+%d%% damage" % more, UiSkin.AMBER, 14, true) if more > 0 else UiSkin.lab("Each level adds %d%% damage" % roundi(Forge.DMG * 100.0), UiSkin.DIM, 13))
	var v := UiSkin.col([name, places], 4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pinned.add_child(UiSkin.card([UiSkin.row([UiSkin.icon("gear_" + item, 36), v], 10)], 6))


## What only this weapon can do: earned by fighting with it, never bought. One card for each rank: what it gives, and what there is to do for it
func _own() -> void:
	if not Signature.has(item):
		empty("melee", "It has no ability of its own.")
		return
	var d: Dictionary = Signature.ALL[item]
	var b := Signature.book(ui.my(), item)
	var at: int = b[0]
	body.add_child(words(d.title, "Only the %s has this. You earn it by fighting with it." % _title(item)))
	for i in Signature.MOST:
		var done := i < at
		var next := i == at
		var kids: Array = [UiSkin.row([UiW.Glyph.new("star" if done else "star_off", 20, UiSkin.AMBER if done or next else UiSkin.DEAD),
			UiSkin.grow(["Rank 1", "Rank 2", "Mastered"][i], UiSkin.TEXT if done or next else UiSkin.DIM, 15, true)] + ([UiSkin.lab("Earned", UiSkin.AMBER, 14, true)] if done else []), 8)]
		var gives := Signature.say(item, i + 1) + "."
		if i == 1:
			gives = "Stronger: %s instead of %s." % [d.show[1], d.show[0]]
		elif i == 2:
			gives = "%s. Stronger again: %s." % [d.twist, d.show[2]]
		kids.append(UiSkin.para(gives, UiSkin.TEXT if done or next else UiSkin.DIM, 14))
		if not done:
			var need := Signature.need(item, i)
			var row := [UiSkin.grow(Signature.task(item, i), UiSkin.BONE if next else UiSkin.DEAD, 14, next)]
			if next:
				var bar := UiW.Meter.new(8, UiSkin.AMBER, 90)
				bar.size_flags_horizontal = Control.SIZE_SHRINK_END
				bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				bar.put(clampf(float(b[1]) / need, 0.0, 1.0))
				row.append_array([UiSkin.lab("%d of %d" % [mini(b[1], need), need], UiSkin.TEXT, 14), bar])
			kids.append(UiSkin.row(row, 8))
		var card := UiSkin.card(kids, 5)
		card.set_meta("rank", i + 1)
		body.add_child(card)


func _line(a: String) -> Control:
	var d: Dictionary = Forge.ABILITIES[a]
	var lv := int(on().get(a, 0))
	var l := UiW.Line.new([UiW.Glyph.new(String(d.sign), 20, d.color), UiSkin.grow(d.title, UiSkin.TEXT, 14, true)] + ([UiSkin.lab(str(lv), d.color, 15, true)] if lv > 0 else []), func() -> void:
		ability = a
		_off = false
		_over = ""
		_redo_soon(), 8, 2)
	l.on = a == ability
	l.set_meta("ability", a)
	return l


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
	var top := UiSkin.row([UiW.Glyph.new(String(d.sign), 28, d.color), words(d.title, Forge.say(a, maxi(lv, 1)) + ".")], 10)
	var kids: Array = [top]
	if lv > 0 and _off:
		var back := Forge.refund(a, lv, id, thing)
		var parts: PackedStringArray = []
		for g: String in back:
			parts.append("%d %s" % [back[g], UiSkin.good(g).to_lower()])
		kids.append(UiSkin.para("Take it off? You get %s back." % ", ".join(parts), UiSkin.TEXT, 14))
		kids.append(UiSkin.row([UiW.Btn.new("Take it off", func() -> void:
			_off = false
			ui.cmd("forge_off", _args({"ability": a})), "bad").wide(), UiW.Btn.new("Keep it", func() -> void: _ask(false)).wide()], 6))
		foot.add_child(UiSkin.card(kids, 5))
		return
	if lv > 0:
		top.add_child(UiW.Btn.new("Take off...", func() -> void: _ask(true)))
	if lv == 0 and a in ["burn", "bleed", "spark", "drain", "stun", "frost"] and Gear.GUNS.has(id):
		kids.append(UiSkin.para("Bosses feel much less of it from a gun."))
	if lv == Forge.MOST:
		kids.append(note("ok", d.best, UiSkin.BONE))
	else:
		var next := "Level %d: %s instead of %s. " % [lv + 1, d.show[lv], d.show[lv - 1]] if lv > 0 else ""
		kids.append(UiSkin.para(next + ("Level %d: %s." % [Forge.MOST, d.best] if lv < Forge.MOST - 1 else String(d.best) + "."), UiSkin.BONE if lv > 0 else UiSkin.DIM, 14))
		var full := _full()
		var c := Forge.cost(a, lv + 1, id, thing, full)
		var over := _over
		kids.append(needs(c.needs))
		kids.append(act("Forge it on" if lv == 0 else "Make it level %d" % (lv + 1), func() -> void: ui.cmd("forge", _args({"ability": a, "over": over})), func() -> float: return float(c.cash),
			func() -> String: return first(["No room. Click the trait above that it replaces for good" if full and over == "" else "", Sim.Smith.can_forge(ui.state, ui.pid, id, a, thing, over, ui.practice), short_goods(c.needs), short_of(c.cash)])))
	foot.add_child(UiSkin.card(kids, 5))


func _ask(yes: bool) -> void:
	_off = yes
	_redo_soon()
