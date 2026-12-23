class_name BuildView
extends Control
## The world view: see the whole town, place things, move them, pave paths and buy land. Time stands still.

const TABS := [["homes", "Homes", "ui_homes"], ["shops", "Shops", "ui_popular"], ["farm", "Farm", "ui_green_thumb"], ["nature", "Nature", "ui_charm"],
	["paths", "Paths", "ui_light_feet"], ["land", "Land", "ui_land"]]
const SNAP := 4.0
const PAN := 520.0
const ZOOMS: Array[float] = [0.4, 0.75, 1.0, 2.0]

var town: Town
var to_world: Callable                    # screen position -> town position

var _tab := "homes"
var _tool := ""                           # "", "place", "move", "pave" or "unpave"
var _id := ""
var _look := 0
var _crop := ""                           # what the farm brush paints
var _brush := 0                           # 0 one plot, 1 a row, 2 a whole field
var _chosen := {}
var _zoom := 1
var _dragging := false                    # dragging the map
var _painting := false
var _mouse := Vector2.ZERO
var _tray := PanelContainer.new()
var _help_card := PanelContainer.new()
var _earned := Style.label("", 24, Color.WHITE)
var _facts := Style.label("", 17, Color("d9e6dc"))
var _tip := Style.wrapped("", 17, Style.INK)
var _help := Style.label("", 17, Color.WHITE)
var _tab_buttons := {}
var _cards := HBoxContainer.new()
var _panel := PanelContainer.new()
var _panel_box := VBoxContainer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	mouse_filter = MOUSE_FILTER_STOP
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 10)
	add_child(top)
	top.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	top.offset_left = 16
	top.offset_right = -16
	top.offset_top = 14
	var facts := PanelContainer.new()
	facts.add_theme_stylebox_override(&"panel", Style.panel(Color("2b3f3af2"), 14, 11))
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 0)
	col.add_child(_earned)
	col.add_child(_facts)
	facts.add_child(col)
	top.add_child(facts)
	var tip := PanelContainer.new()
	tip.size_flags_horizontal = SIZE_EXPAND_FILL
	tip.add_theme_stylebox_override(&"panel", Style.panel(Style.PAPER, 14, 9))
	var tip_row := HBoxContainer.new()
	tip_row.add_theme_constant_override(&"separation", 12)
	tip_row.add_child(Style.picture("portrait_12", 50))
	var said := VBoxContainer.new()
	said.size_flags_horizontal = SIZE_EXPAND_FILL
	said.size_flags_vertical = SIZE_SHRINK_CENTER
	said.add_theme_constant_override(&"separation", -1)
	said.add_child(Style.label("Beatrix, town planner", 14, Style.SOFT))
	said.add_child(_tip)
	tip_row.add_child(said)
	tip.add_child(tip_row)
	top.add_child(tip)
	var done := Style.button("Done  [B]")
	done.custom_minimum_size.x = 120
	done.size_flags_vertical = SIZE_SHRINK_CENTER
	done.pressed.connect(close)
	top.add_child(done)

	var tray := _tray
	tray.add_theme_stylebox_override(&"panel", Style.panel(Color("2b3f3af7"), 0, 10))
	add_child(tray)
	tray.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	tray.grow_vertical = GROW_DIRECTION_BEGIN
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 8)
	tray.add_child(rows)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override(&"separation", 6)
	rows.add_child(bar)
	for t: Array in TABS:
		var b := Style.button(t[1])
		b.icon = Art.picture(t[2])
		b.expand_icon = true
		b.custom_minimum_size.x = 112
		b.pressed.connect(_show_tab.bind(t[0]))
		bar.add_child(b)
		_tab_buttons[t[0]] = b
	_help_card.add_theme_stylebox_override(&"panel", Style.panel(Color("2b3f3ae0"), 10, 8))
	_help_card.add_child(_help)
	add_child(_help_card)
	Style.ignore_mouse(_help_card)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 142
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rows.add_child(scroll)
	_cards.add_theme_constant_override(&"separation", 8)
	scroll.add_child(_cards)

	_panel.add_theme_stylebox_override(&"panel", Style.panel(Style.PAPER, 14, 12))
	_panel.custom_minimum_size.x = 240
	_panel_box.add_theme_constant_override(&"separation", 6)
	_panel.add_child(_panel_box)
	_panel.visible = false
	add_child(_panel)
	Game.state_changed.connect(func(s: int) -> void:
		visible = s == Game.State.BUILD
		if visible:
			_set_zoom(1)
			_drop_tool()
			if Game.build_tab != "":
				_tab = Game.build_tab
				Game.build_tab = ""
				if _tab == "farm":
					town.plan_cam.position = Vector2(150, 200)
					_set_zoom(3)
					_crop = "wheat"
					_tool = "paint"
			_show_tab(_tab)
		else:
			_clear_plan())


