class_name UiDeck
extends UiPanel
## Cards: your build (five moves with a stack each, and your hand under them), every card there is, and trading with your team.
## A card goes onto a move by a click on each, or by dragging it there. The rules are in data/deck.gd and sim/deck.gd.

const HAND_W := 118.0

var pick := 0                          # the card you chose, by its number
var slot := "attack"                   # the move whose stack is explained
var _sure := false
var _mate := 0
var _give: Array = []
var _want: Array = []
var _show := "mine"                    # All cards: which part of them
var _big: UiCard                       # the card under the mouse, held up next to the panel
var _big_id := ""


func _init(ui_: UiRoot, width: float) -> void:
	super(ui_, width)
	foot_first = false
	visibility_changed.connect(func() -> void:
		if not visible:
			_hold_up("", 1))


func opened() -> void:
	_sure = false
	_give = []
	_want = []
	if tab == "" or not SimDeck.asked(ui.state, ui.pid).is_empty():
		tab = "build" if SimDeck.asked(ui.state, ui.pid).is_empty() else "trade"


func _p() -> Dictionary:
	return ui.my()


func sig() -> String:
	var d := Deck.of(_p())
	var mates := ""
	if tab == "trade":
		for pid: int in _mates():
			mates += str(Deck.bag(ui.state.players[pid]), SimDeck.asks(ui.state, pid))
		mates += str(SimDeck.asks(ui.state, ui.pid))
	return str(tab, pick, slot, _sure, _mate, _give, _want, _show, d.get("bag", []), d.get("on", {}), Packs.of(_p()), ui.me().get("deck_step", 0), mates, SimDeck.asked(ui.state, ui.pid), roundi(size.x), SimDeck.can_change(ui.state, ui.pid) == "")


func build() -> void:
	_hold_up("", 1)
	head("cards", "Cards")
	var asked := SimDeck.asked(ui.state, ui.pid).size()
	tabs([["build", "Your build"], ["all", "All cards"], ["trade", "Trade" if asked == 0 else "Trade (%d)" % asked]])
	_packs(pinned.get_child(-1).get_child(0))
	match tab:
		"all": _all_cards()
		"trade": _trade()
		_: _build()


# ---- packs ----

## The packs you have not opened, at the end of the row of tabs
func _packs(row: Control) -> void:
	var list := Packs.of(_p())
	if list.is_empty():
		return
	for k: String in ["legend", "rare", "basic"]:
		var n := list.filter(func(x: Dictionary) -> bool: return x.kind == k).size()
		if n > 0:
			row.add_child(UiSkin.row([UiSkin.icon(Packs.icon(k), 34), UiSkin.lab("x%d" % n, (Packs.KINDS[k].color as Color).lightened(0.35), 15, true)], 0))
	var b := UiW.Btn.new("Rip a pack", func() -> void: ui.open_pack(), "on")
	live(func() -> void: b.put("Rip a pack", SimPacks.can_open(ui.state, ui.pid)))
	row.add_child(UiSkin.row([UiSkin.lab(" "), b], 4))


# ---- the build ----

func _wide() -> float:
	return custom_minimum_size.x - 58.0


