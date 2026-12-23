class_name DaySummary
extends Control
## The end-of-day report.

var _list := VBoxContainer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	var shade := ColorRect.new()
	shade.color = Color("1d2338e0")
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(middle)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override(&"panel", Style.panel(Style.PAPER, 22, 26))
	card.custom_minimum_size.x = 480
	middle.add_child(card)
	_list.add_theme_constant_override(&"separation", 9)
	card.add_child(_list)
	Game.day_ended.connect(_show)
	Game.state_changed.connect(func(s: int) -> void: visible = s == Game.State.SUMMARY)


func _row(icon: String, text: String, amount: int, color := Style.INK) -> void:
	var r := HBoxContainer.new()
	r.add_theme_constant_override(&"separation", 10)
	if icon != "":
		r.add_child(Style.icon(icon, 28))
	var l := Style.label(text, 18)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	r.add_child(l)
	r.add_child(Style.label(Hud.money_text(amount), 20, color))
	_list.add_child(r)


func _show(report: Dictionary) -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var t: Dictionary = report.today
	_list.add_child(Style.label("Day %d is done" % report.day, 32))
	var total := 0
	for g: String in Economy.GOODS:
		if t[g + "_n"] > 0:
			_row(g, "%s x%d" % [Catalog.GOODS[g].title, t[g + "_n"]], t[g])
			total += t[g]
	if t.order_n > 0:
		_row("", "Orders filled x%d" % t.order_n, t.orders)
		total += t.orders
	if t.get("route_n", 0) > 0:
		_row("", "Sold in other towns x%d" % t.route_n, t.routes)
		total += t.routes
	if t.get("raids", 0) > 0:
		_row("", "Taken back from MegaLoaf", t.raids)
		total += t.raids
	if total == 0:
		_list.add_child(Style.wrapped("You didn't sell anything today", 18))
	if report.wages > 0:
		if report.paid:
			_row("", "Wages and running costs", -report.wages, Style.RED)
		else:
			_list.add_child(Style.wrapped(
				"You can't cover the $%d in wages, so your workers and vehicles stay home tomorrow. Harvest and sell by hand to catch up." % report.wages,
				17, Style.RED))
	if report.missed > 0:
		_list.add_child(Style.wrapped("Orders that ran out of time: %d" % report.missed, 16))
	_list.add_child(HSeparator.new())
	_row("", "In your pocket", Game.eco.money, Style.GREEN)
	_list.add_child(Style.label("%d XP earned today. %d more to level %d" % [t.xp, Game.eco.xp_needed() - Game.eco.xp, Game.eco.rank + 1], 17, Style.SOFT))
	if report.get("full", false):
		_list.add_child(Style.wrapped("More people wanted to move in, but every home is full. Press B to build another", 17, Style.RED))
	elif report.new_people > 0:
		_list.add_child(Style.wrapped("%d new people moved to town because the food is good and the prices are fair" % report.new_people, 17))
	else:
		_list.add_child(Style.wrapped("Nobody new moved in. Bread, treats and filled orders bring people to town", 17))
	_list.add_child(Style.wrapped(Hud.news_text(Game.eco), 17, Style.INK))
	var b := Style.button("Start day %d" % Game.eco.day)
	b.pressed.connect(func() -> void: Game.set_state(Game.State.PLAYING))
	_list.add_child(b)
