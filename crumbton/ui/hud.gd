class_name Hud
extends Control
## Money, level, prices, orders, backpack, the current goal and the "press E" prompt.

var to_screen: Callable
var town: Town
var left_card: PanelContainer

var _money := Style.label("", 30, Color.WHITE)
var _time := Style.label("", 17, Color("d9e6dc"))
var _town := Style.label("", 15, Color("b9cdc2"))
var _level := Style.label("", 17, Color("ffe2a8"))
var _xp := ProgressBar.new()
var _goal := Style.wrapped("", 18, Style.INK)
var _hint := Style.wrapped("", 15)
var _goal_card := PanelContainer.new()
var _side := VBoxContainer.new()
var _outdoors: Array[Control] = []       # hidden while you're at home, to keep the room in view
var _prompt := PanelContainer.new()
var _prompt_title := Style.label("", 15, Style.SOFT)
var _prompt_stock := HBoxContainer.new()
var _prompt_text := Style.label("", 18)
var _prompt_look := Style.label("", 15, Style.GREEN)
var _stock_shown := ""
var _price_grid := GridContainer.new()
var _prices := {}
var _news := Style.label("", 15, Color("ffe2a8"))
var _orders := VBoxContainer.new()
var _orders_shown := ""
var _seed := HBoxContainer.new()
var _seed_shown := ""
var _keys: Label
var _toast := PanelContainer.new()
var _toast_text := Style.label("", 18, Color.WHITE)
var _toast_left := 0.0
var _pointer := Polygon2D.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE

	left_card = _card(Color("2b3f3aee"), PRESET_TOP_LEFT, Vector2(16, 16))
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 1)
	col.custom_minimum_size.x = 200
	left_card.add_child(col)
	for l: Label in [_money, _time, _town, _level]:
		col.add_child(l)
	_xp.show_percentage = false
	_xp.custom_minimum_size.y = 9
	_xp.add_theme_stylebox_override(&"background", Style.panel(Color("1b2a26"), 5, 0))
	_xp.add_theme_stylebox_override(&"fill", Style.panel(Color("f2b93f"), 5, 0))
	col.add_child(_xp)

	_goal_card.add_theme_stylebox_override(&"panel", Style.panel(Style.PAPER, 14, 12))
	_goal_card.custom_minimum_size.x = 270
	add_child(_goal_card)
	_goal_card.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	_goal_card.grow_vertical = GROW_DIRECTION_BEGIN
	_goal_card.position += Vector2(16, -16)
	var g := VBoxContainer.new()
	g.add_theme_constant_override(&"separation", 2)
	g.add_child(_goal)
	g.add_child(_hint)
	_goal_card.add_child(g)

	var side := _side
	side.add_theme_constant_override(&"separation", 8)
	add_child(side)
	side.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	side.grow_horizontal = GROW_DIRECTION_BEGIN
	side.position += Vector2(-16, 16)
	var right := PanelContainer.new()
	right.add_theme_stylebox_override(&"panel", Style.panel(Color("2b3f3aee"), 14, 10))
	side.add_child(right)
	var rcol := VBoxContainer.new()
	right.add_child(rcol)
	_price_grid.columns = 4
	_price_grid.add_theme_constant_override(&"h_separation", 14)
	rcol.add_child(_price_grid)
	for good in Economy.GOODS:
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override(&"separation", 4)
		cell.add_child(Style.icon(good, 26))
		var p := Style.label("", 18, Color.WHITE)
		var a := Style.label("", 14)
		cell.add_child(p)
		cell.add_child(a)
		_price_grid.add_child(cell)
		_prices[good] = [cell, p, a]
	rcol.add_child(_news)
	_orders.add_theme_constant_override(&"separation", 6)
	_orders.size_flags_horizontal = SIZE_SHRINK_END
	side.add_child(_orders)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override(&"separation", 10)
	add_child(bottom)
	bottom.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	bottom.grow_horizontal = GROW_DIRECTION_BOTH
	bottom.grow_vertical = GROW_DIRECTION_BEGIN
	bottom.position += Vector2(0, -14)
	var bag := PanelContainer.new()
	bag.add_theme_stylebox_override(&"panel", Style.panel(Style.PAPER, 14, 8))
	bag.add_child(BackpackBar.new())
	bottom.add_child(bag)
	var seeds := PanelContainer.new()
	seeds.add_theme_stylebox_override(&"panel", Style.panel(Style.PAPER, 14, 8))
	_seed.add_theme_constant_override(&"separation", 6)
	seeds.add_child(_seed)
	bottom.add_child(seeds)

	_keys = Style.label("T  routes    G  plan farm    B  world view    I  backpack    Tab  phone", 14, Color.WHITE)
	_keys.add_theme_color_override(&"font_outline_color", Style.INK)
	_keys.add_theme_constant_override(&"outline_size", 5)
	add_child(_keys)
	_keys.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	_keys.grow_horizontal = GROW_DIRECTION_BEGIN
	_keys.grow_vertical = GROW_DIRECTION_BEGIN
	_keys.position -= Vector2(16, 14)

	_pointer.polygon = PackedVector2Array([Vector2(-13, -20), Vector2(13, -20), Vector2(0, 0)])
	_pointer.color = Color("ffd25e")
	add_child(_pointer)

	_prompt.add_theme_stylebox_override(&"panel", Style.panel(Style.PAPER, 10, 9))
	var pcol := VBoxContainer.new()
	pcol.add_theme_constant_override(&"separation", 2)
	_prompt_stock.add_theme_constant_override(&"separation", 6)
	for c: Control in [_prompt_title, _prompt_stock, _prompt_text, _prompt_look]:
		pcol.add_child(c)
	_prompt.add_child(pcol)
	add_child(_prompt)

	_toast.add_theme_stylebox_override(&"panel", Style.panel(Style.GREEN, 12, 12))
	_toast.add_child(_toast_text)
	_toast.visible = false
	_toast.z_index = 50               # stays readable over open windows
	add_child(_toast)
	for c: Control in [left_card, _goal_card, side, _prompt, _toast, _keys, seeds]:
		Style.ignore_mouse(c)
	_outdoors = [_goal_card, side, seeds, _time, _town, _level, _xp]
	Game.toast.connect(show_toast)
	Game.goal_reached.connect(func(text: String) -> void:
		show_toast("Done: " + text)
		Sfx.play("goal"))