func _build() -> void:
	var c := ui.me()
	var step: Array = Deck.step_of(c)
	var w := (_wide() - 4 * 8.0) / 5.0
	var high := ui.size.y - UiRoot.TOP - ui.low() - 482.0      # what is left for a card when the hand shows under the moves. A small window gets small ones
	var card := Vector2(minf(w - 18.0, clampf(high / 1.4, 78.0, 160.0)), 0)
	card.y = card.x * 1.4
	var strip := minf(27.0, card.y * 0.2)      # how much of a card shows under the next one
	var x := _find(pick)
	var r := UiSkin.row([], 8)
	for s: String in Deck.SLOTS:
		var on := Deck.stack(_p(), s)
		var why := "" if x.is_empty() or on.has(x) else Deck.why_not(c, on, s, x.id)
		var col := Column.new(self, s, on, Vector2(w, 40.0 + card.y + strip * (int(step[1]) - 1) + 10.0), card, strip, Deck.locked(c, s))
		col.can = not x.is_empty() and not on.has(x) and why == ""
		r.add_child(col)
	body.add_child(r)
	var hand := Deck.bag(_p()).duplicate()
	hand.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return [-Deck.tier(a.id), Deck.title(a.id), -int(a.lv)] < [-Deck.tier(b.id), Deck.title(b.id), -int(b.lv)])
	var no := UiSkin.lab("", UiSkin.AMBER, 14)
	live(func() -> void:
		no.text = SimDeck.can_change(ui.state, ui.pid))
	body.add_child(UiSkin.row([UiSkin.lab("Your hand", UiSkin.TEXT, 17, true), UiSkin.lab("%d" % hand.size(), UiSkin.DIM, 15), UiSkin.grow(""), no], 8))
	if hand.is_empty():
		body.add_child(UiSkin.para("You have no cards yet. Tough enemies, nests, crates and bosses hold packs of them." if SimDeck.every(ui.my()).is_empty() else "Every card you have is on a move. Tough enemies, nests, crates and bosses hold more packs.", UiSkin.DIM))
	else:
		body.add_child(_flow_of(hand, HAND_W if high > 130.0 else 96.0, func(k: Dictionary) -> void: _choose(int(k.c)), func(k: Dictionary) -> bool: return int(k.c) == pick, func(k: Dictionary) -> bool: return _fits_nowhere(k)))
	_detail()


func _fits_nowhere(k: Dictionary) -> bool:
	return Deck.SLOTS.all(func(s: String) -> bool: return Deck.why_not(ui.me(), Deck.stack(_p(), s), s, k.id) != "") and _other(k).is_empty()


## What the chosen move does with its stack, in words
func _says() -> Control:
	var on := Deck.stack(_p(), slot)
	var kids: Array = [UiSkin.row([UiSkin.lab(Deck.SLOT[slot].title, UiSkin.BONE, 17, true), UiSkin.grow(""), UiSkin.lab("Pick a card, then a move. Or drag it there", UiSkin.DIM, 13)], 8)]
	if on.is_empty():
		var no := Deck.locked(ui.me(), slot)
		kids.append(UiSkin.para("%s. An effect card goes on first, boosters on top of it." % Deck.SLOT[slot].when if no == "" else "Opens later: %s" % no.to_lower(), UiSkin.DIM, 15))
	var says := Deck.says(on, slot)
	var good := says.filter(func(l: String) -> bool: return not l.begins_with("Does nothing"))
	if not good.is_empty():
		kids.append(UiSkin.para(" ".join(good), UiSkin.TEXT, 15))
	for i in says.size():
		if says[i].begins_with("Does nothing"):
			kids.append(UiSkin.para("%s does nothing%s" % [Deck.title(on[i].id), says[i].trim_prefix("Does nothing")], UiSkin.AMBER, 15))
	return UiSkin.card(kids, 3)


func _flow_of(list: Array, w: float, cb: Callable, chosen: Callable, dull: Callable) -> Control:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 12)
	f.add_theme_constant_override("v_separation", 14)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k: Dictionary in list:
		var c := _card(k, w)
		c.picked = chosen.call(k)
		c.dim = dull.call(k) and not c.picked
		c.hit.connect(func() -> void: cb.call(k))
		f.add_child(c)
	var pad := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 10)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(f)
	return pad


func _card(k: Dictionary, w: float) -> UiCard:
	var c := UiCard.new(k.id, int(k.get("lv", 1)), w)
	c.bound = k.get("bound", false)
	c.mark = "New" if k.get("new", false) and tab == "build" else ""
	c.set_meta("card", int(k.get("c", 0)))
	c.over.connect(func(yes: bool) -> void: _hold_up(k.id if yes else "", int(k.get("lv", 1))))
	if tab == "build" and k.has("c"):
		c.held = {"card": int(k.c)}
	return c


## The card under the mouse, large enough to read, beside the panel
func _hold_up(id: String, lv: int) -> void:
	if id == "" or id + str(lv) != _big_id:
		if is_instance_valid(_big):
			_big.queue_free()
		_big = null
		_big_id = ""
	if id == "" or _big != null:
		return
	var room := global_position.x - 40.0
	if room < 150.0:
		return
	_big = UiCard.new(id, lv, minf(room * 0.86, 300.0))
	_big_id = id + str(lv)
	_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_big.size = _big.custom_minimum_size
	ui.add_child(_big)
	ui.move_child(_big, get_index())
	_big.position = Vector2((room + 20.0 - _big.size.x) * 0.5, maxf(UiRoot.TOP + 20.0, (ui.size.y - _big.size.y) * 0.42))


