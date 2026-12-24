class_name UiRoot
extends Control
## The only entry point to the menus. Reads state, sends commands, draws nothing of the world.

signal build_picked(kind: String)   # a Defs.BUILDS key, "claim", or "" to stop
signal crop_picked(good: String)    # paint this crop, "" to stop
signal panel_changed(open: bool)
signal menu_choice(what: String, info: Dictionary)

## send.call(what, args). The answer comes back through show_reply().
var send: Callable
const SAVE := Session.SAVE

var cid := 0                           # my company
var pid := 0                           # me as a fighter
var state := {}
var net := {}
var target := 0
var picked := ""       # what the build tray has in hand
var crop := ""                         # the seed in hand. While it is set, picked is "field"
var _seed := "wheat"
var bill := 0.0
var bill_at := -99.0
var practice := false
var ledger: Array = []  # [time, what for, amount] of recent cash changes
var rules: UiRules
var goals: UiGoals
var facts: UiFacts
var venture: UiVenture
var raid := {}         # the last warning about a raid, see show_event
var land := UiMapLand.new()      # the ground both maps draw
var mark: Variant = null         # the place you marked on the map, in metres
var mark_name := ""
var code := ""         # what friends type to join, "" while it is being worked out
var code_note := ""
var hosting := false

var _panels := {}
var _stack: Array[UiPanel] = []
var _hud: UiHud
var _stage: UiStage
var _nav: HBoxContainer
var _nav_btns := {}
var _title: UiTitle
var _menu: Control
var _settings: UiSettings
var _toast: VBoxContainer
var _cards: UiCards
var _notes: UiNotes
var _map: UiMap
var _mini: UiMapMini
var _at_region := ""             # the region you are in, once you are well inside it
var _next_region := ""
var _region_t := 0.0
var _wait := 0.0
var _dirty := true
var _tip := ""
var _tip_ok := true

const TOP := 56.0          # panels start here
const LOW := 72.0          # and end this far above the bottom
const MORE := [["chapter", KEY_J], ["mail", KEY_P]]      # menus without a button in the row, and the key each has unless the project gives it one
const NAV := [["build", "Build"], ["market", "Market"], ["bank", "Bank"], ["stocks", "Stocks"], ["assets", "Assets"], ["company", "Company"], ["gear", "Gear"], ["skills", "Skills"]]


func _ready() -> void:
	theme = UiSkin.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	apply_scale()
	UiW.Btn.complain = show_reply
	rules = UiRules.new(self)
	goals = UiGoals.new(self)
	facts = UiFacts.new(self)
	venture = UiVenture.new(self)
	ensure_keys()
	_hud = UiHud.new(self)
	add_child(_hud)
	_mini = UiMapMini.new(self)
	add_child(_mini)
	_stage = UiStage.new()
	add_child(_stage)
	_cards = UiCards.new(self)         # below the panels: gear can be changed between two depths
	add_child(_cards)
	_notes = UiNotes.new(self)
	add_child(_notes)
	for p: Array in [["build", UiBuild.new(self, 412)], ["market", UiMarket.new(self, 480)], ["bank", UiBank.new(self, 480)],
			["stocks", UiStocks.new(self, 480)], ["assets", UiAssets.new(self, 480)], ["company", UiCompany.new(self, 480)], ["gear", UiGear.new(self, 480)], ["skills", UiSkills.new(self, 480)], ["target", UiTarget.new(self, 340)],
			["chapter", UiChapter.new(self, 480)], ["venture", UiVenturePanel.new(self, 480)], ["mail", UiMail.new(self, 480)], ["portal", UiPortal.new(self, 480)]]:
		var n: UiPanel = p[1]
		_panels[p[0]] = n
		add_child(n)
	_nav = UiSkin.row([], 3)
	add_child(_nav)
	_nav.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_nav.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_place(_nav, 1, 1, 1, 1, -8, -8, -8, -8)
	for n: Array in NAV:
		var id: String = n[0]
		var b := UiW.Nav.new(id, n[1], func() -> void: toggle(id))
		_nav_btns[id] = b
		_nav.add_child(b)
	_map = UiMap.new(self)
	add_child(_map)
	_toast = UiSkin.col([], 6)
	add_child(_toast)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_title = UiTitle.new(self)
	add_child(_title)
	move_child(_toast, -1)
	_menu = _make_menu()
	add_child(_menu)
	_settings = UiSettings.new(self)
	add_child(_settings)
	resized.connect(_layout)
	_layout()
	_show_game(false)


