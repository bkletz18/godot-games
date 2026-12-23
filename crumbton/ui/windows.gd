class_name Windows
extends Control
## The pop-up windows: storage, market, general store and your backpack.

var _kind := ""
var _info := {}
var _title := Style.label("", 28)
var _money := Style.label("", 22, Style.GREEN)
var _body := VBoxContainer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0.1, 0.08, 0.12, 0.5)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			close())
	add_child(shade)
	var middle := CenterContainer.new()
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	middle.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(middle)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override(&"panel", Style.panel(Style.PAPER, 22, 22))
	card.custom_minimum_size.x = 760
	middle.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 12)
	card.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 16)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(_title)
	top.add_child(_money)
	var x := Style.button("Close  [Esc]", Style.LINE, Style.INK)
	x.pressed.connect(close)
	top.add_child(x)
	col.add_child(top)
	_body.add_theme_constant_override(&"separation", 10)
	col.add_child(_body)
	Game.window_wanted.connect(func(kind: String, info: Dictionary) -> void:
		_kind = kind
		_info = info
		refresh())
	Game.state_changed.connect(func(s: int) -> void: visible = s == Game.State.WINDOW)


func close() -> void:
	Game.set_state(Game.State.PLAYING)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	for key: StringName in [&"close", &"look", &"inventory", &"interact"]:
		if event.is_action_pressed(key):
			get_viewport().set_input_as_handled()
			close()
			return


func refresh() -> void:
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_money.text = Hud.money_text(Game.eco.money)
	match _kind:
		"storage": _storage()
		"market": _market()
		"store": _store()
		"backpack": _backpack()
		"ovens": _ovens()
		"workshop": _workshop()


func _panel(color := Color("fffdf6")) -> VBoxContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.add_theme_stylebox_override(&"panel", Style.panel(color, 14, 14))
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 8)
	p.add_child(v)
	return v


func _pair() -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	_body.add_child(row)
	var a := _panel()
	var b := _panel()
	row.add_child(a.get_parent())
	row.add_child(b.get_parent())
	return [a, b]


func _goods_grid(into: VBoxContainer, stacks: Array, empty: int, clicked: Callable) -> void:
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override(&"h_separation", 6)
	grid.add_theme_constant_override(&"v_separation", 6)
	into.add_child(grid)
	for s: Array in stacks:
		var slot := Style.slot(s[0], s[1], false, 60)
		Style.ignore_mouse(slot)
		slot.mouse_filter = MOUSE_FILTER_STOP
		slot.tooltip_text = Catalog.GOODS[s[0]].title
		if clicked.is_valid():
			slot.mouse_default_cursor_shape = CURSOR_POINTING_HAND
			slot.gui_input.connect(func(ev: InputEvent) -> void:
				if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
					clicked.call(s[0], s[1]))
		grid.add_child(slot)
	for i in empty:
		grid.add_child(Style.slot("", 0, false, 60))


func _moved(n: int, full_text := "Your backpack is full") -> void:
	if n == 0:
		Game.toast.emit(full_text)
	Sfx.play("pick" if n > 0 else "no")
	refresh()


func _storage() -> void:
	var e := Game.eco
	var store: Dictionary = _info.store
	var goods: Array[String] = _info.goods
	_title.text = _info.title
	var sides := _pair()
	sides[0].add_child(Style.label("Your backpack, %d of %d slots" % [e.slots_used(), e.bag_slots()], 18))
	_goods_grid(sides[0], Style.stacks(e.bag), e.bag_slots() - e.slots_used(), func(g: String, n: int) -> void:
		if g in goods:
			_moved(e.move(g, e.bag, store, n))
		else:
			Game.toast.emit("That doesn't go in here"))
	var put := Style.button("Put everything in")
	put.pressed.connect(func() -> void:
		var n := 0
		for g in goods:
			n += e.move(g, e.bag, store)
		_moved(n, "Nothing to put in"))
	sides[0].add_child(put)
	sides[1].add_child(Style.label("%s, %d things" % [_info.title, Economy.count(store)], 18))
	var held := []
	for g in goods:
		if store[g] > 0:
			held.append([g, store[g]])
	_goods_grid(sides[1], held, maxi(0, 5 - held.size()), func(g: String, _n: int) -> void:
		_moved(e.move(g, store, e.bag, Economy.STACK)))
	var take := Style.button("Take everything")
	take.pressed.connect(func() -> void:
		var n := 0
		for g in goods:
			n += e.move(g, store, e.bag)
		_moved(n))
	sides[1].add_child(take)
	_body.add_child(Style.wrapped("Click a stack to move it. Storage never fills up, so it's a good place to wait for a better price."))


