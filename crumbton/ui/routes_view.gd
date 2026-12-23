class_name RoutesView
extends Control
## The region map: buy trucks, set up routes and see how MegaLoaf is doing. Time keeps running while it's open.

const MEGA := Color("e0702a")

var _town := "pinewood"
var _map := TextureRect.new()
var _pins := {}
var _trucks: Array[TextureRect] = []
var _side := VBoxContainer.new()
var _fleet := HBoxContainer.new()
var _money := Style.label("", 26, Style.GREEN)
var _clock := Style.label("", 16, Style.SOFT)
var _alert := PanelContainer.new()
var _alert_box := VBoxContainer.new()
var _shown := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	var back := ColorRect.new()
	back.color = Color("22332f")
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(back)
	var all := VBoxContainer.new()
	all.add_theme_constant_override(&"separation", 10)
	add_child(all)
	all.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	all.offset_left = 16
	all.offset_right = -16
	all.offset_top = 12
	all.offset_bottom = -12
	var middle := HBoxContainer.new()
	middle.add_theme_constant_override(&"separation", 12)
	middle.size_flags_vertical = SIZE_EXPAND_FILL
	all.add_child(middle)
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override(&"panel", Style.panel(Color("6b4532"), 12, 6))
	middle.add_child(frame)
	_map.texture = Art.picture("region")
	_map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map.stretch_mode = TextureRect.STRETCH_SCALE
	_map.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_child(_map)
	for id: String in Catalog.TOWNS:
		var b := Style.button(Catalog.TOWNS[id].title)
		b.pressed.connect(func() -> void:
			_town = id
			_fill())
		_map.add_child(b)
		_pins[id] = b
	var home := Style.label("Crumbton", 17, Color.WHITE)
	home.add_theme_color_override(&"font_outline_color", Style.INK)
	home.add_theme_constant_override(&"outline_size", 7)
	_map.add_child(home)
	_pins["home"] = home
	for i in Empire.MOST_TRUCKS:
		var t := TextureRect.new()
		t.texture = Art.picture("longtruck")
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		t.visible = false
		_map.add_child(t)
		_trucks.append(t)
	_alert.add_theme_stylebox_override(&"panel", Style.panel(Style.PAPER, 14, 14))
	_alert_box.add_theme_constant_override(&"separation", 8)
	_alert.add_child(_alert_box)
	_map.add_child(_alert)

	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 372
	panel.add_theme_stylebox_override(&"panel", Style.panel(Style.PAPER, 14, 14))
	middle.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 8)
	panel.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 10)
	_money.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(_money)
	top.add_child(_clock)
	var x := Style.button("Close  [T]", Style.LINE, Style.INK)
	x.pressed.connect(close)
	top.add_child(x)
	col.add_child(top)
	_side.add_theme_constant_override(&"separation", 7)
	var side_scroll := ScrollContainer.new()
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_side.size_flags_horizontal = SIZE_EXPAND_FILL
	side_scroll.add_child(_side)
	col.add_child(side_scroll)

	var tray := PanelContainer.new()
	tray.add_theme_stylebox_override(&"panel", Style.panel(Color("2b3f3a"), 14, 10))
	tray.custom_minimum_size.y = 190
	all.add_child(tray)
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tray.add_child(scroll)
	_fleet.add_theme_constant_override(&"separation", 10)
	scroll.add_child(_fleet)
	Game.state_changed.connect(func(s: int) -> void:
		visible = s == Game.State.ROUTES
		if visible:
			_shown = ""
			_fill())


func close() -> void:
	Game.set_state(Game.State.PLAYING)


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"close") or event.is_action_pressed(&"routes")):
		get_viewport().set_input_as_handled()
		close()


static func along(road: PackedVector2Array, share: float) -> Vector2:
	## A point part of the way along a road.
	var total := 0.0
	for i in range(1, road.size()):
		total += road[i - 1].distance_to(road[i])
	var left := total * clampf(share, 0.0, 1.0)
	for i in range(1, road.size()):
		var part := road[i - 1].distance_to(road[i])
		if left <= part:
			return road[i - 1].lerp(road[i], left / maxf(part, 0.0001))
		left -= part
	return road[-1]