func close() -> void:
	Game.set_state(Game.State.PLAYING)
	Game.save()


func _clear_plan() -> void:
	town.plan.ghost = null
	town.plan.brush = Rect2()
	town.plan.chosen = Rect2()
	town.plan.plots_lit = []
	if not visible:
		town.plan.farming = false


func _drop_tool() -> void:
	_tool = ""
	_id = ""
	_chosen = {}
	_painting = false
	_panel.visible = false
	_clear_plan()


# ---------------------------------------------------------------- the tray

func _show_tab(tab: String) -> void:
	_tab = tab
	for t: String in _tab_buttons:
		_tab_buttons[t].add_theme_stylebox_override(&"normal", Style.panel(Style.GREEN if t == tab else Color("ffffff22"), 10, 7))
	for c in _cards.get_children():
		_cards.remove_child(c)
		c.queue_free()
	town.plan.farming = tab == "farm"
	if tab == "farm":
		for g in Game.eco.unlocked_goods(Economy.CROPS):
			_card(Catalog.GOODS[g].title, "icon_big_" + g, "Paint", "$%d each" % Game.eco.coins_for(g), _tool == "paint" and _crop == g, true, _use_crop.bind(g))
		_card("Anything", "ui_build", "Paint", "Uses the F key", _tool == "paint" and _crop == "", true, _use_crop.bind(""))
	match tab:
		"paths":
			_card("Stone path", "ground_cobble", "$%d a square" % Economy.PATH_COST, "You walk 15% faster on it", _tool == "pave", true, _use_tool.bind("pave", ""))
			_card("Remove path", "ui_build", "Free", "Lift the stones again", _tool == "unpave", true, _use_tool.bind("unpave", ""))
		"land":
			for piece in Economy.LAND:
				if piece.cost == 0:
					continue
				var mine: bool = piece.id in Game.eco.land
				var low: bool = Game.eco.rank < piece.level
				var price := "Yours" if mine else ("Level %d" % piece.level if low else Hud.money_text(piece.cost))
				_card(piece.title, "ui_land", price, "", false, not mine and not low and Game.eco.money >= piece.cost, _buy_land.bind(piece))
		_:
			for id: String in Catalog.BUILDINGS:
				var b: BuildingData = Catalog.BUILDINGS[id]
				if b.category != tab or id == "home":
					continue
				var why := Game.eco.why_not_build(id)
				var slot := (b.sprite if b.sprite != "" else "b_" + id) + ("0" if b.looks > 1 else "")
				_card(b.title, slot, Hud.money_text(Game.eco.building_cost(id)) if why == "" or why.begins_with("$") else why,
					_gives(b), _tool == "place" and _id == id, why == "", _use_tool.bind("place", id))
	_refresh_facts()


func _gives(b: BuildingData) -> String:
	var parts: Array[String] = []
	if b.people > 0:
		parts.append("%d people" % b.people)
	if b.charm > 0:
		parts.append("+%d charm" % b.charm)
	return ", ".join(parts)