## Everything that depends on how much room there is. Big menus on a small screen get the compact buttons.
func _layout() -> void:
	for id: String in _panels:
		var n: UiPanel = _panels[id]
		if id == "target":
			_place(n, 0, 0, 0, 0, 8, TOP, 348, TOP)
			continue
		if id == "skills":
			n.custom_minimum_size.x = size.x - 16.0 if size.x < 1160.0 else minf(size.x - 356.0, 1040.0)      # leaves your health in view when there is room
		_place(n, 1, 0, 1, 1, -8 - n.custom_minimum_size.x, TOP, -8, -LOW)
	for b: UiW.Nav in _nav_btns.values():
		b.small = size.x < 1160.0
	_notes.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_notes.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_place(_notes, 1, 1, 1, 1, -8, -LOW - 8.0, -8, -LOW - 8.0)
	_place(_toast, 0.5, 1, 0.5, 1, 0, -210, 0, -210)
	_dirty = true


## The chapter, mail and map keys, for as long as the project itself has none for them.
static func ensure_keys() -> void:
	for m: Array in MORE + [["map", KEY_X], ["assets", KEY_U]]:
		if not InputMap.has_action(m[0]):
			InputMap.add_action(m[0])
			var e := InputEventKey.new()
			e.physical_keycode = m[1]
			InputMap.action_add_event(m[0], e)


## Menu size from the settings. The whole 2D layer grows, so text stays sharp and mouse positions stay right.
func apply_scale() -> void:
	var k := clampf(float(Settings.v("ui_scale")), 0.8, 1.5)
	if not is_equal_approx(get_window().content_scale_factor, k):
		get_window().content_scale_factor = k


static func _place(c: Control, al: float, at: float, ar: float, ab: float, l: float, t: float, r: float, b: float) -> void:
	c.anchor_left = al
	c.anchor_top = at
	c.anchor_right = ar
	c.anchor_bottom = ab
	c.offset_left = l
	c.offset_top = t
	c.offset_right = r
	c.offset_bottom = b


# ---- what the lead calls ----

## my_pid: me as a fighter. my_cid: my company, worked out from the state when left out (versus: the same number).
func setup(my_pid: int, my_cid := 0) -> void:
	pid = my_pid
	cid = my_cid if my_cid > 0 else my_pid
	state = {}
	net = {}
	target = 0
	picked = ""
	crop = ""
	raid = {}
	mark = null
	_at_region = ""
	close_map()
	_map.fresh()
	ledger.clear()
	goals.reset()
	ensure_keys()
	_cards.fresh()
	_notes.fresh()
	if hosting:
		_cards.push({"kind": "invite"})
	while not _stack.is_empty():
		close_panel(_stack[-1])
	_title.visible = false
	_menu.visible = false
	_settings.visible = false
	_hud.fresh()
	_show_game(true)
	_dirty = true


## Back to the title screen, with the reason if there is one.
func show_menu(why := "") -> void:
	while not _stack.is_empty():
		close_panel(_stack[-1])
	stop_building()
	close_map()
	_menu.visible = false
	_settings.visible = false
	_stage.put({}, Vector2.ZERO, 0.0)
	_cards.fresh()
	_notes.fresh()
	hosting = false
	code = ""
	code_note = ""
	_show_game(false)
	_title.visible = true
	_title.refresh()
	_title.say(why)


## The code friends type to join, and a line for when the router did not play along. Call it whenever either changes.
func set_code(new_code: String, note := "") -> void:
	code = new_code
	code_note = note
	hosting = hosting or new_code != "" or note != ""      # two empty ones only clear it
	if _menu:
		_fill_menu()