func _process(_delta: float) -> void:
	if not visible:
		return
	var e := Game.eco
	_money.text = Hud.money_text(e.money)
	_clock.text = "Day %d, %s" % [e.day, Hud.time_text(e.clock)]
	for id: String in Catalog.TOWNS:
		var spot := Catalog.TOWNS[id].road[-1] * _map.size
		var b: Button = _pins[id]
		b.position = (spot - Vector2(b.size.x / 2.0, 58)).clamp(Vector2(4, 4), _map.size - b.size - Vector2(4, 4))
	_pins["home"].position = Vector2(0.45, 0.54) * _map.size - Vector2(40, 0)
	for i in _trucks.size():
		var there: bool = i < e.empire.fleet.size() and e.empire.fleet[i].state != "home"
		_trucks[i].visible = there
		if there:
			var f: Dictionary = e.empire.fleet[i]
			var info: TownData = Catalog.TOWNS[f.town]
			var gone := 1.0 - clampf(f.t / info.trip, 0.0, 1.0)
			var share := gone if f.state == "out" else 1.0 - gone
			var at := along(info.road, share) * _map.size
			_trucks[i].flip_h = (along(info.road, share + 0.03).x < along(info.road, share - 0.03).x) == (f.state == "out")
			_trucks[i].position = at - _trucks[i].size / 2.0 - Vector2(0, 10)
	# Only rebuild the panels when something you can see has changed
	var key := "%s|%d|%d|%d" % [_town, e.money / 25, e.rank, e.empire.needs_you()]
	for f: Dictionary in e.empire.fleet:
		key += "%s%s%s%s%d" % [f.state, f.on, f.town, f.goods, Economy.count(f.cargo)]
	for id: String in e.empire.towns:
		key += "%d%s" % [e.empire.towns[id].share, e.empire.towns[id].supply]
	if key != _shown:
		_shown = key
		_fill()
	for i in e.empire.fleet.size():
		var card := _fleet.get_child(i)
		if card.has_meta(&"status"):
			(card.get_meta(&"status") as Label).text = _status(e.empire.fleet[i])


func _clear(box: Node) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _fill() -> void:
	_show_town()
	_show_fleet()
	_show_alert()
	var e := Game.eco
	for id: String in Catalog.TOWNS:
		var t: Dictionary = e.empire.towns[id]
		var color := Style.GREEN if t.free else (MEGA.darkened(0.1) if e.empire.is_open(id, e) else Color("6d6a66"))
		var b: Button = _pins[id]
		b.text = Catalog.TOWNS[id].title + ("" if e.empire.is_open(id, e) else "  Level %d" % Catalog.TOWNS[id].unlock_level)
		for look: StringName in [&"normal", &"hover", &"pressed"]:
			var box := Style.panel(color, 10, 7)
			box.border_color = Color("ffe9bd")
			box.set_border_width_all(3 if id == _town else 0)
			b.add_theme_stylebox_override(look, box)


func _bar(share: float, color: Color) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.custom_minimum_size.y = 12
	p.value = share
	p.add_theme_stylebox_override(&"background", Style.panel(Color("cfe3d2"), 6, 0))
	p.add_theme_stylebox_override(&"fill", Style.panel(color, 6, 0))
	return p