func _card(title: String, slot: String, price: String, note: String, on: bool, can: bool, pressed: Callable) -> void:
	var c := PanelContainer.new()
	var look := Style.panel(Color("dcf0df") if on else (Style.PAPER if can else Color("cfc6b2")), 12, 8)
	look.border_color = Color("ffd25e")
	look.set_border_width_all(3 if on else 0)
	c.add_theme_stylebox_override(&"panel", look)
	c.custom_minimum_size = Vector2(132, 132)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_child(v)
	var art := Style.picture(slot, 58)
	art.modulate.a = 1.0 if can or on else 0.55
	v.add_child(art)
	for part: Array in [[title, 16, Style.INK], [note, 13, Style.SOFT], [price, 16, Style.GREEN if can else Style.RED]]:
		if part[0] == "":
			continue
		var l := Style.label(part[0], part[1], part[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	Style.ignore_mouse(c)
	c.mouse_filter = MOUSE_FILTER_PASS
	c.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	c.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if can:
				pressed.call()
			else:
				Sfx.play("no"))
	_cards.add_child(c)


func _use_tool(which: String, id: String) -> void:
	var same := _tool == which and _id == id
	_drop_tool()
	if not same:
		_tool = which
		_id = id
		_look = randi() % Catalog.BUILDINGS[id].looks if id != "" else 0
	_show_tab(_tab)


func _use_crop(g: String) -> void:
	var same := _tool == "paint" and _crop == g
	_drop_tool()
	if not same:
		_tool = "paint"
		_crop = g
	_show_tab(_tab)


func _buy_land(piece: Dictionary) -> void:
	if Game.eco.buy_land(piece.id):
		Sfx.play("goal")
		town.refresh_town()
		town.plan_cam.position = (piece.area as Rect2).get_center()
		_show_tab(_tab)


func _refresh_facts() -> void:
	var e := Game.eco
	_earned.text = Hud.money_text(e.money)
	_facts.text = "%d people, room for %d\nCharm %d, prices +%d%%" % [e.pop, e.housing(), e.charm(), roundi(e.charm_bonus() * 100)]
	_tip.text = e.advice()


# ---------------------------------------------------------------- the mouse

func _ghost_texture() -> Texture2D:
	if _tool == "move":
		return Art.building(_chosen)
	return Art.building({"id": _id, "look": _look})


func _snapped(at: Vector2) -> Vector2:
	return at.snapped(Vector2(SNAP, SNAP))


func _why_not(id: String, at: Vector2, ignore := -1) -> String:
	if Economy.footprint(id, at).grow(7).has_point(town.player.position) and not Catalog.BUILDINGS[id].flat:
		return "You're standing there"
	return Game.eco.can_place(id, at, ignore)


func _process(delta: float) -> void:
	if not visible:
		return
	var pan := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	_move_map(pan * PAN * delta / town.plan_cam.zoom.x)
	var at: Vector2 = to_world.call(_mouse)
	town.plan.ghost = null
	town.plan.brush = Rect2()
	match _tool:
		"place", "move":
			var id: String = _chosen.id if _tool == "move" else _id
			var spot := _snapped(at)
			var why := _why_not(id, spot, _chosen.get("key", -1))
			town.plan.ghost = _ghost_texture()
			town.plan.ghost_at = spot
			town.plan.ghost_size = Catalog.BUILDINGS[id].footprint
			town.plan.ghost_ok = why == ""
			var turn := "   R  other look" if _tool == "place" and Catalog.BUILDINGS[id].looks > 1 else ""
			_help.text = (Catalog.BUILDINGS[id].description if why == "" else why) + turn + "   Right-click  stop"
		"paint":
			var i := Game.eco.plot_under(at)
			town.plan.plots_lit = Game.eco.same_group(i, _brush) if i >= 0 else []
			_help.text = "Click or drag to paint %s   R  brush: %s   Right-click  stop" % [
				Catalog.GOODS[_crop].title.to_lower() if _crop != "" else "over your plans", ["one plot", "a row", "the whole field"][_brush]]
			if _painting:
				for k: int in town.plan.plots_lit:
					Game.eco.paint(k, _crop)
		"pave", "unpave":
			var cell := Vector2i((at / Economy.CELL).floor())
			town.plan.brush = Rect2(Vector2(cell * Economy.CELL), Vector2.ONE * Economy.CELL)
			town.plan.brush_ok = true
			_help.text = "Hold and drag to %s   Right-click  stop" % ("lay the path" if _tool == "pave" else "lift it")
			if _painting and Game.eco.set_path(cell, _tool == "pave"):
				town.placed.queue_redraw()
				_refresh_facts()
		_:
			_help.text = "Click anything to move or remove it   WASD or right-drag  look around   Wheel  zoom"
	_place_help()


func _place_help() -> void:
	_help_card.reset_size()
	_help_card.position = Vector2((size.x - _help_card.size.x) / 2.0, size.y - _tray.size.y - _help_card.size.y - 8)


func _move_map(by: Vector2) -> void:
	var cam := town.plan_cam
	var half := size / 2.0 / cam.zoom.x
	# Keep the map in the gap between the top bar and the tray
	var low := Vector2(half.x, half.y - 112.0 / cam.zoom.x)
	var high := Vector2(Town.SIZE) - Vector2(half.x, half.y - (_tray.size.y + 44.0) / cam.zoom.x)
	var to := cam.position + by
	for axis in 2:
		to[axis] = clampf(to[axis], low[axis], high[axis]) if low[axis] < high[axis] else (low[axis] + high[axis]) / 2.0
	cam.position = to


func _set_zoom(i: int) -> void:
	_zoom = clampi(i, 0, ZOOMS.size() - 1)
	var z := ZOOMS[_zoom]
	if _zoom == 0:                    # the whole map at once
		z = minf(size.x / Town.SIZE.x, (size.y - 112.0 - _tray.size.y - 44.0) / Town.SIZE.y)
	town.plan_cam.zoom = Vector2.ONE * z
	_move_map(Vector2.ZERO)
	town.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if z < 1.0 else CanvasItem.TEXTURE_FILTER_PARENT_NODE


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_mouse = event.position
	if event is InputEventMouseMotion and _dragging:
		_move_map(-event.relative / town.plan_cam.zoom.x)
		return
	var click := event as InputEventMouseButton
	if click == null:
		return
	match click.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			if click.pressed:
				_set_zoom(_zoom + 1)
		MOUSE_BUTTON_WHEEL_DOWN:
			if click.pressed:
				_set_zoom(_zoom - 1)
		MOUSE_BUTTON_RIGHT:
			_dragging = click.pressed
			if click.pressed and _tool != "":
				_drop_tool()
				_show_tab(_tab)
		MOUSE_BUTTON_MIDDLE:
			_dragging = click.pressed
		MOUSE_BUTTON_LEFT:
			_painting = click.pressed and _tool in ["pave", "unpave", "paint"]
			if click.pressed and not _painting:
				_click(to_world.call(click.position))


func _click(at: Vector2) -> void:
	match _tool:
		"place":
			var spot := _snapped(at)
			if _why_not(_id, spot) != "" or Game.eco.build(_id, spot, _look).is_empty():
				Sfx.play("no")
				return
			Sfx.play("buy")
			town.refresh_town()
			if Catalog.BUILDINGS[_id].looks > 1:
				_look += 1
			if Game.eco.why_not_build(_id) != "":
				_drop_tool()
			_show_tab(_tab)
		"move":
			if _why_not(_chosen.id, _snapped(at), _chosen.key) != "" or not Game.eco.move_building(_chosen, _snapped(at)):
				Sfx.play("no")
				return
			Sfx.play("drop")
			town.refresh_town()
			_drop_tool()
		_:
			_choose(at)


func _choose(at: Vector2) -> void:
	## Picks whatever is under the mouse, the front one first.
	_drop_tool()
	for p: Dictionary in Game.eco.placed:
		var art := Art.building(p)
		var r := Rect2(p.x - art.get_width() / 2.0, p.y - art.get_height(), art.get_width(), art.get_height())
		if r.has_point(at) and (_chosen.is_empty() or p.y > _chosen.y):
			_chosen = p
			town.plan.chosen = r
	if _chosen.is_empty():
		return
	for c in _panel_box.get_children():
		_panel_box.remove_child(c)
		c.queue_free()
	var b: BuildingData = Catalog.BUILDINGS[_chosen.id]
	var title := b.title
	if _chosen.has("h"):
		var head := HBoxContainer.new()
		head.add_theme_constant_override(&"separation", 8)
		head.add_child(Style.picture("portrait_%d" % _chosen.h, 48))
		var whose := Style.wrapped("%s's %s" % [Economy.NEIGHBORS[_chosen.h], b.title.to_lower()], 18, Style.INK)
		whose.custom_minimum_size.x = 160
		head.add_child(whose)
		_panel_box.add_child(head)
	else:
		_panel_box.add_child(Style.label(title, 20))
	var about := Style.wrapped(b.description, 15)
	about.custom_minimum_size.x = 216
	_panel_box.add_child(about)
	var gives := _gives(b)
	if gives != "":
		_panel_box.add_child(Style.label(gives, 15, Style.GREEN))
	var move := Style.button("Move")
	move.pressed.connect(func() -> void:
		_tool = "move"
		_panel.visible = false)
	_panel_box.add_child(move)
	if _chosen.id != "home":
		var back := Game.eco.refund(_chosen)
		var gone := Style.button("Remove, get $%d back" % back if back > 0 else "Remove", Style.LINE, Style.RED)
		gone.pressed.connect(func() -> void:
			Game.eco.remove(_chosen)
			Sfx.play("drop")
			town.refresh_town()
			_drop_tool()
			_show_tab(_tab))
		_panel_box.add_child(gone)
	_panel.visible = true
	await get_tree().process_frame      # text needs a moment to wrap
	_panel.reset_size()
	_panel.position = (_mouse + Vector2(24, -60)).clamp(Vector2(12, 100), size - _panel.get_combined_minimum_size() - Vector2(12, 230))


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"close") and _tool + _id != "":
		_drop_tool()
		_show_tab(_tab)
	elif event.is_action_pressed(&"build") or event.is_action_pressed(&"plan_farm") or event.is_action_pressed(&"close"):
		close()
	elif event.is_action_pressed(&"switch_recipe") and _tool == "paint":
		_brush = (_brush + 1) % 3
	elif event.is_action_pressed(&"switch_recipe") and _tool == "place":
		_look += 1
	else:
		return
	get_viewport().set_input_as_handled()