func show_state(s: Dictionary) -> void:
	state = s
	if Sim.firm(s, pid) > 0:
		cid = Sim.firm(s, pid)


func show_fighter(n: Dictionary) -> void:
	net = n


func show_event(e: Dictionary) -> void:
	var mine := Sim.mine(e, pid, cid)
	match String(e.get("kind", "")):
		"cash":
			if mine:
				var why := String(e.get("why", ""))
				ledger.append([float(state.get("t", 0.0)), why, float(e.get("n", 0))])
				if ledger.size() > 400:
					ledger.pop_front()
				if why.contains("Hospital"):
					bill = absf(float(e.get("n", 0)))
					bill_at = Time.get_ticks_msec() / 1000.0
		"won":
			_hud.banner("MARKET DOMINATED" if mine else "%s WINS" % UiSkin.co_name(state, int(e.get("cid", 0))).to_upper(), UiSkin.TEAL if mine else UiSkin.RED)
		"boss":
			var what := String(e.get("what", ""))
			var who := UiRules.foe(String(e.get("boss", state.get("boss_kind", "warden")))).to_upper()
			if what == "dead":
				UiFacts.remember(String(e.get("boss", state.get("boss_kind", "warden"))))
			_hud.banner({"wake": who + " WAKES", "phase": who + " IS FURIOUS", "dead": who.trim_prefix("THE ") + " LIQUIDATED"}.get(what, ""), UiSkin.AMBER if what == "dead" else UiSkin.VIOLET)
		"takeover":
			if int(e.get("of", 0)) == cid:
				_hud.banner("YOU HAVE BEEN ACQUIRED", UiSkin.RED)
			elif int(e.get("by", 0)) == cid:
				_hud.banner("HOSTILE TAKEOVER COMPLETE", UiSkin.TEAL)
		"level":
			if mine:
				_hud.banner("LEVEL %d" % int(e.get("level", 1)), UiSkin.TEAL, "One skill point. Press %s to spend it" % UiSkin.key("skills"))
		"grave":
			if mine and e.get("what", "") == "taken":
				show_reply("You got your %s back" % Defs.fmt(float(e.get("n", 0))), true)
			elif mine and e.get("what", "") == "lost":
				show_reply("The %s you dropped is gone for good" % Defs.fmt(float(e.get("n", 0))))
		"hunt":
			if mine and e.get("what", "") == "start":
				show_reply("A pack worth %s is near. Follow the marker" % Defs.fmt(float(e.get("n", 0))), true)
		"nest":
			if e.get("what", "") == "dead" and (mine or e.get("dealt", {}).has(cid)):
				show_reply("The nest is gone. The plots around it are for sale now", true)
		"cache":
			if mine:
				var got: Array[String] = []
				if float(e.get("cash", 0)) > 0.0:
					got.append(Defs.fmt(float(e["cash"])))
				if not e.get("goods", {}).is_empty():
					got.append(UiSkin.goods_list(e["goods"]))
				if not e.get("item", {}).is_empty():
					got.append(facts.title(e["item"]))
				show_reply("In the crate: %s" % (", ".join(got) if not got.is_empty() else "nothing but dust"), true)
		"raid":
			_raid(e)
		"siege":
			_siege(e)
		"ride":
			if int(e.get("pid", 0)) == pid and e.get("what", "") == "cancel":
				show_reply({"moved": "The ride is off: you moved", "hurt": "The ride is off: you were hit", "gone": "The ride is off: the camp is gone"}.get(String(e.get("why", "")), "The ride is off"))
		"rift":
			if mine or facts.inside():
				match String(e.get("what", "")):
					"open", "deeper": _hud.banner("DEPTH %d" % facts.depth(), UiSkin.VIOLET, "An elite is waiting at the bottom" if facts.depth() % 3 == 0 else "")
	_hud.event(e)
	goals.event(e)
	_cards.event(e)
	_notes.event(e)