func _ovens() -> void:
	var e := Game.eco
	_title.text = "Your ovens"
	var v := _panel()
	_body.add_child(v.get_parent())
	OvenPlans.add_to(v, refresh)
	var parts: Array[String] = []
	for g in Economy.CROPS:
		if e.pantry[g] > 0:
			parts.append("%d %s" % [e.pantry[g], g])
	_body.add_child(Style.wrapped("In the pantry: " + (", ".join(parts) if not parts.is_empty() else "nothing yet"), 16, Style.INK))
	_body.add_child(Style.wrapped("Maya sticks to what you choose here, and waits if an ingredient runs out. \"Best\" lets her decide." if e.up.bake_auto > 0
		else "Pick a recipe for each oven, then load it with E."))


func _workshop() -> void:
	var e := Game.eco
	var p: Dictionary = _info.place
	var good: String = Economy.WORKSHOPS[p.id].good
	_title.text = Catalog.BUILDINGS[p.id].title
	var sides := _pair()
	sides[0].add_child(Style.label("Ingredients", 18))
	var held := []
	for g: String in p.supply:
		held.append([g, p.supply[g]])
	_goods_grid(sides[0], held.filter(func(h: Array) -> bool: return h[1] > 0), 0, func(g: String, _n: int) -> void:
		_moved(e.move(g, p.supply, e.bag, Economy.STACK)))
	for g: String in p.supply:
		var n: int = e.bag[g]
		var b := Style.button("Put in %d %s" % [n, Catalog.GOODS[g].title.to_lower()] if n > 0 else "No %s in your backpack" % Catalog.GOODS[g].title.to_lower())
		b.disabled = n == 0
		b.pressed.connect(func() -> void: _moved(e.move(g, e.bag, p.supply)))
		sides[0].add_child(b)
	sides[1].add_child(Style.label("Ready", 18))
	_goods_grid(sides[1], [[good, p.out[good]]] if p.out[good] > 0 else [], 1 if p.out[good] == 0 else 0, func(g: String, _n: int) -> void:
		_moved(e.move(g, p.out, e.bag, Economy.STACK)))
	sides[1].add_child(Style.wrapped("Making %d now, %ds left" % [p.n, ceili(p.left)] if p.n > 0 else "Waiting for ingredients", 16, Style.INK))
	sides[1].add_child(Style.wrapped("Up to %d at a time, every %d seconds" % [e.workshop_batch(p), roundi(Economy.WORKSHOPS[p.id].time)]))
	var cost := e.workshop_cost(p)
	if cost >= 0:
		var b := Style.button("Upgrade: bigger batches, " + Hud.money_text(cost))
		b.disabled = e.money < cost
		b.pressed.connect(func() -> void:
			if e.upgrade_workshop(p):
				Sfx.play("buy")
				refresh())
		_body.add_child(b)
	_body.add_child(Style.wrapped("Your farm truck brings ingredients here, and the van takes what's ready to market."))


func _market() -> void:
	var e := Game.eco
	_title.text = "Market stall"
	var list := _panel()
	_body.add_child(list.get_parent())
	var any := false
	for g in Economy.GOODS:
		var n: int = e.bag[g]
		if n == 0:
			continue
		any = true
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 12)
		list.add_child(row)
		row.add_child(Style.icon(g, 40))
		var text := VBoxContainer.new()
		text.add_theme_constant_override(&"separation", -2)
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		text.add_child(Style.label("%d %s" % [n, Catalog.GOODS[g].title.to_lower()], 19))
		text.add_child(Style.label("$%d now, normally $%d%s" % [e.coins_for(g), roundi(e.normal_price(g)),
			". Needed for an order" if Game.is_promised(g) else ""], 15, Style.SOFT))
		row.add_child(text)
		for amount: int in [1, n] if n > 1 else [1]:
			var b := Style.button("Sell %s  $%d" % ["1" if amount == 1 else "all", e.coins_for_many(g, amount)])
			b.pressed.connect(func() -> void:
				for i in amount:
					e.bag[g] -= 1
					e.sell_one(g)
				Sfx.play("coin")
				refresh())
			row.add_child(b)
	if not any:
		list.add_child(Style.wrapped("You're not carrying anything to sell", 18))
	if Economy.count(e.market_stock) > 0:
		var v := _panel(Color("dcebdf"))
		_body.add_child(v.get_parent())
		v.add_child(Style.label("Delivered and waiting to sell", 18))
		var held := []
		for g in Economy.GOODS:
			if e.market_stock[g] > 0:
				held.append([g, e.market_stock[g]])
		_goods_grid(v, held, 0, Callable())
	_body.add_child(Style.wrapped("Each sale lowers that price a little, so \"Sell all\" already counts the drop. Mixing what you sell earns more."))


