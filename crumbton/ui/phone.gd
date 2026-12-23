class_name Phone
extends Control
## Your phone: prices, upgrades and where deliveries go. The game waits while it's open.

const TABS: Array[String] = ["Market", "Farm", "Bakery", "Home", "You"]
const HOME_TAB := 3

var _tab := 0
var _tab_buttons: Array[Button] = []
var _body := VBoxContainer.new()
var _title := Style.label("", 24)
var _money := Style.label("", 24, Style.GREEN)


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0.1, 0.08, 0.12, 0.45)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			Game.set_state(Game.State.PLAYING))
	add_child(shade)

	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override(&"panel", Style.panel(Color("24282c"), 38, 12))
	add_child(frame)
	frame.anchor_left = 0.5
	frame.anchor_right = 0.5
	frame.anchor_bottom = 1.0
	frame.offset_left = -270
	frame.offset_right = 270
	frame.offset_top = 14
	frame.offset_bottom = -14
	var screen := PanelContainer.new()
	screen.add_theme_stylebox_override(&"panel", Style.panel(Style.PAPER, 28, 18))
	frame.add_child(screen)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 12)
	screen.add_child(col)

	var top := HBoxContainer.new()
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(_title)
	top.add_child(_money)
	col.add_child(top)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_body.size_flags_horizontal = SIZE_EXPAND_FILL
	_body.add_theme_constant_override(&"separation", 10)
	scroll.add_child(_body)

	var tabs := HBoxContainer.new()
	col.add_child(tabs)
	for i in TABS.size():
		var b := Style.button(TABS[i])
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_font_size_override(&"font_size", 16)
		b.pressed.connect(show_tab.bind(i))
		tabs.add_child(b)
		_tab_buttons.append(b)
	Game.state_changed.connect(func(s: int) -> void:
		visible = s == Game.State.PHONE
		if visible:
			show_tab(_tab if Game.phone_tab < 0 else Game.phone_tab)
			Game.phone_tab = -1)


func show_tab(i: int) -> void:
	_tab = i
	_title.text = TABS[i]
	_money.text = Hud.money_text(Game.eco.money)
	for k in _tab_buttons.size():
		_tab_buttons[k].add_theme_stylebox_override(&"normal", Style.panel(Style.GREEN if k == i else Style.LINE, 10, 9))
		_tab_buttons[k].add_theme_color_override(&"font_color", Color.WHITE if k == i else Style.INK)
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	match i:
		0: _market()
		1: _business("farm")
		2: _business("bakery")
		3: _home()
		4: _you()


func _box(color := Color("fffdf6")) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override(&"panel", Style.panel(color, 14, 12))
	_body.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 4)
	p.add_child(v)
	return v


func _market() -> void:
	var e := Game.eco
	_box(Color("ffe3a6")).add_child(Style.wrapped(Hud.news_text(e), 17, Style.INK))
	for g: String in Economy.GOODS:
		if not e.is_unlocked(g):
			var lock := Style.label("%s: %s" % [Catalog.GOODS[g].title, "buy the recipe under Bakery" if g == "cake" and e.up.cakes == 0
				else "from level %d" % Catalog.GOODS[g].unlock_level], 16, Style.SOFT)
			_box(Color("f3e8d0")).add_child(lock)
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 12)
		_box().add_child(row)
		row.add_child(Style.icon(g, 44))
		var names := VBoxContainer.new()
		names.add_theme_constant_override(&"separation", 0)
		names.size_flags_horizontal = SIZE_EXPAND_FILL
		names.add_child(Style.label(Catalog.GOODS[g].title, 19))
		names.add_child(Style.label("Normally $%d" % roundi(e.normal_price(g)), 15, Style.SOFT))
		row.add_child(names)
		row.add_child(PriceChart.new(g))
		var now := VBoxContainer.new()
		now.custom_minimum_size.x = 62
		now.add_theme_constant_override(&"separation", 0)
		var p := Style.label("$%d" % maxi(1, roundi(e.price(g))), 24)
		var t := Style.label(Style.arrow(e.trend(g)), 15, Style.arrow_color(e.trend(g)))
		for l: Label in [p, t]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			now.add_child(l)
		row.add_child(now)
	if e.up.truck > 0 or e.up.van > 0:
		var waiting := Economy.count(e.market_stock)
		_slider("Hold deliveries when a price drops below %d%% of normal", e.hold_below, 0.2, 0.95,
			func(v: float) -> void: e.hold_below = v, "%d things waiting at the market" % waiting)
	_box().add_child(Style.wrapped("Every sale lowers that price a little, and it recovers over a day or so. A bigger town soaks up more."))