## The turns of a siege, across the screen. Won and lost get a card of their own (UiCards).
func _siege(e: Dictionary) -> void:
	var fam := String(e.get("family", ""))
	match String(e.get("what", "")):
		"start": _hud.banner("THE SIEGE BEGINS", UiSkin.VIOLET, "He hardens against whatever hurts him most")
		"harden":
			if UiVenture.FAM.has(fam):
				_hud.warn_hard(fam, float(e.get("in", e.get("left", UiVenture.rule("WARN", 4.0)))))
		"stage":
			if int(e.get("stage", 0)) >= 2:
				_hud.banner("HE TAKES ROOT", UiSkin.VIOLET, "Three anchors. He regrows while one stands")
		"anchor":
			if not e.get("up", false):          # one fell. Rising ones come with the stage
				var left := int(e.get("left", venture.anchors().size()))
				_hud.banner("ANCHOR DOWN", UiSkin.TEAL, "%d left" % left if left > 0 else "He regrows no more")
		"retreat": show_reply(String(e.get("text", "Retreat. Everybody out")))
		"ready", "auto_shells": show_reply(String(e.get("text", "")), true)
		"pack": show_reply(String(e.get("text", "")))


func _raid(e: Dictionary) -> void:
	var on := int(e.get("on", 0))
	var from := int(e.get("from", 0))
	match String(e.get("what", "")):
		"warn":
			raid = {"on": on, "from": from, "at": e.get("at"), "bid": int(e.get("bid", 0)), "until": float(state.get("t", 0.0)) + float(e.get("left", 15.0))}
		"over":
			raid = {}
			if on == cid:
				show_reply("The raid is over", true)
			elif from == cid:
				show_reply("Your squad is done at %s" % UiSkin.co_name(state, on), true)


## Called every frame with Fighter.stage while an ultimate runs, and {} otherwise. center and radius in screen units.
func show_stage(stage: Dictionary, center: Vector2, radius: float) -> void:
	_stage.put(stage, center, radius)
	if not stage.is_empty():
		close_map()
	var clear := _hud.visible and stage.is_empty()
	if _nav.visible != clear:
		_nav.visible = clear
		_toast.visible = clear          # notes would cover the circles
		_hud.slow()


## True while the circles are up: a click there belongs to the ultimate.
func on_stage() -> bool:
	return _stage.busy()


## Shows a short reason or note. "" does nothing.
func show_reply(text: String, good := false) -> void:
	if text == "":
		return
	var line := UiSkin.TEAL if good else UiSkin.AMBER
	for k in _toast.get_children():
		if k.get_meta("t", "") == text:
			_toast.remove_child(k)
			k.queue_free()
	while _toast.get_child_count() >= 3:
		var old := _toast.get_child(0)
		_toast.remove_child(old)
		old.queue_free()
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("panel", UiSkin.box(UiSkin.PANEL, line, 14, 8))
	p.add_child(UiSkin.row([UiW.Glyph.new("ok" if good else "warn", 18, line), UiSkin.lab(text, UiSkin.TEXT, 15, true)], 8))
	p.set_meta("t", text)
	_toast.add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)


## Text beside the mouse while placing something: the price, or why it can't go there. "" hides it.
func set_cursor_tip(text: String, ok := true) -> void:
	_tip = text
	_tip_ok = ok


func set_target(bid: int) -> void:
	if bid != 0 and not state.get("builds", {}).has(bid):
		bid = 0
	target = bid
	var p: UiPanel = _panels["target"]
	if bid == 0:
		close_panel(p)
	else:
		open_panel(p)


func mouse_over_ui() -> bool:
	if _title.visible or _menu.visible or _settings.visible:
		return true
	if not _hud.visible:
		return false
	if _map.visible:
		return true
	var m := get_global_mouse_position()
	if _cards.visible or _notes.over(m) or _nav.get_global_rect().has_point(m) or _hud.over(m):
		return true
	for p in _stack:
		if p.visible and p.get_global_rect().has_point(m):
			return true
	return false


