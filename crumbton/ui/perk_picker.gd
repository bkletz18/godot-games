class_name PerkPicker
extends Control
## Shown when you level up: choose a perk.

var _title := Style.label("", 38, Color("ffe9bd"))
var _news := Style.label("", 19, Color.WHITE)
var _cards := HBoxContainer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	var shade := ColorRect.new()
	shade.color = Color("1d2338d8")
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(middle)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 14)
	middle.add_child(col)
	for l: Label in [_title, _news]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
	_cards.add_theme_constant_override(&"separation", 16)
	col.add_child(_cards)
	Game.state_changed.connect(func(s: int) -> void:
		visible = s == Game.State.PERK
		if visible:
			_show())


func _show() -> void:
	var e := Game.eco
	var reached := e.rank - e.picks_waiting + 1
	_title.text = "Level %d" % reached
	var news: Array[String] = []
	for g in Economy.GOODS:
		if Catalog.GOODS[g].unlock_level == reached and reached > 1:
			news.append("New %s: %s" % ["crop" if g in Economy.CROPS else "recipe", Catalog.GOODS[g].title.to_lower()])
	news.append("Choose a perk")
	_news.text = ". ".join(news)
	for c in _cards.get_children():
		_cards.remove_child(c)
		c.queue_free()
	var offer := e.perk_offer()
	if offer.is_empty():               # you own every perk
		e.picks_waiting = 0
		Game.set_state.call_deferred(Game.State.PLAYING)
		return
	for i in offer.size():
		var id: String = offer[i]
		var p: PerkData = Catalog.PERKS[id]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override(&"panel", Style.panel(Style.PAPER, 18, 20))
		card.custom_minimum_size = Vector2(250, 220)
		var v := VBoxContainer.new()
		v.add_theme_constant_override(&"separation", 8)
		card.add_child(v)
		v.add_child(Style.picture("ui_" + id, 84))
		v.add_child(Style.label(p.title, 24))
		var d := Style.wrapped(p.description, 18, Style.INK)
		d.size_flags_vertical = SIZE_EXPAND_FILL
		v.add_child(d)
		var have: int = e.perks.get(id, 0)
		v.add_child(Style.label("New" if have == 0 else "You have %d of %d" % [have, p.max_picks], 15, Style.SOFT))
		var b := Style.button("Choose  [%d]" % (i + 1))
		b.pressed.connect(Game.pick_perk.bind(id))
		v.add_child(b)
		_cards.add_child(card)


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	var i := k.physical_keycode - KEY_1
	if visible and k.pressed and not k.echo and i >= 0 and i < Game.eco.perk_offer().size():
		get_viewport().set_input_as_handled()
		Game.pick_perk(Game.eco.perk_offer()[i])