func _find(c: int) -> Dictionary:
	return Deck.find(SimDeck.every(_p()), c)


## Another copy in your hand that would raise this card
func _other(k: Dictionary) -> Dictionary:
	if int(k.lv) >= Deck.LEVELS:
		return {}
	for o: Dictionary in Deck.bag(_p()):
		if o.id == k.id and int(o.c) != int(k.c):
			return o
	return {}


func _where(c: int) -> String:
	for s: String in Deck.SLOTS:
		if not Deck.find(Deck.stack(_p(), s), c).is_empty():
			return s
	return ""


func _choose(c: int) -> void:
	pick = 0 if pick == c else c
	_sure = false
	var at := _where(c)
	if at != "":
		slot = at
	_redo_soon()


## A click on a move: puts the chosen card there, or shows what the move does
func press_slot(s: String) -> void:
	slot = s
	var x := Deck.find(Deck.bag(_p()), pick)
	if not x.is_empty():
		put(int(x.c), s)
	_redo_soon()


func put(c: int, s: String) -> void:
	var x := _find(c)
	if x.is_empty() or _where(c) == s:
		return
	var why := UiPanel.first([Deck.why_not(ui.me(), Deck.stack(_p(), s), s, x.id), SimDeck.can_change(ui.state, ui.pid)])
	if why != "":
		ui.show_reply(why)
		return
	if _where(c) != "":
		ui.cmd("deck", {"do": "off", "c": c})
	ui.cmd("deck", {"do": "put", "c": c, "slot": s})
	Audio.cue("card")
	slot = s
	pick = 0
	_redo_soon()


func _detail() -> void:
	var x := _find(pick)
	if x.is_empty():
		foot.add_child(_says())
		return
	var at := _where(pick)
	var t := Deck.tier(x.id)
	var kids := UiSkin.row([], 8)
	var c := pick
	var name_ := UiSkin.lab("%s, level %d" % [Deck.title(x.id), int(x.lv)], Deck.COLORS[t].lightened(0.2), 17, true)
	var what := UiSkin.para(Deck.rule(x.id, int(x.lv)) + (" It can't be traded." if x.get("bound", false) else ""), UiSkin.TEXT, 15)
	var v := UiSkin.col([name_, what], 2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kids.add_child(v)
	var no := SimDeck.can_change(ui.state, ui.pid)
	if _sure:
		var n := int(Deck.WORTH[t]) * int(x.lv)
		kids.add_child(UiSkin.lab("Turn it into %d essence for good?" % n, UiSkin.AMBER, 15, true))
		kids.add_child(UiW.Btn.new("Yes", func() -> void:
			_sure = false
			pick = 0
			ui.cmd("deck", {"do": "scrap", "c": c}), "bad", no))
		kids.add_child(UiW.Btn.new("No", func() -> void:
			_sure = false
			_redo_soon()))
	else:
		if not _other(x).is_empty():
			kids.add_child(UiW.Btn.new("Raise to level %d" % mini(Deck.LEVELS, int(x.lv) + int(_other(x).lv)), func() -> void:
				Audio.cue("card_2")
				ui.cmd("deck", {"do": "merge", "c": c}), "go", no).big(170, 38, 15))
		if at != "":
			kids.add_child(UiW.Btn.new("Take it off", func() -> void:
				Audio.cue("card")
				ui.cmd("deck", {"do": "off", "c": c}), "", no))
		else:
			kids.add_child(UiW.Btn.new("Let go...", func() -> void:
				_sure = true
				_redo_soon(), "", no))
	foot.add_child(UiSkin.card([kids]))


## One move: its name, and its cards laid so that every name can be read
class Column extends Control:
	var of_: UiDeck
	var id := ""
	var lock := ""
	var can := false
	var empty_ := false
	var _in := false

	func _init(p: UiDeck, s: String, on: Array, room: Vector2, card: Vector2, strip: float, locked: String) -> void:
		of_ = p
		id = s
		lock = locked
		empty_ = on.is_empty()
		custom_minimum_size = room
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		set_meta("slot", s)
		for i in on.size():
			var c := p._card(on[i], card.x)
			c.lv = Deck.level_in(on, i)
			c.size = card
			c.position = Vector2((room.x - card.x) * 0.5, 40.0 + strip * i)
			c.onto = self
			c.picked = int(on[i].c) == p.pick
			c.over.connect(func(yes: bool) -> void: c.z_index = 3 if yes else 0)
			c.hit.connect(func() -> void:
				if not Deck.find(Deck.bag(p._p()), p.pick).is_empty() and can:
					p.press_slot(s)
				else:
					p._choose(int(on[i].c)))
			add_child(c)
		mouse_entered.connect(func() -> void:
			_in = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			_in = false
			queue_redraw())

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			of_.press_slot(id)
			accept_event()

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("card") and lock == ""

	func _drop_data(_at: Vector2, data: Variant) -> void:
		of_.put(int(data.card), id)

	func _process(_d: float) -> void:
		if can:
			queue_redraw()

	func _draw() -> void:
		var all := Rect2(Vector2.ZERO, size)
		var chosen := of_.slot == id
		draw_rect(all, Color(UiSkin.CELL_HI if chosen or _in else UiSkin.CELL, 0.95))
		var line := UiSkin.GOLD if chosen else UiSkin.LINE
		if can:
			line = Color("ffcf5e").lerp(UiSkin.BRONZE, 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006))
		draw_rect(all.grow(-1.0), line, false, 2.0)
		draw_string(UiSkin.font("b"), Vector2(0, 26), Deck.SLOT[id].title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, UiSkin.DEAD if lock != "" else UiSkin.BONE)
		if empty_:
			var f := UiSkin.font("")
			if lock != "":
				UiGlyph.draw(self, "locked", Rect2(size.x * 0.5 - 14, size.y * 0.42 - 14, 28, 28), UiSkin.DEAD)
			var text := lock if lock != "" else "Effect card first"
			draw_multiline_string(f, Vector2(10, size.y * 0.42 + 40), text, HORIZONTAL_ALIGNMENT_CENTER, size.x - 20, 14, -1, UiSkin.DIM)


