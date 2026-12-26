class_name UiNotes
extends VBoxContainer
## Small slips above the menu buttons: Pam's remarks, new mail, something you picked up. They wait until no enemy is near,
## never take the keyboard, and leave by themselves. A click opens what they are about.

const STAY := 8.0

var ui: UiRoot
var _queue: Array[Dictionary] = []


func _init(ui_: UiRoot) -> void:
	ui = ui_
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 8)
	alignment = BoxContainer.ALIGNMENT_END


func fresh() -> void:
	_queue.clear()
	_clear()


func _clear() -> void:
	for k in get_children():
		remove_child(k)
		k.queue_free()


func event(e: Dictionary) -> void:
	if not Sim.mine(e, ui.pid, ui.cid):
		return
	var now := Time.get_ticks_msec() / 1000.0
	match String(e.get("kind", "")):
		"mail": _queue.append({"mail": int(e.get("id", -1)), "at": now})
		"item": _queue.append({"item": e.get("item", {}), "at": now})
		"truck":
			if e.get("what", "") == "lost":
				_queue.append({"pic": "truck_side", "title": "You lost a truck", "text": "Walk over its crates to save the goods. A new truck comes by itself in a minute", "tab": ["market", "trucks"], "at": now})
		"pack":
			if e.get("what", "") == "got" and int(e.get("pid", 0)) == ui.pid and e.get("from", "") != "missed":      # those are on the page "While you were away"
				_queue.append({"pack": int(e.get("id", 0)), "kind": String(e.get("pack", "basic")), "from": String(e.get("from", "")), "at": now})
		"deck":
			if int(e.get("pid", 0)) == ui.pid:
				if e.get("what", "") == "step":
					var s: Array = Deck.STEPS[clampi(int(e.get("step", 0)), 0, Deck.STEPS.size() - 1)]
					_queue.append({"pic": "pack_basic", "title": "Your build grows", "text": "Cards on %d moves now, up to %d in a stack" % [int(s[0]), int(s[1])], "tab": ["cards", "build"], "at": now})
				elif e.get("what", "") == "ask":
					_queue.append({"pic": "pack_rare", "title": "%s wants to trade" % UiSkin.pl_name(ui.state, int(e.get("by", 0))), "text": "Click to see which cards", "tab": ["cards", "trade"], "at": now})
	if _queue.size() > 6:
		_queue.pop_front()


## About five times a second.
func tick(calm: bool) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	visible = calm
	if not calm:
		for k in get_children():      # one you hardly saw comes back later
			if now - float(k.get_meta("at")) < 3.0:
				_queue.push_front(k.get_meta("note"))
		_clear()
		return
	for k in get_children():
		var left := STAY - (now - float(k.get_meta("at")))
		k.modulate.a = clampf(left * 2.0, 0.0, 1.0)
		if left <= 0.0:
			remove_child(k)
			k.queue_free()
	if _queue.is_empty() or get_child_count() >= 2:
		return
	var n: Dictionary = _queue.pop_front()
	if n.has("mail"):
		var m: Dictionary = {}
		for k: Dictionary in ui.facts.mails():
			if int(k["id"]) == int(n["mail"]):
				m = k
		if m.is_empty():
			if now - float(n["at"]) < 4.0:      # a guest gets the event a moment before the mail
				_queue.push_back(n)
			return
		if m.get("read", false) or ui._panels["mail"].visible:
			return
		var who := ui.facts.sender(String(m.get("from", "board")))
		var pam := String(m.get("from", "")) == "assistant"
		_slip(n, who[1], who[0], String(m.get("text" if pam else "subject", "")), func() -> void: ui.open_mail(int(n["mail"])), "Click to answer" if UiFacts.open_choice(m) else "", UiSkin.LINE)
	elif n.has("pack"):
		if ui._rip.visible or ui._rip.due > 0.0:      # one is being ripped, or opens by itself
			_queue.push_back(n)
			return
		if not Packs.of(ui.my()).any(func(x: Dictionary) -> bool: return int(x.id) == int(n["pack"])):
			if now - float(n["at"]) < 4.0:
				_queue.push_back(n)
			return
		var k: Dictionary = Packs.KINDS.get(n["kind"], Packs.KINDS.basic)
		_slip(n, Packs.icon(n["kind"]), "Your first pack of cards" if n["from"] == "first" else "%s found" % k.title, "Three cards for your build", func() -> void: ui.open_pack(int(n["pack"])), "Click to rip it open", (k.color as Color).lightened(0.25))
	elif n.has("item"):
		var i: Dictionary = n["item"]
		var names: Array[String] = []
		for t: String in i.get("traits", []):
			names.append(String(ui.facts.trait_of(t)["title"]))
		_slip(n, "gear_" + String(i.get("base", "pipe")), "%s: %s" % ["Found", ui.facts.title(i)], ", ".join(names), func() -> void: ui.open_item(int(i.get("id", 0))), "Click to compare it", UiFacts.TIER_COL[UiFacts.tier(i)])
	else:
		_slip(n, n["pic"], n["title"], n["text"], func() -> void: ui.open(n["tab"][0], n["tab"][1]), "", UiSkin.AMBER)


func _slip(n: Dictionary, pic: String, title: String, text: String, cb: Callable, ask: String, line: Color) -> void:
	var p := PanelContainer.new()
	p.custom_minimum_size.x = 330
	p.size_flags_horizontal = Control.SIZE_SHRINK_END
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	p.add_theme_stylebox_override("panel", UiSkin.box(UiSkin.PANEL, line, 10, 8))
	var t := UiSkin.para(text, UiSkin.TEXT)
	t.max_lines_visible = 3
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var v := UiSkin.col([UiSkin.lab(title, line if line != UiSkin.LINE else UiSkin.BONE, 14, true), t], 1)
	if ask != "":
		v.add_child(UiSkin.lab(ask, UiSkin.AMBER, 13))
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_child(UiSkin.row([(UiSkin.face(pic, 44) if pic.begins_with("face_") else UiSkin.icon(pic, 44)), v], 10))
	p.set_meta("at", Time.get_ticks_msec() / 1000.0)
	p.set_meta("note", n)
	p.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			remove_child(p)
			p.queue_free()
			cb.call())
	add_child(p)


func over(m: Vector2) -> bool:
	return visible and get_children().any(func(k: Control) -> bool: return k.get_global_rect().has_point(m))