## The build tray or crop brush is open, so left click belongs to building.
func is_building() -> bool:
	return holding() or (_panels.has("build") and _panels["build"].visible)


func holding() -> bool:
	return picked != "" or crop != ""


func panel_open() -> bool:
	return not _stack.is_empty() or _menu.visible or _settings.visible or _map.visible


## Right click, and Esc: puts down what you are placing, else closes the top menu. True when it did something.
func right_click() -> bool:
	if _settings.visible:
		_settings.close()
		return true
	if _title.visible:
		return _title.back()
	if not _hud.visible:
		return false
	if _menu.visible:
		_menu.visible = false
		_changed()
		return true
	if _map.visible:
		close_map()
		return true
	if holding():
		stop_building()
		return true
	if not _stack.is_empty():
		close_panel(_stack[-1])
		return true
	return _cards.close()


func open_settings(tab := "") -> void:
	_settings.open(tab)


# ---- used by the panels ----

## My company.
func me() -> Dictionary:
	return state.get("companies", {}).get(cid, {})


## Me as a player: what I hold (weapon, armor, gun, item, gun_item, spells, kit), my name and colour.
func my() -> Dictionary:
	return state.get("players", state.get("companies", {})).get(pid, {})


func together() -> bool:
	return Sim.together(state)


func cmd(what: String, args := {}) -> void:
	goals.sent(what, args)
	if send.is_valid():
		send.call(what, args)
	_wait = minf(_wait, 0.05)


func in_hospital() -> bool:
	var d: Variant = net.get("down", false)
	return d if d is bool else float(d) > 0.0


func pick_build(kind: String) -> void:
	if kind == "field":                   # a field is planted by its seed
		pick_crop(crop if crop != "" else _seed)
		return
	if crop != "":
		crop = ""
		crop_picked.emit("")
	picked = "" if kind == picked else kind
	build_picked.emit(picked)
	_tuck()
	_dirty = true


func pick_crop(good: String) -> void:
	crop = "" if good == crop else good
	if crop != "":
		_seed = crop
	picked = "" if crop == "" else "field"
	build_picked.emit(picked)
	crop_picked.emit(crop)
	_tuck()
	_dirty = true


## The Build menu steps aside while you place something, so it never covers the land. It comes back when you stop.
func _tuck() -> void:
	var p: UiPanel = _panels["build"]
	if p in _stack:
		p.visible = not holding()
		if p.visible:
			p.redo()


func stop_building() -> void:
	if crop != "":
		pick_crop(crop)
	elif picked != "":
		pick_build(picked)
	_tip = ""


func map_open() -> bool:
	return _map.visible


## The big map. Everything else closes, and it closes when anything else opens.
func open_map() -> void:
	if _map.visible or practice or not _stage_clear():
		return
	while not _stack.is_empty():
		_drop(_stack[-1])
	stop_building()
	_map.open()
	_mini.slow()
	_changed()


## The big map for aiming the headquarters cannon: a click fires, right click or Esc leaves.
func open_cannon() -> void:
	if _map.visible and _map.aim:
		return
	open_map()
	if _map.visible:
		_map.aim_on()


func close_map() -> void:
	if _map.visible:
		_map.close()
		_changed()


## Puts your marker on the land, in metres. null takes it away. The screen points at it until you get there.
func set_mark(at: Variant, name_ := "") -> void:
	mark = at
	mark_name = name_


func toggle(id: String) -> void:
	if id == "map":
		if _map.visible:
			close_map()
		else:
			open_map()
		return
	var p: UiPanel = _panels[_panel_id(id)]
	if id == "build" and holding() and p in _stack:
		stop_building()
	elif p.visible:
		close_panel(p)
	else:
		open_panel(p)


## Together has no chapters and no stock market: the chapter key opens the venture, and Stocks is not there.
func _panel_id(id: String) -> String:
	return "venture" if id == "chapter" and together() else id


func _stage_clear() -> bool:
	return _hud.visible and not _stage.busy()


func open_mail(id: int) -> void:
	open("mail")
	_panels["mail"].pick = id
	_panels["mail"].redo()