# ---- every card there is ----

func _all_cards() -> void:
	var seen: Dictionary = Deck.of(_p()).get("seen", {})
	pinned.add_child(chips(["mine", "farm", "hills", ""], _show, func(v: String) -> void: _show = v, func(v: String) -> String: return {"mine": "Found, %d of %d" % [seen.size(), Deck.CARDS.size()], "farm": "The Lowlands", "hills": "The Iron Hills", "": "Every world"}[v]))
	var ids := Deck.CARDS.keys().filter(func(id: String) -> bool: return seen.has(id) if _show == "mine" else Deck.world(id) == _show)
	ids.sort_custom(func(a: String, b: String) -> bool: return [-Deck.tier(a), not Deck.is_effect(a), Deck.title(a)] < [-Deck.tier(b), not Deck.is_effect(b), Deck.title(b)])
	if ids.is_empty():
		empty("bag", "The cards you have held are kept here. Rip a pack to find the first ones.")
		return
	var best := {}
	for x: Dictionary in SimDeck.every(_p()):
		best[x.id] = maxi(int(best.get(x.id, 0)), int(x.lv))
	body.add_child(_flow_of(ids.map(func(id: String) -> Dictionary: return {"id": id, "lv": maxi(1, int(best.get(id, 1)))}), 134.0, func(_k: Dictionary) -> void: pass, func(_k: Dictionary) -> bool: return false, func(k: Dictionary) -> bool: return not seen.has(k.id)))


# ---- trading ----

func _mates() -> Array:
	return Sim.crew(ui.state, ui.cid).filter(func(pid: int) -> bool: return pid != ui.pid)


