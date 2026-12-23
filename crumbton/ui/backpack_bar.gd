class_name BackpackBar
extends HBoxContainer
## The row of backpack slots along the bottom. Click one, or press its number, to choose what to sell.

var _shown := ""


func _ready() -> void:
	add_theme_constant_override(&"separation", 5)


func _process(_delta: float) -> void:
	var e := Game.eco
	var key := "%s%d%s%s" % [e.bag, e.bag_slots(), Game.selected, e.seed_choice]
	if key == _shown:
		return
	_shown = key
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var stacks := Style.stacks(e.bag)
	var square := 54 if e.bag_slots() <= 11 else 46
	for i in e.bag_slots():
		var filled := i < stacks.size()
		var good: String = stacks[i][0] if filled else ""
		var s := Style.slot(good, stacks[i][1] if filled else 0, filled and good == Game.selected, square)
		Style.ignore_mouse(s)
		s.mouse_filter = MOUSE_FILTER_STOP
		s.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				choose(i))
		add_child(s)


func choose(i: int) -> void:
	var stacks := Style.stacks(Game.eco.bag)
	if i >= stacks.size():
		return
	Game.selected = "" if Game.selected == stacks[i][0] else stacks[i][0]


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if Game.state == Game.State.PLAYING and k.pressed and k.physical_keycode >= KEY_1 and k.physical_keycode <= KEY_9:
		choose(k.physical_keycode - KEY_1)