func _card(color: Color, preset: LayoutPreset, at: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override(&"panel", Style.panel(color, 14, 12))
	add_child(p)
	p.set_anchors_and_offsets_preset(preset)
	p.position += at
	return p


func show_toast(text: String) -> void:
	_toast_text.text = text
	_toast.reset_size()
	_toast_left = 3.2


static func time_text(clock: float) -> String:
	var minutes := int(clock / Economy.DAY_LENGTH * 960.0) / 10 * 10 + 360
	var hour := minutes / 60
	return "%d:%02d %s" % [(hour + 11) % 12 + 1, minutes % 60, "am" if hour < 12 else "pm"]


static func money_text(n: int) -> String:
	var s := str(absi(n))
	for i in range(s.length() - 3, 0, -3):
		s = s.insert(i, ",")
	return ("-$" if n < 0 else "$") + s


static func when_text(on_day: int) -> String:
	var days := on_day - Game.eco.day
	return "today" if days <= 0 else ("tomorrow" if days == 1 else "in %d days" % days)


static func news_text(e: Economy) -> String:
	var ev: TownEventData = Catalog.EVENTS[e.event.id]
	var when := when_text(int(e.event.day))
	return "%s: %s. %s" % [when.left(1).to_upper() + when.substr(1), ev.title, ev.text]


func _process(delta: float) -> void:
	var e := Game.eco
	visible = not Game.state in [Game.State.MENU, Game.State.BUILD, Game.State.RAID]
	_card_parts(Game.state != Game.State.ROUTES)
	for c in _outdoors:
		c.visible = not town.inside_home
	left_card.reset_size()
	_money.text = money_text(e.money)
	_time.text = "Day %d, %s" % [e.day, time_text(e.clock)]
	_town.text = "%d people, room for %d\nCharm %d, prices +%d%%" % [e.pop, e.housing(), e.charm(), roundi(e.charm_bonus() * 100)] + ("\nMegaLoaf holds %d%%" % ceili(e.empire.home_share) if e.empire.home_share > 0.0 else "")
	_level.text = "Level %d" % e.rank
	_xp.max_value = e.xp_needed()
	_xp.value = e.xp
	_news.text = news_text(e)
	for g in Economy.GOODS:
		_prices[g][0].visible = e.is_unlocked(g)
		_prices[g][1].text = "$%d" % e.coins_for(g)
		_prices[g][2].text = Style.arrow(e.trend(g))
		_prices[g][2].add_theme_color_override(&"font_color", Style.arrow_color(e.trend(g)).lightened(0.45))
	_show_orders()
	_show_seed()

	var target := ""
	if e.goal < Goals.LIST.size():
		_goal.text = Goals.LIST[e.goal].text
		_hint.text = Goals.LIST[e.goal].hint
		target = Goals.LIST[e.goal].at
	else:
		_goal.text = "Crumbton is thriving"
		_hint.text = "You've finished everything in this version. Keep playing as long as you like"
	# Make room when the backpack bar gets wide
	var wide := e.bag_slots() > 8
	_goal_card.position.y = size.y - _goal_card.size.y - (94 if wide else 16)
	_keys.visible = not wide
	_place_pointer(target)
	_show_prompt()

	_toast_left -= delta
	_toast.visible = _toast_left > 0.0
	_toast.modulate.a = clampf(_toast_left * 2.0, 0.0, 1.0)
	_toast.position = Vector2((size.x - _toast.size.x) / 2.0, 92)


func _card_parts(on: bool) -> void:
	## The routes screen covers everything except the green messages.
	for c in get_children():
		if c is CanvasItem and c != _toast and c != _prompt and c != _pointer:
			(c as CanvasItem).modulate.a = 1.0 if on else 0.0


func _show_seed() -> void:
	var e := Game.eco
	if _seed_shown == e.seed_choice:
		return
	_seed_shown = e.seed_choice
	for c in _seed.get_children():
		_seed.remove_child(c)
		c.queue_free()
	var text := VBoxContainer.new()
	text.add_theme_constant_override(&"separation", -2)
	text.add_child(Style.label("Planting", 14, Style.SOFT))
	text.add_child(Style.label(Catalog.GOODS[e.seed_choice].title, 16))
	_seed.add_child(Style.icon(e.seed_choice, 40))
	_seed.add_child(text)
	Style.ignore_mouse(_seed)


func _show_orders() -> void:
	var e := Game.eco
	var key := "%s%s%d%s" % [e.orders, e.bag, e.day, e.stat("order_pay")]
	if key == _orders_shown:
		return
	_orders_shown = key
	for c in _orders.get_children():
		_orders.remove_child(c)
		c.queue_free()
	for o: Dictionary in e.orders:
		var have := mini(e.bag[o.good], o.n)
		var ready := have >= int(o.n)
		var p := PanelContainer.new()
		p.add_theme_stylebox_override(&"panel", Style.panel(Color("dcf0df") if ready else Style.PAPER, 12, 8))
		p.custom_minimum_size.x = 250
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 8)
		p.add_child(row)
		row.add_child(Style.picture("portrait_%d" % o.house, 46))
		var text := VBoxContainer.new()
		text.add_theme_constant_override(&"separation", -2)
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		text.add_child(Style.label(Economy.NEIGHBORS[o.house], 16))
		text.add_child(Style.label("$%d%s, due %s" % [e.order_pay(o), " and a gift" if o.gift else "", when_text(o.due)], 14, Style.SOFT))
		row.add_child(text)
		row.add_child(Style.icon(o.good, 28))
		row.add_child(Style.label("%d/%d" % [have, o.n], 20, Style.GREEN if ready else Style.INK))
		_orders.add_child(p)
		Style.ignore_mouse(p)


