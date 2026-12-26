class_name UiPanel
extends PanelContainer
## Base of every docked panel, and the one layout they all share: name and cash on top, tabs, a list to pick from,
## and at the bottom the thing you picked with its price, why you can't have it yet, and one main button.
## build() lays it out again only when sig() changes; functions added with live() just refresh numbers in between,
## so clicks and scrolling are never lost.

var ui: UiRoot
var tab := ""
var pinned: VBoxContainer   # stays put above the scrolling part
var body: VBoxContainer
var foot: VBoxContainer     # the picked item, always at the bottom
var scroll: ScrollContainer
var title: Label
var extra: Label
var glyph: UiW.Glyph
var _all: VBoxContainer
var _flow: VBoxContainer
var _live: Array[Callable] = []
var _sig := "?"
var foot_first := true      # squeezed: the picked item goes above the list. false: under it (Build: the tiles are what you came for)


func _init(ui_: UiRoot, width: float) -> void:
	ui = ui_
	custom_minimum_size.x = width
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	glyph = UiW.Glyph.new("info", 22, UiSkin.BONE)
	glyph.visible = false                 # the leaf in the corner of the frame is the only ornament now
	glyph.custom_minimum_size.x = 10
	title = UiSkin.name_lab("", 36)
	title.custom_minimum_size.y = 34
	extra = UiSkin.grow("", UiSkin.BONE, 18, true)
	extra.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pinned = UiSkin.col([], 8)
	foot = UiSkin.col([], 8)
	body = UiSkin.col([], 6)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var edge := MarginContainer.new()      # keeps figures clear of the scroll bar
	edge.add_theme_constant_override("margin_right", 6)
	edge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edge.size_flags_vertical = Control.SIZE_EXPAND_FILL
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flow = UiSkin.col([body], 8)
	edge.add_child(_flow)
	scroll.add_child(edge)
	_all = UiSkin.col([UiSkin.row([glyph, title, extra, UiW.Tool.new("close", func() -> void: ui.close_panel(self), "Close. Right click or Esc does the same")], 8), pinned, scroll, foot], 8)
	add_child(_all)


## Big menus on a small screen: the picked item goes above the list and scrolls with it, instead of squeezing the list away.
func _squeeze() -> void:
	var tight := ui.size.y - UiRoot.TOP - ui.low() < 470.0      # from the room there is, not from a size that is only known after the first layout
	if tight != (foot.get_parent() == _flow):
		foot.reparent(_flow if tight else _all, false)
		if tight and foot_first:
			_flow.move_child(foot, 0)


func sig() -> String:
	return tab

func build() -> void:
	pass

func opened() -> void:
	pass


func live(f: Callable) -> void:
	_live.append(f)
	f.call()


func redo() -> void:
	_sig = "?"
	tick()