func _trade() -> void:
	var mates := _mates()
	if mates.is_empty():
		empty("people", "You can trade with friends who play in your company. Both of you stand at headquarters, at the siege camp or in the town.")
		return
	if not _mate in mates:
		_mate = mates[0]
	for from: int in SimDeck.asked(ui.state, ui.pid):
		_offer(from)
	var mine := SimDeck.asks(ui.state, ui.pid)
	if not mine.is_empty():
		var left := UiSkin.lab("", UiSkin.DIM)
		live(func() -> void: left.text = "%d s left" % maxi(0, ceili(float(mine.until) - float(ui.state.t))))
		body.add_child(UiSkin.card([UiSkin.row([UiSkin.grow("%s is looking at your offer" % UiSkin.pl_name(ui.state, int(mine.to)), UiSkin.TEXT, 15, true), left, UiW.Btn.new("Take it back", func() -> void: ui.cmd("deck", {"do": "no", "from": ui.pid}))], 10), _swap(ui.pid, mine)]))
		return
	if mates.size() > 1:
		pinned.add_child(chips(mates, _mate, func(v: int) -> void:
			_mate = v
			_want = [], func(v: int) -> String: return UiSkin.pl_name(ui.state, v)))
	var free := func(k: Dictionary) -> bool: return not k.get("bound", false)
	for side: Array in [["What you give", Deck.bag(_p()), _give], ["What you want from %s" % UiSkin.pl_name(ui.state, _mate), Deck.bag(ui.state.players[_mate]), _want]]:
		var list: Array = side[2]
		var cards: Array = (side[1] as Array).filter(free)
		body.add_child(UiSkin.row([UiSkin.lab(side[0], UiSkin.TEXT, 17, true), UiSkin.lab("%d of %d" % [list.size(), SimDeck.ASK_MOST], UiSkin.DIM)], 8))
		if cards.is_empty():
			body.add_child(UiSkin.para("No loose card to trade. Cards on a move have to be taken off first.", UiSkin.DIM))
			continue
		body.add_child(_flow_of(cards, HAND_W, func(k: Dictionary) -> void:
			if int(k.c) in list:
				list.erase(int(k.c))
			elif list.size() < SimDeck.ASK_MOST:
				list.append(int(k.c))
			_redo_soon(), func(k: Dictionary) -> bool: return int(k.c) in list, func(_k: Dictionary) -> bool: return false))
	var why := "Pick at least one card" if _give.is_empty() and _want.is_empty() else SimDeck.can_change(ui.state, ui.pid)
	var text := "%d for %d" % [_give.size(), _want.size()] if not _give.is_empty() and not _want.is_empty() else ("A gift" if _want.is_empty() and not _give.is_empty() else "")
	foot.add_child(UiSkin.row([UiSkin.lab(text, UiSkin.TEXT, 17, true), UiSkin.grow(why, UiSkin.AMBER), UiW.Btn.new("Offer it to %s" % UiSkin.pl_name(ui.state, _mate), func() -> void:
		ui.cmd("deck", {"do": "ask", "to": _mate, "give": _give, "want": _want})
		_give = []
		_want = [], "go", why).big(220)], 10))


## Somebody's offer to you
func _offer(from: int) -> void:
	var ask := SimDeck.asks(ui.state, from)
	var who := UiSkin.pl_name(ui.state, from)
	var no := SimDeck.can_change(ui.state, ui.pid)
	body.add_child(UiSkin.card([UiSkin.row([UiSkin.grow("%s wants to trade" % who, UiSkin.AMBER, 17, true),
		UiW.Btn.new("Shake on it", func() -> void: ui.cmd("deck", {"do": "yes", "from": from}), "go", no).big(170), UiW.Btn.new("No", func() -> void: ui.cmd("deck", {"do": "no", "from": from}))], 10), _swap(from, ask)]))


## Both sides of an offer: what its maker gives, and what they want
func _swap(from: int, ask: Dictionary) -> Control:
	var r := UiSkin.row([], 20)
	for side: Array in [[from, ask.give], [int(ask.to), ask.want]]:
		var who := ("You give" if side[0] == ui.pid else "%s gives" % UiSkin.pl_name(ui.state, side[0])) + (" nothing" if side[1].is_empty() else "")
		var line := UiSkin.row([], 10)
		for c: Variant in side[1]:
			var k := Deck.find(Deck.bag(ui.state.players[side[0]]), int(c))
			if not k.is_empty():
				line.add_child(_card(k, 96.0))
		r.add_child(UiSkin.col([UiSkin.lab(who, UiSkin.DIM, 15), line], 8))
	return r