func open_item(id: int) -> void:
	open("gear", "items")
	_panels["gear"].item = id
	_panels["gear"].redo()


## What E does where you stand, when it is something the menus take care of: [key action, text] or []. The portal, for now.
func prompt() -> Array:
	if not facts.at_portal() or facts.rift().get("phase", "") == "boss" and rules.boss_awake():
		return []
	return ["use", "The portal: the Rift and the bosses"]


## Opens a panel by name: build market bank stocks company gear skills chapter mail portal, or the map.
func open(id: String, tab := "") -> void:
	if id == "map":
		open_map()
		return
	id = _panel_id(id)
	if id == "stocks" and together():
		return
	open_panel(_panels[id])
	if tab != "":
		_panels[id].tab = tab
		_panels[id].redo()


func open_panel(p: UiPanel) -> void:
	_map.close()
	if p != _panels["target"]:
		for o: UiPanel in _stack.duplicate():
			if o != p and o != _panels["target"]:
				_drop(o)
	_stack.erase(p)
	_stack.append(p)
	p.visible = true
	p.opened()
	p.redo()
	_changed()


func close_panel(p: UiPanel) -> void:
	if p.visible:
		_drop(p)
		_changed()


func _drop(p: UiPanel) -> void:
	_stack.erase(p)
	p.visible = false
	if p == _panels["target"]:
		target = 0
	if p == _panels["build"]:
		stop_building()


func _changed() -> void:
	for id: String in _nav_btns:
		_nav_btns[id].on = _panels[id].visible
		_nav_btns[id].queue_redraw()
	_dirty = true
	panel_changed.emit(not _stack.is_empty() or _map.visible)


## Right edge of the space no panel covers.
func free_right() -> float:
	for p in _stack:
		if p != _panels["target"] and p.visible:
			return size.x - p.custom_minimum_size.x - 16.0
	return size.x


func left_taken() -> bool:
	return _panels["target"].visible or _panels["skills"].visible


func tip() -> Array:
	return [_tip, _tip_ok] if holding() else ["", true]


# ---- running ----

func _process(dt: float) -> void:
	if not _hud.visible or me().is_empty():
		return
	_wait -= dt
	if _wait <= 0.0 or _dirty:
		_wait = 0.2
		_dirty = false
		if target != 0 and not state["builds"].has(target):
			set_target(0)
		if _panels["portal"].visible and not facts.at_portal():
			close_panel(_panels["portal"])      # you walked away, or went in
		goals.tick()
		_cards.tick()
		_walk()
		_mini.slow()
		_nav.visible = _stage_clear() and not (_cards.visible and size.y < 600.0)      # big menus on a small screen: the card needs the room
		_notes.tick(not _cards.visible and not practice and facts.calm())
		for p in _stack:
			p.tick()
		_badges()
		_hud.slow()
		var right := free_right()
		_toast.offset_left = (right - size.x) * 0.5 if right > 420.0 else 0.0
		_toast.offset_right = _toast.offset_left
		_notes.offset_right = right - size.x - 8.0 if right > 420.0 else -8.0
		_notes.offset_left = _notes.offset_right
	_hud.fast()


## About five times a second: the marker goes when you reach it, and a new region says its name once you are well inside.
func _walk() -> void:
	var at := facts.me_at()
	if at.x < 0.0 or World.in_rift(at):
		return
	if mark is Vector2 and at.distance_to(mark) < 5.0:
		set_mark(null)
	var r := facts.region_at(at)
	var id := String(r.get("id", ""))
	if id == "" or id == _at_region:
		_next_region = ""
		return
	if _at_region == "":                  # where the game starts needs no introduction
		_at_region = id
		return
	if id != _next_region:
		_next_region = id
		_region_t = Time.get_ticks_msec() / 1000.0
	elif Time.get_ticks_msec() / 1000.0 - _region_t > 1.0:
		_at_region = id
		_next_region = ""
		_hud.place(String(r["title"]), String(r.get("about", "")))