func _show_town() -> void:
	_clear(_side)
	var e := Game.eco
	var info: TownData = Catalog.TOWNS[_town]
	var t: Dictionary = e.empire.towns[_town]
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 12)
	head.add_child(Style.picture("face_" + _town, 72))
	var who := VBoxContainer.new()
	who.size_flags_horizontal = SIZE_EXPAND_FILL
	who.add_theme_constant_override(&"separation", 0)
	who.add_child(Style.label(info.title, 23))
	who.add_child(Style.wrapped("%s: \"%s\"" % [info.contact, info.about], 14))
	head.add_child(who)
	_side.add_child(head)
	_side.add_child(Style.label("MegaLoaf is gone from here" if t.free else "MegaLoaf holds %d%%, so prices are %d%% lower" % [ceili(t.share), roundi(t.share / 2.0)], 15, Style.GREEN if t.free else MEGA.darkened(0.2)))
	_side.add_child(_bar(t.share, MEGA))
	_side.add_child(Style.label("They pay extra for", 15, Style.SOFT))
	var wants := HBoxContainer.new()
	wants.add_theme_constant_override(&"separation", 5)
	for g: String in info.wants:
		wants.add_child(Style.icon(g, 30))
		wants.add_child(Style.label("$%d" % roundi(e.empire.price(_town, g, e)), 17))
	_side.add_child(wants)
	var supply := PanelContainer.new()
	supply.add_theme_stylebox_override(&"panel", Style.panel(Color("dcebdf") if t.supply else Color("f0e4c9"), 12, 10))
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override(&"separation", 1)
	sv.add_child(Style.label("Supply line: " + info.supply_title, 16))
	sv.add_child(Style.wrapped(info.supply_text + (". Open!" if t.supply else ". Deliver %d more things to open it" % maxi(0, Empire.TRUST_NEEDED - t.trust)), 14))
	supply.add_child(sv)
	_side.add_child(supply)
	for id: String in [_town, "home"] + (["hq"] if e.empire.freed() == e.empire.towns.size() or e.testing else []):
		var why := e.empire.can_raid(id, e)
		if id == "home" and e.empire.home_share <= 0.0 and not e.testing or why == "MegaLoaf has left" or why == "MegaLoaf is gone":
			continue
		var place: String = {"home": "the Crumbton store (%d%%)" % ceili(e.empire.home_share), "hq": "MegaLoaf Tower"}.get(id, "their store here")
		var b := Style.button("Break into " + place if why == "" else why, MEGA.darkened(0.15))
		b.disabled = why != ""
		b.pressed.connect(func() -> void: Game.open_raid(id))
		_side.add_child(b)
	if not t.free or e.empire.home_share > 0.0:
		_side.add_child(Style.wrapped("Break-ins steal back recipes. If you're caught, you lose whatever is in your backpack.", 13))


func _status(f: Dictionary) -> String:
	if f.event != "":
		return "Waiting for you"
	match f.state:
		"out": return "Driving, %ds" % ceili(f.t)
		"back": return "Coming home, %ds" % ceili(f.t)
	if not f.on:
		return "Parked"
	if f.town == "":
		return "Pick a town"
	if f.goods.is_empty():
		return "Pick some cargo"
	return "Loading %d of %d" % [Economy.count(f.cargo), Game.eco.empire.size(Game.eco)]