func tick() -> void:
	if ui.me().is_empty():
		return
	var s := sig()
	# Don't swap a button out from under a click that is still being made.
	if s != _sig and not (_sig != "?" and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		_sig = s
		_live.clear()
		var at := scroll.scroll_vertical
		for p: Node in [pinned, body, foot]:
			for k in p.get_children():
				p.remove_child(k)
				k.queue_free()
		build()
		pinned.visible = pinned.get_child_count() > 0
		foot.visible = foot.get_child_count() > 0
		_squeeze()
		_restore.call_deferred(at)
	else:
		for f in _live:
			f.call()


func _restore(at: int) -> void:
	await get_tree().process_frame
	scroll.scroll_vertical = at


func tabs(list: Array) -> void:
	if tab == "":
		tab = list[0][0]
	var r := UiSkin.row([], 0)
	for t: Array in list:
		var id: String = t[0]
		var b := UiW.Btn.new(t[1], func() -> void:
			tab = id
			scroll.scroll_vertical = 0
			_redo_soon(), "tab_on" if id == tab else "tab").wide()
		b.custom_minimum_size.y = 32
		b.set_meta("tab", id)
		r.add_child(b)
	pinned.add_child(UiSkin.col([r, Mark.new(self, "tab", r)], 0))


## The pages of a menu with several (Company: Overview, Buildings, Bank). The chosen one has the red diamond.
func pages(list: Array) -> void:
	var r := UiSkin.row([], 4)
	for t: Array in list:
		var id: String = t[0]
		var group: String = t[4]
		var b := UiW.Btn.new(t[1], func() -> void: ui.show_page(group, id), "page_on" if t[2] else "page").wide()
		b.custom_minimum_size.y = 34
		b.add_theme_font_size_override("font_size", 17)
		b.set_meta("page", id)
		if t[3] != "":
			b.set_meta("tab", t[3])
		r.add_child(b)
	pinned.add_child(UiSkin.col([r, Mark.new(self, "page", r)], 0))


## The line under a row of pages or tabs, with the red diamond under the chosen one. The diamond slides over when another is picked.
class Mark extends Control:
	static var seen := {}                 # kind -> where the diamond stood last, in screen pixels, and when: the row is made anew at every pick
	var kind := ""
	var _row: Control
	var _x := -1.0

	func _init(p: UiPanel, kind_: String, row: Control) -> void:
		kind = kind_ + ("" if kind_ == "page" else String(p.title.text))
		_row = row
		custom_minimum_size.y = 9
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(dt: float) -> void:
		var to := -1.0
		for b: Control in _row.get_children():
			if b is UiW.Btn and String((b as UiW.Btn).kind).ends_with("_on"):
				to = b.global_position.x + b.size.x * 0.5
		if to < 0.0 or size.x <= 0.0:
			return
		if _x < 0.0:
			var old: Array = seen.get(kind, [to, -9999])
			_x = float(old[0]) if UiSkin.motion() and Time.get_ticks_msec() - int(old[1]) < 400 else to
			queue_redraw()
		elif not is_equal_approx(_x, to):
			_x = lerpf(_x, to, 1.0 - exp(-18.0 * dt)) if UiSkin.motion() and absf(_x - to) > 0.5 else to
			queue_redraw()
		seen[kind] = [_x, Time.get_ticks_msec()]

	func _draw() -> void:
		var y := 4.5
		draw_rect(Rect2(0, y - 0.5, size.x, 1), UiSkin.LINE)
		if _x < 0.0:
			return
		var x := _x - global_position.x
		var big := kind == "page"
		UiSkin.fade_line(self, Vector2(x - 56.0, y), 112.0, UiSkin.BLOOD.lightened(0.15), false)
		UiSkin.diamond(self, Vector2(x, y), 5.5 if big else 4.5, UiSkin.TAN)
		UiSkin.diamond(self, Vector2(x, y), 3.5 if big else 2.5, UiSkin.BLOOD)


## The iron flower on the top edge of the window.
func _draw() -> void:
	var t := UiSkin.part("crest")
	if t != null and size.x >= 260.0:
		draw_texture(t, Vector2(roundf((size.x - t.get_width()) * 0.5), -17.0))


## The menu comes in from its own side of the screen.
func come_in() -> void:
	UiSkin.enter(self, Vector2(-28 if anchor_left < 0.5 else 28, 0))


func _redo_soon() -> void:
	if foot.get_parent() == _flow:
		scroll.scroll_vertical = 0      # back up to what was just picked
	_sig = "?"
	tick.call_deferred()


## Amount picker: a line of small buttons, the chosen one lit.
func chips(values: Array, chosen: Variant, pick: Callable, show_: Callable) -> HBoxContainer:
	var r := UiSkin.row([], 4)
	for v: Variant in values:
		r.add_child(UiW.Btn.new(show_.call(v), func() -> void:
			pick.call(v)
			_redo_soon(), "on" if v == chosen else "").wide())
	return r


func fact(name_: String, get_: Callable, col := Callable()) -> Control:
	var l := UiSkin.lab("", UiSkin.TEXT, UiSkin.SIZE, true)
	live(func() -> void:
		l.text = get_.call()
		if col.is_valid():
			l.add_theme_color_override("font_color", col.call()))
	return UiSkin.row([UiSkin.grow(name_, UiSkin.DIM), l])


func short_of(cost: float) -> String:
	var miss := cost - float(ui.me()["cash"])
	return "You need %s more" % Defs.fmt(ceilf(miss)) if miss > 0.0 else ""


func head(icon: String, name_: String) -> void:
	glyph.id = icon
	title.text = name_
	var pg := ui.pages_of(self)
	if not pg.is_empty():                 # one of the pages of Company or Character: the menu's name, and the pages in a row
		title.text = String(pg[0][4]).capitalize()
		glyph.id = "gear" if pg[0][4] == "character" else String(pg[0][4])
		pages(pg)
	live(func() -> void: extra.text = Defs.fmt(ui.me()["cash"]))


## The bottom line of every item: price on the left, the one main button on the right, and above them the reason when it is blocked.
## cost and why are functions, so they follow your money while the panel stays open. A cost below 0 shows no price.
func act(label: String, cb: Callable, cost: Callable, why: Callable, kind := "go") -> Control:
	var price := UiSkin.lab("", UiSkin.TEXT, 20, true)
	var no := UiSkin.para("", UiSkin.AMBER)
	var mark := UiW.Glyph.new("warn", 16, UiSkin.AMBER)
	var b := UiW.Btn.new(label, cb, kind).big(170)
	var line := UiSkin.row([mark, no], 6)
	live(func() -> void:
		var c: float = cost.call()
		var w: String = why.call()
		price.text = "" if c < 0.0 else ("Free" if c == 0.0 else Defs.fmt(c))
		price.add_theme_color_override("font_color", UiSkin.RED if c > float(ui.me()["cash"]) else UiSkin.TEXT)
		no.text = w
		line.visible = w != ""
		b.put(label, w))
	var gap := UiSkin.grow("")
	return UiSkin.col([line, UiSkin.row([price, gap, b])], 6)


## The first reason in the list that applies.
static func first(list: Array) -> String:
	for s: String in list:
		if s != "":
			return s
	return ""


func note(icon: String, text: String, col := UiSkin.DIM) -> Control:
	var g := UiW.Glyph.new(icon, 16, col)
	var r := UiSkin.row([g, UiSkin.para(text, UiSkin.TEXT if col != UiSkin.DIM else UiSkin.DIM)], 8)
	g.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return r


## Shown instead of an empty list: what would be here, and how to get it.
func empty(icon: String, text: String) -> void:
	var g := UiW.Glyph.new(icon, 40, Color("604f48"))
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var l := UiSkin.para(text, UiSkin.DIM, 15)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(UiSkin.col([UiTitle.gap(20), g, l], 12))


## What something needs from your storage, each with how much you have.
func needs(list: Dictionary) -> Control:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 14)
	f.add_theme_constant_override("v_separation", 4)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for g: String in list:
		var l := UiSkin.lab("", UiSkin.TEXT, UiSkin.SIZE, true)
		live(func() -> void:
			var n := int(ui.me()["stock"].get(g, 0))
			l.text = "%d / %d" % [mini(n, list[g]), list[g]]
			l.add_theme_color_override("font_color", UiSkin.BONE if n >= int(list[g]) else UiSkin.RED))
		f.add_child(UiSkin.row([UiSkin.icon("icon_" + g, 22), UiSkin.lab(UiSkin.good(g), UiSkin.DIM), l], 5))
	return f