func _store() -> void:
	var e := Game.eco
	_title.text = "General store"
	if e.store_stock.is_empty():
		_body.add_child(Style.wrapped("Sold out. New stock comes in every morning, and more as you level up", 18))
	for id: String in e.store_stock:
		var item: ItemData = Catalog.ITEMS[id]
		var v := _panel()
		_body.add_child(v.get_parent())
		var row := _item_row(v, id)
		var b := Style.button(Hud.money_text(item.price))
		b.custom_minimum_size.x = 96
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		b.disabled = e.money < item.price
		b.pressed.connect(func() -> void:
			if e.buy_item(id):
				Sfx.play("buy")
				Game.save()
				refresh())
		row.add_child(b)
	_body.add_child(Style.wrapped("You can wear one tool, one pair of shoes, one outfit and one charm. The stock changes every morning."))


func _item_row(into: VBoxContainer, id: String) -> HBoxContainer:
	var item: ItemData = Catalog.ITEMS[id]
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	into.add_child(row)
	row.add_child(Style.item_icon(id, 50))
	var text := VBoxContainer.new()
	text.add_theme_constant_override(&"separation", -1)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.add_child(Style.label("%s  (%s)" % [item.title, item.slot], 19))
	text.add_child(Style.wrapped(item.description, 16))
	row.add_child(text)
	return row


func _backpack() -> void:
	var e := Game.eco
	_title.text = "Your backpack"
	var sides := _pair()
	sides[0].add_child(Style.label("%d of %d slots" % [e.slots_used(), e.bag_slots()], 18))
	_goods_grid(sides[0], Style.stacks(e.bag), e.bag_slots() - e.slots_used(), Callable())
	sides[0].add_child(Style.wrapped("Each slot holds %d. Get more slots from the phone, a tool belt or the Strong back perk." % Economy.STACK))
	sides[1].add_child(Style.label("Wearing", 18))
	var gear := GridContainer.new()
	gear.columns = 2
	gear.add_theme_constant_override(&"h_separation", 10)
	gear.add_theme_constant_override(&"v_separation", 8)
	sides[1].add_child(gear)
	var places: Array[String] = Economy.SLOT_KINDS.duplicate()
	if e.stat("charms") > 0:
		places.append("charm2")
	for slot in places:
		var row := HBoxContainer.new()
		row.custom_minimum_size.x = 160
		row.add_theme_constant_override(&"separation", 8)
		gear.add_child(row)
		var id: String = e.worn.get(slot, "")
		var frame := Style.slot("", 0, false, 56)
		if id != "":
			frame.add_child(Style.item_icon(id, 44))
			frame.tooltip_text = Catalog.ITEMS[id].description
		row.add_child(frame)
		row.add_child(Style.wrapped(Catalog.ITEMS[id].title if id != "" else "No " + slot.trim_suffix("2"), 15, Style.INK if id != "" else Style.SOFT))
	var spare: Array = e.owned.filter(func(i: String) -> bool: return not i in e.worn.values())
	if not spare.is_empty():
		var v := _panel()
		_body.add_child(v.get_parent())
		v.add_child(Style.label("In your closet", 18))
		for id: String in spare:
			var row := _item_row(v, id)
			var b := Style.button("Wear")
			b.size_flags_vertical = SIZE_SHRINK_CENTER
			b.pressed.connect(func() -> void:
				if e.can_wear(id):
					e.wear(id)
				else:
					Game.toast.emit("Empty a couple of backpack slots first")
				refresh())
			row.add_child(b)
	var p := _panel(Color("dcebdf"))
	_body.add_child(p.get_parent())
	p.add_child(Style.label("Level %d perks" % e.rank, 18))
	var names: Array[String] = []
	for id: String in e.perks:
		names.append(Catalog.PERKS[id].title + (" x%d" % e.perks[id] if e.perks[id] > 1 else ""))
	p.add_child(Style.wrapped(", ".join(names) if not names.is_empty() else "None yet. You pick one each time you level up", 16, Style.INK))