func _show_fleet() -> void:
	_clear(_fleet)
	var e := Game.eco
	for i in e.empire.fleet.size():
		var f: Dictionary = e.empire.fleet[i]
		var p := PanelContainer.new()
		p.add_theme_stylebox_override(&"panel", Style.panel(Style.PAPER, 12, 10))
		p.custom_minimum_size.x = 424
		var v := VBoxContainer.new()
		v.add_theme_constant_override(&"separation", 5)
		p.add_child(v)
		var top := HBoxContainer.new()
		top.add_theme_constant_override(&"separation", 8)
		top.add_child(Style.picture("longtruck", 54))
		var names := VBoxContainer.new()
		names.add_theme_constant_override(&"separation", -3)
		names.size_flags_horizontal = SIZE_EXPAND_FILL
		names.add_child(Style.label("Truck %d%s" % [i + 1, " to " + Catalog.TOWNS[f.town].title if f.town != "" else ""], 17))
		var status := Style.label(_status(f), 14, Style.SOFT)
		names.add_child(status)
		p.set_meta(&"status", status)
		top.add_child(names)
		var go := Style.button("Running" if f.on else "Stopped", Style.GREEN if f.on else Style.SOFT)
		go.pressed.connect(func() -> void:
			f.on = not f.on
			_fill())
		top.add_child(go)
		v.add_child(top)
		var towns := HFlowContainer.new()
		towns.add_theme_constant_override(&"h_separation", 4)
		towns.add_theme_constant_override(&"v_separation", 4)
		for id: String in Catalog.TOWNS:
			if not e.empire.is_open(id, e):
				continue
			var on: bool = f.town == id
			var b := Style.button("", Style.GREEN if on else Style.LINE)
			b.icon = Art.picture("face_" + id)
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.tooltip_text = "Send it to " + Catalog.TOWNS[id].title
			b.add_theme_stylebox_override(&"disabled", Style.panel(Style.GREEN if on else Style.LINE, 10, 3))
			b.add_theme_stylebox_override(&"normal", Style.panel(Style.GREEN if on else Style.LINE, 10, 3))
			b.add_theme_stylebox_override(&"hover", Style.panel(Color("8fd0b5"), 10, 3))
			b.custom_minimum_size = Vector2(46, 42)
			b.modulate.a = 1.0 if on or f.state == "home" else 0.5
			b.disabled = f.state != "home"
			b.pressed.connect(func() -> void:
				f.town = id
				f.on = true
				_town = id
				_fill())
			towns.add_child(b)
		v.add_child(towns)
		var goods := HFlowContainer.new()
		goods.add_theme_constant_override(&"h_separation", 4)
		goods.add_theme_constant_override(&"v_separation", 4)
		for g in e.unlocked_goods(Economy.GOODS):
			var on: bool = g in f.goods
			var s := Style.slot(g, 1, on, 30)
			s.get_child(1).queue_free()
			s.modulate.a = 1.0 if on else 0.5
			Style.ignore_mouse(s)
			s.mouse_filter = MOUSE_FILTER_STOP
			s.mouse_default_cursor_shape = CURSOR_POINTING_HAND
			s.tooltip_text = "%s%s" % [Catalog.GOODS[g].title, ", $%d there" % roundi(e.empire.price(f.town, g, e)) if f.town != "" else ""]
			s.gui_input.connect(func(ev: InputEvent) -> void:
				if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
					if on:
						f.goods.erase(g)
					else:
						f.goods.append(g)
					_fill())
			goods.add_child(s)
		v.add_child(goods)
		_fleet.add_child(p)
	if e.empire.fleet.size() < Empire.MOST_TRUCKS:
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.custom_minimum_size.x = 210
		var b := Style.button("Buy a truck, " + Hud.money_text(e.empire.truck_cost()))
		b.disabled = e.money < e.empire.truck_cost()
		b.pressed.connect(func() -> void:
			if e.empire.buy_truck(e):
				Sfx.play("buy")
				_fill())
		v.add_child(b)
		var note := Style.wrapped("Costs $%d a day. Pick a town and cargo, and it keeps going back and forth" % Empire.TRUCK_UPKEEP, 14, Color("d9e6dc"))
		v.add_child(note)
		if e.next_cost("fleet") > 0 and not e.empire.fleet.is_empty():
			var up := Style.button("Bigger trucks, " + Hud.money_text(e.next_cost("fleet")), Style.PAPER, Style.INK)
			up.disabled = e.money < e.next_cost("fleet")
			up.tooltip_text = Catalog.UPGRADES["fleet"].descriptions[e.up.fleet]
			up.pressed.connect(func() -> void:
				if Game.buy("fleet"):
					Sfx.play("buy")
					_fill())
			v.add_child(up)
		_fleet.add_child(v)


func _show_alert() -> void:
	_clear(_alert_box)
	var e := Game.eco
	var i := e.empire.needs_you()
	_alert.visible = i >= 0
	if i < 0:
		return
	var f: Dictionary = e.empire.fleet[i]
	var what: Array = Empire.EVENTS[f.event]
	_alert_box.add_child(Style.label("Truck %d, on the road to %s" % [i + 1, Catalog.TOWNS[f.town].title], 15, Style.SOFT))
	_alert_box.add_child(Style.label(what[0], 21))
	for option in 2:
		var text: String = what[option + 1]
		var b := Style.button(text % e.empire.toll(e) if "%d" in text else text, Style.GREEN if option == 0 else Style.SOFT)
		b.disabled = option == 0 and "%d" in text and e.money < e.empire.toll(e)
		b.pressed.connect(func() -> void:
			e.empire.choose(i, option, e)
			_fill())
		_alert_box.add_child(b)
	_alert.reset_size()
	_alert.position = Vector2((_map.size.x - _alert.get_combined_minimum_size().x) / 2.0, 14)