## A number on a menu button means something waits for you there.
func _badges() -> void:
	var m := me()
	var vote: Dictionary = state.get("vote", {})
	var n := {"skills": int(m.get("points", 0)), "bank": rules.offers().size(), "company": 1 if not together() and not vote.is_empty() and not vote.get("yes", {}).has(cid) else 0}
	var want := goals.want()
	for id: String in _nav_btns:
		var b: UiW.Nav = _nav_btns[id]
		var hint: bool = want.get("nav", "") == id and not _panels[id].visible
		b.visible = (not practice or id in ["gear", "skills"]) and not (id == "build" and facts.inside()) and not (id == "stocks" and together())
		if b.badge != int(n.get(id, 0)) or b.hint != hint:
			b.badge = int(n.get(id, 0))
			b.hint = hint
			b.queue_redraw()


## Right click over a menu never reaches the game, so it is caught here. Over the world, main.gd asks right_click() first.
func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT and not _settings.asking() and mouse_over_ui():
		right_click()
		get_viewport().set_input_as_handled()


func _unhandled_input(e: InputEvent) -> void:
	if not e.is_pressed() or e.is_echo():
		return
	if e.is_action("close"):
		if not right_click() and _hud.visible and not _title.visible:
			open_menu()
		accept_event()
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and right_click():
		accept_event()
		return
	if _title.visible or not _hud.visible or _menu.visible or _settings.visible:
		return
	if e.is_action("use") and (_panels["portal"].visible or facts.at_portal() and not is_building()):
		toggle("portal")
		accept_event()
		return
	if e.is_action("map"):
		toggle("map")
		accept_event()
		return
	for m: Array in MORE:
		if not practice and InputMap.has_action(m[0]) and e.is_action(m[0]):
			toggle(m[0])
			accept_event()
			return
	for id: String in _nav_btns:
		if e.is_action(id) and _nav_btns[id].visible:
			toggle(id)
			accept_event()
			return


func _show_game(on: bool) -> void:
	_hud.visible = on
	_nav.visible = on
	_toast.visible = true


func open_menu() -> void:
	_fill_menu()
	_menu.visible = true
	_changed()


## Esc with nothing open. Three choices, and a reminder that the world goes on.
var _menu_box := PanelContainer.new()


func _make_menu() -> Control:
	var back := UiW.Shade.new()
	back.visible = false
	_menu_box.mouse_filter = Control.MOUSE_FILTER_STOP
	back.add_child(_menu_box)
	_fill_menu.call_deferred()
	return back


func _fill_menu() -> void:
	var p := _menu_box
	for k in p.get_children():
		p.remove_child(k)
		k.queue_free()
	p.custom_minimum_size.x = 460 if hosting else 340
	var t := UiSkin.lab("Menu", UiSkin.TEXT, 28)
	t.add_theme_font_override("font", UiSkin.font("t"))
	p.add_child(UiSkin.col([t, UiSkin.para("The land keeps moving while this is open." if together() else "The market keeps running, and so do your rivals.", UiSkin.DIM, 15), UiTitle.gap(4),
		UiW.Btn.new("Back to work", func() -> void: right_click(), "go").big(0, 46),
		UiW.Btn.new("Settings", func() -> void: open_settings("play")).big(0, 46),
		UiW.Btn.new("Keys", func() -> void: open_settings("keys")).big(0, 46),
		UiW.Btn.new("Leave the game", func() -> void: _title.choose("menu"), "bad").big(0, 46)], 10))
	if hosting:
		var v: Control = p.get_child(0)
		v.add_child(UiSkin.rule())
		v.add_child(UiSkin.lab("Friends join with this code", UiSkin.DIM, 15))
		v.add_child(UiCards.code_row(self, 24))
		if code_note != "":
			v.add_child(UiSkin.para(code_note, UiSkin.AMBER))
	p.reset_size()


## A callback left in a static variable outlives the script it belongs to and crashes the game on quitting.
func _exit_tree() -> void:
	UiW.Btn.complain = Callable()