func _show_prompt() -> void:
	var focus := town.player.focus if is_instance_valid(town.player.focus) else null
	if town.player.driving and Game.state == Game.State.PLAYING:
		_prompt.visible = true
		for c: Control in [_prompt_title, _prompt_stock, _prompt_look]:
			c.visible = false
		_prompt_text.visible = true
		_prompt_text.text = "[E]  Get off"
		_prompt.reset_size()
		_prompt.position = Vector2((size.x - _prompt.size.x) / 2.0, size.y - _prompt.size.y - 92)
		return
	_prompt.visible = focus != null and Game.state == Game.State.PLAYING
	if not _prompt.visible:
		return
	var text: String = focus.prompt.call()
	var inside: Dictionary = focus.contents.call()
	_prompt.visible = text != "" or not inside.is_empty()
	_prompt_text.visible = text != ""
	_prompt_text.text = "[E]  " + text
	_prompt_title.visible = not inside.is_empty()
	_prompt_stock.visible = not inside.is_empty() and Economy.count(inside.store) > 0
	if not inside.is_empty():
		_prompt_title.text = inside.title if _prompt_stock.visible else inside.title + ": empty"
		_fill_stock(inside.store)
	_prompt_look.visible = focus.look.is_valid()
	_prompt_look.text = "[Q]  " + focus.look_text
	_prompt.reset_size()
	var at: Vector2 = to_screen.call(town.player.position + Vector2(0, 8))
	_prompt.position = Vector2(clampf(at.x - _prompt.size.x / 2.0, 8, size.x - _prompt.size.x - 8),
		minf(at.y, size.y - _prompt.size.y - 92))


func _fill_stock(store: Dictionary) -> void:
	var key := str(store)
	if key == _stock_shown:
		return
	_stock_shown = key
	for c in _prompt_stock.get_children():
		_prompt_stock.remove_child(c)
		c.queue_free()
	for g: String in store:
		if store[g] > 0:
			_prompt_stock.add_child(Style.icon(g, 26))
			_prompt_stock.add_child(Style.label(str(store[g]), 17))


func _place_pointer(target: String) -> void:
	var spot := town.target_position(target)
	_pointer.visible = spot != Vector2.ZERO and Game.state == Game.State.PLAYING
	if not _pointer.visible:
		return
	var at: Vector2 = to_screen.call(spot)
	var edge := Rect2(Vector2(60, 170), size - Vector2(120, 330))
	var off := not Rect2(Vector2(20, 20), size - Vector2(40, 40)).has_point(at)
	var shown := at.clamp(edge.position, edge.end) if off else at
	_pointer.rotation = (at - shown).angle() - PI / 2.0 if off else 0.0
	_pointer.position = shown + Vector2(0, sin(Time.get_ticks_msec() / 160.0) * 5.0)
