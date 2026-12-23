class_name OvenPlans
extends RefCounted
## The row of recipe buttons for each oven, used by the phone and the oven window.


static func add_to(into: VBoxContainer, changed: Callable) -> void:
	var e := Game.eco
	for k in e.oven_total():
		var o: Dictionary = e.ovens[k]
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 6)
		into.add_child(row)
		var name_col := VBoxContainer.new()
		name_col.add_theme_constant_override(&"separation", -3)
		name_col.custom_minimum_size.x = 112
		name_col.add_child(Style.label("Oven %d" % (k + 1), 17))
		name_col.add_child(Style.label("%d %s, %ds" % [o.n, o.good, ceili(o.left)] if o.good != "" else _waiting(e, k), 13, Style.SOFT))
		row.add_child(name_col)
		var plans: Array = e.unlocked_goods(Economy.BAKED)
		for g: String in plans:
			var on: bool = o.plan == g
			var s := Style.slot(g, 1, on, 44)
			s.get_child(1).queue_free()
			s.modulate.a = 1.0 if on else 0.55
			s.tooltip_text = Catalog.GOODS[g].title
			Style.ignore_mouse(s)
			s.mouse_filter = Control.MOUSE_FILTER_STOP
			s.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			s.gui_input.connect(func(ev: InputEvent) -> void:
				if ev is InputEventMouseButton and ev.pressed:
					o.plan = g
					changed.call())
			row.add_child(s)
		var best := Style.button("Best", Style.GREEN if o.plan == "best" else Style.LINE, Color.WHITE if o.plan == "best" else Style.INK)
		best.tooltip_text = "Bakes whatever pays best right now"
		best.pressed.connect(func() -> void:
			o.plan = "best"
			changed.call())
		row.add_child(best)


static func _waiting(e: Economy, k: int) -> String:
	if e.ovens[k].plan == "best" or e.batch_size(e.ovens[k].plan) > 0:
		return "Ready"
	var needs := Catalog.GOODS[e.ovens[k].plan].ingredients
	for g: String in needs:
		if e.pantry[g] < needs[g]:
			return "Needs " + g
	return "Ready"