func _slider(text: String, value: float, low: float, high: float, changed: Callable, note: String) -> void:
	var v := _box()
	var l := Style.wrapped(text % roundi(value * 100), 17, Style.INK)
	v.add_child(l)
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = 0.05
	s.value = value
	s.custom_minimum_size.y = 30
	s.focus_mode = Control.FOCUS_NONE
	s.value_changed.connect(func(x: float) -> void:
		l.text = text % roundi(x * 100)
		changed.call(x))
	v.add_child(s)
	v.add_child(Style.wrapped(note, 15))


func _business(group: String) -> void:
	var e := Game.eco
	var v := _box(Color("dcebdf"))
	var row := HBoxContainer.new()
	v.add_child(row)
	for pair: Array in [["Yesterday", e.yesterday], ["Today so far", e.today]]:
		var c := VBoxContainer.new()
		c.size_flags_horizontal = SIZE_EXPAND_FILL
		var n := e.profit(group, pair[1])
		c.add_child(Style.label(pair[0] + "'s profit" if pair[0] == "Yesterday" else pair[0], 15, Style.SOFT))
		c.add_child(Style.label(Hud.money_text(n), 26, Style.GREEN if n >= 0 else Style.RED))
		row.add_child(c)
	if group == "farm":
		_stock(v, "Farm crate", e.farm_stock)
		v.add_child(Style.wrapped("Running costs $%d a day" % e.daily_costs("farm"), 15))
		if e.up.truck > 0:
			_slider("Truck sends %d%% of the crops to the bakery", e.crops_to_bakery, 0.0, 1.0,
				func(x: float) -> void: e.crops_to_bakery = x, "The rest is sold raw at the market")
	else:
		_stock(v, "Pantry", e.pantry)
		_stock(v, "Shelf", e.shelf)
		v.add_child(Style.wrapped("Running costs $%d a day" % e.daily_costs("bakery"), 15))
		_oven_plans()
	_upgrades(group)


func _stock(into: VBoxContainer, title: String, store: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_child(Style.label(title + ("" if Economy.count(store) > 0 else ": empty"), 16, Style.SOFT))
	for g: String in store:
		if store[g] > 0:
			row.add_child(Style.icon(g, 24))
			row.add_child(Style.label(str(store[g]), 16))
	into.add_child(row)


func _oven_plans() -> void:
	var v := _box()
	v.add_child(Style.label("What each oven bakes", 17))
	OvenPlans.add_to(v, func() -> void: show_tab(_tab))


func _home() -> void:
	var e := Game.eco
	var v := _box(Color("dcebdf"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	v.add_child(row)
	row.add_child(Style.picture("home_%d" % e.up.home, 110))
	var text := VBoxContainer.new()
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(text)
	text.add_child(Style.label(["Run-down cottage", "Your cottage", "Your farmhouse", "Your grand house"][e.up.home], 21))
	text.add_child(Style.wrapped("Everything you buy here shows up inside, and helps you all day long", 15))
	_upgrades("home")


func _you() -> void:
	var e := Game.eco
	var v := _box(Color("dcebdf"))
	v.add_child(Style.label("%d people live in Crumbton" % e.pop, 20))
	v.add_child(Style.wrapped("There's room for %d. Press B to build more homes" % e.housing(), 15))
	v.add_child(Style.wrapped("Wages and running costs are $%d, paid each morning" % e.daily_costs(), 15))
	_upgrades("you")


func _upgrades(group: String) -> void:
	var e := Game.eco
	for id: String in Catalog.UPGRADES:
		var u: UpgradeData = Catalog.UPGRADES[id]
		if u.group != group:
			continue
		var lvl: int = e.up[id]
		var cost := e.next_cost(id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 12)
		_box().add_child(row)
		if group == "home":
			row.add_child(Style.picture("f_" + id if id != "home" else "ui_build", 52))
		var text := VBoxContainer.new()
		text.add_theme_constant_override(&"separation", 0)
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(text)
		var name_row := HBoxContainer.new()
		text.add_child(name_row)
		name_row.add_child(Style.label(u.title, 19))
		if u.costs.size() > 1:
			name_row.add_child(Style.label("  %d of %d" % [lvl, u.costs.size()], 15, Style.SOFT))
		text.add_child(Style.wrapped(u.descriptions[mini(lvl, u.costs.size() - 1)], 15))
		if cost >= 0 and not u.upkeep.is_empty():
			var kind := "wages" if u.first_level_is_wage and lvl == 0 else "running costs"
			text.add_child(Style.label("$%d a day in %s" % [u.upkeep[lvl], kind], 15, Style.RED))
		var fits := e.has_room_for(id)
		if not fits:
			text.add_child(Style.label("Needs a bigger home (upgrade %d)" % u.home_level, 15, Style.RED))
		var b := Style.button(Hud.money_text(cost) if cost >= 0 else "Owned")
		b.custom_minimum_size.x = 92
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		b.disabled = cost < 0 or e.money < cost or not fits
		b.pressed.connect(func() -> void:
			if Game.buy(id):
				Sfx.play("buy")
				show_tab(_tab))
		row.add_child(b)
