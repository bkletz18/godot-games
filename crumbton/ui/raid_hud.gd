class_name RaidHud
extends Control
## Hearts, throwables and loot during a break-in, plus the mouse controls.

var raid: Raid
var town: Town
var to_world: Callable

var _hearts := Style.label("", 30, Color("ff6b5e"))
var _items := HBoxContainer.new()
var _bread := Style.label("", 20, Color.WHITE)
var _pies := Style.label("", 20, Color.WHITE)
var _loot := Style.label("", 20, Color("ffe2a8"))
var _tip := Style.label("", 18, Style.INK)
var _tip_card := PanelContainer.new()
var _keys := Style.label("Click  throw bread to lure guards     Right-click  throw a pie to knock one out     Shift  dash", 15, Color.WHITE)
var _end := PanelContainer.new()
var _end_title := Style.label("", 34)
var _end_text := Style.wrapped("", 18, Style.INK)
var _red := ColorRect.new()
var _mouse := Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	mouse_filter = MOUSE_FILTER_STOP
	_red.color = Color(1, 0.15, 0.1, 0.0)
	_red.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_red)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override(&"panel", Style.panel(Color("1f2433ee"), 14, 12))
	card.position = Vector2(16, 16)
	add_child(card)
	_items.add_theme_constant_override(&"separation", 10)
	card.add_child(_items)
	_items.add_child(_hearts)
	for pair: Array in [["bread", _bread], ["pie", _pies]]:
		_items.add_child(Style.icon(pair[0], 30))
		_items.add_child(pair[1])
	_items.add_child(Style.picture("raid_cash", 28))
	_items.add_child(_loot)
	_keys.add_theme_color_override(&"font_outline_color", Style.INK)
	_keys.add_theme_constant_override(&"outline_size", 6)
	add_child(_keys)
	_keys.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	_keys.grow_horizontal = GROW_DIRECTION_BOTH
	_keys.grow_vertical = GROW_DIRECTION_BEGIN
	_keys.position.y -= 14
	_tip_card.add_theme_stylebox_override(&"panel", Style.panel(Style.PAPER, 10, 9))
	_tip_card.add_child(_tip)
	add_child(_tip_card)
	_end.add_theme_stylebox_override(&"panel", Style.panel(Style.PAPER, 20, 24))
	_end.custom_minimum_size.x = 520
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 12)
	col.add_child(_end_title)
	_end_text.custom_minimum_size.x = 470
	col.add_child(_end_text)
	var b := Style.button("Go home")
	b.pressed.connect(_leave)
	col.add_child(b)
	_end.add_child(col)
	add_child(_end)
	for c: Control in [_red, card, _keys, _tip_card]:
		Style.ignore_mouse(c)
	raid.finished.connect(_show_end)
	Game.state_changed.connect(func(s: int) -> void:
		var on := s == Game.State.RAID
		if on and not visible:
			town.process_mode = Node.PROCESS_MODE_DISABLED
			town.visible = false
			_end.visible = false
			raid.begin(Game.raid_target)
		visible = on)


func _show_end(won: bool, text: String) -> void:
	_end_title.text = ("MegaLoaf is finished!" if raid.target == "hq" and raid.has_page else "Clean getaway!") if won else "Caught!"
	_end_text.text = text
	_end.visible = true
	await get_tree().process_frame
	_end.reset_size()
	_end.position = (size - _end.size) / 2.0


func _leave() -> void:
	raid.close()
	town.visible = true
	town.process_mode = Node.PROCESS_MODE_PAUSABLE
	town.leave_home()
	Game.save()
	Game.set_state(Game.State.PLAYING)


func _process(_delta: float) -> void:
	if not visible or not raid.active:
		return
	_hearts.text = "♥".repeat(maxi(0, raid.hero.hearts)) + "♡".repeat(3 - maxi(0, raid.hero.hearts))
	_bread.text = str(raid.breads)
	_pies.text = str(raid.pies)
	_loot.text = "$%d%s" % [raid.loot, "  + recipe" if raid.has_page else ""]
	_red.color.a = 0.0 if raid.alarm <= 0.0 else 0.07 + 0.06 * sin(Time.get_ticks_msec() / 130.0)
	var text := raid.prompt()
	_tip_card.visible = text != ""
	if text != "":
		_tip.text = text
		_tip_card.reset_size()
		_tip_card.position = Vector2((size.x - _tip_card.size.x) / 2.0, size.y - 110)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_mouse = event.position
	var click := event as InputEventMouseButton
	if click and click.pressed and raid.active:
		if click.button_index == MOUSE_BUTTON_LEFT:
			raid.throw_bread(to_world.call(_mouse))
		elif click.button_index == MOUSE_BUTTON_RIGHT:
			raid.throw_pie(to_world.call(_mouse))


func _unhandled_input(event: InputEvent) -> void:
	if visible and _end.visible and (event.is_action_pressed(&"close") or event.is_action_pressed(&"interact")):
		get_viewport().set_input_as_handled()
		_leave()