func short_goods(list: Dictionary) -> String:
	for g: String in list:
		var miss := int(list[g]) - int(ui.me()["stock"].get(g, 0))
		if miss > 0:
			return "You need %d more %s" % [miss, UiSkin.good(g).to_lower()]
	return ""


## Name on top, one line of explanation under it.
func words(name_: String, about: String, col := UiSkin.TEXT) -> Control:
	var v := UiSkin.col([UiSkin.lab(name_, col, 15, true), UiSkin.para(about)], 1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v


## One boss: who it is, what waking it costs, and why it won't wake yet.
func boss_card(id: String) -> Control:
	var d: Dictionary = UiFacts.BOSSES[id]
	var kids: Array = [UiSkin.row([UiSkin.face("foe_%s_idle" % id, 72), words(d["title"], d["about"], UiSkin.VIOLET)], 12)]
	var n := 0
	for i in ui.facts.chapters().size():
		if ui.facts.chapters()[i].get("boss", "") == id:
			n = i + 1
	if n > ui.facts.chapter():
		kids.append(note("locked", "Waits at the end of chapter %d" % n))
		return UiSkin.card(kids, 8)
	if n < ui.facts.chapter():
		kids.append(note("ok", "Beaten. You can fight it again", UiSkin.BONE))
	kids.append(act("Wake it" if n < ui.facts.chapter() else "Wake %s" % String(d["title"]).replace("The ", "the "), func() -> void: ui.cmd("wake", {"boss": id}), func() -> float: return ui.rules.wake_cost(id),
		func() -> String:
			var left := ui.facts.goals_left() if n == ui.facts.chapter() else 0
			return "%d goal%s left before it wakes" % [left, "" if left == 1 else "s"] if left > 0 else ui.rules.can_wake(id), "magic"))
	return UiSkin.card(kids, 8)
